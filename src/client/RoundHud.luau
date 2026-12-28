--!strict

-- Along the top of the screen: the clock, what is left of every city and, for whoever is
-- against it, the kaiju's name and health. What a kaiju has of its own is in its corner.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bar = require(script.Parent.Bar)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local HudScale = require(script.Parent.HudScale)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local GoOn = require(ReplicatedStorage.Shared.GoOn)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local Look = require(script.Parent.Look)
local MarkerLayer = require(script.Parent.MarkerLayer)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Types = require(ReplicatedStorage.Shared.Types)

local RoundHud = {}

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face
-- How long a city stays marked after the last blow to it.
local HIT_SECONDS = 5
local WIDTH = 480
local BOSS_HEIGHT = 60
local TILE, TILE_GAP = 44, 6
local CLOCK_WIDTH, DONE_WIDTH = 104, 232
-- How much larger the clock jumps with each second of the last minute.
local BEAT, BEAT_SECONDS = 1.18, 0.35

type Tile = {
	frame: Frame,
	skin: Look.Skin,
	icon: ImageLabel,
	bar: Bar.Bar,
	scratches: ImageLabel,
	lost: boolean,
}
export type RoundHud = {
	frame: Frame,
	SetClock: (words: string, urgent: boolean) -> (),
	-- The battle is finished with, and the clock is for the next one.
	SetDone: (done: boolean) -> (),
	Update: (snapshot: Types.RoundSnapshot) -> (),
}

local function text(parent: Instance, face: Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = face
	label.TextSize = size
	label.TextColor3 = color
	label.Text = ""
	label.Parent = parent
	return label
end

local function createTile(parent: Instance, index: number): Tile
	local frame = Instance.new("Frame")
	frame.Name = `City{index}`
	frame.LayoutOrder = index
	frame.Size = UDim2.fromOffset(TILE, TILE)
	frame.Parent = parent
	local skin = Look.Dress(frame, "Info")
	local icon = Look.Icon(frame, "City", TILE - 14)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.46)
	icon.ZIndex = 2
	local bar = Bar.New(frame, UDim2.new(0, 8, 1, -9), UDim2.new(1, -16, 0, 5))
	bar.frame.ZIndex = 3
	local scratches = Look.Shape(frame, "Scratches", C.Red)
	scratches.AnchorPoint = Vector2.new(0.5, 0.5)
	scratches.Position = UDim2.fromScale(0.5, 0.5)
	scratches.Size = UDim2.fromScale(1.25, 0.95)
	scratches.Rotation = -12
	scratches.ZIndex = 4
	return {
		frame = frame,
		skin = skin,
		icon = icon,
		bar = bar,
		scratches = scratches,
		lost = false,
	}
end

function RoundHud.New(parent: ScreenGui): RoundHud
	local holder = Instance.new("Frame")
	holder.Name = "TopBar"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 6)
	holder.Size = UDim2.fromOffset(WIDTH, 146)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	HudScale.Attach(holder, 0.64)

	-- What everybody but the kaiju is up against.
	local boss = Instance.new("Frame")
	boss.Name = "Kaiju"
	boss.Size = UDim2.new(1, 0, 0, BOSS_HEIGHT)
	boss.Parent = holder
	Look.Dress(boss, "Plate", C.Soot)
	MarkerLayer.KeepClear(boss)
	local head = Look.Icon(boss, "Kaiju", 42, C.Red)
	head.Position = UDim2.fromOffset(12, 7)
	local name = text(boss, Face.Plate, 24, C.White)
	name.Name = "Label"
	name.Position = UDim2.fromOffset(64, 7)
	name.Size = UDim2.new(1, -150, 0, 24)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local left = text(boss, Face.Plate, 24, C.White)
	left.Name = "Left"
	left.AnchorPoint = Vector2.new(1, 0)
	left.Position = UDim2.new(1, -18, 0, 7)
	left.Size = UDim2.fromOffset(80, 24)
	left.TextXAlignment = Enum.TextXAlignment.Right
	local health = Bar.New(boss, UDim2.fromOffset(66, 36), UDim2.new(1, -86, 0, 11))
	health.Set(1, C.Red, true)

	-- The clock and the cities: over each other for a kaiju, which has no bar above them,
	-- and side by side for the rest.
	local clock = Instance.new("Frame")
	clock.Name = "Timer"
	clock.AnchorPoint = Vector2.new(0.5, 0)
	clock.BackgroundTransparency = 1
	clock.Parent = holder
	local clockSkin = Look.Dress(clock, "Plate", C.White)
	local clockText = text(clock, Face.Plate, 28, C.Ink)
	clockText.Size = UDim2.new(1, 0, 1, -4)
	clockText.Text = "--:--"
	local clockInk = Look.Outline(clockText, 5)
	MarkerLayer.KeepClear(clock)

	local strip = Instance.new("Frame")
	strip.Name = "Cities"
	strip.AnchorPoint = Vector2.new(0.5, 0)
	strip.BackgroundTransparency = 1
	strip.Parent = holder
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, TILE_GAP)
	list.Parent = strip
	MarkerLayer.KeepClear(strip)
	local tiles = {} :: { Tile }

	-- What is being broken right now, and how much of it is left.
	local target = Instance.new("Frame")
	target.Name = "Target"
	target.AnchorPoint = Vector2.new(0.5, 0)
	target.Size = UDim2.fromOffset(230, 34)
	target.BackgroundTransparency = 1
	target.Visible = false
	target.Parent = holder
	local targetText = text(target, Face.Strong, 17, C.White)
	targetText.Name = "Label"
	targetText.Size = UDim2.new(1, 0, 0, 20)
	Look.Outline(targetText, 2.5)
	local targetBar = Bar.New(target, UDim2.fromOffset(0, 23), UDim2.new(1, 0, 0, 8))

	local shown = 0
	local isDone = false
	local function place()
		local isKaiju = PlayerRole.IsKaiju(player)
		local width = shown * (TILE + TILE_GAP) - TILE_GAP
		boss.Visible = not isKaiju and not isDone
		strip.Size = UDim2.fromOffset(math.max(0, width), TILE)
		clockSkin.image.Visible = not isKaiju
		clockInk.Enabled = isKaiju
		clockText.FontFace = if isKaiju then Face.Shout else Face.Plate
		clockText.TextSize = if isKaiju then 46 else 28
		if isKaiju then
			clock.Position = UDim2.fromScale(0.5, 0)
			clock.Size = UDim2.fromOffset(150, 48)
			strip.Position = UDim2.new(0.5, 0, 0, 52)
			target.Position = UDim2.new(0.5, 0, 0, 100)
			strip.Visible = true
			return
		end
		-- A phone only has room for the clock.
		strip.Visible = not HudScale.IsCompact()
		local row = if strip.Visible and shown > 0 then CLOCK_WIDTH + 10 + width else CLOCK_WIDTH
		clock.Size = UDim2.fromOffset(if isDone then DONE_WIDTH else CLOCK_WIDTH, 42)
		clock.Position = UDim2.new(
			0.5,
			if isDone then 0 else (CLOCK_WIDTH - row) / 2,
			0,
			if isDone then 0 else BOSS_HEIGHT + 5
		)
		strip.Position = UDim2.new(0.5, (row - width) / 2, 0, BOSS_HEIGHT + 4)
		target.Position = UDim2.new(0.5, 0, 0, BOSS_HEIGHT + 50)
	end
	HudScale.Bind(holder, place)
	Look.OnSide(holder, place)

	local lastHealth = {} :: { [string]: number }
	local hitAt = {} :: { [string]: number }
	local about = ""

	local function drawCities(snapshot: Types.RoundSnapshot)
		local cores = snapshot.coreSnapshots or {}
		local active = snapshot.phase == "Active"
		local count = if active then #cores else 0
		while #tiles < count do
			table.insert(tiles, createTile(strip, #tiles + 1))
		end
		for index, tile in tiles do
			tile.frame.Visible = index <= count
		end
		if count ~= shown then
			shown = count
			place()
		end
		local isKaiju = PlayerRole.IsKaiju(player)
		local mine = if PlayerRole.IsHuman(player)
			then player:GetAttribute("AssignedCityId")
			else nil
		local isRuin = GameMode.IsRuin()
		local now = os.clock()
		local hit: Types.CoreSnapshot? = nil
		local own: Types.CoreSnapshot? = nil
		for index, core in cores do
			-- Of both, so that a station that falls counts as a blow as well.
			local whole = core.health + (if core.power then core.power.health else 0)
			local before = lastHealth[core.cityId]
			if before and whole < before - 0.01 then
				hitAt[core.cityId] = now
			end
			lastHealth[core.cityId] = whole
			local lost = core.state == "Destroyed"
			local isHit = not lost and now - (hitAt[core.cityId] or -math.huge) < HIT_SECONDS
			if isHit then
				hit = core
			end
			if core.cityId == mine then
				own = core
			end
			local tile = tiles[index]
			if tile and active then
				local most = core.maxHealth + (if core.power then core.power.maxHealth else 0)
				local isOwn = core.cityId == mine
				tile.skin.Set(if isOwn then "Plate" else "Info", if isOwn then C.Yellow else nil)
				tile.icon.ImageColor3 = if lost
					then C.Slate
					elseif isHit then C.Orange
					elseif isKaiju then C.Bone
					else C.Ink
				tile.bar.frame.Visible = isHit
				tile.bar.Set(whole / math.max(1, most), C.Orange)
				tile.scratches.Visible = lost
				if lost and not tile.lost then
					Look.Pop(tile.frame, 1.7, 0.45)
				end
				tile.lost = lost
			end
		end

		-- A commander's own city whenever it is hurt; otherwise the one being broken.
		local core = own or (if mine == nil then hit else nil)
		local words, share, color = nil :: string?, 1, C.Orange
		if active and core then
			if core.state == "Destroyed" then
				words = if isRuin then "YOUR CITY: LOST" else "YOUR CORE: LOST"
				share, color = 0, C.Red
			else
				-- A city that has to come down whole has a power station like any other.
				local thing = if core.power and not isRuin then core.power else core
				share = math.clamp(thing.health / math.max(1, thing.maxHealth), 0, 1)
				if core ~= own or share < 0.999 then
					local what = if core.power and not isRuin
						then "POWER STATION"
						elseif core ~= own then string.upper(core.displayName)
						elseif isRuin then "YOUR CITY"
						else "YOUR CORE"
					words = `{what}: {math.ceil(share * 100)}%`
					color = if share < 0.35 then C.Red else C.Orange
				end
			end
		end
		target.Visible = words ~= nil
		if words then
			targetText.Text = words
			targetText.TextColor3 = if share < 0.35 then C.Red else C.White
			local subject = string.match(words, "^[^:]*") or ""
			targetBar.Set(share, color, subject ~= about)
			about = subject
		end
	end

	return {
		frame = holder,
		SetClock = function(words: string, urgent: boolean)
			if isDone then
				-- Over the results: what happens at nought.
				words = if LobbyContract.IsQueued(player)
						or player:GetAttribute(GoOn.Attribute) == true
					then `NEXT ROUND {words}`
					else `LOBBY IN {words}`
			end
			if clockText.Text ~= words then
				clockText.Text = words
				if urgent and player:GetAttribute("ReducedEffects") ~= true then
					Look.Pop(clock, BEAT, BEAT_SECONDS)
				end
			end
			clockText.TextColor3 = if urgent
				then C.Red
				elseif PlayerRole.IsKaiju(player) then C.Bone
				else C.Ink
		end,
		SetDone = function(done: boolean)
			if isDone ~= done then
				isDone = done
				place()
			end
		end,
		Update = function(snapshot: Types.RoundSnapshot)
			-- In the lobby there is nothing to time and nobody to keep an eye on.
			holder.Visible = snapshot.phase == "Active" or snapshot.phase == "Results"
			drawCities(snapshot)
			local most = snapshot.kaijuMaxHealth or 0
			local share = if most > 0
				then math.clamp((snapshot.kaijuHealth or 0) / most, 0, 1)
				else 0
			local kaiju = KaijuLocator.Character()
			local heals = kaiju ~= nil and kaiju:GetAttribute(KaijuRest.Attribute) == "Fast"
			health.Set(share, if heals then C.Green else C.Red)
			name.Text = if heals
				then "HEALING FAST"
				else string.upper(KaijuRoster.Get(snapshot.kaijuKind).name)
			left.Text = `{math.ceil(share * 100)}%`
		end,
	}
end

return table.freeze(RoundHud)
