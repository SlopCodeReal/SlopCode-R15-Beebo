--[[
	SlopCode Beebo R15 Controls
	Robot 64 touch UI (stick, A, B, X, RT, pause) ported to a normal R15 character.
	Executor script - run it once, re-running replaces the old copy.

	Buttons
	  Stick (bottom left)  move, relative to the camera
	  A                    jump (hold to keep jumping)
	  B                    spin attack (sped up)
	  X                    dive (forward lunge, trimmed animation)
	  RT                   crawl while held / ground pound if pressed in the air
	  Dance (up-right of B) toggles the dance emote (LeftControl on keyboard)
	  Pause (top right)    freezes you, Resume / Reset Character
]]

local CONFIG = {
	HideDefaultTouchGui = true,   -- hide Roblox's own thumbstick + jump button
	ShowOnlyOnTouch     = false,  -- true = hide the buttons on PC
	StickSize           = 0.22,   -- stick size, as a fraction of screen width
	ButtonSize          = 0.11,   -- A / B / X / RT size, fraction of screen width
	StickRadius         = 0.25,   -- how far you drag (fraction of stick size) for a full push
	Deadzone            = 0.15,

	JumpPower           = nil,    -- e.g. 60 to force a stronger jump, nil = leave the game's value

	-- animations
	SpinAnim            = "rbxassetid://72079258840159",
	SpinSpeed           = 2.2,    -- playback speed, the original is slow
	SpinMinCooldown     = 0.25,
	SpinHop             = 24,     -- small upward hop when the spin starts
	SpinMaxTime         = 4,      -- safety: stop the loop after this many seconds

	DiveAnim            = "rbxassetid://129035021920407",
	DiveTrimStart       = 0,      -- seconds cut off the start of the dive animation
	DiveTrimEnd         = 0.55,   -- stop the dive animation after this many seconds
	DiveSpeed           = 55,
	DiveUp              = 22,
	DiveCooldown        = 0.9,

	CrawlIdleAnim       = "rbxassetid://137525751454426",
	CrawlWalkAnim       = "rbxassetid://107078800928182",
	CrawlSpeedMult      = 0.5,    -- walk speed multiplier while crawling
	PoundSpeed          = 110,    -- downward speed of the air ground pound

	-- dance: this is an emote asset id, not a plain animation id
	DanceEmoteId        = 102573099828864,
	DanceEmoteName      = "SlopDance",

	-- sounds (taken from Remodel_BeeboFanmade.rbxm)
	Sounds = {
		smack = "rbxassetid://1158887396",
		spin  = "rbxassetid://1158876829",
		dive  = "rbxassetid://1111026978",
		jump  = "rbxassetid://1111026710",
		land  = "rbxassetid://1111026822",
	},
}

------------------------------------------------------------------ services
local function svc(name)
	local s = game:GetService(name)
	if cloneref then
		local ok, c = pcall(cloneref, s)
		if ok and c then return c end
	end
	return s
end

local Players  = svc("Players")
local UIS      = svc("UserInputService")
local RunService = svc("RunService")
local CoreGui  = svc("CoreGui")
local lp       = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.SlopR15Controls then pcall(genv.SlopR15Controls) end

local conns = {}
local function bind(sig, fn)
	conns[#conns + 1] = sig:Connect(fn)
end

------------------------------------------------------------------ gui
local gui = Instance.new("ScreenGui")
gui.Name = "SlopCodeR15Controls"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
pcall(function() if protect_gui then protect_gui(gui) end end)

local parented = false
if gethui then
	pcall(function() gui.Parent = gethui(); parented = gui.Parent ~= nil end)
end
if not parented then
	pcall(function() gui.Parent = CoreGui; parented = gui.Parent ~= nil end)
end
if not parented then
	gui.Parent = lp:WaitForChild("PlayerGui")
end
if CONFIG.ShowOnlyOnTouch and not UIS.TouchEnabled then gui.Enabled = false end

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local RXX = Enum.SizeConstraint.RelativeXX
local SHEET_A  = "rbxassetid://1380184152"
local SHEET_X  = "rbxassetid://1380184360"
local V2 = Vector2.new

local stick = mk("ImageButton", {
	Name = "st1", AnchorPoint = V2(0, 1), Position = UDim2.new(0.05, 0, 0.95, 0),
	Size = UDim2.new(CONFIG.StickSize, 0, CONFIG.StickSize, 0), SizeConstraint = RXX,
	BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = 2,
	Image = "rbxassetid://1383023358",
}, gui)
local knob = mk("ImageLabel", {
	Name = "bog", Position = UDim2.new(0.3, 0, 0.3, 0), Size = UDim2.new(0.4, 0, 0.4, 0),
	BackgroundTransparency = 1, ZIndex = 2, Image = "rbxassetid://1383023474",
}, stick)

local function sheetButton(name, sheet, idleOffset, parent, pos, size, anchor)
	return mk("ImageButton", {
		Name = name, AnchorPoint = anchor or V2(0, 0), Position = pos, Size = size,
		SizeConstraint = RXX, BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = 1,
		Image = sheet, ImageRectOffset = idleOffset, ImageRectSize = V2(256, 256),
	}, parent)
end

local bs = CONFIG.ButtonSize
local btnA  = sheetButton("A", SHEET_A, V2(0, 256), gui,
	UDim2.new(0.75, 0, 0.95, 0), UDim2.new(bs, 0, bs, 0), V2(0, 1))
local btnX  = sheetButton("X", SHEET_X, V2(0, 0), btnA,
	UDim2.new(-1.01, 0, -0.7, 0), UDim2.new(1, 0, 1, 0))
local btnB  = sheetButton("B", SHEET_A, V2(0, 0), btnA,
	UDim2.new(1.01, 0, -0.7, 0), UDim2.new(1, 0, 1, 0))
local btnRT = sheetButton("RT", SHEET_X, V2(0, 256), btnA,
	UDim2.new(0, 0, -1, 0), UDim2.new(1, 0, 1, 0))

local btnDance = mk("ImageButton", {
	Name = "dance", Position = UDim2.new(1.91, 0, -1.4, 0), Size = UDim2.new(0.56, 0, 0.56, 0),
	SizeConstraint = RXX, BackgroundTransparency = 1, AutoButtonColor = true, ZIndex = 2,
	Image = "rbxassetid://124965896758178",
}, btnA)

local pauseBtn = mk("ImageButton", {
	Name = "pause", AnchorPoint = V2(1, 0), Position = UDim2.new(0.97, 0, 0.05, 0),
	Size = UDim2.new(0.06, 0, 0.06, 0), SizeConstraint = RXX, BackgroundTransparency = 1,
	AutoButtonColor = false, ZIndex = 2, Image = "rbxassetid://1447370003",
	ImageRectOffset = V2(384, 256), ImageRectSize = V2(128, 128),
}, gui)
mk("ImageLabel", {
	Name = "bog", AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1.3, 0, 1.3, 0), BackgroundTransparency = 1, ZIndex = 1,
	Image = "rbxassetid://1383023474",
}, pauseBtn)

-- pause overlay
local overlay = mk("Frame", {
	Name = "pauseMenu", Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(17, 17, 17),
	BackgroundTransparency = 0.7, Visible = false, ZIndex = 20, Active = true,
}, gui)
local function menuText(class, text, y, h)
	return mk(class, {
		Text = text, AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, y, 0),
		Size = UDim2.new(0.4, 0, h, 0), BackgroundTransparency = 1, ZIndex = 21,
		TextScaled = true, Font = Enum.Font.FredokaOne, TextColor3 = Color3.fromRGB(248, 248, 248),
		TextStrokeTransparency = 0,
	}, overlay)
end
menuText("TextLabel", "Paused", 0.15, 0.14)
local resumeBtn = menuText("TextButton", "Resume", 0.40, 0.11)
local resetBtn  = menuText("TextButton", "Reset Character", 0.55, 0.11)

------------------------------------------------------------------ character
local char, hum, root, animator
local tracks = {}       -- spin, dive, crawlIdle, crawlWalk, dance
local sounds = {}
local paused, anchoredBefore = false, false

local function loadTrack(id, priority, looped)
	if not animator or not id then return nil end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, tr = pcall(function() return animator:LoadAnimation(anim) end)
	if not ok or not tr then return nil end
	pcall(function()
		tr.Priority = priority
		tr.Looped = looped
	end)
	return tr
end

-- emote assets are not plain animation ids, so resolve them first
local function resolveEmoteAnimation(id)
	local ok, objs = pcall(function() return game:GetObjects("rbxassetid://" .. tostring(id)) end)
	if ok and objs and objs[1] then
		local o = objs[1]
		if o:IsA("Animation") then return o.AnimationId end
		local anim = o:FindFirstChildWhichIsA("Animation", true)
		if anim then return anim.AnimationId end
		if o:IsA("KeyframeSequence") then
			local ok2, hash = pcall(function()
				return svc("KeyframeSequenceProvider"):RegisterKeyframeSequence(o)
			end)
			if ok2 and hash then return hash end
		end
	end
	return nil
end

local function setupCharacter(c)
	char = c
	hum, root, animator = nil, nil, nil
	tracks, sounds = {}, {}
	hum  = c:WaitForChild("Humanoid", 10)
	root = c:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then return end
	if CONFIG.JumpPower then
		pcall(function() hum.UseJumpPower = true; hum.JumpPower = CONFIG.JumpPower end)
	end

	for name, id in pairs(CONFIG.Sounds) do
		local snd = Instance.new("Sound")
		snd.Name = "Slop_" .. name
		snd.SoundId = id
		snd.Volume = 1
		snd.Parent = root
		sounds[name] = snd
	end

	animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5)
	tracks.spin      = loadTrack(CONFIG.SpinAnim, Enum.AnimationPriority.Action4, true)
	tracks.dive      = loadTrack(CONFIG.DiveAnim, Enum.AnimationPriority.Action4, false)
	tracks.crawlIdle = loadTrack(CONFIG.CrawlIdleAnim, Enum.AnimationPriority.Action3, true)
	tracks.crawlWalk = loadTrack(CONFIG.CrawlWalkAnim, Enum.AnimationPriority.Action3, true)

	local danceId = resolveEmoteAnimation(CONFIG.DanceEmoteId)
	if danceId then
		tracks.dance = loadTrack(danceId, Enum.AnimationPriority.Action2, true)
	end
	if not tracks.dance then
		-- last resort: official emote route (only works if the game allows emotes)
		pcall(function()
			local desc = hum:FindFirstChildOfClass("HumanoidDescription")
			if desc then
				local emotes = desc:GetEmotes()
				emotes[CONFIG.DanceEmoteName] = { CONFIG.DanceEmoteId }
				desc:SetEmotes(emotes)
			end
		end)
	end

	bind(hum.StateChanged, function(_, new)
		if new == Enum.HumanoidStateType.Landed and sounds.land then sounds.land:Play() end
	end)
end

local function playSound(name)
	local s = sounds[name]
	if s then pcall(function() s:Play() end) end
end

------------------------------------------------------------------ state
local stickIO, stickStart, stickVec = nil, nil, V2(0, 0)
local stickWasActive = false
local jumpHeld = false
local crawling, dancing = false, false
local baseWalkSpeed
local lastDive, lastSpin = 0, 0
local spinning, spinStart = false, 0

local function isPress(io)
	return io.UserInputType == Enum.UserInputType.Touch
		or io.UserInputType == Enum.UserInputType.MouseButton1
end
local function sameInput(held, io)
	if held == io then return true end
	return held.UserInputType == Enum.UserInputType.MouseButton1
		and io.UserInputType == Enum.UserInputType.MouseButton1
end

local function stopTrack(name, fade)
	local t = tracks[name]
	if t and t.IsPlaying then pcall(function() t:Stop(fade or 0.1) end) end
end

------------------------------------------------------------------ actions
local function aliveReady()
	return hum and root and hum.Health > 0 and not paused
end

local function stopDance()
	if not dancing then return end
	dancing = false
	if tracks.dance then
		stopTrack("dance", 0.2)
	else
		pcall(function() hum:Move(Vector3.new(0, 0, 0), true) end)
	end
end

local function doDance()
	if not aliveReady() then return end
	if dancing then stopDance() return end
	if crawling then return end
	if tracks.dance then
		dancing = true
		pcall(function() tracks.dance:Play(0.2) end)
	else
		local ok = pcall(function() return hum:PlayEmote(CONFIG.DanceEmoteName) end)
		if ok then dancing = true end
	end
end

local function doJump()
	jumpHeld = true
	if not aliveReady() then return end
	stopDance()
	if hum.FloorMaterial ~= Enum.Material.Air then playSound("jump") end
	hum.Jump = true
end

local function stopSpin()
	if not spinning then return end
	spinning = false
	lastSpin = tick()
	stopTrack("spin", 0.1)
end

local function doSpin()
	if not aliveReady() or crawling or spinning then return end
	if tick() - lastSpin < CONFIG.SpinMinCooldown then return end
	stopDance()
	spinning, spinStart = true, tick()
	playSound("smack")
	playSound("spin")
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, CONFIG.SpinHop, v.Z)
	local t = tracks.spin
	if t then
		pcall(function()
			t:Play(0.05)
			t:AdjustSpeed(CONFIG.SpinSpeed)
		end)
	end
end

local function doDive()
	if not aliveReady() or crawling then return end
	if tick() - lastDive < CONFIG.DiveCooldown then return end
	lastDive = tick()
	stopDance()
	stopSpin()
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then return end
	playSound("dive")
	root.AssemblyLinearVelocity = look.Unit * CONFIG.DiveSpeed + Vector3.new(0, CONFIG.DiveUp, 0)
	local t = tracks.dive
	if t then
		pcall(function()
			t:Play(0.05)
			t.TimePosition = CONFIG.DiveTrimStart
		end)
		-- trim: cut the animation short instead of letting it play out
		local mine = t
		task.delay(math.max(CONFIG.DiveTrimEnd - CONFIG.DiveTrimStart, 0.05), function()
			if mine == tracks.dive and mine.IsPlaying then pcall(function() mine:Stop(0.15) end) end
		end)
	end
end

local function crouchOn()
	if not aliveReady() then return end
	if hum.FloorMaterial == Enum.Material.Air then
		root.AssemblyLinearVelocity = Vector3.new(0, -CONFIG.PoundSpeed, 0)
	end
	stopDance()
	stopSpin()
	crawling = true
	baseWalkSpeed = hum.WalkSpeed
	hum.WalkSpeed = baseWalkSpeed * CONFIG.CrawlSpeedMult
	if tracks.crawlIdle then pcall(function() tracks.crawlIdle:Play(0.15) end) end
end

local function crouchOff()
	crawling = false
	stopTrack("crawlIdle", 0.15)
	stopTrack("crawlWalk", 0.15)
	if hum and baseWalkSpeed then
		hum.WalkSpeed = baseWalkSpeed
		baseWalkSpeed = nil
	end
end

local function setPaused(state)
	paused = state
	overlay.Visible = state
	if state then
		stickVec, stickIO, jumpHeld = V2(0, 0), nil, false
		knob.Position = UDim2.new(0.3, 0, 0.3, 0)
		crouchOff()
		if root then anchoredBefore = root.Anchored; root.Anchored = true end
		if hum then hum:Move(Vector3.new(0, 0, 0), true) end
	else
		if root then root.Anchored = anchoredBefore end
	end
end

------------------------------------------------------------------ input
local function makeButton(btn, idle, pressedOffset, onDown, onUp)
	local held
	bind(btn.InputBegan, function(io)
		if isPress(io) and not held then
			held = io
			btn.ImageRectOffset = pressedOffset
			onDown()
		end
	end)
	bind(UIS.InputEnded, function(io)
		if held and sameInput(held, io) then
			held = nil
			btn.ImageRectOffset = idle
			if onUp then onUp() end
		end
	end)
end

makeButton(btnA,  V2(0, 256), V2(256, 256), doJump,  function() jumpHeld = false end)
makeButton(btnB,  V2(0, 0),   V2(256, 0),   doSpin)
makeButton(btnX,  V2(0, 0),   V2(256, 0),   doDive)
makeButton(btnRT, V2(0, 256), V2(256, 256), crouchOn, crouchOff)

local function stickUpdate(pos)
	local radius = math.max(stick.AbsoluteSize.X * CONFIG.StickRadius, 1)
	local d = V2(pos.X - stickStart.X, pos.Y - stickStart.Y) / radius
	if d.Magnitude > 1 then d = d.Unit end
	knob.Position = UDim2.new(0.3 + d.X * 0.25, 0, 0.3 + d.Y * 0.25, 0)
	if d.Magnitude < CONFIG.Deadzone then stickVec = V2(0, 0) else stickVec = d end
end

bind(stick.InputBegan, function(io)
	if isPress(io) and not stickIO and not paused then
		stickIO = io
		stickStart = V2(io.Position.X, io.Position.Y)
		stickUpdate(io.Position)
	end
end)
bind(UIS.InputChanged, function(io)
	if not stickIO then return end
	if io == stickIO
		or (stickIO.UserInputType == Enum.UserInputType.MouseButton1
			and io.UserInputType == Enum.UserInputType.MouseMovement) then
		stickUpdate(io.Position)
	end
end)
bind(UIS.InputEnded, function(io)
	if stickIO and sameInput(stickIO, io) then
		stickIO = nil
		stickVec = V2(0, 0)
		knob.Position = UDim2.new(0.3, 0, 0.3, 0)
	end
end)

bind(btnDance.MouseButton1Click, doDance)
bind(UIS.InputBegan, function(io, gpe)
	if gpe or paused then return end
	if io.KeyCode == Enum.KeyCode.LeftControl or io.KeyCode == Enum.KeyCode.DPadLeft then
		doDance()
	end
end)

bind(pauseBtn.MouseButton1Click, function() setPaused(not paused) end)
bind(resumeBtn.MouseButton1Click, function() setPaused(false) end)
bind(resetBtn.MouseButton1Click, function()
	setPaused(false)
	if hum then hum.Health = 0 end
end)

------------------------------------------------------------------ per-frame
local STEP = "SlopR15Controls"
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Input.Value + 2, function(dt)
	if hum and root and hum.Health > 0 and not paused then
		if stickVec.Magnitude > 0 then
			hum:Move(Vector3.new(stickVec.X, 0, stickVec.Y), true)
			stickWasActive = true
		elseif stickWasActive then
			hum:Move(Vector3.new(0, 0, 0), true)
			stickWasActive = false
		end
		if jumpHeld then hum.Jump = true end
	end

	if hum and root and hum.Health > 0 and not paused then
		local moving = hum.MoveDirection.Magnitude > 0.1
		if crawling and tracks.crawlWalk then
			if moving then
				if not tracks.crawlWalk.IsPlaying then
					pcall(function() tracks.crawlWalk:Play(0.15) end)
					stopTrack("crawlIdle", 0.15)
				end
			elseif tracks.crawlWalk.IsPlaying then
				stopTrack("crawlWalk", 0.15)
				if tracks.crawlIdle then pcall(function() tracks.crawlIdle:Play(0.15) end) end
			end
		end
		if dancing and moving then stopDance() end
		if spinning then
			local t = tick() - spinStart
			if t > CONFIG.SpinMaxTime or (t > 0.2 and hum.FloorMaterial ~= Enum.Material.Air) then
				stopSpin()
			end
		end
	end
end)

------------------------------------------------------------------ default touch gui
local touchGui
local function hideTouch()
	if not CONFIG.HideDefaultTouchGui then return end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	local tg = pg and pg:FindFirstChild("TouchGui")
	if tg and tg:IsA("ScreenGui") then
		touchGui = tg
		tg.Enabled = false
	end
end
hideTouch()
bind(lp:WaitForChild("PlayerGui").ChildAdded, function(ch)
	if ch.Name == "TouchGui" then task.wait(); hideTouch() end
end)

------------------------------------------------------------------ respawn + cleanup
bind(lp.CharacterAdded, function(c)
	crouchOff()
	dancing, spinning = false, false
	jumpHeld, stickWasActive = false, false
	if paused then setPaused(false) end
	task.spawn(setupCharacter, c)
end)
if lp.Character then task.spawn(setupCharacter, lp.Character) end

genv.SlopR15Controls = function()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	pcall(function() RunService:UnbindFromRenderStep(STEP) end)
	pcall(function() if paused and root then root.Anchored = anchoredBefore end end)
	pcall(function() crouchOff() end)
	pcall(function() stopDance() end)
	pcall(function() if touchGui then touchGui.Enabled = true end end)
	pcall(function() gui:Destroy() end)
	genv.SlopR15Controls = nil
end
