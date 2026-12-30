-- smoke_hc_cards.lua: the held-calls lane `hc-cards` (I2, I6; wave 1c, .superpowers/held-calls/PLAN.md section 5; I6's own
-- plan: .superpowers/held-calls/PLAN_hc-cards_I6.md section 5). Both worlds (ARGS.context picks the half; the phone world
-- loads the client half); registered on its own hc(...) line in tools/smoke.py.
-- I6 (the owner's pick A: a green "+ Invite" block on the Obby party panel's title row, left of Leave, and at the right end
-- of the Dungeon party card's title row; SocialService's invite question asked once a session, the prompt on a tap):
--   hc_i6_mock_doubles        (client world) the mock's SocialService doubles (Mock.Invite: Can, Fail, Latency, CanCalls,
--                             PromptFail, Prompts; Mock.InviteReset): the default answer true, false, an error, a late
--                             answer, a bad argument, the prompt's record; Mock.Invite put back as it was found
--   hc_i6_invite_plank        (client world, a PC-built HUD; 1920x1080 and 1280x720) the question asked once a session; the
--                             Obby panel's InviteParty (green, the plus, left of Leave, Leave's height and centre, the title
--                             whole beside it, the panel's box unchanged); a click prompts once (a 0.8 s lock, no remote,
--                             a failed prompt raises nothing); hidden when full, when Max is reached and for the older
--                             payload; false / an error / a late answer (both cards follow it with no new state sent); the
--                             Dungeon card's InviteButton (the title row's right end, the full title whole beside it, the
--                             window's greens exactly Invite + Ready / Start, a click prompts once, a full party hides it,
--                             no party no block, nothing else in the window moves on PC); no Invite in a third place (the
--                             run card, the obby picker, the match panel); (stand-in fix round 2) at 683x700 and 1280x520
--                             (short windows that are not phones: Ready / Leave right under the title row) the Dungeon
--                             block shows, keeps 4 px of drawn air from Ready / Start and Leave, the floor list unchanged;
--                             (stand-in fix round 3) also at 640x650 and on the laptop screens 1366x768, 1536x864 and
--                             1600x900; at every PC size the Dungeon block's plus lies inside its face as the layout
--                             counts it (1 px or more above and below; the face from the frame's top to the lip pad,
--                             LipPx x scale; (stand-in fix round 6) as drawn, from the dock's 0.909 to 0.999 the plus
--                             starts 1.0 px under the frame's top, over the shine's lower row, and ends 0.6 px over the
--                             drawn 4 px lip at 1512x982, 1.3 px at 1920x1009: plusBand prints it); with the window left
--                             open (the W.inviteKey cache): a full party hides the block,
--                             a freed seat brings it back, a new floor moves the title, a resize to 683x700 keeps the air;
--                             (stand-in fix round 4, the owner's answers of 2026-12-17) also at 2560x1440 and 3840x2160 (the
--                             dock's 1.25), 1920x1009 and 1512x982 (0.909 to 0.999) and 1742x980 (0.907): the plus by the
--                             dock's scale band (plusBand: 9 px under 0.909; Lead's 18 px from 0.909 to 0.999, which may
--                             overlap the shine's lower row; from 1 the window's kit icons' cell with the shine whole) and,
--                             where the title row grows for it (1.25), the floor rows and the box's rows kept;
--                             (stand-in fix round 5) Floors, Party and the Footer the answer-false boxes at every size, the
--                             grown row's too; the block's kit drop shadow exactly where Finish.SmallBlock says (the owner
--                             keeps it at 1.25); plusBand also prints the face under the plus over the drawn lip
--   hc_i6_invite_plank_phone  (phone world, a touch-built HUD; 844x390, 896x414, 640x360, 667x375, 568x320, 390x844,
--                             360x640, a 1024x768 touch tablet, a 700x800 touch window, a 768x1024 portrait tablet and
--                             (stand-in fix round 3) a 1024x600 touch tablet; the Dungeon block's plus inside its face) the
--                             Obby block >= 44 px with its text >= 14.4 px, no two
--                             of Icon / Title / Invite / Leave / Change overlapping, the title "SKY OBBY" or "OBBY" whole,
--                             the panel's box unchanged; it must show for a party of 2 of 4 at every size but 568x320; the
--                             slim bar keeps off the pad's panel at 844x390 and 896x414 (PLAN 4223); the Dungeon block on a
--                             56 px title row, the title one of the ladder's forms, Ready / Leave whole in the box and >= 44
--                             px, every row whose top is in the box whole; it must show at every size but 568x320 (there
--                             the box is today's); a tap prompts once; full parties hide both; one info line per size with
--                             the rows the box shows (T B F C M) and the floor list's whole rows with and without the block;
--                             the Dungeon block's drawn box keeps 4 px from Ready / Start's and Leave's (edges as drawn);
--                             (stand-in fix round 4, the owner's Q6 = (c)) on a touch screen that is not a phone (the tablets,
--                             1366x1024 and the touch windows 700x800 / 500x600 too) the block on the Ready / Leave row's free
--                             end: the title row is the answer-false row, the box shows the same rows (500x600 printed: its
--                             46 px Ready / Leave row grows 9 design px for the 44 px block), the floor rows kept, the own
--                             member row in view wherever it is without the block;
--                             (stand-in fix round 5, the owner's answers of 2026-12-17) + touch screens with no keyboard at
--                             the dock's 1.0 / 1.25 (1920x1080, 2560x1440): there the block is Ready / Leave's height; on the
--                             tablets the 44 px block; its text Ready / Leave's size (16 px at 0.8); Roblox's touch
--                             controls (the jump button over the row's free end) hidden while it shows; the kit shadow rule;
--                             (stand-in fix round 6, the owner's Q5 of 2026-12-17) on the Ready / Leave row the block has
--                             the kit's full frame and lip as Ready / Start and Leave draw them, its word on their line
--                             (0.5 px); every title-row block (PC, phones) slim, edge 2 / lip 4 (both names); at 1920x1080 /
--                             2560x1440 touch the 44 px lines chosen by the screen, so Ready / Leave under 44 px fails there;
--                             (I6 follow-up, 2026-12-21) the phones too: the Dungeon block on the Ready / Leave row at every
--                             size, 568x320 included (the "every size but 568x320" and the title-row lines above no longer
--                             apply to touch), the same rows in the box as without it, 44 px wide too; the Obby touch block's
--                             text Leave's size wherever it shows
--   hc_i6_invite_retry        (client world, I6 follow-up) an error asks once more about 30 s later, never a third time; a
--                             false never; a newer question drops the pending retry
--   (I6 follow-up) hc_i6_invite_plank also: at the dock's 1.25 the grown title row and its block are whole screen px tall
--   hc_s3_party_row_phone     (phone world, lane hc-small3, owner 2026-12-22) T1: on every phone the Dungeon party box's
--                             Ready / Start and Leave keep one box with and without + Invite (the row's end kept free;
--                             390x844: 108.8 px); T2: the READY / countdown line whole in the box at every phone size, right
--                             under Ready / Leave at 568x320, 640x360, 667x375, 844x390, the team row kept where it showed;
--                             (fix round 1) the party's title whole in the box too at 640x360 and 667x375
--   hc_s3_party_floor_phone   (phone world, lane hc-small3 fix round 1) the party's floor is named beside Ready / Leave whatever
--                             happens with the window open: Join on a party of another floor, the leader moving the floor,
--                             the phone turned; the title whole in the box, or the one floor row in view is the party's;
--                             (fix round 4) the party left: the list shows the floor SOLO and PARTY start
--   hc_s3_party_keys_phone    (phone world, lane hc-small3 fix round 1) a phone-size screen with a keyboard (Studio's device
--                             emulator, a small PC window): + Invite on the title row stays whole in the box, Ready / Leave
--                             never move; a narrow PC window's Ready / Leave keep the whole row
--   hc_s3_party_scroll_phone  (phone world, lane hc-small3 fix round 2) the real way in: the party box scrolled by hand to JOIN /
--                             PARTY, the tap, the server's answer: the new box starts at its top (Ready / Leave, the READY line
--                             and the floor in view); also another leader, leaving, opening again; the same box keeps its scroll
--   hc_s3_party_second_tap_phone  (phone world, lane hc-small3 fix round 3) a second tap (or five) on the spot of JOIN / PARTY / LEAVE,
--                             after the server's answer put another box there: nothing is sent, no window or invite opens; the
--                             box's buttons work again after the wait, and the same box's news never starts it; (fix round 4)
--                             the wait ends for good 1.5 s after the change; real news (a friend, the floor, the clock); JOIN
--                             (fix round 4) hc_s3_party_scroll_phone and this one feed a battle team and put the found profile back
--   hc_i6_hidden_same         (client world) and
--   hc_i6_hidden_same_phone   (phone world): "same as base" (green on e0e040b0 by design): with the answer false, with an
--                             error, and with a full party under true, both cards' boxes and texts at the scenario's sizes
--                             equal the record taken on e0e040b0 (tools/fixtures/hc_cards_i6_base_pc.txt /
--                             hc_cards_i6_base_phone.txt), and a copy of the record with one number moved 3 px reads as
--                             different. Boxes are recorded relative to their card (the panel's Root, the Dungeon window's
--                             holder), so the card's place on the screen (the menu column, the dock) is not in the record.
--                             (hc-small3) hc_cards_i6_base_phone.txt re-taken on the lane's head (record mode, moved by
--                             hand): the owner-approved T1 / T2 changes move exactly the Dungeon window's own-party lines
--                             at 568x320, 844x390 (the order Ready / Leave, line, faces, title), 640x360 (title, Ready /
--                             Leave, line, faces: fix round 1) and 390x844 (Ready / Leave 225.6 wide: the row end kept
--                             free), 56 lines; every other line is e0e040b0's (evidence\small3\s3_r1_record_phone_diff_vs_base.txt)
-- The records: record mode (NC_HC_CARDS_I6_RECORD=1 for one command) makes the two hidden_same scenarios write the
-- scratch files <record>.new and FAIL; the builder moves each scratch file onto its record by hand, on the base only. No
-- check ever writes a record. hc_i6_mock_doubles, hc_i6_invite_plank and hc_i6_invite_plank_phone fail on e0e040b0
-- (evidence\cards\I6_red_on_base.log). Every line is guarded: a missing double, hook or block is a FAIL line, never a Lua
-- error. Plain Lua 5.1 syntax only. Deterministic: mock clock only; the viewport, the input, the windows, the warn function
-- and Mock.Invite are put back.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local fmt = string.format

local RECORD_VAR = "NC_HC_CARDS_I6_RECORD"
local RECORD_PC = "tools/fixtures/hc_cards_i6_base_pc.txt"
local RECORD_PHONE = "tools/fixtures/hc_cards_i6_base_phone.txt"

local function recordMode()
	return type(os) == "table" and type(os.getenv) == "function" and os.getenv(RECORD_VAR) == "1"
end

-- a record as lines (CRLF read as LF), or nil (read only)
local function readLines(path)
	local fh = io.open(path, "rb")
	if not fh then
		return nil
	end
	local text = (fh:read("*a") or ""):gsub("\r\n", "\n")
	fh:close()
	if text ~= "" and text:sub(-1) ~= "\n" then
		text = text .. "\n"
	end
	local out = {}
	for line in text:gmatch("([^\n]*)\n") do
		out[#out + 1] = line
	end
	return out
end

-- the file's one writing open: record mode writes the scratch file beside the record, never the record
local function writeScratch(record, lines)
	if not recordMode() then
		return false, "record mode is off"
	end
	local path = record .. ".new"
	local fh = io.open(path, "wb")
	if not fh then
		return false, "could not write " .. path
	end
	fh:write(table.concat(lines, "\n") .. "\n")
	fh:close()
	return true, path
end

local function sameLines(want, got)
	local diffs = {}
	for i = 1, math.max(#want, #got) do
		if want[i] ~= got[i] then
			diffs[#diffs + 1] = fmt("line %d: record %s | now %s", i, tostring(want[i]), tostring(got[i]))
			if #diffs >= 4 then
				break
			end
		end
	end
	return #diffs == 0, table.concat(diffs, " ;; ")
end

local function serverScenarios()
	local S = {}
	return S
end

-- (held-calls I2 cards stage, PLAN_hc-cards_I2cards.md section 5) the stage's own checks, in a function of their own (the
-- client half's locals stay under the limit); E = the client half's helpers (rect, shown, at, the Dungeon window's
-- openers and readers, ...)
local function c3Scenarios(S, E)
	local KC = _G.KC
	local C3 = { E = E }
	------------------------------------------------------------------------------------------------------------------
	-- the I6 seam (the owner's answer of 2026-12-18, PLAN_hc-cards_I2cards.md 5.3): on the Ready / Leave row the + Invite
	-- block is drawn after Leave (Invite.ZIndex > Leave.ZIndex), so Leave's drop shadow goes under the block's edge. Red on
	-- 510a6542 (z 1 = z 1: the block made first, Leave painted over its edge). Mutant M-I6: the ZIndex line removed
	------------------------------------------------------------------------------------------------------------------
	S.hc_i6_seam_on_top = guarded("hc_i6_seam_on_top", function()
		local sizes = { { 1024, 600 }, { 1024, 768 }, { 768, 1024 }, { 1366, 1024 }, { 500, 600 }, { 700, 800 }, { 1920, 1080 }, { 2560, 1440 } }
		local cases = 0
		for _, sz in ipairs(sizes) do
			for _, view in ipairs({ "party", "leader" }) do
				E.at(sz[1], sz[2], true, "hc_i6_seam_on_top dungeon:" .. view, function(tag)
					E.openDungeon(view)
					local c = E.dungeonCard()
					local inv = c and c.Invite
					if T.check(inv ~= nil and inv.Parent ~= nil and inv.Parent.Name == "Buttons" and c.Leave ~= nil,
						tag .. ": the + Invite block is on the Ready / Leave row (Buttons), beside Leave", inv and inv.Parent and inv.Parent.Name or "no block") then
						cases = cases + 1
						T.check(inv.ZIndex > c.Leave.ZIndex, tag .. ": the block is drawn after Leave (Invite.ZIndex > Leave.ZIndex): Leave's drop shadow goes under the block's edge",
							fmt("Invite z %d, Leave z %d", inv.ZIndex, c.Leave.ZIndex))
						local li, lv = E.rect(inv), E.rect(c.Leave)
						T.check(li.X >= lv.R and math.abs((li.Y + li.B) / 2 - (lv.Y + lv.B) / 2) < 0.6,
							tag .. ": the boxes as placed by hand: the block right of Leave, on Leave's centre line", E.show(li) .. " / " .. E.show(lv))
					end
					E.closeDungeon()
				end)
			end
		end
		T.check(cases == #sizes * 2, "hc_i6_seam_on_top: the block is on the Ready / Leave row in all 16 cases (the check never passes empty)", fmt("%d of %d", cases, #sizes * 2))
		KC.flushErrors("hc_i6_seam_on_top")
		KC.flushWarnings("hc_i6_seam_on_top")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- (held-calls I2 cards stage, PLAN_hc-cards_I2cards.md 5.1) the restart rows on the two end cards. The C3 helpers build
	-- the server's messages as the I2 server stage sends them (DungeonState "Restart" Open / Go / Off by run id; the own
	-- MatchResult's Lead / Next; MatchState "Ended" with Restart and Members[i].Stay) and read the sends from Mock.RemoteLog
	------------------------------------------------------------------------------------------------------------------
	local lp = game:GetService("Players").LocalPlayer
	local me = lp.UserId
	local DGN_EMPTY = { Parties = {}, Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 } }
	C3.END = { Floor = 3, Name = "Flooded Vaults", Cleared = true, Reason = "Cleared", Room = 4,
		Totals = { Cash = 1630, Tokens = 170, Xp = 360, Gems = 0 }, FirstClear = { Tokens = 900, Gems = 5 }, Unlocked = 4, NewBest = 3 }
	C3.RUNS = 0
	function C3.pg()
		return lp:FindFirstChildOfClass("PlayerGui")
	end
	function C3.mark()
		return #Mock.RemoteLog
	end
	-- the client's sends after a RemoteLog index: { remote, args... }
	function C3.sent(from)
		local out = {}
		for i = from + 1, #Mock.RemoteLog do
			local r = Mock.RemoteLog[i]
			if r.kind == "server" and type(r.args) == "table" then
				out[#out + 1] = { remote = r.remote, r.args[1], r.args[2], r.args[3], n = r.args.n or 0 }
			end
		end
		return out
	end
	-- how many sends match remote and the given leading args (false counts; args not given are any)
	function C3.count(list, remote, ...)
		local want = { n = select("#", ...), ... }
		local c = 0
		for _, s in ipairs(list) do
			if s.remote == remote then
				local ok = true
				for i = 1, want.n do
					if want[i] ~= s[i] then
						ok = false
					end
				end
				c = c + (ok and 1 or 0)
			end
		end
		return c
	end
	-- the sends that matter here (DungeonRequest, ObbyPick, LeaveMatch), as text
	function C3.says(list)
		local out = {}
		for _, s in ipairs(list) do
			if s.remote == "DungeonRequest" or s.remote == "ObbyPick" or s.remote == "LeaveMatch" then
				out[#out + 1] = s.remote .. "(" .. tostring(s[1]) .. "," .. tostring(s[2]) .. "," .. tostring(s[3]) .. ")"
			end
		end
		return #out > 0 and table.concat(out, " ") or "nothing"
	end
	function C3.restart(t)
		KC.toClient("DungeonState", "Restart", t)
	end
	-- a dungeon run to its End: o.role (Leader / Solo / Member), o.next (4; false: none), o.open (the birth Open, default
	-- true), o.offBefore (an Off between the birth Open and the End), o.For (30; false: no For yet), o.hold (no advance
	-- after the End: its first frame) -> the run id
	function C3.dungeon(o)
		o = o or {}
		C3.RUNS = C3.RUNS + 1
		local id = o.id or ("D" .. (700 + C3.RUNS))
		local nextF = o.next
		if nextF == nil then
			nextF = 4
		elseif nextF == false then
			nextF = nil
		end
		local role = o.role or "Leader"
		lp:SetAttribute("InBattle", id)
		KC.toClient("DungeonState", "Run", { RunId = id, Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 4, RoomCount = 4, Wave = 2, Waves = 2,
			State = "Treasure", Members = { { UserId = me, Name = lp.Name, Downed = false, Left = false }, { UserId = 501, Name = "StormChaser", Downed = false, Left = false } },
			Joinable = false })
		KC.advance(0.3)
		if o.bad then
			C3.restart(o.bad(id)) -- (fix round 1) a malformed birth Open in its place (hc_i2_cards_malformed)
		elseif o.open ~= false then
			C3.restart({ Id = id, Open = true, Role = role, Floor = 3, Next = nextF })
		end
		if o.offBefore then
			C3.restart({ Id = id, Off = true })
		end
		local endP = C3.END
		if o.ups then
			-- (fix round 1) the level-ups End (the render's dungeon:end: a taller card)
			endP = {}
			for k, v in pairs(C3.END) do
				endP[k] = v
			end
			endP.Ups = { { Name = "Stormfang", Level = 20, Ready = true }, { Name = "Magma Cub", Level = 9 } }
		end
		KC.toClient("DungeonState", "End", endP)
		lp:SetAttribute("InBattle", nil)
		if o.hold then
			return id, role, nextF
		end
		KC.advance(0.3)
		if o.open ~= false and o.For ~= false and not o.offBefore and not o.bad then
			C3.restart({ Id = id, Open = true, Role = role, Floor = 3, Next = nextF, For = o.For or 30 })
			KC.advance(0.3)
		end
		return id, role, nextF
	end
	-- the End card and its row's parts (shown ones only)
	function C3.dCard()
		local g = C3.pg():FindFirstChild("NimbusDungeonRun")
		local card = g and g:FindFirstChild("EndCard")
		if not (card and E.shown(card)) then
			return nil
		end
		local c = { Root = card, Row = card:GetAttribute("RestartRow") }
		for _, n in ipairs({ "OkButton", "EndLeaveButton", "EndAgainButton", "EndNextButton", "EndWaitBlock", "EndLine", "Actions" }) do
			local o = card:FindFirstChild(n, true)
			c[n] = (o and E.shown(o)) and o or nil
		end
		return c
	end
	function C3.dClean(id)
		if id then
			C3.restart({ Id = id, Off = true })
		end
		KC.advance(0.3)
		local c = C3.dCard()
		if c and c.OkButton then
			Mock.Click(c.OkButton)
		end
		lp:SetAttribute("InBattle", nil)
		lp:SetAttribute("InMatch", false)
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		KC.advance(60) -- (every End card's window, the hold and the repeats run out)
	end
	-- the obby: MatchState (Playing / Ended) and the own MatchResult
	function C3.ms(over)
		local s = { Phase = "Playing", DifficultyId = "Easy", DifficultyName = "Easy", Seconds = 545, Checkpoint = 4, TotalCheckpoints = 4,
			TokensCollected = 11, TotalTokens = 24,
			Members = { { UserId = me, Name = lp.Name, Health = 1, Downed = false, Finished = false, Tokens = 11 },
				{ UserId = 77, Name = "Buddy", Health = 1, Downed = false, Finished = false, Tokens = 6 } } }
		for k, v in pairs(over or {}) do
			s[k] = v
		end
		return s
	end
	-- o.lead (me; false: no Lead; a number: that player), o.next, o.won (true), o.after (the seconds after the result),
	-- o.alone (lane hc-obbypay: a match of one), o.bonus (10; lane hc-obbypay2: a "Play again" win's), o.down (the player was
	-- down at the finish), o.reason
	function C3.obby(o)
		o = o or {}
		lp:SetAttribute("InMatch", true)
		KC.toClient("MatchState", C3.ms(o.alone and { Members = { C3.ms().Members[1] } } or nil))
		KC.advance(0.5)
		local r = { Won = o.won ~= false, Reason = o.reason or "victory", Seconds = 187, MatchTokens = 11, Bonus = o.bonus or 10, DifficultyId = "Easy", DifficultyName = "Easy",
			Stars = 1, TotalTokens = 24, Members = { { Name = lp.Name, MatchTokens = 11, Finished = true, Downed = false },
				{ Name = "Buddy", MatchTokens = 6, Finished = true, Downed = false } } }
		if o.alone then
			r.Members[2] = nil
		end
		if o.down then
			r.Members[1].Finished, r.Members[1].Downed = false, true
		end
		if o.lead ~= false then
			r.Lead = (type(o.lead) == "number") and o.lead or me
		end
		r.Next = o.next
		KC.toClient("MatchResult", r)
		KC.advance(o.after or 1.2)
	end
	-- MatchState "Ended": o.lead, o.restart ({ Level, In }), o.stay (my Members entry's Stay), o.alone (a match of one)
	function C3.ended(o)
		o = o or {}
		local s = C3.ms({ Phase = "Ended", Lead = o.lead, Restart = o.restart })
		if o.alone then
			s.Members[2] = nil
		end
		for _, m in ipairs(s.Members) do
			m.Finished = true
		end
		s.Members[1].Stay = (o.stay == true) or nil
		KC.toClient("MatchState", s)
	end
	function C3.oCard()
		local g = C3.pg():FindFirstChild("NimbusNotify")
		local card = g and g:FindFirstChild("ResultCard", true)
		if not (card and E.shown(card)) then
			return nil
		end
		local c = { Root = card, Row = card:GetAttribute("RestartRow"), Tier = card:GetAttribute("Tier") }
		for _, n in ipairs({ "ResultLeaveButton", "ResultAgainButton", "ResultNextButton", "ResultLine", "Actions", "Footer" }) do
			local x = card:FindFirstChild(n, true)
			c[n] = (x and E.shown(x)) and x or nil
		end
		return c
	end
	function C3.oX(c)
		local x = c and (c.Root:FindFirstChild("CloseButton", true) or c.Root:FindFirstChild("Close", true))
		return (x and x:IsA("GuiButton")) and x or nil
	end
	function C3.oClean()
		KC.toClient("MatchState", nil)
		lp:SetAttribute("InMatch", false)
		KC.advance(16)
	end
	-- the toasts drawn since the call (ToastSlot frames, sampled at each poll)
	function C3.toasts()
		local seen, n = {}, 0
		local function poll()
			local g = C3.pg():FindFirstChild("NimbusNotify")
			for _, d in ipairs(g and g:GetDescendants() or {}) do
				if d.Name == "ToastSlot" and not seen[d] then
					seen[d] = true
					n = n + 1
				end
			end
			return n
		end
		poll()
		n = 0
		return poll
	end
	function C3.step(seconds, poll)
		local t = 0
		while t < seconds - 1e-6 do
			KC.advance(math.min(0.1, seconds - t))
			t = t + 0.1
			if poll then
				poll()
			end
		end
	end
	-- a window over the card (CL3): the Index, opened as the menu opens it -> whether a CL3 window is open
	function C3.openWindow()
		for _, path in ipairs({ "Controllers/IndexController", "Controllers/MenuController" }) do
			local m = E.client(path)
			if m and type(m.Open) == "function" then
				pcall(m.Open, "Index")
				KC.advance(0.2)
				if type(m.IsOpen) == "function" then
					local ok, v = pcall(m.IsOpen)
					if ok and v == true then
						return true
					end
				end
			end
		end
		return false
	end
	-- (fix round 1, plan 3.4: every CL3 window, not the Index alone) runs fn() with one controller reading as open: its
	-- IsOpen answers true (the cards ask exactly that), then puts the controller's own IsOpen back -> fn's result
	function C3.withOpen(name, fn)
		local m = E.client("Controllers/" .. name)
		if not (m and type(m.IsOpen) == "function") then
			return nil, name .. " has no IsOpen"
		end
		local own = m.IsOpen
		m.IsOpen = function()
			return true
		end
		local ok, r = pcall(fn)
		m.IsOpen = own
		if not ok then
			error(r, 0)
		end
		return r
	end
	C3.CL3_DUNGEON = { "MenuController", "IndexController", "FusionController", "CareController", "ArenaController", "ObbyController" }
	C3.CL3_OBBY = { "MenuController", "IndexController", "FusionController", "CareController", "ArenaController", "ObbyController", "DungeonController" }
	-- (fix round 1) Roblox's own jump button and thumbstick in screen px while its touch controls show
	-- (GuiService.TouchControlsEnabled): the jump by MovementController's numbers (70 px on a screen whose short side is
	-- 500 or less, 20 px off the foot; else 120 px, 90 px off it; 10 px in from the right past half a button), the stick as
	-- smoke_release_client's stickRects (the classic stick or the dynamic stick's idle ring, whichever is bigger)
	function C3.touchBoxes()
		local UIS = game:GetService("UserInputService")
		local GS = game:GetService("GuiService")
		if not (UIS.TouchEnabled and GS.TouchControlsEnabled) then
			return {}
		end
		local w, h = Mock.Viewport.X, Mock.Viewport.Y
		local small = math.min(w, h) <= 500
		local J = small and 70 or 120
		local jy1 = h - (small and 20 or 0.75 * J)
		local stick = small and { X = 25, Y = h - 96, R = 104, B = h - 19 } or { X = 58, Y = h - 210, R = 206, B = h - 38 }
		return { { name = "Roblox's jump button", r = { X = w - (1.5 * J - 10), Y = jy1 - J, R = w - (0.5 * J - 10), B = jy1 } },
			{ name = "the thumbstick", r = stick } }
	end
	function C3.textOf(o)
		return o and tostring(o.Text) or "nil"
	end
	-- (c4, the renderer's "overflow their box": "Leader picks next" on two lines in a 30 design px line box) a text's lines at
	-- real widths: every line inside the box's width and the lines (TextSize each) inside its height, padding taken off
	function C3.linesFit(o)
		local k = math.max(1e-6, E.scaleOf(o))
		local Theme = E.shared("Theme")
		local font = (Theme and type(Theme.FontOf) == "function" and Theme.FontOf(o)) or o.Font
		local size = o.TextSize * k
		local pad = o:FindFirstChildOfClass("UIPadding")
		local w = o.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local h = o.AbsoluteSize.Y - (pad and (pad.PaddingTop.Offset + pad.PaddingBottom.Offset) * k or 0)
		local function width(s)
			return SmokeCommon.RealWidth(s, size, font, true) or 0
		end
		-- (fix round 2) a "\n" in the text breaks the line there (the obby note's "Easy\nstarts in 3"); -> ok, why, lines, the
		-- last line's words
		local n, line, widest = 0, "", 0
		for para in (tostring(E.capsOf(o)) .. "\n"):gmatch("([^\n]*)\n") do
			n, line = n + 1, ""
			for word in para:gmatch("%S+") do
				local try = (line == "") and word or (line .. " " .. word)
				if o.TextWrapped and line ~= "" and width(try) > w + 0.5 then
					n, line = n + 1, word
				else
					line = try
				end
				widest = math.max(widest, width(line))
			end
		end
		n = math.max(1, n)
		return widest <= w + 0.5 and n * size <= h + 0.5, fmt("'%s' %d line(s) of %.1f px, widest %.1f, in %.1f x %.1f", (C3.textOf(o):gsub("\n", "\\n")), n, size, widest, w, h), n, line
	end
	-- a text reads whole (one line at its real width, or wrapped on purpose) at 18 design px or more, its lines inside its box
	function C3.readable(o, tag)
		T.check(o.TextSize >= 18 - 1e-6, tag .. ": " .. o.Name .. "'s words at 18 design px or more", fmt("%s %d", C3.textOf(o), o.TextSize))
		if not o.TextWrapped then
			local ok, why = E.whole(o)
			T.check(ok, tag .. ": " .. o.Name .. "'s words read whole (not cut, no ...)", why)
		else
			T.check(o.TextFits ~= false and not tostring(o.Text):find("%.%.%.$"), tag .. ": " .. o.Name .. "'s two lines fit", C3.textOf(o))
		end
		local okL, whyL = C3.linesFit(o)
		T.check(okL, tag .. ": " .. o.Name .. "'s lines fit its box (width and height) at real widths", whyL)
	end
	-- a plank is 44 screen px tall, or a clear pad on it is
	function C3.tall(b, tag)
		local h = b.AbsoluteSize.Y
		local pad = b:FindFirstChild(b.Name .. "Hit", true)
		local ph = pad and pad.AbsoluteSize.Y or 0
		T.check(h >= 44 - 0.5 or ph >= 44 - 0.5, tag .. ": " .. b.Name .. " is 44 screen px tall or has a pad that is", fmt("plank %.1f, pad %.1f", h, ph))
	end
	-- (fix round 2, the gate's footer finding: c4_g2look_footer_gap.txt, 64 views with "Back to lobby" on the planks' wood
	-- and shadow) the footer's line box starts 2 screen px or more under the lowest thing a row's planks draw: their wood
	-- (the SignEdge stroke past the box) and their hard shadow (FinishShadow's FarB / NearB). The line box, not the ink: the
	-- ink starts lower still, so this is the stricter rule -> ok, why
	function C3.footerClear(c, names)
		local foot = c.Footer
		local low, what = -math.huge, "nothing"
		for _, n in ipairs(names) do
			local o = c[n]
			if o and o:IsA("GuiButton") then
				local e = o:FindFirstChild("SignEdge")
				local t = (e and e:IsA("UIStroke")) and e.Thickness * E.scaleOf(o) or 0
				if E.rect(o).B + t > low then
					low, what = E.rect(o).B + t, n .. "'s wood"
				end
				local sh = o:FindFirstChild("FinishShadow")
				for _, part in ipairs(sh and sh:GetChildren() or {}) do
					if part:IsA("GuiObject") and E.shown(part) and E.rect(part).B > low then
						low, what = E.rect(part).B, n .. "'s shadow " .. part.Name
					end
				end
			end
		end
		if not (foot and low > -math.huge) then
			return false, "no footer or no plank"
		end
		local r, k = E.rect(foot), E.scaleOf(foot)
		local lineTop = r.Y + (r.B - r.Y - foot.TextSize * k) / 2
		return lineTop - low >= 2 - 1e-6, fmt("the footer's line box at %.1f, %s ends at %.1f: %.1f px of paper", lineTop, what, low, lineTop - low)
	end
	function C3.kind(b)
		return b and b:GetAttribute("Kind") or "none"
	end
	local function oneOf(text, list)
		for w in (list .. "|"):gmatch("([^|]*)|") do
			if text == w then
				return true
			end
		end
		return false
	end

	------------------------------------------------------------------------------------------------------------------
	-- the rows' look, as each state calls for it (hc_i2_cards: PC sizes; hc_i2_cards_phone: phones and touch tablets)
	------------------------------------------------------------------------------------------------------------------
	local PLANKS3 = { EndLeaveButton = "Leave", EndAgainButton = "Again", EndNextButton = "Next floor" }
	local DSTATES = {
		{ "solo", { role = "Solo" }, { "EndLeaveButton", "EndAgainButton", "EndNextButton" }, 1, PLANKS3 },
		{ "leader", { role = "Leader" }, { "EndLeaveButton", "EndAgainButton", "EndNextButton" }, 1, PLANKS3 },
		{ "nonext", { role = "Leader", next = false }, { "EndLeaveButton", "EndAgainButton" }, 1, PLANKS3 },
		{ "wait", { role = "Leader", For = false }, { "EndLeaveButton", "EndWaitBlock" }, 0, { EndLeaveButton = "Leave", EndWaitBlock = "Waiting for your party" } },
		{ "member", { role = "Member" }, { "EndLeaveButton", "EndLine" }, 0, { EndLeaveButton = "Leave", EndLine = "The leader picks what's next" } },
		{ "note", { role = "Member", go = true }, { "EndLeaveButton", "EndLine" }, 0, { EndLeaveButton = "Leave", EndLine = "Floor 4 starts in 3|Starts in 3|Floor 4 starts in 2|Starts in 2" } },
	}
	-- (fix round 2, the gate's N-D1 / N-D2 mutants) the dungeon card shows the owner's words, "Waiting for your party" and
	-- "The leader picks what's next", at every checked size (they fit everywhere today): the short forms no longer pass
	-- (fix round 1) [6]: the words on a Full or Compact card (PC, the big tablets), where the owner's words fit beside their
	-- neighbour (the real widths): "Play again" beside "Try <level>", "The leader picks what's next" on two lines beside Leave.
	-- A Mini / Micro card (the phones) may fall to the short form only where the full one truly does not fit (FitRung, the
	-- record's size list). The note keeps the level's name at every size ("Easy starts in 3")
	local OSTATES = {
		{ "leader", { lead = true }, { "ResultAgainButton" }, 1, { ResultAgainButton = "Play again" } },
		{ "unlock", { lead = true, next = "Medium" }, { "ResultAgainButton", "ResultNextButton" }, 1, { ResultAgainButton = "Play again|Again", ResultNextButton = "Try Medium" },
			{ ResultAgainButton = "Play again", ResultNextButton = "Try Medium" } },
		{ "longnext", { lead = true, next = "Extreme" }, { "ResultAgainButton", "ResultNextButton" }, 1, { ResultAgainButton = "Play again|Again", ResultNextButton = "Try Extreme" },
			{ ResultAgainButton = "Play again", ResultNextButton = "Try Extreme" } },
		{ "member", { lead = 77 }, { "ResultLeaveButton", "ResultLine" }, 0, { ResultLeaveButton = "Leave", ResultLine = "The leader picks what's next|Leader picks next" },
			{ ResultLeaveButton = "Leave", ResultLine = "The leader picks what's next" } },
		{ "note", { lead = 77, note = true }, { "ResultLeaveButton", "ResultLine" }, 0, { ResultLeaveButton = "Leave", ResultLine = "Easy starts in 3|Easy starts in 2|Easy\nstarts in 3|Easy\nstarts in 2" } },
	}
	-- the HUD's touch keys as boxes (a phone keeps the rows off them)
	local function keyBoxes()
		local out = {}
		local mobile = C3.pg():FindFirstChild("MobileControls")
		for _, name in ipairs({ "RunButton", "DashButton" }) do
			local b = mobile and mobile:FindFirstChild(name, true)
			if b and E.shown(b) and b.AbsoluteSize.X > 4 then
				out[#out + 1] = { name = name, r = E.rect(b) }
			end
		end
		return out
	end
	-- one card's row against its state: the names, the words, readable, the greens, 44 px, whole px, inside the card, and
	-- clear of the boxes in `clear` (fix round 1: each plank's Hit pad too, and FitRung under 5). obby = true (fix round 1,
	-- the obby card's own look): the row and its planks on whole screen px of the card (PixelCrisp, as the stat rows), its
	-- outer edges on the stat rows', one text size in the row, two planks with even side air, and 2 screen px or more of
	-- air between a plank's words and its lip
	local function rowLook(tag, c, names, wantGreens, words, clear, obby)
		local green = 0
		local sizes, pads = {}, {}
		local function wholePx(o)
			local p, s, rp = o.AbsolutePosition, o.AbsoluteSize, c.Root.AbsolutePosition
			local function w(v)
				return math.abs(v - math.floor(v + 0.5)) < 0.02
			end
			return w(p.X - rp.X) and w(p.Y - rp.Y) and w(s.X) and w(s.Y), fmt("at %.2f,%.2f in the card, %.2f x %.2f", p.X - rp.X, p.Y - rp.Y, s.X, s.Y)
		end
		for _, n in ipairs(names) do
			local o = c[n]
			if T.check(o ~= nil, tag .. ": " .. n .. " shows", tostring(c.Row)) then
				T.check(oneOf(tostring(o.Text), words[n]), tag .. ": " .. n .. " reads \"" .. words[n]:gsub("\n", "\\n") .. "\"", (C3.textOf(o):gsub("\n", "\\n")))
				C3.readable(o, tag)
				T.check(E.inside(E.rect(o), E.rect(c.Root), 0.6), tag .. ": " .. n .. " inside the card", E.show(E.rect(o)) .. " in " .. E.show(E.rect(c.Root)))
				local rung = o:GetAttribute("FitRung")
				T.check(rung == nil or rung < 5, tag .. ": " .. n .. " fits on a rung of the words ladder (FitRung < 5: never \"nothing fits\")", tostring(rung))
				sizes[#sizes + 1] = o.TextSize
				local pad = o:FindFirstChild(n .. "Hit", true)
				pad = (pad and E.shown(pad)) and pad or nil
				if o:IsA("GuiButton") then
					C3.tall(o, tag)
					green = green + (C3.kind(o) == "green" and 1 or 0)
					-- (on whole design px inside the card: the card itself sits where today's card sits, which the mock puts on
					-- a fractional screen px at a fractional scale, OK included)
					local k = math.max(1e-6, E.scaleOf(o))
					local dx, dy = (o.AbsolutePosition.X - c.Root.AbsolutePosition.X) / k, (o.AbsolutePosition.Y - c.Root.AbsolutePosition.Y) / k
					if not obby then
						T.check(math.abs(dx - math.floor(dx + 0.5)) < 0.02 and math.abs(dy - math.floor(dy + 0.5)) < 0.02, tag .. ": " .. n .. " on whole design px inside the card", fmt("%.2f,%.2f", dx, dy))
					end
					-- (fix round 1) the obby's planks: whole SCREEN px of the card below, the stronger rule (whole design px at 0.8
					-- put a plank's edge on 0.4 px: c4_g1look_z_obby844_rows, its soft edges)
					if obby then
						local okW, whyW = wholePx(o)
						T.check(okW, tag .. ": " .. n .. " on whole screen px of the card (PixelCrisp, as the stat rows)", whyW)
						-- the words' ink against the lip: the line box sits in the face above the lip (LipPad); the renderer draws
						-- FredokaOne's descenders 0.1 em under its line box (c4_g1look_z_obby844_rows: "Try Medium" at 14.4 px, its
						-- ink 0.8 px under the box), so the air is half the face less half the lines less 0.1 em
						local lip = o:FindFirstChild("Lip")
						local lipH = (lip and lip:IsA("GuiObject")) and lip.AbsoluteSize.Y or 8 * k
						local _, _, nl = C3.linesFit(o)
						local air = (o.AbsoluteSize.Y - lipH) / 2 - (nl or 1) * o.TextSize * k / 2 - 0.1 * o.TextSize * k
						T.check(air >= 2 - 1e-6, tag .. ": " .. n .. "'s words keep 2 screen px or more above its lip", fmt("%.2f px (plank %.1f, lip %.1f, %d line(s) of %.1f px)", air, o.AbsoluteSize.Y, lipH, nl or 1, o.TextSize * k))
						pads[#pads + 1] = (o.AbsoluteSize.X - E.realW(o)) / 2 / k
					end
				end
				for _, key in ipairs(clear) do
					-- (a line is no target: only the planks and their pads keep off the X's own 44 px pad)
					if not (key.buttonsOnly and not o:IsA("GuiButton")) then
						T.check(not E.overlap(E.grow(E.rect(o), key.gap or 0), key.r), tag .. ": " .. n .. " clear of " .. key.name, E.show(E.rect(o)) .. " / " .. E.show(key.r))
					end
					if pad then
						T.check(not E.overlap(E.rect(pad), key.r), tag .. ": " .. n .. "'s tap pad clear of " .. key.name, E.show(E.rect(pad)) .. " / " .. E.show(key.r))
					end
				end
			end
		end
		T.check(green == wantGreens, tag .. ": " .. wantGreens .. " green plank(s) (one on a planks row, none on a line row)", tostring(green))
		local painted = c.Actions and E.greens(c.Actions) or {}
		T.check(#painted == wantGreens, tag .. ": the faces painted green match (" .. wantGreens .. ")", table.concat(painted, ","))
		T.check(c.OkButton == nil, tag .. ": the row takes OK's place (no OK)", c.OkButton and "OK shows" or "")
		if obby then
			local same = true
			for _, s in ipairs(sizes) do
				same = same and s == sizes[1]
			end
			T.check(same, tag .. ": one text size in the row", table.concat(sizes, ","))
			if #pads == 2 then
				T.check(math.abs(pads[1] - pads[2]) <= 2, tag .. ": the two planks' words have even side air (2 design px apart at most)", fmt("%.1f / %.1f", pads[1], pads[2]))
			end
			if c.Actions then
				local okW, whyW = wholePx(c.Actions)
				T.check(okW, tag .. ": the row on whole screen px of the card", whyW)
				local stat = c.Root:FindFirstChild("RowTokens", true) or c.Root:FindFirstChild("RowTime", true)
				local first, last = c[names[1]], c[names[#names]]
				if stat and first and last then
					-- (the wood drawn: each box less its SignEdge stroke, Thickness design px under the card's scale)
					local function wood(o)
						local e = o:FindFirstChild("SignEdge")
						local t = (e and e:IsA("UIStroke")) and e.Thickness * E.scaleOf(o) or 0
						local r = E.rect(o)
						return r.X - t, r.R + t
					end
					-- (an end that is a plank: a line at the right end has no wood)
					local sx0, sx1 = wood(stat)
					local fx0 = wood(first)
					local _, lx1 = wood(last)
					local leftOk = (not first:IsA("GuiButton")) or math.abs(fx0 - sx0) < 0.6
					local rightOk = (not last:IsA("GuiButton")) or math.abs(lx1 - sx1) < 0.6
					T.check(leftOk and rightOk, tag .. ": the row's outer edges (its planks' wood) on the stat rows' (the approved picture)",
						fmt("row %.1f..%.1f, %s %.1f..%.1f", fx0, lx1, stat.Name, sx0, sx1))
				end
			end
		end
	end
	-- (fix round 1) every box a row keeps clear of: the touch RUN / DASH keys, Roblox's jump button and stick while they show
	local function clearBoxes()
		local out = keyBoxes()
		for _, b in ipairs(C3.touchBoxes()) do
			out[#out + 1] = b
		end
		return out
	end
	C3.UPS = 0
	-- (fix round 1) part: "dungeon" or "obby", one scenario each (the 600 s scenario deadline: in the targeted run's crowded
	-- client world the PC looks of both cards took longer than it under load, c4_fr1_targeted_head_87a6ef21.log)
	local function looks(label, sizes, touch, part)
		local cases = 0
		for _, sz in ipairs(sizes) do
			if part == "dungeon" then
			E.at(sz[1], sz[2], touch, label .. " dungeon", function(tag)
				local MC = E.client("Controllers/MovementController")
				if touch and MC and type(MC._TouchButtons) == "function" then
					MC._TouchButtons(true)
				end
				KC.advance(0.4)
				local keys = #keyBoxes()
				for _, st in ipairs(DSTATES) do
					local id = C3.dungeon(st[2])
					if st[2].go then
						C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
						KC.advance(0.3)
					end
					local c = C3.dCard()
					if T.check(c ~= nil and c.Row ~= nil and c.Row ~= "none", tag .. " " .. st[1] .. ": the End card shows its restart row", c and tostring(c.Row) or "no card") then
						cases = cases + 1
						rowLook(tag .. " " .. st[1], c, st[3], st[4], st[5], clearBoxes())
					end
					C3.dClean(id)
					-- (a row over RUN / DASH: the keys step aside while it shows, as a phone's End card's do) back once it goes
					T.check(#keyBoxes() == keys, tag .. " " .. st[1] .. ": the RUN / DASH keys show again once the card goes", fmt("%d of %d", #keyBoxes(), keys))
				end
				-- (fix round 1) the level-ups End (a taller card, the render's dungeon:end) with the planks: on a touch screen
				-- clear of Roblox's jump button and stick wherever they still show, as every state above
				if touch then
					for i = 1, 3 do
						local st = DSTATES[i]
						local id = C3.dungeon({ role = st[2].role, next = st[2].next, ups = true })
						local c = C3.dCard()
						if T.check(c ~= nil and c.Row ~= nil and c.Row ~= "none", tag .. " " .. st[1] .. " level-ups: the End card shows its restart row", c and tostring(c.Row) or "no card") then
							C3.UPS = C3.UPS + 1
							rowLook(tag .. " " .. st[1] .. " level-ups", c, st[3], st[4], st[5], clearBoxes())
						end
						C3.dClean(id)
					end
				end
				C3.dungeon({ open = false })
				local c = C3.dCard()
				T.check(c ~= nil and c.OkButton ~= nil and c.EndLeaveButton == nil and c.Actions == nil, tag .. " today: no record, today's card with OK and no row", c and tostring(c.Row) or "no card")
				C3.dClean(nil)
			end)
			end
			if part == "obby" then
			E.at(sz[1], sz[2], touch, label .. " obby", function(tag)
				local MC = E.client("Controllers/MovementController")
				if touch and MC and type(MC._TouchButtons) == "function" then
					MC._TouchButtons(true)
				end
				KC.advance(0.4)
				local keys = #keyBoxes()
				-- today's card's height here (no Lead: today's ladder): where even it does not fit its room, the row's card
				-- is the ladder's last rung (Micro-B) and no taller than today's (D-C9: Micro-B fits wherever today's Micro does)
				C3.obby({ lead = false })
				local today = C3.oCard()
				local todayH = today and today.Root:GetAttribute("PanelH")
				C3.oClean()
				for _, st in ipairs(OSTATES) do
					C3.obby({ lead = st[2].lead, next = st[2].next })
					if st[2].note then
						C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 }, stay = true })
						KC.advance(0.4)
					end
					local c = C3.oCard()
					if T.check(c ~= nil and c.Row ~= nil and c.Row ~= "none", tag .. " " .. st[1] .. ": the result card shows its restart row", c and tostring(c.Row) or "no card") then
						cases = cases + 1
						local room, ph = c.Root:GetAttribute("Room"), c.Root:GetAttribute("PanelH")
						local short = type(todayH) == "number" and type(room) == "number" and todayH > room + 0.5
						T.check(type(room) == "number" and type(ph) == "number" and (ph <= room + 0.5 or (short and c.Tier == "Micro-B" and ph <= todayH + 0.5)),
							tag .. " " .. st[1] .. ": the card fits its room, or (where today's card does not either) is Micro-B and no taller than today's (" .. tostring(c.Tier) .. ")",
							fmt("%s / room %s / today's %s", tostring(ph), tostring(room), tostring(todayH)))
						local clear = clearBoxes()
						local x = C3.oX(c)
						if x and E.shown(x) then
							clear[#clear + 1] = { name = "the X", r = E.rect(x) }
							-- (fix round 1) and the X's own 44 px tap pad (touch): a thumb for a plank never lands on the X's pad
							local xh = x:FindFirstChild("CloseHit")
							if xh and E.shown(xh) then
								clear[#clear + 1] = { name = "the X's tap pad (CloseHit)", r = E.rect(xh), buttonsOnly = true }
							end
						end
						local full = c.Tier == "Full" or c.Tier == "Compact"
						rowLook(tag .. " " .. st[1] .. " (" .. tostring(c.Tier) .. ")", c, st[3], st[4], (full and st[6]) or st[5], clear, true)
						if st[1] == "note" then
							T.check(c.Footer == nil, tag .. " note: the footer is hidden while the note shows", c.Footer and c.Footer.Text or "")
							-- (fix round 2, the gate's look finding: "Easy starts in" / "3") on two lines the count never stands alone
							if c.ResultLine then
								local _, whyN, nl, last = C3.linesFit(c.ResultLine)
								T.check(nl == 1 or not tostring(last):find("^%d+$"), tag .. " note (" .. tostring(c.Tier) .. "): on two lines the count keeps its words (never a lone \"3\")", whyN .. " last line '" .. tostring(last) .. "'")
								-- (I6 follow-up, gate 3 G3-M5: the 1.15 pitch had no check of its own) the note broken before "starts": its lines 1.15
								-- apart (at 1.0 "Easy"'s y touched the i's dot under it) and its box as tall as those two lines
								if tostring(c.ResultLine.Text):find("\n") then
									local L = c.ResultLine
									T.check(L.LineHeight >= 1.15 - 1e-3 and L.Size.Y.Offset >= 2 * L.TextSize * 1.15 - 1e-3,
										tag .. " note (" .. tostring(c.Tier) .. "): the broken note's lines are 1.15 apart, its box as tall as the two lines (G3-M5)",
										fmt("LineHeight %.2f, box %.1f design px for %d px text", L.LineHeight, L.Size.Y.Offset, L.TextSize))
								end
							end
						else
							-- (fix round 2) or, only on a Micro-B card where today's card is short of its room too (D-C9 keeps it no
							-- taller than today's), the footer steps aside while the row shows (FootAside; owner question Q-C14)
							if c.Footer then
								local okF, whyF = C3.footerClear(c, st[3])
								T.check(okF, tag .. " " .. st[1] .. " (" .. tostring(c.Tier) .. "): \"Back to lobby\" starts 2 screen px or more under the planks' wood and shadow (fix round 2)", whyF)
							else
								T.check(c.Tier == "Micro-B" and short and c.Root:GetAttribute("FootAside") == true,
									tag .. " " .. st[1] .. " (" .. tostring(c.Tier) .. "): no footer only where Micro-B keeps today's height (today's card short of room too) (fix round 2)",
									fmt("%s / room %s / today's %s", tostring(ph), tostring(room), tostring(todayH)))
							end
						end
						-- (fix round 2, the gate's "one rung" finding) the Full tier picks one text size for a state at every PC size
						if c.Tier == "Full" and c[st[3][#st[3]]] then
							C3.FULLSIZE[st[1]] = C3.FULLSIZE[st[1]] or {}
							local seen = C3.FULLSIZE[st[1]]
							seen[c[st[3][#st[3]]].TextSize] = (seen[c[st[3][#st[3]]].TextSize] or "") .. tag .. " "
						end
					end
					C3.oClean()
					T.check(#keyBoxes() == keys, tag .. " " .. st[1] .. ": the RUN / DASH keys show again once the card goes", fmt("%d of %d", #keyBoxes(), keys))
				end
				C3.obby({ lead = false })
				local c = C3.oCard()
				T.check(c ~= nil and c.Actions == nil and c.Footer ~= nil and tostring(c.Footer.Text):find("Back to lobby in") ~= nil,
					tag .. " today: no Lead, today's card and footer", c and (c.Footer and c.Footer.Text or "no footer") or "no card")
				C3.oClean()
			end)
			end
		end
		return cases
	end
	-- the plan's 3.7 lists. (fix round 1) PC: 1536x864 added, 1600x900 kept. Touch: 932x430, 430x932, 820x1180 added (926x428,
	-- 428x926 and 1024x600 kept)
	C3.PC = { { 1280, 720 }, { 1366, 768 }, { 1536, 864 }, { 1600, 900 }, { 1920, 1080 }, { 2560, 1440 } }
	C3.TOUCH = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 740, 360 }, { 812, 375 }, { 844, 390 }, { 896, 414 }, { 926, 428 }, { 932, 430 },
		{ 360, 640 }, { 375, 667 }, { 390, 844 }, { 414, 896 }, { 428, 926 }, { 430, 932 },
		{ 1024, 600 }, { 1024, 768 }, { 768, 1024 }, { 1366, 1024 }, { 1180, 820 }, { 820, 1180 } }

	-- (I6 follow-up, gate 3: hc_i2_cards took 368 s of the 600 s scenario deadline in the crowded targeted list) the dungeon
	-- card's PC looks split by size, as hc_i2_cards_phone / _tablet: the three smaller PC sizes here, the three larger in
	-- hc_i2_cards_big. Every assertion kept; the count checks per scenario over its own sizes, plus a size-count check each
	C3.PC_SMALL, C3.PC_BIG = {}, {}
	for _, sz in ipairs(C3.PC) do
		local list = (sz[1] < 1600) and C3.PC_SMALL or C3.PC_BIG
		list[#list + 1] = sz
	end
	S.hc_i2_cards = guarded("hc_i2_cards", function()
		local sizes = C3.PC_SMALL
		local cases = looks("hc_i2_cards", sizes, false, "dungeon")
		T.check(#sizes == 3, "hc_i2_cards: the three smaller PC sizes of C3.PC (1280x720, 1366x768, 1536x864; the rest in hc_i2_cards_big)", fmt("%d", #sizes))
		T.check(cases == #sizes * #DSTATES, "hc_i2_cards: every dungeon state shows its row at every PC size", fmt("%d of %d", cases, #sizes * #DSTATES))
		KC.flushErrors("hc_i2_cards")
		KC.flushWarnings("hc_i2_cards")
	end)
	S.hc_i2_cards_big = guarded("hc_i2_cards_big", function()
		local sizes = C3.PC_BIG
		local cases = looks("hc_i2_cards_big", sizes, false, "dungeon")
		T.check(#sizes == 3, "hc_i2_cards_big: the three larger PC sizes of C3.PC (1600x900, 1920x1080, 2560x1440)", fmt("%d", #sizes))
		T.check(cases == #sizes * #DSTATES, "hc_i2_cards_big: every dungeon state shows its row at every PC size", fmt("%d of %d", cases, #sizes * #DSTATES))
		KC.flushErrors("hc_i2_cards_big")
		KC.flushWarnings("hc_i2_cards_big")
	end)

	-- (fix round 1) the obby card's looks at the PC sizes, out of hc_i2_cards (the scenario deadline)
	S.hc_i2_cards_obby = guarded("hc_i2_cards_obby", function()
		local sizes = C3.PC
		C3.FULLSIZE = {}
		local cases = looks("hc_i2_cards_obby", sizes, false, "obby")
		for state, seen in pairs(C3.FULLSIZE) do
			local got, n = {}, 0
			for size, where in pairs(seen) do
				n = n + 1
				got[#got + 1] = size .. ": " .. where
			end
			T.check(n == 1, "hc_i2_cards_obby: " .. state .. ": the Full tier's row picks one text size at every size (fix round 2)", table.concat(got, " / "))
		end
		T.check(cases == #sizes * #OSTATES, "hc_i2_cards_obby: every obby state shows its row at every PC size", fmt("%d of %d", cases, #sizes * #OSTATES))
		KC.flushErrors("hc_i2_cards_obby")
		KC.flushWarnings("hc_i2_cards_obby")
	end)

	-- (fix round 1) the obby card's looks at the touch sizes, out of hc_i2_cards_phone (the scenario deadline)
	S.hc_i2_cards_phone_obby = guarded("hc_i2_cards_phone_obby", function()
		local sizes = C3.TOUCH
		C3.FULLSIZE = {}
		local cases = looks("hc_i2_cards_phone_obby", sizes, true, "obby")
		for state, seen in pairs(C3.FULLSIZE) do
			local got, n = {}, 0
			for size, where in pairs(seen) do
				n = n + 1
				got[#got + 1] = size .. ": " .. where
			end
			T.check(n == 1, "hc_i2_cards_phone_obby: " .. state .. ": the Full tier's row picks one text size at every size (fix round 2)", table.concat(got, " / "))
		end
		T.check(cases == #sizes * #OSTATES, "hc_i2_cards_phone_obby: every obby state shows its row at every phone and touch tablet size", fmt("%d of %d", cases, #sizes * #OSTATES))
		KC.flushErrors("hc_i2_cards_phone_obby")
		KC.flushWarnings("hc_i2_cards_phone_obby")
	end)

	-- (fix round 2, the gate's run-time point: 203-249 s alone against the 600 s scenario deadline) the dungeon card's
	-- touch looks split in two: the 15 phones here (with the controls cases), the 6 touch tablets in hc_i2_cards_tablet.
	-- Every assertion kept; the two count checks counted per scenario over its own sizes
	C3.PHONES, C3.TABLETS = {}, {}
	for _, sz in ipairs(C3.TOUCH) do
		local list = (math.min(sz[1], sz[2]) >= 600) and C3.TABLETS or C3.PHONES
		list[#list + 1] = sz
	end
	S.hc_i2_cards_tablet = guarded("hc_i2_cards_tablet", function()
		local sizes = C3.TABLETS
		C3.UPS = 0
		local cases = looks("hc_i2_cards_tablet", sizes, true, "dungeon")
		T.check(#sizes == 6, "hc_i2_cards_tablet: the six touch tablets of C3.TOUCH", fmt("%d", #sizes))
		T.check(C3.UPS == #sizes * 3, "hc_i2_cards_tablet: the level-ups End shows its row for solo / leader / nonext at every touch tablet size", fmt("%d of %d", C3.UPS, #sizes * 3))
		T.check(cases == #sizes * #DSTATES, "hc_i2_cards_tablet: every dungeon state shows its row at every touch tablet size", fmt("%d of %d", cases, #sizes * #DSTATES))
		KC.flushErrors("hc_i2_cards_tablet")
		KC.flushWarnings("hc_i2_cards_tablet")
	end)

	S.hc_i2_cards_phone = guarded("hc_i2_cards_phone", function()
		local sizes = C3.PHONES
		C3.UPS = 0
		local cases = looks("hc_i2_cards_phone", sizes, true, "dungeon")
		T.check(#sizes == 15, "hc_i2_cards_phone: the fifteen phones of C3.TOUCH (the tablets in hc_i2_cards_tablet)", fmt("%d", #sizes))
		T.check(C3.UPS == #sizes * 3, "hc_i2_cards_phone: the level-ups End shows its row for solo / leader / nonext at every touch size", fmt("%d of %d", C3.UPS, #sizes * 3))
		-- (fix round 1) a short landscape phone's End card takes Roblox's stick and jump, RUN / DASH and the vitals card (the
		-- tight corner); a play-on card gives them back at today's 14 s while its record still waits: the member's note comes
		-- back at the Go (and acks), the leader's planks at the For. 844x390 with the level-ups End (its taller card)
		local GS = game:GetService("GuiService")
		local took = 0
		for _, sz in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390, true } }) do
			E.at(sz[1], sz[2], true, "hc_i2_cards_phone controls", function(tag)
				local MC = E.client("Controllers/MovementController")
				if MC and type(MC._TouchButtons) == "function" then
					MC._TouchButtons(true)
				end
				KC.advance(0.4)
				local ups = sz[3] == true
				local id = C3.dungeon({ role = "Member", For = false, ups = ups })
				local tookNow = GS.TouchControlsEnabled == false
				took = took + (tookNow and 1 or 0)
				T.check(tookNow, tag .. ": (the case) the member's End card takes Roblox's stick and jump here", tostring(GS.TouchControlsEnabled))
				C3.step(14)
				T.check(GS.TouchControlsEnabled == true and C3.dCard() == nil, tag .. ": member, the record still waiting: the controls are back at 14 s (the card gone)", tostring(GS.TouchControlsEnabled) .. (C3.dCard() and " card up" or ""))
				C3.restart({ Id = id, Open = true, Role = "Member", Floor = 3, Next = 4, For = 30 })
				KC.advance(0.3)
				-- (the owner's answer: the End card stays up the 30 s window) the For brings the card back, the member's line on it
				local cf = C3.dCard()
				T.check(cf ~= nil and cf.EndLine ~= nil and C3.textOf(cf.EndLine):find("leader picks") ~= nil, tag .. ": member: the For brings the card back for the window (the member's line)", cf and tostring(cf.Row) or "no card")
				local from = C3.mark()
				C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
				KC.advance(0.5)
				local c = C3.dCard()
				T.check(c and c.EndLine and C3.textOf(c.EndLine):find("starts in") ~= nil and C3.count(C3.sent(from), "DungeonRequest", "Stay", true, id) == 1,
					tag .. ": member: the Go raises the note and acks once", (c and tostring(c.Row) or "no card") .. "; " .. C3.says(C3.sent(from)))
				C3.dClean(id)
				id = C3.dungeon({ role = "Leader", For = false, ups = ups })
				C3.step(14)
				T.check(GS.TouchControlsEnabled == true and C3.dCard() == nil, tag .. ": leader in the wait: the controls are back at 14 s", tostring(GS.TouchControlsEnabled) .. (C3.dCard() and " card up" or ""))
				C3.restart({ Id = id, Open = true, Role = "Leader", Floor = 3, Next = 4, For = 30 })
				KC.advance(0.3)
				c = C3.dCard()
				T.check(c and c.EndNextButton ~= nil and C3.kind(c.EndNextButton) == "green", tag .. ": leader: the For brings the planks back", c and tostring(c.Row) or "no card")
				C3.dClean(id)
			end)
		end
		T.check(took == 4, "hc_i2_cards_phone: the controls cases ran where the card takes the controls (never passes empty)", fmt("%d of 4", took))
		T.check(cases == #sizes * #DSTATES, "hc_i2_cards_phone: every dungeon state shows its row at every phone and touch tablet size", fmt("%d of %d", cases, #sizes * #DSTATES))
		KC.flushErrors("hc_i2_cards_phone")
		KC.flushWarnings("hc_i2_cards_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the ack (CL4): once per record, with the right id, only with the note on screen within 0.7 s
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_ack = guarded("hc_i2_cards_ack", function()
		E.at(1280, 720, false, "hc_i2_cards_ack", function(tag)
			local id = C3.dungeon({ role = "Member" })
			local from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.7)
			local s = C3.sent(from)
			T.check(C3.count(s, "DungeonRequest", "Stay", true, id) == 1, tag .. ": a member's note on screen: one ack (\"Stay\", true, id) within 0.7 s", C3.says(s))
			C3.restart({ Id = "D999", Go = true, Floor = 4, In = 3 })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(2)
			s = C3.sent(from)
			T.check(C3.count(s, "DungeonRequest", "Stay", true) == 1 and C3.count(s, "DungeonRequest", "Stay", false) == 0, tag .. ": a second Go and a Go for another id send nothing more", C3.says(s))
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader" })
			from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(1)
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay") == 0, tag .. ": the leader's Go: no ack", C3.says(C3.sent(from)))
			C3.dClean(id)
			id = C3.dungeon({ role = "Member" })
			local open = C3.openWindow()
			from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(1.0)
			s = C3.sent(from)
			T.check(open and C3.count(s, "DungeonRequest", "Stay", true) == 0, tag .. ": the Index window over the card: no ack", (open and "" or "the window did not open; ") .. C3.says(s))
			E.closeAll()
			C3.dClean(id)
			-- the window closed 1.0 s after the Go: too late (0.7 s), no ack, the note dropped
			id = C3.dungeon({ role = "Member" })
			open = C3.openWindow()
			from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(1.0)
			E.closeAll()
			KC.advance(0.6)
			s = C3.sent(from)
			local c = C3.dCard()
			T.check(open and C3.count(s, "DungeonRequest", "Stay", true) == 0 and (c == nil or c.EndLine == nil), tag .. ": on screen only 1.0 s after the Go: no ack, no note (the 0.7 s window)", (open and "" or "the window did not open; ") .. C3.says(s) .. (c and (" row " .. tostring(c.Row)) or ""))
			C3.dClean(id)
			id = C3.dungeon({ role = "Member" })
			lp:SetAttribute("InMatch", true)
			KC.advance(0.2)
			from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(1.0)
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", true) == 0, tag .. ": in an obby match: no ack", C3.says(C3.sent(from)))
			lp:SetAttribute("InMatch", false)
			C3.dClean(id)
			C3.obby({ lead = 77 })
			from = C3.mark()
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
			KC.advance(0.5)
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 }, stay = true })
			KC.advance(1.5)
			s = C3.sent(from)
			T.check(C3.count(s, "ObbyPick", "Easy", "Stay") == 1, tag .. ": obby: a member's note on screen: one ObbyPick(\"Easy\", \"Stay\")", C3.says(s))
			local c = C3.oCard()
			T.check(c ~= nil and c.Row == "note", tag .. ": obby: the note stays with the server's Stay", c and tostring(c.Row) or "no card")
			C3.oClean()
			-- (c4: the obby half had no negative case; mutants M-A1o / M-A2o went green) a window over the obby note blocks the
			-- ack (CL3), and a note on screen only 1.0 s after the Restart is too late (the 0.7 s window): no ack either way
			C3.obby({ lead = 77 })
			local openO = C3.openWindow()
			from = C3.mark()
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
			KC.advance(1.0)
			s = C3.sent(from)
			T.check(openO and C3.count(s, "ObbyPick", "Easy", "Stay") == 0, tag .. ": obby: the Index window over the note: no ack", (openO and "" or "the window did not open; ") .. C3.says(s))
			E.closeAll()
			KC.advance(0.6)
			s = C3.sent(from)
			T.check(openO and C3.count(s, "ObbyPick", "Easy", "Stay") == 0, tag .. ": obby: on screen only 1.0 s after the Restart: no ack (the 0.7 s window)", (openO and "" or "the window did not open; ") .. C3.says(s))
			C3.oClean()
			-- (fix round 1, plan 3.4 / 5.1: the Index alone pinned the set; mutants G-W1d, G-W1o, G-W2d went green) every CL3
			-- window blocks the ack, on both cards: the menu's windows (MenuController: Pets, Shop, the egg stage), the Index,
			-- Fusion, Care, Arena, the obby picker and the Dungeon window (the dungeon card: its own window, S.Open)
			local blocked = 0
			for _, name in ipairs(C3.CL3_DUNGEON) do
				id = C3.dungeon({ role = "Member" })
				from = C3.mark()
				local _, why = C3.withOpen(name, function()
					C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
					KC.advance(1.0)
				end)
				s = C3.sent(from)
				blocked = blocked + ((why == nil and C3.count(s, "DungeonRequest", "Stay", true) == 0) and 1 or 0)
				T.check(why == nil and C3.count(s, "DungeonRequest", "Stay", true) == 0, tag .. ": dungeon: " .. name .. " open (IsOpen) over the note: no ack", (why or "") .. C3.says(s))
				C3.dClean(id)
			end
			id = C3.dungeon({ role = "Member" })
			local DC = E.client("Controllers/DungeonController")
			if DC then
				pcall(DC.Open, 3)
				KC.advance(0.3)
				if not DC.IsOpen() then
					KC.toClient("OpenPanel", "Dungeon", { Floor = 3 })
					KC.advance(1.0)
				end
			end
			local dgnOpen = DC ~= nil and DC.IsOpen() == true
			from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(1.0)
			s = C3.sent(from)
			T.check(dgnOpen and C3.count(s, "DungeonRequest", "Stay", true) == 0, tag .. ": dungeon: the Dungeon window open over the note: no ack", (dgnOpen and "" or "the Dungeon window did not open; ") .. C3.says(s))
			E.closeAll()
			C3.dClean(id)
			for _, name in ipairs(C3.CL3_OBBY) do
				C3.obby({ lead = 77 })
				from = C3.mark()
				local _, why = C3.withOpen(name, function()
					C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
					KC.advance(1.0)
				end)
				s = C3.sent(from)
				blocked = blocked + ((why == nil and C3.count(s, "ObbyPick", "Easy", "Stay") == 0) and 1 or 0)
				T.check(why == nil and C3.count(s, "ObbyPick", "Easy", "Stay") == 0, tag .. ": obby: " .. name .. " open (IsOpen) over the note: no ack", (why or "") .. C3.says(s))
				C3.oClean()
			end
			T.check(blocked == #C3.CL3_DUNGEON + #C3.CL3_OBBY, tag .. ": every CL3 window ran its case (never passes empty)", fmt("%d of %d", blocked, #C3.CL3_DUNGEON + #C3.CL3_OBBY))
			-- the contrast: the same steps with no window open ack (so the cases above are blocked by the window, not the steps)
			id = C3.dungeon({ role = "Member" })
			from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(1.0)
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", true) == 1, tag .. ": dungeon: the contrast, no window: one ack", C3.says(C3.sent(from)))
			C3.dClean(id)
		end)
		KC.flushErrors("hc_i2_cards_ack")
		KC.flushWarnings("hc_i2_cards_ack")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the decline (CL6, D-C5): Leave, the obby X, a window over the note
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_decline = guarded("hc_i2_cards_decline", function()
		E.at(1280, 720, false, "hc_i2_cards_decline", function(tag)
			local id = C3.dungeon({ role = "Member" })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.3)
			local c = C3.dCard()
			local from = C3.mark()
			if T.check(c and c.EndLeaveButton, tag .. ": the member's note has Leave", c and tostring(c.Row) or "no card") then
				Mock.Click(c.EndLeaveButton)
				KC.advance(0.05)
				T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id) == 1, tag .. ": Leave sends the decline at once", C3.says(C3.sent(from)))
				T.check(C3.dCard() == nil, tag .. ": Leave closes the card (D-C5)", "")
				C3.step(1.2)
				local n = C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id)
				T.check(n == 3, tag .. ": repeated every 0.5 s until the Off", tostring(n))
				C3.restart({ Id = id, Off = true })
				C3.step(2)
				n = C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id)
				T.check(n == 3, tag .. ": the Off stops the repeats", tostring(n))
				T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", true) == 0, tag .. ": no ack after a decline", C3.says(C3.sent(from)))
			end
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader" })
			c = C3.dCard()
			from = C3.mark()
			if c and c.EndLeaveButton then
				Mock.Click(c.EndLeaveButton)
			end
			C3.step(5)
			local n = C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id)
			T.check(n == 4, tag .. ": the leader's Leave (the cancel): 4 declines at most without an Off", tostring(n))
			C3.dClean(id)
			id = C3.dungeon({ role = "Member" })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.3)
			from = C3.mark()
			local open = C3.openWindow()
			KC.advance(0.4)
			T.check(open and C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id) >= 1, tag .. ": a window over the note declines", (open and "" or "the window did not open; ") .. C3.says(C3.sent(from)))
			E.closeAll()
			C3.dClean(id)
			C3.obby({ lead = 77 })
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 }, stay = true })
			KC.advance(0.4)
			c = C3.oCard()
			from = C3.mark()
			if T.check(c and c.ResultLeaveButton, tag .. ": obby: the note has Leave", c and tostring(c.Row) or "no card") then
				Mock.Click(c.ResultLeaveButton)
				KC.advance(1.0)
				T.check(C3.count(C3.sent(from), "LeaveMatch") == 1, tag .. ": obby Leave: LeaveMatch once", C3.says(C3.sent(from)))
				T.check(C3.oCard() == nil, tag .. ": obby Leave closes the card", "")
			end
			C3.oClean()
			C3.obby({ lead = 77 })
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 }, stay = true })
			KC.advance(0.4)
			c = C3.oCard()
			from = C3.mark()
			local x = C3.oX(c)
			if T.check(x ~= nil, tag .. ": obby: the card has its X", "") then
				Mock.Click(x)
				KC.advance(1.0)
				T.check(C3.count(C3.sent(from), "LeaveMatch") == 1, tag .. ": obby X on the note: LeaveMatch once", C3.says(C3.sent(from)))
			end
			C3.oClean()
			-- (fix round 1, plan 5.1; mutant G-D3o went green) obby: a window over an acked note sends LeaveMatch exactly once,
			-- and not again on the steps after it
			C3.obby({ lead = 77 })
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
			KC.advance(0.3)
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 }, stay = true })
			KC.advance(0.3)
			from = C3.mark()
			local openO = C3.openWindow()
			KC.advance(0.4)
			T.check(openO and C3.count(C3.sent(from), "LeaveMatch") == 1, tag .. ": obby: a window over the acked note: LeaveMatch at once", (openO and "" or "the window did not open; ") .. C3.says(C3.sent(from)))
			C3.step(2)
			T.check(openO and C3.count(C3.sent(from), "LeaveMatch") == 1, tag .. ": obby: and not again on the steps after it (exactly once)", C3.says(C3.sent(from)))
			E.closeAll()
			C3.oClean()
			-- (mutant G-M1d went green) dungeon: entering an obby match (InMatch) with an acked note up declines
			id = C3.dungeon({ role = "Member" })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.3)
			from = C3.mark()
			lp:SetAttribute("InMatch", true)
			KC.advance(0.6)
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id) >= 1, tag .. ": dungeon: InMatch with the acked note up: the decline", C3.says(C3.sent(from)))
			lp:SetAttribute("InMatch", false)
			C3.dClean(id)
		end)
		KC.flushErrors("hc_i2_cards_decline")
		KC.flushWarnings("hc_i2_cards_decline")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the hold (CL5): the card stays through the wait and the window; the planks lock at For - 0.5
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_hold = guarded("hc_i2_cards_hold", function()
		E.at(1280, 720, false, "hc_i2_cards_hold", function(tag)
			local id = C3.dungeon({ role = "Leader" })
			C3.step(20)
			local c = C3.dCard()
			T.check(c ~= nil and c.EndNextButton ~= nil, tag .. ": 20 s after the End the leader's card is up (the window from the For)", c and tostring(c.Row) or "gone")
			C3.step(9.1) -- (For - 0.6 s)
			c = C3.dCard()
			local from = C3.mark()
			if c and c.EndNextButton then
				Mock.Click(c.EndNextButton)
			end
			KC.advance(0.05)
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Next", id) == 1, tag .. ": a tap at For - 0.6 s is sent", C3.says(C3.sent(from)))
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader" })
			C3.step(29.3) -- (For - 0.4 s)
			c = C3.dCard()
			from = C3.mark()
			if c and c.EndNextButton then
				Mock.Click(c.EndNextButton)
			end
			KC.advance(0.05)
			T.check(c ~= nil and C3.count(C3.sent(from), "DungeonRequest") == 0, tag .. ": a tap at For - 0.4 s sends nothing (locked)", (c and "" or "no card; ") .. C3.says(C3.sent(from)))
			C3.step(1.5)
			T.check(C3.dCard() == nil, tag .. ": the card goes after the window", "")
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader", For = false })
			C3.step(40)
			T.check(C3.dCard() ~= nil, tag .. ": the wait holds the card past 14 s (40 s)", "")
			C3.step(11)
			T.check(C3.dCard() == nil, tag .. ": the wait cap is 50 s", "")
			C3.dClean(id)
			id = C3.dungeon({ role = "Member", For = 2 })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			C3.step(5.5)
			T.check(C3.dCard() ~= nil, tag .. ": after a Go the card holds to its start + 3 s", "")
			C3.step(1.0)
			T.check(C3.dCard() == nil, tag .. ": then goes", "")
			C3.dClean(id)
			C3.dungeon({ open = false })
			C3.step(14.5)
			T.check(C3.dCard() == nil, tag .. ": without a record the card hides at 14 s (today)", "")
			C3.dClean(nil)
			id = C3.dungeon({ role = "Leader" })
			C3.step(16)
			C3.restart({ Id = id, Off = true })
			KC.advance(0.3)
			T.check(C3.dCard() == nil, tag .. ": an Off past 14 s hides the card at once", "")
			C3.dClean(id)
			C3.obby({ lead = 77 })
			C3.step(9)
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 6 }, stay = true })
			C3.step(8)
			T.check(C3.oCard() ~= nil, tag .. ": obby: the pending card stays past the footer's end and the safety net", "")
			C3.oClean()
			C3.obby({ lead = true, after = 0.5 })
			C3.step(8.6) -- (1.0 s left at most)
			local oc = C3.oCard()
			from = C3.mark()
			if oc and oc.ResultAgainButton then
				Mock.Click(oc.ResultAgainButton)
			end
			KC.advance(0.05)
			T.check(oc ~= nil and oc.ResultAgainButton ~= nil and C3.count(C3.sent(from), "ObbyPick") == 0, tag .. ": obby: a tap at 1.0 s left sends nothing", (oc and tostring(oc.Row) or "no card") .. "; " .. C3.says(C3.sent(from)))
			C3.oClean()
			-- (fix round 1, two lag cases) a member's Stay that comes later than 1.5 s after the ack, while the Restart is still
			-- pending, brings the note back (the server carries them); and a Restart that comes after the footer's count ended
			-- still counts down (the row keeps its 0.2 s steps while the card is held)
			C3.obby({ lead = 77 })
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 6 } })
			C3.step(1.8)
			oc = C3.oCard()
			local dropped = oc ~= nil and oc.Row ~= "note"
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 6 }, stay = true })
			KC.advance(0.4)
			oc = C3.oCard()
			T.check(dropped and oc ~= nil and oc.Row == "note", tag .. ": obby: a Stay later than 1.5 s, the Restart still pending: the note comes back", (dropped and "" or "not dropped first; ") .. (oc and tostring(oc.Row) or "no card"))
			C3.oClean()
			C3.obby({ lead = 77 })
			C3.step(11)
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 6 }, stay = true })
			KC.advance(0.3)
			oc = C3.oCard()
			local t1 = oc and oc.ResultLine and C3.textOf(oc.ResultLine) or "none"
			C3.step(1.4)
			oc = C3.oCard()
			local t2 = oc and oc.ResultLine and C3.textOf(oc.ResultLine) or "none"
			T.check(t1 ~= "none" and t2 ~= "none" and t1 ~= t2, tag .. ": obby: a Restart after the footer's end still counts down", t1 .. " -> " .. t2)
			C3.oClean()
			-- (I6 follow-up, gate 3) a cancelled (or failed) restart drops its hold: the footer counts on to today's deadline, it
			-- does not read "Going back to the lobby..." at the dead restart's start + 3 s
			C3.obby({ lead = 77 })
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
			KC.advance(0.3)
			C3.ended({ lead = 77 })
			KC.advance(0.3)
			oc = C3.oCard()
			local f0 = (oc and oc.Footer) and tostring(oc.Footer.Text) or "hidden"
			C3.step(5.8) -- (7.6 s after the result: past the dead restart's start + 3 s, 1.2 + 3 + 3 = 7.2; today's deadline about 10 s)
			oc = C3.oCard()
			local f1 = (oc and oc.Footer) and tostring(oc.Footer.Text) or (oc and "hidden" or "no card")
			T.check(f0:find("^Back to lobby in") ~= nil and f1:find("^Back to lobby in %d+s$") ~= nil,
				tag .. ": obby: a cancelled restart: the footer counts on to today's deadline (not \"Going back to the lobby...\" at the dead restart's start + 3 s)",
				f0 .. " -> " .. f1)
			C3.oClean()
		end)
		KC.flushErrors("hc_i2_cards_hold")
		KC.flushWarnings("hc_i2_cards_hold")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the first frame (CL2)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_early = guarded("hc_i2_cards_early", function()
		E.at(1280, 720, false, "hc_i2_cards_early", function(tag)
			-- (the leader's first frame is the wait, CL12 and the owner's Q-I2-1 (b): the plan's "the leader's locked planks"
			-- is read as the locked wait block; solo has no wait, its planks are locked until its For)
			local id = C3.dungeon({ role = "Leader", hold = true })
			local c = C3.dCard()
			T.check(c ~= nil and c.EndLeaveButton ~= nil and C3.kind(c.EndWaitBlock) == "locked" and c.EndNextButton == nil and c.OkButton == nil,
				tag .. ": the End's first frame: the leader's row (Leave and the locked wait block), no OK", c and tostring(c.Row) or "no card")
			local first = c and E.rect(c.Root)
			KC.advance(0.3)
			C3.restart({ Id = id, Open = true, Role = "Leader", Floor = 3, Next = 4, For = 30 })
			KC.advance(0.3)
			c = C3.dCard()
			T.check(c ~= nil and C3.kind(c.EndNextButton) == "green", tag .. ": the For unlocks the planks", c and C3.kind(c.EndNextButton) or "")
			local now = c and E.rect(c.Root)
			T.check(first ~= nil and now ~= nil and math.abs(now.B - first.B) < 0.6 and math.abs(now.X - first.X) < 0.6 and math.abs(now.Y - first.Y) < 0.6,
				tag .. ": the card does not move when the For comes", (first and now) and (E.show(first) .. " / " .. E.show(now)) or "")
			C3.dClean(id)
			id = C3.dungeon({ role = "Solo", hold = true })
			c = C3.dCard()
			T.check(c ~= nil and c.EndAgainButton ~= nil and C3.kind(c.EndAgainButton) == "locked" and c.OkButton == nil, tag .. ": solo: locked until its For", c and tostring(c.Row) or "no card")
			C3.dClean(id)
			C3.dungeon({ open = false, hold = true })
			c = C3.dCard()
			T.check(c ~= nil and c.OkButton ~= nil and c.EndLeaveButton == nil, tag .. ": no Open: today's card", c and tostring(c.Row) or "no card")
			C3.dClean(nil)
			id = C3.dungeon({ role = "Leader", offBefore = true })
			c = C3.dCard()
			T.check(c ~= nil and c.OkButton ~= nil and c.EndLeaveButton == nil, tag .. ": an Off between the birth Open and the End: today's card", c and tostring(c.Row) or "no card")
			C3.dClean(id)
			-- the contrast that makes the base red: a row on the first frame
			id = C3.dungeon({ role = "Member", hold = true })
			c = C3.dCard()
			T.check(c ~= nil and c.EndLine ~= nil, tag .. ": a member's first frame: the member line", c and tostring(c.Row) or "no card")
			C3.dClean(id)
			-- an id seen again (a server's run count starts again): the earlier run's record never takes the new run's End.
			-- A new birth Open after an Off is a new record; an End with no birth Open after a record that had its End is today's
			id = C3.dungeon({ role = "Member", id = "D790" })
			C3.dClean(id)
			C3.dungeon({ role = "Leader", id = "D790", hold = true })
			c = C3.dCard()
			T.check(c ~= nil and c.EndLeaveButton ~= nil and c.OkButton == nil, tag .. ": the same id after an Off, with its birth Open: the new run's row", c and tostring(c.Row) or "no card")
			KC.advance(0.3)
			lp:SetAttribute("InBattle", nil)
			KC.advance(1)
			C3.dungeon({ id = "D790", open = false })
			c = C3.dCard()
			T.check(c ~= nil and c.OkButton ~= nil and c.EndLeaveButton == nil, tag .. ": the same id again with no birth Open: today's card, not the earlier run's row", c and tostring(c.Row) or "no card")
			C3.dClean("D790")
		end)
		KC.flushErrors("hc_i2_cards_early")
		KC.flushWarnings("hc_i2_cards_early")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the tap (CL7, CL8)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_tap = guarded("hc_i2_cards_tap", function()
		E.at(1280, 720, false, "hc_i2_cards_tap", function(tag)
			local id = C3.dungeon({ role = "Leader" })
			local c = C3.dCard()
			local from = C3.mark()
			if T.check(c and c.EndNextButton, tag .. ": the leader's planks", c and tostring(c.Row) or "no card") then
				Mock.Click(c.EndNextButton)
				KC.advance(0.3)
				c = C3.dCard()
				T.check(C3.count(C3.sent(from), "DungeonRequest", "Next", id) == 1, tag .. ": the tap sends \"Next\", id", C3.says(C3.sent(from)))
				T.check(c and C3.kind(c.EndNextButton) == "locked" and C3.kind(c.EndAgainButton) == "locked", tag .. ": the tap locks the planks", c and C3.kind(c.EndNextButton) or "")
				if c and c.EndAgainButton then
					Mock.Click(c.EndAgainButton)
				end
				KC.advance(0.3)
				T.check(C3.count(C3.sent(from), "DungeonRequest") == 1, tag .. ": a second tap inside the lock sends nothing", C3.says(C3.sent(from)))
				C3.step(1.2)
				c = C3.dCard()
				T.check(c and C3.kind(c.EndNextButton) == "green", tag .. ": no answer in 1.5 s: unlocked", c and C3.kind(c.EndNextButton) or "")
				if c and c.EndNextButton then
					Mock.Click(c.EndNextButton)
				end
				KC.advance(0.2)
				C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
				KC.advance(0.3)
				c = C3.dCard()
				T.check(c and c.EndLine and C3.textOf(c.EndLine):find("starts in") ~= nil and c.EndNextButton == nil, tag .. ": the Go shows the note", c and C3.textOf(c.EndLine) or "")
				T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay") == 0, tag .. ": the leader's taps: no ack, no decline", C3.says(C3.sent(from)))
			end
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader" })
			from = C3.mark()
			C3.openWindow()
			KC.advance(1)
			E.closeAll()
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", false) == 0, tag .. ": a window over the leader's card is not a cancel", C3.says(C3.sent(from)))
			C3.dClean(id)
			C3.obby({ lead = true, next = "Medium" })
			local oc = C3.oCard()
			from = C3.mark()
			if T.check(oc and oc.ResultNextButton, tag .. ": obby: the leader's planks", oc and tostring(oc.Row) or "no card") then
				Mock.Click(oc.ResultNextButton)
				KC.advance(0.3)
				oc = C3.oCard()
				if oc and oc.ResultNextButton then
					Mock.Click(oc.ResultNextButton)
				end
				KC.advance(0.3)
				T.check(C3.count(C3.sent(from), "ObbyPick", "Medium", "Restart") == 1 and C3.count(C3.sent(from), "ObbyPick") == 1, tag .. ": obby: the tap sends ObbyPick(\"Medium\", \"Restart\") once", C3.says(C3.sent(from)))
				C3.ended({ lead = me, restart = { Level = "Medium", In = 3 } })
				KC.advance(0.4)
				oc = C3.oCard()
				T.check(oc and oc.ResultLine and oneOf(C3.textOf(oc.ResultLine), "Medium starts in 3|Medium starts in 2|Medium\nstarts in 3|Medium\nstarts in 2"), tag .. ": obby: the Restart shows the note, the level's name kept (fix round 1; fix round 2: or broken before \"starts\")", oc and (C3.textOf(oc.ResultLine):gsub("\n", "\\n")) or "")
				local x = C3.oX(oc)
				from = C3.mark()
				if x then
					Mock.Click(x)
				end
				KC.advance(0.5)
				T.check(C3.count(C3.sent(from), "LeaveMatch") == 0, tag .. ": obby: the leader's X is not a cancel", C3.says(C3.sent(from)))
			end
			C3.oClean()
			-- (c4: the obby half had no unlock case; mutant M-T1o went green) no Restart in 1.5 s after the tap: the planks unlock
			-- and a tap sends again (CL7)
			C3.obby({ lead = true, next = "Medium" })
			oc = C3.oCard()
			from = C3.mark()
			if T.check(oc and oc.ResultNextButton, tag .. ": obby: the leader's planks (unlock case)", oc and tostring(oc.Row) or "no card") then
				Mock.Click(oc.ResultNextButton)
				KC.advance(0.3)
				oc = C3.oCard()
				T.check(oc and C3.kind(oc.ResultNextButton) == "locked", tag .. ": obby: the tap locks the planks", oc and C3.kind(oc.ResultNextButton) or "no card")
				C3.step(1.4)
				oc = C3.oCard()
				T.check(oc and C3.kind(oc.ResultNextButton) == "green", tag .. ": obby: no Restart in 1.5 s: unlocked", oc and C3.kind(oc.ResultNextButton) or "no card")
				if oc and oc.ResultNextButton then
					Mock.Click(oc.ResultNextButton)
				end
				KC.advance(0.3)
				T.check(C3.count(C3.sent(from), "ObbyPick", "Medium", "Restart") == 2, tag .. ": obby: a tap after the unlock sends again", C3.says(C3.sent(from)))
			end
			C3.oClean()
		end)
		KC.flushErrors("hc_i2_cards_tap")
		KC.flushWarnings("hc_i2_cards_tap")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the wait (CL12)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_wait = guarded("hc_i2_cards_wait", function()
		E.at(1280, 720, false, "hc_i2_cards_wait", function(tag)
			local id = C3.dungeon({ role = "Leader", For = false })
			local c = C3.dCard()
			local from = C3.mark()
			if T.check(c and c.EndWaitBlock, tag .. ": the leader before the For: the wait block", c and tostring(c.Row) or "no card") then
				T.check(oneOf(C3.textOf(c.EndWaitBlock), "Waiting for your party|Waiting for party") and C3.kind(c.EndWaitBlock) == "locked", tag .. ": \"Waiting for your party\", locked", C3.textOf(c.EndWaitBlock))
				Mock.Click(c.EndWaitBlock)
				KC.advance(0.3)
				T.check(C3.count(C3.sent(from), "DungeonRequest") == 0, tag .. ": a tap on the wait block sends nothing", C3.says(C3.sent(from)))
				C3.restart({ Id = id, Open = true, Role = "Leader", Floor = 3, Next = 4, For = 30 })
				KC.advance(0.05)
				c = C3.dCard()
				T.check(c and C3.kind(c.EndNextButton) == "green", tag .. ": the For unlocks in its frame", c and tostring(c.Row) or "")
			end
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader", For = false })
			C3.restart({ Id = id, Off = true })
			KC.advance(0.3)
			c = C3.dCard()
			T.check(c and c.OkButton and c.EndLeaveButton == nil, tag .. ": an Off in the wait: today's card", c and tostring(c.Row) or "no card")
			C3.dClean(id)
			for _, role in ipairs({ "Leader", "Member" }) do
				id = C3.dungeon({ role = role, For = false })
				c = C3.dCard()
				from = C3.mark()
				if c and c.EndLeaveButton then
					Mock.Click(c.EndLeaveButton)
				end
				KC.advance(0.1)
				T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id) == 1, tag .. ": " .. role .. ": Leave is live in the wait (one decline)", C3.says(C3.sent(from)))
				C3.dClean(id)
			end
		end)
		KC.flushErrors("hc_i2_cards_wait")
		KC.flushWarnings("hc_i2_cards_wait")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the note comes back (CL4, owner Q2)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_note_back = guarded("hc_i2_cards_note_back", function()
		E.at(1280, 720, false, "hc_i2_cards_note_back", function(tag)
			local id = C3.dungeon({ role = "Member", For = 2 })
			C3.step(2.5)
			T.check(C3.dCard() == nil, tag .. ": the member's card goes with the window", "")
			local from = C3.mark()
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.3)
			local c = C3.dCard()
			T.check(c and c.EndLine and c.EndLeaveButton and C3.textOf(c.EndLine):find("starts in") ~= nil, tag .. ": a Go for the stored record raises the note with Leave", c and tostring(c.Row) or "no card")
			T.check(C3.count(C3.sent(from), "DungeonRequest", "Stay", true, id) == 1, tag .. ": and acks it (on screen within 0.7 s)", C3.says(C3.sent(from)))
			local open = C3.openWindow()
			KC.advance(0.4)
			T.check(open and C3.count(C3.sent(from), "DungeonRequest", "Stay", false, id) >= 1, tag .. ": taken away: the decline", C3.says(C3.sent(from)))
			E.closeAll()
			C3.dClean(id)
			for _, guard in ipairs({ "InBattle", "InMatch" }) do
				id = C3.dungeon({ role = "Member", For = 2 })
				C3.step(2.5)
				lp:SetAttribute(guard, (guard == "InBattle") and "D999" or true)
				KC.advance(0.2)
				from = C3.mark()
				C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
				KC.advance(0.8)
				c = C3.dCard()
				T.check(c == nil and C3.count(C3.sent(from), "DungeonRequest", "Stay") == 0, tag .. ": " .. guard .. ": no note, nothing sent", c and tostring(c.Row) or C3.says(C3.sent(from)))
				if guard == "InBattle" then
					lp:SetAttribute(guard, nil)
				else
					lp:SetAttribute(guard, false)
				end
				C3.dClean(id)
			end
		end)
		KC.flushErrors("hc_i2_cards_note_back")
		KC.flushWarnings("hc_i2_cards_note_back")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the solo count (CL10, D-C7)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_solo_count = guarded("hc_i2_cards_solo_count", function()
		E.at(1280, 720, false, "hc_i2_cards_solo_count", function(tag)
			local id = C3.dungeon({ role = "Solo" })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.05)
			local seen, zero = {}, false
			for _ = 1, 40 do
				local c = C3.dCard()
				local t = (c and c.EndLine) and C3.textOf(c.EndLine) or nil
				if t and seen[#seen] ~= t then
					seen[#seen + 1] = t
				end
				zero = zero or (t ~= nil and t:find("in 0$") ~= nil)
				KC.advance(0.1)
			end
			T.check(table.concat(seen, "|") == "Floor 4 starts in 3|Floor 4 starts in 2|Floor 4 starts in 1" and not zero, tag .. ": solo: \"Floor 4 starts in 3\", 2, 1, never 0", table.concat(seen, "|"))
			C3.dClean(id)
			id = C3.dungeon({ role = "Solo" })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 0 })
			KC.advance(0.1)
			local c = C3.dCard()
			T.check(c and c.EndLine == nil and c.EndAgainButton ~= nil and C3.kind(c.EndNextButton) == "locked" and C3.kind(c.EndAgainButton) == "locked",
				tag .. ": In = 0: no count, the planks locked", c and (tostring(c.Row) .. " " .. C3.textOf(c.EndLine)) or "no card")
			C3.dClean(id)
			-- (lane hc-obbypay, the owner 2026-12-22) what the server sends a player alone in an obby match: the party's count,
			-- from the tap's own step (In = 3) through its 0.5 s broadcasts (hc_i2_obby_solo_note)
			C3.obby({ lead = true, alone = true })
			local solo = C3.oCard()
			if solo and solo.ResultAgainButton then
				Mock.Click(solo.ResultAgainButton)
			end
			local said, bad = {}, nil
			for i = 0, 34 do
				if i % 5 == 0 then
					C3.ended({ lead = me, stay = true, alone = true, restart = { Level = "Easy", In = math.max(0, math.ceil(3 - i / 10 - 1e-6)) } })
				end
				KC.advance(0.1)
				solo = C3.oCard()
				local t = solo and C3.textOf(solo.ResultLine):gsub("\n", " ") or "no card"
				if said[#said] ~= t then
					said[#said + 1] = t
				end
				-- (the footer goes at the countdown loop's next 0.2 s step, as in a party)
				if not (solo and solo.Row == "note" and solo.ResultLeaveButton and (solo.Footer == nil or i < 2)) then
					bad = bad or fmt("%.1f s after the tap: %s", i / 10, solo and tostring(solo.Row) or "no card")
				end
			end
			T.check(bad == nil and table.concat(said, "|") == "Easy starts in 3|Easy starts in 2|Easy starts in 1",
				tag .. ": obby: alone, after the tap: [Leave] and \"Easy starts in 3\", 2, 1, never 0, no footer, until the start", tostring(bad) .. " / " .. table.concat(said, "|"))
			C3.oClean()
			-- (lane hc-obbypay; lane hc-obbypay2, owner decision 54: a party's leader too) the note's Leave comes up where the
			-- leader's plank was (it covers "Play again" on a phone after an unlock), so a second tap there in the note's first
			-- 0.7 s is no answer, however late the note came (`after`: from the tap to the note); then Leave is Leave. `left`: the
			-- others left before the tap. A member's Leave is at once (hc_i2_cards_decline)
			for _, case in ipairs({
				{ "alone", alone = true, after = 0.1 },
				{ "alone, the note 0.5 s after the tap", alone = true, after = 0.5 },
				{ "a party's leader", after = 0.1 },
				{ "a party's leader, the note 0.5 s after the tap", after = 0.5 },
				{ "a party's leader on \"Try Medium\"", after = 0.1, try = true },
				{ "a leader whose party left during the end screen", after = 0.1, left = true },
			}) do
				local what = tag .. ": obby: " .. case[1]
				C3.obby({ lead = true, alone = case.alone, next = "Medium" })
				if case.left then
					C3.ended({ lead = me, alone = true })
					KC.advance(0.3)
				end
				solo = C3.oCard()
				local plank = solo and solo[case.try and "ResultNextButton" or "ResultAgainButton"]
				if plank then
					Mock.Click(plank)
				end
				KC.advance(case.after)
				C3.ended({ lead = me, stay = true, alone = case.alone or case.left, restart = { Level = case.try and "Medium" or "Easy", In = 3 } })
				local from, taps = C3.mark(), 0
				for _ = 1, 3 do -- 0.2, 0.4, 0.6 s after the note came up
					KC.advance(0.2)
					solo = C3.oCard()
					if solo and solo.ResultLeaveButton then
						Mock.Click(solo.ResultLeaveButton)
						taps = taps + 1
					end
				end
				solo = C3.oCard()
				T.check(taps == 3 and solo and solo.Row == "note" and C3.count(C3.sent(from), "LeaveMatch") == 0, what .. ": a second tap where the plank was, in the note's first 0.7 s: nothing is sent, the note stays",
					fmt("%d taps on Leave / %s / %s", taps, solo and tostring(solo.Row) or "no card", C3.says(C3.sent(from))))
				KC.advance(0.2)
				if solo and solo.ResultLeaveButton then
					Mock.Click(solo.ResultLeaveButton)
				end
				KC.advance(1)
				T.check(C3.count(C3.sent(from), "LeaveMatch") == 1 and C3.oCard() == nil, what .. ": 0.8 s after the note Leave leaves, once", C3.says(C3.sent(from)))
				C3.oClean()
			end
			-- (fix round 1) the leader's own FIRST Restart with In = 0 (a start with no wait: the server sent a solo player this
			-- until lane hc-obbypay; kept as a guard) keeps the planks locked, no "starts in 1" note row
			C3.obby({ lead = true })
			local oc = C3.oCard()
			if oc and oc.ResultAgainButton then
				Mock.Click(oc.ResultAgainButton)
			end
			KC.advance(0.1)
			C3.ended({ lead = me, restart = { Level = "Easy", In = 0 } })
			KC.advance(0.1)
			oc = C3.oCard()
			T.check(oc and oc.Row == "locked" and oc.ResultLine == nil and C3.kind(oc.ResultAgainButton) == "locked",
				tag .. ": obby: the leader's Restart with In = 0: the planks locked, no count", oc and (tostring(oc.Row) .. " " .. C3.textOf(oc.ResultLine)) or "no card")
			-- (fix round 2, the gate's probe B) the match starts the next frame: no "Back to lobby in 1s" under the locked planks
			T.check(oc and (oc.Footer == nil or not tostring(oc.Footer.Text):find("Back to lobby")),
				tag .. ": obby: the leader's Restart with In = 0: no \"Back to lobby\" footer while the restart is pending", oc and (oc.Footer and oc.Footer.Text or "hidden") or "no card")
			-- (I6 follow-up, gate 3 G3-M1: the Zero was not pinned across broadcasts) the server's next 0.5 s MatchState carries
			-- In = 0 again: the solo leader's planks stay locked, no count, no footer
			C3.ended({ lead = me, restart = { Level = "Easy", In = 0 } })
			KC.advance(0.1)
			oc = C3.oCard()
			T.check(oc and oc.Row == "locked" and oc.ResultLine == nil and (oc.Footer == nil or not tostring(oc.Footer.Text):find("Back to lobby")),
				tag .. ": obby: a second In = 0 broadcast: the solo leader's planks stay locked, no count, no footer (G3-M1)",
				oc and (tostring(oc.Row) .. " '" .. C3.textOf(oc.ResultLine) .. "' " .. (oc.Footer and oc.Footer.Text or "hidden")) or "no card")
			C3.oClean()
			-- (fix round 2, the gate's probe A3: the server's 0.5 s MatchState carries In = 0 in the last half second before a
			-- party restart) the party leader's note goes through In = 3, 2, 1, 0 and stays the note ("starts in 1"), the footer
			-- hidden: never the locked planks with "Back to lobby" right before the new match
			C3.obby({ lead = true, next = "Medium" })
			oc = C3.oCard()
			if oc and oc.ResultNextButton then
				Mock.Click(oc.ResultNextButton)
			end
			KC.advance(0.1)
			local rows, bad = {}, {}
			for _, n in ipairs({ 3, 2, 1, 0 }) do
				C3.ended({ lead = me, restart = { Level = "Medium", In = n } })
				for _ = 1, (n > 0) and 2 or 1 do
					KC.advance(0.1)
					oc = C3.oCard()
					local row = oc and tostring(oc.Row) or "no card"
					local foot = oc and oc.Footer and tostring(oc.Footer.Text) or "hidden"
					rows[#rows + 1] = n .. ":" .. row .. "/" .. (oc and C3.textOf(oc.ResultLine):gsub("\n", "\\n") or "") .. "/" .. foot
					if row ~= "note" or foot ~= "hidden" then
						bad[#bad + 1] = rows[#rows]
					end
					KC.advance(0.3)
				end
			end
			T.check(#bad == 0 and oc and oneOf(C3.textOf(oc.ResultLine), "Medium starts in 1|Medium\nstarts in 1"), tag .. ": obby: the party leader's note stays the note through In = 3, 2, 1, 0 (\"Medium starts in 1\"), the footer hidden",
				table.concat(rows, " | "))
			C3.oClean()
		end)
		KC.flushErrors("hc_i2_cards_solo_count")
		KC.flushWarnings("hc_i2_cards_solo_count")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- (lane hc-obbypay2, owner decisions 53 and 57) the obby card shows the win bonus that was paid: "+5" on its row (Full,
	-- Compact) or its chip (Mini, Micro); a win without one ("Play again" on Easy, a player who was down) says 0 in the same
	-- place, on the same card. A lost match keeps its "-" on Full and nothing on the smaller cards
	------------------------------------------------------------------------------------------------------------------
	function C3.bonusCards(label, sizes, touch, tiers)
		local met = {}
		for _, sz in ipairs(sizes) do
			E.at(sz[1], sz[2], touch, label, function(tag)
				for _, st in ipairs({ { "a leader of two", lead = true }, { "alone", lead = true, alone = true }, { "alone, no planks", lead = false, alone = true },
					{ "down at the finish", lead = false, down = true } }) do
					local paid = nil -- the paid win's card: { Tier, H, Row (its bonus row or chip), Color }
					for _, bonus in ipairs({ 5, 0 }) do
						C3.obby({ lead = st.lead, alone = st.alone, down = bonus == 0 and st.down, bonus = bonus, after = 2.5 }) -- (the count-up done)
						local c = C3.oCard()
						local function part(name)
							local o = c and c.Root:FindFirstChild(name, true)
							return (o and E.shown(o)) and o or nil
						end
						local tier = c and tostring(c.Tier) or "no card"
						local what = fmt("%s %s, a win bonus of %d (%s)", tag, st[1], bonus, tier)
						local row, chip, tokens = part("RowWin bonus"), part("BonusChip"), part("RowTokens")
						local text = row and row.Value or chip and chip.Bonus
						local said = text and tostring(text.Text) or "nothing"
						met[tier] = true
						-- (Micro-B: the planks stand in the Tokens row's place, no stat row at all, as before)
						if tier == "Micro-B" then
							T.check(not row and not chip and not tokens, what .. ": the planks in the stat rows' place", said)
						else
							T.check(tokens ~= nil and tostring(tokens.Value.Text) == "11", what .. ": the coins on the Tokens row", tokens and tokens.Value.Text or "no row")
							local want = bonus > 0 and "+5" or (row and "0" or "+0")
							if T.check(said == want, what .. ": the card says " .. (bonus > 0 and "+5" or "0"), said) then
								local ok, why = E.whole(text)
								T.check(ok, what .. ": the bonus reads whole", why)
								local coin = row and row.Value:FindFirstChild("TrailIcon")
								T.check(not row or (coin and E.shown(coin)), what .. ": the coin after it", "no coin")
							end
						end
						local rect = (row or chip) and E.rect(row or chip)
						local now = c and { Tier = tier, H = E.rect(c.Root).B - E.rect(c.Root).Y, Y = rect and rect.Y, Color = text and text.TextColor3 }
						if bonus > 0 then
							paid = now
						elseif T.check(paid and now, what .. ": both cards show", "a card is missing") then
							T.check(now.Tier == paid.Tier and math.abs(now.H - paid.H) <= 0.01 and now.Color == paid.Color
								and (now.Y == paid.Y or (now.Y and paid.Y and math.abs(now.Y - paid.Y) <= 0.01)),
								what .. ": the same card as a paid win's (its form, height, the bonus' place and ink)",
								fmt("%s %.1f px at %s, a paid one %s %.1f px at %s", now.Tier, now.H, tostring(now.Y), paid.Tier, paid.H, tostring(paid.Y)))
						end
						C3.oClean()
					end
				end
				C3.obby({ won = false, reason = "defeat", lead = false, bonus = 0, after = 2.5 })
				local c = C3.oCard()
				local row, chip = c and c.Root:FindFirstChild("RowWin bonus", true), c and c.Root:FindFirstChild("BonusChip", true)
				local said = row and tostring(row.Value.Text) or chip and tostring(chip.Bonus.Text) or "nothing"
				T.check(c and said == (c.Tier == "Full" and "-" or "nothing"), tag .. " a lost match (" .. tostring(c and c.Tier) .. "): its card as before (\"-\" on Full, else no bonus)", said)
				C3.oClean()
			end)
		end
		for _, tier in ipairs(tiers) do
			T.check(met[tier], label .. ": the sizes meet the " .. tier .. " card")
		end
		KC.flushErrors(label)
		KC.flushWarnings(label)
	end
	S.hc_i2_cards_bonus = guarded("hc_i2_cards_bonus", function()
		C3.bonusCards("hc_i2_cards_bonus", { { 1280, 720 }, { 1920, 1080 } }, false, { "Full" })
	end)
	S.hc_i2_cards_bonus_phone = guarded("hc_i2_cards_bonus_phone", function()
		C3.bonusCards("hc_i2_cards_bonus_phone", { { 640, 360 }, { 667, 375 }, { 844, 390 }, { 932, 430 }, { 390, 844 }, { 1024, 768 } }, true, { "Full", "Compact", "Mini", "Micro", "Micro-B" })
	end)

	-- (lane hc-obbypay2, owner decision 53) the level picker starts matches at the portal only, so its line promises the full
	-- win bonus, never a "Play again" win's; whole, and it ends before the PICK tag on the small phones too (a longer
	-- "Portal win +35 tokens" ran under the tag: evidence\obbypay2\p2_sheet_picker.png)
	S.hc_i2_pick_words_phone = guarded("hc_i2_pick_words_phone", function()
		local State, OC = E.client("State"), E.client("Controllers/ObbyController")
		local before = State and State.Get and State.Get() or nil
		local snap = {}
		for k, v in pairs(before or {}) do
			snap[k] = v
		end
		snap.Stats = { Matches = 5, Wins = 5, TokensEarned = 0, Spins = 0, BestTimes = { Easy = 599, Medium = 599, Hard = 599, Extreme = 599, Saint = 599 } }
		KC.toClient("ProfileSync", snap)
		KC.advance(0.3)
		for _, sz in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 }, { 1024, 768 } }) do
			E.at(sz[1], sz[2], true, "hc_i2_pick_words_phone", function(tag)
				OC.Open()
				KC.advance(1)
				local win = C3.pg():FindFirstChild("NimbusObby")
				for _, row in ipairs({ { "Easy", 10 }, { "Medium", 20 }, { "Hard", 35 }, { "Extreme", 60 }, { "Saint", 100 } }) do
					local card = win and win:FindFirstChild("Level_" .. row[1], true)
					local info, chip = card and card:FindFirstChild("Info"), card and card:FindFirstChild("Chip")
					if T.check(info ~= nil and E.shown(info) and chip ~= nil, tag .. ": the picker's " .. row[1] .. " row shows", "") then
						T.check(info.Text == "Best 9:59  \194\183  Win +" .. row[2] .. " tokens", tag .. ": " .. row[1] .. ": the full bonus, \"Win +" .. row[2] .. " tokens\"", info.Text)
						local ok, why = E.whole(info)
						local r, c = E.rect(info).X + E.realW(info), E.rect(chip).X
						T.check(ok and r <= c, tag .. ": " .. row[1] .. ": the line reads whole and ends before the PICK tag", why .. fmt("; ends at %.1f, the tag at %.1f", r, c))
					end
				end
				OC.Close()
				KC.advance(1)
			end)
		end
		if before then
			KC.toClient("ProfileSync", before)
			KC.advance(0.3)
		end
		KC.flushErrors("hc_i2_pick_words_phone")
		KC.flushWarnings("hc_i2_pick_words_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the obby member (CL9, CL11)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_obby_member = guarded("hc_i2_cards_obby_member", function()
		E.at(1280, 720, false, "hc_i2_cards_obby_member", function(tag)
			C3.obby({ lead = 77 })
			local c = C3.oCard()
			if T.check(c and c.ResultLine and c.ResultLeaveButton, tag .. ": the own MatchResult's Lead is another's: the member row", c and tostring(c.Row) or "no card") then
				T.check(C3.textOf(c.ResultLine) == "The leader picks what's next", tag .. ": \"The leader picks what's next\" (the owner's words on PC, fix round 1)", C3.textOf(c.ResultLine))
				local from = C3.mark()
				Mock.Click(c.ResultLeaveButton)
				KC.advance(1)
				T.check(C3.count(C3.sent(from), "LeaveMatch") == 1, tag .. ": Leave sends LeaveMatch", C3.says(C3.sent(from)))
			end
			C3.oClean()
			C3.obby({ lead = false })
			C3.ended({ lead = 77 })
			KC.advance(0.5)
			c = C3.oCard()
			T.check(c and c.Actions == nil and c.Footer ~= nil, tag .. ": no Lead in the own MatchResult, MatchState's Lead: today's card (CL11)", c and tostring(c.Row) or "no card")
			C3.oClean()
			-- (fix round 1) the leader left before tapping: MatchState "Ended" names no leader and no Restart: nobody can pick,
			-- so the member's card is today's (its footer), not "The leader picks what's next"
			C3.obby({ lead = 77 })
			c = C3.oCard()
			T.check(c and c.ResultLine ~= nil, tag .. ": the contrast: the member row first", c and tostring(c.Row) or "no card")
			C3.ended({})
			KC.advance(0.5)
			c = C3.oCard()
			T.check(c and c.Actions == nil and c.Footer ~= nil, tag .. ": the leader left before tapping (no Lead, no Restart in MatchState): today's card", c and tostring(c.Row) or "no card")
			C3.oClean()
			-- (fix round 1) a card built again (the note dropped) shows its tokens at once: no second count-up from 0
			C3.obby({ lead = 77 })
			C3.step(2)
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 6 } })
			local root0 = C3.oCard() and C3.oCard().Root
			local seen = {}
			for _ = 1, 30 do
				KC.advance(0.1)
				local oc = C3.oCard()
				local row = oc and oc.Root:FindFirstChild("RowTokens", true)
				local v = row and row:FindFirstChild("Value")
				if oc and oc.Root ~= root0 and v then
					seen[#seen + 1] = tostring(v.Text)
				end
			end
			T.check(#seen > 0 and seen[1] == "11", tag .. ": the card built again after a dropped note shows the tokens (11) on its first frame", table.concat(seen, ","))
			C3.oClean()
			-- (I6 follow-up, gate 3 G3-M3) a member whose FIRST Restart comes at In = 0 (the leader's tap landed in the server's
			-- last half second): the In = 0 lock is the leader's alone, so the member gets the note and acks once
			C3.obby({ lead = 77 })
			local fromZ = C3.mark()
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 0 } })
			KC.advance(0.3)
			c = C3.oCard()
			T.check(c ~= nil and c.Row == "note" and c.ResultLine ~= nil, tag .. ": a member's first Restart at In = 0: the note, not locked planks (G3-M3)",
				c and (tostring(c.Row) .. " '" .. C3.textOf(c.ResultLine) .. "'") or "no card")
			KC.advance(1.0)
			T.check(C3.count(C3.sent(fromZ), "ObbyPick", "Easy", "Stay") == 1, tag .. ": ... and acks once: one ObbyPick(\"Easy\", \"Stay\") (G3-M3)", C3.says(C3.sent(fromZ)))
			C3.oClean()
		end)
		KC.flushErrors("hc_i2_cards_obby_member")
		KC.flushWarnings("hc_i2_cards_obby_member")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the tutorial (CL11): no Open, no own Lead: today's cards, nothing sent
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_tutorial = guarded("hc_i2_cards_tutorial", function()
		E.at(1280, 720, false, "hc_i2_cards_tutorial", function(tag)
			local id = C3.dungeon({ role = "Leader" })
			local c = C3.dCard()
			T.check(c and c.EndLeaveButton and c.OkButton == nil, tag .. ": the contrast: with an Open, the role row", c and tostring(c.Row) or "no card")
			C3.dClean(id)
			C3.obby({ lead = true })
			c = C3.oCard()
			T.check(c and c.Actions ~= nil, tag .. ": the contrast: with an own Lead, the row", c and tostring(c.Row) or "no card")
			C3.oClean()
			local from = C3.mark()
			id = C3.dungeon({ open = false })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			C3.restart({ Id = "D998", Go = true, Floor = 4, In = 3 })
			KC.advance(1)
			c = C3.dCard()
			T.check(c and c.OkButton and c.Actions == nil, tag .. ": a tutorial player's End (no Open, Gos for ids it holds no record of): today's card", c and tostring(c.Row) or "no card")
			C3.dClean(nil)
			C3.obby({ lead = false })
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
			KC.advance(1)
			c = C3.oCard()
			T.check(c and c.Actions == nil, tag .. ": a tutorial player's result (MatchState Lead and Restart, no own Lead): today's card", c and tostring(c.Row) or "no card")
			C3.oClean()
			T.check(C3.says(C3.sent(from)) == "nothing", tag .. ": nothing sent", C3.says(C3.sent(from)))
		end)
		KC.flushErrors("hc_i2_cards_tutorial")
		KC.flushWarnings("hc_i2_cards_tutorial")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- (fix round 1, plan 3.6; mutants G-V1d, G-V1o went green) a malformed message is ignored whole: no row, nothing sent,
	-- no error. Each case beside its positive control (the same message well formed draws the row)
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_malformed = guarded("hc_i2_cards_malformed", function()
		E.at(1280, 720, false, "hc_i2_cards_malformed", function(tag)
			local from = C3.mark()
			local function birth(over)
				return function(id)
					local p = { Id = id, Open = true, Role = "Leader", Floor = 3, Next = 4 }
					for k, v in pairs(over) do
						p[k] = v
					end
					if over.Id then
						p.Id = over.Id
					end
					return p
				end
			end
			local long = string.rep("D", 41)
			local births = {
				{ "Role \"Boss\"", { Role = "Boss" } }, { "Floor 0", { Floor = 0 } }, { "Floor 13", { Floor = 13 } }, { "Floor 2.5", { Floor = 2.5 } },
				{ "Next not Floor + 1", { Next = 5 } }, { "Open and Go both", { Go = true, In = 3 } }, { "Open and Off both", { Off = true } },
				{ "Id of 41 characters", { Id = long } },
			}
			local ran = 0
			for _, b in ipairs(births) do
				C3.dungeon({ bad = birth(b[2]), For = false })
				local c = C3.dCard()
				ran = ran + 1
				T.check(c ~= nil and c.OkButton ~= nil and c.Actions == nil, tag .. ": dungeon birth Open with " .. b[1] .. ": ignored, today's card", c and tostring(c.Row) or "no card")
				C3.dClean(nil)
			end
			local c0 = nil
			do
				local id = C3.dungeon({ bad = birth({}), For = false })
				c0 = C3.dCard()
				T.check(c0 ~= nil and c0.EndWaitBlock ~= nil, tag .. ": the positive control: the same birth Open well formed draws the leader's row", c0 and tostring(c0.Row) or "no card")
				C3.dClean(id)
			end
			-- the For Open: For 0 / 61 / NaN, ignored whole (the wait stays)
			for _, f in ipairs({ { "For 0", 0 }, { "For 61", 61 }, { "For NaN", 0 / 0 } }) do
				local id = C3.dungeon({ role = "Leader", For = false })
				C3.restart({ Id = id, Open = true, Role = "Leader", Floor = 3, Next = 4, For = f[2] })
				KC.advance(0.3)
				local c = C3.dCard()
				T.check(c ~= nil and c.EndWaitBlock ~= nil and c.EndNextButton == nil, tag .. ": dungeon For Open with " .. f[1] .. ": ignored, the wait stays", c and tostring(c.Row) or "no card")
				C3.dClean(id)
			end
			-- the Go: In 11 / 3.5, ignored whole (no note, no ack)
			for _, g in ipairs({ { "In 11", 11 }, { "In 3.5", 3.5 }, { "Floor 0", 3, 0 } }) do
				local id = C3.dungeon({ role = "Member" })
				local mark = C3.mark()
				C3.restart({ Id = id, Go = true, Floor = g[3] or 4, In = g[2] })
				KC.advance(0.8)
				local c = C3.dCard()
				T.check(c ~= nil and c.EndLine ~= nil and C3.textOf(c.EndLine):find("starts in") == nil and C3.count(C3.sent(mark), "DungeonRequest", "Stay") == 0,
					tag .. ": dungeon Go with " .. g[1] .. ": ignored (no note, no ack)", (c and C3.textOf(c.EndLine) or "no card") .. "; " .. C3.says(C3.sent(mark)))
				C3.dClean(id)
			end
			-- the obby: the own MatchResult's Lead "x" / 0 (no row), Next unknown (no Try plank)
			for _, l in ipairs({ { "Lead \"x\"", "x" }, { "Lead 0", 0 } }) do
				lp:SetAttribute("InMatch", true)
				KC.toClient("MatchState", C3.ms())
				KC.advance(0.5)
				KC.toClient("MatchResult", { Won = true, Reason = "victory", Seconds = 187, MatchTokens = 11, Bonus = 10, DifficultyId = "Easy", DifficultyName = "Easy",
					Stars = 1, TotalTokens = 24, Members = { { Name = lp.Name, MatchTokens = 11, Finished = true, Downed = false } }, Lead = l[2] })
				KC.advance(1.2)
				local c = C3.oCard()
				T.check(c ~= nil and c.Actions == nil, tag .. ": obby MatchResult with " .. l[1] .. ": no row (today's card)", c and tostring(c.Row) or "no card")
				C3.oClean()
			end
			C3.obby({ lead = true, next = "Nope" })
			local oc = C3.oCard()
			T.check(oc ~= nil and oc.ResultAgainButton ~= nil and oc.ResultNextButton == nil, tag .. ": obby Next unknown: no Try plank (Play again alone)", oc and tostring(oc.Row) or "no card")
			C3.oClean()
			-- the obby Restart: Level unknown, In 11 / 3.5, Restart = "x": the member row stays, nothing sent
			for _, r in ipairs({ { "Level unknown", { Level = "Nope", In = 3 } }, { "In 11", { Level = "Easy", In = 11 } }, { "In 3.5", { Level = "Easy", In = 3.5 } }, { "Restart \"x\"", "x" } }) do
				C3.obby({ lead = 77 })
				local mark = C3.mark()
				C3.ended({ lead = 77, restart = r[2] })
				KC.advance(1.0)
				local c = C3.oCard()
				T.check(c ~= nil and c.Row == "member" and C3.count(C3.sent(mark), "ObbyPick") == 0, tag .. ": obby Restart with " .. r[1] .. ": ignored (the member row, nothing sent)", (c and tostring(c.Row) or "no card") .. "; " .. C3.says(C3.sent(mark)))
				C3.oClean()
			end
			T.check(ran == #births, tag .. ": every malformed birth ran", tostring(ran))
			-- nothing sent by any malformed case but the positive controls' own (none: the leader acks nothing)
			local s = C3.sent(from)
			T.check(C3.count(s, "DungeonRequest", "Stay", true) == 0 and C3.count(s, "ObbyPick") == 0, tag .. ": no ack from any malformed message", C3.says(s))
		end)
		KC.flushErrors("hc_i2_cards_malformed")
		KC.flushWarnings("hc_i2_cards_malformed")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the one toast (Q10): the client adds none of its own
	------------------------------------------------------------------------------------------------------------------
	S.hc_i2_cards_toast = guarded("hc_i2_cards_toast", function()
		E.at(1280, 720, false, "hc_i2_cards_toast", function(tag)
			local id = C3.dungeon({ role = "Member" })
			local c = C3.dCard()
			if T.check(c and c.EndLeaveButton, tag .. ": the row shows first", c and tostring(c.Row) or "no card") then
				local poll = C3.toasts()
				C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
				C3.step(0.5, poll)
				C3.restart({ Id = id, Off = true })
				C3.step(2, poll)
				T.check(poll() == 0, tag .. ": an Off after a Go: no client toast", tostring(poll()))
			end
			C3.dClean(id)
			id = C3.dungeon({ role = "Leader" })
			c = C3.dCard()
			local poll = C3.toasts()
			if c and c.EndNextButton then
				Mock.Click(c.EndNextButton)
			end
			C3.step(2, poll)
			T.check(poll() == 0, tag .. ": a tap's 1.5 s unlock: no client toast", tostring(poll()))
			c = C3.dCard()
			if c and c.EndLeaveButton then
				Mock.Click(c.EndLeaveButton)
			end
			C3.step(2.5, poll)
			T.check(poll() == 0, tag .. ": a decline: no client toast", tostring(poll()))
			C3.dClean(id)
			id = C3.dungeon({ role = "Member" })
			C3.restart({ Id = id, Go = true, Floor = 4, In = 3 })
			KC.advance(0.3)
			poll = C3.toasts()
			lp:SetAttribute("InMatch", true)
			C3.step(1, poll)
			T.check(poll() == 0, tag .. ": InMatch while the note is up: no client toast", tostring(poll()))
			lp:SetAttribute("InMatch", false)
			C3.dClean(id)
			C3.obby({ lead = 77 })
			poll = C3.toasts()
			C3.ended({ lead = 77, restart = { Level = "Easy", In = 3 } })
			C3.step(2.5, poll)
			T.check(poll() == 0, tag .. ": a dropped obby note (no Stay at 1.5 s): no client toast", tostring(poll()))
			KC.toClient("Notify", "Finish your obby match first", "bad")
			C3.step(1, poll)
			T.check(poll() == 1, tag .. ": the server's reason: exactly one toast", tostring(poll()))
			C3.oClean()
		end)
		KC.flushErrors("hc_i2_cards_toast")
		KC.flushWarnings("hc_i2_cards_toast")
	end)
	return C3
end

local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local UIS = game:GetService("UserInputService")
	local lp = game:GetService("Players").LocalPlayer

	local function req(path)
		local inst = Mock.GetPath(path)
		local ok, mod = false, nil
		if inst then
			ok, mod = pcall(require, inst)
		end
		return (ok and type(mod) == "table") and mod or nil
	end
	local function shared(name)
		return req(ROOTS.shared .. "/" .. name)
	end
	local function client(path)
		return req(ROOTS.client .. "/" .. path)
	end
	local function pg()
		return lp:FindFirstChildOfClass("PlayerGui")
	end
	-- an object's box in screen px (Roblox's top bar included)
	local function rect(obj)
		local gui = obj:FindFirstAncestorWhichIsA("LayerCollector")
		local dy = (gui and gui:IsA("ScreenGui") and not gui.IgnoreGuiInset) and (Mock.TopInset or 0) or 0
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		return { X = p.X, Y = p.Y + dy, R = p.X + s.X, B = p.Y + s.Y + dy }
	end
	local function show(r)
		return r and fmt("%.1f,%.1f..%.1f,%.1f", r.X, r.Y, r.R, r.B) or "nil"
	end
	local function overlap(a, b)
		return a.X < b.R - 0.5 and b.X < a.R - 0.5 and a.Y < b.B - 0.5 and b.Y < a.B - 0.5
	end
	local function inside(a, b, tol)
		tol = tol or 0.5
		return a.X >= b.X - tol and a.R <= b.R + tol and a.Y >= b.Y - tol and a.B <= b.B + tol
	end
	local function grow(r, d)
		return { X = r.X - d, Y = r.Y - d, R = r.R + d, B = r.B + d }
	end
	local function shown(obj)
		local cur = obj
		while cur and not cur:IsA("LayerCollector") do
			if cur:IsA("GuiObject") and not cur.Visible then
				return false
			end
			cur = cur.Parent
		end
		return cur ~= nil and (not cur:IsA("ScreenGui") or cur.Enabled)
	end
	-- the product of the UIScales on an object and every GuiObject above it (screen px per design px)
	local function scaleOf(o)
		local s, cur = 1, o
		while cur and not cur:IsA("LayerCollector") do
			if cur:IsA("GuiObject") then
				for _, c in ipairs(cur:GetChildren()) do
					if c:IsA("UIScale") and c.Scale > 0 then
						s = s * c.Scale
					end
				end
			end
			cur = cur.Parent
		end
		return s
	end
	local function capsOf(label)
		local Theme = shared("Theme")
		local role = label:GetAttribute("FontRole")
		local text = tostring(label.Text)
		if Theme and role and Theme.CapsRoles and Theme.CapsRoles[role] then
			text = Theme.Caps(text)
		end
		return text
	end
	-- Theme.Measure at real widths for one-line texts (the mock's is a flat 0.5 em): the cards then fit their words as in
	-- Roblox. Returns the function that puts the mock's back (smoke_kitb_ui.lua U8.measureReal's rule)
	local function measureReal()
		local Theme = shared("Theme")
		local mockMeasure = Theme.Measure
		Theme.Measure = function(text, role, size, width)
			if (tonumber(width) == nil or tonumber(width) >= 4096) and not tostring(text):find("\n") then
				local font, spare = role, 1
				text = tostring(text or "")
				if type(role) == "string" and Theme.Fonts[role] then
					font, spare = Theme.Fonts[role], Theme.MeasureSpare[role] or 1
					if Theme.CapsRoles[role] then
						text = Theme.Caps(text)
					end
				end
				local w = typeof(font) == "EnumItem" and SmokeCommon.RealWidth(text, tonumber(size) or 14, font, true) or nil
				if w then
					return Vector2.new(math.ceil(w * spare), tonumber(size) or 14)
				end
			end
			return mockMeasure(text, role, size, width)
		end
		return function()
			Theme.Measure = mockMeasure
		end
	end
	-- a label's text width at its real width, screen px
	local function realW(label)
		local Theme = shared("Theme")
		local font = Theme and Theme.FontOf(label) or label.Font
		return SmokeCommon.RealWidth(capsOf(label), label.TextSize * scaleOf(label), font, true) or label.TextBounds.X
	end
	-- a one-line text reads whole at its real width in its padded box (and is not cut to "...")
	local function whole(label)
		local k = scaleOf(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local inner = label.AbsoluteSize.X - (pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * k or 0)
		local w = realW(label)
		local text = tostring(label.Text)
		return w <= inner + 0.5 and not text:find("%.%.%.$"), fmt("'%s' %.1f px in %.1f", capsOf(label), w, inner)
	end
	-- a one-line label's ink at its real width (screen px), placed by its padding and its TextXAlignment
	local function inkBox(label)
		local k = scaleOf(label)
		local r = rect(label)
		local pad = label:FindFirstChildOfClass("UIPadding")
		local l = r.X + (pad and pad.PaddingLeft.Offset * k or 0)
		local rr = r.R - (pad and pad.PaddingRight.Offset * k or 0)
		local w = realW(label)
		local x
		if label.TextXAlignment == Enum.TextXAlignment.Left then
			x = l
		elseif label.TextXAlignment == Enum.TextXAlignment.Right then
			x = rr - w
		else
			x = (l + rr) / 2 - w / 2
		end
		return { X = x, Y = r.Y, R = x + w, B = r.B }
	end
	-- a kit B block's drawn box: its frame and its wood edge drawn outside it (attribute EdgePx, design px; (stand-in fix
	-- round 1) a block without the attribute draws the kit's own edge, CloudUI.SignMetrics.Edge, as CloudUI.Button does:
	-- the Dungeon's Ready / Start / Leave carry none, and 0 let a drawn overlap with them pass)
	-- (stand-in fix round 2) the edge as the kit draws it: CloudUI.SignBlock snaps it to whole screen px
	-- (PixelIcon.WholeStroke: an EdgePx 2 at scale 0.8 draws 2 px, not 1.6), so the SignEdge stroke's own thickness, else
	-- PixelIcon.Px of the design edge
	local function drawn(button)
		local s = scaleOf(button)
		local stroke = button:FindFirstChild("SignEdge")
		local e
		if stroke and stroke:IsA("UIStroke") and stroke.Thickness > 0 then
			e = stroke.Thickness * s
		else
			local CUI = client("UI/CloudUI")
			local PI = shared("PixelIcon")
			local kitEdge = (CUI and CUI.SignMetrics and tonumber(CUI.SignMetrics.Edge)) or 5
			local n = tonumber(button:GetAttribute("EdgePx")) or kitEdge
			e = ((PI and type(PI.Px) == "function") and PI.Px(n, s) or n) * s
		end
		return grow(rect(button), e)
	end
	-- the kit's green (smoke_kitb_ui.lua U8.green / U8.faceOf)
	local function faceOf(button)
		if button.BackgroundTransparency < 0.5 then
			return button.BackgroundColor3
		end
		local face = button:FindFirstChild("Face", true)
		if face and face:IsA("GuiObject") and face.BackgroundTransparency < 0.5 then
			return face.BackgroundColor3
		end
		return nil
	end
	local function sameColor(a, b)
		return typeof(a) == "Color3" and typeof(b) == "Color3" and math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004
			and math.abs(a.B - b.B) < 0.004
	end
	local function isGreen(c)
		local Sign = shared("Theme").Sign
		return c ~= nil and (sameColor(c, Sign.Grass) or sameColor(c, Sign.GrassLip) or (c.G > c.R + 0.2 and c.G > c.B + 0.2))
	end
	local function greens(root)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("GuiButton") and shown(d) and isGreen(faceOf(d)) then
				out[#out + 1] = d.Name
			end
		end
		table.sort(out)
		return out
	end
	local function plusLead(button)
		local icon = button and button:FindFirstChild("LeadIcon")
		return icon ~= nil and icon:GetAttribute("PixelIcon") == "plus" and shown(icon)
	end

	local function closeAll()
		for _, name in ipairs({ "Controllers/PetsController", "Controllers/IndexController", "Controllers/MenuController",
			"Controllers/DailyController", "Controllers/ShopController", "Controllers/ArenaController", "Controllers/CareController",
			"Controllers/DungeonController", "Controllers/ObbyController" }) do
			local m = client(name)
			if m and type(m.Close) == "function" then
				pcall(m.Close, true)
			end
		end
		local MMC = client("Controllers/MainMenuController")
		if MMC and type(MMC.CloseWindows) == "function" then
			pcall(MMC.CloseWindows)
		end
		KC.advance(0.4)
	end
	local DGN_EMPTY = { Parties = {}, Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 } }
	-- runs fn(tag) at a screen size and input in the lobby (no match, no battle, no party, every window closed), with
	-- Theme.Measure at real widths from before the screen changes, so the HUD and the windows lay out as in Roblox
	local function at(w, h, touch, label, fn)
		local Config = shared("Config")
		local old = { Mock.Viewport.X, Mock.Viewport.Y, UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled }
		local restore = measureReal()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, not touch, not touch
		Mock.SetViewport(w, h)
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		KC.advance(1.2)
		local tag = fmt("%s %dx%d", label, w, h)
		local ok, err = pcall(fn, tag)
		T.check(ok, tag .. ": the check ran", tostring(err))
		lp:SetAttribute(Config.Attr.InMatch, false)
		lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
		KC.toClient("MatchState", nil)
		KC.toClient("PartyState", nil)
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		lp:SetAttribute("PortalLocked", nil)
		closeAll()
		restore()
		UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = old[3], old[4], old[5]
		Mock.SetViewport(old[1], old[2])
		KC.advance(0.6)
	end

	------------------------------------------------------------------------------------------------------------------
	-- the invite answer (the mock's doubles, the HUD's hook): nil-safe on a base that has neither
	------------------------------------------------------------------------------------------------------------------
	local function hud()
		return client("Controllers/HudController")
	end
	local function inv()
		return rawget(Mock, "Invite")
	end
	local function hasHook()
		local H = hud()
		return H ~= nil and type(H._inviteAsk) == "function"
	end
	-- the answer to give from now on (knobs: Can, Fail, Latency), then the HUD asks again (no hook: nothing happens)
	local function answer(knobs)
		local I = inv()
		if type(I) == "table" then
			for k, v in pairs(knobs or {}) do
				I[k] = v
			end
		end
		local H = hud()
		if H and type(H._inviteAsk) == "function" then
			pcall(H._inviteAsk)
		end
		KC.advance(0.4)
	end
	-- the world goes on with the default answer (true), asked again
	local function settle(name)
		if type(rawget(Mock, "InviteReset")) == "function" then
			pcall(Mock.InviteReset)
		end
		local H = hud()
		if H and type(H._inviteAsk) == "function" then
			pcall(H._inviteAsk)
		end
		KC.advance(0.4)
		KC.flushErrors(name)
		KC.flushWarnings(name)
	end
	local function prompts()
		local I = inv()
		return (type(I) == "table" and type(I.Prompts) == "table") and #I.Prompts or -1
	end

	------------------------------------------------------------------------------------------------------------------
	-- the two cards
	------------------------------------------------------------------------------------------------------------------
	local LONG = { "BuddyBuilderMaster77", "MegaWolfWarrior_2009", "QuietFallenFriend_01" }
	-- the obby's party payload (the server's PortalService.buildPartyState shape): n of max players, me first, the leader
	-- me or Buddy (77); long: the others' 20-character names (two rows of chips); old: the older payload (no Level)
	local function obbyState(n, max, leader, long, old)
		local players = { { UserId = lp.UserId, Name = lp.Name } }
		for i = 2, n do
			players[i] = { UserId = 75 + i, Name = long and LONG[i - 1] or (i == 2 and "Buddy" or ("Pal" .. i)) }
		end
		local s = { PortalId = "Obby", Level = "Medium", Stars = 2, DifficultyName = "Medium", LeaderUserId = leader and lp.UserId or 77,
			Players = players, Max = max, Locked = true }
		if old then
			s.Level = nil
			s.PortalId = "Medium"
			s.LeaderUserId = nil
		end
		return s
	end
	local function sendObby(n, max, leader, long, old)
		KC.toClient("PartyState", obbyState(n, max, leader, long, old))
		lp:SetAttribute("PortalLocked", "Obby")
		KC.advance(1.2)
	end
	local function obbyCard()
		local g = pg():FindFirstChild("NimbusHud")
		local panel = g and g:FindFirstChild("PartyPanel", true)
		if not panel then
			return nil
		end
		local inner = panel:FindFirstChild("Inner", true)
		local c = { Root = panel, Inner = inner }
		for _, n in ipairs({ "Icon", "Title", "LeaveParty", "InviteParty", "Status", "Count", "Players", "Level", "ChangeLevel" }) do
			c[n] = inner and inner:FindFirstChild(n) or nil
		end
		return c
	end
	local function inviteShown(btn)
		return btn ~= nil and btn:IsA("GuiButton") and shown(btn) and btn.AbsoluteSize.X > 0
	end

	-- the Dungeon window with a party: party (a member of 2, floor 3), leader (3 members, floor 4), full (a member of 4,
	-- Max 4), none (no party); the payloads of tools/dump_gui.lua's DGC.dungeon
	local function dungeonLobby(view)
		local me = lp.UserId
		local lobby = { Parties = { { Leader = 501, LeaderName = "StormChaser", Floor = 3, Count = 2, Max = 4, Open = true, InRun = false } },
			Record = { Best = 4, Cleared = { true, true, true, true }, Runs = 12, Clears = 7 }, Max = 4 }
		if view == "party" then
			lobby.Mine = { Leader = 501, Floor = 3, Members = { { UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
				{ UserId = me, Name = lp.Name, Ready = false, Power = 310 } } }
		elseif view == "leader" then
			lobby.Mine = { Leader = me, Floor = 4, Countdown = 24, Members = { { UserId = me, Name = lp.Name, Ready = true, Power = 310 },
				{ UserId = 501, Name = "StormChaser", Ready = true, Power = 420 }, { UserId = 502, Name = "CloudyKnight", Ready = false, Power = 188 } } }
		elseif view == "full" then
			lobby.Mine = { Leader = 501, Floor = 3, Members = { { UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
				{ UserId = me, Name = lp.Name, Ready = false, Power = 310 }, { UserId = 502, Name = "CloudyKnight", Ready = false, Power = 188 },
				{ UserId = 503, Name = "PuddleFan", Ready = true, Power = 260 } } }
		end
		return lobby
	end
	local function openDungeon(view)
		KC.toClient("DungeonState", "Lobby", dungeonLobby(view))
		KC.advance(0.3)
		local DC = client("Controllers/DungeonController")
		if DC and type(DC.IsOpen) == "function" and DC.IsOpen() then
			KC.advance(0.6) -- the window's tick rebuilds the box
			return
		end
		KC.toClient("OpenPanel", "Dungeon", { Floor = 3 })
		KC.advance(1.5)
	end
	local function closeDungeon()
		local DC = client("Controllers/DungeonController")
		if DC and type(DC.Close) == "function" then
			pcall(DC.Close)
		end
		KC.toClient("DungeonState", "Lobby", DGN_EMPTY)
		KC.advance(0.6)
	end
	local ROW_LETTER = { Title = "T", Buttons = "B", Countdown = "C", TeamFaces = "F" }
	local function dungeonCard()
		local g = pg():FindFirstChild("NimbusDungeon")
		local holder = g and g:FindFirstChild("Window_Dungeon", true)
		local party = holder and holder:FindFirstChild("Party", true)
		if not (holder and party and party:IsA("ScrollingFrame")) then
			return nil
		end
		local c = { Gui = g, Holder = holder, Party = party, Floors = holder:FindFirstChild("Floors", true), Footer = holder:FindFirstChild("Footer", true) }
		c.Content = party.Parent
		c.Title = party:FindFirstChild("Title")
		c.Invite = party:FindFirstChild("InviteButton", true)
		c.Buttons = party:FindFirstChild("Buttons")
		c.Ready = c.Buttons and (c.Buttons:FindFirstChild("ReadyButton") or c.Buttons:FindFirstChild("StartButton"))
		c.Leave = c.Buttons and c.Buttons:FindFirstChild("LeaveButton")
		c.Countdown = party:FindFirstChild("Countdown")
		local rows = {}
		for _, d in ipairs(party:GetChildren()) do
			if d:IsA("GuiObject") and d.Visible and d.LayoutOrder > 0 then
				rows[#rows + 1] = d
			end
		end
		table.sort(rows, function(a, b)
			if a.LayoutOrder ~= b.LayoutOrder then
				return a.LayoutOrder < b.LayoutOrder
			end
			return a.Name < b.Name
		end)
		c.Rows = rows
		return c
	end
	local function rowLetter(d)
		return ROW_LETTER[d.Name] or (d.Name:match("^Member") and "M") or (d.Name:match("^Open") and "O") or (d.LayoutOrder == 2 and "F") or "?"
	end
	-- the rows the box shows whole (their top inside the box): "T B F C M ..."
	local function rowsShown(c)
		local box = rect(c.Party)
		local out = {}
		for _, d in ipairs(c.Rows) do
			local r = rect(d)
			if r.Y < box.B - 0.5 then
				out[#out + 1] = rowLetter(d)
			end
		end
		return table.concat(out, " ")
	end
	-- every row whose top is in the box is whole in it -> ok, what was cut
	local function rowsWhole(c)
		local box = rect(c.Party)
		local cut = {}
		for _, d in ipairs(c.Rows) do
			local r = rect(d)
			if r.Y < box.B - 0.5 and r.B > box.B + 0.5 then
				cut[#cut + 1] = d.Name .. " " .. show(r)
			end
		end
		return #cut == 0, table.concat(cut, "; ") .. " | box " .. show(box)
	end
	-- the floor list's whole rows (its 8 px top pad, rows of ROW_H / ROW_H_SHORT and a 6 px gap: W.listAndAvail's rule)
	local function floorRows(c)
		local f = c and c.Floors
		if not f then
			return -1
		end
		local s = scaleOf(f)
		local rowH
		for _, d in ipairs(f:GetChildren()) do
			if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.Y > 0 then
				rowH = d.AbsoluteSize.Y / s
				break
			end
		end
		if not rowH then
			return 0
		end
		return math.max(0, math.floor((f.AbsoluteSize.Y / s - 8 + 0.5) / (rowH + 6)))
	end
	-- (stand-in fix round 2) Invite, Ready / Start and Leave: no two overlap, and the block's drawn box keeps 4 px of air
	-- from the drawn Ready / Start and Leave (the Obby panel's planks' rule: two wood edges never join into one). Every
	-- size where the block shows runs it: a short layout (designH < 560) puts Ready / Leave right under the title row on
	-- a phone and off one (a half-snapped laptop window, a short desktop or touch window) alike
	local function blockAir(vt, b, c)
		local clash = {}
		for _, p in ipairs({ { "Invite/" .. c.Ready.Name, drawn(b), drawn(c.Ready) }, { "Invite/Leave", drawn(b), drawn(c.Leave) },
			{ c.Ready.Name .. "/Leave", rect(c.Ready), rect(c.Leave) } }) do
			if overlap(p[2], p[3]) then
				clash[#clash + 1] = p[1]
			end
		end
		T.check(#clash == 0, vt .. ": Invite, " .. c.Ready.Name .. " and Leave: no two overlap", table.concat(clash, "; "))
		for _, o in ipairs({ c.Ready, c.Leave }) do
			local bd, od = drawn(b), drawn(o)
			local air = math.max(od.X - bd.R, bd.X - od.R, od.Y - bd.B, bd.Y - od.B)
			T.check(air >= 4 - 0.01, vt .. ": the block's drawn box keeps 4 px or more from " .. o.Name .. "'s",
				fmt("block %s, %s %s, air %.1f", show(bd), o.Name, show(od), air))
		end
	end
	-- (stand-in fix round 3) the Dungeon block's plus lies inside the block's face (its frame less the lip pad, the
	-- block's UIPadding bottom: the design lip times the scale) with 1 screen px or more of face above and below its cells,
	-- so the wood edge (drawn outside the frame) stays whole. At the dock's 0.8 an 18 px plus in the PC row's 17.6 px face
	-- started 1 px above the face (gate 3, so_g3look_measure_pcplus.txt).
	-- (stand-in fix round 5, honest wording, the owner's answers of 2026-12-17) what this does NOT promise: the face's
	-- shine line whole, or 1 px over the lip as the kit draws it. The face counted here starts at the frame's top, and the
	-- 2 px shine is part of it: from the dock's 0.909 to 0.999 the 18 px plus starts 1.0 px under the frame's top, so it
	-- covers the shine's lower row (owner Q7: kept). The kit draws the lip as round(4 x scale) whole px, which can be
	-- taller than the pad: at 1512x982 (0.909) the drawn lip is 4 px (the pad 3.64), so the plus sits 0.6 px over the
	-- drawn lip; at 1920x1009 (0.934), 1.3 px (render measures, WAVE fix round 5). plusBand prints both numbers at
	-- every PC size; at the dock's 1 or more plusBand checks the shine whole above the plus
	local function plusInFace(vt, b)
		local icon = b and b:FindFirstChild("LeadIcon")
		local y0, y1 = math.huge, -math.huge
		for _, d in ipairs(icon and icon:GetDescendants() or {}) do
			if d:IsA("Frame") and d.BackgroundTransparency < 1 and d.AbsoluteSize.Y > 0 and d.AbsoluteSize.X > 0 then
				local r = rect(d)
				y0, y1 = math.min(y0, r.Y), math.max(y1, r.B)
			end
		end
		if not T.check(y1 > y0, vt .. ": (setup) the plus's cells are drawn") then
			return
		end
		local fr = rect(b)
		local pad = b:FindFirstChildOfClass("UIPadding")
		local lip = pad and pad.PaddingBottom.Offset * scaleOf(b) or 0
		local top, bottom = y0 - fr.Y, (fr.B - lip) - y1
		T.check(top >= 1 - 0.01 and bottom >= 1 - 0.01, vt .. ": the plus lies inside the block's face with 1 px or more above and below it",
			fmt("face %.1f..%.1f (lip %.1f), plus %.1f..%.1f (%.1f px): top %.1f, bottom %.1f", fr.Y, fr.B - lip, lip, y0, y1, y1 - y0, top, bottom))
	end
	-- (stand-in fix round 5, the owner's answer of 2026-12-17: KEEP the kit drop shadow) the Dungeon block casts the kit's
	-- shadow exactly where the kit's rule says (SignKit: a block Theme.Finish.SmallBlock (30) design px tall or more): the
	-- 31 px title-row block at the dock's 1.25 and the 44 px touch blocks do, the 26 px PC block does not. No NoShadow on it
	local function shadowRule(vt, b)
		local Theme = shared("Theme")
		local small = Theme and Theme.Finish and tonumber(Theme.Finish.SmallBlock) or 30
		local tall = b.Size.Y.Scale == 0 and b.Size.Y.Offset or (b.AbsoluteSize.Y / scaleOf(b))
		local sh = b:FindFirstChild("FinishShadow")
		local casts = sh ~= nil and sh.Visible and b:GetAttribute("NoShadow") ~= true
		local want = tall >= small - 1e-6
		T.check(casts == want, vt .. ": the block casts the kit's drop shadow exactly when it is Finish.SmallBlock design px tall or more (owner 2026-12-17: keep it at 1.25)",
			fmt("block %.1f design px (SmallBlock %d), FinishShadow %s, NoShadow %s", tall, small, sh and (sh.Visible and "shown" or "hidden") or "none",
				tostring(b:GetAttribute("NoShadow"))))
	end
	-- (stand-in fix round 4, the owner's answers of 2026-12-17, Q7) the Dungeon block's plus by the dock's scale band. Its
	-- screen cell (the icon's CellPx), its drawn height, the face's shine (FinishShine) above it and the window's kit icons'
	-- cells (the member rows' READY ticks, 18 px icons as the plus is) are printed at every PC size. Bands:
	--   under 0.909 (laptops, 0.8 to 0.9: 1280x720 .. 1742x980)  the one-cell 9 px plus inside the 26 px row's face
	--   0.909 to 0.999 (1512x982, 1920x1009, 1680x1050)             PixelIcon.Lead's 18 px plus, 1 px or more of the layout's
	--                                                              face above and below (the face counts from the frame's
	--                                                              top, with the lip pad, LipPx x scale, below). As drawn
	--                                                              (stand-in fix round 6, the round-5 renders) it starts
	--                                                              1.0 px under the frame's top, over the 2 px shine's lower
	--                                                              row (owner Q7: kept), and ends 0.6 px over the drawn 4 px
	--                                                              lip at 1512x982 and 1.3 px at 1920x1009. Printed, not a
	--                                                              failure
	--   1 and up (1920x1080; 1.25 at 1440p and 4K)                 the full-size plus: the cell of the window's other kit
	--                                                              icons (2 px at 1, 3 px = 27 px at 1.25) with the shine
	--                                                              whole above it; the row grows where the face is too short
	local function plusBand(vt, b, c)
		local k = scaleOf(b)
		local icon = b and b:FindFirstChild("LeadIcon")
		local cell, y0, y1 = nil, math.huge, -math.huge
		for _, d in ipairs(icon and icon:GetDescendants() or {}) do
			if tonumber(d:GetAttribute("CellPx")) and d:GetAttribute("PixelIcon") == "plus" then
				cell = tonumber(d:GetAttribute("CellPx"))
			end
			if d:IsA("Frame") and d.BackgroundTransparency < 1 and d.AbsoluteSize.Y > 0 and d.AbsoluteSize.X > 0 then
				local r = rect(d)
				y0, y1 = math.min(y0, r.Y), math.max(y1, r.B)
			end
		end
		if not T.check(cell ~= nil and y1 > y0, vt .. ": (setup) the plus's cells are drawn (CellPx)") then
			return
		end
		local ref, all = nil, {}
		for _, d in ipairs(c.Gui:GetDescendants()) do
			local cp, name = tonumber(d:GetAttribute("CellPx")), d:GetAttribute("PixelIcon")
			if cp and name and not d:IsDescendantOf(b) and shown(d) then
				all[#all + 1] = tostring(name) .. "=" .. cp
				local inRow, cur = false, d.Parent
				for _ = 1, 3 do
					if cur and tostring(cur.Name):match("^Member") then
						inRow = true
					end
					cur = cur and cur.Parent
				end
				if (name == "check" or name == "hourglass") and inRow then
					ref = ref or cp
				end
			end
		end
		table.sort(all)
		local shine = b:FindFirstChild("FinishShine")
		local sh = shine and rect(shine)
		local overlap = sh and math.max(0, sh.B - y0) or -1
		-- (stand-in fix round 5, honest wording) the face under the plus as the kit draws the lip: round(LipPx x scale)
		-- whole screen px (PixelIcon.Px), not the pad's LipPx x scale that plusInFace counts
		local fr = rect(b)
		local lipD = tonumber(b:GetAttribute("LipPx")) or 4
		local lipPx = math.max(1, math.floor(lipD * k + 0.5))
		T.info(fmt("%s: dock scale %.3f, block %.1f px tall, the plus %.1f px (cell %d px), the shine %s (the plus over it %.1f px); under the plus %.1f px of face over the drawn %d px lip; the member rows' READY ticks' cell %s px; the window's icons: %s",
			vt, k, b.AbsoluteSize.Y, y1 - y0, cell, sh and fmt("%.1f px", sh.B - sh.Y) or "none", overlap, (fr.B - lipPx) - y1, lipPx, tostring(ref), table.concat(all, " ")))
		if k < 0.909 then
			T.check(cell == 1 and math.abs((y1 - y0) - 9) < 0.6, vt .. ": (dock scale under 0.909, a laptop) the plus is the one-cell 9 px plus (owner Q7 2026-12-17, as built in round 3)",
				fmt("%.1f px, cell %d", y1 - y0, cell))
		elseif k < 1 - 1e-4 then
			T.check(cell == 2 and math.abs((y1 - y0) - 18) < 0.6, vt .. ": (dock scale 0.909 to 0.999) the plus is PixelIcon.Lead's 18 px plus (owner Q7 2026-12-17: kept; it may overlap the shine's lower row)",
				fmt("%.1f px, cell %d", y1 - y0, cell))
		else
			T.check(ref ~= nil and cell == ref, vt .. ": (dock scale 1 or more) the plus's cell is the window's kit icons' cell (the member rows' READY ticks)",
				fmt("plus cell %d, READY ticks' cell %s", cell, tostring(ref)))
			T.check(sh ~= nil and y0 >= sh.B - 0.01, vt .. ": (dock scale 1 or more) the face's shine is whole above the plus",
				fmt("shine %s, plus top %.1f", show(sh), y0))
		end
	end
	-- (stand-in fix round 6, the owner's answer Q5 of 2026-12-17) a kit block's weight as drawn: its wood edge (the SignEdge
	-- stroke, screen px), its lip (the Lip frame's height, screen px), the design lip its label sits over (the LipPad's
	-- PaddingBottom) and the vertical centre of its label's text area (the frame less its UIPadding top and bottom: the
	-- line the word is centred on)
	local function weightOf(o)
		local k = scaleOf(o)
		local r = rect(o)
		local st = o:FindFirstChild("SignEdge")
		local lip = o:FindFirstChild("Lip")
		local pad = o:FindFirstChildOfClass("UIPadding")
		local top, bot = pad and pad.PaddingTop.Offset or 0, pad and pad.PaddingBottom.Offset or 0
		return {
			Edge = (st and st:IsA("UIStroke")) and st.Thickness * k or 0,
			Lip = (lip and lip:IsA("GuiObject") and lip.Visible) and lip.AbsoluteSize.Y or 0,
			LipPad = bot,
			Mid = ((r.Y + top * k) + (r.B - bot * k)) / 2,
		}
	end
	-- (stand-in fix round 6, owner Q5) on the Ready / Leave row (touch screens that are not phones, Q6 (c)) the block has the
	-- kit's FULL frame and lip, as Ready / Start and Leave draw them (the kit's edge 5 / lip 8 design px; the finish and the
	-- shadow are shadowRule's): the same drawn edge, the same drawn lip, so its word sits on the same line as "Ready" /
	-- "Leave" (the text area's centre within 0.5 px) and the row reads as one row of buttons
	local function fullFrame(vt, b, c)
		local wb = weightOf(b)
		for _, o in ipairs({ c.Ready, c.Leave }) do
			local wo = weightOf(o)
			T.check(wo.Edge > 0 and math.abs(wb.Edge - wo.Edge) < 0.05 and math.abs(wb.Lip - wo.Lip) < 0.05 and wb.LipPad == wo.LipPad,
				vt .. ": (Q5) the block has the kit's full frame and lip, as " .. o.Name .. " draws them (owner 2026-12-17)",
				fmt("edge %.1f / %.1f px, lip %.1f / %.1f px, lip pad %s / %s design", wb.Edge, wo.Edge, wb.Lip, wo.Lip, tostring(wb.LipPad), tostring(wo.LipPad)))
			T.check(math.abs(wb.Mid - wo.Mid) <= 0.5, vt .. ": (Q5) the block's word lines up with " .. o.Name .. "'s (the text's centre line, 0.5 px)",
				fmt("block %.2f, %s %.2f: step %+.2f px", wb.Mid, o.Name, wo.Mid, wb.Mid - wo.Mid))
		end
	end
	-- (stand-in fix round 6, owner Q5: "the PC title-row Invite stays slim as built") a block on the title row (PC; phones,
	-- Q1's scope, keep the title row too) draws the HUD's small-block weight, edge 2 / lip 4 design px (DungeonController's
	-- K.INVITE_EDGE / K.INVITE_LIP), as whole screen px (PixelIcon.Px), not the kit's 5 / 8
	local function slimRule(vt, b)
		local k = scaleOf(b)
		local PI = shared("PixelIcon")
		local function px(n)
			return ((PI and type(PI.Px) == "function") and PI.Px(n, k) or n) * k
		end
		local w = weightOf(b)
		T.check(b:GetAttribute("EdgePx") == 2 and b:GetAttribute("LipPx") == 4 and math.abs(w.Edge - px(2)) < 0.05 and math.abs(w.Lip - px(4)) < 0.05,
			vt .. ": (Q5) the title-row block keeps the slim weight, edge 2 / lip 4 (owner 2026-12-17: the PC title-row Invite as built)",
			fmt("EdgePx %s, LipPx %s; drawn edge %.1f px, lip %.1f px", tostring(b:GetAttribute("EdgePx")), tostring(b:GetAttribute("LipPx")), w.Edge, w.Lip))
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_mock_doubles
	------------------------------------------------------------------------------------------------------------------
	S.hc_i6_mock_doubles = guarded("hc_i6_mock_doubles", function()
		local I = inv()
		if not T.check(type(I) == "table", "i6 doubles: Mock.Invite exists (the SocialService doubles' knobs)", type(I)) then
			return
		end
		T.check(type(rawget(Mock, "InviteReset")) == "function", "i6 doubles: Mock.InviteReset exists")
		local saved = {}
		for k, v in pairs(I) do
			saved[k] = v
		end
		local savedPrompts = {}
		for i, p in ipairs(type(I.Prompts) == "table" and I.Prompts or {}) do
			savedPrompts[i] = p
		end
		local okS, Social = pcall(function()
			return game:GetService("SocialService")
		end)
		if not T.check(okS and Social ~= nil, "i6 doubles: (setup) SocialService answers GetService") then
			return
		end
		local function has(name)
			local ok, f = pcall(function()
				return Social[name]
			end)
			return ok and type(f) == "function"
		end
		local okM = T.check(has("CanSendGameInviteAsync") and has("PromptGameInvite"), "i6 doubles: SocialService has CanSendGameInviteAsync and PromptGameInvite")
		if okM then
			local calls = tonumber(I.CanCalls) or 0
			local ok1, a1 = pcall(function()
				return Social:CanSendGameInviteAsync(lp)
			end)
			T.check(ok1 and a1 == true, "i6 doubles: the default answer is true (Roblox's usual one)", tostring(a1))
			I.Can = false
			local ok2, a2 = pcall(function()
				return Social:CanSendGameInviteAsync(lp)
			end)
			T.check(ok2 and a2 == false, "i6 doubles: Can = false answers false", tostring(a2))
			I.Can, I.Fail = true, true
			local ok3, e3 = pcall(function()
				return Social:CanSendGameInviteAsync(lp)
			end)
			T.check(not ok3, "i6 doubles: Fail = true raises (caught by pcall)", tostring(e3))
			T.check(I.CanCalls == calls + 3, "i6 doubles: every call is counted, the failed one too", fmt("%s -> %s", tostring(calls), tostring(I.CanCalls)))
			I.Fail = false
			local ok4 = pcall(function()
				return Social:CanSendGameInviteAsync("me")
			end)
			T.check(not ok4, "i6 doubles: a non-Player argument raises")
			-- a late answer: Latency fake seconds, in a spawned thread
			I.Latency = 2
			local got, done = nil, false
			task.spawn(function()
				local ok, a = pcall(function()
					return Social:CanSendGameInviteAsync(lp)
				end)
				got, done = ok and a, true
			end)
			T.check(not done, "i6 doubles: Latency = 2 does not answer at once")
			Mock.Advance(1.9)
			T.check(not done, "i6 doubles: Latency = 2 has not answered at 1.9 fake seconds")
			Mock.Advance(0.3)
			T.check(done and got == true, "i6 doubles: Latency = 2 answers after 2 fake seconds", tostring(got))
			I.Latency = 0
			-- the prompt
			local before = type(I.Prompts) == "table" and #I.Prompts or -1
			local ok5 = pcall(function()
				Social:PromptGameInvite(lp)
			end)
			local last = type(I.Prompts) == "table" and I.Prompts[#I.Prompts] or nil
			T.check(ok5 and before >= 0 and #I.Prompts == before + 1 and type(last) == "table" and last.Player == lp,
				"i6 doubles: PromptGameInvite appends one entry with the player", fmt("%d -> %d", before, type(I.Prompts) == "table" and #I.Prompts or -1))
			I.PromptFail = true
			local ok6 = pcall(function()
				Social:PromptGameInvite(lp)
			end)
			T.check(not ok6 and #I.Prompts == before + 1, "i6 doubles: PromptFail = true raises and appends nothing")
			I.PromptFail = false
			local ok7 = pcall(function()
				Social:PromptGameInvite(nil)
			end)
			T.check(not ok7 and #I.Prompts == before + 1, "i6 doubles: PromptGameInvite with a non-Player argument raises and appends nothing")
		end
		-- InviteReset puts the knobs back to their defaults
		if type(rawget(Mock, "InviteReset")) == "function" then
			I.Can, I.Fail, I.Latency, I.PromptFail = false, true, 9, true
			pcall(Mock.InviteReset)
			local J = inv()
			T.check(J.Can == true and J.Fail == false and J.Latency == 0 and J.PromptFail == false and J.CanCalls == 0
				and type(J.Prompts) == "table" and #J.Prompts == 0, "i6 doubles: Mock.InviteReset puts all six knobs back to their defaults")
		end
		-- put Mock.Invite back exactly as it was found (the counts included)
		local J = inv()
		for k in pairs(J) do
			J[k] = nil
		end
		for k, v in pairs(saved) do
			J[k] = v
		end
		J.Prompts = savedPrompts
		local same = true
		for k, v in pairs(saved) do
			if k ~= "Prompts" and J[k] ~= v then
				same = false
			end
		end
		T.check(same and #J.Prompts == #savedPrompts, "i6 doubles: Mock.Invite is back as the scenario found it (the counts included)")
		KC.flushErrors("hc_i6_mock_doubles")
		KC.flushWarnings("hc_i6_mock_doubles")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- the Obby panel's block at one size: shown with its look and its place, the panel's box the same as with false
	------------------------------------------------------------------------------------------------------------------
	-- -> the card read with the answer true (nil when the panel does not show)
	local function obbyShownChecks(tag, phone)
		local c = obbyCard()
		if not T.check(c ~= nil and shown(c.Root), tag .. ": (setup) the party panel shows") then
			return nil
		end
		local b = c.InviteParty
		if not T.check(inviteShown(b), tag .. ": InviteParty shows on the panel's title row") then
			return c
		end
		local k = scaleOf(b)
		T.check(b:IsA("TextButton") and b.Parent == c.Inner, tag .. ": InviteParty is a TextButton in the panel's Inner (a sibling of Title and LeaveParty)")
		T.check(b.Text == "Invite" and plusLead(b), tag .. ": it reads \"Invite\" with the kit's plus as its lead icon", fmt("'%s'", tostring(b.Text)))
		T.check(isGreen(faceOf(b)), tag .. ": its face is the kit's green", tostring(faceOf(b)))
		local ok, how = whole(b)
		T.check(ok, tag .. ": its word is whole at real widths", how)
		local leave = c.LeaveParty
		if T.check(leave ~= nil and shown(leave), tag .. ": (setup) LeaveParty shows") then
			local bd, ld = drawn(b), drawn(leave)
			local gap = ld.X - bd.R
			if phone then
				T.check(gap >= 4 - 0.5, tag .. ": Invite is left of Leave, their drawn boxes 4 px or more apart", fmt("gap %.1f", gap))
			else
				T.check(gap >= 6 - 0.5 and gap <= 12 + 0.5, tag .. ": Invite is left of Leave with 6 to 12 px between their drawn boxes", fmt("gap %.1f", gap))
			end
			local br, lr = rect(b), rect(leave)
			T.check(math.abs((br.B - br.Y) - (lr.B - lr.Y)) <= 0.5 and math.abs((br.Y + br.B) / 2 - (lr.Y + lr.B) / 2) <= 0.5,
				tag .. ": Invite is as tall as Leave, on the same centre", fmt("invite %s, leave %s", show(br), show(lr)))
		end
		T.check(inside(drawn(b), rect(c.Root)), tag .. ": the block is inside the panel", fmt("%s in %s", show(drawn(b)), show(rect(c.Root))))
		if T.check(c.Title ~= nil and shown(c.Title), tag .. ": (setup) the title shows") then
			local okT, howT = whole(c.Title)
			local up = capsOf(c.Title)
			T.check(okT and (up == "SKY OBBY" or up == "OBBY"), tag .. ": the title reads SKY OBBY or OBBY, whole at real widths", howT)
			local ink = inkBox(c.Title)
			T.check(ink.R <= drawn(b).X - 4 + 0.5, tag .. ": the title's words end 4 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
			T.check(c.Title.TextSize * scaleOf(c.Title) >= 14.4 - 0.01, tag .. ": the title is 14.4 px or more", fmt("%.1f", c.Title.TextSize * scaleOf(c.Title)))
		end
		T.check(b.TextSize * k >= 14.4 - 0.01, tag .. ": the block's text is 14.4 px or more on the screen", fmt("%.1f", b.TextSize * k))
		-- no two of Icon, Title (its words), Invite, Leave, Change overlap
		local parts = {}
		if c.Icon and shown(c.Icon) then
			parts[#parts + 1] = { "Icon", rect(c.Icon) }
		end
		if c.Title and shown(c.Title) then
			parts[#parts + 1] = { "Title", inkBox(c.Title) }
		end
		parts[#parts + 1] = { "Invite", drawn(b) }
		if leave and shown(leave) then
			parts[#parts + 1] = { "Leave", drawn(leave) }
		end
		if c.ChangeLevel and shown(c.ChangeLevel) then
			parts[#parts + 1] = { "Change", drawn(c.ChangeLevel) }
		end
		local clash = {}
		for i = 1, #parts do
			for j = i + 1, #parts do
				if overlap(parts[i][2], parts[j][2]) then
					clash[#clash + 1] = parts[i][1] .. " / " .. parts[j][1]
				end
			end
		end
		T.check(#clash == 0, tag .. ": Icon, Title, Invite, Leave and Change: no two overlap", table.concat(clash, "; "))
		if phone then
			-- (I6 follow-up, the owner's answer of 2026-12-21: the touch block's text matches Leave's where the width allows;
			-- measured with a narrower pad first: every touch case where the block shows) the block's word is Leave's size
			if leave and shown(leave) then
				local bt, lt = b.TextSize * k, leave.TextSize * scaleOf(leave)
				T.check(math.abs(bt - lt) < 0.05, tag .. ": the block's text is Leave's size on the screen (owner 2026-12-21)", fmt("Invite %.1f px, Leave %.1f px", bt, lt))
			end
			local br = rect(b)
			T.check(br.B - br.Y >= 44 - 0.01 and br.R - br.X >= 44 - 0.01, tag .. ": the block is 44 px or more tall and wide on the screen (a thumb target)", show(br))
		end
		return c
	end
	-- the panel's box and its title row read with the answer as it is now: { Root = rect, Title = rect, TitleText }
	local function obbyBoxes()
		local c = obbyCard()
		if not c then
			return nil
		end
		local out = { Root = rect(c.Root), Leave = c.LeaveParty and rect(c.LeaveParty) or nil }
		if c.Title then
			out.Title, out.TitleText = rect(c.Title), c.Title.Text
		end
		return out
	end
	local function sameBox(a, b, tol)
		tol = tol or 0.5
		return a ~= nil and b ~= nil and math.abs(a.X - b.X) <= tol and math.abs(a.Y - b.Y) <= tol and math.abs(a.R - b.R) <= tol and math.abs(a.B - b.B) <= tol
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_invite_plank (client world, a PC-built HUD)
	------------------------------------------------------------------------------------------------------------------
	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_invite_retry (client world; I6 follow-up, the owner's answer of 2026-12-21): when Roblox's "can invite?"
	-- question errors, the HUD asks once more about 30 s later (an error only: a false is final), never a third time, and a
	-- newer question drops the pending one
	------------------------------------------------------------------------------------------------------------------
	S.hc_i6_invite_retry = guarded("hc_i6_invite_retry", function()
		local H = hud()
		local I = inv()
		if not T.check(H ~= nil and type(H.CanInvite) == "function" and type(I) == "table" and hasHook(), "i6 retry: (setup) HudController.CanInvite, the doubles and the hook") then
			return
		end
		local function calls()
			return tonumber(I.CanCalls) or 0
		end
		at(1920, 1080, false, "i6 retry", function(tag)
			-- a: an error, then Roblox would say yes: one more question about 30 s later, its yes shows the Obby block
			answer({ Can = true, Fail = true })
			local c0 = calls()
			T.check(H.CanInvite() == false, tag .. ": an error: no Invite for now")
			I.Fail = false
			KC.advance(25)
			T.check(calls() == c0 and H.CanInvite() == false, tag .. ": no second question before about 30 s", fmt("%d -> %d calls", c0, calls()))
			KC.advance(10)
			T.check(calls() == c0 + 1 and H.CanInvite() == true, tag .. ": one more question about 30 s after the error; its yes brings Invite back",
				fmt("%d -> %d calls, CanInvite %s", c0, calls(), tostring(H.CanInvite())))
			sendObby(2, 4, false)
			local c = obbyCard()
			T.check(c ~= nil and inviteShown(c.InviteParty), tag .. ": ... the Obby panel shows its block after the retry's yes")
			KC.toClient("PartyState", nil)
			KC.advance(0.4)
			-- b: two errors: the second question is the last
			answer({ Fail = true })
			local c1 = calls()
			KC.advance(35)
			T.check(calls() == c1 + 1, tag .. ": an error: asked once more", fmt("%d -> %d calls", c1, calls()))
			KC.advance(120)
			T.check(calls() == c1 + 1 and H.CanInvite() == false, tag .. ": a second error: no third question, no Invite", fmt("%d -> %d calls", c1, calls()))
			-- c: a false is final
			answer({ Fail = false, Can = false })
			local c2 = calls()
			KC.advance(120)
			T.check(calls() == c2 and H.CanInvite() == false, tag .. ": a false: never asked again", fmt("%d -> %d calls", c2, calls()))
			-- d: a newer question drops the error's pending retry
			answer({ Fail = true })
			local c3 = calls()
			KC.advance(5)
			answer({ Fail = false, Can = true })
			local c4 = calls()
			KC.advance(60)
			T.check(c4 == c3 + 1 and calls() == c4 and H.CanInvite() == true, tag .. ": a newer question drops the pending retry (no extra question)",
				fmt("%d, %d, %d calls", c3, c4, calls()))
			I.Fail = false
		end)
		settle("hc_i6_invite_retry")
	end)

	S.hc_i6_invite_plank = guarded("hc_i6_invite_plank", function()
		local H = hud()
		local DC = client("Controllers/DungeonController")
		if not T.check(H ~= nil and DC ~= nil and KC ~= nil, "i6 plank: (setup) HudController, DungeonController and the client helpers load") then
			return
		end
		local I = inv()
		-- 1. setup: the doubles and the hooks
		T.check(type(I) == "table", "i6 plank: (setup) the mock's SocialService doubles exist (Mock.Invite)")
		for _, n in ipairs({ "CanInvite", "PromptInvite", "OnInviteChanged", "_inviteAsk" }) do
			T.check(type(H[n]) == "function", "i6 plank: (setup) HudController." .. n .. " exists")
		end
		-- 2. once a session: the boot's question and nothing else, with no hook call
		T.check(type(I) == "table" and I.CanCalls == 1, "i6 plank: once a session: one CanSendGameInviteAsync call so far (the boot's)",
			type(I) == "table" and tostring(I.CanCalls) or "no doubles")
		at(1280, 720, false, "i6 plank once", function(tag)
			for _ = 1, 3 do
				sendObby(2, 4, false)
				KC.toClient("PartyState", nil)
				KC.advance(0.6)
			end
			for _ = 1, 3 do
				openDungeon("party")
				closeDungeon()
			end
			Mock.SetViewport(1920, 1080)
			KC.advance(1)
			local Config = shared("Config")
			lp:SetAttribute(Config.Attr.InMatch, true)
			KC.toClient("MatchState", KC.matchState({}))
			KC.advance(1.5)
			KC.toClient("MatchState", nil)
			lp:SetAttribute(Config.Attr.InMatch, false)
			KC.advance(1)
			T.check(type(I) == "table" and I.CanCalls == 1, tag .. ": once a session: still one call after the pad three times, the Dungeon party three times, a new size and a match",
				type(I) == "table" and tostring(I.CanCalls) or "no doubles")
		end)

		-- (stand-in fix round 4, the owner's answers of 2026-12-17, Q7) + the dock's 1.25 (2560x1440, 3840x2160: every
		-- landscape PC screen 1350 px tall or more), its 0.909 to 0.999 band (1920x1009, a maximized window on a 1080p
		-- monitor; 1512x982, a MacBook 14") and 1742x980 (0.907, just under it): plusBand at every size
		for _, s in ipairs({ { 1920, 1080 }, { 1280, 720 }, { 2560, 1440 }, { 3840, 2160 }, { 1920, 1009 }, { 1512, 982 }, { 1742, 980 } }) do
			at(s[1], s[2], false, "i6 plank pc", function(tag)
				-- 3. shown, the Obby panel: a member and the leader, 2 of 4; the panel's box against the answer false
				for _, leader in ipairs({ false, true }) do
					local who = tag .. (leader and " leader" or " member")
					answer({ Can = false })
					sendObby(2, 4, leader)
					local off = obbyBoxes()
					local cOff = obbyCard()
					T.check(cOff ~= nil and not inviteShown(cOff.InviteParty), who .. ": with the answer false no block shows")
					answer({ Can = true })
					KC.advance(0.4)
					local c = obbyShownChecks(who, false)
					local on = obbyBoxes()
					T.check(off ~= nil and on ~= nil and sameBox(off.Root, on.Root), who .. ": the panel's box is the same with the block and with the answer false",
						fmt("false %s, true %s", show(off and off.Root), show(on and on.Root)))
					T.check(off ~= nil and on ~= nil and sameBox(off.Leave, on.Leave), who .. ": Leave does not move", fmt("false %s, true %s", show(off and off.Leave), show(on and on.Leave)))
					-- 4. a click prompts once (a 0.8 s lock), no remote; a failed prompt raises nothing
					if c and inviteShown(c.InviteParty) and not leader then
						local n0 = prompts()
						local leaves = #KC.serverCalls("LeaveParty")
						Mock.Click(c.InviteParty)
						KC.advance(0.1)
						local last = type(I) == "table" and I.Prompts[#I.Prompts] or nil
						T.check(n0 >= 0 and prompts() == n0 + 1 and type(last) == "table" and last.Player == lp, who .. ": a click calls PromptGameInvite once, with the local player",
							fmt("%d -> %d", n0, prompts()))
						Mock.Click(c.InviteParty)
						KC.advance(0.1)
						T.check(prompts() == n0 + 1, who .. ": a second click inside 0.8 s adds nothing", fmt("%d", prompts()))
						KC.advance(1)
						Mock.Click(c.InviteParty)
						KC.advance(0.1)
						T.check(prompts() == n0 + 2, who .. ": a click a second later prompts again", fmt("%d", prompts()))
						T.check(#KC.serverCalls("LeaveParty") == leaves, who .. ": no remote is fired by the block (LeaveParty unchanged)")
						-- a failed prompt: no script error, one warning, the block stays
						KC.flushErrors("hc_i6_invite_plank")
						KC.flushWarnings("hc_i6_invite_plank")
						local errs = #Mock.Errors
						local warned = {}
						local realWarn = rawget(_G, "warn")
						rawset(_G, "warn", function(...)
							local parts = {}
							for i = 1, select("#", ...) do
								parts[#parts + 1] = tostring((select(i, ...)))
							end
							warned[#warned + 1] = table.concat(parts, " ")
						end)
						I.PromptFail = true
						KC.advance(1)
						local okClick = pcall(Mock.Click, c.InviteParty)
						KC.advance(0.2)
						I.PromptFail = false
						rawset(_G, "warn", realWarn)
						T.check(okClick and #Mock.Errors == errs, who .. ": with PromptFail a click raises nothing (no script error)", fmt("%d new errors", #Mock.Errors - errs))
						T.check(#warned <= 1, who .. ": a failed prompt warns at most once", table.concat(warned, " | "))
						T.check(inviteShown(c.InviteParty) and prompts() == n0 + 2, who .. ": after a failed prompt the block stays and nothing was recorded")
					end
				end
				-- 5. full / not the obby
				answer({ Can = false })
				sendObby(4, 4, true)
				local fullOff = obbyBoxes()
				answer({ Can = true })
				KC.advance(0.4)
				local cf = obbyCard()
				local fullOn = obbyBoxes()
				T.check(cf ~= nil and not inviteShown(cf.InviteParty), tag .. ": a full party (4 of 4): no block")
				T.check(fullOff ~= nil and fullOn ~= nil and sameBox(fullOff.Title, fullOn.Title) and fullOff.TitleText == fullOn.TitleText,
					tag .. ": a full party's title row is the answer-false row", fmt("%s '%s' / %s '%s'", show(fullOff and fullOff.Title), tostring(fullOff and fullOff.TitleText),
						show(fullOn and fullOn.Title), tostring(fullOn and fullOn.TitleText)))
				sendObby(3, 4, true)
				local c3 = obbyCard()
				T.check(c3 ~= nil and inviteShown(c3.InviteParty), tag .. ": 3 of 4: the block shows again")
				sendObby(2, 2, false)
				local c2 = obbyCard()
				T.check(c2 ~= nil and not inviteShown(c2.InviteParty), tag .. ": Max = 2 with 2 players: no block")
				sendObby(2, 4, false, false, true)
				local co = obbyCard()
				T.check(co ~= nil and shown(co.Root) and not inviteShown(co.InviteParty), tag .. ": the older payload (no Level): no block")
				KC.toClient("PartyState", nil)
				KC.advance(0.6)

				-- 7. the Dungeon card, the member's view and the leader's
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = false })
					openDungeon(view)
					local off = dungeonCard()
					local offBoxes = {}
					if off then
						offBoxes.Floors = off.Floors and rect(off.Floors)
						offBoxes.Party = rect(off.Party)
						offBoxes.Footer = off.Footer and rect(off.Footer)
						for _, d in ipairs(off.Rows) do
							offBoxes[d.Name] = rect(d)
						end
					end
					T.check(off ~= nil and not inviteShown(off.Invite), vt .. ": with the answer false no block in the party box")
					answer({ Can = true })
					KC.advance(0.6)
					local c = dungeonCard()
					if T.check(c ~= nil and inviteShown(c.Invite), vt .. ": InviteButton shows in the party box") then
						local b = c.Invite
						T.check(b.Text == "Invite" and plusLead(b) and isGreen(faceOf(b)), vt .. ": it reads \"Invite\" with the plus, green", fmt("'%s'", tostring(b.Text)))
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b)
						plusBand(vt, b, c) -- (stand-in fix round 4)
						shadowRule(vt, b) -- (stand-in fix round 5)
						slimRule(vt, b) -- (stand-in fix round 6)
						local br = rect(b)
						local rowR = c.Countdown and rect(c.Countdown).R or nil
						T.check(rowR ~= nil and math.abs(br.R - rowR) <= 1, vt .. ": its right edge is the title row's right edge", fmt("block %s, row right %s", show(br), tostring(rowR)))
						if T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							local tr = rect(c.Title)
							T.check(math.abs((br.Y + br.B) / 2 - (tr.Y + tr.B) / 2) <= 1, vt .. ": the block is on the title's centre", fmt("block %s, title %s", show(br), show(tr)))
							local want = view == "party" and "Party \194\183 Floor 3 \194\183 Flooded Vaults" or "Your party \194\183 Floor 4 \194\183 Frozen Crypt"
							local okT, howT = whole(c.Title)
							T.check(c.Title.Text == want and okT, vt .. ": the title reads the full '" .. want .. "', whole", howT .. " '" .. tostring(c.Title.Text) .. "'")
							local ink = inkBox(c.Title)
							T.check(ink.R <= drawn(b).X - 6 + 0.5, vt .. ": the title's words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
						end
						local g = greens(c.Gui)
						local wantG = view == "party" and "InviteButton, ReadyButton" or "InviteButton, StartButton"
						T.check(table.concat(g, ", ") == wantG, vt .. ": the window's green buttons are exactly " .. wantG .. " (design 17's exception)", table.concat(g, ", "))
						-- PC does not grow: every other box equal with the block and with false.
						-- (stand-in fix round 4, owner Q7 2026-12-17) except where the face is too short for the full-size plus at
						-- the dock's 1 or more (1.25): there the title row grows by `grow` design px and every row under it moves
						-- down by exactly that, keeping its size; the floor list keeps its whole rows and the box shows the same rows
						local kk = scaleOf(c.Title)
						local grow = (rect(c.Title).B - rect(c.Title).Y) / kk - 26
						local shift = 0
						if grow > 0.5 then
							T.check(kk >= 1 - 1e-4 and grow <= 6 + 0.01, vt .. ": the title row grows only at the dock's 1 or more, by a few design px",
								fmt("scale %.3f, +%.1f design px", kk, grow))
							T.check(floorRows(off) == floorRows(c), vt .. ": the taller title row keeps the floor list's whole rows", fmt("%d -> %d", floorRows(off), floorRows(c)))
							T.check(off ~= nil and rowsShown(off) == rowsShown(c), vt .. ": the taller title row: the box shows the same rows", fmt("%s -> %s", off and rowsShown(off) or "-", rowsShown(c)))
							-- (I6 follow-up, the owner's answer of 2026-12-21) the grown row and its block end on whole screen px
							-- (31 design px drew 38.75 px at the dock's 1.25)
							local th, bh = rect(c.Title).B - rect(c.Title).Y, br.B - br.Y
							T.check(math.abs(th - math.floor(th + 0.5)) < 0.02 and math.abs(bh - math.floor(bh + 0.5)) < 0.02,
								vt .. ": the grown title row and its block are a whole number of screen px tall", fmt("row %.2f px, block %.2f px", th, bh))
							shift = grow * kk
						end
						local function shifted(r)
							return r and { X = r.X, Y = r.Y + shift, R = r.R, B = r.B + shift } or nil
						end
						-- (stand-in fix round 5) Floors, the Party box and the Footer are the answer-false boxes at every size, the
						-- grown title row's too: only the rows inside the box move, by the growth (round 4 skipped these three
						-- where the row grows, so a party box grown by the growth passed: gate 1's mutant mP)
						local moved = {}
						for _, pair in ipairs({ { "Floors", c.Floors }, { "Party", c.Party }, { "Footer", c.Footer } }) do
							if pair[2] and not sameBox(offBoxes[pair[1]], rect(pair[2])) then
								moved[#moved + 1] = pair[1] .. " " .. show(offBoxes[pair[1]]) .. " -> " .. show(rect(pair[2]))
							end
						end
						for _, d in ipairs(c.Rows) do
							local before = offBoxes[d.Name]
							local now = rect(d)
							if d.Name == "Title" then
								if not before or math.abs(before.Y - now.Y) > 0.5 or math.abs(before.B + shift - now.B) > 0.5 or math.abs(before.X - now.X) > 0.5 then
									moved[#moved + 1] = "Title (other than its width) " .. show(before) .. " -> " .. show(now)
								end
							elseif not sameBox(shifted(before), now) then
								moved[#moved + 1] = d.Name .. " " .. show(before) .. " -> " .. show(now)
							end
						end
						T.check(#moved == 0, vt .. (shift == 0 and ": PC does not grow: Floors, Party, every row of the box and the Footer as with the answer false; only the title is narrower"
							or ": Floors, Party and the Footer as with the answer false; every row under the taller title row is the answer-false row moved down by the growth, its size kept"), table.concat(moved, "; "))
						-- a click prompts once (the lock)
						local n0 = prompts()
						Mock.Click(b)
						KC.advance(0.1)
						Mock.Click(b)
						KC.advance(0.1)
						T.check(n0 >= 0 and prompts() == n0 + 1, vt .. ": a click prompts once; a second inside 0.8 s adds nothing", fmt("%d -> %d", n0, prompts()))
						KC.advance(1)
					end
					closeDungeon()
				end
				-- a full party (4 of Max 4) and no party
				openDungeon("full")
				local cfull = dungeonCard()
				T.check(cfull ~= nil and not inviteShown(cfull.Invite), tag .. " dungeon:full: 4 members of Max 4: no block")
				T.check(cfull ~= nil and cfull.Title ~= nil and math.abs((rect(cfull.Title).B - rect(cfull.Title).Y) - 26 * scaleOf(cfull.Title)) <= 0.5,
					tag .. " dungeon:full: the title row stays 26 design px")
				closeDungeon()
				openDungeon("none")
				local cn = dungeonCard()
				T.check(cn ~= nil and cn.Party:FindFirstChild("InviteButton", true) == nil, tag .. " dungeon:none: no party, no InviteButton (SOLO / PARTY as today)")
				closeDungeon()
			end)
		end

		-- (stand-in fix round 2) short desktop windows that are not phones (a half-snapped laptop window 683x700, a short
		-- landscape window 1280x520): the docked window is short (designH < 560), so Ready / Leave (Start / Leave) is the row
		-- right under the title row, as on a landscape phone. The block shows there too and keeps its 4 px of drawn air
		-- from both; the floor list keeps its rows; Ready / Start and Leave stay whole in the box
		-- (stand-in fix round 3) + 640x650 (a short laptop window), and the plus inside the block's face (plusInFace)
		for _, s in ipairs({ { 683, 700 }, { 640, 650 }, { 1280, 520 } }) do
			at(s[1], s[2], false, "i6 plank short pc", function(tag)
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = false })
					openDungeon(view)
					local off = dungeonCard()
					local offFloors = off and off.Floors and rect(off.Floors)
					local offRows = off and rowsShown(off) or "-"
					answer({ Can = true })
					KC.advance(0.6)
					local c = dungeonCard()
					T.info(fmt("%s: rows in the box: without the block %s; with it %s; floor rows %d -> %d", vt, offRows, c and rowsShown(c) or "-",
						floorRows(off), floorRows(c)))
					if T.check(c ~= nil and inviteShown(c.Invite), vt .. ": InviteButton shows in the party box") then
						local b = c.Invite
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b)
						slimRule(vt, b) -- (stand-in fix round 6)
						if T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							local forms = view == "party" and { "Party \194\183 Floor 3 \194\183 Flooded Vaults", "Party \194\183 Floor 3" }
								or { "Your party \194\183 Floor 4 \194\183 Frozen Crypt", "Your party \194\183 Floor 4" }
							local okT, howT = whole(c.Title)
							T.check((c.Title.Text == forms[1] or c.Title.Text == forms[2]) and okT, vt .. ": the title is one of the ladder's forms, whole", howT)
							T.check(math.abs((rect(c.Title).B - rect(c.Title).Y) - 26 * scaleOf(c.Title)) <= 0.5, vt .. ": the title row stays 26 design px (PC)")
						end
						local box = rect(c.Party)
						if T.check(c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) Ready / Start and Leave") then
							T.check(c.Buttons ~= nil and rect(c.Buttons).Y < rect(c.Title).B + 12, vt .. ": (setup) Ready / Leave is the row right under the title (a short layout)",
								fmt("title %s, buttons %s", show(rect(c.Title)), show(c.Buttons and rect(c.Buttons))))
							T.check(inside(rect(c.Ready), box) and inside(rect(c.Leave), box), vt .. ": " .. c.Ready.Name .. " and Leave are whole in the box",
								fmt("%s, %s in %s", show(rect(c.Ready)), show(rect(c.Leave)), show(box)))
							blockAir(vt, b, c)
						end
						T.check(offFloors ~= nil and c.Floors ~= nil and sameBox(offFloors, rect(c.Floors)), vt .. ": the floor list is the answer-false one",
							fmt("%s -> %s", show(offFloors), show(c.Floors and rect(c.Floors))))
						local okR, howR = rowsWhole(c)
						T.check(okR, vt .. ": every row whose top is in the box is whole in it", howR)
					end
					closeDungeon()
				end
			end)
		end

		-- (stand-in fix round 3) the common laptop screens (the dock's 0.8 at 1366x768 and 1536x864, 0.833 at 1600x900): the
		-- Dungeon block shows on the 26 px row with its plus inside its face, the title whole 6 px or more left of it
		for _, s in ipairs({ { 1366, 768 }, { 1536, 864 }, { 1600, 900 } }) do
			at(s[1], s[2], false, "i6 plank laptop", function(tag)
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = true })
					openDungeon(view)
					local c = dungeonCard()
					if T.check(c ~= nil and inviteShown(c.Invite), vt .. ": InviteButton shows in the party box") then
						local b = c.Invite
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b)
						slimRule(vt, b) -- (stand-in fix round 6)
						if T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							local forms = view == "party" and { "Party \194\183 Floor 3 \194\183 Flooded Vaults", "Party \194\183 Floor 3" }
								or { "Your party \194\183 Floor 4 \194\183 Frozen Crypt", "Your party \194\183 Floor 4" }
							local okT, howT = whole(c.Title)
							T.check((c.Title.Text == forms[1] or c.Title.Text == forms[2]) and okT, vt .. ": the title is one of the ladder's forms, whole", howT)
							T.check(math.abs((rect(c.Title).B - rect(c.Title).Y) - 26 * scaleOf(c.Title)) <= 0.5, vt .. ": the title row stays 26 design px (PC)")
							local ink = inkBox(c.Title)
							T.check(ink.R <= drawn(b).X - 6 + 0.5, vt .. ": the title's words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
						end
					end
					closeDungeon()
				end
			end)
		end

		-- (stand-in fix round 3) the plan cache (W.inviteKey) with the Dungeon window LEFT OPEN (gate 3's probe, now a lane
		-- check): (a) the party fills up (2 -> 4 of 4) and frees a seat: the block hides, the row is today's, then the block
		-- comes back; (b) the party moves to floor 4: the title follows; (c) a resize 1280x720 -> 683x700: the block keeps its
		-- drawn air and the Ready / Leave row frees its end under it
		at(1280, 720, false, "i6 plank open window", function(tag)
			-- the full party's title row with the answer false (today's row), for (a)
			answer({ Can = false })
			openDungeon("full")
			local offC = dungeonCard()
			local offTitle = offC and offC.Title and rect(offC.Title)
			local offText = offC and offC.Title and offC.Title.Text
			closeDungeon()
			answer({ Can = true })
			openDungeon("party")
			local c = dungeonCard()
			T.check(c ~= nil and inviteShown(c.Invite), tag .. ": (setup) 2 of 4: the block shows")
			openDungeon("full") -- the window stays open (openDungeon only sends the Lobby payload while it is open)
			local DC = client("Controllers/DungeonController")
			T.check(DC ~= nil and type(DC.IsOpen) == "function" and DC.IsOpen(), tag .. ": (setup) the window stayed open")
			c = dungeonCard()
			T.check(c ~= nil and not inviteShown(c.Invite), tag .. ": (a) the party fills up (4 of 4) with the window open: the block hides")
			T.check(c ~= nil and c.Title ~= nil and offTitle ~= nil and sameBox(offTitle, rect(c.Title)) and c.Title.Text == offText,
				tag .. ": (a) ... and the title row is the answer-false row (today's)",
				fmt("false %s '%s' / open %s '%s'", show(offTitle), tostring(offText), show(c and c.Title and rect(c.Title)), tostring(c and c.Title and c.Title.Text)))
			openDungeon("party")
			c = dungeonCard()
			T.check(c ~= nil and inviteShown(c.Invite), tag .. ": (a) a seat frees up with the window open: the block is back")
			local lobby = dungeonLobby("party")
			lobby.Mine.Floor = 4
			KC.toClient("DungeonState", "Lobby", lobby)
			KC.advance(0.9)
			c = dungeonCard()
			local t = c and c.Title and c.Title.Text or "-"
			local okT = c ~= nil and c.Title ~= nil and (t == "Party \194\183 Floor 4 \194\183 Frozen Crypt" or t == "Party \194\183 Floor 4") and (whole(c.Title))
			T.check(c ~= nil and inviteShown(c.Invite) and okT, tag .. ": (b) the party moves to floor 4 with the window open: the title follows, whole", t)
			if c and c.Title and c.Invite and inviteShown(c.Invite) then
				local ink = inkBox(c.Title)
				T.check(ink.R <= drawn(c.Invite).X - 6 + 0.5, tag .. ": (b) ... its words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(c.Invite))))
			end
			-- (c) the resize, the window still open (back on floor 3)
			openDungeon("party")
			Mock.SetViewport(683, 700)
			KC.advance(1.2)
			c = dungeonCard()
			local vt = tag .. " (c) -> 683x700"
			if T.check(c ~= nil and inviteShown(c.Invite) and c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) after the resize the block, Ready and Leave are there") then
				blockAir(vt, c.Invite, c)
				T.check(c.Buttons ~= nil and rect(c.Leave).R < rect(c.Invite).X, vt .. ": the Ready / Leave row frees its end under the block",
					fmt("leave %s, block %s", show(rect(c.Leave)), show(rect(c.Invite))))
				plusInFace(vt, c.Invite)
				local okR, howR = rowsWhole(c)
				T.check(okR, vt .. ": every row whose top is in the box is whole in it", howR)
			end
			closeDungeon()
		end)

		-- 6. false, error, late: both cards follow the answer with no new PartyState or DungeonState sent
		at(1920, 1080, false, "i6 plank answer", function(tag)
			sendObby(2, 4, false)
			openDungeon("party")
			local function both()
				local o, d = obbyCard(), dungeonCard()
				return o ~= nil and inviteShown(o.InviteParty), d ~= nil and inviteShown(d.Invite)
			end
			local o0, d0 = both()
			T.check(o0 and d0, tag .. ": (setup) with the default answer both blocks show", fmt("obby %s, dungeon %s", tostring(o0), tostring(d0)))
			answer({ Can = false })
			local o1, d1 = both()
			T.check(not o1 and not d1, tag .. ": Can = false then a new question: hidden on both cards", fmt("obby %s, dungeon %s", tostring(o1), tostring(d1)))
			T.check(hasHook() and H.CanInvite() == false, tag .. ": CanInvite() is false")
			answer({ Can = true })
			KC.advance(0.6)
			local errs = #Mock.Errors
			answer({ Fail = true })
			KC.advance(0.6)
			local o2, d2 = both()
			T.check(not o2 and not d2 and #Mock.Errors == errs, tag .. ": the question raises: hidden on both cards, no script error",
				fmt("obby %s, dungeon %s, %d new errors", tostring(o2), tostring(d2), #Mock.Errors - errs))
			if type(I) == "table" then
				I.Fail = false
				I.Latency = 5
				I.Can = true
			end
			local now0 = Mock.Clock.now
			if hasHook() then
				pcall(H._inviteAsk)
			end
			T.check(hasHook() and Mock.Clock.now == now0 and H.CanInvite() == false, tag .. ": a late answer: _inviteAsk() returns at once (the mock clock unchanged), CanInvite() false meanwhile")
			local sent = #Mock.RemoteLog
			KC.advance(4.9)
			local o3, d3 = both()
			T.check(not o3 and not d3, tag .. ": a late answer: still hidden at 4.9 s", fmt("obby %s, dungeon %s", tostring(o3), tostring(d3)))
			KC.advance(0.3)
			local o4, d4 = both()
			T.check(o4 and d4, tag .. ": at 5.1 s the block shows on the open Obby panel and in the open Dungeon box", fmt("obby %s, dungeon %s", tostring(o4), tostring(d4)))
			local states = 0
			for i = sent + 1, #Mock.RemoteLog do
				local e = Mock.RemoteLog[i]
				if e.kind ~= "server" and (e.remote == "PartyState" or e.remote == "DungeonState") then
					states = states + 1
				end
			end
			T.check(states == 0, tag .. ": ... with no new PartyState or DungeonState sent", tostring(states))
			if type(I) == "table" then
				I.Latency = 0
			end
			closeDungeon()
		end)

		-- 8. no third place: the run card, the obby picker, the match panel
		at(1920, 1080, false, "i6 plank third place", function(tag)
			local Config = shared("Config")
			local function noInvite(root, what)
				local bad = {}
				for _, d in ipairs(root and root:GetDescendants() or {}) do
					if d:IsA("GuiButton") and d.Name:match("^Invite") then
						bad[#bad + 1] = d:GetFullName()
					elseif (d:IsA("TextLabel") or d:IsA("TextButton")) and tostring(d.Text):find("Invite", 1, true) then
						bad[#bad + 1] = d.Name .. " '" .. d.Text .. "'"
					end
				end
				T.check(root ~= nil and #bad == 0, tag .. ": " .. what .. " holds no Invite button and no text \"Invite\"", root and table.concat(bad, "; ") or "not found")
			end
			-- the run card (the dungeon:run payload)
			KC.toClient("DungeonState", "Lobby", dungeonLobby("party"))
			lp:SetAttribute(Config.Attr.InBattle or "InBattle", "D96")
			KC.toClient("DungeonState", "Run", { RunId = "D96", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 2, Waves = 2,
				State = "Fight", Members = { { UserId = lp.UserId, Name = lp.Name, Downed = false, Left = false }, { UserId = 501, Name = "StormChaser", Downed = true, Left = false } },
				Joinable = true })
			KC.advance(1)
			noInvite(pg():FindFirstChild("NimbusDungeonRun"), "the run card (NimbusDungeonRun)")
			KC.toClient("DungeonState", "End", { Floor = 3, Name = "Flooded Vaults", Cleared = false, Reason = "Quit", Room = 2, Totals = { Cash = 0, Tokens = 0, Xp = 0, Gems = 0 } })
			lp:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
			KC.advance(0.6)
			local runGui = pg():FindFirstChild("NimbusDungeonRun")
			local ok = runGui and runGui:FindFirstChild("OkButton", true)
			if ok and shown(ok) then
				pcall(Mock.Click, ok)
			end
			KC.advance(0.6)
			-- the obby picker the leader's Change opens
			sendObby(2, 4, true)
			if type(H._onChangeLevel) == "function" then
				pcall(H._onChangeLevel)
			end
			KC.advance(1.2)
			noInvite(pg():FindFirstChild("NimbusObby"), "the obby picker (NimbusObby)")
			closeAll()
			KC.toClient("PartyState", nil)
			KC.advance(0.6)
			-- the match panel
			lp:SetAttribute(Config.Attr.InMatch, true)
			KC.toClient("MatchState", KC.matchState({}))
			KC.advance(1.5)
			local hudGui = pg():FindFirstChild("NimbusHud")
			noInvite(hudGui and hudGui:FindFirstChild("MatchPanel", true), "the match panel")
		end)
		settle("hc_i6_invite_plank")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_invite_plank_phone (phone world, a touch-built HUD)
	------------------------------------------------------------------------------------------------------------------
	-- (stand-in fix round 2) + a touch window that is short but not a phone (700x800: Ready / Leave right under the title row,
	-- full width before the fix) and the portrait tablet (768x1024)
	-- (stand-in fix round 3) + the 7-inch touch tablet (1024x600: not short, the floor list at its one-row floor; PLAN Q6)
	local PHONE_SIZES = { { 844, 390 }, { 896, 414 }, { 640, 360 }, { 667, 375 }, { 568, 320 }, { 390, 844 }, { 360, 640 }, { 1024, 768, "tablet" },
		{ 700, 800, "touch window" }, { 768, 1024, "portrait tablet" }, { 1024, 600, "small tablet" },
		-- (stand-in fix round 4, Q6 (c)) + a narrow touch window (500x600: not a phone by H.isPhone, short) and a large tablet
		-- (1366x1024: (stand-in fix round 5, corrected) the dock's touch minimum 0.8 there, as on every tablet: its 640 px
		-- window is wider than 0.44 of the screen, so NeonKit.SideRect gives 0.8; Ready / Leave are 41.6 px (R18) and the
		-- block is the 55 design px (44.0 px) one, not their height)
		{ 500, 600, "narrow touch window" }, { 1366, 1024, "large tablet" },
		-- (stand-in fix round 5, gate 1 code minor 3 / look minor 11) touch screens with no keyboard whose dock is 0.846 or
		-- more (a touch monitor, a Windows tablet: 1920x1080 at the dock's 1.0, 2560x1440 at 1.25): Ready / Leave are 52
		-- design px, 44 screen px or more, so the block takes their height (DungeonController's `bh` branch; no size above
		-- reached it, gate 1's mutant mT passed)
		-- (stand-in fix round 6, gate so6 code minor 6) the 4th field `true` marks them: there the 44 px lines are chosen by
		-- the screen, not by the measured height (a Ready / Leave dropped under 44 px there must fail, not print)
		{ 1920, 1080, "touch monitor", true }, { 2560, 1440, "large touch monitor", true } }
	S.hc_i6_invite_plank_phone = guarded("hc_i6_invite_plank_phone", function()
		local H = hud()
		local DC = client("Controllers/DungeonController")
		if not T.check(H ~= nil and DC ~= nil and KC ~= nil, "i6 phone: (setup) HudController, DungeonController and the client helpers load") then
			return
		end
		T.check(type(inv()) == "table" and hasHook(), "i6 phone: (setup) the doubles and HudController._inviteAsk exist")
		for _, s in ipairs(PHONE_SIZES) do
			local W, Hh = s[1], s[2]
			local small = W == 568 and Hh == 320
			local big = s[4] == true -- (stand-in fix round 6) a touch screen at the dock's 1 or more: Ready / Leave must be 44 px
			at(W, Hh, true, "i6 phone" .. (s[3] and (" " .. s[3]) or ""), function(tag)
				-- 1. the Obby panel: 2 of 4 (member, leader), 3 of 4 (leader, two rows of names)
				-- (stand-in fix round 1) and 3 of 4 member: at 640x360 a member's 3-player pad is the narrow, tall pad too
				for _, case in ipairs({ { 2, false, false, "2 of 4 member" }, { 2, true, false, "2 of 4 leader" }, { 3, true, true, "3 of 4 leader" },
					{ 3, false, true, "3 of 4 member" } }) do
					local ct = tag .. " obby " .. case[4]
					answer({ Can = false })
					sendObby(case[1], 4, case[2], case[3])
					local off = obbyBoxes()
					answer({ Can = true })
					KC.advance(0.4)
					local c = obbyCard()
					local on = obbyBoxes()
					if c and inviteShown(c.InviteParty) then
						obbyShownChecks(ct, true)
						T.check(off ~= nil and on ~= nil and sameBox(off.Root, on.Root), ct .. ": the panel's box is the same with the block and with the answer false",
							fmt("false %s, true %s", show(off and off.Root), show(on and on.Root)))
						-- 4. a tap prompts once
						if case[4] == "2 of 4 member" then
							local n0 = prompts()
							Mock.Click(c.InviteParty)
							KC.advance(0.1)
							T.check(n0 >= 0 and prompts() == n0 + 1, ct .. ": a tap prompts once", fmt("%d -> %d", n0, prompts()))
							KC.advance(1)
						end
					else
						local mayHide = small or (case[1] == 3 and W == 640 and Hh == 360)
						local room = (c and c.Title) and fmt("title box %.1f px", c.Title.AbsoluteSize.X) or "no title"
						-- (stand-in fix round 1) the same assertion; the line says what it proves: hidden where hiding is allowed
						if mayHide then
							T.info(fmt("%s: the block hides here (PLAN Q2), %s", ct, room))
						end
						T.check(mayHide, ct .. (mayHide and ": hiding is allowed at this size (PLAN Q2: 568x320, a 3 of 4 pad at 640x360)"
							or (": the block shows (" .. (case[1] == 2 and "the spec's must-show sizes" or "the ladder fits here") .. ")")), room)
						T.check(off ~= nil and on ~= nil and sameBox(off.Title, on.Title) and off.TitleText == on.TitleText and sameBox(off.Root, on.Root),
							ct .. ": no block: the row is the answer-false row (" .. room .. ")")
					end
				end
				-- 2. the slim bar keeps off the pad's panel with the block showing (PLAN 4223)
				if (W == 844 and Hh == 390) or (W == 896 and Hh == 414) then
					sendObby(2, 4, false)
					KC.advance(1.2)
					local c = obbyCard()
					local g = pg():FindFirstChild("NimbusHud")
					local v = g and g:FindFirstChild("Vitals", true)
					T.check(c ~= nil and inviteShown(c.InviteParty), tag .. ": (setup) on the pad the block shows")
					if v and shown(v) and c then
						local slim = math.abs(v.Size.Y.Offset - 66) < 1 or math.abs(v.Size.Y.Offset - 43) < 1 -- (hc-hud2, owner decision 85: were 76 / 50)
						T.check(slim, tag .. ": on the pad the vitals are the slim bar", fmt("%.1f", v.Size.Y.Offset))
						local pr, vr = rect(c.Root), rect(v)
						local air = math.max(pr.X - vr.R, vr.X - pr.R, pr.Y - vr.B, vr.Y - pr.B)
						T.check(air >= 4, tag .. ": the bar keeps 4 px off the pad's panel with the block showing", fmt("bar %s, panel %s, air %.1f", show(vr), show(pr), air))
					else
						T.check(true, tag .. ": (no row under the pad's panel: the vitals step aside, the pad rule)")
					end
				end
				KC.toClient("PartyState", nil)
				KC.advance(0.6)
				-- 3. the Dungeon card, member and leader
				for _, view in ipairs({ "party", "leader" }) do
					local vt = tag .. " dungeon:" .. view
					answer({ Can = false })
					openDungeon(view)
					local off = dungeonCard()
					local offRows = off and rowsShown(off) or "-"
					local offParty = off and rect(off.Party)
					local offTitle = off and off.Title and rect(off.Title)
					local offTitleText = off and off.Title and off.Title.Text
					-- (stand-in fix round 4) the player's own member row: whole in the box without the block?
					local function ownRow(card)
						for _, d in ipairs(card and card.Rows or {}) do
							if tostring(d.Name):match("^Member") and d:GetAttribute("UserId") == lp.UserId then
								return d
							end
						end
						return nil
					end
					local offOwn = ownRow(off)
					local offOwnIn = off ~= nil and offOwn ~= nil and inside(rect(offOwn), rect(off.Party))
					local offFloors = floorRows(off)
					answer({ Can = true })
					KC.advance(0.6)
					local c = dungeonCard()
					local onRows = c and rowsShown(c) or "-"
					-- (stand-in fix round 2) and the floor list's whole rows: the touch title row (56) can cost a tablet a floor
					-- row or a member row (PLAN section 2, Q6); printed for the record, the owner's call
					T.info(fmt("%s: rows in the box: without the block %s; with it %s; floor rows %d -> %d", vt, offRows, onRows, offFloors, floorRows(c)))
					if c and inviteShown(c.Invite) then
						local b = c.Invite
						local br = rect(b)
						T.check(br.B - br.Y >= 44 - 0.01, vt .. ": the block is 44 px or more tall", show(br))
						-- (I6 follow-up) and wide: a thumb target both ways
						T.check(br.R - br.X >= 44 - 0.01, vt .. ": the block is 44 px or more wide (a thumb target, I6 phone fix)", show(br))
						T.check(b.Text == "Invite" and plusLead(b) and isGreen(faceOf(b)), vt .. ": it reads \"Invite\" with the plus, green")
						T.check(b.TextSize * scaleOf(b) >= 14.4 - 0.01, vt .. ": its text is 14.4 px or more", fmt("%.1f", b.TextSize * scaleOf(b)))
						shadowRule(vt, b) -- (stand-in fix round 5)
						local okW, howW = whole(b)
						T.check(okW, vt .. ": its word is whole at real widths", howW)
						plusInFace(vt, b) -- (stand-in fix round 3)
						-- (stand-in fix round 4, the owner's answer Q6 = (c), 2026-12-17) on a touch screen that is not a phone (a
						-- tablet, a touch window: H.isPhone false) the block sits on the free end of the Ready / Leave row, so the
						-- title row does not grow and the box keeps every row it shows without the block (the 7-inch 1024x600: the
						-- player's own member row stays in view). Phones keep the title row (PLAN Q6's scope: tablets and tall
						-- touch windows; Q1, the phones, not moved)
						-- (I6 phone fix, the owner's sleep-mode decision of 2026-12-21, Fable look major: on phones the title-row block
						-- pushed the team row (844x390) and the countdown (896x414, 360x640) under the fold and 568x320 got none) every
						-- touch screen, phones too, puts the block on the Ready / Leave row's free end, so these lines run at every
						-- size of this scenario (all touch)
						local tablet = UIS.TouchEnabled == true
						if tablet and T.check(c.Buttons ~= nil and c.Title ~= nil, vt .. ": (setup) the title and the Ready / Leave row") then
							local row, cr = rect(c.Buttons), c.Countdown and rect(c.Countdown)
							T.check(math.abs((br.Y + br.B) / 2 - (row.Y + row.B) / 2) <= 1, vt .. ": (Q6 c) the block is on the Ready / Leave row (its centre on the row's)",
								fmt("block %s, row %s", show(br), show(row)))
							T.check(cr ~= nil and math.abs(br.R - cr.R) <= 1 and rect(c.Leave).R < br.X, vt .. ": (Q6 c) ... at its free end: right of Leave, its right edge the box's rows' right edge",
								fmt("block %s, leave %s, rows' right %s", show(br), show(rect(c.Leave)), tostring(cr and cr.R)))
							-- (stand-in fix round 5, the owner's answer of 2026-12-17) its text is Ready / Leave's size (16 px at the
							-- dock's 0.8): the pad narrows first, the text only where no pad fits (none of the measured sizes)
							local rl = c.Ready or c.Leave
							local bt, rt = b.TextSize * scaleOf(b), rl and rl.TextSize * scaleOf(rl) or -1
							T.check(math.abs(bt - rt) < 0.05, vt .. ": (Q6 c) the block's text is Ready / Leave's size (owner 2026-12-17: 16 px like them at 0.8)",
								fmt("block %.1f px, %s %.1f px", bt, rl and rl.Name or "none", rt))
							if T.check(c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) Ready / Start and Leave for the Q5 lines") then
								fullFrame(vt, b, c) -- (stand-in fix round 6, owner Q5)
							end
							-- (stand-in fix round 5, gate 1 code minor 3) the thumb target: Ready / Leave's height where that is
							-- already 44 px or more, else the least 44 px block
							local lr0 = c.Leave and rect(c.Leave)
							local lh = lr0 and (lr0.B - lr0.Y) or 0
							-- (stand-in fix round 6, gate so6 code minor 6) the branch by the screen at the big touch sizes (`big`):
							-- there Ready / Leave must be 44 px or more and the block their height, whatever they measure
							if big or lh >= 44 - 0.01 then
								T.check(lh >= 44 - 0.01 and math.abs((br.B - br.Y) - lh) <= 0.5, vt .. ": (Q6 c) when Ready / Leave are 44 px or more, the block is their height",
									fmt("block %.1f px, Leave %.1f px", br.B - br.Y, lh))
							else
								T.check(br.B - br.Y >= 44 - 0.01 and br.B - br.Y < 45, vt .. ": (Q6 c) Ready / Leave are under 44 px (R18): the block is the least 44 px block",
									fmt("block %.1f px, Leave %.1f px", br.B - br.Y, lh))
							end
							-- (stand-in fix round 5, gate 1 code minor 5) the block sits where Roblox's jump button would be (the row's
							-- free end): Roblox's touch controls are off while the window shows it (W.syncTouch -> MenuController)
							local GS = game:GetService("GuiService")
							T.check(GS.TouchControlsEnabled == false, vt .. ": (Q6 c) Roblox's touch controls (the jump button over the row's free end) are hidden while the window shows the block",
								fmt("TouchControlsEnabled %s", tostring(GS.TouchControlsEnabled)))
							T.check(offTitle ~= nil and sameBox(offTitle, rect(c.Title)) and c.Title.Text == offTitleText, vt .. ": (Q6 c) the title row is the answer-false row (it does not grow; today's words)",
								fmt("false %s '%s' / true %s '%s'", show(offTitle), tostring(offTitleText), show(rect(c.Title)), tostring(c.Title.Text)))
							-- the 500x600 touch window (short, not a phone) is the one measured size where it cannot hold: its Ready /
							-- Leave row is 46 design px (36.8 px, PLAN R18), so a 44 px block makes it 9 design px taller and the team
							-- faces row goes under the fold (the title-row block of round 3 cost the same row); the player's own row is
							-- under the fold there with or without the block. Printed as a finding for the owner (WAVE fix round 4)
							if W == 500 and Hh == 600 then
								T.info(fmt("%s: FINDING (owner Q6, the 500x600 touch window): the box shows %s without the block and %s with it (the 44 px block makes Ready / Leave's 46 px row 9 design px taller)",
									vt, offRows, onRows))
							else
								T.check(onRows == offRows, vt .. ": (Q6 c) the box shows the same rows with the block as without it (none goes under the fold)", fmt("%s -> %s", offRows, onRows))
							end
							T.check(floorRows(c) == offFloors, vt .. ": (Q6 c) the floor list keeps its whole rows", fmt("%d -> %d", offFloors, floorRows(c)))
							local mine = ownRow(c)
							if offOwnIn then
								T.check(mine ~= nil and inside(rect(mine), rect(c.Party)), vt .. ": (Q6 c) the player's own member row is whole in the box, as without the block",
									fmt("%s in %s", show(mine and rect(mine)), show(rect(c.Party))))
							else
								T.info(fmt("%s: the player's own member row is under the box's fold without the block too (%s)", vt, offRows))
							end
						elseif T.check(c.Title ~= nil, vt .. ": (setup) the title") then
							slimRule(vt, b) -- (stand-in fix round 6, owner Q5: the title-row block stays slim)
							local tr = rect(c.Title)
							T.check(math.abs((tr.B - tr.Y) - (br.B - br.Y)) <= 1, vt .. ": the title row is as tall as the block", fmt("title %s, block %s", show(tr), show(br)))
							local forms = view == "party" and { "Party \194\183 Floor 3 \194\183 Flooded Vaults", "Party \194\183 Floor 3" }
								or { "Your party \194\183 Floor 4 \194\183 Frozen Crypt", "Your party \194\183 Floor 4" }
							local okT, howT = whole(c.Title)
							T.check((c.Title.Text == forms[1] or c.Title.Text == forms[2]) and okT, vt .. ": the title is one of the ladder's forms, whole", howT)
							local ink = inkBox(c.Title)
							T.check(ink.R <= drawn(b).X - 6 + 0.5, vt .. ": the title's words end 6 px or more left of the block", fmt("ink %s, block %s", show(ink), show(drawn(b))))
						end
						local okR, howR = rowsWhole(c)
						T.check(okR, vt .. ": every row whose top is in the box is whole in it (the box ends on a whole row)", howR)
						local box = rect(c.Party)
						if T.check(c.Ready ~= nil and c.Leave ~= nil, vt .. ": (setup) Ready / Start and Leave") then
							local rr, lr = rect(c.Ready), rect(c.Leave)
							T.check(inside(rr, box) and inside(lr, box), vt .. ": " .. c.Ready.Name .. " and Leave are whole in the box", fmt("%s, %s in %s", show(rr), show(lr), show(box)))
							if math.min(W, Hh) < 500 or big or (rr.B - rr.Y >= 44 - 0.01 and lr.B - lr.Y >= 44 - 0.01) then
								-- (stand-in fix round 5) a phone, or a touch screen whose dock makes them 44 px (1920x1080, 2560x1440);
								-- (stand-in fix round 6) at those two chosen by the screen (`big`), so the line can fail there
								T.check(rr.B - rr.Y >= 44 - 0.01 and lr.B - lr.Y >= 44 - 0.01, vt .. ": " .. c.Ready.Name .. " and Leave are 44 px or more tall",
									fmt("%.1f, %.1f", rr.B - rr.Y, lr.B - lr.Y))
							else
								-- (PLAN R18) a touch tablet: the Dungeon sizes Ready / Leave by H.isPhone (short side under 500), not
								-- by touch; their height is not this item's, so the line prints it for the report's findings
								T.info(fmt("%s: FINDING (not I6's, PLAN R18): %s and Leave are %.1f, %.1f px tall on a touch screen that is not a phone (H.isPhone sizes them)",
									vt, c.Ready.Name, rr.B - rr.Y, lr.B - lr.Y))
							end
							-- (stand-in fix round 1) no overlap, 4 px of drawn air (round 2: one helper, blockAir)
							blockAir(vt, b, c)
						end
						T.check(inside(box, rect(c.Content)), vt .. ": the box is inside the window's Content", fmt("%s in %s", show(box), show(rect(c.Content))))
						local n0 = prompts()
						Mock.Click(b)
						KC.advance(0.1)
						T.check(n0 >= 0 and prompts() == n0 + 1, vt .. ": a tap prompts once", fmt("%d -> %d", n0, prompts()))
						KC.advance(1)
					else
						-- (I6 phone fix) every touch size shows it now, 568x320 too (the title row no longer grows)
						T.check(false, vt .. ": the block shows (every touch size, 568x320 too: the I6 phone fix)",
							c and fmt("box %s", show(rect(c.Party))) or "no card")
						T.check(c ~= nil and sameBox(offParty, rect(c.Party)) and offTitle ~= nil and c.Title ~= nil and sameBox(offTitle, rect(c.Title)),
							vt .. ": no block: the box and its title row are the answer-false ones", c and fmt("room: box %s, rows %s", show(rect(c.Party)), onRows) or "")
					end
					closeDungeon()
				end
				-- full parties hide both
				sendObby(4, 4, true, true)
				local cf = obbyCard()
				T.check(cf ~= nil and not inviteShown(cf.InviteParty), tag .. ": a full Obby party: no block")
				KC.toClient("PartyState", nil)
				openDungeon("full")
				local df = dungeonCard()
				T.check(df ~= nil and not inviteShown(df.Invite), tag .. ": a full Dungeon party: no block")
				closeDungeon()
			end)
		end
		settle("hc_i6_invite_plank_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_s3_party_row_phone (phone world; lane hc-small3, the owner's answers of 2026-12-22): on every phone (portrait too)
	-- the Dungeon party box's Ready / Start and Leave keep one box whether + Invite shows or not (the row's end kept free as
	-- landscape phones already do; 390x844 portrait keeps the 108.8 px the owner approved), and the READY / countdown line is
	-- whole in the box at every phone size; where the box ended above it (568x320, 640x360, 667x375, 844x390) it sits right
	-- under Ready / Leave, and the team row stays whole wherever it was (844x390, 896x414, 360x640, the portraits)
	------------------------------------------------------------------------------------------------------------------
	local S3_PHONES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 844, 390 }, { 896, 414 }, { 360, 640 }, { 390, 844 },
		{ 375, 667 }, { 414, 896 }, { 430, 932 } }
	-- the box's line moved under Ready / Leave (the base box ends above it there)
	local S3_MOVED = { ["568x320"] = true, ["640x360"] = true, ["667x375"] = true, ["844x390"] = true }
	-- the team row is whole in the box at these sizes on the base: it must stay so
	local S3_TEAM = { ["844x390"] = true, ["896x414"] = true, ["360x640"] = true, ["390x844"] = true, ["414x896"] = true, ["430x932"] = true }
	-- (fix round 1) the title, Ready / Leave and the line fit the box together at these sizes: the title stays (as on the base)
	local S3_TITLE = { ["640x360"] = true, ["667x375"] = true, ["896x414"] = true, ["360x640"] = true, ["375x667"] = true, ["390x844"] = true,
		["414x896"] = true, ["430x932"] = true }
	S.hc_s3_party_row_phone = guarded("hc_s3_party_row_phone", function()
		local DC = client("Controllers/DungeonController")
		if not T.check(DC ~= nil, "s3 row: (setup) DungeonController loads") then
			return
		end
		local function faces(c)
			for _, d in ipairs(c.Rows) do
				if rowLetter(d) == "F" then
					return d
				end
			end
			return nil
		end
		for _, s in ipairs(S3_PHONES) do
			local W, Hh = s[1], s[2]
			local size = fmt("%dx%d", W, Hh)
			at(W, Hh, true, "s3 row", function(tag)
				local boxes = {}
				for _, view in ipairs({ "party", "leader", "full" }) do
					for _, st in ipairs(view == "full" and { "full" } or { "false", "true" }) do
						local vt = tag .. " dungeon:" .. view .. (view == "full" and "" or (" answer " .. st))
						answer({ Can = st ~= "false" })
						openDungeon(view)
						local c = dungeonCard()
						if T.check(c ~= nil and c.Ready ~= nil and c.Leave ~= nil and c.Buttons ~= nil and c.Countdown ~= nil,
							vt .. ": (setup) the party box with Ready / Start, Leave, their row and the READY line") then
							local block = inviteShown(c.Invite)
							T.check(block == (st == "true"), vt .. ": (setup) + Invite " .. (st == "true" and "shows" or "hidden"), tostring(block))
							local rr, lr, box, row, cd = rect(c.Ready), rect(c.Leave), rect(c.Party), rect(c.Buttons), rect(c.Countdown)
							boxes[#boxes + 1] = { vt = vt, view = view, rr = rr, lr = lr }
							T.info(fmt("%s: rows in the box %s; Ready %s, Leave %s", vt, rowsShown(c), show(rr), show(lr)))
							-- T2: the line whole in the box (never under its fold) at every phone size
							T.check(inside(cd, box), vt .. ": (T2) the READY / countdown line '" .. tostring(c.Countdown.Text) .. "' is whole in the party box",
								fmt("line %s, box %s, rows %s", show(cd), show(box), rowsShown(c)))
							if S3_MOVED[size] then
								local gap = cd.Y - row.B
								T.check(gap >= -0.5 and gap <= 6 * scaleOf(c.Party) + 0.5, vt .. ": (T2) ... right under the Ready / Leave row (the box's gap)",
									fmt("row %s, line %s, gap %.1f", show(row), show(cd), gap))
							end
							if S3_TITLE[size] then
								T.check(c.Title ~= nil and inside(rect(c.Title), box), vt .. ": (T2) the party's title is whole in the box too (there is room for it)",
									fmt("%s in %s, rows %s", show(c.Title and rect(c.Title)), show(box), rowsShown(c)))
							end
							if S3_TEAM[size] then
								local f = faces(c)
								T.check(f ~= nil and inside(rect(f), box), vt .. ": (T2) the team row stays whole in the box",
									fmt("%s in %s", show(f and rect(f)), show(box)))
							end
							T.check(inside(rr, box) and inside(lr, box), vt .. ": Ready / Start and Leave whole in the box", fmt("%s, %s in %s", show(rr), show(lr), show(box)))
						end
						closeDungeon()
					end
				end
				-- T1: one box for Ready / Start and for Leave whatever the block does (x and width; the row's end kept free)
				local first = {}
				for _, b in ipairs(boxes) do
					local key = b.view == "leader" and "leader" or "member"
					local f = first[key]
					if not f then
						first[key] = b
					else
						T.check(math.abs(f.rr.X - b.rr.X) <= 0.5 and math.abs(f.rr.R - b.rr.R) <= 0.5 and math.abs(f.lr.X - b.lr.X) <= 0.5 and math.abs(f.lr.R - b.lr.R) <= 0.5,
							b.vt .. ": (T1) Ready / Start and Leave keep the box they have in '" .. f.vt .. "' (the row's end kept free with or without + Invite)",
							fmt("Ready %s vs %s, Leave %s vs %s", show(b.rr), show(f.rr), show(b.lr), show(f.lr)))
					end
					if size == "390x844" then
						T.check(math.abs((b.rr.R - b.rr.X) - 108.8) <= 0.5 and math.abs((b.lr.R - b.lr.X) - 108.8) <= 0.5,
							b.vt .. ": (T1) portrait Ready / Leave keep 108.8 px (the owner's 2026-12-22 answer)",
							fmt("%.1f, %.1f", b.rr.R - b.rr.X, b.lr.R - b.lr.X))
					end
				end
			end)
		end
		settle("hc_s3_party_row_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_s3_party_floor_phone (phone world; hc-small3 fix round 1): a player who reads Ready / Leave can read which floor the
	-- party is on. The window is opened with NO party, as a player does it, on another floor than the party's; then the
	-- party is joined, the leader moves the floor, the phone is turned. After each step: the title with the party's floor is
	-- whole in the box, or the floor rows in view hold the party's own row, whole and picked. (hc_s3_party_row_phone opens
	-- the window when the party exists already, where the list scrolls to its floor, so it cannot see this)
	------------------------------------------------------------------------------------------------------------------
	S.hc_s3_party_floor_phone = guarded("hc_s3_party_floor_phone", function()
		-- how the window names floor `f`: "title", "row", or nil; what is in view
		local function named(c, f)
			local box, win = rect(c.Party), rect(c.Floors)
			local how
			if c.Title and inside(rect(c.Title), box) and tostring(c.Title.Text):find("Floor " .. f .. " ", 1, true) then
				how = "title"
			end
			local seen = {}
			for _, d in ipairs(c.Floors:GetChildren()) do
				local n = d:IsA("GuiObject") and d.Name:match("^Floor(%d+)$")
				if n then
					local r = rect(d)
					if r.Y < win.B - 0.5 and r.B > win.Y + 0.5 then
						seen[#seen + 1] = n .. (d:GetAttribute("Selected") and " picked" or "")
						if not how and tonumber(n) == f and d:GetAttribute("Selected") == true and inside(r, win) then
							how = "row"
						end
					end
				end
			end
			return how, fmt("floor rows in view: %s; title '%s' %s, box %s, rows %s", table.concat(seen, ", "), tostring(c.Title and c.Title.Text),
				show(c.Title and rect(c.Title)), show(box), rowsShown(c))
		end
		local function step(vt, f)
			local c = dungeonCard()
			if T.check(c ~= nil and c.Ready ~= nil and c.Countdown ~= nil and c.Floors ~= nil, vt .. ": (setup) the own party's box") then
				local how, seen = named(c, f)
				T.check(how ~= nil, vt .. ": the party's floor " .. f .. " is named in view (the title, or its own picked floor row)", seen)
				T.check(inside(rect(c.Ready), rect(c.Party)) and inside(rect(c.Countdown), rect(c.Party)), vt .. ": Ready / Leave and the READY line whole in the box", seen)
				T.info(fmt("%s: named by the %s; %s", vt, tostring(how), seen))
			end
			return c
		end
		-- (fix round 4) the party ended (LEAVE, a KICK, the leader left): the list shows the floor SOLO and PARTY start now, `f`
		-- (the party's floor when it is open for this player, else the player's own next one), its row whole and picked. Then
		-- the list is the player's own: the open parties' news leaves a scroll by hand alone
		local function left(vt, f, news)
			local c = dungeonCard()
			if not T.check(c ~= nil and c.Party:FindFirstChild("SoloButton", true) ~= nil and c.Floors ~= nil, vt .. ": (setup) the box with no party") then
				return
			end
			T.check(tostring(c.Title and c.Title.Text):find("Floor " .. f .. " ", 1, true) ~= nil, vt .. ": (setup) SOLO and PARTY start floor " .. f, tostring(c.Title and c.Title.Text))
			local row, win = c.Floors:FindFirstChild("Floor" .. f), rect(c.Floors)
			local _, seen = named(c, f)
			T.check(row ~= nil and row:GetAttribute("Selected") == true and inside(rect(row), win), vt .. ": the floor list shows floor " .. f .. ", the one SOLO and PARTY start", seen)
			c.Floors.CanvasPosition = Vector2.new(0, 12)
			news.Parties[1].Count = 3
			KC.toClient("DungeonState", "Lobby", news)
			KC.advance(0.9)
			c = dungeonCard()
			T.check(c ~= nil and math.abs(c.Floors.CanvasPosition.Y - 12) <= 0.5, vt .. ": ... and the open parties' news leaves a list scrolled by hand there",
				tostring(c and c.Floors.CanvasPosition.Y))
		end
		local function lobbyAt(floor, best)
			local l = dungeonLobby(floor and "party" or "none")
			if floor then
				l.Mine.Floor = floor
			end
			local cleared = {}
			for i = 1, best do
				cleared[i] = true
			end
			l.Record = { Best = best, Cleared = cleared, Runs = best * 3, Clears = best }
			return l
		end
		for _, s in ipairs({ { 568, 320 }, { 640, 360 }, { 667, 375 }, { 780, 360 }, { 812, 375 }, { 844, 390 }, { 874, 402 }, { 896, 414 }, { 320, 568 }, { 390, 844 } }) do
			at(s[1], s[2], true, "s3 floor", function(tag)
				for _, best in ipairs({ 4, 0 }) do -- the player's own next floor: 5, or a new player's 1
					local vt = tag .. (best == 0 and " new player" or " best 4")
					answer({ Can = true })
					KC.toClient("DungeonState", "Lobby", lobbyAt(nil, best))
					KC.advance(0.3)
					KC.toClient("OpenPanel", "Dungeon", {})
					KC.advance(1.5)
					KC.toClient("DungeonState", "Lobby", lobbyAt(3, best))
					KC.advance(0.9)
					step(vt .. ": joined a floor 3 party", 3)
					KC.toClient("DungeonState", "Lobby", lobbyAt(6, best))
					KC.advance(0.9)
					local c = step(vt .. ": the leader moved the party to floor 6", 6)
					-- the list is the player's own again after that: a payload of the same floor never pulls it back
					if c and best == 4 then
						local y0 = 12
						c.Floors.CanvasPosition = Vector2.new(0, y0)
						KC.toClient("DungeonState", "Lobby", lobbyAt(6, best))
						KC.advance(0.9)
						c = dungeonCard()
						T.check(c ~= nil and math.abs(c.Floors.CanvasPosition.Y - y0) <= 0.5, vt .. ": a list scrolled by hand stays there while the floor is the same",
							tostring(c and c.Floors.CanvasPosition.Y))
					end
					-- (fix round 4) out of a party on a floor locked for this player, then out of one on floor 3 (open with best 4)
					KC.toClient("DungeonState", "Lobby", lobbyAt(nil, best))
					KC.advance(0.9)
					left(vt .. ": the floor 6 party left", best + 1, lobbyAt(nil, best))
					KC.toClient("DungeonState", "Lobby", lobbyAt(3, best))
					KC.advance(0.9)
					KC.toClient("DungeonState", "Lobby", lobbyAt(nil, best))
					KC.advance(0.9)
					left(vt .. ": a floor 3 party left", best >= 3 and 3 or best + 1, lobbyAt(nil, best))
					closeDungeon()
				end
			end)
		end
		-- the phone turned with the window open: from an order with the title in the box to one without it
		at(640, 360, true, "s3 floor turned", function(tag)
			answer({ Can = true })
			KC.toClient("DungeonState", "Lobby", lobbyAt(nil, 4))
			KC.advance(0.3)
			KC.toClient("OpenPanel", "Dungeon", {})
			KC.advance(1.5)
			KC.toClient("DungeonState", "Lobby", lobbyAt(3, 4))
			KC.advance(0.9)
			for _, s in ipairs({ { 844, 390 }, { 390, 844 }, { 568, 320 }, { 896, 414 }, { 640, 360 } }) do
				Mock.SetViewport(s[1], s[2])
				KC.advance(1.2)
				step(fmt("%s to %dx%d", tag, s[1], s[2]), 3)
			end
			closeDungeon()
		end)
		settle("hc_s3_party_floor_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_s3_party_keys_phone (phone world; hc-small3 fix round 1): a phone-size screen that is not touch-only. Studio's device
	-- emulator reports touch AND a keyboard (MenuController's note), a small PC window a mouse and a keyboard; + Invite is on
	-- the title row there, so the title never goes under the fold, and Ready / Leave keep one box whatever the block does. A
	-- narrow PC window has no jump button and no block on the row: Ready / Leave fill it, as on the base
	------------------------------------------------------------------------------------------------------------------
	S.hc_s3_party_keys_phone = guarded("hc_s3_party_keys_phone", function()
		local SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 749, 388 }, { 800, 360 }, { 844, 390 }, { 896, 414 }, { 390, 844 } }
		local NARROW = { { 480, 900 }, { 490, 1000 } }
		local function run(kind, touch, sizes, fullRow)
			for _, s in ipairs(sizes) do
				at(s[1], s[2], touch, "s3 keys " .. kind, function(tag)
					UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = touch, true, true
					KC.advance(0.6)
					for _, view in ipairs({ "party", "leader" }) do
						local off
						for _, can in ipairs({ false, true }) do
							local vt = fmt("%s dungeon:%s answer %s", tag, view, tostring(can))
							answer({ Can = can })
							openDungeon(view)
							local c = dungeonCard()
							if T.check(c ~= nil and c.Ready ~= nil and c.Leave ~= nil and c.Title ~= nil and c.Countdown ~= nil, vt .. ": (setup) the own party's box") then
								local box = rect(c.Party)
								local rr, lr = rect(c.Ready), rect(c.Leave)
								local on = inviteShown(c.Invite)
								T.check(on == can, vt .. ": (setup) + Invite " .. (can and "shows" or "hidden"), tostring(on))
								T.check(inside(rect(c.Title), box), vt .. ": the title is whole in the box", fmt("%s in %s, rows %s", show(rect(c.Title)), show(box), rowsShown(c)))
								if can and on then
									T.check(inside(rect(c.Invite), box), vt .. ": + Invite is whole in the box", fmt("%s (in %s) in %s, rows %s", show(rect(c.Invite)), c.Invite.Parent.Name, show(box), rowsShown(c)))
								end
								if fullRow then
									T.check(math.abs(lr.R - rect(c.Countdown).R) <= 0.5, vt .. ": Ready / Leave fill the row (nothing ever takes its end here)",
										fmt("Leave ends %.1f, the rows end %.1f, Ready %.1f wide", lr.R, rect(c.Countdown).R, rr.R - rr.X))
								end
								if off then
									T.check(sameBox(off.rr, rr) and sameBox(off.lr, lr), vt .. ": Ready / Leave keep the box they have without + Invite",
										fmt("Ready %s vs %s, Leave %s vs %s", show(rr), show(off.rr), show(lr), show(off.lr)))
								else
									off = { rr = rr, lr = lr }
								end
								T.info(fmt("%s: rows %s; Ready %s, Leave %s, line in the box %s", vt, rowsShown(c), show(rr), show(lr), tostring(inside(rect(c.Countdown), box))))
							end
							closeDungeon()
						end
					end
				end)
			end
		end
		run("touch + keyboard", true, SIZES, false)
		run("PC window", false, { { 640, 360 }, { 844, 390 } }, false)
		run("narrow PC window", false, NARROW, true)
		settle("hc_s3_party_keys_phone")
	end)

	-- (hc-small3 fix round 4) JOIN / PARTY / READY / START ask the server only with a battle team (TeamFaces.Ensure opens the Pets
	-- window or says so without one), and a scenario before may have left none (client_tb_loss_phone ends with no pets on purpose:
	-- 412 false reds). So the scenarios that press them feed a team of their own and put the profile they found back (as
	-- hc_c14_fuse_confirm and hc_c52_tier_legend do) -> the function that puts it back
	local function s3Team(label)
		local State = client("State")
		local PC = shared("PetCatalog")
		local before = State and State.Get and State.Get() or nil
		local id = PC and PC.Pets and PC.Pets[1] and PC.Pets[1].Id or "cloud_kitty"
		local function team()
			local ok, t = pcall(function()
				return State.ActiveTeam()
			end)
			return ok and type(t) == "table" and #t or -1
		end
		local found = team()
		KC.toClient("ProfileSync", { Tokens = 0, Pets = { [id] = 1 }, Equipped = { id }, Items = {}, PetLevels = { [id] = { Level = 5, Xp = 0 } },
			Teams = { Presets = { { id }, {}, {} }, Active = 1, Slots = 3 } })
		KC.advance(0.3)
		T.check(team() == 1, label .. ": (setup) the player has a battle team, whatever ran before", fmt("%d pets (found %d)", team(), found))
		return function()
			if before then
				KC.toClient("ProfileSync", before)
				KC.advance(0.3)
			end
			T.check(before ~= nil and team() == found, label .. ": (setup) the profile found is put back", fmt("%d pets in the team, found %d", team(), found))
		end
	end

	------------------------------------------------------------------------------------------------------------------
	-- hc_s3_party_scroll_phone (phone world; hc-small3 fix round 2): the only way into a party is a button in the party box,
	-- and on a low phone it sits under the box's fold: the player scrolls the box to it first. The box is then rebuilt as the
	-- party's box, and it must start at its top: Ready / Leave and the READY line whole in it, the party's floor named. Every
	-- step here scrolls as a player does (just far enough to show the button) and clamps the scroll to the new canvas as
	-- Roblox does (the mock does not). The other half: a payload that keeps the same box leaves the player's own scroll alone
	------------------------------------------------------------------------------------------------------------------
	S.hc_s3_party_scroll_phone = guarded("hc_s3_party_scroll_phone", function()
		local putBack = s3Team("s3 scroll")
		local function scrollY(c)
			return c.Party.CanvasPosition.Y
		end
		local function maxScroll(c)
			local box, low = rect(c.Party), 0
			for _, d in ipairs(c.Rows) do
				low = math.max(low, rect(d).B + scrollY(c) - box.Y)
			end
			return math.max(0, low + 8 * scaleOf(c.Party) - (box.B - box.Y))
		end
		local function scrollTo(c, y)
			c.Party.CanvasPosition = Vector2.new(0, math.max(0, math.min(maxScroll(c), y)))
			KC.advance(0.2)
		end
		-- the lobby: role "member" (StormChaser's floor 3 party) / "leader" (the player's own, floor 5) / nil (no party)
		local function lobby(role, cd, leader)
			local l = dungeonLobby("none")
			if role then
				local other = { UserId = leader or 501, Name = "StormChaser", Ready = true, Power = 420 }
				local own = { UserId = lp.UserId, Name = lp.Name, Ready = role == "leader", Power = 310 }
				l.Mine = { Leader = role == "leader" and lp.UserId or other.UserId, Floor = role == "leader" and 5 or 3, Countdown = cd,
					Members = role == "leader" and { own } or { other, own } }
			end
			return l
		end
		local function push(l)
			KC.toClient("DungeonState", "Lobby", l)
			KC.advance(0.9)
			local c = dungeonCard()
			if c then
				scrollTo(c, scrollY(c))
			end
			return c
		end
		local function open()
			KC.toClient("OpenPanel", "Dungeon", { Floor = 5 })
			KC.advance(1.5)
			return dungeonCard()
		end
		-- the own party's box as the player first sees it
		local function atTop(vt, c, floor)
			if not T.check(c ~= nil and c.Ready ~= nil and c.Leave ~= nil and c.Countdown ~= nil and c.Floors ~= nil, vt .. ": (setup) the own party's box") then
				return
			end
			local box = rect(c.Party)
			local what = fmt("scrolled %.1f px; Ready %s, line '%s' %s, title %s, box %s", scrollY(c), show(rect(c.Ready)), tostring(c.Countdown.Text),
				show(rect(c.Countdown)), show(c.Title and rect(c.Title)), show(box))
			T.check(math.abs(scrollY(c)) <= 0.5, vt .. ": the box starts at its top", what)
			T.check(inside(rect(c.Ready), box) and inside(rect(c.Leave), box), vt .. ": Ready / Start and Leave are whole in the box", what)
			T.check(inside(rect(c.Countdown), box), vt .. ": the READY / countdown line is whole in the box", what)
			local row = c.Floors:FindFirstChild("Floor" .. floor)
			local named = c.Title ~= nil and inside(rect(c.Title), box) and tostring(c.Title.Text):find("Floor " .. floor .. " ", 1, true) ~= nil
			T.check(named or (row ~= nil and row:GetAttribute("Selected") == true and inside(rect(row), rect(c.Floors))),
				vt .. ": the party's floor " .. floor .. " is named in view (the title, or its own picked floor row)", what .. ", floor row " .. show(row and rect(row)))
		end
		-- (390x844 shows the whole box: nothing to scroll there) JOIN is under the fold at every one of these on the base (76 to 194 px), PARTY at the low ones
		local SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 780, 360 }, { 844, 390 }, { 852, 393 }, { 874, 402 }, { 896, 414 }, { 360, 640 }, { 390, 844 } }
		local UNDER = { member = { ["568x320"] = true, ["640x360"] = true, ["667x375"] = true, ["780x360"] = true, ["844x390"] = true, ["852x393"] = true, ["896x414"] = true, ["360x640"] = true },
			leader = { ["568x320"] = true, ["640x360"] = true, ["667x375"] = true, ["780x360"] = true } }
		for _, s in ipairs(SIZES) do
			local size = fmt("%dx%d", s[1], s[2])
			at(s[1], s[2], true, "s3 scroll", function(tag)
				for _, role in ipairs({ "member", "leader" }) do
					local vt = tag .. " " .. role
					local floor = role == "leader" and 5 or 3
					answer({ Can = true })
					push(lobby(nil))
					local c = open()
					if c then
						c.Party.CanvasPosition = Vector2.new(0, 0) -- (fixture) a first visit: nothing kept from the case before
						KC.advance(0.2)
					end
					local b = c and c.Party:FindFirstChild(role == "member" and "JoinButton" or "PartyButton", true)
					if T.check(b ~= nil, vt .. ": (setup) the window with no party and its " .. (role == "member" and "JOIN" or "PARTY")) then
						local need = rect(b).B + 6 - rect(c.Party).B
						if UNDER[role][size] then
							T.check(need > 2, vt .. ": (setup) the button is under the box's fold: the player scrolls to it", fmt("%.1f px", need))
						end
						scrollTo(c, need)
						local y0 = scrollY(c)
						-- another party's news with no party of my own: the same box, the player's scroll stays
						local l = lobby(nil)
						l.Parties[1].Count = 3
						c = push(l)
						T.check(c ~= nil and math.abs(scrollY(c) - y0) <= 0.5, vt .. ": the open parties' news leaves the player's scroll alone", fmt("%.1f -> %.1f", y0, c and scrollY(c) or -1))
						b = c and c.Party:FindFirstChild(role == "member" and "JoinButton" or "PartyButton", true)
						local mark, asked = #Mock.RemoteLog, nil
						if b then
							Mock.Click(b)
							KC.advance(0.4)
							for _, e in ipairs(KC.serverCalls("DungeonRequest", mark)) do
								asked = asked or e.args[1]
							end
						end
						T.check(asked == (role == "member" and "Join" or "Create"), vt .. ": (setup) the tap asks the server", tostring(asked))
						T.info(fmt("%s: scrolled %.1f px to the button", vt, y0))
						atTop(vt .. ": after the tap and the server's answer", push(lobby(role)), floor)
						c = push(lobby(role, 22))
						atTop(vt .. ": ... the clock runs", c, floor)
						if c and c.Countdown then
							T.check(tostring(c.Countdown.Text):find("in 2%d") ~= nil,
								vt .. ": ... and the line says so", tostring(c.Countdown.Text))
						end
						-- the same party: the player's own scroll stays
						if c then
							scrollTo(c, 4000)
							local y1 = scrollY(c)
							T.check(y1 > 2 or size == "390x844", vt .. ": (setup) the party's box scrolls by hand", fmt("%.1f px", y1))
							c = push(lobby(role, 15))
							T.check(c ~= nil and math.abs(scrollY(c) - y1) <= 0.5, vt .. ": the same party's news leaves the player's scroll alone", fmt("%.1f -> %.1f", y1, c and scrollY(c) or -1))
						end
						-- another leader's party
						if role == "member" then
							atTop(vt .. ": another leader's party", push(lobby(role, nil, 502)), floor)
							c = dungeonCard()
							if c then
								scrollTo(c, 4000)
							end
						end
						-- no party again
						c = push(lobby(nil))
						T.check(c ~= nil and c.Party:FindFirstChild("SoloButton", true) ~= nil and math.abs(scrollY(c)) <= 0.5, vt .. ": the party left: the box starts at its top",
							fmt("%.1f px", c and scrollY(c) or -1))
						-- closed on a scrolled box, opened again
						if c then
							scrollTo(c, 4000)
							T.check(scrollY(c) > 2 or size == "390x844", vt .. ": (setup) the box scrolls by hand before the window closes", fmt("%.1f px", scrollY(c)))
							local DC = client("Controllers/DungeonController")
							DC.Close()
							KC.advance(0.6)
							c = open()
							T.check(c ~= nil and math.abs(scrollY(c)) <= 0.5, vt .. ": the window opened again: the box starts at its top", fmt("%.1f px", c and scrollY(c) or -1))
						end
					end
					closeDungeon()
				end
			end)
		end
		putBack()
		settle("hc_s3_party_scroll_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_s3_party_second_tap_phone (phone world; hc-small3 fix round 3): the server answers JOIN / PARTY / LEAVE up to a second
	-- after the tap and a phone shows nothing until then, so a second tap is likely; the answer swaps the box under the finger
	-- (LEAVE, + Invite or Edit team lie where PARTY / JOIN was, SOLO / PARTY where LEAVE was). Whatever lies there, the second
	-- tap does nothing: no request, no invite window, the Dungeon window stays. K.BOX_WAIT s after the swap (and K.BOX_QUIET s
	-- after the last ignored tap) the buttons work, and news of the same box never starts a wait. READY / START never wait: no
	-- such tap lands on them
	------------------------------------------------------------------------------------------------------------------
	S.hc_s3_party_second_tap_phone = guarded("hc_s3_party_second_tap_phone", function()
		local putBack = s3Team("s3 second tap")
		local DC = client("Controllers/DungeonController")
		-- (fix round 4) news: Friend (one more member), Floor, Clock, Ready (the player's own), Count (the open party's players)
		local function lobby(role, news)
			local l = dungeonLobby("none")
			news = news or {}
			l.Parties[1].Count = news.Count or l.Parties[1].Count
			if role then
				local own = { UserId = lp.UserId, Name = lp.Name, Ready = role == "leader" or news.Ready == true, Power = 310 }
				l.Mine = { Leader = role == "leader" and lp.UserId or 501, Floor = news.Floor or (role == "leader" and 5 or 3), Countdown = news.Clock,
					Members = role == "leader" and { own } or { { UserId = 501, Name = "StormChaser", Ready = true, Power = 420 }, own } }
				if news.Friend then
					table.insert(l.Mine.Members, { UserId = 502, Name = "CloudyKnight", Ready = false, Power = 188 })
				end
			end
			return l
		end
		local function push(role, news)
			KC.toClient("DungeonState", "Lobby", lobby(role, news))
		end
		-- the button a finger at px, py presses now (a row scrolled out of its list is not there)
		local function under(px, py)
			local c, hit = dungeonCard(), nil
			for _, d in ipairs(c and c.Holder:GetDescendants() or {}) do
				if d:IsA("GuiButton") and shown(d) and d.AbsoluteSize.X > 0 then
					local r = rect(d)
					local there = px >= r.X and px <= r.R and py >= r.Y and py <= r.B
					local clip = d:FindFirstAncestorWhichIsA("ScrollingFrame")
					while there and clip do
						local b = rect(clip)
						there = py >= b.Y and py <= b.B
						clip = clip:FindFirstAncestorWhichIsA("ScrollingFrame")
					end
					hit = there and d or hit
				end
			end
			return hit
		end
		-- what the taps since `mark` did: the requests sent, the invite windows opened, the Dungeon window gone
		local function did(mark, asks)
			local out = {}
			for _, e in ipairs(KC.serverCalls("DungeonRequest", mark)) do
				if e.args[1] ~= "Open" then
					out[#out + 1] = "sent " .. tostring(e.args[1])
				end
			end
			if prompts() ~= asks then
				out[#out + 1] = "the invite window"
			end
			if not DC.IsOpen() then
				out[#out + 1] = "the Dungeon window shut"
			end
			return table.concat(out, ", ")
		end
		local WAY = {
			leader = { From = nil, To = "leader", Button = "PartyButton", Asks = "Create" },
			member = { From = nil, To = "member", Button = "JoinButton", Asks = "Join" },
			left = { From = "member", To = nil, Button = "LeaveButton", Asks = "Leave" },
		}
		-- opens the box, scrolls it just far enough to show the button whole, taps it; the answer 0.1 s later -> the spot (`frac`
		-- of the button's height and `side` of its width, its middle without them)
		local function go(vt, way, frac, side)
			local w = WAY[way]
			answer({ Can = true })
			push(w.From)
			KC.advance(0.5)
			KC.toClient("OpenPanel", "Dungeon", { Floor = 5 })
			KC.advance(1.5)
			local c = dungeonCard()
			local b = c and c.Party:FindFirstChild(w.Button, true)
			if not T.check(b ~= nil, vt .. ": (setup) the box with its " .. w.Button) then
				return nil
			end
			c.Party.CanvasPosition = Vector2.new(0, 0)
			KC.advance(0.2)
			local box, low = rect(c.Party), 0
			for _, d in ipairs(c.Rows) do
				low = math.max(low, rect(d).B - box.Y)
			end
			local far = math.max(0, low + 8 * scaleOf(c.Party) - (box.B - box.Y))
			c.Party.CanvasPosition = Vector2.new(0, math.max(0, math.min(far, rect(b).B + 6 - box.B)))
			KC.advance(0.2)
			local r = rect(b)
			local mark = #Mock.RemoteLog
			Mock.Click(b)
			KC.advance(0.1)
			local d = did(mark, prompts())
			T.check(d == "sent " .. w.Asks, vt .. ": (setup) the first tap asks the server", d)
			push(w.To)
			return r.X + (r.R - r.X) * (side or 0.5), r.Y + (r.B - r.Y) * (frac or 0.5)
		end
		-- (setup) what lay under the second tap in f2824a27's box: the case is about these, so they must still be there
		local OVER = { ["640x360 leader"] = "LeaveButton", ["667x375 leader"] = "LeaveButton", ["800x360 leader"] = "LeaveButton", ["812x375 leader"] = "LeaveButton",
			["640x360 member"] = "InviteButton", ["800x360 member"] = "InviteButton", ["844x390 member"] = "EditTeam", ["568x320 leader"] = "LeaveButton", ["568x320 member"] = "InviteButton",
			["874x402 member"] = "EditTeam", ["390x844 left"] = "PartyButton", ["1280x720 PC leader"] = "LeaveButton" }
		local SIZES = { { 568, 320 }, { 640, 360 }, { 667, 375 }, { 740, 360 }, { 780, 360 }, { 800, 360 }, { 812, 375 }, { 844, 390 }, { 874, 402 }, { 896, 414 },
			{ 360, 640 }, { 390, 844 }, { 414, 896 }, { 1280, 720, true } }
		-- (fix round 4) taps the player MEANS, on the new box's own buttons wherever they lie (JOIN lies under no second tap at these
		-- sizes); one phone of each layout and the PC
		local MEANT = { ["640x360"] = true, ["844x390"] = true, ["390x844"] = true, ["1280x720 PC"] = true }
		local ASK = { LeaveButton = "sent Leave", InviteButton = "the invite window", SoloButton = "sent Solo", PartyButton = "sent Create", JoinButton = "sent Join" }
		local function press(name)
			local c = dungeonCard()
			local b = c and (c.Party:FindFirstChild(name, true) or c.Floors:FindFirstChild(name))
			local mark, asks = #Mock.RemoteLog, prompts()
			if not b then
				return "no " .. name
			end
			Mock.Click(b)
			KC.advance(0.02)
			return did(mark, asks)
		end
		local function meant(vt, way)
			local names = way == "leader" and { "LeaveButton", "InviteButton", "EditTeam", "Floor4" } or way == "member" and { "LeaveButton", "InviteButton", "EditTeam" }
				or { "SoloButton", "PartyButton", "JoinButton", "EditTeam" }
			local main = way == "left" and "JoinButton" or "LeaveButton"
			-- 1. each button that waits, pressed 0.3 s after the box changed, does nothing; 0.55 s after the last press it works
			if go(vt, way) then
				KC.advance(0.3)
				for _, name in ipairs(names) do
					local d = press(name)
					T.check(d == "", vt .. ": " .. name .. " itself pressed 0.3 s after the answer does nothing", d)
				end
				KC.advance(0.55)
				local d = press(main)
				T.check(d == ASK[main], vt .. ": ... and 0.55 s after the last press " .. main .. " works", d)
			end
			closeAll()
			closeDungeon()
			-- 2. the wait ends for good 1.5 s after the box changed: a player who keeps pressing gets through (before: never)
			for _, gap in ipairs({ 0.25, 0.45 }) do
				if go(vt, way) then
					local t0, n, at0, d = Mock.Clock.now, 0, nil, ""
					KC.advance(0.2)
					while d == "" and Mock.Clock.now - t0 < 4 do
						n = n + 1
						at0 = Mock.Clock.now - t0
						d = press(main)
						KC.advance(gap - 0.02)
					end
					local how = fmt("press %d, %.2f s after the answer: '%s'", n, at0 or -1, d)
					T.check(d == ASK[main] and at0 <= 1.5 + gap + 0.03, fmt("%s: %s pressed every %.2f s works at the first press later than 1.5 s after the answer", vt, main, gap), how)
					T.check(at0 >= 1.5 - 0.02, fmt("%s: ... and every press before that is ignored", vt), how)
					T.info(fmt("*%s: %s pressed every %.2f s: %s", vt, main, gap, how))
				end
				closeAll()
				closeDungeon()
			end
			-- 3. news of the same box starts no wait: a friend joins, the floor moves, the clock starts ..., and a press 0.05 s later works
			if go(vt, way) then
				local w = WAY[way]
				KC.advance(1.6)
				for _, news in ipairs(way == "left" and { { "a friend's party fills up", { Count = 3 } }, { "a player leaves it", { Count = 1 } } }
					or { { "a friend joins", { Friend = true } }, { "the floor moves", { Friend = true, Floor = 4 } }, { "the clock starts", { Friend = true, Floor = 4, Clock = 24 } },
						{ "the player's READY", { Friend = true, Floor = 4, Clock = 24, Ready = true } }, { "the friend leaves and the clock stops", { Floor = 4 } } }) do
					push(w.To, news[2])
					KC.advance(0.05)
					local d = press(main)
					T.check(d == ASK[main], vt .. ": " .. news[1] .. ": " .. main .. " 0.05 s later acts at once", d)
					KC.advance(1)
				end
			end
			closeAll()
			closeDungeon()
		end
		for _, s in ipairs(SIZES) do
			local size = fmt("%dx%d", s[1], s[2]) .. (s[3] and " PC" or "")
			at(s[1], s[2], not s[3], "s3 second tap", function(tag)
				for _, way in ipairs({ "leader", "member", "left" }) do
					local vt = tag .. " " .. way
					local seen = {}
					-- one more tap, tap[1] s after the answer, at tap[2] of the button's height, tap[3] of its width
					for _, tap in ipairs({ { 0.05, 0.5 }, { 0.3, 0.5 }, { 0.6, 0.5 }, { 0.3, 0.15 }, { 0.3, 0.85 }, { 0.3, 0.5, 0.08 }, { 0.3, 0.5, 0.92 },
						{ 0.3, 0.15, 0.08 }, { 0.3, 0.85, 0.08 } }) do
						local wait = tap[1]
						local px, py = go(vt, way, tap[2], tap[3])
						if px then
							KC.advance(wait)
							local mark, asks, h = #Mock.RemoteLog, prompts(), under(px, py)
							seen[#seen + 1] = h and h.Name or "nothing"
							if h then
								Mock.Click(h)
							end
							KC.advance(0.2)
							local d = did(mark, asks)
							T.check(d == "", fmt("%s: a second tap %.2f s after the answer (on %s) does nothing", vt, wait, seen[#seen]), d)
						end
						closeAll()
						closeDungeon()
					end
					if OVER[size .. " " .. way] then
						T.check(table.concat(seen, " "):find(OVER[size .. " " .. way], 1, true) ~= nil, vt .. ": (setup) the new box has " .. OVER[size .. " " .. way] .. " under the finger", table.concat(seen, " / "))
					end
					-- a finger that keeps tapping, one every 0.25 s: every ignored tap starts the wait again
					local px, py = go(vt, way)
					if px then
						local mark, asks = #Mock.RemoteLog, prompts()
						for _ = 1, 5 do
							KC.advance(0.25)
							local h = under(px, py)
							if h then
								Mock.Click(h)
							end
						end
						KC.advance(0.1)
						local d = did(mark, asks)
						T.check(d == "", vt .. ": five more taps, one every 0.25 s, do nothing", d)
						-- the finger stops (0.55 s after the last tap), the same box's news arrives, and the buttons work at once
						if d == "" then
							KC.advance(0.42)
							push(WAY[way].To)
							KC.advance(0.03)
							local c = dungeonCard()
							local want = way == "leader" and "LeaveButton" or way == "member" and "InviteButton" or "PartyButton"
							local b = c and c.Party:FindFirstChild(want, true)
							mark, asks = #Mock.RemoteLog, prompts()
							if T.check(b ~= nil, vt .. ": (setup) the box's " .. want) then
								Mock.Click(b)
								KC.advance(0.1)
								d = did(mark, asks)
								T.check(d == (way == "leader" and "sent Leave" or way == "member" and "the invite window" or "sent Create"), vt .. ": ... then a tap on " .. want .. " works", d)
							end
							c = dungeonCard()
							b = c and c.Party:FindFirstChild("EditTeam", true)
							if T.check(b ~= nil, vt .. ": (setup) the box's Edit team") then
								Mock.Click(b)
								KC.advance(0.3)
								T.check(not DC.IsOpen(), vt .. ": ... and so does Edit team (the Pets window opens)")
							end
						end
					end
					closeAll()
					closeDungeon()
					-- READY / START do not wait: no second tap lands on them (the taps above), and a quick READY after JOIN is meant
					if way ~= "left" and go(vt, way) then
						KC.advance(0.1)
						local c = dungeonCard()
						local mark, asks = #Mock.RemoteLog, prompts()
						T.check(c ~= nil and c.Ready ~= nil, vt .. ": (setup) the box's READY / START")
						if c and c.Ready then
							Mock.Click(c.Ready)
						end
						KC.advance(0.1)
						local d = did(mark, asks)
						T.check(d == (way == "leader" and "sent Start" or "sent Ready"), vt .. ": READY / START work 0.1 s after the answer", d)
					end
					closeAll()
					closeDungeon()
					-- a tap at an easy pace (0.8 s after the answer) is not ignored
					if go(vt, way) then
						KC.advance(0.8)
						local c = dungeonCard()
						local b = c and c.Party:FindFirstChild(way == "leader" and "LeaveButton" or way == "member" and "InviteButton" or "PartyButton", true)
						local mark, asks = #Mock.RemoteLog, prompts()
						if b then
							Mock.Click(b)
						end
						KC.advance(0.1)
						local d = did(mark, asks)
						T.check(d == (way == "leader" and "sent Leave" or way == "member" and "the invite window" or "sent Create"), vt .. ": 0.8 s after the answer the box's buttons work", d)
					end
					closeAll()
					closeDungeon()
					T.info(fmt("*%s%s: under the second tap: %s", vt, s[3] and " PC" or "", table.concat(seen, " / ")))
					if MEANT[size] then
						meant(vt, way)
					end
				end
			end)
		end
		putBack()
		settle("hc_s3_party_second_tap_phone")
	end)

	------------------------------------------------------------------------------------------------------------------
	-- hc_i6_hidden_same / hc_i6_hidden_same_phone ("same as base")
	------------------------------------------------------------------------------------------------------------------
	-- one line per box: view, size, name, x, y, w, h (0.1 px, relative to the card), text, text size
	local function boxLine(lines, prefix, name, obj, origin)
		if not obj then
			lines[#lines + 1] = fmt("%s %s missing", prefix, name)
			return
		end
		local p, s = obj.AbsolutePosition, obj.AbsoluteSize
		local text = (obj:IsA("TextLabel") or obj:IsA("TextButton")) and fmt(" %q %d", tostring(obj.Text), obj.TextSize) or ""
		lines[#lines + 1] = fmt("%s %s %s %.1f,%.1f,%.1f,%.1f%s", prefix, name, shown(obj) and "on" or "off", p.X - origin.X, p.Y - origin.Y, s.X, s.Y, text)
	end
	local function obbyLines(lines, prefix)
		local c = obbyCard()
		if not c then
			lines[#lines + 1] = prefix .. " no panel"
			return
		end
		local o = c.Root.AbsolutePosition
		boxLine(lines, prefix, "Panel", c.Root, o)
		for _, n in ipairs({ "Icon", "Title", "LeaveParty", "Status", "Count", "Players", "Level", "ChangeLevel" }) do
			boxLine(lines, prefix, n, c[n], o)
		end
		lines[#lines + 1] = fmt("%s InviteParty %s", prefix, inviteShown(c.InviteParty) and "shown" or "none")
	end
	local function dungeonLines(lines, prefix)
		local c = dungeonCard()
		if not c then
			lines[#lines + 1] = prefix .. " no window"
			return
		end
		local o = c.Holder.AbsolutePosition
		boxLine(lines, prefix, "Holder", c.Holder, o)
		boxLine(lines, prefix, "Content", c.Content, o)
		boxLine(lines, prefix, "Floors", c.Floors, o)
		boxLine(lines, prefix, "Party", c.Party, o)
		for _, d in ipairs(c.Rows) do
			boxLine(lines, prefix, "row:" .. rowLetter(d) .. ":" .. d.Name, d, o)
		end
		lines[#lines + 1] = fmt("%s InviteButton %s", prefix, inviteShown(c.Invite) and "shown" or "none")
	end
	local function hiddenSame(name, record, sizes, touch)
		local lines = {}
		local hook = hasHook()
		T.info(fmt("%s: %s", name, hook and "the HUD's hook exists: each state is asked for" or "no hook (the base): the cards are read as they are"))
		for _, s in ipairs(sizes) do
			at(s[1], s[2], touch, name, function(tag)
				local size = fmt("%dx%d", s[1], s[2])
				for _, st in ipairs({ { "false", { Can = false } }, { "error", { Fail = true } }, { "full", { Can = true } } }) do
					answer(st[2])
					if st[1] == "full" then
						sendObby(4, 4, true, true)
						obbyLines(lines, st[1] .. " obby:full " .. size)
					else
						sendObby(2, 4, false)
						obbyLines(lines, st[1] .. " obby:member " .. size)
						if st[1] == "false" then
							sendObby(2, 4, true)
							obbyLines(lines, st[1] .. " obby:leader " .. size)
						end
					end
					KC.toClient("PartyState", nil)
					KC.advance(0.4)
					local views = st[1] == "full" and { "full" } or (st[1] == "false" and { "party", "leader" } or { "party" })
					for _, v in ipairs(views) do
						openDungeon(v)
						dungeonLines(lines, st[1] .. " dungeon:" .. v .. " " .. size)
						closeDungeon()
					end
					local I = inv()
					if type(I) == "table" then
						I.Fail = false
					end
				end
			end)
		end
		T.check(#lines >= #sizes * 8, name .. ": (setup) every case wrote its lines", tostring(#lines))
		if recordMode() then
			local ok, how = writeScratch(record, lines)
			T.check(false, name .. ": " .. (ok and ("recorded to " .. how .. ", not compared") or how), fmt("%d lines", #lines))
			settle(name)
			return
		end
		local want = readLines(record)
		if T.check(want ~= nil and #want > 0, name .. ": (same as base) the base record " .. record .. " exists", "taken by record mode (the header says on which head), never by a check") then
			local ok, how = sameLines(want, lines)
			-- (hc-small3) which record lines are not the base's: 56 own-party lines of the Dungeon window in the phone record (T1 / T2)
			local whose = record == RECORD_PHONE and "the record: e0e040b0's lines, but the Dungeon own-party lines lane hc-small3 moved at 568x320, 640x360, 844x390 (row order) and 390x844 (Ready / Leave width): 56 lines, red on e0e040b0"
				or "the e0e040b0 record (green there by design)"
			T.check(ok, name .. ": same as base: with the answer false, an error and a full party, both cards' boxes and texts equal " .. whose, how)
			-- (the pin can fail) a copy of the record with one number moved 3 px
			local copy, moved = {}, false
			for i, line in ipairs(want) do
				local a, x, b = line:match("^(.- on )(%-?%d+%.%d)(,.*)$")
				if a and not moved then
					copy[i] = a .. fmt("%.1f", tonumber(x) + 3) .. b
					moved = true
				else
					copy[i] = line
				end
			end
			T.check(moved and not (sameLines(copy, want)), name .. ": (the pin can fail) a copy of the record with one box moved 3 px reads as different")
		end
		settle(name)
	end
	S.hc_i6_hidden_same = guarded("hc_i6_hidden_same", function()
		hiddenSame("hc_i6_hidden_same", RECORD_PC, { { 1920, 1080 }, { 1280, 720 } }, false)
	end)
	S.hc_i6_hidden_same_phone = guarded("hc_i6_hidden_same_phone", function()
		hiddenSame("hc_i6_hidden_same_phone", RECORD_PHONE, { { 844, 390 }, { 896, 414 }, { 640, 360 }, { 568, 320 }, { 390, 844 }, { 360, 640 } }, true)
	end)

	c3Scenarios(S, { at = at, rect = rect, show = show, shown = shown, overlap = overlap, inside = inside, grow = grow, scaleOf = scaleOf,
		whole = whole, realW = realW, inkBox = inkBox, drawn = drawn, faceOf = faceOf, isGreen = isGreen, greens = greens, client = client,
		shared = shared, pg = pg, closeAll = closeAll, measureReal = measureReal, openDungeon = openDungeon, closeDungeon = closeDungeon,
		dungeonCard = dungeonCard, capsOf = capsOf })
	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
