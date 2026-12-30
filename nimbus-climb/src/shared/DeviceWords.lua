-- DeviceWords (shared; the client's display points, the loading screen and the server's world signs): playtest
-- 2026-11-28 finding C4. A phone was told "press E" (and Shift / Q / F) by the toasts, the tutorial card, the NPCs, the
-- world signs and the loading tips. The texts stay as they are written (the server, TutorialSteps, NpcDialog,
-- UpdateNotes, the sign builders); the screen that shows one passes it here first, so every device reads its own words,
-- and they follow the device the player is really using: a touch laptop that is tapped reads touch words, a pad picked
-- up mid-session reads pad words.
-- (held-calls TOUCHWORDS, the owner's pick B) the touch words are short: "press E" reads "tap" ("Tap at the gate to
-- claim this home!"), the ring / duel start toast drops its key list, "Tap an enemy to pick it, the arrows button dodges". The world
-- signs name no key and no tap any more ("Claim it at the gate", "Berries -> XP"), so no live sign is marked: Mark and
-- Watch stay here for a future sign that must name a key.
--   DeviceWords.Device() -> "touch" | "gamepad" | "keyboard"   the device of the newest input (UserInputService's
--                                        LastInputTypeChanged / GetLastInputType, when this screen has that device), else
--                                        touch-only, a gamepad and no keyboard, else the keyboard
--   DeviceWords.Prompt(cap, device) -> string   the words for using a world prompt: "tap" / "press X" / "press E"
--                                        (cap = true starts them with a capital; CloudUI.PromptWords is this)
--   DeviceWords.Text(text, device) -> text, keyboardOnly   "press E" / "Press E" in this device's words, the known
--                                        keyboard phrases in touch words (TOUCH); keyboardOnly = true when the text still
--                                        names a keyboard key on a screen without one (a caller may skip it: a loading tip)
--   DeviceWords.Changed(fn) -> { Disconnect }   (client) fn(device) whenever Device() changes
--   DeviceWords.Mark(label, source)     (server) a world sign's label that names a key: the attribute DeviceText (its
--                                        keyboard words; `source`, else its text) and the tag DeviceWords.Tag
--   DeviceWords.Watch()                 (client, once; PromptController.Init) every marked label shows its words in this
--                                        device's words while its text is the marked one, follows a change of device, and
--                                        fits: a pixel tag's boxes sized in px grow by the longer words (the sign stays as
--                                        built on a keyboard), no wider than the screen less SCREEN_PAD a side (past that its
--                                        words step down, never under MIN_PX; fitted again when the screen turns), a fixed
--                                        board's text steps down to fit (never under MIN_PX); a label that leaves the game is
--                                        put back as built and forgotten
--   DeviceWords._Watched() -> n         (client; the smoke tests) the marked labels Watch holds a state for
-- Requires nothing (the services, read when called). Plain Lua 5.1-compatible syntax only.

local DeviceWords = {}

DeviceWords.Tag = "NC_DeviceWords"
DeviceWords.Attr = "DeviceText"
local MIN_PX = 14 -- a fixed board's text never steps under this (the readability floor of a small screen)
local FIT_PAD = 12 -- px a fixed board keeps clear each side of words it steps down
-- (C4 review 3) screen px a grown pixel tag keeps clear of each side of the screen: past that it grows no more and its
-- words step down instead (never under MIN_PX). A free gate's nameplate grew from 293 to 349 px (the renderer's fonts;
-- 359 in the smoke mock) on a 360 px phone, its wood edges 5 px from the screen's sides
local SCREEN_PAD = 12

-- the keyboard phrases written in the game's texts and the words a touch screen reads instead (found plainly, in order).
-- (C4) NpcDialog's Sparky Fox lines, BattleService's duel / ring start toasts, the v6 update note; the touch words name
-- the buttons a phone shows by their picture (hc-hud3: its round keys carry no words). (held-calls TOUCHWORDS) The duel / ring start
-- toast drops its key list on a phone (the buttons are labelled on screen; the pair takes the space before it, so
-- "Champion Ring, round 1: Obsidian Phoenix!" ends cleanly), and the lines that read wrong with a bare "tap" ("walk to
-- one and tap", "Walk in and tap there!", "and tap.", "tap at it") name what to tap: DungeonService's chest refusal,
-- NpcDialog's home line and TutorialSteps' home step (the gate's prompt reads "Claim Home"), PetCareService's two
-- renamed-station toasts
local TOUCH = {
	{ "Hold Shift to run (the lightning button on phones; Ctrl in a battle)", "Tap the lightning button to run" },
	{ "Press Q to dash (the arrows button on phones)", "Tap the arrows button to dash" },
	{ "F = SWITCH TARGET, E = ELEMENT, Q = SPECIAL, Shift = DASH, 1 or 2 = a helper, hold it to SWAP!",
		"Tap an enemy to pick it. The gold button is your attack: hold it when it says HOLD! Tap a helper, hold it to SWAP!" },
	{ " F = target, E = element, Q = special, Shift = dash", "" },
	{ "F picks who, and Shift makes your pet dash", "Tap an enemy to pick it, the arrows button dodges" },
	{ "walk to one and press E", "walk to one and tap it" },
	{ "Walk in and press E there!", "Walk in and tap Claim Home!" },
	{ "Walk up to a free gate and press E.", "Walk up to a free gate and tap Claim Home." },
	{ "press E at it to", "tap it to" },
}
DeviceWords.Touch = TOUCH

-- the device an input type belongs to, when this screen has that device (a touch laptop has both); nil for the rest
-- (Focus, TextInput, None, the sensors: they say nothing about the device in the player's hands)
local function inputDevice(uis, inputType)
	local name = typeof(inputType) == "EnumItem" and inputType.Name or ""
	if name == "Touch" then
		return uis.TouchEnabled and "touch" or nil
	elseif string.sub(name, 1, 7) == "Gamepad" then
		return uis.GamepadEnabled and "gamepad" or nil
	elseif name == "Keyboard" then
		return uis.KeyboardEnabled and "keyboard" or nil
	elseif string.sub(name, 1, 5) == "Mouse" then
		return uis.MouseEnabled and "keyboard" or nil
	end
	return nil
end

local function valid(uis, device)
	if device == "touch" then
		return uis.TouchEnabled == true
	elseif device == "gamepad" then
		return uis.GamepadEnabled == true
	elseif device == "keyboard" then
		return uis.KeyboardEnabled == true or uis.MouseEnabled == true
	end
	return false
end

-- the client's input watch: the device of the newest input (LastInputTypeChanged), and the Changed callbacks
local seen = nil
local listening = false
local callbacks = {}
local lastDevice = nil

local function notify()
	local now = DeviceWords.Device()
	if now == lastDevice then
		return
	end
	lastDevice = now
	for _, fn in ipairs(callbacks) do
		local ok, err = pcall(fn, now)
		if not ok then
			warn("[DeviceWords] " .. tostring(err))
		end
	end
end

local function listen()
	if listening then
		return
	end
	listening = true
	pcall(function()
		if not game:GetService("RunService"):IsClient() then
			return
		end
		local uis = game:GetService("UserInputService")
		uis.LastInputTypeChanged:Connect(function(inputType)
			local device = inputDevice(uis, inputType)
			if device then
				seen = device
			end
			notify()
		end)
	end)
end

function DeviceWords.Device()
	listen()
	local device = nil
	pcall(function()
		local uis = game:GetService("UserInputService")
		if seen and valid(uis, seen) then
			device = seen
		else
			device = inputDevice(uis, uis:GetLastInputType())
		end
		if not device then
			if uis.TouchEnabled and not uis.KeyboardEnabled then
				device = "touch"
			elseif uis.GamepadEnabled and not uis.KeyboardEnabled then
				device = "gamepad"
			end
		end
	end)
	return device or "keyboard"
end

function DeviceWords.Changed(fn)
	listen()
	if lastDevice == nil then
		lastDevice = DeviceWords.Device()
	end
	callbacks[#callbacks + 1] = fn
	return {
		Disconnect = function()
			for i = #callbacks, 1, -1 do
				if callbacks[i] == fn then
					table.remove(callbacks, i)
				end
			end
		end,
	}
end

function DeviceWords.Prompt(cap, device)
	device = device or DeviceWords.Device()
	local words = "press E"
	if device == "touch" then
		words = "tap" -- (held-calls TOUCHWORDS) was "tap the button": the prompt card names the button itself
	elseif device == "gamepad" then
		words = "press X"
	end
	if cap then
		return words:sub(1, 1):upper() .. words:sub(2)
	end
	return words
end

local function replacePlain(text, from, to)
	local out, init = {}, 1
	while true do
		local s, e = string.find(text, from, init, true)
		if not s then
			break
		end
		out[#out + 1] = string.sub(text, init, s - 1)
		out[#out + 1] = to
		init = e + 1
	end
	if init == 1 then
		return text
	end
	out[#out + 1] = string.sub(text, init)
	return table.concat(out)
end

-- a keyboard key named as a word: Shift, Ctrl, or a lone Q / F (E only as "E =": "press E" is swapped above)
local function namesKey(text)
	return string.find(text, "%f[%w]Shift%f[%W]") ~= nil or string.find(text, "%f[%w]Ctrl%f[%W]") ~= nil
		or string.find(text, "%f[%w][QF]%f[%W]") ~= nil or string.find(text, "%f[%w]E =") ~= nil
end

function DeviceWords.Text(text, device)
	if type(text) ~= "string" or text == "" then
		return text, false
	end
	device = device or DeviceWords.Device()
	if device == "keyboard" then
		return text, false
	end
	if device == "touch" then
		for _, pair in ipairs(TOUCH) do
			text = replacePlain(text, pair[1], pair[2])
		end
	end
	text = string.gsub(text, "%f[%w]Press E%f[%W]", DeviceWords.Prompt(true, device))
	text = string.gsub(text, "%f[%w]press E%f[%W]", DeviceWords.Prompt(false, device))
	return text, namesKey(text)
end

----------------------------------------------------------------------
-- world signs (server: Mark; client: Watch)
----------------------------------------------------------------------
function DeviceWords.Mark(label, source)
	if typeof(label) ~= "Instance" or not label:IsA("TextLabel") then
		return
	end
	label:SetAttribute(DeviceWords.Attr, type(source) == "string" and source or label.Text)
	game:GetService("CollectionService"):AddTag(label, DeviceWords.Tag)
end

-- label -> { shown, device, base, sizes = { [obj] = rec }, textSize, conns }. (C4 review) Nothing in a state points back
-- at its label (weak keys are no ephemerons in Luau: a state holding its own key was never collected), and a label that
-- leaves the game (streamed out, a Food Machine sign rebuilt) is dropped at once (forget), its connections with it
local states = setmetatable({}, { __mode = "k" })
local watching = false

-- puts back what a fit changed, where nothing changed it since (a server layout after a new line stands as written)
local function unfit(label, st)
	for obj, rec in pairs(st.sizes or {}) do
		if obj.Parent and obj.Size == rec.set then
			obj.Size = rec.orig
		end
	end
	if st.textSize and label.TextSize == st.textSize.set then
		label.TextSize = st.textSize.orig
	end
	st.sizes, st.textSize, st.base, st.scale = nil, nil, nil, nil
end

-- grows obj (a GuiObject or a BillboardGui sized in px) to its first size + d screen px
local function grow(st, obj, d)
	local rec = st.sizes[obj]
	if not rec then
		local s = obj.Size
		if s.X.Offset <= 0 or obj.AbsoluteSize.X <= 0 then
			return
		end
		rec = { orig = s, ratio = obj.AbsoluteSize.X / s.X.Offset }
		st.sizes[obj] = rec
	end
	local s = rec.orig
	rec.set = UDim2.new(s.X.Scale, s.X.Offset + math.ceil(d / rec.ratio - 1e-6), s.Y.Scale, s.Y.Offset)
	if obj.Size ~= rec.set then
		obj.Size = rec.set
	end
end

-- (held-calls I12) a px-sized label's screen px per own px (every UIScale above it: a home's name card takes x0.8 on a
-- phone through a ReadScale on its plate); nil for a label sized by scale or not laid out yet
local function scaleOf(label)
	local s = label.Size
	if s.X.Scale == 0 and s.X.Offset > 0 and label.AbsoluteSize.X > 0 then
		return label.AbsoluteSize.X / s.X.Offset
	end
	return nil
end

-- (held-calls I12) true when the scale above the label moved since its fit: the screen px the fit kept are stale
local function scaleMoved(label, st)
	local now = st.scale and scaleOf(label)
	return now ~= nil and math.abs(now - st.scale) > 0.005 * st.scale
end

-- (C4 review 3) the screen's width in px (a pixel tag's px), math.huge where there is no camera
local function screenWidth()
	local w = nil
	pcall(function()
		local cam = workspace.CurrentCamera
		w = cam and cam.ViewportSize.X
	end)
	return (type(w) == "number" and w > 0) and w or math.huge
end

-- (C4 review 3) a pixel tag's words at `want` px (stepped down: the plate reached the screen's width), or put back to
-- `orig`. The words' width at the built size is kept from the first step, so a refit reads the same width every time
local function stepText(label, st, orig, want, full)
	if want < orig then
		st.textSize = st.textSize or { orig = orig, full = full }
		st.textSize.set = want
		if label.TextSize ~= want then
			label.TextSize = want
		end
	elseif st.textSize then
		if label.TextSize == st.textSize.set then
			label.TextSize = st.textSize.orig
		end
		st.textSize = nil
	end
end

-- the shown words wider than the label's box: on a pixel tag (BillboardGui) the label and every box above it sized in px
-- grow by the overflow (the plate keeps its padding; the gui only past its slack), elsewhere (a SurfaceGui board, a box
-- that cannot grow) the text steps down to fit with FIT_PAD clear each side, never under MIN_PX. Measured from the boxes
-- as built, so it is idempotent. (C4 review) Not before the label is laid out (AbsoluteSize 0: a sign just streamed in, or
-- a billboard past its MaxDistance): a base of 0 grew the plate by the whole line; Watch fits it once it has a size.
-- (C4 review 3) A pixel tag grows no wider than the screen less SCREEN_PAD a side; the rest of the overflow steps its
-- words down to the grown line (never under MIN_PX). Watch fits it again when the screen turns
local function fit(label, st)
	-- (held-calls I12) the boxes above scaled since the fit (a phone's x0.8 came or went): it starts again from the sign
	-- as built (nothing shown meanwhile, so a size signal fired by the undo fits nothing)
	if st.sizes and scaleMoved(label, st) then
		local shown = st.shown
		st.shown = nil
		unfit(label, st)
		st.shown = shown
	end
	if not st.sizes then
		if label.AbsoluteSize.X <= 0 then
			return
		end
		st.sizes = {}
		st.base = label.AbsoluteSize.X
		st.scale = scaleOf(label)
	end
	local size = label.TextSize
	local orig = st.textSize and st.textSize.orig or size
	local full = (st.textSize and st.textSize.full) or label.TextBounds.X * orig / math.max(1, size) -- the words' width at the built text size
	local need = full - (st.base or 0)
	if need <= 0.5 then
		return
	end
	local gui = label:FindFirstAncestorWhichIsA("LayerCollector")
	if gui and gui:IsA("BillboardGui") and gui.Size.X.Scale == 0 then
		local chain, cur = {}, label
		while cur and cur ~= gui do
			if cur:IsA("GuiObject") and cur.Size.X.Scale == 0 and cur.AutomaticSize == Enum.AutomaticSize.None then
				chain[#chain + 1] = cur
			end
			cur = cur.Parent
		end
		local top = chain[#chain]
		if top then
			-- the outermost box (the plate) as built, and the growth the screen leaves it
			local built = st.sizes[top]
			local topW = built and built.orig.X.Offset * built.ratio or top.AbsoluteSize.X
			local d = math.min(need, math.max(0, screenWidth() - 2 * SCREEN_PAD - topW))
			for _, obj in ipairs(chain) do
				grow(st, obj, d)
			end
			local topRec = st.sizes[top]
			if topRec then
				local gRec = st.sizes[gui]
				local guiW = gRec and gRec.orig.X.Offset * gRec.ratio or gui.AbsoluteSize.X
				local slack = guiW - topRec.orig.X.Offset * topRec.ratio
				if d > slack then
					grow(st, gui, d - slack)
				elseif gRec then
					grow(st, gui, 0)
				end
				local want = orig
				if need > d + 0.5 then
					want = math.max(MIN_PX, math.floor(orig * ((st.base or 0) + d) / full))
				end
				stepText(label, st, orig, want, full)
				return
			end
		end
	end
	-- (12 px a side kept clear, as the kit's cards pad their text: the words never touch a board's frame)
	local want = math.max(MIN_PX, math.floor(orig * ((st.base or 0) - 2 * FIT_PAD) / full))
	if want < orig then
		st.textSize = st.textSize or { orig = orig }
		st.textSize.set = want
		if label.TextSize ~= want then
			label.TextSize = want
		end
	end
end

local function apply(label)
	local src = label:GetAttribute(DeviceWords.Attr)
	local st = states[label]
	if type(src) ~= "string" or not st then
		return
	end
	local text = label.Text
	if text ~= src and text ~= st.shown then
		-- the server wrote another line (a claimed gate's owner): it stands as written
		st.shown, st.device = nil, nil
		unfit(label, st)
		return
	end
	local device = DeviceWords.Device()
	local want = DeviceWords.Text(src, device)
	if text == want and st.device == device then
		return
	end
	-- (C4 review) nothing shown while the old fit is undone: a size signal fired meanwhile (Watch's refit) fits nothing
	st.shown, st.device = nil, nil
	unfit(label, st)
	st.device, st.shown = device, want
	if text ~= want then
		label.Text = want
	end
	if want ~= src then
		fit(label, st)
	end
end

function DeviceWords.Watch()
	if watching then
		return
	end
	watching = true
	local CollectionService = game:GetService("CollectionService")
	local function hook(label)
		if typeof(label) ~= "Instance" or not label:IsA("TextLabel") or states[label] then
			return
		end
		local st = {}
		states[label] = st
		-- (a face that loads after the words were set, or (C4 review) a label laid out only now, measures again)
		local function refit()
			if st.shown and st.shown ~= label:GetAttribute(DeviceWords.Attr) and label.Text == st.shown then
				fit(label, st)
			end
		end
		st.conns = {
			label:GetPropertyChangedSignal("Text"):Connect(function()
				apply(label)
			end),
			label:GetAttributeChangedSignal(DeviceWords.Attr):Connect(function()
				apply(label)
			end),
			label:GetPropertyChangedSignal("TextBounds"):Connect(refit),
			label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				if not st.sizes then
					refit()
					return
				end
				-- (C4 review 2) the server laid the sign out again after its words were set (a gate freed: its line reaches
				-- the client first, then LobbyBuilder's sizes for "Press E at the gate" overwrite the grown plate): those
				-- sizes are the sign as built now, fitted again from them
				for obj, rec in pairs(st.sizes) do
					if rec.set and obj.Parent and obj.Size ~= rec.set then
						st.sizes, st.base = nil, nil
						refit()
						return
					end
				end
				-- (held-calls I12) the same sizes drawn at another scale (a phone's x0.8 on a home's name card): fitted again
				if scaleMoved(label, st) then
					refit()
				end
			end),
		}
		apply(label)
	end
	-- (C4 review) a label leaving the game: its state and connections go, and it is put back as built (its keyboard words,
	-- its sizes), so the same label streamed in again starts afresh (hook) instead of reading as a server-written line
	local function forget(label)
		local st = states[label]
		if not st then
			return
		end
		states[label] = nil
		for _, conn in ipairs(st.conns or {}) do
			conn:Disconnect()
		end
		unfit(label, st)
		local src = label:GetAttribute(DeviceWords.Attr)
		if st.shown and label.Text == st.shown and type(src) == "string" then
			label.Text = src
		end
	end
	-- (C4 review 3) the screen turned or resized: every grown tag is fitted to its new width (fit reads it from the boxes
	-- as built, so the plate grows back where there is room and its words go back to their size)
	local function refitAll()
		for label, st in pairs(states) do
			if st.sizes and st.shown and st.shown ~= label:GetAttribute(DeviceWords.Attr) and label.Text == st.shown then
				fit(label, st)
			end
		end
	end
	pcall(function()
		local camConn = nil
		local function watchCamera()
			if camConn then
				camConn:Disconnect()
				camConn = nil
			end
			local cam = workspace.CurrentCamera
			if cam then
				camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refitAll)
			end
		end
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
		watchCamera()
	end)
	CollectionService:GetInstanceAddedSignal(DeviceWords.Tag):Connect(hook)
	CollectionService:GetInstanceRemovedSignal(DeviceWords.Tag):Connect(forget)
	for _, label in ipairs(CollectionService:GetTagged(DeviceWords.Tag)) do
		hook(label)
	end
	DeviceWords.Changed(function()
		for _, label in ipairs(CollectionService:GetTagged(DeviceWords.Tag)) do
			apply(label)
		end
	end)
end

-- (C4 review; the smoke tests) how many marked labels Watch holds a state for: the ones in the game, none that left
function DeviceWords._Watched()
	local n = 0
	for _ in pairs(states) do
		n = n + 1
	end
	return n
end

return DeviceWords
