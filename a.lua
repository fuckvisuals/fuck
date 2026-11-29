--[[ .lua — Liquid Glass (mini) v2
	Ctrl — открыть/закрыть меню. Тянуть за заголовок — двигать окно.
	ESP: Innocent / Murderer / Sheriff / Gun (MM2), Silent Aim, Infinite Jump.
	R — выстрел в Murderer. Silent Aim требует экзекутор с hookmetamethod.
	NEW: FOV-круг (плавный), туман, частицы мира, иконки разделов, плавные анимации. ]]

if _G.AEROUZ_CLEANUP then pcall(_G.AEROUZ_CLEANUP) end

local Players, UIS, TS = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("TweenService")
local RS, Lighting = game:GetService("RunService"), game:GetService("Lighting")
local LP = Players.LocalPlayer
local mouse = LP:GetMouse()

local cfg = {
	espInnocent = true, espMurderer = true, espSheriff = true, espGun = true,
	sa = false, shoot = true, ij = true,
	fovEnabled = true, fovRadius = 130,
	fog = false, fogDensity = 0.4,
	particles = false, particlesAmount = 50,
	size = 100,
}

local conns, running = {}, true
local function on(sig, fn) local c = sig:Connect(fn) conns[#conns + 1] = c return c end
local function new(cls, p, parent) local i = Instance.new(cls) for k, v in pairs(p) do i[k] = v end i.Parent = parent return i end
local function tween(o, t, p) return TS:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), p):Play() end

local COL = {
	Innocent = Color3.fromRGB(52, 199, 89), Murderer = Color3.fromRGB(255, 69, 58),
	Sheriff = Color3.fromRGB(10, 132, 255), Gun = Color3.fromRGB(255, 204, 0),
}

--------------------------------------------------------------------
-- ЛОГИКА: роли, ESP, Silent Aim, Infinite Jump
--------------------------------------------------------------------
local function role(p)
	local c, b = p.Character, p:FindFirstChildOfClass("Backpack")
	local function has(n) return (c and c:FindFirstChild(n)) or (b and b:FindFirstChild(n)) end
	if has("Knife") then return "Murderer" end
	if has("Gun") then return "Sheriff" end
	return "Innocent"
end

local function setHl(parent, adornee, color, want)
	local hl = parent:FindFirstChild("_esp")
	if not want then if hl then hl:Destroy() end return end
	if not hl then
		hl = new("Highlight", { Name = "_esp", Adornee = adornee, FillTransparency = 0.55, OutlineTransparency = 0,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop }, parent)
	end
	hl.FillColor, hl.OutlineColor = color, color
end

task.spawn(function()
	local n = 0
	while running do
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p ~= LP and p.Character
			if c then
				local h = c:FindFirstChildOfClass("Humanoid")
				local r = role(p)
				setHl(c, c, COL[r], cfg["esp" .. r] and h and h.Health > 0)
			end
		end
		n += 1
		if n % 4 == 0 then
			local gd = workspace:FindFirstChild("GunDrop", true)
			if gd then
				local part = gd:IsA("BasePart") and gd or gd:FindFirstChildWhichIsA("BasePart", true)
				if part then setHl(part, part, COL.Gun, cfg.espGun) end
			end
		end
		task.wait(0.25)
	end
end)

-- ЦЕЛЬ
local forceAim = false
local function murdererPos()
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p ~= LP and p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if hrp and h and h.Health > 0 and role(p) == "Murderer" then
			return hrp.Position + hrp.AssemblyLinearVelocity * 0.1, hrp
		end
	end
end

local function aimPos()
	if forceAim then return murdererPos() end
	if not cfg.sa then return end
	local cam, m, mine = workspace.CurrentCamera, UIS:GetMouseLocation(), role(LP)
	local best, bd, bpart
	for _, p in ipairs(Players:GetPlayers()) do
		local c = p ~= LP and p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if hrp and h and h.Health > 0 and (mine ~= "Sheriff" or role(p) == "Murderer") then
			local v, vis = cam:WorldToViewportPoint(hrp.Position)
			if vis then
				-- проверка FOV-круга
				local dist = (Vector2.new(v.X, v.Y) - m).Magnitude
				if cfg.fovEnabled and dist > cfg.fovRadius then continue end
				if not bd or dist < bd then
					bd, best, bpart = dist, hrp.Position + hrp.AssemblyLinearVelocity * 0.1, hrp
				end
			end
		end
	end
	return best, bpart
end
_G.AEROUZ_AIM = aimPos

-- SILENT AIM — универсальный хук
if not _G.AEROUZ_HOOKED and hookmetamethod then
	_G.AEROUZ_HOOKED = true
	local nc = newcclosure or function(f) return f end
	local chk = checkcaller or function() return false end

	-- 1) mouse.Hit / mouse.Target
	local oldIdx
	oldIdx = hookmetamethod(game, "__index", nc(function(self, k)
		if self == mouse and (k == "Hit" or k == "Target" or k == "UnitRay") and not chk() then
			local f = _G.AEROUZ_AIM
			local pos, part = f and f()
			if pos then
				if k == "Hit" then return CFrame.new(pos) end
				if k == "Target" then return part end
				if k == "UnitRay" then
					local o = workspace.CurrentCamera.CFrame.Position
					return Ray.new(o, (pos - o).Unit)
				end
			end
		end
		return oldIdx(self, k)
	end))

	-- 2) namecall — FireServer / InvokeServer / Raycast / Ray / FindPartOnRay
	local oldNc
	oldNc = hookmetamethod(game, "__namecall", nc(function(self, ...)
		local m = getnamecallmethod()
		if not chk() and (m == "FireServer" or m == "InvokeServer" or m == "Raycast" or m == "FindPartOnRay") then
			local f = _G.AEROUZ_AIM
			local pos = f and f()
			if pos then
				local a = table.pack(...)
				for i = a.n, 1, -1 do
					local t = typeof(a[i])
					if t == "Vector3" then a[i] = pos break
					elseif t == "CFrame" then a[i] = CFrame.new(pos) break
					elseif t == "Ray" then
						a[i] = Ray.new(a[i].Origin, (pos - a[i].Origin).Unit * (pos - a[i].Origin).Magnitude)
						break
					end
				end
				return oldNc(self, table.unpack(a, 1, a.n))
			end
		end
		return oldNc(self, ...)
	end))
end

-- R — выстрел в Murderer
local shooting = false
local function fireGun()
	local c = LP.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local bag = LP:FindFirstChildOfClass("Backpack")
	local gun = (c and c:FindFirstChild("Gun")) or (bag and bag:FindFirstChild("Gun"))
	local target = murdererPos()
	if not (h and gun and target) then return end

	shooting = true
	if gun.Parent ~= c then
		h:EquipTool(gun)
		task.wait(0.12)
	end
	forceAim = true

	-- попытка 1: обычная активация
	pcall(function() gun:Activate() end)

	-- попытка 2: найти ремоут внутри инструмента и выстрелить с целью
	local rem = gun:FindFirstChildWhichIsA("RemoteEvent") or gun:FindFirstChildWhichIsA("RemoteFunction")
	if rem then
		pcall(function()
			if rem:IsA("RemoteEvent") then rem:FireServer(target)
			else rem:InvokeServer(target) end
		end)
	end

	-- попытка 3: поиск ремоута по имени во всём дереве персонажа
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("RemoteEvent") and (d.Name:lower():find("shoot") or d.Name:lower():find("fire")) then
			pcall(function() d:FireServer(target) end)
			break
		end
	end

	task.wait(0.35)
	forceAim = false
	shooting = false
end

on(UIS.InputBegan, function(i, gpe)
	if gpe or not cfg.shoot or shooting or i.KeyCode ~= Enum.KeyCode.R then return end
	fireGun()
end)

-- INFINITE JUMP
local airSince
on(RS.Heartbeat, function()
	local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if h and h.FloorMaterial == Enum.Material.Air then airSince = airSince or os.clock() else airSince = nil end
end)
on(UIS.InputBegan, function(i, gpe)
	if gpe or not cfg.ij or i.KeyCode ~= Enum.KeyCode.Space then return end
	local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	local root = h and h.RootPart
	if root and airSince and os.clock() - airSince > 0.08 then
		local v = h.UseJumpPower and h.JumpPower or math.sqrt(2 * workspace.Gravity * h.JumpHeight)
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, v, root.AssemblyLinearVelocity.Z)
		h:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

--------------------------------------------------------------------
-- FOV-КРУГ (плавный, Drawing)
--------------------------------------------------------------------
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1.5
fovCircle.Color = Color3.fromRGB(10, 132, 255)
fovCircle.Filled = false
fovCircle.Transparency = 0.75
fovCircle.NumSides = 64
fovCircle.Visible = false

local fovCurrent = cfg.fovRadius
on(RS.RenderStepped, function(dt)
	local target = (cfg.sa and cfg.fovEnabled) and cfg.fovRadius or 0
	fovCurrent = fovCurrent + (target - fovCurrent) * math.min(dt * 8, 1)
	if fovCurrent < 0.5 then
		fovCircle.Visible = false
	else
		fovCircle.Visible = true
		fovCircle.Radius = fovCurrent
		fovCircle.Position = UIS:GetMouseLocation()
	end
end)

--------------------------------------------------------------------
-- ТУМАН
--------------------------------------------------------------------
local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.35
atmosphere.Offset = 0.1
atmosphere.Color = Color3.fromRGB(199, 199, 199)
atmosphere.Decay = Color3.fromRGB(106, 112, 125)
atmosphere.Glare = 0
atmosphere.Haze = 1.5
atmosphere.Parent = Lighting

local fogBackup = {
	Start = Lighting.FogStart, End = Lighting.FogEnd, Color = Lighting.FogColor,
	AtmDensity = atmosphere.Density,
}

local function applyFog()
	if cfg.fog then
		local d = cfg.fogDensity
		tween(Lighting, 0.4, {
			FogStart = 0,
			FogEnd = math.max(50, 800 * (1 - d)),
			FogColor = Color3.fromRGB(120, 130, 150),
		})
		tween(atmosphere, 0.4, { Density = d * 0.8 })
	else
		tween(Lighting, 0.4, {
			FogStart = fogBackup.Start,
			FogEnd = fogBackup.End,
			FogColor = fogBackup.Color,
		})
		tween(atmosphere, 0.4, { Density = fogBackup.AtmDensity })
	end
end

--------------------------------------------------------------------
-- ЧАСТИЦЫ МИРА
--------------------------------------------------------------------
local particlePart = Instance.new("Part")
particlePart.Name = "_aerouz_particles"
particlePart.Anchored = true
particlePart.CanCollide = false
particlePart.Transparency = 1
particlePart.Size = Vector3.new(1, 1, 1)
particlePart.Parent = workspace

local particleAttach = Instance.new("Attachment", particlePart)
local emitter = Instance.new("ParticleEmitter", particleAttach)
emitter.Texture = "rbxassetid://243098098" -- мягкая частица
emitter.Rate = 0
emitter.Speed = NumberRange.new(1, 3)
emitter.Lifetime = NumberRange.new(3, 6)
emitter.Rotation = NumberRange.new(0, 360)
emitter.RotSpeed = NumberRange.new(-30, 30)
emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 1) })
emitter.Color = ColorSequence.new(Color3.fromRGB(200, 220, 255))
emitter.LightEmission = 0.6
emitter.LightInfluence = 0

local function applyParticles()
	emitter.Rate = cfg.particles and cfg.particlesAmount or 0
	if cfg.particles then
		local cam = workspace.CurrentCamera
		if cam then
			particlePart.CFrame = cam.CFrame * CFrame.new(0, 0, -15) * CFrame.Angles(math.rad(-90), 0, 0)
		end
	end
end

on(RS.RenderStepped, function()
	if cfg.particles then
		local cam = workspace.CurrentCamera
		if cam then
			particlePart.CFrame = CFrame.lookAt(cam.CFrame.Position + cam.CFrame.LookVector * 12, cam.CFrame.Position + cam.CFrame.LookVector * 13)
		end
	end
end)

--------------------------------------------------------------------
-- UI: liquid glass
--------------------------------------------------------------------
local gui = new("ScreenGui", { Name = ".lua", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999 }, nil)
if not pcall(function() gui.Parent = (gethui and gethui()) or LP:WaitForChild("PlayerGui") end) or not gui.Parent then
	gui.Parent = LP:WaitForChild("PlayerGui")
end
local blur = new("BlurEffect", { Size = 0 }, Lighting)

local win = new("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, GroupTransparency = 0,
}, gui)
local scale = new("UIScale", { Scale = 1 }, win)
new("UICorner", { CornerRadius = UDim.new(0, 28) }, win)
local bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(24, 28, 48),
	BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 0 }, win)
new("UICorner", { CornerRadius = UDim.new(0, 28) }, bg)
local fill = new("UIGradient", { Rotation = 55, Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 160, 190)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 65, 90)) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0.55) }) }, bg)
local stroke = new("UIStroke", { Thickness = 1.4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, win)
local rim = new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.4, 0.85), NumberSequenceKeypoint.new(0.7, 0.9), NumberSequenceKeypoint.new(1, 0.2) }) }, stroke)

local content = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, win)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 16), PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, content)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, content)

local order = 0
local function nextOrder() order += 1 return order end

local header = new("TextLabel", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1,
	Text = ".lua", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Left }, content)

-- ИКОНКА РАЗДЕЛА через ImageLabel (rbxassetid, SVG→PNG)
-- Roblox не умеет SVG напрямую: загрузи свой SVG на roblox.com/create и подставь ID.
local ICONS = {
	esp     = "rbxassetid://6035048265",   -- глаз
	combat  = "rbxassetid://6023426926",   -- меч
	move    = "rbxassetid://6023777649",   -- бег
	visual  = "rbxassetid://6023562689",   -- палитра
	settings= "rbxassetid://6031091004",   -- шестерёнка
}

local function section(title, iconId)
	local row = new("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, content)
	if iconId then
		new("ImageLabel", { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(0, 6), BackgroundTransparency = 1,
			Image = iconId, ImageColor3 = Color3.fromRGB(180, 190, 220) }, row)
	end
	new("TextLabel", { Position = UDim2.fromOffset(iconId and 22 or 0, 0), Size = UDim2.new(1, -(iconId and 22 or 0), 1, 0),
		BackgroundTransparency = 1, Text = title:upper(), TextColor3 = Color3.fromRGB(200, 205, 225),
		Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 0.3 }, row)
end

local function toggle(text, key, color)
	local row = new("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, content)
	new("TextLabel", { Size = UDim2.new(1, -60, 1, 0), BackgroundTransparency = 1, Text = text,
		TextColor3 = color or Color3.new(1, 1, 1), Font = Enum.Font.GothamMedium, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left }, row)
	local sw = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(51, 31), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, row)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, sw)
	local knob = new("Frame", { Size = UDim2.fromOffset(27, 27), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, sw)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
	local function paint(v, instant)
		local g = { BackgroundColor3 = v and Color3.fromRGB(52, 199, 89) or Color3.fromRGB(120, 120, 128) }
		local k = { Position = UDim2.fromOffset(v and 22 or 2, 2) }
		if instant then for p, val in pairs(g) do sw[p] = val end for p, val in pairs(k) do knob[p] = val end
		else tween(sw, 0.3, g) tween(knob, 0.3, k) end
	end
	paint(cfg[key], true)
	sw.Activated:Connect(function() cfg[key] = not cfg[key] paint(cfg[key]); if key == "fog" then applyFog() end; if key == "particles" then applyParticles() end end)
end

local function slider(text, key, min, max, onchange)
	local row = new("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1 }, content)
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = text,
		TextColor3 = Color3.fromRGB(220, 220, 230), Font = Enum.Font.GothamMedium, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left }, row)
	local track = new("TextButton", { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -48, 0, 6),
		BackgroundColor3 = Color3.fromRGB(120, 120, 128), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, row)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	local bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(10, 132, 255), BorderSizePixel = 0 }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
	local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
	local val = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 22), Size = UDim2.fromOffset(44, 18),
		BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamMedium, TextSize = 12, Text = "" }, row)

	local function setVal(v)
		v = math.clamp(v, min, max)
		cfg[key] = v
		local a = (v - min) / (max - min)
		bar.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		val.Text = tostring(math.floor(v + 0.5))
		if onchange then onchange(v) end
	end
	setVal(cfg[key])

	local press, off = false, Vector2.zero
	local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	local function fromIn(i) setVal(min + (max - min) * ((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X)) end
	on(track.InputBegan, function(i) if isPress(i) then press = true fromIn(i) end end)
	on(UIS.InputChanged, function(i)
		if not press then return end
		if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then fromIn(i) end
	end)
	on(UIS.InputEnded, function(i) if isPress(i) then press = false end end)
	return setVal
end

section("ESP", ICONS.esp)
toggle("Innocent", "espInnocent", COL.Innocent)
toggle("Murderers", "espMurderer", COL.Murderer)
toggle("Sheriff", "espSheriff", COL.Sheriff)
toggle("Gun ESP", "espGun", COL.Gun)

section("Бой", ICONS.combat)
toggle("Silent Aim", "sa")
toggle("R — выстрел в Murderer", "shoot")

section("Движение", ICONS.move)
toggle("Infinite Jump (2× пробел)", "ij")

section("Визуал", ICONS.visual)
toggle("FOV круг", "fovEnabled")
slider("FOV радиус", "fovRadius", 40, 400)
toggle("Туман", "fog")
slider("Плотность тумана %", "fogDensity", 0.05, 1, function() if cfg.fog then applyFog() end end)
toggle("Частицы мира", "particles")
slider("Частиц в сек", "particlesAmount", 5, 200, function() if cfg.particles then applyParticles() end end)

section("Настройки", ICONS.settings)
slider("Размер окна %", "size", 60, 140, function(v) scale.Scale = v / 100 end)
scale.Scale = cfg.size / 100

-- перетаскивание
local dragging, dragOff = false, Vector2.zero
on(header.InputBegan, function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragOff = UIS:GetMouseLocation() - (win.AbsolutePosition + win.AbsoluteSize / 2)
	end
end)
on(UIS.InputChanged, function(i)
	if not dragging then return end
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
		local p = UIS:GetMouseLocation() - dragOff
		win.Position = UDim2.fromOffset(p.X, p.Y)
	end
end)
on(UIS.InputEnded, function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
end)

-- открыть / закрыть
local open = true
local function setOpen(v)
	open = v
	if v then win.Visible = true end
	tween(win, 0.35, { GroupTransparency = v and 0 or 1 })
	tween(blur, 0.4, { Size = v and 14 or 0 })
	if not v then task.delay(0.36, function() if not open then win.Visible = false end end) end
end
setOpen(true)
on(UIS.InputBegan, function(i, gpe)
	if not gpe and (i.KeyCode == Enum.KeyCode.LeftControl or i.KeyCode == Enum.KeyCode.RightControl) then setOpen(not open) end
end)

-- живое стекло
on(RS.RenderStepped, function()
	if not open then return end
	local m, c = UIS:GetMouseLocation(), win.AbsolutePosition + win.AbsoluteSize / 2
	rim.Rotation = math.deg(math.atan2(m.Y - c.Y, m.X - c.X))
	fill.Rotation = 55 + 22 * math.sin(os.clock() * 0.35)
	fill.Offset = Vector2.new(0.12 * math.sin(os.clock() * 0.21), 0.12 * math.cos(os.clock() * 0.27))
end)

applyFog()
applyParticles()

--------------------------------------------------------------------
_G.AEROUZ_CLEANUP = function()
	running, cfg.sa, forceAim = false, false, false
	_G.AEROUZ_AIM = nil
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, p in ipairs(Players:GetPlayers()) do
		local h = p.Character and p.Character:FindFirstChild("_esp")
		if h then h:Destroy() end
	end
	pcall(function() fovCircle:Remove() end)
	pcall(function() emitter:Destroy() particleAttach:Destroy() particlePart:Destroy() end)
	pcall(function() atmosphere:Destroy() end)
	tween(Lighting, 0.3, { FogStart = fogBackup.Start, FogEnd = fogBackup.End, FogColor = fogBackup.Color })
	blur:Destroy()
	gui:Destroy()
end