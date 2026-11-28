-- smoke_hc_saves.lua: the held-calls lane `hc-saves` (the save fields I5, I13 and I15 need; wave 2a, .superpowers/held-calls/PLAN.md section 6).
-- Wave 0 scaffold: no scenarios yet. Both worlds (ARGS.context picks the half; the phone world loads the client half);
-- registered on its own hc(...) line in tools/smoke.py, which loads this file in both worlds even while its name lists
-- are empty (an unwired smoke_*.lua fails the run). The lane adds a scenario here and its name to the matching list on
-- that line (pure / server / client / mobile), and edits only this file, that line and its tools/README.md row.
-- Plain Lua 5.1 syntax only.

local function serverScenarios()
	local S = {}
	return S
end

local function clientScenarios()
	local S = {}
	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
