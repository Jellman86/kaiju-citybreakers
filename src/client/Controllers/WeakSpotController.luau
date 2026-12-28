--!strict

-- Shows commanders where to aim, and shows everyone when a weak spot breaks.
-- Each spot burns gold on the kaiju for whoever looks at it. Commanders also get a mark
-- on it that can be seen from across a city: bright on the side that can be hit from
-- where they are, faint on the far side, so they know there is one to walk round to.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local DustPool = require(script.Parent.Parent.Effects.DustPool)
local JackpotRules = require(ReplicatedStorage.Shared.JackpotRules)
local InView = require(script.Parent.Parent.InView)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Parent.Look)
local OwnThings = require(script.Parent.Parent.OwnThings)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

local ATTRIBUTE = WeakSpotContract.Attribute
local GOLD = WeakSpotContract.Color
local INK = Color3.fromRGB(34, 20, 4)
local WHITE = Color3.new(1, 1, 1)
local BROKEN = Color3.fromRGB(150, 150, 160)
-- What its own player sees in place of the gold.
local OWN = Color3.fromRGB(226, 158, 44)
-- Glowing gold is a flat yellow shape to whoever hangs beside it, so from close by it is
-- cut crystal instead. Studs from the camera, on the way in and on the way out.
local CLOSE = Color3.fromRGB(255, 178, 26)
local CLOSE_MATERIAL = Enum.Material.Salt
local CLOSE_IN, CLOSE_OUT = 150, 175
-- About as far as the kaiju itself can be made out.
local MARK_RANGE = 1500
-- Its name, close enough to shoot at it.
local LABEL_RANGE = 420
local SCAN_SECONDS = 0.5
-- How often each is checked for something in the way.
local LOOK_SECONDS = 0.15
-- How near the sights have to be to a spot to be on it, in studs.
local ON_IT = 4
local FLASH_SECONDS = 0.22
local TICKS = 4
-- The glow swells and sinks slowly, and is a light, so it is changed twenty times a second.
local LIGHT_SECONDS = 0.05
-- As far as a mark reaches, near enough to be larger than the spot.
local REACH = 30
-- Room round the mark for its name, its worth and its bar. A floating sign never draws
-- what is outside its own box, whether it clips or not.
local MARGIN = Vector2.new(200, 124)
-- While it is down a hit anywhere counts, so its whole body is gold for commanders: how
-- clear the gold is between beats and on one, and with effects turned down.
local DOWN_CLEAR, DOWN_BRIGHT, DOWN_CALM = 0.86, 0.6, 0.74
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

type Mark = {
	gui: BillboardGui,
	-- Everything in it that is turned and squeezed as one.
	sight: Frame,
	scale: UIScale,
	strokes: { UIStroke },
	ticks: { Frame },
	label: TextLabel,
	-- What a hit on it is worth.
	worth: TextLabel,
	bar: Frame,
	fill: Frame,
	count: TextLabel,
	face: Attachment,
	light: PointLight,
	glints: ParticleEmitter,
	smoke: ParticleEmitter,
	lookedAt: number,
	inSight: boolean,
	-- How clearly it shows, gliding from one to the other.
	shown: number,
	hitAt: number,
	-- As it is drawn now, so that only what has changed is written to it.
	wasBroken: boolean?,
	wasCalm: boolean?,
	litAt: number,
	color: Color3?,
	clear: number,
	share: number,
}

local player = Players.LocalPlayer
local lookParams = RaycastParams.new()
lookParams.FilterType = Enum.RaycastFilterType.Exclude
lookParams.IgnoreWater = true

local WeakSpotController = {}
WeakSpotController.__index = WeakSpotController

-- `getAimPoint` says what is under the sights.
function WeakSpotController.new(remote: RemoteEvent, getAimPoint: () -> Vector3?)
	return setmetatable({
		_remote = remote,
		_getAimPoint = getAimPoint,
		_marks = {} :: { [BasePart]: Mark },
		_gui = nil :: ScreenGui?,
		_connections = {} :: { RBXScriptConnection },
		_nextScanAt = 0,
		-- As of the last scan.
		_kaiju = nil :: Model?,
		_gold = nil :: { outline: Highlight, sign: BillboardGui, before: { [string]: any } }?,
	}, WeakSpotController)
end

local function text(parent: Instance, name: string, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.TextSize = size
	label.TextColor3 = GOLD
	label.TextStrokeColor3 = INK
	label.Text = ""
	label.Parent = parent
	return label
end

local function round(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
end

-- As big as the spot from close by, and never too small to see.
local function signSize(part: BasePart): UDim2
	local across = part.Size.X * 1.15
	return UDim2.new(across, 34 + MARGIN.X, across, 34 + MARGIN.Y)
end

local function buildMark(part: BasePart, face: Attachment, parent: Instance): Mark
	local gui = Instance.new("BillboardGui")
	gui.Name = "WeakSpotMark"
	gui.Adornee = face
	gui.Size = signSize(part)
	gui.MaxDistance = MARK_RANGE
	gui.LightInfluence = 0
	-- What has grown on the kaiju must not cover it.
	gui.AlwaysOnTop = true
	gui.Parent = parent
	local field = Instance.new("Frame")
	field.Name = "Field"
	field.AnchorPoint = Vector2.new(0.5, 0.5)
	field.Position = UDim2.fromScale(0.5, 0.5)
	field.Size = UDim2.new(1, -MARGIN.X, 1, -MARGIN.Y)
	field.BackgroundTransparency = 1
	field.Parent = gui

	local sight = Instance.new("Frame")
	sight.Name = "Sight"
	sight.AnchorPoint = Vector2.new(0.5, 0.5)
	sight.Position = UDim2.fromScale(0.5, 0.5)
	sight.Size = UDim2.fromScale(0.7, 0.7)
	sight.BackgroundTransparency = 1
	sight.Parent = field
	local scale = Instance.new("UIScale")
	scale.Parent = sight
	local strokes = {} :: { UIStroke }
	-- Gold on a dark edge, to stand out from sky and fire alike.
	for index, look in { { INK, 7 }, { GOLD, 3.5 } } :: { { any } } do
		local ring = Instance.new("Frame")
		ring.Name = `Ring{index}`
		ring.Size = UDim2.fromScale(1, 1)
		ring.BackgroundTransparency = 1
		round(ring)
		local stroke = Instance.new("UIStroke")
		stroke.Color = look[1]
		stroke.Thickness = look[2]
		stroke.Parent = ring
		ring.Parent = sight
		strokes[index] = stroke
	end
	local ticks = {} :: { Frame }
	for index = 1, TICKS do
		local arm = Instance.new("Frame")
		arm.Name = "Arm"
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromScale(1.34, 1.34)
		arm.Rotation = index * 360 / TICKS
		arm.BackgroundTransparency = 1
		local tick = Instance.new("Frame")
		tick.Name = "Tick"
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromScale(0.5, 0)
		tick.Size = UDim2.new(0.05, 3, 0.2, 2)
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = GOLD
		round(tick)
		tick.Parent = arm
		arm.Parent = sight
		ticks[index] = tick
	end

	local label = text(field, "Name", 14)
	label.Position = UDim2.new(0.5, 0, 1, 2)
	label.Size = UDim2.fromOffset(200, 16)
	local name = part:GetAttribute(ATTRIBUTE.Label)
	label.Text = if type(name) == "string" then name else ""
	local worth = text(field, "Worth", 18)
	worth.AnchorPoint = Vector2.new(0.5, 1)
	worth.Position = UDim2.new(0.5, 0, 0, -1)
	worth.Size = UDim2.fromOffset(80, 20)
	worth.Text = `x{WeakSpotContract.DamageMultiplier}`
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 1, 21)
	bar.Size = UDim2.fromOffset(92, 8)
	bar.BackgroundColor3 = INK
	bar.BorderSizePixel = 0
	round(bar)
	bar.Parent = field
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = GOLD
	fill.BorderSizePixel = 0
	round(fill)
	fill.Parent = bar
	local count = text(field, "Count", 22)
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.fromScale(0.5, 0.5)
	count.Size = UDim2.fromOffset(60, 26)
	count.TextColor3 = BROKEN

	local light = Instance.new("PointLight")
	light.Color = GOLD
	-- Enough to catch the eye, and not so much that it paints the whole body gold.
	light.Range = 17
	light.Shadows = false
	light.Parent = face
	local glints = Instance.new("ParticleEmitter")
	glints.Texture = SPARKLE
	glints.Color = ColorSequence.new(WHITE, GOLD)
	glints.LightEmission = 1
	glints.LightInfluence = 0
	glints.Rate = 16
	glints.Lifetime = NumberRange.new(0.5, 1)
	glints.Speed = NumberRange.new(6, 16)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 3.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	glints.Parent = face
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 64, 74))
	smoke.Rate = 9
	smoke.Lifetime = NumberRange.new(1.2, 2)
	smoke.Speed = NumberRange.new(5, 11)
	smoke.Acceleration = Vector3.new(0, 9, 0)
	smoke.SpreadAngle = Vector2.new(35, 35)
	smoke.Size = NumberSequence.new(4, 13)
	smoke.Transparency = NumberSequence.new(0.35, 1)
	smoke.Enabled = false
	smoke.Parent = face
	return {
		gui = gui,
		sight = sight,
		scale = scale,
		strokes = strokes,
		ticks = ticks,
		label = label,
		worth = worth,
		bar = bar,
		fill = fill,
		count = count,
		face = face,
		light = light,
		glints = glints,
		smoke = smoke,
		lookedAt = 0,
		inSight = false,
		shown = 0,
		hitAt = -math.huge,
		wasBroken = nil,
		wasCalm = nil,
		litAt = 0,
		color = nil,
		clear = -1,
		share = -1,
	}
end

local function discard(mark: Mark)
	mark.gui:Destroy()
	mark.light:Destroy()
	mark.glints:Destroy()
	mark.smoke:Destroy()
end

-- The gold is there to be shot at, and flat from being so bright. Its own player, who has
-- the one on its back in the middle of the screen all round, sees the shape of it instead.
local function soften(piece: Instance)
	if piece:IsA("BasePart") and piece.Material == Enum.Material.Neon and piece.Color == GOLD then
		piece.Material = Enum.Material.SmoothPlastic
		piece.Color = OWN
	end
end

local function faceted(piece: Instance, eye: Vector3)
	if not piece:IsA("BasePart") then
		return
	end
	local distance = (piece.Position - eye).Magnitude
	if piece.Material == Enum.Material.Neon and piece.Color == GOLD then
		if distance < CLOSE_IN then
			piece.Material = CLOSE_MATERIAL
			piece.Color = CLOSE
		end
	elseif distance > CLOSE_OUT and piece.Material == CLOSE_MATERIAL and piece.Color == CLOSE then
		piece.Material = Enum.Material.Neon
		piece.Color = GOLD
	end
end

-- In the opening shot it is a monster and no target yet, so the gold is not to be seen.
function WeakSpotController:_hideForOpening()
	local kaiju = KaijuLocator.Character()
	local shell = if kaiju then kaiju:FindFirstChild(KaijuRoster.ShellName) else nil
	local clear = if player:GetAttribute(PanelState.Attribute.Opening) == true then 1 else 0
	for _, piece in if shell then shell:GetChildren() else {} do
		if
			piece:IsA("BasePart")
			and (piece.Color == GOLD or piece.Color == CLOSE or piece.Color == OWN)
		then
			piece.LocalTransparencyModifier = clear
		end
	end
end

function WeakSpotController:_scan()
	local kaiju = KaijuLocator.Character()
	self._kaiju = kaiju
	local humanoid = if kaiju then kaiju:FindFirstChildOfClass("Humanoid") else nil
	-- Nobody has to aim at one that is down.
	local isUp = humanoid ~= nil and humanoid.Health > 0
	local shell = if kaiju and isUp then kaiju:FindFirstChild(KaijuRoster.ShellName) else nil
	for part, mark in self._marks do
		if not shell or not part:IsDescendantOf(shell) then
			discard(mark)
			self._marks[part] = nil
		else
			-- It grows with the kaiju.
			mark.gui.Size = signSize(part)
		end
	end
	if not shell then
		return
	end
	local isOwn = PlayerRole.IsKaiju(player)
	local camera = Workspace.CurrentCamera
	for _, part in shell:GetChildren() do
		if isOwn then
			soften(part)
		elseif camera then
			faceted(part, camera.CFrame.Position)
		end
		local face = part:FindFirstChild(WeakSpotContract.FaceName)
		if
			part:IsA("BasePart")
			and part:GetAttribute(ATTRIBUTE.Id) ~= nil
			and not self._marks[part]
			and face
			and face:IsA("Attachment")
		then
			self._marks[part] = buildMark(part, face, self._gui :: ScreenGui)
		end
	end
end

-- Whether somebody looking from `eye` could hit it: it faces them and nothing stands
-- between. The kaiju's own body is left out, because the way it faces settles that.
local function isOpen(part: BasePart, face: Attachment, eye: Vector3): boolean
	local at = face.WorldPosition
	local offset = eye - at
	if
		(at - part.Position):Dot(offset)
		<= 0.12 * (at - part.Position).Magnitude * offset.Magnitude
	then
		return false
	end
	local clear = OwnThings.List()
	local body = KaijuLocator.Character()
	if body then
		table.insert(clear, body)
	end
	lookParams.FilterDescendantsInstances = clear
	return Workspace:Raycast(eye, (at - eye) * 0.98, lookParams) == nil
end

function WeakSpotController:_draw(
	part: BasePart,
	mark: Mark,
	view: InView.View,
	now: number,
	dt: number
)
	local isBroken = part:GetAttribute(ATTRIBUTE.Broken) == true
	local calm = player:GetAttribute("ReducedEffects") == true
	local beat = 0.5 + 0.5 * math.sin(now * 5.5)
	local hasChanged = mark.wasBroken ~= isBroken or mark.wasCalm ~= calm
	if hasChanged then
		mark.wasBroken, mark.wasCalm = isBroken, calm
		mark.light.Enabled = not isBroken
		mark.glints.Enabled = not isBroken and not calm
		mark.smoke.Enabled = isBroken
	end
	if not isBroken and now - mark.litAt > LIGHT_SECONDS then
		mark.litAt = now
		mark.light.Brightness = 0.45 + 0.5 * beat
	end

	local camera = Workspace.CurrentCamera
	local isShown = PlayerRole.IsHuman(player)
		and camera ~= nil
		and player:GetAttribute(PanelState.Scene) ~= true
	if mark.gui.Enabled ~= isShown then
		mark.gui.Enabled = isShown
	end
	if not isShown then
		return
	end
	local eye = camera.CFrame.Position
	if not hasChanged and not InView.Sees(view, mark.face.WorldPosition - eye, REACH) then
		return
	end
	if now - mark.lookedAt > LOOK_SECONDS then
		mark.lookedAt = now
		mark.inSight = isOpen(part, mark.face, eye)
	end
	local distance = (mark.face.WorldPosition - eye).Magnitude
	local open = mark.inSight
	mark.shown += ((if open then 1 else 0) - mark.shown) * math.min(1, dt * 10)
	local clear = 0.72 * (1 - mark.shown)

	local aimPoint = if open and not isBroken then self._getAimPoint() else nil
	local isOnIt = aimPoint ~= nil
		and WeakSpotContract.Gap(part.CFrame:PointToObjectSpace(aimPoint), part.Size) < ON_IT
	local flash = math.clamp(1 - (now - mark.hitAt) / FLASH_SECONDS, 0, 1)
	local color = if isBroken then BROKEN else GOLD:Lerp(WHITE, if isOnIt then 1 else flash)
	local isRepainted = hasChanged or mark.color ~= color
	local isFading = hasChanged or math.abs(mark.clear - clear) > 0.004
	if isRepainted then
		mark.color = color
		mark.strokes[2].Color = color
		mark.label.TextColor3, mark.worth.TextColor3 = color, color
		mark.fill.BackgroundColor3 = color
		for _, tick in mark.ticks do
			tick.BackgroundColor3 = color
		end
	end
	if isFading then
		mark.clear = clear
		mark.strokes[1].Transparency = math.min(1, 0.45 + clear)
		mark.strokes[2].Transparency = if isBroken then 0.5 else clear
		for _, tick in mark.ticks do
			tick.Visible = not isBroken
			tick.BackgroundTransparency = clear
		end
		for _, words in { mark.label, mark.worth } do
			words.TextTransparency = clear
			words.TextStrokeTransparency = math.min(1, 0.1 + clear)
		end
	end
	-- It turns and breathes until the sights are on it, then closes in and holds still.
	mark.sight.Rotation = if isOnIt then 45 else (now * 40) % 360
	mark.scale.Scale = (if open then 1 else 0.6)
		* (if isOnIt then 0.82 else 0.94 + 0.12 * beat)
		* (1 + 0.45 * flash)

	local isNamed = open and distance < LABEL_RANGE and not isBroken
	mark.label.Visible, mark.worth.Visible = isNamed, isNamed
	local progress = part:GetAttribute(ATTRIBUTE.Damage)
	local share = if type(progress) == "number" then math.clamp(progress, 0, 1) else 0
	mark.bar.Visible = isNamed and share > 0
	if mark.share ~= share then
		mark.share = share
		mark.fill.Size = UDim2.fromScale(share, 1)
	end
	local healsAt = part:GetAttribute(ATTRIBUTE.HealsAt)
	mark.count.Visible = isBroken and open
	if isBroken and type(healsAt) == "number" then
		mark.count.Text = tostring(math.max(0, math.ceil(healsAt - Workspace:GetServerTimeNow())))
	end
end

local function floatText(position: Vector3, content: string, size: number, seconds: number)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(300, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.TextSize = size
	label.TextColor3 = GOLD
	label.TextStrokeColor3 = Color3.fromRGB(40, 18, 6)
	label.TextStrokeTransparency = 0.2
	label.Text = content
	label.Parent = gui
	TweenService:Create(
		gui,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffset = Vector3.new(0, 14, 0) }
	):Play()
	TweenService:Create(
		label,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	Debris:AddItem(anchor, seconds)
end

-- The outline every kaiju wears is filled in, as a body shows only one Highlight at a time.
function WeakSpotController:_setGold(shell: Instance?, root: Instance?)
	local gold = self._gold
	if gold and (not shell or not gold.outline:IsDescendantOf(shell)) then
		for property, value in gold.before do
			(gold.outline :: any)[property] = value
		end
		gold.sign:Destroy()
		self._gold = nil
	end
	local outline = if shell then shell:FindFirstChildOfClass("Highlight") else nil
	if self._gold or not outline or not root or not root:IsA("BasePart") then
		return
	end
	local sign = Instance.new("BillboardGui")
	sign.Name = "WorthMore"
	sign.Adornee = root
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.MaxDistance = MARK_RANGE
	sign.Size = UDim2.fromOffset(160, 60)
	sign.StudsOffsetWorldSpace = Vector3.new(0, root.Size.Y * 1.6, 0)
	local worth = text(sign, "Worth", 44)
	worth.Size = UDim2.fromScale(1, 1)
	worth.Position = UDim2.fromScale(0.5, 0)
	worth.TextStrokeTransparency = 0.1
	worth.Text = `x{JackpotRules.Times}`
	sign.Parent = self._gui :: ScreenGui
	Look.Pop(worth, 1.5)
	self._gold = {
		outline = outline,
		sign = sign,
		before = {
			FillColor = outline.FillColor,
			FillTransparency = outline.FillTransparency,
			OutlineColor = outline.OutlineColor,
			OutlineTransparency = outline.OutlineTransparency,
		},
	}
	outline.FillColor = GOLD
	outline.OutlineColor = GOLD
	outline.OutlineTransparency = 0
end

function WeakSpotController:_drawGold(now: number)
	local kaiju = self._kaiju
	local isDown = kaiju ~= nil
		and PlayerRole.IsHuman(player)
		and WeakSpotContract.IsDown(kaiju, Workspace:GetServerTimeNow())
	local humanoid = if kaiju and isDown then kaiju:FindFirstChildOfClass("Humanoid") else nil
	if kaiju and humanoid and humanoid.Health > 0 then
		self:_setGold(
			kaiju:FindFirstChild(KaijuRoster.ShellName),
			kaiju:FindFirstChild("HumanoidRootPart")
		)
	elseif self._gold then
		self:_setGold(nil, nil)
	end
	local gold = self._gold
	if gold then
		gold.outline.FillTransparency = if player:GetAttribute("ReducedEffects") == true
			then DOWN_CALM
			else DOWN_CLEAR + (DOWN_BRIGHT - DOWN_CLEAR) * (0.5 + 0.5 * math.sin(now * 9))
	end
end

function WeakSpotController:_onHit(message: any)
	if type(message) ~= "table" or typeof(message.position) ~= "Vector3" then
		return
	end
	if message.shooterUserId == player.UserId then
		floatText(message.position, tostring(math.round(message.damage)), 34, 0.8)
		Sfx.Play("WeakSpotHit", message.position)
		Rumble.Play("Spot")
		for part, mark in self._marks do
			if not message.anywhere and part:GetAttribute(ATTRIBUTE.Label) == message.label then
				mark.hitAt = os.clock()
				mark.glints:Emit(6)
			end
		end
	end
	if message.broken then
		floatText(message.position + Vector3.new(0, 8, 0), `{message.label} BROKEN!`, 30, 2.4)
		Sfx.Play("WeakSpotBreak", message.position)
		DustPool.Burst(CFrame.new(message.position), {
			count = 26,
			size = 9,
			speed = 34,
			lifetime = 0.9,
			color = GOLD,
			spread = 180,
			opacity = 0.9,
			glow = 1,
		})
	end
end

function WeakSpotController:Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "WeakSpots"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	table.insert(
		self._connections,
		self._remote.OnClientEvent:Connect(function(message)
			self:_onHit(message)
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(PanelState.Attribute.Opening):Connect(function()
			self:_hideForOpening()
		end)
	)
	table.insert(
		self._connections,
		RunService.PreRender:Connect(function(dt)
			local now = os.clock()
			if now >= self._nextScanAt then
				self._nextScanAt = now + SCAN_SECONDS
				self:_scan()
			end
			self:_drawGold(now)
			local camera = Workspace.CurrentCamera
			if not camera or not next(self._marks) then
				return
			end
			local view = InView.Of(camera)
			for part, mark in self._marks do
				self:_draw(part, mark, view, now, dt)
			end
		end)
	)
end

function WeakSpotController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, mark in self._marks do
		discard(mark)
	end
	table.clear(self._marks)
	self:_setGold(nil, nil)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return WeakSpotController
