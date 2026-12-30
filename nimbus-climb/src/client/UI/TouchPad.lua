-- TouchPad (client UI, hc-hud3): Roblox's own touch controls, read once for everybody. Every key of ours at the right thumb
-- hangs on the real jump button.
--
--   TouchPad.Jump()    -> { X0, Y0, X1, Y1, CX, CY, Size, Measured }   the jump button (screen px)
--   TouchPad.Stick()   -> { X0, Y0, X1, Y1 }   the zone the thumbstick's thumb roams (screen px)
--   TouchPad.Scale()   -> 1, or 1.25 beside the big jump button of a tablet
--   TouchPad.Even(px)  -> px x Scale(), as whole even px (a key's drawn disc); TouchPad.Tap(px) the same, rounded up
--   TouchPad.Spots({ Fight, Helpers, Cheer, Back }) -> { [key] = { CX, CY, D, Tap } }   the ring of keys (screen px):
--       DASH and RUN always; Fight: ATTACK; Helpers 0..2: H1, H2; Cheer: CHEER; Back: BACK
--   TouchPad.Changed   Util.Signal: the jump button moved (the keys lay out again)
--   TouchPad.Hold(id, input | true | false)   a finger is on a key: no move meanwhile (its input object: a finger that was
--                      lifted unheard holds nothing)
--
-- The button is PlayerGui.TouchGui.TouchControlFrame.JumpButton. It comes late, goes for a gamepad or a docked window, and a
-- custom scheme may have none: the last good box is kept, and before there is one the box Roblox uses on that screen size.
-- Plain Lua 5.1-compatible syntax only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))

local TouchPad = { Changed = Util.Signal() }

local SMALL = 500 -- Roblox's controls are the small ones when the screen's smaller side is at most this
local SETTLE = 0.3 -- a new box counts when it stayed the same this long
local S = { Box = nil, View = "", Holds = {} } -- Box: the last good box, View: the screen it was read on
local watching = false

local function viewport()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize
	if v and v.X >= 2 and v.Y >= 2 then
		return v
	end
	return Vector2.new(1920, 1080)
end

local function boxOf(x, y, w, h, measured)
	return { X0 = x, Y0 = y, X1 = x + w, Y1 = y + h, CX = x + w / 2, CY = y + h / 2, Size = w, Measured = measured }
end

-- Roblox's PlayerModule (ControlModule/TouchJump: ResizeJumpButton) places it so in its frame, which starts under the top
-- bar: 70 px when the frame's smaller side is 500 or less, its left edge at W - (1.5 x 70 - 10), 20 px off the foot; else
-- 120 px at W - (1.5 x 120 - 10), its top 1.75 x 120 over the foot
local function fallback(v)
	local top = 0
	pcall(function()
		top = GuiService:GetGuiInset().Y
	end)
	local j = math.min(v.X, v.Y - top) <= SMALL and 70 or 120
	return boxOf(v.X - (1.5 * j - 10), v.Y - (j == 70 and 90 or 210), j, j, false)
end

local function button()
	local lp = Players.LocalPlayer
	local cur = lp and lp:FindFirstChildOfClass("PlayerGui")
	for _, name in ipairs({ "TouchGui", "TouchControlFrame", "JumpButton" }) do
		cur = cur and cur:FindFirstChild(name)
	end
	return cur and cur:IsA("GuiObject") and cur or nil
end

-- the real button's box when it shows and stands where a jump button can stand
local function read(v)
	local b = button()
	local gui = b and b:FindFirstAncestorOfClass("ScreenGui")
	if not (gui and gui.Enabled and b.Visible and b.Parent.Visible) then
		return nil
	end
	local dy = 0
	if not gui.IgnoreGuiInset then
		pcall(function()
			dy = GuiService:GetGuiInset().Y
		end)
	end
	local p, s = b.AbsolutePosition, b.AbsoluteSize
	local got = boxOf(p.X, p.Y + dy, s.X, s.Y, true)
	local size = s.X
	if size < 50 or size > 160 or math.abs(s.X - s.Y) > 4
		or got.CX < v.X - 2.2 * size or got.CX > v.X - 0.5 * size - 4
		or got.CY < v.Y - 2.6 * size or got.CY > v.Y - 0.5 * size - 4 then
		return nil
	end
	return got
end

local function same(a, b)
	return a ~= nil and b ~= nil and math.abs(a.X0 - b.X0) < 2 and math.abs(a.Y0 - b.Y0) < 2 and math.abs(a.Size - b.Size) < 2
end

local function viewKey(v)
	return v.X .. "x" .. v.Y
end

local function held()
	for id, input in pairs(S.Holds) do
		local ok, s = pcall(function()
			return input ~= true and input.UserInputState
		end)
		if ok and (s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel) then
			S.Holds[id] = nil
		end
	end
	return next(S.Holds) ~= nil
end

-- takes the button's box once it has stood still
local function look()
	local v = viewport()
	local got = read(v)
	if not got or (S.View == viewKey(v) and same(got, S.Box)) then
		return
	end
	-- (a fight's HUD asks ten times a second: a wait that already runs for this box goes on, it does not start anew)
	if S.Want == viewKey(v) and same(got, S.WantBox) then
		return
	end
	S.Want, S.WantBox = viewKey(v), got
	S.Serial = (S.Serial or 0) + 1
	local mine = S.Serial
	task.delay(SETTLE, function()
		if S.Serial ~= mine then
			return
		end
		S.Want, S.WantBox = nil, nil
		local now, view = read(viewport()), viewKey(viewport())
		if not same(now, got) or held() then
			look()
			return
		end
		local was = TouchPad.Jump()
		S.Box, S.View = now, view
		if not same(was, now) then
			TouchPad.Changed:Fire()
		end
	end)
end

-- the button's gui comes and goes with the character: heard, never polled
local function watch()
	if watching then
		return
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	watching = true
	local seen = setmetatable({}, { __mode = "k" })
	local function hook()
		local b = button()
		if b and not seen[b] then
			seen[b] = true
			for _, prop in ipairs({ "AbsolutePosition", "AbsoluteSize", "Visible" }) do
				b:GetPropertyChangedSignal(prop):Connect(look)
			end
		end
		look()
	end
	local function gui(g)
		if g.Name == "TouchGui" and not seen[g] then
			seen[g] = true
			g.DescendantAdded:Connect(function()
				task.defer(hook)
			end)
			hook()
		end
	end
	pg.ChildAdded:Connect(gui)
	for _, g in ipairs(pg:GetChildren()) do
		gui(g)
	end
end

function TouchPad.Jump()
	watch()
	look()
	local v = viewport()
	if S.Box and S.View == viewKey(v) then
		return S.Box
	end
	return fallback(v)
end

function TouchPad.Stick()
	local v = viewport()
	if math.min(v.X, v.Y) > SMALL then
		return { X0 = 0, Y0 = v.Y - 210, X1 = 190, Y1 = v.Y }
	end
	return { X0 = 0, Y0 = v.Y - (v.Y > v.X and 150 or 96), X1 = 110, Y1 = v.Y }
end

function TouchPad.Scale()
	return TouchPad.Jump().Size > 95 and 1.25 or 1
end

function TouchPad.Even(px)
	return 2 * math.floor(px * TouchPad.Scale() / 2)
end

function TouchPad.Tap(px)
	return 2 * math.ceil(px * TouchPad.Scale() / 2)
end

function TouchPad.Hold(id, on)
	S.Holds[id] = on or nil
	if not on then
		look()
	end
end

local function whole(n)
	return math.floor(n + 0.5)
end

function TouchPad.Spots(what)
	what = what or {}
	local v, J, k, stick = viewport(), TouchPad.Jump(), TouchPad.Scale(), TouchPad.Stick()
	local R, tap = J.Size / 2, TouchPad.Tap(44)
	local step = tap + 2
	local out, order = {}, {}
	local function put(name, cx, cy, d, t)
		out[name] = { CX = whole(cx), CY = whole(cy), D = TouchPad.Even(d), Tap = t or tap }
		order[#order + 1] = out[name]
	end
	put("DASH", J.CX, J.CY - (R + 12 * k + tap / 2), 40)
	put("RUN", J.CX - (R + tap / 2), J.CY - (R + tap / 2), 32)
	local big = TouchPad.Tap(56)
	local reach = R + 6 * k + big / 2
	if what.Fight then
		put("ATTACK", J.CX - reach, J.CY, 52, big)
	end
	-- the foot row, from ATTACK to the left; where it would come to the thumbstick (a portrait phone), a column over its
	-- first place
	local foot = {}
	for i = 1, math.min(2, what.Helpers or 0) do
		foot[#foot + 1] = { "H" .. i, 36 }
	end
	if what.Cheer then
		foot[#foot + 1] = { "CHEER", 32 }
	end
	local x, y = J.CX - reach - big / 2 - 2 - tap / 2, J.CY + 8 * k
	local column = #foot > 0 and x - (#foot - 1) * step - tap / 2 < stick.X1 + 4
	if column then
		x = x - 2 -- (the swap mark at a face's corner keeps off ATTACK's edge)
	end
	if column and x - tap / 2 < stick.X1 + 4 then
		y = math.min(y, stick.Y0 - 4 - tap / 2)
	end
	for i, f in ipairs(foot) do
		put(f[1], column and x or x - (i - 1) * step, column and y - (i - 1) * step or y, f[2])
	end
	-- on the screen, all of them together (the DASH key's halo is 4 px round it)
	local over = 0
	for _, s in ipairs(order) do
		over = math.max(over, s.CX + math.max(s.Tap / 2, s.D / 2 + 4) - v.X)
	end
	for _, s in ipairs(order) do
		s.CX = s.CX - math.ceil(over)
	end
	if what.Back then
		put("BACK", 20 + tap / 2, stick.Y0 - 8 - tap / 2, 32)
	end
	return out
end

return TouchPad
