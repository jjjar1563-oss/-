-- roblox_all_in_one.luau
-- luau / roblox client / full toolkit

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local Config = {
    -- ESP
    esp_enabled = true,
    esp_color = Color3.fromRGB(0, 255, 0),
    -- aimbot
    aimbot_enabled = false,
    aim_fov = 120,
    aim_smooth = 0.35,
    -- fly
    fly_enabled = false,
    fly_speed = 50,
    -- noclip
    noclip_enabled = false,
    -- dash
    dash_time = 0.15,
    back_dash_length = 17.5,
    side_dash_length = 18.0,
    dash_cooldown = 0.5,
    -- performance / visuals
    disable_shadows = true,
    disable_post_fx = true,
    reduce_quality = true,
    remove_fog = true,
    headless_mode = false,
    headless_fov = 120,
    -- fps
    target_fps = 120,
}

-- =========================================================
-- 1. FPS CAP / PERFORMANCE
-- =========================================================
local function apply_fps_cap(fps)
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
    end)
end

-- =========================================================
-- 2. GRAPHICS OPTIMIZATION / NO SHADOWS
-- =========================================================
local function optimize_graphics()
    if Config.disable_shadows then
        Lighting.GlobalShadows = false
        Lighting.ShadowSoftness = 0
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
    end

    if Config.remove_fog then
        Lighting.FogEnd = 1e6
        Lighting.FogStart = 1e6
        for _, c in ipairs(Lighting:GetChildren()) do
            if c:IsA("Atmosphere") or c:IsA("Clouds") then
                c.Parent = nil
            end
        end
    end

    if Config.disable_post_fx then
        for _, c in ipairs(Lighting:GetChildren()) do
            if c:IsA("PostEffect") or c:IsA("BloomEffect")
               or c:IsA("BlurEffect") or c:IsA("SunRaysEffect")
               or c:IsA("DepthOfFieldEffect") then
                c.Enabled = false
            end
        end
    end

    if Config.reduce_quality then
        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
            settings().Rendering.TextureQuality = Enum.TextureQuality.Low
        end)
    end
end

local function strip_part_shadows()
    if not Config.disable_shadows then return end
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            pcall(function()
                d.CastShadow = false
                d.Reflectance = 0
            end)
        end
    end
end

-- =========================================================
-- 3. ESP
-- =========================================================
local esp_gui = Instance.new("ScreenGui")
esp_gui.Name = "HE_ESP"
esp_gui.ResetOnSpawn = false
esp_gui.IgnoreGuiInset = true
esp_gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local esp_frames = {}

local function create_esp_frame()
    local frame = Instance.new("Frame")
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.Visible = false

    local box = Instance.new("Frame")
    box.Name = "Box"
    box.BackgroundTransparency = 1
    box.BorderColor3 = Config.esp_color
    box.BorderSizePixel = 1
    box.Size = UDim2.fromScale(1, 1)
    box.Parent = frame

    local health_bg = Instance.new("Frame")
    health_bg.Name = "HealthBg"
    health_bg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    health_bg.BorderSizePixel = 0
    health_bg.Position = UDim2.fromOffset(-6, 0)
    health_bg.Size = UDim2.new(0, 4, 1, 0)
    health_bg.Parent = frame

    local health_fill = Instance.new("Frame")
    health_fill.Name = "HealthFill"
    health_fill.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    health_fill.BorderSizePixel = 0
    health_fill.Parent = health_bg

    local name_label = Instance.new("TextLabel")
    name_label.Name = "Name"
    name_label.BackgroundTransparency = 1
    name_label.TextColor3 = Color3.fromRGB(255, 255, 255)
    name_label.TextScaled = true
    name_label.Font = Enum.Font.Code
    name_label.Position = UDim2.fromOffset(0, -16)
    name_label.Size = UDim2.new(1, 0, 0, 16)
    name_label.Parent = frame

    frame.Parent = esp_gui
    return frame
end

local function update_esp()
    if not Config.esp_enabled then
        for _, f in pairs(esp_frames) do f.Visible = false end
        return
    end

    local used = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local char = player.Character
        if not char then continue end

        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then continue end

        local sp, on = Camera:WorldToViewportPoint(root.Position)
        if not on then continue end

        local dist = (Camera.CFrame.Position - root.Position).Magnitude
        local h = math.clamp(12000 / dist, 15, 300)
        local w = h * 0.5
        local tl = Vector2.new(sp.X - w / 2, sp.Y - h)

        local frame = esp_frames[player]
        if not frame then
            frame = create_esp_frame()
            esp_frames[player] = frame
        end
        used[player] = true

        frame.Visible = true
        frame.Position = UDim2.fromOffset(tl.X, tl.Y)
        frame.Size = UDim2.fromOffset(w, h)

        local ratio = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        local bg = frame:FindFirstChild("HealthBg")
        local fill = bg:FindFirstChild("HealthFill")
        fill.Size = UDim2.new(1, 0, ratio, 0)
        fill.Position = UDim2.new(0, 0, 1 - ratio, 0)
        fill.BackgroundColor3 = Color3.fromRGB(
            math.floor(255 * (1 - ratio)),
            math.floor(255 * ratio),
            0
        )

        local lbl = frame:FindFirstChild("Name")
        lbl.Text = string.format("%s [%dm]", player.Name, math.floor(dist))
    end

    for p, f in pairs(esp_frames) do
        if not used[p] then f.Visible = false end
    end
end

-- =========================================================
-- 4. AIMBOT
-- =========================================================
RunService.RenderStepped:Connect(function()
    if not Config.aimbot_enabled then return end
    local best, best_d = nil, math.huge
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

    for _, p in ipairs(Players:GetPlayers()) do
        if p == LocalPlayer then continue end
        local c = p.Character
        if not c then continue end
        local r = c:FindFirstChild("HumanoidRootPart")
        local h = c:FindFirstChildOfClass("Humanoid")
        if not r or not h or h.Health <= 0 then continue end

        local sp, on = Camera:WorldToViewportPoint(r.Position)
        if not on then continue end

        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
        if d <= Config.aim_fov and d < best_d then
            best_d = d
            best = r
        end
    end

    if best then
        local dir = (best.Position - Camera.CFrame.Position).Unit
        local target = CFrame.new(Camera.CFrame.Position, Camera.CFrame.Position + dir)
        Camera.CFrame = Camera.CFrame:Lerp(target, Config.aim_smooth)
    end
end)

-- =========================================================
-- 5. FLY
-- =========================================================
RunService.Heartbeat:Connect(function()
    if not Config.fly_enabled then return end
    local c = LocalPlayer.Character
    if not c then return end
    local r = c:FindFirstChild("HumanoidRootPart")
    if not r then return end

    local cf = Camera.CFrame
    local mv = Vector3.zero
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then mv += cf.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then mv -= cf.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then mv -= cf.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then mv += cf.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then mv += Vector3.new(0, 1, 0) end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then mv -= Vector3.new(0, 1, 0) end

    if mv.Magnitude > 0 then mv = mv.Unit * Config.fly_speed end
    r.AssemblyLinearVelocity = mv
end)

-- =========================================================
-- 6. NOCLIP
-- =========================================================
local function set_noclip(state)
    Config.noclip_enabled = state
    local c = LocalPlayer.Character
    if not c then return end
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("BasePart") then
            d.CanCollide = not state
        end
    end
end

-- =========================================================
-- 7. DASH (back 17.5 / side 18)
-- =========================================================
local last_dash = 0
local dash_conn = nil

local function dash_direction()
    local look = Camera.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 1e-3 then flat = Vector3.new(0, 0, 1) else flat = flat.Unit end
    local right = flat:Cross(Vector3.new(0, 1, 0)).Unit

    if UserInputService:IsKeyDown(Enum.KeyCode.S) then
        return -flat, Config.back_dash_length
    elseif UserInputService:IsKeyDown(Enum.KeyCode.A) then
        return -right, Config.side_dash_length
    elseif UserInputService:IsKeyDown(Enum.KeyCode.D) then
        return right, Config.side_dash_length
    end
    return nil, 0
end

local function do_dash(dir, len)
    local c = LocalPlayer.Character
    if not c then return end
    local r = c:FindFirstChild("HumanoidRootPart")
    if not r then return end

    local now = os.clock()
    if now - last_dash < Config.dash_cooldown then return end
    last_dash = now

    local speed = len / Config.dash_time
    local vel = dir * speed
    if dash_conn then dash_conn:Disconnect() end

    local t0 = os.clock()
    dash_conn = RunService.Heartbeat:Connect(function()
        local cc = LocalPlayer.Character
        local rr = cc and cc:FindFirstChild("HumanoidRootPart")
        if not rr or os.clock() - t0 >= Config.dash_time then
            if dash_conn then dash_conn:Disconnect(); dash_conn = nil end
            return
        end
        rr.AssemblyLinearVelocity = Vector3.new(vel.X, rr.AssemblyLinearVelocity.Y, vel.Z)
    end)
end

-- =========================================================
-- 8. HEADLESS
-- =========================================================
local headless_conn = nil

local function hide_local_char()
    local c = LocalPlayer.Character
    if not c then return end
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("BasePart") or d:IsA("Decal") then
            d.Transparency = 1
            d.CastShadow = false
        elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
            d.Enabled = false
        end
    end
end

local function start_headless()
    if headless_conn then return end
    hide_local_char()
    headless_conn = RunService.RenderStepped:Connect(function()
        if not Config.headless_mode then return end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        cam.CameraType = Enum.CameraType.Scriptable
        cam.FieldOfView = Config.headless_fov
        cam.CFrame = CFrame.new(Vector3.new(0, 500, 0), Vector3.new(0, 0, 0))
    end)
end

local function stop_headless()
    if headless_conn then headless_conn:Disconnect(); headless_conn = nil end
    local cam = Workspace.CurrentCamera
    if cam then cam.CameraType = Enum.CameraType.Custom end
end

local function toggle_headless(state)
    Config.headless_mode = state
    if state then start_headless() else stop_headless() end
end

-- =========================================================
-- 9. INPUT TOGGLES
-- =========================================================
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    local k = input.KeyCode

    if k == Enum.KeyCode.F1 then
        Config.esp_enabled = not Config.esp_enabled
    elseif k == Enum.KeyCode.F2 then
        Config.aimbot_enabled = not Config.aimbot_enabled
    elseif k == Enum.KeyCode.F3 then
        Config.fly_enabled = not Config.fly_enabled
    elseif k == Enum.KeyCode.F4 then
        set_noclip(not Config.noclip_enabled)
    elseif k == Enum.KeyCode.F5 then
        toggle_headless(not Config.headless_mode)
    elseif k == Enum.KeyCode.LeftShift then
        local dir, len = dash_direction()
        if dir then do_dash(dir, len) end
    end
end)

-- =========================================================
-- 10. BOOT
-- =========================================================
optimize_graphics()
strip_part_shadows()
apply_fps_cap(Config.target_fps)

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    strip_part_shadows()
    if Config.headless_mode then hide_local_char() end
end)

RunService.RenderStepped:Connect(update_esp)

task.spawn(function()
    while task.wait(2) do
        if Config.disable_shadows then strip_part_shadows() end
    end
end)
