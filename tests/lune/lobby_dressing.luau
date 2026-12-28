--!strict

-- The scenery on the lobby deck (server/World/LobbyDressingPlan): that it leaves the way
-- from the arrival ring to the pad clear, stands on no station that was there before,
-- stays inside the rails, does not flicker where paint lies on paint, and costs no more
-- parts and lights than it was given. The deck it is checked against is the real one:
-- LobbyDeck is run here with stand-ins for what Studio would give it.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/lobby_dressing.luau
-- With `dump` after the name it prints the whole layout as JSON, to draw a picture from.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local Enum = roblox.Enum

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

-- As much of an Instance as LobbyDeck asks of one. Everything made is kept in `made`.
local made = {} :: { any }
local function thing(class: string): any
	local self = { ClassName = class, children = {} } :: any
	function self.IsA(_: any, name: string): boolean
		return name == class or (name == "BasePart" and (class == "Part" or class == "MeshPart"))
	end
	function self.GetChildren(it: any): { any }
		return it.children
	end
	function self.SetAttribute() end
	function self.FindFirstChild(): any
		return nil
	end
	table.insert(made, self)
	return setmetatable(self, {
		__newindex = function(it: any, key: string, value: any)
			rawset(it, key, value)
			if key == "Parent" and type(value) == "table" and value.children then
				table.insert(value.children, it)
			end
		end,
	})
end

-- `ReplicatedStorage.Shared.World.PropPieces` is the name PropPieces, to look a module up by.
local function path(name: string): any
	return setmetatable({ name = name }, {
		__index = function(_: any, key: string): any
			return path(key)
		end,
	})
end

local contractSource = fs.readFile("src/shared/LobbyContract.luau")
local padRadius = tonumber(string.match(contractSource, "PadRadius = ([%d%.]+)"))
assert(padRadius, "LobbyContract no longer says how wide the pad is")

local placed = {} :: { any }
local function place(name: string, frame: any, parent: any, scale: number?): any
	local prop = thing("MeshPart")
	prop.Name, prop.frame, prop.scale = name, frame, scale or 1
	prop.Parent = parent
	table.insert(placed, prop)
	return prop
end
local modules: { [string]: any } = {
	Faces = { Shout = "Shout", Body = "Body" },
	KaijuRoster = { Order = {} },
	LobbyContract = setmetatable({ PadRadius = padRadius }, {
		__index = function(_: any, key: string): string
			return key
		end,
	}),
	PropPieces = {
		Place = place,
		PlaceLit = function(
			name: string,
			frame: any,
			parent: any,
			_: any,
			scale: number?
		): (any, any)
			return place(name, frame, parent, scale), place(`{name}_Glow`, frame, parent, scale)
		end,
	},
	TutorialRules = {
		BoardPages = 3,
		Accent = { Kaiju = Color3.new(1, 0, 0), Commander = Color3.new(1, 1, 0) },
		Title = { Kaiju = "K", Commander = "C" },
		Pages = function(): { any }
			local page = { image = "", title = "t", short = "s" }
			return { page, page, page }
		end,
	},
}
for index = 1, 4 do
	modules.KaijuRoster.Order[index] =
		{ name = `k{index}`, title = "t", accent = Color3.new(1, 1, 1) }
end

local function load(file: string, extra: { [string]: any }): any
	local environment: { [string]: any } = {
		math = math,
		table = table,
		string = string,
		tostring = tostring,
		type = type,
		Vector3 = Vector3,
		Vector2 = roblox.Vector2,
		CFrame = CFrame,
		Color3 = Color3,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = Enum,
	}
	for key, value in extra do
		environment[key] = value
	end
	return luau.load(fs.readFile(file), { debugName = file, environment = environment })() :: any
end

local LobbyDeck = load("src/server/World/LobbyDeck.luau", {
	workspace = thing("Workspace"),
	Instance = { new = thing },
	game = {
		GetService = function(_: any, name: string): any
			return if name == "CollectionService" then { AddTag = function() end } else path(name)
		end,
	},
	require = function(what: any): any
		return assert(
			modules[what.name],
			`LobbyDeck asks for {what.name}, which this test has not got`
		)
	end,
})
local Plan = load("src/server/World/LobbyDressingPlan.luau", {})

local deck = LobbyDeck.Build(CFrame.new())
local old = table.clone(made)
local plan = Plan.Plan({
	arrival = deck.spawn.CFrame.Position * Vector3.new(1, 0, 1),
	pad = deck.pad,
	plinths = deck.plinths,
})

-- What something covers of the deck, seen from above, and from how low to how high.
type Shape = { name: string, outline: { any }, low: number, high: number, color: any, kind: string }

local function hull(points: { any }): { any }
	table.sort(points, function(a, b)
		return if a.X == b.X then a.Z < b.Z else a.X < b.X
	end)
	local function turn(o: any, a: any, b: any): number
		return (a.X - o.X) * (b.Z - o.Z) - (a.Z - o.Z) * (b.X - o.X)
	end
	local function half(from: number, to: number, step: number): { any }
		local chain = {}
		for index = from, to, step do
			local point = points[index]
			while #chain >= 2 and turn(chain[#chain - 1], chain[#chain], point) <= 0 do
				table.remove(chain)
			end
			table.insert(chain, point)
		end
		table.remove(chain)
		return chain
	end
	local lower, upper = half(1, #points, 1), half(#points, 1, -1)
	table.move(upper, 1, #upper, #lower + 1, lower)
	return lower
end

local function circle(middle: any, radius: number): { any }
	local points = {}
	for index = 1, 20 do
		local angle = index * math.pi / 10
		table.insert(points, middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius)
	end
	return points
end

local function boxShape(
	name: string,
	size: any,
	frame: any,
	round: boolean,
	color: any,
	kind: string
): Shape
	local low, high = math.huge, -math.huge
	local corners = {}
	for _, x in { -0.5, 0.5 } do
		for _, y in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				local corner = frame * Vector3.new(size.X * x, size.Y * y, size.Z * z)
				low, high = math.min(low, corner.Y), math.max(high, corner.Y)
				table.insert(corners, corner * Vector3.new(1, 0, 1))
			end
		end
	end
	-- A cylinder runs along its own X. Upright, it covers a circle.
	local outline = if round and math.abs(frame.RightVector.Y) > 0.99
		then circle(frame.Position * Vector3.new(1, 0, 1), size.Y / 2)
		else hull(corners)
	return { name = name, outline = outline, low = low, high = high, color = color, kind = kind }
end

-- Whether two outlines, neither with a dent in it, share any ground.
local function overlap(a: { any }, b: { any }): boolean
	for _, outline in { a, b } do
		for index, from in outline do
			local to = outline[index % #outline + 1]
			local across = Vector3.new(-(to.Z - from.Z), 0, to.X - from.X)
			local aLow, aHigh, bLow, bHigh = math.huge, -math.huge, math.huge, -math.huge
			for _, point in a do
				local along = point:Dot(across)
				aLow, aHigh = math.min(aLow, along), math.max(aHigh, along)
			end
			for _, point in b do
				local along = point:Dot(across)
				bLow, bHigh = math.min(bLow, along), math.max(bHigh, along)
			end
			if aHigh <= bLow + 1e-4 or bHigh <= aLow + 1e-4 then
				return false
			end
		end
	end
	return true
end

local function isFlat(shape: Shape): boolean
	return shape.high <= Plan.PaintTop
end

-- Ours: every piece, and every prop as the box its model fills.
local ours = {} :: { Shape }
for _, piece in plan.pieces do
	local kind = if piece.on == "Plinth" then "rock" elseif piece.hidden then "solid" else "piece"
	table.insert(
		ours,
		boxShape(piece.name, piece.size, piece.frame, piece.shape == "Cylinder", piece.color, kind)
	)
end
for _, prop in plan.props do
	local known = Plan.Props[prop.prop]
	assert(known, `the plan does not say how big {prop.prop} is`)
	local kind = if prop.on == "Plinth" then "rock" else "prop"
	table.insert(
		ours,
		boxShape(
			prop.name,
			known.size * prop.scale,
			prop.frame * CFrame.new(known.middle * prop.scale),
			false,
			nil,
			kind
		)
	)
end

-- Theirs: what was on the deck before, apart from the floor it all stands on.
local FLOORS = { DeckFloor = true, GlassFloor = true }
local stations, oldPaint, rails = {} :: { Shape }, {} :: { Shape }, {} :: { Shape }
for _, part in old do
	if part.ClassName == "Part" and part.Size and part.CFrame and not FLOORS[part.Name] then
		local shape = boxShape(
			part.Name,
			part.Size,
			part.CFrame,
			part.Shape == Enum.PartType.Cylinder,
			part.Color,
			"station"
		)
		if part.Name == "RailBarrier" then
			table.insert(rails, shape)
		elseif isFlat(shape) and shape.low >= -0.01 then
			table.insert(oldPaint, shape)
		elseif part.CanCollide and shape.high > 0 then
			table.insert(stations, shape)
		end
	end
end

if process.args[1] == "dump" then
	local function plain(shapes: { Shape }): { any }
		local out = {}
		for _, shape in shapes do
			local outline = {}
			for _, point in shape.outline do
				table.insert(outline, { point.X, point.Z })
			end
			local color = shape.color
			table.insert(out, {
				name = shape.name,
				kind = shape.kind,
				outline = outline,
				low = shape.low,
				high = shape.high,
				color = if color then { color.R, color.G, color.B } else nil,
			})
		end
		return out
	end
	local lights = {}
	for _, light in plan.lights do
		local at, to = light.frame.Position, light.frame.LookVector
		local entry = { name = light.name, range = light.range, at = { at.X, at.Y, at.Z } } :: any
		entry.to = { to.X, to.Y, to.Z }
		table.insert(lights, entry)
	end
	print(serde.encode("json", {
		ours = plain(ours),
		stations = plain(stations),
		oldPaint = plain(oldPaint),
		rails = plain(rails),
		lights = lights,
		pad = { deck.pad.X, deck.pad.Z, padRadius },
		arrival = { deck.spawn.CFrame.Position.X, deck.spawn.CFrame.Position.Z },
	}))
	process.exit(0)
end

local arrival = deck.spawn.CFrame.Position * Vector3.new(1, 0, 1)
local pad = deck.pad * Vector3.new(1, 0, 1)

test("the deck it is checked against is the one in the game", function()
	assert(#stations > 30, `only {#stations} solid things were found on the deck`)
	assert(#oldPaint >= 10, `only {#oldPaint} painted things were found on the deck`)
	assert(#rails == 8, `{#rails} rails were found`)
	assert(#deck.plinths == 4, "the deck has not got four plinths")
end)

test("it costs no more parts and lights than it was given", function()
	local parts = Plan.Count(plan)
	assert(parts <= Plan.MostParts, `{parts} parts, and {Plan.MostParts} were allowed`)
	assert(parts > 150, `only {parts} parts: a section is missing`)
	assert(#plan.lights <= Plan.MostLights, `{#plan.lights} lights`)
	local shadows = 0
	for _, light in plan.lights do
		shadows += if light.shadows then 1 else 0
	end
	assert(shadows <= Plan.MostShadowLights, `{shadows} lights throw shadows`)
	print(`        {parts} parts, {#plan.lights} lights, {shadows} with shadows`)
end)

test("the pad has the brightest light, and it points at the pad", function()
	local brightest, padLight = 0, nil :: any
	for _, light in plan.lights do
		if light.name == "PadLight" then
			padLight = light
		else
			brightest = math.max(brightest, light.brightness)
		end
	end
	assert(padLight, "there is no light on the pad")
	assert(padLight.brightness >= brightest * 2, "another light is nearly as bright as the pad's")
	local to = (deck.pad - padLight.frame.Position).Unit
	assert(to:Dot(padLight.frame.LookVector) > 0.99, "the pad's light looks somewhere else")
end)

test("nothing stands in the way from the arrival ring to the pad", function()
	local half = Plan.WalkwayHalfWidth
	local far, near = pad.Z - padRadius, arrival.Z + 10.5
	local way = {
		Vector3.new(-half, 0, far),
		Vector3.new(half, 0, far),
		Vector3.new(half, 0, near),
		Vector3.new(-half, 0, near),
	}
	local onPad, onRing = circle(pad, padRadius + 2), circle(arrival, 12)
	for _, shape in ours do
		if not isFlat(shape) and shape.low < Plan.HeadRoom then
			for _, ground in { way, onPad, onRing } do
				assert(not overlap(shape.outline, ground), `{shape.name} is in the way`)
			end
		end
	end
end)

test("no paint lies on the pad or the ring that people arrive on", function()
	local onPad, onRing = circle(pad, padRadius), circle(arrival, 10.5)
	for _, shape in ours do
		if isFlat(shape) then
			assert(not overlap(shape.outline, onPad), `{shape.name} is painted over the pad`)
			assert(not overlap(shape.outline, onRing), `{shape.name} is painted over the ring`)
		end
	end
end)

test("nothing stands on a station that was there before", function()
	for _, shape in ours do
		if not isFlat(shape) and shape.kind ~= "rock" then
			for _, station in stations do
				if shape.low < station.high and station.low < shape.high then
					assert(
						not overlap(shape.outline, station.outline),
						`{shape.name} is in {station.name}`
					)
				end
			end
		end
	end
end)

test("everything is inside the rails", function()
	for _, shape in ours do
		for _, rail in rails do
			assert(not overlap(shape.outline, rail.outline), `{shape.name} goes through a rail`)
		end
		for _, point in shape.outline do
			assert(
				math.abs(point.X) < 95 and math.abs(point.Z) < 65,
				`{shape.name} hangs over the edge of the deck`
			)
		end
	end
end)

test("paint on paint is a coat apart, so that neither flickers", function()
	local function apart(a: Shape, b: Shape)
		if math.abs(a.high - b.high) < 0.05 and overlap(a.outline, b.outline) then
			error(`{a.name} and {b.name} lie in each other at {a.high}`)
		end
	end
	local paint = {}
	for _, shape in ours do
		if isFlat(shape) then
			table.insert(paint, shape)
			for _, other in oldPaint do
				apart(shape, other)
			end
		end
	end
	assert(#paint > 80, `only {#paint} pieces of paint`)
	for index, shape in paint do
		assert(shape.high >= 0.05, `{shape.name} is too thin to stay above the deck`)
		for later = index + 1, #paint do
			-- The same paint twice is one patch of paint.
			if paint[later].color ~= shape.color then
				apart(shape, paint[later])
			end
		end
	end
end)

test("the rocks are round their plinths and not in front of the names", function()
	local rocks = 0
	for _, shape in ours do
		if shape.kind == "rock" then
			rocks += 1
			local nearest, front = math.huge, 0
			local middle = Vector3.zero
			for _, point in shape.outline do
				middle += point / #shape.outline
			end
			for _, plinth in deck.plinths do
				local offset = (middle - plinth.Position) * Vector3.new(1, 0, 1)
				if offset.Magnitude < nearest then
					nearest = offset.Magnitude
					front = offset.Unit:Dot(plinth.LookVector)
				end
			end
			assert(nearest > 11 and nearest < 19, `{shape.name} is {nearest} from its plinth`)
			assert(front < 0.6, `{shape.name} is in front of a name`)
			assert(
				shape.high < 8,
				`{shape.name} is {shape.high} high, as high as the kaiju's knees`
			)
		end
	end
	assert(rocks >= 16, `only {rocks} rocks`)
end)

test("every model it asks for is in the props, at the size it reckons with", function()
	local sizes = {} :: { [string]: any }
	local function walk(list: { any })
		for _, item in list do
			if item:IsA("MeshPart") then
				sizes[item.Name] = item
			end
			walk(item:GetChildren())
		end
	end
	walk(roblox.deserializeModel(fs.readFile("src/world/Props.rbxm")))
	for _, prop in plan.props do
		local real, known = sizes[prop.prop], Plan.Props[prop.prop]
		assert(real, `there is no prop called {prop.prop}`)
		assert((real.Size - known.size).Magnitude < 0.2, `{prop.prop} is {real.Size}`)
		local pivot = real.PivotOffset.Position
		local middle = Vector3.new(pivot.X, -pivot.Y, pivot.Z)
		assert((middle - known.middle).Magnitude < 0.2, `the middle of {prop.prop} is at {middle}`)
	end
end)

test("what moves says how, and little of it does", function()
	local moving = 0
	for _, list in { plan.pieces, plan.props } :: { { any } } do
		for _, item in list do
			local moves = item.moves
			if moves then
				moving += 1
				assert(moves.kind == "Turns" or moves.kind == "Waves", `{item.name} moves oddly`)
				assert(moves.rate > 0 and moves.rate < 8, `{item.name} moves at {moves.rate}`)
				assert(not item.collide, `{item.name} moves and can be walked into`)
			end
		end
	end
	assert(moving >= 3 and moving <= 12, `{moving} things move`)
end)

test("only big things can be walked into", function()
	for _, piece in plan.pieces do
		if piece.collide then
			local size = piece.size
			assert(
				math.max(size.X, size.Y, size.Z) >= 3,
				`{piece.name} is small and can be walked into`
			)
		end
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
