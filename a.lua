-- EXAM VISUALS V1
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

if pg:FindFirstChild("ExamVisuals") then
    pg.ExamVisuals:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "ExamVisuals"
gui.ResetOnSpawn = false
gui.Parent = pg

local panel = Instance.new("Frame", gui)
panel.Size = UDim2.fromOffset(310, 360)
panel.Position = UDim2.new(0.5, -155, 0.5, -180)
panel.BackgroundColor3 = Color3.fromRGB(23, 25, 30)
panel.BackgroundTransparency = 0.12
panel.Active = true
panel.Draggable = true

local function round(obj, radius)
    Instance.new("UICorner", obj).CornerRadius =
        UDim.new(0, radius)
end

round(panel, 18)

local stroke = Instance.new("UIStroke", panel)
stroke.Color = Color3.fromRGB(170, 180, 200)
stroke.Transparency = 0.65

local function label(text, y, height)
    local l = Instance.new("TextLabel", panel)
    l.Position = UDim2.fromOffset(15, y)
    l.Size = UDim2.new(1, -30, 0, height)
    l.BackgroundTransparency = 1
    l.TextColor3 = Color3.new(1, 1, 1)
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 14
    l.Text = text
    return l
end

local title = label("EXAM VISUALS / V1", 8, 30)
title.TextSize = 20

local status = label("Suspicion: --", 43, 25)
local answers = label("Answers: waiting...", 70, 45)
answers.TextWrapped = true

local options = {}

local function toggle(name, y, callback)
    local b = Instance.new("TextButton", panel)
    b.Size = UDim2.new(1, -30, 0, 36)
    b.Position = UDim2.fromOffset(15, y)
    b.BackgroundColor3 = Color3.fromRGB(45, 48, 55)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 14
    b.Text = name .. "  /  OFF"
    round(b, 10)

    options[name] = false

    b.Activated:Connect(function()
        local enabled = not options[name]
        options[name] = enabled

        b.Text = name .. (enabled and "  /  ON" or "  /  OFF")

        TS:Create(b, TweenInfo.new(0.2), {
            BackgroundColor3 = enabled
                and Color3.fromRGB(35, 145, 95)
                or Color3.fromRGB(45, 48, 55)
        }):Play()

        if callback then callback(enabled) end
    end)
end

local original = {
    Brightness = Lighting.Brightness,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient
}

toggle("Fullbright", 120, function(on)
    Lighting.Brightness = on and 3 or original.Brightness
    Lighting.Ambient = on
        and Color3.fromRGB(255,255,255)
        or original.Ambient
    Lighting.OutdoorAmbient = on
        and Color3.fromRGB(255,255,255)
        or original.OutdoorAmbient
end)

local defaultFOV = workspace.CurrentCamera.FieldOfView

toggle("Wide FOV", 162, function(on)
    TS:Create(workspace.CurrentCamera,
        TweenInfo.new(0.35), {
            FieldOfView = on and 100 or defaultFOV
        }):Play()
end)

toggle("Answer Reader", 204)
toggle("Suspicion Alert", 246)

local footer = label("RIGHT CTRL • TOGGLE MENU", 305, 35)
footer.TextColor3 = Color3.fromRGB(150, 155, 165)
footer.TextSize = 11

UIS.InputBegan:Connect(function(input, processed)
    if processed or not gui.Parent then return end
    if input.KeyCode == Enum.KeyCode.RightControl then
        panel.Visible = not panel.Visible
    end
end)

local function visible(obj)
    local p = obj
    while p do
        if p:IsA("GuiObject") and not p.Visible then
            return false
        end
        if p:IsA("LayerCollector") and not p.Enabled then
            return false
        end
        p = p.Parent
    end
    return true
end

task.spawn(function()
    while gui.Parent do
        local found = {}

        for _, obj in ipairs(pg:GetDescendants()) do
            if not obj:IsDescendantOf(gui)
                and obj:IsA("TextLabel")
                and visible(obj) then

                local text = obj.Text

                if options["Answer Reader"] then
                    for n, a in text:gmatch(
                        "(%d+)%s*[%.:%-]%s*([ABCD])"
                    ) do
                        found[tonumber(n)] = a
                    end
                end

                if options["Suspicion Alert"] and
                    (text:find("Подозрение", 1, true)
                    or text:lower():find("suspicion", 1, true)) then

                    local value = text:match("%d+")
                    if not value and obj.Parent then
                        for _, sibling in ipairs(
                            obj.Parent:GetChildren()
                        ) do
                            if sibling:IsA("TextLabel")
                                and sibling.Text:match("^%d+$") then
                                value = sibling.Text
                                break
                            end
                        end
                    end

                    local n = tonumber(value)
                    if n then
                        status.Text = "Suspicion: " .. n
                        status.TextColor3 = n >= 50
                            and Color3.fromRGB(255,70,70)
                            or Color3.fromRGB(65,230,140)
                    end
                end
            end
        end

        if options["Answer Reader"] then
            local result = {}
            for i = 1, 45 do
                if found[i] then
                    table.insert(result, i .. ": " .. found[i])
                end
            end

            answers.Text = #result > 0
                and table.concat(result, "  |  ")
                or "Answers not detected"
        else
            answers.Text = "Answer Reader: OFF"
        end

        if not options["Suspicion Alert"] then
            status.Text = "Suspicion: --"
            status.TextColor3 = Color3.new(1,1,1)
        end

        task.wait(0.5)
    end
end)
