local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local enabled = false
local lastPress = 0
local DOUBLE_TIME = 0.3

UIS.InputBegan:Connect(function(input, processed)
    if processed or input.KeyCode ~= Enum.KeyCode.Space then
        return
    end

    local now = tick()

    if now - lastPress <= DOUBLE_TIME then
        enabled = not enabled
    end

    lastPress = now
end)

RunService.Heartbeat:Connect(function()
    if not enabled then return end

    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if humanoid and humanoid.Health > 0 then
        if humanoid.FloorMaterial == Enum.Material.Air
            and humanoid:GetState() ~= Enum.HumanoidStateType.Jumping then

            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)