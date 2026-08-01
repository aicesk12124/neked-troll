-- neked hub v3 | windui
-- unload: getgenv().NekedUnload()

if getgenv().NekedUnload then pcall(getgenv().NekedUnload) end

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Players    = game:GetService("Players")
local UIS        = game:GetService("UserInputService")
local RS         = game:GetService("RunService")
local Light      = game:GetService("Lighting")
local TPS        = game:GetService("TeleportService")
local HTTP       = game:GetService("HttpService")
local VU         = game:GetService("VirtualUser")

local plr   = Players.LocalPlayer
local cam   = workspace.CurrentCamera
local mouse = plr:GetMouse()

local conns = {}
local function add(c) conns[#conns+1] = c return c end
local function root() local c = plr.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum()  local c = plr.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function notify(t, c) WindUI:Notify({ Title = t, Content = c, Duration = 4 }) end

-- executor funcs
local fti = firetouchinterest or (getgenv and getgenv().firetouchinterest)
local hasFti = typeof(fti) == "function"

-- fires a touch between two parts without moving anywhere
local function touch(a, b)
	if not (hasFti and a and b) then return false end
	pcall(fti, a, b, 0)
	pcall(fti, a, b, 1)
	pcall(fti, a, b, 0)
	return true
end

-- STATE
local st = {
	ws = 60, wsOn = false,
	jp = 120, jpOn = false,
	grav = 50, gravOn = false,
	infJump = false,
	noclip = false,
	antiVoid = false,
	flying = false, flySpeed = 70, boost = 2.5,
	af = true,
	flingDur = 0.8, flingBusy = false,
	spin = false, spinSpeed = 6,
	orbit = false, orbitRadius = 8, orbitSpeed = 4,
	esp = { box = false, name = false, tracer = false, dist = false, team = false },
	espColor = Color3.fromRGB(180, 90, 255),
	tracerFrom = "Bottom",
	antiafk = false,
	spam = false, spamText = "neked hub", spamDelay = 1,
	clickTp = false,
	target = nil,
	waypoints = {},
}

local keys = {}
local anchor = nil
local moveBusy = false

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
		if not st.spin then bg.CFrame = cam.CFrame end
	end)
end

-- ANTIFLING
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

local function busy()
	return st.flingBusy or st.orbit or moveBusy or (_G.NekedTpBusy == true)
end

local function hardLock(dt)
	if not st.af or busy() then anchor = nil return end
	local hrp = root() if not hrp then anchor = nil return end
	local h = hum()

	if not st.spin then hrp.AssemblyAngularVelocity = Vector3.zero end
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
	if not st.af or busy() then return end
	local c = plr.Character if c then cleanSelf(c) end
	hardLock(dt)
end))
add(RS.RenderStepped:Connect(function(dt) hardLock(dt) end))
add(RS.Heartbeat:Connect(function(dt)
	hardLock(dt)
	if not st.af or busy() then return end
	local h = hum() if h then lockStates(h) end
end))

add(plr.CharacterAdded:Connect(function(c)
	stopFly()
	anchor = nil
	local h = c:WaitForChild("Humanoid", 5)
	if h and st.af then lockStates(h) end
end))
if hum() and st.af then lockStates(hum()) end

-- instant tp (used only where it is safe)
local function tpTo(cf)
	local hrp = root() if not hrp then return end
	_G.NekedTpBusy = true
	anchor = nil
	hrp.CFrame = cf
	task.delay(0.15, function()
		anchor = nil
		_G.NekedTpBusy = false
	end)
end

-- smooth move, looks like normal flying, no anticheat kick
-- speed in studs/sec, stops when close enough or timeout
local function moveTo(pos, speed, stopDist, timeout)
	local hrp = root() if not hrp then return false end
	speed = speed or 60
	stopDist = stopDist or 3
	timeout = timeout or 10

	moveBusy = true
	anchor = nil
	local h = hum()
	local wasPS = h and h.PlatformStand
	if h and not st.flying then h.PlatformStand = true end

	local t0 = os.clock()
	local ok = false
	while true do
		local dt = RS.Heartbeat:Wait()
		hrp = root()
		if not hrp then break end
		local d = pos - hrp.Position
		local dist = d.Magnitude
		if dist <= stopDist then ok = true break end
		if os.clock() - t0 > timeout then break end
		local step = math.min(dist, speed * dt)
		local nextPos = hrp.Position + d.Unit * step
		hrp.CFrame = CFrame.lookAt(nextPos, nextPos + Vector3.new(d.X, 0, d.Z).Unit)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	end

	if h and not st.flying then h.PlatformStand = wasPS or false end
	anchor = nil
	moveBusy = false
	return ok
end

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

-- SPIN (cframe only, no physics)
local spinAngle = 0
add(RS.Heartbeat:Connect(function(dt)
	if not st.spin then return end
	local hrp = root() if not hrp then return end
	local h = hum()
	if h then h.AutoRotate = false end
	spinAngle += st.spinSpeed * dt
	hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, spinAngle, 0)
	hrp.AssemblyAngularVelocity = Vector3.zero
end))

local function setSpin(on)
	st.spin = on
	local h = hum()
	if h and not on then h.AutoRotate = true end
	anchor = nil
end

-- ORBIT
local orbitAngle = 0
add(RS.Heartbeat:Connect(function(dt)
	if not st.orbit then return end
	local hrp = root()
	local p = st.target and Players:FindFirstChild(st.target)
	local t = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not (hrp and t) then return end
	orbitAngle += st.orbitSpeed * dt
	local off = Vector3.new(math.cos(orbitAngle) * st.orbitRadius, 0, math.sin(orbitAngle) * st.orbitRadius)
	hrp.CFrame = CFrame.lookAt(t.Position + off, t.Position)
	hrp.AssemblyLinearVelocity = Vector3.zero
end))

-- ESP
local hasDrawing = (typeof(Drawing) == "table" or typeof(Drawing) == "userdata")

local espFolder = Instance.new("Folder")
espFolder.Name = "\255\254esp"
espFolder.Parent = (gethui and gethui()) or game:GetService("CoreGui")

local espGui = Instance.new("ScreenGui")
espGui.Name = "\255\254eg"
espGui.IgnoreGuiInset = true
espGui.ResetOnSpawn = false
espGui.DisplayOrder = 999
espGui.Parent = espFolder

local espData = {}

local function clearEsp(p)
	local d = espData[p]
	if not d then return end
	if d.hl then d.hl:Destroy() end
	if d.bb then d.bb:Destroy() end
	if d.line then pcall(function() d.line:Remove() end) end
	if d.frame then d.frame:Destroy() end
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
	d.hl.Enabled = false
	d.hl.Adornee = c
	d.hl.Parent = espFolder

	local head = c:FindFirstChild("Head")
	if head then
		d.bb = Instance.new("BillboardGui")
		d.bb.Size = UDim2.fromOffset(220, 34)
		d.bb.StudsOffset = Vector3.new(0, 2.6, 0)
		d.bb.AlwaysOnTop = true
		d.bb.Enabled = false
		d.bb.Adornee = head
		d.bb.Parent = espFolder

		d.txt = Instance.new("TextLabel")
		d.txt.Size = UDim2.fromScale(1, 1)
		d.txt.BackgroundTransparency = 1
		d.txt.Font = Enum.Font.GothamBold
		d.txt.TextSize = 13
		d.txt.TextColor3 = Color3.new(1, 1, 1)
		d.txt.TextStrokeTransparency = 0.35
		d.txt.Parent = d.bb
	end

	if hasDrawing then
		local ok, line = pcall(function() return Drawing.new("Line") end)
		if ok and line then
			line.Thickness = 1.5
			line.Transparency = 1
			line.Color = st.espColor
			line.Visible = false
			d.line = line
		end
	end
	if not d.line then
		d.frame = Instance.new("Frame")
		d.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		d.frame.BorderSizePixel = 0
		d.frame.BackgroundColor3 = st.espColor
		d.frame.Visible = false
		d.frame.ZIndex = 10
		d.frame.Parent = espGui
	end

	espData[p] = d
end

local function espRefresh()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then buildEsp(p) end
	end
end

local function espHookPlayer(p)
	if p == plr then return end
	add(p.CharacterAdded:Connect(function() task.wait(1) buildEsp(p) end))
end
for _, p in ipairs(Players:GetPlayers()) do espHookPlayer(p) end
add(Players.PlayerAdded:Connect(espHookPlayer))
add(Players.PlayerRemoving:Connect(clearEsp))

local function tracerOrigin()
	local vp = cam.ViewportSize
	if st.tracerFrom == "Top" then return Vector2.new(vp.X / 2, 0) end
	if st.tracerFrom == "Center" then return Vector2.new(vp.X / 2, vp.Y / 2) end
	if st.tracerFrom == "Mouse" then return Vector2.new(mouse.X, mouse.Y) end
	return Vector2.new(vp.X / 2, vp.Y)
end

add(RS.RenderStepped:Connect(function()
	local e = st.esp
	local from = tracerOrigin()

	for p, d in pairs(espData) do
		local c = p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local alive = hrp and h and h.Health > 0
		local col = st.espColor
		if e.team and p.Team then col = p.TeamColor.Color end

		if d.hl then
			d.hl.Enabled = e.box and alive and true or false
			d.hl.FillColor = col
			if c and d.hl.Adornee ~= c then d.hl.Adornee = c end
		end

		if d.bb then
			d.bb.Enabled = e.name and alive and true or false
			if d.bb.Enabled and d.txt then
				local txt = p.DisplayName
				if e.dist and root() then
					txt = txt .. "  [" .. math.floor((hrp.Position - root().Position).Magnitude) .. "m]"
				end
				d.txt.Text = txt
				d.txt.TextColor3 = col
			end
			local head = c and c:FindFirstChild("Head")
			if head and d.bb.Adornee ~= head then d.bb.Adornee = head end
		end

		local show = e.tracer and alive
		local sp, on
		if show then sp, on = cam:WorldToViewportPoint(hrp.Position) end

		if d.line then
			if show and on then
				d.line.From = from
				d.line.To = Vector2.new(sp.X, sp.Y)
				d.line.Color = col
				d.line.Visible = true
			else
				d.line.Visible = false
			end
		elseif d.frame then
			if show and on then
				local to = Vector2.new(sp.X, sp.Y)
				local dir = to - from
				local mid = from + dir / 2
				d.frame.Visible = true
				d.frame.BackgroundColor3 = col
				d.frame.Size = UDim2.fromOffset(2, dir.Magnitude)
				d.frame.Position = UDim2.fromOffset(mid.X, mid.Y)
				d.frame.Rotation = math.deg(math.atan2(dir.Y, dir.X)) - 90
			else
				d.frame.Visible = false
			end
		end
	end
end))

-- LIGHTING / GRAPHICS
local saved = {
	bright = Light.Brightness,
	clock = Light.ClockTime,
	fogEnd = Light.FogEnd,
	fogStart = Light.FogStart,
	ambient = Light.Ambient,
	outdoor = Light.OutdoorAmbient,
	shadows = Light.GlobalShadows,
	quality = settings().Rendering.QualityLevel,
}
local atmoDensity = {}
for _, v in ipairs(Light:GetDescendants()) do
	if v:IsA("Atmosphere") then atmoDensity[v] = v.Density end
end

local function setFullbright(on)
	if on then
		Light.Brightness = 3
		Light.ClockTime = 14
		Light.Ambient = Color3.new(1, 1, 1)
		Light.OutdoorAmbient = Color3.new(1, 1, 1)
		Light.GlobalShadows = false
	else
		Light.Brightness = saved.bright
		Light.ClockTime = saved.clock
		Light.Ambient = saved.ambient
		Light.OutdoorAmbient = saved.outdoor
		Light.GlobalShadows = saved.shadows
	end
end

local function setNoFog(on)
	Light.FogEnd = on and 1e6 or saved.fogEnd
	Light.FogStart = on and 1e6 or saved.fogStart
	for v, dens in pairs(atmoDensity) do
		if v and v.Parent then v.Density = on and 0 or dens end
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

local gfxCache = { mat = {}, refl = {}, tex = {}, part = {} }
local gfxStripped = false

local function fpsBoost(quality)
	gfxCache = { mat = {}, refl = {}, tex = {}, part = {} }
	for _, v in ipairs(workspace:GetDescendants()) do
		if v:IsA("BasePart") and not v:IsDescendantOf(plr.Character) then
			gfxCache.mat[v] = v.Material
			gfxCache.refl[v] = v.Reflectance
			v.Material = Enum.Material.SmoothPlastic
			v.Reflectance = 0
		elseif v:IsA("Decal") or v:IsA("Texture") then
			gfxCache.tex[v] = v.Transparency
			v.Transparency = 1
		elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Smoke")
			or v:IsA("Fire") or v:IsA("Sparkles") then
			gfxCache.part[v] = v.Enabled
			v.Enabled = false
		end
	end
	Light.GlobalShadows = false
	if quality and quality > 0 then
		pcall(function() settings().Rendering.QualityLevel = quality end)
	end
	gfxStripped = true
end

local function restoreGfx()
	for v, m in pairs(gfxCache.mat) do if v and v.Parent then v.Material = m end end
	for v, r in pairs(gfxCache.refl) do if v and v.Parent then v.Reflectance = r end end
	for v, t in pairs(gfxCache.tex) do if v and v.Parent then v.Transparency = t end end
	for v, e in pairs(gfxCache.part) do if v and v.Parent then v.Enabled = e end end
	gfxCache = { mat = {}, refl = {}, tex = {}, part = {} }
	Light.GlobalShadows = saved.shadows
	pcall(function() settings().Rendering.QualityLevel = saved.quality end)
	gfxStripped = false
end

-- MISC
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

add(UIS.InputBegan:Connect(function(i, gpe)
	if gpe then return end
	if st.clickTp and i.KeyCode == Enum.KeyCode.F then
		if mouse.Hit then tpTo(mouse.Hit + Vector3.new(0, 3, 0)) end
	end
	keys[i.KeyCode] = true
end))
add(UIS.InputEnded:Connect(function(i) keys[i.KeyCode] = nil end))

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

-- ============ MM2 ============
local MM2_ID = 142823291
local isMM2 = (game.PlaceId == MM2_ID)

local mm2 = {
	esp = false,
	espChams = true,
	coinFarm = false,
	coinMode = "Touch (safest)",
	coinSpeed = 55,
	coinDelay = 0.08,
	coinReturn = true,
	autoGun = false,
	killAura = false, auraRange = 22, auraDelay = 0.2,
	notifyRoles = false,
	data = {},
	lastRole = "",
}

local roleColor = {
	Murderer = Color3.fromRGB(255, 45, 45),
	Sheriff  = Color3.fromRGB(50, 120, 255),
	Hero     = Color3.fromRGB(255, 200, 40),
	Innocent = Color3.fromRGB(60, 235, 120),
}

local function hasItem(p, n)
	local c = p.Character
	local bp = p:FindFirstChildOfClass("Backpack")
	if c and c:FindFirstChild(n) then return true end
	if bp and bp:FindFirstChild(n) then return true end
	return false
end

local function mm2Role(p)
	if hasItem(p, "Knife") then return "Murderer" end
	if hasItem(p, "Gun") then
		if p:GetAttribute("PickedGun") then return "Hero" end
		return "Sheriff"
	end
	return "Innocent"
end

-- equips a tool from backpack and returns it from the character
local function equip(name)
	local c = plr.Character
	local h = hum()
	if not (c and h) then return nil end
	local tool = c:FindFirstChild(name)
	if tool then return tool end
	local bp = plr:FindFirstChildOfClass("Backpack")
	local b = bp and bp:FindFirstChild(name)
	if b then
		pcall(function() h:EquipTool(b) end)
		local t0 = os.clock()
		while os.clock() - t0 < 1 do
			tool = c:FindFirstChild(name)
			if tool then return tool end
			task.wait(0.05)
		end
	end
	return c:FindFirstChild(name)
end

-- fires the stab remote (works even without swinging)
local function stabRemote(knife)
	if not knife then return false end
	local done = false
	if knife:FindFirstChild("Stab") then
		done = pcall(function() knife.Stab:FireServer("Slash") end)
	end
	if not done then
		for _, r in ipairs(knife:GetDescendants()) do
			if r:IsA("RemoteEvent") then
				if pcall(function() r:FireServer("Slash") end) then done = true end
			end
		end
	end
	return done
end

-- the way popular mm2 scripts kill: stab remote + fake touch, no teleport
local function killPlayer(p)
	if p == plr then return false end
	local knife = equip("Knife")
	if not knife then return false, "no knife" end
	local handle = knife:FindFirstChild("Handle") or knife:FindFirstChildWhichIsA("BasePart")
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not (c and h and h.Health > 0 and handle) then return false, "no target" end

	local parts = {}
	for _, n in ipairs({ "HumanoidRootPart", "Torso", "UpperTorso", "Head", "LowerTorso" }) do
		local part = c:FindFirstChild(n)
		if part then table.insert(parts, part) end
	end
	if #parts == 0 then return false, "no parts" end

	if hasFti then
		-- 3 tries, remote first then touch, same order as public scripts
		for _ = 1, 3 do
			stabRemote(knife)
			for _, part in ipairs(parts) do touch(part, handle) end
			RS.Heartbeat:Wait()
			if h.Health <= 0 then return true end
		end
		return h.Health <= 0
	end

	-- no firetouchinterest, fall back to short physical contact
	local hrp = root()
	local t = c:FindFirstChild("HumanoidRootPart")
	if not (hrp and t) then return false end
	local home = hrp.CFrame
	moveBusy = true
	for _ = 1, 6 do
		hrp = root() if not hrp then break end
		hrp.CFrame = t.CFrame * CFrame.new(0, 0, 1.2)
		stabRemote(knife)
		RS.Heartbeat:Wait()
		if h.Health <= 0 then break end
	end
	if root() then root().CFrame = home end
	moveBusy = false
	anchor = nil
	return h.Health <= 0
end

-- gun shot, no movement needed
local function shootAt(pos)
	local g = equip("Gun")
	if not g then return false end
	local ok = pcall(function()
		g.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(1, pos, "AH2")
	end)
	if ok then return true end
	for _, r in ipairs(g:GetDescendants()) do
		if r:IsA("RemoteFunction") then
			if pcall(function() r:InvokeServer(1, pos, "AH2") end) then return true end
		end
	end
	return false
end

-- esp
local function mm2Clear(p)
	local d = mm2.data[p]
	if not d then return end
	if d.hl then d.hl:Destroy() end
	if d.bb then d.bb:Destroy() end
	mm2.data[p] = nil
end

local function mm2Build(p)
	local c = p.Character
	if not c then return end
	mm2Clear(p)
	local d = {}

	d.hl = Instance.new("Highlight")
	d.hl.FillTransparency = 0.55
	d.hl.OutlineTransparency = 0
	d.hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	d.hl.Adornee = c
	d.hl.Enabled = false
	d.hl.Parent = espFolder

	local head = c:FindFirstChild("Head")
	if head then
		d.bb = Instance.new("BillboardGui")
		d.bb.Size = UDim2.fromOffset(240, 36)
		d.bb.StudsOffset = Vector3.new(0, 3, 0)
		d.bb.AlwaysOnTop = true
		d.bb.Enabled = false
		d.bb.Adornee = head
		d.bb.Parent = espFolder

		d.txt = Instance.new("TextLabel")
		d.txt.Size = UDim2.fromScale(1, 1)
		d.txt.BackgroundTransparency = 1
		d.txt.Font = Enum.Font.GothamBold
		d.txt.TextSize = 14
		d.txt.TextStrokeTransparency = 0.3
		d.txt.Parent = d.bb
	end

	mm2.data[p] = d
end

local function mm2Refresh()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then mm2Build(p) end
	end
end

if isMM2 then
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr then
			add(p.CharacterAdded:Connect(function() task.wait(1.2) mm2Build(p) end))
		end
	end
	add(Players.PlayerAdded:Connect(function(p)
		add(p.CharacterAdded:Connect(function() task.wait(1.2) mm2Build(p) end))
	end))
	add(Players.PlayerRemoving:Connect(mm2Clear))
end

add(RS.RenderStepped:Connect(function()
	if not mm2.esp then
		for _, d in pairs(mm2.data) do
			if d.hl then d.hl.Enabled = false end
			if d.bb then d.bb.Enabled = false end
		end
		return
	end
	for p, d in pairs(mm2.data) do
		local c = p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local alive = hrp and h and h.Health > 0
		local role = mm2Role(p)
		local col = roleColor[role]

		if d.hl then
			d.hl.Enabled = alive and mm2.espChams and true or false
			d.hl.FillColor = col
			d.hl.OutlineColor = col
			if c and d.hl.Adornee ~= c then d.hl.Adornee = c end
		end
		if d.bb then
			d.bb.Enabled = alive and true or false
			if d.txt then
				local dist = (hrp and root()) and math.floor((hrp.Position - root().Position).Magnitude) or 0
				d.txt.Text = role:upper() .. "  |  " .. p.DisplayName .. "  [" .. dist .. "m]"
				d.txt.TextColor3 = col
			end
			local head = c and c:FindFirstChild("Head")
			if head and d.bb.Adornee ~= head then d.bb.Adornee = head end
		end
	end
end))

task.spawn(function()
	while task.wait(1) do
		if isMM2 and mm2.notifyRoles then
			local me = mm2Role(plr)
			if me ~= mm2.lastRole then
				mm2.lastRole = me
				local murd, sher
				for _, p in ipairs(Players:GetPlayers()) do
					local r = mm2Role(p)
					if r == "Murderer" then murd = p.DisplayName end
					if r == "Sheriff" then sher = p.DisplayName end
				end
				notify("MM2 | you are " .. me,
					"murderer: " .. (murd or "?") .. " | sheriff: " .. (sher or "?"))
			end
		end
	end
end)

local function findRole(r)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= plr and mm2Role(p) == r then return p end
	end
end

-- coins
local function mm2Coins()
	local t = {}
	local cont = workspace:FindFirstChild("CoinContainer")
	if cont then
		for _, v in ipairs(cont:GetDescendants()) do
			if v:IsA("BasePart") then table.insert(t, v) end
		end
	end
	if #t == 0 then
		for _, v in ipairs(workspace:GetDescendants()) do
			if v:IsA("BasePart") and (v.Name == "Coin" or v.Name == "Coin_Server") then
				table.insert(t, v)
			end
		end
	end
	return t
end

-- nearest first so the route looks natural and is short
local function sortByPath(list, from)
	local out = {}
	local pool = table.clone(list)
	local cur = from
	while #pool > 0 do
		local bi, bd = 1, math.huge
		for i, v in ipairs(pool) do
			local d = (v.Position - cur).Magnitude
			if d < bd then bd, bi = d, i end
		end
		cur = pool[bi].Position
		table.insert(out, table.remove(pool, bi))
	end
	return out
end

-- collects one coin without moving, needs firetouchinterest
local function touchCoin(coin)
	local c = plr.Character
	if not (c and coin) then return false end
	local ok = false
	for _, n in ipairs({ "HumanoidRootPart", "Torso", "UpperTorso", "Head", "Left Leg", "LeftFoot" }) do
		local part = c:FindFirstChild(n)
		if part and touch(part, coin) then ok = true end
	end
	return ok
end

local function farmOnce()
	local hrp = root() if not hrp then return 0 end
	local list = mm2Coins()
	if #list == 0 then return 0 end
	local got = 0

	if mm2.coinMode == "Touch (safest)" and hasFti then
		-- no movement at all, anticheat sees nothing
		for _, coin in ipairs(list) do
			if coin and coin.Parent then
				touchCoin(coin)
				got += 1
				task.wait(mm2.coinDelay)
			end
		end
		return got
	end

	-- smooth flight, speed is limited so the server sees normal movement
	local home = hrp.CFrame
	local route = sortByPath(list, hrp.Position)
	for _, coin in ipairs(route) do
		if not (coin and coin.Parent) then continue end
		if mm2.coinFarm == false and got > 0 then break end
		moveTo(coin.Position + Vector3.new(0, 1, 0), mm2.coinSpeed, 2.5, 8)
		if hasFti then touchCoin(coin) end
		got += 1
		task.wait(mm2.coinDelay)
	end
	if mm2.coinReturn then moveTo(home.Position, mm2.coinSpeed, 3, 10) end
	return got
end

task.spawn(function()
	while task.wait(0.3) do
		if mm2.coinFarm then
			local n = farmOnce()
			if n == 0 then task.wait(2) end
		end
	end
end)

-- dropped gun
local function gunDrop()
	for _, v in ipairs(workspace:GetDescendants()) do
		if v.Name == "GunDrop" then
			if v:IsA("BasePart") then return v end
			local p = v:FindFirstChildWhichIsA("BasePart", true)
			if p then return p end
		end
	end
end

local function grabGun()
	local g = gunDrop()
	if not g then return false end
	local c = plr.Character
	if hasFti and c then
		for _, n in ipairs({ "HumanoidRootPart", "Torso", "UpperTorso", "Head" }) do
			local part = c:FindFirstChild(n)
			if part then touch(part, g) end
		end
		task.wait(0.3)
		if hasItem(plr, "Gun") then plr:SetAttribute("PickedGun", true) return true end
	end
	local hrp = root() if not hrp then return false end
	local home = hrp.Position
	moveTo(g.Position + Vector3.new(0, 1, 0), 60, 2.5, 8)
	task.wait(0.3)
	plr:SetAttribute("PickedGun", true)
	moveTo(home, 60, 3, 8)
	return true
end

task.spawn(function()
	while task.wait(0.5) do
		if mm2.autoGun and not hasItem(plr, "Gun") and not hasItem(plr, "Knife") then
			pcall(grabGun)
		end
	end
end)

-- kill aura, no teleport when firetouchinterest exists
task.spawn(function()
	while task.wait(0.1) do
		if mm2.killAura and hasItem(plr, "Knife") then
			local hrp = root()
			if hrp then
				for _, p in ipairs(Players:GetPlayers()) do
					if p == plr then continue end
					local c = p.Character
					local t = c and c:FindFirstChild("HumanoidRootPart")
					local h = c and c:FindFirstChildOfClass("Humanoid")
					if t and h and h.Health > 0
						and (t.Position - hrp.Position).Magnitude <= mm2.auraRange then
						pcall(killPlayer, p)
					end
				end
				task.wait(mm2.auraDelay)
			end
		end
	end
end)

-- WINDOW
local Window = WindUI:CreateWindow({
	Title = "Neked Hub",
	Icon = "skull",
	Author = "neked",
	Folder = "NekedHub",
	Size = UDim2.fromOffset(600, 470),
	Transparent = true,
	Theme = "Dark",
	SideBarWidth = 165,
	HideSearchBar = false,
})

Window:SetToggleKey(Enum.KeyCode.Insert)
WindUI:Notify({ Title = "Neked Hub", Content = "loaded. Insert - open/close", Duration = 5 })

-- MAIN
local MainTab = Window:Tab({ Title = "Main", Icon = "house" })
MainTab:Paragraph({
	Title = "Neked Hub v3",
	Desc = "Insert - open/close ui. F - click tp (if enabled)." ..
		(isMM2 and " MM2 detected, mm2 tab is active." or " mm2 tab works only in Murder Mystery 2."),
})
MainTab:Paragraph({
	Title = "Executor check",
	Desc = "firetouchinterest: " .. (hasFti and "yes" or "NO (some mm2 funcs will use movement)") ..
		" | Drawing: " .. (hasDrawing and "yes" or "no"),
})
MainTab:Button({ Title = "Rejoin server", Icon = "refresh-cw",
	Callback = function() TPS:Teleport(game.PlaceId, plr) end })
MainTab:Button({ Title = "Server hop", Icon = "shuffle",
	Callback = function() task.spawn(serverHop) end })
MainTab:Button({ Title = "Copy Job ID", Icon = "copy",
	Callback = function() if setclipboard then setclipboard(game.JobId) notify("copied", game.JobId) end end })
MainTab:Button({ Title = "Respawn", Icon = "heart",
	Callback = function() local h = hum() if h then h.Health = 0 end end })

-- PLAYER
local PlayerTab = Window:Tab({ Title = "Player", Icon = "user" })
PlayerTab:Section({ Title = "Movement" })
PlayerTab:Toggle({ Title = "WalkSpeed", Value = false,
	Callback = function(v) st.wsOn = v if not v then local h = hum() if h then h.WalkSpeed = 16 end end end })
PlayerTab:Slider({ Title = "Speed value", Step = 1,
	Value = { Min = 16, Max = 500, Default = 60 }, Callback = function(v) st.ws = v end })
PlayerTab:Toggle({ Title = "JumpPower", Value = false,
	Callback = function(v)
		st.jpOn = v
		if not v then local h = hum()
			if h then if h.UseJumpPower then h.JumpPower = 50 else h.JumpHeight = 7.2 end end end
	end })
PlayerTab:Slider({ Title = "Jump value", Step = 1,
	Value = { Min = 50, Max = 500, Default = 120 }, Callback = function(v) st.jp = v end })
PlayerTab:Toggle({ Title = "Custom gravity", Value = false,
	Callback = function(v) st.gravOn = v if not v then workspace.Gravity = 196.2 end end })
PlayerTab:Slider({ Title = "Gravity value", Step = 1,
	Value = { Min = 0, Max = 400, Default = 50 }, Callback = function(v) st.grav = v end })

PlayerTab:Section({ Title = "Abilities" })
PlayerTab:Toggle({ Title = "Infinite jump", Value = false, Callback = function(v) st.infJump = v end })
PlayerTab:Toggle({ Title = "Noclip", Value = false, Callback = function(v) st.noclip = v end })
PlayerTab:Toggle({ Title = "Anti void", Value = false, Callback = function(v) st.antiVoid = v end })

-- FLY
local FlyTab = Window:Tab({ Title = "Fly", Icon = "plane" })
FlyTab:Toggle({ Title = "Fly", Desc = "WASD + Space/Ctrl, LeftShift - boost", Value = false,
	Callback = function(v) if v then startFly() else stopFly() end end })
FlyTab:Slider({ Title = "Fly speed", Step = 1,
	Value = { Min = 10, Max = 500, Default = 70 }, Callback = function(v) st.flySpeed = v end })
FlyTab:Slider({ Title = "Boost multiplier", Step = 0.5,
	Value = { Min = 1, Max = 10, Default = 2.5 }, Callback = function(v) st.boost = v end })

-- TROLL
local TrollTab = Window:Tab({ Title = "Troll", Icon = "skull" })
TrollTab:Section({ Title = "Antifling" })
TrollTab:Toggle({ Title = "Antifling EXTREME", Value = true,
	Callback = function(v) st.af = v anchor = nil if v then local h = hum() if h then lockStates(h) end end end })

TrollTab:Section({ Title = "Fling" })
local targetDrop = TrollTab:Dropdown({ Title = "Target", Values = playerNames(), Value = nil,
	Callback = function(v) st.target = v end })
TrollTab:Button({ Title = "Refresh list", Icon = "refresh-cw",
	Callback = function() pcall(function() targetDrop:Refresh(playerNames()) end) end })
TrollTab:Slider({ Title = "Fling duration", Step = 0.1,
	Value = { Min = 0.2, Max = 3, Default = 0.8 }, Callback = function(v) st.flingDur = v end })
TrollTab:Button({ Title = "FLING TARGET", Icon = "zap",
	Callback = function()
		local p = st.target and byName(st.target)
		if p and p.Character then task.spawn(flingAt, p.Character) else notify("fling", "no target") end
	end })
TrollTab:Button({ Title = "FLING ALL", Icon = "tornado",
	Callback = function() task.spawn(flingAll) end })

TrollTab:Section({ Title = "Movement troll" })
TrollTab:Toggle({ Title = "Spin", Value = false, Callback = setSpin })
TrollTab:Slider({ Title = "Spin speed", Step = 1,
	Value = { Min = 1, Max = 40, Default = 6 }, Callback = function(v) st.spinSpeed = v end })
TrollTab:Toggle({ Title = "Orbit target", Value = false,
	Callback = function(v) st.orbit = v anchor = nil end })
TrollTab:Slider({ Title = "Orbit radius", Step = 1,
	Value = { Min = 3, Max = 40, Default = 8 }, Callback = function(v) st.orbitRadius = v end })
TrollTab:Slider({ Title = "Orbit speed", Step = 1,
	Value = { Min = 1, Max = 20, Default = 4 }, Callback = function(v) st.orbitSpeed = v end })
TrollTab:Button({ Title = "Fly to target (smooth)", Icon = "move",
	Callback = function()
		local p = st.target and byName(st.target)
		local t = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if t then task.spawn(moveTo, t.Position, 80, 4, 15) end
	end })

-- TELEPORT
local TpTab = Window:Tab({ Title = "Teleport", Icon = "map-pin" })
TpTab:Toggle({ Title = "Click TP (press F)", Value = false, Callback = function(v) st.clickTp = v end })
local tpSmooth = false
TpTab:Toggle({ Title = "Smooth mode (no anticheat kick)", Value = false,
	Callback = function(v) tpSmooth = v end })
local tpDrop = TpTab:Dropdown({ Title = "Teleport to player", Values = playerNames(), Value = nil,
	Callback = function(v)
		local p = byName(v)
		local t = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not t then return end
		if tpSmooth then task.spawn(moveTo, t.Position, 80, 4, 15)
		else tpTo(t.CFrame * CFrame.new(0, 0, 4)) end
	end })
TpTab:Button({ Title = "Refresh players", Icon = "refresh-cw",
	Callback = function() pcall(function() tpDrop:Refresh(playerNames()) end) end })

TpTab:Section({ Title = "Waypoints" })
local wpName = "point"
local wpDrop
TpTab:Input({ Title = "Waypoint name", Placeholder = "name...",
	Callback = function(v) wpName = v end })
TpTab:Button({ Title = "Save current position", Icon = "bookmark",
	Callback = function()
		local hrp = root() if not hrp then return end
		st.waypoints[wpName] = hrp.CFrame
		local names = {}
		for k in pairs(st.waypoints) do table.insert(names, k) end
		pcall(function() wpDrop:Refresh(names) end)
		notify("waypoint", "saved: " .. wpName)
	end })
wpDrop = TpTab:Dropdown({ Title = "Go to waypoint", Values = {}, Value = nil,
	Callback = function(v)
		local cf = st.waypoints[v]
		if not cf then return end
		if tpSmooth then task.spawn(moveTo, cf.Position, 80, 3, 20) else tpTo(cf) end
	end })

-- VISUALS
local VisTab = Window:Tab({ Title = "Visuals", Icon = "eye" })
VisTab:Section({ Title = "ESP" })
VisTab:Toggle({ Title = "Chams / Box ESP", Value = false,
	Callback = function(v) st.esp.box = v if v then espRefresh() end end })
VisTab:Toggle({ Title = "Name ESP", Value = false,
	Callback = function(v) st.esp.name = v if v then espRefresh() end end })
VisTab:Toggle({ Title = "Tracers", Value = false,
	Callback = function(v) st.esp.tracer = v if v then espRefresh() end end })
VisTab:Dropdown({ Title = "Tracer origin", Values = { "Bottom", "Center", "Top", "Mouse" }, Value = "Bottom",
	Callback = function(v) st.tracerFrom = v end })
VisTab:Toggle({ Title = "Show distance", Value = false, Callback = function(v) st.esp.dist = v end })
VisTab:Toggle({ Title = "Team color", Value = false, Callback = function(v) st.esp.team = v end })
VisTab:Colorpicker({ Title = "ESP color", Default = Color3.fromRGB(180, 90, 255),
	Callback = function(c) st.espColor = c end })
VisTab:Button({ Title = "Rebuild ESP", Icon = "refresh-cw", Callback = espRefresh })

VisTab:Section({ Title = "World" })
VisTab:Toggle({ Title = "Fullbright", Value = false, Callback = function(v) setFullbright(v) end })
VisTab:Toggle({ Title = "No fog", Value = false, Callback = function(v) setNoFog(v) end })
VisTab:Toggle({ Title = "X-Ray", Value = false, Callback = function(v) setXray(v) end })
VisTab:Slider({ Title = "Field of view", Step = 1,
	Value = { Min = 40, Max = 120, Default = 70 }, Callback = function(v) cam.FieldOfView = v end })

VisTab:Section({ Title = "Performance" })
local qLevel = 0
VisTab:Slider({ Title = "Quality level (0 = do not touch)", Step = 1,
	Value = { Min = 0, Max = 21, Default = 0 }, Callback = function(v) qLevel = v end })
VisTab:Button({ Title = "FPS boost (strip graphics)", Icon = "gauge",
	Callback = function() fpsBoost(qLevel) notify("fps boost", "applied") end })
VisTab:Button({ Title = "Restore graphics", Icon = "undo-2",
	Callback = function() restoreGfx() notify("graphics", "restored") end })

-- MM2
local MM2Tab = Window:Tab({ Title = "MM2", Icon = "knife" })

MM2Tab:Paragraph({
	Title = isMM2 and "Murder Mystery 2 detected" or "Not in MM2",
	Desc = isMM2 and "all functions are active. no instant teleports are used here."
		or "you are not in Murder Mystery 2, these functions will do nothing.",
})

MM2Tab:Section({ Title = "Role ESP" })
MM2Tab:Toggle({ Title = "Role ESP", Desc = "red murderer, blue sheriff, yellow hero, green innocent", Value = false,
	Callback = function(v) mm2.esp = v if v then mm2Refresh() end end })
MM2Tab:Toggle({ Title = "Chams", Value = true, Callback = function(v) mm2.espChams = v end })
MM2Tab:Toggle({ Title = "Notify roles on round start", Value = false,
	Callback = function(v) mm2.notifyRoles = v end })
MM2Tab:Button({ Title = "Rebuild MM2 ESP", Icon = "refresh-cw", Callback = mm2Refresh })
MM2Tab:Button({ Title = "Who is who", Icon = "list",
	Callback = function()
		local m, s = findRole("Murderer"), findRole("Sheriff")
		notify("MM2 roles",
			"murderer: " .. (m and m.DisplayName or "none") ..
			" | sheriff: " .. (s and s.DisplayName or "none"))
	end })

MM2Tab:Section({ Title = "Coins" })
MM2Tab:Dropdown({ Title = "Farm mode",
	Desc = "Touch does not move you at all, Fly moves at a legit speed",
	Values = { "Touch (safest)", "Fly (legit movement)" }, Value = "Touch (safest)",
	Callback = function(v) mm2.coinMode = v end })
MM2Tab:Toggle({ Title = "Auto farm coins", Value = false,
	Callback = function(v) mm2.coinFarm = v end })
MM2Tab:Slider({ Title = "Fly speed (studs/sec)", Step = 5,
	Value = { Min = 20, Max = 200, Default = 55 }, Callback = function(v) mm2.coinSpeed = v end })
MM2Tab:Slider({ Title = "Delay between coins", Step = 0.02,
	Value = { Min = 0.02, Max = 1, Default = 0.08 }, Callback = function(v) mm2.coinDelay = v end })
MM2Tab:Toggle({ Title = "Return to start (fly mode)", Value = true,
	Callback = function(v) mm2.coinReturn = v end })
MM2Tab:Button({ Title = "Collect all coins once", Icon = "coins",
	Callback = function()
		task.spawn(function()
			local n = farmOnce()
			notify("coins", n > 0 and ("done, " .. n .. " coins") or "no coins found")
		end)
	end })

MM2Tab:Section({ Title = "Sheriff / Gun" })
MM2Tab:Toggle({ Title = "Auto grab dropped gun", Value = false,
	Callback = function(v) mm2.autoGun = v end })
MM2Tab:Button({ Title = "Grab gun now", Icon = "crosshair",
	Callback = function()
		task.spawn(function()
			if not grabGun() then notify("gun", "no dropped gun") end
		end)
	end })
MM2Tab:Button({ Title = "Shoot murderer", Icon = "target",
	Callback = function()
		local m = findRole("Murderer")
		local t = m and m.Character and m.Character:FindFirstChild("HumanoidRootPart")
		if not t then notify("gun", "no murderer found") return end
		if not shootAt(t.Position) then notify("gun", "you have no gun") end
	end })

MM2Tab:Section({ Title = "Murderer" })
MM2Tab:Toggle({ Title = "Kill aura", Desc = "needs the knife, uses touch not teleport", Value = false,
	Callback = function(v) mm2.killAura = v end })
MM2Tab:Slider({ Title = "Aura range", Step = 1,
	Value = { Min = 5, Max = 200, Default = 22 }, Callback = function(v) mm2.auraRange = v end })
MM2Tab:Slider({ Title = "Aura delay", Step = 0.05,
	Value = { Min = 0.05, Max = 1, Default = 0.2 }, Callback = function(v) mm2.auraDelay = v end })
MM2Tab:Button({ Title = "Kill sheriff", Icon = "swords",
	Callback = function()
		task.spawn(function()
			local s = findRole("Sheriff") or findRole("Hero")
			if not s then notify("mm2", "no sheriff") return end
			local ok, why = killPlayer(s)
			notify("mm2", ok and ("killed " .. s.DisplayName) or (why or "failed"))
		end)
	end })
MM2Tab:Button({ Title = "KILL ALL", Icon = "skull",
	Callback = function()
		task.spawn(function()
			if not (hasItem(plr, "Knife")) then notify("mm2", "you have no knife") return end
			local killed = 0
			for _, p in ipairs(Players:GetPlayers()) do
				if p == plr then continue end
				local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 then
					local ok = killPlayer(p)
					if ok then killed += 1 end
					task.wait(0.12)
				end
			end
			notify("mm2", "killed " .. killed .. " players")
		end)
	end })

MM2Tab:Section({ Title = "Movement" })
MM2Tab:Button({ Title = "Fly to murderer", Icon = "map-pin",
	Callback = function()
		local m = findRole("Murderer")
		local t = m and m.Character and m.Character:FindFirstChild("HumanoidRootPart")
		if t then task.spawn(moveTo, t.Position, 70, 5, 20) else notify("mm2", "no murderer") end
	end })
MM2Tab:Button({ Title = "Fly to sheriff", Icon = "map-pin",
	Callback = function()
		local s = findRole("Sheriff") or findRole("Hero")
		local t = s and s.Character and s.Character:FindFirstChild("HumanoidRootPart")
		if t then task.spawn(moveTo, t.Position, 70, 5, 20) else notify("mm2", "no sheriff") end
	end })
MM2Tab:Button({ Title = "Fly up (safe spot)", Icon = "arrow-up",
	Callback = function()
		local hrp = root() if not hrp then return end
		task.spawn(moveTo, hrp.Position + Vector3.new(0, 200, 0), 60, 4, 20)
		notify("mm2", "turn on fly so you do not fall")
	end })

-- MISC
local MiscTab = Window:Tab({ Title = "Misc", Icon = "settings" })
MiscTab:Toggle({ Title = "Anti AFK", Value = false, Callback = function(v) st.antiafk = v end })
MiscTab:Section({ Title = "Chat spam" })
MiscTab:Input({ Title = "Spam text", Placeholder = "text...", Value = "neked hub",
	Callback = function(v) st.spamText = v end })
MiscTab:Slider({ Title = "Delay (sec)", Step = 0.5,
	Value = { Min = 0.5, Max = 10, Default = 1 }, Callback = function(v) st.spamDelay = v end })
MiscTab:Toggle({ Title = "Spam chat", Value = false, Callback = function(v) st.spam = v end })

MiscTab:Section({ Title = "Tools" })
MiscTab:Button({ Title = "Infinite yield", Icon = "terminal",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
	end })
MiscTab:Button({ Title = "Dex explorer", Icon = "folder",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/peyton2465/Dex/master/out.lua"))()
	end })
MiscTab:Button({ Title = "Remote spy", Icon = "radio",
	Callback = function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/78n/SimpleSpy/main/SimpleSpySource.lua"))()
	end })

-- SETTINGS
local SetTab = Window:Tab({ Title = "Settings", Icon = "wrench" })
SetTab:Keybind({ Title = "UI toggle key", Value = "Insert",
	Callback = function(v) pcall(function() Window:SetToggleKey(Enum.KeyCode[v]) end) end })

local themes = {
	"Dark", "Light", "Rose", "Plant", "Red", "Indigo", "Sky", "Violet",
	"Amber", "Emerald", "Midnight", "Crimson", "MonokaiPro", "CottonCandy",
	"Mellowsi", "Rainbow",
}
SetTab:Dropdown({ Title = "Theme", Values = themes, Value = "Dark",
	Callback = function(v) pcall(function() WindUI:SetTheme(v) end) end })
SetTab:Slider({ Title = "UI scale", Step = 0.05,
	Value = { Min = 0.5, Max = 1.5, Default = 1 },
	Callback = function(v) pcall(function() Window:SetUIScale(v) end) end })
SetTab:Button({ Title = "Unload hub", Icon = "shredder",
	Callback = function() getgenv().NekedUnload() end })

Window:SelectTab(1)

-- UNLOAD
getgenv().NekedUnload = function()
	stopFly()
	setSpin(false)
	st.orbit = false
	setFullbright(false)
	setNoFog(false)
	setXray(false)
	if gfxStripped then restoreGfx() end
	st.af = false
	st.noclip = false
	st.spam = false
	mm2.esp = false
	mm2.coinFarm = false
	mm2.killAura = false
	mm2.autoGun = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for p in pairs(espData) do clearEsp(p) end
	for p in pairs(mm2.data) do mm2Clear(p) end
	if espFolder then espFolder:Destroy() end
	pcall(function() Window:Destroy() end)
	getgenv().NekedUnload = nil
end
