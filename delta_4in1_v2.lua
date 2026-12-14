-- lua, headless_fix.lua
local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local function hide_char()
    local char = LP.Character
    if not char then return end

    -- Head, Hair, 액세서리 전부 로컬 투명
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n:find("head") or n:find("hair") or n:find("hat") or n:find("cap") or n:find("face") then
                d.LocalTransparencyModifier = 1
            end
        elseif d:IsA("Accessory") then
            for _, part in ipairs(d:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.LocalTransparencyModifier = 1
                end
            end
        end
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    hide_char()
end)
hide_char()

task.spawn(function()
    while task.wait(2) do hide_char() end
end)
