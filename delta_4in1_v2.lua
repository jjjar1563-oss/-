-- lua, headless_only.lua
local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local function hide_head_only()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n == "head" or n:find("head") then
                d.LocalTransparencyModifier = 1
            end
        end
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    hide_head_only()
end)
hide_head_only()

task.spawn(function()
    while task.wait(2) do hide_head_only() end
end)
