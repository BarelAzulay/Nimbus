-- RaidGateController (client, boss raids; docs/superpowers/specs/2026-11-01-raid-boss-design.md): what a player sees of the raid boss
-- outside a fight. Nothing here decides anything: walking through the gate is the server's poll (BattleService), a dare is a
-- BattleRequest the server checks again.
--
--   RaidGateController.Init()
--   RaidGateController.OpenDare(prompt|nil) -> bool   the dare panel (the gate pillar's DarePrompt, OpenPanel = "Dare": ArenaController routes it)
--   RaidGateController.Close()
--   RaidGateController.IsOpen() -> bool
--   RaidGateController.Refresh()                      the idle boss and the tag, now
--   RaidGateController.Stop()                         tests: everything built here goes, the connections drop, Init starts it again
--   RaidGateController.Tier() -> tier                 my fight tier (BattleCatalog.RaidTiers row): the highest pet on the active team
--   RaidGateController.WinIn() -> seconds             how long the raid is closed for me after a win (0 = open; owner decision 66): the saved
--                                                     Battle.RaidRewardAt by the server's time. Shown only: the server decides (EnterRaid)
--   RaidGateController.RewardLine() -> text           "Rewards ready" | "You beat the boss! Come back in M:SS"
--   RaidGateController.Opened / Closed (Util.Signal)
--
-- What the player sees
--   * The idle boss: workspace.ClientRaidGate.Boss_<id>, built here for this client alone at the centre of the colosseum floor (the
--     NC_BattleZone part with Mode "Raid" and ZoneId "Arena"), facing the lobby, in the colours and size of MY tier, while the
--     player is within K.RANGE studs and no fight has the floor (ArenaState.Raid: Active false, FloorHiddenIn 0). A floor fight's
--     "Start" takes it away at once, and it comes back only when BattleController has stopped drawing that fight (the end's linger: the
--     server says Active false at the end). Its head follows the player (at most 30 Hz, turning at K.TURN_SPEED rad/s). Graphics Low:
--     the Low model, no aura, it stands still.
--   * The gate tag: one pixel-sized BillboardGui RaidGateTag on the gate's crest (tag NC_RaidGateCrest, else the RaidGate part):
--     "<Boss> - your tier: <Tier> (L<n> boss)", the reward line, "<Tier> boss back in N s" while my tier's fight is closed, else "Walk
--     through to fight". While my win clock runs: "You beat the boss!" and "Come back in M:SS" instead (it goes before the boss's return).
--     Refreshed every second from the last ArenaState; hidden while the player fights.
--   * (kit-b U9-7: the tag is a stone notice nailed up, the panel a Signboard window with stone tiers and red Dare blocks)
--   * The dare panel: a NeonKit side panel (docked right on landscape screens, a bottom sheet on portrait phones) with one row per
--     tier above mine, "<Tier> - boss L<n>, hits x<h>, rewards x<r>" and a Dare button. One side panel at a time; Esc / gamepad B / the
--     red X / walking away from the pillar / my fight's Start close it. Dare with an empty team leads to the Pets window (TeamFaces.Ensure).
--     (hc-battle1, owner decision 66) While my win clock runs the line "You beat the boss! Come back in M:SS" stands in the intro's place (the
--     legend's where the intro gave way) and each Dare block shows the clock, switched off; both tick, and open again by themselves at 0.
--     (pitch4 dare A, owner decision 23) Where the rows do not fit as built (a Starter team on a 360-375 px tall phone) they go
--     tight (68 design px, 6 apart; the Dare block as built); where even those do not fit (568x320) they scroll in the kit's
--     wood-bar view that ends after the last whole row. A turn or a resize with the panel open decides it again (H.heartbeat).
-- Remotes: ArenaState (in), BattleState ("Start" in); the dare goes out through ArenaController.Request. Plain Lua 5.1-compatible syntax only.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Util = require(Shared:WaitForChild("Util"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SignKit = require(Shared:WaitForChild("SignKit")) -- (kit-b U9-7) the tag's nails

local Client = script.Parent.Parent
local UI = Client:WaitForChild("UI")
local CloudUI = require(UI:WaitForChild("CloudUI"))
local NeonKit = require(UI:WaitForChild("NeonKit"))
local TeamFaces = require(UI:WaitForChild("TeamFaces"))
local State = require(Client:WaitForChild("State"))

local RaidGateController = {}
RaidGateController.Opened = Util.Signal()
RaidGateController.Closed = Util.Signal()

local K = {
	DISPLAY_ORDER = 23,
	PREF_W = 560, -- design px of the dare panel
	PREF_H = 500, -- (U9-7 look) the most it takes: H.fitDock sizes the panel to its rows (a fixed 500 left a third blank)
	INTRO_H = 30,
	ROW_H = 78, -- (U9-7 look) two lines: the tier's steps and chip, then its facts
	STEP = 8, -- (U9-7 look) a step of the tier's stair: 8 px wide, 6 px higher than the one before
	GAP = 8,
	-- (pitch4 dare A, owner decision 23) where a Starter team's three rows do not fit as built (a 360-375 px tall phone):
	-- tight rows, head 4..32, facts 34..62, the lip 64..68; the Dare block keeps its size
	ROW_H_TIGHT = 68,
	GAP_TIGHT = 6,
	BAR_ROOM = 12, -- (pitch4 dare A, the last resort) the scrolling view's right pad: the 8 px wood bar and 4 px clear
	BUTTON_W = 96, -- (U9-7 look) was 120: on a landscape phone the three fact tags ran under the Dare block
	BUTTON_H = 56, -- >= 44 px under the 0.8 touch scale
	TICK = 0.25, -- seconds between two looks at the state (the idle boss, the walk-away)
	TAG_EVERY = 1, -- seconds between two tag refreshes
	ANIM_GAP = 1 / 30, -- the idle boss moves at most at 30 Hz
	RANGE = 400, -- studs from the floor's centre within which the idle boss stands
	TURN_SPEED = 2, -- rad/s: how fast its head comes round
	YAW_MAX = 1, -- rad: BossBuilder's own limit
	LOOK_AHEAD = 100, -- studs: the point Animate's LookAt gets
	WALK_AWAY = 24, -- studs from the pillar that close a panel opened there (the server takes a dare within 20 of the gate)
	TAG_W = 380, -- px: fits a portrait phone; a long first line wraps
	TAG_H = 122,
	TAG_DISTANCE = 120,
	TAG_OFFSET = 5,
	BACK_ACTION = "NimbusRaidDareBack",
}

-- (kit-b U9-7) the Signboard palette (the Arena's): brown ink on stone, the muted brown for the intro, raised stone tiles
-- for the tiers; the gate's tag is a stone notice nailed up over the gate, its reward clock in the burnt orange that reads
-- 4.5:1 on stone
local SIGN = Theme.Sign
local INK = SIGN.Text
local C = {
	Muted = SIGN.TextMuted,
	Reward = Color3.fromRGB(148, 86, 10), -- #94560A
}

local LocalPlayer = nil
local initialized = false
local U = {} -- gui references
local S = {
	Open = false,
	Token = 0,
	At = nil, -- the pillar when the panel was opened there
	BackBound = false,
	Arena = nil, -- last ArenaState
	ArenaAt = 0, -- os.clock() when it arrived
	Tier = nil, -- my tier (cached until the next ProfileSync)
	Model = nil, -- the idle boss
	ModelKey = nil, -- "<boss>|<tier>|<detail>": another key builds it again (the size follows the tier)
	ModelCF = nil,
	Yaw = 0, -- its head's yaw now
	AnimAt = 0,
	TickAt = 0,
	TagAt = 0,
	Conns = {},
	Failed = {}, -- [key] = true: a boss that would not build is not tried again every tick
	Warned = {},
}
local Mods = { Catalog = nil, Boss = nil, Gfx = nil } -- lazy modules (false = unavailable)
local H = {}

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
function H.safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not S.Warned[key] then
		S.Warned[key] = true
		warn("[RaidGateController] " .. key .. ": " .. tostring(err))
	end
	return ok
end

function H.lazy(key, parent, name)
	if Mods[key] == nil then
		local module = parent:FindFirstChild(name)
		local ok, result = false, nil
		if module then
			ok, result = pcall(require, module)
		end
		Mods[key] = (ok and type(result) == "table") and result or false
	end
	return Mods[key] or nil
end

function H.catalog()
	return H.lazy("Catalog", Shared, "BattleCatalog")
end

function H.bossBuilder()
	return H.lazy("Boss", Shared, "BossBuilder")
end

function H.low()
	local gq = H.lazy("Gfx", Client, "GraphicsQuality")
	if gq and type(gq.Effective) == "function" then
		local ok, mode = pcall(gq.Effective)
		return ok and mode == "Low"
	end
	return false
end

function H.controller(name)
	local module = script.Parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, mod = pcall(require, module)
	return (ok and type(mod) == "table") and mod or nil
end

function H.clock(seconds)
	local s = math.max(0, math.ceil(tonumber(seconds) or 0))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function H.text(parent, name, text, role, size, color, props)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = tostring(text or "")
	-- kit-b U6: the window is a plate, so the text reads by contrast (no outline)
	Theme.Style(label, role or "Body", { Size = size, Color = color or INK })
	label.TextYAlignment = Enum.TextYAlignment.Center
	for k, v in pairs(props or {}) do
		label[k] = v
	end
	label.Parent = parent
	return label
end

function H.rootPosition()
	local char = LocalPlayer and LocalPlayer.Character
	local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
	return root and root.Position or nil
end

function H.fighting()
	local id = LocalPlayer and LocalPlayer:GetAttribute(Config.Attr.InBattle)
	return type(id) == "string" and id ~= ""
end

-- ArenaState.Raid, as far as it can be read (the server's GetRaidStatus + the rotation)
function H.raid()
	local raid = type(S.Arena) == "table" and S.Arena.Raid or nil
	if type(raid) == "table" and type(raid.BossId) == "string" then
		return raid
	end
	return nil
end

-- seconds left of a countdown of the last ArenaState (they tick here between two states)
function H.left(value)
	local n = tonumber(value)
	if not n then
		return 0
	end
	return math.max(0, n - (os.clock() - S.ArenaAt))
end

function H.bossName(raid)
	local BC = H.catalog()
	local boss = BC and type(BC.Bosses) == "table" and BC.Bosses[raid.BossId]
	return tostring(raid.Name or (type(boss) == "table" and boss.Name) or "The boss")
end

----------------------------------------------------------------------
-- my tier, my reward clock
----------------------------------------------------------------------
function RaidGateController.Tier()
	if not S.Tier then
		local BC = H.catalog()
		if not BC or type(BC.RaidTierOfTeam) ~= "function" then
			return nil
		end
		S.Tier = BC.RaidTierOfTeam(TeamFaces.Entries())
	end
	return S.Tier
end

-- the stamp is the server's Unix time, so it is read against the server's clock (a device clock can be off by hours); never more
-- than the limit, as BattleService.RaidRewardStatus
function RaidGateController.WinIn()
	local ok, battle = pcall(State.Battle)
	local stamp = ok and type(battle) == "table" and tonumber(battle.RaidRewardAt) or 0
	if stamp <= 0 then
		return 0
	end
	local BC = H.catalog()
	local limit = (BC and type(BC.Raid) == "table" and tonumber(BC.Raid.RewardMinutes) or 20) * 60
	local okNow, now = pcall(Workspace.GetServerTimeNow, Workspace)
	now = okNow and tonumber(now) or os.time()
	return math.max(0, math.ceil(math.min(limit, stamp + limit - now)))
end

function RaidGateController.RewardLine()
	local left = RaidGateController.WinIn()
	if left <= 0 then
		return "Rewards ready"
	end
	return "You beat the boss! Come back in " .. H.clock(left)
end

----------------------------------------------------------------------
-- the world
----------------------------------------------------------------------
function H.floorZone()
	if U.Floor and U.Floor:IsDescendantOf(Workspace) then
		return U.Floor
	end
	U.Floor = nil
	for _, part in ipairs(CollectionService:GetTagged("NC_BattleZone")) do
		if part:GetAttribute("Mode") == "Raid" and part:GetAttribute("ZoneId") == "Arena" then
			U.Floor = part
			break
		end
	end
	return U.Floor
end

function H.tagAdornee()
	for _, tag in ipairs({ "NC_RaidGateCrest", "NC_RaidGate" }) do
		local part = CollectionService:GetTagged(tag)[1]
		if part then
			return part
		end
	end
	return nil
end

function H.folder()
	if not (U.Folder and U.Folder.Parent) then
		U.Folder = Instance.new("Folder")
		U.Folder.Name = "ClientRaidGate"
		U.Folder.Parent = Workspace
	end
	return U.Folder
end

----------------------------------------------------------------------
-- the idle boss
----------------------------------------------------------------------
function H.dropModel()
	if S.Model then
		pcall(S.Model.Destroy, S.Model)
	end
	S.Model, S.ModelKey, S.ModelCF = nil, nil, nil
end

-- the floor's surface under the zone part's centre (the zone stands on it: attribute FloorY), the zone's own turn: -Z faces the lobby
function H.floorFrame(zone)
	local y = tonumber(zone:GetAttribute("FloorY")) or zone.Position.Y
	return zone.CFrame * CFrame.new(0, y - zone.Position.Y, 0)
end

-- the fight's own boss still stands on the floor here (a lost fight: the end's linger, nothing on the server says so)
function H.fightOnFloor()
	local battle = H.controller("BattleController")
	return battle ~= nil and type(battle.DrawsRaidFloor) == "function" and battle.DrawsRaidFloor() == true
end

function H.syncBoss()
	local raid = H.raid()
	local zone = H.floorZone()
	local pos = H.rootPosition()
	local tier = RaidGateController.Tier()
	local want = raid ~= nil and raid.Active ~= true and H.left(raid.FloorHiddenIn) <= 0 and zone ~= nil and tier ~= nil and pos ~= nil
		and (pos - zone.Position).Magnitude <= K.RANGE and not H.fightOnFloor()
	if not want then
		H.dropModel()
		return
	end
	local low = H.low()
	local detail = low and "Low" or "High"
	local key = raid.BossId .. "|" .. tostring(tier.Id) .. "|" .. detail
	if S.ModelKey ~= key or not (S.Model and S.Model.Parent) then
		H.dropModel()
		local BB = H.bossBuilder()
		if not BB or S.Failed[key] then
			return
		end
		local cf = H.floorFrame(zone)
		local model = BB.Build(raid.BossId, { Tier = tier.Id, Detail = detail, NoAura = low, CFrame = cf, Parent = H.folder() })
		if not model then
			S.Failed[key] = true
			return
		end
		S.Model, S.ModelKey, S.ModelCF = model, key, cf
		S.Yaw = 0
	end
end

-- the head comes round at K.TURN_SPEED toward the player, the idle pose breathes under it (never on Low)
function H.animateBoss(now)
	local BB = H.bossBuilder()
	if not S.Model or not BB or now - S.AnimAt < K.ANIM_GAP or H.low() then
		return
	end
	local dt = math.min(now - S.AnimAt, K.TICK)
	S.AnimAt = now
	local pos = H.rootPosition()
	local target = 0
	if pos then
		local rel = S.ModelCF:PointToObjectSpace(pos)
		target = math.max(-K.YAW_MAX, math.min(K.YAW_MAX, math.atan2(-rel.X, -rel.Z)))
	end
	local step = K.TURN_SPEED * dt
	S.Yaw = S.Yaw + math.max(-step, math.min(step, target - S.Yaw))
	BB.Animate(S.Model, "Idle", now, { LookAt = (S.ModelCF * CFrame.Angles(0, S.Yaw, 0) * CFrame.new(0, 0, -K.LOOK_AHEAD)).Position })
end

----------------------------------------------------------------------
-- the gate tag
----------------------------------------------------------------------
function H.dropTag()
	if U.Tag then
		pcall(U.Tag.Destroy, U.Tag)
	end
	U.Tag, U.TagLines = nil, nil
end

function H.buildTag(adornee)
	local gui = Instance.new("BillboardGui")
	gui.Name = "RaidGateTag"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.fromOffset(K.TAG_W, K.TAG_H)
	gui.StudsOffset = Vector3.new(0, K.TAG_OFFSET, 0)
	gui.MaxDistance = K.TAG_DISTANCE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Adornee = adornee
	-- (kit-b U9-7) a stone notice in its wood edge with the stone lip, nailed up at its top corners (was a navy rounded
	-- plate with a gold rim)
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BorderSizePixel = 0
	plate.Size = UDim2.new(1, 0, 1, 0)
	plate.Parent = gui
	CloudUI.SignBlock(plate, "Stone", { LipPx = 5 })
	SignKit.Nails(plate, { Inset = 5 })
	local lines = {}
	for i, spec in ipairs({ { "Heading", 22, INK, 6, 56 }, { "Body", 18, C.Reward, 62, 26 }, { "Heading", 18, INK, 88, 26 } }) do
		lines[i] = H.text(plate, "Line" .. i, "", spec[1], spec[2], spec[3], {
			Position = UDim2.fromOffset(8, spec[4]),
			Size = UDim2.new(1, -16, 0, spec[5]),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
	gui.Parent = H.folder()
	U.Tag, U.TagLines = gui, lines
end

function H.syncTag()
	local raid = H.raid()
	local tier = RaidGateController.Tier()
	local adornee = H.tagAdornee()
	if not raid or not tier or not adornee then
		H.dropTag()
		return
	end
	if not (U.Tag and U.Tag.Parent) then
		H.dropTag()
		H.buildTag(adornee)
	end
	U.Tag.Adornee = adornee
	U.Tag.Enabled = not H.fighting()
	U.TagLines[1].Text = H.bossName(raid) .. " - your tier: " .. tostring(tier.Id) .. " (L" .. tostring(tier.BossLevel) .. " boss)"
	local winIn = RaidGateController.WinIn()
	U.TagLines[2].Text = winIn > 0 and "You beat the boss!" or RaidGateController.RewardLine()
	local closed = type(raid.Closed) == "table" and H.left(raid.Closed[tier.Id]) or 0
	if winIn > 0 then
		U.TagLines[3].Text = "Come back in " .. H.clock(winIn)
	elseif closed > 0 then
		U.TagLines[3].Text = tostring(tier.Id) .. " boss back in " .. tostring(math.ceil(closed)) .. " s"
	else
		U.TagLines[3].Text = "Walk through to fight"
	end
end

function RaidGateController.Refresh()
	H.safe("boss", H.syncBoss)
	H.safe("tag", H.syncTag)
end

----------------------------------------------------------------------
-- the dare panel
----------------------------------------------------------------------
function H.build()
	if U.Holder then
		return
	end
	local holder = Instance.new("Frame")
	holder.Name = "Dare"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromOffset(K.PREF_W, K.PREF_H)
	holder.Visible = false
	holder.ZIndex = 3
	holder.Parent = U.Gui
	U.Holder = holder
	U.Fit = Util.Create("UIScale", { Name = "Fit", Scale = 1, Parent = holder })
	U.Dock = NeonKit.Dock(holder, U.Fit, K.PREF_W, K.PREF_H)
	local panel = CloudUI.Panel({
		Name = "DarePanel",
		Title = "Dare a higher tier",
		Closable = true,
		Skin = "Signboard", -- (kit-b U9-7) roof, navy header with the sword, wood frame, stone body
		Icon = Config.Icons.Battle,
		TitleSize = 30, -- (the prompt's words, "Dare a higher tier": at 34 px they ran 4 px past the header beside the icon on a phone;
		-- U9-7 look: 30, the band inside the frame on the dock and 12 px more clear of the X)
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		OnClose = function()
			RaidGateController.Close()
		end,
		Parent = holder,
	})
	-- (U9-7 look) a docked window's band stays inside the frame, no tails (its right tail ran off the screen edge): the
	-- header shape Index and the Food Machine wear on the same dock
	SignKit.HeaderOverhang(panel.TitleBar, false)
	U.Pop = Util.Create("UIScale", { Name = "Pop", Scale = 1, Parent = panel.Root })
	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(CloudUI.Metrics.SignPagePad, 8) -- (U9-7 look) the dock family's page inset
	list.Size = UDim2.new(1, -2 * CloudUI.Metrics.SignPagePad, 1, -16)
	list.Parent = panel.Content
	U.ListLayout = Util.Create("UIListLayout", { Padding = UDim.new(0, K.GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	U.List = list
end

function H.dare(tierId)
	RaidGateController.Close()
	TeamFaces.Ensure(function()
		local arena = H.controller("ArenaController")
		if arena and type(arena.Request) == "function" then
			arena.Request("RaidDare", tierId)
		end
	end)
end

-- (U9-7 look) the tier's stair: `n` gold steps rising left to right (the header ribbon's step motif), each on its lip
function H.steps(parent, n)
	local holder = Instance.new("Frame")
	holder.Name = "Steps"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromOffset(3 * (K.STEP + 2), 24)
	holder.LayoutOrder = 0
	holder.Parent = parent
	for j = 1, 3 do
		local lit = j <= n
		local step = Instance.new("Frame")
		step.Name = "Step" .. j
		step.BorderSizePixel = 0
		step.BackgroundColor3 = lit and SIGN.Gold or SIGN.Well
		step.AnchorPoint = Vector2.new(0, 1)
		step.Position = UDim2.new(0, (j - 1) * (K.STEP + 2), 1, 0)
		step.Size = UDim2.fromOffset(K.STEP, 6 * j + 4)
		step.Parent = holder
		local lip = Instance.new("Frame")
		lip.Name = "Lip"
		lip.BorderSizePixel = 0
		lip.BackgroundColor3 = lit and SIGN.GoldLip or SIGN.WellEdge
		lip.AnchorPoint = Vector2.new(0, 1)
		lip.Position = UDim2.new(0, 0, 1, 0)
		lip.Size = UDim2.new(1, 0, 0, 2)
		lip.Parent = step
	end
	return holder
end

function H.row(tier, order)
	-- (kit-b U9-7) a stone tile per tier; Dare is a red (risky) block, the window has no green. (U9-7 look) Two lines: the
	-- tier's rising steps and its chip, then its facts as the Raid page's tags (crown L40, sword x0.8, coin x0.7; the
	-- comma sentence wrapped on a phone). (pitch4 dare A, owner decision 23) In the form H.decide chose: the tight form's
	-- lines sit closer (head 4, facts 34, 28 tall), the Dare block as built
	local F = U.Form or H.normalForm()
	local row = Instance.new("Frame")
	row.Name = "Row_" .. tostring(tier.Id)
	row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, F.RowH)
	row.LayoutOrder = order
	row.Parent = U.RowParent or U.List
	CloudUI.SignBlock(row, "Stone", { EdgePx = 2, LipPx = 4 })
	local arena = H.controller("ArenaController")
	local rank = 0
	local BC = H.catalog()
	for i, id in ipairs(BC and BC.RaidTierOrder or {}) do
		if id == tier.Id then
			rank = i - 1
		end
	end
	local function line(name, y)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Position = UDim2.fromOffset(12, y)
		f.Size = UDim2.new(1, -(K.BUTTON_W + 32), 0, F.Tight and 28 or 30)
		f.Parent = row
		Util.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Parent = f,
		})
		return f
	end
	local head = line("Head", F.Tight and 4 or 6)
	H.steps(head, math.max(1, math.min(3, rank)))
	local facts = line("Facts", F.Tight and 34 or 40)
	if arena and type(arena.TierFacts) == "function" then
		pcall(arena.TierFacts, facts, tier, head)
	else
		H.text(facts, "Text", tostring(tier.Id) .. "  L" .. tostring(tier.BossLevel) .. "  x" .. tostring(tier.Hit) .. "  x" .. tostring(tier.Reward), "Heading", 18, INK, {
			Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	local button = CloudUI.Button({
		Name = "Dare_" .. tostring(tier.Id),
		Text = "Dare",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, -2),
		Size = UDim2.fromOffset(K.BUTTON_W, K.BUTTON_H),
		Style = "Red",
		Skin = "Sign",
		TextSize = 22,
		Parent = row,
		Callback = function()
			H.safe("dare", H.dare, tier.Id)
		end,
	})
	if U.WinClock then -- (hc-battle1) closed after a win: the block is the clock (H.tickClosed), switched off
		button:SetAttribute("Disabled", true)
		U.WinClock[#U.WinClock + 1] = button
	end
	return row
end

function H.fillRows()
	for _, child in ipairs(U.List:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local BC = H.catalog()
	local mine = RaidGateController.Tier()
	local ids = {}
	for _, id in ipairs(BC and BC.RaidTierOrder or {}) do
		if mine and BC.RaidCanDare(mine.Id, id) then
			ids[#ids + 1] = id
		end
	end
	local count = #ids
	-- (held-calls C52, pick A) one muted legend line under the intro names the chips' icons (crown Boss level, sword Boss
	-- hits, coin Rewards): ArenaController.TierLegend, the Raid page's own. The rows' form and whether the intro shows:
	-- H.decide (the intro gives way where only that lets the rows fit; pitch4 dare A: tight rows where even that does not)
	local arena = count > 0 and H.controller("ArenaController") or nil
	local legendH = (arena and type(arena.TierLegend) == "function") and (tonumber(arena.LEGEND_H) or 26) or 0
	local form, introH = H.decide(count, legendH, H.roomH())
	-- (held-calls C52 fix round 1, Opus stand-in for Fable, owner decision 16) what the layout was decided on, so a screen
	-- that turns or a window made shorter while the panel is open decides it again (H.heartbeat); (pitch4 dare A) the form
	-- too, so a turn lands on the rows a fresh open there lays out
	U.Form = form
	U.GiveWay = count > 0 and { Count = count, LegendH = legendH, Key = H.formKey(form, introH) } or nil
	if U.ListLayout then
		U.ListLayout.Padding = UDim.new(0, form.Gap)
	end
	-- (hc-battle1, owner decision 66) closed after a win: one line says so with the clock, in the intro's place, or in the legend's
	-- where the intro gave way, so no row moves. U.WinClock holds the Dare blocks that show the clock (nil = open)
	local closedLine = RaidGateController.WinIn() > 0
	U.WinClock, U.WinLine = closedLine and {} or nil, nil
	if closedLine then
		local inIntro = introH > 0
		U.WinLine = H.text(U.List, "ClosedLine", "", "Heading", 18, C.Reward, {
			Size = UDim2.new(1, 0, 0, inIntro and K.INTRO_H or legendH),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = inIntro and 0 or 1,
		})
	elseif introH > 0 then
		H.text(U.List, "Intro", count > 0 and "Winning a dare pays that tier's rewards." or "You are already at the top tier.", "Body", 18, C.Muted, {
			Size = UDim2.new(1, 0, 0, K.INTRO_H),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 0,
		})
	end
	local legendRow = nil
	if legendH > 0 and not (closedLine and introH <= 0) then
		local ok, row = pcall(arena.TierLegend, U.List, 1)
		legendRow = ok and row or nil
		legendH = legendRow and legendH or 0
	end
	-- (pitch4 dare A, the last resort: 568x320, not a gate size, decision 25) the rows in the kit's wood-bar scrolling view,
	-- which ends after the last WHOLE row (the Arena lists' wholeCards rule), 4 px for the lip's shadow
	U.RowParent = U.List
	local viewH = nil
	if form.ViewN then
		viewH = form.ViewN * form.RowH + (form.ViewN - 1) * form.Gap + 4
		local scroll = Util.Create("ScrollingFrame", {
			Name = "RowScroll",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, viewH),
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			LayoutOrder = 2,
			Parent = U.List,
		})
		SignKit.ScrollBar(scroll) -- the kit's wood bar, square ends
		Util.Create("UIPadding", { PaddingRight = UDim.new(0, K.BAR_ROOM), PaddingBottom = UDim.new(0, 4), Parent = scroll })
		Util.Create("UIListLayout", { Padding = UDim.new(0, form.Gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		U.RowParent = scroll
	end
	for i, id in ipairs(ids) do
		H.row(BC.RaidTierById(id), i + 1)
	end
	H.fitDock(count, legendH, introH, form, viewH)
	H.tickClosed()
	if legendRow and type(arena.FitLegend) == "function" then
		pcall(arena.FitLegend, legendRow) -- (its words for the dock's width: a narrow sheet drops "Boss")
	end
end

-- (hc-battle1) the clock on the panel's closed line and its Dare blocks
function H.tickClosed()
	if not U.WinClock then
		return
	end
	local left = H.clock(RaidGateController.WinIn())
	if U.WinLine then
		U.WinLine.Text = "You beat the boss! Come back in " .. left
	end
	for _, button in ipairs(U.WinClock) do
		button.Text = left
	end
end

-- (pitch4 dare A, owner decision 23) the rows as built: K.ROW_H tall, K.GAP apart
function H.normalForm()
	return { RowH = K.ROW_H, Gap = K.GAP }
end

-- (pitch4 dare A, owner decision 23; held-calls C52) the panel's form for `count` rows and a legend `legendH` tall on a
-- dock `room` design px tall: the rows as built with the intro where all of it fits; without the intro where only that
-- lets them fit (C52: with a legend); where even that does not (a Starter team on a 360-375 px tall phone) tight rows
-- (K.ROW_H_TIGHT, K.GAP_TIGHT), the intro back where it fits beside them; where even tight rows do not fit (568x320) the
-- tight rows in a scrolling view of `ViewN` whole rows. -> form, introH (0 = the intro gives way)
function H.decide(count, legendH, room)
	local form, introH = H.normalForm(), K.INTRO_H
	local function fits()
		return H.contentH(count, legendH, introH, form) <= room
	end
	if legendH > 0 and not fits() then
		introH = 0
	end
	if count > 0 and not fits() then
		form = { RowH = K.ROW_H_TIGHT, Gap = K.GAP_TIGHT, Tight = true }
		introH = K.INTRO_H
		if not fits() then
			introH = 0
		end
		if not fits() then
			-- the room under the frame (82), the list's 8 px top and bottom and the legend line (with its gap)
			local avail = room - 82 - 16 - (legendH > 0 and legendH + form.Gap or 0)
			form.ViewN = math.max(1, math.floor((avail - 4 + form.Gap) / (form.RowH + form.Gap)))
		end
	end
	return form, introH
end

-- (pitch4 dare A) what a layout was decided on, as one word: the form, the scrolling view's rows, the intro
function H.formKey(form, introH)
	return (form.Tight and "tight" or "built") .. (form.ViewN and ("/view" .. tostring(form.ViewN)) or "") .. ((introH or 0) > 0 and "/intro" or "")
end

-- (held-calls C52) the design px the panel's parts take as the list lays them out: the frame round Panel.Content (82), the
-- list's 8 px top and bottom, the intro (`introH`, 0 = none), the legend (`legendH`, 0 = none) and `count` rows, the
-- form's gap between two of them (pitch4 dare A: `form`, the rows as built where it is nil)
function H.contentH(count, legendH, introH, form)
	form = form or H.normalForm()
	local items, h = 0, 0
	for _, part in ipairs({ introH, legendH }) do
		if part > 0 then
			items, h = items + 1, h + part
		end
	end
	items, h = items + count, h + count * form.RowH
	return 82 + 8 + h + math.max(0, items - 1) * form.Gap + 8
end

-- (held-calls C52) the most design px of height the dock gives the panel on this screen (NeonKit.SideRect's own rule)
function H.roomH()
	local ok, r = pcall(NeonKit.SideRect, K.PREF_W, 100000)
	return (ok and type(r) == "table" and tonumber(r.designH)) or math.huge
end

-- (U9-7 look) the panel as tall as its rows: the frame round Panel.Content (82), the list's 8 px top and bottom, the intro
-- (`introH`; held-calls C52: 0 where it gave way), the legend line (`legendH`, with its gap) and `count` rows (at least
-- one), 14 px to spare; the dock is made again for a new height. (pitch4 dare A) In the form's row height and gap; with the
-- scrolling view (`viewH`) the panel ends 8 px under it
function H.fitDock(count, legendH, introH, form, viewH)
	form = form or H.normalForm()
	legendH = tonumber(legendH) or 0
	introH = tonumber(introH) or K.INTRO_H
	local h
	if viewH then
		h = 82 + 8 + (introH > 0 and introH + form.Gap or 0) + (legendH > 0 and legendH + form.Gap or 0) + viewH + 8
	else
		h = 82 + 8 + introH + (legendH > 0 and legendH + form.Gap or 0) + math.max(1, count) * (form.RowH + form.Gap) + 8 + 14
	end
	h = math.min(K.PREF_H, h)
	if U.DockH == h or not U.Holder then
		return
	end
	U.DockH = h
	if U.Dock and U.Dock.Disconnect then
		U.Dock.Disconnect()
	end
	U.Dock = NeonKit.Dock(U.Holder, U.Fit, K.PREF_W, h)
end

function H.onBack(_name, inputState)
	if inputState == Enum.UserInputState.Begin and S.Open then
		RaidGateController.Close()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

function H.syncBack()
	local want = S.Open == true
	if want == S.BackBound then
		return
	end
	S.BackBound = want
	if want then
		pcall(function()
			ContextActionService:BindActionAtPriority(K.BACK_ACTION, H.onBack, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		end)
	else
		pcall(function()
			ContextActionService:UnbindAction(K.BACK_ACTION)
		end)
	end
end

-- (kit-b U9-7) on a touch screen Roblox's thumbstick and jump button go while the panel is open (the jump button sat on
-- Dare_Max at 844x390) and come back as they were: MenuController keeps the one owner set, as the Arena and the Index do
function H.syncTouch()
	local want = S.Open == true and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if want == (S.TouchOff == true) then
		return
	end
	S.TouchOff = want
	local menu = H.controller("MenuController")
	if menu and type(menu.SetTouchHidden) == "function" then
		H.safe("touch", menu.SetTouchHidden, "Dare", want)
	end
end

function RaidGateController.OpenDare(prompt)
	if not initialized then
		RaidGateController.Init()
	end
	if not U.Gui or H.fighting() then
		return false
	end
	H.build()
	H.fillRows()
	-- a panel opened at the pillar closes when the player walks off
	S.At = nil
	local pillar = typeof(prompt) == "Instance" and prompt.Parent or nil
	local pos = H.rootPosition()
	if pillar and pillar:IsA("BasePart") and pos and (pos - pillar.Position).Magnitude <= K.WALK_AWAY then
		S.At = pillar
	end
	local was = S.Open
	if not was then
		for _, name in ipairs({ "MenuController", "IndexController", "FusionController", "CareController", "ArenaController", "DungeonController", "ObbyController" }) do
			local mod = H.controller(name)
			if mod and type(mod.Close) == "function" then
				pcall(mod.Close)
			end
		end
	end
	S.Open = true
	S.Token = S.Token + 1
	H.syncBack()
	H.syncTouch()
	if U.Dock and U.Dock.Refresh then
		U.Dock.Refresh()
	end
	U.Holder.Visible = true
	if not was then
		U.Pop.Scale = 0.9
		Util.Tween(U.Pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		RaidGateController.Opened:Fire("Dare")
	end
	return true
end

function RaidGateController.Close()
	if not S.Open then
		return
	end
	S.Open = false
	S.At = nil
	S.Token = S.Token + 1
	local mine = S.Token
	H.syncBack()
	H.syncTouch()
	if U.Pop then
		Util.Tween(U.Pop, 0.12, { Scale = 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(0.13, function()
		if S.Token == mine and not S.Open and U.Holder then
			U.Holder.Visible = false
			U.Pop.Scale = 1
		end
	end)
	RaidGateController.Closed:Fire("Dare")
end

function RaidGateController.IsOpen()
	return S.Open == true
end

----------------------------------------------------------------------
-- server messages + Init
----------------------------------------------------------------------
function H.onArenaState(state)
	if type(state) ~= "table" then
		return
	end
	S.Arena = state
	S.ArenaAt = os.clock()
	RaidGateController.Refresh()
end

function H.onBattleState(kind, payload)
	if kind ~= "Start" or type(payload) ~= "table" then
		return
	end
	if payload.Spectator ~= true and (payload.Side or 1) ~= 0 then
		RaidGateController.Close()
	end
	-- a fight on the real floor, seen before the next ArenaState: the fight's own boss stands there now
	local raid = H.raid()
	if raid and payload.Mode == "Raid" and type(payload.Raid) == "table" and payload.Raid.Pocket == false then
		raid.Active = true
		H.safe("boss", H.syncBoss)
	end
end

function H.heartbeat()
	local now = os.clock()
	H.safe("animate", H.animateBoss, now)
	if now < S.TickAt then
		return
	end
	S.TickAt = now + K.TICK
	H.safe("boss", H.syncBoss)
	-- (held-calls C52 fix round 1) the panel open on a screen that turned or a window made shorter (or taller): whether the
	-- intro gives way is decided again on the dock's new room, the rows laid out again (it was decided only at the open:
	-- 1280x720 -> 1280x400 left a Starter team's Max row 6 px past the panel's body until it was opened again). (pitch4 dare
	-- A, owner decision 23) The rows' form too (built, tight, the scrolling view's rows): a turn 640x360 -> 844x390 lands on
	-- the rows as built, and back on the tight rows, as a fresh open there lays them out; laid out again only when the
	-- decision changes
	-- (hc-battle1) ... and when my win clock starts or runs out with the panel open. A closed panel measures nothing
	if S.Open and U.List then
		local gw = U.GiveWay
		local turned = gw ~= nil and H.formKey(H.decide(gw.Count, gw.LegendH, H.roomH())) ~= gw.Key
		if turned or (U.WinClock ~= nil) ~= (RaidGateController.WinIn() > 0) then
			H.safe("fill", H.fillRows)
			if U.Dock and U.Dock.Refresh then
				H.safe("dock", U.Dock.Refresh)
			end
		elseif U.WinClock then
			H.safe("closed", H.tickClosed)
		end
	end
	if now >= S.TagAt then
		S.TagAt = now + K.TAG_EVERY
		H.safe("tag", H.syncTag)
	elseif U.Tag then
		U.Tag.Enabled = not H.fighting()
	end
	if S.Open and S.At then
		local pos = H.rootPosition()
		if pos and (pos - S.At.Position).Magnitude > K.WALK_AWAY then
			RaidGateController.Close()
		end
	end
end

function RaidGateController.Init()
	if initialized then
		return
	end
	initialized = true
	LocalPlayer = Players.LocalPlayer
	pcall(State.Init)
	U.Gui = CloudUI.NewScreenGui("NimbusRaidGate", K.DISPLAY_ORDER)
	local conns = S.Conns
	conns[#conns + 1] = State.Changed:Connect(function()
		S.Tier = nil
		RaidGateController.Refresh()
	end)
	conns[#conns + 1] = UserInputService.InputBegan:Connect(function(input)
		if S.Open and input.KeyCode == Enum.KeyCode.Escape then
			RaidGateController.Close()
		end
	end)
	conns[#conns + 1] = RunService.Heartbeat:Connect(H.heartbeat)
	task.spawn(function()
		local okArena, arenaRemote = pcall(Remotes.Get, "ArenaState")
		if okArena and arenaRemote and initialized then
			conns[#conns + 1] = arenaRemote.OnClientEvent:Connect(function(state)
				H.safe("ArenaState", H.onArenaState, state)
			end)
		end
		local okBattle, battleRemote = pcall(Remotes.Get, "BattleState")
		if okBattle and battleRemote and initialized then
			conns[#conns + 1] = battleRemote.OnClientEvent:Connect(function(kind, payload)
				H.safe("BattleState", H.onBattleState, kind, payload)
			end)
		end
	end)
	-- one side panel at a time
	task.defer(function()
		for _, spec in ipairs({ { "MenuController", "WindowOpened" }, { "IndexController", "Opened" }, { "FusionController", "Opened" }, { "CareController", "Opened" },
			{ "ArenaController", "Opened" }, { "DungeonController", "Opened" }, { "ObbyController", "Opened" } }) do
			local mod = H.controller(spec[1])
			local signal = mod and mod[spec[2]]
			if type(signal) == "table" and type(signal.Connect) == "function" then
				conns[#conns + 1] = signal:Connect(function(windowId)
					if windowId ~= "Dare" then
						RaidGateController.Close()
					end
				end)
			end
		end
	end)
end

function RaidGateController.Stop()
	RaidGateController.Close()
	for _, conn in ipairs(S.Conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	S.Conns = {}
	H.dropModel()
	H.dropTag()
	if U.Folder then
		pcall(U.Folder.Destroy, U.Folder)
	end
	if U.Gui then
		pcall(U.Gui.Destroy, U.Gui)
	end
	U = {}
	S.Arena, S.Tier = nil, nil
	initialized = false
end

return RaidGateController
