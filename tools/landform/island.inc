// The island: Kauai's fluted walls along the coast, a snowy range in the south-west, and
// open country between, where everybody lives.

struct Range { double ax, az, bx, bz, wide, high; };
static const Range RANGES[] = {
	{-3350, -1150, -2350, -2350, 760, 1.00},
	{-2350, -2350, -1350, -3250, 700, 0.86},
	{-3350, 1500, -2450, 2450, 780, 1.12},
	{-2450, 2450, -1000, 3050, 760, 1.05},
	{1150, -3150, 2300, -2700, 640, 0.80},
	{2300, -2700, 3150, -1700, 620, 0.72},
	{1350, 2850, 2150, 2950, 560, 0.62},
	{2750, 900, 3500, 1700, 560, 0.66},
	{-1500, 300, -1750, 700, 360, 0.42},
	{1300, -700, 1500, -1100, 330, 0.40},
	{-700, 1700, -300, 1500, 330, 0.36},
	{-900, -1000, -700, -1750, 330, 0.42},
	{350, -1900, 700, -2100, 320, 0.34},
};

static Look paintIsland(double x, double z, double h, double slope, double bend) {
	double rough = fbm(x * 0.017, z * 0.017, 44, 2);
	Look grass = lookMix({0.33, 0.42, 0.19}, {0.45, 0.45, 0.23}, smooth(-0.4, 0.5, fbm(x * 0.0022, z * 0.0022, 9, 3)));
	Look rock = lookMix({0.42, 0.37, 0.32}, {0.52, 0.42, 0.33}, smooth(-0.3, 0.4, fbm(x * 0.01, z * 0.01 + h * 0.03, 5, 3)));
	double bare = slope - bend * 0.22 + rough * 0.25 + std::max(0.0, h - 260) / 420;
	// Green climbs further up low hills than high ones.
	double hold = 0.26 * smooth(300, 40, h);
	Look c = lookMix(grass, rock, smooth(0.80 + hold, 1.04 + hold, bare));
	double fire = std::hypot(x - 430, z - 300);
	if (fire < 620) c = lookMix(c, {0.17, 0.16, 0.17}, smooth(620, 480, fire + rough * 90));
	if (slope < 1.05 && h < 300 && std::hypot(x - 430, z - 300) > 600 && h > 8 && fbm(x * 0.004, z * 0.004, 71, 3) - bend * 0.05 > -0.02 && noise(x * 0.06, z * 0.06, 3) > -0.25)
		c = lookMix(c, {0.12, 0.21, 0.11}, 0.8 * smooth(1.0 + hold, 0.8, bare));
	if (x < 0 && z > 800 && h > 330 + rough * 70 + bend * 60 && slope < 1.3) c = {0.93, 0.95, 0.98};
	if (h < 6) c = {0.80, 0.73, 0.56};
	return c;
}

static Field island(const Field &coastFull, const Field &riverFull) {
	Field z;
	int last = 0;
	const int sizes[] = {N / 8, N / 4, N / 2, N};
	const int rounds[] = {200, 120, 70, 45};
	Field plain;
	const Place &peak = plan.lairs[plan.lairs[0].radius > 500 ? 0 : 1];
	for (int level = 0; level < 4; level++) {
		int n = sizes[level];
		double cell = 2 * HALF / n;
		Field coast = resize(coastFull, N, n), river = resize(riverFull, N, n);
		plain = fill(n, [&](double x, double wz) { return 17 + fbm(x * 0.0021, wz * 0.0021, 11, 4) * 20; });
		Field open = fill(n, [&](double x, double wz) {
			double v = outOf(plan.cities, x, wz, 70, 330) * outOf(plan.towns, x, wz, 40, 230) * outOf(plan.lairs, x, wz, 20, 260);
			v *= outOf(plan.wilds, x, wz, -60, 150);
			v *= smooth(80, 300, nearestRoad(x, wz));
			return v * smooth(110, 330, nearestWay(x, wz));
		});
		// Hills may come nearer to where people are, and stand in a kaiju's way.
		Field soft = fill(n, [&](double x, double wz) {
			double v = outOf(plan.cities, x, wz, 40, 200) * outOf(plan.towns, x, wz, 20, 150) * outOf(plan.lairs, x, wz, -20, 120);
			v *= outOf(plan.wilds, x, wz, -90, 60);
			return v * smooth(50, 190, nearestRoad(x, wz));
		});
		// The dead volcano: one ragged rim round a flat floor, high at the back and low at the
		// front, with a gorge through it towards each city.
		Field cone = fill(n, [&](double x, double wz) {
			double dx = x - peak.x, dz = wz - peak.z;
			double r = std::hypot(dx, dz) + 34 * fbm(x * 0.006, wz * 0.006, 77, 2);
			double turn = std::atan2(dz, dx);
			double crest = 0.82 + 0.34 * std::cos(turn - 0.6) + 0.34 * fbm(std::cos(turn) * 2.6, std::sin(turn) * 2.6, 78, 2);
			// Never level for long: teeth and notches along it, and shoulders that fall away
			// to each gorge. A level rim looks like a block somebody has sawn the top off.
			crest *= 1 + 0.6 * fbm(x * 0.0135, wz * 0.0135, 80, 3);
			crest *= 0.74 + 0.3 * lairWall(peak, 90, 270, x, wz);
			// A cliff on the inside, a sharp edge, and a side that runs out in a long foot.
			double cliff = std::pow(clamp((r - 288) / 88, 0, 1), 0.85);
			double flank = std::pow(clamp((705 - r) / 329, 0, 1), 1.55);
			return cliff * flank * crest * gorge(peak, x, wz);
		});
		Field rise(z.size());
		rise.resize((size_t)n * n);
		vector<uint8_t> still((size_t)n * n);
#pragma omp parallel for
		for (int y = 0; y < n; y++)
			for (int x = 0; x < n; x++) {
				size_t i = (size_t)y * n + x;
				double wx = -HALF + (x + 0.5) * cell, wz = -HALF + (y + 0.5) * cell;
				double push = 0;
				double bx = wx + fbm(wx * 0.0012, wz * 0.0012, 61, 3) * 420, bz = wz + fbm(wx * 0.0012, wz * 0.0012, 67, 3) * 420;
				for (auto &r : RANGES) push = std::max(push, r.high * std::pow(smooth(1.25, 0.15, segment(bx, bz, r.ax, r.az, r.bx, r.bz) / r.wide), 0.8));
				push *= 0.82 + 0.5 * fbm(wx * 0.0021, wz * 0.0021, 23, 3);
				double shore = smooth(-20, 130, coast[i]) * smooth(70, 330, river[i]);
				double hills = 0.15 * soft[i] * (0.35 + 0.65 * smooth(-0.35, 0.35, fbm(wx * 0.0009, wz * 0.0009, 37, 2)));
				double room = std::max(std::max(open[i] * push, hills) * shore, 0.98 * cone[i]);
				rise[i] = 50 * room;
				still[i] = room < 0.004;
			}
		Field hard = fill(n, [&](double x, double wz) { return 1.0 + 0.5 * fbm(x * 0.0035, wz * 0.0035, 31, 2); });
		if (level == 0) {
			z = plain;
			for (size_t i = 0; i < z.size(); i++) z[i] += unit((int)i, 0, 5) * 2;
		} else {
			z = resize(z, last, n);
			for (size_t i = 0; i < z.size(); i++)
				if (still[i]) z[i] = plain[i];
		}
		Rain rain(n, cell);
		for (int r = 0; r < rounds[level]; r++) rain.cut(z, rise, still, hard, 0.42, 42);
		last = n;
		float high = 0;
		for (float v : z) high = std::max(high, v);
		printf("  %d: highest %.1f\n", n, high);
	}
	float high = 0;
	for (float v : z) high = std::max(high, v);
	double scale = 640 / (high - 17.0);
	for (size_t i = 0; i < z.size(); i++) z[i] = plain[i] + (z[i] - plain[i]) * scale;
	Field steep = fill(N, [&](double x, double wz) { return 1.25 + 0.7 * fbm(x * 0.006, wz * 0.006, 88, 3); });
	// The walls of a crater stand straighter than a hill does.
	for (int y = 0; y < N; y++)
		for (int x = 0; x < N; x++) {
			double wx = -HALF + (x + 0.5) * STEP, wz = -HALF + (y + 0.5) * STEP;
			steep[(size_t)y * N + x] += 1.1 * smooth(470, 400, std::hypot(wx - peak.x, wz - peak.z));
		}
	slump(z, N, STEP, steep, 60);
	blunt(z, N, STEP, 1.05);

	// What the game makes of the coast, so that the pictures show it.
	Field shown = z;
	for (size_t i = 0; i < z.size(); i++) {
		double c = coastFull[i];
		if (riverFull[i] < 190) shown[i] = -11 + (shown[i] + 11) * smooth(26, 190, riverFull[i]);
		if (c < 90) shown[i] = -26 + (shown[i] + 26) * smooth(-70, 90, c);
	}
	seaLevel = 0;
	Scene scene(shown, paintIsland);
	scene.top(folder + "/island_top.ppm");
	scene.view(folder + "/island_1.ppm", -900, 330, -1500, -2600, 120, -2600);
	scene.view(folder + "/island_2.ppm", -1500, 220, 1300, -2600, 200, 2500);
	scene.view(folder + "/island_3.ppm", 1500, 260, 1500, 430, 100, 300);
	scene.view(folder + "/island_5.ppm", -500, 300, -120, 430, 60, 300);
	scene.view(folder + "/island_6.ppm", -1000, 150, 420, 430, 130, 300);
	scene.view(folder + "/island_7.ppm", 1500, 150, -500, 430, 130, 300);
	scene.view(folder + "/island_4.ppm", -4300, 260, -2900, -2400, 150, -2100);
	return z;
}
