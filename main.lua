-- neked troll
-- Insert - open/close gui
-- unload: getgenv().NekedUnload()

if getgenv().NekedUnload then pcall(getgenv().NekedUnload) end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS  = game:GetService("RunService")
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- CONFIG
local cfg = {
	speed    = 70,
	boost    = 2.5,
	flingDur = 0.8,   -- fling duration
}

local flying = false
local bv, bg, flyLoop = nil, nil, nil
local keys, conns = {}, {}
local anchor, flingBusy = nil, false
local target = nil

local function add(c) conns[#conns+1] = c return c end
local function root() local c = plr.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum()  local c = plr.Character return c and c:FindFirstChildOfClass("Humanoid") end

-- FLY
local function stopFly()
	flying = false
	if flyLoop then flyLoop:Disconnect() flyLoop = nil end
	if bv then bv:Destroy() bv = nil end
	if bg then bg:Destroy() bg = nil end
	local h = hum() if h then h.PlatformStand = false end
end

local function startFly()
	local hrp = root() if not hrp then return end
	flying = true
	local h = hum() if h then h.PlatformStand = true end

	bv = Instance.new("BodyVelocity")
	bv:SetAttribute("mine", true)
	bv.MaxForce = Vector3.one * 9e9
	bv.Velocity = Vector3.zero
	bv.Parent = hrp

	bg = Instance.new("BodyGyro")
	bg:SetAttribute("mine", true)
	bg.MaxTorque = Vector3.one * 9e9
	bg.P = 9e4
	bg.CFrame = cam.CFrame
	bg.Parent = hrp

	flyLoop = RS.RenderStepped:Connect(function()
		if not (bv and bv.Parent) then return end
		local d = Vector3.zero
		if keys[Enum.KeyCode.W] then d += cam.CFrame.LookVector end
		if keys[Enum.KeyCode.S] then d -= cam.CFrame.LookVector end
		if keys[Enum.KeyCode.A] then d -= cam.CFrame.RightVector end
		if keys[Enum.KeyCode.D] then d += cam.CFrame.RightVector end
		if keys[Enum.KeyCode.Space] then d += Vector3.yAxis end
		if keys[Enum.KeyCode.LeftControl] then d -= Vector3.yAxis end
		local m = keys[Enum.KeyCode.LeftShift] and cfg.boost or 1
		bv.Velocity = d.Magnitude > 0 and d.Unit * cfg.speed * m or Vector3.zero
		bg.CFrame = cam.CFrame
	end)
end

local function toggleFly() if flying then stopFly() else startFly() end end

-- ANTIFLING (extreme, always on)
local function neutralize(char)
	if flingBusy then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then
			pcall(function()
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.Massless = true
				p.CustomPhysicalProperties = PhysicalProperties.new(0,0,0,0,0)
				p.AssemblyLinearVelocity = Vector3.zero
				p.AssemblyAngularVelocity = Vector3.zero
			end)
		elseif p:IsA("BodyMover") or p:IsA("VectorForce") or p:IsA("AngularVelocity")
			or p:IsA("LinearVelocity") or p:IsA("Torque") then
			pcall(function() p:Destroy() end)
		end
	end
end

local function watch(p)
	if p == plr then return end
	local function onChar(c)
		task.wait(0.1)
		neutralize(c)
		add(c.DescendantAdded:Connect(function() task.defer(neutralize, c) end))
	end
	if p.Character then task.spawn(onChar, p.Character) end
	add(p.CharacterAdded:Connect(onChar))
end
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
add(Players.PlayerAdded:Connect(watch))

local function cleanSelf(char)
	local h = hum()
	for _, v in ipairs(char:GetDescendants()) do
		if v:GetAttribute("mine") then continue end
		if v:IsA("BodyMover") or v:IsA("VectorForce") or v:IsA("AngularVelocity")
			or v:IsA("LinearVelocity") or v:IsA("Torque") or v:IsA("AlignPosition")
			or v:IsA("AlignOrientation") or v:IsA("BodyThrust") then
			pcall(function() v:Destroy() end)
		elseif v:IsA("WeldConstraint") or v:IsA("Weld") or v:IsA("RopeConstraint")
			or v:IsA("SpringConstraint") then
			local a0 = v:IsA("WeldConstraint") and v.Part0 or (v.Part0 or (v.Attachment0 and v.Attachment0.Parent))
			local a1 = v:IsA("WeldConstraint") and v.Part1 or (v.Part1 or (v.Attachment1 and v.Attachment1.Parent))
			if (a0 and not a0:IsDescendantOf(char)) or (a1 and not a1:IsDescendantOf(char)) then
				pcall(function() v:Destroy() end)
			end
		end
	end
	if h and h.SeatPart then pcall(function() h.Sit = false end) end
end

local function lockStates(h)
	pcall(function()
		h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		h:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
		h:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	end)
end

-- legal step per frame
local function allowedStep(dt)
	local h = hum()
	local ws = h and h.WalkSpeed or 16
	if flying then return cfg.speed * cfg.boost * dt * 1.8 + 2 end
	return math.max(ws, 16) * dt * 2.2 + 3
end

local function hardLock(dt)
	if flingBusy then anchor = nil return end
	local hrp = root() if not hrp then anchor = nil return end
	local h = hum()

	hrp.AssemblyAngularVelocity = Vector3.zero
	if not flying then
		local move = h and h.MoveDirection or Vector3.zero
		local vy = hrp.AssemblyLinearVelocity.Y
		local want = move * (h and h.WalkSpeed or 16)
		hrp.AssemblyLinearVelocity = Vector3.new(want.X, math.clamp(vy, -80, 80), want.Z)
	end

	if anchor then
		local delta = (hrp.Position - anchor).Magnitude
		if delta > allowedStep(dt) then
			hrp.CFrame = CFrame.new(anchor) * (hrp.CFrame - hrp.Position)
			if not flying then hrp.AssemblyLinearVelocity = Vector3.zero end
			hrp.AssemblyAngularVelocity = Vector3.zero
			return
		end
	end
	anchor = hrp.Position
end

-- three passes per frame
add(RS.Stepped:Connect(function(_, dt)
	if flingBusy then return end
	local c = plr.Character if c then cleanSelf(c) end
	hardLock(dt)
end))
add(RS.RenderStepped:Connect(function(dt) hardLock(dt) end))
add(RS.Heartbeat:Connect(function(dt)
	hardLock(dt)
	if flingBusy then return end
	local c = plr.Character if not c then return end
	local h = hum() if h then lockStates(h) end
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.CanCollide = false end
	end
end))

add(plr.CharacterAdded:Connect(function(c)
	stopFly()
	anchor = nil
	local h = c:WaitForChild("Humanoid", 5)
	if h then lockStates(h) end
end))
if hum() then lockStates(hum()) end

-- FLING
-- restore target physics, antifling zeroed it
local function prepTarget(char, on)
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then
			pcall(function()
				p.CanCollide = on
				p.CanTouch = on
				p.CanQuery = on
				p.Massless = not on
				if on then p.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5, 1, 1) end
			end)
		end
	end
end

local function flingAt(char, dur)
	local hrp = root()
	local thrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hrp and thrp) or flingBusy then return end

	flingBusy = true
	local wasFlying = flying
	if wasFlying then stopFly() end

	local h = hum()
	local saved = hrp.CFrame
	prepTarget(char, true)
	if h then h.PlatformStand = true end

	local t0 = os.clock()
	while os.clock() - t0 < (dur or cfg.flingDur) do
		local t = char:FindFirstChild("HumanoidRootPart")
		if not t then break end
		hrp.AssemblyLinearVelocity = Vector3.new(9e7, 9e7, 9e7)
		hrp.AssemblyAngularVelocity = Vector3.new(9e7, 9e7, 9e7)
		hrp.CFrame = t.CFrame * CFrame.new(0, 0, -1.6)
		RS.Heartbeat:Wait()
		hrp.AssemblyLinearVelocity = Vector3.new(-9e7, 9e7, -9e7)
		hrp.CFrame = t.CFrame * CFrame.new(0, 0, 1.6)
		RS.Heartbeat:Wait()
	end

	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	if h then h.PlatformStand = false end
	hrp.CFrame = saved
	prepTarget(char, false)
	task.wait(0.25)
	hrp.CFrame = saved
	anchor = nil
	flingBusy = false
	if wasFlying then startFly() end
end

local function flingAll()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr and p.Character then
			flingAt(p.Character, 0.45)
			task.wait(0.1)
		end
	end
end

-- GUI
local parent = (gethui and gethui()) or game:GetService("CoreGui")
local gui = Instance.new("ScreenGui")
gui.Name = "\255\254nt"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = parent
if syn and syn.protect_gui then pcall(syn.protect_gui, gui) end

local function corner(o, r)
	local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 8) c.Parent = o
end

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(260, 400)
main.Position = UDim2.new(0.5, -130, 0.5, -200)
main.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
main.BorderSizePixel = 0
main.Visible = false
main.Active, main.Draggable = true, true
main.Parent = gui
corner(main, 12)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(90, 40, 120)
stroke.Thickness = 1.5
stroke.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 34)
title.BackgroundTransparency = 1
title.Text = "NEKED TROLL"
title.TextColor3 = Color3.fromRGB(200, 150, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 17
title.Parent = main

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, 0, 0, 14)
hint.Position = UDim2.new(0, 0, 0, 28)
hint.BackgroundTransparency = 1
hint.Text = "Insert - open/close"
hint.TextColor3 = Color3.fromRGB(110, 110, 125)
hint.Font = Enum.Font.Gotham
hint.TextSize = 11
hint.Parent = main

-- antifling status
local af = Instance.new("TextLabel")
af.Size = UDim2.new(1, -24, 0, 26)
af.Position = UDim2.new(0, 12, 0, 48)
af.BackgroundColor3 = Color3.fromRGB(38, 110, 62)
af.TextColor3 = Color3.fromRGB(240, 240, 245)
af.Font = Enum.Font.GothamBold
af.TextSize = 12
af.Text = "ANTIFLING: EXTREME [LOCKED ON]"
af.Parent = main
corner(af, 6)

-- fly
local flyBtn = Instance.new("TextButton")
flyBtn.Size = UDim2.new(1, -24, 0, 32)
flyBtn.Position = UDim2.new(0, 12, 0, 82)
flyBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
flyBtn.TextColor3 = Color3.fromRGB(235, 235, 240)
flyBtn.Font = Enum.Font.GothamMedium
flyBtn.TextSize = 14
flyBtn.AutoButtonColor = false
flyBtn.Text = "Fly   [OFF]"
flyBtn.Parent = main
corner(flyBtn)

local function refreshFly()
	flyBtn.Text = flying and "Fly   [ON]" or "Fly   [OFF]"
	flyBtn.BackgroundColor3 = flying and Color3.fromRGB(38, 110, 62) or Color3.fromRGB(28, 28, 34)
end
flyBtn.MouseButton1Click:Connect(function() toggleFly() refreshFly() end)

-- speed slider
local slLabel = Instance.new("TextLabel")
slLabel.Size = UDim2.new(1, -24, 0, 16)
slLabel.Position = UDim2.new(0, 12, 0, 120)
slLabel.BackgroundTransparency = 1
slLabel.TextXAlignment = Enum.TextXAlignment.Left
slLabel.Text = "Speed: " .. cfg.speed
slLabel.TextColor3 = Color3.fromRGB(205, 205, 215)
slLabel.Font = Enum.Font.GothamMedium
slLabel.TextSize = 12
slLabel.Parent = main

local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, -24, 0, 8)
bar.Position = UDim2.new(0, 12, 0, 140)
bar.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
bar.BorderSizePixel = 0
bar.Parent = main
corner(bar, 4)

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale((cfg.speed - 10) / 490, 1)
fill.BackgroundColor3 = Color3.fromRGB(170, 110, 255)
fill.BorderSizePixel = 0
fill.Parent = bar
corner(fill, 4)

local knob = Instance.new("TextButton")
knob.Size = UDim2.fromOffset(16, 16)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.new(fill.Size.X.Scale, 0, 0.5, 0)
knob.BackgroundColor3 = Color3.fromRGB(240, 240, 250)
knob.Text = ""
knob.AutoButtonColor = false
knob.Parent = bar
corner(knob, 8)

local dragging = false
local function setFromX(x)
	local a = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
	cfg.speed = math.floor(10 + a * 490)
	fill.Size = UDim2.fromScale(a, 1)
	knob.Position = UDim2.new(a, 0, 0.5, 0)
	slLabel.Text = "Speed: " .. cfg.speed
end
knob.MouseButton1Down:Connect(function() dragging = true end)
bar.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1
		or i.UserInputType == Enum.UserInputType.Touch then
		dragging = true setFromX(i.Position.X)
	end
end)
add(UIS.InputChanged:Connect(function(i)
	if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
		or i.UserInputType == Enum.UserInputType.Touch) then setFromX(i.Position.X) end
end))
add(UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1
		or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
end))

-- player list
local tLabel = Instance.new("TextLabel")
tLabel.Size = UDim2.new(1, -24, 0, 16)
tLabel.Position = UDim2.new(0, 12, 0, 158)
tLabel.BackgroundTransparency = 1
tLabel.TextXAlignment = Enum.TextXAlignment.Left
tLabel.Text = "Target: none"
tLabel.TextColor3 = Color3.fromRGB(205, 205, 215)
tLabel.Font = Enum.Font.GothamMedium
tLabel.TextSize = 12
tLabel.Parent = main

local list = Instance.new("ScrollingFrame")
list.Size = UDim2.new(1, -24, 0, 130)
list.Position = UDim2.new(0, 12, 0, 178)
list.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
list.BorderSizePixel = 0
list.ScrollBarThickness = 3
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.Parent = main
corner(list, 6)

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 3)
layout.Parent = list

local function refreshList()
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p == plr then continue end
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 24)
		b.BackgroundColor3 = (target == p) and Color3.fromRGB(90, 45, 130) or Color3.fromRGB(32, 32, 40)
		b.TextColor3 = Color3.fromRGB(230, 230, 240)
		b.Font = Enum.Font.Gotham
		b.TextSize = 12
		b.Text = p.DisplayName .. " (@" .. p.Name .. ")"
		b.AutoButtonColor = false
		b.Parent = list
		corner(b, 4)
		b.MouseButton1Click:Connect(function()
			target = p
			tLabel.Text = "Target: " .. p.Name
			refreshList()
		end)
	end
end
refreshList()
add(Players.PlayerAdded:Connect(refreshList))
add(Players.PlayerRemoving:Connect(function(p)
	if target == p then target = nil tLabel.Text = "Target: none" end
	task.defer(refreshList)
end))

local function mkBtn(y, txt, col, fn)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.5, -16, 0, 32)
	b.Position = UDim2.new(0, 12, 0, y)
	b.BackgroundColor3 = col
	b.TextColor3 = Color3.fromRGB(240, 240, 245)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.AutoButtonColor = false
	b.Text = txt
	b.Parent = main
	corner(b)
	b.MouseButton1Click:Connect(fn)
	return b
end

local flingBtn = mkBtn(318, "FLING", Color3.fromRGB(130, 40, 40), function()
	if target and target.Character then task.spawn(flingAt, target.Character) end
end)

local allBtn = mkBtn(318, "FLING ALL", Color3.fromRGB(90, 35, 110), function()
	task.spawn(flingAll)
end)
allBtn.Position = UDim2.new(0.5, 4, 0, 318)

local refreshBtn = mkBtn(356, "REFRESH LIST", Color3.fromRGB(30, 30, 38), refreshList)
refreshBtn.Size = UDim2.new(1, -24, 0, 30)

-- hotkey: Insert only
add(UIS.InputBegan:Connect(function(i, gpe)
	if i.KeyCode == Enum.KeyCode.Insert then main.Visible = not main.Visible return end
	if gpe then return end
	keys[i.KeyCode] = true
end))
add(UIS.InputEnded:Connect(function(i) keys[i.KeyCode] = nil end))

add(RS.Heartbeat:Connect(function()
	if main.Visible then refreshFly() end
end))

getgenv().NekedUnload = function()
	stopFly()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	if gui then gui:Destroy() end
	getgenv().NekedUnload = nil
end
