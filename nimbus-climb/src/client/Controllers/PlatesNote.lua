-- PlatesNote (client; owner decision 82): the buy plates on the home plots are gone, the Home window upgrades. A player who
-- had a home with plates gets ONE toast about it, ONE time ever.
--
-- The server decides who (DataService.OwesPlatesNote) and says so with the player attribute PlatesNote. While it is set
-- this waits for a calm moment (Calm below, CALM seconds on end), shows the toast through NotifyController (its look, queue
-- and phone rules), and reports TutorialEvent "PlatesNote" once it has been on the screen for READ calm seconds: only then
-- does the save say it was shown. Left, or broken off by a fight or a window before that: not reported, so it comes again
-- at the next calm moment or the next visit. After the report the toast never comes twice; the report itself is sent
-- again while the server has not taken the attribute away.
--
-- Plain Lua 5.1-compatible syntax only. Idle (one attribute signal) for everybody who is owed nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiGate = require(script.Parent.Parent:WaitForChild("UiGate"))
local NotifyController = require(script.Parent:WaitForChild("NotifyController"))
local TutorialController = require(script.Parent:WaitForChild("TutorialController"))

local PlatesNote = {}

-- the answer of another controller's `fn`, or nil (looked up only while a note is owed; a build may not have that controller)
local function ask(name, fn)
	local module = script.Parent:FindFirstChild(name)
	local ok, answer = pcall(function()
		return module and require(module)[fn]()
	end)
	return ok and answer or nil
end

local TEXT = "Upgrade your home from the Home button" -- the owner's words
local SECONDS = 8 -- the longest a toast shows
local CALM = 4 -- calm seconds before it comes
local READ = 2 -- calm seconds on the screen that count as shown
local TICK = 0.5
local RESEND = 5

local LocalPlayer = Players.LocalPlayer
local running = false

local function owed()
	return LocalPlayer:GetAttribute(Config.Attr.PlatesNote) == true
end

-- not the title screen, a match, a fight (mine or one I watch), a run, a raid, the podium, the tutorial, an open window or a
-- result card (a fight's, a dungeon run's and a match's stay up after InBattle / InMatch have gone)
local function calm()
	if not UiGate.HasPlayed() or NotifyController.IsHeld() or LocalPlayer:GetAttribute(Config.Attr.InMatch) == true
		or LocalPlayer:GetAttribute(Config.Attr.InBattle) ~= nil or LocalPlayer:GetAttribute(Config.Attr.OnPodium) == true then
		return false
	end
	local humanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	local tutorial = TutorialController.GetState()
	if not tutorial or not tutorial.Done or TutorialController.WindowCovering() then
		return false
	end
	if ask("BattleController", "GetBattle") or ask("BattleController", "IsOpen") or ask("DungeonController", "EndShown") then
		return false
	end
	local gui = LocalPlayer.PlayerGui:FindFirstChild("NimbusNotify")
	return gui ~= nil and (tonumber(gui:GetAttribute("ResultCardLeft")) or 0) <= 0
end

local function run()
	local quiet, read, reported = 0, 0, nil
	while owed() do
		local toasts, since = NotifyController.Live(TEXT)
		if reported then
			if os.clock() - reported >= RESEND then
				reported = os.clock()
				Remotes.Get("TutorialEvent"):FireServer("PlatesNote")
			end
		elseif not calm() then
			quiet, read = 0, 0
		elseif since then
			read = read + TICK
			if read > READ then
				reported = os.clock()
				Remotes.Get("TutorialEvent"):FireServer("PlatesNote")
			end
		elseif toasts > 0 then
			quiet, read = 0, 0 -- (another toast first: this one never pushes it away)
		else
			quiet, read = quiet + TICK, 0
			if quiet > CALM then
				quiet = 0
				NotifyController.Toast(TEXT, "info", SECONDS)
			end
		end
		task.wait(TICK)
	end
end

local function start()
	if running or not owed() then
		return
	end
	running = true
	local ok, err = pcall(run)
	running = false
	if not ok then
		warn("[PlatesNote] " .. tostring(err))
	end
end

function PlatesNote.Init()
	LocalPlayer:GetAttributeChangedSignal(Config.Attr.PlatesNote):Connect(start)
	start()
end

return PlatesNote
