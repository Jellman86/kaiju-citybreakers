--!strict

-- The run (RunRules) as five discs in a row: a star for a round that was won, a dim one for
-- one that was lost, and what is still to come, with the next one lit and the last of them
-- the biggest. On the card in the lobby and on the one after a round.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Look = require(script.Parent.Look)
local RunRules = require(ReplicatedStorage.Shared.RunRules)
local UiKit = require(script.Parent.UiKit)

local C, Face = Look.Color, Look.Face

local SIZE, LAST_SIZE, GAP = 28, 36, 7
-- Of a disc that somebody was not there for.
local MISSED = 0.6

-- On dark ink, and on a commander's white plate.
export type Ground = "Ink" | "Plate"
type Paint = { disc: Color3, mark: Color3 }
local PAINT: { [Ground]: { won: Paint, lost: Paint, later: Paint, next: Paint } } = table.freeze({
	Ink = {
		won = { disc = C.Yellow, mark = C.Ink },
		lost = { disc = C.Soot, mark = C.Ash },
		later = { disc = C.Soot, mark = C.Ash },
		next = { disc = C.Bone, mark = C.Ink },
	},
	Plate = {
		won = { disc = C.Yellow, mark = C.Ink },
		lost = { disc = C.Steel, mark = C.White },
		later = { disc = C.Steel, mark = C.Slate },
		next = { disc = C.Ink, mark = C.White },
	},
})

export type RunPips = {
	frame: Frame,
	-- `marks` as in RunRules.View. No next one is lit after the last.
	Set: (marks: string, ground: Ground) -> (),
	-- The one that has just been played jumps out.
	Pop: () -> (),
}

local RunPips = {}

RunPips.Size = Vector2.new((RunRules.Length - 1) * (SIZE + GAP) + LAST_SIZE, LAST_SIZE)

function RunPips.New(parent: Instance): RunPips
	local frame = Instance.new("Frame")
	frame.Name = "Run"
	frame.Size = UDim2.fromOffset(RunPips.Size.X, RunPips.Size.Y)
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local discs = {} :: { { disc: ImageLabel, icon: ImageLabel, number: TextLabel } }
	for index = 1, RunRules.Length do
		local size = if index == RunRules.Length then LAST_SIZE else SIZE
		local disc = Look.Shape(frame, "Disc")
		disc.Name = `Round{index}`
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.new(0, (index - 1) * (SIZE + GAP) + size / 2, 0.5, 0)
		disc.Size = UDim2.fromOffset(size, size)
		disc.ZIndex = 3
		local icon = Look.Icon(disc, "Star", size * 0.68)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		local number =
			UiKit.Label(disc, UDim2.new(), UDim2.fromScale(1, 1), 17, C.Bone, Face.Strong)
		number.AutoLocalize = false
		number.Text = tostring(index)
		discs[index] = { disc = disc, icon = icon, number = number }
	end

	local played = 0
	return {
		frame = frame,
		Set = function(marks: string, ground: Ground)
			played = #marks
			local paint = PAINT[ground]
			for index, own in discs do
				local mark = string.sub(marks, index, index)
				local color = if mark == RunRules.Mark.Won
					then paint.won
					elseif mark ~= "" then paint.lost
					elseif index == played + 1 then paint.next
					else paint.later
				local isLast = index == RunRules.Length
				local isOver = mark ~= "" and mark ~= RunRules.Mark.Missed
				own.disc.ImageColor3 = color.disc
				own.disc.ImageTransparency = if mark == RunRules.Mark.Missed then MISSED else 0
				Look.SetIcon(own.icon, if isLast and not isOver then "Boom" else "Star")
				own.icon.ImageColor3 = color.mark
				own.icon.Visible = isOver or (isLast and mark == "")
				own.number.TextColor3 = color.mark
				own.number.Visible = mark == "" and not isLast
			end
		end,
		Pop = function()
			local own = discs[played]
			if own then
				Look.Pop(own.disc, 2.2, 0.3)
			end
		end,
	}
end

return table.freeze(RunPips)
