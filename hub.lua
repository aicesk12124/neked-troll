-- neked hub | windui
-- unload: getgenv().NekedUnload()

if getgenv().NekedUnload then pcall(getgenv().NekedUnload) end

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Players   = game:GetService("Players")
local UIS       = game:GetService("UserInputService")
local RS        = game:GetService("RunService")
local Light     = game:GetService("Lighting")
local TPS       = game:GetService("TeleportService")
local HTTP      = game:GetService("HttpService")
local StarterGui= game:GetService("StarterGui")
local VU        = game:GetService("VirtualUser")

local plr   = Players.LocalPlayer
local cam   = workspace.CurrentCamera
local mouse = plr:GetMouse()

local conns = {}
local function add(c) conns[#conns+1] = c return c end
local function root() local c = plr.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum()  local c = plr.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function notify(t, c)
	WindUI:Notify({ Title = t, Content = c, Duration = 4 })
end

-- STATE
local st = {
	ws = 16, wsOn = false,
	jp = 50, jpOn = false,
	grav = 196, gravOn = false,
	infJump = false,
	noclip = false,
	antiVoid = false,
	flying = false, flySpeed = 70, boost = 2.5,
	af = true,
	flingDur = 0.8, flingBusy = false,
	spinning = false,
	esp = { box = false, name = false, tracer = false, dist = false, team = false },
	espColor = Color3.fromRGB(180, 90, 255),
	fullbright = false, nofog = false, xray = false,
	antiafk = false,
	spam = false, spamText = "neked hub", spamDelay = 1,
	clickTp = false,
	target = nil,
	waypoints = {},
}

local keys = {}
local anchor = nil

-- PLAYER MODS
add(RS.Heartbeat:Connect(function()
	local h = hum()
	if not h then return end
	if st.wsOn then h.WalkSpeed = st.ws end
	if st.jpOn then
		if h.UseJumpPower then h.JumpPower = st.jp else h.JumpHeight = st.jp / 5 end
	end
	if st.gravOn then workspace.Gravity = st.grav end
end))

add(UIS.JumpRequest:Connect(function()
	if st.infJump then local h = hum() if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end
end))

add(RS.Stepped:Connect(function()
	if not st.noclip then return end
	local c = plr.Character if not c then return end
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
	end
end))

-- anti void
add(RS.Heartbeat:Connect(function()
	if not st.antiVoid then return end
	local hrp = root() if not hrp then return end
	if hrp.Position.Y < (workspace.FallenPartsDestroyHeight or -500) + 50 then
		hrp.CFrame = CFrame.new(hrp.Position.X, 100, hrp.Position.Z)
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end))

-- FLY
local bv, bg, flyLoop
local function stopFly()
	st.flying = false
	if flyLoop then flyLoop:Disconnect() flyLoop = nil end
	if bv then bv:Destroy() bv = nil end
	if bg then bg:Destroy() bg = nil end
	local h = hum() if h then h.PlatformStand = false end
end

local function startFly()
	local hrp = root() if not hrp then return end
	st.flying = true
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
		local m = keys[Enum.KeyCode.LeftShift] and st.boost or 1
		bv.Velocity = d.Magnitude > 0 and d.Unit * st.flySpeed * m or Vector3.zero
		bg.CFrame = cam.CFrame
	end)
end

-- ANTIFLING (extreme)
local function neutralize(char)
	if not st.af or st.flingBusy then return end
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

local function allowedStep(dt)
	local h = hum()
	local ws = h and h.WalkSpeed or 16
	if st.flying then return st.flySpeed * st.boost * dt * 1.8 + 2 end
	return math.max(ws, 16) * dt * 2.2 + 3
end

local function hardLock(dt)
	if not st.af or st.flingBusy or st.spinning then anchor = nil return end
	local hrp = root() if not hrp then anchor = nil return end
	local h = hum()

	hrp.AssemblyAngularVelocity = Vector3.zero
	if not st.flying then
		local move = h and h.MoveDirection or Vector3.zero
		local vy = hrp.AssemblyLinearVelocity.Y
		local want = move * (h and h.WalkSpeed or 16)
		hrp.AssemblyLinearVelocity = Vector3.new(want.X, math.clamp(vy, -80, 80), want.Z)
	end

	if anchor then
		local delta = (hrp.Position - anchor).Magnitude
		if delta > allowedStep(dt) then
			hrp.CFrame = CFrame.new(anchor) * (hrp.CFrame - hrp.Position)
			if not st.flying then hrp.AssemblyLinearVelocity = Vector3.zero end
			hrp.AssemblyAngularVelocity = Vector3.zero
			return
		end
	end
	anchor = hrp.Position
end

add(RS.Stepped:Connect(function(_, dt)
	if not st.af or st.flingBusy then return end
	local c = plr.Character if c then cleanSelf(c) end
	hardLock(dt)
end))
add(RS.RenderStepped:Connect(function(dt) hardLock(dt) end))
add(RS.Heartbeat:Connect(function(dt)
	hardLock(dt)
	if not st.af or st.flingBusy then return end
	local c = plr.Character if not c then return end
	local h = hum() if h then lockStates(h) end
end))

add(plr.CharacterAdded:Connect(function(c)
	stopFly()
	anchor = nil
	local h = c:WaitForChild("Humanoid", 5)
	if h and st.af then lockStates(h) end
end))
if hum() and st.af then lockStates(hum()) end

-- FLING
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
	if not (hrp and thrp) or st.flingBusy then return end

	st.flingBusy = true
	local wasFly = st.flying
	if wasFly then stopFly() end

	local h = hum()
	local saved = hrp.CFrame
	prepTarget(char, true)
	if h then h.PlatformStand = true end

	local t0 = os.clock()
	while os.clock() - t0 < (dur or st.flingDur) do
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
	st.flingBusy = false
	if wasFly then startFly() end
end

local function flingAll()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr and p.Character then
			flingAt(p.Character, 0.45)
			task.wait(0.1)
		end
	end
end

-- spin (self troll)
local spinPart
local function setSpin(on)
	st.spinning = on
	if spinPart then spinPart:Destroy() spinPart = nil end
	if not on then return end
	local hrp = root() if not hrp then return end
	spinPart = Instance.new("BodyAngularVelocity")
	spinPart:SetAttribute("mine", true)
	spinPart.MaxTorque = Vector3.one * 9e9
	spinPart.AngularVelocity = Vector3.new(0, 60, 0)
	spinPart.Parent = hrp
end

-- ESP
local espFolder = Instance.new("Folder")
espFolder.Name = "\255\254esp"
espFolder.Parent = (gethui and gethui()) or game:GetService("CoreGui")

local espGui = Instance.new("ScreenGui")
espGui.IgnoreGuiInset = true
espGui.ResetOnSpawn = false
espGui.Parent = espFolder

local espData = {}

local function clearEsp(p)
	local d = espData[p]
	if not d then return end
	if d.hl then d.hl:Destroy() end
	if d.bb then d.bb:Destroy() end
	if d.tr then d.tr:Destroy() end
	espData[p] = nil
end

local function buildEsp(p)
	local c = p.Character
	if not c then return end
	clearEsp(p)
	local d = {}

	d.hl = Instance.new("Highlight")
	d.hl.FillColor = st.espColor
	d.hl.OutlineColor = Color3.new(1, 1, 1)
	d.hl.FillTransparency = 0.6
	d.hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	d.hl.Adornee = c
	d.hl.Parent = espFolder

	local head = c:FindFirstChild("Head")
	if head then
		d.bb = Instance.new("BillboardGui")
		d.bb.Size = UDim2.fromOffset(200, 34)
		d.bb.StudsOffset = Vector3.new(0, 2.5, 0)
		d.bb.AlwaysOnTop = true
		d.bb.Adornee = head
		d.bb.Parent = espFolder

		d.txt = Instance.new("TextLabel")
		d.txt.Size = UDim2.fromScale(1, 1)
		d.txt.BackgroundTransparency = 1
		d.txt.Font = Enum.Font.GothamBold
		d.txt.TextSize = 13
		d.txt.TextColor3 = Color3.new(1, 1, 1)
		d.txt.TextStrokeTransparency = 0.4
		d.txt.Parent = d.bb
	end

	d.tr = Instance.new("Frame")
	d.tr.AnchorPoint = Vector2.new(0.5, 0)
	d.tr.BorderSizePixel = 0
	d.tr.BackgroundColor3 = st.espColor
	d.tr.Visible = false
	d.tr.Parent = espGui

	espData[p] = d
end

local function espRefresh()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then buildEsp(p) end
	end
end

add(Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function() task.wait(1) buildEsp(p) end)
end))
add(Players.PlayerRemoving:Connect(clearEsp))
for _, p in ipairs(Players:GetPlayers()) do
	if p ~= plr then
		p.CharacterAdded:Connect(function() task.wait(1) buildEsp(p) end)
	end
end

add(RS.RenderStepped:Connect(function()
	local e = st.esp
	local anyOn = e.box or e.name or e.tracer
	for p, d in pairs(espData) do
		local c = p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local col = e.team and (p.TeamColor and p.TeamColor.Color) or st.espColor

		if d.hl then
			d.hl.Enabled = e.box and anyOn
			d.hl.FillColor = col
		end
		if d.bb then
			d.bb.Enabled = e.name
			if e.name and d.txt then
				local txt = p.DisplayName
				if e.dist and hrp and root() then
					txt = txt .. " [" .. math.floor((hrp.Position - root().Position).Magnitude) .. "m]"
				end
				d.txt.Text = txt
				d.txt.TextColor3 = col
			end
		end
		if d.tr then
			if e.tracer and hrp then
				local pos, on = cam:WorldToViewportPoint(hrp.Position)
				if on then
					local from = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y)
					local to = Vector2.new(pos.X, pos.Y)
					local dir = to - from
					d.tr.Visible = true
					d.tr.BackgroundColor3 = col
					d.tr.Size = UDim2.fromOffset(1, dir.Magnitude)
					d.tr.Position = UDim2.fromOffset(from.X, from.Y)
					d.tr.Rotation = math.deg(math.atan2(dir.Y, dir.X)) - 90
				else
					d.tr.Visible = false
				end
			else
				d.tr.Visible = false
			end
		end
	end
end))

-- lighting
local savedLight = {
	bright = Light.Brightness,
	clock = Light.ClockTime,
	fogEnd = Light.FogEnd,
	ambient = Light.Ambient,
	outdoor = Light.OutdoorAmbient,
	global = Light.GlobalShadows,
}

local function setFullbright(on)
	if on then
		Light.Brightness = 3
		Light.ClockTime = 14
		Light.Ambient = Color3.new(1, 1, 1)
		Light.OutdoorAmbient = Color3.new(1, 1, 1)
		Light.GlobalShadows = false
	else
		Light.Brightness = savedLight.bright
		Light.ClockTime = savedLight.clock
		Light.Ambient = savedLight.ambient
		Light.OutdoorAmbient = savedLight.outdoor
		Light.GlobalShadows = savedLight.global
	end
end

local function setNoFog(on)
	Light.FogEnd = on and 1e6 or savedLight.fogEnd
	for _, v in ipairs(Light:GetDescendants()) do
		if v:IsA("Atmosphere") then v.Density = on and 0 or 0.3 end
	end
end

local xrayCache = {}
local function setXray(on)
	if on then
		for _, v in ipairs(workspace:GetDescendants()) do
			if v:IsA("BasePart") and not v:IsDescendantOf(plr.Character)
				and not Players:GetPlayerFromCharacter(v.Parent) then
				xrayCache[v] = v.Transparency
				v.Transparency = 0.65
			end
		end
	else
		for v, t in pairs(xrayCache) do
			if v and v.Parent then v.Transparency = t end
		end
		xrayCache = {}
	end
end

local function fpsBoost()
	for _, v in ipairs(workspace:GetDescendants()) do
		if v:IsA("BasePart") and not v:IsDescendantOf(plr.Character) then
			v.Material = Enum.Material.SmoothPlastic
			v.Reflectance = 0
		elseif v:IsA("Decal") or v:IsA("Texture") then
			v.Transparency = 1
		elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Smoke")
			or v:IsA("Fire") or v:IsA("Sparkles") then
			v.Enabled = false
		end
	end
	Light.GlobalShadows = false
	settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end

-- misc
add(plr.Idled:Connect(function()
	if not st.antiafk then return end
	VU:CaptureController()
	VU:ClickButton2(Vector2.new())
end))

local function sendChat(msg)
	local TCS = game:GetService("TextChatService")
	pcall(function()
		if TCS.ChatVersion == Enum.ChatVersion.TextChatService then
			local ch = TCS:FindFirstChild("TextChannels") and TCS.TextChannels:FindFirstChild("RBXGeneral")
			if ch then ch:SendAsync(msg) end
		else
			game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents
				.SayMessageRequest:FireServer(msg, "All")
		end
	end)
end

task.spawn(function()
	while task.wait(0.1) do
		if st.spam then
			sendChat(st.spamText)
			task.wait(st.spamDelay)
		end
	end
end)

local function serverHop()
	local ok, res = pcall(function()
		return HTTP:JSONDecode(game:HttpGet(
			"https://games.roblox.com/v1/games/" .. game.PlaceId ..
			"/servers/Public?sortOrder=Asc&limit=100"))
	end)
	if not ok or not res or not res.data then notify("hop", "api fail") return end
	for _, s in ipairs(res.data) do
		if s.playing < s.maxPlayers and s.id ~= game.JobId then
			TPS:TeleportToPlaceInstance(game.PlaceId, s.id, plr)
			return
		end
	end
	notify("hop", "no free servers")
end

local function tpTo(cf)
	local hrp = root() if not hrp then return end
	anchor = nil
	hrp.CFrame = cf
end

-- click tp
add(UIS.InputBegan:Connect(function(i, gpe)
	if gpe then return end
	if st.clickTp and i.KeyCode == Enum.KeyCode.F then
		if mouse.Hit then tpTo(mouse.Hit + Vector3.new(0, 3, 0)) end
	end
	keys[i.KeyCode] = true
end))
add(UIS.InputEnded:Connect(function(i) keys[i.KeyCode] = nil end))

-- helpers for player lists
local function playerNames()
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then table.insert(t, p.Name) end
	end
	return t
end
local function byName(n)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Name == n then return p end
	end
end

-- WINDOW
local Window = WindUI:CreateWindow({
	Title = "Neked Hub",
	Icon = "skull",
	Author = "neked",
	Folder = "NekedHub",
	Size = UDim2.fromOffset(580, 460),
	Transparent = true,
	Theme = "Dark",
	SideBarWidth = 160,
	HideSearchBar = false,
})

Window:SetToggleKey(Enum.KeyCode.Insert)

WindUI:Notify({
	Title = "Neked Hub",
	Content = "loaded. Insert - open/close",
	Duration = 5,
})

-- MAIN TAB
local MainTab = Window:Tab({ Title = "Main", Icon = "house" })

MainTab:Paragraph({
	Title = "Neked Hub",
	Desc = "universal script. Insert - open/close ui. F - click tp (if on).",
})

MainTab:Button({
	Title = "Rejoin server",
	Icon = "refresh-cw",
	Callback = function() TPS:Teleport(game.PlaceId, plr) end,
})
MainTab:Button({
	Title = "Server hop",
	Icon = "shuffle",
	Callback = function() task.spawn(serverHop) end,
})
MainTab:Button({
	Title = "Copy Job ID",
	Icon = "copy",
	Callback = function()
		if setclipboard then setclipboard(game.JobId) notify("copied", game.JobId) end
	end,
})
MainTab:Button({
	Title = "Respawn",
	Icon = "heart",
	Callback = function() local h = hum() if h then h.Health = 0 end end,
})

-- PLAYER TAB
local PlayerTab = Window:Tab({ Title = "Player", Icon = "user" })

PlayerTab:Section({ Title = "Movement" })

PlayerTab:Toggle({
	Title = "WalkSpeed",
	Value = false,
	Callback = function(v)
		st.wsOn = v
		if not v then local h = hum() if h then h.WalkSpeed = 16 end end
	end,
})
PlayerTab:Slider({
	Title = "Speed value",
	Step = 1,
	Value = { Min = 16, Max = 500, Default = 60 },
	Callback = function(v) st.ws = v end,
})

PlayerTab:Toggle({
	Title = "JumpPower",
	Value = false,
	Callback = function(v)
		st.jpOn = v
		if not v then
			local h = hum()
			if h then if h.UseJumpPower then h.JumpPower = 50 else h.JumpHeight = 7.2 end end
		end
	end,
})
PlayerTab:Slider({
	Title = "Jump value",
	Step = 1,
	Value = { Min = 50, Max = 500, Default = 120 },
	Callback = function(v) st.jp = v end,
})

PlayerTab:Toggle({
	Title = "Custom gravity",
	Value = false,
	Callback = function(v)
		st.gravOn = v
		if not v then workspace.Gravity = 196.2 end
	end,
})
PlayerTab:Slider({
	Title = "Gravity value",
	Step = 1,
	Value = { Min = 0, Max = 400, Default = 50 },
	Callback = function(v) st.grav = v end,
})

PlayerTab:Section({ Title = "Abilities" })

PlayerTab:Toggle({
	Title = "Infinite jump",
	Value = false,
	Callback = function(v) st.infJump = v end,
})
PlayerTab:Toggle({
	Title = "Noclip",
	Value = false,
	Callback = function(v) st.noclip = v end,
})
PlayerTab:Toggle({
	Title = "Anti void",
	Desc = "tp up before falling out of map",
	Value = false,
	Callback = function(v) st.antiVoid = v end,
})

-- FLY TAB
local FlyTab = Window:Tab({ Title = "Fly", Icon = "plane" })

FlyTab:Toggle({
	Title = "Fly",
	Desc = "WASD + Space/Ctrl, LeftShift - boost",
	Value = false,
	Callback = function(v) if v then startFly() else stopFly() end end,
})
FlyTab:Slider({
	Title = "Fly speed",
	Step = 1,
	Value = { Min = 10, Max = 500, Default = 70 },
	Callback = function(v) st.flySpeed = v end,
})
FlyTab:Slider({
	Title = "Boost multiplier",
	Step = 0.5,
	Value = { Min = 1, Max = 10, Default = 2.5 },
	Callback = function(v) st.boost = v end,
})

-- TROLL TAB
local TrollTab = Window:Tab({ Title = "Troll", Icon = "skull" })

TrollTab:Section({ Title = "Antifling" })

TrollTab:Toggle({
	Title = "Antifling EXTREME",
	Desc = "on by default, turn off only if it breaks the game",
	Value = true,
	Callback = function(v)
		st.af = v
		anchor = nil
		if v then local h = hum() if h then lockStates(h) end end
	end,
})

TrollTab:Section({ Title = "Fling" })

local targetDrop
targetDrop = TrollTab:Dropdown({
	Title = "Target",
	Values = playerNames(),
	Value = nil,
	Callback = function(v) st.target = v end,
})

TrollTab:Button({
	Title = "Refresh list",
	Icon = "refresh-cw",
	Callback = function()
		pcall(function() targetDrop:Refresh(playerNames()) end)
	end,
})

TrollTab:Slider({
	Title = "Fling duration",
	Step = 0.1,
	Value = { Min = 0.2, Max = 3, Default = 0.8 },
	Callback = function(v) st.flingDur = v end,
})

TrollTab:Button({
	Title = "FLING TARGET",
	Icon = "zap",
	Callback = function()
		local p = st.target and byName(st.target)
		if p and p.Character then task.spawn(flingAt, p.Character) else notify("fling", "no target") end
	end,
})
TrollTab:Button({
	Title = "FLING ALL",
	Icon = "tornado",
	Callback = function() task.spawn(flingAll) end,
})

TrollTab:Section({ Title = "Other" })

TrollTab:Toggle({
	Title = "Spin self",
	Value = false,
	Callback = setSpin,
})
TrollTab:Button({
	Title = "Bring me to target",
	Icon = "move",
	Callback = function()
		local p = st.target and byName(st.target)
		local t = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if t then tpTo(t.CFrame * CFrame.new(0, 0, 3)) end
	end,
})

-- TELEPORT TAB
local TpTab = Window:Tab({ Title = "Teleport", Icon = "map-pin" })

TpTab:Toggle({
	Title = "Click TP (press F)",
	Value = false,
	Callback = function(v) st.clickTp = v end,
})

local tpDrop
tpDrop = TpTab:Dropdown({
	Title = "Teleport to player",
	Values = playerNames(),
	Value = nil,
	Callback = function(v)
		local p = byName(v)
		local t = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if t then tpTo(t.CFrame * CFrame.new(0, 0, 4)) end
	end,
})
TpTab:Button({
	Title = "Refresh players",
	Icon = "refresh-cw",
	Callback = function() pcall(function() tpDrop:Refresh(playerNames()) end) end,
})

TpTab:Section({ Title = "Waypoints" })

local wpName = "point"
local wpDrop

TpTab:Input({
	Title = "Waypoint name",
	Placeholder = "name...",
	Callback = function(v) wpName = v end,
})
TpTab:Button({
	Title = "Save current position",
	Icon = "bookmark",
	Callback = function()
		local hrp = root() if not hrp then return end
		st.waypoints[wpName] = hrp.CFrame
		local names = {}
		for k in pairs(st.waypoints) do table.insert(names, k) end
		pcall(function() wpDrop:Refresh(names) end)
		notify("waypoint", "saved: " .. wpName)
	end,
})
wpDrop = TpTab:Dropdown({
	Title = "Go to waypoint",
	Values = {},
	Value = nil,
	Callback = function(v)
		if st.waypoints[v] then tpTo(st.waypoints[v]) end
	end,
})

-- VISUALS TAB
local VisTab = Window:Tab({ Title = "Visuals", Icon = "eye" })

VisTab:Section({ Title = "ESP" })

VisTab:Toggle({
	Title = "Box / Highlight ESP",
	Value = false,
	Callback = function(v) st.esp.box = v if v then espRefresh() end end,
})
VisTab:Toggle({
	Title = "Name ESP",
	Value = false,
	Callback = function(v) st.esp.name = v if v then espRefresh() end end,
})
VisTab:Toggle({
	Title = "Tracers",
	Value = false,
	Callback = function(v) st.esp.tracer = v if v then espRefresh() end end,
})
VisTab:Toggle({
	Title = "Show distance",
	Value = false,
	Callback = function(v) st.esp.dist = v end,
})
VisTab:Toggle({
	Title = "Team color",
	Value = false,
	Callback = function(v) st.esp.team = v end,
})
VisTab:Colorpicker({
	Title = "ESP color",
	Default = Color3.fromRGB(180, 90, 255),
	Callback = function(c) st.espColor = c end,
})
VisTab:Button({
	Title = "Rebuild ESP",
	Icon = "refresh-cw",
	Callback = espRefresh,
})

VisTab:Section({ Title = "World" })

VisTab:Toggle({
	Title = "Fullbright",
	Value = false,
	Callback = function(v) st.fullbright = v setFullbright(v) end,
})
VisTab:Toggle({
	Title = "No fog",
	Value = false,
	Callback = function(v) st.nofog = v setNoFog(v) end,
})
VisTab:Toggle({
	Title = "X-Ray",
	Value = false,
	Callback = function(v) st.xray = v setXray(v) end,
})
VisTab:Slider({
	Title = "Field of view",
	Step = 1,
	Value = { Min = 40, Max = 120, Default = 70 },
	Callback = function(v) cam.FieldOfView = v end,
})
VisTab:Button({
	Title = "FPS boost (strip graphics)",
	Icon = "gauge",
	Callback = fpsBoost,
})

-- MISC TAB
local MiscTab = Window:Tab({ Title = "Misc", Icon = "settings" })

MiscTab:Toggle({
	Title = "Anti AFK",
	Value = false,
	Callback = function(v) st.antiafk = v end,
})

MiscTab:Section({ Title = "Chat spam" })

MiscTab:Input({
	Title = "Spam text",
	Placeholder = "text...",
	Value = "neked hub",
	Callback = function(v) st.spamText = v end,
})
MiscTab:Slider({
	Title = "Delay (sec)",
	Step = 0.5,
	Value = { Min = 0.5, Max = 10, Default = 1 },
	Callback = function(v) st.spamDelay = v end,
})
MiscTab:Toggle({
	Title = "Spam chat",
	Value = false,
	Callback = function(v) st.spam = v end,
})

MiscTab:Section({ Title = "Tools" })

MiscTab:Button({
	Title = "Infinite yield",
	Icon = "terminal",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
	end,
})
MiscTab:Button({
	Title = "Dex explorer",
	Icon = "folder",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/peyton2465/Dex/master/out.lua"))()
	end,
})
MiscTab:Button({
	Title = "Remote spy",
	Icon = "radio",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/78n/SimpleSpy/main/SimpleSpySource.lua"))()
	end,
})

-- SETTINGS TAB
local SetTab = Window:Tab({ Title = "Settings", Icon = "wrench" })

SetTab:Keybind({
	Title = "UI toggle key",
	Value = "Insert",
	Callback = function(v)
		pcall(function() Window:SetToggleKey(Enum.KeyCode[v]) end)
	end,
})
SetTab:Dropdown({
	Title = "Theme",
	Values = { "Dark", "Light", "Rose", "Plant", "Ocean", "Indigo" },
	Value = "Dark",
	Callback = function(v) pcall(function() WindUI:SetTheme(v) end) end,
})
SetTab:Button({
	Title = "Unload hub",
	Icon = "shredder",
	Callback = function() getgenv().NekedUnload() end,
})

Window:SelectTab(1)

-- UNLOAD
getgenv().NekedUnload = function()
	stopFly()
	setSpin(false)
	setFullbright(false)
	setNoFog(false)
	setXray(false)
	st.af = false
	st.noclip = false
	st.spam = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for p in pairs(espData) do clearEsp(p) end
	if espFolder then espFolder:Destroy() end
	pcall(function() Window:Destroy() end)
	getgenv().NekedUnload = nil
end
