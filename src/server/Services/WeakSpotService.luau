--!strict

-- Decides what a commander's own shot is worth. The part that was hit comes from
-- the server's ray, so a client can only aim; it cannot claim a weak spot.
local Players = game:GetService("Players")

local JackpotRules = require(game:GetService("ReplicatedStorage").Shared.JackpotRules)
local KaijuLocator = require(game:GetService("ReplicatedStorage").Shared.KaijuLocator)
local KaijuRoster = require(game:GetService("ReplicatedStorage").Shared.KaijuRoster)
local WeakSpotContract = require(game:GetService("ReplicatedStorage").Shared.WeakSpotContract)
local WeakSpotRig = require(script.Parent.Parent.World.WeakSpotRig)

local ATTRIBUTE = WeakSpotContract.Attribute
local DARK = Color3.fromRGB(46, 42, 50)

local WeakSpotService = {}
WeakSpotService.__index = WeakSpotService

function WeakSpotService.new(
	remote: RemoteEvent,
	onBroken: (player: Player, body: Model, spotId: string) -> ()
)
	return setmetatable({
		_remote = remote,
		_onBroken = onBroken,
		-- Never a weak table: Luau drops a part from one while the part is still in
		-- the world, and the progress towards breaking the spot goes with it.
		_damage = {} :: { [Instance]: number },
		-- When whoever plays the kaiju last attacked, by user id.
		_attackedAt = {} :: { [number]: number },
		-- What is left of the extra harm a kaiju can take while it is down, and whose.
		_purse = nil :: { body: Model, purse: JackpotRules.Purse }?,
		_onStruck = nil :: ((Player, Instance?, boolean, Instance) -> ())?,
	}, WeakSpotService)
end

-- Told of every shot a player lands on a kaiju: whose body, whether it was on a spot that
-- glows, and the part it hit.
function WeakSpotService:SetStruckCallback(onStruck: (
	player: Player,
	body: Instance?,
	isSpot: boolean,
	hit: Instance
) -> ())
	self._onStruck = onStruck
end

local function setGlow(shell: Model, kindId: string, spotId: string, lit: boolean)
	for _, spot in WeakSpotRig.For(kindId) do
		if spot.id ~= spotId then
			continue
		end
		for _, piece in shell:GetChildren() do
			if piece:IsA("BasePart") and table.find(spot.glow, piece.Name) then
				piece.Color = if lit then WeakSpotContract.Color else DARK
				piece.Material = if lit then Enum.Material.Neon else Enum.Material.Basalt
			end
		end
	end
end

-- The spot a shot was meant for: the one it hit, or one that was there a moment ago.
local function spotAt(
	part: Instance,
	body: Instance?,
	position: Vector3,
	isPosed: boolean
): Instance
	if part:GetAttribute(ATTRIBUTE.Id) ~= nil or not body or not body:IsA("Model") then
		return part
	end
	local root = body:FindFirstChild("HumanoidRootPart")
	local leeway = if root and root:IsA("BasePart")
		then WeakSpotContract.Leeway(root.AssemblyLinearVelocity.Magnitude)
		else 0
	if WeakSpotContract.IsDown(body, workspace:GetServerTimeNow()) then
		leeway += WeakSpotContract.DownStuds
	elseif isPosed then
		leeway += WeakSpotContract.PoseStuds
	end
	if leeway < 0.5 then
		return part
	end
	for _, candidate in body:GetDescendants() do
		if
			candidate:IsA("BasePart")
			and candidate:GetAttribute(ATTRIBUTE.Id) ~= nil
			and WeakSpotContract.Gap(
					candidate.CFrame:PointToObjectSpace(position),
					candidate.Size
				)
				<= leeway
		then
			return candidate
		end
	end
	return part
end

-- The body players see is about to bend out of the shape the server has it in.
function WeakSpotService:NoteAttack(userId: number)
	self._attackedAt[userId] = os.clock()
end

function WeakSpotService:_isPosed(body: Instance?): boolean
	local player = if body and body:IsA("Model") then Players:GetPlayerFromCharacter(body) else nil
	local attackedAt = self._attackedAt[if player then player.UserId else KaijuLocator.AiUserId]
	return attackedAt ~= nil and os.clock() - attackedAt < WeakSpotContract.PoseSeconds
end

-- It is down: hit it anywhere.
function WeakSpotService:_strikeDowned(
	player: Player,
	body: Model,
	humanoid: Humanoid,
	position: Vector3,
	damage: number
): number
	local held = self._purse
	if not held or held.body ~= body then
		held = { body = body, purse = JackpotRules.New(os.clock()) }
		self._purse = held
	end
	local dealt, extra = JackpotRules.Strike(held.purse, os.clock(), humanoid.MaxHealth, damage)
	if extra > damage * 0.25 then
		self._remote:FireClient(player, {
			position = position,
			damage = dealt,
			anywhere = true,
			shooterUserId = player.UserId,
		})
	end
	return dealt
end

-- Returns the damage this shot should do. Call it only for a shot a player aimed.
function WeakSpotService:Strike(
	player: Player,
	hit: Instance,
	humanoid: Humanoid,
	position: Vector3,
	damage: number
): number
	local part = spotAt(hit, humanoid.Parent, position, self:_isPosed(humanoid.Parent))
	local spotId = part:GetAttribute(ATTRIBUTE.Id)
	local shell = part.Parent
	local body = humanoid.Parent
	if self._onStruck then
		self._onStruck(
			player,
			body,
			type(spotId) == "string" and part:GetAttribute(ATTRIBUTE.Broken) ~= true,
			hit
		)
	end
	if
		type(spotId) ~= "string"
		or part:GetAttribute(ATTRIBUTE.Broken) == true
		or not shell
		or not shell:IsA("Model")
		or not body
		or not body:IsA("Model")
	then
		if
			body
			and body:IsA("Model")
			and WeakSpotContract.IsDown(body, workspace:GetServerTimeNow())
		then
			return self:_strikeDowned(player, body, humanoid, position, damage)
		end
		return damage
	end
	if not self._damage[part] then
		self._damage[part] = 0
		part.Destroying:Once(function()
			self._damage[part] = nil
		end)
	end
	local dealt = damage * WeakSpotContract.DamageMultiplier
	local total = self._damage[part] + dealt
	local broken = total >= humanoid.MaxHealth * WeakSpotContract.BreakFraction
	self._damage[part] = if broken then 0 else total
	part:SetAttribute(
		ATTRIBUTE.Damage,
		if broken
			then 0
			else math.round(total / (humanoid.MaxHealth * WeakSpotContract.BreakFraction) * 50) / 50
	)
	local message = {
		position = position,
		damage = dealt,
		label = part:GetAttribute(ATTRIBUTE.Label),
		broken = broken,
		shooterUserId = player.UserId,
	}
	if not broken then
		self._remote:FireClient(player, message)
		return dealt
	end
	self._remote:FireAllClients(message)
	local kindId = body:GetAttribute(KaijuRoster.CharacterAttribute)
	local kind = if type(kindId) == "string" then kindId else ""
	part:SetAttribute(
		ATTRIBUTE.HealsAt,
		workspace:GetServerTimeNow() + WeakSpotContract.BrokenSeconds
	)
	part:SetAttribute(ATTRIBUTE.Broken, true)
	setGlow(shell, kind, spotId, false)
	self._onBroken(player, body, spotId)
	task.delay(WeakSpotContract.BrokenSeconds, function()
		if part:IsDescendantOf(workspace) then
			part:SetAttribute(ATTRIBUTE.Broken, false)
			setGlow(shell, kind, spotId, true)
		end
	end)
	return dealt
end

return WeakSpotService
