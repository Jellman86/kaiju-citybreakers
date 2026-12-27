--!strict

-- What a commander sees who was first to a treasure: its picture, its name and what it
-- does, on one big plate. A kaiju has its own way of finding out (EvolveScene).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudScale = require(script.Parent.HudScale)
local Look = require(script.Parent.Look)
local MarkerLayer = require(script.Parent.MarkerLayer)

local C = Look.Color
local SECONDS = 5
local SIZE = Vector2.new(520, 132)

local TreasureCard = {}

local shown: ScreenGui? = nil

function TreasureCard.Show(name: string, does: string, icon: string, color: Color3)
	if shown then
		shown:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TreasureCard"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	shown = gui

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0.205)
	frame.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	frame.Parent = gui
	Look.Dress(frame, "Main", color)
	HudScale.Attach(frame, 0.62)
	MarkerLayer.KeepClear(frame)

	local disc = Look.Shape(frame, "Disc", C.Ink)
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.new(0, 74, 0.5, 0)
	disc.Size = UDim2.fromOffset(112, 112)
	disc.ZIndex = 2
	local picture = Look.Icon(frame, icon, 78, color)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = disc.Position
	picture.ZIndex = 3

	local function line(said: string, face: Font, size: number, y: number, height: number)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(142, y)
		label.Size = UDim2.fromOffset(SIZE.X - 160, height)
		label.FontFace = face
		label.TextSize = size
		label.TextColor3 = C.Ink
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextWrapped = true
		label.Text = said
		label.ZIndex = 3
		label.Parent = frame
	end
	line("YOU GOT THERE FIRST!", Look.Face.Plate, 20, 12, 22)
	line(name, Look.Face.Plate, 40, 33, 42)
	line(does, Look.Face.Body, 19, 76, 44)
	Look.Pop(frame, 1.7, 0.35)
	Look.Pop(picture, 0.2, 0.6)

	task.delay(SECONDS, function()
		if shown ~= gui then
			return
		end
		TweenService:Create(
			frame,
			TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -SIZE.Y * 1.6) }
		):Play()
		task.wait(0.35)
		gui:Destroy()
		if shown == gui then
			shown = nil
		end
	end)
end

return table.freeze(TreasureCard)
