// The sea floor, after pictures of reefs: open sand in long low waves, reefs that stand up
// out of it with sheer sides and flat tops, pinnacles in crowds, and walls all round that
// go up out of sight, worn into buttresses.

static double wayOut(double x, double z) { return smooth(90, 250, nearestWay(x, z)); }

static Look paintDeep(double x, double z, double h, double slope, double bend) {
	double rough = fbm(x * 0.02, z * 0.02, 6, 3);
	Look sand = lookMix({0.62, 0.63, 0.50}, {0.52, 0.56, 0.46}, smooth(-0.3, 0.3, fbm(x * 0.004, z * 0.004, 3, 3)));
	Look rock = lookMix({0.23, 0.25, 0.26}, {0.33, 0.32, 0.28}, smooth(-0.3, 0.3, rough));
	Look coral = lookMix({0.58, 0.30, 0.30}, {0.42, 0.42, 0.20}, smooth(-0.2, 0.2, fbm(x * 0.03, z * 0.03, 9, 2)));
	Look c = lookMix(sand, rock, smooth(0.42, 0.66, slope + rough * 0.25));
	if (h > 72 && slope < 0.9) c = lookMix(c, coral, 0.75 * smooth(-0.1, 0.15, rough + 0.1));
	return c;
}

static Field deep(const Field &coast) {
	const Place &rift = plan.lairs[0];
	// The walls, and the crags round the rift, cut by water as mountains are.
	Field z;
	int last = 0;
	const int sizes[] = {N / 6, N / 3, N};
	const int rounds[] = {160, 90, 45};
	auto floorAt = [&](double x, double wz) { return 30 + 16 * fbm(x * 0.0017, wz * 0.0017, 61, 3); };
	for (int level = 0; level < 3; level++) {
		int n = sizes[level];
		double cell = 2 * HALF / n;
		Field edge = resize(coast, N, n), plain = fill(n, floorAt);
		Field cone = fill(n, [&](double x, double wz) {
			double r = std::hypot(x - rift.x, wz - rift.z) + 30 * fbm(x * 0.006, wz * 0.006, 77, 2);
			return smooth(248, 350, r) * smooth(620, 385, r) * gorge(rift, x, wz);
		});
		Field rise((size_t)n * n);
		vector<uint8_t> still((size_t)n * n);
		for (int y = 0; y < n; y++)
			for (int x = 0; x < n; x++) {
				size_t i = (size_t)y * n + x;
				double wx = ORIGIN - HALF + (x + 0.5) * cell, wz = -HALF + (y + 0.5) * cell;
				double wall = smooth(240 + 170 * fbm(wx * 0.0022, wz * 0.0022, 14, 2), -160, edge[i]) * outOf(plan.cities, wx, wz, 90, 260) * outOf(plan.towns, wx, wz, 40, 160);
				double push = std::max(1.15 * wall, 0.80 * cone[i]);
				rise[i] = 50 * push;
				still[i] = push < 0.004;
			}
		Field hard = fill(n, [&](double x, double wz) { return 1.0 + 0.5 * fbm(x * 0.004, wz * 0.004, 31, 2); });
		z = level ? resize(z, last, n) : plain;
		for (size_t i = 0; i < z.size(); i++)
			if (still[i]) z[i] = plain[i];
			else if (!level) z[i] += unit((int)i, 0, 5) * 2;
		Rain rain(n, cell);
		for (int r = 0; r < rounds[level]; r++) rain.cut(z, rise, still, hard, 0.40, 36);
		last = n;
	}
	// Past the edge nobody sees more than that there is a wall.
	for (float &v : z) v = v > 260 ? 260 + 190 * (1 - std::exp(-(v - 260) / 420)) : v;

	Field room = fill(N, [&](double x, double wz) {
		return outOf(plan.cities, x, wz, 120, 240) * outOf(plan.towns, x, wz, 20, 110) * outOf(plan.lairs, x, wz, -40, 90) * outOf(plan.wilds, x, wz, -110, 0)
			* smooth(54, 130, nearestRoad(x, wz)) * wayOut(x, wz);
	});
	// Reefs: two storeys of old coral, with gullies of sand running in between.
	Field reef = fill(N, [&](double x, double wz) {
		double bx = x + 90 * fbm(x * 0.004, wz * 0.004, 21, 3), bz = wz + 90 * fbm(x * 0.004, wz * 0.004, 22, 3);
		double body = fbm(bx * 0.0028, bz * 0.0028, 23, 3) + 0.05 * noise(x * 0.035, wz * 0.035, 24);
		double top = 34 + 22 * fbm(x * 0.0035, wz * 0.0035, 25, 2);
		double h = smooth(0.08, 0.125, body) * top + smooth(0.21, 0.255, body) * 30 + smooth(0.34, 0.38, body) * 28;
		// Lumps on the top, where the coral is growing now.
		return h + smooth(0.11, 0.19, body) * 10 * std::fabs(fbm(x * 0.03, wz * 0.03, 26, 3)) * 2;
	});
	// Pinnacles, in crowds.
	struct Tower { double x, z, wide, high; };
	vector<Tower> towers;
	for (int k = 0; k < 9000 && towers.size() < 260; k++) {
		double x = ORIGIN + (unit(k, 1, 6) * 2 - 1) * 2650, wz = (unit(k, 2, 6) * 2 - 1) * 2650;
		double crowd = fbm(x * 0.0024, wz * 0.0024, 46, 2);
		if (crowd < 0.12 && unit(k, 3, 6) > 0.03) continue;
		Tower t = {x, wz, mix(24, 62, std::pow(unit(k, 4, 6), 1.7)), 0};
		t.high = t.wide * mix(1.1, 3.0, unit(k, 5, 6)) * (0.8 + crowd);
		int i = (int)clamp((x - ORIGIN + HALF) / STEP, 0, N - 1), j = (int)clamp((wz + HALF) / STEP, 0, N - 1);
		if (room[(size_t)j * N + i] < 0.9 || coast[(size_t)j * N + i] < 260) continue;
		towers.push_back(t);
	}
	printf("  %d pinnacles\n", (int)towers.size());
	Field spires((size_t)N * N);
	for (auto &t : towers) {
		int reach = (int)(t.wide * 2.6 / STEP) + 1, cx = (int)((t.x - ORIGIN + HALF) / STEP), cy = (int)((t.z + HALF) / STEP);
		for (int y = std::max(0, cy - reach); y <= std::min(N - 1, cy + reach); y++)
			for (int x = std::max(0, cx - reach); x <= std::min(N - 1, cx + reach); x++) {
				double wx = ORIGIN - HALF + (x + 0.5) * STEP, wz = -HALF + (y + 0.5) * STEP;
				double r = std::hypot(wx - t.x, wz - t.z) / t.wide * (1 + 0.75 * fbm(wx * 0.028, wz * 0.028, 48, 3));
				// Broken off at different heights, with a ledge or two on the way up.
				double top = 1 - 0.34 * smooth(-0.1, 0.12, fbm(wx * 0.03 + t.x, wz * 0.03, 49, 2)) + 0.10 * fbm(wx * 0.06, wz * 0.06, 50, 2);
				double h = t.high * (0.62 * smooth(0.98, 0.80, r) + 0.24 * smooth(1.45, 1.22, r) + 0.14 * smooth(2.3, 1.2, r)) * top;
				float &s = spires[(size_t)y * N + x];
				s = std::max(s, (float)h) + 0.12f * std::min(s, (float)h);
			}
	}
	for (size_t i = 0; i < z.size(); i++) {
		double wx = ORIGIN - HALF + (i % N + 0.5) * STEP, wz = -HALF + (i / N + 0.5) * STEP;
		double inside = smooth(120, 300, coast[i]);
		z[i] += (std::max(reef[i], spires[i]) + 0.25f * std::min(reef[i], spires[i])) * room[i] * inside;
		// Long waves of sand across the current.
		double calm = outOf(plan.cities, wx, wz, 40, 160) * outOf(plan.towns, wx, wz, 0, 90) * smooth(1, 0, (reef[i] + spires[i]) / 12);
		double along = wx * 0.86 + wz * 0.5 + 70 * fbm(wx * 0.003, wz * 0.003, 71, 3);
		z[i] += calm * 2.6 * (1 - std::fabs(std::sin(along * M_PI / 74)) * 1.6) * smooth(-0.35, 0.2, fbm(wx * 0.0016, wz * 0.0016, 72, 2));
	}
	Field steep = fill(N, [&](double x, double wz) { return 4.6 + 1.6 * fbm(x * 0.008, wz * 0.008, 88, 2); });
	slump(z, N, STEP, steep, 8);

	airColour = {0.03, 0.22, 0.36}, skyTop = {0.10, 0.42, 0.56}, airReach = 1150;
	sunX = -0.4, sunY = 0.8, sunZ = -0.4, ambientLight = 0.55;
	Scene scene(z, paintDeep);
	scene.top(folder + "/deep_top.ppm");
	scene.view(folder + "/deep_1.ppm", ORIGIN + 500, 190, -1300, ORIGIN + 1100, 40, -700);
	scene.view(folder + "/deep_2.ppm", ORIGIN - 700, 150, 500, ORIGIN - 1300, 60, 200);
	scene.view(folder + "/deep_3.ppm", ORIGIN + 1500, 170, 700, ORIGIN + 2300, 120, 1400);
	scene.view(folder + "/deep_4.ppm", ORIGIN + 900, 170, 700, ORIGIN + 200, 80, 100);
	return z;
}
