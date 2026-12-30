-- DungeonController (client, Phase 5, dungeonclient W4): the Dungeon window, the run card, the loot / chest toasts, the
-- End card and the dungeon mood (ARCHITECTURE_V3.md "Phase 5 build contract" 5.3, 5.6, 5.7, 6.4, 6.6).
--
--   DungeonController.Init()
--   DungeonController.Open(floor|nil, portal|nil) -> bool   the Dungeon side panel (Portal_Dungeon's DungeonPrompt is
--                                             handed over by ArenaController; OpenPanel("Dungeon", { Floor }) from the
--                                             server: the tutorial / the prompt). Refused (false) inside a run / a match.
--   DungeonController.Close()
--   DungeonController.IsOpen() -> bool, EndShown() -> bool (the End card is up)
--   DungeonController.Request(action, a, b) -> bool   DungeonRequest(action, a, b), spaced per action (K.FIRE_GAP);
--                                             the server validates everything (DungeonService ladder + cooldowns)
--   DungeonController.GetState() -> { Window, Floor, Lobby, Run, End, Loot, Totals, Ready, Lit, CardMode, Countdown, Fade,
--                                     Door, Enter, Walk, Shoulder }
--   DungeonController.Opened / Closed (Util.Signal)
--
-- What the player sees
--   * The Dungeon window (a NeonKit side panel, 640 x 860 design px, Purple; docked right on landscape screens, a
--     bottom sheet on portrait phones; never dims the screen): the record ("Best: floor 5 - 7 clears - 12 runs") and
--     the team power; the 12 floors (element orb, name, "Cleared" / "Recommended power 512" / "Clear floor 6 first";
--     the next floor to beat marked NEXT); then the party box: SOLO / PARTY + the open parties ("Ava's party - Floor 3
--     - 2/4 - JOIN", "in room 2 - JOIN"), or the own party (members with READY ticks, team power, the leader's crown
--     and KICK (x), READY / START / LEAVE, the countdown "Dungeon in 5..." / "Starting in 30 - press READY").
--     READY flips at once (optimistic) and the next Lobby payload says what the server decided.
--     (held-calls I6, the owner's pick A) the own party's title row ends in a green + Invite block (Roblox's own invite
--     window, HudController.PromptInvite) while Roblox lets the player invite (HudController.CanInvite: one question a
--     session; once more about 30 s after an error) and the party has a free seat: W.invitePlan (PC on today's 26 px row, 32
--     at the dock's 1.25 for the full-size plus (whole px); every touch screen, phones too (the I6 follow-up of 2026-12-21:
--     the phones' 56 px title row pushed rows under the fold), on the free end of the Ready / Leave row instead, the owner's
--     Q6 (c), in the kit's full frame and lip like Ready / Leave, the owner's Q5; the PC title-row block keeps the slim edge
--     2 / lip 4); the title then reads its short form where
--     the full one does not fit beside it.
--     Team balance: the party box starts with UI/TeamFaces (the three faces, Edit team; back here on the same floor); SOLO /
--     PARTY / JOIN / READY / START with an empty team open the Pets window in pick mode and send nothing (TeamFaces.Ensure).
--   * The run card (ScreenGui NimbusDungeonRun): on desktops a side card at the right edge between the enemy list and
--     the battle buttons ("Floor 3 - Frozen Crypt", "Room 2 / 4" pips with the boss room crowned, "Wave 1 / 3",
--     the status: "Walk into the room", "Go to the door and press E" / "Waiting for 1 more (Ava)" (dungeon-fixes
--     decision 2: no room changes by timer; the door's EnterPrompt E goes through ProximityPromptService on the
--     server, this controller sends nothing for it), "Pick ONE chest!" (bug batch 2 #14: no CHEST button; each
--     member walks to ONE chest of the alcove and presses its E prompt, the server rolls that chest's own drop; once
--     I picked or Run.ChestOwed does not list me, the pocket's other ChestPrompts are switched off locally),
--     member chips with Downed / Left, the loot so far, LEAVE (two presses -> DungeonRequest("Quit"))); on phones a one-line
--     chip in Roblox's top band. The party countdown uses the same card while the window is closed. Loot and chest
--     toasts flash inside it ("Room 2 cleared! +$340 +24 tokens +70 XP"). The End card (totals, first clear, unlock,
--     new best) sits at the right (desktop / landscape) or under the top bar (portrait), never in the centre.
--     A lost floor (Wipe / Timeout) shows client/Controllers/LossScreen instead (R.showLoss; team balance).
--     (held-calls I2 cards) Play on: where the server sends DungeonState "Restart" for this run (a birth Open while the
--     party is inside, its For when the window opens, a Go, an Off), OK's place holds the restart row (R.restartItems,
--     BattleController's opts.Actions): the leader's / solo's [Leave][Again][Next floor] (locked until the For; the leader
--     waits for the party, owner Q-I2-1 (b)), a member's [Leave][The leader picks what's next], after a Go
--     [Leave][Floor N starts in N] for everyone (solo too, Q-I2-5). The card stays up for the whole window (Q-I2-2) and the
--     note comes back on a member's screen (CL4: one ack "Stay" within 0.7 s on screen; Leave and a window over it send
--     the decline, CL6). No record, an Off before the End, a loss: today's card with OK, byte for byte. A row over the
--     touch RUN / DASH keys steps them aside while it shows (as a phone's End card's do).
--   * Lighting: LightingStack.Push("Dungeon", preset, 1.5) when a run starts (darker ambient, ColorCorrection Brightness
--     -0.12 / Contrast 0.1 / a warm grey tint, Atmosphere density +0.15; a tier mood read late is re-pushed over 2.5 s);
--     Pop("Dungeon", 2) on End or when the player is no longer in the pocket (InBattle released); 0 s on an End under
--     a black fade (kit-b S3, sky audit F9: Config.Sky.Transitions.Zone; was 1 s each). The music follows the same
--     switch: SoundFx.SetLayer("Dungeon", true / false) (the Dungeon track while the run lasts; BattleController's
--     Battle layer wins in the boss room).
--   * Sounds: SoundFx "Reward" when the chest pays out (DungeonState "Chest") and when a room's loot comes in (not
--     the third-of-the-XP consolation of a lost run).
--   * Camera (wave 6): while a run lasts, R.camClamp (RenderStep NimbusDungeonCamBox at Camera + 1) keeps the camera
--     inside the pieces' camera boxes (DungeonBuilder's CamMin / CamMax): the boom from the Focus is cut on its own ray
--     where it leaves the box the Focus is in (CAM_MARGIN 0.6 inside; through a doorway it carries on in the next box,
--     at most 2 hops), so no zoom or turn shows the outside of a room, over a ceiling or across the chasm. First person
--     (a boom < 1 stud), a Scriptable camera (the walk-in, the entrance) and a Focus in no box are left alone.
--   * Camera (bug batch 2, #19): MovementController.SetZoomMax(K.ZOOM_RUN 14) with the first Run payload, so the camera
--     stays inside the 16-stud rooms; SetZoomMax(nil) (the normal 40) on End, when the run vanished without an End
--     (R.check) and, as a safety net, on any light-loop tick that finds the zoom capped with no run (every exit path).
--   * Doors: the room models' DoorOpen / EntranceOpen attributes play a local slide (copies of the bars sink into the
--     floor) in the player's own pocket.
--   * The room change fade (DungeonState "Fade" { Out, Hold, In }): ONE black full-screen Frame in its own ScreenGui
--     NimbusDungeonFade (IgnoreGuiInset, DisplayOrder K.FADE_ORDER 25: above the HUD 10, the battle HUD / run card 12
--     and the windows 20-23, below Notify 30); tweens to black over Out, holds (until the next room's Run payload,
--     at least Hold), back over In; never stuck: a FADE_SAFETY 6 s clear, leaving the run clears it at once, End lifts
--     it over Config.Sky.Transitions.Screen.Lift (0.3 s; kit-b S3).
--     (wave 6: the black waits up to FADE_SAFETY for the room: the server's payload can queue behind a big
--     replication; the old 3 s clear dropped the walk-in when it came late.)
--   * Wave 5 (bugs #15 / #26):
--     - The entrance (DungeonState "Enter" { Cover, Reveal, Element }, before the server teleports the party into the
--       hall after Cover): the camera rushes into the Dungeon gate's vortex (0.5 s, FOV 70 -> 55, the gate flares,
--       Whoosh), the screen fills with voxel blocks in the floor's element colour from the centre out (ScreenGui
--       NimbusDungeonEnter, DisplayOrder K.ENTER_ORDER 26; 16 x 9 / 9 x 16 portrait / 8 x 5 on Low graphics), they
--       hold until the run's first Run payload, then hop and fall away (Reveal). Any key / click / tap skips (the
--       cover snaps full, the reveal ends at once); ENTER_SAFETY 3 s, End and the run's InBattle release clear it.
--     - The room walk-in: when the next room's Run payload (Corridor / Threshold) arrives under the fade, the camera is
--       placed inside the room looking back through the doorway (Scriptable, FOV 60), the controls are off and, as the
--       fade lifts, the character walks itself (Humanoid:MoveTo, 6 studs/s) past the Threshold while the camera dollies
--       back, swings a little and opens to FOV 70; the first member across starts the fight on the server; then the
--       camera blends back (0.35 s) to where it was at the door and the controls return. Any key / click / tap skips
--       (the character is set at the Threshold). Never stuck: WALK_SAFETY 3 s, End, the InBattle release, the
--       character removed. Outside a fade (a late join, a rejoin) there is no walk-in.
--     - The dungeon camera: Humanoid.CameraOffset = DUNGEON_SHOULDER (a little over the right shoulder) for the run,
--       zero again on End / leaving the run. The Camera shake setting OFF turns off ONLY the hit shakes (player ruling
--       2026-10-28): the entrance rush, the walk-in shot and the FOV punch on big attacks play regardless (all short and
--       skippable). The rush is skipped when the camera is > ENTER_RUSH_MAX from the gate (no flight across the plaza).
--       MovementController.SetFovOverride / SetCinematic do the FOV and the walk speed (the one place that writes them
--       every frame).
-- Remotes: DungeonState (in), OpenPanel (in), DungeonRequest (out). One side panel at a time: opening it closes the
-- menu windows, the Pet Index, the Fusion / Care windows and the Arena windows; theirs close this one. Esc / gamepad
-- B / the red X / walking 40 studs away from the gate close it. Text is designed at 1080p (>= 18 design px).
-- Plain Lua 5.1-compatible syntax only. All fonts come from Theme roles; no asset ids.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7b) the dungeon's marks
local SignKit = require(Shared:WaitForChild("SignKit")) -- (kit-b U9-7) the cards' nails
local Remotes = require(Shared:WaitForChild("Remotes"))

local Client = script.Parent.Parent
local UI = Client:WaitForChild("UI")
local CloudUI = require(UI:WaitForChild("CloudUI"))
local NeonKit = require(UI:WaitForChild("NeonKit"))
local TeamFaces = require(UI:WaitForChild("TeamFaces"))
local State = require(Client:WaitForChild("State"))

local DungeonController = {}
DungeonController.Opened = Util.Signal()
DungeonController.Closed = Util.Signal()
-- (U9-7 look) MEASURE(label, text, width) -> Vector2: replaces TextService (Theme.MeasureLabel) for the End card's reason
-- line and the phone chip's width; tools/dump_gui.lua's renders pass the renderer's font metrics (the mock's GetTextSize is
-- a flat 0.5 em per character and never wraps)
DungeonController.Metrics = { MEASURE = nil }

----------------------------------------------------------------------
-- Tunables (design px of a 1080p screen unless noted)
----------------------------------------------------------------------
local K = {
	DISPLAY_ORDER = 23, -- the windows' layer (like the Arena windows)
	RUN_ORDER = 12, -- the run card: above the HUD (10) and the hotbar (11), below the windows
	PREF_W = 640,
	PREF_H = 860,
	SHORT = 560, -- a docked window lower than this uses the compact rows (landscape phones)
	FACES_NARROW = 560, -- a docked window narrower than this (phones) shows the team's faces in the Compact row
	TOUCH_H = 56, -- design px of the party box's buttons on a phone: >= 44 px under the 0.8 touch scale
	-- (held-calls I6) the + Invite block at the right end of the own party's title row: the row's height (PC: today's 26,
	-- the block on it; touch: TOUCH_H), the block's text (PC / touch), its pad either side of the plus and the word, and the
	-- gap between the title's words and the block
	TITLE_H = 26, INVITE_TEXT = 18, INVITE_TEXT_TOUCH = 20, INVITE_PAD = 12, INVITE_GAP = 8,
	-- (stand-in fix round 1) the block's edge (design px, its EdgePx), the screen px of air its drawn edge keeps off Leave's
	-- on a short layout, and the pads it may narrow to there (the Obby block's touch pad is 10)
	INVITE_EDGE = 2, INVITE_AIR = 4, INVITE_PADS_SHORT = { 12, 10, 8, 6 },
	-- (stand-in fix round 3) the block's lip (design px, its LipPx) and the screen px of face its plus keeps above and below
	-- (stand-in fix round 6, the owner's answer Q5 of 2026-12-17) INVITE_EDGE / INVITE_LIP are the title row's block only (PC,
	-- phones: slim as built); on the Ready / Leave row the block takes the kit's full frame (CloudUI.SignMetrics: edge 5 /
	-- lip 8, the finish, the shadow) like Ready / Leave, so its word sits on their line
	INVITE_LIP = 4, INVITE_ICON_AIR = 1,
	-- (stand-in fix round 5, the owner's answer of 2026-12-17) on the Ready / Leave row (Q6 (c)) the block's text is Ready /
	-- Leave's own size (W.button's 20: 16 px at the dock's 0.8); the pad narrows first, down to these, before the text does
	-- (stand-in fix round 6: down to 2, as the kit's 5 px edge on the row costs the cap 2.5 design px at 0.8; see invitePlan)
	INVITE_PADS_ROW = { 12, 10, 8, 6, 5, 4, 3, 2 }, INVITE_TEXTS_ROW = { 20, 19, 18 },
	JUMP_INSET = 110, -- design px a landscape phone's button row keeps free on its right
	LIST_MIN_SHORT = 66, -- design px of the floor list on a landscape phone: (U9-7 look) one whole row (the 8 px pad, a 52 px
	-- row, the 6 px gap: the next row starts at the edge), the team and SOLO / PARTY under it
	FIRE_GAP = 0.3, -- seconds between two sends of the same request
	-- (hc-small3 fix round 3) seconds the party box ignores taps after it became another box (W.boxWait), and after an ignored tap
	-- (fix round 4) BOX_MAX: the wait is over for good this long after the change, however fast the player keeps tapping
	BOX_WAIT = 0.7, BOX_QUIET = 0.5, BOX_MAX = 1.5,
	-- ... but these act at once: they stand left of LEAVE (KICK: beside another member), where no tap on JOIN / PARTY / LEAVE lands
	BOX_NOW = { ReadyButton = true, StartButton = true, KickButton = true },
	WALK_AWAY = 40, -- studs from the gate that close a window opened there
	FLOORS = 12,
	ROW_H = 66,
	ROW_H_SHORT = 52,
	MEMBER_H = 46,
	MEMBER_H_SHORT = 40,
	CARD_W = 330, -- the desktop run card
	CARD_LIP = 6, -- (kit-b U9-7) design px of the run / End card's lip (NeonKit's Sign card: the body sits above it)
	CHIP_H = 50, -- the phone chip (design px; scale 0.8)
	-- (U9-7 review) where the chip goes (R.placeChip): screen px unless noted
	CHIP_SCALE = 0.8,
	CHIP_MAX_W = 520, -- design px of a chip in Roblox's top band at most (it is as wide as the free span there) ...
	CHIP_BAND_MIN = 200, -- ... which must hold this much (the text keeps about 140 design px beside LEAVE), else it drops
	CHIP_DROP_W = 320, -- design px of a chip under the band ("Pick ONE chest! 0:40" whole beside LEAVE)
	CHIP_UPS_W = 48, -- (review C, C21) design px more for a loot flash's level-up count (the chevron, "3" and the 6 px gap)
	CHIP_LEAVE_W = 102, -- design px of a chip that is its LEAVE alone (the 92 px button, 5 px each side)
	CHIP_RIGHT = 60, -- the band's right end kept free: Roblox's "..." button (44 px, 12 px off the edge) and 4 px
	CHIP_EDGE = 20, -- a dropped chip's right margin (the HUD's touch margin: the strips' right edge)
	CHIP_GAP = 6, -- between a dropped chip and what it hangs under
	-- (keys look r3) a chip dropped under the battle HUD's enemy list in a fight: its hard shadow's reach and the team orders'
	-- 40 px it keeps off the thumbs' keys (MOVE / DASH / RUN), screen px (R.placeChip -> BattleController.ReserveUnderList)
	CHIP_SHADOW = 6,
	CHIP_KEYS_GAP = 40,
	-- (keys look r4: the dropped chip hung 0.4 px under the enemy row's gold target bracket, its frame 1.2 px over it, 1.6-4.6
	-- px from "+3 more") a fight's dropped chip is its Leave button alone (no card round it: the double frame and the purple
	-- lip sliver went too) and keeps CHIP_AIR screen px from every part's INK: a part's ink reaches CHIP_REACH past its box (a
	-- card's edge and hard shadow, a row's target bracket), a tag's 2 px; the button's own reaches CHIP_BTN_OUT (its bevel) up
	-- and left, CHIP_BTN_OUT + CHIP_BTN_SHADOW down and right (screen px)
	CHIP_AIR = 6,
	CHIP_REACH = 6,
	CHIP_BTN_OUT = 4,
	CHIP_BTN_SHADOW = 4,
	CHIP_LEAVE_H = 38, -- design px: the Leave button's height (CHIP_H less 12)
	CHIP_HIT = 44, -- (keys look r3) screen px: a phone chip's Leave takes a thumb (its clear LeaveHit pad)
	END_W = 440, -- (Pitch 2 item 02 B, look review round 1) the battle result card's width (one template: BattleController K.RESULT_W)
	END_MIN_W = 300, -- (U9-7 look) design px: a landscape phone's End card is never squeezed narrower for a spot
	END_TWO_COL = 420, -- (P2 fix A) design px: the narrowest landscape End card whose rows go in 2 columns (R.fillEnd: inner >= 400)
	CHIP_ROW = 30, -- (U9-7 look) design px of a reward chip (H.rewardChip) and of the End card's first-clear plate
	ICON_TILE = 30, -- (U9-7 look) the pitch toast's icon tile on the loot plate and the phone chip (H.iconTile)
	LEAVE_CONFIRM = 3, -- seconds the first LEAVE press stays armed
	TOAST_SECONDS = 4,
	END_SECONDS = 14, -- the End card hides by itself after this
	-- (held-calls I2 cards, PLAN_hc-cards_I2cards.md 3.2) the restart row on the End card: a card whose Open came but whose
	-- For never did holds at most RESTART_WAIT_MAX s after its End (the lane note's worst wait 45 + 5); the member's ack only
	-- when the note is on screen within RESTART_ACK s of the Go (CL4); the planks stop RESTART_LOCK s before the window ends
	-- (CL5); a tap unlocks after RESTART_UNLOCK s without a Go (CL7); the decline repeats every RESTART_REPEAT s until the Off,
	-- RESTART_SENDS in all (CL6); the hold ends RESTART_HOLD s after the start (CL5); records older than RESTART_KEEP s go
	RESTART_WAIT_MAX = 50,
	RESTART_ACK = 0.7,
	RESTART_LOCK = 0.5,
	RESTART_UNLOCK = 1.5,
	RESTART_REPEAT = 0.5,
	RESTART_SENDS = 4,
	RESTART_HOLD = 3,
	RESTART_KEEP = 120,
	-- (held-calls I2 cards, CL3) the windows that take the note off the screen (with MenuController.IsOpen and this window)
	RESTART_WINDOWS = { "IndexController", "FusionController", "CareController", "ArenaController", "ObbyController" },
	TREASURE = 45,
	FADE_ORDER = 25, -- the room change fade: above the HUD (10), the run card (12) and the windows (20-23), below Notify (30)
	FADE_SAFETY = 6, -- a fade never stays on longer than this (seconds; wave 6: 3 -> 6, it waits for a late room payload)
	FADE_MAX_STEP = 2, -- Out / Hold / In are clamped to 0..this
	TICK = 0.25, -- the light loop
	BACK_ACTION = "NimbusDungeonBack",
	LIGHT_ID = "Dungeon", -- pushed over Config.Sky.Transitions.Zone In / Late, popped over Out (kit-b S3, sky audit F9)
	MOOD_RETRY = 1, -- bug #5 review: re-read the tier mood every 1 s ...
	MOOD_TRIES = 10, -- ... up to 10 s while the run is lit (streaming / a slow join)
	ZOOM_RUN = 14, -- bug batch 2 (#19): the camera zoom cap inside a run (rooms are 16 studs high)
	ZOOM_NUDGE = 10, -- wave 5 (#15): a run starts zoomed in to 10 (the shoulder camera), the player may zoom out to the cap
	-- wave 5 (bug #26): the room walk-in (seconds, studs, degrees)
	WALK_SECONDS = 1.3, -- the scripted walk's camera clock (7.5 studs at WALK_SPEED)
	WALK_SPEED = 6, -- studs/s, a deliberate "entering" pace
	WALK_BLEND = 0.35, -- the scripted -> normal camera blend
	WALK_SKIP_BLEND = 0.25,
	WALK_FIGHT_GRACE = 0.4, -- the fight started (someone crossed): the walk-in hands back control within this
	WALK_CAM = { Ahead = 9, Pull = 3, Up = 3.5, Settle = 0.8, Swing = 2.5, Fov0 = 60, Fov1 = 70 },
	WALK_SAFETY = 3, -- the camera is never left Scriptable longer than this
	WALK_REISSUE = 0.5, -- Humanoid:MoveTo again this often (a fresh Humanoid needs it)
	WALK_LANE = 4.8, -- studs: everybody keeps their lane across the doorway
	WALK_IN = 1.5, -- studs past the Threshold's centre (inside its box)
	WALK_REACH = 1.2, -- this close to the end point = arrived
	WALK_BIND = "NimbusDungeonWalk",
	CAM_BIND = "NimbusDungeonCamBox", -- wave 6: the camera box clamp (RenderPriority.Camera + 1, while a run lasts)
	CAM_MARGIN = 0.6, -- the camera stays this far inside a piece's box
	WALK_ACTION = "NimbusDungeonWalkSink",
	-- wave 5 (bug #15): the voxel-shatter entrance
	ENTER_ORDER = 26, -- above the fade (25) and every window, below Notify (30)
	ENTER_GRID = { Desktop = { 16, 9 }, Portrait = { 9, 16 }, Low = { 8, 5 }, LowPortrait = { 5, 8 } },
	ENTER_RUSH = 0.5, -- the camera rush into the gate
	ENTER_RUSH_FOV = 55,
	ENTER_RUSH_MAX = 60, -- studs: a camera further than this from the gate gets no rush (the blocks still cover)
	ENTER_LEAD = 0.10, -- the first blocks pop this long after the rush began
	ENTER_MARGIN = 0.15, -- every block is full this long before Cover (the hall teleport can never show at the edges)
	ENTER_POP = 0.12, -- one block's pop-in (Back Out)
	ENTER_HOP = 0.12, -- the reveal: a block's hop ...
	ENTER_FALL = 0.5, -- ... and its fall
	ENTER_JITTER = 0.08,
	ENTER_SAFETY = 3, -- the blocks never stay longer than this without the run's Run payload
	ENTER_BIND = "NimbusDungeonEnter",
	DUNGEON_SHOULDER = Vector3.new(1.4, 0.35, 0), -- Humanoid.CameraOffset inside a run (bug #15 "3D" camera)
}

-- (kit-b U9-7) the Signboard palette (the Arena's: one colour by role): brown ink on stone, the muted brown for captions,
-- sunk stone wells for the lists, raised stone tiles for the rows, square tags in a role's colour with the ink that reads
-- on it; coloured text is darkened until it reads 4.5:1 on a well (#F3E6C8) and on the picked row's pale gold
local Colors = Theme.Colors
local SIGN = Theme.Sign
local INK = SIGN.Text
local MUTED = SIGN.TextMuted
local ENTER_INK = Colors.PanelInk or Color3.fromRGB(8, 10, 28) -- the entry blocks' thin edge (a world effect, not a plate)
local C = {
	Accent = SIGN.Violet, -- the dungeon's own colour (an unknown element, the loss screen's lip)
	Gold = SIGN.Gold,
	Green = SIGN.Grass,
	Red = SIGN.Red,
	Blue = SIGN.Sky,
	Muted = MUTED,
	Good = Color3.fromRGB(37, 107, 41), -- #256B29: 5.3:1 on a well
	Warn = Color3.fromRGB(148, 86, 10), -- #94560A: 4.7:1 on a well, 4.9:1 on the pale gold
	Bad = SIGN.RedLip,
	Token = SIGN.Gold,
	Gem = SIGN.Sky,
}

-- typography as UTF-8 escapes (the source stays ASCII). kit-b U7b: the marks are PixelIcons (the sword before a power, the
-- lock / tick of a floor, the crown of the leader, a member's tick / skull, the room pips, the torch of the countdown), the
-- loot lines say "tokens" and "gems" in words (lobby-shop Task 15, spec 5.7); the emoji went
local G = {
	Dot = "\194\183",
	-- (review round 1) a member who left: U+00D7, a Latin-1 sign every UI font has (U+2715 drew a missing-glyph box)
	Gone = "\195\151",
}

-- the dungeon mood (contract 5.6): absolute values for the ambient / colour correction, the haze relative to the base
local PRESET = {
	Lighting = { Ambient = Color3.fromRGB(70, 62, 86), OutdoorAmbient = Color3.fromRGB(86, 78, 104) },
	ColorCorrection = { Brightness = -0.12, Contrast = 0.1, TintColor = Color3.fromRGB(236, 226, 212) },
	AtmosphereAdd = 0.15,
	-- the haze's ceiling (kit-b S1 review): the pre-bridge one (the densest look 0.42 + 0.15 = 0.57 unchanged), so a
	-- run that starts inside a sky haze bridge (base 0.65-0.7, read once) never keeps 0.8+ for the whole run
	AtmosphereMax = 0.6,
}

----------------------------------------------------------------------
-- Module state
----------------------------------------------------------------------
local LocalPlayer = nil
local initialized = false
local U = {} -- gui references
local S = {
	Open = false,
	Token = 0,
	Floor = nil, -- the selected floor in the window
	Lobby = nil, -- last DungeonState "Lobby"
	LobbyAt = 0,
	Run = nil, -- last "Run" (nil outside a run)
	RunAt = 0,
	PhaseAt = 0, -- os.clock() when the run's State / Phase last changed
	PhaseKey = nil,
	End = nil, -- last "End" (the End card)
	EndAt = 0,
	EndCompact = false, -- (U9-7 look) true: the End card dropped its reason line to fit under a landscape phone's strips
	Loot = nil, -- last "Loot"
	Totals = { Cash = 0, Tokens = 0, Xp = 0, Gems = 0 },
	Toast = nil, -- { Text, Color, Until }
	ReadyWant = nil, -- optimistic READY until the next Lobby payload
	Lit = false,
	LeaveArmed = 0,
	LastFire = {},
	BackBound = false,
	AtPortal = nil,
	Hint = nil, -- { Text, Until } the window footer
	Built = false,
	Short = false,
	CardMode = nil, -- "Card" | "Chip" | nil
	ChipCompact = false, -- (U9-7 review) the phone chip is its LEAVE alone (dropped under the band in a fight)
	Warned = {},
	Doors = {}, -- connections watching the pocket's doors
	Pocket = nil,
	Zoomed = false, -- the camera zoom is capped at K.ZOOM_RUN (a run)
	Walk = nil, -- wave 5: the room walk-in (R.walkPrepare)
	WalkSkip = nil, -- wave 6: why the last room payload played no walk-in (GetState().WalkSkip, the run gui's attribute)
	CamBoxes = nil, -- wave 6: the pocket's piece camera boxes (R.camBoxes), nil = rebuild
	CamBound = false, -- wave 6: NimbusDungeonCamBox is bound
	Enter = nil, -- wave 5: the voxel-shatter entrance (R.enter)
	Gate = nil, -- the Dungeon gate model (GateId "Dungeon"), cached
	ShoulderHum = nil, -- the Humanoid whose CameraOffset is the dungeon shoulder
	-- (held-calls I2 cards) the restart records by run id (DungeonState "Restart": Open / Go / Off; R.onRestart) and the run
	-- id of the run the End card belongs to (CL1: kept before S.Run goes)
	Restarts = {},
	EndRunId = nil,
	EndRowKeys = nil, -- (held-calls I2 cards) the EndSerial whose restart row met the touch keys (R.refresh)
	EndSerial = 0, -- (held-calls I2 cards) the Ends counted (R.refresh's EndHidden: the one whose card ran out of time)
	EndHidden = nil,
}

local H = {} -- helpers
local W = {} -- the window
local R = {} -- the run card / End card / lighting / doors

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
function H.warnOnce(key, err)
	if not S.Warned[key] then
		S.Warned[key] = true
		warn("[DungeonController] " .. key .. ": " .. tostring(err))
	end
end

function H.safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		H.warnOnce(key, err)
	end
	return ok
end

-- team balance: client/Controllers/LossScreen, loaded once; nil when it is missing (today's End card then)
function H.lossScreen()
	if H.LS == nil then
		H.LS = false
		local inst = script.Parent:FindFirstChild("LossScreen")
		local ok, mod = pcall(function()
			return inst and require(inst)
		end)
		if ok and type(mod) == "table" then
			H.LS = mod
		end
	end
	return H.LS or nil
end

-- where the Pets window comes back to when the team is edited from this panel: the same floor, the same portal
function H.panelReturn()
	return { Window = "Dungeon", Floor = W.selected(), Portal = S.AtPortal }
end

-- runs fn when the player has a battle team; without one the Pets window opens in pick mode and nothing is sent
function H.withTeam(fn)
	TeamFaces.Ensure(function()
		H.safe("team portal", fn)
	end, H.panelReturn())
end

function H.optionalShared(name)
	local module = Shared:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

function H.catalog()
	if H.BC == nil then
		H.BC = H.optionalShared("BattleCatalog") or false
	end
	return H.BC or nil
end

function H.controller(name)
	local module = script.Parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, mod = pcall(require, module)
	if ok and type(mod) == "table" then
		return mod
	end
	return nil
end

function H.frame(parent, name, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	f.Parent = parent
	return f
end

function H.text(parent, name, text, role, size, color, props)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = tostring(text or "")
	-- kit-b U6: the dungeon window, the run card and the chip are plates, so the text reads by contrast (no outline)
	Theme.Style(label, role or "Body", { Size = size, Color = color or INK })
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	for k, v in pairs(props or {}) do
		label[k] = v
	end
	label.Parent = parent
	return label
end

function H.stroke(parent, color, thickness, transparency)
	return Util.Create("UIStroke", {
		Color = color or SIGN.Wood,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function H.list(parent, direction, gap, hAlign, vAlign)
	return Util.Create("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

function H.pad(parent, l, t, r, b)
	return Util.Create("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0),
		PaddingTop = UDim.new(0, t or 0),
		PaddingRight = UDim.new(0, r or 0),
		PaddingBottom = UDim.new(0, b or 0),
		Parent = parent,
	})
end

-- (kit-b U9-7) a square edge with mitred corners (kit B has no rounded blocks)
function H.edge(parent, color, thickness)
	local s = H.stroke(parent, color, thickness, 0)
	s.Name = "SignEdge"
	s.LineJoinMode = Enum.LineJoinMode.Miter
	return s
end

-- (kit-b U9-7) the colour a tag paints: a mid-tone that no ink reads 4.5:1 on is lightened until brown does
function H.readable(color)
	for _ = 1, 6 do
		if Theme.Contrast(Theme.TextOn(color), color) >= 4.6 then
			break
		end
		color = Theme.Lighten(color, 0.08)
	end
	return color
end

-- (kit-b U9-7) a square tag frame holding a centred label "Text" (a floor's state); H.paintTag colours it
function H.tag(parent, name, size, props)
	local tag = H.frame(parent, name, props)
	tag.Size = size
	tag.BackgroundTransparency = 0
	H.edge(tag, SIGN.Wood, 2)
	H.text(tag, "Text", "", "Tag", 18, INK, { Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center })
	return tag
end

function H.paintTag(tag, face, ink)
	tag.BackgroundColor3 = face
	tag:FindFirstChild("Text").TextColor3 = ink or Theme.TextOn(face)
end

-- (kit-b U9-7) a sunk stone well around a list (the pitch's .wl): flat, its own darker edge
function H.well(obj)
	obj.BackgroundColor3 = SIGN.Well
	obj.BackgroundTransparency = 0
	H.edge(obj, SIGN.WellEdge, 2)
	return obj
end

-- (U9-7 look) a reward chip: the dock family's fact tag (ArenaController's factTag: a stone tag in a wood edge, its pixel
-- icon before the number), 30 px high and sized to its text. The End card's totals are a row of them (they were one
-- run-on line, "$1,630 170 tokens +360 XP", whose "XP" wrapped alone on a portrait phone)
function H.rewardChip(parent, name, icon, text)
	local chip = H.text(parent, name, text, "Heading", 19, INK, {
		BackgroundTransparency = 0,
		BackgroundColor3 = SIGN.Tile,
		Size = UDim2.fromOffset(0, K.CHIP_ROW),
		TextXAlignment = Enum.TextXAlignment.Center, -- (the fitted width runs generous: the icon and number sit centred)
	})
	H.edge(chip, SIGN.Wood, 2)
	local pad = H.pad(chip, 9, 0, 9, 1)
	PixelIcon.Lead(chip, icon)
	local ok, size = pcall(Theme.Measure, text, "Heading", 19)
	local tw = math.max((ok and typeof(size) == "Vector2") and size.X or 0, #text * 19 * 0.55)
	chip.Size = UDim2.fromOffset(math.ceil(tw) + pad.PaddingLeft.Offset + pad.PaddingRight.Offset + 4, K.CHIP_ROW)
	return chip
end

-- (U9-7 look) the pitch toast's icon tile: a 30 px stone square in a wood edge, an 18 px pixel icon in its middle
-- (H.setIconTile picks the icon; nil hides the tile)
function H.iconTile(parent, name, props)
	local tile = H.text(parent, name, "", "Heading", 18, INK, props)
	tile.BackgroundTransparency = 0
	tile.BackgroundColor3 = SIGN.Tile
	tile.Size = UDim2.fromOffset(K.ICON_TILE, K.ICON_TILE)
	tile.Visible = false
	H.edge(tile, SIGN.Wood, 2)
	return tile
end

function H.setIconTile(tile, icon)
	tile.Visible = icon ~= nil
	PixelIcon.Set(tile, icon, 18, INK)
end

function H.clear(frame)
	for _, c in ipairs(frame:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

function H.commas(n)
	return Util.Commas(math.floor((tonumber(n) or 0) + 0.5))
end

function H.clock(seconds)
	local s = math.max(0, math.floor((tonumber(seconds) or 0) + 0.5))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function H.tween(inst, seconds, goal, style, direction)
	local t = TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

function H.attr(name)
	return LocalPlayer and LocalPlayer:GetAttribute(name) or nil
end

function H.inMatch()
	return H.attr(Config.Attr.InMatch) == true
end

-- the dungeon run id while the player is in a run (InBattle = "D12"), else nil
function H.runAttr()
	local v = H.attr((Config.Attr and Config.Attr.InBattle) or "InBattle")
	if type(v) == "string" and v:sub(1, 1) == "D" then
		return v
	end
	return nil
end

function H.viewport()
	local camera = Workspace.CurrentCamera
	local vp = camera and camera.ViewportSize
	if not vp or vp.X < 2 or vp.Y < 2 then
		return Vector2.new(1920, 1080)
	end
	return vp
end

function H.isPhone()
	local vp = H.viewport()
	return math.min(vp.X, vp.Y) < 500
end

function H.rootPosition()
	local character = LocalPlayer and LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

function H.positionOf(inst)
	if typeof(inst) ~= "Instance" then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetBoundingBox()
		end)
		if ok and cf then
			return cf.Position
		end
	end
	local part = inst:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end

-- floor data from the catalog: { Name, Element, Floor } (a plain fallback when the catalog is missing)
function H.floorInfo(f)
	local BC = H.catalog()
	local list = BC and BC.DungeonFloors
	local info = type(list) == "table" and list[f] or nil
	if type(info) == "table" then
		return info
	end
	return { Name = "Floor " .. tostring(f), Element = nil, Floor = f }
end

function H.floorCount()
	local BC = H.catalog()
	local D = BC and BC.Dungeon
	return math.max(1, math.floor(tonumber(D and D.Floors) or K.FLOORS))
end

function H.elementColor(element)
	local info = Config.Elements and Config.Elements.Info and Config.Elements.Info[element]
	return info and info.Color or C.Accent
end

function H.recommended(f)
	local BC = H.catalog()
	if BC and type(BC.DungeonPower) == "function" then
		local ok, p = pcall(BC.DungeonPower, f, 1)
		if ok and tonumber(p) then
			return math.max(1, math.ceil(tonumber(p) - 1e-9))
		end
	end
	return nil
end

function H.dungeonNumber(field, default)
	local BC = H.catalog()
	local D = BC and BC.Dungeon
	return tonumber(D and D[field]) or default
end

-- (quick wins, review round 1) the party cap: the Lobby payload's Max (DungeonService MAX_PARTY), else a party entry's
-- Max, else 4 (a party is the player + Max - 1 friends)
function H.partyMax()
	local lobby = S.Lobby
	local n = lobby and tonumber(lobby.Max) or nil
	if not n and lobby and type(lobby.Parties) == "table" and type(lobby.Parties[1]) == "table" then
		n = tonumber(lobby.Parties[1].Max)
	end
	return (n and n >= 2 and n < 100) and math.floor(n) or 4
end

-- the saved record: the Lobby payload's Record (fresh from the server) or State.Dungeon()
function H.record()
	local rec = S.Lobby and type(S.Lobby.Record) == "table" and S.Lobby.Record or nil
	local out = { Best = 0, Cleared = {}, Runs = 0, Clears = 0 }
	if not rec and type(State.Dungeon) == "function" then
		local ok, d = pcall(State.Dungeon)
		rec = ok and type(d) == "table" and d or nil
	end
	if rec then
		out.Best = math.floor(tonumber(rec.Best) or 0)
		out.Runs = math.floor(tonumber(rec.Runs) or 0)
		out.Clears = math.floor(tonumber(rec.Clears) or 0)
		if type(rec.Cleared) == "table" then
			for i = 1, K.FLOORS do
				if rec.Cleared[i] == true then
					out.Cleared[i] = true
				end
			end
		end
	end
	return out
end

-- floor f is open for the player as a leader: Best >= f - 1 (members are carried; the server decides)
function H.unlocked(f, rec)
	rec = rec or H.record()
	return f <= 1 or rec.Best >= f - 1 or rec.Cleared[f - 1] == true
end

function H.nextFloor(rec)
	rec = rec or H.record()
	return math.min(H.floorCount(), math.max(1, rec.Best + 1))
end

----------------------------------------------------------------------
-- The player's team power (team -> equipped -> best owned; training skipped), like the server's TeamSpec
----------------------------------------------------------------------
function H.teamPower()
	local now = os.clock()
	if H.PowerAt and now - H.PowerAt < 1 and H.PowerSnap == State.Get() then
		return H.Power
	end
	H.PowerAt, H.PowerSnap = now, State.Get()
	H.Power = H.teamPowerNow()
	return H.Power
end

function H.teamPowerNow()
	return TeamFaces.Power()
end

----------------------------------------------------------------------
-- Requests (DungeonRequest; spaced here, validated on the server)
----------------------------------------------------------------------
function H.request(action, a, b)
	local now = os.clock()
	local key = tostring(action) .. "|" .. tostring(a)
	if S.LastFire[key] and now - S.LastFire[key] < K.FIRE_GAP then
		return false
	end
	if not H.remote then
		local ok, remote = pcall(Remotes.Get, "DungeonRequest")
		H.remote = ok and remote or nil
	end
	if not H.remote then
		return false
	end
	S.LastFire[key] = now
	local ok, err = pcall(function()
		H.remote:FireServer(action, a, b)
	end)
	if not ok then
		H.warnOnce("DungeonRequest " .. tostring(action), err)
	end
	return ok
end

function H.hint(text, seconds)
	S.Hint = { Text = tostring(text), Until = os.clock() + (seconds or 4) }
	if S.Open then
		H.safe("footer", W.footer)
	end
end

----------------------------------------------------------------------
-- The window (CloudUI.Panel on NeonKit.Dock)
----------------------------------------------------------------------
function W.build()
	if S.Built then
		return true
	end
	S.Built = true
	local holder = H.frame(U.Gui, "Window_Dungeon", { Size = UDim2.fromOffset(K.PREF_W, K.PREF_H), Visible = false, ZIndex = 3 })
	U.Holder = holder
	U.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = holder })
	U.Dock = NeonKit.Dock(holder, U.Fit, K.PREF_W, K.PREF_H)
	local panel = CloudUI.Panel({
		Name = "DungeonPanel",
		Title = "The Dungeon",
		Closable = true,
		Skin = "Signboard", -- (kit-b U9-7) roof, navy header with the key, wood frame, stone body
		Icon = Config.Icons.Dungeon,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		OnClose = function()
			DungeonController.Close()
		end,
		Parent = holder,
	})
	U.Panel = panel
	-- (U9-7 look) a docked window's band stays inside the frame, no tails (its right tail ran off the screen edge): the
	-- header shape Index and the Food Machine wear on the same dock
	SignKit.HeaderOverhang(panel.TitleBar, false)
	U.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = panel.Root })
	local content = panel.Content
	-- the record line
	-- (U9-7 look) the dock family's page inset (CloudUI.Metrics.SignPagePad) on the record line, the lists and the hint
	local PAD = CloudUI.Metrics.SignPagePad
	U.Top = H.frame(content, "Top", { Position = UDim2.fromOffset(PAD, 0), Size = UDim2.new(1, -2 * PAD, 0, 30) })
	U.Record = H.text(U.Top, "Record", "", "Heading", 19, INK, { Size = UDim2.new(1, -110, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	U.Power = H.text(U.Top, "Power", "", "Heading", 19, INK, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 106, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	PixelIcon.Lead(U.Power, "sword") -- (kit-b U7b) the team's power
	-- the floor list
	U.Floors = Instance.new("ScrollingFrame")
	U.Floors.Name = "Floors"
	H.well(U.Floors)
	U.Floors.BorderSizePixel = 0
	SignKit.ScrollBar(U.Floors) -- (U9-7 look) the kit's wood bar, square ends
	U.Floors.ScrollingDirection = Enum.ScrollingDirection.Y
	U.Floors.AutomaticCanvasSize = Enum.AutomaticSize.Y
	U.Floors.CanvasSize = UDim2.new(0, 0, 0, 0)
	U.Floors.Position = UDim2.fromOffset(PAD, 36)
	U.Floors.Parent = content
	H.pad(U.Floors, 8, 8, 14, 8)
	H.list(U.Floors, Enum.FillDirection.Vertical, 6)
	U.FloorRows = {}
	for f = 1, H.floorCount() do
		U.FloorRows[f] = W.floorRow(f)
	end
	-- the party box
	U.Party = Instance.new("ScrollingFrame")
	U.Party.Name = "Party"
	H.well(U.Party)
	U.Party.BorderSizePixel = 0
	SignKit.ScrollBar(U.Party)
	U.Party.ScrollingDirection = Enum.ScrollingDirection.Y
	U.Party.AutomaticCanvasSize = Enum.AutomaticSize.Y
	U.Party.CanvasSize = UDim2.new(0, 0, 0, 0)
	U.Party.Parent = content
	H.pad(U.Party, 10, 8, 10, 8)
	H.list(U.Party, Enum.FillDirection.Vertical, 6)
	-- the footer hint
	U.Footer = H.text(content, "Footer", "", "Body", 18, C.Muted, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, 0),
		Size = UDim2.new(1, -2 * PAD, 0, 26),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return true
end

-- one floor row (a TextButton: tap to select it). (kit-b U9-7) a stone block (pale gold with an ink edge when picked, a
-- sunk well when locked: W.refreshFloors) with a square stripe in the floor's element colour, the floor's number on a
-- square tile in that colour (was a glossy orb), the name and the status, a square tag at the right
function W.floorRow(f)
	local info = H.floorInfo(f)
	local color = H.elementColor(info.Element)
	local row = Instance.new("TextButton")
	row.Name = "Floor" .. f
	row.AutoButtonColor = false
	row.Text = ""
	row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, K.ROW_H)
	row.LayoutOrder = f
	row.Parent = U.Floors
	CloudUI.SignBlock(row, "Stone", { EdgePx = 2, LipPx = 4, Pad = false })
	H.frame(row, "Stripe", { BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.new(0, 6, 1, -16), Position = UDim2.fromOffset(4, 6) })
	local face = H.readable(color)
	local badge = H.frame(row, "Badge", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, -2),
		Size = UDim2.fromOffset(42, 42),
		BackgroundTransparency = 0,
		BackgroundColor3 = face,
	})
	H.edge(badge, SIGN.Wood, 2)
	H.frame(badge, "Lip", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Darken(face, 0.22),
	})
	local num = H.text(badge, "Num", tostring(f), "Title", 22, Theme.TextOn(face), {
		Size = UDim2.new(1, 0, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local name = H.text(row, "FloorName", info.Name, "Heading", 21, INK, {
		Position = UDim2.fromOffset(70, 6),
		Size = UDim2.new(1, -190, 0, 28),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local sub = H.text(row, "Status", "", "Body", 18, MUTED, {
		Position = UDim2.fromOffset(70, 34),
		Size = UDim2.new(1, -190, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chip = H.tag(row, "Chip", UDim2.fromOffset(106, 34), {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, -2),
	})
	row.Activated:Connect(function()
		if not W.boxWait() then
			H.safe("pick floor", W.pick, f)
		end
	end)
	return { Root = row, Orb = badge, Num = num, Name = name, Sub = sub, Chip = chip, ChipText = chip:FindFirstChild("Text"), Color = color }
end

-- a tap on floor f: select it (the leader of a party also moves the party's floor)
function W.pick(f)
	local rec = H.record()
	local mine = S.Lobby and S.Lobby.Mine or nil
	if mine and LocalPlayer and mine.Leader ~= LocalPlayer.UserId then
		H.hint("The party leader picks the floor")
		return
	end
	if not H.unlocked(f, rec) then
		H.hint("Clear floor " .. (f - 1) .. " first")
		return
	end
	S.Floor = f
	if mine then
		H.request("SetFloor", f)
	end
	W.refresh()
end

function W.selected()
	local mine = S.Lobby and S.Lobby.Mine or nil
	if mine and tonumber(mine.Floor) then
		return math.floor(mine.Floor)
	end
	local rec = H.record()
	local f = S.Floor or H.nextFloor(rec)
	if not H.unlocked(f, rec) then
		f = H.nextFloor(rec)
	end
	return f
end

function W.refreshFloors(rec, short)
	local sel = W.selected()
	local nextF = H.nextFloor(rec)
	local power = H.teamPower()
	for f, ui in ipairs(U.FloorRows) do
		local open = H.unlocked(f, rec)
		local cleared = rec.Cleared[f] == true
		local rp = H.recommended(f)
		local h = short and K.ROW_H_SHORT or K.ROW_H
		ui.Root.Size = UDim2.new(1, 0, 0, h)
		ui.Name.Position = UDim2.fromOffset(70, short and 2 or 6)
		ui.Sub.Position = UDim2.fromOffset(70, short and 26 or 34)
		ui.Sub.Size = UDim2.new(1, -190, 0, short and 22 or 24)
		-- (kit-b U9-7) the tag by role: a locked floor a sunk well in muted ink, a cleared one stone with the green tick,
		-- the next floor gold (the one to go for), any other open floor sky
		local status, subColor, chip, chipFace, chipInk
		if not open then
			status = "Clear floor " .. (f - 1) .. " first"
			subColor = MUTED
			chip, chipFace, chipInk = "LOCKED", SIGN.Well, MUTED
		elseif cleared then
			status = "Cleared"
			subColor = C.Good
			chip, chipFace, chipInk = "CLEARED", SIGN.Tile, C.Good
		else
			status = "Recommended " .. (rp and H.commas(rp) or "?") -- (U9-7 look) the sword says "power" (PixelIcon.Mark below)
			subColor = (rp and power >= rp) and C.Good or C.Warn
			if f == nextF then
				chip, chipFace = "NEXT", SIGN.Gold
			else
				chip, chipFace = "OPEN", SIGN.Sky
			end
		end
		ui.Sub.Text = status
		PixelIcon.Mark(ui.Sub, (not open) and "lock" or (cleared and "check" or "sword")) -- (kit-b U7b)
		ui.Sub.TextColor3 = subColor
		ui.ChipText.Text = chip
		H.paintTag(ui.Chip, chipFace, chipInk)
		local picked = f == sel
		CloudUI.SignBlock(ui.Root, open and "Stone" or "Off", {
			Face = picked and SIGN.Selected or nil,
			Edge = picked and SIGN.Text or nil,
			EdgePx = picked and 3 or 2,
			LipPx = 4,
			Pad = false,
		})
		ui.Name.TextColor3 = open and INK or MUTED
		ui.Root:SetAttribute("Selected", f == sel)
		ui.Root:SetAttribute("Unlocked", open)
		ui.Root:SetAttribute("Cleared", cleared)
	end
end

-- (hc-small3 fix round 3) true (the tap is dropped) while the party box has just become another box: JOIN, PARTY and LEAVE are
-- answered up to a second later, a phone shows nothing until then, and the answer put LEAVE, + Invite or Edit team under a
-- second tap on PARTY / JOIN (the leader's LEAVE ends the party at once). Every dropped tap starts K.BOX_QUIET again,
-- (fix round 4) K.BOX_MAX after the change at the latest: a player who keeps tapping LEAVE gets out
function W.boxWait()
	local now = os.clock()
	if now >= (S.BoxFree or 0) then
		return false
	end
	S.BoxFree = math.min(math.max(S.BoxFree, now + K.BOX_QUIET), S.BoxEnd)
	return true
end

-- a button inside the party box and on the cards; returns the TextButton. (kit-b U9-7) a kit B block (CloudUI's Sign
-- skin; was a NeonKit neon button): style is a CloudUI style, Green THE main action of the view, Red leave / remove,
-- Gray a stone block
function W.button(parent, name, text, style, size, order, callback)
	return CloudUI.Button({
		Name = name,
		Text = text,
		Style = style,
		Skin = "Sign",
		Size = size,
		TextSize = 20,
		LayoutOrder = order,
		Parent = parent,
		Callback = function()
			if not K.BOX_NOW[name] and U.Party and parent:IsDescendantOf(U.Party) and W.boxWait() then
				return
			end
			H.safe(name, callback)
		end,
	})
end

function W.setDisabled(button, disabled)
	if button then
		button:SetAttribute("Disabled", disabled == true)
	end
end

-- seconds left of the party countdown (ticks locally between two Lobby payloads)
function W.countdown(mine)
	local n = mine and tonumber(mine.Countdown)
	if not n then
		return nil
	end
	return math.max(0, math.ceil(n - (os.clock() - S.LobbyAt) - 1e-6))
end

function W.allReady(mine)
	for _, m in ipairs(type(mine.Members) == "table" and mine.Members or {}) do
		if type(m) == "table" and m.Ready ~= true and m.UserId ~= mine.Leader then
			return false
		end
	end
	return true
end

function W.myReady(mine)
	if S.ReadyWant ~= nil then
		return S.ReadyWant
	end
	for _, m in ipairs(type(mine.Members) == "table" and mine.Members or {}) do
		if type(m) == "table" and LocalPlayer and m.UserId == LocalPlayer.UserId then
			return m.Ready == true
		end
	end
	return false
end

-- -> the countdown line, its short form (playtest 2026-11-28 C34: a 360 px portrait phone's chip holds about 66 design
-- px of words beside the five blocks, so "Dungeon in 4..." read "Dung..." and the seconds were lost; R.fitChip swaps in
-- the short form when the long one would truncate)
function W.countdownText(mine)
	local left = W.countdown(mine)
	if not left then
		return nil
	end
	if W.allReady(mine) then
		return "Dungeon in " .. left .. "...", "In " .. left .. "..."
	end
	-- (the short form beside the chip's green READY: "Starts in 19" was still 5 px too wide for a 360 px portrait phone)
	return "Starting in " .. left .. " - press READY", "In " .. left
end

-- the party box when the player has no party: SOLO / PARTY + the open parties
function W.partyNone(box, short, sel)
	local info = H.floorInfo(sel)
	H.text(box, "Title", "Floor " .. sel .. " " .. G.Dot .. " " .. tostring(info.Name), "Heading", 20, INK, {
		Size = UDim2.new(1, 0, 0, 26),
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
	})
	W.faces(box)
	local row = H.frame(box, "Buttons", { Size = W.buttonRow(short), LayoutOrder = 3 })
	H.list(row, Enum.FillDirection.Horizontal, 10)
	local bw = UDim2.new(0.5, -5, 1, 0)
	U.Solo = W.button(row, "SoloButton", "Solo", "Green", bw, 1, function()
		H.withTeam(function()
			if H.request("Solo", W.selected()) then
				H.hint("Starting floor " .. W.selected() .. "...", 3)
			end
		end)
	end)
	U.Create = W.button(row, "PartyButton", "Party", "Gray", bw, 2, function()
		H.withTeam(function()
			if H.request("Create", W.selected()) then
				H.hint("Party made! Friends can JOIN it here", 4)
			end
		end)
	end)
	local parties = {}
	for _, p in ipairs(S.Lobby and type(S.Lobby.Parties) == "table" and S.Lobby.Parties or {}) do
		if type(p) == "table" then
			parties[#parties + 1] = p
		end
	end
	local maxRows = W.maxParties(short)
	H.text(box, "OpenTitle", (#parties > 0) and "Open parties" or "No open parties yet - make one!", "Heading", 18, C.Muted, {
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 4,
	})
	for i, p in ipairs(parties) do
		if i > maxRows then
			break
		end
		W.partyRow(box, p, i, short)
	end
end

function W.partyRow(box, p, i, short)
	local row = H.frame(box, "Open" .. i, { Size = UDim2.new(1, 0, 0, W.openRowH(short)), LayoutOrder = 4 + i })
	CloudUI.SignBlock(row, "Stone", { EdgePx = 2, LipPx = 3 }) -- (kit-b U9-7) a stone tile in the well
	local count = tostring(p.Count or 1) .. "/" .. tostring(p.Max or 4)
	local where = p.InRun and ("room " .. tostring(p.Room or 1)) or ("Floor " .. tostring(p.Floor or 1)) -- (U9-7 look) fits a phone row
	-- (kit-b U9-7) the leader with the crown (the list is headed "Open parties"; "'s party" ran past a phone's row)
	local label = H.text(row, "Text", tostring(p.LeaderName or "Someone") .. " " .. G.Dot .. " " .. where .. " " .. G.Dot .. " " .. count, "Body", 18, INK, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -114, 1, 0), -- (merge kitb-look1) -114 (was -120): the crown's 6 px gap; 2 px clear of Join
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	PixelIcon.Lead(label, "crown")
	local join = W.button(row, "JoinButton", p.Open and "Join" or (p.InRun and "Busy" or "Full"), "Gray", UDim2.fromOffset(96, W.openRowH(short) - 8), 1, function()
		if not p.Open then
			return
		end
		H.withTeam(function()
			if H.request("Join", p.Leader) then
				H.hint("Joining " .. tostring(p.LeaderName or "the") .. "'s party...", 3)
			end
		end)
	end)
	join.AnchorPoint = Vector2.new(1, 0.5)
	join.Position = UDim2.new(1, -6, 0.5, -1)
	W.setDisabled(join, p.Open ~= true)
	join:SetAttribute("Leader", p.Leader)
end

-- the party box of the player's own party
function W.partyMine(box, short, mine)
	local me = LocalPlayer and LocalPlayer.UserId
	local leader = mine.Leader == me
	local f = math.floor(tonumber(mine.Floor) or 1)
	local info = H.floorInfo(f)
	-- (held-calls I6) with the + Invite block (W.invitePlan: S.Invite) the title gives up the block's width and the gap, takes
	-- the ladder's form that fits, and the row is the block's height; the block is the title's child, its right edge the row's
	local inv = S.Invite or {}
	local onTitle = inv.On and inv.Where ~= "Buttons" -- (stand-in fix round 4, Q6 (c)) a tablet's block is on the Ready / Leave row
	local title = H.text(box, "Title", onTitle and inv.Title or W.partyTitles(mine)[1], "Heading", 20, INK, {
		Size = UDim2.new(1, onTitle and -(inv.W + K.INVITE_GAP) or 0, 0, W.titleH()),
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
	})
	if onTitle then
		local b = W.inviteButton(title, inv)
		b.AnchorPoint = Vector2.new(0, 0.5)
		b.Position = UDim2.new(1, K.INVITE_GAP, 0.5, 0)
	end
	W.faces(box)
	local cd = W.countdownText(mine)
	U.Countdown = H.text(box, "Countdown", cd or (leader and "Press START when everyone is READY" or "Press READY, the leader starts"), "Body", 18, cd and C.Warn or MUTED, {
		Size = UDim2.new(1, 0, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 3,
	})
	local h = short and K.MEMBER_H_SHORT or K.MEMBER_H
	for i, m in ipairs(type(mine.Members) == "table" and mine.Members or {}) do
		if type(m) == "table" then
			local isMe = m.UserId == me
			local ready = m.Ready == true
			if isMe and S.ReadyWant ~= nil and not leader then
				ready = S.ReadyWant
			end
			-- (kit-b U9-7) a stone tile, my own pale gold
			local row = H.frame(box, "Member" .. i, { Size = UDim2.new(1, 0, 0, h), LayoutOrder = 10 + i })
			CloudUI.SignBlock(row, "Stone", { EdgePx = 2, LipPx = 3, Face = isMe and SIGN.Selected or nil })
			row:SetAttribute("UserId", m.UserId)
			row:SetAttribute("Ready", ready)
			local tick = H.text(row, "Ready", "", "Heading", 20, ready and C.Good or MUTED, {
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(0, 28, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			PixelIcon.Set(tick, ready and "check" or "hourglass", 18) -- (kit-b U7b)
			tick:SetAttribute("Ready", ready)
			-- (merge kitb-look1) 4 px wider (-186, was -190): the leader's crown keeps a whole 6 screen px from the name now
			local name = H.text(row, "Name", tostring(m.Name or "?"), "Body", 19, INK, { Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -186, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
			if m.UserId == mine.Leader then
				PixelIcon.Lead(name, "crown") -- (kit-b U7b) the party leader
			end
			PixelIcon.Lead(H.text(row, "Power", H.commas(m.Power or 0), "Heading", 18, INK, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, leader and not isMe and -52 or -10, 0, 0),
				Size = UDim2.new(0, 110, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
			}), "sword")
			if leader and not isMe then
				local kick = W.button(row, "KickButton", "", "Red", UDim2.fromOffset(38, h - 10), 1, function()
					if H.request("Kick", m.UserId) then
						H.hint("Removed " .. tostring(m.Name or "the player"), 3)
					end
				end)
				-- (review round 1) the drawn X of every close button, not the U+2715 glyph; (kit-b U9-7) square bars in the
				-- Danger block's brown ink, the windows' red X
				NeonKit.CloseMark(kick, { Square = true, Ink = SIGN.RedLip, Color = SIGN.Text })
				kick.AnchorPoint = Vector2.new(1, 0.5)
				kick.Position = UDim2.new(1, -6, 0.5, -1)
				kick:SetAttribute("UserId", m.UserId)
			end
		end
	end
	-- the buttons come before the member list (a phone's sheet bottom sits under the thumbstick / jump buttons); (U9-7 look) a
	-- landscape phone puts them right under the title, before the faces (the box's fold cut them through their labels)
	-- (hc-small3 T2) a short phone whose box would leave the READY line under the fold (S.LineUp, W.lineUp): the line right
	-- under Ready / Leave, the faces after it; the title above them ("title") or, where it does not fit, last ("first":
	-- the floor list then follows the party's floor, W.refresh)
	local up = S.LineUp
	local first = up == "first"
	local row = H.frame(box, "Buttons", { Size = W.buttonRow(short, inv, true), LayoutOrder = first and 1 or short and 2 or 4 })
	if up then
		U.Countdown.LayoutOrder = first and 2 or 3
		if U.Faces then
			U.Faces.Root.LayoutOrder = first and 3 or 4
		end
		title.LayoutOrder = first and 4 or 1
	elseif short then
		if U.Faces then
			U.Faces.Root.LayoutOrder = 3
		end
		U.Countdown.LayoutOrder = 4
	end
	local inRow = inv.On and inv.Where == "Buttons"
	local bw = UDim2.new(0.5, -5, 1, 0)
	local rowInvite = nil
	if inRow then
		-- (stand-in fix round 4, Q6 (c)) Ready / Start and Leave keep their height (W.buttonH), centred in the row, placed
		-- where the list puts them (10 apart); the block's right edge is the row's free end's (the box's rows' right edge)
		bw = UDim2.new(0.5, -5, 0, W.buttonH(short))
		rowInvite = W.inviteButton(row, inv)
		rowInvite.AnchorPoint = Vector2.new(1, 0.5)
		rowInvite.Position = UDim2.new(1, K.JUMP_INSET, 0.5, 0)
	else
		H.list(row, Enum.FillDirection.Horizontal, 10)
	end
	if leader then
		-- (START needs only the leader's own team: the server checks every member's)
		U.Start = W.button(row, "StartButton", "Start", "Green", bw, 1, function()
			H.withTeam(function()
				if H.request("Start") then
					H.hint(W.allReady(mine) and "Starting..." or "Waiting 30 s for READY...", 3)
				end
			end)
		end)
		W.setDisabled(U.Start, W.countdown(mine) ~= nil and W.allReady(mine))
	else
		local want = W.myReady(mine)
		U.Ready = W.button(row, "ReadyButton", want and "Not ready" or "Ready", want and "Gray" or "Green", bw, 1, function()
			local now = not W.myReady(mine)
			local function send()
				if H.request("Ready", now) then
					S.ReadyWant = now -- optimistic: the next Lobby payload is the truth
					W.refresh()
				end
			end
			if now then
				H.withTeam(send) -- READY needs a team; NOT READY never asks
			else
				send()
			end
		end)
	end
	U.LeaveParty = W.button(row, "LeaveButton", "Leave", "Red", bw, 2, function()
		if H.request("Leave") then
			S.ReadyWant = nil
			H.hint("You left the party", 3)
		end
	end)
	if inRow then
		local lead = leader and U.Start or U.Ready
		lead.AnchorPoint, lead.Position = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.5, 0)
		U.LeaveParty.AnchorPoint, U.LeaveParty.Position = Vector2.new(0, 0.5), UDim2.new(0.5, 5, 0.5, 0)
		-- (held-calls I2 cards stage, the I6 seam: owner's answer of 2026-12-18) the block is drawn after Leave, so Leave's drop
		-- shadow (FinishShadow.FarR) goes under the block's edge, never over it. ZIndex, not the order the two were made in:
		-- Roblox promises no order for equal ZIndex siblings. Positions are set by hand above, so nothing moves
		rowInvite.ZIndex = U.LeaveParty.ZIndex + 1
	end
end

-- (held-calls I6) the green + Invite block (W.invitePlan's S.Invite: width, height, text, plus): Roblox's invite window on a
-- tap (HudController.PromptInvite). (stand-in fix round 4) one maker for both places: the title row, the Ready / Leave row
function W.inviteButton(parent, inv)
	local b = W.button(parent, "InviteButton", "Invite", "Green", UDim2.fromOffset(inv.W, inv.BlockH or inv.RowH), 0, function()
		local hud = H.controller("HudController")
		if hud and type(hud.PromptInvite) == "function" then
			hud.PromptInvite()
		end
	end)
	b.TextSize = inv.Text
	if inv.Where ~= "Buttons" then
		b:SetAttribute("EdgePx", K.INVITE_EDGE) -- the HUD's small blocks' weight (a 26 px PC row holds no 5 / 8 kit plank)
		b:SetAttribute("LipPx", K.INVITE_LIP)
	end
	-- (stand-in fix round 6, the owner's answer Q5 of 2026-12-17) on the Ready / Leave row (Q6 (c)) no EdgePx / LipPx: the
	-- kit's own 5 / 8 (CloudUI.SignMetrics), as Ready / Leave draw them; the row centres the block on theirs, so the same
	-- lip puts its word on their line (it sat half the lip step, 1.6 px at 0.8, lower with the slim 4)
	-- (stand-in fix round 3) the plus at the plan's size (W.inviteIconPx: inside the block's face)
	PixelIcon.Mark(b, "plus", { Px = inv.Icon })
	return b
end

-- the team's faces at the top of the party box (LayoutOrder 2; the Compact row on a phone: its window is narrow and low)
function W.faces(box)
	U.Faces = TeamFaces.New(box, { LayoutOrder = 2, Compact = S.Short or W.narrow(), ReturnTo = H.panelReturn, Busy = W.boxWait })
end

function W.narrow()
	local rect = U.Dock and U.Dock.Rect
	return rect ~= nil and rect.designW < K.FACES_NARROW
end

-- the row's height in the party box (+ the list padding), 0 without one
function W.facesHeight()
	local row = U.Faces
	if row and row.Root.Parent then
		return row.Height() + 6
	end
	return 0
end

-- the party box's buttons: >= 44 px on a phone (the panel's 0.8 touch scale)
function W.buttonH(short)
	if H.isPhone() then
		return K.TOUCH_H
	end
	return short and 46 or 52
end

-- the row of SOLO / PARTY or READY / LEAVE: on a landscape phone it stops short of Roblox's jump button.
-- (stand-in fix round 2) also on any other short layout while the + Invite block shows (`inv`: S.Invite): Ready / Leave
-- is then the row right under the title row (a half-snapped laptop window, a short desktop or touch window), and the
-- block sits over the free end as on a phone (W.invitePlan caps its width), not on Leave's wood edge
-- (stand-in fix round 4, Q6 (c)) and wherever the block sits on that row itself (a tablet, a touch window: inv.Where)
-- (hc-small3 T1) `own` (the own party's Ready / Leave): the free end on EVERY phone, portrait too, so Ready / Leave keep
-- their width whether the + Invite block comes or goes (a portrait phone's row was full width without the block and
-- gave up the end to it: 152.8 then 108.8 px at 390x844); SOLO / PARTY (partyNone) as before. (fix round 1) a phone is a
-- touch screen here: a narrow PC window (H.isPhone is the viewport's size only) has nothing to keep the end for
function W.buttonRow(short, inv, own)
	local on = inv ~= nil and inv.On == true
	local free = (short and (H.isPhone() or on)) or (on and inv.Where == "Buttons") or (own == true and H.isPhone() and UserInputService.TouchEnabled)
	return UDim2.new(1, free and -K.JUMP_INSET or 0, 0, W.buttonsH(short, inv))
end

-- (stand-in fix round 4, Q6 (c)) the Ready / Leave row's height: W.buttonH, or the + Invite block's where it sits on that
-- row and is taller (TOUCH_H on a touch screen whose Ready / Leave are under 44 px: PLAN R18)
function W.buttonsH(short, plan)
	plan = plan or S.Invite
	local h = W.buttonH(short)
	if plan and plan.On and plan.Where == "Buttons" then
		return math.max(h, tonumber(plan.BlockH) or h)
	end
	return h
end

function W.openRowH(short)
	if H.isPhone() then
		return K.TOUCH_H + 6
	end
	return short and 40 or 44
end

-- open parties shown at once: 3 on desktops, 2 on a portrait phone, 1 on a landscape phone (the jump button corner)
function W.maxParties(short)
	if short then
		return 1
	end
	return H.isPhone() and 2 or 3
end

-- (held-calls I6) the own party's title row: the + Invite block's height where it shows on touch, else 26
function W.titleH(plan)
	plan = plan or S.Invite
	return (plan and plan.On and plan.RowH) or K.TITLE_H
end

-- (held-calls I6) the own party's title, longest first: today's words, then without the floor's name (the picked floor's
-- row with its name is right above the box)
function W.partyTitles(mine)
	local me = LocalPlayer and LocalPlayer.UserId
	local f = math.floor(tonumber(mine.Floor) or 1)
	local head = (mine.Leader == me and "Your party" or "Party") .. " " .. G.Dot .. " Floor " .. f
	return { head .. " " .. G.Dot .. " " .. tostring(H.floorInfo(f).Name), head }
end

-- (held-calls I6) a text's design width in a role at a size: the wider of the file's own measure (R.measure: the renders'
-- MEASURE hook, else TextService) and Theme.Measure (the role's capitals and spare), so a box sized from it never cuts it
function W.textW(text, role, size)
	local probe = U.InviteProbe
	if not probe then
		probe = H.text(nil, "InviteProbe", "", role, size, INK)
		U.InviteProbe = probe
	end
	Theme.Style(probe, role, { Size = size, Color = INK })
	local m = R.measure(probe, text)
	local w = m and m.X or 0
	local ok, t = pcall(Theme.Measure, text, role, size)
	if ok and typeof(t) == "Vector2" then
		w = math.max(w, t.X)
	end
	return w > 0 and w or #tostring(text) * size * 0.6
end

-- (held-calls I6) the floor list's height for a party box of partyH design px, and what is left to the box (W.refresh's
-- rule: whole rows, a landscape phone's one-row floor)
function W.listAndAvail(contentH, short, partyH, footerH)
	local listH = math.max(short and K.LIST_MIN_SHORT or 150, contentH - 36 - partyH - footerH - 12)
	if short then
		listH = K.LIST_MIN_SHORT
	end
	local rowStep = (short and K.ROW_H_SHORT or K.ROW_H) + 6
	listH = 8 + math.max(1, math.floor((listH - 8) / rowStep)) * rowStep
	return listH, math.max(60, contentH - 36 - listH - 6 - footerH - 6)
end

-- (stand-in fix round 3) the + Invite block's plus, design px: PixelIcon.Lead's own size for the block's text (0.9 of it,
-- snapped to 9s), one cell smaller at a time (down to one) while its whole screen px cells would leave under
-- INVITE_ICON_AIR screen px of the block's face (the row less the lip) above or below it. A PC row of 26 at the dock's 0.8
-- to 0.9 (1280x720 to 1742x980, laptops) has a 17.6 to 20.0 px face: Lead's 18 px plus ran 1 px over the wood edge at 0.8;
-- it gets the one-cell 9 px plus there (the owner's approved picture, 2026-12-17). From 0.909 (1512x982, 1920x1009,
-- 1680x1050) the 18 px plus keeps 1 px or more of face above and below as this rule counts it (the lip as LipPx x scale),
-- but the face's top shine (Theme.Finish.Shine, 2 px) is part of that face and the kit draws the lip as round(4 x scale)
-- whole px: under 1 the plus starts 1.0 px under the frame's top, covering the shine's lower row, and ends 0.6 px over
-- the drawn 4 px lip at 1512x982, 1.3 px at 1920x1009 (measured, stand-in fix round 5; the owner keeps it, Q7 2026-12-17).
-- (stand-in fix round 4, Q7) `grow` (PC at the dock's 1 or more): the plus never drops a cell; the row grows instead, one
-- design px at a time, until the plus keeps the shine whole above it and INVITE_ICON_AIR of face under it, as at 1080p (22
-- px face, the 18 px plus 2 px down). Only the dock's 1.25 (every PC screen 1350 px tall or more) needs it: Lead's 27 px plus
-- (3 px cells, the window's other kit icons' cell) in a 31 px row (33.75 px face). Returns the plus (design px) and the row.
-- (stand-in fix round 6) `lipPx`: the block's design lip (default INVITE_LIP; the Ready / Leave row's block: the kit's 8)
function W.inviteIconPx(text, rowH, k, grow, lipPx)
	local cell = math.floor(PixelIcon.Snap(text * 0.9) / 9)
	local lip = lipPx or K.INVITE_LIP -- (stand-in fix round 6, Q5) the Ready / Leave row's block: the kit's lip
	local function room(h, c) -- screen px of face above (and below) the centred plus
		return ((h - lip) * k - 9 * math.max(1, math.min(c, 2), math.floor(c * k + 0.5))) / 2
	end
	if grow then
		local need = math.max(K.INVITE_ICON_AIR, PixelIcon.Px(Theme.Finish.Shine, k) * k)
		while math.floor(room(rowH, cell) + 1e-6) < need and rowH < 2 * K.TITLE_H do
			rowH = rowH + 1
		end
		-- (I6 follow-up, the owner's answer of 2026-12-21) a grown row ends on a whole screen px (1.25: 31 -> 32, 40 px; 31
		-- drew 38.75 px). Only where it grew: today's 26 rows are left as they are
		if rowH > K.TITLE_H then
			while math.abs(rowH * k - math.floor(rowH * k + 0.5)) > 1e-6 and rowH < 2 * K.TITLE_H do
				rowH = rowH + 1
			end
		end
		return cell * 9, rowH
	end
	while cell > 1 and room(rowH, cell) < K.INVITE_ICON_AIR do
		cell = cell - 1
	end
	return cell * 9, rowH
end

-- (held-calls I6, the owner's pick A) the + Invite block on the own party's title row, decided once per refresh into
-- S.Invite = { On, Where, RowH, BlockH, W, Text, Title, Icon }: SocialService said yes (HudController.CanInvite: one question
-- a session), a free seat (H.partyMax), and the title's words fit beside it (the ladder). PC: the row stays 26 (8 px more
-- cost the floor list a whole row at 1280x720); (stand-in fix round 4, owner Q7 2026-12-17) at the dock's 1.25 it grows to
-- the row W.inviteIconPx asks for the full-size plus (32: whole px). (I6 follow-up, 2026-12-21) phones no longer use the title
-- row (its 56 px pushed the team row / countdown under the fold at 844x390, 896x414, 360x640; 568x320 had no block): they
-- take Where = "Buttons" like every touch screen below.
-- (stand-in fix round 4, the owner's answer Q6 = (c), 2026-12-17; PLAN Q6's scope: tablets and tall touch windows, touch
-- screens that are not phones) Where = "Buttons": the block sits on the free end of the Ready / Leave (Start / Leave) row,
-- which keeps K.JUMP_INSET free on its right while the block shows (Roblox's jump button is hidden while the window is open,
-- W.syncTouch); the title row stays today's 26 px row with today's words. The block is Ready / Leave's height where that is
-- a thumb's 44 screen px, else the least design height that is (55 at 0.8: 44.0 px); the row grows to it (3 design px on a
-- tablet, 9 on a short touch window), Ready / Leave keep their height, centred (their 41.6 px is PLAN R18's bug). With
-- TOUCH_H (56) the 768x1024 leader card lost its third member under the fold; with 55 every measured tablet and touch
-- window keeps every row it shows without the block. (I6 follow-up) phones too: Ready / Leave are TOUCH_H (44.8 px) there, so
-- the block is their height and the row does not grow. Where = "Title" on PC (no touch) only
function W.invitePlan(mine, short, contentH, footerH)
	local off = { On = false, RowH = K.TITLE_H }
	if not mine then
		return off
	end
	local hud = H.controller("HudController")
	local okC, can = pcall(function()
		return hud and type(hud.CanInvite) == "function" and hud.CanInvite() == true
	end)
	local n = #(type(mine.Members) == "table" and mine.Members or {})
	if not (okC and can) or n >= H.partyMax() then
		return off
	end
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local inRow = touch -- (stand-in fix round 4, Q6 (c); I6 phone fix: phones too)
	local plan = { On = true, Where = inRow and "Buttons" or "Title", RowH = (touch and not inRow) and K.TOUCH_H or K.TITLE_H,
		Text = touch and K.INVITE_TEXT_TOUCH or K.INVITE_TEXT }
	-- the block's width: its pad, the plus as PixelIcon.Lead draws it (9 whole screen px cells and a 6 px gap at the dock's
	-- scale), the word, its pad. (stand-in fix round 3) The plus at W.inviteIconPx's size (inside the block's face)
	local k = (U.Dock and U.Dock.Rect and tonumber(U.Dock.Rect.scale)) or 1
	k = k > 0 and k or 1
	local grow = not touch and k >= 1 - 1e-6 -- (stand-in fix round 4, Q7) PC at the dock's 1 or more: the row grows, not the plus shrinks
	if grow then
		local _, rowH = W.inviteIconPx(plan.Text, plan.RowH, k, true)
		plan.RowH = rowH
	end
	plan.BlockH = plan.RowH
	-- (stand-in fix round 6, owner Q5) the block's own edge and lip: the kit's 5 / 8 on the Ready / Leave row, else slim
	local edgeD = inRow and CloudUI.SignMetrics.Edge or K.INVITE_EDGE
	local lipD = inRow and CloudUI.SignMetrics.Lip or K.INVITE_LIP
	if inRow then
		local bh = W.buttonH(short)
		plan.BlockH = (bh * k >= 44 - 1e-6) and bh or math.ceil(44 / k - 1e-6)
	end
	local function widthAt(text, pad)
		local cell = math.floor(W.inviteIconPx(text, plan.BlockH, k, grow, lipD) / 9)
		local sc = math.max(1, math.min(cell, 2), math.floor(cell * k + 0.5))
		return math.ceil(pad + 9 * sc / k + 6 / k + W.textW("Invite", "Button", text) + pad)
	end
	plan.W = widthAt(plan.Text, K.INVITE_PAD)
	-- (stand-in fix round 1) on a short phone the Ready / Leave (Start / Leave) row right under the title row stops
	-- K.JUMP_INSET short of the row's right end (W.buttonRow), and the block sits right above that gap: its drawn edge keeps
	-- INVITE_AIR (4 screen px) off Leave's drawn edge (the kit's SignMetrics.Edge), else the two wood edges join at the
	-- corner. The block narrows to fit (the text's touch floor 18, then smaller pads); nothing fits: no block.
	-- (stand-in fix round 2) on every short layout, phone or not: Ready / Leave is the row right under the title row
	-- wherever the window is short, and W.buttonRow keeps the same end free while the block shows. Both edges as the kit
	-- draws them, snapped to whole screen px (PixelIcon.Px: the block's 2 draws 2 px at 0.8, 2.5 design px).
	-- (stand-in fix round 4, Q6 (c)) the same cap where the block sits in that free end itself (a tablet, a touch window)
	-- (stand-in fix round 5, the owner's answer of 2026-12-17) on that row the text stays Ready / Leave's size (20 design px,
	-- 16 px at 0.8) and the pad narrows first (INVITE_PADS_ROW). (stand-in fix round 6, owner Q5) the block on that row
	-- draws the kit's 5 px edge (edgeD), so the cap is 110 - 5 - 5 - 5 = 95 design px at 0.8 (round 5's slim edge: 97.5),
	-- 96 at 1, 97.2 at 1.25. With the game's real widths ("Invite" at 20 is 55.6 design px: the renders measure 44.45 px at
	-- 0.8) the 16 px text fits with a 4 design px pad at 0.8 (3.2 screen px; a 94 design block), 8 at 1 (96), 6 at 1.25
	-- (95). The pads go down to 2 so a wider measure (the smoke mock's 0.5 em a glyph: 60) still keeps the 16 px text (pad
	-- 2 at 0.8 in the mock only). A smaller text only where no pad fits (no measured size)
	if short or inRow then
		local capW = K.JUMP_INSET - PixelIcon.Px(CloudUI.SignMetrics.Edge, k) - PixelIcon.Px(edgeD, k) - K.INVITE_AIR / k
		if plan.W > capW then
			plan.W = nil
			local texts, pads = { plan.Text, K.INVITE_TEXT }, K.INVITE_PADS_SHORT
			if inRow then
				texts, pads = K.INVITE_TEXTS_ROW, K.INVITE_PADS_ROW
			end
			for _, text in ipairs(texts) do
				for _, pad in ipairs(pads) do
					local w = widthAt(text, pad)
					if w <= capW then
						plan.W, plan.Text = w, text
						break
					end
				end
				if plan.W then
					break
				end
			end
			if not plan.W then
				return off
			end
		end
	end
	-- the title's room: the box's width inside its 10 px pads (design px), less the block and the gap. The box is the
	-- window's width less the panel's frame (12 px a side) and the page pads; once laid out, the narrower of that and its
	-- drawn width (the first refresh after opening has no drawn width yet)
	local boxW = (U.Holder and U.Holder.Size.X.Offset or 0) - 24 - 2 * CloudUI.Metrics.SignPagePad
	local drawnW = (U.Party and U.Party.AbsoluteSize.X or 0) / k
	if drawnW > 40 then
		boxW = math.min(boxW, drawnW)
	end
	if boxW <= 40 then
		return off
	end
	local room = boxW - 20 - plan.W - K.INVITE_GAP
	for _, t in ipairs(W.partyTitles(mine)) do
		if W.textW(t, "Heading", 20) + 2 <= room then
			plan.Title = t
			break
		end
	end
	if inRow then
		plan.Title = nil -- (Q6 (c)) the title row is today's: the full title, the whole row
	elseif not plan.Title then
		return off
	end
	plan.Icon = W.inviteIconPx(plan.Text, plan.BlockH, k, grow, lipD)
	if touch then
		-- Ready / Leave (or Start / Leave) stay whole in the box with the taller row
		local _, avail = W.listAndAvail(contentH, short, W.partyHeight(short, mine, plan), footerH)
		local hs, buttonsAt = W.partyRows(short, mine, plan, false)
		local y = 8
		for i = 1, buttonsAt do
			if hs[i] > 0 then
				y = y + hs[i] + 6
			end
		end
		if y > avail then
			return off
		end
	end
	return plan
end

-- (stand-in fix round 2) everything W.invitePlan reads, as one string: Roblox's answer, the seats, the input and the
-- screen (phone, short, the dock's scale), the window's and the box's widths, the box's height and footer, the faces
-- row, the title's forms. W.refresh keeps the last plan while the key is the same; opening the window clears it
function W.inviteKey(mine, short, contentH, footerH)
	if not mine then
		return "none"
	end
	local hud = H.controller("HudController")
	local okC, can = pcall(function()
		return hud and type(hud.CanInvite) == "function" and hud.CanInvite() == true
	end)
	local rect = U.Dock and U.Dock.Rect
	return table.concat({
		tostring(okC and can),
		tostring(#(type(mine.Members) == "table" and mine.Members or {})),
		tostring(H.partyMax()),
		tostring(UserInputService.TouchEnabled) .. tostring(UserInputService.KeyboardEnabled),
		tostring(H.isPhone()),
		tostring(short),
		tostring(rect and rect.scale),
		tostring(U.Holder and U.Holder.Size.X.Offset),
		tostring(U.Party and U.Party.AbsoluteSize.X),
		tostring(contentH),
		tostring(footerH),
		tostring(W.facesHeight()),
		table.concat(W.partyTitles(mine), "|"),
	}, ";")
end

function W.partyHeight(short, mine, plan)
	local h = 16 + W.facesHeight()
	if mine then
		local n = #(type(mine.Members) == "table" and mine.Members or {})
		h = h + W.titleH(plan) + 24 + n * ((short and K.MEMBER_H_SHORT or K.MEMBER_H) + 6) + W.buttonsH(short, plan) + 18
	else
		local parties = S.Lobby and type(S.Lobby.Parties) == "table" and #S.Lobby.Parties or 0
		local rows = math.min(parties, W.maxParties(short))
		h = h + 26 + W.buttonH(short) + 24 + rows * (W.openRowH(short) + 6) + 18
	end
	return h
end

-- (U9-7 look) the party box ends on a whole row: as tall as the rows that fit in `avail` (the next one starts at the box's
-- edge; the fold cut a Join, a Kick or Ready / Leave through their labels), `avail` when every row fits. The rows as
-- partyNone / partyMine lay them out: the 8 px pad, 6 px gaps
-- (held-calls I6) the own party's rows as partyMine lays them out (the title row W.titleH(plan)), and the index of the
-- buttons' row among them
-- (hc-small3 T2) `up` (default S.LineUp, W.lineUp): "title" = the title, Ready / Leave, the READY line, the faces; "first" =
-- Ready / Leave, the line, the faces, the title; false = today's order
function W.partyRows(short, mine, plan, up)
	if up == nil then
		up = S.LineUp
	end
	local faces = math.max(0, W.facesHeight() - 6)
	local buttons = W.buttonsH(short, plan)
	local hs
	if up == "first" then
		hs = { buttons, 24, faces, W.titleH(plan) }
	elseif up then
		hs = { W.titleH(plan), buttons, 24, faces }
	else
		hs = { W.titleH(plan) }
		local rest = short and { buttons, faces, 24 } or { faces, 24, buttons }
		for _, h in ipairs(rest) do
			hs[#hs + 1] = h
		end
	end
	for _ = 1, #(type(mine.Members) == "table" and mine.Members or {}) do
		hs[#hs + 1] = short and K.MEMBER_H_SHORT or K.MEMBER_H
	end
	return hs, up == "first" and 1 or short and 2 or 4
end

-- (hc-small3 T2) row k of `hs` is whole in a box of `avail` design px (W.partyBoxH's rule: the 8 px pad, 6 px gaps; a 0
-- row is not laid out)
function W.rowFits(hs, avail, k)
	local y = 8
	for i, h in ipairs(hs) do
		if h > 0 then
			if y + h + 6 > avail then
				return false
			end
			y = y + h + 6
		end
		if i == k then
			return true
		end
	end
	return true
end

-- (hc-small3 T2) the READY line goes up under Ready / Leave on a short touch phone when today's order (title, Ready / Leave,
-- faces, line) leaves it under the box's fold. (fix round 1) Two orders, so nothing the box showed is lost where it can
-- stay: "title" (title, Ready / Leave, line, faces) where those three fit and today's order hid the faces too (the 360 and
-- 375 px tall phones: the box grows into the empty band under it); else "first" (Ready / Leave, line, faces, title: 568x320
-- by its height, 844x390 to 874x402 to keep the team row), where the floor list names the party's floor (W.refresh).
-- "first" only on a touch-only screen: with a keyboard (a tablet case, Studio's device emulator) + Invite is on the title
-- row (W.invitePlan), which must not go under the fold. 896x414 and every PC, tablet and tall layout keep today's order
function W.lineUp(mine, short, contentH, footerH)
	if not (mine and short and H.isPhone() and UserInputService.TouchEnabled) then
		return false
	end
	local _, avail = W.listAndAvail(contentH, short, W.partyHeight(short, mine), footerH)
	local today = W.partyRows(short, mine, nil, false)
	if W.rowFits(today, avail, 4) then
		return false
	end
	if not W.rowFits(today, avail, 3) and W.rowFits(W.partyRows(short, mine, nil, "title"), avail, 3) then
		return "title"
	end
	if not UserInputService.KeyboardEnabled and W.rowFits(W.partyRows(short, mine, nil, "first"), avail, 2) then
		return "first"
	end
	return false
end

function W.partyBoxH(avail, short, mine)
	local faces = math.max(0, W.facesHeight() - 6)
	local buttons = W.buttonH(short)
	local hs = { 26 }
	if mine then
		hs = W.partyRows(short, mine)
	else
		for _, h in ipairs({ faces, buttons, 24 }) do
			hs[#hs + 1] = h
		end
		local parties = S.Lobby and type(S.Lobby.Parties) == "table" and #S.Lobby.Parties or 0
		for _ = 1, math.min(parties, W.maxParties(short)) do
			hs[#hs + 1] = W.openRowH(short)
		end
	end
	local y, best = 8, nil
	for _, h in ipairs(hs) do
		if h > 0 then
			if y + h + 6 > avail then
				return best or avail
			end
			best = y + h + 6
			y = best
		end
	end
	return avail
end

function W.footer()
	if not U.Footer then
		return
	end
	local text = ""
	if S.Hint and os.clock() < S.Hint.Until then
		text = S.Hint.Text
	else
		local rec = H.record()
		local sel = W.selected()
		local rp = H.recommended(sel)
		local power = H.teamPower()
		if rp and power > 0 and power < rp then
			text = "Your team looks weak for floor " .. sel .. ". Train it, or bring friends!"
		elseif rec.Best >= H.floorCount() then
			text = "Every floor cleared! Run them again for loot."
		else
			text = "Rooms, waves and a boss. Solo or up to " .. tostring(H.partyMax() - 1) .. " friends." -- (you + the rest)
		end
	end
	U.Footer.Text = text
end

function W.layout()
	if not U.Dock then
		return
	end
	U.Dock.Refresh()
	local rect = U.Dock.Rect
	if not rect then
		return
	end
	S.Short = rect.designH < K.SHORT
end

function W.refresh()
	if not S.Built or not S.Open then
		return
	end
	W.layout()
	local short = S.Short
	local rec = H.record()
	local power = H.teamPower()
	U.Record.Text = "Best: floor " .. rec.Best .. " " .. G.Dot .. " " .. rec.Clears .. " clears " .. G.Dot .. " " .. rec.Runs .. " runs"
	U.Power.Text = H.commas(power)
	W.refreshFloors(rec, short)
	-- the party box (rebuilt: a handful of frames, only on a payload / a tap)
	local mine = S.Lobby and type(S.Lobby.Mine) == "table" and S.Lobby.Mine or nil
	-- (held-calls I6) the + Invite block's plan for this refresh (in the signature: a new answer rebuilds the box);
	-- (stand-in fix round 2) worked out again only when one of its inputs changed (W.inviteKey): the tick runs this every
	-- K.TICK while the window is open, and a plan measures 3 to 11 texts
	local invKey = W.inviteKey(mine, short, U.Holder.Size.Y.Offset - 82, H.isPhone() and 0 or 26)
	if invKey ~= S.InviteKey or not S.Invite then
		S.InviteKey = invKey
		S.Invite = W.invitePlan(mine, short, U.Holder.Size.Y.Offset - 82, H.isPhone() and 0 or 26)
	end
	-- (hc-small3 T2) the READY line's place (in the signature); worked out again after a build: the faces row's height
	-- (W.facesHeight) is known once the row exists, so a first build without it is redone at once, not a tick later
	local function lineUp()
		return W.lineUp(mine, short, U.Holder.Size.Y.Offset - 82, H.isPhone() and 0 or 26)
	end
	S.LineUp = lineUp()
	local sig = W.partySig(mine, short)
	local built = false
	for _ = 1, 2 do
		if sig == S.PartySig then
			break
		end
		built = true
		S.PartySig = sig
		if U.Faces then
			U.Faces.Destroy()
			U.Faces = nil
		end
		H.clear(U.Party)
		U.Countdown, U.Start, U.Ready, U.Solo, U.Create = nil, nil, nil, nil, nil
		if mine then
			W.partyMine(U.Party, short, mine)
		else
			W.partyNone(U.Party, short, W.selected())
		end
		S.LineUp = lineUp()
		sig = W.partySig(mine, short)
	end
	-- (hc-small3 fix round 2) another box starts at its top: JOIN and PARTY sit under the box's fold on a phone, and the
	-- scroll that reached them hid Ready / Leave and the READY line of the party it opened. The same box keeps its scroll
	local boxOf = mine and "m" .. tostring(mine.Leader) or "none"
	if boxOf ~= S.BoxOf then
		if S.BoxOf ~= nil then
			S.BoxFree = os.clock() + K.BOX_WAIT -- (fix round 3) the buttons under the finger are other ones now (W.boxWait)
			S.BoxEnd = os.clock() + K.BOX_MAX
			if not mine then
				S.ScrollTo = W.selected() -- (fix round 4) the party's floor may be locked for this player: the list shows SOLO / PARTY's
			end
		end
		S.BoxOf = boxOf
		U.Party.CanvasPosition = Vector2.new(0, 0)
	end
	if built then
		S.PartySig = sig
	elseif mine and U.Countdown then
		local cd = W.countdownText(mine)
		if cd then
			U.Countdown.Text = cd
			U.Countdown.TextColor3 = C.Warn
		end
	end
	-- (hc-small3 fix round 1) the title under the fold: the list's one row is what names the party's floor, so it goes to that
	-- floor when the party is joined, its floor changes or the screen turns (once each: a list scrolled by hand stays)
	local lineFloor = S.LineUp == "first" and W.selected() or nil
	if lineFloor and lineFloor ~= S.LineFloor then
		S.ScrollTo = lineFloor
	end
	S.LineFloor = lineFloor
	local contentH = U.Holder.Size.Y.Offset - 82
	local partyH = W.partyHeight(short, mine)
	-- phones: no footer line (the bottom edge of the sheet sits under Roblox's thumbstick / jump buttons)
	local footerH = H.isPhone() and 0 or 26
	U.Footer.Visible = footerH > 0
	-- (U9-7 look) whole rows only: the list's top pad and n rows with their gaps (238 px at 1080p showed half a row at
	-- each end); what is left goes to the party box under it (held-calls I6: W.listAndAvail, the rule as it was)
	local listH, avail = W.listAndAvail(contentH, short, partyH, footerH)
	local pad = CloudUI.Metrics.SignPagePad
	U.Floors.Size = UDim2.new(1, -2 * pad, 0, listH)
	U.Party.Position = UDim2.fromOffset(pad, 36 + listH + 6)
	U.Party.Size = UDim2.new(1, -2 * pad, 0, W.partyBoxH(avail, short, mine))
	W.footer()
	if S.ScrollTo then
		-- bring the selected floor into view once after opening
		local f = S.ScrollTo
		S.ScrollTo = nil
		local rowH = (short and K.ROW_H_SHORT or K.ROW_H) + 6
		local top = 8 + (f - 1) * rowH
		local maxY = math.max(0, 8 + H.floorCount() * rowH + 8 - listH)
		-- (U9-7 look) the selected row whole at the top of the list, on every screen (a portrait sheet kept the list at
		-- floor 1 and showed floors 1-2 with the picked floor 3 under the fold; half a row above it read as cut on PC). The
		-- coverage checks clip a scrolling frame's rows to it, so the rows scrolled away no longer count as covered screen
		local want = top - 8
		-- CanvasPosition is screen px (it runs to AbsoluteCanvasSize - AbsoluteWindowSize): the design px times the dock's
		-- scale (0.8 on a phone put the selected row half a row too high)
		local scale = (U.Dock.Rect and tonumber(U.Dock.Rect.scale)) or 1
		U.Floors.CanvasPosition = Vector2.new(0, math.max(0, math.min(maxY, want)) * scale)
	end
end

function W.partySig(mine, short)
	local parts = { tostring(short), "u" .. tostring(S.LineUp) }
	if mine then
		parts[#parts + 1] = "m" .. tostring(mine.Leader) .. ":" .. tostring(mine.Floor) .. ":" .. tostring(mine.Countdown ~= nil) .. ":" .. tostring(S.ReadyWant)
			.. ":" .. tostring(S.LobbyAt)
		local inv = S.Invite -- (held-calls I6) the + Invite block: shown, its row, its width, the title's form
		parts[#parts + 1] = (inv and inv.On) and ("i" .. tostring(inv.Where) .. ":" .. tostring(inv.RowH) .. ":" .. tostring(inv.BlockH) .. ":" .. tostring(inv.W)
			.. ":" .. tostring(inv.Title) .. ":" .. tostring(inv.Icon)) or "i-"
		for _, m in ipairs(type(mine.Members) == "table" and mine.Members or {}) do
			if type(m) == "table" then
				parts[#parts + 1] = tostring(m.UserId) .. tostring(m.Ready) .. tostring(m.Power)
			end
		end
	else
		parts[#parts + 1] = "n" .. tostring(W.selected())
		for _, p in ipairs(S.Lobby and type(S.Lobby.Parties) == "table" and S.Lobby.Parties or {}) do
			if type(p) == "table" then
				parts[#parts + 1] = tostring(p.Leader) .. ":" .. tostring(p.Floor) .. ":" .. tostring(p.Count) .. ":" .. tostring(p.Open) .. ":" .. tostring(p.Room)
			end
		end
	end
	return table.concat(parts, ",")
end

----------------------------------------------------------------------
-- Open / close
----------------------------------------------------------------------
function W.onBack(_name, inputState)
	if inputState == Enum.UserInputState.Begin and S.Open then
		DungeonController.Close()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

function W.syncBack()
	if S.Open == S.BackBound then
		return
	end
	S.BackBound = S.Open
	if S.Open then
		pcall(function()
			ContextActionService:BindActionAtPriority(K.BACK_ACTION, W.onBack, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		end)
	else
		pcall(function()
			ContextActionService:UnbindAction(K.BACK_ACTION)
		end)
	end
end

-- (kit-b U9-7) on a touch screen Roblox's thumbstick and jump button go while the window is open (the jump button sat on
-- SOLO and READY at 844x390) and come back as they were: MenuController keeps the one owner set (looked up at open / close
-- time: no require cycle), as the Index, the Pets window and the Arena do
function W.syncTouch()
	local want = S.Open == true and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if want == (S.TouchOff == true) then
		return
	end
	S.TouchOff = want
	local menu = H.controller("MenuController")
	if menu and type(menu.SetTouchHidden) == "function" then
		H.safe("touch", menu.SetTouchHidden, "Dungeon", want)
	end
end

function W.closeOthers()
	for _, name in ipairs({ "MenuController", "IndexController", "FusionController", "CareController", "ArenaController", "ObbyController" }) do
		local mod = H.controller(name)
		if mod and type(mod.Close) == "function" then
			pcall(mod.Close)
		end
	end
end

function DungeonController.Open(floorIndex, portal)
	if not initialized then
		DungeonController.Init()
	end
	if not U.Gui or H.inMatch() then
		return false
	end
	if S.Run or H.runAttr() then
		return false -- inside a run the run card is the dungeon's UI
	end
	if not W.build() then
		return false
	end
	local n = tonumber(floorIndex)
	if n and n >= 1 and n <= H.floorCount() then
		S.Floor = math.floor(n)
	end
	S.AtPortal = (typeof(portal) == "Instance") and portal or nil
	local was = S.Open
	if not was then
		W.closeOthers()
	end
	S.Open = true
	S.Token = S.Token + 1
	S.PartySig = nil
	S.InviteKey = nil -- (stand-in fix round 2) the + Invite plan is worked out afresh on opening
	if not was then
		S.ScrollTo = W.selected()
		S.BoxOf = nil -- (hc-small3 fix round 2) the party box opens at its top (W.refresh)
	end
	W.syncBack()
	W.syncTouch()
	U.Holder.Visible = true
	if not was then
		U.Pop.Scale = 0.9
		H.tween(U.Pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	H.request("Open")
	W.refresh()
	R.refresh()
	if not was then
		DungeonController.Opened:Fire("Dungeon")
	end
	return true
end

function DungeonController.Close()
	if not S.Open then
		return
	end
	S.Open = false
	S.AtPortal = nil
	S.Token = S.Token + 1
	local mine = S.Token
	W.syncBack()
	W.syncTouch()
	if U.Pop then
		H.tween(U.Pop, 0.12, { Scale = 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(0.13, function()
		if S.Token == mine and not S.Open and U.Holder then
			U.Holder.Visible = false
			U.Pop.Scale = 1
		end
	end)
	R.refresh()
	DungeonController.Closed:Fire("Dungeon")
end

function DungeonController.IsOpen()
	return S.Open == true
end

-- (PlatesNote) true while a run's End card is up
function DungeonController.EndShown()
	return U.End ~= nil and U.End.Root.Visible == true
end

function DungeonController.Request(action, a, b)
	return H.request(action, a, b)
end

function DungeonController.GetState()
	return {
		Window = S.Open and "Dungeon" or nil,
		Floor = S.Built and W.selected() or S.Floor,
		Lobby = S.Lobby,
		Run = S.Run,
		End = S.End,
		Loot = S.Loot,
		Totals = S.Totals,
		Ready = S.ReadyWant,
		Lit = S.Lit,
		CardMode = S.CardMode,
		Countdown = S.Lobby and S.Lobby.Mine and W.countdown(S.Lobby.Mine) or nil,
		Fade = S.Fade and S.Fade.Phase or nil, -- "Out" | "Hold" | "In" while the room change fade shows
		Door = (S.Run and R.doorWait()) or nil, -- "press" | "wait" | "go" at an open door
		Enter = S.Enter and S.Enter.Phase or nil, -- "Rush" | "Cover" | "Hold" | "Reveal" while the entrance plays
		Walk = S.Walk and S.Walk.Phase or nil, -- "Hold" | "Walk" | "Blend" while the room walk-in plays
		WalkSkip = S.WalkSkip, -- wave 6: why the last room payload played no walk-in: "NoFade" | "FadeIn" | "InMatch" |
		-- "NoCharacter" | "NoRoom" | "Inward" | "Error" (nil = it played)
		Shoulder = S.ShoulderHum ~= nil,
	}
end

----------------------------------------------------------------------
-- The run card (desktop side card / phone top-band chip), the toasts and the End card
----------------------------------------------------------------------
function R.build()
	-- (IgnoreGuiInset stays false like every text-carrying gui; R.place converts screen px to the gui area)
	local gui = CloudUI.NewScreenGui("NimbusDungeonRun", K.RUN_ORDER)
	U.RunGui = gui
	-- the side card
	-- (kit-b U9-7) a hanging stone notice nailed up at its top corners, its lip in the floor's element colour (R.refresh)
	local card = NeonKit.Card({ Name = "RunCard", Skin = "Sign", Size = UDim2.fromOffset(K.CARD_W, 200), Color = C.Accent, LipPx = K.CARD_LIP, Parent = gui })
	SignKit.Nails(card.Root, { Inset = 5, ZIndex = 3 })
	card.Root.Visible = false
	U.Card = card
	U.CardScale = Util.Create("UIScale", { Name = "ReadScale", Scale = 1, Parent = card.Root })
	local body = H.frame(card.Body, "List", { Size = UDim2.new(1, 0, 1, 0) })
	H.pad(body, 14, 10, 12, 12)
	H.list(body, Enum.FillDirection.Vertical, 6)
	U.CardList = body
	U.CardTitle = H.text(body, "Title", "", "Heading", 21, INK, { Size = UDim2.new(1, 0, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 1 })
	U.CardRoom = H.text(body, "Room", "", "Heading", 19, INK, { Size = UDim2.new(1, 0, 0, 26), RichText = false, LayoutOrder = 2 })
	U.CardWave = H.text(body, "Wave", "", "Body", 18, MUTED, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 3 })
	-- (U9-7 look) a party's countdown as five gold blocks, one going out a second over the last five (the bars' one
	-- language: the loading bar's blocks, lip and all); in the Wave line's place, which a countdown never shows
	U.CardCount = SignKit.BlockRow(body, { Count = 5, BlockW = 22, BlockH = 14, Gap = 4, LipPx = 3 })
	U.CardCount.Name = "CountBlocks"
	U.CardCount.LayoutOrder = 3
	U.CardCount.Visible = false
	U.CardStatus = H.text(body, "Status", "", "Body", 19, INK, { Size = UDim2.new(1, 0, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 4 })
	-- (kit-b U9-7) the loot toast: a square plate in the toast's colour (gold loot, sky a lost room) with the ink that reads on it
	U.CardToast = H.frame(body, "LootToast", { BackgroundTransparency = 0, BackgroundColor3 = C.Gold, Size = UDim2.new(1, 0, 0, 58), Visible = false, LayoutOrder = 5 })
	H.edge(U.CardToast, SIGN.Wood, 2)
	H.pad(U.CardToast, 10, 6, 10, 6)
	U.CardToastText = H.text(U.CardToast, "Text", "", "Heading", 19, INK, { Size = UDim2.new(1, 0, 1, 0), TextWrapped = true })
	-- (U9-7 look) the pitch toast's icon tile at the plate's left (the room's chest, the chest's coin); the text after it
	U.CardToastIcon = H.iconTile(U.CardToast, "IconTile", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	U.CardMembers = H.frame(body, "Members", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 6 })
	Util.Create("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 26), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = U.CardMembers })
	U.CardLoot = H.text(body, "Loot", "", "Heading", 18, C.Good, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 7 })
	local buttons = H.frame(body, "Buttons", { Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 8 })
	U.CardButtons = buttons
	H.list(buttons, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Right)
	-- (bug batch 2 #14: no CHEST button; a chest is picked only with its own E prompt in the alcove)
	U.CardReady = W.button(buttons, "ReadyButton", "Ready", "Green", UDim2.new(0.5, -4, 1, 0), 2, R.ready)
	U.CardLeave = W.button(buttons, "LeaveButton", "Leave", "Red", UDim2.new(0.5, -4, 1, 0), 3, R.leave)
	-- the phone chip (one line in Roblox's top band)
	local chip = NeonKit.Card({ Name = "RunChip", Skin = "Sign", Size = UDim2.fromOffset(420, K.CHIP_H), Color = C.Accent, LipPx = 4, Parent = gui })
	chip.Root.Visible = false
	U.Chip = chip
	U.ChipScale = Util.Create("UIScale", { Name = "ReadScale", Scale = 0.8, Parent = chip.Root })
	U.ChipText = H.text(chip.Body, "Text", "", "Heading", 19, INK, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -112, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	-- (U9-7 look) a toast on the chip (a phone's loot / chest flash) wears the plate's icon tile before its words
	U.ChipIcon = H.iconTile(chip.Body, "IconTile", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
	local function chipPress()
		if S.Run then
			R.leave()
		elseif S.Lobby and S.Lobby.Mine and LocalPlayer and S.Lobby.Mine.Leader ~= LocalPlayer.UserId and not W.myReady(S.Lobby.Mine) then
			R.ready()
		end
	end
	U.ChipButton = W.button(chip.Body, "LeaveButton", "Leave", "Red", UDim2.fromOffset(92, K.CHIP_LEAVE_H), 1, chipPress)
	U.ChipButton.AnchorPoint = Vector2.new(1, 0.5)
	U.ChipButton.Position = UDim2.new(1, -5, 0.5, 0)
	-- (keys look r3: the chip's Leave was a 74 x 30 px touch target on a phone; the battle card's Leave has its 44 px pad) a
	-- clear pad over the button, a thumb's K.CHIP_HIT screen px tall (the chip's 0.8 scale undone), centred on it
	local hit = Util.Create("TextButton", { Name = "LeaveHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = U.ChipButton.ZIndex + 2, Parent = U.ChipButton })
	hit:SetAttribute("HitFor", "LeaveButton")
	hit.Activated:Connect(chipPress)
	U.ChipHit = hit
	R.placeHit()
	-- (U9-7 look) the bars' one language on the phone chip too: the countdown's five gold blocks (the desktop card's row)
	-- and a run's room blocks, at the chip's right end before its button (R.fitChip places them and fits the chip round
	-- its words and blocks: it was a wide plank with only words, about 60 % blank)
	U.ChipCount = SignKit.BlockRow(chip.Body, { Count = 5, BlockW = 22, BlockH = 14, Gap = 4, LipPx = 3 })
	U.ChipCount.Name = "CountBlocks"
	U.ChipCount.AnchorPoint = Vector2.new(1, 0.5)
	U.ChipCount.Visible = false
	-- the End card
	-- (Pitch 2 item 02 B, look review round 1: "two result-card styles side by side") the battle's ONE result template
	-- (BattleController.ResultTemplate): the head band in the result's colour (a cleared floor green, a lost run violet) with
	-- its icon and word, the mode - reason line, stat rows with ticks, equal reward chips, the notes (the first clear, the
	-- unlock) and OK across the card, its lip in five parts the 14 s auto-close; no nails, the stone lip (the pitch's card).
	-- R.fillEnd builds the body (again only when the width or a value changes)
	local endCard = NeonKit.Card({ Name = "EndCard", Skin = "Sign", Size = UDim2.fromOffset(K.END_W, 200), Color = SIGN.StoneLip, LipPx = K.CARD_LIP, Parent = gui })
	endCard.Root.Visible = false
	U.End = endCard
	U.EndScale = Util.Create("UIScale", { Name = "ReadScale", Scale = 1, Parent = endCard.Root })
end

-- (keys look r3) the chip's Leave pad centred on the whole button: the button's UIPadding (its lip's room) moves its
-- children's box, so the pad undoes it; again after a restyle (CloudUI.SetStyle may pad the button anew)
function R.placeHit()
	local hit, b = U.ChipHit, U.ChipButton
	if not hit or not b then
		return
	end
	local p = b:FindFirstChildOfClass("UIPadding")
	local pl, pr, pt, pb = 0, 0, 0, 0
	if p then
		pl, pr, pt, pb = p.PaddingLeft.Offset, p.PaddingRight.Offset, p.PaddingTop.Offset, p.PaddingBottom.Offset
	end
	hit.Position = UDim2.new(0.5, (pr - pl) / 2, 0.5, (pb - pt) / 2)
	hit.Size = UDim2.new(1, pl + pr, 0, math.max(b.Size.Y.Offset, math.ceil(K.CHIP_HIT / K.CHIP_SCALE)))
end

function R.ready()
	local mine = S.Lobby and S.Lobby.Mine
	if not mine then
		return
	end
	local now = not W.myReady(mine)
	if H.request("Ready", now) then
		S.ReadyWant = now
		S.PartySig = nil
		R.refresh()
		W.refresh()
	end
end

-- bug batch 2 #14: true while the server still owes me a chest in the alcove (Run.ChestOwed lists the members who have
-- not picked one; an older payload without it: until my Chest arrives)
function R.chestOwed()
	local run = S.Run
	if not run or run.State ~= "Treasure" or S.ChestOpened then
		return false
	end
	if type(run.ChestOwed) ~= "table" then
		return true
	end
	local me = LocalPlayer and LocalPlayer.UserId
	for _, uid in ipairs(run.ChestOwed) do
		if uid == me then
			return true
		end
	end
	return false
end

-- bug batch 2 #14: once I picked (or the alcove owes me nothing) the other chests' "Pick ONE chest / Open" prompts
-- would only refuse: switch them off locally (the server still checks every pick; it switches taken ones off for all)
function R.lockChests()
	local run = S.Run
	if not run or run.State ~= "Treasure" or R.chestOwed() then
		return
	end
	local pocket = (S.Pocket and S.Pocket.Parent) and S.Pocket or R.findPocket()
	if not pocket then
		return
	end
	for _, d in ipairs(pocket:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "ChestPrompt" and d.Enabled then
			d.Enabled = false
		end
	end
end

-- LEAVE: two presses within LEAVE_CONFIRM seconds -> DungeonRequest("Quit")
function R.leave()
	if not S.Run then
		return
	end
	local now = os.clock()
	if now <= S.LeaveArmed then
		S.LeaveArmed = 0
		H.request("Quit")
		R.refresh()
		return
	end
	S.LeaveArmed = now + K.LEAVE_CONFIRM
	R.refresh()
end

-- icon: (U9-7 look) the PixelIcon the toast's tile shows on the loot plate and the phone chip (nil: no tile)
function R.toast(text, color, seconds, short, icon)
	S.Toast = { Text = tostring(text), Short = short, Color = color or C.Gold, Icon = icon, Until = os.clock() + (seconds or K.TOAST_SECONDS) }
	R.refresh()
end

-- seconds left of the current run phase (counted locally from when it began)
function R.phaseLeft()
	local run = S.Run
	if not run then
		return nil
	end
	local since = os.clock() - S.PhaseAt
	if run.State == "Treasure" then
		return math.max(0, H.dungeonNumber("TreasureSeconds", K.TREASURE) - since)
	end
	return nil
end

-- the door wait (decision 2): "press" (go and press E), "wait" (I pressed, others not yet), "go" (the transit) or nil;
-- -> kind, missing count, names of who did not press yet
function R.doorWait()
	local run = S.Run
	if not run or run.EnterOpen ~= true then
		if run and run.Transit == true then
			return "go", 0, {}
		end
		return nil, 0, {}
	end
	local pressed = {}
	for _, uid in ipairs(type(run.Confirmed) == "table" and run.Confirmed or {}) do
		pressed[uid] = true
	end
	local names = {}
	for _, m in ipairs(type(run.Members) == "table" and run.Members or {}) do
		if not m.Left and not pressed[m.UserId] then
			names[#names + 1] = tostring(m.Name or "?")
		end
	end
	local missing = math.max(0, math.floor(tonumber(run.NeedConfirm) or #names))
	if LocalPlayer and pressed[LocalPlayer.UserId] then
		return "wait", missing, names
	end
	return "press", missing, names
end

-- touch-only devices tap the prompt's button instead of pressing E
function R.pressWord()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "tap Enter"
	end
	return "press E"
end

function R.doorText(short)
	local kind, missing, names = R.doorWait()
	if kind == "go" then
		return "Here we go!"
	elseif kind == "wait" then
		if missing <= 0 then
			return "Here we go!"
		end
		if short then
			return "Waiting for " .. missing .. " more"
		end
		return "Waiting for " .. missing .. " more (" .. table.concat(names, ", ") .. ")"
	elseif kind == "press" then
		return short and ("Door: " .. R.pressWord()) or ("Go to the door and " .. R.pressWord())
	end
	return nil
end

function R.statusText()
	local run = S.Run
	local left = R.phaseLeft()
	local door = R.doorText(false)
	if run.State == "Hall" then
		return door or "Get ready!"
	elseif run.State == "Corridor" then
		if run.Phase == "Walk" then
			return door or "Room cleared! The bars open..."
		end
		if S.Walk then
			return "Here we go!"
		end
		return door or "Walk into the room to start the fight"
	elseif run.State == "Fight" then
		return (tonumber(run.Room) == 4) and "Boss fight! Beat the boss and its escort" or "Fight! Beat every wave"
	elseif run.State == "Treasure" then
		return (R.chestOwed() and "Pick ONE chest! Exit in " or "Back to the plaza in ") .. H.clock(left or 0)
	elseif run.State == "Ending" then
		return "Back to the plaza..."
	end
	return ""
end

-- the run card is exactly as tall as its visible rows (fixed rows, no AutomaticSize)
function R.cardHeight()
	U.CardButtons.Visible = U.CardReady.Visible or U.CardLeave.Visible
	local ix = U.ChipIcon.Visible and (K.ICON_TILE + 4) or 0 -- (U9-7 look) the words after the toast's icon tile
	U.ChipText.Position = UDim2.fromOffset(12 + ix, 0)
	U.ChipText.Size = UDim2.new(1, (U.ChipButton.Visible and -112 or -20) - ix, 1, 0)
	local h = 10 + 12
	local n = 0
	for _, child in ipairs(U.CardList:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible then
			h = h + child.Size.Y.Offset
			n = n + 1
		end
	end
	h = h + math.max(0, n - 1) * 6 + K.CARD_LIP
	U.Card.Root.Size = UDim2.fromOffset(K.CARD_W, h)
end

-- (U9-7 look) a desktop card pushed down under a long enemy list (R.place) still ends 8 px above the battle HUD's ability
-- buttons: the Wave line goes first (the HUD's mode card says the wave in a fight), then the status line, then the loot
-- line (the room's loot still flashes on the card's toast), then the room line (the mode card says the room too:
-- "DUNGEON - Floor 3 - Room 2"), then the party's chips; a card that still reaches them (the loot plate under four enemy
-- rows) takes the chip form meanwhile. (fix6, keys look pol1 #2: ab11837's 12 px taller enemy list left 1280 x 720's card
-- 19 px over the keys where the party row needs 30, and the party went before the room line: the card kept "Room 2 / 4",
-- which the mode card says, and lost who is alive, which no other part shows.) R.refresh shows every line again on its
-- next pass
function R.fitCard()
	if S.CardMode ~= "Card" then
		return
	end
	local cmd = R.shownRect(R.guiPart("NimbusBattle", "Commands"))
	if not cmd then
		return
	end
	local f = U.CardScale.Scale
	local root = U.Card.Root
	local x0 = root.Position.X.Offset
	local y0 = root.Position.Y.Offset + R.inset()
	if cmd.x0 >= x0 + K.CARD_W * f or cmd.x1 <= x0 then
		return
	end
	for _, line in ipairs({ U.CardWave, U.CardStatus, U.CardLoot, U.CardRoom, U.CardMembers }) do
		if y0 + root.Size.Y.Offset * f <= cmd.y0 - 8 then
			return
		end
		if line.Visible then
			line.Visible = false
			R.cardHeight()
		end
	end
	if y0 + root.Size.Y.Offset * f > cmd.y0 - 8 then
		local vp = H.viewport()
		R.placeChip(vp.X, vp.Y, R.inset(), R.view())
		S.CardMode = "Chip"
		root.Visible = false
		U.Chip.Root.Visible = true
		R.fitChip()
	end
end

-- (U9-7 look) the phone chip round what it shows: its icon tile, its words (measured with the widest digits, so a ticking
-- clock does not resize it every second), its block row and its button, 8 px each side and 16 px to spare; never wider
-- than R.placeChip gave it (S.ChipMaxW: a chip fitted round a short toast grows back for longer words). A chip under the
-- band keeps its right edge (S.ChipRight), one in the band its left
function R.fitChip()
	local root = U.Chip.Root
	local maxW = S.ChipMaxW or root.Size.X.Offset
	if not U.ChipText.Visible or maxW <= 0 then
		return
	end
	local ix = U.ChipIcon.Visible and (K.ICON_TILE + 4) or 0
	local function wordsW()
		local m = R.measure(U.ChipText, (U.ChipText.Text:gsub("%d", "8")), nil)
		return m and math.ceil(m.X) or math.ceil(#U.ChipText.Text * U.ChipText.TextSize * 0.6)
	end
	-- (playtest 2026-11-28 C34) a countdown starts from its long form every pass (a chip that grew back shows it again)
	local words = S.ChipWords
	if words and words.Full and U.ChipText.Text ~= words.Full then
		U.ChipText.Text = words.Full
	end
	local textW = wordsW()
	local blocks = nil
	local ups = U.ChipText:FindFirstChild("Ups") -- (review C, C21: a loot flash's level-up count, R.ups)
	if U.ChipCount.Visible then
		blocks = U.ChipCount
	else
		blocks = U.ChipText:FindFirstChild("Rooms") or ups
	end
	-- (review C, C21: the level-up count 6 px after the words, the "   " between the loot's parts: 10 cut 640 x 360's words)
	local blocksW = blocks and (blocks.Size.X.Offset + ((blocks == ups) and 6 or 10)) or 0
	local buttonW = U.ChipButton.Visible and (U.ChipButton.Size.X.Offset + 5) or 0
	local want = 12 + ix + textW + blocksW + buttonW + 8 + 16
	-- the room blocks only beside words that stay whole ("Pick ONE chest! 0:40" beside LEAVE fills a dropped chip): the
	-- words say what to do, the blocks only where the run is
	local rooms = U.ChipText:FindFirstChild("Rooms")
	if rooms then
		rooms.Visible = want <= maxW
		if not rooms.Visible then
			want = want - blocksW
			blocksW = 0
		end
	end
	local width = math.min(maxW, want)
	-- the words fill what is left of the chip; the blocks sit right after them, inside it
	local textBox = width - 12 - ix - blocksW - buttonW - 8
	-- (C34) the long form would truncate ("Dung..." at 360 x 640, the seconds gone): the short form, measured again
	if words and words.Short and textBox < textW then
		U.ChipText.Text = words.Short
		textW = wordsW()
		want = 12 + ix + textW + blocksW + buttonW + 8 + 16
		width = math.min(maxW, want)
		textBox = width - 12 - ix - blocksW - buttonW - 8
	end
	-- (C34) still no room (a portrait phone's chip with its READY button beside the five blocks left the words 0 px): the
	-- blocks step aside, the words carry the seconds; they come back with the next refresh on a wider chip
	if words and textBox < textW and U.ChipCount.Visible then
		U.ChipCount.Visible = false
		blocksW = 0
		want = 12 + ix + textW + buttonW + 8 + 16
		width = math.min(maxW, want)
		textBox = width - 12 - ix - buttonW - 8
	end
	U.ChipText.Size = UDim2.new(0, math.max(0, textBox), 1, 0)
	if U.ChipCount.Visible then
		U.ChipCount.Position = UDim2.new(1, -(buttonW + 8), 0.5, 0)
	end
	if rooms then
		-- the room blocks hang off the words' right end (R.pips anchors them to the label's right edge)
		rooms.AnchorPoint = Vector2.new(1, 0.5)
		rooms.Position = UDim2.new(1, 10 + rooms.Size.X.Offset, 0.5, 0)
	end
	if ups and not rooms then
		-- (review C, C21) the level-up count right after the loot's words, as the room blocks hang (never dropped: it is the
		-- flash's one news the short words leave out; the words keep the rest of the chip)
		ups.AnchorPoint = Vector2.new(1, 0.5)
		ups.Position = UDim2.new(1, 6 + ups.Size.X.Offset, 0.5, 0)
	end
	if width ~= root.Size.X.Offset then
		root.Size = UDim2.fromOffset(width, root.Size.Y.Offset)
		if S.ChipRight then
			root.Position = UDim2.fromOffset(math.floor(S.ChipRight - width * U.ChipScale.Scale + 0.5), root.Position.Y.Offset)
		end
	end
end

-- the phone chip's one line (the battle HUD shows the wave during a fight)
function R.chipText(room, count)
	local run = S.Run
	local left = R.phaseLeft()
	if run.State == "Fight" then
		return (room >= count) and ("Floor " .. tostring(run.Floor or 1) .. " " .. G.Dot .. " Boss") or ("Room " .. room .. "/" .. count)
	elseif run.State == "Hall" or (run.State == "Corridor" and run.Phase == "Walk") then
		return R.doorText(true) or ((run.State == "Hall") and "Get ready!" or "Cleared!")
	elseif run.State == "Corridor" then
		return R.doorText(true) or "Walk in!"
	elseif run.State == "Treasure" then
		return (R.chestOwed() and "Pick ONE chest! " or "Exit in ") .. H.clock(left or 0)
	end
	return "Back soon..."
end

-- (kit-b U7b) the room pips after the room line; (U9-7 look) in the bar language: a small SignKit block row at the line's
-- right end (14 x 12 blocks on a 2 px lip), lit gold up to the room the run is in, the boss room's block red (its lip
-- red while it is ahead). The flat pips had no edge and no lip
function R.pips(label, room, count)
	local row = label:FindFirstChild("Rooms")
	if row and (room == nil or row:GetAttribute("Count") ~= count) then
		row:Destroy()
		row = nil
	end
	if room == nil then
		return -- (U9-7 look) no blocks (the phone chip's countdown, a toast)
	end
	if not row then
		row = SignKit.BlockRow(label, { Count = count, BlockW = 14, BlockH = 12, Gap = 3, LipPx = 2 })
		row.Name = "Rooms"
		row.AnchorPoint = Vector2.new(1, 0)
		row.Position = UDim2.new(1, 0, 0, math.floor((label.Size.Y.Offset - 12) / 2))
	end
	local lit = SignKit.FillBlocks(row, math.max(0, math.min(room, count)))
	local boss = row:FindFirstChild("Block" .. count)
	local face = boss and boss:FindFirstChild("Face")
	if face then
		face.BackgroundColor3 = (lit >= count) and SIGN.Red or SIGN.Stone
		local lip = face:FindFirstChild("Lip")
		if lip then
			lip.BackgroundColor3 = SIGN.RedLip
		end
	end
end

-- (review C, C21: a phone's chip flashed the loot's short form, "+$380 +24 tokens +70XP", and the room's level ups, said
-- only in the long toast's "(3 level ups!)", never reached a phone, whose level-up toasts C21 took away) the loot flash's
-- level-up count after its words: the up-chevron and the count ("^ 3"), hung off the words' right end as the room blocks
-- are (R.fitChip counts it in the chip's width). n nil / 0: none
function R.ups(label, n)
	local tag = label:FindFirstChild("Ups")
	n = math.floor(tonumber(n) or 0)
	if n <= 0 then
		if tag then
			tag:Destroy()
		end
		return
	end
	if not tag then
		tag = H.text(label, "Ups", "", "Heading", label.TextSize, INK, { AnchorPoint = Vector2.new(1, 0.5), TextXAlignment = Enum.TextXAlignment.Left })
		PixelIcon.Lead(tag, "up", { Gap = 4 })
	end
	tag.TextSize = label.TextSize
	tag.Text = tostring(n)
	local m = R.measure(tag, (tag.Text:gsub("%d", "8")), nil)
	local pad = tag:FindFirstChildOfClass("UIPadding")
	local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
	tag.Size = UDim2.new(0, math.ceil(m and m.X or (#tag.Text * tag.TextSize * 0.6)) + inset + 2, 1, 0)
end

function R.lootText()
	local t = S.Totals
	local parts = { "$" .. H.commas(t.Cash), H.commas(t.Tokens) .. " tokens", "+" .. H.commas(t.Xp) .. " XP" }
	if (tonumber(t.Gems) or 0) > 0 then
		parts[#parts + 1] = H.commas(t.Gems) .. " gems"
	end
	return table.concat(parts, "   ")
end

-- which card to show: "Run" (in a run), "Countdown" (a party countdown while the window is closed), or nil
function R.view()
	if H.inMatch() then
		return nil
	end
	if S.Run then
		return "Run"
	end
	local mine = S.Lobby and S.Lobby.Mine
	if mine and not S.Open and W.countdown(mine) ~= nil and not mine.InRun then
		return "Countdown"
	end
	return nil
end

-- Roblox's top bar height (the gui area starts below it)
function R.inset()
	local ok, inset = pcall(function()
		return game:GetService("GuiService"):GetGuiInset().Y
	end)
	return (ok and tonumber(inset)) or 0
end

-- view: R.view()'s answer (a dropped chip is its LEAVE alone only in a run)
function R.place(view)
	local vp = H.viewport()
	local w, h = vp.X, vp.Y
	local top = R.inset()
	local f = Theme.ScreenFactor(h)
	local phone = H.isPhone()
	S.CardMode = nil
	-- the End card
	local endH = U.End.Root.Size.Y.Offset
	-- bug batch 2 #1: phones start the End card below the HUD's top-right currency strips, so they stay in view
	-- for the result (the HUD still hides them should the card ever reach them)
	local strips = R.stripsBottom()
	S.EndMenuLeft = nil
	S.EndKeysOff = false
	S.EndTouchOff = false
	if phone and w < h then
		-- portrait: under the currency strips (clear of the screen's centre). (P2 fix A, look: beside the menu column it was
		-- 217.6 px wide at 390 x 844, its third chip alone on a second row) the battle result card's width (one template:
		-- K.END_W at 0.8, 352 px), 8 px from the right edge as the battle's card (Hud.ResultSpot); the menu tiles step aside
		-- where it covers them (R.endMenu), as they do for the battle's card
		S.EndCompact = false
		-- (keys lane, look review fixA r1: at 360 x 640 the vitals card lay on RUN and DASH under the card) spec 02 B: on a
		-- phone the vitals card hides while any result card is up, portrait too (R.endVitals: HudController.SetVitalsHidden)
		S.EndVitalsOff = true
		local scale = 0.8
		U.EndScale.Scale = scale
		local width = math.min(K.END_W, math.floor((w - 16) / scale))
		local left = math.floor(w - 8 - width * scale)
		U.End.Root.Size = UDim2.fromOffset(width, endH)
		-- (right under the strips, the battle card's row: at 18 % down the cleared floor's card reached over the centre)
		local y = strips > 0 and strips or (math.floor(h * 0.18) - top)
		-- (P2 fix A, look review r1: at 360 x 640 the cleared floor's card under the strips reached RUN) where it would reach
		-- the RUN / DASH keys under it, the top-right corner (the strips step aside: HudController's corner card), as the
		-- battle's card does (Hud.ResultSpot); still too tall there, the keys step aside while it shows (R.endKeys)
		local keysTop = R.keysTop(left, left + width * scale)
		if keysTop and top + y + endH * scale > keysTop - 8 then
			y = 6
			S.EndKeysOff = top + y + endH * scale > keysTop - 8
		end
		U.End.Root.Position = UDim2.fromOffset(left, y)
		if R.menuRight(w) > left then
			S.EndMenuLeft = left
		end
	elseif phone then
		R.placeEndLandscape(w, h, top, endH, strips)
		S.EndVitalsOff = true -- (spec 02 B: a phone's vitals card hides while a result card is up, wherever the card sits)
	else
		S.EndCompact = false
		U.EndScale.Scale = f
		U.End.Root.Size = UDim2.fromOffset(K.END_W, endH)
		-- (fix6 look0 #3c: at 960 x 540, a small window with a keyboard, the card at 30 % of the height started 1.2 px under
		-- the token strip's shadow and reached 56 px over the vitals card, '100 / 100' cut to '100 /') under the top-right
		-- strips by their shadow, the card's frame and air (R.stripsBottom keeps 8 px); and where the card still covers the
		-- vitals card's slot (8 px round it), the vitals card steps aside while the card shows, as a phone's does (spec 02 B)
		local x = math.floor(w - 12 - K.END_W * f)
		local y = math.floor(h * 0.3) - top
		if strips > 0 then
			y = math.max(y, strips + 2)
		end
		-- (held-calls I2 cards, fix round 1) a touch screen's restart card (a tablet, 1024 x 600 to 1366 x 1024; the level-ups
		-- card is taller) never reaches Roblox's jump button (a thumb for a plank lands on the jump): up to end 8 px over the
		-- button where it stays under the strips, else left of it
		local jb = (S.End ~= nil and R.endRecord(os.clock()) ~= nil) and H.jumpBox(w, h) or nil
		if jb then
			local bottom = top + y + endH * f
			if x < jb.x1 + 8 and jb.x0 < x + K.END_W * f + 8 and top + y < jb.y1 + 8 and jb.y0 < bottom + 8 then
				local up = math.floor(jb.y0 - 8 - endH * f) - top
				if up >= (strips > 0 and (strips + 2) or 0) then
					y = up
				else
					x = math.floor(jb.x0 - 8 - K.END_W * f)
				end
			end
		end
		U.End.Root.Position = UDim2.fromOffset(x, y)
		local vitals = R.vitalsSlot(top)
		local x1, y0, y1 = x + K.END_W * f, top + y, top + y + endH * f
		S.EndVitalsOff = vitals ~= nil and x < vitals.x1 + 8 and vitals.x0 < x1 + 8 and y0 < vitals.y1 + 8 and vitals.y0 < y1 + 8
	end
	-- the run card / chip
	if phone then
		R.placeChip(w, h, top, view)
		S.CardMode = "Chip"
	else
		-- (U9-7 look) below the battle HUD's enemy list when it reaches the card's column (four strips at 1280x720 end
		-- under 40 % of the height), the phone chip's rule; the 4 Hz refresh re-places it as the list grows or shrinks
		U.CardScale.Scale = f
		local x0 = math.floor(w - 12 - K.CARD_W * f)
		local y = math.floor(h * 0.4)
		local enemies = R.shownRect(R.guiPart("NimbusBattle", "Enemies"))
		if enemies and enemies.x1 > x0 then
			y = math.max(y, math.ceil(enemies.y1 + 8))
		end
		U.Card.Root.Position = UDim2.fromOffset(x0, y - top)
		S.CardMode = "Card"
	end
end

-- (held-calls I2 cards, fix round 1) Roblox's jump button in screen px while its touch controls show, else nil:
-- MovementController's numbers (70 px on a screen whose short side is 500 or less, 20 px off the foot; else 120 px, 90 px
-- off it; 10 px in from the right past half a button)
function H.jumpBox(w, h)
	local okG, shown = pcall(function()
		return game:GetService("GuiService").TouchControlsEnabled
	end)
	if not (UserInputService.TouchEnabled and okG and shown == true) then
		return nil
	end
	local small = math.min(w, h) <= 500
	local J = small and 70 or 120
	local bottom = h - (small and 20 or 0.75 * J)
	return { x0 = w - (1.5 * J + 10), x1 = w - (0.5 * J + 10), y0 = bottom - J, y1 = bottom }
end

-- (U9-7 look) the End card on a landscape phone, always at the kit's 0.8 (it shrank to 0.7 under the strips: a pixel size of
-- its own, reward text under the 14 px floor, and it still sat on the HUD's vitals). The first spot that holds it whole,
-- 8 px clear of the vitals, of DASH / RUN and above Roblox's jump band: the column LEFT of the HUD's currency strips at the
-- top of the gui area (the strips stay in view), under the strips, then the top-right corner (the strips step aside:
-- HudController's corner card); each with the reason line, then without it (the title says the floor). None: the same spots
-- again with the vitals card hidden while it shows (S.EndVitalsOff -> R.endVitals), last the corner without the reason
-- line. Weighed on every refresh (R.fillEnd,
-- right after, reads S.EndCompact); the inputs are the HUD's laid-out slots, so hiding the strips or the vitals does not
-- feed back. strips: R.stripsBottom()
function R.placeEndLandscape(w, h, top, endH, strips)
	local scale = 0.8
	local reasonRow = S.EndReasonRow or 0 -- (the template's reason line with its gap: R.fillEnd's last build with it)
	local fullH = S.EndCompact and (endH + reasonRow) or endH
	local y0 = math.max(0, 52 - top) -- never above the gui area
	local maxW = math.min(K.END_W, math.floor(w * 0.44 / scale))
	local buttons = R.keyRects()
	local vitals = R.vitalsSlot(top)
	local leftEdge = R.menuRight(w) + 8
	-- one spot: the card's right edge (screen px), its top (gui px), its design height -> right, width or nil
	local function try(right, y, cardH, ignoreVitals)
		local bottom = top + y + cardH * scale
		if bottom > h - 90 - 8 then
			return nil -- into Roblox's jump button (70 px, 20 px off the bottom)
		end
		for _, r in ipairs(buttons) do
			-- (hc-hud3: left of the narrower moneys the card reaches a key's column) its hard shadow keeps the air too
			local air = 8 + K.CHIP_SHADOW
			if r.y0 < bottom + 8 and r.x0 - air < right and r.x1 + 8 > right - maxW * scale then
				right = math.floor(r.x0 - air)
			end
		end
		local width = math.min(maxW, math.floor((right - leftEdge) / scale))
		if width < K.END_MIN_W then
			return nil
		end
		local left = right - width * scale
		if vitals and not ignoreVitals and left < vitals.x1 + 8 and vitals.x0 < right + 8 and top + y < vitals.y1 + 8 and vitals.y0 < bottom + 8 then
			return nil
		end
		return right, width
	end
	local spots = {}
	local stripsLeft = R.stripsLeft()
	if stripsLeft then
		-- (keys look r4: at 844 x 390 the card's hard shadow ended on the strips' frame, 0 px between them) left of the strips
		-- by the card's shadow (K.CHIP_SHADOW), the strips' 2 px frame, 4 px of air and 2 for the published left's rounding
		-- (R.stripsLeft is whole px; 844 x 390 drew the strips 0.4 px left of it)
		spots[#spots + 1] = { stripsLeft - (K.CHIP_SHADOW + 2 + 4 + 2), y0 }
	end
	if strips > 0 then
		spots[#spots + 1] = { w - 12, math.max(y0, strips) }
	end
	spots[#spots + 1] = { w - 12, y0 }
	local right, width, y, compact = nil, nil, y0, false
	-- (P2 fix A, look review r1) a short landscape phone's card (below) keeps that place while it shows: at its two-column
	-- width it is shorter than the narrow card the spots above weigh, so weighing them again would flip it back and forth
	local tightKey = string.format("%dx%d/%s", w, h, tostring(S.EndAt))
	local tight = S.EndTight == tightKey
	for _, spot in ipairs(tight and {} or spots) do
		for _, drop in ipairs({ false, true }) do
			if not right and (not drop or S.End ~= nil) then
				right, width = try(spot[1], spot[2], drop and (fullH - reasonRow) or fullH)
				y, compact = spot[2], drop
			end
		end
	end
	S.EndVitalsOff = false
	if not right then
		-- nowhere clear of the vitals: (Pitch 2 item 02 B, look review round 1: the End card is the battle's result template,
		-- taller than the old notice) the same spots in the same order with the vitals card stepping aside meanwhile (the
		-- spec: a phone's result card hides the vitals), so the strips stay in view; none: the corner without the reason line
		for _, spot in ipairs(tight and {} or spots) do
			for _, drop in ipairs({ false, true }) do
				if not right and (not drop or S.End ~= nil) then
					right, width = try(spot[1], spot[2], drop and (fullH - reasonRow) or fullH, true)
					y, compact = spot[2], drop
				end
			end
		end
		-- (P2 fix A, look review r1: at 640 x 360 the last resort below ran 7 px past the screen's foot, under RUN, DASH and
		-- the jump button, its third chip alone on a row) a phone too short for the card beside its controls: the card takes
		-- the top-right corner at the template's two-column width (the rows in 2 columns, the 3 chips on one row: the pitch's
		-- phone card), without the reason line, and while it shows the controls under it step aside as a phone window's do:
		-- the vitals card, the RUN / DASH keys (R.endKeys: MovementController.SetMobileHidden, a modal card's hold) and
		-- Roblox's stick and jump (R.endTouch: MenuController.SetTouchHidden). The template's full width (at the two columns'
		-- narrowest, 420, "Rooms" was cut to "R..." beside "4 / 4" at 640 x 360); where it reaches the menu column, the
		-- column's tiles step aside too (R.endMenu), as a portrait phone's do. (Ending left of the jump button instead put the
		-- card's middle in the screen's centre third at 640 x 360 and 844 x 390.)
		-- (only once the heights weighed above are this screen's narrow card's: R.fillEnd's last build was a landscape card at
		-- maxW, not a portrait one carried over by a turn of the phone)
		-- (P2 fix round C: and this End's own card, R.fillEnd's S.EndBuiltAt. A new End's first place weighs the last card's
		-- height until its fill: after a tall card a short one found no spot and latched the corner over the strips)
		if not right and (tight or (S.EndBuiltSig == ("true/" .. tostring(maxW)) and S.EndBuiltAt == S.EndAt)) then
			local limit = w - 12
			local wide = math.min(K.END_W, math.floor((limit - 8) / scale))
			local left = math.floor(limit - wide * scale)
			if wide >= K.END_TWO_COL then
				S.EndTight = tightKey
				right, width = limit, wide
				y, compact = y0, S.End ~= nil
				S.EndKeysOff = true
				S.EndTouchOff = true
				-- (weighed once for this card's place: with the tiles stepped aside the column's buttons read as gone)
				if not tight or S.EndTightMenu == nil then
					S.EndTightMenu = R.menuRight(w) > left
				end
				if S.EndTightMenu then
					-- (0: the whole column, as LossScreen's; the card may reach only the fold tab's touch pad, past the column's
					-- own edge, which MenuController's cover rule does not weigh)
					S.EndMenuLeft = 0
				end
			end
		end
		if not right then
			y, compact = y0, S.End ~= nil
			right, width = try(w - 12, y0, compact and (fullH - reasonRow) or fullH, true)
			right, width = right or (w - 12), width or maxW
		end
		S.EndVitalsOff = vitals ~= nil
	end
	S.EndCompact = compact
	U.EndScale.Scale = scale
	U.End.Root.Size = UDim2.fromOffset(width, compact and (fullH - reasonRow) or fullH)
	U.End.Root.Position = UDim2.fromOffset(math.floor(right - width * scale), y)
end

-- (U9-7 look) the HUD's vitals card slot in screen px (HudController.GetLayout().VitalsSlot: the same rect shown or
-- hidden, so the card's own hide does not move the End card), else its shown box, else nil
function R.vitalsSlot(top)
	local hud = H.controller("HudController")
	local ok, layout = pcall(function()
		return hud and hud.GetLayout()
	end)
	local slot = ok and type(layout) == "table" and layout.VitalsSlot or nil
	if type(slot) == "table" and tonumber(slot.W) and slot.W > 0 then
		return { x0 = slot.X, y0 = slot.Y + top, x1 = slot.X + slot.W, y1 = slot.Y + slot.H + top }
	end
	return R.shownRect(R.guiPart("NimbusHud", "Vitals"))
end

-- (U9-7 look) the left edge of the HUD's currency strips in the top-right corner (screen px = gui px across), nil when
-- they are elsewhere: HudController's TopRightLeft, laid out whether or not a corner card hides them meanwhile
function R.stripsLeft()
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	if not hud or hud:GetAttribute("CurrencyMode") ~= "TopRight" then
		return nil
	end
	local left = tonumber(hud:GetAttribute("TopRightLeft"))
	return (left and left > 0) and math.floor(left) or nil
end

-- (P2 fix A) the menu tiles step aside while a portrait phone's End card covers them (MenuController.SetColumnCovered
-- "DungeonEnd": the column frame keeps its place, so R.menuRight does not move); left: the card's left x, nil = let go
function R.endMenu(left)
	left = type(left) == "number" and left or nil
	if S.EndMenuSet == left then
		return
	end
	S.EndMenuSet = left
	local menu = H.controller("MenuController")
	if menu and type(menu.SetColumnCovered) == "function" then
		H.safe("menu", menu.SetColumnCovered, left, "DungeonEnd")
	end
end

-- (U9-7 look) the vitals card steps aside while the End card has nowhere else (HudController.SetVitalsHidden "DungeonEnd")
function R.endVitals(off)
	off = off == true
	if S.EndVitalsHid == off then
		return
	end
	S.EndVitalsHid = off
	local hud = H.controller("HudController")
	if hud and type(hud.SetVitalsHidden) == "function" then
		H.safe("vitals", hud.SetVitalsHidden, "DungeonEnd", off)
	end
end

-- (U9-7 review) a room fight's battle HUD is up (its mode card): a chip dropped under the band is then its LEAVE alone
-- (R.placeChip's S.ChipCompact). battle: R.battleParts(), nil = read it now
function R.chipFight(battle)
	battle = battle or R.battleParts()
	return battle.TopCard ~= nil and S.Run ~= nil and S.Run.State ~= "Ending"
end

-- (gate 2 C21, Opus stand-in) true while a loot flash with level ups is up whose words and count would not both stay whole
-- in a chip maxW design px wide (R.fitChip's sum: the 12 px pad, the icon tile, the words with the widest digits, the
-- count 6 px after them, the 8 px end; a flash shows no button). The count is built here at its real width (R.ups; the
-- refresh that follows draws the same count), so a count of two digits is measured too
function R.upsCut(maxW)
	local toast = S.Toast
	if not toast or os.clock() >= (tonumber(toast.Until) or 0) then
		return false
	end
	local n = math.floor(tonumber(toast.Ups) or 0)
	if n <= 0 then
		return false
	end
	R.ups(U.ChipText, n)
	local tag = U.ChipText:FindFirstChild("Ups")
	local words = tostring(toast.Short or toast.Text or "")
	local m = R.measure(U.ChipText, (words:gsub("%d", "8")), nil)
	local textW = m and math.ceil(m.X) or math.ceil(#words * U.ChipText.TextSize * 0.6)
	local ix = toast.Icon and (K.ICON_TILE + 4) or 0
	local upsW = tag and (tag.Size.X.Offset + 6) or K.CHIP_UPS_W
	return 12 + ix + textW + upsW + 8 > maxW
end

-- (U9-7 review) the phone chip. In Roblox's top band right of the top bar's pill (and of the HUD's strips when a battle
-- puts them in the band) and left of Roblox's "..." button, as wide as that span allows: the text truncates before LEAVE
-- moves. A span under K.CHIP_BAND_MIN (a run's three strips fill a landscape band, the pill a portrait one) drops the chip
-- under the band at the right edge, below what hangs there (the pill, the strips, the battle HUD's enemy list), where the
-- desktop card hangs too. In a room fight the battle HUD's mode card already says the room and the wave: a dropped chip
-- is then its LEAVE alone (S.ChipCompact), small enough to stay clear of the action buttons
function R.placeChip(w, h, top, view)
	local scale = K.CHIP_SCALE
	U.ChipScale.Scale = scale
	local pill = R.shownRect(R.guiPart("NimbusTopBar", "Pill"))
	local x0 = math.max((w < h) and 132 or math.max(300, math.floor(w * 0.36)), pill and math.ceil(pill.x1 + 8) or 0, R.pillsRight() + 8)
	local x1 = w - K.CHIP_RIGHT
	S.ChipCompact = false
	S.ChipRight = nil -- (U9-7 look) R.fitChip: a chip in the band keeps its left edge
	local bandW = math.min(K.CHIP_MAX_W, math.floor((x1 - x0) / scale))
	local band = x1 - x0 >= K.CHIP_BAND_MIN
	-- (gate 2 C21, Opus stand-in: at 926 x 428 to 956 x 440 the band beside a whole wallet is 220 to 250 px, and the count
	-- took its room out of the loot's words, "+$380 +24 tokens..." then the chevron) a loot flash whose words and count do
	-- not both fit the band whole drops under it for its few seconds, where the chip takes the count's room (below), as on
	-- every smaller phone; not in a fight, where the dropped chip is its LEAVE alone and the flash would not show at all
	if band and view == "Run" and R.upsCut(bandW) and not R.chipFight() then
		band = false
	end
	-- (hc-hud2, owner decision 85 A) in a fight the band is the battle's line (it says the room and the wave): the chip is its
	-- Leave alone, under the enemy list, as on a phone whose band never held it
	local fight = R.battleParts().TopCard
	if band and fight and fight.y0 < top then
		band = false
	end
	if band then
		R.listReserve(0)
		R.chipSkin(false)
		U.Chip.Root.Size = UDim2.fromOffset(bandW, K.CHIP_H)
		U.Chip.Root.Position = UDim2.fromOffset(x0, 4 - top)
		S.ChipMaxW = U.Chip.Root.Size.X.Offset
		return
	end
	local battle = R.battleParts()
	S.ChipCompact = view == "Run" and R.chipFight(battle)
	R.chipSkin(S.ChipCompact)
	-- (keys look r3: at 640 x 360 the dropped chip's red Leave stood 10 px above RUN, a held key, between the list's "+2
	-- more" and the keys, its shadow on RUN) in a fight the battle HUD's enemy list keeps the chip, its shadow, the gap
	-- and the team orders' 40 px off the thumbs' keys free under it (it shows fewer rows): the chip drops into that room;
	-- (keys look r4) the Leave button alone, the air over it from the list's ink and its own bevel and shadow
	R.listReserve(S.ChipCompact and (K.CHIP_LEAVE_H * scale + K.CHIP_REACH + K.CHIP_AIR + 2 * K.CHIP_BTN_OUT + K.CHIP_BTN_SHADOW
		+ K.CHIP_KEYS_GAP) or 0)
	if S.ChipCompact then
		battle = R.battleParts() -- (the list as it now lies)
	end
	local right = w - K.CHIP_EDGE
	local width = S.ChipCompact and U.ChipButton.Size.X.Offset or K.CHIP_LEAVE_W
	if not S.ChipCompact then
		-- (review C, C21: the loot flash's level-up count beside its words cut them, "+$380 +24 tokens +70..", at 640 x 360 to
		-- 844 x 390) a loot flash with level ups may take the count's room more, where the screen has it (the chip still drops
		-- past everything in its wider columns; R.fitChip trims it to what it shows)
		local ups = (S.Toast and tonumber(S.Toast.Ups) or 0) > 0
		width = math.min(K.CHIP_DROP_W + (ups and K.CHIP_UPS_W or 0), math.floor((right - R.menuRight(w) - 8) / scale))
	end
	local left = right - width * scale
	local list = battle.Enemies
	if S.ChipCompact and list and math.abs(list.x1 - right) <= 24 and list.x1 <= w - 4 then
		-- (keys look r3) flush with the enemy list's right edge from the start: the list's "+n more" tag at its left end
		-- (the reserve) stays beside the chip, the chip under the list's last row
		left, right = left + (list.x1 - right), list.x1
	end
	-- what hangs at the top: the pill, the strips, the HUD's whole top-right block (in the lobby the gift docks under the
	-- strips: HudController's TopRightLeft / TopRightBottom, gui px), the boost chips under it, the battle HUD's parts
	local below = {}
	for _, r in ipairs(battle.Parts) do
		below[#below + 1] = r
	end
	below[#below + 1] = pill
	below[#below + 1] = R.shownRect(R.guiPart("NimbusHud", "Currency"))
	below[#below + 1] = R.shownRect(R.guiPart("NimbusBoosts", "BoostChips"))
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	local block = (hud and hud:GetAttribute("CurrencyMode") == "TopRight") and tonumber(hud:GetAttribute("TopRightBottom")) or 0
	if block > 0 then
		below[#below + 1] = { x0 = tonumber(hud:GetAttribute("TopRightLeft")) or 0, y0 = top, x1 = right, y1 = top + block }
	end
	-- down past everything in the chip's columns that it would touch (a few rounds: one step can meet the next part);
	-- -> its top (screen px) and the part it hangs under (nil: right under the band)
	local chipH = (S.ChipCompact and K.CHIP_LEAVE_H or K.CHIP_H) * scale
	local function drop(x0, x1)
		local y, under = top + K.CHIP_GAP, nil
		for _ = 1, 8 do
			local moved = false
			for _, r in ipairs(below) do
				if S.ChipCompact then
					-- (keys look r4) by ink: the part's reach and CHIP_AIR round it against the button's bevel and shadow
					local m = (r.reach or K.CHIP_REACH) + K.CHIP_AIR
					local o, f = K.CHIP_BTN_OUT, K.CHIP_BTN_OUT + K.CHIP_BTN_SHADOW
					if r.x0 - m < x1 + f and x0 - o < r.x1 + m and r.y0 - m < y + chipH + f and y - o < r.y1 + m then
						y, under = math.ceil(r.y1 + m + o), r
						moved = true
					end
				elseif r.x0 < x1 and x0 < r.x1 and r.y0 < y + chipH and y < r.y1 then
					y, under = math.ceil(r.y1 + K.CHIP_GAP), r
					moved = true
				end
			end
			if not moved then
				break
			end
		end
		return y, under
	end
	local y, under = drop(left, right)
	if under and math.abs(under.x1 - right) <= 24 and under.x1 <= w - 4 then
		-- flush with the right edge of the part it hangs under (the enemy list, the strips): one column, not two
		left, right = left + (under.x1 - right), under.x1
		y = drop(left, right)
	end
	if S.ChipCompact and right > w - 4 - (K.CHIP_BTN_OUT + K.CHIP_BTN_SHADOW) then
		-- (keys look r4: the Leave button alone, flush with the list, put its bevel and shadow 1.4 px from the screen's right
		-- edge at 640 x 360) its ink keeps 4 px off the edge, as the list's target bracket does
		local most = w - 4 - (K.CHIP_BTN_OUT + K.CHIP_BTN_SHADOW)
		left, right = left - (right - most), most
		y = drop(left, right)
	end
	-- (the card's 4 px lip band stays under the body, empty: the button fills the body from the chip's top edge)
	U.Chip.Root.Size = UDim2.fromOffset(width, S.ChipCompact and (K.CHIP_LEAVE_H + 4) or K.CHIP_H)
	U.Chip.Root.Position = UDim2.fromOffset(math.floor(left + 0.5), y - top)
	S.ChipRight = right -- (U9-7 look) R.fitChip: a dropped chip keeps its right edge
	S.ChipMaxW = width
end

-- (keys look r4: the dropped chip's card round its Leave button drew two frames and two shadows, the card's purple lip
-- a 3.2 px sliver under the button) a fight's dropped chip (S.ChipCompact) is its Leave button alone: the card's face,
-- edge, finish and lip step aside, the button fills the chip; back for every other chip
function R.chipSkin(compact)
	compact = compact == true
	if S.ChipSkinCompact == compact then
		return
	end
	S.ChipSkinCompact = compact
	local root = U.Chip and U.Chip.Root
	if not root then
		return
	end
	root.BackgroundTransparency = compact and 1 or 0
	for _, c in ipairs(root:GetChildren()) do
		if c:IsA("UIStroke") then
			c.Enabled = not compact
		elseif c.Name == "FinishBevel" or c.Name == "FinishShine" or c.Name == "FinishShadow" then
			c:SetAttribute("FinishOff", compact)
			c.Visible = not compact
		elseif c.Name == "Lip" and c:IsA("GuiObject") then
			c.Visible = not compact
		end
	end
	U.ChipButton.Position = UDim2.new(1, compact and 0 or -5, 0.5, 0)
end

-- (keys look r3) the room (screen px) the battle HUD's enemy list keeps free under it for the dropped chip, 0 = none
function R.listReserve(px)
	px = tonumber(px) or 0
	if S.ListReserve == px then
		return
	end
	S.ListReserve = px
	local battle = H.controller("BattleController")
	if battle and type(battle.ReserveUnderList) == "function" then
		H.safe("listReserve", battle.ReserveUnderList, px)
	end
end

-- a gui part by its ScreenGui's name and its own (searched below it), or nil
function R.guiPart(guiName, partName)
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = pg and pg:FindFirstChild(guiName)
	return gui and gui:FindFirstChild(partName, true) or nil
end

-- a shown GuiObject's box in screen px { x0, y0, x1, y1 } (its ScreenGui's inset added back), nil while it is hidden,
-- empty or its ScreenGui is off. evenHidden: its own Visible is not asked (a part this card holds off, R.keyRects), nor its
-- ScreenGui's Enabled ((P2 fix round C) MovementController.SetMobileHidden holds RUN / DASH off by turning the whole
-- MobileControls gui off, so the next refresh saw no keys, put the card back where it reaches them and let them show: a
-- flip at 4 Hz)
function R.shownRect(obj, evenHidden)
	if not obj or not obj:IsA("GuiObject") then
		return nil
	end
	local cur = obj
	while cur and not cur:IsA("LayerCollector") do
		if cur:IsA("GuiObject") and not cur.Visible and not (evenHidden and cur == obj) then
			return nil
		end
		cur = cur.Parent
	end
	if not cur or not cur:IsA("ScreenGui") or not (cur.Enabled or evenHidden) then
		return nil
	end
	local p, s = obj.AbsolutePosition, obj.AbsoluteSize
	if s.X <= 4 or s.Y <= 4 then
		return nil
	end
	local dy = cur.IgnoreGuiInset and 0 or R.inset()
	return { x0 = p.X, y0 = p.Y + dy, x1 = p.X + s.X, y1 = p.Y + s.Y + dy }
end

-- the battle HUD's shown parts (its root's children, screen px) and its mode card's box (TopCard: shown in a fight)
function R.battleParts()
	local out = { Parts = {}, TopCard = nil }
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = pg and pg:FindFirstChild("NimbusBattle")
	local root = gui and gui:FindFirstChild("Root")
	if not root or not R.shownRect(root) then
		return out
	end
	for _, child in ipairs(root:GetChildren()) do
		local r = R.shownRect(child)
		if r then
			local parts = nil
			if child.Name == "Enemies" then
				-- (keys look r3) the enemy list by its rows and its "+n more" tag: under the reserve the list keeps for the chip
				-- (BattleController.ReserveUnderList) the tag goes to the left end and the chip hangs under the right one
				parts = {}
				for _, row in ipairs(child:GetChildren()) do
					local rr = R.shownRect(row)
					if rr then
						-- (keys look r4) how far its ink reaches past the box: a row's target bracket, the "+n more" tag's frame
						rr.reach = (row.Name == "More") and 2 or K.CHIP_REACH
						parts[#parts + 1] = rr
					end
				end
			end
			if parts and #parts > 0 then
				for _, rr in ipairs(parts) do
					out.Parts[#out.Parts + 1] = rr
				end
			else
				out.Parts[#out.Parts + 1] = r
			end
			if child.Name == "TopCard" then
				out.TopCard = r
			elseif child.Name == "Enemies" then
				out.Enemies = r
			end
		end
	end
	return out
end

-- the right edge of MenuController's tile column (screen px) while it shows on the left, else 0
-- (P2 fix A, look review r1: at 360 x 640 the column's right edge, 127, is past 30 % of the width, so it read as "not on
-- the left", the End card never asked the tiles to step aside and they drew over it) on the left = its LEFT edge there
-- (and its buttons' touch pads, the fold toggle's 45 px hit box reaching past the column: they lie above our gui)
function R.menuRight(w)
	local column = R.guiPart("NimbusMenu", "MenuColumn")
	local r = R.shownRect(column)
	if not (r and r.x0 < w * 0.3) then
		return 0
	end
	local right = r.x1
	for _, d in ipairs(column:GetDescendants()) do
		if d:IsA("GuiButton") then
			local b = R.shownRect(d)
			if b then
				right = math.max(right, b.x1)
			end
		end
	end
	return math.ceil(right)
end

-- (P2 fix A, look review r1) the RUN / DASH touch keys' boxes (screen px) while their gui is up, shown or held off by a
-- card (MovementController.SetMobileHidden): the End card's own hold (R.endKeys) never feeds back into its place. (hc-hud3) And a
-- fight's round keys (BattleController.KeyRects)
function R.keyRects()
	local out = {}
	for _, name in ipairs({ "DashButton", "RunButton" }) do
		local b = R.guiPart("MobileControls", name)
		if b and b:IsA("GuiObject") then
			out[#out + 1] = R.shownRect(b, S.EndKeysHid == true)
		end
	end
	local battle = H.controller("BattleController")
	if battle and type(battle.KeyRects) == "function" then
		for _, r in ipairs(battle.KeyRects()) do
			out[#out + 1] = r
		end
	end
	return out
end

-- the top (screen px) of the highest touch key that reaches into the span x0..x1, nil = none
function R.keysTop(x0, x1)
	local out = nil
	for _, r in ipairs(R.keyRects()) do
		if r.x0 < x1 and r.x1 > x0 then
			out = math.min(out or math.huge, r.y0)
		end
	end
	return out
end

-- (P2 fix A, look review r1) the RUN / DASH keys step aside while the End card has no room clear of them (a modal card's
-- hold: MovementController.SetMobileHidden "DungeonEnd")
-- (held-calls I2 cards) does the restart row meet a shown touch key of MovementController's (6 px apart)?
function H.rowOverKeys(frame)
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local mobile = pg and pg:FindFirstChild("MobileControls")
	if not (frame and frame.Parent and mobile and mobile:IsA("ScreenGui") and mobile.Enabled) then
		return false
	end
	local x0, y0 = frame.AbsolutePosition.X, frame.AbsolutePosition.Y
	local x1, y1 = x0 + frame.AbsoluteSize.X, y0 + frame.AbsoluteSize.Y
	local dy = mobile.IgnoreGuiInset and -R.inset() or 0 -- (to the End gui's area: it keeps the inset)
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

function R.endKeys(off)
	off = off == true
	if (S.EndKeysHid == true) == off then
		return
	end
	S.EndKeysHid = off
	local move = H.controller("MovementController")
	if move and type(move.SetMobileHidden) == "function" then
		H.safe("keys", move.SetMobileHidden, "DungeonEnd", off)
	end
end

-- (P2 fix A, look review r1) Roblox's stick and jump step aside while a short phone's End card takes the corner over them
-- (MenuController.SetTouchHidden "DungeonEnd", as a phone window's)
function R.endTouch(off)
	off = off == true
	if (S.EndTouchHid == true) == off then
		return
	end
	S.EndTouchHid = off
	local menu = H.controller("MenuController")
	if menu and type(menu.SetTouchHidden) == "function" then
		H.safe("touch", menu.SetTouchHidden, "DungeonEnd", off)
	end
end

-- just below the HUD's currency strips when they sit in the top-right corner under the top bar (gui-area px, the
-- same space as our cards), 0 when they are elsewhere (Roblox's top band in a battle) or unmeasured
function R.stripsBottom()
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	if not hud or hud:GetAttribute("CurrencyMode") ~= "TopRight" then
		return 0
	end
	local bottom = tonumber(hud:GetAttribute("TopRightBottom"))
	return (bottom and bottom > 0) and math.ceil(bottom + 8) or 0
end

-- landscape phones in a battle: the HUD's currency strips share Roblox's top band; the chip starts right of them
function R.pillsRight()
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	if not hud or hud:GetAttribute("CurrencyMode") ~= "TopBand" then
		return 0
	end
	local cur = hud:FindFirstChild("Currency", true)
	if not cur or not cur:IsA("GuiObject") then
		return 0
	end
	return math.floor(cur.AbsolutePosition.X + cur.AbsoluteSize.X + 0.5)
end

function R.refresh()
	if not U.RunGui then
		return
	end
	local view = R.view()
	local now = os.clock()
	H.restartTick(now) -- (held-calls I2 cards) the decline's repeats run on after the card has gone
	if view == nil and S.End == nil then
		-- nothing to show (the common case in the lobby): no layout work on the 4 Hz tick
		U.Card.Root.Visible = false
		U.Chip.Root.Visible = false
		U.End.Root.Visible = false
		R.endVitals(false)
		R.endMenu(nil)
		R.endKeys(false)
		R.endTouch(false)
		R.listReserve(0)
		return
	end
	R.place(view)
	if view == nil or S.CardMode ~= "Chip" then
		R.listReserve(0) -- (keys look r3: no chip hangs under the battle HUD's list)
	end
	local toast = S.Toast and now < S.Toast.Until and S.Toast or nil
	local chip = S.CardMode == "Chip"
	U.Card.Root.Visible = view ~= nil and not chip
	U.Chip.Root.Visible = view ~= nil and chip
	U.Card.Root:SetAttribute("View", view)
	U.Chip.Root:SetAttribute("View", view)
	-- the End card
	-- (held-calls I2 cards, CL5) a restart card holds through the wait and the window (R.endDeadline); else today's 14 s
	local deadline, capped = nil, false
	if S.End ~= nil then
		deadline, capped = R.endDeadline(now)
	end
	local endLive = S.End ~= nil and now < deadline
	if U.End.Root.Visible and S.End ~= nil and not endLive then
		S.EndHidden = S.EndSerial -- (held-calls I2 cards) a card whose time ran out stays gone: a record that dies later (an
		-- Off, a dropped note) never brings it back as today's card; only the note-back shows it again (R.onRestart). Keyed
		-- by the End's own count, not its table or its time (a replay may hand the same table, at the same clock)
		S.EndCapped = capped and S.EndSerial or nil -- (fix round 1) hidden at today's 14 s in a wait on a short phone
	end
	local endShown = endLive and S.EndSerial ~= S.EndHidden and not H.inMatch()
	U.End.Root.Visible = endShown
	R.endVitals(endShown and S.EndVitalsOff == true)
	R.endMenu(endShown and S.EndMenuLeft or nil)
	-- (held-calls I2 cards) a restart row over the touch RUN / DASH keys (a tablet keeps them beside its card): they step
	-- aside while the row shows, as a phone's End card's do (held until the row goes: hidden, they can not be measured)
	local rowKeys = S.EndRowKeys == S.EndSerial and U.EndActions ~= nil
	R.endKeys(endShown and (S.EndKeysOff == true or rowKeys))
	R.endTouch(endShown and S.EndTouchOff == true)
	if endShown then
		R.fillEnd()
		if U.EndActions == nil then
			R.endKeys(S.EndKeysOff == true)
		elseif not rowKeys and H.rowOverKeys(U.EndActions.Frame) then
			S.EndRowKeys = S.EndSerial
			R.endKeys(true)
		end
	end
	H.safe("restart note", R.restartNote, now)
	if not view then
		return
	end
	if view == "Countdown" then
		local mine = S.Lobby.Mine
		local cd, cdShort = W.countdownText(mine)
		cd = cd or ""
		local isLeader = LocalPlayer and mine.Leader == LocalPlayer.UserId
		local needReady = not isLeader and not W.myReady(mine)
		local f = math.floor(tonumber(mine.Floor) or 1)
		U.CardTitle.Text = "The Dungeon " .. G.Dot .. " Floor " .. f
		PixelIcon.Mark(U.CardTitle, "flame") -- (kit-b U7b) the torch of the countdown
		U.CardStatus.Visible = true -- (U9-7 look) R.fitCard hides lines for one pass only
		U.CardRoom.Visible = true
		U.CardRoom.Text = cd
		PixelIcon.Mark(U.CardRoom, nil, { After = true })
		U.CardWave.Visible = false
		U.CardCount.Visible = true
		SignKit.FillBlocks(U.CardCount, math.min(5, W.countdown(mine) or 0))
		U.CardStatus.Text = "Stay near the Dungeon gate"
		U.CardMembers.Visible = false
		U.CardLoot.Visible = false
		U.CardToast.Visible = false
		U.CardReady.Visible = needReady
		U.CardLeave.Visible = false
		U.ChipText.Visible = true
		U.ChipText.Text = cd
		S.ChipWords = { Full = cd, Short = cdShort } -- (C34) R.fitChip falls back to the short form on a narrow chip
		U.ChipCount.Visible = true
		SignKit.FillBlocks(U.ChipCount, math.min(5, W.countdown(mine) or 0))
		R.pips(U.ChipText, nil) -- (no room blocks before a run)
		U.ChipButton.Text = "Ready"
		CloudUI.SetStyle(U.ChipButton, "Green") -- (kit-b U9-7) READY is the chip's one green; in a run it is Leave (red)
		R.placeHit()
		U.ChipButton.Visible = needReady
		H.setIconTile(U.ChipIcon, nil)
		R.cardHeight()
		R.fitChip()
		return
	end
	local run = S.Run
	local info = H.floorInfo(tonumber(run.Floor) or 1)
	local f = tonumber(run.Floor) or 1
	local room = math.floor(tonumber(run.Room) or 1)
	local count = math.floor(tonumber(run.RoomCount) or 4)
	U.Card.SetColor(H.elementColor(run.Element or info.Element))
	U.CardTitle.Text = "Floor " .. f .. " " .. G.Dot .. " " .. tostring(run.Name or info.Name)
	PixelIcon.Mark(U.CardTitle, nil)
	U.CardStatus.Visible = true -- (U9-7 look) R.fitCard hides lines for one pass only
	U.CardRoom.Visible = true
	U.CardRoom.Text = (room >= count) and "Boss room" or ("Room " .. room .. " / " .. count)
	R.pips(U.CardRoom, room, count)
	local waves = tonumber(run.Waves)
	local wave = tonumber(run.Wave)
	U.CardWave.Visible = waves ~= nil and waves > 0 and run.State == "Fight"
	U.CardCount.Visible = false
	U.CardWave.Text = "Wave " .. tostring(wave or 1) .. " / " .. tostring(waves or 1)
	U.CardStatus.Text = R.statusText()
	U.CardToast.Visible = toast ~= nil
	if toast then
		U.CardToastText.Text = toast.Text
		local face = H.readable(toast.Color or C.Gold)
		U.CardToast.BackgroundColor3 = face
		U.CardToastText.TextColor3 = Theme.TextOn(face)
		H.setIconTile(U.CardToastIcon, toast.Icon)
		local x = toast.Icon and (K.ICON_TILE + 8) or 0
		U.CardToastText.Position = UDim2.fromOffset(x, 0)
		U.CardToastText.Size = UDim2.new(1, -x, 1, 0)
	end
	-- members (a party only)
	local members = type(run.Members) == "table" and run.Members or {}
	U.CardMembers.Visible = #members > 1
	U.CardMembers.Size = UDim2.new(1, 0, 0, math.ceil(math.min(4, #members) / 2) * 30)
	local sig = ""
	for _, m in ipairs(members) do
		sig = sig .. tostring(m.UserId) .. tostring(m.Downed) .. tostring(m.Left) .. ";"
	end
	if sig ~= S.MemberSig then
		S.MemberSig = sig
		H.clear(U.CardMembers)
		for i, m in ipairs(members) do
			if i > 4 then
				break
			end
			local mark = (not m.Left) and (m.Downed and "skull" or "check") or nil -- (kit-b U7b) PixelIcons; a member who left keeps the sign
			local color = m.Left and MUTED or (m.Downed and C.Bad or C.Good)
			-- (kit-b U9-7) a square well tag per member: the green tick up, the red skull down
			local chipF = H.frame(U.CardMembers, "Member" .. i, { BackgroundTransparency = 0, BackgroundColor3 = SIGN.Well, LayoutOrder = i })
			H.edge(chipF, SIGN.WellEdge, 2)
			chipF:SetAttribute("Downed", m.Downed == true)
			chipF:SetAttribute("Left", m.Left == true)
			-- (merge kitb-look1) 4 px in, to the tag's right end (was 6 / -8): the mark keeps a whole 6 screen px from the name
			local chipText = H.text(chipF, "Text", (m.Left and (G.Gone .. " ") or "") .. tostring(m.Name or "?"), "Body", 18, color, { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -4, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
			if mark then
				PixelIcon.Lead(chipText, mark)
			end
		end
	end
	local t = S.Totals
	U.CardLoot.Visible = (t.Cash + t.Tokens + t.Xp + (t.Gems or 0)) > 0
	U.CardLoot.Text = R.lootText()
	U.CardReady.Visible = false
	U.CardLeave.Visible = run.State ~= "Ending"
	local armed = now <= S.LeaveArmed
	U.CardLeave.Text = armed and "Sure? Tap again" or "Leave"
	-- the phone chip: room / wave or the toast or the status
	S.ChipWords = nil -- (C34) only the countdown has a long / short pair
	U.ChipText.Text = toast and (toast.Short or toast.Text) or R.chipText(room, count)
	-- (kit-b U9-7) the loot flash takes the whole chip for its few seconds (beside LEAVE it ran past a portrait phone's chip);
	-- (U9-7 review) a chip that is its LEAVE alone (a fight: R.placeChip) keeps LEAVE and shows no text
	U.ChipText.Visible = not S.ChipCompact
	U.ChipButton.Visible = run.State ~= "Ending" and (toast == nil or S.ChipCompact == true)
	H.setIconTile(U.ChipIcon, (toast and not S.ChipCompact) and toast.Icon or nil)
	U.ChipCount.Visible = false
	-- (U9-7 look) the run's room blocks after the chip's words (not on a toast, not on a chip that is its LEAVE alone)
	R.pips(U.ChipText, (toast == nil and not S.ChipCompact) and room or nil, count)
	-- (review C, C21) a loot flash's level ups after its words (R.ups)
	R.ups(U.ChipText, (toast ~= nil and not S.ChipCompact) and toast.Ups or nil)
	R.cardHeight()
	R.fitChip()
	R.fitCard()
	-- (bug batch 2 #14: the chip's button is LEAVE in the alcove too; chests open only at the chest)
	U.ChipButton.Text = armed and "Sure?" or "Leave"
	CloudUI.SetStyle(U.ChipButton, "Red")
	R.placeHit()
end

-- team balance (spec 2026-10-31 s.7): a lost floor (Wipe / Timeout, End.Pets from the server): the loss screen in place of the
-- End card and of the battle HUD's KNOCKED OUT card. Fight again only for a solo run. -> true when it took over
function R.showLoss(e)
	local LS = H.lossScreen()
	if not LS or (e.Reason ~= "Wipe" and e.Reason ~= "Timeout") or type(e.Pets) ~= "table" or #e.Pets == 0 then
		return false
	end
	local f = math.floor(tonumber(e.Floor) or 1)
	local name = tostring(e.Name or H.floorInfo(f).Name)
	local room = tostring(e.Room or 1)
	local timeout = e.Reason == "Timeout"
	local t = type(e.Totals) == "table" and e.Totals or S.Totals
	local lines = {
		{ "+$" .. H.commas(t.Cash) .. " Cash", C.Good },
		{ "+" .. H.commas(t.Tokens) .. " Tokens", C.Token },
		{ "+" .. H.commas(t.Xp) .. " Pet XP", C.Blue },
	}
	if (tonumber(t.Gems) or 0) > 0 then
		lines[#lines + 1] = { "+" .. H.commas(t.Gems) .. " Gems", C.Gem }
	end
	local okS, shown = pcall(LS.Show, {
		Mode = "Dungeon",
		Title = timeout and "TIME IS UP" or "KNOCKED OUT",
		Color = C.Accent,
		Sub = timeout and ("Floor " .. f .. ", the " .. name .. ": time ran out in room " .. room) or ("Floor " .. f .. ": the " .. name .. " got you in room " .. room),
		Pets = e.Pets,
		Lines = lines,
		Start = f,
		OnFightAgain = e.Solo == true and function()
			H.request("Solo", f)
		end or nil,
	})
	if not okS or shown ~= true then
		H.warnOnce("loss screen", shown)
		return false
	end
	local inst = script.Parent:FindFirstChild("BattleController")
	local okB, battle = pcall(function()
		return inst and require(inst)
	end)
	if okB and type(battle) == "table" and type(battle.HideResult) == "function" then
		H.safe("result card", battle.HideResult)
	end
	return true
end

-- (U9-7 look) a text's size in a label's font: DungeonController.Metrics.MEASURE, else Theme.MeasureLabel (TextService);
-- width: the wrap width (nil: one line). -> Vector2 or nil
function R.measure(label, text, width)
	local hook = DungeonController.Metrics.MEASURE
	local ok, size = pcall(function()
		if hook then
			return hook(label, text, width)
		end
		return Theme.MeasureLabel(label, text, label.TextSize, width)
	end)
	return (ok and typeof(size) == "Vector2") and size or nil
end

-- (Pitch 2 item 02 B, look review round 1) the End card's model in the result template's shape (BattleController
-- Hud.ResultModel): the head (a cleared floor green "FLOOR 3 CLEARED!", else violet "RUN OVER"), the mode - reason line, the
-- stat rows (the floor, the rooms cleared, a new best), the totals as reward chips (what is above 0; nothing at all: a muted
-- note), the first clear and the unlock as notes (FirstClear / Unlocked)
function R.endModel(e)
	local cleared = e.Cleared == true
	local f = math.floor(tonumber(e.Floor) or 1)
	local name = tostring(e.Name or H.floorInfo(f).Name)
	local reason = tostring(e.Reason or "")
	local room = math.max(1, math.floor(tonumber(e.Room) or 1))
	local M = { stats = {}, chips = {}, notes = {} }
	if cleared then
		M.title, M.color, M.icon = "FLOOR " .. f .. " CLEARED!", SIGN.Grass, "trophy"
	else
		M.title, M.color, M.icon = "RUN OVER", SIGN.Violet, "castle"
	end
	local why
	if cleared then
		why = "you beat the " .. name
	elseif reason == "Timeout" then
		why = "time ran out in room " .. room
	elseif reason == "Wipe" then
		why = "the " .. name .. " got you in room " .. room
	elseif reason == "Quit" or reason == "Left" then
		why = "you left: your loot is kept"
	elseif reason == "Shutdown" then
		why = "the server is restarting: your loot is kept"
	else
		why = "the run ended: your loot is kept"
	end
	M.sub = "Dungeon - " .. why
	local count = math.floor(tonumber(e.RoomCount) or tonumber(S.EndRooms) or 0)
	local done = cleared and room or (room - 1)
	if count > 0 then
		done = math.min(done, count)
	end
	-- (playtest 2026-11-28 C9 review) the green tick (a row's 5th field, Hud.BuildResult) only on what the player achieved,
	-- as on the battle's cards: the floor and its rooms on a cleared floor, a new best always (a wipe read "Floor 5 [tick] /
	-- Rooms 2 / 4 [tick]")
	M.stats[#M.stats + 1] = { "Floor", "castle", "Floor", tostring(f), cleared }
	M.stats[#M.stats + 1] = { "Rooms", "key", "Rooms", (count > 0) and (done .. " / " .. count) or tostring(done), cleared }
	if e.NewBest then
		local best = (type(e.NewBest) == "number") and math.floor(e.NewBest) or f
		M.stats[#M.stats + 1] = { "Best", "star", "New best", tostring(best), true }
	end
	local t = type(e.Totals) == "table" and e.Totals or S.Totals
	local function chip(key, icon, number, word)
		M.chips[#M.chips + 1] = { key, icon, number, word }
	end
	local tokens, cash, xp, gems = tonumber(t.Tokens) or 0, tonumber(t.Cash) or 0, tonumber(t.Xp) or 0, tonumber(t.Gems) or 0
	if tokens > 0 then
		chip("Tokens", Config.Icons.Tokens, "+" .. Theme.Short(tokens), "Tokens")
	end
	if cash > 0 then
		chip("Cash", Config.Icons.Cash, "+$" .. Theme.Short(cash), "Cash")
	end
	if xp > 0 then
		chip("Xp", "up", "+" .. Theme.Short(xp), "Pet XP")
	end
	if gems > 0 then
		chip("Gems", "gem", "+" .. Theme.Short(gems), "Gems")
	end
	if #M.chips == 0 then
		M.notes[#M.notes + 1] = { "No loot this run", true }
	end
	local first = type(e.FirstClear) == "table" and e.FirstClear or nil
	if first then
		M.notes[#M.notes + 1] = { "First clear! +" .. H.commas(first.Tokens or 0) .. " tokens  +" .. H.commas(first.Gems or 0) .. " gems", false, "FirstClear", "star" }
	end
	if tonumber(e.Unlocked) then
		M.notes[#M.notes + 1] = { "Floor " .. math.floor(e.Unlocked) .. " unlocked!", false, "Unlocked", Config.Icons.Dungeon or "key" }
	end
	-- (held calls C21) the run's level ups (a dungeon room sends no level-up toast): the battle cards' "Level ups:" row
	local BC = H.controller("BattleController")
	local ups = BC and type(BC.LevelUpsNote) == "function" and BC.LevelUpsNote(e.Ups) or nil
	if ups then
		M.notes[#M.notes + 1] = ups
	end
	return M
end

-- the End card's body: the template (BattleController.ResultTemplate) at the card's width, built again only when the width,
-- the reason line's drop (S.EndCompact), the scale or a value changes (the End card refreshes 4 times a second); OK's lip
-- counts down the K.END_SECONDS. The card is exactly as tall as what it shows
function R.fillEnd()
	local e = S.End
	local BC = H.controller("BattleController")
	if not (BC and type(BC.ResultTemplate) == "function") then
		H.warnOnce("result template", "BattleController.ResultTemplate missing")
		return
	end
	local M = R.endModel(e)
	local width = U.End.Root.Size.X.Offset
	local vp = H.viewport()
	local phone = H.isPhone()
	local landscape = phone and vp.X > vp.Y
	local parts = { width, tostring(S.EndCompact), M.title, M.sub, U.EndScale.Scale }
	for _, list in ipairs({ M.stats, M.chips, M.notes }) do
		for _, item in ipairs(list) do
			parts[#parts + 1] = tostring(item[1]) .. "/" .. tostring(item[3]) .. "/" .. tostring(item[4])
		end
	end
	-- (held-calls I2 cards) the restart row in OK's place: its set of planks and words (a lock, the timer and the note's count
	-- are painted in place, R.paintRow)
	local now = os.clock()
	local rec = R.endRecord(now)
	local kind = rec and R.restartKind(rec, now) or nil
	local actions = rec and R.restartItems(rec, kind) or nil
	if actions then
		parts[#parts + 1] = actions.Key
	end
	local sig = table.concat(parts, "|")
	if U.EndSig ~= sig or not U.EndBuilt then
		local inner = width - 20
		local okB, built = pcall(BC.ResultTemplate, U.End.Body, M, {
			W = width,
			F = U.EndScale.Scale,
			Compact = phone,
			Landscape = landscape,
			Cols = (landscape and inner >= K.END_TWO_COL - 20) and 2 or 1,
			NoReason = S.EndCompact == true,
			ReadyKey = "DungeonEnd", -- (held calls C21: the ready pets this card does not name whole)
			OnOk = function()
				S.End = nil
				R.refresh()
			end,
			Actions = actions,
		})
		if not okB or type(built) ~= "table" then
			H.warnOnce("result template", built)
			return
		end
		U.EndSig = sig
		U.EndBuilt = built
		S.EndBuiltSig = tostring(landscape) .. "/" .. tostring(width) -- (R.placeEndLandscape: which card its heights are)
		U.EndTimer = built.Actions or { segs = built.Segs, count = 5, lit = -1 }
		U.EndActions = built.Actions
		if not S.EndCompact then
			S.EndReasonRow = built.ReasonRow
		end
	end
	U.EndOk = U.EndBuilt.Ok
	S.EndBuiltAt = S.EndAt -- (R.placeEndLandscape: the card now holds this End's model, built now or unchanged)
	U.End.Root:SetAttribute("RestartRow", kind or "none")
	U.End.Root:SetAttribute("FitRung", U.EndActions and U.EndActions.Rung or nil)
	if U.EndActions then
		R.paintRow(BC, rec, kind, now)
	elseif type(BC.PaintResultTimer) == "function" then
		BC.PaintResultTimer(U.EndTimer, 1 - (os.clock() - S.EndAt) / K.END_SECONDS)
	end
	U.End.Root.Size = UDim2.fromOffset(width, U.EndBuilt.H + K.CARD_LIP)
end

----------------------------------------------------------------------
-- (held-calls I2 cards) the restart row on the End card (PLAN_hc-cards_I2cards.md 3.2, the lane note's CL1 to CL12):
-- DungeonState "Restart" (Open / Go / Off) is stored by run id; an End whose run has a stored Open draws the role's row in
-- OK's place from its first frame: the leader / solo [Leave][Again][Next floor] (locked until the For, at For - 0.5 s and
-- 1.5 s after a tap), the leader's wait [Leave][Waiting for your party], a member [Leave][The leader picks what's next],
-- after a Go [Leave][Floor N starts in N] (solo too; In = 0: the planks stay locked). Leave closes the card and sends the
-- decline (every 0.5 s until the Off, 4 at most); a member acks the Go once, only when the note is on screen within 0.7 s
-- (CL3: this card, no window over it, not in an obby match), and declines when the note leaves the screen before the start.
-- The client trusts nothing: a malformed message is ignored whole, a Restart for an id it does not hold changes nothing,
-- and every tap is the server's to take or refuse. No toast of its own (the server's reason is the one toast)
----------------------------------------------------------------------
function H.restartPayload(p)
	if type(p) ~= "table" or type(p.Id) ~= "string" or #p.Id < 1 or #p.Id > 40 then
		return nil
	end
	local function int(v, lo, hi)
		return type(v) == "number" and v == v and v == math.floor(v) and v >= lo and v <= hi
	end
	local n = (p.Open == true and 1 or 0) + (p.Go == true and 1 or 0) + (p.Off == true and 1 or 0)
	if n ~= 1 then
		return nil
	end
	if p.Open == true then
		if (p.Role ~= "Solo" and p.Role ~= "Leader" and p.Role ~= "Member") or not int(p.Floor, 1, K.FLOORS) then
			return nil
		end
		if p.Next ~= nil and not (int(p.Next, 1, K.FLOORS) and p.Next == p.Floor + 1) then
			return nil
		end
		if p.For ~= nil and not (type(p.For) == "number" and p.For == p.For and p.For > 0 and p.For <= 60) then
			return nil
		end
	elseif p.Go == true and not (int(p.Floor, 1, K.FLOORS) and int(p.In, 0, 10)) then
		return nil
	end
	return p
end

function R.onRestart(payload)
	local p = H.restartPayload(payload)
	if not p then
		return -- (roblox-security) ignored whole, silently: no error, no state change
	end
	local now = os.clock()
	for id, old in pairs(S.Restarts) do
		if id ~= S.EndRunId and id ~= p.Id and id ~= (S.Run and S.Run.RunId) and now - (old.BornAt or now) > K.RESTART_KEEP then
			S.Restarts[id] = nil
		end
	end
	local rec = S.Restarts[p.Id]
	if p.Open == true then
		if rec and p.For == nil and (rec.Off or rec.EndAt) then
			-- a birth Open (no For: the party is still inside) for an id that already had its End or its Off: an
			-- earlier run's record under the same id (a server's run count starts again), never this run's
			S.Restarts[p.Id], rec = nil, nil
		end
		if rec and rec.Off then
			return
		end
		if not rec then
			rec = { Id = p.Id, BornAt = now, Sends = 0 }
			S.Restarts[p.Id] = rec
		end
		rec.Role, rec.Floor, rec.Next = p.Role, p.Floor, p.Next
		if p.For and not rec.ForAt then
			rec.ForAt, rec.For = now, p.For
			-- (fix round 1) a card a short phone hid at today's 14 s while the party was still inside
			-- (R.endDeadline: it had taken the stick, the jump and RUN / DASH) comes back at the For for the owner's window (the
			-- leader's planks, a member's line), as a member's note comes back at the Go
			if rec.End and S.End == rec.End and S.EndRunId == p.Id and S.EndCapped == S.EndSerial
				and S.EndHidden == S.EndSerial and not H.runAttr() and not H.inMatch() then
				S.EndHidden, S.EndCapped = nil, nil
			end
		end
	elseif not rec then
		return -- (CL1) not a record of this client's
	elseif p.Off == true then
		rec.Off = true
		if not rec.End then
			S.Restarts[p.Id] = nil -- (CL2) the record died before this player's End: the End is today's card
		end
	elseif p.Go == true then
		if rec.Off or rec.Declined or rec.Go then
			return
		end
		rec.Go = { Floor = p.Floor, In = p.In, At = now }
		local shown = S.End ~= nil and S.EndRunId == p.Id and U.End and U.End.Root.Visible
		if not shown then
			-- (CL4, owner Q2) the note comes back on its own: not while the player is in a run or an obby match
			if rec.End and not H.runAttr() and not H.inMatch() then
				S.End, S.EndAt, S.EndRunId, S.EndCompact, S.EndHidden = rec.End, rec.EndAt, p.Id, false, nil
			else
				rec.NoteDead = true
			end
		end
	end
	R.refresh()
end

-- the End card's live record (its run's, the row still owed), else nil: today's card
function R.endRecord(now)
	local rec = S.End and S.EndRunId and S.Restarts[S.EndRunId] or nil
	if not rec or rec.End ~= S.End or rec.Off or rec.Declined or rec.NoteDead or not rec.Role then
		return nil
	end
	if not rec.ForAt and not rec.Go and now - (rec.EndAt or now) >= K.RESTART_WAIT_MAX then
		return nil -- (D-C13) a For that never came: today's rule
	end
	return rec
end

-- when the End card hides by itself: today's 14 s; a restart card: the wait (50 s at most), the window from the For, and
-- after a Go its start plus 3 s (CL5)
function R.endDeadline(now)
	local rec = R.endRecord(now)
	if not rec then
		return S.EndAt + K.END_SECONDS
	end
	local d = rec.ForAt and (rec.ForAt + rec.For) or (S.EndAt + K.RESTART_WAIT_MAX)
	-- (fix round 1) a card that takes a short phone's controls (the stick and the jump, RUN / DASH: R.endTouch, R.endKeys)
	-- holds through the wait no longer than today's 14 s: the planks come back at the For, a member's note at the Go
	-- (R.onRestart); -> the deadline, and whether this cap set it
	if not rec.ForAt and not rec.Go and (S.EndTouchOff == true or S.EndKeysOff == true) then
		return S.EndAt + K.END_SECONDS, true
	end
	if rec.Go then
		d = math.max(d, rec.Go.At + rec.Go.In + K.RESTART_HOLD)
	end
	return d, false
end

-- the row's state: "note" (a Go with a count), "member", "wait" (the leader before the For), "planks", "locked"
function R.restartKind(rec, now)
	if rec.Go then
		return rec.Go.In >= 1 and "note" or "locked"
	end
	if rec.Role == "Member" then
		return "member"
	end
	if not rec.ForAt then
		return rec.Role == "Leader" and "wait" or "locked"
	end
	if now >= rec.ForAt + rec.For - K.RESTART_LOCK or (rec.TapAt and now - rec.TapAt < K.RESTART_UNLOCK) then
		return "locked"
	end
	return "planks"
end

-- the note's words: "Floor N starts in N", never 0 (D-C7)
function R.noteWords(rec, now)
	local left = math.max(1, math.ceil(rec.Go.In - (now - rec.Go.At) - 1e-6))
	return "Floor " .. rec.Go.Floor .. " starts in " .. left, "Starts in " .. left
end

-- the row's items for BattleController.ResultTemplate's opts.Actions (Key: what a rebuild follows)
function R.restartItems(rec, kind)
	local leave = { Name = "EndLeaveButton", Text = "Leave", Kind = "stone", Fixed = true, OnPress = function()
		R.restartLeave(rec)
	end }
	if kind == "note" then
		local full, short = R.noteWords(rec, os.clock())
		return { Key = "N" .. rec.Id .. "/" .. rec.Go.Floor, Timer = false, Items = { leave, { Name = "EndLine", Line = true, Text = full, Short = short } } }
	end
	if kind == "member" then
		return { Key = "M" .. rec.Id, Timer = true, Items = { leave, { Name = "EndLine", Line = true, Muted = true, Text = "The leader picks what's next", Short = "Leader picks next" } } }
	end
	if kind == "wait" then
		return { Key = "W" .. rec.Id, Timer = true, Items = { leave, { Name = "EndWaitBlock", Kind = "locked", Text = "Waiting for your party", Short = "Waiting for party" } } }
	end
	local nextF = rec.Next
	local items = { leave, { Name = "EndAgainButton", Text = "Again", Kind = nextF and "stone" or "green", Fixed = nextF ~= nil, OnPress = function()
		R.restartTap(rec, "Again")
	end } }
	if nextF then
		items[3] = { Name = "EndNextButton", Text = "Next floor", Kind = "green", OnPress = function()
			R.restartTap(rec, "Next")
		end }
	end
	return { Key = "P" .. rec.Id .. "/" .. tostring(nextF), Timer = true, Items = items }
end

-- the row's paint in place: the locks, the note's count, the timer (full in the wait, then the window from the For)
function R.paintRow(BC, rec, kind, now)
	local locked = {}
	if kind == "locked" then
		locked.EndAgainButton, locked.EndNextButton = true, true
	end
	locked.EndWaitBlock = true
	local line = nil
	if kind == "note" and U.EndActions.Lines.EndLine then
		local full, short = R.noteWords(rec, now)
		line = { EndLine = (U.EndActions.Rung >= 3) and short or full }
	end
	if type(BC.PaintResultActions) == "function" then
		BC.PaintResultActions(U.EndActions, { Locked = locked, Line = line })
	end
	if U.EndActions.Timer and type(BC.PaintResultTimer) == "function" then
		BC.PaintResultTimer(U.EndActions, rec.ForAt and (1 - (now - rec.ForAt) / rec.For) or 1)
	end
end

-- the leader's or solo player's tap: sent once, the planks locked until the Go or 1.5 s (CL7)
function R.restartTap(rec, action)
	local now = os.clock()
	if R.endRecord(now) ~= rec or R.restartKind(rec, now) ~= "planks" then
		return
	end
	rec.TapAt = now
	H.request(action, rec.Id)
	R.refresh()
end

-- one decline (CL6): "Stay", false, id; repeated by H.restartTick until the Off, RESTART_SENDS in all
function H.restartSend(rec)
	if rec.Off or (rec.Sends or 0) >= K.RESTART_SENDS then
		return
	end
	rec.Sends = (rec.Sends or 0) + 1
	rec.NextSendAt = os.clock() + K.RESTART_REPEAT
	H.request("Stay", false, rec.Id)
end

-- Leave (D-C5): the decline at once, the card closes; for the leader it is the cancel (CL8)
function R.restartDecline(rec)
	if rec.Declined then
		return
	end
	rec.Declined = true
	H.restartSend(rec)
	if S.EndRunId == rec.Id then
		S.End = nil
	end
end

function R.restartLeave(rec)
	R.restartDecline(rec)
	R.refresh()
end

-- the decline's repeats (also after the card has gone)
function H.restartTick(now)
	for _, rec in pairs(S.Restarts) do
		if rec.Declined and not rec.Off and (rec.Sends or 0) < K.RESTART_SENDS and now >= (rec.NextSendAt or 0) then
			H.restartSend(rec)
		end
	end
end

-- (CL3) the note is on screen: the End card drawn, its gui on, no CL3 window over it, not in an obby match
function H.onScreen()
	if not (U.End and U.End.Root.Visible and U.RunGui and U.RunGui.Enabled) or H.inMatch() or S.Open then
		return false
	end
	local menu = H.controller("MenuController")
	local okMenu, menuOpen = pcall(function()
		return menu and type(menu.IsOpen) == "function" and menu.IsOpen()
	end)
	if okMenu and menuOpen then
		return false
	end
	for _, name in ipairs(K.RESTART_WINDOWS) do
		local m = H.controller(name)
		local okOpen, open = pcall(function()
			return m and type(m.IsOpen) == "function" and m.IsOpen()
		end)
		if okOpen and open then
			return false
		end
	end
	return true
end

-- a member's note after a Go (CL4, CL6): the ack once, on screen within 0.7 s; not on screen by then: no note, nothing
-- sent; the note taken off the screen before the start: the decline. The leader never acks (their tap was it)
function R.restartNote(now)
	local rec = R.endRecord(now)
	if not (rec and rec.Go and rec.Role == "Member") then
		return
	end
	local on = H.onScreen()
	if not rec.Acked then
		if on and now - rec.Go.At <= K.RESTART_ACK then
			rec.Acked = true
			H.request("Stay", true, rec.Id)
		elseif now - rec.Go.At > K.RESTART_ACK then
			rec.NoteDead = true
			R.refresh()
		end
	elseif not on and now < rec.Go.At + rec.Go.In then
		R.restartDecline(rec)
		R.refresh()
	end
end

----------------------------------------------------------------------
-- The room change fade (dungeon-fixes decision 2): one black Frame in its own ScreenGui
----------------------------------------------------------------------
function R.buildFade()
	local gui = CloudUI.NewScreenGui("NimbusDungeonFade", K.FADE_ORDER)
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	U.FadeGui = gui
	U.Fade = Util.Create("Frame", {
		Name = "Fade",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Active = false,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	})
end

function R.fadeStep(v, default)
	v = tonumber(v)
	if not v or v ~= v then
		return default
	end
	return math.max(0, math.min(K.FADE_MAX_STEP, v))
end

function R.fadeTween(target, seconds)
	if S.FadeTween then
		pcall(function()
			S.FadeTween:Cancel()
		end)
		S.FadeTween = nil
	end
	if seconds <= 0 then
		U.Fade.BackgroundTransparency = target
		return
	end
	S.FadeTween = H.tween(U.Fade, seconds, { BackgroundTransparency = target }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
end

-- DungeonState "Fade" { Out, Hold, In }: to black over Out, hold (until the next room's Run payload arrived, >= Hold),
-- back over In; FADE_SAFETY clears it whatever happens
function R.fade(payload)
	if not U.Fade then
		return
	end
	local fade = {
		Token = (S.Fade and S.Fade.Token or S.FadeSeq or 0) + 1,
		Out = R.fadeStep(payload.Out, 0.45),
		Hold = R.fadeStep(payload.Hold, 0.35),
		In = R.fadeStep(payload.In, 0.45),
		Key = S.PhaseKey,
		Phase = "Out",
		HardAt = os.clock() + K.FADE_SAFETY,
	}
	-- wave 5: where the camera sits behind the character at the door (the walk-in blends back to it)
	local camera = Workspace.CurrentCamera
	local rp = H.rootPosition()
	if camera and rp and camera.CameraType ~= Enum.CameraType.Scriptable then
		fade.CamOff = camera.CFrame.Position - rp
		fade.CamRot = camera.CFrame - camera.CFrame.Position
	end
	S.FadeSeq = fade.Token
	S.Fade = fade
	U.FadeGui.Enabled = true
	U.Fade.Visible = true
	R.fadeTween(0, fade.Out)
	task.delay(fade.Out + fade.Hold, function()
		if S.Fade == fade then
			fade.Phase = "Hold"
			-- the server moved us already (a new State / Room): fade back in now, else on the next Run payload
			if S.PhaseKey ~= fade.Key or not S.Run then
				R.fadeIn()
			end
		end
	end)
	task.delay(K.FADE_SAFETY, function()
		if S.Fade == fade then
			R.clearFade()
		end
	end)
end

function R.fadeIn()
	local fade = S.Fade
	if not fade or fade.Phase == "In" then
		return
	end
	fade.Phase = "In"
	if S.Walk and S.Walk.Phase == "Hold" then
		H.safe("walk go", R.walkGo)
	end
	R.fadeTween(1, fade.In)
	task.delay(fade.In, function()
		if S.Fade == fade then
			R.clearFade()
		end
	end)
end

-- the overlay off at once (End, leaving the run, the safety timeout)
function R.clearFade()
	S.Fade = nil
	if S.Walk and S.Walk.Phase == "Hold" then
		H.safe("walk go", R.walkGo)
	end
	if S.FadeTween then
		pcall(function()
			S.FadeTween:Cancel()
		end)
		S.FadeTween = nil
	end
	if U.Fade then
		U.Fade.BackgroundTransparency = 1
		U.Fade.Visible = false
	end
	if U.FadeGui then
		U.FadeGui.Enabled = false
	end
end

-- kit-b S3 (sky audit F9): End with the fade on screen: the fade is over at once (S.Fade nil), but the black frame
-- tweens out over Config.Sky.Transitions.Screen.Lift (0.3 s) instead of vanishing in one frame. -> true when the screen
-- was black (nearly opaque) at that moment: the light may change under it unseen
function R.liftFade()
	local frame = U.Fade
	if not (S.Fade and frame and frame.Visible and frame.BackgroundTransparency < 0.99) then
		R.clearFade()
		return false
	end
	local black = frame.BackgroundTransparency <= 0.1
	local tr = type(Config.Sky) == "table" and Config.Sky.Transitions
	local lift = type(tr) == "table" and type(tr.Screen) == "table" and tonumber(tr.Screen.Lift) or 0.3
	S.Fade = nil
	if S.Walk and S.Walk.Phase == "Hold" then
		H.safe("walk go", R.walkGo)
	end
	local seq = S.FadeSeq
	R.fadeTween(1, lift)
	task.delay(lift, function()
		-- a new fade since (FadeSeq moved) keeps the overlay
		if S.Fade == nil and S.FadeSeq == seq then
			R.clearFade()
		end
	end)
	return black
end

-- the light loop's safety net (a lost task.delay never leaves the screen black)
function R.fadeTick()
	local fade = S.Fade
	if not fade then
		return
	end
	local now = os.clock()
	if now >= fade.HardAt then
		R.clearFade()
	elseif fade.Phase == "Hold" and now >= fade.HardAt - fade.In then
		R.fadeIn()
	end
end

----------------------------------------------------------------------
-- Lighting (LightingStack "Dungeon") and the door slides
----------------------------------------------------------------------
function R.lightingStack()
	if R.LS == nil then
		local module = Client:FindFirstChild("LightingStack")
		local ok, result = false, nil
		if module then
			ok, result = pcall(require, module)
		end
		R.LS = (ok and type(result) == "table") and result or false
	end
	return R.LS or nil
end

-- bug #5: each style tier has its own mood (DungeonBuilder.Styles[s].Mood, a little darker deeper in the tier); the
-- server writes it on the pocket's holder (MoodAmbient / MoodOutdoor / MoodBrightness / MoodContrast / MoodTint).
-- No holder attributes (an older server, the lobby) = the contract 5.6 preset. The mood is never darker than that
-- preset (ambient per channel, brightness): the review's phone-readability cap (DungeonBuilder.MoodFloor, server side).
local function atLeast(c, lo)
	return Color3.new(math.max(c.R, lo.R), math.max(c.G, lo.G), math.max(c.B, lo.B))
end
function R.mood(holder)
	local amb = holder and holder:GetAttribute("MoodAmbient")
	if typeof(amb) ~= "Color3" then
		return nil
	end
	local out = holder:GetAttribute("MoodOutdoor")
	local tint = holder:GetAttribute("MoodTint")
	return {
		Lighting = {
			Ambient = atLeast(amb, PRESET.Lighting.Ambient),
			OutdoorAmbient = atLeast(typeof(out) == "Color3" and out or PRESET.Lighting.OutdoorAmbient, PRESET.Lighting.OutdoorAmbient),
		},
		ColorCorrection = {
			Brightness = math.max(tonumber(holder:GetAttribute("MoodBrightness")) or PRESET.ColorCorrection.Brightness, PRESET.ColorCorrection.Brightness),
			Contrast = tonumber(holder:GetAttribute("MoodContrast")) or PRESET.ColorCorrection.Contrast,
			TintColor = typeof(tint) == "Color3" and tint or PRESET.ColorCorrection.TintColor,
		},
	}
end

function R.preset()
	local mood = R.mood(R.findPocket and R.findPocket() or nil)
	S.MoodSet = mood ~= nil
	local preset = { Lighting = mood and mood.Lighting or PRESET.Lighting, ColorCorrection = mood and mood.ColorCorrection or PRESET.ColorCorrection }
	local atmosphere = game:GetService("Lighting"):FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		-- the living sky moves the base (SkyController): the haze adds to the CURRENT sky's density without this
		-- preset (a re-push never adds twice), not to a value cached at the first run
		local LS = R.lightingStack()
		local base = nil
		if LS and type(LS.Value) == "function" then
			local ok, value = pcall(LS.Value, "Atmosphere", "Density", K.LIGHT_ID)
			base = ok and type(value) == "number" and value or nil
		end
		preset.Atmosphere = { Density = math.min(PRESET.AtmosphereMax, (base or atmosphere.Density or 0.3) + PRESET.AtmosphereAdd) }
	end
	return preset
end

-- client/SoundFx (optional: a build without it is silent)
function R.soundFx()
	if R.SF == nil then
		local module = Client:FindFirstChild("SoundFx")
		local ok, result = false, nil
		if module then
			ok, result = pcall(require, module)
		end
		R.SF = (ok and type(result) == "table") and result or false
	end
	return R.SF or nil
end

function R.sound(name)
	local SF = R.soundFx()
	if SF and type(SF.Play) == "function" then
		H.safe("sound", SF.Play, name)
	end
end

-- kit-b S3 (sky audit F9): the zone timings, Config.Sky.Transitions.Zone (In 1.5 / Late 2.5 / Out 2; was 1 s each)
local function zoneSeconds(key, default)
	local tr = type(Config.Sky) == "table" and Config.Sky.Transitions
	local zone = type(tr) == "table" and tr.Zone
	local v = type(zone) == "table" and tonumber(zone[key]) or nil
	return (v and v == v and v >= 0) and v or default
end

-- off: over Zone.Out, or over `seconds` when given (End under a black fade: 0, the change is never seen)
function R.light(on, seconds)
	if on == S.Lit then
		return
	end
	local LS = R.lightingStack()
	S.Lit = on
	local SF = R.soundFx()
	if SF and type(SF.SetLayer) == "function" then
		H.safe("music", SF.SetLayer, "Dungeon", on) -- (the dungeon's track while in the run; back to the lobby's after)
	end
	if not LS then
		return
	end
	if on then
		H.safe("light push", LS.Push, K.LIGHT_ID, R.preset(), zoneSeconds("In", 1.5))
		if not S.MoodSet then
			-- the run started before the player stood in the pocket (streaming, a slow join): re-read the style's mood
			-- every K.MOOD_RETRY s up to K.MOOD_TRIES times while the run's lighting is on, push it once it can be read,
			-- over Zone.Late (a slow re-tint while the player is already playing)
			S.MoodGen = (S.MoodGen or 0) + 1
			local gen = S.MoodGen
			task.spawn(function()
				for _ = 1, K.MOOD_TRIES or 10 do
					task.wait(K.MOOD_RETRY or 1)
					if not S.Lit or S.MoodSet or S.MoodGen ~= gen then
						return
					end
					local preset = R.preset()
					if S.MoodSet then
						H.safe("light push", LS.Push, K.LIGHT_ID, preset, zoneSeconds("Late", 2.5))
						return
					end
				end
			end)
		end
	else
		H.safe("light pop", LS.Pop, K.LIGHT_ID, tonumber(seconds) or zoneSeconds("Out", 2))
	end
end

-- bug batch 2 (#19): the camera zoom cap of a run (MovementController.SetZoomMax: K.ZOOM_RUN on, nil = the normal 40)
function R.zoom(on)
	on = on == true
	if on == S.Zoomed then
		return
	end
	S.Zoomed = on
	R.camBind(on)
	local MC = H.controller("MovementController")
	if MC and type(MC.SetZoomMax) == "function" then
		if not on then
			H.safe("zoom", MC.SetZoomMax, nil)
			return
		end
		-- the nudge: the max at 10 pulls the current zoom in at once, then the cap goes back up to 14
		H.safe("zoom", MC.SetZoomMax, K.ZOOM_NUDGE)
		task.delay(0.1, function()
			if S.Zoomed then
				H.safe("zoom", MC.SetZoomMax, K.ZOOM_RUN)
			end
		end)
	end
end

-- wave 6: the camera boxes of the pieces in my pocket (the hall, each Room_<n>'s corridor + room, the treasure: the
-- CamMin / CamMax attributes on the piece models), cached until a Run payload or a room added / removed
function R.camBoxes()
	if S.CamBoxes then
		return S.CamBoxes
	end
	local pocket = S.Pocket and S.Pocket.Parent and S.Pocket or nil
	if not pocket then
		return nil
	end
	local out = {}
	local function add(m)
		local a, b = m:GetAttribute("CamMin"), m:GetAttribute("CamMax")
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			out[#out + 1] = { Min = a, Max = b }
		end
	end
	for _, child in ipairs(pocket:GetChildren()) do
		if child:IsA("Model") then
			add(child)
			for _, piece in ipairs(child:GetChildren()) do
				if piece:IsA("Model") then
					add(piece)
				end
			end
		end
	end
	S.CamBoxes = out
	return out
end

local function camInBox(b, p)
	return p.X >= b.Min.X and p.X <= b.Max.X and p.Y >= b.Min.Y and p.Y <= b.Max.Y and p.Z >= b.Min.Z and p.Z <= b.Max.Z
end

-- one slab of camExit: the ray's t where it leaves [lo + m, hi - m] along one axis (v = the boom's component)
local function camSlab(t, v, f, lo, hi, m)
	if v > 1e-6 then
		return math.min(t, (hi - m - f) / v)
	elseif v < -1e-6 then
		return math.min(t, (lo + m - f) / v)
	end
	return t
end

-- where the ray F + boom * t (t >= 0) leaves box b shrunk by m (slab method; >= 0). Runs several times a frame, so
-- the three axes are unrolled (no per-frame table)
local function camExit(b, F, boom, m)
	local t = camSlab(math.huge, boom.X, F.X, b.Min.X, b.Max.X, m)
	t = camSlab(t, boom.Y, F.Y, b.Min.Y, b.Max.Y, m)
	t = camSlab(t, boom.Z, F.Z, b.Min.Z, b.Max.Z, m)
	return math.max(0, t)
end

-- every frame after the camera scripts: the boom cut where it leaves the boxes (same ray, so the view keeps its look)
function R.camClamp()
	local cam = Workspace.CurrentCamera
	if not cam or not S.Run or S.Walk or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local boxes = R.camBoxes()
	if not boxes or #boxes == 0 then
		return
	end
	local cf = cam.CFrame
	local F = cam.Focus.Position
	local boom = cf.Position - F
	if boom.Magnitude < 1 then
		return -- first person
	end
	local box = nil
	for _, b in ipairs(boxes) do
		if camInBox(b, F) then
			box = b
			break
		end
	end
	if not box then
		return -- a teleport frame
	end
	local t = 1
	for hop = 1, 3 do
		local inner = camExit(box, F, boom, K.CAM_MARGIN)
		if inner >= 1 then
			t = 1
			break
		end
		-- through a doorway: the ray goes on in the box it enters
		local p = F + boom * math.min(1, camExit(box, F, boom, 0) + 0.02)
		local nextBox = nil
		if hop < 3 then
			for _, b in ipairs(boxes) do
				if b ~= box and camInBox(b, p) then
					nextBox = b
					break
				end
			end
		end
		if not nextBox then
			t = inner
			break
		end
		box = nextBox
	end
	if t < 1 then
		cam.CFrame = CFrame.new(F + boom * t) * (cf - cf.Position)
	end
end

function R.camBind(on)
	if on == S.CamBound then
		return
	end
	S.CamBound = on
	S.CamBoxes = nil
	pcall(function()
		if on then
			RunService:BindToRenderStep(K.CAM_BIND, H.renderPriority(1), function()
				H.safe("camera box", R.camClamp)
			end)
		else
			RunService:UnbindFromRenderStep(K.CAM_BIND)
		end
	end)
end

-- where a pocket holder stands for R.findPocket: its hall's floor (PrimaryPart / Base), never the hall's bounding box.
-- (wave 6 Studio check: a client-dressed mesh placed before its door model's PrimaryPart replicated sat at the world
-- origin inside Entrance_1 and moved the box centre ~6400 studs away: no pocket found -> WalkSkip NoRoom on every room,
-- and no camera box clamp for the whole run)
function H.pocketAnchor(holder)
	local hall = holder:FindFirstChild("Entrance_1") or holder:FindFirstChildWhichIsA("Model")
	if not hall then
		return H.positionOf(holder)
	end
	local floorPart = (hall:IsA("Model") and hall.PrimaryPart) or hall:FindFirstChild("Base")
	if floorPart and floorPart:IsA("BasePart") then
		return floorPart.Position
	end
	return H.positionOf(hall)
end

-- the pocket (workspace.Dungeons.Dungeon_<i>) the player stands in: the nearest holder within 400 studs
function R.findPocket()
	local folder = Workspace:FindFirstChild("Dungeons")
	local pos = H.rootPosition()
	if not folder or not pos then
		return nil
	end
	local best, bestD = nil, 400
	for _, holder in ipairs(folder:GetChildren()) do
		local at = H.pocketAnchor(holder)
		if at then
			local d = (at - pos).Magnitude
			if d < bestD then
				best, bestD = holder, d
			end
		end
	end
	return best
end

function R.unwatchDoors()
	for _, conn in ipairs(S.Doors) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	S.Doors = {}
	S.Pocket = nil
	S.CamBoxes = nil
end

-- local copies of a door's bars sink into the floor (the server already switched the real bars off)
function R.slide(door)
	if typeof(door) ~= "Instance" then
		return
	end
	local n = 0
	for _, bar in ipairs(door:GetChildren()) do
		if bar.Name == "Bar" and bar:IsA("BasePart") and n < 8 then
			n = n + 1
			local ghost = Instance.new("Part")
			ghost.Name = "BarSlide"
			ghost.Anchored = true
			ghost.CanCollide = false
			ghost.CanQuery = false
			ghost.CanTouch = false
			ghost.CastShadow = false
			ghost.Size = bar.Size
			ghost.CFrame = bar.CFrame
			ghost.Color = bar.Color
			ghost.Material = bar.Material
			ghost.Parent = Workspace
			H.tween(ghost, 0.7, { CFrame = bar.CFrame * CFrame.new(0, -bar.Size.Y, 0), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.8, function()
				ghost:Destroy()
			end)
		end
	end
end

function R.watchRoom(room)
	if not room:IsA("Model") then
		return
	end
	table.insert(S.Doors, room:GetAttributeChangedSignal("DoorOpen"):Connect(function()
		if room:GetAttribute("DoorOpen") == true then
			R.slide(room:FindFirstChild("Door_Exit"))
		end
	end))
	table.insert(S.Doors, room:GetAttributeChangedSignal("EntranceOpen"):Connect(function()
		if room:GetAttribute("EntranceOpen") == true then
			R.slide(room:FindFirstChild("Door_Entrance"))
		end
	end))
end

function R.watchDoors()
	if S.Pocket and S.Pocket.Parent then
		return
	end
	R.unwatchDoors()
	local pocket = R.findPocket()
	if not pocket then
		return
	end
	S.Pocket = pocket
	for _, room in ipairs(pocket:GetChildren()) do
		R.watchRoom(room)
	end
	table.insert(S.Doors, pocket.ChildAdded:Connect(function(child)
		R.watchRoom(child)
		S.CamBoxes = nil
	end))
	table.insert(S.Doors, pocket.ChildRemoved:Connect(function()
		S.CamBoxes = nil
	end))
	S.CamBoxes = nil
end

----------------------------------------------------------------------
-- Wave 5 helpers (bugs #15 / #26)
----------------------------------------------------------------------
function H.clientModule(name)
	H.Mods = H.Mods or {}
	if H.Mods[name] == nil then
		local inst = Client:FindFirstChild(name)
		local ok, mod = false, nil
		if inst then
			ok, mod = pcall(require, inst)
		end
		H.Mods[name] = (ok and type(mod) == "table") and mod or false
	end
	return H.Mods[name] or nil
end

function H.mc()
	if H.MC == nil then
		H.MC = H.controller("MovementController") or false
	end
	return H.MC or nil
end

function H.mcCall(fn, ...)
	local mc = H.mc()
	if mc and type(mc[fn]) == "function" then
		pcall(mc[fn], ...)
	end
end

function H.lowGfx()
	local gq = H.clientModule("GraphicsQuality")
	if gq and type(gq.Effective) == "function" then
		local ok, mode = pcall(gq.Effective)
		return ok and mode == "Low"
	end
	return false
end

function H.character()
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and root:IsA("BasePart") then
		return char, hum, root
	end
	return nil
end

function H.renderPriority(extra)
	local ok, v = pcall(function()
		return Enum.RenderPriority.Camera.Value
	end)
	return (ok and v or 200) + extra
end

function H.smooth(p)
	return p * p * (3 - 2 * p)
end

function H.clamp01(v)
	return math.max(0, math.min(1, v))
end

-- a key / click / tap / button that skips a cinematic (not a mouse move, a stick, a focus change, sensors)
local SKIP_IGNORE = { MouseMovement = true, MouseWheel = true, Focus = true, TextInput = true, Gyro = true, Accelerometer = true, None = true, InputMethod = true }
local STICKS = { Thumbstick1 = true, Thumbstick2 = true }
function H.isSkipInput(input)
	if typeof(input) ~= "Instance" and type(input) ~= "table" and typeof(input) ~= "InputObject" then
		return false
	end
	local okT, t = pcall(function()
		return input.UserInputType.Name
	end)
	local okK, k = pcall(function()
		return input.KeyCode.Name
	end)
	if not okT or SKIP_IGNORE[t] then
		return false
	end
	if okK and STICKS[k] then
		return false
	end
	if okT and t:sub(1, 7) == "Gamepad" and (not okK or k == "Unknown") then
		return false
	end
	return true
end

function H.onSkipInput(input, processed)
	if not S.Walk and not S.Enter then
		return
	end
	if processed then
		return
	end
	if not H.isSkipInput(input) then
		return
	end
	if S.Walk then
		R.walkSkip()
	elseif S.Enter then
		R.enterSkip()
	end
end

----------------------------------------------------------------------
-- Wave 5 (bug #26): the room walk-in
----------------------------------------------------------------------
local SINK_KEYS = {
	Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left,
	Enum.KeyCode.Right, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.Thumbstick1,
}

-- the movement keys during the walk-in: sunk (the character walks itself); a press skips
function R.walkSink(_name, state, input)
	if state == Enum.UserInputState.Begin then
		local okK, k = pcall(function()
			return input.KeyCode.Name
		end)
		if not (okK and STICKS[k]) then
			R.walkSkip()
		end
	end
	return Enum.ContextActionResult.Sink
end

function R.walkControls(off, w)
	if off then
		local ok, controls = pcall(function()
			local ps = LocalPlayer:FindFirstChild("PlayerScripts")
			local pm = ps and ps:FindFirstChild("PlayerModule")
			if not pm then
				return nil
			end
			return require(pm):GetControls()
		end)
		if ok and type(controls) == "table" and type(controls.Disable) == "function" then
			if pcall(controls.Disable, controls) then
				w.Controls = controls
			end
		end
		w.Sunk = pcall(function()
			ContextActionService:BindActionAtPriority(K.WALK_ACTION, R.walkSink, false, Enum.ContextActionPriority.High.Value + 1, (table.unpack or unpack)(SINK_KEYS))
		end)
	else
		if w.Controls then
			pcall(w.Controls.Enable, w.Controls)
			w.Controls = nil
		end
		if w.Sunk then
			pcall(function()
				ContextActionService:UnbindAction(K.WALK_ACTION)
			end)
			w.Sunk = false
		end
	end
end

-- the camera of the walk-in at progress e (0..1): inside the room, in front of the walkers, looking back at them
function R.walkCam(w, e)
	local c = K.WALK_CAM
	local at = w.End + w.Inward * (c.Ahead + c.Pull * e) + w.Right * (c.Swing * math.sin(e * math.pi / 2) * w.Side) + Vector3.new(0, c.Up - c.Settle * e, 0)
	return CFrame.lookAt(at, w.Root.Position + Vector3.new(0, 1.2, 0))
end

-- wave 6: why a room payload played no walk-in (nil = it played): GetState().WalkSkip and the run gui's WalkSkip
-- attribute (readable in Studio's Explorer during a play test)
function R.walkSkipped(why)
	S.WalkSkip = why
	if U.RunGui then
		U.RunGui:SetAttribute("WalkSkip", why)
	end
end

-- the next room's Run payload arrived under the fade: set the shot up while the screen is still black
-- -> true, or false + why ("InMatch" | "NoCharacter" | "NoRoom" | "Inward")
function R.walkPrepare(room, key)
	if S.Walk then
		R.walkClear()
	end
	if H.inMatch() or not LocalPlayer then
		return false, "InMatch"
	end
	local char, hum, root = H.character()
	local camera = Workspace.CurrentCamera
	if not char or hum.Health <= 0 or not camera then
		return false, "NoCharacter"
	end
	local pocket = (S.Pocket and S.Pocket.Parent and S.Pocket) or R.findPocket()
	local model = pocket and pocket:FindFirstChild("Room_" .. tostring(room))
	local th = model and model:FindFirstChild("Threshold")
	if not th or not th:IsA("BasePart") then
		return false, "NoRoom"
	end
	local doorPos = H.positionOf(model:FindFirstChild("Door_Entrance")) or root.Position
	local d = th.Position - doorPos
	local inward = Vector3.new(d.X, 0, d.Z)
	if inward.Magnitude < 0.5 then
		d = th.Position - root.Position
		inward = Vector3.new(d.X, 0, d.Z)
	end
	if inward.Magnitude < 0.5 then
		return false, "Inward"
	end
	inward = inward.Unit
	local right = inward:Cross(Vector3.new(0, 1, 0))
	local fade = S.Fade
	local w = {
		Token = (S.WalkSeq or 0) + 1,
		Room = room,
		Key = key,
		Phase = "Hold",
		Th = th,
		Inward = inward,
		Right = right,
		Hum = hum,
		Root = root,
		CamOff = fade and fade.CamOff or (camera.CFrame.Position - root.Position),
		CamRot = fade and fade.CamRot or (camera.CFrame - camera.CFrame.Position),
		HardAt = os.clock() + K.FADE_SAFETY + K.WALK_SAFETY,
		T0 = os.clock(),
	}
	R.walkLane(w)
	S.WalkSeq = w.Token
	S.Walk = w
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = R.walkCam(w, 0)
	H.mcCall("SetFovOverride", K.WALK_CAM.Fov0)
	H.mcCall("SetCinematic", K.WALK_SPEED)
	R.walkControls(true, w)
	RunService:BindToRenderStep(K.WALK_BIND, H.renderPriority(2), function(dt)
		H.safe("walk step", R.walkStep, dt)
	end)
	R.refresh()
	-- the fade is already lifting (a late payload): go now
	if S.Fade == nil or S.Fade.Phase == "In" then
		R.walkGo()
	end
	return true
end

-- my lane across the doorway and the end point, from where the root stands NOW (the server's teleport into the room
-- and its Run payload are not ordered, so R.walkGo recomputes them as the fade lifts)
function R.walkLane(w)
	local th, root, right = w.Th, w.Root, w.Right
	local lane = math.max(-K.WALK_LANE, math.min(K.WALK_LANE, (root.Position - th.Position):Dot(right)))
	local base = Vector3.new(th.Position.X, root.Position.Y, th.Position.Z)
	w.Lane = lane
	w.Side = (lane >= 0) and -1 or 1 -- the swing goes to the far side of my lane: the party stays centred
	w.End = base + w.Inward * K.WALK_IN + right * lane
end

-- the fade lifts: the character walks in
function R.walkGo()
	local w = S.Walk
	if not w or w.Phase ~= "Hold" then
		return
	end
	if w.Th.Parent and w.Root.Parent then
		R.walkLane(w)
	end
	w.Phase = "Walk"
	w.T0 = os.clock()
	w.HardAt = w.T0 + K.WALK_SAFETY
	w.NextMove = w.T0 + K.WALK_REISSUE
	pcall(function()
		w.Hum:MoveTo(w.End)
	end)
end

function R.walkStep(_dt)
	local w = S.Walk
	if not w then
		pcall(function()
			RunService:UnbindFromRenderStep(K.WALK_BIND)
		end)
		return
	end
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	if now >= w.HardAt or not camera or not w.Root.Parent or not w.Hum.Parent then
		return R.walkClear()
	end
	if w.Phase == "Hold" or w.Phase == "Walk" then
		local p, e = 0, 0
		if w.Phase == "Walk" then
			p = H.clamp01((now - w.T0) / K.WALK_SECONDS)
			e = H.smooth(p)
		end
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		camera.CFrame = R.walkCam(w, e)
		local c = K.WALK_CAM
		H.mcCall("SetFovOverride", c.Fov0 + (c.Fov1 - c.Fov0) * e)
		if w.Phase == "Walk" then
			if now >= w.NextMove then
				w.NextMove = now + K.WALK_REISSUE
				pcall(function()
					w.Hum:MoveTo(w.End)
				end)
			end
			local rp = w.Root.Position
			local flat = Vector3.new(rp.X - w.End.X, 0, rp.Z - w.End.Z).Magnitude
			if flat < K.WALK_REACH or p >= 1 or (w.ReleaseBy and now >= w.ReleaseBy) then
				R.walkRelease()
			end
		end
	elseif w.Phase == "Blend" then
		local q = H.clamp01((now - w.T0) / w.Dur)
		local s = H.smooth(q)
		local target = CFrame.new(w.Root.Position + w.CamOff) * w.CamRot
		camera.CFrame = w.From:Lerp(target, s)
		H.mcCall("SetFovOverride", w.FromFov + (K.WALK_CAM.Fov1 - w.FromFov) * s)
		if q >= 1 then
			R.walkClear()
		end
	end
end

-- control comes back now; the camera blends to where it was at the door over `dur`
function R.walkRelease(dur)
	local w = S.Walk
	if not w or w.Phase == "Blend" then
		return
	end
	local camera = Workspace.CurrentCamera
	w.Phase = "Blend"
	w.T0 = os.clock()
	w.Dur = dur or K.WALK_BLEND
	w.From = camera and camera.CFrame or CFrame.new()
	w.FromFov = camera and camera.FieldOfView or K.WALK_CAM.Fov1
	w.HardAt = w.T0 + w.Dur + 1
	H.mcCall("SetCinematic", nil)
	R.walkControls(false, w)
	R.refresh()
end

-- any key / click / tap: at the Threshold at once (the server sees the crossing on its next tick)
function R.walkSkip()
	local w = S.Walk
	if not w or w.Phase == "Blend" then
		return
	end
	local char = LocalPlayer and LocalPlayer.Character
	if char and w.Root.Parent then
		local at = Vector3.new(w.End.X, w.Root.Position.Y, w.End.Z)
		pcall(function()
			char:PivotTo(CFrame.lookAt(at, at + w.Inward))
		end)
	end
	R.walkRelease(K.WALK_SKIP_BLEND)
end

-- the fight began (someone crossed the line): the walk-in hands control back within WALK_FIGHT_GRACE
function R.walkFight()
	local w = S.Walk
	if not w then
		return
	end
	if w.Phase == "Hold" then
		return R.walkClear()
	end
	if w.Phase == "Walk" then
		local by = os.clock() + K.WALK_FIGHT_GRACE
		w.ReleaseBy = math.min(w.ReleaseBy or by, by)
	end
end

-- every exit path (idempotent): the camera back to Custom, the FOV and the controls back, nothing bound
function R.walkClear()
	local w = S.Walk
	if not w then
		return
	end
	S.Walk = nil
	pcall(function()
		RunService:UnbindFromRenderStep(K.WALK_BIND)
	end)
	H.mcCall("SetFovOverride", nil)
	H.mcCall("SetCinematic", nil)
	R.walkControls(false, w)
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
	end
	R.refresh()
end

-- the light loop's safety net (a lost RenderStep never leaves the camera Scriptable)
function R.walkTick()
	local w = S.Walk
	if w and os.clock() >= w.HardAt then
		R.walkClear()
	end
	local e = S.Enter
	if e and os.clock() >= e.HardAt + 2 then
		R.enterClear()
	end
end

----------------------------------------------------------------------
-- Wave 5 (bug #15): the voxel-shatter entrance and the dungeon shoulder camera
----------------------------------------------------------------------
-- the Dungeon gate (GateId "Dungeon"; its PrimaryPart GlowCore is the vortex centre). Looked up in the known places
-- only (the Gate Court folder NimbusLobby/Gates, PortalFxController's tracked gates, Workspace's own children), never
-- with a Workspace:GetDescendants() walk (a hitch on a big plaza at the worst moment)
function R.dungeonGate()
	local g = S.Gate
	if g and g.Parent then
		return g
	end
	S.Gate = nil
	local function isGate(d)
		return typeof(d) == "Instance" and d:IsA("Model") and d:GetAttribute("GateId") == "Dungeon"
	end
	local lobby = Workspace:FindFirstChild("NimbusLobby")
	local folder = lobby and lobby:FindFirstChild("Gates")
	for _, d in ipairs(folder and folder:GetChildren() or {}) do
		if isGate(d) then
			S.Gate = d
			return d
		end
	end
	local pfx = H.controller("PortalFxController")
	if pfx and type(pfx.FindGate) == "function" then
		local ok, d = pcall(pfx.FindGate, "Dungeon")
		if ok and isGate(d) and d:IsDescendantOf(Workspace) then
			S.Gate = d
			return d
		end
	end
	for _, d in ipairs(Workspace:GetChildren()) do
		if isGate(d) then
			S.Gate = d
			return d
		end
	end
	return nil
end

function R.enterGrid(low)
	local vp = H.viewport()
	local portrait = vp.Y > vp.X
	local g = K.ENTER_GRID
	local pick = low and (portrait and g.LowPortrait or g.Low) or (portrait and g.Portrait or g.Desktop)
	return pick[1], pick[2]
end

-- the block grid (built once per grid size)
function R.buildEnter(cols, rows)
	if not U.EnterGui then
		local gui = CloudUI.NewScreenGui("NimbusDungeonEnter", K.ENTER_ORDER)
		gui.IgnoreGuiInset = true
		gui.Enabled = false
		U.EnterGui = gui
		U.EnterGrid = H.frame(gui, "Grid", { Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	end
	if U.EnterCols == cols and U.EnterRows == rows and U.EnterCells then
		return
	end
	H.clear(U.EnterGrid)
	U.EnterCells = {}
	U.EnterCols, U.EnterRows = cols, rows
	local maxD = math.sqrt((cols / 2) ^ 2 + (rows / 2) ^ 2)
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local x, y = (c + 0.5) / cols, (r + 0.5) / rows
			local f = Util.Create("Frame", {
				Name = "Cell",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(x, y),
				Size = UDim2.fromScale(0, 0),
				BorderSizePixel = 0,
				BackgroundTransparency = 0,
				ZIndex = 10,
				Parent = U.EnterGrid,
			})
			local stroke = H.stroke(f, ENTER_INK, 1, 0)
			local dx, dy = c + 0.5 - cols / 2, r + 0.5 - rows / 2
			local hash = (c * 7 + r * 13 + c * r * 3) % 17
			U.EnterCells[#U.EnterCells + 1] = {
				F = f, Stroke = stroke, X = x, Y = y, W = 1 / cols, H = 1 / rows,
				Dist = math.sqrt(dx * dx + dy * dy) / maxD,
				Hash = hash,
				Jitter = (hash % 9) / 8 * K.ENTER_JITTER,
				Rot = ((hash % 2 == 0) and 1 or -1) * (8 + hash % 12),
				Shade = (hash % 7) * 0.025 - 0.075,
			}
		end
	end
end

function R.enterColour(element)
	local base = H.elementColor(element) or C.Accent
	for _, cell in ipairs(U.EnterCells or {}) do
		local col = (cell.Shade >= 0) and Theme.Lighten(base, cell.Shade) or base:Lerp(Color3.new(0, 0, 0), -cell.Shade)
		cell.F.BackgroundColor3 = col
		cell.Stroke.Color = col:Lerp(Color3.new(0, 0, 0), 0.25)
	end
end

function R.enterResetCells()
	for _, cell in ipairs(U.EnterCells or {}) do
		cell.F.Size = UDim2.fromScale(0, 0)
		cell.F.Position = UDim2.fromScale(cell.X, cell.Y)
		cell.F.Rotation = 0
		cell.F.BackgroundTransparency = 0
		cell.S, cell.Ty = nil, nil
	end
end

local function backOut(k)
	local c1 = 1.70158
	local c3 = c1 + 1
	local m = k - 1
	return 1 + c3 * m * m * m + c1 * m * m
end

-- DungeonState "Enter": the rush + the blocks; the server teleports the party after Cover
function R.enter(payload)
	if S.Run or H.inMatch() then
		return
	end
	if S.Enter then
		R.enterClear()
	end
	local function secs(v, default)
		v = tonumber(v)
		if not v or v ~= v then
			return default
		end
		return math.max(0.1, math.min(2, v))
	end
	local low = H.lowGfx()
	local cols, rows = R.enterGrid(low)
	R.buildEnter(cols, rows)
	R.enterResetCells()
	R.enterColour(payload.Element)
	local now = os.clock()
	local e = {
		Token = (S.EnterSeq or 0) + 1,
		Phase = "Cover",
		Cover = secs(payload.Cover, 0.55),
		Reveal = secs(payload.Reveal, 0.9),
		At = now,
		HardAt = now + K.ENTER_SAFETY,
		Low = low,
		Lead = 0,
	}
	S.EnterSeq = e.Token
	local camera = Workspace.CurrentCamera
	local gate = R.dungeonGate()
	local core = gate and gate.PrimaryPart
	if camera and core and (camera.CFrame.Position - core.Position).Magnitude > K.ENTER_RUSH_MAX then
		core = nil -- the camera is far from the gate (a member who wandered off): no flight across the plaza
	end
	if camera and core then
		local cp = core.Position
		local lv = core.CFrame.LookVector
		local sign = ((camera.CFrame.Position - cp):Dot(lv) >= 0) and 1 or -1
		local target = cp + lv * sign
		e.Rush = { From = camera.CFrame, To = CFrame.lookAt(target, cp), Fov = camera.FieldOfView }
		e.Phase = "Rush"
		e.Lead = K.ENTER_LEAD
		camera.CameraType = Enum.CameraType.Scriptable
		local pfx = H.controller("PortalFxController")
		if pfx and type(pfx.Flare) == "function" then
			pcall(pfx.Flare, gate, 0.6)
		end
		local sfx = H.clientModule("SoundFx")
		if sfx and type(sfx.Play) == "function" then
			pcall(sfx.Play, "Whoosh")
		end
	end
	S.Enter = e
	U.EnterGui.Enabled = true
	RunService:BindToRenderStep(K.ENTER_BIND, H.renderPriority(3), function(dt)
		H.safe("enter step", R.enterStep, dt)
	end)
end

function R.enterStep(_dt)
	local e = S.Enter
	if not e then
		pcall(function()
			RunService:UnbindFromRenderStep(K.ENTER_BIND)
		end)
		return
	end
	local now = os.clock()
	local t = now - e.At
	if e.Phase == "Rush" or e.Phase == "Cover" then
		if now >= e.HardAt then
			return R.enterClear()
		end
		local camera = Workspace.CurrentCamera
		if e.Rush and camera then
			local p = H.clamp01(t / K.ENTER_RUSH)
			local q = p * p
			camera.CFrame = e.Rush.From:Lerp(e.Rush.To, q)
			H.mcCall("SetFovOverride", e.Rush.Fov + (K.ENTER_RUSH_FOV - e.Rush.Fov) * q)
			if p >= 1 then
				e.Phase = "Cover"
			end
		end
		local span = math.max(0, e.Cover - K.ENTER_MARGIN - e.Lead - K.ENTER_POP) -- full by Cover - ENTER_MARGIN
		for _, cell in ipairs(U.EnterCells) do
			local k = H.clamp01((t - (e.Lead + span * cell.Dist)) / K.ENTER_POP)
			local s = (k >= 1) and 1 or backOut(k)
			if s ~= cell.S then
				cell.S = s
				cell.F.Size = UDim2.new(cell.W * s, 2, cell.H * s, 2)
			end
		end
		if t >= e.Cover then
			R.enterSnapCover()
		end
	elseif e.Phase == "Hold" then
		if e.RunSeen then
			R.enterReveal()
		elseif now >= e.HardAt then
			-- no run came (refused / ended during the cover): reveal anyway
			R.enterReveal()
		end
	elseif e.Phase == "Reveal" then
		local tr = now - e.RevealAt
		local spread = math.max(0, e.Reveal - K.ENTER_HOP - K.ENTER_FALL - K.ENTER_JITTER)
		for _, cell in ipairs(U.EnterCells) do
			local tau = tr - (spread * cell.Dist + cell.Jitter)
			local y, q = 0, 0
			if tau > 0 then
				if tau < K.ENTER_HOP then
					y = -0.06 * math.sin(tau / K.ENTER_HOP * math.pi / 2)
				else
					q = H.clamp01((tau - K.ENTER_HOP) / K.ENTER_FALL)
					y = -0.06 + 1.36 * q * q
				end
			end
			if y ~= cell.Ty then
				cell.Ty = y
				cell.F.Position = UDim2.fromScale(cell.X, cell.Y + y)
				if not e.Low then
					cell.F.Rotation = cell.Rot * q
					cell.F.BackgroundTransparency = 0.35 * q
				end
			end
		end
		if tr >= e.Reveal or now >= e.HardAt then
			R.enterClear()
		end
	end
end

-- every block full; the camera back to normal under them (the teleport is about to happen / happened)
function R.enterSnapCover()
	local e = S.Enter
	if not e or (e.Phase ~= "Rush" and e.Phase ~= "Cover") then
		return
	end
	for _, cell in ipairs(U.EnterCells or {}) do
		cell.S = 1
		cell.F.Size = UDim2.new(cell.W, 2, cell.H, 2)
	end
	R.enterCamera(e)
	e.Phase = "Hold"
	if e.RunSeen then
		R.enterReveal()
	end
end

function R.enterCamera(e)
	if e.Rush and not e.CameraBack then
		e.CameraBack = true
		H.mcCall("SetFovOverride", nil)
		local camera = Workspace.CurrentCamera
		if camera and camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end

-- the run's first Run payload (the party stands in the hall): the blocks hop and fall away
function R.enterReveal()
	local e = S.Enter
	if not e or e.Phase == "Reveal" then
		return
	end
	if e.Phase == "Rush" or e.Phase == "Cover" then
		e.RunSeen = true
		return -- (the cover finishes first: the teleport is under it)
	end
	e.Phase = "Reveal"
	e.RevealAt = os.clock()
	e.HardAt = e.RevealAt + e.Reveal + 0.5
end

function R.enterSkip()
	local e = S.Enter
	if not e then
		return
	end
	if e.Phase == "Rush" or e.Phase == "Cover" then
		R.enterSnapCover()
	elseif e.Phase == "Reveal" then
		R.enterClear()
	end
end

-- every exit path (idempotent): nothing bound, the camera and the FOV back, the blocks hidden and reset
function R.enterClear()
	local e = S.Enter
	if not e then
		return
	end
	S.Enter = nil
	pcall(function()
		RunService:UnbindFromRenderStep(K.ENTER_BIND)
	end)
	R.enterCamera(e)
	if U.EnterGui then
		U.EnterGui.Enabled = false
	end
	R.enterResetCells()
end

-- the dungeon shoulder: Humanoid.CameraOffset while in a run (re-applied to a new character), zero outside
function R.shoulder()
	local _, hum = H.character()
	if S.Run and hum then
		if S.ShoulderHum ~= hum then
			S.ShoulderHum = hum
			hum.CameraOffset = K.DUNGEON_SHOULDER
		end
	elseif S.ShoulderHum then
		local old = S.ShoulderHum
		S.ShoulderHum = nil
		if old.Parent then
			old.CameraOffset = Vector3.new(0, 0, 0)
		end
	end
end

----------------------------------------------------------------------
-- Server messages
----------------------------------------------------------------------
function R.onState(kind, payload)
	if type(payload) ~= "table" then
		return
	end
	if kind == "Lobby" then
		S.Lobby = payload
		S.LobbyAt = os.clock()
		S.ReadyWant = nil -- the server's word wins (the optimistic READY is reverted or confirmed here)
		S.PartySig = nil
		if type(payload.Mine) == "table" and tonumber(payload.Mine.Floor) then
			S.Floor = math.floor(payload.Mine.Floor)
		end
		W.refresh()
		R.refresh()
	elseif kind == "Run" then
		local fresh = S.Run == nil or S.Run.RunId ~= payload.RunId
		local key = tostring(payload.State) .. ":" .. tostring(payload.Phase) .. ":" .. tostring(payload.Room)
		local newKey = key ~= S.PhaseKey
		if fresh then
			S.Totals = { Cash = 0, Tokens = 0, Xp = 0, Gems = 0 }
			S.ChestOpened = false
			S.End = nil
			S.LeaveArmed = 0
			S.MemberSig = nil
			R.unwatchDoors()
		end
		if key ~= S.PhaseKey then
			S.PhaseKey = key
			S.PhaseAt = os.clock()
		end
		S.Run = payload
		S.RunAt = os.clock()
		S.CamBoxes = nil
		-- wave 5 (bug #15): the run's first payload lifts the entrance blocks
		if fresh and S.Enter then
			R.enterReveal()
		end
		-- wave 5 (bug #26): the next room arrived under the fade: the walk-in (set up while black); another phase ends it
		local room = tonumber(payload.Room) or 0
		if S.Walk and key ~= S.Walk.Key then
			if payload.State == "Fight" and not fresh then
				R.walkFight()
			else
				R.walkClear()
			end
		end
		local threshold = payload.State == "Corridor" and payload.Phase == "Threshold" and room >= 1 and room <= 4
		if not S.Walk and S.Fade and (S.Fade.Phase == "Out" or S.Fade.Phase == "Hold") and key ~= S.Fade.Key and threshold then
			local okP, prepared, why = pcall(R.walkPrepare, room, key)
			if not okP then
				H.warnOnce("walk prepare", prepared)
			end
			R.walkSkipped(okP and not prepared and (why or "NoRoom") or (not okP and "Error") or nil)
		elseif threshold and newKey and not S.Walk then
			R.walkSkipped(S.Fade and "FadeIn" or "NoFade")
		end
		-- the next room arrived while the screen holds black: fade back in
		if S.Fade and S.Fade.Phase == "Hold" and key ~= S.Fade.Key then
			R.fadeIn()
		end
		if S.Open then
			DungeonController.Close()
		end
		R.light(true)
		R.zoom(true)
		H.safe("doors", R.watchDoors)
		H.safe("chests", R.lockChests)
		H.safe("shoulder", R.shoulder)
		R.refresh()
	elseif kind == "Enter" then
		H.safe("enter", R.enter, payload)
	elseif kind == "Restart" then
		R.onRestart(payload)
	elseif kind == "Loot" then
		S.Loot = payload
		local t = S.Totals
		t.Cash = t.Cash + (tonumber(payload.Cash) or 0)
		t.Tokens = t.Tokens + (tonumber(payload.Tokens) or 0)
		t.Xp = t.Xp + (tonumber(payload.Xp) or 0)
		local text
		if payload.Loss then
			text = "A third of the XP for trying: +" .. H.commas(payload.Xp) .. " XP"
		else
			local room = tonumber(payload.Room) or 1
			text = ((room >= 4) and "Boss beaten!" or ("Room " .. room .. " cleared!")) .. " +$" .. H.commas(payload.Cash) .. " +" .. H.commas(payload.Tokens) .. " tokens +"
				.. H.commas(payload.Xp) .. " XP"
			if (tonumber(payload.LevelUps) or 0) > 0 then
				local ups = math.floor(payload.LevelUps) -- (playtest 2026-11-28 C45: "3 level ups!", as BattleController says it)
				text = text .. " (" .. (ups == 1 and "1 level up!" or (ups .. " level ups!")) .. ")"
			end
		end
		R.toast(text, payload.Loss and C.Blue or C.Gold, nil, "+$" .. H.commas(payload.Cash) .. " +" .. H.commas(payload.Tokens) .. " tokens +" .. H.commas(payload.Xp) .. "XP",
			payload.Loss and "up" or Config.Icons.Trove) -- (U9-7 look) the room's chest; a lost room's XP
		if S.Toast and not payload.Loss then
			-- (review C, C21) the room's level ups beside the short words on a phone's chip (R.ups)
			S.Toast.Ups = math.max(0, math.floor(tonumber(payload.LevelUps) or 0))
			if S.Toast.Ups > 0 then
				R.refresh() -- (the chip placed again with the count's room, R.placeChip, before the next tick)
			end
		end
		if not payload.Loss then
			R.sound("Reward")
		end
	elseif kind == "Chest" then
		local amount = tonumber(payload.Amount) or 0
		local kindName = tostring(payload.Kind)
		if kindName == "Gems" then
			S.Totals.Gems = S.Totals.Gems + amount
		elseif kindName == "Tokens" then
			S.Totals.Tokens = S.Totals.Tokens + amount
		elseif kindName == "Cash" then
			S.Totals.Cash = S.Totals.Cash + amount
		end
		S.ChestOpened = true
		H.safe("chests", R.lockChests)
		local label = (kindName == "Cash") and ("$" .. H.commas(amount)) or (H.commas(amount) .. " " .. (kindName == "Gems" and "Gems" or "tokens"))
		local icon = (kindName == "Gems") and "gem" or ((kindName == "Cash") and Config.Icons.Cash or Config.Icons.Tokens)
		R.toast("Chest: +" .. label .. "!", (kindName == "Gems") and C.Gem or C.Gold, nil, "+" .. label, icon)
		R.sound("Reward")
	elseif kind == "Fade" then
		if S.Run then
			R.fade(payload)
		end
	elseif kind == "End" then
		S.EndRunId = S.Run and S.Run.RunId or nil -- (held-calls I2 cards, CL1: End payloads carry no RunId; S.Run goes below)
		S.EndRooms = S.Run and tonumber(S.Run.RoomCount) or S.EndRooms -- (the End card's "Rooms cleared 2 / 4")
		S.End = (not R.showLoss(payload)) and payload or nil
		S.EndAt = os.clock()
		S.EndSerial = S.EndSerial + 1
		local rec = S.EndRunId and S.Restarts[S.EndRunId] or nil
		if rec and rec.EndAt then
			S.Restarts[S.EndRunId], rec = nil, nil -- (one End per record: one that had its End is an earlier run's)
		end
		if rec then
			rec.End, rec.EndAt = S.End, S.EndAt -- (CL2: the role's row from the End's first frame; CL4: the note comes back from it)
		end
		S.EndCompact = false -- (U9-7 look) a new result shows its reason line again until it must drop it (R.place)
		S.Run = nil
		S.PhaseKey = nil
		S.LeaveArmed = 0
		S.Toast = nil
		H.safe("walk clear", R.walkClear)
		H.safe("enter clear", R.enterClear)
		-- (kit-b S3) a fade on screen lifts over 0.3 s; the light comes back under the black at once, else over Zone.Out
		local black = R.liftFade()
		R.light(false, black and 0 or nil)
		R.zoom(false)
		R.unwatchDoors()
		H.safe("shoulder", R.shoulder)
		R.refresh()
	end
end

-- a run that vanished without an End (InBattle released, the pocket left): clean up and restore the light
function R.check()
	if S.Run and not H.runAttr() and os.clock() - S.RunAt > 3 then
		S.Run = nil
		S.PhaseKey = nil
		H.safe("walk clear", R.walkClear)
		H.safe("enter clear", R.enterClear)
		H.safe("shoulder", R.shoulder)
		R.clearFade()
		R.unwatchDoors()
		R.light(false)
		R.zoom(false)
		R.refresh()
	elseif (S.Lit or S.Zoomed) and not S.Run and not H.runAttr() then
		R.light(false)
		R.zoom(false)
	end
end

----------------------------------------------------------------------
-- Init
----------------------------------------------------------------------
function H.connectOthers()
	local function hook(name, signalName)
		local mod = H.controller(name)
		local signal = mod and mod[signalName]
		if type(signal) == "table" and type(signal.Connect) == "function" then
			signal:Connect(function(windowId)
				if name == "DungeonController" or windowId == "Dungeon" then
					return
				end
				DungeonController.Close()
			end)
		end
	end
	hook("MenuController", "WindowOpened")
	hook("IndexController", "Opened")
	hook("FusionController", "Opened")
	hook("CareController", "Opened")
	hook("ArenaController", "Opened")
	hook("ObbyController", "Opened")
end

function DungeonController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	pcall(State.Init)
	U.Gui = CloudUI.NewScreenGui("NimbusDungeon", K.DISPLAY_ORDER)
	R.build()
	R.buildFade()
	R.refresh()
	U.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		H.safe("relayout", function()
			S.PartySig = nil
			W.refresh()
			R.refresh()
		end)
	end)
	State.Changed:Connect(function()
		H.safe("State.Changed", W.refresh)
	end)
	if LocalPlayer then
		LocalPlayer:GetAttributeChangedSignal(Config.Attr.InMatch):Connect(function()
			if H.inMatch() then
				DungeonController.Close()
			end
			H.safe("InMatch", R.refresh)
		end)
		LocalPlayer:GetAttributeChangedSignal((Config.Attr and Config.Attr.InBattle) or "InBattle"):Connect(function()
			-- wave 5: out of the run (released): no cinematic may stay on
			if not H.runAttr() then
				H.safe("walk clear", R.walkClear)
				H.safe("enter clear", R.enterClear)
			end
			task.delay(3.2, function()
				H.safe("InBattle", R.check)
			end)
		end)
		LocalPlayer.CharacterRemoving:Connect(function()
			H.safe("walk clear", R.walkClear) -- (death / respawn: the walk-in ends with the character)
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		H.safe("skip", H.onSkipInput, input, processed)
	end)
	UserInputService.InputBegan:Connect(function(input)
		if S.Open and input.KeyCode == Enum.KeyCode.Escape then
			DungeonController.Close()
		end
	end)
	task.spawn(function()
		local okState, stateRemote = pcall(Remotes.Get, "DungeonState")
		if okState and stateRemote then
			stateRemote.OnClientEvent:Connect(function(kind, payload)
				H.safe("DungeonState " .. tostring(kind), R.onState, kind, payload)
			end)
		end
		local okOpen, openRemote = pcall(Remotes.Get, "OpenPanel")
		if okOpen and openRemote then
			openRemote.OnClientEvent:Connect(function(panelId, args)
				if type(panelId) == "string" and panelId:lower() == "dungeon" then
					args = type(args) == "table" and args or {}
					H.safe("OpenPanel", DungeonController.Open, args.Floor)
				end
			end)
		end
	end)
	task.defer(function()
		H.safe("hooks", H.connectOthers)
	end)
	-- (held-calls I6) a new invite answer rebuilds an open party box at once (the + Invite block comes or goes)
	task.defer(function()
		H.safe("invite hook", function()
			local hud = H.controller("HudController")
			if hud and type(hud.OnInviteChanged) == "function" then
				hud.OnInviteChanged(function()
					S.PartySig = nil
					W.refresh()
				end)
			end
		end)
	end)
	-- one light loop: countdowns, phase clocks, the toasts, walk-away (4 times a second)
	local nextTick = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextTick then
			return
		end
		nextTick = now + K.TICK
		if S.Open and S.AtPortal then
			local pos, at = H.rootPosition(), H.positionOf(S.AtPortal)
			if pos and at and (Vector3.new(pos.X - at.X, 0, pos.Z - at.Z)).Magnitude > K.WALK_AWAY then
				DungeonController.Close()
				return
			end
		end
		if S.Open then
			H.safe("tick window", W.refresh)
		end
		H.safe("tick fade", R.fadeTick)
		H.safe("tick walk", R.walkTick)
		H.safe("tick shoulder", R.shoulder)
		H.safe("tick card", R.refresh)
		if S.Zoomed and not S.Run then
			H.safe("tick zoom", R.zoom, false) -- every exit path: no run, no zoom cap
		end
	end)
end

-- TESTS ONLY (smoke_bug5_dungeon client_bug5dgn_mood): the tier mood reader, the preset it never goes below, the retry;
-- Build = the run's LightingStack preset (smoke_sky client_dungeon_density_follows)
DungeonController._Mood = { Read = R.mood, Preset = PRESET, Tries = K.MOOD_TRIES, Retry = K.MOOD_RETRY, Build = R.preset }

return DungeonController
