-- BattleController (client; Phase 3 battleclient, Phase 5 rewrite of the HUD + controls): draws every pet battle the
-- server simulates and gives the local player the fighter's controls (ARCHITECTURE_V3.md "Phase 5 build contract" 4.7
-- and 3.9; the drawing / effects / unit cards / Ring cards of Phases 3-4 are kept). The server simulates, the clients
-- draw: nothing here is authoritative (Y1). Battle units are built locally (PetBuilder for pets, BossBuilder for raid
-- bosses) and animated between the server's 10 Hz snapshots (Replication rule).
--
-- API
--   BattleController.Init()                 connects BattleState, the frame loop and the input (once)
--   BattleController.Stop()                 tears everything down (tests / hot reload)
--   BattleController.HandleState(kind, payload, battleId)   what the BattleState remote does (tests / dump_gui)
--   BattleController.Command(action, arg) -> bool   sends BattleCommand: "Element", "Special", "Dash", "Target" (unitId|nil),
--                                           "Buff" (slot), "Swap" (slot), "Forfeit" ("Attack" (unitId|nil) stays valid for the server; the HUD no longer sends it),
--                                           with a local throttle and local checks (a refused press shakes its
--                                           button); false when refused here
--   BattleController.Focus(unitId)          lock an enemy (= Command("Target", unitId)); nil clears the lock
--   BattleController.Cheer() -> bool        wave 6: Cheer up! (= Command("Cheer")): Raid / Dungeon fighters only; the
--                                           button right above the vitals card (CheerUp) does the same
--   BattleController.Retreat() -> bool      evolved forms: the R button (= Command("Retreat"), or "Engage" while back): boss raid fighters only
--   BattleController.GetBattle() -> { Id, Mode, Side, Spectator, Fighter, Ended, Units, Models, Lock, Focus (= Lock),
--                                     FighterId, Lives, Hud, Layout = "Wide" | "Compact", Cooldowns = { Element, Dash,
--                                     Swap, Cheer, Retreat, Buff = { [slot] = s } } (seconds left), Cheering (the Cheer up! glow),
--                                     Retreated (my team is back), Pending = { [action] = true },
--                                     Speed = { Walk, Run }, Dungeon, Threat, Cue ("Dash" | nil), InterpDelay, TeamPlace,
--                                     Round, Best, Next, ... } | nil
--   BattleController.GetUnit(id) -> { Id, Side, Kind, Name, Hp, MaxHp, State, Meter, Model, X, Z, World, Card, Level,
--                                     Evo, Xp, XpNext, Crowned, Writes, Benched, Windup, Drawn (the drawn root position),
--                                     Pose, PoseP (the battle pose drawn: a PetPoses name | nil, its p) }
--   BattleController.DrawsRaidFloor() -> bool  a fight on the real floor is still drawn here, its end's linger included
--   BattleController.GetStats() / ResetStats() / IsHudVisible() / ScreenPick(x, y) / GetTelegraphs()   (as Phase 3;
--                                     GetStats().AttackFx = AttackFx.Stats() once the pet attack VFX are loaded)
--
-- Messages (BattleState(kind, payload, battleId), sent by BattleService)
--   "Start"    battle:Describe() + Zone + Names + Side (0 = spectator) + Spectator + T + Ring / Dungeon (= the encounter's
--              Extra { Floor, Room, Wave, Waves, Name, Boss }) + Team = { Fighter, Bench, Lives, Speed = { Walk, Run },
--              Cooldowns = { Element, Dash, Swap, Buff = { ["2"] = s, ["3"] = s } } } (seconds left; the Buff keys are
--              STRINGS on the wire). A second "Start" for the same battle (a raid spectator who joins) refreshes it.
--   "Snapshot" { BattleId, T, U = { number... } }: BattleSim:SnapshotDelta's wire form (lives + the windup bit packed in
--              the code); the older { BattleId, T, Units } form (the tools' drivers) is taken as it is.
--   "Events"   BattleSim events (Hit, Special, KO, Telegraph, Spawn, Enrage, Order, Zone, Leave, End, Element, Dash,
--              Buff, Swap, Windup, Wave, EnemiesDown, Speed; wave 6: Parry, Cheer, Engage); a rejected Order reaches only
--              its owner (the shake).
--   "End"      { BattleId, Mode, Result, Rewards, Outcome, Won, Spectator, Reason } (Rewards.Dungeon = true + Extra in
--              the dungeon: no result card for a cleared room, DungeonController shows the loot)
--   "Area"     (bug batch 6, boss raids) { BattleId, Out, Left }: Out = true: I am out of the fight area, the server takes me out of
--              the raid Left (5) s later unless I step back in (AreaWarn's banner counts it down); Out = false: back in (the banner
--              goes). Only for the drawn battle; the End and the HUD's closing take the banner away too.
--
-- Drawing (kept from Phases 3-4; the Phase 5 lines marked *)
--   * Snapshots are buffered and drawn INTERP_DELAY seconds behind the estimated server clock; events are queued with
--     their arrival time and played on that delayed clock (lunges, numbers and telegraph impacts line up).
--   * Pets hover over the floor, face their target or path, bob, flap, lunge / shoot bolts, hop on a Pounce; static
--     parts welded to the anchored root once per build (a pose is one root CFrame write); raid boss poses; telegraphs
--     that fill until the dodge deadline then flash; hit flashes, pooled world damage numbers (never screen-centre),
--     KO poofs, special VFX; a PetCard above every pet unit (Phase 4, with the fighter's lives pips *).
--   * Pet attack VFX (docs/superpowers/specs/2026-10-23-pet-attack-vfx-design.md, section "Atk"): every Hit / Special /
--     Element / KO / Buff / Swap event and the winners' cheer play client/Controllers/AttackFx FIRST; the cube Fx.* of
--     each handler is the fallback when AttackFx.Play returns false (Low budget, a missing texture, an error). They play
--     when the event ARRIVES with DueAt = the time it plays on the render clock (the INTERP_DELAY lead is the charge
--     beat; the impact lands with the damage number; a ranged pet's shot keeps AttackFx's MinTravel of flight, so when
--     the lead is short its Hit, and the victim's later Hit / KO and the End, play up to FX_LATE_MAX later: Net.Hold /
--     Net.Queue, player note 1). AttackFx's poses (PetBuilder.Animate opts.Pose + the body offset
--     PetBuilder.PoseBody x the build scale on the root write) replace the old lunge / recoil, the wind-up crouch (now
--     PetPoses' Windup held while the snapshot says Winding) and the hurt nudge for the units it drives; between attacks
--     those units breathe and glance (PetPoses IdleBattle, out of step per unit; not on Low, not while my fighter moves
--     under my input; posed every other frame like a strided pet); a KO'd pet tumbles and lies (KO_PARK_FX) before it
--     is parked (its Ko plays on arrival: only a pet drawn down and up again, or a KO no snapshot confirms within
--     KO_CONFIRM, drops it). The sim's End starts no new
--     effect and lets the live ones finish for FX_END_GRACE (1 s: the killing blow lands), then AttackFx.ClearAll (the
--     winners' Victory waits for it); a Leave ends the leavers' own effects at once (AttackFx.Cancel), every teardown
--     clears at once. Camera punch -> Me.Shake (own pets),
--     the Secret screen-edge glow / a signature's dim -> Me.ScreenFx. GraphicsQuality drives AttackFx.SetQuality.
--   * (Task 11b, the Special pre-charge, player option C; no server change) MY SPECIAL press predicts its charge at once
--     when my view says it can go (Atk.PreCharge -> AttackFx.Precharge: glow + motes, rim, inhale, Cast pose); its Special
--     event takes it over (backdated to the press, the impact still on its DueAt); a rejected Order or PRESS_WAIT (0.7 s)
--     without the event shatters it (shards, Recoil, SoundFx "Shatter"). Every other Special (bots, NPCs, allies, enemies,
--     my pet with no press) gets its charge back: its impact lands up to LATE_MAX (0.35 s) after its event, and that
--     special's own hits / Storm ticks due before the impact, the KOs they cause (Net.SpecialHold) and their units' drawn
--     HP (Units.Hold) wait for it; a caster KO'd in its own late charge falls LAST_GASP after its impact. Other hits play
--     on time; the End is not held. The inhale = SoundFx "Inhale" (Me.Inhale), its pitch rising to the release.
--   * (hc-melee-fix) A melee bite lands on its own dash's clock and nothing else's: another attack in flight at the same enemy never
--     holds it (Net.Hold: B.fxHold = shots, B.biteHold = bites, the KO and the End wait for both); the enemy's drawn HP, its shield, its
--     number and its fall come with the teeth (Units.Owe). A boss's whole body flashes faintly, twice a second at most (Fx.HitFlash).
--   * (battle-feel T3, the real server cast) a Cast event { at } starts the charge for ANY unit on its arrival (Atk.Cast ->
--     AttackFx.Precharge, B.casts); its Special (+ at) hands the charge over with its travel given back up to TRAVEL_HOLD
--     0.3 s (fxSpLate as above); my press's wait runs to the cast's end + CAST_WAIT; CastBreak / a KO / no Special by then
--     shatter it (Atk.EndCast). A Special with no Cast and no `at` (an old recording, RealCast off) plays as above.
--   * Music (client/SoundFx layers): my fight sets the "Battle" layer (Net.Music: at Start, End and Cleanup; a won
--     Champion Ring round keeps it until the next round; a dungeon room keeps the Dungeon track, its boss room plays
--     Battle); a won fight's result plays SoundFx "Reward" with the winners' cheer.
--   * The player's CHARACTER is the fighter's body (B1): my fighter (High) is drawn at the SERVER fighter position (lerp
--     0.35 per 60 Hz frame), so what looks in reach is in reach. (hc-pets1, owner word 68) My pets keep a small clear
--     distance from my body, measured from their edge (client/PetSpace, Config.Pets.Space): the fighter with nobody to
--     fight rests right of me, a little ahead (a fighting one I stand on is moved at most FightShift); my two helpers (Low)
--     hover at my sides as the camera sees me (PetSpace.View), fly to the fighter on a Buff (0.6 s) and trade places with it
--     on a Swap (0.5 s).
--     In the Dungeon every player's pets are drawn smaller (Config.Pets.Dungeon; looks only). Other players' helpers are not drawn (~1 unit per player in a 16-raid).
--   * Enemies wind up visibly: Winding plays a crouch + a brief yellow Highlight (the dash cue), their list row flashes
--     "!"; "DODGED!" (cyan) on Hit.miss; wave 6: a Parry shows "PARRY!" (gold) + a gold ring and flash on the pet (Low:
--     the callout only) and its parried Hit (miss + parry) no DODGED!; the drawn dash follows the event's dir (the
--     sidestep); buff names float above the fighter in the buff's colour; element attacks draw
--     their cone / circle / line; camera shakes x ClientSettings.Get("Shake") (Humanoid.CameraOffset, tiny, rare).
--   * Wave 6: the trainer's cheer (TrainerCheer, my avatar only: Roblox replicates it to the others): the server's
--     OnPodium attribute (Ring / PvP) loops Animate.PlayEmote("cheer"), my own Cheer event plays it once. Cheer up!
--     (CheerUp, Raid / Dungeon fighters) sits in the battle orders' slot on a PC (GetLayout().OrdersSlot); quick wins
--     (win 4): a fighter's vitals card steps aside for the whole fight (HudController.SetVitalsHidden("Battle"), back at
--     the result / leave / cleanup / turning spectator). (hc-hud2) the slot is where the vitals card stood before it went to the
--     screen's bottom edge.
--   * Wave 5 dungeon camera (bugs #15 / #26): the shake rides on the resting CameraOffset (DungeonController's dungeon
--     shoulder) and gives it back; in a dungeon every hit on my fighter shakes lightly (HIT_SHAKE_LIGHT) and an AttackFx
--     punch >= PUNCH_BIG also punches the FOV (MovementController.FovPunch, FOV_PUNCH 6 degrees x min(1, amount / 0.4));
--     the Shake setting turns off only the shakes (player ruling 2026-10-28: the FOV punch plays regardless). A cleared
--     dungeon room's floor goes after DUNGEON_LINGER 1 s; BattleController.FighterDrawn(userId) says whether a player's
--     dungeon fighter is still drawn (a lost room's KO'd models linger; the followers wait for it); my fighter's first
--     drawn spot is its follower's (PetController), and BattleController.LastDrawn(userId) -> pos, key tells
--     PetController where each player's fighter was drawn last (the followers walk back from there). A raid's or duel's
--     followers wait in the same way: BattleController.FightPets(userId, at) -> where that player's pets are still drawn.
--
-- * The battle HUD (only while the local player fights; ScreenGui "NimbusBattle", designed in 1080p px under one
--   UIScale of Theme.ScreenFactor(), kit B cards (kit-b U9-6: stone in a wood edge with a lip in the role colour, square
--   tags and bars, flat round buttons, no glow / gloss / neon; KB), fonts via Theme roles, nothing in the screen centre):
--   * Team (top left): the FIGHTER card: name (Heading 26) + "Lv 34" pill + element badge + stars; HP 320 x 22 green
--     with a red loss trail draining 0.4 s behind (TweenService; HP written only on change); ENERGY 320 x 14 blue
--     ("ENERGY 72/100", gold at 100); 3 hearts = lives. Under it the two HELPER portraits (a round PetBuilder Low
--     picture in a ViewportFrame built once, a stroke in the pet's element colour) with "Lv n", the buff cooldown
--     ring (a two-half-disc UIGradient pie, written at 10 Hz), the buff name ("HEAL", "STONE SKIN") and the SWAP chip;
--     KO greys the portrait. Tap a portrait / key 1 / 2 = its buff, hold 0.5 s = swap.
--   * Enemies (right): one 300 x 44 row per living enemy (max 8 + "+n more"): icon disc, name, element stripe, red HP
--     bar; the LOCKED row first with a gold bracket + "TARGET"; a winding enemy's icon flashes "!"; rows reorder only
--     on a KO / a spawn / a lock change.
--   * TopCard (top centre, under the Roblox bar): the mode line "CHAMPION RING - Round 8 - Best 12", "DUNGEON - Floor
--     3 - Room 2" (purple), "DUEL - vs Sam", "BOSS RAID" + the timer; the boss bar (raid boss / dungeon mini-boss) with
--     its element / ENRAGED / minions / players / wave pills; the ring's pay pills.
--   * Commands (bottom right): SPECIAL (88, the biggest), TARGET, ELEMENT, DASH (64) round buttons with cooldown rings
--     (SPECIAL = the energy, gold at 100) and key chips on desktop. Evolved forms: SPECIAL and ELEMENT show the attack's
--     name (the form's at the pet's stage): under the button on wide screens, up to 2 lines; on touch on a stone tag over
--     the lower part of the face, the glyph above it, up to 2 lines at NAME_PX (14 px, the phone floor; kit-b U9-6: was
--     11-15 px scaled), the tag wider than the face for a long word, with SPECIAL at least SPECIAL_TOUCH_PX and ELEMENT at
--     least ELEMENT_TOUCH_PX on the screen.
--   * Compact layout (touch, or a screen under 900 x 600 px): a smaller fighter card, the portraits in a column, the
--     enemy list 2 rows, the mode line under the list when the top is full; the menu column hides while fighting.
--   * The three keys (Pitch 2 item 1b, option C "Three buttons", the owner's pick 2026-11-20; every touch screen): the right
--     thumb has MOVE (the ELEMENT key: a tap = the element; its gold fill is the special's meter; a full meter turns it gold
--     with the special's name and a HOLD tag, and a hold of MOVE_HOLD fires the special), DASH and MovementController's RUN,
--     placed from Roblox's jump button alone so no state moves or hides them. No SPECIAL / TARGET key: TARGET is automatic,
--     a tap on an enemy (or its row) locks it and the LOCKED marker stands over it (Units.UpdateLock). CHEER and BACK are
--     team orders beside the helper portraits (wide) / in a row under them (tall) (CheerUp.TeamSpots). Desktop and gamepad
--     keep the four keys.
--   * LEAVE (Champion Ring and boss raids; two presses -> "Forfeit"; a raid's first press says "No reward! Tap again"), the ring's
--     next-round side card, the result card (bottom right; top right on phones) with "Lives left" and the dungeon's lines.
--   * AreaWarn (bug batch 6): a raid fighter out of the fight area sees "Back to the fight! 3" (+ "Or you leave the raid."), counting
--     3, 2, 1 on the client (it holds 1: the server decides when it ends); wide screens: centred under the top card; phones (the top band
--     is full there): over the top card, which it covers whole for those seconds.
-- * Prediction: a press starts its button's ring at once and records St.pending; the matching event within 0.6 s
--   confirms it, a rejected Order (owner-only) or the timeout puts the ring back and shakes the button. HP, numbers,
--   kills and the meter are never predicted. Late joiners get their cooldowns from Start.Team.Cooldowns.
-- * MovementController (3.9 / 4.4, dungeon fixes 5): on Start SetPetDash(fn) (Shift / B = the PET's dash: "Dash" only,
--   no character impulse, no stamina; RUN on Ctrl) and SetBattleSpeed(walk, run) (again on every Speed event); both
--   reset on End.
-- * Dungeon fixes (docs/dungeon-fixes/plan.md): enemies spawned after "Start" come in Wave / Spawn events and are
--   added there (root cause A); an enemy whose info says Arrive > 0 arrives with EvolutionFx.Arrive (the model hidden
--   until the flash, then a hop); the fighter attacks by itself (server): no attack button, no predicted swing (lunges
--   from the server's Hits); a click picks the enemy under the cursor (the screen centre while MouseLock holds the cursor
--   there), a click on nothing sends nothing; the gold arrow shows the enemy the pet attacks
--   (the lock, else its snapshot target, see-through); Dash events draw the pet's dash (mine on arrival); ELEMENT's E
--   passes to a shown ProximityPrompt; MouseLock.Hold / Release ("BattleResult", "BattleLeave") via a pcall'd require.
-- * Evolved forms (2026-11-02, docs/superpowers/specs/2026-11-01-evolved-forms-design.md): F / X / the TARGET button is
--   Switch Target in every battle. A tap fires on release under TARGET_HOLD (0.4 s) = the next enemy (Input.SwitchTarget:
--   Target(id), Tab / RT's path, nearest first; the caption flashes NEXT for NEXT_FLASH; one enemy: ONE ENEMY, nothing
--   sent); a hold of 0.4 s clears the lock (Target(nil), AUTO): the pet keeps its engaged target and picks the nearest
--   after that. A world click or a tap on an enemy is Target(pick) (holding the mouse never cycles).
--   RETREAT (the Retreat block, boss raid fighters only): R / D-pad down / the button in the Cheer up! row send Retreat or Engage; the server's Order
--   echo flips the label (B.retreated), Engage starts the dark sweep of the 10 s wait, the stroke pulses on Engage (plain on Graphics Low).
--   Its place: left of Cheer up! in its row; where that row has no room (its left is the screen edge or Roblox's stick) it stacks above
--   Cheer up!, and where the stack would cover the fighter's cards or the screen's middle (every landscape phone, a portrait phone) it sits
--   under the vitals card, from the card's left edge, clear of Roblox's stick (Retreat.Place; Retreat.how = "row" | "stack" | "under").
-- * Bug #22 (wave 5): the server's engage rule walks my pet off to fight while I stand: the shoulder offset fades with the
--   blend share (an engaged pet is drawn where the server has it) and its Engage { on = true } plays the arrival hop.
-- Keys (ContextActionService, High priority, sunk, bound ONLY while fighting and inert before UiGate.HasPlayed()):
-- F / X switch target (tap = the next enemy, hold = automatic), E / Y element (E passes while a prompt is shown), Q / RB special,
-- Tab / T / RT / LT lock, 1 / 2 (LB / D-up) buff (hold = swap), D-left / D-right swap, R / D-down retreat (bound only while fighting a boss raid);
-- the item hotbar keeps 1-4 outside battles.
--
-- Cost: one RenderStepped connection, alive only while a battle is drawn or effects play. Per frame: one root CFrame
-- write per pet + PetBuilder.Animate per visible pet (strided for far / crowded ones; a strided frame moves the
-- animated parts with the root in one BulkMoveTo), one BossBuilder.Animate, the pooled
-- effects (+ AttackFx.Update(now): AttackFx has no frame loop of its own), HUD writes only when a shown value
-- changes, the rings at 10 Hz. GetStats() reports the measured ms.
-- Plain Lua 5.1-compatible syntax only. Every font comes from a Theme role. No asset ids.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local PixelIcon = require(Shared:WaitForChild("PixelIcon")) -- (kit-b U7b) the HUD's element, action and key icons
local SignKit = require(Shared:WaitForChild("SignKit")) -- (LOOK-ui2) the HUD's block bars, the cards' nails

local Client = script.Parent.Parent

-- optional modules (a build without one still draws what it can)
local function optional(parent, name, waitSeconds)
	if not parent then
		return nil
	end
	local inst = parent:FindFirstChild(name)
	if not inst and waitSeconds then
		inst = parent:WaitForChild(name, waitSeconds)
	end
	if not inst then
		return nil
	end
	local ok, result = pcall(require, inst)
	if ok and type(result) == "table" then
		return result
	end
	warn("[BattleController] " .. name .. " failed to load: " .. tostring(result))
	return nil
end

local PetBuilder = optional(Shared, "PetBuilder", 5)
local PetCatalog = optional(Shared, "PetCatalog", 5)
local PetKeys = optional(Shared, "PetKeys")
local BattleCatalog = optional(Shared, "BattleCatalog")
local BattleSim = optional(Shared, "BattleSim") -- constants only (States / Events); the client never simulates
local BossBuilder = nil -- loaded on the first raid (lazyBoss)
-- Phase 4 (optional too): the shared pet card (every unit's card), the local profile mirror (own pets' level / XP
-- after a fight), the XP curve and the voxel kit (the champion's crown)
local Mods = {
	PetCard = optional(Client:FindFirstChild("UI") or Client:WaitForChild("UI", 10), "PetCard", 5),
	NeonKit = optional(Client:FindFirstChild("UI") or Client:WaitForChild("UI", 10), "NeonKit", 5), -- Phase 5: the HUD's kit
	Movement = nil, -- MovementController (lazy: Hud.Movement)
	UiGate = nil, -- client/UiGate (lazy: Input.GateOpen)
	Settings = nil, -- client/ClientSettings (lazy: Me.ShakeScale)
	State = optional(Client, "State", 5),
	Space = require(Client:WaitForChild("PetSpace")), -- (hc-pets1) the gap between a player and their pets, the Dungeon's pet size
	Body = require(Client:WaitForChild("PetBody")), -- (hc-melee-fix) the shape of a drawn body: its lowest point, its mouth, its skin
	Tycoon = optional(Shared, "TycoonCatalog"),
	Voxel = optional(Shared, "Voxel"),
	Mesh = nil, -- shared/MeshLibrary (lazy: Units.FxMesh); false = unavailable
	Evo = nil, -- client/Controllers/EvolutionFx (lazy: Units.EvoFx, the enemies' arrival)
	MouseLock = nil, -- client/MouseLock (lazy, optional: Me.MouseHold); false = not there (yet)
	AttackFx = nil, -- client/Controllers/AttackFx (lazy: Atk.Mod); false = unavailable (the cube Fx.* draw everything)
	FxCat = nil, -- shared/AttackFxCatalog (lazy: Atk.Look)
	Gfx = nil, -- client/GraphicsQuality (lazy: Atk.SyncQuality)
	Sound = nil, -- client/SoundFx (lazy: Me.Sound: the charge's inhale / shatter, the Battle music layer, Reward); false = unavailable
	Cheer = nil, -- wave 6: client/Controllers/TrainerCheer (lazy: Cheer.Mod); false = unavailable
	HudCtl = nil, -- wave 6: client/Controllers/HudController (lazy: CheerUp.Layout, the vitals card's rect); false = unavailable
}

local BattleController = {}
-- test hooks (smoke tests only): Gate() -> bool replaces UiGate.HasPlayed, Shake() -> bool replaces the Shake setting
BattleController.Hooks = {}

local LocalPlayer = Players.LocalPlayer
local sin, cos, sqrt, abs, floor, max, min, exp, pi = math.sin, math.cos, math.sqrt, math.abs, math.floor, math.max, math.min, math.exp, math.pi
local atan2 = math.atan2 or function(y, x)
	return math.atan(y, x)
end
local TAU = pi * 2

----------------------------------------------------------------------
-- Tuning
----------------------------------------------------------------------
local K = {
	GUI_NAME = "NimbusBattle",
	DISPLAY_ORDER = 12, -- above the HUD (10) and the hotbar (11), below windows (20) and toasts (30)
	FOLDER = "ClientBattle", -- workspace folder of the drawn battles
	INTERP_DELAY = 0.12, -- seconds behind the server clock (snapshots arrive every 0.1 s)
	INTERP_DELAY_SPECTATOR = 0.25, -- spectators get snapshots at 5 Hz (BattleService), so they draw further behind
	-- telegraph deadline: the fill completes when a RETREAT pressed now still reaches the server TELE_RUNOUT seconds
	-- before the hit (the pets need that long to run out: sim_battle "dodge", a 2.2 s telegraph escaped ~90% with a
	-- RETREAT 1.2-1.4 s after the warning); after that the shape flashes until the impact
	TELE_RUNOUT = 0.8,
	TELE_MIN_FILL = 0.5, -- seconds: the fill never gets shorter than this (a very slow connection)
	PING_DEFAULT = 0.1, -- round trip assumed when Player:GetNetworkPing is unavailable
	PING_MAX = 0.5,
	OFFSET_RATE = 0.1, -- clock offset filter
	MAX_SNAPS = 8,
	-- (hc-melee-swoop, Atk.Room) a dive whose body would take more than CALM_FILL[1] of the picture calms down, all the way at CALM_FILL[2] (a
	-- fox five studs from the camera takes a tenth: it keeps its curve); it swings away from a player within AWAY_NEAR studs, and round them
	-- (ROUND: half their width)
	WALK_DRAWN = 50, -- studs a second: my fighter is never drawn walking faster (my own steps, that it comes along with, not counted) (the server's fastest walk is under 30)
	CALM_FILL = { 0.14, 0.26 }, CALM_UP = 1.6, AWAY_NEAR = 14, ROUND = 1.8, ROUND_MAX = 1.4,
	PET_SCALE = 1.3, -- battle pets are a little bigger than followers, so they read from the stands
	HOVER = 0.55, -- studs between the floor and a pet's lowest point (hc-melee-fix: its real one, client/PetBody)
	BOB = 0.18,
	FACE_RATE = 10,
	LUNGE_TIME = 0.26,
	LUNGE_DIST = 1.5,
	RECOIL_DIST = 0.35,
	HOP_TIME = 0.4,
	HOP_HEIGHT = 2.6,
	KO_PARK = 0.3, -- seconds after a KO before the downed pet is parked (the poof covers it)
	KO_PARK_FX = 1.6, -- with AttackFx's Ko: the pet tumbles onto its side (KO_TIME) and lies a moment before it is parked
	KO_TIME = 0.9, -- PetPoses Ko (AttackFx K.KO): the tumble, then the pose holds
	KO_CONFIRM = 1.0, -- a played Ko whose pet no snapshot draws down within this long is dropped (no KO after all)
	FX_LEAD_MAX = 0.45, -- seconds an effect may start before its event plays (the render delay: the charge beat)
	-- (Task 11b, the Special pre-charge, player option C) a press predicts the charge; every other Special lands late
	PRESS_WAIT = 0.7, -- a pressed SPECIAL's predicted charge waits this long for its Special event, then shatters
	LATE_MAX = 0.35, -- a Special nobody here pressed: up to this much charge is given back, its impact (and its hits) that late
	-- (battle-feel T3, spec decision 6, Config.Battle.Feel.Special) the real server cast: a Cast event starts the charge for
	-- any unit (AttackFx.Precharge, due at its `at`); a Cast with no Special by its end + CAST_WAIT fades; the Special then
	-- hands over with its travel given back up to TRAVEL_HOLD (its hits held that late); the name callout's life
	CAST_WAIT = 0.5,
	TRAVEL_HOLD = (Config.Battle and Config.Battle.Feel and Config.Battle.Feel.Special and tonumber(Config.Battle.Feel.Special.TravelHold)) or 0.3,
	SPECIAL_CALLOUT = (Config.Battle and Config.Battle.Feel and Config.Battle.Feel.Special and Config.Battle.Feel.Special.Weighty == true
		and tonumber(Config.Battle.Feel.Special.Callout)) or 1.2,
	LAST_GASP = 0.05, -- a caster KO'd in its own late charge falls this long after the impact
	HOLD_EPS = 0.02, -- (fix round 1, I1) a late Special's hit ends its victim's hold only this close to the hold's end
	UNBENCH_SLACK = 0.25, -- (fix round 2, I2-b) a held auto-swap's incoming pet stays benched until its Swap plays; this
	--                       long past the hold it unbenches anyway (a Swap that never plays never hides a pet for good)
	INHALE_PITCH = { 0.75, 1.35 }, -- the inhale (SoundFx "Inhale") rises from / to this PlaybackSpeed under the charge
	INHALE_IN = 0.08, -- seconds the inhale fades in ...
	INHALE_OUT = 0.12, -- ... and out at the release (or when hushed)
	INHALE_OTHERS = 0.4, -- volume x for others' pets' inhales
	INHALE_MAX = 2, -- inhales at once (a crowded raid: the rest charge silently)
	-- (audio wave 2) the fight's one-shots: Hit<Element> / Crit on a landed hit, KO (4-file rotation), Dash (my pets),
	-- Parry. My own fight hears all of them; a spectator hears them at SFX_SPECTATOR volume within SFX_HEAR studs
	SFX_HEAR = 80,
	SFX_SPECTATOR = 0.5,
	SFX_BOSS_KO = 1.2, -- a boss's KO plays louder
	FX_COVER = 1.6, -- seconds after a played Special / Element during which its targets' hits are AttackFx's (Hurt pose)
	WINDUP_HOLD = 0.6, -- PetPoses Windup is held at this p while Winding (its crouch is full from p 0.5 to 0.82) ...
	WINDUP_IN = 0.25, -- ... reached in this many seconds
	IDLE_PHASE = 2.2, -- the battle idle's per-unit time offset = u.phase (0..2 pi) x this (pets breathe out of step)
	FX_END_GRACE = 1.0, -- after the sim's End: no new AttackFx effect; the live ones finish for at most this long
	FX_LATE_MAX = 0.3, -- seconds a ranged shot's Hit (and the victim's later events) may play after their time: the
	--                    shot's flight is never cut below AttackFx's MinTravel (player note 1)
	-- (battle-feel T2) a melee Hit this soon after the unit's Windup dashed it is that dash's bite (an NPC's: no new dash,
	-- no hold); a melee Hit with no Windup before it (a player's fighter) dashes now, its impact held Melee.In (fxLate)
	DASH_SEEN = 0.6,
	PRICK_LATE_MIN = 0.02, -- (Pitch 2 item 5) a Thorns prick this much after its Hit holds the Hit to it (a fighter's bite)
	-- (Pitch 2 item 5, look review r2 major 1) a Double strike's extra hit knocks its victim at this power (the approved
	-- mock's second jolt: motion_pitch.enemy_new's 1.64 hit, power 0.5), on top of the bite's own reaction
	DOUBLE_FLINCH = 0.5,
	RIPPLE_TICK_GAP = 0.75, -- (Task 10 re-review M8) a zone / burn tick's shield ripple waits this long after the unit's
	--                    last ripple: every other 0.5 s zone tick (the cube path's 50 % zone flash, made deterministic)
	-- (evolved forms) a Rally's bigger pet by stage (a look only: hit radius, range and hitboxes never hear of it)
	AURA_SCALE = { [0] = 1.12, [1] = 1.2, [2] = 1.28 },
	AURA_SNAP = 0.5, -- a Speed event ends an aura due within this: its buff has just ended on the server (a slow also moves the speed: that aura runs on)
	-- (Task 11) a signature's battle dim (Eclipse Nova, own pet): LightingStack preset DIM_ID, in over DIM_IN, out over
	-- DIM_OUT once its seconds are up, at once (DIM_CUT) when the battle is torn down
	DIM_ID = "AttackFxDim",
	DIM_IN = 0.15,
	DIM_OUT = 0.3,
	DIM_CUT = 0,
	DIM_MAX = 2.5, -- seconds a dim can be asked for (a bad hook argument never leaves the battle dark)
	BUILD_BUDGET = 0.006, -- seconds of model building per frame (the first build of a frame always runs)
	BUILD_MAX = 4,
	CROWD = 14, -- more units than this: other players' / enemy pets are drawn every other frame
	ANIM_MID = 90, -- studs from the camera: beyond this, other players' / enemy pets are drawn every 3rd frame ...
	ANIM_FAR = 160, -- ... and beyond this every 4th (a whole pet at once: root + wings, so nothing comes apart)
	MAX_FX_PARTS = 260,
	POOL_KEEP = 160,
	MAX_NUMBERS = 26,
	MAX_FLASHES = 8,
	FLASH_TIME = 0.2,
	FLASH_FILL = 0.25, -- a hit flash's FillTransparency as it starts
	-- (hc-melee-fix F10: "the whole boss is tinted white 95 % of the time, 7 flashes a second") a boss's whole body: fainter, shorter, at
	-- most one hit flash in this long; the burst and the light of each bite mark its spot
	BOSS_FLASH_GAP = 0.55,
	BOSS_FLASH_TIME = 0.12,
	BOSS_FLASH_FILL = 0.6,
	OWED_SLACK = 0.25, -- s: a hit whose handler never played stops holding the drawn HP this long after its time
	NUMBER_TIME = 0.95,
	NUMBER_RISE = 2.6,
	NUMBER_PX = 26, -- 1080p pixel size of a damage number (World text rule: >= 22)
	CRIT_PX = 32,
	LETHAL_CALLOUT = 1.2, -- seconds a "DASH!" floats over a fighter standing in a lethal telegraph (then the next one)
	CALLOUT_PX = 26,
	NUMBER_DISTANCE = 170,
	-- (Pitch 2 item 04_world_ui, the owner's pick B "Stone tags"; the raw white '20628 / 18332 / 136205' stacked into a wall)
	-- a hit pops '+20.6K' (Theme.Short) beside ONE running total per target on a stone chip (Fx.HitLook / Fx.Total)
	HIT_PX = 22, -- a plain hit's pop (World text rule: >= 22)
	HIT_CRIT_PX = 30, -- a crit's, in gold
	HIT_ELEM_PX = 24, -- an element / special hit's, in its colour (Storm violet)
	HIT_SIDE = 0.42, -- the pop's SizeOffset X: it rises beside the total's chip, not over it
	HIT_STEP = 34, -- (look review r1, M3) px between two pops of one target (Fx.Pop's stack: a crit's line and its birth pop)
	-- (look review fin0, minor) the stack rose in a column ~220 px over the total at 1920 (four pops a step apart, each
	-- rising the full NUMBER_RISE): three live pops, rising HIT_RISE of it (the steps keep them apart), cluster beside the
	-- chip as the approved mock 04 B draws them
	HIT_MAX = 3, -- live pops per target; a fourth ends the oldest (the total holds the sum)
	HIT_RISE = 0.5, -- a stacked pop's rise, a share of NUMBER_RISE
	TOTAL_PX = 24, -- the total's figure on its chip
	TOTAL_PAD = 10, -- px each side of it
	TOTAL_H = 34, -- the chip, its 3 px edge included
	TOTAL_EDGE = 3,
	TOTAL_LIP = 4,
	TOTAL_GAP = 4, -- (bug 2026-11-27) px between the unit's plate (card, EVOLVE! pill, champion tag) and the total's chip
	TOTAL_HOLD = 2.5, -- seconds without a hit before the total clears (the next hit starts a new one)
	TOTAL_DISTANCE = 150,
	MAX_TOTALS = 16,
	BAR_DISTANCE = 140,
	END_LINGER = 3.5, -- seconds the floor stays drawn after the end
	DUNGEON_LINGER = 1.0, -- wave 5 (bug #26): a cleared dungeon room's floor goes after this (= PetController.HANDOVER)
	HIT_SHAKE_LIGHT = { 0.07, 0.12 }, -- wave 5 (bug #15): every hit on my fighter in a dungeon (amount, seconds)
	FOV_PUNCH = 6, -- wave 5 (bug #15): degrees of FOV punch on a big attack in a dungeon (AttackFx punch >= PUNCH_BIG)
	FOV_PUNCH_TIME = 0.25,
	PUNCH_BIG = 0.2,
	-- (attack effects, 2026-11-01) a pet Storm's zone holds a dim disc this long after its damage ended, at this transparency: it reads as over
	ZONE_TAIL = 1.5,
	ZONE_TAIL_TRANS = 0.85, -- (no catalog only: AttackFxCatalog.TailTransparency is the number)
	LAST_DRAWN_AGE = 5, -- seconds a dungeon fighter's last drawn spot is kept for the followers' hand-over
	SPECTATOR_LINGER = 1.5,
	FIGHT_PETS = 20, -- studs: a player farther than this from their pets of an ended raid or duel gets the followers back at once (FightPets)
	RESULT_SECONDS = 12,
	CMD_GAP = 0.25, -- local throttle between two commands of a kind
	TAP_TIME = 0.35,
	TAP_MOVE = 14, -- px
	TAP_REACH = 64, -- px (1080p, scaled) around an enemy's centre on the screen
	ACTION_SWITCH = "NimbusBattleSwitch",
	ACTION_ELEMENT = "NimbusBattleElement",
	ACTION_SPECIAL = "NimbusBattleSpecial",
	ACTION_TARGET = "NimbusBattleTarget",
	ACTION_HELPER = "NimbusBattleHelper",
	ACTION_RETREAT = "NimbusBattleRetreat",
	ATTACK_GAP = 0.2, -- local throttle of an "Attack" order
	CD_SLACK = 0.15, -- a press this close to the end of a cooldown is sent (the server's clock decides)
	PENDING_TIMEOUT = 0.6, -- seconds a prediction waits for its event
	SWAP_HOLD = 0.5, -- hold a helper key / portrait this long = swap
	TARGET_HOLD = 0.4, -- hold F / X / TARGET this long = back to automatic (shorter: the tap, on release = the next enemy)
	NEXT_FLASH = 0.6, -- the TARGET caption reads NEXT / AUTO / ONE ENEMY this long
	RING_DT = 0.1, -- the rings / countdowns are written at 10 Hz
	LOSS_TIME = 0.4, -- the red HP loss trail drains this long behind a loss
	HP_BLOCKS = 10, -- (LOOK-ui2) the fighter's HP and ENERGY rows, the enemies' HP: blocks a row
	BOSS_BLOCKS = 20, -- the boss bar's
	CD_BLOCKS = 4, -- a helper's buff cooldown under its tile
	-- the drawn fighter / helpers (B1, 4.7)
	SHOULDER = Vector3.new(1.8, 0.5, 0.6), -- the fighter's offset from the character (right, up, back)
	BLEND_DIST = 2, -- within this many studs the drawn fighter blends toward the character root
	FOLLOW_LERP = 0.35, -- per 60 Hz frame toward the server position beyond BLEND_DIST
	-- (hc-pets1, owner word 68) where my pets that do not fight stand: degrees from the way my camera looks (+ = right), their
	-- edge Config.Pets.Space.Gap clear of my body whatever their size (was fixed spots 2.8 studs from my middle, inside me)
	HELPER_A = -pi * 100 / 180, -- my two helpers: left and right, a little back
	HELPER_B = pi * 100 / 180,
	HELPER_UP = 1.2, -- studs over the root
	FIGHTER_SIDE = pi * 30 / 180, -- my fighter with nobody to fight: right, a little ahead (at 36 and 33 the biggest pets' wing tips met its helper's after a run)
	REST_CARRY = 0.85, -- the share of my own steps they take with me at once (the rest they catch up): I do not run into them
	REST_MORE = 0.4, -- studs more than Space.Min that a waiting pet keeps from me when I run into it (a beating wing and a leaning body reach past the measured edge) ...
	ROUND_MORE = 0.1, -- ... and so much more on my waiting fighter's way round me
	REST_FACE = 5, -- 1/s: how fast they turn to where I look (a long tail that whips round would push its pet away from me)
	REST_LERP = 0.15, -- per 60 Hz frame toward their places
	SHIFT_RATE = 4, -- 1/s: how fast a fighter's room changes between resting and fighting
	SNAP_DIST = 35, -- studs: after a teleport my pets are there at once
	BUFF_FLY = 0.6, -- a helper flies to the fighter and back on its Buff
	SWAP_TIME = 0.5, -- fighter and helper trade places
	DASH_TIME = 0.35, -- the drawn PET dash (dungeon fixes decision 5): out and back along the Dash event's direction
	DASH_DIST = 4.5, -- studs
	WINDUP_FLASH = 0.35, -- the yellow Highlight of a wind-up
	SHAKE_MAX = 0.35, -- studs of camera shake at most (x ClientSettings Shake)
	-- HUD geometry (design px at 1080p)
	COMPACT_W = 900, -- screen px: narrower (or touch) = the compact phone layout
	COMPACT_H = 600,
	EDGE = 12,
	PAD = 10,
	-- (keys look r3) screen px: how far a kit card's drawn hard shadow reaches past its box (SignKit.Shadow: the 2 px bevel
	-- cover and the 4 px step), and the clear gap a phone keeps between two cards past that shadow (the mock-up's 14-23 px)
	SHADOW_PX = 6,
	CARD_GAP_PX = 12,
	FC_W = 352, -- the fighter card (bars 320)
	FC_H = 130,
	FC_W_COMPACT = 252, -- (bars 232)
	PORTRAIT = 64,
	PORTRAIT_COMPACT = 48,
	RING = 74,
	HELPER_W = 122,
	HELPER_W_COMPACT = 150,
	HELPER_W_WIDE = 180, -- (kit-b U9-6) a landscape phone's helper column, where the screen's 30% has the room
	ROW_W = 300,
	ROW_H = 44,
	ROW_W_COMPACT = 210,
	-- (review C, I11: the approved I11_A) a small portrait phone's list in the spot the wallet left, right of the fighter
	-- card: rows this wide where the card keeps 208 or more (360 x 640: the card 235, its with-wallet width), never under
	-- the MIN (320 x 568: 145 beside the 208 card, 130 beside the card an evolved fighter's whole name needs); the names
	-- fall back to their base name (Hud.LayoutEnemies)
	ROW_W_BESIDE = 168,
	ROW_W_BESIDE_MIN = 130,
	ROW_H_COMPACT = 40,
	ROW_GAP = 6,
	ROWS_MAX = 8,
	ROWS_COMPACT = 2,
	TARGET_OVER = 22, -- the TARGET tab sits on its row's top edge, this far over it with 2 px to spare (wide screens; U9-6 review: was 12, the tab hung over the name)
	TOP_W = 470,
	TOP_W_COMPACT = 300,
	TOP_W_SPECTATE = 420, -- (held calls I16) a phone spectator's card right of the menu tiles: its two cells' room
	-- (Pitch 2 item 1b, look review r2) a wide phone's top card in the gap between the team and the three keys, at least
	-- this wide (640 x 360: 274); narrower than TOP_W_COMPACT it went into the right column, on DASH and RUN
	TOP_W_GAP_MIN = 240,
	MODE_H = 40,
	-- (Pitch 2 item 06 A) the boss card: 640 wide (500 on a phone), its inside PAD in from the edge; row 1 TOP_ROW_H tall
	-- (the RAID tag, the name, the clock + timer, LEAVE LEAVE_W_CARD wide); the head PORTRAIT square, two rows tall; the
	-- track BOSS_TRACK_H tall with BOSS_BLOCKS (BOSS_BLOCKS_COMPACT on a phone); the pills PILL_H tall, PILL_GAP apart
	TOP_W_BOSS = 640,
	TOP_W_BOSS_COMPACT = 500,
	TOP_PAD = 10,
	TOP_ROW_H = 34,
	LEAVE_W_CARD = 84,
	LEAVE_W_CARD_COMPACT = 72,
	PORTRAIT = 74,
	BOSS_TRACK_H = 40,
	BOSS_TRACK_H_COMPACT = 34, -- (keys look r3) a phone's: the 06 A phone mock-up's track, 27 px at 0.8
	BOSS_BLOCKS_COMPACT = 14,
	PILL_H = 26,
	PILL_GAP = 6,
	ATTACK_D = 88,
	ACTION_D = 64,
	-- a touch screen: the buttons are at least this big on the screen (the names sit inside SPECIAL's and ELEMENT's faces)
	SPECIAL_TOUCH_PX = 84,
	SPECIAL_TOUCH_MIN_PX = 72, -- ...a small landscape phone has less room: the vitals card, the enemy list
	ELEMENT_TOUCH_PX = 68,
	ELEMENT_TOUCH_MIN_PX = 56,
	SMALL_TOUCH_PX = 48, -- TARGET, DASH
	-- (Pitch 2 item 1b, option C "Three buttons", the owner's pick 2026-11-20; repitch_01b.py layout_C) a touch screen's right
	-- thumb: MOVE (the ELEMENT key, which also holds the SPECIAL) and DASH, screen px on a phone (x THREE_BIG on a bigger
	-- touch screen); MOVE gives up size down to MOVE_MIN_PX where it would reach a wide screen's centre 40%. A full meter: a
	-- hold of MOVE_HOLD s fires the special (a shorter tap is still the element). CHEER / BACK: TEAM_KEY_W_PX x TEAM_KEY_H_PX
	-- blocks TEAM_KEY_GAP_PX beside the helper portraits (wide) / in a row under them (tall)
	MOVE_PX = 80,
	MOVE_MIN_PX = 56,
	DASH_TOUCH_PX = 58,
	THREE_BIG = 1.25,
	MOVE_HOLD = 0.4,
	-- (look review r0: 6 px of an 18 px tall tag over the face hung it 8 px under DASH's name, where it read as DASH's) the HOLD
	-- tag is pinned across MOVE's top edge, half of it over the face (Hud.PlaceHoldTag), as the mock pins it. (Look review r0:
	-- a tall row narrowed CHEER / BACK to 45 px, where CHEER ran onto its edges) the team orders are always the mock's 52 px
	TEAM_KEY_W_PX = 52,
	TEAM_KEY_H_PX = 46,
	-- (keys look r4: 6 px between the boxes left 2 px between the 2 px frames, CHEER glued to BACK and to the helpers' Swap)
	-- the mock's 6 px of air between the frames
	TEAM_KEY_GAP_PX = 10,
	-- (keys look r4) screen px of air between two of the team's parts' ink (frames and hard shadows counted:
	-- battle_hud_no_overlap's MIN_GAP is 4)
	INK_AIR_PX = 4,
	-- (look review r1: at 360 x 640 BACK stood 18 px over DASH, where a thumb reaching up pulls the team out mid-fight) the
	-- team orders keep this many screen px off every right-thumb key (MOVE, DASH, RUN)
	TEAM_OFF_KEYS_PX = 40,
	SWAP_ICON_W = 30, -- (look review r1) a short landscape phone's SWAP, its arrows alone beside the Lv tag (design px, at least)
	LOCK_ARM = 14, -- the LOCKED marker (Units.UpdateLock): a corner bracket's arm and bar (px), the tag's height
	LOCK_BAR = 4,
	LOCK_TAG_H = 24,
	CAPTION_TEXT = 15, -- a caption under its button (design px; FixText keeps it >= the floor on the screen)
	-- (LOOK-ui2: the battle's planks drew 1 to 3 px edges on 3 to 6.5 px lips) two weights: a plank (OK, LEAVE, Cheer up!,
	-- Retreat, the area banner) on the kit's token (SignKit.Sizes.Edge / Lip = CloudUI.SignMetrics, 5 / 8), a small block
	-- under 30 px (Swap, a list row) on SignKit's BlockEdge / BlockLip (2 / 4); tags 2 px, no lip
	PLANK_EDGE = SignKit.Sizes.Edge,
	PLANK_LIP = SignKit.Sizes.Lip,
	SMALL_EDGE = SignKit.Sizes.BlockEdge,
	SMALL_LIP = SignKit.Sizes.BlockLip,
	KEY_EDGE = 3, -- (LOOK-ui2) an action keycap's wood edge, its lip, how far a press / a cooldown sinks the face, the charge's
	KEY_LIP = 5, -- steps (MovementController's U9-8 keys: KEY_EDGE, KEY_LIP, KEY_SINK, KEY_STEP)
	KEY_SINK = 3,
	KEY_STEP = 2,
	KEY_BIG = 72, -- a key this wide or wider draws its glyph at 27 px, a smaller one at 18 (the kit's two icon sizes)
	TAG_GAP = 4, -- a wide screen's name tag under its key
	-- (kit-b U9-6, the render gate: the names were the one text under the floor, 11-12 px) a name on touch sits on a stone
	-- tag over the lower part of its face at NAME_PX on the screen, one size (no TextScaled), in at most 2 lines; the tag
	-- grows past the face's width for a long word (NAME_EM: the HUD's 0.62 em estimate, as textWidth)
	NAME_PX = 14,
	NAME_GLYPH = 0.55, -- ...and the glyph keeps at least this top share of the face where the tag leaves it room
	MIN_TEXT_PX = 14, -- no HUD text is ever drawn smaller on the screen (Readability rule)
	MIN_TEXT_PX_TALL = 15, -- ...on a screen 1000 px tall or more
	RESULT_W = 440,
	RESULT_MIN_W = 300, -- (playtest 2026-11-28 C33) the narrowest a landscape phone's card gets to clear a touch button
	-- LEAVE (Ring and Raid): the first press arms it for LEAVE_CONFIRM seconds, the second sends "Forfeit"
	LEAVE_CONFIRM = 3,
	LEAVE_W = 150,
	LEAVE_H = 52,
	LEAVE_W_COMPACT = 150,
	LEAVE_W_TOP = 100, -- a landscape phone: right of the mode card
	LEAVE_W_TOP_RAID = 150, -- ...a raid's: "No reward! Tap again" reads in two lines
	LEAVE_H_COMPACT = 46,
	LEAVE_CARD_W = 230,
	-- bug batch 6: the out-of-the-fight-area banner (AreaWarn), centred under the top band's cards
	AREA_W = 460,
	AREA_H = 74,
	AREA_TEXT = 28,
	AREA_TEXT_COMPACT = 22, -- a phone: the banner takes the top card's place (300 wide)
	AREA_SUB_TEXT = 17,
	-- wave 6: Cheer up! (Raid / Dungeon), right above the vitals card
	CHEER_W = 150,
	CHEER_H = 44,
	CHEER_GAP_PX = 8, -- screen px between the button's bottom and the vitals card's top
	CHEER_TOUCH_PX = 46, -- a touch screen: the button is at least this tall (screen px; the 44 px tap rule)
	CHEER_TOUCH_W_PX = 112,
	CHEER_CENTRE_TOL = 0.15, -- the screen middle it never enters (HudController's CENTRE_TOL 0.145 + a margin)
	RETREAT_PULSE = 3.5, -- evolved forms: rad/s of the Engage button's stroke
	-- Roblox's own thumbstick zone (screen px; HudController's numbers): the Retreat button under the vitals card keeps right of it
	STICK_SMALL_PHONE = 500, -- the smaller screen side at most this = the small controls
	STICK_W_SMALL = 110,
	STICK_W_LARGE = 190,
	STICK_H_TALL = 150, -- (Pitch 2 item 1b) its height: a tall small phone, a wide one, a big screen
	STICK_H_WIDE = 96,
	STICK_H_LARGE = 210,
}

local STATES = (BattleSim and BattleSim.States) or { Idle = 0, Moving = 1, Attacking = 2, Benched = 3, Casting = 4, Down = 5, Stunned = 6, Dashing = 7 }
local S_DOWN, S_STUNNED, S_CASTING, S_ATTACKING = STATES.Down, STATES.Stunned, STATES.Casting, STATES.Attacking
local S_BENCHED, S_DASHING, S_MOVING = STATES.Benched or 3, STATES.Dashing or 7, STATES.Moving or 1
local EV = (BattleSim and BattleSim.Events) or {
	Hit = "Hit", Special = "Special", KO = "KO", Telegraph = "Telegraph", Spawn = "Spawn", Enrage = "Enrage",
	Order = "Order", Zone = "Zone", Leave = "Leave", End = "End",
}

local METER_MAX = tonumber(BattleCatalog and type(BattleCatalog.Fighter) == "table" and BattleCatalog.Fighter.SpecialMeterMax) or 100
local SPECIALS = (BattleCatalog and BattleCatalog.Specials) or {}

local COLORS = {
	Mine = Theme.Colors.Health,
	Ally = Color3.fromRGB(98, 172, 232),
	Enemy = Color3.fromRGB(236, 88, 100),
	Gold = Theme.Colors.Gold or Color3.fromRGB(244, 196, 78),
	Heal = Color3.fromRGB(120, 230, 140),
	Shield = Color3.fromRGB(150, 210, 255),
	Ice = Color3.fromRGB(170, 228, 255),
	Weak = Color3.fromRGB(176, 190, 214),
	Strong = Color3.fromRGB(255, 150, 70),
	White = Color3.fromRGB(255, 255, 255),
	Ink = Theme.Colors.TextStroke or Color3.fromRGB(16, 22, 50),
	Panel = Theme.Colors.Panel,
	PanelLight = Theme.Colors.PanelLight,
	Navy = Theme.Colors.Navy or Color3.fromRGB(24, 34, 78),
	Muted = Theme.Colors.Muted or Color3.fromRGB(212, 224, 246),
	Track = Color3.fromRGB(28, 36, 76),
	Storm = Color3.fromRGB(72, 78, 108),
	LateRim = Color3.fromRGB(255, 70, 60), -- a telegraph past its dodge deadline flashes in this
	Wait = Color3.fromRGB(150, 132, 84), -- a SPECIAL with a full meter that waits for ATTACK
	StormLight = Color3.fromRGB(112, 118, 150),
	-- Phase 5 HUD (the Neon kit colours)
	HpGreen = Theme.Neon and Theme.Neon.Green or Color3.fromRGB(72, 224, 120),
	Loss = Color3.fromRGB(236, 60, 72),
	Energy = Theme.Neon and Theme.Neon.Blue or Color3.fromRGB(64, 170, 255),
	EnergyText = Color3.fromRGB(150, 206, 255),
	Life = Color3.fromRGB(255, 86, 112),
	LifeLost = Color3.fromRGB(70, 76, 108),
	LevelPill = Color3.fromRGB(44, 60, 120),
	SwapEdge = Theme.Neon and Theme.Neon.Cyan or Color3.fromRGB(64, 226, 236),
	Alert = Color3.fromRGB(255, 226, 90),
	Dodge = Color3.fromRGB(110, 236, 255),
	Windup = Color3.fromRGB(255, 220, 60),
	Action = {
		Target = Theme.Neon and Theme.Neon.Red or Color3.fromRGB(255, 76, 100),
		Element = Theme.Neon and Theme.Neon.Blue or Color3.fromRGB(64, 170, 255),
		Special = Theme.Neon and Theme.Neon.Gold or Color3.fromRGB(255, 196, 64),
		Dash = Theme.Neon and Theme.Neon.Cyan or Color3.fromRGB(64, 226, 236),
	},
}

-- (kit-b U9-6) the battle HUD on kit B (the owner's "Cloud Shop Signboard"): stone cards in a wood edge with a lip in the
-- card's role colour, a navy plank for the mode line, square bars and tags, flat faces, no glow, gloss or neon. One colour by
-- role: green = the result card's OK (the one main action), gold = the special / selected (the locked row, Cheer up!), red =
-- danger (the target, LEAVE, the enemies' HP), sky = the dash and the energy, the element's own colour for the element
local SIGN = Theme.Sign
local KB = {
	Face = SIGN.Tile,
	Well = SIGN.Well, -- a bar's track, a cooldown ring's
	Edge = SIGN.Wood,
	Ink = SIGN.Text,
	Muted = SIGN.TextMuted,
	Hp = SIGN.Grass,
	HpLip = SIGN.GrassLip,
	Loss = SIGN.Red, -- the HP's loss trail (brown reads on it 4.8:1, as on the well)
	Energy = SIGN.Sky,
	Life = SIGN.Red,
	LifeLost = SIGN.WellEdge,
	Action = { Target = SIGN.Red, Element = SIGN.Sky, Special = SIGN.Gold, Dash = SIGN.Sky },
	Mode = { Raid = SIGN.Red, Dungeon = SIGN.Violet, Ring = SIGN.Gold, Duel = SIGN.Sky },
}

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
local St = {
	initialized = false,
	battle = nil, -- the drawn battle (see newBattle)
	old = {}, -- battles that ended and still fade out: { battle, until }
	conns = {}, -- long-lived connections
	loop = nil, -- RenderStepped connection (only while needed)
	folder = nil, -- workspace.ClientBattle
	fxFolder = nil,
	pool = {}, -- free effect parts
	fxLive = 0,
	effects = {}, -- live effects
	numbers = {}, -- live numbers
	numberPool = {},
	totals = {}, -- (Pitch 2 item 04) the live running totals, one a target (Fx.Total)
	totalPool = {},
	flashes = {}, -- live flashes
	flashPool = {},
	lastCmd = {}, -- [action .. arg] = os.clock()
	bound = false, -- ContextActionService bindings active
	gamepad = false, -- the last input was a gamepad
	tap = nil, -- { pos, t } a press that may become a tap
	frameNo = 0,
	fxFrame = 0, -- (fix round 2, M8) the frameNo of the last frame whose loop reached Atk.Update (equal at rest: no frame failed)
	perf = { frames = 0, total = 0, peak = 0, last = 0, builds = 0, split = {} },
	warned = {},
	remoteCmd = nil,
	result = nil, -- result card timer
	prompts = {}, -- [ProximityPrompt] = true while shown to me (E passes through to it: Input.PromptShown)
	mouseHolds = {}, -- [reason] = true: our client/MouseLock holds (the cursor is free)
	holds = {}, -- [key] = { index, t, fired }: a helper key / portrait held (0.5 s = swap)
	movementOn = false, -- MovementController's battle switches are set
	shake = nil, -- { t0, dur, amp, base, last, hum } camera shake (base = the resting CameraOffset, e.g. the dungeon shoulder)
	lastDrawn = {}, -- wave 5 (bug #26): [userId] = { Pos, Key, At } where a dungeon fighter was drawn last (Net.Cleanup)
	dim = nil, -- (Task 11) { t0, dur, token, unit } a signature's battle dim (LightingStack K.DIM_ID pushed)
	pre = nil, -- (Task 11b) { B, unit, t0, untilT } my pressed SPECIAL's predicted charge, waiting for its event
	inhales = {}, -- (Task 11b) token -> { sound, t0, dur, vol } the charges' inhale sounds
	musicOn = nil, -- SoundFx's "Battle" layer as Net.Music last set it
	starting = nil, -- true while Net.Start cleans the battle before (Net.Cleanup leaves the music to Net.Start)
}

local Hud = {} -- the battle HUD (built once, lazily)
local Fx = {} -- pooled effects
local Units = {} -- battle units
local Tele = {} -- telegraphs and zones
local Input = {} -- keys, gamepad, taps
local Net = {} -- messages
local Cards = {} -- Phase 4: the PetCard above every battle unit
local Ring = {} -- Phase 4: the Champion Ring HUD (round / record / next-round side card / run card)
local Leave = {} -- LEAVE (two presses -> BattleCommand "Forfeit"): Champion Ring runs and boss raids
local CheerUp = {} -- wave 6: the Cheer up! button (BattleCommand "Cheer"): Raid / Dungeon fighters only
local Retreat = {} -- evolved forms: the Retreat / Engage button and the R key: boss raid fighters only
local AreaWarn = {} -- bug batch 6: the "Back to the fight! 3" banner (BattleState "Area": out of a raid's fight area)
local Share = {} -- held calls I3: a raid fighter's own live damage share on the boss card (BattleState "Share")
local Me = {} -- Phase 5: my fighter at the character's shoulder, my helpers behind me, the camera shake
local Atk = {} -- pet attack VFX: client/Controllers/AttackFx first (the cube Fx.* as the fallback) + the battle poses

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function clamp(x, lo, hi)
	if x < lo then
		return lo
	elseif x > hi then
		return hi
	end
	return x
end

local function warnOnce(key, message)
	if St.warned[key] then
		return
	end
	St.warned[key] = true
	warn("[BattleController] " .. tostring(message))
end

local function num(v, default)
	v = tonumber(v)
	if v == nil or v ~= v or v == math.huge or v == -math.huge then
		return default
	end
	return v
end

local function wrapAngle(a)
	return (a + pi) % TAU - pi
end

local function elementColor(element)
	local info = Config.Elements and Config.Elements.Info and Config.Elements.Info[element]
	if info and typeof(info.Color) == "Color3" then
		return info.Color
	end
	return Color3.fromRGB(170, 180, 200)
end

local function myUserId()
	return LocalPlayer and LocalPlayer.UserId or 0
end

-- seconds the drawing runs behind the estimated server clock (spectators get 5 Hz snapshots)
local function interpDelay(B)
	return (B and B.Spectator) and K.INTERP_DELAY_SPECTATOR or K.INTERP_DELAY
end

-- the round trip to the server in seconds (Player:GetNetworkPing), clamped; a default when unavailable
local function networkPing()
	local ok, v = pcall(function()
		return LocalPlayer:GetNetworkPing()
	end)
	if ok and type(v) == "number" and v == v and v >= 0 then
		return clamp(v, 0, K.PING_MAX)
	end
	return K.PING_DEFAULT
end

local function make(className, props, parent)
	local inst = Instance.new(className)
	if props then
		for key, value in pairs(props) do
			inst[key] = value
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function fmtTime(seconds)
	seconds = max(0, floor(seconds + 0.5))
	return string.format("%d:%02d", floor(seconds / 60), seconds % 60)
end

local function lazyBoss()
	if BossBuilder == nil then
		BossBuilder = optional(Shared, "BossBuilder") or false
	end
	return BossBuilder or nil
end

local function battleFolder()
	if St.folder and St.folder.Parent == workspace then
		return St.folder
	end
	local f = workspace:FindFirstChild(K.FOLDER)
	if not f then
		f = make("Folder", { Name = K.FOLDER }, workspace)
	end
	St.folder = f
	return f
end

local function fxFolder()
	if St.fxFolder and St.fxFolder.Parent then
		return St.fxFolder
	end
	St.fxFolder = make("Folder", { Name = "Fx" }, battleFolder())
	return St.fxFolder
end

----------------------------------------------------------------------
-- Effects: pooled voxel parts
----------------------------------------------------------------------
function Fx.Part(color, material, transparency)
	local p = table.remove(St.pool)
	if not p then
		if St.fxLive >= K.MAX_FX_PARTS then
			return nil
		end
		p = make("Part", {
			Name = "BattleFx",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Massless = true,
			TopSurface = Enum.SurfaceType.Smooth,
			BottomSurface = Enum.SurfaceType.Smooth,
		})
	end
	St.fxLive = St.fxLive + 1
	p.Shape = Enum.PartType.Block
	p.Material = material or Enum.Material.Neon
	p.Color = color or COLORS.White
	p.Transparency = transparency or 0
	p.Parent = fxFolder()
	return p
end

function Fx.Free(p)
	if not p then
		return
	end
	St.fxLive = max(0, St.fxLive - 1)
	if #St.pool < K.POOL_KEEP then
		p.Parent = nil
		St.pool[#St.pool + 1] = p
	else
		p:Destroy()
	end
end

-- registers a live effect: update(e, p, now) -> nothing; e.parts are freed when it ends
function Fx.Add(dur, update, parts, data)
	local e = data or {}
	e.t0 = os.clock()
	e.dur = dur
	e.update = update
	e.parts = parts or {}
	St.effects[#St.effects + 1] = e
	BattleController._wake()
	return e
end

local function burstUpdate(e, p)
	local t = p * e.dur
	local g = e.gravity
	local fade = p * p
	for i, part in ipairs(e.parts) do
		local v = e.vel[i]
		local x = e.ox + v[1] * t
		local y = e.oy + v[2] * t - 0.5 * g * t * t
		local z = e.oz + v[3] * t
		local a = v[4] * t
		local c, s = cos(a), sin(a)
		part.CFrame = CFrame.new(x, y, z, c, 0, s, 0, 1, 0, -s, 0, c)
		local size = e.size * (1 - 0.7 * p)
		part.Size = Vector3.new(size, size, size)
		part.Transparency = e.alpha + (1 - e.alpha) * fade
	end
end

-- a burst of voxel cubes flying out of `pos`
function Fx.Burst(pos, color, count, speed, size, dur, opts)
	opts = opts or {}
	local parts, vel = {}, {}
	local rnd = math.random
	for i = 1, count do
		local c = color
		if opts.color2 and i % 2 == 0 then
			c = opts.color2
		end
		local part = Fx.Part(c, opts.material, opts.alpha or 0)
		if not part then
			break
		end
		local a = rnd() * TAU
		local up = (opts.up or 0.6) + rnd() * 0.6
		local sp = speed * (0.55 + rnd() * 0.6)
		parts[#parts + 1] = part
		vel[#vel + 1] = { cos(a) * sp, up * sp, sin(a) * sp, (rnd() - 0.5) * 12 }
		part.Size = Vector3.new(size, size, size)
		part.CFrame = CFrame.new(pos)
	end
	if #parts == 0 then
		return nil
	end
	return Fx.Add(dur, burstUpdate, parts, {
		ox = pos.X, oy = pos.Y, oz = pos.Z, vel = vel, size = size, gravity = opts.gravity or 18, alpha = opts.alpha or 0,
	})
end

local function ringUpdate(e, p)
	local r = e.r * (0.25 + 0.75 * (1 - (1 - p) * (1 - p)))
	local n = #e.parts
	for i, part in ipairs(e.parts) do
		local a = (i / n) * TAU + e.spin * p
		part.CFrame = CFrame.new(e.ox + cos(a) * r, e.oy + 0.3 + 0.6 * p, e.oz + sin(a) * r)
		part.Transparency = e.alpha + (1 - e.alpha) * p
	end
end

-- a ring of cubes that expands from `pos` to radius r (shock waves)
function Fx.Ring(pos, r, color, count, size, dur, alpha)
	local parts = {}
	for _ = 1, count do
		local part = Fx.Part(color, Enum.Material.Neon, alpha or 0.1)
		if not part then
			break
		end
		part.Size = Vector3.new(size, size * 0.6, size)
		parts[#parts + 1] = part
	end
	if #parts == 0 then
		return nil
	end
	return Fx.Add(dur, ringUpdate, parts, { ox = pos.X, oy = pos.Y, oz = pos.Z, r = r, spin = 0.6, alpha = alpha or 0.1 })
end

local function riseUpdate(e, p)
	local t = p * e.dur
	for i, part in ipairs(e.parts) do
		local v = e.vel[i]
		part.CFrame = CFrame.new(e.ox + v[1], e.oy + v[2] * t, e.oz + v[3])
		part.Transparency = 0.1 + 0.9 * p * p
	end
end

-- cubes rising around a point (heal sparks)
function Fx.Rise(pos, color, count, size, dur, spread)
	local parts, vel = {}, {}
	local rnd = math.random
	for _ = 1, count do
		local part = Fx.Part(color, Enum.Material.Neon, 0.1)
		if not part then
			break
		end
		part.Size = Vector3.new(size, size, size)
		parts[#parts + 1] = part
		local a = rnd() * TAU
		local r = spread * (0.3 + rnd() * 0.7)
		vel[#vel + 1] = { cos(a) * r, 2 + rnd() * 3, sin(a) * r }
	end
	if #parts == 0 then
		return nil
	end
	return Fx.Add(dur, riseUpdate, parts, { ox = pos.X, oy = pos.Y - 0.6, oz = pos.Z, vel = vel })
end

local function boltUpdate(e, p)
	local q = clamp(p * 1.25, 0, 1)
	local x = e.ax + (e.bx - e.ax) * q
	local y = e.ay + (e.by - e.ay) * q + sin(q * pi) * e.arc
	local z = e.az + (e.bz - e.az) * q
	local core = e.parts[1]
	if core then
		core.CFrame = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(e.bx, e.by, e.bz))
		core.Transparency = (p > 0.8) and 1 or 0
	end
	local tail = e.parts[2]
	if tail then
		local q2 = max(0, q - 0.12)
		tail.CFrame = CFrame.new(e.ax + (e.bx - e.ax) * q2, e.ay + (e.by - e.ay) * q2 + sin(q2 * pi) * e.arc, e.az + (e.bz - e.az) * q2)
		tail.Transparency = (p > 0.8) and 1 or 0.45
	end
	if p >= 0.8 and not e.landed then
		e.landed = true
		Fx.Burst(Vector3.new(e.bx, e.by, e.bz), e.color, 5, 7, 0.28, 0.35, { up = 0.3, gravity = 10 })
	end
end

-- a voxel bolt flying from a to b (ranged attacks), with a small burst where it lands
function Fx.Bolt(a, b, color, size, dur)
	local core = Fx.Part(color, Enum.Material.Neon, 0)
	if not core then
		return nil
	end
	core.Size = Vector3.new(size, size, size * 1.8)
	local tail = Fx.Part(color, Enum.Material.Neon, 0.45)
	if tail then
		tail.Size = Vector3.new(size * 0.6, size * 0.6, size * 0.6)
	end
	local dist = (b - a).Magnitude
	return Fx.Add(dur, boltUpdate, { core, tail }, {
		ax = a.X, ay = a.Y, az = a.Z, bx = b.X, by = b.Y, bz = b.Z, arc = min(2.2, dist * 0.08), color = color,
	})
end

local function beamUpdate(e, p)
	local w = e.width * (1 - p * 0.85)
	local core, glow = e.parts[1], e.parts[2]
	if core then
		core.Size = Vector3.new(w * 0.45, w * 0.45, e.length)
		core.Transparency = p * p
	end
	if glow then
		glow.Size = Vector3.new(w, w, e.length)
		glow.Transparency = 0.55 + 0.45 * p
	end
end

-- a straight beam (Beam specials): cf = the beam's centre frame (LookVector along the beam)
function Fx.Beam(cf, length, width, color, dur)
	local core = Fx.Part(COLORS.White:Lerp(color, 0.35), Enum.Material.Neon, 0)
	if not core then
		return nil
	end
	core.CFrame = cf
	core.Size = Vector3.new(width * 0.45, width * 0.45, length)
	local glow = Fx.Part(color, Enum.Material.Neon, 0.55)
	if glow then
		glow.CFrame = cf
		glow.Size = Vector3.new(width, width, length)
	end
	return Fx.Add(dur, beamUpdate, { core, glow }, { length = length, width = width })
end

local function trailUpdate(e, p)
	for i, part in ipairs(e.parts) do
		local k = i / #e.parts
		part.Transparency = clamp(0.2 + p * 1.2 - k * 0.3, 0, 1)
	end
end

-- a dash trail of fading cubes from a to b (Pounce)
function Fx.Trail(a, b, color, count, dur)
	local parts = {}
	for i = 1, count do
		local part = Fx.Part(color, Enum.Material.Neon, 0.2)
		if not part then
			break
		end
		local k = (i - 0.5) / count
		local s = 0.35 + 0.35 * k
		part.Size = Vector3.new(s, s, s)
		part.CFrame = CFrame.new(a:Lerp(b, k) + Vector3.new(0, sin(k * pi) * 1.2, 0))
		parts[#parts + 1] = part
	end
	if #parts == 0 then
		return nil
	end
	return Fx.Add(dur, trailUpdate, parts, {})
end

local function zoneUpdate(e, p, now)
	local t = now - e.t0
	local fadeIn = clamp(t / 0.3, 0, 1)
	local fadeOut = clamp(((e.live or e.dur) - t) / 0.4, 0, 1)
	local vis = fadeIn * fadeOut
	local disc = e.parts[1]
	if e.live then
		-- (attack effects, 2026-11-01) the damage ends: the disc goes straight to its dim look (never out and back), the cloud and
		-- bolts are gone, nothing moves; the last 0.3 s it fades out
		if disc then
			local a = e.discAlpha + (e.tailAlpha - e.discAlpha) * (1 - fadeOut)
			a = a + (1 - a) * clamp((t - (e.dur - 0.3)) / 0.3, 0, 1)
			disc.Transparency = 1 - (1 - a) * fadeIn
		end
		if t >= e.live then
			for i = #e.parts, 2, -1 do
				Fx.Free(e.parts[i])
				e.parts[i] = nil
			end
			return
		end
	elseif disc then
		disc.Transparency = 1 - (1 - e.discAlpha) * vis
	end
	if e.cloud then
		-- the storm cloud bobs; bolts strike every 0.5 s
		local bob = sin(t * 2.2) * 0.25
		for i = 2, e.cloudEnd do
			local part = e.parts[i]
			local o = e.offsets[i]
			part.CFrame = CFrame.new(e.ox + o.X, e.oy + o.Y + bob, e.oz + o.Z)
			part.Transparency = 1 - (1 - o.alpha) * vis
		end
		local phase = (t % 0.5) / 0.5
		for i = e.cloudEnd + 1, #e.parts do
			local part = e.parts[i]
			if phase < 0.3 and vis > 0.2 then
				if not e.boltFor or e.boltFor ~= floor(t / 0.5) then
					e.boltFor = floor(t / 0.5)
					local rnd = math.random
					local a, r = rnd() * TAU, rnd() * e.r * 0.8
					e.bx, e.bz = e.ox + cos(a) * r, e.oz + sin(a) * r
				end
				local k = i - e.cloudEnd
				local seg = (e.oy - e.floorY) / 3
				local y = e.oy - seg * (k - 0.5) - 0.3
				local jig = (k % 2 == 0) and 0.5 or -0.5
				part.CFrame = CFrame.new(e.bx + jig, y, e.bz - jig * 0.5) * CFrame.Angles(0, 0, jig * 0.4)
				part.Transparency = 0.05
			else
				part.Transparency = 1
			end
		end
	elseif e.bubbles then
		for i = 2, #e.parts do
			local part = e.parts[i]
			local o = e.offsets[i]
			local q = ((t * o.speed) + o.phase) % 1
			part.CFrame = CFrame.new(e.ox + o.X, e.oy + q * 1.4, e.oz + o.Z)
			part.Transparency = 1 - (1 - 0.15) * vis * (1 - q)
		end
	end
end

-- a damaging area on the floor for `seconds`: Storm (a voxel storm cloud with lightning), Field (the disc only: the
-- cloud is AttackFx's) or a lingering pool (a boss's: it ends on its seconds). Storm / Field hold a dim disc K.ZONE_TAIL longer
-- (attack effects, 2026-11-01), not on Graphics Low
function Fx.Zone(floorCF, r, seconds, color, kind)
	local parts = {}
	local disc = Fx.Part(color, Enum.Material.Neon, 0.7)
	if not disc then
		return nil
	end
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.12, r * 2, r * 2)
	disc.CFrame = floorCF * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, pi / 2)
	parts[1] = disc
	local pos = floorCF.Position
	if Mods.FxCat == nil then
		Mods.FxCat = optional(Shared, "AttackFxCatalog") or false
	end
	local e = { ox = pos.X, oy = pos.Y, oz = pos.Z, floorY = pos.Y, r = r, offsets = {}, discAlpha = 0.62, tailAlpha = Mods.FxCat and Mods.FxCat.TailTransparency or K.ZONE_TAIL_TRANS }
	local rnd = math.random
	if kind == "Storm" then
		e.cloud = true
		e.oy = pos.Y + 7.5
		local puffs = 9
		for i = 1, puffs do
			local shade = (i % 3 == 0) and COLORS.StormLight or COLORS.Storm
			local part = Fx.Part(shade, Enum.Material.SmoothPlastic, 0.05)
			if not part then
				break
			end
			local a = (i / puffs) * TAU
			local rr = (i == 1) and 0 or r * (0.25 + rnd() * 0.45)
			local s = 1.6 + rnd() * 1.4
			part.Size = Vector3.new(s * 1.3, s * 0.8, s * 1.3)
			parts[#parts + 1] = part
			e.offsets[#parts] = { X = cos(a) * rr, Y = rnd() * 0.8, Z = sin(a) * rr, alpha = 0.05 }
		end
		e.cloudEnd = #parts
		for _ = 1, 3 do
			local bolt = Fx.Part(Color3.fromRGB(230, 236, 255), Enum.Material.Neon, 1)
			if not bolt then
				break
			end
			bolt.Size = Vector3.new(0.25, (e.oy - pos.Y) / 3 + 0.4, 0.25)
			parts[#parts + 1] = bolt
		end
	elseif kind == "Field" then
		e.field = true -- (the disc alone)
	else
		e.bubbles = true
		for _ = 1, 7 do
			local part = Fx.Part(color:Lerp(COLORS.White, 0.25), Enum.Material.Neon, 0.3)
			if not part then
				break
			end
			local a, rr = rnd() * TAU, rnd() * r * 0.85
			local s = 0.35 + rnd() * 0.35
			part.Size = Vector3.new(s, s, s)
			parts[#parts + 1] = part
			e.offsets[#parts] = { X = cos(a) * rr, Z = sin(a) * rr, speed = 0.6 + rnd() * 0.8, phase = rnd() }
		end
	end
	if (kind == "Storm" or kind == "Field") and not St.fxLow then
		e.live = seconds
		seconds = seconds + K.ZONE_TAIL
	end
	return Fx.Add(seconds, zoneUpdate, parts, e)
end

function Fx.Update(now)
	local list = St.effects
	local i = 1
	while i <= #list do
		local e = list[i]
		local p = (now - e.t0) / e.dur
		local ok = true
		if p < 1 then
			ok = pcall(e.update, e, clamp(p, 0, 1), now)
		end
		if p >= 1 or not ok then
			for _, part in ipairs(e.parts) do
				Fx.Free(part)
			end
			e.parts = {}
			list[i] = list[#list]
			list[#list] = nil
		else
			i = i + 1
		end
	end
end

function Fx.ClearAll()
	for _, e in ipairs(St.effects) do
		for _, part in ipairs(e.parts) do
			Fx.Free(part)
		end
	end
	St.effects = {}
	for _, n in ipairs(St.numbers) do
		n.gui.Enabled = false
		n.gui.Adornee = nil
		St.numberPool[#St.numberPool + 1] = n
	end
	St.numbers = {}
	while #St.totals > 0 do
		Fx.FreeTotal(St.totals[#St.totals])
	end
	for _, f in ipairs(St.flashes) do
		f.hl.Enabled = false
		f.hl.Adornee = nil
		St.flashPool[#St.flashPool + 1] = f
	end
	St.flashes = {}
end

----------------------------------------------------------------------
-- Effects: floating numbers (pixel-sized billboards in the world: World text rule) and hit flashes
----------------------------------------------------------------------
local function newNumber()
	local gui = make("BillboardGui", {
		Name = "BattleNumber",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Size = UDim2.fromOffset(240, 64),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = K.NUMBER_DISTANCE,
		Enabled = false,
	})
	-- over the 3D world with no plate: ONE outline (kit-b U6: was a classic stroke under it)
	local label = Theme.Label("", "Accent", { Size = K.NUMBER_PX, Outline = "World", OutlineThickness = 2.5 })
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = gui
	local scale = make("UIScale", { Name = "Pop", Scale = 1 }, label)
	return { gui = gui, label = label, scale = scale }
end

-- shows `text` above `adornee` (a BasePart), rising and fading; kind tweaks size / life
function Fx.Number(adornee, height, text, color, px, life)
	if not adornee or not adornee.Parent then
		return nil
	end
	local n = table.remove(St.numberPool)
	if not n then
		if #St.numbers >= K.MAX_NUMBERS then
			n = table.remove(St.numbers, 1) -- recycle the oldest
		else
			n = newNumber()
		end
	end
	if not n then
		return nil
	end
	n.gui.Parent = fxFolder()
	n.gui.Adornee = adornee
	n.label.Text = text
	n.label.TextColor3 = color or COLORS.White
	n.label.TextSize = Theme.ScaledSize(px or K.NUMBER_PX, 22)
	n.label.TextTransparency = 0
	local outline = n.label:FindFirstChild("TextOutline")
	if outline then
		outline.Transparency = 0
	end
	n.t0 = os.clock()
	n.life = life or K.NUMBER_TIME
	n.base = height
	n.riseK = 1 -- (Fx.Pop: a stacked pop rises K.HIT_RISE of it)
	n.lift = 0 -- (Fx.Pop: px its total stands over the unit's plate)
	n.jx = (math.random() - 0.5) * 1.4
	n.gui.StudsOffset = Vector3.new(n.jx, height, 0)
	n.gui.StudsOffsetWorldSpace = Vector3.new(0, 0, 0) -- (C60 round 2: a boss's pop takes its total's world height, Fx.Pop)
	n.gui.SizeOffset = Vector2.new(0, 0) -- (Pitch 2 item 04) a hit's pop moves beside its total (the hit handler)
	n.gui.Enabled = true
	St.numbers[#St.numbers + 1] = n
	BattleController._wake()
	return n
end

function Fx.UpdateNumbers(now)
	local list = St.numbers
	local i = 1
	while i <= #list do
		local n = list[i]
		local p = (now - n.t0) / n.life
		if p >= 1 or not n.gui.Adornee or not n.gui.Adornee.Parent then
			n.gui.Enabled = false
			n.gui.Adornee = nil
			table.remove(list, i)
			St.numberPool[#St.numberPool + 1] = n
		else
			local rise = 1 - (1 - p) * (1 - p)
			n.gui.StudsOffset = Vector3.new(n.jx, n.base + rise * K.NUMBER_RISE * (n.riseK or 1), 0)
			n.scale.Scale = 1 + 0.45 * max(0, 1 - p * 6)
			local fade = clamp((p - 0.6) / 0.4, 0, 1)
			n.label.TextTransparency = fade
			local outline = n.label:FindFirstChild("TextOutline")
			if outline then
				outline.Transparency = fade
			end
			i = i + 1
		end
	end
	-- (Pitch 2 item 04) a total clears after K.TOTAL_HOLD without a hit, or when its target went
	local totals = St.totals
	local j = #totals
	while j >= 1 do
		local t = totals[j]
		if now >= t.untilT or not t.gui.Adornee or not t.gui.Adornee.Parent then
			Fx.FreeTotal(t)
		end
		j = j - 1
	end
end

-- (C60 round 2: over a boss the total stood at Root + height + 1.4, inside the focus arrow's span, and its opaque
-- AlwaysOnTop chip hid "who my pet attacks") the studs over a boss's Root the focus arrow reaches at most: its anchor
-- (Units.UpdateFocus: height + 2), its 0.35 bob and its top half (the Part arrow's 0.25, the fx_arrow mesh's 0.41 at 1.4)
Fx.ARROW_OVER = 0.8
function Fx.ArrowTop(u)
	return (u.height or 20) + 2 + Fx.ARROW_OVER
end

-- the studs over a unit's centre its numbers start at (a boss's over its head)
function Fx.NumberHeight(u)
	if u.isBoss then
		-- (playtest 2026-11-28 C60: height x 0.5 + 2 put the total mid-body on a 20-stud boss) BossBuilder roots a boss at its
		-- feet (buildUnit's worldFrame at y 0; the lock mark's top is height + 2 too): over its head is the whole height,
		-- (round 2) and over the focus arrow there (the total stands on the arrow's top: Fx.Total)
		return Fx.ArrowTop(u) + 0.6
	end
	return (u.height or 3) / 2 + 1.8
end

-- (Pitch 2 item 04_world_ui B) one hit's pop: '+' .. Theme.Short(dmg) ("+20.6K"; it was the raw "20628"), its colour and
-- px: a plain hit in stone ink, a crit in gold (bigger), an element hit (ev.element: the attacker's element) or a strong
-- one in that element's colour (Storm violet), a weak one muted, a burn tick in red (smaller). The words ("CRIT", "BURN",
-- the "!") went: the colour and the size say it, so a pop never reads as a callout. -> text, colour, px
Fx.ElementInk = { Storm = Theme.Sign.Violet } -- (an element's pop ink where its own colour is not the kit's)
function Fx.HitLook(dmg, ev, element)
	ev = type(ev) == "table" and ev or {}
	local text = "+" .. Theme.Short(floor((tonumber(dmg) or 0) + 0.5))
	local color, px = Theme.Sign.Stone, K.HIT_PX
	local ink = (type(element) == "string" and element ~= "") and (Fx.ElementInk[element] or elementColor(element):Lerp(COLORS.White, 0.3)) or nil
	if ev.crit then
		color, px = Theme.Sign.Gold, K.HIT_CRIT_PX
	elseif ev.burn then
		color, px = Theme.Sign.Red, K.HIT_PX
	elseif ev.element or (ev.elem and ev.elem > 1) then
		color, px = ink or COLORS.Strong, K.HIT_ELEM_PX
	elseif ev.elem and ev.elem < 1 then
		color = COLORS.Weak
	end
	return text, color, px
end

function Fx.NewTotal()
	local gui = make("BillboardGui", {
		Name = "DamageTotal",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Size = UDim2.fromOffset(220, K.TOTAL_H + 8),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = K.TOTAL_DISTANCE,
		ClipsDescendants = false,
		Enabled = false,
	})
	local e = K.TOTAL_EDGE
	local chip = make("Frame", {
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(60, K.TOTAL_H - 2 * e),
		BorderSizePixel = 0,
	}, gui)
	-- the stone chip: a 3 px mitred wood edge, the red lip (damage)
	local edge = make("UIStroke", { Name = "SignEdge", Color = Theme.Sign.Wood, Thickness = e, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter }, chip)
	chip.BackgroundColor3 = Theme.Sign.Stone
	chip.BackgroundTransparency = 0
	make("Frame", { Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, K.TOTAL_LIP), BackgroundColor3 = Theme.Sign.RedLip, BorderSizePixel = 0 }, chip)
	local label = Theme.Label("", "Heading", { Size = K.TOTAL_PX, Color = Theme.Sign.Text })
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, -K.TOTAL_LIP)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.ZIndex = 2
	label.Parent = chip
	return { gui = gui, chip = chip, label = label, edge = edge, sum = 0, untilT = 0, owner = nil, shown = "" }
end

function Fx.FreeTotal(t)
	for i = #St.totals, 1, -1 do
		if St.totals[i] == t then
			table.remove(St.totals, i)
		end
	end
	if t.owner and t.owner.total == t then
		t.owner.total = nil
	end
	t.owner = nil
	t.sum = 0
	t.shown = "" -- (look review r0) a total taken from the pool is sized afresh (the screen may have changed)
	t.gui.Enabled = false
	t.gui.Adornee = nil
	St.totalPool[#St.totalPool + 1] = t
end

-- the billboard a unit's total stands on: the ring champion's tag (it holds the card under its plate), the unit card
-- (PetCard "HpBar": its Size holds the EVOLVE! pill), else the Phase 3 bar (addBar); only one on the unit's root.
-- nil for a raid boss (no world plate: its bar is the HUD's top card). -> BillboardGui or nil
function Fx.PlateOf(u)
	for _, g in ipairs({ u.tag or false, (u.card and u.card.Gui) or false, u.bar or false }) do
		if g and g.Parent and g.Adornee == u.root and g:IsA("BillboardGui") then
			return g
		end
	end
	return nil
end

-- adds `dmg` to unit `u`'s running total (u.root: the part it floats over) and shows it on its stone chip; a total that
-- went quiet (K.TOTAL_HOLD) starts afresh. -> the total's record (u.total) or nil
function Fx.Total(u, dmg)
	dmg = floor((tonumber(dmg) or 0) + 0.5)
	if type(u) ~= "table" or not u.root or not u.root.Parent or dmg <= 0 then
		return nil
	end
	local t = u.total
	if t and t.owner ~= u then
		t = nil
	end
	if not t then
		t = table.remove(St.totalPool)
		if not t then
			if #St.totals >= K.MAX_TOTALS then
				Fx.FreeTotal(St.totals[1]) -- recycle the oldest
				t = table.remove(St.totalPool)
			else
				t = Fx.NewTotal()
			end
		end
		t.owner, t.sum = u, 0
		u.total = t
		St.totals[#St.totals + 1] = t
	end
	t.sum = t.sum + dmg
	local text = Theme.Short(t.sum)
	t.label.Text = text
	if #text ~= #t.shown then
		local tpx = Theme.ScaledSize(K.TOTAL_PX, 22)
		t.label.TextSize = tpx
		local w = math.ceil(Theme.Measure(text, "Heading", tpx).X) + 2 * K.TOTAL_PAD
		-- (look review r0: at 1440p the 30 px figure ran over the red lip in the fixed 24 px box) the face holds the
		-- figure's px above its lip, never less than the 1080p chip
		local faceH = math.max(K.TOTAL_H - 2 * K.TOTAL_EDGE, tpx + K.TOTAL_LIP)
		t.chip.Size = UDim2.fromOffset(w, faceH)
		t.gui.Size = UDim2.fromOffset(math.max(220, w + 2 * K.TOTAL_EDGE + 8), faceH + 2 * K.TOTAL_EDGE + 8)
	end
	t.shown = text
	t.gui.Parent = fxFolder()
	t.gui.Adornee = u.root
	-- (bug "damage total covers the pet level card", 2026-11-27: it sat 0.3 studs over the card, so at fighting distance the
	-- 34 px chip covered the 43 px card but for the "L" of "Lv 4") the total stands on its unit's plate in screen px: on the
	-- plate's own anchor, its chip K.TOTAL_GAP px over the plate's top edge (SizeOffset: a share of its own px size, true
	-- at every distance and screen). No plate (a raid boss): over its head as before
	local plate = Fx.PlateOf(u)
	local height, lift, world = Fx.NumberHeight(u) - 0.6, 0, 0
	if plate then
		height = plate.StudsOffset.Y
		lift = plate.Size.Y.Offset / 2 + Theme.ScaledSize(K.TOTAL_GAP, 3) + (t.chip.Size.Y.Offset + 2 * K.TOTAL_EDGE) / 2
	elseif u.isBoss then
		-- (C60 round 2) a boss: on the focus arrow's top (Fx.ArrowTop), the whole chip K.TOTAL_GAP px over it at every
		-- distance. The arrow stands in world studs (Units.UpdateFocus), so the anchor does too: a camera-space StudsOffset
		-- of ~28 studs leans with the camera's tilt and would drift off the arrow
		height, world = 0, Fx.ArrowTop(u)
		lift = Theme.ScaledSize(K.TOTAL_GAP, 3) + (t.chip.Size.Y.Offset + 2 * K.TOTAL_EDGE) / 2
	end
	t.lift = lift
	t.gui.StudsOffsetWorldSpace = Vector3.new(0, world, 0)
	t.gui.StudsOffset = Vector3.new(0, height, 0)
	t.gui.SizeOffset = Vector2.new(0, lift / max(1, t.gui.Size.Y.Offset))
	t.gui.Enabled = true
	t.untilT = os.clock() + K.TOTAL_HOLD
	BattleController._wake()
	return t
end

-- (look review r1, M3: at 844x390 '+18.3K' sat on '+136K'; the pops' rise is in studs, so on a small screen two hits a
-- tempo apart rose less than a line apart) one hit on unit `u`: `dmg` onto its running total and the pop beside it
-- (Fx.Number at `height` over `adornee`). The target's live pops stack in hard steps of K.HIT_STEP screen px (1080p px
-- under Theme.ScaledSize): the newest at the chip, each older one a step higher (its SizeOffset Y), and since an older pop
-- has always risen at least as far, two never share a line at any screen size; past K.HIT_MAX the oldest goes.
-- -> pop, total
function Fx.Pop(u, adornee, height, text, color, px, dmg)
	local total = Fx.Total(u, dmg)
	local pop = Fx.Number(adornee, height, text, color, px)
	if not pop then
		return nil, total
	end
	if total then
		pop.gui.SizeOffset = Vector2.new(K.HIT_SIDE, 0)
		pop.riseK = K.HIT_RISE -- (every pop of the stack the same share: an older one has still risen at least as far)
		-- (bug 2026-11-27: the total stands on the card in px, Fx.Total) the pop keeps its place beside it: 0.6 studs over
		-- the total's anchor, lifted the same px (the stack below adds the lift to its steps)
		pop.base, pop.lift = total.gui.StudsOffset.Y + 0.6, total.lift or 0
		pop.gui.StudsOffset = Vector3.new(pop.jx, pop.base, 0)
		pop.gui.StudsOffsetWorldSpace = total.gui.StudsOffsetWorldSpace -- (C60 round 2: a boss's total stands in world studs)
	end
	if type(u) ~= "table" then
		return pop, total
	end
	-- the target's live pops, newest first (a pooled number reused since, or ended, has left the stack)
	local live = { { n = pop, t0 = pop.t0 } }
	for _, rec in ipairs(u.pops or {}) do
		local n = rec.n
		if n ~= pop and n.t0 == rec.t0 and n.gui.Enabled and n.gui.Adornee == adornee then
			live[#live + 1] = rec
		end
	end
	for i = #live, K.HIT_MAX + 1, -1 do
		local n = live[i].n
		n.t0 = n.t0 - n.life -- ends on the next update
		live[i] = nil
	end
	local step = Theme.ScaledSize(K.HIT_STEP, 22)
	for i, rec in ipairs(live) do
		local g = rec.n.gui
		g.SizeOffset = Vector2.new(g.SizeOffset.X, ((rec.n.lift or 0) + (i - 1) * step) / math.max(1, g.Size.Y.Offset))
	end
	u.pops = live
	return pop, total
end

-- a short white (or tinted) flash on a model (a pooled Highlight)
function Fx.Flash(u, color, dur, fill)
	if not u or not u.model or u.parked then
		return
	end
	local f = u.flash
	if not f then
		f = table.remove(St.flashPool)
		if not f then
			if #St.flashes >= K.MAX_FLASHES then
				return
			end
			f = {
				hl = make("Highlight", {
					Name = "HitFlash",
					DepthMode = "Occluded", -- Enum.HighlightDepthMode.Occluded by name (no flash through the arena walls)
					OutlineTransparency = 1,
					FillTransparency = 1,
					Enabled = false,
				}),
			}
		end
		f.hl.Parent = fxFolder()
		St.flashes[#St.flashes + 1] = f
		u.flash = f
		f.unit = u
	end
	f.t0 = os.clock()
	f.dur = dur or K.FLASH_TIME
	f.fill = fill or K.FLASH_FILL
	f.hl.FillColor = color or COLORS.White
	f.hl.Adornee = u.model
	f.hl.FillTransparency = f.fill
	f.hl.Enabled = true
	BattleController._wake()
end

function Fx.UpdateFlashes(now)
	local list = St.flashes
	local i = 1
	while i <= #list do
		local f = list[i]
		local p = (now - f.t0) / (f.dur or K.FLASH_TIME)
		if p >= 1 or not f.hl.Adornee then
			f.hl.Enabled = false
			f.hl.Adornee = nil
			if f.unit then
				f.unit.flash = nil
				f.unit = nil
			end
			list[i] = list[#list]
			list[#list] = nil
			St.flashPool[#St.flashPool + 1] = f
		else
			f.hl.FillTransparency = f.fill + (1 - f.fill) * p
			i = i + 1
		end
	end
end

-- (hc-melee-fix F10) a hit's flash: a pet's body flashes on every hit; a boss's at most once in BOSS_FLASH_GAP, faint and short (a crowd
-- made it one white strobe), and never over a flash that says something (its wind-up)
function Fx.HitFlash(u, color)
	if not u.isBoss then
		return Fx.Flash(u, color, 0.14, 0.45) -- (hc-melee-swoop: the bitten pet is seen through its flash)
	end
	local now = os.clock()
	if u.flash or (u.hitFlashAt and now - u.hitFlashAt < K.BOSS_FLASH_GAP) then
		return
	end
	u.hitFlashAt = now
	Fx.Flash(u, color, K.BOSS_FLASH_TIME, K.BOSS_FLASH_FILL)
end

----------------------------------------------------------------------
-- Battle record + coordinates
----------------------------------------------------------------------
local function newBattle(payload, battleId)
	local zone = type(payload.Zone) == "table" and payload.Zone or {}
	local cf = zone.CFrame
	if typeof(cf) ~= "CFrame" then
		cf = CFrame.new()
	end
	local size = zone.Size
	local zx = num(zone.X, typeof(size) == "Vector3" and size.X or 60)
	local zz = num(zone.Z, typeof(size) == "Vector3" and size.Z or 60)
	local side = num(payload.Side, 0)
	local spectator = payload.Spectator == true or side == 0
	local B = {
		Id = payload.BattleId or battleId,
		Mode = tostring(payload.Mode or "Duel"),
		Side = side,
		Spectator = spectator,
		Fighter = not spectator,
		ZoneCF = cf,
		ZoneX = zx,
		ZoneZ = zz,
		Names = type(payload.Names) == "table" and payload.Names or {},
		-- Phase 5: the dungeon room's Extra { Floor, Room, Wave, Waves, Name, Boss }
		Dungeon = type(payload.Dungeon) == "table" and payload.Dungeon or nil,
		TimeLimit = num(payload.TimeLimit, 0),
		Level = payload.Level,
		BossId = payload.BossId,
		-- boss raids: "Start".Raid = { Tier, Pocket, BossId, Enraged } (a late joiner comes in enraged)
		Raid = type(payload.Raid) == "table" and payload.Raid or nil,
		-- Phase 4: the Champion Ring's "Start".Ring = { Round, Best, Start, Champion = { PetId, Level, Tier, Boss, Name } }
		Ring = type(payload.Ring) == "table" and payload.Ring or nil,
		Round = num(payload.Round or (type(payload.Ring) == "table" and payload.Ring.Round), 0),
		ringNext = nil, -- a won ring round: { Round, Next, Cash, Xp, Tokens, Record, At } until the next "Start"
		units = {},
		list = {},
		mine = {},
		snaps = {},
		offset = 0,
		haveOffset = false,
		renderT = num(payload.T, 0),
		evq = {},
		fxEv = {}, -- [event] = what AttackFx did with it on arrival (Atk.Arrive / Atk.Result)
		fxHold = {}, -- [unit id] = render-clock time a ranged shot at it lands (Net.Queue / Net.Hold: its next events wait)
		teles = {},
		buildQueue = {},
		-- Phase 5: my team (Start.Team), the lock, the cooldowns (os.clock ready times) and the predictions
		fighterId = nil,
		lives = nil,
		speed = nil, -- { Walk, Run }
		lock = nil,
		cd = { Element = 0, Dash = 0, Swap = 0, Cheer = 0, Retreat = 0, Buff = {} },
		cdLen = { Element = 7, Dash = 2.5, Swap = 10, Cheer = 20, Retreat = 10, Buff = {} },
		cheerUntil = 0, -- wave 6: os.clock time the Cheer up! glow ends
		retreated = false, -- evolved forms: my team is back (Start.Team.Retreated, the Order echoes)
		pending = {},
		ended = false,
		simEnded = false,
		enraged = type(payload.Raid) == "table" and payload.Raid.Enraged == true,
		lethalPending = false, -- a lethal telegraph is up (the enrage pill says DASH!)
		wave = 0,
		folder = nil,
	}
	-- the zone basis, so a zone-local point becomes a world point with plain arithmetic per frame
	local px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	B.basis = { px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
	B.folder = make("Folder", { Name = "Battle_" .. tostring(B.Id) }, battleFolder())
	return B
end

-- zone-local (x, y, z) -> world Vector3
local function worldPoint(B, x, y, z)
	local b = B.basis
	return Vector3.new(b[1] + b[4] * x + b[5] * y + b[6] * z, b[2] + b[7] * x + b[8] * y + b[9] * z, b[3] + b[10] * x + b[11] * y + b[12] * z)
end

-- zone-local position + yaw (0 = facing -Z of the zone) -> world CFrame (one allocation)
local function worldFrame(B, x, y, z, yaw)
	local b = B.basis
	local c, s = cos(yaw), sin(yaw)
	-- R = Z * Ry(yaw): columns of Ry are (c,0,-s), (0,1,0), (s,0,c)
	local m00 = b[4] * c - b[6] * s
	local m01 = b[5]
	local m02 = b[4] * s + b[6] * c
	local m10 = b[7] * c - b[9] * s
	local m11 = b[8]
	local m12 = b[7] * s + b[9] * c
	local m20 = b[10] * c - b[12] * s
	local m21 = b[11]
	local m22 = b[10] * s + b[12] * c
	return CFrame.new(
		b[1] + b[4] * x + b[5] * y + b[6] * z,
		b[2] + b[7] * x + b[8] * y + b[9] * z,
		b[3] + b[10] * x + b[11] * y + b[12] * z,
		m00, m01, m02, m10, m11, m12, m20, m21, m22
	)
end

local function yawToward(dx, dz)
	return atan2(-dx, -dz)
end

----------------------------------------------------------------------
-- Units
----------------------------------------------------------------------
-- the definition PetBuilder draws for a unit (its look from the sim; else its key / pet id)
function Units.Def(info)
	local look = info.look
	local base = nil
	if PetCatalog and type(PetCatalog.Get) == "function" then
		if info.petId then
			local ok, d = pcall(PetCatalog.Get, info.petId)
			base = ok and type(d) == "table" and d or nil
		end
		if not base and type(look) == "table" and look.BodyId then
			local ok, d = pcall(PetCatalog.Get, look.BodyId)
			base = ok and type(d) == "table" and d or nil
		end
	end
	if type(look) == "table" then
		return { Id = tostring(info.key or info.petId or info.id), Rarity = base and base.Rarity or nil, Look = look }
	end
	if PetKeys and type(info.key) == "string" then
		local ok, d = pcall(PetKeys.DefOf, info.key)
		if ok and type(d) == "table" then
			return d
		end
	end
	return base
end

local function isAnimatedPart(part)
	local spec = part:GetAttribute("PB_G")
	if type(spec) ~= "string" or type(part:GetAttribute("PB_Base")) ~= "string" then
		return false
	end
	local kind = string.match(spec, "^[^:]*:([^:]*)")
	return kind ~= "lid"
end

-- welds the static parts to the anchored root once: a pose is then one root CFrame write
local function weldStatic(model, root)
	local inv = root.CFrame:Inverse()
	local identity = CFrame.new()
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part ~= root and part.Anchored and not isAnimatedPart(part) then
			make("Weld", { Name = "BattleWeld", Part0 = root, Part1 = part, C0 = inv * part.CFrame, C1 = identity }, part)
			part.Anchored = false
		end
	end
	root.Anchored = true
end

function Units.Add(B, info)
	if type(info) ~= "table" then
		return nil
	end
	local id = tonumber(info.id)
	if not id then
		return nil
	end
	local u = B.units[id]
	if u then
		u.info = info
		u.fxLook = nil -- (Atk.Look reads the new info)
		return u
	end
	local me = myUserId()
	local side = num(info.side, 2)
	local mine = B.Fighter and info.owner == me
	local ally
	if B.Fighter then
		ally = side == B.Side
	else
		ally = side == 1
	end
	u = {
		id = id,
		info = info,
		side = side,
		owner = info.owner,
		slot = num(info.slot, 0),
		kind = tostring(info.kind or "Pet"),
		name = tostring(info.name or "Pet"),
		element = info.element,
		elements = type(info.elements) == "table" and info.elements or { info.element },
		maxHp = max(1, num(info.maxHp, 100)),
		level = num(info.level, 1),
		tier = info.tier,
		scale = num(info.scale, 1),
		ranged = info.ranged == true,
		range = num(info.range, 0),
		radius = num(info.radius, 1.8),
		special = type(info.special) == "table" and info.special or nil,
		isBoss = info.kind == "Boss",
		bossId = info.boss,
		-- Phase 4: the stored evolution stage (the model and the card's stars), own pets' XP (the card's XP row), the
		-- ring champion's crown
		evo = clamp(floor(num(info.evo, 0)), 0, 2),
		xp = tonumber(info.xp),
		xpNext = tonumber(info.xpNext),
		crowned = info.crowned == true,
		-- Phase 5: a player team's bench (the static slot of a helper), its role, buff and element attack
		bench = tonumber(info.bench),
		benched = tonumber(info.bench) ~= nil,
		role = info.role,
		lives = nil,
		windup = false,
		mine = mine,
		ally = ally,
		x = 0,
		z = 0,
		seen = false,
		yaw = 0,
		hp = max(1, num(info.maxHp, 100)),
		state = 0,
		meter = 0,
		shield = 0,
		phase = math.random() * TAU,
		animOpts = { Flap = 1, Excited = 0 },
		bossOpts = { CFrame = nil, Progress = 0, Attack = nil, Enraged = false },
		pose = "Idle",
		poseAt = 0,
		poseDur = 0,
	}
	B.units[id] = u
	B.list[#B.list + 1] = u
	if u.isBoss then
		B.boss = u
	end
	if mine and u.slot >= 1 and u.slot <= 4 then
		B.mine[u.slot] = u
	end
	B.buildQueue[#B.buildQueue + 1] = u
	return u
end

-- a Spawn / Wave event's unit infos (server order: they may come after "Start"); a new unit whose info says Arrive > 0
-- (seconds) arrives: EvolutionFx.Arrive at its spot, the model hidden until the flash, then a hop (Units.Arrival)
function Units.AddList(B, list)
	for _, info in ipairs(type(list) == "table" and list or {}) do
		local known = type(info) == "table" and B.units[tonumber(info.id) or -1] ~= nil
		local u = Units.Add(B, info)
		if u and not known then
			local arrive = type(info) == "table" and tonumber(info.Arrive or info.arrive) or nil
			if arrive and arrive > 0 and not u.mine then
				u.arrive = min(arrive, 4)
			end
		end
	end
end

function Units.Destroy(u)
	if u.arriveFx then
		if not u.arriveFx.Done then
			pcall(u.arriveFx.Stop)
		end
		u.arriveFx = nil
	end
	if u.flash then
		u.flash.hl.Adornee = nil
	end
	Cards.Free(u)
	for _, key in ipairs({ "shieldPart", "icePart", "focusMark" }) do
		local p = u[key]
		if p then
			pcall(p.Destroy, p)
			u[key] = nil
		end
	end
	if u.model then
		pcall(u.model.Destroy, u.model)
	end
	u.model = nil
	u.root = nil
	u.bar = nil
	u.gone = true
end

function Units.Remove(B, id)
	local u = B.units[id]
	if not u then
		return
	end
	B.units[id] = nil
	for i, v in ipairs(B.list) do
		if v == u then
			table.remove(B.list, i)
			break
		end
	end
	for slot, v in pairs(B.mine) do
		if v == u then
			B.mine[slot] = nil
		end
	end
	if B.boss == u then
		B.boss = nil
	end
	for i, w in ipairs(B.walls or {}) do
		if w == u.wall then
			table.remove(B.walls, i) -- (hc-pets1: its place is free)
			break
		end
	end
	Atk.Cancel(u.id) -- its own attack effects and its pose end with it
	Units.Destroy(u)
end

-- the pixel HP bar above a unit (no text: World text rule only covers text)
local function addBar(u, adornee, height)
	local color = u.mine and COLORS.Mine or (u.ally and COLORS.Ally or COLORS.Enemy)
	local w, h = Theme.ScaledSize(74, 50), Theme.ScaledSize(11, 8)
	local gui = make("BillboardGui", {
		Name = "HpBar",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Adornee = adornee,
		Size = UDim2.fromOffset(w, h),
		StudsOffset = Vector3.new(0, height, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = K.BAR_DISTANCE,
	})
	-- (world signs kit-b, audit item 31: the rounded navy track went) a square sunk well (the Well face) in a mitred wood
	-- edge, inset by that edge (drawn outside it) so the billboard keeps it, its WellEdge lip along the bottom; the fill a
	-- square block over it (its size stays the caller's: UDim2.new(frac, -2, 1, -2) at 1, 1) with its own lip: the ink at
	-- 0.68 over the fill's colour, which is exactly WorldTag.LipOf(that colour) and follows a recolour of the fill. The
	-- bar's weight is SignKit's Micro (the kit's one weight for a bar on a world billboard: PetCard's HP row)
	local WorldTag = require(Shared:WaitForChild("WorldTag"))
	local micro = SignKit.Sizes.Micro
	local edge, lip = micro.Edge, micro.Lip
	local back = make("Frame", {
		Name = "Back",
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.new(1, -2 * edge, 1, -2 * edge),
		BorderSizePixel = 0,
	}, gui)
	WorldTag.Block(back, SIGN.Well, SIGN.WellEdge, SIGN.Wood, edge, lip)
	local fill = make("Frame", {
		Name = "Fill",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = back.ZIndex + 1,
	}, back)
	make("Frame", {
		Name = "Lip",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, lip),
		BackgroundColor3 = SIGN.Text,
		BackgroundTransparency = 0.68,
		BorderSizePixel = 0,
		ZIndex = fill.ZIndex,
	}, fill)
	gui.Parent = u.model
	u.bar = gui
	u.barFill = fill
	u.barFrac = 1
end
Units._AddBar = addBar -- TESTS ONLY (tools/smoke_p3_battleclient.lua: the fallback bar's kit look, a build without PetCard)

-- builds one unit's model (pcall'd by the caller)
local function buildUnit(B, u)
	if u.isBoss then
		local BB = lazyBoss()
		if not BB then
			error("BossBuilder is missing")
		end
		local cf = worldFrame(B, u.x, 0, u.z, u.yaw)
		-- a raid boss wears its fight's tier: colours, size (as the sim's radius grows), aura (none on Graphics Low)
		local tier = B.Raid and B.Raid.Tier or nil
		local model = BB.Build(u.bossId, { Detail = "High", CFrame = cf, Tier = tier, NoAura = tier ~= nil and Me.LowGraphics() })
		if not model then
			error("BossBuilder.Build returned nil for " .. tostring(u.bossId))
		end
		local okH, h = pcall(BB.GetHeight, model)
		u.height = (okH and num(h, 20)) or 20
		u.model = model
		u.root = model.PrimaryPart or model:FindFirstChild("Root")
		model.Parent = B.folder
		if B.enraged then
			pcall(BB.SetEnraged, model, true)
		end
		return
	end
	if not PetBuilder then
		error("PetBuilder is missing")
	end
	local def = Units.Def(u.info)
	if not def then
		error("no definition for unit " .. tostring(u.id))
	end
	if u.crowned then
		def = Ring.Crowned(def) -- the ring champion wears PetBuilder's voxel crown
	end
	-- evolved units use the Low evolved form (within the petEvoLow / petEvo2Low budgets), like evolved followers;
	-- Phase 5 (10.3): my fighter High, my helpers Low (a helper swapped in is rebuilt at High: Units.Rebuild)
	-- (fix round 2, I2-b) a held auto-swap's incoming pet (unbenchAt) is my next fighter: High while it waits
	local detail = (u.mine and u.evo == 0 and (not u.benched or u.unbenchAt ~= nil)) and "High" or "Low"
	-- dungeon enemies wear the Wild look (contract 5.6 / C13): darker, tinted toward the floor's element, Neon eyes
	local wild = nil
	if u.info.wild and not u.ally then
		local c = elementColor((B.Dungeon and B.Dungeon.Element) or u.element)
		wild = { Tint = Theme.Darken(c, 0.35), Eyes = Theme.Lighten(c, 0.15) }
	end
	-- (hc-pets1, owner word 69) a player's pets are drawn smaller in the Dungeon (Config.Pets.Dungeon); enemies are not
	local scale = K.PET_SCALE * u.scale
	local id = tostring(u.info.key or u.info.petId) .. "|" .. u.evo
	if B.Mode == "Dungeon" and type(u.owner) == "number" then
		if not Mods.Space.Known(id) then
			local probe = PetBuilder.Build(def, { Scale = 1, Detail = "Low", Evolved = u.evo > 0 and u.evo or nil })
			Mods.Space.Look(id, probe, 1)
			probe:Destroy()
		end
		scale = Mods.Space.RunScale(Mods.Space.Known(id).Big, scale)
	end
	local model = PetBuilder.Build(def, { Scale = scale, Detail = detail, Evolved = u.evo > 0 and u.evo or nil, Wild = wild })
	u.look, u.drawScale = type(u.owner) == "number" and Mods.Space.Look(id, model, scale) or nil, scale
	local root = model.PrimaryPart or model:FindFirstChild("Body")
	if not root or not root:IsA("BasePart") then
		model:Destroy()
		error("pet model without a root")
	end
	local okSize, size = pcall(model.GetExtentsSize, model)
	u.height = (okSize and typeof(size) == "Vector3") and size.Y or 3.5
	Units.Stand(u, model)
	-- weld at the built pose FIRST, then move: a pose is one root CFrame write from here on
	local okWeld = pcall(weldStatic, model, root)
	u.rigid = okWeld
	-- the parts PetBuilder.Animate poses (still anchored after the weld): moved with the root on a strided frame
	u.loose = {}
	u.looseBuf = {}
	if okWeld then
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part ~= root and part.Anchored then
				u.loose[#u.loose + 1] = part
			end
		end
	end
	local cf = worldFrame(B, u.x, u.centerY, u.z, u.yaw)
	if okWeld then
		root.CFrame = cf
	else
		pcall(model.PivotTo, model, cf)
	end
	local old = u.model
	u.model = model
	u.root = root
	u.folder = B.folder
	u.detail = detail
	model.Name = "Unit_" .. tostring(u.id)
	model:SetAttribute("BC_Evo", u.evo)
	model:SetAttribute("BC_Detail", detail)
	if old then
		-- a rebuild (a helper that became my fighter): the card moves over, the old model goes
		u.rebuild = nil
		if u.card and u.card.Gui then
			u.card.Gui.Parent = model
			pcall(u.card.SetAdornee, u.card, root, (u.height or 3) / 2 + 0.9)
		end
		if u.flash then
			u.flash.hl.Adornee = nil
		end
		pcall(old.Destroy, old)
		u.parked = false
	else
		Cards.Add(B, u, root)
	end
	model.Parent = B.folder
end

-- my new fighter (a swap) is drawn at High detail: rebuilt by the build queue under its time budget
function Units.Rebuild(B, u)
	if u and u.model and u.detail == "Low" and u.evo == 0 and not u.isBoss and not u.rebuild then
		u.rebuild = true
		B.buildQueue[#B.buildQueue + 1] = u
	end
end

-- (hc-melee-fix F3: "pets float, big ones a lot": 0.8 to 2.8 studs) how high a pet's root stands: HOVER from its lowest body point (half
-- the whole box counted the halo, wings and aura over it as if they were legs), and the scale its poses are drawn at
function Units.Stand(u, model)
	local rec = Mods.Body.Of(model)
	local was = u.centerY
	u.down = rec and rec.Down * rec.Scale or (u.height or 3.5) / 2
	u.centerY = u.down + K.HOVER
	if was and u.drawn then
		u.drawn = u.drawn + Vector3.new(0, u.centerY - was, 0) -- (at once: mine eases to its place)
	end
	u.pbScale = rec and rec.Scale or num(model:GetAttribute("PB_Scale"), K.PET_SCALE * u.scale) -- (the pose body offsets are studs at scale 1)
end

-- (evolved forms) a Rally's bigger pet (AttackFx Hooks.AuraScale, k = 1: its size again): Model:ScaleTo x k over the size it had. A look only: the unit's radius, range and hitboxes are the sim's
function Units.AuraScale(u, k)
	local m = u.model
	if not m or u.gone then
		u.auraBase = nil
		return
	end
	if k == 1 then
		if u.auraBase then
			pcall(m.ScaleTo, m, u.auraBase)
			u.auraBase = nil
			Units.Stand(u, m)
		end
		return
	end
	if not u.auraBase then
		local ok, s = pcall(m.GetScale, m)
		u.auraBase = (ok and tonumber(s)) or 1
	end
	pcall(m.ScaleTo, m, u.auraBase * k)
	Units.Stand(u, m) -- (hc-melee-fix: it grows up from the floor, not into it)
end

-- Phase 6 (runtime-pets): when MeshLibrary makes a pet's Blender mesh keys usable here (PetBuilder.MeshVersion
-- changes), its Part-built units are queued for a rebuild as mesh pets (KO'd / parked ones stay as they are)
function Units.MeshSweep(B)
	local ver = PetBuilder.MeshVersion()
	if ver == B.meshVer then
		return
	end
	B.meshVer = ver
	local ids = {}
	for id in pairs(B.units) do
		ids[#ids + 1] = id
	end
	table.sort(ids, function(a, b)
		return tostring(a) < tostring(b)
	end)
	for _, id in ipairs(ids) do
		local u = B.units[id]
		if u.model and not u.isBoss and not u.rebuild and not u.parked and not u.gone and PetBuilder.NeedsMeshRebuild(u.model) then
			u.rebuild = true
			B.buildQueue[#B.buildQueue + 1] = u
		end
	end
	-- the helpers' portraits (ViewportFrames) too
	for _, H in ipairs(Hud.helpers or {}) do
		if H.unit and H.model and PetBuilder.NeedsMeshRebuild(H.model) then
			H.built = false
			pcall(Hud.Portrait, H, H.unit)
		end
	end
end

function Units.BuildPending(B)
	if PetBuilder and PetBuilder.MeshVersion and B.units then
		Units.MeshSweep(B)
	end
	local q = B.buildQueue
	if #q == 0 then
		return
	end
	local t0 = os.clock()
	local built = 0
	while #q > 0 and built < K.BUILD_MAX do
		if built > 0 and os.clock() - t0 > K.BUILD_BUDGET then
			break
		end
		local u = table.remove(q, 1)
		if u.benched and not u.mine and not u.isBoss and not u.unbenchAt then
			u.needBuild = true -- another player's helper: not drawn while it sits on the bench
		elseif not u.gone and (not u.model or u.rebuild) then
			local ok, err = pcall(buildUnit, B, u)
			if not ok then
				warnOnce("build_" .. tostring(u.kind) .. tostring(u.info and (u.info.key or u.info.boss)), "could not build unit " .. tostring(u.name) .. ": " .. tostring(err))
				u.failed = true
			end
			built = built + 1
			St.perf.builds = St.perf.builds + 1
		end
	end
end

-- a pet's KO: poof, then the model is parked until the end
local function parkUnit(u, parked)
	if not u.model then
		return
	end
	if parked and not u.parked then
		u.parked = true
		u.model.Parent = nil
	elseif not parked and u.parked then
		u.parked = false
		u.model.Parent = u.folder or u.model.Parent
	end
end

function Units.SetPose(u, pose, dur, attackId)
	u.pose = pose
	u.poseAt = os.clock()
	u.poseDur = dur or 0
	if attackId then
		u.attackId = attackId
	end
end

-- per-frame update of one unit (position from the snapshots, facing, lunge / hop, animation)
local function updateUnit(B, u, now, dt, sa, sb, alpha, animate)
	return Units.Update(B, u, now, dt, sa, sb, alpha, animate)
end

function Units.Update(B, u, now, dt, sa, sb, alpha, animate)
	local a = sa and sa.Units[u.id]
	local b = sb and sb.Units[u.id]
	local x, z = u.x, u.z
	if type(a) == "table" and type(b) == "table" then
		x = a.x + (b.x - a.x) * alpha
		z = a.z + (b.z - a.z) * alpha
	elseif type(a) == "table" then
		x, z = a.x, a.z
	elseif type(b) == "table" then
		x, z = b.x, b.z
	end
	local d = (alpha >= 0.5 and type(b) == "table" and b) or (type(a) == "table" and a) or (type(b) == "table" and b) or nil
	if d then
		local hp, state, owedShield = num(d.hp, u.hp), num(d.state, u.state), 0
		if u.owed then
			hp, state, owedShield = Units.Owed(u, hp, state, (d == b) and sb.T or sa.T, now) -- (hc-melee-fix F6: hits that have not landed on the screen)
		end
		-- (Task 11b) a late Special's hit (or a caster's last gasp) not landed yet: the drawn HP never drops under its
		-- hold and the unit is not drawn down before it (Units.Hold); the snapshots already carry the new HP
		if u.holdUntil then
			if now < u.holdUntil then
				if u.holdHp and hp < u.holdHp then
					hp = u.holdHp
				end
				if state == S_DOWN then
					state = u.holdState or STATES.Idle or 0
				end
			else
				Units.Unhold(u)
			end
		end
		u.hp = hp
		u.state = state
		u.target = d.target
		u.meter = num(d.meter, 0)
		u.shield = num(d.shield, 0) + owedShield
		-- Phase 5: the team's lives, the wind-up bit, the bench
		if d.lives ~= nil then
			u.lives = num(d.lives, u.lives)
		end
		local winding = d.windup == true
		if winding and not u.windup and not u.ally then
			Fx.Flash(u, COLORS.Windup, K.WINDUP_FLASH) -- the dash cue
		end
		if winding and not u.windup then
			u.windAt = now -- (the held Windup pose gathers from here: Atk.PoseOf)
		end
		u.windup = winding
		local onBench = u.state == S_BENCHED
		local benched = onBench
		-- (fix round 2, I2-b) the incoming pet of a held auto-swap stays on the bench until its Swap plays (the handler
		-- unbenches it; UNBENCH_SLACK is the fall-back): another player's is built meanwhile, still parked
		if u.unbenchAt then
			if now < u.unbenchAt then
				benched = true
			else
				u.unbenchAt = nil
			end
		end
		if benched ~= u.benched then
			u.benched = benched
		end
		if not onBench and not u.model and u.needBuild and not u.failed then
			u.needBuild = nil
			B.buildQueue[#B.buildQueue + 1] = u
		end
		if u.mine and d.lives ~= nil and B.Fighter and not benched and (B.fighterId == nil or u.id == B.fighterId) then
			B.lives = u.lives -- (only the fighter's record carries the team's lives)
		end
	end
	x, z = num(x, u.x), num(z, u.z)
	local mx, mz = x - u.x, z - u.z
	if not u.seen then
		u.seen = true
		mx, mz = 0, 0
		-- face the floor centre at first
		u.yaw = yawToward(-x, -z)
	end
	u.x, u.z = x, z
	if u.arrive and Units.Arrival(B, u, now) then
		return -- still arriving: the model stays hidden until the flash
	end
	if not u.model then
		return
	end
	if u.benched and not u.mine and not u.isBoss then
		parkUnit(u, true) -- another player's helper is not drawn (B3)
		return
	end
	local down = u.state == S_DOWN or u.hp <= 0
	if u.isBoss then
		Units.UpdateBoss(B, u, now, down, dt)
		return
	end
	if u.card and (u.cardHp ~= u.hp or u.cardMeter ~= u.meter or u.cardLives ~= u.lives) then
		Cards.Live(u) -- only when the snapshot changed the HP / meter (at most 10 Hz), never a write per frame
	end
	-- downed pets: poof once, then park (AttackFx's Ko: the poof played, the pet tumbles and lies until KO_PARK_FX)
	if down then
		if not u.downAt then
			u.downAt = now
			if not u.poofed then
				u.poofed = true
				local pos = (u.koAt and u.root) and u.root.Position or worldPoint(B, x, u.centerY or 1.5, z) -- (hc-melee-swoop: it falls where its dive was)
				Fx.Burst(pos, Color3.fromRGB(236, 240, 250), 12, 9, 0.5, 0.6, { color2 = elementColor(u.element), alpha = 0.05 })
			end
		end
		if now - u.downAt >= (u.koAt and K.KO_PARK_FX or K.KO_PARK) then
			parkUnit(u, true)
		end
		if not u.koAt or u.parked then
			return
		end
	else
		-- AttackFx's Ko plays when the KO event ARRIVES, before the render clock draws the pet down: only a pet that was
		-- drawn down and is up again (a revive), or a KO no snapshot confirmed within KO_CONFIRM, ends its Ko pose
		if u.koAt and (u.downAt or now > u.koAt + K.KO_CONFIRM) then
			u.koAt = nil
			u.poofed = nil
			Atk.Cancel(u.id)
		end
		if u.downAt or u.parked then
			u.downAt = nil
			u.poofed = nil -- (up again: its next KO poofs)
			parkUnit(u, false)
		end
	end
	u.accDt = (u.accDt or 0) + dt
	-- (hc-build3: also after the End, until the floor goes: a pet that is down lies where it fell, the others stay beside me. The server's spot is
	-- up to FightShift off a fighter, and its bench spot 9 to 15 studs off a helper: both jumped there when a room was won)
	if u.mine and B.Fighter then
		u.accDt = 0
		return Me.Draw(B, u, now, dt, x, z) -- my fighter at my shoulder, my helpers behind me
	end
	if u.parked then
		return
	end
	-- every frame: the root (interpolated position + facing), so a far / crowded pet never stutters; the stride
	-- (animate = false) only skips the pose work (PetBuilder.Animate), its loose parts ride along (Units.CarryLoose)
	if animate then
		u.posed = true
	end
	u.accDt = 0
	-- facing: the target while fighting, else the way it moves
	local want = nil
	local tgt = u.target and B.units[u.target]
	if tgt and (u.state == S_ATTACKING or u.state == S_CASTING or mx * mx + mz * mz < 0.0004) then
		want = yawToward(tgt.x - x, tgt.z - z)
	elseif mx * mx + mz * mz > 0.0004 then
		want = yawToward(mx, mz)
	end
	-- (hc-melee-fix) on its run it looks at the body it will bite
	local fx, fz = Atk.FaceAt(u)
	if fx and (u.root.CFrame.X - fx) ^ 2 + (u.root.CFrame.Z - fz) ^ 2 > 0.25 then
		local b = B.basis
		local at = worldPoint(B, x, 0, z)
		want = yawToward(fx - at.X - (u.keepX or 0), fz - at.Z - (u.keepZ or 0)) - atan2(b[6], b[12])
	end
	if want and u.state ~= S_STUNNED then
		local k = 1 - exp(-K.FACE_RATE * dt)
		u.yaw = u.yaw + wrapAngle(want - u.yaw) * k
	end
	-- lunge / recoil / hop
	local ox, oz, oy = 0, 0, 0
	if u.lungeAt then
		local p = (now - u.lungeAt) / K.LUNGE_TIME
		if p >= 1 then
			u.lungeAt = nil
		elseif not u.lungeFx then -- (AttackFx's Strike pose replaces the lunge / recoil of an attack it played)
			local amt = sin(p * pi) * (u.ranged and -K.RECOIL_DIST or K.LUNGE_DIST)
			ox, oz = u.lungeX * amt, u.lungeZ * amt
		end
	end
	if u.hopAt then
		local p = (now - u.hopAt) / K.HOP_TIME
		if p >= 1 then
			u.hopAt = nil
		elseif p > 0 then
			oy = sin(p * pi) * K.HOP_HEIGHT
		end
	end
	if u.hurtAt then
		local p = (now - u.hurtAt) / 0.18
		if p >= 1 then
			u.hurtAt = nil
		elseif not u.hurtFx then -- (AttackFx's Hurt pose replaces the nudge)
			local amt = sin(p * pi) * 0.3
			ox, oz = ox + (u.hurtX or 0) * amt, oz + (u.hurtZ or 0) * amt
		end
	end
	if u.dashAt then
		local amt = K.DASH_DIST * Me.DashAmount(u, now)
		ox, oz = ox + (u.dashX or 0) * amt, oz + (u.dashZ or 0) * amt
	end
	local bob = 0
	local stunned = u.state == S_STUNNED or down
	if not stunned then
		bob = sin(now * 3.1 + u.phase) * K.BOB
	end
	if u.windup and not Atk.Drives(u) then
		oy = oy - 0.35 -- the wind-up crouch (Winding: the dash cue; AttackFx shows its held Windup pose instead)
	end
	local cf = worldFrame(B, x + ox, (u.centerY or 1.5) + bob + oy, z + oz, u.yaw)
	if type(u.owner) == "number" then
		cf = Units.Keep(u, worldPoint(B, x, 0, z), cf, now, dt)
	end
	local pose, body = Atk.PoseOf(u, now, down, false, animate, cf.Position, cf)
	if body then
		cf = cf * body
	end
	if u.rigid then
		if not animate or u.animBroken or not PetBuilder then
			Units.CarryLoose(u, cf) -- no Animate this frame: the wings / animated parts keep their pose on the root
		end
		u.root.CFrame = cf
	else
		pcall(u.model.PivotTo, u.model, cf)
	end
	Atk.Shade(B, u, cf)
	if animate and PetBuilder and not u.animBroken then
		local opts = u.animOpts
		opts.Flap = stunned and 0 or ((u.state == S_DASHING or mx * mx + mz * mz > 0.0004) and 1.8 or 1)
		opts.Excited = u.windup and 1 or ((u.state == S_ATTACKING or u.state == S_CASTING) and 0.6 or 0)
		opts.Pose = pose
		local ok = pcall(PetBuilder.Animate, u.model, now + u.phase, opts)
		if not ok then
			u.animBroken = true
		end
	end
	-- the HP bar (only when it changes)
	local frac = clamp(u.hp / u.maxHp, 0, 1)
	if u.barFill and abs(frac - (u.barFrac or -1)) > 0.004 then
		u.barFrac = frac
		u.barFill.Size = UDim2.new(max(frac, 0.02), -2, 1, -2)
	end
	-- shield cube and ice crystals follow the unit
	Units.UpdateStatus(B, u, now, cf)
end

-- a strided frame (no PetBuilder.Animate): the root moves to cf and the anchored animated parts (wings, tails...) move
-- rigidly with it, keeping their last pose (one BulkMoveTo, a reused buffer: no table per frame)
function Units.CarryLoose(u, cf)
	local list = u.loose
	local n = list and #list or 0
	if n == 0 then
		return
	end
	local delta = cf * u.root.CFrame:Inverse()
	local buf = u.looseBuf
	for i = 1, n do
		buf[i] = delta * list[i].CFrame
	end
	local ok = pcall(workspace.BulkMoveTo, workspace, list, buf, Enum.BulkMoveMode.FireCFrameChanged)
	if not ok then
		for i = 1, n do
			list[i].CFrame = buf[i]
		end
	end
end

-- client/Controllers/EvolutionFx (the arrival effect); nil when missing
function Units.EvoFx()
	if Mods.Evo == nil then
		Mods.Evo = optional(script.Parent, "EvolutionFx") or false
	end
	local m = Mods.Evo
	return (m and type(m.Arrive) == "function") and m or nil
end

-- dungeon fixes (decision 3): an arriving enemy (Units.AddList, info Arrive > 0). Its first frame with a position
-- starts EvolutionFx.Arrive at its spot (effects only: rune ring, pillar, flash, sparkles, shock ring, sparks; Low
-- graphics = flash + ring); the model stays out of the world until the flash, then pops in with a hop. The server
-- keeps it inert and unhittable meanwhile (arriveUntil). -> true while the model is hidden (skip the frame)
function Units.Arrival(B, u, now)
	if u.isBoss then
		u.arrive = nil
		return false
	end
	if not u.arriveFx and not u.arriveShown then
		local fx = Units.EvoFx()
		local h = u.height or (3.2 * u.scale * K.PET_SCALE)
		local c = elementColor((B.Dungeon and B.Dungeon.Element) or u.element)
		local ok, handle = false, nil
		if fx then
			ok, handle = pcall(fx.Arrive, worldFrame(B, u.x, u.centerY or (h / 2 + K.HOVER), u.z, 0), {
				Parent = fxFolder(),
				Colors = { c, Theme.Lighten(c, 0.55) },
				Height = h,
				Radius = max(1, u.radius),
				Ground = worldPoint(B, u.x, 0, u.z).Y,
				Seconds = u.arrive,
				OnFlash = function()
					u.arriveShown = true
				end,
			})
		end
		if not ok or type(handle) ~= "table" then
			u.arrive = nil -- no effect module: the pet is simply there
			return false
		end
		u.arriveFx = handle
		St.arrivals = (St.arrivals or 0) + 1
	end
	if not u.arriveShown then
		u.hidden = true
		if u.model and u.model.Parent then
			u.model.Parent = nil
		end
		return true
	end
	-- the flash: the pet pops in
	u.arrive = nil
	u.hidden = nil
	if u.model and not u.model.Parent and not u.parked then
		u.model.Parent = u.folder or B.folder
	end
	u.hopAt = now
	return false
end

-- Phase 6: the Blender fx meshes (fx_shield / fx_ice / fx_arrow, creatures class) once they are usable on this
-- device: Units.FxMesh(key, scale) -> the MeshParts of a fresh rootless Assemble (sorted by name, Anchored, no
-- collisions) or nil (= the Part build). Same slot names and the same per-frame CFrame code either way.
function Units.FxMesh(key, scale)
	if Mods.Mesh == nil then
		Mods.Mesh = optional(Shared, "MeshLibrary") or false
	end
	local ML = Mods.Mesh
	if not ML or type(ML.Active) ~= "function" or not ML.Active() or not ML.IsReady(key) then
		return nil
	end
	local ok, model = pcall(ML.Assemble, key, nil, { Scale = scale or 1 })
	if not ok or typeof(model) ~= "Instance" then
		return nil
	end
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			parts[#parts + 1] = d
		end
	end
	table.sort(parts, function(a, b)
		return a.Name < b.Name
	end)
	for _, d in ipairs(parts) do
		d.Parent = nil
		d.Anchored = true
		d.CanCollide = false
		d.CanQuery = false
		d.CanTouch = false
		d.CastShadow = false
	end
	model:Destroy()
	if #parts == 0 then
		return nil
	end
	return parts
end

-- shield bubble (while the snapshot reports a shield) and ice (while stunned)
function Units.UpdateStatus(B, u, now, cf)
	local h = u.height or 3
	if u.shield > 0 then
		local p = u.shieldPart
		if not p then
			local mesh = Units.FxMesh("fx_shield")
			if mesh then
				-- the voxel bubble: one MeshPart sized like the Part cube (MeshPart.Size scales the mesh)
				p = mesh[1]
				p.Name = "ShieldCube"
				p.Size = Vector3.new(h * 1.25, h * 1.15, h * 1.25)
				p.Color = COLORS.Shield
				for i = 2, #mesh do
					mesh[i]:Destroy()
				end
				p.Parent = u.model
				u.shieldPart = p
			end
		end
		if not p then
			p = make("Part", {
				Name = "ShieldCube",
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
				Material = Enum.Material.ForceField,
				Color = COLORS.Shield,
				Transparency = 0,
				Size = Vector3.new(h * 1.25, h * 1.15, h * 1.25),
			}, u.model)
			u.shieldPart = p
		end
		p.CFrame = cf * CFrame.Angles(0, now * 0.8, 0)
	elseif u.shieldPart then
		u.shieldPart:Destroy()
		u.shieldPart = nil
	end
	local iced = u.state == S_STUNNED or (u.iceUntil and now < u.iceUntil)
	if iced then
		local p = u.icePart
		if not p then
			p = make("Model", { Name = "Ice" }, u.model)
			for i = 1, 5 do
				local a = (i / 5) * TAU
				local s = h * (0.28 + 0.06 * (i % 3))
				-- Phase 6: a Blender ice crystal (fx_ice, 1.1 tall) when ready: its main part is the "Crystal" the
				-- per-frame code moves, the light core rides on it (welded child, also named Crystal)
				local mesh = Units.FxMesh("fx_ice", s * 1.4 / 1.1)
				if mesh then
					local main = mesh[1]
					main.Name = "Crystal"
					main:SetAttribute("Angle", a)
					for k = 2, #mesh do
						local c = mesh[k]
						c.Name = "Crystal"
						c.Anchored = false
						c.Massless = true
						local weld = make("WeldConstraint", { Part0 = main, Part1 = c }, c)
						weld.Name = "IceWeld"
						c.Parent = main
					end
					main.Parent = p
				end
				if not mesh then
					make("Part", {
						Name = "Crystal",
						Anchored = true,
						CanCollide = false,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
						Material = Enum.Material.Glass,
						Color = COLORS.Ice,
						Transparency = 0.35,
						Size = Vector3.new(s * 0.45, s * 1.4, s * 0.45),
					}, p):SetAttribute("Angle", a)
				end
			end
			u.icePart = p
		end
		local r = (u.radius or 1.8) * 0.75 * (u.drawScale and u.drawScale / u.scale or K.PET_SCALE) * 0.6
		for _, c in ipairs(p:GetChildren()) do
			local a = c:GetAttribute("Angle") or 0
			c.CFrame = cf * CFrame.new(cos(a) * r, -h * 0.25, sin(a) * r) * CFrame.Angles(0.35 * cos(a), a, 0.35 * sin(a))
		end
	elseif u.icePart then
		u.icePart:Destroy()
		u.icePart = nil
	end
end

-- the raid boss: BossBuilder poses on the interpolated position
function Units.UpdateBoss(B, u, now, down, dt)
	local BB = lazyBoss()
	if not BB then
		return
	end
	local tgt = u.target and B.units[u.target]
	local want = nil
	if u.faceX then
		want = yawToward(u.faceX - u.x, u.faceZ - u.z)
	elseif tgt then
		want = yawToward(tgt.x - u.x, tgt.z - u.z)
	end
	if want and not down then
		u.yaw = u.yaw + wrapAngle(want - u.yaw) * (1 - exp(-3 * (dt or 0.016)))
	end
	local pose = u.pose
	local progress = 0
	if down then
		if pose ~= "Down" then
			Units.SetPose(u, "Down", 1.6)
			pose = "Down"
		end
	end
	if u.poseDur > 0 then
		progress = clamp((now - u.poseAt) / u.poseDur, 0, 1)
		if progress >= 1 and pose ~= "Down" and pose ~= "Windup" then
			Units.SetPose(u, "Idle", 0)
			pose = "Idle"
			u.faceX, u.faceZ = nil, nil
		end
	end
	if pose == "Windup" and u.windupAt then
		progress = clamp((B.renderT - u.windupFrom) / max(0.1, u.windupAt - u.windupFrom), 0, 1)
	end
	local opts = u.bossOpts
	opts.CFrame = worldFrame(B, u.x, 0, u.z, u.yaw)
	opts.Progress = progress
	opts.Attack = u.attackId
	opts.Enraged = B.enraged
	local ok, err = pcall(BB.Animate, u.model, pose, now, opts)
	if not ok then
		warnOnce("bossanim", "BossBuilder.Animate failed: " .. tostring(err))
	end
end

-- the world point of a unit's body centre (effects, numbers)
local function unitCenter(B, u)
	if u.mine and u.drawn and B.Fighter and not u.parked then
		return u.drawn -- my fighter / helpers are drawn at my character, not at the server spot
	end
	local y = u.isBoss and (u.height or 20) * 0.55 or (u.centerY or 1.5)
	local p = worldPoint(B, u.x, y, u.z)
	return u.keepX and p + Vector3.new(u.keepX, 0, u.keepZ) or p
end

----------------------------------------------------------------------
-- Phase 5 (4.7 Models): my fighter at my character's shoulder, my helpers behind me, the camera shake
----------------------------------------------------------------------
-- the character's HumanoidRootPart (nil without one)
function Me.Root()
	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and root.Parent then
		return root
	end
	return nil
end

-- a zone-local direction (x, z) as a world vector (the zone's rotation)
local function zoneDir(B, x, z)
	local b = B.basis
	return Vector3.new(b[4] * x + b[6] * z, b[7] * x + b[9] * z, b[10] * x + b[12] * z)
end

-- the frame-rate independent share of a per-60-Hz-frame lerp
local function lerpShare(perFrame, dt)
	return 1 - (1 - perFrame) ^ (clamp(dt, 0, 0.25) * 60)
end

-- (hc-pets1) the place beside me where a pet that does not fight rests: `angle` from the way my camera looks, its
-- edge Space.Gap clear of my body, turned away from a wall. -> the way there (x, z, a unit vector), the studs
function Me.Rest(B, u, root, angle, now, dt)
	local S = Mods.Space
	if B.headAt ~= now then
		B.headAt = now
		B.view = B.view or {}
		S.View(B.view, dt)
	end
	local a = B.view.Yaw - angle * B.view.Side
	local dx, dz = -sin(a), -cos(a)
	local k = u.drawScale or 1
	local reach = S.BODY + Config.Pets.Space.Gap + (u.look and S.Edge(u.look.Edge, u.wyaw or 0, -dx, -dz, k) or 2.5)
	if not u.wall then
		u.wall = {}
		B.walls = B.walls or {}
		B.walls[#B.walls + 1] = u.wall
	end
	if not St.wallParams then
		St.wallParams = RaycastParams.new()
		St.wallParams.FilterType = Enum.RaycastFilterType.Exclude
		St.wallParams.RespectCanCollide = true
	end
	if now >= (u.wall.At or 0) then
		St.wallParams.FilterDescendantsInstances = { root.Parent, B.folder }
	end
	local turn = S.Turn(u.wall, now, dt, root.Position, dx, dz, reach, u.look and u.look.Half * k or 2, St.wallParams, B.walls, B.view.Yaw)
	if turn ~= 0 then
		local c, s = cos(turn), sin(turn)
		dx, dz = dx * c - dz * s, dx * s + dz * c
	end
	return dx, dz, reach
end

-- the server's word that this fighter fights (Engage); before its first one: it has a target
function Me.Engaged(u)
	if u.engaged == nil then
		return u.target ~= nil
	end
	return u.engaged
end

-- a pet that is knocked out lies where it fell: from then on it keeps the spot it is drawn at, whoever walks where, fighting or not (from
-- the moment its KO shows; my fighter the server has already replaced: from the trade, a moment before it)
function Me.Lies(u, now)
	return u.state == S_DOWN or num(u.hp, 0) <= 0 or (u.koAt ~= nil and now >= u.koAt) or (u.fellAt ~= nil and now < u.fellAt + K.KO_CONFIRM)
end

-- how far a fighter the server has `d` studs from its player is drawn off its real spot: out to its rest distance while it
-- waits, at most Space.FightShift while it fights (what looks in reach is in reach), easing between the two
function Me.Shift(u, d, reach, dt)
	local want = Me.Engaged(u) and Config.Pets.Space.FightShift or reach
	u.shift = u.shift and u.shift + (want - u.shift) * (1 - exp(-K.SHIFT_RATE * dt)) or want
	return clamp(reach - d, 0, u.shift)
end

-- the least studs between my middle and my pet u's when it stands along (dx, dz) (a unit vector) from me: its edge Space.Min clear of my
-- body (at most `cap`)
function Me.Need(u, dx, dz, cap)
	local S = Mods.Space
	local need = S.BODY + Config.Pets.Space.Min + (u.look and S.Edge(u.look.Edge, u.wyaw or 0, -dx, -dz, u.drawScale) or 2.5)
	return cap and min(need, cap) or need
end

-- point p of my pet u, put out to Space.Min (and `more`) from my body when nearer (at most to `cap` studs from my middle)
function Me.KeepOff(u, p, rp, cap, more)
	local dx, dz = p.X - rp.X, p.Z - rp.Z
	local d = sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		dx, dz, d = 1, 0, 1
	end
	local x, z = Mods.Space.Push(p.X, p.Z, rp.X, rp.Z, Me.Need(u, dx / d, dz / d, cap) + (more or 0), dx / d, dz / d)
	return Vector3.new(x, p.Y, z)
end

-- (hc-build3) the way of my fighter from `was` to `to` in one frame, at most `most` studs over the floor (a far jump is a teleport: at once).
-- round: where the straight way comes nearer to me than Space.Min (and u.more) it leads round me, the same share of the turn and of the distance
function Me.Pace(u, was, to, rp, most, round)
	local bx, bz = to.X - was.X, to.Z - was.Z
	local far = sqrt(bx * bx + bz * bz)
	if far <= most or far >= K.SNAP_DIST then
		return to
	end
	local ax, az = was.X - rp.X, was.Z - rp.Z
	local t = clamp(-(ax * bx + az * bz) / (far * far), 0, 1)
	local nx, nz = ax + bx * t, az + bz * t
	local near = max(1e-3, sqrt(nx * nx + nz * nz))
	local more = (u.more or 0) + K.ROUND_MORE
	if not round or near >= Me.Need(u, nx / near, nz / near) + more - 0.05 then
		return Vector3.new(was.X + bx / far * most, to.Y, was.Z + bz / far * most)
	end
	local r0, r1 = sqrt(ax * ax + az * az), sqrt((to.X - rp.X) ^ 2 + (to.Z - rp.Z) ^ 2)
	local a = atan2(ax, az)
	local turn = wrapAngle(atan2(to.X - rp.X, to.Z - rp.Z) - a)
	local way = sqrt((turn * max(r0, r1)) ^ 2 + (r1 - r0) ^ 2)
	local k = min(1, most / max(way, 1e-3))
	a = a + turn * k
	return Me.KeepOff(u, Vector3.new(rp.X + sin(a) * (r0 + (r1 - r0) * k), to.Y, rp.Z + cos(a) * (r0 + (r1 - r0) * k)), rp, nil, more)
end

-- another player's fighter is drawn clear of its player in the same way: cf moved by an eased offset. at = the server's spot
function Units.Keep(u, at, cf, now, dt)
	if u.keepX and Me.Lies(u, now) then
		return cf + Vector3.new(u.keepX, 0, u.keepZ)
	end
	if now >= (u.keepAt or 0) then
		u.keepAt = now + 0.5
		local plr = Players:GetPlayerByUserId(u.owner)
		local char = plr and plr.Character
		u.keepRoot = char and char:FindFirstChild("HumanoidRootPart") or nil
	end
	local root = u.keepRoot
	local wx, wz = 0, 0
	if root and root.Parent and u.look then
		local rcf = root.CFrame
		local dx, dz = at.X - rcf.X, at.Z - rcf.Z
		local d = sqrt(dx * dx + dz * dz)
		if d < 14 then
			local S = Mods.Space
			local lv, rv, face = rcf.LookVector, rcf.RightVector, cf.LookVector
			local k = max(0, 1 - d / K.BLEND_DIST) * 2 -- (standing on its player: to the right, a little ahead)
			local ux, uz = dx + (rv.X + lv.X) * k, dz + (rv.Z + lv.Z) * k
			local m = max(1e-3, sqrt(ux * ux + uz * uz))
			ux, uz = ux / m, uz / m
			local reach = S.BODY + Config.Pets.Space.Gap + S.Edge(u.look.Edge, atan2(-face.X, -face.Z), -ux, -uz, u.drawScale)
			local out = d + Me.Shift(u, d, reach, dt)
			wx, wz = rcf.X + ux * out - at.X, rcf.Z + uz * out - at.Z
		end
	end
	local e = u.keepX and 1 - exp(-10 * dt) or 1
	u.keepX, u.keepZ = (u.keepX or 0) + (wx - (u.keepX or 0)) * e, (u.keepZ or 0) + (wz - (u.keepZ or 0)) * e
	return cf + Vector3.new(u.keepX, 0, u.keepZ)
end

-- where my fighter is drawn: the SERVER fighter position (x, z), moved out from my body (Me.Shift); while it stands on me
-- (within BLEND_DIST studs) at its rest side and my shoulder's height. Returns the target and the share
function Me.FighterTarget(B, u, x, z, now, dt)
	local server = worldPoint(B, x, u.centerY or 1.5, z)
	local root = Me.Root()
	if not root then
		return server, K.FOLLOW_LERP, nil
	end
	local rcf = root.CFrame
	local rp = rcf.Position
	local dx, dz = server.X - rp.X, server.Z - rp.Z
	local d = sqrt(dx * dx + dz * dz)
	local k = max(0, 1 - d / K.BLEND_DIST)
	if d > 16 then
		-- (hc-pets1) out there it needs no room from me, and its place beside me is free for the others
		if u.wall then
			u.wall.X, u.wall.At = nil, nil
		end
		u.shift = nil
		return server, K.FOLLOW_LERP, rcf, d
	end
	-- (hc-pets1) the way out: where the server has it, seen from me; on my own spot its rest side
	local rx, rz, reach = Me.Rest(B, u, root, K.FIGHTER_SIDE, now, dt)
	if u.engaged then
		u.wall.X = nil -- (it fights: its place is free for a helper that has to leave a wall)
	end
	local ux, uz = dx + rx * 2 * k, dz + rz * 2 * k
	if not Me.Engaged(u) then
		-- with nobody to fight it keeps its side also while I run (the server's follow trails behind me); from farther out it
		-- comes back the straight way
		local w = clamp((8 - d) / 4, 0, 1)
		local far = (1 - w) / max(d, 1e-3)
		ux, uz = dx * far + rx * w, dz * far + rz * w
	end
	local m = sqrt(ux * ux + uz * uz)
	if m < 1e-3 then
		ux, uz, m = rx, rz, 1
	end
	local out = (d + Me.Shift(u, d, reach, dt)) / m
	-- bug #22: my height fades with the blend share: 2+ studs out (an ENGAGED pet fighting) it flies where the server has it
	-- (hc-melee-fix F3) a pet that fights beside me stands on the floor like any other, not at my shoulder
	-- (easing between the two; a pet whose KO still waits for its killing hit stays where it is)
	if not u.holdUntil then
		local want = Me.Engaged(u) and 1 or 0
		u.stood = u.stood and u.stood + (want - u.stood) * (1 - exp(-K.SHIFT_RATE * dt)) or want
	end
	local y = server.Y + (rp.Y + K.SHOULDER.Y - server.Y) * k * (1 - (u.stood or 0))
	return Vector3.new(rp.X + ux * out, y, rp.Z + uz * out), k > 0 and 0.6 or K.FOLLOW_LERP, rcf, d
end

-- a helper's spot at my side (index 1 / 2 = HELPER_A / HELPER_B); without a character beside the drawn fighter
function Me.HelperSpot(B, u, index, now, dt)
	local side = (index == 2) and K.HELPER_B or K.HELPER_A
	local root = Me.Root()
	if root then
		local rp = root.Position
		local dx, dz, reach = Me.Rest(B, u, root, side, now, dt)
		return Vector3.new(rp.X + dx * reach, rp.Y + K.HELPER_UP, rp.Z + dz * reach)
	end
	local f = B.fighterId and B.units[B.fighterId]
	local base = (f and f.drawn) or worldPoint(B, 0, 2, 0)
	return base + Vector3.new(sin(side) * 5, 0.7, 2)
end

-- the bench index (1 / 2) of my helper u, in slot order
function Me.HelperIndex(B, u)
	local i = 0
	for slot = 1, 4 do
		local h = B.mine[slot]
		if h and h.id ~= B.fighterId then
			i = i + 1
			if h == u then
				return i
			end
		end
	end
	return 1
end

-- per frame: my fighter / my helpers (positions + facing + bob + animation; the server never moves these parts)
-- wave 5 (bug #26): a dungeon fighter's first drawn spot is where its follower pet stood (PetController), so the pet
-- walks from the formation to the shoulder instead of popping there; nil = the shoulder as before
function Me.SeedFromFollower(B, u, target)
	if B.Mode ~= "Dungeon" or not LocalPlayer then
		return nil
	end
	if Mods.Pets == nil then
		Mods.Pets = optional(script.Parent, "PetController") or false
	end
	local pc = Mods.Pets
	if not pc or type(pc.GetFollowerInfo) ~= "function" then
		return nil
	end
	local ok, list = pcall(pc.GetFollowerInfo, LocalPlayer)
	if not ok or type(list) ~= "table" then
		return nil
	end
	local key = u.info and u.info.key
	for _, e in ipairs(list) do
		if e.Key == key and typeof(e.Model) == "Instance" then
			local okP, cf = pcall(e.Model.GetPivot, e.Model)
			if okP and typeof(cf) == "CFrame" and (cf.Position - target).Magnitude < 30 then
				return cf.Position
			end
		end
	end
	return nil
end

-- the active fighter unit of a player in battle B (mine: B.fighterId; others: their unit that is not on the bench)
function Me.FighterOf(B, userId)
	if userId == myUserId() and B.Fighter and B.fighterId and B.units[B.fighterId] then
		return B.units[B.fighterId]
	end
	for _, u in ipairs(B.list) do
		if u.owner == userId and not u.benched and u.side == 1 then
			return u
		end
	end
	return nil
end

function Me.SpotOf(u)
	if u.model and u.model.Parent then
		local ok, cf = pcall(u.model.GetPivot, u.model)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position
		end
	end
	return u.drawn
end

-- before a dungeon floor goes: where every player's fighter was drawn (PetController's hand-over reads it)
function Me.RecordDrawn(B)
	local seen = {}
	for _, u in ipairs(B.list) do
		local uid = tonumber(u.owner)
		if uid and not seen[uid] then
			local f = Me.FighterOf(B, uid)
			if f then
				seen[uid] = true
				local pos = Me.SpotOf(f)
				if typeof(pos) == "Vector3" then
					St.lastDrawn[uid] = { Pos = pos, Key = f.info and f.info.key, At = os.clock() }
				end
			end
		end
	end
end

function Me.Draw(B, u, now, dt, x, z)
	if u.parked then
		return
	end
	local isFighter = u.id == B.fighterId or (B.fighterId == nil and not u.benched)
	local lies = u.drawn ~= nil and Me.Lies(u, now)
	local target, share, rcf, blendD
	if lies then
		-- (hc-build3) its own spot, on the floor (one that waited at my shoulder sinks to it); its place beside me is free for the others
		target, share = Vector3.new(u.drawn.X, worldPoint(B, x, u.centerY or 1.5, z).Y, u.drawn.Z), K.FOLLOW_LERP
		u.swapAt, u.swapFrom, u.flyAt = nil, nil, nil
		if u.wall then
			u.wall.X, u.wall.At = nil, nil
		end
	elseif isFighter then
		target, share, rcf, blendD = Me.FighterTarget(B, u, x, z, now, dt)
	else
		target, share = Me.HelperSpot(B, u, Me.HelperIndex(B, u), now, dt), K.REST_LERP
		-- a Buff: fly to the fighter and back (BUFF_FLY)
		if u.flyAt then
			local p = (now - u.flyAt) / K.BUFF_FLY
			local f = B.fighterId and B.units[B.fighterId]
			if p >= 1 or not f or not f.drawn then
				u.flyAt = nil
			else
				local k = sin(p * pi)
				target = target:Lerp(f.drawn + Vector3.new(0, 1.2, 0), k)
				share = 1
			end
		end
	end
	-- a swap: the two trade places along a little arc (SWAP_TIME)
	if u.swapAt and u.swapFrom then
		local p = (now - u.swapAt) / K.SWAP_TIME
		if p >= 1 then
			u.swapAt, u.swapFrom = nil, nil
		else
			local e = p * p * (3 - 2 * p)
			target = u.swapFrom:Lerp(target, e) + Vector3.new(0, sin(p * pi) * 1.6, 0)
			share = 1
		end
	end
	local mine = Me.Root()
	local rp = mine and mine.Position
	local waits = not lies and (not isFighter or (blendD ~= nil and blendD <= 16 and not Me.Engaged(u)))
	if u.drawn and u.rootAt and rp and waits then
		-- (hc-pets1) a waiting pet comes along with my own step, so it neither falls back nor is run into
		local by = rp - u.rootAt
		if by.Magnitude < K.SNAP_DIST then
			u.drawn = u.drawn + Vector3.new(by.X, 0, by.Z) * K.REST_CARRY
		end
	end
	u.rootAt = not lies and rp or nil
	local was = u.drawn
	if not u.drawn then
		u.drawn = Me.SeedFromFollower(B, u, target) or target
	elseif (target - u.drawn).Magnitude > K.SNAP_DIST then
		u.drawn = target
	else
		u.drawn = u.drawn:Lerp(target, lerpShare(share, dt))
	end
	-- facing: my fighter faces the enemy it fights (else where I look); helpers face where I look
	local want = nil
	local tgt = isFighter and ((u.target and B.units[u.target]) or (B.lock and B.units[B.lock])) or nil
	if tgt and tgt.model and not tgt.parked then
		local tp = unitCenter(B, tgt)
		local dx, dz = tp.X - u.drawn.X, tp.Z - u.drawn.Z
		if dx * dx + dz * dz > 0.01 then
			want = atan2(-dx, -dz)
		end
	end
	local fx, fz = Atk.FaceAt(u)
	if fx and (fx - u.drawn.X) ^ 2 + (fz - u.drawn.Z) ^ 2 > 0.25 then
		want = atan2(u.drawn.X - fx, u.drawn.Z - fz) -- (hc-melee-fix: on its run it looks at the body it will bite)
	end
	if not want then
		local look = (rcf or (Me.Root() and Me.Root().CFrame))
		if look then
			local lv = look.LookVector
			want = atan2(-lv.X, -lv.Z)
		end
	end
	u.wyaw = u.wyaw or (want or 0)
	if want and u.state ~= S_STUNNED and not lies then
		u.wyaw = u.wyaw + wrapAngle(want - u.wyaw) * (1 - exp(-(waits and K.REST_FACE or K.FACE_RATE) * dt))
	end
	-- (hc-pets1) on its way it never comes nearer to me than Space.Min (a fighting pet: than its own spot)
	if rp and not lies then
		local cap = not waits and Vector3.new(target.X - rp.X, 0, target.Z - rp.Z).Magnitude or nil
		u.more = waits and min(K.REST_MORE, (u.more or 0) + 2 * dt) or 0 -- (eased: a fighter that has just won may still be on its way home)
		u.drawn = Me.KeepOff(u, u.drawn, rp, cap, u.more)
		-- (hc-melee-swoop) a fighter the server walks right through me goes round me at a pace one can see (it shot round in a tenth of a
		-- second: the big bear's hop back before its first bite); (hc-build3) one that waits really goes round me: the straight way there led
		-- past my shoulder. (One that fights keeps the straight way: going round, a big one came between my camera and me before its dive)
		if was and isFighter and not u.swapAt then
			u.drawn = Me.Pace(u, was, u.drawn, rp, K.WALK_DRAWN * dt, waits)
		end
	end
	-- the server's lunges (Hit events only: the pet attacks by itself, nothing is predicted) / hops / recoils and the
	-- pet's dash (zone-local -> world)
	local off = Vector3.new(0, 0, 0)
	if u.dashAt then
		off = off + zoneDir(B, u.dashX or 0, u.dashZ or 0) * (K.DASH_DIST * Me.DashAmount(u, now))
	end
	if u.lungeAt then
		local p = (now - u.lungeAt) / K.LUNGE_TIME
		if p >= 1 then
			u.lungeAt = nil
		elseif not u.lungeFx then -- (AttackFx's Strike pose replaces the lunge / recoil of an attack it played)
			off = off + zoneDir(B, u.lungeX or 0, u.lungeZ or 0) * (sin(p * pi) * (u.ranged and -K.RECOIL_DIST or K.LUNGE_DIST))
		end
	end
	if u.hopAt then
		local p = (now - u.hopAt) / K.HOP_TIME
		if p >= 1 then
			u.hopAt = nil
		elseif p > 0 then
			off = off + Vector3.new(0, sin(p * pi) * K.HOP_HEIGHT, 0)
		end
	end
	if u.hurtAt then
		local p = (now - u.hurtAt) / 0.18
		if p >= 1 then
			u.hurtAt = nil
		elseif not u.hurtFx then -- (AttackFx's Hurt pose replaces the nudge)
			off = off + zoneDir(B, u.hurtX or 0, u.hurtZ or 0) * (sin(p * pi) * 0.3)
		end
	end
	local down = u.state == S_DOWN or u.hp <= 0
	local stunned = u.state == S_STUNNED or down
	local bob = stunned and 0 or sin(now * 3.1 + u.phase) * K.BOB
	local p = u.drawn + off + Vector3.new(0, bob, 0)
	local cf = CFrame.new(p) * CFrame.Angles(0, u.wyaw, 0)
	-- no battle idle while my fighter moves under my input (or a helper flies / swaps)
	-- (bug #22: my walking only counts while the pet is at my side; an engaged pet keeps its battle idle)
	local busy = (isFighter and (u.state == S_MOVING or (Me.Walking() and (blendD == nil or blendD <= K.BLEND_DIST)))) or u.flyAt ~= nil or u.swapAt ~= nil
	-- a helper that only breathes (the battle idle) is posed every other frame, like the other pets (stepBattle)
	local animate = isFighter or u.poseSrc ~= "idle" or (St.frameNo + (u.slot or 0)) % 2 == 0
	local pose, body = Atk.PoseOf(u, now, down, busy, animate, p, cf)
	if body then
		cf = cf * body
	end
	if u.rigid then
		if not animate then
			Units.CarryLoose(u, cf) -- (the wings keep their pose on the root this frame)
		end
		u.root.CFrame = cf
	else
		pcall(u.model.PivotTo, u.model, cf)
	end
	Atk.Shade(B, u, cf)
	u.posed = true
	if animate and PetBuilder and not u.animBroken then
		local opts = u.animOpts
		local moving = rcf ~= nil and isFighter and u.state == S_MOVING
		opts.Flap = stunned and 0 or ((u.state == S_DASHING or u.dashAt or moving or u.flyAt) and 1.8 or 1)
		opts.Excited = (u.state == S_ATTACKING or u.state == S_CASTING) and 0.6 or 0
		opts.Pose = pose
		local ok = pcall(PetBuilder.Animate, u.model, now + u.phase, opts)
		if not ok then
			u.animBroken = true
		end
	end
	Units.UpdateStatus(B, u, now, cf)
end

local function moveDirection(hum)
	return hum.MoveDirection
end

-- the character walks under the player's input (Humanoid.MoveDirection)
function Me.Walking()
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return false
	end
	local ok, dir = pcall(moveDirection, hum)
	return ok and typeof(dir) == "Vector3" and dir.Magnitude > 0.1
end

-- the zone-local direction (x, z) of a Dash event: ev.dir (an angle like Element's, or { x, z }), ev.dx / ev.dz, the
-- point ev.tx / ev.tz, else toward the pet's target / my lock, else where it faces (mine: where my character looks)
function Me.DashDir(B, u, ev)
	local dx, dz = nil, nil
	local dir = ev.dir
	if type(dir) == "number" then
		dx, dz = cos(dir), sin(dir)
	elseif type(dir) == "table" then
		dx, dz = tonumber(dir.x or dir.X or dir[1]), tonumber(dir.z or dir.Z or dir[2])
	end
	if not (dx and dz) and tonumber(ev.dx) and tonumber(ev.dz) then
		dx, dz = tonumber(ev.dx), tonumber(ev.dz)
	end
	if not (dx and dz) and tonumber(ev.tx) and tonumber(ev.tz) then
		dx, dz = tonumber(ev.tx) - u.x, tonumber(ev.tz) - u.z
	end
	if not (dx and dz) then
		local t = B.units[tonumber(ev.target) or u.target or (u.mine and B.lock) or -1]
		if t and t ~= u then
			dx, dz = t.x - u.x, t.z - u.z
		end
	end
	if not (dx and dz) and u.mine then
		local root = Me.Root()
		if root then
			-- world -> zone-local: the transpose of the zone's rotation
			local lv, b = root.CFrame.LookVector, B.basis
			dx, dz = b[4] * lv.X + b[7] * lv.Y + b[10] * lv.Z, b[6] * lv.X + b[9] * lv.Y + b[12] * lv.Z
		end
	end
	if not (dx and dz) then
		local yaw = u.wyaw or u.yaw or 0
		dx, dz = -sin(yaw), -cos(yaw)
	end
	local d = sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return 0, -1
	end
	return dx / d, dz / d
end

-- starts the drawn dash of pet u (a streak out and back + a trail), once per event
-- my Swap: the incoming pet becomes my fighter (HUD, High detail), the out one goes to the bench, and the two trade
-- places along the SWAP_TIME arc from where they are drawn now (a knocked-out one stays where it fell: Me.Lies). On the Swap's arrival (Net.Pre); a held auto-swap's
-- when it plays (fix round 2, I2-b: the KO'd fighter stays where it stood until its impact, and the arc starts from
-- the real spots: before, it started when the Swap played, after the pets had already slid most of the way)
function Me.Switch(B, ev)
	local old = B.fighterId
	B.fighterId = tonumber(ev["in"]) or B.fighterId
	local incoming = B.units[B.fighterId]
	if incoming then
		incoming.benched = false
		incoming.unbenchAt = nil
		B.fighterEvo = incoming.evo or 0
		Units.Rebuild(B, incoming)
	end
	local out = old and B.units[old]
	if out and out ~= incoming then
		out.benched = true
	end
	pcall(Hud.Rebuild)
	local now = os.clock()
	if out and ev.auto then
		out.fellAt = now -- (hc-build3: it was knocked out; its KO shows in a moment, and it lies where it fell)
	end
	for _, u in ipairs({ incoming or false, out or false }) do
		if u and u.mine and u.drawn and not Me.Lies(u, now) then
			u.swapFrom = u.drawn
			u.swapAt = now
		end
	end
end

function Me.StartDash(B, u, ev)
	u.dashEv = ev
	if not u.model or u.parked or u.hidden then
		return
	end
	u.dashX, u.dashZ = Me.DashDir(B, u, ev)
	u.dashAt = os.clock()
	local a = unitCenter(B, u)
	local b = a + zoneDir(B, u.dashX, u.dashZ) * K.DASH_DIST
	Fx.Trail(a, b, COLORS.Dodge, 6, K.DASH_TIME + 0.1)
	Fx.Burst(a, COLORS.Dodge, 8, 9, 0.4, 0.35, { up = 0.2, alpha = 0.2 })
	St.dashes = (St.dashes or 0) + 1
	if u.mine then
		Me.Sfx("Dash", 1) -- (audio wave 2) my own pets' dash only
	end
end

-- 0..1..0 of a running dash (quick out, a softer way back); clears it at the end
function Me.DashAmount(u, now)
	local p = (now - u.dashAt) / K.DASH_TIME
	if p >= 1 or p < 0 then
		u.dashAt = nil
		return 0
	end
	if p < 0.4 then
		local q = 1 - p / 0.4
		return 1 - q * q
	end
	local q = (p - 0.4) / 0.6
	return 1 - q * q * (3 - 2 * q)
end

-- client/MouseLock (the mouse lock option, a separate module: no hard dependency): Hold(reason) frees the cursor while
-- the result card / the LEAVE confirm is up, Release(reason) gives it back; idempotent per reason
function Me.MouseHold(reason, on)
	on = on == true
	if (St.mouseHolds[reason] == true) == on then
		return
	end
	if not Mods.MouseLock then
		local inst = Client:FindFirstChild("MouseLock")
		if inst then
			local ok, m = pcall(require, inst)
			Mods.MouseLock = (ok and type(m) == "table") and m or false
		end
	end
	local ML = Mods.MouseLock
	local fn = ML and ML[on and "Hold" or "Release"]
	if type(fn) == "function" then
		pcall(fn, reason)
	end
	St.mouseHolds[reason] = on or nil
end

-- the camera shake scale: ClientSettings.Get("Shake") (menu W3); 1 when the module is missing
function Me.ShakeScale()
	local hook = BattleController.Hooks.Shake
	if type(hook) == "function" then
		return hook() and 1 or 0
	end
	if Mods.Settings == nil then
		Mods.Settings = optional(Client, "ClientSettings") or false
	end
	local cs = Mods.Settings
	if cs and type(cs.Get) == "function" then
		local ok, v = pcall(cs.Get, "Shake")
		if ok then
			return v and 1 or 0
		end
	end
	return 1
end

-- a tiny, rare camera shake (my fighter hit hard / knocked out): Humanoid.CameraOffset, never the camera itself
function Me.Shake(amount, dur)
	local scale = Me.ShakeScale()
	St.shakeCount = (St.shakeCount or 0) + 1
	if scale <= 0 then
		return
	end
	local old = St.shake
	local now = os.clock()
	local amp = min(K.SHAKE_MAX, (amount or 0.2) * scale)
	-- (attack effects, 2026-11-01: every own attack kicks now) a small kick never cuts a stronger shake still playing
	if old and old.amp * (1 - (now - old.t0) / old.dur) > amp then
		return
	end
	St.shake = { t0 = now, dur = dur or 0.18, amp = amp, base = old and old.base, last = old and old.last, hum = old and old.hum }
	BattleController._wake()
end

function Me.UpdateShake(now)
	local sh = St.shake
	if not sh then
		return
	end
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	-- wave 5 (bug #15): the shake rides on the resting offset (the dungeon shoulder) and gives it back at the end; an
	-- offset someone else wrote meanwhile (DungeonController's shoulder on / off, a new character) becomes the base
	if hum then
		local cur = hum.CameraOffset
		if sh.hum ~= hum or sh.base == nil or sh.last == nil or (cur - sh.last).Magnitude > 1e-4 then
			sh.base = cur
			sh.hum = hum
		end
	end
	local p = (now - sh.t0) / sh.dur
	if p >= 1 or not hum then
		St.shake = nil
		if hum then
			hum.CameraOffset = sh.base or Vector3.new(0, 0, 0)
		end
		return
	end
	local a = sh.amp * (1 - p)
	local v = sh.base + Vector3.new(sin(now * 71) * a, cos(now * 63) * a * 0.6, 0)
	hum.CameraOffset = v
	sh.last = v
end

-- wave 5 (bug #15): a big attack (AttackFx's punch >= PUNCH_BIG: AttackFxCatalog.Kick decides, today a Legendary+ Special, a Rare / Epic
-- Special's crit, a Legendary+ element attack's crit, no basic hit) punches the FOV, in a
-- dungeon only; the Camera shake setting does NOT gate it (player ruling 2026-10-28: Shake OFF = only the hit shakes
-- go; the punch is a short zoom, not a shake). MovementController owns the FOV
function Me.FovPunch(amount)
	local B = St.battle
	amount = tonumber(amount) or 0
	if not B or B.Mode ~= "Dungeon" or amount < K.PUNCH_BIG then
		return false
	end
	local mc = Hud.Movement()
	if mc and type(mc.FovPunch) == "function" then
		local ok = pcall(mc.FovPunch, K.FOV_PUNCH * min(1, amount / 0.4), K.FOV_PUNCH_TIME)
		return ok
	end
	return false
end

-- AttackFx's screen hooks (own pets only, AttackFx decides when): a soft glow along the screen edges (a Secret pet's
-- hit), on its own ScreenGui UNDER the battle HUD; edge-only and see-through, never over the fight's centre (spec
-- "Never hide the fight"). Built on the first use. (A signature's battle dim is a Lighting preset since Task 11:
-- Me.Dim; the HUD is never darkened.)
function Me.ScreenFx()
	local g = St.screenFx
	if g and g.gui.Parent then
		return g
	end
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local gui = make("ScreenGui", { Name = "NimbusBattleFx", ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = K.DISPLAY_ORDER - 3 })
	local edges = {}
	-- { position, size, gradient rotation (0 = opaque at the left) }: 9% of the height / 6% of the width deep
	for i, e in ipairs({
		{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.09), 90 },
		{ UDim2.fromScale(0, 0.91), UDim2.fromScale(1, 0.09), 270 },
		{ UDim2.fromScale(0, 0), UDim2.fromScale(0.06, 1), 0 },
		{ UDim2.fromScale(0.94, 0), UDim2.fromScale(0.06, 1), 180 },
	}) do
		local f = make("Frame", { Name = "Edge" .. i, Position = e[1], Size = e[2], BackgroundColor3 = COLORS.White, BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, gui)
		make("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, f)
		edges[i] = f
	end
	gui.Parent = pg
	g = { gui = gui, edges = edges, glow = nil }
	St.screenFx = g
	return g
end

-- AttackFx.Hooks.ScreenGlow: the edges light up in `color` and fade over `seconds`
function Me.Glow(color, seconds)
	local g = Me.ScreenFx()
	if not g then
		return
	end
	g.glow = { t0 = os.clock(), dur = clamp(num(seconds, 0.35), 0.1, 1.5) }
	for _, f in ipairs(g.edges) do
		f.BackgroundColor3 = typeof(color) == "Color3" and color or COLORS.White
		f.Visible = true
	end
	BattleController._wake()
end

function Me.LowGraphics()
	if Mods.Gfx == nil then
		Mods.Gfx = optional(Client, "GraphicsQuality") or false
	end
	local gq = Mods.Gfx
	if gq and type(gq.Effective) == "function" then
		local ok, mode = pcall(gq.Effective)
		return ok and mode == "Low"
	end
	return false
end

-- an enraged raid boss: the same edges hold `color`, pulsing 0.35-0.55 at 1 Hz (steady 0.5 on Graphics Low), until EdgeHold(nil)
function Me.PaintHold(g, now)
	local a = Me.LowGraphics() and 0.5 or (0.45 + 0.1 * sin(now * 2 * pi))
	for _, f in ipairs(g.edges) do
		f.BackgroundColor3 = g.hold.color
		f.BackgroundTransparency = a
		f.Visible = true
	end
end

function Me.EdgeHold(color)
	if color == nil then
		local held = St.screenFx
		if held and held.hold then
			held.hold = nil
			if not held.glow then
				for _, f in ipairs(held.edges) do
					f.BackgroundTransparency = 1
					f.Visible = false
				end
			end
		end
		return
	end
	local g = Me.ScreenFx()
	if not g then
		return
	end
	g.hold = { color = color }
	Me.PaintHold(g, os.clock())
	BattleController._wake()
end

-- (Task 11) the battle dim's look: the world darker, a little desaturated and violet (Eclipse Nova's black sun); the
-- HUD and the effects' Neon stay bright. RELATIVE to the look under it (LightingStack.Value without the dim itself):
-- the arena (server ExposureCompensation -0.15, NimbusColor Brightness 0 / Saturation 0.14) -> -0.9 / -0.06 / -0.21,
-- and a dungeon battle (its own darker ColorCorrection) gets darker still, never brighter. Exposure / Brightness /
-- Saturation are added, the tint multiplies. LightingStack gives the look under it back on the Pop
Me.DIM_DELTA = { Exposure = -0.75, Brightness = -0.06, Saturation = -0.35, Tint = Color3.fromRGB(214, 198, 255) }

function Me.Lights()
	if Mods.Lights == nil then
		Mods.Lights = optional(Client, "LightingStack") or false
	end
	local ls = Mods.Lights
	return (ls and type(ls.Push) == "function" and type(ls.Pop) == "function") and ls or nil
end

-- the dim preset over what the battle shows now (a property whose instance is missing is left out)
function Me.DimPreset(ls)
	local d = Me.DIM_DELTA
	local function value(group, prop)
		if type(ls.Value) ~= "function" then
			return nil
		end
		local ok, v = pcall(ls.Value, group, prop, K.DIM_ID)
		return ok and v or nil
	end
	local preset = {}
	local exp = value("Lighting", "ExposureCompensation")
	if type(exp) == "number" then
		preset.Lighting = { ExposureCompensation = exp + d.Exposure }
	end
	local cc = {}
	local bri, sat, tint = value("ColorCorrection", "Brightness"), value("ColorCorrection", "Saturation"), value("ColorCorrection", "TintColor")
	if type(bri) == "number" then
		cc.Brightness = bri + d.Brightness
	end
	if type(sat) == "number" then
		cc.Saturation = max(-1, sat + d.Saturation)
	end
	if typeof(tint) == "Color3" then
		cc.TintColor = Color3.new(tint.R * d.Tint.R, tint.G * d.Tint.G, tint.B * d.Tint.B)
	end
	if next(cc) then
		preset.ColorCorrection = cc
	end
	return preset
end

-- AttackFx.Hooks.DimWorld (own pet only: AttackFx decides): the battle darkens for `seconds` (LightingStack preset
-- K.DIM_ID, in over DIM_IN; Me.UpdateScreenFx pops it over DIM_OUT when the time is up). `token` = the effect's own
-- token: Me.Undim(token) ends it early (that effect ended); `unit` = the caster's unit id: Me.UndimCaster(unit) ends it
-- on the caster's KO. A new dim replaces the old one (and its token: an older cast's end never lifts it).
function Me.Dim(seconds, token, unit)
	local ls = Me.Lights()
	if not ls then
		return false
	end
	if token == nil then
		token = true
	end
	St.dim = { t0 = os.clock(), dur = clamp(num(seconds, 0.6), 0.2, K.DIM_MAX), token = token, unit = unit }
	pcall(ls.Push, K.DIM_ID, Me.DimPreset(ls), K.DIM_IN)
	BattleController._wake()
	return true
end

-- the light comes back (over `fade` seconds, default DIM_OUT): token nil = whatever dims (a teardown), else only that
-- caster's dim. -> true when a dim ended
function Me.Undim(token, fade)
	local d = St.dim
	if not d or (token ~= nil and d.token ~= token) then
		return false
	end
	St.dim = nil
	local ls = Me.Lights()
	if ls then
		pcall(ls.Pop, K.DIM_ID, fade or K.DIM_OUT)
	end
	return true
end

-- the caster `unit` was knocked out: its battle dim (if the dim is its) ends now. -> true when a dim ended
function Me.UndimCaster(unit)
	local d = St.dim
	if not d or unit == nil or d.unit ~= unit then
		return false
	end
	return Me.Undim(d.token)
end

-- (Task 11b; original audio) the charges' own SoundFx sounds (Config.Audio.Sfx): "Inhale" = the inhale under a
-- Special's charge (PlaybackSpeed rising INHALE_PITCH[1] -> [2] to the release, a short fade in / out), "Shatter" = a
-- shattered charge. A missing id plays nothing and nothing breaks
function Me.Sound()
	if Mods.Sound == nil then
		Mods.Sound = optional(Client, "SoundFx") or false
	end
	return Mods.Sound or nil
end

-- (audio wave 2) the volume x a fight's one-shot plays at: 1 in my own fight, SFX_SPECTATOR for a spectator within
-- SFX_HEAR studs of the camera, nil (silent) further away
function Me.HearScale(B, u)
	if not B then
		return nil
	end
	if B.Fighter then
		return 1
	end
	local cam = workspace.CurrentCamera
	local ok, at = pcall(unitCenter, B, u)
	if not cam or not ok or typeof(at) ~= "Vector3" then
		return nil
	end
	if (cam.CFrame.Position - at).Magnitude > K.SFX_HEAR then
		return nil
	end
	return K.SFX_SPECTATOR
end

-- (audio wave 2) a fight's one-shot through SoundFx (a variant rotation with `variant`); a missing id is silent
function Me.Sfx(name, scale, variant)
	if not scale or scale <= 0 then
		return nil
	end
	local SF = Me.Sound()
	local fn = SF and (variant and SF.PlayVariant or SF.Play) or nil
	if type(fn) ~= "function" then
		return nil
	end
	local ok, s = pcall(fn, name, { Scale = scale })
	return ok and s or nil
end

-- AttackFx Hooks.Inhale: a token's first call starts the sound, a later one (the real Special taking over a press's
-- charge) retimes the same rise from where it is; others' pets at INHALE_OTHERS volume; INHALE_MAX at once
function Me.Inhale(seconds, token, mine)
	if token == nil then
		return false
	end
	seconds = clamp(num(seconds, 0), 0.05, 2)
	local rec = St.inhales[token]
	if not rec then
		local n, oldest = 0, nil
		for tk, r in pairs(St.inhales) do
			n = n + 1
			if not r.mine and (oldest == nil or r.start < St.inhales[oldest].start) then
				oldest = tk
			end
		end
		if mine and n >= K.INHALE_MAX and oldest ~= nil then
			Me.Hush(oldest) -- (fix round 1, M7) my own inhale (the cue this is for) never loses to others' pets'
			n = n - 1
		end
		local SF = n < K.INHALE_MAX and Me.Sound() or nil
		if not SF or type(SF.Play) ~= "function" then
			return false
		end
		local ok, s = pcall(SF.Play, "Inhale")
		if not ok or typeof(s) ~= "Instance" then
			return false
		end
		for tk, r in pairs(St.inhales) do
			if r.sound == s then
				St.inhales[tk] = nil -- (SoundFx's pool handed that sound out again)
			end
		end
		-- (fix round 2, M5') `start` (when it began) picks the oldest; t0 is the last retime
		rec = { sound = s, vol = s.Volume * (mine and 1 or K.INHALE_OTHERS), mine = mine == true, t0 = os.clock(), start = os.clock() }
		St.inhales[token] = rec
		s.PlaybackSpeed = K.INHALE_PITCH[1]
		s.Volume = 0
		pcall(Util.Tween, s, K.INHALE_IN, { Volume = rec.vol })
	end
	local stamp = os.clock()
	rec.t0, rec.dur, rec.stamp = stamp, seconds, stamp
	pcall(Util.Tween, rec.sound, seconds, { PlaybackSpeed = K.INHALE_PITCH[2] }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(seconds, function()
		if St.inhales[token] == rec and rec.stamp == stamp then
			Me.Hush(token)
		end
	end)
	return true
end

-- AttackFx Hooks.Hush (the charge ended early) and the release: the inhale fades out
function Me.Hush(token)
	local rec = token ~= nil and St.inhales[token] or nil
	if not rec then
		return
	end
	St.inhales[token] = nil
	if rec.sound and rec.sound.Parent then
		pcall(Util.Tween, rec.sound, K.INHALE_OUT, { Volume = 0 })
	end
end

-- AttackFx Hooks.Shatter: the "interrupted" cue of a broken press
function Me.ShatterSound(mine)
	local SF = Me.Sound()
	if SF and type(SF.Play) == "function" then
		local ok, s = pcall(SF.Play, "Shatter")
		if ok and typeof(s) == "Instance" and not mine then
			s.Volume = s.Volume * K.INHALE_OTHERS
		end
	end
end

-- per frame while a glow / dim shows; -> true while one does
function Me.UpdateScreenFx(now)
	if St.dim and now - St.dim.t0 >= St.dim.dur then
		Me.Undim(nil, K.DIM_OUT)
	end
	local g = St.screenFx
	if not g or not (g.glow or g.hold) then
		return St.dim ~= nil
	end
	if g.glow then
		local p = (now - g.glow.t0) / g.glow.dur
		local a = (p >= 1) and 1 or (0.45 + 0.55 * p * p) -- at most 55% opaque, at the very edge
		for _, f in ipairs(g.edges) do
			f.BackgroundTransparency = a
			f.Visible = p < 1
		end
		if p >= 1 then
			g.glow = nil
		end
	end
	if g.hold and not g.glow then
		Me.PaintHold(g, now) -- (a pet's glow on top gives the red edges back when it fades)
	end
	return g.glow ~= nil or g.hold ~= nil or St.dim ~= nil
end

----------------------------------------------------------------------
-- Pet attack VFX (docs/superpowers/specs/2026-10-23-pet-attack-vfx-design.md "Architecture", "Timing without server
-- changes", "Budgets, quality, readability"; plan Task 7). client/Controllers/AttackFx plays every pet attack FIRST;
-- each handler keeps its cube Fx.* as the fallback (AttackFx.Play false: the budget, Low limits, a missing texture,
-- an error). Bosses keep their own attack visuals (out of scope); a boss's hit on MY pet plays its Hurt reaction.
----------------------------------------------------------------------
local IDENTITY = CFrame.new()
local SUPPORT_KINDS = { Heal = true, Shield = true, Rally = true, Haste = true }
-- a helper buff's Effect (BattleCatalog.Buffs) -> the support special whose look it borrows
local BUFF_LOOK = { Heal = "Heal", Regen = "Heal", Shield = "Shield", Taken = "Shield", Damage = "Rally", Lifesteal = "Rally", Speed = "Haste", AttackSpeed = "Haste", Chill = "Haste" }
-- the events AttackFx plays (on arrival: Net.Events)
Atk.EVENTS = { [EV.Hit] = true, [EV.Special] = true, [EV.Element or "Element"] = true, [EV.KO] = true, [EV.Buff or "Buff"] = true, [EV.Swap or "Swap"] = true, [EV.Twist or "Twist"] = true,
	[EV.Cast or "Cast"] = true } -- (battle-feel T3: the real cast's charge starts on its arrival)
Atk.bodyOpts = { Pose = nil } -- (one table for every PetBuilder.PoseBody call)

-- AttackFx's hooks go to Me: camera kick = Me.Shake (the Shake setting and SHAKE_MAX apply), the edge glow, and a
-- signature's battle dim (Me.Dim / Me.Undim, Task 11)
function Atk.Hook(m)
	if type(m) ~= "table" or type(m.Hooks) ~= "table" then
		return
	end
	m.Hooks.Punch = function(amount, seconds)
		Me.Shake(amount, seconds)
		Me.FovPunch(amount)
	end
	m.Hooks.ScreenGlow = function(color, seconds)
		Me.Glow(color, seconds)
	end
	m.Hooks.DimWorld = function(seconds, token, unit)
		Me.Dim(seconds, token, unit)
	end
	m.Hooks.Undim = function(token)
		Me.Undim(token)
	end
	-- (Task 11b) the Special's charge sounds
	m.Hooks.Inhale = function(seconds, token, mine)
		return Me.Inhale(seconds, token, mine) -- (-> true when the sound plays)
	end
	m.Hooks.Hush = function(token)
		Me.Hush(token)
	end
	m.Hooks.Shatter = function(mine)
		Me.ShatterSound(mine)
	end
	-- (evolved forms) a Rally's bigger pet
	m.Hooks.AuraScale = function(unit, k)
		local B = St.battle
		local u = B and B.units[unit]
		if u then
			Units.AuraScale(u, k)
		end
	end
end

-- client/Controllers/AttackFx (nil when missing); on the first load its hooks go to Me (Atk.Hook) and the Graphics
-- setting is applied
function Atk.Mod()
	if Mods.AttackFx == nil then
		local m = optional(script.Parent, "AttackFx")
		Mods.AttackFx = (m and type(m.Play) == "function" and type(m.Pose) == "function" and type(m.Update) == "function") and m or false
		if Mods.AttackFx then
			Atk.Hook(m)
		end
		Atk.SyncQuality()
	end
	return Mods.AttackFx or nil
end

-- GraphicsQuality.Effective() -> AttackFx.SetQuality (at the first load and on every Graphics change, like PetFx;
-- before GraphicsQuality has started AttackFx follows it by itself)
function Atk.SyncQuality()
	local AF = Mods.AttackFx
	if not AF or type(AF.SetQuality) ~= "function" then
		return
	end
	if Mods.Gfx == nil then
		Mods.Gfx = optional(Client, "GraphicsQuality") or false
	end
	local gq = Mods.Gfx
	if gq and type(gq.Effective) == "function" and type(gq._St) == "table" and gq._St.Started then
		local ok, mode = pcall(gq.Effective)
		if ok and (mode == "Low" or mode == "High") then
			pcall(AF.SetQuality, mode)
			St.fxLow = mode == "Low" -- (no battle idle on the light path: Atk.Idles)
		end
	end
end

-- what a unit's effects look like: AttackFxCatalog.Unit(info) = { Element, Rarity, Stage, PetId, Ranged } (cached)
function Atk.Look(u)
	if u.fxLook then
		return u.fxLook
	end
	if Mods.FxCat == nil then
		Mods.FxCat = optional(Shared, "AttackFxCatalog") or false
	end
	local look = nil
	if Mods.FxCat and type(Mods.FxCat.Unit) == "function" then
		local ok, r = pcall(Mods.FxCat.Unit, u.info)
		look = ok and type(r) == "table" and r or nil
	end
	u.fxLook = look or {}
	return u.fxLook
end

-- drawn on this screen (not parked, not arriving, not another player's helper on the bench)
function Atk.Drawable(u)
	return u ~= nil and not u.gone and not u.parked and not u.hidden and not (u.benched and not u.mine)
end

-- an AttackFx side: the unit's model while it is drawn, else its point
function Atk.Side(B, u)
	return { Unit = u.id, Model = (u.model and not u.parked and not u.hidden) and u.model or nil, Pos = unitCenter(B, u) }
end

local function groundOf(B, u)
	return worldPoint(B, u.x, 0, u.z).Y
end

-- a zone-local angle (direction (cos a, sin a) on the floor, BattleSim's) as AttackFx's WORLD yaw
local function worldAngle(B, a)
	local w = zoneDir(B, cos(a), sin(a))
	return atan2(w.Z, w.X)
end

-- AttackFx.Play (pcall'd) -> true only when it plays (never during the End grace: the cube fallback then)
function Atk.Play(ctx)
	local AF = Atk.Mod()
	if not AF or St.fxEndAt then
		return false
	end
	local ok, played = pcall(AF.Play, ctx)
	return ok and played == true
end

-- (battle-feel T2) the seconds since the unit's last attack (the flurry's measured tempo; nil on its first)
function Atk.Tempo(u, now)
	if u.atkAt then
		u.tempo = now - u.atkAt
	end
	u.atkAt = now
	return u.tempo
end

-- (hc-melee-fix) how far apart a pet's bites land: the shorter of its last two gaps (a walk to the next enemy is no slower biting; an
-- element attack in between is no bite). Its effects are gone before the next one (AttackFx K.BITE_CLEAR)
function Atk.Pace(u, landAt)
	local gap = u.biteAt and landAt > u.biteAt and landAt - u.biteAt or nil
	local pace = gap and min(gap, u.biteGap or gap) or nil
	u.biteAt, u.biteGap = landAt, gap
	return pace
end

-- (battle-feel T2, spec decisions 1 + 3) a melee pet's dash in, bite and hop back (AttackFx.Dash), its run ending at
-- `landAt` (os.clock): a pose only, the server keeps the pet at its rest spot (Damage.Standoff out). -> taken?
function Atk.Dash(B, a, v, landAt, element) -- (element: its element attack, not a bite)
	local AF = Atk.Mod()
	-- (hc-melee-fix F8) not Atk.Drives: a bite whose EFFECT found no room in the budget no longer sends the pet's next one back to
	-- the old lunge; the dash is a pose
	if not (AF and type(AF.Dash) == "function") or B.ended or St.fxEndAt or a.isBoss or a.ranged or not v
		or not a.model or not Atk.Drawable(a) or not Atk.Posable() then
		return false
	end
	local now = os.clock()
	a.floorY = groundOf(B, a) -- (the melee move is done over the floor: Atk.PoseOf)
	local calm, away, round = Atk.Room(B, a, v)
	local ok, r = pcall(AF.Dash, a.id, Atk.Side(B, a), Atk.Side(B, v), landAt, now, { Mine = a.mine == true, Low = St.fxLow == true, Tempo = Atk.Tempo(a, now),
		Pace = (not element) and Atk.Pace(a, landAt) or nil, Ground = a.floorY, Every = Atk.Every(a), Calm = calm, Away = away, Round = round,
		Full = a.drawScale and K.PET_SCALE * (a.scale or 1) / max(0.05, a.drawScale) or nil }) -- (the Dungeon draws a player's pets smaller: a big bear still flies as one)
	return ok and r == true
end

-- (hc-melee-swoop) a dive never covers the player nor fills the picture -> Calm (0 .. 1: how much of its height and sway it leaves out: only
-- where its body would really fill the picture, a big pet with the camera close behind it in a small room. The owner picked the curve: at
-- the distance a fight is played at it stays whole), Away (+1 / -1: it swings to its right / left, the side away from
-- a player who stands near its way; nil: whichever), Round (studs it swings out more where its way goes close past the player: they were a
-- tenth hidden behind it)
function Atk.Room(B, a, v)
	local calm, away, round = 0, nil, 0
	local p, q = unitCenter(B, a), unitCenter(B, v)
	local cam, rec = workspace.CurrentCamera, Mods.Body.Of(a.model)
	if cam and rec then
		-- (its body's box at the nearest its way comes to the camera, from the top of its rise to the enemy)
		local tall, wide = (rec.Top - rec.Y0) * rec.Scale, 2 * rec.X * rec.Scale
		local eye, from = cam.CFrame.Position, p + Vector3.new(0, K.CALM_UP, 0)
		local way = q - from
		local near = (eye - from - way * clamp((eye - from):Dot(way) / max(1, way:Dot(way)), 0, 1)).Magnitude
		local half = max(1, near - 0.5 * wide) * math.tan(math.rad(cam.FieldOfView) / 2)
		local view = cam.ViewportSize
		local fill = tall * wide / (4 * half * half * max(0.4, view.X / max(1, view.Y)))
		calm = clamp((fill - K.CALM_FILL[1]) / (K.CALM_FILL[2] - K.CALM_FILL[1]), 0, 1)
	end
	local root = Me.Root()
	if root then
		local rel, lx, lz = root.Position - p, q.X - p.X, q.Z - p.Z
		if rel.X * rel.X + rel.Z * rel.Z < K.AWAY_NEAR * K.AWAY_NEAR then
			local side = rel.Z * lx - rel.X * lz
			away = side > 0 and -1 or 1 -- (its right hand is (-lz, lx))
			local long = math.sqrt(lx * lx + lz * lz)
			local along = (rel.X * lx + rel.Z * lz) / max(0.1, long)
			if rec and along > 0 and along < long then
				round = clamp(K.ROUND + rec.X * rec.Scale - math.abs(side) / max(0.1, long), 0, K.ROUND_MAX)
			end
		end
	end
	return calm, away, round
end

-- (hc-melee-swoop) how far apart this pet's attacks are by its catalog numbers, until two of its bites have been seen (Atk.Pace)
function Atk.Every(a)
	if a.every == nil then
		local ok, s = pcall(function()
			return BattleCatalog.UnitStats(Units.Def(a.info), num(a.level, 1), "Normal", { Evo = a.evo or 0 })
		end)
		a.every = ok and type(s) == "table" and num(s.Interval, false) or false
	end
	return a.every or nil
end

-- (hc-melee-swoop) the round shadow under a battle pet
function Atk.Shade(B, u, cf)
	local AF = Mods.AttackFx
	if AF and type(AF.Shade) == "function" then
		pcall(AF.Shade, u.id, u.model, cf, groundOf(B, u))
	end
end

-- (hc-melee-fix) where a pet on its run looks -> x, z (world) | nil (AttackFx.FaceAt)
function Atk.FaceAt(u)
	local AF = Mods.AttackFx
	if u.ranged or not AF or type(AF.FaceAt) ~= "function" then
		return nil
	end
	return AF.FaceAt(u.id)
end

function Atk.Cancel(id)
	local AF = Mods.AttackFx
	if AF and type(AF.Cancel) == "function" then
		pcall(AF.Cancel, id)
	end
end

-- (evolved forms) a Rally's / Haste's aura ends with its buff, whatever else ends it: the wearer's KO, its swap, the battle's end (id nil = every aura)
function Atk.EndAura(id)
	local AF = Mods.AttackFx
	if AF and type(AF.EndAura) == "function" then
		pcall(AF.EndAura, id)
	end
end

-- every effect and pose ends now (a teardown: Leave of my team, Net.Cleanup, Stop); a pending End grace is over too
function Atk.ClearAll()
	St.fxEndAt = nil
	St.cheers = {}
	St.pre = nil -- (Task 11b: AttackFx.ClearAll drops the predicted charge too)
	for token in pairs(St.inhales) do
		Me.Hush(token)
	end
	local AF = Mods.AttackFx
	if AF and type(AF.ClearAll) == "function" then
		pcall(AF.ClearAll)
	end
	Me.Undim(nil, K.DIM_CUT) -- (Task 11) a torn-down battle never stays dark (AttackFx's own Undim came first if it could)
end

-- the battle's end (the sim's End event, or the End message if it comes first): no new effect (Atk.Play refuses),
-- the live ones get FX_END_GRACE seconds, then ClearAll; once per battle, so a late End event never cuts the
-- winners' Victory that starts after the grace
function Atk.EndSoon(B)
	if B.fxGrace or not Mods.AttackFx then
		return
	end
	B.fxGrace = true
	Atk.EndAura(nil) -- (evolved forms: the fight is over, so are its buffs)
	if not St.fxEndAt then
		St.fxEndAt = os.clock() + K.FX_END_GRACE
	end
	BattleController._wake()
end

function Atk.Update(now)
	local AF = Mods.AttackFx
	if not AF then
		return
	end
	St.fxFrame = St.frameNo -- (fix round 2, M8) the frame loop stepped AttackFx in this frame (StepsAttackFx)
	-- (Task 11b) a pressed SPECIAL whose event did not come within PRESS_WAIT: its predicted charge shatters
	local pre = St.pre
	if pre and now >= pre.untilT then
		Atk.Shatter(pre.B)
	end
	-- (battle-feel T3) a server cast whose Special did not come by its end + CAST_WAIT: its charge fades (no allocation:
	-- the records are walked in place)
	local B = St.battle
	local casts = B and B.casts
	if casts and next(casts) ~= nil then
		for id, rec in pairs(casts) do
			if now >= rec.DueAt + K.CAST_WAIT then
				Atk.EndCast(B, id, true)
			end
		end
	end
	local ok, err = pcall(AF.Update, now)
	if not ok then
		warnOnce("attackfx", "AttackFx.Update failed: " .. tostring(err))
	end
	-- the End grace: over at its deadline, or as soon as nothing plays any more
	if St.fxEndAt and (now >= St.fxEndAt or not Atk.Busy()) then
		local cheers = St.cheers or {}
		Atk.ClearAll()
		St.cheers = cheers
	end
	-- the winners' cheers wait for the grace (Net.Cheer): Victory, else the old hop
	local list = St.cheers
	if not St.fxEndAt and list and #list > 0 then
		local i = 1
		while i <= #list do
			local c = list[i]
			if now >= c.at then
				table.remove(list, i)
				if c.B == St.battle and not c.u.gone and not c.u.parked and not Atk.Lying(c.u) and not Atk.Victory(c.B, c.u, 0) then
					c.u.hopAt = now
				end
			else
				i = i + 1
			end
		end
	end
end

-- AttackFx still plays something (the frame loop stays awake)
function Atk.Busy()
	local s = Atk.Stats()
	return s ~= nil and ((s.Live or 0) + (s.Stepped or 0)) > 0
end

-- something of the pet attack VFX still needs frames (live effects, a lingering tail, the End grace, cheers waiting)
function Atk.Pending()
	if St.fxEndAt ~= nil or (St.cheers ~= nil and #St.cheers > 0) then
		return true
	end
	local s = Atk.Stats()
	return s ~= nil and ((s.Live or 0) + (s.Stepped or 0) + (s.Tails or 0)) > 0
end

function Atk.Stats()
	local AF = Mods.AttackFx
	if not AF or type(AF.Stats) ~= "function" then
		return nil
	end
	local ok, s = pcall(AF.Stats)
	return (ok and type(s) == "table") and s or nil
end

-- the poses can be drawn (PetBuilder.PoseBody / Animate opts.Pose in this build)
function Atk.Posable()
	return PetBuilder ~= nil and type(PetBuilder.PoseBody) == "function"
end

-- AttackFx drives this unit's body: loaded, poses drawable, and its last attack here was not refused (else the old
-- crouch / lunge / nudge come back until a play succeeds again)
function Atk.Drives(u)
	return (Mods.AttackFx and Atk.Posable() and u.fxDriven ~= false) and true or false
end

-- (attack effects, 2026-11-01) an area to draw: the number the server used (the event's r / length / width), else (an
-- unevolved pet's stay off the wire; an old recording) the catalog's x the caster's reach; nil when neither exists
local function areaOf(given, catalogNumber, u)
	local n = tonumber(given)
	if n and n == n and n > 0 then
		return n
	end
	n = tonumber(catalogNumber)
	if not n then
		return nil
	end
	return n * ((BattleCatalog and type(BattleCatalog.ReachOf) == "function") and BattleCatalog.ReachOf(u and u.evo) or 1)
end

-- an element attack's reach: a ranged fighter reaches out to its own range at least (BattleSim castElement's reachOut)
local function elementAreaOf(given, catalogNumber, u)
	local n = areaOf(given, catalogNumber, u)
	if n and u and u.ranged then
		return max(n, u.range)
	end
	return n
end

-- (Task 11 fix round 2, I1) the living enemies of `u` inside a Storm's zone: BattleSim's castSpecial puts the zone at the
-- aimed target (ev.tx, ev.tz) with radius ev.r (the catalog's x the caster's reach) and its
-- tickZones hits a body on the floor whose edge reaches the circle (inCircle: d <= r + its radius). The sim's Special
-- event names only the aimed target, so the effect's targets are gathered here, in the units' list order
local function stormZone(B, u, ev)
	local S = SPECIALS.Storm
	local r = areaOf(ev.r, type(S) == "table" and S.Radius or nil, u)
	local x, z = tonumber(ev.tx), tonumber(ev.tz)
	local out = {}
	if not (r and x and z) then
		return out
	end
	for _, e in ipairs(B.list) do
		if e.side ~= u.side and not e.gone and not e.benched and e.hp > 0 and e.state ~= S_DOWN then
			local dx, dz = e.x - x, e.z - z
			local reach = r + num(e.radius, 0)
			if dx * dx + dz * dz <= reach * reach then
				out[#out + 1] = e
			end
		end
	end
	return out
end

-- the hits of a played Special / Element on these sides are AttackFx's (their Hurt pose: no nudge)
local function cover(B, to, dueAt)
	for _, side in ipairs(to) do
		local t = side.Unit and B.units[side.Unit]
		if t then
			t.fxHitUntil = dueAt + K.FX_COVER
		end
	end
end

-- a play's look from the unit (AttackFxCatalog.Unit): Element (unless given), Rarity, Stage, PetId (unless given;
-- false = none: a helper buff never plays its pet's signature special)
local function lookCtx(u, ctx)
	local look = Atk.Look(u)
	ctx.Element = ctx.Element or look.Element
	ctx.Rarity = look.Rarity
	ctx.Stage = look.Stage
	if ctx.PetId == nil then
		ctx.PetId = look.PetId
	elseif ctx.PetId == false then
		ctx.PetId = nil
	end
	return ctx
end

-- a Hit: a pet's plain attack (melee swipe / ranged shot; Miss = it flies past), a boss's hit on MY pet (its Hurt;
-- other players' pets keep the nudge: a boss slam can hit a dozen pets and the budget is for the attacks). The damage
-- of a special / element / zone / burn is drawn by its own event.
-- (Task 10 review I1, Ruling 17) a hit the victim's shield absorbs: the bubble ripples (ShieldHit) on the victim at the
-- hit, in the look of the pet whose Shield it is (u.shieldBy while its shield lasts: u.shieldUntil), else the victim's
-- own. Never on a boss; a boss's hit ripples only MY pets (like its Hurt: one slam can hit a dozen pets).
-- (re-review M8) a zone / burn tick (`tick`) ripples only RIPPLE_TICK_GAP after the unit's last ripple (a Linger zone
-- ticks every 0.5 s on every shielded pet in it); a hit from an attacker always ripples
function Atk.ShieldHit(B, v, a, dueAt, tick)
	if v.isBoss or not v.model or not Atk.Drawable(v) or (a and a.isBoss and not v.mine) then
		return false
	end
	if tick and v.rippleAt and dueAt - v.rippleAt < K.RIPPLE_TICK_GAP then
		return false
	end
	-- (re-review M9) the caster's look only while its shield lasts: a shield the client never saw cast (a rejoin
	-- snapshot) ripples in the victim's own look, not in a stale caster's
	if v.shieldBy and not ((tonumber(v.shieldUntil) or 0) > os.clock()) then
		v.shieldBy = nil
	end
	local by = v.shieldBy and B.units[v.shieldBy] or nil
	local played = Atk.Play(lookCtx(by or v, { Attack = "ShieldHit", PetId = false, From = Atk.Side(B, v), Mine = v.mine == true, DueAt = dueAt, Ground = groundOf(B, v) }))
	if played then
		v.rippleAt = dueAt
	end
	return played
end

-- (evolved forms) a hit that is no swing of its own: a Double strike's extra hit flashes on the victim; a Shield's Thorns (from the wearer, to its attacker) is a thin bolt back,
-- one per RIPPLE_TICK_GAP (a boss's flurry would be a strobe). In the attacker's look: a Haste / Shield pet's flavour
-- (Pitch 2 item 5 "Bounce in" A) on a dashing biter (AttackFx.DashTwist): a Double strike is a second chomp about 0.1 s
-- after the bite, its gold sparks moved onto it; a Thorns prick snaps its head back and hops it away, the bolt on the bite
function Atk.DashTwist(biter, kind, dueAt)
	local AF = Atk.Mod()
	if not (biter and AF and type(AF.DashTwist) == "function") then
		return dueAt
	end
	local ok, at = pcall(AF.DashTwist, biter.id, kind, os.clock())
	return (ok and type(at) == "number" and at == at) and at or dueAt
end

-- (hc-melee-fix F10) how many pets of `side` fight v now: a crowd's bites draw their main pieces only (AttackFx ctx.Crowd)
function Atk.Crowd(B, v, side)
	local n = 0
	for _, e in ipairs(B.list) do
		if e.side == side and e.target == v.id and not e.gone and not e.benched and e.hp > 0 then
			n = n + 1
		end
	end
	return n
end

function Atk.HitTwist(B, ev, dueAt, v, a)
	if not a or not Atk.Drawable(v) then
		return "none"
	end
	if ev.double then
		dueAt = Atk.DashTwist(a, "Double", dueAt)
		-- (look review r2, major 1) Flinch: the victim (From: the sparks are on it) is re-hit at DOUBLE_FLINCH on the second
		-- chomp, its Hurt stacking on the bite's (AttackFx); without it no Hurt was scheduled and the mock's second jolt
		-- never played
		return Atk.Play(lookCtx(a, { Attack = "Special", Kind = "Haste", Twist = "DoubleHit", From = Atk.Side(B, v), Flinch = K.DOUBLE_FLINCH, Biter = a.id,
			Mine = a.mine == true, DueAt = dueAt, Ground = groundOf(B, v) }))
	end
	if not Atk.Drawable(a) or (a.thornAt and dueAt - a.thornAt < K.RIPPLE_TICK_GAP) then
		return "none"
	end
	a.thornAt = dueAt
	local prick = Atk.DashTwist(v, "Thorns", dueAt)
	-- (gate review r0 minor) a fighter's bite lands Melee.In after its Hit: the prick's flash and number wait for it (hitPlay)
	ev.fxPrick = prick - dueAt
	dueAt = prick
	return Atk.Play(lookCtx(a, { Attack = "Special", Kind = "Shield", Twist = "Thorns", From = Atk.Side(B, a), To = Atk.Side(B, v), Biter = v.id, Mine = a.mine == true, DueAt = dueAt, Ground = groundOf(B, a) }))
end

-- the Hit's own play (Atk.Hit): its result and the seconds its impact lands after dueAt (a ranged shot's flight)
local function hitPlay(B, ev, dueAt, v, a)
	if ev.special or ev.element or ev.zone or ev.burn then
		return "none", 0
	end
	if ev.double or ev.thorns then
		local played = Atk.HitTwist(B, ev, dueAt, v, a)
		-- (Pitch 2 item 5, gate review r0 minor: "On Thorns it flashes") a Thorns hit on a dashing biter lands on its prick
		-- (AttackFx.DashTwist): a player's fighter bites Melee.In after its Hit, so the Hit (the biter's flash, the number)
		-- and the biter's next events wait that long, as the bite's own do (an NPC's prick is on the event: no wait)
		local late = ev.thorns and num(ev.fxPrick, 0) or 0
		if late > K.PRICK_LATE_MIN then
			ev.fxLate = min(late, K.FX_LATE_MAX)
			return played, ev.fxLate
		end
		return played, 0
	end
	if ev.tele or (a and a.isBoss) then
		if ev.miss or v.isBoss or not v.mine or not Atk.Drawable(v) then
			return "none", 0
		end
		local el = a and Atk.Look(a).Element or nil
		return Atk.Play(lookCtx(v, { Attack = "Hurt", Element = el, From = Atk.Side(B, v), Mine = true, Crit = ev.crit == true, DueAt = dueAt, Ground = groundOf(B, v) })), 0
	end
	if not a or not Atk.Drawable(a) then
		return "none", 0
	end
	local ctx = lookCtx(a, {
		Attack = a.ranged and "Ranged" or "Melee", From = Atk.Side(B, a), To = Atk.Side(B, v), Mine = a.mine == true,
		Crit = ev.crit == true, Strong = num(ev.elem, 1) > 1, Miss = ev.miss == true, DueAt = dueAt, Ground = groundOf(B, a),
		Crowd = Atk.Crowd(B, v, a.side),
	})
	local AF = not a.ranged and Mods.AttackFx or nil
	-- (... now, too: a fighter's dash starts here, and a pet still in its cast cannot; the cast over by the bite's time, its claws came alone)
	if AF and type(AF.Casts) == "function" and (AF.Casts(a.id, dueAt) or (not (a.dashedAt and os.clock() - a.dashedAt < K.DASH_SEEN) and AF.Casts(a.id, os.clock()))) then
		-- (hc-melee-swoop) its special has its body just now: the bite is only its number and the enemy's jolt (claws and ice on an enemy twelve
		-- studs from the pet were what the owner filmed)
		if ev.miss or v.isBoss or not Atk.Drawable(v) then
			return true, 0 -- (nothing to draw, and no cube lunge of a pet that casts)
		end
		return Atk.Play(lookCtx(v, { Attack = "Hurt", Element = ctx.Element, From = Atk.Side(B, v), Mine = v.mine == true, Crit = ev.crit == true, DueAt = dueAt, Ground = groundOf(B, v) })), 0
	end
	-- (battle-feel T2) a melee bite is a dash: an NPC's was scheduled by its Windup (landing on this hit); a fighter's
	-- (no Windup) dashes now and lands Melee.In later, the Hit's number and the victim's next events held that long
	local dashLate = 0
	if not a.ranged then
		local now = os.clock()
		if a.dashedAt and now - a.dashedAt < K.DASH_SEEN then
			ctx.Dashed = true
			a.dashedAt = nil
		elseif type(a.owner) == "number" then -- (a player's fighter: an NPC's every bite follows its Windup)
			local M = Config.Battle and Config.Battle.Feel and Config.Battle.Feel.Melee
			local inS = M and num(M.In, 0.3) or 0.3
			if M and M.Dash == true and Atk.Dash(B, a, v, dueAt + inS) then
				ctx.Dashed = true
				ctx.DueAt = dueAt + inS
				dashLate = inS
			end
		else
			-- (hc-melee-fix F8) a computer pet's hit whose Windup this client never saw (it joined just then): the bite on the spot
			ctx.Dashed = Atk.Dash(B, a, v, dueAt) or nil
		end
	end
	local played = Atk.Play(ctx)
	a.fxDriven = played or ctx.Dashed == true
	ev.fxDashed = ctx.Dashed == true
	-- a ranged shot keeps its flight (AttackFx MinTravel): its impact may land after the event's time; Net.Events
	-- then plays the Hit (number, flash) and the victim's next events that much later, so they land with the shot
	local late = played and (dashLate > 0 and dashLate or tonumber(ctx.ImpactLate)) or 0
	if late == late and late > 0 then
		ev.fxLate = min(late, K.FX_LATE_MAX)
		return played, ev.fxLate
	end
	return played, 0
end

function Atk.Hit(B, ev, dueAt)
	local v = B.units[tonumber(ev.to) or -1]
	local a = ev.from ~= nil and B.units[tonumber(ev.from) or -1] or nil
	if not v or (ev.from ~= nil and not a) then
		return nil
	end
	local played, late = hitPlay(B, ev, dueAt, v, a)
	-- (any absorbed hit: a plain attack, a special's, an element's, a zone's; the attack's own effect is apart). After
	-- the hit's play (re-review I3): a ranged shot's ripple lands with the shot (dueAt + its late), like the BLOCK
	-- number, the Hurt pose and the impact (Net.Events holds them by ev.fxLate)
	if num(ev.absorbed, 0) > 0 and not ev.miss then
		Atk.ShieldHit(B, v, a, dueAt + late, (ev.zone or ev.burn) and true or false)
	end
	return played
end

-- (Task 11b) my SPECIAL press: when my own view says it can go (my fighter drawn, it has a special, the meter full in
-- the latest snapshot, not stunned / casting / down, the fight on), its charge shows at once on my fighter
-- (AttackFx.Precharge: the glow + motes, the rim, the inhale, the held Cast pose), aimed at my lock (else its snapshot
-- target). Its Special event takes it over (Atk.Special: impact still on the event's time); a rejected Order (Net.Pre)
-- or PRESS_WAIT without the event (Atk.Update) shatters it
function Atk.PreCharge(B, now)
	local f = B and B.fighterId and B.units[B.fighterId] or nil
	-- (fix round 2) never on a fighter whose KO arrived (Atk.Lying): a held auto-swap keeps it my fighter till its impact
	if not f or B.ended or B.simEnded or St.fxEndAt or not f.model or not Atk.Drawable(f) or Atk.Lying(f) then
		return false
	end
	local kind = type(f.special) == "table" and f.special.Kind or nil
	if type(kind) ~= "string" or kind == "" or num(f.meter, 0) < METER_MAX or num(f.hp, 0) <= 0 then
		return false
	end
	if f.state == S_STUNNED or f.state == S_CASTING or f.state == S_DOWN or f.state == S_BENCHED then
		return false
	end
	if St.pre and St.pre.B == B and St.pre.unit == f.id and now < St.pre.untilT then
		return false -- (fix round 1, M4) a second press while the first waits: one prediction (the sim answers the first)
	end
	local AF = Atk.Mod()
	if not AF or type(AF.Precharge) ~= "function" then
		return false
	end
	local tgt = (B.lock and B.units[B.lock]) or (f.target and B.units[f.target]) or nil
	local to = nil
	if tgt and not tgt.gone and not SUPPORT_KINDS[kind] then
		to = { Atk.Side(B, tgt) }
	end
	local ok, played = pcall(AF.Precharge, lookCtx(f, {
		Kind = kind, From = Atk.Side(B, f), To = to, Mine = true, Seconds = K.PRESS_WAIT, Ground = groundOf(B, f), Now = now,
	}))
	if ok and played == true then
		St.pre = { B = B, unit = f.id, t0 = now, untilT = now + K.PRESS_WAIT }
		return true
	end
	return false
end

-- (Task 11b) the predicted charge breaks (refused / no event): AttackFx's shards + Recoil + the "interrupted" sound;
-- `quiet` = it just fades (its Special came but could not play). (fix round 1, I3 / M5) quiet too when the fighter is
-- no longer up (KO'd: its KO arrived or it is drawn down) or no longer my fighter (swapped out): no shards, Recoil or
-- "interrupted" sound on a downed or benched pet
function Atk.Shatter(B, quiet)
	local p = St.pre
	St.pre = nil
	local AF = Mods.AttackFx
	if not p or not AF or type(AF.Shatter) ~= "function" then
		return false
	end
	local PB = p.B or B
	local u = PB and PB.units[p.unit]
	if not u or u.gone or u.parked or u.benched or Atk.Lying(u) or (PB.fighterId ~= nil and PB.fighterId ~= p.unit) then
		quiet = true
	end
	local ok, r = pcall(AF.Shatter, p.unit, os.clock(), quiet == true)
	return ok and r == true
end

-- (battle-feel T3, spec decision 6) the server's real cast starts (the Cast event's arrival; ev.at = the sim time its
-- effects land): the charge shows on the caster for everyone (AttackFx.Precharge, the glow + motes, rim, inhale, the
-- held Cast pose), due at `at` on the render clock; B.casts[unit] = { Kind, DueAt } until its Special takes it over
-- (Atk.Special), a CastBreak / a KO ends it (Atk.EndCast) or DueAt + CAST_WAIT passes (Atk.Update: a quiet fade). My own
-- press keeps its prediction (St.pre): its wait is extended to the cast's end + CAST_WAIT
function Atk.Cast(B, ev, dueAt)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return nil
	end
	if u.isBoss or not Atk.Drawable(u) then
		return "none"
	end
	local now = os.clock()
	local due = now + max(0, num(ev.at, B.renderT) - B.renderT)
	if due < dueAt then
		due = dueAt
	end
	local kind = tostring(ev.kind or "")
	B.casts = B.casts or {}
	local pre = St.pre
	if pre and pre.B == B and pre.unit == u.id then
		pre.untilT = max(pre.untilT, due + K.CAST_WAIT)
		B.casts[u.id] = { Kind = kind, DueAt = due }
		return true
	end
	local AF = Atk.Mod()
	if not AF or type(AF.Precharge) ~= "function" or not u.model or St.fxEndAt or Atk.Lying(u) then
		return false
	end
	local to = nil
	local tgt = B.units[tonumber(ev.target) or -1]
	if tgt and not tgt.gone and not SUPPORT_KINDS[kind] then
		to = { Atk.Side(B, tgt) }
	end
	local ok, played = pcall(AF.Precharge, lookCtx(u, {
		Kind = kind, From = Atk.Side(B, u), To = to, Mine = u.mine == true, Seconds = max(0.1, due - now), Ground = groundOf(B, u), Now = now,
		Form = tonumber(ev.form),
	}))
	if ok and played == true then
		B.casts[u.id] = { Kind = kind, DueAt = due }
		return true
	end
	return false
end

-- (battle-feel T3) a unit's cast ends without its Special (a CastBreak, its KO, the wait over): its charge shatters
-- (shards for mine unless `quiet`; another unit's only fades) and the record goes. My press's prediction: Atk.Shatter
function Atk.EndCast(B, id, quiet)
	local rec = B.casts and B.casts[id]
	if B.casts then
		B.casts[id] = nil
	end
	if St.pre and St.pre.unit == id then
		return Atk.Shatter(B, quiet)
	end
	local AF = Mods.AttackFx
	if not rec or not AF or type(AF.Shatter) ~= "function" then
		return false
	end
	local u = B.units[id]
	local loud = not quiet and u ~= nil and u.mine == true and not u.gone and not u.parked and not u.benched and not Atk.Lying(u)
	local ok, r = pcall(AF.Shatter, id, os.clock(), not loud)
	return ok and r == true
end

-- a Special: the caster's kind (its signature for the 12 top pets: PetId), at its targets / allies / the aimed spot.
-- (Task 11b) my pressed Special takes over its predicted charge (Precharged: backdated to the press, impact on dueAt);
-- every other one (bots, NPCs, allies, enemies, my pet with no press) gets its charge back: LateMax, the impact up to
-- LATE_MAX after dueAt (ev.fxSpLate: Net.Events holds this special's hits, the KOs they cause and a last gasp till then).
-- A Pounce never lands late: the server moves a pouncing bot onto its target at the event, its leap must land then
function Atk.Special(B, ev, dueAt)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return nil
	end
	if u.isBoss or not Atk.Drawable(u) then
		return "none"
	end
	local kind = tostring(ev.kind or "")
	local to, seen = {}, {}
	local function add(id)
		local t = B.units[tonumber(id) or -1]
		if t and not seen[t] and not t.gone then
			seen[t] = true
			to[#to + 1] = Atk.Side(B, t)
		end
	end
	if kind == "Heal" then
		for _, h in ipairs(type(ev.heals) == "table" and ev.heals or {}) do
			add(type(h) == "table" and h[1] or nil)
		end
	elseif kind == "Shield" then
		for _, id in ipairs(type(ev.shields) == "table" and ev.shields or {}) do
			add(id)
		end
	else
		add(ev.target) -- the aimed target first (AttackFx aims at To[1])
		for _, id in ipairs(type(ev.targets) == "table" and ev.targets or {}) do
			add(id)
		end
		if kind == "Storm" then -- (fix round 2, I1) + every other enemy in the zone (the event carries only the aimed one)
			for _, e in ipairs(stormZone(B, u, ev)) do
				add(e.id)
			end
		end
	end
	if #to == 0 then
		if SUPPORT_KINDS[kind] then
			add(u.id)
		else
			to[1] = { Pos = worldPoint(B, num(ev.tx, u.x), u.centerY or 1.5, num(ev.tz, u.z)) } -- (nobody in reach)
		end
	end
	local pre = St.pre
	local precharged = pre ~= nil and pre.B == B and pre.unit == u.id
	if precharged then
		St.pre = nil
	end
	-- (battle-feel T3) a Special after its server cast (a Cast record, or the event's `at`): the charge the Cast started
	-- hands over, the travel given back up to TRAVEL_HOLD (old recordings with neither: LATE_MAX as before)
	local rec = B.casts and B.casts[u.id]
	if B.casts then
		B.casts[u.id] = nil
	end
	local castDriven = rec ~= nil or tonumber(ev.at) ~= nil
	local castPre = false
	if rec and not precharged then
		local AF = Mods.AttackFx
		castPre = AF ~= nil and type(AF.Precharging) == "function" and AF.Precharging(u.id) ~= nil
	end
	local lateMax = nil
	if kind ~= "Pounce" then
		if castDriven then
			lateMax = K.TRAVEL_HOLD
		elseif not precharged then
			lateMax = K.LATE_MAX
		end
	end
	local S = SPECIALS[kind] or {}
	-- (evolved forms) a form's look: the pack's real charge line (the sim's floor space -> the world); a Rally's / Haste's aura, to the buff's end as it plays on the render clock
	local line = nil
	if tonumber(ev.x0) and tonumber(ev.z0) then
		local p = worldPoint(B, tonumber(ev.x0), 0, tonumber(ev.z0))
		line = { X0 = p.X, Z0 = p.Z, Angle = worldAngle(B, num(ev.angle, 0)), Length = num(ev.length, 0), Width = num(ev.width, 4) }
	end
	local seconds, scale = nil, nil
	if (kind == "Rally" or kind == "Haste") and tonumber(ev["until"]) then
		local simNow = B.haveOffset and (os.clock() + B.offset) or B.renderT
		seconds = (tonumber(ev["until"]) - simNow) + (dueAt - os.clock())
		scale = (kind == "Rally") and (K.AURA_SCALE[num(ev.form, 0)] or K.AURA_SCALE[0]) or nil
	end
	local ctx = lookCtx(u, {
		Attack = "Special", Kind = kind, From = Atk.Side(B, u), To = to, Mine = u.mine == true, DueAt = dueAt,
		Angle = tonumber(ev.angle) and worldAngle(B, tonumber(ev.angle)) or nil, Ground = groundOf(B, u),
		Radius = areaOf(ev.r, S.Radius, u), Length = areaOf(ev.length, S.Length, u), Width = areaOf(ev.width, S.Width, u),
		Precharged = (precharged or castPre) or nil, LateMax = lateMax,
		Form = tonumber(ev.form), Line = line, Seconds = seconds, Scale = scale,
	})
	local played = Atk.Play(ctx)
	u.fxDriven = played
	if precharged and not played then
		St.pre = pre
		Atk.Shatter(B, true) -- (the Special came but could not play: its prediction fades, no "interrupted" cue)
	elseif castPre and not played then
		local AF = Mods.AttackFx
		pcall(AF.Shatter, u.id, os.clock(), true) -- (battle-feel T3: the cast's charge just fades)
	end
	if played then
		local late = tonumber(ctx.ImpactLate) or 0
		if late == late and late > 0 then
			ev.fxSpLate = min(late, castDriven and K.TRAVEL_HOLD or K.LATE_MAX)
		end
		cover(B, to, dueAt)
		if kind == "Storm" then
			u.stormFxUntil = dueAt + 1 -- its Zone draws only the damage field (AttackFx's cloud rains)
		end
		-- (evolved forms) a stage-2 Pounce's Landing burst, at its real radius, round the target: no event of its own
		if tonumber(ev.burstR) then
			local struck = {}
			for _, id in ipairs(type(ev.burstTargets) == "table" and ev.burstTargets or {}) do
				local t = B.units[tonumber(id) or -1]
				if t and not t.gone then
					struck[#struck + 1] = Atk.Side(B, t)
				end
			end
			Atk.Play(lookCtx(u, {
				Attack = "Special", Kind = kind, Twist = "Landing", From = { Unit = u.id, Pos = worldPoint(B, num(ev.tx, u.x), u.centerY or 1.5, num(ev.tz, u.z)) }, To = struck,
				Radius = tonumber(ev.burstR), Mine = u.mine == true, DueAt = dueAt, Ground = groundOf(B, u),
			}))
			cover(B, struck, dueAt)
		end
	end
	return played
end

-- an element attack (Cone / Circle / Line of BattleCatalog.ElementAttacks) along the event's aim
function Atk.Element(B, ev, dueAt)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return nil
	end
	if u.isBoss or not Atk.Drawable(u) then
		return "none"
	end
	Atk.Look(u) -- (loads AttackFxCatalog)
	local cat = Mods.FxCat or nil
	local element = ev.element
	if not (cat and type(cat.Elements) == "table" and type(element) == "string" and cat.Elements[element]) then
		element = nil -- (lookCtx: the unit's own)
	end
	local shape = ev.shape
	local def = BattleCatalog and type(BattleCatalog.ElementAttacks) == "table" and BattleCatalog.ElementAttacks[ev.element] or nil
	local radius, length, width = nil, nil, nil
	if type(def) == "table" then
		if shape == "Line" then
			length, width = elementAreaOf(ev.length, def.Length, u), areaOf(ev.width, def.Width, u)
		elseif shape == "Circle" then
			radius = elementAreaOf(ev.r, def.Radius, u)
		else
			radius = elementAreaOf(ev.length, def.Length, u)
		end
	end
	-- the targets, the one nearest the aimed point first (AttackFx aims at To[1])
	local tx, tz = num(ev.tx, u.x), num(ev.tz, u.z)
	local list = {}
	for _, id in ipairs(type(ev.targets) == "table" and ev.targets or {}) do
		local t = B.units[tonumber(id) or -1]
		if t and not t.gone then
			list[#list + 1] = t
		end
	end
	table.sort(list, function(p, q)
		local dp = (p.x - tx) * (p.x - tx) + (p.z - tz) * (p.z - tz)
		local dq = (q.x - tx) * (q.x - tx) + (q.z - tz) * (q.z - tz)
		if dp ~= dq then
			return dp < dq
		end
		return p.id < q.id
	end)
	local to = {}
	for i, t in ipairs(list) do
		to[i] = Atk.Side(B, t)
	end
	-- (feel-balance Task 2) a melee pet with a standoff dashes in for its element too (the server grows it from the bite
	-- point it sends as ev.x / ev.z): the same dash as a bite, landing on the element's time; its Circle stands there
	local center = (shape == "Circle" and u.ranged) and worldPoint(B, tx, u.centerY or 1.5, tz) or nil
	local dashed = false
	if not u.ranged and list[1] then
		local ex, ez = num(ev.x, u.x), num(ev.z, u.z)
		dashed = Atk.Dash(B, u, list[1], dueAt, true)
		if dashed and shape == "Circle" and ((ex - u.x) * (ex - u.x) + (ez - u.z) * (ez - u.z)) > 0.25 then
			center = worldPoint(B, ex, u.centerY or 1.5, ez)
		end
	end
	local played = Atk.Play(lookCtx(u, {
		Attack = "Element", Shape = shape, Element = element, From = Atk.Side(B, u), To = (#to > 0) and to or nil,
		Angle = worldAngle(B, num(ev.angle, 0)), Radius = radius, Length = length, Width = width, Mine = u.mine == true, DueAt = dueAt,
		Ground = groundOf(B, u), Form = tonumber(ev.form),
		-- (evolved forms: a ranged pet's Circle stands on its aim point; the sim's too)
		Center = center,
		Dashed = dashed or nil, -- (the dash is the caster's body motion: no Cast / Strike pose over it)
	}))
	u.fxDriven = played
	if played then
		cover(B, to, dueAt)
	end
	return played
end

-- (evolved forms) a form's delayed hit (the Twist event, BattleSim's header has its fields): one effect of AttackFxCatalog.Twists in the caster's look, at the point the sim used.
-- The caster does not cast again; To = whoever it reached. A special's twist = its kind's, an element's: the element's
function Atk.Twist(B, ev, dueAt)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return nil
	end
	if u.isBoss or not Atk.Drawable(u) then
		return "none"
	end
	local kind = tostring(ev.kind or "")
	local special = SPECIALS[kind] ~= nil
	local function sides(list, first)
		local out = {}
		for _, entry in ipairs(type(list) == "table" and list or {}) do
			local t = B.units[tonumber(first and entry[1] or entry) or -1]
			if t and not t.gone then
				out[#out + 1] = Atk.Side(B, t)
			end
		end
		return out
	end
	local at = nil
	if tonumber(ev.x) and tonumber(ev.z) then
		at = worldPoint(B, tonumber(ev.x), u.centerY or 1.5, tonumber(ev.z))
	end
	local from, to, center = Atk.Side(B, u), sides(ev.targets), nil
	if type(ev.heals) == "table" then -- (Lingering on each ally healed; Starfall falls on the caster: AttackFx has no one else to flinch)
		to = (tostring(ev.twist) == "Lingering") and sides(ev.heals, true) or {}
	elseif type(ev.shields) == "table" then
		to = sides(ev.shields)
	elseif tonumber(ev.tx) and at then -- (Forked: from the last one struck to the next, wherever they have moved on the screen)
		from = { Unit = u.id, Pos = at }
		local t = tonumber(ev.targets and ev.targets[1])
		to = { { Unit = t, Pos = worldPoint(B, tonumber(ev.tx), u.centerY or 1.5, num(ev.tz, 0)) } }
	elseif tostring(ev.twist) == "Twin" then
		-- (a line from where the caster stands now: the sim's too)
		from = Atk.Side(B, u)
	elseif not special and tonumber(ev.r) then -- (an element's circle stands on the point; From stays the caster: its own effect's area)
		center = at
	elseif at and tostring(ev.twist) ~= "Chill" then
		from = { Unit = u.id, Pos = at }
	end
	local played = Atk.Play(lookCtx(u, {
		Attack = special and "Special" or "Element", Kind = special and kind or nil, Element = (not special) and kind or nil, Twist = tostring(ev.twist or ""),
		From = from, To = (#to > 0) and to or nil, Center = center, Mine = u.mine == true, DueAt = dueAt, Ground = groundOf(B, u),
		Angle = tonumber(ev.angle) and worldAngle(B, tonumber(ev.angle)) or nil, AimFixed = tonumber(ev.angle) and true or nil,
		Radius = tonumber(ev.r), Length = tonumber(ev.length), Width = tonumber(ev.width), Band = tonumber(ev.band),
	}))
	if played and not ev.heals and not ev.shields and tostring(ev.twist) ~= "Chill" then
		cover(B, to, dueAt)
	end
	return played
end

-- a KO: the element-coloured poof + the Ko pose (tumbles, then holds: the pet lies until it is parked)
function Atk.Ko(B, ev, dueAt)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return nil
	end
	if u.isBoss or not u.model or not Atk.Drawable(u) then
		return "none"
	end
	local played = Atk.Play(lookCtx(u, { Attack = "Ko", From = Atk.Side(B, u), Mine = u.mine == true, DueAt = dueAt, Ground = groundOf(B, u) }))
	if played then
		u.koAt = dueAt
		u.poofed = true -- (AttackFx's poof replaces the cube poof)
	end
	return played
end

-- a helper's buff on its fighter: the support special it is like (Heal / Shield / Rally / Haste) on the fighter
function Atk.Buff(B, ev, dueAt)
	local h = B.units[tonumber(ev.unit) or -1]
	local f = B.units[tonumber(ev.target) or -1]
	if not h or not f then
		return nil
	end
	if f.isBoss or not f.model or not Atk.Drawable(f) then
		return "none"
	end
	local def = BattleCatalog and type(BattleCatalog.Buffs) == "table" and BattleCatalog.Buffs[tostring(ev.kind)] or nil
	local kind = BUFF_LOOK[(type(def) == "table" and def.Effect) or tostring(ev.kind)] or "Rally"
	-- (another player's helper is not drawn: the buff rises from its fighter)
	local from = (h.model and Atk.Drawable(h)) and Atk.Side(B, h) or { Pos = unitCenter(B, f) }
	return Atk.Play(lookCtx(h, { Attack = "Special", Kind = kind, PetId = false, From = from, To = { Atk.Side(B, f) }, Mine = h.mine == true, DueAt = dueAt, Ground = groundOf(B, f) }))
end

-- a Swap: the incoming pet's entrance (Victory: hop-spin + sparkles)
function Atk.Swap(B, ev, dueAt)
	local inc = B.units[tonumber(ev["in"]) or -1]
	if not inc then
		return nil
	end
	if inc.isBoss or not inc.model or not Atk.Drawable(inc) then
		return "none"
	end
	return Atk.Play(lookCtx(inc, { Attack = "Victory", From = Atk.Side(B, inc), Mine = inc.mine == true, DueAt = dueAt, Ground = groundOf(B, inc) }))
end

-- the winners' cheer (Net.End): Victory after `delay` seconds; false = the old hop
-- a pet that is KO'd (its Ko played, or drawn down) lies until it is parked: it never cheers (Task 8 fix round 3: the
-- KO pose pin; a KO in the End batch had the pet hop up into Victory 1.4 s after the End)
function Atk.Lying(u)
	return u.koAt ~= nil or u.state == S_DOWN or (tonumber(u.hp) or 1) <= 0
end

function Atk.Victory(B, u, delay)
	if not Atk.Mod() or u.isBoss or not u.model or not Atk.Drawable(u) then
		return false
	end
	return Atk.Play(lookCtx(u, { Attack = "Victory", From = Atk.Side(B, u), Mine = u.mine == true, Now = os.clock() + delay, Ground = groundOf(B, u) }))
end

-- one event: true = AttackFx plays it (the handler draws no cube effect), false = refused (the handler's cube Fx.*),
-- "none" = nothing of AttackFx's, nil = a unit it names is not known yet (asked again when the event plays)
function Atk.Event(B, ev, dueAt)
	if B.ended or not Atk.Mod() then
		return "none"
	end
	local t = ev.type
	if t == EV.Hit then
		return Atk.Hit(B, ev, dueAt)
	elseif t == EV.Special then
		return Atk.Special(B, ev, dueAt)
	elseif t == (EV.Cast or "Cast") then
		return Atk.Cast(B, ev, dueAt)
	elseif t == (EV.Element or "Element") then
		return Atk.Element(B, ev, dueAt)
	elseif t == EV.KO then
		return Atk.Ko(B, ev, dueAt)
	elseif t == (EV.Buff or "Buff") then
		return Atk.Buff(B, ev, dueAt)
	elseif t == (EV.Swap or "Swap") then
		return Atk.Swap(B, ev, dueAt)
	elseif t == (EV.Twist or "Twist") then
		return Atk.Twist(B, ev, dueAt)
	end
	return "none"
end

-- an event ARRIVES (Net.Events): its effect starts now with the impact due when the event plays on the render clock
-- (`lead` seconds from now: the charge beat; AttackFx shortens the charge when the lead is short)
function Atk.Arrive(B, ev, lead)
	if not Atk.EVENTS[ev.type] then
		return
	end
	local ok, r = pcall(Atk.Event, B, ev, os.clock() + lead)
	if not ok then
		warnOnce("attackfx_" .. tostring(ev.type), "AttackFx for " .. tostring(ev.type) .. " failed: " .. tostring(r))
	elseif r ~= nil then
		B.fxEv[ev] = r
	end
end

-- the handler's answer when the event plays: did AttackFx play it? (an event that arrived before a unit it names was
-- known is played now, impact at once)
function Atk.Result(B, ev)
	local r = B.fxEv[ev]
	if r ~= nil then
		B.fxEv[ev] = nil
	else
		local ok, res = pcall(Atk.Event, B, ev, os.clock())
		r = ok and res or false
	end
	return r == true
end

-- PetBuilder.PoseBody of a pose (identity without one)
local function poseBody(pose)
	Atk.bodyOpts.Pose = pose
	local ok, cf = pcall(PetBuilder.PoseBody, Atk.bodyOpts)
	Atk.bodyOpts.Pose = nil
	return (ok and typeof(cf) == "CFrame") and cf or IDENTITY
end

-- the battle idle (PetPoses IdleBattle: breathing, a glance every 2-4 s) shows while AttackFx drives the unit and
-- nothing else does: not on Low graphics (the light path keeps the old drawing), not while down, stunned, winding,
-- dashing or moving under the player's input (my fighter: `busy`), never on a boss
function Atk.Idles(u, down, busy)
	return not busy and not down and not u.windup and not St.fxLow and u.state ~= S_STUNNED and u.state ~= S_DASHING
		and not u.dashAt and Atk.Drives(u)
end

-- the body offset of an AttackFx pose (pose studs), its crossfade in it: the pose before it, itself perhaps still fading in
-- (AttackFx.Pose Prev / Blend, at most three deep)
function Atk.BodyOf(u, ps, base)
	local body = poseBody(ps)
	-- (battle-feel T2) a dash's place along its way: the held Forward, (hc-melee-fix) Side, and Low: down from its hover onto its paws
	local fwd, side, low = num(ps.Forward, 0), num(ps.Side, 0), num(ps.Low, 0)
	local drop = 0
	if low > 0 and u.floorY and u.down and typeof(base) == "Vector3" then
		drop = low * (base.Y - u.floorY - u.down - num(ps.Hover, 0)) / num(u.pbScale, 1)
	end
	if fwd ~= 0 or side ~= 0 or drop ~= 0 then
		body = CFrame.new(side, -drop, -fwd) * body
	end
	local blend = num(ps.Blend, 1)
	if type(ps.Prev) == "table" and blend < 1 then
		body = Atk.BodyOf(u, ps.Prev, base):Lerp(body, clamp(blend, 0, 1))
	end
	return body
end

-- the pose a battle pet shows now -> pose (PetBuilder.Animate opts.Pose) and its body offset (studs x the build
-- scale, for the root write: root = frame * body), or nil, nil (no pose: exactly the old drawing). In order:
-- AttackFx's pose (its crossfade honoured: Prev -> current over Blend); the Ko pose held after AttackFx let it go
-- (the End's ClearAll: the pet still lies there); PetPoses' Windup held while the snapshot says Winding (the dash
-- cue's crouch, for a unit AttackFx drives); the battle idle (Atk.Idles; P = time + a per-unit phase, so the pets do
-- not breathe or glance in step). A switch between those sources crossfades over AttackFx.CROSSFADE like AttackFx's
-- own Prev / Blend: the body blends, Animate keeps the previous pose for the first half. `base` = the unit's drawn spot
-- (world, before the pose): AttackFx.Pose shortens a Pounce leap by what the server's slide to the target has covered.
-- (hc-melee-fix) `frame` = the CFrame it is drawn at before the pose (its Position = base): a dash is aimed from it, at this
-- frame's time. Returns the body offset with the pet's way down onto its paws in it (AttackFx.Pose: Low)
function Atk.PoseOf(u, now, down, busy, animate, base, frame)
	local AF = Mods.AttackFx
	if not AF or u.isBoss or not Atk.Posable() then
		return nil, nil
	end
	if animate == false and not u.poseSwitch and u.poseSrc ~= "fx" and not u.knocked then
		return u.poseLast, u.poseScaled -- a strided frame: the last pose rides along (Units.CarryLoose); an attack pose
		-- (src "fx") still runs so its body offset (the Strike lunge) moves every frame
	end
	local pose, body, src = nil, nil, nil
	local ok, ps = pcall(AF.Pose, u.id, base, frame, now) -- (base: the drawn spot; a Pounce lands where the server slides the pet)
	if ok and type(ps) == "table" and type(ps.Name) == "string" then
		local cur = u.poseCur or {}
		u.poseCur = cur
		-- (Pitch 2 item 5) Feet: the model's paw lines (the melee motion pivots about them: nothing sinks or slides)
		cur.Name, cur.P, cur.Ranged, cur.Amp, cur.Reach, cur.Feet = ps.Name, ps.P, ps.Ranged, ps.Amp, ps.Reach, ps.Feet
		pose, src = cur, "fx"
		body = Atk.BodyOf(u, ps, base)
		if type(ps.Prev) == "table" and num(ps.Blend, 1) < 0.5 then
			pose = ps.Prev
		end
	else
		local hold = u.poseHold or {}
		u.poseHold = hold
		if down and u.koAt then
			hold.Name, hold.P, hold.Ranged = "Ko", clamp((now - u.koAt) / K.KO_TIME, 0, 1), false
			src = "ko"
		elseif u.windup and not down and Atk.Drives(u) then
			hold.Name, hold.P, hold.Ranged = "Windup", min(K.WINDUP_HOLD, max(0, now - (u.windAt or now)) / K.WINDUP_IN * 0.5), u.ranged == true
			-- (Pitch 2 item 5) the melee wind-up rocks back about the hind paws (AttackFx.FeetOf: read once per model)
			hold.Feet = (not u.ranged and type(AF.FeetOf) == "function") and AF.FeetOf(u.model) or nil
			src = "hold"
		elseif Atk.Idles(u, down, busy) then
			hold.Name, hold.P, hold.Ranged = "IdleBattle", now + u.phase * K.IDLE_PHASE, false
			src = "idle"
		end
		if src then
			pose, body = hold, poseBody(hold)
		end
	end
	if src ~= u.poseSrc then
		-- the crossfade starts from what was shown (an IdleBattle keeps running while it fades out)
		u.poseSrc = src
		u.poseFrom = u.poseBody
		u.poseSwitch = now
		-- (look review r3 minor: "the first bite's snap is drawn softer than the mock": 0.12 s from the hit drew 0.069 of
		-- the knock-back's 0.106 at hit + 0.07; a re-hit, inside AttackFx, played in full) a hit's Hurt fades in over the
		-- hit stop, while its victim is held still: the knock-back after it is drawn at full strength
		u.poseFade = (src == "fx" and ps and ps.Name == "Hurt") and num(AF.HIT_STOP, 0.05) or num(AF.CROSSFADE, 0.12)
		local from = u.poseFromPose or {}
		u.poseFromPose = from
		from.Name, from.P, from.Ranged, from.Amp, from.Reach = u.poseShown, u.poseShownP, u.poseShownRanged, u.poseShownAmp, u.poseShownReach
	end
	if u.poseSwitch then
		local w = (now - u.poseSwitch) / num(u.poseFade, num(AF.CROSSFADE, 0.12))
		if w < 1 then
			body = (u.poseFrom or IDENTITY):Lerp(body or IDENTITY, max(0, w))
			local from = u.poseFromPose
			if w < 0.5 and from and from.Name then
				if from.Name == "IdleBattle" then
					from.P = now + u.phase * K.IDLE_PHASE
				end
				pose = from
			end
		else
			u.poseSwitch, u.poseFrom = nil, nil
		end
	end
	u.poseBody = body
	u.poseShown = pose and pose.Name or nil
	u.poseShownP = pose and pose.P or nil
	u.poseShownRanged = pose and pose.Ranged or nil
	u.poseShownAmp = pose and pose.Amp or nil
	u.poseShownReach = pose and pose.Reach or nil
	u.poseLast, u.poseScaled = pose, nil
	-- (hc-melee-swoop) bitten in the middle of its own shot: the knock-back comes on top of it
	local back, up = nil, nil
	if u.ranged and type(AF.Knock) == "function" then
		back, up = AF.Knock(u.id, (ok and type(ps) == "table") and ps or nil, now)
	end
	u.knocked = back ~= nil
	if back then
		body = CFrame.new(0, up, back) * (body or IDENTITY)
	end
	if not body then
		return pose, nil
	end
	local s = u.pbScale
	if not s then
		s = (u.model and num(u.model:GetAttribute("PB_Scale"), nil)) or K.PET_SCALE * (u.scale or 1)
		u.pbScale = s
	end
	if s ~= 1 then
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = body:GetComponents()
		body = CFrame.new(x * s, y * s, z * s, r00, r01, r02, r10, r11, r12, r20, r21, r22)
	end
	u.poseScaled = body
	return pose, body
end

----------------------------------------------------------------------
-- Telegraphs (boss attacks) and zones
----------------------------------------------------------------------
function Tele.Start(B, ev)
	local id = ev.id
	if id == nil or B.teles[id] then
		return
	end
	local fill, edge = Color3.fromRGB(255, 110, 90), Color3.fromRGB(255, 220, 160)
	local BB = lazyBoss()
	local boss = ev.boss and B.units[ev.boss]
	local bossId = (boss and boss.bossId) or B.BossId
	if BB and bossId then
		local ok, f, e = pcall(BB.TelegraphColor, bossId, ev.attack)
		if ok and typeof(f) == "Color3" then
			fill = f
			if typeof(e) == "Color3" then
				edge = e
			end
		end
	end
	local hits = max(0.2, num(ev.hits, 1.5))
	local at = num(ev.at, B.renderT + hits)
	local tl = {
		id = id,
		lethal = ev.lethal == true, -- the enraged boss's lethal attack: a thicker rim in the late colour, the DASH! callout
		shape = ev.shape == "Line" and "Line" or "Circle",
		x = num(ev.x, 0),
		z = num(ev.z, 0),
		r = num(ev.r, 6),
		angle = num(ev.angle, 0),
		length = num(ev.length, 30),
		width = num(ev.width, 4),
		at = at,
		from = at - hits,
		-- the dodge deadline on the render clock: the render delay + the round trip + the run-out before the hit
		safeAt = max(at - hits + min(K.TELE_MIN_FILL, hits * 0.5), at - (interpDelay(B) + networkPing() + K.TELE_RUNOUT)),
		fill = fill,
		edgeColor = edge,
		freeze = ev.freeze,
	}
	-- the danger area: the pale edge colour tinted toward the fill, so it still shows on the pale arena sand
	local edgePart = Fx.Part(edge:Lerp(fill, 0.35), Enum.Material.Neon, 0.6)
	local fillPart = Fx.Part(fill, Enum.Material.Neon, 0.35)
	tl.edge, tl.fillPart = edgePart, fillPart
	if tl.shape == "Circle" then
		local cf = worldFrame(B, tl.x, 0.08, tl.z, 0) * CFrame.Angles(0, 0, pi / 2)
		if edgePart then
			edgePart.Shape = Enum.PartType.Cylinder
			edgePart.Size = Vector3.new(0.1, tl.r * 2, tl.r * 2)
			edgePart.CFrame = cf
		end
		if fillPart then
			fillPart.Shape = Enum.PartType.Cylinder
			fillPart.Size = Vector3.new(0.14, 0.1, 0.1)
			fillPart.CFrame = cf * CFrame.new(0.04, 0, 0)
		end
	else
		-- a line from (x, z) along angle (atan2(dz, dx) in zone space)
		local dx, dz = cos(tl.angle), sin(tl.angle)
		tl.dx, tl.dz = dx, dz
		local yaw = yawToward(dx, dz)
		tl.yaw = yaw
		if edgePart then
			edgePart.Size = Vector3.new(tl.width, 0.1, tl.length)
			edgePart.CFrame = worldFrame(B, tl.x + dx * tl.length / 2, 0.08, tl.z + dz * tl.length / 2, yaw)
		end
		if fillPart then
			fillPart.Size = Vector3.new(tl.width * 0.96, 0.14, 0.1)
		end
	end
	-- a crisp rim in the saturated telegraph colour: the pale area alone barely reads on the arena's sand, the rim
	-- says exactly where safety starts (16 segments round a circle; two rails and an end cap along a line)
	local rimColor = tl.lethal and COLORS.LateRim or fill:Lerp(Color3.new(0, 0, 0), 0.22)
	local rimWidth = tl.lethal and 1.1 or 0.55
	local rimIn = rimWidth / 2 - 0.005
	tl.rimWidth, tl.rimColor = rimWidth, rimColor
	tl.rim = {}
	if tl.lethal then
		B.lethalPending = true
	end
	if tl.shape == "Circle" then
		local segLen = 2 * tl.r * math.tan(pi / 16) + 0.12
		for j = 0, 15 do
			local seg = Fx.Part(rimColor, Enum.Material.Neon, 0.1)
			if not seg then
				break
			end
			seg.Size = Vector3.new(segLen, 0.16, rimWidth)
			seg.CFrame = worldFrame(B, tl.x, 0.14, tl.z, 0) * CFrame.Angles(0, j * pi / 8, 0) * CFrame.new(0, 0, -(tl.r - rimIn))
			tl.rim[#tl.rim + 1] = seg
		end
	else
		-- the frame of edgePart: local X across the line, local Z along it
		local mid = worldFrame(B, tl.x + tl.dx * tl.length / 2, 0.14, tl.z + tl.dz * tl.length / 2, tl.yaw)
		local tip = worldFrame(B, tl.x + tl.dx * (tl.length - rimIn), 0.14, tl.z + tl.dz * (tl.length - rimIn), tl.yaw)
		local pieces = {
			{ mid * CFrame.new(tl.width / 2 - rimIn, 0, 0), Vector3.new(rimWidth, 0.16, tl.length) },
			{ mid * CFrame.new(-(tl.width / 2 - rimIn), 0, 0), Vector3.new(rimWidth, 0.16, tl.length) },
			{ tip, Vector3.new(tl.width, 0.16, rimWidth) },
		}
		for _, piece in ipairs(pieces) do
			local seg = Fx.Part(rimColor, Enum.Material.Neon, 0.1)
			if not seg then
				break
			end
			seg.Size = piece[2]
			seg.CFrame = piece[1]
			tl.rim[#tl.rim + 1] = seg
		end
	end
	B.teles[id] = tl
	-- the boss winds up toward it
	if boss and boss.isBoss then
		Units.SetPose(boss, "Windup", hits, ev.attack)
		boss.windupFrom = tl.from
		boss.windupAt = tl.at
		if tl.shape == "Line" then
			boss.faceX, boss.faceZ = tl.x + (tl.dx or 0) * 10, tl.z + (tl.dz or 0) * 10
		else
			boss.faceX, boss.faceZ = tl.x, tl.z
		end
	end
end

function Tele.Free(tl)
	Fx.Free(tl.edge)
	Fx.Free(tl.fillPart)
	tl.edge, tl.fillPart = nil, nil
	for _, seg in ipairs(tl.rim or {}) do
		Fx.Free(seg)
	end
	tl.rim = nil
end

local function setRim(tl, transparency)
	for _, seg in ipairs(tl.rim or {}) do
		seg.Transparency = transparency
	end
end

-- is the zone-local point (x, z) inside the telegraph's shape (grown by pad studs)?
function Tele.Covers(tl, x, z, pad)
	local dx, dz = x - tl.x, z - tl.z
	if tl.shape == "Line" then
		local along = dx * (tl.dx or 1) + dz * (tl.dz or 0)
		if along < -pad or along > tl.length + pad then
			return false
		end
		return abs(dx * (tl.dz or 0) - dz * (tl.dx or 1)) <= tl.width / 2 + pad
	end
	return dx * dx + dz * dz <= (tl.r + pad) * (tl.r + pad)
end

-- (feel-balance review) the studs a melee, non-boss unit rests farther out (BattleSim standoffOf; 0 for a ranged unit or a boss)
function Tele.StandoffOf(u)
	if not u or u.ranged or u.isBoss then
		return 0
	end
	local so = BattleCatalog and type(BattleCatalog.Damage) == "table" and tonumber(BattleCatalog.Damage.Standoff)
	return (so and so > 0) and so or 0
end

-- (feel-balance review) where the server counts my striking melee pet: its BITE POINT (BattleSim Strike.point), the rest
-- spot moved toward its target by the free gap down to the Standoff-0 rest spot (range + the target's radius - 0.5), at most
-- the standoff (half of the gap while a melee target strikes back: both points are returned). The wire carries no body
-- point, so the client works it out the same way from the unit's target -> x, z, hx, hz | nil (no standoff, no target,
-- already at the edge)
function Tele.BitePoint(B, u)
	local so = Tele.StandoffOf(u)
	local tg = so > 0 and u.target and B.units[u.target] or nil
	if not tg or tg.hp <= 0 then
		return nil
	end
	local dx, dz = tg.x - u.x, tg.z - u.z
	local d = sqrt(dx * dx + dz * dz)
	local gap = d - (u.range + tg.radius - 0.5)
	if gap <= 0 or d < 0.01 then
		return nil
	end
	local adv = min(so, gap)
	local half = Tele.StandoffOf(tg) > 0 and min(so, gap * 0.5) or adv
	return u.x + dx / d * adv, u.z + dz / d * adv, u.x + dx / d * half, u.z + dz / d * half
end

-- my fighter's body reaches a telegraph that has not hit yet (the HUD's DASH cue: dash through it): the sim's own test,
-- the shape + the unit's radius, so every pet it would hit is warned. (feel-balance review) A melee pet with a standoff is
-- hit at its bite point while it strikes, so a shape over its bite point warns too (the sim's scripted player dodges on it)
local function threatened(B, tl)
	for slot = 1, 4 do
		local u = B.mine[slot]
		if u and u.hp > 0 and u.state ~= S_DOWN and u.state ~= S_BENCHED then
			if Tele.Covers(tl, u.x, u.z, u.radius) then
				return u
			end
			local bx, bz, hx, hz = Tele.BitePoint(B, u)
			if bx and (Tele.Covers(tl, bx, bz, u.radius) or Tele.Covers(tl, hx, hz, u.radius)) then
				return u
			end
		end
	end
	return nil
end

function Tele.Update(B, now)
	local t = B.renderT
	local threat = false
	for id, tl in pairs(B.teles) do
		if not threat and B.Fighter and t < tl.at and threatened(B, tl) then
			threat = true
		end
		-- the lethal attack: the engaged pet does not follow the walking trainer, so the Dash is the escape and the copy says so
		if tl.lethal and B.Fighter and t < tl.at and now >= (tl.calloutAt or 0) then
			local inside = threatened(B, tl)
			if inside and inside.root then
				tl.calloutAt = now + K.LETHAL_CALLOUT
				Fx.Number(inside.root, (inside.height or 3) / 2 + 2.6, "DASH!", COLORS.LateRim, K.CRIT_PX, K.LETHAL_CALLOUT)
			end
		end
		if t >= tl.at then
			if not tl.impactAt then
				tl.impactAt = now
				if tl.lethal then
					B.lethalPending = false
				end
				-- the hit: a flash of the shape + a shock ring / burst
				local center
				if tl.shape == "Circle" then
					center = worldPoint(B, tl.x, 0.4, tl.z)
					Fx.Ring(center, tl.r, tl.edgeColor, 18, 0.9, 0.45, 0.05)
					Fx.Burst(center, tl.fill, 12, 12, 0.6, 0.55, { up = 0.9, color2 = tl.edgeColor })
				else
					local mid = worldPoint(B, tl.x + tl.dx * tl.length / 2, 1.4, tl.z + tl.dz * tl.length / 2)
					Fx.Beam(worldFrame(B, tl.x + tl.dx * tl.length / 2, 1.4, tl.z + tl.dz * tl.length / 2, tl.yaw), tl.length, tl.width * 0.8, tl.fill, 0.4)
					Fx.Burst(mid, tl.edgeColor, 8, 10, 0.5, 0.5, { up = 0.7 })
				end
				if tl.freeze then
					local c = worldPoint(B, tl.x, 0.6, tl.z)
					Fx.Burst(c, COLORS.Ice, 10, 9, 0.55, 0.6, { material = Enum.Material.Glass, alpha = 0.2, up = 0.8 })
				end
				if tl.fillPart then
					tl.fillPart.Transparency = 0.05
				end
				local boss = B.boss
				if boss and boss.pose == "Windup" then
					Units.SetPose(boss, "Attack", 0.7)
					boss.windupAt = nil
				end
			end
			local p = (now - tl.impactAt) / 0.35
			if p >= 1 then
				Tele.Free(tl)
				B.teles[id] = nil
			else
				if tl.edge then
					tl.edge.Transparency = 0.6 + 0.4 * p
				end
				if tl.fillPart then
					tl.fillPart.Transparency = 0.05 + 0.95 * p
				end
				setRim(tl, 0.1 + 0.9 * p)
			end
		else
			-- the fill completes at the dodge deadline (safeAt), then the shape flashes until the hit
			local fillEnd = tl.safeAt or tl.at
			local p = clamp((t - tl.from) / max(0.05, fillEnd - tl.from), 0, 1)
			if t >= fillEnd then
				if not tl.late then
					tl.late = true
					for _, seg in ipairs(tl.rim or {}) do
						seg.Color = COLORS.LateRim
					end
				end
				local on = sin(now * 26) > 0
				if tl.edge then
					tl.edge.Transparency = on and 0.25 or 0.65
				end
				setRim(tl, on and 0 or 0.6)
			else
				local pulse = 0.5 + 0.5 * sin(now * 10)
				if tl.edge then
					tl.edge.Transparency = 0.5 + 0.2 * pulse
				end
				setRim(tl, 0.05 + 0.3 * pulse)
			end
			if tl.fillPart then
				if tl.shape == "Circle" then
					local d = max(0.1, tl.r * 2 * p)
					tl.fillPart.Size = Vector3.new(0.14, d, d)
				else
					local len = max(0.1, tl.length * p)
					tl.fillPart.Size = Vector3.new(tl.width * 0.96, 0.14, len)
					tl.fillPart.CFrame = worldFrame(B, tl.x + tl.dx * len / 2, 0.12, tl.z + tl.dz * len / 2, tl.yaw)
				end
				tl.fillPart.Transparency = 0.45 - 0.25 * p
			end
		end
	end
	B.threat = threat
end

function Tele.ClearAll(B)
	for id, tl in pairs(B.teles) do
		Tele.Free(tl)
		B.teles[id] = nil
	end
	B.lethalPending = false
end

----------------------------------------------------------------------
-- Events (played on the delayed render clock)
----------------------------------------------------------------------
local function specialColor(u, kind)
	if u and u.special and typeof(u.special.Color) == "Color3" then
		return u.special.Color
	end
	if u then
		return elementColor(u.element)
	end
	if kind == "Heal" then
		return COLORS.Heal
	end
	return COLORS.Gold
end

local numberHeight = Fx.NumberHeight -- (Pitch 2 item 04: moved up, Fx.Total needs it)

----------------------------------------------------------------------
-- wave 6: the trainer's cheer (TrainerCheer): my avatar loops the cheer emote while the server holds me on the podium
-- (Config.Attr.OnPodium: Champion Ring / PvP) and plays it once on my own Cheer event (Cheer up!, dungeon / raid).
-- Only my avatar: Roblox replicates a character's animation to everyone else. No sound (the sound wave).
----------------------------------------------------------------------
local Cheer = {}

function Cheer.Mod()
	if Mods.Cheer == nil then
		Mods.Cheer = optional(script.Parent, "TrainerCheer") or false
	end
	return Mods.Cheer or nil
end

-- the podium attribute -> the loop
function Cheer.SyncPodium()
	local m = Cheer.Mod()
	if not m then
		return
	end
	local attr = (Config.Attr and Config.Attr.OnPodium) or "OnPodium"
	if LocalPlayer and LocalPlayer:GetAttribute(attr) == true then
		if not m.IsLooping() then
			m.StartLoop(LocalPlayer.Character)
		end
	else
		m.StopLoop()
	end
end

-- my own Cheer up! landed on the server: one cheer (the button's glow and sweep start on arrival: Net.Pre)
function Cheer.Mine()
	local m = Cheer.Mod()
	if m and LocalPlayer then
		m.Play(LocalPlayer.Character)
	end
end

local Handlers = {}

Handlers[EV.Hit] = function(B, ev)
	local victim = B.units[tonumber(ev.to) or -1]
	local attacker = ev.from and B.units[tonumber(ev.from) or -1]
	if not victim then
		return
	end
	local dmg = num(ev.dmg, 0)
	Units.Paid(victim, ev)
	-- (Task 11b, fix round 1 I1 / M2) a held unit's drawn HP follows each hit's number: the hold's floor drops by this
	-- hit's damage (a plain hit's on time, a late Special's at its impact; never under a last gasp's floor). A late
	-- Special's hit ends the hold only when it is the last one due: another special's hold on the unit stays
	if victim.holdHp and not ev.miss then
		victim.holdHp = max(victim.holdFloor or 0, victim.holdHp - dmg)
	end
	if ev.fxSpHeld and (not victim.holdUntil or os.clock() >= victim.holdUntil - K.HOLD_EPS) then
		Units.Unhold(victim)
	end
	-- AttackFx (played on arrival): a pet's plain attack (its swipe / shot, its Strike pose, the victim's Hurt pose) or
	-- my pet's hurt from a boss; false = the cube bolt / lunge / nudge below
	local played = Atk.Result(B, ev)
	-- Phase 5: a dodged hit (dash i-frames / out of reach at the impact); wave 6: a parried one already said PARRY!
	if ev.miss then
		if victim.root and not victim.parked and not ev.parry then
			Fx.Number(victim.root, numberHeight(victim) + 0.4, "DODGED!", COLORS.Dodge, K.CALLOUT_PX, 0.9)
		end
		if attacker and not attacker.isBoss then
			local dx, dz = victim.x - attacker.x, victim.z - attacker.z
			local d = sqrt(dx * dx + dz * dz)
			if d > 0.01 then
				attacker.lungeAt = os.clock()
				attacker.lungeX, attacker.lungeZ = dx / d, dz / d
				attacker.lungeFx = (played or ev.fxDashed) and Atk.Posable()
			end
		end
		return
	end
	-- attacker motion: plain attacks lunge (melee) or shoot a bolt (ranged); my fighter too (it attacks by itself:
	-- its lunges come only from these server hits, never from a press). (evolved forms: a Thorns or Double strike hit is no swing)
	if attacker and not ev.special and not ev.zone and not ev.tele and not ev.element and not ev.thorns and not ev.double then
		if attacker.isBoss then
			if attacker.pose ~= "Windup" and attacker.pose ~= "Attack" and attacker.pose ~= "Enrage" then
				Units.SetPose(attacker, "Basic", 0.6, ev.attack)
				attacker.faceX, attacker.faceZ = victim.x, victim.z
			end
			Fx.Bolt(unitCenter(B, attacker), unitCenter(B, victim), elementColor(attacker.element), 0.7, 0.35)
		else
			local dx, dz = victim.x - attacker.x, victim.z - attacker.z
			local d = sqrt(dx * dx + dz * dz)
			if d > 0.01 then
				attacker.lungeAt = os.clock()
				attacker.lungeX, attacker.lungeZ = dx / d, dz / d
				attacker.lungeFx = (played or ev.fxDashed) and Atk.Posable() -- (the Strike pose or the dash replaces the lunge offset)
			end
			if not played and attacker.ranged and attacker.model and not attacker.parked then
				Fx.Bolt(unitCenter(B, attacker), unitCenter(B, victim), elementColor(attacker.element), 0.42, 0.24)
			end
		end
	end
	-- my fighter hit hard: a tiny camera shake (x the Shake setting)
	if victim.mine and B.Fighter and victim.id == B.fighterId and dmg >= victim.maxHp * 0.12 then
		Me.Shake(0.18, 0.16)
	elseif victim.mine and B.Fighter and victim.id == B.fighterId and B.Mode == "Dungeon" and dmg > 0 then
		Me.Shake(K.HIT_SHAKE_LIGHT[1], K.HIT_SHAKE_LIGHT[2]) -- wave 5 (bug #15): a light shake on every hit in a dungeon
	end
	-- victim feedback
	if not victim.isBoss and attacker then
		local dx, dz = victim.x - attacker.x, victim.z - attacker.z
		local d = sqrt(dx * dx + dz * dz)
		if d > 0.01 then
			victim.hurtAt = os.clock()
			victim.hurtX, victim.hurtZ = dx / d, dz / d
			-- the Hurt pose instead of the nudge: this hit's effect played, or a played special / element covers it
			victim.hurtFx = Atk.Posable() and (played or (victim.fxHitUntil ~= nil and victim.hurtAt <= victim.fxHitUntil))
		end
	end
	if not ev.zone or math.random() < 0.5 then
		Fx.HitFlash(victim, (ev.elem and ev.elem > 1) and Color3.fromRGB(255, 226, 190) or COLORS.White)
	end
	local adornee = victim.root
	if not adornee or victim.parked then
		return
	end
	-- (Pitch 2 item 04 B) the pop: '+' .. Theme.Short in the kit's colours (Fx.HitLook), beside the target's running total
	local text, color, px = Fx.HitLook(dmg, ev, attacker and attacker.element or nil)
	if victim.mine and color == Theme.Sign.Stone then
		color = Color3.fromRGB(255, 196, 196) -- my unit's hurt (a plain hit)
	end
	if ev.special and attacker and not ev.crit then
		color = specialColor(attacker):Lerp(COLORS.White, 0.35)
		px = max(px, K.HIT_ELEM_PX)
	end
	if dmg > 0 then
		-- (look review r1, M3) the target's pops stack a line apart (Fx.Pop), beside its total
		Fx.Pop(victim, adornee, numberHeight(victim), text, color, px, dmg)
		-- (audio wave 2) the attacker's element hit (+ Crit's sparkle on top); a burn / zone tick is silent (they come
		-- in bursts), so is a hit with no attacker or element
		if not ev.burn and not ev.zone and attacker and type(attacker.element) == "string" then
			local scale = Me.HearScale(B, victim)
			Me.Sfx("Hit" .. attacker.element, scale)
			if ev.crit then
				Me.Sfx("Crit", scale)
			end
		end
	end
	if num(ev.absorbed, 0) > 0 then
		Fx.Number(adornee, numberHeight(victim) + 0.8, "BLOCK " .. tostring(floor(ev.absorbed + 0.5)), COLORS.Shield, K.NUMBER_PX - 2, 0.8)
	end
	if ev.freeze then
		victim.iceUntil = os.clock() + num(ev.freeze, 2)
	end
end

Handlers[EV.Special] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	local kind = tostring(ev.kind or "")
	local color = specialColor(u, kind)
	local S = SPECIALS[kind] or {}
	-- AttackFx (played on arrival) draws the special; the cube Fx.* below only when it did not (the callout, the heal
	-- numbers and the shield / ice bookkeeping stay either way)
	local cubes = not Atk.Result(B, ev)
	if u and u.root and not u.parked then
		local label = tostring(ev.name or kind)
		Fx.Number(u.root, numberHeight(u) + 0.6, string.upper(label) .. "!", color:Lerp(COLORS.White, 0.2), K.CALLOUT_PX, K.SPECIAL_CALLOUT)
		if cubes then
			Fx.Burst(unitCenter(B, u), color, 8, 6, 0.35, 0.45, { up = 0.9, gravity = 4 })
		end
	end
	local tx, tz = num(ev.tx, num(ev.x, 0)), num(ev.tz, num(ev.z, 0))
	if not cubes then
		for _, h in ipairs(kind == "Heal" and type(ev.heals) == "table" and ev.heals or {}) do
			local a = B.units[tonumber(h[1]) or -1]
			if a and a.root and not a.parked and num(h[2], 0) > 0 then
				Fx.Number(a.root, numberHeight(a), "+" .. tostring(floor(num(h[2], 0) + 0.5)), COLORS.Heal, K.NUMBER_PX)
			end
		end
		local seconds = num(S.Seconds, 6)
		for _, id in ipairs(kind == "Shield" and type(ev.shields) == "table" and ev.shields or {}) do
			local a = B.units[tonumber(id) or -1]
			if a then
				-- (its later absorbed hits ripple in u's look while the shield lasts: Atk.ShieldHit)
				a.shieldUntil = os.clock() + seconds + 0.5
				a.shieldBy = u and u.id or nil
			end
		end
		local stun = num(S.Stun, 1) + 0.4
		for _, id in ipairs(kind == "Freeze" and type(ev.stunned) == "table" and ev.stunned or {}) do
			local a = B.units[tonumber(id) or -1]
			if a then
				a.iceUntil = os.clock() + stun
			end
		end
	elseif kind == "Blast" then
		local c = worldPoint(B, tx, 0.6, tz)
		local r = areaOf(ev.r, num(S.Radius, 7), u)
		Fx.Ring(c, r, color, 20, 0.8, 0.5, 0.05)
		Fx.Burst(c + Vector3.new(0, 0.8, 0), color, 16, 13, 0.6, 0.6, { color2 = COLORS.White:Lerp(color, 0.4), up = 0.8 })
	elseif kind == "Heal" then
		for _, h in ipairs(type(ev.heals) == "table" and ev.heals or {}) do
			local a = B.units[tonumber(h[1]) or -1]
			if a and a.root and not a.parked then
				Fx.Rise(unitCenter(B, a), COLORS.Heal, 8, 0.32, 0.9, 1.6)
				if num(h[2], 0) > 0 then
					Fx.Number(a.root, numberHeight(a), "+" .. tostring(floor(num(h[2], 0) + 0.5)), COLORS.Heal, K.NUMBER_PX)
				end
			end
		end
	elseif kind == "Shield" then
		local seconds = num(S.Seconds, 6)
		for _, id in ipairs(type(ev.shields) == "table" and ev.shields or {}) do
			local a = B.units[tonumber(id) or -1]
			if a and a.root and not a.parked then
				Fx.Ring(unitCenter(B, a), 2.2, COLORS.Shield, 10, 0.4, 0.5, 0.2)
			end
			if a then
				a.shieldUntil = os.clock() + seconds + 0.5
				a.shieldBy = u and u.id or nil
			end
		end
	elseif kind == "Pounce" then
		if u then
			local a = worldPoint(B, num(ev.x, u.x), 1.4, num(ev.z, u.z))
			local b = worldPoint(B, tx, 1.4, tz)
			Fx.Trail(a, b, color, 9, 0.5)
			u.hopAt = os.clock()
		end
		Fx.Burst(worldPoint(B, tx, 1.2, tz), color, 12, 11, 0.5, 0.55, { up = 0.7, color2 = COLORS.White })
	elseif kind == "Freeze" then
		local c = worldPoint(B, tx, 0.5, tz)
		local r = areaOf(ev.r, num(S.Radius, 6), u)
		Fx.Ring(c, r, COLORS.Ice, 16, 0.7, 0.55, 0.1)
		Fx.Burst(c + Vector3.new(0, 0.6, 0), COLORS.Ice, 14, 10, 0.55, 0.7, { material = Enum.Material.Glass, alpha = 0.15, up = 0.8, color2 = COLORS.White })
		local stun = num(S.Stun, 1) + 0.4
		for _, id in ipairs(type(ev.stunned) == "table" and ev.stunned or {}) do
			local a = B.units[tonumber(id) or -1]
			if a then
				a.iceUntil = os.clock() + stun
			end
		end
	elseif kind == "Beam" then
		local length = areaOf(ev.length, num(S.Length, 26), u)
		local width = areaOf(ev.width, num(S.Width, 4), u)
		local angle = num(ev.angle, 0)
		local dx, dz = cos(angle), sin(angle)
		local sx, sz = num(ev.x, u and u.x or 0), num(ev.z, u and u.z or 0)
		local cf = worldFrame(B, sx + dx * length / 2, 1.6, sz + dz * length / 2, yawToward(dx, dz))
		Fx.Beam(cf, length, width * 0.7, color, 0.5)
		Fx.Burst(worldPoint(B, sx + dx * length, 1.6, sz + dz * length), color, 8, 8, 0.4, 0.45, { up = 0.5 })
	elseif kind == "Rally" or kind == "Haste" then
		if u and u.model and not u.parked then
			Fx.Rise(unitCenter(B, u), kind == "Haste" and COLORS.Dodge or COLORS.Gold, 12, 0.34, 0.9, 1.8)
		end
	elseif kind == "Storm" then
		-- the Zone event that follows draws the cloud
		Fx.Burst(worldPoint(B, tx, 5, tz), COLORS.StormLight, 6, 5, 0.6, 0.5, { up = 0.3, gravity = 2 })
	end
end

Handlers[EV.Zone] = function(B, ev)
	local kind = tostring(ev.kind or "")
	local x, z = num(ev.x, 0), num(ev.z, 0)
	local r = num(ev.r, 6)
	local seconds = max(0.5, num(ev.seconds, 4))
	local floorCF = worldFrame(B, x, 0, z, 0)
	if kind == "Storm" then
		local u = B.units[tonumber(ev.unit) or -1]
		-- AttackFx's Storm special rains from its own cloud: the zone then draws only its damage field on the floor
		local field = u and u.stormFxUntil ~= nil and os.clock() <= u.stormFxUntil
		Fx.Zone(floorCF, r, seconds, specialColor(u, "Storm"), field and "Field" or "Storm")
	elseif kind == "Patch" then
		-- (evolved forms) a form's burning ground (Patch, Inferno): the disc of its real r in the colour of the special or the element it came from, the Field's dim tail after it
		local special = tostring(ev.special or "")
		Fx.Zone(floorCF, r, seconds, SPECIALS[special] and specialColor(B.units[tonumber(ev.unit) or -1], special) or elementColor(special), "Field")
	else
		local color = Color3.fromRGB(255, 120, 60)
		local BB = lazyBoss()
		if BB and B.BossId then
			local ok, f = pcall(BB.TelegraphColor, B.BossId, ev.attack)
			if ok and typeof(f) == "Color3" then
				color = f
			end
		end
		Fx.Zone(floorCF, r, seconds, color, "Linger")
	end
end

Handlers[EV.KO] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return
	end
	Units.Unhold(u) -- (Task 11b) a KO held for a late Special's impact (or a last gasp) plays now
	u.owed = nil
	if St.pre and St.pre.unit == u.id then
		Atk.Shatter(B, true) -- (fix round 1, I3) my pressed fighter went down before its Special: the charge just fades
	end
	if B.casts and B.casts[u.id] then
		Atk.EndCast(B, u.id, true) -- (battle-feel T3) a caster KO'd in its cast: the server dropped it, its charge fades
	end
	Atk.Result(B, ev) -- AttackFx's Ko (played on arrival) marks the pet poofed: no cube poof below, it tumbles and lies
	if u.root and not u.parked then
		Fx.Number(u.root, numberHeight(u) + 0.4, "KO!", Color3.fromRGB(220, 226, 240), K.CALLOUT_PX, 1.1)
		-- (audio wave 2) KO: one of 4 files, never the same twice in a row; a boss's louder
		local scale = Me.HearScale(B, u)
		Me.Sfx("KO", scale and scale * (u.isBoss and K.SFX_BOSS_KO or 1), true)
		if not u.isBoss and not u.poofed then
			u.poofed = true
			Fx.Burst(unitCenter(B, u), Color3.fromRGB(236, 240, 250), 12, 9, 0.5, 0.6, { color2 = elementColor(u.element), alpha = 0.05 })
		elseif u.isBoss then
			Fx.Burst(unitCenter(B, u), elementColor(u.element), 24, 16, 0.9, 1.1, { color2 = COLORS.White, up = 0.9 })
		end
	end
	u.hp = 0
	u.state = S_DOWN
	Atk.EndAura(u.id) -- (evolved forms) its buff is over: the aura and the bigger pet end with it
	Me.UndimCaster(u.id) -- (Task 11) a knocked-out caster's battle dim ends with it (its effect may still finish its beats)
	if B.lock == u.id then
		B.lock = nil
	end
	Hud.enemyDirty = true
	if u.mine and u.id == B.fighterId then
		Me.Shake(0.3, 0.3)
	end
end

Handlers[EV.Telegraph] = function(B, ev)
	Tele.Start(B, ev)
end

Handlers[EV.Spawn] = function(B, ev)
	Units.AddList(B, ev.units)
	if ev.wave then
		B.wave = num(ev.wave, 0)
		local boss = B.boss
		if boss and boss.root then
			Fx.Number(boss.root, numberHeight(boss) + 1, "MINIONS!", COLORS.Enemy:Lerp(COLORS.White, 0.3), K.CALLOUT_PX, 1.4)
		end
	end
	Hud.Rebuild()
end

Handlers[EV.Enrage] = function(B, ev)
	B.enraged = true
	local boss = B.units[tonumber(ev.unit) or -1] or B.boss
	if boss and boss.model then
		local BB = lazyBoss()
		if BB then
			pcall(BB.SetEnraged, boss.model, true)
		end
		Units.SetPose(boss, "Enrage", 1.3)
		if boss.root then
			Fx.Number(boss.root, numberHeight(boss) + 1, "ENRAGED!", COLORS.Enemy, K.CRIT_PX, 1.6)
		end
		Fx.Ring(unitCenter(B, boss), 14, COLORS.Enemy, 24, 1, 0.8, 0.1)
	end
	if B.Fighter then
		Me.EdgeHold(COLORS.Enemy)
	end
end

Handlers[EV.Order] = function()
	-- (handled on arrival: Net.Pre)
end

-- (Units.Remove ends each leaver's own AttackFx effects and pose: AttackFx.Cancel)
Handlers[EV.Leave] = function(B, ev)
	for _, id in ipairs(type(ev.units) == "table" and ev.units or {}) do
		local u = B.units[tonumber(id) or -1]
		if u then
			if u.root and not u.parked then
				Fx.Burst(unitCenter(B, u), Color3.fromRGB(226, 232, 246), 8, 7, 0.45, 0.5, { alpha = 0.1 })
			end
			Units.Remove(B, u.id)
		end
	end
	Hud.Rebuild()
end

Handlers[EV.End] = function(B)
	B.simEnded = true
	-- the fight is over (Review Focus 4, Ruling 11): no new attack effect from here; the live ones (the killing blow
	-- lands visibly) finish for at most FX_END_GRACE, then AttackFx.ClearAll (Atk.Update)
	Atk.EndSoon(B)
end

-- Phase 5 events (the visuals, on the render clock; the HUD / prediction side runs on arrival in Net.Pre)
local function calloutAbove(u, text, color, px, life)
	if u and u.root and not u.parked then
		Fx.Number(u.root, numberHeight(u) + 0.8, text, color, px or K.CALLOUT_PX, life or 1.1)
	end
end

Handlers[EV.Element or "Element"] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	local color = elementColor(ev.element or (u and u.element))
	local sx, sz = num(ev.x, u and u.x or 0), num(ev.z, u and u.z or 0)
	local angle = num(ev.angle, 0)
	local shape = tostring(ev.shape or "Cone")
	local played = Atk.Result(B, ev) -- AttackFx (played on arrival): the shape in the element's textures + the cast pose
	calloutAbove(u, string.upper(tostring(ev.name or ev.element or "")) .. "!", color:Lerp(COLORS.White, 0.25))
	if played then
		return
	end
	if u and u.id ~= B.fighterId then
		u.hopAt = os.clock()
	end
	local dx, dz = cos(angle), sin(angle)
	if shape == "Circle" then
		local ranged = u and u.ranged -- (evolved forms: a ranged pet's Circle stands on its aim point)
		local c = worldPoint(B, ranged and num(ev.tx, sx) or sx, 0.6, ranged and num(ev.tz, sz) or sz)
		Fx.Ring(c, elementAreaOf(ev.r, 8, u), color, 22, 0.8, 0.5, 0.05)
		Fx.Burst(c + Vector3.new(0, 0.8, 0), color, 14, 11, 0.55, 0.55, { color2 = COLORS.White, up = 0.8 })
	elseif shape == "Line" then
		local length = elementAreaOf(ev.length, 24, u)
		local cf = worldFrame(B, sx + dx * length / 2, 1.6, sz + dz * length / 2, yawToward(dx, dz))
		Fx.Beam(cf, length, 3 * areaOf(ev.width, 4, u) / 4, color, 0.45)
	else
		-- a cone: bursts fanned out in front of the caster, as far as it reaches
		local far = elementAreaOf(ev.length, 14, u) / 14
		for i = -2, 2 do
			local a = angle + i * 0.22
			local r = (9 + abs(i) * 0.8) * far
			Fx.Burst(worldPoint(B, sx + cos(a) * r, 1.2, sz + sin(a) * r), color, 5, 7, 0.45, 0.45, { up = 0.6, color2 = COLORS.White })
		end
		Fx.Trail(worldPoint(B, sx, 1.3, sz), worldPoint(B, sx + dx * 11 * far, 1.3, sz + dz * 11 * far), color, 8, 0.4)
	end
end

-- the PET dashes (the character never does, decision 5): every pet's Dash draws its streak; my own fighter's already
-- started when the event arrived (Net.Pre: no render delay for my own dodge)
-- (evolved forms) a form's delayed hit: AttackFx (played on arrival) draws it, the cube ring when it did not; the name over the caster when the recipe calls it out, the heal and shield
-- numbers and the shield's bookkeeping either way (its damage comes as Hit events)
Handlers[EV.Twist or "Twist"] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	local kind = tostring(ev.kind or "")
	local color = SPECIALS[kind] and specialColor(u, kind) or elementColor(kind)
	local played = Atk.Result(B, ev)
	local twists = Mods.FxCat and Mods.FxCat.Twists
	local tw = type(twists) == "table" and twists[tostring(ev.twist)] or nil
	if tw and tw.Callout then
		calloutAbove(u, string.upper(tw.Name) .. "!", color:Lerp(COLORS.White, 0.2))
	end
	for _, h in ipairs(type(ev.heals) == "table" and ev.heals or {}) do
		local a = B.units[tonumber(h[1]) or -1]
		if a and a.root and not a.parked and num(h[2], 0) > 0 then
			Fx.Number(a.root, numberHeight(a), "+" .. tostring(floor(num(h[2], 0) + 0.5)), COLORS.Heal, K.NUMBER_PX)
		end
	end
	for _, id in ipairs(type(ev.shields) == "table" and ev.shields or {}) do
		local a = B.units[tonumber(id) or -1]
		if a then
			-- (its later absorbed hits ripple in u's look while the shield lasts: Atk.ShieldHit)
			a.shieldUntil = os.clock() + num(SPECIALS.Shield and SPECIALS.Shield.Seconds, 6) + 0.5
			a.shieldBy = u and u.id or nil
			if a.root and not a.parked and num(ev.amount, 0) > 0 then
				Fx.Number(a.root, numberHeight(a), "+" .. tostring(floor(num(ev.amount, 0) + 0.5)), COLORS.Shield, K.NUMBER_PX - 2)
			end
		end
	end
	if not played and tonumber(ev.x) and tonumber(ev.z) then
		Fx.Ring(worldPoint(B, tonumber(ev.x), 0.6, tonumber(ev.z)), num(ev.r, 4), color, 14, 0.6, 0.5, 0.05)
	end
end

Handlers[EV.Dash or "Dash"] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	if u and u.dashEv ~= ev then
		Me.StartDash(B, u, ev)
	end
end

-- wave 6: a timed Dash parried the threat (BattleSim's Parry): "PARRY!" in gold over the pet, a short gold ring + flash
-- (Low graphics: the callout only). The parried telegraph's Hit (miss + parry) shows no DODGED! and plays no hit: the
-- Parry sound plays from here only (audio wave 2; my own pets' parries)
Handlers[EV.Parry or "Parry"] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	if not u then
		return
	end
	St.parries = (St.parries or 0) + 1
	calloutAbove(u, "PARRY!", COLORS.Gold, K.CALLOUT_PX, 1.1)
	if u.mine then
		Me.Sfx("Parry", 1)
	end
	if not St.fxLow and u.root and not u.parked then
		Fx.Ring(unitCenter(B, u), 2.2, COLORS.Gold, 10, 0.35, 0.35, 0.05)
		Fx.Flash(u, COLORS.Gold, 0.25)
	end
end

-- wave 6: Cheer up! (dungeon / raid): only my own avatar cheers here (the others' avatars replicate)
Handlers[EV.Cheer or "Cheer"] = function(B, ev)
	if tonumber(ev.owner) == myUserId() then
		Cheer.Mine(B, ev)
	end
end

Handlers[EV.Buff or "Buff"] = function(B, ev)
	local helper = B.units[tonumber(ev.unit) or -1]
	local fighter = B.units[tonumber(ev.target) or -1]
	local color = (helper and elementColor(helper.element)) or COLORS.Heal
	local played = Atk.Result(B, ev) -- AttackFx: the support special the buff is like, on the fighter
	if helper and helper.mine then
		helper.flyAt = os.clock() -- fly to the fighter and back
	end
	local bdef = BattleCatalog and type(BattleCatalog.Buffs) == "table" and BattleCatalog.Buffs[tostring(ev.kind)] or nil
	if helper and fighter and type(bdef) == "table" and bdef.Effect == "Shield" then
		-- (the shield's later absorbed hits ripple in the helper's look while it lasts: Atk.ShieldHit)
		fighter.shieldBy = helper.id
		fighter.shieldUntil = os.clock() + num(bdef.Seconds, 6) + 0.5
	end
	if fighter then
		calloutAbove(fighter, string.upper(tostring(ev.name or ev.kind or "BUFF")), color:Lerp(COLORS.White, 0.2), K.CALLOUT_PX, 1.4)
		if not played and fighter.model and not fighter.parked then
			Fx.Rise(unitCenter(B, fighter), color, 10, 0.32, 0.9, 1.6)
		end
	end
end

Handlers[EV.Swap or "Swap"] = function(B, ev)
	local incoming = B.units[tonumber(ev["in"]) or -1]
	Atk.EndAura(tonumber(ev.out) or -1) -- (evolved forms: it left the floor, its aura does not wait for it)
	-- (fix round 2, I2-b) a held auto-swap: the incoming pet leaves the bench now (another player's is unparked for its
	-- GO!), and my two pets trade places now (Me.Switch; Net.Pre left it for this moment)
	if incoming and incoming.unbenchAt then
		incoming.unbenchAt = nil
		if not incoming.mine and incoming.state ~= S_BENCHED then
			incoming.benched = false
			parkUnit(incoming, false)
		end
	end
	if ev.fxSwitchLate and B.Fighter and not B.ended and ev.owner == myUserId() then
		Me.Switch(B, ev)
	end
	local played = Atk.Result(B, ev) -- AttackFx: the incoming pet's entrance (Victory)
	if incoming and incoming.model and not incoming.parked then
		calloutAbove(incoming, ev.auto and "GO!" or "SWAP!", COLORS.Dodge, K.CALLOUT_PX, 1)
		if not played then
			Fx.Burst(unitCenter(B, incoming), elementColor(incoming.element), 10, 8, 0.45, 0.45, { up = 0.7, color2 = COLORS.White })
		end
	end
	-- (my pets' arc starts at the trade: Me.Switch)
end

Handlers[EV.Windup or "Windup"] = function(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	if u then
		-- the list row's "!" until the hit lands (at = sim time of the hit)
		u.windupUntil = os.clock() + max(0.2, num(ev.at, B.renderT + 0.45) - B.renderT) + 0.1
		-- (battle-feel T2) a melee pet dashes in to land its bite on the hit's time (at = its sim time, on the render clock)
		local v = B.units[tonumber(ev.target) or -1]
		if v and not u.ranged and not u.isBoss and Atk.Dash(B, u, v, os.clock() + max(0.05, num(ev.at, B.renderT + 0.45) - B.renderT)) then
			u.dashedAt = os.clock()
		end
	end
end

-- (battle-feel T3) the server's real cast plays: the list row's "!" until its effects land (at = their sim time); the
-- charge itself started on the event's arrival (Atk.Cast)
Handlers[EV.Cast or "Cast"] = function(B, ev)
	Atk.Result(B, ev)
	local u = B.units[tonumber(ev.unit) or -1]
	if u then
		u.windupUntil = os.clock() + max(0.2, num(ev.at, B.renderT + 0.5) - B.renderT) + 0.1
	end
end

-- (battle-feel T3) a stun (or a retreat) broke the cast before it landed: the charge shatters (shards on mine, an
-- enemy's just fades); its meter stays full on the server
Handlers[EV.CastBreak or "CastBreak"] = function(B, ev)
	local id = tonumber(ev.unit) or -1
	local u = B.units[id]
	if u then
		u.windupUntil = nil
	end
	Atk.EndCast(B, id, not (u and u.mine))
end

-- dungeon fixes (root cause A): the server opens a room's encounter with an EMPTY side 2 ("Start") and spawns every
-- wave afterwards: the Wave event carries the enemies, so they are added here (deduped by id, like Spawn)
Handlers[EV.Wave or "Wave"] = function(B, ev)
	Units.AddList(B, ev.units)
	B.wave = num(ev.index, B.wave or 0)
	if B.Dungeon then
		B.Dungeon.Wave = B.wave
	end
	local f = B.fighterId and B.units[B.fighterId]
	calloutAbove(f, "WAVE " .. tostring(B.wave) .. "!", Theme.Neon and Theme.Neon.Purple or COLORS.Gold, K.CRIT_PX, 1.4)
	Hud.enemyDirty = true
	Hud.Rebuild()
end

Handlers[EV.EnemiesDown or "EnemiesDown"] = function(B)
	local f = B.fighterId and B.units[B.fighterId]
	calloutAbove(f, "WAVE CLEARED!", COLORS.Mine, K.CALLOUT_PX, 1.2)
end

-- (the HUD side: on arrival, Net.Pre) (evolved forms) a Haste's aura ends the moment its buff ends: the Speed event says so, a little ahead of the aura's own count when the
-- render clock has drifted. A slow moves the speed too: an aura with more than AURA_SNAP left runs on
Handlers[EV.Speed or "Speed"] = function(B, ev)
	local AF = Mods.AttackFx
	if not AF or type(AF.AuraLeft) ~= "function" then
		return
	end
	for _, u in ipairs(B.list) do
		if u.owner == ev.owner and not u.benched then
			local ok, left = pcall(AF.AuraLeft, u.id)
			if ok and left and left <= K.AURA_SNAP then
				Atk.EndAura(u.id)
			end
		end
	end
end

-- bug #22: my pet leaves me to fight (the server's engage rule): the arrival hop = "it goes"; nothing else (no parts,
-- the same on Low graphics); another player's pet just moves with its snapshots
Handlers[EV.Engage or "Engage"] = function(B, ev)
	local e = B.units[tonumber(ev.unit) or -1]
	if e then
		e.engaged = ev.on == true -- (hc-pets1: Me.Shift, any player's fighter)
	end
	if ev.on ~= true or not B.fighterId or tonumber(ev.unit) ~= B.fighterId then
		return
	end
	local u = B.units[B.fighterId]
	if u and u.model and not u.parked then
		u.hopAt = os.clock()
	end
	Hud.enemyDirty = true
end

-- the End: plays every queued event that is not held for a flying shot, in order; true when held ones are left
function Net.PlayUnheld(B)
	local q = B.evq
	local items = {}
	for i = 1, #q do
		items[i] = q[i]
	end
	for i = #q, 1, -1 do
		q[i] = nil
	end
	local held = false
	for _, item in ipairs(items) do
		if item.held then
			q[#q + 1] = item
			held = true
		else
			local fn = Handlers[item.ev.type]
			if fn then
				local ok, err = pcall(fn, B, item.ev)
				if not ok then
					warnOnce("event_" .. tostring(item.ev.type), "event " .. tostring(item.ev.type) .. " failed: " .. tostring(err))
				end
			end
		end
	end
	return held
end

function Net.PlayDue(B, now)
	local q = B.evq
	if #q == 0 then
		return
	end
	local played = 0
	local t = B.renderT
	while #q > 0 and (q[1].t <= t or #q > 400) do
		local item = table.remove(q, 1)
		local fn = Handlers[item.ev.type]
		if fn then
			local ok, err = pcall(fn, B, item.ev)
			if not ok then
				warnOnce("event_" .. tostring(item.ev.type), "event " .. tostring(item.ev.type) .. " failed: " .. tostring(err))
			end
		end
		played = played + 1
		if played > 120 then
			break
		end
	end
end

----------------------------------------------------------------------
-- HUD (Phase 5, contract 4.7: the battle HUD of image 24.png on the Neon kit)
----------------------------------------------------------------------
-- kit-b U6: the battle HUD's texts sit on their cards, chips and buttons, so they read by contrast with no outline (was
-- a classic stroke under a 2 px outline); the few that float over the arena with no plate pass world = true: ONE outline
-- (Theme Outline = "World")
local function label(parent, text, role, size, props, world)
	local l = Theme.Label(text, role, { Size = size, Outline = world and "World" or nil })
	l.BackgroundTransparency = 1
	if props then
		for key, value in pairs(props) do
			l[key] = value
		end
	end
	l.Parent = parent
	return l
end

-- a pill's face and its text colour together (kit B: no outline; Theme.ReadableFace: the ink that reads on the face, a
-- mid tone darkened a little so its small text reaches 4.5:1); use it whenever a pill changes colour later
local function paintPill(pill, color)
	local face, ink = Theme.ReadableFace(color, 4.5)
	pill.BackgroundColor3 = face
	pill.TextColor3 = ink
end

-- (kit-b U9-6) a kit B edge: the wood line round a block (UIStroke "SignEdge", mitred corners: square)
local function signEdge(obj, color, thickness)
	local edge = obj:FindFirstChild("SignEdge")
	if not edge then
		edge = make("UIStroke", { Name = "SignEdge", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter }, obj)
	end
	edge.Color = color or KB.Edge
	edge.Thickness = thickness or 2
	edge.Transparency = 0
	return edge
end

-- (kit-b U9-6) paints a Frame / TextLabel / TextButton as a kit B block in place: a flat face, the wood edge and a darker lip
-- along its bottom (Frame "Lip"; lipPx 0 = none); a text object gets the ink. Calling it again repaints (a state change)
local function signBlock(obj, face, lip, ink, lipPx, edgePx)
	obj.BackgroundTransparency = 0
	obj.BackgroundColor3 = face
	obj.BorderSizePixel = 0
	signEdge(obj, nil, edgePx)
	lipPx = lipPx or 4
	local l = obj:FindFirstChild("Lip")
	if not l and lipPx > 0 then
		l = make("Frame", { Name = "Lip", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = obj.ZIndex }, obj)
	end
	if l then
		-- (LOOK-ui2: Swap's lip started 18 px in, the OK's floated 5 px up) a UIPadding lays out the Lip child too (PixelIcon.Lead's
		-- left inset, a LipPad): the lip reaches back out by it, flush on the edge, as CloudUI.SignBlock's
		local pad = obj:FindFirstChildOfClass("UIPadding")
		local function sync()
			local pl = pad and pad.PaddingLeft.Offset or 0
			local pr = pad and pad.PaddingRight.Offset or 0
			local pb = pad and pad.PaddingBottom.Offset or 0
			l.Position = UDim2.new(0, -pl, 1, pb)
			l.Size = UDim2.new(1, pl + pr, 0, l:GetAttribute("LipPx") or lipPx)
		end
		l:SetAttribute("LipPx", lipPx)
		sync()
		-- (merge kitb-look1 x U9-6) again whenever the padding changes: Lead's inset follows the window's rest scale since
		-- kitb-look1 (read once, Swap's lip sat 6 px out at 1920 x 1080)
		if pad and not pad:GetAttribute("LipWatch") then
			pad:SetAttribute("LipWatch", true)
			pad.Changed:Connect(sync)
		end
		l.BackgroundColor3 = lip or Theme.SignLipOf(face)
		l.Visible = lipPx > 0
	end
	if ink and (obj:IsA("TextButton") or obj:IsA("TextLabel")) then
		obj.TextColor3 = ink
	end
	return obj
end

-- a kit B tag (the pitch's .tag): a flat block of `color` in a wood edge, square, the ink that reads on it (Theme.ReadableFace)
local function smallPill(parent, text, color, props)
	local l = Theme.Label(text, "Heading", { Size = 15 })
	l.Name = "Pill"
	l.BackgroundTransparency = 0
	paintPill(l, color)
	l.BorderSizePixel = 0
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, 22)
	l.TextXAlignment = Enum.TextXAlignment.Center
	signEdge(l, KB.Edge, 2)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, l)
	if props then
		for key, value in pairs(props) do
			l[key] = value
		end
	end
	l.Parent = parent
	return l
end

-- (LOOK-ui2, the owner's look bar: "every bar in the same pixel block-bar language"; were flat fills in a 1 px edge) a bar
-- of `count` kit blocks laid out in its box (SignKit.FitBlocks: whole-px blocks, a wood edge, the darker lip, the first
-- ones lit in `fill` / `fillLip`, the rest stone): the fighter's HP and ENERGY, the enemies', the boss's, a helper's buff.
-- opts: Size, Position, Gap (3), ZIndex. (kit-b gate U9 r4) every battle bar the kit's one Bar weight (SignKit.Sizes.Bar:
-- edge 2, lip 3; the HP's lip 4, the boss's 5 and the cooldown's 2 were three more weights). Returns { Root, count, lit }
local function blockBar(parent, name, count, fill, fillLip, opts)
	opts = opts or {}
	local row = SignKit.FitBlocks(parent, { Name = name, Count = count, Size = opts.Size or UDim2.fromScale(1, 1), Position = opts.Position,
		Gap = opts.Gap or 3, Weight = "Bar", Fill = fill, FillLip = fillLip, ZIndex = opts.ZIndex })
	return { Root = row, count = count, lit = -1 }
end

-- lights the first k blocks (a write only when k changed); returns k
local function setBlocks(b, k)
	k = clamp(floor(k), 0, b.count)
	if k ~= b.lit then
		b.lit = k
		SignKit.FillBlocks(b.Root, k)
	end
	return k
end

-- the blocks a share shows: a health keeps a block lit while any of it is left (1 hp = one block), a charge lights one
-- only when it is full
local function healthBlocks(frac, count)
	return (frac <= 0) and 0 or max(1, math.ceil(clamp(frac, 0, 1) * count - 1e-6))
end
local function chargeBlocks(frac, count)
	return floor(clamp(frac, 0, 1) * count + 1e-6)
end

-- (LOOK-ui2: the result card's and the Ring's timers were 6-8 px flat lines) a countdown: five gold kit blocks (the Dungeon
-- countdown's row), one goes out per fifth of the time. Returns { Root, count, lit }
local function timerBlocks(parent, name)
	local row = SignKit.BlockRow(parent, { Name = name, Count = 5, BlockW = 22, BlockH = 14, Gap = 4, LipPx = 3 })
	return { Root = row, count = 5, lit = -1 }
end
local function setTimer(b, frac)
	setBlocks(b, math.ceil(clamp(frac, 0, 1) * b.count - 1e-6))
end

-- a rough width of `text` in px at `size` (bold display fonts run ~0.62 em per character)
local function textWidth(text, size)
	return #tostring(text or "") * size * 0.62
end

-- (kit-b U9-6, the render gate: "TARGET" spilled out of its fixed 78 px tab) a pill at least as wide as its text at its drawn
-- size (the larger of Theme's width and the rough 0.62 em) with its padding (a lead icon's inset too) and 4 px to spare, and
-- AutomaticSize X on top: the engine, which knows the face's real widths, grows it further where the guess is short
local function fitPill(l, h)
	local pad = l:FindFirstChildOfClass("UIPadding")
	local inset = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 16
	local ok, size = pcall(Theme.MeasureLabel, l)
	local measured = (ok and typeof(size) == "Vector2") and size.X or 0
	-- (review C, I3) a pill that reads a number in mixed case (the share's "18% · Gold 25%") is as wide as its words as the
	-- font draws them: the 0.62 em floor made it 30 design px wider than its text and no form naming the next medal fit
	-- the 640 x 360 card's pill column (RealWidth; the floor stays where the measure fails)
	local floorW = (l:GetAttribute("RealWidth") == true and measured > 0) and 0 or textWidth(l.Text, l.TextSize)
	local tw = max(measured, floorW)
	-- (U9-6 review: "TARGET" in capitals is wider than the 0.62 em guess) the role's own width too, with its spare widening
	local role = l:GetAttribute("FontRole")
	local okR, sizeR = pcall(Theme.Measure, l.Text, role, l.TextSize)
	if role and okR and typeof(sizeR) == "Vector2" then
		tw = max(tw, sizeR.X)
	end
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(math.ceil(tw) + inset + 4, h or 22)
end

local function setText(lbl, text)
	if lbl and lbl.Text ~= text then
		lbl.Text = text
	end
end

local function setVisible(obj, on)
	if obj and obj.Visible ~= (on == true) then
		obj.Visible = on == true
	end
end

-- a kit B card (NeonKit.Card Skin "Sign": a flat face, the wood edge, a lip along its bottom in the card's role colour;
-- props.Face, default stone; a Theme panel when the kit is missing): { Root, Body, SetColor }
local function neonCard(parent, name, color, props)
	local c
	if Mods.NeonKit and type(Mods.NeonKit.Card) == "function" then
		local ok, result = pcall(Mods.NeonKit.Card, { Name = name, Skin = "Sign", Face = props and props.Face or KB.Face, Color = color, LipPx = props and props.LipPx or 6,
			Parent = parent, Size = props and props.Size, Class = props and props.Class })
		if ok and type(result) == "table" then
			c = result
		end
	end
	if not c then
		local f = Theme.Panel({ Name = name })
		f.Parent = parent
		c = { Root = f, Body = f, SetColor = function() end }
	end
	if props then
		for key, value in pairs(props) do
			if key ~= "Size" and key ~= "Glow" and key ~= "Floor" and key ~= "Class" and key ~= "Face" and key ~= "LipPx" then
				c.Root[key] = value
			end
		end
	end
	return c
end

-- the key hint chip (desktop / gamepad): a navy key cap in its gold edge, square (kit B)
local function keyChip(parent, text, props)
	local chip = make("Frame", { Name = "Key", BackgroundColor3 = SIGN.Navy, BorderSizePixel = 0, Size = UDim2.fromOffset(30, 24), ZIndex = 8 }, parent)
	signEdge(chip, SIGN.GoldLip, 2) -- (LOOK-ui2: was 1.5, between two pixels)
	local l = label(chip, text, "Heading", 15, { Name = "Text", Size = UDim2.fromScale(1, 1), ZIndex = 9, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = SIGN.Stone })
	if props then
		for key, value in pairs(props) do
			chip[key] = value
		end
	end
	return chip, l
end

-- the readability floor on this screen (screen px): MIN_TEXT_PX_TALL on a screen 1000 px tall or more, MIN_TEXT_PX below
-- (kit-b U9-6: the render gate's floors, ARCHITECTURE_V3's Readability rule)
function Hud.FloorPx()
	local cam = workspace.CurrentCamera
	local vy = cam and cam.ViewportSize.Y or 1080
	return (vy >= 1000) and K.MIN_TEXT_PX_TALL or K.MIN_TEXT_PX
end

-- (kit-b U9-6) the first of `texts` that fits `l`'s box on one line at the size it is drawn at (the floor's design size on a
-- small screen; Theme.MeasureLabel: the real width), else the last (cut at its end)
function Hud.SetFit(l, texts, m)
	local f = max(0.05, (m and m.F) or 1)
	local px = max(l:GetAttribute("BaseText") or l.TextSize, math.ceil(Hud.FloorPx() / f - 1e-6))
	local room = l.Size.X.Offset - 2 / f
	for i, text in ipairs(texts) do
		local ok, size = pcall(Theme.MeasureLabel, l, text, px)
		if i == #texts or (ok and typeof(size) == "Vector2" and size.X <= room) then
			setText(l, text)
			return text
		end
	end
end

-- every HUD text stays >= the floor on the screen: design sizes grow to the floor / factor on small screens
-- (the 1080p design sizes are kept as the attribute BaseText)
function Hud.FixText(root, factor)
	local minDesign = math.ceil(Hud.FloorPx() / max(0.05, factor) - 1e-6)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			local base = d:GetAttribute("BaseText")
			if type(base) ~= "number" then
				base = d.TextSize
				d:SetAttribute("BaseText", base)
			end
			local want = max(base, minDesign)
			if d.TextSize ~= want then
				d.TextSize = want
			end
		end
	end
end

local function setDisabled(b, disabled)
	if (b:GetAttribute("Disabled") == true) ~= (disabled == true) then
		b:SetAttribute("Disabled", disabled == true)
	end
end

-- (kit-b U7b) the HUD's icons are PixelIcons (they were emoji): an element's, an action button's, the lives' hearts, a
-- boss's crown, the evolution stars; a D-pad key hint is its arrow (KEY_ICON)
local ELEMENT_ICON = {
	Water = "drop",
	Flame = "flame",
	Frost = "flake",
	Nature = "leaf",
	Earth = "mountain",
	Storm = "bolt",
	Celestial = "sparkle",
	Shadow = "moon",
}
local ICON = {
	Target = "target",
	Special = "star",
	Dash = "dash",
	Swap = "swap",
	Heart = "heart",
	Crown = "crown",
	Star = "star",
}
local KEY_ICON = { DPadDown = "down", DPadUp = "up", DPadRight = "arrow", DPadLeft = "left", Shift = "shift" } -- (the word would spill out of the 30 px chip)

function Hud.Ensure()
	if Hud.gui and Hud.gui.Parent then
		return true
	end
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return false
	end
	local old = playerGui:FindFirstChild(K.GUI_NAME)
	if old then
		old:Destroy()
	end
	local gui = make("ScreenGui", {
		Name = K.GUI_NAME,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = K.DISPLAY_ORDER,
		Enabled = true,
	}, playerGui)
	local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, gui)
	Hud.scale = make("UIScale", { Name = "ReadScale", Scale = 1 }, root)
	Hud.gui, Hud.root = gui, root
	Hud.team = make("Frame", { Name = "Team", BackgroundTransparency = 1, Visible = false }, root)
	Hud.enemies = make("Frame", { Name = "Enemies", BackgroundTransparency = 1, Visible = false }, root)
	Hud.top = make("Frame", { Name = "TopCard", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0) }, root)
	Hud.cmd = make("Frame", { Name = "Commands", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(1, 1) }, root)
	Hud.resultCard = neonCard(root, "ResultCard", SIGN.Gold, { Visible = false, Size = UDim2.fromOffset(K.RESULT_W, 200), LipPx = K.PLANK_LIP })
	Hud.result = Hud.resultCard.Root
	-- (Pitch 2 item 02 B: the head band in the result's colour carries the card's top; no nails on it, as the pitch draws it)
	Hud.rows = {}
	Hud.helpers = {}
	Hud.buttons = {}
	-- (review C) the parts built once on the old gui's top card: built again on this one (a stale cache drew no share row
	-- and no spectator cells on the new card)
	Share.row = nil
	Hud.watchCells = nil
	Hud.BuildFighter()
	Hud.BuildActions()
	Hud.BuildTop()
	-- (LOOK-ui2: under the ReadScale of 0.8 a 2 px edge drew 1.6 screen px, a 6 px lip 4.8) every wood edge and lip of the
	-- HUD, now and as rows / cards are added, on whole screen px (PixelIcon.WholeTree, kitb-look1's one helper)
	PixelIcon.WholeTree(root)
	return true
end

-- the screen in design pixels + the layout kind (Compact = a phone: touch, or a screen under 900 px wide / 600 high)
function Hud.Metrics()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	local inset = 36
	local ok, a = pcall(function()
		return GuiService:GetGuiInset()
	end)
	if ok and typeof(a) == "Vector2" then
		inset = a.Y
	end
	local f = Theme.ScreenFactor(vp.Y)
	local w = vp.X / f
	local h = max(200, vp.Y - inset) / f
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local compact = touch or vp.X < K.COMPACT_W or vp.Y < K.COMPACT_H
	return { W = w, H = h, F = f, Compact = compact, Touch = touch, Landscape = vp.X > vp.Y, VX = vp.X, VY = vp.Y, Inset = inset }
end

-- the key hints (keyboard / gamepad)
function Hud.KeyText(kind, index)
	if St.gamepad then
		-- (kit-b U7b) the D-pad by name: Hud.SetKey draws its arrow (KEY_ICON)
		return ({ Target = "X", Element = "Y", Special = "RB", Dash = "B", Retreat = "DPadDown", Buff = (index == 2) and "DPadUp" or "LB", Swap = (index == 2) and "DPadRight" or "DPadLeft" })[kind] or ""
	end
	return ({ Target = "F", Element = "E", Special = "Q", Dash = "Shift", Retreat = "R", Buff = tostring(index or 1), Swap = "hold " .. tostring(index or 1) })[kind] or ""
end

-- (kit-b U7b) a key chip's label: a D-pad key or Shift draws its PixelIcon arrow, any other key is its text
function Hud.SetKey(lbl, key)
	if not lbl then
		return
	end
	local icon = KEY_ICON[key]
	PixelIcon.Set(lbl, icon, 18)
	if not icon then
		setText(lbl, key)
	end
end

----------------------------------------------------------------------
-- the fighter card (top left) + the two helper portraits under it
----------------------------------------------------------------------
local function heart(parent, i)
	local l = label(parent, "", "Display", 20, { Name = "Heart" .. i, Size = UDim2.fromOffset(22, 22), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = KB.Life })
	PixelIcon.Host(l, ICON.Heart, 18) -- (kit-b U7b) lit / lost by its TextColor3
	return l
end

function Hud.BuildFighter()
	local team = Hud.team
	-- (kit-b U9-6) a stone card with its lip in the fighter's element colour (Hud.FillFighter)
	local card = neonCard(team, "Fighter", KB.Hp, { Size = UDim2.fromOffset(K.FC_W, K.FC_H), LipPx = 6 })
	Hud.fighterCard = card
	local body = card.Body
	local F = {}
	F.Name = label(body, "", "Heading", 26, { Name = "PetName", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = KB.Ink })
	F.Level = smallPill(body, "Lv 1", SIGN.Navy, { Name = "Level", AutomaticSize = Enum.AutomaticSize.None })
	F.Level.TextSize = 17
	F.Element = make("Frame", { Name = "Element", BackgroundColor3 = COLORS.Ally, BorderSizePixel = 0 }, body)
	signEdge(F.Element, KB.Edge, 2) -- (kit-b U9-6) the pitch's square element chip
	F.ElementGlyph = label(F.Element, "", "Display", 16, { Name = "Glyph", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	F.Stars = label(body, "", "Heading", 18, { Name = "Stars", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SIGN.GoldDeep })
	-- (LOOK-ui2: was a flat green fill with the number drawn across it) HP: ten kit blocks in the grass, the blocks a hit took
	-- flash red for the loss trail's K.LOSS_TIME, then go stone (Hud.Update); the number beside the row in the ink
	F.Hp = make("Frame", { Name = "Hp", BackgroundTransparency = 1 }, body)
	F.HpBar = blockBar(F.Hp, "Blocks", K.HP_BLOCKS, KB.Hp, KB.HpLip, { Gap = 3 })
	F.HpText = label(body, "", "Heading", 16, { Name = "HpText", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = KB.Ink })
	-- ENERGY (the special meter): ten sky blocks, all of them gold at 100
	F.Energy = make("Frame", { Name = "Energy", BackgroundTransparency = 1 }, body)
	F.EnergyBar = blockBar(F.Energy, "Blocks", K.HP_BLOCKS, KB.Energy, SIGN.SkyLip, { Gap = 3 })
	F.EnergyText = label(body, "ENERGY 0/100", "Label", 15, { Name = "EnergyText", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink })
	F.Lives = make("Frame", { Name = "Lives", BackgroundTransparency = 1 }, body)
	F.Hearts = {}
	for i = 1, 3 do
		F.Hearts[i] = heart(F.Lives, i)
	end
	Hud.F = F
	-- the helpers: a portrait each (a square pet tile with its ViewportFrame picture, the buff cooldown's blocks under it, Lv,
	-- the buff name, the SWAP chip, the key hint); tap = buff, hold 0.5 s = swap
	Hud.helperHolder = make("Frame", { Name = "Helpers", BackgroundTransparency = 1 }, team)
	for i = 1, 2 do
		Hud.helpers[i] = Hud.BuildHelper(i)
	end
end

function Hud.BuildHelper(i)
	local H = { index = i }
	local cell = make("Frame", { Name = "Helper" .. i, BackgroundTransparency = 1 }, Hud.helperHolder)
	H.Cell = cell
	-- (LOOK-ui2: a round portrait in a gradient pie ring, the last round family in kit B) a square tile: the light well a pet
	-- stands in (the pitch's pet card), the wood edge, a lip in the helper's element colour; the buff's cooldown is four kit
	-- blocks under the tile (gold as they come back), the countdown and KO a square navy veil over it
	H.Disc = make("Frame", { Name = "Disc", BackgroundTransparency = 1 }, cell)
	local face = make("TextButton", {
		Name = "Portrait",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = SIGN.PetWell,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
	}, H.Disc)
	H.FaceStroke = signEdge(face, KB.Edge, 2)
	H.Lip = make("Frame", { Name = "Lip", BackgroundColor3 = COLORS.Ally, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), ZIndex = 6 }, face)
	H.Face = face
	H.View = make("ViewportFrame", {
		Name = "View",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -4),
		ZIndex = 5,
		Ambient = Color3.fromRGB(200, 205, 220),
		LightColor = Color3.fromRGB(255, 250, 235),
	}, face)
	-- (LOOK-ui2: was the pet's initial, a bare letter) the element's pixel icon until the picture is built
	H.Initial = label(face, "", "Display", 26, { Name = "Initial", Size = UDim2.new(1, 0, 1, -4), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = KB.Ink })
	H.KO = label(face, "KO", "Title", 22, { Name = "KO", Size = UDim2.fromScale(1, 1), ZIndex = 7, Visible = false, TextColor3 = SIGN.Stone, BackgroundTransparency = 0.2, BackgroundColor3 = SIGN.Navy })
	-- (kit-b U9-6 review: a white number on the light well read 1.35:1) the buff countdown in stone on a navy veil over the
	-- tile: it reads over the well and over any pet, and the dimmed pet says it is cooling down
	H.Count = label(face, "", "Display", 24, { Name = "Count", Size = UDim2.fromScale(1, 1), ZIndex = 7, Visible = false, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = SIGN.Stone, BackgroundTransparency = 0.25, BackgroundColor3 = SIGN.Navy })
	H.Cd = blockBar(cell, "Cooldown", K.CD_BLOCKS, SIGN.Gold, SIGN.GoldLip, { Gap = 2 })
	H.Level = smallPill(cell, "Lv 1", SIGN.Navy, { Name = "Level", AutomaticSize = Enum.AutomaticSize.None, ZIndex = 8 })
	H.Level.TextSize = 16
	-- (LOOK-ui2: was white text in a navy outline on the arena, a smear on the cloud band) the buff's name on a stone tag
	H.Buff = smallPill(cell, "", KB.Face, { Name = "Buff", AutomaticSize = Enum.AutomaticSize.None, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	-- (kit-b U9-6) SWAP: a small stone block (Hud.Update greys it to the sunk well while it cannot swap)
	H.Swap = make("TextButton", { Name = "Swap", Text = "Swap", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 6 }, cell)
	Theme.Style(H.Swap, "Button", { Size = 15 })
	PixelIcon.Lead(H.Swap, ICON.Swap) -- (kit-b U7b) the swap arrows before "Swap" / the countdown
	signBlock(H.Swap, KB.Face, SIGN.StoneLip, KB.Ink, K.SMALL_LIP, K.SMALL_EDGE)
	H.SwapStroke = H.Swap:FindFirstChild("SignEdge")
	H.SwapFill = make("Frame", { Name = "HoldFill", BackgroundColor3 = SIGN.Gold, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 7, Visible = false }, H.Swap)
	H.Key = keyChip(cell, "1", { Name = "Key" })
	local index = i
	face.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			Input.HoldStart("portrait" .. index, index, os.clock())
		end
	end)
	face.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			Input.HoldEnd("portrait" .. index)
		end
	end)
	H.Swap.Activated:Connect(function()
		Input.Helper("Swap", index)
	end)
	-- (P2 fix A look review r1, major 6: SWAP was 24 px tall on a phone) a thumb's 44 screen px: a clear hit pad (HitFor)
	-- over the block, sized and placed by Hud.PlaceHelper on a touch screen
	H.SwapHit = make("TextButton", { Name = "SwapHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 9,
		Visible = false }, cell) -- (beside the block, not in it: the icon's lead pads the block's children)
	H.SwapHit:SetAttribute("HitFor", "Swap")
	H.SwapHit.Activated:Connect(function()
		Input.Helper("Swap", index)
	end)
	return H
end

-- the pet picture of a helper (PetBuilder Low in the ViewportFrame, built once per unit)
function Hud.Portrait(H, u)
	if H.unitId == u.id and H.built then
		return
	end
	H.unitId = u.id
	H.built = true
	for _, c in ipairs(H.View:GetChildren()) do
		c:Destroy()
	end
	setText(H.Initial, "")
	PixelIcon.Set(H.Initial, ELEMENT_ICON[u.element] or ICON.Star, 27, KB.Ink)
	H.Initial.Visible = true
	if not PetBuilder then
		return
	end
	local ok = pcall(function()
		local def = Units.Def(u.info)
		if not def then
			return
		end
		local model = PetBuilder.Build(def, { Detail = "Low", Evolved = u.evo > 0 and u.evo or nil, Viewport = true })
		H.model = model
		local okBox, cf, size = pcall(model.GetBoundingBox, model)
		if not okBox or typeof(cf) ~= "CFrame" then
			cf, size = CFrame.new(), Vector3.new(3, 3, 3)
		end
		model.Parent = H.View
		local cam = make("Camera", { Name = "PortraitCamera", FieldOfView = 30 }, H.View)
		local r = max(size.X, size.Y, size.Z)
		local dist = r * 1.9 + 1
		local c = cf.Position + Vector3.new(0, size.Y * 0.08, 0)
		cam.CFrame = CFrame.new(c + Vector3.new(dist * 0.42, dist * 0.18, -dist * 0.9), c)
		H.View.CurrentCamera = cam
		H.Initial.Visible = false
	end)
	if not ok then
		H.Initial.Visible = true
	end
end

----------------------------------------------------------------------
-- the action cluster (bottom right): SPECIAL (big), TARGET, ELEMENT, DASH; cooldown rings, key chips on desktop
----------------------------------------------------------------------
local ACTIONS = { "Special", "Target", "Element", "Dash" }

function Hud.BuildActions()
	for _, kind in ipairs(ACTIONS) do
		local A = { kind = kind }
		local b = make("TextButton", {
			Name = kind .. "Button",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 2,
		}, Hud.cmd)
		A.Button = b
		-- (LOOK-ui2: round discs in a gradient pie ring with a see-through halo, next to U9-8's square RUN / DASH keycaps) a kit
		-- keycap as MovementController's: a square face in the role's colour (KB.Action) in a 3 px wood edge on its lip, the
		-- 27 / 18 px pixel glyph on it; cooling down, the face sinks into the well and the role's colour rises from its lip in
		-- whole 2 px steps (Charge) with the seconds on it; the dodge / full-special cue flips the edge and lip to opaque gold
		-- (DASH: sky) and back, no halo (Hud.PaintKey)
		local base = KB.Action[kind]
		local face = make("Frame", { Name = "Face", BackgroundColor3 = base, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, b)
		A.FaceStroke = signEdge(face, KB.Edge, K.KEY_EDGE)
		A.Face = face
		A.Lip = make("Frame", { Name = "Lip", BackgroundColor3 = Theme.SignLipOf(base), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, K.KEY_LIP), ZIndex = 4 }, face)
		A.Charge = make("Frame", { Name = "Charge", BackgroundColor3 = base, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Visible = false, ZIndex = 4 }, face)
		A.Glyph = label(face, "", "Display", 30, { Name = "Glyph", Size = UDim2.fromScale(1, 1), ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Center })
		A.Count = label(face, "", "Display", 26, { Name = "Count", Size = UDim2.fromScale(1, 1), ZIndex = 6, Visible = false, TextXAlignment = Enum.TextXAlignment.Center })
		A.role = base
		Hud.PaintFace(A, base)
		-- (kit-b U9-6) the name's stone tag: on touch over the lower part of the face (Hud.PlaceFaceName), on wide screens under
		-- the key (LOOK-ui2: it was white text in an outline floating on the arena)
		A.NamePlate = make("Frame", { Name = "NamePlate", BackgroundColor3 = KB.Face, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Visible = false, ZIndex = 7 }, b)
		signEdge(A.NamePlate, KB.Edge, 2)
		-- (Label: the narrower caption face, so "MARSHMALLOW" stays one word on one line)
		A.Caption = label(b, string.upper(kind), "Label", K.CAPTION_TEXT, { Name = "Caption", AnchorPoint = Vector2.new(0.5, 0), ZIndex = 8, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true, TextColor3 = KB.Ink })
		A.Key = keyChip(b, "", { Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5) })
		Hud.SetKey(A.Key:FindFirstChild("Text"), Hud.KeyText(kind))
		if kind == "Element" then
			-- (Pitch 2 item 1b, the three keys' MOVE) the special's meter: GoldLight rising from the lip in whole KEY_STEP steps
			-- under the glyph (Hud.PaintKey); a full meter's HOLD tag on the key's top edge (Hud.PlaceHoldTag)
			A.Meter = make("Frame", { Name = "Meter", BackgroundColor3 = SIGN.GoldLight, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Visible = false, ZIndex = 4 }, face)
			A.HoldTag = label(b, "HOLD", "Label", K.CAPTION_TEXT, { Name = "HoldTag", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 9, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = KB.Ink })
			signBlock(A.HoldTag, KB.Face, SIGN.StoneLip, KB.Ink, 3, 2)
		end
		Hud.buttons[kind] = A
		local action = kind
		b.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
				A.pressed = true -- (LOOK-ui2) the face sinks onto its lip while held (Hud.PaintKey)
				Hud.PaintKey(A, os.clock())
				if action == "Target" then
					-- a tap fires on release, a hold of 0.4 s clears the lock; the hold remembers its input + button so a slide
					-- off the button (whose own InputEnded may never fire) cancels it instead of re-targeting
					Input.HoldStart("targetButton", 0, os.clock(), "Target", input, b)
				elseif A.three then
					Input.MoveBegan(input, b)
				else
					Input.Press(action, true)
				end
			end
		end)
		b.InputEnded:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
				A.pressed = false
				Hud.PaintKey(A, os.clock())
			end
			if action == "Target" and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
				Input.TargetButtonEnded(input)
			elseif action == "Element" and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
				Input.MoveEnded(input)
			end
		end)
	end
	Hud.leave = Leave.Make(Hud.root, 20)
	CheerUp.Make(Hud.root)
	Retreat.Make(Hud.root)
	AreaWarn.Make(Hud.root)
end

----------------------------------------------------------------------
-- the top card (top centre, under the Roblox bar): the mode line + timer; in raids / boss rooms the boss bar
----------------------------------------------------------------------
function Hud.BuildTop()
	local top = Hud.top
	-- (Pitch 2 item 06 A "One strip", .superpowers/slop-audit/round3/build/PITCH2/A_battle_hud/06_boss_bar_optA.png;
	-- kit-b U9-6 had four loose navy pieces) ONE stone card in its 3 px wood edge on a 5 px lip, as tall as everything in
	-- it (Hud.LayoutTop): row 1 the mode (a raid: the wood RAID tag, the boss's name, its tier) and the clock + timer, with
	-- LEAVE laid over the row's right end (Leave.Place; it stays Root.LeaveButton); a boss under it: the baked pixel head
	-- (Config.BossHeads, when its image is uploaded) and ONE sunk track holding the HP blocks and the number behind a 2 px
	-- divider; then the state pills, wrapped into rows where the card is narrow; the ring's pay pills last
	local mode = neonCard(top, "ModeCard", SIGN.StoneLip, { Size = UDim2.fromOffset(K.TOP_W, K.MODE_H), Face = SIGN.Stone, LipPx = 5 })
	Hud.modeCard = mode
	Hud.modeTag = label(mode.Body, "RAID", "Heading", 18, { Name = "ModeTag", Visible = false, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = SIGN.Stone, ZIndex = 2 })
	make("UIPadding", { Name = "LipPad", PaddingBottom = UDim.new(0, 4) }, Hud.modeTag)
	signBlock(Hud.modeTag, SIGN.Wood, SIGN.WoodDark, SIGN.Stone, 4, 2)
	signEdge(Hud.modeTag, SIGN.WoodDark, 2)
	Hud.mode = label(mode.Body, "", "Heading", 20, { Name = "Mode", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = KB.Ink, ZIndex = 2 })
	-- (held calls I16) a spectator's navy WATCHING tag, gold words, in front of the names: never dropped (Hud.LayoutWatch)
	Hud.watchTag = label(mode.Body, "WATCHING", "Heading", 18, { Name = "WatchTag", Visible = false, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = SIGN.Gold, ZIndex = 2 })
	make("UIPadding", { Name = "LipPad", PaddingBottom = UDim.new(0, 4) }, Hud.watchTag)
	signBlock(Hud.watchTag, SIGN.Navy, SIGN.NavyLip, SIGN.Gold, 4, 2)
	signEdge(Hud.watchTag, SIGN.NavyLip, 2)
	Hud.timer = label(mode.Body, "", "Display", 24, { Name = "Timer", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = KB.Ink, ZIndex = 2 })
	Hud.clock = PixelIcon.New(mode.Body, "clock", 18, KB.Muted)
	Hud.clock.Name = "Clock"
	Hud.clock.ZIndex = 2
	local boss = make("Frame", { Name = "BossBar", BackgroundTransparency = 1, Visible = false, ZIndex = 2 }, top)
	Hud.boss = boss
	-- row 1's boss name (a raid) in the ink at the Heading size, its tier in the muted ink after it
	Hud.bossName = label(boss, "", "Heading", 24, { Name = "BossName", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink, ZIndex = 2 })
	Hud.bossTier = label(boss, "", "Heading", 18, { Name = "Tier", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Muted, ZIndex = 2 })
	-- the boss's head: a sunk navy well in its wood edge, the baked pixel image inside (pixelated, never a blurry shrink)
	Hud.portrait = make("Frame", { Name = "Portrait", BackgroundColor3 = SIGN.NavyLip, BorderSizePixel = 0, Visible = false, ZIndex = 2 }, boss)
	signEdge(Hud.portrait, KB.Edge, 2)
	Hud.portraitImage = make("ImageLabel", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3,
		ResampleMode = Enum.ResamplerMode.Pixelated, ScaleType = Enum.ScaleType.Fit }, Hud.portrait)
	-- (keys lane, look fixA r1: with no head uploaded the PC strip had no portrait and read as a generic bar) until the head's
	-- image id exists, a PC's slot keeps its place with the gold pixel crown in the sunk well (the uploaded head replaces it)
	Hud.portraitCrown = PixelIcon.New(Hud.portrait, "crown", 54, SIGN.Gold)
	if Hud.portraitCrown then
		Hud.portraitCrown.Name = "Crown"
		Hud.portraitCrown.AnchorPoint = Vector2.new(0.5, 0.5)
		Hud.portraitCrown.Position = UDim2.fromScale(0.5, 0.5)
		Hud.portraitCrown.ZIndex = 3
	end
	-- the track: wood (its 2 px edge) round the sunk well face; the blocks, the divider and the number on that face
	Hud.bossTrack = make("Frame", { Name = "Hp", BackgroundColor3 = KB.Edge, BorderSizePixel = 0, ZIndex = 2 }, boss)
	Hud.bossFace = make("Frame", { Name = "Face", BackgroundColor3 = SIGN.Well, BorderSizePixel = 0, ZIndex = 2 }, Hud.bossTrack)
	Hud.bossBar = blockBar(Hud.bossTrack, "Blocks", K.BOSS_BLOCKS, KB.Loss, SIGN.RedLip, { Gap = 3, ZIndex = 3 })
	Hud.bossDivider = make("Frame", { Name = "Divider", BackgroundColor3 = SIGN.WellEdge, BorderSizePixel = 0, ZIndex = 3 }, Hud.bossTrack)
	Hud.bossText = label(Hud.bossTrack, "", "Display", 20, { Name = "Text", TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = KB.Ink, ZIndex = 3 })
	Hud.pills = make("Frame", { Name = "Pills", BackgroundTransparency = 1, ZIndex = 2 }, top)
	-- (look review round 1: a narrow card, a tall phone's, dropped RAID) the RAID tag as the first pill where row 1 has no room
	Hud.raidPill = smallPill(Hud.pills, "RAID", SIGN.Wood, { Name = "RaidPill", LayoutOrder = 0, Visible = false, ZIndex = 2 })
	Hud.bossElement = smallPill(Hud.pills, "", KB.Loss, { Name = "Element", LayoutOrder = 1, ZIndex = 2 })
	Hud.enragePill = smallPill(Hud.pills, "Enraged", SIGN.Red, { Name = "Enraged", LayoutOrder = 2, Visible = false, ZIndex = 2 })
	PixelIcon.Lead(Hud.enragePill, "skull")
	Hud.minionPill = smallPill(Hud.pills, "", SIGN.Violet, { Name = "Minions", LayoutOrder = 3, Visible = false, ZIndex = 2 })
	Hud.playersPill = smallPill(Hud.pills, "", SIGN.Sky, { Name = "Players", LayoutOrder = 4, Visible = false, ZIndex = 2 })
	PixelIcon.Lead(Hud.playersPill, "people")
	Hud.wavePill = smallPill(Hud.pills, "", SIGN.Tile, { Name = "Wave", LayoutOrder = 5, Visible = false, ZIndex = 2 })
	-- (the tier as a pill where row 1 has no room for it, as the pitch's rule)
	Hud.tierPill = smallPill(Hud.pills, "", SIGN.Tile, { Name = "TierPill", LayoutOrder = 6, Visible = false, ZIndex = 2 })
	-- (held calls I3) a short landscape phone's share: "[sword] 18% · Gold at 25%" (Share)
	Hud.sharePill = smallPill(Hud.pills, "", SIGN.Tile, { Name = "SharePill", LayoutOrder = 7, Visible = false, ZIndex = 2 })
	Hud.sharePill:SetAttribute("RealWidth", true)
	PixelIcon.Lead(Hud.sharePill, "sword")
	Hud.shareBare = false
	Ring.BuildInfo(top)
	Hud.info.ZIndex = 2
end

-- (Pitch 2 item 06 A) the boss head's image: Config.BossHeads[bossId] is a shared/TextureIds key; its id when uploaded
-- ("rbxassetid://<id>"), else nil (no portrait: the card is whole without it). Hud.Textures: a test's key -> id table
function Hud.BossHead(bossId)
	local key = bossId and Config.BossHeads and Config.BossHeads[bossId]
	if not key then
		return nil
	end
	local ids = Hud.Textures
	if ids == nil then
		if Mods.TextureIds == nil then
			Mods.TextureIds = false
			local module = Shared:FindFirstChild("TextureIds")
			if module then
				local ok, t = pcall(require, module)
				if ok and type(t) == "table" then
					Mods.TextureIds = t
				end
			end
		end
		ids = Mods.TextureIds or {}
	end
	-- (keys look r4: check.mjs asset-id) Config.Art builds the URI, the joiner's rule kept
	return Config.Art.TextureImage(ids[key])
end

-- (Pitch 2 item 06 A) a label's text that fits `room` design px on one line: its design size steps down from `size` to
-- `floor`, then the text is cut with "..." (never drawn past its box). Returns the width it takes (design px)
function Hud.FitLine(l, text, size, floor, room)
	local function width(t, s)
		local ok, m = pcall(Theme.Measure, t, l:GetAttribute("FontRole") or "Heading", s)
		-- (never under the face's ~0.56 em a letter, 4% to spare: a flat measure runs short of the drawn face)
		return max((ok and typeof(m) == "Vector2") and m.X or 0, #t * s * 0.56) * 1.04
	end
	local s = size
	while s > floor and width(text, s) > room do
		s = s - 2
	end
	s = max(s, floor)
	if width(text, s) > room then
		local cut = text
		while #cut > 1 and width(cut .. "...", s) > room do
			cut = cut:sub(1, -2)
		end
		text = cut .. "..."
	end
	l.TextSize = s
	l:SetAttribute("BaseText", s)
	setText(l, text)
	return math.ceil(width(text, s))
end

----------------------------------------------------------------------
-- the enemy list (right side): one row per living enemy, the LOCKED one first with a gold bracket + "TARGET"
----------------------------------------------------------------------
local function rowFor(i)
	local row = Hud.rows[i]
	if row then
		return row
	end
	row = {}
	-- (kit-b U9-6) a stone row in its wood edge with a stone lip (the locked one gold: the selected look), a square element
	-- stripe and chip, a square red HP bar, the gold bracket and the gold TARGET tag
	local f = make("TextButton", { Name = "Row" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, Hud.enemies)
	signBlock(f, KB.Face, SIGN.StoneLip, nil, K.SMALL_LIP, K.SMALL_EDGE)
	row.Stroke = f:FindFirstChild("SignEdge")
	row.Frame = f
	row.Stripe = make("Frame", { Name = "Element", BorderSizePixel = 0, BackgroundColor3 = COLORS.Ally }, f)
	row.Icon = make("Frame", { Name = "Icon", BorderSizePixel = 0, BackgroundColor3 = COLORS.Enemy, ZIndex = 2 }, f)
	row.IconStroke = signEdge(row.Icon, KB.Edge, 2)
	row.IconText = label(row.Icon, "", "Display", 20, { Name = "Glyph", Size = UDim2.fromScale(1, 1), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })
	row.Alert = label(row.Icon, "!", "Title", 24, { Name = "Alert", Size = UDim2.fromScale(1, 1), ZIndex = 4, Visible = false, TextColor3 = SIGN.Gold, BackgroundTransparency = 0, BackgroundColor3 = SIGN.RedLip })
	row.Name = label(f, "", "Body", 18, { Name = "PetName", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2, TextColor3 = KB.Ink })
	-- (LOOK-ui2: was a 9 px flat red line in a 1 px edge) ten small red kit blocks on their lip
	row.Hp = blockBar(f, "Hp", K.HP_BLOCKS, KB.Loss, SIGN.RedLip, { Gap = 2, ZIndex = 2 })
	row.Bracket = make("Frame", { Name = "Bracket", BackgroundTransparency = 1, Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromOffset(-4, -4), Visible = false, ZIndex = 1 }, f)
	signEdge(row.Bracket, SIGN.Gold, 3)
	row.Target = smallPill(f, "TARGET", SIGN.Gold, { Name = "Target", Visible = false, ZIndex = 5 })
	row.Target.TextColor3 = KB.Ink
	local index = i
	f.Activated:Connect(function()
		local id = row.unitId
		if id then
			local B = St.battle
			if B and B.lock == id and (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
				BattleController.Focus(nil) -- tap the locked row again: clear
			else
				BattleController.Focus(id)
			end
		end
		return index
	end)
	Hud.rows[i] = row
	return row
end

-- the enemies the list shows, the locked one first (the rest in id order: rows reorder only on a KO / lock change)
function Hud.EnemyList(B)
	local out, locked = {}, nil
	for _, u in ipairs(B.list) do
		if not u.ally and not u.isBoss and u.hp > 0 and u.state ~= S_DOWN and u.state ~= S_BENCHED then
			if B.lock == u.id then
				locked = u
			else
				out[#out + 1] = u
			end
		end
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	if locked then
		table.insert(out, 1, locked)
	end
	return out
end

-- lays the rows out (on Rebuild and when the set / the lock changed); returns the list's height
function Hud.LayoutEnemies(B, m)
	local list = Hud.EnemyList(B)
	Hud.enemyList = list
	local key = tostring(B.lock or 0)
	for _, u in ipairs(list) do
		key = key .. "," .. u.id
	end
	Hud.enemyKey = key
	local maxRows = m.Compact and K.ROWS_COMPACT or K.ROWS_MAX
	local w, h = m.Compact and K.ROW_W_COMPACT or K.ROW_W, m.Compact and K.ROW_H_COMPACT or K.ROW_H
	if m.Compact and Hud.listBesideW then
		w = Hud.listBesideW -- (review C, I11: beside the fighter card, Hud.BesideRows)
	end
	-- (keys look r5 c06: K.ROW_GAP's 6 design px left two rows' 2 px frames 0.8 px apart, and the locked row's gold bracket
	-- lay 2.4-3 px on row 2's frame and on "+n more" at every size) the list's parts keep their inks apart: after a row
	-- (under it or beside it) Hud.ListAir, after the first row (the locked one's place, Hud.EnemyList) its bracket's reach
	-- too, locked or not: a lock never moves the list (only Hud.Rebuild places Cheer up! and the cards around it)
	local rowAir, lockAir = Hud.ListAir(m, false), Hud.ListAir(m, true)
	local function gapAfter(i)
		return (i == 1) and lockAir or rowAir
	end
	local function rowTop(i) -- design px from the list's top to row i's
		local at = 0
		for j = 1, i - 1 do
			at = at + h + gapAfter(j)
		end
		return at
	end
	-- (kit-b) a portrait phone's list ends above the action keys under it (Hud.listKeys, set by Hud.Rebuild): a player's
	-- three strips (Cash, Gems, tokens) start it low enough on a 360 x 640 phone that its second row and "+n more" tag ran
	-- under DASH and TARGET. Its rows stop above the keys under the list; the tag goes under the list's right end, or under
	-- its left end where a key (DASH) stands under the right one. One row stays whatever the room
	local keys = Hud.listKeys
	local left, top = m.W - K.EDGE - w, Hud.listTop or K.EDGE
	-- (P2 fix A: under a portrait phone's boss strip the list starts under the HUD's strips, and its second row reached the
	-- screen's centre band at 390 x 844) there its rows stop above the band (Hud.BandTop), as the top card's do
	local bandRoom = (Hud.bandOn == true and Hud.BandMode(B, m)) and (Hud.BandTop(m) - top) or nil
	if Hud.listX then
		-- (P2 fix A r1) the list under the fighter's block (Hud.Rebuild): its rows stop above Cheer up! / Retreat
		left = Hud.listX
		bandRoom = Hud.listRoom or bandRoom
	end
	-- (keys look r3: at 640 x 360 the dungeon run chip's Leave, dropped under the list, stood 10 px above RUN, its shadow on
	-- it) the room a card that hangs under the list asked for (BattleController.ReserveUnderList, screen px) stays free
	-- above the keys under it
	if Hud.listBesideW then
		-- (review C, I11) beside the fighter card the rows stand level with it: the screen's centre band, which the fighter's
		-- own block under the strip already reaches, is not theirs to keep either (as the list under the block keeps
		-- Hud.listRoom): the keys, the helpers and the run chip's room stop them
		bandRoom = nil
	end
	local reserve = (Hud.listReserve or 0) / max(0.05, m.F)
	if reserve > 0 and keys then
		-- (the chip hangs at the list's right end, over MovementController's RUN on a wide phone: RUN counts there too)
		local run = Hud.TouchRects(m).run
		if type(run) == "table" then
			local f = max(0.05, m.F)
			local list = {}
			for _, k in ipairs(keys) do
				list[#list + 1] = k
			end
			list[#list + 1] = { X0 = run[1] / f, X1 = run[3] / f, Y0 = m.H - run[4] / f, Y1 = m.H - run[2] / f }
			keys = list
		end
	end
	-- (review C, I11) beside the fighter card: a list-local span's room above the helpers under the card (Hud.Rebuild's
	-- Hud.listBlocks, their holder's box), their inks apart
	local function blockRoom(x0, x1)
		local out = math.huge
		for _, k in ipairs(Hud.listBlocks or {}) do
			if k.X1 > left + x0 and k.X0 < left + x1 then
				out = min(out, k.Y0 - top - Hud.ListAir(m, false))
			end
		end
		return out
	end
	local function room(x0, x1) -- a list-local span -> its design px from the list's top to the first key under it
		local out = bandRoom or math.huge
		for _, k in ipairs(keys or {}) do
			if k.X1 > left + x0 and k.X0 < left + x1 then
				out = min(out, k.Y0 - top - 4 - reserve)
			end
		end
		return min(out, blockRoom(x0, x1))
	end
	local morePx = max(16, math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6))
	local function tagSide(rows) -- nil: no tag; else 1 (right end) / 0 (left end), false when neither has room
		local more = #list - min(#list, rows)
		if more <= 0 then
			return nil
		end
		local tagW = math.ceil(textWidth("+" .. more .. " more", morePx)) + 18
		local bottom = rowTop(rows) + h + gapAfter(rows) + 22
		if bottom <= room(w - tagW, w) then
			return 1
		end
		if bottom <= room(0, tagW) then
			return 0
		end
		if Hud.listBesideW then
			-- (review C, I11: beside the fighter card the helpers side by side under it reach under the list's left part, and
			-- "+3 more" at either end lay on helper 2) the tag's short form, "+3", under the list's right end, clear of them
			-- (Hud.TagBeside's form where "+n more" has no room)
			local short = "+" .. more
			local shortW = math.ceil(textWidth(short, morePx)) + 18
			if bottom <= room(w - shortW, w) then
				return 1, short
			end
		end
		if reserve > 0 and bottom <= room(0, tagW) + reserve and bottom <= blockRoom(0, tagW) then
			-- (keys look r3) the card the reserve keeps room for hangs under the list's right end: the tag goes beside it, at
			-- the left end, in the same band
			return 0
		end
		-- (P2 fix A r1) the list under the fighter's block: beside its last row, right of it, where no key stands there
		local beside = Hud.listX and Hud.TagBeside(m, left, top + rowTop(rows), h, more, keys, gapAfter(rows))
		if beside then
			return 2, beside
		end
		return false
	end
	if keys or bandRoom or Hud.listBlocks then
		while maxRows > 1 and (rowTop(maxRows) + h > room(0, w) or tagSide(maxRows) == false) do
			maxRows = maxRows - 1
		end
	end
	local n = min(#list, maxRows)
	local y = 0
	for i = 1, max(n, #Hud.rows) do
		local row = (i <= n) and rowFor(i) or Hud.rows[i]
		if row then
			row.Frame.Visible = i <= n
		end
		if i <= n then
			local u = list[i]
			local locked = B.lock == u.id
			row.unitId = u.id
			row.Frame.Size = UDim2.fromOffset(w, h)
			row.Frame.Position = UDim2.fromOffset(0, y)
			row.Stripe.Size = UDim2.fromOffset(5, h - 14)
			row.Stripe.Position = UDim2.fromOffset(6, 7)
			row.Stripe.BackgroundColor3 = elementColor(u.element)
			local icon = h - 10
			row.Icon.Size = UDim2.fromOffset(icon, icon)
			row.Icon.Position = UDim2.fromOffset(16, 5)
			-- (kit-b U9-6) the chip in the element's colour, its icon in the ink that reads on it (Theme.ReadableFace)
			row.Icon.BackgroundColor3, row.IconText.TextColor3 = Theme.ReadableFace(elementColor(u.element), 4.5)
			local boss = u.kind == "MiniBoss" or u.info.boss ~= nil
			-- (LOOK-ui2: a bare letter, "B" for both Bubble Axolotl and Bamboo Panda) a boss's crown, else its element's pixel icon
			PixelIcon.Set(row.IconText, boss and ICON.Crown or (ELEMENT_ICON[u.element] or ICON.Star), 18)
			local x = 16 + icon + 8
			row.Name.Position = UDim2.fromOffset(x, 3)
			row.Name.Size = UDim2.fromOffset(w - x - 10, h - 18)
			row.Name.TextSize = m.Compact and 16 or 18
			row.Name:SetAttribute("BaseText", row.Name.TextSize)
			-- (kit-b U9-6, the render gate: a phone's row cut "Wild Bamboo Panda") the name whole: "Wild" goes first when the row is short
			-- (review C, I11: the narrower rows beside the fighter card) then its base name, the last word ("Axolotl"), as the
			-- spectator's cells and the fight strip fall back
			local fullName = tostring(u.name or "")
			local baseName = fullName:match("(%S+)%s*$") or fullName
			local names = (u.info.wild and not boss) and { "Wild " .. fullName, fullName } or { fullName }
			if baseName ~= fullName then
				names[#names + 1] = baseName
			end
			Hud.SetFit(row.Name, names, m)
			row.Hp.Root.Position = UDim2.fromOffset(x, h - 17)
			row.Hp.Root.Size = UDim2.fromOffset(w - x - 10, 10)
			row.Bracket.Visible = locked
			-- "TARGET": a gold tab standing on the locked row's top edge, all of it over the row (wide screens; a phone keeps the
			-- bracket only; U9-6 review: it hung 9 px into the row, over the name's end). The locked row is the first, so the
			-- tab has the K.TARGET_OVER band above the list to itself
			row.Target.Visible = locked and not m.Compact
			row.Target.AnchorPoint = Vector2.new(1, 1)
			row.Target.Position = UDim2.new(1, -10, 0, 2)
			-- (sized at the size Hud.FixText will draw it at: the floor's design size on a small screen)
			row.Target.TextSize = max(15, math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6))
			row.Target:SetAttribute("BaseText", 15)
			fitPill(row.Target, 22)
			-- (fix6b, look1 #5: from 1920 x 1200 up, a screen factor over 1, 'TARGET' ran 3.4 - 3.9 px past its tab: the box
			-- leant on AutomaticSize to grow past fitPill's 0.62 em guess, which it did not under the HUD's scale) the box as
			-- wide as the capitals need on its own: 0.72 em a capital (FredokaOne's run past Theme's measure), 0.58 any other
			-- character, 0.3 a space, its padding and fitPill's 4 px to spare
			local tpad = row.Target:FindFirstChildOfClass("UIPadding")
			local tin = tpad and (tpad.PaddingLeft.Offset + tpad.PaddingRight.Offset) or 16
			local tem = 0
			for ch in tostring(row.Target.Text):gmatch(".") do
				tem = tem + ((ch == " ") and 0.3 or (ch:match("%u") and 0.72 or 0.58))
			end
			local tneed = math.ceil(tem * row.Target.TextSize) + tin + 4
			if row.Target.Size.X.Offset < tneed then
				row.Target.Size = UDim2.fromOffset(tneed, 22)
			end
			-- (kit-b U9-6) the locked row is the selected card (the gold face, the ink edge); a boss's row keeps a gold lip
			row.Stroke.Color = locked and KB.Ink or KB.Edge
			row.Frame.BackgroundColor3 = locked and SIGN.Selected or KB.Face
			local lip = row.Frame:FindFirstChild("Lip")
			if lip then
				lip.BackgroundColor3 = (locked or boss) and SIGN.GoldLip or SIGN.StoneLip
			end
			row.hpKey = nil
			y = y + h + gapAfter(i)
		end
	end
	local more = #list - n
	-- (keys look r5 c06) the list's height as before: its last part's foot and K.ROW_GAP (the callers' measure); the tag
	-- keeps the last row's air (its bracket's when it is the locked one)
	local lastBottom = (n > 0) and (rowTop(n) + h) or 0
	y = (n > 0) and (lastBottom + K.ROW_GAP) or 0
	if not Hud.more then -- (the tag takes the old line's 22 + 2 px: the cluster under the list keeps its place)
		-- (LOOK-ui2: was outlined text on the arena) a stone tag under the list's right end
		Hud.more = smallPill(Hud.enemies, "", KB.Face, { Name = "More", AutomaticSize = Enum.AutomaticSize.None, AnchorPoint = Vector2.new(1, 0) })
	end
	Hud.more.Visible = more > 0
	if more > 0 then
		setText(Hud.more, "+" .. more .. " more")
		local px = morePx
		Hud.more.TextSize = px
		Hud.more:SetAttribute("BaseText", 16)
		local at, besideText = 1, nil
		if keys or Hud.listX then
			at, besideText = tagSide(n)
			at = at or 1
		end
		if besideText then
			setText(Hud.more, besideText) -- (Hud.TagBeside: "+n" where "+n more" has no room beside the row)
		end
		Hud.more.Size = UDim2.fromOffset(math.ceil(textWidth(Hud.more.Text, px)) + 18, 22)
		if at == 2 then
			-- (P2 fix A r1) beside the last row (Hud.TagBeside): the list keeps its rows' height
			Hud.more.AnchorPoint = Vector2.new(0, 0)
			Hud.more.Position = UDim2.fromOffset(w + gapAfter(n), lastBottom - h + floor((h - 22) / 2))
		else
			local side = at == 0 and 0 or 1
			Hud.more.AnchorPoint = Vector2.new(side, 0)
			Hud.more.Position = UDim2.fromOffset(side * w, lastBottom + gapAfter(n))
			y = lastBottom + gapAfter(n) + 24
		end
	end
	Hud.enemies.Size = UDim2.fromOffset(w, max(0, y - K.ROW_GAP))
	return y
end

----------------------------------------------------------------------
-- placement around the other GUIs (measured, not guessed)
----------------------------------------------------------------------
-- the bottom of the HUD's currency pills when they sit at the TOP (a landscape phone's top band / the top right),
-- in design px of our root (gui area below the top bar); 0 when they are elsewhere
function Hud.CurrencyTop(m)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	local cur = hud and hud:FindFirstChild("Currency", true)
	if not cur or not cur:IsA("GuiObject") or not cur.Visible or cur.AbsoluteSize.X <= 0 then
		return 0, 0, 0
	end
	local p, s = cur.AbsolutePosition, cur.AbsoluteSize
	local f = max(0.05, m.F)
	if p.Y > m.VY * 0.3 then
		return 0, 0, 0 -- bottom left: not in our way at the top
	end
	return max(0, math.ceil((p.Y + s.Y) / f)), floor(p.X / f), math.ceil((p.X + s.X) / f)
end

-- the right edge (design px) of MenuController's tile column (NimbusMenu.MenuColumn; its frame keeps its place while
-- the tiles step aside), 0 when there is none
-- (LOOK-ui2) the menu column's box in our design px (Left, Top, Right, Bottom), nil when it is not shown
function Hud.MenuBox(m)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local menu = pg and pg:FindFirstChild("NimbusMenu")
	local col = menu and menu:IsA("ScreenGui") and menu.Enabled and menu:FindFirstChild("MenuColumn", true)
	if not col or not col:IsA("GuiObject") or not col.Visible or col.AbsoluteSize.X <= 0 then
		return nil
	end
	local f = max(0.05, m.F)
	local dy = menu.IgnoreGuiInset and -m.Inset or 0
	local p, s = col.AbsolutePosition, col.AbsoluteSize
	return { Left = p.X / f, Top = (p.Y + dy) / f, Right = (p.X + s.X) / f, Bottom = (p.Y + dy + s.Y) / f }
end

-- (review C, I16) DailyController's Gifts button (NimbusDaily.GiftsButton; shown to a spectator, hidden in a fight) as a
-- box in our design px (Left, Top, Right, Bottom), nil when it is not shown: on a short landscape phone with a whole
-- wallet it stands left of the three strips, in the top band
function Hud.GiftBox(m)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local daily = pg and pg:FindFirstChild("NimbusDaily")
	local btn = daily and daily:IsA("ScreenGui") and daily.Enabled and daily:FindFirstChild("GiftsButton", true)
	if not btn or not btn:IsA("GuiObject") or btn.AbsoluteSize.X <= 4 then
		return nil
	end
	local cur = btn
	while cur and cur ~= daily do
		if cur:IsA("GuiObject") and not cur.Visible then
			return nil
		end
		cur = cur.Parent
	end
	local f = max(0.05, m.F)
	local dy = daily.IgnoreGuiInset and -m.Inset or 0
	local p, s = btn.AbsolutePosition, btn.AbsoluteSize
	return { Left = p.X / f, Top = (p.Y + dy) / f, Right = (p.X + s.X) / f, Bottom = (p.Y + dy + s.Y) / f }
end

function Hud.MenuRight(m)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local menu = pg and pg:FindFirstChild("NimbusMenu")
	local col = menu and menu:IsA("ScreenGui") and menu.Enabled and menu:FindFirstChild("MenuColumn", true)
	if not col or not col:IsA("GuiObject") or not col.Visible or col.AbsoluteSize.X <= 0 then
		return 0
	end
	local px = col.AbsolutePosition.X + col.AbsoluteSize.X
	if LocalPlayer:GetAttribute("InBattle") == nil then
		px = max(px, tonumber(col:GetAttribute("CompactRight")) or 0) -- (hc-hud3: a low phone's keys close up beside a watched battle)
	end
	local right = px / max(0.05, m.F)
	if right > m.W * 0.3 then
		return 0 -- not a left column
	end
	return math.ceil(right)
end

-- Roblox's touch jump button + MovementController's RUN button (screen px, from the left / BOTTOM edge)
function Hud.TouchRects(m)
	local small = min(m.VX, m.VY) <= 500
	local jump = small and 70 or 120
	local jb = small and 20 or jump * 0.75
	local rects = { jump = { m.VX - jump * 1.5 - 10, jb, m.VX - jump * 0.5 - 10, jb + jump } }
	local mc = Hud.Movement()
	if mc and type(mc.MobileLayout) == "function" then
		local ok, l = pcall(mc.MobileLayout)
		if ok and type(l) == "table" and type(l.run) == "table" then
			rects.run = l.run
			rects.dash = type(l.dash) == "table" and l.dash or nil -- (Pitch 2 item 02 B, look review: the result card keeps off it)
		end
	end
	if not rects.run then
		local d = small and 66 or 84
		local right = max(14, jump + 10 - d * 0.5)
		local bottom = jb + jump + 10
		rects.run = { m.VX - right - d, bottom, m.VX - right, bottom + d }
	end
	return rects
end

-- (Pitch 2 item 1b, look review r1) the top of Roblox's thumbstick ring (design px from the gui area's top): its ring as
-- wide as the jump button (TouchRects' size), its foot 20 px over the area's bottom, as render_gui draws it
function Hud.StickRingTop(m)
	local j = (min(m.VX, m.VY) <= 500) and 70 or 120
	return m.H - (20 + j) / max(0.05, m.F)
end

-- a caption's box under its button, two lines of the size FixText will give it (design px)
function Hud.CaptionH(m)
	local px = max(K.CAPTION_TEXT, math.ceil(K.MIN_TEXT_PX / max(0.05, m.F) - 1e-6))
	return 2 * math.ceil(px * 1.2)
end

-- the action buttons' centres + diameters (design px, Commands-local; Commands is anchored at its bottom-right
-- corner = the gui area's bottom-right corner) and the cluster's size. Touch screens: the three keys (below), around
-- Roblox's jump button and the RUN button (MovementController: above the jump button wide, left of it tall).
function Hud.ClusterLayout(m)
	local big, small = K.ATTACK_D, K.ACTION_D
	local out = {}
	if not (m.Compact and m.Touch) then
		out.Special = { -74, -98, big }
		out.Target = { -74 - big / 2 - 26 - small / 2, -90, small }
		-- (Element's tag may take two lines between it and SPECIAL; LOOK-ui2: a stone tag K.TAG_GAP under the key's edge)
		out.Element = { -74, -98 - big / 2 - max(36, Hud.CaptionH(m) + 4 + K.TAG_GAP + 2 * K.KEY_EDGE + 2) - small / 2, small }
		out.Dash = { -74 - big / 2 - 26 - small / 2, -98 - big / 2 - 28 - small / 2, small }
		out.w, out.h = 236, 270
		-- (keys look r5 c05: at 1280 x 720 SPECIAL's two-line name tag would pass the screen's foot, so it took one 222 px line
		-- and pushed TARGET's tag 67 px off its key; 06 A keeps every tag under its key) the cluster stands high enough for
		-- a two-line tag under SPECIAL (Hud.PlaceCaptionUnder's size: the floor's design size, its 2 px frame and 2 px kept
		-- above the foot); no name moves a key
		local f = max(0.05, m.F)
		local px = max(K.CAPTION_TEXT, math.ceil(Hud.FloorPx() / f - 1e-6))
		local foot = out.Special[2] + big / 2 + K.KEY_EDGE + K.TAG_GAP + 2 * math.ceil(px * 1.2) + 2 + 4 / f
		local lift = math.ceil(max(0, foot))
		if lift > 0 then
			for _, kind in ipairs({ "Special", "Target", "Element", "Dash" }) do
				out[kind][2] = out[kind][2] - lift
			end
			out.h = out.h + lift
		end
		return out
	end
	-- (Pitch 2 item 1b, option C "Three buttons", the owner's pick 2026-11-20: .superpowers/slop-audit/round3/build/PITCH2/
	-- A_battle_hud/repitch/01b_optC*.png, the spots of repitch_01b.py layout_C; it replaced the four-key phone cluster) the
	-- right thumb has three named keys that never move or hide: MOVE (the ELEMENT key: a tap = the element; a full meter turns
	-- it gold with a HOLD tag and a hold fires the SPECIAL, Input.MoveBegan), DASH and RUN (MovementController's, 48 px). No
	-- SPECIAL and no TARGET key: TARGET is automatic (a tap on an enemy locks it, Units.UpdateLock's LOCKED marker). Every
	-- spot comes from Roblox's jump button alone (never the names, the vitals or the list), so no state moves a key
	local f = max(0.05, m.F)
	local jump = Hud.TouchRects(m).jump -- screen px { left, bottom, right, top } from the left / BOTTOM edge
	local s = (min(m.VX, m.VY) <= 500) and 1 or K.THREE_BIG
	local vx = m.VX
	local move, dash = K.MOVE_PX * s, K.DASH_TOUCH_PX * s
	-- screen px (x from the left, yb from the bottom, d) -> Commands-local design px
	local function at(cx, cyb, d)
		return { (cx - vx) / f, -cyb / f, d / f }
	end
	if m.VY >= m.VX then
		-- a tall phone: MOVE above the jump button (its right edge 32 px in, its foot 24 px over the jump button's top), DASH
		-- left of MOVE (its foot 6 px over the jump button's top); RUN left of the jump button (MovementController)
		local right = vx - 32 * s
		out.Element = at(right - move / 2, jump[4] + 24 * s + move / 2, move)
		local dashRight = right - move - 20 * s
		out.Dash = at(dashRight - dash / 2, jump[4] + 6 * s + dash / 2, dash)
	else
		-- a wide phone: MOVE left of the jump button on its foot, DASH above MOVE (their right edges in line, 26 px between);
		-- RUN above the jump button (MovementController). MOVE gives up size where it would reach the screen's centre 40%
		local right = jump[1] - 16 * s
		move = clamp(right - vx * 0.7 - 1, K.MOVE_MIN_PX * s, move)
		out.Element = at(right - move / 2, jump[2] + move / 2, move)
		out.Dash = at(right - dash / 2, jump[2] + move + 26 * s + dash / 2, dash)
	end
	out.w, out.h = 10, 10
	return out
end

-- (Pitch 2 item 1b) the three keys' layout: a touch screen (the phone layout); a desktop / laptop / gamepad keeps its four
function Hud.ThreeKeys(m)
	m = m or Hud.m
	return m ~= nil and m.Compact == true and m.Touch == true
end

----------------------------------------------------------------------
-- (re)builds the HUD for the drawn battle and lays it out for the screen
----------------------------------------------------------------------
function Hud.Rebuild()
	local B = St.battle
	if not Hud.Ensure() then
		return
	end
	local m = Hud.Metrics()
	Hud.m = m
	Hud.scale.Scale = m.F
	Hud.root.Size = UDim2.new(1 / m.F, 0, 1 / m.F, 0)
	if not B then
		Hud.top.Visible = false
		Hud.team.Visible = false
		Hud.cmd.Visible = false
		Hud.enemies.Visible = false
		Hud.SetTopReserve(nil)
		Hud.HoldStrips("BattleKeys", false)
		Hud.HoldStrips("BattleList", false)
		Hud.HoldStrips("BattleWallet", false)
		Hud.SetMenuHidden(false)
		Hud.SetVitalsHidden(false)
		Leave.Place(m, nil, false)
		CheerUp.Place(m, nil, false)
		Retreat.Place(m, nil, false)
		AreaWarn.Hide()
		return
	end
	local isFighting = B.Fighter and not B.ended
	-- between two ring rounds the top card and the fighter card stay (no flicker); the commands go
	local between = B.Fighter and B.ended and B.ringNext ~= nil
	-- (held calls I11, owner decision 2) a phone's Raid or Dungeon fight puts the wallet away before the strips are read
	Hud.HoldStrips("BattleWallet", Hud.WalletAway(B, m))
	-- (review C, I11: the approved I11_A, the list "in the spot the wallet left") a small portrait phone whose list cannot
	-- stand beside the fighter card at its own width (360 x 640, 320 x 568: its rows lay 32.8 / 36-42 px on the card, or it
	-- went under the fighter's block with one row): narrower rows there, beside a narrower card (Hud.BesideRows)
	local besideW, besideCard = nil, nil
	if m.Compact and not m.Landscape and isFighting and Hud.WalletAway(B, m) and #Hud.EnemyList(B) > 0 then
		besideW, besideCard = Hud.BesideRows(m, B)
	end
	Hud.listBesideW = besideW
	Hud.listBlocks = nil
	local curBottom, curLeft, curRight = Hud.CurrencyTop(m)
	local topY = K.EDGE
	-- (P2 fix A, item 06 A: at 390 x 844 the boss card was a 196 px tower under the enemy list, its name cut, its track 50 px)
	-- a portrait phone's boss fight: the pitch's strip spans the top first (Hud.BandMode), the HUD's strips start under it
	-- (HudController.SetTopReserve) and the fighter card and the enemy list under the strip, as the pitch's portrait draws it
	local band = (isFighting or between or not (B.Fighter or B.ended)) and Hud.BandMode(B, m)
	Hud.bandOn = band == true -- (LayoutTop reads it: the strip only while the HUD's strips are held under it)
	Hud.helpersRow = false
	Hud.listLeft = false
	Hud.shareTight = false -- (held calls I3: the band test below may set it)
	local bandY = K.EDGE
	local listAside = false -- (P2 fix round C) the strips step aside for the enemy list under the boss strip (below)
	-- (keys look r4: at 360 x 640 the 8 px under the strip left its hard shadow 1.6 px on the fighter card) the strip's shadow,
	-- the card's 2 px edge and K.INK_AIR_PX of air at the least
	local bandGap = Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX)
	if band then
		Hud.LayoutTop(B, m, 0, 0, K.EDGE, true)
		-- (keys look r3: at 390 x 844 the fighter card and the enemy list under the strip started 0-0.4 px under its hard
		-- shadow; the mock-up keeps 14-23 px) where the fighter's block still has the room, they start the shadow and
		-- K.CARD_GAP_PX under the strip (else the 8 px as before: 360 x 640's block needs it)
		local wide = math.ceil((K.SHADOW_PX + K.CARD_GAP_PX) / max(0.05, m.F))
		if not (isFighting or between) or Hud.BandRoom(B, m, K.EDGE + (Hud.topH or 0) + wide) then
			bandGap = max(bandGap, wide)
		end
		bandY = K.EDGE + (Hud.topH or 0) + bandGap
		-- (P2 fix A: at 360 x 640 the fighter card and its helpers under the strip reached the vitals slot, where Cheer up!
		-- and Retreat stack) a short portrait phone keeps the right column's card where the fighter's block under the strip
		-- would reach that stack (Hud.BandRoom). (Look review r1: that card was the old 211 px one under DASH / TARGET /
		-- Leave, "Storm ..."; the pitch's portrait is the strip.) First the two helpers side by side under the fighter card, as
		-- a wide screen's: the block is one helper shorter
		if (isFighting or between) and not Hud.BandRoom(B, m, bandY) then
			Hud.helpersRow = true
			if not Hud.BandRoom(B, m, bandY) and Share.On(B) and not Share.PillOn(B) then
				-- (held calls I3, "the card may not grow": at 320 x 568 the share row's 34 px turned a raid's strip into
				-- the old card beside the fighter's, 1.6 px on it) where the row costs the strip its place, the share is a
				-- pill in the strip's pill row (Share.FitPill: where it adds a row, it joins the players pill or leaves)
				Hud.shareTight = true
				Hud.helpersRow = false
				Hud.LayoutTop(B, m, 0, 0, K.EDGE, true)
				bandY = K.EDGE + (Hud.topH or 0) + bandGap
				if not Hud.BandRoom(B, m, bandY) then
					Hud.helpersRow = true
				end
			end
			if not Hud.BandRoom(B, m, bandY) then
				band = false
				Hud.bandOn = false
				Hud.helpersRow = false
				-- (held calls I3: the old card a portrait phone falls back to is the screen's too-tall card: at 320 x 568 a full
				-- raid's ran under HALO and the row would go further; it takes no row either, Share.FitPill)
				Hud.shareTight = Share.On(B)
			end
		end
		if band and besideW and isFighting and not Hud.BesideChipRoom(B, m, bandY, besideW) then
			-- (review C, I11: at 320 x 568 a dungeon run's chip, dropped under the fighter's block and the list beside it, lay
			-- on QUAKE) no room for the run chip above the keys under the strip: the old card, as where the list has none
			band = false
			Hud.bandOn = false
			Hud.helpersRow = false
			Hud.shareTight = Share.On(B)
		end
	end
	if band then
		local bandBottom = K.EDGE + (Hud.topH or 0)
		-- (keys look r4: at 360 x 640 the strips started 2 px into the strip's hard shadow) the band the strip spans reaches
		-- to its shadow's foot and the strips' own 2 px frame: the HUD's strips start their gap under that
		Hud.SetTopReserve(bandBottom * m.F + K.SHADOW_PX + 2)
		curBottom, curLeft, curRight = Hud.CurrencyTop(m)
		local trb = Hud.HudAttr("TopRightBottom")
		if curBottom > 0 and trb and trb > 0 then
			curBottom = math.ceil(trb / max(0.05, m.F)) -- (the strips' new place, published as the HUD laid them out)
		end
		topY = bandBottom + bandGap
		-- (P2 fix round C: at 390 x 844 a player's three strips under the boss strip ended at 271, the list's first row under
		-- them lay in the screen's centre band, and Hud.LayoutEnemies keeps one row whatever the room) where the strips push
		-- the list's first row into the band and right under the boss strip it would end above it, the strips step aside for
		-- the fight, as they do where they lie on the keys (BattleKeys below); once aside they stay aside for this fight on this
		-- screen (weighed from the HUD's laid-out edges, shown or aside, so they never flip)
		-- (kitb-matchhud look0 N2: between two ring rounds the strips came back under the ring's strip, beside a fighter card
		-- laid out without them - at 360 x 640 the token strip lay 9.6 px on it) the fight's choice holds between its rounds
		-- too (the top card and the fighter card stay then: no flicker), weighed during the fight only
		local listKey = (isFighting or between) and string.format("%s/%dx%d", tostring(B), m.VX, m.VY) or nil
		if isFighting and Hud.stripsListAt ~= listKey and Hud.StripsPushList(B, m, topY) then
			Hud.stripsListAt = listKey
		end
		listAside = listKey ~= nil and Hud.stripsListAt == listKey
		if listAside then
			curBottom, curLeft, curRight = 0, 0, 0
		end
		-- (P2 fix A, look review r1: at 360 x 640 the list under the strips stood under DASH and TARGET, beside the fighter
		-- card) where the right column has no room for the list's first row (and its "+n more" tag) above the keys and
		-- clear of the fighter card, the list goes under the fighter's block on the left, above Cheer up! / Retreat; the
		-- helpers go side by side for it where needed. No room there either: no strip (the old card, as before)
		if isFighting and not besideW and not Hud.ListFits(B, m, max(topY, curBottom > 0 and curRight > m.W * m.F - (K.ROW_W + 40) * m.F and (curBottom + 6) or 0), bandY) then
			local need = Hud.ListMinH(B, m) + Hud.ListGap(m)
			local ok = Hud.BandRoom(B, m, bandY, need)
			if not ok and not Hud.helpersRow then
				Hud.helpersRow = true
				ok = Hud.BandRoom(B, m, bandY, need)
			end
			local n = #Hud.EnemyList(B)
			if not ok and n > 1 then
				-- (a raid's full strip, its pills in two rows) one row with its "+n more" tag beside it (Hud.TagBeside; keys
				-- look r5 c06: the first row's bracket air, Hud.ListAir)
				local rowH = m.Compact and K.ROW_H_COMPACT or K.ROW_H
				local _, teamH = Hud.LayoutFighter(B, m)
				local air = Hud.ListAir(m, true)
				ok = Hud.TagBeside(m, K.EDGE, bandY + teamH + Hud.ListGap(m), rowH, n - 1, m.Touch and Hud.KeyBoxes(m) or nil, air) ~= nil
					and Hud.BandRoom(B, m, bandY, rowH + Hud.ListGap(m))
			end
			if ok then
				Hud.listLeft = true
			else
				band = false
				Hud.bandOn = false
				Hud.helpersRow = false
				Hud.shareTight = Share.On(B) -- (held calls I3: the old card takes no share row either, as above)
				Hud.SetTopReserve(nil)
				listAside = false
				curBottom, curLeft, curRight = Hud.CurrencyTop(m)
				topY = K.EDGE
			end
		end
	else
		-- (Pitch 2 item 1b, look review r2: a fight whose boss strip turned down laid the enemy list and the top card out
		-- against the strips' place under the strip, read above before they came back up: at 360 x 640 the list started 175 px
		-- low and the top card under it lay on DASH and MOVE until the next relayout) where the strips leave the strip's band
		-- now, their new place as the HUD published it (as the strip's own layout reads it above)
		local reserved = Hud.topReserve ~= nil
		Hud.SetTopReserve(nil)
		if reserved and curBottom > 0 then
			local trb = Hud.HudAttr("TopRightBottom")
			if trb and trb > 0 then
				curBottom = math.ceil(trb / max(0.05, m.F))
			end
		end
	end
	-- (a landscape phone's currency pills sit in the top band: stay below them where they reach down)
	local cardW = m.Compact and K.FC_W_COMPACT or K.FC_W
	Hud.fcW = nil
	if m.Compact and curBottom > 0 and curLeft >= K.EDGE + 208 and curLeft < K.EDGE + cardW + 8 then
		-- (a phone with the currency pills at the top right: a narrower fighter card fits beside them)
		Hud.fcW = curLeft - K.EDGE - 8
		-- (keys look r3: at 360 x 640 the card's hard shadow filled those 8 px, 0.4 px from the strips) its shadow and 6 px
		-- clear, where the card keeps the 208 it needs
		local keep = math.ceil((K.SHADOW_PX + 6) / max(0.05, m.F))
		if curLeft - K.EDGE - keep >= 208 then
			Hud.fcW = curLeft - K.EDGE - keep
		end
		cardW = Hud.fcW
	end
	if besideW then
		-- (review C, I11) the card at the width that leaves the narrower rows their spot beside it
		Hud.fcW = besideCard
		cardW = besideCard
	elseif m.Compact and not m.Landscape and isFighting and not Hud.listLeft and #Hud.EnemyList(B) > 0 then
		-- (keys look r3: at 390 x 844 the enemy list's first row started 0-1 px from the fighter card, over its hard shadow,
		-- and the selected row's outline merged with it; the mock-up keeps 14-23 px) a portrait phone whose list stands
		-- beside the fighter card: the card narrows to keep its shadow and K.CARD_GAP_PX between them (never under the
		-- 208 a narrow card keeps beside the strips)
		local listX0 = m.W - K.EDGE - K.ROW_W_COMPACT
		-- (kit-b backlog 9: the ring's card across the top put its list beside the fighter card, and the locked row's gold
		-- target bracket came 7.4 / 5.5 px from the card's shadow at 393 x 852 / 412 x 915) and at least the card's ink and
		-- the bracket's, on the whole screen px they draw on, and the list's 8 px of air: the card's edge and hard shadow
		-- (Hud.TeamGap's), the bracket's 4 design px and its 3 px stroke (2 on a 0.8 phone: SignKit.Px), nothing more (a
		-- design px more at 390 x 844 cut 'Biscuit Bear'; a fixed count of design px left 5.6 px at 428 x 926)
		local f = max(0.05, m.F)
		local stroke = SignKit.Px(3, f)
		local keep = max(math.ceil((K.SHADOW_PX + K.CARD_GAP_PX) / f),
			math.ceil(stroke + SignKit.Px(Theme.Finish.Card, f) + 4 + stroke + 8 / f - 1e-6))
		if K.EDGE + cardW + keep > listX0 and listX0 - keep - K.EDGE >= 208 then
			Hud.fcW = max(208, floor(listX0 - keep - K.EDGE))
			cardW = Hud.fcW
		end
	end
	local leftY =(curBottom > 0 and curLeft < K.EDGE + cardW + 8) and max(topY, curBottom + 6) or topY
	-- (keys look r4) the HUD's strips beside the fighter card (design px), for helpers side by side that reach under them
	Hud.stripsAbove = (curBottom > 0 and curLeft > 0) and { Left = curLeft, Bottom = curBottom } or nil
	-- fighter card + helpers (top left) ----------------------------------------------------------
	Hud.team.Visible = isFighting or between
	local teamW, teamH = 0, 0
	if isFighting or between then
		teamW, teamH = Hud.LayoutFighter(B, m, leftY)
		-- a wide screen keeps the menu tiles (left centre): the fighter block starts right of their column
		local teamX = K.EDGE
		if not m.Compact then
			teamX = max(K.EDGE, Hud.MenuRight(m) + 10)
		end
		Hud.team.Position = UDim2.fromOffset(teamX, leftY)
		Hud.team.Size = UDim2.fromOffset(teamW, teamH)
		Hud.FillFighter(B)
		if besideW and Hud.fighterCard then
			-- (review C, I11) the list beside the card reaches below it: its rows and tag stop above the helpers under the card
			-- (side by side they reach right, under the list's column), as they are laid out: their holder's box
			local hh = Hud.helperHolder
			if hh and hh.Visible ~= false and hh.Size.X.Offset > 0 then
				local hx, hy = teamX + hh.Position.X.Offset, leftY + hh.Position.Y.Offset
				Hud.listBlocks = { { X0 = hx, X1 = hx + hh.Size.X.Offset, Y0 = hy, Y1 = hy + hh.Size.Y.Offset } }
			else
				local fcH = Hud.fighterCard.Root.Size.Y.Offset
				Hud.listBlocks = { { X0 = teamX, X1 = teamX + teamW, Y0 = leftY + fcH, Y1 = leftY + teamH } }
			end
		end
	end
	Hud.teamPlace = (isFighting or between) and "TopLeft" or nil
	-- enemy list (right) -----------------------------------------------------------------------------
	-- (kit-b U9-6, the render gate: the TARGET tab sat on the currency strip) a wide screen's locked row carries its TARGET
	-- tab over its top edge: the list starts that much lower under the strips
	-- (U9-6 review) with no strip up there the tab still needs its band: under the top edge, not into Roblox's bar
	-- (keys look r4: under 390 x 844's boss strip the selected row's gold target bracket, 4 design px and a 2 px stroke out
	-- of the row, stood 7.2 px under the strip's shadow) a phone's list under the strip starts the bracket's reach lower
	local over = m.Compact and (band and (4 + Hud.Air(m, 2)) or 0) or K.TARGET_OVER
	-- (keys look r4: on a PC the TARGET tab's frame stood 2.4-3 px under the strips' hard shadow) under the strips, their
	-- shadow, the tab's 2 px frame and K.INK_AIR_PX of air
	local underStrips = m.Compact and 6 or max(6, Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX))
	if m.Compact and not band and curBottom > 0 and curRight > m.W - K.EDGE - K.ROW_W_COMPACT then
		-- (fix6 look0 #3b: at 960 x 540, a small window with a keyboard, the token strip stands right over the list's
		-- column and the locked row's gold bracket lay 2.4 px on its foot, 0.8 px from it in a full raid) where the strips
		-- stand over the list's own column, a compact list starts as a PC's does under them: their shadow, the bracket's
		-- reach (4 design px and its 2 px stroke) and K.INK_AIR_PX of air
		underStrips = max(6, Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX)) + 4 + Hud.Air(m, 2)
	end
	-- (fix6b, look1 #5: the strips' right edge, design px, was held against the screen's width in screen px - m.W * m.F -
	-- so from 1440 px tall up, a factor over 1, the list missed them and lay on the token strip, 33.5 px at 2560 x 1440)
	-- both in design px
	local rightY = (curBottom > 0 and curRight > m.W - (K.ROW_W + 40)) and max(topY, curBottom + underStrips) + over or (topY + over)
	if besideW and band and Hud.topRect then
		-- (review C, I11: at 360 x 640 the rows beside the fighter card, level with it, kept 6.4 px of the 8 the kit's list
		-- keeps off the strip above, their selected row's bracket counted) the strip's shadow, 8 px of air, then the bracket's
		-- reach (`over`)
		rightY = max(rightY, Hud.topRect[4] + (K.SHADOW_PX + 8) / max(0.05, m.F) + over)
	end
	Hud.listTop = rightY
	Hud.listX = nil
	Hud.listRoom = nil -- (review C: a list that left the fighter's block kept its old room)
	if Hud.listLeft then
		-- (P2 fix A r1) under the fighter's block on the left (Hud.ListFits said the right column has no room), its rows down to
		-- Cheer up! / Retreat (Hud.LayoutEnemies)
		Hud.listTop = leftY + teamH + Hud.ListGap(m)
		Hud.listX = Hud.team.Position.X.Offset
		-- (keys look r4: the "+n more" tag's frame stood 2.8 px over CHEER's at 360 x 640) its rows stop both frames and the
		-- air above the team orders' row
		Hud.listRoom = Hud.StackTop(B, m) - Hud.listTop - Hud.Air(m, 4 + K.INK_AIR_PX)
	end
	Hud.enemies.Visible = isFighting
	-- (kit-b) a portrait phone: the action keys' boxes (their wood edge too) in our design px, for the list above them
	-- (Hud.LayoutEnemies). The portrait cluster stands on Roblox's buttons and the vitals, never on the list
	-- (Pitch 2 item 1b) a wide phone's MOVE / DASH keep their spots too: the list stops above them there as well
	Hud.listKeys = nil
	if isFighting and Hud.ThreeKeys(m) then
		Hud.listKeys = Hud.KeyBoxes(m)
	end
	-- (P2 fix A r1: at 360 x 640 the strips under the boss strip lay on DASH and TARGET) they step aside for the fight; once
	-- aside they stay aside for this fight on this screen (the keys' place follows the vitals card's, which the HUD's own
	-- relayout of the strips moves for a frame: weighed again it flipped them on and off)
	-- ((kitb-matchhud look0 N2) and between its rounds, as the list's choice above)
	local stripsKey = (band and (isFighting or between) and m.Touch) and string.format("%s/%dx%d", tostring(B), m.VX, m.VY) or nil
	if isFighting and stripsKey and Hud.stripsKeysAt ~= stripsKey and Hud.StripsOnKeys(m) then
		Hud.stripsKeysAt = stripsKey
	end
	Hud.HoldStrips("BattleKeys", stripsKey ~= nil and Hud.stripsKeysAt == stripsKey)
	Hud.HoldStrips("BattleList", listAside)
	local listH = 0
	if isFighting then
		listH = Hud.LayoutEnemies(B, m)
		if Hud.listX then
			Hud.enemies.AnchorPoint = Vector2.new(0, 0)
			Hud.enemies.Position = UDim2.fromOffset(Hud.listX, Hud.listTop)
		else
			Hud.enemies.AnchorPoint = Vector2.new(1, 0)
			Hud.enemies.Position = UDim2.fromOffset(m.W - K.EDGE, rightY)
		end
	end
	-- top card (mode line / boss bar) -------------------------------------------------------------
	Hud.LayoutTop(B, m, teamW, listH, rightY, isFighting or between)
	-- action cluster ---------------------------------------------------------------------------------
	Hud.cmd.Visible = isFighting
	Hud.cluster = nil -- (the laid-out cluster: CheerUp.SlotClear keeps Cheer up! / Retreat off it)
	if isFighting then
		local L = Hud.ClusterLayout(m)
		Hud.cluster = L
		Hud.cmd.Size = UDim2.fromOffset(L.w, L.h)
		Hud.cmd.Position = UDim2.fromOffset(m.W, m.H)
		for _, kind in ipairs(ACTIONS) do
			local A = Hud.buttons[kind]
			local spec = L[kind]
			-- (Pitch 2 item 1b) the three keys' layout has no SPECIAL and no TARGET key (MOVE holds the special; TARGET is
			-- automatic): their buttons stay hidden there
			A.Button.Visible = spec ~= nil
			A.three = Hud.ThreeKeys(m) and kind == "Element"
			-- (look review r0) the three keys' MOVE and DASH are one block each, as RUN: glyph over name inside the face
			A.block = Hud.ThreeKeys(m) and (kind == "Element" or kind == "Dash")
			if spec then
				local d = spec[3]
				A.Button.Size = UDim2.fromOffset(d, d)
				A.Button.Position = UDim2.new(1, spec[1], 1, spec[2])
				Hud.PlaceFace(A, d, m)
				A.Key.Visible = not m.Touch
				A.Key.Position = UDim2.new(0.15, 0, 0.15, 0)
			end
		end
		Hud.PlaceHoldTag(m)
		Hud.Captions(B)
		Hud.Keys()
	end
	Hud.SetMenuHidden((isFighting or between) and m.Compact) -- a phone: the menu column steps aside (wide screens keep it)
	-- (quick wins, win 4) a fighter's own vitals card steps aside on every screen (a spectator keeps it); before CheerUp.Place,
	-- which reads its empty slot
	Hud.SetVitalsHidden(isFighting or between)
	Leave.Place(m, B, isFighting)
	CheerUp.Place(m, B, isFighting)
	Retreat.Place(m, B, isFighting)
	AreaWarn.Place(m, B)
	Ring.PlaceNext(B)
	Hud.FixText(Hud.root, m.F)
	Hud.last = {}
	Hud.enemyDirty = false
	Hud.Update(B, os.clock(), true)
end

-- the lines `text` takes in a box `w` design px wide at `px` (greedy word wrap at the HUD's 0.62 em estimate, textWidth)
local function wrapLines(text, w, px)
	local lines, cur = 0, -1
	for word in string.gmatch(tostring(text or ""), "%S+") do
		local ww = textWidth(word, px)
		if cur < 0 or cur + textWidth(" ", px) + ww > w then
			lines = lines + 1
			cur = ww
		else
			cur = cur + textWidth(" ", px) + ww
		end
	end
	return max(1, lines)
end

-- a key's glyph, countdown and name for its width d. Wide screens: the name on its stone tag under the key, up to 2 lines.
-- Touch: the name's tag lies on the lower part of the face (DASH keeps a plain face), the glyph and the countdown above it
function Hud.PlaceFace(A, d, m)
	-- (Pitch 2 item 1b: the three keys are named, DASH too, as the mock draws it)
	local inFace = m.Touch and (A.kind ~= "Dash" or Hud.ThreeKeys(m))
	A.size = d
	A.blockRow = nil -- (a block key's glyph row: Hud.PlaceBlockFace sets it again)
	-- (LOOK-ui2) the glyph in one of the kit's two icon sizes, 27 px on a big key, 18 on a small one (was 0.4 x the
	-- diameter: 36 px cells on a touch SPECIAL)
	A.iconPx = (d >= K.KEY_BIG) and 27 or 18
	PixelIcon.Set(A.Glyph, A.glyphName or ICON[A.kind], A.iconPx)
	A.Count.TextSize = floor(d * 0.36)
	A.Count:SetAttribute("BaseText", A.Count.TextSize)
	local cap, plate = A.Caption, A.NamePlate
	cap.TextScaled = false -- (kit-b U9-6) one size: the floor on touch (Hud.PlaceFaceName), CAPTION_TEXT under the key
	A.capTop = nil -- (a tag on the face: Hud.PlaceFaceName sets it, Hud.PaintKey moves the tag down with the pressed face)
	-- (keys look r5 c05) a new layout gives the tag its whole name again (Hud.SpreadCaptions measures the room anew)
	A.capRoom, A.capShown = nil, nil
	if A.capText ~= nil then
		setText(cap, A.capText)
	end
	if inFace then
		cap.Visible = true
		cap.TextTruncate = Enum.TextTruncate.None
		Hud.PlaceFaceName(A, d, false)
	elseif m.Touch then
		-- the touch DASH: no tag, its glyph says it
		cap.Visible = false
		plate.Visible = false
		A.Glyph.Position = UDim2.new()
		A.Glyph.Size = UDim2.new(1, 0, 1, -K.KEY_LIP)
		A.Count.Position = A.Glyph.Position
		A.Count.Size = A.Glyph.Size
	else
		Hud.PlaceCaptionUnder(A, d, m)
		A.Glyph.Position = UDim2.new()
		A.Glyph.Size = UDim2.new(1, 0, 1, -K.KEY_LIP)
		A.Count.Position = A.Glyph.Position
		A.Count.Size = A.Glyph.Size
	end
	A.drawn = nil
	Hud.PaintKey(A, os.clock())
end

-- (LOOK-ui2: white text in a navy outline over the arena, TARGET and COSY GUARD ran into each other at 1280x720) a PC key's
-- name on a stone tag under the key, centred, at most the key's width + 16 (two lines where it needs them). (keys lane,
-- look fixA r1: "COSY..." and "MARSHMALL / OW..." on PC: the tag was sized in Hud.PlaceFace for the caption's text before
-- Hud.Captions set the attack's name, and never again) Hud.Captions calls it again with the name it sets
function Hud.PlaceCaptionUnder(A, d, m)
	local cap, plate = A.Caption, A.NamePlate
	local f = max(0.05, m.F)
	local px = max(K.CAPTION_TEXT, math.ceil(Hud.FloorPx() / f - 1e-6))
	-- (keys lane: the 0.62 em guess is short for a capitals word, "MARSHMALLOW" broke mid-word in its tag) a word's width is
	-- the largest of the guess, the caption's own face measured (Theme.MeasureLabel) and the helper tags' rough advance
	-- (tagW: 0.72 em a capital, 0.58 any other letter or digit, 0.3 a space)
	local function wordW(word)
		local ok, s = pcall(Theme.MeasureLabel, cap, word, px)
		local est = 0
		for ch in tostring(word):gmatch(".") do
			est = est + ((ch == " ") and 0.3 or (ch:match("%u") and 0.72 or 0.58))
		end
		-- (5% to spare, as Hud.FitLine keeps 4%: FredokaOne draws "MARSHMALLOW" at 0.74 em a letter, its M and W wide)
		return max(textWidth(word, px), (ok and typeof(s) == "Vector2") and s.X or 0, est * px) * 1.05
	end
	local function wrapN(width, text)
		local n, cur = 0, -1
		local space = wordW("A A") - wordW("AA")
		for word in string.gmatch(tostring(text), "%S+") do
			local ww = wordW(word)
			if cur < 0 or cur + space + ww > width then
				n, cur = n + 1, ww
			else
				cur = cur + space + ww
			end
		end
		return max(1, n)
	end
	-- the tag's size (design px) and lines for a text
	local function sizeFor(text)
		local w = d + 16
		-- (a long word keeps its line: "MARSHMALLOW" widens its tag past the clamp rather than break)
		for word in string.gmatch(text, "%S+") do
			w = max(w, math.ceil(wordW(word)) + 12)
		end
		local lines = min(2, wrapN(w - 12, text))
		local single = math.ceil(wordW(text)) + 12
		if lines == 1 then
			w = max(min(w, single), min(d, single))
		end
		local h = lines * math.ceil(px * 1.2) + 2
		local spec0 = Hud.cluster and Hud.cluster[A.kind]
		if lines == 2 and type(spec0) == "table" and spec0[2] and spec0[3] then
			-- (keys look r4: at 1280 x 720 SPECIAL's two-line "COSY / GUARD" tag ran 1 px off the screen's foot) where the second
			-- line would pass the screen's foot (the tag's 2 px frame and 2 px kept: the cluster's spots are from Commands' bottom
			-- edge, the screen's), the tag takes one line, as wide as its words (Hud.ClusterLayout now stands the cluster high
			-- enough for two: keys look r5 c05)
			local foot = spec0[2] + spec0[3] / 2 + K.KEY_EDGE + K.TAG_GAP + h + 4 / f
			if foot > 0 then
				lines = 1
				w = max(w, single)
				h = math.ceil(px * 1.2) + 2
			end
		end
		return w, h
	end
	-- (keys look r5 c05: at 1280 x 720 the whole "MARSHMALLOW STAMPEDE" tag pushed TARGET's tag 67 px off its key; 06 A keeps
	-- every tag under its key) a tag given less room (A.capRoom: Hud.SpreadCaptions, its left neighbour's tag would leave
	-- its own key) shows the name's last whole words that fit, as an enemy row drops "Wild" (never a word cut)
	local fullText = tostring(cap.Text)
	local text = fullText
	local w, h = sizeFor(text)
	if A.capRoom and w > A.capRoom then
		local words = {}
		for word in string.gmatch(fullText, "%S+") do
			words[#words + 1] = word
		end
		for k = 2, #words do
			text = table.concat(words, " ", k)
			w, h = sizeFor(text)
			if w <= A.capRoom then
				break
			end
		end
		setText(cap, text)
	end
	cap.Visible = true
	plate.Visible = true
	cap.TextTruncate = Enum.TextTruncate.AtEnd
	cap.TextColor3 = KB.Ink
	cap.TextSize = px
	cap:SetAttribute("BaseText", px)
	-- (the wider tag of a long word stays on the screen: SPECIAL's sits near its right edge) moved aside only as far as the
	-- screen's edge needs, from the cluster's own numbers (Hud.FaceTagShift's reading)
	local spec = Hud.cluster and Hud.cluster[A.kind]
	local shift = 0
	if type(spec) == "table" and m.VX then
		local ax = m.VX + spec[1] * f
		local half = w * f / 2
		shift = max(min(0, m.VX - 4 - (ax + half)), 4 - (ax - half)) / f
	end
	cap.Position = UDim2.new(0.5, shift, 1, K.KEY_EDGE + K.TAG_GAP)
	cap.Size = UDim2.fromOffset(w, h)
	plate.Position = cap.Position
	plate.Size = cap.Size
	A.capText = fullText -- (the HUD's name: Hud.Update re-places the tag when it changes)
	A.capShown = text
	A.capBase = shift
	Hud.SpreadCaptions(m)
end

-- (keys lane: SPECIAL's "MARSHMALLOW" tag, as wide as the word, ran over TARGET's tag beside it at 1280 x 720) the PC tags
-- under the keys, right to left: a tag that would touch the one on its right in the same rows moves left by what it lacks
-- (4 px apart), never into the screen's middle 40% (Hud.FaceTagShift's rule); the keys never move. Each pass starts from
-- the tags' own places (A.capBase), so it can run after every tag placed. Design px from Commands' right edge (the screen's)
function Hud.SpreadCaptions(m)
	if not (m and not m.Touch and Hud.buttons and Hud.cluster) then
		return
	end
	local tags = {}
	local left = -0.3 * m.W
	for kind, A in pairs(Hud.buttons) do
		local spec = Hud.cluster[kind]
		local cap = A.Caption
		if type(spec) == "table" and A.capBase ~= nil and cap and cap.Visible and A.Button.Visible then
			local top = spec[2] + spec[3] / 2 + K.KEY_EDGE + K.TAG_GAP
			tags[#tags + 1] = { A = A, cx = spec[1], d = spec[3], shift = A.capBase, w = cap.Size.X.Offset, top = top, bot = top + cap.Size.Y.Offset }
		end
	end
	table.sort(tags, function(a, b)
		return a.cx + a.shift > b.cx + b.shift
	end)
	local air = Hud.Air(m, 4 + K.INK_AIR_PX)
	for i, a in ipairs(tags) do
		local pusher = nil
		for j = 1, i - 1 do
			local b = tags[j]
			if a.top < b.bot and b.top < a.bot then
				-- (keys look r4: 4 design px between the boxes left their 2 px frames 0.8 px over each other at 1280 x 720)
				-- both frames and K.INK_AIR_PX of air
				local over = (a.cx + a.shift + a.w / 2 + air) - (b.cx + b.shift - b.w / 2)
				if over > 0 then
					a.shift = a.shift - over
					pusher = b
				end
			end
		end
		a.shift = max(a.shift, min(0, left - (a.cx - a.w / 2)))
		-- (keys look r5 c05: at 1280 x 720 SPECIAL's whole-name tag pushed TARGET's 67 px off its key) a tag stays under its
		-- key, its right edge a quarter key past the key's centre at least; where the tag on its right pushed it further,
		-- that tag gets the room left (A.capRoom: Hud.PlaceCaptionUnder shows its name's last words that fit) and the tags
		-- are spread again from their own places
		local reach = a.cx + a.d / 4
		if pusher and a.cx + a.shift + a.w / 2 < reach - 0.5 then
			local b = pusher
			local edgeR = -4 / max(0.05, m.F) -- (the screen's right edge, 4 px kept: PlaceCaptionUnder's clamp)
			local from = min(reach, a.cx + a.w / 2) + air
			-- the widest tag for b whose left edge stays at `from`: centred under its key, or against the screen's edge
			local room = math.floor((b.cx - from <= edgeR - b.cx) and 2 * (b.cx - from) or (edgeR - from))
			if b.w > room and (b.A.capRoom == nil or room < b.A.capRoom) then
				b.A.capRoom = room
				setText(b.A.Caption, b.A.capText or b.A.Caption.Text)
				Hud.PlaceCaptionUnder(b.A, b.A.Button.Size.X.Offset, m) -- (spreads the tags again)
				return
			end
		end
	end
	for _, a in ipairs(tags) do
		local p = a.A.Caption.Position
		a.A.Caption.Position = UDim2.new(p.X.Scale, a.shift, p.Y.Scale, p.Y.Offset)
		a.A.NamePlate.Position = a.A.Caption.Position
	end
end

-- (kit-b U9-6) a key's colour (its role's, or the fighter's element for ELEMENT) and the ink of what sits on it
function Hud.PaintFace(A, color)
	A.faceColor = color
	A.drawn = nil
	Hud.PaintKey(A, os.clock())
end

-- (LOOK-ui2) draws a keycap for its state (a no-op when nothing changed; MovementController's paintKey): sunk onto its lip
-- while pressed or cooling down; cooling, the face is the well and the role's colour (Charge) rises from the lip in whole
-- K.KEY_STEP steps; the cue (DASH's dodge call, a full SPECIAL) flips the edge and the lip to opaque gold (DASH: sky) and
-- back; a refused press (Hud.Shake) shows a red edge for a moment and steps the face sideways in whole px
function Hud.PaintKey(A, now)
	if not (A and A.Face and A.Lip) then
		return
	end
	now = now or os.clock()
	if A.Button:GetAttribute("Cue") ~= (A.cue == true) then
		A.Button:SetAttribute("Cue", A.cue == true) -- (the blink's state for a test: the call is on, whatever its phase)
	end
	local d = A.size or A.Button.Size.X.Offset
	local cooling = A.cooling == true
	local sink = (A.pressed or cooling) and K.KEY_SINK or 0
	local lipPx = K.KEY_LIP - sink
	local inner = d - sink - lipPx
	-- (Pitch 2 item 1b) the three keys' MOVE shows the special's meter (GoldLight from the lip), not the element's charge: a
	-- cooling MOVE is the well with the meter and the seconds on it
	local chargePx = (cooling and not A.three) and (floor(clamp(A.fill or 0, 0, 1) * inner / K.KEY_STEP) * K.KEY_STEP) or 0
	local meterPx = (A.three and not A.full) and (floor(clamp(A.meter or 0, 0, 1) * inner / K.KEY_STEP) * K.KEY_STEP) or 0
	local cue = A.cue == true and sin(now * 8) > 0
	local deny = (A.Button:GetAttribute("DenyUntil") or 0) > now
	local shake = deny and ((floor(now * 30) % 2 == 0) and 2 or -2) or 0
	local color = A.faceColor or KB.Face
	local key = table.concat({ sink, chargePx, meterPx, cue and 1 or 0, deny and 1 or 0, shake, d, color.R, color.G, color.B }, ",")
	if A.drawn == key then
		return
	end
	A.drawn = key
	local cueColor = (A.kind == "Dash") and SIGN.Sky or SIGN.Gold
	A.Face.Position = UDim2.fromOffset(shake, sink)
	A.Face.Size = UDim2.new(1, 0, 1, -sink)
	if A.capTop then
		-- a touch key's name tag lies on the face: it sinks and steps with it
		A.Caption.Position = UDim2.new(0.5, (A.capShift or 0) + shake, 0, A.capTop + sink)
		A.NamePlate.Position = A.Caption.Position
	end
	A.Face.BackgroundColor3 = cooling and KB.Well or color
	A.FaceStroke.Color = deny and SIGN.Red or (cue and cueColor or KB.Edge)
	A.Lip.Size = UDim2.new(1, 0, 0, lipPx)
	A.Lip.BackgroundColor3 = cue and cueColor or (cooling and SIGN.WellEdge or Theme.SignLipOf(color))
	A.Charge.Visible = chargePx > 0
	A.Charge.BackgroundColor3 = color
	A.Charge.Position = UDim2.new(0, 0, 1, -lipPx)
	A.Charge.Size = UDim2.new(1, 0, 0, chargePx)
	if A.Meter then
		A.Meter.Visible = meterPx > 0
		A.Meter.Position = UDim2.new(0, 0, 1, -lipPx)
		A.Meter.Size = UDim2.new(1, 0, 0, meterPx)
	end
	-- the ink of the glyph and the countdown: brown on the well and the charge, else the ink that reads on the face
	local ink = cooling and KB.Ink or Theme.TextOn(color)
	A.Glyph.TextColor3 = ink
	A.Count.TextColor3 = ink
end

-- a touch button's name tag for `text` on a button `d` design px wide (kit-b U9-6): w, h, the text size (design px). At
-- NAME_PX on the screen, one size, a little wider than the face (TARGET's: the face's width), wider still where a word or
-- the 2-line wrap needs it, 1 or 2 lines (TARGET: 1). `whole`: TARGET's flash takes the whole face. Hud.ClusterLayout
-- leaves the tags their room with it (U9-6 review)
function Hud.FaceTag(kind, text, d, whole)
	local f = max(0.05, Hud.m and Hud.m.F or 1)
	local px = math.ceil(K.NAME_PX / f - 1e-6)
	local w = d + ((kind == "Target") and 0 or 14)
	local pad = 6
	for word in string.gmatch(tostring(text), "%S+") do
		w = max(w, math.ceil(textWidth(word, px)) + 2 * pad)
	end
	local maxLines = (whole or kind ~= "Target") and 2 or 1
	while wrapLines(text, w - 2 * pad, px) > maxLines and w < 3 * d do
		w = w + 2
	end
	local lines = min(maxLines, wrapLines(text, w - 2 * pad, px))
	return w, whole and (d - K.KEY_LIP) or (lines * math.ceil(px * 1.2) + 4), px
end

-- how far a tag `w` design px wide moves aside from the centre of its button (spec = Hud.ClusterLayout's { x, y, d }): only
-- to stay out of the screen's centre 40% (where its button is clear of it) and on the screen. From the layout's own numbers
-- (U9-6 review: it read AbsolutePosition, which can be stale before the first layout pass). Design px
function Hud.FaceTagShift(spec, w, m)
	if not (spec and m) or w <= spec[3] then
		return 0
	end
	local f = max(0.05, m.F)
	local vx = m.VX
	local ax = vx + spec[1] * f -- the button's centre on the screen (Commands' right edge is the screen's)
	local half, bhalf = w * f / 2, spec[3] * f / 2
	local shift = 0
	if ax >= vx / 2 and ax - bhalf >= vx * 0.7 - 0.5 and ax - half < vx * 0.7 then
		shift = vx * 0.7 - (ax - half)
	elseif ax < vx / 2 and ax + bhalf <= vx * 0.3 + 0.5 and ax + half > vx * 0.3 then
		shift = vx * 0.3 - (ax + half)
	end
	shift = min(shift, vx - 4 - (ax + half))
	shift = max(shift, 4 - (ax - half))
	return shift / f
end

-- a touch key's name (kit-b U9-6; was a TextScaled label at 11-15 px) on its stone tag over the lower part of the face, its
-- bottom on the lip (LOOK-ui2: a keycap's label strip; it lay on a round face with the ring's arc under it); the glyph and
-- the countdown keep the face above it. `whole`: TARGET's flash (NEXT / AUTO / ONE ENEMY) takes the whole face, no tag
function Hud.PlaceFaceName(A, d, whole)
	if A.block and not whole and Hud.PlaceBlockFace(A, d) then
		return
	end
	local f = max(0.05, Hud.m and Hud.m.F or 1)
	local cap, plate = A.Caption, A.NamePlate
	local w, h, px = Hud.FaceTag(A.kind, cap.Text, d, whole)
	cap.TextSize = px
	cap:SetAttribute("BaseText", px)
	local top = whole and 0 or (d - K.KEY_LIP - h)
	local shift = Hud.FaceTagShift(Hud.cluster and Hud.cluster[A.kind], w, Hud.m)
	cap.Position = UDim2.new(0.5, whole and 0 or shift, 0, top)
	A.capTop, A.capShift = top, whole and 0 or shift
	cap.Size = UDim2.fromOffset(whole and d or w, h)
	cap.TextYAlignment = Enum.TextYAlignment.Center
	cap.TextColor3 = whole and Theme.TextOn(A.faceColor or KB.Face) or KB.Ink
	plate.Visible = not whole
	plate.Position = cap.Position
	plate.Size = cap.Size
	-- the glyph and the countdown share what the tag leaves of the face (Pitch 2 item 1b: and what MOVE's HOLD tag leaves of
	-- its top while it shows)
	local skip = (A.three and A.full and A.HoldTag) and Hud.HoldTagIn() or 0
	-- (a long special's 2-line tag on a 68 px MOVE: the small star keeps its 18 px, its top under the HOLD tag's foot)
	skip = min(skip, max(0, top - 2 - 18))
	local room = whole and (d - K.KEY_LIP) or max(8, top - 2 - skip)
	A.blockRow = nil
	A.Glyph.Position = UDim2.fromOffset(0, skip)
	A.Glyph.Size = UDim2.new(1, 0, 0, room)
	A.Count.Position = A.Glyph.Position
	A.Count.Size = A.Glyph.Size
	if room < (A.iconPx or 18) + 4 and (A.iconPx or 18) > 18 then
		A.iconPx = 18
		PixelIcon.Set(A.Glyph, A.glyphName or ICON[A.kind], A.iconPx)
	elseif A.three and d >= K.KEY_BIG and A.iconPx ~= 27 and room >= 27 + 4 then
		-- (Pitch 2 item 1b) MOVE's HOLD tag gone again: its big glyph back
		A.iconPx = 27
		PixelIcon.Set(A.Glyph, A.glyphName or ICON[A.kind], A.iconPx)
	end
	A.Count.TextSize = max(math.ceil(K.MIN_TEXT_PX / f - 1e-6), min(floor(d * 0.3), room))
	A.Count:SetAttribute("BaseText", A.Count.TextSize)
end

-- (Pitch 2 item 1b, look review r0: MOVE and DASH kept kit-b's touch tag, a stone plate wider than the face over its lower
-- part, so only RUN was one block, and a cooling MOVE showed its seconds without its glyph) the three keys' MOVE / DASH as
-- the mock draws them and MovementController's RUN is: ONE block, the glyph over the name, centred on the face above its lip
-- (and under the part of MOVE's HOLD tag over its top edge), the name at the phone floor in at most 2 lines inside the face.
-- Cooling, the seconds stand beside the glyph in its row (Hud.PlaceBlockCount). -> false where the name cannot sit inside the
-- face at the 14 px floor (a word wider than the face, or 3 lines: an 80 px MOVE holds about 8 capitals a line; 11 of the 53
-- evolved specials, THUNDERHEAD BREATH, WISH UPON THE STARS...): that one keeps kit-b's tag (Hud.PlaceFaceName), the floor
-- holding
function Hud.PlaceBlockFace(A, d)
	local m = Hud.m
	local f = max(0.05, m and m.F or 1)
	local cap = A.Caption
	local px = math.ceil(Hud.FloorPx() / f - 1e-6)
	local iw = d - 4 -- (the face's width less 2 px a side, as the mock's; the wood edge is drawn outside it)
	for word in string.gmatch(tostring(cap.Text), "%S+") do
		if textWidth(word, px) > iw then
			return false
		end
	end
	local lines = wrapLines(cap.Text, iw, px)
	if lines > 2 then
		return false -- (WISH UPON THE STARS: three lines and the glyph do not fit the face at the floor)
	end
	local capH = lines * math.ceil(px * 1.2)
	local skip = (A.three and A.full and A.HoldTag) and Hud.HoldTagIn() or 0
	local faceH = d - K.KEY_LIP
	local iconPx = (d >= K.KEY_BIG) and 27 or 18
	if iconPx > 18 and iconPx + 2 + capH > faceH - skip - 4 then
		iconPx = 18
	end
	if A.iconPx ~= iconPx then
		A.iconPx = iconPx
		PixelIcon.Set(A.Glyph, A.glyphName or ICON[A.kind], iconPx)
	end
	local top = skip + max(0, floor((faceH - skip - (iconPx + 2 + capH)) / 2))
	A.blockRow = { top = top, icon = iconPx, d = d }
	cap.TextSize = px
	cap:SetAttribute("BaseText", px)
	cap.TextTruncate = Enum.TextTruncate.None
	cap.TextYAlignment = Enum.TextYAlignment.Center
	cap.TextColor3 = KB.Ink
	cap.Position = UDim2.new(0.5, 0, 0, top + iconPx + 2)
	cap.Size = UDim2.fromOffset(iw, capH)
	A.capTop, A.capShift = top + iconPx + 2, 0
	A.NamePlate.Visible = false
	-- the seconds: the glyph's height at most, the floor at least
	A.Count.TextSize = max(px, iconPx)
	A.Count:SetAttribute("BaseText", A.Count.TextSize)
	A.countPlaced = nil
	Hud.PlaceBlockCount(A)
	return true
end

-- (look review r0) a block key's glyph row: the glyph alone, centred; cooling, the glyph and the seconds side by side,
-- centred together (the seconds keep the glyph's ink and stay off its pixels). A no-op while the text is the one placed
function Hud.PlaceBlockCount(A)
	local row = A.blockRow
	if not row then
		return
	end
	local text = (A.Count.Visible and A.Count.Text) or ""
	if A.countPlaced == text then
		return
	end
	A.countPlaced = text
	if text == "" then
		A.Glyph.Position = UDim2.fromOffset(0, row.top)
		A.Glyph.Size = UDim2.new(1, 0, 0, row.icon)
		A.Count.Position = A.Glyph.Position
		A.Count.Size = A.Glyph.Size
		return
	end
	local gap = 4
	local cw = math.ceil(textWidth(text, A.Count.TextSize)) + 2
	local room = row.d - 4
	if row.icon + gap + cw > room then
		-- (a long count on a small key: the seconds at the floor)
		A.Count.TextSize = math.ceil(Hud.FloorPx() / max(0.05, Hud.m and Hud.m.F or 1) - 1e-6)
		A.Count:SetAttribute("BaseText", A.Count.TextSize)
		cw = math.ceil(textWidth(text, A.Count.TextSize)) + 2
	end
	local x0 = floor((row.d - (row.icon + gap + cw)) / 2)
	A.Glyph.Position = UDim2.fromOffset(x0, row.top)
	A.Glyph.Size = UDim2.fromOffset(row.icon, row.icon)
	A.Count.Position = UDim2.fromOffset(x0 + row.icon + gap, row.top)
	A.Count.Size = UDim2.fromOffset(cw, row.icon)
end

-- (keys look r4) design px for `px` screen px of air at the HUD's scale
function Hud.Air(m, px)
	return math.ceil(px / max(0.05, m and m.F or 1) - 1e-6)
end

-- (keys look r4) design px from the fighter card's box to its helpers: the card's edge (2 screen px on a phone, 3 on a
-- PC) and its hard shadow (SignKit.Shadow's Finish.Card on whole screen px), the helper's own 2 px frame and
-- K.INK_AIR_PX of air; a PC's key cap stands over its cell's top edge (Hud.PlaceHelper: 4 design px wide, 2 compact): that
-- too
function Hud.TeamGap(m)
	local f = max(0.05, m and m.F or 1)
	local cap = (m and not m.Touch) and (m.Compact and 2 or 4) or 0
	return math.ceil(SignKit.Px(3, f) + SignKit.Px(Theme.Finish.Card, f) - 1e-6) + cap + Hud.Air(m, 2 + K.INK_AIR_PX)
end

-- (keys look r4: 6 design px between the cells left helper 1's Swap 0.8 px off helper 2's tags) design px between two
-- helper cells: their two 2 px frames and K.INK_AIR_PX of air
function Hud.CellGap(m)
	return Hud.Air(m, 4 + K.INK_AIR_PX)
end

-- (keys look r4: 8 design px under the helpers left the selected row's gold target bracket 0.8 px over their Swap keys at
-- 360 x 640) design px from the team block to an enemy list under it: the bracket stands 4 design px and its 2 px stroke
-- outside the row, the helpers' 2 px frames, K.INK_AIR_PX of air
function Hud.ListGap(m)
	return 4 + Hud.Air(m, 4 + K.INK_AIR_PX)
end

-- the fighter card + helper cells (sizes + positions; Team-local); returns the Team block's size
-- (top: the Team block's top, design px, where Hud.Rebuild is about to put it; else where it stands)
function Hud.LayoutFighter(B, m, top)
	local F = Hud.F
	local compact = m.Compact
	local w = compact and (Hud.fcW or K.FC_W_COMPACT) or K.FC_W
	local pad = compact and 10 or 16
	local barW = w - 2 * pad
	local y = compact and 8 or 12
	local nameSize = compact and 20 or 26
	-- (keys look r4: a phone's name row 26 tall for its 22 px Lv tag and 20 px name; 640 x 360's helper column needed the 4)
	local nameH = compact and 22 or 32
	F.Name.TextSize = nameSize
	F.Name:SetAttribute("BaseText", nameSize)
	local minSize = math.ceil(K.MIN_TEXT_PX / max(0.05, m.F))
	local lvSize = max(compact and 15 or 17, minSize)
	-- (keys lane, look fixA r1 / keys r2 minor: "Biscuit B...", "Mallow ...", "Mallow Kitt..." at every size, even where the
	-- card had room) the Lv tag as wide as this fighter's own level ("Lv 34", not always "Lv 100"), and the name below steps
	-- down to the readability floor before it is cut
	local fu0 = B.fighterId and B.units and B.units[B.fighterId]
	local lvText = (fu0 and fu0.level) and ("Lv " .. tostring(floor(fu0.level))) or "Lv 100"
	-- ("Lv 100" kept 0.9 of the 0.62 em guess + 14; a shorter level's own text 4 px more: battle_family_fits read "Lv 30"
	-- at 62 px, wanting its spare past that)
	local lvW = floor(textWidth(lvText, lvSize) * 0.9) + ((lvText == "Lv 100") and 14 or 18)
	local badge = compact and 22 or 26
	local starsW = (B.fighterEvo or 0) > 0 and (compact and 30 or 38) or 0
	-- (keys look r4: the Lv tag's and the badge's 2 px frames met, 5 design px apart = 4 screen px at a phone's 0.8) the
	-- badge stands its frame, the tag's and 1 screen px off the Lv tag
	local f0 = max(0.05, m.F)
	local tagGap = max(5, math.ceil(5 / f0 - 1e-6))
	-- (keys look r3: 390 x 844's card narrowed off the enemy list read "Biscuit Bear" 83 px in 83) a phone's badge without
	-- stars ends on the column's right edge, as the HP number and the hearts under it (it stopped 5 px short): the name
	-- keeps those 5 px
	local nameW = barW - lvW - badge - starsW - ((compact and starsW == 0) and 11 or 16) - (tagGap - 5)
	local nameFloor = max(minSize, compact and 16 or 18)
	-- (keys lane: an evolved fighter's "Mallow Kitten" still read "Mallow K..." on every phone) where the name does not fit its
	-- row at the floor beside the stars, a phone's stars move down to the right end of the ENERGY caption's row
	local starsLow, badgeLow = false, false
	if compact and starsW > 0 and fu0 and fu0.name then
		local nm = tostring(fu0.name)
		local okN, sz = pcall(Theme.Measure, nm, F.Name:GetAttribute("FontRole") or "Heading", nameFloor)
		local need = max((okN and typeof(sz) == "Vector2") and sz.X or 0, #nm * nameFloor * 0.56) * 1.04
		if need > nameW then
			starsLow = true
			nameW = barW - lvW - badge - 11 - (tagGap - 5)
			-- (keys look r4: the badge under the hearts needs the card 7 design px taller, which 640 x 360's helper column has
			-- not got) the badge goes down only where the name, as the face measures it (4 % over), does not fit beside it:
			-- a landscape phone's 232 px row holds "Mallow Kitten" at the floor (117 px), 360 x 640's 210 does not
			local measured = (okN and typeof(sz) == "Vector2" and sz.X > 0) and (sz.X * 1.04) or need
			if measured > nameW then
				-- (360 x 640's narrow card, beside the currency chip: still "Mallow Kitt...") the element's badge goes down too,
				-- left of the stars (the card's lip already wears the element's colour)
				badgeLow = true
				nameW = barW - lvW - 6
			end
		end
	elseif compact and not m.Landscape and fu0 and fu0.name then
		-- (review C, I11: the 208 card beside the list in the wallet's spot read "Biscuit ...") a fighter without stars whose
		-- name, as the face measures it (4 % over), does not fit beside the Lv tag and the badge: the badge goes down to the
		-- ENERGY caption's row, at its right end, as an evolved fighter's does
		local nm = tostring(fu0.name)
		local okN, sz = pcall(Theme.Measure, nm, F.Name:GetAttribute("FontRole") or "Heading", nameFloor)
		local measured = (okN and typeof(sz) == "Vector2" and sz.X > 0) and (sz.X * 1.04) or (#nm * nameFloor * 0.56 * 1.04)
		if measured > nameW then
			starsLow, badgeLow = true, true
			nameW = barW - lvW - 6
		end
	end
	if starsLow then
		-- (keys look r3: the 18 px badge and the evo star on the 14 px ENERGY caption's row lay 18 x 4 px on the card's gold
		-- lip and touched the hearts, at every phone size) the name's row is the Lv tag's height and starts 2 px higher: the
		-- 6 px it gives go to the row the stars (and the badge) moved to, which then holds them whole between the hearts and
		-- the lip; the card keeps its height (a taller card moved 360 x 640's boss strip off the top)
		y = 6
		nameH = 22
	end
	F.Name.Position = UDim2.fromOffset(pad, y)
	F.Name.Size = UDim2.fromOffset(nameW, nameH)
	if fu0 and fu0.name then
		Hud.FitLine(F.Name, tostring(fu0.name), nameSize, nameFloor, nameW)
		setText(F.Name, tostring(fu0.name)) -- (the whole name: TextTruncate cuts it only where the floor still runs past)
	end
	F.Level.Size = UDim2.fromOffset(lvW, compact and 22 or 26)
	F.Level.Position = UDim2.fromOffset(pad + nameW + 6, y + (nameH - (compact and 22 or 26)) / 2)
	F.Level.TextSize = lvSize
	F.Level:SetAttribute("BaseText", lvSize)
	F.Element.Size = UDim2.fromOffset(badge, badge)
	F.Element.Position = UDim2.fromOffset(pad + nameW + 6 + lvW + tagGap, y + (nameH - badge) / 2)
	F.ElementGlyph.TextSize = floor(badge * 0.6)
	F.ElementGlyph:SetAttribute("BaseText", F.ElementGlyph.TextSize)
	F.Stars.Position = UDim2.fromOffset(pad + nameW + 6 + lvW + tagGap + badge + 4, y)
	F.Stars.Size = UDim2.fromOffset(starsW, nameH)
	F.Stars.Visible = starsW > 0
	y = y + nameH + (compact and 4 or 6)
	-- (LOOK-ui2) HP: the block row and the number beside it (a phone's narrow card shows the HP only: "2,558", the row says the
	-- rest), the number's column as wide as the fighter's max HP drawn at the size Hud.FixText gives it
	local hpH = compact and 18 or 22
	local hpText = compact and 14 or 16
	local drawnPx = max(hpText, math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6))
	Hud.hpShort = compact
	local fu = B.fighterId and B.units[B.fighterId]
	local maxText = Theme.Short(floor((fu and fu.maxHp or 9999) + 0.5))
	local numText = compact and maxText or (maxText .. " / " .. maxText)
	local okN, sizeN = pcall(Theme.Measure, numText, "Heading", drawnPx)
	local numW = math.ceil(max((okN and typeof(sizeN) == "Vector2") and sizeN.X or 0, textWidth(numText, drawnPx) * 0.92)) + 4
	local rowW = barW - numW - 8
	F.Hp.Position = UDim2.fromOffset(pad, y)
	F.Hp.Size = UDim2.fromOffset(rowW, hpH)
	F.HpText.Position = UDim2.fromOffset(pad + rowW + 8, y)
	F.HpText.Size = UDim2.fromOffset(numW, hpH)
	F.HpText.TextSize = hpText
	F.HpText:SetAttribute("BaseText", hpText)
	y = y + hpH + (compact and 5 or 7)
	-- ENERGY: a row as long as HP's (one grid of blocks), the lives' hearts in the number's column beside it
	local enH = compact and 12 or 14
	local hs = compact and 18 or 22
	F.Energy.Position = UDim2.fromOffset(pad, y)
	F.Energy.Size = UDim2.fromOffset(rowW, enH)
	F.Lives.AnchorPoint = Vector2.new(1, 0)
	F.Lives.Position = UDim2.fromOffset(pad + barW, y + floor((enH - hs) / 2))
	F.Lives.Size = UDim2.fromOffset(3 * hs + 4, hs)
	for i, h in ipairs(F.Hearts) do
		h.Size = UDim2.fromOffset(hs, hs)
		h.Position = UDim2.fromOffset((i - 1) * (hs + 2), 0)
		h.TextSize = hs - 2
		h:SetAttribute("BaseText", hs - 2)
	end
	local livesFoot = y + floor((enH - hs) / 2) + hs
	y = y + enH + max(3, math.ceil((hs - enH) / 2) + 2)
	local capH = compact and 18 or 22
	local capSize = compact and 14 or 15
	local capW = starsLow and (barW - starsW - 4 - (badgeLow and (badge + 4) or 0)) or barW
	-- the caption's row; (keys look r3) where the stars (and the badge) moved down to it, the row runs from the hearts' foot
	-- and is as tall as the tallest of them (the star is 9 whole screen px cells: 18 px drawn at any scale) and 3 px more:
	-- all of it above the card's lip, the caption, the badge and the stars centred on one line
	local rowY, rowH = y, capH
	if starsLow and not badgeLow then
		-- (keys look r3) the stars alone: the row runs from the hearts' foot, as tall as the 18 screen px star and 3 px more
		-- (the star's points miss the hearts' tips: battle_hud_no_overlap measures the cells)
		rowY = livesFoot
		rowH = max(capH, math.ceil(18 / f0)) + 3
	elseif starsLow then
		-- (keys look r4: the heart's 16 px pixel art ran 1.6 px past its 14.4 px box onto the badge's frame under it, and the
		-- badge's frame 0.6 px onto the lip) the row runs from the hearts' INK (PixelIcon's whole-px cells: 9 of them from
		-- the icon's padded origin, Host's 18 px icon centred in the heart) and holds the badge with its 2 px frame (or the
		-- 18 px star) a whole screen px clear of the hearts above and the lip below: the card grows by what that needs
		local cellD = PixelIcon.Px(2, f0)
		local padD = floor((18 - 9 * cellD) / 2 * f0 + 1e-6) / f0
		local heartFoot = livesFoot - hs + floor((hs - 18) / 2) + padD + 9 * cellD
		local air = math.ceil(1.5 / f0 - 1e-6)
		rowY = max(livesFoot, math.ceil(heartFoot - 1e-6))
		rowH = max(capH, badgeLow and (badge + math.ceil(4 / f0 - 1e-6)) or 0, math.ceil(18 / f0 - 1e-6)) + 2 * air
	end
	F.EnergyText.Position = UDim2.fromOffset(pad, rowY + floor((rowH - capH) / 2))
	F.EnergyText.Size = UDim2.fromOffset(capW, capH)
	F.EnergyText.TextSize = capSize
	F.EnergyText.TextTruncate = Enum.TextTruncate.AtEnd
	F.EnergyText:SetAttribute("BaseText", capSize)
	-- (keys look r3: with the stars and the badge on its row, 390 x 844's narrower card read "83/100": the 0.62 em guess is
	-- 30 px wider than the words) the words' real width (Theme.Measure, 4 % over), the guess where it cannot measure
	local capText = "ENERGY " .. METER_MAX .. "/" .. METER_MAX
	local okC, mC = pcall(Theme.Measure, capText, "Label", max(capSize, minSize))
	local capNeed = (okC and typeof(mC) == "Vector2" and mC.X > 0) and (mC.X * 1.04 + 2) or textWidth(capText, max(capSize, minSize))
	Hud.energyShort = capNeed > capW
	if starsLow then
		F.Stars.Position = UDim2.fromOffset(pad + barW - starsW, rowY)
		F.Stars.Size = UDim2.fromOffset(starsW, rowH)
		if badgeLow then
			-- (review C: a fighter without stars: the badge alone at the row's right end, as the hearts above end)
			local bx = (starsW > 0) and (pad + barW - starsW - 4 - badge) or (pad + barW - badge)
			F.Element.Position = UDim2.fromOffset(bx, rowY + floor((rowH - badge) / 2))
		end
	end
	y = rowY + rowH + (compact and 6 or 10)
	local cardH = y
	Hud.fighterCard.Root.Size = UDim2.fromOffset(w, cardH)
	Hud.fighterCard.Root.Position = UDim2.fromOffset(0, 0)
	-- helpers (LOOK-ui2: square tiles): side by side under the card (wide) / a column (compact)
	local tile = compact and K.PORTRAIT_COMPACT or K.PORTRAIT
	local cellW = compact and K.HELPER_W_COMPACT or K.HELPER_W
	if compact then
		-- (a phone: the column ends before the centre 40%; kit-b U9-6: a landscape phone has room for a longer buff name)
		local room = floor(m.W * 0.3) - K.EDGE
		if m.Landscape and Hud.ThreeKeys(m) then
			-- (Pitch 2 item 1b) CHEER / BACK stand beside the column (CheerUp.TeamSpots): it ends that much sooner
			room = room - math.ceil((K.TEAM_KEY_W_PX + K.TEAM_KEY_GAP_PX + 2) / max(0.05, m.F))
		end
		cellW = max(tile + 78, min(m.Landscape and K.HELPER_W_WIDE or cellW, room))
		if not m.Landscape and Hud.ThreeKeys(m) and room < tile + 78 then
			-- (Pitch 2 item 1b, look review r1: at 360 x 640 "STONE SKIN" broke as "STON / E...") a small tall phone, whose
			-- column's least width already passes the centre 40%: the column is as wide as the CHEER / BACK row under it, so a
			-- word of the buff's name fits beside the tile (390 x 844 keeps its column, which holds the word, inside the 30%).
			-- (keys lane, look fixA r1 follow-up: the full raid's strip now spans 360 x 640's top, its two helpers side by side
			-- under the fighter card broke "STON / E..." again) two helpers side by side take the same cells: the row reaches
			-- further right, over the empty sky under the strips (battle_hud_no_overlap keeps it off every card)
			cellW = max(cellW, math.ceil((2 * K.TEAM_KEY_W_PX + K.TEAM_KEY_GAP_PX) / max(0.05, m.F)))
		end
	end
	-- (kit-b U9-6, the render gate: "Lv 34" spilled out of its 48 px pill) the tags' text stays at the floor on the screen
	local lvPx = max(16, minSize)
	local tall = compact and not m.Landscape
	local L = { Px = lvPx, H = lvPx + 6, Tile = tile, CdH = 8, CellW = cellW, Compact = compact, Tall = tall, BuffH = lvPx + 6, F = m.F, Touch = m.Touch }
	-- one cell height whatever the texts (FillFighter places the tags again once it knows them): wide, a column of the tile,
	-- its blocks, the Lv tag, the buff's tag and SWAP; a tall phone, the tags beside the tile (the buff's on two lines) and
	-- SWAP the cell's width under them; a landscape phone, the tags and SWAP beside the tile
	local cellH
	if not compact then
		cellH = tile + 4 + L.CdH + 4 + L.H + 4 + L.BuffH + 6 + 28
	elseif tall then
		cellH = max(tile + 4 + L.CdH, L.H + 4 + 2 * math.ceil(lvPx * 1.2) + 4) + 4 + 30
		if Hud.helpersRow then
			-- (keys look r4: under 360 x 640's boss strip the block had no room for the air the parts keep, the shadows counted,
			-- and the strip gave way to the old card) helpers side by side take the short phone's cell (Hud.PlaceHelper's
			-- LvSwap): the Lv tag and SWAP's arrows on the top row, the buff's name under them on two solid lines, 44 design px
			-- shorter; each cell as wide as the tile, "Lv 100"'s tag and the arrows need
			L.LvSwap = true
			L.NameH = 2 * lvPx + 4
			cellH = max(tile + 4 + L.CdH, L.H + 2 + L.NameH)
			local lv100 = math.ceil(3.34 * lvPx) + 14
			cellW = max(cellW, tile + 8 + lv100 + 4 + K.SWAP_ICON_W)
			L.CellW = cellW
		end
	else
		-- (keys look r5 c04: at 844 x 390, the approved 01b C's own size, the evolved fighter's card 4 design px taller left
		-- the Lv / name / Swap cells 3 px past the stick's ring, and both helpers took the short phone's arrows-only Swap)
		-- a landscape phone's Lv tag, name plate and SWAP share one frame between them, as 01b C draws its cells: 4 design
		-- px between the boxes stood their 2 px frames 0.8 px into each other, a 3.2 px double line
		L.RowGap = SignKit.Px(2, m.F)
		cellH = max(tile + 4 + L.CdH, L.H + L.RowGap + L.BuffH + L.RowGap + 30)
		if Hud.ThreeKeys(m) then
			-- (Pitch 2 item 1b, look review r1: at 640 x 360, 667 x 375 and 740 x 360 the second helper's SWAP lay on Roblox's
			-- stick ring; at 667 x 375 "STONE S...", "TIDE ME...") where the column of Lv / name / SWAP rows would reach the
			-- stick's ring, the Lv tag and SWAP (its arrows alone) share the top row and the name goes under them, on two lines
			-- where that column still ends above the ring (Hud.PlaceHelper)
			local colTop = (tonumber(top) or (Hud.team and Hud.team.Position.Y.Offset) or K.EDGE) + cardH + Hud.TeamGap(m)
			-- (keys look r4: at 640 x 360 helper 2's box ended 1 design px above the ring, its name tag's 2 px frame 1.2 px
			-- into it) the cells' ink, their frames, ends above the ring
			local ring = Hud.StickRingTop(m) - Hud.Air(m, 2)
			if colTop + 2 * cellH + Hud.CellGap(m) > ring then
				-- (keys look r4: the air under the fighter card's shadow and between the cells cost 844 x 390 the mock-up's cell,
				-- Lv / buff / Swap under each other, 5.5 design px short of the ring) first the same rows 2 px tighter each: the
				-- tags' 14.4 px text in 17.6 px tags (the fighter card's own), SWAP 28 tall (its pad is the 44 px thumb)
				local tH, tS = lvPx + 4, 28
				local tight = max(tile + 4 + L.CdH, tH + L.RowGap + tH + L.RowGap + tS)
				if colTop + 2 * tight + Hud.CellGap(m) <= ring then
					L.H, L.BuffH, L.SwapH = tH, tH, tS
					cellH = tight
				end
			end
			if colTop + 2 * cellH + Hud.CellGap(m) > ring then
				local nameH2 = 2 * math.ceil(lvPx * 1.2) + 2
				local two = max(tile + 4 + L.CdH, L.H + 2 + nameH2)
				L.LvSwap = true
				if colTop + 2 * two + Hud.CellGap(m) > ring then
					-- (keys lane, keys look r2: at 640 x 360 the 1.2 lines missed the ring by 6 design px and the names read
					-- "STONE ...", "TIDE M...") the two lines set solid (a line as tall as the text, the label's LineHeight 1:
					-- capitals have no descenders), 2 px over them
					nameH2 = 2 * lvPx + 4
					two = max(tile + 4 + L.CdH, L.H + 2 + nameH2)
				end
				if colTop + 2 * two + Hud.CellGap(m) > ring then
					-- (keys look r4: the air under the fighter card's shadow and between the cells took 640 x 360's last 10 design
					-- px, the names read "TIDE M...") the Lv row and the two lines 2 px tighter each: the tag's 14.4 px text in a
					-- 17.6 px tag (the fighter card's own), the lines 1.6 px over the text
					local h2, n2 = lvPx + 4, 2 * lvPx + 2
					local t2 = max(tile + 4 + L.CdH, h2 + 2 + n2)
					if colTop + 2 * t2 + Hud.CellGap(m) > ring then
						-- (keys look r4: 640 x 360's raid, the evolved fighter's card a row taller) the two lines exactly the
						-- text's height (capitals: the cap height leaves air inside the tag's frame)
						n2 = 2 * lvPx
						t2 = max(tile + 4 + L.CdH, h2 + 2 + n2)
					end
					if colTop + 2 * t2 + Hud.CellGap(m) <= ring then
						L.H, nameH2, two = h2, n2, t2
					end
				end
				if colTop + 2 * two + Hud.CellGap(m) <= ring then
					L.NameH = nameH2
					cellH = two
				else
					L.NameH = L.BuffH
					cellH = max(tile + 4 + L.CdH, L.H + 2 + L.BuffH)
				end
			end
		end
	end
	L.CellH = cellH
	Hud.helperLevel = L
	Hud.helperCellW = cellW
	-- (keys look r4: the card's 2 px edge and hard shadow lay 1.6 px on the helpers' Lv tags on every phone, 4 px on a PC's
	-- key caps) the helpers start that reach, their own 2 px frame and the air below the card's box
	local hy = cardH + Hud.TeamGap(m)
	local cellGap = Hud.CellGap(m)
	L.Gap = cellGap
	local strips = Hud.stripsAbove
	if compact and Hud.helpersRow and strips and tonumber(top) then
		-- (keys look r4: at 360 x 640 a run's third strip, under the card's foot, lay 0.8 px over helper 2's Lv tag) helpers
		-- side by side that reach under the strips start under the strips' hard shadow, their frames and the air
		if K.EDGE + 2 * cellW + cellGap + Hud.Air(m, 2 + K.INK_AIR_PX) > strips.Left then
			hy = max(hy, strips.Bottom + Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX) - top)
		end
	end
	Hud.helperHolder.Position = UDim2.fromOffset(0, hy)
	-- (P2 fix A r1) a short portrait phone under the boss strip: the two helpers side by side (Hud.Rebuild's Hud.helpersRow)
	local column = compact and Hud.helpersRow ~= true
	for i, H in ipairs(Hud.helpers) do
		local cell = H.Cell
		cell.Size = UDim2.fromOffset(cellW, cellH)
		cell.Position = column and UDim2.fromOffset(0, (i - 1) * (cellH + cellGap)) or UDim2.fromOffset((i - 1) * (cellW + cellGap), 0)
		Theme.SetRole(H.Buff, compact and "Label" or "Heading")
		H.Level.TextSize = lvPx
		H.Level:SetAttribute("BaseText", lvPx)
		H.Buff.TextSize = lvPx
		H.Buff:SetAttribute("BaseText", lvPx)
		H.Count.TextSize = floor(tile * 0.42)
		H.Count:SetAttribute("BaseText", H.Count.TextSize)
		H.Key.Visible = not m.Touch
		Hud.PlaceHelper(H)
	end
	local helpersH = column and (2 * cellH + cellGap) or cellH
	local helpersW = column and cellW or (2 * cellW + cellGap)
	Hud.helperHolder.Size = UDim2.fromOffset(helpersW, helpersH)
	return max(w, helpersW), hy + helpersH
end

-- (LOOK-ui2) a tag's width for its text at `px` (Theme's measure or 0.55 em a character, whichever is wider) and its padding
local function tagW(l, px, padding)
	local okM, size = pcall(Theme.MeasureLabel, l, nil, px)
	-- (capitals in the display face run past Theme's measure: "HALO" was cut to "HA...") the wider of Theme's measure and
	-- FredokaOne's rough advance: 0.72 em a capital, 0.58 any other letter or digit, 0.3 a space
	local est = 0
	for ch in tostring(l.Text):gmatch(".") do
		est = est + ((ch == " ") and 0.3 or (ch:match("%u") and 0.72 or 0.58))
	end
	local tw = max((okM and typeof(size) == "Vector2") and size.X or 0, est * px)
	return math.ceil(tw) + padding + 2
end

-- (fix6 look0 #3a: at 960 x 540, a small window with a keyboard, the '1' / '2' key caps, 30 x 24 on the 48 px tile, hid
-- the helper's cooldown count and 'KO') the count and KO keep clear of the key cap: where the cap shows and reaches the
-- centred text, they sit at the tile's foot (above its lip), at the size that leaves 2 px under the cap's gold edge, never
-- under the readability floor; elsewhere centred at their own sizes, as before
function Hud.HelperFace(H, L)
	local tile = tonumber(L and L.Tile) or 0
	local countPx = floor(tile * 0.42)
	local koPx = 22 -- (H.KO's size as made)
	local capped = false
	local s = countPx
	if H.Key and H.Key.Visible and tile > 0 then
		local kp, ks, dp = H.Key.Position, H.Key.Size, H.Disc.Position
		local edge = 2 -- (keyChip's gold edge, outside its box)
		local capR = kp.X.Offset + ks.X.Offset + edge - dp.X.Offset
		local capB = kp.Y.Offset + ks.Y.Offset + edge - dp.Y.Offset
		local big = max(countPx, koPx)
		capped = capB > (tile - big) / 2 and capR > (tile - big) / 2
		if capped then
			local fpx = math.ceil(Hud.FloorPx() / max(0.05, tonumber(L.F) or 1) - 1e-6)
			s = max(fpx, min(countPx, tile - 4 - (capB + 2)))
		end
	end
	for _, t in ipairs({ H.Count, H.KO }) do
		if t then
			local size = capped and s or ((t == H.KO) and koPx or countPx)
			t.TextSize = size
			t:SetAttribute("BaseText", size)
			t.TextYAlignment = capped and Enum.TextYAlignment.Bottom or Enum.TextYAlignment.Center
			local pad = t:FindFirstChild("CapPad")
			if capped and not pad then
				pad = make("UIPadding", { Name = "CapPad" }, t)
			end
			if pad then
				pad.PaddingBottom = UDim.new(0, capped and 4 or 0)
			end
		end
	end
end

-- (kit-b U9-6; LOOK-ui2: the Lv tag sat over the portrait's lower third, the buff's name floated on the arena) places a
-- helper cell's parts for its texts (Hud.LayoutFighter, and Hud.FillFighter once the texts are known): the square tile with
-- its four buff blocks under it, the navy Lv tag and the buff's stone tag (each as wide as its text, never over the pet),
-- SWAP. Wide: a centred column; a phone: the tags beside the tile (one line when both fit, else the buff's under the Lv)
-- (fix6b, look1 #4: at 720 x 405 the full raid cut helper 1's 'STONE SKIN' to 'STONE SK...' in its 88 px plate, 700 x 394
-- 'STONE S...' and 'TIDE MEN...': a landscape phone's Lv / name / Swap column there is too narrow for the name at the
-- floor size with the plate's 6 px sides) a capital name's width, the wider of the HUD's two faces (FredokaOne, Nunito
-- ExtraBold) a letter, em: tagW's flat 0.72 read 'I' as wide as 'O' (the buff's face has no Enum twin to measure with)
local CAP_EM = { A = 0.78, B = 0.72, C = 0.72, D = 0.79, E = 0.64, F = 0.64, G = 0.77, H = 0.81, I = 0.27, J = 0.55, K = 0.67,
	L = 0.59, M = 0.9, N = 0.79, O = 0.82, P = 0.69, Q = 0.83, R = 0.73, S = 0.66, T = 0.73, U = 0.77, V = 0.78, W = 1.18,
	X = 0.74, Y = 0.69, Z = 0.64 }
local function capNameNeed(text, px)
	local em = 0
	for ch in tostring(text or ""):gmatch(".") do
		em = em + (CAP_EM[ch] or ((ch == " ") and 0.3 or 0.58))
	end
	-- (its plate's 2 px sides and 2 to spare: Hud.PlaceHelper tightens the sides of a name that needs it)
	return math.ceil(em * px) + 2 * 2 + 2
end

-- where a shown helper's name does not fit its plate on one line even with tight sides, both cells take the short
-- phone's form (the Lv tag and SWAP's arrows on the top row, the name under them on two solid lines), as 640 x 360 and
-- 667 x 375 draw them; one form for both cells
local function namesTwoLine(L)
	if not (L.Compact and not L.Tall and not L.LvSwap) or L.H + 2 + 2 * L.Px + 4 > (L.CellH or 0) then
		return false
	end
	local room = L.CellW - (L.Tile + 8)
	for _, other in ipairs(Hud.helpers or {}) do
		local b = other.Buff
		if b and other.Cell and other.Cell.Visible and tostring(b.Text) ~= "" and capNameNeed(b.Text, L.Px) > room then
			return true
		end
	end
	return false
end

function Hud.PlaceHelper(H)
	local L = Hud.helperLevel
	if not L then
		return
	end
	local two = namesTwoLine(L)
	if (Hud.namesTwo == true) ~= two and not Hud.placingAll then
		-- (fix6b) the other cell takes the same form
		Hud.namesTwo = two
		Hud.placingAll = true
		for _, other in ipairs(Hud.helpers or {}) do
			if other ~= H then
				Hud.PlaceHelper(other)
				other.stateKey = nil
			end
		end
		Hud.placingAll = false
	end
	H.swapIcon = L.LvSwap == true or two -- (Pitch 2 item 1b, look review r1: SWAP's arrows alone, Hud.Update)
	local tile, cdH = L.Tile, L.CdH
	H.Level.AutomaticSize = Enum.AutomaticSize.None
	H.Level.AnchorPoint = Vector2.new(0, 0)
	H.Buff.AnchorPoint = Vector2.new(0, 0)
	for _, part in ipairs({ H.Level, H.Buff }) do
		local pad = part:FindFirstChildOfClass("UIPadding")
		if pad then
			pad.PaddingLeft = UDim.new(0, 6)
			pad.PaddingRight = UDim.new(0, 6)
		end
	end
	local lvW = tagW(H.Level, L.Px, 12)
	local buffW = tagW(H.Buff, L.Px, 12)
	H.Buff.TextWrapped = false
	H.Buff.TextTruncate = Enum.TextTruncate.AtEnd
	if not L.Compact then
		local x0 = floor((L.CellW - tile) / 2)
		H.Disc.Position = UDim2.fromOffset(x0, 0)
		H.Disc.Size = UDim2.fromOffset(tile, tile)
		H.Cd.Root.Position = UDim2.fromOffset(x0, tile + 4)
		H.Cd.Root.Size = UDim2.fromOffset(tile, cdH)
		local y = tile + 4 + cdH + 4
		H.Level.Position = UDim2.fromOffset(floor((L.CellW - lvW) / 2), y)
		H.Level.Size = UDim2.fromOffset(lvW, L.H)
		y = y + L.H + 4
		local bw = min(L.CellW, buffW)
		H.Buff.Position = UDim2.fromOffset(floor((L.CellW - bw) / 2), y)
		H.Buff.Size = UDim2.fromOffset(bw, L.BuffH)
		y = y + L.BuffH + 6
		H.Swap.Position = UDim2.fromOffset(floor((L.CellW - 104) / 2), y)
		H.Swap.Size = UDim2.fromOffset(104, 28)
		H.Key.Position = UDim2.fromOffset(x0 - 6, -4)
		Hud.HelperFace(H, L)
		Hud.PlaceSwapHit(H, L, 104, 28, nil)
		return
	end
	H.Disc.Position = UDim2.fromOffset(0, 0)
	H.Disc.Size = UDim2.fromOffset(tile, tile)
	H.Cd.Root.Position = UDim2.fromOffset(0, tile + 4)
	H.Cd.Root.Size = UDim2.fromOffset(tile, cdH)
	H.Key.Position = UDim2.fromOffset(-4, -2)
	Hud.HelperFace(H, L)
	local x = tile + 8
	local room = L.CellW - x
	if L.LvSwap or two then
		-- (Pitch 2 item 1b, look review r1) a short landscape phone (Hud.LayoutFighter): the Lv tag, then SWAP as its arrows
		-- alone to the cell's right edge, on the top row; the buff's name under them, on two lines where it is longer than
		-- the room and the cell has them (L.NameH; fix6b: a cell taking this form for a long name, two solid lines)
		local sw = min(room, max(K.SWAP_ICON_W, room - lvW - 4))
		local lw = max(10, room - sw - 4)
		H.Level.Position = UDim2.fromOffset(x, 0)
		H.Level.Size = UDim2.fromOffset(min(lvW, lw), L.H)
		H.Swap.Position = UDim2.fromOffset(L.CellW - sw, 0)
		H.Swap.Size = UDim2.fromOffset(sw, L.H)
		local bh = L.BuffH
		local nameH = L.LvSwap and L.NameH or (2 * L.Px + 4)
		if buffW > room and (nameH or 0) > L.BuffH then
			H.Buff.TextWrapped = true
			bh = nameH
		end
		H.Buff.Position = UDim2.fromOffset(x, L.H + 2)
		H.Buff.Size = UDim2.fromOffset(min(room, buffW), bh)
		-- (its 44 px pad stays inside the cell's right edge: CHEER / BACK stand right of it)
		Hud.PlaceSwapHit(H, L, sw, L.H, nil, true)
		return
	end
	H.Level.Position = UDim2.fromOffset(x, 0)
	H.Level.Size = UDim2.fromOffset(min(lvW, room), L.H)
	local by, bw, bh = 0, buffW, L.BuffH
	if lvW + 4 + buffW <= room then
		H.Buff.Position = UDim2.fromOffset(x + lvW + 4, 0)
	else
		by = L.H + (L.RowGap or 4)
		bw = min(room, buffW)
		if L.Tall and buffW > room then
			-- (a tall phone: "TIDE MEND" on two lines in the room beside the tile)
			H.Buff.TextWrapped = true
			bh = 2 * math.ceil(L.Px * 1.2) + 4
		elseif buffW > room and capNameNeed(H.Buff.Text, L.Px) <= room then
			-- (fix6b, look1 #4) a landscape phone's name a few px past its plate's 6 px sides: 2 px sides (the plate keeps the
			-- room's width; its centred word does not move)
			local pad = H.Buff:FindFirstChildOfClass("UIPadding")
			if pad then
				pad.PaddingLeft = UDim.new(0, 2)
				pad.PaddingRight = UDim.new(0, 2)
			end
		end
		H.Buff.Position = UDim2.fromOffset(x, by)
	end
	H.Buff.Size = UDim2.fromOffset(bw, bh)
	-- SWAP right under what it belongs to (the cell keeps its height: the room left goes under it, between the cells)
	if L.Tall then
		-- (P2 fix A r1) helpers side by side (Hud.helpersRow): both SWAPs on the cells' bottom line, level with each other
		local sy = Hud.helpersRow and (L.CellH - 30) or (max(tile + 4 + cdH, by + bh) + 4)
		H.Swap.Position = UDim2.fromOffset(0, sy)
		H.Swap.Size = UDim2.fromOffset(L.CellW, 30)
		Hud.PlaceSwapHit(H, L, L.CellW, 30, Hud.helpersRow and 4 or nil)
	else
		H.Swap.Position = UDim2.fromOffset(x, by + bh + (L.RowGap or 4))
		H.Swap.Size = UDim2.fromOffset(room, L.SwapH or 30)
		-- (a landscape phone: the second helper's SWAP sits just above the thumbstick's zone: its pad reaches up, over the
		-- tags beside the tile, not down)
		Hud.PlaceSwapHit(H, L, room, L.SwapH or 30, 0)
	end
end

-- (P2 fix A look review r1, major 6) SWAP's clear hit pad on a touch screen: 44 screen px each way over the w x h block,
-- centred on it, or reaching at most `below` design px under it (helpers side by side: the enemy list starts 8 px under
-- the cells) and the rest above it; right: the pad's right edge on the block's (the block ends at the cell's right edge)
function Hud.PlaceSwapHit(H, L, w, h, below, right)
	local pad = H.SwapHit
	if not pad then
		return
	end
	local hit = math.ceil(44 / max(0.05, L.F or 1))
	pad.Visible = L.Touch == true and (w < hit or h < hit)
	if not pad.Visible then
		return
	end
	local pw, ph = max(w, hit), max(h, hit)
	local under = floor((ph - h) / 2)
	if below then
		under = min(under, below)
	end
	-- (the pad is the block's sibling in the cell, placed from the block's corner)
	local at = H.Swap.Position
	local px0 = at.X.Offset + (right and (w - pw) or floor((w - pw) / 2))
	local py0 = at.Y.Offset + h + under - ph
	-- (keys look r3: at 640 x 360 / 667 x 375 helper 1's pad reached 6 px over the fighter card, helper 2's 8 px over helper
	-- 1's buff plate; at 390 x 844 helper 1's 5 px over helper 2) the pad stays inside its own cell, which is 44 screen px
	-- tall or more on every phone layout: it reaches over the cell's own tags (no buttons) instead
	local cw, ch = tonumber(L.CellW) or 0, tonumber(L.CellH) or 0
	if ch >= ph then
		py0 = clamp(py0, 0, ch - ph)
	end
	if cw >= pw then
		px0 = clamp(px0, 0, cw - pw)
	end
	pad.AnchorPoint = Vector2.new(0, 0)
	pad.Position = UDim2.fromOffset(px0, py0)
	pad.Size = UDim2.fromOffset(pw, ph)
end

-- (LOOK-ui2) the buff's tag again for a new name (a swap brings another helper)
function Hud.FitBuff(H)
	Hud.PlaceHelper(H)
end

-- (kit-b U9-6) the Lv tag again for a new level
function Hud.FitLevel(H)
	Hud.PlaceHelper(H)
end

-- (LOOK-ui2) the HP row's loss trail: the blocks the last hit took (Hud.hpTrail From + 1 .. To) red with the red lip until its
-- time is up, then the plain row (lit grass, the rest stone); attributes Lit / Trail on the Hp frame
function Hud.PaintHpTrail(now)
	local F = Hud.F
	if not (F and F.HpBar) then
		return
	end
	local row = F.HpBar.Root
	local t = Hud.hpTrail
	SignKit.FillBlocks(row, max(0, F.HpBar.lit))
	if t then
		for i = t.From + 1, t.To do
			local b = row:FindFirstChild("Block" .. i)
			local face = b and b:FindFirstChild("Face")
			if face then
				face.BackgroundColor3 = KB.Loss
				local lip = face:FindFirstChild("Lip")
				if lip then
					lip.BackgroundColor3 = SIGN.RedLip
				end
			end
		end
	end
	F.Hp:SetAttribute("Lit", max(0, F.HpBar.lit))
	F.Hp:SetAttribute("Trail", t and (t.To - t.From) or 0)
end

-- the fighter card's static texts (name, level, element, stars) and the helper cells' pets (on Start / Swap)
function Hud.FillFighter(B)
	local F = Hud.F
	local f = B.fighterId and B.units[B.fighterId]
	if f then
		setText(F.Name, f.name)
		setText(F.Level, "Lv " .. tostring(floor(f.level)))
		-- kit B: no outline on the badge; its small glyph reads on the face (Theme.ReadableFace)
		F.Element.BackgroundColor3, F.ElementGlyph.TextColor3 = Theme.ReadableFace(elementColor(f.element), 4.5)
		PixelIcon.Set(F.ElementGlyph, ELEMENT_ICON[f.element]) -- (kit-b U7b)
		local evo = clamp(f.evo or 0, 0, 2)
		setText(F.Stars, "")
		PixelIcon.Mark(F.Stars, evo > 0 and ICON.Star or nil, { Count = evo, Of = evo })
		if Hud.fighterCard.SetColor then
			pcall(Hud.fighterCard.SetColor, elementColor(f.element)) -- (kit-b U9-6) the card's lip in the fighter's element
		end
	end
	local bench = Hud.Bench(B)
	for i, H in ipairs(Hud.helpers) do
		local u = bench[i]
		H.unit = u
		H.Cell.Visible = u ~= nil
		if u then
			H.slot = u.slot
			setText(H.Level, "Lv " .. tostring(floor(u.level)))
			Hud.FitLevel(H)
			local buff = type(u.info.buff) == "table" and u.info.buff or nil
			H.buffName = buff and string.upper(tostring(buff.Name or buff.Kind or "BUFF")) or "BUFF"
			setText(H.Buff, H.buffName)
			H.Lip.BackgroundColor3 = elementColor(u.element) -- (LOOK-ui2) the tile's lip in the helper's element
			Hud.FitBuff(H)
			Hud.Portrait(H, u)
		end
		H.stateKey = nil
	end
end

-- my two helpers (benched units, by slot), as the portraits show them
function Hud.Bench(B)
	local out = {}
	for slot = 1, 4 do
		local u = B.mine[slot]
		if u and u.id ~= B.fighterId then
			out[#out + 1] = u
		end
	end
	return out
end

-- the action captions: the attacks' names (the form's at the pet's stage), TARGET + its flash (NEXT / AUTO / ONE ENEMY)
function Hud.CaptionTexts(B)
	local f = B and B.fighterId and B.units[B.fighterId]
	local ea = f and type(f.info.elementAttack) == "table" and f.info.elementAttack or nil
	local sp = f and type(f.info.special) == "table" and f.info.special or nil
	return {
		Target = St.targetFlash or "TARGET",
		Element = ea and string.upper(tostring(ea.Name)) or "ELEMENT",
		Special = sp and string.upper(tostring(sp.Name)) or "SPECIAL",
		Dash = "DASH",
	}
end

function Hud.Captions(B)
	local f = B.fighterId and B.units[B.fighterId]
	local caps = Hud.CaptionTexts(B)
	local T = Hud.buttons.Target
	if T and Hud.m and Hud.m.Touch then
		-- (a phone: the flash takes the whole face, "ONE ENEMY" is two lines)
		setVisible(T.Glyph, St.targetFlash == nil)
	end
	for kind, A in pairs(Hud.buttons) do
		-- (Pitch 2 item 1b) the three keys' MOVE: the element's name on a stone face with the meter rising; a full meter turns it
		-- gold with the special's name and star (a hold fires it, the HOLD tag says so)
		local full = A.three and A.full == true
		local want = (full and caps.Special) or caps[kind] or kind
		-- (keys look r5 c05) a PC tag showing its name's last words (Hud.PlaceCaptionUnder, A.capRoom) keeps them while the
		-- name stays the same
		local pcTag = Hud.m and not Hud.m.Touch and A.capShown ~= nil and A.capText == want
		setText(A.Caption, pcTag and A.capShown or want)
		if Hud.m and Hud.m.Touch and (kind ~= "Dash" or Hud.ThreeKeys()) and A.Button.Visible then
			-- (kit-b U9-6) the name's tag follows its text (a swap changes the attack's name)
			Hud.PlaceFaceName(A, A.Button.Size.X.Offset, kind == "Target" and St.targetFlash ~= nil)
		elseif Hud.m and not Hud.m.Touch and A.Button.Visible and A.capText ~= want then
			-- (keys lane) a PC key's tag under it follows its text too
			Hud.PlaceCaptionUnder(A, A.Button.Size.X.Offset, Hud.m)
		end
		if kind == "Element" and f then
			A.glyphName = full and ICON.Special or (ELEMENT_ICON[f.element] or ICON.Special)
			PixelIcon.Set(A.Glyph, A.glyphName, A.iconPx)
			if A.three then
				Hud.PaintFace(A, full and SIGN.Gold or KB.Face)
			else
				Hud.PaintFace(A, elementColor(f.element))
			end
		end
	end
	setVisible(Hud.buttons.Element and Hud.buttons.Element.HoldTag, Hud.buttons.Element and Hud.buttons.Element.three and Hud.buttons.Element.full == true)
end

-- (Pitch 2 item 1b) the HOLD tag on MOVE's top edge, centred, at the phone floor (the mock's teaching ribbon)
function Hud.PlaceHoldTag(m)
	local A = Hud.buttons and Hud.buttons.Element
	local t = A and A.HoldTag
	if not t then
		return
	end
	local w, h, px = Hud.HoldTagSize(m)
	t.TextSize = px
	t:SetAttribute("BaseText", px)
	t.Size = UDim2.fromOffset(min(w, A.Button.Size.X.Offset - 8), h)
	-- (look review r0: 6 px over the face and the rest above, it hung under DASH's name and read as DASH's) pinned across the
	-- edge, half of it over the face, as the mock pins it (Hud.PlaceBlockFace keeps the glyph under that half)
	t.AnchorPoint = Vector2.new(0.5, 1)
	t.Position = UDim2.new(0.5, 0, 0, Hud.HoldTagIn(m))
	setVisible(t, A.three == true and A.full == true)
end

-- the HOLD tag's size for the screen (design px): w, h, its text size (the phone floor)
function Hud.HoldTagSize(m)
	m = m or Hud.m
	local px = max(K.CAPTION_TEXT, math.ceil(Hud.FloorPx() / max(0.05, m and m.F or 1) - 1e-6))
	return math.ceil(textWidth("HOLD", px)) + 14, math.ceil(px * 1.2) + 4 + 3, px
end

-- how far (design px) the HOLD tag reaches over MOVE's face: half its height
function Hud.HoldTagIn(m)
	local _, h = Hud.HoldTagSize(m)
	return floor(h / 2)
end

-- the top of a tall phone's centre band in our design px (the gui area starts under the Roblox top bar: the band is 30% of
-- the SCREEN's height down, so the inset comes off; kit-b U9-6: it was 30% of the gui area, 25 px too low at 390x844, and the
-- top card + boss bar reached into the band) less a 4 px margin
function Hud.BandTop(m)
	return (m.VY * 0.3 - m.Inset) / max(0.05, m.F) - 4
end

-- the top card: the mode line + timer (+ the boss bar in raids / boss rooms, the ring pills); returns nothing
function Hud.LayoutTop(B, m, teamW, listH, rightY, show)
	Hud.topArgs = { B, m, teamW, listH, rightY, show }
	local top = Hud.top
	local spectator = not B.Fighter
	top.Visible = show or spectator
	if not top.Visible then
		Hud.leaveSlot = nil
		return
	end
	local bossUnit = Hud.BossUnit(B)
	if bossUnit and bossUnit.name then
		Hud.lastBoss = bossUnit.name -- (the result card's "<boss> is down" after the boss is gone)
	end
	local compact = m.Compact
	-- (Pitch 2 item 06 A) one card: a boss's is the pitch's 640 (500 on a phone), the mode line's keeps its width
	local w
	if bossUnit then
		w = compact and K.TOP_W_BOSS_COMPACT or K.TOP_W_BOSS
	else
		w = compact and K.TOP_W_COMPACT or K.TOP_W
		if not compact and Leave.Allowed(B) and not B.ended then
			w = w + K.LEAVE_W_CARD + 10 -- (a wide screen: LEAVE's room on top, the mode line keeps its whole width)
		end
	end
	local x, y, anchor = m.W / 2, K.EDGE, 0.5
	local underList, leftTop = false, false
	local curBottom, curLeft, curRight = Hud.CurrencyTop(m)
	local band = Hud.bandOn == true and Hud.BandMode(B, m)
	if band then
		-- (P2 fix A, item 06 A) a portrait phone's boss strip: across the top, the pitch's 500 where it fits, else the screen
		-- less its edges (Hud.Rebuild put the HUD's strips, the fighter card and the enemy list under it); (keys lane) a
		-- duel's mode line spans it too, as the boss strips do
		w = bossUnit and min(w, m.W - 2 * K.EDGE) or (m.W - 2 * K.EDGE)
	elseif m.Compact then
		-- between the fighter card and the enemy list when there is room, else under the enemy list (right). (keys look r4:
		-- 12 design px off the fighter card left 1.9 px between its hard shadow and the card's edge at 640 x 360) the fighter
		-- card's edge and shadow, this card's 2 px edge and K.INK_AIR_PX of air
		local side = max(12, Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX))
		local teamR = teamW
		if m.Landscape and Hud.ThreeKeys(m) and Hud.cheer and (CheerUp.Allowed(B) or Retreat.Allowed(B)) then
			-- (keys look r4: at 740 x 360 CHEER, beside the helpers, ended 0.4 px past the fighter card's shadow, its 2 px edge
			-- 3.9 px off this card's) the team orders beside the helpers: their edge, this card's and the air past them too
			local spots, kw = CheerUp.TeamSpots(m)
			for _, sp in ipairs(spots or {}) do
				teamR = max(teamR, sp[1] + kw / 2 + Hud.Air(m, 2 + 2 + K.INK_AIR_PX) - side - K.EDGE)
			end
		end
		local free = m.W - (K.EDGE + teamR + side) - (K.ROW_W_COMPACT + K.EDGE + 12)
		local dash = m.Landscape and Hud.ThreeKeys(m) and Hud.ClusterLayout(m).Dash
		if dash then
			-- (Pitch 2 item 1b, look review r0: at 667 x 375 DASH's face lay 8 px over the card's bottom-right corner) a wide
			-- phone's card also ends 8 px left of DASH, the right thumb's upper key (its spot comes from the jump button alone);
			-- (keys look r4: its shadow then stood 2.7 px off DASH's edge) its edge and shadow and K.INK_AIR_PX of air
			local dashX0 = m.W + dash[1] - dash[3] / 2 - K.KEY_EDGE
			free = min(free, dashX0 - max(8 / max(0.05, m.F), Hud.Air(m, K.SHADOW_PX + K.INK_AIR_PX)) - (K.EDGE + teamR + side))
		end
		-- (look review r2: at 640 x 360 that gap is 274, under TOP_W_COMPACT, so every mode's card went into the right column
		-- below, the enemy list under it: both lay on DASH and RUN, RUN drawn under them) the three keys' wide phone keeps its
		-- right column for the list and the keys: the card takes the gap down to TOP_W_GAP_MIN (its pills wrap, the boss's name
		-- keeps its room: the timer's size below)
		local least = dash and K.TOP_W_GAP_MIN or K.TOP_W_COMPACT
		if m.Landscape and free < w and free >= least then
			w = floor(free) -- (a landscape phone: the card takes the gap; its pills wrap, LEAVE is inside it)
		end
		if free >= w then
			x = K.EDGE + teamR + side + free / 2
		elseif spectator then
			w = min(w, m.W - 2 * K.EDGE)
		else
			-- a tall phone: under the enemy list at the right edge, clear of the helper column on the left
			w = min(w, m.W - K.EDGE - K.HELPER_W_COMPACT - 24)
			x, anchor = m.W - K.EDGE, 1
			y = rightY + listH + 10
			underList = listH > 0
			local guess = 57 + (bossUnit and 110 or 0) + ((B.Mode == "Dungeon" and not bossUnit) and 34 or 0) + ((B.Mode == "Ring") and 30 or 0)
			-- (Pitch 2 item 1b, look review r1: at 360 x 640 a raid's card in its tall column under the fighter card pushed the
			-- helper portraits onto Roblox's stick and their CHEER / BACK row into the right thumb's keys, BACK 18 px over DASH)
			-- on the three keys' layout the fighter's column keeps the team, as the mock: the card, the helpers and the team
			-- orders' row under them. Where the top card's tall column would push the helpers past the room above that row and
			-- the stick (Hud.StackTop), the card stays here, under the enemy list, right of the helpers and their row
			local keepTeam = false
			if underList and not m.Landscape and Hud.ThreeKeys(m) and Hud.team.Visible and Hud.fighterCard and (CheerUp.Allowed(B) or Retreat.Allowed(B)) then
				local column = Hud.fighterCard.Root.Size.Y.Offset + 8 + guess + 8 + Hud.helperHolder.Size.Y.Offset
				keepTeam = Hud.team.Position.Y.Offset + column > Hud.StackTop(B, m)
			end
			if keepTeam then
				local row = (2 * K.TEAM_KEY_W_PX + K.TEAM_KEY_GAP_PX) / max(0.05, m.F)
				w = min(w, m.W - K.EDGE - max(Hud.helperHolder.Size.X.Offset, row) - 24)
				underList = false -- (never swapped above the list: the fighter card, wider than the helpers, lies there)
			elseif underList and not m.Landscape and Hud.team.Visible and Hud.fighterCard and y + guess > Hud.BandTop(m) then
				-- (the right column starts low - currency pills up there - and would reach the centre band: the top
				-- card goes under the fighter card instead, the helper column moves down under it)
				leftTop = true
				w = min(w, m.W - K.EDGE - K.ROW_W_COMPACT - 8 - K.EDGE)
				x, anchor = Hud.team.Position.X.Offset, 0
				y = Hud.team.Position.Y.Offset + Hud.fighterCard.Root.Size.Y.Offset + 8
				underList = false
			end
			if listH <= 0 and Hud.team.Visible and Hud.fighterCard then
				-- (between two ring rounds the enemy list is gone: stay under the fighter card, beside the helpers)
				y = max(y, Hud.team.Position.Y.Offset + Hud.fighterCard.Root.Size.Y.Offset + 8)
			end
		end
	elseif Hud.team.Visible and teamW > 0 then
		-- (fix6 look0 #2: at 1024 x 768 the PC's card, centred, lay 113.6 px over the fighter card in every battle mode - its
		-- Lv tag cut to 'L', its HP and hearts hidden - its shadow on the enemy rows and 1.6 px from helper 2's cap) a wide
		-- screen's card stays in the gap between the fighter's block and the enemy list's column: the fighter card's edge and
		-- shadow, this card's edge and K.INK_AIR_PX of air on the left; on the right the list's target bracket (4 design px
		-- and its 2 px stroke out of the row), this card's edge and shadow and the air. Centred on the screen where it fits
		-- there (every PC size until now), else centred in the gap at the gap's width (never under TOP_W_GAP_MIN)
		local gapL = Hud.team.Position.X.Offset + teamW + max(12, Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX))
		local gapR = m.W - K.EDGE
		if Hud.enemies.Visible and not Hud.listX then
			local listW = Hud.enemies.Size.X.Offset > 0 and Hud.enemies.Size.X.Offset or K.ROW_W
			gapR = m.W - K.EDGE - listW - (4 + Hud.Air(m, 2)) - Hud.Air(m, 2 + K.SHADOW_PX + K.INK_AIR_PX)
		end
		local free = gapR - gapL
		if (x - w / 2 < gapL or x + w / 2 > gapR) and free >= K.TOP_W_GAP_MIN then
			-- (a boss card narrowed under the PC's 640 keeps the PC frame's head slot; its pills wrap to a second row where the
			-- four do not fit beside it, as the flow does on every card)
			w = min(w, floor(free))
			x = gapL + free / 2
		end
	end
	if spectator and compact and not band then
		-- (held calls I16) a phone spectator's card right of the menu tiles and left of the HUD's strips in the top band (the
		-- 640 x 360 card two rows, 84 px: it would lie on Pets / Index), centred in that room, as wide as its cells need
		local air = max(12, Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX))
		local left, right = K.EDGE, m.W - K.EDGE
		local menuR = Hud.MenuRight(m)
		if menuR > 0 then
			left = max(left, menuR + air)
		end
		if curBottom > 0 and curLeft > left then
			right = min(right, curLeft - air)
		end
		-- (review C) and left of the Gifts button where it stands in the top band, left of the strips (a whole wallet at
		-- 640 x 360 and 667 x 375: the card lay 15.8 / 2 px on it)
		local gift = Hud.GiftBox(m)
		if gift and gift.Top < m.H * 0.5 and gift.Right > left and gift.Left > left then
			-- (hc-hud3) with room for Nimbus' lone tile between them (owner decision 38 A: the card's 6 px shadow, the tile's
			-- 45 px, 10 and 8 px of air, TutorialController's Cover.watchSpots)
			right = min(right, gift.Left - max(air, 69 / max(0.05, m.F)))
		end
		-- (Fable gate round 1, I16 note 3: at 844 x 390 "Bamboo Panda" read "Panda" with free room beside the card, its cell
		-- 0.5 design px short) a duel's card as wide as its cells need for each side's longest name, up to the room
		w = min(bossUnit and K.TOP_W_BOSS_COMPACT or max(K.TOP_W_SPECTATE, Hud.WatchNeedW(B, m)), right - left)
		x, anchor, y = left + (right - left) / 2, 0.5, K.EDGE
	end
	-- (pitch4 raidfold, owner decisions 24 / 38 A: replaces Fable gate round 1's "the card goes under the tutorial's quest
	-- strip") a phone spectator's card keeps its top-band place at every size; the tutorial's folded strip yields to it as to
	-- a docked window (TutorialController's Cover.watchCard reads this attribute): Nimbus' lone tile beside it
	top:SetAttribute("WatchDock", (spectator and compact and not band) or nil)
	w = floor(w)
	-- (a landscape phone's currency pills in the top band: stay under them where they overlap)
	if not band and curBottom > 0 and anchor == 0.5 and curRight > x - w / 2 and curLeft < x + w / 2 then
		y = max(y, curBottom + 4)
	end
	top.AnchorPoint = Vector2.new(anchor, 0)
	top.Position = UDim2.fromOffset(x, y)
	local _, modeColor = Hud.ModeText(B)
	Hud.modeColor = modeColor
	Hud.compactTop = compact
	local P, rowH = K.TOP_PAD, K.TOP_ROW_H
	local x0, x1 = P, w - P
	local fpx = math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6) -- the readability floor in design px
	local function px(n)
		return max(n, fpx)
	end
	-- (held calls I16) a spectator's WATCHING tag starts row 1: the row's own words start after it
	local cardX0 = x0
	local watchW = Hud.LayoutWatch(B, x0, P, rowH, px)
	if watchW > 0 then
		x0 = x0 + watchW + 10
	end
	-- row 1, right: LEAVE's room (Leave.Place lays Root.LeaveButton over it), then the clock and the timer
	local leaveOn = Leave.Allowed(B) and not B.ended
	local leaveW = leaveOn and (compact and K.LEAVE_W_CARD_COMPACT or K.LEAVE_W_CARD) or 0
	Hud.leaveSlot = leaveOn and { w - P - leaveW, P, leaveW, rowH } or nil
	-- (a narrow card under 300, a tall phone's: tighter gaps, the mode line keeps the room its shortest form needs)
	local gapL, gapT = (w < 300) and 6 or 10, (w < 300) and 4 or 8
	-- (keys look r5 c07: at 640 x 360 the timer's text ended 2.8 px from Leave's 2 px frame) Leave's frame and
	-- K.INK_AIR_PX of air at least
	gapL = max(gapL, Hud.Air(m, 2 + K.INK_AIR_PX))
	local right = x1 - (leaveOn and (leaveW + gapL) or 0)
	local hasTimer = B.TimeLimit > 0
	local timerPx = px(compact and 22 or 24)
	-- (as wide as the longest time this fight shows: the clock sits right before it, as the pitch's "clock 4:57")
	local function timerWidth(tpx)
		return hasTimer and math.ceil(max(4, #fmtTime(B.TimeLimit)) * tpx * 0.56) + 4 or 0
	end
	local timerW = timerWidth(timerPx)
	-- a raid's row 1: the boss's whole name at its floor size (nameNeed) and its tier beside it (tierNeed: the gap and the
	-- tier's width, as the row lays them out below)
	local raidName, raidTier, nameNeed, tierNeed, tierTextW = nil, "", 0, 0, 0
	if bossUnit and B.Mode == "Raid" then
		raidName = tostring(bossUnit.name or "?")
		local npx = px(18)
		local okN, mN = pcall(Theme.Measure, raidName, "Heading", npx)
		nameNeed = math.ceil(max((okN and typeof(mN) == "Vector2") and mN.X or 0, #raidName * npx * 0.56) * 1.04)
		raidTier = (B.Raid and B.Raid.Tier) and tostring(B.Raid.Tier) or ""
		-- (keys look r3: at 390 x 844 the clock gave way to the tier beside the name; the mock-up keeps both, and the 0.6 em
		-- guess made "Starter" 20 px wider than it is) the tier's real width (Theme.Measure, 4 % over)
		local okT, mT = pcall(Theme.Measure, raidTier, "Heading", px(18))
		tierTextW = (okT and typeof(mT) == "Vector2" and mT.X > 0) and math.ceil(mT.X * 1.04) or math.ceil(#raidTier * px(18) * 0.6)
		tierNeed = (raidTier ~= "") and (8 + tierTextW + 4) or 0
	end
	local timerLow = false
	if Hud.timerPill then
		-- (fix6 look0 #1) the RAID pill back to its word (it carries the time only while row 1 has no room for the timer)
		Hud.timerPill = false
		setText(Hud.raidPill, "RAID")
		paintPill(Hud.raidPill, SIGN.Wood)
	end
	if hasTimer and raidName then
		-- (Pitch 2 item 1b, look review r2: the 640 x 360 card in the gap, 274 wide, cut "Storm Ti..." by 1 px beside a 22 px
		-- timer) a narrow raid card's timer takes the floor size where that keeps the boss's whole name on row 1; (keys lane,
		-- look fixA r1: 390 x 844 sent the tier "Starter" to a pill of its own) first where it keeps the name AND its tier there
		local function nameRoom(tw)
			return right - tw - gapT - x0 - 4
		end
		local fitted = false
		for _, need in ipairs({ nameNeed + tierNeed, nameNeed }) do
			if nameRoom(timerW) >= need then
				fitted = true
				break
			end
			if nameRoom(timerWidth(px(18))) >= need then
				timerPx = px(18)
				timerW = timerWidth(timerPx)
				fitted = true
				break
			end
		end
		if not fitted then
			-- (fix6, keys look pol1 #1: 46fe5ef's 2 design px more before Leave left 640 x 360's whole 'Storm Titan' short
			-- even beside the floor-size timer, and the loop fell through with the 22 px timer: 'Storm T...') the floor-size
			-- timer anyway, its box as wide as its widest time really is (the Display face's "8:88", 4 % over; the 0.56 em
			-- guess ran ~8 px wide), never wider than the guess; the timer stays right-aligned at `right`, Leave's air kept
			timerPx = px(18)
			local guess = timerWidth(timerPx)
			local okW, mW = pcall(Theme.Measure, (fmtTime(B.TimeLimit):gsub("%d", "8")), "Display", timerPx)
			local real = (okW and typeof(mW) == "Vector2" and mW.X > 0) and (math.ceil(mW.X * 1.04) + 4) or guess
			timerW = math.min(guess, real)
		end
		-- (fix6 look0 #1: K1 read Storm Titan alone; 'Shadow Hydra' still missed 640 x 360's row by ~10 design px beside the
		-- floor-size timer at its real width, and Hud.FitLine wrote 'Shadow H...') where the boss's whole name has no room
		-- beside the timer even so, the timer leaves row 1 for the right end of the pill rows under the boss's track (as the
		-- tier leaves for a pill where it has no room); row 1 keeps the name and Leave
		timerLow = nameRoom(timerW) < nameNeed
	end
	Hud.timer.Visible = hasTimer
	Hud.timer.TextSize = timerPx
	Hud.timer:SetAttribute("BaseText", timerPx)
	Hud.timer.Position = UDim2.fromOffset(right - timerW, P)
	Hud.timer.Size = UDim2.fromOffset(timerW, rowH)
	-- (a narrow card, a tall phone's right column: the clock icon gives its room to the name; the time reads without it.
	-- Look review round 1: it stays where the boss's whole name still fits beside it at the name's floor size)
	local showClock = hasTimer and w >= 400
	if hasTimer and not raidName and not showClock then
		-- (keys look r3: the clock came and went with the card's width alone: none on 640 x 360's duel card or 667 x 375's
		-- and 844 x 390's, with 70 px free there) a narrow card's clock wherever the mode line's whole text still fits beside
		-- it at the size it is drawn (Hud.SetFit keeps the whole line first: the clock never costs it words)
		-- (kit-b backlog 9: at 844 x 390 the ring's 'Round 8 - Best 12' has no room even without the clock, so the card drew
		-- 'Round 8' and still lost its clock) the form of the line the card draws without the clock (the whole line, else
		-- Hud.ModeText's short forms) must fit beside it: the clock still never costs the line words
		local text, _, shorts = Hud.ModeText(B)
		local forms = { tostring(text or "") }
		for _, t in ipairs(shorts or {}) do
			forms[#forms + 1] = tostring(t)
		end
		local without = right - timerW - gapT - x0
		local formNeed = nil
		for i, form in ipairs(forms) do
			local okM, mM = pcall(Theme.Measure, form, "Heading", px(20))
			local need = (okM and typeof(mM) == "Vector2" and mM.X > 0) and (mM.X * 1.04 + 4) or textWidth(form, px(20))
			if need <= without or i == #forms then
				showClock = right - timerW - 4 - 18 - 8 - x0 >= need
				formNeed = need
				break
			end
		end
		if not showClock and formNeed and watchW > 0 then
			-- (held calls Fable gate round 1, I16: the approved spectator card draws the clock at 640 x 360; the duel's had none
			-- there with about 30 px free between the names and the time, the timer's box sized at 0.56 em a digit) a spectator's
			-- timer as wide as its widest time really is (the Display face's "8:88", 4 % over, as a raid card's), the clock
			-- before it where the line's form still fits beside it
			local okW, mW = pcall(Theme.Measure, (fmtTime(B.TimeLimit):gsub("%d", "8")), "Display", timerPx)
			local real = (okW and typeof(mW) == "Vector2" and mW.X > 0) and (math.ceil(mW.X * 1.04) + 4) or timerW
			if real < timerW and right - real - 4 - 18 - 8 - x0 >= formNeed then
				timerW = real
				showClock = true
				Hud.timer.Position = UDim2.fromOffset(right - timerW, P)
				Hud.timer.Size = UDim2.fromOffset(timerW, rowH)
			end
		end
	end
	-- (P2 fix A: a portrait phone's 463 px strip cut a 20-character name beside the clock) any raid card: the clock only
	-- where the boss's whole name fits beside it at the name's floor size, after the RAID tag where the tag shows
	if hasTimer and raidName then
		local function clockFits(tw)
			local withClock = right - tw - 4 - 18 - 8
			-- (held calls I16: a spectator's WATCHING tag stands where the RAID tag would, x0 already past it; at 667 x 375
			-- the room weighed for a tag not drawn cost the watched raid its clock)
			local tagW = (watchW > 0) and -10 or (math.ceil(4 * px(18) * 0.62) + 18) -- (the RAID tag's width below)
			local tagRoom = (watchW <= 0 and withClock - x0 - tagW - 10 >= 110) and (tagW + 10) or 0
			-- (keys lane, look fixA r1) the clock gives its room to the tier too: shown only where the whole name and, where the
			-- row holds it without the clock, the tier beside it still fit
			local without = right - tw - gapT
			local tagRoom0 = (watchW <= 0 and without - x0 - tagW - 10 >= 110) and (tagW + 10) or 0
			-- (held calls I16: a watched raid's card keeps its clock as 640 x 360's does, the tier a pill under it: the WATCHING
			-- tag takes the RAID tag's room and more)
			local tierFits = watchW <= 0 and raidTier ~= "" and without - x0 - tagRoom0 - 4 >= nameNeed + tierNeed
			return withClock - x0 - tagRoom - 4 >= nameNeed + (tierFits and tierNeed or 0)
		end
		showClock = (not timerLow) and clockFits(timerW)
		if not showClock and not timerLow and timerPx > px(18) and clockFits(timerWidth(px(18))) then
			-- (keys look r4: the card 6 design px narrower for the air beside it lost 667 x 375's clock) the timer at the floor
			-- size keeps the clock, the whole name and its tier
			timerPx = px(18)
			timerW = timerWidth(timerPx)
			showClock = true
			Hud.timer.TextSize = timerPx
			Hud.timer:SetAttribute("BaseText", timerPx)
			Hud.timer.Position = UDim2.fromOffset(right - timerW, P)
			Hud.timer.Size = UDim2.fromOffset(timerW, rowH)
		end
	end
	Hud.clock.Visible = showClock
	Hud.clock.Position = UDim2.fromOffset(right - timerW - 4 - 18, P + (rowH - 18) / 2)
	local leftEnd = showClock and (right - timerW - 4 - 18 - 8) or ((hasTimer and not timerLow) and (right - timerW - gapT) or right)
	-- row 1, left: a raid's RAID tag, the boss's name and its tier (as a pill where it has no room); else the mode line
	local raidBoss = B.Mode == "Raid" and bossUnit ~= nil
	local tierPill = nil
	Hud.boss.Visible = bossUnit ~= nil
	Hud.boss.Position = UDim2.fromOffset(0, 0)
	if raidBoss then
		Hud.mode.Visible = false
		local tagPx = px(18)
		local tagW = math.ceil(4 * tagPx * 0.62) + 18
		local showTag = watchW <= 0 and leftEnd - x0 - tagW - 10 >= 110 -- (a spectator's WATCHING tag stands there)
		Hud.modeTag.Visible = showTag
		Hud.raidPill.Visible = not showTag
		local lx = x0
		if showTag then
			Hud.modeTag.Text = "RAID"
			Hud.modeTag.TextSize = tagPx
			Hud.modeTag:SetAttribute("BaseText", tagPx)
			Hud.modeTag.Position = UDim2.fromOffset(x0, P)
			Hud.modeTag.Size = UDim2.fromOffset(tagW, rowH)
			lx = x0 + tagW + 10
		end
		Hud.bossName.Visible = true
		-- (keys lane, look fixA r1) the name keeps the tier's room beside it where both fit at the name's floor size
		local tierRoom = (raidTier ~= "" and leftEnd - lx - 4 >= nameNeed + tierNeed) and tierNeed or 0
		local nameW = Hud.FitLine(Hud.bossName, tostring(bossUnit.name or "?"), px(compact and 22 or 24), px(18), leftEnd - lx - 4 - tierRoom)
		Hud.bossName.Position = UDim2.fromOffset(lx, P)
		Hud.bossName.Size = UDim2.fromOffset(nameW + 4, rowH)
		local tier = (B.Raid and B.Raid.Tier) and tostring(B.Raid.Tier) or ""
		local tierPx = px(18)
		local tierW = ((tier == raidTier and tierTextW > 0) and tierTextW or math.ceil(#tier * tierPx * 0.6)) + 4
		local tx = lx + nameW + 4 + 8
		local inRow = tier ~= "" and tx + tierW <= leftEnd
		Hud.bossTier.Visible = inRow
		if inRow then
			setText(Hud.bossTier, tier)
			Hud.bossTier.TextSize = tierPx
			Hud.bossTier:SetAttribute("BaseText", tierPx)
			Hud.bossTier.Position = UDim2.fromOffset(tx, P + 2)
			Hud.bossTier.Size = UDim2.fromOffset(tierW, rowH)
		elseif tier ~= "" then
			tierPill = tier
		end
		if hasTimer and not timerLow then
			-- (fix6b, look1 minor 2 / keys pol1: 1024 x 768's narrowed full-raid card drew Shadow Hydra's timer at 19.2 px beside
			-- a 14.4 px name and lost its clock; 640 / 667 / 800 drew 17.6 px timers beside 14.4 px names) the timer never
			-- larger than the boss name as Hud.FitLine drew it, its box as wide as its widest time at that size; then the clock
			-- wherever it fits between the name (its tier) and the time as they are drawn
			local np = Hud.bossName.TextSize
			if np > 0 and Hud.timer.TextSize > np then
				timerPx = np
				local okW, mW = pcall(Theme.Measure, (fmtTime(B.TimeLimit):gsub("%d", "8")), "Display", timerPx)
				local real = (okW and typeof(mW) == "Vector2" and mW.X > 0) and (math.ceil(mW.X * 1.04) + 4) or timerWidth(timerPx)
				timerW = math.min(timerWidth(timerPx), real)
				Hud.timer.TextSize = timerPx
				Hud.timer:SetAttribute("BaseText", timerPx)
				Hud.timer.Position = UDim2.fromOffset(right - timerW, P)
				Hud.timer.Size = UDim2.fromOffset(timerW, rowH)
			end
			local rowEnd = inRow and (tx + tierW) or (lx + nameW + 4)
			if not showClock and right - timerW - 4 - 18 - 8 >= rowEnd then
				showClock = true
			end
			Hud.clock.Visible = showClock
			Hud.clock.Position = UDim2.fromOffset(right - timerW - 4 - 18, P + (rowH - 18) / 2)
		end
	else
		Hud.modeTag.Visible = false
		Hud.raidPill.Visible = false
		Hud.mode.Visible = true
		Hud.bossName.Visible = false
		Hud.bossTier.Visible = false
		Hud.mode.TextColor3 = KB.Ink
		Hud.mode.Position = UDim2.fromOffset(x0, P)
		Hud.mode.Size = UDim2.fromOffset(max(10, leftEnd - x0), rowH)
		if bossUnit then
			tierPill = tostring(bossUnit.name or "") -- (a dungeon's boss: its name on the pill row; the mode line says the room)
		end
	end
	x0 = cardX0 -- (held calls I16: row 1 ends; the rows under it span the card)
	-- under row 1: a boss's head and its track, then the pills; a dungeon's pills; the ring's pay pills
	local yy = P + rowH + 8
	local pillX, pillW = x0, x1 - x0
	local bodyMin = 0
	if bossUnit then
		local head = Hud.BossHead(bossUnit.bossId or B.BossId or (B.Raid and B.Raid.BossId))
		-- (keys lane, look fixA r1) a PC keeps the head's slot before the upload: the crown in the well (a phone keeps the
		-- spec's no-portrait fallback: its narrower strip needs the room for the track and the pills)
		local slot = head ~= nil or not compact
		Hud.portrait.Visible = slot
		Hud.portraitImage.Visible = head ~= nil
		if Hud.portraitCrown then
			Hud.portraitCrown.Visible = head == nil
		end
		local bx = x0
		if slot then
			Hud.portraitImage.Image = head or ""
			Hud.portrait.Position = UDim2.fromOffset(x0, yy)
			Hud.portrait.Size = UDim2.fromOffset(K.PORTRAIT, K.PORTRAIT)
			bx = x0 + K.PORTRAIT + 10
			bodyMin = K.PORTRAIT
		end
		-- (keys look r3: 640 x 360's full raid card was 52 % of the height) a phone's track is the 06 A phone mock-up's, 27
		-- screen px at its 0.8 (K.BOSS_TRACK_H_COMPACT), not the PC's 40
		local tw, th = x1 - bx, compact and K.BOSS_TRACK_H_COMPACT or K.BOSS_TRACK_H
		Hud.bossTrack.Position = UDim2.fromOffset(bx, yy)
		Hud.bossTrack.Size = UDim2.fromOffset(tw, th)
		local e, pad = 2, 3
		Hud.bossFace.Position = UDim2.fromOffset(e, e)
		Hud.bossFace.Size = UDim2.fromOffset(tw - 2 * e, th - 2 * e)
		-- the number's box: as wide as "max / max" (the widest it gets), centred behind the divider
		local numPx = px(20)
		local maxText = Theme.Short(bossUnit.maxHp)
		local function numW(s)
			local ok, ms = pcall(Theme.Measure, s, "Display", numPx)
			return math.ceil(max((ok and typeof(ms) == "Vector2") and ms.X or 0, #s * numPx * 0.56) * 1.04) + 16
		end
		local nw = numW(maxText .. " / " .. maxText)
		-- (playtest 2026-11-28 C6: beside the phone's boss head a 640 x 360 track left the blocks 10 design px, six 0 px
		-- blocks, and 667 x 375 six 2 px slivers) where "max / max" leaves the blocks less than six 12 px blocks (their 3 px
		-- gaps), the number is the boss's HP alone (Hud.Update reads Hud.bossShort)
		Hud.bossShort = tw - 2 * e - 4 * pad - 2 - nw < 6 * (12 + 3) - 3
		if Hud.bossShort then
			nw = numW(maxText)
		end
		local hpNow = Theme.Short(clamp(bossUnit.hp or 0, 0, bossUnit.maxHp or 0))
		setText(Hud.bossText, Hud.bossShort and hpNow or (hpNow .. " / " .. maxText))
		local numX = tw - e - pad - nw
		local divX = numX - pad - 2
		Hud.bossDivider.Position = UDim2.fromOffset(divX, e)
		Hud.bossDivider.Size = UDim2.fromOffset(2, th - 2 * e)
		Hud.bossText.Position = UDim2.fromOffset(numX, e)
		Hud.bossText.Size = UDim2.fromOffset(nw, th - 2 * e)
		Hud.bossText.TextSize = numPx
		Hud.bossText:SetAttribute("BaseText", numPx)
		-- 20 blocks (14 on a phone); a narrow track (a tall phone's right column) fewer, each still a chunky >= 12 px block
		local n = compact and K.BOSS_BLOCKS_COMPACT or K.BOSS_BLOCKS
		local room = divX - pad - (e + pad)
		-- (playtest 2026-11-28 C6: the floor of six kept six blocks in 10 design px, each 0 px) under six 12 px blocks of
		-- room, fewer blocks (never under three), each still 12 px or more
		n = clamp(floor((room + 3) / (12 + 3)), min(6, max(3, floor((room + 3) / (12 + 3)))), n)
		if Hud.bossBar.count ~= n then
			SignKit.SetBlockCount(Hud.bossBar.Root, n, KB.Loss, SIGN.RedLip)
			Hud.bossBar.count = n
			Hud.bossBar.lit = -1
		end
		Hud.bossBar.Root.Position = UDim2.fromOffset(e + pad, e + pad)
		Hud.bossBar.Root.Size = UDim2.fromOffset(max(10, divX - pad - (e + pad)), th - 2 * (e + pad))
		pillX, pillW = bx, x1 - bx
		yy = yy + th + 8
	else
		Hud.portrait.Visible = false
	end
	-- the pills (a boss, a dungeon run): every one shown, wrapped into rows inside the card
	Hud.pills.Visible = bossUnit ~= nil or B.Mode == "Dungeon"
	Hud.pillsShort = compact
	Hud.shareForm = "pill" -- (held calls I3: Share.FitPill decides it again below)
	Hud.shareShort = false
	Hud.shareText, Hud.shareSwap = "whole", false
	Share.Sword(true)
	Hud.SetPills(B, bossUnit, tierPill, compact, fpx)
	local pillsH = 0
	if Hud.pills.Visible then
		pillsH = Hud.FlowPills(pillW)
		if compact and bossUnit and bodyMin > 0 and pillX > x0 then
			-- (release check 2026-11-27, images I1-I7 uploaded) a phone shows the uploaded head too, and its slot narrowed the
			-- pill column beside it to half the card: the pills wrapped to twice the rows and a 360 x 640 full raid card reached
			-- MOVE. The pills go under the head at the card's full width where that ends the card higher
			local fullW, underY = x1 - x0, P + rowH + 8 + bodyMin + 8
			local fullH = Hud.FlowPills(fullW)
			if underY + fullH < max(yy + pillsH, underY - 8) then
				pillX, pillW, yy, pillsH = x0, fullW, underY, fullH
			else
				pillsH = Hud.FlowPills(pillW)
			end
		end
		if not compact and raidBoss and pillsH > K.PILL_H then
			-- (keys lane, look fixA r1: the PC strip's head slot narrows the pill row, whose four pills then took two rows; the
			-- approved strip has them in one) the phone's shorter words ("Wave 2/2", the people icon and the count) where they
			-- keep the pills in fewer rows; Hud.Update keeps the words this layout chose (Hud.pillsShort)
			Hud.SetPills(B, bossUnit, tierPill, true, fpx)
			local h2 = Hud.FlowPills(pillW)
			if h2 < pillsH then
				pillsH = h2
				Hud.pillsShort = true
			else
				Hud.SetPills(B, bossUnit, tierPill, false, fpx)
				pillsH = Hud.FlowPills(pillW)
			end
		end
		Hud.pills.Position = UDim2.fromOffset(pillX, yy)
		Hud.pills.Size = UDim2.fromOffset(pillW, max(1, pillsH))
		Hud.bossElement.Visible = bossUnit ~= nil
		if timerLow and pillsH > 0 then
			-- (fix6 look0 #1) the timer that left row 1: right-aligned at the card's inner edge (under Leave), on the last pill
			-- row where it clears that row's pills by K.PILL_GAP, else on a row of its own under them
			local e, lastY, lastR = 2, -1, 0
			for _, pill in ipairs(Hud.PillList()) do
				if pill.Visible then
					local py, pr = pill.Position.Y.Offset, pill.Position.X.Offset + pill.Size.X.Offset + e
					if py > lastY + 0.5 then
						lastY, lastR = py, pr
					elseif abs(py - lastY) <= 0.5 then
						lastR = max(lastR, pr)
					end
				end
			end
			-- (fix6b, the owner's pick of 2026-11-23: e272588 put Shadow Hydra's timer at the foot of the card in raid / raid:ready
			-- and inside the RAID pill in raid:full - three places on one phone; the place followed the pills, which change in
			-- the fight) one place for the whole fight: the RAID pill carries the time whenever it shows (row 1, which decides
			-- timerLow and the pill, is the same in every phase); the last pill row's end or a row of its own only without it
			if Hud.raidPill.Visible then
				-- not a row of its own (a landscape phone's card stays under 45 % of the height, keys look r3) - the RAID pill
				-- carries the time, sized for the widest time this fight shows; Hud.Update writes it each second (red under
				-- 15 s, as the timer)
				Hud.timerPill = true
				Hud.timer.Visible = false
				setText(Hud.raidPill, (fmtTime(B.TimeLimit):gsub("%d", "8")))
				pillsH = Hud.FlowPills(pillW)
				Hud.pills.Size = UDim2.fromOffset(pillW, max(1, pillsH))
				local left = B.TimeLimit - (B.renderT or 0)
				setText(Hud.raidPill, fmtTime(max(0, left)))
				paintPill(Hud.raidPill, (left < 15) and SIGN.Red or SIGN.Wood)
			elseif lastY >= 0 and pillX + lastR + K.PILL_GAP + timerW <= x1 then
				Hud.timer.Position = UDim2.fromOffset(x1 - timerW, yy + lastY - e)
				Hud.timer.Size = UDim2.fromOffset(timerW, K.PILL_H)
			else
				pillsH = pillsH + K.PILL_GAP + K.PILL_H
				Hud.timer.Position = UDim2.fromOffset(x1 - timerW, yy + pillsH - K.PILL_H)
				Hud.timer.Size = UDim2.fromOffset(timerW, K.PILL_H)
			end
		end
		-- (held calls I3) the share's pill, joined or left out where it would make the card taller (after the RAID pill took
		-- the time: the rows as they will stand)
		if Hud.sharePill and Hud.sharePill.Visible then
			-- (review C) a landscape phone's card under 45 % of the screen's height (the kit's rule): the pill rows that keeps
			-- (the card's lip and the 8 px under the pills after them)
			local capH = nil
			if m.VY and m.VX and m.VY <= m.VX then
				capH = 0.45 * m.VY / max(0.05, m.F) - yy - 8 - 5
			end
			-- (held calls Fable gate round 1, I3) a portrait phone's card that stands over the keys (320 x 568's fallback card
			-- under HALO): how far down the pill column the share may reach (pills-local design px)
			local keyY = nil
			if compact and m.Touch and not m.Landscape then
				local cardL = x - anchor * w
				local kt = Share.KeyTop(m, cardL + pillX, cardL + pillX + pillW, y + yy)
				keyY = kt and (kt - (y + yy)) or nil
			end
			pillsH = Share.FitPill(B, pillW, pillsH, capH, keyY)
			Hud.pills.Size = UDim2.fromOffset(pillW, max(1, pillsH))
		else
			Hud.shareForm = "none"
		end
		if pillsH > 0 then
			yy = yy + pillsH + 8
		end
	end
	if bossUnit and bodyMin > 0 then
		yy = max(yy, P + rowH + 8 + bodyMin + 8)
	end
	if not bossUnit and not (Hud.pills.Visible and pillsH > 0) then
		yy = P + rowH + 8
	end
	yy = Hud.LayoutWatchCells(B, m, x0, x1, yy, px)
	yy = Share.LayoutRow(B, m, x0, x1, yy, px)
	yy = Ring.LayoutInfo(B, w, yy)
	local h = yy + 5 -- (the card's lip)
	Hud.modeCard.Root.Size = UDim2.fromOffset(w, h)
	Hud.boss.Size = UDim2.fromOffset(w, h)
	top.Size = UDim2.fromOffset(w, h)
	if leftTop then
		local fcH = Hud.fighterCard.Root.Size.Y.Offset
		Hud.helperHolder.Position = UDim2.fromOffset(0, fcH + 8 + h + 8)
	end
	if underList and y + h > Hud.BandTop(m) then
		-- (a tall phone whose right column starts low: the top card first, the enemy list under it, both above
		-- the centre band)
		y = rightY
		top.Position = UDim2.fromOffset(x, y)
		Hud.enemies.Position = UDim2.fromOffset(m.W - K.EDGE, y + h + 8)
	end
	Hud.topH = h
	Hud.topRect = { x - anchor * w, y, x - anchor * w + w, y + h }
end

----------------------------------------------------------------------
-- (held calls I16, pick B) a spectator's light strip: row 1 the navy WATCHING tag (gold words) in front of the names ("Buddy
-- vs Rival"; a raid's, ring's or dungeon's mode line) and the clock, the tag kept in every short form (the names shorten:
-- Hud.ModeText); row 2 one cell per side (a duel, the ring), the side's fighter as the enemy rows draw one: its element
-- chip, its name, its health blocks following the snapshots (a block while any is left). A raid's row 2 is the boss's
-- track and the pills (the fighter count). On a phone the card stands right of the menu tiles (Hud.LayoutTop)
----------------------------------------------------------------------
-- the tag at (x0, P) on a spectator's card (hidden otherwise); returns its width (0: none)
function Hud.LayoutWatch(B, x0, P, rowH, px)
	local tag = Hud.watchTag
	local on = B.Spectator == true and tag ~= nil
	if tag then
		tag.Visible = on
	end
	if not on then
		return 0
	end
	local tpx = px(18)
	local ok, ms = pcall(Theme.Measure, "WATCHING", "Heading", tpx)
	local tw = math.ceil(max((ok and typeof(ms) == "Vector2") and ms.X or 0, 8 * tpx * 0.62)) + 18
	setText(tag, "WATCHING")
	tag.TextSize = tpx
	tag:SetAttribute("BaseText", tpx)
	tag.Position = UDim2.fromOffset(x0, P)
	tag.Size = UDim2.fromOffset(tw, rowH)
	return tw
end

-- the side's fighter a spectator's cell shows: its owner's unit on the field (not benched), the living one first
function Hud.WatchUnit(B, side)
	local pick, any = nil, nil
	for _, u in ipairs(B.list or {}) do
		if u.side == side and u.owner ~= nil and u.kind ~= "Minion" and not u.isBoss and u.state ~= S_BENCHED then
			if u.hp > 0 and u.state ~= S_DOWN then
				if not pick or u.id < pick.id then
					pick = u
				end
			elseif not any or u.id < any.id then
				any = u
			end
		end
	end
	return pick or any
end

-- the two cells (built once)
function Hud.WatchCell(i)
	Hud.watchCells = Hud.watchCells or {}
	local c = Hud.watchCells[i]
	if c then
		return c
	end
	local f = make("Frame", { Name = (i == 1) and "CellA" or "CellB", Visible = false, ZIndex = 2 }, Hud.top)
	signBlock(f, KB.Face, SIGN.StoneLip, nil, K.SMALL_LIP, K.SMALL_EDGE)
	local icon = make("Frame", { Name = "Icon", BorderSizePixel = 0, BackgroundColor3 = COLORS.Enemy, ZIndex = 3 }, f)
	signEdge(icon, KB.Edge, 2)
	local glyph = label(icon, "", "Display", 18, { Name = "Glyph", Size = UDim2.fromScale(1, 1), ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Center })
	local name = label(f, "", "Body", 16, { Name = "PetName", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, TextColor3 = KB.Ink })
	local hp = blockBar(f, "Hp", K.HP_BLOCKS, KB.Loss, SIGN.RedLip, { Gap = 2, ZIndex = 3 })
	c = { Frame = f, Icon = icon, Glyph = glyph, Name = name, Hp = hp }
	Hud.watchCells[i] = c
	return c
end

-- (held calls Fable gate round 1, I16 note 3) the width (design px) a phone spectator's card needs for each cell to hold its
-- side's longest fighter name whole (Hud.LayoutWatchCells' cell, Hud.SetFit's room: the kit's measure), 0 where no cells
-- show. Every pet a side may send out counts, so the card keeps its width through the fight
function Hud.WatchNeedW(B, m)
	if not (B.Spectator == true and (B.Mode == "Duel" or B.Mode == "Ring") and Hud.BossUnit(B) == nil) then
		return 0
	end
	local label = Hud.WatchCell(1).Name
	local f = max(0.05, m.F)
	local npx = max(16, math.ceil(Hud.FloorPx() / f - 1e-6))
	local nameW = 0
	for _, u in ipairs(B.list or {}) do
		if (u.side == 1 or u.side == 2) and u.owner ~= nil and u.kind ~= "Minion" and not u.isBoss then
			local ok, size = pcall(Theme.MeasureLabel, label, tostring(u.name or "?"), npx)
			if ok and typeof(size) == "Vector2" then
				nameW = max(nameW, size.X)
			end
		end
	end
	if nameW <= 0 then
		return 0
	end
	local h = m.Compact and K.ROW_H_COMPACT or K.ROW_H
	local cellW = nameW + 2 / f + (8 + (h - 12) + 6) + 6 -- (the name's room: the icon, its gaps, SetFit's 2 screen px)
	return math.ceil(2 * cellW + 8 + Hud.Air(m, 4 + K.INK_AIR_PX) + 2 * K.TOP_PAD) + 2
end

-- (Hud.LayoutTop) a duel's / the ring's spectator: the two cells side by side from `yy` between x0 and x1. Returns the
-- next y
function Hud.LayoutWatchCells(B, m, x0, x1, yy, px)
	local on = B.Spectator == true and (B.Mode == "Duel" or B.Mode == "Ring") and Hud.BossUnit(B) == nil
	if not on then
		for _, c in ipairs(Hud.watchCells or {}) do
			c.Frame.Visible = false
		end
		return yy
	end
	local h = m.Compact and K.ROW_H_COMPACT or K.ROW_H
	local gap = 8 + Hud.Air(m, 4 + K.INK_AIR_PX)
	local cw = floor((x1 - x0 - gap) / 2)
	for i = 1, 2 do
		local c = Hud.WatchCell(i)
		c.Frame.Visible = true
		c.Frame.Position = UDim2.fromOffset(x0 + (i - 1) * (cw + gap), yy)
		c.Frame.Size = UDim2.fromOffset(cw, h)
		local icon = h - 12
		c.Icon.Position = UDim2.fromOffset(8, 5)
		c.Icon.Size = UDim2.fromOffset(icon, icon)
		local nx = 8 + icon + 6
		c.Name.Position = UDim2.fromOffset(nx, 3)
		c.Name.Size = UDim2.fromOffset(cw - nx - 6, h - 18)
		local npx = px(16)
		c.Name.TextSize = npx
		c.Name:SetAttribute("BaseText", npx)
		c.Hp.Root.Position = UDim2.fromOffset(nx, h - 17)
		c.Hp.Root.Size = UDim2.fromOffset(cw - nx - 6, 10)
		c.unitId = nil -- (Hud.FillWatchCells fills it again)
	end
	Hud.FillWatchCells(B, true)
	return yy + h + 8
end

-- the cells' fighters, names and health blocks (each frame: a write only when they change)
function Hud.FillWatchCells(B, force)
	for i, c in ipairs(Hud.watchCells or {}) do
		if c.Frame.Visible then
			local u = Hud.WatchUnit(B, i)
			if u then
				if force or c.unitId ~= u.id then
					c.unitId = u.id
					c.Icon.BackgroundColor3, c.Glyph.TextColor3 = Theme.ReadableFace(elementColor(u.element), 4.5)
					PixelIcon.Set(c.Glyph, ELEMENT_ICON[u.element] or ICON.Star, 18)
					-- (the name whole: where the cell is short, 640 x 360's "Bamboo Panda", the pet's base name, its last word, as the
					-- fight strip's rule)
					local full = tostring(u.name or "?")
					Hud.SetFit(c.Name, { full, (full:match("(%S+)%s*$") or full) }, Hud.m)
				end
				setBlocks(c.Hp, healthBlocks(clamp(num(u.hp, 0) / max(1, num(u.maxHp, 1)), 0, 1), c.Hp.count))
			end
		end
	end
end

-- the top card's pills in their flow order (held calls I3: the share's pill last)
function Hud.PillList()
	local list = { Hud.raidPill, Hud.bossElement, Hud.enragePill, Hud.minionPill, Hud.wavePill, Hud.playersPill, Hud.tierPill }
	if Hud.sharePill then
		list[#list + 1] = Hud.sharePill
	end
	return list
end

----------------------------------------------------------------------
-- (held calls I3, pick A) a raid fighter's own live damage share. The server sends each fighter its own BattleState
-- "Share" { Share = 0..1 } at most once a second and one last { Share, Final = true } before the End (BattleService
-- Raid.wireShare: rounded to 0.001 on the raw share's side of every medal's MinShare). The boss card's row (a PC, a
-- portrait phone): the sword, "Your share 18%", a block meter linear from 0 to 30% (full above) with the medals' marks
-- (BattleCatalog.Raid.Tiers: Bronze 2%, Silver 10%, Gold 25%) and the next medal at its right end ("Gold at 25%", "Gold!"
-- from 25%): the card grows 34 design px. A short landscape phone (touch and NeonKit.ShortLandscape): no row, the card
-- may not grow; a pill in the pill row, "[sword] 18% · Gold at 25%", or, where that pill would add a row, the share joined
-- to the players pill ("3 · 18%"). A spectator gets no share and shows none. The medals' colours are the kit's own (Post
-- for bronze, Iron for silver, Gold): no new Theme token
----------------------------------------------------------------------
Share.METER_MAX = 0.30
Share.ROW_H = 26
Share.BLOCKS = 15 -- (2 % a block)
Share.COLORS = { Bronze = SIGN.Post, Silver = SIGN.Iron, Gold = SIGN.Gold }

-- the medals by share, lowest first: { Id, Min } (the Helper's 0 left out)
function Share.Tiers()
	local out = {}
	local list = BattleCatalog and type(BattleCatalog.Raid) == "table" and BattleCatalog.Raid.Tiers or nil
	for _, t in ipairs(type(list) == "table" and list or {}) do
		if type(t) == "table" and num(t.MinShare, 0) > 0 then
			out[#out + 1] = { Id = tostring(t.Id), Min = num(t.MinShare, 0) }
		end
	end
	table.sort(out, function(a, b)
		return a.Min < b.Min
	end)
	return out
end

-- a share as a whole percent, floored (24.9 % reads 24: the medal is decided on the raw share)
function Share.Pct(share)
	return floor(clamp(num(share, 0), 0, 1) * 100 + 1e-6)
end

-- the next medal's words: "Gold at 25%", "Silver at 10%", "Bronze at 2%"; "Gold!" from the top medal's share
function Share.Next(share)
	share = num(share, 0)
	local tiers = Share.Tiers()
	for _, t in ipairs(tiers) do
		if share < t.Min then
			return t.Id .. " at " .. Share.Pct(t.Min) .. "%"
		end
	end
	local top = tiers[#tiers]
	return top and (top.Id .. "!") or ""
end

-- whether this battle shows a share: the player's own boss raid fight
function Share.On(B)
	return B ~= nil and B.Mode == "Raid" and B.Fighter ~= nil and B.Fighter ~= false and not B.Spectator and Hud.BossUnit(B) ~= nil
end

-- a short landscape phone: the pill form (Hud.m, the HUD's metrics); and a portrait phone's boss strip that keeps its
-- place only without the row (Hud.shareTight: Hud.Rebuild's band test, "the card may not grow")
function Share.PillOn(B)
	local m = Hud.m
	local NK = Mods.NeonKit
	return Share.On(B) and m ~= nil and (Hud.shareTight == true or (m.Touch == true and NK ~= nil and type(NK.ShortLandscape) == "function"
		and NK.ShortLandscape(m.VX, m.VY) == true))
end

-- the pill's words in form `form` (Share.FitPill): "whole" "18% · Gold at 25%"; (review C) "mid" "18% · Gold 25%" (the
-- next medal kept, its "at" dropped) and "bare" "18%·Gold 25%" (without the sword); "short" the share alone, "18%". (true / false:
-- the short / whole form, as stage C called it)
function Share.PillText(B, form)
	local pct = Share.Pct(B.share) .. "%"
	if form == true or form == "short" then
		return pct
	end
	if form == "mid" then
		return pct .. " \194\183 " .. (Share.Next(B.share):gsub(" at ", " "))
	end
	if form == "bare" then
		-- (the dot without its spaces: the 640 x 360 card's 164 px pill column holds it with the pill's insets)
		return pct .. "\194\183" .. (Share.Next(B.share):gsub(" at ", " "))
	end
	return pct .. " \194\183 " .. Share.Next(B.share)
end

-- (review C) the share pill's sword: off for the "bare" form, back for the others (PixelIcon.Clear / Lead put the pill's
-- own insets back and forth)
function Share.Sword(on)
	local pill = Hud.sharePill
	if not pill or (Hud.shareBare == not on) then
		return
	end
	Hud.shareBare = not on
	if on then
		PixelIcon.Lead(pill, "sword")
	else
		PixelIcon.Clear(pill)
	end
end

-- (review C) the pill rows as Hud.FlowPills laid them: how many, and how many hold one pill where there are two rows or
-- more (the kit's "no pill alone on a row", as the gate tool reads it)
function Hud.PillRows()
	local ys, rows, lone = {}, 0, 0
	for _, pill in ipairs(Hud.PillList()) do
		if pill.Visible then
			local y = floor(pill.Position.Y.Offset / 4 + 0.5)
			ys[y] = (ys[y] or 0) + 1
		end
	end
	for _, n in pairs(ys) do
		rows = rows + 1
		if n == 1 then
			lone = lone + 1
		end
	end
	return rows, rows > 1 and lone or 0
end

-- (held calls Fable gate round 1, I3: 320 x 568's fallback raid card stands over HALO, its last pill row too; the share pill
-- in the tier's place there lay 8.8 of its 17.6 px under the key, the live number unreadable) the lowest a pill may end
-- (design px from our top) in a column from x0 to x1 whose pills start at `top`: the top of the highest key under the
-- column (MOVE and DASH: Hud.KeyBoxes, their wood edge; RUN: Hud.TouchRects) less the pill's 2 px edge and K.INK_AIR_PX
-- of air; nil where no key stands under the column
function Share.KeyTop(m, x0, x1, top)
	local f = max(0.05, m.F)
	local boxes = Hud.KeyBoxes(m)
	local run = Hud.TouchRects(m).run
	if type(run) == "table" and run[4] then
		local e = Hud.Air(m, K.KEY_EDGE)
		boxes[#boxes + 1] = { X0 = run[1] / f - e, X1 = run[3] / f + e, Y0 = m.H - run[4] / f - e, Y1 = m.H - run[2] / f + e }
	end
	local best = nil
	for _, k in ipairs(boxes) do
		if k.X0 < x1 and k.X1 > x0 and k.Y1 > top then
			best = min(best or math.huge, k.Y0)
		end
	end
	return best and (best - Hud.Air(m, 2 + K.INK_AIR_PX)) or nil
end

-- the players pill with the share joined: "3 · 18%"
function Share.JoinText(B, players)
	return tostring(players) .. " \194\183 " .. Share.Pct(B.share) .. "%"
end

-- (Hud.LayoutTop, the pills flowed in `pillW` with the share's pill) the share's form and place. A full raid's card (an
-- enraged boss with a wave: all four pills, PLAN "the card may not grow where it is already too tall": 53 % of 640 x 360's
-- height) takes no row more. Hud.shareForm ("pill" / "join" / "none"), Hud.shareText and Hud.shareSwap keep the choice for
-- Hud.SetPills' own calls each frame. Returns the pills' height.
-- (review C: a plain raid's pill took any row it needed: at 640 x 360 "18%" alone on a fourth row, the card 43.8 % -> 50.9 %
-- of the height, the next medal gone; at 667 x 375 / 844 x 390 the pill alone on a row of its own) the forms are tried in
-- this order, the first that keeps the kit's rules wins:
--   1. its own pill after the others: "whole", "mid", "bare" (each needs the column's width);
--   2. in the tier pill's place (the boss's tier hidden: it is on the boss and in the start toast): the same three;
--   3. "short" ("[sword] 18%") in its own place, then joined to the players pill ("3 · 18%"), then "short" in the tier's place;
--   4. none (the result card says it).
-- The rules: the pills no taller than `limit` (a full raid's and a tight portrait strip's: no taller than without the share;
-- a plain raid's on a short landscape phone: `capH`, the pill rows that keep the card under 45 % of the screen's height)
-- and no more pills alone on a row than without the share. The card's attributes (SharePillW / SharePillCol: the whole pill
-- and the column; ShareBaseRows / SharePillRows / ShareJoinRows and ShareBaseLone / ShareWholeLone: the heights and the
-- lone pills each way; ShareForm / ShareText / ShareSwap: the choice) say why
function Share.FitPill(B, pillW, pillsH, capH, keyY)
	local pill = Hud.sharePill
	local card = Hud.top
	card:SetAttribute("ShareKeyY", keyY)
	if not (pill and pill.Visible) then
		Hud.shareForm = "none"
		return pillsH
	end
	local tierOn = Hud.tierPill.Visible
	pill.Visible = false
	local without = Hud.FlowPills(pillW)
	local _, baseLone = Hud.PillRows()
	-- (a portrait strip that keeps its place only without the row, Hud.shareTight: it takes no pill row either)
	local full = (Hud.enragePill.Visible and Hud.wavePill.Visible) or Hud.shareTight == true
	local limit = without
	if not full and type(capH) == "number" then
		limit = max(without, capH)
	end
	card:SetAttribute("ShareBaseRows", without)
	card:SetAttribute("ShareBaseLone", baseLone)
	card:SetAttribute("ShareLimit", limit)
	card:SetAttribute("ShareJoinRows", nil)
	-- one form in one place: the pills' height when it keeps the rules, else nil (and the attributes of the whole form;
	-- ShareTried: each form tried and the rule it broke, "wide" / "tall" / "lone", the tests read it)
	local tried = {}
	local function try(form, swap)
		Share.Sword(form ~= "bare")
		setText(pill, Share.PillText(B, form))
		pill.Visible = true
		Hud.tierPill.Visible = tierOn and not swap
		local h = Hud.FlowPills(pillW)
		local _, lone = Hud.PillRows()
		-- (640 x 360: the whole pill with its sword, 150 px, was cut to the 131 px column, its sword 8.6 px on the card's ink)
		local fits = pill.Size.X.Offset + 4 <= pillW - 4 + 0.5
		if form == "whole" and not swap then
			card:SetAttribute("SharePillW", math.ceil(pill.Size.X.Offset + 4)) -- (the tests read them)
			card:SetAttribute("SharePillCol", pillW - 4)
			card:SetAttribute("SharePillRows", h)
			card:SetAttribute("ShareWholeLone", lone)
		end
		-- (held calls Fable gate round 1, I3) "key": the pill's row ends under a key (keyY: Hud.LayoutTop's, a portrait phone's)
		local underKey = keyY ~= nil and pill.Position.Y.Offset + pill.Size.Y.Offset > keyY + 0.5
		local why = (not fits and "wide") or (h > limit + 0.5 and "tall") or (lone > baseLone and "lone") or (underKey and "key") or "ok"
		tried[#tried + 1] = form .. (swap and "/tier" or "") .. ":" .. why
		card:SetAttribute("ShareTried", table.concat(tried, ","))
		if why == "ok" then
			return h
		end
		return nil
	end
	local order = { { "whole", false }, { "mid", false }, { "bare", false } }
	if tierOn then
		for _, f in ipairs({ "whole", "mid", "bare" }) do
			order[#order + 1] = { f, true }
		end
	end
	order[#order + 1] = { "short", false }
	order[#order + 1] = { "join" }
	if tierOn then
		order[#order + 1] = { "short", true }
	end
	local base = Hud.playersPill.Text
	for _, c in ipairs(order) do
		if c[1] == "join" then
			pill.Visible = false
			Hud.tierPill.Visible = tierOn
			if Hud.playersPill.Visible then
				setText(Hud.playersPill, Share.JoinText(B, base))
				local joined = Hud.FlowPills(pillW)
				local _, lone = Hud.PillRows()
				card:SetAttribute("ShareJoinRows", joined)
				local pp = Hud.playersPill
				local joinUnder = keyY ~= nil and pp.Position.Y.Offset + pp.Size.Y.Offset > keyY + 0.5
				tried[#tried + 1] = "join:" .. ((joined > limit + 0.5 and "tall") or (lone > baseLone and "lone") or (joinUnder and "key") or "ok")
				card:SetAttribute("ShareTried", table.concat(tried, ","))
				if joined <= limit + 0.5 and lone <= baseLone and not joinUnder then
					Hud.shareForm, Hud.shareText, Hud.shareSwap, Hud.shareShort = "join", "short", false, true
					card:SetAttribute("ShareForm", "join")
					card:SetAttribute("ShareText", nil)
					card:SetAttribute("ShareSwap", nil)
					card:SetAttribute("ShareShort", true)
					return joined
				end
				setText(Hud.playersPill, base)
			end
		else
			local h = try(c[1], c[2])
			if h then
				Hud.shareForm, Hud.shareText, Hud.shareSwap, Hud.shareShort = "pill", c[1], c[2] == true, c[1] ~= "whole"
				card:SetAttribute("ShareForm", "pill")
				card:SetAttribute("ShareText", c[1])
				card:SetAttribute("ShareSwap", c[2] == true or nil)
				card:SetAttribute("ShareShort", c[1] ~= "whole")
				return h
			end
		end
	end
	pill.Visible = false
	Share.Sword(true)
	Hud.tierPill.Visible = tierOn
	Hud.shareForm, Hud.shareText, Hud.shareSwap, Hud.shareShort = "none", "whole", false, false
	card:SetAttribute("ShareForm", "none")
	card:SetAttribute("ShareText", nil)
	card:SetAttribute("ShareSwap", nil)
	card:SetAttribute("ShareShort", false)
	return Hud.FlowPills(pillW)
end

-- the row's parts (built once, on the boss card)
function Share.Ensure()
	if Share.row or not Hud.boss then
		return Share.row
	end
	local row = make("Frame", { Name = "ShareRow", BackgroundTransparency = 1, Visible = false, ZIndex = 2 }, Hud.boss)
	local icon = PixelIcon.New(row, "sword", 18, KB.Ink)
	if icon then
		icon.Name = "Sword"
		icon.ZIndex = 3
	end
	local text = label(row, "", "Heading", 18, { Name = "ShareText", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink, ZIndex = 3 })
	local nextMedal = label(row, "", "Heading", 18, { Name = "NextMedal", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = KB.Muted, ZIndex = 3 })
	local meter = make("Frame", { Name = "Meter", BackgroundTransparency = 1, ZIndex = 3 }, row)
	local bar = blockBar(meter, "Blocks", Share.BLOCKS, SIGN.Gold, SIGN.GoldLip, { Gap = 2, ZIndex = 3 })
	local marks = {}
	for _, t in ipairs(Share.Tiers()) do
		local mark = make("Frame", { Name = "Mark" .. t.Id, BackgroundColor3 = Share.COLORS[t.Id] or SIGN.Wood, BorderSizePixel = 0, ZIndex = 5 }, meter)
		signEdge(mark, KB.Edge, 1)
		mark:SetAttribute("Share", t.Min)
		marks[#marks + 1] = mark
	end
	Share.row = { Root = row, Icon = icon, Text = text, Next = nextMedal, Meter = meter, Bar = bar, Marks = marks }
	return Share.row
end

-- (Hud.LayoutTop) the row from `yy` between x0 and x1 (a PC, a portrait phone: the card grows ROW_H and its 8 px gap);
-- hidden elsewhere. Returns the next y
function Share.LayoutRow(B, m, x0, x1, yy, px)
	local on = Share.On(B) and not Share.PillOn(B)
	local r = (on or Share.row) and Share.Ensure() or nil
	if not r then
		return yy
	end
	r.Root.Visible = on
	if not on then
		return yy
	end
	local h, tpx = Share.ROW_H, px(18)
	r.Root.Position = UDim2.fromOffset(x0, yy)
	r.Root.Size = UDim2.fromOffset(x1 - x0, h)
	if r.Icon then
		r.Icon.Position = UDim2.fromOffset(0, floor((h - 18) / 2))
	end
	-- the words' boxes as wide as their widest forms (the row never shifts as the share moves)
	local function width(t)
		local ok, ms = pcall(Theme.Measure, t, "Heading", tpx)
		return math.ceil(max((ok and typeof(ms) == "Vector2") and ms.X or 0, #t * tpx * 0.56) * 1.04) + 4
	end
	local nextW = 0
	for _, t in ipairs(Share.Tiers()) do
		nextW = max(nextW, width(t.Id .. " at " .. Share.Pct(t.Min) .. "%"), width(t.Id .. "!"))
	end
	-- the words: "Your share 18%"; a narrow card (a portrait phone's right column) "Share 18%" where the long words and the
	-- next medal do not both fit (the meter goes first); narrower still, where the widest forms do not both fit (320 x
	-- 568's card: "Share 18%" ran into "Gold at 25%"), the next medal shows where the words drawn leave it room
	-- (Share.Fill, each update: 360 x 640's "Share 18%  Gold at 25%" fits, "Share 18%  Silver at 10%" may not)
	local inner = x1 - x0
	r.Short = 26 + width("Your share 100%") + 10 + nextW > inner
	r.Tight = 26 + width("Share 100%") + 10 + nextW > inner
	r.Width, r.Inner = width, inner
	local textW = width(r.Short and "Share 100%" or "Your share 100%")
	for _, l in ipairs({ r.Text, r.Next }) do
		l.TextSize = tpx
		l:SetAttribute("BaseText", tpx)
	end
	r.Text.Position = UDim2.fromOffset(26, 0)
	r.Text.Size = UDim2.fromOffset(textW, h)
	r.Next.Position = UDim2.fromOffset(inner - nextW, 0)
	r.Next.Size = UDim2.fromOffset(nextW, h)
	local mx0, mx1 = 26 + textW + 10, inner - nextW - 10
	r.Meter.Visible = not r.Tight and mx1 - mx0 >= 60
	r.Meter.Position = UDim2.fromOffset(mx0, 6)
	r.Meter.Size = UDim2.fromOffset(max(0, mx1 - mx0), h - 12)
	local mw = max(0, mx1 - mx0)
	-- (review C: at 390 x 844 the meter's 94 design px held 15 blocks of 3.5 screen px at a 5 px pitch, all wood edge: the
	-- 18 % and the 30 % meters drew the same) as many blocks as keep each one a chunky 12 design px (the boss track's own
	-- floor, a 4 px face and more inside its 2 px edges at a phone's 0.8), never more than 15 (2 % a block) nor under 3
	local n = clamp(floor((mw + 2) / (12 + 2)), 3, Share.BLOCKS)
	if r.Bar.count ~= n then
		SignKit.SetBlockCount(r.Bar.Root, n, SIGN.Gold, SIGN.GoldLip)
		r.Bar.count = n
		r.Bar.lit = -1
	end
	for _, mark in ipairs(r.Marks) do
		local at = clamp(num(mark:GetAttribute("Share"), 0) / Share.METER_MAX, 0, 1)
		mark.Position = UDim2.fromOffset(floor(at * mw) - 2, -4)
		mark.Size = UDim2.fromOffset(4, h - 12 + 8)
	end
	Share.Fill(B)
	return yy + h + 8
end

-- the row's words and meter for the latest share (the pill's words: Hud.SetPills, each frame)
function Share.Fill(B)
	local r = Share.row
	if not (r and r.Root.Visible and B) then
		return
	end
	local share = num(B.share, 0)
	setText(r.Text, (r.Short and "Share " or "Your share ") .. Share.Pct(share) .. "%")
	setText(r.Next, Share.Next(share))
	if r.Tight and r.Width then
		r.Next.Visible = 26 + r.Width(r.Text.Text) + 10 + r.Width(r.Next.Text) <= r.Inner
	else
		r.Next.Visible = true
	end
	setBlocks(r.Bar, chargeBlocks(share / Share.METER_MAX, r.Bar.count))
end

-- BattleState "Share" { Share = 0..1, Final = true? } for this battle (another battle's id: ignored)
function Share.Set(payload, battleId)
	local B = St.battle
	if not B or type(payload) ~= "table" then
		return
	end
	local id = payload.BattleId or battleId
	if id ~= nil and id ~= B.Id then
		return
	end
	local s = tonumber(payload.Share)
	if not s or s ~= s then
		return
	end
	B.share = clamp(s, 0, 1)
	if payload.Final == true then
		B.shareFinal = B.share
	end
	Share.Fill(B)
end

-- (Pitch 2 item 06 A) the pills' texts, icons and sizes for this battle (a phone's shorter words: "Wave 2/3", the people icon
-- and the count). Returns a key that changes when a pill's text or visibility does
function Hud.SetPills(B, bossUnit, tierPill, compact, fpx)
	local size = max(18, fpx or 0)
	local lethal = B.lethalPending == true
	Hud.enragePill.Visible = B.enraged == true
	-- (keys lane, look fixA r1: the approved mock-up's pill reads "Enraged", the other pills' case)
	setText(Hud.enragePill, lethal and "Enraged - DASH!" or "Enraged")
	local minions, players = 0, {}
	for _, u in ipairs(B.list) do
		if u.kind == "Minion" and u.hp > 0 and u.state ~= S_DOWN then
			minions = minions + 1
		elseif u.side == 1 and u.owner ~= nil and u.kind ~= "Minion" then
			players[u.owner] = true
		end
	end
	local pc = 0
	for _ in pairs(players) do
		pc = pc + 1
	end
	Hud.minionPill.Visible = minions > 0
	setText(Hud.minionPill, "Minions x" .. minions)
	Hud.playersPill.Visible = (B.Mode == "Raid" or (B.Mode == "Dungeon" and pc > 1)) and pc > 0
	setText(Hud.playersPill, compact and tostring(pc) or (pc == 1 and "1 player" or (pc .. " players")))
	-- (held calls I3) the share's pill on a short landscape phone, or the share joined to the players pill ("3 · 18%")
	-- where Hud.LayoutTop found the pill would add a row (Share.FitPill)
	local sharePill = Share.PillOn(B)
	if Hud.sharePill then
		Hud.sharePill.Visible = sharePill and Hud.shareForm == "pill"
		setText(Hud.sharePill, sharePill and Share.PillText(B, Hud.shareText or "whole") or "")
	end
	if sharePill and Hud.shareForm == "join" and Hud.playersPill.Visible then
		setText(Hud.playersPill, Share.JoinText(B, Hud.playersPill.Text))
	end
	local d = B.Dungeon
	local waveText = ""
	-- (a phone's dungeon line already says "Room 1 - Wave 2/3" (Hud.ModeText): no second wave pill there)
	local waveInLine = compact and B.Mode == "Dungeon" and num(d and d.Waves, 0) > 1
	if d and num(d.Waves, 0) > 0 and not waveInLine then
		local wave, waves = clamp(max(num(d.Wave, 1), B.wave or 0), 1, num(d.Waves, 1)), num(d.Waves, 1)
		waveText = compact and ("Wave " .. wave .. "/" .. waves) or ("Wave " .. wave .. " / " .. waves)
	elseif B.Mode == "Raid" and bossUnit and num(B.wave, 0) >= 1 then
		-- (P2 fix A, look review r1: the pitch's pills are Storm, Enraged, Wave 2 / 3 and the players) a raid's minion wave, from
		-- the first one on, of the boss's waves (BattleCatalog.Bosses[id].Minions.Waves)
		local id = bossUnit.bossId or B.BossId or (B.Raid and B.Raid.BossId) or ""
		local def = BattleCatalog and type(BattleCatalog.Bosses) == "table" and BattleCatalog.Bosses[id] or nil
		local list = def and type(def.Minions) == "table" and def.Minions.Waves
		local waves = type(list) == "table" and #list or 0
		if waves > 0 then
			local wave = clamp(num(B.wave, 1), 1, waves)
			waveText = compact and ("Wave " .. wave .. "/" .. waves) or ("Wave " .. wave .. " / " .. waves)
		end
	end
	Hud.wavePill.Visible = waveText ~= ""
	setText(Hud.wavePill, waveText)
	-- (keys lane, look fixA r1: "Minions x4", not in the approved 06 A pills, pushed "3 players" onto a row of its own on PC
	-- and the phone's pills onto a second row) a raid's minions are its wave pill, "Wave 2/2", as the mock-up's four pills
	-- (Storm, Enraged, Wave, players); the minions themselves are on the enemy list. Elsewhere the count stays
	if B.Mode == "Raid" and Hud.wavePill.Visible then
		Hud.minionPill.Visible = false
	end
	Hud.tierPill.Visible = tierPill ~= nil and tierPill ~= ""
	setText(Hud.tierPill, tierPill or "")
	if bossUnit then
		setText(Hud.bossElement, tostring(bossUnit.element or "?"))
		paintPill(Hud.bossElement, elementColor(bossUnit.element))
		local icon = ELEMENT_ICON[bossUnit.element]
		if icon and Hud.bossElement:GetAttribute("LeadName") ~= icon then
			local old = Hud.bossElement:FindFirstChild("LeadIcon")
			if old then
				old:Destroy()
			end
			PixelIcon.Lead(Hud.bossElement, icon)
			Hud.bossElement:SetAttribute("LeadName", icon)
		end
	end
	Hud.bossElement.Visible = bossUnit ~= nil
	local key = { size }
	for _, pill in ipairs(Hud.PillList()) do
		if pill.TextSize ~= size then
			pill.TextSize = size
		end
		pill:SetAttribute("BaseText", size)
		-- (fix6 look0 #1: the RAID pill that carries the time changes its words each second, sized once for the widest)
		key[#key + 1] = (pill.Visible and "1" or "0") .. ((pill == Hud.raidPill and Hud.timerPill) and "<time>" or pill.Text)
	end
	return table.concat(key, "|")
end

-- (Pitch 2 item 06 A) lays the shown pills left to right in `width` design px, a new row where one would run past it (the
-- pitch's rule: one row at the HUD size, else rows, never cut). Returns the rows' height
function Hud.FlowPills(width)
	-- (each pill's 2 px wood edge is drawn outside its box: the box sits 2 px in, so the drawn pill is PILL_H tall and the
	-- drawn gap PILL_GAP, as the pitch's)
	local e = 2
	local items = {}
	for _, pill in ipairs(Hud.PillList()) do
		if pill.Visible then
			fitPill(pill, K.PILL_H - 2 * e)
			local pw = min(pill.Size.X.Offset + 4, width - 2 * e) -- (4 px more: a lead icon's pill reads tight at 0.8 scale)
			items[#items + 1] = { pill, pw }
		end
	end
	local function rowW(r)
		local s = 0
		for i, it in ipairs(r) do
			s = s + it[2] + 2 * e + ((i > 1) and K.PILL_GAP or 0)
		end
		return s
	end
	-- the pills in this order, left to right, a new row where one would run past the width
	local function flow(list)
		local rows, cur, x = {}, {}, 0
		for _, it in ipairs(list) do
			if x > 0 and x + it[2] + 2 * e > width then
				rows[#rows + 1] = cur
				cur, x = {}, 0
			end
			cur[#cur + 1] = it
			x = x + it[2] + 2 * e + K.PILL_GAP
		end
		if #cur > 0 then
			rows[#rows + 1] = cur
		end
		-- (keys lane, look fixA r1: "3 players" alone on a row of its own under the strip's other pills) a last row of one
		-- pill takes the row above's last pill where that row keeps two and both still fit in the width
		while #rows >= 2 and #rows[#rows] == 1 and #rows[#rows - 1] >= 3 do
			local prev = rows[#rows - 1]
			local trial = { prev[#prev], rows[#rows][1] }
			if rowW(trial) > width then
				break
			end
			table.remove(prev)
			rows[#rows] = trial
		end
		return rows
	end
	local function lone(rows)
		local n = 0
		for _, r in ipairs(rows) do
			if #rows > 1 and #r == 1 then
				n = n + 1
			end
		end
		return n
	end
	-- (keys look r3: at 640 x 360 the full raid's card in the gap took four rows, "Enraged" and "Starter" each alone: Enraged
	-- and the wave pill beside it miss the 203 px row by 2 px; the card was 52 % of the height) where the plain order leaves
	-- a pill alone on a row, the order with one pill moved to the end where that takes fewer rows or leaves fewer alone (of
	-- the orders that do it best, the one that moves the LAST such pill: the fewest pills change place, the RAID tag and the
	-- element lead)
	local rows = flow(items)
	if lone(rows) > 0 then
		local plain = rows
		for i = 1, #items - 1 do
			local list = {}
			for k, it in ipairs(items) do
				if k ~= i then
					list[#list + 1] = it
				end
			end
			list[#list + 1] = items[i]
			local trial = flow(list)
			local better = #trial < #rows or (#trial == #rows and lone(trial) < lone(rows))
			local asGood = rows ~= plain and #trial == #rows and lone(trial) == lone(rows)
			if better or asGood then
				rows = trial
			end
		end
	end
	for row, list in ipairs(rows) do
		local px0 = 0
		for _, it in ipairs(list) do
			local pill, pw = it[1], it[2]
			pill.AutomaticSize = Enum.AutomaticSize.None
			pill.Position = UDim2.fromOffset(px0 + e, (row - 1) * (K.PILL_H + K.PILL_GAP) + e)
			pill.Size = UDim2.fromOffset(pw, K.PILL_H - 2 * e)
			px0 = px0 + pw + 2 * e + K.PILL_GAP
		end
	end
	local n = #rows
	return n > 0 and (n * K.PILL_H + (n - 1) * K.PILL_GAP) or 0
end

-- the boss the top card shows: the raid boss, else a dungeon / wave mini-boss that is still up
function Hud.BossUnit(B)
	if B.boss then
		return B.boss
	end
	for _, u in ipairs(B.list) do
		if not u.ally and u.kind == "MiniBoss" and u.hp > 0 and u.state ~= S_DOWN then
			return u
		end
	end
	return nil
end

function Hud.Keys()
	for kind, A in pairs(Hud.buttons or {}) do
		local t = A.Key and A.Key:FindFirstChild("Text")
		if t then
			Hud.SetKey(t, Hud.KeyText(kind))
		end
	end
	for i, H in ipairs(Hud.helpers or {}) do
		local t = H.Key and H.Key:FindFirstChild("Text")
		if t then
			Hud.SetKey(t, Hud.KeyText("Buff", i))
		end
	end
	if Hud.retreat then
		Hud.SetKey(Hud.retreat.Key, Hud.KeyText("Retreat"))
	end
end

-- seconds left of a cooldown (B.cd[kind], or the buff of helper slot), clamped >= 0
local function cdLeft(B, kind, slot, now)
	local cd = B.cd
	local readyAt = (kind == "Buff") and (cd.Buff[slot] or 0) or (cd[kind] or 0)
	return max(0, readyAt - now)
end

local function cdLen(B, kind, slot)
	local cd = B.cdLen
	if kind == "Buff" then
		return max(0.1, cd.Buff[slot] or 15)
	end
	return max(0.1, cd[kind] or 1)
end

-- per-frame HUD values: bars / texts only when they change, rings at 10 Hz
function Hud.Update(B, now, force)
	if not Hud.gui or not B then
		return
	end
	local last = Hud.last or {}
	Hud.last = last
	local modeText, _, modeShorts = Hud.ModeText(B)
	if last.mode ~= modeText or last.modeW ~= Hud.mode.Size.X.Offset then
		last.mode = modeText
		last.modeW = Hud.mode.Size.X.Offset
		-- (kit-b U9-6) the line whole: a narrow card shows a short form (Hud.ModeText's third value)
		local forms = { modeText }
		for _, t in ipairs(modeShorts or {}) do
			forms[#forms + 1] = t
		end
		Hud.SetFit(Hud.mode, forms, Hud.m)
	end
	local left = B.TimeLimit > 0 and (B.TimeLimit - B.renderT) or 0
	local timerText = B.TimeLimit > 0 and fmtTime(left) or ""
	if last.timer ~= timerText then
		last.timer = timerText
		Hud.timer.Text = timerText
		Hud.timer.TextColor3 = (left < 15 and B.TimeLimit > 0) and SIGN.RedLip or KB.Ink -- (Pitch 2 item 06 A: on the stone card)
		if Hud.timerPill then
			-- (fix6 look0 #1) the RAID pill that carries the time (Hud.LayoutTop, a narrow card's long boss name)
			setText(Hud.raidPill, timerText)
			paintPill(Hud.raidPill, (left < 15 and B.TimeLimit > 0) and SIGN.Red or SIGN.Wood)
		end
	end
	local bossUnit = Hud.boss.Visible and Hud.BossUnit(B) or nil
	if bossUnit then
		if force or last.bossHp ~= bossUnit.hp or last.bossMax ~= bossUnit.maxHp then
			last.bossHp, last.bossMax = bossUnit.hp, bossUnit.maxHp
			-- (Pitch 2 item 06 A: the drain GIF's rule) the number changes on the same frame the blocks fall; "HP / max" on
			-- every screen, in the track behind its divider
			setBlocks(Hud.bossBar, healthBlocks(clamp(bossUnit.hp / bossUnit.maxHp, 0, 1), Hud.bossBar.count))
			local hpText = Theme.Short(clamp(bossUnit.hp, 0, bossUnit.maxHp))
			setText(Hud.bossText, Hud.bossShort and hpText or (hpText .. " / " .. Theme.Short(bossUnit.maxHp))) -- (playtest 2026-11-28 C6: a narrow track, the HP alone)
		end
	end
	if Hud.pills.Visible and Hud.top.Visible and Hud.topArgs then
		-- (Pitch 2 item 06 A) a pill that comes, goes or changes its words flows the rows again (the card grows by a row
		-- where they wrap anew). (held calls I3: only while the card shows: the won raid's last Share changed the share
		-- pill's words under the result card, and the relayout showed the card again, 11 px out beside it at 844 x 390)
		local m = Hud.m or Hud.Metrics()
		local fpx = math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6)
		local short = m.Compact
		if Hud.pillsShort ~= nil then
			short = Hud.pillsShort -- (keys lane: the words LayoutTop chose, a PC strip's shorter ones too)
		end
		local key = Hud.SetPills(B, Hud.BossUnit(B), Hud.tierPill.Visible and Hud.tierPill.Text or nil, short, fpx)
		if last.pillKey ~= key then
			local first = last.pillKey == nil
			last.pillKey = key
			if not first then
				local h = Hud.topH
				local a = Hud.topArgs
				Hud.LayoutTop(a[1], a[2], a[3], a[4], a[5], a[6])
				if Hud.topH ~= h then
					Leave.Place(m, B, B.Fighter and not B.ended)
					AreaWarn.Place(m, B)
				end
			end
		end
	end
	Hud.FillWatchCells(B, force)
	if not B.Fighter then
		return
	end
	-- the fighter card ----------------------------------------------------------------------------------
	local F = Hud.F
	local f = B.fighterId and B.units[B.fighterId]
	if f and Hud.team.Visible then
		local hp = max(0, f.hp)
		local frac = clamp(hp / f.maxHp, 0, 1)
		if force or last.hp ~= hp or last.maxHp ~= f.maxHp or last.fid ~= f.id then
			local prevLit = (last.fid == f.id) and F.HpBar.lit or nil
			last.hp, last.maxHp, last.fid, last.hpFrac = hp, f.maxHp, f.id, frac
			local lit = healthBlocks(frac, K.HP_BLOCKS)
			-- (LOOK-ui2) the number beside the row (a phone's narrow card: the HP left only, the blocks say the rest)
			local hpLine = Theme.Short(floor(hp + 0.5))
			if not Hud.hpShort then
				hpLine = hpLine .. " / " .. Theme.Short(floor(f.maxHp + 0.5))
			end
			setText(F.HpText, hpLine)
			Hud.hpWrites = (Hud.hpWrites or 0) + 1
			-- the loss trail: the blocks this hit took flash red for K.LOSS_TIME, then go stone; a heal lights them at once
			setBlocks(F.HpBar, lit)
			if prevLit and prevLit >= 0 and lit < prevLit then
				Hud.hpTrail = { From = lit, To = prevLit, Until = now + K.LOSS_TIME }
			elseif Hud.hpTrail and lit >= Hud.hpTrail.From then
				Hud.hpTrail = nil
			end
			Hud.PaintHpTrail(now)
		end
		if Hud.hpTrail and now >= Hud.hpTrail.Until then
			Hud.hpTrail = nil
			Hud.PaintHpTrail(now)
		end
		local meter = clamp(floor(f.meter + 0.5), 0, METER_MAX)
		if force or last.meter ~= meter then
			last.meter = meter
			-- (kit-b U9-6) the row turns gold at 100; the caption stays brown on the stone (gold text would not read there)
			local full = meter >= METER_MAX
			if last.energyFull ~= full then
				last.energyFull = full
				SignKit.SetBlockCount(F.EnergyBar.Root, K.HP_BLOCKS, full and SIGN.Gold or KB.Energy, full and SIGN.GoldLip or SIGN.SkyLip)
				F.EnergyBar.lit = -1
			end
			setBlocks(F.EnergyBar, chargeBlocks(meter / METER_MAX, K.HP_BLOCKS))
			F.EnergyText.Text = (Hud.energyShort and "" or "ENERGY ") .. meter .. "/" .. METER_MAX
		end
	end
	local lives = B.lives or 3
	if force or last.lives ~= lives then
		last.lives = lives
		for i, h in ipairs(F.Hearts) do
			h.TextColor3 = (i <= lives) and KB.Life or KB.LifeLost
			h.TextTransparency = (i <= lives) and 0 or 0.25
		end
	end
	if B.ended then
		return
	end
	-- rows of the enemy list: HP fills on change, the wind-up "!" while an enemy winds up -----------------
	if Hud.enemyDirty then
		Hud.enemyDirty = false
		local list = Hud.EnemyList(B)
		local key = tostring(B.lock or 0)
		for _, u in ipairs(list) do
			key = key .. "," .. u.id
		end
		if key ~= Hud.enemyKey and Hud.m then
			Hud.LayoutEnemies(B, Hud.m)
			Hud.FixText(Hud.enemies, Hud.m.F)
		end
	end
	for i, u in ipairs(Hud.enemyList or {}) do
		local row = Hud.rows[i]
		if row and row.Frame.Visible and row.unitId == u.id then
			setBlocks(row.Hp, healthBlocks(clamp(u.hp / u.maxHp, 0, 1), K.HP_BLOCKS))
			setVisible(row.Alert, u.windupUntil ~= nil and now < u.windupUntil)
		end
	end
	-- 10 Hz: the rings, the countdowns, the helper states -------------------------------------------------
	if not force and now - (Hud.ringAt or 0) < K.RING_DT then
		return
	end
	Hud.ringAt = now
	Input.CheckPending(B, now)
	CheerUp.Update(B, now)
	Retreat.Update(B, now)
	AreaWarn.Update(B, now)
	for kind, A in pairs(Hud.buttons) do
		local frac, countText = 1, ""
		if kind == "Element" or kind == "Dash" then
			local leftS = cdLeft(B, kind, nil, now)
			frac = 1 - leftS / cdLen(B, kind)
			if leftS > 0.05 then
				countText = tostring(math.ceil(leftS - 0.05))
			end
		elseif kind == "Special" then
			frac = f and clamp(f.meter / METER_MAX, 0, 1) or 0
		end
		local ready = frac >= 1
		if A.three then
			-- (Pitch 2 item 1b) MOVE: the meter rises on it; a full meter (a fighter with a special) turns it gold, the HOLD
			-- tag on, no countdown (a hold fires the special whatever the element's cooldown)
			A.meter = f and clamp(f.meter / METER_MAX, 0, 1) or 0
			local full = f ~= nil and f.special ~= nil and f.meter >= METER_MAX
			if A.full ~= full then
				A.full = full
				A.drawn = nil
				Hud.Captions(B)
			end
			if full then
				ready, countText = true, ""
			end
		end
		-- (LOOK-ui2) a key cooling down (a cooldown, the special's meter charging) sinks into the well, its colour rising
		A.cooling = not ready
		A.fill = frac
		setText(A.Count, countText)
		setVisible(A.Count, countText ~= "")
		-- (kit-b U9-6 review: the countdown over the faded glyph's ink pixels read 2.8:1) the countdown takes the glyph's place;
		-- (Pitch 2 item 1b, look review r0) a block key's seconds stand beside its glyph instead, both kept
		A.Glyph.TextTransparency = (countText ~= "" and not A.blockRow) and 1 or 0
		if A.blockRow then
			Hud.PlaceBlockCount(A)
		end
		A.cue = (kind == "Dash" and B.cue == "Dash") or (kind == "Special" and ready and f ~= nil and f.special ~= nil)
		Hud.PaintKey(A, now)
		setDisabled(A.Button, kind == "Special" and not ready)
	end
	local swapLeft = cdLeft(B, "Swap", nil, now)
	for i, H in ipairs(Hud.helpers) do
		local u = H.unit
		if u and H.Cell.Visible then
			local down = u.hp <= 0 or u.state == S_DOWN
			local leftS = cdLeft(B, "Buff", u.slot, now)
			-- (LOOK-ui2) the buff's four blocks light as it comes back (all four: ready)
			setBlocks(H.Cd, down and 0 or chargeBlocks(1 - leftS / cdLen(B, "Buff", u.slot), K.CD_BLOCKS))
			local countText = (not down and leftS > 0.05) and tostring(math.ceil(leftS - 0.05)) or ""
			setText(H.Count, countText)
			setVisible(H.Count, countText ~= "")
			local stateKey = (down and "d" or "a") .. ((swapLeft > 0.05) and "s" or "")
			if H.stateKey ~= stateKey then
				H.stateKey = stateKey
				setVisible(H.KO, down)
				H.View.ImageTransparency = down and 0.6 or 0
				H.View.ImageColor3 = down and Color3.fromRGB(120, 124, 140) or Color3.fromRGB(255, 255, 255)
				H.Buff.TextColor3 = down and KB.Muted or KB.Ink
				setDisabled(H.Swap, down or swapLeft > 0.05)
				-- (kit-b U9-6) a swap that cannot happen sinks into the well (the pitch's Off block), else the stone block
				local off = down or swapLeft > 0.05
				signBlock(H.Swap, off and KB.Well or KB.Face, off and SIGN.WellEdge or SIGN.StoneLip, off and KB.Muted or KB.Ink, K.SMALL_LIP, K.SMALL_EDGE)
			end
			local hold = Input.HoldFrac(i, now)
			setVisible(H.SwapFill, hold > 0)
			if hold > 0 then
				H.SwapFill.Size = UDim2.fromScale(hold, 1)
			end
			if H.swapIcon then
				-- (Pitch 2 item 1b, look review r1) a short landscape phone's SWAP beside the Lv tag: its arrows alone (sunk
				-- into the well while it cannot swap)
				setText(H.Swap, "")
			elseif swapLeft > 0.05 and not down then
				setText(H.Swap, tostring(math.ceil(swapLeft - 0.05)))
			else
				setText(H.Swap, "Swap")
			end
		end
		H.index = i
	end
end

-- the mode line, its colour and its short forms, longest first (kit-b U9-6 review: every mode has one, so Hud.SetFit never
-- has to cut the line on a narrow card - a portrait phone's under-card cut "Round 8 - Best 12")
function Hud.ModeText(B)
	local text, color, shorts
	if B.Mode == "Raid" then
		text, color = "BOSS RAID", KB.Mode.Raid
		if B.Raid and B.Raid.Tier then
			text = text .. " - " .. tostring(B.Raid.Tier)
			shorts = { "BOSS RAID" }
		end
	elseif B.Mode == "Dungeon" then
		local d = B.Dungeon or {}
		local compact = Hud.m and Hud.m.Compact
		local room = "Room " .. tostring(num(d.Room, 1))
		text, color = "DUNGEON - Floor " .. tostring(num(d.Floor, 1)) .. " - " .. room, KB.Mode.Dungeon
		shorts = { room }
		if compact then
			-- (a phone's line is short: the room + the wave; DungeonController's side card shows the floor)
			local waves = num(d.Waves, 0)
			if waves > 1 then
				local wave = "Wave " .. clamp(max(num(d.Wave, 1), B.wave or 0), 1, waves) .. "/" .. waves
				text = room .. " - " .. wave
				shorts = { wave } -- (kit-b U9-6: a portrait phone's narrow card: the wave, the room is on the side card)
			else
				text = "Floor " .. tostring(num(d.Floor, 1)) .. " - " .. room
			end
		end
		if d.Boss == true and num(d.Room, 0) >= 3 then
			text = text .. " (BOSS)"
			shorts = { shorts[1] .. " (BOSS)", shorts[1] }
		end
	elseif B.Mode == "Ring" then
		local round = "Round " .. tostring(B.Round > 0 and B.Round or 1)
		text, color = Ring.TitleText(B), KB.Mode.Ring
		shorts = { round }
		local best = B.Ring and num(B.Ring.Best, 0) or 0
		if best > 0 and not (Hud.m and Hud.m.Compact) then
			shorts = { round .. " - Best " .. best, round } -- (a phone's whole line is already this)
		end
	else
		text, color = "DUEL", KB.Mode.Duel
		if B.Fighter then
			local vs = "vs " .. Hud.SideName(B, B.Side == 1 and 2 or 1)
			text = "DUEL - " .. vs
			shorts = { vs, "DUEL" }
		end
	end
	if B.Spectator then
		-- (held calls I16) the WATCHING tag is drawn apart (Hud.LayoutWatch) and never dropped: the line is the names (a duel) or
		-- the mode line, and where it must shorten the names shorten (10, then 6 letters each)
		if B.Mode == "Duel" then
			local a, b = Hud.SideName(B, 1), Hud.SideName(B, 2)
			-- (review C) k characters, not bytes: a display name's accent or emoji is never split into a broken byte (UTF-8's
			-- lead byte and its continuation bytes walked as one character)
			local function cut(n, k)
				local out, count = {}, 0
				for ch in n:gmatch("[\1-\127\194-\244][\128-\191]*") do
					count = count + 1
					if count > k then
						return table.concat(out) .. "."
					end
					out[count] = ch
				end
				return n
			end
			text = a .. " vs " .. b
			shorts = { cut(a, 10) .. " vs " .. cut(b, 10), cut(a, 6) .. " vs " .. cut(b, 6) }
		end
		return text, color, shorts, true
	end
	return text, color, shorts
end

function Hud.SideName(B, side)
	local names = {}
	for _, owner in ipairs((B.sides and B.sides[side]) or {}) do
		local n = B.Names[tostring(owner)]
		if n then
			names[#names + 1] = n
		end
	end
	if #names > 0 then
		return table.concat(names, ", ")
	end
	if B.Mode == "Ring" and side == 2 then
		return "The Champion"
	end
	return side == 1 and "Blue side" or "Red side"
end

function Hud.TitleText(B)
	return (Hud.ModeText(B))
end

-- a short "not yet" wiggle (rotation only, so the layout is never disturbed)
function Hud.Shake(obj)
	if not obj or not obj.Parent then
		return
	end
	Hud.shakes = (Hud.shakes or 0) + 1
	obj:SetAttribute("Shakes", (obj:GetAttribute("Shakes") or 0) + 1)
	-- (LOOK-ui2: was a +-7 degree wobble, a turned square off the pixel grid) U9-8's refusal: the wood edge flashes red for a
	-- moment; an action key's face also steps sideways in whole px (Hud.PaintKey reads DenyUntil)
	obj:SetAttribute("DenyUntil", os.clock() + 0.3)
	for _, A in pairs(Hud.buttons or {}) do
		if A.Button == obj then
			Hud.PaintKey(A, os.clock())
			return
		end
	end
	local edge = obj:FindFirstChild("SignEdge")
	if edge and edge:IsA("UIStroke") then
		edge.Color = SIGN.Red
		task.delay(0.3, function()
			if edge.Parent then
				edge.Color = KB.Edge
			end
		end)
	end
end

-- the button of an action (shakes on a refusal)
function Hud.ButtonOf(action, slot)
	if action == "Cheer" then
		return Hud.cheer and Hud.cheer.Button or nil
	end
	if action == "Retreat" or action == "Engage" then
		return Hud.retreat and Hud.retreat.Button or nil
	end
	if action == "Buff" or action == "Swap" then
		for _, H in ipairs(Hud.helpers or {}) do
			if H.unit and H.unit.slot == slot then
				return action == "Swap" and H.Swap or H.Face
			end
		end
		return nil
	end
	local A = Hud.buttons and Hud.buttons[action]
	return A and A.Button or nil
end

----------------------------------------------------------------------
-- the result card (bottom right; compact: top right; never centred)
----------------------------------------------------------------------
-- (Pitch 2 item 02, option B "Count-up list", the owner's pick: .superpowers/slop-audit/round3/build/PITCH2/A_battle_hud/
-- 02_result_card_optB.png) every battle end is one template, Hud.ResultModel's parts in one layout: the head band in the
-- result's colour (its pixel icon and word), the mode - reason line, the stat rows (a label, its value right-aligned and a
-- green tick block each), the reward chips (equal widths: the number big, its icon 18 px, the word under it on a wide
-- screen), the notes (a line that pays nothing: "First clear!", "No hits on the boss: no reward"), and OK the card's whole
-- width, its lip in five parts = the auto-close timer
function Hud.ResultModel(B, payload)
	local outcome = payload.Outcome
	if outcome == nil then
		outcome = payload.Won and "Win" or "Loss"
	end
	local raid = B.Mode == "Raid"
	local rw = type(payload.Rewards) == "table" and payload.Rewards or {}
	local M = { stats = {}, chips = {}, notes = {} }
	-- the head: its word, colour and icon (the word stays the game's own; the colour by result)
	M.title, M.color, M.icon = "DEFEAT", SIGN.Red, "skull"
	if outcome == "Win" then
		M.title, M.color, M.icon = raid and "BOSS DEFEATED!" or "VICTORY!", SIGN.Grass, "trophy"
	elseif outcome == "Draw" then
		M.title, M.color, M.icon = "DRAW", SIGN.Sky, "sword"
	elseif outcome == "Left" then
		M.title, M.color, M.icon = "YOU LEFT", SIGN.Well, "clock"
	elseif raid then
		M.title = "THE BOSS WON"
	end
	local reasons = {
		BossDown = "The boss is down!",
		Wipe = (outcome == "Win") and "Every enemy is knocked out." or "Your team was knocked out.",
		KO = (outcome == "Win") and "Every enemy is knocked out." or "Your team was knocked out.",
		Timeout = "Time is up.",
		Forfeit = (outcome == "Win") and "Your opponent gave up." or "You gave up.",
		Left = "You left the battle.",
		Abandoned = "Everyone left.",
		Ended = "The raid has ended.",
		Error = "The battle was cancelled. No rewards were lost.",
		Void = "Both players left: this duel does not count.",
		Shutdown = raid and "The server is restarting: this fight pays like a loss." or "The server is restarting: this battle does not count.",
		Cleared = "Room cleared!",
		Fainted = "Your whole team fainted.",
	}
	if raid then
		-- (bug batch 6) a raid left by LEAVE, or by staying out of the fight area for the 3-2-1
		reasons.Left = "You left the raid: no reward."
		reasons.Area = "You left the fight area: no reward."
		local boss = (B.boss and B.boss.name) or Hud.lastBoss
		if boss then
			reasons.BossDown = tostring(boss) .. " is down"
		end
	end
	local why = reasons[tostring(payload.Reason)] or ""
	local mode = ({ Raid = "Boss raid", Dungeon = "Dungeon", Duel = "Duel" })[B.Mode]
	local extra = type(rw.Extra) == "table" and rw.Extra or {}
	local dg = B.Dungeon or {}
	if B.Mode == "Ring" then
		local ringWhy
		M.title, M.color, ringWhy = Ring.ResultTitle(B, payload, why)
		M.icon = M.title == "NEW RECORD!" and "star" or "crown"
		M.color = M.title == "NEW RECORD!" and SIGN.Gold or SIGN.Violet
		mode, why = "Champion Ring", tostring(ringWhy):gsub("^Champion Ring: ", "")
	elseif B.Mode == "Dungeon" then
		if outcome ~= "Win" then
			M.title, M.color, M.icon = "KNOCKED OUT", SIGN.Violet, "castle"
		end
		why = "Floor " .. tostring(num(extra.Floor, num(dg.Floor, 1))) .. " - Room " .. tostring(num(extra.Room, num(dg.Room, 1)))
	end
	why = tostring(why):gsub("[%.!]$", "")
	if mode and why ~= "" and not why:find("^Floor ") and not why:find("^%u%l+ is down$") then
		why = why:sub(1, 1):lower() .. why:sub(2)
	end
	M.sub = mode and (why ~= "" and (mode .. " - " .. why) or mode) or why
	-- the stat rows (key, icon, label, value, achieved: the green tick)
	-- (playtest 2026-11-28 C9) a tick only on a row the player achieved: a lost raid read "Tier Loss / Lives left 1 /
	-- Damage 100%" all ticked, a ring run that ended at 8 ticked "Best round 12"
	local won = outcome == "Win"
	local function stat(key, icon, text, value, achieved)
		M.stats[#M.stats + 1] = { key, icon, text, tostring(value), achieved == true }
	end
	local run = B.Mode == "Ring" and type(rw.Run) == "table" and rw.Run or nil
	if run then
		stat("Rounds", "crown", "Rounds won", num(run.Wins, 0), num(run.Wins, 0) > 0)
		stat("Round", "sword", "Last round", num(run.Round, num(rw.Round, B.Round)), run.Record ~= nil)
		if run.Record ~= nil then
			stat("Best", "star", "Best round", tostring(run.Record), true)
		elseif num(run.Best, 0) > 0 then
			stat("Best", "star", "Best round", num(run.Best, 0), false)
		end
	end
	-- (C9) the server's "Loss" medal (BattleCatalog.RaidTier on a lost raid) is no tier to show
	local realTier = rw.Tier and rw.Tier ~= "None" and rw.Tier ~= "Cooldown"
	if raid and realTier then
		-- (C9) the share of the damage, not "Damage". (held calls I3) the last Share the server sent (Final: on the raw share's
		-- side of every medal, Raid.wireShare), else the payer's, FLOORED: 24.96% beside a Silver medal reads 24%, never 25%
		stat("Damage", "sword", "Your share", tostring(Share.Pct(B.shareFinal ~= nil and B.shareFinal or rw.Share)) .. "%", won)
		if rw.Tier ~= "Loss" then
			stat("Tier", "crown", "Tier", tostring(rw.Tier), won)
		end
	end
	-- (C9) on a loss only the dungeon keeps Lives left (the run's tries); a lost raid or duel had "Lives left 1" ticked
	if B.Fighter and B.Mode ~= "Ring" and (won or B.Mode == "Dungeon") then
		stat("Lives", "heart", "Lives left", B.lives or 0, won and num(B.lives, 0) > 0)
	end
	if B.Mode ~= "Ring" and num(B.renderT, 0) > 0 then
		stat("Time", "clock", "Fight time", fmtTime(B.renderT), won)
	end
	-- (look review round 1) a duel's trophy total after the fight (BattleService sends Rewards.TrophiesTotal)
	if B.Mode == "Duel" and rw.Practice ~= true and rw.Void ~= true and tonumber(rw.TrophiesTotal) then
		stat("Trophies", "trophy", "Trophies", Theme.Short(max(0, num(rw.TrophiesTotal, 0))), won)
	end
	-- the reward chips (key, icon, number, word)
	local function chip(key, icon, number, word)
		M.chips[#M.chips + 1] = { key, icon, number, word }
	end
	if run then
		chip("Cash", Config.Icons.Cash, "+" .. Ring.Money(run.Cash), "Cash")
		chip("Xp", "up", "+" .. Theme.Short(num(run.Xp, 0)), "Pet XP")
		if num(run.Tokens, 0) > 0 then
			chip("Tokens", Config.Icons.Tokens, "+" .. Theme.Short(num(run.Tokens, 0)), "Tokens")
		end
	else
		local tokens, gems, cash = num(rw.Tokens, 0), num(rw.Gems, 0), num(rw.Cash, 0)
		if tokens > 0 then
			chip("Tokens", Config.Icons.Tokens, "+" .. Theme.Short(tokens), "Tokens")
		end
		if cash > 0 then
			chip("Cash", Config.Icons.Cash, "+$" .. Theme.Short(cash), "Cash")
		end
		if gems > 0 then
			chip("Gems", "gem", "+" .. Theme.Short(gems), "Gems")
		end
		local trophies = num(rw.Trophies, 0)
		if trophies ~= 0 then
			chip("Trophies", "trophy", (trophies >= 0 and "+" or "") .. Theme.Short(trophies), "Trophies")
		end
		local xp = num(rw.Xp, 0)
		if xp > 0 then
			chip("Xp", "up", "+" .. Theme.Short(xp), "Pet XP")
		end
		local ups = num(rw.LevelUps, 0)
		if ups > 0 then
			chip("Ups", "star", Theme.Short(ups), ups == 1 and "Level up" or "Level ups")
		end
	end
	-- the notes: what pays nothing or is no number
	local function note(text, weak)
		M.notes[#M.notes + 1] = { text, weak == true }
	end
	if rw.Practice == true then
		note("Practice duel: no rewards", true)
	elseif B.Mode == "Duel" and rw.Void ~= true and num(rw.Trophies, 0) == 0 then
		-- (look review round 1: a "+0" chip on a VICTORY read as broken) a ranked duel that moved no trophies says so
		note("No trophies won or lost", true)
	end
	if rw.FirstClear == true then
		note("First clear!")
	end
	if rw.Tier == "None" then
		note("No hits on the boss: no reward", true)
	elseif rw.Tier == "Cooldown" then
		local wait = num(rw.AgainIn, 0)
		note(string.format("Rewards again in %d:%02d", floor(wait / 60), wait % 60), true)
	end
	if rw.SatOut == true then
		note("Sat out over half the fight: no pet this time", true)
	end
	if rw.EventPet then
		local name = tostring(rw.EventPet)
		if PetCatalog and PetCatalog.Get then
			local ok, d = pcall(PetCatalog.Get, rw.EventPet)
			if ok and type(d) == "table" and d.Name then
				name = d.Name
			end
		end
		note("New pet: " .. name)
	end
	if rw.Double == true then
		note("Double rewards")
	end
	if B.Mode == "Dungeon" and (extra.Name or dg.Name) then
		note(tostring(extra.Name or dg.Name))
	end
	-- (held calls C21) the run's level ups (the ring sends no level-up toast for its rounds): one row, the run's end card
	local upsNote = run and Hud.LevelUpsNote(run.Ups)
	if upsNote then
		M.notes[#M.notes + 1] = upsNote
	end
	return M
end

-- a text's width in design px at `size` in `role` (never under the face's ~0.56 em a letter, 4% to spare)
local function measureW(text, role, size)
	local ok, m = pcall(Theme.Measure, text, role, size)
	return math.ceil(max((ok and typeof(m) == "Vector2") and m.X or 0, #tostring(text) * size * 0.56) * 1.04)
end

-- the lines `text` takes word-wrapped in `width` design px (measureW per line: never under the face's em)
function Hud.WrapLines(text, role, size, width)
	local lines, line = 1, ""
	for word in tostring(text):gmatch("%S+") do
		local try = (line == "") and word or (line .. " " .. word)
		if line ~= "" and measureW(try, role, size) > width then
			lines, line = lines + 1, word
		else
			line = try
		end
	end
	return lines
end

-- (held calls C21) the gold of "ready to evolve!" on a stone card: the kit's Gold reads 1.4:1 on stone, so its words are
-- the kit's gold taken towards the kit's brown ink, the least it takes to read as small text (4.5:1) on Stone and Tile
function Hud.GoldInk()
	if not Hud.goldInk then
		local ink = SIGN.Wood
		for step = 0, 25 do
			local c = Theme.Mix(SIGN.Gold, SIGN.Text, step * 0.04)
			if Theme.Contrast(c, SIGN.Stone) >= 4.5 and Theme.Contrast(c, SIGN.Tile) >= 4.5 then
				ink = c
				break
			end
		end
		Hud.goldInk = ink
	end
	return Hud.goldInk
end

-- (held calls C21) the run's "Level ups:" note from the End's Ups ({ Name, Level, Ready }): the ready pets first, a ready
-- pet "Stormfang Lv 20, ready to evolve!" (the last words in Hud.GoldInk), the rest "Magma Cub Lv 4". Its forms, longest
-- first: all of them, then the first k and "+N more" (Hud.BuildResult takes the first that fits two lines); each form
-- names the ready pets it shows whole (Shown). -> the note { text, weak, name, icon, Forms, Ready } or nil
function Hud.LevelUpsNote(ups)
	if type(ups) ~= "table" then
		return nil
	end
	local list, ready = {}, {}
	for pass = 1, 2 do
		for _, u in ipairs(ups) do
			if type(u) == "table" and u.Name ~= nil and ((u.Ready == true) == (pass == 1)) then
				list[#list + 1] = { Name = tostring(u.Name), Level = floor(num(u.Level, 0)), Ready = u.Ready == true }
				if u.Ready == true then
					ready[#ready + 1] = tostring(u.Name)
				end
			end
		end
	end
	if #list == 0 then
		return nil
	end
	local c = Hud.GoldInk()
	local open = string.format('<font color="#%02X%02X%02X">', floor(c.R * 255 + 0.5), floor(c.G * 255 + 0.5), floor(c.B * 255 + 0.5))
	local function esc(s)
		s = s:gsub("&", "&amp;")
		s = s:gsub("<", "&lt;")
		s = s:gsub(">", "&gt;")
		return s
	end
	local forms = {}
	for k = #list, 1, -1 do
		local plain, rich, shown = "Level ups: ", "Level ups: ", {}
		for i = 1, k do
			local e = list[i]
			local sep = (i == 1) and "" or (list[i - 1].Ready and " " or ", ")
			local head = e.Name .. " Lv " .. e.Level
			plain = plain .. sep .. head .. (e.Ready and ", ready to evolve!" or "")
			rich = rich .. sep .. esc(head) .. (e.Ready and (", " .. open .. "ready to evolve!</font>") or "")
			if e.Ready then
				shown[#shown + 1] = e.Name
			end
		end
		if k < #list then
			local more = (list[k].Ready and " +" or ", +") .. (#list - k) .. " more"
			plain, rich = plain .. more, rich .. more
		end
		forms[#forms + 1] = { Plain = plain, Rich = rich, Shown = shown }
	end
	return { forms[1].Plain, false, "LevelUps", "up", Forms = forms, Ready = ready }
end

-- (held calls C21) the ready pets a card did not name whole go to NotifyController's one local toast after the fight's
-- screens have closed (`key`: the card; a later build of the same card replaces its list)
function Hud.ReportReady(all, shown, key)
	local seen, rest = {}, {}
	for _, n in ipairs(shown or {}) do
		seen[n] = true
	end
	for _, n in ipairs(all or {}) do
		if not seen[n] then
			rest[#rest + 1] = n
		end
	end
	if Mods.NotifyC == nil then
		Mods.NotifyC = optional(script.Parent, "NotifyController") or false
	end
	if Mods.NotifyC and type(Mods.NotifyC.ReadyAfterFight) == "function" then
		pcall(Mods.NotifyC.ReadyAfterFight, rest, key or "Battle")
	end
end

-- the ready pets an End names (Rewards.Run.Ups, a lost run's Rewards.Pets) -> { name, ... }
function Hud.ReadyNames(payload)
	local rw = type(payload) == "table" and type(payload.Rewards) == "table" and payload.Rewards or {}
	local out = {}
	local run = type(rw.Run) == "table" and rw.Run or nil
	for _, u in ipairs(run and type(run.Ups) == "table" and run.Ups or {}) do
		if type(u) == "table" and u.Ready == true and u.Name ~= nil then
			out[#out + 1] = tostring(u.Name)
		end
	end
	for _, p in ipairs(type(rw.Pets) == "table" and rw.Pets or {}) do
		if type(p) == "table" and p.Ready == true then
			local name = tostring(p.PetId or p.Key or "?")
			if PetCatalog and PetCatalog.Get then
				local ok, d = pcall(PetCatalog.Get, p.PetId or p.Key)
				if ok and type(d) == "table" and d.Name then
					name = d.Name
				end
			end
			out[#out + 1] = name
		end
	end
	return out
end

-- (Pitch 2 item 02 B) THE result template, the one body of every end card: the head band in M.color with its icon and word
-- (Head), the mode - reason line (Reason), the stat rows (Stats: a label, the value right-aligned, a green tick each), the
-- equal reward chips (Chips), the notes (what pays nothing in the muted ink), OK across the whole inside width (OkButton)
-- with its lip in five parts (the auto-close timer). Built into `body` at the card's width; every part is tagged
-- ResultPart and the last build's parts go first. DungeonController's End card is built by it too
-- (BattleController.ResultTemplate). opts: W (design px), F (the card's scale on the screen: the readability floor and the
-- 44 px touch pad), Compact (a phone), Landscape, Cols (stat columns; default: two on a phone card 440 wide inside),
-- NoReason (no reason line: a landscape phone's End card where it has no room), OnOk.
-- (held-calls I2 cards) opts.Actions: the restart row in OK's place and height instead of OK (Hud.BuildResultRow; no
-- opts.Actions: today's OK, unchanged)
-- -> { H = the content's height (the caller adds its lip), Ok, Segs = OK's five lip parts, ReasonRow = the reason line + gap,
--    Actions = the row's handle (opts.Actions only; Ok nil then) }
function Hud.BuildResult(body, M, opts)
	for _, c in ipairs(body:GetChildren()) do
		if c:GetAttribute("ResultPart") then
			c:Destroy()
		end
	end
	local w = floor(opts.W)
	local compact, landscape = opts.Compact == true, opts.Landscape == true
	local P = K.PAD
	local inner = w - 2 * P
	local fpx = math.ceil(Hud.FloorPx() / max(0.05, opts.F or 1) - 1e-6)
	local function px(n)
		return max(n, fpx)
	end
	local function part(inst)
		inst:SetAttribute("ResultPart", true)
		return inst
	end
	-- the head band: the result's colour on its 4 px lip, the icon and the word centred together
	local headH = landscape and 44 or 52 -- (a landscape phone: a lower head, rows, chips and OK, the card ends above RUN)
	local ink = (M.color == SIGN.Grass) and SIGN.OnGrass or KB.Ink
	local head = part(make("Frame", { Name = "Head", BackgroundColor3 = M.color, BorderSizePixel = 0, Size = UDim2.fromOffset(w, headH), ZIndex = 2 }, body))
	make("Frame", { Name = "Lip", BackgroundColor3 = Theme.SignLipOf and Theme.SignLipOf(M.color) or KB.Edge, BorderSizePixel = 0, Position = UDim2.fromOffset(0, headH - 4), Size = UDim2.fromOffset(w, 4), ZIndex = 2 }, head)
	local title = Theme.StyleTitle(label(head, "", "Title", 30, { Name = "Title", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }), "Section")
	title.TextColor3 = ink
	local iconPx = 27
	local tw = Hud.FitLine(title, M.title, px(compact and 26 or 30), px(20), inner - iconPx - 8)
	local gx = floor((w - (iconPx + 8 + tw)) / 2)
	local icon = PixelIcon.New(head, M.icon, iconPx, ink)
	icon.Name = "Icon"
	icon.ZIndex = 3
	icon.Position = UDim2.fromOffset(gx, floor((headH - 4 - iconPx) / 2))
	title.Position = UDim2.fromOffset(gx + iconPx + 8, 0)
	-- (look review: the word's box was its measured width, and the drawn face ran 7% past it) the box runs to the card's
	-- inner right edge; the word, left-aligned, sits where it was measured
	title.Size = UDim2.fromOffset(max(tw + 4, w - P - (gx + iconPx + 8)), headH - 4)
	local y = headH + 8
	-- the mode - reason line (Body.Reason), centred, muted; as many lines (up to 3) as its width needs, 8% to spare
	local reasonRow = 0
	if M.sub ~= "" and opts.NoReason ~= true then
		local rpx = px(18)
		local lines = clamp(math.ceil(measureW(M.sub, "Heading", rpx) * 1.08 / max(1, inner)), 1, 3)
		local rh = lines * (rpx + 4) + 2
		part(label(body, M.sub, "Heading", rpx, { Name = "Reason", Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, rh), TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = lines > 1, TextColor3 = KB.Muted }))
		reasonRow = rh + 6
		y = y + reasonRow
	end
	-- the stat rows: one column (two on a wide phone card), 34 px each over a 2 px stone rule
	local cols = opts.Cols or ((compact and inner >= 440) and 2 or 1)
	local colGap = 14
	local colw = floor((inner - (cols - 1) * colGap) / cols)
	local rowH, ruleH = landscape and 30 or 34, 2
	local stats = part(make("Frame", { Name = "Stats", BackgroundTransparency = 1, Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, 1) }, body))
	local nRows = math.ceil(#M.stats / cols)
	for i, s in ipairs(M.stats) do
		local c, r = (i - 1) % cols, floor((i - 1) / cols)
		-- (P2 fix A look review r1: the ring's 3 stats in 2 columns left an empty cell) an odd last stat spans the line
		local colw = (cols > 1 and c == 0 and i == #M.stats) and inner or colw
		local row = make("Frame", { Name = "Stat_" .. s[1], BackgroundTransparency = 1, Position = UDim2.fromOffset(c * (colw + colGap), r * (rowH + ruleH)), Size = UDim2.fromOffset(colw, rowH + ruleH) }, stats)
		make("Frame", { Name = "Rule", BackgroundColor3 = SIGN.StoneLip, BorderSizePixel = 0, Position = UDim2.fromOffset(0, rowH), Size = UDim2.fromOffset(colw, ruleH) }, row)
		local ic = PixelIcon.New(row, s[2], 18, KB.Ink)
		ic.Name = "Icon"
		ic.Position = UDim2.fromOffset(0, floor((rowH - 18) / 2))
		-- the tick: a green kit block (26 drawn: 22 + its 2 px edge) with the check
		-- (playtest 2026-11-28 C9) not on a row the player did not achieve (s[5] false; a model without the field keeps it;
		-- the dungeon's End card sets it too, R.endModel); the value keeps its place either way
		local tick = make("Frame", { Name = "Tick", Visible = s[5] ~= false, BackgroundColor3 = SIGN.Grass, BorderSizePixel = 0, Position = UDim2.fromOffset(colw - 24, floor((rowH - 22) / 2)), Size = UDim2.fromOffset(22, 22) }, row)
		signEdge(tick, SIGN.GrassLip, 2)
		local ck = PixelIcon.New(tick, "check", 18, SIGN.OnGrass)
		ck.Name = "Check"
		ck.Position = UDim2.fromOffset(2, 2)
		local vpx = px(22)
		local val = label(row, "", "Display", vpx, { Name = "Value", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = KB.Ink })
		local valueRoom = colw - 24 - 30 - 8 - 60
		local vw = Hud.FitLine(val, s[4], vpx, px(18), valueRoom) + 4 -- (4 px to spare: a one-digit value reads tight)
		local lab = label(row, "", "Heading", px(18), { Name = "Label", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Muted })
		local lw = Hud.FitLine(lab, s[3], px(18), px(16), colw - 24 - 30 - 6 - vw - 12) + 4
		-- (look review: "Damage" and "34%" ran past their measured boxes) the free run between the label's end and the
		-- value's start is split in the middle: each box takes its half, the texts stay where they were measured
		local valueR = colw - 30 - 6
		local mid = floor(((24 + lw) + (valueR - vw)) / 2)
		lab.Position = UDim2.fromOffset(24, 0)
		lab.Size = UDim2.fromOffset(max(lw, mid - 2 - 24), rowH)
		val.Position = UDim2.fromOffset(min(valueR - vw, mid + 2), 0)
		val.Size = UDim2.fromOffset(valueR - min(valueR - vw, mid + 2), rowH)
	end
	stats.Size = UDim2.fromOffset(inner, max(1, nRows * (rowH + ruleH)))
	stats.Visible = #M.stats > 0
	if #M.stats > 0 then
		y = y + nRows * (rowH + ruleH) + 8
	end
	-- the reward chips: equal widths, three a row (two on a card under 360 inside); the number big with its 18 px icon, the
	-- word under it (a phone: none)
	local perRow = min(inner < 360 and 2 or 3, max(1, #M.chips))
	local chipGap = 8
	local cw = floor((inner - (perRow - 1) * chipGap) / perRow)
	local chipH = compact and (landscape and 40 or 44) or 74
	local chips = part(make("Frame", { Name = "Chips", BackgroundTransparency = 1, Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, 1) }, body))
	local chipRows = math.ceil(#M.chips / perRow)
	for i, c in ipairs(M.chips) do
		local col, r = (i - 1) % perRow, floor((i - 1) / perRow)
		local f = make("Frame", { Name = "Chip_" .. c[1], BackgroundColor3 = SIGN.Well, BorderSizePixel = 0, Position = UDim2.fromOffset(col * (cw + chipGap) + 2, r * (chipH + chipGap) + 2), Size = UDim2.fromOffset(cw - 4, chipH - 4) }, chips)
		signEdge(f, SIGN.WellEdge, 2)
		local fw = cw - 4
		local npx = px(compact and 22 or 26)
		local numL = label(f, "", "Display", npx, { Name = "Number", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink })
		local nw = Hud.FitLine(numL, c[3], npx, px(18), fw - 16 - 24) + 4
		local lineH = compact and (chipH - 4) or 34
		local nx = floor((fw - (18 + 6 + nw)) / 2)
		local ic = PixelIcon.New(f, c[2], 18, KB.Ink)
		ic.Name = "Icon"
		ic.Position = UDim2.fromOffset(nx, floor((lineH - 18) / 2) + (compact and 0 or 4))
		numL.Position = UDim2.fromOffset(nx + 24, compact and 0 or 4)
		numL.Size = UDim2.fromOffset(max(nw + 2, fw - 4 - (nx + 24)), lineH) -- (to the chip's inner right: room for the drawn face)
		if not compact then
			local word = label(f, "", "Heading", px(18), { Name = "Label", TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = KB.Muted })
			local ww = min(fw - 4, Hud.FitLine(word, c[4], px(18), px(16), fw - 12) + 8) -- (8 px to spare: a short word reads tight at 0.8)
			word.Position = UDim2.fromOffset(floor((fw - ww) / 2), 38)
			word.Size = UDim2.fromOffset(ww, 26)
		end
	end
	chips.Size = UDim2.fromOffset(inner, max(1, chipRows * chipH + max(0, chipRows - 1) * chipGap))
	chips.Visible = #M.chips > 0
	if #M.chips > 0 then
		y = y + chipRows * chipH + max(0, chipRows - 1) * chipGap + 8
	end
	-- the notes: a line each, its pixel icon before it (a line that pays nothing in the muted ink, no icon); a note may carry
	-- its own name (the dungeon's FirstClear / Unlocked)
	for i, n in ipairs(M.notes) do
		local npx = px(18)
		local text, rich = n[1], false
		local lines = ((measureW(n[1], "Body", npx) + 28) * 1.08 > inner) and 2 or 1
		if type(n.Forms) == "table" and n.Forms[1] then
			-- (held calls C21) the "Level ups:" row: the longest of its forms that fits two lines (the icon's room kept), never
			-- cut with "..."; the ready pets it does not name whole get the one toast after the fight (Hud.ReportReady)
			local room = inner - 28 -- (the icon's room; measureW keeps its 4% spare)
			local pick = n.Forms[#n.Forms]
			for _, f in ipairs(n.Forms) do
				if Hud.WrapLines(f.Plain, "Body", npx, room) <= 2 then
					pick = f
					break
				end
			end
			text, rich = pick.Rich, true
			lines = min(2, Hud.WrapLines(pick.Plain, "Body", npx, room))
			Hud.ReportReady(n.Ready, pick.Shown, opts.ReadyKey or "BattleResult")
		end
		local nh = lines * (npx + 4) + 2
		local l = part(label(body, text, "Body", npx, { Name = n[3] or ("Note" .. i), Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, nh), TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = lines > 1, RichText = rich, TextColor3 = n[2] and KB.Muted or KB.Ink }))
		local ic = not n[2] and (n[4] or Hud.RewardIcon(n[1]))
		if ic then
			PixelIcon.Lead(l, ic)
		end
		y = y + nh + 4
	end
	-- OK: the card's one green action across its whole inside width; its lip in five parts is the auto-close timer
	local okH = compact and (landscape and 40 or 44) or 50
	if type(opts.Actions) == "table" then
		-- (held-calls I2 cards) the restart row in OK's box, at OK's height (Hud.BuildResultRow); the card keeps its height
		local row = Hud.BuildResultRow(body, opts.Actions, { X = P, Y = y, W = inner, H = okH, F = opts.F or 1 })
		y = y + okH + P
		if y % 2 == 1 then
			y = y + 1
		end
		Hud.FixText(body, opts.F or 1)
		return { H = y, Ok = nil, Segs = row.segs, ReasonRow = reasonRow, Actions = row }
	end
	local ok = make("TextButton", { Name = "OkButton", Text = "OK", Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, okH), AutoButtonColor = false }, body)
	Theme.Style(ok, "Button", { Size = 22 })
	make("UIPadding", { Name = "LipPad", PaddingBottom = UDim.new(0, K.PLANK_LIP) }, ok)
	signBlock(ok, SIGN.Grass, SIGN.Grass, SIGN.OnGrass, K.PLANK_LIP, 2)
	local function press()
		if type(opts.OnOk) == "function" then
			opts.OnOk()
		end
	end
	ok.Activated:Connect(press)
	part(ok)
	-- (look review: OK was 32 px tall on a landscape phone) a thumb's 44 screen px: a clear hit pad (HitFor) centred on OK,
	-- over it, as LEAVE's; the plank keeps the pitch's height
	local hit = math.ceil(44 / max(0.05, opts.F or 1) - 1e-6)
	if okH < hit then
		local pad = make("TextButton", { Name = "OkHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = ok.ZIndex + 1,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, floor(K.PLANK_LIP / 2)), Size = UDim2.new(1, 0, 0, hit) }, ok)
		pad:SetAttribute("HitFor", "OkButton")
		pad.Activated:Connect(press)
	end
	local lip = ok:FindFirstChild("Lip")
	local segs = {}
	if lip then
		local gap = 2
		local segW = floor((inner - 4 * gap) / 5)
		for i = 1, 5 do
			local sx = (i - 1) * (segW + gap)
			local sw = (i == 5) and (inner - sx) or segW
			segs[i] = make("Frame", { Name = "Seg" .. i, BackgroundColor3 = SIGN.GrassLip, BorderSizePixel = 0, Position = UDim2.fromOffset(sx, 0), Size = UDim2.new(0, sw, 1, 0), ZIndex = lip.ZIndex }, lip)
		end
	end
	y = y + okH + P
	if y % 2 == 1 then
		y = y + 1 -- (an even height: the wide screen's card is centred on its middle, on whole px)
	end
	Hud.FixText(body, opts.F or 1)
	return { H = y, Ok = ok, Segs = segs, ReasonRow = reasonRow }
end

-- (Pitch 2 item 02 B) the five lip parts of a template's OK lit for `frac` of the time left (the first k lit, the dark
-- grass; the rest gone into the face); `t` = { segs, count, lit } (the last lit count, so a repaint only on a change)
function Hud.PaintTimer(t, frac)
	if not t or not t.segs then
		return
	end
	local k = math.ceil(clamp(frac, 0, 1) * t.count - 1e-6)
	if k == t.lit then
		return
	end
	t.lit = k
	for i, s in ipairs(t.segs) do
		-- (held-calls I2 cards) a restart row's timer (Hud.BuildResultRow): a piece knows its part and its plank's colours
		local part, c = t.part and t.part[s] or i, t.colors and t.colors[s]
		s.BackgroundColor3 = (part <= k) and (c and c[1] or SIGN.GrassLip) or (c and c[2] or SIGN.Grass)
	end
end

-- (held-calls I2 cards, PLAN_hc-cards_I2cards.md D-C1 to D-C4, D-C8) the kit's plank looks by kind: { face, lip, ink }
Hud.PLANK_LOOK = {
	stone = function()
		return KB.Face, SIGN.StoneLip, KB.Ink
	end,
	green = function()
		return SIGN.Grass, SIGN.GrassLip, SIGN.OnGrass
	end,
	locked = function()
		return KB.Well, SIGN.WellEdge, KB.Muted
	end,
}

-- (held-calls I2 cards) one item's words by the ladder (D-C8): 1 the full words on one line at 22 / 20 / 18; 2 the full
-- words on two lines at 18 (a row 40 design tall or more); 3 the short form on one line at 18; 4 the short form on two
-- lines. Never cut, never under 18 design (the floor above it). -> text, size, lines, rung (5: nothing fits)
function Hud.FitWords(it, room, h, fpx)
	local function px(n)
		return max(n, fpx)
	end
	local role = it.Line and "Heading" or "Button"
	for _, s in ipairs({ 22, 20, 18 }) do
		if measureW(it.Text, role, px(s)) <= room then
			return it.Text, px(s), 1, 1
		end
	end
	local two = h >= 40
	if two and Hud.WrapLines(it.Text, role, px(18), room) <= 2 and measureW((it.Text:match("^(%S+)")) or "", role, px(18)) <= room then
		return it.Text, px(18), 2, 2
	end
	local short = it.Short or it.Text
	if measureW(short, role, px(18)) <= room then
		return short, px(18), 1, 3
	end
	if two and Hud.WrapLines(short, role, px(18), room) <= 2 then
		return short, px(18), 2, 4
	end
	return short, px(18), 2, 5
end

-- (held-calls I2 cards) paints one plank of a restart row in its kind's look (and its timer pieces' colours)
function Hud.PaintPlank(handle, name, kind)
	local b = handle.Items[name]
	if not b or handle.Kinds[name] == kind then
		return
	end
	handle.Kinds[name] = kind
	local face, lip, ink = Hud.PLANK_LOOK[kind]()
	signBlock(b, face, handle.Timer and face or lip, ink, K.PLANK_LIP, K.PLANK_EDGE)
	b:SetAttribute("Kind", kind)
	b:SetAttribute("Disabled", kind == "locked")
	for _, s in ipairs(handle.segs) do
		if s.Parent and s.Parent.Parent == b then
			handle.colors[s] = { lip, face }
		end
	end
	handle.lit = -1
end

-- (held-calls I2 cards, PLAN_hc-cards_I2cards.md 3.1) the restart row in OK's box (g = { X, Y, W, H, F }): A.Items, left
-- to right, each { Name, Text, Short, Kind = "stone" | "green" | "locked", Fixed (as wide as its words, 100 at least), Line
-- (a TextLabel, Muted: the muted ink), OnPress }; the last item fills the rest. The kit's planks (K.PLANK_EDGE / K.PLANK_LIP),
-- edge to edge as the kit's Ready | Leave; each under 44 screen px gets its clear <Name>Hit pad (HitFor). A.Timer: one
-- 5-part timer across the row's lips (D-C4: part i covers the i-th fifth of the row, each plank's Lip holds its pieces,
-- Seg<i>). -> the handle: { Frame, Items, Kinds, Lines, Rung, segs, count, lit, part, colors, Timer } (PaintResultTimer /
-- PaintResultActions take it)
function Hud.BuildResultRow(body, A, g)
	local f = max(0.05, g.F or 1)
	local fpx = math.ceil(Hud.FloorPx() / f - 1e-6)
	local frame = make("Frame", { Name = "Actions", BackgroundTransparency = 1, Position = UDim2.fromOffset(g.X, g.Y), Size = UDim2.fromOffset(g.W, g.H) }, body)
	frame:SetAttribute("ResultPart", true)
	local handle = { Frame = frame, Items = {}, Kinds = {}, Lines = {}, Rung = 1, segs = {}, count = 5, lit = -1, part = {}, colors = {}, Timer = A.Timer == true }
	local edge = K.PLANK_EDGE
	local gap = 2 * edge
	local items = type(A.Items) == "table" and A.Items or {}
	local widths, used = {}, 0
	for i, it in ipairs(items) do
		if it.Fixed and i < #items then
			widths[i] = max(100, measureW(it.Text, "Button", max(22, fpx)) + 32)
			used = used + widths[i] + gap
		end
	end
	widths[#items] = max(1, g.W - 2 * edge - used)
	local hit = math.ceil(44 / f - 1e-6)
	local x = edge
	for i, it in ipairs(items) do
		local w = widths[i] or 1
		local room = w - (it.Line and 8 or 16)
		local text, size, lines, rung = Hud.FitWords(it, room, it.Line and g.H or (g.H - K.PLANK_LIP), fpx) -- (a plank's words sit on its face)
		handle.Rung = max(handle.Rung, rung)
		if it.Line then
			-- (c4) two lines get a box as tall as they are, about the face's centre (inside the row's g.H)
			local faceH = g.H - K.PLANK_LIP
			local lineH = (lines > 1) and min(g.H, max(faceH, math.ceil(lines * size) + 2)) or faceH
			local l = label(frame, text, "Heading", size, { Name = it.Name, Position = UDim2.fromOffset(x, floor((faceH - lineH) / 2)), Size = UDim2.fromOffset(w, lineH),
				TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = lines > 1, TextColor3 = it.Muted and KB.Muted or KB.Ink })
			l:SetAttribute("FitRung", rung)
			handle.Lines[it.Name] = l
		else
			local b = make("TextButton", { Name = it.Name, Text = text, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, g.H), AutoButtonColor = false,
				TextWrapped = lines > 1 }, frame)
			Theme.Style(b, "Button", { Size = size })
			b.TextSize = size
			b.TextWrapped = lines > 1
			make("UIPadding", { Name = "LipPad", PaddingBottom = UDim.new(0, K.PLANK_LIP) }, b)
			b:SetAttribute("FitRung", rung)
			handle.Items[it.Name] = b
			local function press()
				if b:GetAttribute("Disabled") ~= true and type(it.OnPress) == "function" then
					it.OnPress()
				end
			end
			b.Activated:Connect(press)
			if g.H < hit then
				local pad = make("TextButton", { Name = it.Name .. "Hit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = b.ZIndex + 1,
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, floor(K.PLANK_LIP / 2)), Size = UDim2.new(1, 0, 0, hit) }, b)
				pad:SetAttribute("HitFor", it.Name)
				pad.Activated:Connect(press)
			end
			local face, lip, ink = Hud.PLANK_LOOK[it.Kind or "stone"]()
			signBlock(b, face, handle.Timer and face or lip, ink, K.PLANK_LIP, K.PLANK_EDGE)
			b:SetAttribute("Kind", it.Kind or "stone")
			b:SetAttribute("Disabled", it.Kind == "locked")
			handle.Kinds[it.Name] = it.Kind or "stone"
			local lipF = b:FindFirstChild("Lip")
			if lipF and handle.Timer then
				-- the row's five parts (2 px apart over the row's inside width, OK's rule) cut at this plank's ends
				local R = g.W
				local segW = floor((R - 4 * 2) / 5)
				for k = 1, 5 do
					local a = (k - 1) * (segW + 2)
					local e = (k == 5) and R or (a + segW)
					local s0, s1 = max(a, x), min(e, x + w)
					if s1 - s0 > 0 then
						local seg = make("Frame", { Name = "Seg" .. k, BackgroundColor3 = lip, BorderSizePixel = 0, Position = UDim2.fromOffset(s0 - x, 0), Size = UDim2.new(0, s1 - s0, 1, 0),
							ZIndex = lipF.ZIndex }, lipF)
						handle.segs[#handle.segs + 1] = seg
						handle.part[seg] = k
						handle.colors[seg] = { lip, face }
					end
				end
			end
		end
		x = x + w + gap
	end
	frame:SetAttribute("FitRung", handle.Rung)
	return handle
end

-- (held-calls I2 cards) a restart row's state in place (no rebuild): state.Locked = { [name] = true } paints those
-- planks in the locked look (the rest in their built kind), state.Line = { [name] = text } sets a line's words
function Hud.PaintResultRow(handle, state)
	if type(handle) ~= "table" or type(handle.Items) ~= "table" then
		return
	end
	state = state or {}
	handle.Base = handle.Base or {}
	for name, kind in pairs(handle.Kinds) do
		handle.Base[name] = handle.Base[name] or kind
	end
	for name in pairs(handle.Items) do
		local want = (type(state.Locked) == "table" and state.Locked[name]) and "locked" or handle.Base[name]
		Hud.PaintPlank(handle, name, want)
	end
	for name, text in pairs(type(state.Line) == "table" and state.Line or {}) do
		local l = handle.Lines[name]
		if l and l.Text ~= text then
			setText(l, text)
		end
	end
end

-- (Pitch 2 item 02 B, look review round 1) the touch buttons a phone's result card keeps off, as design px boxes { X, Y, R, B }
-- in our gui: the game's RUN and DASH (MovementController.MobileLayout, screen px from the bottom) and Roblox's jump
-- button; none without touch
function Hud.TouchBoxes(m)
	local out = {}
	if not m.Touch then
		return out
	end
	local f = max(0.05, m.F)
	local rects = Hud.TouchRects(m)
	for _, key in ipairs({ "dash", "run", "jump" }) do
		local r = rects[key]
		if type(r) == "table" and tonumber(r[1]) and tonumber(r[4]) then
			out[#out + 1] = { Name = key, X = r[1] / f, R = r[3] / f, Y = (m.VY - r[4] - m.Inset) / f, B = (m.VY - r[2] - m.Inset) / f }
		end
	end
	return out
end

-- (Pitch 2 item 02 B, look review round 1) a phone's place for the result card -> left, top (design px). A landscape phone:
-- the pitch's top middle (844x390: x 222, y 62), under the top-right stack only where the card reaches it (else left of it),
-- then slid left of / ended above a touch button it would lie on (the right edge put the card on DASH and RUN's top). A
-- portrait phone: the top right, under the top-right stack (the menu column steps aside where the card covers it).
-- (playtest 2026-11-28 C33) -> a 4th value, the width that clears a touch button the card can go neither left of nor
-- above (640x360: the RUN OVER card on RUN): the card at the left limit, Hud.ShowResult narrows it to that width
function Hud.ResultSpot(m, w, h, landscape)
	local gap = 8
	local stackBottom, stackLeft = Hud.TopRightBottom(m)
	local x, y, fitW
	local corner = false
	if landscape then
		local menuRight = Hud.MenuRight(m)
		local lo = (menuRight > 0) and (menuRight + gap) or gap
		x = max(lo, floor((m.W - w) / 2))
		y = 6
		if stackBottom > 0 and (stackLeft == nil or x + w + gap > stackLeft) then
			if stackLeft and floor(stackLeft - gap - w) >= lo then
				x = floor(stackLeft - gap - w)
			else
				y = stackBottom + gap
			end
		end
		for _, r in ipairs(Hud.TouchBoxes(m)) do
			if x < r.R + gap and r.X < x + w + gap and y < r.B + gap and r.Y < y + h + gap then
				local lx = floor(r.X - gap - w)
				if lx >= lo then
					x = lx
				else
					y = max(6, floor(r.Y - gap - h))
					if y + h + gap > r.Y then -- (C33) still on it
						x = lo
						fitW = min(fitW or math.huge, floor(r.X - gap - lo))
					end
				end
			end
		end
	else
		x = floor(m.W - math.ceil(8 / max(0.05, m.F)) - w) -- (8 screen px from the right edge)
		y = max(6, stackBottom > 0 and (stackBottom + 8) or 6)
		-- (P2 fix A: a battle's narrow stack of three strips started the card at 131, its foot over the screen's centre at
		-- 390 x 844) where under the stack the card would reach the centre, it takes the corner and the strips step aside
		-- while it is up (HudController.SetCurrencyHidden "BattleResult", as a phone's dungeon End card does; Hud.ShowResult)
		-- (weighed with the strips' bottom as the HUD laid them out, shown or stepped aside, so their step aside never
		-- turns the choice round on the next relayout)
		local held = Hud.HudAttr("TopRightBottom")
		local under = max(stackBottom, held and held / max(0.05, m.F) or 0)
		if (max(y, under + 8) + h) * m.F + m.Inset > m.VY / 2 then
			y = 6
			corner = true
		end
	end
	if y + h > m.H - 8 then
		y = max(6, floor(m.H - 8 - h))
	end
	return x, y, corner, fitW
end

-- (P2 fix A) the HUD's currency strips step aside while a portrait phone's result card takes the corner (Hud.ResultSpot)
function Hud.SetStripsAside(on)
	Hud.HoldStrips("BattleResult", on)
end

-- (P2 fix A r1) the HUD's currency strips held aside by `owner` (HudController.SetCurrencyHidden): "BattleResult" (the
-- result card's corner), "BattleKeys" (a short portrait phone's fight: under the boss strip they lay on DASH / TARGET),
-- "BattleList" (P2 fix round C: under the boss strip they pushed the enemy list into the centre band, Hud.StripsPushList)
function Hud.HoldStrips(owner, on)
	on = on == true
	Hud.stripHolds = Hud.stripHolds or {}
	if (Hud.stripHolds[owner] == true) == on then
		return
	end
	Hud.stripHolds[owner] = on or nil
	Hud.stripsAside = Hud.stripHolds.BattleResult == true
	if Mods.HudCtl == nil then
		Mods.HudCtl = optional(script.Parent, "HudController") or false
	end
	local hc = Mods.HudCtl
	if hc and type(hc.SetCurrencyHidden) == "function" then
		pcall(hc.SetCurrencyHidden, owner, on)
	end
end

-- (held calls I11, the owner's note "too much on phone screen", owner decision 2) whether the HUD's currency strips (the
-- wallet) step aside for this battle: the player's own Raid or Dungeon fight (not a spectator's), the whole fight and
-- between its rounds, on a phone (touch; a portrait phone 500 px wide or less, or a short landscape one:
-- NeonKit.ShortLandscape) in both orientations. Tablets and PCs keep the wallet; the Ring and the Duel keep it. The hold
-- is let go where the HUD closes (Hud.Rebuild with no battle, Hud.SetVisible(false))
function Hud.WalletAway(B, m)
	if not (B and m and m.Touch) or B.Spectator then
		return false
	end
	if B.Mode ~= "Raid" and B.Mode ~= "Dungeon" then
		return false
	end
	local NK = Mods.NeonKit
	local short = NK and type(NK.ShortLandscape) == "function" and NK.ShortLandscape(m.VX, m.VY)
	return short == true or (m.VX < m.VY and m.VX <= 500)
end

-- (P2 fix A r1) whether the HUD's currency strips, as the HUD laid them out (shown or held aside: TopRightLeft /
-- TopRightBottom), reach an action key on a portrait phone (360 x 640 under the boss strip: DASH, TARGET)
function Hud.StripsOnKeys(m)
	local left, bottom = Hud.HudAttr("TopRightLeft"), Hud.HudAttr("TopRightBottom")
	if not (left and bottom and left > 0 and bottom > 0) then
		return false
	end
	local f = max(0.05, m.F)
	local x0, y1 = left / f, bottom / f
	for _, k in ipairs(Hud.KeyBoxes(m)) do
		if k.X1 > x0 and k.Y0 < y1 + 4 then
			return true
		end
	end
	return false
end

-- (P2 fix round C) whether the HUD's currency strips, as the HUD laid them out (shown or held aside), push the enemy list's
-- first row into the centre band under the boss strip (Hud.BandTop: 390 x 844 with a player's three strips), while from
-- topY (right under the boss strip) it would end above the band
function Hud.StripsPushList(B, m, topY)
	if #Hud.EnemyList(B) == 0 then
		return false
	end
	local left, bottom = Hud.HudAttr("TopRightLeft"), Hud.HudAttr("TopRightBottom")
	if not (left and bottom and left > 0 and bottom > 0) then
		return false
	end
	local rowH = m.Compact and K.ROW_H_COMPACT or K.ROW_H
	local band = Hud.BandTop(m)
	return math.ceil(bottom / max(0.05, m.F)) + 6 + rowH > band and topY + rowH <= band
end

function Hud.ShowResult(B, payload)
	if not Hud.Ensure() then
		return
	end
	local m = Hud.Metrics()
	local res = Hud.result
	local body = res:FindFirstChild("Body") or res
	local M = Hud.ResultModel(B, payload)
	local card = Hud.resultCard
	if card and card.SetColor then
		pcall(card.SetColor, SIGN.StoneLip) -- (the head carries the result's colour; the card's lip is the stone one)
	end
	local compact = m.Compact
	local landscape = compact and m.Landscape
	local w = K.RESULT_W
	if landscape then
		w = min(500, floor(m.W / 2 - 16)) -- (the pitch's phone card, 500 wide where it fits)
	elseif compact then
		w = min(K.RESULT_W, m.W - 16)
	end
	w = floor(w)
	local built, h
	local noReason = false
	local function build()
		built = Hud.BuildResult(body, M, { W = w, F = m.F, Compact = compact, Landscape = landscape, NoReason = noReason, OnOk = function()
			Hud.HideResult()
		end })
		h = built.H + K.PLANK_LIP
	end
	build()
	if landscape then
		-- (playtest 2026-11-28 C33) a card that can go neither left of nor above a touch button (the RUN OVER card on RUN
		-- at 640x360) is narrowed to end before it (not under K.RESULT_MIN_W)
		-- (C33 review) only to a form that ends on the screen (its highest top 6, 8 px clear of the foot: Hud.ResultSpot): a
		-- narrower card is taller (the raid win's reason wrapped to two lines and its card ran past 640x360's foot, OK's
		-- timer lip off it), so it drops the reason line where only that fits (the dungeon End card's rule, NoReason), else
		-- it keeps its width
		local _, _, _, fitW = Hud.ResultSpot(m, w, h, landscape)
		if fitW and fitW < w and fitW >= K.RESULT_MIN_W then
			local fullW = w
			w = fitW
			build()
			if 6 + h > m.H - 8 then
				noReason = true
				build()
			end
			if 6 + h > m.H - 8 then
				w, noReason = fullW, false
				build()
			end
		end
	end
	Hud.resultTimer = { segs = built.Segs, count = 5, lit = -1 }
	Hud.SetResultTimer(1)
	res.Size = UDim2.fromOffset(w, h)
	Hud.SetTopReserve(nil) -- (P2 fix A) the boss strip goes with the fight: the HUD's strips back at the top first
	local top = Hud.TopRightBottom(m)
	local left, cardTop
	if compact then
		-- a phone: the pitch's top middle on a landscape phone, the top right on a portrait one (Hud.ResultSpot)
		-- (DailyController hides its Gift block while this card is up: BattleController.IsOpen)
		local corner
		left, cardTop, corner = Hud.ResultSpot(m, w, h, landscape)
		Hud.SetStripsAside(corner)
		res.AnchorPoint = Vector2.new(0, 0)
		res.Position = UDim2.fromOffset(left, cardTop)
	else
		-- a wide screen: the right edge, its middle (the pitch's place), under the top-right stack
		Hud.SetStripsAside(false)
		local cy = max(floor(m.H / 2), (top > 0 and top + 8 or K.EDGE) + h / 2)
		cy = min(cy, m.H - K.EDGE - h / 2)
		res.AnchorPoint = Vector2.new(1, 0.5)
		res.Position = UDim2.new(1, -K.EDGE, 0, floor(cy))
		left, cardTop = m.W - K.EDGE - w, floor(cy) - h / 2
	end
	-- (LOOK-ui2: at 390x844 the Pets, Index and Home tiles covered the card's left 37 px) where the card would lie on the menu
	-- column, the column steps aside while it is up (Hud.HideResult brings it back); where the card clears it, it stays
	local col = Hud.MenuBox(m)
	local covers = false
	if col and compact then
		covers = col.Right + 8 > left and col.Left < left + w + 8 and col.Bottom > cardTop and col.Top < cardTop + h
	end
	res.Visible = true
	Hud.FixText(res, m.F)
	Ring.HideNext()
	Hud.top.Visible = false
	Hud.team.Visible = false
	Hud.cmd.Visible = false
	Hud.enemies.Visible = false
	Hud.teamPlace = nil
	Hud.SetMenuHidden(covers)
	Hud.SetVitalsHidden(false)
	-- (Pitch 2 item 02 B) a phone's card where it would lie on the vitals card (a landscape phone: the pitch's card and the
	-- vitals card cannot both fit): the vitals card steps aside while the result is up (owner "Result"), back the moment
	-- the card closes (Hud.HideResult); anywhere else it is back with the card
	local onVitals = false
	if compact then
		local v = (CheerUp.HudLayout() or {}).VitalsSlot
		if v then
			local f = m.F
			local x0, y0 = left * f, cardTop * f
			local x1, y1 = (left + w) * f, (cardTop + h) * f
			onVitals = x0 < v.X + v.W and v.X < x1 and y0 < v.Y + v.H and v.Y < y1
		end
	end
	Hud.SetVitalsHeld("Result", onVitals)
	Leave.Place(m, nil, false)
	CheerUp.Place(m, nil, false)
	Retreat.Place(m, nil, false)
	AreaWarn.Hide()
	local keep = St.result and St.result.payload == payload and St.result.t0 -- a relayout (rotation) keeps the timer
	St.result = { t0 = keep or os.clock(), dur = K.RESULT_SECONDS, battle = B, payload = payload }
	Me.MouseHold("BattleResult", true) -- the cursor is free for the card's OK
	BattleController._wake()
end

-- (Pitch 2 item 02 B) OK's lip: the first k of its five parts lit (the dark grass), the rest gone into the face
function Hud.SetResultTimer(frac)
	Hud.PaintTimer(Hud.resultTimer, frac)
end

function Hud.RewardLines(B, rw)
	local lines = {}
	local tokens = num(rw.Tokens, 0)
	if tokens > 0 then
		lines[#lines + 1] = { "+" .. Theme.Short(tokens) .. " Tokens", Theme.Currency.Tokens.Color }
	end
	local gems = num(rw.Gems, 0)
	if gems > 0 then
		lines[#lines + 1] = { "+" .. Theme.Short(gems) .. " Gems", Theme.Currency.Gems.Color }
	end
	local cash = num(rw.Cash, 0)
	if cash > 0 then
		lines[#lines + 1] = { "+$" .. Theme.Short(cash) .. " Cash", Theme.Currency.Cash and Theme.Currency.Cash.Color or COLORS.Mine }
	end
	if rw.Practice == true then
		lines[#lines + 1] = { "Practice duel: no rewards", COLORS.Weak }
	end
	local trophies = num(rw.Trophies, 0)
	if trophies ~= 0 or (B.Mode == "Duel" and rw.Practice ~= true and rw.Void ~= true) then
		lines[#lines + 1] = { (trophies >= 0 and "+" or "") .. tostring(trophies) .. " Trophies", trophies >= 0 and COLORS.Gold or COLORS.Enemy }
	end
	local xp = num(rw.Xp, 0)
	if xp > 0 then
		lines[#lines + 1] = { "+" .. Theme.Short(xp) .. " Pet XP", COLORS.Ally }
	end
	if rw.FirstClear == true then
		lines[#lines + 1] = { "First clear!", COLORS.Mine }
	end
	if rw.Tier == "None" then
		lines[#lines + 1] = { "No hits on the boss: no reward", COLORS.Weak }
	elseif rw.Tier == "Cooldown" then
		-- a boss raid won inside the 20 minute reward limit: nothing paid, the server says when
		local wait = num(rw.AgainIn, 0)
		lines[#lines + 1] = { string.format("Rewards again in %d:%02d", floor(wait / 60), wait % 60), COLORS.Weak }
	elseif rw.Tier then
		local share = num(rw.Share, 0)
		lines[#lines + 1] = { tostring(rw.Tier) .. " tier", COLORS.Gold }
		lines[#lines + 1] = { tostring(floor(share * 100 + 0.5)) .. "% of the damage", Color3.fromRGB(150, 110, 220) }
	end
	if rw.SatOut == true then
		-- a won raid with the pet back for over half of the team's time: the medal is paid, the Boss Raid pet roll is not (rw.Reason, the server's
		-- toast, says the long version)
		lines[#lines + 1] = { "Sat out over half the fight: no pet this time", COLORS.Weak }
	end
	if rw.EventPet then
		local name = tostring(rw.EventPet)
		if PetCatalog and PetCatalog.Get then
			local ok, d = pcall(PetCatalog.Get, rw.EventPet)
			if ok and type(d) == "table" and d.Name then
				name = d.Name
			end
		end
		lines[#lines + 1] = { "New pet: " .. name, Color3.fromRGB(236, 110, 170) }
	end
	local ups = num(rw.LevelUps, 0)
	if ups > 0 then
		lines[#lines + 1] = { ups == 1 and "1 level up!" or (ups .. " level ups!"), COLORS.Mine }
	end
	if rw.Double == true then
		lines[#lines + 1] = { "Double rewards", COLORS.Gold }
	end
	return lines
end

function Hud.HideResult()
	St.result = nil
	Hud.SetVitalsHeld("Result", false) -- (Pitch 2 item 02 B) the vitals card back with the card's close
	Hud.SetStripsAside(false) -- (P2 fix A) the strips back with it
	Me.MouseHold("BattleResult", false)
	if Hud.result then
		Hud.result.Visible = false
	end
	-- (LOOK-ui2) the menu column back (a phone kept it aside for the card), unless a fight holds the left edge again
	if not (Hud.team and Hud.team.Visible) then
		Hud.SetMenuHidden(false)
	end
	if not St.battle then
		Hud.SetVisible(false)
	end
end

-- (LOOK-ui2) a reward line's pixel icon (the End card's fact tags): by what the line pays; nil for a line that pays nothing
local REWARD_ICONS = {
	{ "Tokens", Config.Icons.Tokens }, { "Gems", "gem" }, { "Cash", Config.Icons.Cash }, { "Trophies", "trophy" },
	{ "Pet XP", "up" }, { "level up", "up" }, { "Rounds won", "crown" }, { "Best: round", "star" }, { "First clear", "star" },
	{ " tier", "crown" }, { "of the damage", "sword" }, { "New pet", "paw" }, { "Lives left", "heart" }, { "Floor ", "key" },
	{ "Double rewards", "sparkle" },
}
function Hud.RewardIcon(text)
	text = tostring(text or "")
	if text:find("no reward", 1, true) or text:find("Practice", 1, true) or text:find("Sat out", 1, true) or text:find("Rewards again", 1, true) then
		return nil
	end
	for _, pair in ipairs(REWARD_ICONS) do
		if text:find(pair[1], 1, true) then
			return pair[2]
		end
	end
	return nil
end

-- (LOOK-ui2) the lowest bottom edge of the HUD's top-right stack in our design px (the wallet's strips, the boost chips):
-- 0 when none sits in the top band's right half. (Pitch 2 item 02 B, look review) second: the stack's left edge (design
-- px), nil when there is none
function Hud.TopRightBottom(m)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return 0, nil
	end
	local f = max(0.05, m.F)
	local bottom, curLeft = Hud.CurrencyTop(m)
	local left = (bottom > 0 and curLeft and curLeft > 0) and curLeft or nil
	for _, spec in ipairs({ { "NimbusBoosts", "Chip_Cash" }, { "NimbusBoosts", "Chip_Xp" } }) do
		local g = pg:FindFirstChild(spec[1])
		local o = g and g:IsA("ScreenGui") and g.Enabled and g:FindFirstChild(spec[2], true)
		if o and o:IsA("GuiObject") and o.Visible and o.AbsoluteSize.X > 0 then
			local p, sz = o.AbsolutePosition, o.AbsoluteSize
			local dy = g.IgnoreGuiInset and -m.Inset or 0
			if p.Y + dy < m.VY * 0.3 and p.X > m.VX * 0.5 then
				bottom = max(bottom, math.ceil((p.Y + dy + sz.Y) / f))
				left = min(left or math.huge, floor(p.X / f))
			end
		end
	end
	return bottom, left
end

function Hud.UpdateResult(now)
	local r = St.result
	if not r then
		return
	end
	local p = (now - r.t0) / r.dur
	if p >= 1 then
		Hud.HideResult()
		return
	end
	Hud.SetResultTimer(1 - p)
end

function Hud.SetVisible(on)
	if not on then
		-- (quick wins, review round 1) the holds on other controllers are let go first, with or without the battle gui:
		-- a path that ever clears Hud.gui early can never leave the menu column or the player's HP card hidden
		Hud.SetMenuHidden(false)
		Hud.SetVitalsHidden(false)
		Hud.SetVitalsHeld("Result", false)
		Hud.SetTopReserve(nil) -- (P2 fix A) the HUD's strips back at the top
		Hud.SetStripsAside(false)
		Hud.HoldStrips("BattleKeys", false)
		Hud.HoldStrips("BattleList", false)
		Hud.HoldStrips("BattleWallet", false)
	end
	if not Hud.gui then
		return
	end
	if not on then
		Hud.top.Visible = false
		Hud.team.Visible = false
		Hud.cmd.Visible = false
		Hud.enemies.Visible = false
		Hud.teamPlace = nil
		if Hud.leave then
			Hud.leave.Visible = false
		end
		CheerUp.Place(Hud.m or {}, nil, false)
		Retreat.Place(Hud.m or {}, nil, false)
		AreaWarn.Hide()
	end
end

-- the menu column (MenuController) steps aside while the battle HUD holds the left edge
function Hud.SetMenuHidden(on)
	on = on == true
	if (Hud.menuHidden == true) == on then
		return
	end
	local module = script.Parent:FindFirstChild("MenuController")
	local ok, menu = pcall(function()
		return module and require(module)
	end)
	if ok and type(menu) == "table" and type(menu.SetColumnHidden) == "function" and pcall(menu.SetColumnHidden, on) then
		Hud.menuHidden = on
	elseif not on then
		Hud.menuHidden = false
	end
end

-- quick wins (win 4): a fighter's own HP / stamina card (HudController) steps aside for the fight on every screen; on a PC Cheer up! and
-- Retreat stand where it was before hc-hud2 (CheerUp.Layout). Our owner key is "Battle": another owner's hide (the Gifts window, "Daily") is never
-- released here, and HudController shows the card when the last owner lets go
-- (Pitch 2 item 02 B) a hide of the vitals card under another owner key ("Result": the phone's result card lies on it)
function Hud.SetVitalsHeld(owner, on)
	if Mods.HudCtl == nil then
		Mods.HudCtl = optional(script.Parent, "HudController") or false
	end
	local hc = Mods.HudCtl
	if hc and type(hc.SetVitalsHidden) == "function" then
		pcall(hc.SetVitalsHidden, owner, on == true)
	end
end

-- (P2 fix A, item 06 A) a portrait phone's boss fight: the top card is the pitch's strip across the top (Hud.Rebuild lays
-- it out first; the fighter card, the enemy list and the HUD's strips go under it)
function Hud.BandMode(B, m)
	-- (keys lane, look fixA r1 minor: the duel's one-row card dropped to the middle left at 390 x 844, between the helpers
	-- and the enemy list, and at 360 x 640 the list lay on the fighter card) a duel's card is placed as the raid's and the
	-- dungeon's: the strip across the top, the team and the list under it. (kit-b backlog 9: the Champion Ring's rounds and
	-- the trials fought as them kept the old card under the fighter card: at 360 x 640 enemy row 1 lay 15-18 px on the
	-- fighter card and 'Round 8' read 'Ro...' in a 40 px box, at 390 x 844 the card lay 37.6 px on the fighter card) the
	-- ring's card spans the top too
	return m.Compact == true and not m.Landscape and (Hud.BossUnit(B) ~= nil or B.Mode == "Duel" or B.Mode == "Ring")
end

-- (P2 fix A) whether the fighter's block (the card and its helpers), its top at y (design px) under the boss strip, ends
-- above the vitals slot's Cheer up! / Retreat stack (CheerUp.Place stands them on the slot's bottom edge, Retreat above).
-- extra: design px more under the block (look review r1: the enemy list's first row there, Hud.ListMinH)
function Hud.BandRoom(B, m, y, extra)
	local _, teamH = Hud.LayoutFighter(B, m)
	return y + (tonumber(teamH) or 0) + (tonumber(extra) or 0) <= Hud.StackTop(B, m)
end

-- (P2 fix A r1) the top (design px) of the vitals slot's Cheer up! / Retreat stack (stacked, the tallest it gets), the
-- screen's foot without a vitals card
function Hud.StackTop(B, m)
	if Hud.ThreeKeys(m) then
		-- (Pitch 2 item 1b) the three keys' layout: the team orders' row goes under the fighter's block (CheerUp.TeamSpots),
		-- which ends above Roblox's stick
		local f = max(0.05, m.F)
		local small = min(m.VX, m.VY) <= K.STICK_SMALL_PHONE
		local stickH = small and ((m.VY > m.VX) and K.STICK_H_TALL or K.STICK_H_WIDE) or K.STICK_H_LARGE
		local row = (CheerUp.Allowed(B) or Retreat.Allowed(B)) and (K.TEAM_KEY_H_PX + 10) / f or 0
		return m.H - (stickH + 6) / f - row -- (6 px off the stick's zone: no ink there to keep air from)
	end
	local v = CheerUp.Layout()
	if not v then
		return math.huge
	end
	local f = max(0.05, m.F)
	local h = K.CHEER_H
	if m.Touch then
		h = max(h, K.CHEER_TOUCH_PX / f)
	end
	local gap = K.CHEER_GAP_PX / f
	local stack = (CheerUp.Allowed(B) and (h + gap) or 0) + (Retreat.Allowed(B) and (h + gap) or 0)
	return (v.Y + v.H) / f - stack
end

-- (P2 fix A r1) the enemy list's first row and its "+n more" tag (design px), 0 without enemies
function Hud.ListMinH(B, m)
	local n = #Hud.EnemyList(B)
	if n == 0 then
		return 0
	end
	-- (keys look r5 c06) the tag under the first row keeps that row's air (Hud.LayoutEnemies: its bracket's)
	local air = Hud.ListAir(m, true)
	return (m.Compact and K.ROW_H_COMPACT or K.ROW_H) + ((n > 1) and (24 + air - K.ROW_GAP) or 0)
end

-- (keys look r5 c06: K.ROW_GAP's 6 design px left two rows' 2 px frames 0.8 px apart; the locked row's gold bracket, 4
-- design px out and its 3 px stroke (2 on a phone), lay 2.4-3 px on the next row's frame and on "+n more") design px
-- after an enemy row, to the next row or the "+n more" tag (under it or beside it): both 2 px frames (SignKit.Px: whole
-- screen px) and K.INK_AIR_PX of air; after the bracketed row its reach and stroke instead of its frame
function Hud.ListAir(m, bracket)
	local f = max(0.05, (m and m.F) or 1)
	local edge = SignKit.Px(K.SMALL_EDGE, f) * f
	if bracket then
		return 4 + Hud.Air(m, SignKit.Px(3, f) * f + edge + K.INK_AIR_PX)
	end
	return max(K.ROW_GAP, Hud.Air(m, 2 * edge + K.INK_AIR_PX))
end

-- (P2 fix A r1) whether the right column holds the enemy list's first row (and its "+n more" tag) from `top` (design px):
-- above the action keys under it (Hud.ClusterLayout, as Hud.LayoutEnemies weighs them) and clear of the fighter card,
-- whose block starts at y (at 360 x 640 the card reaches past the list's left edge)
-- (review C, I11: the approved I11_A) a portrait phone with the wallet away: the enemy list's row width and the fighter
-- card's width that let the list stand right of the card at its top, in the spot the wallet left; nil where the list
-- stands there at its own width already (the card narrowed beside it, keeping 208: 375 x 667 up) or the rows would be
-- under K.ROW_W_BESIDE_MIN. The gap between them: the card's shadow and K.CARD_GAP_PX, and the rows' target bracket's
-- reach (as the usual narrowing keeps)
function Hud.BesideRows(m, B)
	local f = max(0.05, m.F)
	local stroke = SignKit.Px(3, f)
	local keep = max(math.ceil((K.SHADOW_PX + K.CARD_GAP_PX) / f), math.ceil(stroke + SignKit.Px(Theme.Finish.Card, f) + 4 + stroke + 8 / f - 1e-6))
	local listX0 = m.W - K.EDGE - K.ROW_W_COMPACT
	if K.EDGE + K.FC_W_COMPACT + keep <= listX0 or listX0 - keep - K.EDGE >= 208 then
		return nil
	end
	local card = max(208, min(K.FC_W_COMPACT, floor(m.W - 2 * K.EDGE - keep - K.ROW_W_BESIDE)))
	-- (320 x 568: the 208 card read "Mallow Kitt...") the fighter's name whole on the card at the readability floor, its
	-- badge (and stars) on the caption's row (Hud.LayoutFighter): the card that much wider where the rows keep their MIN
	local fu = B and B.fighterId and B.units and B.units[B.fighterId]
	if fu and fu.name then
		local minSize = math.ceil(K.MIN_TEXT_PX / f)
		local nameFloor = max(minSize, 16)
		local lvText = fu.level and ("Lv " .. tostring(floor(fu.level))) or "Lv 100"
		local lvW = floor(textWidth(lvText, max(15, minSize)) * 0.9) + ((lvText == "Lv 100") and 14 or 18)
		local okN, sz = pcall(Theme.Measure, tostring(fu.name), "Heading", nameFloor)
		local nameW = (okN and typeof(sz) == "Vector2" and sz.X > 0) and (sz.X * 1.04) or (#tostring(fu.name) * nameFloor * 0.56 * 1.04)
		local need = math.ceil(nameW + lvW + 6 + 2 * 10)
		if need > card then
			card = max(card, min(need, floor(m.W - 2 * K.EDGE - keep - K.ROW_W_BESIDE_MIN)))
		end
	end
	local rows = floor(m.W - 2 * K.EDGE - card - keep)
	if rows < K.ROW_W_BESIDE_MIN then
		return nil
	end
	return min(rows, K.ROW_W_COMPACT), card
end

-- (review C, I11) under a portrait phone's strip, the list beside the fighter card (`rows` design px wide at the right
-- edge): whether the room a card hanging under it asked for (the dungeon run's chip, Hud.listReserve, screen px) still
-- fits under the fighter's block (from `y`) above the keys and RUN in the list's column. True where no card asked
function Hud.BesideChipRoom(B, m, y, rows)
	local reserve = (Hud.listReserve or 0) / max(0.05, m.F)
	if reserve <= 0 or not m.Touch then
		return true
	end
	local _, teamH = Hud.LayoutFighter(B, m)
	local x0, x1 = m.W - K.EDGE - rows, m.W - K.EDGE
	local f = max(0.05, m.F)
	local boxes = Hud.ThreeKeys(m) and Hud.KeyBoxes(m) or {}
	local list = {}
	for _, k in ipairs(boxes) do
		list[#list + 1] = k
	end
	local run = Hud.TouchRects(m).run
	if type(run) == "table" then
		list[#list + 1] = { X0 = run[1] / f, X1 = run[3] / f, Y0 = m.H - run[4] / f, Y1 = m.H - run[2] / f }
	end
	local keysTop = math.huge
	for _, k in ipairs(list) do
		if k.X1 > x0 and k.X0 < x1 then
			keysTop = min(keysTop, k.Y0)
		end
	end
	return y + teamH + reserve <= keysTop
end

function Hud.ListFits(B, m, top, y)
	local need = Hud.ListMinH(B, m)
	if need <= 0 then
		return true
	end
	local w = m.Compact and K.ROW_W_COMPACT or K.ROW_W
	local left, right = m.W - K.EDGE - w, m.W - K.EDGE
	local cardRight = K.EDGE + (Hud.fighterCard and Hud.fighterCard.Root.Size.X.Offset or (m.Compact and K.FC_W_COMPACT or K.FC_W))
	local cardBottom = y + (Hud.fighterCard and Hud.fighterCard.Root.Size.Y.Offset or 0)
	-- (390 x 844 keeps its look: the list's left edge on the card's right edge, 0.6 px apart)
	if left < cardRight - 2 and top < cardBottom + 8 then
		return false
	end
	-- (Pitch 2 item 1b: the three keys' team row leaves the block more room under the strip, so a 360 x 640 phone keeps the
	-- helpers side by side there) the helpers side by side under the card reach further right than the card: clear of them too
	if Hud.helpersRow and Hud.helperHolder then
		local _, teamH = Hud.LayoutFighter(B, m)
		if left < K.EDGE + Hud.helperHolder.Size.X.Offset - 2 and top < y + teamH + 8 then
			return false
		end
	end
	if m.Touch and m.VY >= m.VX then
		for _, k in ipairs(Hud.KeyBoxes(m)) do
			if k.X1 > left and k.X0 < right and top + need > k.Y0 - 4 then
				return false
			end
		end
	end
	return true
end

-- the portrait action keys' boxes (their wood edge too) in our design px { X0, X1, Y0, Y1 } (Hud.ClusterLayout)
function Hud.KeyBoxes(m)
	local keys = {}
	for _, spec in pairs(Hud.ClusterLayout(m)) do
		if type(spec) == "table" then
			local r = spec[3] / 2 + K.KEY_EDGE
			keys[#keys + 1] = { X0 = m.W + spec[1] - r, X1 = m.W + spec[1] + r, Y0 = m.H + spec[2] - r, Y1 = m.H + spec[2] + r }
		end
	end
	return keys
end

-- (P2 fix A r1) the list's "+n more" tag beside a row at rowTop (h tall) of the list whose left edge is `left`: right of
-- the row, on the screen, clear of every key. Returns its text ("+n more", else the short "+n" beside the row) or nil
function Hud.TagBeside(m, left, rowTop, h, more, keys, gap)
	local px = max(16, math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6))
	local w = m.Compact and K.ROW_W_COMPACT or K.ROW_W
	local y0 = rowTop + floor((h - 22) / 2)
	local y1 = y0 + 22
	for _, text in ipairs({ "+" .. more .. " more", "+" .. more }) do
		-- (keys look r5 c06: the row's air, Hud.ListAir; its bracket's beside the locked row)
		local x0 = left + w + (gap or K.ROW_GAP)
		local x1 = x0 + math.ceil(textWidth(text, px)) + 18
		local clear = x1 <= m.W - K.EDGE
		for _, k in ipairs(keys or {}) do
			if clear and k.X1 > x0 - 4 and k.X0 < x1 + 4 and k.Y0 < y1 + 4 and (k.Y1 or math.huge) > y0 - 4 then
				clear = false
			end
		end
		if clear then
			return text
		end
	end
	return nil
end

-- (P2 fix A, item 06 A) the band the boss strip spans at the top (gui-area px), nil = none: the HUD's strips start under it
function Hud.SetTopReserve(bottom)
	bottom = (type(bottom) == "number" and bottom > 0) and bottom or nil
	if Hud.topReserve == bottom then
		return
	end
	Hud.topReserve = bottom
	if Mods.HudCtl == nil then
		Mods.HudCtl = optional(script.Parent, "HudController") or false
	end
	local hc = Mods.HudCtl
	if hc and type(hc.SetTopReserve) == "function" then
		pcall(hc.SetTopReserve, "Battle", bottom)
	end
end

-- a layout attribute the HUD publishes on NimbusHud (gui-area px), nil when absent
function Hud.HudAttr(name)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("NimbusHud")
	local v = hud and hud:GetAttribute(name)
	return type(v) == "number" and v or nil
end

function Hud.SetVitalsHidden(on)
	if Mods.HudCtl == nil then
		Mods.HudCtl = optional(script.Parent, "HudController") or false
	end
	local hc = Mods.HudCtl
	if hc and type(hc.SetVitalsHidden) == "function" then
		pcall(hc.SetVitalsHidden, "Battle", on == true)
	end
end

-- MovementController (the battle dash keys, free dash, battle speed); nil when missing
function Hud.Movement()
	if Mods.Movement == nil then
		Mods.Movement = optional(script.Parent, "MovementController") or false
	end
	return Mods.Movement or nil
end

----------------------------------------------------------------------
-- LEAVE: stops a Champion Ring run (BattleCommand "Forfeit"; the server ends the run cleanly and the climber comes
-- back at the portal) or leaves a boss raid (bug batch 6: the server's leaveRaid, as walking out: no reward, no rejoin of that
-- fight, a pocket raider back at the gate). Never in duels (a forfeit costs trophies) or the dungeon (DungeonController's LEAVE).
-- Two presses: the first turns it into "Sure? Tap again" (a raid: "No reward! Tap again") for LEAVE_CONFIRM seconds, the
-- second sends it. One button beside the action cluster and one on the ring's next-round card; both share the confirm state.
----------------------------------------------------------------------
Leave.armedUntil = 0
Leave.sentUntil = 0
Leave.buttons = {}
-- (kit-b U9-6) a style's kit B block: { face, lip, ink }. Leave is danger (red); armed ("Sure? Tap again") the deep red with
-- cream ink; leaving the sunk well
Leave.LOOK = {
	Pink = { SIGN.Red, SIGN.RedLip, SIGN.Text },
	Red = { SIGN.RedLip, SIGN.RoofEdge, SIGN.Stone },
	Gray = { SIGN.Well, SIGN.WellEdge, SIGN.TextMuted },
}

function Leave.Allowed(B)
	return B ~= nil and B.Fighter == true and (B.Mode == "Ring" or B.Mode == "Raid")
end

-- the width of LEAVE in a landscape phone's top strip (a raid's armed text is longer)
function Leave.TopW(B)
	return (B and B.Mode == "Raid") and K.LEAVE_W_TOP_RAID or K.LEAVE_W_TOP
end

function Leave.Make(parent, textSize)
	local b = make("TextButton", { Name = "LeaveButton", Text = "Leave", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.fromOffset(K.LEAVE_W, K.LEAVE_H), Visible = false, ZIndex = 4 }, parent)
	-- kit B: no outline; a block by role (Leave.Paint repaints it per style: danger red, armed the deep red, leaving the well)
	Theme.Style(b, "Button", { Size = textSize })
	signBlock(b, Leave.LOOK.Pink[1], Leave.LOOK.Pink[2], Leave.LOOK.Pink[3], K.PLANK_LIP, K.PLANK_EDGE)
	b.TextWrapped = true
	b:SetAttribute("BaseText", textSize)
	b:SetAttribute("LeaveStyle", "Pink")
	b.Activated:Connect(function()
		Leave.Press()
	end)
	Leave.buttons[#Leave.buttons + 1] = b
	return b
end

-- mode: the battle's Mode (a raid's armed text says what leaving pays)
function Leave.State(now, mode)
	if now < Leave.sentUntil then
		return "Leaving...", "Gray"
	elseif now < Leave.armedUntil then
		return (mode == "Raid") and "No reward! Tap again" or "Sure? Tap again", "Red"
	end
	return "Leave", "Pink"
end

function Leave.Paint()
	local text, style = Leave.State(os.clock(), Leave.battle and Leave.battle.Mode)
	Me.MouseHold("BattleLeave", style ~= "Pink") -- "Sure? Tap again": the cursor is free for the second press
	local live = {}
	for _, b in ipairs(Leave.buttons) do
		if b.Parent then
			live[#live + 1] = b
			setText(b, text)
			local slotW = b:GetAttribute("InCard")
			if slotW then
				-- (Pitch 2 item 06 A) the top card's plank: its slot's width, wider to the left while the text needs it
				local ok, ms = pcall(Theme.Measure, text, "Button", b.TextSize)
				local tw = max((ok and typeof(ms) == "Vector2") and ms.X or 0, #text * b.TextSize * 0.56) * 1.04 + 16
				local want = max(slotW, math.ceil(tw))
				if b.Size.X.Offset ~= want then
					b.Size = UDim2.fromOffset(want, b.Size.Y.Offset)
				end
			end
			-- (Pitch 2 item 06 A) the top card's plank is the pitch's small one: a 2 px edge and a 4 px lip
			local weight = slotW and "Card" or "Plank"
			if b:GetAttribute("LeaveStyle") ~= style or b:GetAttribute("LeaveWeight") ~= weight then
				b:SetAttribute("LeaveStyle", style)
				b:SetAttribute("LeaveWeight", weight)
				local look = Leave.LOOK[style] or Leave.LOOK.Pink
				signBlock(b, look[1], look[2], look[3], slotW and 4 or K.PLANK_LIP, slotW and 2 or K.PLANK_EDGE)
			end
		end
	end
	Leave.buttons = live
end

function Leave.Press()
	local now = os.clock()
	if now < Leave.sentUntil or not Leave.Allowed(St.battle) then
		return
	end
	if now < Leave.armedUntil then
		Leave.armedUntil = 0
		if BattleController.Command("Forfeit") then
			Leave.sentUntil = now + K.LEAVE_CONFIRM -- the run's End normally closes the HUD long before this
		end
	else
		Leave.armedUntil = now + K.LEAVE_CONFIRM
	end
	Leave.Paint()
	task.delay(K.LEAVE_CONFIRM + 0.05, Leave.Paint) -- back to LEAVE when nobody pressed again
end

-- a new battle (a ring round too) and the step from a fight to the next-round card start unarmed
function Leave.Track(B)
	local phase = B and B.ended and "next" or "fight"
	if Leave.battle ~= B or Leave.phase ~= phase then
		Leave.battle = B
		Leave.phase = phase
		Leave.armedUntil = 0
		Leave.sentUntil = 0
		Leave.Paint()
	end
end

-- the fight's LEAVE: wide = left of the action cluster at the bottom; compact = above the cluster, right edge
function Leave.Place(m, B, isFighting)
	local b = Hud.leave
	if not b then
		return
	end
	if B then
		Leave.Track(B)
	end
	b.Visible = B ~= nil and isFighting == true and Leave.Allowed(B)
	if not b.Visible then
		return
	end
	b.AnchorPoint = Vector2.new(1, 1)
	b:SetAttribute("InCard", nil)
	local pad = b:FindFirstChild("LeaveHit")
	if pad then
		pad.Visible = false
	end
	if Hud.leaveSlot and Hud.topRect and Hud.top.Visible then
		-- (Pitch 2 item 06 A) inside the top card's row 1, its right end (Hud.LayoutTop keeps the room): one card with the
		-- mode, the timer and the boss. It grows to the left over the row while it says "No reward! Tap again"
		local s = Hud.leaveSlot
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.fromOffset(Hud.topRect[1] + s[1] + s[3], Hud.topRect[2] + s[2])
		b.Size = UDim2.fromOffset(s[3], s[4])
		b:SetAttribute("InCard", s[3])
		b.TextSize = 18
		b:SetAttribute("BaseText", 18)
		do
			-- a thumb's (a pointer's) 44 screen px: a clear hit pad (HitFor) centred on the plank, over it
			if not pad then
				pad = make("TextButton", { Name = "LeaveHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 5,
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, b)
				pad:SetAttribute("HitFor", "LeaveButton")
				pad.Activated:Connect(function()
					Leave.Press()
				end)
			end
			local hit = math.ceil(44 / max(0.05, m.F))
			pad.Size = UDim2.fromOffset(max(s[3], hit), max(s[4], hit))
			pad.Visible = true
		end
		Leave.Paint()
		return
	end
	if not m.Compact then
		b.Size = UDim2.fromOffset(K.LEAVE_W, K.LEAVE_H)
		b.Position = UDim2.fromOffset(m.W - K.EDGE - 300, m.H - K.EDGE - 8)
	elseif m.Landscape and Hud.topRect and Hud.top.Visible and Hud.topRect[3] + 8 + Leave.TopW(B) <= m.W - K.EDGE - K.ROW_W_COMPACT - 8 then
		-- a landscape phone: right of the mode card in the top strip (the cluster needs the right edge)
		b.AnchorPoint = Vector2.new(0, 0)
		b.Size = UDim2.fromOffset(Leave.TopW(B), K.MODE_H)
		b.Position = UDim2.fromOffset(Hud.topRect[3] + 8, Hud.topRect[2])
	else
		-- above the cluster's top row, at the right edge
		local L = Hud.ClusterLayout(m)
		local topY = 0
		for _, kind in ipairs(ACTIONS) do
			local s = L[kind]
			if s then -- (Pitch 2 item 1b: the three keys' layout has no SPECIAL / TARGET key)
				topY = min(topY, s[2] - s[3] / 2)
			end
		end
		b.Size = UDim2.fromOffset(K.LEAVE_W_COMPACT, K.LEAVE_H_COMPACT)
		b.Position = UDim2.fromOffset(m.W - 8, m.H + topY - 10)
	end
	b.TextSize = 20
	Leave.Paint()
end

-- the next-round card's LEAVE: a row at the bottom of the card (returns the card's new height)
function Leave.PlaceOnCard(m, B, w, y, inline, inlineW)
	local b = Hud.nextLeave
	if not b then
		return y
	end
	Leave.Track(B)
	b.Visible = Leave.Allowed(B)
	if not b.Visible then
		return y
	end
	Leave.Paint()
	if inline then
		-- beside the countdown (a landscape phone; inlineW: narrower where the countdown needs the room)
		b.Size = UDim2.fromOffset(inlineW or 92, 38)
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -K.PAD - 4, 0, y)
		return y
	end
	b.Size = UDim2.fromOffset(min(w - 2 * K.PAD - 8, K.LEAVE_CARD_W), K.LEAVE_H_COMPACT)
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, -K.PAD - 4, 0, y)
	return y + K.LEAVE_H_COMPACT + K.PAD
end

----------------------------------------------------------------------
-- wave 6: CHEER UP! (Raid / Dungeon fighters): BattleCommand "Cheer"; the server gives my fighter x (1 + CheerBoost) for
-- CheerSeconds, cooldown CheerCooldown (BattleCatalog.Fighter; the server decides). On a PC the button sits in the battle
-- orders' slot (HudController.GetLayout().OrdersSlot, hc-hud2: the spot the vitals card had before it went to the screen's
-- bottom edge; the fighter's own card steps aside for the fight, Hud.SetVitalsHidden): centred on it, its bottom edge on the
-- slot's bottom edge (with Retreat: a centred row, or Retreat above). On the three keys' screens it stands with the team
-- (CheerUp.TeamSpots). The gold glow behind it shows the
-- boost, a dark veil that shrinks to the right the cooldown. The trainer's cheer emote is Cheer.Mine (TrainerCheer) on the
-- server's Cheer event.
----------------------------------------------------------------------
function CheerUp.Allowed(B)
	return B ~= nil and B.Fighter == true and not B.ended and (B.Mode == "Raid" or B.Mode == "Dungeon")
end

-- HudController.GetLayout(), nil when missing
function CheerUp.HudLayout()
	if Mods.HudCtl == nil then
		Mods.HudCtl = optional(script.Parent, "HudController") or false
	end
	local hc = Mods.HudCtl
	if not hc or type(hc.GetLayout) ~= "function" then
		return nil
	end
	local ok, layout = pcall(hc.GetLayout)
	return (ok and type(layout) == "table") and layout or nil
end

-- HudController's orders slot (GetLayout().OrdersSlot); nil when missing. The second value, hidden: the vitals card has stepped
-- aside (a fighter's fight, Hud.SetVitalsHidden; or another window's hide), so Cheer up! and Retreat sit in the slot (quick
-- wins, win 4). The action cluster's keep-out (Hud.ClusterLayout) reads the same rect either way.
function CheerUp.Layout()
	local layout = CheerUp.HudLayout()
	if not layout then
		return nil, false
	end
	local v = layout.OrdersSlot
	if type(v) == "table" and tonumber(v.X) and tonumber(v.Y) and tonumber(v.W) and tonumber(v.H) then
		return v, layout.Vitals == nil
	end
	return nil, false
end

-- (quick wins, win 4) the card's empty slot is ours only where the buttons put in it stay clear of the touch controls (RUN and
-- Roblox's jump button: a small portrait phone's narrowest card reaches the RUN button's battle spot), the action cluster and the
-- fighter's cards; else Cheer up! / Retreat keep the places they have around a shown card. boxes = { { cx, bottom }, ... } (design
-- px; the buttons' anchor is 0.5, 1), each w x h
function CheerUp.SlotClear(m, boxes, w, h)
	local f = max(0.05, m.F)
	local keep = {}
	if m.Touch then
		local r = Hud.TouchRects(m)
		for _, t in ipairs({ r.jump, r.run }) do
			if type(t) == "table" and tonumber(t[1]) and tonumber(t[2]) and tonumber(t[3]) and tonumber(t[4]) then
				-- (screen px: x from the left, y up from the gui area's bottom) -> design px from the top-left
				keep[#keep + 1] = { t[1] / f, m.H - t[4] / f, t[3] / f, m.H - t[2] / f }
			end
		end
	end
	for _, kind in ipairs(ACTIONS) do
		local s = Hud.cluster and Hud.cluster[kind]
		if type(s) == "table" then
			-- (Commands is anchored at the gui area's bottom-right; a button's centre is (W + x, H + y), diameter d)
			local x, y, d = m.W + s[1], m.H + s[2], s[3]
			keep[#keep + 1] = { x - d / 2, y - d / 2, x + d / 2, y + d / 2 }
		end
	end
	if Hud.team and Hud.team.Visible then
		local tx, ty = Hud.team.Position.X.Offset, Hud.team.Position.Y.Offset
		keep[#keep + 1] = { tx, ty, tx + Hud.team.Size.X.Offset, ty + Hud.team.Size.Y.Offset }
	end
	if Hud.listX and Hud.enemies and Hud.enemies.Visible then
		-- (P2 fix A r1) the enemy list under the fighter's block
		local ex, ey = Hud.listX, Hud.listTop or 0
		keep[#keep + 1] = { ex, ey, ex + Hud.enemies.Size.X.Offset, ey + Hud.enemies.Size.Y.Offset }
	end
	for _, b in ipairs(boxes) do
		local x0, y0, x1, y1 = b[1] - w / 2, b[2] - h, b[1] + w / 2, b[2]
		for _, k in ipairs(keep) do
			if x0 < k[3] and k[1] < x1 and y0 < k[4] and k[2] < y1 then
				return false
			end
		end
	end
	return true
end

-- the re-place key (CheerUp.Update): the card's rect, whether it is hidden (its slot is ours) and whether Retreat shares the row
function CheerUp.Key(v, hidden, withRetreat)
	if not v then
		return "-"
	end
	return string.format("%d,%d,%d,%d,%s,%s", v.X, v.Y, v.W, v.H, hidden and "slot" or "card", withRetreat and "R" or "-")
end

function CheerUp.Make(parent)
	-- (kit-b U9-6) the button a gold plank (the selected / special colour) in its wood edge, square; the cooldown's veil a flat
	-- brown sheet; (LOOK-ui2: was a see-through gold frame blinking behind it) while the boost lasts its edge blinks deep gold
	local b = make("TextButton", { Name = "Cheer", Text = "Cheer up!", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(K.CHEER_W, K.CHEER_H), Visible = false, ZIndex = 4 }, parent)
	Theme.Style(b, "Button", { Size = 20 }) -- (kit-b U6: no outline)
	-- (Pitch 2 item 1b) the three keys' CHEER keeps its word above the lip: a padding the lip follows (signBlock watches it)
	make("UIPadding", { Name = "KeyPad" }, b)
	signBlock(b, SIGN.Gold, SIGN.GoldLip, SIGN.Text, K.PLANK_LIP, K.PLANK_EDGE)
	b:SetAttribute("BaseText", 20)
	local sweep = make("Frame", { Name = "Sweep", BackgroundColor3 = SIGN.Text, BackgroundTransparency = 0.45, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0, 1), Visible = false, ZIndex = 5 }, b)
	local glyph = label(b, "", "Display", 18, { Name = "Glyph", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(22, 20), Position = UDim2.new(0.5, 0, 0, 4), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center })
	b.Activated:Connect(function()
		BattleController.Cheer()
	end)
	Hud.cheer = { Button = b, Sweep = sweep, Edge = b:FindFirstChild("SignEdge"), Glyph = glyph }
	return b
end

-- (Pitch 2 item 1b, option C "Three buttons", the owner's pick 2026-11-20) the team orders' look: on the three keys' layout a
-- keycap block (the keys' edge and lip) with its pixel glyph over a one-word name (CHEER, BACK / FIGHT) at the phone floor;
-- else the plank with its words ("Cheer up!", "Retreat" / "Engage"). b: the button, glyph: its Glyph label, word: the
-- name, icon: the glyph's PixelIcon, face / lip: its colours
function CheerUp.Look(m, b, glyph, word, icon, face, lip)
	local three = Hud.ThreeKeys(m)
	local f = max(0.05, m.F)
	local lipPx = three and K.KEY_LIP or K.PLANK_LIP
	signBlock(b, face, lip, SIGN.Text, lipPx, three and K.KEY_EDGE or K.PLANK_EDGE)
	setText(b, word)
	local pad = b:FindFirstChild("KeyPad")
	if three then
		local px = math.ceil(Hud.FloorPx() / f - 1e-6)
		Theme.SetRole(b, "Label")
		b.TextSize = px
		b:SetAttribute("BaseText", px)
		b.TextYAlignment = Enum.TextYAlignment.Bottom
		if pad then
			pad.PaddingBottom = UDim.new(0, lipPx + 2)
		end
		if glyph then
			glyph.Visible = true
			glyph.TextColor3 = SIGN.Text -- (the icon's ink: the block's word's)
			PixelIcon.Set(glyph, icon, 18)
		end
	else
		Theme.SetRole(b, "Button")
		b.TextSize = 20
		b:SetAttribute("BaseText", 20)
		b.TextYAlignment = Enum.TextYAlignment.Center
		if pad then
			pad.PaddingBottom = UDim.new(0, 0)
		end
		if glyph then
			glyph.Visible = false
		end
	end
end

-- (look review r0) whether team orders at `spots` (CheerUp.TeamSpots' form; w x h design px) stand clear: whole on the gui
-- area 4 px in from its edges, 8 px off Roblox's stick zone (StackTop's) and jump button, (look review r1) 40 px off
-- MovementController's RUN and the three keys (Hud.KeyBoxes; K.TEAM_OFF_KEYS_PX), and off the top card and the enemy list
-- (Root children, offset-placed)
function CheerUp.SpotsClear(m, spots, w, h)
	local f = max(0.05, m.F)
	local edge, keep, keys = 4 / f, 8 / f, K.TEAM_OFF_KEYS_PX / f
	local small = min(m.VX, m.VY) <= K.STICK_SMALL_PHONE
	local stickW = small and K.STICK_W_SMALL or K.STICK_W_LARGE
	local stickH = small and ((m.VY > m.VX) and K.STICK_H_TALL or K.STICK_H_WIDE) or K.STICK_H_LARGE
	local avoid = { { X0 = 0, X1 = stickW / f, Y0 = m.H - stickH / f, Y1 = m.H, gap = keep } }
	local r = Hud.TouchRects(m)
	for _, t in ipairs({ r.jump, r.run }) do
		avoid[#avoid + 1] = { X0 = t[1] / f, X1 = t[3] / f, Y0 = m.H - t[4] / f, Y1 = m.H - t[2] / f, gap = (t == r.run) and keys or keep }
	end
	for _, k in ipairs(Hud.KeyBoxes(m)) do
		avoid[#avoid + 1] = { X0 = k.X0, X1 = k.X1, Y0 = k.Y0, Y1 = k.Y1, gap = keys }
	end
	for _, obj in ipairs({ Hud.top, Hud.enemies }) do
		if obj and obj.Visible then
			local p, s, a = obj.Position, obj.Size, obj.AnchorPoint
			local x, y = p.X.Offset - a.X * s.X.Offset, p.Y.Offset - a.Y * s.Y.Offset
			avoid[#avoid + 1] = { X0 = x, X1 = x + s.X.Offset, Y0 = y, Y1 = y + s.Y.Offset, gap = 2 / f }
		end
	end
	for _, s in ipairs(spots) do
		local x0, x1, y0, y1 = s[1] - w / 2, s[1] + w / 2, s[2] - h, s[2]
		if x0 < edge or x1 > m.W - edge or y0 < edge or y1 > m.H - edge then
			return false
		end
		for _, b in ipairs(avoid) do
			if max(b.X0 - x1, x0 - b.X1, b.Y0 - y1, y0 - b.Y1) < b.gap then
				return false
			end
		end
	end
	return true
end

-- (Pitch 2 item 1b) the team orders' spots on the three keys' layout (design px; the buttons' anchor is 0.5, 1): they are team
-- orders, so they sit with the team. A wide screen: beside the helper portraits, CHEER by the first helper and BACK by the
-- second (the helper column narrows for them in Hud.LayoutFighter); a tall one: a row under the portraits (under the enemy
-- list where it lies under the fighter's block), as the mock. From the Team block alone: no fight state moves them.
-- -> { { cx, bottom }, { cx, bottom } }, w, h
function CheerUp.TeamSpots(m)
	local f = max(0.05, m.F)
	local w, h = K.TEAM_KEY_W_PX / f, K.TEAM_KEY_H_PX / f
	local gap = K.TEAM_KEY_GAP_PX / f
	local tx, ty = Hud.team.Position.X.Offset, Hud.team.Position.Y.Offset
	local holder = Hud.helperHolder
	local cells = 0
	for _, H in ipairs(Hud.helpers or {}) do
		if H.Cell and H.Cell.Visible then
			cells = cells + 1
		end
	end
	local hx, hy = tx + (holder and holder.Position.X.Offset or 0), ty + (holder and holder.Position.Y.Offset or 0)
	local hw, hh = holder and holder.Size.X.Offset or 0, holder and holder.Size.Y.Offset or 0
	if m.VX > m.VY and cells > 0 and Hud.helpersRow ~= true then
		local cellH = (Hud.helperLevel and Hud.helperLevel.CellH) or (hh - Hud.CellGap(m)) / 2
		local spots = {}
		for i = 1, 2 do
			spots[i] = { hx + hw + gap + w / 2, hy + (i - 1) * (cellH + Hud.CellGap(m)) + cellH / 2 + h / 2 }
		end
		return spots, w, h
	end
	local top = (cells > 0) and (hy + hh) or (ty + Hud.team.Size.Y.Offset)
	local fc = Hud.fighterCard and Hud.fighterCard.Root
	if cells == 0 and fc and fc.Parent == Hud.team then
		-- (playtest 2026-11-28 C5: a raid with no helpers put CHEER / BACK on Roblox's stick at 667 x 375; the Team block
		-- keeps the empty helpers' height, so its foot is the screen's) no helpers: the row under the fighter card itself
		top = ty + fc.Position.Y.Offset + fc.Size.Y.Offset
	end
	if Hud.listX and Hud.enemies and Hud.enemies.Visible then
		-- (keys look r4: the "+n more" tag hangs past the list frame's height, its frame 2.8 px off CHEER's at 360 x 640) the
		-- list's foot is its lowest shown row or tag
		local foot = Hud.enemies.Size.Y.Offset
		for _, c in ipairs(Hud.enemies:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible then
				foot = max(foot, c.Position.Y.Offset - c.AnchorPoint.Y * c.Size.Y.Offset + c.Size.Y.Offset)
			end
		end
		top = max(top, (Hud.listTop or 0) + foot)
	end
	-- (look review r0: the row narrowed them to 45-50 px to end before the screen's centre 40%, and CHEER at the 14 px floor
	-- ran onto its edges; the mock's row is 52 px blocks and crosses that line too) the mock's 52 px
	local bottom = top + 10 / f + h
	local under = { { tx + w / 2, bottom }, { tx + w + gap + w / 2, bottom } }
	if cells == 0 or CheerUp.SpotsClear(m, under, w, h) then
		return under, w, h
	end
	-- (look review r0, render_gui battle:raid:full at 360 x 640: the top card stacked into its tall column under the fighter
	-- card pushed the portraits down to Roblox's stick, and the row under them landed on it, 2 px off the screen's foot) where
	-- the row under them has no room, the orders go beside the portraits, as on a wide phone: one by each helper, else (DASH
	-- left of MOVE stands by the second helper) a row by the first; nothing clear (never seen): the row under them
	local cellH = Hud.helpersRow and hh or ((Hud.helperLevel and Hud.helperLevel.CellH) or (hh - Hud.CellGap(m)) / 2)
	local x = hx + hw + gap + w / 2
	if not Hud.helpersRow then
		local beside = { { x, hy + cellH / 2 + h / 2 }, { x, hy + cellH + Hud.CellGap(m) + cellH / 2 + h / 2 } }
		if CheerUp.SpotsClear(m, beside, w, h) then
			return beside, w, h
		end
	end
	local by = hy + cellH / 2 + h / 2
	local row = { { x, by }, { x + w + gap, by } }
	if CheerUp.SpotsClear(m, row, w, h) then
		return row, w, h
	end
	return under, w, h
end

function CheerUp.Place(m, B, isFighting)
	local C = Hud.cheer
	if not C then
		return
	end
	local on = B ~= nil and isFighting == true and CheerUp.Allowed(B)
	C.Button.Visible = on
	CheerUp.beside = false
	CheerUp.row = false
	CheerUp.inSlot = false
	if not on then
		CheerUp.placed = nil
		return
	end
	local three = Hud.ThreeKeys(m)
	if C.three ~= three then
		C.three = three
		CheerUp.Look(m, C.Button, C.Glyph, three and "CHEER" or "Cheer up!", "heart", SIGN.Gold, SIGN.GoldLip)
	end
	if three then
		-- (Pitch 2 item 1b) with the team: CheerUp.TeamSpots' first spot
		local spots, w, h = CheerUp.TeamSpots(m)
		C.Button.Size = UDim2.fromOffset(w, h)
		C.Button.Position = UDim2.fromOffset(spots[1][1], spots[1][2])
		CheerUp.placed = "three"
		return
	end
	local f = max(0.05, m.F)
	local w, h = K.CHEER_W, K.CHEER_H
	if m.Touch then
		w = max(w, K.CHEER_TOUCH_W_PX / f)
		h = max(h, K.CHEER_TOUCH_PX / f)
	end
	-- (keys look r4) between Cheer up! and Retreat (a row or a stack): both wood edges and K.INK_AIR_PX of air (Retreat.Place)
	local edge = C.Button:FindFirstChildOfClass("UIStroke")
	local edgePx = (edge and edge.Enabled ~= false and edge.Transparency < 0.99) and edge.Thickness or 0
	local gap = max(K.CHEER_GAP_PX, 2 * edgePx + K.INK_AIR_PX) / f
	local v, hidden = CheerUp.Layout()
	local withRetreat = Retreat.Allowed(B)
	local cx, bottom
	local rowLeft = nil -- (the slot's row: Retreat's centre, left of Cheer up!)
	if v and hidden then
		-- quick wins (win 4): the card has stepped aside for the fight; its slot is ours. Cheer up! centred on it, its bottom edge on
		-- the slot's bottom edge; with Retreat too, a row centred on the slot (Retreat left, Cheer up! right, one gap between) where it
		-- fits the slot plus one gap each side, else Cheer up! stays centred and Retreat stacks above it (Retreat.Place). Where the
		-- centre would reach the touch controls, the action cluster or the fighter's cards (CheerUp.SlotClear; a small portrait
		-- phone's narrowest card reaches the battle's RUN button) the group slides flush with the slot's left, then its right edge;
		-- where none is clear, the places around a shown card below are kept, measured against the slot
		local sx, sb = (v.X + v.W / 2) / f, (v.Y + v.H) / f
		local rowFits = withRetreat and 2 * w + gap <= v.W / f + 2 * gap
		-- (Pitch 2 item 08 C: the slot is the wider name-tab card's; a small landscape phone's row then reaches the action
		-- cluster) where no row is clear, the stacked form (Retreat above Cheer up!) is tried at the same three places
		local tries = {}
		for _, asRow in ipairs(rowFits and { true, false } or { false }) do
			local half = asRow and (w + gap / 2) or (w / 2)
			for _, gc in ipairs({ sx, v.X / f + half, (v.X + v.W) / f - half }) do
				tries[#tries + 1] = { gc, asRow }
			end
		end
		for _, try in ipairs(tries) do
			local gc, asRow = try[1], try[2]
			local boxes = { { gc, sb } }
			if asRow then
				boxes = { { gc + (w + gap) / 2, sb }, { gc - (w + gap) / 2, sb } }
			elseif withRetreat then
				boxes[2] = { gc, sb - h - gap }
			end
			if not CheerUp.inSlot and CheerUp.SlotClear(m, boxes, w, h) then
				CheerUp.inSlot = true
				cx, bottom = boxes[1][1], sb
				if asRow then
					rowLeft = boxes[2][1]
					CheerUp.row = true
				end
			end
		end
	end
	if not CheerUp.inSlot then
		if v then
			cx = (v.X + v.W / 2) / f
			bottom = (v.Y - K.CHEER_GAP_PX) / f
		else
			cx, bottom = m.W / 2, m.H - 150 -- (no vitals card: low in the middle)
		end
	end
	-- the middle of the screen stays free (HudController's CENTRE_TOL band): a landscape phone's card sits so high that the
	-- spot above it is in that band; the button then goes beside the card (or its empty slot) in its row, on the left (between
	-- Roblox's stick and the card: the right is the action cluster's), its top level with the card's top
	local tol = K.CHEER_CENTRE_TOL
	local bandL, bandR = m.W * (0.5 - tol), m.W * (0.5 + tol)
	local midY = (m.VY / 2 - m.Inset) / f
	local bandT, bandB = midY - m.VY * tol / f, midY + m.VY * tol / f
	local left = rowLeft and (rowLeft - w / 2) or (cx - w / 2)
	if cx + w / 2 > bandL and left < bandR and bottom > bandT and bottom - h < bandB then
		CheerUp.row = false
		CheerUp.inSlot = false
		if v then
			cx = (v.X - K.CHEER_GAP_PX) / f - w / 2
			bottom = v.Y / f + h
			CheerUp.beside = true -- (Retreat stacks above it then: the row's left is Roblox's stick)
		else
			cx = bandL - 4 - w / 2
		end
	end
	cx = clamp(cx, w / 2 + K.EDGE, m.W - w / 2 - K.EDGE)
	C.Button.Size = UDim2.fromOffset(w, h)
	C.Button.Position = UDim2.fromOffset(cx, bottom)
	CheerUp.placed = CheerUp.Key(v, hidden, withRetreat)
end

-- 10 Hz: the sweep, the glow; a vitals card that moved (or stepped aside / came back) takes the button with it
function CheerUp.Update(B, now)
	local C = Hud.cheer
	if not C or not C.Button.Visible then
		return
	end
	local v, hidden = CheerUp.Layout()
	-- (Pitch 2 item 1b) the three keys' CHEER / BACK stand with the team, whatever the vitals card does
	local key = C.three and "three" or CheerUp.Key(v, hidden, Retreat.Allowed(B))
	if key ~= CheerUp.placed and Hud.m then
		CheerUp.Place(Hud.m, B, B.Fighter and not B.ended)
		Retreat.Place(Hud.m, B, B.Fighter and not B.ended)
	end
	local left = cdLeft(B, "Cheer", nil, now)
	setVisible(C.Sweep, left > 0.05)
	if left > 0.05 then
		C.Sweep.Size = UDim2.fromScale(clamp(left / cdLen(B, "Cheer"), 0, 1), 1)
	end
	local cheering = now < (B.cheerUntil or 0)
	local lit = cheering and sin(now * 6) > 0
	local edgeColor = lit and SIGN.GoldDeep or KB.Edge
	if C.Edge and C.Edge.Color ~= edgeColor and (C.Button:GetAttribute("DenyUntil") or 0) <= now then
		C.Edge.Color = edgeColor
	end
	if C.Button:GetAttribute("Cheering") ~= cheering then
		C.Button:SetAttribute("Cheering", cheering)
	end
end

----------------------------------------------------------------------
-- evolved forms: RETREAT (boss raid fighters only): BattleCommand "Retreat" / "Engage"; the server decides (BattleSim "Retreat"). The button sits in the
-- Cheer up! row, its left, the same size; where that row has no room on its left (the screen edge, Roblox's stick) it stacks above Cheer up!; where
-- that stack would cover the fighter's cards (a landscape phone: Cheer up! sits beside the card, right under the cards) or the screen's middle (a
-- portrait phone) it goes under the vitals card instead, from the card's left edge and right of Roblox's stick. Quick wins (win 4): with the card
-- stepped aside for the fight the row is centred in its empty slot (Retreat left, Cheer up! right) where it fits the slot plus one gap each side,
-- else Retreat stacks above Cheer up! (centred in the slot); the fallbacks above are measured against the slot. The label follows the server's
-- echo (B.retreated), a dark veil that shrinks to the right is the 10 s wait after an Engage, the stroke pulses while it says Engage (plain on
-- Graphics Low).
----------------------------------------------------------------------
function Retreat.Allowed(B)
	return B ~= nil and B.Fighter == true and not B.ended and B.Mode == "Raid"
end

function Retreat.Make(parent)
	local b = make("TextButton", { Name = "Retreat", Text = "Retreat", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(K.CHEER_W, K.CHEER_H), Visible = false, ZIndex = 4 }, parent)
	-- kit B: no outline; a stone block (Engage: the red block; Retreat.Update repaints it), its wood edge the pulsing stroke
	Theme.Style(b, "Button", { Size = 20 })
	make("UIPadding", { Name = "KeyPad" }, b) -- (Pitch 2 item 1b: as Cheer up!'s, CheerUp.Look)
	signBlock(b, KB.Face, SIGN.StoneLip, KB.Ink, K.PLANK_LIP, K.PLANK_EDGE)
	local stroke = b:FindFirstChild("SignEdge")
	b:SetAttribute("BaseText", 20)
	local sweep = make("Frame", { Name = "Sweep", BackgroundColor3 = SIGN.Text, BackgroundTransparency = 0.45, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0, 1), Visible = false, ZIndex = 5 }, b)
	local key = label(b, "", "Label", 14, { Name = "Key", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(18, 18), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, TextColor3 = b.TextColor3 })
	local glyph = label(b, "", "Display", 18, { Name = "Glyph", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(22, 20), Position = UDim2.new(0.5, 0, 0, 4), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center })
	b.Activated:Connect(function()
		BattleController.Retreat()
	end)
	Hud.SetKey(key, Hud.KeyText("Retreat"))
	Hud.retreat = { Button = b, Sweep = sweep, Stroke = stroke, Key = key, Glyph = glyph }
	return b
end

-- (Pitch 2 item 1b) Retreat's words and look for its state: the three keys' BACK (down) / FIGHT (up), else Retreat / Engage
function Retreat.Paint(m, back)
	local R = Hud.retreat
	local three = Hud.ThreeKeys(m)
	local word = three and (back and "FIGHT" or "BACK") or (back and "Engage" or "Retreat")
	CheerUp.Look(m, R.Button, R.Glyph, word, back and "up" or "down", back and SIGN.Red or KB.Face, back and SIGN.RedLip or SIGN.StoneLip)
	R.Stroke.Thickness = three and K.KEY_EDGE or 3
	R.Key.TextColor3 = R.Button.TextColor3
	R.look = (three and "3" or "p") .. (back and "b" or "r")
end

-- Cheer up! has been placed (Hud.Rebuild, CheerUp.Update): the row is its row
function Retreat.Place(m, B, isFighting)
	local R = Hud.retreat
	if not R then
		return
	end
	local on = B ~= nil and isFighting == true and Retreat.Allowed(B)
	R.Button.Visible = on
	if not on then
		return
	end
	if Hud.ThreeKeys(m) then
		-- (Pitch 2 item 1b) BACK with the team: CheerUp.TeamSpots' second spot (by the second helper / right of CHEER)
		local back = B.retreated == true
		if R.look ~= ("3" .. (back and "b" or "r")) then
			Retreat.Paint(m, back)
		end
		local spots, w, h = CheerUp.TeamSpots(m)
		R.Button.Size = UDim2.fromOffset(w, h)
		R.Button.Position = UDim2.fromOffset(spots[2][1], spots[2][2])
		Retreat.how = "team"
		setVisible(R.Key, false)
		return
	end
	local C = Hud.cheer.Button
	local w, h = C.Size.X.Offset, C.Size.Y.Offset
	local cx, bottom = C.Position.X.Offset, C.Position.Y.Offset
	local f = max(0.05, m.F)
	-- (keys look r4: a PC's two buttons wear 5 px wood edges, 8 px apart they lay 2 px on each other at 1920 x 1080, met at
	-- 1280 x 720) beside or over Cheer up!, both edges and K.INK_AIR_PX of air between them
	local edge = C:FindFirstChildOfClass("UIStroke")
	local edgePx = (edge and edge.Enabled ~= false and edge.Transparency < 0.99) and edge.Thickness or 0
	local gap = max(K.CHEER_GAP_PX, 2 * edgePx + K.INK_AIR_PX) / f
	local x, y = cx - w - gap, bottom
	Retreat.how = "row"
	local v = CheerUp.Layout()
	-- the row's left is the screen edge or Roblox's stick (Cheer up! beside the card): above Cheer up!; so too in the card's
	-- empty slot (quick wins, win 4) where CheerUp.Place made no row there (the row is wider than the slot plus a gap each side)
	if CheerUp.beside or x - w / 2 < K.EDGE or (CheerUp.inSlot and not CheerUp.row) then
		x, y = cx, bottom - h - gap
		Retreat.how = "stack"
		-- ...unless the stack covers the fighter's cards (the Team block) or the screen's middle: under the vitals card (or its
		-- empty slot) then
		local covers = false
		if Hud.team and Hud.team.Visible then
			local tx, ty = Hud.team.Position.X.Offset, Hud.team.Position.Y.Offset
			local tr, tb = tx + Hud.team.Size.X.Offset, ty + Hud.team.Size.Y.Offset
			covers = x + w / 2 > tx - gap and x - w / 2 < tr + gap and y > ty - gap and y - h < tb + gap
		end
		if v and (covers or Retreat.inMiddle(m, x, y, w, h)) then
			local small = min(m.VX, m.VY) <= K.STICK_SMALL_PHONE
			local stickW = (small and K.STICK_W_SMALL or K.STICK_W_LARGE) / f
			x = max(v.X / f, stickW + gap) + w / 2
			y = min((v.Y + v.H) / f + gap + h, m.H - K.EDGE) -- (never below the screen's edge, whatever the card's bottom margin becomes)
			Retreat.how = "under"
		end
	end
	x = clamp(x, w / 2 + K.EDGE, m.W - w / 2 - K.EDGE)
	R.Button.Size = UDim2.fromOffset(w, h)
	R.Button.Position = UDim2.fromOffset(x, y)
	setVisible(R.Key, not m.Touch)
end

-- a button centred on x with its bottom at y (design px) would enter the screen's middle band (HudController's CENTRE_TOL band, as CheerUp.Place)
function Retreat.inMiddle(m, x, y, w, h)
	local f = max(0.05, m.F)
	local tol = K.CHEER_CENTRE_TOL
	local bandL, bandR = m.W * (0.5 - tol), m.W * (0.5 + tol)
	local midY = (m.VY / 2 - m.Inset) / f
	local bandT, bandB = midY - m.VY * tol / f, midY + m.VY * tol / f
	return x + w / 2 > bandL and x - w / 2 < bandR and y > bandT and y - h < bandB
end

-- 10 Hz: the label, the wait's sweep, the pulse
function Retreat.Update(B, now)
	local R = Hud.retreat
	if not R or not R.Button.Visible then
		return
	end
	local back = B.retreated == true
	local m = Hud.m
	if m and Hud.ThreeKeys(m) then
		-- (Pitch 2 item 1b) the three keys' BACK / FIGHT block
		if R.look ~= ("3" .. (back and "b" or "r")) then
			Retreat.Paint(m, back)
		end
	else
		if m and R.look and R.look:sub(1, 1) == "3" then
			Retreat.Paint(m, back) -- (back to the plank from the three keys' block)
		end
		setText(R.Button, back and "Engage" or "Retreat")
		local color = back and SIGN.Red or KB.Face
		if R.Button.BackgroundColor3 ~= color then
			signBlock(R.Button, color, back and SIGN.RedLip or SIGN.StoneLip, KB.Ink, K.PLANK_LIP, K.PLANK_EDGE)
			R.Stroke.Thickness = 3
			R.Key.TextColor3 = R.Button.TextColor3
		end
	end
	local left = cdLeft(B, "Retreat", nil, now)
	setVisible(R.Sweep, left > 0.05)
	if left > 0.05 then
		R.Sweep.Size = UDim2.fromScale(clamp(left / cdLen(B, "Retreat"), 0, 1), 1)
	end
	local pulse = back and not Me.LowGraphics()
	if R.Button:GetAttribute("Pulse") ~= pulse then
		R.Button:SetAttribute("Pulse", pulse)
	end
	local a = pulse and (0.25 + 0.25 * sin(now * K.RETREAT_PULSE)) or 0
	if abs(R.Stroke.Transparency - a) > 0.02 then
		R.Stroke.Transparency = a
	end
end

----------------------------------------------------------------------
-- bug batch 6: OUT OF THE FIGHT AREA (boss raid fighters). The server watches where my character is (BattleService Raid.watchArea:
-- the floor with its podium wall, or the Raid pocket's sand, + a 4-stud slack) and after 0.5 s outside sends BattleState "Area"
-- { Out = true, Left = 3 }; Left seconds later it takes me out of the raid exactly as LEAVE does, unless I step back in ({ Out =
-- false }). The banner only shows what the server said: "Back to the fight! 3", 2, 1 on the client clock, holding 1 until the
-- server's End or Out = false. Wide screens: centred, its top just under whatever the top band holds in its column (the top card
-- with the boss bar, the fighter's cards, the enemy list, the currency pills, LEAVE). Phones (Compact): the top band has no room
-- left (under it is the screen's middle), so the banner lies over the top card, a little bigger than it, for those seconds.
----------------------------------------------------------------------
function AreaWarn.Make(parent)
	-- (kit-b U9-6) a deep red sign in its gold edge with its lip, cream letters (no glow, no corner)
	local b = label(parent, "", "Title", K.AREA_TEXT, { Name = "AreaWarn", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(K.AREA_W, K.AREA_H), TextYAlignment = Enum.TextYAlignment.Top, Visible = false, ZIndex = 7 })
	b:SetAttribute("BaseText", K.AREA_TEXT)
	signBlock(b, SIGN.RedLip, SIGN.RoofEdge, SIGN.Stone, K.PLANK_LIP, K.PLANK_EDGE)
	signEdge(b, SIGN.Gold, K.PLANK_EDGE)
	make("UIPadding", { PaddingTop = UDim.new(0, 8) }, b)
	local sub = label(b, "Or you leave the raid.", "Body", K.AREA_SUB_TEXT, { Name = "Sub", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 24), TextColor3 = SIGN.Stone, TextWrapped = true, ZIndex = 8 })
	sub:SetAttribute("BaseText", K.AREA_SUB_TEXT)
	Hud.area = b
	return b
end

-- the server's "Area" message for the drawn battle (another battle's, a spectator's or an ended one's is ignored)
function AreaWarn.Set(payload, battleId)
	local B = St.battle
	if type(payload) ~= "table" or not B or not B.Fighter or B.ended or B.Mode ~= "Raid" then
		return
	end
	local id = payload.BattleId or battleId
	if id ~= B.Id then
		return
	end
	if payload.Out ~= true then
		AreaWarn.Hide()
		return
	end
	local left = clamp(floor(num(payload.Left, 3) + 0.5), 1, 9)
	AreaWarn.battleId = B.Id
	AreaWarn.untilT = os.clock() + left
	AreaWarn.shown = nil
	if Hud.m then
		AreaWarn.Place(Hud.m, B)
		Hud.FixText(Hud.area, Hud.m.F)
	end
	AreaWarn.Update(B, os.clock())
end

function AreaWarn.Hide()
	AreaWarn.untilT = nil
	AreaWarn.battleId = nil
	AreaWarn.shown = nil
	if Hud.area then
		Hud.area.Visible = false
	end
end

-- a design-px rect { x0, y0, x1, y1 } of a shown HUD part placed by offsets (its AnchorPoint applied), nil when hidden
function AreaWarn.rectOf(obj, m)
	if not obj or not obj.Visible then
		return nil
	end
	local p, sz, a = obj.Position, obj.Size, obj.AnchorPoint
	local w, h = sz.X.Offset + sz.X.Scale * m.W, sz.Y.Offset + sz.Y.Scale * m.H
	local x = p.X.Offset + p.X.Scale * m.W - a.X * w
	local y = p.Y.Offset + p.Y.Scale * m.H - a.Y * h
	return { x, y, x + w, y + h }
end

-- centred; its top under every top-band part in its column (each push can uncover another: a few passes)
function AreaWarn.Place(m, B)
	local b = Hud.area
	if not b then
		return
	end
	if not B or B ~= St.battle or AreaWarn.battleId ~= B.Id or AreaWarn.untilT == nil then
		b.Visible = false
		return
	end
	local size = (m.Compact and Hud.topRect and Hud.top.Visible) and K.AREA_TEXT_COMPACT or K.AREA_TEXT
	if b:GetAttribute("BaseText") ~= size then
		b:SetAttribute("BaseText", size)
		b.TextSize = size
	end
	if size == K.AREA_TEXT_COMPACT then
		local r = Hud.topRect
		b.Size = UDim2.fromOffset(r[3] - r[1] + 8, r[4] - r[2] + 8)
		b.Position = UDim2.fromOffset((r[1] + r[3]) / 2, r[2] - 4)
		b.Visible = true
		return
	end
	local w = min(K.AREA_W, m.W - 2 * K.EDGE)
	local h = K.AREA_H
	local x0, x1 = m.W / 2 - w / 2, m.W / 2 + w / 2
	local rects = {}
	for _, obj in ipairs({ Hud.top, Hud.team, Hud.enemies, Hud.leave }) do
		rects[#rects + 1] = AreaWarn.rectOf(obj, m)
	end
	local curBottom, curLeft, curRight = Hud.CurrencyTop(m)
	if curBottom > 0 then
		rects[#rects + 1] = { curLeft, 0, curRight, curBottom }
	end
	local y = K.EDGE
	for _ = 1, 6 do
		local moved = false
		for _, r in ipairs(rects) do
			if r[1] < x1 and r[3] > x0 and r[2] < y + h + 8 and r[4] + 8 > y then
				y = r[4] + 8
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	-- (held calls I3: the raid card grew by the share row, and at 1280 x 720 the banner under it reached 272 px of the
	-- 252 px top band) where the banner under the card would leave the top band (35 % of the height), it takes the
	-- card's place, as a phone's does
	local bandBottom = (m.VY * 0.35 - (m.Inset or 0)) / max(0.05, m.F)
	if y + h > bandBottom and Hud.topRect and Hud.top.Visible then
		local r = Hud.topRect
		b.Size = UDim2.fromOffset(r[3] - r[1] + 8, r[4] - r[2] + 8)
		b.Position = UDim2.fromOffset((r[1] + r[3]) / 2, r[2] - 4)
		b.Visible = true
		return
	end
	b.Size = UDim2.fromOffset(w, h)
	b.Position = UDim2.fromOffset(m.W / 2, y)
	b.Visible = true
end

-- 10 Hz: 3, 2, 1 (holds 1); a banner of a battle no longer drawn goes
function AreaWarn.Update(B, now)
	local b = Hud.area
	if not b or AreaWarn.untilT == nil then
		return
	end
	if not B or B ~= St.battle or B.ended or AreaWarn.battleId ~= B.Id then
		AreaWarn.Hide()
		return
	end
	local secs = max(1, math.ceil(AreaWarn.untilT - now - 1e-6))
	if AreaWarn.shown ~= secs then
		AreaWarn.shown = secs
		setText(b, "Back to the fight! " .. secs)
	end
end

----------------------------------------------------------------------
-- Phase 4: unit cards (src/client/UI/PetCard.lua; ARCHITECTURE_V3.md "Phase 4 build contract" 3.9)
----------------------------------------------------------------------
-- the card above every pet unit: own pets "Unit" (level + HP + SPECIAL + XP), a teammate's "Ally" (level + HP),
-- enemies / NPCs "Enemy" (level + HP in red). The billboard keeps the Phase 3 name HpBar (its HP fill is
-- Plate.Hp.Fill). Fills are written only when the snapshot changed a value (Cards.Live), never per frame.
function Cards.ModeOf(u)
	if u.mine then
		return "Unit"
	elseif u.ally then
		return "Ally"
	end
	return "Enemy"
end

function Cards.Add(B, u, root)
	local h = (u.height or 3) / 2 + 0.9
	local ok, c = false, nil
	if Mods.PetCard and type(Mods.PetCard.New) == "function" then
		ok, c = pcall(Mods.PetCard.New, root, Cards.ModeOf(u), h, { Parent = u.model, Name = "HpBar" })
	end
	if not ok or type(c) ~= "table" then
		if Mods.PetCard then
			warnOnce("card", "PetCard.New failed: " .. tostring(c))
		end
		addBar(u, root, h) -- the Phase 3 bar (a build without PetCard)
		return
	end
	u.card = c
	u.cardWrites = 0
	u.cardHp, u.cardMeter, u.cardLives = nil, nil, -1
	Cards.Static(u)
	Cards.Live(u)
	if u.crowned then
		pcall(Ring.Tag, B, u, root, h)
	end
end

function Cards.Free(u)
	if u.card then
		pcall(u.card.Destroy, u.card)
		u.card = nil
	end
end

-- the XP curve (TycoonCatalog.XpToNext; nil past the cap) and the pet's cap (PetCatalog: 100 for every rarity)
function Cards.Need(level)
	local TC = Mods.Tycoon
	if TC and type(TC.XpToNext) == "function" then
		local ok, need = pcall(TC.XpToNext, level)
		need = ok and tonumber(need) or nil
		if need and need > 0 and need < math.huge then
			return need
		end
	end
	return nil
end

function Cards.Cap(u)
	if PetCatalog then
		if type(PetCatalog.LevelCap) == "function" then
			local ok, cap = pcall(PetCatalog.LevelCap, u.info and u.info.petId)
			if ok and tonumber(cap) then
				return tonumber(cap)
			end
		end
		if type(PetCatalog.MaxPetLevel) == "function" then
			local ok, cap = pcall(PetCatalog.MaxPetLevel)
			if ok and tonumber(cap) then
				return tonumber(cap)
			end
		end
		if tonumber(PetCatalog.MaxLevel) then
			return tonumber(PetCatalog.MaxLevel)
		end
	end
	return math.huge
end

-- XP bar: xp / xpNext; the server leaves xpNext out at the cap (a full bar); 0 when the XP is unknown
function Cards.XpFrac(u)
	if u.xp == nil then
		return 0
	end
	local need = u.xpNext
	if need == nil or need ~= need or need >= math.huge then
		return 1
	end
	return clamp(u.xp / max(1, need), 0, 1)
end

-- level, stars and XP (on Start, after the rewards, on a State change)
function Cards.Static(u)
	local c = u.card
	if not c then
		return
	end
	c:SetLevel(u.level, u.evo, false)
	if u.mine then
		c:SetXp(Cards.XpFrac(u))
	end
end

-- HP and SPECIAL from the latest snapshot values (called only when one of them changed)
function Cards.Live(u)
	local c = u.card
	if not c then
		return
	end
	if u.cardHp ~= u.hp then
		u.cardHp = u.hp
		c:SetHp(clamp(u.hp / u.maxHp, 0, 1))
		u.cardWrites = (u.cardWrites or 0) + 1
	end
	if u.cardMeter ~= u.meter then
		u.cardMeter = u.meter
		if u.mine then
			local frac = clamp(u.meter / METER_MAX, 0, 1)
			c:SetSpecial(frac, frac >= 1 and u.special ~= nil)
			u.cardWrites = (u.cardWrites or 0) + 1
		end
	end
	-- Phase 5: a player fighter's lives as pips (PetCard:SetLives); NPC units have none
	if u.cardLives ~= u.lives then
		u.cardLives = u.lives
		local player = u.owner ~= nil and St.battle ~= nil and St.battle.Names[tostring(u.owner)] ~= nil
		if type(c.SetLives) == "function" and player and not u.benched then
			pcall(c.SetLives, c, u.lives, max(3, u.lives or 0))
		elseif type(c.SetLives) == "function" then
			pcall(c.SetLives, c, nil)
		end
	end
end

-- a raid spectator who joins the fight: the card switches its mode with the side
function Cards.Restyle(u)
	if u.card then
		u.card:SetMode(Cards.ModeOf(u))
		u.cardHp, u.cardMeter = nil, nil
		Cards.Static(u)
		Cards.Live(u)
	end
end

-- display only: the fight's XP (End.Rewards.Xp per team pet) moves my cards' XP bars (levels roll over on the curve);
-- the next Start / the profile mirror bring the server's numbers
function Cards.AddXp(u, xp)
	if u.xp == nil or xp <= 0 then
		return
	end
	u.xp = u.xp + xp
	local cap, guard = Cards.Cap(u), 0
	while u.xpNext and u.xpNext < math.huge and u.xp >= u.xpNext and guard < 200 do
		u.xp = u.xp - u.xpNext
		u.level = u.level + 1
		guard = guard + 1
		u.xpNext = (u.level < cap) and Cards.Need(u.level) or nil
	end
	Cards.Static(u)
end

function Cards.AfterFight(B, payload)
	local rw = type(payload) == "table" and type(payload.Rewards) == "table" and payload.Rewards or nil
	local xp = rw and num(rw.Xp, 0) or 0
	if xp <= 0 or not B.Fighter or payload.Spectator == true then
		return
	end
	for _, u in pairs(B.mine) do
		Cards.AddXp(u, xp)
	end
end

-- the profile mirror (State.PetLevel) only ever moves a card forward (a stale mirror never undoes the rewards)
function Cards.FromState(B)
	local S = Mods.State
	if not B or not B.Fighter or not S or type(S.PetLevel) ~= "function" then
		return
	end
	if type(S.IsLoaded) == "function" and not S.IsLoaded() then
		return
	end
	for _, u in pairs(B.mine) do
		local key = u.info and u.info.key
		if type(key) == "string" and u.xp ~= nil then
			local ok, lv, xp = pcall(S.PetLevel, key)
			lv, xp = ok and tonumber(lv) or nil, ok and tonumber(xp) or nil
			if lv and xp and (lv > u.level or (lv == u.level and xp > u.xp)) then
				u.level, u.xp = lv, xp
				u.xpNext = (lv < Cards.Cap(u)) and Cards.Need(lv) or nil
				Cards.Static(u)
			end
		end
	end
end

----------------------------------------------------------------------
-- Phase 4: the Champion Ring HUD (contract 3.8)
----------------------------------------------------------------------
Ring.GOLD = Color3.fromRGB(250, 190, 56) -- the ring's champion gold (ArenaBuilder's Ring.Color)
Ring.VIOLET = Color3.fromRGB(156, 96, 238)
Ring.INTERMISSION = tonumber(BattleCatalog and type(BattleCatalog.Ring) == "table" and BattleCatalog.Ring.Intermission) or 3
Ring.LINGER = 15 -- seconds a won round's floor waits for the next Start (BattleService sends it after INTERMISSION)

function Ring.IsFinal(payload)
	return type(payload) == "table" and type(payload.Rewards) == "table" and payload.Rewards.Final == true
end

-- a won round that the next one follows: End.Rewards.Next (never the run's final End)
function Ring.IsNext(B, payload)
	local rw = type(payload.Rewards) == "table" and payload.Rewards or nil
	return B.Mode == "Ring" and rw ~= nil and rw.Next ~= nil and rw.Final ~= true
		and (payload.Won == true or payload.Outcome == "Win" or rw.Won == true)
end

function Ring.Money(n)
	return "$" .. Theme.Short(num(n, 0))
end

function Ring.TitleText(B)
	local round = B.Round > 0 and B.Round or 1
	local best = B.Ring and num(B.Ring.Best, 0) or 0
	if Hud.m and Hud.m.Compact then
		-- (a phone's mode line is short: the gold card says it is the ring)
		return best > 0 and ("Round " .. round .. " - Best " .. best) or ("Ring - Round " .. round)
	end
	if best > 0 then
		return "CHAMPION RING - Round " .. round .. " - Best " .. best
	end
	return "CHAMPION RING - Round " .. round
end

-- the champion is built wearing PetBuilder's voxel crown accessory (a copy of its definition, cached by look)
function Ring.Crowned(def)
	if type(def) ~= "table" or type(def.Look) ~= "table" then
		return def
	end
	local copy = {}
	for k, v in pairs(def) do
		copy[k] = v
	end
	local look = {}
	for k, v in pairs(def.Look) do
		look[k] = v
	end
	look.Accessory = "Crown"
	copy.Look = look
	return copy
end

-- the champion's name tag: a pixel billboard above its card (same anchor; the tag sits at the top of a taller,
-- transparent frame, so it keeps a fixed pixel gap above the card at any distance)
function Ring.Tag(B, u, root, h)
	local champ = B.Ring and type(B.Ring.Champion) == "table" and B.Ring.Champion or {}
	local name = tostring(champ.Name or u.name or "Champion")
	if not string.find(name, "^Champion") then
		name = "Champion " .. name
	end
	local px = Theme.ScaledSize(22, 16)
	local th = Theme.ScaledSize(32, 24)
	local gap = Theme.ScaledSize(8, 5)
	local cardH = (u.card and u.card.Gui and u.card.Gui.Size.Y.Offset) or th
	local w = floor(min(Theme.ScaledSize(300, 220), textWidth(name, px) + Theme.ScaledSize(30, 22)))
	local gui = make("BillboardGui", {
		Name = "ChampionTag",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Adornee = root,
		Size = UDim2.fromOffset(w, cardH + 2 * (th + gap)),
		StudsOffset = Vector3.new(0, h, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = K.BAR_DISTANCE,
		ResetOnSpawn = false,
	})
	-- (world signs kit-b, audit item 31: the navy rounded plate in a gold ring went) a stone card in a mitred wood edge,
	-- its lip in the ring's gold (WorldTag.LipOf), the name in the kit's brown ink, no outline. The card is inset by its
	-- edge (drawn outside it) so the billboard keeps the edge whole; the name sits above the lip
	local WorldTag = require(Shared:WaitForChild("WorldTag"))
	local edge = WorldTag.Sizes.Edge
	local lip = Theme.ScaledSize(WorldTag.Sizes.Lip, 4)
	local plate = make("Frame", { Name = "Plate", BorderSizePixel = 0, Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -2 * edge, 0, th) }, gui)
	WorldTag.Block(plate, SIGN.Stone, WorldTag.LipOf(Ring.GOLD), SIGN.Wood, edge, lip)
	WorldTag.Text(plate, "Name", name, "Heading", px, SIGN.Text, {
		Size = UDim2.new(1, 0, 1, -lip),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	gui.Parent = u.model
	u.tag = gui
end

-- "Win: +$X +Y XP" (BattleCatalog.RingRewards with the plot's IncomePerSecond, display only: the server pays)
function Ring.Income()
	local index = LocalPlayer and LocalPlayer:GetAttribute(Config.Attr.SpotIndex or "SpotIndex")
	if type(index) ~= "number" then
		return 0
	end
	local folder = Ring.plot
	if not (folder and folder.Parent and folder:GetAttribute("SpotIndex") == index) then
		local lobby = workspace:FindFirstChild("NimbusLobby")
		folder = lobby and lobby:FindFirstChild(string.format("Spot_%02d", index), true) or nil
		Ring.plot = folder
	end
	local value = folder and folder:GetAttribute("IncomePerSecond")
	return type(value) == "number" and value or 0
end

function Ring.Preview(B)
	if B.ringPreview then
		return B.ringPreview
	end
	local round = B.Round > 0 and B.Round or 1
	local best = B.Ring and num(B.Ring.Best, 0) or 0
	local cfg = BattleCatalog and type(BattleCatalog.Ring) == "table" and BattleCatalog.Ring or {}
	local every = num(cfg.BossEvery, 10)
	local champ = B.Ring and type(B.Ring.Champion) == "table" and B.Ring.Champion or {}
	local p = { Round = round, Record = round > best, Boss = champ.Boss == true or (every > 0 and round % every == 0), Cash = 0, Xp = 0, Tokens = 0 }
	if BattleCatalog and type(BattleCatalog.RingRewards) == "function" then
		local ok, r = pcall(BattleCatalog.RingRewards, round, Ring.Income(), p.Record)
		if ok and type(r) == "table" then
			p.Cash, p.Xp, p.Tokens = num(r.Cash, 0), num(r.Xp, 0), num(r.Tokens, 0)
		end
	end
	B.ringPreview = p
	return p
end

-- the info row of the top card: ring (win pay, record, boss round)
function Ring.BuildInfo(top)
	local info = make("Frame", { Name = "RingInfo", BackgroundTransparency = 1, Visible = false }, top)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }, info)
	Hud.info = info
	Hud.infoWin = smallPill(info, "", Theme.Currency.Cash.Color, { Name = "WinPay", LayoutOrder = 1 })
	Hud.infoRecord = smallPill(info, "RECORD x3", Ring.GOLD, { Name = "Record", LayoutOrder = 2, Visible = false })
	Hud.infoBoss = smallPill(info, "BOSS", Ring.VIOLET, { Name = "Boss", LayoutOrder = 3, Visible = false })
end

function Ring.LayoutInfo(B, topW, y)
	local info = Hud.info
	if not info then
		return y
	end
	local ring = B.Mode == "Ring" and B.Fighter
	if not ring then
		info.Visible = false
		return y
	end
	info.Visible = true
	Hud.infoWin.Visible = ring
	Hud.infoRecord.Visible = false
	Hud.infoBoss.Visible = false
	if ring then
		local p = Ring.Preview(B)
		-- (a compact top card drops the "Win:" so the pills fit its width)
		local compact = Hud.m and Hud.m.Compact
		setText(Hud.infoWin, (compact and "+" or "Win: +") .. Ring.Money(p.Cash) .. "  +" .. Theme.Short(p.Xp) .. " XP")
		Hud.infoRecord.Visible = p.Record and B.Round > 1
		Hud.infoBoss.Visible = p.Boss
	end
	info.Position = UDim2.fromOffset(K.PAD, y)
	info.Size = UDim2.fromOffset(topW - 2 * K.PAD, 26)
	return y + 30
end

-- the side card between two rounds: "Round 8 won!" / "+$319  +68 XP" / "Round 9 in 3" (never the screen centre:
-- where the commands were on a wide screen, under the team cards on a tall phone, at the right edge in landscape)
function Ring.EnsureNext()
	if Hud.next and Hud.next.Parent then
		return Hud.next
	end
	if not Hud.root then
		return nil
	end
	-- (kit-b U9-6) a stone card with a gold lip; its heading is the plain kit B title (a card heading, not a window's name)
	local f = neonCard(Hud.root, "NextRoundCard", SIGN.Gold, { Visible = false }).Root
	Hud.next = f
	Hud.nextTitle = Theme.StyleTitle(label(f, "", "Title", 28, { Name = "Title", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink }), "Section")
	Hud.nextLine = label(f, "", "Heading", 21, { Name = "Pay", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink })
	-- (held calls C21) the pay line's second row (the parts that do not fit the first: Ring.PayRows) and the round's level
	-- ups after the last part: "3 level ups!" (Ups), or the up-chevron and the count where the words do not fit (UpsChevron)
	Hud.nextLine2 = label(f, "", "Heading", 21, { Name = "Pay2", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink, Visible = false })
	Hud.nextUps = label(f, "", "Heading", 21, { Name = "Ups", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SIGN.Good, Visible = false })
	Hud.nextUpsChevron = label(f, "", "Heading", 21, { Name = "UpsChevron", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SIGN.Good, Visible = false })
	PixelIcon.Lead(Hud.nextUpsChevron, "up", { Gap = 4 })
	Hud.nextExtra = label(f, "", "Label", 18, { Name = "Extra", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SIGN.GrassLip })
	Hud.nextCount = label(f, "", "Display", 24, { Name = "Countdown", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KB.Ink })
	Hud.nextBar = timerBlocks(f, "Timer") -- (LOOK-ui2: was an 8 px flat gold line) five gold kit blocks
	SignKit.Nails(f, { Inset = 5, ZIndex = 3 })
	Hud.nextLeave = Leave.Make(f, 20) -- LEAVE between two rounds (BattleService takes "Forfeit" during the intermission)
	return f
end

function Ring.ShowNext(B, payload)
	local rw = payload.Rewards
	local round = num(rw.Round, B.Round)
	B.ringNext = {
		Round = round,
		Next = num(rw.Next, round + 1),
		Cash = num(rw.Cash, 0),
		Xp = num(rw.Xp, 0),
		Tokens = num(rw.Tokens, 0),
		Record = rw.Record == true,
		LevelUps = max(0, floor(num(rw.LevelUps, 0))), -- (held calls C21: the round's level ups ride here, no toast)
		At = os.clock(),
		Seconds = Ring.INTERMISSION,
	}
	if rw.Record == true and B.Ring then
		B.Ring.Best = max(num(B.Ring.Best, 0), round)
	end
	St.next = B.ringNext
	St.result = nil
	if Hud.result then
		Hud.result.Visible = false
	end
	pcall(Hud.Rebuild) -- top card + team stay, the commands go, Ring.PlaceNext shows the side card
	BattleController._wake()
end

-- (held calls C21, review 9: "+$279   +79 XP   +5 tokens   3 level ups!" must stand whole on a landscape phone's card)
-- the pay line's parts in reading order over at most two rows of `inner` design px (a part never cut: one that does not
-- fit the row starts the next), then the level ups after the last part: the words where they fit there, else the
-- up-chevron and the count (PixelIcon "up", 4 px gap), else the words alone on the next row. Measured at the line's own
-- font (Heading `size`: 21, or the floor's size Ring.PlaceNext tries on a landscape phone; measureW: Theme.Measure, never
-- under 0.56 em a letter, 4% to spare).
-- -> { Rows = { text, ... }, Form = "words" | "chevron" | nil, Words, Row, X (design px from the row's left), Size, Fits }.
-- (Fable gate round 2) Fits: every row within `inner` (a third part joins the second row whatever its width: the server's
-- boss round with a five-figure Cash drew "+240 XP   +100 tokens" 1.8 px past the 640 x 360 card at 21 px)
function Ring.PayRows(parts, ups, inner, size)
	local SEP = "   "
	size = tonumber(size) or 21
	local rows = {}
	for _, p in ipairs(parts) do
		local last = rows[#rows]
		if last and (#rows >= 2 or measureW(last .. SEP .. p, "Heading", size) <= inner) then
			rows[#rows] = last .. SEP .. p
		else
			rows[#rows + 1] = p
		end
	end
	local fits = true
	for _, r in ipairs(rows) do
		fits = fits and measureW(r, "Heading", size) <= inner
	end
	local out = { Rows = rows, Size = size, Fits = fits }
	ups = floor(tonumber(ups) or 0)
	if ups <= 0 then
		return out
	end
	out.Words = (ups == 1) and "1 level up!" or (ups .. " level ups!")
	local rowW = measureW(rows[#rows] or "", "Heading", size)
	local gap = math.ceil(14 * size / 21) -- (the "   " between two parts: 14 at 21 px)
	local chevron = PixelIcon.Snap(size * 0.9) + 4 + measureW(tostring(ups), "Heading", size)
	if #rows == 0 then
		out.Form, out.Row, out.X = "words", 1, 0
	elseif rowW + gap + measureW(out.Words, "Heading", size) <= inner then
		out.Form, out.Row, out.X = "words", #rows, rowW + gap
	elseif rowW + gap + chevron <= inner then
		out.Form, out.Row, out.X = "chevron", #rows, rowW + gap
	else
		out.Form, out.Row, out.X = "words", #rows + 1, 0
	end
	return out
end

-- (look0 N2 re-look) an inline LEAVE's width on a card whose pay rows are `inner` design px wide: 92, narrower (down to
-- 76) where the countdown's short form "Next in 9" needs the room beside it
function Ring.InlineLeaveW(inner)
	local leaveW = 92
	if inner - 92 - 6 < 150 then
		local okN, mN = pcall(Theme.Measure, "Next in 9", "Display", 24)
		local need = (okN and typeof(mN) == "Vector2" and mN.X > 0) and (mN.X * 1.04 + 4) or 0
		leaveW = max(76, min(92, floor(inner - 6 - need)))
	end
	return leaveW
end

-- (held calls Fable gate round 1, C21: on a landscape phone LEAVE shares the countdown's row and stands up into the row above
-- it; the level-up part at that row's end lay on LEAVE's edge, 640 x 360's chevron 3 px into it, 812 x 375's "3 level ups!"
-- its descenders cut) the room, design px from the pay rows' left, that the row laid out last keeps for the level-up part:
-- up to LEAVE's box less its wood edge (K.PLANK_EDGE, drawn outside the box) and K.INK_AIR_PX of air (1 px spare)
function Ring.LeaveRoom(m, inner)
	return inner - Ring.InlineLeaveW(inner) - K.PLANK_EDGE - Hud.Air(m, K.INK_AIR_PX) - 1
end

-- (held calls Fable gate round 2, C21) the level-up words' width on a row of their own, design px at `size`: their real width
-- (Theme.Measure, which Roblox answers with the face) and 4 % to spare; 0.56 em a letter only where the measure gives
-- nothing. (measureW's floor counted "3 level ups!" 121 design px at 18 where it draws 99, and ruled the words out of the
-- plain round's own row at 640 x 360, 15 to 27 px short of LEAVE's ink at 568 x 320 to 736 x 414)
function Ring.WordsW(text, size)
	local ok, v = pcall(Theme.Measure, text, "Heading", size)
	local w = (ok and typeof(v) == "Vector2" and v.X > 0) and v.X or (#tostring(text) * size * 0.56)
	return math.ceil(w * 1.04)
end

-- (held calls Fable gate round 1, C21; round 2: the words first, review C's rule) every place the level-up part may take on
-- Ring.PayRows' rows `p`, in the card's order: the words before the chevron (the chevron only where every words form reaches
-- past DASH or LEAVE) - the words after the last part, the words at the end of an earlier row (the parts' reading order
-- given up), the words on a row of their own (Ring.WordsW), then the chevron after the last part, at the end of an earlier
-- row, on a row of its own. `lastRoom` (nil: none; Ring.LeaveRoom where LEAVE is inline and stands up into the pay rows'
-- last one, no record line between): a level-up part on the row laid out last (the last pay row, or its own row) ends
-- there; on an earlier row it has the whole `inner`. -> { pay, ... } in the Ring.PayRows shape, each with its Rank (1 the
-- words on a pay row, 2 the words on a row of their own, 3 the chevron on a pay row, 4 the chevron on a row of its own);
-- just `p` for a round without level ups
function Ring.UpsPlaces(p, inner, lastRoom)
	if not p.Words then
		return { p }
	end
	local size, rows = p.Size, p.Rows
	local n = #rows
	local gap = math.ceil(14 * size / 21)
	local wordsW = measureW(p.Words, "Heading", size)
	local count = p.Words:match("^(%d+)") or "1"
	local chevW = PixelIcon.Snap(size * 0.9) + 4 + measureW(count, "Heading", size)
	local function place(form, row, x, partW, rank)
		local room = (row >= n and lastRoom) and min(inner, lastRoom) or inner
		if x + partW <= room then
			return { Rows = rows, Size = size, Words = p.Words, Form = form, Row = row, X = x, Rank = rank, Fits = p.Fits }
		end
		return nil
	end
	local function endOf(k)
		return measureW(rows[k], "Heading", size) + gap
	end
	if n == 0 then
		return { { Rows = rows, Size = size, Words = p.Words, Form = "words", Row = 1, X = 0, Rank = 2, Fits = p.Fits } }
	end
	local out = {}
	local function add(q)
		if q then
			out[#out + 1] = q
		end
	end
	add(place("words", n, endOf(n), wordsW, 1))
	for k = n - 1, 1, -1 do
		add(place("words", k, endOf(k), wordsW, 1))
	end
	add(place("words", n + 1, 0, Ring.WordsW(p.Words, size), 2))
	add(place("chevron", n, endOf(n), chevW, 3))
	for k = n - 1, 1, -1 do
		add(place("chevron", k, endOf(k), chevW, 3))
	end
	add(place("chevron", n + 1, 0, chevW, 4))
	if #out == 0 then
		out[1] = { Rows = rows, Size = size, Words = p.Words, Form = "chevron", Row = n + 1, X = 0, Rank = 4, Fits = p.Fits }
	end
	return out
end

function Ring.PlaceNext(B)
	local nx = B and B.ringNext
	if not nx then
		if Hud.next then
			Hud.next.Visible = false
		end
		return
	end
	local f = Ring.EnsureNext()
	if not f then
		return
	end
	local m = Hud.m or Hud.Metrics()
	setText(Hud.nextTitle, "Round " .. nx.Round .. " won!")
	-- (held calls C21) the pay line: "+$279   +79 XP   +5 tokens   3 level ups!" (the Tokens on it, no longer on the green
	-- extra line), laid out by Ring.PayRows once the card's width is known
	local parts = { "+" .. Ring.Money(nx.Cash), "+" .. Theme.Short(nx.Xp) .. " XP" }
	if nx.Tokens > 0 then
		parts[#parts + 1] = "+" .. Theme.Short(nx.Tokens) .. " tokens"
	end
	local extra = {}
	if nx.Record then
		extra[#extra + 1] = "New record! Cash x3"
	end
	Hud.nextExtra.Visible = #extra > 0
	setText(Hud.nextExtra, table.concat(extra, "  "))
	local w
	local portraitTop = nil
	if not m.Compact then
		-- where the action cluster was (bottom right)
		w = 380
		f.AnchorPoint = Vector2.new(1, 1)
		f.Position = UDim2.new(1, -K.EDGE, 1, -K.EDGE)
	else
		-- the right edge, under the currency pills / the top card when they reach there; never the screen centre
		w = m.Landscape and max(240, min(320, floor(m.W * 0.3) - 16)) or min(340, m.W - 24)
		local y0 = 6
		local cb = Hud.CurrencyTop(m)
		if cb > 0 then
			y0 = cb + 6
		end
		local tr = Hud.topRect
		if tr and Hud.top.Visible and tr[3] > m.W - w - 20 then
			-- a landscape phone: narrow the card to stay beside the top card (below it would reach the DASH button)
			-- (kitb-matchhud look0 N2, kit-b's own: 10 design px left the top card's hard shadow on the card's frame, 0 px of
			-- air at 640 x 360 / 667 x 375) its shadow, the card's 2 px frame and K.INK_AIR_PX of air at the least
			local w2 = m.W - 8 - (tr[3] + max(10, Hud.Air(m, K.SHADOW_PX + 2 + K.INK_AIR_PX)))
			if m.Landscape and w2 >= 220 then
				w = w2
			else
				y0 = max(y0, tr[4] + 8)
			end
		end
		if m.Landscape then
			f.AnchorPoint = Vector2.new(1, 0)
			f.Position = UDim2.fromOffset(m.W - 8, y0)
			nx.LandTop = y0 -- (review C: the card's top, for Ring.DashLimit below)
		else
			-- a tall phone: under the top card at the right (clear of the fighter block), above the screen centre;
			-- else the lower right above the jump / RUN buttons (placed once the card's height is known)
			portraitTop = (tr and Hud.top.Visible) and (tr[4] + 8) or y0
			if Hud.team.Visible then
				local teamRight = Hud.team.Position.X.Offset + Hud.team.Size.X.Offset
				local teamBottom = Hud.team.Position.Y.Offset + Hud.team.Size.Y.Offset
				if Hud.bandOn and Hud.fighterCard then
					-- (kitb-matchhud look0 N2: with the ring's strip across the top - kit-b backlog 9 - the team stands under it
					-- and the card, placed under the strip, found the fighter card's whole width there, fell back to 340 wide and
					-- lay 32.8 px on the helpers at 360 x 640) it starts under the fighter card, its edge and shadow (Hud.TeamGap;
					-- the card's own frame 2 px more), beside the helpers alone, as it did under kit-b's top card beside the
					-- fighter card
					portraitTop = max(portraitTop, Hud.team.Position.Y.Offset + Hud.fighterCard.Root.Size.Y.Offset + Hud.TeamGap(m) + Hud.Air(m, 2))
				end
				if Hud.fighterCard and portraitTop >= Hud.team.Position.Y.Offset + Hud.fighterCard.Root.Size.Y.Offset then
					-- (only the helpers reach down here: their column, or P2 fix A r1's row of two)
					teamRight = Hud.team.Position.X.Offset + (Hud.helperHolder and Hud.helperHolder.Size.X.Offset or Hud.helperCellW or 0)
				end
				if teamBottom > portraitTop then
					-- ((look0 N2, kit-b's own: 8 design px left the two frames 1.8 - 2.4 px apart) K.INK_AIR_PX more)
					w = min(w, m.W - 8 - teamRight - 8 - Hud.Air(m, K.INK_AIR_PX))
				end
			end
			if w < 240 then
				w = min(340, m.W - 24)
				portraitTop = nil
			end
		end
	end
	local inner = w - 2 * K.PAD - 8
	-- (Fable gate round 2) the title inside the card: "ROUND 10 WON!" (a boss round's two-digit round) at 28 px ran 2.4 px
	-- (667 x 375) and 3.1 px (640 x 360) past the card's edge, on 7c3b57b1 as on held-calls; a longer title steps its size
	-- down to the inner width (Theme.Measure, 4 % spare), never under the floor size
	do
		local ok, v = pcall(Theme.Measure, Hud.nextTitle.Text, "Title", 28)
		local tw = (ok and typeof(v) == "Vector2" and v.X > 0) and v.X * 1.04 or 0
		local size = (tw > inner) and max(math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6), math.floor(28 * inner / tw)) or 28
		Hud.nextTitle.TextSize = size
		Hud.nextTitle:SetAttribute("BaseText", size) -- (Hud.FixText puts a label back to its BaseText)
	end
	local pay = Ring.PayRows(parts, nx.LevelUps or 0, inner)
	-- a landscape phone: LEAVE shares the countdown's row (the card stays clear of the DASH / RUN buttons under it)
	local inline = m.Compact and m.Landscape and Leave.Allowed(B)
	-- (review C, C21: at 640 x 360 the Tokens round's card stood 6.6 px on DASH, its plain round's 3.9 px from the toast
	-- strip; at 667 x 375 / 844 x 390, where the card's taller form stays clear, the chevron hid the words) a landscape
	-- phone's card picks the first of its forms whose box keeps its ink 4 px off DASH's (Ring.NextForms): the level ups in
	-- words on the pay line's row, in words on a row of their own, as the chevron, then the same at the readability floor's
	-- size, then with the rows' steps tightened to that size. (Fable gate round 1) Every form keeps the level-up part off the
	-- inline LEAVE's ink (Ring.UpsPlaces, Ring.LeaveRoom). (Fable gate round 2) The words first, review C's rule: the forms go
	-- by the place's rank (the words on a pay row, on a row of their own, the chevron on a pay row, on a row of its own), each
	-- over the size variants; LEAVE's room only where LEAVE stands up into the pay rows' last one (no record line between:
	-- round 1 gave it to the record round too, whose part then took a row of its own onto DASH, 667 x 375's approved C21_B
	-- scene 0.0 px from it); a variant whose pay rows run past the card (Ring.PayRows' Fits) only where every one does; and
	-- where the record line shows, two more forms where nothing else keeps clear of DASH (the server's Tokens round, a boss
	-- round's first win, always carries it: 11.4 px on DASH at 640 x 360): the card without its gold timer blocks (the
	-- countdown's words keep the time), then its record line's row and its top 4 px shorter (layRows' `shed`; the record line at the pay
	-- rows' tight step, the gate's first idea, put its words 3.2 px onto LEAVE's edge at 640 x 360). A portrait phone whose LEAVE shares the
	-- countdown's row takes the same forms against the room between the fighter card and RUN (below)
	local offLeave, placesSeen = {}, {}
	-- the card's forms in its order (`lastRoom`: Ring.UpsPlaces'; `seen`: write the tests' UpsPlaces / FormsOffLeave)
	local function formsFor(lastRoom, seen)
		local forms = {}
		local offSeen = {}
		local small = max(18, math.ceil(Hud.FloorPx() / max(0.05, m.F) - 1e-6))
		local sizes = (small < 21) and { { nil, false }, { small, false }, { small, true }, { small, 2 } } or { { nil, false }, { nil, true }, { nil, 2 } }
		local byRank, anyFits = {}, false
		for _, v in ipairs(sizes) do
			local rows = Ring.PayRows(parts, nx.LevelUps or 0, inner, v[1])
			anyFits = anyFits or rows.Fits
			local places = Ring.UpsPlaces(rows, inner, lastRoom)
			for _, p in ipairs(places) do
				local r = p.Rank or 0
				byRank[r] = byRank[r] or {}
				table.insert(byRank[r], { Pay = p, Tight = v[2] })
				if seen and p.Form and not v[2] then
					-- (the tests read them: every place in the card's order, "words/row2@21,words+/row3@18"; "+" a row of its own)
					placesSeen[#placesSeen + 1] = tostring(p.Form) .. ((p.Row > #rows.Rows) and "+" or "") .. "/row" .. tostring(p.Row) .. "@" .. tostring(p.Size)
				end
			end
			if seen and lastRoom then
				-- (the tests read them: the places LEAVE's edge alone ruled out, "words@18/row2")
				local kept = {}
				for _, p in ipairs(places) do
					kept[tostring(p.Form) .. tostring(p.Row)] = true
				end
				for _, p in ipairs(Ring.UpsPlaces(rows, inner, nil)) do
					local id = tostring(p.Form) .. "@" .. tostring(p.Size) .. "/row" .. tostring(p.Row)
					if p.Form and not kept[tostring(p.Form) .. tostring(p.Row)] and not offSeen[id] then
						offSeen[id] = true
						offLeave[#offLeave + 1] = id
					end
				end
			end
		end
		for r = 0, 4 do
			for _, fm in ipairs(byRank[r] or {}) do
				if fm.Pay.Fits or not anyFits then
					forms[#forms + 1] = fm
				end
			end
		end
		if #extra > 0 then
			local tightForms = {}
			for _, fm in ipairs(forms) do
				if fm.Tight then
					tightForms[#tightForms + 1] = fm
				end
			end
			for shed = 1, 2 do
				for _, fm in ipairs(tightForms) do
					forms[#forms + 1] = { Pay = fm.Pay, Tight = fm.Tight, Shed = shed }
				end
			end
		end
		return forms
	end
	local forms = { { Pay = pay } }
	if m.Compact and m.Landscape then
		forms = formsFor((inline and #extra == 0) and Ring.LeaveRoom(m, inner) or nil, true)
	end
	local tight, shed = false, 0
	local function usePay(p, t, sh)
		pay, tight, shed = p, (t == 2) and 2 or (t == true), tonumber(sh) or 0
		local chevronSize = Hud.nextUpsChevron.TextSize
		for _, l in ipairs({ Hud.nextLine, Hud.nextLine2, Hud.nextUps, Hud.nextUpsChevron }) do
			l.TextSize = pay.Size
			l:SetAttribute("BaseText", pay.Size)
		end
		if chevronSize ~= pay.Size or not Hud.nextUpsChevron:FindFirstChild("LeadIcon") then
			-- (the chevron as big as the line's text again; review C: its px a whole multiple of the screen's cells at that
			-- size, PixelIcon.Lead's Snap of the floor size's 0.9 em)
			PixelIcon.Lead(Hud.nextUpsChevron, "up", { Gap = 4 })
		end
		setText(Hud.nextLine, pay.Rows[1] or "")
		setText(Hud.nextLine2, pay.Rows[2] or "")
		Hud.nextLine2.Visible = pay.Rows[2] ~= nil
		Hud.nextUps.Visible = pay.Form == "words"
		Hud.nextUpsChevron.Visible = pay.Form == "chevron"
		setText(Hud.nextUps, pay.Words or "")
		setText(Hud.nextUpsChevron, tostring(nx.LevelUps or 0))
	end
	usePay(forms[1].Pay, forms[1].Tight, forms[1].Shed)
	-- the rows, top down; `inline`: LEAVE shares the countdown's row -> the card's height. (review C) `tight`: the title's and
	-- the pay rows' steps as tall as the floor-size text needs, not the 21 px line's; `tight` 2, the last form (640 x 360's
	-- Tokens round: the shortest card's hard shadow still stood 2.2 px from DASH's edge), the pay rows 2 px apart.
	-- (Fable gate round 2) `shed` 1: no timer blocks (the countdown's words keep the time; the card's foot is LEAVE's wood
	-- edge, K.INK_AIR_PX and the card's 6 px lip), the inline LEAVE and the countdown 4 px lower in their row: LEAVE's wood
	-- edge stands up into the record line's row, whose ink keeps 4 px off it now (0.8 on the base's card); 2: and the record
	-- line's row 4 px shorter, its ink as far off LEAVE as the base's, and the title 4 px nearer the card's top (640 x 360's
	-- boss round, whose card no form keeps 4 px off DASH: 0.6 px apart, held-calls 5.0 px over; base_reds.txt)
	local function layRows(inline)
		local y = K.PAD - ((shed >= 2) and 4 or 0)
		local rowStep = (tight == 2 and (pay.Size + 2)) or (tight and (pay.Size + 4)) or 28
		Hud.nextTitle.Position = UDim2.fromOffset(K.PAD + 4, y)
		-- (a tight form: the title's row as tall as its size needs, 30 at 28 px; a fitted title, smaller, takes less)
		local titlePx = Hud.nextTitle.TextSize
		Hud.nextTitle.Size = UDim2.fromOffset(inner, tight and (titlePx + 4) or 32)
		y = y + (tight and (titlePx + 2) or 34)
		-- the pay rows, the level-up part on the row PayRows put it (its own row when it fit after none)
		local payLabels = { Hud.nextLine, Hud.nextLine2 }
		for i = 1, 3 do
			local row = payLabels[i]
			if row and i <= #pay.Rows then
				row.Position = UDim2.fromOffset(K.PAD + 4, y)
				row.Size = UDim2.fromOffset(inner, tight and rowStep or 26)
			end
			if pay.Form and pay.Row == i then
				local ups = (pay.Form == "chevron") and Hud.nextUpsChevron or Hud.nextUps
				ups.Position = UDim2.fromOffset(K.PAD + 4 + pay.X, y)
				ups.Size = UDim2.fromOffset(max(10, inner - pay.X), tight and rowStep or 26)
			end
			if i <= max(#pay.Rows, pay.Row or 0) then
				y = y + rowStep
			end
		end
		if #extra > 0 then
			Hud.nextExtra.Position = UDim2.fromOffset(K.PAD + 4, y)
			Hud.nextExtra.Size = UDim2.fromOffset(inner, 22)
			y = y + ((shed >= 2) and 22 or 26)
		end
		-- (look0 N2 re-look: the landscape card, kept off the top card's shadow, is 5 design px narrower at 640 x 360 /
		-- 667 x 375 and 'Next in 3' ran under LEAVE) an inline LEAVE gives the countdown's short form its room, down to 76
		local leaveW = inline and Ring.InlineLeaveW(inner) or 92
		local countW = inline and (inner - leaveW - 6) or inner
		Hud.nextShort = countW < 150 -- ("Next in 3" when the row is short)
		local low = (inline and shed >= 1) and 4 or 0 -- (a shed form: LEAVE and the countdown 4 px lower in their row)
		Hud.nextCount.Position = UDim2.fromOffset(K.PAD + 4, y + (inline and 4 or 0) + low)
		Hud.nextCount.Size = UDim2.fromOffset(countW, 30)
		local countY = y
		y = y + (inline and 42 or 32)
		Hud.nextBar.Root.Position = UDim2.fromOffset(K.PAD + 4, y)
		Hud.nextBar.Root.Visible = shed < 1
		if shed < 1 then
			y = y + 14 + K.PAD
		elseif inline then
			-- (no timer blocks: LEAVE's wood edge K.INK_AIR_PX over the card's lip, neonCard's LipPx 6)
			y = y + K.PLANK_EDGE + Hud.Air(m, K.INK_AIR_PX) + 6
		else
			y = y + K.PAD
		end
		if inline then
			Leave.PlaceOnCard(m, B, w, countY + low, true, leaveW)
		else
			y = Leave.PlaceOnCard(m, B, w, y)
		end
		return y
	end
	local y = layRows(inline)
	if m.Compact and m.Landscape and #forms > 1 and nx.LandTop then
		-- (review C, C21) the first form whose card keeps clear of DASH (the shortest, the first of them, where none does:
		-- Fable gate round 1, the list now ends with the chevron on a row of its own, which is not the shortest)
		local limit = Ring.DashLimit(m, w)
		local tried = {}
		if limit and nx.LandTop + y > limit then
			local best = nil
			for _, fm in ipairs(forms) do
				usePay(fm.Pay, fm.Tight, fm.Shed)
				y = layRows(inline)
				-- ("words+/tight2@18/shed1:206.4": the form, "+" a row of its own, the steps, the size, the shed form, the bottom)
				tried[#tried + 1] = string.format("%s%s%s%s%s:%.1f", tostring(fm.Pay.Form), (fm.Pay.Form and fm.Pay.Row and fm.Pay.Row > #fm.Pay.Rows) and "+" or "",
					(fm.Tight == 2 and "/tight2") or (fm.Tight and "/tight") or "", fm.Pay.Size and ("@" .. fm.Pay.Size) or "", fm.Shed and ("/shed" .. fm.Shed) or "", nx.LandTop + y)
				if nx.LandTop + y <= limit then
					best = nil
					break
				end
				if not best or y < best.Y then
					best = { Form = fm, Y = y }
				end
			end
			if best then
				usePay(best.Form.Pay, best.Form.Tight, best.Form.Shed)
				y = layRows(inline)
			end
		end
		-- (the tests read them: the DASH limit and each form's box bottom, design px)
		f:SetAttribute("DashLimit", limit)
		f:SetAttribute("FormsTried", table.concat(tried, ","))
	end
	f:SetAttribute("FormsOffLeave", (#offLeave > 0) and table.concat(offLeave, ",") or nil)
	f:SetAttribute("UpsPlaces", (#placesSeen > 0) and table.concat(placesSeen, ",") or nil)
	local above = nil
	if m.Compact and not m.Landscape then
		local r = Hud.TouchRects(m)
		-- (kitb-matchhud look0 N2: the card's hard shadow and RUN's wood edge took 9 - 10 of the 12 screen px it kept over
		-- RUN's box: 2 - 3 px of air at 360 x 640 .. 430 x 932) K.INK_AIR_PX more
		above = (max(r.jump[4], r.run[4]) + 12 + K.INK_AIR_PX) / max(0.05, m.F)
		-- (look0 N2) under the ring's strip the card stands between the fighter card and RUN (portraitTop): where its rows
		-- are taller than that room (384 x 640), LEAVE shares the countdown's row, as on a landscape phone
		if Hud.bandOn and portraitTop and not inline and Leave.Allowed(B) and portraitTop + y > m.H - above then
			inline = true
			-- (held calls Fable gate round 1, C21: 360 x 640's chevron and 384 x 640's words ended the last pay row over the inline
			-- LEAVE's edge, 0 px of ink between) the level-up part off LEAVE's ink (its room only where no record line lies
			-- between the pay rows and LEAVE), the words first; (Fable gate round 2: round 1's first place, the words on a row of
			-- their own, took the record round's card 4 px onto the fighter card at 360 x 640 and 384 x 640, and the boss round's
			-- two pay rows and record line 4 px with no level up) the first of the landscape card's forms (formsFor) whose card
			-- stays in the room between portraitTop and RUN, else the shortest
			local room, best = m.H - above - portraitTop, nil
			for _, fm in ipairs(formsFor((#extra == 0) and Ring.LeaveRoom(m, inner) or nil, false)) do
				usePay(fm.Pay, fm.Tight, fm.Shed)
				y = layRows(true)
				if y <= room then
					best = nil
					break
				end
				if not best or y < best.Y then
					best = { Form = fm, Y = y }
				end
			end
			if best then
				usePay(best.Form.Pay, best.Form.Tight, best.Form.Shed)
				y = layRows(true)
			end
		end
	end
	f.Size = UDim2.fromOffset(w, y)
	if m.Compact and not m.Landscape then
		if portraitTop and portraitTop + y <= m.H * 0.5 - 4 then
			f.AnchorPoint = Vector2.new(1, 0)
			f.Position = UDim2.fromOffset(m.W - 8, portraitTop)
		else
			f.AnchorPoint = Vector2.new(1, 1)
			f.Position = UDim2.fromOffset(m.W - 8, m.H - above)
		end
	end
	f.Visible = true
	Hud.FixText(f, m.F)
	Ring.UpdateNext(os.clock())
end

-- (review C, C21) a landscape phone's between-round card `w` design px wide at the right edge: the lowest its box may end
-- (design px from the top) so its ink keeps K.INK_AIR_PX off DASH's (the card's 2 px edge and its stroke under its box,
-- DASH's 3 px wood edge over its own; the gate tool measures the two inks); nil where DASH is not under it
function Ring.DashLimit(m, w)
	local r = Hud.TouchRects(m)
	local d = r and r.dash
	if type(d) ~= "table" then
		return nil
	end
	local f = max(0.05, m.F)
	local x0, x1 = m.W - 8 - w, m.W - 8
	if d[3] / f <= x0 or d[1] / f >= x1 then
		return nil
	end
	-- (the card's ink under its box: its edge and its drawn hard shadow, as Hud.TeamGap counts the fighter card's; the
	-- gate tool read 6.2 px at 640 x 360, where the edge alone, 2.5, left the shadow 2.2 px from DASH's wood edge)
	local reach = SignKit.Px(3, f) + SignKit.Px(Theme.Finish.Card, f) -- (design px, whole screen px)
	return m.H - d[4] / f - reach - (0.5 + K.INK_AIR_PX + K.KEY_EDGE + 0.5) / f
end

-- the countdown (a text write only when the shown second changes)
function Ring.UpdateNext(now)
	local nx = St.next
	if not nx then
		return
	end
	local f = Hud.next
	if not f or not f.Visible or not St.battle or St.battle.ringNext ~= nx then
		Ring.HideNext()
		return
	end
	local left = nx.Seconds - (now - nx.At)
	local label = Hud.nextShort and "Next" or ("Round " .. nx.Next)
	local text = (left > 0.05) and (label .. " in " .. math.ceil(left - 0.05)) or (label .. "...")
	setText(Hud.nextCount, text)
	setTimer(Hud.nextBar, clamp(left / max(0.1, nx.Seconds), 0, 1))
end

function Ring.HideNext()
	St.next = nil
	if Hud.next then
		Hud.next.Visible = false
	end
end

-- the run ended between two rounds (its final End names the last round's id): the result card replaces the side card
function Ring.FinalAfterWin(B, payload)
	B.ringNext = nil
	Net.Music()
	Ring.HideNext()
	B.linger = K.END_LINGER
	B.endAt = os.clock()
	Hud.ShowEnd(B, payload)
end

-- my pets' models + cards out of a won round (to be handed to the next round's units of the same key)
function Ring.TakeModels(B)
	local out = {}
	for _, u in pairs(B.mine) do
		local key = u.info and u.info.key
		if type(key) == "string" and u.model and not u.failed and out[key] == nil then
			out[key] = { model = u.model, root = u.root, height = u.height, centerY = u.centerY, down = u.down, rigid = u.rigid, card = u.card, evo = u.evo, x = u.x, z = u.z, yaw = u.yaw,
				look = u.look, drawScale = u.drawScale } -- (hc-pets1: the edge and the drawn size go with the model)
			u.model, u.root, u.card = nil, nil, nil
			out[key].model.Parent = nil
		end
	end
	return out
end

function Ring.GiveModels(B, carry)
	for _, u in pairs(B.mine) do
		local key = u.info and u.info.key
		local c = type(key) == "string" and carry[key] or nil
		if c and c.evo == u.evo and not u.model then
			carry[key] = nil
			u.model, u.root, u.height, u.centerY, u.down, u.rigid, u.card = c.model, c.root, c.height, c.centerY, c.down, c.rigid, c.card
			u.look, u.drawScale = c.look, c.drawScale
			u.x, u.z, u.yaw, u.seen = c.x, c.z, c.yaw, false
			u.folder = B.folder
			u.model.Name = "Unit_" .. tostring(u.id)
			u.model.Parent = B.folder
			u.cardWrites = 0
			u.cardHp, u.cardMeter = nil, nil
			u.carried = true
			if u.card then
				u.card:SetMode(Cards.ModeOf(u))
				Cards.Static(u)
				Cards.Live(u)
			end
		end
	end
	for _, c in pairs(carry) do
		if c.card then
			pcall(c.card.Destroy, c.card)
		end
		pcall(c.model.Destroy, c.model)
	end
end

-- the result card of a run: RUN OVER / NEW RECORD!, where it ended
function Ring.ResultTitle(B, payload, sub)
	local rw = type(payload.Rewards) == "table" and payload.Rewards or {}
	local run = type(rw.Run) == "table" and rw.Run or {}
	local round = num(run.Round, num(rw.Round, B.Round))
	local title = run.Record ~= nil and "NEW RECORD!" or "RUN OVER"
	local why
	if rw.Void == true then
		why = "server restart: round " .. round .. " does not count"
	elseif payload.Reason == "Fainted" then
		-- HUD cleanup Task 4 (no heal): the last win left nobody standing; the server sends it as Outcome "Left"
		why = "your whole team fainted after round " .. round
	elseif payload.Outcome == "Left" or payload.Reason == "Forfeit" or payload.Reason == "Left" then
		why = "you left after round " .. round
	elseif payload.Reason == "Timeout" then
		why = "time ran out in round " .. round
	else
		why = "the champion won round " .. round
	end
	return title, Ring.GOLD, "Champion Ring: " .. why
end

-- the run's lines: Rounds won, Cash, XP, Tokens, the record
function Ring.ResultLines(B, rw)
	local run = type(rw.Run) == "table" and rw.Run or nil
	if not run then
		return Hud.RewardLines(B, rw)
	end
	local lines = {}
	local wins = num(run.Wins, 0)
	lines[#lines + 1] = { "Rounds won: " .. wins, COLORS.Gold }
	lines[#lines + 1] = { "+" .. Ring.Money(run.Cash) .. " Cash", Theme.Currency.Cash.Color }
	lines[#lines + 1] = { "+" .. Theme.Short(num(run.Xp, 0)) .. " Pet XP", COLORS.Ally }
	local tokens = num(run.Tokens, 0)
	if tokens > 0 then
		lines[#lines + 1] = { "+" .. Theme.Short(tokens) .. " Tokens", Theme.Currency.Tokens.Color }
	end
	-- (level-ups are the server's toasts: the card stays short enough for a landscape phone)
	if run.Record ~= nil then
		lines[#lines + 1] = { "Best: round " .. tostring(run.Record) .. "!", COLORS.Mine }
	elseif num(run.Best, 0) > 0 then
		lines[#lines + 1] = { "Best: round " .. tostring(num(run.Best, 0)), COLORS.Weak }
	end
	return lines
end

-- team balance (spec 2026-10-31 s.7): a lost run. The server sends Rewards.Pets for a Wipe, a Timeout or a Fainted run only
-- (never a forfeit, a leave, a void round): the loss screen takes the place of the run card.
function Ring.IsLoss(payload)
	if not Ring.IsFinal(payload) or payload.Won == true then
		return false
	end
	return type(payload.Rewards.Pets) == "table" and #payload.Rewards.Pets > 0
end

-- client/Controllers/LossScreen, loaded once; nil when the build has none (today's card then)
function Ring.LossModule()
	if Mods.Loss == nil then
		Mods.Loss = optional(script.Parent, "LossScreen") or false
	end
	return Mods.Loss or nil
end

-- -> true when the loss screen took over
function Ring.ShowLoss(B, payload)
	local LS = Ring.LossModule()
	if not LS then
		return false
	end
	local rw = payload.Rewards
	local title, color, sub = Ring.ResultTitle(B, payload, "")
	local start = rw.Start
	local okS, shown = pcall(LS.Show, {
		Mode = "Ring",
		Title = title,
		Color = color,
		Sub = sub,
		Pets = rw.Pets,
		Lines = Ring.ResultLines(B, rw),
		Start = start,
		OnFightAgain = function()
			local arena = optional(script.Parent, "ArenaController")
			if arena and type(arena.Request) == "function" then
				arena.Request("Ring", start)
			end
		end,
	})
	if not okS or shown ~= true then
		warnOnce("loss screen", shown)
		return false
	end
	Ring.HideNext()
	Hud.HideResult()
	Hud.SetVisible(false)
	return true
end

-- the end of a participant's battle: the loss screen, or the result card
function Hud.ShowEnd(B, payload)
	if B.Mode == "Ring" and Ring.IsLoss(payload) and Ring.ShowLoss(B, payload) then
		return
	end
	-- (a lost Dungeon floor: DungeonController's run End shows the screen; the card never stays under it)
	local LS = B.Mode == "Dungeon" and Ring.LossModule() or nil
	if LS and LS.IsOpen() then
		Hud.SetVisible(false)
		return
	end
	Hud.ShowResult(B, payload)
end

----------------------------------------------------------------------
-- Input (contract 4.7 control map; bound through ContextActionService at High priority ONLY while fighting)
--   TARGET  F / X / its button: the fighter attacks by itself (server auto-attack): a tap (on release, under 0.4 s) =
--           Target(the next enemy), the pet goes after it; a hold of 0.4 s = Target(nil), back to automatic. One enemy:
--           the caption says so, nothing is sent. A left click on an enemy (with the mouse locked the enemy under the
--           screen centre) or a tap on it = Target(its id); a click on nothing sends nothing
--   ELEMENT E / Y / its button (cooldown ring); E passes through while a ProximityPrompt is shown (exit, chest)
--   SPECIAL Q / RB / its button (lights gold at 100)
--   DASH    Shift / B / its button: the PET dashes ("Dash"; MovementController.SetPetDash: no character impulse, no
--           stamina); RUN moves to Ctrl in a battle
--   lock    Tab cycles (nearest first), click / tap an enemy or its row; T clears; RT cycles, LT clears
--   helpers 1 / 2 (LB / D-up) tap = its buff, hold 0.5 s = swap; the SWAP chip; D-left / D-right swap; the portrait
--           (tap = buff, hold = swap)
----------------------------------------------------------------------
local KEY_HELPER = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.KeypadOne] = 1,
	[Enum.KeyCode.KeypadTwo] = 2,
	[Enum.KeyCode.ButtonL1] = 1,
	[Enum.KeyCode.DPadUp] = 2,
}
local KEY_SWAP = {
	[Enum.KeyCode.DPadLeft] = 1,
	[Enum.KeyCode.DPadRight] = 2,
}

local function sink()
	local ok, v = pcall(function()
		return Enum.ContextActionResult.Sink
	end)
	return ok and v or nil
end

local function pass()
	local ok, v = pcall(function()
		return Enum.ContextActionResult.Pass
	end)
	return ok and v or nil
end

local function fighting()
	local B = St.battle
	return B ~= nil and B.Fighter and not B.ended
end

-- the main menu is gone (UiGate.HasPlayed, 7.2); no UiGate module = always
function Input.GateOpen()
	local hook = BattleController.Hooks.Gate
	if type(hook) == "function" then
		return hook() ~= false
	end
	if Mods.UiGate == nil then
		Mods.UiGate = optional(Client, "UiGate") or false
	end
	local g = Mods.UiGate
	if g and type(g.HasPlayed) == "function" then
		local ok, played = pcall(g.HasPlayed)
		return (not ok) or played ~= false
	end
	return true
end

-- a ProximityPrompt shown to me that E would press (dungeon fixes 6: E stays the interaction key)
function Input.PromptShown()
	for prompt in pairs(St.prompts) do
		local ok, live = pcall(function()
			local code = prompt.KeyboardKeyCode
			return prompt.Parent ~= nil and prompt.Enabled ~= false and (code == nil or code == Enum.KeyCode.E)
		end)
		if ok and live then
			return true
		elseif not ok or prompt.Parent == nil then
			St.prompts[prompt] = nil
		end
	end
	return false
end

function Input.OnAction(name, state, input)
	if not fighting() or not Input.GateOpen() then
		return pass()
	end
	local began = state == Enum.UserInputState.Begin
	local key = input and input.KeyCode
	if name == K.ACTION_ELEMENT and key == Enum.KeyCode.E and Input.PromptShown() then
		return pass() -- the shown prompt (the room's exit, a chest) gets the E
	end
	local ended = state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel
	if name == K.ACTION_SWITCH then
		if began then
			Input.HoldStart("targetKey", 0, os.clock(), "Target")
		elseif state == Enum.UserInputState.Cancel then
			Input.HoldDrop("targetKey") -- (the key was taken away: no press the player finished)
		elseif ended then
			Input.HoldEnd("targetKey")
		end
	elseif name == K.ACTION_ELEMENT then
		if began then
			Input.Press("Element", true)
		end
	elseif name == K.ACTION_SPECIAL then
		if began then
			Input.Press("Special", true)
		end
	elseif name == K.ACTION_TARGET then
		if began then
			if key == Enum.KeyCode.T or key == Enum.KeyCode.ButtonL2 then
				Input.ClearTarget()
			else
				Input.SwitchTarget()
			end
		end
	elseif name == K.ACTION_HELPER then
		local index = key and KEY_HELPER[key]
		local swapIndex = key and KEY_SWAP[key]
		if swapIndex then
			if began then
				Input.Helper("Swap", swapIndex)
			end
		elseif index then
			if began then
				Input.HoldStart("key" .. index, index, os.clock())
			elseif ended then
				Input.HoldEnd("key" .. index)
			end
		end
	elseif name == K.ACTION_RETREAT then
		if began then
			BattleController.Retreat()
		end
	end
	return sink()
end

function Input.Bind(on)
	if on == St.bound then
		return
	end
	St.bound = on
	if on then
		local priority = 2000
		pcall(function()
			priority = Enum.ContextActionPriority.High.Value
		end)
		pcall(function()
			ContextActionService:BindActionAtPriority(K.ACTION_SWITCH, Input.OnAction, false, priority, Enum.KeyCode.F, Enum.KeyCode.ButtonX)
			ContextActionService:BindActionAtPriority(K.ACTION_ELEMENT, Input.OnAction, false, priority, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
			ContextActionService:BindActionAtPriority(K.ACTION_SPECIAL, Input.OnAction, false, priority, Enum.KeyCode.Q, Enum.KeyCode.ButtonR1)
			ContextActionService:BindActionAtPriority(K.ACTION_TARGET, Input.OnAction, false, priority, Enum.KeyCode.Tab, Enum.KeyCode.T, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2)
			ContextActionService:BindActionAtPriority(
				K.ACTION_HELPER, Input.OnAction, false, priority,
				Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.KeypadOne, Enum.KeyCode.KeypadTwo,
				Enum.KeyCode.ButtonL1, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight
			)
			-- (R stays free everywhere but a boss raid)
			if Retreat.Allowed(St.battle) then
				ContextActionService:BindActionAtPriority(K.ACTION_RETREAT, Input.OnAction, false, priority, Enum.KeyCode.R, Enum.KeyCode.DPadDown)
			end
		end)
	else
		for _, name in ipairs({ K.ACTION_SWITCH, K.ACTION_ELEMENT, K.ACTION_SPECIAL, K.ACTION_TARGET, K.ACTION_HELPER, K.ACTION_RETREAT }) do
			pcall(function()
				ContextActionService:UnbindAction(name)
			end)
		end
		St.holds = {}
	end
end

-- MovementController's battle switches (contract 3.9 / 4.4, dungeon fixes decision 5): Shift / B = the PET's dash
-- (SetPetDash: the keys only send "Dash", the character gets no impulse and spends no stamina; RUN moves to Ctrl),
-- the battle speeds. (An older MovementController without SetPetDash: the old character dash keys.)
function Input.Movement(B, on)
	local mc = Hud.Movement()
	if not mc then
		return
	end
	if on then
		if type(mc.SetPetDash) == "function" then
			pcall(mc.SetPetDash, Input.PetDash)
		else
			local F = BattleCatalog and BattleCatalog.Fighter or {}
			pcall(mc.SetDashKeys, { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonB })
			pcall(mc.SetFreeDash, true, num(F.DashCooldown, 2.5))
			if type(mc.SetDashListener) == "function" then
				pcall(mc.SetDashListener, Input.PetDash)
			end
		end
		local sp = B and B.speed
		if sp then
			pcall(mc.SetBattleSpeed, sp.Walk, sp.Run)
		end
		St.movementOn = true
	elseif St.movementOn then
		St.movementOn = false
		if type(mc.SetPetDash) == "function" then
			pcall(mc.SetPetDash, nil)
		else
			pcall(mc.SetDashKeys, nil)
			pcall(mc.SetFreeDash, false)
			if type(mc.SetDashListener) == "function" then
				pcall(mc.SetDashListener, nil)
			end
		end
		pcall(mc.SetBattleSpeed, nil)
	end
end

-- Shift / B in a battle (MovementController.SetPetDash calls it): the pet's dash
function Input.PetDash()
	if not fighting() or not Input.GateOpen() then
		return false
	end
	return BattleController.Command("Dash")
end

-- a button press of an action (keys, the round buttons): ONE command per press
function Input.Press(kind, down)
	if not down or not fighting() then
		return
	end
	BattleController.Command(kind)
end

-- (Pitch 2 item 1b) the three keys' MOVE pressed: a meter that is not full (or no special) = the element at once, as the
-- old ELEMENT key; a full meter = a hold (MOVE_HOLD): held that long it fires the special, released sooner it is the
-- element (a slide off the key is nothing)
function Input.MoveBegan(input, gui)
	local B = St.battle
	local f = B and B.fighterId and B.units[B.fighterId]
	if f and f.special and f.meter >= METER_MAX then
		Input.HoldStart("moveButton", 0, os.clock(), "Move", input, gui)
	else
		Input.Press("Element", true)
	end
end

-- MOVE's touch / click ended, over the key or anywhere (as TargetButtonEnded): a release on the key before MOVE_HOLD = the
-- element; a release off it, or after the special fired, sends nothing more
function Input.MoveEnded(input)
	local h = St.holds and St.holds.moveButton
	if not h or (h.input ~= nil and input ~= nil and h.input ~= input and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
		return
	end
	St.holds.moveButton = nil
	if not h.fired and Input.OnButton(input, h.gui) then
		Input.Press("Element", true)
	end
end

-- per frame: a helper key / portrait held 0.5 s swaps; a TARGET key / button held 0.4 s clears the lock; MOVE held 0.4 s
-- on a full meter fires the special
function Input.Tick(B, now)
	if not B or not fighting() then
		return
	end
	for key, h in pairs(St.holds or {}) do
		if (h.kind == "Target" or h.kind == "Move") and not h.fired and h.gui and h.input and not Input.OnButton(h.input, h.gui) then
			St.holds[key] = nil -- the touch / cursor slid off the TARGET / MOVE button: nothing the player asked for
		elseif h.kind == "Move" then
			if not h.fired and now - h.t >= K.MOVE_HOLD then
				h.fired = true
				Input.Press("Special", true)
			end
		elseif h.kind == "Target" then
			if not h.fired and now - h.t >= K.TARGET_HOLD then
				h.fired = true
				Input.ClearTarget()
			end
		elseif not h.fired and now - h.t >= K.SWAP_HOLD then
			h.fired = true
			Input.Helper("Swap", h.index)
		end
	end
	if St.targetFlashUntil and os.clock() >= St.targetFlashUntil then
		St.targetFlash, St.targetFlashUntil = nil, nil
		Hud.Captions(B)
	end
end

-- `kind` "Target" = a TARGET hold (never a helper's Buff / Swap); `input` / `gui` (the TARGET button's touch / click): the
-- hold is dropped when that input leaves the button
function Input.HoldStart(key, index, t, kind, input, gui)
	if not fighting() or not Input.GateOpen() then
		return
	end
	St.holds = St.holds or {}
	St.holds[key] = { index = index, t = t, fired = false, kind = kind, input = input, gui = gui }
	BattleController._wake()
end

function Input.HoldEnd(key)
	local h = St.holds and St.holds[key]
	if not h then
		return
	end
	St.holds[key] = nil
	if h.fired then
		return
	end
	if h.kind == "Target" then
		Input.SwitchTarget() -- the tap: released under 0.4 s (a fired hold has cleared the lock and sends nothing more)
	else
		Input.Helper("Buff", h.index)
	end
end

function Input.HoldDrop(key)
	if St.holds then
		St.holds[key] = nil
	end
end

-- the TARGET button's touch / click ended, over the button or anywhere (a release off it never reaches the button's own
-- InputEnded; both may come for one release, the hold answers once): a release off the button is no tap
function Input.TargetButtonEnded(input)
	local h = St.holds and St.holds.targetButton
	if not h then
		return
	end
	if h.fired or Input.OnButton(input, h.gui) then
		Input.HoldEnd("targetButton")
	else
		Input.HoldDrop("targetButton")
	end
end

-- 0..1 of a running swap hold on helper `index` (the SWAP chip fills; nothing for a short tap)
function Input.HoldFrac(index, now)
	local best = 0
	for _, h in pairs(St.holds or {}) do
		if h.index == index and not h.fired and h.kind ~= "Target" then
			local p = (now - h.t - 0.1) / (K.SWAP_HOLD - 0.1)
			if p > best then
				best = min(1, p)
			end
		end
	end
	return best
end

-- "Buff" / "Swap" for the helper shown in portrait `index` (its team slot goes to the server)
function Input.Helper(action, index)
	local B = St.battle
	if not B or not fighting() then
		return false
	end
	local H = Hud.helpers and Hud.helpers[index]
	local u = H and H.unit
	if not u then
		local bench = Hud.Bench(B)
		u = bench[index]
	end
	if not u then
		return false
	end
	return BattleController.Command(action, u.slot)
end

-- TARGET's caption reads `text` for NEXT_FLASH
function Input.FlashTarget(B, text)
	St.targetFlash, St.targetFlashUntil = text, os.clock() + K.NEXT_FLASH
	Hud.Captions(B)
end

-- a hold of F / X / TARGET, T / LT: back to automatic (the pet keeps its engaged target, then picks the nearest)
function Input.ClearTarget()
	local B = St.battle
	if not B then
		return
	end
	BattleController.Focus(nil)
	Input.FlashTarget(B, "AUTO")
end

-- a tap of F / X / TARGET, Tab / RT: lock the next enemy, nearest to my fighter first (the pet goes after the lock: the
-- server's engage order). One enemy: nothing to switch to, it says so and sends nothing
function Input.SwitchTarget()
	local B = St.battle
	if not B then
		return
	end
	local f = B.fighterId and B.units[B.fighterId]
	local fx, fz = f and f.x or 0, f and f.z or 0
	local list = {}
	for _, u in ipairs(B.list) do
		if not u.ally and u.hp > 0 and u.state ~= S_DOWN and u.state ~= S_BENCHED and not u.hidden and (u.model or u.isBoss) then
			local dx, dz = u.x - fx, u.z - fz
			list[#list + 1] = { u = u, d = dx * dx + dz * dz }
		end
	end
	if #list == 0 then
		return
	end
	if #list == 1 then
		Hud.Shake(Hud.ButtonOf("Target"))
		Input.FlashTarget(B, "ONE ENEMY")
		return
	end
	table.sort(list, function(a, b)
		if a.d ~= b.d then
			return a.d < b.d
		end
		return a.u.id < b.u.id
	end)
	local pick = list[1].u
	for i, e in ipairs(list) do
		if e.u.id == B.lock then
			pick = list[(i % #list) + 1].u
			break
		end
	end
	if BattleController.Focus(pick.id) then
		Hud.Pop(Hud.ButtonOf("Target"))
		Input.FlashTarget(B, "NEXT")
	end
end

-- the enemy a tap / click at viewport pixel (x, y) picks (nearest projected enemy within reach), or nil
function BattleController.ScreenPick(x, y)
	local B = St.battle
	local cam = workspace.CurrentCamera
	if not B or not cam then
		return nil
	end
	local reach = K.TAP_REACH * Theme.ScreenFactor()
	local best, bestD = nil, math.huge
	for _, u in ipairs(B.list) do
		if not u.ally and u.model and not u.parked and not u.hidden and u.hp > 0 and u.state ~= S_DOWN then
			local ok, p, onScreen = pcall(cam.WorldToViewportPoint, cam, unitCenter(B, u))
			if ok and onScreen and p.Z > 0 then
				local dx, dy = p.X - x, p.Y - y
				local d = sqrt(dx * dx + dy * dy)
				local r = reach
				if u.isBoss then
					r = reach * 3
				elseif u.kind == "MiniBoss" then
					r = reach * 1.6
				end
				if d <= r and d < bestD then
					best, bestD = u.id, d
				end
			end
		end
	end
	return best
end

local function guiInset()
	local inset = 36
	local ok, a = pcall(function()
		return GuiService:GetGuiInset()
	end)
	if ok and typeof(a) == "Vector2" then
		inset = a.Y
	end
	return inset
end

function Input.OnBegan(input, processed)
	local t = input.UserInputType
	if t == Enum.UserInputType.Gamepad1 or t == Enum.UserInputType.Gamepad2 then
		if not St.gamepad then
			St.gamepad = true
			Hud.Keys()
		end
	elseif t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		if St.gamepad then
			St.gamepad = false
			Hud.Keys()
		end
	end
	if processed or not fighting() or not Input.GateOpen() then
		return
	end
	if t == Enum.UserInputType.Touch then
		St.tap = { x = input.Position.X, y = input.Position.Y, t = os.clock(), input = input }
	elseif t == Enum.UserInputType.MouseButton1 then
		-- a click on an enemy picks it: the one under the cursor (the screen centre while MouseLock holds the cursor there);
		-- a click on nothing sends nothing, holding the mouse never cycles
		local x, y = input.Position.X, input.Position.Y + guiInset()
		local cam = workspace.CurrentCamera
		if Input.MouseLocked() and cam then
			x, y = cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2
		end
		local id = BattleController.ScreenPick(x, y)
		if id then
			BattleController.Focus(id)
		end
	end
end

-- the cursor is locked at the screen centre (client/MouseLock's option: MouseBehavior LockCenter)
function Input.MouseLocked()
	local ok, locked = pcall(function()
		return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	end)
	return ok and locked == true
end

-- is `input` (a touch / the mouse, GUI-inset space) still over `gui` (a few px of slack)?
function Input.OnButton(input, gui)
	local ok, inside = pcall(function()
		local p = input.Position
		local sg = gui:FindFirstAncestorOfClass("ScreenGui")
		local y = p.Y + ((sg and sg.IgnoreGuiInset) and guiInset() or 0)
		local a, s = gui.AbsolutePosition, gui.AbsoluteSize
		local slack = 6
		return gui.Visible and p.X >= a.X - slack and p.X <= a.X + s.X + slack and y >= a.Y - slack and y <= a.Y + s.Y + slack
	end)
	return not ok or inside == true
end

function Input.OnEnded(input)
	local t = input.UserInputType
	-- the TARGET button's hold ends with its own touch / the mouse button wherever it is released
	local ah = St.holds and St.holds.targetButton
	if ah and ((t == Enum.UserInputType.MouseButton1 and (ah.input == nil or ah.input.UserInputType == t)) or (t == Enum.UserInputType.Touch and (ah.input == nil or ah.input == input))) then
		Input.TargetButtonEnded(input)
	end
	-- (Pitch 2 item 1b) so does MOVE's hold
	if St.holds and St.holds.moveButton and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
		Input.MoveEnded(input)
	end
	local tap = St.tap
	if not tap or t ~= Enum.UserInputType.Touch then
		return
	end
	St.tap = nil
	if not fighting() or os.clock() - tap.t > K.TAP_TIME then
		return
	end
	local dx, dy = input.Position.X - tap.x, input.Position.Y - tap.y
	if dx * dx + dy * dy > K.TAP_MOVE * K.TAP_MOVE then
		return
	end
	-- input positions are in GUI space (below the top bar); the camera projects into the full viewport
	local id = BattleController.ScreenPick(input.Position.X, input.Position.Y + guiInset())
	if id then
		BattleController.Focus(id)
	end
end

----------------------------------------------------------------------
-- Commands (BattleCommand(action, arg)); the server decides everything, the client predicts only the button's ring
----------------------------------------------------------------------
local VALID_ACTIONS = { Attack = true, Element = true, Special = true, Dash = true, Target = true, Buff = true, Swap = true, Forfeit = true, Cheer = true, Retreat = true, Engage = true }

local function commandRemote()
	if St.remoteCmd and St.remoteCmd.Parent then
		return St.remoteCmd
	end
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local r = folder and folder:FindFirstChild("BattleCommand")
	St.remoteCmd = r
	return r
end

-- the cooldown lengths of my team (BattleCatalog.Fighter; a helper's own Cooldown from its unit info)
function Input.CooldownLengths(B)
	local F = BattleCatalog and BattleCatalog.Fighter or {}
	B.cdLen = {
		Element = num(F.ElementCooldown, 7),
		Dash = num(F.DashCooldown, 2.5),
		Swap = num(F.SwapCooldown, 10),
		Cheer = num(F.CheerCooldown, 20),
		Retreat = num(F.RetreatWait, 10),
		Buff = {},
	}
	for slot = 1, 4 do
		local u = B.mine[slot]
		if u then
			local buff = type(u.info.buff) == "table" and u.info.buff or nil
			local default = (u.info.role == "Support") and num(F.SupportCooldown, 12) or num(F.HelperCooldown, 15)
			B.cdLen.Buff[slot] = num(buff and buff.Cooldown, default)
		end
	end
end

-- a local refusal: the button shakes, nothing is sent
local function refuse(action, slot)
	Hud.Shake(Hud.ButtonOf(action, slot))
	return false
end

function BattleController.Command(action, arg)
	local B = St.battle
	if not B or not B.Fighter then
		return false
	end
	-- a ring run can be left between two rounds too: the won round has ended, the next Start has not come yet
	if B.ended and not (action == "Forfeit" and B.Mode == "Ring" and B.ringNext ~= nil) then
		return false
	end
	if not VALID_ACTIONS[action] then
		return false
	end
	local key = action .. tostring(arg)
	local now = os.clock()
	local gap = (action == "Attack") and K.ATTACK_GAP or K.CMD_GAP
	if St.lastCmd[key] and now - St.lastCmd[key] < gap then
		return false
	end
	-- local checks: instant feedback, no pointless traffic (the server decides)
	local f = B.fighterId and B.units[B.fighterId]
	if action == "Element" or action == "Dash" or action == "Swap" then
		if cdLeft(B, action, nil, now) > K.CD_SLACK then
			return refuse(action)
		end
		if action == "Swap" then
			local u = B.mine[tonumber(arg) or 0]
			if not u or u.id == B.fighterId or u.hp <= 0 or u.state == S_DOWN then
				return refuse(action, tonumber(arg))
			end
		end
	elseif action == "Buff" then
		local slot = tonumber(arg) or 0
		local u = B.mine[slot]
		if not u or u.id == B.fighterId or u.hp <= 0 or u.state == S_DOWN or cdLeft(B, "Buff", slot, now) > K.CD_SLACK then
			return refuse(action, slot)
		end
	elseif action == "Special" then
		if not f or not f.special or f.meter < METER_MAX then
			return refuse(action)
		end
	elseif action == "Cheer" then
		-- (wave 6) Raid / Dungeon only; the Ring / PvP podium cheer is the server's
		if not CheerUp.Allowed(B) then
			return false
		end
		if arg ~= nil or cdLeft(B, "Cheer", nil, now) > K.CD_SLACK then
			return refuse(action)
		end
	elseif action == "Retreat" or action == "Engage" then
		-- (evolved forms) boss raids only; the wait, and a press the echo already answered
		if not Retreat.Allowed(B) then
			return false
		end
		if arg ~= nil or (action == "Engage") ~= (B.retreated == true) or (action == "Retreat" and cdLeft(B, "Retreat", nil, now) > K.CD_SLACK) then
			return refuse(action)
		end
	elseif (action == "Attack" or action == "Target") and arg ~= nil then
		local u = B.units[arg]
		if not u or u.ally or u.hp <= 0 then
			return false
		end
	end
	St.lastCmd[key] = now
	local remote = commandRemote()
	if not remote then
		return false
	end
	local ok = pcall(function()
		if arg ~= nil then
			remote:FireServer(action, arg)
		else
			remote:FireServer(action)
		end
	end)
	if not ok then
		return false
	end
	St.sent = (St.sent or 0) + 1
	if action == "Forfeit" then
		return true -- the run's End does the rest
	end
	Input.Predict(B, action, arg, now)
	return true
end

-- wave 6: Cheer up! (the button does the same)
function BattleController.Cheer()
	return BattleController.Command("Cheer")
end

-- evolved forms: the R button: Retreat, or Engage while my team is back (the key and the button do the same)
function BattleController.Retreat()
	local B = St.battle
	return BattleController.Command((B and B.retreated) and "Engage" or "Retreat")
end

-- lock-on: Target(id) (nil clears); the server echoes the lock (Order "Target")
function BattleController.Focus(unitId)
	local B = St.battle
	if not B or not B.Fighter or B.ended then
		return false
	end
	if unitId == B.lock then
		return false -- (no lock to clear, or the enemy already picked: no traffic)
	end
	return BattleController.Command("Target", unitId)
end

-- prediction: the button's own ring starts at once; the matching event (Element / Dash / Buff / Swap / Hit /
-- Special / Order) within PENDING_TIMEOUT confirms it, a rejected Order or the timeout puts the old ring back
function Input.Predict(B, action, arg, now)
	local pend = B.pending
	local cd = B.cd
	if action == "Element" or action == "Dash" or action == "Swap" or action == "Cheer" then
		pend[action] = { t = now, prev = cd[action] or 0 }
		cd[action] = now + (B.cdLen[action] or 1)
	elseif action == "Buff" then
		local slot = tonumber(arg) or 0
		pend.Buff = { t = now, slot = slot, prev = cd.Buff[slot] or 0 }
		cd.Buff[slot] = now + (B.cdLen.Buff[slot] or 15)
		local H = nil
		for _, h in ipairs(Hud.helpers or {}) do
			if h.unit and h.unit.slot == slot then
				H = h
			end
		end
		if H then
			Hud.Pop(H.Face)
		end
	elseif action == "Target" then
		pend.Target = { t = now, prev = B.lock }
		B.lock = arg
		Hud.enemyDirty = true
	elseif action == "Attack" then
		-- no swing: the fighter attacks by itself (its lunges come from the server's Hits); a picked enemy shows the
		-- arrow at once (the server's lock echo / snapshot target follow)
		pend.Attack = { t = now, prev = B.lock }
		if arg ~= nil then
			B.lock = arg
			Hud.enemyDirty = true
		end
	elseif action == "Special" then
		pend.Special = { t = now }
		Atk.PreCharge(B, now) -- (Task 11b) its charge shows at once when my view says it can go
	end
	if action ~= "Target" then
		Hud.Pop(Hud.ButtonOf(action, tonumber(arg)))
	end
	Hud.ringAt = 0 -- repaint the rings on the next frame
end

-- the server confirmed `action` (its event arrived)
function Input.Confirm(B, action, slot)
	local p = B.pending[action]
	if p and (action ~= "Buff" or slot == nil or p.slot == slot) then
		B.pending[action] = nil
		return true
	end
	return false
end

-- a refusal or a timeout: the ring goes back to what it showed before the press, the button shakes
function Input.Revert(B, action, shake)
	local p = B.pending[action]
	if not p then
		return
	end
	B.pending[action] = nil
	if action == "Element" or action == "Dash" or action == "Swap" or action == "Cheer" then
		B.cd[action] = p.prev or 0
	elseif action == "Buff" then
		B.cd.Buff[p.slot] = p.prev or 0
	elseif action == "Target" or (action == "Attack" and p.prev ~= B.lock) then
		B.lock = p.prev
		Hud.enemyDirty = true
	end
	if shake then
		Hud.Shake(Hud.ButtonOf(action, p.slot))
	end
	Hud.ringAt = 0
end

-- predictions that no event confirmed in time (10 Hz from Hud.Update)
function Input.CheckPending(B, now)
	for action, p in pairs(B.pending) do
		if now - p.t > K.PENDING_TIMEOUT then
			if action == "Attack" or action == "Special" or action == "Target" then
				B.pending[action] = nil -- nothing to put back (a Target that never echoed keeps the lock)
			else
				Input.Revert(B, action, true)
				St.timeouts = (St.timeouts or 0) + 1
			end
		end
	end
end

-- a small press pop (scale) on a button
function Hud.Pop(obj)
	if not obj or not obj.Parent then
		return
	end
	local s = obj:FindFirstChild("PopScale")
	if not s then
		s = make("UIScale", { Name = "PopScale", Scale = 1 }, obj)
	end
	pcall(function()
		s.Scale = 0.9
		Util.Tween(s, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end)
end


----------------------------------------------------------------------
-- Messages
----------------------------------------------------------------------
-- the music: SoundFx's "Battle" layer is on while MY fight runs (a fighter, not a spectator), and between two won
-- Champion Ring rounds (B.ringNext: the floor stays, so does the beat). A dungeon room keeps the Dungeon track
-- (DungeonController's layer) except its boss room. -> the layer's state
function Net.Music()
	local B = St.battle
	local on = false
	if B and B.Fighter and (not B.ended or B.ringNext ~= nil) then
		local d = B.Mode == "Dungeon" and B.Dungeon or nil
		on = B.Mode ~= "Dungeon" or (type(d) == "table" and d.Boss == true and num(d.Room, 0) >= 3)
	end
	if St.musicOn ~= on then
		local SF = Me.Sound()
		if SF and type(SF.SetLayer) == "function" then
			pcall(SF.SetLayer, "Battle", on)
		end
		St.musicOn = on
	end
	return on
end

-- a clear earn moment (a won fight's payout): SoundFx "Reward"
function Net.RewardSound()
	local SF = Me.Sound()
	if SF and type(SF.Play) == "function" then
		pcall(SF.Play, "Reward")
	end
end

-- a raid fight's own screen: a pocket's fighters get the raid sky locally (the floor fight's is server-wide), a late joiner the red edges
function Net.LocalSky(bossId)
	if Mods.Sky == nil then
		Mods.Sky = optional(script.Parent, "SkyController") or false
	end
	local sky = Mods.Sky
	if sky and type(sky.SetLocalEvent) == "function" then
		pcall(sky.SetLocalEvent, bossId)
	end
end

function Net.RaidStart(B)
	if not B.Raid or not B.Fighter then
		return
	end
	if B.Raid.Pocket == true then
		Net.LocalSky(B.Raid.BossId or B.BossId)
	end
	if B.enraged then
		Me.EdgeHold(COLORS.Enemy)
	end
end

function Net.RaidEnd(B)
	if B.Raid then
		Net.LocalSky(nil)
		Me.EdgeHold(nil)
	end
end

function Net.Cleanup(B, immediate)
	if not B then
		return
	end
	Net.RaidEnd(B)
	if B.Mode == "Dungeon" then
		pcall(Me.RecordDrawn, B)
	end
	Tele.ClearAll(B)
	for _, u in ipairs(B.list) do
		Units.Destroy(u)
	end
	B.list = {}
	B.units = {}
	B.mine = {}
	if B.folder then
		pcall(B.folder.Destroy, B.folder)
		B.folder = nil
	end
	if St.battle == B then
		St.battle = nil
		if B.ringNext then
			Ring.HideNext()
		end
		if B.Mode == "Ring" then
			St.ringLast = B -- a run's final "End" may still come for this battle id (it ended between two rounds)
		end
		Input.Bind(false)
		Input.Movement(B, false)
		if not St.result then
			Hud.SetVisible(false)
		end
	end
	Atk.ClearAll() -- (unit ids restart with every battle: no effect or pose may outlive its floor)
	if immediate then
		Fx.ClearAll()
	end
	if not St.starting then
		Net.Music() -- (a chained Start sets the music once the new battle is in: no Battle -> Lobby -> Battle blink)
	end
end

function Net.Start(payload, battleId)
	if type(payload) ~= "table" then
		return
	end
	local id = payload.BattleId or battleId
	local B = St.battle
	if B and B.Id == id and not B.ended then
		-- a refresh (a raid spectator joins): keep the models, update the side and the units
		local side = num(payload.Side, 0)
		B.Side = side
		B.Spectator = payload.Spectator == true or side == 0
		B.Fighter = not B.Spectator
		B.Names = type(payload.Names) == "table" and payload.Names or B.Names
		B.sides = type(payload.Sides) == "table" and payload.Sides or B.sides
		B.Raid = type(payload.Raid) == "table" and payload.Raid or B.Raid
		local keep = {}
		for _, info in ipairs(type(payload.Units) == "table" and payload.Units or {}) do
			local u = Units.Add(B, info)
			if u then
				keep[u.id] = true
				local me = myUserId()
				u.mine = B.Fighter and info.owner == me
				if B.Fighter then
					u.ally = u.side == B.Side
				else
					u.ally = u.side == 1
				end
				if u.mine and u.slot >= 1 then
					B.mine[u.slot] = u
				end
				if u.barFill then
					u.barFill.BackgroundColor3 = u.mine and COLORS.Mine or (u.ally and COLORS.Ally or COLORS.Enemy)
				end
				Cards.Restyle(u)
			end
		end
		for i = #B.list, 1, -1 do
			local u = B.list[i]
			if not keep[u.id] then
				Units.Remove(B, u.id)
			end
		end
		Net.Team(B, payload)
		Input.Bind(B.Fighter)
		Input.Movement(B, B.Fighter)
		Net.RaidStart(B)
		Hud.Rebuild()
		Net.Music()
		return
	end
	-- the next Champion Ring round in the same pocket / the next dungeon room: my pets' models (and their cards)
	-- carry over, so nothing blinks between End and Start
	local chain = B and ((B.ringNext and tostring(payload.Mode) == "Ring") or (B.ended and B.Fighter and B.Mode == "Dungeon" and tostring(payload.Mode) == "Dungeon"))
	local carry = chain and Ring.TakeModels(B) or nil
	if B then
		St.starting = true
		local okClean, errClean = pcall(Net.Cleanup, B, false)
		St.starting = nil
		if not okClean then
			error(errClean, 0)
		end
	end
	B = newBattle(payload, battleId)
	B.sides = type(payload.Sides) == "table" and payload.Sides or {}
	St.battle = B
	Atk.Mod() -- (the pet attack VFX load with the first battle)
	B.renderT = num(payload.T, 0)
	for _, info in ipairs(type(payload.Units) == "table" and payload.Units or {}) do
		Units.Add(B, info)
	end
	Net.Team(B, payload)
	if carry then
		Ring.GiveModels(B, carry)
	end
	Ring.HideNext()
	St.ringLast = nil
	-- spread the first positions from the static info until the first snapshot arrives
	if B.Mode == "Raid" then
		local BB = lazyBoss()
		if BB and B.BossId and type(BB.Preload) == "function" then
			pcall(BB.Preload, B.BossId, { Tier = B.Raid and B.Raid.Tier or nil })
		end
	end
	St.result = nil
	if Hud.result then
		Hud.result.Visible = false
	end
	Input.Bind(B.Fighter)
	Input.Movement(B, B.Fighter)
	Net.RaidStart(B)
	Hud.Rebuild()
	Net.Music()
	BattleController._wake()
end

-- Phase 5: my team from "Start".Team = { Fighter, Bench, Lives, Speed = { Walk, Run }, Cooldowns } (a late joiner
-- gets the running cooldowns: seconds left; Buff keyed by slot STRINGS on the wire)
function Net.Team(B, payload)
	Input.CooldownLengths(B)
	local team = type(payload.Team) == "table" and payload.Team or nil
	if not B.Fighter then
		return
	end
	local now = os.clock()
	if team then
		B.fighterId = tonumber(team.Fighter) or B.fighterId
		B.lives = tonumber(team.Lives) or B.lives
		if type(team.Speed) == "table" and tonumber(team.Speed.Walk) then
			B.speed = { Walk = tonumber(team.Speed.Walk), Run = tonumber(team.Speed.Run) }
		end
		B.retreated = team.Retreated == true
		local cds = type(team.Cooldowns) == "table" and team.Cooldowns or {}
		for _, kind in ipairs({ "Element", "Dash", "Swap", "Cheer", "Retreat" }) do
			local left = num(cds[kind], 0)
			B.cd[kind] = left > 0 and (now + left) or 0
		end
		if type(cds.Buff) == "table" then
			for key, left in pairs(cds.Buff) do
				local slot = tonumber(key)
				if slot then
					B.cd.Buff[slot] = num(left, 0) > 0 and (now + num(left, 0)) or 0
				end
			end
		end
	end
	if not B.fighterId then
		-- (an older Start without Team: my slot-1 pet)
		local u = B.mine[1]
		B.fighterId = u and u.id or nil
	end
	for slot = 1, 4 do
		local u = B.mine[slot]
		if u then
			u.benched = u.id ~= B.fighterId
		end
	end
	local f = B.fighterId and B.units[B.fighterId]
	B.fighterEvo = f and f.evo or 0
	if not B.speed and f then
		local walk, run = tonumber(f.info.walk), tonumber(f.info.run)
		if walk then
			B.speed = { Walk = walk, Run = run }
		end
	end
end

-- Phase 5: what an event changes for MY HUD, on arrival (the visuals play later on the render clock): predictions
-- confirmed / refused, cooldowns started, the lock, the fighter after a swap, the battle speed
function Net.Pre(B, ev)
	if not B.Fighter or B.ended then
		return
	end
	local me = myUserId()
	local t = ev.type
	local now = os.clock()
	if t == EV.Order then
		if ev.owner ~= me then
			return
		end
		local action = tostring(ev.order or "")
		if ev.rejected ~= nil then
			St.rejected = (St.rejected or 0) + 1
			if action == "Special" then
				Atk.Shatter(B) -- (Task 11b) the predicted charge breaks
			end
			local p = B.pending[action]
			if p then
				Input.Revert(B, action, true)
			elseif action ~= "Attack" and action ~= "Target" then
				Hud.Shake(Hud.ButtonOf(action, tonumber(ev.target)))
			end
		elseif action == "Target" or (action == "Attack" and tonumber(ev.target)) then
			-- the lock echo ("Attack"(id) / "Attack"() lock the enemy the pet now attacks)
			B.lock = tonumber(ev.target)
			B.pending[action] = nil
			Hud.enemyDirty = true
		elseif action == "Retreat" then
			-- (evolved forms) the echo flips the button; the server dropped the lock
			B.retreated = true
			B.lock = nil
			B.pending.Target = nil
			Hud.enemyDirty = true
			Hud.ringAt = 0
		elseif action == "Engage" then
			B.retreated = false
			B.cd.Retreat = now + (B.cdLen.Retreat or 10)
			Hud.ringAt = 0
		end
	elseif t == EV.Element or t == EV.Dash then
		if t == EV.Dash and B.fighterId and tonumber(ev.unit) == B.fighterId then
			local f = B.units[B.fighterId]
			if f then
				Me.StartDash(B, f, ev) -- my pet's dash shows on arrival (the render clock would add its delay)
			end
		end
		if B.fighterId and tonumber(ev.unit) == B.fighterId then
			local kind = (t == EV.Element) and "Element" or "Dash"
			if not Input.Confirm(B, kind) then
				B.cd[kind] = now + (B.cdLen[kind] or 1)
			end
			Hud.ringAt = 0
		end
	elseif t == (EV.Cheer or "Cheer") then
		if tonumber(ev.owner) == me then
			if not Input.Confirm(B, "Cheer") then
				B.cd.Cheer = now + (B.cdLen.Cheer or 20)
			end
			local F = BattleCatalog and BattleCatalog.Fighter or {}
			B.cheerUntil = now + num(F.CheerSeconds, 5)
			Hud.ringAt = 0
		end
	elseif t == EV.Buff then
		if ev.owner == me then
			local h = B.units[tonumber(ev.unit) or -1]
			local slot = h and h.slot
			if slot and not Input.Confirm(B, "Buff", slot) then
				B.cd.Buff[slot] = now + (B.cdLen.Buff[slot] or 15)
			end
			Hud.ringAt = 0
		end
	elseif t == EV.Swap then
		if ev.owner == me then
			local predicted = Input.Confirm(B, "Swap")
			if not predicted and not ev.auto then
				B.cd.Swap = now + (B.cdLen.Swap or 10)
			end
			-- (fix round 2, I2-b) a held auto-swap (its KO waits for a late impact) trades the pets when it plays
			if not ev.fxSwitchLate then
				Me.Switch(B, ev)
			end
		end
	elseif t == EV.Hit then
		if B.fighterId and tonumber(ev.from) == B.fighterId and not ev.special and not ev.element and not ev.zone then
			Input.Confirm(B, "Attack")
		end
	elseif t == EV.Special then
		if B.fighterId and tonumber(ev.unit) == B.fighterId then
			Input.Confirm(B, "Special")
		end
	elseif t == EV.Speed then
		if ev.owner == me and tonumber(ev.walk) then
			B.speed = { Walk = tonumber(ev.walk), Run = tonumber(ev.run) }
			local mc = Hud.Movement()
			if mc and St.movementOn then
				pcall(mc.SetBattleSpeed, B.speed.Walk, B.speed.Run)
			end
		end
	end
end

function Net.Snapshot(payload, battleId)
	local B = St.battle
	if not B or type(payload) ~= "table" then
		return
	end
	local id = payload.BattleId or battleId
	if id ~= nil and id ~= B.Id then
		return
	end
	local T = num(payload.T, nil)
	if not T then
		return
	end
	local snaps = B.snaps
	local stale = #snaps > 0 and T <= snaps[#snaps].T
	if stale and payload.Units ~= nil then
		return -- out of order / duplicate (the old full form)
	end
	local units = payload.Units
	if type(units) ~= "table" then
		-- the wire form: only what changed since the last snapshot; the rest of the picture is carried forward
		if type(payload.U) ~= "table" or not BattleSim or type(BattleSim.DecodeSnapshot) ~= "function" then
			return
		end
		-- every delta is decoded, even one with no newer T (the server's baseline already counts it as sent)
		units = BattleSim.DecodeSnapshot(payload, B.lastUnits)
		B.lastUnits = units
		if stale then
			if T == snaps[#snaps].T then
				snaps[#snaps].Units = units
			end
			return
		end
	end
	snaps[#snaps + 1] = { T = T, Units = units }
	for i = #(B.owing or {}), 1, -1 do -- (hc-melee-fix: the hits that came just before it are in it)
		B.owing[i].T, B.owing[i] = T, nil
	end
	while #snaps > K.MAX_SNAPS do
		table.remove(snaps, 1)
	end
	local now = os.clock()
	local offset = T - now
	if not B.haveOffset then
		B.haveOffset = true
		B.offset = offset
	else
		-- follow slowly, but never let the render clock run ahead of what arrived
		B.offset = B.offset + (offset - B.offset) * K.OFFSET_RATE
		if offset < B.offset then
			B.offset = offset
		end
	end
end

-- the unit an event lands on (the ranged-shot hold): a Hit's victim, a KO'd unit
local function heldUnitOf(ev)
	if ev.type == EV.Hit then
		return tonumber(ev.to)
	elseif ev.type == EV.KO then
		return tonumber(ev.unit)
	elseif ev.type == (EV.Swap or "Swap") and ev.auto then
		return tonumber(ev.out) -- (fix round 1, I2) the auto-swap of a fighter KO'd by a shot still flying waits with its KO
	end
	return nil
end

-- a Hit that is a melee pet's own bite (its dash lands it, on its own time)
local function isBite(B, ev)
	if ev.type ~= EV.Hit or ev.special or ev.element or ev.zone or ev.burn or ev.tele or ev.thorns or ev.double then
		return false
	end
	local a = B.units[tonumber(ev.from) or -1]
	return a ~= nil and not a.ranged and not a.isBoss
end

-- seconds `ev` (due at t) waits for a ranged shot still flying at its unit (B.fxHold: when the shot lands), <=
-- FX_LATE_MAX; the End waits for every shot (the killing blow lands first)
-- (hc-melee-fix F7: "in a raid about half my bites land 0.3 s late: one pet's dash holds the next hits on the same boss") a bite waits
-- for nothing and holds no other hit; B.biteHold[victim][biter] = when it lands: the victim's KO (its auto-swap, the End) waits for
-- the last of them, a Double strike's extra hit for its own biter's
function Net.Hold(B, ev, t)
	local shots, bites = B.fxHold or {}, B.biteHold or {}
	local h = nil
	local function wait(v)
		if v and (not h or v > h) then
			h = v
		end
	end
	if ev.type == EV.End then
		for _, v in pairs(shots) do
			wait(v)
		end
		for _, from in pairs(bites) do
			for _, v in pairs(from) do
				wait(v)
			end
		end
	elseif isBite(B, ev) then
		return 0
	else
		local id = heldUnitOf(ev)
		if id then
			wait(shots[id])
			if ev.type ~= EV.Hit then
				for _, v in pairs(bites[id] or {}) do
					wait(v)
				end
			elseif ev.double and bites[id] then
				wait(bites[id][tonumber(ev.from) or -1])
			end
		end
	end
	if not h or h <= t then
		return 0
	end
	return min(h - t, K.FX_LATE_MAX)
end

-- (Task 11b) the drawn HP / state of unit `id` wait until `untilClock` (os.clock): Units.Update never draws its HP
-- under `floor` (the HP drawn now; a caster's last gasp: 1) nor the unit down before then. A KO / the held hit itself
-- ends it when it plays (Units.Unhold)
function Units.Hold(B, id, untilClock, floor)
	local u = id and B.units[id]
	-- (fix round 2, M2') a unit already held may be drawn at 0 (a plain hit took its floor there): its hold still extends
	if not u or (not u.holdUntil and (u.state == S_DOWN or num(u.hp, 0) <= 0)) then
		return
	end
	if not u.holdUntil or u.holdUntil < untilClock then
		u.holdUntil = untilClock
	end
	local f = floor or u.hp
	u.holdHp = u.holdHp and max(u.holdHp, f) or f
	u.holdState = u.state
	if floor then
		u.holdFloor = max(u.holdFloor or 0, floor) -- (fix round 1) the hits that play during the hold never draw it lower
	end
end

function Units.Unhold(u)
	u.holdUntil, u.holdHp, u.holdState, u.holdFloor = nil, nil, nil, nil
end

-- (hc-melee-fix F6: "the enemy's HP bar falls 0.34 s before my pet's bite lands") a bite's damage is in the snapshots before its teeth
-- are: until its Hit plays, the victim's drawn HP keeps it, and it is not drawn down. One record a hit { ev, dmg, at (os.clock it
-- plays), T (the snapshot that first has it: the next to come, Net.Snapshot) }, so many bites on one boss each fall on their own time
function Units.Owe(B, ev, at)
	local u = B.units[tonumber(ev.to) or -1]
	local dmg, absorbed = num(ev.dmg, 0), num(ev.absorbed, 0)
	if not u or ev.miss or dmg + absorbed <= 0 then
		return
	end
	local rec = { ev = ev, dmg = dmg, absorbed = absorbed, at = at }
	u.owed = u.owed or {}
	u.owed[#u.owed + 1] = rec
	B.owing = B.owing or {}
	B.owing[#B.owing + 1] = rec
end

-- the unit's HP and state as the screen has them at snapshot time T: what the server says + the hits still in the air; and what its
-- shield is about to take (its dome stays up until the bite that breaks it)
function Units.Owed(u, hp, state, T, now)
	local list, sum, shield, n = u.owed, 0, 0, 0
	for i = #list, 1, -1 do
		local rec = list[i]
		if rec.done or now > rec.at + K.OWED_SLACK then
			table.remove(list, i)
		elseif rec.T and rec.T <= T + 1e-6 then
			sum, shield, n = sum + rec.dmg, shield + rec.absorbed, n + 1
		end
	end
	if #list == 0 then
		u.owed = nil
	end
	if sum > 0 then
		hp = min(hp + sum, max(hp, u.hp)) -- (a blow bigger than what was left: never over what the bar shows)
		if hp < u.hp and u.hp - hp <= n then
			hp = u.hp -- (the wire sends whole numbers, the damage and the HP each rounded: no step of 1 before the teeth are there)
		end
		if state == S_DOWN then
			state = (u.state ~= S_DOWN and u.state) or STATES.Idle or 0
		end
	end
	return hp, state, shield
end

-- its Hit plays: the bar falls with the number
function Units.Paid(u, ev)
	for _, rec in ipairs(u.owed or {}) do
		if rec.ev == ev then
			rec.done = true
		end
	end
end

-- (Task 11b) seconds `ev` (due at t on the render clock, `lead` s from now) waits for a late Special's impact
-- (B.spHold[caster] = { at, kind, victims }: Net.SpecialArrived): that special's own hits (Hit.special from the caster)
-- and its Storm's zone ticks (Hit.zone + kind) due before the impact, the KO of a unit they hit and the caster's own
-- KO in its late charge (+ LAST_GASP: the effect lands first). Their units' drawn HP waits too (Units.Hold). Other hits
-- on the same units (a plain attack, another unit's) play on time. The End does not wait: its grace (FX_END_GRACE
-- 1 s > LATE_MAX) lets the effect land and the held events drain on the render clock (Net.End, B.drainHeld)
function Net.SpecialHold(B, ev, t, lead)
	local holds = B.spHold
	if not holds then
		return 0
	end
	local now = os.clock()
	local w = 0
	if ev.type == EV.Hit then
		local h = holds[tonumber(ev.from) or -1]
		local v = tonumber(ev.to)
		if h and v and h.at > t and (ev.special ~= nil or (ev.zone and tostring(ev.kind or "") == h.kind)) then
			w = h.at - t
			h.victims[v] = true
			Units.Hold(B, v, now + lead + w)
		end
	elseif ev.type == EV.KO then
		local id = tonumber(ev.unit) or -1
		local own = holds[id]
		local gasp = own ~= nil and own.at > t
		if gasp then
			w = own.at - t + K.LAST_GASP
		end
		for _, h in pairs(holds) do
			if h.victims[id] and h.at > t then
				w = max(w, h.at - t)
			end
		end
		if w > 0 then
			-- (fix round 1, M1) one hold: a last gasp floors the drawn HP at 1 (the killing hit's drop shows)
			Units.Hold(B, id, now + lead + w, gasp and 1 or nil)
		end
	elseif ev.type == (EV.Swap or "Swap") and ev.auto then
		-- (fix round 1, I2) the server's auto-swap of a fighter whose KO waits for a late impact: the "GO!" and the
		-- entrance wait with it (the KO before it in this batch set the out unit's hold)
		local o = B.units[tonumber(ev.out) or -1]
		if o and o.holdUntil then
			w = max(0, o.holdUntil - now - lead)
		end
	end
	if w > 0 then
		ev.fxSpHeld = true
	end
	return min(w, K.LATE_MAX + K.LAST_GASP)
end

-- (Task 11b) a Special that lands late (ev.fxSpLate, Atk.Special): its hold, until the impact on the render clock
function Net.SpecialArrived(B, ev, t)
	local late = ev.type == EV.Special and tonumber(ev.fxSpLate) or nil
	if not late or late <= 0 then
		return
	end
	local holds = B.spHold or {}
	B.spHold = holds
	for id, h in pairs(holds) do
		if h.at < t - 2 then
			holds[id] = nil -- (long past)
		end
	end
	local id = tonumber(ev.unit)
	if id then
		holds[id] = { at = t + late, kind = tostring(ev.kind or ""), victims = {} }
	end
end

-- queue `ev` to play at `due` (in time order: a held event lets the others pass); a Hit whose shot lands late
-- (ev.fxLate, Atk.Hit) holds its victim's next events until then
function Net.Queue(B, ev, due, held)
	local q = B.evq
	local i = #q
	while i > 0 and q[i].t > due do
		i = i - 1
	end
	table.insert(q, i + 1, { t = due, ev = ev, held = held == true })
	if (tonumber(ev.fxLate) or 0) > 0 then
		local id = heldUnitOf(ev)
		if id and ev.fxDashed then -- (hc-melee-fix F7)
			B.biteHold = B.biteHold or {}
			local from = B.biteHold[id] or {}
			B.biteHold[id] = from
			from[tonumber(ev.from) or -1] = due
		elseif id then
			B.fxHold = B.fxHold or {}
			if (B.fxHold[id] or -math.huge) < due then
				B.fxHold[id] = due
			end
		end
	end
end

-- when unit `id`'s KO plays, while it waits in the queue (on the render clock; 0: none waits)
function Net.KoDue(B, id)
	for _, q in ipairs(B.evq) do
		if q.ev.type == EV.KO and tonumber(q.ev.unit) == id then
			return q.t
		end
	end
	return 0
end

function Net.Events(list, battleId)
	local B = St.battle
	if not B or type(list) ~= "table" then
		return
	end
	if battleId ~= nil and battleId ~= B.Id then
		return
	end
	-- played on the delayed render clock: stamp them with the estimated server time of their arrival
	local t = B.haveOffset and (os.clock() + B.offset) or B.renderT
	-- the pet attack VFX start NOW, their impact due when the event plays (t - renderT from now: the render delay)
	local lead = B.haveOffset and clamp(t - B.renderT, 0, K.FX_LEAD_MAX) or 0
	for _, ev in ipairs(list) do
		if type(ev) == "table" and type(ev.type) == "string" then
			-- a victim whose ranged shot is still flying (Net.Hold): its Hit / KO wait for the shot to land
			-- (Task 11b) ... or a late Special's impact: its own hits, the KOs they cause, a last gasp, the End
			local hold = max(Net.Hold(B, ev, t), Net.SpecialHold(B, ev, t, lead))
			if ev.type == (EV.Engage or "Engage") and ev.on == false then
				-- (hc-build3) a knocked-out fighter's "it fights no more" goes with its KO: until the killing hit it is drawn where it stood
				hold = max(hold, Net.KoDue(B, tonumber(ev.unit)) - t)
			end
			if hold > 0 and ev.type == (EV.Swap or "Swap") and ev.auto then
				-- (fix round 2, I2-b) the held auto-swap trades the pets when it plays, not now: my fighter switch waits
				-- (Net.Pre / the Swap handler), the incoming pet stays benched (another player's: parked) till then
				ev.fxSwitchLate = true
				local inc = B.units[tonumber(ev["in"]) or -1]
				if inc then
					inc.unbenchAt = os.clock() + lead + hold + K.UNBENCH_SLACK
					if inc.mine then
						Units.Rebuild(B, inc) -- (my new fighter's High model is built while it waits: its GO! lands on it)
					end
				end
			end
			local okPre, errPre = pcall(Net.Pre, B, ev)
			if not okPre then
				warnOnce("pre_" .. ev.type, "event " .. ev.type .. " (HUD) failed: " .. tostring(errPre))
			end
			Atk.Arrive(B, ev, lead + hold)
			Net.SpecialArrived(B, ev, t)
			-- telegraphs start at once (their fill must complete at the hit), the rest on the render clock
			if ev.type == EV.Telegraph then
				local fn = Handlers[ev.type]
				pcall(fn, B, ev)
			else
				local late = tonumber(ev.fxLate) or 0
				Net.Queue(B, ev, t + hold + late, hold > 0 or late > 0)
				if ev.type == EV.Hit and (hold > 0 or late > 0 or ev.fxDashed) and not ev.fxSpHeld then
					Units.Owe(B, ev, os.clock() + lead + hold + late) -- (hc-melee-fix F6)
				end
			end
		end
	end
end

-- the winners cheer: AttackFx's Victory (hop-spin + sparkles), else the old hop; a little apart (0-0.4 s). During the
-- End grace (Ruling 11: no new effect) the cheers wait for it in St.cheers (Atk.Update plays them)
function Net.Cheer(B)
	local now = os.clock()
	for _, u in ipairs(B.list) do
		if u.ally and u.root and not u.parked and not Atk.Lying(u) then
			local delay = math.random() * 0.4
			if not Atk.Mod() then
				u.hopAt = now + delay
			elseif St.fxEndAt then
				St.cheers = St.cheers or {}
				St.cheers[#St.cheers + 1] = { B = B, u = u, at = St.fxEndAt + delay }
			elseif not Atk.Victory(B, u, delay) then
				u.hopAt = now + delay
			end
		end
	end
end

function Net.End(payload, battleId)
	local B = St.battle
	if type(payload) ~= "table" then
		return
	end
	local id = payload.BattleId or battleId
	if not B and St.ringLast and St.ringLast.Id == id and Ring.IsFinal(payload) then
		Hud.ShowEnd(St.ringLast, payload) -- the run's card after the last round's floor was already freed
		St.ringLast = nil
		return
	end
	if not B or (id ~= nil and id ~= B.Id) then
		-- (held calls C21) an End no card of this client will show (the fight's floor already gone): its ready pets get the
		-- one local toast once the fight's screens have closed
		Hud.ReportReady(Hud.ReadyNames(payload), nil, "NoCard")
		return
	end
	if B.ended then
		if B.ringNext and Ring.IsFinal(payload) then
			Ring.FinalAfterWin(B, payload) -- the run ended between two rounds (Forfeit, a leave, a shutdown...)
		end
		return
	end
	-- play what is still queued, so the last KO shows. Events held for a ranged shot still in flight (Net.Queue
	-- `held`: its Hit, the victim's KO, the sim's End) keep their time: stepBattle drains them on the render clock
	-- during the End grace, so the killing shot's number and "KO!" pop when it LANDS (Task 8 fix round 3, review
	-- Important 3); the rest play now, like before
	local latest = B.snaps[#B.snaps]
	if Net.PlayUnheld(B) then
		B.drainHeld = true
	else
		B.renderT = max(B.renderT, (latest and latest.T or B.renderT)) + 5
		Net.PlayDue(B, os.clock())
	end
	B.ended = true
	B.endAt = os.clock()
	AreaWarn.Hide()
	Net.RaidEnd(B)
	Atk.EndSoon(B) -- (when the sim's End event has not played: the grace starts now, the cheers wait for it)
	Input.Bind(false)
	Input.Movement(B, false)
	B.pending = {}
	local participant = payload.Spectator ~= true and B.Fighter
	local ringNext = participant and Ring.IsNext(B, payload)
	if not ringNext then
		Net.Music() -- (first: an error in the cards / result below cannot leave the Battle music on; a won ring round sets it at the tail)
	end
	Cards.AfterFight(B, payload)
	local rw = type(payload.Rewards) == "table" and payload.Rewards or nil
	if participant and B.Mode == "Dungeon" and (payload.Outcome == "Win" or payload.Won == true or (rw and rw.Dungeon == true and payload.Reason == "Cleared")) then
		-- a cleared dungeon room: no result card (DungeonController shows the loot); the floor goes after DUNGEON_LINGER
		-- (bug #26: then the followers take over, PetController.HANDOVER)
		B.linger = K.DUNGEON_LINGER
		Hud.SetVisible(false)
		Net.Cheer(B)
	elseif ringNext then
		-- a won Champion Ring round: the side card "Round 8 won! ... Round 9 in 3", the floor stays until the next Start
		B.linger = Ring.LINGER
		Ring.ShowNext(B, payload)
		Net.Cheer(B)
		Net.RewardSound() -- (audio wave 2 fix) a won round is a payout too
	elseif participant then
		B.linger = K.END_LINGER
		Hud.ShowEnd(B, payload)
		-- winners cheer (and hear their payout)
		if payload.Outcome == "Win" or payload.Won then
			Net.Cheer(B)
			Net.RewardSound()
		end
	else
		B.linger = (payload.Reason == "OutOfRange") and 0 or K.SPECTATOR_LINGER
		Hud.SetVisible(false)
	end
	Net.Music() -- (the fight is over: back to the Dungeon / Lobby track; a won ring round keeps the beat)
	if B.linger <= 0 then
		Net.Cleanup(B, false)
	end
end

function BattleController.HandleState(kind, payload, battleId)
	if kind == "Start" then
		Net.Start(payload, battleId)
	elseif kind == "Snapshot" then
		Net.Snapshot(payload, battleId)
	elseif kind == "Events" then
		Net.Events(payload, battleId)
	elseif kind == "End" then
		Net.End(payload, battleId)
	elseif kind == "Area" then
		AreaWarn.Set(payload, battleId)
	elseif kind == "Share" then
		Share.Set(payload, battleId)
	end
end

----------------------------------------------------------------------
-- Frame loop
----------------------------------------------------------------------
local function sampleSnaps(B)
	local snaps = B.snaps
	local n = #snaps
	if n == 0 then
		return nil, nil, 0
	end
	local t = B.renderT
	if t <= snaps[1].T then
		return snaps[1], nil, 0
	end
	for i = n - 1, 1, -1 do
		local a = snaps[i]
		if a.T <= t then
			local b = snaps[i + 1]
			local span = b.T - a.T
			local alpha = span > 0 and clamp((t - a.T) / span, 0, 1) or 1
			return a, b, alpha
		end
	end
	return snaps[n], nil, 0
end

-- per-section cost (only while a test injects BattleController.PerfClock)
local function section(name, t0)
	local clock = BattleController.PerfClock
	if not clock then
		return nil
	end
	local t = clock()
	if t0 then
		local split = St.perf.split
		split[name] = (split[name] or 0) + (t - t0) * 1000
	end
	return t
end

local function stepBattle(B, now, dt)
	local s0 = section()
	if not B.ended then
		if B.haveOffset then
			local latest = B.snaps[#B.snaps]
			local t = now + B.offset - interpDelay(B)
			if latest and t > latest.T + 0.15 then
				t = latest.T + 0.15
			end
			if t > B.renderT then
				B.renderT = t
			end
		end
		Net.PlayDue(B, now)
	elseif B.drainHeld then
		-- the End came with events held for a flying shot (Net.End): they play on the render clock as it lands; at
		-- the latest after the End grace everything left plays and the clock jumps to the end like before
		B.renderT = B.renderT + dt
		if #B.evq == 0 or now - (B.endAt or now) >= K.FX_END_GRACE then
			local latest = B.snaps[#B.snaps]
			B.renderT = max(B.renderT, (latest and latest.T or B.renderT)) + 5
			B.drainHeld = nil
		end
		Net.PlayDue(B, now)
	end
	local sa, sb, alpha = sampleSnaps(B)
	s0 = section("Events", s0)
	Units.BuildPending(B)
	s0 = section("Builds", s0)
	local crowded = #B.list > K.CROWD
	local frameNo = St.frameNo
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position
	for i, u in ipairs(B.list) do
		local animate = true
		if not u.mine and not u.isBoss then
			local stride = crowded and 2 or 1
			if camPos and u.root and not u.parked then
				local p = u.root.Position
				local dx, dy, dz = p.X - camPos.X, p.Y - camPos.Y, p.Z - camPos.Z
				local d2 = dx * dx + dy * dy + dz * dz
				if d2 > K.ANIM_FAR * K.ANIM_FAR then
					stride = 4
				elseif d2 > K.ANIM_MID * K.ANIM_MID then
					stride = 3
				end
			end
			-- a pet that only breathes (the battle idle) is posed every other frame: the idle is slow
			if stride < 2 and u.poseSrc == "idle" then
				stride = 2
			end
			-- a strided frame skips only the pose (PetBuilder.Animate); the root moves every frame and carries the
			-- animated parts rigidly (Units.CarryLoose), so the pet never stutters and never comes apart
			animate = (not u.posed) or ((frameNo + i) % stride) == 0
		end
		local ok, err = pcall(updateUnit, B, u, now, dt, sa, sb, alpha, animate)
		if not ok then
			warnOnce("unit", "unit update failed: " .. tostring(err))
		end
	end
	s0 = section("Units", s0)
	Tele.Update(B, now)
	Units.UpdateFocus(B, now)
	B.cue = B.threat and "Dash" or nil
	Input.Tick(B, now)
	s0 = section("Telegraphs", s0)
	if Hud.gui then
		local ok, err = pcall(Hud.Update, B, now)
		if not ok then
			warnOnce("hud", "HUD update failed: " .. tostring(err))
		end
	end
	section("Hud", s0)
end

-- the enemy my pet attacks: the lock (ATTACK / click / Tab), else the target my fighter auto-attacks (its snapshot
-- target, dungeon fixes decision 4); nil when none is drawn
function Units.FocusUnit(B)
	local u = B.lock and B.units[B.lock]
	local auto = false
	if not u and B.Fighter then
		local f = B.fighterId and B.units[B.fighterId]
		local t = f and f.target and B.units[f.target]
		if t and not t.ally then
			u, auto = t, true
		end
	end
	if not u or not u.model or u.parked or u.hidden or u.hp <= 0 or u.state == S_DOWN then
		return nil, false
	end
	return u, auto
end

-- (Pitch 2 item 1b, option C "Three buttons": TARGET is automatic on the three keys' layout) the enemy I locked (a tap on it in
-- the world or on its row) wears the LOCKED marker of the mock (repitch_01b.py lock_demo): four gold corner brackets round it
-- and the gold LOCKED tag under them, a billboard over the world on an anchor that follows the enemy's centre. The pet's own
-- pick keeps the see-through arrow only. Built once a battle, moved only while shown (one CFrame write a frame)
function Units.UpdateLock(B, u, auto)
	local show = u ~= nil and not auto and not B.ended and Hud.ThreeKeys()
	local gui = B.lockMark
	if not show then
		if gui and gui.Enabled then
			gui.Enabled = false
		end
		return
	end
	if not gui or not gui.Parent then
		local anchor = make("Part", { Name = "LockAnchor", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			CastShadow = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) }, B.folder)
		gui = make("BillboardGui", { Name = "LockMark", ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Adornee = anchor, AlwaysOnTop = true, LightInfluence = 0, MaxDistance = K.BAR_DISTANCE,
			ResetOnSpawn = false, Enabled = false }, anchor)
		local box = make("Frame", { Name = "Box", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -K.LOCK_TAG_H - 4) }, gui)
		for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
			-- one corner: an arm along the edge and one down it, gold in a wood line
			for j, size in ipairs({ { K.LOCK_ARM, K.LOCK_BAR }, { K.LOCK_BAR, K.LOCK_ARM } }) do
				local bar = make("Frame", { Name = "Corner" .. i .. "_" .. j, BackgroundColor3 = SIGN.Gold, BorderSizePixel = 0,
					AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(size[1], size[2]) }, box)
				signEdge(bar, KB.Edge, 1)
			end
		end
		local tag = label(gui, "LOCKED", "Label", 15, { Name = "Locked", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(math.ceil(textWidth("LOCKED", 15)) + 16, K.LOCK_TAG_H), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = KB.Ink })
		signBlock(tag, SIGN.Gold, SIGN.GoldLip, KB.Ink, 3, 2)
		B.lockMark, B.lockAnchor = gui, anchor
	end
	if B.lockId ~= u.id then
		B.lockId = u.id
		-- the brackets frame the enemy: a boss by its body, a pet by its height (studs), the tag in px under them
		local side = u.isBoss and (u.height or 20) * 0.9 or max(2.5, (u.height or 3) * 1.3)
		gui.Size = UDim2.new(side, 0, side, K.LOCK_TAG_H + 4)
	end
	B.lockAnchor.CFrame = CFrame.new(unitCenter(B, u))
	if not gui.Enabled then
		gui.Enabled = true
	end
end

-- a bobbing voxel arrow over the enemy my pet attacks (solid = picked, see-through = the one it chose by itself)
function Units.UpdateFocus(B, now)
	local u, auto = Units.FocusUnit(B)
	local mark = B.focusMark
	if not u or B.ended then
		if mark then
			mark.Parent = nil
		end
		Units.UpdateLock(B, nil, true)
		return
	end
	Units.UpdateLock(B, u, auto)
	if not mark then
		mark = make("Model", { Name = "FocusArrow" })
		local spec = { { 0, 0, 0.9 }, { 0, 0.7, 0.6 }, { 0, 1.3, 0.35 } }
		-- Phase 6: the Blender arrow (fx_arrow, 1 stud wide, pointing down) when ready: 1.4 studs wide like the Part
		-- arrow's top; each MeshPart's Y attribute keeps its manifest height under the same per-frame code
		local mesh = Units.FxMesh("fx_arrow", 1.4)
		if mesh then
			spec = {}
			for _, mp in ipairs(mesh) do
				mp:SetAttribute("Y", -mp.Position.Y / 0.8)
				mp.Parent = mark
			end
		end
		for i, s in ipairs(spec) do
			make("Part", {
				Name = "Arrow" .. i,
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
				Material = Enum.Material.Neon,
				Color = COLORS.Gold,
				Size = Vector3.new(s[3] * 1.4, 0.5, s[3] * 1.4),
			}, mark):SetAttribute("Y", s[2])
		end
		B.focusMark = mark
	end
	if mark.Parent ~= B.folder then
		mark.Parent = B.folder
	end
	if (B.focusAuto == true) ~= auto then
		B.focusAuto = auto
		for _, p in ipairs(mark:GetChildren()) do
			if p:IsA("BasePart") then
				p.Transparency = auto and 0.4 or 0
			end
		end
	end
	B.focusId = u.id
	local top = u.isBoss and (u.height or 20) + 2 or K.HOVER + (u.height or 3) + 2.4 -- (the box stands HOVER over the floor)
	local base = worldPoint(B, u.x, top + sin(now * 4) * 0.35, u.z)
	local spin = now * 2
	for _, p in ipairs(mark:GetChildren()) do
		p.CFrame = CFrame.new(base.X, base.Y - (p:GetAttribute("Y") or 0) * 0.8, base.Z) * CFrame.Angles(0, spin, 0)
	end
end

local function onFrame(dt)
	St.frameNo = St.frameNo + 1 -- (first: a frame that fails before Atk.Update shows in StepsAttackFx, fix round 2 M8)
	local perfClock = BattleController.PerfClock or os.clock
	local p0 = perfClock()
	local t0 = os.clock()
	local now = t0
	local B = St.battle
	if B then
		stepBattle(B, now, dt)
		if B.ended and now - (B.endAt or now) >= (B.linger or 0) then
			-- (hc-build3) a raid's or duel's floor goes one frame after FightPets says so: PetController's frame may run before this one, and
			-- the followers must be there when the pets go
			if B.goes or B.Mode == "Dungeon" then
				Net.Cleanup(B, false)
			end
			B.goes = true
		end
	end
	local f0 = section()
	Fx.Update(now)
	Fx.UpdateNumbers(now)
	Fx.UpdateFlashes(now)
	Atk.Update(now) -- the pet attack VFX and poses (AttackFx has no frame loop of its own)
	local screenFx = Me.UpdateScreenFx(now)
	Hud.UpdateResult(now)
	Ring.UpdateNext(now)
	Me.UpdateShake(now)
	section("Effects", f0)
	local ms = (perfClock() - p0) * 1000
	local perf = St.perf
	perf.frames = perf.frames + 1
	perf.total = perf.total + ms
	perf.last = ms
	if ms > perf.peak then
		perf.peak = ms
	end
	-- the loop sleeps when nothing is drawn
	if not St.battle and #St.effects == 0 and #St.numbers == 0 and #St.totals == 0 and #St.flashes == 0 and not St.result and not St.next and not St.shake
		and not screenFx and not Atk.Pending() then
		if St.loop then
			St.loop:Disconnect()
			St.loop = nil
		end
	end
end

function BattleController._wake()
	if St.loop or not St.initialized then
		return
	end
	St.loop = RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(onFrame, dt)
		if not ok then
			warnOnce("frame", "frame failed: " .. tostring(err))
		end
	end)
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
function BattleController.GetBattle()
	local B = St.battle
	if not B then
		return nil
	end
	local models = 0
	for _, u in ipairs(B.list) do
		if u.model then
			models = models + 1
		end
	end
	return {
		Id = B.Id,
		Mode = B.Mode,
		Side = B.Side,
		Spectator = B.Spectator,
		Fighter = B.Fighter,
		Ended = B.ended,
		Units = #B.list,
		Models = models,
		Focus = B.lock,
		Lock = B.lock,
		FighterId = B.fighterId,
		Lives = B.lives,
		Speed = B.speed and { Walk = B.speed.Walk, Run = B.speed.Run } or nil,
		Dungeon = B.Dungeon,
		Wave = B.wave,
		MenuHidden = Hud.menuHidden == true,
		Cooldowns = (function()
			local now = os.clock()
			local out = { Buff = {} }
			for _, kind in ipairs({ "Element", "Dash", "Swap", "Cheer", "Retreat" }) do
				out[kind] = max(0, (B.cd[kind] or 0) - now)
			end
			for slot, t in pairs(B.cd.Buff) do
				out.Buff[slot] = max(0, t - now)
			end
			return out
		end)(),
		Cheering = os.clock() < (B.cheerUntil or 0),
		Retreated = B.retreated == true,
		Pending = (function()
			local out = {}
			for k in pairs(B.pending) do
				out[k] = true
			end
			return out
		end)(),
		Hud = BattleController.IsHudVisible(),
		Layout = (Hud.m and Hud.m.Compact) and "Compact" or "Wide",
		RenderT = B.renderT,
		Telegraphs = (function()
			local n = 0
			for _ in pairs(B.teles) do
				n = n + 1
			end
			return n
		end)(),
		Threat = B.threat == true,
		Cue = B.cue,
		-- Phase 4: the ring round / record, the won round waiting for the next Start, duel overtime
		Round = B.Round > 0 and B.Round or nil,
		Best = B.Ring and num(B.Ring.Best, 0) or nil,
		Next = B.ringNext and B.ringNext.Next or nil,
		InterpDelay = interpDelay(B),
		TeamPlace = Hud.teamPlace,
	}
end

-- RaidGateController: a fight on the real floor is still drawn here, its end's linger included (its boss stands on the floor until then)
function BattleController.DrawsRaidFloor()
	local B = St.battle
	return B ~= nil and B.Mode == "Raid" and type(B.Raid) == "table" and B.Raid.Pocket == false
end

-- the drawn telegraphs (tests): { { Id, Shape, At, From, SafeAt, Late, Lethal, RimWidth, RimColor } ... } on the render clock
function BattleController.GetTelegraphs()
	local B = St.battle
	local out = {}
	for id, tl in pairs(B and B.teles or {}) do
		out[#out + 1] = { Id = id, Shape = tl.shape, At = tl.at, From = tl.from, SafeAt = tl.safeAt, Late = tl.late == true, Lethal = tl.lethal == true, RimWidth = tl.rimWidth, RimColor = tl.rimColor }
	end
	return out
end

function BattleController.GetUnit(id)
	local B = St.battle
	local u = B and B.units[id]
	if not u then
		return nil
	end
	return {
		Id = u.id, Side = u.side, Kind = u.kind, Name = u.name, Hp = u.hp, MaxHp = u.maxHp, State = u.state, Meter = u.meter,
		Model = u.model, X = u.x, Z = u.z, Parked = u.parked == true, Mine = u.mine, Ally = u.ally,
		World = u.model and unitCenter(B, u) or nil,
		-- Phase 4: the unit's PetCard ({ Gui, Mode }), level, evolution stage, XP, the ring champion's crown
		Card = u.card and { Gui = u.card.Gui, Mode = u.card.mode } or nil,
		Level = u.level, Evo = u.evo, Xp = u.xp, XpNext = u.xpNext, Crowned = u.crowned,
		Writes = u.cardWrites or 0,
		-- Phase 5: the bench, the wind-up, the drawn root position (my fighter / helpers), the team's lives, detail
		Benched = u.benched == true, Windup = u.windup == true, Lives = u.lives, Detail = u.detail,
		Drawn = u.root and u.root.Position or nil, FlyAt = u.flyAt, SwapAt = u.swapAt,
		-- dungeon fixes: arriving (the model hidden until the flash), the drawn pet dash, the wild look
		Arriving = u.arrive ~= nil, Hidden = u.hidden == true, ArriveFx = u.arriveFx ~= nil, DashAt = u.dashAt,
		Wild = u.info.wild == true,
		-- pet attack VFX: the battle pose drawn last frame (PetPoses name; nil = none)
		Pose = u.poseShown, PoseP = u.poseShownP,
	}
end

-- wave 5 (bug #26): where the player's dungeon fighter is (still drawn) or was last drawn (<= LAST_DRAWN_AGE s ago)
-- -> Vector3, key | nil (PetController's hand-over: the follower walks back from there)
function BattleController.LastDrawn(userId)
	userId = tonumber(userId)
	if not userId then
		return nil
	end
	local B = St.battle
	if B and B.Mode == "Dungeon" then
		local u = Me.FighterOf(B, userId)
		local pos = u and Me.SpotOf(u)
		if typeof(pos) == "Vector3" then
			return pos, u.info and u.info.key
		end
	end
	local e = St.lastDrawn[userId]
	if e and os.clock() - e.At <= K.LAST_DRAWN_AGE then
		return e.Pos, e.Key
	end
	St.lastDrawn[userId] = nil
	return nil
end

-- wave 5 polish: is the player's dungeon fighter still drawn on the floor (a lost room's KO'd models linger END_LINGER)?
-- PetController keeps the followers parked while it is (never two copies of the team on screen)
function BattleController.FighterDrawn(userId)
	userId = tonumber(userId)
	local B = St.battle
	if not userId or not B or B.Mode ~= "Dungeon" then
		return false
	end
	local u = Me.FighterOf(B, userId)
	return u ~= nil and u.model ~= nil and u.model.Parent ~= nil
end

-- (hc-build3) the pets of a player that a raid or duel still draws within K.FIGHT_PETS studs of `at` (its end's linger included; my helpers
-- always: they come along with me, a teleport later than my followers' frame):
-- { [key] = { CFrame, Size = its root's height } }; nil = none, or they go now. PetController's followers wait for them and start from them
function BattleController.FightPets(userId, at)
	local B, out = St.battle, nil
	if not B or B.Mode == "Dungeon" or B.goes then
		return nil
	end
	for _, u in ipairs(B.list) do
		local key = u.info and u.info.key
		if u.owner == userId and key ~= nil and u.root and u.model and u.model.Parent then
			local cf = u.model:GetPivot()
			if (cf.Position - at).Magnitude <= K.FIGHT_PETS or (u.mine and B.Fighter and u.benched and not Me.Lies(u, os.clock())) then
				out = out or {}
				out[key] = { CFrame = cf, Size = u.root.Size.Y }
			end
		end
	end
	return out
end

function BattleController.LastDrawnKey(userId)
	local _, key = BattleController.LastDrawn(userId)
	return key
end

function BattleController.GetStats()
	local perf = St.perf
	local B = St.battle
	local models = 0
	if B then
		for _, u in ipairs(B.list) do
			if u.model then
				models = models + 1
			end
		end
	end
	local teles = 0
	if B then
		for _ in pairs(B.teles) do
			teles = teles + 1
		end
	end
	return {
		Frames = perf.frames,
		AvgMs = perf.frames > 0 and perf.total / perf.frames or 0,
		PeakMs = perf.peak,
		LastMs = perf.last,
		Units = B and #B.list or 0,
		Models = models,
		FxParts = St.fxLive,
		Effects = #St.effects,
		Numbers = #St.numbers,
		Flashes = #St.flashes,
		Telegraphs = teles,
		Builds = perf.builds,
		Bound = St.bound,
		HpWrites = Hud.hpWrites or 0,
		RingWrites = St.ringWrites or 0,
		Shakes = Hud.shakes or 0,
		CameraShakes = St.shakeCount or 0,
		Sent = St.sent or 0,
		Rejected = St.rejected or 0,
		Timeouts = St.timeouts or 0,
		Dashes = St.dashes or 0, -- pet dashes drawn (Dash events)
		Parries = St.parries or 0, -- wave 6: Parry events shown (PARRY!)
		Arrivals = St.arrivals or 0, -- arrival effects started (EvolutionFx.Arrive)
		AttackFx = Atk.Stats(), -- AttackFx.Stats() (nil before the first battle loads it)
		Focus = (function()
			local b = St.battle
			local u, auto = nil, false
			if b then
				u, auto = Units.FocusUnit(b)
			end
			return u and { Id = u.id, Auto = auto } or nil
		end)(),
		Split = (function()
			local out = {}
			for k, v in pairs(perf.split or {}) do
				out[k] = perf.frames > 0 and v / perf.frames or 0
			end
			return out
		end)(),
	}
end

function BattleController.ResetStats()
	St.perf = { frames = 0, total = 0, peak = 0, last = 0, builds = 0, split = {} }
end

-- the result card off (team balance: DungeonController's loss screen takes its place)
-- (LOOK-ui2) the result card is up: DailyController's K.WINDOWS asks this, so its Gift block stays hidden meanwhile (it came
-- back over the card's OK in the corner the card holds as soon as InBattle cleared)
function BattleController.IsOpen()
	return St.result ~= nil and Hud.result ~= nil and Hud.result.Visible == true
end

function BattleController.HideResult()
	Hud.HideResult()
end

-- (Pitch 2 item 02 B, look review round 1) the one result template for another end card (DungeonController's End card):
-- builds model M (Hud.ResultModel's shape: title, color, icon, sub, stats, chips, notes) into `body`; opts as
-- Hud.BuildResult (held-calls I2 cards: opts.Actions = { Items, Timer } puts a row of kit planks in OK's place, the
-- -> .Actions handle; PaintResultActions repaints it). -> { H, Ok, Segs, ReasonRow, Actions }. PaintResultTimer(t, frac) lights OK's lip parts, t = { segs, count, lit }
function BattleController.ResultTemplate(body, M, opts)
	return Hud.BuildResult(body, M, opts or {})
end

-- (held calls C21) the "Level ups:" note of an end card from a run's Ups ({ Name, Level, Ready }), for another card built
-- with ResultTemplate (DungeonController's End card); nil when there is none
function BattleController.LevelUpsNote(ups)
	return Hud.LevelUpsNote(ups)
end

function BattleController.PaintResultTimer(t, frac)
	Hud.PaintTimer(t, frac)
end

-- (held-calls I2 cards) a restart row built by ResultTemplate (opts.Actions; the template's return .Actions) repainted in
-- place: state.Locked = { [plank name] = true } (the locked look, no taps), state.Line = { [line name] = text }
function BattleController.PaintResultActions(handle, state)
	Hud.PaintResultRow(handle, state)
end

-- (keys look r3) a card that hangs under the enemy list (DungeonController's run chip, dropped there on a phone) asks for px
-- screen px under the list's last row (its tag) and above the action keys under it: the list shows fewer rows for it.
-- 0 / nil frees it. Lays the HUD out again only when the ask changes
function BattleController.ReserveUnderList(px)
	px = tonumber(px) or 0
	px = (px > 0) and math.ceil(px) or nil
	if Hud.listReserve == px then
		return
	end
	Hud.listReserve = px
	if St.battle and Hud.root then
		Hud.Rebuild()
	end
end

function BattleController.IsHudVisible()
	return Hud.gui ~= nil and Hud.gui.Parent ~= nil and ((Hud.team and Hud.team.Visible) or (Hud.cmd and Hud.cmd.Visible) or (Hud.result and Hud.result.Visible)) == true
end

function BattleController.Stop()
	if St.battle then
		Net.Cleanup(St.battle, true)
	end
	Fx.ClearAll()
	Atk.ClearAll()
	if St.screenFx then
		pcall(St.screenFx.gui.Destroy, St.screenFx.gui)
		St.screenFx = nil
	end
	Input.Bind(false)
	Input.Movement(nil, false)
	St.shake = nil
	if Mods.Cheer then
		pcall(Mods.Cheer.StopLoop)
	end
	for _, c in ipairs(St.conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	St.conns = {}
	if St.loop then
		St.loop:Disconnect()
		St.loop = nil
	end
	Hud.SetMenuHidden(false)
	Hud.SetVitalsHidden(false)
	Me.MouseHold("BattleResult", false)
	Me.MouseHold("BattleLeave", false)
	St.prompts = {}
	if Hud.gui then
		Hud.gui:Destroy()
	end
	Hud.gui = nil
	Hud.rows = {}
	Hud.helpers = {}
	Hud.buttons = {}
	Hud.more = nil
	Hud.next = nil
	Hud.info = nil
	Share.row = nil -- (review C: built once on the destroyed top card)
	Hud.watchCells = nil
	Hud.leave = nil
	Hud.cheer = nil
	CheerUp.placed = nil
	Hud.retreat = nil
	Leave.buttons = {}
	St.result = nil
	St.next = nil
	St.ringLast = nil
	for _, p in ipairs(St.pool) do
		pcall(p.Destroy, p)
	end
	St.pool = {}
	St.fxLive = 0
	if St.folder then
		pcall(St.folder.Destroy, St.folder)
		St.folder = nil
		St.fxFolder = nil
	end
	St.initialized = false
end

function BattleController.Init()
	if St.initialized then
		return
	end
	St.initialized = true
	local conns = St.conns
	conns[#conns + 1] = UserInputService.InputBegan:Connect(function(input, processed)
		local ok, err = pcall(Input.OnBegan, input, processed)
		if not ok then
			warnOnce("input", err)
		end
	end)
	conns[#conns + 1] = UserInputService.InputEnded:Connect(function(input)
		local ok, err = pcall(Input.OnEnded, input)
		if not ok then
			warnOnce("input2", err)
		end
	end)
	local okGp, gpConn = pcall(function()
		return UserInputService.LastInputTypeChanged:Connect(function(t)
			local gp = t == Enum.UserInputType.Gamepad1 or t == Enum.UserInputType.Gamepad2
			if gp ~= St.gamepad then
				St.gamepad = gp
				pcall(Hud.Keys)
			end
		end)
	end)
	if okGp and gpConn then
		conns[#conns + 1] = gpConn
	end
	-- the prompts shown to me: E presses them, not ELEMENT (Input.PromptShown)
	pcall(function()
		local pps = game:GetService("ProximityPromptService")
		conns[#conns + 1] = pps.PromptShown:Connect(function(prompt)
			St.prompts[prompt] = true
		end)
		conns[#conns + 1] = pps.PromptHidden:Connect(function(prompt)
			St.prompts[prompt] = nil
		end)
	end)
	-- own pets' level / XP from the profile mirror (after a fight's rewards land: the cards follow)
	local okS, sConn = pcall(function()
		return Mods.State and Mods.State.Changed and Mods.State.Changed:Connect(function()
			if St.battle then
				pcall(Cards.FromState, St.battle)
			end
		end)
	end)
	if okS and sConn then
		conns[#conns + 1] = sConn
	end
	-- the Graphics setting drives AttackFx's quality (like PetFx: ClientSettings.Changed "Gfx", then
	-- GraphicsQuality.Effective() once GraphicsQuality has applied it)
	local okG, gConn = pcall(function()
		if Mods.Settings == nil then
			Mods.Settings = optional(Client, "ClientSettings") or false
		end
		local cs = Mods.Settings
		return cs and cs.Changed and cs.Changed:Connect(function(key)
			if key == "Gfx" then
				task.defer(Atk.SyncQuality)
			end
		end)
	end)
	if okG and gConn then
		conns[#conns + 1] = gConn
	end
	local cam = workspace.CurrentCamera
	if cam then
		conns[#conns + 1] = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if St.battle then
				pcall(Hud.Rebuild)
			end
			local r = St.result
			if r and r.battle and Hud.result and Hud.result.Visible then
				pcall(Hud.ShowResult, r.battle, r.payload) -- the card re-places itself (top right on a landscape phone)
			end
		end)
	end
	-- wave 6: the podium cheer loop follows the server's OnPodium attribute
	if LocalPlayer then
		local okP, pConn = pcall(function()
			return LocalPlayer:GetAttributeChangedSignal((Config.Attr and Config.Attr.OnPodium) or "OnPodium"):Connect(function()
				local ok, err = pcall(Cheer.SyncPodium)
				if not ok then
					warnOnce("podium", err)
				end
			end)
		end)
		if okP and pConn then
			conns[#conns + 1] = pConn
		end
		pcall(Cheer.SyncPodium)
	end
	-- the remote (BattleState may arrive a little after the controller starts)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("Remotes", 30)
		local remote = folder and folder:WaitForChild("BattleState", 30)
		if not remote or not St.initialized then
			if St.initialized then
				warnOnce("remote", "BattleState remote not found: battles will not be drawn")
			end
			return
		end
		conns[#conns + 1] = remote.OnClientEvent:Connect(function(kind, payload, battleId)
			local ok, err = pcall(BattleController.HandleState, kind, payload, battleId)
			if not ok then
				warnOnce("state_" .. tostring(kind), "BattleState " .. tostring(kind) .. " failed: " .. tostring(err))
			end
		end)
		commandRemote()
	end)
end

BattleController._Units = Units -- TESTS ONLY (tools/smoke_p6_creatures.lua: the fx mesh slots)
BattleController._Me = Me -- TESTS ONLY (tools/smoke_p7vfx_client.lua: the Eclipse dim, Task 11)
BattleController._Fx = Fx -- TESTS ONLY (tools/smoke_p7vfx_client.lua: the Special pre-charge, Task 11b: numbers / flashes)
BattleController._Ring = Ring -- TESTS ONLY (tools/smoke_ring_noheal_client.lua: the run card's line, HUD cleanup Task 4)
BattleController._Hud = Hud -- TESTS ONLY (tools/smoke_wave6.lua: the vitals hold let go without a battle gui, quick wins review)
BattleController._Cards = Cards -- TESTS ONLY (tools/smoke_battle_tags.lua: the unit cards the damage total clears)
BattleController._St = St -- TESTS ONLY (tools/smoke_kitb_ui.lua battle_family_fits: Hud.ModeText of the drawn battle, U9-6 review)

-- TESTS ONLY (Task 11b): the raw battle unit record (its drawn HP, hold, hurt time) and my predicted charge
function BattleController._Unit(id)
	local B = St.battle
	return B and B.units[id] or nil
end

function BattleController._Pre()
	return St.pre
end

-- TESTS ONLY (battle-feel T3): the live server casts { [unit] = { Kind, DueAt } } of the battle on screen
function BattleController._Casts()
	local B = St.battle
	return B and B.casts or nil
end

-- TESTS ONLY (fix round 2, M5'): the inhale records by token
function BattleController._Inhales()
	return St.inhales
end

-- (Task 11) loads client/Controllers/AttackFx and points its Hooks at this controller (camera punch, edge glow, the
-- battle dim) outside a battle too: the /fx preview (DevPetShow) shows a signature's dim as a battle would. -> loaded
function BattleController.FxHooks()
	local m = Atk.Mod()
	Atk.Hook(m) -- (again: a hook someone cleared is pointed back here)
	return m ~= nil
end

-- (Task 11 fix round 1, M2) true while this controller's frame loop runs and steps AttackFx itself (Atk.Update): the
-- /fx preview (DevPetShow) then leaves its own AttackFx.Update out, so an effect is stepped once a frame (an Eclipse dim
-- in /fx wakes this loop through Me.Dim). The loop keeps running while any AttackFx effect lives (Atk.Pending).
-- (fix round 2, M8) and only while the loop really reaches Atk.Update: the last frame it ran (St.frameNo, counted first
-- thing in onFrame) is the frame Atk.Update stepped (St.fxFrame). A loop that fails earlier in its frame every frame
-- (pcall'd, one warning) stays connected but steps nothing: the caller then steps AttackFx itself. (Either order of the
-- two RenderStepped handlers in a frame: before onFrame both still hold the last frame's numbers, after it this one's)
function BattleController.StepsAttackFx()
	return St.loop ~= nil and Mods.AttackFx ~= nil and Mods.AttackFx ~= false and St.fxFrame == St.frameNo
end

-- TESTS ONLY (tools/smoke_dev.lua, M8): re-arm a once-only warning after a check that faults a frame on purpose
function BattleController._Unwarn(key)
	St.warned[key] = nil
end

return BattleController
