-- dump_gui.lua: boots the client world (Main.client.lua) inside the Roblox mock at a given screen size, drives
-- it into a scenario with the same fake server events the smoke tests use (tools/smoke_client*.lua), then walks
-- PlayerGui and dumps every VISIBLE GuiObject as JSON, so tools/render_gui.py can draw the 2D UI offline.
--
-- It runs under lupa with tools/robloxmock.lua, booted like tools/smoke.py boots a client world (render_gui.py
-- does that: Mock.Configure + Mock.Boot("client") + src/ mounted where default.project.json says). Globals:
--   Mock          the booted mock
--   ROOTS         src directory name -> instance path ("client" -> "StarterPlayer/StarterPlayerScripts/Client", ...)
--   DUMP          { scenario = "lobby", width = 1920, height = 1080, touch = false, out = "file.json" | nil }, or for
--                 tools/smoke_polish_guitool.lua { walk = true (walk the PlayerGui as it is now: no boot, no scenario),
--                 gallery = true (add the widget gallery first), probe = true (also test the text-measure hook and put
--                 the mock's own measure back), keep = true (leave the gallery in PlayerGui) }
--   GUI_MEASURE   optional function(fontName, text) -> advance width in em (render_gui.py passes its real font
--                 metrics; the mock's own text measure, a flat 0.5 em per character, is then replaced so
--                 AutomaticSize / TextBounds see the same text widths the renderer draws)
-- The chunk returns the JSON text, a one-line summary and the dump as a Lua table (and writes DUMP.out when given).
--
-- Scenarios (after the boot the title card is left to fade, a profile is synced and the player owns tokens):
--   gallery               no game UI: one cell per feature the renderer draws, with known values (renderer check)
--   pckeys                (hc-pc) no game UI: the PC round keys' shared piece (UI/RoundKey in a PC's cells, UI/KeyTag) at the
--                         screen's own step: the corner ring's eight keys, the walking menu's keys, every cap
--   signkit               (kit B, U2) no game UI: every shared/SignKit part (window, planks at rest / hover / pressed, notice,
--                         block row, ropes, a hanging board, the Credits gable beside the flat awning) and every
--                         shared/PixelIcon at 18, 27 and 36 px
--   lobby[:gift|:fold]    the idle lobby HUD (gift: U9-4 look review, the daily payload in, the Gifts block's PlayBar; fold:
--                         Pitch 2 item 04 B, the menu column folded with a tile's badge on: the tab's red "!" block);
--                         lobby:hint[:<scenario>[:<a>]] the menu's side hint, after that scenario (held-calls C11:
--                         lobby:hint:menu:Index, the hint beside a docked window)
--   worldui[:npc|:prompt|:altar|:gates|:hits|:places|:places2|:poster|:guide|:guideahead|:guidenear|:guidetilt|:guidehere]  (Pitch 2 items 04 B /
--                         13 A) the
--                         world parts
--                         built by their real builders, mirrored into the ScreenGui WorldMirror at their on-screen pixel size: NPC
--                         signs, prompt planks, the altar's hanging header, THE GATES face, the damage totals and pops,
--                         the place boards (places: every gate's hanging board and the To the Plaza tag; poster: the Altar poster),
--                         the travel guide's arrow, dot trail and sign (sketched from the default camera); see the
--                         [kitb-p2-world] block
--   title                 right after joining (the title card is still up)
--   match[:hit|:full|:<1-4>] in a match: match panel, team chips, a damaged HP bar, a partly drained stamina bar
--                         (":hit" = a quarter second after a hit, damage feedback included; ":full" = the panel's worst
--                         case: SAINT, four players with 20-character names, one fallen)
--   countdown             the pre-match countdown inside the match panel
--   party[:leader]        the portal party panel with its countdown (":leader" = you lead a full party of four long
--                         names, EXTREME picked)
--   results               the victory results card
--   menu:<Window>[:<Tab>[:<Action>[:<Key>]]] Index / Stats through the OpenPanel remote
--                         (Tab = window tab, or the Index group, e.g. menu:Index:Mythic; Action / Key are passed along;
--                         with an Action or Key the Phase 4 care profile below is synced first; the Shop left the menu in
--                         lobby-shop Task 22: shop[:<tab>])
--   pets[:phone|:pick|:sheet|:busy|:<key>]  team balance: the Pets window (PetsController) with the care profile; phone = at
--                         844x390, pick = pick mode on slot 2, sheet = at 844x390 with a pet's sheet open, busy = the fighter
--                         and a helper gardening, the other helper training (the longest busy line), <key> = on that pet
--   loss[:ring|:dungeon|:phone]  team balance: LossScreen after a lost run; phone = at 844x390
--   home[:coins]          Phase 4: the Home window with the care profile (Prestige 1, the Garden with 4 places, plants,
--                         the Food Machine, the Training Place) and the plot attributes CollectorCash / IncomePerSecond /
--                         GardenSlots / CoinPiles; ":coins" = a migrated home (LegacySlots 6, LegacyPrices) with a big
--                         pile of coins waiting
--   feed                  Phase 4 (CareController): the Food Machine list (garden pets first, leftovers, a pet ready to
--                         EVOLVE, a level-100 pet, the machine footer)
--   garden[:<slot>]       the garden picker for place <slot> (default 3: an empty place)
--   train[:<key>]         the Training Place window (default: the pet that is training, with its timer and Stop);
--                         train:mats = gui-redo Task 8's mats row (see the [gui-redo] block)
--   daily[:locked|:play|:week]  gui-redo Tasks 9-10: the Gifts window (see the [gui-redo] block); week (kit-b U9-4) =
--                         a paid Day 7 claim caught mid-celebration (the banner and the kit confetti)
--   trove[:done|:preview|:soon] (kit-b U9-4) the Sky Trove panel (TroveController) opened by the chest's prompt, its Group
--                         row open (Join); done = claimed (Done), preview = the Studio preview (GroupId 0), soon = the
--                         group ask not open yet ("Coming soon"; playtest 2026-11-28 C62)
--   gems[:store]          lobby-shop Task 15: the drawn cut gem at every size, piles, chips, the HUD coin; store = the Shop's
--                         Gems tab with the gem pack piles ([lobby-shop] block)
--   shop[:<tab>]          lobby-shop Tasks 21/22: the one Shop window (ShopController) on Eggs (default) / Gems / Packs /
--                         Passes / Boosts, every item created, live prices answered; shop:restricted = the Eggs tab for an
--                         account where paid random items are restricted; store[:<tab>] the same through the
--                         StoreController forwarder ([lobby-shop] block)
--   titles[:<studs>]      lobby-shop Task 19: the three title tags (rainbow TOP 10, gold TOP 100 with a VIP's crown, CREATOR
--                         with its own crown mark and no VIP crown) and a bare VIP crown over sketched characters seen from
--                         <studs> away (default 14), a name stand-in at the anchor; a narrow screen stacks them two by two
--                         ([lobby-shop] block)
--   eggs[:simple]         lobby-shop Tasks 20 / 26: the seven painted GUI eggs (EggArt) at 30 / 64 / 104 px, 160 px Full
--                         with their VFX and 380 px Full; eggs:simple = the small forms the Shop and the strip use (Simple
--                         28 / 34 / 40, the strip's lean Medium in a cell with its rarity ring, Medium 104) and a Halves
--                         pair ([lobby-shop] block)
--   hatch[:<view>]        lobby-shop Task 20: the egg stage core (EggStage, plain visuals) stepped to one moment: strip,
--                         strip3, crack, reveal (default), reveal3, secret ([lobby-shop] block); Task 27: hatch:<rarity>@<s>
--                         = a forced x1 pull of that rarity at <s> seconds (e.g. hatch:epic@3.9)
--   hatch3[:<s>]          lobby-shop Task 27: a Storm x3 (Rare, Legendary, then Common or Epic) at <s> seconds (default 7.3)
--                         (egg-cards, spec 16.18) hatch:<view>[:pics][:3d] / hatch3:<s>[:pics][:3d]: "pics" stubs the egg_card
--                         ids (the strip cards draw blender/textures/eggs/*.png), "3d" stubs Egg3D's MeshLibrary (the hero
--                         eggs take the 3D path; the renderer draws each egg frame from its card picture, labelled)
--   lobbyboard[:2|:3]     lobby-shop Task 24: the lobby board's SurfaceGui (LeaderboardController) with ten fake rows on page
--                         1 Trophies (default), 2 Pets found or 3 Ring best, mirrored flat: fitted to the screen and as it
--                         looks from 20 studs ([lobby-shop] block)
--   evolve                the EVOLVE confirm over the Pets window
--   ring[:<view>]         Phase 4 (ArenaController's Champion Ring window): OpenPanel("Ring") with a ring record
--                         (Best 24); view new (no record yet) | record (default)
--   petcards              the floating pet cards (PetController's own followers + one sample of every PetCard mode and FightPlate kind)
--                         mirrored flat into the ScreenGui WorldMirror
--   tutorial[:<step>]     the tutorial side panel at step n (default 1); tutorial:<step>:open|fold:<window> then opens a
--                         window over it (ring, dungeon, feed, garden, train, trove, fusion, gifts, shop, pets, settings,
--                         run = the dungeon run's chip in the chest room, index = the Index window: held-calls C11)
--   npc[:<n>]             the NPC dialog of NPC n (default 1); the NPCs are built by the real NpcService
--   dev                   the owner-only DEV panel (NC_Dev attribute), when DevController exists
--   toasts                four side toasts (info / good / bad / token)
--   raidclosed[:<dare|page|gate>[:<starter|mid|high|max>[:<seconds left>]]]  the raid closed for me after a win (0 = open)
--   arena[:<view>[:<arg>]]  Phase 3 UI with a battle profile (team, trophies, trials 1-6 cleared): view team (default)
--                         | team4 (Prestige 1) | newteam | trials[:<level>] | duels | raid | leaders | side (the duel
--                         invite card, the queue and the Double Rewards countdown, no window)
--   battle[:<mode>[:<phase>]]  the Phase 5 battle HUD (BattleController) fed by a real BattleSim stepped at 10 Hz (the
--                         [owner: battleclient] block): mode fighter (default: a Champion Ring round) | raid | dungeon |
--                         duel | spectate | ring, phase fight (default) | ready (a full energy bar, a buff and a swap
--                         cooling) | result (the won card) | lost (the defeat card) | cleared (dungeon: the room cleared)
--                         | full (raid: every top-card pill); the ring's phases end in the round number (default 8):
--                         fight<n> | next<n> | result<n> | record<n>. (playtest 2026-11-28 C62: the Phase 3 trial phases
--                         retreat / overtime are gone with BattleSim 10.5; "trial" renders the dungeon fight)
--   portal[:<Id>[:<n>[:<studs>]]]  no game HUD: the real LobbyBuilder + PortalService with n players (default 1) on
--                         the ONE obby pad (Id 'Obby' = lobby.Portals.Obby, or a level id: Easy .. Saint picks that
--                         party level; Phase 5 6.3); its world GUIs mirrored flat into the ScreenGui
--                         WorldMirror: the pixel billboard at its own size, the eye-level countdown face at the
--                         size it has on this screen from <studs> away (default 36, a friend outside the lock
--                         walls) over a sketch of the swirl, and the face's canvas at 1:1
--   homepads[:<tier>[:signs[:<page>]]]  no game HUD: the world signs of a Phase 2 home (real LobbyBuilder + HomeBuilder +
--                         TycoonCatalog) built half way to house tier <tier> (default 2): the stations' FarmSign /
--                         BowlSign / MachineSign (pixel billboards at their own size) and the "FREE HOME" signpost of a
--                         free plot (from 30 studs and at canvas size), mirrored flat into the ScreenGui WorldMirror
--                         (signs: a closed garden bed's board, the lobby egg shelf's RarityStrip and the home portal's
--                         PortalName tag in place of the claim post; page n: the sheet's n-th screenful, a row that would
--                         run past the screen's foot starts the next page, the log says "page n of m"). (The name is the
--                         old one: the buy pads and their signs are gone, owner decisions 74 / 75)
--
-- Every dumped node: absolute screen position/size (top bar inset included), cumulative UIScale, ZIndex, Rotation,
-- clipping, background colour/transparency, legacy border, UICorner radius in px, UIStrokes (colour, thickness in
-- px, transparency, ApplyStrokeMode, position, UIGradient), UIGradient, UIPadding, the text properties (font name,
-- size in screen px, TextScaled + UITextSizeConstraint, wrapping, alignment, colours, stroke, truncation, typewriter)
-- and image / viewport placeholders. kit-b U6: a text node also carries its Theme role (attribute FontRole) as text.role. Rotation, TextScaled and ScrollingFrame clipping are left to the renderer.
-- Plain Lua 5.1 syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local ARGS = DUMP or {}
local MEASURE = GUI_MEASURE
local fmt = string.format
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

local notes = {}
-- (egg-cards, spec 16.18) stubbed asset ids a scene maps to local PNGs (repo paths): "rbxassetid://<id>" -> an image the
-- renderer draws for that ImageLabel; "viewport:<egg key>" -> the picture tools/render_gui.py draws in an Egg3D
-- ViewportFrame of that key as a labelled stand-in (the GUI renderer has no 3D). Written into the dump as localImages
local LOCAL_IMAGES = {}

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
local function fail(msg)
	error("dump_gui: " .. tostring(msg), 0)
end

local function note(msg)
	notes[#notes + 1] = tostring(msg)
end

-- plain-text split ("a:b::c" -> { "a", "b", "", "c" })
local function split(text, sep)
	local out = {}
	local pos = 1
	while true do
		local a, b = text:find(sep, pos, true)
		if not a then
			out[#out + 1] = text:sub(pos)
			return out
		end
		out[#out + 1] = text:sub(pos, a - 1)
		pos = b + 1
	end
end

local function moduleInstance(key)
	local top, rest = key:match("^(%w+)/(.+)$")
	local rootPath = top and ROOTS[top]
	if not rootPath then
		return nil
	end
	local inst = Mock.GetPath(rootPath)
	for part in rest:gmatch("[^/]+") do
		inst = inst and inst:FindFirstChild(part)
	end
	return inst
end

local loaded = {}
-- require a src module ("shared/Config", "client/Controllers/NpcController"); nil when optional and missing
local function req(key, optional)
	if loaded[key] then
		return loaded[key]
	end
	local inst = moduleInstance(key)
	if not inst then
		if optional then
			return nil
		end
		fail("src/" .. key .. ".lua does not exist")
	end
	local ok, result = pcall(require, inst)
	if not ok or type(result) ~= "table" then
		if optional then
			note("require " .. key .. " failed: " .. tostring(result))
			return nil
		end
		fail("require " .. key .. " failed: " .. tostring(result))
	end
	loaded[key] = result
	return result
end

-- runs fn in protected mode; a failure becomes a note in the dump instead of aborting it
local function try(label, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		note(label .. ": " .. tostring(type(err) == "table" and (err.msg or err) or err))
	end
	return ok
end

local function advance(seconds)
	Mock.Advance(seconds)
end

----------------------------------------------------------------------
-- JSON
----------------------------------------------------------------------
local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

local function jsonNumber(v)
	if v ~= v or v == math.huge or v == -math.huge then
		return "0"
	end
	if v == floor(v) and v > -1e15 and v < 1e15 then
		return fmt("%d", v)
	end
	local s = fmt("%.3f", v):gsub("0+$", ""):gsub("%.$", "")
	if s == "-0" then
		return "0"
	end
	return s
end

local function jsonString(v)
	local s = tostring(v):gsub('[%c"\\]', function(c)
		return ESC[c] or fmt("\\u%04x", c:byte())
	end)
	return '"' .. s .. '"'
end

local encode
-- arrays: tables whose keys are exactly 1..n (an empty table is an array)
local function isArray(t)
	local n = #t
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k > n or k ~= floor(k) then
			return false
		end
	end
	return true
end

encode = function(v, out)
	local t = type(v)
	if t == "nil" then
		out[#out + 1] = "null"
	elseif t == "boolean" then
		out[#out + 1] = v and "true" or "false"
	elseif t == "number" then
		out[#out + 1] = jsonNumber(v)
	elseif t == "string" then
		out[#out + 1] = jsonString(v)
	elseif t == "table" then
		if isArray(v) then
			out[#out + 1] = "["
			for i = 1, #v do
				if i > 1 then
					out[#out + 1] = ","
				end
				encode(v[i], out)
			end
			out[#out + 1] = "]"
		else
			local keys = {}
			for k in pairs(v) do
				keys[#keys + 1] = tostring(k)
			end
			table.sort(keys)
			out[#out + 1] = "{"
			for i, k in ipairs(keys) do
				if i > 1 then
					out[#out + 1] = ","
				end
				out[#out + 1] = jsonString(k)
				out[#out + 1] = ":"
				encode(v[k], out)
			end
			out[#out + 1] = "}"
		end
	else
		out[#out + 1] = jsonString(tostring(v))
	end
end

local function toJson(v)
	local out = {}
	encode(v, out)
	return table.concat(out)
end

----------------------------------------------------------------------
-- text: rich text, font names, real text metrics for the mock's layout engine
----------------------------------------------------------------------
local ENTITIES = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }

local function plainRich(text)
	text = text:gsub("<[bB][rR]%s*/?>", "\n")
	text = text:gsub("<[^>]*>", "")
	text = text:gsub("&(%a+);", function(name)
		return ENTITIES[name]
	end)
	return text
end

local function utf8len(text)
	local _, n = text:gsub("[^\128-\191]", "")
	return n
end

-- a Font (FontFace) as a renderer font name: its Enum name when it is one (Font.fromEnum), else the family file name plus
-- a heavy weight and Italic ("NunitoExtraBold", "NunitoBoldItalic"); nil for a family the renderer has no name for
local HEAVY = { SemiBold = true, Bold = true, ExtraBold = true, Heavy = true }
local function faceName(face)
	local okE, item = pcall(function()
		return rawget(face, "_enum")
	end)
	if okE and item ~= nil then
		return tostring(item.Name or item)
	end
	local fam = tostring(face.Family or ""):match("families/([%w_]+)%.json")
	if not fam then
		return nil
	end
	local wname = tostring(face.Weight and (face.Weight.Name or face.Weight) or "")
	local sname = tostring(face.Style and (face.Style.Name or face.Style) or "")
	return fam .. (HEAVY[wname] and wname or "") .. (sname == "Italic" and "Italic" or "")
end

local function fontNameOf(inst)
	-- (kit-b U1) the mock keeps .Font and .FontFace as written; Roblox draws the last one written (Theme.Style writes the
	-- Enum font, then a FontFace role's face)
	if Mock.FontOf then
		local last = Mock.FontOf(inst)
		if typeof(last) == "EnumItem" then
			return tostring(last.Name)
		elseif typeof(last) == "Font" then
			local name = faceName(last)
			if name and name ~= "SourceSansPro" then
				return name
			end
		end
	end
	local name = "SourceSans"
	local ok, f = pcall(function()
		return inst.Font
	end)
	if ok and f ~= nil then
		name = tostring(f.Name or f)
	end
	if name == "SourceSans" then
		-- a FontFace set directly (Font.new / Font.fromName) keeps the family file name
		local okFace, face = pcall(function()
			return inst.FontFace
		end)
		if okFace and face ~= nil then
			local family = tostring(face.Family or "")
			local fam = family:match("families/([%w_]+)%.json")
			if fam and fam ~= "SourceSansPro" then
				name = fam
				local okW, weight = pcall(function()
					return face.Weight
				end)
				local wname = okW and weight ~= nil and tostring(weight.Name or weight) or ""
				if wname == "Bold" or wname == "ExtraBold" or wname == "Heavy" or wname == "SemiBold" then
					name = name .. wname
				end
			end
		end
	end
	return name
end

local widthCache = {}
local function emWidth(font, s)
	local byFont = widthCache[font]
	if not byFont then
		byFont = {}
		widthCache[font] = byFont
	end
	local w = byFont[s]
	if w == nil then
		local ok, r = pcall(MEASURE, font, s)
		w = ok and tonumber(r) or nil
		if not w then
			w = utf8len(s) * 0.5
		end
		byFont[s] = w
	end
	return w
end

-- width, height of a text object's text with real font metrics (limit = wrap width or nil). Same contract and
-- wrapping rules as the mock's own textExtent: lines are TextSize * LineHeight tall, words wrap on spaces and a
-- word longer than the limit breaks over several rows.
local function realExtent(inst, limit)
	local text = tostring(inst.Text or "")
	if inst.RichText then
		text = plainRich(text)
	end
	local size = tonumber(inst.TextSize) or 14
	local lineH = size * (tonumber(inst.LineHeight) or 1)
	local font = fontNameOf(inst)
	local function width(s)
		return emWidth(font, s) * size
	end
	local spaceW = width(" ")
	local maxW, lines = 0, 0
	for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
		local full = width(raw)
		if limit and limit > 0 and full > limit + 0.01 then
			local cur, rows = 0, 1
			for word in raw:gmatch("%S+") do
				local wl = width(word)
				if cur > 0 and cur + spaceW + wl > limit then
					rows = rows + 1
					maxW = max(maxW, cur)
					cur = 0
				end
				if wl > limit then
					local extra = ceil(wl / limit) - 1
					rows = rows + extra
					maxW = max(maxW, limit)
					cur = wl - extra * limit
				else
					cur = (cur > 0) and (cur + spaceW + wl) or wl
				end
			end
			maxW = max(maxW, cur)
			lines = lines + rows
		else
			maxW = max(maxW, full)
			lines = lines + 1
		end
	end
	return maxW, lines * lineH
end

-- the n-th upvalue called `name` of a Lua function: value, index
local function upvalueOf(fn, name)
	if type(fn) ~= "function" or type(debug) ~= "table" or not debug.getupvalue then
		return nil
	end
	local i = 1
	while true do
		local n, v = debug.getupvalue(fn, i)
		if n == nil then
			return nil
		end
		if n == name then
			return v, i
		end
		i = i + 1
	end
end

-- Swaps the mock's flat 0.5 em text measure for real font metrics: Mock.GuiBox -> computeBox -> placeIn ->
-- resolveSize -> measureContent -> textExtent (one shared upvalue), plus Mock.TextExtent (TextBounds).
-- measure (optional) replaces GUI_MEASURE. Returns true + a function that puts the mock's own measure back,
-- or false + the reason.
-- LuaJIT treats a local function that is never reassigned as an immutable upvalue: a trace compiled while the layout
-- code was hot keeps calling the OLD textExtent after debug.setupvalue. Flushing the trace cache after every swap
-- makes the swap reach compiled code too (no-op without the jit library).
local function flushTraces()
	local j = rawget(_G, "jit")
	if type(j) == "table" and type(j.flush) == "function" then
		pcall(j.flush)
	end
end

local function installMetrics(measure)
	if measure then
		MEASURE = measure
		widthCache = {}
	end
	local t = type(MEASURE)
	if t ~= "function" and t ~= "userdata" then
		return false, "no GUI_MEASURE"
	end
	local computeBox = upvalueOf(Mock.GuiBox, "computeBox")
	local placeIn = upvalueOf(computeBox, "placeIn")
	local resolveSize = upvalueOf(placeIn, "resolveSize")
	local measureContent = upvalueOf(resolveSize, "measureContent")
	local original, index = upvalueOf(measureContent, "textExtent")
	if not index then
		return false, "the mock's text measure (textExtent) was not found; AutomaticSize uses its flat 0.5 em widths"
	end
	local originalPublic = Mock.TextExtent
	debug.setupvalue(measureContent, index, realExtent)
	Mock.TextExtent = realExtent
	Mock.GuiEpoch = (Mock.GuiEpoch or 0) + 1
	flushTraces()
	return true, function()
		debug.setupvalue(measureContent, index, original)
		Mock.TextExtent = originalPublic
		Mock.GuiEpoch = (Mock.GuiEpoch or 0) + 1
		flushTraces()
	end
end

----------------------------------------------------------------------
-- the PlayerGui walk
----------------------------------------------------------------------
local function rgb(c)
	if typeof(c) ~= "Color3" then
		return { 0, 0, 0 }
	end
	return { floor(c.R * 255 + 0.5), floor(c.G * 255 + 0.5), floor(c.B * 255 + 0.5) }
end

local function enumName(v)
	if v == nil then
		return ""
	end
	return tostring(v.Name or v)
end

local function get(inst, key)
	local ok, v = pcall(function()
		return inst[key]
	end)
	if ok then
		return v
	end
	return nil
end

local function isText(inst)
	return inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")
end

local function gradientOf(g)
	local out = { rot = tonumber(get(g, "Rotation")) or 0, colors = {}, transparency = {}, offset = { 0, 0 } }
	local cs = get(g, "Color")
	if cs and cs.Keypoints then
		for _, kp in ipairs(cs.Keypoints) do
			local c = rgb(kp.Value)
			out.colors[#out.colors + 1] = { kp.Time, c[1], c[2], c[3] }
		end
	end
	local ns = get(g, "Transparency")
	if ns and ns.Keypoints then
		for _, kp in ipairs(ns.Keypoints) do
			out.transparency[#out.transparency + 1] = { kp.Time, kp.Value }
		end
	end
	local off = get(g, "Offset")
	if typeof(off) == "Vector2" then
		out.offset = { off.X, off.Y }
	end
	return out
end

-- UICorner / UIStroke / UIGradient / UIPadding / UITextSizeConstraint children of a GuiObject
local function componentsOf(inst)
	local comp = { strokes = {} }
	for _, c in ipairs(inst:GetChildren()) do
		if c:IsA("UICorner") then
			comp.corner = comp.corner or c
		elseif c:IsA("UIStroke") then
			if get(c, "Enabled") ~= false then
				comp.strokes[#comp.strokes + 1] = c
			end
		elseif c:IsA("UIGradient") then
			if get(c, "Enabled") ~= false and not comp.gradient then
				comp.gradient = c
			end
		elseif c:IsA("UIPadding") then
			comp.padding = comp.padding or c
		elseif c:IsA("UITextSizeConstraint") then
			comp.textSize = comp.textSize or c
		end
	end
	return comp
end

local function modelLabel(viewport)
	local model = viewport:FindFirstChildWhichIsA("Model", true)
	if not model then
		local part = viewport:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Name or ""
	end
	local id = model:GetAttribute("PetId")
	if type(id) == "string" and id ~= "" then
		return id
	end
	return model.Name
end

local function nodeOf(inst, ctx, path, order)
	if not inst:IsA("GuiObject") then
		return nil
	end
	if inst.Visible == false then
		ctx.hidden = ctx.hidden + 1
		return nil
	end
	local b = Mock.GuiBox(inst)
	local s = b.scale or 1
	local x, y, w, h = b.x, b.y + ctx.inset, b.w, b.h
	ctx.count = ctx.count + 1
	local comp = componentsOf(inst)
	local n = {
		id = ctx.count,
		order = order,
		class = inst.ClassName,
		name = inst.Name,
		path = path,
		x = x,
		y = y,
		w = w,
		h = h,
		s = s,
		z = tonumber(inst.ZIndex) or 1,
		zGlobal = inst:GetAttribute("MirrorGlobal") == true or nil, -- a mirrored world gui that is Global (mirrorInto)
		rot = tonumber(inst.Rotation) or 0,
		clip = (inst.ClipsDescendants == true) or inst:IsA("ScrollingFrame"),
		bg = rgb(inst.BackgroundColor3),
		bgT = tonumber(inst.BackgroundTransparency) or 0,
		children = {},
	}
	local borderSize = tonumber(inst.BorderSizePixel) or 0
	if borderSize > 0 then
		n.border = { size = borderSize * s, color = rgb(inst.BorderColor3), mode = enumName(inst.BorderMode) }
	end
	if comp.corner then
		local r = comp.corner.CornerRadius
		local short = min(w, h)
		n.corner = max(0, min(r.Scale * short + r.Offset * s, short / 2))
	end
	if #comp.strokes > 0 then
		n.strokes = {}
		for _, st in ipairs(comp.strokes) do
			local entry = {
				color = rgb(st.Color),
				thickness = (tonumber(st.Thickness) or 1) * s,
				t = tonumber(st.Transparency) or 0,
				mode = enumName(st.ApplyStrokeMode),
				join = enumName(get(st, "LineJoinMode")),
				-- BorderStrokePosition is not read (the mock does not know it and the game never sets it): Roblox's
				-- default, Outer, is what the renderer draws
				position = "Outer",
			}
			local g = st:FindFirstChildWhichIsA("UIGradient")
			if g and get(g, "Enabled") ~= false then
				entry.gradient = gradientOf(g)
			end
			n.strokes[#n.strokes + 1] = entry
		end
	end
	if comp.gradient then
		n.gradient = gradientOf(comp.gradient)
	end
	local pl, pr, pt, pb = 0, 0, 0, 0
	if comp.padding then
		local p = comp.padding
		pl = p.PaddingLeft.Scale * w + p.PaddingLeft.Offset * s
		pr = p.PaddingRight.Scale * w + p.PaddingRight.Offset * s
		pt = p.PaddingTop.Scale * h + p.PaddingTop.Offset * s
		pb = p.PaddingBottom.Scale * h + p.PaddingBottom.Offset * s
		n.pad = { pl, pr, pt, pb }
	end
	if isText(inst) then
		local text = tostring(inst.Text or "")
		local color = inst.TextColor3
		local placeholder = false
		if inst:IsA("TextBox") and text == "" then
			text = tostring(get(inst, "PlaceholderText") or "")
			color = get(inst, "PlaceholderColor3") or color
			placeholder = true
		end
		local tx = {
			text = text,
			rich = inst.RichText == true,
			font = fontNameOf(inst),
			size = (tonumber(inst.TextSize) or 14) * s,
			scaled = inst.TextScaled == true,
			wrapped = inst.TextWrapped == true,
			color = rgb(color),
			t = tonumber(inst.TextTransparency) or 0,
			strokeColor = rgb(inst.TextStrokeColor3),
			strokeT = tonumber(inst.TextStrokeTransparency) or 1,
			xa = enumName(inst.TextXAlignment),
			ya = enumName(inst.TextYAlignment),
			lineHeight = tonumber(inst.LineHeight) or 1,
			maxGraphemes = tonumber(get(inst, "MaxVisibleGraphemes")) or -1,
			truncate = enumName(get(inst, "TextTruncate")),
			placeholder = placeholder,
			-- (kit-b U6) the role Theme stamped on it (Theme.SetRole), read by tools/stroke_walk.py's casing rule
			role = inst:GetAttribute("FontRole"),
			-- (kit-b U6 review) the mock's TextBounds in screen px: where the glyphs sit, read by render_gui.contrast_rule
			-- (U7a review: the mock's TextBounds is screen px already, like Roblox's)
			bounds = { tonumber(inst.TextBounds.X) or 0, tonumber(inst.TextBounds.Y) or 0 },
			-- TextScaled bounds in screen px (Roblox's TextScaled tops out at 100 px before UIScale)
			minSize = 1 * s,
			maxSize = 100 * s,
		}
		if comp.textSize then
			tx.minSize = (tonumber(comp.textSize.MinTextSize) or 1) * s
			tx.maxSize = (tonumber(comp.textSize.MaxTextSize) or 100) * s
		end
		n.text = tx
	end
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		n.image = { kind = "Image", image = tostring(inst.Image or ""), color = rgb(inst.ImageColor3), t = tonumber(inst.ImageTransparency) or 0 }
		-- (Pitch 2 items 9 B / 10 A) a sprite sheet cell: the ImageRect cut and whether it draws nearest-neighbour
		local rs = inst.ImageRectSize
		if typeof(rs) == "Vector2" and rs.X > 0 and rs.Y > 0 then
			local ro = inst.ImageRectOffset
			n.image.rect = { ro.X, ro.Y, rs.X, rs.Y }
			n.image.pixelated = inst.ResampleMode == Enum.ResamplerMode.Pixelated
		end
	elseif inst:IsA("ViewportFrame") then
		n.image = { kind = "Viewport", label = modelLabel(inst), color = rgb(inst.ImageColor3), t = tonumber(inst.ImageTransparency) or 0 }
		-- (egg-cards) an Egg3D egg (attribute Key) whose card picture the scene mapped: drawn as a stand-in of the whole egg
		local vkey = inst:GetAttribute("Key")
		local pic = vkey and LOCAL_IMAGES["viewport:" .. tostring(vkey)]
		if pic then
			n.image.picture = pic
			n.image.split = inst:GetAttribute("Split") == true
			n.image.eggShare = 1 / max(1, tonumber(inst.Size.Y.Scale) or 2)
			local turn = inst:FindFirstChild("Turn")
			n.image.turn = turn and tonumber(turn.Value) or 0
		end
	elseif inst:IsA("VideoFrame") then
		n.image = { kind = "Video", label = "video", color = { 255, 255, 255 }, t = 0 }
	end
	if inst:IsA("CanvasGroup") then
		n.group = { t = tonumber(get(inst, "GroupTransparency")) or 0, color = rgb(get(inst, "GroupColor3")) }
	end
	for i, c in ipairs(inst:GetChildren()) do
		local child = nodeOf(c, ctx, path .. "." .. c.Name, i)
		if child then
			n.children[#n.children + 1] = child
		end
	end
	if inst:IsA("ScrollingFrame") then
		local cs = inst.CanvasSize
		local cw = cs.X.Scale * w + cs.X.Offset * s
		local ch = cs.Y.Scale * h + cs.Y.Offset * s
		local cp = inst.CanvasPosition
		-- what the visible children span, measured from the canvas origin
		local contentW, contentH = 0, 0
		for _, child in ipairs(n.children) do
			contentW = max(contentW, child.x + child.w - x + cp.X)
			contentH = max(contentH, child.y + child.h - y + cp.Y)
		end
		contentW, contentH = contentW + pr, contentH + pb
		local auto = enumName(get(inst, "AutomaticCanvasSize"))
		if auto == "X" or auto == "XY" then
			cw = max(cw, contentW)
		end
		if auto == "Y" or auto == "XY" then
			ch = max(ch, contentH)
		end
		n.scroll = {
			bar = (tonumber(inst.ScrollBarThickness) or 12) * s,
			color = rgb(inst.ScrollBarImageColor3),
			t = tonumber(inst.ScrollBarImageTransparency) or 0,
			-- (U9-7 look) square ends when the top and bottom images are the middle piece (SignKit.ScrollBar)
			square = get(inst, "TopImage") ~= nil and get(inst, "TopImage") == get(inst, "MidImage") and get(inst, "BottomImage") == get(inst, "MidImage"),
			direction = enumName(get(inst, "ScrollingDirection")),
			canvas = { cw, ch },
			position = { cp.X, cp.Y },
		}
	end
	return n
end

-- (kit-b U9 completeness gate) the old neon skin in one ScreenGui: the rule of the smoke walk kitb_no_neon_glow
-- (tools/smoke_kitb_ui.lua), run here over the GUI of every render scenario (tools/stroke_walk.py --neon). A hit is a glow
-- ring (a "GlowStroke", or a Border stroke on a "Glow"), a Border stroke in a Theme.Neon colour, a gloss gradient (any
-- shown UIGradient but a Lip / Step / Sweep / Fill / Bands), or an opaque fill in a Theme.Neon colour. Kept out, as there:
-- an illustration's own paint (attribute Art, or Form + Rarity: the Shop's machines and EggArt eggs), the drawn cut gem
-- (GemIcon), a gradient that carries Art itself (the loading screen's day sky), the title's designed look (the T1 ribbon,
-- its TitleHide, the logo), and a block's "Lip": kit B colours a lip by role (a Legendary card's rarity gold is
-- Theme.Neon.Gold's value). [{ path, kind }]
local NEON_ALLOWED = { Lip = true, Step = true, Sweep = true, Fill = true, Bands = true }
local neonTheme = nil
local function neonHits(g)
	if neonTheme == nil then
		local ok, Theme = pcall(req, "shared/Theme", true)
		neonTheme = (ok and type(Theme) == "table" and Theme.Neon) or false
	end
	local hits = {}
	if not neonTheme then
		return hits
	end
	local function neonName(c)
		if typeof(c) ~= "Color3" then
			return nil
		end
		for name, n in pairs(neonTheme) do
			if math.abs(c.R - n.R) < 0.002 and math.abs(c.G - n.G) < 0.002 and math.abs(c.B - n.B) < 0.002 then
				return name
			end
		end
		return nil
	end
	-- (kit-b gate U9 round 3) an illustration's exemption (Art, a gem, a ribbon, a logo) covers its paint, not a control or
	-- a text set in it: a button or a label under an Art node is still checked. A "Lip" is exempt only as a kit block's lip
	-- (its parent carries a SignEdge or is a SignKit part / face). Two more hit kinds: a rounded corner (a UICorner with a
	-- radius) and a smooth fill bar (a Frame named Fill / *Fill sized by a share of its track, outside a SignKit block row)
	local function control(o) -- (a title's designed look, TitleLook: the ribbon's own lettering, stays with its ribbon)
		return (o:IsA("TextButton") or o:IsA("TextLabel") or o:IsA("ImageButton") or o:IsA("TextBox")) and o:GetAttribute("TitleLook") == nil
	end
	local function kitLip(c, parent)
		return c.Name == "Lip" and (parent:FindFirstChild("SignEdge") ~= nil or parent:GetAttribute("SignKit") ~= nil or parent.Name == "Face")
	end
	local function inRow(o)
		local cur = o.Parent
		while cur and not cur:IsA("LayerCollector") do
			if cur.Name == "BlockRow" or cur:GetAttribute("SignKit") ~= nil then
				return true
			end
			cur = cur.Parent
		end
		return false
	end
	local function visit(inst, path, kept)
		if inst:IsA("GuiObject") and inst.Visible == false then
			return
		end
		local function marked(o) -- an illustration's own mark (it covers the marked node, whatever it is)
			return o.Name == "GemIcon" or o:GetAttribute("Art") ~= nil or (o:GetAttribute("Form") ~= nil and o:GetAttribute("Rarity") ~= nil)
				or o:GetAttribute("Ribbon") ~= nil or o:GetAttribute("Logo") ~= nil
		end
		local art = kept or marked(inst)
		local selfArt = marked(inst) or (kept and not control(inst))
		for _, c in ipairs(inst:GetChildren()) do
			local cpath = path .. "." .. c.Name
			if c:IsA("GuiObject") then
				local cArt = marked(c) or (art and not control(c))
				if not cArt and not kitLip(c, inst) and c.BackgroundTransparency < 0.5 and neonName(c.BackgroundColor3) then
					hits[#hits + 1] = { path = cpath, kind = "neon " .. neonName(c.BackgroundColor3) .. " fill" }
				end
				if not cArt and c:IsA("Frame") and c.Visible ~= false and c.Name:match("Fill$") and c.BackgroundTransparency < 0.5
					and c.Size.X.Scale > 0 and math.abs(c.Size.X.Offset) < 0.5 and not inRow(c) then
					hits[#hits + 1] = { path = cpath, kind = "smooth fill bar" }
				end
				visit(c, cpath, art)
			elseif inst:IsA("GuiObject") and not selfArt and c:IsA("UICorner") and c:GetAttribute("Art") == nil
				and (c.CornerRadius.Scale > 0 or c.CornerRadius.Offset > 0.5) then
				hits[#hits + 1] = { path = path, kind = "round corner" }
			elseif inst:IsA("GuiObject") and not selfArt and c:GetAttribute("Art") == nil then
				if c:IsA("UIStroke") and get(c, "Enabled") ~= false and (tonumber(c.Transparency) or 0) < 0.95 then
					local border = c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border
					if c.Name == "GlowStroke" or (inst.Name == "Glow" and border) then
						hits[#hits + 1] = { path = path, kind = "glow ring" }
					elseif border and neonName(c.Color) then
						hits[#hits + 1] = { path = path, kind = "neon " .. neonName(c.Color) .. " border" }
					end
				elseif c:IsA("UIGradient") and get(c, "Enabled") ~= false and not NEON_ALLOWED[c.Name]
					and not (c.Name == "TitleHide" and inst:GetAttribute("TitleLook") == "Ribbon") then
					hits[#hits + 1] = { path = path, kind = "gloss gradient (" .. c.Name .. ")" }
				end
			end
		end
	end
	visit(g, g.Name, false)
	return hits
end

local function walk()
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local data = {
		viewport = { Mock.Viewport.X, Mock.Viewport.Y },
		inset = Mock.TopInset or 0,
		touch = UserInputService.TouchEnabled == true,
		-- (U9-5) false while a window hid Roblox's thumbstick and jump button (MenuController.SetTouchHidden): no ghosts drawn
		touchControls = game:GetService("GuiService").TouchControlsEnabled ~= false,
		guis = {},
		skipped3d = 0,
		hidden = 0,
		nodes = 0,
	}
	if not pg then
		note("no PlayerGui")
		return data
	end
	for i, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") then
			local inset = (g.IgnoreGuiInset == false) and (Mock.TopInset or 0) or 0
			local entry = {
				name = g.Name,
				order = i,
				displayOrder = tonumber(g.DisplayOrder) or 0,
				ignoreInset = g.IgnoreGuiInset == true,
				zBehavior = enumName(g.ZIndexBehavior),
				enabled = g.Enabled ~= false,
				nodes = {},
			}
			if entry.enabled then
				local ctx = { inset = inset, count = data.nodes, hidden = 0 }
				for j, c in ipairs(g:GetChildren()) do
					local node = nodeOf(c, ctx, g.Name .. "." .. c.Name, j)
					if node then
						entry.nodes[#entry.nodes + 1] = node
					end
				end
				data.nodes = ctx.count
				data.hidden = data.hidden + ctx.hidden
				entry.neon = neonHits(g)
			end
			data.guis[#data.guis + 1] = entry
		elseif g:IsA("LayerCollector") then
			data.skipped3d = data.skipped3d + 1
		end
	end
	-- (kit-b gate U9 round 3) the world GUIs the walk above does not draw (BillboardGuis / SurfaceGuis in the PlayerGui and in
	-- workspace: pet cards, HP bars over units, name plates, damage numbers) go through the neon rule too, as one entry
	-- "WorldGuis" with no nodes (stroke_walk reports them apart, as the W wave's: counted, not failed)
	local world = {}
	local function worldGui(g, root)
		if (g:IsA("BillboardGui") or g:IsA("SurfaceGui")) and g.Enabled ~= false then
			for _, hit in ipairs(neonHits(g)) do
				world[#world + 1] = { path = root .. "." .. hit.path, kind = hit.kind }
			end
		end
	end
	for _, g in ipairs(pg:GetChildren()) do
		worldGui(g, "PlayerGui")
	end
	for _, g in ipairs(workspace:GetDescendants()) do
		worldGui(g, "World." .. tostring(g.Parent and g.Parent.Name or "?"))
	end
	if #world > 0 then
		data.guis[#data.guis + 1] = { name = "WorldGuis", order = #data.guis + 1, displayOrder = -1, ignoreInset = true, zBehavior = "Sibling", enabled = false, nodes = {}, neon = world }
	end
	return data
end

----------------------------------------------------------------------
-- the fake server (payloads as tools/smoke_client*.lua send them)
----------------------------------------------------------------------
local Config

local function remotesFolder()
	return ReplicatedStorage:FindFirstChild("Remotes")
end

local function ensureRemotes()
	if remotesFolder() then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in ipairs(Config.Remotes) do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

local function toClient(name, ...)
	local folder = remotesFolder()
	local remote = folder and folder:FindFirstChild(name)
	if not remote then
		note("remote " .. name .. " does not exist")
		return
	end
	Mock.ToClient(remote, ...)
end

local function hum()
	return Mock.GetHumanoid(LocalPlayer)
end

-- a profile like the server's ProfileSync: two owned pets of every rarity (Secrets stay undiscovered), the first
-- two equipped, items, stats
local function snapshot()
	local pets, discovered, owned = {}, {}, {}
	local PetCatalog = req("shared/PetCatalog", true)
	local perRarity = {}
	if PetCatalog and type(PetCatalog.Pets) == "table" then
		for _, def in ipairs(PetCatalog.Pets) do
			local rarity = tostring(def.Rarity)
			if rarity ~= "Secret" and (perRarity[rarity] or 0) < 2 then
				perRarity[rarity] = (perRarity[rarity] or 0) + 1
				pets[def.Id] = (#owned % 3) + 1
				discovered[def.Id] = true
				owned[#owned + 1] = def.Id
			end
		end
	end
	local eq = {}
	for i = 1, min(2, #owned) do
		eq[i] = owned[i]
	end
	return {
		Tokens = 1250,
		Pets = pets,
		Equipped = eq,
		Stats = { Matches = 12, Wins = 7, TokensEarned = 900, Spins = 5, BestTimes = { Easy = 123.4 } },
		SpotIndex = 3,
		Perks = { MaxHealth = 0.12, TokenBonus = 0.25, StaminaRegen = 0, CheckpointHeal = 0.02 },
		Discovered = discovered,
		IndexClaimed = {},
		Tutorial = { Step = 9, Done = true, Gifted = true },
	}
end

local function difficulty(id)
	if type(Config.GetDifficulty) == "function" then
		local ok, d = pcall(Config.GetDifficulty, id)
		if ok and type(d) == "table" then
			return d
		end
	end
	return { Id = id, DisplayName = id, Color = Color3.fromRGB(96, 190, 140) }
end

local function matchState(over)
	local easy = difficulty("Easy")
	local s = {
		Phase = "Playing",
		DifficultyId = easy.Id,
		DifficultyName = easy.DisplayName,
		Color = easy.Color,
		Seconds = 545,
		Checkpoint = 2,
		TotalCheckpoints = 4,
		TokensCollected = 7,
		TotalTokens = 24,
		Members = {
			{ UserId = LocalPlayer.UserId, Name = LocalPlayer.Name, Health = 0.45, Downed = false, Finished = false, Tokens = 3 },
			{ UserId = 77, Name = "Buddy", Health = 0.8, Downed = false, Finished = false, Tokens = 4 },
			{ UserId = 78, Name = "Fallen", Health = 0.01, Downed = true, Finished = false, Tokens = 0 },
		},
	}
	for k, v in pairs(over or {}) do
		s[k] = v
	end
	return s
end

-- hold Shift for `seconds` while walking: MovementController drains the stamina bar like in a real run
local function drainStamina(seconds)
	local h = hum()
	if not h then
		return
	end
	h.MoveDirection = Vector3.new(0, 0, -1)
	Mock.KeysDown.LeftShift = true
	Mock.TriggerAction("NimbusRun", "Begin", Mock.NewInput("LeftShift", "Keyboard", "Begin"))
	advance(seconds)
	Mock.KeysDown.LeftShift = false
	Mock.TriggerAction("NimbusRun", "End", Mock.NewInput("LeftShift", "Keyboard", "End"))
	h.MoveDirection = Vector3.new(0, 0, 0)
end

local function setHealth(maxHealth, health)
	local h = hum()
	if h then
		h.MaxHealth = maxHealth
		h.Health = health
	end
end

local function tutorialPayload(index)
	local Steps = req("shared/TutorialSteps")
	local list = Steps.Steps or {}
	index = max(1, min(#list, index))
	local step = list[index]
	if not step then
		fail("TutorialSteps has no steps")
	end
	local text = tostring(step.Text or "")
	local tutorialCfg = Config.Tutorial or {}
	local finish = tutorialCfg.FinishReward or {}
	text = text:gsub("{GiftTokens}", tostring(tutorialCfg.GiftTokens or 0))
	text = text:gsub("{FinishTokens}", tostring(finish.Tokens or 0))
	text = text:gsub("{RaidMinutes}", "20") -- (Phase 3: TutorialService fills in BattleCatalog's raid schedule)
	return {
		Step = index, Total = #list, Id = step.Id, Title = step.Title, Text = text, Target = step.Target,
		Chapter = step.Chapter or 1,
		CompleteOn = step.CompleteOn, Hint = step.Hint, Button = step.Button, Gift = step.Gift == true,
		Done = false, Completed = false, Skipped = false, Reward = 0,
	}
end

----------------------------------------------------------------------
-- scenarios
----------------------------------------------------------------------
local SCENARIOS = {}
local ORDER = {}
local function scenario(name, fn)
	SCENARIOS[name] = fn
	ORDER[#ORDER + 1] = name
end

-- (Pitch 2 item 13 A) the travel guide started as the Shop's "Show the way" starts it: walking in the plaza ("plaza"),
-- away from the lobby ("away": routing Home, the pointer on the Home tile) or at the gate ("here": "You're here"). The
-- client world has no server lobby: a stand-in Altar gate prompt part as the lobby replicates it
local function startTravel(where)
	local origin = (Config.Lobby and Config.Lobby.Origin) or Vector3.new(0, 300, 0)
	local lobby = workspace:FindFirstChild("NimbusLobby")
	if not lobby then
		lobby = Instance.new("Model")
		lobby.Name = "NimbusLobby"
		lobby.Parent = workspace
	end
	local part = Instance.new("Part")
	part.Name = "AltarGatePromptPart"
	part.Anchored = true
	part.Size = Vector3.new(4, 4, 4)
	part.CFrame = CFrame.new(origin + Vector3.new(60, 4, 100))
	part.Parent = lobby
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "AltarGatePrompt"
	prompt.ActionText = "Enter"
	prompt.ObjectText = "Storm Altar"
	prompt.Parent = part
	local at = origin + Vector3.new(0, 3, 20)
	if where == "away" then
		at = ((Config.Match and Config.Match.ArenaOrigin) or Vector3.new(4000, 800, 0)) + Vector3.new(0, 4, 0)
	elseif where == "here" then
		at = part.Position + Vector3.new(0, 0, 4)
	end
	Mock.Teleport(LocalPlayer, CFrame.new(at))
	advance(0.3)
	req("client/Controllers/TutorialController").Guide.Start("StormAltar")
	advance(where == "here" and 0.6 or 1.2)
end

-- lobby[:boosts]: boosts (kit-b U8 review) owns the Cash2x and PetXp2x passes, so both boost chips hang under the gift.
-- (held-calls C11, builder read 9) lobby:hint[:<scenario>[:<a>[:<b>]]]: that scenario first (e.g. lobby:hint:menu:Index,
-- a docked window), then the hint, so the hint's column is drawn beside the dock
scenario("lobby", function(arg, over, a, b)
	if arg == "boosts" then
		LocalPlayer:SetAttribute("OwnedPasses", "Cash2x,PetXp2x")
	end
	advance(0.5)
	if (arg == "hint" or arg == "hintbad") and over and over ~= "" and SCENARIOS[over] then
		SCENARIOS[over](a, b)
		advance(0.5)
	end
	if arg == "hint" or arg == "hintbad" then
		-- (kit-b gate U9 round 3) lobby:hint / lobby:hintbad: the menu's side hint (MenuController.Hint), a locked state / a refusal
		-- (kit-b gate U9 r4) the claim hint in this device's words, as CareController / MenuController send it
		local words = req("client/UI/CloudUI").PromptWords()
		req("client/Controllers/MenuController").Hint(arg == "hint" and ("Claim a home first: " .. words .. " at a free gate.") or "You need $1,250 more Cash.", arg == "hint" and "info" or "bad")
		advance(0.3)
	end
	if arg == "travel" or arg == "travelaway" or arg == "travelhere" then
		-- (Pitch 2 item 13 A) the travel guide's chip: walking in the plaza, away from the lobby (routing Home, the pointer on
		-- the Home tile) or at the gate ("You're here")
		startTravel(({ travelaway = "away", travelhere = "here" })[arg] or "plaza")
	end
	if arg == "fold" then
		-- (Pitch 2 item 04 B, look review r0) the folded menu column with a tile asking for attention: the stone tab flush on
		-- the left edge, its red "!" block inside it, the arrow stepped down under it
		local menu = LocalPlayer.PlayerGui:FindFirstChild("NimbusMenu")
		local col = menu and menu:FindFirstChild("MenuColumn", true)
		for _, d in ipairs(col and col:GetDescendants() or {}) do
			if d.Name == "Badge" and d:IsA("GuiObject") and d.Parent and d.Parent.Name ~= "Toggle" then
				d.Visible = true
				break
			end
		end
		req("client/Controllers/MenuController").SetColumnCollapsed(true, false)
		advance(0.6)
	end
end)

scenario("title", function() end)

-- (kit-b U9-8 A) the match / party panels' worst case: four players with 20-character names, one of them fallen
local LONG_NAMES = { "SkyClimberSuper_2010", "BuddyBuilderMaster77", "MegaWolfWarrior_2009", "QuietFallenFriend_01" }
local function longMembers(withHealth)
	local health = { 0.62, 0.85, 0.4, 0 }
	local out = {}
	for i, name in ipairs(LONG_NAMES) do
		local m = { UserId = (i == 1) and LocalPlayer.UserId or (76 + i), Name = name }
		if withHealth then
			m.Health, m.Downed, m.Finished, m.Tokens = health[i], i == 4, false, 0
		end
		out[i] = m
	end
	return out
end

-- match[:hit|:dash|:full|:down|:<1-4>]: full (kit-b U9-8 A) SAINT, four players with long names, one fallen; 1-4
-- (kitb-matchhud, carried from kitb-bl-hud 058ef01's tool part: the match HUD on short landscape phones) that many players
-- with short names, 1 = a solo run (3 = the default); down (kitb-matchhud) the default match with the player downed (the
-- vitals' DOWNED and 'Wait for a teammate!')
scenario("match", function(arg)
	LocalPlayer:SetAttribute(Config.Attr.InMatch, true)
	LocalPlayer:SetAttribute(Config.Attr.MatchTokens, 7)
	local count = tonumber(arg)
	if arg == "down" then
		local members = matchState().Members
		members[1].Health, members[1].Downed = 0, true
		toClient("MatchState", matchState({ Members = members }))
		advance(2.5)
		setHealth(117, 117)
		advance(0.6)
		setHealth(117, 1) -- (not 0: the mock's humanoid would die and respawn)
		LocalPlayer:SetAttribute(Config.Attr.Downed, true)
		advance(0.6)
		return
	end
	if arg == "full" then
		local saint = difficulty("Saint")
		toClient("MatchState", matchState({ DifficultyId = saint.Id, DifficultyName = saint.DisplayName, Color = saint.Color, Members = longMembers(true) }))
	elseif arg == "saint" then
		-- (kitb-matchhud look0 N1) a real SAINT run: its own stage count (10 checkpoints), its clock (24:53 of 25:00) and a
		-- three-digit token count, four long names (match:full keeps the default 4 checkpoints)
		local saint = difficulty("Saint")
		local stages = tonumber(saint.Stages) or 10
		toClient("MatchState", matchState({ DifficultyId = saint.Id, DifficultyName = saint.DisplayName, Color = saint.Color,
			Seconds = (tonumber(saint.TimeLimit) or 1500) - 7, Checkpoint = math.floor(stages / 2), TotalCheckpoints = stages,
			TokensCollected = 107, TotalTokens = 120, Members = longMembers(true) }))
	elseif count then
		local members = matchState().Members
		members[4] = { UserId = 79, Name = "Cloudy", Health = 0.6, Downed = false, Finished = false, Tokens = 1 }
		local out = {}
		for i = 1, math.max(1, math.min(4, count)) do
			out[i] = members[i]
		end
		toClient("MatchState", matchState({ Members = out }))
	else
		toClient("MatchState", matchState())
	end
	advance(2.5)
	setHealth(117, 117)
	advance(0.6)
	setHealth(117, 52)
	if arg == "hit" then
		try("stamina drain", drainStamina, 1.4)
		toClient("DamageTaken", 65, "Lightning")
		advance(0.25)
	elseif arg == "dash" then
		-- (kit-b U9-8) the vitals' dash key and the touch DASH while the dash cools down: a dash, seen 0.45 s later
		advance(2.2)
		try("stamina drain", drainStamina, 1.4)
		local h = hum()
		if h then
			h.MoveDirection = Vector3.new(0, 0, -1)
		end
		Mock.TriggerAction("NimbusDash", "Begin", Mock.NewInput("Q", "Keyboard", "Begin"))
		advance(0.05)
		Mock.TriggerAction("NimbusDash", "End", Mock.NewInput("Q", "Keyboard", "End"))
		if h then
			h.MoveDirection = Vector3.new(0, 0, 0)
		end
		advance(0.4)
	else
		advance(2.2)
		try("stamina drain", drainStamina, 1.4) -- last, so the bar has no time to refill
		advance(0.2)
	end
end)

-- countdown[:saint|:go]: saint (kitb-matchhud look0 N1) a SAINT run's countdown (its 10 checkpoints, four long names);
-- go (look0's minor) the countdown ending: 'GO!' over the clock row at the start of its pop
scenario("countdown", function(arg)
	LocalPlayer:SetAttribute(Config.Attr.InMatch, true)
	if arg == "saint" then
		local saint = difficulty("Saint")
		toClient("MatchState", matchState({ Phase = "Countdown", Seconds = 3, Checkpoint = 0, TokensCollected = 0, DifficultyId = saint.Id,
			DifficultyName = saint.DisplayName, Color = saint.Color, TotalCheckpoints = tonumber(saint.Stages) or 10, TotalTokens = 120,
			Members = longMembers(true) }))
		advance(0.6)
		return
	end
	toClient("MatchState", matchState({ Phase = "Countdown", Seconds = 3, Checkpoint = 0, TokensCollected = 0 }))
	advance(0.6)
	if arg == "go" then
		toClient("MatchState", matchState({ Phase = "Playing", Seconds = 540, Checkpoint = 0, TokensCollected = 0 }))
		advance(0.3)
	end
end)

-- party[:leader]: leader (kit-b U9-8 A) the leader on the pad with a full party (four long names), EXTREME
scenario("party", function(view)
	if view == "leader" then
		local extreme = difficulty("Extreme")
		toClient("PartyState", { PortalId = "Obby", Level = extreme.Id, Stars = extreme.Stars, LeaderUserId = LocalPlayer.UserId,
			DifficultyName = extreme.DisplayName, Color = extreme.Color, Players = longMembers(false), Max = 4, Countdown = 12, Locked = true })
		advance(1.2)
		return
	end
	local medium = difficulty("Medium")
	toClient("PartyState", {
		PortalId = "Obby", -- Phase 5 (6.3): the one obby portal; the level travels separately
		Level = medium.Id,
		DifficultyName = medium.DisplayName,
		Color = medium.Color,
		Players = { { UserId = LocalPlayer.UserId, Name = LocalPlayer.Name }, { UserId = 77, Name = "Buddy" } },
		Max = 4,
		Countdown = 12,
	})
	advance(1.2)
end)

-- results[:loss]: (kit B U9-9) loss = a lost match (out of time, the team half down): the stone DEFEAT banner
scenario("results", function(outcome)
	LocalPlayer:SetAttribute(Config.Attr.InMatch, true)
	toClient("MatchState", matchState())
	advance(0.5)
	if outcome == "loss" then
		toClient("MatchResult", {
			Won = false, Reason = "timeout", Seconds = 300, MatchTokens = 4, Bonus = 0, DifficultyId = "Medium", DifficultyName = "Medium",
			Stars = 2, TotalTokens = 4,
			Members = {
				{ Name = LocalPlayer.Name, MatchTokens = 4, Finished = false, Downed = false },
				{ Name = "Buddy", MatchTokens = 2, Finished = false, Downed = true },
			},
		})
	else
		toClient("MatchResult", {
			Won = true, Reason = "victory", Seconds = 187, MatchTokens = 11, Bonus = 10, DifficultyId = "Easy", DifficultyName = "Easy",
			Stars = 1, TotalTokens = 24,
			Members = {
				{ Name = LocalPlayer.Name, MatchTokens = 11, Finished = true, Downed = false },
				{ Name = "Buddy", MatchTokens = 6, Finished = true, Downed = false },
			},
		})
	end
	advance(4)
end)

local careProfile -- (Phase 4, defined below)
scenario("menu", function(window, tab, action, key)
	if not window or window == "" then
		fail("usage: menu:<Index|Stats>[:<Tab>[:<Action>[:<Key>]]]")
	end
	local lower = tostring(window):lower()
	if lower == "shop" or lower == "store" then
		fail("menu:Shop is gone (lobby-shop Task 22: the Shop left the menu): use shop[:<tab>] or shop:restricted")
	end
	if lower == "index" and action == "rewards" then
		-- (Pitch 2 item 12_index_badge B) menu:Index:<Tab>:rewards: a waiting reward and a claimed group on the tabs (the
		-- Common group complete, the Uncommon group complete and claimed)
		local snap = snapshot()
		local PetCatalog = req("shared/PetCatalog", true)
		for _, g in ipairs(PetCatalog and PetCatalog.IndexGroups() or {}) do
			if g.Id == "Common" or g.Id == "Uncommon" then
				for _, def in ipairs(g.Pets) do
					snap.Discovered[def.Id] = true
				end
			end
		end
		snap.IndexClaimed = { Uncommon = true }
		toClient("ProfileSync", snap)
		advance(0.5)
		action = nil
	end
	local args = nil
	if (tab and tab ~= "") or (action and action ~= "") or (key and key ~= "") then
		args = {}
		if tab and tab ~= "" then
			args.Tab = tab
			args.GroupId = tab
		end
		if action and action ~= "" then
			args.Action = action
		end
		if key and key ~= "" then
			args.Key = key
		end
	end
	if (action and action ~= "") or (key and key ~= "") then
		careProfile()
	end
	-- (kit-b U8 review) the Index sizes its tab names with TextService:GetTextSize (the mock's is a flat 0.5 em per
	-- character): its Metrics.MEASURE hook gets the renderer's font metrics instead (Mock.TextExtent)
	local IC = lower == "index" and req("client/Controllers/IndexController") or nil
	if IC and type(IC.Metrics) == "table" then
		local probe = Instance.new("TextLabel")
		IC.Metrics.MEASURE = function(text, size, font)
			probe.Text, probe.TextSize, probe.Font = text, size, font
			return (Mock.TextExtent(probe))
		end
	end
	toClient("OpenPanel", window, args)
	advance(2.5)
end)

-- tutorial[:<step>[:open|fold[:<window>]|match[:<n>|:full]|party[:leader]|countdown]]: open (kit B U9-9) taps the portrait when the
-- screen folded the card into the bubble (a phone), so the card the player opens is drawn too; fold (Pitch 2
-- 03_tutorial_dock B) presses the card's fold block where the card is open (PC), so the folded quest strip is drawn at every
-- size. (look:fix6b N1) match / party / countdown: the tutorial over another HUD state, set first as the game sets it -
-- a match with n players (1-4; full: the match scenario's four long names, SAINT), the party pad (leader: its leader with a
-- full party of four) or a match's countdown - so the folded guide is laid out round the panel and the menu column it moves
local TUT_MEMBER4 = { UserId = 79, Name = "Quiet", Health = 0.6, Downed = false, Finished = false, Tokens = 1 }
-- (look:fix6b2 N3) the tutorial measures its one-line texts (its titles' fit, the step count, the name plank) through
-- TutorialController.Metrics.MEASURE: here the renderer's font metrics, on a label of the role as the game draws it (the
-- mock's TextService answers a flat 0.5 em a letter, so the titles were never shrunk and the render cut them:
-- 'The Champion Ri...'). A build without the hook (kit-b) measures as before
local function tutorialMetrics()
	local TC = req("client/Controllers/TutorialController")
	local ThemeM = req("shared/Theme")
	if not (TC and type(TC.Metrics) == "table" and ThemeM) then
		return
	end
	local probe = Instance.new("TextLabel")
	TC.Metrics.MEASURE = function(text, size, role)
		probe.Font = ThemeM.Fonts[role] or ThemeM.Fonts.Body
		pcall(ThemeM.Face, probe, role)
		text = tostring(text or "")
		if ThemeM.CapsRoles and ThemeM.CapsRoles[role] then
			text = ThemeM.Caps(text)
		end
		probe.TextSize, probe.Text = size, text
		local w, h = Mock.TextExtent(probe)
		return Vector2.new(w, h)
	end
end
scenario("tutorial", function(step, mode, arg)
	tutorialMetrics()
	if mode == "match" then
		if arg == "full" then
			SCENARIOS.match("full")
		else
			LocalPlayer:SetAttribute(Config.Attr.InMatch, true)
			LocalPlayer:SetAttribute(Config.Attr.MatchTokens, 7)
			local ms = matchState()
			local all = { ms.Members[1], ms.Members[2], ms.Members[3], TUT_MEMBER4 }
			local members = {}
			for i = 1, math.max(1, math.min(4, tonumber(arg) or 3)) do
				members[i] = all[i]
			end
			ms.Members = members
			toClient("MatchState", ms)
			advance(2.5)
		end
	elseif mode == "party" then
		SCENARIOS.party(arg)
	elseif mode == "countdown" then
		SCENARIOS.countdown()
	end
	toClient("TutorialState", tutorialPayload(tonumber(step) or 1))
	advance(5)
	if mode == "fold" then
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local gui = pg and pg:FindFirstChild("NimbusTutorial")
		local main = gui and gui:FindFirstChild("Main", true)
		local fold = gui and gui:FindFirstChild("Fold", true)
		if main and main.Visible and fold then
			Mock.Click(fold)
			advance(1)
		end
	elseif mode == "open" then
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local gui = pg and pg:FindFirstChild("NimbusTutorial")
		local main = gui and gui:FindFirstChild("Main", true)
		local toggle = gui and gui:FindFirstChild("Toggle", true)
		if main and not main.Visible and toggle then
			Mock.Click(toggle)
			advance(1)
		end
	end
	-- (2026-11-28 playtest C17 review) tutorial:<step>:open|fold:<window>: then a window opens over the guide, as the step
	-- sends the player there (ring, dungeon, feed = the Food Machine, garden = the garden picker, train, trove, fusion,
	-- gifts, shop, pets), so the guide is drawn as it is under it
	local windows = {
		ring = function()
			SCENARIOS.ring()
		end,
		dungeon = function()
			SCENARIOS.dungeon("lobby")
		end,
		feed = function()
			SCENARIOS.feed()
		end,
		garden = function()
			SCENARIOS.garden()
		end,
		train = function()
			SCENARIOS.train()
		end,
		trove = function()
			SCENARIOS.trove()
		end,
		fusion = function()
			SCENARIOS.fusion()
		end,
		gifts = function()
			SCENARIOS.daily()
		end,
		shop = function()
			SCENARIOS.shop()
		end,
		pets = function()
			SCENARIOS.pets()
		end,
		-- (held-calls C11, design review 14) the Index step's docked window (step 6)
		index = function()
			SCENARIOS.menu("Index")
		end,
		-- (C17 review 2) the top bar gear's Settings window (MainMenuController's), the dungeon run's chip (its chest room)
		settings = function()
			SCENARIOS.settings()
		end,
		run = function()
			SCENARIOS.dungeon("treasure")
			advance(4.4) -- the room's Loot toast takes the chip's place for its 4 s (smoke U97.open)
		end,
	}
	if (mode == "open" or mode == "fold") and windows[arg] then
		windows[arg]()
		advance(1.5)
	end
end)

-- mousehint: (kit B U9-9) the once-per-session "Mouse lock is ON - press L" plank (client/MouseLock) on a desktop
scenario("mousehint", function()
	local UIS = game:GetService("UserInputService")
	UIS.TouchEnabled, UIS.KeyboardEnabled, UIS.MouseEnabled = false, true, true
	local ML = req("client/MouseLock")
	ML.Start()
	ML.SetEnabled(true)
	ML._St.Hinted = false
	ML.Hold("dump:hint")
	ML.Release("dump:hint")
	advance(1)
end)

-- guidechip:<state>[:<a>[:<b>]] (the owner's pick B of 2026-11-23, the guide chip "Top-bar plank", X on the right): the
-- travel guide (startTravel) over another HUD state, set as the game sets it, for tools/look_pins.py's B pins:
--   lobby | boosts (both boost chips under the gift) | toasts (four, last) | tutorial[:<step>[:fold]] (the tutorial as
--   the game shows it, or folded into its quest strip) | mousehint (a desktop's "press L" plank, last) | party[:leader] |
--   match[:<n>|:full] | countdown (both end the guide: the chip must be gone) | away (routing Home) | here (at the gate)
--   (look:chipB minor 5: the states the B pins had not met) dungeon (a dungeon party's countdown, its window closed: the
--   party's chip in the top band, DungeonController's dungeon:countdown) | arenaside (the arena's side card: a duel invite,
--   the queue and the Double Rewards countdown, arena:side) | npc (talking to an NPC: its dialog, npc:1) | window (an
--   open window: the Shop, shop)
scenario("guidechip", function(state, a, b)
	tutorialMetrics()
	state = (state and state ~= "") and state or "lobby"
	if state == "boosts" then
		LocalPlayer:SetAttribute("OwnedPasses", "Cash2x,PetXp2x")
	end
	advance(0.5)
	if state == "tutorial" then
		toClient("TutorialState", tutorialPayload(tonumber(a) or 3))
		advance(5)
		if b == "fold" then
			local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
			local gui = pg and pg:FindFirstChild("NimbusTutorial")
			local main = gui and gui:FindFirstChild("Main", true)
			local fold = gui and gui:FindFirstChild("Fold", true)
			if main and main.Visible and fold then
				Mock.Click(fold)
				advance(1)
			end
		end
	end
	startTravel((state == "away" or state == "here") and state or "plaza")
	if state == "party" then
		SCENARIOS.party(a)
	elseif state == "match" then
		if a == "full" then
			SCENARIOS.match("full")
		else
			LocalPlayer:SetAttribute(Config.Attr.InMatch, true)
			LocalPlayer:SetAttribute(Config.Attr.MatchTokens, 7)
			local ms = matchState()
			local all = { ms.Members[1], ms.Members[2], ms.Members[3], TUT_MEMBER4 }
			local members = {}
			for i = 1, math.max(1, math.min(4, tonumber(a) or 1)) do
				members[i] = all[i]
			end
			ms.Members = members
			toClient("MatchState", ms)
			advance(2.5)
		end
	elseif state == "countdown" then
		SCENARIOS.countdown()
	elseif state == "toasts" then
		SCENARIOS.toasts()
	elseif state == "mousehint" then
		SCENARIOS.mousehint()
	elseif state == "dungeon" or state == "arenaside" or state == "npc" or state == "window" then
		if state == "dungeon" then
			SCENARIOS.dungeon("countdown")
		elseif state == "arenaside" then
			SCENARIOS.arena("side")
		elseif state == "npc" then
			SCENARIOS.npc(a or "1")
		else
			SCENARIOS.shop(a)
		end
		advance(0.6) -- (the guide's next layout read, K.LAYOUT_EVERY 0.5 s)
	end
	-- (look:chipB) the chip's home even while it yields its spot (a hidden chip is not in the dump): its ink, screen px
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gg = pg and pg:FindFirstChild("NimbusGuide")
	local chip = gg and gg:FindFirstChild("Chip")
	if chip then
		local s = chip:FindFirstChild("SignEdge")
		local e = s and s.Thickness or 0
		local p, z = chip.AbsolutePosition, chip.AbsoluteSize
		note(fmt("guidechip %s home %.1f,%.1f,%.1f,%.1f", chip.Visible and "shown" or "hidden", p.X - e, p.Y - e, p.X + z.X + e, p.Y + z.Y + e))
	end
end)

scenario("npc", function(which)
	local ND = req("shared/NpcDialog")
	local NC = req("client/Controllers/NpcController")
	local NS = req("server/Services/NpcService")
	-- (kitb-matchhud look0 N3) the dialog weighs its speech's rows in a card's line (NpcController.Metrics.MEASURE): the
	-- renderer's font metrics, wrapped as the drawing wraps (the mock's GetTextSize is a flat 0.5 em and never wraps)
	if NC and type(NC.Metrics) == "table" then
		local probe = Instance.new("TextLabel")
		NC.Metrics.MEASURE = function(label, text, width)
			probe.FontFace = label.FontFace
			probe.TextSize = label.TextSize
			probe.LineHeight = label.LineHeight
			probe.Text = tostring(text or "")
			local w, h = Mock.TextExtent(probe, width)
			return Vector2.new(w, h)
		end
	end
	local list = ND.Npcs or ND.List or {}
	local count = max(1, #list)
	local spots = {}
	local origin = (Config.Lobby and Config.Lobby.Origin) or Vector3.new(0, 300, 0)
	for i = 1, count do
		local a = (i - 1) * math.pi * 2 / count
		local pos = origin + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)
		spots[i] = CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
	end
	Mock.Teleport(LocalPlayer, origin + Vector3.new(0, 3, 0))
	NS.Init({ NpcSpots = spots })
	advance(2)
	local index = tonumber(which) or 1
	local pick = list[index]
	if not pick then
		for _, npc in ipairs(list) do
			if npc.Id == which then
				pick = npc
			end
		end
	end
	if not pick then
		fail("no NPC '" .. tostring(which) .. "'")
	end
	for i, npc in ipairs(list) do
		if npc == pick then
			-- stand in front of it: the dialog closes when the player walks away
			Mock.Teleport(LocalPlayer, spots[i].Position + spots[i].LookVector * 7 + Vector3.new(0, 3, 0))
		end
	end
	advance(0.5)
	if not NC.Open(pick.Id) then
		note("NpcController.Open(" .. tostring(pick.Id) .. ") returned false")
	end
	advance(6)
end)

scenario("dev", function(scene, arg)
	local Dev = req("client/Controllers/DevController", true)
	if not Dev then
		fail("client/Controllers/DevController.lua does not exist")
	end
	-- DevService's hint lives on the developer's PlayerGui (only that player's client receives it)
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	-- (playtest 2026-11-28 C48: the owner's DEV tile lay on the dungeon run chip's Leave at 667 x 375) dev:<scenario>[:<arg>]
	-- draws that scene with the closed DEV tile placed over it (e.g. dev:dungeon:run, dev:battle:raid)
	if type(scene) == "string" and scene ~= "" and SCENARIOS[scene] then
		SCENARIOS[scene](arg)
		if pg then
			pg:SetAttribute("NC_Dev", true)
		end
		advance(1.5)
		return
	end
	if pg then
		pg:SetAttribute("NC_Dev", true)
	end
	advance(1)
	if type(Dev.Open) == "function" then
		Dev.Open()
	end
	advance(0.8)
end)

-- (playtest 2026-11-28, pt-a) toasts:long: four of the playtest's long toasts with Roblox's clamped wrapped lines
-- (Mock.ClampWrappedLines, finding C1); toasts:<scenario>[:<a>[:<b>[:<c>]]]: that scenario first, then the four toasts
-- over it (C7: toasts:dungeon:run, toasts:battle:ring:next8, toasts:garden, toasts:feed); toasts:fight[:<round>[:start]] and
-- toasts:burst[:<seconds>[:card]] (review 2 and 3) below
scenario("toasts", function(over, a, b, c)
	if over == "long" then
		Mock.ClampWrappedLines = true
		for _, t in ipairs({ { "You're in the Easy climb! Press Leave to step out.", "info" }, { "Put pets in your Pet Garden: they eat and pop out rainbow coins!", "good" },
			{ "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index.", "token" }, { "Mallow Kitten is working in your Garden! It left your side: one job at a time.", "bad" } }) do
			toClient("Notify", t[1], t[2], 8)
			advance(0.15)
		end
		advance(0.9)
		return
	elseif over == "fight" then
		-- (C7 review 2) toasts:fight[:<round>]: a ring fight (battle:ring:fight<round>), then the round's start toast as the
		-- server sends it and a level-up toast, three lines each on a phone, with Roblox's clamped wrapped lines
		SCENARIOS.battle("ring", "fight" .. tostring(tonumber(a) or 1))
		Mock.ClampWrappedLines = true
		if b == "start" then
			-- (held-calls TOUCHWORDS) toasts:fight:<round>:start: the round's start toast alone, 8 s, so it can be read in a
			-- still (a phone reads it without the key list: "Champion Ring, round 1: Obsidian Phoenix!")
			toClient("Notify", "Champion Ring, round 1: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash", "info", 8)
			advance(0.9)
			return
		end
		toClient("Notify", "Champion Ring, round 1: Obsidian Phoenix! F = target, E = element, Q = special, Shift = dash", "info", 4)
		advance(0.15)
		toClient("Notify", "Stormfang reached Lv 5! Power 101, Health 573, Speed 273", "good", 8)
		advance(0.9)
		return
	elseif over == "burst" then
		-- (C7 review 3) toasts:burst[:<seconds>[:card]]: a ring round won with a player's full HUD (Cash, Gems, Tokens): its
		-- three level-ups and "Round 3 won!" in one tick with the round's End (the between-round card; "card": the card
		-- first), the intermission, the next round's fight, then <seconds> more (a time-lapse of the toasts that waited);
		-- toasts:burst:i<seconds>: <seconds> into the intermission instead (the card up); a third part "tokens": the round's
		-- toast with the tokens BattleService adds to a round that pays them (three lines: it no longer fits above the Leave)
		local Cfg = req("shared/Config", true)
		LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Cash) or "Cash", 48200)
		LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Gems) or "Gems", 320)
		SCENARIOS.battle("ring", "fight3")
		Mock.ClampWrappedLines = true
		local function burst()
			for _, t in ipairs({ { "Stormfang reached Lv 4! Power 91, Health 517, Speed 254", 5 }, { "Obsidian Phoenix reached Lv 4! Power 84, Health 461, Speed 237", 5 },
				{ "Magma Cub reached Lv 4! Power 84, Health 503, Speed 152", 5 },
				{ "Round 3 won! +$279, +79 XP (new record: x3 Cash!)" .. (c == "tokens" and " +100 Tokens" or ""), 4 } }) do
				toClient("Notify", t[1], "good", t[2])
			end
		end
		local function won()
			LocalPlayer:SetAttribute("InBattle", "dump_battle")
			toClient("BattleState", "End", { BattleId = "dump_battle", Mode = "Ring", Outcome = "Win", Won = true, Spectator = false, Reason = "Wipe",
				Rewards = { Won = true, Next = 4, Round = 3, Cash = 279, Xp = 79, Tokens = 0, Record = true, LevelUps = 3 } }, "dump_battle")
			advance(0.1)
		end
		if b == "card" then
			won()
			burst()
		else
			burst()
			won()
		end
		local mid = type(a) == "string" and tonumber(a:match("^i([%d%.]+)$")) or nil
		if mid then
			advance(math.max(0, mid - 0.1))
			return
		end
		local BCat = req("shared/BattleCatalog", true)
		advance(math.max(0.1, ((BCat and type(BCat.Ring) == "table" and tonumber(BCat.Ring.Intermission)) or 3) - 0.1))
		SCENARIOS.battle("ring", "fight4")
		advance(math.max(0, (tonumber(a) or 0) - 1.5))
		return
	elseif over and over ~= "" and SCENARIOS[over] then
		SCENARIOS[over](a, b, c)
	end
	toClient("Notify", "Welcome back to Nimbus Climb!", "info", 8)
	advance(0.15)
	toClient("Notify", "Checkpoint 2/4 reached!", "good", 8)
	advance(0.15)
	toClient("Notify", "Not enough cloud tokens", "bad", 8)
	advance(0.15)
	toClient("Notify", "+25 cloud tokens", "token", 8)
	advance(0.9)
end)

-- Phase 3 UI (the Pets window, ArenaController): a profile with a battle team, trophies and trial
-- progress, then one view. arena:team | team4 (Prestige 1: four slots) | newteam (empty presets) | trials[:<level>] |
-- duels | raid | leaders | side (no window: a duel invite, the queue and the Double Rewards countdown)
scenario("arena", function(view, arg)
	local snap = snapshot()
	local owned = {}
	for id in pairs(snap.Pets or {}) do
		owned[#owned + 1] = id
	end
	table.sort(owned)
	local levels = {}
	for i, id in ipairs(owned) do
		levels[id] = { Level = 1 + (i * 7) % 18, Xp = 0 }
	end
	snap.PetLevels = levels
	view = tostring(view or "team"):lower()
	local prestige = (view == "team4") and 1 or 0
	snap.Home = { Level = 12, Prestige = prestige, Stations = { Press1 = 2, Collector = 1, Garden = 1 }, Garden = { owned[5] or "" }, Gym = {}, CollectorCash = 0 }
	local team = {}
	if view ~= "newteam" then
		team = { owned[3], owned[9], owned[12] }
		if prestige > 0 then
			team[4] = owned[14]
		end
	end
	snap.Teams = { Presets = { team, { owned[1], owned[2] }, {} }, Active = 1, Slots = prestige > 0 and 4 or 3 }
	local cleared = {}
	for level = 1, 6 do
		cleared[level] = true
	end
	snap.Battle = { Trophies = 340, TrialBest = 6, TrialCleared = cleared, Raids = 2, RaidBestDamage = 5400, PvPWins = 9, PvPLosses = 4, EventPets = {} }
	toClient("ProfileSync", snap)
	advance(0.4)
	local leaders = {
		{ UserId = 501, Name = "StormChaser", Trophies = 1210 },
		{ UserId = 502, Name = "CloudyKnight", Trophies = 980 },
		{ UserId = LocalPlayer.UserId, Name = LocalPlayer.Name, Trophies = 340 },
		{ UserId = 503, Name = "PuddleFan", Trophies = 220 },
		{ UserId = 504, Name = "Mochi", Trophies = 90 },
	}
	local raidOpen = view == "raid" or view == "side"
	local state = {
		Next = (view == "side") and { Kind = "DoubleRewards", Name = "Double Rewards", StartsIn = 95, Announced = true }
			or { Kind = "BossRaid", BossId = "storm_titan", Name = "Storm Titan", StartsIn = raidOpen and 1180 or 95 },
		Raid = raidOpen and { Active = true, BossId = "lava_golem", Name = "Lava Golem", BattleId = "R1", FloorTier = "High", FloorHiddenIn = 0, NextBoss = "storm_titan", NextBossIn = 1180, Closed = { Starter = 41 },
			Fights = { High = { Tier = "High", Floor = true, Players = 3, Hp = 61000, MaxHp = 90000, EndsIn = 214 }, Mid = { Tier = "Mid", Floor = false, Players = 2, Hp = 20000, MaxHp = 40000, EndsIn = 120 } } } or nil,
		Double = { Active = view == "leaders", EndsIn = 1800 },
		Leaderboard = leaders,
	}
	toClient("ArenaState", state)
	if view == "duels" and type(Mock.AddPlayer) == "function" then
		-- two more players in the server to challenge
		pcall(Mock.AddPlayer, "StormChaser", 501)
		pcall(Mock.AddPlayer, "CloudyKnight", 502)
	end
	if view == "side" or view == "duels" then
		toClient("BattleState", "Lobby", {
			Queue = { Queued = view == "side", Waiting = 2, Seconds = 14 },
			Invites = { { FromUserId = 501, FromName = "StormChaser", Trophies = 1210, Power = 1380, ExpiresIn = 24 } },
			Sent = view == "duels" and { ToUserId = 502, ToName = "CloudyKnight", ExpiresIn = 18 } or nil,
		})
	end
	advance(0.4)
	if view == "team" or view == "team4" or view == "newteam" then
		toClient("OpenPanel", "Team", {})
	elseif view == "trials" then
		toClient("OpenPanel", "Trials", { Level = tonumber(arg) or 7 })
	elseif view == "duels" then
		toClient("OpenPanel", "Arena", { Tab = "Duels" })
	elseif view == "raid" then
		toClient("OpenPanel", "Arena", { Tab = "Raid" })
	elseif view == "leaders" then
		toClient("OpenPanel", "Arena", { Tab = "Leaderboard" })
	end
	advance(2.5)
end)

-- Phase 3 battle HUD (BattleController): a real BattleSim (shared/BattleSim.lua) is stepped at 10 Hz here and its
-- Start / Snapshot / Events / End go to the client through BattleState, the way BattleService sends them.
--   battle[:<trial|duel|raid|spectate>[:<fight|ready|retreat|result|lost|overtime>]], battle:ring:<fight|next|result|record><round>
local function battleTeam(count, skip)
	local PetCatalog = req("shared/PetCatalog", true)
	local out, kinds = {}, {}
	skip = skip or 0
	if not PetCatalog or type(PetCatalog.Pets) ~= "table" then
		return out
	end
	for _, def in ipairs(PetCatalog.Pets) do
		local sp = type(def.Special) == "table" and def.Special.Kind or nil
		if sp and def.Role == "Combat" and not kinds[sp] and def.Rarity ~= "Secret" and not def.EventOnly then
			if skip > 0 then
				skip = skip - 1
			else
				kinds[sp] = true
				out[#out + 1] = { Key = def.Id, PetId = def.Id, Level = 8 + #out * 3, Tier = "Normal", Slot = #out + 1 }
				if #out >= count then
					break
				end
			end
		end
	end
	return out
end

local function denseSnapshot(sim, id)
	local snap = sim:Snapshot()
	snap.BattleId = id
	local units, top = {}, 0
	for k in pairs(snap.Units) do
		if k > top then
			top = k
		end
	end
	for k = 1, top do
		units[k] = snap.Units[k] or { x = 0, z = 0, hp = 0, state = 5, meter = 0 }
	end
	snap.Units = units
	return snap
end

scenario("battle", function(mode, phase)
	mode = (mode and mode ~= "") and mode:lower() or "trial"
	phase = (phase and phase ~= "") and phase:lower() or "fight"
	local BC = req("client/Controllers/BattleController", true)
	local Sim = req("shared/BattleSim", true)
	if not BC or not Sim then
		fail("BattleController / BattleSim missing")
	end
	local me = LocalPlayer.UserId
	local spectate = mode == "spectate"
	local simMode = (mode == "raid") and "Raid" or ((mode == "duel" or spectate) and "Duel" or (mode == "ring" and "Ring" or "Trial"))
	local setup = { Mode = simMode, Seed = 11, Id = "dump_battle" }
	local ringRound = tonumber(phase:match("(%d+)$")) or 8
	phase = phase:gsub("%d+$", "")
	local myPets = battleTeam(mode == "raid" and 4 or 3)
	if simMode == "Duel" then
		setup.Teams = {
			{ Owner = spectate and 77 or me, Side = 1, Pets = myPets },
			{ Owner = 78, Side = 2, Pets = battleTeam(3, 3) },
		}
	elseif simMode == "Raid" then
		setup.Teams = {
			{ Owner = me, Side = 1, Pets = myPets },
			{ Owner = 77, Side = 1, Pets = battleTeam(3, 2) },
			{ Owner = 78, Side = 1, Pets = battleTeam(3, 4) },
		}
		setup.Boss = "storm_titan"
	elseif simMode == "Ring" then
		local BCat = req("shared/BattleCatalog", true)
		local champ = BCat.ChampionTeam(ringRound, 7)
		for _, p in ipairs(myPets) do
			p.Level = p.Level + 12
			p.Xp, p.XpNext = 300, 4000
		end
		myPets[2].Evo = 1
		setup.Teams = { { Owner = me, Side = 1, Pets = myPets }, champ }
		setup.Round, setup.Zone, setup.TimeLimit = ringRound, { X = 44, Z = 44 }, 90
		setup.RingChamp = champ.Champion
	else
		setup.Teams = { { Owner = me, Side = 1, Pets = myPets } }
		setup.Trial = 7
	end
	local sim, why = Sim.new(setup)
	if not sim then
		fail("BattleSim.new failed: " .. tostring(why))
	end
	local id = "dump_battle"
	local zoneCF = CFrame.new(0, 300, 0)
	local d = sim:Describe()
	d.BattleId = id
	d.Zone = { CFrame = zoneCF, Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
	d.Names = { [tostring(me)] = LocalPlayer.Name, ["77"] = "Buddy", ["78"] = "Rival" }
	d.Side = spectate and 0 or 1
	d.Spectator = spectate
	d.T = sim:Time()
	if simMode == "Trial" then
		d.Trial = { Level = 7, Name = "Ember Ridge", Chapter = 2, MiniBoss = false }
	end
	if simMode == "Ring" then
		local ch = setup.RingChamp or {}
		d.Ring = { Round = ringRound, Best = 12, Start = 1, Champion = { PetId = ch.PetId, Level = ch.Level, Tier = ch.Tier, Boss = ch.Boss == true, Name = ch.Name } }
	end
	if spectate then
		LocalPlayer:SetAttribute("InBattle", nil)
	else
		LocalPlayer:SetAttribute("InBattle", id)
	end
	toClient("BattleState", "Start", d, id)
	local seconds = ({ fight = 6, ready = 5, retreat = 5, result = 9, lost = 9 })[phase] or 6
	if simMode == "Ring" then
		seconds = (phase == "fight") and 1.5 or 3
	end
	if simMode == "Raid" then
		seconds = seconds + 6
	end
	local steps = floor(seconds / 0.1)
	for i = 1, steps do
		local evs = sim:Step(0.1)
		if #evs > 0 then
			toClient("BattleState", "Events", evs, id)
		end
		toClient("BattleState", "Snapshot", denseSnapshot(sim, id), id)
		advance(0.1)
		if phase == "retreat" and i == steps - 12 then
			sim:Command(me, "Retreat")
		end
	end
	if phase == "ready" then
		-- full meters on the first two pets (white-box: a render of the lit SPECIAL buttons)
		for _, u in ipairs(sim.units or {}) do
			if u.owner == me and (u.slot == 1 or u.slot == 2) then
				u.meter = 100
			end
		end
		for _ = 1, 3 do
			local evs = sim:Step(0.1)
			if #evs > 0 then
				toClient("BattleState", "Events", evs, id)
			end
			toClient("BattleState", "Snapshot", denseSnapshot(sim, id), id)
			advance(0.1)
		end
		advance(0.2)
	end
	if simMode == "Ring" and (phase == "next" or phase == "result" or phase == "record") then
		LocalPlayer:SetAttribute("InBattle", id)
		toClient("BattleState", "End", { BattleId = id, Mode = "Ring", Outcome = "Win", Won = true, Spectator = false, Reason = "Wipe",
			Rewards = { Won = true, Next = ringRound + 1, Round = ringRound, Cash = phase == "record" and 1284 or 428, Xp = 20 + 6 * ringRound, Tokens = 0, Record = phase == "record", LevelUps = 0 } }, id)
		advance(phase == "next" and 0.9 or 0.5)
		if phase == "result" or phase == "record" then
			toClient("BattleState", "End", { BattleId = id, Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Forfeit", Round = ringRound,
				Rewards = { Won = false, Final = true, Round = ringRound, Cash = 0, Xp = 0, LevelUps = 2,
					Run = { Wins = ringRound, Cash = 2571, Xp = 806, Tokens = phase == "record" and 100 or 0, Round = ringRound, Start = 1, Record = phase == "record" and ringRound or nil, Best = 12 } } }, id)
			advance(0.8)
		end
		return
	end
	if phase == "overtime" then
		toClient("BattleState", "Events", { { type = "Overtime", at = 75, perSecond = 0.15 } }, id)
		for _ = 1, 5 do
			local evs = sim:Step(0.1)
			if #evs > 0 then
				toClient("BattleState", "Events", evs, id)
			end
			toClient("BattleState", "Snapshot", denseSnapshot(sim, id), id)
			advance(0.1)
		end
	end
	if phase == "result" or phase == "lost" then
		local won = phase == "result"
		local rewards
		if simMode == "Raid" then
			rewards = { Tokens = 420, Gems = won and 5 or 0, Xp = 180, Trophies = 0, LevelUps = 2, Tier = won and "Gold" or "Bronze", Share = 0.34, Damage = 5120, EventPet = nil }
		elseif simMode == "Duel" then
			rewards = { Tokens = won and 60 or 20, Gems = 0, Xp = 50, Trophies = won and 25 or -15, LevelUps = 0 }
		else
			rewards = { Tokens = won and 150 or 0, Gems = won and 10 or 0, Xp = won and 90 or 0, Trophies = 0, LevelUps = won and 1 or 0, FirstClear = won, Level = 7 }
		end
		LocalPlayer:SetAttribute("InBattle", nil)
		toClient("BattleState", "End", {
			BattleId = id, Mode = simMode, Outcome = won and "Win" or "Loss", Won = won, Spectator = false,
			Reason = won and (simMode == "Raid" and "BossDown" or "Wipe") or (simMode == "Raid" and "Timeout" or "Wipe"),
			Rewards = rewards,
		}, id)
		advance(0.8)
	end
end)

----------------------------------------------------------------------
-- the widget gallery: one cell per feature the renderer draws, with known values (render_gui.py gallery and
-- tools/smoke_polish_guitool.lua check the tool against it). Built into PlayerGui as the ScreenGui RenderGallery.
----------------------------------------------------------------------
local NAVY = Color3.fromRGB(24, 34, 78)
local WHITE = Color3.fromRGB(255, 255, 255)

local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent, scale, offset)
	return make("UICorner", { CornerRadius = UDim.new(scale, offset) }, parent)
end

local function label(parent, text, size, props)
	local l = make("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = text,
		TextSize = size,
		Font = Enum.Font.GothamBold,
		TextColor3 = WHITE,
		Size = UDim2.new(1, 0, 1, 0),
	}, parent)
	for k, v in pairs(props or {}) do
		l[k] = v
	end
	return l
end

local function buildGallery()
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("RenderGallery")
	if old then
		old:Destroy()
	end
	local gui = make("ScreenGui", { Name = "RenderGallery", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 50,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local area = Vector2.new(vp.X, vp.Y - (Mock.TopInset or 0))
	local root = make("Frame", { Name = "Cells", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(1896, 960) }, gui)
	make("UIScale", { Scale = math.min(1, (area.X - 24) / 1896, (area.Y - 24) / 960) }, root)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(306, 228), CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder }, root)
	local cells = {}
	local function cell(name, caption)
		local c = make("Frame", { Name = name, LayoutOrder = #cells + 1, BackgroundColor3 = Color3.fromRGB(30, 40, 80),
			BackgroundTransparency = 0.15, BorderSizePixel = 0 }, root)
		corner(c, 0, 12)
		label(c, caption, 16, { Name = "Caption", Position = UDim2.new(0, 8, 1, -32), Size = UDim2.new(1, -16, 0, 26),
			TextWrapped = true, TextStrokeTransparency = 0.4 })
		local demo = make("Frame", { Name = "Demo", BackgroundTransparency = 1, BorderSizePixel = 0,
			Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -48) }, c)
		cells[#cells + 1] = c
		return demo
	end
	local centre = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }
	local function centred(className, size, props, parent)
		local p = { AnchorPoint = centre.AnchorPoint, Position = centre.Position, Size = size, BorderSizePixel = 0 }
		for k, v in pairs(props or {}) do
			p[k] = v
		end
		return make(className, p, parent)
	end

	-- 1 corner + border stroke
	local d = cell("Corner", "UICorner 16 + Border UIStroke 4")
	local f = centred("Frame", UDim2.fromOffset(170, 100), { Name = "Box", BackgroundColor3 = Color3.fromRGB(238, 126, 176) }, d)
	corner(f, 0, 16)
	make("UIStroke", { Color = NAVY, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	-- 2 vertical gradient
	d = cell("GradientV", "UIGradient 90: white to navy")
	f = centred("Frame", UDim2.fromOffset(170, 100), { Name = "Box", BackgroundColor3 = WHITE }, d)
	corner(f, 0, 12)
	make("UIGradient", { Color = ColorSequence.new(WHITE, NAVY), Rotation = 90 }, f)
	-- 3 horizontal gradient with transparency
	d = cell("GradientT", "UIGradient 0: transparency 0 to 1")
	f = centred("Frame", UDim2.fromOffset(170, 100), { Name = "Box", BackgroundColor3 = Color3.fromRGB(90, 158, 234) }, d)
	corner(f, 0, 12)
	make("UIGradient", { Transparency = NumberSequence.new(0, 1), Rotation = 0 }, f)
	-- 4 rotation
	d = cell("Rotation", "Rotation 30 (children turn too)")
	f = centred("Frame", UDim2.fromOffset(96, 96), { Name = "Box", Rotation = 30, BackgroundColor3 = Color3.fromRGB(244, 196, 78) }, d)
	corner(f, 0, 12)
	make("UIStroke", { Color = NAVY, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	label(f, "30", 34, { Name = "Text", TextColor3 = NAVY, Font = Enum.Font.FredokaOne })
	-- 5 TextScaled + constraint
	d = cell("Scaled", "TextScaled, MaxTextSize 28")
	f = centred("TextLabel", UDim2.fromOffset(240, 70), { Name = "Box", BackgroundColor3 = Color3.fromRGB(64, 84, 142),
		Text = "Scaled to fit", TextScaled = true, Font = Enum.Font.FredokaOne, TextColor3 = WHITE }, d)
	make("UITextSizeConstraint", { MaxTextSize = 28, MinTextSize = 10 }, f)
	-- 6 wrapping + padding
	d = cell("Wrapped", "Wrapped, Left / Top, UIPadding 8")
	f = centred("TextLabel", UDim2.fromOffset(250, 110), { Name = "Box", BackgroundColor3 = Color3.fromRGB(226, 234, 246),
		Text = "Long text wraps on spaces inside its box, starting at the top left corner.", TextWrapped = true, TextSize = 18,
		Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(30, 40, 82), TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top }, d)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8) }, f)
	-- 7 truncation
	d = cell("Truncate", "TextTruncate AtEnd")
	f = centred("TextLabel", UDim2.fromOffset(230, 36), { Name = "Box", BackgroundColor3 = Color3.fromRGB(64, 84, 142),
		Text = "This text is far too long for its box", TextSize = 20, Font = Enum.Font.GothamBold, TextColor3 = WHITE,
		TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left }, d)
	-- 8 rich text
	d = cell("Rich", "RichText font colours")
	centred("TextLabel", UDim2.fromOffset(270, 40), { Name = "Box", BackgroundTransparency = 1, RichText = true, TextSize = 22,
		Font = Enum.Font.GothamBold, TextColor3 = WHITE,
		Text = 'Rich <font color="#ff6070">red</font> and <font color="rgb(90,220,130)">green</font> &amp; more' }, d)
	-- 9 typewriter
	d = cell("Typewriter", "MaxVisibleGraphemes 6")
	centred("TextLabel", UDim2.fromOffset(270, 40), { Name = "Box", BackgroundTransparency = 1, TextSize = 26,
		Font = Enum.Font.FredokaOne, TextColor3 = WHITE, Text = "Typewriter text", MaxVisibleGraphemes = 6 }, d)
	-- 10 list layout of auto-sized pills
	d = cell("List", "UIListLayout + AutomaticSize X pills")
	local row = centred("Frame", UDim2.fromOffset(280, 40), { Name = "Row", BackgroundTransparency = 1 }, d)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }, row)
	for i, text in ipairs({ "A", "Pill", "Longer pill" }) do
		local pill = make("TextLabel", { Name = "Pill" .. i, LayoutOrder = i, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 34), BackgroundColor3 = Color3.fromRGB(96, 196, 108), BorderSizePixel = 0, Text = text,
			TextSize = 20, Font = Enum.Font.FredokaOne, TextColor3 = WHITE }, row)
		corner(pill, 0.5, 0)
		make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, pill)
	end
	-- 11 grid layout
	d = cell("Grid", "UIGridLayout 60 x 50, padding 6")
	local grid = centred("Frame", UDim2.fromOffset(192, 106), { Name = "Grid", BackgroundTransparency = 1 }, d)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(60, 50), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i = 1, 6 do
		local c = make("TextLabel", { Name = "Cell" .. i, LayoutOrder = i, BackgroundColor3 = Color3.fromHSV((i - 1) / 6, 0.55, 0.9),
			BorderSizePixel = 0, Text = tostring(i), TextSize = 22, Font = Enum.Font.FredokaOne, TextColor3 = NAVY }, grid)
		corner(c, 0, 8)
	end
	-- 12 scrolling frame
	d = cell("Scroll", "ScrollingFrame: clips + scroll bar")
	local sf = centred("ScrollingFrame", UDim2.fromOffset(220, 120), { Name = "List", BackgroundColor3 = Color3.fromRGB(20, 28, 60),
		CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8,
		ScrollBarImageColor3 = Color3.fromRGB(176, 212, 244), CanvasPosition = Vector2.new(0, 30) }, d)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	for i = 1, 6 do
		label(sf, "Row " .. i, 18, { Name = "Row" .. i, LayoutOrder = i, Size = UDim2.new(1, -12, 0, 30), BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromRGB(64, 84, 142) })
	end
	-- 13 canvas group
	d = cell("Group", "CanvasGroup, transparency 0.5")
	local cg = centred("CanvasGroup", UDim2.fromOffset(170, 100), { Name = "Box", GroupTransparency = 0.5,
		BackgroundColor3 = Color3.fromRGB(228, 90, 92) }, d)
	corner(cg, 0, 16)
	make("Frame", { Name = "Bar", BackgroundColor3 = WHITE, BorderSizePixel = 0, Position = UDim2.new(0, -20, 0.6, 0),
		Size = UDim2.new(1, 40, 0, 20) }, cg)
	label(cg, "50%", 30, { Name = "Text", Font = Enum.Font.FredokaOne, Size = UDim2.new(1, 0, 0.6, 0) })
	-- 14 image + viewport placeholders
	d = cell("Media", "ImageLabel + ViewportFrame")
	make("ImageLabel", { Name = "Image", BackgroundTransparency = 1, Image = "rbxassetid://1234567", Position = UDim2.new(0.5, -126, 0.5, -55),
		Size = UDim2.fromOffset(110, 110) }, d)
	local vf = make("ViewportFrame", { Name = "Viewport", BackgroundColor3 = Color3.fromRGB(176, 212, 244), BorderSizePixel = 0,
		Position = UDim2.new(0.5, 16, 0.5, -55), Size = UDim2.fromOffset(110, 110) }, d)
	corner(vf, 0, 12)
	local model = make("Model", { Name = "DemoPet" }, vf)
	make("Part", { Name = "Body", Size = Vector3.new(2, 2, 2), Anchored = true }, model)
	-- 15 legacy border
	d = cell("Border", "BorderSizePixel 3 (no UICorner)")
	centred("Frame", UDim2.fromOffset(170, 90), { Name = "Box", BackgroundColor3 = Color3.fromRGB(226, 234, 246), BorderSizePixel = 3,
		BorderColor3 = Color3.fromRGB(96, 196, 108) }, d)
	-- 16 UIScale
	d = cell("Scale", "UIScale 1.5: 20 px text -> 30 px")
	local holder = centred("Frame", UDim2.fromOffset(120, 44), { Name = "Holder", BackgroundColor3 = Color3.fromRGB(64, 84, 142) }, d)
	corner(holder, 0, 10)
	make("UIScale", { Scale = 1.5 }, holder)
	local scaledText = label(holder, "Scaled", 20, { Name = "Text", Font = Enum.Font.FredokaOne })
	make("UIStroke", { Color = NAVY, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, scaledText)
	-- 17 text outline
	d = cell("Outline", "Contextual UIStroke 3 on text")
	local outline = centred("TextLabel", UDim2.fromOffset(250, 60), { Name = "Box", BackgroundTransparency = 1, Text = "Outline",
		TextSize = 44, Font = Enum.Font.FredokaOne, TextColor3 = Color3.fromRGB(250, 224, 132), TextStrokeTransparency = 0 }, d)
	make("UIStroke", { Color = NAVY, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, outline)
	-- 18 ZIndex
	d = cell("ZIndex", "ZIndex 2 (red) over a later sibling")
	f = make("Frame", { Name = "Red", ZIndex = 2, BackgroundColor3 = Color3.fromRGB(228, 90, 92), BorderSizePixel = 0,
		Position = UDim2.new(0.5, -90, 0.5, -45), Size = UDim2.fromOffset(110, 70) }, d)
	corner(f, 0, 10)
	f = make("Frame", { Name = "Blue", ZIndex = 1, BackgroundColor3 = Color3.fromRGB(90, 158, 234), BorderSizePixel = 0,
		Position = UDim2.new(0.5, -30, 0.5, -20), Size = UDim2.fromOffset(110, 70) }, d)
	corner(f, 0, 10)
	-- 19 emoji + symbols
	d = cell("Glyphs", "Emoji and symbols")
	centred("TextLabel", UDim2.fromOffset(270, 50), { Name = "Box", BackgroundTransparency = 1, TextSize = 30, Font = Enum.Font.FredokaOne,
		TextColor3 = WHITE, Text = "\240\159\142\146 Bag \226\152\129 \226\152\133 \226\153\165" }, d)
	-- 20 pill corner (scale radius) + hidden subtree
	d = cell("Pill", "CornerRadius (0.5, 0) = pill")
	f = centred("Frame", UDim2.fromOffset(200, 50), { Name = "Box", BackgroundColor3 = Color3.fromRGB(160, 130, 232) }, d)
	corner(f, 0.5, 0)
	local hidden = make("Frame", { Name = "Hidden", Visible = false, Size = UDim2.fromOffset(40, 40) }, f)
	make("Frame", { Name = "InsideHidden", Size = UDim2.fromOffset(20, 20) }, hidden)
	gui.Parent = pg
	return gui
end

-- (kit B, U2) the SignKit gallery: every Signboard part and every PixelIcon at 18, 27 and 36 px, built into PlayerGui as the
-- ScreenGui SignKitGallery (design px of a 1080p screen under one UIScale that fits the screen). No game UI.
-- (hc-pc, WAVE_hc-pc.md section 2) the shared piece of the PC round keys alone, at the screen's own step: the corner ring of
-- owner decision 92 at its places (ready, waiting, wanted, KO), the walking menu's keys, and a row of every cap. No game UI.
local function buildPcKeys()
	local RK = req("client/UI/RoundKey")
	local KT = req("client/UI/KeyTag")
	local Sg = req("shared/Theme").Sign
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local gui = make("ScreenGui", { Name = "PcKeys", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local desk = RK.Desk(vp.Y)
	local s = desk.S
	local function key(name, cx, cy, du, o, state, tag)
		local d = du * s
		local k = RK.New(gui, { Name = name, D = d, Tap = d, Cell = desk.Cell, TextPx = desk.Text, CountAlone = true, Role = o.Role, Icon = o.Icon, IconPx = 18 * s, Own = o.Own, View = o.View })
		k:Place(cx, cy)
		k:Set(state or {})
		if tag then
			tag.Desk = desk
			KT.New(k, tag)
		end
		return k
	end
	local W, H = vp.X, vp.Y
	-- the corner ring: { name, u from the right edge, u from the foot, disc u }
	key("Q", W - 48 * s, H - 52 * s, 48, { Role = Sg.Gold, Icon = "star" }, { Meter = 0.55 }, { Text = "Q" })
	key("E", W - 104 * s, H - 48 * s, 40, { Role = Sg.Sky, Icon = "bolt" }, { Look = "wait", Count = "4", Lit = 3 }, { Text = "E" })
	key("DASH", W - 48 * s, H - 106 * s, 36, { Role = Sg.Sky, Icon = "dash" }, { Look = "want", Halo = true }, { Text = "Shift", Over = true })
	key("F", W - 100 * s, H - 100 * s, 36, { Role = Sg.Red, Icon = "target" }, {}, { Text = "F" })
	key("H2", W - 154 * s, H - 46 * s, 36, { Role = Sg.Grass, View = true }, { Look = "wait", Count = "12", Lit = 5 }, { Text = "2", Swap = "on" })
	key("H1", W - 202 * s, H - 46 * s, 36, { Role = Sg.Grass, View = true }, { Look = "ko", Count = "KO" }, { Text = "1", Swap = "off" })
	key("CHEER", W - 248 * s, H - 44 * s, 32, { Role = Sg.Gold, Icon = "heart" }, {}, { Text = "C" })
	key("R", W - 304 * s, H - 44 * s, 32, { Role = Sg.Red, Icon = "down" }, {}, { Text = "R" })
	-- the walking menu's column and Gift
	local y0 = 2 * math.floor((0.54 * 720 - 84) / 2 + 0.5)
	for i, m in ipairs({ { "Pets", "paw", "P" }, { "Index", "book", "B" }, { "Home", "house", "H" }, { "Stats", "stats", "M" } }) do
		local k = key("Menu_" .. m[1], (20 + 18) * s, (y0 + (i - 1) * 44 + 18) * s, 36, { Role = Sg.StoneLip, Icon = m[2], Own = true }, i == 3 and { Badge = "pay", Halo = true } or (i == 2 and { Look = "on" } or {}), { Text = m[3] })
		local w = RK.Word(gui, m[1], desk)
		w.Root.Position = UDim2.fromOffset((20 + 36 + 6) * s, (y0 + (i - 1) * 44 + 8) * s)
	end
	key("Gift", W - (12 + 16) * s, (58 + (12 + 22 + 14 + 16) * s), 32, { Role = Sg.Roof, Icon = "gift", Own = true }, { Badge = "bang", Lit = 5 }, { Text = "G" })
	-- every cap in a row: a letter on each disc size, the wide ones, a gamepad's names
	local x = 220 * s
	for _, c in ipairs({ { 32, { Text = "C" } }, { 36, { Text = "F" } }, { 40, { Text = "E" } }, { 48, { Text = "Q" } }, { 36, { Text = "Shift", Over = true } }, { 36, { Text = "1", Swap = "on" } },
		{ 36, { Text = "2", Swap = "off" } }, { 36, { Text = "RB" } }, { 36, { Icon = "down" } }, { 36, { Text = "LB", Swap = "on" } } }) do
		key("Cap", x, 200 * s, c[1], { Role = Sg.Sky, Icon = "dash" }, {}, c[2])
		x = x + 72 * s
	end
	gui.Parent = pg
end

local function buildSignKitGallery()
	local SK = req("shared/SignKit")
	local PI = req("shared/PixelIcon")
	local Theme = req("shared/Theme")
	local Sg = Theme.Sign
	local brown = Theme.TextOn("Stone")
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local gui = make("ScreenGui", { Name = "SignKitGallery", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 50,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local area = Vector2.new(vp.X, vp.Y - (Mock.TopInset or 0))
	local root = make("Frame", { Name = "Sheet", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(1896, 1040) }, gui)
	make("UIScale", { Scale = math.min(1, (area.X - 24) / 1896, (area.Y - 16) / 1040) }, root)
	local function caption(parent, text, x, y, w, color)
		local l = Theme.Label(text, "Label", { Size = 16, Color = color or brown })
		l.Name = "Caption"
		l.Position = UDim2.fromOffset(x, y)
		l.Size = UDim2.fromOffset(w or 400, 20)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = parent
		return l
	end
	local function icon(slot, name, px, colour)
		local i = PI.New(slot, name, px, colour)
		if i then
			i.AnchorPoint = Vector2.new(0.5, 0.5)
			i.Position = UDim2.fromScale(0.5, 0.5)
		end
		return i
	end

	-- 1 a window: awning roof (fixed width, a little wider than the window), header with the icon square, wood, stone
	local win = make("Frame", { Name = "Window", BackgroundTransparency = 1, Position = UDim2.fromOffset(30, 6), Size = UDim2.fromOffset(900, 580) }, root)
	local head, plate = SK.Header(win, { Title = "PETS", Y = 14, IconSlot = true, Reserve = 64 })
	icon(plate.IconSlot, "paw", 27, Theme.TextOn("Gold"))
	local close = SK.Plank(plate, { Style = "Red", Width = 48, Height = 48, IconSlot = true, Text = "",
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Name = "Close" })
	icon(close.Block.Face.IconSlot, "x", 18, Color3.new(1, 1, 1))
	SK.Roof(win, { Width = 920, ZIndex = 4 })
	local wood = SK.Frame(win, { Y = 14 + head.Size.Y.Offset, Height = 580 - 14 - head.Size.Y.Offset })
	local body = SK.Body(wood)
	caption(body, "PLANKS AT REST: stone, grass (the one main action), gold (selected), red, disabled, navy", 18, 12, 860)
	local x = 18
	for _, p in ipairs({ { "Stone", "Feed", 140, "apple" }, { "Grass", "Put in team", 200, "plus" }, { "Gold", "A", 60 }, { "Red", "Release", 130 },
		{ "Off", "Locked", 120 }, { "Navy", "Travel", 140, "arrow" } }) do
		local pl = SK.Plank(body, { Style = p[1], Text = p[2], Width = p[3], IconSlot = p[4] ~= nil, Position = UDim2.fromOffset(x, 40), Name = "Plank" .. p[1] })
		if p[4] then
			local look = SK.Styles[p[1]]
			icon(pl.Block.Face.IconSlot, p[4], 18, look.Text)
		end
		x = x + p[3] + 10
	end
	caption(body, "HOVER lifts 2 px            PRESSED: the plank sinks 4 px, its lip shrinks to 2", 18, 110, 860)
	local hover = SK.Plank(body, { Style = "Stone", Text = "Hover", Width = 140, Position = UDim2.fromOffset(18, 140), Name = "PlankHover" })
	SK.PlankState(hover, "Hover")
	SK.Plank(body, { Style = "Grass", Text = "Rest", Width = 140, Position = UDim2.fromOffset(250, 140), Name = "PlankRest" })
	local press = SK.Plank(body, { Style = "Grass", Text = "Pressed", Width = 140, Position = UDim2.fromOffset(400, 140), Name = "PlankPress" })
	SK.PlankState(press, "Press")
	local pressRed = SK.Plank(body, { Style = "Red", Text = "Pressed", Width = 140, Position = UDim2.fromOffset(550, 140), Name = "PlankPressRed" })
	SK.PlankState(pressRed, "Press")
	caption(body, "NOTICE (a tip card)", 18, 212, 400)
	local _, nface = SK.Notice(body, { Width = 560, Height = 64, IconSlot = true, Text = "Tip: the blocks turn gold while the lobby loads.",
		Position = UDim2.fromOffset(18, 238) })
	icon(nface.IconSlot, "bulb", 27, Sg.GoldLip)
	caption(body, "BLOCK ROW 7 / 12", 18, 322, 400)
	local row = SK.BlockRow(body, { Count = 12, Position = UDim2.fromOffset(18, 348) })
	SK.FillBlocks(row, 7)
	caption(body, "ROPE", 640, 212, 80)
	SK.Rope(body, { Length = 120, Position = UDim2.fromOffset(650, 238) })
	SK.Rope(body, { Length = 120, Position = UDim2.fromOffset(700, 238), Width = 10 })

	-- 2 a hanging board (ropes, awning, header, stone body with the block row): the shape U3's loading screen takes
	local board = make("Frame", { Name = "Board", BackgroundTransparency = 1, Position = UDim2.fromOffset(980, 0), Size = UDim2.fromOffset(560, 300) }, root)
	SK.Rope(board, { Length = 70, Position = UDim2.fromOffset(110, 0) })
	SK.Rope(board, { Length = 70, Position = UDim2.fromOffset(444, 0) })
	SK.Roof(board, { Width = 580, Y = 62, ZIndex = 4 })
	SK.Header(board, { Title = "NIMBUS CLIMB", Y = 76 })
	local bwood = SK.Frame(board, { Y = 140, Height = 150 })
	local bbody = SK.Body(bwood)
	local brow = SK.BlockRow(bbody, { Count = 12, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22) })
	SK.FillBlocks(brow, 5)
	local cap = Theme.Label("Loading the lobby", "Tag", { Size = 20, Color = brown })
	cap.Name = "Caption"
	cap.Position = UDim2.fromOffset(0, 60)
	cap.Size = UDim2.new(1, 0, 0, 28)
	cap.Parent = bbody

	-- 3 the Credits gable (the owner's look, passed in as an override) beside the kit's flat awning, both fixed-size
	local roofs = make("Frame", { Name = "Roofs", BackgroundTransparency = 1, Position = UDim2.fromOffset(1580, 20), Size = UDim2.fromOffset(310, 300) }, root)
	SK.Roof(roofs, { Shape = "Gable", Width = 300, Height = 44, Slope = 52, Fascia = 9, Y = 0 })
	caption(roofs, "Credits gable (approved look)", 0, 100, 310, WHITE)
	SK.Roof(roofs, { Y = 160 })
	caption(roofs, "Kit awning (flat, fixed size)", 0, 188, 310, WHITE)

	-- 4 every PixelIcon at 18, 27 and 36 px on stone
	local names = {}
	for name in pairs(PI.Bitmaps) do
		names[#names + 1] = name
	end
	table.sort(names)
	local panel = make("Frame", { Name = "Icons", BackgroundTransparency = 1, Position = UDim2.fromOffset(30, 610), Size = UDim2.fromOffset(1836, 420) }, root)
	local iwood = SK.Frame(panel, { Height = 420 })
	local ibody = SK.Body(iwood)
	caption(ibody, "PIXEL ICONS (9 x 9) at 18 / 27 / 36 px: " .. #names .. " icons", 16, 8, 900)
	local cols = 12
	for i, name in ipairs(names) do
		local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
		local cell = make("Frame", { Name = "Cell_" .. name, BackgroundTransparency = 1, Position = UDim2.fromOffset(16 + c * 150, 40 + r * 88),
			Size = UDim2.fromOffset(140, 80) }, ibody)
		local ix = 0
		for _, px in ipairs({ 18, 27, 36 }) do
			local i2 = PI.New(cell, name, px, brown)
			if i2 then
				i2.Position = UDim2.fromOffset(ix, 36 - px)
			end
			ix = ix + px + 8
		end
		caption(cell, name, 0, 44, 140)
	end
	gui.Parent = pg
	return gui
end

-- metrics probe for the smoke test: hook a fake measure (1 em per character), read an AutomaticSize label, restore
local function probeMetrics(gui)
	local probe = make("TextLabel", { Name = "MetricsProbe", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20),
		Text = "abcdefghij", TextSize = 20, Font = Enum.Font.GothamBold, BackgroundTransparency = 1 }, gui)
	local before = probe.AbsoluteSize.X
	local ok, restore = installMetrics(function(_, text)
		return utf8len(tostring(text))
	end)
	local hooked = probe.AbsoluteSize.X
	local bounds = probe.TextBounds.X
	if ok then
		restore()
	end
	local after = probe.AbsoluteSize.X
	probe:Destroy()
	return { hooked = ok == true, before = before, during = hooked, bounds = bounds, after = after, reason = (not ok) and tostring(restore) or nil }
end

----------------------------------------------------------------------
-- portal: the world GUIs of one portal, built by the real LobbyBuilder + PortalService and mirrored flat into the
-- ScreenGui WorldMirror (no game HUD). The pixel billboard is drawn at its own size (it keeps that size on
-- screen at any distance); the eye-level countdown face (a SurfaceGui) is drawn at the size it has on this screen
-- from `distance` studs (70 degree vertical field of view, over a sketch of the gate's swirl), then at its canvas
-- size for the details.
----------------------------------------------------------------------
local FOV_HALF_TAN = math.tan(math.rad(35))
local FRIEND_DISTANCE = 36 -- studs: a friend 4 studs outside the lock walls, default camera 12.5 studs behind

local function canvasOf(gui)
	if gui:IsA("BillboardGui") then
		return gui.Size.X.Offset, gui.Size.Y.Offset
	end
	return gui.CanvasSize.X, gui.CanvasSize.Y
end

-- screen px per canvas px of a SurfaceGui seen face-on from `distance` studs
local function onScreenScale(gui, distance)
	local pps = gui.PixelsPerStud
	if gui.SizingMode ~= Enum.SurfaceGuiSizingMode.PixelsPerStud or not pps or pps <= 0 then
		pps = 50
	end
	return Mock.Viewport.Y / (2 * FOV_HALF_TAN * distance) / pps
end

-- the gate's swirl (radius 5.3 studs) and its glow ring behind a face cell `w` x `h` canvas px at `pps`
local function swirlSketch(parent, x, y, w, h, scale, pps, color)
	local r = 5.3 * pps * scale
	local swirl = make("Frame", {
		Name = "SwirlSketch",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x + w * scale / 2, y + h * scale / 2),
		Size = UDim2.fromOffset(2 * r, 2 * r),
		BackgroundColor3 = color:Lerp(WHITE, 0.35),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
	}, parent)
	corner(swirl, 0.5, 0)
	make("UIStroke", { Color = color, Thickness = max(2, 0.5 * pps * scale), Transparency = 0.1 }, swirl)
	return swirl
end

-- Multiplies every pixel quantity under `root` by `s` (sizes, positions, text sizes, strokes, corners, paddings,
-- list gaps). The mock measures AutomaticSize text without the scale of an ANCESTOR UIScale, so a scaled copy is
-- made this way instead; a text that would pass Roblox's 100 px cap keeps 100 and gets the rest as its own UIScale.
local function deepScale(root, s)
	local function u2(v)
		return UDim2.new(v.X.Scale, v.X.Offset * s, v.Y.Scale, v.Y.Offset * s)
	end
	local function ud(v)
		return UDim.new(v.Scale, v.Offset * s)
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.Size = u2(d.Size)
			d.Position = u2(d.Position)
			if isText(d) then
				local px = d.TextSize * s
				if px > 100 then
					local own = d:FindFirstChildWhichIsA("UIScale")
					if own then
						own.Scale = own.Scale * px / 100
					else
						make("UIScale", { Scale = px / 100 }, d)
					end
					px = 100
				end
				d.TextSize = max(1, px)
			end
		elseif d:IsA("UICorner") then
			d.CornerRadius = ud(d.CornerRadius)
		elseif d:IsA("UIStroke") then
			d.Thickness = d.Thickness * s
		elseif d:IsA("UIPadding") then
			d.PaddingTop, d.PaddingBottom = ud(d.PaddingTop), ud(d.PaddingBottom)
			d.PaddingLeft, d.PaddingRight = ud(d.PaddingLeft), ud(d.PaddingRight)
		elseif d:IsA("UIListLayout") then
			d.Padding = ud(d.Padding)
		end
	end
end

-- (hc-playbugs1) a world gui's content cloned into the Frame `cell` of the WorldMirror (a Sibling ScreenGui). The cell
-- keeps the source's own ZIndexBehavior (attribute MirrorGlobal -> the dump's zGlobal: the renderer paints the cell's
-- content by ZIndex alone, as the engine does for a gui left at Global), so a mirrored sign looks as it does in the world
local function mirrorInto(cell, gui)
	if gui.ZIndexBehavior == Enum.ZIndexBehavior.Global then
		cell:SetAttribute("MirrorGlobal", true)
	end
	for _, c in ipairs(gui:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Clone().Parent = cell
		end
	end
end

-- a flat copy of `gui`'s content with its top-left at (x, y), drawn `scale` times its canvas size; caption above
local function mirrorCell(parent, gui, x, y, scale, caption)
	local w, h = canvasOf(gui)
	local cell = make("Frame", { Name = gui.Name, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w * scale, h * scale) }, parent)
	mirrorInto(cell, gui)
	if math.abs(scale - 1) > 1e-3 then
		deepScale(cell, scale)
	end
	label(parent, caption, 18, {
		Name = "Caption",
		Position = UDim2.fromOffset(x, y - 30),
		Size = UDim2.fromOffset(max(utf8len(caption) * 10 + 12, w * scale), 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.2,
		TextStrokeColor3 = NAVY,
	})
	return cell
end

-- portal[:<Id>[:<members>[:<distance>]]]
local function portalScene(id, members, distance, width, height)
	Config = req("shared/Config")
	local okMetrics, why = installMetrics()
	if not okMetrics then
		note("text metrics: " .. tostring(why))
	end
	ensureRemotes()
	Mock.SetViewport(width, height)
	-- the two services are server code (PortalService listens to OnServerEvent): run them as the server would,
	-- then hand the world back to the client for the walk
	local context = Mock.Context
	Mock.Context = "server"
	local LobbyBuilder = req("server/Services/LobbyBuilder")
	local PortalService = req("server/Services/PortalService")
	local lobby = LobbyBuilder.Build()
	local portals = (type(lobby) == "table" and lobby.Portals) or {}
	-- Phase 5 (6.3): ONE obby portal, lobby.Portals.Obby (PortalId 'Obby'); an old difficulty id picks that level
	local level = nil
	if not id or id == "" then
		id = "Obby"
	elseif id ~= "Obby" and Config.GetDifficulty and Config.GetDifficulty(id) then
		level = id
		id = "Obby"
	end
	if not portals[id] then
		Mock.Context = context
		local known = {}
		for k in pairs(portals) do
			known[#known + 1] = tostring(k)
		end
		table.sort(known)
		fail("no portal '" .. tostring(id) .. "'. Known: " .. table.concat(known, ", "))
	end
	-- no matches here: a launch just fails quietly
	PortalService.Init(lobby, {
		StartMatch = function()
			return nil
		end,
		GetMatchOf = function()
			return nil
		end,
	})
	local info = portals[id]
	local zone = info.Zone
	local count = max(0, min(Config.Match.MaxPlayers, floor(tonumber(members) or 1)))
	local list = { LocalPlayer }
	for i = 2, count do
		list[i] = Mock.AddPlayer("Buddy" .. i, 9100 + i)
	end
	advance(0.3)
	if level then
		-- the first player on the pad sets the party's level (their ObbyLevel when it is unlocked for them)
		list[1]:SetAttribute(Config.Attr.ObbyLevel or "ObbyLevel", level)
		pcall(PortalService.PickLevel, list[1], level)
	end
	Mock.Teleport(LocalPlayer, (Config.Lobby.Origin or Vector3.new(0, 300, 0)) + Vector3.new(0, 4, 0))
	for i = 1, count do
		Mock.Teleport(list[i], zone.CFrame * CFrame.new((i - 1) * 2.6 - 3.9, 0, 1))
	end
	advance(1.6)
	Mock.Context = context

	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local x, y, rowH = 24, 104, 0 -- under the top bar
	local function place(w, h, caption)
		w = max(w, utf8len(caption) * 10 + 12) -- the caption's width (18 px text)
		if x > 24 and x + w > vp.X - 24 then
			x, y, rowH = 24, y + rowH + 56, 0
		end
		local px, py = x, y
		x = x + w + 48
		rowH = max(rowH, h)
		return px, py
	end

	local board = info.Billboard
	if board and board:IsA("BillboardGui") then
		local w, h = canvasOf(board)
		local caption = "Billboard (pixels; " .. floor(board.MaxDistance) .. " studs max)"
		local px, py = place(w, h, caption)
		mirrorCell(screen, board, px, py, 1, caption)
	else
		note("portal " .. id .. " has no billboard")
	end

	local facePart = info.CountdownFace
	local face = facePart and facePart:FindFirstChildWhichIsA("SurfaceGui")
	if face then
		local d = tonumber(distance) or FRIEND_DISTANCE
		local s = onScreenScale(face, d)
		local w, h = canvasOf(face)
		local caption = fmt("Face from %d studs (x%.2f)%s", d, s, face.Enabled and "" or ", hidden")
		local px, py = place(w * s, h * s, caption)
		swirlSketch(screen, px, py, w, h, s, face.PixelsPerStud, (info.Model and info.Model:FindFirstChild("SwirlCore") and info.Model.SwirlCore.Color) or difficulty(level or "Easy").Color)
		mirrorCell(screen, face, px, py, s, caption)
		caption = fmt("Face canvas (%d px per stud)", floor(face.PixelsPerStud))
		px, py = place(w, h, caption)
		mirrorCell(screen, face, px, py, 1, caption)
	else
		note("portal " .. id .. " has no CountdownFace")
	end
	screen.Parent = pg
	advance(0.1)
	return okMetrics
end

----------------------------------------------------------------------
-- homepads: the world GUIs of a Phase 2 home (server/Services/HomeBuilder.lua), mirrored flat like the portal's
----------------------------------------------------------------------
-- (kit-b world signs, lane B) HomeBuilder sizes its stone cards with Theme.Measure, which Roblox's TextService answers with
-- the font: the mock's GetTextSize is a flat 0.5 em, so for the scene Theme.Measure takes the renderer's font metrics (the
-- role's font, its MeasureSpare, a caps role in capitals), as worldui's WU.realMeasure does (it sees the same _wuReal mark)
local function homeRealMeasure(Theme)
	if not Theme or Theme._wuReal then
		return
	end
	local probe = Instance.new("TextLabel")
	Theme.Measure = function(text, role, size, width)
		local spare, font = 1, role
		text = tostring(text or "")
		if typeof(role) ~= "EnumItem" or role == Enum.Font.Unknown then
			if not Theme.Fonts[role] then
				role = "Body"
			end
			if Theme.CapsRoles and Theme.CapsRoles[role] then
				text = Theme.Caps(text)
			end
			size = tonumber(size) or Theme.RoleSize(role)
			spare = Theme.MeasureSpare[role] or 1
			font = Theme.Fonts[role]
		end
		probe.Font = font
		probe.Text = text
		probe.TextSize = tonumber(size) or 14
		local w, h = realExtent(probe, tonumber(width) and (tonumber(width) / spare) or nil)
		return Vector2.new(math.ceil(w * spare), h)
	end
	Theme._wuReal = true
end

local function homePadsScene(tier, width, height, view, page)
	Config = req("shared/Config")
	-- (held-calls C54 fix round 1) page n: the sheet's n-th screenful (a row that would run past the screen's foot starts the
	-- next page)
	view = tostring(view or ""):lower()
	page = max(1, floor(tonumber(page) or 1))
	local okMetrics, why = installMetrics()
	if not okMetrics then
		note("text metrics: " .. tostring(why))
	end
	homeRealMeasure(req("shared/Theme"))
	ensureRemotes()
	Mock.SetViewport(width, height)
	local context = Mock.Context
	Mock.Context = "server"
	local LobbyBuilder = req("server/Services/LobbyBuilder")
	local HB = req("server/Services/HomeBuilder", true)
	local TC = req("shared/TycoonCatalog", true)
	if not HB or not TC then
		Mock.Context = context
		fail("homepads needs server/Services/HomeBuilder.lua and shared/TycoonCatalog.lua")
	end
	local lobby = LobbyBuilder.Build()
	HB.Init(lobby)
	local spot, free = lobby.Spots[1], lobby.Spots[2]
	HB.SetOwner(spot, LocalPlayer)
	tier = max(1, min(4, floor(tonumber(tier) or 2)))
	local tierId = TC.HouseTiers[tier].Id
	local home = { Stations = {}, Prestige = 0 }
	for _, def in ipairs(TC.Stations) do
		local cap = (def.TierCaps and def.TierCaps[tierId]) or 0
		if def.Id == "House" then
			cap = tier
		elseif def.Id ~= "Press1" and def.Id ~= "Collector" then
			cap = floor(cap / 2)
		end
		if cap > 0 and not def.ComingSoon then
			home.Stations[def.Id] = min(cap, def.MaxLevel)
		end
	end
	HB.BuildHome(spot, home)
	if HB.SetGarden and TC.GardenSlots then
		pcall(HB.SetGarden, spot, {}, TC.GardenSlots(home))
	end
	-- the plot attributes TycoonService writes (coins waiting, the heaps HomeFx draws)
	spot.Folder:SetAttribute("CollectorCash", 12345)
	spot.Folder:SetAttribute("CoinPiles", "1=3;2=5F;W=5")
	advance(0.3)
	Mock.Context = context

	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local x, y, rowH, onPage = 24, 104, 0, 1
	-- -> the cell's place and whether it is on the page asked for (a cell of another page is not mirrored)
	local function place(w, h, caption)
		w = max(w, utf8len(caption) * 10 + 12)
		if x > 24 and x + w > vp.X - 24 then
			x, y, rowH = 24, y + rowH + 56, 0
		end
		if y > 104 and y + h > vp.Y - 8 then
			x, y, rowH, onPage = 24, 104, 0, onPage + 1
		end
		local px, py = x, y
		x = x + w + 36
		rowH = max(rowH, h)
		return px, py, onPage == page
	end
	-- (kit-b world signs, lane B) the stations' own signs (Kit.sign: the farm, the bowl, the food machine); view "signs": a
	-- closed garden bed's board in place of the claim post
	local SIGN_NAMES = { FarmSign = true, BowlSign = true, MachineSign = true }
	local pads = {}
	for _, d in ipairs(spot.Folder:GetDescendants()) do
		if d:IsA("BillboardGui") and SIGN_NAMES[d.Name] then
			pads[#pads + 1] = d
		end
	end
	table.sort(pads, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	for _, gui in ipairs(pads) do
		local w, h = canvasOf(gui)
		local node, id = gui, "?"
		for _ = 1, 6 do
			node = node.Parent
			if not node then
				break
			end
			if node:GetAttribute("StationId") then
				id = node:GetAttribute("StationId")
				break
			end
		end
		id = id .. " " .. gui.Name
		local px, py, on = place(w, h, id)
		if on then
			mirrorCell(screen, gui, px, py, 1, id)
		end
	end
	-- a PixelsPerStud surface sign: its canvas is the adornee's face size x PixelsPerStud
	local function surface(gui, caption)
		if not gui then
			note("homepads: no " .. caption)
			return
		end
		local part = gui.Adornee or gui.Parent
		local fw, fh = 4, 2
		if part and part:IsA("BasePart") then
			local sz = part.Size
			if gui.Face == Enum.NormalId.Top or gui.Face == Enum.NormalId.Bottom then
				fw, fh = sz.X, sz.Z
			elseif gui.Face == Enum.NormalId.Left or gui.Face == Enum.NormalId.Right then
				fw, fh = sz.Z, sz.Y
			else
				fw, fh = sz.X, sz.Y
			end
		end
		local pps = gui.PixelsPerStud or 50
		local w, h = fw * pps, fh * pps
		for _, scale in ipairs({ onScreenScale(gui, 30), 1 }) do
			local cap = (scale == 1) and (caption .. " canvas") or (caption .. fmt(" from 30 studs (x%.2f)", scale))
			local px, py, on = place(w * scale, h * scale, cap)
			if on then
				local cell = make("Frame", { Name = gui.Name, BackgroundTransparency = 1, Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(w * scale, h * scale) }, screen)
				mirrorInto(cell, gui)
				if math.abs(scale - 1) > 1e-3 then
					deepScale(cell, scale)
				end
				label(screen, cap, 18, {
					Name = "Caption",
					Position = UDim2.fromOffset(px, py - 30),
					Size = UDim2.fromOffset(max(utf8len(cap) * 10 + 12, w * scale), 24),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextStrokeTransparency = 0.2,
					TextStrokeColor3 = NAVY,
				})
			end
		end
	end
	if view == "signs" then
		surface(spot.Folder:FindFirstChild("ClosedGui", true), "Closed bed sign")
		-- (kit-b world signs, lane B review) the lobby's egg-shelf RarityStrip (LobbyBoardBuilder, built with the lobby
		-- above) and the home portal's PortalName tag (client HomePortalFx, drawn from the local player's HomePortal
		-- attribute as dump_model's portal:home does), so both stone cards have a render
		local strip = nil
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("SurfaceGui") and d.Name == "RarityStrip" then
				strip = d
				break
			end
		end
		surface(strip, "Egg shelf RarityStrip")
		local Fx = req("client/Controllers/HomePortalFx", true)
		local okFx, whyFx = false, "client/Controllers/HomePortalFx.lua has no Init"
		if Fx and type(Fx.Init) == "function" then
			okFx, whyFx = pcall(function()
				Fx.Init()
				LocalPlayer:SetAttribute("HomePortal", fmt("%d,%d,%d,%d,%d", 0, 3, 0, 0, floor(workspace:GetServerTimeNow() + 60)))
				advance(1.0)
			end)
		end
		local tag = nil
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("BillboardGui") and d.Name == "PortalName" then
				tag = d
				break
			end
		end
		if tag then
			local w, h = canvasOf(tag)
			local cap = fmt("Home PortalName (%dx%d px)", w, h)
			local px, py, on = place(w, h, cap)
			if on then
				mirrorCell(screen, tag, px, py, 1, cap)
			end
		else
			note("homepads: no PortalName tag" .. (okFx and "" or (": " .. tostring(whyFx))))
		end
	else
		local claim = free and free.Folder and free.Folder:FindFirstChild("ClaimGui", true)
		surface(claim, "Claim sign")
	end
	note(fmt("homepads: page %d of %d", min(page, onPage), onPage))
	screen.Parent = pg
	advance(0.1)
	return okMetrics
end

----------------------------------------------------------------------
-- arenaboards[:<raid|countdown|idle>]: the Battle Arena's world GUIs (server/Services/ArenaBuilder.lua) mirrored flat
-- like the portal's: every SurfaceGui (event board, trophy leaderboard, gate and ring signs) as it looks from 30 studs
-- and at its canvas size, every BillboardGui (pixel tags) at its own size. The boards get a sample ArenaState first.
----------------------------------------------------------------------
local function arenaBoardsScene(view, width, height)
	Config = req("shared/Config")
	local okMetrics, why = installMetrics()
	if not okMetrics then
		note("text metrics: " .. tostring(why))
	end
	ensureRemotes()
	Mock.SetViewport(width, height)
	local context = Mock.Context
	Mock.Context = "server"
	local LobbyBuilder = req("server/Services/LobbyBuilder")
	local AB = req("server/Services/ArenaBuilder", true)
	if not AB then
		Mock.Context = context
		fail("arenaboards needs server/Services/ArenaBuilder.lua")
	end
	local lobby = LobbyBuilder.Build()
	local info = AB.Build(lobby)
	view = tostring(view or "countdown"):lower()
	local names = { "StormChaser", "CloudyKnight", "SkyClimber", "PuddleFan", "Mochi", "NimbusKing_2014", "Zap", "Fluffernutter", "Ana", "Bo" }
	local board = {}
	for i, n in ipairs(names) do
		board[i] = { UserId = 9000 + i, Name = n, Trophies = 2400 - i * 210 }
	end
	local state = { Leaderboard = board }
	if view == "raid" then
		state.Raid = { Active = true, BossId = "lava_golem", Name = "Lava Golem", BattleId = "R1", FloorTier = "High", FloorHiddenIn = 0, Closed = {}, NextBossIn = 600, NextBoss = "frost_wyrm",
			Fights = {
				High = { Tier = "High", Floor = true, Hp = 61000, MaxHp = 90000, Players = 3, EndsIn = 211 },
				Mid = { Tier = "Mid", Floor = false, Hp = 20000, MaxHp = 30000, Players = 1, EndsIn = 120 },
			} }
		state.Next = { Kind = "DoubleRewards", StartsIn = 1500 }
	elseif view == "idle" then
		state.Raid = { Active = false, BossId = "frost_wyrm", Name = "Frost Wyrm", FloorHiddenIn = 0, Closed = {}, Fights = {}, NextBossIn = 1177, NextBoss = "shadow_hydra" }
	else
		state.Raid = { Active = false, BossId = "storm_titan", Name = "Storm Titan", FloorHiddenIn = 0, Closed = {}, Fights = {}, NextBossIn = 600, NextBoss = "lava_golem" }
		state.Next = { Kind = "DoubleRewards", StartsIn = 95 }
	end
	if type(AB.ApplyArenaState) == "function" then
		local ok, err = pcall(AB.ApplyArenaState, state)
		if not ok then
			note("ApplyArenaState: " .. tostring(err))
		end
	end
	advance(0.3)
	Mock.Context = context

	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local x, y, rowH = 24, 104, 0
	local function place(w, h, caption)
		w = max(w, utf8len(caption) * 10 + 12)
		if x > 24 and x + w > vp.X - 24 then
			x, y, rowH = 24, y + rowH + 56, 0
		end
		local px, py = x, y
		x = x + w + 36
		rowH = max(rowH, h)
		return px, py
	end
	local root = (type(info) == "table" and info.Model) or workspace:FindFirstChild("BattleArena")
	if not root then
		fail("arenaboards: no workspace.BattleArena")
	end
	local surfaces, tags = {}, {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("SurfaceGui") then
			surfaces[#surfaces + 1] = d
		elseif d:IsA("BillboardGui") then
			tags[#tags + 1] = d
		end
	end
	local function byName(a, b)
		return a:GetFullName() < b:GetFullName()
	end
	table.sort(surfaces, byName)
	table.sort(tags, byName)
	local seen = {}
	local function shortName(gui)
		local p = gui.Parent
		local q = p and p.Parent
		return (q and q.Name ~= "BattleArena" and (q.Name .. ".") or "") .. (p and p.Name or "?")
	end
	for _, gui in ipairs(surfaces) do
		local part = gui.Adornee or gui.Parent
		local fw, fh = 4, 2
		if part and part:IsA("BasePart") then
			local sz = part.Size
			if gui.Face == Enum.NormalId.Top or gui.Face == Enum.NormalId.Bottom then
				fw, fh = sz.X, sz.Z
			elseif gui.Face == Enum.NormalId.Left or gui.Face == Enum.NormalId.Right then
				fw, fh = sz.Z, sz.Y
			else
				fw, fh = sz.X, sz.Y
			end
		end
		local caption = shortName(gui) .. " " .. gui.Face.Name
		-- duplicate signs (the two rings, the copies of a sign) once each
		local key = caption:gsub("%d", "#")
		if not seen[key] then
			seen[key] = true
			local pps = gui.PixelsPerStud or 50
			local w, h = fw * pps, fh * pps
			local s = onScreenScale(gui, 30)
			local cap = caption .. fmt(" from 30 studs (x%.2f)", s)
			local px, py = place(w * s, h * s, cap)
			local cell = make("Frame", { Name = gui.Name, BackgroundTransparency = 1, Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(w * s, h * s) }, screen)
			mirrorInto(cell, gui)
			deepScale(cell, s)
			label(screen, cap, 18, {
				Name = "Caption",
				Position = UDim2.fromOffset(px, py - 30),
				Size = UDim2.fromOffset(max(utf8len(cap) * 10 + 12, w * s), 24),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextStrokeTransparency = 0.2,
				TextStrokeColor3 = NAVY,
			})
		end
	end
	for _, gui in ipairs(tags) do
		local caption = shortName(gui)
		local key = caption:gsub("%d", "#")
		if not seen[key] then
			seen[key] = true
			local w, h = canvasOf(gui)
			local px, py = place(w, h, caption)
			mirrorCell(screen, gui, px, py, 1, caption)
		end
	end
	screen.Parent = pg
	advance(0.1)
	return okMetrics
end

----------------------------------------------------------------------
-- boot
----------------------------------------------------------------------
----------------------------------------------------------------------
-- Phase 4 (careui): the care profile and the Home / Food Machine / garden picker / Training Place / ring / pet card
-- scenarios. careProfile(variant) syncs a profile in the middle of Phase 4 and sets the plot attributes.
----------------------------------------------------------------------
local CARE = {}

function CARE.ids()
	local PetCatalog = req("shared/PetCatalog")
	local by = {}
	for _, def in ipairs(PetCatalog.Pets or {}) do
		if not def.EventOnly and def.Rarity ~= "Secret" then
			by[def.Rarity] = by[def.Rarity] or {}
			table.insert(by[def.Rarity], def.Id)
		end
	end
	local function pick(r, i)
		return by[r] and by[r][i] or (by.Common and by.Common[1])
	end
	return {
		Garden1 = pick("Common", 1), Garden2 = pick("Uncommon", 1), Ready = pick("Uncommon", 2),
		Epic = pick("Epic", 1), Training = pick("Rare", 1), Legend = pick("Legendary", 1), Follower = pick("Common", 2),
	}
end

function CARE.plot(attrs)
	local lobby = workspace:FindFirstChild("NimbusLobby")
	if not lobby then
		lobby = Instance.new("Folder")
		lobby.Name = "NimbusLobby"
		lobby.Parent = workspace
	end
	local plot = lobby:FindFirstChild("Spot_03")
	if not plot then
		plot = Instance.new("Folder")
		plot.Name = "Spot_03"
		plot:SetAttribute("SpotIndex", 3)
		plot.Parent = lobby
	end
	for k, v in pairs(attrs) do
		plot:SetAttribute(k, v)
	end
	LocalPlayer:SetAttribute(Config.Attr.SpotIndex, 3)
	return plot
end

function careProfile(variant)
	local ids = CARE.ids()
	local snap = snapshot()
	for _, id in pairs(ids) do
		snap.Pets[id] = math.max(snap.Pets[id] or 0, 1)
	end
	snap.Equipped = { ids.Epic, ids.Follower }
	local legacy = variant == "coins"
	snap.Home = {
		Level = legacy and 27 or 21,
		Prestige = 1,
		Stations = { Garden = 3, Press1 = 6, Press2 = 3, Press3 = 1, Collector = 2, Kitchen = 2, Gym = 2, Vault = 1, House = 2, DecorLamps = 1 },
		Garden = { ids.Garden1, ids.Garden2, "", "" },
		Gym = {},
		CollectorCash = legacy and 48210 or 1840,
		LegacySlots = legacy and 6 or nil,
		LegacyPrices = legacy or nil,
	}
	snap.Cash = 48250
	snap.Gems = 320
	snap.Food = { Feast = 3, Snack = 1 }
	snap.PetLevels = {
		[ids.Garden1] = { Level = 12, Xp = 300 },
		[ids.Garden2] = { Level = 9, Xp = 40 },
		[ids.Ready] = { Level = 20, Xp = 120 },
		[ids.Epic] = { Level = 57, Xp = 9000 },
		[ids.Training] = { Level = 7, Xp = 0 },
		[ids.Legend] = { Level = 100, Xp = 0 },
	}
	snap.PetGrowth = {
		[ids.Epic] = { Evo = 1, Speed = 2, Physique = 3 },
		[ids.Training] = { Physique = 2, Job = { Stat = "Physique", Ends = os.time() + 130, Rank = 3, Slot = 1, From = "Follow", Paid = 2700 } },
		[ids.Legend] = { Evo = 2, Speed = 10, Physique = 6, Ability = 4, Defense = 1 },
	}
	snap.Ring = { Best = (variant == "new") and 0 or 24, Runs = (variant == "new") and 0 or 9 }
	snap.Tutorial = { Step = 22, Done = true, Gifted = true }
	LocalPlayer:SetAttribute(Config.Attr.Cash, snap.Cash)
	LocalPlayer:SetAttribute(Config.Attr.Gems, snap.Gems)
	CARE.plot({
		CollectorCash = snap.Home.CollectorCash,
		IncomePerSecond = legacy and 412.6 or 38.5,
		GardenSlots = legacy and 6 or 4,
		HomeLevel = snap.Home.Level,
		Prestige = 1,
		CoinPiles = legacy and "1=5;2=4*;W=5" or "1=3;2=2",
	})
	toClient("ProfileSync", snap)
	advance(0.5)
	return ids, snap
end

scenario("home", function(variant)
	careProfile(variant == "coins" and "coins" or nil)
	toClient("OpenPanel", "Home", {})
	advance(2.5)
end)

scenario("feed", function()
	careProfile()
	toClient("OpenPanel", "Pets", { Tab = "Pets", Action = "Feed" })
	advance(3)
end)

scenario("garden", function(slot)
	careProfile()
	toClient("OpenPanel", "Pets", { Action = "Garden", Slot = tonumber(slot) or 3 })
	advance(3)
end)

scenario("train", function(key)
	local ids = careProfile()
	toClient("OpenPanel", "Train", { Key = (key and key ~= "") and key or ids.Training })
	advance(3)
end)

scenario("evolve", function()
	local ids = careProfile()
	toClient("OpenPanel", "Pets", { Tab = "Pets", Key = ids.Ready, Action = "Evolve" })
	advance(3)
end)

scenario("ring", function(view)
	careProfile(view == "new" and "new" or nil)
	toClient("OpenPanel", "Ring", {})
	advance(2.5)
end)

----------------------------------------------------------------------
-- petcards: the floating pet cards of PetController + every PetCard mode, mirrored
----------------------------------------------------------------------
local function petCardsScene(width, height)
	local PetCatalog = req("shared/PetCatalog")
	local function firstOf(rarity, skip)
		for _, def in ipairs(PetCatalog.Pets) do
			if def.Rarity == rarity and def.Id ~= skip and not def.EventOnly then
				return def.Id
			end
		end
	end
	local common, epic, legend = firstOf("Common"), firstOf("Epic"), firstOf("Legendary")
	local snap = snapshot()
	snap.Pets[common] = 1
	snap.Pets[epic] = 1
	snap.Pets[legend] = 1
	snap.Equipped = { common, epic, legend }
	snap.PetLevels = { [common] = { Level = 20, Xp = 300 }, [epic] = { Level = 57, Xp = 9000 }, [legend] = { Level = 100, Xp = 0 } }
	snap.PetGrowth = { [epic] = { Evo = 1 }, [legend] = { Evo = 2 } }
	toClient("ProfileSync", snap)
	LocalPlayer:SetAttribute("EquippedPets", common .. "," .. epic .. "," .. legend)
	advance(4)
	local PC = req("client/Controllers/PetController")
	local PetCard = req("client/UI/PetCard")
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local x0 = 150 -- right of the menu column
	local x, y, rowH = x0, math.floor(vp.Y * 0.30), 0
	local function place(w, h, caption)
		local cw = max(w, utf8len(caption) * 9 + 12)
		if x > x0 and x + cw > vp.X - 24 then
			x, y, rowH = x0, y + rowH + 50, 0
		end
		local px, py = x, y
		x = x + cw + 28
		rowH = max(rowH, h)
		return px, py
	end
	local cards = PC.GetCards and PC.GetCards() or {}
	for _, c in ipairs(cards) do
		local w, h = canvasOf(c.Gui)
		local px, py = place(w, h, tostring(c.Key):sub(1, 12))
		mirrorCell(screen, c.Gui, px, py, 1, tostring(c.Key):sub(1, 12))
	end
	local samples = {}
	local function sample(mode, caption, fn)
		local card = PetCard.New(nil, mode, 2)
		fn(card)
		samples[#samples + 1] = card
		local w, h = canvasOf(card.Gui)
		local px, py = place(w, h, caption)
		mirrorCell(screen, card.Gui, px, py, 1, caption)
	end
	-- (hc-hud3) a battle pet's plates
	local function plate(caption, kind, gold, foe, frac, lives, ghost)
		local p = req("client/UI/FightPlate").New(nil, 2, nil)
		p:SetKind(kind, gold, foe)
		p:SetHp(frac, -10)
		p:Tick(0)
		p:SetHearts(lives or 3)
		p:SetGhost(ghost)
		p:SetShown(true)
		local w, h = canvasOf(p.Gui)
		local px, py = place(w, h, caption)
		mirrorCell(screen, p.Gui, px, py, 1, caption)
	end
	plate("Mine", "Mine", true, false, 0.72, 2)
	plate("Mine low", "Mine", true, false, 0.18, 1)
	plate("Arrow", "Arrow", true, false, 1)
	plate("Helper", "Thin", true, false, 0.5, 3, true)
	plate("Mate", "Thin", false, false, 0.8, 3, true)
	plate("Target", "Thin", false, true, 0.6)
	sample("Training", "Training", function(c) c:SetLevel(12, 0, false); c:SetXp(0.7); c:SetTimer(0.4, "2:10") end)
	sample("Other", "Other", function(c) c:SetLevel(7, 1, false) end)
	sample("Garden", "Garden", function(c) c:SetLevel(99, 2, false); c:SetXp(0.95) end)
	sample("Follower", "Ready", function(c) c:SetLevel(50, 1, true); c:SetXp(0) end)
	screen.Parent = pg
	advance(0.1)
end
scenario("petcards", function()
	petCardsScene()
end)

----------------------------------------------------------------------
-- Phase 5 per-owner scene blocks (ARCHITECTURE_V3.md "Phase 5 build contract" 11, C18). Each owner registers its
-- scenes with scenario(name, fn) from INSIDE its own block only (own block only; re-read the file right before each
-- edit; never touch another block or the dispatch below). New helpers go into the owner's block too. The lead adds
-- the python-side entries of tools/render_gui.py (--list, view presets) at the gate from the owners' reports.
----------------------------------------------------------------------

-- [owner: neonkit] begin
-- The Neon kit (Phase 5, 6.6): `neon[:<view>]`
--   gallery (default)  no game UI: the 21.png tile grid (2 x 3 + Stats / Settings), NeonKit pills / buttons / card, the
--                      re-skinned CloudUI widgets (buttons, pills, bar, slots)
--   window             the lobby HUD + a CloudUI.Panel (Category "Pets", 820 x 900) docked by NeonKit.Dock (the window
--                      rule: right side panel / bottom sheet) with tabs and a slot grid; the hotbar avoids it
--   hud                the lobby HUD with Cash / Gems / Tokens, stamina at 60% (the 4 dash ticks) and a dash cooling
--   party              the HUD with the Obby portal party panel (level row "Hard" + stars, CHANGE chip: you lead)
local NK = {}
function NK.hideGame()
	for _, g in ipairs(LocalPlayer.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") then
			g.Enabled = false
		end
	end
end
function NK.newGui(name)
	local CloudUI = req("client/UI/CloudUI")
	local g = CloudUI.NewScreenGui(name, 30)
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = g
	return g, root, CloudUI
end
function NK.gallery()
	local NeonKit = req("client/UI/NeonKit")
	local Theme = req("shared/Theme")
	NK.hideGame()
	local g, root, CloudUI = NK.newGui("NeonGallery")
	local vp = Mock.Viewport
	local portrait = vp.Y > vp.X
	local phone = math.min(vp.X, vp.Y) <= 500
	local f = Theme.ScreenFactor(vp.Y)
	local T = phone and math.floor((portrait and 66 or 54) / f + 0.5) or 84 -- the contract's on-screen tile px
	-- the tile grid (MenuController's future left column, careui W3)
	local grid = Instance.new("Frame")
	grid.Name = "TileGrid"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(16, 16)
	grid.Size = UDim2.fromOffset(2 * T + 12, 3 * (T + 12) + T * 0.62)
	grid.Parent = root
	local s = Instance.new("UIScale")
	s.Scale = f
	s.Parent = grid
	local tiles = { { "Pets", "Pets" }, { "Index", "Index" }, { "Home", "Home" } }
	for i, t in ipairs(tiles) do
		NeonKit.Tile({
			Name = "Tile_" .. t[1], Size = T, Color = t[2], Icon = t[1], Label = t[1], Badge = (t[1] == "Index"),
			Position = UDim2.fromOffset(((i - 1) % 2) * (T + 12), math.floor((i - 1) / 2) * (T + 12)), Parent = grid,
		})
	end
	local small = math.floor(T * 0.62 + 0.5)
	for j, t in ipairs({ "Stats", "Settings" }) do
		NeonKit.Tile({ Name = "Small_" .. t, Size = small, Color = t, Icon = t, Position = UDim2.fromOffset((j - 1) * (small + 10), 3 * (T + 12)), Parent = grid })
	end
	-- the samples column (right of the grid in landscape, under it in portrait)
	local col = Instance.new("Frame")
	col.Name = "Samples"
	col.BackgroundTransparency = 1
	local gx = 16 + (2 * T + 12) * f + 24
	if portrait then
		col.Position = UDim2.fromOffset(16, 16 + (3 * (T + 12) + small) * f + 20)
		col.Size = UDim2.fromOffset((vp.X - 32) / 0.56, 1400)
	else
		col.Position = UDim2.fromOffset(gx, 16)
		col.Size = UDim2.fromOffset(math.min(980, (vp.X - gx - 16) / f), 1200)
	end
	col.Parent = root
	local cs = Instance.new("UIScale")
	cs.Scale = portrait and 0.56 or f
	cs.Parent = col
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 14)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = col
	local function row(name, order, h)
		local r = Instance.new("Frame")
		r.Name = name
		r.BackgroundTransparency = 1
		r.LayoutOrder = order
		r.Size = UDim2.new(1, 0, 0, h)
		r.Parent = col
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.Padding = UDim.new(0, 18)
		l.VerticalAlignment = Enum.VerticalAlignment.Center
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = r
		return r
	end
	local r1 = row("Pills", 1, 52)
	NeonKit.Pill({ Name = "Pill_Cash", Text = "12.4K", Glyph = "$", Color = "Green", Size = 200, LayoutOrder = 1, Parent = r1 })
	NeonKit.Pill({ Name = "Pill_Tokens", Text = "1,250", Glyph = "Tokens", Color = "Gold", Size = 200, LayoutOrder = 2, Parent = r1 }) -- (kit-b U7a) the token PixelIcon
	-- (lobby-shop Task 15: the gem pill's coin holds the drawn cut gem on the navy badge with a cyan ring, like the HUD's)
	local gemPill = NeonKit.Pill({ Name = "Pill_Gems", Text = "85", Glyph = " ", Color = "Cyan", Size = 200, LayoutOrder = 3, Parent = r1 })
	gemPill.Glyph.Text = ""
	local coinGrad = gemPill.Coin:FindFirstChildOfClass("UIGradient")
	if coinGrad then
		coinGrad.Color = ColorSequence.new(Theme.Colors.PanelTop, Theme.Colors.PanelBottom)
	end
	local coinRing = gemPill.Coin:FindFirstChildOfClass("UIStroke")
	if coinRing then
		coinRing.Color = Theme.Currency.Gems.Color
	end
	local pillGem = req("client/UI/GemIcon").New(gemPill.Coin, gemPill.Coin.Size.X.Offset)
	pillGem.AnchorPoint = Vector2.new(0.5, 0.5)
	pillGem.Position = UDim2.fromScale(0.5, 0.5)
	local r2 = row("NeonButtons", 2, 66)
	NeonKit.Button({ Name = "Play", Text = "\226\150\182  PLAY", Color = "Green", Size = UDim2.fromOffset(240, 64), TextSize = 30, LayoutOrder = 1, Parent = r2 })
	NeonKit.Button({ Name = "Settings", Text = "SETTINGS", Variant = "Outline", Color = "Blue", Size = UDim2.fromOffset(220, 52), LayoutOrder = 2, Parent = r2 })
	local locked = NeonKit.Button({ Name = "Locked", Text = "LOCKED", Color = "Purple", Size = UDim2.fromOffset(180, 52), LayoutOrder = 3, Parent = r2 })
	locked:SetAttribute("Disabled", true)
	local r3 = row("CloudButtons", 3, 52)
	for i, st in ipairs({ "Green", "Blue", "Red", "Gold", "Pink" }) do
		CloudUI.Button({ Text = st, Style = st, Size = UDim2.fromOffset(130, 46), LayoutOrder = i, Parent = r3 })
	end
	local r4 = row("CloudPills", 4, 34)
	for i, k in ipairs(portrait and { "info", "good", "bad", "Epic" } or { "info", "good", "bad", "token", "Epic", "Legendary" }) do
		local pill = CloudUI.Pill(k, k, r4)
		pill.LayoutOrder = i
	end
	local r5 = row("Slots", 5, 84)
	local Config = req("shared/Config")
	local infos = {
		nil,
		{ Glyph = "\240\159\141\147", Name = "Berry", RarityColor = Config.Rarities[1].Color },
		{ Glyph = "\226\156\168", Name = "Spark", RarityColor = Config.Rarities[4].Color },
		{ Glyph = "\240\159\155\161\239\184\143", Name = "Shield", RarityColor = Config.Rarities[5].Color },
	}
	for i = 1, 4 do
		local slot = CloudUI.Slot({ Size = UDim2.fromOffset(78, 78), Hotkey = tostring(i), LayoutOrder = i, Parent = r5 })
		slot.SetContent(infos[i])
		if i == 3 then
			slot.SetCount(3)
		end
		if i == 4 then
			slot.SetSelected(true)
		end
	end
	local bar = CloudUI.Bar({ Size = UDim2.fromOffset(240, 26), Color = Theme.Neon.Green, Label = "65 / 100", LayoutOrder = 6, Parent = r5 })
	bar.SetFraction(0.65)
	local r6 = row("Cards", 6, 130)
	local card = NeonKit.Card({ Name = "SampleCard", Size = UDim2.fromOffset(300, 116), Color = "Purple", LayoutOrder = 1, Parent = r6 })
	local title = Theme.Label("Neon Card", "Title", { Size = 28, Outline = 2.5, OutlineColor = Theme.Colors.PanelInk,
		Props = { Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 34), TextXAlignment = Enum.TextXAlignment.Left } })
	title.Parent = card.Body
	local body = Theme.Label("Dark navy, a glowing border, a soft floor glow.", "Body", { Size = 18, Color = Theme.Colors.Muted,
		Props = { Position = UDim2.fromOffset(18, 50), Size = UDim2.new(1, -36, 0, 52), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top } })
	body.Parent = card.Body
	for i, c in ipairs({ "Orange", "Cyan", "Pink" }) do
		local holder = NeonKit.Card({ Name = "Orb_" .. c, Size = UDim2.fromOffset(96, 116), Color = c, LayoutOrder = 1 + i, Parent = r6 })
		NeonKit.Orb(holder.Body, c, 64).Position = UDim2.fromScale(0.5, 0.5)
		NeonKit.Icon(holder.Body, ({ "Fusion", "Altar", "Ring" })[i], 40)
	end
	advance(0.5)
end
function NK.window()
	local NeonKit = req("client/UI/NeonKit")
	local Theme = req("shared/Theme")
	LocalPlayer:SetAttribute(Config.Attr.Cash, 12400)
	LocalPlayer:SetAttribute(Config.Attr.Gems, 85)
	advance(0.6)
	local g, root, CloudUI = NK.newGui("NeonWindow")
	g.DisplayOrder = 20
	local panel = CloudUI.Panel({ Name = "PetsPanel", Title = "PETS", Category = "Pets", Closable = true, Size = UDim2.fromOffset(820, 900), Parent = root })
	local dock = NeonKit.Dock(panel.Root, nil, 820, 900, 520, 420)
	local sub = Theme.Label("Equipped 3 / 3   \226\128\162   Team power 1,284", "Label", { Size = 18, Color = Theme.Colors.Muted,
		Props = { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 24), TextXAlignment = Enum.TextXAlignment.Left } })
	sub.Parent = panel.Content
	local tabs = CloudUI.Tabs({ Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 1, -52), Color = "Pets", Parent = panel.Content })
	local Config2 = req("shared/Config")
	tabs.Add("Pets", function(page)
		local gridFrame = CloudUI.Grid(page, 118, 12)
		for i = 1, 14 do
			local r = Config2.Rarities[((i - 1) % #Config2.Rarities) + 1]
			local slot = CloudUI.Slot({ Size = UDim2.fromOffset(118, 118), LayoutOrder = i, Parent = gridFrame })
			slot.SetContent({ Glyph = ({ "\240\159\144\182", "\240\159\144\177", "\240\159\144\137", "\240\159\144\178" })[(i - 1) % 4 + 1], Name = "Pet " .. i, RarityColor = r.Color })
			if i <= 3 then
				slot.SetMarker("\226\152\133")
			end
		end
	end)
	tabs.Add("Team", function() end)
	tabs.Add("Index", function() end)
	advance(0.8)
end
function NK.hud()
	LocalPlayer:SetAttribute(Config.Attr.Cash, 12400)
	LocalPlayer:SetAttribute(Config.Attr.Gems, 85)
	advance(0.5)
	local maxSt = (Config.Physics and Config.Physics.MaxStamina) or 150
	LocalPlayer:SetAttribute(Config.Attr.Stamina, maxSt * 0.6)
	advance(1.5)
end
function NK.party()
	local hard = Config.GetDifficulty and Config.GetDifficulty("Hard") or nil
	toClient("PartyState", {
		PortalId = "Obby", Level = "Hard", Stars = hard and hard.Stars or 3, LeaderUserId = LocalPlayer.UserId,
		DifficultyName = hard and hard.DisplayName or "Hard", Color = hard and hard.Color or nil,
		Players = { { UserId = LocalPlayer.UserId, Name = LocalPlayer.Name }, { UserId = 77, Name = "Buddy" } },
		Max = 4, Countdown = 12, Locked = true,
	})
	advance(1.2)
end
scenario("neon", function(view)
	view = (view and view ~= "") and view or "gallery"
	local fn = NK[view]
	if type(fn) ~= "function" or view == "hideGame" or view == "newGui" then
		fail("usage: neon[:gallery|window|hud|party]")
	end
	fn()
end)
-- [owner: neonkit] end

-- [owner: battleclient] begin
-- Phase 5 battle HUD (BattleController, contract 4.7): a real BattleSim stepped at 10 Hz, its Start (with the receiver's
-- Team like BattleService.startPayload) / Snapshot / Events / End sent through BattleState. My team plays Auto (the
-- engine's AI presses the kit), so HP, energy, cooldowns and the lock move like in a real fight. This "battle" replaces
-- the Phase 3/4 one above (same name, registered later):
--   battle[:fighter|raid|dungeon|duel|spectate|ring[:<phase>]]
--     fighter (default)  a Champion Ring round (CHAMPION RING - Round 8 - Best 12) vs a 3-pet wild pack
--     raid               a boss raid with two other players and minions (the boss bar, ENRAGED / minions pills)
--     dungeon            DUNGEON - Floor 3 - Room 2: a wave of wild pets + a crowned mini-boss
--     duel / spectate    a duel as a fighter / from the stands
--     ring               the Phase 4 ring phases: fight<n> | next<n> | result<n> | record<n>
--   phases: fight (default) | ready (a full energy bar, a buff cooling, a swap cooling) | result | lost | cleared
--           (dungeon: the room cleared, no result card) | next<n> / result<n> / record<n> (ring)
--           | full (raid: the top card with every pill: the boss at 28 % so the sim enrages it and sends the minion
--           waves, 3 players, a reward tier; Pitch 2 item 06 A, look review round 1)
--   (look review round 1) "result" on a duel / raid / dungeon is its won card ("won"): it used to send the ring's End
--   (ring Cash on a duel's VICTORY)
local BCDUMP = {}

function BCDUMP.team(count, skip, level)
	local out = battleTeam(count, skip)
	for i, p in ipairs(out) do
		p.Level = (level or 30) + i * 2
	end
	return out
end

function BCDUMP.startPayload(sim, id, me, side, extra)
	local d = sim:Describe()
	d.BattleId = id
	d.Zone = { CFrame = CFrame.new(0, 300, 0), Size = Vector3.new(d.Zone.X, 30, d.Zone.Z), X = d.Zone.X, Z = d.Zone.Z }
	d.Names = { [tostring(me)] = LocalPlayer.Name, ["77"] = "Buddy", ["78"] = "Rival" }
	d.Side = side
	d.Spectator = side == 0
	d.T = sim:Time()
	for k, v in pairs(extra or {}) do
		d[k] = v
	end
	if side ~= 0 then
		local team = sim:TeamOf(me)
		if team then
			local buff = {}
			for slot, secs in pairs(team.Cooldowns.Buff or {}) do
				buff[tostring(slot)] = secs
			end
			d.Team = { Fighter = team.Fighter, Bench = team.Bench, Lives = team.Lives, Speed = team.Speed,
				Cooldowns = { Element = team.Cooldowns.Element, Dash = team.Cooldowns.Dash, Swap = team.Cooldowns.Swap, Buff = buff } }
		end
	end
	return d
end

function BCDUMP.run(sim, id, seconds, each)
	for i = 1, floor(seconds / 0.1 + 0.5) do
		if each then
			each(i)
		end
		local evs = sim:Step(0.1)
		if #evs > 0 then
			toClient("BattleState", "Events", evs, id)
		end
		toClient("BattleState", "Snapshot", denseSnapshot(sim, id), id)
		advance(0.1)
		if sim:IsFinished() then
			break
		end
	end
end

scenario("battle", function(mode, phase)
	mode = (mode and mode ~= "") and mode:lower() or "fighter"
	phase = (phase and phase ~= "") and phase:lower() or "fight"
	if mode == "trial" then
		-- (playtest 2026-11-28 C62) the Phase 3 Trial setup is gone (BattleSim 10.5): battle:trial:* rendered a ring round
		mode = "dungeon"
	end
	local BC = req("client/Controllers/BattleController", true)
	local Sim = req("shared/BattleSim", true)
	local BCat = req("shared/BattleCatalog", true)
	if not BC or not Sim then
		fail("BattleController / BattleSim missing")
	end
	local me = LocalPlayer.UserId
	local id = "dump_battle"
	local ringRound = tonumber(phase:match("(%d+)$")) or 8
	phase = phase:gsub("%d+$", "")
	local spectate = mode == "spectate"
	if phase == "result" and (mode == "duel" or mode == "raid" or mode == "dungeon" or spectate) then
		phase = "won"
	end
	-- (hc-hud2) raid:danger = raid:full while the enraged boss's deadly circle is still coming; raid:out = I stand outside the
	-- fight area; raid:armed = Leave pressed once; raid:note = the boss got angry a moment ago (the phone's news line)
	local fullRaid = mode == "raid" and (phase == "full" or phase == "danger" or phase == "out" or phase == "armed" or phase == "note")
	-- (playtest 2026-11-28 C5: a raid with one pet, no helpers, put CHEER / BACK on Roblox's stick at 667 x 375) phase
	-- "solo": my team is the fighter alone (battle:raid:solo, battle:dungeon:solo)
	local solo = phase == "solo"
	if solo then
		phase = "fight"
	end
	local myPets = BCDUMP.team(solo and 1 or 3, 0, 30)
	if myPets[2] then
		myPets[2].Evo = 1
	end
	local mine = { Owner = me, Side = 1, Pets = myPets, Auto = not spectate }
	local setup = { Seed = 11, Id = id }
	local extra = {}
	local wave = nil
	if mode == "raid" then
		setup.Mode = "Raid"
		-- (fix6 look0 #1: the reviewer set Shadow Hydra, whose name is longer than Storm Titan's) DUMP.boss picks the boss
		-- (render_gui.dump_scenario(..., boss=id); tools/look_pins.py K1 walks every boss)
		local bossId = (type(ARGS.boss) == "string" and ARGS.boss ~= "") and ARGS.boss or "storm_titan"
		setup.Boss = bossId
		setup.Teams = { mine, { Owner = 77, Side = 1, Pets = BCDUMP.team(3, 2, 26), Auto = true }, { Owner = 78, Side = 1, Pets = BCDUMP.team(3, 4, 28), Auto = true } }
		-- (kit-b P2 fix6b, T1: only the full raid carried Raid.Tier, so raid:ready and raid drew a top card the game never
		-- shows - at 360 x 640 and 720 x 405 a clock that the tier takes back in raid:full - and look_pins T1 read two forms
		-- in one fight) the server sends the tier in every phase of a raid (BattleService: d.Raid = { Tier = b.RaidTier, ... })
		extra.Raid = { Tier = "Starter", BossId = bossId }
	elseif mode == "dungeon" then
		setup.Mode = "Dungeon"
		setup.Zone = { X = 44, Z = 44 }
		setup.TimeLimit = 90
		setup.Teams = { mine }
		extra.Dungeon = { Floor = 3, Room = 2, Wave = 1, Waves = 3, Name = "Ember Hall", Boss = false }
		wave = BCDUMP.team(4, 3, 24)
		for _, p in ipairs(wave) do
			p.Wild = true
		end
		wave[4].Boss = true
	elseif mode == "duel" or spectate then
		setup.Mode = "Duel"
		setup.Teams = { spectate and { Owner = 77, Side = 1, Pets = BCDUMP.team(3, 2, 26), Auto = true } or mine, { Owner = 78, Side = 2, Pets = BCDUMP.team(3, 3, 30), Auto = true } }
	else
		-- fighter / ring: a Champion Ring round
		setup.Mode = "Ring"
		setup.Round, setup.Zone, setup.TimeLimit = ringRound, { X = 44, Z = 44 }, 90
		local champ = BCat.ChampionTeam(ringRound, 7)
		setup.Teams = { mine, champ }
		local ch = champ.Champion or {}
		extra.Ring = { Round = ringRound, Best = 12, Start = 1, Champion = { PetId = ch.PetId, Level = ch.Level, Tier = ch.Tier, Boss = ch.Boss == true, Name = ch.Name } }
		if mode == "fighter" then
			-- 24.png: a pack of three on the right list
			setup.Mode = "Dungeon"
			setup.Teams = { mine }
			extra = { Ring = nil }
			wave = BCDUMP.team(3, 3, 30)
			for _, p in ipairs(wave) do
				p.Wild = true
			end
		end
	end
	local sim, why = Sim.new(setup)
	if not sim then
		fail("BattleSim.new failed: " .. tostring(why))
	end
	if wave then
		sim:SpawnEnemies(wave, { Wave = 1, Anchor = { 0, 12 } })
	end
	-- (held-calls C10) a spectator carries no InBattle (BattleService: only those who take part); `spectate and nil or id`
	-- gave the stands the fighter's id
	if spectate then
		LocalPlayer:SetAttribute("InBattle", nil)
	else
		LocalPlayer:SetAttribute("InBattle", id)
	end
	local d = BCDUMP.startPayload(sim, id, me, spectate and 0 or 1, extra)
	if mode == "fighter" then
		d.Mode = "Ring" -- drawn as a Champion Ring round (the mode line) with the pack on the list
		d.Ring = { Round = ringRound, Best = 12, Start = 1, Champion = {} }
	end
	toClient("BattleState", "Start", d, id)
	local seconds = (mode == "raid") and ((phase == "danger" and 6.2) or (phase == "note" and 5.2) or 9) or 5
	BCDUMP.run(sim, id, seconds, function(i)
		if fullRaid and i == ((phase == "note") and 34 or 2) and sim.boss then
			sim.boss.hp = sim.boss.maxHp * 0.28 -- (after the joins' max HP: the next step enrages it and sends both waves)
		end
		if i == 8 and not spectate then
			local enemies = {}
			for _, u in ipairs(sim.units or {}) do
				if u.side ~= 1 and u.alive and not u.gone then
					enemies[#enemies + 1] = u.id
				end
			end
			if enemies[2] then
				sim:Command(me, "Target", enemies[2])
			end
		end
	end)
	if phase == "ready" and not spectate then
		-- white-box: a full energy bar, a helper buff and a swap cooling down
		for _, u in ipairs(sim.units or {}) do
			if u.owner == me and not u.benched then
				u.meter = 100
			end
		end
		sim:Command(me, "Buff", 2)
		BCDUMP.run(sim, id, 0.6)
	end
	if phase == "next" or phase == "result" or phase == "record" then
		LocalPlayer:SetAttribute("InBattle", id)
		toClient("BattleState", "End", { BattleId = id, Mode = "Ring", Outcome = "Win", Won = true, Spectator = false, Reason = "Wipe",
			Rewards = { Won = true, Next = ringRound + 1, Round = ringRound, Cash = phase == "record" and 1284 or 428, Xp = 20 + 6 * ringRound, Tokens = 0, Record = phase == "record", LevelUps = 0 } }, id)
		advance(phase == "next" and 0.9 or 0.5)
		if phase == "result" or phase == "record" then
			toClient("BattleState", "End", { BattleId = id, Mode = "Ring", Outcome = "Left", Won = false, Spectator = false, Reason = "Forfeit", Round = ringRound,
				Rewards = { Won = false, Final = true, Round = ringRound, Cash = 0, Xp = 0, LevelUps = 2,
					Run = { Wins = ringRound, Cash = 2571, Xp = 806, Tokens = phase == "record" and 100 or 0, Round = ringRound, Start = 1, Record = phase == "record" and ringRound or nil, Best = 12 } } }, id)
			advance(0.8)
		end
		return
	end
	if phase == "won" or phase == "lost" or phase == "cleared" then
		local won = phase ~= "lost"
		local rewards
		if mode == "raid" then
			-- (playtest 2026-11-28 C9) a lost raid carries the server's "Loss" medal (BattleCatalog.RaidTier), as live (was "Bronze")
			rewards = { Tokens = 420, Gems = won and 5 or 0, Xp = 180, LevelUps = 2, Tier = won and "Gold" or "Loss", Share = 0.34, Damage = 5120 }
		elseif mode == "dungeon" then
			rewards = { Dungeon = true, Extra = extra.Dungeon }
		else
			rewards = { Tokens = won and 60 or 20, Gems = 0, Xp = 50, Trophies = won and 25 or -15, TrophiesTotal = won and 265 or 225, LevelUps = 0 }
		end
		LocalPlayer:SetAttribute("InBattle", nil)
		toClient("BattleState", "End", {
			BattleId = id, Mode = sim.mode or setup.Mode, Outcome = won and "Win" or "Loss", Won = won, Spectator = false,
			Reason = won and (mode == "raid" and "BossDown" or (mode == "dungeon" and "Cleared" or "Wipe")) or (mode == "raid" and "Timeout" or "Wipe"),
			Rewards = rewards,
		}, id)
		advance(0.8)
	end
end)
-- [owner: battleclient] end

-- [owner: careui] begin
-- Phase 5 care windows on the Neon kit (careui W3). A Phase 5 home (Berry Farm Lv 13, Garden, Food Machine, Gym,
-- Vault, House Villa, Yard Fence), 1,240 / 3,000 berries, two evolved pets (Epic stage 1, Legend stage 2) and a
-- team of 3. These scenes replace the Phase 4 ones of the same name (registered later):
--   home        the Home window: the flow strip, house + income, the 11 stations, prestige last
--   home:claim  (kit-b U9-1) the Home window with no home: Claim a home and the three steps
--   home:prestige (kit-b U9-1) a home ready to prestige with its Prestige button pressed: the confirm
--   feed        the Food Machine window (berries, ONE Feed button per pet)
--   garden      the garden picker;  train  the Training Place
--   team        the Team window: FIGHTER + 2 HELPERS, "Set as fighter"
--   looks       the Pets panel on an Evolved II pet (the grid's evolved slots)
local CAREUI = {}

function CAREUI.profile()
	local ids = CARE.ids()
	local snap = snapshot()
	for _, id in pairs(ids) do
		snap.Pets[id] = math.max(snap.Pets[id] or 0, 1)
	end
	snap.Equipped = { ids.Epic, ids.Follower }
	snap.Home = {
		Level = 21,
		Prestige = 1,
		Stations = { Garden = 3, Press1 = 13, Kitchen = 2, Gym = 2, Vault = 1, House = 2, DecorFence = 1, FusionMachine = 1 },
		Garden = { ids.Garden1, ids.Garden2, ids.Epic, "" },
		Gym = {},
	}
	snap.Cash = 48250
	snap.Gems = 320
	snap.Berries = 1240
	snap.PetLevels = {
		[ids.Garden1] = { Level = 12, Xp = 300 },
		[ids.Garden2] = { Level = 9, Xp = 40 },
		[ids.Ready] = { Level = 20, Xp = 120 },
		[ids.Epic] = { Level = 57, Xp = 9000 },
		[ids.Training] = { Level = 7, Xp = 0 },
		[ids.Legend] = { Level = 100, Xp = 0 },
		[ids.Follower] = { Level = 4, Xp = 10 },
	}
	snap.PetGrowth = {
		[ids.Epic] = { Evo = 1, Speed = 2, Physique = 3 },
		[ids.Training] = { Physique = 2, Job = { Stat = "Physique", Ends = os.time() + 130, Rank = 3, Slot = 1, From = "Follow", Paid = 2700 } },
		[ids.Legend] = { Evo = 2, Speed = 10, Physique = 6, Ability = 4, Defense = 1 },
	}
	snap.Teams = { Presets = { { ids.Legend, ids.Epic, ids.Garden1 }, { ids.Ready }, {} }, Active = 1, Slots = 3 }
	snap.Dungeon = { Best = 4, Cleared = { [1] = true, [2] = true, [3] = true, [4] = true }, Runs = 9, Clears = 6 }
	snap.Ring = { Best = 24, Runs = 9 }
	snap.Tutorial = { Step = 22, Done = true, Gifted = true }
	LocalPlayer:SetAttribute(Config.Attr.Cash, snap.Cash)
	LocalPlayer:SetAttribute(Config.Attr.Gems, snap.Gems)
	LocalPlayer:SetAttribute(Config.Attr.Berries or "Berries", snap.Berries)
	CARE.plot({ IncomePerSecond = 38.5, GardenSlots = 4, HomeLevel = snap.Home.Level, Prestige = 1, BerryCap = 3000 })
	toClient("ProfileSync", snap)
	advance(0.5)
	return ids, snap
end
CAREUI.ProfileFn = CAREUI.profile

-- (kit-b U9-1) home:claim = no home yet (Claim a home and its three steps); home:prestige = a home ready to prestige
-- (Home Level 41, the Sky Castle) with its Prestige button pressed: the confirm as ShowConfirm fills it
scenario("home", function(variant)
	local _, snap = CAREUI.profile()
	if variant == "claim" then
		LocalPlayer:SetAttribute(Config.Attr.SpotIndex, nil)
		advance(0.2)
	elseif variant == "prestige" then
		snap.Home.Level = 41
		snap.Home.Stations = { Press1 = 40, Garden = 8, Kitchen = 5, Gym = 5, Vault = 5, House = 4, FusionMachine = 3, ArenaGate = 1,
			DecorFence = 3, DecorFountain = 3, DecorPodium = 3 }
		CARE.plot({ IncomePerSecond = 38.5, GardenSlots = 4, HomeLevel = 41, Prestige = 1, BerryCap = 3000 })
		toClient("ProfileSync", snap)
		advance(0.5)
	end
	toClient("OpenPanel", "Home", {})
	advance(2.5)
	if variant == "prestige" then
		local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local menu = pgui and pgui:FindFirstChild("NimbusMenu")
		local button = menu and menu:FindFirstChild("Window_Home") and menu.Window_Home:FindFirstChild("Prestige", true)
		if not button then
			fail("home:prestige: no Prestige button in the Home window")
		end
		Mock.Click(button)
		advance(0.5)
	end
end)

-- (hc-homepads, owner decisions 74 / 75) homepay:<view>: the Home button's glow and the tutorial's garden step in a young
-- home with $140 (the farm at Lv 3; the Food Machine and the next farm level can be paid):
--   off (no Cash: no glow) | on | fold (the column folded away: the tab glows) | win (the Home window as it opens) | top
--   (the same, its list at the top: the house card of a home without a house)
--   guide (step 11 of a new home: the arrow on the Home button) | guidewin (the window opened from there: the arrow at the
--   free Pet Garden's Build) | guidebed (built: the arrow at the window's way out)
--   note (hc-platesnote, owner decision 82: the one toast for a player who had buy plates, as PlatesNote shows it)
scenario("homepay", function(view)
	local ids, snap = CAREUI.profile()
	local guide = view == "guide" or view == "guidewin" or view == "guidebed"
	snap.Cash = view == "off" and 0 or (guide and 0 or 140)
	snap.Gems = 0
	snap.Berries = 60
	snap.Home = { Level = guide and 0 or 4, Prestige = 0, Stations = guide and {} or { Garden = 1, Press1 = 3 }, Garden = guide and {} or { ids.Garden1 }, Gym = {} }
	LocalPlayer:SetAttribute(Config.Attr.Cash, snap.Cash)
	LocalPlayer:SetAttribute(Config.Attr.Gems, 0)
	CARE.plot({ IncomePerSecond = guide and 0 or 3.4, GardenSlots = 3, HomeLevel = snap.Home.Level, Prestige = 0, BerryCap = 500 })
	toClient("ProfileSync", snap)
	advance(5)
	local MC = req("client/Controllers/MenuController")
	if view == "note" then
		req("client/UiGate").MarkPlayed()
		toClient("TutorialState", { Step = 21, Total = 21, Id = "portal", Text = "", Done = true, Reward = 0 })
		LocalPlayer:SetAttribute(Config.Attr.PlatesNote, true)
		advance(7)
	elseif view == "fold" then
		MC.SetColumnCollapsed(true)
		advance(1)
	elseif view == "win" or view == "top" then
		MC.Open("Home")
		advance(2)
		if view == "top" then
			LocalPlayer.PlayerGui.NimbusMenu.Window_Home:FindFirstChild("Stations", true).CanvasPosition = Vector2.new(0, 0)
			advance(0.5)
		end
	elseif guide then
		tutorialMetrics()
		local payload = tutorialPayload(11)
		payload.Target = { Kind = "Menu", Id = "Home", Station = "Garden", Label = "Pet Garden" }
		payload.Hint = "Tap Home, then Build: Pet Garden (free)"
		toClient("TutorialState", payload)
		advance(5)
		if view ~= "guide" then
			Mock.Click(MC.GetButton("Home"))
			advance(2)
		end
		if view == "guidebed" then
			snap.Home.Stations.Garden = 1
			toClient("ProfileSync", snap)
			payload.Target = { Kind = "Spot", Position = Vector3.new(0, 0, 0), Label = "Pet Garden" }
			payload.Hint = "Press E on a pet bed"
			toClient("TutorialState", payload)
			advance(1.5)
		end
	end
end)

scenario("feed", function(key)
	local ids = CAREUI.profile()
	toClient("OpenPanel", "Feed", { Key = (key and key ~= "") and key or ids.Garden1 })
	advance(3)
end)

scenario("garden", function(slot)
	CAREUI.profile()
	toClient("OpenPanel", "Pets", { Action = "Garden", Slot = tonumber(slot) or 4 })
	advance(3)
end)

scenario("train", function(key)
	local ids = CAREUI.profile()
	toClient("OpenPanel", "Train", { Key = (key and key ~= "") and key or ids.Training })
	advance(3)
end)

scenario("pets", function(view)
	local ids, snap = CAREUI.profile()
	local args = {}
	if view == "busy" then
		-- (2026-11-28 playtest C19 review) pets:busy: the team's longest busy line, the fighter and a helper in the Pet
		-- Garden and the other helper training ("1 fighter, 1 helper in the garden, 1 in training")
		snap.Teams = { Presets = { { ids.Garden1, ids.Epic, ids.Training }, { ids.Ready }, {} }, Active = 1, Slots = 3 }
		toClient("ProfileSync", snap)
		advance(0.5)
	elseif view == "names" then
		-- (held-calls hc-pets, I10 + C61, design review finding 13) pets:names: the long card names a phone card must show
		-- whole: a Golden Starlight Unicorn and a Rainbow Frostling Penguin (three words: "Golden " / "Rainbow " + a two-word
		-- name), the longest hybrid name (Hydralotl x Stormfang = "Hydrafang") and a Golden hybrid, all strong enough to
		-- sort first ("Strongest")
		snap.Tiers = { starlight_unicorn = { Golden = 1 }, frostling_penguin = { Rainbow = 1 } }
		snap.Hybrids = {
			hcnames1 = { Body = "hydralotl", Style = "stormfang", Tier = "Normal", Seed = 7 },
			hcnames2 = { Body = "frostling_penguin", Style = "obsidian_phoenix", Tier = "Golden", Seed = 11 },
		}
		snap.PetLevels["starlight_unicorn@Golden"] = { Level = 90, Xp = 0 }
		snap.PetLevels["frostling_penguin@Rainbow"] = { Level = 95, Xp = 0 }
		snap.PetLevels["hyb:hcnames1"] = { Level = 85, Xp = 0 }
		snap.PetLevels["hyb:hcnames2@Golden"] = { Level = 80, Xp = 0 }
		toClient("ProfileSync", snap)
		advance(0.5)
	end
	if view == "phone" or view == "sheet" then
		Mock.SetViewport(844, 390)
		advance(0.2)
	end
	if view == "pick" then
		args.Pick = 2
	elseif view == "sheet" then
		args.Key = ids.Epic
	elseif view and view ~= "" and view ~= "phone" and view ~= "recall" and view ~= "busy" and view ~= "names" then
		args.Key = view
	end
	toClient("OpenPanel", "Pets", args)
	advance(3)
	if view == "recall" then
		-- (kit-b gate U9 round 3) pets:recall: the "This pet is gardening!" question over the Pets window (PetBits.askRecall)
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		local gui = pg and pg:FindFirstChild("NimbusPets")
		if gui then
			req("client/UI/PetBits").askRecall(gui, ids.Garden1, { To = "Team", Preset = 1, Keys = { ids.Garden1 } }, nil, nil, function()
				return true
			end)
			advance(0.5)
		end
	end
end)

-- loss[:ring|:dungeon|:phone]: team balance Task 6: LossScreen with a level-up, two XP bars and the run's lines
scenario("loss", function(view)
	local ids = CAREUI.profile()
	if view == "phone" then
		Mock.SetViewport(844, 390)
		advance(0.2)
	end
	local dungeon = view == "dungeon"
	req("client/Controllers/LossScreen").Show({
		Mode = dungeon and "Dungeon" or "Ring",
		Title = dungeon and "KNOCKED OUT" or "RUN OVER",
		Sub = dungeon and "Floor 1: your team fell in room 2" or "Champion Ring: the champion won round 3",
		Pets = {
			{ Key = ids.Ready, PetId = ids.Ready, Before = 18, After = 20, XpFrac = 0.1, XpBefore = 0.7 },
			{ Key = ids.Epic, PetId = ids.Epic, Before = 57, After = 57, XpFrac = 0.6, XpBefore = 0.2 },
			{ Key = ids.Garden1, PetId = ids.Garden1, Before = 12, After = 12, XpFrac = 0.4, XpBefore = 0.3 },
		},
		Lines = { { "+$1,240 Cash" }, { "+96 Pet XP" }, { "+8 Tokens" } },
		Start = 1,
		OnFightAgain = function() end,
	})
	advance(2)
end)

scenario("looks", function(which)
	local ids, snap = CAREUI.profile()
	if which == "train" then
		-- (playtest 2026-11-28 C15 review, round 3) looks:train = the Epic in training (ready to evolve) instead of in the
		-- Garden: where a short sheet drops its work note, the Train plank keeps the countdown
		snap.PetGrowth[ids.Epic].Job = { Stat = "Speed", Ends = os.time() + 127, Rank = 3, Slot = 2, From = "Follow", Paid = 0 }
		snap.Home.Garden = { ids.Garden1, ids.Garden2, "", "" }
		toClient("ProfileSync", snap)
		advance(0.3)
	end
	toClient("OpenPanel", "Pets", { Tab = "Pets", Key = (which == "epic" or which == "train") and ids.Epic or ids.Legend })
	advance(3)
end)

scenario("stats", function()
	CAREUI.profile()
	toClient("OpenPanel", "Stats", {})
	advance(2.5)
end)

-- fusion[:mix]: the Fusion Machine on the evolved Epic copy (its stage carries into the Golden result)
scenario("fusion", function(tab)
	local ids, snap = CAREUI.profile()
	snap.Pets[ids.Epic] = 3
	toClient("ProfileSync", snap)
	advance(0.3)
	toClient("OpenPanel", "Fusion", { Tab = (tab == "mix") and "Mix" or "Upgrade", Key = ids.Epic })
	advance(3)
end)
-- [owner: careui] end

-- [owner: menu] begin
-- Phase 5 loading screen + main menu + settings (7.1-7.3):
--   mainmenu[:<window>]  Config.MainMenu.Enabled: the menu before PLAY (logo, PLAY, SETTINGS, UPDATES + NEW badge,
--                        CREDITS chip) over the orbiting world; window updates | credits opens that window over it;
--                        at<seconds> (sign build) the entrance that long after the board began to fall
--   loading[:<pct>]      the ReplicatedFirst loading screen 8 s in: the profile not loaded yet (85%), SKIP showing; <pct>
--                        sets its Progress (0-100) for the kit B block renders
--   settings[:hud]       the SETTINGS window over the menu (Music 6 / Sound 8 / Graphics Auto / Shake ON); ":hud" =
--                        after PLAY, opened from the menu gear over the game HUD (the window rule)
--   updates[:hud]        (kit B U5) the WHAT'S NEW window, the same way
-- Every OTHER scenario boots like the smoke worlds: the menu disabled and the profile loaded (DataService's
-- ProfileLoaded attribute), so the loading screen is gone after ~2.3 s and nothing is gated.
local MM = { Scene = tostring(ARGS.scenario or "lobby"):lower():match("^[^:]*") or "lobby" }
-- (sign build) mainmenu:at<seconds> holds the profile back at boot, so the loading screen (and the board's entrance after
-- it) waits for the scenario
MM.Entrance = MM.Scene == "mainmenu" and tostring(ARGS.scenario or ""):match(":at[%d%.]+$") ~= nil
do
	local cfg = req("shared/Config")
	if type(cfg.MainMenu) == "table" then
		cfg.MainMenu.Enabled = (MM.Scene == "mainmenu" or MM.Scene == "settings" or MM.Scene == "updates")
	end
	-- the mock has no ReplicatedFirst:RemoveDefaultLoadingScreen (the script pcalls it anyway)
	local rf = Mock.Classes and Mock.Classes.ReplicatedFirst
	if rf then
		for _, t in ipairs({ rf.methods or false, rf.own or false }) do
			if t then
				if t == rf.own then
					t.methods = t.methods or {}
					t = t.methods
				end
				t.RemoveDefaultLoadingScreen = t.RemoveDefaultLoadingScreen or function() end
			end
		end
	end
	if LocalPlayer and MM.Scene ~= "loading" and not MM.Entrance then
		LocalPlayer:SetAttribute((cfg.Attr and cfg.Attr.ProfileLoaded) or "ProfileLoaded", true)
	end
end
function MM.controller()
	return req("client/Controllers/MainMenuController")
end
-- (sign build) the board's entrance starts once the loading screen has faded: mainmenu waits until it has landed and
-- rests (its sway on); mainmenu:at<seconds> stops that long after the fall began instead, the playing tweens drawn at
-- their eased in-between values (Mock.SnapTweens): the frames of the entrance strip
function MM.settle(MMC, at)
	local ui = function()
		return MMC._M and MMC._M.Ui or {}
	end
	local t0 = os.clock() -- the mock's clock (one advance step is 1/30 s)
	local want = at and "Entering" or "Rest"
	while ui().Phase ~= want and os.clock() - t0 < 8 do
		advance(1 / 30)
	end
	if at then
		t0 = os.clock()
		while os.clock() - t0 < at - 1e-6 do
			advance(1 / 30)
		end
		local snapped = type(Mock.SnapTweens) == "function" and Mock.SnapTweens() or 0
		note(fmt("mainmenu at %.2f s into the entrance: phase %s, %d tween values snapped", os.clock() - t0, tostring(ui().Phase), snapped))
	end
end
scenario("mainmenu", function(window)
	local at = window and tonumber(tostring(window):match("^at([%d%.]+)$"))
	if not at then
		advance(1.5)
	end
	local MMC = MM.controller()
	if at and LocalPlayer then
		local cfg = req("shared/Config")
		LocalPlayer:SetAttribute((cfg.Attr and cfg.Attr.ProfileLoaded) or "ProfileLoaded", true)
	end
	MM.settle(MMC, at)
	if at then
		return
	end
	if window == "updates" then
		MMC.OpenUpdates()
	elseif window == "credits" then
		-- (credits look B) the studio logos' uploaded ids drawn from their source PNGs (branding/)
		local ids = req("shared/TextureIds") or {}
		for key, png in pairs({ saintsfield_wordmark = "branding/saintsfield-wordmark.png", saintsfield_emblem = "branding/saintsfield-emblem.png" }) do
			if type(ids[key]) == "number" then
				LOCAL_IMAGES["rbxassetid://" .. fmt("%.0f", ids[key])] = png
			end
		end
		-- the window measures its signature and thank-you line with TextService:GetTextSize (the mock's is a flat
		-- 0.5 em per character): its MEASURE hook gets the renderer's font metrics instead (Mock.TextExtent)
		if type(MMC.CreditsMetrics) == "table" then
			MMC.CreditsMetrics.MEASURE = function(text, size, font, face)
				local probe = Instance.new("TextLabel") -- a fresh one: a face set before never sticks to the next text
				probe.Text, probe.TextSize, probe.Font = text, size, font
				if face then
					probe.FontFace = face
				end
				return (Mock.TextExtent(probe))
			end
		end
		MMC.OpenCredits()
	end
	advance(0.6)
end)
-- loading:<percent> (kit B U3): the same moment with the gui's Progress set to <percent> (the blocks and the caption draw from
-- it; the screen only ever moves it forward itself), for the 0 / 50 / 100 % renders
scenario("loading", function(pct)
	local n = tonumber(pct)
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = n and pg and pg:FindFirstChild("NimbusLoading")
	if gui then
		gui:SetAttribute("Progress", math.max(0, math.min(1, n / 100)))
		advance(2)
	end
end)
scenario("settings", function(where)
	local MMC = MM.controller()
	advance(0.5)
	if where == "hud" then
		MMC.Play()
		advance(6)
	end
	MMC.OpenSettings()
	advance(0.6)
end)
-- updates[:hud] (kit B U5): the WHAT'S NEW window over the menu (":hud" = after PLAY, over the game HUD), like settings
scenario("updates", function(where)
	local MMC = MM.controller()
	advance(0.5)
	if where == "hud" then
		MMC.Play()
		advance(6)
	end
	MMC.OpenUpdates()
	advance(0.6)
end)
-- [owner: menu] end

-- [owner: dungeonclient] begin
-- Phase 5 side panels of dungeonclient (W4): the Dungeon window + run card + End card (DungeonController), the obby
-- level picker (ObbyController), the Champion Ring and Arena windows (ArenaController, docked; arena:trials is gone).
--   arena[:<view>]          team | team4 | newteam (MenuController, unchanged) | duels | raid | leaders | side | practice | dare
--                           (a practice invite on the side card) | dungeon[:<dview>] (= dungeon:<dview>)
--   dungeon[:<dview>]       lobby (default: the window, two open parties) | party (a member, READY not pressed) |
--                           leader (the leader: KICK, START, the 30 s READY clock) | countdown (window closed: the side
--                           card "Dungeon in 5...") | run (the battle HUD + the run card, a party of 2, one downed) |
--                           loot (the room-cleared toast) | treasure (the chest) | end (floor cleared: totals, first
--                           clear, unlock) | wipe (the End card of a lost run)
--   obby[:<oview>]          picker (default: Hard picked, Extreme open, Saint locked) | party (on the pad as the leader:
--                           CHANGE opens the picker) | toast (the "Extreme unlocked!" toast after a won match)
--   ring[:new|record]       the Champion Ring window with the evolved team (EVO badges)
local DGC = {}

function DGC.profile(extra)
	if CAREUI and CAREUI.profile then
		CAREUI.profile()
	end
	local St = req("client/State", true)
	local snap = St and St.Get and St.Get() or nil
	if type(snap) ~= "table" or next(snap.Pets or {}) == nil then
		snap = snapshot()
	end
	local copy = {}
	for k, v in pairs(snap) do
		copy[k] = v
	end
	copy.Stats = { Matches = 30, Wins = 14, TokensEarned = 2400, Spins = 9, BestTimes = { Easy = 212.4, Medium = 265.1, Hard = 402.8 } }
	copy.Dungeon = { Best = 4, Cleared = { true, true, true, true, false, false, false, false, false, false, false, false }, Runs = 12, Clears = 7 }
	for k, v in pairs(extra or {}) do
		copy[k] = v
	end
	toClient("ProfileSync", copy)
	advance(0.4)
end

function DGC.me()
	return LocalPlayer.UserId, LocalPlayer.Name
end

function DGC.parties()
	return {
		{ Leader = 501, LeaderName = "StormChaser", Floor = 3, Count = 2, Max = 4, Open = true, InRun = false },
		{ Leader = 502, LeaderName = "CloudyKnight", Floor = 5, Count = 3, Max = 4, Open = true, InRun = true, Room = 2 },
		{ Leader = 503, LeaderName = "PuddleFan", Floor = 2, Count = 4, Max = 4, Open = false, InRun = false },
	}
end

function DGC.record()
	return { Best = 4, Cleared = { true, true, true, true, false, false, false, false, false, false, false, false }, Runs = 12, Clears = 7 }
end

function DGC.dungeon(view)
	view = tostring(view or "lobby"):lower()
	-- (U9-7 look) the End card's reason row and the phone chip measure their text (DungeonController.Metrics.MEASURE): the
	-- renderer's font metrics, wrapped as the drawing wraps (the mock's GetTextSize is a flat 0.5 em and never wraps)
	local DCm = req("client/Controllers/DungeonController")
	local ThemeM = req("shared/Theme")
	if DCm and type(DCm.Metrics) == "table" then
		local probe = Instance.new("TextLabel")
		DCm.Metrics.MEASURE = function(label, text, width)
			local role = label:GetAttribute("FontRole")
			text = tostring(text or "")
			if ThemeM and role and ThemeM.CapsRoles and ThemeM.CapsRoles[role] then
				text = ThemeM.Caps(text)
			end
			probe.FontFace = label.FontFace
			probe.TextSize = label.TextSize
			probe.Text = text
			local w, h = Mock.TextExtent(probe, width)
			return Vector2.new(w, h)
		end
	end
	DGC.profile()
	local me, myName = DGC.me()
	if type(Mock.AddPlayer) == "function" then
		pcall(Mock.AddPlayer, "StormChaser", 501)
		pcall(Mock.AddPlayer, "CloudyKnight", 502)
	end
	local lobby = { Parties = DGC.parties(), Mine = nil, Record = DGC.record() }
	if view == "party" then
		lobby.Mine = { Leader = 501, Floor = 3, Members = {
			{ UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
			{ UserId = me, Name = myName, Ready = false, Power = 310 },
		} }
	elseif view == "leader" or view == "countdown" then
		lobby.Mine = { Leader = me, Floor = 4, Countdown = (view == "countdown") and 5 or 24, Members = {
			{ UserId = me, Name = myName, Ready = true, Power = 310 },
			{ UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
			{ UserId = 502, Name = "CloudyKnight", Ready = view == "countdown", Power = 188 },
		} }
	end
	toClient("DungeonState", "Lobby", lobby)
	advance(0.3)
	if view == "lobby" or view == "party" or view == "leader" then
		toClient("OpenPanel", "Dungeon", { Floor = 3 })
		advance(1.5)
		return
	end
	if view == "countdown" then
		advance(1.2)
		return
	end
	-- inside a run: the battle HUD of the room fight (battleclient's scene), the run id in InBattle
	local runPayload = { RunId = "D7", Floor = 3, Name = "Flooded Vaults", Element = "Water", Room = 2, RoomCount = 4, Wave = 2, Waves = 2,
		State = "Fight", Members = { { UserId = me, Name = myName, Downed = false, Left = false }, { UserId = 501, Name = "StormChaser", Downed = true, Left = false } },
		Joinable = true }
	if view == "run" or view == "loot" then
		if SCENARIOS.battle then
			try("battle scene", SCENARIOS.battle, "dungeon", "fight")
		end
	end
	LocalPlayer:SetAttribute(Config.Attr.InBattle or "InBattle", "D7")
	if view == "treasure" or view == "end" or view == "wipe" then
		runPayload.State = "Treasure"
		runPayload.Room = 4
		runPayload.Wave = 2
	end
	if view == "loot" then
		runPayload.State = "Corridor"
		runPayload.Phase = "Walk"
	end
	toClient("DungeonState", "Run", runPayload)
	advance(0.3)
	if view == "loot" or view == "treasure" or view == "end" then
		toClient("DungeonState", "Loot", { Room = 1, Cash = 340, Tokens = 24, Xp = 70, LevelUps = 0 })
		toClient("DungeonState", "Loot", { Room = 2, Cash = 380, Tokens = 24, Xp = 70, LevelUps = 1 })
	end
	if view == "treasure" or view == "end" then
		toClient("DungeonState", "Loot", { Room = 4, Cash = 910, Tokens = 72, Xp = 220, LevelUps = 0 })
		toClient("DungeonState", "Chest", { Kind = "Tokens", Amount = 50 })
	end
	if view == "end" then
		toClient("DungeonState", "End", { Floor = 3, Name = "Flooded Vaults", Cleared = true, Reason = "Cleared", Room = 4,
			Totals = { Cash = 1630, Tokens = 170, Xp = 360, Gems = 0 }, FirstClear = { Tokens = 900, Gems = 5 }, Unlocked = 4, NewBest = 3 })
		LocalPlayer:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
	elseif view == "wipe" then
		toClient("DungeonState", "End", { Floor = 5, Name = "Ember Forge", Cleared = false, Reason = "Wipe", Room = 3,
			Totals = { Cash = 520, Tokens = 52, Xp = 160, Gems = 0 } })
		LocalPlayer:SetAttribute(Config.Attr.InBattle or "InBattle", nil)
	end
	advance(0.8)
end

do
	local phase3Arena = SCENARIOS.arena
	scenario("arena", function(view, arg)
		view = tostring(view or "team"):lower()
		if view == "dungeon" then
			DGC.dungeon(arg)
			return
		end
		if view == "trials" then
			note("arena:trials is gone (Phase 5): showing arena:dungeon")
			DGC.dungeon("lobby")
			return
		end
		if view == "dare" then
			-- (kit-b U9-7) the boss gate pillar's dare panel (RaidGateController.OpenDare) over the raid's state
			if phase3Arena then
				phase3Arena("raid", arg)
			end
			local RG = req("client/Controllers/RaidGateController", true)
			if RG and type(RG.OpenDare) == "function" then
				try("dare", RG.OpenDare)
			end
			advance(1.2)
			return
		end
		if view == "practice" then
			DGC.profile()
			toClient("BattleState", "Lobby", {
				Queue = { Queued = false },
				Invites = { { FromUserId = 501, FromName = "StormChaser", Trophies = 1210, Power = 2380, ExpiresIn = 24, Practice = true } },
			})
			advance(1.2)
			return
		end
		if phase3Arena then
			phase3Arena(view, arg)
		end
	end)
end

-- [held-calls hc-arena] begin
-- (held-calls C52 fix round 1, Opus stand-in for Fable, owner decision 16; PLAN.md 2.3: a lane's own views in its own
-- block) arena:raid:tier: the Raid page scrolled so its "Your tier" tile (the tier chip, the legend line naming the chips'
-- icons and the chips) is in view: on a short landscape phone (844x390, 640x360) the tile sits under the page's fold, so
-- arena:raid never showed it there. The page's scroller (Page_Raid.Scroll) gets the CanvasPosition that brings the tile's
-- top 8 px under its top edge, never past the canvas' end; a note says where it scrolled
-- (held-calls C16, lane hc-gate) arena:raid:tier:<variant>: the same view with a team of another fight tier, for the
-- tile's "Recommended" row: starter (the default team), mid-under / mid-over, high-under / high-over (the team's power
-- under, or at or over, the tier's Recommended power: BattleCatalog.RaidTiers) and max. The team's three pets get the
-- tier's levels (and an evolution stage where the power asks for it); the first try that gives the wanted side of N is
-- kept, and a note says the team's power, the N and the tier the chip then shows. Where the default team's species
-- cannot reach N inside the tier (High: 2,317 at 79/79/79, fully evolved, against 9,400) the last try fields the
-- ladder's own reference species (tools/sim_battle.lua SIM.RaidTeams.High, here without the Golden one).
-- arena:raid:tier:<variant>:foot scrolls the tile's FOOT to 8 px over the view's bottom instead (a view shorter than the
-- tile, 568x320: its last row, the "Recommended" one, is then in the picture)
do
	local arenaBefore = SCENARIOS.arena
	local VARIANTS = {
		["mid-under"] = { "Mid", false }, ["mid-over"] = { "Mid", true },
		["high-under"] = { "High", false }, ["high-over"] = { "High", true },
		["max"] = { "Max", nil }, ["starter"] = { "Starter", nil },
	}
	local function tierTeam(variant)
		local want = VARIANTS[variant]
		local BCat = req("shared/BattleCatalog", true)
		local St = req("client/State", true)
		local TF = req("client/UI/TeamFaces", true)
		local row = want and BCat and BCat.RaidTierById(want[1])
		if not (row and St and TF and type(St.Get) == "function") then
			note("arena:raid:tier:" .. tostring(variant) .. ": no such variant, or the catalog / State / TeamFaces did not load")
			return
		end
		if want[1] == "Starter" then
			note(fmt("arena:raid:tier:starter: the default team, power %d", TF.Power()))
			return
		end
		local snap = St.Get()
		local team = snap.Teams and snap.Teams.Presets and snap.Teams.Presets[snap.Teams.Active or 1] or {}
		local lo, hi = row.Level[1], row.Level[2]
		local n = tonumber(row.Recommended)
		local tries = {}
		if want[2] == false then
			tries = { { { lo, 1, 1 }, 0 }, { { lo, lo, lo }, 0 } }
		elseif want[2] == true then
			tries = { { { hi, hi, hi }, 0 }, { { hi, hi, hi }, 1 }, { { hi, hi, hi }, 2 },
				{ { hi, hi, hi }, 2, { "cloudy_dragon", "stormfang", "eclipse_dragon" } } }
		else
			tries = { { { hi, hi, hi }, 2 } }
		end
		local power, used = 0, nil
		for _, try1 in ipairs(tries) do
			snap.PetLevels = snap.PetLevels or {}
			snap.PetGrowth = snap.PetGrowth or {}
			if try1[3] then
				team = try1[3]
				snap.Pets = snap.Pets or {}
				snap.Discovered = snap.Discovered or {}
				for _, key in ipairs(team) do
					snap.Pets[key] = math.max(1, tonumber(snap.Pets[key]) or 0)
					snap.Discovered[key] = true
				end
				snap.Teams.Presets[snap.Teams.Active or 1] = team
				snap.Equipped = team
			end
			for i, key in ipairs(team) do
				snap.PetLevels[key] = { Level = try1[1][i] or 1, Xp = 0 }
				snap.PetGrowth[key] = { Evo = try1[2] }
			end
			toClient("ProfileSync", snap)
			advance(1.5)
			power, used = TF.Power(), try1
			if want[2] == nil or n == nil or (want[2] and power >= n) or (want[2] == false and power < n) then
				break
			end
		end
		local RG = req("client/Controllers/RaidGateController", true)
		local okTier, shown = pcall(function()
			return RG.Tier().Id
		end)
		note(fmt("arena:raid:tier:%s: %s at levels %d/%d/%d, evolution %d: team power %d, the tier's Recommended %s, the tier shown %s%s",
			variant, table.concat(team, ", "), used[1][1], used[1][2], used[1][3], used[2], power, tostring(n), okTier and tostring(shown) or "?",
			(n and want[2] ~= nil and ((want[2] and power < n) or (want[2] == false and power >= n))) and " (THE WANTED SIDE OF N WAS NOT REACHED)" or ""))
	end
	scenario("arena", function(view, arg, variant, align, ...)
		if tostring(view or ""):lower() ~= "raid" or tostring(arg or ""):lower() ~= "tier" then
			return arenaBefore(view, arg, variant, align, ...)
		end
		arenaBefore("raid")
		if variant ~= nil and tostring(variant) ~= "" then
			tierTeam(tostring(variant):lower())
		end
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local page = pg and pg:FindFirstChild("Page_Raid", true)
		local scroll = page and page:FindFirstChild("Scroll")
		local tile = scroll and scroll:FindFirstChild("TierLine", true)
		if not (scroll and scroll:IsA("ScrollingFrame") and tile) then
			note("arena:raid:tier: the Raid page's scroller or its TierLine tile was not found")
			return
		end
		local top = scroll.AbsolutePosition.Y
		local cp = scroll.CanvasPosition
		-- the content's foot in canvas px (the scroller's children and its bottom padding), so the scroll stops at the end
		local foot = 0
		for _, c in ipairs(scroll:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible then
				foot = math.max(foot, c.AbsolutePosition.Y + c.AbsoluteSize.Y - top + cp.Y)
			end
		end
		local padding = scroll:FindFirstChildOfClass("UIPadding")
		foot = foot + (padding and padding.PaddingBottom.Offset or 0)
		local want = tile.AbsolutePosition.Y - top + cp.Y - 8
		local y = math.max(0, math.min(want, foot - scroll.AbsoluteSize.Y))
		if tostring(align or ""):lower() == "foot" then
			-- (held-calls C16) the tile's foot 8 px over the view's bottom (further down than its top's place), never past the end
			y = math.max(y, math.min(want + 8 + tile.AbsoluteSize.Y + 8 - scroll.AbsoluteSize.Y, foot - scroll.AbsoluteSize.Y))
		end
		scroll.CanvasPosition = Vector2.new(cp.X, y)
		advance(0.4)
		note(fmt("arena:raid:tier: the Raid page scrolled to y %.0f (the tile at %.0f in the canvas, the content's foot %.0f, the view %.0f tall)",
			y, want + 8, foot, scroll.AbsoluteSize.Y))
	end)
end
-- [held-calls hc-arena] end

-- [held-calls hc-battle1] begin
-- (owner decision 66) raidclosed:<view>[:<team>[:<seconds left>]]: the raid closed for me after a win (1172 s left = 19:32; 0 = open).
-- Views: dare (the dare panel; team starter / mid / max), page (the Arena window's Raid page, scrolled to its reward line),
-- gate (the gate's tag at its own pixel size over the lobby, with the server's toast)
scenario("raidclosed", function(view, team, left)
	view, team = tostring(view or "dare"):lower(), tostring(team or "starter"):lower()
	left = tonumber(left) or 1172
	SCENARIOS.arena(view == "page" and "raid" or (view == "dare" and "dare" or "side"))
	local St = req("client/State", true)
	local RG = req("client/Controllers/RaidGateController", true)
	local function sync()
		local snap = St.Get()
		local level = ({ starter = 12, mid = 34, high = 60, max = 90 })[team] or 12
		for _, key in ipairs(snap.Teams.Presets[snap.Teams.Active or 1] or {}) do
			snap.PetLevels[key] = { Level = level, Xp = 0 }
		end
		snap.Battle.RaidRewardAt = left > 0 and math.floor(workspace:GetServerTimeNow()) - 1200 + left or 0
		toClient("ProfileSync", snap)
		toClient("ArenaState", { Raid = { Active = false, BossId = "storm_titan", Name = "Storm Titan", FloorHiddenIn = 0, NextBoss = "lava_golem", NextBossIn = 700, Closed = {}, Fights = {} },
			Double = { Active = false }, Leaderboard = {} })
		if view ~= "page" then
			toClient("BattleState", "Lobby", { Queue = { Queued = false }, Invites = {} })
		end
		advance(0.2)
	end
	sync()
	if view == "dare" then
		RG.OpenDare() -- (the rows of this team)
		advance(1)
		return
	end
	if view == "page" then
		advance(1)
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local page = pg:FindFirstChild("Page_Raid", true)
		local scroll = page and page:FindFirstChild("Scroll")
		local line = scroll and scroll:FindFirstChild("RewardLine", true)
		if line then
			local y = line.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y
			scroll.CanvasPosition = Vector2.new(0, math.max(0, y + 150 - scroll.AbsoluteSize.Y))
		end
		advance(0.4)
		return
	end
	local gate = make("Part", { Name = "RaidGate", Anchored = true, CanCollide = false, Size = Vector3.new(11, 8, 8), CFrame = CFrame.new(0, 6, -60) }, workspace)
	game:GetService("CollectionService"):AddTag(gate, "NC_RaidGate")
	RG.Refresh()
	advance(6)
	if left > 0 then
		toClient("Notify", fmt("You beat the boss! Come back in %d:%02d.", math.floor(left / 60), left % 60), "info", 3)
	end
	advance(0.8)
	local tag = workspace:FindFirstChild("RaidGateTag", true)
	if not tag then
		note("raidclosed:gate: no RaidGateTag")
		return
	end
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, LocalPlayer:FindFirstChildOfClass("PlayerGui"))
	local vp = Mock.Viewport
	mirrorCell(screen, tag, math.floor((vp.X - 380) / 2), math.floor(vp.Y * 0.3), 1, "")
end)
-- [held-calls hc-battle1] end

scenario("dungeon", function(view)
	DGC.dungeon(view)
end)

-- [held-calls hc-cards] begin
-- (held-calls I6, lane hc-cards: the + Invite block on the party cards; PLAN_hc-cards_I6.md section 8) the views the
-- older party views do not show: i6:leader = the Obby leader on the pad with 3 of 4 (party:leader's long names, one
-- removed: two rows of chips, the squeezed title row with Change), i6:party:three = an Obby member with 3 of 4, and
-- i6:dungeon:full = the Dungeon window as a member of a full party (4 members, Max 4: no block, the title row as today).
-- The block shows wherever SocialService's answer is true (the mock's default) and the party has a free seat.
-- i6:party = party's own state (a member, 2 of 4). The Obby views measure as Roblox does (homeRealMeasure: Theme.Measure
-- takes the renderer's font metrics), so the panel fits its title beside the block by the real words; the older party
-- views keep the mock's flat 0.5 em measure (on a phone they then draw a title the game sized too large)
scenario("i6", function(view, sub)
	view = tostring(view or "leader"):lower()
	sub = tostring(sub or ""):lower()
	if view == "leader" or view == "party" then
		local okMetrics, why = installMetrics()
		if not okMetrics then
			note("text metrics: " .. tostring(why))
		end
		homeRealMeasure(req("shared/Theme"))
	end
	if view == "party" and sub == "" then
		local medium = difficulty("Medium")
		toClient("PartyState", { PortalId = "Obby", Level = medium.Id, DifficultyName = medium.DisplayName, Color = medium.Color,
			Players = { { UserId = LocalPlayer.UserId, Name = LocalPlayer.Name }, { UserId = 77, Name = "Buddy" } }, Max = 4,
			Countdown = 12 })
		advance(1.2)
		return
	end
	if view == "leader" or (view == "party" and sub == "three") then
		local members = longMembers(false)
		members[4] = nil
		local leader = view == "leader"
		if not leader then
			members[1], members[2] = members[2], members[1] -- the leader is the first of the others; I am a member
		end
		local medium = difficulty("Medium")
		toClient("PartyState", { PortalId = "Obby", Level = medium.Id, Stars = medium.Stars, DifficultyName = medium.DisplayName,
			Color = medium.Color, LeaderUserId = leader and LocalPlayer.UserId or members[1].UserId, Players = members, Max = 4,
			Countdown = 12, Locked = true })
		advance(1.2)
		return
	end
	if view == "dungeon" and sub == "full" then
		DGC.dungeon("lobby") -- the window open, the renderer's measure in place
		local me, myName = DGC.me()
		toClient("DungeonState", "Lobby", { Parties = DGC.parties(), Record = DGC.record(), Max = 4, Mine = { Leader = 501, Floor = 3, Members = {
			{ UserId = 501, Name = "StormChaser", Ready = true, Power = 420 },
			{ UserId = me, Name = myName, Ready = false, Power = 310 },
			{ UserId = 502, Name = "CloudyKnight", Ready = false, Power = 188 },
			{ UserId = 503, Name = "PuddleFan", Ready = true, Power = 260 },
		} } })
		advance(1.2)
		return
	end
	note("i6: unknown view '" .. view .. (sub ~= "" and (":" .. sub) or "") .. "' (i6:leader, i6:party, i6:party:three, i6:dungeon:full)")
end)
-- [held-calls hc-cards] end

scenario("obby", function(view)
	view = tostring(view or "picker"):lower()
	DGC.profile()
	local me, myName = DGC.me()
	LocalPlayer:SetAttribute(Config.Attr.ObbyLevel or "ObbyLevel", "Hard")
	if view == "party" then
		toClient("PartyState", { PortalId = "Obby", Level = "Hard", Stars = 3, LeaderUserId = me, DifficultyName = "Hard", Color = difficulty("Hard").Color,
			Players = { { UserId = me, Name = myName }, { UserId = 77, Name = "Buddy" } }, Max = 4, Countdown = 12, Locked = true })
		LocalPlayer:SetAttribute("PortalLocked", "Obby")
		advance(0.6)
		local Hud = req("client/Controllers/HudController", true)
		if Hud and Hud._onChangeLevel then
			try("CHANGE", Hud._onChangeLevel)
		else
			toClient("OpenPanel", "Obby", {})
		end
		advance(1.2)
		return
	end
	if view == "toast" then
		-- (kit-b U9-8) a won Extreme match (the profile has beaten Hard: Saint opens) with its result card up; a screen with no
		-- room beside the card shows the toast once the match is over and the card has gone (back in the lobby)
		LocalPlayer:SetAttribute(Config.Attr.InMatch, true)
		toClient("MatchState", matchState({ DifficultyId = "Extreme", DifficultyName = "Extreme", Color = difficulty("Extreme").Color }))
		advance(0.6)
		toClient("MatchResult", { Won = true, Reason = "Finished", Seconds = 451, MatchTokens = 40, Bonus = 60, DifficultyId = "Extreme", DifficultyName = "Extreme", Stars = 4, TotalTokens = 60, Members = {} })
		advance(1.2)
		local tg = LocalPlayer.PlayerGui:FindFirstChild("NimbusObbyToast")
		local card = tg and tg:FindFirstChild("UnlockToast", true)
		if not (card and card.Visible) then
			LocalPlayer:SetAttribute(Config.Attr.InMatch, false)
			toClient("MatchState", nil)
			advance(1.4)
		end
		return
	end
	toClient("OpenPanel", "Obby", {})
	advance(1.2)
end)

scenario("ring", function(view)
	if CAREUI and CAREUI.profile then
		CAREUI.profile()
	elseif careProfile then
		careProfile(view == "new" and "new" or nil)
	end
	toClient("OpenPanel", "Ring", {})
	advance(2.5)
end)
-- [owner: dungeonclient] end

-- [owner: homefx+pets] begin
-- (follow windows, home signs / basket line if a scene is wanted)
-- [owner: homefx+pets] end

-- [owner: tutorial] begin
-- (tutorial panel + pointer scenes for chapters 2-4)
-- [owner: tutorial] end

-- [owner: hc-fight] begin
-- held-calls lane hc-fight, stage C (.superpowers/held-calls/PLAN.md section 4, "Render fixtures are this lane's own
-- block"): the views that draw C21, I11 and I3 cannot show the new rows as the scenes above send them (a won round's
-- LevelUps = 0, no Run.Ups, no dungeon End Ups, no Share message, toasts:burst fires its toasts on the client). This
-- block wraps the scenes (nothing above is edited) and adds the payloads the server sends after stage S:
--   battle:ring:next<n>          the won round's End with LevelUps = 3 ("3 level ups!")
--   battle:ring:next<n>:tokens   the line the approved risk names (PLAN C21, review 9): +$279, +79 XP, +5 tokens, 3 level
--                                ups. NOT A SERVER PAYLOAD: BattleCatalog.RingRewards pays Tokens only on a boss round's
--                                first win (BossTokens, 100), which always carries the record line; the server's own
--                                Tokens round is :boss below
--   battle:ring:next<n>:record[0]  (Fable gate round 2) a record round: the record line ("New record! Cash x3"), 3 level
--                                ups (record0: none)
--   battle:ring:next10:boss[0|k|k0]  (Fable gate round 2) the Tokens round as the server sends it: round 10's first win,
--                                BattleCatalog.RingRewards(10, ..., true)'s Xp (240), Tokens (100) and record line; Cash
--                                375 (k: 34500, a five-figure garden), 3 level ups (0 / k0: none)
--   (the between-round card's views measure as Roblox does: Theme.Measure takes the renderer's font metrics,
--   homeRealMeasure, as the spectator's views; the card places the level-up words on a row of their own by their real
--   width, which the mock's flat 0.5 em overstates)
--   battle:ring:result<n>[:long] the run's last End with Run.Ups: Stormfang Lv 20 (ready to evolve), Obsidian Phoenix
--                                and Magma Cub Lv 4; ":long": the catalog's three longest names, all ready, Lv 20
--   battle:raid[:<phase>][:gold] a live Share at 0.18 after the scene (":gold": 0.30); a won raid gets its last Share
--                                (Final) before the End, as BattleService sends it
--   battle:<mode>:<phase>:five   (and dungeon:run:five) a five-enemy dungeon wave ("+3 more" at 360x640)
--   battle:spectate:raid         a raid watched from the stands (three raiders, no InBattle)
--   battle:spectate[:raid]:tutorial  the same with the tutorial's folded quest strip up first (step 18, chapter 3)
--   dungeon:end                  the End's Ups (Stormfang Lv 20 ready, Magma Cub Lv 9)
--   loss[:<view>]                the pet that reaches Lv 20 carries Ready (the loss screen's "ready to evolve!")
--   toasts:burst:<a>[:<b>]:c21   toasts:burst without the synthetic level-up and round-won toasts (the server sends
--                                none for a ring round after C21): the round's End with LevelUps = 3, the card alone
--   pets:autofill                the Pets window right after Auto-fill best (the "Team filled" chip; no saved toast)
--   toasts:raidwin               the won raid's card with the raid's win toast (the top raider and that raider's share)
local HCF = { five = false }
-- (Fable gate round 2) the between-round card's rounds: Boss = BattleCatalog.RingRewards' Xp, Tokens and record line
HCF.RING = {
	record = { Record = true },
	record0 = { Record = true, LevelUps = 0 },
	boss = { Boss = true, Cash = 375 },
	boss0 = { Boss = true, Cash = 375, LevelUps = 0 },
	bossk = { Boss = true, Cash = 34500 },
	bossk0 = { Boss = true, Cash = 34500, LevelUps = 0 },
}
do
	local function catalogName(id)
		local PC = req("shared/PetCatalog", true)
		local def = PC and type(PC.Get) == "function" and PC.Get(id) or nil
		return (type(def) == "table" and def.Name) or id
	end
	-- the run's level-ups (Rewards.Run.Ups / the dungeon End's Ups): { Name, Level, Ready }
	function HCF.ups(long)
		if long then
			local out = {}
			for _, id in ipairs({ "starlight_unicorn", "frostling_penguin", "obsidian_phoenix" }) do
				out[#out + 1] = { Name = catalogName(id), Level = 20, Ready = true }
			end
			return out
		end
		return { { Name = catalogName("stormfang"), Level = 20, Ready = true }, { Name = catalogName("obsidian_phoenix"), Level = 4 },
			{ Name = catalogName("magma_cub"), Level = 4 } }
	end
	-- runs fn(...) with every Mock.ToClient passed through filter(remoteName, args, send, remote) first (args = { n, ... },
	-- changed in place; send(remote, ...) sends an extra message before it)
	function HCF.filtered(filter, fn, ...)
		local orig = Mock.ToClient
		Mock.ToClient = function(remote, ...)
			local args = { n = select("#", ...), ... }
			filter(remote and remote.Name, args, orig, remote)
			return orig(remote, unpack(args, 1, args.n))
		end
		local ok, err = pcall(fn, ...)
		Mock.ToClient = orig
		if not ok then
			error(err, 0)
		end
	end
	-- a raid watched from the stands: three raiders (77, 78, 79), the local player in none of them
	function HCF.spectateRaid()
		local Sim = req("shared/BattleSim", true)
		if not Sim then
			fail("BattleSim missing")
		end
		local me, id, bossId = LocalPlayer.UserId, "dump_battle", "storm_titan"
		local sim, why = Sim.new({ Seed = 11, Id = id, Mode = "Raid", Boss = bossId, Teams = {
			{ Owner = 77, Side = 1, Pets = BCDUMP.team(3, 2, 26), Auto = true },
			{ Owner = 78, Side = 1, Pets = BCDUMP.team(3, 4, 28), Auto = true },
			{ Owner = 79, Side = 1, Pets = BCDUMP.team(3, 0, 30), Auto = true },
		} })
		if not sim then
			fail("BattleSim.new failed: " .. tostring(why))
		end
		LocalPlayer:SetAttribute("InBattle", nil)
		local d = BCDUMP.startPayload(sim, id, me, 0, { Raid = { Tier = "Starter", BossId = bossId } })
		d.Names["79"] = "Mia"
		toClient("BattleState", "Start", d, id)
		BCDUMP.run(sim, id, 9)
	end

	local innerBattle = SCENARIOS.battle
	SCENARIOS.battle = function(mode, phase, extra)
		local m = (mode and mode ~= "") and mode:lower() or "fighter"
		local p = (phase and phase ~= "") and phase:lower() or "fight"
		local x = tostring(extra or ""):lower()
		if m == "spectate" then
			-- (I16) the spectator's cells fit their fighters' names with Theme.Measure (Hud.SetFit: the whole name, else its
			-- base name), which Roblox answers with the font; the mock's flat 0.5 em said "Bamboo Panda" fits a 640 x 360 cell
			-- and the render cut it. The renderer's metrics, as homepads' scene takes them
			installMetrics()
			homeRealMeasure(req("shared/Theme"))
		end
		if x == "notch" then
			-- (hc-hud2) a phone whose free top band is too short for the line (Roblox's buttons, a camera hole)
			Mock.TopbarInset = Rect.new(112, 0, 440, 58)
		end
		if m == "spectate" and (p == "wallet" or x == "wallet") then
			-- (review C) a real player's wallet, Cash, Gems and Tokens: on a short landscape phone the Gifts button stands left
			-- of the three strips, in the band the spectator's card reaches into
			local Cfg = req("shared/Config", true)
			LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Cash) or "Cash", 48200)
			LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Gems) or "Gems", 320)
			advance(0.3)
			if p == "wallet" then
				phase, p = nil, "fight"
			end
		end
		if m == "spectate" and (p == "tutorial" or x == "tutorial") then
			-- (Fable gate round 1, I16) a new player still in the tutorial watching from the stands: chapter 3 sends them to the
			-- Battle Arena and the raid floor, where spectating starts by itself, so the folded quest strip (step 18) is up
			-- before the fight; the spectator's card keeps off it
			tutorialMetrics()
			toClient("TutorialState", tutorialPayload(18))
			advance(5)
			if p == "tutorial" then
				phase, p = nil, "fight"
			end
		end
		if m == "spectate" and p == "raid" then
			HCF.spectateRaid()
			return
		end
		if m == "ring" and p:match("^next") then
			-- (Fable gate round 2, C21) the between-round card measures its level-up words with Theme.Measure, which Roblox
			-- answers with the font: the renderer's metrics, as the spectator's views take them
			homeRealMeasure(req("shared/Theme"))
		end
		-- (Fable gate round 2, C21) the record round and the server's own Tokens round (BattleCatalog.RingRewards)
		local ringFx = nil
		if m == "ring" and HCF.RING[x] then
			local BCat = req("shared/BattleCatalog", true)
			local round = tonumber(p:match("(%d+)$")) or 8
			ringFx = {}
			for k, v in pairs(HCF.RING[x]) do
				ringFx[k] = v
			end
			if ringFx.Boss then
				local rr = BCat and type(BCat.RingRewards) == "function" and BCat.RingRewards(round, 0, true) or nil
				if type(rr) ~= "table" or not ((tonumber(rr.Tokens) or 0) > 0) then
					fail("battle:ring:next" .. round .. ":" .. x .. ": not a boss round (BattleCatalog.RingRewards pays no Tokens)")
				end
				ringFx.Xp, ringFx.Tokens, ringFx.Record = rr.Xp, rr.Tokens, rr.Record == true
				ringFx.Boss = nil
			end
		end
		local five = x == "five" or HCF.five
		local Sim = req("shared/BattleSim", true)
		local spawn = Sim and Sim.SpawnEnemies
		if five and spawn then
			-- a fifth wild pet in the wave (the scene's own four, one more of the first kind)
			Sim.SpawnEnemies = function(self, wave, opts)
				if type(wave) == "table" and #wave == 4 and wave[1] then
					local extraPet = {}
					for k, v in pairs(wave[1]) do
						extraPet[k] = v
					end
					extraPet.Key = tostring(extraPet.Key) .. "_hcf5"
					extraPet.Level = (tonumber(extraPet.Level) or 24) + 1
					extraPet.Boss = nil
					table.insert(wave, 4, extraPet)
				end
				return spawn(self, wave, opts)
			end
		end
		local ok, err = pcall(HCF.filtered, function(name, args, send, remote)
			if name ~= "BattleState" or args[1] ~= "End" or type(args[2]) ~= "table" then
				return
			end
			local e, rw = args[2], args[2].Rewards
			if type(rw) ~= "table" then
				return
			end
			if e.Mode == "Ring" then
				if rw.Won and rw.Next then
					rw.LevelUps = 3
					if x == "tokens" then
						-- (not a server payload: the plan's approved-risk line; see the block's head)
						rw.Cash, rw.Xp, rw.Tokens = 279, 79, 5
					end
					for k, v in pairs(ringFx or {}) do
						rw[k] = v
					end
				elseif rw.Final and type(rw.Run) == "table" then
					rw.Run.Ups = HCF.ups(x == "long")
				end
			elseif e.Mode == "Raid" and tonumber(rw.Share) then
				send(remote, "Share", { Share = rw.Share, Final = true }, args[3])
			end
		end, innerBattle, mode, phase)
		if five and spawn then
			Sim.SpawnEnemies = spawn
		end
		if not ok then
			error(err, 0)
		end
		if m == "raid" and (p == "fight" or p == "full" or p == "ready" or p == "solo" or p == "danger" or p == "out" or p == "armed" or p == "note") then
			toClient("BattleState", "Share", { Share = (x == "gold") and 0.30 or 0.18 }, "dump_battle")
			advance(0.4)
			if p == "out" then
				toClient("BattleState", "Area", { BattleId = "dump_battle", Out = true, Left = 3 }, "dump_battle")
				advance(0.2)
			elseif p == "armed" then
				local gui = LocalPlayer.PlayerGui:FindFirstChild("NimbusBattle")
				Mock.Click(gui.Root.LeaveButton)
				advance(0.2)
			end
		end
	end

	local innerDungeon = SCENARIOS.dungeon
	SCENARIOS.dungeon = function(view, extra)
		HCF.five = tostring(extra or ""):lower() == "five"
		local loot = tostring(view or ""):lower() == "loot"
		if loot then
			-- (review C, C21) the loot chip sizes itself to its words and the level-up count with Theme.Measure, which Roblox
			-- answers with the font; the mock's flat 0.5 em drew "+70.." cut in the render. The renderer's metrics, as the
			-- spectator's cells take them
			installMetrics()
			homeRealMeasure(req("shared/Theme"))
		end
		local ok, err = pcall(HCF.filtered, function(name, args, send, remote)
			if name == "DungeonState" and args[1] == "End" and type(args[2]) == "table" and args[2].Cleared then
				args[2].Ups = { { Name = catalogName("stormfang"), Level = 20, Ready = true }, { Name = catalogName("magma_cub"), Level = 9 } }
			end
			-- (review C: dungeon:loot left the room's fight up, so a phone's chip was its LEAVE alone and the loot never showed)
			-- the room's fight ends as the server ends it (a cleared room: no result card) before the run walks on and pays
			if loot and name == "DungeonState" and args[1] == "Run" and type(args[2]) == "table" and args[2].State == "Corridor" then
				local battleRemote = remote and remote.Parent and remote.Parent:FindFirstChild("BattleState")
				if battleRemote then
					send(battleRemote, "End", { BattleId = "dump_battle", Mode = "Dungeon", Outcome = "Win", Won = true, Spectator = false, Reason = "Cleared",
						Rewards = { Dungeon = true } }, "dump_battle")
				end
			end
		end, innerDungeon, view)
		HCF.five = false
		if not ok then
			error(err, 0)
		end
	end

	local innerLoss = SCENARIOS.loss
	SCENARIOS.loss = function(view, ...)
		local LS = req("client/Controllers/LossScreen", true)
		local show = LS and LS.Show
		if show then
			LS.Show = function(payload, ...)
				for _, entry in ipairs(type(payload) == "table" and type(payload.Pets) == "table" and payload.Pets or {}) do
					if type(entry) == "table" and (tonumber(entry.After) or 0) >= 20 and (tonumber(entry.Before) or 0) < 20 then
						entry.Ready = true
					end
				end
				return show(payload, ...)
			end
		end
		local ok, err = pcall(innerLoss, view, ...)
		if show then
			LS.Show = show
		end
		if not ok then
			error(err, 0)
		end
	end

	local innerToasts = SCENARIOS.toasts
	SCENARIOS.toasts = function(over, a, b, c)
		if over == "raidstart" then
			-- (review C) the raid's start toast as BattleService sends a fighter at the Start: on a short landscape phone the
			-- fight strip shows its teaching sentence's strip form
			SCENARIOS.battle("raid", "fight")
			toClient("Notify", "You fight Storm Titan (Starter tier)! DASH out of glowing circles and lines.", "info", 4)
			advance(0.9)
			return
		end
		if over == "spectatedock" then
			-- (review C) a spectator (no InBattle) with the Arena window docked beside the arena: no fight strip, the column
			SCENARIOS.battle("spectate")
			SCENARIOS.arena(a or "raid")
			toClient("Notify", "Welcome back to Nimbus Climb! Your pets missed you.", "info", 4)
			advance(0.9)
			return
		end
		if over == "raidwin" then
			-- the raid's win toast as EventService sends it after stage S (the top raider still in, that raider's paid share),
			-- over the won raid's result card
			SCENARIOS.battle("raid", "won")
			toClient("Notify", "Storm Titan (Starter) was defeated by 3 raiders! Top damage: Mia, 41%", "good", 6)
			advance(0.9)
			return
		end
		if over == "burst" and (a == "c21" or b == "c21" or c == "c21") then
			a = (a ~= "c21") and a or nil
			-- (Fable gate round 2) the between-round card measures as Roblox does (the block's head)
			homeRealMeasure(req("shared/Theme"))
			local Cfg = req("shared/Config", true)
			LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Cash) or "Cash", 48200)
			LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Gems) or "Gems", 320)
			SCENARIOS.battle("ring", "fight3")
			Mock.ClampWrappedLines = true
			LocalPlayer:SetAttribute("InBattle", "dump_battle")
			toClient("BattleState", "End", { BattleId = "dump_battle", Mode = "Ring", Outcome = "Win", Won = true, Spectator = false, Reason = "Wipe",
				Rewards = { Won = true, Next = 4, Round = 3, Cash = 279, Xp = 79, Tokens = 0, Record = true, LevelUps = 3 } }, "dump_battle")
			advance(0.1)
			local mid = type(a) == "string" and tonumber(a:match("^i([%d%.]+)$")) or nil
			if mid then
				advance(math.max(0, mid - 0.1))
				return
			end
			local BCat = req("shared/BattleCatalog", true)
			advance(math.max(0.1, ((BCat and type(BCat.Ring) == "table" and tonumber(BCat.Ring.Intermission)) or 3) - 0.1))
			SCENARIOS.battle("ring", "fight4")
			advance(math.max(0, (tonumber(a) or 0) - 1.5))
			return
		end
		return innerToasts(over, a, b, c)
	end

	local innerPets = SCENARIOS.pets
	SCENARIOS.pets = function(view, ...)
		if view ~= "autofill" then
			return innerPets(view, ...)
		end
		innerPets(nil)
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		local gui = pg and pg:FindFirstChild("NimbusPets")
		local button = gui and gui:FindFirstChild("AutoFill", true)
		if button then
			Mock.Click(button)
		else
			note("pets:autofill: no AutoFill button in NimbusPets")
		end
		advance(0.6)
	end
end
-- [owner: hc-fight] end

-- [held-calls hc-cards I2] begin
-- (held-calls I2 cards stage, PLAN_hc-cards_I2cards.md section 8) the restart rows on the two end cards, sent on top of
-- today's views as the server sends them after the I2 server stage (the dungeon view's own run "D7", floor 3; the obby
-- win on Easy). Nothing above is edited: this block wraps SCENARIOS.dungeon (hc-fight's wrapper, "five" stays its own)
-- and SCENARIOS.results.
--   dungeon:end:solo      the birth Open (Solo, Next 4) before the End, the For (30 s) after it: [Leave][Again][Next floor]
--   dungeon:end:leader    the same as the party's leader
--   dungeon:end:nonext    the leader, no next floor (Next nil): [Leave][Again] (Again green)
--   dungeon:end:wait      the leader before the For: [Leave][Waiting for your party]
--   dungeon:end:member    a member after the For: [Leave][The leader picks what's next]
--   dungeon:end:note      a member after the leader's tap (Go: floor 4, In 3): [Leave][Floor 4 starts in 3]
--   dungeon:end:solocount the solo player's own Go (floor 4, In 3)
--   dungeon:end:locked    the leader after a tap on Next floor (no Go yet): the planks locked
--   dungeon:end:off       the leader's record dies (Off): today's card with OK
--   results:win:leader    the own MatchResult's Lead = me, no Next: [Play again] (green)
--   results:win:unlock    Lead = me, Next = Medium: [Play again][Try Medium]
--   results:win:longnext  Lead = me, Next = Extreme (the longest level name)
--   results:win:member    Lead = Buddy (77): [Leave][The leader picks what's next]
--   results:win:note      a member after the leader's tap: MatchState "Ended" with Restart { Easy, In 3 } and my Stay
--   results:win:nolead    no Lead in the own MatchResult, MatchState's Lead = 77 (CL11): today's card
--   results:win:today     (fix round 2) today's card, no Lead and no Ended MatchState, real widths, :nolead's clock;
--   dungeon:end:today     likewise today's End card with no record, real widths, :off's clock (the hidden cases' pixel pairs)
do
	local DUNGEON_STATES = { solo = true, leader = true, nonext = true, wait = true, member = true, note = true, solocount = true, locked = true, off = true,
		today = true }
	local innerDungeonI2 = SCENARIOS.dungeon
	SCENARIOS.dungeon = function(view, extra, ...)
		local v, x = tostring(view or ""):lower(), tostring(extra or ""):lower()
		if v ~= "end" or not DUNGEON_STATES[x] then
			return innerDungeonI2(view, extra, ...)
		end
		homeRealMeasure(req("shared/Theme")) -- (fix round 1) the rows' words at the renderer's real widths
		if x == "today" then
			-- (fix round 2) today's End card (no record at all) under the same real measure and the same clock as :off, so
			-- the hidden case compares with it pixel for pixel (c4_fr2_hidden.py)
			local okT, errT = pcall(HCF.filtered, function() end, innerDungeonI2, "end")
			if not okT then
				error(errT, 0)
			end
			advance(0.8)
			return
		end
		local role = (x == "member" or x == "note") and "Member" or ((x == "solo" or x == "solocount") and "Solo" or "Leader")
		local nextF = (x ~= "nonext") and 4 or nil
		local ok, err = pcall(HCF.filtered, function(name, args, send, remote)
			if name == "DungeonState" and args[1] == "End" and type(args[2]) == "table" and args[2].Cleared then
				send(remote, "Restart", { Id = "D7", Open = true, Role = role, Floor = 3, Next = nextF })
			end
		end, innerDungeonI2, "end")
		if not ok then
			error(err, 0)
		end
		if x ~= "wait" then
			toClient("DungeonState", "Restart", { Id = "D7", Open = true, Role = role, Floor = 3, Next = nextF, For = 30 })
			advance(0.5)
		end
		if x == "note" or x == "solocount" then
			toClient("DungeonState", "Restart", { Id = "D7", Go = true, Floor = 4, In = 3 })
			advance(0.3)
		elseif x == "locked" then
			local pg = LocalPlayer:FindFirstChild("PlayerGui")
			local b = pg and pg:FindFirstChild("EndNextButton", true)
			if b then
				Mock.Click(b)
			else
				note("dungeon:end:locked: no EndNextButton on the End card")
			end
			advance(0.3)
		elseif x == "off" then
			toClient("DungeonState", "Restart", { Id = "D7", Off = true })
			advance(0.3)
		end
	end

	local RESULT_STATES = { leader = true, unlock = true, longnext = true, member = true, note = true, nolead = true, today = true }
	local innerResultsI2 = SCENARIOS.results
	SCENARIOS.results = function(outcome, sub, ...)
		local o, x = tostring(outcome or ""):lower(), tostring(sub or ""):lower()
		if o ~= "win" or not RESULT_STATES[x] then
			return innerResultsI2(outcome, sub, ...)
		end
		-- (fix round 1) the rows weigh their words by Theme.Measure: the renderer's real widths, as the game's GetTextSize
		homeRealMeasure(req("shared/Theme"))
		if x == "today" then
			-- (fix round 2) today's card (no Lead, no Ended MatchState) under the same real measure and clock as :nolead
			local okT, errT = pcall(HCF.filtered, function() end, innerResultsI2, "win")
			if not okT then
				error(errT, 0)
			end
			advance(0.4)
			return
		end
		local me = LocalPlayer.UserId
		local lead = (x == "member" or x == "note" or x == "nolead") and 77 or me
		local nextId = (x == "unlock") and "Medium" or ((x == "longnext") and "Extreme" or nil)
		local ok, err = pcall(HCF.filtered, function(name, args)
			if name == "MatchResult" and type(args[1]) == "table" and x ~= "nolead" then
				args[1].Lead = lead
				args[1].Next = nextId
			end
		end, innerResultsI2, "win")
		if not ok then
			error(err, 0)
		end
		local members = matchState().Members
		for _, m in ipairs(members) do
			m.Finished, m.Downed = true, false
		end
		local over = { Phase = "Ended", Lead = lead, Members = members }
		if x == "note" then
			over.Restart = { Level = "Easy", In = 3 }
			members[1].Stay = true
		end
		toClient("MatchState", matchState(over))
		advance(0.4)
	end
end
-- [held-calls hc-cards I2] end

-- [gui-redo] begin
-- picker[:train|:upgrade|:mix]  gui-redo Task 6: the shared pet picker sheet (client/UI/PetPicker) over the lobby with a
--                       24-pet collection (the mock's pets and more, a hybrid, a Golden and a Rainbow copy, copies 5 / 4 /
--                       3 / 2 / 1, a 3-pet team): train = Train context, one pet in training (its live chip), the second
--                       team pet selected; upgrade = Upgrade context, Maple Fox (x5) selected, the 1-2 copy cards dimmed, the
--                       training pet blocked; mix = Mix context for the Style slot with Maple Fox in the Body slot, so every
--                       Maple Fox finish is blocked ("In Body")
local PICKDUMP = {
	FIX = {
		{ "storm_tabby", 22, 1 }, { "aurora_fox", 34, 1, 1 }, { "ember_phoenix", 41, 1, 1 }, { "maple_fox", 12, 5 },
		{ "maple_fox@Rainbow", 3, 1 }, { "pebble_pup", 8, 4 }, { "honey_bunny", 20, 3 }, { "mochi_slime", 15, 2 },
		{ "bubble_axolotl", 6, 2 }, { "pip_penguin", 5, 2 }, { "stormfang", 11, 1 }, { "twilight_dragon", 33, 1 },
		{ "moonlit_owl", 27, 1 }, { "candy_unicorn", 25, 1 }, { "cherry_panda", 18, 1 }, { "biscuit_bear", 14, 1 },
		{ "hyb:h1", 13, 1 }, { "sleepy_owl", 9, 1 }, { "sleepy_owl@Golden", 10, 1 }, { "bamboo_panda", 19, 1 },
		{ "blossom_bunny", 21, 1 }, { "frostling_penguin", 23, 1 }, { "sunbeam_bear", 30, 1 }, { "cloudy_dragon", 28, 1 },
	},
}
function PICKDUMP.profile()
	local snap = snapshot()
	local pets, tiers, levels, growth, hybrids = {}, {}, {}, {}, {}
	for _, f in ipairs(PICKDUMP.FIX) do
		local key, level, copies, evo = f[1], f[2], f[3], f[4]
		local base, tier = key:match("^(.-)@(%a+)$")
		if key:sub(1, 4) == "hyb:" then
			hybrids[key:sub(5)] = { Body = "maple_fox", Style = "storm_tabby", Elements = { "Flame", "Storm" }, Name = "Foxby", Rarity = "Rare", Tier = "Normal", Seed = 7 }
		elseif tier then
			tiers[base] = tiers[base] or {}
			tiers[base][tier] = copies
			snap.Discovered[base] = true
		else
			pets[key] = copies
			snap.Discovered[key] = true
		end
		levels[key] = { Level = level, Xp = 5 }
		if evo then
			growth[key] = { Evo = evo }
		end
	end
	growth.storm_tabby = { Job = { Stat = "Speed", Ends = os.time() + 190, Rank = 5, Slot = 1, From = "Follow", Paid = 26250 } }
	snap.Pets, snap.Tiers, snap.Hybrids, snap.PetLevels, snap.PetGrowth = pets, tiers, hybrids, levels, growth
	snap.Equipped = { "aurora_fox", "ember_phoenix" }
	snap.Teams = { Presets = { { "aurora_fox", "ember_phoenix", "storm_tabby" }, {}, {} }, Active = 1, Slots = 3, Busy = { storm_tabby = "Training" } }
	snap.Home = { Level = 21, Prestige = 1, Stations = { Garden = 3, FusionMachine = 1 }, Garden = {}, Gym = {} }
	snap.Cash, snap.Gems = 48250, 85
	toClient("ProfileSync", snap)
	advance(0.5)
end
scenario("picker", function(view)
	PICKDUMP.profile()
	local PP = req("client/UI/PetPicker")
	if view == "upgrade" then
		PP.Open({ Context = "Upgrade", Title = "Pick a pet to upgrade", Selected = "maple_fox" })
	elseif view == "mix" then
		PP.Open({ Context = "Mix", Title = "Pick the Style pet", Blocked = { maple_fox = "In Body", ["maple_fox@Rainbow"] = "In Body" } })
	else
		PP.Open({ Context = "Train", Title = "Pick a pet to train", Selected = "ember_phoenix" })
	end
	advance(2.5)
end)
-- train:mats            gui-redo Task 8: the Training Place's mats row on the careui profile with a Lv 3 place (the
--                       Manor): the Rare training on mat 1, the Epic picked and waiting on mat 2 ("Pick a skill below"),
--                       mat 3 "+ Add a pet", mat 4 locked, and the Legend training on mat 5, a mat a Prestige closed (its
--                       lock badge). train[:<key>] stays the careui scene.
local trainScene = SCENARIOS.train
SCENARIOS.train = function(key, ...)
	if key ~= "mats" then
		return trainScene(key, ...)
	end
	local ids, snap = CAREUI.profile()
	snap.Home.Stations.Gym = 3
	snap.Home.Stations.House = 3
	local legend = snap.PetGrowth[ids.Legend]
	legend.Job = { Stat = "Defense", Ends = os.time() + 250, Rank = (legend.Defense or 0) + 1, Slot = 5, From = "Follow", Paid = 4800 }
	toClient("ProfileSync", snap)
	advance(0.5)
	toClient("OpenPanel", "Train", { Key = ids.Epic })
	advance(3)
end
-- daily[:locked|:play]  gui-redo Task 9: the Gifts window (DailyController, card A) with a VIP player on Week 2 Day 3
--                       (Streak 9, days 1-2 claimed, today's $1,450 ready: CLAIM!); locked = the same day held by the
--                       10-minute rule with 6 min to go; play = the Play time tab (Task 10, card B's gift boxes: 47 min
--                       played and paused, tiers 1-2 claimed, the 30 min gift ready, CLAIM ALL (1)); (held-calls C55 fix
--                       round 1) play<N> = the Play time tab N min into the day, paused, the gifts reached by then
--                       claimed (10 / 20 min) or ready: wide clocks (play0 "3h 0m", "1h 30m"; play16 "2h 44m", "1h 44m");
--                       week = every day claimed (Weeks 1 -> 2: the banner and the confetti)
local function dailyPayload(view)
	local now = workspace:GetServerTimeNow()
	local playMin = tonumber(tostring(view or ""):match("^play(%d+)$"))
	local days = {
		{ Kind = "Cash", Amount = 400, Claimed = true, Today = false },
		{ Kind = "Tokens", Amount = 50, Claimed = true, Today = false },
		{ Kind = "Cash", Amount = 1450, Claimed = false, Today = true },
		{ Kind = "Cash", Amount = 1000, Claimed = false, Today = false },
		{ Kind = "Tokens", Amount = 250, Claimed = false, Today = false },
		{ Kind = "Gems", Amount = 25, Claimed = false, Today = false },
		{ Kind = "Pet", PetId = "week_wisp", Claimed = false, Today = false },
	}
	local tiers = {
		{ Min = 10, Kind = "Cash", Amount = 200, Claimed = true, Ready = false },
		{ Min = 20, Kind = "Tokens", Amount = 40, Claimed = true, Ready = false },
		{ Min = 30, Kind = "Cash", Amount = 600, Claimed = false, Ready = true },
		{ Min = 60, Kind = "Gems", Amount = 10, Claimed = false, Ready = false },
		{ Min = 90, Kind = "Tokens", Amount = 150, Claimed = false, Ready = false },
		{ Min = 120, Kind = "Berries", Claimed = false, Ready = false },
		{ Min = 180, Kind = "Gems", Amount = 25, Claimed = false, Ready = false },
	}
	if playMin then
		for _, t in ipairs(tiers) do
			local reached = playMin >= t.Min
			t.Claimed = reached and t.Min <= 20
			t.Ready = reached and not t.Claimed
		end
	end
	local played = playMin or (view == "play" and 47 or 36)
	return {
		Loading = false, Streak = 9, Paid = 9, Weeks = 1, Pet = true, ReadyAt = now - 1, KeepUntil = now + 28 * 3600, StaleAt = 0,
		Cell = 3, Repair = false, Vip = true, StepBack = 0, Days = days, ServerNow = now,
		Unlock = { Need = 600, Left = view == "locked" and 330 or 0 },
		Play = { Seconds = played * 60, DayEnds = now + 5 * 3600 + 600, Active = view ~= "play" and not playMin, Tiers = tiers },
	}
end
scenario("daily", function(view)
	view = tostring(view or ""):lower()
	-- (held-calls C55) the window places each clock mark from TextService's width of its countdown: the renderer's font
	-- metrics, as Roblox measures (the mock's flat 0.5 em put the mark on "43m" and off "1h 13m" by 6 px)
	homeRealMeasure(req("shared/Theme"))
	toClient("DailyState", dailyPayload(view))
	advance(0.5)
	local DC = req("client/Controllers/DailyController")
	DC.Open({ Tab = (view == "play" or view:match("^play%d+$")) and "Play" or "Daily" })
	advance(1.5)
	if view == "week" then
		-- (kit-b U9-4) day 7 claimed on a paid week (Weeks 1 -> 2): the banner and the confetti, caught mid-fall (the
		-- confetti plays on High graphics only)
		local GQ = req("client/GraphicsQuality", true)
		if GQ then
			GQ.Effective = function()
				return "High"
			end
		end
		local p = dailyPayload("")
		p.Cell, p.Streak, p.Paid, p.Weeks = 7, 14, 14, 2
		for i, d in ipairs(p.Days) do
			d.Claimed, d.Today = true, false
		end
		p.ReadyAt = p.ServerNow + 20 * 3600
		toClient("DailyState", p)
		advance(0.6)
		-- the falling bits at their eased in-between places (the mock holds a tween's start value until it ends)
		if type(Mock.SnapTweens) == "function" then
			Mock.SnapTweens()
		end
	end
end)
-- lobby:gift  (U9-4 look review: the bar census) the lobby HUD with the daily payload in and the Gifts window closed: the
--             Gifts block under the strips with its PlayBar in the lip (36 of 60 min: 2 of 4 blocks gold), so the bar is
--             reviewed with the HUD
do
	local lobbyScene = SCENARIOS.lobby
	-- (hc-hud fix round) the rest of the name goes on to the lobby scene: lobby:hint:<scenario>[:<a>[:<b>]] opens that
	-- scenario first (this wrapper dropped it, so lobby:hint:menu:Index drew no window)
	SCENARIOS.lobby = function(arg, ...)
		local a = tostring(arg or ""):lower()
		if a == "gift" or a == "giftpip" then
			toClient("DailyState", dailyPayload(""))
			advance(1.2)
			if a == "giftpip" then
				toClient("TutorialState", { Done = true, Completed = true, Step = 1, Total = 1 })
				advance(21) -- (playtest 2026-11-28 C45) lobby:giftpip: past PipDelaySeconds, the ready claim's red "!" badge shows
			end
			return
		end
		return lobbyScene(arg, ...)
	end
end
-- trove[:done|:preview]  (kit-b U9-4) the Sky Trove panel as the chest's prompt opens it (OpenPanel("Trove") + TroveState):
--                        the Group row open (Join), done = claimed (Done, disabled), preview = GroupId 0 under StorePreview
scenario("trove", function(view)
	view = tostring(view or ""):lower()
	local state = (view == "done" and "Done") or (view == "preview" and "Preview") or (view == "soon" and "Soon") or "Open"
	CAREUI.profile() -- (the HUD's balances as in play: the panel docks under them)
	toClient("OpenPanel", "Trove")
	toClient("TroveState", { GroupId = state == "Preview" and 0 or 777, Preview = state == "Preview",
		Asks = { { Id = "Group", State = state, Reward = { Cash = 2000, Tokens = 200 } }, { Id = "Like" } } })
	advance(1)
end)
-- fusion[:upgrade|:mix]  gui-redo Task 11: the Fusion Machine window (FusionController, card A) on the picker's collection
--                       with 3 of the 5 Maple Fox copies on the team and 12,480 Cloud Tokens: upgrade (the default) = the stack of
--                       Maple Fox copies -> the Golden Maple Fox, the team-copy note; mix = Maple Fox (Body) + Storm Tabby
--                       (Style) -> the NEW HYBRID card with the move choice "BS" (Task 12: Maple Fox's Flare, Storm Tabby's
--                       Static Storm; the chips under the slots, the outcome lines). The careui fusion[:mix] scene is replaced.
SCENARIOS.fusion = function(view)
	view = tostring(view or ""):lower()
	local snap = snapshot()
	local pets, tiers, levels, hybrids = {}, {}, {}, {}
	for _, f in ipairs(PICKDUMP.FIX) do
		local key, level, copies = f[1], f[2], f[3]
		local base, tier = key:match("^(.-)@(%a+)$")
		if key:sub(1, 4) == "hyb:" then
			hybrids[key:sub(5)] = { Body = "maple_fox", Style = "storm_tabby", Elements = { "Flame", "Storm" }, Name = "Foxby", Rarity = "Rare", Tier = "Normal", Seed = 7 }
		elseif tier then
			tiers[base] = tiers[base] or {}
			tiers[base][tier] = copies
			snap.Discovered[base] = true
		else
			pets[key] = copies
			snap.Discovered[key] = true
		end
		levels[key] = { Level = level, Xp = 5 }
	end
	snap.Pets, snap.Tiers, snap.Hybrids, snap.PetLevels = pets, tiers, hybrids, levels
	snap.PetGrowth = { aurora_fox = { Evo = 1 }, ember_phoenix = { Evo = 1 } }
	-- (three Maple Fox copies on the team: fusing 3 of the 5 leaves 2, so 1 team copy is taken off first)
	snap.Equipped = { "maple_fox", "maple_fox", "maple_fox" }
	snap.Teams = { Presets = { { "maple_fox", "maple_fox", "maple_fox" }, {}, {} }, Active = 1, Slots = 3 }
	snap.Home = { Level = 21, Prestige = 1, Stations = { Garden = 3, FusionMachine = 1 }, Garden = {}, Gym = {} }
	snap.Cash, snap.Gems, snap.Tokens = 48250, 85, 12480
	LocalPlayer:SetAttribute(Config.Attr.Tokens, 12480)
	LocalPlayer:SetAttribute(Config.Attr.Gems, 85)
	toClient("ProfileSync", snap)
	advance(0.5)
	local mix = view == "mix"
	toClient("OpenPanel", "Fusion", { Tab = mix and "Mix" or "Upgrade", Key = "maple_fox", KeyB = mix and "storm_tabby" or nil })
	advance(1)
	if mix then
		-- (Task 12) the move choice "BS": Maple Fox's normal attack (Flare), Storm Tabby's special (Static Storm)
		local FC = req("client/Controllers/FusionController")
		FC.SetMoves("maple_fox", "storm_tabby")
	end
	advance(2)
end
-- [gui-redo] end

-- [hc-windows] begin
-- fusion:mix:confirm      (held-calls C14) fusion:mix with FUSE! tapped: the stone confirm "Fuse these two?" over the window
-- fusion:mix:confirmlong  the same for the catalog's two longest names (the longer as a Golden at Lv 30, the other as a
--                         Rainbow at Lv 41: the "Used up" row wraps, the sign grows by that line); the balances raised so
--                         the plan is Ok whatever their rarity costs
-- (fix round 1) both views measure as Roblox does: the confirm sizes each row from Theme.Measure (FusionController
-- H.confirmRows), which the mock answers with a flat 0.5 em (55 characters x 9.5 x 1.06 = 554 px of "Starts at" in 516 px of
-- room, where the drawn line is 476): its rows and its box were drawn a line taller than the game draws them. For these two
-- views Theme.Measure takes the renderer's font metrics (homeRealMeasure, the daily / homepads pattern); the mock's own
-- measure is put back when the view has drawn
do
	local fusionScene = SCENARIOS.fusion
	local confirmScene
	SCENARIOS.fusion = function(view, extra, ...)
		local e = tostring(extra or ""):lower()
		if tostring(view or ""):lower() ~= "mix" or (e ~= "confirm" and e ~= "confirmlong") then
			return fusionScene(view, extra, ...)
		end
		local Theme = req("shared/Theme")
		local mockMeasure, mark = Theme.Measure, Theme._wuReal
		homeRealMeasure(Theme)
		local ok, err = pcall(confirmScene, fusionScene, e)
		Theme.Measure, Theme._wuReal = mockMeasure, mark
		if not ok then
			error(err, 0)
		end
	end
	confirmScene = function(fusionScene, e)
		local a, b
		if e == "confirmlong" then
			local PC = req("shared/PetCatalog")
			local list = {}
			for _, def in ipairs(PC and PC.Pets or {}) do
				if type(def.Id) == "string" and type(def.Name) == "string" and not def.EventOnly then
					list[#list + 1] = def
				end
			end
			table.sort(list, function(x, y)
				if #x.Name ~= #y.Name then
					return #x.Name > #y.Name
				end
				return x.Id > y.Id
			end)
			a, b = list[1] and (list[1].Id .. "@Golden"), list[2] and (list[2].Id .. "@Rainbow")
		end
		local fix = PICKDUMP.FIX
		if a and b then
			local more = {}
			for i, f in ipairs(fix) do
				more[i] = f
			end
			more[#more + 1] = { a, 30, 1 }
			more[#more + 1] = { b, 41, 1 }
			PICKDUMP.FIX = more
		end
		local ok, err = pcall(fusionScene, "mix")
		PICKDUMP.FIX = fix
		if not ok then
			error(err, 0)
		end
		local FC = req("client/Controllers/FusionController")
		if a and b then
			LocalPlayer:SetAttribute(Config.Attr.Tokens, 50000)
			LocalPlayer:SetAttribute(Config.Attr.Gems, 5000)
			FC.Select(a, b)
			advance(0.5)
		end
		FC.Fuse()
		advance(1)
	end
end
-- [hc-windows] end

-- [hc-index] begin
-- menu:Index:<Tab>:rewards_low   (held-calls IDX, PLAN 5b.7) the fixture of menu:Index:<Tab>:rewards (Uncommon complete and
--                                claimed) with Mythic's set complete in place of Common's: a reward waits low on the rail,
--                                under its foot on a phone (the down marker)
-- menu:Index:<Tab>:rewards_both  Common's and Secret's sets complete (Uncommon claimed): a reward waits at each end of the
--                                rail (both markers where the open tab is neither)
-- menu:Index:Fusions:prestige1   (design read, Opus stand-in for Fable) the snapshot with a home at Prestige 1 and no Fusion
--                                Machine, no fused pet: the Fusions tab's second how-to line ("Build the Fusion Machine...")
-- menu:Index:Fusions:machine     the same home with the Fusion Machine, no fused pet: the third line ("Fuse 3 copies...") and
--                                "Fuse pets"
do
	local menuScene = SCENARIOS.menu
	local WAITING = { rewards_low = { Mythic = true }, rewards_both = { Common = true, Secret = true } }
	local HOMES = {
		prestige1 = { Level = 12, Prestige = 1, Stations = { Garden = 1 }, Garden = {}, Gym = {} },
		machine = { Level = 21, Prestige = 1, Stations = { Garden = 1, FusionMachine = 1 }, Garden = {}, Gym = {} },
	}
	SCENARIOS.menu = function(window, tab, action, key)
		local home = HOMES[tostring(action or "")]
		if tostring(window or ""):lower() == "index" and home then
			local snap = snapshot()
			snap.Home = home
			toClient("ProfileSync", snap)
			advance(0.5)
			return menuScene(window, tab, nil, key)
		end
		local waits = WAITING[tostring(action or "")]
		if tostring(window or ""):lower() ~= "index" or not waits then
			return menuScene(window, tab, action, key)
		end
		local snap = snapshot()
		local PetCatalog = req("shared/PetCatalog", true)
		for _, g in ipairs(PetCatalog and PetCatalog.IndexGroups() or {}) do
			if waits[g.Id] or g.Id == "Uncommon" then
				for _, def in ipairs(g.Pets) do
					snap.Discovered[def.Id] = true
				end
			end
		end
		snap.IndexClaimed = { Uncommon = true }
		toClient("ProfileSync", snap)
		advance(0.5)
		return menuScene(window, tab, nil, key)
	end
end
-- [hc-index] end

-- [hc-dock-o1] begin
-- toasts:dock:<window>[:two]   (held-calls O1, PLAN 4b; render phone-booted: render_gui.py --touch) a docked window opened as
--                              the game opens it (index: the Pet Index, garden: the Pet Garden, feed: the Food Machine,
--                              dungeon: the Dungeon window), then one toast ("+25 cloud tokens"), or with :two two of them
--                              ("Not enough cloud tokens", then "+25 cloud tokens": the newest on top)
do
	local toastsScene = SCENARIOS.toasts
	local OPEN = { index = { "menu", "Index" }, garden = { "garden" }, feed = { "feed" }, dungeon = { "dungeon" } }
	SCENARIOS.toasts = function(over, a, b, c)
		if over ~= "dock" then
			return toastsScene(over, a, b, c)
		end
		local open = OPEN[tostring(a or ""):lower()]
		if not open then
			fail("usage: toasts:dock:<index|garden|feed|dungeon>[:two]")
		end
		SCENARIOS[open[1]](open[2])
		if b == "two" then
			toClient("Notify", "Not enough cloud tokens", "bad", 8)
			advance(0.15)
		end
		toClient("Notify", "+25 cloud tokens", "token", 8)
		advance(0.9)
	end
end
-- [hc-dock-o1] end

-- [hc-dock-o2] begin
-- toasts:guide:<step>:<window>[:two|:long|:ate|:lv|:evo]   (held-calls O2, the Fable gate's round 1; render phone-booted: render_gui.py --touch)
--                              the tutorial folded on <step> with <window> opened over it (tutorial:<step>:fold:<window>: the
--                              narrowed strip or Nimbus' lone tile beside the docked window), then one toast ("+25 cloud
--                              tokens"), or with :two two of them sent together ("Not enough cloud tokens", then "+25 cloud
--                              tokens"), as hc_o2_tile_vs_toast raises them. Where the room holds one, the second waits. :long:
--                              the playtest's long Index toast alone (no room beside the guide holds it: the column as with
--                              no guide, off the window; owner decision 31: Nimbus' lone tile steps aside while it shows).
--                              (Opus stand-in gate 2, round 1) :ate / :lv / :evo: the Food Machine's own feed toast alone
--                              (PetCareService's ate-berries line, a level-up line, the evolve one), as hc_o2_tile_vs_toast
--                              raises them (one too tall for the room above the tile: the tile steps aside, decision 31)
do
	local toastsScene = SCENARIOS.toasts
	local FEED = {
		ate = "Biscuit Bear ate 2130 berries: +320 XP (620/1065 to Lv 13)",
		lv = "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30",
		evo = "Pebble Pup reached Lv 20: Ready to evolve! Power 312, Health 1.2K, Speed 98",
	}
	SCENARIOS.toasts = function(over, a, b, c)
		if over ~= "guide" then
			return toastsScene(over, a, b, c)
		end
		SCENARIOS.tutorial(a, "fold", b)
		if c == "long" or FEED[c] then
			toClient("Notify", FEED[c] or "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index.", FEED[c] and "good" or "token", 8)
			advance(0.9)
			return
		end
		if c == "two" then
			toClient("Notify", "Not enough cloud tokens", "bad", 8)
			advance(0.15)
		end
		toClient("Notify", "+25 cloud tokens", "token", 8)
		advance(0.9)
	end
end
-- [hc-dock-o2] end
-- [hc-small] begin
-- (lane hc-small, PLAN_hc-small.md section 8: the lane's own render views; Opus 5.5 standing in for Fable 5.2)
-- wallet:<scenario>[:<a>[:<b>[:<c>]]]   a real player's wallet (Cash 48,200, Gems 320 beside the Tokens: three HUD strips,
--                                        as toasts:burst and battle:spectate:wallet set it), 0.3 s, then <scenario>(a, b, c):
--                                        wallet:menu:Index, wallet:menu:Home, wallet:menu:Stats (R3: the 1080p dock under the strips)
-- toastset:<set>@<scenario>[:<a>[:<b>[:<c>]]]   <scenario>(a, b, c), then the set's toasts 0.27 s apart (8 s each), then
--                                        0.9 s (hc-fold's fv3 texts): short "+25 cloud tokens"; tall the Biscuit Bear level-up;
--                                        shorttall / tallshort both in that order; long the Frostling Penguin max-level line.
--                                        A "+" text is a "token" toast, else "good". (The set and the scenario share one field,
--                                        '@' apart: the dispatcher passes a scenario four fields, and battle:spectate:raid:tutorial
--                                        needs all four of its own)
-- menu:Index:<Tab>:pick:<petId>[@<Golden|Rainbow>]   every catalog pet found plus the FV probe's fused copies and hybrids
--                                        (fvh1, fvh2@Golden, fvh3@Rainbow), the Fusion Machine built, the Index on <Tab> and
--                                        the card IndexPet_<petId> selected in the detail (Index rail #1: a cut card)
do
	local TOASTSETS = {
		short = { "+25 cloud tokens" },
		tall = { "Biscuit Bear reached Lv 4! Power 45, Health 210, Speed 30" },
		long = { "Frostling Penguin reached Lv 20 (max): Ready to evolve! Power 3.12K, Health 12.5K, Speed 980" },
	}
	TOASTSETS.shorttall = { TOASTSETS.short[1], TOASTSETS.tall[1] }
	TOASTSETS.tallshort = { TOASTSETS.tall[1], TOASTSETS.short[1] }
	scenario("wallet", function(name, a, b, c)
		local Cfg = req("shared/Config", true)
		LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Cash) or "Cash", 48200)
		LocalPlayer:SetAttribute((Cfg and Cfg.Attr.Gems) or "Gems", 320)
		advance(0.3)
		local fn = SCENARIOS[tostring(name or ""):lower()]
		if not fn then
			fail("wallet:<scenario>: unknown scenario '" .. tostring(name) .. "'")
		end
		note("wallet: Cash 48,200, Gems 320 and the Tokens (three strips), then " .. tostring(name))
		fn(a, b, c)
	end)
	scenario("toastset", function(spec, a, b, c)
		local set, name = tostring(spec or ""):match("^([%w]+)@(.+)$")
		local texts = set and TOASTSETS[set:lower()]
		local fn = name and SCENARIOS[name:lower()]
		if not (texts and fn) then
			fail("usage: toastset:<short|tall|shorttall|tallshort|long>@<scenario>[:<a>[:<b>[:<c>]]]")
		end
		fn(a, b, c)
		for _, text in ipairs(texts) do
			toClient("Notify", text, (text:sub(1, 1) == "+") and "token" or "good", 8)
			advance(0.27)
		end
		advance(0.9)
		note("toastset:" .. set .. ": " .. table.concat(texts, " | "))
	end)
	local menuScene = SCENARIOS.menu
	SCENARIOS.menu = function(window, tab, action, key)
		if tostring(window or ""):lower() ~= "index" or tostring(action or ""):lower() ~= "pick" then
			return menuScene(window, tab, action, key)
		end
		local snap = snapshot()
		local PetCatalog = req("shared/PetCatalog", true)
		for _, def in ipairs(PetCatalog and PetCatalog.Pets or {}) do
			snap.Discovered[def.Id] = true
			snap.Pets[def.Id] = snap.Pets[def.Id] or 1
		end
		snap.Home = { Level = 1, Prestige = 1, Stations = { FusionMachine = 1 }, Garden = {}, Gym = {} }
		snap.Tiers = { starlight_unicorn = { Golden = 1 }, frostling_penguin = { Rainbow = 1 }, pebble_pup = { Golden = 2 } }
		snap.Hybrids = {
			fvh1 = { Body = "hydralotl", Style = "stormfang", Tier = "Normal", Seed = 7 },
			fvh2 = { Body = "frostling_penguin", Style = "obsidian_phoenix", Tier = "Golden", Seed = 11 },
			fvh3 = { Body = "starlight_unicorn", Style = "frostling_penguin", Tier = "Rainbow", Seed = 3 },
		}
		snap.PetLevels = { ["starlight_unicorn@Golden"] = { Level = 90, Xp = 0 }, ["frostling_penguin@Rainbow"] = { Level = 95, Xp = 0 },
			["hyb:fvh1"] = { Level = 85, Xp = 0 }, ["hyb:fvh2@Golden"] = { Level = 80, Xp = 0 }, ["hyb:fvh3@Rainbow"] = { Level = 80, Xp = 0 } }
		toClient("ProfileSync", snap)
		advance(0.5)
		menuScene(window, tab)
		advance(0.5)
		local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local id = tostring(key or "")
		local tile = pg and pg:FindFirstChild("IndexPet_" .. id, true)
		if not tile then
			note("menu:Index:" .. tostring(tab) .. ":pick: no card IndexPet_" .. id .. " on that tab")
			return
		end
		Mock.Click(tile)
		advance(0.6)
		note("menu:Index:" .. tostring(tab) .. ":pick: IndexPet_" .. id .. " selected")
	end
end
-- [hc-small] end

-- [lobby-shop] begin
-- gems                  lobby-shop Task 15 (spec 5.7, pitch gemlook A): the drawn cut gem (client/UI/GemIcon) over the lobby
--                       HUD (its Gems coin: the navy badge with the cyan ring, top right): icons at 16 / 20 / 24 / 32 / 96 px
--                       (the simple form under 28 px), the 96 px one again mid-shine, piles of 1 / 2 / 4 / 6, amount chips at
--                       20 / 24 px (and an 8-digit balance), NeonKit.Icon("Gems") on an orb. A still frame: the other icons
--                       are made without the shine.
-- gems:store            the Shop on its Gems tab (lobby-shop Task 21; the Store's Currency tab before) with the gem packs
--                       created: each pack's art is a GemIcon.Pile (1 / 2 / 4 / 6 by pack order) and the Gems balance pill
--                       holds a GemIcon
scenario("gems", function(view)
	LocalPlayer:SetAttribute(Config.Attr.Cash, 12400)
	LocalPlayer:SetAttribute(Config.Attr.Gems, 1250)
	advance(0.6)
	if tostring(view or ""):lower() == "store" then
		Config.Store.Enabled = true -- (the Store switch ships off: this view looks at the Store's Gems tab)
		for i, p in ipairs(Config.Gems.Products) do
			p.Id = 7100 + i
		end
		req("client/Controllers/ShopController").Open({ Tab = "Gems" })
		advance(1.5)
		return
	end
	local GemIcon = req("client/UI/GemIcon")
	local NeonKit = req("client/UI/NeonKit")
	local Theme = req("shared/Theme")
	local _, root = NK.newGui("GemGallery")
	local vp = Mock.Viewport
	-- designed at 1000 x 560 px, scaled to fit under the top bar and left of the HUD's currency strips
	local fit = math.min(1.25, (vp.X - 230) / 1000, (vp.Y - 76) / 560)
	local board = make("Frame", {
		Name = "Board", Position = UDim2.fromOffset(16, 66), Size = UDim2.fromOffset(1000, 560),
		BackgroundColor3 = Theme.Colors.PanelBottom, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	}, root)
	corner(board, 0, 16)
	make("UIScale", { Scale = fit }, board)
	local function caption(text, x, y, w)
		label(board, text, 18, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w or 90, 24), TextXAlignment = Enum.TextXAlignment.Center })
	end
	label(board, "Gems are drawn: GemIcon", 26, { Position = UDim2.fromOffset(24, 10), Size = UDim2.fromOffset(600, 34), TextXAlignment = Enum.TextXAlignment.Left })
	-- the sizes, bottoms on one line
	local x = 30
	for _, size in ipairs({ 16, 20, 24, 32, 96 }) do
		local icon = GemIcon.New(board, size, { Shine = false })
		icon.Position = UDim2.fromOffset(x + (90 - size) / 2, 160 - size)
		caption(size .. " px", x, 166)
		x = x + 100
	end
	local shiny = GemIcon.New(board, 96)
	shiny.Position = UDim2.fromOffset(x + 10, 64)
	caption("shine", x, 166, 116)
	local bar = shiny:FindFirstChild("ShineBar", true)
	if bar then
		bar.Visible = true
		local sweep = bar:FindFirstChild("Sweep")
		if sweep then
			sweep.Offset = Vector2.new(0, 0)
		end
	end
	-- the piles (the Store's gem packs: 1 / 2 / 4 / 6 by pack order)
	x = 30
	for _, n in ipairs({ 1, 2, 4, 6 }) do
		local pile = GemIcon.Pile(board, 120, n)
		pile.Position = UDim2.fromOffset(x, 206)
		for _, d in ipairs(pile:GetDescendants()) do
			if d.Name == "ShineBar" then
				d:Destroy()
			end
		end
		caption("pile " .. n, x + 15, 330)
		x = x + 150
	end
	-- the chips: an amount at 20 and 24 px on a navy chip, an 8-digit balance, the NeonKit icon on an orb
	x = 30
	for i, spec in ipairs({ { 20, 1250 }, { 24, 1250 }, { 24, 12345678 } }) do
		local chip = make("Frame", { Name = "Chip" .. i, Position = UDim2.fromOffset(x, 390), Size = UDim2.fromOffset(100, spec[1] + 18),
			BackgroundColor3 = Theme.Colors.PanelInk, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, board)
		corner(chip, 0.5, 0)
		make("UIStroke", { Color = Theme.Currency.Gems.Color, Thickness = 2, Transparency = 0.2 }, chip)
		local amount = GemIcon.Amount(chip, spec[2], { TextSize = spec[1], Color = Theme.Currency.Gems.Color })
		amount.AnchorPoint = Vector2.new(0.5, 0.5)
		amount.Position = UDim2.fromScale(0.5, 0.5)
		chip.Size = UDim2.fromOffset(amount.Size.X.Offset + 28, spec[1] + 18)
		caption("chip " .. spec[1] .. " px", x, 400 + spec[1] + 18, amount.Size.X.Offset + 28)
		x = x + amount.Size.X.Offset + 60
	end
	local orbHolder = make("Frame", { Name = "OrbHolder", Position = UDim2.fromOffset(x + 10, 380), Size = UDim2.fromOffset(72, 72), BackgroundTransparency = 1 }, board)
	NeonKit.Orb(orbHolder, "Cyan", 68)
	NeonKit.Icon(orbHolder, "Gems", 40)
	caption("NeonKit.Icon", x - 10, 456, 112)
	advance(0.2)
	for _, d in ipairs(board:GetDescendants()) do
		if d.Name == "ShineBar" and d ~= bar then
			d.Visible = false
		end
	end
end)

-- titles[:<studs>]      lobby-shop Task 19 (spec 16.6): the rank / Creator titles above the head, no game HUD. Three dummy
--                       players ("TOP 10 \194\183 #3", TOP 100 wearing the VIP pass, so the VIP crown sits inside its tag, and
--                       CREATOR wearing it too: Pitch 2 item 04 B, its tag's own pixel crown is its one crown) get their
--                       TitleTags from the real TitleController; each tag is mirrored flat into the
--                       WorldMirror at its own pixel size, placed where it projects above a sketched character seen from
--                       <studs> away (default 14; 70 degree vertical field of view, the camera level with the head), with
--                       a 20 px name stand-in centred on the tag's anchor (StudsOffset 2.0 above the head: about where
--                       Roblox draws the name; the exact anchor is a Studio check). The notes give, per tag, the px gaps
--                       name -> plate and plate -> crown, which stay the same at every distance (pixel offsets). The
--                       mirrored plate is re-fitted with the renderer's font metrics (the mock's GetTextSize is 0.5 em
--                       per character). The renderer's FredokaOne stand-in (Arial Rounded) has no middle dot glyph.
--                       (kit-b U9-3) a fourth dummy, an untitled VIP ("VipOnly"), shows the lobby crown's own
--                       VipCrown billboard (2.4 studs over the head, lifted by its SizeOffset), mirrored the same way.
local TT = { FOV_HALF_TAN = math.tan(math.rad(35)) }
-- a front-view character sketch (studs, y up from the head's centre), like the mock's R15 rig
function TT.figure(parent, cx, headY, pps, noLegs)
	local skin, shirt, dark = Color3.fromRGB(245, 205, 160), Color3.fromRGB(70, 120, 210), Color3.fromRGB(40, 50, 90)
	for _, p in ipairs({
		{ "Head", 1.2, 1.2, 0, 0, skin }, { "UpperTorso", 2, 1.6, 0, -1.4, shirt }, { "LowerTorso", 2, 0.4, 0, -2.5, dark },
		{ "LeftArm", 1, 1.6, -1.5, -1.2, skin }, { "RightArm", 1, 1.6, 1.5, -1.2, skin },
		not noLegs and { "LeftLeg", 1, 1.9, -0.5, -3.95, dark } or nil, not noLegs and { "RightLeg", 1, 1.9, 0.5, -3.95, dark } or nil,
	}) do
		make("Frame", {
			Name = "Sketch" .. p[1], BackgroundColor3 = p[6], BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx + p[4] * pps, headY - p[5] * pps), Size = UDim2.fromOffset(max(1, p[2] * pps), max(1, p[3] * pps)),
		}, parent)
	end
end
scenario("titles", function(studs)
	local d = max(4, tonumber(studs) or 14)
	local TC = req("client/Controllers/TitleController", true)
	NK.hideGame()
	local who = { { "SkyRunner", 990001, "Top10", 3 }, { "CloudHopper", 990002, "Top100", 57, true }, { "GameCreator", 990003, "Creator", 1, true },
		{ "VipOnly", 990004, nil, nil, true } }
	-- the lobby crown shows on High graphics only
	local GQ = req("client/GraphicsQuality", true)
	if GQ then
		GQ.Effective = function()
			return "High"
		end
	end
	local players = {}
	for i, w in ipairs(who) do
		players[i] = Mock.AddPlayer(w[1], w[2])
	end
	advance(0.5)
	for i, w in ipairs(who) do
		if w[5] then
			players[i]:SetAttribute(Config.Attr.OwnedPasses or "OwnedPasses", "VIP")
		end
		if w[3] then
			players[i]:SetAttribute(Config.Attr.TitleRank, w[4])
			players[i]:SetAttribute(Config.Attr.Title, w[3])
		end
	end
	advance(1.2)
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local pps = vp.Y / (2 * TT.FOV_HALF_TAN * d)
	local headY = min(max(vp.Y * 0.5, 2 * pps + 180), vp.Y - 4 - 4.9 * pps)
	label(screen, fmt("Titles from %d studs: %.1f px per stud (70 degree field of view)", d, pps), 18, {
		Name = "Caption", Position = UDim2.fromOffset(24, 44), Size = UDim2.fromOffset(vp.X - 48, 24),
		TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.2, TextStrokeColor3 = NAVY,
	})
	-- (Pitch 2 world lane, look review r0: at 390x844 four players 78 px apart drew their tags over each other, a scene
	-- artifact) the players stand at least ~190 px apart: two rows of head-and-shoulders sketches on a narrow screen
	local cols = max(1, min(#players, floor(vp.X / 190)))
	local rows = ceil(#players / cols)
	local rowStep = (vp.Y - 80) / rows
	for i, p in ipairs(players) do
		local col, row = (i - 1) % cols, floor((i - 1) / cols)
		local inRow = min(cols, #players - row * cols)
		local cx = floor(vp.X * (col + 1) / (inRow + 1))
		if rows > 1 then
			cx = floor(vp.X * (col + 0.5) / inRow) -- (each player in the middle of its own half)
			headY = floor(80 + row * rowStep + 2 * pps + 130)
		end
		TT.figure(screen, cx, headY, pps, rows > 1)
		local tag = TC and TC.TagOf(p)
		local anchorY = headY - (tag and tag.StudsOffset.Y or 2.0) * pps
		-- (kit-b U9-3) an untitled VIP: its own VipCrown billboard, centred StudsOffset.Y over the head
		local own = not tag and p.Character and p.Character:FindFirstChild("VipCrown", true)
		if own then
			local w, h = own.Size.X.Offset, own.Size.Y.Offset
			local top = headY - own.StudsOffset.Y * pps - own.SizeOffset.Y * h - h / 2
			local cell = make("Frame", { Name = "VipCrown", BackgroundTransparency = 1, Position = UDim2.fromOffset(cx - w / 2, top), Size = UDim2.fromOffset(w, h) }, screen)
			mirrorInto(cell, own)
			local nameTop = (headY - 2.0 * pps) - 10
			note(fmt("%s: the VipCrown billboard %.1f studs over the head, its bottom %.1f px above the name stand-in", p.Name, own.StudsOffset.Y, nameTop - (top + h)))
		end
		label(screen, p.DisplayName, 18, {
			Name = "NameStandIn", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, anchorY), Size = UDim2.fromOffset(200, 20),
			TextStrokeTransparency = 0.3, TextStrokeColor3 = NAVY,
		})
		if tag then
			local w, h = tag.Size.X.Offset, tag.Size.Y.Offset
			local top = anchorY - tag.SizeOffset.Y * h - h / 2
			local cell = make("Frame", { Name = "TitleTag", BackgroundTransparency = 1, Position = UDim2.fromOffset(cx - w / 2, top), Size = UDim2.fromOffset(w, h) }, screen)
			mirrorInto(cell, tag)
			-- the mock's TextService:GetTextSize is a flat 0.5 em per character, Roblox's measures the font: the mirrored
			-- plate is re-fitted with the renderer's metrics (Mock.TextExtent) by the controller's own rule (the text + 2 x
			-- PAD; kit-b U9-3: the Label spans the plate, its text centred)
			local mPlate = cell:FindFirstChild("Plate")
			local mLabel = mPlate and mPlate:FindFirstChild("Label")
			if mLabel then
				local tw = ceil((Mock.TextExtent(mLabel)))
				-- (Pitch 2 look review r0, crop 10: the re-fit dropped CREATOR's crown lead, so the word ran into the crown and
				-- the edge) the controller's own width rule, the crown's lead included
				local kind = p:GetAttribute(Config.Attr.Title)
				local pw = (type(TC.PlateWidth) == "function") and TC.PlateWidth(kind, tw) or min(w, tw + 2 * ((TC.K and TC.K.PAD) or 12))
				mPlate.Size = UDim2.fromOffset(pw, mPlate.Size.Y.Offset)
			end
			local plate, crown = tag:FindFirstChild("Plate"), tag:FindFirstChild("Crown")
			local plateTop = top + plate.AbsolutePosition.Y
			local gapName = (anchorY - 10) - (plateTop + plate.AbsoluteSize.Y)
			local gapCrown = crown and (plateTop - (top + crown.AbsolutePosition.Y + crown.AbsoluteSize.Y)) or nil
			note(fmt("%s from %d studs: name -> plate %.1f px%s", tostring(tag:FindFirstChild("Label", true).Text), d, gapName,
				gapCrown and fmt(", plate -> crown %.1f px", gapCrown) or ""))
		elseif not own then
			note("no TitleTag for " .. p.Name)
		end
	end
	screen.Parent = LocalPlayer:WaitForChild("PlayerGui")
	advance(0.1)
end)

-- eggs[:simple]         lobby-shop Tasks 20 / 26 (spec 16.5 "Painted eggs", 5.6): the seven GUI eggs (client/UI/EggArt), no
--                       game HUD, on a board scaled to fit under the top bar (the outlines are Border strokes, size / 20
--                       outside each box: the spacing leaves room for them).
--                       eggs: one column per rarity: the egg at 30 / 64 / 104 px (Simple, Medium, Medium), then 160 px Full
--                       with its VFX (High graphics: the halo, Legendary's rays, Secret's aura; the endless tweens stand
--                       at their start), then 380 px Full without VFX (the paint at full detail, beside the Blender
--                       renders of tools/render_model.py meshkey:egg_<rarity>).
--                       eggs:simple: the small forms: Simple 28 (a Shop odds row), 34 (a machine dome), 40 (the hero's odds
--                       line); the strip's lean Medium (Rim = false, Budget = 9) at 64 in a cell whose stroke is the
--                       rarity ring from Rare up; Medium 104 with its rim light; and an Epic EggArt.Halves pair pulled
--                       apart.
scenario("eggs", function(view)
	local EggArt = req("client/UI/EggArt")
	local Theme = req("shared/Theme")
	local simple = tostring(view or ""):lower() == "simple"
	NK.hideGame()
	local _, root = NK.newGui("EggGallery")
	local vp = Mock.Viewport
	local W, Hh = 2510, simple and 760 or 1060
	local fit = min(1, (vp.X - 32) / W, (vp.Y - 134) / Hh) -- (the gallery's ScreenGui sits under the 58 px top bar)
	local board = make("Frame", {
		Name = "Board", Position = UDim2.fromOffset(16, 66), Size = UDim2.fromOffset(W, Hh),
		BackgroundColor3 = Theme.Colors.PanelBottom, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	}, root)
	corner(board, 0, 16)
	make("UIScale", { Scale = fit }, board)
	local title = simple and "The seven eggs, small: Simple 28 / 34 / 40, the strip's lean Medium in its cell, Medium 104 (Task 26)"
		or "The seven painted eggs: 30 / 64 / 104, 160 Full with VFX, 380 Full (EggArt, Task 26)"
	label(board, title, 26, { Position = UDim2.fromOffset(24, 10), Size = UDim2.fromOffset(1800, 34), TextXAlignment = Enum.TextXAlignment.Left })
	local function rarityColor(rarity)
		if rarity == "Secret" then
			return Color3.fromRGB(180, 150, 255)
		end
		for _, r in ipairs(Config.Rarities) do
			if r.Id == rarity then
				return r.Color
			end
		end
		return Color3.new(1, 1, 1)
	end
	for i, rarity in ipairs(Config.Eggs.Order) do
		local x = 34 + (i - 1) * 352 -- (a 380 egg is 304 wide plus a 19 px outline each side)
		if simple then
			local cx = x
			for _, size in ipairs({ 28, 34, 40 }) do
				local egg = EggArt.New(board, rarity, size)
				egg.Position = UDim2.fromOffset(cx, 120 - size)
				cx = cx + floor(0.8 * size + 0.5) + 18
			end
			-- the strip's cell (EggStage's look: 12 px corners, the stroke = the rarity ring from Rare up)
			local cell = make("Frame", {
				Name = "Cell_" .. rarity, Position = UDim2.fromOffset(x, 160), Size = UDim2.fromOffset(104, 120),
				BackgroundColor3 = Color3.fromRGB(28, 34, 74), BackgroundTransparency = 0.15, BorderSizePixel = 0,
			}, board)
			corner(cell, 0, 12)
			local ring = EggArt.Glow(rarity) > 0
			make("UIStroke", { Color = ring and rarityColor(rarity) or Theme.Colors.WellEdge, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cell)
			local lean = EggArt.New(cell, rarity, 64, { Form = "Medium", Rim = false, Budget = 9, ZIndex = 3 })
			lean.Position = UDim2.fromOffset(52 - 26, 14)
			label(cell, rarity, 16, { Position = UDim2.fromOffset(0, 86), Size = UDim2.fromOffset(104, 24), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rarityColor(rarity) })
			local med = EggArt.New(board, rarity, 104)
			med.Position = UDim2.fromOffset(x + 140, 168)
			label(board, rarity, 20, { Position = UDim2.fromOffset(x, 300), Size = UDim2.fromOffset(280, 26), TextXAlignment = Enum.TextXAlignment.Center })
		else
			local cx = x + 24
			for _, size in ipairs({ 30, 64, 104 }) do
				local egg = EggArt.New(board, rarity, size)
				egg.Position = UDim2.fromOffset(cx, 170 - size)
				cx = cx + floor(0.8 * size + 0.5) + 16
			end
			local mid = EggArt.New(board, rarity, 160, { Vfx = true })
			mid.Position = UDim2.fromOffset(x + 88, 230)
			label(board, rarity, 20, { Position = UDim2.fromOffset(x, 418), Size = UDim2.fromOffset(304, 26), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rarityColor(rarity) })
			local big = EggArt.New(board, rarity, 380)
			big.Position = UDim2.fromOffset(x, 520)
			label(board, rarity .. " 380 px", 20, { Position = UDim2.fromOffset(x, 940), Size = UDim2.fromOffset(304, 26), TextXAlignment = Enum.TextXAlignment.Center })
		end
	end
	if simple then
		local holder = make("Frame", { Name = "HalvesHolder", BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 380), Size = UDim2.fromOffset(240, 300) }, board)
		local top, bottom = EggArt.Halves(holder, "Epic", 300)
		top.Position = UDim2.fromOffset(-20, -10)
		top.Rotation = -14
		bottom.Position = UDim2.fromOffset(0, 184)
		label(board, "Epic halves (painted, no sheen / shadow)", 20, { Position = UDim2.fromOffset(300, 520), Size = UDim2.fromOffset(600, 26), TextXAlignment = Enum.TextXAlignment.Left })
	end
	note(fmt("eggs%s: board scale %.2f", simple and ":simple" or "", fit))
	advance(0.1)
end)

-- hatch:<view>          lobby-shop Task 20 (spec 16.4, 5.5): the egg stage core (client/UI/EggStage, plain visuals) over the
--                       hidden game HUD, stepped to one moment of a roll (Fast hatch off): strip = a Cloud x1 Epic at 1.6 s
--                       (mid-strip); strip3 = a Storm x3 (Rare, Legendary, Epic) at 1.6 s; crack = the x1 at 4.75 s (mid
--                       Crack: the word, the egg, the plain pedestal); reveal = the x1 at 6.6 s; reveal3 = the x3 at 7.8 s
--                       (the Epic evolved: its ribbon); secret = a Secret Roulette x1 (Gems, the pity pull) at 6.6 s;
--                       (kit-b U9-2b review) reveal3evo2 = the x3 with its third pull the longest-named Storm pet that
--                       has a stage 2, new and at stage 2 (NEW! and the EVOLVED II tag in one column) at 7.8 s
local HATCH = { At = { strip = 1.6, strip3 = 1.6, crack = 4.75, reveal = 6.6, reveal3 = 7.8, reveal3evo2 = 7.8, secret = 6.6 } }
function HATCH.strip(PC, rid, winnerId)
	local all = {}
	for _, def in ipairs(PC.PossiblePets(rid)) do
		all[#all + 1] = def.Id
	end
	local ids = {}
	for i = 1, 40 do
		ids[i] = all[((i * 7) % #all) + 1]
	end
	ids[34] = winnerId
	return ids
end
function HATCH.pull(PC, rid, def, opts)
	opts = opts or {}
	return {
		PetId = def.Id, Key = opts.Key or def.Id, Rarity = def.Rarity, IsNew = opts.IsNew ~= false, Count = opts.Count or 1,
		PoolSize = #PC.RarityPool(rid, def.Rarity), Pity = opts.Pity, Strip = HATCH.strip(PC, rid, def.Id),
	}
end
-- (Task 27) hatch:<rarity>@<seconds> = a forced x1 pull of that rarity (common .. secret; Cloud for Common .. Epic, Storm
-- for Legendary, Secret Roulette for Mythic / Secret) stepped to that time; hatch3:<seconds> = a Storm x3 (Rare, Legendary,
-- then Common, or Epic where the Storm pool has no Common) at that time. The views above stay as aliases. (roll-look
-- review round 1) Every playing tween is drawn at its eased in-between value (Mock.SnapTweens), not the mock's held start
HATCH.Rids = { common = "Cloud", uncommon = "Cloud", rare = "Cloud", epic = "Cloud", legendary = "Storm", mythic = "Secret", secret = "Secret" }
function HATCH.forced(PC, rarity)
	local key = tostring(rarity):lower()
	local rid = HATCH.Rids[key]
	if not rid then
		return nil
	end
	local name = key:sub(1, 1):upper() .. key:sub(2)
	local def = PC.RarityPool(rid, name)[1]
	if not def then
		return nil
	end
	return rid, (rid == "Secret") and "Gems" or "Tokens", { HATCH.pull(PC, rid, def, { Pity = name == "Secret" or nil }) }
end
scenario("hatch3", function(arg, f1, f2, f3)
	return HATCH.scene("x3@" .. tostring((arg ~= nil and arg ~= "") and arg or "7.3"), f1, f2, f3)
end)
scenario("hatch", function(view, f1, f2, f3)
	return HATCH.scene(view, f1, f2, f3)
end)
-- (egg-cards, spec 16.18) the scene's flags after the view: "pics" stubs the seven egg_card ids (HatchLook._Textures) and
-- maps them to blender/textures/eggs/egg_card_<rarity>.png, so the strip cards draw the egg pictures; "3d" stubs Egg3D's
-- MeshLibrary (every egg key ready, a small model per key), so the hero eggs take the 3D path (x1 and x3), each frame
-- drawn by the renderer from its egg's card picture (a stand-in: the same mesh at the same camera, labelled)
function HATCH.flags(f1, f2, f3)
	local on = {}
	for _, f in pairs({ f1, f2, f3 }) do
		if f then
			on[tostring(f):lower()] = true
		end
	end
	local rarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
	if on.pics then
		local HL = req("client/UI/HatchLook")
		local ids = {}
		for i, r in ipairs(rarities) do
			local id = 9900000000 + i
			ids["egg_card_" .. r:lower()] = id
			LOCAL_IMAGES["rbxassetid://" .. id] = "blender/textures/eggs/egg_card_" .. r:lower() .. ".png"
		end
		HL._Textures = ids
	end
	if on["3d"] then
		local E3 = req("client/UI/Egg3D")
		local stub = {}
		function stub.IsReady(key)
			return type(key) == "string" and key:match("^egg_%a+") ~= nil
		end
		function stub.Assemble(spec)
			local key = spec and spec.Parts and spec.Parts[1] and spec.Parts[1].Key
			local m = Instance.new("Model")
			m.Name = (spec and spec.Name) or tostring(key)
			local p = Instance.new("Part")
			p.Name = "Fixed"
			p.Anchored = true
			p.Size = Vector3.new(2.2, 3, 2.2)
			p.CFrame = CFrame.new(0, 1.5, 0)
			p.Parent = m
			m.WorldPivot = CFrame.new(0, 0, 1e-9)
			return m
		end
		E3._ML = stub
		for _, r in ipairs(rarities) do
			LOCAL_IMAGES["viewport:egg_" .. r:lower()] = "blender/textures/eggs/egg_card_" .. r:lower() .. ".png"
		end
	end
	return on
end
-- (held-calls hc-hatch, I8 / I1) the copy and team fixtures: a word among the flags (hatch:epic@7.3:pics:3d:team-copy,
-- hatch3:9.0:team-weaker), read by HATCH.fixture after the pulls are known:
--   (none)       a full active team of three level-100 Mythic / Legendary pets, stronger than every hatched pull: no
--                "Put in team" offer, the older views as they were
--   dup          the x1 pull a copy (copy 2: the GARDEN HELPER tag; an x3's last pull: its short note), the strong team
--   team-weaker  a team of three level-1 Commons: a new pull beats the weakest (the compare line, Put in team)
--   team-slot    two level-1 Commons: an empty slot (the Power part alone, Put in team)
--   team-copy    team-weaker + dup: a copy stronger than a team pet of another kind (the tag, the line, the plank)
--   team-busy    team-weaker, the hatched pet in training (no offer)
-- (fix round, the pre-read) three more, for the views no picture had shown:
--   team-in      team-weaker, then Put in team tapped once it arms and the team synced with the hatched key in it: the
--                plank's "In your team" (stone, the pixel check) and Done green again
--   team-wait    team-weaker, the plank tapped and no sync yet: the waiting (disabled) plank
--   team-long    the weakest team pet a Rainbow Frostling Penguin (level 1) beside two level-100 Legendaries: the compare
--                line's name ladder ("Stronger than Rainbow Frostling Penguin!", its base name, its initials)
HATCH.FIXTURES = {
	dup = true, ["team-weaker"] = true, ["team-slot"] = true, ["team-copy"] = true, ["team-busy"] = true, ["team-in"] = true, ["team-wait"] = true,
	["team-long"] = true,
}
function HATCH.fixture(PC, snap, pulls, on)
	local word = nil
	for w in pairs(HATCH.FIXTURES) do
		if on[w] then
			word = w
		end
	end
	local hatched = {}
	for _, p in ipairs(pulls) do
		hatched[p.PetId] = true
	end
	local function pick(rarities, n)
		local out = {}
		for _, r in ipairs(rarities) do
			for _, def in ipairs(PC.Pets or {}) do
				if #out < n and def.Rarity == r and not hatched[def.Id] then
					out[#out + 1] = def.Id
				end
			end
		end
		return out
	end
	local weak = word ~= nil and word ~= "dup" and word ~= "team-long"
	local team = weak and pick({ "Common" }, word == "team-slot" and 2 or 3) or pick({ "Mythic", "Legendary" }, 3)
	snap.Pets = snap.Pets or {}
	snap.PetLevels = snap.PetLevels or {}
	for _, key in ipairs(team) do
		snap.Pets[key] = math.max(1, snap.Pets[key] or 0)
		snap.PetLevels[key] = { Level = weak and 1 or 100, Xp = 0 }
	end
	if word == "team-long" then
		-- the first slot a level-1 Rainbow copy of the longest-named Rare: the team's weakest
		local long = "frostling_penguin"
		snap.Tiers = snap.Tiers or {}
		snap.Tiers[long] = { Golden = 0, Rainbow = 1 }
		team[1] = long .. "@Rainbow"
		snap.PetLevels[team[1]] = { Level = 1, Xp = 0 }
	end
	for _, p in ipairs(pulls) do
		snap.Pets[p.PetId] = math.max(1, snap.Pets[p.PetId] or 0)
	end
	if word == "dup" or word == "team-copy" then
		-- the x1 pull (an x3's last) a copy: copy 2
		local p = pulls[#pulls]
		p.IsNew, p.Count = false, 2
		snap.Pets[p.PetId] = 2
	end
	local busy = {}
	if word == "team-busy" then
		busy[pulls[1].Key or pulls[1].PetId] = "Training"
	end
	snap.Teams = { Presets = { team, {}, {} }, Active = 1, Slots = 3, Busy = busy }
	snap.Equipped = { team[1], team[2], team[3] }
	return word
end
-- (fix round) team-in / team-wait: tap Put in team once it arms (up to 3 s past the view's second); team-in then syncs the
-- active team the tap sent (the TeamSet the mock logged), so the plank turns to "In your team"; team-wait leaves it waiting
function HATCH.tapPut(snap, synced)
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = pg and pg:FindFirstChild("NimbusHatch")
	local put = gui and gui:FindFirstChild("PutTeam", true)
	if not put then
		note("hatch fixture: no PutTeam plank to tap")
		return
	end
	local t0 = os.clock()
	while put:GetAttribute("Disabled") ~= false and os.clock() - t0 < 3 do
		advance(1 / 30)
	end
	local mark = #Mock.RemoteLog
	Mock.Click(put)
	advance(0.1)
	local keys = nil
	for i = mark + 1, #Mock.RemoteLog do
		local e = Mock.RemoteLog[i]
		if e.kind == "server" and e.remote == "BattleRequest" and e.args and e.args[1] == "TeamSet" then
			keys = e.args[3]
		end
	end
	note(fmt("hatch fixture: Put in team tapped %.2f s after the view's second, TeamSet %s", os.clock() - t0, keys and table.concat(keys, ",") or "not sent"))
	if synced and type(keys) == "table" then
		local team = {}
		for i, k in ipairs(keys) do
			team[i] = k
		end
		snap.Teams.Presets[1] = team
		snap.Equipped = { team[1], team[2], team[3] }
		toClient("ProfileSync", snap)
	end
	-- past ARM_QUIET (0.5 s after the last tap every plank draws disarmed, dim): the view shows the settled bar, not the
	-- tap's half second (the first renders of this fixture caught that, every plank dim and Done not yet green)
	advance(0.6)
end
function HATCH.scene(view, f1, f2, f3)
	local on = HATCH.flags(f1, f2, f3)
	view = tostring(view or "reveal"):lower()
	local at = HATCH.At[view] or HATCH.At.reveal
	local PC = req("shared/PetCatalog")
	local ES = req("client/UI/EggStage")
	local CS = req("client/ClientSettings")
	local epic, rare = PC.RarityPool("Cloud", "Epic")[1], PC.RarityPool("Cloud", "Rare")[1]
	local leg = PC.RarityPool("Storm", "Legendary")[1]
	local forcedRarity, forcedAt = view:match("^(%w+)@([%d%.]+)$")
	if forcedAt then
		at = tonumber(forcedAt) or at
	end
	-- the profile: tokens and gems for SPIN AGAIN, gem roulettes allowed, the Epic pet evolved (stage 1) for x3's ribbon
	local snap = snapshot()
	snap.Tokens, snap.Gems = 50000, 5000
	snap.PetLevels = snap.PetLevels or {}
	snap.PetGrowth = snap.PetGrowth or {}
	snap.PetLevels[epic.Id] = { Level = 60, Xp = 0 }
	snap.PetGrowth[epic.Id] = { Evo = 1 }
	local evo2 = nil
	if view == "reveal3evo2" then
		for _, d in ipairs(PC.PossiblePets("Storm")) do
			if PC.MaxEvolution(d) >= 2 and (evo2 == nil or #d.Name > #evo2.Name) then
				evo2 = d
			end
		end
		evo2 = evo2 or epic
		snap.PetLevels[evo2.Id] = { Level = 60, Xp = 0 }
		snap.PetGrowth[evo2.Id] = { Evo = 2 }
	end
	toClient("ProfileSync", snap)
	LocalPlayer:SetAttribute(Config.Attr.Tokens, 50000)
	LocalPlayer:SetAttribute(Config.Attr.Gems, 5000)
	LocalPlayer:SetAttribute("PaidRandomItemsRestricted", false)
	CS.Set("FastHatch", false)
	NK.hideGame()
	advance(0.5)
	-- the stage measures its name rows and banners with TextService:GetTextSize (the mock's is a flat 0.5 em per
	-- character): its K.MEASURE hook gets the renderer's font metrics instead (Mock.TextExtent, see installMetrics)
	local probe = Instance.new("TextLabel")
	ES.Metrics.MEASURE = function(text, size, font)
		probe.Text, probe.TextSize, probe.Font = text, size, font
		return (Mock.TextExtent(probe))
	end
	local rid, currency, pulls = "Cloud", "Tokens", nil
	if forcedRarity == "x3" then
		local storm = function(r)
			return PC.RarityPool("Storm", r)[1]
		end
		rid = "Storm"
		pulls = { HATCH.pull(PC, rid, storm("Rare") or rare), HATCH.pull(PC, rid, leg), HATCH.pull(PC, rid, storm("Common") or epic) }
	elseif forcedRarity then
		local frid, fcur, fpulls = HATCH.forced(PC, forcedRarity)
		if not frid then
			note("hatch: no pool for the rarity " .. tostring(forcedRarity))
			return
		end
		rid, currency, pulls = frid, fcur, fpulls
	elseif view == "strip3" or view == "reveal3" or view == "reveal3evo2" then
		local storm = function(def)
			return def and PC.RarityPool("Storm", def.Rarity)[1] or nil
		end
		rid = "Storm"
		local third = evo2 and HATCH.pull(PC, rid, evo2) or HATCH.pull(PC, rid, epic, { IsNew = false, Count = 2 })
		pulls = { HATCH.pull(PC, rid, storm(rare) or rare), HATCH.pull(PC, rid, leg), third }
	elseif view == "secret" then
		local pool = PC.RarityPool("Secret", "Secret")
		local def = pool[1] or PC.RarityPool("Secret", "Mythic")[1]
		rid, currency = "Secret", "Gems"
		pulls = { HATCH.pull(PC, rid, def, { Pity = true }) }
	else
		pulls = { HATCH.pull(PC, rid, epic) }
	end
	-- (held-calls hc-hatch) the team and copy fixture, synced before the roll (the stage reads the team as it opens)
	local fixture = HATCH.fixture(PC, snap, pulls, on)
	toClient("ProfileSync", snap)
	advance(0.2)
	local p1 = pulls[1]
	local result = { Ok = true, RouletteId = rid, Currency = currency, Spins = #pulls, Pulls = pulls, PetId = p1.PetId, Key = p1.Key, IsNew = p1.IsNew, Count = p1.Count, Strip = p1.Strip }
	if fixture then
		note("hatch fixture: " .. fixture)
	end
	local t0 = os.clock()
	if not ES.Show(result) then
		note("hatch: EggStage.Show refused the result")
		return
	end
	while os.clock() - t0 < at - 1e-6 do
		advance(1 / 30)
	end
	if fixture == "team-in" or fixture == "team-wait" then
		HATCH.tapPut(snap, fixture == "team-in")
	end
	-- [roll-look review round 1] the mock applies a tween's goal only when it completes: the playing tweens are snapped to
	-- their eased in-between values, so a moment mid-tween draws what Roblox would (Mock.SnapTweens)
	local snapped = type(Mock.SnapTweens) == "function" and Mock.SnapTweens() or 0
	note(fmt("hatch:%s at %.2f s: phase %s, layout %s, %d instances, %d tween values snapped", view, os.clock() - t0, tostring(ES.Phase()), tostring(ES.Layout()), ES.Stats().Instances, snapped))
end

-- shop[:<tab>]          lobby-shop Tasks 21/22 (spec 16.3): the one Shop window (client/Controllers/ShopController) on its
--                       tab (Eggs (default), Gems, Packs, Passes, Boosts): every Store item and gem pack created, the live
--                       prices answered (Config Robux), an allowed account (PaidRandomItemsRestricted false), gems settled,
--                       23 spins to the Secret pity, a few gems and tokens, the Starter Pack unbought (Tab_Packs' dot)
-- shop:restricted       the Eggs tab for an account where paid random items are restricted (the gem spins read Locked, the
--                       hero's Lock line replaces the pity chip)
-- store[:<tab>]         the same, opened through the StoreController forwarder (old callers; "Currency" -> the Gems tab)
-- shop:off              release step 1 (the Store switch): the Shop as it SHIPS, Config.Store.Enabled = false and every
--                       Id 0: no rail at all (held-calls C12: one tab; the Eggs page across the window, the Fast hatch
--                       toggle in the header on PC), no divider, no card, no PREVIEW
-- shop:offgems          the switch off with the gem packs created (what the live game already sold): Eggs + Gems, the
--                       Gems tab with the gem packs only
-- Every other view draws the Store ON (the shipped Config line is false; these views exist to look at the Store).
local function shopScene(tab, via)
	local view = tostring(tab or ""):lower()
	local off = view == "off" or view == "offgems"
	Config.Store.Enabled = not off
	for i, it in ipairs(Config.Store.Items) do
		it.Id = off and 0 or (7000 + i)
	end
	for i, p in ipairs(Config.Gems.Products) do
		p.Id = (off and view ~= "offgems") and 0 or (7100 + i)
	end
	if off then
		tab = view == "offgems" and "Gems" or "Eggs"
	end
	local MPS = game:GetService("MarketplaceService")
	MPS.GetProductInfo = function(_, id)
		for i, it in ipairs(Config.Store.Items) do
			if id == 7000 + i then
				return { PriceInRobux = it.Robux or 99 }
			end
		end
		for i, p in ipairs(Config.Gems.Products) do
			if id == 7100 + i then
				return { PriceInRobux = p.Robux or 49 }
			end
		end
		return { PriceInRobux = 99 }
	end
	LocalPlayer:SetAttribute(Config.Attr.Gems, 1250)
	LocalPlayer:SetAttribute(Config.Attr.Tokens, 12480)
	local restricted = tostring(tab or ""):lower() == "restricted"
	if restricted then
		tab = "Eggs"
	end
	LocalPlayer:SetAttribute("PaidRandomItemsRestricted", restricted)
	LocalPlayer:SetAttribute("GemsSettled", true)
	LocalPlayer:SetAttribute(Config.Attr.SecretPityLeft or "SecretPityLeft", 23)
	LocalPlayer:SetAttribute("XpPassState", "NotOwned")
	LocalPlayer:SetAttribute("StoreBought", "")
	LocalPlayer:SetAttribute("OwnedPasses", "")
	advance(0.6)
	-- the Eggs tab measures its hero odds rows and spin buttons with TextService:GetTextSize (the mock's is a flat 0.5 em
	-- per character): its Metrics.MEASURE hook gets the renderer's font metrics instead (Mock.TextExtent, see installMetrics)
	local SE = req("client/UI/ShopEggs")
	if SE and SE.Metrics then
		local probe = Instance.new("TextLabel")
		SE.Metrics.MEASURE = function(text, size, font)
			probe.Text, probe.TextSize, probe.Font = text, size, font
			return (Mock.TextExtent(probe))
		end
	end
	local Shop = req("client/Controllers/ShopController")
	if view == "reopen" then
		-- (playtest 2026-11-28 C18) shop:reopen: a machine's open (Celestial focused, scrolled to it), Close, then the
		-- pill's plain Open(): the Eggs page must start at the top again (it kept the machine's scroll, the hero cut)
		Shop.Open({ RouletteId = "Celestial" })
		advance(3)
		Shop.Close()
		advance(0.5)
		Shop.Open()
	else
		req("client/Controllers/" .. (via or "ShopController")).Open({ Tab = tab or "Eggs" })
	end
	advance(1.5)
	note(fmt("shop:%s layout %s", tostring(Shop.Tab()), tostring(Shop.Layout())))
end
scenario("shop", function(tab)
	shopScene(tab, "ShopController")
end)
scenario("store", function(tab)
	shopScene(tab, "StoreController")
end)

-- shop_secret_locked    shop-area (spec 16.17.3): the Eggs tab as the plaza Shop shows it, away from the Storm Altar
--                       (ShopEggs._AtAltar = false): the Secret card greyed under its Dim, the AltarChip "Available at the
--                       Storm Altar" ("At the Storm Altar" on a phone) where the pity chip was, the blue TRAVEL where SPIN was
-- shop_secret_altar     the same at the altar (ShopEggs._AtAltar = true): SPIN, the pity chip, no Dim
local function secretShopScene(at)
	local SE = req("client/UI/ShopEggs")
	if SE then
		SE._AtAltar = at
	end
	shopScene("Eggs", "ShopController")
	note(fmt("shop_secret: AtAltar %s, Secret card %s", tostring(SE and SE.AtAltar()), tostring(SE and SE.CardState("Secret"))))
end
-- shop_secret_locked:lobby (Pitch 2 item 13 A) the same read in the lobby (ShopEggs._InLobby = true): "A gold arrow
--                       leads you to the Storm Altar" under "Show the way" (without it the dump's character reads away)
scenario("shop_secret_locked", function(where)
	local SE = req("client/UI/ShopEggs")
	if SE and where == "lobby" then
		SE._InLobby = true
	end
	secretShopScene(false)
end)
scenario("shop_secret_altar", function()
	secretShopScene(true)
end)

-- lobbyboard[:2|:3]     lobby-shop Task 24 (spec 5.10 "Client", section 15 pages): the lobby board's SurfaceGui
--                       (client/Controllers/LeaderboardController) on page 1 Trophies (default), 2 Pets found or 3 Ring best,
--                       no game HUD. A stand-in board (the LobbyLeaderboard model's 16 x 13 Face; only the face matters
--                       here) gets the real controller's SurfaceGui; a LeaderboardState with ten fake rows per page (the
--                       pitch mock-up's names), You = #37 on Trophies, the refresh 3:12 away. The canvas is mirrored flat
--                       into the WorldMirror twice: fitted to the screen (1:1 when it fits) and as it looks face-on from 20
--                       studs (70 degree vertical field of view). The mirrored rows keep the controller's truncation.
local LBD = {
	NAMES = { "CloudHopper22", "MiaSkye", "xXStormFangXx", "PebblePup_99", "NimbusNinja", "LunaLeaf", "sky_rider07", "BiscuitBear", "ZoomyFoxx", "AuroraAce" },
	VALUES = { Trophies = { 4812, 4390, 4105, 3880, 3512, 3307, 3010, 2894, 2760, 2655 }, Pets = { 34, 33, 33, 32, 31, 30, 29, 29, 28, 27 }, Ring = { 31, 28, 26, 24, 24, 22, 21, 19, 18, 17 } },
	YOU = { Trophies = { Rank = 37, Value = 1240 }, Pets = { Rank = 5, Value = 31 }, Ring = { Value = 9 } },
}
scenario("lobbyboard", function(page)
	local LC = req("client/Controllers/LeaderboardController")
	NK.hideGame()
	local model = make("Model", { Name = "LobbyLeaderboard" })
	local lbFace = make("Part", { Name = "Face", Size = Vector3.new(16, 13, 0.4), Anchored = true, CanCollide = false, CFrame = CFrame.new(20, 9.5, -43.5) }, model)
	-- (lobby-shop review round 1) the controller finds the board by this tag, like LobbyBoardBuilder's Face
	game:GetService("CollectionService"):AddTag(lbFace, (Config.Tags and Config.Tags.LeaderboardFace) or "NC_LeaderboardFace")
	model.Parent = workspace
	advance(0.3)
	local now = workspace:GetServerTimeNow()
	local state = { Stats = {}, Scope = "Global", NextAt = now + 192, UpdatedAt = now }
	for k, stat in ipairs(Config.Leaderboard.Pages) do
		local top = {}
		for i = 1, 10 do
			local j = (i + (k - 1) * 3 - 1) % 10 + 1 -- each page its own order
			top[i] = { UserId = 980000 + j, Name = LBD.NAMES[j], Value = (LBD.VALUES[stat] or LBD.VALUES.Trophies)[i] }
		end
		state.Stats[stat] = { Top = top, You = LBD.YOU[stat] or {} }
	end
	toClient("LeaderboardState", state)
	advance(0.2)
	local stat = Config.Leaderboard.Pages[tonumber(page) or 1] or Config.Leaderboard.Pages[1]
	LC.SetPage(stat)
	advance(0.6) -- the headshots (deferred) and one footer tick
	local gui = LC._S and LC._S.Gui
	if not gui then
		note("lobbyboard: the controller built no SurfaceGui")
		return
	end
	local screen = make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local vp = Mock.Viewport
	local W, H = gui.CanvasSize.X, gui.CanvasSize.Y
	local fit = min(1, (vp.X - 48) / W, (vp.Y - 112) / H)
	local far = onScreenScale(gui, 20)
	local x = 24
	for _, view in ipairs({ { fit, fmt("%s canvas %dx%d (x%.2f)", stat, W, H, fit) }, { far, fmt("from 20 studs (x%.2f)", far) } }) do
		local s, cap = view[1], view[2]
		local cell = make("Frame", { Name = "LobbyBoard", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 104), Size = UDim2.fromOffset(W * s, H * s) }, screen)
		mirrorInto(cell, gui)
		if math.abs(s - 1) > 1e-3 then
			deepScale(cell, s)
		end
		label(screen, cap, 18, {
			Name = "Caption", Position = UDim2.fromOffset(x, 74), Size = UDim2.fromOffset(max(utf8len(cap) * 10 + 12, W * s), 24),
			TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.2, TextStrokeColor3 = NAVY,
		})
		x = x + W * s + 36
	end
	screen.Parent = LocalPlayer:WaitForChild("PlayerGui")
	advance(0.1)
	note(fmt("lobbyboard:%s fit x%.2f, from 20 studs x%.2f (smallest text %.1f px)", stat, fit, far, 30 * far))
end)
-- [lobby-shop] end

-- [kitb-p2-world] begin
-- worldui[:<piece>]  Pitch 2 items 04_world_ui B "Stone tags" and 13_travel_guide A (look review r0, major 1: the world parts
--   had no render path, so nobody had compared them with the approved mock). Each world GUI is built by its REAL builder and
--   mirrored flat into the ScreenGui WorldMirror at the pixel size it has on this screen (a pixel billboard keeps its size at
--   any distance; the scaled ones carry their own ReadScale). Theme.Measure is swapped for the renderer's font metrics for the
--   scene, so every card is sized as Roblox's TextService sizes it (the mock's GetTextSize is a flat 0.5 em). Pieces:
--     npc     NpcService.buildNameplate: three NPC signs (the stone card, the role-colour lip, the pinned gold "!")
--     prompt  PromptController's plank on the real prompts: the Storm Altar's "Secret Roll" (StormAltar.Build), the Altar
--             gate's "Enter" (GateService), Mayor Panda's "Talk" (NpcService); the key word this device shows (E / TAP)
--     altar   StormAltar's place header: A's hanging board (beam, ropes, the stone board, the violet Secret Roulette plank)
--     gates   LobbyBuilder's THE GATES face (550 x 400 canvas, the five names at 52 px with their icons) face-on from 40 and
--             20 studs (70 degree field of view) and at 1:1
--     hits    BattleController's damage over a target seen from 20 studs: one running total on its stone chip (Fx.Total)
--             with "+20.6K" / a crit "+136K" / a Storm "+18.3K" / "+9.1K" popping beside it (Fx.HitLook + Fx.Pop, the
--             target's stack, as the hit handler places them), each billboard where it projects
--     guide / guideahead / guidehere  TutorialController's travel guide in the real lobby (Guide.Start("StormAltar")): the
--             voxel GuideArrow over the Altar gate, the flat gold dot trail and the GuideSign, seen from the default camera
--             12.5 studs behind the player 40 studs out (each part's projected box, far to near, under the HUD and its chip):
--             guide = the mock's framing (the camera 20 degrees off the gate), guideahead = the camera straight at the gate,
--             guidehere = 7 studs from the gate ("You're here", the gate's "Enter" plank). The away state (the chip routing
--             Home, the pointer on the Home tile) is lobby:travelaway. guidenear = 22 studs out (the gate's hanging board in
--             range), guidetilt = guidenear with the camera tilted up (look review fin0, MJ2: the arrow, the GuideSign and
--             where the gate's board hangs, in the frame; at the stock pitch they sit over its top edge).
local WU = { TAN = math.tan(math.rad(35)) }

-- Theme.Measure with the renderer's font metrics (the role's font, its MeasureSpare, a caps role in capitals); -> undo
function WU.realMeasure(Theme)
	if Theme._wuReal then
		return function() end
	end
	local probe = Instance.new("TextLabel")
	local orig = Theme.Measure
	Theme.Measure = function(text, role, size, width)
		local spare, font = 1, role
		text = tostring(text or "")
		if typeof(role) ~= "EnumItem" or role == Enum.Font.Unknown then
			if not Theme.Fonts[role] then
				role = "Body"
			end
			if Theme.CapsRoles and Theme.CapsRoles[role] then
				text = Theme.Caps(text)
			end
			size = tonumber(size) or Theme.RoleSize(role)
			spare = Theme.MeasureSpare[role] or 1
			font = Theme.Fonts[role]
		end
		probe.Font = font
		probe.Text = text
		probe.TextSize = tonumber(size) or 14
		local w, h = realExtent(probe, tonumber(width) and (tonumber(width) / spare) or nil)
		return Vector2.new(math.ceil(w * spare), h)
	end
	Theme._wuReal = true
	return function()
		Theme.Measure = orig
		Theme._wuReal = nil
	end
end

-- the lobby, the Storm Altar and the gates' prompts, built by the server modules as the server builds them (once)
function WU.serverWorld()
	if WU.lobby then
		return WU.lobby
	end
	local context = Mock.Context
	Mock.Context = "server"
	local ok, err = pcall(function()
		WU.realMeasure(req("shared/Theme"))
		local lobby = req("server/Services/LobbyBuilder").Build()
		WU.lobby = type(lobby) == "table" and lobby or {}
		local SA = req("server/Services/StormAltar", true)
		if SA then
			local okA, whyA = pcall(SA.Build, WU.lobby)
			if not okA then
				note("worldui: StormAltar.Build: " .. tostring(whyA))
			end
		end
		local GS = req("server/Services/GateService", true)
		if GS then
			local okG, whyG = pcall(GS.Init, WU.lobby, { StormAltar = SA })
			if not okG then
				note("worldui: GateService.Init: " .. tostring(whyG))
			end
		end
	end)
	Mock.Context = context
	if not ok then
		note("worldui: the server world: " .. tostring(err))
		WU.lobby = WU.lobby or {}
	end
	advance(0.6)
	return WU.lobby
end

-- the NPCs (NpcService, as the npc scene builds them) around the plaza
function WU.npcs()
	if WU.npcList then
		return WU.npcList
	end
	local ND = req("shared/NpcDialog")
	local list = ND.Npcs or ND.List or {}
	local origin = (Config.Lobby and Config.Lobby.Origin) or Vector3.new(0, 300, 0)
	local spots = {}
	for i = 1, max(1, #list) do
		local a = (i - 1) * math.pi * 2 / max(1, #list)
		local pos = origin + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)
		spots[i] = CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
	end
	req("server/Services/NpcService").Init({ NpcSpots = spots })
	advance(1.5)
	WU.npcList = list
	return list
end

function WU.screen(order)
	return make("ScreenGui", { Name = "WorldMirror", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = order or 0, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
end

-- a left-to-right flow of captioned cells under the top bar (rows wrap); -> place(w, h, caption) -> x, y
function WU.flow(x0, y0)
	local vp = Mock.Viewport
	local x, y, rowH = x0, y0, 0
	return function(w, h, caption)
		local cw = max(w, utf8len(caption) * 9 + 12)
		if x > x0 and x + cw > vp.X - 12 then
			x, y, rowH = x0, y + rowH + 46, 0
		end
		local px, py = x, y
		x = x + cw + 24
		rowH = max(rowH, h)
		return px, py
	end
end

function WU.caption(screen, text, x, y)
	label(screen, text, 16, {
		Name = "Caption", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(utf8len(text) * 9 + 12, 22),
		TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.2, TextStrokeColor3 = NAVY,
	})
end

-- a pixel billboard's content at its own size, top-left at (x, y)
function WU.cell(screen, gui, x, y, name)
	local w, h = canvasOf(gui)
	local cell = make("Frame", { Name = name or gui.Name, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, screen)
	mirrorInto(cell, gui)
	return cell
end

-- a point in the world -> screen x, y, depth for camera CFrame `cam` (70 degree vertical field of view); nil behind it
function WU.project(cam, p)
	local lp = cam:PointToObjectSpace(p)
	local z = -lp.Z
	if z < 0.2 then
		return nil
	end
	local vp = Mock.Viewport
	local f = vp.Y / (2 * WU.TAN)
	return vp.X / 2 + lp.X / z * f, vp.Y / 2 - lp.Y / z * f, z
end

-- the screen box of a part (its 8 corners projected) -> { x0, y0, x1, y1, z } or nil
function WU.boxOf(cam, part)
	local s, cf = part.Size, part.CFrame
	local x0, y0, x1, y1, zs, n = math.huge, math.huge, -math.huge, -math.huge, 0, 0
	for _, dx in ipairs({ -0.5, 0.5 }) do
		for _, dy in ipairs({ -0.5, 0.5 }) do
			for _, dz in ipairs({ -0.5, 0.5 }) do
				local sx, sy, z = WU.project(cam, cf:PointToWorldSpace(Vector3.new(dx * s.X, dy * s.Y, dz * s.Z)))
				if not sx then
					return nil
				end
				x0, y0, x1, y1 = min(x0, sx), min(y0, sy), max(x1, sx), max(y1, sy)
				zs, n = zs + z, n + 1
			end
		end
	end
	return { x0, y0, x1, y1, zs / n }
end

-- every part of `list` ({ part, colour? }) drawn as its projected box, far to near (a flat sketch of the 3D parts)
function WU.sketch(screen, cam, list)
	local boxes = {}
	for _, item in ipairs(list) do
		local b = WU.boxOf(cam, item[1])
		if b and b[3] - b[1] < 4000 and b[4] - b[2] < 4000 then
			b.colour, b.name = item[2] or item[1].Color, item[1].Name
			boxes[#boxes + 1] = b
		end
	end
	table.sort(boxes, function(a, b)
		return a[5] > b[5]
	end)
	for i, b in ipairs(boxes) do
		make("Frame", {
			Name = "Sketch" .. b.name, BackgroundColor3 = b.colour, BorderSizePixel = 0, ZIndex = i,
			Position = UDim2.fromOffset(floor(b[1] + 0.5), floor(b[2] + 0.5)), Size = UDim2.fromOffset(max(1, floor(b[3] - b[1] + 0.5)), max(1, floor(b[4] - b[2] + 0.5))),
		}, screen)
	end
	return #boxes
end

-- a BillboardGui's screen rect for camera `cam`: its adornee's point + StudsOffset (camera space) + StudsOffsetWorldSpace,
-- moved by SizeOffset (a fraction of its size; +Y is up) -> x, y (top-left), w, h or nil
function WU.billboardRect(cam, gui)
	local ad = gui.Adornee or gui.Parent
	if not (ad and ad:IsA("BasePart")) then
		return nil
	end
	local so = gui.StudsOffset or Vector3.new()
	local sow = gui.StudsOffsetWorldSpace or Vector3.new()
	local p = ad.Position + sow + cam.RightVector * so.X + cam.UpVector * so.Y - cam.LookVector * so.Z
	local sx, sy = WU.project(cam, p)
	if not sx then
		return nil
	end
	local w, h = canvasOf(gui)
	local off = gui.SizeOffset or Vector2.new()
	return sx - w / 2 + off.X * w, sy - h / 2 - off.Y * h, w, h
end

-- a character sketch's colours (the mock's R15 boxes)
WU.BODY = { Head = Color3.fromRGB(245, 205, 160), UpperTorso = Color3.fromRGB(214, 74, 150), LowerTorso = Color3.fromRGB(40, 50, 90),
	LeftUpperArm = Color3.fromRGB(214, 74, 150), RightUpperArm = Color3.fromRGB(214, 74, 150), LeftHand = Color3.fromRGB(245, 205, 160),
	RightHand = Color3.fromRGB(245, 205, 160), LeftUpperLeg = Color3.fromRGB(40, 50, 90), RightUpperLeg = Color3.fromRGB(40, 50, 90),
	LeftFoot = Color3.fromRGB(30, 30, 40), RightFoot = Color3.fromRGB(30, 30, 40) }

function WU.npc(screen)
	NK.hideGame()
	local list = WU.npcs()
	local folder = workspace:FindFirstChild("NimbusNpcs")
	local place = WU.flow(24, 96)
	local shown = 0
	for _, want in ipairs({ "Sparky Fox", "Mayor Panda", "Professor Axolotl" }) do
		for _, d in ipairs(folder and folder:GetDescendants() or {}) do
			if d:IsA("BillboardGui") and d.Name == "Nameplate" and d:FindFirstChild("Name", true) and d:FindFirstChild("Name", true).Text == want then
				local w, h = canvasOf(d)
				local cap = fmt("%s (%dx%d px)", want, w, h)
				local x, y = place(w, h, cap)
				WU.caption(screen, cap, x, y - 26)
				WU.cell(screen, d, x, y)
				shown = shown + 1
			end
		end
	end
	note(fmt("worldui:npc %d nameplates of %d NPCs", shown, #list))
end

function WU.prompt(screen)
	NK.hideGame()
	WU.serverWorld()
	WU.npcs()
	local touch = UserInputService.TouchEnabled == true and UserInputService.KeyboardEnabled ~= true
	local input = touch and Enum.ProximityPromptInputType.Touch or Enum.ProximityPromptInputType.Keyboard
	local want = { { "Secret Roll", "Storm Altar" }, { "Enter", "Storm Altar" }, { "Talk", "Mayor Panda" } }
	local place = WU.flow(24, 104)
	local PC = req("client/Controllers/PromptController")
	for _, wv in ipairs(want) do
		local prompt = nil
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.ActionText == wv[1] and d.ObjectText == wv[2] then
				prompt = d
			end
		end
		if not prompt then
			note("worldui:prompt no real prompt '" .. wv[2] .. " / " .. wv[1] .. "'")
		else
			PC.Custom(prompt)
			Mock.ShowPrompt(prompt, input)
			advance(0.1)
			local card = PC.CardOf(prompt)
			if card then
				local w, h = canvasOf(card)
				local hit = card:FindFirstChild("Hit", true)
				local cap = fmt("%s / %s (%dx%d px)", wv[2], wv[1], w, h)
				local x, y = place(w, h, cap)
				WU.caption(screen, cap, x, y - 26)
				WU.cell(screen, card, x, y)
				note(fmt("worldui:prompt %s / %s: card %dx%d px, tap target %s", wv[2], wv[1], w, h,
					hit and fmt("%.0fx%.0f px", hit.AbsoluteSize.X, hit.AbsoluteSize.Y) or "none"))
				card.Enabled = false
			else
				note("worldui:prompt no card for " .. wv[1])
			end
		end
	end
end

function WU.altar(screen)
	NK.hideGame()
	WU.serverWorld()
	local header = nil
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text == "STORM ALTAR" then
			local bb = d:FindFirstAncestorWhichIsA("BillboardGui")
			header = (bb and bb.Name == "TitleTag") and bb or header
		end
	end
	if not header then
		note("worldui:altar no TitleTag over the Storm Altar")
		return
	end
	local w, h = canvasOf(header)
	local vp = Mock.Viewport
	local x = max(12, floor((vp.X - w) / 2))
	local cap = fmt("Storm Altar header, pixel billboard 1:1 (%dx%d px)", w, h)
	WU.caption(screen, cap, 24, 76)
	WU.cell(screen, header, x, 110)
end

function WU.gates(screen)
	NK.hideGame()
	WU.serverWorld()
	local face = nil
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text == "THE GATES" then
			face = d:FindFirstAncestorWhichIsA("SurfaceGui") or face
		end
	end
	if not face then
		note("worldui:gates no THE GATES face")
		return
	end
	local vp = Mock.Viewport
	-- (the mock leaves CanvasSize at its 800 x 600 default) a PixelsPerStud face's canvas is its part's face x the px per stud
	local W, H = face.CanvasSize.X, face.CanvasSize.Y
	local part = face.Adornee or face.Parent
	if face.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud and part and part:IsA("BasePart") then
		local n, s, pps = face.Face, part.Size, face.PixelsPerStud
		local a, b = s.X, s.Y
		if n == Enum.NormalId.Left or n == Enum.NormalId.Right then
			a = s.Z
		elseif n == Enum.NormalId.Top or n == Enum.NormalId.Bottom then
			b = s.Z
		end
		W, H = floor(a * pps + 0.5), floor(b * pps + 0.5)
	end
	local fit = min(1, (vp.X - 48) / W, (vp.Y - 140) / H)
	local x, y, rowH = 24, 104, 0
	for i, view in ipairs({ { onScreenScale(face, 40), "from 40 studs (the plaza)" }, { onScreenScale(face, 20), "from 20 studs" }, { fit, fit < 1 and "the canvas fitted" or "the canvas 1:1" } }) do
		local s = view[1]
		local w, h = W * s, H * s
		if i == 3 then
			-- the canvas takes what is left of the screen, beside the two views or under them, whichever holds it larger
			-- (it ran off a 720p and a landscape phone's frame)
			local here = min((vp.X - 12 - x) / W, (vp.Y - 16 - y) / H)
			local below = min((vp.X - 36) / W, (vp.Y - 16 - (y + rowH + 46)) / H)
			if x > 24 and below > here then
				x, y, rowH = 24, y + rowH + 46, 0
				s = min(s, below)
			else
				s = min(s, here)
			end
			w, h = W * s, H * s
			view[2] = s < 1 - 1e-3 and "the canvas fitted" or "the canvas 1:1"
		elseif x > 24 and x + w > vp.X - 12 then
			x, y, rowH = 24, y + rowH + 46, 0
		end
		rowH = max(rowH, h)
		local cap = fmt("%s (x%.2f, names %.1f px)", view[2], s, 52 * s)
		WU.caption(screen, cap, x, y - 26)
		local cell = make("Frame", { Name = "GatesFace", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, screen)
		mirrorInto(cell, face)
		if math.abs(s - 1) > 1e-3 then
			deepScale(cell, s)
		end
		x = x + max(w, utf8len(cap) * 9 + 12) + 30
	end
end

function WU.hits(screen)
	NK.hideGame()
	local BC = req("client/Controllers/BattleController")
	local Fx = BC._Fx
	local origin = (Config.Lobby and Config.Lobby.Origin) or Vector3.new(0, 300, 0)
	local part = make("Part", { Name = "TargetSketch", Anchored = true, Size = Vector3.new(4, 4, 4), Color = Color3.fromRGB(150, 110, 200),
		CFrame = CFrame.new(origin + Vector3.new(0, 4, -40)) }, workspace)
	local u = { root = part, height = 4, id = 9001 }
	local side = (type(BC._K) == "table" and BC._K.HIT_SIDE) or 0.42 -- BattleController K.HIT_SIDE (the hit handler's pop offset)
	-- (look review r1, minor: the plain pop had faded out of the shot) a plain hit, a crit, a Storm hit, then a plain one
	local hits = { { 20628, {} }, { 136205, { crit = true } }, { 18332, { element = true }, "Storm" }, { 9120, {} } }
	for _, hcase in ipairs(hits) do
		local dmg = hcase[1]
		local text, colour, px = Fx.HitLook(dmg, hcase[2], hcase[3])
		if Fx.Pop then
			-- (look review r1, M3) as the hit handler does: the total and the pop on the target's stack
			Fx.Pop(u, part, Fx.NumberHeight(u), text, colour, px, dmg)
		else
			Fx.Total(u, dmg)
			local pop = Fx.Number(part, Fx.NumberHeight(u), text, colour, px)
			if pop then
				pop.gui.SizeOffset = Vector2.new(side, 0)
			end
		end
		advance(0.18) -- hits about a fast pet's tempo apart, the pops still rising
	end
	local head = part.Position + Vector3.new(0, 2, 0)
	local cam = CFrame.lookAt(head + Vector3.new(0, 3, 20), head)
	WU.sketch(screen, cam, { { part } })
	local n, seen = 0, 0
	for _, g in ipairs(workspace:GetDescendants()) do
		seen = seen + ((g:IsA("BillboardGui") and (g.Name == "DamageTotal" or g.Name == "BattleNumber")) and 1 or 0)
		if g:IsA("BillboardGui") and g.Enabled and (g.Name == "DamageTotal" or g.Name == "BattleNumber") and g.Adornee == part then
			local x, y = WU.billboardRect(cam, g)
			if x then
				local cell = WU.cell(screen, g, x, y, g.Name)
				cell.ZIndex = 50
				n = n + 1
			end
		end
	end
	WU.caption(screen, "Damage over one target from 20 studs: one running total, the hits popping beside it", 24, 76)
	note(fmt("worldui:hits %d billboards (total + pops) over the target (%d damage billboards in the world)", n, seen))
end

-- the lobby's Altar gate prompt part (GateService's AltarGatePrompt), from the built lobby
function WU.gatePart()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "AltarGatePrompt" and d.Parent and d.Parent:IsA("BasePart") then
			return d.Parent
		end
	end
	return nil
end

function WU.guide(screen, mode)
	local here = mode == "here"
	WU.serverWorld()
	local gate = WU.gatePart()
	if not gate then
		note("worldui:guide no Altar gate prompt in the built lobby")
		return
	end
	local spawn = (typeof(WU.lobby.SpawnCFrame) == "CFrame" and WU.lobby.SpawnCFrame.Position) or ((Config.Lobby and Config.Lobby.Origin or Vector3.new(0, 300, 0)) + Vector3.new(0, 3, 20))
	local flat = Vector3.new(gate.Position.X - spawn.X, 0, gate.Position.Z - spawn.Z)
	local dir = flat.Magnitude > 1 and flat.Unit or Vector3.new(0, 0, -1)
	local standY = spawn.Y
	-- (here: inside the 8-stud arrival; near: 22 studs out, the gate's hanging board in range over it)
	local at = here and (gate.Position - dir * 7) or (gate.Position - dir * ((mode == "near" or mode == "tilt") and 22 or 40))
	at = Vector3.new(at.X, standY, at.Z)
	Mock.Teleport(LocalPlayer, CFrame.lookAt(at, at + dir))
	advance(0.4)
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local rp = root and root.Position or at
	local headP = rp + Vector3.new(0, 1.9, 0)
	-- walk: the mock's framing (the camera turned 20 degrees off the gate, so the gate stands right of the middle and the
	-- trail runs from the feet across to it); ahead / here: the camera straight at the gate
	local view = dir
	if mode == "walk" then
		local a = math.rad(20)
		view = Vector3.new(dir.X * math.cos(a) + dir.Z * math.sin(a), 0, -dir.X * math.sin(a) + dir.Z * math.cos(a))
	end
	local camAt = headP - view * 12.5 + Vector3.new(0, 4.5, 0)
	-- (tilt: the camera pitched ~15 degrees further up, the arrow and the sign in the frame)
	local cam = CFrame.lookAt(camAt, headP + view * 14 + Vector3.new(0, (mode == "tilt") and 9 or 2, 0))
	WU.guideCam = cam
	-- (look review r1, M1 / M2) the client sees this camera: the mock's WorldToViewportPoint (the screen centre for every
	-- point) becomes WU.project for the scene, so the chip's dodge and the GuideSign's side run as they do in the game
	local camObj = workspace.CurrentCamera
	local methods = Mock.Classes and Mock.Classes.Camera and Mock.Classes.Camera.methods
	local saved = methods and { methods.WorldToViewportPoint, methods.WorldToScreenPoint }
	if methods then
		local function proj(_, p)
			local sx, sy, z = WU.project(cam, p)
			if not sx then
				local lp = cam:PointToObjectSpace(p)
				return Vector3.new(0, 0, -lp.Z), false
			end
			local vp = Mock.Viewport
			return Vector3.new(sx, sy, z), sx >= 0 and sx <= vp.X and sy >= 0 and sy <= vp.Y
		end
		methods.WorldToViewportPoint, methods.WorldToScreenPoint = proj, proj
	end
	local function hold(seconds)
		local t = 0
		while t < seconds - 1e-6 do
			if camObj then
				camObj.CFrame = cam
			end
			advance(0.1)
			t = t + 0.1
		end
	end
	local TC = req("client/Controllers/TutorialController")
	TC.Guide.Start("StormAltar")
	local gatePrompt = gate:FindFirstChild("AltarGatePrompt")
	if here and gatePrompt then
		-- at the gate its prompt shows: PromptController's plank ("Storm Altar / Enter")
		local PC = req("client/Controllers/PromptController")
		PC.Custom(gatePrompt)
		local touch = UserInputService.TouchEnabled == true and UserInputService.KeyboardEnabled ~= true
		Mock.ShowPrompt(gatePrompt, touch and Enum.ProximityPromptInputType.Touch or Enum.ProximityPromptInputType.Keyboard)
	end
	hold(here and 0.6 or 1.6)
	-- (look review pol0) the client keeps this camera through the scene's last frame (worldui's advance before the dump):
	-- with the mock's own projection back, every world point stood at the screen's middle for that frame, and the travel
	-- guide's chip, which now hides to cross a piece, was dumped hidden
	if methods then
		WU.afterDump = function()
			methods.WorldToViewportPoint, methods.WorldToScreenPoint = saved[1], saved[2]
		end
	end
	local list = {}
	-- the Altar gate's own parts near its prompt (the arch, the pad, the swirl), the guide, the player
	local gm = WU.lobby.Gates and WU.lobby.Gates.Altar and WU.lobby.Gates.Altar.Model
	for _, d in ipairs(gm and gm:GetDescendants() or {}) do
		if d:IsA("BasePart") and d.Transparency < 0.9 and max(d.Size.X, d.Size.Y, d.Size.Z) <= 16 then
			list[#list + 1] = { d }
		end
	end
	local fx = workspace:FindFirstChild("ClientFx")
	local wg = fx and fx:FindFirstChild("TutorialGuide")
	local dots, voxels = 0, 0
	for _, d in ipairs(wg and wg:GetDescendants() or {}) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			list[#list + 1] = { d }
			if d.Parent and d.Parent.Name == "Dots" then
				dots = dots + 1
			else
				voxels = voxels + 1
			end
		end
	end
	for _, d in ipairs(LocalPlayer.Character and LocalPlayer.Character:GetChildren() or {}) do
		if d:IsA("BasePart") and WU.BODY[d.Name] then
			list[#list + 1] = { d, WU.BODY[d.Name] }
		end
	end
	local drawn = WU.sketch(screen, cam, list)
	-- (look review r1, M5) the gate's own hanging board (GateTag) where it projects, when the camera is within its
	-- MaxDistance, behind the guide's sign: the guide and the place board seen together
	local gp = WU.gatePart()
	local gateModel = gp and gp:FindFirstAncestorWhichIsA("Model")
	local gateTag = gateModel and gateModel:FindFirstChild("GateTag", true)
	if gateTag and gateTag.Enabled ~= false then
		local ad = gateTag.Adornee or gateTag.Parent
		local at = ad and ad:IsA("BasePart") and (ad.Position + gateTag.StudsOffsetWorldSpace)
		local dist = at and (cam.Position - at).Magnitude
		local x, y, w, h = WU.billboardRect(cam, gateTag)
		if x and dist and dist <= gateTag.MaxDistance then
			WU.cell(screen, gateTag, x, y, "GateTag").ZIndex = 4990
			note(fmt("worldui:guide the gate's board at %.0f,%.0f (%dx%d px, %.0f studs from the camera)", x, y, w, h, dist))
		else
			note(fmt("worldui:guide the gate's board is out of range (%s studs, MaxDistance %d)", dist and fmt("%.0f", dist) or "?", gateTag.MaxDistance))
		end
	elseif gateTag then
		note("worldui:guide the gate's board is off while the guide stands over the gate (look review fin0, MJ2)")
	end
	local sign = wg and wg:FindFirstChild("GuideSign", true)
	if sign and sign.Enabled ~= false then
		local x, y = WU.billboardRect(cam, sign)
		if x then
			WU.cell(screen, sign, x, y, "GuideSign").ZIndex = 5000
		end
	end
	if here and gatePrompt then
		-- at the gate: PromptController's plank ("Storm Altar / Enter") where its billboard projects (its CardLift included).
		-- (look review r1, M2: `card and WU.billboardRect(...)` kept only x, so the plank was drawn at y 0, under the top band,
		-- wherever it really projected)
		local card = req("client/Controllers/PromptController").CardOf(gatePrompt)
		local x, y, w, h = nil, nil, nil, nil
		if card then
			x, y, w, h = WU.billboardRect(cam, card)
		end
		if x then
			WU.cell(screen, card, x, y, "PromptCard").ZIndex = 5001
			-- (the owner's portrait pick of 2026-11-24: a portrait chip steps aside while a shown plank stands on its spot) the
			-- billboard goes off only after the scene's last frame (WU.afterDump), so the guide reads it shown on that frame as
			-- the game does: turned off before it, a chip that stepped aside for the plank came back for the dump
			local before = WU.afterDump
			WU.afterDump = function()
				if before then
					before()
				end
				card.Enabled = false
			end
			note(fmt("worldui:guidehere the gate's plank at %.0f,%.0f (%dx%d px, lifted %.1f studs)", x, y, w, h, card.StudsOffsetWorldSpace.Y))
		else
			note("worldui:guidehere no plank for the gate's prompt")
		end
	end
	local chipGui = LocalPlayer.PlayerGui:FindFirstChild("NimbusGuide")
	local chip = chipGui and chipGui:FindFirstChild("Chip", true)
	if chip then
		note(fmt("worldui:guide the chip at %.0f,%.0f (%dx%d px, under the top inset)", chip.AbsolutePosition.X, chip.AbsolutePosition.Y, chip.AbsoluteSize.X, chip.AbsoluteSize.Y))
	end
	local names = { walk = "guide", near = "guidenear", tilt = "guidetilt", ahead = "guideahead" }
	WU.caption(screen, here and "worldui:guidehere (parts sketched)" or ("worldui:" .. (names[mode] or "guideahead") .. " (parts sketched)"), 24, 66)
	note(fmt("worldui:guide %s %.0f studs from the gate: %d boxes drawn (%d arrow / sign parts, %d dots)", tostring(mode),
		Vector3.new(gate.Position.X - rp.X, 0, gate.Position.Z - rp.Z).Magnitude, drawn, voxels, dots))
end

-- (look review r1, M5) the place boards the guide leads to: every lobby gate's hanging board (WorldStyle.BuildTag:
-- GateTag) at its fitted on-screen size, three more built by it with the longest lines the Ring, the Dungeon and a party
-- gate carry (wrapped at the board's widest line), and the return ring's 'To the Plaza' tag (the Part fallback, forced:
-- portal_ring reads "missing" for this scene). The Altar poster has its own scene (worldui:poster). (look review fin0:
-- on a phone the lobby boards fill the screen and the rest flowed off it) worldui:places2 = the three long-line boards and
-- the 'To the Plaza' tag alone, so a phone shows them too
function WU.places(screen, extrasOnly)
	NK.hideGame()
	local ML = req("shared/MeshLibrary", true)
	local status = ML and ML.Status
	if type(status) == "function" then
		ML.Status = function(key)
			if key == "portal_ring" then
				return "missing"
			end
			return status(key)
		end
	end
	WU.serverWorld()
	if type(status) == "function" then
		ML.Status = status
	end
	advance(0.3) -- the client fits the boards (WorldTag.WatchFit)
	local vp = Mock.Viewport
	local place = WU.flow(24, 96)
	local lobby = workspace:FindFirstChild("NimbusLobby")
	local shown = 0
	for _, d in ipairs((lobby and not extrasOnly) and lobby:GetDescendants() or {}) do
		if d:IsA("BillboardGui") and d.Name == "GateTag" then
			local w, h = canvasOf(d)
			local plate = d:FindFirstChild("Plate")
			local title = plate and plate:FindFirstChild("Title")
			local rs = plate and plate:FindFirstChild("ReadScale")
			local cap = fmt("%s (%dx%d px, x%.2f)", title and title.Text or "?", w, h, rs and rs.Scale or 1)
			local x, y = place(w, h, cap)
			WU.caption(screen, cap, x, y - 26)
			WU.cell(screen, d, x, y)
			shown = shown + 1
		end
	end
	-- the boards the render's lobby does not build (ArenaBuilder's Ring, DungeonBuilder's gate) with their longest lines, and
	-- a party gate as PortalService shows it in a countdown (the stars leading the info line, the pill tinted gold)
	local WS, WT, PI = req("shared/WorldStyle"), req("shared/WorldTag"), req("shared/PixelIcon")
	local Sign = req("shared/Theme").Sign
	local context = Mock.Context
	Mock.Context = "server"
	local extra = make("Part", { Name = "PlacesAnchor", Anchored = true, Size = Vector3.new(1, 1, 1), Position = Vector3.new(0, 500, 0) }, workspace)
	local made = {}
	pcall(function()
		made[#made + 1] = WS.BuildTag(extra, 0, { Title = "Champion Ring", Info = "Beat the champion, meet a stronger one", Pill = "Best in this server: Alexandrovic - Round 123" }, Sign.Gold)
		made[#made + 1] = WS.BuildTag(extra, 0, { Title = "The Dungeon", Info = "Rooms, waves and a boss. Solo or up to 3 friends", Pill = "Floors cleared here: Maximilianus99 - 12, Alexandrovich_X - 9" }, Sign.Violet)
		local party = WS.BuildTag(extra, 0, { Title = "Sky Obby", Info = "Hard - 2/4 players", Pill = "Step in to play" }, Sign.Sky)
		PI.Lead(party.Plate.Info, "star", { Count = 3, Of = 3, Colour = Sign.GoldLip }) -- (PortalService: Count = Of = stars, Sign.GoldLip since fin0)
		WT.Tint(party.Plate.Pill, Sign.Gold)
		party.Plate.Pill.Label.Text = "Starting in 5"
		made[#made + 1] = party
	end)
	Mock.Context = context
	advance(0.3)
	for i, d in ipairs(made) do
		local w, h = canvasOf(d)
		local rs = d.Plate:FindFirstChild("ReadScale")
		local cap = fmt("%s (%dx%d px, x%.2f)", ({ "Ring, its longest pill", "Dungeon, its floors board", "a party gate, counting down" })[i], w, h, rs and rs.Scale or 1)
		local x, y = place(w, h, cap)
		WU.caption(screen, cap, x, y - 26)
		WU.cell(screen, d, (x + w > Mock.Viewport.X - 12) and max(12, floor((Mock.Viewport.X - w) / 2)) or x, y)
		shown = shown + 1
	end
	local plaza = nil
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BillboardGui") and d.Name == "PlazaSign" then
			plaza = d
		end
	end
	if plaza then
		local w, h = canvasOf(plaza)
		local cap = fmt("To the Plaza (Part fallback, %dx%d px)", w, h)
		local x, y = place(w, h, cap)
		WU.caption(screen, cap, x, y - 26)
		WU.cell(screen, plaza, x, y)
	else
		note("worldui:places no Part-fallback PlazaSign")
	end
	note(fmt("worldui:places %d gate boards, plaza tag %s", shown, plaza and "yes" or "no"))
end

-- the Altar gate's poster (StormAltar PosterGui, 50 px per stud) as seen from 20 and 10 studs and its canvas fitted
function WU.poster(screen)
	NK.hideGame()
	WU.serverWorld()
	local vp = Mock.Viewport
	local place = WU.flow(24, 96)
	local poster = nil
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("SurfaceGui") and d.Name == "PosterGui" then
			poster = d
		end
	end
	if poster then
		local part = poster.Adornee or poster.Parent
		local pps = poster.PixelsPerStud
		local W, H = 600, 320
		if part and part:IsA("BasePart") then
			W, H = floor(part.Size.X * pps + 0.5), floor(part.Size.Y * pps + 0.5)
		end
		for _, view in ipairs({ { onScreenScale(poster, 20), "Altar poster from 20 studs" }, { onScreenScale(poster, 10), "from 10 studs" },
			{ min(1, (vp.X - 48) / W, (vp.Y - 200) / H / 2), "the canvas" } }) do
			local s = view[1]
			local cap = fmt("%s (x%.2f, %dx%d px)", view[2], s, floor(W * s + 0.5), floor(H * s + 0.5))
			local x, y = place(W * s, H * s, cap)
			WU.caption(screen, cap, x, y - 26)
			local cell = make("Frame", { Name = "Poster", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(W * s, H * s) }, screen)
			mirrorInto(cell, poster)
			if math.abs(s - 1) > 1e-3 then
				deepScale(cell, s)
			end
		end
	else
		note("worldui:poster no PosterGui")
	end
end

-- (kit B lane A, the owner's "home gui's havent changed") the lobby's own signs on the stone kit, built by LobbyBuilder /
-- SpotService as the server builds them. worldui:lobby = the pixel tags 1:1: a free home's nameplate and two owned ones (the
-- silhouette well, a long name with the Prestige line), the podium tag (SpotService's buildTag + paintTag) for a Common and
-- a Secret pet, the four machine tags, SKY TROVE, the Join sign, the garden name tags and a 'No. 7' face (1:1);
-- worldui:lobbyboards = the welcome arch, HOW TO PLAY, CLOUD SHOP and WINGED PETS boards, each canvas fitted
function WU.surfaceCanvas(face)
	local W, H = face.CanvasSize.X, face.CanvasSize.Y
	local part = face.Adornee or face.Parent
	if face.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud and part and part:IsA("BasePart") then
		local n, s, pps = face.Face, part.Size, face.PixelsPerStud
		local a, b = s.X, s.Y
		if n == Enum.NormalId.Left or n == Enum.NormalId.Right then
			a = s.Z
		elseif n == Enum.NormalId.Top or n == Enum.NormalId.Bottom then
			b = s.Z
		end
		W, H = floor(a * pps + 0.5), floor(b * pps + 0.5)
	end
	return W, H
end

function WU.faceCell(screen, face, x, y, s, name)
	local W, H = WU.surfaceCanvas(face)
	local cell = make("Frame", { Name = name or "Face", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(W * s, H * s) }, screen)
	mirrorInto(cell, face)
	if math.abs(s - 1) > 1e-3 then
		deepScale(cell, s)
	end
	return cell
end

-- (playtest 2026-11-28 C4, pt-a) the three world signs that named a key, as this device reads them: a free gate's
-- nameplate (LobbyBuilder's, with SpotService's free lines), the FREE HOME board (HomeBuilder.PreparePlot) and the Food
-- Machine's sign (HomeBuilder's Kitchen level 1). (held-calls TOUCHWORDS) they name no key and no tap any more ("Claim
-- it at the gate", "Berries -> XP"): one text on every device, nothing marked, nothing resized
function WU.deviceSigns(screen)
	NK.hideGame()
	local lobby = WU.serverWorld()
	local place = WU.flow(24, 96)
	local context = Mock.Context
	Mock.Context = "server"
	local spot = type(lobby.Spots) == "table" and lobby.Spots[1] or nil
	local board, machine = nil, nil
	local okBuild, why = pcall(function()
		if spot and spot.SubLabel then
			spot.NameLabel.Text, spot.SubLabel.Text = "Free home", "Claim it at the gate"
		end
		local HB, TC = req("server/Services/HomeBuilder", true), req("shared/TycoonCatalog", true)
		if HB and TC then
			local folder = make("Folder", { Name = "Spot_86" }, workspace)
			local cf = CFrame.new(-4000, 300, -4400)
			HB.PreparePlot({ Index = 86, PlotCFrame = cf, PlotSize = TC.PlotSize, Center = cf.Position, Folder = folder })
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("SurfaceGui") and d.Name == "ClaimGui" then
					board = d
				end
			end
			local m = HB.BuildStationModel("Kitchen", 1)
			if m then
				m.Parent = workspace
				machine = m:FindFirstChild("MachineSign", true)
			end
		end
	end)
	Mock.Context = context
	if not okBuild then
		note("worldui:devicesigns " .. tostring(why))
	end
	-- (C4 review 3) the nameplate as a client has it: a copy of the one the server laid out (LobbyBuilder's layout
	-- listener stays on the server)
	local nameplate = nil
	if spot and spot.Nameplate then
		local anchor = make("Part", { Name = "PtaNameplateAnchor", Anchored = true, Position = Vector3.new(-4000, 300, -4600) }, workspace)
		nameplate = spot.Nameplate:Clone()
		nameplate.Adornee = anchor
		nameplate.Parent = anchor
	end
	advance(0.3)
	if nameplate then
		local w, h = canvasOf(nameplate)
		local cap = fmt("free gate nameplate (%dx%d px)", w, h)
		local x, y = place(w, h, cap)
		WU.caption(screen, cap, x, y - 26)
		-- (centred on a screen narrower than the canvas, as a gate straight ahead shows it: its plate's edges against the
		-- screen's sides; (held-calls) on a wider screen in its own place, the next sign's cell beside it)
		WU.cell(screen, nameplate, (Mock.Viewport.X < w + 48) and math.floor((Mock.Viewport.X - w) / 2) or x, y)
	end
	if machine then
		local w, h = canvasOf(machine)
		local cap = fmt("Food Machine sign (%dx%d px)", w, h)
		local x, y = place(w, h, cap)
		WU.caption(screen, cap, x, y - 26)
		WU.cell(screen, machine, x, y)
	end
	if board then
		local W, H = WU.surfaceCanvas(board)
		local cap = fmt("FREE HOME board (%dx%d canvas)", W, H)
		local x, y = place(W, H, cap)
		WU.caption(screen, cap, x, y - 26)
		-- (held-calls) centred on a screen narrower than the canvas, as the nameplate: its canvas whole on the sheet
		WU.faceCell(screen, board, (Mock.Viewport.X < W + 48) and math.floor((Mock.Viewport.X - W) / 2) or x, y, 1, "ClaimGui")
	end
end

function WU.lobbySigns(screen, boards)
	NK.hideGame()
	local lobby = WU.serverWorld()
	advance(0.3)
	local place = WU.flow(24, 96)
	local root = workspace:FindFirstChild("NimbusLobby")
	local shown = 0
	local function show(gui, cap)
		local w, h = canvasOf(gui)
		cap = fmt("%s (%dx%d px)", cap, w, h)
		local x, y = place(w, h, cap)
		WU.caption(screen, cap, x, y - 26)
		WU.cell(screen, gui, x, y)
		shown = shown + 1
	end
	if boards then
		local vp = Mock.Viewport
		local faces = {}
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("SurfaceGui") and d.Face == Enum.NormalId.Front and d.Parent then
				local p = d.Parent
				local key = (p.Name == "Face" and p.Parent) and p.Parent.Name or p.Name
				if (key == "WelcomeSign" or key == "HowToBoard" or key == "ShopSign" or key == "RarityBoard") and not faces[key] then
					faces[key] = d
				end
			end
		end
		local order = { { "WelcomeSign", "the welcome arch" }, { "HowToBoard", "HOW TO PLAY" }, { "ShopSign", "CLOUD SHOP" }, { "RarityBoard", "WINGED PETS" } }
		local x, y, rowH = 24, 96, 0
		for _, o in ipairs(order) do
			local face = faces[o[1]]
			if face then
				local W, H = WU.surfaceCanvas(face)
				local s = min(1, (vp.X - 48) / W, (vp.Y - 140) / H, 0.62)
				local w, h = W * s, H * s
				if x > 24 and x + w > vp.X - 12 then
					x, y, rowH = 24, y + rowH + 46, 0
				end
				local cap = fmt("%s (%dx%d canvas, x%.2f)", o[2], W, H, s)
				WU.caption(screen, cap, x, y - 26)
				WU.faceCell(screen, face, x, y, s, o[1])
				rowH = max(rowH, h)
				x = x + max(w, utf8len(cap) * 9 + 12) + 30
				shown = shown + 1
			else
				note("worldui:lobbyboards no " .. o[1])
			end
		end
		note(fmt("worldui:lobbyboards %d boards", shown))
		return
	end
	-- the nameplates: spot 1 free; spot 2 owned (the silhouette); spot 3 a long name with the Prestige line
	local spots = type(lobby.Spots) == "table" and lobby.Spots or {}
	local function well(spot, mode)
		local disc = spot.Nameplate and spot.Nameplate:FindFirstChild("Avatar", true)
		if disc then
			disc.BackgroundColor3 = disc:GetAttribute(mode == "Free" and "FreeColor" or "OwnedColor") or disc.BackgroundColor3
			disc.FreeIcon.Visible = mode == "Free"
			disc.Silhouette.Visible = mode == "Owned"
		end
	end
	local looks = { { "Free home", "Claim it at the gate", "Free" }, { "Mia", "Home Level 3", "Owned" }, { "Alexandrovich_X", "Home Level 12 \226\128\162 2 stars", "Owned" } }
	-- [hc-windows] (held-calls I12) the cards as a client draws them: LobbyFxController's pass fits every home's name card
	-- (x0.8 on a phone: its gui 368x88 and a ReadScale on its plate; the base 460x110 elsewhere)
	local LF = req("client/Controllers/LobbyFxController", true)
	if LF and type(LF.Step) == "function" then
		LF.Step((LF.K and LF.K.REFRESH or 0.5) + 0.01)
	end
	for i, look in ipairs(looks) do
		local spot = spots[i]
		if spot and spot.Nameplate then
			spot.NameLabel.Text, spot.SubLabel.Text = look[1], look[2]
			well(spot, look[3])
			show(spot.Nameplate, fmt("home nameplate #%d, %s", i, look[3] == "Free" and "free" or "owned"))
		end
	end
	-- the podium tag, as SpotService builds and paints it
	local SS = req("server/Services/SpotService", true)
	local PC = req("shared/PetCatalog", true)
	if SS and SS._Tag and spots[1] then
		local context = Mock.Context
		Mock.Context = "server"
		for _, rarity in ipairs({ "Common", "Secret" }) do
			local def = nil
			for _, p in ipairs(PC and PC.Pets or {}) do
				if not def and p.Rarity == rarity then
					def = p
				end
			end
			local ok, tag = pcall(SS._Tag.Build, { PodiumCFrame = spots[1].PodiumCFrame, Folder = workspace })
			if ok and tag and def then
				SS._Tag.Paint(tag, def, def.Id)
				advance(0.05)
				show(tag.Gui, "podium tag, " .. rarity)
			else
				note("worldui:lobby podium tag: " .. tostring(tag))
			end
		end
		Mock.Context = context
	end
	for _, name in ipairs({ "PriceBillboard", "TroveBillboard", "JoinBillboard", "NameTag" }) do
		for _, d in ipairs(root and root:GetDescendants() or {}) do
			if d:IsA("BillboardGui") and d.Name == name then
				local first = d:FindFirstChildWhichIsA("TextLabel", true)
				show(d, name .. (first and (" '" .. first.Text .. "'") or ""))
			end
		end
	end
	local sign = spots[7] and spots[7].Folder and spots[7].Folder:FindFirstChild("NumberSign", true)
	local face = sign and sign:FindFirstChildOfClass("SurfaceGui")
	if face then
		local W, H = WU.surfaceCanvas(face)
		-- 1:1 (deepScale past 100 px text adds a UIScale that grows the label's box: a x2 mirror drew it off-centre)
		local cap = fmt("'No. 7' gate sign face (%dx%d canvas, 1:1)", W, H)
		local x, y = place(W, H, cap)
		WU.caption(screen, cap, x, y - 26)
		WU.faceCell(screen, face, x, y, 1, "NumberSign")
		shown = shown + 1
	end
	note(fmt("worldui:lobby %d signs", shown))
end

scenario("worldui", function(piece)
	piece = tostring(piece or "")
	if piece == "" then
		piece = "npc"
	end
	local undo = WU.realMeasure(req("shared/Theme"))
	local guide = { guide = "walk", guideahead = "ahead", guidehere = "here", guidenear = "near", guidetilt = "tilt" }
	local screen = WU.screen(guide[piece] and -1 or 0)
	if piece == "npc" then
		WU.npc(screen)
	elseif piece == "prompt" then
		WU.prompt(screen)
	elseif piece == "altar" then
		WU.altar(screen)
	elseif piece == "gates" then
		WU.gates(screen)
	elseif piece == "hits" then
		WU.hits(screen)
	elseif piece == "places" or piece == "places2" then
		WU.places(screen, piece == "places2")
	elseif piece == "poster" then
		WU.poster(screen)
	elseif piece == "lobby" or piece == "lobbyboards" then
		WU.lobbySigns(screen, piece == "lobbyboards")
	elseif piece == "devicesigns" then
		WU.deviceSigns(screen)
	elseif guide[piece] then
		WU.guide(screen, guide[piece])
	else
		undo()
		fail("usage: worldui[:npc|:prompt|:altar|:gates|:hits|:places|:places2|:poster|:lobby|:lobbyboards|:devicesigns|:guide|:guideahead|:guidenear|:guidetilt|:guidehere]")
	end
	screen.Parent = LocalPlayer:WaitForChild("PlayerGui")
	if guide[piece] and workspace.CurrentCamera then
		workspace.CurrentCamera.CFrame = WU.guideCam or workspace.CurrentCamera.CFrame
	end
	advance(0.1)
	if WU.afterDump then
		WU.afterDump()
		WU.afterDump = nil
	end
	undo()
end)
-- [kitb-p2-world] end

local function boot(width, height, touch, keepTitle)
	Config = req("shared/Config")
	local okMetrics, why = installMetrics()
	if not okMetrics then
		note("text metrics: " .. tostring(why))
	end
	ensureRemotes()
	if touch then
		UserInputService.TouchEnabled = true
		UserInputService.KeyboardEnabled = false
		UserInputService.MouseEnabled = false
	end
	Mock.SetViewport(width, height)
	LocalPlayer:SetAttribute(Config.Attr.Tokens, 1250)
	local main = Mock.GetPath(ROOTS["client"] .. "/Main")
	if not main or not main:IsA("LocalScript") then
		fail("client/Main.client.lua was not mounted")
	end
	-- Phase 5 (7.1, m13): the ReplicatedFirst LocalScripts (src/first: the loading screen) run before Main, like Roblox
	local firstFolder = ROOTS["first"] and Mock.GetPath(ROOTS["first"]) or nil
	if firstFolder then
		for _, inst in ipairs(firstFolder:GetDescendants()) do
			if inst:IsA("LocalScript") then
				Mock.RunScript(inst)
			end
		end
	end
	Mock.RunScript(main)
	advance(0.8)
	toClient("ProfileSync", snapshot())
	if keepTitle then
		advance(1.2)
	else
		advance(7.5) -- the title card slides in, stays four seconds and leaves
	end
	return okMetrics
end

----------------------------------------------------------------------
-- main
----------------------------------------------------------------------
local function summaryOf(data)
	local guis = {}
	for _, g in ipairs(data.guis) do
		guis[#guis + 1] = g.name .. (g.enabled and "" or " (disabled)")
	end
	return fmt("%d visible GuiObjects in %d ScreenGuis (%s); %d hidden subtrees", data.nodes, #data.guis, table.concat(guis, ", "), data.hidden)
end

local data
if ARGS.walk then
	-- the PlayerGui as it is now (tools/smoke_polish_guitool.lua); ARGS.gallery adds the widget gallery for the walk
	local gallery, probe = nil, nil
	if ARGS.gallery then
		gallery = buildGallery()
		if ARGS.probe then
			probe = probeMetrics(gallery)
		end
	end
	data = walk()
	data.scenario = "walk"
	data.probe = probe
	if gallery and not ARGS.keep then
		gallery:Destroy()
	end
else
	local spec = tostring(ARGS.scenario or "lobby")
	local fields = split(spec, ":")
	local name = (fields[1] or ""):lower()
	local width = tonumber(ARGS.width) or 1920
	local height = tonumber(ARGS.height) or 1080
	do
		-- (I1-I7, uploaded 2026-11-27) the shipped ids of the uploaded sheets, logo and boss heads drawn from their source
		-- PNGs (blender/textures/textures.json "png"), so a plain render of the Shop, title, loading screen or battle top
		-- card shows the pictures Roblox will. Both spellings of the URI are mapped: Config.Art's whole digits and a plain
		-- tostring (the mock's LuaJIT prints a 15-digit number as 1.2e+14). With --sheets the two sheets run on stub ids
		-- and with --fallback on Id 0 (below), so their shipped ids are left unmapped there.
		local ids = req("shared/TextureIds") or {}
		local ownSheets = not ARGS.sheets and not ARGS.fallback
		local uploaded = {
			icons_b = ownSheets and "build/upload_sheets/icons_b.png" or nil,
			machines_a = ownSheets and "build/upload_sheets/machines_a.png" or nil,
			nimbus_logo = "branding/nimbus_logo_L1_1024.png",
			boss_head_storm_titan = "branding/boss_heads/boss_head_storm_titan.png",
			boss_head_lava_golem = "branding/boss_heads/boss_head_lava_golem.png",
			boss_head_frost_wyrm = "branding/boss_heads/boss_head_frost_wyrm.png",
			boss_head_shadow_hydra = "branding/boss_heads/boss_head_shadow_hydra.png",
		}
		for key, png in pairs(uploaded) do
			local id = ids[key]
			if type(id) == "number" and id > 0 then
				LOCAL_IMAGES["rbxassetid://" .. fmt("%.0f", id)] = png
				LOCAL_IMAGES["rbxassetid://" .. tostring(id)] = png
			end
		end
	end
	if ARGS.sheets then
		-- (Pitch 2 items 9 B / 10 A, render_gui.py --sheets) preview the upload sheets from stub ids for this render only:
		-- Config ships the uploaded ids (I1 / I2), so a plain render draws the same PNGs; --sheets swaps in stub ids mapped
		-- to build/upload_sheets (a rebuilt sheet previews before it is uploaded again), each ImageLabel's rect cut (`rect`)
		local cfg = req("shared/Config")
		for _, s in ipairs({ { cfg.IconSheet, 9000000001, "build/upload_sheets/icons_b.png" }, { cfg.MachineSheet, 9000000002, "build/upload_sheets/machines_a.png" } }) do
			if type(s[1]) == "table" then
				s[1].Id = s[2]
				LOCAL_IMAGES["rbxassetid://" .. fmt("%.0f", s[2])] = s[3]
			end
		end
		note("sheets: the upload sheets drawn from build/upload_sheets (stub ids in place of the shipped ones)")
	elseif ARGS.fallback then
		-- (render_gui.py --fallback) both sheet ids forced to 0 for this render only: the 9 x 9 glyphs and the drawn
		-- machines, the look a place without the sheets falls back to
		local cfg = req("shared/Config")
		for _, s in ipairs({ cfg.IconSheet, cfg.MachineSheet }) do
			if type(s) == "table" then
				s.Id = 0
			end
		end
		note("fallback: Config.IconSheet.Id / MachineSheet.Id forced to 0 (the glyphs, the drawn machines)")
	end
	if name == "gallery" then
		-- the widget gallery alone (no game UI)
		local okMetrics, why = installMetrics()
		if not okMetrics then
			note("text metrics: " .. tostring(why))
		end
		Mock.SetViewport(width, height)
		buildGallery()
		advance(0.1)
		data = walk()
		data.metrics = okMetrics and "font" or "mock"
	elseif name == "signkit" then
		-- (kit B, U2) the SignKit / PixelIcon gallery alone (no game UI)
		local okMetrics, why = installMetrics()
		if not okMetrics then
			note("text metrics: " .. tostring(why))
		end
		Mock.SetViewport(width, height)
		buildSignKitGallery()
		advance(0.1)
		data = walk()
		data.metrics = okMetrics and "font" or "mock"
	elseif name == "pckeys" then
		-- (hc-pc) the shared piece of the PC round keys alone (no game UI)
		local okMetrics, why = installMetrics()
		if not okMetrics then
			note("text metrics: " .. tostring(why))
		end
		Mock.SetViewport(width, height)
		buildPcKeys()
		advance(0.1)
		data = walk()
		data.metrics = okMetrics and "font" or "mock"
	elseif name == "portal" then
		-- the world GUIs of one portal (no game HUD)
		local okMetrics = portalScene(fields[2], fields[3], fields[4], width, height)
		data = walk()
		data.metrics = okMetrics and "font" or "mock"
	elseif name == "homepads" then
		-- the world GUIs of a Phase 2 home (no game HUD)
		local okMetrics = homePadsScene(fields[2], width, height, fields[3], fields[4])
		data = walk()
		data.metrics = okMetrics and "font" or "mock"
	elseif name == "arenaboards" then
		-- the Battle Arena's world GUIs (no game HUD)
		local okMetrics = arenaBoardsScene(fields[2], width, height)
		data = walk()
		data.metrics = okMetrics and "font" or "mock"
	else
		local fn = SCENARIOS[name]
		if not fn then
			fail("unknown scenario '" .. spec .. "'. Known: gallery, portal, " .. table.concat(ORDER, ", "))
		end
		local metrics = boot(width, height, ARGS.touch == true, name == "title")
		fn(fields[2], fields[3], fields[4], fields[5])
		data = walk()
		data.metrics = metrics and "font" or "mock"
	end
	data.scenario = spec
end
data.notes = notes
data.player = LocalPlayer and LocalPlayer.Name or ""
if next(LOCAL_IMAGES) ~= nil then
	data.localImages = LOCAL_IMAGES -- (egg-cards: the stubbed ids' local PNGs, see LOCAL_IMAGES)
end

local json = toJson(data)
if ARGS.out and ARGS.out ~= "" then
	local fh, err = io.open(tostring(ARGS.out), "w")
	if not fh then
		fail("cannot write " .. tostring(ARGS.out) .. ": " .. tostring(err))
	end
	fh:write(json)
	fh:close()
end
return json, summaryOf(data), data
