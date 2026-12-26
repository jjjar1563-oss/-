-- lua, delta_final_all.lua, Roblox Lua (Delta Executor, Mobile)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer

local CFG = {
    fps_cap    = 120,
    melee_len  = 10.0,
    ray_extend = 2.0,
    dash_side  = 19.5,
    dash_back  = 17.5,
}

pcall(function() setfpscap(CFG.fps_cap) end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 1e6
    Lighting.Brightness = 2
    for _, e in ipairs(Lighting:GetChildren()) do
        if e:IsA("BlurEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect")
           or e:IsA("DepthOfFieldEffect") or e:IsA("ColorCorrectionEffect")
           or e:IsA("Atmosphere") then
            e.Enabled = false
        end
    end
end)

task.spawn(function()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail")
           or obj:IsA("Smoke") or obj:IsA("Fire")
           or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            obj.Enabled = false
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        end
    end
end)

-- 헤드리스: Destroy 대신 로컬 투명만 (카메라 기준 유지 → 안 떨림)
local function hide_head_local()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n == "head" or n:find("face") or n:find("eye") or n:find("mouth")
               or n:find("jaw") or n:find("neck") or n:find("cheek") then
                d.Transparency = 1
                d.LocalTransparencyModifier = 1
                d.CanCollide = false
            end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            local pn = d.Parent and d.Parent.Name:lower() or ""
            if pn == "head" or pn:find("head") then
                d.Transparency = 1
            end
        end
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    hide_head_local()
end)
hide_head_local()

-- 평타 판정
local function scale_part(p)
    if not p:IsA("BasePart") then return end
    if not p:GetAttribute("_origSize") then p:SetAttribute("_origSize", p.Size) end
    local orig = p:GetAttribute("_origSize")
    p.Size = Vector3.new(orig.X * CFG.melee_len, orig.Y * CFG.melee_len, orig.Z * CFG.melee_len)
end

local function name_is_attack(n)
    n = n:lower()
    return n:find("hitbox") or n:find("attack") or n:find("range")
        or n:find("melee") or n:find("sword") or n:find("blade")
        or n:find("punch") or n:find("weapon") or n:find("damage")
        or n:find("hit") or n:find("fist")
end

local function scale_char_attack(char)
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") and name_is_attack(d.Name) then scale_part(d) end
    end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            for _, p in ipairs(t:GetDescendants()) do
                if p:IsA("BasePart") then scale_part(p) end
            end
            t.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then task.wait() scale_part(d) end
            end)
        end
    end
end

LP.CharacterAdded:Connect(function(c) task.wait(0.5) scale_char_attack(c) end)
if LP.Character then scale_char_attack(LP.Character) end

local function patch_remote_args(args, side_len)
    for i = 1, #args do
        local v = args[i]
        if type(v) == "number" and v >= 5 and v <= 40 then
            args[i] = side_len
        elseif typeof(v) == "Vector3" and v.Magnitude > 1 and v.Magnitude < 40 then
            args[i] = v.Unit * side_len
        end
    end
    return args
end

task.spawn(function()
    for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) and
           (r.Name:lower():find("dash") or r.Name:lower():find("dodge")
            or r.Name:lower():find("roll") or r.Name:lower():find("step")) then
            if r:IsA("RemoteEvent") then
                local old = r.FireServer
                r.FireServer = function(self, ...)
                    local args = {...}
                    patch_remote_args(args, CFG.dash_side)
                    return old(self, table.unpack(args))
                end
            end
        end
    end
end)

task.spawn(function()
    pcall(function()
        local old_ray = workspace.Raycast
        workspace.Raycast = function(self, origin, direction, params)
            local ext_dir = direction * CFG.ray_extend
            return old_ray(self, origin, ext_dir, params)
        end
    end)
end)

print("[Delta Final loaded] 120fps + headless(transparent) + dash + fx off + melee")
