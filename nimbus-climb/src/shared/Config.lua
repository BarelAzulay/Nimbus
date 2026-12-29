-- Config: every tunable number and shared name in Nimbus Climb lives here.
-- Plain Lua 5.1-compatible syntax only (no Luau type annotations, `continue`, `+=`).

local Config = {}

Config.GameName = "Nimbus Climb"
Config.Tagline = "Climb the storm. Together."
-- (credits look B) the creator's Roblox account (St.Gavin): the Credits polaroid shows its headshot when the game is not
-- owned by a user account (a group game; game.CreatorId is the owner's id otherwise). The names are UpdateNotes.Credits.
Config.CreatorUserId = 93742920

----------------------------------------------------------------------
-- Character physics (applied to every Humanoid by PlayerService)
----------------------------------------------------------------------
local P = {
	Gravity = 196.2,
	WalkSpeed = 16,
	RunSpeed = 27,
	JumpPower = 52, -- Humanoid.UseJumpPower must be true
	MaxHealth = 100,
	DashSpeed = 85,
	DashDuration = 0.18,
	DashCooldown = 1.6,
	DashStaminaCost = 35, -- Phase 5 (3.9): 4 dashes from full
	MaxStamina = 150, -- Phase 5 (3.9): was 100
	StaminaRegen = 45, -- per second while not running (Phase 5: was 22; a full refill takes ~3.3 s)
	RunStaminaDrain = 14, -- per second while running (~10.7 s of running from full)
}
-- Derived numbers the course generator relies on (studs).
P.JumpHeight = (P.JumpPower * P.JumpPower) / (2 * P.Gravity) -- ~6.9
P.AirTime = (2 * P.JumpPower) / P.Gravity -- flat jump, ~0.53s
P.MaxRunGap = P.RunSpeed * P.AirTime -- ~14.3 theoretical
P.DashBonus = (P.DashSpeed - P.RunSpeed) * P.DashDuration -- ~10.4 extra
P.MaxDashGap = P.MaxRunGap + P.DashBonus -- ~24.7 theoretical
Config.Physics = P

-- Phase 5 (contract 3.9 / 4.4): inside a battle zone a dash costs no stamina and the character walks / runs at the
-- fighter's legal battle speed. BattleController calls MovementController.SetFreeDash(true) / SetBattleSpeed(walk, run)
-- on Start and resets them on End; MovementController's EXHAUST_RESUME is 22 (15% of MaxStamina).
Config.Movement = {
	FreeDashInBattle = true, -- MovementController.SetFreeDash(true) while a battle runs
	ExhaustResume = 22, -- stamina needed to run again after hitting 0 (15% of MaxStamina)
}

----------------------------------------------------------------------
-- Names shared by server + client
----------------------------------------------------------------------
Config.Tags = {
	Checkpoint = "NC_Checkpoint", -- attr CheckpointIndex (int, 1..N)
	FinishPad = "NC_FinishPad",
	CloudToken = "NC_CloudToken", -- attr Value (int, default 1)
	SpinBar = "NC_SpinBar", -- attrs Speed (deg/s), Damage
	StormCloud = "NC_StormCloud", -- attr DPS (damage per second)
	LightningZone = "NC_LightningZone", -- attrs Damage, Interval, Warning
	VanishCloud = "NC_VanishCloud", -- attrs VanishDelay, ReturnDelay
	MovingCloud = "NC_MovingCloud", -- attrs EndOffset (Vector3), Period
	BouncePad = "NC_BouncePad", -- attrs Power, LaunchSpeed (horizontal studs/s when the player is moving)
	PressurePlate = "NC_PressurePlate", -- attr BridgeId (string)
	PlateBridge = "NC_PlateBridge", -- attr BridgeId (string)
	-- v2 hazards / elements
	Pendulum = "NC_Pendulum", -- the beam part; attrs Hinge (Vector3 world pivot), Axis (Vector3 world unit, swing axis), Period, Arc (deg each side), Damage
	WindGust = "NC_WindGust", -- invisible volume part; attrs Force (studs/s push), Direction (Vector3 unit), Interval, Warning
	CloudCannon = "NC_CloudCannon", -- the pad part; attrs Target (Vector3 world landing point), FlightTime (s)
	GoldenToken = "NC_GoldenToken", -- a CloudToken whose Value is 5 (also carries CloudToken tag)
	-- store (2026-11-04)
	TroveLid = "NC_TroveLid", -- the Sky Trove's lid part (TroveController swings it open on the client; no attrs)
	-- lobby shop (spec 5.12): lobby motion driven by the client (LobbyFxController); the server never animates
	Spin = "NC_Spin", -- a part turning about its Y axis; attrs SpinSeconds (one turn), BobStuds, BobSeconds (optional bob)
	Bob = "NC_Bob", -- a part or BillboardGui bobbing up and down; attrs BobStuds (amplitude), BobSeconds (period)
	LeaderboardFace = "NC_LeaderboardFace", -- (lobby shop, review round 1) the lobby board's Face: LeaderboardController adorns it
}

-- Attributes set on Player instances by the server (client HUD reads them).
Config.Attr = {
	Tokens = "CloudTokens", -- lifetime total (persisted)
	MatchTokens = "MatchTokens", -- collected in current match
	InMatch = "InMatch", -- bool
	Downed = "Downed", -- bool (KO'd inside a match)
	Stamina = "Stamina", -- number, written by the client controller only
	EquippedPets = "EquippedPets", -- csv of pet ids, e.g. "cloudy_dragon,pebble_pup" ("" when none)
	SpotIndex = "SpotIndex", -- lobby spot number (1..Config.Lobby.SpotCount), absent when none
	PerkStaminaRegen = "PerkStaminaRegen", -- number, e.g. 0.2 = +20% stamina regen (server writes)
	-- v3 (see ARCHITECTURE_V3.md). Cash and Gems arrive with the tycoon phase; the HUD shows them only once set.
	Cash = "Cash", -- number, tycoon money (server writes)
	Gems = "Gems", -- number, premium currency (server writes)
	-- Phase 4 (ARCHITECTURE_V3.md "Phase 4 build contract", section 5.3)
	EquippedInfo = "EquippedInfo", -- "23:1,5:0" level:evolution stage per EquippedPets entry (PetService writes)
	HomePortal = "HomePortal", -- "x,y,z,yaw,closesAt" while the owner's home portal is open, absent when closed (TycoonService)
	PortalArrived = "PortalArrived", -- server time of the last arrival through the home portal (TycoonService)
	-- Phase 5 (ARCHITECTURE_V3.md "Phase 5 build contract", section 10.2)
	InBattle = "InBattle", -- battle id, or a dungeon RUN id ("D12") for the whole run (BattleService / DungeonService write; C11)
	InFight = "InFight", -- bool: BattleController draws this player's pets now (DungeonService; dungeon fights only, bug #26)
	Berries = "Berries", -- whole berries (DataService only, inside AddBerries / SpendBerries, <= 2 writes/s)
	ObbyLevel = "ObbyLevel", -- the obby difficulty id the player picked at the Obby gate (PortalService writes)
	ProfileLoaded = "ProfileLoaded", -- true once the profile is loaded or provisional (DataService writes; the loading screen reads it)
	-- wave 6 (fight focus): the trainer is locked on the podium (Champion Ring / PvP duel); the client loops the cheer emote
	OnPodium = "OnPodium", -- bool, absent when free (BattleService / Podium write)
	-- store (2026-11-04; docs/superpowers/specs/2026-11-04-shop-retention-design.md 5.4): StoreService / Multipliers write,
	-- the client only reads them (attributes are never read back by the server: Z3)
	OwnedPasses = "OwnedPasses", -- csv of the owned pass keys, e.g. "VIP,Cash2x" ("" when none)
	StoreBought = "StoreBought", -- csv of the Once pack keys bought, e.g. "Starter" ("" when none)
	XpBoostEnds = "XpBoostEnds", -- unix seconds the XP potion bank ends; 0 = no potion running
	StorePreview = "StorePreview", -- bool: Studio or an allowed dev sees every Store item, Id 0 included (PREVIEW buttons prompt nothing)
	-- lobby shop (docs/superpowers/specs/2026-11-07-lobby-shop-design.md 5.2): DataService writes it, the client only reads it
	GemsSettled = "GemsSettled", -- true while this server owns the save (the session lock's flag, OwnsSave); absent before, removed (nil, never written false) when ownership lapses with the player here, set again by the next landed write (review round 2)
	-- session lock (docs/superpowers/specs/2026-11-10-session-lock-design.md 5, 18): DataService writes it, the client only
	-- reads it (the loading caption)
	SaveWaiting = "SaveWaiting", -- true while the load waits for, or the session is provisional because of, another server's lock
	SecretPityLeft = "SecretPityLeft", -- 1..PityAt: Secret Roulette spins left until a sure Secret (PetService; absent while
	-- loading, provisional or not settled; the Secret card's chip reads it)
	XpPassState = "XpPassState", -- StoreService.PassState(player, "PetXp2x"): "Owned" | "NotOwned" | "Checking" | "Unavailable",
	-- written on every change (the shop's gem potion label reads it; the server never reads it back)
	TroveGroupDone = "TroveGroupDone", -- true once the saved Sky Trove Group ask is set (TroveService: load, recovery, claim;
	-- never cleared); the client hides the trove's Join sign for that player only
	-- titles (spec 16.6): LeaderboardService writes them (only the server), the client's title tag reads them
	Title = "Title", -- "Creator" | "Top10" | "Top100", absent otherwise (Config.Leaderboard.RankTitles)
	TitleRank = "TitleRank", -- the Trophies rank 1..100 while the player is in the top 100 read, absent otherwise
	PlatesNote = "PlatesNote", -- true while this player is still owed the one "Upgrade your home from the Home button" toast
	-- (owner decision 82; TutorialService writes it, client/Controllers/PlatesNote shows the toast and reports it)
}

Config.Remotes = {
	-- server -> client
	"Notify", -- (text:string, kind:string, duration:number)  kind: info|good|bad|token
	"DamageTaken", -- (amount:number, sourceKind:string)
	"PartyState", -- (state:table|nil)  see ARCHITECTURE.md
	"MatchState", -- (state:table|nil)  see ARCHITECTURE.md
	"MatchResult", -- (result:table)
	"DashFx", -- (userId:number)  server -> all clients, for others' trails
	"ProfileSync", -- (snapshot:table)  see ARCHITECTURE_V2.md
	"RouletteResult", -- (result:table)    see ARCHITECTURE_V2.md
	"OpenPanel", -- (panelId:string, args:table|nil)  e.g. ("Shop", {Tab="Roulette", RouletteId="Cloud"})
	"TutorialState", -- (state:table)  v3, see ARCHITECTURE_V3.md
	"DevPetShow", -- (action:string, payload:table)  developer pet showcase for the developer's own client:
	--   Spawn {PetId, Stage} / Lineup {Stage, PetIds} / Evolve {Steps = {{PetId, From, To}...}} / Clear {}
	-- client -> server
	"Dash", -- ()
	"LeaveParty", -- ()
	"LeaveMatch", -- ()
	"RequestProfile", -- ()  asks for a fresh ProfileSync
	"BuyRoulette", -- (rouletteId:string, currency:string|nil, spins:1|3|nil)
	"EquipPet", -- (petId:string)
	"UnequipPet", -- (petId:string)
	"GoToSpot", -- ()
	"TutorialEvent", -- (eventName:string)  v3: client-observed tutorial events (window opened, skip)
	"IndexClaim", -- (groupId:string)  v3: claim a completed Pet Index group reward
	"DevCommand", -- (command:string, arg:any)  developer tools; the server only obeys allowed players (Config.Dev)
	-- Phase 2 (ARCHITECTURE_V3.md "Phase 2 build contract")
	"HomeAction", -- (action:string, arg:any)  Upgrade / GardenSet / Collect / Prestige / GoHome (Phase 4: GoHome opens the home portal)
	"PetCare", -- (action:string, a:any, b:any)  Phase 5: Feed (key) spends berries; Evolve (key) / Train (key, stat) / TrainStop (key); Cook / GymSet are retired (one toast)
	"Fusion", -- (action:string, a:any, b:any, moves:string|nil)  Upgrade / Mix (moves "BB" | "BS" | "SB" | "SS"; nil = "BB")
	-- Phase 3 (ARCHITECTURE_V3.md "Phase 3 build contract")
	"BattleState", -- server -> client (kind:string, payload:table)  Start / Snapshot / Events / End
	"BattleCommand", -- (action:string, a:any, b:any)  Phase 5: Attack / Element / Special / Dash / Target / Buff / Swap / Cheer / Retreat / Engage (boss raids) / Forfeit
	"BattleRequest", -- (action:string, a:any, b:any)  TeamSet / TeamSelect / Challenge / ChallengeReply / Queue / Unqueue / RaidDare (tierId) / LeaveRaid / Ring (Phase 4: startRound); Phase 5: Trial is gone
	"ArenaState", -- server -> client (state:table)  next event, countdown, raid status, leaderboard
	-- Phase 5 (ARCHITECTURE_V3.md "Phase 5 build contract" 5.7, 6.3, 7.2)
	"DungeonRequest", -- (action:string, a:any, b:any)  Open / Create (floor) / Join (leaderUserId) / Leave / Ready (bool) / SetFloor (floor) / Start / Solo (floor) / Quit / Chest / Kick (userId) / Again / Next (restart record id) / Stay (bool, restart record id)
	"DungeonState", -- server -> client (kind:string, payload:table)  Lobby / Run / Loot / Chest / End / Enter / Fade / Restart (<= 1 KB, <= 1/s per client)
	"ObbyPick", -- (levelId:string, mode:nil|"Restart"|"Stay")  nil: pick an obby level at the Obby gate (PortalService.PickLevel; unlocked levels only); "Restart" / "Stay": a won match's restart (MatchService.Restart / Stay)
	"SettingsSet", -- (key:string, value:any)  Music / Sfx 0..10, Gfx "Auto"|"Low"|"High", Shake / MouseLock / FastHatch bool, SeenNotes int (DataService)
	"MenuPlay", -- ()  the main menu's PLAY: the server spawns the character (PlayerService.SpawnPlayer; first per session, 1/s)
	"QuickTravel", -- (dest:string) "Plaza" | "Altar"  "Plaza": the pill's Travel button, opens the home portal to the lobby; "Altar" (shop-area 16.17.3): the Shop's Secret card TRAVEL, straight to the Storm Altar's landing (GateService.Travel)
	-- store (2026-11-04; docs/superpowers/specs/2026-11-04-shop-retention-design.md): the Store, the daily gifts, the Sky Trove
	"StoreRequest", -- (action:string, key:string)  "Buy" (a Config.Store.Items key) / "GemBuy" (a Config.Store.GemItems key)
	--   Buy: the server prompts the pass / product (the client never prompts); GemBuy: StoreService.BuyWithGems spends the gems
	"DailyRequest", -- (action:string, tier:number|nil)  "Claim" (the streak gift) / "ClaimPlay" (tier) / "ClaimPlayAll" (every Ready play tier, one toast) (DailyService)
	"DailyState", -- server -> client (state:table)  the streak, the resolved cells, the play clock and its tiers, Play.Active
	"TroveRequest", -- (action:string)  "Joined": the client's PromptJoinAsync answered Joined / AlreadyMember (TroveService checks once per visit)
	"TroveState", -- server -> client (state:table)  the asks' states (Open / Done / Checked / Unavailable) and the reward
	"LeaderboardState", -- server -> client (state:table)
}

----------------------------------------------------------------------
-- Damage
----------------------------------------------------------------------
Config.Damage = {
	IFrames = 0.6, -- seconds of invulnerability after a hit
	DownedHealth = 1, -- Humanoid.Health a downed player is held at
	ReviveHealthFraction = 0.5, -- revived players come back with 50%
	CheckpointHealFraction = 0.35, -- everyone alive heals this much at a checkpoint
	VoidDamage = { Easy = 10, Medium = 15, Hard = 22, Extreme = 30, Saint = 40 },
	Kinds = { "Void", "Lightning", "SpinBar", "Storm", "Pendulum", "Other" },
}

----------------------------------------------------------------------
-- Lobby (a big floating cloud village high in the sky)
----------------------------------------------------------------------
-- Phase 5 (ARCHITECTURE_V3.md "Phase 5 build contract" 6.1): a bigger plaza with the Gate Court (the six mode gates on
-- one arc: Home, Obby, Dungeon, Ring, Arena, Altar, left to right at GateFacing - 2.5 .. + 2.5 steps). Plaza-local
-- angles: 0 = +X, 90 = +Z.
Config.Lobby = {
	Origin = Vector3.new(0, 300, 0), -- centre of the main plaza surface
	PlazaRadius = 150, -- was 110
	GateArcRadius = 118, -- the six gates stand on this arc (replaces PortalRingRadius 88); pad centres at r 104
	GateStep = 14.5, -- degrees between gates (29.8 studs)
	GateFacing = 90, -- degrees: the arc's middle (+Z); the spawn looks this way
	-- (ring12, owner decisions 77 and 80, 2026-12-27: map B) 12 homes, one every 30 degrees, on a ring of 300; it was 16 on
	-- 340. A saved SpotIndex over SpotCount loses only its "last home" hint (DataService). The homes, streets, bridges, gardens,
	-- the Altar and the Arena all follow these two numbers (LobbyBuilder computeLayout); the baked meshes do not: see
	-- LobbyBuilder's LayoutSig note before changing them
	SpotRingRadius = 300, -- the player home plots stand on this ring
	SpotCount = 12, -- one saved spot per player; set the place's Max Players to <= this
	SpotsFullText = "Every home is taken right now. One opens when a player leaves.", -- to a player with no home on a full server (SpotService, TycoonService)
	PlotSize = 72, -- flat square buildable area (studs) of each home plot (read by TycoonCatalog)
	ShopOffset = Vector3.new(0, 0, -196), -- shop island centre relative to Origin (was -150)
	KillY = 100, -- fall below this -> teleport back to the plaza
	-- ZoneRadius (set below, from the ring): the lobby zone (Config.InLobbyZone): the plaza, the shop and garden islands and the
	-- spoke bridges, up to the ring street's inner edge
	ZoneBand = 80, -- studs above / below Origin that still count as the lobby zone
	ZoneAltarAttr = "AltarIslandAt", -- Workspace attribute (Vector3, StormAltar.Build): the Altar island sits inside ZoneRadius ...
	ZoneAltarReach = 32, -- ... so this many studs around it, and around its bridge out to the street, are not the lobby
}
-- (ring12) half a plot + the 4-stud verge + the 14-stud street in front of it (LobbyBuilder G.StreetR - G.StreetW / 2): 246
Config.Lobby.ZoneRadius = Config.Lobby.SpotRingRadius - Config.Lobby.PlotSize / 2 - 18

-- True when a position is in the lobby proper: never a home plot, the ring street, the Arena island or a match course (they
-- lie outside ZoneRadius), nor the Altar island and its bridge (the hole around ZoneAltarAttr, read live: it replicates).
-- Safe on the server and the client; junk is false.
function Config.InLobbyZone(pos)
	if typeof(pos) ~= "Vector3" or pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then
		return false
	end
	local L = Config.Lobby
	local dx, dz = pos.X - L.Origin.X, pos.Z - L.Origin.Z
	if dx * dx + dz * dz > L.ZoneRadius * L.ZoneRadius or math.abs(pos.Y - L.Origin.Y) > L.ZoneBand then
		return false
	end
	local altar = workspace:GetAttribute(L.ZoneAltarAttr)
	if typeof(altar) == "Vector3" then
		-- the distance to the ray from the island's centre straight out from the plaza
		local ax, az = altar.X - L.Origin.X, altar.Z - L.Origin.Z
		local len = math.sqrt(ax * ax + az * az)
		if len > 0 then
			ax, az = ax / len, az / len
			local rx, rz = pos.X - altar.X, pos.Z - altar.Z
			local along = math.max(0, rx * ax + rz * az)
			local ox, oz = rx - ax * along, rz - az * along
			if ox * ox + oz * oz <= L.ZoneAltarReach * L.ZoneAltarReach then
				return false
			end
		end
	end
	return true
end

-- shop-area (spec 16.17.3): true when a position is at the Storm Altar, where the Secret roll happens: within
-- Config.Gems.SecretRoulette.AltarRange (+ slack, a number >= 0; anything else counts as 0) studs horizontally of the
-- island's site (the Workspace attribute Config.Lobby.ZoneAltarAttr, written by StormAltar.Build, replicated) and within
-- AltarBand studs of its height. No attribute, junk or a non-finite position: false (fails closed). Server (PetService's
-- rule, with AltarRangeSlack) and client (the Shop's Secret card, no slack) alike.
function Config.AtAltar(pos, slack)
	if typeof(pos) ~= "Vector3" then
		return false
	end
	local x, y, z = pos.X, pos.Y, pos.Z
	if x ~= x or y ~= y or z ~= z or math.abs(x) == math.huge or math.abs(y) == math.huge or math.abs(z) == math.huge then
		return false
	end
	local site = workspace:GetAttribute(Config.Lobby.ZoneAltarAttr)
	if typeof(site) ~= "Vector3" then
		return false
	end
	local def = type(Config.Gems) == "table" and Config.Gems.SecretRoulette or nil
	local range = type(def) == "table" and tonumber(def.AltarRange) or nil
	local band = type(def) == "table" and tonumber(def.AltarBand) or nil
	if not range or not band then
		return false
	end
	local extra = tonumber(slack) or 0
	if extra ~= extra or extra < 0 or extra == math.huge then
		extra = 0
	end
	local reach = range + extra
	local dx, dz = x - site.X, z - site.Z
	return dx * dx + dz * dz <= reach * reach and math.abs(y - site.Y) <= band
end

----------------------------------------------------------------------
-- Match settings + difficulties
----------------------------------------------------------------------
Config.Match = {
	MinPlayers = 1,
	MaxPlayers = 4,
	PartyCountdown = 15, -- seconds, starts when the first player enters a portal
	FullPartyCountdown = 4, -- shortened countdown once the party is full
	IntroCountdown = 5, -- "3-2-1" on the start platform (players frozen)
	EndScreenSeconds = 10, -- results screen before returning to lobby
	ArenaOrigin = Vector3.new(4000, 800, 0), -- start-platform centre of slot 1
	SlotSpacing = 800, -- studs between concurrent matches along +X
	MaxConcurrent = 6,
	TokenBonusOnWin = { Easy = 10, Medium = 20, Hard = 35, Extreme = 60, Saint = 100 },
	-- (owner decision 53) the win bonus of a match started by "Play again" (the same level again): the button skips the
	-- portal's wait, so with this a typical player earns the same a minute both ways. The pickups are never cut
	TokenBonusOnAgain = { Easy = 0, Medium = 5, Hard = 20, Extreme = 45, Saint = 85 },
}

-- Overall shape of a course, and the stage themes a course is assembled from.
-- (Semantics in ARCHITECTURE_V2.md. CourseBuilder owns the geometry.)
Config.Archetypes = { "Straight", "Zigzag", "Serpent", "Spiral" }
Config.StageThemes = {
	"Stones", -- plain steps of varied size/shape
	"Beams", -- narrow beams to balance on
	"Bounce", -- bounce pads launching to higher steps
	"Moving", -- clouds sliding back and forth
	"Spin", -- spinning-bar platforms
	"Storm", -- dark rain clouds that drizzle damage
	"Lightning", -- warned lightning strike zones
	"Vanish", -- steps that fade after you land
	"Cannon", -- cloud cannons that fling you to the next island
	"Wind", -- periodic wind gusts pushing sideways
	"Pendulum", -- swinging beams over narrow steps
	"Plates", -- co-op pressure-plate bridges
	"DashGap", -- gaps that need a dash
	"Gauntlet", -- short mixed hazard run
}
Config.Course = {
	MaxRadius = 170, -- no step further than this (horizontal) from the start platform centre
	-- Min free headroom above any walkable top surface (no overhanging steps). A full jump needs
	-- JumpHeight (~6.9, Config.Physics) + the character's height (~5.2) = ~12.1 studs of free air, so the
	-- generator keeps the underside of anything overhanging at least Clearance + 0.3 above the top. Do not
	-- lower this below ~12: an overhanging step would make a full jump bonk its head on it.
	Clearance = 13,
	-- kit-b O1 (slop-audit round 3, finding 1): the far puffs and the cloud sea wear Blender voxel cumulus, one invisible
	-- NC_Detail anchor each (CourseBuilder LM.Puff). Far / Sea list the obby's own variants: the ones with an id take
	-- turns (layout seed + puff order, so neighbours differ). While none has an id the lobby's sky cumulus stand in:
	-- Small for a far puff under SmallBelow studs of radius, Big above it and for the sea (at SeaScale). A puff whose key
	-- has no id keeps today's Part build (empty MeshIds = today's game).
	-- Fit[key]: Width = X size at scale 1 (the far scale is clamp(2r / Width, Min, Max), so the voxels stay near the
	-- lobby's), Lift / Top = pivot to the lowest / highest voxel, Reach = the farthest X / Z voxel from the pivot (the
	-- step clearance). A key without a Fit reads them from its manifest Bounds (Min 0.45, Max 1).
	Clouds = {
		Far = { "cloud_obby_far_1", "cloud_obby_far_2", "cloud_obby_far_3", "cloud_obby_far_4" },
		Sea = { "cloud_obby_sea_1", "cloud_obby_sea_2" },
		Small = "cloud_sky_small",
		Big = "cloud_sky_big",
		SmallBelow = 24,
		SeaScale = 1,
		Fit = {
			cloud_sky_small = { Width = 68, Lift = 10, Top = 22, Reach = 37, Min = 0.6, Max = 1.0 },
			cloud_sky_big = { Width = 117, Lift = 15, Top = 36, Reach = 61.5, Min = 0.45, Max = 1.0 },
		},
		-- kit-b O2 (finding 2): the voxel puff each platform's slab sits in (CourseBuilder Mesh.under). The obby's own
		-- puffs come first (UnderKeys, UnderPad below); the lobby's bridge puff Under stands in where they have no id or
		-- would reach another solid. UnderFit: scale = clamp(short side / Short, Min, Max) (then 1, then Min while the puff
		-- would reach another step's slab or the Clearance above it); Lo / Hi = the key's manifest Bounds at scale 1, so the
		-- top voxel (Hi[2] above the pivot) meets the slab's underside. No id, or no scale clears: the Part build stays.
		Under = "cloud_puff_s",
		UnderFit = { Short = 14, Min = 0.6, Max = 1.4, Lo = { -10.5, -10, -6.5 }, Hi = { 10.5, 3, 7.5 } },
		-- kit-b clouds wave (B1 ids): the obby's own platform puffs. Pivot = the Seat = the slab's underside centre, X along
		-- the long side; Slab = the footprint { long, short } its rim hugs at scale 1. A pad (Start / Checkpoint / Finish)
		-- wears UnderPad, any other platform the UnderKeys key whose fit max(long / Slab[1], short / Slab[2]) is nearest 1;
		-- scale = the fit clamped to UnderFit Min / Max, then 1, then Min while it would reach another solid. Lo / Hi come
		-- from the manifest Bounds.
		UnderKeys = {
			{ Key = "cloud_obby_under_s", Slab = { 12.5, 10 } },
			{ Key = "cloud_obby_under_m", Slab = { 15.5, 12.5 } },
			{ Key = "cloud_obby_under_l", Slab = { 19, 15.5 } },
		},
		UnderPad = { Key = "cloud_obby_under_pad", Slab = { 30, 30 } },
		-- kit-b O3 (finding 14): the dark cloud over a Storm step (CourseBuilder Mesh.storm), 2-3 anchors of the first key
		-- with an id, the lowest voxel StormBase studs over the platform top; its fit comes from the key's manifest. The
		-- lobby's cloud_storm_puff is left off on purpose: 8 boxes / 96 tris, it reads as a box at this size (O3 render).
		-- obby_storm_cloud has an id since the B1 upload; at id 0 the Part puffs come back. StormBase 7: at 4.5 the B1
		-- render put the cloud's bottom at the player's neck, so it hangs above the head (the top stays under Clearance).
		Storm = { "obby_storm_cloud" },
		StormBase = 7,
		-- kit-b clouds wave (owner's call 2026-11-13: trim far clouds on phones / Low, the 300k triangle budget stays):
		-- each course tags PhoneTrim of its far clouds (the heaviest keys first, the smaller one on a tie) PhoneTrimTag,
		-- and more while its cloud set still tops PhoneRoom (300,000 less the 151,554 of 16 players x 3 pets:
		-- a full server until ring12; with today's 12 it only errs on the light side,
		-- tools/mesh_budget.py), then sea clouds once every far one is (3 of 125 probed courses, all Saint, went past 4;
		-- the heaviest trimmed 17 far + 1 sea); client GraphicsQuality parks them on a touch-only device (Low parks every
		-- NC_Detail cloud anyway). Desktop High keeps them all.
		-- tools/smoke_kitb_obby.lua obby_tris_budget_phone pins the worst case under 300k.
		PhoneTrim = 4,
		PhoneRoom = 148445,
		PhoneTrimTag = "NC_PhoneTrim",
	},
	-- kit-b O4 (finding 12): help text that names keys, one per device. CourseBuilder writes the Keyboard text and tags
	-- the label (Tag, attribute HelpKey); MovementController puts the text of the player's device on it and follows a
	-- change of device. Keys: Shift / Space / Q on a keyboard, L3 / A / B on a gamepad, the RUN / jump / DASH buttons on
	-- touch (MovementController's bindings).
	Help = {
		Tag = "NC_HelpText",
		Climb = {
			Keyboard = "Run:  SHIFT\nJump:  SPACE\nDash:  Q\nGrab the floating clouds!",
			Touch = "Run:  the RUN button\nJump:  the jump button\nDash:  the DASH button\nGrab the floating clouds!",
			Gamepad = "Run:  click L3\nJump:  A\nDash:  B\nGrab the floating clouds!",
		},
		Dash = {
			Keyboard = "press Q to dash",
			Touch = "tap DASH",
			Gamepad = "press B to dash",
		},
	},
}

-- Order here == order of portals around the lobby (easy -> hardest).
-- Course rules are in STUDS. All gaps are edge-to-edge. Physics-safe by construction:
-- run gaps <= ~0.8 * MaxRunGap (14.3); rises <= 0.7 * JumpHeight (~4.8).
-- Archetypes / Themes are weight tables (higher = more likely).
Config.Difficulties = {
	{
		Id = "Easy",
		DisplayName = "Easy",
		Blurb = "Chill clouds and wide steps. Perfect for new climbers.",
		Color = Color3.fromRGB(96, 190, 140),
		Stars = 1,
		Stages = 4, -- each stage = StepsPerStage steps + 1 checkpoint
		StepsPerStage = { 5, 7 },
		GapMin = 4, GapMax = 7.5,
		RiseMax = 3,
		PlatformMin = 11, PlatformMax = 17,
		HazardChance = 0.10,
		DashGapChance = 0,
		TokensPerStage = 4,
		TimeLimit = 540,
		Archetypes = { Straight = 3, Serpent = 2 },
		Themes = { Stones = 4, Bounce = 3, Moving = 1 },
	},
	{
		Id = "Medium",
		DisplayName = "Medium",
		Blurb = "Moving clouds, spinning bars and your first co-op bridge.",
		Color = Color3.fromRGB(96, 160, 224),
		Stars = 2,
		Stages = 5,
		StepsPerStage = { 6, 8 },
		GapMin = 5.5, GapMax = 9,
		RiseMax = 3.8,
		PlatformMin = 8, PlatformMax = 13,
		HazardChance = 0.30,
		DashGapChance = 0,
		TokensPerStage = 4,
		TimeLimit = 720,
		Archetypes = { Straight = 2, Zigzag = 3, Serpent = 2 },
		Themes = { Stones = 3, Bounce = 2, Moving = 3, Spin = 2, Plates = 2, Cannon = 1 },
	},
	{
		Id = "Hard",
		DisplayName = "Hard",
		Blurb = "Vanishing steps, lightning and swinging beams.",
		Color = Color3.fromRGB(226, 150, 74),
		Stars = 3,
		Stages = 6,
		StepsPerStage = { 6, 8 },
		GapMin = 6.5, GapMax = 10,
		RiseMax = 4.3,
		PlatformMin = 6, PlatformMax = 10,
		HazardChance = 0.50,
		DashGapChance = 0.06,
		DashGapMin = 14, DashGapMax = 17,
		TokensPerStage = 5,
		TimeLimit = 900,
		Archetypes = { Zigzag = 3, Serpent = 2, Spiral = 3 },
		Themes = { Stones = 1, Moving = 2, Spin = 2, Vanish = 3, Lightning = 2, Pendulum = 2, Wind = 2, Plates = 2, Cannon = 2, Beams = 2 },
	},
	{
		Id = "Extreme",
		DisplayName = "Extreme",
		Blurb = "Dash-only gaps, storms and narrow beams. Bring friends.",
		Color = Color3.fromRGB(214, 92, 104),
		Stars = 4,
		Stages = 8,
		StepsPerStage = { 7, 9 },
		GapMin = 7.5, GapMax = 11,
		RiseMax = 4.6,
		PlatformMin = 5, PlatformMax = 8,
		HazardChance = 0.70,
		DashGapChance = 0.15,
		DashGapMin = 15, DashGapMax = 19,
		TokensPerStage = 5,
		TimeLimit = 1200,
		Archetypes = { Zigzag = 2, Serpent = 2, Spiral = 4 },
		Themes = { Stones = 1, Beams = 3, Spin = 2, Vanish = 3, Lightning = 3, Storm = 3, Pendulum = 3, Wind = 3, Plates = 2, Cannon = 2, DashGap = 3, Gauntlet = 2 },
	},
	{
		Id = "Saint",
		DisplayName = "Saint",
		Blurb = "Only the saintly finish. Tiny steps, relentless hazards.",
		Color = Color3.fromRGB(150, 110, 220), -- violet: gold stays reserved for stars and tokens (Theme.World.Trim.Saint mirrors it)
		Stars = 5,
		Stages = 10,
		StepsPerStage = { 7, 10 },
		GapMin = 8, GapMax = 11.5,
		RiseMax = 4.7,
		PlatformMin = 4, PlatformMax = 7,
		HazardChance = 0.85,
		DashGapChance = 0.25,
		DashGapMin = 16, DashGapMax = 20,
		TokensPerStage = 6,
		TimeLimit = 1500,
		Archetypes = { Spiral = 4, Serpent = 2, Zigzag = 2 },
		Themes = { Stones = 1, Beams = 3, Vanish = 3, Lightning = 3, Storm = 3, Pendulum = 3, Wind = 3, Plates = 2, Cannon = 2, DashGap = 4, Gauntlet = 4, Spin = 2 },
	},
}

function Config.GetDifficulty(id)
	for _, d in ipairs(Config.Difficulties) do
		if d.Id == id then
			return d
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Tokens + persistence
----------------------------------------------------------------------
Config.Tokens = {
	DefaultValue = 1,
	GoldenValue = 5,
	RespawnSeconds = nil, -- tokens are one-shot per match
	DataStoreName = "NimbusClimb_v2",
	LegacyDataStoreName = "NimbusClimb_v1", -- read once to migrate v1 saves ({Tokens=n})
	AutosaveSeconds = 90,
	ClientAnimated = true, -- the client controller TokenFx spins/bobs the coins; the server does not animate them
}

-- The save session lock (docs/superpowers/specs/2026-11-10-session-lock-design.md 5): one server owns a player's save at
-- a time (a Lock record inside the save, claimed at load, refreshed by every save, released at leave / BindToClose).
Config.Save = {
	LockSeconds = 360, -- a lock whose At is this old (or older) is stale: a crashed server's lock expires (4 autosave sweeps)
	HeartbeatSeconds = 60, -- a save with nothing to write still refreshes a lock at least this old: every 90 s autosave sweep refreshes an idle lock (review round 1; was 120 = every other sweep)
	ClaimWaitSeconds = 12, -- a load waits this long for a lock another live server holds, then plays provisionally
	ClaimRetrySeconds = 3, -- between two claim attempts while held: attempts at 0, 3, 6, 9, 12 s = 5 UpdateAsync calls at most
}

----------------------------------------------------------------------
-- Pets (collectible winged companions), roulettes and items
----------------------------------------------------------------------
Config.Rarities = {
	{ Id = "Common", Order = 1, Color = Color3.fromRGB(168, 178, 194) },
	{ Id = "Uncommon", Order = 2, Color = Color3.fromRGB(104, 196, 128) },
	{ Id = "Rare", Order = 3, Color = Color3.fromRGB(88, 158, 232) },
	{ Id = "Epic", Order = 4, Color = Color3.fromRGB(176, 108, 232) },
	{ Id = "Legendary", Order = 5, Color = Color3.fromRGB(242, 182, 68) },
	{ Id = "Mythic", Order = 6, Color = Color3.fromRGB(238, 98, 140) },
	{ Id = "Secret", Order = 7, Color = Color3.fromRGB(40, 40, 52) }, -- the gems-only Secret Roulette and Celestial's 2% (lobby-shop 16.1)
}

Config.Pets = {
	MaxEquipped = 3, -- pets flying beside you
	MaxPerStack = 99,
	-- Perks pets can give (fractions, e.g. 0.1 = +10%). Totals are capped so nothing breaks the course physics.
	-- Pets never change run speed or jump power (courses are validated against Config.Physics).
	PerkCaps = { MaxHealth = 0.5, TokenBonus = 1.0, StaminaRegen = 0.6, CheckpointHeal = 1.0 },
	-- (hc-pets1, owner word 68) the room between a player and their pets, in studs, measured from the pet's EDGE (client/
	-- PetSpace.lua; looks only). Body: the player as a circle (the arms reach half a stud past it). Gap: the clear gap at rest.
	-- Min: never less while moving. Both from that circle to the edge the pet has at Wings x its widest beat (1 = a wing tip
	-- never comes nearer than Gap; 0 = the wings at rest: big pets stand 2 to 3 studs nearer, their wing tips reach the player)
	-- Pets: between two pets. FightShift: a fighting pet the player stands on is drawn at most this far off its real spot
	-- (what looks in reach stays in reach)
	Space = { Body = 1.5, Gap = 2.5, Min = 2, Wings = 1, Pets = 0.4, FightShift = 4 },
	-- (hc-pets1, owner word 69) the drawn size of a player's pets inside the Dungeon; looks only: reach, hit areas, damage and
	-- speed are the server's. Use picks the row. Scale: the build scale (elsewhere a follower is 1, a pet in a fight 1.3).
	-- Biggest: no pet is drawn longer than this many studs, so a big evolved pet shrinks more than a small one
	Dungeon = {
		Use = "Medium", -- "Now" | "Little" | "Medium" | "Small"
		Sizes = {
			Little = { Scale = 1.15, Biggest = 6.5 },
			Medium = { Scale = 0.9, Biggest = 5 },
			Small = { Scale = 0.8, Biggest = 3.6 },
		},
		-- a tight place (less than Width studs from wall to wall: the corridors and their doors) has no room for three such pets:
		-- there none is drawn longer than Biggest, they stand Gap (moving: Min) from the player's circle, each where it has the
		-- most room, and with less room smaller still. Eye: no pet comes nearer to my camera than this many studs, it gets smaller
		Tight = { Width = 13, Biggest = 2.8, Gap = 1.6, Min = 1.5, Eye = 4.1 },
	},
}

-- Cost in cloud tokens. Odds are relative weights per rarity (pets inside a rarity are equally likely). A Secret row
-- counts only with AllowSecret = true (PetCatalog drops it otherwise; PetService refuses a Secret pet before the charge).
Config.Roulettes = {
	{
		Id = "Cloud",
		DisplayName = "Cloud Roulette",
		Price = 50,
		Color = Color3.fromRGB(120, 190, 235),
		Odds = { Common = 60, Uncommon = 28, Rare = 10, Epic = 2 },
	},
	{
		Id = "Storm",
		DisplayName = "Storm Roulette",
		Price = 250,
		Color = Color3.fromRGB(128, 120, 214),
		Odds = { Uncommon = 35, Rare = 40, Epic = 20, Legendary = 5 },
	},
	{
		Id = "Sky",
		DisplayName = "Sky Roulette",
		Price = 1000,
		Color = Color3.fromRGB(240, 180, 90),
		Odds = { Rare = 35, Epic = 45, Legendary = 17, Mythic = 3 },
	},
	{
		Id = "Celestial",
		DisplayName = "Celestial Roulette",
		Price = 5000,
		Color = Color3.fromRGB(236, 120, 170),
		-- AllowSecret: a 2% Secret egg, token and gem rolls (lobby-shop 16.1; the pity stays the Secret Roulette's)
		AllowSecret = true,
		Odds = { Epic = 43, Legendary = 40, Mythic = 15, Secret = 2 },
	},
}

-- v3: Pet Index. One group per rarity; completing a group (discovering every pet in it) unlocks its reward once.
Config.Index = {
	Rewards = {
		Common = { Tokens = 50 },
		Uncommon = { Tokens = 120 },
		Rare = { Tokens = 300 },
		Epic = { Tokens = 800 },
		Legendary = { Tokens = 2000 },
		Mythic = { Tokens = 5000 },
		Secret = { Tokens = 10000 },
	},
}

-- lobby-shop (spec 5.1): every roulette spin hatches an egg. An egg IS a rarity: the egg of the rarity the roll gave
-- (no egg item, no egg inventory, nothing saved). Order = Config.Rarities by Order; Names = the egg's name on the stage
-- and the cards (UI/EggArt draws it).
Config.Eggs = {
	Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" },
	Names = {
		Common = "Cloud Puff Egg",
		Uncommon = "Breeze Egg",
		Rare = "Raindrop Egg",
		Epic = "Thunder Egg",
		Legendary = "Sunburst Egg",
		Mythic = "Aurora Egg",
		Secret = "Starry Night Egg",
	},
	-- (lobby-shop Task 26, spec 16.5 "Chat colour") the rarity word's colour in the Legendary-and-up chat line where
	-- Config.Rarities' colour reads badly on Roblox's dark chat: Secret's near-black becomes the Starry Night star violet
	-- (#B496FF). The chat line only: Config.Rarities stays.
	ChatColors = {
		Secret = Color3.fromRGB(180, 150, 255),
	},
	-- (lobby-shop review round 1, the payback rule) a full-stack pull of a token roulette pays its rarity's
	-- Config.Index.Rewards Tokens, at most floor(that roulette's token Price x SubstituteShare): a spin never pays back its
	-- price (PetService.SubstituteTokens; under 1, else 0.5)
	SubstituteShare = 0.5,
}

-- v3: new-player tutorial guided by Nimbus, the Cloudy Dragon (steps live in shared/TutorialSteps.lua).
Config.Tutorial = {
	GiftTokens = 50, -- granted once at the "spin your first roulette" step so a new player can afford it
	FinishReward = { Tokens = 100 },
	-- lobby-shop 16.13 (the owner's answer, 2026-11-08): an account PolicyService restricts from paid random items cannot
	-- spin, so the "Your First Pet" step gives it this ONE fixed Common pet of the Cloud Roulette instead, once per save
	-- (TutorialService; everyone else spins as before)
	RestrictedStarterPet = "pebble_pup",
}

-- Pet battles (most duel tunables are BattleService locals; this table holds the ones the owner sets).
Config.Battle = {
	-- lobby-shop 16.13 (the owner's answer, 2026-11-08): a duel won over a player who held fewer Trophies at the start than
	-- a loss takes (below |BattleCatalog.Trophies.Loss| = 10, 0 included; the review fix) pays floor(this x the normal win)
	-- Trophies, at least 1 (BattleService.ZeroTrophyPrize / LowTrophyOpponent); tokens and XP stay in full
	ZeroTrophyShare = 0.25,
	-- (battle-feel, 2026-11-10: docs/superpowers/specs/2026-11-10-battle-feel-design.md "The knob"; the owner can change any
	-- of these) how battles look and feel. Melee: the dash in + bite + hop back, the 8-stud standoff, the flurry under a
	-- 0.75 s attack gap. Aim: shots / beams / specials at the target's body centre ("Pivot" = the old pivot aim; rings stay
	-- on the real floor either way, FloorRay = one raycast per effect). Special: the "Weighty" x1.4 beats and the real
	-- server cast time per kind. The server reads Melee.Standoff, the strike window (Melee.In / Bite / Hold / Back /
	-- FlurryBelow / Out) and Special.RealCast / Cast / Carry (BattleCatalog.Damage).
	-- Off switches: Melee.Dash = false, Melee.Standoff = 0, Aim.Mode = "Pivot", Special.Weighty = false, Special.RealCast = false.
	-- (feel-balance, 2026-11-10, the owner's pick "Balance pass") Melee.Standoff = 8 and Special.RealCast = true ship ON:
	-- plan docs/superpowers/plans/2026-11-10-feel-balance.md. At 8 a melee pet rests 8 studs farther out and dashes in per
	-- attack; the server counts it at its BITE POINT while it strikes (Melee.Out = the share of the run in and of the hop back
	-- that counts as in), so a pet drawn inside a boss's slam is hit and one hopping back is not, and a melee pet's ELEMENT
	-- grows from its bite point. The real cast lands a special's effects at its cast end (a dash in the charge dodges it);
	-- Special.Carry keeps what the full meter would have gained during the charge for after the fire (no double tax).
	-- The raid refit that goes with 8 / true (BattleCatalog; each number's reading in BUILD_STATE.md 2026-11-11):
	-- BossRules.MinionDamage 0.06, RaidTiers Mid HpSeconds 95, HpTier storm_titan Mid 0.95, frost_wyrm Max 0.73,
	-- shadow_hydra Max 1.22. Change Standoff or RealCast -> re-run SIM_BATTLE=full and read the raid cells at 48 seeds.
	-- (feel-balance review, 2026-11-11) RaidTiers SoloHit Starter 1.33 / Mid 1.05 / High 0.96 (solos back to about 4-5%) and
	-- Damage.ModeDamage = { Duel = 1.1 } (the dodgeable cast had pushed mirror duels onto the 120 s clock).
	-- (review fix, battle-feel) MinGap 3 -> 1.5: the short dash + hop back plays against every boss whose box leaves room.
	-- (hc-melee-fix) MinGap is no longer read: with less room the pet bites on the spot, never the old leap (AttackFx.Dash)
	-- (hc-melee-swoop) nor is Hop: the pet flies its bite (PetPoses, owner decision 79)
	Feel = {
		Melee = { Dash = true, Standoff = 8, In = 0.30, Bite = 0.08, Hold = 0.12, Back = 0.40, Hop = 0.5, Lunge = 0.6,
			FlurryBelow = 0.75, MinGap = 1.5, Streak = true, StreakMax = 4, Out = 0.5 },
		Aim = { Mode = "Centre", FloorRay = true },
		Special = { Weighty = true, Tempo = 1.4, ChargeMax = 1.1, Speed = 0.7, TravelMax = 0.7, Impact = 0.25, HitStop = 0.08,
			Afterglow = 1.5, Callout = 1.6, TravelHold = 0.3,
			RealCast = true, Carry = true, Cast = { Blast = 0.9, Beam = 0.8, Storm = 0.95, Freeze = 0.7, Pounce = 0.6, Heal = 0.55, Shield = 0.5, Rally = 0.55, Haste = 0.5 } },
	},
}

-- v3: pet roles and battle/economy stats (values live per pet in PetCatalog; phases 2 and 3 use them).
Config.PetStats = {
	Roles = { "Economy", "Combat" },
	-- Multiplier applied to a pet's base stats by rarity.
	RarityScale = { Common = 1, Uncommon = 1.5, Rare = 2.3, Epic = 3.5, Legendary = 5.5, Mythic = 8.5, Secret = 13 },
}

-- v3: pet elements (ARCHITECTURE_V3.md section 11). Every pet has one Element (fused hybrids can have two).
-- The wheel: each element is strong against the next one and weak against the previous one:
--   Water > Flame > Frost > Nature > Earth > Storm > Water
-- and Celestial and Shadow are each strong against the other. Anything else is neutral.
Config.Elements = {
	Order = { "Water", "Flame", "Frost", "Nature", "Earth", "Storm", "Celestial", "Shadow" },
	-- (kit-b U8) Icon = the element's PixelIcon (the battle HUD's set, U7b): the element chips of the Pets window and the Index
	Info = {
		Water = { Color = Color3.fromRGB(64, 148, 236), Blurb = "Douses Flame", Icon = "drop" },
		Flame = { Color = Color3.fromRGB(240, 108, 56), Blurb = "Melts Frost", Icon = "flame" },
		Frost = { Color = Color3.fromRGB(150, 222, 248), Blurb = "Freezes Nature", Icon = "flake" },
		Nature = { Color = Color3.fromRGB(104, 190, 86), Blurb = "Roots crack Earth", Icon = "leaf" },
		Earth = { Color = Color3.fromRGB(178, 128, 80), Blurb = "Grounds Storm", Icon = "mountain" },
		Storm = { Color = Color3.fromRGB(110, 128, 255), Blurb = "Electrifies Water", Icon = "bolt" },
		Celestial = { Color = Color3.fromRGB(255, 212, 104), Blurb = "Shines through Shadow", Icon = "sparkle" },
		Shadow = { Color = Color3.fromRGB(128, 72, 178), Blurb = "Swallows Celestial light", Icon = "moon" },
	},
	-- Strong[attacker] = the defender elements it deals extra damage to.
	Strong = {
		Water = { "Flame" },
		Flame = { "Frost" },
		Frost = { "Nature" },
		Nature = { "Earth" },
		Earth = { "Storm" },
		Storm = { "Water" },
		Celestial = { "Shadow" },
		Shadow = { "Celestial" },
	},
	StrongMultiplier = 1.5, -- attacker strong against the defender
	WeakMultiplier = 0.75, -- the defender's element is strong against the attacker
}

-- Phase 2: Gems (premium currency bought with Robux). The owner creates Developer Products on the Creator Hub and
-- pastes their ids here; id 0 means "not created yet" and the product is hidden.
Config.Gems = {
	-- lobby-shop 16.1 (the owner's prices): Robux = the suggested Creator Hub price (for the owner and the sims; never
	-- shown in the game)
	Products = {
		{ Id = 0, Gems = 200, Name = "Pouch of Gems", Robux = 49 },
		{ Id = 0, Gems = 670, Name = "Bag of Gems", Robux = 149 },
		{ Id = 0, Gems = 1950, Name = "Chest of Gems", Robux = 399 },
		{ Id = 0, Gems = 5300, Name = "Vault of Gems", Robux = 999 },
	},
	-- Gem prices for the token roulettes (a premium way to roll); the Secret Roulette is gems only.
	RouletteGemPrices = { Cloud = 20, Storm = 40, Sky = 60, Celestial = 180 },
	SecretRoulette = {
		Id = "Secret",
		DisplayName = "Secret Roulette",
		GemPrice = 500,
		Color = Color3.fromRGB(70, 90, 200),
		AllowSecret = true,
		Odds = { Mythic = 60, Secret = 40 },
		-- lobby shop (spec 5.2, the Secret pity): the PityAt-th spin in a row without a Secret gives a Secret (the count
		-- lives in the save, Pity.Secret; PetService forces that spin's rarity, the strip still shows the odds above)
		PityAt = 7,
		-- shop-area (spec 16.17.3): the Secret roll happens at the Storm Altar only (Config.AtAltar). Studs, horizontal, from
		-- the island's site (the deck r 23, the landing ~17-21, the bridge's first 13 studs); the server's slack for a player
		-- walking off while the reply travels; studs of height either way
		AltarRange = 36,
		AltarRangeSlack = 10,
		AltarBand = 24,
	},
	-- (SettleSeconds is gone since the session lock, 2026-11-10: gem-priced actions wait for DataService.GemsSettled, which
	-- is the lock's flag OwnsSave; there is no timed hold any more, Config.Save holds the lock's numbers)
}

-- The Robux Store (docs/superpowers/specs/2026-11-04-shop-retention-design.md 5.1; store W0): every Robux item of the
-- full-size Store window (packs, passes, potions, Tokens). The gem packs stay Config.Gems.Products (StoreCatalog.List
-- appends them). Id 0 = not created on the Creator Hub yet: hidden outside the Studio preview and never sold; the owner
-- creates each product / pass there and pastes its id. Robux = the suggested Creator Hub price (for the owner and the
-- sims; never shown in the game).
Config.Store = {
	-- THE STORE SWITCH (release step 1). false = the Robux Store quick-wins added is OFF: the Packs / Passes / Boosts
	-- tabs, the token packs, the gem XP Potion, every PREVIEW badge and every purchase prompt of those are hidden on the
	-- client and refused on the server. What the live game already had keeps working: the Eggs tab, gem spins, and a gem
	-- pack whose Config.Gems.Products Id is > 0. Paid receipts and owned passes are ALWAYS honoured, on or off.
	-- Turn the Store on by changing this ONE line to true (StoreCatalog.Enabled reads it; only an explicit true is on).
	Enabled = false,
	PriceRetrySeconds = 10, -- the client reads GetProductInfo once per session in the background; one retry this long after a failure
	TrustLedgerAfter = 0, -- seconds of UserOwnsGamePassAsync failures after which a session trusts the saved Store.Passes; 0 = never
	Potion = {
		CapSeconds = 7 * 86400, -- an XP potion bank past this only dims the card (a paid receipt is never refused: it still extends)
		WarnSeconds = 300, -- the boost chip warns this close to the potion's end
	},
	-- lobby-shop 16.3: the Shop window's rail, in order (the Currency tab folded into Gems; Eggs is the old Roulettes tab)
	Tabs = { "Eggs", "Gems", "Packs", "Passes", "Boosts" },
	-- what each perk name does (Multipliers reads these; a pass or a Once pack lists the names it grants)
	Perks = {
		CashX2 = { Cash = 2 }, -- x2 Cash at the scoop, the Ring and the Dungeon (bank, piles and berries stay base)
		XpX2 = { PetXp = 2 }, -- x2 Pet XP forever; a potion gives the same x2 and the two never stack (max, not product)
		ProXp = { PetXpPvE = 1.5 }, -- x1.5 Pet XP in Dungeons and raids only (the Pro Pack): never duels, the Ring or feeding
		Vip = { DailyMult = 2 }, -- x2 on the Cash / Tokens streak cells of the daily gifts (never Gems, the pet or the play tiers)
	},
	-- { Key, Kind = "Product" | "Pass", Tab, Id, Robux, Name, Grants } plus Once (one per account), Hero (the tab's big
	-- card), Enabled = false (kept for the data, never listed or sold: 13b.1) and Line (a card's extra sentence).
	-- Grants, exactly: Pets = { [petId] = { Count, Level } }, Cash, Tokens, Boost = { XpPotion = seconds }, Perks = { name... }
	Items = {
		{ Key = "Starter", Kind = "Product", Tab = "Packs", Id = 0, Robux = 99, Name = "Starter Pack", Once = true, Hero = true,
			Grants = { Pets = { storm_tabby = { Count = 1, Level = 5 } }, Cash = 1000, Boost = { XpPotion = 3600 } } },
		{ Key = "Pro", Kind = "Product", Tab = "Packs", Id = 0, Robux = 799, Name = "Pro Pack", Once = true,
			Grants = { Pets = { crown_phoenix = { Count = 1, Level = 10 } }, Tokens = 5000, Perks = { "ProXp" } } },
		{ Key = "VIP", Kind = "Pass", Tab = "Passes", Id = 0, Robux = 399, Name = "VIP", Hero = true, Grants = { Perks = { "Vip" } } },
		{ Key = "Cash2x", Kind = "Pass", Tab = "Passes", Id = 0, Robux = 399, Name = "x2 Cash", Grants = { Perks = { "CashX2" } } },
		{ Key = "PetXp2x", Kind = "Pass", Tab = "Passes", Id = 0, Robux = 450, Name = "x2 Pet XP", Grants = { Perks = { "XpX2" } } },
		{ Key = "XpPotion1", Kind = "Product", Tab = "Boosts", Id = 0, Robux = 49, Name = "XP Potion (1 h)", Grants = { Boost = { XpPotion = 3600 } } },
		{ Key = "XpPotion3", Kind = "Product", Tab = "Boosts", Id = 0, Robux = 99, Name = "XP Potion (3 h)", Grants = { Boost = { XpPotion = 10800 } } },
		-- lobby-shop 16.1: a Product that grants Tokens (these three and the Pro Pack) is prompted only for an account whose
		-- GemService.PolicyState is "Allowed" (a token spin can give a Secret); a paid receipt is always granted
		{ Key = "Tokens1", Kind = "Product", Tab = "Gems", Id = 0, Robux = 49, Name = "1,500 Cloud Tokens", Grants = { Tokens = 1500 } },
		{ Key = "Tokens2", Kind = "Product", Tab = "Gems", Id = 0, Robux = 149, Name = "7,500 Cloud Tokens", Grants = { Tokens = 7500 } },
		{ Key = "Tokens3", Kind = "Product", Tab = "Gems", Id = 0, Robux = 399, Name = "30,000 Cloud Tokens", Grants = { Tokens = 30000 } },
		-- Cash packs: NOT on sale (13b.1: a kid who Prestiges five minutes after buying loses it). Kept with Enabled = false so
		-- the data is ready if the owner turns them on (Q5). Amounts = 20 min / 1 h / 3 h of the median minute-60 income of
		-- tools/sim_tycoon.py --quiet (146 Cash/s on 2026-11-04), rounded to two figures.
		{ Key = "Cash1", Kind = "Product", Tab = "Gems", Id = 0, Robux = 49, Name = "Cash (20 min)", Enabled = false,
			Grants = { Cash = 180000 }, Line = "Cash resets when you Prestige, so spend it!" },
		{ Key = "Cash2", Kind = "Product", Tab = "Gems", Id = 0, Robux = 149, Name = "Cash (1 h)", Enabled = false,
			Grants = { Cash = 530000 }, Line = "Cash resets when you Prestige, so spend it!" },
		{ Key = "Cash3", Kind = "Product", Tab = "Gems", Id = 0, Robux = 399, Name = "Cash (3 h)", Enabled = false,
			Grants = { Cash = 1600000 }, Line = "Cash resets when you Prestige, so spend it!" },
	},
	-- lobby shop (docs/superpowers/specs/2026-11-07-lobby-shop-design.md 5.3 / 5.8): items bought with gems, not Robux, through
	-- StoreRequest("GemBuy", key) -> StoreService.BuyWithGems. { Key, Gems, Name, Grants = { Boost = { XpPotion = seconds } } }:
	-- a gem item sells potion time only (StoreCatalog.Validate), refused while the x2 Pet XP pass is Owned or Checking and
	-- past Potion.CapSeconds; restricted accounts may buy it (it is not random)
	GemItems = {
		{ Key = "XpPotionGems", Gems = 100, Name = "XP Potion (30 min)", Grants = { Boost = { XpPotion = 1800 } } },
	},
}

-- Daily gifts (spec 5.2 / 13b): the 7-day streak and the per-day play-time gifts behind the one Gifts button. Every
-- number is a starting proposal the balance gate (spec 10) may move; the rules never move. Cash cells are minutes of
-- the player's income with a floor: the server resolves the amount (at state time and again at the claim) and the
-- client shows the number, never "minutes of income" (13b.3).
Config.Daily = {
	ReadySeconds = 20 * 3600, -- the next streak gift is ready this long after the last claim (the server clock)
	KeepSeconds = 48 * 3600, -- claimed within this of the last claim the streak is kept; later it steps back a day per missed day
	PipDelaySeconds = 20, -- the Gifts button's pip waits this long after the join (nothing is announced on join)
	FutureClockSlack = 300, -- a stored LastClaimAt further in the future than this is a wrong clock: counted as the now of its first sight on this server's clock (noted in Daily.ClampFrom / ClampAt / ClampJob, reused only on that server; LastClaimAt never written), refused once
	UnlockSeconds = 600, -- a streak claim needs this many counted play seconds of the current play-day (0 = off: no lock, no hold)
	-- the seven cells: cell ((Streak - 1) % 7) + 1 of the new Streak; re-earned, never re-paid (Paid = the highest Streak paid)
	Days = {
		{ Cash = { Minutes = 2, Min = 400 } },
		{ Tokens = 50 },
		{ Gems = 10 },
		{ Cash = { Minutes = 5, Min = 1000 } },
		{ Tokens = 250 },
		{ Gems = 25 },
		{ Pet = "week_wisp", Else = { Gems = 40 } }, -- every kept week a Week Wisp; Else only when its stack is full (13b.2)
	},
	-- play time per day on the same rolling clock (PlayStart); unclaimed tiers are lost with the play-day (Q17)
	Play = {
		DaySeconds = 20 * 3600, -- a new play-day on the first tick this long after PlayStart
		TickSeconds = 10, -- the play clock's tick
		ActiveWindow = 180, -- a tick counts when the root moved MoveStuds since the last sample OR an ActiveRemotes remote fired within this
		MoveStuds = 2,
		MaxDaySeconds = 36000, -- at most 10 h count per play-day
		ActiveRemotes = { "HomeAction", "PetCare", "BattleRequest", "BattleCommand", "DungeonRequest", "BuyRoulette", "Dash" },
		-- Min = play minutes of the day; Berries = "Basket" fills the Berry Basket to TycoonCatalog.BasketCap
		Tiers = {
			{ Min = 10, Cash = { Minutes = 1, Min = 200 } },
			{ Min = 20, Tokens = 40 },
			{ Min = 30, Cash = { Minutes = 3, Min = 600 } },
			{ Min = 60, Gems = 10 },
			{ Min = 90, Tokens = 150 },
			{ Min = 120, Berries = "Basket" },
			{ Min = 180, Gems = 25 },
		},
	},
}

-- The Sky Trove (spec 5.3 / 13b.5): the lobby chest in the old Item Shop stall's place that pays once per account for a
-- verified group join (Player:IsInGroupAsync once per server visit, only after the client's PromptJoinAsync said Joined).
Config.Trove = {
	GroupId = 0, -- the owner's Roblox group id; 0 = "Coming soon", no JOIN button, no FREE GIFT board (the Studio preview renders the row as PREVIEW)
	PromptRange = 10, -- studs: the chest's ProximityPrompt ("Sky Trove" / "Open")
	Slack = 6, -- studs past PromptRange the server still accepts an Open (16 in all)
	Cooldown = 5, -- seconds between two Opens / Joined of one player
	-- the panel's two rows (13b.5): Group (JOIN / DONE and its reward) and the Like line; the footer points at the game page
	Asks = {
		{ Id = "Group", Reward = { Cash = 2000, Tokens = 200 } },
		{ Id = "Like" },
	},
}

-- The global leaderboard (lobby shop, spec 5.10 with section 15: the third page is Ring best, no Climb wins page):
-- LeaderboardService keeps one OrderedDataStore per page (Stores) and sends LeaderboardState; the lobby board shows Top
-- rows per page and turns a page every TurnSeconds. Writes: SeedDelay s after a load (a value above 0), then a sweep every
-- SweepSeconds writes a changed value at most once per WriteEvery per stat, a leave writes what changed; never below the
-- request budget's BudgetFloor.Write, never in Studio unless WriteInStudio. Reads: GetSortedAsync(false, ReadSize) every
-- RefreshSeconds per stat, a failure retries after RetrySeconds (the last repeats). Before the first good pages, with no
-- store, or after failures before them: this server's live values, rebuilt every FallbackRefresh s. PollSeconds: the
-- own-value poll. Values are whole numbers 0 .. MaxValue.
Config.Leaderboard = {
	Stores = { Trophies = "NimbusClimb_LB_Trophies_v1", Pets = "NimbusClimb_LB_Pets_v1", Ring = "NimbusClimb_LB_Ring_v1" },
	Pages = { "Trophies", "Pets", "Ring" },
	Labels = { Trophies = "Trophies", Pets = "Pets found", Ring = "Ring best" },
	Titles = { Trophies = "TOP TROPHIES", Pets = "TOP PETS FOUND", Ring = "TOP RING ROUND" },
	Top = 10,
	ReadSize = 100,
	RefreshSeconds = 240,
	WriteEvery = 120,
	SweepSeconds = 60,
	SeedDelay = 30,
	RetrySeconds = { 30, 60, 120, 240 },
	BudgetFloor = { Write = 20, Read = 2 },
	TurnSeconds = 15,
	FallbackRefresh = 30,
	PollSeconds = 5,
	MaxValue = 1e12,
	WriteInStudio = false,
	-- Titles (spec 16.6): the global rank in Stat (index in the good top-ReadSize page; Gold <= ReadSize) gives Top10 up to
	-- Rainbow and Top100 up to Gold; the game's owner (DevService.IsOwner) gets Creator, which wins over a rank. Column = the
	-- leaderstats StringValue PlayerService makes after Tokens; ColumnText its plain text per kind ("" for none); Tag = the
	-- text of the tag above the head.
	RankTitles = {
		Stat = "Trophies",
		Rainbow = 10,
		Gold = 100,
		Column = "Rank",
		ColumnText = { Creator = "Creator", Top10 = "Top 10", Top100 = "Top 100" },
		Tag = { Creator = "CREATOR", Top10 = "TOP 10", Top100 = "TOP 100" },
	},
}

-- Developer tools (owner only). The game's owner (and the extra UserIds in Admins, and everyone while testing in
-- Roblox Studio) gets a small DEV button and chat commands: /allpets, /tokens <n>, /cash <n>, /gems <n>, /reset, /tutorial, /skiptutorial,
-- /devhelp. Nobody else can use them: the server checks every request.
Config.Dev = {
	Enabled = true, -- master switch for the developer tools
	AllowInStudio = true, -- everyone counts as a developer while playing in Roblox Studio
	Admins = {}, -- extra Roblox UserIds allowed in the live game (the game's owner is always allowed)
	StudioAutoGrant = false, -- true: in Studio, start every test with every pet and GrantTokens tokens
	GrantTokens = 1000000, -- tokens added by the "+ tokens" button and by StudioAutoGrant
	GrantCash = 1000000, -- Phase 2: Cash added by the "+ Cash" button (/cash n)
	GrantGems = 1000, -- Phase 2: Gems added by the "+ Gems" button (/gems n)
	GrantBerries = 5000, -- Phase 5: Berries added by the "+ Berries" button (/berries n)
	MaxTokensPerCommand = 100000000,
}

-- v3: 2D artwork the player uploaded to Roblox. Used for Stormfang's Pet Index banner and the Storm Altar poster.
-- The source files live in branding/ (stormfang-art.png has a transparent background). These must be IMAGE ids:
-- an upload's Decal id (here 129423539279679) fails in an ImageLabel ("Asset type does not match"); the Image id is
-- the Decal's Texture (InsertService:LoadAsset(decalId) in Studio).
Config.Art = {
	StormfangImage = "rbxassetid://101827417487186",
}
-- (Pitch 2 items 9 B / 10 A; P2 icons look fin1, tools/check.mjs asset-id) an owner-uploaded sheet's image
-- (Config.IconSheet.Id, Config.MachineSheet.Id: a whole number above 0) as its asset URL. Asset URLs are made only here
-- in Config.Art, on the allowed art's own scheme (no second asset literal anywhere); nil for 0 or junk (nothing uploaded
-- yet: the callers keep their fallback drawing)
function Config.Art.Image(id)
	id = tonumber(id)
	if not (id and id > 0 and id == math.floor(id)) then
		return nil
	end
	return Config.Art.StormfangImage:match("^%a+://") .. string.format("%d", id)
end

-- (keys look r4, tools/check.mjs asset-id: BattleController built this URI itself) the image of a shared/TextureIds number
-- for a file outside check.mjs's TextureIds joiners (the battle top card's boss head, Pitch 2 item 06 A): the prefix joined
-- to the id's whole digits only (a 15-digit id never prints as 1.05e+14), never a literal id; nil for no id or id <= 0
function Config.Art.TextureImage(id)
	id = tonumber(id)
	if not id or id <= 0 then
		return nil
	end
	local digits = string.format("%d", id)
	return "rbxassetid://" .. digits
end

----------------------------------------------------------------------
-- Phase 5 (ARCHITECTURE_V3.md "Phase 5 build contract" 6.4-6.5, 7): sky, audio, icons, loading screen, main menu
----------------------------------------------------------------------
-- The painted sky: six Image ids (NOT Decal ids) from branding/sky/*.png, uploaded by the owner through Studio's Asset
-- Manager -> Bulk Import, then pasted here as "rbxassetid://<id>" (Bk Dn Ft Lf Rt Up by file name; left and right swapped =
-- swap the Lf and Rt ids). While any of the six is empty LightingService shows its built-in fallback sky (a pink-lavender
-- haze, a tinted cloud layer and 3000 stars). README "Phase 5: owner checklist", step 2.
-- The living sky (docs/superpowers/specs/2026-10-30-living-sky-cycle-design.md): one server-synced 20 minute loop
-- Dawn 2 -> Day 6 -> Sunset 9 -> Night 3 min, each phase blending into the next over its last Blend seconds, plus a
-- server-wide raid sky while a raid boss is up. shared/SkyCycle turns the server time into a phase and a preset; the
-- client re-applies it every Refresh s with a Tween s tween (LightingStack base). Faces stays LightingService's boot sky
-- (empty = the painted theme of the loop's first phase, else the Day's; kit-b S2).
-- Each skybox swap hides behind the haze bridge (Transitions, Bridge).
--   Themes / RaidThemes  the painted skybox (blender/sky/sky_themes.py theme id) per phase / per raid boss id; the faces
--                        are TextureIds "sky_<theme>_<Face>" (shared/SkyFaces); a theme without all six = the boot sky
--   Looks[phase | boss]  the world light per LightingStack group + Clock = { from, to } (the ClockTime walked through
--                        the phase, unwrapped: to may pass 24, the Night's 31 = 7 h next morning; on toward the next
--                        phase's from across the blend; a raid look's is fixed). The copper / indigo comes from the world light (ColorShift,
--                        Ambient, Atmosphere, clouds); TintColor stays within Floor.TintMax of white (Amber Burn shows
--                        11 of 20 minutes, the HUD and rarity colours keep their true colours)
--   Floor                the readability floor in every phase and raid (night is indigo, never black)
--   AirV2 / CloudsV2     (kit-b S4, staged) the painted skies' air colours per phase / the thin Terrain clouds, used by
--                        shared/SkyCycle in place of the looks' only while Config.Preview.SkyAir / ThinClouds is true
--                        (SkyAir changes only Atmosphere Color on screen under the painted skies: Glare is 0 there)
local skyRgb = Color3.fromRGB
Config.Sky = {
	Faces = { Bk = "", Dn = "", Ft = "", Lf = "", Rt = "", Up = "" },
	Cycle = {
		Order = { "Dawn", "Day", "Sunset", "Night" },
		Seconds = { Dawn = 120, Day = 360, Sunset = 540, Night = 180 }, -- a 1200 s (20 min) loop
		Blend = 75, -- seconds at the end of each phase that blend into the next
		-- (P2 F11 C, the quick sunset) hours the clock walks on into a phase change's clock gap (the Sunset's 17 h ->
		-- the Night's 18.9 h, the only gap): from the phase's own walk it reaches 17 + 0.2 = 17.2 h at the step, and from
		-- the step it is the next phase's start, so the engine sun never sits on the horizon on screen. The step is
		-- (Refresh + Tween) / 2 = 2 s before the bridge peak (P2 F11 C look review: stepping AT the peak let the client's
		-- 2 s tween run up to 4 s after it, k 0.81), so on screen it lies in the peak +- 2 s behind the cloud curtain.
		-- Against the mock-up (fade_frames.quick_sunset 17.0 -> 17.2 h, then 18.9): the build matches at the step
		-- (17.2 h) and from it on; at the blend's start it is the Sunset's own walk, 16.86 h (Sunset.Clock { 16, 17 }
		-- over its 540 s; the mock-up's 17.00 rounds that walk, as its "today" row does). nil = the old even walk across
		-- the whole blend. Used only where the phase change has a haze bridge (the skybox changes)
		GapWalk = 0.2,
		Refresh = 2, -- the client re-applies the sky every Refresh s ...
		Tween = 2, -- ... with a tween this long (no per-frame work); Transitions.Raid.Step while a raid sky blends
	},
	-- the haze bridge (kit-b S1, sky audit F1-F3): Roblox cannot blend two skyboxes, so around each skybox swap the air and
	-- the cloud deck thicken toward a bridge colour, the faces, StarCount and a raid's fixed clock switch at the peak
	-- (shared/SkyCycle.Bridge: k = 1 at blend 0.5, 0 outside |blend - 0.5| < BridgeHalf) and the air clears again.
	-- Density / Haze / Cover = the peak the bridge lifts each toward (never lowers one already thicker); Glare goes to 0.
	-- CloudDensity = the Clouds Density peak, used only while Config.Preview.ThinClouds is on (S4 review: the thin deck
	-- rests at 0.3, and Atmosphere Density does not veil the skybox itself; the looks' own decks sit near these).
	-- Tune in Studio: the faces about 85% hidden at the peak, the next obby platform (60 studs) still clearly visible.
	-- P2 F11 C (the owner: "the fade switching day time is making the world look like there's a heavy mist, it looks bad";
	-- pick C "Clear air + a quick sunset behind the clouds"): the air stays clear (Cycle Density 0.65 -> 0.36, Haze
	-- 3.4 -> 1.6; Raid 0.7 -> 0.42, 4.0 -> 2.2) and the cloud deck is the curtain (Cover 0.95, CloudDensity 0.75); the
	-- tint is the light's and the sky's (the Bridge colours below lifted from brown to a light twilight). NOTE: with
	-- Config.Preview.ThinClouds off (the default) CloudDensity does nothing (see above): the curtain is Cover 0.95 over
	-- the looks' own deck Density, about 0.5 at the Sunset -> Night peak (Sunset 0.65 / Night 0.35). OWED in Studio: that
	-- deck hides the skybox swap (if not, the lever is letting the cycle bridge lift Clouds Density with the switch off)
	--   Cycle   a phase change. BridgeHalf 0.284 of the smoothstep Blend = the middle 30 s of the 75 s window
	--   Raid    a raid sky in (In s from SkyEventAt; raid to raid too) and out (Out s); the client refreshes every Step s
	--           with Step s tweens while one blends (else Cycle.Refresh / Tween); the bridge colour = the raid look's
	--           Atmosphere Decay
	--   Zone    (kit-b S3, sky audit F9) a zone mood pushed over the world (DungeonController's "Dungeon" light, Sine through
	--           LightingStack): In s to dim at the run's start, Late s for a tier mood read late (the pocket streamed in
	--           after the start: a slow re-tint, not a 1 s shift mid-play), Out s back at the end (0 s while the screen is
	--           black under a fade)
	--   Screen  (S3, F10) screen-space effects: Out = SkyTransition.BlurOut's default fade (Quad In), Lift = the dungeon's
	--           black fade frame tweened out when End arrives under it
	--   Preload (S2 review) RaidDelay = seconds after PLAY before the four raid skies preload, one at a time (the lobby's
	--           own assets load first)
	Transitions = {
		Cycle = { BridgeHalf = 0.284, Density = 0.36, Haze = 1.6, Cover = 0.95, CloudDensity = 0.75 },
		Raid = { In = 8, Out = 6, Step = 0.5, BridgeHalf = 0.3, Density = 0.42, Haze = 2.2, Cover = 0.95, CloudDensity = 0.7 },
		Zone = { In = 1.5, Late = 2.5, Out = 2 },
		Screen = { Out = 0.35, Lift = 0.3 },
		Preload = { RaidDelay = 4 },
	},
	-- the cycle's bridge colour per skybox pair (Themes[phase] .. ">" .. Themes[next]): Color = the average of the two
	-- painted skies' horizon band (the 15% above the horizon of Ft / Bk / Lf / Rt, .superpowers/sky-final), Decay = the
	-- average of their lower band. A pair with no entry keeps the looks' own lerp. P2 F11 C lifted both pairs to a light
	-- twilight (dusk <> night was the brown 122,90,69 / 117,94,90 of the owner's red-brown "mist"; day <> dusk was
	-- 199,167,149 / 212,198,189), so the air keeps near the two looks' own mix and the light and the sky carry the colour
	Bridge = {
		["dusk_amber>day_vivid"] = { Color = skyRgb(206, 190, 186), Decay = skyRgb(220, 210, 206) },
		["day_vivid>dusk_amber"] = { Color = skyRgb(206, 190, 186), Decay = skyRgb(220, 210, 206) },
		["dusk_amber>night_aurora"] = { Color = skyRgb(132, 126, 160), Decay = skyRgb(138, 128, 164) },
		["night_aurora>dusk_amber"] = { Color = skyRgb(132, 126, 160), Decay = skyRgb(138, 128, 164) },
	},
	-- (kit-b S4, sky audit F6, PICK: read only with Config.Preview.SkyAir) each phase's air taken from its painted sky, so
	-- the haze band and the far islands carry the sky's own hue (the looks' air was tuned for the old pink sky: violet
	-- under the teal night, pink under the orange dawn). Color = the average horizon band (the 15% above the horizon of
	-- Ft / Bk / Lf / Rt, the band Bridge uses), Decay = the same band on the sun side (Ft: every theme's sun, moon and
	-- feature face Ft). From blender/textures/sky/<theme>; Dawn and Sunset share Amber Burn. Raid looks keep their own.
	-- Under the painted skies only Color shows: Atmosphere Decay is the hue away from the sun and needs Glare above 0,
	-- and SkyCycle.Preset sets Glare 0 whenever a theme's faces resolve. The Decay values (the sun side Ft) would sit in
	-- the away-from-sun slot if Glare ever came back (a theme with no faces); a sun-side gradient (Ft in Color, Bk in
	-- Decay, a small Glare) is a separate pick. Judge only Color in the A/B
	AirV2 = {
		Dawn = { Color = skyRgb(220, 109, 45), Decay = skyRgb(237, 133, 64) },
		Day = { Color = skyRgb(177, 225, 252), Decay = skyRgb(178, 226, 253) },
		Sunset = { Color = skyRgb(220, 109, 45), Decay = skyRgb(237, 133, 64) },
		Night = { Color = skyRgb(23, 70, 92), Decay = skyRgb(23, 69, 91) },
	},
	-- (S4, world clouds 6, PICK: read only with Config.Preview.ThinClouds) the engine's Terrain clouds thinned to a haze in
	-- every look (phases and raids): Cover and Density at rest never above these, so the painted sky and the voxel cumulus
	-- carry the clouds. The bridge still lifts Cover and Density to Transitions' peaks (Cover, CloudDensity) around a
	-- skybox swap
	CloudsV2 = { Cover = 0.25, Density = 0.3 },
	Speed = { Default = 1, Min = 0.1, Max = 120 }, -- the dev /sky speed clamp (SkySpeed attribute)
	-- the Workspace attributes server/Services/SkyService publishes (the clock: no remote traffic): Epoch = the server
	-- time at boot, Speed / Offset = the dev /sky speed and phase jump (loop seconds), Event = the raid boss id whose sky
	-- is up ("" = none), EventAt = the server time Event last changed (the clients blend in / out from it: Transitions.Raid)
	Attr = { Epoch = "SkyEpoch", Speed = "SkySpeed", Offset = "SkyOffset", Event = "SkyEvent", EventAt = "SkyEventAt" },
	EventWatch = 5, -- seconds between the server's checks that a raid sky still has its raid (a missed end never sticks)
	Themes = { Dawn = "dusk_amber", Day = "day_vivid", Sunset = "dusk_amber", Night = "night_aurora" },
	RaidThemes = { storm_titan = "storm_teal", lava_golem = "lava_obsidian", frost_wyrm = "frost_glacial", shadow_hydra = "shadow_eclipse" },
	Floor = {
		Brightness = 1.0, -- Lighting.Brightness never below
		OutdoorAmbientMin = 70, -- every OutdoorAmbient channel (0-255) never below: voxel sides still read
		TintMax = 8, -- ColorCorrection TintColor channels stay within this of 255
	},
	-- client/Controllers/SkyController (the client half; Refresh / Tween above):
	ClockJump = 0.5, -- hours: a ClockTime step bigger than this at a phase / raid change (a raid sky's fixed clock at
	-- mid-blend) is set at once, never tweened through the hours between. The cycle itself never needs it: the
	-- Sunset 17 -> Night 18.9 gap is crossed inside the Sunset segment (P2 F11 C: a walk on to 17.2 h, then one step 2 s
	-- before the bridge peak that SkyController tweens over one refresh, not a jump) and the Night runs on through midnight to
	-- Dawn's 7 h (SkyCycle.Preset); passing midnight (23.9 -> 0.1) is the one other instant set (24 h = 0 h: invisible)
	-- the battle lift: while I am in an outdoor pet battle (Config.Attr.InBattle starts with Prefix: a duel, raid,
	-- Champion Ring run or PvP; a dungeon run "D.." stays under the dungeon preset) and the look is one of Looks, the
	-- LightingStack preset Id lifts my night toward twilight over Seconds and settles back after the fight (me only)
	Lift = {
		Id = "SkyLift",
		Prefix = "B",
		Seconds = 1.5,
		Looks = { Night = true, shadow_hydra = true },
		Preset = {
			Lighting = {
				Brightness = 1.6,
				ExposureCompensation = 0.15,
				Ambient = skyRgb(116, 108, 148),
				OutdoorAmbient = skyRgb(150, 142, 192),
			},
		},
	},
	-- the lobby's lamps (LobbyBuilder pointLight() on these part names, under workspace.<Root>): their PointLight
	-- Brightness x Night under the Looks, x Day under every other look, never over Max (art rule 7: warm lanterns <= 1.5);
	-- their own (built) value with no clock. Written on a look change, and on a lamp that arrives later. Bug batch 6 (the
	-- owner: "whats up with the brightness with the lights"): they burned at their full value all day (Day was 1)
	Lamps = {
		Root = "NimbusLobby",
		Names = { LampGlass = true, LanternLight = true, StallLight = true, DomeGlow = true, TroveGlow = true },
		Night = 1.4,
		Day = 0.35,
		Max = 1.5,
		Looks = { Night = true, shadow_hydra = true },
		-- the client keeps each lamp's own value on the light itself in this attribute (local, never replicated) while it
		-- is written: a Lua-only weak cache could lose it, and the written value would become the next base
		BaseAttr = "SkyLampBase",
	},
	-- a few soft fireflies round the lobby trees (models named "...Tree" under workspace.<Root>) under the Looks, on
	-- High graphics only: one local folder, at most Max emitters (one per tree), the default sparkle, pale
	-- yellow-green, slow; Size / Height / Spread in studs, Lifetime / Speed = NumberRange { min, max }
	Fireflies = {
		Root = "NimbusLobby",
		Folder = "NimbusFireflies",
		Looks = { Night = true },
		Max = 6,
		Rate = 1.2,
		Color = skyRgb(212, 255, 150),
		Lifetime = { 4, 7 },
		Speed = { 0.2, 0.6 },
		Size = 0.22,
		Height = 5,
		Spread = 10,
	},
	LowCloudStep = 0.02, -- GraphicsQuality re-pushes its GfxLow cloud cap once the capped density moves this much
	Looks = {
		-- the bright pastel morning (preview A) under the Amber Burn sky: a low warm sun, pink air, peach clouds
		Dawn = {
			Clock = { 7.0, 9.0 },
			Lighting = {
				Brightness = 1.7,
				ExposureCompensation = -0.05,
				Ambient = skyRgb(112, 104, 132),
				OutdoorAmbient = skyRgb(150, 136, 162),
				ColorShift_Top = skyRgb(78, 52, 40),
				ColorShift_Bottom = skyRgb(30, 24, 48),
				EnvironmentDiffuseScale = 0.6,
				EnvironmentSpecularScale = 0.3,
			},
			Atmosphere = { Density = 0.29, Offset = 0.2, Color = skyRgb(236, 206, 214), Decay = skyRgb(246, 190, 150), Glare = 0.35, Haze = 1.1 }, -- P2 F11 C clear air (was 0.32 / 1.4)
			Clouds = { Cover = 0.55, Density = 0.6, Color = skyRgb(255, 228, 220) },
			ColorCorrection = { Brightness = 0.02, Contrast = 0.06, Saturation = 0.1, TintColor = skyRgb(255, 250, 248) },
			Sky = { StarCount = 0 },
		},
		-- the long bright day = today's Phase 4 light (LightingService p4Light, sky-blue air, white clouds) under Vivid Skylands
		Day = {
			Clock = { 9.0, 16.0 },
			Lighting = {
				Brightness = 2.0,
				ExposureCompensation = -0.15,
				Ambient = skyRgb(98, 106, 132),
				OutdoorAmbient = skyRgb(132, 138, 160),
				ColorShift_Top = skyRgb(66, 50, 26),
				ColorShift_Bottom = skyRgb(14, 20, 40),
				EnvironmentDiffuseScale = 0.6,
				EnvironmentSpecularScale = 0.35,
			},
			Atmosphere = { Density = 0.26, Offset = 0.25, Color = skyRgb(178, 198, 228), Decay = skyRgb(238, 200, 170), Glare = 0.25, Haze = 0.8 }, -- P2 F11 C clear air (was 0.28 / 1.0)
			Clouds = { Cover = 0.5, Density = 0.6, Color = skyRgb(240, 244, 252) },
			ColorCorrection = { Brightness = 0, Contrast = 0.1, Saturation = 0.14, TintColor = skyRgb(255, 251, 247) },
			Sky = { StarCount = 0 },
		},
		-- the Copper Sunset (preview B) under Amber Burn: the copper from the sun colour, the air and its orange decay and
		-- warm peach clouds a little fuller; the sun stays at 16-17 h (short shadows), the tint stays near white
		Sunset = {
			Clock = { 16.0, 17.0 },
			Lighting = {
				Brightness = 1.6,
				ExposureCompensation = -0.1,
				Ambient = skyRgb(118, 94, 96),
				OutdoorAmbient = skyRgb(162, 128, 118),
				ColorShift_Top = skyRgb(110, 62, 24),
				ColorShift_Bottom = skyRgb(40, 24, 44),
				EnvironmentDiffuseScale = 0.55,
				EnvironmentSpecularScale = 0.4,
			},
			Atmosphere = { Density = 0.30, Offset = 0.18, Color = skyRgb(230, 170, 128), Decay = skyRgb(226, 120, 64), Glare = 0.5, Haze = 1.2 }, -- P2 F11 C clear air (was 0.34 / 1.8)
			Clouds = { Cover = 0.6, Density = 0.65, Color = skyRgb(255, 206, 170) },
			ColorCorrection = { Brightness = 0, Contrast = 0.12, Saturation = 0.12, TintColor = skyRgb(255, 250, 247) },
			Sky = { StarCount = 0 },
		},
		-- the short starry night (preview C) under Aurora Slumber: moonlit indigo ambient (never black), sparse thin
		-- violet clouds; no engine stars (kit-b S2, sky audit F5: the stars are painted in the skybox, 3000 engine
		-- pinpoints popped on over them at the mid-blend)
		Night = {
			-- through midnight to Dawn's 7 h (= 31 unwrapped): no backward wrap at Dawn. Starts at 18.9 h (P2 F11 C, was 18.4):
			-- the sun is gone, so it never sits on the horizon on screen (the Sunset steps here at its bridge peak)
			Clock = { 18.9, 31.0 },
			Lighting = {
				Brightness = 1.1,
				ExposureCompensation = 0.1,
				Ambient = skyRgb(78, 76, 124),
				OutdoorAmbient = skyRgb(104, 100, 170),
				ColorShift_Top = skyRgb(40, 46, 92),
				ColorShift_Bottom = skyRgb(24, 20, 56),
				EnvironmentDiffuseScale = 0.45,
				EnvironmentSpecularScale = 0.3,
			},
			Atmosphere = { Density = 0.27, Offset = 0.15, Color = skyRgb(96, 92, 160), Decay = skyRgb(130, 92, 170), Glare = 0, Haze = 0.9 }, -- P2 F11 C clear air (was 0.30 / 1.2)
			Clouds = { Cover = 0.3, Density = 0.35, Color = skyRgb(150, 128, 200) },
			ColorCorrection = { Brightness = 0.03, Contrast = 0.08, Saturation = 0.06, TintColor = skyRgb(249, 250, 255) },
			Sky = { StarCount = 0 },
		},
		-- raid skies (BattleCatalog.Bosses ids), fixed clocks near midday so the boss and the telegraphs keep short shadows
		storm_titan = { -- Thunderhead Teal: a heavy teal storm deck
			Clock = { 13.0, 13.0 },
			Lighting = {
				Brightness = 1.4,
				ExposureCompensation = -0.05,
				Ambient = skyRgb(82, 108, 116),
				OutdoorAmbient = skyRgb(110, 142, 148),
				ColorShift_Top = skyRgb(40, 70, 72),
				ColorShift_Bottom = skyRgb(16, 36, 44),
				EnvironmentDiffuseScale = 0.5,
				EnvironmentSpecularScale = 0.4,
			},
			Atmosphere = { Density = 0.38, Offset = 0.2, Color = skyRgb(110, 156, 160), Decay = skyRgb(60, 110, 118), Glare = 0.1, Haze = 2.0 },
			Clouds = { Cover = 0.85, Density = 0.8, Color = skyRgb(130, 160, 165) },
			ColorCorrection = { Brightness = 0, Contrast = 0.14, Saturation = 0.04, TintColor = skyRgb(249, 255, 254) },
			Sky = { StarCount = 0 },
		},
		lava_golem = { -- Obsidian Furnace: dark soot air with an orange glowing decay
			Clock = { 15.5, 15.5 },
			Lighting = {
				Brightness = 1.3,
				ExposureCompensation = 0,
				Ambient = skyRgb(110, 78, 66),
				OutdoorAmbient = skyRgb(140, 96, 80),
				ColorShift_Top = skyRgb(120, 54, 16),
				ColorShift_Bottom = skyRgb(50, 18, 10),
				EnvironmentDiffuseScale = 0.5,
				EnvironmentSpecularScale = 0.45,
			},
			Atmosphere = { Density = 0.42, Offset = 0.15, Color = skyRgb(90, 64, 58), Decay = skyRgb(230, 96, 36), Glare = 0.3, Haze = 1.2 },
			Clouds = { Cover = 0.7, Density = 0.7, Color = skyRgb(96, 72, 66) },
			ColorCorrection = { Brightness = 0, Contrast = 0.14, Saturation = 0.1, TintColor = skyRgb(255, 250, 247) },
			Sky = { StarCount = 0 },
		},
		frost_wyrm = { -- Glacial Void: a bright icy cyan
			Clock = { 12.0, 12.0 },
			Lighting = {
				Brightness = 1.8,
				ExposureCompensation = -0.1,
				Ambient = skyRgb(100, 120, 148),
				OutdoorAmbient = skyRgb(140, 166, 196),
				ColorShift_Top = skyRgb(40, 60, 80),
				ColorShift_Bottom = skyRgb(20, 34, 56),
				EnvironmentDiffuseScale = 0.6,
				EnvironmentSpecularScale = 0.45,
			},
			Atmosphere = { Density = 0.36, Offset = 0.22, Color = skyRgb(186, 222, 240), Decay = skyRgb(120, 190, 230), Glare = 0.2, Haze = 1.6 },
			Clouds = { Cover = 0.65, Density = 0.7, Color = skyRgb(220, 240, 255) },
			ColorCorrection = { Brightness = 0, Contrast = 0.1, Saturation = 0.04, TintColor = skyRgb(248, 252, 255) },
			Sky = { StarCount = 0 },
		},
		shadow_hydra = { -- Eclipse Shadow: a violet-grey eclipse (its stars are painted: no engine stars, S2)
			Clock = { 12.0, 12.0 },
			Lighting = {
				Brightness = 1.1,
				ExposureCompensation = 0.05,
				Ambient = skyRgb(90, 82, 110),
				OutdoorAmbient = skyRgb(118, 108, 146),
				ColorShift_Top = skyRgb(60, 44, 84),
				ColorShift_Bottom = skyRgb(24, 18, 40),
				EnvironmentDiffuseScale = 0.5,
				EnvironmentSpecularScale = 0.35,
			},
			Atmosphere = { Density = 0.4, Offset = 0.18, Color = skyRgb(112, 100, 136), Decay = skyRgb(90, 64, 130), Glare = 0.15, Haze = 1.8 },
			Clouds = { Cover = 0.6, Density = 0.6, Color = skyRgb(120, 108, 140) },
			ColorCorrection = { Brightness = 0, Contrast = 0.12, Saturation = 0, TintColor = skyRgb(251, 249, 255) },
			Sky = { StarCount = 0 },
		},
	},
}

-- Music and sounds: the player's ORIGINAL audio (nimbus-climb/audio/, audio/README.md), uploaded by the owner's keyed
-- session with tools/upload_assets.py --audio into shared/AudioIds.lua (audio key -> number; docs/phase6/OWNER_UPLOAD.md
-- section 6b). Config.Audio.Keys names the AudioIds key of every sound; Music / Sfx / Ambient hold the ids that exist
-- (numbers; a missing key = that sound is silent, no error, no warning). client/SoundFx turns them into Sounds:
--   Music[context]  "Lobby" | "Battle" | "Dungeon", looped, crossfaded (SoundFx.Music / SetLayer), at the Music setting
--   Sfx[name]       one-shots (SoundFx.Play): Click Confirm Error Reward Whoosh, Inhale (a Special's charge, its pitch
--                   rising 0.75 -> 1.35 in BattleController) and Shatter (a broken charge), at the Sfx setting
--                   + audio wave 2 (audio/README.md, .superpowers/audio-pitch/wave2/wiring-plan.md): the element
--                   hits Hit<Element>, Crit, KO (4 files in rotation: Variants.KO), Dash, Parry, PortalEnter /
--                   PortalArrive, StationBuild, HouseTier, DialogOpen / DialogBlip / DialogNext, TutorialStep, the
--                   roulette's SpinStart / SpinTick / SpinLand, RevealCommon / RevealRare / RevealLegendary and the NPC
--                   voices Npc<Name>Greet / Hmm / Pleased (NpcController); the egg cutscene's Egg<...> keys (lobby-shop
--                   Task 27: uploaded 2026-11-07; a key whose id is 0 plays Fallback[key] in its place)
--   Ambient[name]   positional loops (SoundFx.Positional): the Champion Ring's CrowdCheer (Sfx setting) and DrumLoop
--                   (Music setting) at the ring pocket's crowd stand (client/Controllers/RingAmbience); the lobby
--                   fountain's water (Fountain = key FountainLoop: no approved take yet, so silent until one is)
-- Volume[key] is THE one place for slot volumes (0..1, times the player's Music / Sfx setting / 10): music lower than
-- the effects (UnderMusic: the frequent quiet ticks / hits allowed at or under it); the ring's crowd and drums under
-- the music (and they fade out with distance). Pitch[key] = { lo, hi } PlaybackSpeed range of a one-shot (default
-- 0.95-1.05); MinGap[key] = seconds a key waits before it plays again; Caps = at most Max plays of a key prefix per
-- Window seconds (the hits of a raid); Variants[name] = the files a name rotates through (never one twice in a row).
local AudioIds = require(script.Parent.AudioIds)
local AUDIO_KEYS = {
	Music = { Lobby = "MusicLobby", Battle = "MusicBattle", Dungeon = "MusicDungeon" },
	Sfx = { Click = "Click", Confirm = "Confirm", Error = "Error", Reward = "Reward", Whoosh = "Whoosh", Inhale = "Inhale", Shatter = "Shatter" },
	Ambient = { CrowdCheer = "CrowdCheer", DrumLoop = "DrumLoop", Fountain = "FountainLoop" },
}
-- audio wave 2: one-shots under their own key names
local AUDIO_WAVE2 = {
	"HitWater", "HitFlame", "HitFrost", "HitNature", "HitEarth", "HitStorm", "HitCelestial", "HitShadow", "Crit",
	"KO", "KO2", "KO3", "KO4", "Dash", "Parry", "PortalEnter", "PortalArrive", "StationBuild", "HouseTier",
	"DialogOpen", "DialogBlip", "DialogNext", "TutorialStep", "SpinStart", "SpinTick", "SpinLand",
	"RevealCommon", "RevealRare", "RevealLegendary",
	-- store (2026-11-04): a card tap, a purchase landing, the Trove's lid, the week's pet
	"StorePop", "StoreBuy", "TroveOpen", "DailyWeek",
	-- the egg cutscene (lobby-shop Task 27; the owner's picks of 2026-11-07, uploaded and approved, branch egg-sounds):
	-- a key whose AudioIds id is 0 is silent; EggStage plays Fallback[key] in its place then (below)
	"EggStripTick", "EggStripLand", "EggRise", "EggShake", "EggCrack", "EggBurst", "EggCloudRing",
	"EggRevealCommon", "EggRevealEpic", "EggRevealLegend", "EggRevealSecret",
}
-- the NPC voices (wordless, one voice per NPC): Npc<Name><Kind>, <Name> = the NpcDialog Id in CamelCase
local AUDIO_NPCS = { "SparkyFox", "CaptainPenguin", "GrannyOwl", "CoachCorgi", "MayorPanda", "ProfessorAxolotl" }
local AUDIO_NPC_KINDS = { "Greet", "Hmm", "Pleased" }
-- whose recorded voice an NPC uses (default: its own). The owner swapped Coach Corgi's and Granny Owl's voices (2026-10-30)
local AUDIO_NPC_VOICE = { CoachCorgi = "GrannyOwl", GrannyOwl = "CoachCorgi" }
for _, key in ipairs(AUDIO_WAVE2) do
	AUDIO_KEYS.Sfx[key] = key
end
for _, npc in ipairs(AUDIO_NPCS) do
	for _, kind in ipairs(AUDIO_NPC_KINDS) do
		AUDIO_KEYS.Sfx["Npc" .. npc .. kind] = "Npc" .. (AUDIO_NPC_VOICE[npc] or npc) .. kind
	end
end
Config.Audio = {
	Keys = AUDIO_KEYS,
	Music = {},
	Sfx = {},
	Ambient = {},
	Volume = {
		MusicLobby = 0.45,
		MusicBattle = 0.5,
		MusicDungeon = 0.45,
		Click = 0.6,
		Confirm = 0.8,
		Error = 0.7,
		Reward = 0.8,
		Whoosh = 0.7,
		Inhale = 0.8,
		Shatter = 0.85,
		CrowdCheer = 0.3,
		DrumLoop = 0.35,
		FountainLoop = 0.45,
		-- wave 2 (starting values from the wiring plan: tune by ear in Studio). The hits are frequent: under the music
		HitFlame = 0.45,
		HitFrost = 0.42,
		HitShadow = 0.38,
		HitWater = 0.38,
		HitEarth = 0.38,
		HitStorm = 0.36,
		HitNature = 0.34,
		HitCelestial = 0.28,
		Crit = 0.55,
		KO = 0.7,
		KO2 = 0.7,
		KO3 = 0.7,
		KO4 = 0.7,
		Dash = 0.6,
		Parry = 0.8,
		PortalEnter = 0.65,
		PortalArrive = 0.6,
		StationBuild = 0.6,
		HouseTier = 0.85,
		DialogOpen = 0.55,
		DialogBlip = 0.3,
		DialogNext = 0.5,
		TutorialStep = 0.7,
		SpinStart = 0.65,
		SpinTick = 0.4,
		SpinLand = 0.75,
		RevealCommon = 0.7,
		RevealRare = 0.75,
		RevealLegendary = 0.8,
		-- store (2026-11-04): silent until AudioIds has the key (the existing rule); StorePop / StoreBuy fall back to Click / Reward
		StorePop = 0.6,
		StoreBuy = 0.8,
		TroveOpen = 0.8,
		DailyWeek = 0.8,
		-- the egg cutscene (lobby-shop Task 27): each beside the sound it replaces (every take levelled to -18 dBFS RMS)
		EggStripTick = 0.4,
		EggStripLand = 0.75,
		EggRise = 0.65,
		EggShake = 0.7,
		EggCrack = 0.75,
		EggBurst = 0.85,
		EggCloudRing = 0.6,
		EggRevealCommon = 0.7,
		EggRevealEpic = 0.75,
		EggRevealLegend = 0.8,
		EggRevealSecret = 0.85,
		-- (the NPC voices: 0.6 each, set below)
	},
	-- the frequent / quiet keys that may sit at or under the music (every other effect sits above it)
	UnderMusic = {
		HitFlame = true, HitFrost = true, HitShadow = true, HitWater = true, HitEarth = true, HitStorm = true,
		HitNature = true, HitCelestial = true, SpinTick = true, DialogBlip = true, DialogNext = true, EggStripTick = true,
	},
	-- a key that has no id yet plays this one in its place (false: silent until its id exists); read by its caller
	-- (EggStage), never by SoundFx.Play: an egg key without its id plays today's roulette sound (a safety net now)
	Fallback = {
		EggStripTick = "SpinTick", EggStripLand = "SpinLand", EggRise = false, EggShake = false, EggCrack = false, EggBurst = "Shatter",
		EggCloudRing = false, EggRevealCommon = "RevealCommon", EggRevealEpic = "RevealRare", EggRevealLegend = "RevealLegendary",
		EggRevealSecret = "RevealLegendary",
	},
	-- PlaybackSpeed range of a one-shot (not listed: 0.95-1.05). Tuned motifs (the reveals) never shift
	Pitch = {
		HitFlame = { 0.93, 1.07 },
		HitFrost = { 0.93, 1.07 },
		HitShadow = { 0.93, 1.07 },
		HitWater = { 0.93, 1.07 },
		HitEarth = { 0.92, 1.06 },
		HitStorm = { 0.93, 1.07 },
		HitNature = { 0.93, 1.07 },
		HitCelestial = { 0.96, 1.04 },
		Crit = { 0.97, 1.03 },
		KO = { 0.97, 1.03 },
		KO2 = { 0.97, 1.03 },
		KO3 = { 0.97, 1.03 },
		KO4 = { 0.97, 1.03 },
		Dash = { 0.95, 1.05 },
		Parry = { 1, 1 },
		PortalEnter = { 1, 1 },
		PortalArrive = { 1, 1 },
		StationBuild = { 0.95, 1.05 },
		HouseTier = { 1, 1 },
		DialogOpen = { 1, 1 },
		DialogBlip = { 0.96, 1.04 },
		DialogNext = { 1, 1 },
		TutorialStep = { 1, 1 },
		SpinStart = { 1, 1 },
		SpinTick = { 0.98, 1.02 },
		SpinLand = { 1, 1 },
		RevealCommon = { 1, 1 },
		RevealRare = { 1, 1 },
		RevealLegendary = { 1, 1 },
		EggStripTick = { 0.98, 1.02 },
		EggStripLand = { 1, 1 },
		EggRise = { 1, 1 },
		EggShake = { 0.96, 1.04 },
		EggCrack = { 0.97, 1.03 },
		EggBurst = { 1, 1 },
		EggCloudRing = { 1, 1 },
		EggRevealCommon = { 1, 1 },
		EggRevealEpic = { 1, 1 },
		EggRevealLegend = { 1, 1 },
		EggRevealSecret = { 1, 1 },
	},
	-- seconds a key waits before it plays again (a raid lands 20+ hits a second; the typewriter 50 letters a second)
	MinGap = {
		HitWater = 0.06, HitFlame = 0.06, HitFrost = 0.06, HitNature = 0.06, HitEarth = 0.06, HitStorm = 0.06,
		HitCelestial = 0.06, HitShadow = 0.06,
		Crit = 0.15,
		KO = 0.25, -- (the whole rotation: Variants share their name's gap)
		SpinTick = 0.025,
		EggStripTick = 0.025,
		DialogBlip = 0.045,
		Error = 1.0,
		StationBuild = 0.15, -- (a bought station and the next pad pop together: one pop)
		PortalEnter = 1.0,
	},
	-- at most Max plays of the keys starting with Prefix per Window seconds (the hits of a crowded raid)
	Caps = {
		{ Prefix = "Hit", Max = 8, Window = 0.25 },
	},
	-- a name that rotates through several files: never the same one twice in a row (SoundFx.PlayVariant)
	Variants = {
		KO = { "KO", "KO2", "KO3", "KO4" },
	},
	-- the NPC voices (NpcController): at most one per Voice.Gap seconds per NPC, a new one stops the old
	Voice = { Volume = 0.6, Pitch = { 0.98, 1.02 }, Gap = 1.5, GreetDelay = 0.12 },
	-- which player setting scales a key (ClientSettings "Music" / "Sfx"); a key not listed follows its group (Music ->
	-- "Music", Sfx / Ambient -> "Sfx")
	Setting = { DrumLoop = "Music" },
	Fade = 1.2, -- seconds of the music crossfade
	Resume = { Lobby = true, Dungeon = true }, -- these tracks continue where they stopped (Battle starts from its top)
	-- positional loops: full volume within Min studs, InverseTapered down to silence at Max (ring pockets are 380 apart)
	Positional = {
		CrowdCheer = { Min = 30, Max = 140 },
		DrumLoop = { Min = 24, Max = 120 },
		FountainLoop = { Min = 10, Max = 70 }, -- (FountainFx K.SOUND_RANGE)
	},
}
for _, npc in ipairs(AUDIO_NPCS) do
	for _, kind in ipairs(AUDIO_NPC_KINDS) do
		local key = "Npc" .. npc .. kind
		Config.Audio.Volume[key] = Config.Audio.Voice.Volume
		Config.Audio.Pitch[key] = { Config.Audio.Voice.Pitch[1], Config.Audio.Voice.Pitch[2] }
	end
end
for group, keys in pairs(AUDIO_KEYS) do
	for name, key in pairs(keys) do
		local id = AudioIds[key]
		if type(id) == "number" and id > 0 and id == math.floor(id) then
			Config.Audio[group][name] = id
		end
	end
end

-- Icons (kit-b U7a): the icon id of a tile, tab, coin or badge -> the shared/PixelIcon bitmap NeonKit.Icon draws (the kit
-- pitch's 9 x 9 icons, kit_pitch_mockups.html; no emoji). A value "rbxassetid://<id>" draws that image instead (a sheet
-- later). "Gems" has no entry: NeonKit.Icon draws the cut gem (UI/GemIcon, the lobby-shop pick).
Config.Icons = {
	Pets = "paw",
	Items = "pack",
	Inventory = "pack",
	Team = "shield",
	Index = "book",
	Shop = "bag",
	Store = "bag",
	Home = "house",
	Spot = "house",
	Stats = "stats",
	Settings = "gear",
	Travel = "signpost", -- (Pitch 2 item 9 B) the wooden signpost; the plain "arrow" stays a one-ink glyph
	Obby = "mountain",
	Dungeon = "key",
	Ring = "crown",
	VipCrown = "crown",
	Arena = "trophy",
	Altar = "bolt",
	Care = "apple",
	Berries = "apple",
	Fusion = "sparkle",
	Battle = "sword",
	Cash = "note",
	Tokens = "token",
	Currency = "coin",
	Lock = "lock",
	Play = "play",
	Packs = "box",
	Passes = "ticket",
	Boosts = "potion",
	Roulettes = "gumball",
	Eggs = "egg",
	Gifts = "gift",
	Repair = "wrench",
	Trove = "chest",
	Group = "people",
	Like = "heart",
}

-- (Pitch 2 item 9 B "Carved soft") the icon set's art-size drawings (18 x 18, 54 px on PC / 36 on a phone) ship as ONE
-- uploaded PNG sheet, build/upload_sheets/icons_b.png (+ icons_b.json, its cells; tools/build_upload_sheets.py). The
-- upload is the owner's call, done from the owner's keyed cloud session; nothing is uploaded from a PC. Id: that image's
-- id. 0 (until then): every icon draws its 9 x 9 glyph in its own colours (shared/PixelIcon), the art sizes too
Config.IconSheet = {
	Id = 94977768447984,
}

-- (Pitch 2 item 10 A "Workshop machines") each roulette's own pixel capsule machine (52 x 60 cells, the Secret's vault
-- 60 x 68) ships as ONE uploaded PNG sheet, build/upload_sheets/machines_a.png (+ machines_a.json; tools/
-- build_upload_sheets.py writes the Cells below from it). The upload is the owner's call, from the owner's keyed cloud
-- session. Id: that image's id. 0 (until then): every roulette keeps today's drawn machine (client/UI/ShopEggs H.machine).
-- Cells: roulette id -> { x, y, w, h } in the sheet (the drawing + its 1-cell drop shadow). Eggs: rarity -> { x, y, w, h }
-- of the odds chips' 9 x 9 egg (+ its drop shadow) in the sheet's egg row (P2 icons review r1, major 1); a rarity with no
-- cell draws the same egg as the PixelIcon glyph "egg_<rarity>"
Config.MachineSheet = {
	Id = 76428055171576,
	Cells = {
		Cloud = { 0, 0, 53, 61 },
		Storm = { 54, 0, 53, 61 },
		Sky = { 108, 0, 53, 61 },
		Celestial = { 162, 0, 53, 61 },
		Secret = { 216, 0, 61, 69 },
	},
	Eggs = {
		Common = { 0, 70, 10, 10 },
		Uncommon = { 11, 70, 10, 10 },
		Rare = { 22, 70, 10, 10 },
		Epic = { 33, 70, 10, 10 },
		Legendary = { 44, 70, 10, 10 },
		Mythic = { 55, 70, 10, 10 },
		Secret = { 66, 70, 10, 10 },
	},
}

-- (Pitch 2 item 06 A) the battle top card's boss head portrait: boss id -> the shared/TextureIds key of its baked pixel
-- head (a 3 px-cell crop of the boss's own front voxel render, shown with ResampleMode Pixelated). A key with no id in
-- TextureIds (none uploaded yet) draws no portrait: the top card is whole without it
Config.BossHeads = {
	storm_titan = "boss_head_storm_titan",
	lava_golem = "boss_head_lava_golem",
	frost_wyrm = "boss_head_frost_wyrm",
	shadow_hydra = "boss_head_shadow_hydra",
}

-- Phase 6: the Blender models. Mesh key -> Roblox Model asset id, written only by tools/upload_assets.py into
-- shared/MeshIds.lua. Empty = every model uses its Part build. See README "Phase 6" and ARCHITECTURE_V3.md "## Phase 6".
Config.MeshAssets = require(script.Parent.MeshIds)

-- The loading screen (src/first/LoadingScreen.client.lua, ReplicatedFirst): SKIP appears after SkipAfter seconds, the
-- screen finishes by itself at 100% or after MaxSeconds. Images: the TextureIds keys of the owner's picks (kit B U3; the
-- morning list, uploads): the logo that replaces the typed NIMBUS CLIMB on the header, the lobby render that replaces the
-- drawn sky, the mascot that hops along the blocks. A key with no id in TextureIds keeps its fallback (tonight: all
-- three; TextureIds.lua holds only uploaded ids, rule texture-ids).
Config.Loading = {
	SkipAfter = 6,
	MaxSeconds = 25,
	Images = {
		Logo = "nimbus_logo",
		Backdrop = "ui_loading_lobby",
		Mascot = "ui_mascot_hop",
	},
}

-- The main menu BEFORE spawning (7.2, judge M7): the server holds the character until the client's PLAY (remote MenuPlay)
-- or FallbackSeconds; the camera orbits the Gate Court meanwhile. Enabled = false restores today's behaviour in one line
-- (the character spawns at once on join). On since the wave-3 gate (the smoke worlds switch it off in their common boot).
Config.MainMenu = {
	Enabled = true,
	OrbitRadius = 90,
	OrbitHeight = 38,
	OrbitPeriod = 60, -- seconds per orbit
	FallbackSeconds = 90, -- the server spawns the character after this even without MenuPlay (Y13)
	-- (quick wins 2026-11-12, win 1; review round 1) the world cards the title screen keeps off, client-side, until PLAY:
	-- BillboardGui names of the lobby's labels (gate and portal cards, the obby join board, the Sky Trove, the garden
	-- names, the NPC and home nameplates, the raid gate's and the home portals' client tags). Smoke p5menu_orbit_cards
	-- checks every enabled card in the built lobby within MaxDistance of the menu's camera orbit against this list.
	-- Players' own tags (TitleTag) and pet cards are not world cards and stay as they are.
	HideCards = { "GateTag", "PortalBillboard", "JoinBillboard", "TroveBillboard", "NameTag", "Nameplate", "RaidGateTag", "PortalName" },
	-- (kit B U4) the title the Signboard's header shows (Title role). The greeting "HI, <name>!" is the owner's pick (M4):
	-- a one-line change here
	Header = "NIMBUS CLIMB",
	-- (kit B sign build) the Signboard's entrance, the owner's pick "A Rope drop" (.superpowers/sign-pitch) with the
	-- note "more gentle shake, make it stay moving gently after dropping": once the loading screen has faded, the board
	-- falls on its ropes (Drop seconds, Quad In), the ropes snap taut (two dust puffs, the Sound hook), it bounces back up
	-- Bounce design px (each up / down half BounceTime, Sine) and swings Swing degrees (each leg SwingTime, Sine InOut).
	-- Gentler than the pitch mock (26 / 7 px at its 250 px board = 46 / 12 here; 3 / -2 / 1 degrees). Sound: a SoundFx
	-- one-shot, silent until Config.Audio.Sfx has an id under that name (no thunk is uploaded yet)
	Entrance = {
		Drop = 0.6,
		Bounce = { 12, 4 },
		BounceTime = 0.13,
		Swing = { 1.5, -0.8 }, -- with the sway on, the last leg ends where the sway starts (-Sway.Degrees)
		SwingTime = 0.32,
		Puff = 0.45, -- the dust puffs' life
		Sound = "SignThunk",
	},
	-- ...then it keeps swaying gently while the menu is open: +-Degrees about the rope tops, Period seconds a full
	-- back-and-forth (Sine InOut). Settings Camera shake OFF = no sway (the board rests level)
	Sway = {
		Degrees = 1,
		Period = 3.6,
	},
	-- (kit B U4, PICK) the title screen's two authored camera keys, used only with Config.Preview.TitleShots (off: the
	-- orbit above). Studs from the Welcome Arch (Arch studs from Lobby.Origin towards GateFacing; LobbyBuilder builds it
	-- at 40): Key A (wide screens) stands Back studs before it, Up studs up, looking up Pitch degrees towards the gates,
	-- drifting Drift studs sideways and back every DriftSeconds; Key P (portrait) further back and higher. Smoke
	-- p5menu_orbit_cards checks the hidden world cards against both
	Shots = {
		Fov = 50,
		Arch = 40,
		DriftSeconds = 30,
		A = { Back = 26, Up = 6, Pitch = 12, Drift = 8 },
		P = { Back = 44, Up = 12, Pitch = 10, Drift = 4 },
	},
}

-- Kit B staged looks (.superpowers/slop-audit/round3/BUILD_PLAN.md): each look is built behind its switch and ships off
-- until the owner has seen it. TitleShots = the title screen's camera shots (U4), SkyAir = the per-phase air colours (S4),
-- ThinClouds = the thin Terrain cloud layer (S4). Smoke kitb_preview_all_off keeps every switch false on the branch.
Config.Preview = {
	TitleShots = false,
	SkyAir = false,
	ThinClouds = false,
}

return Config
