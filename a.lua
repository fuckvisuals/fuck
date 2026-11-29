--[[ .lua — Liquid Glass (mini)
	Ctrl — открыть/закрыть меню. Тянуть за заголовок — двигать окно.
	ESP: Innocent / Murderer / Sheriff / Gun (MM2), Silent Aim, Infinite Jump (двойной пробел).
	Silent Aim требует экзекутор с hookmetamethod. ]]

if _G.AEROUZ_CLEANUP then pcall(_G.AEROUZ_CLEANUP) end

local Players, UIS, TS = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("TweenService")
local RS, Lighting = game:GetService("RunService"), game:GetService("Lighting")
local LP = Players.LocalPlayer
local mouse = LP:GetMouse()

local cfg = { espInnocent = true, espMurderer = true, espSheriff = true, espGun = true, sa = false, shoot = true, ij = true, size = 100 }
local conns, running = {}, true
local function on(sig, fn) local c = sig:Connect(fn) conns[#conns + 1] = c return c end
local function new(cls, p, parent) local i = Instance.new(cls) for k, v in pairs(p) do i[k] = v end i.Parent = parent return i end
local function tween(o, t, p) TS:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quint), p):Play() end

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

-- цель: ближайший к курсору; шериф целится только в murderer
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
				local d = (Vector2.new(v.X, v.Y) - m).Magnitude
				if not bd or d < bd then bd, best, bpart = d, hrp.Position + hrp.AssemblyLinearVelocity * 0.1, hrp end
			end
		end
	end
	return best, bpart
end
_G.AEROUZ_AIM = aimPos

if not _G.AEROUZ_HOOKED and hookmetamethod then
	_G.AEROUZ_HOOKED = true
	local nc = newcclosure or function(f) return f end
	local chk = checkcaller or function() return false end
	local REMOTES = { Shoot = true, ShootGun = true, Throw = true, CreateBeam = true } -- имена ремоутов MM2 могут меняться

	local oldIdx
	oldIdx = hookmetamethod(game, "__index", nc(function(self, k)
		if self == mouse and (k == "Hit" or k == "Target") and not chk() then
			local f = _G.AEROUZ_AIM
			local pos, part = f and f()
			if pos then return k == "Hit" and CFrame.new(pos) or part end
		end
		return oldIdx(self, k)
	end))

	local oldNc
	oldNc = hookmetamethod(game, "__namecall", nc(function(self, ...)
		local m = getnamecallmethod()
		if (m == "FireServer" or m == "InvokeServer") and not chk() and REMOTES[self.Name] then
			local f = _G.AEROUZ_AIM
			local pos = f and f()
			if pos then
				local a = table.pack(...)
				for i = a.n, 1, -1 do
					local t = typeof(a[i])
					if t == "Vector3" then a[i] = pos break elseif t == "CFrame" then a[i] = CFrame.new(pos) break end
				end
				return oldNc(self, table.unpack(a, 1, a.n))
			end
		end
		return oldNc(self, ...)
	end))
end

-- R: выстрел точно в murderer, куда бы ты ни смотрел (пистолет в руках или в рюкзаке)
local shooting = false
on(UIS.InputBegan, function(i, gpe)
	if gpe or not cfg.shoot or shooting or i.KeyCode ~= Enum.KeyCode.R then return end
	local c = LP.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local gun = c and (c:FindFirstChild("Gun") or (LP:FindFirstChildOfClass("Backpack") or c):FindFirstChild("Gun"))
	if not (h and gun and murdererPos()) then return end
	shooting = true
	if gun.Parent ~= c then h:EquipTool(gun) task.wait(0.15) end
	forceAim = true
	gun:Activate()
	task.wait(0.35)
	forceAim = false
	shooting = false
end)

-- Infinite Jump: обычный прыжок как всегда, зажатие не бустит, второе нажатие в воздухе — прыжок
local airSince
on(RS.Heartbeat, function()
	local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if h and h.FloorMaterial == Enum.Material.Air then airSince = airSince or os.clock() else airSince = nil end
end)
on(UIS.InputBegan, function(i, gpe)
	if gpe or not cfg.ij or i.KeyCode ~= Enum.KeyCode.Space then return end -- InputBegan не повторяется при удержании
	local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	local root = h and h.RootPart
	if root and airSince and os.clock() - airSince > 0.08 then
		local v = h.UseJumpPower and h.JumpPower or math.sqrt(2 * workspace.Gravity * h.JumpHeight)
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, v, root.AssemblyLinearVelocity.Z)
		h:ChangeState(Enum.HumanoidStateType.Jumping)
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
local function label(text, size, color, font, h)
	return new("TextLabel", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1, Text = text,
		TextColor3 = color, Font = font, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left }, content)
end

local header = label(".lua", 22, Color3.new(1, 1, 1), Enum.Font.GothamBold, 44)

local function section(t)
	local l = label(t:upper(), 11, Color3.fromRGB(200, 205, 225), Enum.Font.GothamBold, 26)
	l.TextTransparency = 0.3
end

local function toggle(text, key, color)
	local row = new("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, content)
	new("TextLabel", { Size = UDim2.new(1, -60, 1, 0), BackgroundTransparency = 1, Text = text, TextColor3 = color or Color3.new(1, 1, 1),
		Font = Enum.Font.GothamMedium, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left }, row)
	local sw = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(51, 31),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, row)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, sw)
	local knob = new("Frame", { Size = UDim2.fromOffset(27, 27), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, sw)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
	local function paint(v, instant)
		local g = { BackgroundColor3 = v and Color3.fromRGB(52, 199, 89) or Color3.fromRGB(120, 120, 128) }
		local k = { Position = UDim2.fromOffset(v and 22 or 2, 2) }
		if instant then for p, val in pairs(g) do sw[p] = val end for p, val in pairs(k) do knob[p] = val end
		else tween(sw, 0.25, g) tween(knob, 0.25, k) end
	end
	paint(cfg[key], true)
	sw.Activated:Connect(function() cfg[key] = not cfg[key] paint(cfg[key]) end)
end

section("ESP")
toggle("Innocent", "espInnocent", COL.Innocent)
toggle("Murderers", "espMurderer", COL.Murderer)
toggle("Sheriff", "espSheriff", COL.Sheriff)
toggle("Gun ESP", "espGun", COL.Gun)
section("Бой")
toggle("Silent Aim", "sa")
toggle("R — выстрел в Murderer", "shoot")
section("Движение")
toggle("Infinite Jump (2× пробел)", "ij")
section("Размер окна")

-- ползунок размера
local sl = new("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 }, content)
local track = new("TextButton", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, -48, 0, 6),
	BackgroundColor3 = Color3.fromRGB(120, 120, 128), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, sl)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
local bar = new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromRGB(10, 132, 255), BorderSizePixel = 0 }, track)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22),
	BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, track)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
local pct = new("TextLabel", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(40, 20),
	BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamMedium, TextSize = 13, Text = "100%" }, sl)

local SMIN, SMAX = 60, 140
local function setSize(a)
	a = math.clamp(a, 0, 1)
	cfg.size = math.floor(SMIN + (SMAX - SMIN) * a + 0.5)
	scale.Scale = cfg.size / 100
	bar.Size, knob.Position = UDim2.fromScale(a, 1), UDim2.fromScale(a, 0.5)
	pct.Text = cfg.size .. "%"
end
setSize((cfg.size - SMIN) / (SMAX - SMIN))

local sliding, dragging, dragOff = false, false, Vector2.zero
local function isPress(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
local function fromInput(i) setSize((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X) end
on(track.InputBegan, function(i) if isPress(i) then sliding = true fromInput(i) end end)
on(header.InputBegan, function(i)
	if isPress(i) then dragging, dragOff = true, UIS:GetMouseLocation() - (win.AbsolutePosition + win.AbsoluteSize / 2) end
end)
on(UIS.InputChanged, function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
	if sliding then fromInput(i)
	elseif dragging then
		local p = UIS:GetMouseLocation() - dragOff
		win.Position = UDim2.fromOffset(p.X, p.Y)
	end
end)
on(UIS.InputEnded, function(i) if isPress(i) then sliding, dragging = false, false end end)

-- открыть / закрыть по Ctrl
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

-- живое стекло + реакция на курсор
on(RS.RenderStepped, function()
	if not open then return end
	local m, c = UIS:GetMouseLocation(), win.AbsolutePosition + win.AbsoluteSize / 2
	rim.Rotation = math.deg(math.atan2(m.Y - c.Y, m.X - c.X))
	fill.Rotation = 55 + 22 * math.sin(os.clock() * 0.35)
	fill.Offset = Vector2.new(0.12 * math.sin(os.clock() * 0.21), 0.12 * math.cos(os.clock() * 0.27))
end)

--------------------------------------------------------------------
_G.AEROUZ_CLEANUP = function()
	running, cfg.sa, forceAim = false, false, false
	_G.AEROUZ_AIM = nil
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, p in ipairs(Players:GetPlayers()) do
		local h = p.Character and p.Character:FindFirstChild("_esp")
		if h then h:Destroy() end
	end
	blur:Destroy()
	gui:Destroy()
end
