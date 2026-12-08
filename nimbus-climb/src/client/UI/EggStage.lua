-- EggStage (client UI; lobby-shop Tasks 20 / 27, docs/superpowers/specs/2026-11-07-lobby-shop-design.md 16.4 "The
-- egg-opening cutscene" and 5.5 "The egg stage"): the stage every roulette spin plays through. The one BuyRoulette request
-- path, the RouletteResult listener and its queue, and the seven phases dressed as storyboard A "Pedestal" (the owner's
-- pick, .superpowers/lobby-shop/pitch/CUTSCENE_PICK.md, with Gemini's cloud ring): the world dims (a navy Dim, four
-- vignette edges, HatchFx.Dim's blur and "Hatch" tint on High), the machine's name slides down, the server's strip
-- scrolls with speed streaks, the landed egg rises out of it onto a cloud-stone pedestal in a spot light with its rarity
-- backlight and a turning cloud ring, cracks glow and light leaks as it shakes (the push-in: its UIScale to 1.06), then
-- bursts (halves, the shock ring, the rays, the sparks, the ring's swell in the rarity colour, a white or gold flash) and
-- the pet pops on the pedestal under its banner (Legendary and up keep slow gold rays, Mythic / Secret confetti, Secret
-- a starry backdrop and a violet aura). The effects are client/UI/HatchFx; ShopController calls Init (Task 22).
-- Sounds: the owner's egg keys (Config.Audio Egg*), each playing Config.Audio.Fallback (today's roulette sounds, or
-- nothing) while its id is 0.
-- (egg-3d, spec 16.14) an x1 roll's hero egg is the real Blender egg (client/UI/Egg3D: a ViewportFrame "Egg3D" in the
-- Egg1 frame, attribute Egg3D = its key) when its key is usable here on High graphics: it turns slowly over the rise,
-- settles as it cracks, rocks in 3D with the shakes and, when its two halves' keys are usable too, splits into them at
-- the burst (the frame moves into Halves1, attribute Split3D) and they fly apart; else today's 2D halves. No id, Low
-- graphics, a phone with a 3D egg already showing or a failed Assemble: today's 2D egg exactly. (egg-cards, spec 16.18)
-- An x3's three hero eggs are 3D the same way, each cracking into its halves at its own burst, when all three are
-- usable at once (H.use3d: Egg3D's limit is 3 on PC / tablets, 1 on a phone, so a phone's x3 stays 2D); never a mix.
-- The strip cards draw the Blender egg's picture (HatchLook.EggImage, the TextureIds keys egg_card_<rarity>) when all
-- seven have ids (HatchLook.EggPictures; preloaded at Init); else (today: nothing uploaded) the painted egg, never a mix.
-- (roll-look, spec 16.15 "Roll look A+B") the dressed roll and opening (client/UI/HatchLook builds the pieces): the HUD
-- hides, glossy strip cards under a gold window with B's colour tell, an overshoot and a land pop (Task 1); the opening
-- (Task 2): every egg rises onto a flat lit plinth in its Pedestal box (HatchLook.Plinth: neutral, popping 0.6 -> 1 and
-- fading in over the rise), Gemini's tweak from Rare up at the first shake (the plinth, the cloud ring and faint turning
-- rays take the rarity colour; x3: the rays for the best pull only), the burst's punch (Hero's UIScale "Punch", Burst's
-- following it, High only; review round 1: the title and the chips are never scaled), the sparks capped at 16 on phones;
-- below Rare the plinth takes its colour at the burst. The reveal (Task 3): the rarity word as letters popping in turn
-- (HatchLook.Word: gradient, outline, glow; an x3 phone column one label), B's silhouette from Legendary (the best pull's
-- pets black for 0.3 s, the chain waiting for them; the gold flash gone by then), the name / NEW! / note rising in, the
-- glossy pills (HatchLook.Pill) rising in and the small chips (HatchLook.Chip / FastChip), a landscape phone's x1 reveal
-- side by side (the pet left, the word, name, note and pills right: L.reveal1Side), the rays dimmed to 0.55 while the
-- text shows. (review round 1) No bowl: both 2D halves fly off at the burst and the pet stands on the plinth (its feet on
-- the disc's centre line, K.LOOK.PET_FOOT) on a soft contact shadow; the title fades over the rise; the crack word is
-- dressed like the reveal word (one HatchLook.Word label); the three optional images (HatchLook.IMAGES) are wired to the
-- rays, the sparks and every glow; SPIN AGAIN / DONE arm only once their rise is in place.
-- (kit-b U9-2b, finding 15) the chrome is the Signboard kit's, the motion unchanged: the strip a flat navy rail in its
-- wood frame (Outer), the cards stone blocks in mitred wood edges with the rarity's plate along the bottom (the landed
-- card the selected cream, the others the sunk well), the window a square gold frame with stepped pixel notches and no
-- glow; the rarity and crack words the title look's hard bands with one outline (no glow); Spin again the Shop's stone
-- Spin plank (look review: the coin and price inline), Done the stage's one green action (sentence case), the chips navy
-- blocks, NEW! / EVOLVED flat
-- tags. The stage's art (vignette, flash, halves, the rays, HatchFx's effects) carries attribute Art = "Hatch" (the kit B
-- walks skip it). (U9-2b look review 2, the owner's look bar of 2026-11-17) the art is pixel art too: the plinth the kit's
-- navy slab with the rarity on its lip (HatchLook.Plinth), the backlight a flat stepped light, the cloud ring's puffs
-- stepped pixel clouds that bob (no turn), the shock a square, the cracks and leaks square pixels; no spot cone, no
-- Secret aura; the pet's contact shadow two flat stepped rows; the reveal's name and note on a navy nameplate (the
-- pitch's "labels become signs", the rarity on its lip), a nail pixel in each corner of the rail's wood frame, a plus
-- sparkle blinking on NEW! (Rare and up). The stage runs no fractional UIScale: a PC lays out K.PC times its screen factor
-- (H.pcTier, Fit 1), every chrome block on whole px.
--
--   EggStage.Init()                        connects the RouletteResult listener (once)
--   EggStage.Show(result) -> bool          plays a RouletteResult (new shape with Pulls, or the old top-level shape); a
--                                          result that comes while a roll plays waits in the queue (DONE plays it)
--   EggStage.Request(rouletteId, currency, spins) -> bool   the only BuyRoulette sender: FIRE_GAP 0.3 s, the pending
--                                          flag, WAIT_TIMEOUT 7 s (then a toast); a failure answer is one toast
--   EggStage.IsPending() / IsShowing() / Phase() -> "Intro" | "Strip" | "Land" | "Rise" | "Crack" | "Burst" | "Reveal" | nil
--   EggStage.Skip()                        before the reveal: the reveal starts on the next frame (sounds stop)
--   EggStage.Back()                        Esc's one path (ShopController's Esc handler, Task 22): skip before the
--                                          reveal, DONE on it. EggStage has NO UserInputService handler of its own.
--   EggStage.Done()                        DONE on the reveal (the next queued result plays in place); a skip before it
--   EggStage.Close()                       closes from anyone else (MenuController.Close, Task 22); toasts the pulls not
--                                          shown yet
--   (review round 2) taps = the Dim, the Skip chip, SPIN AGAIN, DONE. Before the reveal a tap skips at once; on it, SPIN
--   AGAIN, DONE and a tap's close act only once armed: ARM_AFTER 0.8 s after the reveal appeared and ARM_QUIET 0.5 s after
--   the last tap (each tap restarts the wait, so a mash never buys a spin); the two buttons show disabled until then. The
--   roll's Skip chip and Fast hatch sit on the reveal's chip row (L.rollBar), never under SPIN AGAIN or DONE. Esc / B
--   (Back) stay DONE at once on the reveal (keys never land on a paid button); Done() and Skip() are the API (no wait).
--   EggStage.Timings(fast, spins) -> { Intro, Strip, Land, Rise, Crack, Burst, Stagger, LandGap, RevealAt }
--   EggStage.NoteText(pull, rarity, brief) -> the reveal's note (brief: an x3 column's, without the pet's name);
--   EggStage.Layout() -> "PC" | "Phone" | "Portrait"
--   EggStage.IsPrewarmed(petId) -> true once that pet's model was built for the reveal (warmed during the strip)
--   EggStage.Stats() -> { Instances, Tweens, Sparks, Effects, Heartbeats }  this module's GUI instances (a ViewportFrame
--                                          counts as one), playing tweens (its own and its HatchFx handles'), live sparks,
--                                          Lighting effects (the blur and the "Hatch" preset) and Heartbeats (one: the
--                                          phase runner also steps the spark pool)
--   signals Pending(rouletteId, currency, spins), Answered(result), Opened(), Closed(reason)
--   EggStage._Answer(result)               the RouletteResult listener's body (tests call it while MenuController's old
--                                          stage still listens to the remote, until Task 22)
--   EggStage._InjectPhaseError = "<Phase>" a test-only hook (nil by default): the phase runner raises an error when the
--                                          roll reaches that phase ("Reveal": inside the reveal's build, after its
--                                          columns); every teardown resets it. An exit before the reveal was fully built
--                                          (roll.RevealBuilt, set last) toasts the roll's pulls
--
-- Instances: NimbusHatch (DisplayOrder 25, IgnoreGuiInset, ResetOnSpawn false) > Stage > Dim (the tap-anywhere button),
-- Vignette, (Stars: the Secret backdrop), Content (the area under the top bar, UIScale "Fit") > Title,
-- Strips > Strip1..3 > Track (a non-scrolling ScrollingFrame: it clips) > Cell1..12, Streaks (High), Pointer; Hero (UIScale
-- "Punch") > Rays, CloudRing1..3 (> Puff1..8 > Row1..3, Shade; Swell, Bob), Backlight1..3 (> Glow<level><Mid|L|R>),
-- Pedestal1..3 (> Slab, Foot: HatchLook.Plinth),
-- Egg1..3 (> Cracks, Leaks), Halves1..3, CrackWord (a HatchLook.Word label: UIGradient "Bands" + UIStroke); Burst
-- (UIScale "Punch", following Hero's) > Shock, Sparks (the pool of 64);
-- Reveal > TextIn (the rise's NumberValue), Col1..3 > Banner (Word: L1..Ln, attribute Text; an x3 phone
-- column: one TextLabel), Plate (the nameplate), Pet (> Pop, Shadow > Row1..2, the PetViewport), Name, New (> Sparkle; beside the name; an x3 phone /
-- portrait column puts it on the pet frame's bottom-left corner), Note (a long one broken at its dots: H.fitNote),
-- EvolvedRibbon (review round 2: in the name row after NEW! when the name still fits, else PC the model's shoulder, a
-- phone's x3 / portrait the pet frame's top-right corner); BottomBar > Skip,
-- FastHatch (the chips), SpinAgain, Done (the pills), PillsIn; then Stage > Flash. (The Rays live in Hero, not Burst: a GUI frame's children cannot sit
-- between another frame's, and the rays belong behind the egg, the pedestal and the pet.) Strip cells are recycled (at
-- most 12 per strip): a cell re-skins its egg with EggArt.SetRarity when it wraps (Task 26: lean Medium eggs, Rim = false
-- and Budget = 9; the cell's stroke is its wood edge; only the landed cell's egg gets its VFX).
-- Attributes for tests: Strip<j>.Landed, Egg<j>.State (Rise / Crack / Burst / Open), Burst.Sparks (the last burst's count).
--
-- Never breaks the player (16.4): it writes nothing to the Camera or the Humanoid and plays on through a death or a
-- respawn; one teardown(reason) ends every exit ("Done" | "Error" | "Match" | "Close") and fires Closed(reason) last.
-- Gamepad B: "NimbusHatchBack" at ContextActionPriority High + 1, bound only while the stage shows, always Sink.
-- Plain Lua 5.1-compatible syntax only. Text goes through Theme roles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local Theme = require(Shared:WaitForChild("Theme"))
local PetCatalog = require(Shared:WaitForChild("PetCatalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StoreCatalog = require(Shared:WaitForChild("StoreCatalog"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon"))

local UIFolder = script.Parent
local ClientFolder = UIFolder.Parent
local EggArt = require(UIFolder:WaitForChild("EggArt"))
local Egg3D = require(UIFolder:WaitForChild("Egg3D"))
local HatchFx = require(UIFolder:WaitForChild("HatchFx"))
local HatchLook = require(UIFolder:WaitForChild("HatchLook"))
local GemIcon = require(UIFolder:WaitForChild("GemIcon"))
local CloudUI = require(UIFolder:WaitForChild("CloudUI"))
local NeonKit = require(UIFolder:WaitForChild("NeonKit"))
local PetBits = require(UIFolder:WaitForChild("PetBits"))
local State = require(ClientFolder:WaitForChild("State"))
local ClientSettings = require(ClientFolder:WaitForChild("ClientSettings"))

local LocalPlayer = Players.LocalPlayer
local DOT = "\194\183"

local EggStage = {}
EggStage.Pending = Util.Signal()
EggStage.Answered = Util.Signal()
EggStage.Opened = Util.Signal()
EggStage.Closed = Util.Signal()

local K = {
	GUI = "NimbusHatch",
	ORDER = 25,
	BACK_ACTION = "NimbusHatchBack",
	FIRE_GAP = 0.3, -- seconds between two BuyRoulette sends
	WAIT_TIMEOUT = 7, -- seconds to wait for a RouletteResult
	-- (review round 2) SPIN AGAIN, DONE and a tap's close arm ARM_AFTER after the reveal appeared AND ARM_QUIET after the
	-- last tap on the stage (each tap restarts the wait): a double tap or a mash on the Skip chip never spends a spin
	ARM_AFTER = 0.8,
	ARM_QUIET = 0.5,
	-- (held-calls I1) seconds the Put in team plank waits for the sync that shows the pet in the team; then (or at a "bad"
	-- Notify) the green plank comes back
	TEAM_WAIT = 3,
	-- (review round 3) SPIN AGAIN's row (label + coin + price + its two 6 px gaps) keeps this much of the button free (8 px a
	-- side, clear of the rounded gold border), else the price takes its short form from 1,000 up ("3K")
	AGAIN_SLACK = 16,
	NEXT_GAP = 0.15,
	STRIP_LEN = 40,
	WIN = 34,
	START_CELL = 4.5, -- the pointer starts over cell 5's centre (cell i spans i-1 .. i)
	CURVE = 2.8, -- the strip's ease (1 - (1 - t) ^ CURVE), today's
	TICKS_PER_S = 12,
	MAX_CELLS = 12,
	DIM = 0.45, -- the navy dim's final transparency (0.55 strong)
	VIGNETTE = 0.25, -- the vignette edges' final transparency
	NAVY = Color3.fromRGB(8, 12, 32),
	GOLD = Color3.fromRGB(242, 182, 68),
	WHITE = Color3.new(1, 1, 1),
	SECRET_TEXT = Color3.fromRGB(180, 150, 255), -- Secret's own colour is near black: the readable violet on navy
	SECRET_ID = (Config.Gems and Config.Gems.SecretRoulette and Config.Gems.SecretRoulette.Id) or "Secret",
	RESTRICTED_ATTR = "PaidRandomItemsRestricted",
	-- the owner's egg sounds (Config.Audio: each plays Config.Audio.Fallback while its id is 0)
	SOUND = { Tick = "EggStripTick", Land = "EggStripLand", Rise = "EggRise", Shake = "EggShake", Crack = "EggCrack", Burst = "EggBurst", Ring = "EggCloudRing" },
	-- the owner's picks page: EggRevealCommon is "Common to Rare", EggRevealLegend Legendary / Mythic
	REVEAL_SOUND = { Common = "EggRevealCommon", Uncommon = "EggRevealCommon", Rare = "EggRevealCommon", Epic = "EggRevealEpic", Legendary = "EggRevealLegend", Mythic = "EggRevealLegend", Secret = "EggRevealSecret" },
	LOUD_FROM = 5, -- Config.Rarities Order: Legendary and up play at Scale 1, the rest at 0.6
	QUIET = 0.6,
	-- (Task 27) the dressed cutscene (spec 16.4 "VFX and budget")
	SPARKS = { Common = 12, Uncommon = 16, Rare = 20, Epic = 28, Legendary = 40, Mythic = 48, Secret = 48 },
	CONFETTI = 24,
	STARS = 14,
	POOL = 64,
	PUSH = 1.06, -- the push-in: the hero egg's UIScale over the shakes (it grows on its foot, so it never meets the pedestal)
	SQUASH = 0.05, -- a shake squashes the egg this much (wider and lower, never taller)
	SHOCK = 1.7, -- the shock square's last size, in egg heights (U9-2b look review 2: round the egg, not a frame round the scene)
	RAYS = 2.4, -- the rays' diameter, in egg heights (on the reveal 2.2 pet sizes)
	RING = 1.6, -- the cloud ring's diameter, in egg heights (roll-look: its puffs on a circle round the egg, the mock's ring)
	SPOT = 520 / 380, -- the spot cone's width, in egg heights
	SHAKE_SPARKS = 4,
	SHAKE_SPARK = { Life = { 0.25, 0.4 }, Speed = { 90, 170 }, Px = { 4, 7 } },
	GOLD_IN = 0.25, -- the gold flash: from 0.8 (a kick on the burst frame) to 0.5 in 0.25 s, out to clear in 0.6 s (half
	GOLD_FROM = 0.8, -- strong at most: the reveal's banner and name read through it)
	GOLD_PEAK = 0.5,
	GOLD_OUT = 0.6,
	WHITE_FLASH = { 0.4, 0.12 }, -- the micro-flash: transparency 0.4 (0.6 strong) for 0.12 s
	TAIL = 0.25, -- Skip's burst tail over the reveal's start
	PED = {
		StoneTop = Color3.fromRGB(214, 222, 240), StoneFoot = Color3.fromRGB(112, 124, 160), Top = Color3.fromRGB(241, 245, 255),
		Gold = Color3.fromRGB(242, 193, 78), Puff = Color3.fromRGB(227, 236, 251),
	},
	SPOT_COLOR = Color3.fromRGB(255, 246, 222),
	AURA = Color3.fromRGB(150, 110, 255),
	-- the shop's window rule (spec 5.4) decides Phone vs PC
	RECT = { RECT = { H0 = 390, W0 = 820, Y0 = 330, H1 = 1080, W1 = 1660, Y1 = 900 }, MARGIN = 12, PHONE_W = 900, SHORT = 560, PC_MIN_H = 600, PC_MAX_W = 0.87 },
	TEXT = {
		Match = "The shop is closed during a match.",
		-- (review round 1) a BuyRoulette that left the client is almost always charged: never ask for a retry
		NoAnswer = "Still waiting for the roulette. Your spin will hatch as soon as it arrives.",
		Failed = "The spin failed.",
		Fallback = "A new pet joined your collection!",
		Policy = "Gem roulettes are not available on this account right now.",
		TokenPolicy = "Token spins are not available on this account right now.", -- (lobby-shop 16.12)
		Hatched = "You hatched: ",
	},
}
-- design px per layout (spec 5.5 / 16.4); the middle (strip cells, crack eggs, reveal pets) shrinks to 0.6, text never
K.PC = {
	TitleY = 34, TitleH = 60, TitleSize = 52, Side = 40,
	Strip1 = { H = 296, CellW = 230, CellH = 250, Step = 246, Egg = 160, Word = 18 },
	Strip3 = { H = 230, CellW = 190, CellH = 210, Step = 206, Egg = 130, Word = 20 },
	Crack1 = { Egg = 380, Word = 80 }, Crack3 = { Egg = 220, Word = 80 }, Col3 = 520,
	R1 = { BannerY = 20, BannerH = 104, Word = 84, BannerMin = 320, BannerPad = 80, Gap = 8, BarGap = 32, Pet = 420, PetMin = 252, Ped = 90 / 420, NameGap = 16, NameH = 60, Name = 54, NoteGap = 4, NoteH = 32, Note = 24, NewW = 120, NewH = 44, New = 26 },
	R3 = { BannerH = 70, Word = 56, BannerMin = 200, BannerPad = 60, Gap = 12, Pet = 300, PetMin = 180, PedW = 0.8, PedH = 0.18, NameGap = 12, NameH = 44, Name = 36, NoteGap = 4, NoteH = 52, Note = 20, NewW = 96, NewH = 36, New = 22 },
	-- (roll-look, spec 16.15 "Sizes") the glossy pills 56 tall (44.8 real px at the PC factor's floor of 0.8, 1280x720 /
	-- 1366x768); the chips draw 36 px pills in tap boxes 56 tall for the same reason (the readability rule's 44 real px:
	-- a 44 design px box is 35 px at the floor); { pref, min, height } in design px
	Bar = { Gap = 16, Text = 22, ChipText = 18, Skip = { 260, 200, 56 }, SkipReveal = { 260, 200, 56 }, Fast = { 200, 170, 56 }, Again = { 380, 300, 56 }, Done = { 220, 180, 56 }, Coin = 30, FastText = 18 },
}
K.PHONE = {
	-- (U9-2b look review 2) R3.RowPet 150 (was 110, under a 150 px RowMax row); R1.PetPortrait: a portrait x1's pet (at most
	-- the screen less PortraitSide), the word PortraitGap above it, the four one centred group
	TitleY = 6, TitleH = 28, TitleSize = 28, Side = 10,
	Strip1 = { H = 170, CellW = 130, CellH = 160, Step = 138, Egg = 104, Word = 15 },
	Strip3 = { H = 74, CellW = 76, CellH = 66, Step = 80, Egg = 48 },
	Crack1 = { Egg = 200, Word = 40 }, Crack3 = { Egg = 96, Word = 40 }, Col3 = 260,
	R1 = { BannerY = 2, BannerH = 44, Word = 40, BannerMin = 160, BannerPad = 40, Gap = 2, Pet = 170, PetMin = 110, Lip = true, NameGap = 2, NameH = 30, Name = 26, NoteGap = 2, NoteH = 20, NoteH2 = 36, Note = 15, NewW = 70, NewH = 26, New = 15, PetPortrait = 300, PortraitSide = 90, PortraitGap = 12 },
	R3 = { BannerH = 28, Word = 22, BannerMin = 120, BannerPad = 24, Gap = 2, Pet = 130, PetMin = 78, Lip = true, NameGap = 2, NameH = 22, Name = 18, NoteGap = 2, NoteH = 36, Note = 15, NewW = 56, NewH = 22, New = 15, RowPet = 150 },
	-- (roll-look) pills 46 tall, chips 44 px boxes drawing 32 px pills; Again3 = SPIN AGAIN x3 (its longer label beside the
	-- price chip, measured with the real fonts)
	Bar = { Gap = 8, Text = 16, ChipText = 15, Skip = { 150, 120, 44 }, SkipReveal = { 150, 120, 44 }, Fast = { 150, 135, 44 }, Again = { 208, 180, 46 }, Again3 = { 250, 226, 46 }, Done = { 118, 100, 46 }, Coin = 20, FastText = 15 },
	-- (roll-look, spec 16.15 "Phone x1 landscape reveal", the pitch's phoneA) side by side: the pet in the left PetCol of
	-- the width, the right column from the top: the word row (the 44 px band, letters at Word, Min WordMin), the name row
	-- (+ NEW!), the note (two lines), the two pills; the chips stay on the bottom row
	R1Side = { PetCol = 0.46, Pet = 170, PetMin = 110, WordRow = 48, BannerH = 44, BannerPad = 24, Word = 44, WordMin = 40, Gap = 14, NameH = 30, Name = 26, NoteGap = 4, NoteH = 36, Note = 15, PillGap = 20, NewW = 70, NewH = 26, New = 15 },
}
-- (U9-2b look review 2: whole px on every PC) the stage never runs a fractional UIScale: Fit stays 1 and a PC screen
-- other than 1080 tall lays out K.PC times its screen factor f (Theme.ScreenFactor, 0.8 .. 1.25), every px number
-- rounded (shares under 1.5 kept): the 0.8 stage of 1280x720 drawn in device px. The kit's pixel tier (lay.Kit) is the
-- unit round(3 x f): 2 px below f 0.8333 ("Phone": edges 2, lips 4, the notch 2, the 20 px coin), else 3 ("PC")
K.TIERS = {}
-- a phone's reveal lip: W x the pet wide, H px tall, its top on the pet's feet line (H.feet; U9-2b look review 2: was a
-- fixed 8 px up from the frame's bottom, under the feet only at a 200 px pet: a 300 px portrait pet floated 10 px over it)
K.LIP = { W = 0.7, H = 12 }
-- the crack's shakes as { from, to (shares of Crack), degrees }: two, one on Fast hatch
K.SHAKE = { { 0.12, 0.4, 6 }, { 0.55, 0.88, 10 } }
K.SHAKE_FAST = { { 0.25, 0.75, 10 } }
-- (egg-3d, spec 16.14) the 3D hero egg: its start angle (degrees: a three-quarter look that turns towards the front), a
-- slow turn (seconds a turn) over the rise, settling over this share of the crack; a shake's dip (studs at full squash);
-- the egg layers that turn with its rock on screen
K.EGG3D = { Turn = -28, Spin = 9, Settle = 0.3, Dip = 0.06, Turns = { "Cracks", "Leaks" } }
-- (roll-look, spec 16.15 "Roll look A+B") the dressed strip (client/UI/HatchLook builds the pieces): B's colour tell (Rare
-- and up: the window turns the coming colour Before s ahead of the land, in Tween s; Fast hatch in brackets), the
-- overshoot (Px x the strip's scale past the winner at the end of the ease, then the Back Out spring over Land), the
-- track's colours, the card and window sizes per layout (design px at the 1080p strip; x3 and a shrunk strip scale them).
-- (kit-b U9-2b) the track is the kit's navy rail (Rail) in its wood frame (Outer, Rim px), square; a card's Edge is its
-- wood edge, its Plate the rarity band along its bottom. (look review) an x3's three rails share their beams (a shelf:
-- Rim px of wood between two rails, PC and phone alike); the strips keep Clear px of sky under the title (Top) and above
-- the chips (Bottom), the wood frame included; Notch is the window's notch pixel unit (the kit's pixel pair,
-- SignKit.Sizes.Pixel Glyph / 9: 3 px on PC, 2 on a phone)
K.LOOK = {
	TELL = { Before = 0.7, Fast = 0.25, Tween = 0.25, TweenFast = 0.1 },
	OVERSHOOT = { Px = 18, Fast = 8 },
	TRACK = { Rail = Theme.Sign.Navy, Outer = Theme.Sign.Wood, Rim = 4, Clear = { PC = { Top = 12, Bottom = 20 }, Phone = { Top = 8, Bottom = 12 } } },
	PC = { Card = { Edge = 3, Plate = 30, Notch = 3, Win = 4, Pad = 8 } },
	PHONE = { Card = { Edge = 2, Plate = 22, Notch = 2, Win = 3, Pad = 6 } },
	-- (Task 2) Gemini's shake tweak (Rare and up, at the first shake: the plinth, the cloud ring and the rays to the rarity
	-- colour in Tween s, Fast hatch in Fast s; the rays rest at GroupTransparency Rays); the burst's punch (Stage's UIScale
	-- to Scale in Up s, back in Down s; squeezed into a Fast hatch's shorter burst); the plinth's pop over the rise (From ->
	-- 1, Back Out); below Rare the plinth takes its colour at the burst in BurstTint s; the sparks a phone's burst keeps
	TWEAK = { Tween = 0.25, Fast = 0.1, Rays = 0.75 },
	PUNCH = { Scale = 1.05, Up = 0.08, Down = 0.25 },
	PLINTH_IN = { From = 0.6 },
	BURST_TINT = 0.15,
	PHONE_SPARKS = 16,
	-- (Task 3) B's silhouette (the best pull from Config.Rarities Order From: its pet black until Hold, white in Fill; the
	-- reveal's chain waits for it); the chain (seconds from the silhouette's end: the letters Letter apart, the name / NEW! /
	-- note rising TextRise px from Text in TextIn, NEW!'s pop to NewPeak at New in NewIn then NewOut, the pills rising
	-- PillsRise px (less where the screen's edge is nearer) from Pills in PillsIn); the rays' rest while the text shows
	SIL = { Hold = 0.3, Fill = 0.15, From = 5 },
	CHAIN = { Letter = 0.05, Text = 0.2, TextRise = 16, TextIn = 0.25, New = 0.4, NewPeak = 1.3, NewIn = 0.15, NewOut = 0.12, Pills = 0.4, PillsRise = 20, PillsIn = 0.3 },
	RAYS_TEXT = 0.55,
	-- (review round 1) no bowl: the pet stands on the plinth. CloudUI.PetViewport frames the model at 1 / 1.2 of its frame,
	-- centred, so its feet sit about PET_FOOT down the frame: a PC reveal lowers the pet frame until that line is the
	-- plinth's centre line (the box's top); a soft contact Shadow (W x H of the frame, black at A, faded at its ends) sits
	-- on it inside the pet frame, so it pops with the pet
	PET_FOOT = 0.9,
	PET_SHADOW = { W = 0.5, A = 0.45 },
	-- (review round 1) the machine's title fades out over this share of the rise (the mock's title leaves as the egg rises:
	-- no second headline over the crack word on a landscape phone)
	TITLE_OUT = 0.6,
	-- (review round 1) B's silhouette wants a clean frame: for a roll that silhouettes, the gold flash peaks (from GOLD_FROM to
	-- GOLD_PEAK) as early as the time left allows and is gone in GOLD_OUT_SIL (Quad Out) by the reveal (the pitch mock's
	-- flash ends 0.1 s before its pet pops); rolls without a silhouette keep 16.4's 0.25 / 0.6
	GOLD_OUT_SIL = 0.15,
	CHEVRONS = "\226\128\186\226\128\186",
	-- (kit-b U9-2b review) the evolved tag's words per stage: the full form, then the short one (TeamFaces' "EVO II") for
	-- a tag held to a small pet frame's corner
	EVOLVED = { { "EVOLVED", "EVO" }, { "EVOLVED II", "EVO II" } },
}
EggStage.Metrics = K

-- S: the stage. Roll = the roll playing (or nil); Queue = results waiting for DONE; Lay = the layout of this screen
local S = {
	Gui = nil, Stage = nil, Content = nil, Fit = nil, Dim = nil, Flash = nil, Vignette = nil, Punch = nil,
	Roll = nil, Queue = {}, Lay = nil, Conns = {}, Beat = nil, Bound = false, Inited = false,
	Pending = false, PendToken = 0, PendFrom = nil, LastFire = -10, LastTap = -10,
	Warm = {}, Warned = {}, Menu = nil, Sfx = nil, Builder = nil, GQ = nil, Stars = nil, Dimmed = false,
}
-- the tweens of the phases (cancelled at the reveal) and of the overlay (the flash, the shock, the rays: they play on
-- over the reveal's start); both weak-keyed, both counted by Stats and cancelled by every teardown
S.Tweens = setmetatable({}, { __mode = "k" })
S.Overlay = setmetatable({}, { __mode = "k" })
EggStage._S = S
EggStage._InjectPhaseError = nil

local H = {} -- helpers
local L = {} -- layout
local B = {} -- builders
local R = {} -- the phase runner

----------------------------------------------------------------------
-- small helpers
----------------------------------------------------------------------
function H.warnOnce(key, err)
	local k = tostring(key) .. tostring(err)
	if not S.Warned[k] then
		S.Warned[k] = true
		warn("[EggStage] " .. tostring(key) .. ": " .. tostring(err))
	end
end

function H.safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		H.warnOnce(key, err)
	end
	return ok
end

function H.lazy(field, folder, name)
	if S[field] == nil then
		S[field] = false
		local module = folder and folder:FindFirstChild(name)
		if module and module:IsA("ModuleScript") then
			local ok, mod = pcall(require, module)
			if ok and type(mod) == "table" then
				S[field] = mod
			end
		end
	end
	return S[field] or nil
end

function H.menu()
	return H.lazy("Menu", ClientFolder:FindFirstChild("Controllers"), "MenuController")
end

-- (held-calls I1) the Pets window's two pure helpers (TeamOffer, BaseName), loaded on first use: never a top-level require
function H.pets()
	return H.lazy("PetsCtl", ClientFolder:FindFirstChild("Controllers"), "PetsController")
end

function H.toast(text)
	local mc = H.menu()
	if mc and type(mc.Hint) == "function" then
		pcall(mc.Hint, text, "info")
	end
end

-- one sound of the roll: an egg key without an id yet plays Config.Audio.Fallback[key] in its place (or nothing); the
-- Sound is remembered so a skip (and an exit before the reveal) can stop it
function H.sfx(name, scale)
	local sf = H.lazy("Sfx", ClientFolder, "SoundFx")
	if not sf or type(sf.Play) ~= "function" then
		return nil
	end
	local fallback = type(Config.Audio) == "table" and type(Config.Audio.Fallback) == "table" and Config.Audio.Fallback or {}
	if fallback[name] ~= nil then
		local okId, id = pcall(sf.Id, "Sfx", name)
		if not (okId and id) then
			name = fallback[name]
			if not name then
				return nil
			end
		end
	end
	local ok, snd = pcall(sf.Play, name, { Scale = scale })
	if ok and typeof(snd) == "Instance" then
		if S.Roll then
			S.Roll.Sounds[snd] = true
		end
		return snd
	end
	return nil
end

function H.stopSounds(roll)
	for snd in pairs(roll and roll.Sounds or {}) do
		pcall(function()
			snd:Stop()
		end)
	end
	if roll then
		roll.Sounds = {}
	end
end

-- High graphics (GraphicsQuality has Low and High): the blur, the tint, the turning rays and ring, the speed streaks
function H.high()
	local gq = H.lazy("GQ", ClientFolder, "GraphicsQuality")
	if not gq or type(gq.Effective) ~= "function" then
		return true
	end
	local ok, mode = pcall(gq.Effective)
	return not ok or mode ~= "Low"
end

function H.order(rarity)
	for _, r in ipairs(Config.Rarities or {}) do
		if r.Id == rarity then
			return r.Order or 1
		end
	end
	return 1
end

function H.scaleFor(rarity)
	return H.order(rarity) >= K.LOUD_FROM and 1 or K.QUIET
end

function H.color(rarity)
	if rarity == "Secret" then
		return K.SECRET_TEXT
	end
	for _, r in ipairs(Config.Rarities or {}) do
		if r.Id == rarity then
			return r.Color
		end
	end
	return K.WHITE
end

function H.inMatch()
	return LocalPlayer ~= nil and LocalPlayer:GetAttribute(Config.Attr.InMatch) == true
end

function H.roulette(id)
	if type(id) ~= "string" then
		return nil
	end
	for _, r in ipairs(Config.Roulettes or {}) do
		if r.Id == id then
			return r
		end
	end
	local s = Config.Gems and Config.Gems.SecretRoulette
	if s and s.Id == id then
		return s
	end
	return nil
end

-- the price of one spin in that currency (Config; the server checks it again)
function H.price(roulette, currency)
	if not roulette then
		return 0
	end
	if currency == "Gems" then
		local prices = Config.Gems and Config.Gems.RouletteGemPrices or {}
		return math.floor(tonumber(prices[roulette.Id]) or tonumber(roulette.GemPrice) or 0)
	end
	return math.floor(tonumber(roulette.Price) or 0)
end

function H.balance(currency)
	local fn = currency == "Gems" and State.Gems or State.Tokens
	local ok, n = pcall(fn)
	return (ok and type(n) == "number") and n or 0
end

function H.gemsOpen()
	return LocalPlayer ~= nil and LocalPlayer:GetAttribute(K.RESTRICTED_ATTR) == false
end

-- May a spin paid with `currency` be asked for this account? Gems: only once PolicyService said "allowed" (main's
-- lock). Tokens: the same answer while the Store is on (lobby-shop 16.12); while the Store is off (release step 1, the
-- owner's pick 2026-11-23: nothing sells Tokens) always, as on main. The server decides the same way (PetService).
function H.spinOpen(currency)
	if currency ~= "Gems" and not StoreCatalog.Enabled() then
		return true
	end
	return H.gemsOpen()
end

function H.remote(name)
	local ok, remote = pcall(Remotes.Get, name)
	return ok and remote or nil
end

-- the text's width (TextService: the role's Enum font, measured 1:1: for a FontFace role not the face it draws, see
-- H.wideW / H.drawnW). K.MEASURE(text, size, font) replaces it when set: tools/dump_gui.lua's renders pass the renderer's
-- font metrics (the mock's GetTextSize is a flat 0.5 em per character)
function H.textW(text, size, role)
	local font = Theme.Fonts[role] or Theme.Fonts.Body
	local ok, v = pcall(function()
		if type(K.MEASURE) == "function" then
			return Vector2.new(K.MEASURE(text, size, font), size)
		end
		return Theme.Measure(text, font, size, 100000)
	end)
	if ok and typeof(v) == "Vector2" and v.X > 0 then
		return v.X
	end
	return #tostring(text) * size * 0.6
end

-- (held-calls I1) H.textW widened by the role's Theme.MeasureSpare (a Nunito-faced Body / Label draws about 6 % wider
-- than its Enum font measures): the width a new box of words needs. (Fable gate 2 round 1) H.textW itself is NOT
-- spared: it passes the role's Enum font, which Theme.Measure measures 1:1 (Builder Sans Bold for Body), while the label
-- draws Nunito ExtraBold, 0.99 to 1.19 x as wide (its digits are tabular). A box sized from a measure can hold the words;
-- words placed from one (aligned to a measured end) can collide: H.drawnW places them
function H.wideW(text, size, role)
	return H.textW(text, size, role) * ((Theme.MeasureSpare and Theme.MeasureSpare[role]) or 1)
end

-- (Fable gate 2 round 1) the product of the UIScales on `obj` and above it, up to its ScreenGui (TextBounds is screen px)
function H.scaleAbove(obj)
	local s, cur = 1, obj
	while cur and not cur:IsA("LayerCollector") do
		local ui = cur:IsA("GuiObject") and cur:FindFirstChildOfClass("UIScale") or nil
		if ui and ui.Scale > 0 then
			s = s * ui.Scale
		end
		cur = cur.Parent
	end
	return s
end

-- (Fable gate 2 round 1, the live-measure finding) a label's DRAWN width for the text it holds now, in its own px: the
-- engine's TextBounds (the face it really draws), back through every UIScale above it. While that reads 0 (a face still
-- loading, a label not laid out yet) the role's spared measure of the text with its digits as zeros (Nunito's digits are
-- tabular, 0.64 em; Builder Sans's "1" is 0.41 em), close to the drawn words; the caller places the words again when
-- TextBounds arrives (H.drawnChanged)
function H.drawnW(label, size, role)
	local ok, b = pcall(function()
		return label.TextBounds.X
	end)
	if ok and type(b) == "number" and b > 0 then
		return b / H.scaleAbove(label)
	end
	return H.wideW((tostring(label.Text):gsub("%d", "0")), size, role)
end

function H.tween(inst, seconds, goals, style, direction, overlay)
	if not inst or not inst.Parent then
		return nil
	end
	local info = TweenInfo.new(math.max(0.01, seconds), style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local tw = TweenService:Create(inst, info, goals)
	if overlay then
		S.Overlay[tw] = true
	else
		S.Tweens[tw] = true
	end
	tw:Play()
	return tw
end

-- the phases' tweens; with all = true the overlay's too (a resize, an exit)
function H.cancelTweens(all)
	for _, set in ipairs(all and { S.Tweens, S.Overlay } or { S.Tweens }) do
		for tw in pairs(set) do
			pcall(function()
				tw:Cancel()
			end)
			set[tw] = nil
		end
	end
end

function H.frame(parent, name, props)
	props = props or {}
	props.Name = name
	props.BorderSizePixel = 0
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	props.Parent = parent
	return Util.Create("Frame", props)
end

function H.label(parent, name, text, role, size, props)
	local l = Theme.Label(text, role, { Size = size, Stroke = 0.2, Outline = 2 })
	l.Name = name
	for k, v in pairs(props or {}) do
		l[k] = v
	end
	l.Parent = parent
	return l
end

function H.corner(parent, r)
	return Util.Create("UICorner", { CornerRadius = (r and r < 1) and UDim.new(r, 0) or UDim.new(0, r or 12), Parent = parent })
end

function H.stroke(parent, color, thickness)
	return Util.Create("UIStroke", { Color = color, Thickness = thickness or 3, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
end

function H.place(o, x, y, w, h)
	if o then
		o.Position = UDim2.fromOffset(x, y)
		if w then
			o.Size = UDim2.fromOffset(math.max(0, w), math.max(0, h))
		end
	end
end

-- (look review: whole px) a piece of the chrome (a kit block, a tag, a text row) on whole px: its corner floored, its
-- size rounded up (a tag never gets narrower than its words). The art and anything tweened keep H.place
function H.placeWhole(o, x, y, w, h)
	H.place(o, math.floor(x + 1e-6), math.floor(y + 1e-6), w and math.ceil(w - 1e-6), h and math.ceil(h - 1e-6))
end

-- (Task 26) EggArt.Resize: the size, the outline and every painted stroke (ring dots, swirls, the VFX rings) follow
function H.sizeEgg(egg, size)
	EggArt.Resize(egg, size)
end

function H.insets()
	local top, bottom = 58, 0
	pcall(function()
		local tl, br = GuiService:GetGuiInset()
		top, bottom = tl.Y, br.Y
	end)
	return top, bottom
end

function H.viewport()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize
	if v and v.X > 2 and v.Y > 2 then
		return v.X, v.Y
	end
	return 1280, 720
end

----------------------------------------------------------------------
-- public pure parts
----------------------------------------------------------------------
function EggStage.Timings(fast, spins)
	local t
	if fast then
		t = { Intro = 0.15, Strip = 0.8, Land = 0.12, Rise = 0.2, Crack = 0.4, Burst = 0.25 }
	else
		t = { Intro = 0.35, Strip = 3.0, Land = 0.35, Rise = 0.5, Crack = 1.2, Burst = 0.35 }
	end
	t.Stagger, t.LandGap = 0, 0
	local n = 1
	if (tonumber(spins) or 1) > 1 then
		n = 3
		t.Crack = fast and 0.4 or 0.9
		t.Stagger = fast and 0.25 or 0.6
		t.LandGap = fast and 0.12 or 0.25
	end
	t.RevealAt = t.Intro + t.Strip + (n - 1) * t.LandGap + t.Land + t.Rise + (n - 1) * t.Stagger + t.Crack + t.Burst
	return t
end

-- (held-calls I8) a copy's number: the server's Count (the pet's copies after the spin), else the owned count; at least 1
function H.copyCount(pull)
	local count = tonumber(pull.Count)
	if not count then
		local ok, n = pcall(State.OwnedCount, pull.Key or pull.PetId)
		count = (ok and type(n) == "number") and n or 1
	end
	return math.max(1, math.floor(count))
end

-- (held-calls I8) an x1 copy's nameplate shows the GARDEN HELPER tag: not new, not a stack-full substitute, two or more
-- copies (the plan's call: every such copy, no Golden pips); an x3 column keeps the short note alone
function H.helperTag(pull, n)
	return n == 1 and pull.IsNew ~= true and pull.Substitute == nil and H.copyCount(pull) >= 2
end

-- (held-calls I8, Gemini's version) a copy's tail is its copy number, "copy 2" ("1 of 3 Epic pets · copy 2"; "Copy 2"
-- without a pool size): the pet's name sits right above it, and an x1 copy's nameplate adds the GARDEN HELPER tag that
-- says what the copy is for (B.cols). brief (an x3 column) keeps its argument; the short form is the same there now
function EggStage.NoteText(pull, rarity, brief)
	pull = type(pull) == "table" and pull or {}
	local def = type(pull.PetId) == "string" and PetCatalog.Get(pull.PetId) or nil
	rarity = rarity or (def and def.Rarity) or "?"
	local text
	local sub = type(pull.Substitute) == "table" and tonumber(pull.Substitute.Tokens) or nil
	if sub then
		text = "Stack full: +" .. Util.Commas(sub) .. " Tokens instead"
	else
		local tail
		if pull.IsNew == true then
			tail = "added to your pets"
		else
			tail = "copy " .. H.copyCount(pull)
		end
		local n = tonumber(pull.PoolSize)
		if n and n >= 1 then
			text = "1 of " .. math.floor(n) .. " " .. rarity .. (n == 1 and " pet " or " pets ") .. DOT .. " " .. tail
		else
			text = tail:sub(1, 1):upper() .. tail:sub(2)
		end
	end
	if pull.Pity == true then
		text = text .. " " .. DOT .. " guaranteed"
	end
	return text
end

function EggStage.Layout()
	local w, h = H.viewport()
	local top = H.insets()
	local ok, rect = pcall(NeonKit.BigRect, K.RECT, { Width = w, Height = h, Inset = top })
	if h > w then
		return "Portrait"
	end
	if ok and type(rect) == "table" and rect.mode == "Phone" then
		return "Phone"
	end
	return "PC"
end

----------------------------------------------------------------------
-- the roll (a normalized result)
----------------------------------------------------------------------
function H.stripRarities(strip, rarity)
	if type(strip) ~= "table" or #strip < K.WIN then
		return nil
	end
	local out = {}
	for i = 1, K.STRIP_LEN do
		local def = type(strip[i]) == "string" and PetCatalog.Get(strip[i]) or nil
		out[i] = (def and EggArt.Glow(def.Rarity) ~= nil and def.Rarity) or false
	end
	out[K.WIN] = rarity
	return out
end

function R.schedule(roll)
	local T = roll.T
	local n = roll.N
	local s = { IntroEnd = T.Intro, Land = {} }
	local t = T.Intro
	if roll.HasStrip then
		for j = 1, n do
			s.Land[j] = T.Intro + T.Strip + (j - 1) * T.LandGap
		end
		s.StripEnd = s.Land[n]
		s.LandEnd = s.StripEnd + T.Land
		t = s.LandEnd
	else
		s.StripEnd, s.LandEnd = t, t
	end
	s.RiseEnd = t + T.Rise
	s.CrackAt, s.BurstAt, s.OpenAt = {}, {}, {}
	for j = 1, n do
		s.CrackAt[j] = s.RiseEnd + (j - 1) * T.Stagger
		s.BurstAt[j] = s.CrackAt[j] + T.Crack
		s.OpenAt[j] = s.BurstAt[j] + T.Burst
	end
	s.RevealAt = s.OpenAt[n]
	return s
end

function H.makeRoll(result)
	if type(result) ~= "table" or result.Ok == false then
		return nil
	end
	local src = (type(result.Pulls) == "table" and #result.Pulls > 0) and result.Pulls or { result }
	local roulette = H.roulette(result.RouletteId)
	local pulls = {}
	for i = 1, math.min(3, #src) do
		local p = src[i]
		local def = type(p) == "table" and type(p.PetId) == "string" and PetCatalog.Get(p.PetId) or nil
		if def then
			local rarity = EggArt.Metrics.GLOW[def.Rarity] and def.Rarity or "Common"
			local pull = {
				Def = def, PetId = def.Id, Key = (type(p.Key) == "string" and p.Key ~= "") and p.Key or def.Id, Rarity = rarity,
				IsNew = p.IsNew == true, Count = tonumber(p.Count), PoolSize = tonumber(p.PoolSize),
				Pity = (p.Pity == true) or nil, Substitute = type(p.Substitute) == "table" and p.Substitute or nil,
			}
			if not pull.PoolSize and roulette then
				local n = #PetCatalog.RarityPool(roulette.Id, rarity)
				pull.PoolSize = n > 0 and n or nil
			end
			pull.Rarities = H.stripRarities(p.Strip, rarity)
			pulls[#pulls + 1] = pull
		end
	end
	if #pulls == 0 then
		return nil
	end
	local hasStrip = true
	local best = 1
	for j, p in ipairs(pulls) do
		if not p.Rarities then
			hasStrip = false
		end
		if H.order(p.Rarity) > H.order(pulls[best].Rarity) then
			best = j
		end
	end
	local currency = (result.Currency == "Gems") and "Gems" or "Tokens"
	if roulette and roulette.Id == K.SECRET_ID then
		currency = "Gems"
	end
	local fast = ClientSettings.Get("FastHatch") == true
	local roll = {
		Result = result, Pulls = pulls, N = #pulls, Roulette = roulette, Currency = currency, HasStrip = hasStrip, Fast = fast, Best = best,
		T = EggStage.Timings(fast, #pulls > 1 and 3 or 1), Strips = {}, Eggs = {}, Cols = {}, Views = {}, UI = {}, Phase = "Intro",
		Sounds = {}, Hi = H.high(), Tweaked = {},
	}
	roll.Sched = R.schedule(roll)
	return roll
end

-- (held-calls I1, pick A) the reveal's "Put in team" offer, read as the roll starts (the server syncs the profile before
-- it answers, so the pet is owned by then): PetsController.TeamOffer of each pull that was granted (a stack-full
-- substitute gave nothing), the strongest one an x3 offers ("Put best in team"). Line: an x1 shows the compare line on its
-- sign (an x3's columns do not). -> nil | the TeamOffer + { Key, Pull (its index), Line }
function H.offer(roll)
	local pets = H.pets()
	if not (pets and type(pets.TeamOffer) == "function") then
		return nil
	end
	local best = nil
	for j, pull in ipairs(roll.Pulls) do
		if pull.Substitute == nil then
			local ok, o = pcall(pets.TeamOffer, pull.Key)
			if ok and type(o) == "table" and type(o.Keys) == "table" and (best == nil or (tonumber(o.Power) or 0) > (tonumber(best.Power) or 0)) then
				o.Key, o.Pull = pull.Key, j
				best = o
			end
		end
	end
	if best then
		best.Line = roll.N == 1
	end
	return best
end

----------------------------------------------------------------------
-- layout (design px in Content's own space; Content = the screen under the top bar at the UIScale "Fit")
----------------------------------------------------------------------
-- the bottom bar: { H, Items = { [name] = { x, y, w, h } } } for the roll (Skip, Fast hatch) or the reveal
-- (held-calls I1) team = L.teamSpec's { Spec = Put in team's { pref, min, height }, Icon = Spin again's coin-and-price form,
-- Short = a short landscape phone } or nil: the reveal's third plank sits between SPIN AGAIN and DONE (the anchored PC row,
-- a packed row); a short landscape phone that cannot hold the five with Spin again's words takes two rows, the planks over
-- the chips, and only a top row that cannot hold the words either shows Spin again's coin and price alone (out.AgainIcon;
-- fix round 1: before, the one-row coin-and-price form came first); a portrait bar puts it on its own row above SPIN AGAIN
-- / DONE, as wide as that row
function L.bar(cw, P, portrait, reveal, hasAgain, x3, team)
	local spec = P.Bar
	local gap = spec.Gap
	local avail = cw - 24
	local again = (x3 and spec.Again3) or spec.Again
	team = reveal and team or nil
	local items
	if reveal then
		items = { { "Skip", spec.SkipReveal } }
		if hasAgain then
			items[#items + 1] = { "SpinAgain", again }
		end
		if team then
			items[#items + 1] = { "PutTeam", team.Spec }
		end
		items[#items + 1] = { "Done", spec.Done }
		items[#items + 1] = { "FastHatch", spec.Fast }
	else
		items = { { "Skip", spec.Skip }, { "FastHatch", spec.Fast } }
	end
	local out = { Items = {} }
	local function sum(list, k)
		local s = 0
		for _, it in ipairs(list) do
			s = s + it[2][k]
		end
		return s + gap * (#list - 1)
	end
	local function rowH(list)
		local h = 0
		for _, it in ipairs(list) do
			h = math.max(h, it[2][3])
		end
		return h
	end
	-- one row: widths between min and pref, packed and centred from x0
	local function packRow(list, y, h)
		local pref, least = sum(list, 1), sum(list, 2)
		local k = 1
		if pref > avail then
			k = (pref == least) and 0 or math.max(0, (avail - least) / (pref - least))
		end
		local total = 0
		local widths = {}
		for i, it in ipairs(list) do
			widths[i] = it[2][2] + (it[2][1] - it[2][2]) * k
			total = total + widths[i]
		end
		total = total + gap * (#list - 1)
		local x = (cw - total) / 2
		for i, it in ipairs(list) do
			out.Items[it[1]] = { x = x, y = y + (h - it[2][3]) / 2, w = widths[i], h = it[2][3] }
			x = x + widths[i] + gap
		end
	end
	local h = rowH(items)
	if sum(items, 1) <= avail then
		-- the anchored row: the roll's Skip centred, the reveal's SPIN AGAIN + DONE centred; Skip left, Fast hatch right
		local fast = spec.Fast[1]
		local fastX = cw - 12 - fast
		local okAnchored
		if reveal then
			local mainW = (hasAgain and (again[1] + gap) or 0) + (team and (team.Spec[1] + gap) or 0) + spec.Done[1]
			local mainX = (cw - mainW) / 2
			okAnchored = 12 + spec.SkipReveal[1] + gap <= mainX and mainX + mainW + gap <= fastX
			if okAnchored then
				out.Items.Skip = { x = 12, y = (h - spec.SkipReveal[3]) / 2, w = spec.SkipReveal[1], h = spec.SkipReveal[3] }
				local x = mainX
				if hasAgain then
					out.Items.SpinAgain = { x = x, y = (h - again[3]) / 2, w = again[1], h = again[3] }
					x = x + again[1] + gap
				end
				if team then
					local t = team.Spec
					out.Items.PutTeam = { x = x, y = (h - t[3]) / 2, w = t[1], h = t[3] }
					x = x + t[1] + gap
				end
				out.Items.Done = { x = x, y = (h - spec.Done[3]) / 2, w = spec.Done[1], h = spec.Done[3] }
			end
		else
			local skipX = (cw - spec.Skip[1]) / 2
			okAnchored = skipX + spec.Skip[1] + gap <= fastX
			if okAnchored then
				out.Items.Skip = { x = skipX, y = (h - spec.Skip[3]) / 2, w = spec.Skip[1], h = spec.Skip[3] }
			end
		end
		if okAnchored then
			out.Items.FastHatch = { x = fastX, y = (h - spec.Fast[3]) / 2, w = fast, h = spec.Fast[3] }
		else
			packRow(items, 0, h)
		end
		out.H = h
	elseif sum(items, 2) <= avail and not portrait then
		packRow(items, 0, h)
		out.H = h
	else
		-- (held-calls I1) Spin again's coin-and-price form in place of its words (a short landscape phone). (fix round 1, the
		-- look pick of the review: a paid plank says what it buys) only where its words fit in no row: the x3 at 667x375 takes
		-- the 640x360 x3's two rows (the planks with their words, the chips under them), not one row with Spin again a price
		local function iconForm(list)
			local outList = {}
			for i, it in ipairs(list) do
				outList[i] = (it[1] == "SpinAgain" and team and team.Icon) and { "SpinAgain", team.Icon } or it
			end
			return outList
		end
		local short = team and team.Short and team.Icon and hasAgain and not portrait
		-- two rows: the main controls on top
		local top, low
		if reveal then
			top = {}
			if hasAgain then
				top[1] = { "SpinAgain", again }
			end
			if team and not portrait then
				top[#top + 1] = { "PutTeam", team.Spec }
			end
			top[#top + 1] = { "Done", spec.Done }
			low = { { "Skip", spec.SkipReveal }, { "FastHatch", spec.Fast } }
			if short and sum(top, 2) > avail then
				top, out.AgainIcon = iconForm(top), true
			end
		else
			top, low = { items[1] }, { items[2] }
		end
		local h1, h2 = rowH(top), rowH(low)
		local y0 = 0
		local teamRow = team and portrait
		if teamRow then
			y0 = team.Spec[3] + 6
		end
		packRow(top, y0, h1)
		packRow(low, y0 + h1 + 8, h2)
		if teamRow then
			-- (held-calls I1) portrait: Put in team on its own row above SPIN AGAIN / DONE, the width of that row
			local left, right = math.huge, -math.huge
			for _, it in ipairs(top) do
				local b = out.Items[it[1]]
				left, right = math.min(left, b.x), math.max(right, b.x + b.w)
			end
			out.Items.PutTeam = { x = left, y = 0, w = right - left, h = team.Spec[3] }
		end
		out.H = y0 + h1 + 8 + h2
	end
	return out
end

-- (held-calls I1) the Put in team plank's { pref, min, height } in this layout: its words ("Put in team", an x3's "Put
-- best in team") or "In your team" after the check mark (PixelIcon.Lead: the snapped mark and 6 px), whichever is wider,
-- plus the plank's insets; PC prefers 280 design px (the pitch). Icon: SPIN AGAIN's coin and price alone (its whole-px
-- row) for a short landscape phone that cannot hold the words. nil without an offer
function L.teamSpec(lay, P, roll)
	if type(roll) ~= "table" or not roll.Offer then
		return nil
	end
	local pill = HatchLook.Metrics.PILL
	local size = P.Bar.Text
	local insets = 2 * (pill.Edge + pill.LabelL) + 6
	local words = roll.N > 1 and "Put best in team" or "Put in team"
	local tick = PixelIcon.Snap(size * 0.9) + 6
	local least = math.ceil(math.max(H.wideW(words, size, "Button"), H.wideW("In your team", size, "Button") + tick)) + insets
	local h = P.Bar.Done[3]
	local pref = lay.PC and math.max(least, math.floor(280 * (lay.F or 1) + 0.5)) or (least + 16)
	local vw, vh = H.viewport()
	local spec = { Spec = { pref, least, h }, Short = NeonKit.ShortLandscape(vw, vh) }
	if roll.Roulette then
		local okP, price = pcall(H.price, roll.Roulette, roll.Currency)
		local text = Theme.Short((okP and tonumber(price) or 0) * roll.N)
		local w = math.ceil(P.Bar.Coin + math.max(3, math.floor(size * 0.3)) + H.textW(text, size, "Button")) + insets + 4
		spec.Icon = { w + 12, w, (roll.N > 1 and P.Bar.Again3 or P.Bar.Again)[3] }
	end
	return spec
end

-- (roll-look) a landscape phone's x1 reveal (side by side, its pills in the right column, L.reveal1Side): the bottom row
-- holds the two chips only, Skip at the left, Fast hatch at the right
function L.chipBar(cw, P)
	local spec = P.Bar
	local s, f = spec.SkipReveal, spec.Fast
	local h = math.max(s[3], f[3])
	return {
		H = h,
		Items = {
			Skip = { x = 12, y = (h - s[3]) / 2, w = s[1], h = s[3] },
			FastHatch = { x = cw - 12 - f[1], y = (h - f[3]) / 2, w = f[1], h = f[3] },
		},
	}
end

-- (review round 2) the roll's bar is the reveal's chip row: the Skip chip and the Fast hatch toggle sit exactly where the
-- reveal puts "Tap to close" and its Fast hatch (one row, bottom-anchored like the reveal's), so the finger that skipped
-- rests on the close chip or the Dim as the reveal appears, never on SPIN AGAIN or DONE (which also arm late: H.armed).
-- The owner's pitch drew the roll's SKIP in a bottom corner, clear of the centred SPIN AGAIN + DONE.
function L.rollBar(rev)
	local s, f = rev.Items.Skip, rev.Items.FastHatch
	if not (s and f) then
		return nil
	end
	local h = math.max(s.h, f.h)
	return {
		H = h,
		Items = {
			Skip = { x = s.x, y = (h - s.h) / 2, w = s.w, h = s.h },
			FastHatch = { x = f.x, y = (h - f.h) / 2, w = f.w, h = f.h },
		},
	}
end

-- the pixel kit's tier at the screen factor f: "Phone" (2 px unit) while round(3 x f) is 2, else "PC" (3 px)
function H.kitOf(f)
	return (3 * f < 2.5 - 1e-6) and "Phone" or "PC"
end

-- (U9-2b look review 2) K.PC at the screen factor f, every px number rounded (cached per f); the coin keeps the kit's
-- pixel coin (9 cells of the tier's unit: 30 / 20)
function H.pcTier(f)
	f = math.floor(f * 1000 + 0.5) / 1000
	if math.abs(f - 1) < 1e-3 then
		return K.PC
	end
	local key = tostring(f)
	if K.TIERS[key] then
		return K.TIERS[key]
	end
	local function scaled(t)
		local out = {}
		for k, v in pairs(t) do
			if type(v) == "table" then
				out[k] = scaled(v)
			elseif type(v) == "number" and v >= 1.5 then
				out[k] = math.floor(v * f + 0.5)
			else
				out[k] = v
			end
		end
		return out
	end
	local P = scaled(K.PC)
	P.Bar.Coin = H.kitOf(f) == "Phone" and K.PHONE.Bar.Coin or K.PC.Bar.Coin
	-- the bar's tap boxes even (a chip's block is centred in its box: an odd box put it on a half px), never under 44
	for k, v in pairs(P.Bar) do
		if type(v) == "table" and v[3] then
			v[3] = math.max(44, 2 * math.floor(K.PC.Bar[k][3] * f / 2 + 0.5))
		end
	end
	K.TIERS[key] = P
	return P
end

-- a PC number of the layout (design px at 1080p) at this screen's factor, rounded; a phone's stays
function H.px(lay, v)
	if lay and lay.PC and lay.F and math.abs(lay.F - 1) > 1e-3 then
		return math.floor(v * lay.F + 0.5)
	end
	return v
end

function L.compute(n, roll)
	local w, h = H.viewport()
	local top, bottom = H.insets()
	local mode = EggStage.Layout()
	local pc = mode == "PC"
	-- (U9-2b look review 2) no fractional Fit: the PC tier at this screen's factor, Fit 1 (a phone's table never scaled)
	local f = pc and Theme.ScreenFactor(h) or 1
	local P = pc and H.pcTier(f) or K.PHONE
	local scale = 1
	local cw, ch = w / scale, math.max(1, (h - top) / scale)
	local x3 = n > 1
	local lay = { Mode = mode, PC = pc, P = P, Scale = scale, F = f, Kit = pc and H.kitOf(f) or "Phone", W = cw, H = ch, Top = top, N = n, X3 = x3, Portrait = mode == "Portrait" }
	lay.Rim = H.px(lay, K.LOOK.TRACK.Rim)
	lay.Unit = lay.Kit == "Phone" and K.LOOK.PHONE.Card.Notch or K.LOOK.PC.Card.Notch
	local bm = (12 + bottom) / scale -- 12 screen px above the bottom inset at every scale
	local hasAgain = roll ~= nil and roll.Roulette ~= nil
	lay.HasAgain = hasAgain
	-- (roll-look) a landscape phone's x1 reveal stands side by side: its pills go to the right column, the bottom row
	-- keeps the two chips (L.reveal1Side places the pills)
	lay.Side = mode == "Phone" and not x3
	-- (held-calls I1) the Put in team plank's sizes when the roll has a team offer (L.teamSpec)
	lay.Team = L.teamSpec(lay, P, roll)
	lay.BarReveal = lay.Side and L.chipBar(cw, P) or L.bar(cw, P, lay.Portrait, true, hasAgain, x3, lay.Team)
	lay.AgainIcon = lay.BarReveal.AgainIcon == true
	lay.BarRoll = L.rollBar(lay.BarReveal) or L.bar(cw, P, lay.Portrait, false, hasAgain, x3)
	lay.BarRoll.Y = ch - bm - lay.BarRoll.H
	lay.BarReveal.Y = ch - bm - lay.BarReveal.H
	lay.Title = { Y = P.TitleY, H = P.TitleH, Size = P.TitleSize }
	local midTop, midBot = P.TitleY + P.TitleH, lay.BarRoll.Y
	local avail = midBot - midTop
	-- strips. (look review) the wood frame (Rim) counts as the strip's: Clear.Top px of sky under the title and
	-- Clear.Bottom above the chips; an x3's rails share their beams (Rim px of wood between two rails: one shelf, PC and
	-- phone alike); every size whole px, the rail, the cards and the track even (the landed card and its window centre
	-- on a whole px)
	local rim = lay.Rim
	local clear = K.LOOK.TRACK.Clear[pc and "PC" or "Phone"]
	local sTop = midTop + H.px(lay, clear.Top) + rim
	local sAvail = (midBot - H.px(lay, clear.Bottom) - rim) - sTop
	local spec = x3 and P.Strip3 or P.Strip1
	local nStrips = x3 and 3 or 1
	local s = Util.Clamp((sAvail - (nStrips - 1) * rim) / (nStrips * spec.H), 0.6, 1)
	local function even(v)
		return 2 * math.floor(v / 2 + 0.5)
	end
	local railH = even(spec.H * s)
	local step = math.floor(spec.Step * s + 0.5)
	local trackW = even(math.min(cw - 2 * P.Side, 10 * step))
	local total = nStrips * railH + (nStrips - 1) * rim
	local y0 = math.floor(sTop + math.max(0, (sAvail - total) / 2))
	lay.Strip = {
		S = s, Step = step, CellW = even(spec.CellW * s), CellH = even(spec.CellH * s), Egg = math.floor(spec.Egg * s + 0.5), Word = spec.Word,
		H = railH, W = trackW, X = math.floor((cw - trackW) / 2), Y = {},
	}
	for j = 1, nStrips do
		lay.Strip.Y[j] = y0 + (j - 1) * (railH + rim)
	end
	-- the crack: the word, the egg, its pedestal (1.1 x / 0.24 x the egg), centred in the middle. The gap above the egg
	-- keeps the room of its outline (a Border stroke, size / 20 outside its box) and of the push-in (Task 27: the egg grows
	-- to K.PUSH on its foot during the shakes), so the word stays clear at the push-in's peak
	local crack = x3 and P.Crack3 or P.Crack1
	local colW = x3 and math.min(P.Col3, (cw - 24) / 3) or cw
	local sE = Util.Clamp((avail - crack.Word - 6) / ((1.24 + (K.PUSH - 1) + 0.05) * crack.Egg), 0.6, 1)
	local E = crack.Egg * sE
	if x3 then
		E = math.min(E, (colW - 8) / 1.1)
	end
	E = math.floor(E)
	local gap = math.max(2, math.floor(E / 20 + 0.5)) + 4 + math.ceil((K.PUSH - 1) * E)
	local stackH = crack.Word + gap + E * 1.24
	-- (U9-2b look review 2) the egg's foot, the slab and the columns' centres on whole px
	local cTop = math.floor(midTop + (avail - stackH) / 2)
	lay.Crack = { E = E, WordY = cTop, WordH = crack.Word, EggY = cTop + crack.Word + gap, PedW = 1.1 * E, PedH = 0.24 * E, Cx = {} }
	for j = 1, (x3 and 3 or 1) do
		lay.Crack.Cx[j] = math.floor(x3 and (cw / 2 + (j - 2) * colW) or cw / 2)
	end
	-- the reveal
	lay.Rows = L.rows(lay, roll)
	if x3 then
		L.reveal3(lay, P, colW)
	elseif lay.Side then
		L.reveal1Side(lay, P)
	else
		L.reveal1(lay, P)
	end
	return lay
end

-- (held-calls I8 / I1) an x1 nameplate's rows under the note, in order: the GARDEN HELPER tag (a copy, H.helperTag) and
-- the compare line (a team offer with its line, roll.Offer); each Gap px under the one above and H px tall (PC: 4 + 36 and
-- 6 + 34 design px at 1080p, the EVOLVED tag's height; a phone 4 + 24 and 2 + 24: the fix round's 4 px, the tag's edge
-- clear of the note's descenders). Extra = the height they add to the sign, which the layouts reserve (an x3 column has
-- none: its note stays short); Note = the x1 note's words (a short side-by-side column measures them: L.reveal1Side).
-- (fix round 1) Edge = the tag's kit edge (HatchLook.TAG.Edge, a stroke outside its box): the row reaches that far under
-- its box (the plate's pad and lip are measured from the drawn edge, as from the note's words: the edge had sat flush on
-- the lip), and its Gap is at least the edge + 2 (H.px(4) is 3 at 720p: 1 px of air over the edge)
function L.rows(lay, roll)
	local rows = { List = {}, Extra = 0 }
	if lay.X3 or type(roll) ~= "table" or type(roll.Pulls) ~= "table" or not roll.Pulls[1] then
		return rows
	end
	local pc = lay.PC
	local pull = roll.Pulls[1]
	rows.Note = EggStage.NoteText(pull, pull.Rarity)
	if H.helperTag(pull, roll.N) then
		local edge = HatchLook.TAG.Edge
		rows.List[#rows.List + 1] = { Name = "Helper", Gap = math.max(pc and H.px(lay, 4) or 4, edge + 2), H = pc and H.px(lay, 36) or 24, Edge = edge }
	end
	if roll.Offer and roll.Offer.Line then
		rows.List[#rows.List + 1] = { Name = "PowerLine", Gap = pc and H.px(lay, 6) or 2, H = pc and H.px(lay, 34) or 24 }
	end
	for _, row in ipairs(rows.List) do
		rows.Extra = rows.Extra + row.Gap + row.H + (row.Edge or 0)
	end
	return rows
end

-- (roll-look, spec 16.15, the pitch's phoneA) a landscape phone's x1 reveal side by side: the pet (and its lip) centred in
-- the left PetCol of the screen; the right column's stack (the word band, the name row, the note, the two pills) centred
-- beside it; the pills are BottomBar's items placed up here (y relative to the bar), the chips stay on the bottom row
function L.reveal1Side(lay, P)
	local r = P.R1Side
	local bar = P.Bar
	local cw = lay.W
	local col = { X = 0, Y = 0, W = cw, H = lay.H }
	local leftW = math.floor(r.PetCol * cw)
	local midTop, midBot = 2, lay.BarReveal.Y - 2
	local avail = midBot - midTop
	local pet = math.floor(Util.Clamp(math.min(r.Pet, leftW - 24, avail - 20), r.PetMin, r.Pet))
	local items = {}
	if lay.HasAgain then
		items[1] = { "SpinAgain", bar.Again }
	end
	if lay.Team then
		items[#items + 1] = { "PutTeam", lay.Team.Spec }
	end
	items[#items + 1] = { "Done", bar.Done }
	if lay.Team then
		-- (held-calls I1) the three planks in one row of the right column, each whole: the pet's column gives its spare first
		-- (the pet keeps its size: the column down to the pet + 24, at least 0.3 of the width); (fix round 1, the look pick
		-- of the review: a paid plank says what it buys) then the pet gives its size, down to PetMin, so Spin again keeps
		-- its words (640x360: 170 -> 144 px; 667x375 keeps 170); only a column that cannot (568x320) shows its coin and
		-- price alone
		local function need(list)
			local s = bar.Gap * (#list - 1)
			for _, it in ipairs(list) do
				s = s + it[2][2]
			end
			return s
		end
		local narrow = math.min(leftW, math.max(pet + 24, math.floor(0.3 * cw)))
		local function room(lw)
			return cw - (lw + r.Gap) - 12
		end
		if need(items) > room(leftW) then
			local words = cw - 12 - r.Gap - need(items)
			if need(items) <= room(narrow) then
				leftW = narrow
			elseif words - 24 >= r.PetMin then
				leftW = words
				pet = math.min(pet, words - 24)
			elseif lay.Team.Icon and lay.HasAgain then
				items[1] = { "SpinAgain", lay.Team.Icon }
				lay.AgainIcon = true
				if need(items) > room(leftW) then
					leftW = narrow
				end
			end
		end
	end
	local petY = midTop + math.max(0, (avail - pet) / 2)
	col.Pet = { X = (leftW - pet) / 2, Y = petY, S = pet }
	col.Ped = { X = col.Pet.X + (pet - K.LIP.W * pet) / 2, Y = petY + H.feet(pet), W = K.LIP.W * pet, H = K.LIP.H }
	local rx = leftW + r.Gap
	local rw = cw - rx - 12
	local pillH = 0
	for _, it in ipairs(items) do
		pillH = math.max(pillH, it[2][3])
	end
	-- (held-calls I8 / I1) the nameplate's rows under the note (L.rows) take their height from the two gaps first when the
	-- column is short (640x360: the word-to-name gap down to 6, the note-to-planks gap down to 8), never from the words.
	-- (fix round, the pre-read) a column those gaps cannot fit (568x320: a copy stronger than a team pet was 28 px over and
	-- its planks sat on Fast hatch) gives, in order: the note box's empty second line (one line of words: R1's 20 px box);
	-- the GARDEN HELPER tag's own row (the tag after the one-line note, "1 of 3 Epic pets · copy 2 [GARDEN HELPER]", the
	-- name row's way with EVOLVED; where the two cannot share a line, no tag: the plan's x3 rule, no room); then NoteGap
	-- and the planks' gap down to 2 and 6. A column that fits as it is does not change (the plain views, 640x360 and up)
	local extra = lay.Rows and lay.Rows.Extra or 0
	local noteH, noteGap, pillFloor = r.NoteH, r.NoteGap, 8
	local function stackOf(g, pg)
		return r.WordRow + g + r.NameH + noteGap + noteH + pg + pillH + extra
	end
	if stackOf(6, pillFloor) > avail and lay.Rows and lay.Rows.Note then
		local text = lay.Rows.Note
		local oneLine = H.wideW(text, r.Note, "Body") <= rw
		if oneLine then
			noteH = P.R1.NoteH
		end
		local helper = nil
		for _, row in ipairs(lay.Rows.List) do
			if row.Name == "Helper" then
				helper = row
			end
		end
		if stackOf(6, pillFloor) > avail and helper then
			extra = extra - (helper.Gap + helper.H + (helper.Edge or 0))
			if oneLine and H.wideW(text, r.Note, "Body") + 8 + H.helperW(lay) <= rw then
				helper.Inline = true
				noteH = math.max(noteH, helper.H)
				-- (fix round 1) its edge still reaches under the note's box (H.placeRows)
				extra = extra + (helper.Edge or 0)
			else
				helper.Hidden = true
			end
		end
		local short = stackOf(6, pillFloor) - avail
		if short > 0 then
			local ng = math.min(short, noteGap - 2)
			noteGap, short = noteGap - ng, short - ng
			pillFloor = pillFloor - math.min(short, 2)
		end
	end
	local gap, pillGap = r.Gap, r.PillGap
	local stack = stackOf(gap, pillGap)
	local over = stack - avail
	if over > 0 then
		local g = math.min(over, r.Gap - 6)
		gap, over = r.Gap - g, over - g
		pillGap = r.PillGap - math.max(0, math.min(over, r.PillGap - pillFloor))
		stack = stackOf(gap, pillGap)
	end
	local top = midTop + math.max(0, (avail - stack) / 2)
	col.Banner = { CX = rx + rw / 2, Y = top + (r.WordRow - r.BannerH) / 2, H = r.BannerH, Word = r.Word, WordMin = r.WordMin, Min = 0, Pad = r.BannerPad, MaxW = rw }
	col.NameX, col.NameW = rx, rw
	col.NameY, col.NameH, col.NameSize = top + r.WordRow + gap, r.NameH, r.Name
	col.NoteY, col.NoteH, col.NoteSize = col.NameY + r.NameH + noteGap, noteH, r.Note
	col.Rows = lay.Rows and lay.Rows.List or nil
	col.New = { W = r.NewW, H = r.NewH, Size = r.New }
	-- the pills: preferred widths, down to their least when the column is narrow, centred under the note
	local pref, least = bar.Gap * (#items - 1), bar.Gap * (#items - 1)
	for _, it in ipairs(items) do
		pref, least = pref + it[2][1], least + it[2][2]
	end
	local k = (pref <= rw or pref == least) and 1 or math.max(0, (rw - least) / (pref - least))
	local x = rx + (rw - (least + (pref - least) * k)) / 2
	local py = col.NoteY + noteH + extra + pillGap
	for _, it in ipairs(items) do
		local w = it[2][2] + (it[2][1] - it[2][2]) * k
		lay.BarReveal.Items[it[1]] = { x = x, y = py + (pillH - it[2][3]) / 2 - lay.BarReveal.Y, w = w, h = it[2][3] }
		x = x + w + bar.Gap
	end
	lay.Cols = { col }
end

-- x1 reveal: the Banner as the title band, then pet (+ pedestal or lip), name, note centred above the bottom bar
function L.reveal1(lay, P)
	local r = P.R1
	local cw = lay.W
	local col = { X = 0, Y = 0, W = cw, H = lay.H }
	local midTop = r.BannerY + r.BannerH + r.Gap
	-- (look review) PC keeps BarGap design px between the note and the planks (16 real px at 1280x720: the pet gives the
	-- room first, down to PetMin)
	local midBot = lay.BarReveal.Y - math.max(r.Gap, r.BarGap or 0)
	local noteH = (lay.Portrait and r.NoteH2) or r.NoteH
	-- (held-calls I8 / I1) the nameplate's rows under the note (L.rows): the pet gives their room first
	local fixed = r.NameGap + r.NameH + r.NoteGap + noteH + (lay.Rows and lay.Rows.Extra or 0)
	local pedK = r.Lip and 0 or r.Ped
	local pet = math.floor(Util.Clamp((midBot - midTop - fixed) / (1 + pedK), r.PetMin, r.Pet))
	local stack = pet * (1 + pedK) + fixed
	local top = midTop + math.max(0, (midBot - midTop - stack) / 2)
	local bannerY = r.BannerY
	if lay.Portrait and r.PetPortrait then
		-- (U9-2b look review 2) a portrait x1: the pet min(PetPortrait, width - PortraitSide) (170 px on a 786 px stage left
		-- 195 px gaps above and below it), the word PortraitGap above it: word, pet, name and note one centred group
		local room = midBot - r.BannerY - r.BannerH - r.PortraitGap - fixed
		pet = math.floor(math.max(r.PetMin, math.min(r.PetPortrait, cw - r.PortraitSide, room)))
		local groupH = r.BannerH + r.PortraitGap + pet + fixed
		bannerY = math.floor(r.BannerY + math.max(0, (midBot - r.BannerY - groupH) / 2))
		top = bannerY + r.BannerH + r.PortraitGap
	end
	col.Banner = { Y = bannerY, H = r.BannerH, Word = r.Word, Min = r.BannerMin, Pad = r.BannerPad }
	col.Pet = { X = (cw - pet) / 2, Y = top, S = pet }
	col.NameY = top + pet * (1 + pedK) + r.NameGap
	col.NameH, col.NameSize = r.NameH, r.Name
	col.NoteY, col.NoteH, col.NoteSize = col.NameY + r.NameH + r.NoteGap, noteH, r.Note
	col.Rows = lay.Rows and lay.Rows.List or nil
	col.New = { W = r.NewW, H = r.NewH, Size = r.New }
	if r.Lip then
		col.Ped = { X = (cw - K.LIP.W * pet) / 2, Y = top + H.feet(pet), W = K.LIP.W * pet, H = K.LIP.H }
	else
		col.Ped = { X = (cw - pet) / 2, Y = top + pet, W = pet, H = pet * r.Ped }
		L.standOnPlinth(col)
	end
	lay.Cols = { col }
end

-- (review round 1) no bowl (the pick's Baseline: "the pet stands on a platform, and the shell flies away at the
-- burst"): on a plinth (PC) the pet frame comes down until its feet line (K.LOOK.PET_FOOT of the frame) is the plinth's
-- centre line, the box's top where the disc's middle is. The rows under it keep their places (the frame only reaches
-- into the plinth's box). A phone's lip is placed on the feet line (H.feet)
function L.standOnPlinth(col)
	col.Pet.Y = col.Pet.Y + (1 - K.LOOK.PET_FOOT) * col.Pet.S
end

-- x3 reveal: three columns (PC / phone landscape) or three rows (portrait)
function L.reveal3(lay, P, colW)
	local r = P.R3
	local cw = lay.W
	local cols = {}
	if lay.Portrait then
		-- (U9-2b look review 2) the three rows share the whole height above the planks (no RowMax cap: 208 px of empty road
		-- under them at 390x844), each pet RowPet
		local barY = lay.BarReveal.Y
		local rowH = math.floor((barY - 20) / 3)
		local rowW = cw - 24
		for j = 1, 3 do
			local pet = math.min(r.RowPet, rowH - 8)
			local col = { X = 12, Y = 2 + (j - 1) * (rowH + 8), W = rowW, H = rowH, Row = true }
			col.Pet = { X = 0, Y = (rowH - pet) / 2, S = pet }
			local rx = pet + 12
			local stack = r.BannerH + 4 + r.NameH + 4 + r.NoteH
			local ty = math.max(0, (rowH - stack) / 2)
			col.Banner = { X = rx, Y = ty, H = r.BannerH, Word = r.Word, Min = r.BannerMin, Pad = r.BannerPad, MaxW = rowW - rx, Left = true }
			col.NameX, col.NameW = rx, rowW - rx
			col.NameY, col.NameH, col.NameSize = ty + r.BannerH + 4, r.NameH, r.Name
			col.NoteY, col.NoteH, col.NoteSize = col.NameY + r.NameH + 4, r.NoteH, r.Note
			-- (U9-2b look review 2) NEW! after the name while the row holds both, else on the pet frame's corner (H.applyReveal
			-- measures); the evolved tag on the word's line
			col.New = { W = r.NewW, H = r.NewH, Size = r.New, Corner = "Fit" }
			col.Ped = { X = col.X + (pet - K.LIP.W * pet) / 2, Y = col.Y + col.Pet.Y + H.feet(pet), W = K.LIP.W * pet, H = K.LIP.H }
			cols[j] = col
		end
		lay.Cols = cols
		return
	end
	local colY = lay.PC and H.px(lay, 20) or 2
	-- (look review) PC: the x1's BarGap between the notes and the planks
	local colH = lay.BarReveal.Y - (lay.PC and P.R1.BarGap or 2) - colY
	-- (held-calls I1) a phone's nameplate reaches PadPhone / 2 + LipPhone under the note's box (H.placePlate, its 2 px edge
	-- outside that): with a team offer the stack keeps that and 2 px more over the column's foot. A column with that room
	-- already under its centred stack does not move; a short one (the two-row bar of a short phone's x3 with a team offer:
	-- the pet filled the column and the plates sat 4 px under the planks) takes it from the pet. (fix round) Only with an
	-- offer: the plain x3 keeps the base's layout to the px (at 640x360 the rule had lifted its columns 1 px)
	local under = (lay.PC or not lay.Team) and 0 or (K.LOOK.PLATE.PadPhone / 2 + K.LOOK.PLATE.LipPhone + 2)
	for j = 1, 3 do
		local col = { X = cw / 2 - 1.5 * colW + (j - 1) * colW, Y = colY, W = colW, H = colH }
		local midTop = r.BannerH + r.Gap
		local fixed = r.NameGap + r.NameH + r.NoteGap + r.NoteH
		local pedK = r.Lip and 0 or r.PedH
		local pet = math.floor(Util.Clamp((colH - midTop - fixed - under) / (1 + pedK), r.PetMin, math.min(r.Pet, colW - 8)))
		local stack = pet * (1 + pedK) + fixed
		local slack = colH - midTop - stack
		local top = midTop + math.max(0, math.min(slack / 2, slack - under))
		col.Banner = { Y = 0, H = r.BannerH, Word = r.Word, Min = r.BannerMin, Pad = r.BannerPad, MaxW = colW - 8 }
		col.Pet = { X = (colW - pet) / 2, Y = top, S = pet }
		col.NameY, col.NameH, col.NameSize = top + pet * (1 + pedK) + r.NameGap, r.NameH, r.Name
		col.NoteY, col.NoteH, col.NoteSize = col.NameY + r.NameH + r.NoteGap, r.NoteH, r.Note
		-- (review round 3) on a phone NEW! leaves the 18 px name's row for the pet frame's corner: beside it the name had
		-- column - 24 - 64 px (117 at 640x360, 172 at 844x390) and Legendary to Secret names were cut. PC keeps the pitch's row
		col.New = { W = r.NewW, H = r.NewH, Size = r.New, Corner = (not lay.PC) and "Fit" or false }
		if r.Lip then
			col.Ped = { X = col.X + (colW - K.LIP.W * pet) / 2, Y = colY + top + H.feet(pet), W = K.LIP.W * pet, H = K.LIP.H }
		else
			col.Ped = { X = col.X + (colW - r.PedW * pet) / 2, Y = colY + top + pet, W = r.PedW * pet, H = r.PedH * pet }
			L.standOnPlinth(col)
		end
		cols[j] = col
	end
	lay.Cols = cols
end

----------------------------------------------------------------------
-- building
----------------------------------------------------------------------
function B.gui()
	if S.Gui and S.Gui.Parent then
		return true
	end
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return false
	end
	local old = pg:FindFirstChild(K.GUI)
	if old then
		old:Destroy()
	end
	local gui = Util.Create("ScreenGui", { Name = K.GUI, DisplayOrder = K.ORDER, IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	-- (roll-look) anchored at its centre (review round 1: the burst's punch now scales only the roll's Hero and Burst, B.roll)
	local stage = H.frame(gui, "Stage", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) })
	S.Dim = Util.Create("TextButton", {
		Name = "Dim", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = K.NAVY, BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = stage,
	})
	S.Dim.Activated:Connect(function()
		H.safe("tap", H.tap)
	end)
	local vig = H.frame(stage, "Vignette", { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	-- (kit-b U9-2b) attribute Art = "Hatch": the stage's art (the vignette, the flash, the spot, the backlights, the
	-- plinths, the halves, the FX), soft on purpose; the kit B walks check only the chrome around it
	vig:SetAttribute("Art", "Hatch")
	for _, e in ipairs({ { "Top", 0, 0, 1, 0.14, 90 }, { "Bottom", 0, 0.86, 1, 0.14, 270 }, { "Left", 0, 0, 0.1, 1, 0 }, { "Right", 0.9, 0, 0.1, 1, 180 } }) do
		local edge = H.frame(vig, e[1], { Position = UDim2.fromScale(e[2], e[3]), Size = UDim2.fromScale(e[4], e[5]), BackgroundColor3 = K.NAVY, BackgroundTransparency = 1, ZIndex = 2 })
		Util.Create("UIGradient", { Rotation = e[6], Transparency = NumberSequence.new(0, 1), Parent = edge })
	end
	S.Content = H.frame(stage, "Content", { ZIndex = 3 })
	S.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = S.Content })
	S.Flash = H.frame(stage, "Flash", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = K.WHITE, BackgroundTransparency = 1, ZIndex = 4 })
	S.Flash:SetAttribute("Art", "Hatch")
	S.Gui, S.Stage, S.Vignette = gui, stage, vig
	gui.Parent = pg
	return true
end

-- the roll's own content (rebuilt per roll): Title, Strips, Hero, Burst, Reveal, BottomBar
function B.roll(roll)
	local c = S.Content
	local P = S.Lay.P
	local title = (roll.Roulette and roll.Roulette.DisplayName) or "Hatching"
	if roll.N > 1 then
		title = title .. " x3"
	end
	roll.UI.Title = Theme.StyleTitle(H.label(c, "Title", title, "Title", P.TitleSize, { ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Center }), "Section") -- (kit-b prep) the hatch cutscene is not a window: no ribbon
	roll.UI.Strips = H.frame(c, "Strips", { Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	-- (roll-look review round 1) the burst's punch scales the stage's world only: Hero (the eggs, plinths, rays, ring, the
	-- crack word) carries the UIScale "Punch" and Burst (the shock, the sparks) follows it; both anchored at their centre
	-- (their children keep their places at scale 1). The title, the chips, the Dim and the vignette never move or clip
	local mid = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }
	mid.ZIndex = 2
	roll.UI.Hero = H.frame(c, "Hero", mid)
	S.Punch = Util.Create("UIScale", { Name = "Punch", Scale = 1, Parent = roll.UI.Hero })
	local burst = H.frame(c, "Burst", { AnchorPoint = mid.AnchorPoint, Position = mid.Position, Size = mid.Size, ZIndex = 3 })
	roll.UI.Burst = burst
	local follow = Util.Create("UIScale", { Name = "Punch", Scale = 1, Parent = burst })
	local punch = S.Punch
	punch:GetPropertyChangedSignal("Scale"):Connect(function()
		follow.Scale = punch.Scale
	end)
	-- (Task 27) the effects: the shock ring and the spark pool over the hero, the rays behind it (in Hero); the overlay
	-- tweens play on over the reveal's start. The pool is stepped by the phase runner (one Heartbeat in all). (review round
	-- 1) the hatch_rays / hatch_sparkle images when they have ids (HatchLook.IMAGES), else the frame fallbacks
	local best = roll.Pulls[roll.Best].Rarity
	roll.Shock = HatchFx.Shock(burst, best, { ZIndex = 3, Track = S.Overlay, Unit = S.Lay.Unit })
	roll.Rays = HatchFx.Rays(roll.UI.Hero, best, { ZIndex = 2, Track = S.Overlay, Image = HatchLook.Image(HatchLook.IMAGES.Rays) })
	roll.Pool = HatchFx.Pool(burst, K.POOL, 4, { Image = HatchLook.Image(HatchLook.IMAGES.Sparkle) })
	roll.Pool:Drive()
	roll.UI.Reveal = H.frame(c, "Reveal", { Size = UDim2.fromScale(1, 1), ZIndex = 4, Visible = false })
	-- (review round 1, spec 16.15 "Sizes") the crack word: one label dressed like the reveal word (the gradient and the
	-- outline of its rarity, HatchLook.Word without letters), re-coloured as an x3's word moves on (R.word)
	roll.CrackWord = HatchLook.Word(roll.UI.Hero, "", best, S.Lay.Crack.WordH, { Letters = false, Name = "CrackWord", ZIndex = 8 })
	roll.UI.Crack = roll.CrackWord.Frame
	roll.UI.Crack.Visible = false
	if roll.HasStrip then
		for j = 1, roll.N do
			B.strip(roll, j)
		end
	end
	B.bar(roll)
end

function B.strip(roll, j)
	local st = { Cells = {}, Landed = false, Tick = nil }
	local tk = K.LOOK.TRACK
	local geo = H.cardGeo(S.Lay)
	st.Frame = H.frame(roll.UI.Strips, "Strip" .. j, { ZIndex = 1 })
	-- (kit-b U9-2b) the track: the kit's navy rail, flat and square, in its wood frame (Outer, Rim px round it); (look
	-- review) its ends a flat navy-lip line each (EndL / EndR, no fade): the cards slide into a slot
	st.Outer = H.frame(st.Frame, "Outer", { BackgroundColor3 = tk.Outer, BackgroundTransparency = 0, ZIndex = 0 })
	-- (U9-2b look review 2) a nail pixel (one unit of Sign.WoodDark) in each corner of the wood frame; an x3's lower rails
	-- skip their top pair (the beam above is the rail above's bottom one: one nail per crossing). H.applyStrips places them
	for i = 1, 4 do
		if j == 1 or i > 2 then
			H.frame(st.Outer, "Nail" .. i, { BackgroundColor3 = Theme.Sign.WoodDark, BackgroundTransparency = 0, ZIndex = 0 })
		end
	end
	st.Track = Util.Create("ScrollingFrame", {
		Name = "Track", BorderSizePixel = 0, BackgroundColor3 = tk.Rail, BackgroundTransparency = 0, ClipsDescendants = true, Active = false,
		ScrollingEnabled = false, ScrollBarThickness = 0, CanvasSize = UDim2.new(0, 0, 0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = st.Frame,
	})
	st.EndL, st.EndR = HatchLook.TrackEnds(st.Track)
	-- the gold winner window (its root keeps the name Pointer) and the dims beside it
	st.Pointer = H.frame(st.Frame, "Pointer", { ZIndex = 3 })
	st.Win = HatchLook.Window(st.Frame, st.Pointer, { Phone = S.Lay.Kit == "Phone", Gold = K.GOLD, Stroke = geo.Win, Notch = geo.Notch, Track = S.Tweens })
	if roll.Hi then
		-- (Task 27) soft speed streaks over the glass at full speed (High only; placed each frame inside the track)
		st.Streaks = H.frame(st.Frame, "Streaks", { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		st.Streaks:SetAttribute("Art", "Hatch") -- (kit-b U9-2b) motion streaks: the stage's art
		st.StreakBars = {}
		local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1) })
		for i = 1, 4 do
			local bar = H.frame(st.Streaks, "Streak" .. i, { BackgroundColor3 = K.WHITE, BackgroundTransparency = 1, ZIndex = 2 })
			Util.Create("UIGradient", { Transparency = fade, Parent = bar })
			st.StreakBars[i] = bar
		end
	end
	roll.Strips[j] = st
end

-- (re)builds the 12 recycled cells of a strip at the layout's cell size
function B.cells(roll, j)
	local st = roll.Strips[j]
	local g = S.Lay.Strip
	for _, cell in pairs(st.Cells) do
		HatchLook.DropCard(cell.Card)
	end
	st.Cells = {}
	st.Geo = g
	local geo = H.cardGeo(S.Lay)
	-- (roll-look) as many recycled cells as can intersect the track at once (floor(W / Step) + 2, at most 12): the dressed
	-- cards cost more, and an x3 strip of 12 went past 750 instances
	st.Slots = math.min(K.MAX_CELLS, math.floor(g.W / g.Step) + 2)
	-- (egg-cards, spec 16.18) the card egg is the Blender egg's picture when all seven rarities have an image id
	-- (HatchLook.EggPictures), else the painted egg: a cell holds one or the other, never both (review round 1: a one-id x3
	-- with both peaked at 766 > 750 at the rise)
	local pics = HatchLook.EggPictures()
	local side = math.floor(g.Egg / HatchLook.Metrics.EGG_PIC.Fill + 0.5)
	for slot = 1, st.Slots do
		local f = H.frame(st.Track, "Cell" .. slot, { Size = UDim2.fromOffset(g.CellW, g.CellH), BackgroundColor3 = Theme.Sign.Tile, BackgroundTransparency = 0, Visible = false, ZIndex = 2 })
		local stroke = H.stroke(f, Theme.Sign.Wood, geo.Edge)
		-- (kit-b U9-2b) the card: a stone block in its mitred wood edge; its plate along the bottom in the rarity's colour
		-- holding the word; (look review) an x3 card on PC the same card (the plate, not a 5 px lip under a loose word: one
		-- card family), a phone's x3 lite (the rarity on its lip, no word: <= 16 instances a cell)
		local card = HatchLook.Card(f, {
			W = g.CellW, H = g.CellH, Edge = geo.Edge, Plate = geo.Plate, Word = g.Word, Lite = roll.N > 1 and not S.Lay.PC, Phone = S.Lay.Kit == "Phone",
		})
		-- (Task 26) a lean egg: no rim light and <= 9 instances (spec 16.15: <= 20 per x1 cell, the card included)
		local egg = nil
		if not pics then
			egg = EggArt.New(f, "Common", g.Egg, { Form = g.Egg < 48 and "Simple" or "Medium", ZIndex = 3, Rim = false, Budget = 9 })
			egg.AnchorPoint = Vector2.new(0.5, 0)
		end
		local word = card.PlateText
		local eggTop
		if word then
			-- the egg stands in the room above the plate, a little low (its top keeps clear of the shine line); whole px
			local plateY = card.Plate.Position.Y.Offset
			eggTop = math.floor(math.max(g.CellH * 0.06, (plateY - g.Egg) * 0.55))
		else
			-- (a phone's lite x3 card: no word, the rarity's colour on its lip)
			eggTop = math.floor((g.CellH - g.Egg) / 2)
		end
		if egg then
			egg.Position = UDim2.fromOffset(g.CellW / 2, eggTop)
		end
		-- (egg-cards) the picture: a square of egg px / Fill centred on the painted egg's box, so its egg is the same height
		local pic = nil
		if pics then
			pic = Util.Create("ImageLabel", {
				Name = "EggPic", Image = "", BackgroundTransparency = 1, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(g.CellW / 2, eggTop + g.Egg / 2), Size = UDim2.fromOffset(side, side),
				ZIndex = 3, Visible = false, Parent = f,
			})
		end
		st.Cells[slot] = { Frame = f, Stroke = stroke, Egg = egg, Pic = pic, Word = word, Index = nil, Card = card, OnPlate = word ~= nil and word == card.PlateText }
	end
end

-- (roll-look) the card and window sizes of this layout: the PC / phone table at the 1080p x1 strip, scaled with the cells
-- when they are smaller (x3, a shrunk strip); the plate never gets shorter than its word; an x3 phone's strips sit 6 px
-- apart, so their windows go without notches. (kit-b U9-2b) a card's wood edge stays 2 px at the least
function H.cardGeo(lay)
	-- (U9-2b look review 2) the plate, pad and window of a PC at its screen factor; the edge and the notch the kit tier's
	local pcBase, kit = K.LOOK.PC.Card, lay.Kit == "Phone" and K.LOOK.PHONE.Card or K.LOOK.PC.Card
	local base = lay.PC and {
		Edge = kit.Edge, Notch = kit.Notch, Plate = H.px(lay, pcBase.Plate), Win = H.px(lay, pcBase.Win), Pad = H.px(lay, pcBase.Pad),
	} or K.LOOK.PHONE.Card
	local g = lay.Strip
	local k = math.min(1, g.CellH / lay.P.Strip1.CellH)
	local function px(v)
		return math.max(1, math.floor(v * k + 0.5))
	end
	-- (look review) an x3 card on PC holds the x1 card's plate (its word + 12 px, the rarity's readable colour); the
	-- notch's pixel unit stays the screen's (one pixel size per screen: never scaled)
	local plate = math.max(px(base.Plate), (g.Word or 0) + 6)
	if lay.X3 and lay.PC then
		plate = (g.Word or 0) + 12
	end
	local geo = {
		Edge = math.max(2, px(base.Edge)), Plate = plate, Pad = px(base.Pad),
		Win = math.max(2, math.floor(base.Win * math.max(k, 0.6) + 0.5)),
		Notch = (lay.X3 and not lay.PC) and 0 or base.Notch,
	}
	return geo
end

-- the cell showing the winner (strip index K.WIN) once the strip has landed
function H.landedCell(st)
	for _, cell in pairs(st.Cells) do
		if cell.Index == K.WIN then
			return cell
		end
	end
	return nil
end

function B.bar(roll)
	local P = S.Lay.P
	local phone = S.Lay.Kit == "Phone" -- (U9-2b look review 2) the kit's pixel tier: a 720p PC's chips are the phone's
	local bar = H.frame(S.Content, "BottomBar", { ZIndex = 6 })
	roll.UI.Bar = bar
	-- (roll-look, spec 16.15) the small chips (a 44 px tap box drawing a 36 / 32 px pill) and the glossy pills (HatchLook)
	roll.UI.Skip = HatchLook.Chip(bar, { Name = "Skip", Text = "", TextSize = P.Bar.ChipText, Phone = phone, ZIndex = 6 })
	roll.UI.Skip.Activated:Connect(function()
		H.safe("tap", H.tap)
	end)
	-- (review round 2) DONE and SPIN AGAIN read Activated themselves: a tap on them while they are not armed still counts
	-- as a tap and restarts the wait (H.press). (kit-b U9-2b) kit B planks in sentence case: Done the stage's one green
	-- action; (look review) Spin again the Shop's Spin plank: stone, the coin and the price inline (gold means selected)
	roll.UI.Done = HatchLook.Pill(bar, { Name = "Done", Kind = "Green", Text = "Done", TextSize = P.Bar.Text, Phone = phone, ZIndex = 6 })
	roll.UI.Done.Activated:Connect(function()
		H.safe("done", H.doneTap)
	end)
	local again = HatchLook.Pill(bar, { Name = "SpinAgain", Kind = "Stone", Text = "Spin again", TextSize = P.Bar.Text, Price = true, Coin = P.Bar.Coin, Phone = phone, ZIndex = 6 })
	again.Activated:Connect(function()
		H.safe("again", H.againTap)
	end)
	local parts = HatchLook.PillParts(again)
	local z = parts.Coin.ZIndex
	if roll.Currency == "Gems" then
		local gem = GemIcon.New(parts.Coin, P.Bar.Coin, { ZIndex = z })
		gem.Position = UDim2.fromOffset(0, 0)
	else
		-- the token coin: a PixelIcon at 0.9 x the coin (27 px on a PC, 18 on a phone: the kit's Glyph size, whole cells)
		-- as the Shop's Spin draws it (Pitch 2 item 9 B: the carved token in its own colours; the plank's paint greys it when
		-- disabled). (look review: whole px) its host is
		-- the coin's own box at 0, 0 (not 1.25 x the coin centred by scale: a half px), PixelIcon.Host centres it by floor
		local icon = NeonKit.Icon(parts.Coin, "Tokens", P.Bar.Coin)
		icon.ZIndex = z
		icon.AnchorPoint = Vector2.new(0, 0)
		icon.Position = UDim2.fromOffset(0, 0)
		icon.Size = UDim2.fromOffset(P.Bar.Coin, P.Bar.Coin) -- (HatchLook.SizePill keeps it the coin's box on a resize)
		HatchLook.PillState(again, "Rest")
	end
	roll.UI.Again, roll.UI.AgainLabel, roll.UI.AgainCoin, roll.UI.AgainPrice = again, parts.Label, parts.Coin, parts.Price
	-- (held-calls I1, pick A) a team offer: the green Put in team plank between SPIN AGAIN and DONE, the view's one green
	-- action (DONE stone until the sync shows the pet in the team: H.paintTeam)
	local pills, pillParts = { again }, { parts }
	if roll.Offer then
		local put = HatchLook.Pill(bar, { Name = "PutTeam", Kind = "Green", Text = roll.N > 1 and "Put best in team" or "Put in team", TextSize = P.Bar.Text, Phone = phone, ZIndex = 6 })
		put.Activated:Connect(function()
			H.safe("team", H.teamTap)
		end)
		roll.UI.Team, roll.UI.TeamParts = put, HatchLook.PillParts(put)
		HatchLook.SetPillKind(roll.UI.Done, "Stone")
		pills[#pills + 1], pillParts[#pillParts + 1] = put, roll.UI.TeamParts
	end
	pills[#pills + 1], pillParts[#pillParts + 1] = roll.UI.Done, HatchLook.PillParts(roll.UI.Done)
	-- the pills' rise (spec 16.15 "Pills"): one NumberValue tweened 0 -> 1 drives them all (H.pillsIn); SPIN AGAIN first
	roll.UI.Pills = pills
	roll.UI.PillParts = pillParts
	roll.UI.Rise = {}
	local pillsIn = Util.Create("NumberValue", { Name = "PillsIn", Value = 1, Parent = bar })
	roll.PillsIn = pillsIn
	pillsIn:GetPropertyChangedSignal("Value"):Connect(function()
		H.pillsIn(roll, pillsIn.Value)
	end)
	-- the Fast hatch chip (ClientSettings FastHatch: the profile, every device)
	local fast = HatchLook.FastChip(bar, { Name = "FastHatch", TextSize = P.Bar.FastText, Phone = phone, ZIndex = 6 })
	fast.Activated:Connect(function()
		H.safe("fast", function()
			ClientSettings.Set("FastHatch", ClientSettings.Get("FastHatch") ~= true)
		end)
	end)
	roll.UI.Fast = fast
	H.paintFast(roll)
end

function H.paintFast(roll)
	local fast = roll and roll.UI.Fast
	if fast and fast.Parent then
		HatchLook.SetFast(fast, ClientSettings.Get("FastHatch") == true)
	end
end

-- (roll-look) the pills' rise at k (0 = low and clear .. 1 = in place); H.applyBar keeps each pill's rise on the screen
function H.pillsIn(roll, k)
	roll.PillK = k
	for i, btn in ipairs(roll.UI.Pills or {}) do
		if btn.Parent then
			HatchLook.PillIn(roll.UI.PillParts[i], k, roll.UI.Rise[btn.Name] or 0)
		end
	end
end

-- the reveal columns (one per pull, in the server's order)
function B.cols(roll)
	local reveal = roll.UI.Reveal
	local lay = S.Lay
	local brief = #roll.Pulls > 1 -- (review round 3) an x3 column's note leaves the name out: it sits right above
	for j, pull in ipairs(roll.Pulls) do
		local col = H.frame(reveal, "Col" .. j, { ZIndex = 4 })
		-- (roll-look, spec 16.15 "Reveal word") the Banner is the word's box (no plate, no border): the rarity word as
		-- letters (gradient, outline, glow) popping in turn; an x3 phone column keeps one label
		local banner = H.frame(col, "Banner", { ZIndex = 5 })
		local g = lay.Cols[j]
		local word = HatchLook.Word(banner, string.upper(pull.Rarity) .. "!", pull.Rarity, g and g.Banner.Word or 22, {
			Letters = lay.PC or roll.N == 1, ZIndex = 6, Measure = H.titleW,
		})
		-- (U9-2b look review 2, the owner's look bar: no soft round shapes) no violet aura behind a Secret pet: its starry
		-- backdrop and confetti stay. (review round 1) no Shell: the pet stands on the slab (or the phone's lip) on a flat
		-- contact shadow inside its frame under the model (it pops with the pet): two stepped rows (Row1 the wider, on the
		-- feet line; Row2 two units in on each side above it) in Sign.NavyLip at PET_SHADOW.A, placed in px (H.placeShadow)
		local pet = H.frame(col, "Pet", { ZIndex = 5 })
		local pop = Util.Create("UIScale", { Name = "Pop", Scale = 0, Parent = pet })
		local shadow = H.frame(pet, "Shadow", { ZIndex = 4 })
		for r = 1, 2 do
			H.frame(shadow, "Row" .. r, { BackgroundColor3 = Theme.Sign.NavyLip, BackgroundTransparency = K.LOOK.PET_SHADOW.A, ZIndex = 4 })
		end
		local stage = 0
		local okStage, st = pcall(PetBits.stage, pull.Key)
		if okStage and type(st) == "number" then
			stage = st
		end
		local view = CloudUI.PetViewport(pet, pull.Def, UDim2.fromScale(1, 1), {
			Spin = "spin", Excited = 1, Flap = 1.5, ZIndex = 5, Evolved = stage >= 1 and stage or nil, Detail = stage >= 1 and "Low" or nil,
		})
		roll.Views[#roll.Views + 1] = view
		local vf = view and view.Frame
		if vf and not vf:IsA("ViewportFrame") then
			vf = vf:FindFirstChildWhichIsA("ViewportFrame", true)
		end
		-- (U9-2b look review 2, the pitch's kit B rule: labels stop floating and become signs) the nameplate: the name and the
		-- note on one navy sign plank (the kit's navy sign: Sign.Navy, the GoldLip edge, the rarity on its lip), the name in
		-- the kit's gold and the note in stone, no outline or stroke on the plank (H.applyReveal sizes it round them)
		local plate = H.frame(col, "Plate", { BackgroundTransparency = 0, ZIndex = 4 })
		CloudUI.SignBlock(plate, "Navy", { EdgePx = 2, LipPx = lay.Kit == "Phone" and K.LOOK.PLATE.LipPhone or K.LOOK.PLATE.Lip, LipColor = HatchLook.RarityColor(pull.Rarity), Pad = false, Finish = false })
		local name = Theme.Label(pull.Def.Name, "Display", { Size = 18 })
		name.Name, name.ZIndex, name.TextColor3, name.TextTruncate, name.Parent = "Name", 5, Theme.Sign.Gold, Enum.TextTruncate.AtEnd, col
		-- (ZIndex 6 / 7 like the EvolvedRibbon: on a phone's x3 it sits on the pet frame's corner, over the pet's view)
		-- (roll-look) NEW! pops in at the chain's SIL + 0.4; (kit-b U9-2b) a flat gold kit B tag, square and untilted
		local new = HatchLook.Tag(col, "New", "NEW!", "Selected", { ZIndex = 6, Visible = pull.IsNew })
		local newPop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = new })
		if pull.IsNew and H.order(pull.Rarity) >= K.LOOK.SPARKLE.From then
			-- (U9-2b look review 2) a plus-shaped pixel sparkle (five unit cells: the H and V bars) on NEW!'s top-right corner,
			-- blinking twice after its pop (H.blink); hidden at rest
			local sp = H.frame(new, "Sparkle", { Visible = false, ZIndex = 8 })
			for _, nm in ipairs({ "H", "V" }) do
				H.frame(sp, nm, { BackgroundColor3 = K.LOOK.SPARKLE.Color, BackgroundTransparency = 0, ZIndex = 8 })
			end
		end
		local note = Theme.Label(EggStage.NoteText(pull, pull.Rarity, brief), "Body", { Size = 15 })
		note.Name, note.ZIndex, note.TextWrapped, note.TextColor3, note.Parent = "Note", 5, true, Theme.Sign.Stone, col
		-- (held-calls I8, Gemini's version) an x1 copy's job on its nameplate: the kit's green tag GARDEN HELPER on its own
		-- row under the note, the EVOLVED tag's size (H.applyReveal places it, the plate grows round it)
		local helper = nil
		if H.helperTag(pull, roll.N) then
			helper = HatchLook.Tag(col, "Helper", "GARDEN HELPER", "Primary", { ZIndex = 6 })
		end
		-- (held-calls I1, pick A) an x1 team offer's compare line on the sign, under the note (and the tag): the kit's pixel
		-- sword, "Power 2.14K ·" in stone, the gold "Stronger than <weakest>!" (an empty slot: the Power part alone)
		-- (K.ROWS.PowerLine lays it out). (Fable gate 2 round 1) A plain Frame, not a CanvasGroup (text drawn through a
		-- CanvasGroup's texture can look softer than the note right above it): the chain fades the words as it fades the
		-- note's, and the sword through its host label (Mark: PixelIcon.Host follows the label's TextTransparency). A line
		-- label's TextBounds (the face it draws) places the sign again when it changes (H.drawnChanged); so does the note's
		-- under an inline GARDEN HELPER tag (568x320: the tag stands after the note's drawn words)
		local line = nil
		if roll.N == 1 and roll.Offer and roll.Offer.Line then
			line = H.frame(col, "PowerLine", { ZIndex = 6 })
			for _, spec in ipairs({ { "Mark", Theme.Sign.Stone }, { "Power", Theme.Sign.Stone }, { "Than", Theme.Sign.Gold } }) do
				local l = Theme.Label("", "Body", { Size = 15 })
				l.Name, l.ZIndex, l.TextColor3, l.TextXAlignment, l.Parent = spec[1], 6, spec[2], Enum.TextXAlignment.Left, line
				if spec[1] ~= "Mark" then
					l:GetPropertyChangedSignal("TextBounds"):Connect(function()
						H.drawnChanged(roll, j)
					end)
				end
			end
		end
		if helper then
			note:GetPropertyChangedSignal("TextBounds"):Connect(function()
				H.drawnChanged(roll, j)
			end)
		end
		if stage >= 1 then
			-- (kit-b U9-2b) the evolved stage's tag, square and untilted; its words follow the room (H.applyReveal:
			-- "EVOLVED II", or "EVO II" on a phone's small corner tag). (kit-b gate U9 round 3: navy on the navy nameplate it
			-- showed only its gold edge) the kit's pink block, apart from NEW!'s gold
			local tag = HatchLook.Tag(col, "EvolvedRibbon", K.LOOK.EVOLVED[stage >= 2 and 2 or 1][1], "Gift", { ZIndex = 6 })
			tag:SetAttribute("Stage", stage >= 2 and 2 or 1)
		end
		-- the chain's fades: { object, property, its shown value } (the name and note: their text, classic stroke, outline)
		local fade = { { plate, "BackgroundTransparency", 0 }, { plate.SignEdge, "Transparency", 0 }, { plate.Lip, "BackgroundTransparency", 0 } }
		local texts = { name, note }
		if helper then
			-- (held-calls I8) the tag rises and fades in with the plate it sits on
			fade[#fade + 1] = { helper, "BackgroundTransparency", 0 }
			for _, part in ipairs({ helper:FindFirstChild("SignEdge"), helper:FindFirstChild("Lip") }) do
				fade[#fade + 1] = { part, part:IsA("UIStroke") and "Transparency" or "BackgroundTransparency", 0 }
			end
			texts[#texts + 1] = helper:FindFirstChild("Text")
		end
		if line then
			-- (Fable gate 2 round 1) the sword's host and the two labels, as the note (no CanvasGroup)
			for _, nm in ipairs({ "Mark", "Power", "Than" }) do
				texts[#texts + 1] = line:FindFirstChild(nm)
			end
		end
		for _, l in ipairs(texts) do
			fade[#fade + 1] = { l, "TextTransparency", 0 }
			fade[#fade + 1] = { l, "TextStrokeTransparency", l.TextStrokeTransparency }
			local outline = l:FindFirstChild("TextOutline")
			if outline then
				fade[#fade + 1] = { outline, "Transparency", outline.Transparency }
			end
		end
		roll.Cols[j] = {
			Root = col, Pet = pet, Pop = pop, Banner = banner, Word = word, Name = name, New = new, NewPop = newPop, Note = note, NoteFull = note.Text, View = vf, Fade = fade, Rest = {}, Plate = plate,
			Sil = H.order(pull.Rarity) >= K.LOOK.SIL.From, Helper = helper, PowerLine = line,
		}
	end
	-- the name / NEW! / note rise (spec 16.15): one NumberValue tweened 0 -> 1 drives every column (H.textIn)
	local textIn = Util.Create("NumberValue", { Name = "TextIn", Value = 1, Parent = reveal })
	roll.TextIn = textIn
	textIn:GetPropertyChangedSignal("Value"):Connect(function()
		H.textIn(roll, textIn.Value)
	end)
end

-- the stage's text widths in the Title face (the reveal word's letters)
function H.titleW(text, size)
	return H.textW(text, size, "Title")
end

-- (review round 2) a note too long for one line of its box breaks at its dots (each line whole phrases, the dot at the
-- break dropped): "1 of 4 Legendary pets" / "added to your pets", never a lone "pets" wrapped onto the second line
function H.fitNote(text, size, w)
	text = tostring(text or "")
	if H.textW(text, size, "Body") <= w then
		return text
	end
	local sep = " " .. DOT .. " "
	local parts, from = {}, 1
	while true do
		local a, b = text:find(sep, from, true)
		if not a then
			parts[#parts + 1] = text:sub(from)
			break
		end
		parts[#parts + 1] = text:sub(from, a - 1)
		from = b + 1
	end
	if #parts < 2 then
		return text
	end
	local lines, cur = {}, parts[1]
	for i = 2, #parts do
		local try = cur .. sep .. parts[i]
		if H.textW(try, size, "Body") <= w then
			cur = try
		else
			lines[#lines + 1] = cur
			cur = parts[i]
		end
	end
	lines[#lines + 1] = cur
	return table.concat(lines, "\n")
end

-- (roll-look) the name / NEW! / note at k (0 = 16 px low and clear .. 1 = at their layout places, shown)
function H.textIn(roll, k)
	roll.TextK = k
	local rise = (1 - k) * K.LOOK.CHAIN.TextRise
	for _, c in pairs(roll.Cols) do
		for key, at in pairs(c.Rest or {}) do
			c[key].Position = at + UDim2.fromOffset(0, rise)
		end
		for _, f in ipairs(c.Fade or {}) do
			f[1][f[2]] = 1 - k * (1 - f[3])
		end
	end
end

----------------------------------------------------------------------
-- applying the layout (snaps: called on build, on the reveal and after a resize)
----------------------------------------------------------------------
function H.apply()
	local roll, lay = S.Roll, S.Lay
	if not roll or not lay or not S.Content then
		return
	end
	S.Content.Position = UDim2.fromOffset(0, lay.Top)
	S.Content.Size = UDim2.fromOffset(lay.W, lay.H)
	S.Fit.Scale = lay.Scale
	local title = roll.UI.Title
	if title then
		H.place(title, 12, lay.Title.Y, lay.W - 24, lay.Title.H)
		title.TextSize = lay.Title.Size
		title.Visible = not roll.Revealed
		if roll.HeroBuilt then
			H.titleAlpha(roll, 0) -- (review round 1: gone once the egg has risen; a resize mid-rise ends the fade too)
		end
	end
	H.applyStrips(roll, lay)
	H.applyHero(roll, lay)
	H.applyReveal(roll, lay)
	H.applyBar(roll, lay)
end

function H.applyStrips(roll, lay)
	local g = lay.Strip
	local geo = H.cardGeo(lay)
	local rim = lay.Rim
	local band = (g.H - g.CellH) / 2
	local ew = HatchLook.TRACK_END.Px
	for j, st in pairs(roll.Strips) do
		H.place(st.Frame, g.X, g.Y[j], g.W, g.H)
		if st.Outer then
			H.place(st.Outer, -rim, -rim, g.W + 2 * rim, g.H + 2 * rim)
			-- the nails: a unit square centred in the rim's width at each corner (whole px)
			local u = math.min(lay.Unit, rim)
			local off = math.floor((rim - u) / 2)
			local ow, oh = g.W + 2 * rim, g.H + 2 * rim
			local at = { { off, off }, { ow - u - off, off }, { off, oh - u - off }, { ow - u - off, oh - u - off } }
			for i = 1, 4 do
				H.place(st.Outer:FindFirstChild("Nail" .. i), at[i][1], at[i][2], u, u)
			end
		end
		-- (look review) the ends: a flat navy-lip line each inside the frame, the rail's full height (no fade)
		H.place(st.EndL, 0, 0, ew, g.H)
		H.place(st.EndR, g.W - ew, 0, ew, g.H)
		if st.Geo ~= g then
			B.cells(roll, j)
		end
		-- the gold window round the landed cell's box + Pad a side, the dims beside it over the track
		st.Win:Style({ Stroke = geo.Win, Notch = geo.Notch })
		st.Win:Place(g.W / 2 - g.CellW / 2 - geo.Pad, band - geo.Pad, g.CellW + 2 * geo.Pad, g.CellH + 2 * geo.Pad, g.W, g.H)
		R.cells(roll, j, st.C or K.START_CELL)
	end
end

function H.applyHero(roll, lay)
	local cr = lay.Crack
	if roll.Spot then
		-- one light cone from above the word onto the pedestal(s)
		local w = K.SPOT * cr.E + (roll.N > 1 and (cr.Cx[3] - cr.Cx[1]) or 0)
		w = math.min(w, lay.W - 8)
		local y = math.max(0, cr.WordY - 0.2 * cr.E)
		H.place(roll.Spot, lay.W / 2 - w / 2, y, w, cr.EggY + cr.E + 0.6 * cr.PedH - y)
		roll.Spot.Visible = not roll.Revealed
	end
	for j, e in pairs(roll.Eggs) do
		local cx = cr.Cx[j]
		local eggY = cr.EggY
		if e.Egg and e.Egg.Parent then
			-- the egg stands on its foot (AnchorPoint 0.5, 1): the push-in grows it upward, never into the pedestal
			H.sizeEgg(e.Egg, cr.E)
			e.Egg.Position = UDim2.fromOffset(cx, eggY + cr.E)
			e.Pop.Scale = 1
			e.Egg.Rotation = 0
			e.Egg.Visible = e.State == "Rise" or e.State == "Crack"
		end
		if e.Ring then
			-- (roll-look) never past the screen's edge (a portrait x3's outer columns)
			e.Ring:Place(cx, eggY + cr.E / 2, math.min(K.RING * cr.E, 2 * math.min(cx, lay.W - cx)))
		end
		if e.Back then
			H.placeBack(e.Back, cx, eggY + cr.E / 2, K.LOOK.BACK.Size * cr.E, lay.Unit)
		end
		if e.Holder and e.Holder.Parent then
			if e.State == "Crack" and e.HolderSize ~= cr.E then
				e.Holder:Destroy()
				e.Holder = nil
				B.halves(roll, j)
			elseif e.State ~= "Crack" and e.HolderSize ~= cr.E then
				e.Holder.Visible = false
			end
		end
		if e.Ped then
			-- (roll-look) the box is anchored at its top centre (the egg's foot); (U9-2b look review 2) the slab on whole px:
			-- its centre a whole px, its width even
			if roll.Revealed and lay.Cols[j] then
				local p = lay.Cols[j].Ped -- (in Content's space: Hero fills Content)
				H.place(e.Ped, math.floor(p.X + p.W / 2), math.floor(p.Y), H.even(p.W), math.floor(p.H))
				H.pedLook(e.Ped, p.H < 20)
			else
				H.place(e.Ped, math.floor(cx), math.floor(eggY + cr.E), H.even(cr.PedW), math.floor(cr.PedH))
				H.pedLook(e.Ped, false)
			end
		end
	end
	H.placeWord(roll, lay)
	-- the rays: round the last egg that burst (or the egg of Gemini's tweak), or behind the best pet on the reveal
	if roll.Rays then
		local at = roll.RaysAt or roll.TweakRays
		if roll.Revealed then
			local g = lay.Cols[roll.Best]
			if g then
				roll.Rays:Place(g.X + g.Pet.X + g.Pet.S / 2, g.Y + g.Pet.Y + g.Pet.S / 2, 2.2 * g.Pet.S)
			end
		elseif at then
			roll.Rays:Place(cr.Cx[at], cr.EggY + cr.E / 2, K.RAYS * cr.E)
		end
	end
end

-- the crack word, centred over the hero, as wide as its text
function H.placeWord(roll, lay)
	local word = roll.UI.Crack
	if word and lay then
		local cr = lay.Crack
		-- (playtest 2026-11-28 C30) a word wider than the screen's room shrinks to fit it: "LEGENDARY EGG!" at 40 px ran
		-- out of its clamped box to within 5 px of both edges at 360x640
		local size, tw = cr.WordH, H.textW(word.Text, cr.WordH, "Title")
		local room = lay.W - 24 - 40
		if tw > room and tw > 0 then
			size = math.max(12, math.floor(cr.WordH * room / tw))
			tw = H.textW(word.Text, size, "Title")
		end
		if roll.CrackWord then
			roll.CrackWord:SetSize(size) -- (the outline follows the size)
		else
			word.TextSize = size
		end
		local w = math.min(lay.W - 24, tw + 40)
		H.place(word, (lay.W - w) / 2, cr.WordY, w, cr.WordH)
	end
end

-- the pedestal's look: the slab on its foot (U9-2b look review 2: HatchLook.Plinth), or the slab alone filling the box as
-- the thin lip a phone's reveal pet stands on; laid out again at every call (the box's size changes at the reveal)
function H.pedLook(ped, lip)
	ped:SetAttribute("Lip", lip)
	HatchLook.PlinthLip(ped, lip)
end

-- (U9-2b look review 2) the pet's flat contact shadow in its frame (s px): Row1 PET_SHADOW.W of the frame wide (even
-- units), one unit tall, its bottom on the feet line (PET_FOOT); Row2 two units in on each side, on top of it
function H.placeShadow(shadow, s, u)
	if not shadow then
		return
	end
	local w = math.max(6 * u, 2 * u * math.floor(K.LOOK.PET_SHADOW.W * s / (2 * u) + 0.5))
	local foot = H.feet(s)
	H.place(shadow, (s - w) / 2, foot - 2 * u, w, 2 * u)
	H.place(shadow:FindFirstChild("Row1"), 0, u, w, u)
	H.place(shadow:FindFirstChild("Row2"), 2 * u, 0, w - 4 * u, u)
end

-- the pet's feet line in its s px frame (K.LOOK.PET_FOOT, on a whole px: the contact shadow's bottom and a phone lip's top)
function H.feet(s)
	return math.floor(K.LOOK.PET_FOOT * s)
end

-- a px size made even (a box centred on a whole px keeps whole edges)
function H.even(v)
	return 2 * math.floor(v / 2 + 0.5)
end

-- (U9-2b look review 2) the nameplate round the name row (rowX, rowW: the name and the tags in it) and the note's lines
-- (in a box nx, nw wide: centred, or left-aligned in a row layout): PLATE.Pad px of plank round the words a side, Top px
-- over the name's glyphs, the lip under the note; whole px
K.LOOK.PLATE = { Pad = 12, PadPhone = 8, Top = 2, Lip = 5, LipPhone = 4 }
-- the note's text bottom in its box: one line centred (1.15 x its size), more lines down to the box's bottom
function H.noteBottom(c, g)
	local lines = 0
	for _ in string.gmatch(c.Note.Text .. "\n", "(.-)\n") do
		lines = lines + 1
	end
	local noteH = math.min(g.NoteH, lines * g.NoteSize * 1.15)
	return lines > 1 and (g.NoteY + g.NoteH) or (g.NoteY + (g.NoteH + noteH) / 2)
end

-- (held-calls I8 / I1) the nameplate's rows (g.Rows, L.rows) under the note's text, each Gap px (at least) under the one above and
-- centred on the note's box (left-aligned in a row layout), on whole px; each row sizes its own parts first (K.ROWS) and
-- rises with the text (c.Rest). (fix round) A row marked Inline (L.reveal1Side: a short column's GARDEN HELPER tag) stands
-- 8 px after the note's one line, the note and the tag one centred group (the note's box moves left by half the tag and
-- its gap: NoteShift), the tag on the line's middle; a row marked Hidden stays hidden (no room). -> { Bottom, Left, Right,
-- NoteShift } of the rows, or nil without one
K.ROWS = {}
function H.placeRows(c, g, lay, nx, nw)
	if not g.Rows or #g.Rows == 0 then
		return nil
	end
	local y = H.noteBottom(c, g)
	local box = { Bottom = y, Left = math.huge, Right = -math.huge, NoteShift = 0 }
	c.Drawn = {} -- (Fable gate 2 round 1) the drawn widths this layout placed words by (H.drawnChanged compares them)
	for _, row in ipairs(g.Rows) do
		local o = c[row.Name]
		local size = o and K.ROWS[row.Name]
		if o and row.Hidden then
			o.Visible = false
		elseif size then
			o.Visible = true -- (Fable gate 2 round 1) shown before its maker reads its labels' TextBounds
			local w = math.min(nw, size(c, o, lay, row, nw))
			local x
			if row.Inline and c.Note then
				-- (Fable gate 2 round 1, the live-measure finding) 8 px after the note's DRAWN words (H.drawnW: its TextBounds),
				-- whole px up. Fix round 1 took H.textW, the Enum font's measure: the note draws wider (Nunito ExtraBold), so the
				-- tag stood 2.6 to 4.5 px after the words. The group (the note, 8 px, the tag) stays centred on the column: the
				-- note's box moves left by half the tag and its gap, whatever the note's drawn width
				local shift = math.floor((8 + w) / 2 + 0.5)
				H.placeWhole(c.Note, nx - shift, g.NoteY, nw, g.NoteH)
				local tw = H.drawnW(c.Note, g.NoteSize, "Body")
				c.Drawn[c.Note] = tw
				box.NoteShift = shift
				x = math.ceil(math.floor(nx - shift + 1e-6) + (math.ceil(nw - 1e-6) + tw) / 2 + 8 - 1e-6)
				local ty = math.floor(g.NoteY + (g.NoteH - row.H) / 2 + 1e-6)
				H.placeWhole(o, x, ty, w, row.H)
				y = math.max(y, ty + math.ceil(row.H - 1e-6) + (row.Edge or 0))
			else
				-- (fix round) never closer than Gap to the words above: a whole px rounded down had taken up to 1 px of it.
				-- (fix round 1) the row reaches its drawn edge under its box (row.Edge: the tag's kit stroke)
				x = math.floor((g.Row and nx or (nx + (nw - w) / 2)) + 1e-6)
				y = math.ceil(y + row.Gap - 1e-6)
				H.placeWhole(o, x, y, w, row.H)
				y = y + math.ceil(row.H - 1e-6) + (row.Edge or 0)
			end
			o.Visible = true
			c.Rest[row.Name] = o.Position
			box.Bottom, box.Left, box.Right = y, math.min(box.Left, x), math.max(box.Right, x + math.ceil(w - 1e-6))
		end
	end
	return box.Left < math.huge and box or nil
end

-- the GARDEN HELPER tag: the EVOLVED tag's words and height (H.applyReveal's ribbonSize / rh), its words' width + its pad
function H.helperW(lay)
	local size = lay.PC and H.px(lay, 20) or 15
	return math.ceil(H.wideW("GARDEN HELPER", size, "Tag") + (lay.PC and H.px(lay, 28) or 14))
end
function K.ROWS.Helper(_, o, lay, row)
	local text = o:FindFirstChild("Text")
	if text then
		text.TextSize = lay.PC and H.px(lay, 20) or 15
	end
	return H.helperW(lay)
end

-- (held-calls I1) the names the compare line may give the weakest team pet, longest first: its display name, its base
-- name (PetsController.BaseName: a Golden / Rainbow copy its pet's name) and that name's first words as initials, the
-- last whole ("S. Unicorn"); never a cut word. (fix round 1) The initials go one word at a time, as the phone card's
-- H.cardName takes them ("S. Fang Hydra", then "S. F. Hydra")
function H.thanNames(offer)
	local out, seen = {}, {}
	local function add(n)
		if type(n) == "string" and n ~= "" and not seen[n] then
			seen[n] = true
			out[#out + 1] = n
		end
	end
	add(offer.WeakestName)
	local pets = H.pets()
	if pets and type(pets.BaseName) == "function" and offer.WeakestKey then
		local ok, _, base = pcall(pets.BaseName, offer.WeakestKey)
		if ok then
			add(base)
		end
	end
	local words = {}
	for w in tostring(out[#out] or ""):gmatch("%S+") do
		words[#words + 1] = w
	end
	for keep = #words - 1, 1, -1 do
		local parts = {}
		for i = 1, #words - keep do
			parts[i] = words[i]:sub(1, 1) .. "."
		end
		for i = #words - keep + 1, #words do
			parts[#parts + 1] = words[i]
		end
		add(table.concat(parts, " "))
	end
	return out
end

-- (held-calls I1, pick A) the compare line in a row nw px wide at the note's size: the snapped pixel sword (PixelIcon,
-- redrawn when its size changes), 6 px, the Power part ("Power 2.14K ·"; a phone "2.14K ·"), a space and the gold
-- "Stronger than <name>!" in the first of its forms that fits (H.thanNames, then "Stronger!"; a PC drops its "Power"
-- word before the name goes: the names are the outer loop); an empty slot shows the Power part alone. -> its width.
-- (Fable gate 2 round 1, the live-measure finding) every part is placed by its DRAWN width (H.drawnW: the label's own
-- TextBounds, the face the engine draws), never aligned to a measured end. Fix round 1 right-aligned both labels to ends
-- worked out from H.textW (Builder Sans Bold, 1:1), and the labels draw Nunito ExtraBold, up to 1.19 x as wide: the
-- extra width grew left, into the sword (4.4 px at 1080p) and onto the dot (0 px with a long name). Now: the sword at 0;
-- the Power words left-aligned at sword + 6; the gold words left-aligned a space after the Power words' drawn end; the
-- line's box the drawn extent (the row centres it, the plate reaches round it); each form's fit by the same drawn widths
-- + 4. Whole px
function K.ROWS.PowerLine(c, o, lay, row, nw)
	local offer = S.Roll and S.Roll.Offer
	if not offer then
		return 0
	end
	local size = c.Note.TextSize
	local px = PixelIcon.Snap(size * 0.9)
	local mark, pw, than = o:FindFirstChild("Mark"), o:FindFirstChild("Power"), o:FindFirstChild("Than")
	H.placeWhole(mark, 0, math.floor((row.H - px) / 2), px, px)
	-- the sword hosted in its label: it follows the label's TextTransparency (the chain's fade); redrawn when px changes
	PixelIcon.Set(mark, "sword", px, Theme.Sign.Stone)
	local num = Theme.Short(offer.Power)
	local prefixes = lay.PC and { "Power " .. num, num } or { num }
	local lead = px + 6
	local space = math.max(3, math.floor(size * 0.3))
	pw.TextSize, than.TextSize = size, size
	pw.TextXAlignment, than.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
	local function drawn(label, text)
		label.Text = text
		return H.drawnW(label, size, "Body")
	end
	local pick = nil
	if offer.WeakestKey == nil then
		pick = { prefixes[1] }
	else
		than.Visible = true
		local thans = {}
		for _, n in ipairs(H.thanNames(offer)) do
			thans[#thans + 1] = "Stronger than " .. n .. "!"
		end
		thans[#thans + 1] = "Stronger!"
		-- (fix round 1) names outer, prefixes inner: the "Power" word goes before the name is shortened
		for _, t in ipairs(thans) do
			for _, pre in ipairs(prefixes) do
				if pick == nil and lead + drawn(pw, pre .. " " .. DOT) + space + drawn(than, t) + 4 <= nw then
					pick = { pre .. " " .. DOT, t }
				end
			end
		end
		pick = pick or { prefixes[#prefixes] .. " " .. DOT, thans[#thans] }
	end
	c.Drawn = c.Drawn or {}
	local d1 = drawn(pw, pick[1])
	c.Drawn[pw] = d1
	H.placeWhole(pw, lead, 0, d1, row.H)
	local w = math.ceil(lead + d1 - 1e-6)
	if pick[2] then
		local d2 = drawn(than, pick[2])
		local x2 = math.floor(lead + d1 + space + 0.5)
		than.Visible = true
		c.Drawn[than] = d2
		H.placeWhole(than, x2, 0, d2, row.H)
		w = math.ceil(x2 + d2 - 1e-6)
	else
		than.Text, than.Visible = "", false
		c.Drawn[than] = nil
	end
	return w
end

-- (Fable gate 2 round 1) a line label's TextBounds changed (or the note's under an inline tag): its face loaded after the
-- first layout, or the engine laid it out again. Once the running layout is done (task.defer: the row maker sets each
-- form's text while it fits them), the sign is placed again if a drawn width now differs from the one its layout used
-- (c.Drawn) by more than half a px; one deferred check a column at a time
function H.drawnChanged(roll, j)
	local c = roll and roll.Cols and roll.Cols[j]
	if not c or c.DrawnQueued then
		return
	end
	c.DrawnQueued = true
	task.defer(function()
		c.DrawnQueued = nil
		if roll ~= S.Roll or not roll.Revealed or not S.Lay then
			return
		end
		for label, used in pairs(c.Drawn or {}) do
			if label.Parent and label.Visible and label.Parent.Visible and math.abs(H.drawnW(label, label.TextSize, "Body") - used) > 0.5 then
				H.applyReveal(roll, S.Lay)
				return
			end
		end
	end)
end

function H.placePlate(c, g, lay, rowX, rowW, nx, nw, rows)
	local plate = c.Plate
	if not plate then
		return
	end
	local pl = K.LOOK.PLATE
	local phone = lay.Kit == "Phone"
	local pad = phone and pl.PadPhone or H.px(lay, pl.Pad)
	local lip = phone and pl.LipPhone or pl.Lip
	local note = c.Note
	local noteW = 0
	for line in string.gmatch(note.Text .. "\n", "(.-)\n") do
		noteW = math.max(noteW, H.textW(line, g.NoteSize, "Body"))
	end
	noteW = math.min(nw, math.ceil(noteW))
	-- (Fable gate 2 round 1) under an inline GARDEN HELPER tag (568x320) the note and the tag are one group placed by the
	-- note's DRAWN width (H.placeRows): the plate takes the note at that width too, so it reaches round the group evenly
	-- (by the Enum font's measure its left edge stood 2 px in from the drawn words and the plate sat right of the line)
	local drawnNote = rows and rows.NoteShift ~= 0 and c.Drawn and c.Drawn[note]
	if drawnNote then
		noteW = math.min(nw, drawnNote)
	end
	local noteX = (g.Row and nx or (nx + (nw - noteW) / 2)) - (rows and rows.NoteShift or 0)
	local left = math.min(rowX, noteX) - pad
	local right = math.max(rowX + rowW, noteX + noteW) + pad
	-- the words' own rows: the name's glyphs in its box, the note's lines from the top of its box (Center: centred)
	local nameTop = g.NameY + (g.NameH - g.NameSize) / 2
	local noteBottom = H.noteBottom(c, g)
	if rows then
		-- (held-calls I8 / I1) the rows under the note: the plate reaches round them
		left, right = math.min(left, rows.Left - pad), math.max(right, rows.Right + pad)
		noteBottom = rows.Bottom
	end
	local top = nameTop - pad / 2 - pl.Top
	local bottom = noteBottom + pad / 2 + lip
	left, right = math.max(0, left), math.min(g.W, right)
	H.placeWhole(plate, left + 2, top + 2, right - left - 4, bottom - top - 4) -- (its 2 px edge outside the frame)
end

function H.applyReveal(roll, lay)
	if not roll.Revealed then
		return
	end
	for j, c in pairs(roll.Cols) do
		local g = lay.Cols[j]
		if g then
			H.placeWhole(c.Root, g.X, g.Y, g.W, g.H) -- (look review: the chrome inside it on whole px)
			local banner, word = c.Banner, c.Word
			local wordRight = nil -- (U9-2b look review 2) the word's right edge: a row layout's evolved tag sits after it
			if word then
				-- (roll-look) the word at its layout size (a landscape phone's right column: down to WordMin when it is long)
				local maxW = g.Banner.MaxW or (g.W - 24)
				local size = g.Banner.Word
				word:SetSize(size)
				if g.Banner.WordMin and word:Width() > maxW - 8 then
					size = math.max(g.Banner.WordMin, math.floor(size * (maxW - 8) / word:Width()))
					word:SetSize(size)
				end
				local bw = math.min(math.max(g.Banner.Min, word:Width() + g.Banner.Pad), maxW)
				if g.Banner.Left then
					-- (U9-2b look review 2) a left-aligned row: the word's own width from Banner.X, so the word, the name and the
					-- note share one left edge (centred in a 120 px box it gave three)
					bw = math.min(math.ceil(word:Width()), maxW)
				end
				local bx = g.Banner.Left and g.Banner.X or (g.Banner.CX and (g.Banner.CX - bw / 2)) or (g.W - bw) / 2
				H.placeWhole(banner, bx, g.Banner.Y, bw, g.Banner.H)
				wordRight = math.floor(bx) + math.ceil(bw)
				-- (its glow stays on the screen: the room above the word's top and to the nearer side, in Content's px)
				local top, cx = g.Y + g.Banner.Y + (g.Banner.H - size) / 2, g.X + bx + bw / 2
				word:Place(bw / 2, (g.Banner.H - size) / 2, { Up = math.max(0, top - 1), Half = math.max(0, math.min(cx, lay.W - cx) - 1) })
			end
			-- (U9-2b look review 2) the pet frame centred on a whole px, its side even: its flat shadow's rows on whole px
			local ps = H.even(g.Pet.S)
			H.place(c.Pet, math.floor(g.Pet.X + g.Pet.S / 2), math.floor(g.Pet.Y + g.Pet.S / 2), ps, ps)
			c.Pet.AnchorPoint = Vector2.new(0.5, 0.5)
			H.placeShadow(c.Pet:FindFirstChild("Shadow"), ps, lay.Unit)
			-- the name (+ NEW!) row, then the note
			local name, new, note = c.Root:FindFirstChild("Name"), c.Root:FindFirstChild("New"), c.Root:FindFirstChild("Note")
			local ribbon = c.Root:FindFirstChild("EvolvedRibbon")
			local ribbonText = ribbon and ribbon:FindFirstChild("Text")
			local ribbonSize = lay.PC and H.px(lay, 20) or 15
			local rh = lay.PC and H.px(lay, 36) or 24
			local nx, nw = g.NameX or 12, g.NameW or (g.W - 24)
			local nameW = H.textW(name.Text, g.NameSize, "Display") + 8
			-- (U9-2b look review 2) Corner "Fit" (a phone's x3): NEW! after the name while the row holds both, else the pet
			-- frame's corner
			local corner = g.New.Corner == true
			if g.New.Corner == "Fit" then
				corner = new ~= nil and new.Visible and nameW + g.New.W + 8 > nw
			end
			local newW = (new and new.Visible and not corner) and (g.New.W + 8) or 0
			-- (review round 2) the Evolved ribbon: a sticker in the name row after NEW! (name, NEW!, Evolved centred together)
			-- wherever NEW! sits in that row and the whole name still fits beside them (PC, a landscape phone's x1); else on
			-- PC the model's shoulder (the frame's corner hung in the empty sky: the model fills only 1 / 1.2 of its frame)
			-- and on a phone's x3 / portrait a small tag on the pet frame's top-right corner (its text's width, at most 0.75
			-- of the frame), NEW! on the bottom-left one (never stacked over the pet's head). (kit-b U9-2b review) the tag is
			-- never narrower than its words (the label fills the tag, nothing clips it): on PC it grows past 0.36 of the pet
			-- (the shoulder has the sky beside it); a phone's tag keeps 4 px a side at the least, and a corner tag whose cap
			-- cannot hold the words takes the short form ("EVO II")
			local rw, ribW, inRow, wordLine = 0, 0, false, false
			if ribbon then
				local forms = K.LOOK.EVOLVED[ribbon:GetAttribute("Stage") == 2 and 2 or 1]
				local words = forms[1]
				local ww = H.textW(words, ribbonSize, "Tag")
				local tw = ww + (lay.PC and H.px(lay, 28) or 14)
				rw = lay.PC and math.max(tw, math.min(H.px(lay, 150), 0.36 * g.Pet.S)) or math.max(ww + 8, math.min(96, tw))
				-- (U9-2b look review 2) a portrait row: on the word's line after the word when it fits there
				wordLine = g.Row == true and wordRight ~= nil and wordRight + 8 + rw <= g.W
				inRow = not wordLine and not corner and nameW + newW + rw + 8 <= nw
				ribW = inRow and (rw + 8) or 0
				if not inRow and not wordLine and not lay.PC then
					local cap = math.min(96, 0.75 * g.Pet.S)
					if ww + 8 > cap then
						words = forms[2]
						ww = H.textW(words, ribbonSize, "Tag")
					end
					rw = math.max(ww + 8, math.min(cap, ww + 14))
				end
				if ribbonText and ribbonText.Text ~= words then
					ribbonText.Text = words
				end
			end
			local textW = math.min(nw - newW - ribW, nameW)
			local rowX = g.Row and nx or (nx + (nw - textW - newW - ribW) / 2)
			name.TextSize = g.NameSize
			-- (look review: whole px) the row's start and every tag in it on whole px (the tags' mitred edges were on 0.18 px)
			rowX = math.floor(rowX)
			textW = math.ceil(textW)
			H.placeWhole(name, rowX, g.NameY, textW, g.NameH)
			if new then
				if corner then
					-- (review round 3) on the pet frame's corner, the name keeps its whole row; (review round 2) the bottom-left
					-- corner, hanging up to 14 px off the frame into the column (clear of the ribbon on the top-right, and of
					-- the pet's head: the two stacked over the head covered most of a 110 px pet)
					local hang = math.min(14, g.Pet.X)
					H.placeWhole(new, g.Pet.X - hang, g.Pet.Y + 0.62 * g.Pet.S, g.New.W, g.New.H)
				else
					H.placeWhole(new, rowX + textW + 8, g.NameY + (g.NameH - g.New.H) / 2, g.New.W, g.New.H)
				end
				new.Rotation = 0 -- (kit-b U9-2b) a kit B tag sits square (no sticker tilt)
			local sp = new:FindFirstChild("Sparkle")
			if sp then
				-- its centre cell on the tag's top-right corner (whole units of the screen's pixel)
				local u = lay.Unit
				H.place(sp, math.ceil(g.New.W) - u, -2 * u, 3 * u, 3 * u)
				H.place(sp:FindFirstChild("H"), 0, u, 3 * u, u)
				H.place(sp:FindFirstChild("V"), u, 0, u, 3 * u)
			end
				local t = new:FindFirstChild("Text")
				if t then
					t.TextSize = g.New.Size
				end
			end
			note.TextSize = g.NoteSize
			note.TextXAlignment = g.Row and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
			note.Text = H.fitNote(c.NoteFull or note.Text, g.NoteSize, nw)
			H.placeWhole(note, nx, g.NoteY, nw, g.NoteH)
			H.placePlate(c, g, lay, rowX, textW + newW + (inRow and ribW or 0), nx, nw, H.placeRows(c, g, lay, nx, nw))
			if ribbon then
				if wordLine then
					H.placeWhole(ribbon, wordRight + 8, g.Banner.Y + (g.Banner.H - rh) / 2, rw, rh)
				elseif inRow then
					H.placeWhole(ribbon, rowX + textW + newW + 8, g.NameY + (g.NameH - rh) / 2, rw, rh)
				elseif lay.PC then
					-- the model's shoulder (it fills 1 / 1.2 of the frame, centred), not the frame's empty corner; a tag wider
					-- than the room right of it moves in to end inside the column
					H.placeWhole(ribbon, math.min(g.Pet.X + 0.62 * g.Pet.S, g.W - math.ceil(rw)), g.Pet.Y + 0.2 * g.Pet.S, rw, rh)
				else
					H.placeWhole(ribbon, g.Pet.X + g.Pet.S - math.ceil(rw), g.Pet.Y + 0.12 * g.Pet.S, rw, rh) -- inside the pet frame, clear of the banner
				end
				if ribbonText then
					ribbonText.TextSize = ribbonSize
				end
			end
			c.Pop.Scale = roll.PopDone and 1 or c.Pop.Scale
			-- (roll-look) the rest places the chain's rise ends at (H.textIn)
			c.Rest.Name, c.Rest.New, c.Rest.Note, c.Rest.Plate = name.Position, new and new.Position or nil, note.Position, c.Plate and c.Plate.Position or nil
		end
	end
	if roll.TextK and roll.TextK < 1 then
		H.textIn(roll, roll.TextK)
	end
end

function H.applyBar(roll, lay)
	local bar = roll.Revealed and lay.BarReveal or lay.BarRoll
	H.placeWhole(roll.UI.Bar, 0, bar.Y, lay.W, bar.H) -- (look review: the planks and chips on whole px)
	local P = lay.P
	local phone = lay.Kit == "Phone"
	-- (roll-look) the chips' text with the chevrons, the chips' and pills' sizes of this layout; (review round 2) a chip
	-- packed narrower than its words takes the next shorter form ("Tap to close ››", then "Close ››"), never an ellipsis
	local verb = roll.Revealed and "close" or "skip"
	local skipIt = bar.Items.Skip
	-- (kit-b U9-2b review) the label's own box (the block sits its edge inside the tap box): HatchLook.ChipRoom
	local room = skipIt and HatchLook.ChipRoom(skipIt.w, false, phone) or math.huge
	local forms = { "Tap to " .. verb .. " " .. K.LOOK.CHEVRONS, verb:sub(1, 1):upper() .. verb:sub(2) .. " " .. K.LOOK.CHEVRONS }
	if lay.PC then
		table.insert(forms, 1, "Tap anywhere to " .. verb .. " " .. K.LOOK.CHEVRONS)
	end
	-- (a chip at its preferred width is sized for its full words: only a packed, narrower chip measures)
	local pref = (roll.Revealed and P.Bar.SkipReveal or P.Bar.Skip)[1]
	local chipText = forms[#forms]
	for i, form in ipairs(forms) do
		if (i == 1 and skipIt and skipIt.w >= pref - 0.5) or H.textW(form, P.Bar.ChipText, "Label") <= room then
			chipText = form
			break
		end
	end
	HatchLook.SetChipText(roll.UI.Skip, chipText)
	HatchLook.SizeChip(roll.UI.Skip, P.Bar.ChipText, phone)
	HatchLook.SizeChip(roll.UI.Fast, P.Bar.FastText, phone)
	for _, btn in ipairs(roll.UI.Pills) do
		HatchLook.SizePill(btn, P.Bar.Text, phone, P.Bar.Coin)
	end
	for _, name in ipairs({ "Skip", "FastHatch", "SpinAgain", "PutTeam", "Done" }) do
		local o = roll.UI.Bar:FindFirstChild(name)
		local it = bar.Items[name]
		if o then
			o.Visible = it ~= nil
			if it then
				H.placeWhole(o, it.x, it.y, it.w, it.h)
				-- the pills rise PillsRise px into place, less where the screen's bottom edge is nearer (never off it)
				roll.UI.Rise[name] = math.max(0, math.min(K.LOOK.CHAIN.PillsRise, lay.H - (bar.Y + it.y + it.h) - 1))
			end
		end
	end
	H.paintFast(roll)
	roll.AgainKey = nil -- (the sizes above changed: SPIN AGAIN measures and fits its chip again)
	H.refreshAgain()
	if roll.PillK then
		H.pillsIn(roll, roll.PillK)
	end
end

-- SPIN AGAIN: the same roulette, currency and spins; disabled with the reason when it cannot be paid or is locked, and
-- (review round 2) SPIN AGAIN and DONE both disabled until the reveal is armed (H.armed: the label and price stay)
function H.refreshAgain()
	local roll = S.Roll
	if not roll then
		return
	end
	local armed = H.armed()
	roll.Armed = armed
	local btn = roll.UI.Again
	local roulette = roll.Roulette
	local price = roulette and H.price(roulette, roll.Currency) * roll.N or 0
	local reason = nil
	if not roulette then
		reason = "none"
	elseif H.inMatch() then
		reason = "Shop closed"
	elseif not H.spinOpen(roll.Currency) then
		reason = "Locked" -- (lobby-shop 16.12: a token spin too, as the server refuses it while not "Allowed"; Store on only)
	elseif H.balance(roll.Currency) < price then
		reason = roll.Currency == "Gems" and "Not enough Gems" or "Not enough Tokens"
	end
	-- (review round 2) R.advance refreshes every 8 heartbeats for the whole reveal: nothing is looked up, measured or
	-- written again while what the pills show is the same (H.applyBar clears the key: a layout's sizes changed)
	local iconOnly = S.Lay ~= nil and S.Lay.AgainIcon == true
	-- (fix round 1) the reason, for a tap on the coin-and-price form (H.againTap: it has no room for the words)
	roll.AgainWhy = (reason ~= nil and reason ~= "none") and reason or nil
	local key = table.concat({ tostring(armed), tostring(S.Pending), reason or "", tostring(price), tostring(roll.TeamState), tostring(iconOnly) }, "|")
	if roll.AgainKey == key then
		return
	end
	roll.AgainKey = key
	local done = roll.UI.Done
	if done and done.Parent then
		CloudUI.SetDisabled(done, not armed)
	end
	-- (held-calls I1) Put in team arms with the others; it waits (disabled) while its TeamSet has no answer. (fix round 1)
	-- and while a Spin again waits for its answer: the next roll's offer is read against the team the player has, and a
	-- TeamSet landing after that roll's sync would make it stale (its tap could throw out the pet just put in)
	local team = roll.UI.Team
	if team and team.Parent then
		CloudUI.SetDisabled(team, not armed or S.Pending or roll.TeamState == "Wait")
	end
	if not btn or not btn.Parent then
		return
	end
	if not roulette then
		btn.Visible = false
		return
	end
	local parts = roll.UI.PillParts and roll.UI.PillParts[1] or nil
	local lbl = roll.UI.AgainLabel
	lbl.Text = reason or ((roll.N > 1) and "Spin again x3" or "Spin again")
	local priceText = (S.Lay and S.Lay.PC) and Util.Commas(price) or Theme.Short(price)
	local chipW, labelW = 0, 0
	if iconOnly then
		-- (held-calls I1) a short landscape phone's three planks in one row: SPIN AGAIN its coin and price alone (a reason
		-- greys it: the words have no room there)
		lbl.Text = ""
		priceText = Theme.Short(price)
		chipW = HatchLook.FitPill(btn, 0, H.textW(priceText, roll.UI.AgainPrice.TextSize, "Button"), parts)
	elseif reason == nil then
		-- (review round 3) measured with the real fonts (TextService): a label that would not fit beside the price takes the
		-- short price ("3K"); (look review) the coin and the price inline after the label, like the Shop's Spin (Button role)
		labelW = H.textW(lbl.Text, lbl.TextSize, "Button")
		local fits
		chipW, fits = HatchLook.FitPill(btn, labelW, H.textW(priceText, roll.UI.AgainPrice.TextSize, "Button"), parts)
		if not fits then
			priceText = Theme.Short(price)
			chipW = HatchLook.FitPill(btn, labelW, H.textW(priceText, roll.UI.AgainPrice.TextSize, "Button"), parts)
		end
	end
	roll.UI.AgainPrice.Text = priceText
	HatchLook.SetPillChip(btn, chipW, parts, labelW) -- (a reason: no price, the label takes the whole pill)
	CloudUI.SetDisabled(btn, reason ~= nil or S.Pending or not armed)
end

----------------------------------------------------------------------
-- the phase runner (one Heartbeat while the stage shows)
----------------------------------------------------------------------
function R.phaseAt(roll, t)
	local s = roll.Sched
	if t < s.IntroEnd then
		return "Intro"
	elseif roll.HasStrip and t < s.StripEnd then
		return "Strip"
	elseif roll.HasStrip and t < s.LandEnd then
		return "Land"
	elseif t < s.RiseEnd then
		return "Rise"
	elseif t < s.BurstAt[roll.N] then
		return "Crack"
	elseif t < s.RevealAt then
		return "Burst"
	end
	return "Reveal"
end

-- lays the strip's cells out with the pointer over position c (cell i spans i-1 .. i); at most 12 cells intersect
function R.cells(roll, j, c)
	local st = roll.Strips[j]
	local g = st and st.Geo
	if not g then
		return
	end
	st.C = c
	local half = g.W / 2
	local rarities = roll.Pulls[j].Rarities or {}
	local used = st.Used or {} -- (one table per strip, cleared each frame: no per-frame garbage)
	st.Used = used
	for slot in pairs(used) do
		used[slot] = nil
	end
	local first = math.max(1, math.floor(c - half / g.Step) - 1)
	local last = math.min(K.STRIP_LEN, math.ceil(c + half / g.Step) + 1)
	for i = first, last do
		local x = half + (i - 1 - c) * g.Step + (g.Step - g.CellW) / 2
		if x + g.CellW > 0 and x < g.W then
			local slot = ((i - 1) % (st.Slots or K.MAX_CELLS)) + 1
			local cell = st.Cells[slot]
			if cell and not used[slot] then
				used[slot] = true
				if cell.Index ~= i then
					cell.Index = i
					cell.Frame:SetAttribute("Index", i)
					local rarity = rarities[i]
					local landed = st.Landed and i == K.WIN
					local egg = cell.Egg -- (nil once the winner's egg has lifted out at the rise: the hero egg left its card)
					local shown = rarity ~= false and rarity ~= nil and not (landed and st.Lifted)
					-- (egg-cards, spec 16.18) a picture cell (all seven ids) shows its rarity's picture; else the painted egg
					local image = (cell.Pic and rarity) and HatchLook.EggImage(rarity) or nil
					if cell.Pic then
						cell.Pic.Visible = shown and image ~= nil
						if image then
							cell.Pic.Image = image
						end
					end
					if egg then
						egg.Visible = shown and image == nil
						if rarity and not image then
							EggArt.SetRarity(egg, rarity)
						end
					end
					-- (kit-b U9-2b) the card by rarity: the plate (or the lite card's lip) in the rarity's colour with its word;
					-- the landed card the selected face (its egg gets its VFX), the others the sunk well once the strip has landed
					HatchLook.SetCard(cell.Card, rarity or false, landed and "Landed" or (st.Landed and "Dim") or "Idle")
					if cell.Word and not cell.OnPlate then
						cell.Word.Text = rarity and string.upper(rarity) or "" -- (a rarity tag in capitals, as on the x1 plate)
					end
					-- (only a painted egg wears the landed VFX: a picture has none)
					local vfx = landed and rarity ~= nil and rarity ~= false and image == nil
					if egg and (cell.Vfx == true) ~= vfx then
						cell.Vfx = vfx
						EggArt.SetVfx(egg, vfx)
					end
				end
				-- (placed by its centre: the land pop grows round the middle; its shadow follows)
				HatchLook.ShowCard(cell.Card, x + g.CellW / 2, g.H / 2)
			end
		end
	end
	for slot, cell in pairs(st.Cells) do
		if not used[slot] then
			HatchLook.HideCard(cell.Card)
		end
	end
end

function R.land(roll, j)
	local st = roll.Strips[j]
	st.Landed = true
	st.Frame:SetAttribute("Landed", true)
	local rarity = roll.Pulls[j].Rarity
	H.sfx(K.SOUND.Land, H.scaleFor(rarity))
	for _, cell in pairs(st.Cells) do
		cell.Index = nil -- re-skin with the landed look on the next layout
	end
	R.cells(roll, j, st.C or K.START_CELL)
	-- (roll-look) the winner has passed the window by the overshoot: the Back Out spring (R.landStep, from the next frame)
	-- brings it back over Land; the window bounces, the landed card pops once with one shine sweep
	local g = st.Geo
	st.Over = g and (roll.Fast and K.LOOK.OVERSHOOT.Fast or K.LOOK.OVERSHOOT.Px) * g.S or 0
	st.Fresh, st.Settled = true, false
	if st.Win then
		st.Win:Bounce(roll.T.Land)
	end
	local cell = H.landedCell(st)
	if cell then
		-- (look review) a hop, never a scale: at most the room above the card's wood edge inside the rail and the window's
		-- navy pad (the rail clips nothing, the window's pad stays navy)
		local geo = H.cardGeo(S.Lay)
		local room = g and math.min((g.H - g.CellH) / 2, geo.Pad) - geo.Edge or 0
		HatchLook.LandPop(cell.Card, roll.Fast, S.Tweens, room)
	end
end

-- (roll-look) one frame of the land: the landed strips spring back from the overshoot (Back Out, the rise's curve) and
-- the track darkens round the window; a strip rests once its Land is over
function R.landStep(roll, t)
	for j, st in pairs(roll.Strips) do
		if st.Landed and not st.Settled and st.Geo then
			if st.Fresh then
				st.Fresh = nil -- (the land's own frame shows the whole overshoot)
			else
				local k = Util.Clamp((t - roll.Sched.Land[j]) / math.max(0.01, roll.T.Land), 0, 1)
				local back = 1 + 2.70158 * (k - 1) ^ 3 + 1.70158 * (k - 1) ^ 2
				R.cells(roll, j, K.WIN - 0.5 + (st.Over or 0) * (1 - back) / st.Geo.Step)
				if st.Win then
					st.Win:SetDim(k)
				end
				st.Settled = k >= 1
			end
		end
	end
end

-- (roll-look) B's colour tell: from Rare up the window, its glow and its notches turn the coming rarity's colour a moment
-- before the strip stops (Common / Uncommon keep the gold: no fake tease); x3: each strip its own pull's colour
function R.tell(roll, j, t)
	local st = roll.Strips[j]
	local rarity = roll.Pulls[j].Rarity
	if st.Told or not st.Win or H.order(rarity) < 3 then
		return
	end
	local tl = K.LOOK.TELL
	if t >= roll.Sched.Land[j] - (roll.Fast and tl.Fast or tl.Before) then
		st.Told = true
		st.Win:Tell(H.color(rarity), roll.Fast and tl.TweenFast or tl.Tween)
	end
end

-- the speed streaks: as bright as the strip is fast (the ease's slope), sliding left, always inside the track
function R.streaks(st, t, p)
	local g = st.Geo
	if not st.StreakBars or not g then
		return
	end
	local a = Util.Clamp(((1 - p) ^ (K.CURVE - 1) - 0.3) / 0.7, 0, 1)
	local bw = g.W * 0.32
	for i, bar in ipairs(st.StreakBars) do
		local u = (i * 0.29 + t * 2.4) % 1
		bar.Position = UDim2.fromOffset((g.W - bw) * (1 - u), g.H * (0.14 + 0.18 * i))
		bar.Size = UDim2.fromOffset(bw, math.max(2, math.floor(3 * g.S + 0.5)))
		bar.BackgroundTransparency = 1 - 0.55 * a
	end
end

function R.strips(roll, t)
	local s = roll.Sched
	for j, st in pairs(roll.Strips) do
		-- (a landed strip belongs to R.landStep)
		if not st.Landed then
			local dur = math.max(0.01, s.Land[j] - s.IntroEnd)
			local p = Util.Clamp((t - s.IntroEnd) / dur, 0, 1)
			-- (roll-look, spec 16.15) today's ease plus the overshoot past the winner over its last stretch (p ^ 8)
			local g = st.Geo
			local over = g and (roll.Fast and K.LOOK.OVERSHOOT.Fast or K.LOOK.OVERSHOOT.Px) * g.S / g.Step or 0
			local c = K.START_CELL + (K.WIN - 0.5 - K.START_CELL) * (1 - (1 - p) ^ K.CURVE) + over * p ^ 8
			R.tell(roll, j, t)
			R.cells(roll, j, c)
			R.streaks(st, t, p)
			local cell = math.floor(c)
			if st.Tick ~= cell then
				if st.Tick ~= nil and j == 1 and p < 1 and os.clock() - (roll.LastTick or -1) >= 1 / K.TICKS_PER_S then
					roll.LastTick = os.clock()
					H.sfx(K.SOUND.Tick, K.QUIET)
				end
				st.Tick = cell
			end
			if p >= 1 then
				R.land(roll, j)
			end
		end
	end
end

-- the pedestal's box (spec 16.4 "Spot, Backlight, Pedestal"): the layout anchor the egg, the halves and the pet stand on,
-- from 420 x 90 down to a phone's 12 px lip. The owner (2026-11-08) had the cloud-stone drum removed ("the useless bars
-- below the pet"); roll-look (spec 16.15) draws a flat lit plinth in it instead (HatchLook.Plinth: a disc centred on
-- the egg's foot, its thin side, an inner ring and a soft halo; nothing stacked under it). It starts neutral.
function B.pedestal(hero, j, rarity, e)
	local box = H.frame(hero, "Pedestal" .. j, { ZIndex = 5 })
	-- (U9-2b look review 2) the kit's navy slab in the screen's pixel unit (chrome now, not soft art: no Art attribute)
	e.Plinth = HatchLook.Plinth(box, rarity, S.Lay.Kit == "Phone", { Track = S.Tweens, Unit = S.Lay.Unit })
	return box
end

-- (U9-2b look review 2, the owner's look bar: no round glow) the rarity backlight is a flat stepped pixel light behind the
-- egg: K.LOOK.BACK.Levels nested stepped squares (each three blocks: the middle column and two wings Step of it shorter
-- at both ends, so no part of one level lies on another), in the rarity's colour at flat alphas as strong as the egg's
-- glow (none for Common / Uncommon), every block on whole px of the screen's unit (H.placeBack). Each part's shown
-- transparency is its attribute Alpha (H.glowAlpha fades it)
K.LOOK.BACK = { Levels = { { 1, 0.16 }, { 0.62, 0.24 } }, Step = 0.18, Size = 0.96 }
function B.backlight(hero, j, rarity)
	local glow = EggArt.Glow(rarity)
	local back = H.frame(hero, "Backlight" .. j, { Visible = glow > 0, ZIndex = 4 })
	local parts = {}
	for i, lv in ipairs(K.LOOK.BACK.Levels) do
		for _, side in ipairs({ "Mid", "L", "R" }) do
			local p = H.frame(back, "Glow" .. i .. side, { BackgroundColor3 = H.color(rarity), BackgroundTransparency = 1, ZIndex = 4 })
			p:SetAttribute("Alpha", 1 - glow * lv[2])
			parts[#parts + 1] = p
		end
	end
	return back, parts
end

-- the backlight's box (d px, centred on cx, cy) and its stepped levels, every size whole units u (even: centred on a px)
function H.placeBack(back, cx, cy, d, u)
	local function units(v)
		return math.max(2 * u, 2 * u * math.floor(v / (2 * u) + 0.5))
	end
	d = units(d)
	H.place(back, math.floor(cx) - d / 2, math.floor(cy) - d / 2, d, d)
	for i, lv in ipairs(K.LOOK.BACK.Levels) do
		local s = math.min(d, units(lv[1] * d))
		local c = math.max(u, u * math.floor(K.LOOK.BACK.Step * s / u + 0.5))
		local x0 = (d - s) / 2
		H.place(back:FindFirstChild("Glow" .. i .. "Mid"), x0 + c, x0, s - 2 * c, s)
		H.place(back:FindFirstChild("Glow" .. i .. "L"), x0, x0 + c, c, s - 2 * c)
		H.place(back:FindFirstChild("Glow" .. i .. "R"), x0 + s - c, x0 + c, c, s - 2 * c)
	end
end

-- a backlight part at u (0 = clear .. 1 = its attribute Alpha): a disc's background or the image's transparency
function H.glowAlpha(disc, u)
	if disc and disc.Parent then
		local t = 1 + ((disc:GetAttribute("Alpha") or 1) - 1) * u
		if disc:IsA("ImageLabel") then
			disc.ImageTransparency = t
		else
			disc.BackgroundTransparency = t
		end
	end
end

-- the backdrop of the rise at rest (after a resize cancelled its tweens): the spot, the glows, the rings
function H.settleHero(roll)
	if roll.Spot and not roll.Revealed then
		roll.Spot.BackgroundTransparency = 0
	end
	for _, e in pairs(roll.Eggs) do
		for _, disc in ipairs(e.Glows or {}) do
			H.glowAlpha(disc, 1)
		end
		if e.Ring and (e.State == "Rise" or e.State == "Crack") then
			e.Ring:Show(0.01)
			e.Ring:Spin(true)
			if e.Tint then
				e.Ring:Tint(e.Tint, 0) -- (Gemini's tweak already played: kept)
			end
		end
		-- (roll-look) the plinth at rest: popped, shown, its colour snapped (the tweak's or the burst's, else neutral)
		if e.Plinth then
			e.Plinth:Rest()
		end
	end
end

-- the eggs lift out of the strip and grow onto their pedestals in a spot light, their backlight and cloud ring fading in
-- behind them. quick (a skip before the rise): only the pedestals the reveal stands on
function R.rise(roll, quick)
	roll.HeroBuilt = true
	local cr = S.Lay.Crack
	local hero = roll.UI.Hero
	-- (U9-2b look review 2, the owner's look bar: no soft light shapes) no spot cone: the stepped backlight and the slab's
	-- rarity lip carry the light
	-- (egg-cards, spec 16.18) the hero eggs are 3D all together or not at all (x1 as 16.14; x3 its three); (look review)
	-- when they are not (a phone's x3, Low graphics) and the strip cards draw the Blender egg pictures, each hero egg is its
	-- card's picture (B.eggPic): the egg that rises is the egg the strip showed, never a painted egg of another style
	local use3d = not quick and H.use3d(roll)
	local pics = not quick and not use3d and HatchLook.EggPictures()
	for j, pull in ipairs(roll.Pulls) do
		local e = { State = "Rise" }
		e.Back, e.Glows = B.backlight(hero, j, pull.Rarity)
		e.Ped = B.pedestal(hero, j, pull.Rarity, e)
		if not quick then
			-- (roll-look) the plinth comes in with the rise: from K.LOOK.PLINTH_IN.From and clear (R.riseStep)
			e.Plinth:SetAlpha(0) -- (U9-2b look review 2: it rises with the egg and fades in, never a scale)
			e.Ring = HatchFx.CloudRing(hero, H.color(pull.Rarity), { ZIndex = 3, Track = S.Tweens, Unit = S.Lay.Unit })
			e.Ring.Frame.Name = "CloudRing" .. j
			-- the hero egg: Full with its rarity VFX (spec 16.5 "Where the VFX show"). (review round 2) No drifting sparkles
			-- from the pool round it: the pick's clutter cap (ROLL_PICK.md "sparkles only at the burst"; 16.15 adds the shakes'
			-- small pops) overrides 16.5's ambient sparks on the stage (the Shop's Secret hero keeps them)
			e.Egg = EggArt.New(hero, pull.Rarity, cr.E, { Name = "Egg" .. j, ZIndex = 6, Vfx = true })
			e.Egg.AnchorPoint = Vector2.new(0.5, 1)
			e.Egg:SetAttribute("State", "Rise")
			e.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = e.Egg })
			if use3d then
				B.egg3d(roll, e, pull.Rarity)
			elseif pics then
				B.eggPic(e, pull.Rarity)
			end
		end
		roll.Eggs[j] = e
	end
	if use3d then
		B.unmix3d(roll)
		-- (look review) an x3 whose 3D failed part-way went back to 2D: the pictures, when the cards draw them
		local any3d = false
		for _, e in pairs(roll.Eggs) do
			any3d = any3d or e.V3 ~= nil
		end
		if not any3d and HatchLook.EggPictures() then
			for j, e in pairs(roll.Eggs) do
				B.eggPic(e, roll.Pulls[j].Rarity)
			end
		end
	end
	H.applyHero(roll, S.Lay)
	if quick then
		return
	end
	-- the grow: from the landed cell (or the middle) to the pedestal; the backdrop fades in. Driven a frame at a time by
	-- R.riseStep from the one Heartbeat (x3 would need ~25 tweens for it; the budget is 24 in all)
	local g = S.Lay.Strip
	for j, e in pairs(roll.Eggs) do
		local st = roll.Strips[j]
		e.RiseTo, e.PedTo = e.Egg.Position, e.Ped.Position
		if st and st.Geo then
			e.RiseFrom = UDim2.fromOffset(g.X + g.W / 2, g.Y[j] + g.H / 2 + g.Egg / 2)
			e.PopFrom = math.max(0.1, g.Egg / math.max(1, cr.E))
		else
			e.RiseFrom, e.PopFrom = e.RiseTo, 0.4
		end
		e.PedFrom = e.PedTo + UDim2.fromOffset(0, 0.12 * cr.E)
		e.Ring:Show(roll.T.Rise)
		e.Ring:Spin(true)
	end
	-- the landed strips only need the cells on show while they slide away (the rest go: x3 stays inside 750 instances)
	for _, st in pairs(roll.Strips) do
		for slot, cell in pairs(st.Cells) do
			if not cell.Frame.Visible then
				HatchLook.DropCard(cell.Card)
				st.Cells[slot] = nil
			end
		end
		-- (roll-look) the winner lifts OUT of its card (the hero egg grows from its place: no second egg left behind), and
		-- the window lets its soft glow go; an x3 strip drops its dark rim too (x3 stays inside 750 instances while the
		-- strips slide away under the three rising eggs)
		local lc = H.landedCell(st)
		if lc and lc.Egg then
			lc.Egg:Destroy()
			lc.Egg = nil
		end
		if lc and lc.Pic then
			lc.Pic:Destroy() -- (egg-cards: the winner's picture lifts out with it too)
			lc.Pic = nil
		end
		st.Lifted = true
		if st.Win then
			st.Win:DropGlow()
		end
		if roll.N > 1 and st.Outer then
			st.Outer:Destroy()
			st.Outer = nil
		end
		-- (Task 2) ...and its end lines and dims (the three plinths come in now: x3 stays inside 750 at the rise's start)
		if roll.N > 1 then
			for _, key in ipairs({ "EndL", "EndR" }) do
				if st[key] then
					st[key]:Destroy()
					st[key] = nil
				end
			end
			if st.Win then
				st.Win:DropDims()
			end
		end
		if st.Streaks then
			st.Streaks:Destroy()
			st.Streaks, st.StreakBars = nil, nil
		end
	end
	-- (review round 2) the strips slide away behind the bottom bar's top line (R.riseStep shrinks Strips to end there):
	-- they never cross the Skip / Fast hatch chips on their way off the screen
	if roll.UI.Strips then
		roll.UI.Strips.ClipsDescendants = true
	end
	roll.Rising = true -- (R.advance steps it from this frame)
	H.sfx(K.SOUND.Rise, H.scaleFor(roll.Pulls[roll.Best].Rarity))
end

-- one frame of the rise (u: 0 -> 1 over the Rise phase): the eggs ease up and grow (Back), the pedestals settle, the
-- spot and the glows fade in, the strips slide away down off the screen
function R.riseStep(roll, t)
	if not roll.Rising then
		return
	end
	local s = roll.Sched
	local u = Util.Clamp((t - s.LandEnd) / math.max(0.01, s.RiseEnd - s.LandEnd), 0, 1)
	local quad = 1 - (1 - u) * (1 - u)
	local back = 1 + 2.70158 * (u - 1) ^ 3 + 1.70158 * (u - 1) ^ 2
	if roll.Spot then
		roll.Spot.BackgroundTransparency = 1 - u
	end
	-- (review round 1) the machine's title leaves as the egg rises (the mock's title fade): the crack word is the one headline
	H.titleAlpha(roll, 1 - math.min(1, u / K.LOOK.TITLE_OUT))
	for _, e in pairs(roll.Eggs) do
		if e.Egg and e.RiseTo then
			e.Egg.Position = e.RiseFrom:Lerp(e.RiseTo, quad)
			e.Pop.Scale = e.PopFrom + (1 - e.PopFrom) * back
			e.Ped.Position = e.PedFrom:Lerp(e.PedTo, back)
		end
		if e.Plinth and e.PedTo then
			-- (roll-look) the plinth rises into place (its box's Back Out above) and fades in over the whole rise; (U9-2b look
			-- review 2) no scale pop: a kit block's pixel edges stay whole
			e.Plinth:SetAlpha(u)
		end
		if e.Glows and e.Back.Visible then
			for _, disc in ipairs(e.Glows) do
				H.glowAlpha(disc, u)
			end
		end
	end
	if roll.UI.Strips and S.Lay then
		-- the strips slide away: down, slow then fast (the egg has left them by then); (review round 2) Strips ends at the
		-- bottom bar's top line and clips, so they go behind it (the mock's strip leaves before the chips' row)
		local top = S.Lay.Strip and S.Lay.Strip.Y and S.Lay.Strip.Y[1] or 0
		local dy = (S.Lay.H - top) * u * u
		local floor = S.Lay.BarRoll and S.Lay.BarRoll.Y or S.Lay.H
		roll.UI.Strips.Position = UDim2.fromOffset(0, dy)
		roll.UI.Strips.Size = UDim2.new(1, 0, 0, math.max(0, floor - dy))
	end
	if u >= 1 then
		roll.Rising = false
	end
end

-- (review round 1) the title at alpha a (1 = as built .. 0 = gone: its text, its classic stroke and its outline); 0 is
-- remembered (roll.TitleOut) so a resize keeps it gone
function H.titleAlpha(roll, a)
	local title = roll.UI.Title
	if not (title and title.Parent) then
		return
	end
	if not roll.TitleRest then
		local outline = title:FindFirstChild("TextOutline") or title:FindFirstChildOfClass("UIStroke")
		roll.TitleRest = { Stroke = title.TextStrokeTransparency, Outline = outline, OutlineA = outline and outline.Transparency or 1 }
	end
	local rest = roll.TitleRest
	title.TextTransparency = 1 - a
	title.TextStrokeTransparency = 1 - a * (1 - rest.Stroke)
	if rest.Outline then
		rest.Outline.Transparency = 1 - a * (1 - rest.OutlineA)
	end
	roll.TitleOut = a <= 0
end

function R.dropStrips(roll)
	for _, st in pairs(roll.Strips) do
		st.Frame:Destroy()
	end
	roll.Strips = {}
	if roll.UI.Strips then
		roll.UI.Strips.Visible = false
	end
end

-- (egg-3d, spec 16.14) the real Blender egg in a ViewportFrame inside the hero egg's frame (egg-cards, spec 16.18: x1 and
-- x3, R.rise asks H.use3d first; at most one ViewportFrame egg on a phone). It takes the frame's place, size, rise and
-- push-in; the 2D paint hides, the backlight, ring, cracks, leaks, sparks and Rays / Aura stay round it. No id for the
-- key, Low graphics, the phone limit or a failed Assemble: nothing changes (today's 2D egg).
function B.egg3d(roll, e, rarity)
	if not e.Egg then
		return
	end
	local view = Egg3D.New(e.Egg, rarity, { Phone = EggStage.Layout() ~= "PC", ZIndex = e.Egg.ZIndex + 2, Turn = K.EGG3D.Turn, Spin = K.EGG3D.Spin })
	if view then
		EggArt.SetPaintShown(e.Egg, false)
		e.Egg:SetAttribute("Egg3D", view.Key)
		e.V3 = view
	end
end

-- (kit-b U9-2b look review) a 2D hero egg in the strip cards' picture style: the card's own Blender picture
-- (HatchLook.EggImage) as an ImageLabel "EggPic" in the hero egg's frame (its square EGG_PIC.Fill of the egg's height
-- tall, centred: the egg the same size as the painted one), the paint hidden as for a 3D egg; the frame keeps its place,
-- rise, push-in, shakes, cracks and leaks. B.halves splits the same picture at the burst (H.picHalves). No picture id:
-- nothing changes (today's painted egg)
function B.eggPic(e, rarity)
	local url = HatchLook.EggImage(rarity)
	if not (e.Egg and url) then
		return
	end
	EggArt.SetPaintShown(e.Egg, false)
	local fill = HatchLook.Metrics.EGG_PIC.Fill
	Util.Create("ImageLabel", {
		Name = "EggPic", Image = url, BackgroundTransparency = 1, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Fit,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1 / (fill * EggArt.Metrics.WIDTH), 1 / fill),
		ZIndex = e.Egg.ZIndex + 2, Parent = e.Egg,
	})
	e.Egg:SetAttribute("EggPic", rarity)
	e.PicUrl = url
end

-- (look review) the burst's two halves of a picture egg: two CanvasGroups the egg's width x half its height (as
-- EggArt.Halves: they clip their half, turning or not), each holding the whole picture placed where the egg stood
function H.picHalves(holder, url, size)
	local w = math.floor(EggArt.Metrics.WIDTH * size + 0.5)
	local half = size / 2
	local side = size / HatchLook.Metrics.EGG_PIC.Fill
	local out = {}
	for i, name in ipairs({ "HalfTop", "HalfBottom" }) do
		local group = Util.Create("CanvasGroup", {
			Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, (i - 1) * half), Size = UDim2.fromOffset(w, half),
			ZIndex = holder.ZIndex, Parent = holder,
		})
		Util.Create("ImageLabel", {
			Name = "EggPic", Image = url, BackgroundTransparency = 1, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset((w - side) / 2, (size - side) / 2 - (i - 1) * half), Size = UDim2.fromOffset(side, side), ZIndex = holder.ZIndex, Parent = group,
		})
		out[i] = group
	end
	return out[1], out[2]
end

-- (egg-cards, spec 16.18) whether this roll's hero eggs are 3D: decided once, for all of them (an x3 asks Egg3D for its
-- three frames at once: Low graphics, an id 0 or a phone's one-frame limit keep every egg 2D, never a mix)
function H.use3d(roll)
	local phone = EggStage.Layout() ~= "PC"
	for _, pull in ipairs(roll.Pulls) do
		if not Egg3D.Usable(pull.Rarity, { Phone = phone, Need = roll.N }) then
			return false
		end
	end
	return true
end

-- (egg-cards) an x3 whose Assemble failed part-way: the views already made go and their eggs are painted again
function B.unmix3d(roll)
	local all = true
	for _, e in pairs(roll.Eggs) do
		all = all and e.V3 ~= nil
	end
	if all then
		return
	end
	for _, e in pairs(roll.Eggs) do
		if e.V3 then
			e.V3:Destroy()
			e.V3 = nil
			EggArt.SetPaintShown(e.Egg, true)
			e.Egg:SetAttribute("Egg3D", nil)
		end
	end
end

function B.halves(roll, j)
	local e = roll.Eggs[j]
	local cr = S.Lay.Crack
	local w = math.floor(EggArt.Metrics.WIDTH * cr.E + 0.5)
	local holder = H.frame(roll.UI.Hero, "Halves" .. j, { Visible = false, ZIndex = 6 })
	holder:SetAttribute("Art", "Hatch")
	H.place(holder, cr.Cx[j] - w / 2, cr.EggY, w, cr.E)
	e.Holder, e.HolderSize = holder, cr.E
	-- (egg-3d) a 3D egg whose two Blender halves are usable here splits into them at the burst (the ViewportFrame moves
	-- into this holder); otherwise today's 2D halves, under the same flash
	e.Split3D = e.V3 ~= nil and e.V3:CanSplit() or false
	holder:SetAttribute("Split3D", e.Split3D)
	if not e.Split3D then
		-- (look review) a picture egg splits its own picture; else today's painted halves
		if e.PicUrl then
			e.Top, e.Bottom = H.picHalves(holder, e.PicUrl, cr.E)
		else
			e.Top, e.Bottom = EggArt.Halves(holder, roll.Pulls[j].Rarity, cr.E)
		end
	end
end

function R.crack(roll, j)
	local e = roll.Eggs[j]
	e.State = "Crack"
	e.Egg:SetAttribute("State", "Crack")
	local rarity = roll.Pulls[j].Rarity
	R.word(roll)
	B.halves(roll, j)
	-- the first crack and its light; the push-in over the shakes (the egg grows on its foot to K.PUSH)
	e.Step, e.Shook = 1, 0
	HatchFx.Cracks(e.Egg, rarity, 1)
	HatchFx.Leaks(e.Egg, rarity, 1)
	-- (review round 2) High only: the pick's card A ("blur and push-in off on Low"), spec 16.15 "Fallbacks"
	if H.high() then
		H.tween(e.Pop, roll.T.Crack * 0.9, { Scale = K.PUSH }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	end
	if e.V3 then
		-- the turn eases to a stop as the first crack glows (the cracks are drawn on the screen: the egg holds under them)
		e.V3:Settle(roll.T.Crack * K.EGG3D.Settle)
	end
	H.sfx(K.SOUND.Crack, H.scaleFor(rarity))
end

-- the crack word names the egg that bursts next: x3's eggs crack 0.6 s apart and overlap, so it is the earliest one
-- still cracking (after the last burst it keeps the last word until the reveal hides it)
function R.word(roll)
	local word = roll.UI.Crack
	for j = 1, roll.N do
		local e = roll.Eggs[j]
		if word and e and e.State == "Crack" then
			local rarity = roll.Pulls[j].Rarity
			local text = string.upper(rarity) .. " EGG!"
			if word.Text ~= text or not word.Visible then
				-- (review round 1) the label stays white: its gradient and outline take the rarity (HatchLook.Word)
				roll.CrackWord:SetText(text)
				roll.CrackWord:SetRarity(rarity)
				word.Visible = true
				H.placeWord(roll, S.Lay)
			end
			return
		end
	end
end

-- the shakes: two (one on Fast hatch), +-6 then +-10 degrees with a squash (wider and lower: never taller, so the
-- push-in's room above the egg holds); at each the cracks grow (1 -> 3 -> 5), the light leaks lengthen, small sparks pop
function R.shake(roll, j, u)
	local e = roll.Eggs[j]
	local C = roll.T.Crack
	local rot, squash = 0, 0
	local windows = roll.Fast and K.SHAKE_FAST or K.SHAKE
	for k, w in ipairs(windows) do
		local a, b = w[1] * C, w[2] * C
		if u >= a and u <= b then
			local s = (u - a) / (b - a)
			rot = w[3] * math.sin(s * math.pi * 6)
			squash = math.sin(s * math.pi)
		end
		if u >= a and e.Shook < k then
			e.Shook = k
			R.shakeStart(roll, j, (k == #windows) and 5 or 3)
		end
	end
	local E = S.Lay.Crack.E
	local w0 = math.floor(EggArt.Metrics.WIDTH * E + 0.5)
	if e.V3 then
		-- (egg-3d) the 3D egg rocks about its middle in 3D and dips; the cracks and leaks turn with it on screen (the frame
		-- itself stays square to the screen and unsquashed: the ViewportFrame's camera keeps its framing)
		e.Egg.Rotation = 0
		e.V3:Pose(rot, -K.EGG3D.Dip * squash)
		for _, name in ipairs(K.EGG3D.Turns) do
			local layer = e.Egg:FindFirstChild(name)
			if layer then
				layer.Rotation = rot
			end
		end
		e.Egg.Size = UDim2.fromOffset(w0, E)
		return
	end
	e.Egg.Rotation = rot
	e.Egg.Size = UDim2.fromOffset(w0 * (1 + K.SQUASH * squash), E * (1 - K.SQUASH * squash))
end

function R.shakeStart(roll, j, step)
	local e = roll.Eggs[j]
	local rarity = roll.Pulls[j].Rarity
	local cr = S.Lay.Crack
	e.Step = step
	HatchFx.Cracks(e.Egg, rarity, step)
	HatchFx.Leaks(e.Egg, rarity, step)
	roll.Pool:Burst(Vector2.new(cr.Cx[j], cr.EggY + 0.6 * cr.E), rarity, K.SHAKE_SPARKS, K.SHAKE_SPARK)
	H.sfx(K.SOUND.Shake, H.scaleFor(rarity))
	if e.Shook == 1 then
		R.tweak(roll, j) -- (the first shake: step 3, or a Fast hatch's one shake)
	end
end

-- (roll-look, spec 16.15) Gemini's shake tweak, Rare and up only (Common / Uncommon: nothing until the burst, no fake
-- tease): the plinth's rim, ring and glow and the cloud ring turn the rarity colour; the rays come up faint and start
-- turning behind the egg (x3: only for the best pull, the rays' one owner; the bursts move them on)
function R.tweak(roll, j)
	local e = roll.Eggs[j]
	local rarity = roll.Pulls[j].Rarity
	if not e or roll.Tweaked[j] or H.order(rarity) < 3 then
		return
	end
	roll.Tweaked[j] = true
	local tw = roll.Fast and K.LOOK.TWEAK.Fast or K.LOOK.TWEAK.Tween
	local color = H.color(rarity)
	e.Tint = color
	if e.Plinth then
		e.Plinth:Tint(color, tw)
	end
	if e.Ring then
		e.Ring:Tint(color, tw)
	end
	if j == roll.Best and roll.Rays and not roll.RaysAt then
		local cr = S.Lay.Crack
		roll.TweakRays = j
		roll.Rays:Recolor(rarity)
		roll.Rays:Place(cr.Cx[j], cr.EggY + cr.E / 2, K.RAYS * cr.E)
		roll.Rays:Flash(K.LOOK.TWEAK.Rays, tw)
		roll.Rays:Spin(true)
	end
end

-- (roll-look) the burst's punch: the stage's world (Hero, Burst following it; review round 1: never the title or the
-- chips, which clipped at the screen's edges) 1 -> 1.05 -> 1 round its middle (High only; a Fast hatch's shorter
-- burst squeezes it so it is over before the reveal). Phase tweens: the reveal and a resize put it back to 1
function R.punch(roll)
	local pu = S.Punch
	if not (pu and pu.Parent) or not H.high() then
		return
	end
	local P = K.LOOK.PUNCH
	local k = math.min(1, (roll.T.Burst - 0.01) / (P.Up + P.Down))
	pu.Scale = 1
	local up = H.tween(pu, P.Up * k, { Scale = P.Scale }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if up then
		up.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and S.Punch == pu and pu.Parent then
				H.tween(pu, P.Down * k, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			end
		end)
	end
end

-- (roll-look) a burst's sparks: the rarity's count, capped on phones
function H.sparks(rarity)
	local n = K.SPARKS[rarity] or 12
	if S.Lay and not S.Lay.PC then
		n = math.min(n, K.LOOK.PHONE_SPARKS)
	end
	return n
end

function R.burst(roll, j)
	local e = roll.Eggs[j]
	e.State = "Burst"
	e.Egg:SetAttribute("State", "Burst")
	e.Egg.Visible = false
	e.Egg.Rotation = 0
	roll.Pool:StopAmbient(e.Egg)
	EggArt.SetVfx(e.Egg, false) -- (hidden from here: its sheen and VFX stop)
	local pull = roll.Pulls[j]
	local rarity = pull.Rarity
	local color = H.color(rarity)
	local cr = S.Lay.Crack
	local T = roll.T
	local cx, cy = cr.Cx[j], cr.EggY + cr.E / 2
	-- (egg-3d) the 3D egg splits into its two Blender halves at the exact pose it cracked in and they fly apart (the
	-- ViewportFrame moves into the halves' holder, the hidden hero frame's box); a split that fails falls back to the 2D
	-- halves under the same flash
	if e.Split3D and e.V3 and e.Holder then
		e.V3.Frame.Parent = e.Holder
		e.Holder.Visible = true
		if not (e.V3:Split() and e.V3:Fly(T.Burst)) then
			e.V3:Destroy()
			e.V3 = nil
			e.Split3D = false
			e.Holder:SetAttribute("Split3D", false)
			e.Top, e.Bottom = EggArt.Halves(e.Holder, rarity, e.HolderSize or cr.E)
		end
	elseif e.V3 then
		e.V3:Destroy() -- (its halves have no ids: today's 2D halves take over under the flash)
		e.V3 = nil
	end
	-- the halves fly apart: the top spins up-left and fades; (review round 1, the pick's Baseline "the shell flies away at
	-- the burst", the mock's halfB) the bottom tumbles down-right and fades too: no shell is left for the pet to stand in
	if e.Holder and e.Top and e.Bottom then
		e.Holder.Visible = true
		H.tween(e.Top, T.Burst, { Position = UDim2.fromOffset(-0.25 * cr.E, -0.45 * cr.E), Rotation = -35, GroupTransparency = 1 })
		H.tween(e.Bottom, T.Burst, { Position = UDim2.fromOffset(0.45 * cr.E, cr.E / 2 + 0.3 * cr.E), Rotation = 28, GroupTransparency = 1 })
	end
	-- the shock ring, the rays flashing in and turning, the cloud ring's swell in the rarity colour, the sparks
	roll.Shock:Play(cx, cy, K.SHOCK * cr.E, T.Burst, color:Lerp(K.WHITE, 0.2))
	roll.RaysAt = j
	roll.Rays:Recolor(rarity)
	roll.Rays:Place(cx, cy, K.RAYS * cr.E)
	roll.Rays:Flash(0.3, 0.12)
	roll.Rays:Spin(true)
	if e.Ring then
		e.Ring:Spin(false)
		e.Ring:Pulse(color, T.Burst)
	end
	-- (roll-look) below Rare the plinth takes its colour now (the tweak gave it to Rare and up at the first shake); the punch
	if e.Plinth and not e.Tint then
		e.Tint = color
		e.Plinth:Tint(color, math.min(K.LOOK.BURST_TINT, T.Burst))
	end
	R.punch(roll)
	local n = roll.Pool:Burst(Vector2.new(cx, cy), rarity, H.sparks(rarity))
	roll.UI.Burst:SetAttribute("Sparks", n)
	H.sfx(K.SOUND.Burst, H.scaleFor(rarity))
	H.sfx(K.SOUND.Ring, H.scaleFor(rarity))
	R.word(roll) -- (x3: the word moves on to the next egg still cracking)
	if j == roll.Best then
		-- x3: the loudest reveal sound and the gold flash follow the best pull, on its burst (spec 16.4 "x3")
		if roll.N > 1 then
			R.revealSound(roll)
		end
		R.flash(roll, H.order(rarity) >= K.LOUD_FROM)
	else
		R.flash(roll, false)
	end
end

-- the reveal sound of the best pull, once per roll
function R.revealSound(roll)
	if roll.RevealSoundDone then
		return
	end
	roll.RevealSoundDone = true
	local best = roll.Pulls[roll.Best]
	H.sfx(K.REVEAL_SOUND[best.Rarity] or K.REVEAL_SOUND.Common, H.scaleFor(best.Rarity))
end

-- the flash: white (0.12 s at 0.6 strong) or, once per roll for the best pull from Legendary, gold (a kick at 0.2
-- strong, up to 0.5 in 0.25 s, 0.6 s out); white = false skips the white one (Skip's burst tail). Overlay tweens: they play on over the reveal's start
function R.flash(roll, gold, white)
	if gold and roll.GoldDone then
		gold = false
	end
	local f = S.Flash
	if not f or (not gold and white == false) then
		return
	end
	-- one flash at a time: a new one ends the one before (its tween and its pending fade-out)
	if S.FlashTw then
		pcall(function()
			S.FlashTw:Cancel()
		end)
	end
	S.FlashToken = (S.FlashToken or 0) + 1
	local token = S.FlashToken
	if gold then
		roll.GoldDone = true
		f.BackgroundColor3 = K.GOLD
		f.BackgroundTransparency = K.GOLD_FROM
		-- (review round 1) a roll whose best pull silhouettes (B's, from Legendary) needs a clean frame for its black cut-out:
		-- the gold peaks as early as the time left allows and is gone by the reveal (K.LOOK.GOLD_OUT_SIL, Quad Out; at the
		-- reveal itself, a Skip's tail, it fades straight out). Otherwise 16.4's GOLD_IN up, GOLD_OUT (Quad In) out
		local up, out, outDir = K.GOLD_IN, K.GOLD_OUT, Enum.EasingDirection.In
		if H.order(roll.Pulls[roll.Best].Rarity) >= K.LOOK.SIL.From then
			local left = 0
			if not roll.Revealed and roll.Sched and roll.Start then
				left = math.max(0, roll.Sched.RevealAt - (os.clock() - roll.Start))
			end
			out, outDir = K.LOOK.GOLD_OUT_SIL, Enum.EasingDirection.Out
			up = Util.Clamp(left - out, 0, K.GOLD_IN)
		end
		local function fadeOut()
			if S.FlashToken == token and S.Flash == f and f.Parent then
				S.FlashTw = H.tween(f, out, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, outDir, true)
			end
		end
		if up < 0.02 then
			fadeOut()
		else
			S.FlashTw = H.tween(f, up, { BackgroundTransparency = K.GOLD_PEAK }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, true)
			task.delay(up, fadeOut)
		end
	else
		f.BackgroundColor3 = K.WHITE
		f.BackgroundTransparency = K.WHITE_FLASH[1]
		S.FlashTw = H.tween(f, K.WHITE_FLASH[2], { BackgroundTransparency = 1 }, nil, nil, true)
	end
end

function R.reveal(roll, skipped)
	roll.Revealed = true
	roll.RevealedAt = os.clock()
	roll.Phase = "Reveal"
	if skipped then
		H.stopSounds(roll) -- (Skip: every sound of the roll so far stops)
	end
	R.dropStrips(roll)
	if not roll.HeroBuilt then
		R.rise(roll, true)
	end
	for _, e in pairs(roll.Eggs) do
		if e.V3 then
			e.V3:Destroy()
			e.V3 = nil
		end
		if e.Egg then
			roll.Pool:StopAmbient(e.Egg)
			e.Egg:Destroy()
			e.Egg = nil
		end
		if e.Holder then
			e.Holder:Destroy()
			e.Holder = nil
		end
		if e.Back then
			e.Back.Visible = false
		end
		if e.Ring then
			e.Ring:Destroy()
			e.Ring = nil
		end
		e.State = "Open"
	end
	if roll.Spot then
		roll.Spot.Visible = false
	end
	roll.UI.Crack.Visible = false
	H.cancelTweens()
	H.settleBackdrop(true)
	-- (roll-look) the punch over (a Skip may cut it), every plinth shown in its rarity colour under its pet
	if S.Punch then
		S.Punch.Scale = 1
	end
	for j, e in pairs(roll.Eggs) do
		if e.Plinth then
			e.Tint = e.Tint or H.color(roll.Pulls[j].Rarity)
			e.Plinth.Color = e.Tint
			e.Plinth:Rest()
		end
	end
	B.cols(roll)
	if EggStage._InjectPhaseError == "Reveal" then
		error("injected phase error (Reveal)") -- the test hook: an error inside the reveal's own build
	end
	roll.UI.Reveal.Visible = true
	H.apply()
	local best = roll.Pulls[roll.Best]
	local loud = H.order(best.Rarity) >= K.LOUD_FROM
	local g = S.Lay.Cols[roll.Best]
	local px, py, ps = 0, 0, 0
	if g then
		px, py, ps = g.X + g.Pet.X + g.Pet.S / 2, g.Y + g.Pet.Y + g.Pet.S / 2, g.Pet.S
	end
	if skipped then
		-- the burst's last 0.25 s over the reveal's start (spec 16.4 "Skip"): the shock ring, the rays, the sparks and,
		-- from Legendary, the gold Flash once; no white micro-flash
		roll.Shock:Play(px, py, 1.6 * ps, K.TAIL, H.color(best.Rarity):Lerp(K.WHITE, 0.2))
		roll.Rays:Recolor(best.Rarity)
		if roll.Rays.Frame then
			roll.Rays.Frame.Visible = true
			roll.Rays.Frame.GroupTransparency = 0.3
		end
		roll.Pool:Burst(Vector2.new(px, py), best.Rarity, H.sparks(best.Rarity))
		R.flash(roll, loud, false)
	end
	-- Legendary and up keep slow gold rays behind the best pet (roll-look: dimmed to RAYS_TEXT while the text shows, the
	-- clutter cap); the others' rays fade with the burst's tail
	if loud then
		roll.Rays:Recolor(best.Rarity) -- (x3: the last burst may have been a lesser egg's)
		roll.Rays:Flash(K.LOOK.RAYS_TEXT, 0.2)
		roll.Rays:Spin(true)
	elseif roll.Rays.Frame and roll.Rays.Frame.Visible then
		roll.Rays:Flash(1, K.TAIL)
		local rays, mine = roll.Rays, roll
		task.delay(K.TAIL + 0.02, function()
			if S.Roll == mine then
				rays:Hide()
			end
		end)
	end
	-- the pets pop (0 -> past 1 -> 1, Back); (roll-look, spec 16.15) from Legendary the best pull's pets stand black (B's
	-- silhouette) and the chain (the letters, the name / NEW! / note, the pills) waits SIL for them
	for _, c in pairs(roll.Cols) do
		H.tween(c.Pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local sil = H.order(best.Rarity) >= K.LOOK.SIL.From and K.LOOK.SIL.Hold or 0
	R.chain(roll, sil)
	local mine = roll
	task.delay(0.36, function()
		if S.Roll == mine then
			mine.PopDone = true
		end
	end)
	-- Mythic and Secret: confetti for 1.5 s (as soon as the pool has room for all of it); Secret: the starry backdrop
	if best.Rarity == "Mythic" or best.Rarity == "Secret" then
		roll.ConfettiWanted = best.Rarity
		R.confetti(roll)
	end
	if best.Rarity == "Secret" and S.Stage and not S.Stars then
		S.Stars = HatchFx.Stars(S.Stage, K.STARS)
		S.Stars.Frame.ZIndex = 2
	end
	R.revealSound(roll)
	-- (review round 1) set last: an error anywhere above leaves it nil, and teardown("Error") toasts the pulls then
	roll.RevealBuilt = true
end

-- (roll-look, spec 16.15 "Easing and timings") the reveal's chain from sil (0, or the silhouette's hold): the silhouettes
-- fill at sil, the letters pop 0.05 s apart from sil, the name / NEW! / note rise at sil + 0.2, NEW! pops at sil + 0.4,
-- the pills rise at sil + 0.4 (they still arm by the arming rule: H.armed). Every beat is a task.delay checked against
-- roll.ChainToken (a resize settles the chain and drops the rest: H.settleChain) and the roll still showing
function R.chain(roll, sil)
	local C = K.LOOK.CHAIN
	roll.ChainToken = (roll.ChainToken or 0) + 1
	local token = roll.ChainToken
	-- (review round 1) SPIN AGAIN and DONE arm no sooner than their rise is in place (the silhouette's 0.3 s puts it at 1.0 s,
	-- past ARM_AFTER): never a grey-to-gold repaint, or a paid tap, on a pill still sliding in (H.armed)
	roll.ArmAt = math.max(K.ARM_AFTER, sil + C.Pills + C.PillsIn)
	local function later(at, fn)
		task.delay(math.max(0, at), function()
			if S.Roll == roll and roll.ChainToken == token and not roll.Dead then
				H.safe("chain", fn)
			end
		end)
	end
	for _, c in pairs(roll.Cols) do
		c.Word:Pop(sil, C.Letter, S.Tweens)
		c.NewPop.Scale = 0
		if c.Sil and sil > 0 and c.View then
			c.View.ImageColor3 = Color3.new(0, 0, 0)
		end
	end
	H.textIn(roll, 0)
	H.pillsIn(roll, 0)
	if sil > 0 then
		later(sil, function()
			for _, c in pairs(roll.Cols) do
				if c.Sil and c.View then
					H.tween(c.View, K.LOOK.SIL.Fill, { ImageColor3 = K.WHITE })
				end
			end
		end)
	end
	later(sil + C.Text, function()
		roll.TextIn.Value = 0
		H.tween(roll.TextIn, C.TextIn, { Value = 1 })
	end)
	later(sil + C.New, function()
		for _, c in pairs(roll.Cols) do
			if c.New.Visible then
				local pop = c.NewPop
				local up = H.tween(pop, C.NewIn, { Scale = C.NewPeak })
				if up then
					up.Completed:Connect(function(state)
						if state == Enum.PlaybackState.Completed and pop.Parent then
							local down = H.tween(pop, C.NewOut, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
							if down then
								down.Completed:Connect(function(st)
									if st == Enum.PlaybackState.Completed then
										H.blink(c.New:FindFirstChild("Sparkle"))
									end
								end)
							end
						end
					end)
				end
			end
		end
	end)
	later(sil + C.Pills, function()
		roll.PillsIn.Value = 0
		H.tween(roll.PillsIn, C.PillsIn, { Value = 1 })
	end)
end

-- (U9-2b look review 2) the NEW! sparkle blinks SPARKLE.Blinks times (on, off: SPARKLE.Beat s each), one tracked tween of
-- a NumberValue on it; hidden at the end
K.LOOK.SPARKLE = { From = 3, Blinks = 2, Beat = 0.12, Color = Theme.Sign.Stone }
function H.blink(sp)
	if not (sp and sp.Parent) then
		return
	end
	local v = sp:FindFirstChild("Blink") or Util.Create("NumberValue", { Name = "Blink", Value = 0, Parent = sp })
	if not sp:GetAttribute("BlinkWired") then
		sp:SetAttribute("BlinkWired", true)
		v:GetPropertyChangedSignal("Value"):Connect(function()
			local n = 2 * K.LOOK.SPARKLE.Blinks
			local beat = math.floor(v.Value * n)
			sp.Visible = v.Value < 1 and beat % 2 == 0
		end)
	end
	v.Value = 0
	sp.Visible = true
	H.tween(v, 2 * K.LOOK.SPARKLE.Blinks * K.LOOK.SPARKLE.Beat, { Value = 1 }, Enum.EasingStyle.Linear)
end

-- the chain at its end at once (a resize mid-chain: its tweens were cancelled), the beats still pending dropped
function H.settleChain(roll)
	roll.ChainToken = (roll.ChainToken or 0) + 1
	roll.ArmAt = K.ARM_AFTER -- (the pills are in place now: 16.4's rule alone)
	for _, c in pairs(roll.Cols) do
		c.Word:Settle()
		c.NewPop.Scale = 1
		local sp = c.New and c.New:FindFirstChild("Sparkle")
		if sp then
			sp.Visible = false
		end
		if c.View and c.View.Parent then
			c.View.ImageColor3 = K.WHITE
		end
	end
	H.textIn(roll, 1)
	H.pillsIn(roll, 1)
end

-- the confetti falls once the pool can hold all of it (the burst's sparks go back first)
function R.confetti(roll)
	local want = roll.ConfettiWanted
	if not want or not roll.Pool then
		return
	end
	local n = H.high() and K.CONFETTI or math.floor(K.CONFETTI / 2)
	if roll.Pool:Live() + n <= K.POOL then
		roll.ConfettiWanted = nil
		roll.Pool:Confetti(K.CONFETTI, want)
	end
end

function R.advance(roll)
	local t = os.clock() - roll.Start
	if roll.Revealed then
		roll.AgainClock = (roll.AgainClock or 0) + 1
		-- (every 8 heartbeats for the balance and the policy; on the frame the reveal arms or a tap disarms it)
		if roll.AgainClock % 8 == 0 or H.armed() ~= roll.Armed then
			H.refreshAgain()
		end
		R.confetti(roll)
		return
	end
	if roll.SkipWanted then
		R.reveal(roll, true)
		return
	end
	local s = roll.Sched
	if roll.HasStrip and next(roll.Strips) ~= nil then
		if not roll.StartPlayed and t >= s.IntroEnd then
			roll.StartPlayed = true
			H.sfx("SpinStart", K.QUIET)
		end
		R.strips(roll, t)
		R.landStep(roll, t)
	end
	R.warmOne(roll)
	if t >= s.LandEnd and not roll.HeroBuilt then
		R.rise(roll)
	end
	R.riseStep(roll, t)
	if t >= s.RiseEnd and next(roll.Strips) ~= nil then
		R.dropStrips(roll)
	end
	for j = 1, roll.N do
		local e = roll.Eggs[j]
		if e then
			if e.State == "Rise" and t >= s.CrackAt[j] then
				R.crack(roll, j)
			end
			if e.State == "Crack" then
				if t >= s.BurstAt[j] then
					R.burst(roll, j)
				else
					R.shake(roll, j, t - s.CrackAt[j])
				end
			end
			if e.State == "Burst" and t >= s.OpenAt[j] then
				e.State = "Open"
				if e.Egg then
					e.Egg:SetAttribute("State", "Open")
				end
			end
		end
	end
	if t >= s.RevealAt then
		R.reveal(roll, false)
		return
	end
	roll.Phase = R.phaseAt(roll, t)
	if EggStage._InjectPhaseError ~= nil and roll.Phase == EggStage._InjectPhaseError then
		error("injected phase error (" .. tostring(roll.Phase) .. ")")
	end
end

-- builds one pulled pet's model ahead of the reveal (one build a frame, while the strip runs). S.Warm[petId]: true =
-- built, false = its build failed (never tried again this session: review round 1, a failing build ran every frame and
-- kept the later pulls cold), nil = not tried yet
function R.warmOne(roll)
	local builder = nil
	for _, pull in ipairs(roll.Pulls) do
		if S.Warm[pull.PetId] == nil then
			builder = builder or H.lazy("Builder", Shared, "PetBuilder")
			if not (builder and type(builder.Build) == "function") then
				return -- no builder (yet): nothing is marked, the next frame asks again
			end
			local ok, model = pcall(builder.Build, pull.Def, { Scale = 1 })
			if ok and typeof(model) == "Instance" then
				model:Destroy()
				S.Warm[pull.PetId] = true
			else
				S.Warm[pull.PetId] = false
			end
			return
		end
	end
end

-- the one Heartbeat: the phases, then the spark pool (driven from here: no Heartbeat of its own)
function R.step(dt)
	local roll = S.Roll
	if not roll then
		return
	end
	local ok, err = pcall(R.advance, roll)
	if not ok and S.Roll == roll then
		H.warnOnce("phase", err)
		H.teardown("Error")
		return
	end
	if S.Roll == roll and roll.Pool then
		pcall(roll.Pool.Step, roll.Pool, tonumber(dt) or (1 / 60))
	end
end

----------------------------------------------------------------------
-- open, rolls, exits
----------------------------------------------------------------------
function H.open()
	if not B.gui() then
		return false
	end
	-- (roll-look, spec 16.15 "The HUD hides") every other Enabled ScreenGui goes off while the stage shows (HatchLook.KEEP
	-- and Roblox's own stay), and one added meanwhile too; every teardown switches them back on (HatchLook.RestoreHud)
	local pg = S.Gui.Parent
	HatchLook.HideHud(pg, S.Gui)
	S.Conns[#S.Conns + 1] = pg.ChildAdded:Connect(function(child)
		H.safe("hud", HatchLook.HideOne, child)
	end)
	if not S.Beat then
		S.Beat = RunService.Heartbeat:Connect(R.step)
	end
	S.Conns[#S.Conns + 1] = S.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		H.safe("resize", H.relayout)
	end)
	S.Conns[#S.Conns + 1] = LocalPlayer:GetAttributeChangedSignal(Config.Attr.InMatch):Connect(function()
		if H.inMatch() and (S.Roll or S.Gui) then
			H.teardown("Match")
		end
	end)
	S.Conns[#S.Conns + 1] = ClientSettings.Changed:Connect(function(key)
		if key == "FastHatch" then
			H.paintFast(S.Roll)
		end
	end)
	-- (held-calls I1) the Put in team plank's answers: the sync that shows the pet in the team, a refusal
	S.Conns[#S.Conns + 1] = State.Changed:Connect(function()
		H.safe("teamSync", H.teamSync)
	end)
	local notify = H.remote("Notify")
	if notify then
		S.Conns[#S.Conns + 1] = notify.OnClientEvent:Connect(function(_, kind)
			if kind == "bad" then
				H.safe("teamBad", function()
					H.teamBack(S.Roll)
				end)
			end
		end)
	end
	if not S.Bound then
		S.Bound = true
		pcall(function()
			ContextActionService:BindActionAtPriority(K.BACK_ACTION, function(_, inputState)
				if inputState == Enum.UserInputState.Begin then
					H.safe("back", EggStage.Back)
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 1, Enum.KeyCode.ButtonB)
		end)
	end
	local mc = H.menu()
	if mc and type(mc.SetTouchHidden) == "function" then
		pcall(mc.SetTouchHidden, "Hatch", true)
	end
	return true
end

function H.startRoll(roll)
	S.Roll = roll
	roll.Start = os.clock()
	roll.Phase = "Intro"
	-- (held-calls I1) the team offer first: the layout reserves its sign row and its plank
	local okOffer, offer = pcall(H.offer, roll)
	roll.Offer = okOffer and offer or nil
	roll.TeamState = roll.Offer and "Offer" or nil
	S.Lay = L.compute(roll.N, roll)
	B.roll(roll)
	-- (owner's log 2026-11-27, "[EggStage] resize: ...HatchLook:1326") the roll is published above before its chips exist:
	-- a resize signalled while B.roll builds (a new NimbusHatch's first layout can fire it at once) is held (H.relayout)
	-- and taken here, the layout read again for the new screen
	roll.Built = true
	if roll.ResizedInBuild then
		roll.ResizedInBuild = nil
		S.Lay = L.compute(roll.N, roll)
	end
	H.apply()
	-- the intro: the dim, the vignette, the title sliding down
	if S.Dim and S.Dim.BackgroundTransparency > K.DIM then
		H.tween(S.Dim, roll.T.Intro, { BackgroundTransparency = K.DIM })
	end
	for _, edge in ipairs(S.Vignette:GetChildren()) do
		if edge:IsA("Frame") and edge.BackgroundTransparency > K.VIGNETTE then
			H.tween(edge, roll.T.Intro, { BackgroundTransparency = K.VIGNETTE })
		end
	end
	local title = roll.UI.Title
	local final = title.Position
	title.Position = final + UDim2.fromOffset(0, -20)
	H.tween(title, roll.T.Intro, { Position = final })
	-- the world behind: the blur and the cool tint (High only; one effect + the "Hatch" preset, ours)
	S.Dimmed = true
	pcall(HatchFx.Dim, true, roll.T.Intro)
end

function H.finishRoll()
	local roll = S.Roll
	S.Roll = nil
	if roll then
		roll.Dead = true
		for _, v in ipairs(roll.Views) do
			pcall(v.Destroy)
		end
		roll.Views = {}
		for _, key in ipairs({ "Rays", "Shock", "Pool" }) do
			local fx = roll[key]
			if fx then
				pcall(fx.Destroy, fx)
			end
		end
		for _, e in pairs(roll.Eggs) do
			if e.Ring then
				pcall(e.Ring.Destroy, e.Ring)
			end
			if e.V3 then
				pcall(e.V3.Destroy, e.V3)
				e.V3 = nil
			end
		end
		roll.Sounds = {}
	end
	if S.Stars then
		pcall(S.Stars.Destroy)
		S.Stars = nil
	end
	H.cancelTweens(true)
	S.FlashTw = nil
	S.FlashToken = (S.FlashToken or 0) + 1
	S.Punch = nil -- (it lives in the roll's Hero, destroyed below)
	if S.Content then
		for _, child in ipairs(S.Content:GetChildren()) do
			if child ~= S.Fit then
				child:Destroy()
			end
		end
	end
	if S.Flash then
		S.Flash.BackgroundTransparency = 1
	end
end

function H.namesOf(roll, out)
	for _, p in ipairs(roll.Pulls) do
		out[#out + 1] = p.Def.Name
	end
	return out
end

-- every exit ends here: the pulls not shown yet are toasted, then everything this module made goes, then Closed(reason)
function H.teardown(reason)
	local roll = S.Roll
	if not roll and not S.Gui then
		return
	end
	if reason ~= "Done" then
		local names = {}
		-- the roll's pulls unless its reveal was fully built (an error inside R.reveal leaves RevealBuilt nil)
		if roll and (not roll.Revealed or not roll.RevealBuilt) then
			H.namesOf(roll, names)
		end
		for _, result in ipairs(S.Queue) do
			local queued = H.makeRoll(result)
			if queued then
				H.namesOf(queued, names)
			end
		end
		S.Queue = {}
		if #names > 0 then
			H.toast(K.TEXT.Hatched .. table.concat(names, ", "))
		end
		H.stopSounds(roll) -- (DONE lets the reveal's sound ring out; every other exit stops the roll's sounds)
	end
	EggStage._InjectPhaseError = nil
	H.finishRoll()
	if S.Dimmed then
		S.Dimmed = false
		pcall(HatchFx.Dim, false, 0.35)
	end
	if S.Beat then
		S.Beat:Disconnect()
		S.Beat = nil
	end
	for _, conn in ipairs(S.Conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	S.Conns = {}
	if S.Bound then
		S.Bound = false
		pcall(function()
			ContextActionService:UnbindAction(K.BACK_ACTION)
		end)
	end
	local mc = H.menu()
	if mc and type(mc.SetTouchHidden) == "function" then
		pcall(mc.SetTouchHidden, "Hatch", false)
	end
	H.safe("hud", HatchLook.RestoreHud)
	if S.Gui then
		S.Gui:Destroy()
	end
	S.Gui, S.Stage, S.Content, S.Fit, S.Dim, S.Flash, S.Vignette, S.Lay, S.Punch = nil, nil, nil, nil, nil, nil, nil, nil, nil
	pcall(EggStage.Closed.Fire, EggStage.Closed, reason)
end

-- the backdrop at rest (after its tweens were cancelled): the dim, the vignette edges, no flash (keepFlash: the
-- reveal's start, where the burst's flash plays on)
function H.settleBackdrop(keepFlash)
	if S.Dim then
		S.Dim.BackgroundTransparency = K.DIM
	end
	if S.Vignette then
		for _, edge in ipairs(S.Vignette:GetChildren()) do
			if edge:IsA("Frame") then
				edge.BackgroundTransparency = K.VIGNETTE
			end
		end
	end
	if S.Flash and not keepFlash then
		S.Flash.BackgroundTransparency = 1
	end
end

function H.relayout()
	local roll = S.Roll
	if not roll or not S.Content then
		return
	end
	if not roll.Built then
		roll.ResizedInBuild = true -- (a half-built roll: H.startRoll lays it out for the new screen once B.roll is done)
		return
	end
	H.cancelTweens(true)
	S.FlashToken = (S.FlashToken or 0) + 1
	S.Lay = L.compute(roll.N, roll)
	H.settleBackdrop()
	if S.Punch then
		S.Punch.Scale = 1 -- (roll-look: a punch cut short by the resize)
	end
	if roll.UI.Strips then
		roll.UI.Strips.Position = UDim2.fromOffset(0, 0)
		roll.UI.Strips.Size = UDim2.fromScale(1, 1)
	end
	-- (review round 2) once the eggs have lifted out (the rise began) the strips are only leaving: a resize drops them now
	-- instead of rebuilding their cards (H.applyStrips) and snapping them back on the screen until the rise's end
	if roll.HeroBuilt and next(roll.Strips) ~= nil then
		R.dropStrips(roll)
	end
	for _, c in pairs(roll.Cols) do
		c.Pop.Scale = 1
	end
	roll.PopDone = roll.Revealed
	-- a resize mid-rise ends the rise where it was going (H.apply puts the eggs and pedestals at their new places)
	roll.Rising = false
	for _, e in pairs(roll.Eggs) do
		if e.Pop and e.State == "Rise" then
			e.Pop.Scale = 1
		end
	end
	H.apply()
	H.settleHero(roll)
	if roll.Revealed then
		H.settleChain(roll) -- (roll-look) every letter at 1, the silhouette filled, the text and the pills in place
	end
	-- (roll-look) the strips at rest: the window's bounce done and its tell colour snapped; (look review) a landed card at
	-- rest (its hop done: no scale)
	for _, st in pairs(roll.Strips) do
		if st.Win then
			st.Win:Rest()
		end
		local cell = st.Landed and H.landedCell(st)
		if cell then
			HatchLook.SetPop(cell.Card)
		end
	end
	-- the overlay at rest: the shock gone, the rays shown only where they stay (Legendary and up on the reveal) or while a
	-- burst's tail would still play (they go with the next burst or the reveal)
	if roll.Shock then
		roll.Shock:Hide()
	end
	if roll.Rays and roll.Rays.Frame then
		if roll.Revealed and H.order(roll.Pulls[roll.Best].Rarity) >= K.LOUD_FROM then
			roll.Rays.Frame.Visible = true
			roll.Rays.Frame.GroupTransparency = K.LOOK.RAYS_TEXT
			roll.Rays:Spin(true)
		elseif not roll.Revealed and roll.TweakRays and not roll.RaysAt then
			-- (roll-look) Gemini's tweak played and no burst yet: the faint turning rays stay
			roll.Rays.Frame.Visible = true
			roll.Rays.Frame.GroupTransparency = K.LOOK.TWEAK.Rays
			roll.Rays:Spin(true)
		else
			roll.Rays:Hide()
		end
	end
end

-- (review round 2) the reveal is armed ARM_AFTER after it appeared and ARM_QUIET after the last tap on the stage;
-- (roll-look review round 1) and not before the pills' rise is in place (roll.ArmAt, R.chain: 1.0 s from Legendary; and
-- roll.PillK at 1, so a late frame never arms a pill still sliding in)
function H.armed()
	local roll = S.Roll
	if not (roll and roll.Revealed and roll.RevealedAt) then
		return false
	end
	local now = os.clock()
	return now - roll.RevealedAt >= (roll.ArmAt or K.ARM_AFTER) and now - S.LastTap >= K.ARM_QUIET and (roll.PillK or 1) >= 1
end

-- one tap on the stage (the Dim, the Skip chip, SPIN AGAIN or DONE; Esc and B are keys, not taps): returns whether the
-- reveal was armed before it, then restarts the wait, so a mash never arms SPIN AGAIN
function H.press()
	local armed = H.armed()
	S.LastTap = os.clock()
	return armed
end

-- a tap anywhere outside the buttons, or the Skip chip: skip before the reveal (at once, spec 16.4), close it once armed
function H.tap()
	local roll = S.Roll
	if not roll then
		return
	end
	local armed = H.press()
	if roll.Revealed then
		if armed then
			EggStage.Done()
		end
	else
		EggStage.Skip()
	end
end

-- DONE: closes the reveal (or plays the next queued result) once armed
function H.doneTap()
	if H.press() then
		EggStage.Done()
	end
end

-- SPIN AGAIN: a new paid request once armed, and only while it shows enabled (no reason, not pending). (fix round 1) Its
-- coin-and-price form (the shortest phone with a team offer) has no room for the reason's words: an armed tap on it while
-- it cannot be paid says why (a hint) and buys nothing
function H.againTap()
	local roll = S.Roll
	local btn = roll and roll.UI.Again
	local armed = H.press()
	if armed and btn and btn:GetAttribute("Disabled") ~= true then
		H.again()
	elseif armed and btn and roll.AgainWhy and not S.Pending and S.Lay and S.Lay.AgainIcon == true then
		H.toast(roll.AgainWhy)
	end
end

-- (held-calls I1, pick A) Put in team: one armed tap sends BattleRequest("TeamSet", the active preset, the team with the
-- new key in the weakest's slot, or the empty one) and the plank waits, disabled; only the sync that shows the key in the
-- active team turns it to "In your team" (stone, the check mark, DONE green again: H.teamSync); a "bad" Notify or
-- TEAM_WAIT s without that sync puts the green plank back (H.teamBack)
function H.teamTap()
	local roll = S.Roll
	local btn = roll and roll.UI.Team
	-- (fix round 1) never while a Spin again waits for its answer (H.refreshAgain shows it disabled then)
	if not (H.press() and btn and btn.Parent and roll.Revealed and roll.Offer and roll.TeamState == "Offer") or S.Pending then
		return
	end
	local remote = H.remote("BattleRequest")
	if not remote then
		return
	end
	roll.TeamState = "Wait"
	roll.TeamToken = (roll.TeamToken or 0) + 1
	local token = roll.TeamToken
	remote:FireServer("TeamSet", roll.Offer.Preset, roll.Offer.Keys)
	H.paintTeam(roll)
	task.delay(K.TEAM_WAIT, function()
		if S.Roll == roll and roll.TeamToken == token and not roll.Dead then
			H.safe("teamWait", H.teamBack, roll)
		end
	end)
end

-- the plank as its state says: "Offer" green (DONE stone), "Wait" the same words disabled (H.refreshAgain), "In" the
-- stone "In your team" with the check mark (DONE green: the view's one green action again)
function H.paintTeam(roll)
	local btn = roll and roll.UI.Team
	if not (btn and btn.Parent) then
		return
	end
	local inTeam = roll.TeamState == "In"
	roll.UI.TeamParts.Label.Text = inTeam and "In your team" or (roll.N > 1 and "Put best in team" or "Put in team")
	HatchLook.SetPillKind(btn, inTeam and "Stone" or "Green")
	if (btn:GetAttribute("Ticked") == true) ~= inTeam then
		HatchLook.PillTick(btn, inTeam)
	end
	HatchLook.SetPillKind(roll.UI.Done, inTeam and "Green" or "Stone")
	roll.AgainKey = nil
	H.refreshAgain()
end

-- a waiting TeamSet that was refused ("bad" Notify) or never answered: the offer stands again
function H.teamBack(roll)
	if roll and roll.TeamState == "Wait" then
		roll.TeamState = "Offer"
		roll.TeamToken = (roll.TeamToken or 0) + 1
		H.paintTeam(roll)
	end
end

-- (fix round 1) what an offer shows and sends: its key, the slot, the preset, the weakest pet, the shown power, the keys
function H.offerSig(o)
	if type(o) ~= "table" then
		return ""
	end
	local keys = {}
	for i, k in ipairs(type(o.Keys) == "table" and o.Keys or {}) do
		keys[i] = tostring(k)
	end
	return table.concat({ tostring(o.Key), tostring(o.Slot), tostring(o.Preset), tostring(o.WeakestKey), Theme.Short(tonumber(o.Power) or 0), table.concat(keys, ",") }, "|")
end

-- (fix round 1, the review's race finding) a sync that changed the active team while the revealed plank offers (a team
-- set some other way, a pet levelled): the offer is read again. A changed one renames the line and changes what the tap
-- sends (the sign laid out again); none any more hides the line and the plank and gives Done its green back (the stage
-- laid out without them, as a resize lays it out)
function H.reoffer(roll)
	local okOffer, fresh = pcall(H.offer, roll)
	fresh = okOffer and fresh or nil
	if fresh and H.offerSig(fresh) == H.offerSig(roll.Offer) then
		return
	end
	if fresh then
		roll.Offer = fresh
		if S.Lay then
			H.applyReveal(roll, S.Lay)
		end
		return
	end
	roll.Offer, roll.TeamState = nil, nil
	roll.TeamToken = (roll.TeamToken or 0) + 1
	for _, c in pairs(roll.Cols) do
		if c.PowerLine then
			c.PowerLine.Visible = false
		end
	end
	HatchLook.SetPillKind(roll.UI.Done, "Green")
	H.relayout()
end

-- a sync: the key in the ACTIVE preset turns the plank to "In your team" (whoever put it there)
function H.teamSync()
	local roll = S.Roll
	if not (roll and roll.Offer and roll.UI.Team and roll.TeamState ~= "In") then
		return
	end
	local ok, teams = pcall(State.Teams)
	if not (ok and type(teams) == "table" and type(teams.Presets) == "table") then
		return
	end
	local preset = math.floor(tonumber(teams.Active) or 1)
	for _, k in ipairs(teams.Presets[preset] or {}) do
		if k == roll.Offer.Key then
			roll.TeamState = "In"
			roll.TeamToken = (roll.TeamToken or 0) + 1
			H.paintTeam(roll)
			return
		end
	end
	-- (fix round 1) a standing offer (not one waiting for its TeamSet's answer) is read again
	if roll.TeamState == "Offer" and roll.Revealed then
		H.reoffer(roll)
	end
end

function H.again()
	local roll = S.Roll
	if not roll or not roll.Revealed or not roll.Roulette then
		return
	end
	if EggStage.Request(roll.Roulette.Id, roll.Currency, roll.N > 1 and 3 or 1) then
		S.PendFrom = "Again"
	end
end

----------------------------------------------------------------------
-- public API
----------------------------------------------------------------------
function EggStage.Init()
	if S.Inited then
		return
	end
	S.Inited = true
	-- (egg-cards review round 1) the card pictures fetched at the client's start, well before a first roll shows them
	H.safe("PreloadEggImages", HatchLook.PreloadEggImages)
	local remote = H.remote("RouletteResult")
	if remote then
		remote.OnClientEvent:Connect(function(result)
			H.safe("RouletteResult", EggStage._Answer, result)
		end)
	else
		H.warnOnce("Init", "the RouletteResult remote is unavailable")
	end
end

function EggStage.Show(result)
	local roll = H.makeRoll(result)
	if not roll then
		if type(result) == "table" and result.Ok ~= false then
			H.toast(K.TEXT.Fallback)
		end
		return false
	end
	if S.Roll then
		S.Queue[#S.Queue + 1] = result
		return true
	end
	if not H.open() then
		H.toast(K.TEXT.Hatched .. table.concat(H.namesOf(roll, {}), ", "))
		return false
	end
	-- (egg-cards review round 1) asks again before the strip is built: nothing once Init's preload sent every url
	H.safe("PreloadEggImages", HatchLook.PreloadEggImages)
	H.startRoll(roll)
	pcall(EggStage.Opened.Fire, EggStage.Opened)
	return true
end

function EggStage._Answer(result)
	local fromAgain = S.PendFrom == "Again"
	S.Pending = false
	S.PendToken = S.PendToken + 1
	S.PendFrom = nil
	pcall(EggStage.Answered.Fire, EggStage.Answered, result)
	if type(result) ~= "table" then
		H.refreshAgain()
		return
	end
	if result.Ok == false then
		local reason = (type(result.Reason) == "string" and result.Reason ~= "") and result.Reason or K.TEXT.Failed
		H.toast(reason)
		H.refreshAgain()
		return
	end
	local roll = S.Roll
	if roll and roll.Revealed and fromAgain and #S.Queue == 0 then
		local nextRoll = H.makeRoll(result)
		if nextRoll then
			H.finishRoll()
			H.startRoll(nextRoll)
			return
		end
	end
	EggStage.Show(result)
end

function EggStage.Request(rouletteId, currency, spins)
	if S.Pending then
		return false
	end
	local now = os.clock()
	if now - S.LastFire < K.FIRE_GAP then
		return false
	end
	local roulette = H.roulette(rouletteId)
	if not roulette then
		return false
	end
	spins = (spins == 3) and 3 or 1
	currency = (currency == "Gems" or roulette.Id == K.SECRET_ID) and "Gems" or "Tokens"
	if roulette.Id == K.SECRET_ID then
		spins = 1 -- the Secret Roulette is x1 only (spec 13 call 2)
	end
	if H.inMatch() then
		H.toast(K.TEXT.Match)
		return false
	end
	local price = H.price(roulette, currency) * spins
	if not H.spinOpen(currency) then
		-- (lobby-shop 16.12, the owner's pick A: token spins need the same "allowed" answer, while the Store is on)
		H.toast(currency == "Gems" and K.TEXT.Policy or K.TEXT.TokenPolicy)
		return false
	end
	if H.balance(currency) < price then
		H.toast("You need " .. Util.Commas(price) .. (currency == "Gems" and " Gems" or " Cloud Tokens") .. " for that.")
		return false
	end
	local remote = H.remote("BuyRoulette")
	if not remote then
		return false
	end
	local ok = pcall(function()
		remote:FireServer(roulette.Id, currency, spins)
	end)
	if not ok then
		return false
	end
	S.LastFire = now
	S.Pending = true
	S.PendFrom = nil
	S.PendToken = S.PendToken + 1
	local mine = S.PendToken
	pcall(EggStage.Pending.Fire, EggStage.Pending, roulette.Id, currency, spins)
	H.refreshAgain()
	task.delay(K.WAIT_TIMEOUT, function()
		if S.Pending and S.PendToken == mine then
			S.Pending = false
			S.PendFrom = nil
			H.toast(K.TEXT.NoAnswer)
			H.refreshAgain()
		end
	end)
	return true
end

function EggStage.IsPending()
	return S.Pending == true
end

function EggStage.IsShowing()
	return S.Roll ~= nil
end

function EggStage.Phase()
	return S.Roll and S.Roll.Phase or nil
end

function EggStage.Skip()
	local roll = S.Roll
	if roll and not roll.Revealed then
		roll.SkipWanted = true
	end
end

function EggStage.Back()
	local roll = S.Roll
	if not roll then
		return
	end
	if roll.Revealed then
		EggStage.Done()
	else
		EggStage.Skip()
	end
end

function EggStage.Done()
	local roll = S.Roll
	if not roll then
		return
	end
	if not roll.Revealed then
		EggStage.Skip()
		return
	end
	while #S.Queue > 0 do
		local nextRoll = H.makeRoll(table.remove(S.Queue, 1))
		if nextRoll then
			H.finishRoll()
			H.startRoll(nextRoll)
			return
		end
	end
	H.teardown("Done")
end

function EggStage.Close()
	if S.Roll or S.Gui then
		H.teardown("Close")
	elseif #S.Queue > 0 then
		local names = {}
		for _, result in ipairs(S.Queue) do
			local queued = H.makeRoll(result)
			if queued then
				H.namesOf(queued, names)
			end
		end
		S.Queue = {}
		if #names > 0 then
			H.toast(K.TEXT.Hatched .. table.concat(names, ", "))
		end
	end
end

function EggStage.IsPrewarmed(petId)
	return S.Warm[petId] == true
end

function EggStage.Stats()
	local n = 0
	if S.Gui and S.Gui.Parent then
		n = 1
		local skip = {}
		for _, d in ipairs(S.Gui:GetDescendants()) do
			local cur = d.Parent
			local inside = false
			while cur and cur ~= S.Gui do
				if skip[cur] or cur:IsA("ViewportFrame") then
					inside = true
					break
				end
				cur = cur.Parent
			end
			if inside then
				skip[d] = true
			else
				n = n + 1
			end
		end
	end
	local tweens = 0
	for _, set in ipairs({ S.Tweens, S.Overlay }) do
		for tw in pairs(set) do
			local ok, playing = pcall(function()
				return tw.PlaybackState == Enum.PlaybackState.Playing
			end)
			if ok and playing then
				tweens = tweens + 1
			end
		end
	end
	local sparks = 0
	if S.Roll and S.Roll.Pool then
		local ok, live = pcall(S.Roll.Pool.Live, S.Roll.Pool)
		sparks = ok and tonumber(live) or 0
	end
	local effects = 0
	if S.Gui and S.Gui.Parent then
		local ok, fx = pcall(HatchFx.Stats)
		effects = ok and type(fx) == "table" and tonumber(fx.Effects) or 0
	end
	return { Instances = n, Tweens = tweens, Sparks = sparks, Effects = effects, Heartbeats = S.Beat and 1 or 0 }
end

return EggStage
