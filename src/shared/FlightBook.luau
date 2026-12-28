--!strict

-- The longest flight there has been on this server, for the next one to beat: thrown by the
-- kaiju or clear of a crash of their own. The server measures it and writes it down where
-- everybody can read it, for as long as the server is there. Whoever has left keeps theirs.
-- Nothing is saved.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Best = { metres: number, name: string, userId: number }

local FlightBook = {}

local METRES, NAME, BY = "FlightBest", "FlightBestName", "FlightBestBy"
-- Being knocked over a garden wall is no record, even if nobody has flown yet. Provisional.
FlightBook.Least = 100
FlightBook.NewBest = "NEW SERVER BEST!"

function FlightBook.Get(): Best?
	local metres = ReplicatedStorage:GetAttribute(METRES)
	local name = ReplicatedStorage:GetAttribute(NAME)
	local userId = ReplicatedStorage:GetAttribute(BY)
	if type(metres) ~= "number" or type(name) ~= "string" or type(userId) ~= "number" then
		return nil
	end
	return { metres = metres, name = name, userId = userId }
end

-- Only the server does. Called on the way as well, so that it is known as they land.
function FlightBook.Claim(name: string, userId: number, metres: number)
	local best = FlightBook.Get()
	if metres >= FlightBook.Least and metres > (if best then best.metres else 0) then
		-- The number comes last, because that is what is looked at.
		ReplicatedStorage:SetAttribute(NAME, name)
		ReplicatedStorage:SetAttribute(BY, userId)
		ReplicatedStorage:SetAttribute(METRES, metres)
	end
end

-- For whoever has just flown so many metres, with the best there was as they set off (0 for
-- none). Nothing while the server has yet to say that it is a new one.
function FlightBook.Words(best: Best?, before: number, reader: number, metres: number): string
	if not best then
		return ""
	elseif best.userId == reader and best.metres ~= before then
		return FlightBook.NewBest
	elseif metres > best.metres then
		return ""
	end
	return `SERVER BEST: {best.metres}m, {string.upper(best.name)}`
end

return table.freeze(FlightBook)
