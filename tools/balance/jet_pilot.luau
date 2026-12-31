--!nocheck

-- What a commander gets out of a jet: somebody of middling skill flies the real flight model
-- (JetFlight) at a kaiju, pass after pass, and what hits is counted. The pilot sees things a
-- quarter of a second late, points the nose a few degrees off and does not always boost.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/jet_pilot.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local JetFlight = luau.load(fs.readFile("src/shared/JetFlight.luau"), {
	debugName = "JetFlight",
	environment = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G }) :: any,
})()
local JetContract = luau.load(fs.readFile("src/shared/JetContract.luau"), {
	debugName = "JetContract",
	environment = setmetatable({
		Vector3 = Vector3,
		CFrame = CFrame,
		script = { Parent = { JetFlight = "JetFlight" } },
		require = function()
			return JetFlight
		end,
	}, { __index = _G }) :: any,
})()

local STEP = 1 / 60
local BODY = 20
-- Degrees the gun gives a thumb (JetController).
local ASSIST = 4.2
-- Both missiles, and how many of them arrive.
local MISSILES_HIT = 2 * 0.8
local CHEST = Vector3.new(0, 55, 0)
local WORLD = {
	floor = function()
		return 20
	end,
	ceiling = 430,
	keep = function(position)
		return Vector3.new(
			math.clamp(position.X, -2000, 2000),
			position.Y,
			math.clamp(position.Z, -2000, 2000)
		)
	end,
}

local function flight(skill: number, seed: number, seconds: number)
	math.randomseed(seed)
	local state =
		JetFlight.Begin(CFrame.lookAt(Vector3.new(0, 160, 700), Vector3.new(0, 160, 0)), 130)
	local late = math.round((0.32 - 0.2 * skill) / STEP)
	local wobble = 5 - 3.6 * skill
	local seen = {}
	local errX, errY = 0, 0
	local gun, missiles, passes, clear = 0, 0, 0, false
	local shotAt, missileAt = -9, -9
	local lock = JetContract.NoLock()
	local kaiju = Vector3.zero
	local away = false
	for tick = 1, math.round(seconds / STEP) do
		local now = tick * STEP
		kaiju += Vector3.new(math.sin(now * 0.05), 0, math.cos(now * 0.05)) * 18 * STEP
		local chest = kaiju + CHEST
		local offset = chest - state.frame.Position
		local distance = offset.Magnitude
		if not away and distance < 150 then
			away = true
			passes += 1
		elseif away and distance > 430 + 90 * skill then
			away = false
		end
		-- What it wants on the nose: the chest, or a place well past it and up.
		if tick % 20 == 0 then
			errX = (math.random() * 2 - 1) * wobble
			errY = (math.random() * 2 - 1) * wobble
		end
		local goal
		if away then
			local flat = state.frame.LookVector * Vector3.new(1, 0, 1)
			flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, 1)
			goal = flat
				+ Vector3.new(0, math.clamp((190 - state.frame.Position.Y) / 160, -0.4, 0.5), 0)
		else
			goal = CFrame.Angles(math.rad(errY), math.rad(errX), 0) * offset.Unit
		end
		local localGoal = state.frame:VectorToObjectSpace(goal.Unit)
		table.insert(seen, localGoal)
		local it = seen[math.max(1, #seen - late)]
		local off = math.acos(math.clamp(-it.Z, -1, 1))
		local over = math.atan2(it.X, it.Y)
		local input = { pitch = 0, roll = 0, yaw = 0, throttle = 0 }
		-- Leans over towards it and pulls, the wider it is the further, and steadies near it.
		local side, up = math.atan2(it.X, -it.Z), math.atan2(it.Y, -it.Z)
		local bank = JetFlight.Bank(state.frame)
		if off > math.rad(25) then
			input.roll = math.clamp(over * 1.2 - state.rolling * 0.22, -1, 1)
			input.pitch = if math.abs(over) < 0.9 then math.clamp(off * 2.4, 0, 1) else 0
		else
			-- What is to its side, as the level world has it.
			local flat = side * math.cos(bank) + up * math.sin(bank)
			local lean = math.clamp(flat * 6, -1.2, 1.2)
			input.roll = math.clamp((lean - bank) * 1.3 - state.rolling * 0.2, -1, 1)
			input.pitch = math.clamp(up * 5, -1, 1)
			input.yaw = math.clamp(side * 6, -1, 1)
		end
		if away then
			input.throttle = if skill > 0.3 then 1 else 0
		elseif distance < 330 then
			input.throttle = -skill
		end
		JetFlight.Step(state, input, WORLD, STEP)
		offset = chest - state.frame.Position
		distance = offset.Magnitude
		local nose = math.acos(math.clamp(state.frame.LookVector:Dot(offset.Unit), -1, 1))
		local reach = (JetContract.Gun.speed + state.speed) * JetContract.Gun.life
		if distance < reach and now - shotAt >= JetContract.Gun.seconds then
			-- Holds the button whenever the kaiju is about in front.
			if nose < math.rad(12) then
				shotAt = now
				if nose < math.max(math.rad(ASSIST), math.atan(BODY / distance)) then
					gun += JetContract.Gun.damage * JetContract.Gun.kaijuShare
				end
			end
		end
		local held = JetContract.Track(
			lock,
			if JetContract.Aim(state.frame, chest) then "kaiju" else nil,
			STEP
		)
		if held and now - missileAt > JetContract.Missile.seconds + (0.8 - 0.6 * skill) then
			missileAt = now
			missiles += JetContract.Missile.kaijuDamage * MISSILES_HIT
		end
	end
	return gun / seconds, missiles / seconds, passes / seconds * 60
end
for _, skill in { 0, 0.25, 0.5, 0.75, 1 } do
	local g, m, p, n = 0, 0, 0, 6
	for seed = 1, n do
		local a, b, c = flight(skill, seed, 120)
		g, m, p = g + a / n, m + b / n, p + c / n
	end
	print(
		string.format(
			"skill %.2f  gun %4.1f  missiles %4.1f  together %4.1f a second, %.1f passes a minute",
			skill,
			g,
			m,
			g + m,
			p
		)
	)
end
