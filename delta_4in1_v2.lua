-- lua, fps_only.lua, Roblox Lua (Delta Executor)
local Lighting = game:GetService("Lighting")

pcall(function() setfpscap(120) end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    for _, e in ipairs(Lighting:GetChildren()) do
        if e:IsA("BlurEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect")
           or e:IsA("DepthOfFieldEffect") then
            e.Enabled = false
        end
    end
end)

print("[FPS 120 loaded]")
