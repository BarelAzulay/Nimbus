-- NotifyController (client, v3): the game's side-of-screen voice. Nothing here is ever centred.
--
--   NotifyController.Init()
--   NotifyController.Toast(text, kind, duration) -> bool   (roll-look review round 1) a local toast exactly as the Notify
--                                    remote shows one (MenuController.Hint routes here while its NimbusMenu gui is off:
--                                    the egg stage's HUD hide)
--   NotifyController.SetHeld(who, on) (quick wins 2026-11-12, win 1) owner-keyed hold, like HudController.SetVitalsHidden:
--                                    while any owner holds (the main menu: "MainMenu", from Open until the PLAY fade
--                                    ends) every gameplay toast waits instead of showing (Notify remote and Toast alike).
--                                    Not held: "bad" (an error / a refusal), a Notify sent with opts.System (the
--                                    save-wait toasts) and "pull" (a chat line, posted at once). Identical held toasts
--                                    merge; up to HELD_MAX (16) distinct ones are kept, the oldest token / good one
--                                    dropped first and an opts.Keep one (the join welcome) last. When the last owner lets
--                                    go, the ones older than HELD_SECONDS (60) are dropped unless Keep, and the rest are
--                                    shown in the order sent, one every HELD_PACE (0.35 s) while the column has room.
--   NotifyController.IsHeld() -> bool  true while any owner holds
--
-- Remotes handled
--   Notify(text, kind, duration[, opts])  opts (optional table): System / Keep, see SetHeld above.
--                                 -> compact toast stack on the RIGHT edge, from the top (below the HUD currency
--                                    stack when that sits top-right on a short screen, and below the top-left
--                                    panel on a narrow one). Max 4, 250 design px wide, newest on top, slide in
--                                    from the right, `Toast` role font at the readable 18 px, a coloured accent
--                                    bar + icon by kind (info|good|bad|token). Identical toasts that are still
--                                    showing are merged into "text x2". A toast the column has no room for
--                                    (a short landscape phone fits one) waits and shows once room frees up.
--                                    Kind "pull" (lobby-shop spec 5.5, the server's Legendary+ hatch line
--                                    "<Name> hatched a <Rarity> <Pet>!") is a system chat line instead:
--                                    TextChatService.TextChannels.RBXSystem:DisplaySystemMessage, rich text
--                                    escaped, the rarity word in its Config.Rarities colour (Config.Eggs.ChatColors
--                                    overrides one: Secret's near-black is #B496FF on the dark chat, spec 16.5);
--                                    no channel (the legacy chat, not replicated yet) or an error -> a "good" toast.
--   MatchResult(result)           -> compact result card on the right edge (about 45% down): VICTORY!/DEFEAT in
--                                    the Title font with a gradient, difficulty + stars, time, tokens, bonus,
--                                    a small member list and a "Back to lobby in Ns" line. It closes when the
--                                    server clears MatchState (the player is back in the lobby), when the
--                                    player presses its X, or a few seconds after the countdown ends.
--                                    (U9-9 review) On a touch screen it stays clear of Roblox's jump button, the
--                                    touch RUN and the currency strip; the touch DASH lies wholly under it or wholly
--                                    clear (its taps pass through the card); where even the compact rows do not fit
--                                    (a 360 to 390 px tall landscape phone, a portrait phone above the centre band)
--                                    it is the mini card (no team, no difficulty line, 250 wide); the HUD's vitals
--                                    card steps aside under it.
--   MatchState(nil)               -> closes the result card.
--                                    (held-calls I2 cards) Play on: a won MatchResult with Lead puts a row in the card
--                                    (RS): the leader's [Play again][Try <next>] (the tap sends ObbyPick(level,
--                                    "Restart"); a same-level restart needs no unlock), a member's "The leader picks
--                                    what's next" (Q-I2-3), then MatchState Ended's Restart { Level, In } shows
--                                    [Leave][<Level> starts in N] for everyone (a member acks ObbyPick(level, "Stay")
--                                    once, within 0.7 s on screen; the X and Leave send LeaveMatch). The height ladder
--                                    takes the row (Full+A .. Micro+A, then Micro-B: the row in the Tokens row's slot).
--                                    No Lead: today's card byte for byte. A row over the touch RUN / DASH keys steps them
--                                    aside while it shows (MovementController.SetMobileHidden "ObbyResultRow").
--   DashFx(userId)                -> a cheap puff + trail on that player's character (own dashes are ignored,
--                                    MovementController already shows those).
--
-- kit B U9-9 (finding 15, the pitch's .toast; it was v5's neon pill): a toast is a kit B block like the HUD's currency
-- strips above it: the stone tile face, a 2 px wood edge, the darker stone lip along its bottom, square, no glow or
-- gradient; the kind's colour by role on a square chip in its left end (info sky + the bulb, good grass + the tick, bad red
-- + the x, token gold + the coin, with a pixel sparkle: a reward), the pixel icon on whole screen pixels at any scale
-- (client/UI/PixelCrisp), the text brown. A merged repeat flashes the face pale gold. The result card is a Signboard
-- CloudUI.Panel (wood frame, stone body, an awning as wide as the card): VICTORY! a gold banner block and DEFEAT a stone
-- one (plain Section titles: a pop-up's title, not a window's ribbon), the stats stone rows with brown values, the
-- member list brown with a tick / x chip, the footer brown; its confetti the kit's gold and pink bits (no rainbow).
-- The GUI is "NimbusNotify" (display order 30, IgnoreGuiInset = false). Sizes follow the v3 readability rule:
-- panels are designed in 1080p pixels and carry a UIScale of Theme.ScreenFactor() (same as the HUD), inside
-- full-screen holder frames whose UIPadding is the screen margin, so scaling never detaches them from the edge.
-- Where the HUD sits is read from the attributes HudController publishes on the NimbusHud gui.
-- Plain Lua 5.1-compatible syntax only. All fonts come from Theme roles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7a) the toast and result card icons

local Client = script.Parent.Parent
local CloudUI = require(Client:WaitForChild("UI"):WaitForChild("CloudUI"))
local PixelCrisp = require(Client:WaitForChild("UI"):WaitForChild("PixelCrisp")) -- (kit B U9-9) whole-pixel icons

local NotifyController = {}

local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------------
-- Tuning (design px of a 1080p screen)
----------------------------------------------------------------------
-- toasts
local MAX_TOASTS = 4
local TOAST_W = 250
local toastWidth = TOAST_W -- (playtest 2026-11-28 C7) the column's width now: narrower beside a panel (toastPlacement)
-- (U9-9 look) the column's rows in multiples of 5 design px, whole screen px at the phones' 0.8 and at 1080p (a UDim's
-- Offset is whole in Roblox, so 8 px of padding would draw 6.4): the gap, the padding, the lip
local TOAST_GAP = 10
local TOAST_PAD = 10
local TOAST_TEXT_SIZE = 18
local TOAST_TEXT_MIN = 25 -- a one-line toast's text row (the card is then 50 design px: 40 px at 0.8)
-- (playtest 2026-11-28 C1) the most lines a toast's row grows to while its label still drops a line: a MAX_TOAST_CHARS
-- toast in the narrowest column (MIN_TOAST_W, about 12 characters a line) wraps to 11 or 12, so this only stops a runaway
local TOAST_MAX_LINES = 16
local TOAST_ICON = 30
local TOAST_BG = 0 -- (kit B U9-9) an opaque stone block
local TOAST_EDGE = 2 -- the wood edge (as the HUD's currency strips)
local TOAST_LIP = 5 -- the darker stone lip along the bottom (4 px at 0.8)
local TOAST_CHIP_LIP = 3 -- the chip's own lip
local TOAST_GLYPH = 18 -- the chip's pixel icon (2 px cells at 1080p)
local SPARKLE_X = 2 -- a reward chip's sparkle: its centre this far right of the chip's top-right corner
local DEFAULT_DURATION = 3
local MIN_DURATION = 1.5
local MAX_DURATION = 8
-- (playtest 2026-11-28 C1 review) a toast is cut with "..." past this many characters. The card grows to its lines now, so
-- the cap only stops a runaway: it was 90, and the ring's start toast for a keyboard is 92 with a 16-letter champion
-- ("... Shift = da..."); the longest the server sends is about 95
local MAX_TOAST_CHARS = 120
local MIN_TOAST_H = 52 -- a one-line toast (design px)
-- (held calls TOASTFIGHT, the owner's pick B) the fight strip: on a short landscape touch phone (NeonKit.ShortLandscape:
-- landscape, 500 px tall or less) while the battle HUD's top card shows (a fight, a dungeon room, a raid, a duel, between
-- two ring rounds) a toast is ONE slim line under that card, as wide as the card: STRIP.H design px tall (32 px at the
-- phones' 0.8), its wood edge STRIP.Air screen px under the card's drawn shadow, the kind's chip at its left, the toast's
-- 18 px font, the text's strip form (STRIP_FORMS, else its first sentence, else cut at a word end with "..."). One strip
-- at a time: a newer toast waits (the waiting queue) until the shown one has gone. A portrait phone, a tablet and a PC
-- keep the column.
local STRIP = {
	H = 40,
	-- screen px: the top card's drawn hard shadow reaches SHADOW past its box (BattleController K.SHADOW_PX), the toast's
	-- wood edge stands EDGE outside its own box, and the plan keeps Air between them
	Shadow = 6,
	Air = 6,
	Edge = 2,
	Pad = 5, -- over and under the text row (the lip under the bottom one)
	Side = 5, -- left and right
	-- (lane hc-toast33 fix round 4) the approved picture's chip: 20 screen px with a 1 px wood edge (its ink 3 px in, the text 3 px
	-- after it), so an 18 px pixel icon stands whole inside it: on a 22 px chip (17.6 on screen) the coin, the tick and the bulb
	-- ran over the wood edge
	Chip = 25,
	ChipEdge = 1,
	ChipGap = 5,
	-- a reward's sparkle: 9 px (one screen px a cell) on the chip's top-right corner, its centre `SparkDX`, `SparkDY` design px
	-- from it: clear of the coin's round corner, of the text and inside the line
	Spark = 9,
	SparkDX = -1,
	SparkDY = 2,
	-- (review C) screen px: the strip's ink past its box (its 2 px edge and its drawn hard shadow), a key's wood edge past its
	-- box, the kit's air between two inks (stripKeys / toastPlacement)
	Ink = 6,
	KeyInk = 3,
	KeyAir = 4,
}
-- the server's fight toasts and their strip forms, tried on the text in this device's words (toastWords: a phone's
-- ring start has no key list). A row's pattern no longer matching its sender's string fails hc_toastfight_forms.
-- Each row: { pattern, function(captures...) -> { forms, longest first } }
local STRIP_FORMS = {
	-- BattleService.EnterRing: "Champion Ring, round 1: Obsidian Phoenix! F = target, ..."
	{ "^Champion Ring, round (%d+): (.-)!", function(round, who)
		-- (TOASTFIGHT) the opponent's whole name where the strip has the room (667x375 up); at 640x360 "Obsidian Phoenix"
		-- does not fit (the plan's form measures 194 px for the label's 182): its base name, as a level-up row's
		local out, words = {}, {}
		for w in who:gmatch("%S+") do
			words[#words + 1] = w
		end
		for first = 1, #words do
			out[#out + 1] = "Round " .. round .. ": " .. table.concat(words, " ", first) .. "!"
		end
		out[#out + 1] = "Round " .. round .. "!"
		return out
	end },
	-- EventService: "Double Rewards hour in 2 minutes! Battle tokens x2."
	{ "^Double Rewards hour in (.-)! Battle tokens x(%d+)", function(when, x)
		return { "x" .. x .. " Rewards in " .. when .. "!" }
	end },
	-- BattleService's refusals
	{ "^Step into the battle zone to fight%.", function()
		-- (review C: 640 x 360's strip, its edges whole px inside the card's span, is 181 px: 1 px short of the first)
		return { "Step into the battle zone.", "Enter the battle zone." }
	end },
	{ "^Your pet is back with you: %a+ Engage first%.", function()
		return { "Engage first." }
	end },
	-- PetCareService.levelUpText: "Stormfang reached Lv 5! Power ...", "... reached Lv 20: Ready to evolve! ...",
	-- "... reached Lv 100 (max)! ..." (a raid's, a duel's, a feed's: the Ring and the Dungeon send none since C21)
	{ "^(.-) reached Lv (%d+)(.-)!", function(name, level, rest)
		local out = {}
		local words = {}
		for w in name:gmatch("%S+") do
			words[#words + 1] = w
		end
		local ready = rest:find("Ready to evolve", 1, true) ~= nil
		-- the name, then the base name: its tier word(s) dropped from the front, down to its last word
		for first = 1, math.max(1, #words) do
			local n = table.concat(words, " ", first)
			if ready then
				out[#out + 1] = n .. " can evolve!"
			end
			out[#out + 1] = n .. " reached Lv " .. level .. "!"
		end
		-- (hc-toast33 fix round 1) before a "Bear..." stub in a line about 100 px wide: "Bear Lv 4!"
		if #words > 0 then
			out[#out + 1] = words[#words] .. " Lv " .. level .. "!"
		end
		return out
	end },
	-- EventService's raid win: "Storm Titan (Starter) was defeated by 3 raiders! Top damage: Mia, 41%"
	{ "^(.-) was defeated by %d+ raiders?!", function(who)
		local boss = who:gsub("%s*%b()%s*$", "")
		return { boss .. " defeated!" }
	end },
	-- BattleService's run-over toast (RingRun: only where the climber got no card; it can arrive as the HUD closes):
	-- "Run over after round 12: 11 wins, +$2,571, +806 XP. New record: round 11!"
	{ "^Run over after round (%d+):", function(round)
		return { "Run over after round " .. round .. ".", "Run over." }
	end },
	-- BattleService RingRun.FAINTED_TEXT (only where no loss screen says it)
	{ "^Your whole team fainted: the run is over", function()
		return { "Your team fainted." }
	end },
	-- (review C) BattleService, a raid fighter's Start: "You fight Storm Titan (Starter tier)! DASH out of glowing circles
	-- and lines." The boss and its tier are on the card right above; the strip keeps the one teaching line, the dodge (its
	-- key in this device's words: DASH on a phone)
	{ "^You fight .-%)! (%S+) out of glowing circles", function(key)
		-- (the last: a raid's strip at 640 x 360, stopped short of DASH beside it, read "DASH out of the...")
		return { key .. " out of glowing circles!", key .. " out of the circles!", key .. " out of circles!" }
	end },
	-- (lane hc-toast33) the Pet Garden's worker line (TycoonService): "Phantom Kitsune is working in your Garden!"
	{ "^(.-) is working in your Garden!", function(name)
		return { name .. " is working in your Garden!", name .. " works in your Garden!", name .. " is in your Garden!" }
	end },
	-- (lane hc-toast33) DevService's replies (Studio and testers only): "DEV: tokens needs a whole number, like /tokens 50000",
	-- "DEV: you got 34 new pets: all 35 are yours!"
	{ "^(DEV: .-), like ", function(head)
		return { head }
	end },
	{ "^DEV: you got (%d+) new pets", function(n)
		return { "DEV: +" .. n .. " new pets!" }
	end },
	-- (lane hc-toast33, owner decision 39) IndexService: "Pet Index: every Legendary pet found! Claim 2,000 tokens in the Index."
	-- The slim line's only form: the Index tile's badge says where to claim (MenuController.FlagTile)
	{ "^Pet Index: every (.-) pet found!", function(group)
		return { "Every " .. group .. " pet found!" }
	end },
	-- (lane hc-toast33) MatchService's token toast with its pets part: "+30 Cloud Tokens (pets +5)"; whole, else the gain
	{ "^((%+%d+ Cloud Tokens?) %(pets %+%d+%))$", function(whole, gain)
		return { whole, gain }
	end },
	-- (lane hc-toast33) PetCareService's feed line: "Pebble Pup ate 120 berries: +360 XP (Lv 4, 120/400)"
	{ "^(.-) ate (%S+) berries: (%+%S+ XP)", function(name, n, xp)
		return { name .. " ate " .. n .. " berries: " .. xp, name .. ": " .. xp }
	end },
	-- (lane hc-toast33) IndexService's claim: "Pet Index: Legendary complete! +2,000 Cloud Tokens"
	{ "^Pet Index: (.-) complete! (.+)$", function(group, reward)
		return { group .. " complete! " .. reward, reward }
	end },
	-- (lane hc-toast33 fix round 1) the rest of the sender families whose whole text does not fit 2 lines at every phone's home
	-- (the inventory: WAVE_hc-toast33.md section 10; hc_t33_families pins each row to its sender's string): what matters of
	-- each stays, never a stub. A text without a row shows whole where it fits (SL.options)
	-- NotifyController C21: "Stormfang is ready to evolve!", "Frostling Penguin and 1 more are ready to evolve!"
	{ "^(.-) and (%d+) more are ready to evolve!", function(name, more)
		return { name .. " and " .. more .. " more are ready to evolve!", name .. " and " .. more .. " more can evolve!",
			tostring((tonumber(more) or 0) + 1) .. " pets can evolve!" }
	end },
	{ "^(.-) is ready to evolve!", function(name)
		return { name .. " is ready to evolve!", name .. " can evolve!" }
	end },
	-- PetCareService's refusal: "Biscuit Bear evolves at level 20 (Lv 4 now)"
	{ "^(.-) evolves at level (%d+) %((.-)%)$", function(name, level, now)
		return { name .. " evolves at level " .. level .. " (" .. now .. ")", "Evolves at level " .. level .. " (" .. now .. ")", "Evolves at level " .. level }
	end },
	-- BattleService's duel challenges
	{ "^(.-) challenges you to a practice duel", function(who)
		return { who .. " challenges you to a practice duel!", who .. " wants a practice duel!", "Practice duel challenge!" }
	end },
	{ "^(.-) challenges you to a duel!", function(who)
		return { who .. " challenges you to a duel!", who .. " wants to duel!", "Duel challenge!" }
	end },
	{ "^You two dueled a lot lately: no trophies or rewards this time%.", function()
		return { "No trophies or rewards: you two dueled a lot.", "No duel rewards this time." }
	end },
	{ "^Practice duel: (.-)'s team is far stronger%. No trophies or rewards%.", function(who)
		return { "Practice duel, no rewards: " .. who .. " is far stronger.", "Practice duel: no rewards." }
	end },
	{ "^Your opponent (.-): the win counts, no rewards%.", function(what)
		return { "Your opponent " .. what .. ": a win, no rewards.", "You win! No rewards." }
	end },
	{ "^Victory! Low%-trophy opponent: smaller trophy prize%. (.+)$", function(prize)
		return { "Victory! " .. prize, prize }
	end },
	{ "^Victory! You two dueled a lot lately: no rewards this time%.", function()
		return { "Victory! No rewards: you two dueled a lot.", "Victory! No rewards." }
	end },
	-- BattleService / EventService: the raid's lines
	{ "^Boss defeated! (%a+) tier: (.+)$", function(tier, prize)
		return { "Boss defeated! " .. tier .. " tier: " .. prize, "Boss defeated! " .. prize, prize }
	end },
	{ "^You sat out more than half the fight: no Boss Raid pet this time%.", function()
		return { "You sat out half the fight: no raid pet.", "You sat out: no raid pet." }
	end },
	{ "^No raid reward this time: your pets never hit the boss%.", function()
		return { "No raid reward: your pets never hit it.", "No raid reward this time." }
	end },
	{ "^The server is restarting: this (.-) does not count%.", function(what)
		return { "Server restart: this " .. what .. " does not count.", "This " .. what .. " does not count." }
	end },
	{ "^(.-) won the event pet (.-)!$", function(who, pet)
		return { who .. " won the event pet " .. pet .. "!", who .. " won " .. pet .. "!", who .. " won the event pet!" }
	end },
	-- DungeonService: "Floor 12: the Obsidian Phoenix got you in room 4. Train your team and try again!"
	{ "^Floor (%d+): the (.-) got you in room (%d+)%.", function(floor, who, room)
		return { "Floor " .. floor .. ": the " .. who .. " got you in room " .. room .. ".", "Floor " .. floor .. ": the " .. who .. " got you.",
			"Floor " .. floor .. ": you fell in room " .. room .. "." }
	end },
	-- IndexService's reminder
	{ "^You have an unclaimed Pet Index reward!", function()
		return { "You have an unclaimed Pet Index reward!", "You have a Pet Index reward!", "Claim your Index reward!" }
	end },
	{ "^You have (%d+) unclaimed Pet Index rewards!", function(n)
		return { "You have " .. n .. " unclaimed Pet Index rewards!", "You have " .. n .. " Pet Index rewards!", "Claim " .. n .. " Index rewards!" }
	end },
	-- TroveService
	{ "^The Sky Trove paid you (%$%S+) and (%S+) Cloud Tokens!", function(cash, tokens)
		return { "The Sky Trove paid you " .. cash .. " and " .. tokens .. " Cloud Tokens!", "Sky Trove: +" .. cash .. ", +" .. tokens .. " Cloud Tokens!",
			"+" .. cash .. ", +" .. tokens .. " Cloud Tokens!" }
	end },
	{ "^Roblox says you're not in the group yet%.", function()
		return { "You're not in the group yet. Joined? Rejoin the game!", "Not in the group yet. Joined? Rejoin!", "You're not in the group yet." }
	end },
	-- PetCareService's training
	{ "^(.-) started (.-) training (%(.-%))$", function(name, skill, clock)
		return { name .. " started " .. skill .. " training " .. clock, name .. " trains " .. skill .. " " .. clock, skill .. " training started " .. clock,
			"Training started " .. clock }
	end },
	{ "^(.-) finished (.-) training: Rank (%S+)!$", function(name, skill, rank)
		return { name .. " finished " .. skill .. " training: Rank " .. rank .. "!", name .. ": " .. skill .. " Rank " .. rank .. "!", skill .. " Rank " .. rank .. "!" }
	end },
	{ "^(.-) stopped training: (%S+) back$", function(name, cash)
		return { name .. " stopped training: " .. cash .. " back", "Training stopped: " .. cash .. " back" }
	end },
	-- TycoonService
	{ "^Welcome back! Your pets made (.-) while you were away", function(made)
		return { "Welcome back! Your pets made " .. made .. "!", "Your pets made " .. made .. "!", "Pets made " .. made .. "!" }
	end },
	{ "^(.-) left the garden and (follows you) now!", function(name, what)
		return { name .. " left the garden and " .. what .. " now!", name .. " " .. what .. " now!", name .. " " .. what .. "!" }
	end },
	{ "^(.-) left the garden and (joined Team %S+)!", function(name, what)
		return { name .. " left the garden and " .. what .. "!", name .. " " .. what .. "!" }
	end },
	{ "^Prestige (%d+)! Cash (x%S+) forever(.-)%.$", function(stars, mult, gems)
		return { "Prestige " .. stars .. "! Cash " .. mult .. " forever" .. gems .. ".", "Prestige " .. stars .. "! Cash " .. mult .. gems .. ".", "Prestige " .. stars .. "! Cash " .. mult .. "." }
	end },
	-- FusionService's result, its garden tail dropped: "New hybrid: Emberpup (Legendary)! It follows you, ..."
	{ "^New hybrid: (.-) (%(.-%))!", function(name, rarity)
		return { "New hybrid: " .. name .. " " .. rarity .. "!", "New hybrid: " .. name .. "!" }
	end },
	-- TutorialService
	{ "^Nimbus hatched a (.-) just for you", function(pet)
		return { "Nimbus hatched a " .. pet .. " just for you!", "Nimbus hatched a " .. pet .. "!", "You got a " .. pet .. "!" }
	end },
	{ "^Nimbus filled your Berry Basket: (%S+) berries", function(n)
		return { "Nimbus filled your Berry Basket: " .. n .. " berries!", "Nimbus gave you " .. n .. " berries!", "+" .. n .. " berries!" }
	end },
	{ "^(%a+ tutorial complete!) (%+%S+ %a+)", function(head, prize)
		return { head .. " " .. prize, prize .. "!" }
	end },
	{ "^(Basics complete!) (%+%S+ %a+)", function(head, prize)
		return { head .. " " .. prize, prize .. "!" }
	end },
	-- the save's lines (Main.server, TutorialService's item refund, the shutdown lines)
	{ "^Your progress is still being saved by another server%.", function()
		return { "Still saving your progress. Your pets and gems will show up soon.", "Still saving: your pets will show up soon.", "Still saving your progress." }
	end },
	{ "^Items are gone from Nimbus: your old ones were refunded, (.+)$", function(prize)
		return { "Your old items were refunded: " .. prize, "Items refunded: " .. prize, prize }
	end },
	-- MatchService / PortalService: "Beat Cloudy Climb to unlock Stormy Climb"
	{ "^Beat (.-) to unlock (.+)$", function(first, after)
		return { "Beat " .. first .. " to unlock " .. after, "Beat " .. first .. " first!" }
	end },
	-- StoreService, GemService, StormAltar: what an account cannot buy
	{ "^(.-) are not available on your account", function(what)
		return { what .. " are not available on your account", "No " .. what .. " on your account" }
	end },
	{ "Secret Roulette is not available on your account", function()
		return { "No Secret Roulette on your account" }
	end },
	-- FusionService's two long refusals
	{ "^Build the Fusion Machine at your home first", function()
		return { "Build the Fusion Machine at your home first", "Build the Fusion Machine first" }
	end },
	{ "^You already have the most copies of that finish", function()
		return { "You already have the most copies of that finish", "You have the most copies of that" }
	end },
	-- PortalService: the pad's lines (a 152 px line under the coins at 640x360)
	{ "^You're in the (.-) climb! (.+)$", function(level, tail)
		return { "You're in the " .. level .. " climb! " .. tail, "You're in the " .. level .. " climb!", "In the " .. level .. " climb!" }
	end },
	{ "^You're locked in the portal%. (.+)$", function(tail)
		return { "You're locked in the portal. " .. tail, "You're locked in the portal.", "You're locked in." }
	end },
	-- MatchService, DungeonService: refusals with a "try again" tail
	{ "^All sky arenas are busy, try again soon", function()
		return { "All sky arenas are busy, try again soon", "All sky arenas are busy" }
	end },
	{ "^The dungeon is full, try again in a minute", function()
		return { "The dungeon is full, try again in a minute", "The dungeon is full, try again soon", "The dungeon is full" }
	end },
}
-- (playtest 2026-11-28 C7) the live game panels the toast column keeps off: { ScreenGui, panel } (the dungeon's run card
-- and its phone chip with Leave, the ring's between-round card, the battle HUD's top card, enemy list and keys, the menu
-- tiles); the docked windows come from NeonKit.OpenDocks
local TOAST_OBSTACLES = {
	{ "NimbusDungeonRun", "RunCard" },
	{ "NimbusDungeonRun", "RunChip" },
	{ "NimbusBattle", "TopCard" },
	{ "NimbusBattle", "NextRoundCard" },
	{ "NimbusBattle", "Enemies" },
	{ "NimbusBattle", "Team", true }, -- (C7 review) the player's own fighter card and helper cards
	{ "NimbusBattle", "Commands", true }, -- (its keys sit round an 8 px anchor)
	{ "NimbusMenu", "MenuColumn" },
	-- (held calls O2 meets O1, the Fable gate's round 1) the tutorial's folded guide beside a docked window: the narrowed
	-- strip or Nimbus' lone tile (TutorialController, the owner's DOCK-B A). spec[4]: only while a window is docked (with
	-- none, O1's cases and every other screen are as before), kept KEEP_CLEAR_GAP off rather than TOAST_GAP (toastObstacles'
	-- Gap): at 568 x 320 the room under the menu tiles holds one two-line toast above the tile at the room's foot only so.
	-- Where the room holds one toast beside the guide, the next waits (WAIT) and none is lost. (Owner decision 31) A tile
	-- that stepped aside for a toast standing over it (TutorialController's R.toastYield) still counts here (its Slide's
	-- ToastYield attribute), so the column keeps the same place and a toast that fits keeps off it as before
	{ "NimbusTutorial", "QuestStrip", false, true },
	{ "NimbusTutorial", "Portrait", false, true },
}
-- (C7 review) the panels whose buttons no toast covers, not even the newest one: where the column has no other room it
-- waits for room (WAIT) instead. The ring's between-round card (its Leave), shown a few seconds between two rounds
local TOAST_KEEP_CLEAR = {
	{ "NimbusBattle", "NextRoundCard" },
}
local KEEP_CLEAR_GAP = 4 -- design px a toast keeps clear of such a button
local MIN_TOAST_W = 180 -- design px a column narrowed beside a panel keeps (C7: 360x640 beside the menu tiles)
-- a toast the screen had no room for (a short landscape phone fits one) waits and comes back when room frees up,
-- so two toasts sent together (/devhelp) are both read: up to WAIT_MAX wait, each for at most WAIT_SECONDS.
-- (C7 review 3) A toast a TOAST_KEEP_CLEAR button sent to wait was never readable, so it waits whatever WAIT_MAX says
-- (at most MAX_TOASTS of them, what the column shows at once), and its WAIT_SECONDS count from when the button has gone:
-- a ring round's three level-ups and "Round N won!" all come back after the between-round card (the fourth was lost)
-- (lane hc-toast33, owner decision 39, S14 #64) 4 (= MAX_TOASTS): a burst of five never drops one; the slim line's queue
-- (MAX_TOASTS + WAIT_MAX) holds 8
local WAIT_MAX = 4
local WAIT_SECONDS = 20
local WAIT_MIN_SHOWN = 1.5 -- seconds a toast must have been readable before it may be pushed out for good
-- (quick wins, win 1; review round 1) toasts held by SetHeld (the title screen): parked, then shown one by one once the
-- hold ends, so nothing is cut. Identical held toasts merge ("x2"). Over HELD_MAX distinct ones the oldest low-value
-- one (HELD_LOW: token / good) goes first, then the oldest plain one; a Keep one (opts.Keep: the join welcome) last.
-- At release a held toast older than HELD_SECONDS is dropped as stale (a "Double Rewards in 2 minutes" line), unless Keep.
local HELD_MAX = 16
local HELD_SECONDS = 60
local HELD_LOW = { token = true, good = true }
local HELD_PACE = 0.35 -- seconds between two released toasts (and between two room checks while the column is full)

-- KEEP IN SYNC with HudController.lua: EDGE and TOUCH_EDGE.
local EDGE = 12
local TOUCH_EDGE = 20
local HUD_GAP = 10 -- kept below the HUD pieces the stack has to clear
local GIFT_GAP = 8 -- (kit-b) design px beside the gift's square on a portrait screen (HudController K.GIFT_GAP)

-- result card
local RESULT_W = 290
local RESULT_ROOF_OVER = 10 -- (kit B U9-9) the awning reaches this far past each side of the card ...
-- ... and this far above its top: the card is placed so the awning clears the HUD too. (P2 fix A) Read from the kit: since
-- the F0 finish pass seats the awning on the frame (SignKit.RoofSeat, 20 design px over the card) the old 10 put the awning
-- of a card placed under the strip 8 px up into the token strip on a 360 px tall phone
local RESULT_ROOF_UP = -require(Shared:WaitForChild("SignKit")).RoofSeat()
-- (kit B U9-9) the card's rows (design px): the full card, and the compact one for a screen whose room for the card
-- (resultRoom: under the HUD's top-right block and the awning, above the touch buttons, the lower quarter or the centre
-- band) is less than the full card's height (a landscape phone): the stat blocks thinner, the banner and the gaps
-- tighter and the card's top room under the awning used (Trim; Slack the room under the footer), no "Win bonus" row
-- when there is no bonus (a loss: it read "-") and a team of three or four in two columns of names with their ticks /
-- crosses (the player's own tokens are the Tokens row). Every text stays >= 18 design px (14.4 px at the phones' 0.8).
-- A member line stays 26 high: at 0.8 its 18 px icons (2 px cells, PixelCrisp) need that room to sit apart line to line.
-- (U9-9 review) Mini: where even the compact card is taller than its room (a 360 to 390 px tall landscape phone, between
-- the currency strip and the jump button; a portrait phone, above the centre band): the compact rows with no team and no
-- difficulty line (the result, the reason in its short words, the stats and the countdown), W 250 (the toast column's
-- width, so it clears the centre band on a 640 px phone)
-- (U9-9 look) every row a multiple of 5 design px, so its edges land on whole screen px at the phones' 0.8 and at 1080p,
-- and a stat block tall enough for its 18 px coin: Row - RowGap is the block (30 -> 24 px at 0.8: its value row 20 px, a
-- pixel clear of the coin above and of its lip below), RowGap the stone between two blocks (their 2 px edges and 4 px of
-- stone between them at 0.8); Close the red close block
-- (inside the banner's face above its lip); Diff the difficulty's role chip (30 high, 4 px under the banner's edge). The
-- mini card's win bonus rides in the Tokens row ("11 +10", MergeBonus)
local RESULT_ROWS = {
	Full = { Title = 45, Headline = 34, Diff = 45, Reason = 25, Gap = 5, Row = 45, RowGap = 10, Member = 30, Foot = 30, Value = 20, Trim = 0,
		Slack = 10, Close = 35, W = RESULT_W },
	Compact = { Title = 40, Headline = 30, Diff = 45, Reason = 25, Gap = 5, Row = 40, RowGap = 10, Member = 30, Foot = 25, Value = 18, Trim = 10,
		Slack = 5, Close = 30, SkipZeroBonus = true, Columns = 2, W = RESULT_W },
	-- (U9-9 look 2) Mini: Slack 5 under the countdown (it stood on the outcome lip, its "y" in it), taken from the Gap
	Mini = { Title = 40, Headline = 30, Diff = 0, Reason = 25, Gap = 5, Row = 40, RowGap = 10, Member = 30, Foot = 20, Value = 18, Trim = 10,
		Slack = 5, Close = 30, SkipZeroBonus = true, MergeBonus = true, NoTeam = true, NoDiff = true, ShortReason = true, W = 250 },
	-- (P2 fix A) Micro: where even the mini card is taller than its room (a lost match's mini card, its reason line 25 more,
	-- on a 360 px tall landscape phone: 200 of 177.5 between the strip, the awning and the jump button): the mini card with
	-- no Time row, so the result, the reason, the tokens and the countdown all show and the awning clears the strip
	Micro = { Title = 40, Headline = 30, Diff = 0, Reason = 25, Gap = 5, Row = 40, RowGap = 10, Member = 30, Foot = 20, Value = 18, Trim = 10,
		Slack = 5, Close = 30, SkipZeroBonus = true, MergeBonus = true, NoTeam = true, NoDiff = true, ShortReason = true, NoTime = true, W = 250 },
}
local RESULT_ROW_LIP = 5 -- a stat block's lip (4 px at 0.8)
local RESULT_BANNER_LIP = 5
local RESULT_ICON_GAP = 5 -- the room between a value and its coin / tick (4 px at 0.8)
local RESULT_NAIL = 4 -- (U9-9 look) the stone body's two nails at its top corners (the dungeon End card's, U9-7) ...
local RESULT_NAIL_IN = 5 -- ... this far in from the corner
local RESULT_CHIP_H = 20 -- (U9-9 look 2) the mini card's win bonus chip (the HUD's gold run chip): its height and lip
local RESULT_CHIP_LIP = 3
local RESULT_TIERS = { "Full", "Compact", "Mini", "Micro" } -- the first whose card fits its room (the last when none does)
NotifyController.ResultRows = RESULT_ROWS
local RESULT_Y = 0.47 -- vertical position (fraction of the screen), right edge
-- On narrow (portrait) screens the scaled card reaches into the middle of the screen. The game must never say
-- anything there, so the card moves up until it sits above this central band (fractions of the screen size).
local CENTRE_BAND = 0.15
local CENTRE_MARGIN = 6
local CONFETTI_PIECES = 22

-- dash puffs of other players
local FX_MAX_DISTANCE = 140
local FX_MIN_INTERVAL = 0.2
local FxSprites = require(Shared:WaitForChild("FxSprites")) -- the game's own particle sprites (kit B X1)

local Colors = Theme.Colors

local FALLBACK_KINDS = {
	info = Color3.fromRGB(90, 158, 234),
	good = Color3.fromRGB(96, 196, 108),
	bad = Color3.fromRGB(228, 90, 92),
	token = Color3.fromRGB(240, 188, 66),
}
-- (kit B U9-9) each kind's chip: its colour by role (the pitch's .ti, the HUD's coin squares), the lip under it and the
-- pixel icon in the ink that reads on it. Every kind is a PixelIcon now (the "i" / "!" letters went)
local SIGN = Theme.Sign
-- (U9-9 look 2) the result card's inline coins in the Shop's deep gold ("x3 [coin] 150", ShopEggs), not the brown ink:
-- one currency, one colour
local RESULT_COIN = SIGN.GoldLip
local KIND_CHIP = {
	info = { Face = SIGN.Sky, Lip = SIGN.SkyLip, Icon = "bulb", Ink = SIGN.Text },
	good = { Face = SIGN.Grass, Lip = SIGN.GrassLip, Icon = "check", Ink = SIGN.OnGrass },
	bad = { Face = SIGN.Red, Lip = SIGN.RedLip, Icon = "x", Ink = SIGN.Text },
	token = { Face = SIGN.Gold, Lip = SIGN.GoldLip, Icon = "token", Ink = SIGN.Text, Sparkle = true },
}
NotifyController.KindChip = KIND_CHIP
-- (U9-9 look) the result card's difficulty stars are drawn in the ink of the difficulty's chip (buildResults)

local REASON_TEXT = {
	defeat = "The whole team went down",
	timeout = "Out of time",
	abandoned = "Match abandoned",
}
-- (U9-9 review) the mini card's 250 px row cut "The whole team went down" short
local REASON_SHORT = {
	defeat = "The team went down",
}

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
local initialized = false
local rng = Random.new()
local UI = {} -- Gui, Stack, StackScale, ToastPad, ResultPad, ResultHolder
local scalers = {}
local toasts = {} -- live toasts, oldest first
local waiting = {} -- toasts pushed out for room: { Source, Kind, Duration, Until, Seq, Keep }, oldest first (by Seq)
-- (C7 review 3b) when the last shown toast was dismissed: its slide-out (0.22 s) and its slot's collapse (0.25 .. 0.43 s)
-- run 0.43 s, its slot destroyed a frame or two later (two chained task.delays); a waiting toast is not brought back on
-- top meanwhile (flushWaiting)
local COLLAPSE_SECONDS = 0.5
local lastDismissAt = -math.huge
local lastDismissed = nil -- that toast (newestNeed holds the column's place for it)
local columnPlace = nil -- (pitch4 hc-fold fix round 2) the column as applyMargins last placed it (toastPlacement's table)
local collapseRetry = false -- a flushWaiting is scheduled for the end of a collapse
local holders = {} -- SetHeld owners: { [who] = true }; any owner holds the non-"bad" toasts
local held = {} -- toasts waiting for the hold to end: { Text, Kind, Duration, Keep, Count, At }, oldest first (<= HELD_MAX)
local released = {} -- held toasts let go and not shown yet (the drain), oldest first
local drainArmed = false -- a drain step is scheduled
local toastSerial = 0
local result = { Panel = nil, Serial = 0, Height = 0, Width = RESULT_W } -- the open result card (Height, Width: design px)
-- (held-calls I2 cards, PLAN_hc-cards_I2cards.md 3.3) the obby restart row on the result card: the own MatchResult's Lead /
-- Next, the pending restart from MatchState "Ended" (Restart, Members[i].Stay), the note, the leader's tap (RS.* below)
local RS = { Set = nil, Lead = nil, Next = nil, Level = nil, Won = false, Pending = nil, Note = nil, TapAt = nil, Used = false,
	Dropped = false, Stay = false, Hold = nil, Deadline = nil, Data = nil, Frame = nil, Items = {}, Lines = {}, Rung = 1, H = 0,
	FOOT_TEXT = 19 } -- (fix round 2) the footer's "Back to lobby in Ns" text size (RS.footGap centres it)
local lastDashFx = {}
local hud = { Gui = nil, Conn = nil } -- the NimbusHud gui whose layout attributes we follow
-- (lane hc-toast33, owner decision 39 "B+ everywhere, all five parts") the slim line. On a short landscape touch phone
-- (NeonKit.ShortLandscape: landscape, 500 px tall or less) every toast is ONE slim line in one of five homes (SL.home), one at
-- a time (the waiting queue), in TOASTFIGHT's strip look: the fight strip under a fighter's top card (as built, one line);
-- under a spectator's watch card (one line: a 2-line box there would touch the health bar); under the menu tiles beside a
-- docked window (footFree; up to 2 lines); else the top home, left of the coins at the top edge (up to 2 lines); and where one
-- of those would meet the vitals, a key, a window or the middle of the view (a climb's top-left card, a wide phone beside the
-- Food Machine), the column's own slot (SL.slot: "slot", up to 2 lines). A line takes 2 lines (same width) only where its words
-- do not fit one, read from the toast's own face (SL.width), and the 2-line box meets nothing the 1-line box does not
-- (SL.wrapOk), else a short form (STRIP_FORMS), else a word-end cut. The PC, tablet and portrait column is as built (S10 Keep).
-- On every device: a level-up / evolve toast gets the tier look (the pale-gold face, the gold edge, a green inner frame) and a
-- pop; no toast is ever tappable (the Pets / Index tile badge points to the window: MenuController.FlagTile); Cloud Token gains
-- add up (SL.addUp). The phone's queue moves faster (SL.cap). Every value below is design px unless it says screen px
local SL = {
	Row = 25, -- a second text row: a 2-line line is STRIP.H + Row = 65 (52 px at the phones' 0.8)
	Air = 8, -- screen px from the ink above (the watch card's drawn shadow, the menu tiles') to the line's box: 6 + its 2 px edge
	DockW = 320, -- screen px the dock home's line spans at most
	WinAir = 8, -- screen px a line keeps off a docked window
	WMax = 2048, -- one-line widths SL.width keeps
	wN = 0,
	wMemo = {},
	FitTol = 2, -- a text this close to its room is tried on 1 line and on 2: the label itself says (TextFits)
	LoneTol = 1.5, -- a narrowing for a lone last word holds this far each way (the measure's rounding against the label's)
	MinW = 80, -- screen px: the narrowest a capped watch line goes (SL.place)
	Settle = 0.6, -- s of per-frame placement after the slim line's home changed (SL.watchHomes)
	ObAir = 4, -- screen px of air the 2-line box keeps from what it meets (the kit's air between two inks)
	Thin = 5, -- (fix round 2) a thin one-line line is this much lower (35 design px, 28 px at the phones' 0.8): SL.find
	ThinAir = 0, -- ... screen px it keeps at least over and under it (568 x 320 has 1 px in all)
	FreeW = 130, -- (fix round 2) screen px: the narrowest line SL.find takes
	Narrow = 24, -- the most a label narrows so its last line is not one lone word (S15 / #51)
	PopFrom = 0.9, -- the tier line's pop: from 0.9 ...
	PopPeak = 1.1, -- ... to 1.1 by PopOut s ...
	PopOut = 0.1,
	PopBack = 0.15, -- ... and back to 1.0 PopBack s later
	CapMany = 1.5, -- seconds a slim line shows while 4 or more wait
	CapTall = 2.5, -- ... while 1-3 wait, a 2-line or tier line
	CapPlain = 2.0, -- ... any other
	ManyWait = 4,
	Menu = nil, -- MenuController (lazy, pcall'd; false = unavailable): SL.flag
	-- { ScreenGui, card, (fix round 5) true: it leaves no room beside it on the smallest phones (SL.cardParts) }: SL.endCards. The
	-- last one ends a lost Dungeon floor and a lost ring run (LossScreen)
	EndCards = { { "NimbusBattle", "ResultCard" }, { "NimbusDungeonRun", "EndCard" }, { "NimbusLoss", "LossCard", true } },
	free = {}, -- SL.find's last answer: { Key, Best } ...
	onCard = {}, -- ... and its last one on the loss screen's card ...
	offChips = {}, -- ... and its last one with SL.extra (SL.slot)
	extra = nil, -- (fix round 7) more boxes a line keeps off while SL.slot asks for a place clear of the boost chips
	parts = {}, -- [ScreenGui] = { Found = { [name] = part }, Miss = { [name] = s until it is looked for again } }: SL.part
	Kit = require(Shared:WaitForChild("SignKit")), -- the tier look's bevel and the whole-px fits
}

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local tween = Util.Tween

-- (lane hc-toast33 fix round 8, Fable audit 1) placing the column once asks for the same panels, keys and windows many times over,
-- and a phone's line is placed on every frame for SL.Settle s after its home changes. Inside SL.look(fn) each of them is read from
-- the screen once (SL.once: `make`(a, b) -> up to two results, shared, so a caller that adds to a list clones it); nothing in fn
-- moves them. A look inside a look (the tutorial's guide places the column again as its ColumnSeq moves) starts afresh
function SL.look(fn)
	local outer = SL.seen
	SL.seen = {}
	local ok, err = pcall(fn)
	SL.seen = outer
	if not ok then
		error(err, 0)
	end
end

function SL.once(key, make, a, b)
	local got = SL.seen and SL.seen[key]
	if not got then
		got = { make(a, b) }
		if SL.seen then
			SL.seen[key] = got
		end
	end
	return got[1], got[2]
end

local function isTouchDevice()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function SL.viewport()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	if vp.X < 2 or vp.Y < 2 then
		return Vector2.new(1920, 1080)
	end
	return vp
end
local function viewportSize()
	return (SL.once("viewport", SL.viewport))
end

-- The readability factor: clamp(viewportY / 1080, 0.8, 1.25) (the HUD uses the same).
local function currentScale()
	return Theme.ScreenFactor(viewportSize().Y)
end

function SL.inset()
	local okInset, inset = pcall(GuiService.GetGuiInset, GuiService)
	return (okInset and inset and inset.Y) or 0
end
local function topInset()
	return (SL.once("inset", SL.inset))
end

local function hex(color)
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

local function newFrame(parent, name, props)
	local p = { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0 }
	if props then
		for key, value in pairs(props) do
			p[key] = value
		end
	end
	p.Parent = parent
	return Util.Create("Frame", p)
end

-- Themed TextLabel with any label property in props. kit-b U6: the toasts, the result card and the hints are all
-- plates, so their texts read by contrast with no outline and no classic stroke.
local function newText(parent, name, text, role, size, color, props)
	local extra = {
		Name = name,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	}
	if props then
		for key, value in pairs(props) do
			extra[key] = value
		end
	end
	local label = Theme.Label(text, role, {
		Size = size,
		Color = color,
		Props = extra,
	})
	label.Parent = parent
	return label
end

local function addViewportScale(root)
	local s = Instance.new("UIScale")
	s.Name = "ViewportScale"
	s.Scale = currentScale()
	s.Parent = root
	table.insert(scalers, s)
	return s
end

local function kindColor(kind)
	local name = "info"
	if type(kind) == "string" and FALLBACK_KINDS[string.lower(kind)] then
		name = string.lower(kind)
	end
	local fromTheme = Theme.Kinds and Theme.Kinds[name]
	return fromTheme or FALLBACK_KINDS[name], name
end

-- Cut a string to `maxChars` characters (UTF-8 aware) and add "..." when it was longer.
local function truncateText(text, maxChars)
	text = tostring(text or "")
	local okLen, len = pcall(utf8.len, text)
	if okLen and len then
		if len <= maxChars then
			return text
		end
		local okOff, offset = pcall(utf8.offset, text, maxChars + 1)
		if okOff and offset then
			return string.sub(text, 1, offset - 1) .. "..."
		end
	end
	if #text <= maxChars then
		return text
	end
	return string.sub(text, 1, maxChars) .. "..."
end

-- A transparent full-screen frame whose UIPadding is the screen margin.
local function newHolder(name)
	local holder = newFrame(UI.Gui, name, { Size = UDim2.fromScale(1, 1) })
	local pad = Instance.new("UIPadding")
	pad.Parent = holder
	return holder, pad
end

-- One layout attribute HudController publishes on NimbusHud (gui-area pixels, 0 = nothing there).
function SL.hudValue(name)
	local gui = hud.Gui
	if not gui or not gui.Parent then
		return 0
	end
	local value = gui:GetAttribute(name)
	if type(value) == "number" then
		return value
	end
	return 0
end
local function hudValue(name)
	return (SL.once(name, SL.hudValue, name))
end

-- (kit B U9-9) Roblox's own jump button on a touch screen (its TouchGui is not the game's to read), as the kit's fit tests
-- place it: J = 70 px on a small screen (shorter side <= 500), from 1.5 J + 10 to 0.5 J + 10 in from the right and 20 + J
-- up from the bottom; a big screen's 120 px button sits higher (210 up). -> x0, x1, y0 in gui px; nil without touch
local function jumpButton()
	if not isTouchDevice() then
		return nil
	end
	local vp = viewportSize()
	local areaY = vp.Y - topInset()
	if math.min(vp.X, vp.Y) <= 500 then
		return vp.X - 115, vp.X - 45, areaY - 90
	end
	return vp.X - 190, vp.X - 50, areaY - 210
end

local neonKit = nil -- client/UI/NeonKit, lazy; false = unavailable
local function neonKitOf()
	if neonKit == nil then
		local ok, mod = pcall(require, Client:WaitForChild("UI"):WaitForChild("NeonKit"))
		neonKit = (ok and type(mod) == "table" and type(mod.OpenDocks) == "function") and mod or false
	end
	return neonKit
end

-- (held calls O1, the owner's pick DOCK-A A) the screen's foot is free for the toast column: on a phone (touch only, and
-- NeonKit.ShortLandscape or a portrait phone: W < H, W <= 500) while a docked window is open (NeonKit.OpenDocks) and
-- Roblox's thumbstick and jump button are hidden for it (MenuController.SetTouchHidden: GuiService.TouchControlsEnabled
-- false). Not in a fight (InBattle: TOASTFIGHT's strip owns it), nor beside a dock that leaves the thumbstick up
function SL.footFree()
	if not isTouchDevice() then
		return false
	end
	local okT, on = pcall(function()
		return GuiService.TouchControlsEnabled
	end)
	if not okT or on ~= false or LocalPlayer:GetAttribute((Config.Attr and Config.Attr.InBattle) or "InBattle") ~= nil then
		return false
	end
	local kit = neonKitOf()
	if not kit then
		return false
	end
	local vp = viewportSize()
	local short = type(kit.ShortLandscape) == "function" and kit.ShortLandscape(vp.X, vp.Y)
	if not (short == true or (vp.X < vp.Y and vp.X <= 500)) then
		return false
	end
	local okD, docks = pcall(kit.OpenDocks)
	return okD and type(docks) == "table" and docks[1] ~= nil
end
local function footFree()
	return (SL.once("foot", SL.footFree))
end

-- the HUD's slim vitals bar shows
function SL.vitalsUp()
	local gui = hud.Gui
	local vit = gui and gui.Parent and gui:FindFirstChild("Vitals", true)
	local cur, shownBar = vit, vit ~= nil and vit:IsA("GuiObject") and gui:IsA("ScreenGui") and gui.Enabled
	while shownBar and cur and cur ~= gui do
		shownBar = not cur:IsA("GuiObject") or cur.Visible
		cur = cur.Parent
	end
	return shownBar
end

-- (hc-toast33 fix round 8) the shown touch keys (MobileControls' RUN, DASH), gui px: { X0, X1, Y0, Y1, Dash = DASH's stroke px }
function SL.touchKeys()
	local out = {}
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local mobile = playerGui and playerGui:FindFirstChild("MobileControls")
	if mobile and mobile:IsA("ScreenGui") and mobile.Enabled then
		local dy = mobile.IgnoreGuiInset and -topInset() or 0
		for _, d in ipairs(mobile:GetDescendants()) do
			if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible and d.AbsoluteSize.X > 0 then
				local p, s = d.AbsolutePosition, d.AbsoluteSize
				local stroke = d.Name == "DashButton" and d:FindFirstChildOfClass("UIStroke")
				out[#out + 1] = { X0 = p.X, X1 = p.X + s.X, Y0 = p.Y + dy, Y1 = p.Y + dy + s.Y,
					Dash = d.Name == "DashButton" and ((stroke and stroke.Enabled ~= false) and stroke.Thickness or 0) or nil }
			end
		end
	end
	return out
end

-- Lowest gui y a toast column whose left edge is at `toastLeft` (right edge `toastRight`) may reach: above the
-- centre band when the column reaches into it sideways (portrait phones), above the touch RUN / DASH buttons
-- under the column, (kit B U9-9) 6 px above Roblox's jump button, and never into the lower quarter of the screen.
-- (held calls O1) The lower quarter is kept for Roblox's thumbstick: where it is hidden for a docked window on a phone
-- (footFree) the column may reach the screen's foot, less the edge gap (the room under the menu tiles: at 568 x 320 the
-- newest toast leaves the window's title, at 640 x 360 two toasts fit), and the slim vitals bar's top where the bar shows
-- under the column. A card's and the keys-only limit are as before.
-- (U9-9 review) card: the result card's limit. The touch DASH under it is left out and returned as its rows with its
-- stroke ({ Top, Bottom }, gui px): the card lies wholly over it or wholly clear of it (resultSpan), its taps pass through
-- the card. On a touch screen the touch buttons are the card's floor, not the lower quarter (the big phones' DASH reaches
-- into that quarter: a card over it ends at the jump button)
-- (C7 review 2) keysOnly: the buttons alone (the touch RUN / DASH, the jump button) and the screen's foot, not the centre
-- band nor the lower quarter (the floor a toast must never pass, where those two only say where the column should end)
local function bottomLimitFor(toastLeft, toastRight, card, keysOnly)
	local vp = viewportSize()
	local inset = topInset()
	local limit = ((card and isTouchDevice()) or keysOnly) and (vp.Y - inset) or (vp.Y - inset) * 0.72
	if not card and not keysOnly and footFree() then
		limit = vp.Y - inset - EDGE
		if SL.once("vitalsUp", SL.vitalsUp) and hudValue("BottomCentreTop") > 0 and hudValue("BottomCentreRight") > toastLeft and hudValue("BottomCentreLeft") < toastRight then
			limit = math.min(limit, hudValue("BottomCentreTop") - HUD_GAP)
		end
	end
	if not keysOnly and toastLeft < vp.X * (0.5 + CENTRE_BAND) and toastRight > vp.X * (0.5 - CENTRE_BAND) then
		limit = math.min(limit, vp.Y * (0.5 - CENTRE_BAND) - CENTRE_MARGIN - inset)
	end
	local jx0, jx1, jy0 = jumpButton()
	if jx0 and toastRight > jx0 - 6 and toastLeft < jx1 + 6 then
		limit = math.min(limit, jy0 - 6)
	end
	local dash = nil
	for _, b in ipairs((SL.once("touchKeys", SL.touchKeys))) do
		if b.X1 > toastLeft and b.X0 < toastRight then
			if card and b.Dash then
				dash = { Top = b.Y0 - b.Dash, Bottom = b.Y1 + b.Dash, Clear = b.Y0 - TOAST_GAP }
			else
				limit = math.min(limit, b.Y0 - TOAST_GAP)
			end
		end
	end
	return limit, dash
end

-- (playtest 2026-11-28 C7) the shown live game panels the toast column keeps off, as boxes in gui px ({ X0, Y0, X1, Y1 }):
-- TOAST_OBSTACLES and every docked window (NeonKit.OpenDocks: the Care, Arena, Dungeon, Obby and raid gate windows).
-- (C7 review) second: the shown buttons of the TOAST_KEEP_CLEAR panels, as boxes too (NeonKit: neonKitOf, above
-- bottomLimitFor). (held calls O2) noGuide: without the tutorial's guide (toastPlacement's fallback)
-- (lane hc-toast33 fix round 4) the part `name` anywhere in the ScreenGui `gui`, found once and kept while it is in there (the
-- battle HUD is about 900 parts and SL.watchHomes asks for its top card every frame a line shows). One that is not there is
-- looked for again when a part of that name comes into the gui, and at most every half second (one named after it was put in)
function SL.part(gui, name)
	local rec = SL.parts[gui]
	if not rec then
		for old in pairs(SL.parts) do
			if not old.Parent then
				SL.parts[old] = nil
			end
		end
		rec = { Found = {}, Miss = {} }
		SL.parts[gui] = rec
		gui.DescendantAdded:Connect(function(d)
			rec.Miss[d.Name] = nil
		end)
	end
	local obj = rec.Found[name]
	if obj and obj.Name == name and obj:IsDescendantOf(gui) then
		return obj
	end
	local now = os.clock()
	if rec.Miss[name] and now < rec.Miss[name] then
		return nil
	end
	obj = gui:FindFirstChild(name, true)
	rec.Found[name] = obj
	rec.Miss[name] = (not obj) and now + 0.5 or nil
	return obj
end

-- (hc-toast33 fix round 7) guideToo: the tutorial's guide with neither a window nor a watch card (SL.guides)
function SL.obstacles(noGuide, guideToo)
	local out, keep = {}, {}
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return out, keep
	end
	local inset = topInset()
	local function add(list, x0, y0, x1, y1)
		if x1 - x0 > 4 and y1 - y0 > 4 then
			list[#list + 1] = { X0 = x0, Y0 = y0, X1 = x1, Y1 = y1 }
			return list[#list]
		end
		return nil
	end
	local docks = SL.docks() -- (hc-toast33 fix round 2: a phone's closing window is no obstacle any more)
	local guis = {} -- [name] = the ScreenGuis of that name
	for _, gui in ipairs(playerGui:GetChildren()) do
		local name = gui.Name
		guis[name] = guis[name] or {}
		table.insert(guis[name], gui)
	end
	-- obj and every GuiObject above it up to `top` show. (held calls O2, owner decision 31) yielded: a part hidden only
	-- because the tutorial's tile stepped aside for a toast (its ToastYield attribute) counts as shown
	local function shownUpTo(obj, top, yielded)
		local cur = obj
		while cur and cur ~= top do
			if cur:IsA("GuiObject") and not cur.Visible and not (yielded and cur:GetAttribute("ToastYield") == true) then
				return false
			end
			cur = cur.Parent
		end
		return cur == top
	end
	-- the shown panel `name` of the shown ScreenGui `guiName` in `gui`, and its gui's y shift into gui px
	local function panelIn(gui, guiName, name, yielded)
		local obj = gui.Name == guiName and gui:IsA("ScreenGui") and gui.Enabled and SL.part(gui, name)
		if obj and obj:IsA("GuiObject") and shownUpTo(obj, gui, yielded) then
			return obj, gui.IgnoreGuiInset and -inset or 0
		end
		return nil, 0
	end
	local function box(list, part, dy)
		local p, s = part.AbsolutePosition, part.AbsoluteSize
		return add(list, p.X, p.Y + dy, p.X + s.X, p.Y + s.Y + dy)
	end
	-- (pitch4 hc-fold fix round 1 of the Opus stand-in gate, owner decisions 22 / 24: raidfold is "the O2 mechanism") beside
	-- a phone spectator's battle card (its TopCard's WatchDock attribute, BattleController) the tutorial's guide is Nimbus'
	-- lone tile as beside a docked window, so it is kept clear of too (a resting toast stood 3 px under it at 667 x 375)
	local beside, watch = docks[1] ~= nil or guideToo == true, false
	if not beside and not noGuide then
		local battle = playerGui:FindFirstChild("NimbusBattle")
		local top = battle and battle:IsA("ScreenGui") and battle.Enabled and SL.part(battle, "TopCard")
		watch = (top and top:IsA("GuiObject") and top:GetAttribute("WatchDock") == true and shownUpTo(top, battle)) == true
		beside = watch
	end
	for _, spec in ipairs(TOAST_OBSTACLES) do
		-- spec[4]: the tutorial's guide, an obstacle only beside a docked window or a phone spectator's card (Guide; its Gap
		-- is KEEP_CLEAR_GAP's)
		for _, gui in ipairs((not spec[4] or (beside and not noGuide)) and guis[spec[1]] or {}) do
			local obj, dy = panelIn(gui, spec[1], spec[2], spec[4])
			if obj then
				-- spec[3]: a holder whose shown children are the panels (the battle keys round Commands' corner, the fighter
				-- and helper cards of the Team)
				for _, part in ipairs(spec[3] and obj:GetChildren() or { obj }) do
					if part:IsA("GuiObject") and part.Visible then
						local b = box(out, part, dy)
						if b and spec[4] then
							b.Guide, b.Gap = true, KEEP_CLEAR_GAP * currentScale()
							b.Watch = watch and true or nil -- (lane hc-small, hc-fold #8) kept clear of for the watch card, no dock
							watch = watch and 2 or false -- (the guide shows beside the watch card)
						end
					end
				end
			end
		end
	end
	-- (fix round 1 of the Opus stand-in gate) with the guide kept clear of beside the watch card the column can take the room
	-- under the menu tiles, whose floor is the lower quarter's soft line (bottomLimitFor) with the thumbstick shown: at 640 x 360
	-- the spectator's vitals bar (its name tab) stands above that line and a toast there sat on it, 0 px. The shown bar is a
	-- panel there too, kept KEEP_CLEAR_GAP off as the guide is; where the room under the tiles then holds no toast the column
	-- stands as without the guide and the tile steps aside while it shows (owner decision 31)
	local vitals = watch == 2 and hud.Gui and hud.Gui:FindFirstChild("Vitals", true)
	if vitals and vitals:IsA("GuiObject") and hud.Gui:IsA("ScreenGui") and hud.Gui.Enabled and shownUpTo(vitals, hud.Gui) and hudValue("BottomCentreTop") > 0 then
		local b = add(out, hudValue("BottomCentreLeft"), hudValue("BottomCentreTop"), hudValue("BottomCentreRight"), viewportSize().Y)
		if b then
			b.Gap = math.max(KEEP_CLEAR_GAP, KEEP_CLEAR_GAP * currentScale())
		end
	end
	for _, spec in ipairs(TOAST_KEEP_CLEAR) do
		for _, gui in ipairs(guis[spec[1]] or {}) do
			local obj, dy = panelIn(gui, spec[1], spec[2])
			if obj then
				for _, d in ipairs(obj:GetDescendants()) do
					if d:IsA("GuiButton") and shownUpTo(d, obj) then
						box(keep, d, dy)
					end
				end
			end
		end
	end
	for _, d in ipairs(docks) do
		local b = add(out, d.x0, d.y0 - inset, d.x1, d.y1 - inset) -- (OpenDocks: screen px, the top bar included)
		if b then
			b.Win = true -- (SL.find keeps SL.WinAir off it)
		end
	end
	return out, keep
end
local function toastObstacles(noGuide, guideToo)
	return SL.once("obstacles" .. (noGuide and "-" or "") .. (guideToo and "+" or ""), SL.obstacles, noGuide, guideToo)
end

-- (C7) the room (gui px) a column { Right, Top, Width } has above its lowest allowed y and the panels under it; 0 when a
-- panel covers the column's top. (C7 review 2) keysOnly: down to the panels and buttons only (bottomLimitFor)
local function columnRoom(c, panels, keysOnly)
	local vp = viewportSize()
	local k = currentScale()
	local left, right = vp.X - c.Right - c.Width, vp.X - c.Right
	local bottom = bottomLimitFor(left, right, nil, keysOnly)
	for _, p in ipairs(panels) do
		if p.X1 > left and p.X0 < right and p.Y1 > c.Top then
			if p.Y0 <= c.Top then
				return 0
			end
			bottom = math.min(bottom, p.Y0 - (p.Gap or TOAST_GAP * k)) -- (held calls O2: the guide's own Gap)
		end
	end
	return bottom - c.Top
end

-- (C7 review 2) the design px the newest live toast takes whole (its wood edge included) in a column `w` design px wide:
-- its card as sized at the column's width now, else its text measured at `w` (a toast re-wrapped in a narrower column is
-- taller); a one-line toast's MIN_TOAST_H when no toast shows
local function newestNeed(w)
	if SL.need then
		return SL.need -- (lane hc-toast33 fix round 1) a slim line's height, whatever its text (SL.slot): one place for every toast
	end
	local newest = toasts[#toasts]
	-- (C7 review 3b) the last toast leaving: the column keeps its place for it until its slot has gone (COLLAPSE_SECONDS).
	-- 2398361b went back to the corner under the strips at once, so the leaving toast slid 38 px (667 x 375) to 75 px
	-- (640 x 360) down as it faded, at 667 x 375 onto the DASH / RUN
	if not newest and lastDismissed and os.clock() - lastDismissAt < COLLAPSE_SECONDS then
		newest = lastDismissed
	end
	local need = MIN_TOAST_H
	if newest and newest.Card and newest.Card.Size.Y.Scale == 0 then
		local h = newest.Card.Size.Y.Offset
		-- (pitch4 hc-fold fix round 2 of the Opus stand-in gate) the card's height as sized at each width it has stood at,
		-- kept (per text and screen scale): a width it has stood at is judged by that height, not by the measure. The current
		-- width read the live card and every other width the measure, which can disagree by lines (the smoke world's measure
		-- is one line), so each placement's pick reversed the next: at 844 x 390 beside a watched duel's tile a level-up toast
		-- jumped between the Gift's corner and the left of the card every half second, and a toast back from waiting took
		-- the newest one's place
		local key = newest.Label and string.format("%d|%.3f|%s", w, currentScale(), tostring(newest.Label.Text)) or nil
		if math.abs(w - toastWidth) > 0.5 and newest.Label then
			local known = newest.LiveAt and newest.LiveAt[key]
			if known then
				h = known
			else
				local okM, m = pcall(Theme.Measure, newest.Label.Text, "Toast", TOAST_TEXT_SIZE, w - 2 * TOAST_PAD - (TOAST_ICON + 10))
				if okM and typeof(m) == "Vector2" then
					h = 2 * TOAST_PAD + TOAST_LIP + math.max(TOAST_TEXT_MIN, math.ceil(m.Y - 0.01))
				end
			end
		elseif key then
			newest.LiveAt = newest.LiveAt or {}
			newest.LiveAt[key] = h
		end
		need = math.max(need, h + 2 * TOAST_EDGE)
	end
	return need
end

-- (lane hc-toast33) the fight strip's card test (stripBox) is SL.home's now: a fighter's shown top card, no window docked

-- (review C) the shown action keys a fight strip keeps off, boxes in gui px { X0, Y0, X1, Y1 }: the battle HUD's keys
-- (NimbusBattle's Commands) and MovementController's (MobileControls: RUN, DASH)
function SL.stripKeys()
	local out = {}
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return out
	end
	local inset = topInset()
	local function add(gui, holder)
		if not (gui and gui:IsA("ScreenGui") and gui.Enabled and holder) then
			return
		end
		local dy = gui.IgnoreGuiInset and -inset or 0
		for _, d in ipairs(holder:GetDescendants()) do
			if d:IsA("GuiButton") and d.AbsoluteSize.X > 4 and d.AbsoluteSize.Y > 4 then
				local cur, shown = d, true
				while cur and cur ~= gui do
					if cur:IsA("GuiObject") and not cur.Visible then
						shown = false
						break
					end
					cur = cur.Parent
				end
				if shown then
					local p, s = d.AbsolutePosition, d.AbsoluteSize
					out[#out + 1] = { X0 = p.X, Y0 = p.Y + dy, X1 = p.X + s.X, Y1 = p.Y + s.Y + dy }
				end
			end
		end
	end
	local battle = playerGui:FindFirstChild("NimbusBattle")
	add(battle, battle and SL.part(battle, "Commands"))
	local mobile = playerGui:FindFirstChild("MobileControls")
	add(mobile, mobile)
	return out
end
local function stripKeys()
	return (SL.once("stripKeys", SL.stripKeys))
end

-- (lane hc-toast33) a short landscape touch phone: the slim line's screens (TOASTFIGHT stripBox's test)
function SL.phone()
	if not isTouchDevice() then
		return false
	end
	local vp = viewportSize()
	local kit = neonKitOf()
	if kit and type(kit.ShortLandscape) == "function" then
		return kit.ShortLandscape(vp.X, vp.Y) == true
	end
	return vp.X >= vp.Y and vp.Y <= 500
end

-- (lane hc-toast33) the docked windows (NeonKit.OpenDocks), {} with none. (fix round 2) Not one that is closing: a window gives
-- the thumbstick back at once but stays listed while it slides out (about 0.13 s), and SL.home read it as a bare dock that keeps
-- the thumbstick, so the old tall card flashed for 4 frames at every close
function SL.docks()
	return (SL.once("docks", function()
		local kit = neonKitOf()
		if not kit or SL.closing() then
			return {}
		end
		local ok, list = pcall(kit.OpenDocks)
		return (ok and type(list) == "table") and list or {}
	end))
end

-- (lane hc-toast33 fix round 2) a docked window is on its way out: Roblox's touch controls came back (MenuController.
-- SetTouchHidden) less than SL.Settle s ago and a window is still listed. Never in a fight, never for a bare dock (it does not
-- touch the controls)
function SL.closing()
	if not SL.thumbBack or os.clock() - SL.thumbBack > SL.Settle or not SL.phone() then
		return false
	end
	local kit = neonKitOf()
	local ok, list = pcall(kit and kit.OpenDocks or nil)
	return ok and type(list) == "table" and list[1] ~= nil
end

-- (lane hc-toast33) the battle HUD's shown top card, gui px { X0, Y0, X1, Y1 }, else nil
function SL.topCard()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("NimbusBattle")
	if not (gui and gui:IsA("ScreenGui") and gui.Enabled) then
		return nil
	end
	local top = SL.part(gui, "TopCard")
	if not (top and top:IsA("GuiObject")) then
		return nil
	end
	local cur = top
	while cur and cur ~= gui do
		if cur:IsA("GuiObject") and not cur.Visible then
			return nil
		end
		cur = cur.Parent
	end
	local p, s = top.AbsolutePosition, top.AbsoluteSize
	if s.X < 40 or s.Y < 10 then
		return nil
	end
	local dy = gui.IgnoreGuiInset and -topInset() or 0
	return { X0 = p.X, Y0 = p.Y + dy, X1 = p.X + s.X, Y1 = p.Y + s.Y + dy }
end

-- (lane hc-toast33 fix round 4) the shown cards a fight ends with (SL.EndCards: the raid's, the duel's and the ring run's result
-- card, the Dungeon's end card, (fix round 5) the loss screen's), gui px, with the hard shadow they draw to the right and under
-- them. For the slim line only: the column's cards stand where they stood (toastObstacles does not name them)
-- parts (fix round 5): only a card named so in SL.EndCards, as what it shows and the screen round it (SL.cardParts)
function SL.endCards(parts)
	local out = {}
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	for _, spec in ipairs(playerGui and SL.EndCards or {}) do
		local gui = playerGui:FindFirstChild(spec[1])
		local card = gui and gui:IsA("ScreenGui") and gui.Enabled and SL.part(gui, spec[2]) or nil
		local cur = card
		while cur and cur ~= gui do
			if cur:IsA("GuiObject") and not cur.Visible then
				card = nil
			end
			cur = cur.Parent
		end
		if card and card:IsA("GuiObject") and card.AbsoluteSize.X > 4 and card.AbsoluteSize.Y > 4 then
			local dy = gui.IgnoreGuiInset and -topInset() or 0
			if parts then
				if spec[3] then
					SL.cardParts(card, dy, out)
				end
			else
				local p, s = card.AbsolutePosition, card.AbsoluteSize
				out[#out + 1] = { X0 = p.X - STRIP.Edge, Y0 = p.Y + dy - STRIP.Edge, X1 = p.X + s.X + STRIP.Shadow, Y1 = p.Y + s.Y + dy + STRIP.Shadow }
			end
		end
	end
	return out
end

-- (lane hc-toast33 fix round 5) for a line ON `card`, boxes into `out`: its buttons, its painted tiles (each under 0.6 of its
-- height: not its own face), its words as wide as they are drawn, and the screen round it (the HUD under it is covered, so the
-- coins that come back 4 s later do not move the line). The loss screen is as wide as the screen and leaves 31 px under it on a
-- 360 px tall phone, so a line there has to lie on it: in its title row, between the words and the Close
-- (fix round 6) a tile or a button is one box, nothing inside it is looked at: a pet's ten XP blocks made 93 boxes, and SL.find,
-- cubic in them, held the frame of the loss for about half a second on a phone; its level numbers' pop had it search again each frame
function SL.cardParts(card, dy, out)
	local c, size, vp = card.AbsolutePosition, card.AbsoluteSize, viewportSize()
	for _, b in ipairs({ { -1, -vp.Y, c.X, vp.Y }, { c.X + size.X, -vp.Y, vp.X + 1, vp.Y }, { -1, -vp.Y, vp.X + 1, c.Y + dy }, { -1, c.Y + size.Y + dy, vp.X + 1, vp.Y } }) do
		out[#out + 1] = { X0 = b[1], Y0 = b[2], X1 = b[3], Y1 = b[4] }
	end
	local function walk(parent)
		for _, d in ipairs(parent:GetChildren()) do
			if not d:IsA("GuiObject") or d.Visible then
				local tile = false
				if d:IsA("GuiObject") and d.AbsoluteSize.X > 4 and d.AbsoluteSize.Y > 4 then
					local p, s = d.AbsolutePosition, d.AbsoluteSize
					local key = d:IsA("GuiButton")
					tile = key or (d.BackgroundTransparency < 0.99 and s.Y < 0.6 * size.Y)
					local x1 = tile and p.X + s.X or nil
					if not tile and d:IsA("TextLabel") and d.Text ~= "" and d.TextXAlignment == Enum.TextXAlignment.Left then
						x1 = p.X + math.min(s.X, d.TextBounds.X)
					end
					if x1 then
						local e = key and STRIP.KeyInk or 0
						out[#out + 1] = { X0 = p.X - e, Y0 = p.Y + dy - e, X1 = x1 + e, Y1 = p.Y + s.Y + dy + e }
					end
				end
				if not tile then
					walk(d)
				end
			end
		end
	end
	walk(card)
end

-- (lane hc-toast33) the menu tiles' box and the bottom of their ink (their wood edges, lips and drawn shadows), gui px:
-- { X0, Y0, X1, Y1, InkY1 }, else nil (the column hidden or folded away). (fix round 8) From the column down: a hidden part is left
-- out with all it holds, a pixel icon is not looked into (its cells, over half the parts, are drawn on their tile)
function SL.menuBox()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("NimbusMenu")
	if not (gui and gui:IsA("ScreenGui") and gui.Enabled) then
		return nil
	end
	local column = SL.part(gui, "MenuColumn")
	if not (column and column:IsA("GuiObject")) then
		return nil
	end
	local cur = column
	while cur and cur ~= gui do
		if cur:IsA("GuiObject") and not cur.Visible then
			return nil
		end
		cur = cur.Parent
	end
	local dy = gui.IgnoreGuiInset and -topInset() or 0
	local box, ink = nil, nil
	-- (parts: a part's children; at, size, w: that part's box and its own Size's width in design px, nil for one that is not drawn)
	local function walk(parts, at, size, w)
		local out, stroked = 0, false
		for _, d in ipairs(parts) do
			if d:IsA("GuiObject") then
				if d.Visible then
					local p, s, n = d.AbsolutePosition, d.AbsoluteSize, d.Name
					local drawn = s.X > 0.5 and s.Y > 0.5
					local y1 = p.Y + s.Y + dy
					if drawn and d.BackgroundTransparency < 0.99 then
						ink = math.max(ink or -math.huge, y1)
					end
					local inside = d:GetChildren()
					if inside[1] and d:GetAttribute("PixelIcon") == nil then
						local sx = d.Size.X
						walk(inside, drawn and p, s, sx.Offset > 0 and sx.Scale == 0 and sx.Offset or s.X)
					end
					if drawn and (string.sub(n, 1, 6) == "Entry_" or string.sub(n, 1, 5) == "Gear_") then
						local x0, y0, x1 = p.X, p.Y + dy, p.X + s.X
						box = box and { X0 = math.min(box.X0, x0), Y0 = math.min(box.Y0, y0), X1 = math.max(box.X1, x1), Y1 = math.max(box.Y1, y1) }
							or { X0 = x0, Y0 = y0, X1 = x1, Y1 = y1 }
					end
				end
			elseif at and d:IsA("UIStroke") and d.Enabled ~= false and d.Transparency < 0.99 and d.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				out, stroked = math.max(out, d.Thickness * (size.X / math.max(1e-3, w))), true
			end
		end
		if stroked then
			ink = math.max(ink or -math.huge, at.Y + size.Y + dy + out)
		end
	end
	walk(column:GetChildren())
	if not box or not ink then
		return nil
	end
	box.InkY1 = ink
	return box
end

-- (lane hc-toast33, owner decision 39) where a toast's slim line goes now: { Kind = "fight" | "watch" | "dock" | "top", X0, X1,
-- Y0 (gui px of the line's box: its wood edge 2 px outside), MaxLines = 1 | 2 }, or nil, true: the column as built (not a
-- short landscape touch phone; a bare dock that keeps the thumbstick, which no game window does; a fighter beside a dock).
--   fight: a fighter's top card shown and no window docked: TOASTFIGHT's strip as built (toastPlacement), one line
--   watch: a spectator's card (no InBattle): as wide as the card, under its drawn shadow; a window docked meanwhile caps its
--          right end SL.WinAir px left of the window; one line (under the column's width so: the dock home, else the slot)
--   dock:  a docked window with the thumbstick hidden (footFree): from the menu tiles' left edge, SL.Air under their ink, up to
--          SL.DockW px wide and SL.WinAir px off the window; up to 2 lines
--   top:   none of those: the column's first slot (SL.column's place), up to 2 lines
-- (fix round 1) A home that meets the shown vitals, a key, a HUD corner or a window gives nil too, and toastPlacement puts the
-- line in the column's own slot (SL.slot). Second result true: no slim line at all here (the column as built); third: a home
-- to take where that slot is not clear
-- Read only inside toastPlacement: the 0.5 s follow, each toast, and each frame for SL.Settle s after the home changed (SL.watchHomes;
-- SL.look keeps that to about what the column cost: hc_t33_perf counts it)
function SL.home(noGuide)
	if not SL.phone() then
		return nil, true
	end
	local docks = SL.docks()
	local winX0 = nil
	for _, d in ipairs(docks) do
		if type(d.x0) == "number" then
			winX0 = math.min(winX0 or math.huge, d.x0)
		end
	end
	local fighter = LocalPlayer:GetAttribute((Config.Attr and Config.Attr.InBattle) or "InBattle") ~= nil
	local card = SL.topCard()
	local last = nil
	if fighter and docks[1] ~= nil then
		return nil, true
	end
	if card then
		local x1 = card.X1
		if not fighter and winX0 then
			x1 = math.min(x1, winX0 - SL.WinAir)
		end
		local capped = x1 < card.X1 - 0.5
		local home = { Kind = fighter and "fight" or "watch", X0 = card.X0, X1 = x1, Y0 = card.Y1 + STRIP.Shadow + STRIP.Air + STRIP.Edge,
			MaxLines = 1, Card = card, Capped = capped }
		-- (fix round 1) capped narrower than the column the one line held a stub ("Bear..." in 100 px at 640 x 360): it stands
		-- under the menu tiles beside that window (below), else in the column's slot, else (no slot clear of the window) under
		-- the card after all, on up to 2 lines (`last`: toastPlacement)
		if not (capped and x1 - card.X0 < TOAST_W * currentScale() - 0.5) then
			return home
		end
		home.MaxLines = 2
		last = home
	end
	if docks[1] ~= nil then
		if not footFree() then
			return nil, true
		end
		local menu = SL.once("menuBox", SL.menuBox)
		if not menu then
			return nil, false, last
		end
		local x1 = math.min(menu.X0 + SL.DockW, (winX0 or math.huge) - SL.WinAir)
		local y0 = menu.InkY1 + SL.Air
		-- (lane hc-toast33) its one-line box clear of the vitals and over the floor of the keys and the screen's foot, else the
		-- column's slot (844x390 beside the Food Machine: the menu tiles end low, the vitals under them)
		local k = currentScale()
		local y1 = y0 + (STRIP.H + 2 * TOAST_EDGE) * k + SL.ObAir
		local vitals = SL.vitalsBox(docks)
		-- (fix round 2) with or without a watch card: on the portal pad the level picker docks beside the party card, and the line
		-- lay over the card's foot
		if (vitals and y1 > vitals.Y0) or y1 > bottomLimitFor(menu.X0, x1, nil, true) or not SL.clear(SL.things(true, docks), menu.X0, x1, y0, 1) then
			return nil, false, last
		end
		return { Kind = "dock", X0 = menu.X0, X1 = x1, Y0 = y0, MaxLines = 2 }
	end
	-- (lane hc-toast33, the pitch's top home: bplus_mock.option_BP) left of the coins at the top edge, the column's own width,
	-- as the column's place left of the stack (SL.column's alt); where that is off the screen or meets anything, the column's
	-- slot. (fix round 1: under a climb's top-left card it stood on the climber's vitals or in the middle of the view) Its
	-- one-line box is asked against everything a line keeps off (SL.things) and the centre band's soft floor (bottomLimitFor)
	local k = currentScale()
	local stackLeft = hudValue("TopRightLeft")
	if stackLeft <= 0 then
		return nil
	end
	local x1 = stackLeft - HUD_GAP
	local x0 = x1 - TOAST_W * k
	local y0 = EDGE
	local leftRight = hudValue("TopLeftRight")
	if leftRight > 0 and leftRight > x0 - 4 then
		y0 = math.max(y0, hudValue("TopLeftBottom") + HUD_GAP)
	end
	if x0 < TOUCH_EDGE - 0.5 or not SL.clear(SL.things(noGuide), x0, x1, y0, 1, true) then
		return nil
	end
	return { Kind = "top", X0 = x0, X1 = x1, Y0 = y0, MaxLines = 2 }
end

-- (lane hc-toast33 fix round 1) everything a slim line keeps off, boxes in gui px { X0, Y0, X1, Y1 }: the live panels, the
-- menu tiles and the docked windows (toastObstacles; its TOAST_KEEP_CLEAR buttons too), the battle and touch keys, the HUD's
-- two top corners, the shown vitals bar (docks: not one of them covers, SL.vitalsBox) and the card a fight ends with
function SL.things(noGuide, docks)
	local list, keep = toastObstacles(noGuide)
	list = table.clone(list)
	for _, more in ipairs({ keep, stripKeys(), (SL.once("endCards", SL.endCards)) }) do
		for _, b in ipairs(more) do
			list[#list + 1] = b
		end
	end
	if hudValue("TopRightLeft") > 0 and hudValue("TopRightBottom") > 0 then
		list[#list + 1] = { X0 = hudValue("TopRightLeft"), Y0 = -1, X1 = viewportSize().X, Y1 = hudValue("TopRightBottom") }
	end
	if hudValue("TopLeftRight") > 0 and hudValue("TopLeftBottom") > 0 then
		-- (fix round 2) from the card's own left edge (the HUD's TopLeft holder), not the screen's: under the menu tiles beside the
		-- portal pad's party card there is room
		local holder = hud.Gui and hud.Gui:FindFirstChild("TopLeft")
		local pad = holder and holder:FindFirstChildOfClass("UIPadding")
		list[#list + 1] = { X0 = pad and pad.PaddingLeft.Offset or 0, Y0 = -1, X1 = hudValue("TopLeftRight"), Y1 = hudValue("TopLeftBottom") }
	end
	local vitals = SL.vitalsBox(docks)
	if vitals then
		list[#list + 1] = vitals
	end
	for _, b in ipairs(SL.extra or {}) do
		list[#list + 1] = b
	end
	return list
end

-- (lane hc-toast33 fix round 7) the shown paid boost chips under the coins (BoostBadgeController: "x2 XP - 58m", "x2 Cash"), their
-- wood edge included, gui px
function SL.chips()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("NimbusBoosts")
	local row = gui and gui:IsA("ScreenGui") and gui.Enabled and SL.part(gui, "BoostChips") or nil
	local out, e = {}, STRIP.Edge
	for _, c in ipairs(row and row.Visible and row:GetChildren() or {}) do
		if c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.X > 4 then
			local p, s = c.AbsolutePosition, c.AbsoluteSize
			out[#out + 1] = { X0 = p.X - e, Y0 = p.Y - e, X1 = p.X + s.X + e, Y1 = p.Y + s.Y + e }
		end
	end
	return out
end

-- (lane hc-toast33 fix round 1) whether a slim line of `lines` rows with its box at x0 .. x1 from y0 (gui px) keeps SL.ObAir of
-- air off everything in `list` and stands over the keys' floor; soft: over the centre band's and the lower quarter's too
function SL.clear(list, x0, x1, y0, lines, soft)
	local k = currentScale()
	local e, a = TOAST_EDGE * k, SL.ObAir
	local y1 = y0 + (STRIP.H + (lines - 1) * SL.Row) * k + e
	if y1 + a > bottomLimitFor(x0, x1, nil, true) or (soft and y1 > bottomLimitFor(x0, x1)) then
		return false
	end
	for _, b in ipairs(list) do
		if b.X0 - a < x1 + e and b.X1 + a > x0 - e and b.Y0 - a < y1 and b.Y1 + a > y0 - e then
			return false
		end
	end
	return true
end

-- (lane hc-toast33 fix round 2; it was SL.corner: under the coins only) one more place for a slim line where the column has
-- none that is clear (the portal pad: the party card in the middle, the vitals and the keys under it, the wallet's three strips
-- on the right): the best free room between everything a line keeps off (SL.things), Roblox's own two controls while they show
-- and the middle of the view. Tried: under each thing and at the top edge, up to each thing's left side and to the screen's
-- right edge, from the nearest thing on the left. Best: the widest (up to TOAST_W, at least SL.FreeW), 2 lines before 1. Where
-- the room under the party card is a hair too low for a line (35.8 px at 640 x 360, 33.2 px at 568 x 320 with 3 or 4 in the
-- party) a thin one-line line stands in its middle, whole and on nothing.
-- `docks`: the docked windows; parts (fix round 5): on the loss screen's card, off what it shows (SL.endCards; nil with none).
-- -> { Top, Right, Width (design px), Lines, Thin } or nil
function SL.find(docks, parts)
	local k, vp = currentScale(), viewportSize()
	local inset = topInset()
	local foot, e = vp.Y - inset, math.ceil(TOAST_EDGE * k - 1e-6) -- (the wood edge is drawn in whole px)
	local list = parts and SL.endCards(true) or SL.things(true, docks)
	if parts and not list[1] then
		return nil
	end
	local okT, on = pcall(function()
		return GuiService.TouchControlsEnabled
	end)
	local jx0, jx1, jy0 = jumpButton()
	if jx0 and not (okT and on == false) then
		list[#list + 1] = { X0 = jx0, Y0 = jy0, X1 = jx1, Y1 = foot }
		list[#list + 1] = { X0 = 25, Y0 = jy0, X1 = 95, Y1 = foot } -- (the thumbstick: the jump button's size and rows, at the left)
	end
	for _, b in ipairs(stripKeys()) do -- (the keys by their wood edges)
		list[#list + 1] = { X0 = b.X0 - STRIP.KeyInk, Y0 = b.Y0 - STRIP.KeyInk, X1 = b.X1 + STRIP.KeyInk, Y1 = b.Y1 + STRIP.KeyInk }
	end
	-- (the same things in the same places: the last answer; the column is placed each frame for SL.Settle s after a change)
	local sig = { string.format("%d,%d,%d", vp.X, vp.Y, inset) }
	for i, b in ipairs(list) do
		sig[i + 1] = string.format("%.1f,%.1f,%.1f,%.1f", b.X0, b.Y0, b.X1, b.Y1)
	end
	local key = table.concat(sig, "|")
	local memo = parts and SL.onCard or SL.extra and SL.offChips or SL.free
	if memo.Key == key then
		return memo.Best
	end
	local rights = { vp.X - TOUCH_EDGE }
	for _, b in ipairs(list) do
		rights[#rights + 1] = math.min(vp.X - TOUCH_EDGE, b.X0 - (b.Win and SL.WinAir or SL.ObAir + e))
	end
	local mid = { X0 = vp.X * (0.5 - CENTRE_BAND), Y0 = vp.Y * (0.5 - CENTRE_BAND) - inset, X1 = vp.X * (0.5 + CENTRE_BAND), Y1 = vp.Y * (0.5 + CENTRE_BAND) - inset }
	local best = nil
	-- a line `h` screen px high (its box) with its top at y, `air` over and under its ink
	local function try(y, h, air, lines, thin, worth)
		if y - e < 0 or y + h + e + air > foot + 0.05 then
			return
		end
		for _, r in ipairs(rights) do
			local x0 = TOUCH_EDGE
			local function past(b, sideAir, over)
				if b.X0 < r and b.Y0 - over < y + h + e and b.Y1 + over > y - e then
					x0 = math.max(x0, b.X1 + sideAir)
				end
			end
			for _, b in ipairs(list) do
				past(b, SL.ObAir + e, air - 0.05)
			end
			past(mid, 0, 0)
			for w = math.min(TOAST_W, math.floor((r - x0) / math.max(0.01, k) + 1e-6)), math.ceil(SL.FreeW / math.max(0.01, k)), -1 do
				if math.abs(w * k - math.floor(w * k + 0.5)) < 1e-3 then -- (whole screen px, as SL.column's narrowed widths)
					local score = w * worth
					if not best or score > best.Score + 0.5 then
						best = { Top = y, Right = math.ceil(vp.X - r - 1e-6), Width = w, Lines = lines, Thin = thin, Score = score }
					end
					break
				end
			end
		end
	end
	local tops = { 0 }
	for _, b in ipairs(list) do
		tops[#tops + 1] = b.Y1
	end
	for i, y in ipairs(tops) do
		local top = math.max(EDGE, math.ceil(y + (i == 1 and 0 or SL.ObAir + e) - 1e-6))
		try(top, STRIP.H * k, SL.ObAir, 1, nil, 1)
		try(top, (STRIP.H + SL.Row) * k, SL.ObAir, 2, nil, 1.6)
	end
	if not best or best.Lines < 2 then
		for i = 2, #tops do
			-- (in the middle of its gap, at most the full air under the thing above)
			local h, y = (STRIP.H - SL.Thin) * k, tops[i]
			for t = math.ceil(y + SL.ObAir + e), math.ceil(y + e + SL.ThinAir), -1 do
				try(t, h, math.min(SL.ObAir, math.max(SL.ThinAir, t - e - y - 0.7)), 1, true, 0.95)
			end
		end
	end
	memo.Key, memo.Best = key, best
	return best
end

-- (lane hc-toast33 fix round 1) the slim line in the column's own slot: where none of SL.home's homes is clear. The column's
-- place (SL.column) found for a slim line's height, not the toast's text, so every toast stands in the same place: for the
-- 2-line box first, else for the 1-line one; the first whose line meets nothing, else the column's own choice.
-- -> toastPlacement's table, Home "slot"
function SL.slot(noGuide)
	local k, vp = currentScale(), viewportSize()
	local spots = {}
	for lines = 2, 1, -1 do
		SL.need = STRIP.H + (lines - 1) * SL.Row + 2 * TOAST_EDGE
		local ok, c = pcall(SL.column, noGuide)
		SL.need = nil
		if not ok then
			error(c, 0)
		end
		spots[#spots + 1] = c
	end
	-- clear of everything, else of everything but the tutorial's guide (its tile steps aside: owner decision 31)
	local best = nil
	for _, bare in ipairs({ noGuide == true, true }) do
		local things = SL.things(bare)
		for _, c in ipairs(spots) do
			local x1 = vp.X - c.Right
			if not best and SL.clear(things, x1 - c.Width * k, x1, c.Top, 1) then
				best = c
			end
		end
	end
	local docks = SL.docks()
	best = best or SL.find(docks) or SL.find(docks, true) -- (fix round 5: beside the loss screen's card, else on it)
	local clear = best ~= nil
	best = best or spots[1]
	-- (fix round 7) on a running boost's chips: a place off them (and off the tutorial's guide) where one as good is free, as wide and
	-- as many lines, so no word is lost for it (the portal pad at 720 to 800 x 360: 24 px lower); else where it is
	local chips = clear and SL.chips() or {}
	local x1, lines = vp.X - best.Right, best.Lines or 2
	for _, b in ipairs(chips) do
		if b.X0 < x1 and b.X1 > x1 - best.Width * k and b.Y1 > best.Top and b.Y0 < best.Top + (STRIP.H + (lines - 1) * SL.Row) * k then
			for _, g in ipairs(SL.guides() or {}) do
				chips[#chips + 1] = g
			end
			SL.extra = chips
			local ok, off = pcall(SL.find, docks)
			SL.extra = nil
			if ok and off and off.Width >= best.Width and (off.Lines or 2) >= lines and off.Thin == best.Thin then
				best = off
			end
			break
		end
	end
	-- (fix round 4) beside the card a fight ends with: a line left of it would slide in over it from the screen's right edge
	local past = false
	for _, b in ipairs(SL.endCards()) do
		past = past or (b.X1 > vp.X - best.Right - best.Width * k and b.Y1 > best.Top and b.Y0 < best.Top + (STRIP.H + SL.Row) * k)
	end
	return {
		Top = best.Top,
		Right = best.Right,
		Width = best.Width,
		Bottom = best.Top + (STRIP.H + SL.Row + 2 * TOAST_EDGE) * k + 1,
		Keep = best.Keep,
		Guides = best.Guides,
		Strip = true,
		Home = "slot",
		-- (fix round 2: over a bar or a key after all, never the taller box)
		MaxLines = clear and (best.Lines or 2) or 1,
		Thin = best.Thin,
		InPlace = docks[1] ~= nil or past or nil, -- (a slide in or out would cross the docked window, the end card)
		Clear = clear, -- (it meets nothing a line keeps off)
	}
end

-- (lane hc-toast33) the box of the HUD's vitals bar in gui px while it shows (the bar is found once and kept), else nil.
-- nil too where one of `docks` (NeonKit.OpenDocks) covers it: the window is drawn over it and the HUD moves it clear on its
-- next layout poll (HudController LAYOUT_POLL, up to 0.5 s; U9-7 look), so the dock home does not wait for it
function SL.vitalsBox(docks)
	local gui = hud.Gui
	if not (gui and gui.Parent and gui:IsA("ScreenGui") and gui.Enabled) then
		return nil
	end
	local vit = SL.vitals
	if not (vit and vit.Parent and vit:IsDescendantOf(gui)) then
		vit = gui:FindFirstChild("Vitals", true)
		SL.vitals = vit
	end
	if not (vit and vit:IsA("GuiObject")) then
		return nil
	end
	local cur = vit
	while cur and cur ~= gui do
		if cur:IsA("GuiObject") and not cur.Visible then
			return nil
		end
		cur = cur.Parent
	end
	local dy = gui.IgnoreGuiInset and -topInset() or 0
	local p, s = vit.AbsolutePosition, vit.AbsoluteSize
	for _, d in ipairs(docks or {}) do
		if type(d.x0) == "number" and d.x0 < p.X + s.X and d.x1 > p.X and d.y0 < p.Y + s.Y + dy and d.y1 > p.Y + dy then
			return nil
		end
	end
	-- (fix round 1: the whole bar, its name tab too where the HUD counts it: BottomCentreTop)
	local top = p.Y + dy
	if hudValue("BottomCentreTop") > 0 then
		top = math.min(top, hudValue("BottomCentreTop"))
	end
	return { X0 = p.X, Y0 = top, X1 = p.X + s.X, Y1 = p.Y + s.Y + dy }
end

-- (lane hc-toast33) the slim line re-homes on the frame a window docks or goes, or the watch card comes or goes (the column's
-- 0.5 s follow came up to 4 frames late: the line stood over a docking Food Machine). Only while a toast shows on a phone; a
-- count, a flag and a box compared, no search (SL.part)
function SL.watchHomes()
	if #toasts == 0 or not SL.phone() then
		SL.lastHomeKey = nil
		return
	end
	local kit = neonKitOf()
	local n = 0
	if kit then
		local ok, list = pcall(kit.OpenDocks)
		n = (ok and type(list) == "table") and #list or 0
	end
	local key = n .. (SL.topCard() and "c" or "") .. (footFree() and "f" or "")
	-- (fix round 4) the card a fight ends with: come, gone or moved (the Dungeon's moves when the wallet comes back)
	local ended = SL.endCards()
	for _, b in ipairs(ended) do
		key = key .. string.format("e%d,%d,%d,%d", b.X0, b.Y0, b.X1, b.Y1)
	end
	local now = os.clock()
	-- (fix round 5) also on a line's first frame while such a card shows: a lost floor's line and the End that opens the loss
	-- screen come in one step, the line first, so it was placed before the card was there and lay on its Close for 0.5 s
	if key ~= SL.lastHomeKey and (SL.lastHomeKey ~= nil or ended[1] ~= nil) then
		SL.settleUntil = now + SL.Settle -- (the menu tiles step aside, the window slides in: placed each frame meanwhile)
	end
	SL.lastHomeKey = key
	if SL.settleUntil and now <= SL.settleUntil then
		NotifyController.PlaceColumn()
	end
	-- (fix round 5) a line still sliding in as such a card comes, its place now on or left of it: there at once, not over the card
	for _, toast in ipairs((ended[1] and columnPlace and columnPlace.InPlace) and toasts or {}) do
		if toast.SlideIn and not toast.Dead and toast.Card.Position.X.Offset ~= 0 then
			toast.SlideIn:Cancel()
			toast.Card:SetAttribute("InPlace", true)
			toast.Card.Position = UDim2.new(0, 0, 0, 0)
		end
	end
end

-- (held calls TOASTFIGHT) the STRIP_FORMS row `text` (in this device's words) matches, its index and its forms
local function stripRow(text)
	text = tostring(text or "")
	for i, row in ipairs(STRIP_FORMS) do
		local caps = { string.match(text, row[1]) }
		if caps[1] ~= nil then
			local ok, forms = pcall(row[2], (table.unpack or unpack)(caps))
			if ok and type(forms) == "table" and forms[1] then
				return i, forms
			end
		end
	end
	return nil, nil
end

-- (held calls TOASTFIGHT) what the strip shows of `text` in `room` design px at the toast's 18 px: the first of its
-- STRIP_FORMS forms that fits, else its first sentence (up to the first . ! ? followed by a space or the end) when that
-- fits, else that sentence cut at a word end with "..."
local function stripText(text, room, width)
	text = tostring(text or "")
	width = width or function(s)
		local ok, m = pcall(Theme.Measure, s, "Toast", TOAST_TEXT_SIZE)
		return (ok and typeof(m) == "Vector2") and m.X or (#s * TOAST_TEXT_SIZE * 0.6) -- (Theme.Measure has the face's spare)
	end
	local _, forms = stripRow(text)
	for _, f in ipairs(forms or {}) do
		if width(f) <= room then
			return f
		end
	end
	local sentence = text
	local stop = string.find(text, "[%.!%?]%s")
	if stop then
		sentence = string.sub(text, 1, stop)
	end
	if forms and forms[#forms] then
		sentence = forms[#forms]
	end
	if width(sentence) <= room then
		return sentence
	end
	local out = ""
	for word in sentence:gmatch("%S+") do
		local try = (out == "") and word or (out .. " " .. word)
		if width((try:gsub("[%.,:;!%?]+$", "")) .. "...") > room then
			break
		end
		out = try
	end
	out = out:gsub("[%.,:;!%?]+$", "")
	if out == "" then
		-- (review C) a first word wider than the strip: its first 8 characters, not bytes (a name's accent or emoji whole:
		-- UTF-8's lead byte and its continuation bytes walked as one character)
		local chars = {}
		for ch in sentence:gmatch("[\1-\127\194-\244][\128-\191]*") do
			if #chars >= 8 then
				break
			end
			chars[#chars + 1] = ch
		end
		out = table.concat(chars)
	end
	return out .. "..."
end

-- (lane hc-toast33 fix round 1) a text's one-line width in the toast's own face at its 18 px (design px), read from a hidden
-- label with the toast label's font under the toast column's scale: what the label draws. Theme.Measure asks TextService for
-- the Enum fallback (Builder Sans Bold) and widens it; Roblox draws the face (Nunito ExtraBold) 0.86 to 0.92 of that, so words
-- that fit one line took two and a narrowing made the lone last word it was for. (the measure only while the label reads 0:
-- the face not loaded). Kept per text, at most SL.WMax of them, at one scale; SL.refit forgets them when the face lands
function SL.width(text)
	local p = SL.probe
	if not (p and p.Parent) then
		if not UI.Stack then
			local ok, m = pcall(Theme.Measure, text, "Toast", TOAST_TEXT_SIZE)
			return (ok and typeof(m) == "Vector2") and m.X or (#text * TOAST_TEXT_SIZE * 0.6)
		end
		-- (above the screen, see-through and empty at rest; under its own scale, the stack's)
		local box = newFrame(UI.Gui, "ToastMeasure", { Position = UDim2.fromOffset(0, -2000), Size = UDim2.fromOffset(2000, 60) })
		SL.probeScale = Instance.new("UIScale")
		SL.probeScale.Name = "ViewportScale"
		SL.probeScale.Parent = box
		p = newText(box, "Measure", "", "Toast", TOAST_TEXT_SIZE, SIGN.Text, { TextTransparency = 1 })
		p.TextWrapped = false
		p.TextTruncate = Enum.TextTruncate.None
		SL.probe = p
	end
	local k = UI.StackScale and UI.StackScale.Scale or currentScale()
	if math.abs(SL.probeScale.Scale - k) > 1e-6 then
		SL.probeScale.Scale = k
	end
	if SL.wK ~= k or SL.wN >= SL.WMax then
		SL.wK, SL.wN, SL.wMemo = k, 0, {}
	end
	local w = SL.wMemo[text]
	if w == nil then
		p.Text = text
		w = p.TextBounds.X / math.max(0.01, k)
		p.Text = ""
		if w <= 0 then
			local ok, m = pcall(Theme.Measure, text, "Toast", TOAST_TEXT_SIZE)
			return (ok and typeof(m) == "Vector2") and m.X or (#text * TOAST_TEXT_SIZE * 0.6)
		end
		SL.wMemo[text], SL.wN = w, SL.wN + 1
	end
	return w
end

-- (lane hc-toast33) `text` wrapped on spaces at `room` design px by one-line widths (a word wider than the room on its own
-- line) -> its lines
function SL.wrap(text, room)
	local lines, cur = {}, ""
	for word in tostring(text):gmatch("%S+") do
		local try = (cur == "") and word or (cur .. " " .. word)
		if cur == "" or SL.width(try) <= room then
			cur = try
		else
			lines[#lines + 1] = cur
			cur = word
		end
	end
	if cur ~= "" then
		lines[#lines + 1] = cur
	end
	return lines
end

-- (lane hc-toast33) `lines` end on one lone word under a line of 3 or more words. (fix round 4) A last word in brackets is no
-- lone word: "Berry Farm is now Lv 8! / (-$3.1K)" is two whole parts
function SL.lone(lines)
	local n = #lines
	return n >= 2 and select(2, lines[n]:gsub("%S+", "")) == 1 and not string.find(lines[n], "^%b()$") and select(2, lines[n - 1]:gsub("%S+", "")) >= 3
end

-- (lane hc-toast33 fix round 4) a line ends on "Lv" and its number starts the next one
function SL.lvSplit(lines)
	for i = 1, #lines - 1 do
		if string.find(" " .. lines[i], "%sLv$") and string.find(lines[i + 1], "^%d") then
			return true
		end
	end
	return false
end

-- (lane hc-toast33, S15 #51) the design px (0 .. limit) a label of `room` narrows so its last line is not one lone word under
-- a line of 3 or more words (and, fix round 4, no "Lv" stands apart from its number), its `count` lines kept; 0 when there is
-- none or no narrowing gives one. (fix round 1) By the toast's own face (SL.width), and only where the wrap so read has the
-- `count` lines the label has; the smallest narrowing that holds SL.LoneTol px each way, so the label's own rounding cannot
-- turn it into the lone word it is for
function SL.loneNarrow(text, room, limit, count)
	local lines = SL.wrap(text, room)
	count = count or #lines
	local split = SL.lvSplit(lines)
	if #lines ~= count or not (split or SL.lone(lines)) then
		return 0
	end
	local mended = nil -- (the smallest one that brings "Lv" to its number and leaves a lone word: only where none mends both)
	for cut = 1, math.floor(limit) do
		local good, whole = true, true
		for _, off in ipairs({ 0, -SL.LoneTol, SL.LoneTol }) do
			local again = SL.wrap(text, room - cut + off)
			if #again > count then
				return mended or 0 -- (narrower only takes more lines)
			end
			whole = whole and #again == count and not SL.lvSplit(again)
			good = good and whole and not SL.lone(again)
		end
		if good then
			return cut
		end
		mended = mended or (split and whole and cut) or nil
	end
	return mended or 0
end

-- (lane hc-toast33) whether the slim line's 2-line box at `place` meets nothing its 1-line box does not (owner decision 39:
-- "may wrap to 2 lines where the 2-line box meets nothing new"), each with SL.ObAir of air: the live panels without the
-- tutorial's guide (it steps aside, decision 31), the docked windows, the battle and touch keys, the HUD's corners, the
-- shown vitals bar, and the floor of the touch keys, the jump button and the screen's foot
function SL.wrapOk(place)
	if not (place and (place.MaxLines or 1) >= 2) then
		return false
	end
	local vp = viewportSize()
	local k = currentScale()
	local x1 = vp.X - place.Right
	local x0 = x1 - place.Width * k
	local e = TOAST_EDGE * k
	local y0 = place.Top - e
	local y1a = place.Top + STRIP.H * k + e
	local y1b = place.Top + (STRIP.H + SL.Row) * k + e
	local a = SL.ObAir
	local list = SL.things(true)
	local function meets(b, yb)
		return b.X0 - a < x1 + e and b.X1 + a > x0 - e and b.Y0 - a < yb and b.Y1 + a > y0
	end
	for _, b in ipairs(list) do
		if meets(b, y1b) and not meets(b, y1a) then
			return false
		end
	end
	local floor = bottomLimitFor(x0, x1, nil, true)
	return not (y1b > floor and y1a <= floor)
end

-- (lane hc-toast33, owner decision 39) the slim line's options for `text` (+ its repeat count) in its place, in order: each form
-- (the STRIP_FORMS row's, longest first; else, (fix round 1) the whole text, its first sentence, its first clause) on 1 line,
-- then on 2 lines where the place takes 2 and the 2-line box meets nothing new (SL.wrapOk); last the word-end cut, 1 line.
-- The widths are the toast's own face's (SL.width). -> { { Text, Lines, Narrow, Cut } ... }
-- The fight strip keeps TOASTFIGHT's one line as built (stripText by Theme.Measure).
-- `wrap`: nil = SL.wrapOk(place); true / false to force
function SL.options(text, suffix, place, wrap)
	local room = (place and place.Width or toastWidth) - 2 * STRIP.Side - (STRIP.Chip + STRIP.ChipGap)
	if place and place.Home == "fight" then
		local ok, m = pcall(Theme.Measure, suffix, "Toast", TOAST_TEXT_SIZE)
		local sw = suffix ~= "" and ((ok and typeof(m) == "Vector2") and m.X or (#suffix * TOAST_TEXT_SIZE * 0.6)) or 0
		return { { Text = stripText(text, room - sw) .. suffix, Lines = 1, Narrow = 0, Cut = true } }
	end
	if wrap == nil then
		wrap = SL.wrapOk(place)
	end
	local _, forms = stripRow(text)
	if not forms then
		local sentence = text
		local stop = string.find(text, "[%.!%?]%s")
		if stop then
			sentence = string.sub(text, 1, stop)
		end
		forms = { text }
		if sentence ~= text then
			forms[2] = sentence
		end
		-- (lane hc-toast33) its first clause, where it has two words or more: "You're the trainer!"
		local clause = string.match(sentence, "^(.-): ")
		if clause and select(2, clause:gsub("%S+", "")) >= 2 then
			forms[#forms + 1] = clause .. "!"
		end
		-- (fix round 1) a refusal without its advice: "Your save is still loading", "Prestige from the Home window"
		local bare = string.match(sentence, "^(.-), try again") or string.match(sentence, "^(.-) %b()$")
		if bare and select(2, bare:gsub("%S+", "")) >= 3 then
			forms[#forms + 1] = bare
		end
	end
	local out = {}
	for _, f in ipairs(forms) do
		local t = f .. suffix
		local w = SL.width(t)
		if w <= room + SL.FitTol then
			out[#out + 1] = { Text = t, Lines = 1, Narrow = 0 }
		end
		-- (its 2-line option after its 1-line one always: where the label itself wraps what the measure put on one line)
		if wrap then
			local at = math.min(room, w - 0.5)
			local lines = SL.wrap(t, at)
			local fits = #lines == 2
			for _, l in ipairs(lines) do
				fits = fits and SL.width(l) <= room
			end
			if fits then
				local narrow = SL.loneNarrow(t, room, room / 2, 2)
				out[#out + 1] = { Text = t, Lines = 2, Narrow = narrow }
				if narrow > 0 then
					out[#out + 1] = { Text = t, Lines = 2, Narrow = 0 } -- (the label did not hold it narrowed)
				end
			end
		end
	end
	local sw = suffix ~= "" and SL.width(suffix) or 0
	out[#out + 1] = { Text = stripText(text, room - sw, SL.width) .. suffix, Lines = 1, Narrow = 0, Cut = true }
	return out
end

-- (lane hc-toast33 fix round 4) a reward's sparkle on the chip's top-right corner: the column's own (18 px, SPARKLE_X; its card
-- moves it when it is sized, SL.sizeText), or the slim line's small one (STRIP.Spark). The 18 px one lay on the coin and its tip
-- poked through the line's edge. Made again at its size when the look changes, as see-through as the one it takes over from
function SL.spark(toast, strip)
	local px = strip and STRIP.Spark or TOAST_GLYPH
	if not toast.SparkleHolder or toast.SparklePx == px then
		return
	end
	local a = toast.Shown and 0 or toast.Sparkle.TextTransparency -- (a fade-in still running would end on the old one)
	toast.SparkleHolder:Destroy()
	toast.SparkleX = strip and STRIP.SparkDX or SPARKLE_X
	toast.SparklePx = px
	toast.SparkleHolder, toast.Sparkle = PixelCrisp.Icon(toast.Icon, "sparkle", px, SIGN.GoldDeep, {
		Name = "Sparkle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, toast.SparkleX, 0, strip and STRIP.SparkDY or 2),
		ZIndex = 3,
	})
	toast.Sparkle.TextTransparency = a
end

-- (lane hc-toast33) the slim line's label and card for option `o`: its rows (STRIP.H + (lines - 1) * SL.Row), its label
-- narrowed for a lone last word, wrapped by the label itself (no inserted line break)
function SL.size(toast, o)
	local label, card = toast.Label, toast.Card
	local lines = o.Lines or 1
	local high = STRIP.H - ((toast.SlimPlace and toast.SlimPlace.Thin) and SL.Thin or 0) -- (fix round 2: SL.find's thin line)
	local row = high - 2 * STRIP.Pad - TOAST_LIP + (lines - 1) * SL.Row
	local want = UDim2.new(1, -(STRIP.Chip + STRIP.ChipGap) - (o.Narrow or 0), 0, row)
	card:SetAttribute("Narrow", (o.Narrow or 0) > 0 and o.Narrow or nil)
	if label.Size ~= want then
		label.Size = want
	end
	local cardH = UDim2.new(1, 0, 0, high + (lines - 1) * SL.Row)
	if card.Size ~= cardH then
		card.Size = cardH
	end
end

-- (lane hc-toast33) the slim line's text and rows: the first option whose label holds it whole (TextFits; the guard when the
-- real wrap is looser or stricter than the measure), else the last (the word-end cut). Sets SlimLines
-- (fix round 4) toast.Applying meanwhile: the toast's own TextBounds handler (buildToast) leaves it alone, whenever the signal fires
function SL.apply(toast, place)
	toast.Applying = true
	local ok, err = pcall(SL.pick, toast, place)
	toast.Applying = nil
	if not ok then
		error(err, 0)
	end
end

function SL.pick(toast, place)
	local label, card = toast.Label, toast.Card
	if not (label and card) then
		return
	end
	place = place or toast.SlimPlace or columnPlace
	local suffix = (toast.Count or 1) > 1 and ("  x" .. tostring(toast.Count)) or ""
	local opts = SL.options(toast.Text, suffix, place)
	local pick = opts[#opts]
	local held = false
	for _, o in ipairs(opts) do
		label.Text = o.Text
		SL.size(toast, o)
		if label.TextFits ~= false then
			pick, held = o, true
			break
		end
	end
	-- (fix round 1) not even the word-end cut held (the label draws wider than its face was read): cut shorter
	local room = (place and place.Width or toastWidth) - 2 * STRIP.Side - (STRIP.Chip + STRIP.ChipGap)
	for step = 1, (held or (place and place.Home == "fight")) and 0 or 4 do
		pick = { Text = stripText(toast.Text, room * (1 - 0.1 * step), SL.width) .. suffix, Lines = 1, Narrow = 0, Cut = true }
		label.Text = pick.Text
		SL.size(toast, pick)
		if label.TextFits ~= false then
			break
		end
	end
	label.Text = pick.Text
	SL.size(toast, pick)
	toast.SlimBounds = label.TextBounds.X -- (SL.refit)
	toast.StripText = pick.Text
	toast.SlimLines = pick.Lines
	card:SetAttribute("SlimLines", pick.Lines)
	SL.fitTier(toast)
end

-- (lane hc-toast33 fix round 1) a slim line whose drawn text changed its width by itself (its face landed after it was fitted):
-- the kept widths are forgotten and its form is chosen again, once for each new width
function SL.refit(toast)
	local x = toast.Label.TextBounds.X
	if toast.Refitting or toast.Label.Text ~= toast.StripText or math.abs(x - (toast.SlimBounds or x)) <= 0.5 then
		return
	end
	toast.Refitting = true
	SL.wMemo, SL.wN = {}, 0
	local ok, err = pcall(SL.apply, toast, toast.SlimPlace)
	toast.Refitting = nil
	if not ok then
		warn("[NotifyController] slim line refit: " .. tostring(err))
	end
end

-- (lane hc-toast33, owner decision 39 part 2) a level-up / evolve line: the mock's is_tier
function SL.tier(text)
	text = tostring(text or "")
	return text:find(" reached Lv ", 1, true) ~= nil or text:find("evolve", 1, true) ~= nil
end

-- (lane hc-toast33) the tier look (owner decision 39, the pitch's bplus_mock.tier_edge in the kit's tokens): the face
-- Sign.Selected (the pale-gold body), the 2 px edge Sign.Gold with its outer light Sign.GoldLight top / left and Sign.GoldLip
-- bottom / right, a 2 px Sign.GrassLip frame inside the box above the lip (TierFrame); the lip and the size as every toast's
function SL.paintTier(toast)
	local card = toast.Card
	card.BackgroundColor3 = SIGN.Selected
	if toast.Stroke then
		toast.Stroke.Color = SIGN.Gold
	end
	SL.Kit.Bevel(card, { Px = Theme.Finish and Theme.Finish.Line or 1, Out = TOAST_EDGE, Light = SIGN.GoldLight, Dark = SIGN.GoldLip })
	SL.Kit.Shine(card, { Color = SIGN.Selected })
	local frame = newFrame(card, "TierFrame", { ZIndex = 0 })
	for _, n in ipairs({ "T", "L", "R", "B" }) do
		newFrame(frame, n, { BackgroundTransparency = 0, BackgroundColor3 = SIGN.GrassLip, ZIndex = 0 })
	end
	toast.TierFrame = frame
	card:SetAttribute("Tier", true)
	SL.fitTier(toast)
end

-- (lane hc-toast33) the TierFrame over the card's box (its padding reached back out) in whole screen px: 2 px top, left, right
-- and a 2 px line right above the lip
function SL.fitTier(toast)
	local frame = toast.TierFrame
	if not (frame and frame.Parent) then
		return
	end
	local pad = toast.Card:FindFirstChildOfClass("UIPadding")
	local pl = pad and pad.PaddingLeft.Offset or 0
	local pr = pad and pad.PaddingRight.Offset or 0
	local pt = pad and pad.PaddingTop.Offset or 0
	local pb = pad and pad.PaddingBottom.Offset or 0
	frame.Position = UDim2.new(0, -pl, 0, -pt)
	frame.Size = UDim2.new(1, pl + pr, 1, pt + pb)
	local lipD = (toast.Lip and toast.Lip.Size.Y.Scale == 0) and toast.Lip.Size.Y.Offset or TOAST_LIP
	SL.Kit.Whole(frame, function(sc)
		local t = SL.Kit.Px(2 / math.max(0.01, sc), sc)
		local T, L, R, B = frame:FindFirstChild("T"), frame:FindFirstChild("L"), frame:FindFirstChild("R"), frame:FindFirstChild("B")
		if T then
			T.Position, T.Size = UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, t)
		end
		if L then
			L.Position, L.Size = UDim2.new(0, 0, 0, 0), UDim2.new(0, t, 1, -lipD)
		end
		if R then
			R.Position, R.Size = UDim2.new(1, -t, 0, 0), UDim2.new(0, t, 1, -lipD)
		end
		if B then
			B.Position, B.Size = UDim2.new(0, 0, 1, -lipD - t), UDim2.new(1, 0, 0, t)
		end
	end)
end

-- (lane hc-toast33, #55) the card's finish parts and the tier frame with each part's resting transparency, read once when the
-- toast is built (setToastAlpha fades them with the face, so no ghost frame shows at a slide-in's start or a fade's end)
function SL.finish(toast)
	local out = {}
	for _, name in ipairs({ "FinishBevel", "FinishShadow", "FinishShine", "TierFrame" }) do
		local h = toast.Card:FindFirstChild(name)
		if h and h:IsA("GuiObject") then
			out[#out + 1] = { h, h.BackgroundTransparency }
			for _, d in ipairs(h:GetDescendants()) do
				if d:IsA("GuiObject") then
					out[#out + 1] = { d, d.BackgroundTransparency }
				end
			end
		end
	end
	return out
end

-- (lane hc-toast33, owner decision 39 part 3) a shown tier line badges the Pets tile, the Index-found line the Index tile
-- (MenuController.FlagTile: the badge and one pulse run; never while that window is open)
function SL.flag(toast)
	local id = nil
	if toast.Tier then
		id = "Pets"
	elseif string.match(tostring(toast.Source or toast.Text), "^Pet Index: every (.-) pet found!") then
		id = "Index"
	end
	if not id then
		return
	end
	if SL.Menu == nil then
		local module = script.Parent:FindFirstChild("MenuController")
		local ok, mod = false, nil
		if module then
			ok, mod = pcall(require, module)
		end
		SL.Menu = (ok and type(mod) == "table" and type(mod.FlagTile) == "function") and mod or false
	end
	if SL.Menu then
		pcall(SL.Menu.FlagTile, id)
	end
end

-- (lane hc-toast33, owner decision 39 part 5) "+N Cloud Token(s)" with or without " (pets +M)" -> N, M; else nil
function SL.tokens(text)
	local n, rest = string.match(tostring(text or ""), "^%+(%d+) Cloud Tokens?(.*)$")
	if not n then
		return nil
	end
	if rest == "" then
		return tonumber(n), 0
	end
	local m = string.match(rest, "^ %(pets %+(%d+)%)$")
	if m then
		return tonumber(n), tonumber(m)
	end
	return nil
end

function SL.tokenText(n, m)
	local t = "+" .. tostring(n) .. " Cloud Token" .. (n ~= 1 and "s" or "")
	if m and m > 0 then
		t = t .. " (pets +" .. tostring(m) .. ")"
	end
	return t
end

-- Where the toast column goes: { Top, Right (padding from the right edge), Bottom (lowest y), Width (design px) } in gui px.
-- Normally the top-right corner (below the HUD's currency stack when that sits there). On a short screen
-- where not even one toast fits between that stack and the touch buttons, the column moves to the left of
-- the stack instead; on a narrow screen it also stays below the top-left panel when the two would overlap.
-- (held calls O2) noGuide: the tutorial's guide left out of the obstacles (the fallback below)
-- (lane hc-toast33) the column's place as built: SL.column; toastPlacement puts the slim line first on a phone (SL.place)
function SL.column(noGuide)
	local side = isTouchDevice() and TOUCH_EDGE or EDGE
	local k = currentScale()
	local vp = viewportSize()
	local width = TOAST_W * k
	local right = side
	local top = EDGE
	local rightBottom = hudValue("TopRightBottom")
	if rightBottom > 0 then
		top = rightBottom + HUD_GAP
		-- (kit-b) on a portrait screen the gift's square under the strips (GiftLeft / GiftTop / GiftSize) would eat the
		-- column's room as a stack of strips would (HudController lines those up in one row there): the column starts
		-- level with the square, left of it, the square's own gap (HudController K.GIFT_GAP) away, so the cards' text
		-- stays in the screen's right part
		if vp.Y > vp.X and hudValue("GiftSize") > 0 and hudValue("GiftLeft") > 0 then
			right = math.max(side, vp.X - hudValue("GiftLeft") + GIFT_GAP * k)
			top = hudValue("GiftTop")
		end
		local left = vp.X - right - width
		local room = (bottomLimitFor(left, vp.X - right) - top) / math.max(0.01, k)
		local stackLeft = hudValue("TopRightLeft")
		-- (playtest 2026-11-28 C1) a toast keeps all its lines now, so the corner has to hold the newest toast whole, not
		-- one line: where it cannot (a 4-line toast at 844 x 390 reached over the touch DASH) the column moves left of the
		-- stack when it has more room there
		-- (C7 review) measured at the column's full width, as both columns here are: a toast re-wrapped in a column
		-- narrowed beside a panel is taller, and judging the corner by that height flipped the column between the corner
		-- (narrowed beside the 360 x 640 menu tiles) and the left of the strips (over the tiles) every half second
		local need = newestNeed(TOAST_W)
		if room < need and stackLeft > 0 then
			local altRight = math.max(side, vp.X - stackLeft + HUD_GAP)
			-- (C7 review) never past the screen's left edge: the column left of the stack is narrowed to the edge (a 360 x 640
			-- phone's column began at x = -4), and taken only while it keeps MIN_TOAST_W
			local altWidth = math.min(width, vp.X - altRight - side)
			local altRoom = (bottomLimitFor(vp.X - altRight - altWidth, vp.X - altRight) - EDGE) / math.max(0.01, k)
			if altWidth >= MIN_TOAST_W * k - 0.5 and (room < (SL.need or MIN_TOAST_H) or altRoom > room) then
				right = altRight
				width = altWidth
				top = EDGE
			end
		end
	end
	local toastLeft = vp.X - right - width
	local leftRight = hudValue("TopLeftRight")
	if leftRight > 0 and leftRight > toastLeft - 4 then
		top = math.max(top, hudValue("TopLeftBottom") + HUD_GAP)
	end
	-- (playtest 2026-11-28 C7) the column keeps off the live game panels (it drew over the dungeon's run card, the ring's
	-- between-round card, the Care windows and the Index tile at 360x640): where a panel takes its room it stays put while
	-- two toasts still fit above the panel, else it takes the roomiest of: its corner above the panel, beside the panel on
	-- its left (at the top edge when that is clear of the currency strips), narrowed to the panel's right (>= MIN_TOAST_W)
	-- or under it; (C7 review) where none of those fits a toast, a column narrowed between the panels (see below); where
	-- none fits a toast at all (a phone in a fight: the owner's call, playtest 1128 group A "held"), its corner as before,
	-- inside the screen, and no toast on a TOAST_KEEP_CLEAR button (it waits for room instead)
	local panels, keep = toastObstacles(noGuide)
	-- (pitch4, owner decision 35) the tutorial's guide is one of them (beside a docked window): trimToasts drops a toast it
	-- pushes out at once. (Fix round 2 of the Opus stand-in gate) its boxes too: a toast that would slide across it shows and
	-- goes in its place (slidesOverGuide)
	local guides = nil
	for _, p in ipairs(panels) do
		if p.Guide then
			guides = guides or {}
			guides[#guides + 1] = p
		end
	end
	local base = { Right = right, Top = top, Width = width }
	local room = columnRoom(base, panels)
	if #panels > 0 and room < (SL.need or (2 * MIN_TOAST_H + TOAST_GAP)) * k then -- (fix round 1: one slim line, SL.slot)
		-- (C7 review 2) a spot is taken only where the newest toast, whole at the spot's width, stays above every panel and
		-- button under it: a spot was taken for its room for a one-line toast (MIN_TOAST_H), and as trimToasts keeps the
		-- newest toast whatever its height, a ring fight's three-line toasts (80 px) ran from a spot under the top card with
		-- 50 px of room onto the battle keys' DASH and the touch RUN on a 667 x 375 / 640 x 360 phone. (The centre band and
		-- the lower quarter stay soft floors, as for the newest toast anywhere: a long toast in the column narrowed beside the
		-- 360 x 640 menu tiles reaches past them.) Where no spot holds it, the corner as before (held)
		local needs = {} -- design width -> newestNeed
		local function holds(c, r, list)
			if r < (SL.need or MIN_TOAST_H) * k then
				return false
			end
			local w = math.min(TOAST_W, math.floor(c.Width / math.max(0.01, k) + 1e-6))
			needs[w] = needs[w] or newestNeed(w)
			local need = needs[w] * k
			return r >= need or columnRoom(c, list, true) >= need
		end
		local best, bestRoom = holds(base, room, panels) and base or nil, room
		local stackLeft = hudValue("TopRightLeft")
		local function try(c)
			if vp.X - c.Right - c.Width < side - 0.5 then
				return -- off the screen's left edge
			end
			if leftRight > 0 and leftRight > vp.X - c.Right - c.Width - 4 then
				c.Top = math.max(c.Top, hudValue("TopLeftBottom") + HUD_GAP)
			end
			local r = columnRoom(c, panels)
			if r > bestRoom and holds(c, r, panels) then
				best, bestRoom = c, r
			end
		end
		for _, p in ipairs(panels) do
			if p.X1 > toastLeft and p.X0 < vp.X - right and p.Y1 > top then
				local besideRight = vp.X - p.X0 + HUD_GAP * k
				local besideTop = (stackLeft <= 0 or vp.X - besideRight <= stackLeft - HUD_GAP * k) and EDGE or top
				try({ Right = besideRight, Top = besideTop, Width = width })
				local narrow = (vp.X - right) - (p.X1 + HUD_GAP * k)
				if p.X0 <= toastLeft and narrow >= MIN_TOAST_W * k and narrow < width then
					try({ Right = right, Top = top, Width = narrow })
				end
				try({ Right = right, Top = p.Y1 + HUD_GAP * k, Width = width })
			end
		end
		-- (C7 review) none of those fits a toast (finding 2: 640 x 360 beside a docked window, where the menu tiles left the
		-- full-width column 33 px; the 390 x 844 ring: under the top card, beside the fighter card): a column narrowed
		-- between the panels. Its right edge at the corner's, the screen's or a panel's left; its top at the corner's or
		-- under a panel or at the top edge; its left edge past every panel (and the HUD's strips and top-left panel) beside
		-- its first toast; at least MIN_TOAST_W wide; the roomiest
		if not best then
			local blockers = table.clone(panels)
			if stackLeft > 0 and rightBottom > 0 then
				blockers[#blockers + 1] = { X0 = stackLeft, Y0 = -1, X1 = vp.X, Y1 = rightBottom }
			end
			if leftRight > 0 and hudValue("TopLeftBottom") > 0 then
				blockers[#blockers + 1] = { X0 = 0, Y0 = -1, X1 = leftRight, Y1 = hudValue("TopLeftBottom") }
			end
			-- (C7 review 2) the panels beside the newest toast as it stands at the full width (it was one line's height), and
			-- a column kept only where it holds that toast whole at its own width (holds)
			local gap, minW = HUD_GAP * k, MIN_TOAST_W * k
			local need = (needs[TOAST_W] or newestNeed(TOAST_W)) * k
			local rights, tops = { vp.X - side, vp.X - right }, { top, EDGE }
			local bandRight = nil
			for _, p in ipairs(blockers) do
				rights[#rights + 1] = p.X0 - gap
				tops[#tops + 1] = math.max(EDGE, p.Y1 + gap)
				-- (held calls O2 meets O1, the Fable gate's round 1) beside a docked window the narrowed strip takes the top of
				-- the room left of it (844 x 390 beside the Pet Garden and the Food Machine): a column under it that ends at
				-- the centre band's left edge, so the band's soft floor (bottomLimitFor) leaves it the room down to the slim bar
				if p.Guide and not bandRight then
					bandRight = math.floor(vp.X * (0.5 - CENTRE_BAND))
					rights[#rights + 1] = bandRight
				end
			end
			-- guideFloor: the guide under the band's column is its floor (columnRoom, the guide's Gap), not a panel beside it
			local function search(list, guideFloor)
				for _, r in ipairs(list) do
					for _, t in ipairs(tops) do
						local l = math.max(side, r - width)
						-- (held calls O2, the Opus stand-in gate 2) the column at the band's edge keeps HUD_GAP plus its own wood edge
						-- off every panel beside it as well as under it, down the whole stack (not only its newest toast's height): at
						-- 844 x 390 its left edge (295 - 200) stood 6.3 px right of the menu column's box, the lower toast's ink 2.3 px
						-- from the fold tab's (the kit keeps 4). Every other column as before
						local atBand = r == bandRight
						local airL = atBand and (gap + TOAST_EDGE * k) or gap
						for _, p in ipairs(blockers) do
							local whole = atBand and not (guideFloor and p.Guide)
							if p.X0 < r and p.X1 + (whole and airL or 0) > l and p.Y1 > t and (whole or p.Y0 < t + need + gap) then
								l = math.max(l, p.X1 + airL)
							end
						end
						if r - l >= minW - 0.5 and r <= vp.X - side + 0.5 then
							local c = { Right = vp.X - r, Top = t, Width = r - l }
							local roomC = columnRoom(c, blockers)
							if roomC > bestRoom and holds(c, roomC, blockers) then
								best, bestRoom = c, roomC
							end
						end
					end
				end
			end
			search(rights)
			-- (held calls O1 follow-up, owner decision 21) still no spot on a phone whose foot is free (footFree): the column that
			-- ends at the centre band's left edge, as O2's beside the guide, so the band's soft floor leaves it the room under the
			-- menu tiles. At 780 x 360 / 800 x 360 beside the Pet Garden and the Food Machine the column under the tiles ended 8 px
			-- from the window, inside the band, which capped it at the band's top, and the toast went back over the window's
			-- title. Tried only here: where any other spot holds (844 x 390 and the wider phones) nothing changes
			-- (stand-in round 1 of the follow-up, owner decision 22) beside the guide O2's own band column is tried above, and
			-- its rule took Nimbus' lone tile under it (114, 308 at 780 x 360 / 800 x 360) for a panel at its side: the column
			-- 104 px wide, no spot, and the pass without the guide put two toasts in this column, the older one over the tile's
			-- top. Tried once more with the guide as its floor (the column ends the guide's Gap above it), so the newest short
			-- toast stands under the tiles above the tile and a second waits; a toast that room cannot hold falls back below (the
			-- tile steps aside: owner decision 31)
			if not best and footFree() then
				if not bandRight then
					bandRight = math.floor(vp.X * (0.5 - CENTRE_BAND))
					search({ bandRight })
				else
					search({ bandRight }, true)
				end
			end
		end
		-- (lane hc-toast33, owner decision 39 S9 = B+) lane hc-small's wide place beside the watch card (UI.WatchWide, hc-fold
		-- #8) is gone: on a short landscape phone a spectator's toast is the watch home's slim line (SL.home)
		if best then
			right, top, width = best.Right, best.Top, best.Width
		elseif not noGuide then
			-- (held calls O2, the Fable gate's round 1) no spot holds the newest toast with the tutorial's guide kept clear (a
			-- toast of three lines or more beside a window at 568 x 320 / 640 x 360): the column as without the guide rather
			-- than back in the corner, over the window. (Owner decision 31) Where it then stands over Nimbus' lone tile, the
			-- tile steps aside while it shows and comes back when it goes (TutorialController's R.toastYield)
			-- (pitch4 hc-fold fix round 2 of the Opus stand-in gate) with the guide's boxes (Guides, not Guide: no decision 35
			-- hand-over here), so a toast resting clear of the tile does not slide across it (slidesOverGuide; a watched raid at
			-- 640 x 360 / 667 x 375, the column held over the card's right part, the tile 12 px right of it)
			if guides then
				local fallback = SL.column(true)
				fallback.Guides = guides
				return fallback
			end
		end
	end
	-- (C7 review) inside the screen whatever happened above: narrowed to the left edge (>= MIN_TOAST_W), else moved in
	if vp.X - right - width < side then
		width = math.max(math.min(width, MIN_TOAST_W * k), vp.X - right - side)
		right = math.max(0, math.min(right, vp.X - side - width))
	end
	toastLeft = vp.X - right - width
	local bottom = bottomLimitFor(toastLeft, vp.X - right)
	for _, p in ipairs(panels) do
		if p.X1 > toastLeft and p.X0 < vp.X - right and p.Y1 > top and p.Y0 > top then
			bottom = math.min(bottom, p.Y0 - (p.Gap or TOAST_GAP * k))
		end
	end
	-- (C7 review) a TOAST_KEEP_CLEAR button under the column (the ring's between-round Leave, where the column found no
	-- other room on a phone): its floor, which not even the newest toast passes (trimToasts)
	local keepY = nil
	for _, b in ipairs(keep) do
		if b.X1 > toastLeft and b.X0 < vp.X - right and b.Y1 > top then
			keepY = math.min(keepY or math.huge, math.max(top, b.Y0 - KEEP_CLEAR_GAP * k))
		end
	end
	if keepY then
		bottom = math.min(bottom, keepY)
	end
	-- (held calls O1, Fable gate round 1) a column narrowed beside a docked window on a phone keeps the stack's scale on the
	-- screen factor: its design width is taken down (at most 4 design px, never under MIN_TOAST_W) to one whose screen width
	-- is whole. At 667 x 375 the column between the menu tiles and the window was 189 px for 236 design px, a stack scale of
	-- 0.8008 for which PixelCrisp.Len finds no whole height, so the toasts' wood edge and lip went soft; now 188 px, 235. Its
	-- left edge stays (in line with the tiles over it): the px it gives up come off its right, away from the window
	local design = math.min(TOAST_W, math.floor(width / math.max(0.01, k) + 1e-6))
	local padRight = math.floor(right)
	if design < TOAST_W and footFree() then
		for w = design, math.max(MIN_TOAST_W, design - 4), -1 do
			if math.abs(w * k - math.floor(w * k + 0.5)) < 1e-3 then
				padRight = padRight + math.floor(design * k + 0.5) - math.floor(w * k + 0.5) -- applyMargins' stack px
				design = w
				break
			end
		end
	end
	return {
		Top = math.floor(top),
		Right = padRight,
		Bottom = bottom,
		Keep = keepY,
		Width = design, -- design px
		Guide = guides ~= nil or nil, -- (pitch4, decision 35) the tutorial's guide kept clear of
		Guides = guides, -- (fix round 2) its boxes, gui px
	}
end

-- (lane hc-toast33 fix round 7) the boxes of the tutorial's folded guide while it shows (Nimbus' lone tile or the quest strip; the
-- tile aside for a toast counts), gui px, else nil
function SL.guides()
	local out = nil
	for _, b in ipairs((toastObstacles(false, true))) do
		if b.Guide then
			out = out or {}
			out[#out + 1] = b
		end
	end
	return out
end

-- (lane hc-toast33) a slim line's place from its home: { Top, Right, Bottom, Width (design px), Strip = true, Home, MaxLines },
-- else nil (the fight strip that would lose a third of its width to a key: the column, as built)
function SL.place(home)
	local k = currentScale()
	local vp = viewportSize()
	local top = home.Y0
	local lines = home.MaxLines or 1
	local bottom = math.floor(top + 0.5) + (STRIP.H + (lines - 1) * SL.Row + 2 * TOAST_EDGE) * k + 1
	local right = home.X1
	if home.Kind == "fight" or home.Kind == "watch" then
		-- (TOASTFIGHT review C: under a raid's tall card the strip's drawn shadow stood 3 px from QUAKE at 640 x 360, 4 px on it
		-- at 667 x 375) the strip's ink (its edge and hard shadow, STRIP.Ink past its box) keeps 4 px off a key's (its wood edge,
		-- STRIP.KeyInk) beside its band: the strip ends that much sooner on the right; no strip where it would lose a third
		for _, key in ipairs(stripKeys()) do
			local reach = STRIP.KeyInk + STRIP.KeyAir + STRIP.Ink
			if key.Y0 - reach < bottom and key.Y1 + reach > top - STRIP.Edge and key.X0 - reach < right and key.X1 > home.X0 then
				right = math.min(right, key.X0 - reach)
			end
		end
		-- (lane hc-toast33) a docked window's cap (home.Capped) keeps the line under the card however narrow, one line, cut at a
		-- word end where it must (plan rule 9): the column would stand over the window. Never under SL.MinW screen px
		if right - home.X0 < SL.MinW or (right < home.X1 - 0.5 and right - home.X0 < (home.Card.X1 - home.Card.X0) * 2 / 3) then
			return nil
		end
	end
	-- (review C: rounded to the nearest px the strip ended 0.1 px past the card's right edge) never past it; its width from that
	-- whole right edge, whole screen px down (the stack's scale rounds it to whole px), so its left edge never passes x0
	local padRight = math.ceil(vp.X - right - 1e-6)
	return {
		Top = math.floor(top + 0.5),
		Right = padRight,
		Bottom = bottom,
		Width = math.max(120, math.floor(vp.X - padRight - home.X0 + 1e-6) / math.max(0.01, k)),
		Strip = true,
		Home = home.Kind,
		MaxLines = lines,
		InPlace = home.Kind == "dock" or home.Capped == true or nil, -- (a slide in or out would cross the docked window)
		-- (fix round 7) Nimbus' tile right of the watch card: no line slides across it (slidesOverGuide)
		Guides = home.Kind == "watch" and SL.guides() or nil,
	}
end

-- Where the toast column goes: { Top, Right, Bottom, Width } (SL.column), or on a short landscape touch phone the slim line's
-- place (SL.home, SL.place, else SL.slot: Strip = true)
local function toastPlacement(noGuide)
	-- (fix round 2) while a window closes a shown slim line stays where it is; it moves once, when the window has gone
	if columnPlace and columnPlace.Strip and SL.closing() then
		for _, toast in ipairs(toasts) do
			if toast.Strip and not toast.Dead then
				return columnPlace
			end
		end
	end
	local home, column, last = SL.home(noGuide)
	local place = home and SL.place(home)
	if place then
		return place
	end
	if column then
		return SL.column(noGuide)
	end
	-- (fix round 1) a phone where no home is clear: the slim line in the column's own slot
	local slot = SL.slot(noGuide)
	return (not slot.Clear and last and SL.place(last)) or slot
end

-- Conservative height of a toast in design px (wide glyphs, word wrap slack).
local function estimateToastHeight(text)
	local width = toastWidth - 24 - (TOAST_ICON + 10)
	local perLine = math.max(1, math.floor(width / (TOAST_TEXT_SIZE * 0.62)))
	local okLen, len = pcall(utf8.len, tostring(text or ""))
	if not okLen or type(len) ~= "number" then
		len = #tostring(text or "")
	end
	local lines = math.max(1, math.ceil(len / perLine))
	-- (kit B U9-9) the stone tag's padding (over it, and with its lip under it) and its wood edge outside it
	return math.max(TOAST_TEXT_MIN, lines * math.ceil(TOAST_TEXT_SIZE * 1.15)) + 2 * TOAST_PAD + TOAST_LIP + 2 * TOAST_EDGE
end

-- (U9-9 look) a toast's text row: the height its wrapped text takes (TextBounds, in the label's own px; a measure until the
-- text is laid out), picked so the card's edges land on whole screen px (PixelCrisp.Len), at least one line's
-- TOAST_TEXT_MIN; the card is its padding, this row and its lip, each whole px, so its height is set, not automatic
local function sizeToastText(toast)
	local label, card = toast.Label, toast.Card
	if not (label and label.Parent and card) or toast.Sizing then
		return -- (lane hc-toast33) never re-entered from the TextBounds its own resize changes
	end
	toast.Sizing = true
	local ok, err = pcall(SL.sizeText, toast, label, card)
	toast.Sizing = nil
	if not ok then
		warn("[NotifyController] toast text size: " .. tostring(err))
	end
end

function SL.sizeText(toast, label, card)
	if toast.Strip then
		-- (held calls TOASTFIGHT) the fight strip: one line, a set height. (lane hc-toast33) A slim line: 1 or 2 rows (SL.apply)
		local o = { Lines = toast.SlimLines or 1, Narrow = 0 }
		local cur = label.Size.X.Offset + (STRIP.Chip + STRIP.ChipGap)
		if cur < 0 then
			o.Narrow = -cur
		end
		SL.size(toast, o)
		return
	end
	local k = PixelCrisp.ScaleAbove(label)
	local h = label.TextBounds.Y / math.max(0.01, k)
	-- (playtest 2026-11-28 C1) TextBounds counts only the lines the label has room for (Roblox drops the rest of a
	-- wrapped text, TextFits false), so a toast built one line tall stayed one line tall: while the label does not hold
	-- every line the text is measured, and the row grows a line at a time until every line shows (at most
	-- TOAST_MAX_LINES); a later TextBounds change sizes it to the text again
	local fits = label.TextFits ~= false
	if h <= 0 or not fits then
		local room = toastWidth - 2 * TOAST_PAD - (TOAST_ICON + 10)
		local okM, m = pcall(Theme.Measure, label.Text, "Toast", TOAST_TEXT_SIZE, room)
		h = math.max(h, (okM and typeof(m) == "Vector2") and m.Y or TOAST_TEXT_MIN)
	end
	local line = math.ceil(TOAST_TEXT_SIZE * 1.15)
	local most = TOAST_TEXT_MIN + (TOAST_MAX_LINES - 1) * line
	-- (lane hc-toast33, S15 #51) a card of 2+ lines does not end on one lone word: its label narrows by up to SL.Narrow design
	-- px where that gives the last line two words with the same line count. (fix round 1) The label says: its row is sized with
	-- no narrowing, its own line count read (TextBounds: Nunito's line is its TextSize), a card of one line is never narrowed,
	-- the narrowing found in the toast's own face (SL.loneNarrow) and given back where the label then drops a line. Found once a
	-- text and width (NarrowFor), so a TextBounds change of its own never starts it again
	local given = math.max(0, -label.Size.X.Offset - (TOAST_ICON + 10))
	local roomW = label.AbsoluteSize.X > 0 and (label.AbsoluteSize.X / math.max(k, 1e-3) + given) or (toastWidth - 2 * TOAST_PAD - (TOAST_ICON + 10))
	local key = string.format("%s|%.2f", label.Text, roomW)
	local known = toast.NarrowFor == key
	local narrow = known and toast.Narrow or 0
	local function row(n)
		local want = UDim2.new(1, -(TOAST_ICON + 10) - n, 0, h)
		if label.Size ~= want then
			label.Size = want
		end
	end
	for _ = 1, TOAST_MAX_LINES do
		h = PixelCrisp.Len(math.max(TOAST_TEXT_MIN, math.ceil(h - 0.01)), k)
		row(narrow)
		if fits or label.TextFits ~= false or h >= most then
			break
		end
		h = math.min(h + line, most)
	end
	if not known then
		local count = math.floor(label.TextBounds.Y / math.max(0.01, k) / TOAST_TEXT_SIZE + 0.5)
		if count >= 2 and label.TextFits ~= false then
			narrow = SL.loneNarrow(label.Text, roomW, SL.Narrow, count)
			if narrow > 0 then
				row(narrow)
				if label.TextFits == false then
					narrow = 0
					row(0)
				end
			end
		end
		toast.NarrowFor, toast.Narrow = key, narrow
	end
	card:SetAttribute("Narrow", narrow > 0 and narrow or nil) -- (the tests read it)
	local cardH = UDim2.new(1, 0, 0, 2 * TOAST_PAD + TOAST_LIP + h)
	if card.Size ~= cardH then
		card.Size = cardH
	end
	SL.fitTier(toast)
	-- (C1 review) a reward's sparkle sits 4 design px further in on a toast of more than one line: its tip reached 1 px
	-- (1080p) to 3 px (0.8 scale, where the crisp sparkle stays 18 px) into the text column, onto the line beside the
	-- chip's corner ("Legendary"); a one-line toast has no glyph there
	local holder = toast.SparkleHolder
	if holder then
		local x = (h > TOAST_TEXT_MIN + 0.5) and SPARKLE_X - 4 or SPARKLE_X
		if toast.SparkleX ~= x then
			toast.SparkleX = x
			holder.Position = UDim2.new(1, x, 0, 2)
		end
	end
end

-- (kit-b) a live toast's height in design px: its card as sizeToastText set it (padding, text row, lip: a set height
-- since U9-9) and its wood edge outside it; the estimate only while the card has no height yet
local function liveToastHeight(toast)
	local card = toast.Card
	local h = card and card.Size.Y.Scale == 0 and card.Size.Y.Offset or 0
	if h > 0 then
		return h + 2 * TOAST_EDGE
	end
	return estimateToastHeight(toast.Label.Text)
end

local dismissToast -- defined below

-- Keeps the newest toasts that fit above the column's lowest allowed y (always at least the newest one, (C7 review) unless
-- a TOAST_KEEP_CLEAR button is in its way: then it waits for room, as the older ones do).
local function trimToasts()
	if #toasts == 0 then
		return
	end
	local k = currentScale()
	local place = toastPlacement()
	local budget = (place.Bottom - place.Top) / math.max(0.01, k)
	local hard = place.Keep and (place.Keep - place.Top) / math.max(0.01, k) or math.huge
	local used = 0
	local kept = 0
	local drop = {}
	for i = #toasts, 1, -1 do -- newest first
		local toast = toasts[i]
		local h = liveToastHeight(toast)
		if kept > 0 then
			h = h + TOAST_GAP
		end
		if used + h > budget and (kept >= 1 or used + h > hard) then
			if kept >= 1 then
				for j = i, 1, -1 do
					table.insert(drop, toasts[j])
				end
				break
			end
			-- (C7 review 2) a toast too tall for the room above a TOAST_KEEP_CLEAR button: it alone waits, and the older ones
			-- are judged on (between two ring rounds at 844 x 390 a three-line level-up sent away with it a reward toast that
			-- fitted above the Leave and had shown 2.3 s, so it never came back)
			table.insert(drop, toast)
			toast.KeepDrop = true
		else
			used = used + h
			kept = kept + 1
		end
	end
	local now = os.clock()
	for _, toast in ipairs(drop) do
		-- pushed out before it could be read: it waits for room (see flushWaiting). (C7 review 3) One the keep-clear floor
		-- sent away waits past WAIT_MAX (at most MAX_TOASTS of those), and the queue stays in the order the toasts came
		-- (Seq): each drop went to the front, so a burst waiting behind the between-round card came back newest first
		local shownFor = now - (toast.Born or now)
		local left = (toast.Expiry or now) - now
		local keepWaits = 0
		for _, entry in ipairs(waiting) do
			keepWaits = keepWaits + (entry.Keep and 1 or 0)
		end
		if shownFor < WAIT_MIN_SHOWN and left > MIN_DURATION and (#waiting < WAIT_MAX or (toast.KeepDrop and keepWaits < MAX_TOASTS)) then
			-- (C4 review 3) the text as sent (Source), so addToast words it again for the device in use when it comes back
			-- (2398361b queued the shown words: a touch laptop tapped, then typed on, read the touch line of the battle keys,
			-- "Tap SWITCH TARGET, ELEMENT, SPECIAL or DASH. ...", DeviceWords' TOUCH pair; held calls TOASTFIGHT: the quote was
			-- the pre-TOUCHWORDS "Tap the battle buttons")
			local source = type(toast.Source) == "string" and toast.Source or toast.Text
			local entry = { Source = source, Kind = toast.Kind, Duration = left, Until = now + WAIT_SECONDS, Seq = toast.Seq or 0, Keep = toast.KeepDrop == true,
				Count = toast.Strip and toast.Count or nil }
			local at = #waiting + 1
			for i, other in ipairs(waiting) do
				if (other.Seq or 0) > entry.Seq then
					at = i
					break
				end
			end
			table.insert(waiting, at, entry)
		end
		-- (pitch4, owner decision 35) beside a docked window with the tutorial's guide kept clear of, the toast pushed out
		-- goes at once, as one sent to wait before it slid in does (dismissToast): its 0.4 s slide-out, its slot pushed down
		-- under the newer toast, lay over Nimbus' lone tile's place, and the tile stepped aside for a toast that fits
		if place.Guide then
			toast.Shown = false
		end
		dismissToast(toast)
	end
	-- (pitch4, the decision 31 minors) the column placed again: TutorialController holds the guide's toast state from a
	-- window (re)opening or closing until this moves (the column's next placement with the new window)
	if UI.Gui then
		UI.Gui:SetAttribute("ColumnSeq", (tonumber(UI.Gui:GetAttribute("ColumnSeq")) or 0) + 1)
	end
end

-- (review C) a strip's line: its strip form fitted to the room the repeat count ("  x2") leaves, then the count. (lane
-- hc-toast33) SL.apply: 1 or 2 lines at the slim line's home
-- (held calls TOASTFIGHT) a toast as a fight strip (strip = true: one line of its strip form, the strip's padding and chip)
-- or as the column's card (its whole text, wrapped), and back when the strip goes (the fight's HUD closed, the phone
-- turned); its FightStrip attribute tells which
local function styleToast(toast, strip, place)
	strip = strip == true
	local card, label, icon = toast.Card, toast.Label, toast.Icon
	if not (card and label and label.Parent) then
		return
	end
	toast.Strip = strip
	toast.SlimPlace = strip and (place or columnPlace) or nil
	local pad = card:FindFirstChildOfClass("UIPadding")
	if pad then
		pad.PaddingTop = UDim.new(0, strip and STRIP.Pad or TOAST_PAD)
		pad.PaddingBottom = UDim.new(0, (strip and STRIP.Pad or TOAST_PAD) + TOAST_LIP)
		pad.PaddingLeft = UDim.new(0, strip and STRIP.Side or TOAST_PAD)
		pad.PaddingRight = UDim.new(0, strip and STRIP.Side or TOAST_PAD)
	end
	if icon then
		local c = strip and STRIP.Chip or TOAST_ICON
		icon.Size = UDim2.fromOffset(c, c)
		local e = strip and STRIP.ChipEdge or TOAST_EDGE
		if toast.IconStroke and toast.IconStroke:GetAttribute("CrispEdge") ~= e then
			PixelCrisp.Edge(toast.IconStroke, e)
		end
	end
	SL.spark(toast, strip)
	label.Position = UDim2.new(0, strip and (STRIP.Chip + STRIP.ChipGap) or (TOAST_ICON + 10), 0, 0)
	-- (lane hc-toast33) a slim line wraps itself (up to 2 lines, SL.apply) and is never cut by the label: its form is whole
	label.TextWrapped = true
	label.TextTruncate = strip and Enum.TextTruncate.None or (toast.Truncate or Enum.TextTruncate.None)
	card:SetAttribute("FightStrip", strip or nil) -- (lane hc-toast33: the slim look at any home; only tests read it)
	card:SetAttribute("StripOf", strip and toast.Text or nil) -- (the whole text the strip shortens: the tests read it)
	card:SetAttribute("SlimHome", strip and toast.SlimPlace and toast.SlimPlace.Home or nil)
	if strip then
		SL.apply(toast, toast.SlimPlace)
	else
		toast.SlimLines = nil
		card:SetAttribute("SlimLines", nil)
		local text = toast.Text
		if toast.Count > 1 then
			text = text .. "  x" .. tostring(toast.Count)
		end
		label.Text = text
		sizeToastText(toast)
	end
	SL.fitTier(toast)
	PixelCrisp.Refresh(card)
end

local function applyMargins()
	local side = isTouchDevice() and TOUCH_EDGE or EDGE
	-- (pitch4 hc-fold fix round 2 of the Opus stand-in gate) a column placed at a new width has its toasts sized at it: placed
	-- again with their heights there (newestNeed keeps each width's), so it settles in this call (at most 3 placements), not
	-- half a second later on another spot
	for _ = 1, UI.ToastPad and 3 or 0 do
		local place = toastPlacement()
		columnPlace = place
		UI.ToastPad.PaddingRight = UDim.new(0, place.Right)
		UI.ToastPad.PaddingTop = UDim.new(0, place.Top)
		-- (playtest 2026-11-28 C7) the column narrowed beside a panel: the stack's width (whole screen px, as relayout
		-- rounds it) and the live toasts' text rows re-wrapped at it
		local strip = place.Strip == true
		local widthChanged = UI.Stack and place.Width ~= toastWidth
		if widthChanged then
			toastWidth = place.Width
			UI.Stack.Size = UDim2.fromOffset(toastWidth, 0)
			if UI.StackScale then
				UI.StackScale.Scale = math.max(1, math.floor(toastWidth * currentScale() + 0.5)) / toastWidth
			end
		end
		-- (held calls TOASTFIGHT) a live toast follows the strip coming or going (its style and its words), and a strip the
		-- card's new width (its form fitted again)
		local restyled = false
		for _, toast in ipairs(toasts) do
			local slimMoved = strip and toast.SlimPlace ~= nil and (toast.SlimPlace.Home ~= place.Home or toast.SlimPlace.MaxLines ~= place.MaxLines or toast.SlimPlace.Thin ~= place.Thin
				or SL.wrapOk(toast.SlimPlace) ~= SL.wrapOk(place))
			if not toast.Dead and ((toast.Strip == true) ~= strip or (strip and (widthChanged or slimMoved))) then
				styleToast(toast, strip, place)
				restyled = true
			elseif widthChanged then
				sizeToastText(toast)
			end
		end
		if widthChanged or restyled then
			PixelCrisp.Refresh(UI.Stack)
		end
		if not widthChanged or #toasts == 0 then
			break
		end
	end
	if UI.ResultPad then
		UI.ResultPad.PaddingRight = UDim.new(0, side)
	end
end

-- (lane hc-toast33 fix round 8) the column placed and its toasts kept to its room, one look at the screen for both
function SL.placeNow()
	SL.look(function()
		applyMargins()
		trimToasts()
	end)
end

-- (pitch4 hc-fold fix round 2 of the Opus stand-in gate, owner decisions 22 / 35) true when a toast card in the rows y0 .. y1
-- (gui px, its wood edge included) of the column as placed rests clear of the tutorial's guide (the column's boxes of it,
-- Guides) but would pass within KEEP_CLEAR_GAP (at least TutorialController's 4 screen px) of it as it slides in from or out
-- to the screen's right edge. Beside a phone spectator's card Nimbus' lone tile stands right of the column (at 640 x 360 the
-- toast rests 12 px left of it): the slide crossed it, so the tile stepped aside about 0.45 s at each arrival and each going
-- of a toast that fits (the blink decision 35 removed beside a docked window). Such a card shows and goes in its place,
-- with its fade. A card resting over the guide (owner decision 31: the tile steps aside while it shows) slides as before
-- (hc-toast33: a slim line in the column's slot and, fix round 7, under the watch card, the same)
local function slidesOverGuide(y0, y1)
	local place = columnPlace
	if not (place and place.Guides) then
		return false
	end
	local k = currentScale()
	local right = viewportSize().X - place.Right
	local left = right - place.Width * k
	local a = math.max(KEEP_CLEAR_GAP, KEEP_CLEAR_GAP * k)
	local crosses = false
	for _, g in ipairs(place.Guides) do
		if g.Y0 - a < y1 and g.Y1 + a > y0 and g.X1 + a > left then
			if g.X0 - a < right then
				return false -- (it rests over the guide)
			end
			crosses = true
		end
	end
	return crosses
end

local flushWaiting -- defined after addToast

-- (playtest 2026-11-28 C7) while toasts show, the column follows the panels that open or close beside it (the ring's
-- between-round card shows a moment after its round's toasts), twice a second. (C7 review) While toasts wait for room
-- too: one that waited for a TOAST_KEEP_CLEAR button (the column had nothing else) comes back once the button has gone
local followArmed = false
local function followPanels()
	if followArmed then
		return
	end
	followArmed = true
	task.delay(0.5, function()
		followArmed = false
		if #toasts > 0 or #waiting > 0 then
			local ok, err = pcall(function()
				SL.placeNow()
				if #waiting > 0 and flushWaiting then
					flushWaiting()
				end
			end)
			if not ok then
				warn("[NotifyController] the toast column could not follow the panels: " .. tostring(err))
				return
			end
			followPanels()
		end
	end)
end

-- Where a result card `width` design px wide goes: true = at the right edge, from its left x to its right x (gui px).
-- (U9-9 review) Every landscape screen keeps it there (a phone under 720 px wide took the centre-band rule below, which
-- never asked bottomLimitFor about the touch buttons); a portrait one only when the scaled card stays right of the
-- centre band
local function resultOnEdge(width)
	local vp = viewportSize()
	local side = isTouchDevice() and TOUCH_EDGE or EDGE
	local cardLeft = vp.X - side - width * currentScale()
	return vp.X > vp.Y or cardLeft >= vp.X * (0.5 + CENTRE_BAND), cardLeft, vp.X - side
end

-- (kit B U9-9; review) The rows the right-edge card may use (gui px): Top = under the HUD's top-right block and the awning,
-- Clear = the lowest y that keeps the touch DASH wholly clear, Cover = the lowest y bottomLimitFor allows (jump button, RUN,
-- the centre band) when the card may lie wholly over DASH (it reaches past DASH's stroke), else Clear; Dash = DASH's rows
-- with its stroke (nil without one under the card). Never a sliver of DASH under the card's edge (the U9-4 rule)
local function resultSpan(width)
	local k = currentScale()
	local _, cardLeft, cardRight = resultOnEdge(width)
	local top = math.max(EDGE, hudValue("TopRightBottom") + HUD_GAP) + RESULT_ROOF_UP * k
	local cover, dash = bottomLimitFor(cardLeft, cardRight, true)
	local clear = cover
	if dash and dash.Clear < cover then
		clear = dash.Clear
		if cover < dash.Bottom then
			cover = clear
		end
	end
	return top, clear, cover, dash
end

-- a whole gui px for the card's centre y, kept inside lo .. hi when those leave one (the DASH window is 1 px)
local function snapInside(y, lo, hi)
	local a, b = math.ceil(lo), math.floor(hi)
	if a <= b then
		return math.min(math.max(math.floor(y + 0.5), a), b)
	end
	return math.floor(y)
end

-- Position of the (right-edge) result card: `xScale` 1 = on screen, > 1 = parked off screen. The card sits at
-- RESULT_Y of the screen height; when the screen is so narrow that the scaled card reaches into the centre band
-- it is lifted above that band instead (never below it: the thumb controls live there).
local function resultPosition(xScale, panelHeight, panelWidth)
	local vp = viewportSize()
	local k = currentScale()
	local width = panelWidth or result.Width
	local half = (panelHeight or result.Height) * k / 2
	local roof = RESULT_ROOF_UP * k -- (kit B U9-9) the awning over the card's top
	if resultOnEdge(width) then
		-- keep clear of a top-right currency stack on short screens
		local top, clear, cover, dash = resultSpan(width)
		local y = (vp.Y - topInset()) * RESULT_Y
		local lo, hi = top + half, clear - half
		if hi < lo and cover > clear then
			-- (U9-9 review) too tall to end above the touch DASH: the card lies wholly over it (a short landscape phone),
			-- or on a screen with no room either way it ends at the cover limit, never over the top edge
			lo, hi = math.max(lo, dash.Bottom - half), cover - half
			if lo <= hi then
				return UDim2.new(xScale, 0, 0, snapInside(y, lo, hi))
			end
			return UDim2.new(xScale, 0, 0, math.floor(math.max(hi, EDGE + roof + half)))
		end
		if hi < lo then
			-- no room at all (a tiny screen): as low as the limit lets it, never over the top edge
			return UDim2.new(xScale, 0, 0, math.floor(math.max(hi, EDGE + roof + half)))
		end
		-- v5: a short screen lifts the card under the HUD so it never covers the touch RUN / DASH / jump buttons below it
		if y > hi or y < lo then
			y = lo
		end
		return UDim2.new(xScale, 0, 0, snapInside(y, lo, hi))
	end
	-- the ScreenGui area starts below the top bar (IgnoreGuiInset = false), so gui y = screen y - inset
	local ceiling = vp.Y * (0.5 - CENTRE_BAND) - CENTRE_MARGIN - half - topInset()
	local floorY = math.max(EDGE, hudValue("TopRightBottom") + HUD_GAP) + roof + half
	return UDim2.new(xScale, 0, 0, math.floor(math.max(ceiling, floorY)))
end

-- (kit B U9-9) the design px of height a card `width` design px wide has where resultPosition puts it: from under the HUD's
-- top-right block and the awning down to the lowest y it may reach (the right edge: resultSpan's Cover), or to the centre
-- band (a narrow portrait screen)
local function resultRoom(width)
	local vp = viewportSize()
	local k = math.max(0.01, currentScale())
	if resultOnEdge(width) then
		local top, _, cover = resultSpan(width)
		return (cover - top) / k
	end
	local top = math.max(EDGE, hudValue("TopRightBottom") + HUD_GAP) + RESULT_ROOF_UP * k
	return (vp.Y * (0.5 - CENTRE_BAND) - CENTRE_MARGIN - topInset() - top) / k
end

-- (U9-9 review, look) the HUD's vitals card steps aside while the open card lies over a part of it (a short landscape
-- phone: the mini card's corner over the card's right end), as the Trove and Gifts windows do; back when the card goes
local function syncVitals()
	local off = false
	local panel = result.Panel
	local module = script.Parent:FindFirstChild("HudController")
	local okHud, hud = false, nil
	if module then
		okHud, hud = pcall(require, module)
	end
	if not (okHud and type(hud) == "table") then
		return
	end
	if panel and panel.Root and panel.Root.Parent and type(hud.GetLayout) == "function" then
		local okLayout, layout = pcall(hud.GetLayout)
		local slot = okLayout and type(layout) == "table" and layout.VitalsSlot
		if slot then
			local vp, k = viewportSize(), currentScale()
			local x1 = vp.X - (isTouchDevice() and TOUCH_EDGE or EDGE)
			local x0 = x1 - result.Width * k
			local pos = resultPosition(1)
			local cy = pos.Y.Scale * (vp.Y - topInset()) + pos.Y.Offset
			local y0, y1 = cy - result.Height * k / 2, cy + result.Height * k / 2
			local w = math.min(x1, slot.X + slot.W) - math.max(x0, slot.X)
			local h = math.min(y1, slot.Y + slot.H) - math.max(y0, slot.Y)
			off = w > 4 and h > 4
		end
	end
	if off ~= (result.VitalsOff == true) and type(hud.SetVitalsHidden) == "function" then
		result.VitalsOff = off
		pcall(hud.SetVitalsHidden, "ResultCard", off)
	end
end

-- Tells the HUD where the open result card starts (gui x of its left edge; 0 = no card), so on a narrow
-- screen it can tuck the match panel away instead of drawing both on top of each other.
local function publishResultCard()
	if not UI.Gui then
		return
	end
	local value = 0
	if result.Panel and result.Panel.Root and result.Panel.Root.Parent then
		local side = isTouchDevice() and TOUCH_EDGE or EDGE
		value = math.floor(viewportSize().X - side - result.Width * currentScale())
	end
	if UI.Gui:GetAttribute("ResultCardLeft") ~= value then
		UI.Gui:SetAttribute("ResultCardLeft", value)
	end
	syncVitals()
end

-- (P2 fix A look review r1, major 6) the result card's close pad: 44 screen px each way at the card's scale k
local function sizeCloseHit(k)
	local pad = UI.ResultCloseHit
	if not (pad and pad.Parent) then
		UI.ResultCloseHit = nil
		return
	end
	local hit = math.ceil(44 / math.max(0.05, k or 1))
	local size = math.max(UI.ResultCloseSize or 0, hit)
	pad.Size = UDim2.fromOffset(size, size)
end

local function relayout()
	local k = currentScale()
	for i = #scalers, 1, -1 do
		local s = scalers[i]
		if s.Parent then
			s.Scale = k
		else
			table.remove(scalers, i)
		end
	end
	sizeCloseHit(k)
	-- (U9-9 look) the column's scale rounded so its 250 px width is whole screen px (its cards' edges on whole px)
	if UI.StackScale then
		UI.StackScale.Scale = math.max(1, math.floor(toastWidth * k + 0.5)) / toastWidth
	end
	SL.placeNow()
	for _, toast in ipairs(toasts) do
		sizeToastText(toast)
	end
	PixelCrisp.Refresh(UI.Stack) -- (kit B U9-9) the icons and edges back on whole pixels at the new scale
	local panel = result.Panel
	if panel and panel.Root and panel.Root.Parent then
		panel.Root.Position = resultPosition(1)
		PixelCrisp.Refresh(panel.Root)
	end
	publishResultCard()
end

-- Follow the HUD's layout attributes (the HUD may be built before or after us, and rebuilt).
local function bindHud(gui)
	if hud.Gui == gui then
		return
	end
	if hud.Conn then
		hud.Conn:Disconnect()
		hud.Conn = nil
	end
	hud.Gui = gui
	if gui then
		hud.Conn = gui.AttributeChanged:Connect(function()
			pcall(relayout)
		end)
	end
	pcall(relayout)
end

local function watchHud()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
	if not playerGui then
		return
	end
	local existing = playerGui:FindFirstChild("NimbusHud")
	if existing and existing:IsA("ScreenGui") then
		bindHud(existing)
	end
	playerGui.ChildAdded:Connect(function(child)
		if child.Name == "NimbusHud" and child:IsA("ScreenGui") then
			bindHud(child)
		end
	end)
end

----------------------------------------------------------------------
-- Toasts
----------------------------------------------------------------------
-- a = 0 fully visible .. 1 fully faded
local function setToastAlpha(toast, a, seconds)
	local goals = {
		{ toast.Card, { BackgroundTransparency = TOAST_BG + (1 - TOAST_BG) * a } },
		{ toast.Stroke, { Transparency = a } },
		{ toast.Lip, { BackgroundTransparency = a } },
		{ toast.Label, { TextTransparency = a } },
		{ toast.Icon, { BackgroundTransparency = a } },
		{ toast.IconStroke, { Transparency = a } },
		{ toast.IconLip, { BackgroundTransparency = a } },
		{ toast.IconGlyph, { TextTransparency = a } },
		{ toast.Sparkle, { TextTransparency = a } },
	}
	-- (lane hc-toast33, #55) the finish parts and the tier frame, each from its own resting transparency
	for _, part in ipairs(toast.Finish or {}) do
		goals[#goals + 1] = { part[1], { BackgroundTransparency = part[2] + (1 - part[2]) * a } }
	end
	for _, entry in ipairs(goals) do
		if entry[1] then
			if seconds and seconds > 0 then
				tween(entry[1], seconds, entry[2], Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			else
				for key, value in pairs(entry[2]) do
					entry[1][key] = value
				end
			end
		end
	end
end

function dismissToast(toast)
	if toast.Dead then
		return
	end
	toast.Dead = true
	for i, live in ipairs(toasts) do
		if live == toast then
			table.remove(toasts, i)
			break
		end
	end
	-- (C7 review 3) one sent to wait before it slid in (addToast) has nothing to slide out: its slot goes at once. Left in
	-- the list for the 0.4 s of a slide-out, the empty slot at the top pushed the toasts showing down and back (88 px at
	-- 844 x 390, across the between-round card's Leave)
	if not toast.Shown then
		if toast.Slot then
			toast.Slot:Destroy()
		end
		return
	end
	lastDismissAt, lastDismissed = os.clock(), toast
	task.delay(COLLAPSE_SECONDS, function()
		if lastDismissed == toast then
			lastDismissed = nil -- its slot has gone: not held on to
		end
	end)
	-- (fix round 1 of the Opus stand-in gate) the card slides out to the right: TutorialController's lone tile right of it
	-- steps aside for the sweep as it starts (its R.toastYield), not once the card is over it.
	-- (Fix round 2, owner decisions 22 / 35) where that slide would cross the guide the column keeps clear of, the card fades
	-- in its place instead (InPlace: no sweep), as decision 35's pushed-out toast goes at once: the tile stays
	toast.Card:SetAttribute("Leaving", true)
	local rest, k = toast.Slot, currentScale()
	if (columnPlace and columnPlace.InPlace and toast.Strip) or (rest and rest.Parent and slidesOverGuide(rest.AbsolutePosition.Y - TOAST_EDGE * k, rest.AbsolutePosition.Y + rest.AbsoluteSize.Y + TOAST_EDGE * k)) then
		toast.Card:SetAttribute("InPlace", true)
	else
		toast.Card:SetAttribute("InPlace", nil)
		tween(toast.Card, 0.22, { Position = UDim2.new(0, TOAST_W + 40, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	setToastAlpha(toast, 1, 0.22)
	task.delay(0.25, function()
		local slot = toast.Slot
		if not slot or not slot.Parent then
			return
		end
		-- collapse the gap smoothly instead of popping the stack
		local scale = UI.StackScale and UI.StackScale.Scale or 1
		local height = slot.AbsoluteSize.Y / math.max(0.01, scale)
		slot.AutomaticSize = Enum.AutomaticSize.None
		slot.Size = UDim2.new(1, 0, 0, height)
		tween(slot, 0.15, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(0.18, function()
			if slot.Parent then
				slot:Destroy()
			end
		end)
	end)
end

local function scheduleExpiry(toast, duration)
	toast.Expiry = os.clock() + duration
	task.delay(duration + 0.02, function()
		if not toast.Dead and os.clock() >= toast.Expiry then
			dismissToast(toast)
			if flushWaiting and #waiting > 0 then
				task.delay(0.3, flushWaiting)
			end
		end
	end)
end

-- (lane hc-toast33, owner decision 39 part 4) the slim line's time while others wait: nil (its sender's time) when it is not
-- a slim line or nothing waits; SL.CapMany s while SL.ManyWait or more wait; else SL.CapTall for a 2-line or tier line,
-- SL.CapPlain for any other. Never longer than its own time (SL.recap takes the smaller). (fix round 2) The title screen's
-- toasts let go at PLAY wait too while the drain shows them one by one (`released`; not while they are held again): each kept
-- its sender's time with four behind it (28.7 s for five, now as the same five sent in play)
function SL.cap(toast)
	local behind = #waiting + (next(holders) == nil and #released or 0)
	if not toast.Strip or behind == 0 then
		return nil
	end
	if behind >= SL.ManyWait then
		return SL.CapMany
	end
	if toast.Tier or (toast.SlimLines or 1) >= 2 then
		return SL.CapTall
	end
	return SL.CapPlain
end

-- (lane hc-toast33 fix round 1) a slim line is still owed its turn: others wait, or the last line is still going (its slide and
-- its slot's collapse). A NEW toast then waits behind them too: shown in that half second it passed every waiting one, again
-- and again in a steady stream until they were dropped, and pushed the leaving line a row down
function SL.busy()
	return #waiting > 0 or os.clock() - lastDismissAt < COLLAPSE_SECONDS
end

-- (lane hc-toast33) the shown slim line's end brought to its cap (from when it showed), when it shows and whenever the queue
-- grows; one already past its new cap goes now (it has had at least its cap)
function SL.recap()
	local now = os.clock()
	for _, t in ipairs(toasts) do
		if not t.Dead and t.Shown and t.Strip then
			local cap = SL.cap(t)
			if cap then
				local due = math.min(t.Expiry or math.huge, (t.Born or now) + cap)
				if due < (t.Expiry or math.huge) - 1e-3 then
					if due <= now then
						dismissToast(t)
						if flushWaiting and #waiting > 0 then
							task.delay(0.3, flushWaiting)
						end
					else
						scheduleExpiry(t, due - now)
					end
				end
			end
		end
	end
end

-- (lane hc-toast33 fix round 7) a tier line's pop at its largest: SL.PopPeak, but beside the tutorial's guide only up to
-- KEEP_CLEAR_GAP of it: 1.1 reached Nimbus' tile, 17 px right of the line under a watch card, so the tile stepped aside at each
-- level-up (and the strip beside a line folded). A line that rests over the guide pops whole
function SL.peak()
	local place, peak = columnPlace, SL.PopPeak
	if not (place and place.Strip) then
		return peak
	end
	local k = currentScale()
	local half = place.Width * k / 2
	local mid = viewportSize().X - place.Right - half
	-- (its own wood edge; the quest strip's stands STRIP.Edge outside its box)
	local ink, a = half + math.ceil(TOAST_EDGE * k - 1e-6), math.max(KEEP_CLEAR_GAP, KEEP_CLEAR_GAP * k) + STRIP.Edge
	for _, g in ipairs(SL.guides() or {}) do
		local room = math.max(g.X0 - mid, mid - g.X1) - a
		if room >= ink - STRIP.Edge and g.Y0 - 2 * a < place.Top + (STRIP.H + SL.Row) * k and g.Y1 + 2 * a > place.Top then
			peak = math.min(peak, math.max(1, math.floor(room / ink * 1000) / 1000))
		end
	end
	return peak
end

-- (lane hc-toast33, owner decision 39 part 2) a tier line pops in place: its UIScale "FxScale" 0.9 -> 1.1 by SL.PopOut s -> 1.0
-- (the kit's name for a tween scale: PixelCrisp snaps the card at rest, SignKit / PixelIcon leave it out of the grid)
-- SL.PopBack s later, about the card's centre (its position moves by the scale's half so the centre stays); 1.0 at rest (fix round 7: 1.1 is SL.peak)
function SL.pop(toast)
	local card = toast.Card
	local pop = card:FindFirstChild("FxScale")
	if not pop then
		pop = Instance.new("UIScale")
		pop.Name = "FxScale"
		pop.Parent = card
	end
	-- (the card's own size in its parent's units, whatever its home: a column card in a narrowed column is not toastWidth)
	local below = math.max(PixelCrisp.ScaleAbove(card) * pop.Scale, 1e-3)
	local w = card.AbsoluteSize.X > 0 and card.AbsoluteSize.X / below or toastWidth
	local h = card.AbsoluteSize.Y > 0 and card.AbsoluteSize.Y / below or (card.Size.Y.Scale == 0 and card.Size.Y.Offset or STRIP.H)
	local function at(sc)
		return UDim2.new(0, math.floor((1 - sc) * w / 2 * 1000 + 0.5) / 1000, 0, math.floor((1 - sc) * h / 2 * 1000 + 0.5) / 1000)
	end
	local peak = SL.peak()
	toast.Popping = true
	pop.Scale = SL.PopFrom
	card.Position = at(SL.PopFrom)
	tween(pop, SL.PopOut, { Scale = peak }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	tween(card, SL.PopOut, { Position = at(peak) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.delay(SL.PopOut, function()
		if toast.Dead or not card.Parent then
			toast.Popping = nil
			return
		end
		tween(pop, SL.PopBack, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		tween(card, SL.PopBack, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		task.delay(SL.PopBack + 0.02, function()
			toast.Popping = nil
			if not toast.Dead and card.Parent then
				pop.Scale = 1
				card.Position = UDim2.new(0, 0, 0, 0)
				sizeToastText(toast)
				PixelCrisp.Refresh(card)
			end
		end)
	end)
end

local function refreshToastText(toast)
	if toast.Strip then
		SL.apply(toast, toast.SlimPlace) -- (TOASTFIGHT: a strip keeps its strip form, fitted beside its count; hc-toast33: 1-2 lines)
		sizeToastText(toast)
	else
		local text = toast.Text
		if toast.Count > 1 then
			text = text .. "  x" .. tostring(toast.Count)
		end
		toast.Label.Text = text
		sizeToastText(toast) -- (U9-9 look) "x2" may take a second line
	end
	PixelCrisp.Refresh(toast.Card)
end

-- (lane hc-toast33, owner decision 39 part 5) a Cloud Token gain adds into the shown token line, else into a waiting token
-- entry ("+25" then "+50": "+75 Cloud Tokens"; the pets part summed too), its words right ("Token" / "Tokens"). Display only:
-- no attribute, remote or currency is touched. -> true when it was added up
function SL.addUp(source, kindName, duration)
	if kindName ~= "token" then
		return false
	end
	local n, m = SL.tokens(source)
	if not n then
		return false
	end
	for _, live in ipairs(toasts) do
		if not live.Dead and live.Kind == "token" then
			local a, b = SL.tokens(live.Source or live.Text)
			if a then
				local text = SL.tokenText(a + n, b + m)
				live.Source = text
				live.Text = truncateText(text, MAX_TOAST_CHARS) -- (a token gain has no device words)
				if live.Card then
					live.Card:SetAttribute("StripOf", live.Strip and live.Text or nil)
				end
				refreshToastText(live)
				live.Card.BackgroundColor3 = SIGN.Selected -- (the repeat's flash)
				tween(live.Card, 0.35, { BackgroundColor3 = live.Face or SIGN.Tile }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				scheduleExpiry(live, duration)
				SL.recap()
				return true
			end
		end
	end
	for _, entry in ipairs(waiting) do
		local _, kn = kindColor(entry.Kind)
		if kn == "token" then
			local a, b = SL.tokens(entry.Source)
			if a then
				entry.Source = SL.tokenText(a + n, b + m)
				entry.Duration = math.max(tonumber(entry.Duration) or 0, duration)
				return true
			end
		end
	end
	return false
end

-- (playtest 2026-11-28 C4) a toast's text (the server's "Press E at the gate...") in this device's words
local function toastWords(text)
	if type(text) == "string" and type(CloudUI.DeviceText) == "function" then
		local okWords, words = pcall(CloudUI.DeviceText, text)
		return (okWords and type(words) == "string") and words or text
	end
	return text
end

-- (lane hc-toast33 fix round 2) the Food Machine's two lines about one pet (PetCareService sends one toast a feed, a tap every
-- 0.3 s): "Pebble Pup ate 120 berries: +36 XP (72/100 to Lv 5)" -> name, berries, XP, the rest; else nil
function SL.feedOf(text)
	local name, n, xp, rest = string.match(tostring(text or ""), "^(.-) ate ([%d,]+) berries: %+([%d,]+) XP(.*)$")
	n = n and tonumber((n:gsub(",", "")))
	xp = xp and tonumber((xp:gsub(",", "")))
	if n and xp then
		return name, n, xp, rest
	end
	return nil
end

-- "Pebble Pup reached Lv 5! ..." -> name, level, whether it says the pet can evolve; (fix round 3) a home station's upgrade,
-- TycoonService's "Berry Farm is now Lv 5! (-$520)" -> "Berry Farm is now" (never a pet's line of that name), level, false; else nil
function SL.levelOf(text)
	text = tostring(text or "")
	local name, level = string.match(text, "^(.-) reached Lv (%d+)")
	if name then
		return name, tonumber(level), text:find("evolve", 1, true) ~= nil
	end
	name, level = string.match(text, "^(.- is now) Lv (%d+)!")
	if name then
		return name, tonumber(level), false
	end
	return nil
end

-- (lane hc-toast33 fix round 2, owner decision 39 part 5: "rewards of the same kind add up") a pet fed again and again is one
-- line that counts, not a line a tap: the shown line answers the tap at once ("ate 240 berries: +72 XP"), a waiting one adds up
-- too. A newer level-up of the pet takes the older one's place, waiting or (while nothing but the pet's own lines waits)
-- shown, with its time again and a pop; never one that says it can evolve for one that does not. Phones' slim line only: in
-- the column every tap has its own card. One line a tap ran 20 s behind the taps, dropped level-ups and answered the refused
-- last tap 14 to 18 s late. (fix round 3) A home station's upgrades the same (one toast an upgrade, a tap every 0.3 s: the last
-- level showed 9 to 17 s after its tap): the newest level in the older one's line, a plain line, so no pop.
-- -> true when it was taken in
function SL.petLine(source, duration)
	local fed, n, xp, rest = SL.feedOf(source)
	local pet, level, evolve = SL.levelOf(source)
	if not (fed or pet) or not SL.phone() then
		return false
	end
	-- the line `old` becomes with this one, else nil
	local function merged(old)
		if fed then
			local who, n0, xp0 = SL.feedOf(old)
			return who == fed and string.format("%s ate %d berries: +%d XP%s", fed, n0 + n, xp0 + xp, rest) or nil
		end
		local who, level0, evolve0 = SL.levelOf(old)
		return who == pet and level > level0 and (evolve or not evolve0) and source or nil
	end
	local others = false
	for _, entry in ipairs(waiting) do
		others = others or not (SL.feedOf(entry.Source) == (fed or pet) or SL.levelOf(entry.Source) == (fed or pet))
	end
	for _, live in ipairs(toasts) do
		local text = not live.Dead and live.Strip and live.Shown and merged(live.Source or live.Text)
		if text and (fed or not others) then
			live.Source = text
			live.Text = truncateText(toastWords(text), MAX_TOAST_CHARS)
			live.Count = 1 -- (fix round 4) the older level's "x2" (two pets of one name) is not the newer one's
			live.Card:SetAttribute("StripOf", live.Text)
			refreshToastText(live)
			live.Card.BackgroundColor3 = SIGN.Selected -- (the repeat's flash)
			tween(live.Card, 0.35, { BackgroundColor3 = live.Face or SIGN.Tile }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if pet then
				live.Born = os.clock()
				if live.Tier and not live.Popping then
					SL.pop(live)
				end
			end
			scheduleExpiry(live, duration)
			SL.recap()
			return true
		end
	end
	for _, entry in ipairs(waiting) do
		local text = merged(entry.Source)
		if text then
			entry.Source = text
			entry.Count = nil -- (fix round 4)
			entry.Duration = math.max(tonumber(entry.Duration) or 0, duration)
			entry.Until = os.clock() + WAIT_SECONDS
			return true
		end
	end
	return false
end

-- (fix round 2) the queue is full: a feed line goes first, never a level-up for one; else the oldest, (fix round 5) a refusal
-- only where nothing else waits
function SL.dropOne()
	for i, entry in ipairs(waiting) do
		if SL.feedOf(entry.Source) then
			table.remove(waiting, i)
			return
		end
	end
	for i, entry in ipairs(waiting) do
		if not entry.Refusal then
			table.remove(waiting, i)
			return
		end
	end
	table.remove(waiting, 1)
end

-- (kit B U9-9) brown on the stone tile, whatever the kind (the chip carries the kind's colour)
local function toastTextColor()
	return SIGN.Text
end

local function buildToast(text, kind)
	local color, kindName = kindColor(kind)
	local chip = KIND_CHIP[kindName] or KIND_CHIP.info
	toastSerial = toastSerial + 1

	-- the slot is the list item (it keeps its place while the card slides); the card is what moves
	local slot = newFrame(UI.Stack, "ToastSlot", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = -toastSerial, -- newest on top
	})
	-- (kit B U9-9) the stone block: tile face, wood edge, the stone lip along its bottom (CloudUI.SignBlock keeps the lip
	-- flush with the block's edges under the padding)
	local card = newFrame(slot, "Toast", {
		Position = UDim2.new(0, TOAST_W + 40, 0, 0),
		Size = UDim2.new(1, 0, 0, 2 * TOAST_PAD + TOAST_LIP + TOAST_TEXT_MIN), -- sizeToastText
	})
	-- (U9-9 look) the card is a crisp root: it slides in, and its chip and icons sit on whole px of it at rest (its
	-- padding, text row and lip are whole px, so the column's cards rest on whole px too)
	PixelCrisp.Root(card)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, TOAST_PAD)
	pad.PaddingBottom = UDim.new(0, TOAST_PAD + TOAST_LIP)
	pad.PaddingLeft = UDim.new(0, TOAST_PAD)
	pad.PaddingRight = UDim.new(0, TOAST_PAD)
	pad.Parent = card
	local stroke, lip = CloudUI.SignBlock(card, { Face = SIGN.Tile, Lip = SIGN.StoneLip, Edge = SIGN.Wood, Text = SIGN.Text }, {
		EdgePx = TOAST_EDGE,
		LipPx = TOAST_LIP,
	})
	PixelCrisp.Edge(stroke, TOAST_EDGE)
	PixelCrisp.Lip(lip, TOAST_LIP)
	card.BackgroundTransparency = 1 -- faded in by setToastAlpha
	stroke.Transparency = 1
	lip.BackgroundTransparency = 1

	-- the kind's chip: its colour by role, a wood edge, its own darker lip; the pixel icon on whole screen pixels
	local icon = newFrame(card, "Icon", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(TOAST_ICON, TOAST_ICON),
		BackgroundTransparency = 1,
		BackgroundColor3 = chip.Face,
	})
	local iconStroke = Theme.Stroke(icon, SIGN.Wood, TOAST_EDGE, 1)
	iconStroke.Name = "SignEdge"
	iconStroke.LineJoinMode = Enum.LineJoinMode.Miter
	PixelCrisp.Edge(iconStroke, TOAST_EDGE)
	local iconLip = newFrame(icon, "Lip", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, TOAST_CHIP_LIP),
		BackgroundTransparency = 1,
		BackgroundColor3 = chip.Lip,
	})
	PixelCrisp.Lip(iconLip, TOAST_CHIP_LIP)
	local holder, glyph = PixelCrisp.Icon(icon, chip.Icon, TOAST_GLYPH, chip.Ink, {
		Position = UDim2.new(0.5, 0, 0.5, -1), -- centred on the face above the lip
	})
	glyph.TextTransparency = 1 -- the icon fades in and out with the glyph's TextTransparency
	icon:SetAttribute("Kind", kindName)
	-- a reward gets one pixel sparkle on the chip's top-right corner (the Sky Trove's reward tags have two), in the deep
	-- gold that shows on the tile and at the icon's own pixel size (one pixel size per screen)
	local sparkle, sparkleHolder = nil, nil
	if chip.Sparkle then
		local h, s = PixelCrisp.Icon(icon, "sparkle", TOAST_GLYPH, SIGN.GoldDeep, {
			Name = "Sparkle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, SPARKLE_X, 0, 2),
			ZIndex = 3,
		})
		sparkle, sparkleHolder = s, h
		sparkle.TextTransparency = 1
	end

	local label = newText(card, "Text", text, "Toast", TOAST_TEXT_SIZE, toastTextColor(), {
		Position = UDim2.new(0, TOAST_ICON + 10, 0, 0),
		Size = UDim2.new(1, -(TOAST_ICON + 10), 0, TOAST_TEXT_MIN),
		TextWrapped = true,
		TextTransparency = 1,
	})

	local toast = {
		Slot = slot, Card = card, Stroke = stroke, Lip = lip, Icon = icon, IconStroke = iconStroke, IconLip = iconLip,
		IconGlyph = glyph, IconHolder = holder, Sparkle = sparkle, SparkleHolder = sparkleHolder, SparkleX = SPARKLE_X, SparklePx = TOAST_GLYPH, Label = label,
		Text = text, Kind = kindName, Count = 1,
		Dead = false, Expiry = 0, Color = color, Truncate = label.TextTruncate,
		Face = SIGN.Tile, -- (lane hc-toast33) the face a repeat's flash comes back to
	}
	-- (lane hc-toast33, owner decision 39 part 2) a level-up / evolve toast: the tier look (SL.paintTier)
	-- (fix round 4) never a refusal ("Biscuit Bear evolves at level 20"): no gold, no pop, no badge on Pets (SL.flag)
	if kindName ~= "bad" and SL.tier(text) then
		toast.Tier = true
		toast.Face = SIGN.Selected
		SL.paintTier(toast)
	end
	-- (#55) its finish parts fade with its face: hidden until the fade-in
	toast.Finish = SL.finish(toast)
	for _, part in ipairs(toast.Finish) do
		part[1].BackgroundTransparency = 1
	end
	-- (U9-9 look) the text row sized to whole px (again once the text is laid out), then the chip and its icons on whole
	-- px of the card
	sizeToastText(toast)
	label:GetPropertyChangedSignal("TextBounds"):Connect(function()
		-- (lane hc-toast33) not while the tier pop scales the card: its whole-px snap at each pop scale moved the text row,
		-- which moved TextBounds, without end (SL.pop sizes it once the pop is over)
		-- (fix round 4) nor while SL.apply tries its options on the label: a resize here put the last option's rows back under the next
		if not toast.Dead and not toast.Popping and not toast.Applying then
			if toast.Strip then
				SL.refit(toast)
			end
			sizeToastText(toast)
			PixelCrisp.Refresh(card)
		end
	end)
	PixelCrisp.Box(icon)
	PixelCrisp.Refresh(card)
	return toast
end

-- (audio wave 2 fix) client/SoundFx, lazy; false = unavailable
local soundFxMod = nil
local function playSfx(name)
	if soundFxMod == nil then
		local module = Client:FindFirstChild("SoundFx")
		local ok, mod = false, nil
		if module then
			ok, mod = pcall(require, module)
		end
		soundFxMod = (ok and type(mod) == "table" and type(mod.Play) == "function") and mod or false
	end
	if soundFxMod then
		pcall(soundFxMod.Play, name)
	end
end

-- count (lane hc-toast33 fix round 1): the repeats a waiting entry gathered ("x5")
local function addToast(text, kind, duration, seq, count)
	if not UI.Stack then
		return
	end
	local source = text
	text = truncateText(toastWords(text), MAX_TOAST_CHARS)
	if text == "" then
		return
	end
	duration = Util.Clamp(tonumber(duration) or DEFAULT_DURATION, MIN_DURATION, MAX_DURATION)

	local _, kindName = kindColor(kind)
	-- (lane hc-toast33, owner decision 39 part 5) Cloud Token gains add up (before the identical-text merge)
	if SL.addUp(source, kindName, duration) then
		followPanels()
		return
	end
	-- (fix round 2) a pet's feed lines and level-ups are one line each (not one the queue brings back itself: seq)
	if seq == nil and SL.petLine(source, duration) then
		followPanels()
		return
	end
	-- merge an identical toast that is still showing
	for _, live in ipairs(toasts) do
		if not live.Dead and live.Text == text and live.Kind == kindName then
			live.Count = live.Count + math.max(1, tonumber(count) or 1)
			refreshToastText(live)
			-- (kit B U9-9) the repeat flashes the stone face pale gold (the text stays brown and readable); (lane hc-toast33) back
			-- to its own face (a tier line's pale gold, not the stone tile)
			live.Card.BackgroundColor3 = SIGN.Selected
			tween(live.Card, 0.35, { BackgroundColor3 = live.Face or SIGN.Tile }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			scheduleExpiry(live, duration)
			SL.recap()
			return
		end
	end

	-- (held calls TOASTFIGHT) one fight strip at a time: while one shows, a new toast waits in the queue (in the order sent)
	-- and comes back when the shown one has gone (scheduleExpiry -> flushWaiting); never beside it
	local place0 = toastPlacement()
	local strip = place0.Strip == true
	if strip then
		local wait = seq == nil and SL.busy() -- (fix round 1) a toast from the queue itself (seq) has its turn now
		for _, live in ipairs(toasts) do
			wait = wait or not live.Dead
		end
		if wait then
			-- (fix round 1) the same toast already waiting: one line with its count, as a repeat of the shown one
			for _, entry in ipairs(waiting) do
				local _, waitKind = kindColor(entry.Kind)
				if seq == nil and entry.Source == source and waitKind == kindName then
					entry.Count = (entry.Count or 1) + 1
					entry.Duration = math.max(tonumber(entry.Duration) or 0, duration)
					followPanels()
					return
				end
			end
			local entry = { Source = source, Kind = kind, Duration = duration, Until = os.clock() + WAIT_SECONDS, Seq = seq or (toastSerial + 1), Keep = true,
				Count = count }
			local at = #waiting + 1
			for i, other in ipairs(waiting) do
				if (other.Seq or 0) > entry.Seq then
					at = i
					break
				end
			end
			if seq == nil then
				toastSerial = toastSerial + 1
			end
			-- (fix round 5, owner decision 45) a refusal answers a tap: it goes next in line, ahead of every line that waits but the
			-- refusals before it. The shown line keeps its cap (SL.recap)
			if kindName == "bad" and seq == nil then
				at = 1
				while waiting[at] and waiting[at].Refusal do
					at = at + 1
				end
				entry.Refusal = true
				entry.Seq = waiting[at] and waiting[at].Seq or entry.Seq
			end
			table.insert(waiting, at, entry)
			if kindName == "bad" and seq == nil then
				playSfx("Error") -- (fix round 4) it answers the tap: now, not when the line has its turn (then it is silent)
			end
			while #waiting > MAX_TOASTS + WAIT_MAX + (#toasts == 0 and 1 or 0) do -- (between two lines the next one waits too)
				SL.dropOne()
			end
			SL.recap() -- (lane hc-toast33) the shown line's time to its cap now that more wait
			if #toasts == 0 then
				flushWaiting() -- (fix round 1) no line to leave: it shows when the last one's slot has gone
			end
			followPanels()
			return
		end
	end
	local toast = buildToast(text, kind)
	toast.Source = source -- (C4) re-worded on a change of device (rewordToasts); (hc-toast33) the add-up reads it
	toast.Count = math.max(1, tonumber(count) or 1)
	if toast.Count > 1 and not strip then
		refreshToastText(toast)
	end
	if strip then
		styleToast(toast, true, place0)
	end
	toast.Born = os.clock()
	toast.Expiry = toast.Born + duration -- (C7 review) its time to wait with, should trimToasts send it to wait at once
	toast.Source = source -- (C4) re-worded on a change of device (rewordToasts)
	toast.Seq = seq or toastSerial -- (C7 review 3) its place in the waiting queue: a toast that waited keeps the one it came with
	if kindName == "bad" and seq == nil then
		playSfx("Error") -- a refused action (a NEW "bad" toast; its merged repeats stay silent; Config MinGap 1 s); not one back
		-- from the queue: it sounded when it was sent
	end
	table.insert(toasts, toast)
	-- never more than MAX_TOASTS (and never further down than the screen allows): the oldest leave first
	while #toasts > MAX_TOASTS do
		dismissToast(toasts[1])
	end
	-- (U9-9 review) the column where trimToasts measures it: the touch RUN / DASH may have come or gone since the last
	-- relayout (MovementController shows them on a spawn), and nothing on the HUD moved to tell us
	applyMargins()
	-- (pitch4 hc-fold fix round 2 of the Opus stand-in gate) the newest card rests at the column's top: where its slide in
	-- from the right would cross the guide the column keeps clear of while it rests clear of it (Nimbus' tile beside a watched
	-- raid's card), it shows in its place with its fade, so the tile never steps aside for a toast that fits (owner decisions
	-- 22 / 35). Decided before trimToasts: its ColumnSeq stamp has TutorialController read the tile's yield at once, and the
	-- card was still where buildToast put it (the slide's start, right of the column: over the tile at 640 x 360)
	local k = currentScale()
	local top = columnPlace and columnPlace.Top or 0
	-- (lane hc-toast33) a slim line at the dock home (a slide would cross the window) and a tier line (it pops in place) show
	-- in their place too
	local inPlace = slidesOverGuide(top - TOAST_EDGE * k, top + liveToastHeight(toast) * k)
		or (toast.Strip and columnPlace ~= nil and columnPlace.InPlace == true) or toast.Tier == true
	if inPlace then
		toast.Card:SetAttribute("InPlace", true)
		toast.Card.Position = UDim2.new(0, 0, 0, 0)
	end
	trimToasts()
	if toast.Dead then
		-- (C7 review) a TOAST_KEEP_CLEAR button left it no room: it waits (followPanels brings it back), never slides in
		followPanels()
		return
	end

	toast.Shown = true
	if not inPlace then
		toast.Card.Position = UDim2.new(0, TOAST_W + 40, 0, 0)
		toast.SlideIn = tween(toast.Card, 0.38, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	setToastAlpha(toast, 0, 0.2)
	if toast.Tier then
		SL.pop(toast)
	end
	scheduleExpiry(toast, duration)
	SL.recap() -- (lane hc-toast33) its time capped while others wait
	SL.flag(toast) -- (lane hc-toast33) the Pets / Index tile's badge
	followPanels()
end

-- true when the toast column fits one more toast with this text under the live ones (height only)
local function columnFits(text)
	local k = currentScale()
	local place = toastPlacement()
	if place.Strip then
		-- (held calls TOASTFIGHT) the fight strip holds one toast
		for _, live in ipairs(toasts) do
			if not live.Dead then
				return false
			end
		end
		return true
	end
	local used = 0
	for _, live in ipairs(toasts) do
		used = used + liveToastHeight(live) + TOAST_GAP
	end
	return used + estimateToastHeight(text) <= (place.Bottom - place.Top) / math.max(0.01, k)
end

-- Shows the oldest waiting toast when the column has room for it again (one at a time; stale ones are dropped).
function flushWaiting()
	local now = os.clock()
	if #waiting == 0 or not UI.Stack then
		return
	end
	-- (C7 review 3) a toast waiting for a TOAST_KEEP_CLEAR button: its WAIT_SECONDS start once the button has gone (a
	-- short phone's column shows one toast at a time, so the fourth of a ring round's toasts comes back 14 to 17 s after
	-- the card, up to 20 s after it was sent)
	local place = toastPlacement()
	if place.Keep then
		for _, waits in ipairs(waiting) do
			if waits.Keep then
				waits.Until = math.max(waits.Until, now + WAIT_SECONDS)
			end
		end
	end
	for i = #waiting, 1, -1 do
		if waiting[i].Until < now then
			table.remove(waiting, i)
		end
	end
	local entry = waiting[1]
	if not entry then
		return
	end
	-- (kit-b) an empty column always takes it, as the held toasts' drain does (drainStep) and as a new toast is always
	-- shown (trimToasts keeps the newest): a text taller than a short column (the strips stacked down a landscape phone)
	-- waited for room it could never get and was never read
	-- measured in the words it will show with (addToast words the Source for the device in use)
	local words = truncateText(toastWords(entry.Source), MAX_TOAST_CHARS)
	if #toasts > 0 and not columnFits(words) then
		return -- still no room: tried again when the next toast leaves
	end
	-- (C7 review) ... except where a TOAST_KEEP_CLEAR button leaves it no room (the ring's between-round Leave): it waits on
	-- for the button to go (followPanels tries again)
	local tall = place.Strip and STRIP.H + 2 * TOAST_EDGE or estimateToastHeight(words) -- (hc-toast33 fix round 1: a slim line's)
	if place.Keep and tall > (place.Keep - place.Top) / math.max(0.01, currentScale()) then
		return
	end
	-- (C7 review 3b) not while a dismissed toast's slot is still collapsing: the new toast goes on top and pushed the leaving
	-- one a slot down as it faded (2398361b, 667x375: onto the DASH / RUN for about 0.10 s). Tried again once it has gone
	local settle = lastDismissAt + COLLAPSE_SECONDS - now
	if settle > 0 then
		if not collapseRetry then
			collapseRetry = true
			-- (C7 review 3c) the wait is the column's, not the toasts': it is added to each one's WAIT_SECONDS. 39c93820 let it
			-- run down their wait (a hand-over 0.73 s, not 0.50), so behind three 6 s level-ups the round's toast ran out unread (844 x 390,
			-- 667 x 375, 640 x 360)
			for _, waits in ipairs(waiting) do
				waits.Until = waits.Until + settle + 0.02
			end
			task.delay(settle + 0.02, function()
				collapseRetry = false
				if #waiting > 0 then
					flushWaiting()
				end
			end)
		end
		return
	end
	table.remove(waiting, 1)
	addToast(entry.Source, entry.Kind, entry.Duration, entry.Seq, entry.Count)
end

-- (quick wins, review round 1) the drain of the released held toasts: one every HELD_PACE seconds while the column has
-- room (fewer than MAX_TOASTS live and it fits; an empty column always takes one), so a long list is read one by one
-- instead of the newest pushing the first out. Paused while held again (the /menu reopen); resumed at that release.
-- A failing step drops the rest with a warning (drainReleased), so the chain can never stick armed.
local drainStep
local function drainReleased()
	local ok, err = pcall(drainStep)
	if not ok then
		drainArmed = false
		released = {}
		warn("[NotifyController] the held toasts failed: " .. tostring(err))
	end
end

function drainStep()
	drainArmed = false
	if next(holders) ~= nil or #released == 0 then
		return
	end
	local entry = released[1]
	if not UI.Stack then
		released = {} -- no toast column to show them on
		return
	end
	local live = #toasts
	local turn = not SL.busy() or toastPlacement().Strip ~= true -- (hc-toast33 fix round 1) behind the slim line's own queue
	if turn and (live == 0 or (live < MAX_TOASTS and columnFits(tostring(entry.Text)))) then
		table.remove(released, 1)
		for _ = 1, math.max(1, entry.Count or 1) do
			addToast(entry.Text, entry.Kind, entry.Duration) -- repeats merge into "text x2"
		end
	end
	if #released > 0 then
		drainArmed = true
		task.delay(HELD_PACE, drainReleased)
	end
end

local function buildToastStack()
	local holder, pad = newHolder("ToastHolder")
	UI.ToastPad = pad
	local stack = newFrame(holder, "ToastStack", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(TOAST_W, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	list.Padding = UDim.new(0, TOAST_GAP)
	list.Parent = stack
	UI.Stack = stack
	UI.StackScale = addViewportScale(stack)
	UI.StackScale.Scale = math.max(1, math.floor(TOAST_W * currentScale() + 0.5)) / TOAST_W -- (U9-9 look) as relayout
end

----------------------------------------------------------------------
-- Result card
----------------------------------------------------------------------
local function closeResults(immediate)
	local panel = result.Panel
	RS.keys(false) -- (held-calls I2 cards) the touch keys come back with the card's going
	result.Serial = result.Serial + 1
	result.Panel = nil
	publishResultCard()
	if not panel or not panel.Root or not panel.Root.Parent then
		return
	end
	if immediate then
		panel.Destroy()
		return
	end
	tween(panel.Root, 0.3, { Position = resultPosition(1.8) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.35, function()
		if panel.Root.Parent then
			panel.Destroy()
		end
	end)
end

-- Count a label up from 0 to `target`. The serial stops it if the card closed meanwhile.
local function countUp(label, target, delay, seconds, format, serial)
	if RS.Again then
		label.Text = format(target) -- (fix round 1) a card built again (its row came or went): the sums at once, no count from 0
		return
	end
	task.spawn(function()
		task.wait(delay)
		local started = os.clock()
		while true do
			if result.Serial ~= serial or not label.Parent then
				return
			end
			local a = (os.clock() - started) / seconds
			if a >= 1 then
				label.Text = format(target)
				return
			end
			local eased = 1 - (1 - a) * (1 - a) * (1 - a)
			label.Text = format(math.floor(target * eased + 0.5))
			task.wait(0.03)
		end
	end)
end

-- Square "pixel" confetti (the voxel world's little sparkle) falling over the card. (kit B U9-9) In the kit's gold and pink
-- with their lips (the Gifts window's week confetti), no rainbow.
local KIT_CONFETTI = { SIGN.Gold, SIGN.Roof, SIGN.GoldLip, SIGN.RoofLip }
NotifyController.Confetti = KIT_CONFETTI
local function burstConfetti(root, serial)
	local palette = KIT_CONFETTI
	for i = 1, CONFETTI_PIECES do
		local x = rng:NextNumber(0.06, 0.94)
		local startY = rng:NextNumber(-6, 18)
		local px = rng:NextInteger(6, 10)
		local piece = newFrame(root, "Confetti", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(x, 0, 0, startY),
			Size = UDim2.fromOffset(px, px),
			BackgroundTransparency = 1,
			BackgroundColor3 = palette[(i % #palette) + 1],
			Rotation = rng:NextInteger(0, 3) * 90,
			ZIndex = 12,
		})
		task.delay(rng:NextNumber(0.2, 0.7), function()
			if result.Serial ~= serial or not piece.Parent then
				return
			end
			piece.BackgroundTransparency = 0
			local fall = rng:NextNumber(130, 220)
			tween(piece, rng:NextNumber(0.9, 1.4), {
				Position = UDim2.new(Util.Clamp(x + rng:NextNumber(-0.12, 0.12), 0.02, 0.98), 0, 0, startY + fall),
				Rotation = piece.Rotation + rng:NextInteger(-2, 2) * 90,
				BackgroundTransparency = 1,
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(1.5, function()
				if piece.Parent then
					piece:Destroy()
				end
			end)
		end)
	end
end

local function normaliseMembers(list)
	local out = {}
	if type(list) == "table" then
		for _, m in ipairs(list) do
			if type(m) == "table" then
				table.insert(out, {
					Name = tostring(m.Name or "?"),
					Tokens = math.max(0, math.floor(tonumber(m.MatchTokens) or 0)),
					Finished = m.Finished == true,
					Downed = m.Downed == true,
				})
			end
			if #out >= 4 then
				break
			end
		end
	end
	return out
end

local function isLocalName(name)
	return name == LocalPlayer.Name or name == LocalPlayer.DisplayName
end

----------------------------------------------------------------------
-- (held-calls I2 cards, PLAN_hc-cards_I2cards.md 3.3, the lane note's CL3 to CL11) the obby restart row. Only on the
-- server's word: the player's OWN MatchResult carries Lead (tutorial done, a won match); MatchState's Lead alone never
-- draws planks (CL11). The leader: [Play again][Try <next>] (one green); a member: [Leave][The leader picks what's next];
-- after the leader's tap (MatchState "Ended" with Restart) everyone: [Leave][<Level> starts in N], the footer hidden. A
-- member acks once (ObbyPick(level, "Stay")) only when the note is on screen within 0.7 s; the X, Leave or a window over
-- the note send LeaveMatch. The client trusts nothing: every payload field is checked, every tap is the server's to take
----------------------------------------------------------------------
function RS.known(id)
	return type(id) == "string" and type(Config.GetDifficulty) == "function" and Config.GetDifficulty(id) ~= nil
end

function RS.int(v, lo, hi)
	return type(v) == "number" and v == v and v == math.floor(v) and v >= lo and v <= hi
end

function RS.levelName(id)
	local d = Config.GetDifficulty(id)
	return tostring(d and d.DisplayName or id)
end

-- a new MatchResult: the row's facts from the player's own result (validated; anything else: no row)
function RS.reset(data)
	RS.Lead = RS.int(data.Lead, 1, 2 ^ 53) and data.Lead or nil
	RS.Next = RS.known(data.Next) and data.Next or nil
	RS.Level = RS.known(data.DifficultyId) and data.DifficultyId or nil
	RS.Won = data.Won == true
	RS.Data = data
	RS.Pending, RS.Note, RS.TapAt, RS.Hold, RS.Set = nil, nil, nil, nil, nil
	RS.Used, RS.Dropped, RS.Stay = false, false, false
end

function RS.isLeader()
	return RS.Lead ~= nil and RS.Lead == LocalPlayer.UserId
end

-- the row: "none" (today's card), "leader", "locked" (the leader's planks after a tap, or 1.0 s before the end, D-C11),
-- "member", "note"
function RS.kind(now)
	if not (RS.Lead and RS.Won and RS.Level) or RS.Used or RS.Dropped then
		return "none"
	end
	if RS.Pending then
		-- (fix round 1) the leader's own Restart at In = 0 (the start is the next frame): the planks stay locked, no count.
		-- (lane hc-obbypay: a guard only; alone the server sends the party's note now, never a first In = 0)
		-- (fix round 2, the gate's probe A3) only when the FIRST Restart came at In = 0 (alone, or nobody to wait for): the
		-- server's 0.5 s MatchState carries In = 0 in a party's last half second too, and a note once shown stays the note
		if RS.isLeader() and RS.Pending.Zero then
			return "locked"
		end
		return "note"
	end
	if RS.isLeader() then
		if (RS.TapAt and now - RS.TapAt < 1.5) or (RS.Deadline and RS.Deadline - now <= 1.0) then
			return "locked"
		end
		return "leader"
	end
	return "member"
end

function RS.setKey(kind)
	return (kind == "leader" or kind == "locked") and "L" or (kind == "member" and "M") or (kind == "note" and "N") or "0"
end

function RS.noteWords(now)
	local p = RS.Pending
	local left = math.max(1, math.ceil(p.In - (now - p.At) - 1e-6))
	local name = RS.levelName(p.Level)
	return name .. " starts in " .. left, "Starts in " .. left, name, "starts in " .. left
end

-- (fix round 2) the note's words as drawn: on two lines (RS.NoteBreak, RS.fillRow) the break goes before "starts"
function RS.noteText(now)
	local full, _, name, rest = RS.noteWords(now)
	return RS.NoteBreak and (name .. "\n" .. rest) or full
end

-- a remote fired in its own thread (Remotes.Get yields until the folder replicates, as hook)
function RS.fire(name, ...)
	local args = { n = select("#", ...), ... }
	task.spawn(function()
		local ok, remote = pcall(Remotes.Get, name)
		if ok and remote then
			pcall(function()
				remote:FireServer((table.unpack or unpack)(args, 1, args.n))
			end)
		end
	end)
end

-- (CL3) the note is on screen: the card drawn, its gui on, no menu window and none of the Index, Fusion, Care, Arena,
-- obby picker or Dungeon windows over it
function RS.onScreen()
	local panel = result.Panel
	if not (panel and panel.Root and panel.Root.Parent and panel.Root.Visible and UI.Gui and UI.Gui.Enabled) then
		return false
	end
	for _, name in ipairs({ "MenuController", "IndexController", "FusionController", "CareController", "ArenaController", "ObbyController", "DungeonController" }) do
		local inst = script.Parent:FindFirstChild(name)
		local ok, open = pcall(function()
			local m = inst and require(inst)
			return type(m) == "table" and type(m.IsOpen) == "function" and m.IsOpen()
		end)
		if ok and open then
			return false
		end
	end
	return true
end

-- a text's width (design px) in the planks' font, 4% to spare. (fix round 1) Theme.Measure's own width (TextService's
-- GetTextSize in game, exact for FredokaOne): the 0.56 em floor read "Play again" 112 px wide for its 91, so every row fell
-- to its short words ("Again", "Leader picks next") on PC too. Only an unmeasurable text takes the 0.56 em
function RS.raw(text, role, size)
	local ok, m = pcall(Theme.Measure, text, role, size)
	return (ok and typeof(m) == "Vector2" and m.X > 0) and m.X or (#tostring(text) * size * 0.56)
end
function RS.measure(text, role, size)
	return math.ceil(RS.raw(text, role, size) * 1.04)
end

-- (D-C8) the words ladder: the full words on one line at 20 / 18; on two lines at 18 (a face 40 tall or more); the short
-- form on one line, then on two. Never cut, never under 18 design px. -> text, size, lines, rung (5: nothing fits)
function RS.fit(it, room, faceH)
	local role = it.Line and "Heading" or "Button"
	local function lines(text)
		local n, line = 1, ""
		for word in tostring(text):gmatch("%S+") do
			local try = (line == "") and word or (line .. " " .. word)
			if line ~= "" and RS.measure(try, role, 18) > room then
				n, line = n + 1, word
			else
				line = try
			end
			if RS.measure(word, role, 18) > room then
				return 9
			end
		end
		return n
	end
	for _, size in ipairs({ 20, 18 }) do
		if RS.measure(it.Text, role, size) <= room then
			return it.Text, size, 1, 1
		end
	end
	if faceH >= 40 and lines(it.Text) <= 2 then
		return it.Text, 18, 2, 2
	end
	local short = it.Short or it.Text
	if RS.measure(short, role, 18) <= room then
		return short, 18, 1, 3
	end
	if faceH >= 40 and lines(short) <= 2 then
		return short, 18, 2, 4
	end
	return short, 18, 2, 5
end

function RS.items(kind, now)
	local leave = { Name = "ResultLeaveButton", Text = "Leave", Style = "Gray", Fixed = true, OnPress = function()
		-- (lane hc-obbypay) alone in the match, the note's Leave comes up where "Play again" was tapped: a second tap in its
		-- first 0.7 s (the party box's wait) is no answer. A party's leader: at once, as before
		local all = RS.Data and RS.Data.Members
		if RS.Pending and RS.isLeader() and type(all) == "table" and #all == 1 and os.clock() - RS.Pending.First < 0.7 then
			return
		end
		RS.leave()
	end }
	if kind == "note" then
		-- (fix round 1) the note keeps the level's name at every size ("Easy starts in 3", on two lines on a phone)
		local full = RS.noteWords(now)
		return { leave, { Name = "ResultLine", Line = true, Text = full } }
	end
	if kind == "member" then
		return { leave, { Name = "ResultLine", Line = true, Muted = true, Text = "The leader picks what's next", Short = "Leader picks next" } }
	end
	local level, nextId = RS.Level, RS.Next
	local items = { { Name = "ResultAgainButton", Text = "Play again", Short = "Again", Style = nextId and "Gray" or "Green", OnPress = function()
		RS.tap(level)
	end } }
	if nextId then
		items[2] = { Name = "ResultNextButton", Text = "Try " .. RS.levelName(nextId), Style = "Green", Need = true, OnPress = function()
			RS.tap(nextId)
		end }
	end
	return items
end

-- the row's planks and line in the card's Actions frame (built again when the set changes: leader / member / note)
-- (fix round 1) one text size for the whole row (the D-C8 ladder weighed for the row, not plank by plank: "Again" at 18
-- beside "Try Medium" at 20 read as two kits); the owner's words wherever they fit beside their neighbour; the planks' wood
-- on the stat rows' wood (their outer edges line up), two planks sharing the room evenly (even side air), a 44 px pad kept
-- off the X's pad; every part on whole screen px of the card (PixelCrisp.Box, as the stat rows)
function RS.fillRow(kind, now)
	local frame = RS.Frame
	if not (frame and frame.Parent) then
		return
	end
	for _, c in ipairs(frame:GetChildren()) do
		c:Destroy()
	end
	RS.Items, RS.Lines, RS.Rung = {}, {}, 1
	RS.Set = RS.setKey(kind)
	local items = RS.items(kind, now)
	local k = math.max(0.05, currentScale())
	local edge, lip = CloudUI.SignMetrics.Edge, CloudUI.SignMetrics.Lip
	local H = RS.H
	-- laid out in whole screen px of the frame (FW), placed by Scale (a UDim's Offset is whole design px, which lands on
	-- 0.4 px at 0.8): the planks' edge drawn on the stat rows' (theirs 2 design px), each end plank insetS in from the
	-- frame's sides; two planks' wood edge to edge (gapS)
	-- (fix round 2) a frame not laid out yet (AbsoluteSize 0 on its first frame) takes its design width at the card's scale
	local FW = math.max(1, math.floor(((frame.AbsoluteSize.X > 0) and frame.AbsoluteSize.X or (RS.W or 0) * k) + 0.5))
	local insetS = PixelCrisp.Px(edge, k) - PixelCrisp.Px(2, k)
	local gapS = 2 * PixelCrisp.Px(edge, k)
	local availS = FW - 2 * insetS - gapS * (#items - 1)
	-- (fix round 2, the gate's "one rung" finding: the note at 18 on 1920x1080 and 1366x1024t, 20 on the other Full cards)
	-- the ladder weighs the words in design px of the frame as laid out (RS.W), the same room at every scale, less 1 design
	-- px for the screen px rounding of the inset and the gaps (0.9 at most at the checked scales); the planks are then
	-- laid out on the real screen room (availS), which the 4 % spare of RS.measure covers
	local avail = (RS.W or availS / k) - 2 * (edge - 2) - 2 * edge * (#items - 1) - 1
	-- a size whose line keeps 2 screen px of air over the lip (FredokaOne's ink reaches 0.1 em under its line box)
	local face = H - PixelCrisp.Px(lip, k) / k
	local function airy(size)
		return face / 2 - 0.6 * size >= 2 / k - 1e-6
	end
	local function lines(text, role, room)
		local n, line = 1, ""
		for word in tostring(text):gmatch("%S+") do
			if RS.measure(word, role, 18) > room then
				return 9
			end
			local try = (line == "") and word or (line .. " " .. word)
			if line ~= "" and RS.measure(try, role, 18) > room then
				n, line = n + 1, word
			else
				line = try
			end
		end
		return n
	end
	-- the ladder for the row: { size, short words, a line's lines, rung }
	local ladder = { { 20, false, 1, 1 }, { 18, false, 1, 1 }, { 18, false, 2, 2 }, { 18, true, 1, 3 }, { 18, true, 2, 4 } }
	local pick
	for _, step in ipairs(ladder) do
		local size, short, most = step[1], step[2], step[3]
		if airy(size) or size == 18 then
			local texts, widths, used, lineAt, ok = {}, {}, 0, nil, true
			for i, it in ipairs(items) do
				texts[i] = (short and it.Short) or it.Text
				if it.Line then
					lineAt = i
				else
					widths[i] = RS.measure(texts[i], "Button", size) + 12
					used = used + widths[i]
				end
			end
			local n = 1
			if lineAt then
				widths[lineAt] = avail - used
				n = lines(texts[lineAt], "Heading", widths[lineAt] - 8)
				ok = n <= most and (n == 1 or (RS.Slot or H) >= math.ceil(n * size) + 2)
				if n == 1 and RS.measure(texts[lineAt], "Heading", size) > widths[lineAt] - 8 then
					ok = false
				end
			else
				ok = used <= avail
			end
			if ok then
				pick = { size = size, texts = texts, widths = widths, lines = n, rung = step[4], lineAt = lineAt, used = used }
				break
			end
		end
	end
	if not pick then
		-- (rung 5: nothing fits) the short words on two lines at 18, as the ladder's last rung did
		local texts, widths, used = {}, {}, 0
		local lineAt
		for i, it in ipairs(items) do
			texts[i] = it.Short or it.Text
			if it.Line then
				lineAt = i
			else
				widths[i] = RS.measure(texts[i], "Button", 18) + 12
				used = used + widths[i]
			end
		end
		if lineAt then
			widths[lineAt] = math.max(0, avail - used)
		end
		pick = { size = 18, texts = texts, widths = widths, lines = 2, rung = 5, lineAt = lineAt, used = used }
	end
	-- the widths in screen px: a plank its words' need, a line the rest; planks alone share the row's room evenly round
	-- their words (a lone plank takes it all)
	local ws, usedS = {}, 0
	for i, it in ipairs(items) do
		if not it.Line then
			ws[i] = math.ceil(pick.widths[i] * k - 1e-6)
			usedS = usedS + ws[i]
		end
	end
	if pick.lineAt then
		ws[pick.lineAt] = math.max(0, availS - usedS)
	else
		-- the same air each side of every plank's words (their own widths); where that leaves a plank under its need (a
		-- tight row), each plank its need and an even share of what is left. The last plank takes the rounding
		local raws, sumRaw, total, short = {}, 0, 0, false
		for i = 1, #items do
			raws[i] = RS.raw(pick.texts[i], "Button", pick.size) * k
			sumRaw = sumRaw + raws[i]
		end
		local air = (availS - sumRaw) / #items
		for i = 1, #items do
			short = short or math.floor(raws[i] + air + 0.5) < ws[i]
		end
		local each = math.floor(math.max(0, availS - usedS) / #items)
		for i = 1, #items do
			ws[i] = short and (ws[i] + each) or math.floor(raws[i] + air + 0.5)
			total = total + ws[i]
		end
		ws[#items] = ws[#items] + (availS - total)
	end
	-- (fix round 2, the gate's look finding "Easy starts in" / "3") the note on two lines breaks before "starts": the count
	-- keeps its words ("Easy" / "starts in 3"), where both lines fit the line's room
	RS.NoteBreak = false
	if kind == "note" and pick.lineAt and pick.lines == 2 then
		local _, _, name, rest = RS.noteWords(now)
		local room = pick.widths[pick.lineAt] - 8
		if RS.measure(name, "Heading", pick.size) <= room and RS.measure(rest, "Heading", pick.size) <= room then
			RS.NoteBreak = true
			pick.texts[pick.lineAt] = RS.noteText(now)
		end
	end
	RS.Rung = pick.rung
	local size = pick.size
	local hit = math.ceil(44 / k - 1e-6)
	local xs = insetS
	for i, it in ipairs(items) do
		local w = ws[i] / k
		local at, wide = UDim.new(xs / FW, 0), UDim.new(ws[i] / FW, 0)
		local text = pick.texts[i]
		if it.Line then
			local n = pick.lines
			-- (fix round 2) the note broken before "starts": its lines 1.15 apart, so "Easy"'s y clears the i's dot under it
			-- (at 1.0 they touched: c4_fr2_z_note.png); its box as tall as those lines, about the row's centre
			local pitch = (n > 1 and RS.NoteBreak and it.Name == "ResultLine") and 1.15 or 1
			local lineH = (n > 1) and math.max(H, math.ceil(n * size * pitch) + 2) or H
			local l = newText(frame, it.Name, text, "Heading", size, it.Muted and SIGN.TextMuted or SIGN.Text, {
				Position = UDim2.new(at, UDim.new(0, math.floor((H - lineH) / 2))),
				Size = UDim2.new(wide, UDim.new(0, lineH)),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextWrapped = n > 1,
				LineHeight = pitch,
			})
			l:SetAttribute("FitRung", pick.rung)
			l:SetAttribute("DesignW", w)
			RS.Lines[it.Name] = l
		else
			local b = CloudUI.Button({ Skin = "Sign", Name = it.Name, Text = text, Style = it.Style, TextSize = size, Size = UDim2.new(wide, UDim.new(0, H)),
				Position = UDim2.new(at, UDim.new(0, 0)), Parent = frame, Callback = function()
					it.OnPress()
				end })
			b.TextWrapped = false
			b:SetAttribute("FitRung", pick.rung)
			b:SetAttribute("BaseKind", it.Style == "Green" and "green" or "stone")
			b:SetAttribute("Kind", b:GetAttribute("BaseKind"))
			PixelCrisp.Box(b)
			RS.Items[it.Name] = b
			if H * k < 44 then
				local pad = Instance.new("TextButton")
				pad.Name = it.Name .. "Hit"
				pad.Text = ""
				pad.BackgroundTransparency = 1
				pad.AutoButtonColor = false
				pad.BorderSizePixel = 0
				pad.AnchorPoint = Vector2.new(0.5, 0.5)
				pad.Size = UDim2.new(1, 0, 0, hit)
				pad.Position = UDim2.fromScale(0.5, 0.5)
				pad.ZIndex = b.ZIndex + 3
				pad:SetAttribute("HitFor", it.Name)
				pad.Parent = b
				pad.Activated:Connect(function()
					if b:GetAttribute("Disabled") ~= true then
						it.OnPress()
					end
				end)
			end
		end
		xs = xs + ws[i] + gapS
	end
	local panel = result.Panel
	if panel and panel.Root then
		panel.Root:SetAttribute("FitRung", RS.Rung)
	end
	PixelCrisp.Refresh(frame)
	RS.padsClear()
end

-- (fix round 1, gate F1) a plank's 44 px pad never over the X's own pad (Micro-B: the row right under the banner): the
-- pad's top moves down to the X pad's foot, still 44 px tall. Weighed from the laid-out boxes (the card's scale as drawn),
-- at the build and on every step (the card may still be sizing)
function RS.padsClear()
	local hit = UI.ResultCloseHit
	if not (hit and hit.Parent and hit.AbsoluteSize.X > 0) then
		return
	end
	local cx0, cy1 = hit.AbsolutePosition.X, hit.AbsolutePosition.Y + hit.AbsoluteSize.Y
	local cx1 = cx0 + hit.AbsoluteSize.X
	for name, b in pairs(RS.Items) do
		local pad = b.Parent and b:FindFirstChild(name .. "Hit")
		local kk = b.AbsoluteSize.Y / math.max(1, RS.H)
		if pad and kk > 0 then
			-- (from the pad as drawn, less its own shift: the plank's LipPad puts its centre above the plank's)
			local top = pad.AbsolutePosition.Y - pad.Position.Y.Offset * kk
			local x0 = b.AbsolutePosition.X
			local over = x0 < cx1 and cx0 < x0 + b.AbsoluteSize.X and top < cy1
			local down = over and math.ceil((cy1 - top) / kk - 1e-6) or 0
			if pad.Position.Y.Offset ~= down then
				pad.Position = UDim2.new(0.5, 0, 0.5, down)
			end
		end
	end
end

-- the row's state in place: the leader's locks, the note's count, the attribute
function RS.paint(kind, now)
	local locked = kind == "locked"
	for name, b in pairs(RS.Items) do
		if name ~= "ResultLeaveButton" and (b:GetAttribute("Kind") == "locked") ~= locked then
			CloudUI.SetDisabled(b, locked)
			b:SetAttribute("Kind", locked and "locked" or b:GetAttribute("BaseKind"))
		end
	end
	local line = RS.Lines.ResultLine
	if kind == "note" and line then
		local want = RS.noteText(now)
		if line.Text ~= want then
			line.Text = want
		end
	end
	local panel = result.Panel
	if panel and panel.Root and panel.Root:GetAttribute("RestartRow") ~= kind then
		panel.Root:SetAttribute("RestartRow", kind)
	end
end

-- (fix round 2) the planks' box in the row's slot: its top under the slot's top and its height. "A" (under the members): 2
-- down, 40 tall; Micro-B (the Tokens row's slot, right under the banner): Edge - 1 down, the slot less the Edge
function RS.rowBox(rows, act)
	local edge = CloudUI.SignMetrics.Edge
	if act == "B" then
		return edge - 1, rows.Row - edge
	end
	return 2, 40
end

-- (fix round 2, the gate's footer finding: on Mini / Micro / Micro-B "Back to lobby" stood on the planks' wood and shadow)
-- the footer's top under the slot's top: the planks' wood (Edge) and hard shadow (Theme.Finish.Card) end at top + H + Edge
-- + Card; the footer's line box starts 3.5 design px under that (the Full tier's own spacing: 4 to 6 screen px of paper to
-- the ink), its words centred in the footer's slot (rows.Foot)
function RS.footGap(rows, act)
	local top, h = RS.rowBox(rows, act)
	local fin = Theme.Finish
	local reach = top + h + CloudUI.SignMetrics.Edge + ((type(fin) == "table" and tonumber(fin.Card)) or 5)
	return math.ceil(reach + 3.5 - (rows.Foot - RS.FOOT_TEXT) / 2 - 1e-6)
end

-- the card's Actions frame (buildResults: the layout gave it its rows)
function RS.mount(inner, L, rows, kind)
	-- (the stat rows' box: 2 px in from each side.) (fix round 1) The planks 40 design tall: at a row's height less its gap
	-- (30) their words' ink touched the lip at 0.8; 40 leaves 4 screen px. The slot "A" gives the row is its Row + 5
	-- (45 / 50). Micro-B (the row in the Tokens row's 40 slot, right under the banner): 35 tall, 5 down, so the plank's
	-- 5 px wood starts where a stat row's wood would (at 36 from 2 down it met the banner) and its lip ends on the slot's foot
	local top, h = RS.rowBox(rows, L.Act)
	RS.H = h
	RS.Slot = rows.Row -- (c4) the row's slot: a line's two lines may use it (RS.fillRow)
	RS.W = (rows.W or RESULT_W) - 12
	RS.Frame = newFrame(inner, "Actions", {
		Position = UDim2.fromOffset(2, L.ActionsY + top),
		Size = UDim2.new(1, -4, 0, RS.H),
	})
	PixelCrisp.Box(RS.Frame) -- (fix round 1) on whole screen px of the card, as the stat rows
	local k = math.max(0.01, PixelCrisp.ScaleAbove(RS.Frame))
	if RS.Frame.AbsoluteSize.X > 0 then
		RS.W = math.floor(RS.Frame.AbsoluteSize.X / k + 0.5)
	end
	RS.fillRow(kind, os.clock())
end

-- the leader's tap (D-C11: not in the last 1.0 s; CL7: locked until the Restart or 1.5 s)
function RS.tap(levelId)
	local now = os.clock()
	if RS.kind(now) ~= "leader" or not RS.known(levelId) then
		return
	end
	RS.TapAt = now
	RS.fire("ObbyPick", levelId, "Restart")
	RS.step(now)
end

-- Leave (a member: the decline; the leader on the note row: the cancel, CL8): LeaveMatch once, the card goes
function RS.leave()
	if RS.Note then
		RS.Note.Declined = true
	end
	RS.Used = true
	RS.fire("LeaveMatch")
	closeResults(false)
end

-- the card's X (and its touch pad): a member with the note up declines (CL6); before any Go, and for the leader, today's
-- close and nothing sent (D-C12, CL8)
-- (held-calls I2 cards) a row over the touch RUN / DASH keys (a short landscape phone or a tablet, where the card lies over
-- them as today's does): the keys step aside while the row shows, as the dungeon End card's do on a phone
-- (MovementController.SetMobileHidden), so a thumb meant for DASH never lands on a plank; back when the row or card goes
function RS.keys(on)
	on = on == true
	if (RS.KeysHid == true) == on then
		return
	end
	RS.KeysHid = on
	local inst = script.Parent:FindFirstChild("MovementController")
	pcall(function()
		local m = inst and require(inst)
		if type(m) == "table" and type(m.SetMobileHidden) == "function" then
			m.SetMobileHidden("ObbyResultRow", on)
		end
	end)
end

-- does the row, at the card's resting place (the card may still slide in), meet a shown touch key (6 px apart)?
function RS.overKeys()
	local panel, frame, holder = result.Panel, RS.Frame, UI.ResultHolder
	if not (panel and panel.Root and frame and frame.Parent and holder) then
		return false
	end
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local mobile = pg and pg:FindFirstChild("MobileControls")
	if not (mobile and mobile:IsA("ScreenGui") and mobile.Enabled) then
		return false
	end
	local shift = (holder.AbsolutePosition.X + holder.AbsoluteSize.X) - (panel.Root.AbsolutePosition.X + panel.Root.AbsoluteSize.X)
	local x0, y0 = frame.AbsolutePosition.X + shift, frame.AbsolutePosition.Y
	local x1, y1 = x0 + frame.AbsoluteSize.X, y0 + frame.AbsoluteSize.Y
	local inset = topInset()
	local dy = (mobile.IgnoreGuiInset and -inset or 0) + ((UI.Gui and UI.Gui.IgnoreGuiInset) and inset or 0)
	for _, d in ipairs(mobile:GetDescendants()) do
		if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible and d.AbsoluteSize.X > 4 then
			local kx, ky = d.AbsolutePosition.X, d.AbsolutePosition.Y + dy
			if kx < x1 + 6 and kx + d.AbsoluteSize.X > x0 - 6 and ky < y1 + 6 and ky + d.AbsoluteSize.Y > y0 - 6 then
				return true
			end
		end
	end
	return false
end

function RS.close()
	if RS.kind(os.clock()) == "note" and not RS.isLeader() and RS.Note and not RS.Note.Declined then
		RS.Note.Declined = true
		RS.fire("LeaveMatch")
	end
	closeResults(false)
end

local function buildResults(data)
	local won = data.Won == true
	local diff = Config.GetDifficulty and Config.GetDifficulty(data.DifficultyId) or nil
	local diffColor = (diff and diff.Color) or Colors.Stamina
	local starCount = tonumber(data.Stars) or (diff and diff.Stars) or 0
	local members = normaliseMembers(data.Members)
	local reason = (not won) and REASON_TEXT[tostring(data.Reason or "defeat")] or nil

	-- fixed vertical layout (inner coordinates); (kit B U9-9) the stat rows are stone blocks 6 px apart; the compact rows
	-- when the full card is taller than the screen's room for it, the mini card when the compact one is too (RESULT_ROWS)
	local insetTop, _, insetBottom = CloudUI.ContentInset(false, true)
	local hasBonus = (tonumber(data.Bonus) or 0) >= 1
	local function layoutWith(rows, act, tight)
		local out = { Rows = rows, Act = act }
		out.Stats = (rows.MergeBonus or (rows.SkipZeroBonus and not hasBonus)) and 2 or 3
		if rows.NoTime then
			out.Stats = out.Stats - 1 -- (P2 fix A) the micro card: no Time row
		end
		if act == "B" then
			out.Stats = out.Stats - 1 -- (held-calls I2 cards, D-C9 Micro-B) the restart row takes the Tokens row's slot
		end
		out.Cols = (rows.Columns and #members > 2) and rows.Columns or 1
		out.Members = #members > 1 and not rows.NoTeam
		local y = 0
		out.TitleY = y
		y = y + rows.Title
		out.DiffY = y
		y = y + rows.Diff
		out.ReasonY = y
		if reason then
			y = y + rows.Reason
		end
		y = y + rows.Gap
		out.StatsY = y
		if act == "B" then
			out.ActionsY = y
			y = y + rows.Row
		end
		y = y + rows.Row * out.Stats -- (U9-9 look) each row ends in its RowGap of stone
		out.MembersY = y
		if out.Members then
			y = y + math.ceil(#members / out.Cols) * rows.Member + 5
		end
		if act == "A" then
			-- (held-calls I2 cards, D-C9) the restart row between the members and the footer (the approved picture). (fix
			-- round 2) the slot as tall as the planks' wood and shadow and the footer's air need (RS.footGap): Full keeps its
			-- Row + 5, Compact +8, Mini / Micro +10 (their 40 px planks' shadow reached "Back to lobby")
			out.ActionsY = y
			y = y + math.max(rows.Row + 5, RS.footGap(rows, act))
		elseif act == "B" then
			-- (fix round 1) 3 px of the card's slack go above the footer (FootNudge). (fix round 2) the footer under the planks'
			-- shadow too (10 design px taller than today's Micro); tight (the taller card does not fit its room, nor does
			-- today's card: D-C9 keeps Micro-B no taller than today's): today's height, the footer steps aside under the row
			out.FootNudge = 3
			if tight then
				out.NoFoot = true
			else
				y = math.max(y, out.ActionsY + RS.footGap(rows, act) - out.FootNudge)
			end
		end
		out.FootY = y
		y = y + rows.Foot
		out.PanelH = insetTop + insetBottom + rows.Slack + y - rows.Trim
		-- (U9-9 look) the card's height an even number of screen px where one is near: its centre sits on a whole px
		-- (resultPosition), so its top and bottom do too
		local k = currentScale()
		for add = 0, 20 do
			local v = (out.PanelH + add) * k
			if math.abs(v - math.floor(v + 0.5)) < 1e-4 and math.floor(v + 0.5) % 2 == 0 then
				out.PanelH = out.PanelH + add
				break
			end
		end
		return out
	end
	local L, tier = nil, nil
	local rowKind = RS.kind(os.clock()) -- (held-calls I2 cards) "none": today's ladder, byte for byte
	local act = rowKind ~= "none" and "A" or nil
	for _, name in ipairs(RESULT_TIERS) do
		L, tier = layoutWith(RESULT_ROWS[name], act), name
		local okRoom, room = pcall(resultRoom, L.Rows.W)
		if not okRoom or type(room) ~= "number" or L.PanelH <= room then
			break
		end
		if act and name == "Micro" then
			-- (D-C9) not even Micro with the row below fits: Micro-B, the row in the Tokens row's slot (Micro's height)
			L, tier = layoutWith(RESULT_ROWS.Micro, "B"), "Micro-B"
			local okB, roomB = pcall(resultRoom, L.Rows.W)
			if okB and type(roomB) == "number" and L.PanelH > roomB then
				L = layoutWith(RESULT_ROWS.Micro, "B", true) -- (fix round 2) today's height, the footer steps aside (Q-C14)
			end
		end
	end
	local R = L.Rows
	local TITLE_H, REASON_H, ROW_H, MEMBER_H, FOOT_H = R.Title, R.Reason, R.Row, R.Member, R.Foot
	local titleY, diffY, reasonY, statsY, membersY, footY = L.TitleY, L.DiffY, L.ReasonY, L.StatsY, L.MembersY, L.FootY
	local showMembers = L.Members
	local panelH, panelW = L.PanelH, R.W
	result.Height, result.Width = panelH, panelW

	-- (kit B U9-9) the Signboard skin: wood frame, stone body and its lip, the red close block; the awning as wide as the
	-- card (the pitch's roof reaches 10 px past each side; a fixed size, never stretched)
	local panel = CloudUI.Panel({
		Name = "ResultCard",
		Skin = "Signboard",
		Size = UDim2.fromOffset(panelW, panelH),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = resultPosition(1.8, panelH, panelW),
		Closable = true,
		CloseBlock = false, -- (merge U9-9 x kitb-look1) the close sits in the banner's face, sized and drawn below
		OnClose = function()
			RS.close() -- (held-calls I2 cards) today's close; a member's note declines first
		end,
		Parent = UI.ResultHolder,
	})
	panel.Body.Active = false
	if panel.Roof then
		panel.Roof.Size = UDim2.fromOffset(panelW + 2 * RESULT_ROOF_OVER, panel.Roof.Size.Y.Offset)
	end
	addViewportScale(panel.Root)
	local inner = newFrame(panel.Content, "Inner", {
		Position = UDim2.new(0, 4, 0, 2 - R.Trim),
		Size = UDim2.new(1, -8, 1, -4 + R.Trim),
	})
	panel.Root:SetAttribute("Compact", R ~= RESULT_ROWS.Full)
	panel.Root:SetAttribute("Rows", tier == "Micro-B" and "Micro" or tier) -- (U9-9 review) Full / Compact / Mini, (P2 fix A) Micro
	-- (held-calls I2 cards) the ladder's facts for the checks: the tier (Micro-B too), the room, the card's and the row's height
	panel.Root:SetAttribute("Tier", tier)
	panel.Root:SetAttribute("PanelH", panelH)
	panel.Root:SetAttribute("ActionsH", L.ActionsY and R.Row or 0)
	panel.Root:SetAttribute("FootAside", L.NoFoot == true) -- (fix round 2) a tight Micro-B: the footer steps aside under the row
	panel.Root:SetAttribute("RestartRow", rowKind)
	local okRoomNow, roomNow = pcall(resultRoom, panelW)
	panel.Root:SetAttribute("Room", (okRoomNow and type(roomNow) == "number") and math.floor(roomNow * 10 + 0.5) / 10 or nil)
	-- (U9-9 look) the card is a crisp root: it slides in, and its blocks and icons sit on whole px of it at rest
	PixelCrisp.Root(panel.Root)

	-- (U9-9 look) one grammar with the run's other end cards (U9-6 RUN OVER, U9-7 FLOOR CLEARED): the outcome on the stone
	-- body's lip (green for a win, red for a loss) and two dark nails at the body's top corners (U9-7's SignKit.Nails look:
	-- WoodDark, 4 px, 5 in); the awning and the banner stay this card's own
	local stone = panel.Body and panel.Body:FindFirstChild("Stone")
	local stoneLip = stone and stone:FindFirstChild("Lip")
	if stoneLip then
		stoneLip.BackgroundColor3 = won and SIGN.GrassLip or SIGN.RedLip
		stoneLip:SetAttribute("Outcome", won and "Win" or "Loss")
		PixelCrisp.Lip(stoneLip, stoneLip.Size.Y.Offset)
	end
	if stone then
		-- on the root over the content: the compact cards' banner rides up under the awning (Trim), and the nails hold it
		local inX, inY = stone.Position.X.Offset + RESULT_NAIL_IN, stone.Position.Y.Offset + RESULT_NAIL_IN
		for _, side in ipairs({ 0, 1 }) do
			local nail = newFrame(panel.Root, side == 0 and "NailL" or "NailR", {
				AnchorPoint = Vector2.new(side, 0),
				Position = UDim2.new(side, side == 0 and inX or -inX, 0, inY),
				Size = UDim2.fromOffset(RESULT_NAIL, RESULT_NAIL),
				BackgroundTransparency = 0,
				BackgroundColor3 = SIGN.WoodDark,
				ZIndex = 9,
			})
			nail:SetAttribute("SignKit", "Nail")
			PixelCrisp.Adopt(nail, RESULT_NAIL) -- a whole-px square on a whole px
		end
	end

	-- the headline: a banner block across the card's top (VICTORY! gold, DEFEAT stone with the loss's red lip) with brown
	-- words, a plain Section title (a pop-up's title: the window ribbon is for window names); the red close block sits on
	-- its right end, inside the banner's face above its lip
	local banner = newFrame(inner, "Banner", {
		Position = UDim2.fromOffset(0, titleY),
		Size = UDim2.new(1, 0, 0, TITLE_H),
	})
	local bannerEdge, bannerLip = CloudUI.SignBlock(banner, won and "Selected" or "Stone", {
		EdgePx = 3,
		LipPx = RESULT_BANNER_LIP,
		Lip = (not won) and SIGN.RedLip or nil,
	})
	PixelCrisp.Edge(bannerEdge, 3)
	PixelCrisp.Lip(bannerLip, RESULT_BANNER_LIP)
	PixelCrisp.Box(banner)
	Theme.StyleTitle(newText(banner, "Headline", won and "VICTORY!" or "DEFEAT", "Title", R.Headline, SIGN.Text, {
		Size = UDim2.new(1, -(R.Close + 10), 1, -RESULT_BANNER_LIP),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	}), "Section")
	if panel.CloseButton then
		local close = panel.CloseButton
		close.Size = UDim2.fromOffset(R.Close, R.Close)
		close.AnchorPoint = Vector2.new(1, 0.5)
		-- root px: the card's Content sits at (12, the untitled inset), Inner 4 / 2 inside it
		local insetTop2 = CloudUI.ContentInset(false, true)
		close.Position = UDim2.new(1, -(12 + 4 + 6), 0, insetTop2 + 2 - R.Trim + titleY + math.floor((TITLE_H - RESULT_BANNER_LIP) / 2))
		-- (U9-9 look) its wood edge and lip on whole px (2.4 px drew uneven)
		local lipPx = 0
		for _, c in ipairs(close:GetChildren()) do
			if c:IsA("UIStroke") then
				PixelCrisp.Edge(c, c:GetAttribute("CrispEdge") or c.Thickness)
			elseif c.Name == "Lip" and c:IsA("GuiObject") then
				lipPx = c:GetAttribute("CrispLip") or c.Size.Y.Offset
				PixelCrisp.Lip(c, lipPx)
			end
		end
		PixelCrisp.Box(close)
		-- (U9-9 look 2) the X is the pitch's pixel icon (ic("x")) on the card's 2 px cell, brown on the red block, centred in
		-- the face above the lip: NeonKit.CloseMark's four bars turned 45 degrees drew a smooth anti-aliased X beside the
		-- toasts' crisp pixel x. (The same change for every kit B window's close block belongs in NeonKit.CloseMark, a
		-- shared file: raised at the gate)
		local old = close:FindFirstChild("CloseMark")
		local z = old and old.ZIndex or (close.ZIndex + 2)
		if old then
			old:Destroy()
		end
		PixelCrisp.Icon(close, "x", 18, SIGN.Text, {
			Name = "CloseMark",
			Position = UDim2.new(0.5, 0, 0.5, -math.floor(lipPx / 2)),
			ZIndex = z + 1,
		})
		-- (P2 fix A look review r1, major 6: the close was 24 x 24 at 390x844) a thumb's 44 screen px on a touch screen: a
		-- clear hit pad (HitFor) centred on the block, over it (relayout sizes it for the card's scale)
		if UserInputService.TouchEnabled then
			local pad = Instance.new("TextButton")
			pad.Name = "CloseHit"
			pad.Text = ""
			pad.BackgroundTransparency = 1
			pad.AutoButtonColor = false
			pad.BorderSizePixel = 0
			pad.AnchorPoint = Vector2.new(0.5, 0.5)
			pad.Position = UDim2.fromScale(0.5, 0.5)
			pad.ZIndex = z + 2
			pad:SetAttribute("HitFor", "Close")
			pad.Parent = close
			pad.Activated:Connect(function()
				RS.close() -- (held-calls I2 cards) as the X
			end)
			UI.ResultCloseHit = pad
			UI.ResultCloseSize = R.Close
			sizeCloseHit(currentScale())
		end
	end
	-- (U9-9 look 2) the frame's parts on whole px on all four sides: the stone inside the wood (4.8 px), the awning and
	-- its face (14.4 px high, a 3.2 px border)
	PixelCrisp.Box(panel.Body)
	if stone then
		PixelCrisp.Box(stone)
	end
	if panel.Roof then
		PixelCrisp.Box(panel.Roof)
		local face = panel.Roof:FindFirstChild("Face")
		if face then
			PixelCrisp.Box(face)
		end
	end

	-- (U9-9 look) the difficulty is a role chip in the kit's tag language (as FIGHTER / HELPER and the rarity tags): its
	-- colour on the face, its darker lip, a 2 px wood edge, the word and its stars inside in the ink that reads on it, the
	-- whole chip centred 4 px under the banner (the short bar under the words read as a slip). The mini card has none
	if not R.NoDiff then
		local diffText = tostring(data.DifficultyName or data.DifficultyId or "")
		local k = currentScale()
		-- (kit-b U9 merge check) the chip's word is 18 px under the screen's scale: the face moves the least it takes to read
		-- 4.5:1 (Extreme's red read 3.86:1 with the brown ink); the lip keeps the difficulty's own colour
		local face, ink = Theme.ReadableFace(diffColor, 4.5)
		local stars = math.min(5, math.max(0, math.floor(starCount)))
		local starsW = stars > 0 and (stars * 18 + (stars - 1) * 2 + RESULT_ICON_GAP) or 0
		local chip = newFrame(inner, "DiffChip", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, diffY + 10),
			Size = UDim2.fromOffset(200, 30),
		})
		local chipEdge, chipLip = CloudUI.SignBlock(chip, { Face = face, Lip = Theme.Darken(diffColor, 0.35), Edge = SIGN.Wood, Text = ink }, {
			EdgePx = 2,
			LipPx = RESULT_BANNER_LIP,
		})
		PixelCrisp.Edge(chipEdge, 2)
		PixelCrisp.Lip(chipLip, RESULT_BANNER_LIP)
		chip:SetAttribute("Difficulty", tostring(data.DifficultyId or ""))
		local diffLabel = newText(chip, "Difficulty", diffText, "Heading", 18, ink, {
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -20, 1, -RESULT_BANNER_LIP),
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 2,
		})
		if stars > 0 then -- (kit-b U7a) the stars are PixelIcons after the name, (U9-9 look) in the chip's ink
			PixelCrisp.Adopt(PixelIcon.Lead(diffLabel, "star", { After = true, Count = stars, Px = 18, Colour = ink, Gap = RESULT_ICON_GAP }))
		end
		-- the chip as wide as its word (as laid out; a measure until then) and its stars, whole px wide
		local function fitChip()
			local textW = diffLabel.TextBounds.X / math.max(0.01, PixelCrisp.ScaleAbove(diffLabel))
			if textW <= 0 then
				local okW, measured = pcall(Theme.Measure, diffText, "Heading", 18)
				textW = (okW and typeof(measured) == "Vector2") and measured.X or #diffText * 11
			end
			chip.Size = UDim2.fromOffset(PixelCrisp.Len(math.ceil(textW) + starsW + 20, k), 30)
			PixelCrisp.Refresh(chip)
		end
		fitChip()
		diffLabel:GetPropertyChangedSignal("TextBounds"):Connect(fitChip)
		PixelCrisp.Box(chip)
	end
	if reason then
		if R.ShortReason then
			reason = REASON_SHORT[tostring(data.Reason or "defeat")] or reason
		end
		newText(inner, "Reason", reason, "Body", 18, SIGN.TextMuted, {
			Position = UDim2.fromOffset(0, reasonY),
			Size = UDim2.new(1, 0, 0, REASON_H),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end

	-- stats
	local serial = result.Serial
	-- (kit B U9-9) a stat row: a stone block (tile face, 2 px wood edge, its lip), the caption and the value brown. (U9-9
	-- look) The block is Row - RowGap high (whole px at 0.8 and 1080p) and its value row ends on the lip, so an 18 px coin
	-- sits inside the face with a pixel clear above it and above the lip
	local function statRow(index, caption, valueText, valueColor)
		local rowY = statsY + (index - 1) * ROW_H
		local bar = newFrame(inner, "Row" .. caption, {
			Position = UDim2.fromOffset(2, rowY + 2),
			Size = UDim2.new(1, -4, 0, ROW_H - R.RowGap),
		})
		local barEdge, barLip = CloudUI.SignBlock(bar, "Stone", { EdgePx = 2, LipPx = RESULT_ROW_LIP })
		PixelCrisp.Edge(barEdge, 2)
		PixelCrisp.Lip(barLip, RESULT_ROW_LIP)
		PixelCrisp.Box(bar)
		newText(bar, "Caption", caption, "Body", 18, SIGN.Text, {
			Position = UDim2.new(0, 10, 0, 0),
			Size = UDim2.new(0.45, 0, 1, -RESULT_ROW_LIP),
		})
		return newText(bar, "Value", valueText, "Heading", R.Value, valueColor, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 0),
			Size = UDim2.new(0.55, 0, 1, -RESULT_ROW_LIP),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end
	local coinOpts = { After = true, Gap = RESULT_ICON_GAP, Colour = RESULT_COIN }

	-- MatchTokens is what was PAID OUT to this player (pet TokenBonus and rounding carry included), while
	-- TotalTokens is the course's raw token value, so the two must not be shown as "own / total" ("48 / 24"
	-- with a +100% pet). The row shows the personal payout on its own, like the member list below.
	local ownTokens = math.max(0, math.floor(tonumber(data.MatchTokens) or 0))
	local bonus = math.max(0, math.floor(tonumber(data.Bonus) or 0))
	local seconds = tonumber(data.Seconds) or 0

	-- (P2 fix A) the micro card leaves the Time row out: the Tokens row is its first
	local tokenIndex = 1
	if not R.NoTime then
		statRow(1, "Time", Util.FormatTime(seconds), SIGN.Text)
		tokenIndex = 2
	end
	-- (kit-b U7a) the amounts end in the Cloud Token coin (a PixelIcon after the number)
	-- (held-calls I2 cards, D-C9) Micro-B: the restart row in the Tokens row's slot
	local tokenValue = (L.Act ~= "B") and statRow(tokenIndex, "Tokens", "0", SIGN.Text) or nil
	if tokenValue then
		PixelCrisp.Adopt(PixelIcon.Lead(tokenValue, Theme.Currency.Tokens.Icon, coinOpts))
	end
	-- (kit B U9-9) the compact card leaves a missing bonus out (L.Stats 2); (U9-9 look) the mini card shows it in the
	-- Tokens row. (U9-9 look 2) On a gold chip (the kit's Selected face and its lip, the HUD's run chip) left of the total,
	-- so the "+10" reads as the win bonus (plain "11  +10" said nothing)
	local merged = R.MergeBonus and bonus > 0 and tokenValue ~= nil
	local bonusValue = L.Stats >= 3 and statRow(3, "Win bonus", bonus > 0 and "+0" or "-", bonus > 0 and SIGN.Text or SIGN.TextMuted) or nil
	if tokenValue then
		countUp(tokenValue, ownTokens, 0.45, 0.8, function(n)
			return tostring(n)
		end, serial)
	end
	if merged then
		local row = tokenValue.Parent
		local text = "+" .. tostring(bonus)
		local okW, measured = pcall(Theme.Measure, text, "Heading", 18)
		local textW = (okW and typeof(measured) == "Vector2") and measured.X or #text * 11
		local chip = newFrame(row, "BonusChip", {
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(math.ceil(textW) + 12, RESULT_CHIP_H), -- (PixelCrisp.Box below: on whole px)
			ZIndex = 2,
		})
		-- (no wood edge of its own: in the row's 20 px face the chip's edge doubled the row's wood line; the gold face and
		-- its lip set inside the stone with a clear pixel above and below)
		local chipEdge, chipLip = CloudUI.SignBlock(chip, "Selected", { EdgePx = 2, LipPx = RESULT_CHIP_LIP })
		chipEdge:Destroy()
		PixelCrisp.Lip(chipLip, RESULT_CHIP_LIP)
		chip:SetAttribute("Bonus", bonus)
		newText(chip, "Bonus", text, "Heading", 18, SIGN.Text, {
			Size = UDim2.new(1, 0, 1, -RESULT_CHIP_LIP),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		})
		-- 6 px left of the count's first digit (the digits end RESULT_ICON_GAP before the coin, PixelIcon.Lead),
		-- re-placed as the count runs up; in the face above the row's lip
		local function placeChip()
			local k = math.max(0.01, PixelCrisp.ScaleAbove(tokenValue))
			local digits = tokenValue.TextBounds.X
			if digits <= 0 then
				local okV, v = pcall(Theme.Measure, tokenValue.Text, "Heading", R.Value)
				digits = ((okV and typeof(v) == "Vector2") and v.X or 0) * k
			end
			local coin = tokenValue:FindFirstChild("TrailIcon")
			local textR = coin and coin.AbsolutePosition.X - RESULT_ICON_GAP * k or (tokenValue.AbsolutePosition.X + tokenValue.AbsoluteSize.X)
			local fromRight = (row.AbsolutePosition.X + row.AbsoluteSize.X - (textR - digits)) / k
			chip.Position = UDim2.new(1, -math.ceil(fromRight + 6), 0.5, -math.floor(RESULT_ROW_LIP / 2))
		end
		placeChip()
		tokenValue:GetPropertyChangedSignal("TextBounds"):Connect(placeChip)
		tokenValue:GetPropertyChangedSignal("Text"):Connect(placeChip)
		PixelCrisp.Box(chip)
	end
	if bonus > 0 and bonusValue then
		PixelCrisp.Adopt(PixelIcon.Lead(bonusValue, Theme.Currency.Tokens.Icon, coinOpts))
		countUp(bonusValue, bonus, 0.9, 0.7, function(n)
			return "+" .. tostring(n)
		end, serial)
	end

	-- members
	if showMembers then
		-- (kit B U9-9) the compact card lays a team of three or four in two columns: each a name and its tick / cross
		local cols = L.Cols
		for i, m in ipairs(members) do
			local col = (i - 1) % cols
			local line = math.floor((i - 1) / cols)
			local row = newFrame(inner, "Member" .. i, {
				Position = UDim2.new(col / cols, col > 0 and 3 or 0, 0, membersY + line * MEMBER_H),
				Size = UDim2.new(1 / cols, cols > 1 and -3 or 0, 0, MEMBER_H),
			})
			PixelCrisp.Box(row) -- (U9-9 look) on a whole px of the card
			local mine = isLocalName(m.Name)
			-- (kit B U9-9) the player's own line on a pale gold strip (the selected face); every name brown
			if mine then
				row.BackgroundTransparency = 0
				row.BackgroundColor3 = SIGN.Selected
				row:SetAttribute("Mine", true)
			end
			-- (U9-9 look) the amount ends 5 design px (4 px at 0.8) before the tick's 18 px icon, the coin as far before it
			newText(row, "Name", m.Name, "Body", 18, SIGN.Text, {
				Position = UDim2.new(0, 6, 0, 0),
				Size = UDim2.new(1, cols > 1 and -36 or -110, 1, 0),
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			if cols == 1 then
				local tokens = newText(row, "Tokens", tostring(m.Tokens), "Heading", 18, SIGN.Text, {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -35, 0, 0),
					Size = UDim2.fromOffset(70, MEMBER_H),
					TextXAlignment = Enum.TextXAlignment.Right,
				})
				-- (kit-b U7a) the coin before the amount
				PixelCrisp.Adopt(PixelIcon.Lead(tokens, Theme.Currency.Tokens.Icon, { Gap = RESULT_ICON_GAP, Colour = RESULT_COIN }))
			end
			-- (kit-b U7a) the state is a PixelIcon: a tick when finished, an x when downed (kit B: the grass / red lips'
			-- deep tones that read on stone)
			local mark, stateColor = nil, SIGN.Text
			if m.Finished then
				mark, stateColor = "check", SIGN.GrassLip
			elseif m.Downed then
				mark, stateColor = "x", SIGN.RedLip
			end
			local state = newText(row, "State", "", "Heading", 18, stateColor, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -5, 0, 0),
				Size = UDim2.fromOffset(25, MEMBER_H),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			if mark then
				state:SetAttribute("PixelIcon", mark)
				PixelCrisp.Adopt(PixelIcon.Host(state, mark, 18))
			end
		end
	end

	-- (held-calls I2 cards) the restart row (the layout gave it its place)
	if L.ActionsY then
		RS.mount(inner, L, R, rowKind)
		panel.Root:SetAttribute("FitRung", RS.Rung)
	else
		RS.Set, RS.Frame = "0", nil
		RS.Items, RS.Lines = {}, {} -- (fix round 1) no row: nothing left for RS.paint to walk
	end

	-- footer: countdown to the lobby
	RS.NoFoot = L.NoFoot == true -- (fix round 2) a tight Micro-B: no footer while the row shows (the countdown loop)
	-- (fix round 1) Micro-B: 3 px of the card's slack under the footer go above it, clear of the row's planks and shadow.
	-- (fix round 2) the layout says how much (L.FootNudge), with the footer's place under the planks (RS.footGap)
	local footer = newText(inner, "Footer", "", "Toast", RS.FOOT_TEXT, SIGN.TextMuted, {
		Position = UDim2.fromOffset(0, footY + (L.FootNudge or 0)),
		Size = UDim2.new(1, 0, 0, FOOT_H),
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	PixelCrisp.Refresh(panel.Root) -- (U9-9 look) every block, lip, edge and icon on whole px of the card
	return panel, footer, serial
end

-- again: (held-calls I2 cards) the same result built again in place (the restart row came or went): no slide, no
-- confetti, the same countdown
local function showResults(data, again)
	if type(data) ~= "table" or not UI.ResultHolder then
		return
	end
	closeResults(true)
	result.Serial = result.Serial + 1
	if not again then
		RS.Deadline = os.clock() + (Config.Match.EndScreenSeconds or 10)
	end
	RS.Again = again == true
	local ok, panel, footer, serial = pcall(buildResults, data)
	RS.Again = false
	if not ok then
		warn("[NotifyController] result card failed: " .. tostring(panel))
		return
	end
	result.Panel = panel
	publishResultCard()

	if again then
		panel.Root.Position = resultPosition(1)
	else
		tween(panel.Root, 0.5, { Position = resultPosition(1) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		if data.Won == true then
			burstConfetti(panel.Root, serial)
		end
	end

	-- "Back to lobby in Ns"
	task.spawn(function()
		while result.Serial == serial and footer.Parent do
			local now = os.clock()
			RS.step(now) -- (held-calls I2 cards) the row's state, the ack, the drop
			if result.Serial ~= serial then
				return -- (built again: that build runs its own countdown)
			end
			-- (held-calls I2 cards) hidden while the note shows; a member left out counts to the pending start (Q7). (fix round 2)
			-- and under the leader's locked planks while a restart is pending: the match starts, nobody goes "back to lobby"
			local kindNow = RS.kind(now)
			local hide = kindNow == "note" or (kindNow == "locked" and RS.Pending ~= nil) or (RS.NoFoot and kindNow ~= "none")
			if footer.Visible == hide then
				footer.Visible = not hide
			end
			local left = math.ceil(RS.footerAt() - now)
			if (left <= 0 and not RS.Pending) or (RS.Hold and now >= RS.Hold) then
				footer.Text = "Going back to the lobby..."
				break
			end
			footer.Text = "Back to lobby in " .. tostring(math.max(1, left)) .. "s"
			task.wait(0.2)
		end
		-- safety net: the server normally clears MatchState (which closes the card) right about now. (fix round 1) The row
		-- keeps its 0.2 s steps meanwhile: a Restart that comes after the footer's count ended still counts down (lag)
		local netAt = os.clock() + 5
		while result.Serial == serial and os.clock() < netAt do
			RS.step(os.clock())
			task.wait(0.2)
		end
		-- (held-calls I2 cards, CL5) not while a restart is pending: until its start plus 3 s
		while result.Serial == serial and RS.Hold and os.clock() < RS.Hold do
			RS.step(os.clock())
			task.wait(0.2)
		end
		if result.Serial == serial then
			closeResults(false)
		end
	end)
end

-- (held-calls I2 cards) when the footer's count ends: today's deadline; a member left out of a pending restart: its start
function RS.footerAt()
	local p = RS.Pending
	if p and RS.kind(os.clock()) ~= "note" then
		return p.At + p.In
	end
	return RS.Deadline or os.clock()
end

-- (held-calls I2 cards) the row follows its state: built again when its set changes, painted in place otherwise; a member's
-- note acks once on screen within 0.7 s of the Restart's arrival (CL4), is dropped when not on screen by then or when the
-- server shows no Stay 1.5 s after the ack, and declines (LeaveMatch) when a window takes it off the screen (CL6)
function RS.step(now)
	local panel = result.Panel
	if not (panel and panel.Root and panel.Root.Parent and RS.Data) then
		return
	end
	local kind = RS.kind(now)
	if kind == "note" and not RS.isLeader() then
		local n, p = RS.Note, RS.Pending
		local on = RS.onScreen()
		if not n.Acked then
			if on and now - p.First <= 0.7 then
				n.Acked, n.At = true, now
				RS.fire("ObbyPick", p.Level, "Stay")
			elseif now - p.First > 0.7 then
				RS.Dropped = true
			end
		elseif not RS.Stay and now - n.At >= 1.5 then
			RS.Dropped = true
		elseif not on and not n.Declined and now < p.At + p.In then
			n.Declined = true
			RS.fire("LeaveMatch")
		end
		kind = RS.kind(now)
	end
	local key = RS.setKey(kind)
	if key ~= RS.Set then
		if key == "0" or RS.Set == "0" or RS.Set == nil then
			showResults(RS.Data, true) -- the card's form changes (the row comes or goes)
			return
		end
		RS.fillRow(kind, now)
	end
	RS.paint(kind, now)
	RS.padsClear()
	-- (held over keys until the row goes: once hidden they can no longer be measured)
	RS.keys(kind ~= "none" and (RS.KeysHid == true or RS.overKeys()))
end

-- (held-calls I2 cards) MatchState: the pending restart (validated), the own Stay, a cancel; a new phase after a pending
-- restart (the new match) closes the card
function RS.onState(state)
	if type(state) ~= "table" then
		return
	end
	local now = os.clock()
	if state.Phase ~= "Ended" then
		if RS.Pending and result.Panel then
			closeResults(false)
		end
		RS.Pending = nil
		return
	end
	local me = LocalPlayer.UserId
	local stay = false
	for _, m in ipairs(type(state.Members) == "table" and state.Members or {}) do
		if type(m) == "table" and m.UserId == me and m.Stay == true then
			stay = true
		end
	end
	RS.Stay = stay
	if not (RS.Lead and RS.Won and RS.Level) or not result.Panel then
		return -- (CL11) no Lead in the own MatchResult: today's card, whatever MatchState says
	end
	local r = state.Restart
	-- (fix round 1) the Ended phase naming no leader and no restart: the leader left before picking (the server's rule
	-- names nobody); nobody can pick, so today's card (its footer), not "The leader picks what's next"
	if state.Lead == nil and r == nil and not RS.Pending and not RS.Used then
		RS.Used = true
	end
	-- (fix round 1) a Stay later than 1.5 s after the ack while the Restart is still pending (lag): the note comes back
	if stay and RS.Dropped and RS.Pending and RS.Note and RS.Note.Acked and not RS.Note.Declined then
		RS.Dropped = false
	end
	if type(r) == "table" and RS.known(r.Level) and RS.int(r.In, 0, 10) then
		if not RS.Used then
			local first = RS.Pending and RS.Pending.First or now
			local zero = (RS.Pending == nil) and r.In < 1 or (RS.Pending ~= nil and RS.Pending.Zero == true)
			RS.Pending = { Level = r.Level, In = r.In, At = now, First = first, Zero = zero }
			RS.Note = RS.Note or {}
			RS.Hold = RS.Hold or (first + r.In + 3)
		end
	elseif r == nil and RS.Pending then
		-- the cancel: today's card, no planks come back. (I6 follow-up, gate 3) and no hold: the cancelled / failed restart's
		-- start + 3 s no longer stands, so the footer counts on to today's deadline (it read "Going back to the lobby..." early)
		RS.Pending, RS.Used, RS.Hold = nil, true, nil
	end
	RS.step(now)
end

local function buildResultHolder()
	local holder, pad = newHolder("ResultHolder")
	UI.ResultHolder = holder
	UI.ResultPad = pad
end

----------------------------------------------------------------------
-- Other players' dash puffs
----------------------------------------------------------------------
local function newEmitter(parent, props)
	local emitter = Instance.new("ParticleEmitter")
	FxSprites.Apply(emitter, props.Sprite) -- props.Sprite: an FxSprites role (texture + flipbook)
	for key, value in pairs(props) do
		if key ~= "Sprite" then
			emitter[key] = value
		end
	end
	emitter.Parent = parent
	return emitter
end

local function dashPuff(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - root.Position).Magnitude > FX_MAX_DISTANCE then
		return
	end

	local feetOffset = 3
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then
		feetOffset = humanoid.HipHeight + root.Size.Y * 0.5
	end
	feetOffset = Util.Clamp(feetOffset, 2, 5)

	local instances = {}
	local soft = Theme.Lighten(Colors.Stamina, 0.55)

	local feet = Instance.new("Attachment")
	feet.Name = "NC_DashFeet"
	feet.Position = Vector3.new(0, -feetOffset + 0.2, 0)
	feet.Parent = root
	table.insert(instances, feet)

	local puff = newEmitter(feet, {
		Name = "NC_DashPuff",
		Sprite = "Puff",
		Color = ColorSequence.new(Colors.Cloud, Colors.CloudShade),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 3.2),
		}),
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(5, 10),
		SpreadAngle = Vector2.new(70, 70),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
		Drag = 3,
		LightEmission = 0.05,
		LockedToPart = false,
		Rate = 0,
		Enabled = false,
	})
	puff:Emit(7)

	local sparks = newEmitter(root, {
		Name = "NC_DashSparks",
		Sprite = "Sparkle",
		Color = ColorSequence.new(soft, Colors.Stamina),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(8, 18),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		LightEmission = 0.8,
		LockedToPart = false,
		Rate = 0,
		Enabled = false,
	})
	sparks:Emit(6)
	table.insert(instances, sparks)

	-- a short ribbon through the torso while the dash lasts
	local top = Instance.new("Attachment")
	top.Name = "NC_DashTrailTop"
	top.Position = Vector3.new(0, 1.2, 0)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "NC_DashTrailBottom"
	bottom.Position = Vector3.new(0, -1.4, 0)
	bottom.Parent = root
	table.insert(instances, top)
	table.insert(instances, bottom)

	local trail = Instance.new("Trail")
	trail.Name = "NC_DashTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.3
	trail.MinLength = 0.1
	trail.FaceCamera = true
	trail.LightEmission = 0.5
	trail.Color = ColorSequence.new(soft, Colors.Stamina)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	trail.Parent = root
	table.insert(instances, trail)

	task.delay(Config.Physics.DashDuration + 0.08, function()
		pcall(function()
			trail.Enabled = false
		end)
	end)
	task.delay(1.2, function()
		for _, inst in ipairs(instances) do
			pcall(function()
				inst:Destroy()
			end)
		end
	end)
end

local function onDashFx(userId)
	if type(userId) ~= "number" or userId == LocalPlayer.UserId then
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return
	end
	local now = os.clock()
	local last = lastDashFx[userId]
	if last and now - last < FX_MIN_INTERVAL then
		return
	end
	lastDashFx[userId] = now
	dashPuff(player)
end

----------------------------------------------------------------------
-- Remote handlers + wiring
----------------------------------------------------------------------
-- Kind "pull": the line into the system chat (RBXSystem), the rarity word after the last " hatched a " coloured by
-- Config.Rarities. Answers true when it went to the chat; never yields (FindFirstChild, no WaitForChild).
local function pullToChat(text)
	local channels = game:GetService("TextChatService"):FindFirstChild("TextChannels")
	local channel = channels and channels:FindFirstChild("RBXSystem")
	if not (channel and channel:IsA("TextChannel")) then
		return false
	end
	local line = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	local at, from = nil, 1
	while true do -- the last " hatched a " (a display name could hold the words too)
		local s, e = string.find(line, " hatched a ", from, true)
		if not s then
			break
		end
		at, from = e, e + 1
	end
	local word = at and string.match(line, "^(%a+)", at + 1)
	-- Config.Eggs.ChatColors overrides a rarity colour that reads badly on the dark chat (Secret's near-black; Task 26)
	local chat = type(Config.Eggs) == "table" and type(Config.Eggs.ChatColors) == "table" and Config.Eggs.ChatColors or {}
	for _, rarity in ipairs(Config.Rarities) do
		local color = word and rarity.Id == word and (typeof(chat[word]) == "Color3" and chat[word] or rarity.Color)
		if typeof(color) == "Color3" then
			line = string.sub(line, 1, at) .. '<font color="' .. hex(color) .. '">' .. word .. "</font>" .. string.sub(line, at + 1 + #word)
			break
		end
	end
	channel:DisplaySystemMessage(line)
	return true
end

-- which held toast leaves when the list is full: the oldest low-value one (HELD_LOW), else the oldest that is not
-- Keep, else the oldest
local function heldVictim()
	local plain = nil
	for i, entry in ipairs(held) do
		if not entry.Keep then
			local _, name = kindColor(entry.Kind)
			if HELD_LOW[name] then
				return i
			end
			plain = plain or i
		end
	end
	return plain or 1
end

-- parks a toast while held (the title screen); an identical one already parked only counts up
local function holdToast(text, kind, duration, keep)
	local now = os.clock()
	for _, entry in ipairs(held) do
		if entry.Text == text and entry.Kind == kind then
			entry.Count = entry.Count + 1
			entry.At = now
			entry.Duration = duration
			entry.Keep = entry.Keep or keep
			return
		end
	end
	table.insert(held, { Text = text, Kind = kind, Duration = duration, Keep = keep, Count = 1, At = now })
	while #held > HELD_MAX do
		table.remove(held, heldVictim())
	end
end

-- opts (4th argument, optional table): System = true shows it even while held (the save-wait toasts: they describe the
-- moment, so they must not arrive late); Keep = true keeps it through the hold's age limit and its cap (the join welcome)
local function onNotify(text, kind, duration, opts)
	opts = type(opts) == "table" and opts or nil
	if kind == "pull" then
		-- a chat line, not a toast: never held (the chat is not the title screen's toast column)
		local ok, shown = pcall(pullToChat, tostring(text))
		if ok and shown then
			return
		end
		kind = "good" -- no chat channel (or it failed): today's toast
	end
	if next(holders) ~= nil and kind ~= "bad" and not (opts and opts.System == true) then
		holdToast(tostring(text), kind, duration, opts ~= nil and opts.Keep == true)
		return
	end
	addToast(text, kind, duration)
end

local function onMatchResult(data)
	if type(data) == "table" then
		RS.reset(data) -- (held-calls I2 cards) the row's facts from the player's own result
	end
	showResults(data)
end

local function onMatchState(state)
	-- the server clears MatchState when it sends the player back to the lobby
	if state == nil then
		closeResults(false)
		return
	end
	RS.onState(state) -- (held-calls I2 cards) the obby restart's MatchState fields
end

-- Remotes.Get yields until the folder replicates, so every hook runs in its own thread.
local function hook(name, handler)
	task.spawn(function()
		local ok, remote = pcall(Remotes.Get, name)
		if not ok or not remote then
			warn("[NotifyController] remote " .. name .. " unavailable: " .. tostring(remote))
			return
		end
		remote.OnClientEvent:Connect(function(...)
			local okCall, err = pcall(handler, ...)
			if not okCall then
				warn("[NotifyController] " .. name .. " handler failed: " .. tostring(err))
			end
		end)
	end)
end

local function hookCamera()
	local cameraConn = nil
	local function bind()
		if cameraConn then
			cameraConn:Disconnect()
			cameraConn = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			cameraConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				pcall(relayout)
			end)
		end
		pcall(relayout)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bind)
	bind()
	task.delay(0.5, function()
		pcall(relayout)
	end)
	task.delay(2, function()
		pcall(relayout)
	end)
end

-- (pitch4 hc-fold fix round 1 of the Opus stand-in gate) the column placed now, as followPanels' next tick would: the
-- tutorial asks for it (TutorialController's R.placeColumn) when a window opens, a closed window's dock has gone or a phone
-- spectator's card comes, goes or moves while a toast shows, so its guide's toast state is decided on the column's new
-- place in the same frame (its hold waited up to 0.5 s for the follow)
function NotifyController.PlaceColumn()
	if #toasts == 0 and #waiting == 0 then
		return
	end
	local ok, err = pcall(function()
		SL.placeNow()
		if #waiting > 0 and flushWaiting then
			flushWaiting()
		end
	end)
	if not ok then
		warn("[NotifyController] the toast column could not be placed: " .. tostring(err))
	end
end

-- (pitch4 hc-fold fix round 2 of the Opus stand-in gate) how many toasts wait to come back (pushed out for room; flushWaiting
-- brings the first back once the column has room and the last slot's collapse is over): TutorialController keeps Nimbus'
-- tile aside between two toasts that stand over it
function NotifyController.Waiting()
	return #waiting
end

-- (roll-look review round 1) a local toast, as the Notify remote would show it: for the menu's side hint while its gui
-- (NimbusMenu) is off (the egg stage hides the HUD; NimbusNotify stays). -> true when shown (or queued for room, or held)
function NotifyController.Toast(text, kind, duration)
	if not initialized or not UI.Stack or type(text) ~= "string" then
		return false
	end
	local ok = pcall(onNotify, text, kind or "info", duration)
	return ok
end

-- (held calls TOASTFIGHT) the STRIP_FORMS row a toast's text (in this device's words) matches, or nil; and what the fight
-- strip shows of it in `room` design px (tests and the renders read these)
function NotifyController.StripRow(text)
	return (stripRow(text))
end

-- (lane hc-toast33) maxLines (optional): 2 = the slim line's options with 2 lines allowed -> its text and line count (the first
-- option that fits `room` by the measure); without it the one-line form as today
function NotifyController.StripText(text, room, maxLines)
	room = tonumber(room) or (TOAST_W - 2 * STRIP.Side - (STRIP.Chip + STRIP.ChipGap))
	if tonumber(maxLines) and tonumber(maxLines) >= 2 then
		local width = room + 2 * STRIP.Side + (STRIP.Chip + STRIP.ChipGap)
		local o = SL.options(tostring(text or ""), "", { Width = width, MaxLines = 2 }, true)[1]
		return o.Text, o.Lines
	end
	return stripText(text, room), 1
end

-- (lane hc-toast33) the slim line's home now (tests and the renders read it): "fight" | "watch" | "dock" | "top" | "slot" | nil
function NotifyController.SlimHome()
	local place = toastPlacement()
	return place.Strip and place.Home or nil
end

-- (held calls C21) "ready to evolve" without the level-up toast: the Ring's and the Dungeon's end cards name a pet that
-- reached its evolve level ("Stormfang Lv 20, ready to evolve!"); the pets a card could not name whole (its row cut to
-- "+N more"), and every ready pet of an End no card showed, come here (`names`; `key`: the card, whose later build replaces
-- its list). Once the fight's screens have closed (no InBattle, no battle HUD, result card, loss screen or dungeon End
-- card) ONE local toast names them: "Stormfang is ready to evolve!", "Stormfang and 2 more are ready to evolve!". The
-- server sends no extra notice (PLAN section 4, C21, review 10).
local readyState = { Lists = {}, Armed = false } -- Lists: [key] = { name, ... }
local function fightScreensUp()
	local inBattle = LocalPlayer:GetAttribute((Config.Attr and Config.Attr.InBattle) or "InBattle")
	if inBattle ~= nil and inBattle ~= false and inBattle ~= "" then
		return true
	end
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return false
	end
	local function up(guiName, names)
		local gui = playerGui:FindFirstChild(guiName)
		if not (gui and gui:IsA("ScreenGui") and gui.Enabled) then
			return false
		end
		for _, name in ipairs(names) do
			local obj = gui:FindFirstChild(name, true)
			local cur, shown = obj, obj ~= nil and obj:IsA("GuiObject")
			while shown and cur and cur ~= gui do
				if cur:IsA("GuiObject") and not cur.Visible then
					shown = false
				end
				cur = cur.Parent
			end
			if shown then
				return true
			end
		end
		return false
	end
	return up("NimbusBattle", { "ResultCard", "NextRoundCard", "Team", "Commands" }) or up("NimbusLoss", { "LossCard" })
		or up("NimbusDungeonRun", { "EndCard" })
end
local flushReady
function flushReady()
	readyState.Armed = false
	local keys = {}
	for key in pairs(readyState.Lists) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	local all, seen = {}, {}
	for _, key in ipairs(keys) do
		for _, name in ipairs(readyState.Lists[key]) do
			if not seen[name] then
				seen[name] = true
				all[#all + 1] = name
			end
		end
	end
	if #all == 0 then
		readyState.Lists = {}
		return
	end
	if fightScreensUp() then
		readyState.Armed = true
		task.delay(0.5, flushReady)
		return
	end
	readyState.Lists = {}
	local text = (#all == 1) and (all[1] .. " is ready to evolve!") or (all[1] .. " and " .. (#all - 1) .. " more are ready to evolve!")
	pcall(onNotify, text, "good", 6)
end

function NotifyController.ReadyAfterFight(names, key)
	local list = {}
	for _, name in ipairs(type(names) == "table" and names or {}) do
		if type(name) == "string" and name ~= "" then
			list[#list + 1] = name
		end
	end
	readyState.Lists[tostring(key or "Fight")] = list
	if not readyState.Armed then
		readyState.Armed = true
		task.delay(1, flushReady)
	end
end

-- (quick wins, win 1) owner-keyed hold of the gameplay toasts (see the header). Letting go as the last owner drops the
-- stale ones (older than HELD_SECONDS, unless Keep) and shows the rest one by one in the order sent (drainReleased);
-- an owner that never held changes nothing.
function NotifyController.SetHeld(who, on)
	if type(who) ~= "string" or who == "" then
		return
	end
	if on == true then
		holders[who] = true
		return
	end
	if holders[who] == nil then
		return
	end
	holders[who] = nil
	if next(holders) ~= nil then
		return
	end
	local now = os.clock()
	for _, entry in ipairs(held) do
		if entry.Keep or now - entry.At <= HELD_SECONDS then
			table.insert(released, entry)
		end
	end
	held = {}
	if not drainArmed then
		drainReleased()
	end
	SL.recap() -- (hc-toast33 fix round 2: a line that already shows has them behind it now)
end

function NotifyController.IsHeld()
	return next(holders) ~= nil
end

function NotifyController.Init()
	if initialized then
		return
	end
	initialized = true
	if not LocalPlayer then
		return
	end

	-- hook the remotes first so nothing sent while the GUI builds is lost to a yield
	hook("Notify", onNotify)
	hook("MatchResult", onMatchResult)
	hook("MatchState", onMatchState)
	hook("DashFx", onDashFx)

	local ok, err = pcall(function()
		UI.Gui = CloudUI.NewScreenGui("NimbusNotify", 30)
		buildResultHolder() -- first: toasts are created afterwards, so they draw on top of the card
		buildToastStack()
		applyMargins()
		hookCamera()
	end)
	if not ok then
		warn("[NotifyController] GUI setup failed: " .. tostring(err))
	end
	-- (lane hc-toast33 fix round 2) when Roblox's touch controls came back: a docked window is closing (SL.closing)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TouchControlsEnabled"):Connect(function()
			SL.thumbBack = GuiService.TouchControlsEnabled and os.clock() or nil
		end)
	end)
	-- (lane hc-toast33) the slim line re-homes on the frame its home changes (SL.watchHomes: idle with no toast)
	game:GetService("RunService").Heartbeat:Connect(function()
		local okW, errW = pcall(SL.watchHomes)
		if not okW and not SL.watchWarned then
			SL.watchWarned = true
			warn("[NotifyController] the slim line could not follow its home: " .. tostring(errW))
		end
	end)
	task.spawn(function()
		local okHud, hudErr = pcall(watchHud)
		if not okHud then
			warn("[NotifyController] could not follow the HUD layout: " .. tostring(hudErr))
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastDashFx[player.UserId] = nil
	end)
	-- (playtest 2026-11-28 C4) a change of device (a touch laptop tapped, a pad picked up) re-words the live toasts
	local okWords, DeviceWords = pcall(require, Shared:WaitForChild("DeviceWords"))
	if okWords and type(DeviceWords) == "table" and type(DeviceWords.Changed) == "function" then
		DeviceWords.Changed(function()
			local okReword, why = pcall(function()
				for _, live in ipairs(toasts) do
					if not live.Dead and type(live.Source) == "string" then
						local text = truncateText(toastWords(live.Source), MAX_TOAST_CHARS)
						if text ~= "" and text ~= live.Text then
							live.Text = text
							refreshToastText(live)
						end
					end
				end
				SL.placeNow()
			end)
			if not okReword then
				warn("[NotifyController] the toasts could not follow the device: " .. tostring(why))
			end
		end)
	end
end

return NotifyController
