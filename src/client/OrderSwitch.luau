--!strict

-- What a side's own creatures or units have been told to do, and what else they could be
-- told. The one that holds is lit and the line over them says it in words; the button to
-- press sits on the one it leads to. It used to be a single button that said ATTACK, and
-- nobody could tell whether that was what they were doing or what the button would do.
local Buttons = require(script.Parent.Buttons)
local HudScale = require(script.Parent.HudScale)
local LocaleFit = require(script.Parent.LocaleFit)
local Look = require(script.Parent.Look)
local MarkerLayer = require(script.Parent.MarkerLayer)

local OrderSwitch = {}

local C = Look.Color
local WIDTH, HEIGHT, HEAD, GAP = 286, 88, 28, 6
local MOST = 3
-- On a phone there is only room for the pictures. The line over them still says it in words.
local SMALL = 58
-- How far the clock with four cities beside it reaches to the right of the middle.
local CLOCK_ROW = 166

export type Choice = { id: string, label: string, icon: string }
export type State = {
	-- In words what they are doing now.
	heading: string,
	choices: { Choice },
	current: string,
	-- The key that moves on to the next one, or nil where they are tapped.
	key: Enum.KeyCode?,
}
export type Switch = { frame: Frame, Set: (state: State?) -> () }

type Cell = {
	button: TextButton,
	skin: Look.Skin,
	icon: ImageLabel,
	name: TextLabel,
	cap: Buttons.Cap,
	id: string,
}

-- The one after this one, round and round.
function OrderSwitch.Next(choices: { Choice }, current: string): string
	for index, choice in choices do
		if choice.id == current then
			return choices[index % #choices + 1].id
		end
	end
	return choices[1].id
end

local function cell(parent: Frame, index: number, choose: (id: string) -> ()): Cell
	local button = Instance.new("TextButton")
	button.Name = `Order{index}`
	button.Text = ""
	button.Parent = parent
	local skin = Look.Dress(button, "Plate", C.Soot)
	local icon = Look.Icon(button, "Shield", 30, C.Bone)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, -2)
	icon.ZIndex = 2
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(40, 0)
	name.Size = UDim2.new(1, -46, 1, -4)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.ZIndex = 2
	name.Parent = button
	local cap = Buttons.CreateCap(button, 24, nil)
	cap.frame.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Low, clear of the line above.
	cap.frame.Position = UDim2.new(1, -12, 1, -3)
	cap.frame.ZIndex = 4
	local made = { button = button, skin = skin, icon = icon, name = name, cap = cap, id = "" }
	button.Activated:Connect(function()
		if made.id ~= "" then
			choose(made.id)
		end
	end)
	return made
end

-- `choose` is told which one was tapped.
function OrderSwitch.New(gui: ScreenGui, choose: (id: string) -> ()): Switch
	local frame = Instance.new("Frame")
	frame.Name = "OrderSwitch"
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	HudScale.Attach(frame, 0.75)
	local function place()
		-- To the left of the minimap, which shrinks on a phone. Where the screen is nearly
		-- square, that is over the cities beside the clock, and it goes lower.
		local fromEdge = 22 + math.round(148 * HudScale.Get(0.6))
		local fromMiddle = gui.AbsoluteSize.X / 2 - fromEdge - WIDTH * HudScale.Get(0.75)
		local isOver = not HudScale.IsCompact() and fromMiddle < CLOCK_ROW * HudScale.Get(0.75)
		frame.Position = UDim2.new(1, -fromEdge, 0, if isOver then 88 else 60)
	end
	HudScale.Bind(frame, place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	MarkerLayer.KeepClear(frame)
	local heading = Instance.new("TextLabel")
	heading.Name = "Heading"
	heading.BackgroundTransparency = 1
	heading.Size = UDim2.new(1, 0, 0, HEAD)
	heading.TextXAlignment = Enum.TextXAlignment.Right
	heading.TextColor3 = C.White
	heading.Parent = frame
	Look.Outline(heading, 3)
	local cells = {} :: { Cell }
	for index = 1, MOST do
		cells[index] = cell(frame, index, choose)
	end
	Look.OnSide(frame, function()
		local kaiju = Look.Side() == "Kaiju"
		local face = if kaiju then Look.Face.Shout else Look.Face.Plate
		heading.FontFace = face
		LocaleFit.SetTextSize(heading, if kaiju then 22 else 18)
		for _, made in cells do
			made.name.FontFace = face
		end
	end)

	local shown = ""
	return {
		frame = frame,
		Set = function(state: State?)
			frame.Visible = state ~= nil
			if not state then
				shown = ""
				return
			end
			heading.Text = state.heading
			local count = #state.choices
			local isSmall = HudScale.IsCompact()
			local width = if isSmall then SMALL else (WIDTH - GAP * (count - 1)) / count
			local after = OrderSwitch.Next(state.choices, state.current)
			local onKaiju = Look.Side() == "Kaiju"
			for index, made in cells do
				local choice = state.choices[index]
				made.button.Visible = choice ~= nil
				if not choice then
					made.id = ""
					continue
				end
				made.id = choice.id
				made.button.Position =
					UDim2.fromOffset(WIDTH - (count - index + 1) * (width + GAP) + GAP, HEAD + 4)
				made.button.Size = UDim2.fromOffset(width, HEIGHT - HEAD - 4)
				made.name.Visible = not isSmall
				made.icon.Position = UDim2.new(0, if isSmall then (SMALL - 30) / 2 else 8, 0.5, -2)
				made.name.Text = choice.label
				LocaleFit.SetTextSize(
					made.name,
					(if onKaiju then 20 else 16) - (if count > 2 then 3 else 0)
				)
				Look.SetIcon(made.icon, choice.icon)
				local isLit = choice.id == state.current
				local paint = if isLit then C.Yellow else C.Soot
				made.skin.Set(if onKaiju then "Paint" else "Plate", paint)
				made.icon.ImageColor3 = if isLit then C.Ink else C.Ash
				made.name.TextColor3 = if isLit then C.Ink else C.Bone
				made.cap.frame.Visible = state.key ~= nil and choice.id == after and count > 1
				made.cap.Set(state.key)
				if isLit and shown ~= choice.id and shown ~= "" then
					Look.Pop(made.button, 1.14)
				end
			end
			shown = state.current
		end,
	}
end

return table.freeze(OrderSwitch)
