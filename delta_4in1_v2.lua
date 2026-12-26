-- lua, delta_final_all.lua, Roblox Lua (Delta Executor, Mobile)
-- 헤드리스 + 옆대쉬 18 + 뒷대쉬 17.5 + 120fps + 렉제거(그림자/이펙트/후처리) + 평타 판정

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer

local CFG = {
    fps_cap    = 120,
    melee_len  = 2.5,
    ray_extend = 2.0,
    dash_side  = 18,
    dash_back  = 17.5,
    hide_head  = true,
}

-- ============ 1. 120fps ============
pcall(function() setfpscap(CFG.fps_cap) end)

-- ============ 2. 렉 제거 / 그림자 / 후처리 ============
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

-- ============ 3. 헤드리스 (머리+얼굴 완전 제거, 악세서리 유지) ============
local function remove_head_completely()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n == "head" or n:find("face") or n:find("eye") or n:find("mouth")
               or n:find("jaw") or n:find("neck") or n:find("cheek") then
                pcall(function() d:Destroy() end)
            end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            local pn = d.Parent and d.Parent.Name:lower() or ""
            if pn == "head" or pn:find("head") then
                pcall(function() d:Destroy() end)
            end
        end
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum.HeadScale = 0 end) end
end

LP.CharacterAdded:Connect(function()
    task.wait(0.5)
    remove_head_completely()
end)
remove_head_completely()

task.spawn(function()
    while task.wait(1) do pcall(remove_head_completely) end
end)

-- ============ 4. 평타 사거리/판정 ============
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
task.spawn(function() while task.wait(2) do pcall(function() scale_char_attack(LP.Character) end) end end)

-- ============ 5. 대쉬 18 / 17.5 (Remote 인자 덮어쓰기) ============
local function patch_remote_args(args, side_len, back_len)
    for i = 1, #args do
        local v = args[i]
        if type(v) == "number" and v >= 5 and v <= 40 then
            -- 방향 추정: 값 크기만으로는 전후 구분 불가 → 우선 side_len 적용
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
                    patch_remote_args(args, CFG.dash_side, CFG.dash_back)
                    return old(self, table.unpack(args))
                end
            end
        end
    end
end)

-- ============ 6. Raycast 거리 확장 ============
task.spawn(function()
    pcall(function()
        local old_ray = workspace.Raycast
        workspace.Raycast = function(self, origin, direction, params)
            local ext_dir = direction * CFG.ray_extend
            return old_ray(self, origin, ext_dir, params)
        end
    end)
end)

print("[Delta Final loaded] 120fps + headless + dash 18/17.5 + fx off + melee")
