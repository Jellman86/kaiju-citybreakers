// Shapes the natural land of the three maps: what is there before anybody built on it.
//
//   g++ -O3 -march=native -fopenmp -o sculpt sculpt.cpp
//   ./sculpt <data folder> island|moon|deep
//
// Reads what export.luau wrote and writes <region>.land (16 bit heights, one every STEP
// studs) and pictures of it. The mountains are not drawn. Land is pushed up where there is
// room for it and rain cuts it down again (stream power erosion: Braun and Willett 2013,
// Cordonnier and others 2016), which is where ridges, spurs and gullies come from.

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <queue>
#include <sstream>
#include <string>
#include <vector>

using std::vector;
typedef vector<float> Field;

static const double STEP = 8;

struct Place { double x, z, radius, y; };
struct Road { double ax, az, bx, bz; };
struct Plan {
	vector<Place> cities, towns, lairs, wilds;
	vector<Road> roads;
} plan;

static std::string region, folder;
static double ORIGIN = 0, HALF = 0;
static int N = 0; // cells a side at STEP

// ---------------------------------------------------------------- small tools

static double clamp(double v, double a, double b) { return v < a ? a : v > b ? b : v; }
static double mix(double a, double b, double t) { return a + (b - a) * t; }
static double smooth(double a, double b, double v) {
	double t = clamp((v - a) / (b - a), 0, 1);
	return t * t * (3 - 2 * t);
}
static uint32_t hashOf(int x, int y, int s) {
	uint32_t h = (uint32_t)x * 374761393u + (uint32_t)y * 668265263u + (uint32_t)s * 2246822519u;
	h = (h ^ (h >> 13)) * 1274126177u;
	h ^= h >> 16;
	h *= 2654435769u;
	return h ^ (h >> 15);
}
static double unit(int x, int y, int s) { return hashOf(x, y, s) / 4294967296.0; }
static double gradientAt(int ix, int iy, int s, double dx, double dy) {
	double a = unit(ix, iy, s) * 6.283185307;
	return std::cos(a) * dx + std::sin(a) * dy;
}
// Gradient noise, about -1 to 1.
static double noise(double x, double y, int s) {
	int ix = (int)std::floor(x), iy = (int)std::floor(y);
	double fx = x - ix, fy = y - iy;
	double u = fx * fx * fx * (fx * (fx * 6 - 15) + 10), v = fy * fy * fy * (fy * (fy * 6 - 15) + 10);
	return 1.5 * mix(mix(gradientAt(ix, iy, s, fx, fy), gradientAt(ix + 1, iy, s, fx - 1, fy), u),
		mix(gradientAt(ix, iy + 1, s, fx, fy - 1), gradientAt(ix + 1, iy + 1, s, fx - 1, fy - 1), u), v);
}
static double fbm(double x, double y, int s, int octaves) {
	double total = 0, amplitude = 0.5;
	for (int i = 0; i < octaves; i++) {
		total += noise(x, y, s + i * 17) * amplitude;
		x = x * 2.03 + 11.3, y = y * 2.03 - 7.1, amplitude *= 0.5;
	}
	return total;
}
static double segment(double px, double pz, double ax, double az, double bx, double bz, double *along = nullptr) {
	double dx = bx - ax, dz = bz - az, l = dx * dx + dz * dz;
	double t = l > 0 ? clamp(((px - ax) * dx + (pz - az) * dz) / l, 0, 1) : 0;
	if (along) *along = t;
	return std::hypot(px - ax - dx * t, pz - az - dz * t);
}

static Field readField(const std::string &path, int n) {
	Field out((size_t)n * n);
	std::ifstream in(path, std::ios::binary);
	in.read((char *)out.data(), out.size() * 4);
	if (!in) { fprintf(stderr, "cannot read %s\n", path.c_str()); exit(1); }
	return out;
}
static float sample(const Field &f, int n, double x, double y) {
	x = clamp(x, 0, n - 1.001), y = clamp(y, 0, n - 1.001);
	int ix = (int)x, iy = (int)y;
	double fx = x - ix, fy = y - iy;
	const float *p = &f[(size_t)iy * n + ix];
	return mix(mix(p[0], p[1], fx), mix(p[n], p[n + 1], fx), fy);
}
static Field resize(const Field &f, int n, int m) {
	Field out((size_t)m * m);
	double k = (double)n / m;
#pragma omp parallel for
	for (int y = 0; y < m; y++)
		for (int x = 0; x < m; x++) out[(size_t)y * m + x] = sample(f, n, (x + 0.5) * k - 0.5, (y + 0.5) * k - 0.5);
	return out;
}
static void blur(Field &f, int n, int rounds) {
	Field g(f.size());
	for (int r = 0; r < rounds; r++) {
#pragma omp parallel for
		for (int y = 0; y < n; y++)
			for (int x = 0; x < n; x++) {
				double s = 0;
				for (int j = -1; j <= 1; j++)
					for (int i = -1; i <= 1; i++)
						s += f[(size_t)clamp(y + j, 0, n - 1) * n + (size_t)clamp(x + i, 0, n - 1)] * ((i ? 1 : 2) * (j ? 1 : 2));
				g[(size_t)y * n + x] = s / 16;
			}
		f.swap(g);
	}
}

// ---------------------------------------------------------------- rain

static const int DX[8] = {1, -1, 0, 0, 1, 1, -1, -1}, DY[8] = {0, 0, 1, -1, 1, -1, 1, -1};
static const double DL[8] = {1, 1, 1, 1, 1.41421356, 1.41421356, 1.41421356, 1.41421356};

// One round: every place drains to its steepest neighbour, the more water the deeper the
// cut. `still` marks the plains and the sea, which stay as they are.
struct Rain {
	int n;
	double cell;
	vector<int> order, into;
	vector<double> area;
	Field filled;
	vector<uint8_t> seen;
	int round = 0;

	Rain(int n, double cell) : n(n), cell(cell), into((size_t)n * n), area((size_t)n * n), seen((size_t)n * n) {}

	void route(const Field &z, const vector<uint8_t> &still) {
		size_t count = z.size();
		filled = z;
		order.clear();
		order.reserve(count);
		std::fill(seen.begin(), seen.end(), 0);
		typedef std::pair<float, int> Entry;
		std::priority_queue<Entry, vector<Entry>, std::greater<Entry>> queue;
		for (size_t i = 0; i < count; i++)
			if (still[i]) seen[i] = 1, into[i] = (int)i, queue.push({z[i], (int)i});
		while (!queue.empty()) {
			int i = queue.top().second;
			queue.pop();
			order.push_back(i);
			int x = i % n, y = i / n;
			for (int d = 0; d < 8; d++) {
				int a = x + DX[d], b = y + DY[d];
				if (a < 0 || b < 0 || a >= n || b >= n) continue;
				int j = b * n + a;
				if (seen[j]) continue;
				seen[j] = 1;
				if (filled[j] <= filled[i]) filled[j] = filled[i] + 0.002f;
				into[j] = i;
				queue.push({filled[j], j});
			}
		}
		round++;
#pragma omp parallel for
		for (int y = 1; y < n - 1; y++)
			for (int x = 1; x < n - 1; x++) {
				int i = y * n + x;
				if (still[i]) continue;
				double best = 0;
				for (int d = 0; d < 8; d++) {
					int j = i + DY[d] * n + DX[d];
					double fall = (filled[i] - filled[j]) / DL[d];
					if (fall <= 0) continue;
					// A little luck, or all the water would run along the grid.
					fall *= 0.65 + 0.7 * unit(x * 8 + d, y, round);
					if (fall > best) best = fall, into[i] = j;
				}
			}
		std::fill(area.begin(), area.end(), cell * cell);
		for (size_t k = order.size(); k-- > 0;) {
			int i = order[k];
			if (into[i] != i) area[into[i]] += area[i];
		}
	}

	void cut(Field &z, const Field &rise, const vector<uint8_t> &still, const Field &hard, double power, double creep) {
		route(z, still);
		for (int i : order) {
			if (still[i]) continue;
			int j = into[i];
			int dx = std::abs(i % n - j % n), dy = std::abs(i / n - j / n);
			double length = cell * (dx && dy ? 1.41421356 : 1);
			double f = hard[i] * std::pow(area[i], power) / length;
			z[i] = (z[i] + rise[i] + f * z[j]) / (1 + f);
		}
		if (creep > 0) {
			Field g = z;
			double k = std::min(0.2, creep / (cell * cell));
#pragma omp parallel for
			for (int y = 1; y < n - 1; y++)
				for (int x = 1; x < n - 1; x++) {
					int i = y * n + x;
					if (!still[i]) z[i] = g[i] + k * (g[i - 1] + g[i + 1] + g[i - n] + g[i + n] - 4 * g[i]);
				}
		}
	}
};

// Rock steeper than this comes down and lies at the foot of the slope.
static void slump(Field &z, int n, double cell, const Field &steepest, int rounds) {
	Field move(z.size());
	for (int r = 0; r < rounds; r++) {
		std::fill(move.begin(), move.end(), 0.f);
		for (int y = 1; y < n - 1; y++)
			for (int x = 1; x < n - 1; x++) {
				int i = y * n + x;
				for (int d = 0; d < 8; d++) {
					int j = i + DY[d] * n + DX[d];
					double over = z[i] - z[j] - steepest[i] * cell * DL[d];
					if (over > 0) move[i] -= over * 0.09, move[j] += over * 0.09;
				}
			}
		for (size_t i = 0; i < z.size(); i++) z[i] += move[i];
	}
}

// Rain leaves a needle where several ridges meet. No summit stands higher over the ring of
// ground round it than `most` for each stud of the way there.
static void blunt(Field &z, int n, double cell, double most) {
	for (double reach : {12.0, 20.0, 32.0, 20.0, 12.0}) {
		Field was = z;
		int edge = (int)std::ceil(reach / cell) + 1;
#pragma omp parallel for
		for (int y = edge; y < n - edge; y++)
			for (int x = edge; x < n - edge; x++) {
				double sum = 0;
				for (int k = 0; k < 12; k++) {
					double a = k * M_PI / 6;
					sum += was[(size_t)(y + (int)std::lround(std::sin(a) * reach / cell)) * n + x + (int)std::lround(std::cos(a) * reach / cell)];
				}
				size_t i = (size_t)y * n + x;
				z[i] = std::min<double>(z[i], sum / 12 + most * reach);
			}
	}
}

// ---------------------------------------------------------------- pictures

struct Look { double r, g, b; };
static Look lookMix(Look a, Look b, double t) { return {mix(a.r, b.r, t), mix(a.g, b.g, t), mix(a.b, b.b, t)}; }
typedef Look (*Paint)(double x, double z, double height, double slope, double bend);
static double seaLevel = -1e9;
static Look airColour = {0.72, 0.80, 0.88};
static double airReach = 9000;
static Look skyTop = {0.30, 0.52, 0.80};
static double sunX = -0.55, sunY = 0.42, sunZ = -0.45, ambientLight = 0.38;

static void savePicture(const std::string &path, int w, int h, const vector<Look> &p) {
	FILE *f = fopen(path.c_str(), "wb");
	fprintf(f, "P6 %d %d 255\n", w, h);
	for (auto &c : p) {
		unsigned char b[3] = {(unsigned char)(clamp(std::pow(c.r, 0.8), 0, 1) * 255), (unsigned char)(clamp(std::pow(c.g, 0.8), 0, 1) * 255),
			(unsigned char)(clamp(std::pow(c.b, 0.8), 0, 1) * 255)};
		fwrite(b, 1, 3, f);
	}
	fclose(f);
}

struct Scene {
	const Field &z;
	Paint paint;
	Scene(const Field &z, Paint paint) : z(z), paint(paint) {
		double l = std::sqrt(sunX * sunX + sunY * sunY + sunZ * sunZ);
		sunX /= l, sunY /= l, sunZ /= l;
	}
	double at(double x, double wz) const { return sample(z, N, (x - ORIGIN + HALF) / STEP - 0.5, (wz + HALF) / STEP - 0.5); }
	Look lit(double x, double wz) const {
		double h = at(x, wz), e = 6;
		double sx = (at(x + e, wz) - at(x - e, wz)) / (2 * e), sz = (at(x, wz + e) - at(x, wz - e)) / (2 * e);
		double E = 26, bend = (at(x + E, wz) + at(x - E, wz) + at(x, wz + E) + at(x, wz - E) - 4 * h) / E;
		double slope = std::hypot(sx, sz), l = std::sqrt(1 + slope * slope);
		double light = clamp((-sx * sunX + sunY - sz * sunZ) / l, 0, 1);
		if (light > 0)
			for (double t = 14; t < 1400; t *= 1.12)
				if (at(x + sunX * t, wz + sunZ * t) > h + 3 + sunY * t) { light = 0; break; }
		Look c = paint(x, wz, h, slope, bend);
		double k = ambientLight * (0.8 + 0.2 / l) * clamp(1 - bend * 0.25, 0.7, 1.15) + (1.25 - ambientLight) * light;
		return {c.r * k, c.g * k * (0.97 + 0.03 * light), c.b * k * (1.08 - 0.12 * light)};
	}
	void top(const std::string &path) const {
		int w = 1000;
		vector<Look> p((size_t)w * w);
#pragma omp parallel for schedule(dynamic, 8)
		for (int y = 0; y < w; y++)
			for (int x = 0; x < w; x++) {
				double wx = ORIGIN - HALF + (x + 0.5) * 2 * HALF / w, wz = -HALF + (y + 0.5) * 2 * HALF / w;
				double h = at(wx, wz);
				p[(size_t)y * w + x] = h < seaLevel ? lookMix({0.10, 0.36, 0.44}, {0.03, 0.15, 0.27}, clamp((seaLevel - h) / 26, 0, 1)) : lit(wx, wz);
			}
		savePicture(path, w, w, p);
	}
	void view(const std::string &path, double ex, double ey, double ez, double tx, double ty, double tz, double wide = 70) const {
		int w = 960, h = 500;
		vector<Look> p((size_t)w * h);
		double fx = tx - ex, fy = ty - ey, fz = tz - ez, fl = std::sqrt(fx * fx + fy * fy + fz * fz);
		fx /= fl, fy /= fl, fz /= fl;
		double rx = -fz, rz = fx, rl = std::hypot(rx, rz);
		rx /= rl, rz /= rl;
		double ux = -fy * rz, uy = rz * fx - rx * fz, uz = fy * rx;
		if (uy < 0) ux = -ux, uy = -uy, uz = -uz;
		double k = std::tan(wide * 0.5 * M_PI / 180);
#pragma omp parallel for schedule(dynamic, 4)
		for (int y = 0; y < h; y++)
			for (int x = 0; x < w; x++) {
				double a = (2 * (x + 0.5) / w - 1) * k, b = (1 - 2 * (y + 0.5) / h) * k * h / w;
				double dx = fx + rx * a + ux * b, dy = fy + uy * b, dz = fz + rz * a + uz * b;
				double l = std::sqrt(dx * dx + dy * dy + dz * dz);
				dx /= l, dy /= l, dz /= l;
				double t = 4;
				bool hit = false, water = false;
				for (; t < 12000;) {
					double px = ex + dx * t, py = ey + dy * t, pz = ez + dz * t;
					double g = at(px, pz);
					if (std::fabs(px - ORIGIN) > HALF || std::fabs(pz) > HALF) g = seaLevel > -1e8 ? -30 : -1e9;
					if (py < seaLevel && g < seaLevel) { water = true, hit = true; t -= (py - seaLevel) / dy; break; }
					if (py < g) { hit = true; break; }
					t += std::max(1.5, std::min((py - g) * 0.35, 60.0)) + t * 0.0006;
				}
				double up = clamp(dy * 2.2, 0, 1);
				Look sky = lookMix(airColour, skyTop, up), c = sky;
				if (hit) {
					double px = ex + dx * t, pz = ez + dz * t;
					c = water ? lookMix({0.05, 0.22, 0.32}, sky, 0.18 + 0.5 * std::pow(1 - std::fabs(dy), 6)) : lit(px, pz);
					c = lookMix(c, airColour, 1 - std::exp(-std::pow(t / airReach, 1.3)));
				}
				p[(size_t)y * w + x] = c;
			}
		savePicture(path, w, h, p);
	}
};

// ---------------------------------------------------------------- where there is room

static double nearestRoad(double x, double z) {
	double best = 1e9;
	for (auto &r : plan.roads) {
		if (std::fabs(r.ax - x) > best + 60 || std::fabs(r.az - z) > best + 60) continue;
		best = std::min(best, segment(x, z, r.ax, r.az, r.bx, r.bz));
	}
	return best;
}
// The straight way from a lair to every place a kaiju is sent to.
static double nearestWay(double x, double z) {
	double best = 1e9;
	for (auto &l : plan.lairs) {
		for (auto &c : plan.cities) best = std::min(best, segment(x, z, l.x, l.z, c.x, c.z));
		for (auto &c : plan.towns) best = std::min(best, segment(x, z, l.x, l.z, c.x, c.z));
	}
	return best;
}
static double outOf(const vector<Place> &places, double x, double z, double from, double to) {
	double open = 1;
	for (auto &p : places) open *= smooth(p.radius + from, p.radius + to, std::hypot(x - p.x, z - p.z));
	return open;
}

// Where the high ground round a lair is cut through, one way out towards every city: 0 in
// the middle of a gap, 1 where the walls are whole. The same as lairWall in WorldPlan.
static double lairWall(const Place &lair, double inner, double outer, double x, double z) {
	double wall = 1, fx = x - lair.x, fz = z - lair.z;
	for (auto &c : plan.cities) {
		double cx = c.x - lair.x, cz = c.z - lair.z, l = std::hypot(cx, cz), ux = cx / l, uz = cz / l;
		if (fx * ux + fz * uz > 0) wall = std::min(wall, smooth(inner, outer, std::fabs(fx * uz - fz * ux)));
	}
	return wall;
}

// The ways out of a lair: as wide as a kaiju needs at the foot and hardly wider at the
// top, and never quite straight.
static double gorge(const Place &lair, double x, double z) {
	double bend = 16 * fbm(x * 0.012, z * 0.012, 79, 2);
	return lairWall(lair, 60 + bend, 118 + bend * 1.6, x, z);
}

template <class F> static Field fill(int n, F f) {
	Field out((size_t)n * n);
	double cell = 2 * HALF / n;
#pragma omp parallel for schedule(dynamic, 8)
	for (int y = 0; y < n; y++)
		for (int x = 0; x < n; x++) out[(size_t)y * n + x] = f(ORIGIN - HALF + (x + 0.5) * cell, -HALF + (y + 0.5) * cell);
	return out;
}

#include "island.inc"
#include "moon.inc"
#include "deep.inc"

int main(int argc, char **argv) {
	if (argc < 3) return 1;
	folder = argv[1], region = argv[2];
	ORIGIN = region == "deep" ? 20480 : region == "moon" ? -20480 : 0;
	HALF = region == "deep" ? 3072 : region == "moon" ? 2560 : 4352;
	N = (int)(2 * HALF / STEP);
	std::ifstream in(folder + "/plan.txt");
	for (std::string line; std::getline(in, line);) {
		std::istringstream words(line);
		std::string kind, where;
		words >> kind >> where;
		if (where != region) continue;
		if (kind == "road") {
			Road r;
			words >> r.ax >> r.az >> r.bx >> r.bz;
			plan.roads.push_back(r);
			continue;
		}
		Place p;
		words >> p.x >> p.z >> p.radius >> p.y;
		(kind == "city" ? plan.cities : kind == "town" ? plan.towns : kind == "lair" ? plan.lairs : plan.wilds).push_back(p);
	}
	int coarse = (int)(2 * HALF / 16);
	Field coast = resize(readField(folder + "/" + region + ".coast", coarse), coarse, N);
	Field river = resize(readField(folder + "/" + region + ".river", coarse), coarse, N);
	Field land = region == "island" ? island(coast, river) : region == "moon" ? moon(coast) : deep(coast);
	float low = 1e9, high = -1e9;
	for (float v : land) low = std::min(low, v), high = std::max(high, v);
	printf("%s: %d a side, %.1f to %.1f\n", region.c_str(), N, low, high);
	std::ofstream out(folder + "/" + region + ".land", std::ios::binary);
	for (float v : land) {
		// Eighths of a stud.
		int16_t q = (int16_t)std::lround(clamp(v, -4000, 4000) * 8);
		out.write((char *)&q, 2);
	}
}
