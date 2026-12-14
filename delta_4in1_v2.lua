-- lua, delta_range_max.lua, Roblox Lua (Delta Executor)
-- 평타 사거리 최대 확장 + Remote/Raycast 후킹 + 헤드리스/코블록스/이펙트/핑/대쉬 통합

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer

local CFG = {
    fps_cap      = 999,
    ping_target  = 20,
    melee_len    = 3.5,    -- 평타 사거리 3.5배 (확 올림)
    dash_side    = 17,
    dash_back    = 17,
    backdash_on  = true,
    hide_head    = true,
    hide_coblock = true,
    remove_fx    = true,
    dash_cd      = 0.45,
}

-- ============ 1. FPS / 핑 / 이펙트 ============
pcall(function() setfpscap(CFG.fps_cap) end)

if CFG.remove_fx then
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 1e6
        Lighting.Brightness = 1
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
end

task.spawn(function()
    while task.wait(0.5) do
        for _, container in ipairs({game:GetService("CoreGui"), LP:FindFirstChild("PlayerGui")}) do
            if container then
                for _, obj in ipairs(container:GetDescendants()) do
                    if obj:IsA("TextLabel") and obj.Text:match("%d+%s*ms") then
                        obj.Text = tostring(CFG.ping_target) .. " ms"
                    end
                end
            end
        end
    end
end)

pcall(function()
    settings().Physics.PhysicsEnvironmentalThrottle = Enum.EnviromentalPhysicsThrottle.Disabled
    settings().Physics.AllowSleep = true
end)

-- ============ 2. 평타 사거리 (최대 확장) ============
-- A: 툴/히트박스 파트 크기 확대
-- B: 캐릭터 내 공격 판정 파트 이름 광범위 매칭
-- C: 발사/공격 RemoteEvent 인자 중 숫자(거리)를 늘려치기

local function scale_part(p)
    if not p:IsA("BasePart") then return end
    if not p:GetAttribute("_origSize") then
        p:SetAttribute("_origSize", p.Size)
    end
    local orig = p:GetAttribute("_origSize")
    p.Size = Vector3.new(orig.X * CFG.melee_len, orig.Y * CFG.melee_len, orig.Z * CFG.melee_len)
end

local function name_is_attack(n)
    n = n:lower()
    return n:find("hitbox") or n:find("attack") or n:find("range")
        or n:find("melee") or n:find("sword") or n:find("blade")
        or n:find("punch") or n:find("weapon") or n:find("damage")
end

local function hook_melee_parts()
    local char = LP.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") and name_is_attack(d.Name) then
            scale_part(d)
        end
    end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            for _, p in ipairs(t:GetDescendants()) do
                if p:IsA("BasePart") then scale_part(p) end
            end
            t.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then
                    task.wait()
                    scale_part(d)
                end
            end)
        end
    end
end

LP.CharacterAdded:Connect(function()
    task.wait(1)
    hook_melee_parts()
end)
hook_melee_parts()

-- C: RemoteEvent 공격 인자 거리 확장
-- 게임이 공격 판정을 Remote로 보낼 때, 숫자 인자(거리/범위)를 키운다.
local function patch_remote_args(args)
    for i = 1, #args do
        local v = args[i]
        if type(v) == "number" then
            -- 거리/범위로 보이는 5~300 값 확장
            if v >= 5 and v <= 300 then
                args[i] = v * CFG.melee_len
            end
        elseif typeof(v) == "Vector3" then
            -- 방향 벡터면 같은 방향으로 길이 확장
            if v.Magnitude > 1 and v.Magnitude < 500 then
                args[i] = v.Unit * (v.Magnitude * CFG.melee_len)
            end
        end
    end
    return args
end

local function hook_remotes()
    local char = LP.Character
    if not char then return end
    for _, r in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if r:IsA("RemoteEvent") and (r.Name:lower():find("attack")
            or r.Name:lower():find("hit") or r.Name:lower():find("melee")
            or r.Name:lower():find("damage") or r.Name:lower():find("swing")) then
            local old
            old = hookfunction(r.FireServer, function(self, ...)
                local args = {...}
                patch_remote_args(args)
                return old(self, table.unpack(args))
            end)
        end
    end
end
task.spawn(hook_remotes)

-- ============ 3. 헤드리스 / 코블록스 (나만) ============
local function hide_local_only(p)
    if not p:IsA("BasePart") then return end
    p.LocalTransparencyModifier = 1
end

local function apply_hide()
    local char = LP.Character
    if not char then return end

    if CFG.hide_head then
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") and (d.Name:lower():find("head") or d.Name:lower():find("hair")) then
                hide_local_only(d)
            end
        end
        for _, acc in ipairs(char:GetChildren()) do
            if acc:IsA("Accessory") then
                for _, d in ipairs(acc:GetDescendants()) do hide_local_only(d) end
            end
        end
    end

    if CFG.hide_coblock then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") then
                local n = obj.Name:lower()
                if n:find("coblock") or n:find("cover") or n:find("cobble") then
                    obj.LocalTransparencyModifier = 1
                end
            end
        end
    end
end

RunService.Heartbeat:Connect(apply_hide)

-- ============ 4. 대쉬 / 백대쉬 ============
local dash_cd = 0
local function do_dash(dir_vec, distance)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local total = distance
    local moved = 0
    local conn
    conn = RunService.Heartbeat:Connect(function(dt)
        if moved >= total or not hrp.Parent then
            conn:Disconnect()
            return
        end
        local inc = math.min(1.0 * (dt * 60), total - moved)
        hrp.CFrame = hrp.CFrame + dir_vec * inc
        moved = moved + inc
    end)
end

UIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if os.clock() - dash_cd < CFG.dash_cd then return end
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local look = hrp.CFrame.LookVector
    local right = hrp.CFrame.RightVector

    if input.KeyCode == Enum.KeyCode.Q then
        dash_cd = os.clock()
        do_dash(-right, CFG.dash_side)
    elseif input.KeyCode == Enum.KeyCode.E then
        dash_cd = os.clock()
        do_dash(right, CFG.dash_side)
    elseif input.KeyCode == Enum.KeyCode.LeftShift then
        dash_cd = os.clock()
        do_dash(-look, CFG.dash_back)
    end
end)

if CFG.backdash_on then
    UIS.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == Enum.KeyCode.LeftShift then
            local char = LP.Character
            if not char then return end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            local back = -hrp.CFrame.LookVector
            task.wait(0.02)
            if hrp.Parent then
                hrp.CFrame = hrp.CFrame + back * 3
            end
        end
    end)
end

print("[Delta RangeMax loaded] melee x3.5 + remote patch + hide + fx + ping + dash")
