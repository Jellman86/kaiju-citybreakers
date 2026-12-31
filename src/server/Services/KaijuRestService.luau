--!strict

-- Gives a kaiju its strength back when it keeps away from the cities (KaijuRest), and says on
-- its body how that is going, for everybody to see.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.25

local KaijuRestService = {}
KaijuRestService.__index = KaijuRestService

function KaijuRestService.new(kaijuService: any)
	return setmetatable({
		_kaijuService = kaijuService,
		_clock = 0,
		_health = 0,
		_hurtAt = 0,
		_connection = nil :: RBXScriptConnection?,
	}, KaijuRestService)
end

function KaijuRestService:_step(seconds: number)
	local character = KaijuLocator.Character()
	local health, most = self._kaijuService:GetKaijuHealth()
	if not character or not health or not most or health <= 0 then
		self._health, self._hurtAt = 0, os.clock()
		return
	end
	if health < self._health - 0.5 then
		self._hurtAt = os.clock()
	end
	local pace: KaijuRest.Pace? = nil
	local ceiling = character:GetAttribute(RetreatRules.CeilingAttribute)
	if health < most * (if type(ceiling) == "number" then ceiling else 1) - 1 then
		local rate, how = KaijuRest.Rate(
			WorldPlan.IsClearOfCities(character:GetPivot().Position, KaijuRest.Margin),
			os.clock() - self._hurtAt,
			self._kaijuService:GetKaijuPlayer() == nil
		)
		if rate > 0 then
			self._kaijuService:HealKaiju(rate * seconds)
			pace = how
		end
	end
	if character:GetAttribute(KaijuRest.Attribute) ~= pace then
		character:SetAttribute(KaijuRest.Attribute, pace)
	end
	self._health = self._kaijuService:GetKaijuHealth() or 0
end

function KaijuRestService:Start()
	if self._connection then
		return
	end
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= STEP_SECONDS then
			local seconds = self._clock
			self._clock = 0
			self:_step(seconds)
		end
	end)
end

function KaijuRestService:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
end

return KaijuRestService
