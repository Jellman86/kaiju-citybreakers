// The moon, after the Apollo pictures: grey dust, craters of every size on top of each
// other, most of them old and soft, and mountains as round as snowdrifts. Heights are on
// top of the curve of the ball (moonCurve in WorldPlan).

struct Crater { double x, z, radius, fresh; };
static vector<Crater> CRATERS;
struct Drift { double x, z, wide, deep, turn, high; };

static double moonGrey(double x, double z, double slope, double bend) {
	double sea = smooth(0.02, 0.30, fbm(x * 0.00095, z * 0.00095, 29, 3));
	double grey = mix(0.45, 0.30, sea);
	for (auto &c : CRATERS) {
		if (c.fresh < 0.93 || c.radius < 34) continue;
		double dx = x - c.x, dz = z - c.z, r = std::hypot(dx, dz) / c.radius;
		if (r > 7) continue;
		double ray = 0.5 + 0.5 * noise(std::atan2(dz, dx) * 5.5, c.radius, 91);
		grey += 0.20 * smooth(7, 0.8, r) * mix(1, std::pow(ray, 1.6) * 1.5, smooth(1.1, 1.9, r));
	}
	return grey + 0.05 * smooth(0.35, 0.7, slope) + 0.03 * fbm(x * 0.02, z * 0.02, 4, 2);
}
static Look paintMoon(double x, double z, double h, double slope, double bend) {
	double g = clamp(moonGrey(x, z, slope, bend), 0.2, 0.8);
	return {g * 1.02, g * 1.0, g * 0.97};
}

static void strike(Field &z, const Crater &c) {
	double reach = c.radius * 2.6, R = c.radius;
	int x0 = std::max(0, (int)((c.x - reach - ORIGIN + HALF) / STEP)), x1 = std::min(N - 1, (int)((c.x + reach - ORIGIN + HALF) / STEP));
	int y0 = std::max(0, (int)((c.z - reach + HALF) / STEP)), y1 = std::min(N - 1, (int)((c.z + reach + HALF) / STEP));
	double mean = 0;
	int count = 0;
	for (int k = 0; k < 24; k++) {
		double a = k * M_PI / 12;
		mean += sample(z, N, (c.x + std::cos(a) * R - ORIGIN + HALF) / STEP - 0.5, (c.z + std::sin(a) * R + HALF) / STEP - 0.5), count++;
	}
	mean /= count;
	bool great = R > 150;
	// Old ones have filled up and worn down.
	double depth = (great ? 0.30 : 0.40) * R * (0.22 + 0.78 * c.fresh), lip = 0.085 * R * (0.15 + 0.85 * c.fresh);
	for (int y = y0; y <= y1; y++)
		for (int x = x0; x <= x1; x++) {
			double wx = ORIGIN - HALF + (x + 0.5) * STEP, wz = -HALF + (y + 0.5) * STEP;
			double dx = wx - c.x, dz = wz - c.z, a = std::atan2(dz, dx);
			// Never quite round.
			double r = std::hypot(dx, dz) / (R * (1 + 0.07 * noise(std::cos(a) * 1.7 + c.x, std::sin(a) * 1.7 + c.z, 12) + 0.025 * noise(std::cos(a) * 6 + c.z, std::sin(a) * 6, 13)));
			if (r > 2.6) continue;
			float &h = z[(size_t)y * N + x];
			if (r < 1) {
				double bowl = r * r * (great ? 1 : 0.75 + 0.25 * r * r);
				double shape = -depth + (depth + lip) * bowl;
				if (great) {
					// A level floor, steps where the wall slid down, and a peak in the middle.
					double wall = smooth(0.56, 1.0, r);
					double stepped = wall + 0.045 * std::sin(wall * 3 * 2 * M_PI) * smooth(1, 0.9, wall);
					shape = -depth + (depth + lip) * stepped;
					double top = smooth(0.24, 0.0, r + 0.05 * fbm(wx * 0.03, wz * 0.03, 8, 3));
					shape += depth * 0.62 * top;
				}
				double over = c.fresh * 0.8 * (1 - std::pow(r, 6));
				h = mix(h, mean, over) + shape;
			} else {
				double fall = std::pow(r, -3.4) * smooth(2.6, 1.6, r);
				h += lip * fall * (1 + (great ? 0.5 : 0.25) * fbm(wx * 9 / R, wz * 9 / R, 41, 2));
			}
		}
}

static Field moon(const Field &coast) {
	Field z = fill(N, [&](double x, double wz) { return 15 * fbm(x * 0.0021, wz * 0.0021, 33, 3); });
	const Place &lair = plan.lairs[0];

	// Mountains, thrown up by whatever dug the great plains. A broken ring of them near the
	// edge of the map, and a few further in.
	vector<Drift> drifts;
	for (int k = 0; k < 46; k++) {
		double a = (k + 0.6 * unit(k, 1, 7)) / 46 * 2 * M_PI, big = smooth(-0.25, 0.35, noise(std::cos(a) * 1.4, std::sin(a) * 1.4, 19));
		double r = mix(1880, 2230, unit(k, 2, 7));
		drifts.push_back({ORIGIN + std::cos(a) * r, std::sin(a) * r, mix(210, 330, unit(k, 3, 7)), mix(130, 210, unit(k, 4, 7)), a + 1.57 + (unit(k, 5, 7) - 0.5), (70 + 270 * big) * mix(0.7, 1.1, unit(k, 6, 7))});
	}
	const double inner[][5] = {{-960, -520, 250, 150, 105}, {560, -930, 190, 130, 80}, {980, 760, 220, 130, 95}, {250, 1010, 170, 130, 70}, {-560, 1060, 200, 130, 85}};
	for (auto &d : inner) drifts.push_back({ORIGIN + d[0], d[1], d[2], d[3], unit((int)d[0], 1, 3) * 3, d[4]});
	Field room = fill(N, [&](double x, double wz) {
		return outOf(plan.cities, x, wz, 150, 420) * outOf(plan.towns, x, wz, 60, 240) * outOf(plan.lairs, x, wz, 0, 170) * outOf(plan.wilds, x, wz, -120, 60)
			* smooth(90, 280, nearestRoad(x, wz)) * mix(0.35, 1, smooth(60, 260, nearestWay(x, wz)));
	});
	Field rise = fill(N, [&](double x, double wz) {
		double bx = x + 170 * fbm(x * 0.0026, wz * 0.0026, 51, 2) + 50 * fbm(x * 0.008, wz * 0.008, 55, 3), best = 0, rest = 0;
		double bz = wz + 170 * fbm(x * 0.0026, wz * 0.0026, 53, 2) + 50 * fbm(x * 0.008, wz * 0.008, 59, 3);
		for (auto &d : drifts) {
			double dx = bx - d.x, dz = bz - d.z, c = std::cos(d.turn), s = std::sin(d.turn);
			double r = std::hypot((dx * c + dz * s) / d.wide, (dz * c - dx * s) / d.deep);
			if (r > 1.6) continue;
			// Straight sides, a round top and a foot that runs out on to the plain.
			double h = d.high * std::pow(smooth(1.6, 0.0, r), 1.35);
			if (h > best) rest = std::max(rest, best), best = h;
			else rest = std::max(rest, h);
		}
		return best + rest * 0.3;
	});
	for (size_t i = 0; i < z.size(); i++) z[i] += rise[i] * room[i] * (1 + 0.16 * fbm((i % N) * 0.05, (i / N) * 0.05, 57, 3));

	// The biggest first, so that small ones lie on top of large ones.
	struct Size { double from, to; int count; };
	const Size sizes[] = {{190, 300, 7}, {95, 185, 34}, {48, 92, 150}, {24, 46, 800}, {12, 23, 4200}};
	int salt = 100;
	for (auto &s : sizes) {
		int made = 0;
		salt++;
		for (int k = 0; k < s.count * 40 && made < s.count; k++) {
			double R = s.from + (s.to - s.from) * std::pow(unit(k, 1, salt), 2.2);
			double x = ORIGIN + (unit(k, 2, salt) * 2 - 1) * 2350, wz = (unit(k, 3, salt) * 2 - 1) * 2350;
			if (std::hypot(x - ORIGIN, wz) > 2380) continue;
			bool clear = true;
			for (auto &p : plan.cities) clear = clear && std::hypot(x - p.x, wz - p.z) > p.radius + 150 + R * 1.2;
			for (auto &p : plan.towns) clear = clear && std::hypot(x - p.x, wz - p.z) > p.radius + 30 + R * 1.25;
			for (auto &p : plan.lairs) clear = clear && std::hypot(x - p.x, wz - p.z) > (R > 46 ? p.radius * 0.96 + R * 1.2 : 250 + R);
			for (auto &p : plan.wilds) clear = clear && std::hypot(x - p.x, wz - p.z) > 150 + R * 1.3;
			if (!clear || nearestRoad(x, wz) < 34 + R * 1.15) continue;
			// Two great ones do not share a wall.
			for (auto &c : CRATERS)
				if (R > 90 && c.radius > 90 && std::hypot(x - c.x, wz - c.z) < (R + c.radius) * (R > 185 ? 1.25 : 0.8)) clear = false;
			if (!clear) continue;
			double age = unit(k, 4, salt), fresh = R > 185 ? mix(0.6, 0.95, age) : age > 0.86 ? 1 : mix(0.12, 0.72, age * age);
			CRATERS.push_back({x, wz, R, fresh});
			made++;
		}
		printf("  %d craters up to %.0f\n", made, s.to);
	}

	// A dry channel that lava ran through once, like Hadley Rille.
	auto rille = [&](double x, double wz) {
		double best = 1e9, along = 0;
		double px = 0, pz = 0;
		for (int k = 0; k <= 60; k++) {
			double t = k / 60.0, a = 0.62 + 0.05 * std::sin(t * 9), r = mix(610, 1150, t), side = 62 * std::sin(t * 15) + 26 * std::sin(t * 31 + 1);
			double cx = ORIGIN + std::cos(a) * r - std::sin(a) * side, cz = std::sin(a) * r + std::cos(a) * side, u;
			if (k) {
				double d = segment(x, wz, px, pz, cx, cz, &u);
				if (d < best) best = d, along = t;
			}
			px = cx, pz = cz;
		}
		return 46 * smooth(74, 12, best) * smooth(0, 0.08, along) * smooth(1, 0.8, along) - 5 * smooth(110, 74, best) * smooth(74, 80, best);
	};
	Field channel = fill(N, rille);
	size_t next = 0;
	for (; next < CRATERS.size() && CRATERS[next].radius > 46; next++) strike(z, CRATERS[next]);
	blur(z, N, 2);
	for (size_t i = 0; i < z.size(); i++) z[i] -= channel[i] * room[i];

	// The great crater, which a kaiju wakes in: a level floor, one wall all round it, a gap
	// towards every city.
	double level = lair.y - 280;
	for (int y = 0; y < N; y++)
		for (int x = 0; x < N; x++) {
			double wx = ORIGIN - HALF + (x + 0.5) * STEP, wz = -HALF + (y + 0.5) * STEP;
			double r = std::hypot(wx - lair.x, wz - lair.z);
			if (r > lair.radius + 60) continue;
			float &h = z[(size_t)y * N + x];
			double curve = -((wx - ORIGIN) * (wx - ORIGIN) + wz * wz) / 24000;
			double rim = 330 + 24 * fbm(wx * 0.007, wz * 0.007, 27, 2);
			double wall = smooth(222, rim, r), steps = wall + 0.04 * std::sin(wall * 4 * 2 * M_PI) * smooth(1, 0.85, wall);
			double high = r < rim ? steps : std::pow(smooth(600, rim - 40, r), 1.7);
			high *= (100 + 34 * fbm(wx * 0.009, wz * 0.009, 28, 3)) * gorge(lair, wx, wz);
			h = mix(level - curve, h, smooth(rim, lair.radius + 50, r)) + high;
		}
	// Its wall stands straighter than the hills do, or each piece between two gaps would be one.
	Field steep = fill(N, [&](double x, double wz) { return 1.05 + 1.3 * smooth(470, 400, std::hypot(x - lair.x, wz - lair.z)); });
	slump(z, N, STEP, steep, 24);
	blur(z, N, 1);
	for (; next < CRATERS.size(); next++) strike(z, CRATERS[next]);

	Field shown = fill(N, [&](double x, double wz) { return 280 - ((x - ORIGIN) * (x - ORIGIN) + wz * wz) / 24000; });
	for (size_t i = 0; i < z.size(); i++) shown[i] += z[i];
	airColour = {0.01, 0.01, 0.015}, skyTop = {0, 0, 0}, airReach = 1e9;
	sunX = -0.75, sunY = 0.40, sunZ = 0.30, ambientLight = 0.10;
	Scene scene(shown, paintMoon);
	scene.top(folder + "/moon_top.ppm");
	scene.view(folder + "/moon_1.ppm", ORIGIN - 900, 420, 1000, ORIGIN, 230, -300);
	scene.view(folder + "/moon_2.ppm", ORIGIN + 1100, 330, -300, ORIGIN + 2100, 180, -900);
	scene.view(folder + "/moon_3.ppm", ORIGIN + 520, 330, 260, ORIGIN + 1100, 180, 760);
	scene.view(folder + "/moon_5.ppm", ORIGIN + 620, 520, 620, ORIGIN, 270, 0);
	scene.view(folder + "/moon_4.ppm", ORIGIN - 1900, 260, 300, ORIGIN - 1300, 150, 1500);
	return z;
}
