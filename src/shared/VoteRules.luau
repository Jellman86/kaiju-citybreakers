--!strict

-- Counts a vote for the map or for the way to play.
--
-- Only what somebody pressed is a vote. Whoever was never asked, or pressed PLAY AGAIN, has
-- none, and does not cancel out the friend who did choose. Between two players most votes
-- are level, so a draw goes to whoever has gone without their pick the longest, and only
-- when that is level too is it left to chance. Plain values in and out; the server keeps
-- how often somebody has missed out (init.server).
local VoteRules = {}

-- `missed` is how many votes in a row this player has not had their way.
export type Ballot = { name: string, choice: string?, missed: number }
-- Most: more votes than anything else. Turn: level, and it was somebody's turn. Luck:
-- level, and drawn. Same: nobody asked for anything.
export type How = "Most" | "Turn" | "Luck" | "Same"
export type Result = {
	id: string,
	how: How,
	-- For the winner, and for whichever came next.
	votes: number,
	against: number,
	-- Whose turn it was.
	turnOf: string?,
}

-- `open` is everything that can win. With no votes for any of it, `usual` does. `pick` says
-- which of a number of level ones is drawn.
function VoteRules.Count(
	open: { string },
	ballots: { Ballot },
	usual: string,
	pick: (count: number) -> number
): Result
	local most, second = 0, 0
	local level = {} :: { string }
	local function votesFor(id: string): (number, number, string?)
		local votes, longest, waiting = 0, 0, nil :: string?
		for _, ballot in ballots do
			if ballot.choice == id then
				votes += 1
				if ballot.missed > longest then
					longest, waiting = ballot.missed, ballot.name
				end
			end
		end
		return votes, longest, waiting
	end
	for _, id in open do
		local votes = votesFor(id)
		if votes > most then
			most, second = votes, most
			level = { id }
		elseif votes > 0 and votes == most then
			second = votes
			table.insert(level, id)
		else
			second = math.max(second, votes)
		end
	end
	if #level == 0 then
		return { id = usual, how = "Same", votes = 0, against = 0 }
	elseif #level == 1 then
		return { id = level[1], how = "Most", votes = most, against = second }
	end
	local longest, due = 0, {} :: { string }
	local turnOf: string? = nil
	for _, id in level do
		local _, missed, name = votesFor(id)
		if missed > longest then
			longest, due, turnOf = missed, { id }, name
		elseif missed == longest and missed > 0 then
			table.insert(due, id)
		end
	end
	if #due == 1 then
		return { id = due[1], how = "Turn", votes = most, against = most, turnOf = turnOf }
	end
	local from = if #due > 0 then due else level
	return {
		id = from[math.clamp(pick(#from), 1, #from)],
		how = "Luck",
		votes = most,
		against = most,
	}
end

-- How many votes in a row this player has now missed out on.
function VoteRules.Missed(before: number, choice: string?, winner: string): number
	if not choice then
		return before
	end
	return if choice == winner then 0 else before + 1
end

return table.freeze(VoteRules)
