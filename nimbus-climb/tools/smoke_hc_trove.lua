-- smoke_hc_trove.lua: the held-calls lane `hc-trove` (C43, beside wave 1c; .superpowers/held-calls/PLAN.md, lane hc-trove;
-- owner decision 4: no group yet, the chest stays on "Coming soon" and ONE number turns it on the day there is a group).
-- The switch already exists in src (Config.Trove.GroupId, read by TroveService on every call, by LobbyBuilder when the lobby
-- is built, and by the client only through the server's TroveState), so these checks build nothing: they PROVE the switch
-- is that one number. They are green on the lane's base by design: the second named exception to "red on the base"
-- (PLAN.md section 1, rule 4); the lane's evidence also shows each one turning red on a scratch copy of src with the
-- switch broken (evidence\hc-trove\mutants_red.log; the pre-read fix round's three more: mutants_fixround.log).
-- Both worlds (ARGS.context picks the half), registered on the lane's own hc(...) line in tools/smoke.py:
--   hc_c43_soon_shipped         (server, booted) as shipped: Config.Trove.GroupId is 0 in the loaded Config AND in the
--                               Config source text (the shipped number, not a value a test left behind); the player joins
--                               under the SHIPPED Store switch (SmokeCommon.StoreShipped: the harness boots every scenario
--                               with the Store on) in Studio, so StoreService itself decides StorePreview = false (no
--                               "Preview" row as shipped, not even for Studio or a dev account) and TroveService.State
--                               answers "Soon" (Preview false) with GroupId 0; the booted lobby's Join sign reads "Group
--                               rewards coming soon!" (JoinSoon) with no JoinTitle and no JoinReward, and no pink FREE GIFT
--                               board stands beside the chest (owner decision 64); the chest's prompt
--                               opens the panel with the Group row "Soon"; a TroveRequest("Joined") (the account IS in the
--                               group by the double) makes no IsInGroupAsync call and pays nothing (Cash, Tokens, the ask).
--                               (If the Store ever ships on, the StorePreview line goes red beside smoke_store_switch's
--                               pin, by design: Studio would then show the Preview row.) README.md "The Sky Trove" gives
--                               the switch-on steps in the plan's order (set Config.Trove.GroupId, rebuild, publish, then
--                               one live test straight away) and promises no test "before players see it": a publish
--                               reaches players at once (README "Publishing an update"). README.md is read from the
--                               folder smoke.py runs in, the repo root (smoke_p2_final.lua's readFile)
--   hc_c43_one_number           (server, booted) with nothing changed but Config.Trove.GroupId = 777 (set and restored
--                               inside the check; at the start the loaded Config.Trove equals the block Config.lua ships,
--                               evaluated from the source text field by field, so the only change is the check's own
--                               GroupId; at the end it equals that block again, so the builds, joins and pay under 777
--                               changed no field of it): State "Open" with GroupId 777 and the reward 2,000 Cash + 200
--                               Tokens; a lobby BUILT under 777 inside the check
--                               (a second LobbyBuilder.Build() beside the booted lobby, which is set aside and put back:
--                               the sign is written at build time, so toggling the number on a lobby built under 0 cannot
--                               change it) carries JoinTitle "JOIN THE GROUP!" exactly (the source string "Join the
--                               group!" as the Title role draws it, in capitals; smoke_lobby_shop_world.lua's pin) over
--                               JoinReward "2,000 Cash + 200 Tokens" and no JoinSoon, and has the FREE GIFT board; the prompt opens the Group row "Open";
--                               a verified join (one IsInGroupAsync call, asked with 777) pays exactly 2,000 Cash and 200
--                               Tokens once and sets the ask; a second request, a second server (a second DataService copy
--                               that loads the saved record and a second TroveService copy driven on it) and a rejoin pay
--                               nothing more and make no call; back at 0, a fresh build reads "Group rewards coming soon!"
--                               again and State is "Soon" again
--   hc_c43_soon_shipped_client  (client) the shipped client Config.Trove.GroupId is 0; the server's "Soon" state (GroupId 0)
--                               renders the Group row "Coming soon" with no button shown, and Join asks Roblox nothing
--   hc_c43_one_number_client    (client) the row follows the server's state only: the "Open" state with GroupId 777 shows
--                               the green "Join" (enabled) while the client's own Config copy still says 0; Join clicked
--                               while that copy says 0 runs PromptJoinAsync(777) once and sends TroveRequest("Joined")
--                               once (so the client neither reads nor gates on its own copy); clicked again with the copy
--                               at 555, it asks 777 again and sends "Joined" once more; "Done" = "Done", disabled; back to
--                               "Soon" = "Coming soon", no button
-- Plain Lua 5.1 syntax only.

local T = SmokeCommon.T
local guarded = SmokeCommon.guarded

local SOON_SIGN = "Group rewards coming soon!"
local JOIN_SIGN = "Join the group!"
local JOIN_SIGN_SHOWN = "JOIN THE GROUP!" -- JOIN_SIGN as the Title role draws it (Theme.CapsRoles), exactly
local REWARD_SIGN = "2,000 Cash + 200 Tokens"
local SOON_ROW = "Coming soon"
local ON_ID = 777

----------------------------------------------------------------------------------------------------
-- server world
----------------------------------------------------------------------------------------------------
local function serverScenarios()
	local S = {}
	local K = _G.K

	local function req(path)
		local inst = K.moduleInstance(path)
		if not inst then
			return nil
		end
		local ok, m = pcall(require, inst)
		return (ok and type(m) == "table") and m or nil
	end
	local function DS()
		return K.mod("DataService")
	end
	local function TS()
		return req("server/Services/TroveService")
	end
	local userSeq = 0
	local function newUserId()
		userSeq = userSeq + 1
		return 986300 + userSeq
	end
	local function join(prefix, uid)
		local p = Mock.AddPlayer(prefix .. tostring(uid % 1000), uid)
		K.advance(1.2)
		return p
	end
	local function leave(p)
		if p and p.Parent then
			Mock.RemovePlayer(p)
		end
		K.advance(0.8)
	end
	local function loaded(p)
		return K.waitFor(function()
			return DS().GetProfile(p) ~= nil and not DS().IsProvisional(p)
		end, 10)
	end
	local function remote(name)
		return K.remoteFolder()[name]
	end
	local function shop()
		return K.W.lobbyInfo and K.W.lobbyInfo.Shop
	end
	local function trovePrompt()
		local s = shop()
		local part = s and s.ItemShop and s.ItemShop.PromptPart
		return part and part:FindFirstChildOfClass("ProximityPrompt")
	end
	local function near(p)
		local r = K.root(p)
		if r then
			r.CFrame = CFrame.new(shop().ItemShop.Center + Vector3.new(0, 3, -6))
		end
	end
	local function groupAsk(st)
		return st and type(st.Asks) == "table" and st.Asks[1] or nil
	end
	local function lastState(p, mark)
		local e = K.lastRemote("TroveState", p.UserId, mark)
		local st = e and e.args[1]
		return type(st) == "table" and st or nil
	end
	-- the three labels of the Join sign under one SkyTrove model ({ JoinTitle, JoinReward, JoinSoon } = TextLabel | nil)
	local function joinSign(model)
		local bb = model and model:FindFirstChild("JoinBillboard", true)
		local out = { Board = bb }
		for _, d in ipairs(bb and bb:GetDescendants() or {}) do
			if d:IsA("TextLabel") and (d.Name == "JoinTitle" or d.Name == "JoinReward" or d.Name == "JoinSoon") then
				out[d.Name] = d
			end
		end
		return out
	end
	-- the pink FREE GIFT board beside the chest (Model Sign), built only with a group
	local function giftBoard(info)
		local model = info and info.Shop and info.Shop.ItemShop and info.Shop.ItemShop.Model
		return model and model:FindFirstChild("Sign")
	end
	local function textOf(label)
		return label and tostring(label.Text) or "(none)"
	end
	-- the "Coming soon" sign: one JoinSoon line, nothing else
	local function checkSoonSign(label, model)
		local sg = joinSign(model)
		T.check(sg.Board ~= nil and sg.Board:IsA("BillboardGui"), label .. ": the chest carries its JoinBillboard")
		T.check(sg.JoinSoon ~= nil and sg.JoinSoon.Text == SOON_SIGN, label .. ": the Join sign reads '" .. SOON_SIGN .. "'", textOf(sg.JoinSoon))
		T.check(sg.JoinTitle == nil and sg.JoinReward == nil, label .. ": ...with no JoinTitle and no JoinReward (no kid is asked to join a group that does not exist)",
			textOf(sg.JoinTitle) .. " / " .. textOf(sg.JoinReward))
	end
	-- a second LobbyBuilder.Build() beside the booted lobby (set aside, put back; the smoke_lobby_shop_world.lua rebuild shape):
	-- the number is read where the sign is written, so the sign is only proven by a build made under that number
	local function rebuild(label, inspect)
		local LB = req("server/Services/LobbyBuilder")
		local live = workspace:FindFirstChild("NimbusLobby")
		if not T.check(LB ~= nil and type(LB.Build) == "function" and live ~= nil, label .. ": (precondition) LobbyBuilder and the booted lobby") then
			return
		end
		local MK = LB._Meadow and LB._Meadow.K
		local savedStats, savedLast = MK and MK.Stats, MK and MK.Last
		live.Name = "NimbusLobby_HcTroveKeep"
		local okBuild, info = pcall(LB.Build)
		local okInspect, errInspect = true, nil
		if okBuild and type(info) == "table" and typeof(info.Folder) == "Instance" then
			okInspect, errInspect = pcall(inspect, info)
		end
		if type(info) == "table" and typeof(info.Folder) == "Instance" then
			info.Folder:Destroy()
		end
		if MK then
			MK.Stats, MK.Last = savedStats, savedLast
		end
		live.Name = "NimbusLobby"
		T.check(okBuild and type(info) == "table" and info.Folder ~= nil, label .. ": LobbyBuilder.Build() ran", tostring(info))
		T.check(okInspect, label .. ": the sign checks ran", tostring(errInspect))
	end
	-- a second, independent copy of a server module (its own module state; the smoke_trove.lua secondServer shape):
	-- release() destroys the clone and drops the PlayerRemoving / remote hooks it added
	local function secondCopy(path, name)
		local inst = K.moduleInstance(path)
		if not inst then
			return nil
		end
		local sigs = { game:GetService("Players").PlayerRemoving }
		for _, rn in ipairs({ "RequestProfile", "SettingsSet", "TroveRequest" }) do
			local r = K.remoteFolder():FindFirstChild(rn)
			if r then
				sigs[#sigs + 1] = r.OnServerEvent
			end
		end
		local marks = {}
		for i, sig in ipairs(sigs) do
			local conns = type(sig) == "table" and rawget(sig, "_conns") or nil
			marks[i] = { conns = conns, n = conns and #conns or 0 }
		end
		local clone = inst:Clone()
		clone.Name = name
		clone.Parent = inst.Parent
		local ok, module = pcall(require, clone)
		local function release()
			clone:Destroy()
			for _, m in ipairs(marks) do
				if m.conns then
					for i = #m.conns, m.n + 1, -1 do
						local c = m.conns[i]
						if type(c) == "table" and c.Disconnect then
							c:Disconnect()
						end
					end
				end
			end
		end
		if not ok or type(module) ~= "table" then
			release()
			return nil, tostring(module)
		end
		return module, release
	end
	-- the Config.Trove block of src/shared/Config.lua as written: the source text of the booted Config module (the
	-- shipped values, not what a test or a service left behind in the loaded table)
	local function troveBlock()
		local inst = K.moduleInstance("shared/Config")
		local src = ""
		pcall(function()
			src = inst and inst.Source or ""
		end)
		return src:match("Config%.Trove%s*=%s*(%b{})")
	end
	-- that block evaluated as a table literal (numbers, strings and tables only; an empty environment)
	local function shippedTrove()
		local block = troveBlock()
		if not block then
			return nil, "no Config.Trove block in the source text"
		end
		local fn, err = (loadstring or load)("return " .. block, "=Config.Trove(source)")
		if not fn then
			return nil, tostring(err)
		end
		if setfenv then
			setfenv(fn, {})
		end
		local ok, t = pcall(fn)
		if not ok or type(t) ~= "table" then
			return nil, tostring(t)
		end
		return t
	end
	-- Config.Trove's fields other than GroupId, flattened ("Asks.1.Reward.Cash=2000" ...), to prove nothing else moved
	local function flatten(t, prefix, out)
		local keys = {}
		for k in pairs(t) do
			keys[#keys + 1] = k
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		for _, k in ipairs(keys) do
			local v = t[k]
			local key = prefix .. tostring(k)
			if type(v) == "table" then
				flatten(v, key .. ".", out)
			elseif key ~= "GroupId" then
				out[#out + 1] = key .. "=" .. tostring(v)
			end
		end
		return out
	end
	-- one section of README.md (its heading line up to the next heading), read the way smoke_p2_final.lua's readFile
	-- reads it: from the folder smoke.py runs in (the repo root); nil + why when it cannot
	local function readmeSection(heading)
		local here = (debug.getinfo(1, "S").source or ""):match("^=(.*)smoke_hc_trove%.lua$") or ""
		local text
		for _, path in ipairs({ "README.md", here .. "../README.md", "../README.md" }) do
			local fh = io.open(path, "r")
			if fh then
				text = fh:read("*a")
				fh:close()
				break
			end
		end
		if not text then
			return nil, "README.md not found from the working directory (run tools/smoke.py from the repo root)"
		end
		local s = text:find("\n" .. heading .. "\r?\n")
		if not s then
			return nil, "README.md has no '" .. heading .. "' heading"
		end
		local body = text:sub(s + 1)
		local e = body:find("\n#", 2, true)
		return e and body:sub(1, e) or body
	end

	S.hc_c43_soon_shipped = guarded("hc_c43_soon_shipped", function()
		if not K.needBoot() then
			return
		end
		local Config = K.config()
		-- the shipped number: the loaded Config and the Config source text
		T.eq(Config.Trove and Config.Trove.GroupId, 0, "c43 soon: the loaded Config.Trove.GroupId is 0 (no group yet)")
		local block = troveBlock()
		local shipped = block and block:match("\n%s*GroupId%s*=%s*([^,\n]+),")
		T.check(block ~= nil and shipped == "0", "c43 soon: src/shared/Config.lua ships Config.Trove.GroupId = 0", tostring(shipped))
		-- the owner's switch-on line (PLAN lane hc-trove: "set, rebuild, publish, then one live test"): in that order, the
		-- test straight after the publish, and no test promised "before players see it" (a publish reaches players at once:
		-- README "Publishing an update", Publish then Migrate to Latest Update)
		local sec, whySec = readmeSection("### The Sky Trove")
		-- (one space for every run of white space: the README wraps at 120 columns, and is CRLF in a Windows checkout)
		local flat = sec and (sec:gsub("%s+", " "))
		local line = flat and flat:match("To switch it on:(.-)The sign is written")
		local function at(s)
			return line and line:find(s, 1, true)
		end
		local steps = { "`Config.Trove.GroupId`", "rebuild", "publish", "live test straight away" }
		local inOrder = line ~= nil
		for i, s in ipairs(steps) do
			inOrder = inOrder and at(s) ~= nil and (i == 1 or at(steps[i - 1]) < at(s))
		end
		T.check(inOrder and not at("before players"),
			"c43 soon: README 'The Sky Trove' says how to switch it on in order (set Config.Trove.GroupId, rebuild, publish, then one live test straight away) and promises no test before players see it",
			line or tostring(whySec))
		-- the state
		local svc = TS()
		if not T.check(svc ~= nil and type(svc.State) == "function" and trovePrompt() ~= nil, "c43 soon: (precondition) TroveService and the chest's prompt") then
			return
		end
		-- the shipped Store switch for this player's whole visit, in Studio: the harness turns the Store on for every
		-- scenario (smoke_common.lua), and StoreService decides StorePreview at the join (setPreview: Store on and Studio or
		-- a dev account), so only a join under the shipped switch shows what the owner's Studio check sees
		local savedStore, savedStudio = Config.Store and Config.Store.Enabled, Mock.Options.Studio
		if not T.check(type(SmokeCommon.StoreShipped) == "boolean" and type(Config.Store) == "table",
			"c43 soon: (precondition) the harness kept the shipped Store switch", tostring(SmokeCommon.StoreShipped)) then
			return
		end
		Config.Store.Enabled = SmokeCommon.StoreShipped
		Mock.Options.Studio = true
		local p
		local ok, err = pcall(function()
			p = join("HcTroveSoon", newUserId())
			T.check(loaded(p), "c43 soon: (precondition) the profile loads")
			T.eq(p:GetAttribute(Config.Attr.StorePreview), false,
				"c43 soon: with the shipped Store switch StoreService sets StorePreview = false, in Studio too (no Preview row as shipped)")
			local st = svc.State(p)
			T.check(st.GroupId == 0 and st.Preview == false and groupAsk(st) and groupAsk(st).State == "Soon",
				"c43 soon: TroveService.State answers Soon (not Preview) with GroupId 0",
				tostring(st.GroupId) .. " / " .. tostring(st.Preview) .. " / " .. tostring(groupAsk(st) and groupAsk(st).State))
			-- the world sign of the booted lobby (built under the shipped 0)
			checkSoonSign("c43 soon (booted lobby)", shop().ItemShop.Model)
			T.check(giftBoard(K.W.lobbyInfo) == nil, "c43 soon (booted lobby): no FREE GIFT board beside a chest that gives no gift yet (owner decision 64)")
			-- the prompt opens the panel with the Group row Soon
			near(p)
			local mark = K.logSize()
			Mock.Trigger(trovePrompt(), p)
			K.advance(0.1)
			local open = K.lastRemote("OpenPanel", p.UserId, mark)
			local sent = lastState(p, mark)
			T.check(open ~= nil and open.args[1] == "Trove" and groupAsk(sent) ~= nil and groupAsk(sent).State == "Soon" and sent.GroupId == 0 and sent.Preview == false,
				"c43 soon: the chest's prompt opens the panel with the Group row Soon", tostring(open and open.args[1]) .. " / " .. tostring(groupAsk(sent) and groupAsk(sent).State))
			-- a Joined pays nothing, even for an account that is in a group
			local calls = 0
			p.IsInGroupAsync = function()
				calls = calls + 1
				return true
			end
			local cash, tokens = DS().GetCash(p), DS().GetTokens(p)
			K.advance(1.2)
			mark = K.logSize()
			Mock.FromClient(remote("TroveRequest"), p, "Joined")
			K.advance(0.5)
			local trove = DS().GetTrove(p) or {}
			T.check(calls == 0 and DS().GetCash(p) == cash and DS().GetTokens(p) == tokens and trove.Group ~= true,
				"c43 soon: TroveRequest('Joined') makes no IsInGroupAsync call and pays nothing",
				string.format("calls %d, cash %+d, tokens %+d, ask %s", calls, DS().GetCash(p) - cash, DS().GetTokens(p) - tokens, tostring(trove.Group)))
			T.eq(groupAsk(lastState(p, mark)) and groupAsk(lastState(p, mark)).State, "Soon", "c43 soon: ...and answers the Soon state")
		end)
		if p then
			p.IsInGroupAsync = nil
			leave(p)
		end
		Config.Store.Enabled, Mock.Options.Studio = savedStore, savedStudio
		T.check(ok, "c43 soon: the scenario body ran", tostring(err))
	end)

	S.hc_c43_one_number = guarded("hc_c43_one_number", function()
		if not K.needBoot() then
			return
		end
		local Config = K.config()
		local svc = TS()
		if not T.check(svc ~= nil and type(svc.State) == "function" and trovePrompt() ~= nil, "c43 one number: (precondition) TroveService and the chest's prompt") then
			return
		end
		-- the start: the loaded Config.Trove is the block Config.lua ships, field by field (a field left changed by boot
		-- or by an earlier scenario turns this red), so the one change below is the check's own GroupId
		local shippedT, whyT = shippedTrove()
		if not T.check(shippedT ~= nil, "c43 one number: (precondition) the Config.Trove block of Config.lua evaluates", tostring(whyT)) then
			return
		end
		local shippedFlat = table.concat(flatten(shippedT, "", {}), "; ")
		T.eq(table.concat(flatten(Config.Trove, "", {}), "; "), shippedFlat,
			"c43 one number: at the start the loaded Config.Trove equals the block Config.lua ships, every field but GroupId")
		T.check(Config.Trove.GroupId == 0 and shippedT.GroupId == 0, "c43 one number: ...and GroupId is the shipped 0 in both",
			tostring(Config.Trove.GroupId) .. " / " .. tostring(shippedT.GroupId))
		local old = Config.Trove.GroupId
		Config.Trove.GroupId = ON_ID
		local ok, err = pcall(function()
			local uid = newUserId()
			local p = join("HcTroveOn", uid)
			T.check(loaded(p), "c43 one number: (precondition) the profile loads")
			-- the Store switch is beside the point here: the harness's Store-on preview flag is cleared by hand (the shipped
			-- switch's own path is hc_c43_soon_shipped's)
			p:SetAttribute(Config.Attr.StorePreview, nil)
			local st = svc.State(p)
			local a = groupAsk(st)
			T.check(st.GroupId == ON_ID and a and a.State == "Open" and a.Reward and a.Reward.Cash == 2000 and a.Reward.Tokens == 200,
				"c43 one number: with GroupId 777 State answers Open, GroupId 777, the reward 2,000 Cash + 200 Tokens",
				tostring(st.GroupId) .. " / " .. tostring(a and a.State))
			-- the world sign of a lobby built under 777
			rebuild("c43 one number (lobby built under 777)", function(info)
				local sg = joinSign(info.Shop and info.Shop.ItemShop and info.Shop.ItemShop.Model)
				T.check(sg.JoinTitle ~= nil and sg.JoinTitle.Text == JOIN_SIGN_SHOWN,
					"c43 one number: the built Join sign's JoinTitle reads '" .. JOIN_SIGN_SHOWN .. "' exactly (the source string '" .. JOIN_SIGN .. "' in the Title role's capitals)",
					textOf(sg.JoinTitle))
				T.check(sg.JoinReward ~= nil and sg.JoinReward.Text == REWARD_SIGN, "c43 one number: ...over JoinReward '" .. REWARD_SIGN .. "'", textOf(sg.JoinReward))
				T.check(sg.JoinSoon == nil, "c43 one number: ...and no JoinSoon line", textOf(sg.JoinSoon))
				T.check(giftBoard(info) ~= nil, "c43 one number: ...and the FREE GIFT board stands beside the chest (owner decision 64)")
			end)
			-- the prompt opens the Group row Open
			near(p)
			local mark = K.logSize()
			Mock.Trigger(trovePrompt(), p)
			K.advance(0.1)
			local sent = lastState(p, mark)
			T.check(groupAsk(sent) ~= nil and groupAsk(sent).State == "Open" and sent.GroupId == ON_ID, "c43 one number: the chest's prompt opens the Group row Open with GroupId 777",
				tostring(groupAsk(sent) and groupAsk(sent).State))
			-- a verified join pays once
			local calls, asked = 0, {}
			local function double(_, gid)
				calls = calls + 1
				asked[#asked + 1] = tostring(gid)
				return gid == ON_ID
			end
			p.IsInGroupAsync = double
			local cash0, tokens0 = DS().GetCash(p), DS().GetTokens(p)
			K.advance(1.2)
			mark = K.logSize()
			Mock.FromClient(remote("TroveRequest"), p, "Joined")
			K.advance(0.5)
			local trove = DS().GetTrove(p) or {}
			T.check(calls == 1 and asked[1] == tostring(ON_ID) and DS().GetCash(p) == cash0 + 2000 and DS().GetTokens(p) == tokens0 + 200 and trove.Group == true,
				"c43 one number: a verified join = one IsInGroupAsync(777) call, exactly +2,000 Cash and +200 Tokens, the ask set",
				string.format("calls %d (%s), cash %+d, tokens %+d, ask %s", calls, table.concat(asked, ","), DS().GetCash(p) - cash0, DS().GetTokens(p) - tokens0, tostring(trove.Group)))
			T.eq(groupAsk(lastState(p, mark)) and groupAsk(lastState(p, mark)).State, "Done", "c43 one number: ...and TroveState says Done")
			-- a second request
			K.advance(1.2)
			Mock.FromClient(remote("TroveRequest"), p, "Joined")
			K.advance(0.5)
			T.check(calls == 1 and DS().GetCash(p) == cash0 + 2000 and DS().GetTokens(p) == tokens0 + 200, "c43 one number: a second request pays nothing and makes no call",
				string.format("calls %d, cash %+d", calls, DS().GetCash(p) - cash0))
			T.eq(DS().Save(p), true, "c43 one number: (precondition) server A saves the grant")
			-- a second server: its own DataService copy loads the saved record, its own TroveService copy is asked
			local B, releaseB = secondCopy("server/Services/DataService", "DataServiceHcTroveB")
			local TB, releaseTB = secondCopy("server/Services/TroveService", "TroveServiceHcTroveB")
			if T.check(B ~= nil and TB ~= nil and type(TB._S) == "table" and type(TB.Joined) == "function", "c43 one number: (precondition) server B's DataService and TroveService copies load") then
				local okB, errB = pcall(function()
					B.Load(p)
					T.check(K.waitFor(function()
						return B.GetProfile(p) ~= nil and not B.IsProvisional(p)
					end, 10), "c43 one number: (precondition) server B loads the saved record")
					TB._S.DS = B
					local bCash, bTokens = B.GetCash(p), B.GetTokens(p)
					local okJ, why = TB.Joined(p)
					T.check(okJ == false and why == "Done" and calls == 1 and B.GetCash(p) == bCash and B.GetTokens(p) == bTokens and (B.GetTrove(p) or {}).Group == true,
						"c43 one number: server B pays nothing more and makes no call (the saved ask answers Done)",
						string.format("%s / %s, calls %d, B cash %+d, tokens %+d", tostring(okJ), tostring(why), calls, B.GetCash(p) - bCash, B.GetTokens(p) - bTokens))
				end)
				T.check(okB, "c43 one number: server B ran", tostring(errB))
			end
			if releaseTB then
				releaseTB()
			end
			if releaseB then
				releaseB()
			end
			-- a rejoin (a new visit on this server)
			p.IsInGroupAsync = nil
			leave(p)
			local p2 = join("HcTroveOn", uid)
			T.check(loaded(p2), "c43 one number: (precondition) the rejoin loads")
			p2:SetAttribute(Config.Attr.StorePreview, nil)
			p2.IsInGroupAsync = double
			local cash2, tokens2 = DS().GetCash(p2), DS().GetTokens(p2)
			T.check(cash2 >= cash0 + 2000 and tokens2 >= tokens0 + 200, "c43 one number: (precondition) the rejoin's save holds the grant", string.format("cash %d, tokens %d", cash2, tokens2))
			mark = K.logSize()
			Mock.FromClient(remote("TroveRequest"), p2, "Joined")
			K.advance(0.5)
			T.check(calls == 1 and DS().GetCash(p2) == cash2 and DS().GetTokens(p2) == tokens2, "c43 one number: a rejoin pays nothing more and makes no call",
				string.format("calls %d, cash %+d, tokens %+d", calls, DS().GetCash(p2) - cash2, DS().GetTokens(p2) - tokens2))
			T.eq(groupAsk(svc.State(p2)) and groupAsk(svc.State(p2)).State, "Done", "c43 one number: ...State answers Done for the rejoin")
			p2.IsInGroupAsync = nil
			leave(p2)
		end)
		Config.Trove.GroupId = old
		T.check(ok, "c43 one number: the scenario body ran", tostring(err))
		-- back at 0: a fresh build is "Coming soon" again and the state Soon again
		T.eq(Config.Trove.GroupId, 0, "c43 one number: (restored) GroupId is 0 again")
		rebuild("c43 one number (lobby built back at 0)", function(info)
			checkSoonSign("c43 one number (lobby built back at 0)", info.Shop and info.Shop.ItemShop and info.Shop.ItemShop.Model)
			T.check(giftBoard(info) == nil, "c43 one number (lobby built back at 0): no FREE GIFT board")
		end)
		local p3 = join("HcTroveOff", newUserId())
		loaded(p3)
		p3:SetAttribute(Config.Attr.StorePreview, nil)
		T.eq(groupAsk(svc.State(p3)) and groupAsk(svc.State(p3)).State, "Soon", "c43 one number: back at 0 State answers Soon again")
		leave(p3)
		-- the end: the builds, the joins and the pay under 777 (and back at 0) changed no field of Config.Trove
		T.eq(table.concat(flatten(Config.Trove, "", {}), "; "), shippedFlat,
			"c43 one number: at the end Config.Trove still equals the shipped block, every field but GroupId (the switch-on path changed nothing in it)")
	end)

	return S
end

----------------------------------------------------------------------------------------------------
-- client world
----------------------------------------------------------------------------------------------------
local function clientScenarios()
	local S = {}
	local KC = _G.KC
	local Players = game:GetService("Players")

	local function moduleAt(top, rest)
		local inst = Mock.GetPath(ROOTS[top] .. "/" .. rest)
		if not inst then
			return nil
		end
		local ok, result = pcall(require, inst)
		return ok and type(result) == "table" and result or nil
	end
	local function find(root, name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d.Name == name then
				return d
			end
		end
		return nil
	end
	local function shownButtons(root)
		local out = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("TextButton") and KC.isShown(d) then
				out[#out + 1] = d
			end
		end
		return out
	end
	local function disabled(b)
		return b:GetAttribute("Disabled") == true or b.Active == false
	end
	local function stateOf(groupState, gid)
		return { GroupId = gid, Preview = false, Asks = { { Id = "Group", State = groupState, Reward = { Cash = 2000, Tokens = 200 } }, { Id = "Like" } } }
	end
	-- opens the panel at 1280x720 and hands back (panel, restore)
	local function openPanel(Config, label)
		local old = { Mock.Viewport.X, Mock.Viewport.Y }
		Mock.SetViewport(1280, 720)
		Players.LocalPlayer:SetAttribute(Config.Attr.InMatch, false)
		Players.LocalPlayer:SetAttribute(Config.Attr.InBattle, nil)
		KC.advance(0.3)
		KC.toClient("OpenPanel", "Trove")
		KC.toClient("TroveState", stateOf("Soon", 0))
		KC.advance(0.4)
		local gui = KC.gui():FindFirstChild("NimbusTrove")
		local panel = gui and gui:FindFirstChild("TrovePanel")
		local function restore()
			local TC = moduleAt("client", "Controllers/TroveController")
			if TC and TC.Close then
				pcall(TC.Close)
			end
			Mock.SetViewport(old[1], old[2])
			KC.advance(0.5)
		end
		if not T.check(panel ~= nil and KC.isShown(panel), label .. ": (precondition) OpenPanel('Trove') shows the panel") then
			restore()
			return nil
		end
		return panel, restore
	end
	local function promptDouble()
		local GroupS = game:GetService("GroupService")
		local asked = {}
		GroupS.PromptJoinAsync = function(_, gid)
			asked[#asked + 1] = gid
			return Enum.GroupMembershipStatus.Joined
		end
		return asked, function()
			GroupS.PromptJoinAsync = nil
		end
	end

	S.hc_c43_soon_shipped_client = guarded("hc_c43_soon_shipped_client", function()
		local Config = KC.env()
		T.eq(Config.Trove and Config.Trove.GroupId, 0, "c43 soon client: the client's shipped Config.Trove.GroupId is 0")
		local TC = moduleAt("client", "Controllers/TroveController")
		if not T.check(type(TC) == "table" and type(TC._Join) == "function", "c43 soon client: (precondition) TroveController loads") then
			return
		end
		local panel, restore = openPanel(Config, "c43 soon client")
		if not panel then
			return
		end
		local row = find(panel, "Row_Group")
		local label = find(row, "Label")
		T.check(label ~= nil and label.Text == SOON_ROW, "c43 soon client: the Group row reads '" .. SOON_ROW .. "'", label and label.Text)
		local shown = shownButtons(row)
		T.eq(#shown, 0, "c43 soon client: ...with no button shown")
		local asked, undo = promptDouble()
		local mark = #Mock.RemoteLog
		pcall(TC._Join)
		KC.advance(0.3)
		T.check(#asked == 0 and #KC.serverCalls("TroveRequest", mark) == 0, "c43 soon client: Join asks Roblox nothing and sends nothing", tostring(#asked))
		undo()
		restore()
		KC.flushErrors("hc_c43_soon_shipped_client")
	end)

	S.hc_c43_one_number_client = guarded("hc_c43_one_number_client", function()
		local Config = KC.env()
		local panel, restore = openPanel(Config, "c43 one number client")
		if not panel then
			return
		end
		local oldGid = Config.Trove.GroupId
		local asked, undo = promptDouble()
		local ok, err = pcall(function()
			-- the server's Open state with its id; the client's own Config copy is not the switch
			KC.toClient("TroveState", stateOf("Open", ON_ID))
			KC.advance(0.2)
			local row = find(panel, "Row_Group")
			local join = find(panel, "JoinButton")
			T.check(join ~= nil and KC.isShown(join) and join.Text == "Join" and not disabled(join), "c43 one number client: the server's Open state (GroupId 777) shows Join, enabled, while the client's Config says 0",
				join and (join.Text .. " shown " .. tostring(KC.isShown(join))))
			local label = find(row, "Label")
			T.check(label ~= nil and label.Text ~= SOON_ROW, "c43 one number client: ...and the row no longer reads '" .. SOON_ROW .. "'", label and label.Text)
			-- Join clicked while the client's own copy still says 0: a client that read its copy (asks 0) or gated on it
			-- (asks nothing) turns this red
			T.eq(Config.Trove.GroupId, 0, "c43 one number client: (precondition) the client's own Config copy says 0 at the first Join")
			local mark = #Mock.RemoteLog
			Mock.Click(join)
			KC.advance(0.3)
			local calls = KC.serverCalls("TroveRequest", mark)
			T.check(#asked == 1 and asked[1] == ON_ID, "c43 one number client: Join, clicked while the client's own copy says 0, runs PromptJoinAsync once with the server's id 777",
				tostring(#asked) .. " / " .. tostring(asked[1]))
			T.check(#calls == 1 and calls[1].args[1] == "Joined", "c43 one number client: ...and Joined sends TroveRequest('Joined') once", tostring(#calls))
			-- again with the copy at a different number (555): still the server's 777
			Config.Trove.GroupId = 555
			join = find(panel, "JoinButton")
			mark = #Mock.RemoteLog
			if join then
				Mock.Click(join)
			end
			KC.advance(0.3)
			calls = KC.serverCalls("TroveRequest", mark)
			T.check(#asked == 2 and asked[2] == ON_ID, "c43 one number client: Join clicked again with the client's copy at 555 asks 777 again (the copy is not read)",
				tostring(#asked) .. " / " .. tostring(asked[2]))
			T.check(#calls == 1 and calls[1].args[1] == "Joined", "c43 one number client: ...and sends TroveRequest('Joined') once more", tostring(#calls))
			Config.Trove.GroupId = oldGid
			KC.toClient("TroveState", stateOf("Done", ON_ID))
			KC.advance(0.2)
			join = find(panel, "JoinButton")
			T.check(join ~= nil and join.Text == "Done" and disabled(join), "c43 one number client: Done = Done, disabled", join and join.Text)
			-- the switch back off
			KC.toClient("TroveState", stateOf("Soon", 0))
			KC.advance(0.2)
			label = find(row, "Label")
			T.check(label ~= nil and label.Text == SOON_ROW and #shownButtons(row) == 0, "c43 one number client: back to Soon = '" .. SOON_ROW .. "', no button", label and label.Text)
		end)
		Config.Trove.GroupId = oldGid
		undo()
		T.check(ok, "c43 one number client: the scenario body ran", tostring(err))
		restore()
		KC.flushErrors("hc_c43_one_number_client")
	end)

	return S
end

if (ARGS and ARGS.context or "server") == "server" then
	return serverScenarios()
end
return clientScenarios()
