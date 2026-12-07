-- FUCKFREE MM2 UI adaptation. Local ESP and camera tools; no game-specific hit redirection.
-- Gun activation and live MM2 compatibility have not been verified.
local RunService = game:GetService("RunService")
if not RunService:IsClient() then return end
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
if not player then Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); player = Players.LocalPlayer end
if not player then return end
local playerGui = player:WaitForChild("PlayerGui")
local GUI_NAME = "FUCKFREE_MM2"
local LOADER_NAME = "FUCKFREE_Loading"
local SAVE_ATTRIBUTE = "FUCKFREE_Profiles_v1"
local TARGET_TAG = "FUCKFREE_PracticeTarget"
if playerGui:FindFirstChild(GUI_NAME) or playerGui:FindFirstChild(LOADER_NAME) then
	return
end

local F = {}
local UI = {}
local World = {}
local Config = {profiles = {}, active = "Default"}
local settings
local state = {
	alive = true, ready = false, menu = false, tab = "Combat", query = "",
	search = false, expanded = {}, held = {}, themeBindings = setmetatable({}, {__mode = "k"}),
	connections = {}, hudRows = {}, capture = nil,
}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function slider(key, title, low, high, step, default, suffix)
	return {kind = "slider", key = key, title = title, low = low, high = high, step = step, default = default, suffix = suffix or ""}
end

local function choice(key, title, values, default)
	return {kind = "choice", key = key, title = title, values = values, default = default or values[1]}
end

local function check(key, title, default)
	return {kind = "check", key = key, title = title, default = default or false}
end

local function field(key, title, placeholder)
	return {kind = "field", key = key, title = title, placeholder = placeholder, default = ""}
end

local aimParts = {"Head", "Upper Torso", "Midpoint"}
local modules = {
	{id = "esp", tab = "Visuals", title = "Player ESP", note = "Boxes, names, health and skeletons", options = {
		check("box", "Box ESP", true), check("name", "Name ESP", true), check("health", "Health Bar", true),
		check("bones", "Skeleton ESP", false), check("roles", "Color by visible tools", true),
		slider("distance", "Max distance", 50, 600, 25, 250, " studs"),
	}},
	{id = "aim", tab = "Combat", title = "Aimbot", note = "Smooth camera tracking on visible characters", options = {
		slider("fov", "Field of view", 20, 400, 5, 140, " px"), slider("smooth", "Smoothness", 1, 20, 1, 9),
		choice("part", "Target part", aimParts), check("los", "Require line of sight", true), check("ring", "Show field of view", true),
	}},
	{id = "silent", tab = "Combat", title = "Silent Aim", note = "Local target preview; no hit redirection in MM2", options = {
		slider("fov", "Field of view", 20, 400, 5, 125, " px"), slider("accuracy", "Hit probability", 0, 100, 1, 85, "%"),
		check("target", "Show selected target", true),
	}},
	{id = "trigger", tab = "Combat", title = "Trigger Bot", note = "Activates equipped gun on a visible character", options = {
		slider("delay", "Trigger delay", 0, 750, 10, 160, " ms"),
	}},
	{id = "airJump", tab = "Movement", title = "Infinity Jump", note = "One ordinary jump per Space press", options = {}},
	{id = "speed", tab = "Movement", title = "WalkSpeed", note = "Set local character movement speed", options = {
		slider("speed", "Walk speed", 4, 64, 1, 16, " studs/s"),
	}},
	{id = "sprint", tab = "Movement", title = "Auto Sprint", note = "Sprint automatically while moving", options = {
		slider("factor", "Speed multiplier", 110, 200, 5, 145, "%"),
	}},
	{id = "jump", tab = "Movement", title = "Jump Power", note = "Adjust the height of your jump", options = {
		slider("height", "Jump height", 40, 240, 5, 100, "%"),
	}},
	{id = "camera", tab = "Visuals", title = "Camera FOV", note = "Set the camera's viewing angle", options = {
		slider("fov", "Viewing angle", 40, 110, 1, 82, "°"),
	}},
	{id = "crosshair", tab = "Visuals", title = "Custom Crosshair", note = "Draw a configurable center reticle", options = {
		choice("shape", "Shape", {"Cross", "Dot", "Ring"}), slider("size", "Size", 3, 20, 1, 8, " px"),
		slider("gap", "Center gap", 0, 12, 1, 4, " px"), check("accent", "Use accent color"),
	}},
	{id = "fullbright", tab = "Visuals", title = "Fullbright", note = "Lift ambient light and shadows", options = {
		slider("brightness", "Brightness", 1, 5, 0.1, 2.8),
	}},
	{id = "fog", tab = "Visuals", title = "No Fog", note = "Improve long-distance visibility", options = {}},
	{id = "motion", tab = "Visuals", title = "Motion Blur", note = "Soften the view during camera turns", options = {
		slider("amount", "Blur intensity", 1, 20, 1, 8),
	}},
	{id = "color", tab = "Visuals", title = "Color Correction", note = "Tune contrast, saturation and tint", options = {
		slider("contrast", "Contrast", -50, 50, 1, 12, "%"), slider("sat", "Saturation", -100, 100, 1, -12, "%"),
		choice("tint", "Tint", {"Neutral", "Cool", "Warm"}, "Cool"),
	}},
	{id = "bloom", tab = "Visuals", title = "Bloom", note = "Add a soft glow to bright surfaces", options = {
		slider("intensity", "Intensity", 0, 100, 1, 24, "%"), slider("size", "Spread", 8, 56, 1, 24),
		slider("threshold", "Threshold", 30, 200, 5, 105, "%"),
	}},
	{id = "highlight", tab = "Visuals", title = "Player Highlight", note = "Outline tagged practice models", options = {
		choice("color", "Outline color", {"Accent", "Ice", "White", "Amber"}),
		check("visible", "Visible surfaces only", true),
	}},
	{id = "night", tab = "Visuals", title = "Night Mode", note = "Preview your map in moonlight", options = {
		slider("hour", "Hour", 0, 23, 1, 0, ":00"),
	}},
	{id = "sky", tab = "Visuals", title = "Custom Sky", note = "Set the atmosphere or six skybox faces", options = {
		choice("preset", "Atmosphere", {"Steel", "Dusk", "Glacier"}),
		slider("stars", "Stars", 0, 3000, 100, 1200),
		field("faces", "Asset IDs · Bk, Dn, Ft, Lf, Rt, Up", "123, 456, 789, 123, 456, 789"),
	}},
	{id = "range", tab = "Misc", title = "Practice Range", note = "Spawn five reusable test targets near you", options = {
		slider("distance", "Distance", 14, 60, 1, 25, " studs"), check("motion", "Move the outer targets"),
	}},
	{id = "role", tab = "Misc", title = "Practice Role", note = "Simulate a role when the map has no Role attribute", options = {
		choice("role", "Local role", {"Sheriff", "Innocent", "Murderer"}),
	}},
	{id = "feedback", tab = "Misc", title = "Hit Feedback", note = "Show hit markers and range statistics", options = {}},
}

local definitions = {}
for _, def in ipairs(modules) do
	definitions[def.id] = def
end

local generalSettings = {
	choice("theme", "Theme", {"AMOLED", "Dark Glass", "Gray Glass", "White Glass", "Custom RGB"}, "Dark Glass"),
	slider("menuScale", "Menu scale", 60, 140, 5, 100, "%"),
	slider("blur", "Blur strength", 0, 36, 1, 19),
	slider("animation", "Animation speed", 50, 160, 5, 100, "%"),
	slider("opacity", "Background opacity", 38, 100, 1, 82, "%"),
	slider("font", "Font size", 85, 125, 5, 100, "%"),
	check("performance", "Performance mode"),
	field("accent", "Accent color · hex", "#B9CEF5"),
	field("custom", "Custom theme color · hex", "#1F2637"),
}

local hudSettings = {
	check("hud", "Show active binds", true),
	slider("hudScale", "Size", 65, 155, 5, 100, "%"),
	slider("hudOpacity", "Background opacity", 15, 100, 1, 75, "%"),
}

local function make(class, parent, props)
	local instance = Instance.new(class)
	for name, value in pairs(props or {}) do
		instance[name] = value
	end
	instance.Parent = parent
	return instance
end

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(state.connections, connection)
	return connection
end

local function round(value, step)
	return math.floor(value / step + 0.5) * step
end

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function cleanHex(value)
	if type(value) ~= "string" then return nil end
	local digits = string.match(value, "^%s*#?(%x%x%x%x%x%x)%s*$")
	return digits and ("#" .. string.upper(digits)) or nil
end

local function cleanFaces(value)
	if type(value) ~= "string" or #value > 160 then return nil end
	if string.match(value, "^%s*$") then return "" end
	local result = {}
	for _, raw in ipairs(string.split(value, ",")) do
		local id = string.match(raw, "^%s*(%d+)%s*$")
		if not id or #id > 18 or tonumber(id) == 0 then return nil end
		table.insert(result, id)
	end
	return #result == 6 and table.concat(result, ", ") or nil
end

local keyNames = {Ctrl = true}
for _, key in ipairs(Enum.KeyCode:GetEnumItems()) do
	if key.Name ~= "Unknown" and not string.match(key.Name, "^Button") and not string.match(key.Name, "^Thumbstick") then
		keyNames[key.Name] = true
	end
end

local function normalizeKey(key)
	if key == "LeftControl" or key == "RightControl" then return "Ctrl" end
	if type(key) == "string" and keyNames[key] then return key end
	return nil
end

local function cleanValue(option, value)
	if option.kind == "slider" and finite(value) then
		return math.clamp(round(value, option.step), option.low, option.high)
	elseif option.kind == "check" and type(value) == "boolean" then
		return value
	elseif option.kind == "choice" and table.find(option.values, value) then
		return value
	elseif option.kind == "field" then
		if option.key == "faces" then return cleanFaces(value) or option.default end
		return cleanHex(value) or option.default
	end
	return option.default
end

local function makeProfile(raw)
	local src = type(raw) == "table" and raw or {}
	local sourceModules = type(src.modules) == "table" and src.modules or {}
	local profile = {modules = {}, menuKey = normalizeKey(src.menuKey) or "Ctrl"}
	for _, group in ipairs({generalSettings, hudSettings}) do
		for _, option in ipairs(group) do
			profile[option.key] = cleanValue(option, src[option.key])
		end
	end
	for _, def in ipairs(modules) do
		local data = type(sourceModules[def.id]) == "table" and sourceModules[def.id] or {}
		local key = data.key == nil and def.key or normalizeKey(data.key)
		local entry = {key = key ~= profile.menuKey and (key or false) or false, mode = data.mode == "Hold" and "Hold" or "Toggle"}
		if type(data.enabled) == "boolean" then
			entry.enabled = data.enabled
		else
			entry.enabled = def.id == "role" or def.id == "feedback"
		end
		local options = type(data.options) == "table" and data.options or {}
		entry.options = {}
		for _, option in ipairs(def.options) do
			entry.options[option.key] = cleanValue(option, options[option.key])
		end
		profile.modules[def.id] = entry
	end
	for _, key in ipairs({"menuX", "menuY", "hudX", "hudY", "windowW", "windowH"}) do
		if finite(src[key]) then profile[key] = math.clamp(src[key], -4096, 4096) end
	end
	return profile
end

local function profileName(value)
	if type(value) ~= "string" then return nil end
	local trimmed = string.match(value, "^%s*(.-)%s*$")
	local length = utf8.len(trimmed)
	if not length or length < 1 or length > 24 or string.find(trimmed, "%c") then return nil end
	return trimmed
end

function Config.decode(raw)
	if type(raw) ~= "string" or #raw > 60000 then return nil end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(decoded) ~= "table" or decoded.version ~= 1 or type(decoded.profiles) ~= "table" then
		return nil
	end
	local profiles, count = {}, 0
	for name, profile in pairs(decoded.profiles) do
		if profileName(name) == name and type(profile) == "table" then
			profiles[name] = makeProfile(profile)
			count += 1
			if count >= 12 then break end
		end
	end
	if count == 0 then return nil end
	local active = type(decoded.active) == "string" and profiles[decoded.active] and decoded.active or next(profiles)
	return profiles, active
end

function Config.encode()
	return HttpService:JSONEncode({version = 1, active = Config.active, profiles = Config.profiles})
end

function Config.flush()
	if not settings then return end
	Config.profiles[Config.active] = makeProfile(settings)
	local ok, encoded = pcall(Config.encode)
	if ok then pcall(player.SetAttribute, player, SAVE_ATTRIBUTE, encoded) end
end

function Config.autosave()
	Config.due = time() + 0.35
end

local P = {
	AMOLED = {base = rgb(10, 10, 13), side = rgb(18, 18, 22), card = rgb(26, 27, 33)},
	["Dark Glass"] = {base = rgb(22, 25, 33), side = rgb(27, 33, 44), card = rgb(42, 49, 63)},
	["Gray Glass"] = {base = rgb(39, 41, 46), side = rgb(49, 53, 60), card = rgb(67, 72, 80)},
	["White Glass"] = {base = rgb(228, 233, 243), side = rgb(219, 226, 238), card = rgb(251, 252, 255), light = true},
}

local WHITE = rgb(255, 255, 255)
local INK = rgb(13, 17, 25)
local ICE = rgb(189, 211, 251)
local function palette()
	local base = P[settings.theme]
	if not base then
		local custom = Color3.fromHex(settings.custom ~= "" and settings.custom or "#1F2637")
		local light = custom.R * 0.2126 + custom.G * 0.7152 + custom.B * 0.0722 > 0.52
		base = {base = custom, side = custom:Lerp(light and INK or WHITE, 0.08), card = custom:Lerp(WHITE, 0.16), light = light}
	end
	local light = base.light
	local accent = Color3.fromHex(settings.accent ~= "" and settings.accent or (light and "#36558C" or "#B9CEF5"))
	return {
		base = base.base, side = base.side, card = base.card, hover = base.card:Lerp(light and accent or WHITE, 0.12),
		text = light and INK or rgb(242, 246, 255), muted = light and rgb(59, 72, 96) or rgb(163, 175, 196),
		border = light and rgb(84, 109, 151) or rgb(187, 207, 237), accent = accent, light = light,
		accentInk = accent.R * 0.2126 + accent.G * 0.7152 + accent.B * 0.0722 > 0.54 and INK or WHITE,
		error = light and rgb(155, 51, 39) or rgb(244, 169, 153),
	}
end

local theme = P["Dark Glass"]

local function themed(instance, property, token)
	instance[property] = theme[token]
	local map = state.themeBindings[instance]
	if not map then
		map = {}
		state.themeBindings[instance] = map
	end
	map[property] = token
	return instance
end

function UI.retheme()
	theme = palette()
	for instance, properties in pairs(state.themeBindings) do
		if instance.Parent then
			for property, token in pairs(properties) do
				instance[property] = theme[token]
			end
		else
			state.themeBindings[instance] = nil
		end
	end
	for instance, size in pairs(UI.fonts) do
		if instance.Parent then instance.TextSize = round(size * settings.font / 100, 1) else UI.fonts[instance] = nil end
	end
	if UI.shell then
		UI.shell.BackgroundTransparency = 1 - settings.opacity / 100
		UI.hudPanel.BackgroundTransparency = 1 - settings.hudOpacity / 100
		UI.hudScale.Scale = settings.hudScale / 100 * (UI.hudFit or 1)
	end
end

UI.fonts = setmetatable({}, {__mode = "k"})
local function frame(parent, props)
	return make("Frame", parent, props or {BackgroundTransparency = 1, BorderSizePixel = 0})
end

local function corner(instance, radius)
	return make("UICorner", instance, {CornerRadius = UDim.new(0, radius)})
end

local function outline(instance, transparency, thickness)
	return themed(make("UIStroke", instance, {
		Transparency = transparency, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}), "Color", "border")
end

local function label(parent, value, size, weight, token)
	local object = make("TextLabel", parent, {
		BackgroundTransparency = 1, BorderSizePixel = 0, Text = value, TextSize = size,
		Font = weight or Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.fonts[object] = size
	return themed(object, "TextColor3", token or "text")
end

local function button(parent, value, size)
	local object = make("TextButton", parent, {
		AutoButtonColor = false, BorderSizePixel = 0, Text = value or "", TextSize = size or 12,
		Font = Enum.Font.GothamMedium, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.fonts[object] = size or 12
	return themed(object, "TextColor3", "text")
end

local function tween(object, duration, goal, style)
	local seconds = settings and duration * 100 / settings.animation or duration
	if settings and settings.performance then seconds *= 0.55 end
	local animation = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal)
	animation:Play()
	return animation
end

local function at(object, x, y, width, height)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
	return object
end

local function fill(object, x, y, widthOffset, heightOffset)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.new(1, widthOffset, 1, heightOffset)
	return object
end

local strokes = {
		close = {{5,5,13,13}, {13,5,5,13}}, search = {{11.5,11.5,15,15}, {8,8,4.5}},
		combat = {{9,9,5.5}, {9,1,9,5}, {9,13,9,17}, {1,9,5,9}, {13,9,17,9}},
		movement = {{10,1,3,10}, {3,10,8,10}, {8,10,7,17}, {7,17,15,7}, {15,7,10,7}, {10,7,10,1}},
		visuals = {{1,9,5,5}, {5,5,9,4}, {9,4,13,5}, {13,5,17,9}, {17,9,13,13}, {13,13,9,14}, {9,14,5,13}, {5,13,1,9}, {9,9,2.4}},
		misc = {{4,4,1.3}, {9,4,1.3}, {14,4,1.3}, {4,9,1.3}, {9,9,1.3}, {14,9,1.3}, {4,14,1.3}, {9,14,1.3}, {14,14,1.3}},
		hud = {{2,3,16,3}, {16,3,16,13}, {16,13,2,13}, {2,13,2,3}, {6,16,12,16}, {9,13,9,16}},
		binds = {{2,5,16,5}, {16,5,16,13}, {16,13,2,13}, {2,13,2,5}, {5,8,6,8}, {8.5,8,9.5,8}, {12,8,13,8}, {6,10.5,12,10.5}},
		configs = {{2,5,7,5}, {7,5,9,7}, {9,7,16,7}, {16,7,16,14}, {16,14,2,14}, {2,14,2,5}},
		settings = {{2,4,16,4}, {2,9,16,9}, {2,14,16,14}, {6,2,6,6}, {12,7,12,11}, {7,12,7,16}},
		down = {{4,7,9,12}, {9,12,14,7}}, left = {{11,4,6,9}, {6,9,11,14}}, right = {{7,4,12,9}, {12,9,7,14}},
		resize = {{12,16,16,12}, {6,16,16,6}}, key = {{6,6,3.6}, {8.5,8.5,15,15}, {13,13,15.5,10.5}},
		mark = {{5,14,5,4}, {5,4,13,4}, {5,8.5,11,8.5}},
}

local function icon(parent, name, token)
	local container = frame(parent)
	container.Size = UDim2.fromOffset(18, 18)
	for _, path in ipairs(strokes[name]) do
		local x, y, a, b = table.unpack(path)
		if b then
			local dx, dy = a - x, b - y
			local line = themed(frame(container, {
				Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 0.6, 1.45), BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x + a) / 2, (y + b) / 2),
				Rotation = math.deg(math.atan2(dy, dx)),
			}), "BackgroundColor3", token or "muted")
			corner(line, 2)
		else
			local circle = at(frame(container), x - a, y - a, a * 2, a * 2)
			corner(circle, 20)
			if a < 1.5 then
				circle.BackgroundTransparency = 0
				themed(circle, "BackgroundColor3", token or "muted")
			else
				themed(outline(circle, 0, 1.15), "Color", token or "muted")
			end
		end
	end
	return container
end

local function centeredIcon(parent, name, token)
	local object = icon(parent, name, token)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Position = UDim2.fromScale(0.5, 0.5)
	return object
end

function F.active(id)
	local entry = settings.modules[id]
	return entry.enabled and (entry.mode ~= "Hold" or not entry.key or state.held[id] == true)
end

local function options(id)
	return settings.modules[id].options
end

local function softButton(parent, value, callback)
	local object = button(parent, value)
	object.BackgroundTransparency = 0.42
	themed(object, "BackgroundColor3", "card")
	corner(object, 8)
	outline(object, 0.83)
	object.MouseEnter:Connect(function()
		tween(object, 0.15, {BackgroundColor3 = theme.hover, BackgroundTransparency = 0.16})
	end)
	object.MouseLeave:Connect(function()
		tween(object, 0.18, {BackgroundColor3 = theme.card, BackgroundTransparency = 0.42})
	end)
	if callback then object.Activated:Connect(callback) end
	return object
end

local function textBox(parent, value, placeholder)
	local box = make("TextBox", parent, {
		AutoLocalize = false, ClearTextOnFocus = false, TextEditable = true,
		BackgroundTransparency = 0.42, BorderSizePixel = 0, Font = Enum.Font.Gotham,
		TextSize = 12, Text = value, PlaceholderText = placeholder, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	UI.fonts[box] = 12
	themed(box, "BackgroundColor3", "card")
	themed(box, "TextColor3", "text")
	themed(box, "PlaceholderColor3", "muted")
	corner(box, 8)
	outline(box, 0.83)
	make("UIPadding", box, {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)})
	return box
end

local function switch(parent, get, set)
	local controller = {}
	local object = button(parent)
	object.Size = UDim2.fromOffset(36, 20)
	object.BackgroundTransparency = 0.12
	corner(object, 12)
	outline(object, 0.74)
	local knob = at(frame(object, {BorderSizePixel = 0}), 3, 3, 14, 14)
	corner(knob, 8)
	local previousEnabled
	local function update(animate)
		local enabled = get()
		if previousEnabled == enabled then return end
		previousEnabled = enabled
		local trackToken = enabled and "accent" or "side"
		local knobToken = enabled and "accentInk" or "muted"
		if animate then
			tween(object, 0.18, {BackgroundColor3 = theme[trackToken]})
			tween(knob, 0.22, {Position = UDim2.fromOffset(enabled and 19 or 3, 3), BackgroundColor3 = theme[knobToken]}, Enum.EasingStyle.Back)
		else
			knob.Position = UDim2.fromOffset(enabled and 19 or 3, 3)
		end
		local trackPrevious, knobPrevious = object.BackgroundColor3, knob.BackgroundColor3
		themed(object, "BackgroundColor3", trackToken)
		themed(knob, "BackgroundColor3", knobToken)
		if animate then
			object.BackgroundColor3, knob.BackgroundColor3 = trackPrevious, knobPrevious
		end
	end
	controller.object = object
	controller.update = update
	object.Activated:Connect(function()
		set(not get())
		update(true)
	end)
	update(false)
	return controller
end

local function positionRight(object, right, y, width, height)
	object.AnchorPoint = Vector2.new(1, 0)
	object.Position = UDim2.new(1, -right, 0, y)
	object.Size = UDim2.fromOffset(width, height)
	return object
end

local function split(parent, y)
	local line = frame(parent, {BorderSizePixel = 0, BackgroundTransparency = 0.86, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1)})
	themed(line, "BackgroundColor3", "border")
	return line
end

local function control(parent, def, get, set)
	local row = frame(parent)
	row.Size = UDim2.new(1, 0, 0, def.kind == "field" and 53 or 34)
	local caption = label(row, def.title, 11, Enum.Font.GothamMedium, "muted")
	caption.Size = UDim2.new(0.52, -4, 1, 0)
	if def.kind == "slider" then
		local value = positionRight(label(row, "", 11, Enum.Font.GothamMedium), 0, 0, 55, 34)
		value.TextXAlignment = Enum.TextXAlignment.Right
		local track = button(row)
		track.Position = UDim2.new(0.53, 0, 0, 6)
		track.Size = UDim2.new(0.47, -58, 0, 22)
		track.Active = true
		local rail = frame(track, {Position = UDim2.new(0, 0, 0.5, -2), Size = UDim2.new(1, 0, 0, 4), BorderSizePixel = 0, BackgroundTransparency = 0.74})
		themed(rail, "BackgroundColor3", "border")
		corner(rail, 4)
		local progress = frame(rail, {BorderSizePixel = 0})
		themed(progress, "BackgroundColor3", "accent")
		corner(progress, 4)
		local handle = frame(rail, {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), BorderSizePixel = 0})
		themed(handle, "BackgroundColor3", "accent")
		corner(handle, 8)
		local function refresh()
			local number = get()
			local ratio = (number - def.low) / (def.high - def.low)
			progress.Size = UDim2.fromScale(ratio, 1)
			handle.Position = UDim2.fromScale(ratio, 0.5)
			local timeValue = def.suffix == ":00" and string.format("%02d", number)
			value.Text = (timeValue or (def.step < 1 and string.format("%.1f", number) or tostring(round(number, 1)))) .. def.suffix
		end
		local function slide(x)
			if not track.Parent then return end
			local ratio = math.clamp((x - rail.AbsolutePosition.X) / math.max(1, rail.AbsoluteSize.X), 0, 1)
			local target = math.clamp(round(def.low + ratio * (def.high - def.low), def.step), def.low, def.high)
			if target ~= get() then set(target) end
			refresh()
		end
		track.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				state.pointer = {input = input, move = function(position) slide(position.X) end}
				slide(input.Position.X)
			end
		end)
		refresh()
	elseif def.kind == "choice" then
		local object = softButton(row, get())
		positionRight(object, 0, 4, 111, 26)
		local function step(direction)
			local current = table.find(def.values, get()) or 1
			set(def.values[(current - 1 + direction) % #def.values + 1])
			object.Text = get()
		end
		object.Activated:Connect(function() step(1) end)
		object.MouseButton2Click:Connect(function() step(-1) end)
		local chevron = icon(object, "right")
		positionRight(chevron, 3, 4, 18, 18)
		make("UIPadding", object, {PaddingRight = UDim.new(0, 14)})
	elseif def.kind == "check" then
		local toggle = switch(row, get, set)
		positionRight(toggle.object, 0, 7, 36, 20)
	elseif def.kind == "field" then
		caption.Size = UDim2.new(1, 0, 0, 21)
		local box = textBox(row, get(), def.placeholder)
		box.Position = UDim2.fromOffset(0, 23)
		box.Size = UDim2.new(1, 0, 0, 26)
		box.FocusLost:Connect(function()
			local validate = def.key == "faces" and cleanFaces or cleanHex
			local valid = validate(box.Text)
			if box.Text == "" then valid = "" end
			if valid ~= nil then
				set(valid)
			else
				UI.message(def.key == "faces" and "Enter six numeric skybox IDs in the displayed order." or "Enter a color as #RRGGBB.", true)
			end
			box.Text = get()
		end)
	end
	return row
end

local function list(parent, padding)
	return make("UIListLayout", parent, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, padding)})
end

local function surface(parent, radius)
	local object = frame(parent, {BorderSizePixel = 0, BackgroundTransparency = 0.40})
	themed(object, "BackgroundColor3", "card")
	corner(object, radius or 13)
	outline(object, 0.84)
	return object
end

local function glass(parent, background, radius, opacity)
	local panel = frame(parent, {BorderSizePixel = 0, BackgroundTransparency = opacity})
	themed(panel, "BackgroundColor3", background)
	corner(panel, radius)
	outline(panel, 0.63)
	local reflection = frame(panel, {BorderSizePixel = 0, BackgroundColor3 = WHITE})
	fill(reflection, 1, 1, -2, -2)
	corner(reflection, radius - 1)
	make("UIGradient", reflection, {
		Rotation = 106, Color = ColorSequence.new(rgb(207, 220, 246), WHITE),
		Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.91), NumberSequenceKeypoint.new(0.22, 0.973), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 0.979)}),
	})
	return panel
end

local function glassMark(parent, size)
	local logo = frame(parent, {BorderSizePixel = 0, BackgroundColor3 = rgb(17, 19, 24), Size = UDim2.fromOffset(size, size)})
	corner(logo, math.floor(size * 0.27))
	make("UIStroke", logo, {Color = rgb(172, 186, 213), Transparency = 0.55, Thickness = 1})
	make("UIGradient", logo, {Rotation = 122, Color = ColorSequence.new(rgb(146, 155, 180), rgb(79, 84, 100))})
	local letter = make("TextLabel", logo, {
		BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, Text = "F", TextColor3 = WHITE,
		TextSize = math.floor(size * 0.66), Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, -1),
	})
	make("UIGradient", letter, {
		Rotation = 103, Color = ColorSequence.new({ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.40, rgb(222, 230, 249)), ColorSequenceKeypoint.new(0.60, rgb(121, 135, 161)), ColorSequenceKeypoint.new(1, WHITE)}),
	})
	return logo
end

local order = {"Combat", "Movement", "Visuals", "Misc", "HUD", "Binds", "Configs", "Settings"}
local pageNotes = {
	Combat = "Aim and hit-testing tools for the practice range", Movement = "Character movement during this playtest",
	Visuals = "Camera, environment and target presentation", Misc = "Practice range and local test controls",
	HUD = "Active binds overlay", Binds = "Keyboard shortcuts and activation modes",
	Configs = "Manage named playtest profiles", Settings = "Appearance and client controls",
}

function UI.buildShell()
	UI.gui = make("ScreenGui", playerGui, {
		Name = GUI_NAME, DisplayOrder = 95, IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	UI.practiceHit = make("BindableEvent", UI.gui, {Name = "PracticeHit"})
	UI.reticleLayer = frame(UI.gui, {Name = "PracticeOverlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)})
	UI.hud = make("CanvasGroup", UI.gui, {Name = "ActiveBinds", BackgroundTransparency = 1, Visible = false, GroupTransparency = 1, Size = UDim2.fromOffset(206, 38), ZIndex = 3})
	UI.hudScale = make("UIScale", UI.hud, {Scale = settings.hudScale / 100})
	UI.hudPanel = glass(UI.hud, "base", 13, 1 - settings.hudOpacity / 100)
	UI.hudPanel.Size = UDim2.fromScale(1, 1)
	UI.hudHeader = frame(UI.hudPanel, {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 33)})
	local hudIcon = icon(UI.hudHeader, "binds", "accent")
	hudIcon.Position = UDim2.fromOffset(10, 8)
	at(label(UI.hudHeader, "ACTIVE BINDS", 10, Enum.Font.GothamBold, "muted"), 34, 0, 154, 33)
	UI.hudList = fill(frame(UI.hudPanel), 10, 34, -20, -34)
	list(UI.hudList, 2)
	UI.dimmer = make("TextButton", UI.gui, {Name = "Backdrop", Text = "", AutoButtonColor = false, Modal = true, Selectable = false,
		BackgroundColor3 = rgb(6, 9, 15), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, Active = true, ZIndex = 8})
	UI.window = make("CanvasGroup", UI.gui, {
		Name = "Menu", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, Visible = false, GroupTransparency = 1, Size = UDim2.fromOffset(940, 590), ZIndex = 9,
	})
	UI.windowScale = make("UIScale", UI.window)
	UI.shell = glass(UI.window, "base", 16, 1 - settings.opacity / 100)
	fill(UI.shell, 1, 1, -2, -2)
	local gleam = frame(UI.shell, {BorderSizePixel = 0, BackgroundColor3 = rgb(217, 227, 250), Position = UDim2.new(0.18, 0, 0, 0), Size = UDim2.new(0.65, 0, 0, 1)})
	make("UIGradient", gleam, {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.52, 0.30), NumberSequenceKeypoint.new(1, 1)})})
	local drag = frame(UI.shell, {BackgroundTransparency = 1, Size = UDim2.new(1, -286, 0, 63)})
	at(glassMark(drag, 34), 18, 14, 34, 34)
	at(label(drag, "FUCKFREE", 15, Enum.Font.GothamBold), 64, 12, 136, 21)
	at(label(drag, "MM2 CLIENT", 9, Enum.Font.GothamMedium, "muted"), 64, 34, 136, 13)
	local version = surface(drag)
	at(version, 175, 20, 51, 22)
	local versionLabel = label(version, "V1.0", 10, Enum.Font.GothamMedium, "muted")
	versionLabel.Size = UDim2.fromScale(1, 1)
	versionLabel.TextXAlignment = Enum.TextXAlignment.Center
	UI.profile = positionRight(label(UI.shell, "", 11, Enum.Font.GothamMedium, "muted"), 111, 15, 150, 32)
	UI.profile.TextXAlignment = Enum.TextXAlignment.Right
	local search = positionRight(softButton(UI.shell, "", function() UI.searchToggle() end), 60, 15, 35, 32)
	centeredIcon(search, "search")
	local close = positionRight(softButton(UI.shell, "", function() UI.setMenu(false) end), 17, 15, 35, 32)
	centeredIcon(close, "close")
	UI.searchBox = at(textBox(UI.shell, "", "Search modules by name or feature"), 245, 15, 285, 32)
	UI.searchBox.Size = UDim2.new(1, -504, 0, 32)
	UI.searchBox.Visible = false
	UI.searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		state.query = UI.searchBox.Text
		if state.search and state.menu then UI.requestPage(false) end
	end)
	UI.searchBox.FocusLost:Connect(function(enter)
		if enter and state.search then UI.requestPage(false) end
	end)
	split(UI.shell, 62)
	UI.nav = frame(UI.shell, {Position = UDim2.fromOffset(10, 72), Size = UDim2.new(0, 159, 1, -84), BackgroundTransparency = 0.49, BorderSizePixel = 0})
	themed(UI.nav, "BackgroundColor3", "side")
	corner(UI.nav, 11)
	local navStroke = outline(UI.nav, 0.92)
	navStroke.Thickness = 1
	at(label(UI.nav, "FEATURES", 9, Enum.Font.GothamBold, "muted"), 13, 7, 138, 23)
	at(label(UI.nav, "CLIENT", 9, Enum.Font.GothamBold, "muted"), 13, 180, 138, 23)
	UI.selector = frame(UI.nav, {BackgroundTransparency = 0.55, BorderSizePixel = 0, Size = UDim2.fromOffset(143, 31), Position = UDim2.fromOffset(8, 31)})
	themed(UI.selector, "BackgroundColor3", "card")
	corner(UI.selector, 8)
	outline(UI.selector, 0.84)
	local selectedBar = at(frame(UI.selector, {BorderSizePixel = 0}), 0, 8, 2, 15)
	themed(selectedBar, "BackgroundColor3", "accent")
	corner(selectedBar, 3)
	UI.navButtons = {}
	for index, tab in ipairs(order) do
		local y = index <= 4 and 31 + (index - 1) * 35 or 205 + (index - 5) * 35
		local row = at(button(UI.nav), 8, y, 143, 31)
		icon(row, string.lower(tab)).Position = UDim2.fromOffset(10, 6)
		local name = at(label(row, tab, 12, Enum.Font.GothamMedium, "muted"), 37, 0, 103, 31)
		UI.navButtons[tab] = {y = y, name = name}
		row.Activated:Connect(function()
			if state.tab == tab and not state.search then return end
			state.tab = tab
			UI.searchToggle(false, true)
			UI.requestPage(true)
		end)
	end
	UI.navFoot = label(UI.nav, "OPEN MENU    CTRL", 9, Enum.Font.GothamMedium, "muted")
	UI.navFoot.Position = UDim2.new(0, 13, 1, -28)
	UI.navFoot.Size = UDim2.fromOffset(135, 20)
	UI.body = frame(UI.shell, {BackgroundTransparency = 1, Position = UDim2.fromOffset(183, 73), Size = UDim2.new(1, -199, 1, -113), ClipsDescendants = true})
	UI.footer = label(UI.shell, "", 10, Enum.Font.GothamMedium, "muted")
	UI.footer.Position = UDim2.new(0, 183, 1, -32)
	UI.footer.Size = UDim2.new(1, -230, 0, 22)
	local grip = frame(UI.shell, {BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(28, 28)})
	centeredIcon(grip, "resize")
	drag.InputBegan:Connect(function(input) UI.startDrag(input, "menu") end)
	grip.InputBegan:Connect(function(input) UI.startDrag(input, "size") end)
	UI.hudHeader.InputBegan:Connect(function(input) UI.startDrag(input, "hud") end)
	drag.Active, grip.Active, UI.hudHeader.Active = true, true, true
end

function UI.message(value, isError, sticky)
	if not UI.footer then return end
	UI.footer.Text = value
	themed(UI.footer, "TextColor3", isError and "error" or "muted")
	UI.messageDue = not sticky and (time() + 3.4) or nil
end

function UI.layout()
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
	if view.X < 2 or view.Y < 2 then view = Vector2.new(1280, 720) end
	local inset = GuiService:GetGuiInset()
	local top = math.max(10, inset.Y + 2)
	local width = math.clamp(settings.windowW or 940, 780, 1230)
	local height = math.clamp(settings.windowH or 590, 505, 850)
	local fit = math.min((view.X - 20) / width, (view.Y - top - 10) / height)
	local scale = math.max(0.18, math.min(settings.menuScale / 100, fit))
	UI.fitScale = scale
	UI.window.Size = UDim2.fromOffset(width, height)
	if not UI.menuAnimating then UI.windowScale.Scale = scale end
	local centerX, centerY = view.X / 2, view.Y / 2
	local maxX, minX = view.X - width * scale / 2 - 10, width * scale / 2 + 10
	local maxY, minY = view.Y - height * scale / 2 - 10, height * scale / 2 + top
	local x = maxX >= minX and math.clamp(centerX + (settings.menuX or 0), minX, maxX) or centerX
	local y = maxY >= minY and math.clamp(centerY + (settings.menuY or 0), minY, maxY) or centerY
	UI.window.Position = UDim2.fromOffset(x, y)
	UI.hudFit = math.min(1, (view.X - 16) / (206 * settings.hudScale / 100), (view.Y - top - 8) / ((UI.hudHeight or 38) * settings.hudScale / 100))
	UI.hudScale.Scale = settings.hudScale / 100 * UI.hudFit
	local hudWidth = 206 * UI.hudScale.Scale
	local hudHeight = (UI.hudHeight or 38) * UI.hudScale.Scale
	local hx = math.clamp(settings.hudX or 22, 8, math.max(8, view.X - hudWidth - 8))
	local hy = math.clamp(settings.hudY or (view.Y * 0.27), top, math.max(top, view.Y - hudHeight - 8))
	UI.hud.Position = UDim2.fromOffset(hx, hy)
	UI.viewport = view
end

function UI.startDrag(input, mode)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local initialPointer = Vector2.new(input.Position.X, input.Position.Y)
	local getPosition = mode == "hud" and UI.hud.Position or UI.window.Position
	local origin = Vector2.new(getPosition.X.Offset, getPosition.Y.Offset)
	local size = Vector2.new(UI.window.Size.X.Offset, UI.window.Size.Y.Offset)
	local fraction = UI.fitScale
	state.pointer = {input = input, move = function(point)
		local delta = Vector2.new(point.X, point.Y) - initialPointer
		if mode == "hud" then
			local nextPosition = origin + delta
			settings.hudX, settings.hudY = nextPosition.X, nextPosition.Y
		elseif mode == "menu" then
			local nextPosition = origin + delta - UI.viewport * 0.5
			settings.menuX, settings.menuY = nextPosition.X, nextPosition.Y
		else
			settings.windowW = math.clamp(round(size.X + delta.X / fraction, 1), 780, 1230)
			settings.windowH = math.clamp(round(size.Y + delta.Y / fraction, 1), 505, 850)
			local shift = Vector2.new(settings.windowW - size.X, settings.windowH - size.Y) * (fraction / 2)
			local nextPosition = origin + shift - UI.viewport * 0.5
			settings.menuX, settings.menuY = nextPosition.X, nextPosition.Y
		end
		UI.layout()
		if mode == "hud" then settings.hudX, settings.hudY = UI.hud.Position.X.Offset, UI.hud.Position.Y.Offset end
		if mode == "menu" then settings.menuX, settings.menuY = UI.window.Position.X.Offset - UI.viewport.X / 2, UI.window.Position.Y.Offset - UI.viewport.Y / 2 end
		Config.autosave()
	end}
end

function UI.searchToggle(shown, skipRequest)
	if shown == nil then shown = not state.search end
	state.search = shown
	UI.searchBox.Visible = shown
	if shown then
		UI.searchBox:CaptureFocus()
	else
		UI.searchBox:ReleaseFocus()
		UI.searchBox.Text = ""
		state.query = ""
	end
	if not skipRequest then UI.requestPage(true) end
end

function UI.setMenu(open)
	if not state.ready or open == state.menu then return end
	state.menu = open
	state.pointer = nil
	F.releaseHolds()
	World.borrow(Input, "MouseIconEnabled", open and true or nil)
	if not open then
		UI.searchToggle(false, true)
		F.cancelCapture()
		local focused = Input:GetFocusedTextBox()
		if focused and focused:IsDescendantOf(UI.gui) then focused:ReleaseFocus() end
	end
	UI.transition = (UI.transition or 0) + 1
	local serial = UI.transition
	UI.menuAnimating = true
	if open then
		UI.layout()
		UI.window.Visible, UI.dimmer.Visible = true, true
		UI.windowScale.Scale = UI.fitScale * 0.955
		UI.requestPage(false)
	end
	local anim = tween(UI.window, 0.22, {GroupTransparency = open and 0 or 1})
	tween(UI.dimmer, 0.22, {BackgroundTransparency = open and 0.79 or 1})
	tween(UI.windowScale, 0.24, {Scale = UI.fitScale * (open and 1 or 0.963)}, open and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
	anim.Completed:Once(function(playback)
		if not state.alive or UI.transition ~= serial or playback ~= Enum.PlaybackState.Completed then return end
		UI.menuAnimating = false
		if not state.menu then UI.window.Visible, UI.dimmer.Visible = false, false end
	end)
end

local function keyText(key)
	if not key then return "—" end
	local aliases = {Ctrl = "CTRL", LeftShift = "L SHIFT", RightShift = "R SHIFT", LeftAlt = "L ALT", RightAlt = "R ALT", Backspace = "BACKSPACE"}
	return aliases[key] or string.upper(key)
end

function F.conflicts(key, except)
	local titles = {}
	if not key then return titles end
	for _, def in ipairs(modules) do
		if def.id ~= except and settings.modules[def.id].key == key then table.insert(titles, def.title) end
	end
	return titles
end

function F.capture(id)
	state.capture = id
	local title = id == "menu" and "Open menu" or definitions[id].title
	UI.message(title .. " · Press a key. Esc cancels. Backspace clears.", false, true)
	UI.refresh()
end

function F.cancelCapture()
	if not state.capture then return end
	state.capture = nil
	UI.message("")
	UI.refresh()
end

function F.assign(key)
	local id = state.capture
	if not id or not key then return end
	if key == "Escape" then F.cancelCapture(); return end
	if key == "Backspace" then key = false end
	if id == "menu" then
		key = key or "Ctrl"
		local reserved = F.conflicts(key)
		if #reserved > 0 then
			UI.message(keyText(key) .. " is assigned to " .. table.concat(reserved, ", ") .. ".", true, true)
			return
		end
		settings.menuKey = key
	elseif key == settings.menuKey then
		UI.message(keyText(key) .. " is reserved for the menu. Press another key.", true, true)
		return
	else
		state.held[id] = nil
		settings.modules[id].key = key
	end
	state.capture = nil
	F.settingChanged()
	local conflicts = id ~= "menu" and F.conflicts(key, id) or {}
	if #conflicts > 0 then
		UI.message(keyText(key) .. " is also assigned to " .. table.concat(conflicts, ", ") .. ".", true)
	else
		UI.message(key and ("Assigned " .. keyText(key) .. ".") or "Bind cleared.")
	end
end

function F.changeMode(id)
	local entry = settings.modules[id]
	entry.mode = entry.mode == "Hold" and "Toggle" or "Hold"
	state.held[id] = nil
	F.settingChanged()
end

local function moduleReset(def)
	for _, option in ipairs(def.options) do
		options(def.id)[option.key] = option.default
	end
	if def.id == "speed" or def.id == "jump" then settings.modules[def.id].enabled = false end
	F.settingChanged()
	UI.requestPage(false)
	UI.message(def.title .. " restored.")
end

function UI.moduleCard(parent, def, index, view)
	local id = def.id
	local card = surface(parent)
	card.Name = def.title
	card.LayoutOrder = index
	card.ClipsDescendants = true
	card.MouseEnter:Connect(function()
		tween(card, 0.16, {BackgroundTransparency = 0.24, BackgroundColor3 = theme.hover})
	end)
	card.MouseLeave:Connect(function()
		tween(card, 0.20, {BackgroundTransparency = 0.4, BackgroundColor3 = theme.card})
	end)
	local main = frame(card, {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 65)})
	local title = label(main, def.title, 13, Enum.Font.GothamBold)
	title.Position = UDim2.fromOffset(13, 11)
	title.Size = UDim2.new(1, -119, 0, 20)
	local note = label(main, def.note, 10, Enum.Font.Gotham, "muted")
	note.Position = UDim2.fromOffset(13, 33)
	note.Size = UDim2.new(1, -119, 0, 18)
	local details = fill(frame(card), 13, 65, -26, -65)
	split(details, 0)
	local detailContent = frame(details, {BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 0)})
	list(detailContent, 1)
	local expandedHeight = 65 + 12
	for i, option in ipairs(def.options) do
		local row = control(detailContent, option, function() return options(id)[option.key] end, function(value)
			options(id)[option.key] = value
			F.settingChanged()
		end)
		row.LayoutOrder = i
		expandedHeight += row.Size.Y.Offset + 1
	end
	local extra = frame(detailContent, {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = #def.options + 1})
	local mode = softButton(extra, "", function() F.changeMode(id) end)
	at(mode, 0, 3, 87, 26)
	local clear = softButton(extra, "Clear bind", function()
		state.held[id] = nil
		settings.modules[id].key = false
		F.settingChanged()
	end)
	at(clear, 94, 3, 81, 26)
	if #def.options > 0 then
		local reset = softButton(extra, "Reset", function() moduleReset(def) end)
		positionRight(reset, 0, 3, 54, 26)
	end
	expandedHeight += 32
	local expander = positionRight(button(main), 87, 17, 24, 31)
	local arrow = centeredIcon(expander, "down")
	local bind = positionRight(softButton(main, "", function() F.capture(id) end), 55, 19, 29, 27)
	local bindGlyph = centeredIcon(bind, "key", "muted")
	local bindLabel = at(label(bind, "", 9, Enum.Font.GothamBold, "accent"), 0, 0, 29, 27)
	bindLabel.TextXAlignment = Enum.TextXAlignment.Center
	local toggle = switch(main, function() return settings.modules[id].enabled end, function(checked)
		settings.modules[id].enabled = checked
		state.held[id] = nil
		F.settingChanged(id)
	end)
	positionRight(toggle.object, 12, 22, 36, 20)
	local expanded = state.expanded[id] == true
	local hideSerial = 0
	card.Size = UDim2.new(1, 0, 0, expanded and expandedHeight or 65)
	details.Visible = expanded
	arrow.Rotation = expanded and 180 or 0
	expander.Activated:Connect(function()
		expanded = not expanded
		state.expanded[id] = expanded
		hideSerial += 1
		local serial = hideSerial
		if expanded then details.Visible = true end
		tween(arrow, 0.19, {Rotation = expanded and 180 or 0})
		local anim = tween(card, 0.24, {Size = UDim2.new(1, 0, 0, expanded and expandedHeight or 65)})
		anim.Completed:Once(function()
			if card.Parent and hideSerial == serial and not expanded then details.Visible = false end
		end)
	end)
	view.refreshers[id] = function(skip)
		local entry = settings.modules[id]
		if id ~= skip then toggle.update(true) end
		mode.Text = entry.mode
		bindLabel.Text = state.capture == id and "…" or keyText(entry.key)
		bindLabel.Visible = entry.key ~= false or state.capture == id
		bindGlyph.Visible = not bindLabel.Visible
		clear.TextTransparency = entry.key and 0 or 0.45
		local clashes = F.conflicts(entry.key, id)
		themed(bindLabel, "TextColor3", #clashes > 0 and "error" or "accent")
		local equipped = F.active(id)
		themed(title, "TextColor3", equipped and "accent" or "text")
	end
end

local function makeScroll(parent)
	local scroll = make("ScrollingFrame", parent, {
		BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.fromOffset(0, 0),
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(0, 67), Size = UDim2.new(1, 0, 1, -67),
	})
	themed(scroll, "ScrollBarImageColor3", "muted")
	return scroll
end

local function columns(scroll, count)
	local result = {}
	for index = 1, count do
		local column = frame(scroll, {BackgroundTransparency = 1, Position = UDim2.new((index - 1) / count, index == 1 and 2 or 5, 0, 2),
			Size = UDim2.new(1 / count, count == 1 and -9 or -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y})
		make("UIPadding", column, {PaddingBottom = UDim.new(0, 10)})
		list(column, 9)
		result[index] = column
	end
	return result
end

local function section(parent, title, index)
	local panel = surface(parent)
	panel.Size = UDim2.new(1, 0, 0, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.LayoutOrder = index
	make("UIPadding", panel, {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13)})
	list(panel, 4)
	local heading = label(panel, title, 13, Enum.Font.GothamBold)
	heading.Size = UDim2.new(1, 0, 0, 22)
	heading.LayoutOrder = -2
	return panel
end

local function paragraph(parent, value, index)
	local object = label(parent, value, 11, Enum.Font.Gotham, "muted")
	object.Size = UDim2.new(1, 0, 0, 0)
	object.AutomaticSize = Enum.AutomaticSize.Y
	object.TextWrapped = true
	object.TextTruncate = Enum.TextTruncate.None
	object.LayoutOrder = index
	return object
end

local function profileCount()
	local count = 0
	for _ in pairs(Config.profiles) do count += 1 end
	return count
end

function Config.apply(name)
	local selected = Config.profiles[name]
	if not selected then return end
	Config.active = name
	settings = makeProfile(selected)
	state.held, state.capture, state.expanded = {}, nil, {}
	Config.flush()
	UI.retheme()
	UI.layout()
	F.settingChanged()
	UI.requestPage(false)
end

function UI.configPage(scroll)
	local c = columns(scroll, 2)
	local profiles = section(c[1], "Profiles", 1)
	local names = {}
	for name in pairs(Config.profiles) do table.insert(names, name) end
	table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
	local selected = Config.profiles[UI.selection] and UI.selection or Config.active
	UI.selection = selected
	for index, name in ipairs(names) do
		local item = softButton(profiles, (selected == name and "●  " or "○  ") .. name .. (Config.active == name and "    · ACTIVE" or ""), function()
			UI.selection = name
			UI.deleteConfirm = nil
			UI.requestPage(false)
		end)
		item.TextXAlignment = Enum.TextXAlignment.Left
		item.Size = UDim2.new(1, 0, 0, 28)
		item.LayoutOrder = index
		make("UIPadding", item, {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)})
		if selected == name then themed(item, "TextColor3", "accent") end
	end
	local manage = section(c[2], "Manage profile", 1)
	local nameBox = textBox(manage, "", "Name for Create or Rename")
	nameBox.Size = UDim2.new(1, 0, 0, 30)
	nameBox.LayoutOrder = 1
	local function action(value, actionOrder, callback)
		local item = softButton(manage, value, callback)
		item.LayoutOrder = actionOrder
		item.Size = UDim2.new(1, 0, 0, 27)
	end
	local function nameFromBox()
		local name = profileName(nameBox.Text)
		if not name then UI.message("Enter a profile name with 1–24 characters.", true); return nil end
		for existing in pairs(Config.profiles) do
			if string.lower(existing) == string.lower(name) and existing ~= selected then
				UI.message("A profile with that name already exists.", true)
				return nil
			end
		end
		return name
	end
	action("Create Config", 2, function()
		local name = nameFromBox()
		if not name then return end
		if profileCount() >= 12 then UI.message("The profile limit is 12.", true); return end
		if Config.profiles[name] or string.lower(name) == string.lower(selected) then UI.message("A profile with that name already exists.", true); return end
		Config.flush()
		Config.profiles[name] = makeProfile(settings)
		UI.selection = name
		Config.apply(name)
		UI.message("Created " .. name .. ".")
	end)
	action("Save Config", 3, function()
		Config.flush()
		UI.selection = Config.active
		UI.requestPage(false)
		UI.message("Saved " .. Config.active .. ".")
	end)
	action("Load Config", 4, function()
		Config.flush()
		Config.apply(selected)
		UI.message("Loaded " .. selected .. ".")
	end)
	action("Rename Config", 5, function()
		local name = nameFromBox()
		if not name or name == selected then return end
		Config.flush()
		Config.profiles[name], Config.profiles[selected] = Config.profiles[selected], nil
		if Config.active == selected then Config.active = name end
		UI.selection = name
		Config.flush()
		UI.refresh()
		UI.requestPage(false)
		UI.message("Renamed to " .. name .. ".")
	end)
	action(UI.deleteConfirm == selected and "Confirm delete" or "Delete Config", 6, function()
		if profileCount() <= 1 then UI.message("Keep at least one profile.", true); return end
		if UI.deleteConfirm ~= selected then
			UI.deleteConfirm = selected
			UI.requestPage(false)
			UI.message("Select Confirm delete to remove " .. selected .. ".", true)
			return
		end
		UI.deleteConfirm = nil
		Config.profiles[selected] = nil
		if Config.active == selected then
			UI.selection = next(Config.profiles)
			Config.apply(UI.selection)
		else
			UI.selection = Config.active
			Config.flush()
			UI.requestPage(false)
		end
		UI.message("Deleted " .. selected .. ".")
	end)
	action("Reset Settings", 7, function()
		Config.profiles[Config.active] = makeProfile()
		Config.apply(Config.active)
		UI.message("Settings restored for " .. Config.active .. ".")
	end)
	local exchange = section(c[1], "Import / export", 2)
	paragraph(exchange, "Changes autosave during this playtest. Export to keep profiles between playtests.", 1)
	local payload = textBox(exchange, "", "Paste a profile export here")
	payload.Size = UDim2.new(1, 0, 0, 52)
	payload.MultiLine, payload.TextWrapped = true, true
	payload.TextYAlignment = Enum.TextYAlignment.Top
	payload.LayoutOrder = 2
	local actions = frame(exchange, {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 27), LayoutOrder = 3})
	at(softButton(actions, "Export JSON", function()
		Config.flush()
		payload.Text = Config.encode()
		payload:CaptureFocus()
		payload.CursorPosition = #payload.Text + 1
		payload.SelectionStart = 1
		UI.message("Profile export selected. Copy it to keep it.")
	end), 0, 0, 96, 27)
	at(softButton(actions, "Import JSON", function()
		local imported, active = Config.decode(payload.Text)
		if not imported then UI.message("This text is not a valid profile export.", true); return end
		Config.profiles = imported
		UI.selection = active
		Config.apply(active)
		UI.message("Profiles imported.")
	end), 104, 0, 96, 27)
end

function UI.bindsPage(scroll, view)
	local c = columns(scroll, 1)
	local panel = section(c[1], "Module shortcuts", 1)
	paragraph(panel, "Hold activates an enabled module while its key is down. Toggle switches the module on or off.", -1)
	for index, def in ipairs(modules) do
		local id = def.id
		local row = frame(panel, {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = index})
		local name = label(row, def.title, 12, Enum.Font.GothamMedium)
		name.Size = UDim2.new(1, -234, 1, 0)
		local key = positionRight(softButton(row, "", function() F.capture(id) end), 134, 2, 91, 28)
		local mode = positionRight(softButton(row, "", function() F.changeMode(id) end), 56, 2, 70, 28)
		local remove = positionRight(softButton(row, "Clear", function()
			state.held[id] = nil
			settings.modules[id].key = false
			F.settingChanged()
		end), 0, 2, 48, 28)
		view.refreshers[id] = function()
			local entry = settings.modules[id]
			local clash = #F.conflicts(entry.key, id) > 0
			key.Text = state.capture == id and "Press key…" or (keyText(entry.key) .. (clash and "  !" or ""))
			themed(key, "TextColor3", clash and "error" or "text")
			mode.Text = entry.mode
			remove.TextTransparency = entry.key and 0 or 0.45
		end
		if index < #modules then split(row, 32) end
	end
end

function UI.preferencesPage(scroll, view, hud)
	local c = columns(scroll, 2)
	local panel = section(c[1], hud and "Active binds" or "Appearance", 1)
	for index, option in ipairs(hud and hudSettings or generalSettings) do
		local row = control(panel, option, function() return settings[option.key] end, function(value)
			settings[option.key] = value
			UI.retheme()
			UI.layout()
			F.settingChanged()
		end)
		row.LayoutOrder = index
	end
	local secondary = section(c[2], hud and "Overlay position" or "Menu shortcut", 1)
	if hud then
		paragraph(secondary, "Drag the Active Binds header to move the overlay. It appears when a bound module is active.", 1)
		local reset = softButton(secondary, "Reset position", function()
			settings.hudX, settings.hudY = nil, nil
			UI.layout()
			F.settingChanged()
		end)
		reset.Size = UDim2.new(1, 0, 0, 30)
		reset.LayoutOrder = 2
	else
		local menuBind = softButton(secondary, "", function() F.capture("menu") end)
		menuBind.Size = UDim2.new(1, 0, 0, 30)
		menuBind.LayoutOrder = 1
		view.refreshers.menu = function() menuBind.Text = state.capture == "menu" and "Press a key…" or keyText(settings.menuKey) end
		paragraph(secondary, "Backspace during binding restores Ctrl. Resize the window from its lower-right corner.", 2)
	end
end

function UI.hudRefresh()
	if not UI.hud then return end
	local visibleCount = 0
	for index, def in ipairs(modules) do
		local id = def.id
		local entry = settings.modules[id]
		local shown = settings.hud and entry.key and F.active(id)
		local row = state.hudRows[id]
		if shown then
			visibleCount += 1
			if not row then
				local line = make("CanvasGroup", UI.hudList, {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), GroupTransparency = 1, LayoutOrder = index})
				local name = label(line, def.title, 11, Enum.Font.GothamMedium)
				name.Position, name.Size = UDim2.fromOffset(2, 0), UDim2.new(1, -74, 0, 21)
				local pill = positionRight(surface(line, 6), 1, 1, 64, 19)
				local bind = label(pill, "", 9, Enum.Font.GothamBold, "accent")
				bind.TextXAlignment = Enum.TextXAlignment.Center
				bind.Size = UDim2.fromScale(1, 1)
				row = {line = line, bind = bind}
				state.hudRows[id] = row
			end
			row.bind.Text = "[" .. keyText(entry.key) .. "]"
			if not row.shown then
				row.shown = true
				tween(row.line, 0.21, {GroupTransparency = 0, Size = UDim2.new(1, 0, 0, 21)})
			end
		elseif row and row.shown then
			row.shown = false
			local anim = tween(row.line, 0.18, {GroupTransparency = 1, Size = UDim2.new(1, 0, 0, 0)})
			anim.Completed:Once(function(playback)
				if row.shown or playback ~= Enum.PlaybackState.Completed then return end
				row.line:Destroy()
				state.hudRows[id] = nil
			end)
		end
	end
	local height = visibleCount == 0 and 38 or 43 + visibleCount * 23
	if height ~= UI.hudHeight then
		UI.hudHeight = height
		tween(UI.hud, 0.23, {Size = UDim2.fromOffset(206, height)})
		UI.layout()
	end
	local show = visibleCount > 0 and state.ready
	if UI.hudShown ~= show then
		UI.hudShown = show
		if show then UI.hud.Visible = true end
		local anim = tween(UI.hud, 0.20, {GroupTransparency = show and 0 or 1})
		anim.Completed:Once(function(playback)
			if not UI.hudShown and playback == Enum.PlaybackState.Completed then UI.hud.Visible = false end
		end)
	end
end

function UI.refresh(skip)
	if not UI.window then return end
	UI.profile.Text = "PROFILE / " .. Config.active
	UI.navFoot.Text = "OPEN MENU    " .. keyText(settings.menuKey)
	for tab, item in pairs(UI.navButtons) do
		themed(item.name, "TextColor3", tab == state.tab and not state.search and "text" or "muted")
	end
	UI.selector.Visible = not state.search
	local view = UI.currentPage
	if view then
		for _, refresh in pairs(view.refreshers) do refresh(skip) end
		if view.featureCount then
			local enabled = 0
			for _, id in ipairs(view.items) do if F.active(id) then enabled += 1 end end
			view.featureCount.Text = string.format("%02d / %02d ACTIVE", enabled, #view.items)
		end
	end
	UI.hudRefresh()
end

function UI.renderPage(animate)
	if not UI.body then return end
	local previous = UI.currentPage
	local group = make("CanvasGroup", UI.body, {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), GroupTransparency = animate and 1 or 0})
	local view = {group = group, refreshers = {}, items = {}}
	UI.currentPage = view
	local tab = state.tab
	local title = state.search and "Search" or tab
	local note = state.search and "Find controls across all feature categories" or pageNotes[tab]
	local heading = label(group, title, 25, Enum.Font.GothamBold)
	heading.Position, heading.Size = UDim2.fromOffset(2, 2), UDim2.new(1, -127, 0, 33)
	local subtitle = label(group, note, 11, Enum.Font.Gotham, "muted")
	subtitle.Position, subtitle.Size = UDim2.fromOffset(3, 35), UDim2.new(1, -6, 0, 18)
	local scroll = makeScroll(group)
	local scrollKey = state.search and "Search" or tab
	UI.scrollOffsets = UI.scrollOffsets or {}
	local storeAfter = time() + 0.1
	if not state.search then
		task.delay(0.065, function()
			if scroll.Parent and UI.currentPage == view then scroll.CanvasPosition = Vector2.new(0, UI.scrollOffsets[scrollKey] or 0) end
		end)
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if UI.currentPage == view and time() >= storeAfter then UI.scrollOffsets[scrollKey] = scroll.CanvasPosition.Y end
		end)
	end
	if state.search or table.find(order, tab) <= 4 then
		view.featureCount = positionRight(label(group, "", 10, Enum.Font.GothamBold, "accent"), 7, 8, 118, 24)
		view.featureCount.TextXAlignment = Enum.TextXAlignment.Right
		local c = columns(scroll, 2)
		local query = string.lower(string.match(state.query, "^%s*(.-)%s*$"))
		for _, def in ipairs(modules) do
			local matches = state.search and string.find(string.lower(def.title .. " " .. def.note .. " " .. def.tab), query, 1, true)
			if matches or (not state.search and def.tab == tab) then
				table.insert(view.items, def.id)
				local n = #view.items
				UI.moduleCard(c[(n - 1) % 2 + 1], def, n, view)
			end
		end
		if #view.items == 0 then
			local empty = at(label(scroll, "No matching modules", 12, Enum.Font.GothamMedium, "muted"), 3, 6, 240, 30)
			empty.TextWrapped = true
		end
	elseif tab == "Configs" then
		UI.configPage(scroll)
	elseif tab == "Binds" then
		UI.bindsPage(scroll, view)
	else
		UI.preferencesPage(scroll, view, tab == "HUD")
	end
	local indicatorPosition = UDim2.fromOffset(8, UI.navButtons[tab].y)
	if animate then
		tween(UI.selector, 0.23, {Position = indicatorPosition}, Enum.EasingStyle.Back)
		group.Position = UDim2.fromOffset(10, 0)
		tween(group, 0.24, {GroupTransparency = 0, Position = UDim2.fromOffset(0, 0)})
	else
		UI.selector.Position = indicatorPosition
	end
	if previous then
		if animate then
			previous.group.Interactable = false
			tween(previous.group, 0.17, {GroupTransparency = 1, Position = UDim2.fromOffset(-8, 0)}).Completed:Once(function()
				previous.group:Destroy()
			end)
		else
			previous.group:Destroy()
		end
	end
	UI.refresh()
end

function UI.requestPage(animate)
	UI.pageQueued = true
	UI.pageAnimation = UI.pageAnimation or animate
end

local function reticleMark(parent, circular)
	local object = frame(parent, {
		BackgroundTransparency = circular and 1 or 0, BorderSizePixel = 0, BackgroundColor3 = WHITE,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	corner(object, circular and 256 or 3)
	if circular then
		local stroke = make("UIStroke", object, {Color = WHITE, Thickness = 1.15, Transparency = 0.15})
		return object, stroke
	end
	return object
end

function World.build()
	World.owned, World.borrowed = {}, {}
	World.targets, World.highlights, World.espRows = {}, {}, {}
	World.hits, World.attempts = 0, 0
	World.motion = 0
	World.rng = Random.new()
	World.params = RaycastParams.new()
	World.params.FilterType = Enum.RaycastFilterType.Exclude
	World.params.IgnoreWater = true
	World.blur = make("BlurEffect", Lighting, {Name = "FUCKFREE_Blur", Size = 0, Enabled = false})
	World.grading = make("ColorCorrectionEffect", Lighting, {Name = "FUCKFREE_Color", Enabled = false})
	World.bloom = make("BloomEffect", Lighting, {Name = "FUCKFREE_Bloom", Enabled = false})
	World.owned[World.blur], World.owned[World.grading], World.owned[World.bloom] = true, true, true
	for _, target in ipairs(CollectionService:GetTagged(TARGET_TAG)) do World.targets[target] = true end
	local function trackCharacter(other)
		if other == player then return end
		local function add(character) World.targets[character] = true end
		local function remove(character) World.targets[character] = nil end
		if other.Character then add(other.Character) end
		connect(other.CharacterAdded, add)
		connect(other.CharacterRemoving, remove)
	end
	for _, other in ipairs(Players:GetPlayers()) do trackCharacter(other) end
	connect(Players.PlayerAdded, trackCharacter)
	connect(Players.PlayerRemoving, function(other)
		if other.Character then World.targets[other.Character] = nil end
		local row = World.espRows[other]; if row then row.root:Destroy(); World.espRows[other] = nil end
	end)
	connect(CollectionService:GetInstanceAddedSignal(TARGET_TAG), function(target) World.targets[target] = true end)
	connect(CollectionService:GetInstanceRemovedSignal(TARGET_TAG), function(target)
		World.targets[target] = nil
		if World.highlights[target] then World.highlights[target]:Destroy(); World.highlights[target] = nil end
	end)
	World.ring, World.ringStroke = reticleMark(UI.reticleLayer, true)
	World.ringStroke.Transparency = 0.64
	World.ring.Visible = false
	World.cross = {}
	for i = 1, 4 do World.cross[i] = reticleMark(UI.reticleLayer, false) end
	World.dot = reticleMark(UI.reticleLayer, false)
	World.crossRing, World.crossStroke = reticleMark(UI.reticleLayer, true)
	World.track = frame(UI.reticleLayer, {BackgroundTransparency = 1, Size = UDim2.fromOffset(170, 38), AnchorPoint = Vector2.new(0.5, 1), Visible = false})
	local trackingLabel = frame(World.track, {BackgroundColor3 = rgb(18, 24, 35), BackgroundTransparency = 0.19, BorderSizePixel = 0})
	at(trackingLabel, 7, 1, 156, 22)
	corner(trackingLabel, 7)
	World.targetName = label(trackingLabel, "", 10, Enum.Font.GothamBold, "accent")
	World.targetName.TextXAlignment = Enum.TextXAlignment.Center
	fill(World.targetName, 5, 0, -10, 0)
	local pointer = reticleMark(World.track, false)
	at(pointer, 85, 30, 5, 5)
	pointer.Rotation = 45
	themed(pointer, "BackgroundColor3", "accent")
	World.hitMark = frame(UI.reticleLayer, {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(44, 44), Visible = false})
	World.hitTicks = {}
	for index, spec in ipairs({{12, 12, 45}, {32, 12, -45}, {12, 32, -45}, {32, 32, 45}}) do
		local tick = reticleMark(World.hitMark, false)
		at(tick, spec[1], spec[2], 8, 2)
		tick.Rotation = spec[3]
		themed(tick, "BackgroundColor3", "accent")
		World.hitTicks[index] = tick
	end
	World.hitText = label(UI.reticleLayer, "", 11, Enum.Font.GothamMedium, "accent")
	World.hitText.TextXAlignment = Enum.TextXAlignment.Center
	World.hitText.AnchorPoint = Vector2.new(0.5, 0)
	World.hitText.Position = UDim2.new(0.5, 0, 0.5, 25)
	World.hitText.Size = UDim2.fromOffset(240, 23)
	World.hitText.Visible = false
end

function World.borrow(instance, property, value)
	if not instance then return end
	local properties = World.borrowed[instance]
	local lease = properties and properties[property]
	if value == nil and not lease then return end
	if not instance.Parent then
		World.borrowed[instance] = nil
		return
	end
	local current = instance[property]
	if value == nil then
		if current == lease.applied then instance[property] = lease.original end
		properties[property] = nil
		if not next(properties) then World.borrowed[instance] = nil end
		return
	end
	if not lease then
		properties = properties or {}
		World.borrowed[instance] = properties
		lease = {original = current}
		properties[property] = lease
	elseif current ~= lease.applied then
		lease.original = current
	end
	if current ~= value then instance[property] = value end
	lease.applied = instance[property]
end

local function vanilla(instance, property)
	local leases = World.borrowed[instance]
	local lease = leases and leases[property]
	return lease and instance[property] == lease.applied and lease.original or instance[property]
end

local function targetAllowed(model)
	if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) or not World.targets[model] then return false end
	local ancestor = model
	while ancestor and ancestor ~= Workspace do
		if ancestor:IsA("Model") and Players:GetPlayerFromCharacter(ancestor) == player then return false end
		ancestor = ancestor.Parent
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return not humanoid or humanoid.Health > 0
end

local targetPartNames = {
	Head = {"Head", "UpperTorso", "Torso", "HumanoidRootPart"},
	["Upper Torso"] = {"UpperTorso", "Torso", "Head", "HumanoidRootPart"},
	Midpoint = {"HumanoidRootPart", "Torso", "UpperTorso", "Head"},
}

local function targetPart(model, preferred)
	for _, name in ipairs(targetPartNames[preferred]) do
		local object = model:FindFirstChild(name, true)
		if object and object:IsA("BasePart") and object.CanQuery then return object end
	end
	local primary = model.PrimaryPart
	return primary and primary.CanQuery and primary or nil
end

local function targetFromPart(part)
	local cursor = part
	while cursor and cursor ~= Workspace do
		if World.targets[cursor] and targetAllowed(cursor) then return cursor end
		cursor = cursor.Parent
	end
	return nil
end

local function practicePart(parent, name, size, position, color, material, shape, query)
	return make("Part", parent, {
		Name = name, Size = size, Position = position, Color = color, Material = material, Shape = shape or Enum.PartType.Block,
		Anchored = true, CanCollide = false, CanTouch = false, CanQuery = query, CastShadow = false,
	})
end

function World.range(active)
	if not active then
		if World.rangeFolder then World.rangeFolder:Destroy(); World.rangeFolder = nil end
		World.rangeTargets, World.rangeOrigin = nil, nil
		return
	end
	if World.rangeFolder and World.rangeFolder.Parent then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not root or not camera then return end
	local direction = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if direction.Magnitude < 0.05 then direction = root.CFrame.LookVector * Vector3.new(1, 0, 1) end
	if direction.Magnitude < 0.05 then direction = Vector3.new(0, 0, -1) end
	direction = direction.Unit
	local right = direction:Cross(Vector3.new(0, 1, 0))
	local floor = Workspace:Raycast(root.Position, Vector3.new(0, -12, 0), World.params)
	World.rangeOrigin = floor and floor.Position or (root.Position - Vector3.new(0, 2.8, 0))
	World.rangeDirection, World.rangeRight = direction, right
	World.rangeFolder = make("Folder", Workspace, {Name = "FUCKFREE_LocalRange"})
	World.rangeTargets = {}
	for index = 1, 5 do
		local model = make("Model", World.rangeFolder, {Name = string.format("Range target %02d", index)})
		local polar = rgb(94, 122, 177)
		local colors = {rgb(100, 200, 222), rgb(160, 177, 244), rgb(215, 231, 255), rgb(164, 162, 242), rgb(95, 187, 217)}
		local base = practicePart(model, "Platform", Vector3.new(0.22, 3.5, 3.5), Vector3.new(0, 0.18, 0), rgb(45, 56, 74), Enum.Material.Metal, Enum.PartType.Cylinder, false)
		base.Orientation = Vector3.new(0, 0, 90)
		local stem = practicePart(model, "HumanoidRootPart", Vector3.new(0.78, 2.7, 0.78), Vector3.new(0, 1.65, 0), polar, Enum.Material.Metal, nil, true)
		practicePart(model, "UpperTorso", Vector3.new(2.17, 1.83, 1.45), Vector3.new(0, 3.06, 0), rgb(59, 80, 114), Enum.Material.Metal, nil, true)
		practicePart(model, "Head", Vector3.new(1.28, 1.28, 1.28), Vector3.new(0, 4.79, 0), colors[index], Enum.Material.Neon, Enum.PartType.Ball, true)
		practicePart(model, "Core", Vector3.new(1.55, 0.29, 1.55), Vector3.new(0, 3.17, 0), colors[index], Enum.Material.Neon, nil, false)
		model.PrimaryPart = stem
		CollectionService:AddTag(model, TARGET_TAG)
		World.targets[model] = true
		World.rangeTargets[index] = model
	end
	World.placeRange(0)
end

function World.placeRange(now)
	if not World.rangeTargets then return end
	local opts = options("range")
	for index, model in ipairs(World.rangeTargets) do
		local i = index - 3
		local sweep = opts.motion and i ~= 0 and math.sin(now * 1.4 + index) * 1.65 or 0
		local point = World.rangeOrigin + World.rangeDirection * (opts.distance + math.abs(i) * 1.75) + World.rangeRight * (i * 6 + sweep)
		local middle = point + Vector3.new(0, 1.65, 0)
		model:PivotTo(CFrame.lookAt(middle, middle - World.rangeDirection))
	end
end

function World.setHumanoid(humanoid)
	if World.humanoid == humanoid then return end
	for _, property in ipairs({"WalkSpeed", "JumpPower", "JumpHeight"}) do World.borrow(World.humanoid, property, nil) end
	World.humanoid = humanoid
end

function World.movement()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	World.setHumanoid(humanoid)
	if not humanoid then return end
	local sprint = F.active("sprint") and humanoid.MoveDirection.Magnitude > 0.04 and not humanoid.Sit
	local speedActive = F.active("speed")
	local base = speedActive and options("speed").speed or vanilla(humanoid, "WalkSpeed")
	if sprint then base *= options("sprint").factor / 100 end
	World.borrow(humanoid, "WalkSpeed", (speedActive or sprint) and base or nil)
	local jump = F.active("jump")
	local factor = options("jump").height / 100
	World.borrow(humanoid, "JumpPower", jump and humanoid.UseJumpPower and vanilla(humanoid, "JumpPower") * math.sqrt(factor) or nil)
	World.borrow(humanoid, "JumpHeight", jump and not humanoid.UseJumpPower and vanilla(humanoid, "JumpHeight") * factor or nil)
end

function World.airJump()
	if not F.active("airJump") then return end
	local humanoid = World.humanoid
	if not humanoid or humanoid.Health <= 0 or humanoid.Sit or humanoid.FloorMaterial ~= Enum.Material.Air then return end
	local status = humanoid:GetState()
	if status ~= Enum.HumanoidStateType.Freefall and status ~= Enum.HumanoidStateType.Jumping then return end
	local root = humanoid.RootPart
	if not root or root.Anchored or not humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping) then return end
	local jump = humanoid.UseJumpPower and humanoid.JumpPower or math.sqrt(2 * Workspace.Gravity * humanoid.JumpHeight)
	if jump <= 0 then return end
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, jump, velocity.Z)
end

local skyPalette = {
	Steel = {rgb(157, 175, 206), rgb(100, 113, 143), 0.22},
	Dusk = {rgb(227, 170, 147), rgb(129, 84, 132), 0.34},
	Glacier = {rgb(172, 221, 241), rgb(110, 141, 185), 0.18},
}
local tintPalette = {Neutral = WHITE, Cool = rgb(222, 235, 255), Warm = rgb(255, 232, 211)}
local skyFaces = {"SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp"}

local function replaceEffect(previous, current)
	if previous and previous ~= current then
		local properties = World.borrowed[previous]
		while properties and next(properties) do
			World.borrow(previous, next(properties), nil)
			properties = World.borrowed[previous]
		end
	end
end

function World.environment()
	local full, night, fog, sky = F.active("fullbright"), F.active("night"), F.active("fog"), F.active("sky")
	World.borrow(Lighting, "ClockTime", night and options("night").hour or nil)
	World.borrow(Lighting, "Brightness", full and options("fullbright").brightness or (night and 1.05 or nil))
	World.borrow(Lighting, "Ambient", full and rgb(181, 185, 198) or (night and rgb(54, 65, 99) or nil))
	World.borrow(Lighting, "OutdoorAmbient", full and rgb(187, 193, 209) or (night and rgb(68, 82, 124) or nil))
	local shadows
	if full then shadows = false end
	World.borrow(Lighting, "GlobalShadows", shadows)
	World.borrow(Lighting, "FogStart", fog and 0 or nil)
	World.borrow(Lighting, "FogEnd", fog and 100000 or nil)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local skybox = Lighting:FindFirstChildOfClass("Sky")
	if sky and not atmosphere then
		atmosphere = make("Atmosphere", Lighting, {Name = "FUCKFREE_Atmosphere"})
		World.localAtmosphere, World.owned[atmosphere] = atmosphere, true
	end
	if sky and not skybox then
		skybox = make("Sky", Lighting, {Name = "FUCKFREE_Sky"})
		World.localSky, World.owned[skybox] = skybox, true
	end
	if not sky and World.localAtmosphere then
		World.owned[World.localAtmosphere] = nil
		World.localAtmosphere:Destroy()
		World.localAtmosphere = nil
		atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	end
	if not sky and World.localSky then
		World.owned[World.localSky] = nil
		World.localSky:Destroy()
		World.localSky = nil
		skybox = Lighting:FindFirstChildOfClass("Sky")
	end
	replaceEffect(World.atmosphere, atmosphere)
	replaceEffect(World.skybox, skybox)
	World.atmosphere, World.skybox = atmosphere, skybox
	local skyOptions = options("sky")
	local skyColors = skyPalette[skyOptions.preset]
	World.borrow(atmosphere, "Color", sky and skyColors[1] or nil)
	World.borrow(atmosphere, "Decay", sky and skyColors[2] or nil)
	World.borrow(atmosphere, "Density", fog and 0 or (sky and skyColors[3] or nil))
	World.borrow(atmosphere, "Haze", fog and 0 or (sky and 1.05 or nil))
	World.borrow(atmosphere, "Glare", fog and 0 or (sky and 0.15 or nil))
	World.borrow(skybox, "StarCount", sky and skyOptions.stars or nil)
	local faces = sky and skyOptions.faces ~= "" and string.split(skyOptions.faces, ", ") or nil
	for i, property in ipairs(skyFaces) do World.borrow(skybox, property, faces and ("rbxassetid://" .. faces[i]) or nil) end
	local grade, bloom = options("color"), options("bloom")
	World.grading.Contrast, World.grading.Saturation, World.grading.TintColor = grade.contrast / 100, grade.sat / 100, tintPalette[grade.tint]
	World.grading.Enabled = F.active("color")
	World.bloom.Intensity, World.bloom.Size, World.bloom.Threshold = bloom.intensity / 100, bloom.size, bloom.threshold / 100
	World.bloom.Enabled = F.active("bloom")
end

function World.cameraSettings(camera)
	if World.camera ~= camera then
		World.borrow(World.camera, "FieldOfView", nil)
		World.camera, World.previousLook = camera, nil
	end
	World.borrow(camera, "FieldOfView", F.active("camera") and options("camera").fov or nil)
end

function World.highlightTargets()
	local active = F.active("highlight")
	local prefs = options("highlight")
	local colors = {Accent = theme.accent, Ice = ICE, White = WHITE, Amber = rgb(240, 190, 111)}
	for target, highlight in pairs(World.highlights) do
		if not active or not targetAllowed(target) then highlight:Destroy(); World.highlights[target] = nil end
	end
	if not active then return end
	local limit = 0
	for target in pairs(World.targets) do
		if targetAllowed(target) then
			local highlight = World.highlights[target]
			if not highlight then
				highlight = make("Highlight", target, {Name = "FUCKFREE_Outline", Adornee = target, OutlineTransparency = 0.15, FillTransparency = 0.89})
				World.highlights[target] = highlight
			end
			highlight.DepthMode = prefs.visible and Enum.HighlightDepthMode.Occluded or Enum.HighlightDepthMode.AlwaysOnTop
			highlight.OutlineColor, highlight.FillColor = colors[prefs.color], colors[prefs.color]
			limit += 1
			if limit >= 24 then break end
		end
	end
end

local function setCrosshair()
	local opts = options("crosshair")
	local visible = state.ready and not state.menu and F.active("crosshair")
	local size, gap = opts.size, opts.gap
	local color = opts.accent and theme.accent or WHITE
	local offset = (size * 0.5) + gap
	for i, mark in ipairs(World.cross) do
		local spec = ({{-offset, 0, size, 1.5}, {offset, 0, size, 1.5}, {0, -offset, 1.5, size}, {0, offset, 1.5, size}})[i]
		mark.Position, mark.Size = UDim2.new(0.5, spec[1], 0.5, spec[2]), UDim2.fromOffset(spec[3], spec[4])
		mark.BackgroundColor3 = color
		mark.Visible = visible and opts.shape == "Cross"
	end
	local dot = math.max(2, round(size * 0.44, 1))
	World.dot.Size, World.dot.BackgroundColor3 = UDim2.fromOffset(dot, dot), color
	World.dot.Visible = visible and opts.shape == "Dot"
	World.crossRing.Size, World.crossStroke.Color = UDim2.fromOffset(size * 2, size * 2), color
	World.crossRing.Visible = visible and opts.shape == "Ring"
	World.ringStroke.Color = theme.accent
end

function World.update()
	if not World.blur then return end
	local filters = {}
	if player.Character then table.insert(filters, player.Character) end
	if Workspace.CurrentCamera then table.insert(filters, Workspace.CurrentCamera) end
	World.params.FilterDescendantsInstances = filters
	World.range(F.active("range"))
	World.placeRange(time())
	World.movement()
	World.cameraSettings(Workspace.CurrentCamera)
	World.environment()
	World.highlightTargets()
	setCrosshair()
end

local function namedTool(person, name, equippedOnly)
	local character = person.Character
	local bag = not equippedOnly and person:FindFirstChildOfClass("Backpack")
	for _, source in ipairs({character or false, bag or false}) do
		if source then
			for _, child in ipairs(source:GetChildren()) do
				if child:IsA("Tool") and string.lower(child.Name) == name then return child end
			end
		end
	end
end

local function role()
	if namedTool(player, "gun", false) then return "Sheriff" end
	if namedTool(player, "knife", false) then return "Murderer" end
	if not RunService:IsStudio() then return "Unknown" end
	local assigned = player:GetAttribute("Role")
	if type(assigned) == "string" and assigned ~= "" then return assigned end
	local team = player.Team and player.Team.Name
	if team == "Sheriff" or team == "Innocent" or team == "Murderer" then return team end
	return F.active("role") and options("role").role or "Innocent"
end

local function clearSight(camera, model, point)
	local origin = camera.CFrame.Position
	local delta = point - origin
	if delta.Magnitude < 0.1 then return false end
	local hit = Workspace:Raycast(origin, delta, World.params)
	return not hit or hit.Instance:IsDescendantOf(model)
end

local function selectTarget(camera, radius, preferred, lineOfSight)
	local center = camera.ViewportSize * 0.5
	local distance = radius
	local best
	for model in pairs(World.targets) do
		if targetAllowed(model) then
			local part = targetPart(model, preferred)
			if part then
				local point, onScreen = camera:WorldToViewportPoint(part.Position)
				local offset = (Vector2.new(point.X, point.Y) - center).Magnitude
				if onScreen and point.Z > 0 and offset <= distance and (not lineOfSight or clearSight(camera, model, part.Position)) then
					best = {model = model, part = part, point = point}
					distance = offset
				end
			end
		end
	end
	return best
end

local function centerHit(camera)
	local result = Workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 450, World.params)
	local model = result and targetFromPart(result.Instance)
	return model, result
end

function World.record(mode, model, part, point)
	World.attempts += 1
	local hit = targetAllowed(model)
	if hit then
		World.hits += 1
		UI.practiceHit:Fire(mode, model, part, point)
	end
	if not F.active("feedback") then return end
	World.hitText.Text = string.format("%s   ·   %d / %d HITS", hit and "HIT" or "MISS", World.hits, World.attempts)
	World.hitText.TextTransparency = 0
	World.hitText.Visible = true
	World.hitMark.Visible = hit
	for _, tick in ipairs(World.hitTicks) do
		tick.BackgroundTransparency = 0
		tween(tick, 0.26, {BackgroundTransparency = 1})
	end
	World.hitUntil = time() + 1.1
end

function World.practiceClick()
	if not RunService:IsStudio() then return end
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local silent, range = F.active("silent"), F.active("range")
	if not silent and not range and not next(World.targets) then return end
	if silent then
		local prefs = options("silent")
		local selected = selectTarget(camera, prefs.fov, "Upper Torso", true)
		if selected and World.rng:NextNumber() < prefs.accuracy / 100 then
			World.record("Silent Aim", selected.model, selected.part, selected.part.Position)
			return
		end
	end
	local model, hit = centerHit(camera)
	if model or range or silent then
		World.record("Practice shot", model, hit and hit.Instance, hit and hit.Position)
	end
end

-- Draw independent, ordinary ScreenGui ESP elements; no executor-specific drawing API.
local espLinks = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
	{"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
	{"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
	{"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
	{"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
	{"Head", "Torso"}, {"Torso", "Left Arm"}, {"Torso", "Right Arm"},
	{"Torso", "Left Leg"}, {"Torso", "Right Leg"},
}
local function makeESP(other)
	local root = frame(UI.reticleLayer, {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false})
	local box = frame(root, {BackgroundTransparency = 1, BorderSizePixel = 0})
	local stroke = make("UIStroke", box, {Thickness = 1.4, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
	local name = make("TextLabel", root, {BackgroundTransparency = 1, TextSize = 12, Font = Enum.Font.GothamMedium,
		TextColor3 = WHITE, TextStrokeTransparency = 0.25, Text = "", TextXAlignment = Enum.TextXAlignment.Center})
	local hpBack = frame(root, {BorderSizePixel = 0, BackgroundColor3 = rgb(18, 18, 18), BackgroundTransparency = 0.2, ClipsDescendants = true})
	local hp = frame(hpBack, {BorderSizePixel = 0, AnchorPoint = Vector2.new(0,1), Position = UDim2.fromScale(0,1), BackgroundColor3 = rgb(83,220,125)})
	local lines = {}
	for i = 1, #espLinks do
		lines[i] = frame(root, {BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5,0.5), BackgroundColor3 = WHITE, Visible = false})
	end
	local row = {root = root, box = box, stroke = stroke, name = name, hpBack = hpBack, hp = hp, lines = lines}
	World.espRows[other] = row
	return row
end
local function drawESPLine(line, camera, model, pair, color, enabled)
	line.Visible = false
	if not enabled then return end
	local a, b = model:FindFirstChild(pair[1]), model:FindFirstChild(pair[2])
	if not a or not b or not a:IsA("BasePart") or not b:IsA("BasePart") then return end
	local pa, av = camera:WorldToViewportPoint(a.Position)
	local pb, bv = camera:WorldToViewportPoint(b.Position)
	if not av or not bv or pa.Z <= 0 or pb.Z <= 0 then return end
	local dx, dy = pb.X - pa.X, pb.Y - pa.Y
	line.Position = UDim2.fromOffset((pa.X+pb.X)/2, (pa.Y+pb.Y)/2)
	line.Size = UDim2.fromOffset(math.sqrt(dx*dx+dy*dy), 1.4)
	line.Rotation = math.deg(math.atan2(dy,dx))
	line.BackgroundColor3, line.Visible = color, true
end
function World.drawESP(camera)
	if not state.ready or not F.active("esp") or state.menu then
		for _, row in pairs(World.espRows) do row.root.Visible = false end
		return
	end
	local opts = options("esp")
	for _, other in ipairs(Players:GetPlayers()) do
		if other == player then continue end
		local model = other.Character
		local hum = model and model:FindFirstChildOfClass("Humanoid")
		local pivot = model and model:FindFirstChild("HumanoidRootPart")
		local row = World.espRows[other]
		if row then row.root.Visible = false end
		if not hum or hum.Health <= 0 or not pivot or (camera.CFrame.Position-pivot.Position).Magnitude > opts.distance then continue end
		local cf, size = model:GetBoundingBox()
		local minX,minY,maxX,maxY = math.huge,math.huge,-math.huge,-math.huge
		local valid = true
		for _, x in ipairs({-1,1}) do for _, y in ipairs({-1,1}) do for _, z in ipairs({-1,1}) do
			local point = camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(size.X*x/2,size.Y*y/2,size.Z*z/2)))
			if point.Z <= 0.1 then valid = false else
				minX,minY = math.min(minX,point.X),math.min(minY,point.Y)
				maxX,maxY = math.max(maxX,point.X),math.max(maxY,point.Y)
			end
		end end end
		local vp = camera.ViewportSize
		if not valid or maxX < 0 or maxY < 0 or minX > vp.X or minY > vp.Y then continue end
		row = row or makeESP(other)
		local color = WHITE
		local suffix = ""
		if opts.roles then
			if namedTool(other,"knife",false) then color = rgb(244,90,95); suffix = " · Knife"
			elseif namedTool(other,"gun",false) then color = rgb(90,160,250); suffix = " · Gun" end
		end
		local w,h = math.max(2,maxX-minX),math.max(2,maxY-minY)
		row.root.Visible = true
		row.box.Position,row.box.Size = UDim2.fromOffset(minX,minY),UDim2.fromOffset(w,h)
		row.box.Visible,row.stroke.Color = opts.box,color
		row.name.Position,row.name.Size = UDim2.fromOffset(minX-65,minY-21),UDim2.fromOffset(w+130,19)
		row.name.Text,row.name.TextColor3,row.name.Visible = other.Name..suffix,color,opts.name
		row.hpBack.Position,row.hpBack.Size = UDim2.fromOffset(minX-6,minY),UDim2.fromOffset(3,h)
		local health = math.clamp(hum.Health/math.max(1,hum.MaxHealth),0,1)
		row.hp.Size,row.hp.BackgroundColor3 = UDim2.fromScale(1,health),Color3.fromRGB(234,77,77):Lerp(Color3.fromRGB(72,228,121),health)
		row.hpBack.Visible = opts.health
		for i,line in ipairs(row.lines) do drawESPLine(line,camera,model,espLinks[i],color,opts.bones) end
	end
end

function World.render(dt)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local now = time()
	if now >= (World.nextESP or 0) then
		World.nextESP = now + (settings.performance and 0.06 or 0.033)
		World.drawESP(camera)
	end
	local menu = state.menu
	local canPractice = state.ready and not menu and not Input:GetFocusedTextBox()
	if menu ~= World.lastMenu then
		World.lastMenu = menu
		setCrosshair()
	end
	if World.hitText.Visible and (not canPractice or not F.active("feedback") or now >= (World.hitUntil or 0)) then
		World.hitText.Visible, World.hitMark.Visible = false, false
	end
	if canPractice and F.active("aim") then
		local opts = options("aim")
		if now >= (World.nextAimCheck or 0) then
			World.aim = selectTarget(camera, opts.fov, opts.part, opts.los)
			World.nextAimCheck = now + (settings.performance and 0.085 or 0.04)
		end
		local current = World.aim
		if current and current.part.Parent and targetAllowed(current.model) then
			local cframe = camera.CFrame
			local delta = current.part.Position - cframe.Position
			if delta.Magnitude >= 0.1 then
				local basis = cframe
				if World.aimPart == current.part and World.aimOrientation then
					basis = CFrame.new(cframe.Position) * World.aimOrientation
				end
				local alpha = 1 - math.exp(-dt * (24 / (opts.smooth * 0.26 + 1)))
				local aimed = basis:Lerp(CFrame.lookAt(cframe.Position, current.part.Position), alpha)
				World.aimPart, World.aimOrientation = current.part, aimed.Rotation
				camera.CFrame = aimed
			end
		else
			World.aimPart, World.aimOrientation = nil, nil
		end
		World.ring.Visible = opts.ring
		World.ring.Size = UDim2.fromOffset(opts.fov * 2, opts.fov * 2)
	else
		World.aim, World.aimPart, World.aimOrientation, World.ring.Visible = nil, nil, nil, false
	end
	if canPractice and F.active("silent") and options("silent").target then
		if now >= (World.nextSilentCheck or 0) then
			World.silentTarget = selectTarget(camera, options("silent").fov, "Upper Torso", true)
			World.nextSilentCheck = now + (settings.performance and 0.1 or 0.055)
		end
		local selected = World.silentTarget
		if selected and selected.part:IsDescendantOf(Workspace) and targetAllowed(selected.model) then
			local pt, onscreen = camera:WorldToViewportPoint(selected.part.Position)
			World.track.Visible = onscreen
			World.track.Position = UDim2.fromOffset(pt.X, pt.Y - 6)
			World.targetName.Text = selected.model.Name
		else
			World.track.Visible = false
		end
	else
		World.track.Visible, World.silentTarget = false, nil
	end
	if canPractice and F.active("trigger") and role() == "Sheriff" then
		local model, hit = centerHit(camera)
		if model then
			if model ~= World.triggerTarget then
				World.triggerTarget, World.triggerSince = model, now
			end
			if now >= World.triggerSince + options("trigger").delay / 1000 and now >= (World.triggerNext or 0) then
				World.triggerNext = now + 0.34
				local gun = namedTool(player, "gun", true)
				if gun and Players:GetPlayerFromCharacter(model) then
					pcall(function() gun:Activate() end)
				elseif RunService:IsStudio() then
					World.record("Trigger Bot", model, hit.Instance, hit.Position)
				end
			end
		else
			World.triggerTarget = nil
		end
	else
		World.triggerTarget = nil
	end
	local previousLook = World.previousLook
	local look = camera.CFrame.LookVector
	World.previousLook = look
	local motion = 0
	if previousLook and canPractice and F.active("motion") then
		local angle = math.acos(math.clamp(look:Dot(previousLook), -1, 1))
		motion = math.clamp(angle / math.max(dt, 0.001) * 0.29, 0, 1) * options("motion").amount
	end
	World.motion += (motion - World.motion) * (1 - math.exp(-dt * 8))
	local blur = menu and settings.blur or World.motion
	if World.loadingBlur then blur = math.max(blur, World.loadingBlur.Value) end
	if settings.performance then blur *= 0.58 end
	World.blur.Size += (blur - World.blur.Size) * (1 - math.exp(-dt * 17))
	World.blur.Enabled = World.blur.Size >= 0.12
end

local function loadingLabel(parent, text, size, color, weight, align)
	return make("TextLabel", parent, {
		BackgroundTransparency = 1, Text = text, TextSize = size, TextColor3 = color,
		Font = weight or Enum.Font.GothamMedium, TextXAlignment = align or Enum.TextXAlignment.Center,
	})
end

function UI.buildLoading()
	local loader = {}
	UI.loader = loader
	loader.gui = make("ScreenGui", playerGui, {Name = LOADER_NAME, DisplayOrder = 110, ResetOnSpawn = false,
		IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
	loader.group = make("CanvasGroup", loader.gui, {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1})
	local backdrop = frame(loader.group, {BackgroundColor3 = rgb(9, 9, 11), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1)})
	local wash = frame(backdrop, {Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(52, 55, 65), BorderSizePixel = 0})
	make("UIGradient", wash, {Rotation = 64, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.43, 0.90), NumberSequenceKeypoint.new(0.74, 0.98), NumberSequenceKeypoint.new(1, 1)})})
	loader.ribbon = {}
	local colors = {rgb(124, 130, 146), rgb(95, 102, 120), rgb(165, 169, 181), rgb(83, 89, 105), rgb(138, 143, 159), rgb(59, 63, 74), rgb(193, 196, 206)}
	for layer, color in ipairs(colors) do
		local row = {}
		loader.ribbon[layer] = row
		for i = 1, 19 do
			local segment = frame(backdrop, {BorderSizePixel = 0, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5)})
			corner(segment, 1000)
			make("UIGradient", segment, {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.50, 0), NumberSequenceKeypoint.new(1, 1)})})
			row[i] = segment
		end
	end
	local panel = frame(backdrop, {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.49), Size = UDim2.fromOffset(360, 281)})
	loader.cardScale = make("UIScale", panel)
	local logo = at(glassMark(panel, 78), 141, 2, 78, 78)
	local halo = frame(logo, {BackgroundTransparency = 1, Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8)})
	corner(halo, 24)
	make("UIStroke", halo, {Color = rgb(131, 144, 167), Thickness = 1, Transparency = 0.79})
	at(loadingLabel(panel, "F U C K F R E E", 30, rgb(244, 246, 250), Enum.Font.GothamBold), 0, 103, 360, 35)
	at(loadingLabel(panel, "C L I E N T   F O R   R O B L O X", 10, rgb(163, 172, 190)), 0, 147, 360, 18)
	at(frame(panel, {BackgroundColor3 = rgb(123, 134, 156), BackgroundTransparency = 0.67, BorderSizePixel = 0}), 27, 186, 306, 1)
	at(loadingLabel(panel, "L O A D I N G", 9, rgb(189, 196, 209), Enum.Font.GothamBold, Enum.TextXAlignment.Left), 27, 202, 100, 19)
	loader.percent = at(loadingLabel(panel, "0%", 10, rgb(235, 239, 247), Enum.Font.GothamBold, Enum.TextXAlignment.Right), 244, 202, 89, 19)
	local rail = at(frame(panel, {BackgroundColor3 = rgb(45, 48, 57), BackgroundTransparency = 0.13, BorderSizePixel = 0, ClipsDescendants = true}), 27, 225, 306, 3)
	corner(rail, 5)
	loader.bar = frame(rail, {BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1)})
	corner(loader.bar, 5)
	loader.sheen = make("UIGradient", loader.bar, {
		Color = ColorSequence.new({ColorSequenceKeypoint.new(0, rgb(164, 174, 195)), ColorSequenceKeypoint.new(0.36, rgb(203, 214, 233)),
			ColorSequenceKeypoint.new(0.59, WHITE), ColorSequenceKeypoint.new(0.80, rgb(199, 212, 234)), ColorSequenceKeypoint.new(1, rgb(171, 181, 204))}),
	})
	loader.stage = at(loadingLabel(panel, "Initializing client...", 11, rgb(162, 169, 186), Enum.Font.Gotham, Enum.TextXAlignment.Left), 27, 236, 306, 21)
	local lastDraw = -1
	loader.motion = RunService.RenderStepped:Connect(function()
		local now = time()
		local interval = settings and settings.performance and 0.075 or 0.036
		if now - lastDraw < interval then return end
		lastDraw = now
		local viewport = backdrop.AbsoluteSize
		if viewport.X < 2 or viewport.Y < 2 then return end
		loader.cardScale.Scale = math.clamp(math.min(viewport.X / 395, viewport.Y / 375), 0.5, 1.2)
		loader.sheen.Offset = Vector2.new(math.sin(now * 2.35) * 0.61, 0)
		local function wave(x, layer)
			local phase = x * 5.3 + now * 0.61
			return (0.50 + math.sin(phase + layer * 0.19) * 0.108 + math.sin(x * 11.8 - now * 0.37 + layer * 0.28) * 0.032 + (layer - 4) * 0.015) * viewport.Y
		end
		local step = viewport.X / 17.5
		for layer, row in ipairs(loader.ribbon) do
			for i, segment in ipairs(row) do
				local px = (i - 1) / 17.5 - 0.038
				local y = wave(px, layer)
				local dy = wave(px + 0.057, layer) - y
				local taper = (0.54 + 0.46 * math.sin(math.clamp(px, 0, 1) * math.pi))
				segment.Position = UDim2.fromOffset(px * viewport.X, y)
				segment.Size = UDim2.fromOffset(math.sqrt(step * step + dy * dy) * 1.77, (28 + (8 - layer) * 18) * taper * math.clamp(viewport.Y / 780, 0.5, 1.6))
				segment.Rotation = math.deg(math.atan2(dy, step))
				segment.BackgroundTransparency = math.clamp(0.925 - taper * 0.08 + math.sin(now * 0.9 + i * 0.42 + layer) * 0.029, 0, 1)
			end
		end
	end)
end

function UI.loadingStage(message, percent, initialize)
	if not state.alive then return end
	local loader = UI.loader
	loader.stage.Text = message
	local started = time()
	if initialize then initialize() end
	if not state.alive then return end
	loader.percent.Text = string.format("%d%%", percent)
	tween(loader.bar, 0.20, {Size = UDim2.fromScale(percent / 100, 1)})
	local remaining = 0.24 - (time() - started)
	if remaining > 0 then task.wait(remaining) end
end

function UI.finishLoading()
	if not state.alive then return end
	local loader = UI.loader
	World.loadingBlur = make("NumberValue", UI.gui, {Value = settings.blur * 0.95})
	tween(World.loadingBlur, 0.50, {Value = 0})
	local fade = tween(loader.group, 0.32, {GroupTransparency = 1})
	fade.Completed:Wait()
	if not state.alive then return end
	loader.motion:Disconnect()
	loader.gui:Destroy()
	UI.loader = nil
	World.loadingBlur:Destroy()
	World.loadingBlur = nil
	state.ready = true
	World.update()
	UI.refresh()
end

function F.settingChanged(skip)
	Config.autosave()
	World.updatePending = true
	UI.refresh(skip)
end

function F.releaseHolds()
	if not next(state.held) then return end
	table.clear(state.held)
	World.updatePending = true
	UI.refresh()
end

function F.inputBegan(input, processed)
	if not state.ready then return end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 then
		if not processed and not state.menu and not Input:GetFocusedTextBox() then World.practiceClick() end
		return
	end
	if kind ~= Enum.UserInputType.Keyboard then return end
	local physical = input.KeyCode.Name
	local key = normalizeKey(physical)
	if not key or state.physical[physical] then return end
	state.physical[physical] = true
	if Input:GetFocusedTextBox() then return end
	if state.capture and state.menu then F.assign(key); return end
	if key == settings.menuKey then
		if key == "Ctrl" and state.physical[physical == "LeftControl" and "RightControl" or "LeftControl"] then return end
		UI.setMenu(not state.menu)
		return
	end
	if state.menu then return end
	if key == "Space" then World.airJump() end
	if processed then return end
	local changed, held = false, false
	for _, def in ipairs(modules) do
		local entry = settings.modules[def.id]
		if entry.key == key then
			if entry.mode == "Hold" then
				if entry.enabled then state.held[def.id] = true; held = true end
			else
				entry.enabled = not entry.enabled
				changed = true
			end
		end
	end
	if changed then
		F.settingChanged()
	elseif held then
		World.updatePending = true
		UI.refresh()
	end
end

function F.inputEnded(input)
	if state.pointer and (state.pointer.input == input or input.UserInputType == Enum.UserInputType.MouseButton1) then state.pointer = nil end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	state.physical[input.KeyCode.Name] = nil
	local key = normalizeKey(input.KeyCode.Name)
	if not key or not settings then return end
	local changed = false
	for id in pairs(state.held) do
		if settings.modules[id].key == key then state.held[id] = nil; changed = true end
	end
	if changed then
		World.updatePending = true
		UI.refresh()
	end
end

local renderName = "FUCKFREE_MM2Camera"
function F.bind()
	state.physical = {}
	connect(Input.InputBegan, F.inputBegan)
	connect(Input.InputEnded, F.inputEnded)
	connect(Input.InputChanged, function(input)
		local pointer = state.pointer
		if not pointer then return end
		if pointer.input == input or (pointer.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
			pointer.move(input.Position)
		end
	end)
	connect(Input.TextBoxFocused, F.releaseHolds)
	connect(Input.WindowFocusReleased, function()
		state.pointer = nil
		table.clear(state.physical)
		F.releaseHolds()
	end)
	connect(player.CharacterAdded, function() World.updatePending = true end)
	connect(player.CharacterRemoving, function()
		World.setHumanoid(nil)
		F.releaseHolds()
	end)
	connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
		World.updatePending = true
		UI.layout()
	end)
	RunService:BindToRenderStep(renderName, Enum.RenderPriority.Camera.Value + 1, World.render)
	state.renderBound = true
	local worldAt, viewportAt = 0, 0
	connect(RunService.Heartbeat, function()
		local now = time()
		if UI.pageQueued then
			local animate = UI.pageAnimation and state.menu
			UI.pageQueued, UI.pageAnimation = false, nil
			UI.renderPage(animate)
		end
		if UI.messageDue and now >= UI.messageDue then
			UI.messageDue = nil
			UI.footer.Text = ""
		end
		if Config.due and now >= Config.due then Config.due = nil; Config.flush() end
		if World.updatePending or now >= worldAt then
			World.updatePending = false
			worldAt = now + (settings.performance and 0.16 or 0.09)
			World.update()
		end
		if now >= viewportAt then
			viewportAt = now + 0.26
			local camera = Workspace.CurrentCamera
			if camera and camera.ViewportSize ~= UI.viewport then UI.layout() end
		end
	end)
end

function F.destroy(guiIsDestroying)
	if not state.alive then return end
	state.alive = false
	Config.flush()
	if state.renderBound then RunService:UnbindFromRenderStep(renderName) end
	for _, connection in ipairs(state.connections) do connection:Disconnect() end
	if UI.loader then
		UI.loader.motion:Disconnect()
		UI.loader.gui:Destroy()
	end
	if World.borrowed then
		while next(World.borrowed) do
			local instance, properties = next(World.borrowed)
			World.borrow(instance, next(properties), nil)
		end
	end
	if World.highlights then for _, highlight in pairs(World.highlights) do highlight:Destroy() end end
	if World.rangeFolder then World.rangeFolder:Destroy() end
	if World.owned then for object in pairs(World.owned) do object:Destroy() end end
	if UI.gui and not guiIsDestroying then UI.gui:Destroy() end
end

UI.buildLoading()
if typeof(script) == "Instance" then connect(script.Destroying, F.destroy) end
UI.loadingStage("Initializing client...", 6)
UI.loadingStage("Checking game...", 18, function()
	if not game:IsLoaded() then game.Loaded:Wait() end
	while state.alive and not Workspace.CurrentCamera do Workspace:GetPropertyChangedSignal("CurrentCamera"):Wait() end
end)
if not state.alive then return end
UI.loadingStage("Loading modules...", 39, function()
	settings = makeProfile()
	theme = palette()
	assert(#modules >= 19 and definitions.range and definitions.aim)
end)
UI.loadingStage("Loading interface...", 73, function()
	UI.buildShell()
	connect(UI.gui.Destroying, function() F.destroy(true) end)
	World.build()
	UI.layout()
end)
UI.loadingStage("Preparing configurations...", 96, function()
	local profiles, active = Config.decode(player:GetAttribute(SAVE_ATTRIBUTE))
	if not profiles and typeof(script) == "Instance" then profiles, active = Config.decode(script:GetAttribute("DefaultConfig")) end
	Config.profiles, Config.active = profiles or {Default = makeProfile()}, active or "Default"
	settings = makeProfile(Config.profiles[Config.active])
	UI.retheme()
	UI.layout()
	UI.renderPage(false)
	World.update()
	F.bind()
end)
UI.loadingStage("Ready.", 100)
UI.finishLoading()
