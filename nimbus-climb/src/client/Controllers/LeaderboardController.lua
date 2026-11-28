-- LeaderboardController (client, lobby-shop Task 24; spec 5.10 "Client", pages per section 15): the lobby board's face.
--
--   LeaderboardController.Init()
--   LeaderboardController.Page() -> stat         the page on the board ("Trophies" | "Pets" | "Ring": Config.Leaderboard.Pages)
--   LeaderboardController.SetPage(stat)          the tap path: shows that page and restarts the turn count
--   LeaderboardController.State() -> payload | nil   the last LeaderboardState (nil before the first)
--
-- A SurfaceGui "LobbyLeaderboard" in the PlayerGui (so its tabs take taps) adorned to the Face of the workspace model
-- LobbyLeaderboard (server/Services/LobbyBoardBuilder tags that Face Config.Tags.LeaderboardFace; found through
-- CollectionService: at Init and whenever a tagged Face arrives, so a rebuilt or streamed-in board re-adorns the same
-- SurfaceGui; the newest board wins; review round 1: no handler on every instance added to the workspace). It is built
-- when the first board is found, so a world without the board gets no SurfaceGui. Face Front,
-- PixelsPerStud 50: the 16 x 13 stud face is an 800 x 650 px canvas (CanvasSize says the same for tools; Roblox ignores
-- it under PixelsPerStud), MaxDistance 80, ResetOnSpawn false, LightInfluence 0. Layout (the pitch mock-up boardA):
--   (world signs kit-b, audit item 19: the navy gradient board with round badges went) the Board is the GuideBoard's
--   stone card ("THE GATES", LobbyBuilder): WorldTag.Block, a 6 px mitred wood edge and an 8 px lip, inset by its edge so
--   the canvas keeps it (788 x 638 at 6, 6); every text in the kit's brown ink, no outline; square, no corner, no gradient.
--   Board > IconL / IconR (the page's glyph), Title (50 px, Config.Leaderboard.Titles[stat]), Tabs > Tab_<stat> (one
--   TextButton per page, its Label: a stone block, the shown page's gold), Scope ("All players . all time" / "This
--   server only"), Rows > Row1..10 (38 px each, flat bands: Rank block, Head 34 px headshot in a square well with a
--   mitred wood edge, Name, Value; ranks 1-3 gold, silver, bronze blocks; my own row the selected gold), YouRow
--   ("You . 1,240 . #37" / "You . 1,240 . not in the top 100" / "You . ..." while my value is unknown), Footer
--   ("New scores in m:ss . next page in 0:ss, or tap a tab", from NextAt on workspace:GetServerTimeNow(); held-calls
--   C56: each clock named, was "Refreshes in m:ss . tap a tab, or it turns in 0:ss"), Status
--   ("Loading scores..." before the first state / "No scores yet. Be the first!" for an empty page).
-- Every text is at least 30 px (0.6 stud: the project's world-text floor); values have commas, Theme.ShortNumber from 1e6.
-- The page turns by itself every Config.Leaderboard.TurnSeconds; a tap (SetPage) restarts that count. One 4 Hz task
-- turns the page, counts the footer down and drops a Face that left the workspace for any tagged one still there (no
-- Heartbeat).
-- Headshots: Players:GetUserThumbnailAsync(id, HeadShot, Size48x48) in a deferred pcall'd task, cached per user for the
-- session (a failed one stays blank: the square well shows). The client sends nothing.
-- Plain Lua 5.1-compatible syntax only. All text goes through Theme roles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WorldTag = require(Shared:WaitForChild("WorldTag")) -- (world signs kit-b) the stone card, its blocks and ink

local Client = script.Parent.Parent
local NeonKit = require(Client:WaitForChild("UI"):WaitForChild("NeonKit"))

local LocalPlayer = Players.LocalPlayer

local LeaderboardController = {}

local rgb = Color3.fromRGB
local Sign = Theme.Sign
-- (world signs kit-b) the board's layout is px INSIDE the stone card (the Board, inset by its wood edge EDGE): IW x IH,
-- the bottom LIP px of it the card's lip (no text over it). Every text keeps its old px (the 30 px floor)
local K = {
	MODEL = "LobbyLeaderboard", -- the workspace board model and the PlayerGui SurfaceGui
	PPS = 50, -- px per stud: 16 x 13 studs -> 800 x 650 px
	W = 800,
	H = 650,
	EDGE = 6, -- the card's mitred wood edge (drawn outside the Board: the Board is inset by it) ...
	LIP = 8, -- ... and its lip (the GuideBoard's 6 / 8)
	IW = 788, -- the Board: W - 2 x EDGE ...
	IH = 638, -- ... H - 2 x EDGE
	MAX_DISTANCE = 80,
	PAD = 14,
	TITLE_Y = 0, TITLE_H = 56, TITLE_TEXT = 50, ICON = 44, ICON_BOX = 56,
	TABS_Y = 60, TABS_H = 44, TAB_GAP = 10,
	SCOPE_Y = 106, SCOPE_H = 34,
	ROWS_Y = 142, ROW_H = 38, ROWS = 10,
	BADGE = 34, -- the rank block and the headshot well (px)
	BLOCK_EDGE = 2, -- a tab's, a rank block's, the head well's and the You row's mitred wood edge ...
	BLOCK_LIP = 4, -- ... a tab's and the You row's lip
	RANK_LIP = 3, -- a rank block's lip
	NAME_X = 90, NAME_W = 440, VALUE_W = 220,
	YOU_Y = 524, YOU_H = 40,
	FOOT_Y = 568, FOOT_H = 62, -- (ends at IH - LIP)
	TEXT = 30, -- the floor: every text on the board
	VALUE_TEXT = 32,
	STATUS_TEXT = 32,
	SHORT_FROM = 1e6, -- Theme.ShortNumber from here, commas below
	TICK = 0.25,
	HEAD_CACHE = 200, -- headshots kept before the cache starts over
	ICONS = { Trophies = "trophy", Pets = "Pets", Ring = "Ring" }, -- NeonKit icon ids / PixelIcon names (trophy, paw, crown)
	ICON_INK = { Trophies = Sign.GoldLip, Pets = Sign.Wood, Ring = Sign.GoldLip }, -- their colour on the stone
	MEDALS = { rgb(255, 201, 60), rgb(217, 224, 238), rgb(224, 149, 90) }, -- the rank blocks' faces (lip: WorldTag.LipOf)
	INK = Sign.Text,
	MUTED = Sign.TextMuted,
	BAND = Sign.Well, -- every other row's flat band (the rest show the stone)
	ME = Sign.Selected, -- my own row and the You row: the kit's selected gold
	ME_LIP = Sign.GoldLip,
	TAB_ON = Sign.Gold, TAB_ON_LIP = Sign.GoldLip,
	TAB_OFF = Sign.Tile, TAB_OFF_LIP = Sign.StoneLip,
	RANK = Sign.Tile, -- a rank block under 4th
	HEAD_BG = Sign.PetWell, -- the headshot's well (shows while the headshot loads, or when it failed)
}
LeaderboardController.K = K

local S = {
	Gui = nil, -- the SurfaceGui (built at the first board)
	Face = nil, -- the adorned Face part
	Ui = nil, -- { Board, Title, IconL, IconR, Tabs = { [stat] = button }, Scope, Rows = { { Frame, Rank, Head, Name, Value, UserId } }, RowsFrame, You, Footer, Status }
	State = nil, -- the last LeaderboardState
	Page = nil,
	TurnAt = 0, -- os.clock() of the next turn
	Icon = nil, -- the page whose glyph the title shows
	Heads = {}, -- [userId] = content | "" (failed) | false (asking)
	HeadCount = 0,
	Warned = {},
	Started = false,
}
LeaderboardController._S = S

local function safe(key, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not S.Warned[key] then
		S.Warned[key] = true
		warn("[LeaderboardController] " .. key .. ": " .. tostring(err))
	end
	return ok
end

local function cfg()
	return type(Config.Leaderboard) == "table" and Config.Leaderboard or {}
end

local function pages()
	local list = cfg().Pages
	return type(list) == "table" and list or {}
end

local function turnSeconds()
	return math.max(1, tonumber(cfg().TurnSeconds) or 15)
end

-- "m:ss", counted up to the next whole second (a millisecond of slack: 138.4 - 123.4 is 15.000000000000014, not 16 s)
local function mmss(seconds)
	local s = math.max(0, math.ceil((tonumber(seconds) or 0) - 0.001))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- kit-b U6: every board text sits on the board, a row or a tab, so it reads by contrast (no classic stroke any more);
-- (world signs kit-b) WorldTag.Text: the kit's brown ink on the stone, no outline, never scaled
local function label(parent, name, text, role, size, props)
	props = props or {}
	local color = props.TextColor3 or K.INK
	props.TextColor3 = nil
	return WorldTag.Text(parent, name, text, role, size, color, props)
end

local function frame(parent, name, pos, size, color, alpha)
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color or Theme.Colors.White
	f.BackgroundTransparency = alpha or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

----------------------------------------------------------------------
-- the face
----------------------------------------------------------------------
local function setIcons(stat)
	local ui = S.Ui
	if not ui or S.Icon == stat then
		return
	end
	S.Icon = stat
	for _, holder in ipairs({ ui.IconL, ui.IconR }) do
		holder:ClearAllChildren()
		local icon = NeonKit.Icon(holder, K.ICONS[stat] or "Stats", K.ICON)
		-- (world signs kit-b) a pixel icon follows its host's text colour (white by default: lost on the stone)
		if typeof(icon) == "Instance" and (icon:IsA("TextLabel") or icon:IsA("TextButton")) then
			icon.TextColor3 = K.ICON_INK[stat] or K.INK
		end
	end
end

-- a mitred wood edge round a square well (the head well: a headshot fills it, so no lip over the picture)
local function woodEdge(obj, px)
	local edge = Instance.new("UIStroke")
	edge.Name = "SignEdge"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	edge.Color = Sign.Wood
	edge.Thickness = px
	edge.Transparency = 0
	edge.Parent = obj
	return edge
end

-- a row: a flat square band (every other one the Well, my own the selected gold: render), the rank block (a medal's
-- face on its LipOf lip for ranks 1-3, a stone Tile below), the headshot's square well, the name and the value in ink
local function buildRow(parent, i)
	local rowW = K.IW - 20
	local row = frame(parent, "Row" .. i, UDim2.fromOffset(10, (i - 1) * K.ROW_H + 1), UDim2.fromOffset(rowW, K.ROW_H - 2), K.BAND, 1)
	local medal = K.MEDALS[i]
	local rank = label(row, "Rank", tostring(i), "Display", K.TEXT, {
		Position = UDim2.fromOffset(6, 1), Size = UDim2.fromOffset(K.BADGE, K.BADGE), ZIndex = 2,
	})
	WorldTag.Block(rank, medal or K.RANK, medal and WorldTag.LipOf(medal) or Sign.StoneLip, Sign.Wood, K.BLOCK_EDGE, K.RANK_LIP)
	local head = Instance.new("ImageLabel")
	head.Name = "Head"
	head.Position = UDim2.fromOffset(12 + K.BADGE, 1)
	head.Size = UDim2.fromOffset(K.BADGE, K.BADGE)
	head.BackgroundColor3 = K.HEAD_BG
	head.BackgroundTransparency = 0
	head.BorderSizePixel = 0
	head.Image = ""
	head.ScaleType = Enum.ScaleType.Crop -- (the square headshot fills the square well)
	head.ZIndex = 2
	woodEdge(head, K.BLOCK_EDGE)
	head.Parent = row
	local name = label(row, "Name", "", "Body", K.TEXT, {
		Position = UDim2.fromOffset(K.NAME_X, 0), Size = UDim2.fromOffset(K.NAME_W, K.ROW_H - 2),
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local value = label(row, "Value", "", "Display", K.VALUE_TEXT, {
		Position = UDim2.fromOffset(rowW - 12 - K.VALUE_W, 0), Size = UDim2.fromOffset(K.VALUE_W, K.ROW_H - 2),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	return { Frame = row, Rank = rank, Head = head, Name = name, Value = value, UserId = nil }
end

local function build()
	local gui = Instance.new("SurfaceGui")
	gui.Name = K.MODEL
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = K.PPS
	gui.CanvasSize = Vector2.new(K.W, K.H)
	pcall(function()
		gui.MaxDistance = K.MAX_DISTANCE -- (a pcall: the board still builds where the engine lacks the member)
	end)
	gui.ResetOnSpawn = false
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local ui = { Tabs = {}, Rows = {} }
	-- (world signs kit-b) the GuideBoard's stone card: inset by its 6 px wood edge (drawn outside it) so the canvas keeps
	-- the edge whole; its 8 px lip along the bottom
	local board = frame(gui, "Board", UDim2.fromOffset(K.EDGE, K.EDGE), UDim2.fromOffset(K.IW, K.IH), Sign.Stone, 0)
	WorldTag.Block(board, Sign.Stone, Sign.StoneLip, Sign.Wood, K.EDGE, K.LIP)
	ui.Board = board

	ui.IconL = frame(board, "IconL", UDim2.fromOffset(K.PAD, K.TITLE_Y), UDim2.fromOffset(K.ICON_BOX, K.ICON_BOX), nil, 1)
	ui.IconR = frame(board, "IconR", UDim2.fromOffset(K.IW - K.PAD - K.ICON_BOX, K.TITLE_Y), UDim2.fromOffset(K.ICON_BOX, K.ICON_BOX), nil, 1)
	ui.Title = label(board, "Title", "", "Heading", K.TITLE_TEXT, {
		Position = UDim2.fromOffset(K.PAD + K.ICON_BOX + 8, K.TITLE_Y), Size = UDim2.fromOffset(K.IW - 2 * (K.PAD + K.ICON_BOX + 8), K.TITLE_H),
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- the page tabs: stone blocks in a mitred wood edge on their lip, the shown page's gold (render)
	local tabs = frame(board, "Tabs", UDim2.fromOffset(K.PAD, K.TABS_Y), UDim2.fromOffset(K.IW - 2 * K.PAD, K.TABS_H), nil, 1)
	local list = pages()
	local n = math.max(1, #list)
	local tw = math.floor((K.IW - 2 * K.PAD - (n - 1) * K.TAB_GAP) / n)
	for i, stat in ipairs(list) do
		local b = Instance.new("TextButton")
		b.Name = "Tab_" .. stat
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.Position = UDim2.fromOffset((i - 1) * (tw + K.TAB_GAP), 0)
		b.Size = UDim2.fromOffset(tw, K.TABS_H)
		b.Text = tostring((type(cfg().Labels) == "table" and cfg().Labels[stat]) or stat)
		Theme.Style(b, "Button", { Size = K.TEXT, Color = K.INK })
		WorldTag.Block(b, K.TAB_OFF, K.TAB_OFF_LIP, Sign.Wood, K.BLOCK_EDGE, K.BLOCK_LIP)
		b.Parent = tabs
		b.Activated:Connect(function()
			safe("tap", LeaderboardController.SetPage, stat)
		end)
		ui.Tabs[stat] = b
	end

	ui.Scope = label(board, "Scope", "", "Body", K.TEXT, {
		Position = UDim2.fromOffset(K.PAD, K.SCOPE_Y), Size = UDim2.fromOffset(K.IW - 2 * K.PAD, K.SCOPE_H), TextColor3 = K.MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	ui.RowsFrame = frame(board, "Rows", UDim2.fromOffset(0, K.ROWS_Y), UDim2.fromOffset(K.IW, K.ROWS * K.ROW_H), nil, 1)
	for i = 1, K.ROWS do
		ui.Rows[i] = buildRow(ui.RowsFrame, i)
	end
	ui.Status = label(board, "Status", "", "Heading", K.STATUS_TEXT, {
		Position = UDim2.fromOffset(K.PAD, K.ROWS_Y), Size = UDim2.fromOffset(K.IW - 2 * K.PAD, K.ROWS * K.ROW_H), TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	-- my line: the selected gold block (a mitred wood edge, its GoldLip lip); its side padding pads the lip too, so the
	-- lip reaches back out by it (flush on the edge)
	ui.You = label(board, "YouRow", "", "Heading", K.TEXT, {
		Position = UDim2.fromOffset(10, K.YOU_Y), Size = UDim2.fromOffset(K.IW - 20, K.YOU_H), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local _, youLip = WorldTag.Block(ui.You, K.ME, K.ME_LIP, Sign.Wood, K.BLOCK_EDGE, K.BLOCK_LIP)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = ui.You
	youLip.Position = UDim2.new(0, -14, 1, 0)
	youLip.Size = UDim2.new(1, 28, 0, K.BLOCK_LIP)
	ui.Footer = label(board, "Footer", "", "Body", K.TEXT, {
		Position = UDim2.fromOffset(K.PAD, K.FOOT_Y), Size = UDim2.fromOffset(K.IW - 2 * K.PAD, K.FOOT_H), TextColor3 = K.MUTED, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	S.Gui, S.Ui, S.Icon = gui, ui, nil
	gui.Parent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

----------------------------------------------------------------------
-- headshots
----------------------------------------------------------------------
local applyHeads

-- the cached headshot of a user ("" until it arrives or when it failed); asks once per user, in a deferred task
local function headOf(userId)
	local h = S.Heads[userId]
	if type(h) == "string" then
		return h
	end
	if h == nil and type(userId) == "number" and userId > 0 then
		if S.HeadCount >= K.HEAD_CACHE then
			S.Heads, S.HeadCount = {}, 0
		end
		local heads = S.Heads
		heads[userId] = false
		S.HeadCount = S.HeadCount + 1
		task.defer(function()
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			end)
			heads[userId] = (ok and type(content) == "string") and content or ""
			safe("heads", applyHeads)
		end)
	end
	return ""
end

applyHeads = function()
	for _, r in ipairs(S.Ui and S.Ui.Rows or {}) do
		local image = r.UserId and headOf(r.UserId) or ""
		if r.Head.Image ~= image then
			r.Head.Image = image
		end
	end
end

----------------------------------------------------------------------
-- rendering
----------------------------------------------------------------------
local function footer()
	local ui = S.Ui
	if not ui then
		return
	end
	-- (held-calls C56) each clock named: the scores' refresh and the page turn
	local turn = "next page in " .. mmss(S.TurnAt - os.clock()) .. ", or tap a tab"
	local nextAt = S.State and tonumber(S.State.NextAt)
	local text
	if not nextAt then
		text = "Next page in " .. mmss(S.TurnAt - os.clock()) .. ", or tap a tab"
	elseif nextAt - Workspace:GetServerTimeNow() > 0 then
		text = "New scores in " .. mmss(nextAt - Workspace:GetServerTimeNow()) .. " \194\183 " .. turn
	else
		text = "Refreshing... \194\183 " .. turn
	end
	if ui.Footer.Text ~= text then
		ui.Footer.Text = text
	end
end

local function render()
	local ui = S.Ui
	if not ui then
		return
	end
	local stat = LeaderboardController.Page()
	local c = cfg()
	ui.Title.Text = tostring((type(c.Titles) == "table" and c.Titles[stat]) or string.upper(tostring(stat)))
	setIcons(stat)
	for key, b in pairs(ui.Tabs) do
		local on = key == stat
		b.BackgroundColor3 = on and K.TAB_ON or K.TAB_OFF
		local lip = b:FindFirstChild("Lip")
		if lip then
			lip.BackgroundColor3 = on and K.TAB_ON_LIP or K.TAB_OFF_LIP
		end
		b.TextColor3 = K.INK
	end
	local state = S.State
	ui.Scope.Text = (state and state.Scope == "Server") and "This server only" or "All players \194\183 all time"
	local data = state and type(state.Stats) == "table" and state.Stats[stat] or nil
	local top = type(data) == "table" and type(data.Top) == "table" and data.Top or {}
	local me = LocalPlayer and LocalPlayer.UserId
	for i, r in ipairs(ui.Rows) do
		local e = type(top[i]) == "table" and top[i] or nil
		r.Frame.Visible = e ~= nil
		r.UserId = e and tonumber(e.UserId) or nil
		if e then
			r.Name.Text = tostring(e.Name or "Player")
			r.Value.Text = Theme.ShortNumber(tonumber(e.Value) or 0, K.SHORT_FROM)
			-- flat square bands: my own row the selected gold, every other row the Well, the rest the card's stone
			local mine = r.UserId ~= nil and r.UserId == me
			r.Frame.BackgroundColor3 = mine and K.ME or K.BAND
			r.Frame.BackgroundTransparency = (mine or i % 2 == 1) and 0 or 1
		end
	end
	applyHeads()
	ui.Status.Text = (state == nil) and "Loading scores..." or "No scores yet. Be the first!"
	ui.Status.Visible = state == nil or type(top[1]) ~= "table"
	ui.RowsFrame.Visible = not ui.Status.Visible
	local you = type(data) == "table" and type(data.You) == "table" and data.You or {}
	local value, rank = tonumber(you.Value), tonumber(you.Rank)
	if not value then
		ui.You.Text = "You \194\183 ..."
	elseif rank then
		ui.You.Text = "You \194\183 " .. Theme.ShortNumber(value, K.SHORT_FROM) .. " \194\183 #" .. math.floor(rank)
	else
		ui.You.Text = "You \194\183 " .. Theme.ShortNumber(value, K.SHORT_FROM) .. " \194\183 not in the top " .. tostring(tonumber(c.ReadSize) or 100)
	end
	footer()
end

----------------------------------------------------------------------
-- the board in the workspace
----------------------------------------------------------------------
local function valid(face)
	return face ~= nil and face.Parent ~= nil and face:IsDescendantOf(Workspace)
end

local function adopt(face)
	if not (face and face:IsA("BasePart") and face:IsDescendantOf(Workspace)) then
		return
	end
	S.Face = face
	if not S.Gui then
		build()
		render()
	end
	S.Gui.Adornee = face
end

-- the board's Face carries Config.Tags.LeaderboardFace (LobbyBoardBuilder; review round 1: a CollectionService tag, not
-- a handler on every instance added to the workspace): a tagged Face arriving (a rebuild, streaming) is adopted, the
-- newest board wins; a Face that left is replaced by any tagged Face still in the workspace (the tick)
local function faceTag()
	return type(Config.Tags) == "table" and Config.Tags.LeaderboardFace or "NC_LeaderboardFace"
end

local function adoptAnyTagged()
	local tagged = game:GetService("CollectionService"):GetTagged(faceTag())
	for i = #tagged, 1, -1 do
		if valid(tagged[i]) and tagged[i]:IsA("BasePart") then
			adopt(tagged[i])
			return
		end
	end
end

local function tick()
	if S.Face and not valid(S.Face) then
		S.Face = nil
		if S.Gui then
			S.Gui.Adornee = nil
		end
		safe("find", adoptAnyTagged)
	end
	if S.Gui and not S.Gui.Parent then
		S.Gui.Parent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end
	local list = pages()
	if #list > 1 and os.clock() >= S.TurnAt then
		local cur = LeaderboardController.Page()
		local idx = 1
		for i, stat in ipairs(list) do
			if stat == cur then
				idx = i
			end
		end
		S.Page = list[idx % #list + 1]
		S.TurnAt = os.clock() + turnSeconds()
		render()
	else
		footer()
	end
end

----------------------------------------------------------------------
-- public
----------------------------------------------------------------------
function LeaderboardController.Page()
	local list = pages()
	for _, stat in ipairs(list) do
		if stat == S.Page then
			return stat
		end
	end
	return list[1]
end

function LeaderboardController.SetPage(stat)
	for _, s in ipairs(pages()) do
		if s == stat then
			S.Page = stat
			S.TurnAt = os.clock() + turnSeconds()
			render()
			return
		end
	end
end

function LeaderboardController.State()
	return S.State
end

function LeaderboardController.Init()
	if S.Started then
		return
	end
	S.Started = true
	S.Page = pages()[1]
	S.TurnAt = os.clock() + turnSeconds()
	game:GetService("CollectionService"):GetInstanceAddedSignal(faceTag()):Connect(function(inst)
		safe("added", adopt, inst)
	end)
	safe("find", adoptAnyTagged)
	task.spawn(function()
		local ok, remote = pcall(Remotes.Get, "LeaderboardState")
		if ok and remote then
			remote.OnClientEvent:Connect(function(state)
				if type(state) == "table" then
					S.State = state
					safe("render", render)
				end
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(K.TICK)
			safe("tick", tick)
		end
	end)
end

return LeaderboardController
