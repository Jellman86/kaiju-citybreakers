--!strict

-- Shows commanders where to aim, and shows everyone when a weak spot breaks.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DustPool = require(script.Parent.Parent.Effects.DustPool)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

local ATTRIBUTE = WeakSpotContract.Attribute
local GOLD = Color3.fromRGB(255, 214, 92)
local RETICLE_RANGE = 460
local SCAN_SECONDS = 0.5

local player = Players.LocalPlayer

local WeakSpotController = {}
WeakSpotController.__index = WeakSpotController

function WeakSpotController.new(remote: RemoteEvent)
	return setmetatable({
		_remote = remote,
		_reticles = {} :: { [BasePart]: BillboardGui },
		_gui = nil :: ScreenGui?,
		_connections = {} :: { RBXScriptConnection },
		_nextScanAt = 0,
	}, WeakSpotController)
end

-- A ring that sits on the spot itself, so it is hidden when that side of the
-- kaiju is turned away.
local function buildReticle(part: BasePart, parent: Instance): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "WeakSpotReticle"
	gui.Adornee = part:FindFirstChild(WeakSpotContract.FaceName) or part
	gui.Size = UDim2.new(part.Size.X * 0.9, 16, part.Size.X * 0.9, 16)
	gui.MaxDistance = RETICLE_RANGE
	gui.LightInfluence = 0
	gui.Parent = parent
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.86, 0.86)
	ring.BackgroundTransparency = 1
	ring.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2.5
	stroke.Transparency = 0.25
	stroke.Parent = ring
	return gui
end

function WeakSpotController:_scan()
	local shell: Instance? = nil
	local kaiju = if PlayerRole.IsHuman(player) then KaijuLocator.Character() else nil
	if kaiju then
		shell = kaiju:FindFirstChild(KaijuRoster.ShellName)
	end
	for part, reticle in self._reticles do
		if not shell or not part:IsDescendantOf(shell) then
			reticle:Destroy()
			self._reticles[part] = nil
		end
	end
	if not shell then
		return
	end
	for _, part in shell:GetChildren() do
		if
			part:IsA("BasePart")
			and part:GetAttribute(ATTRIBUTE.Id) ~= nil
			and not self._reticles[part]
			and part:FindFirstChild(WeakSpotContract.FaceName)
		then
			self._reticles[part] = buildReticle(part, self._gui :: ScreenGui)
		end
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
	label.Font = Enum.Font.GothamBlack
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

function WeakSpotController:_onHit(message: any)
	if type(message) ~= "table" or typeof(message.position) ~= "Vector3" then
		return
	end
	if message.shooterUserId == player.UserId then
		floatText(message.position, tostring(math.round(message.damage)), 26, 0.8)
		Sfx.Play("WeakSpotHit", message.position)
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
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if now >= self._nextScanAt then
				self._nextScanAt = now + SCAN_SECONDS
				self:_scan()
			end
			local beat = 0.8 + 0.1 * math.sin(now * 5)
			for part, reticle in self._reticles do
				reticle.Enabled = part:GetAttribute(ATTRIBUTE.Broken) ~= true
				local ring = reticle:FindFirstChild("Ring")
				if ring and ring:IsA("Frame") then
					ring.Size = UDim2.fromScale(beat, beat)
				end
			end
		end)
	)
end

function WeakSpotController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._reticles)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return WeakSpotController
