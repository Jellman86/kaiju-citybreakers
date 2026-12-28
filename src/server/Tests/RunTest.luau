--!strict

-- Studio only: a way to try a late round of the run, any set of surprises and the results
-- without playing a whole run first. From the command bar of the server, while it runs:
--   local run = game.ServerStorage.RunTest
--   run:Invoke("done", 3)               -- three rounds are behind us: the next is THE BIG ONE
--                                          (with two here, one has won two of them and the other one)
--   run:Invoke("twists", "night,boom")  -- every round has these; "" for none, nil to stop
--   run:Invoke("win", "Kaiju")          -- the round that is on is over; or "Commanders"
--   run:Invoke("quit")                  -- it is over as if its kaiju had given up: in the
--                                          first minute it counts for nothing
--   run:Invoke("clock", 65)            -- so many seconds are left of the round that is on
--   run:Invoke("finish", "Ram")         -- the kaiju goes down to that: Shot, Gun, Drive, Mine, Ram,
--                                          Strike, Helper, Guns, Units or Rock. Or the last city
--                                          does: Heart, Car, Throw, Fists, Tower, Power or Pack
--   run:Invoke("status")
-- `done` and `twists` are for the lobby. Once the sides are drawn they wait for the next.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)

local RunTest = {}

function RunTest.Start(roundService: any, twistService: any)
	local hook = Instance.new("BindableFunction")
	hook.Name = "RunTest"
	hook.OnInvoke = function(what: string, value: any): string
		if what == "done" then
			roundService:PretendRun(tonumber(value) or 0)
		elseif what == "twists" then
			twistService:Force(
				if value == nil
					then nil
					elseif value == "" then {}
					else string.split(string.gsub(tostring(value), "%s", ""), ",")
			)
		elseif what == "win" then
			if value == "Kaiju" then
				roundService:EndRoundEarly("Kaiju", "Every core is down!")
			else
				roundService:EndRoundEarly("Defenders", "Kaiju defeated!")
			end
		elseif what == "clock" then
			roundService:PretendClock(tonumber(value) or 65)
		elseif what == "finish" then
			roundService:PretendFinish(tostring(value))
		elseif what == "quit" then
			roundService:EndRoundEarly("Defenders", "The kaiju gave up!", true)
		end
		local ids = {} :: { string }
		for _, twist in RoundTwist.InPlay() do
			table.insert(ids, twist.id)
		end
		return `{roundService:GetPhase()}; {roundService:GetRunDone()} of the run done; {RoundTwist.Kind()}: {table.concat(
			ids,
			", "
		)}`
	end
	hook.Parent = ServerStorage
end

return table.freeze(RunTest)
