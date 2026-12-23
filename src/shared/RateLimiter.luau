--!strict

-- Lightweight per-player, per-bucket cooldown limiter for untrusted remotes.
export type RateLimiter = {
	Allow: (
		self: RateLimiter,
		player: Player,
		bucket: string,
		minIntervalSeconds: number
	) -> boolean,
	ClearPlayer: (self: RateLimiter, player: Player) -> (),
	ClearAll: (self: RateLimiter) -> (),
}

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new()
	local self = setmetatable({}, RateLimiter)
	self._lastAt = {} :: { [Player]: { [string]: number } }
	return self
end

function RateLimiter:Allow(player: Player, bucket: string, minIntervalSeconds: number): boolean
	local now = os.clock()
	local perPlayer = self._lastAt[player]
	if not perPlayer then
		perPlayer = {}
		self._lastAt[player] = perPlayer
	end
	local previous = perPlayer[bucket]
	if previous ~= nil and (now - previous) < minIntervalSeconds then
		return false
	end
	perPlayer[bucket] = now
	return true
end

function RateLimiter:ClearPlayer(player: Player)
	self._lastAt[player] = nil
end

function RateLimiter:ClearAll()
	table.clear(self._lastAt)
end

return RateLimiter
