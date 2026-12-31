--!strict

-- The small machine that comes with whoever first got to its hiding place (TreasureRules).
-- It is only drawn on clients. Here it is something that shoots now and then at whatever
-- of the kaiju's is nearest its owner, for as long as they are on their feet or at a wheel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)

local HelperService = {}
HelperService.__index = HelperService

type Callbacks = {
	-- The kaiju's young, as BroodService lists them.
	getPack: () -> { any },
	hurtPack: (id: string, amount: number, owner: Player) -> (),
	hurtKaiju: (owner: Player, amount: number) -> (),
}

function HelperService.new(roundService: any, callbacks: Callbacks)
	return setmetatable({
		_roundService = roundService,
		_callbacks = callbacks,
		_nextAt = {} :: { [Player]: number },
		_shots = 0,
		_connection = nil :: RBXScriptConnection?,
	}, HelperService)
end

function HelperService:Give(player: Player, helper: string)
	player:SetAttribute(TreasureRules.HelperShotAttribute, nil)
	player:SetAttribute(TreasureRules.HelperAttribute, helper)
	self._nextAt[player] = os.clock() + 2
end

function HelperService:ClearRound()
	table.clear(self._nextAt)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(TreasureRules.HelperAttribute) ~= nil then
			player:SetAttribute(TreasureRules.HelperAttribute, nil)
			player:SetAttribute(TreasureRules.HelperShotAttribute, nil)
		end
	end
end

local sightParams = RaycastParams.new()
sightParams.CollisionGroup = PlayerRole.CollisionGroup.HumanWeaponQuery
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true

-- Whether nothing stands between the two.
local function sees(from: Vector3, target: BasePart, owner: Model): boolean
	sightParams.FilterDescendantsInstances = { owner }
	local hit = Workspace:Raycast(from, target.Position - from, sightParams)
	return hit == nil
		or hit.Instance:IsDescendantOf(target.Parent :: Instance)
		or (hit.Position - target.Position).Magnitude < 12
end

function HelperService:_shoot(owner: Player, now: number)
	local character = owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not character
		or not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or not PlayerRole.IsHuman(owner)
	then
		return
	end
	local from = root.Position + Vector3.new(0, TreasureRules.HelperOffset.Y + 3, 0)
	local best: any = nil
	local shortest = TreasureRules.HelperReach
	for _, young in self._callbacks.getPack() do
		local away = (young.rootPart.Position - from).Magnitude
		if away < shortest and sees(from, young.rootPart, character) then
			best, shortest = young, away
		end
	end
	local at: Vector3? = nil
	if best then
		at = best.rootPart.Position
		self._callbacks.hurtPack(best.id, TreasureRules.HelperPackDamage, owner)
	else
		local kaiju = KaijuLocator.Character()
		local body = kaiju and kaiju:FindFirstChild("UpperTorso")
		local life = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
		if
			body
			and body:IsA("BasePart")
			and life
			and life.Health > 0
			and (body.Position - from).Magnitude < TreasureRules.HelperReach
			and sees(from, body, character)
		then
			at = body.Position
			self._callbacks.hurtKaiju(owner, TreasureRules.HelperKaijuDamage)
		end
	end
	if at then
		self._nextAt[owner] = now + TreasureRules.HelperSeconds
		self._shots += 1
		-- A hair's breadth makes every shot news.
		owner:SetAttribute(
			TreasureRules.HelperShotAttribute,
			at + Vector3.new(0, self._shots % 7 * 0.01, 0)
		)
	else
		-- It looks round again soon.
		self._nextAt[owner] = now + 0.3
	end
end

function HelperService:Start()
	self._connection = RunService.Heartbeat:Connect(function()
		if self._roundService:GetPhase() ~= "Active" then
			return
		end
		local now = os.clock()
		for player, at in table.clone(self._nextAt) do
			if player.Parent ~= Players then
				self._nextAt[player] = nil
			elseif now >= at then
				self:_shoot(player, now)
			end
		end
	end)
end

function HelperService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:ClearRound()
end

return HelperService
