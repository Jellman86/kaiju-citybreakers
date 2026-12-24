--!strict

-- The big screen in the lobby: the live map of the battle, how long is left, and how
-- the kaiju and the cities are doing. Between games it says how to start one.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(script.Parent.Parent.UiKit)

type RoundSnapshot = Types.RoundSnapshot
type Bar = { name: TextLabel, fill: Frame, frame: Frame }

local player = Players.LocalPlayer
local COLOR = UiKit.Color

-- 60 by 30 studs, so 720 by 360 pixels: big letters rather than fine detail.
local PIXELS_PER_STUD = 12
local MAP_SIZE = 360
local SIGHT_DISTANCE = 260
local REFRESH_SECONDS = 0.5
local MOST_CITIES = 4

local BattleScreenController = {}

local function makeBar(parent: Instance, y: number): Bar
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromOffset(0, y)
	frame.Size = UDim2.new(1, 0, 0, 44)
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local name = UiKit.Label(frame, UDim2.new(), UDim2.new(1, 0, 0, 22), 18, COLOR.Text)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextWrapped = false
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(0, 25)
	back.Size = UDim2.new(1, 0, 0, 12)
	back.BackgroundColor3 = COLOR.Panel
	back.BorderSizePixel = 0
	back.Parent = frame
	UiKit.Corner(back, 6)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = back
	UiKit.Corner(fill, 6)
	return { name = name, fill = fill, frame = frame }
end

local function setBar(bar: Bar, words: string, fraction: number, color: Color3)
	bar.frame.Visible = true
	bar.name.Text = words
	bar.fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	bar.fill.BackgroundColor3 = color
end

function BattleScreenController.Start(roundController: any, tacticalMap: any)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BattleScreenGui"
	gui.ResetOnSpawn = false
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.MaxDistance = SIGHT_DISTANCE
	gui.Active = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local holder = Instance.new("Frame")
	holder.Name = "Map"
	holder.Position = UDim2.fromOffset(8, 8)
	holder.Size = UDim2.fromOffset(MAP_SIZE - 16, MAP_SIZE - 16)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local side = Instance.new("Frame")
	side.Name = "Side"
	side.Position = UDim2.fromOffset(MAP_SIZE + 12, 14)
	side.Size = UDim2.new(1, -MAP_SIZE - 32, 1, -28)
	side.BackgroundTransparency = 1
	side.Parent = gui
	local title = UiKit.Label(side, UDim2.new(), UDim2.new(1, 0, 0, 34), 28, COLOR.Cyan, true)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = false
	local clock = UiKit.Label(side, UDim2.new(), UDim2.new(1, 0, 0, 34), 28, COLOR.Text, true)
	clock.TextXAlignment = Enum.TextXAlignment.Right
	local body = UiKit.Label(side, UDim2.fromOffset(0, 60), UDim2.new(1, 0, 0, 200), 24, COLOR.Text)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	local kaijuBar = makeBar(side, 50)
	local cityBars = {} :: { Bar }
	for index = 1, MOST_CITIES do
		cityBars[index] = makeBar(side, 60 + index * 54)
	end

	local function isSeen(): boolean
		return gui.Enabled
	end
	tacticalMap:Mirror(holder, isSeen)

	local function paint(snapshot: RoundSnapshot?)
		local active = snapshot ~= nil and snapshot.phase == "Active"
		clock.Visible = active
		body.Visible = not active
		kaijuBar.frame.Visible = active
		for _, bar in cityBars do
			bar.frame.Visible = false
		end
		if not snapshot or not active then
			title.Text = "NO BATTLE YET"
			title.TextColor3 = COLOR.Cyan
			body.Text =
				"Step on the glowing pad to start one.\n\nWhile a battle is on, you can follow it here or through the scopes."
			return
		end
		title.Text = "LIVE"
		title.TextColor3 = COLOR.Red
		local left = math.max(0, math.ceil(roundController:GetRemainingSeconds()))
		clock.Text = `{left // 60}:{string.format("%02d", left % 60)}`
		local kind = KaijuRoster.Get(snapshot.kaijuKind)
		local health, most = snapshot.kaijuHealth or 0, snapshot.kaijuMaxHealth or 0
		setBar(
			kaijuBar,
			`{string.upper(kind.name)}  {snapshot.kaijuName or "Computer"}`,
			if most > 0 then health / most else 0,
			kind.accent
		)
		for index, core in snapshot.coreSnapshots or {} do
			local bar = cityBars[index]
			if bar then
				local lost = core.state == "Destroyed"
				local owner = Players:GetPlayerByUserId(core.ownerUserId)
				local who = if lost then "LOST" elseif owner then owner.DisplayName else "Computer"
				setBar(
					bar,
					`{string.upper(core.displayName)}  {who}`,
					if lost or core.maxHealth <= 0 then 0 else core.health / core.maxHealth,
					COLOR.Blue
				)
			end
		end
	end

	task.spawn(function()
		while true do
			local screen = CollectionService:GetTagged(LobbyContract.ScreenTag)[1]
			local camera = Workspace.CurrentCamera
			local near = screen ~= nil
				and screen:IsA("BasePart")
				and camera ~= nil
				and (camera.CFrame.Position - screen.Position).Magnitude < SIGHT_DISTANCE
			gui.Adornee = if near then screen :: BasePart else nil
			gui.Enabled = near
			if near then
				paint(roundController:GetSnapshot())
			end
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return BattleScreenController
