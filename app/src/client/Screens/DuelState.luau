--!strict
-- No timers or remotes here. Queue acknowledgement and room transitions are separate.
local DuelState = {}
function DuelState.find(rows: any, id: number)
	for _, row in rows or {} do
		if row.userId == id then
			return row
		end
	end
	return nil
end

function DuelState.new()
	return { mode = "Closed", room = 0, round = 0, since = nil, roster = {}, again = false }
end

function DuelState.request(s: any, action: string)
	if action == "open" and s.mode == "Closed" then
		s.mode = "Setup"
	elseif action == "queue" and s.mode == "Setup" then
		s.mode = "Pending"
	elseif action == "cancel" and (s.mode == "Pending" or s.mode == "Searching") then
		s.mode = "Cancelling"
	elseif action == "close" and s.mode == "Setup" then
		s.mode = "Closed"
	else
		return false
	end
	return true
end

function DuelState.status(s: any, entry: any, reason: string?)
	if s.room ~= 0 then
		return false
	end
	if entry then
		if s.mode == "Cancelling" then
			return false
		end
		s.mode = "Searching"
		s.since = entry.since
	elseif reason == "cancelled" or reason == "idle" or reason == "busy" or reason == "loading" then
		s.mode = "Closed"
		s.since = nil
	else
		-- nil status can precede Gather. Only room state may announce a match.
		return false
	end
	return true
end

function DuelState.receive(s: any, phase: string, p: any, id: number)
	if phase == "Home" then
		if s.room ~= 0 then
			s.closedRoom = s.room
			s.me, s.payload, s.prompt = nil, nil, nil
			s.room = 0
			s.mode = "Closed"
			s.round = 0
			s.roster = {}
			s.rival = nil
			s.last = nil
			s.highlight = nil
		end
		return true
	end
	if not (p.duelRoster or p.ranked or p.mode == "RANKED") then
		return s.room == 0
	end
	if not p.room or p.room <= (s.closedRoom or 0) then
		return false
	end
	if s.room ~= 0 and s.room ~= p.room then
		return false
	end
	local n = p.round or 0
	if
		n < s.round
		or (s.mode == "Results" and phase ~= "Results")
		or (n == s.round and phase == "Round" and s.mode == "Reveal")
	then
		return false
	end
	if n == s.round and s.room == p.room and s.prompt and s.prompt ~= p.promptId then
		return false
	end
	if s.room == p.room and s.mode == phase and n == s.round then
		return false
	end
	s.room = p.room
	s.round = n
	s.prompt = p.promptId
	s.mode = phase
	s.since = nil
	local roster = if phase == "Results" then p.duelRoster else p.ranked
	if roster then
		for _, row in roster do
			s.roster[row.userId] = row
			if row.userId ~= id then
				s.rival = row
			end
		end
	end
	s.me = s.roster[id]
	if phase == "Reveal" then
		local mine = DuelState.find(p.players, id)
		local other = s.rival and DuelState.find(p.players, s.rival.userId)
		s.highlight = nil
		if mine and other and s.me and s.me.score and s.rival.score then
			local gap = s.me.score - s.rival.score
			local prior = gap - mine.points + other.points
			if prior < 0 and gap > 0 then
				s.highlight = "YOU TOOK THE LEAD"
			elseif prior > 0 and gap < 0 then
				s.highlight = "RIVAL TOOK THE LEAD"
			elseif gap == 0 then
				s.highlight = "TIED"
			elseif mine.points == other.points then
				s.highlight = "EVEN ROUND"
			elseif mine.points > other.points then
				s.highlight = "ROUND WON"
			else
				s.highlight = "ROUND LOST"
			end
		end
	end
	return true
end
return DuelState
