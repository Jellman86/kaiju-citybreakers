--!strict

-- What the moon does to this player: how heavy they are, how high they hop, and a word
-- when a cable catches the kaiju or a city loses its weight (MoonRules).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local LOOK_SECONDS = 0.15
local LOST_WEIGHT_AFTER = 4.5

local MoonController = {}
MoonController.__index = MoonController

function MoonController.new(intelController: any)
	return setmetatable({
		_intel = intelController,
		_force = nil :: VectorForce?,
		-- How high these legs jump on Earth.
		_jump = nil :: number?,
		_wasHeld = false,
		_wasHeavy = {} :: { [string]: boolean },
		_clock = 0,
		_connections = {} :: { RBXScriptConnection },
	}, MoonController)
end

function MoonController:_forget()
	if self._force then
		self._force:Destroy()
		self._force = nil
	end
	self._jump = nil
end

-- The ground pulls as hard as the place says, whatever the map outside does. A kaiju is
-- too much for the machines under a city: it is as light in there as anywhere.
function MoonController:_weigh()
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not humanoid or not root or not root:IsA("BasePart") or PlayerRole.IsKaiju(player) then
		self:_forget()
		return
	end
	local gravity = workspace.Gravity
	local extra = MoonRules.PullAt(root.Position) * MoonRules.EarthGravity - gravity
	local force = self._force
	if not force or force.Parent ~= root then
		self:_forget()
		local attachment = root:FindFirstChild("RootAttachment")
			or root:FindFirstChild("RootRigAttachment")
		if not attachment or not attachment:IsA("Attachment") then
			return
		end
		local made = Instance.new("VectorForce")
		made.Name = MoonRules.ForceName
		made.ApplyAtCenterOfMass = true
		made.RelativeTo = Enum.ActuatorRelativeTo.World
		made.Attachment0 = attachment
		made.Parent = root
		force = made
		self._force = made
		self._jump = humanoid.JumpHeight
	end
	(force :: VectorForce).Force = Vector3.new(0, -extra * root.AssemblyMass, 0)
	local jump = self._jump
	if jump then
		humanoid.JumpHeight = MoonRules.JumpHeight(jump, gravity)
	end
end

function MoonController:_watch()
	local isOn = MapRoster.InPlay().id == WorldPlan.Moon.id
	local kaiju = if isOn then KaijuLocator.Character() else nil
	local isHeld = kaiju ~= nil and MoonRules.IsTethered(kaiju, workspace:GetServerTimeNow())
	if isHeld and not self._wasHeld then
		self._intel:Cable()
	end
	self._wasHeld = isHeld
	if not isOn then
		return
	end
	for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
		local isHeavy = MoonRules.IsHeavy(city.cityId)
		if self._wasHeavy[city.cityId] and not isHeavy then
			-- After the word about its shield, which matters more.
			task.delay(LOST_WEIGHT_AFTER, function()
				if
					MapRoster.InPlay().id == WorldPlan.Moon.id
					and not MoonRules.IsHeavy(city.cityId)
				then
					self._intel:LostWeight(city)
				end
			end)
		end
		self._wasHeavy[city.cityId] = isHeavy
	end
end

function MoonController:Start()
	if not WorldPlan.MoonOpen then
		return
	end
	table.insert(
		self._connections,
		RunService.PreSimulation:Connect(function(dt)
			self:_weigh()
			self._clock += dt
			if self._clock >= LOOK_SECONDS then
				self._clock = 0
				self:_watch()
			end
		end)
	)
end

function MoonController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:_forget()
end

return MoonController
