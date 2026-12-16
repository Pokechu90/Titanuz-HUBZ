-- ============================================================================
-- TITANUS HUB — DEATH BALL (Standalone)
-- PlaceId: 16596451038
-- Auto Parry, Ball ESP, Player ESP, Movement Hacks
-- ============================================================================

local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace       = game:GetService("Workspace")
local Lighting        = game:GetService("Lighting")
local LocalPlayer     = Players.LocalPlayer
if not LocalPlayer then Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); LocalPlayer = Players.LocalPlayer end

local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ======================================================================
-- LIBRARY LOADER
-- ======================================================================
local Library, SaveManager, ThemeManager
do
    local ok, err = pcall(function()
        local src = game:HttpGet("https://raw.githubusercontent.com/bevankeren/BeverlyLIB/main/BeverlyLIB.lua")
        local loaded = loadstring(src)
        if loaded then loaded() end
    end)
    if not ok then warn("[Titanus] Library load failed: " .. tostring(err)) return end
    Library      = getgenv().Library or _G.Library
    SaveManager  = getgenv().SaveManager or _G.SaveManager
    ThemeManager = getgenv().ThemeManager or _G.ThemeManager
    if not Library then warn("[Titanus] Library not found after load") return end
end

-- ======================================================================
-- STATE
-- ======================================================================
local S = {
    -- Auto Parry
    autoParryEnabled   = false,
    parryDistance       = 8,
    parryVelocityGate  = 2,
    parryCooldown      = 0.3,

    -- Ball ESP
    ballESPEnabled     = false,
    ballESPColor       = Color3.fromRGB(255, 255, 0),

    -- Player ESP
    espEnabled         = false,
    espHighlight       = true,
    espNames           = true,
    espHealth          = true,
    espDistance         = true,
    espHighlightColor  = Color3.fromRGB(255, 0, 0),
    espFillTransparency = 0.75,
    espMaxDistance      = 2000,

    -- Movement
    speedEnabled     = false,
    speedValue       = 16,
    jumpEnabled      = false,
    jumpValue        = 50,
    flyEnabled       = false,
    flySpeed         = 50,
    noclipEnabled    = false,
    infJumpEnabled   = false,
    fullbrightEnabled = false,
}

-- ======================================================================
-- CONNECTIONS / CLEANUP
-- ======================================================================
local connections = {}
local cleanups = {}

local function regConn(conn)
    table.insert(connections, conn)
    return conn
end

local function cleanup()
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    for _, fn in ipairs(cleanups) do pcall(fn) end
    connections, cleanups = {}, {}
end

local function isAlive()
    local char = LocalPlayer.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0
end

-- ======================================================================
-- BALL FINDING (cached, refreshed periodically)
-- ======================================================================
local BALL_NAME = "HighestEloPart"
local cachedBall = nil
local lastBallSearch = 0

local function findBall()
    local now = tick()
    if cachedBall and cachedBall.Parent then return cachedBall end
    if now - lastBallSearch < 0.2 then return nil end
    lastBallSearch = now
    cachedBall = Workspace:FindFirstChild(BALL_NAME, true)
    return cachedBall
end

-- ======================================================================
-- AUTO PARRY — F key via VirtualInputManager
-- ======================================================================
local lastParryTime = 0

local function pressF()
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F, false, game)
        task.delay(0.05, function()
            pcall(function()
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F, false, game)
            end)
        end)
    end)
end

regConn(RunService.Heartbeat:Connect(function()
    if not S.autoParryEnabled or not isAlive() then return end

    local ball = findBall()
    if not ball or not ball:IsA("BasePart") then return end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local dist = (ball.Position - hrp.Position).Magnitude
    if dist > S.parryDistance then return end

    local vel = ball.AssemblyLinearVelocity or ball.Velocity
    if vel.Magnitude < S.parryVelocityGate then return end

    local now = tick()
    if now - lastParryTime < S.parryCooldown then return end

    -- Velocity direction check: ball should be coming toward us
    local toPlayer = (hrp.Position - ball.Position).Unit
    local ballDir = vel.Unit
    if toPlayer:Dot(ballDir) < 0.2 then return end

    lastParryTime = now
    pressF()
end))

-- ======================================================================
-- BALL ESP
-- ======================================================================
local ballHighlight = nil

regConn(RunService.Heartbeat:Connect(function()
    local ball = findBall()
    if S.ballESPEnabled and ball then
        if not ballHighlight or not ballHighlight.Parent then
            ballHighlight = Instance.new("Highlight")
            ballHighlight.Name = "TitanusBallESP"
            ballHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            ballHighlight.FillTransparency = 0.3
            ballHighlight.OutlineTransparency = 0
        end
        ballHighlight.FillColor = S.ballESPColor
        ballHighlight.OutlineColor = S.ballESPColor
        if ballHighlight.Adornee ~= ball then ballHighlight.Adornee = ball end
        if ballHighlight.Parent ~= ball then ballHighlight.Parent = ball end
    elseif ballHighlight then
        pcall(game.Destroy, ballHighlight)
        ballHighlight = nil
    end
end))

table.insert(cleanups, function()
    if ballHighlight then pcall(game.Destroy, ballHighlight) end
end)

-- ======================================================================
-- PLAYER ESP
-- ======================================================================
local espObjects = {}

local function cleanupESP(player)
    local obj = espObjects[player]
    if obj then
        if obj.highlight then pcall(game.Destroy, obj.highlight) end
        if obj.billboard then pcall(game.Destroy, obj.billboard) end
        espObjects[player] = nil
    end
end

local function cleanupAllESP()
    for plr in pairs(espObjects) do cleanupESP(plr) end
end

local function createESP(player)
    if player == LocalPlayer then return end
    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local humanoid = char:FindFirstChildOfClass("Humanoid")

    cleanupESP(player)
    local obj = {}

    if S.espHighlight then
        local hl = Instance.new("Highlight")
        hl.Name = "TitanusESP"
        hl.Adornee = char
        hl.FillColor = S.espHighlightColor
        hl.OutlineColor = S.espHighlightColor
        hl.FillTransparency = S.espFillTransparency
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = char
        obj.highlight = hl
    end

    if S.espNames or S.espHealth or S.espDistance then
        local bb = Instance.new("BillboardGui")
        bb.Name = "TitanusInfo"
        bb.Adornee = hrp
        bb.Size = UDim2.fromOffset(200, 60)
        bb.StudsOffset = Vector3.new(0, 3, 0)
        bb.AlwaysOnTop = true
        bb.LightInfluence = 0
        bb.Parent = char

        local nameLabel = Instance.new("TextLabel", bb)
        nameLabel.Name = "Name"
        nameLabel.Size = UDim2.new(1, 0, 0.33, 0)
        nameLabel.BackgroundTransparency = 1
        nameLabel.TextColor3 = Color3.new(1, 1, 1)
        nameLabel.TextStrokeTransparency = 0.3
        nameLabel.Font = Enum.Font.GothamBold
        nameLabel.TextSize = IS_MOBILE and 10 or 13
        nameLabel.Text = player.DisplayName

        local healthLabel = Instance.new("TextLabel", bb)
        healthLabel.Name = "Health"
        healthLabel.Size = UDim2.new(1, 0, 0.33, 0)
        healthLabel.Position = UDim2.new(0, 0, 0.33, 0)
        healthLabel.BackgroundTransparency = 1
        healthLabel.TextColor3 = Color3.fromRGB(0, 255, 0)
        healthLabel.TextStrokeTransparency = 0.3
        healthLabel.Font = Enum.Font.Gotham
        healthLabel.TextSize = IS_MOBILE and 9 or 12

        local distLabel = Instance.new("TextLabel", bb)
        distLabel.Name = "Dist"
        distLabel.Size = UDim2.new(1, 0, 0.33, 0)
        distLabel.Position = UDim2.new(0, 0, 0.66, 0)
        distLabel.BackgroundTransparency = 1
        distLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
        distLabel.TextStrokeTransparency = 0.3
        distLabel.Font = Enum.Font.Gotham
        distLabel.TextSize = IS_MOBILE and 8 or 11

        obj.billboard = bb
        obj.nameLabel = nameLabel
        obj.healthLabel = healthLabel
        obj.distLabel = distLabel
        obj.humanoid = humanoid
    end
    espObjects[player] = obj
end

local function refreshAllESP()
    cleanupAllESP()
    if not S.espEnabled then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then createESP(plr) end
    end
end

local espTick = 0
regConn(RunService.Heartbeat:Connect(function()
    espTick = espTick + 1
    if espTick % (IS_MOBILE and 6 or 3) ~= 0 then return end
    if not S.espEnabled then return end
    local myChar = LocalPlayer.Character
    local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHRP then return end
    local myPos = myHRP.Position

    for plr, obj in pairs(espObjects) do
        local char = plr.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") then
            cleanupESP(plr)
            continue
        end
        local dist = (char.HumanoidRootPart.Position - myPos).Magnitude
        local inRange = dist <= S.espMaxDistance
        if obj.highlight then obj.highlight.Enabled = inRange end
        if obj.billboard then obj.billboard.Enabled = inRange end
        if not inRange then continue end

        if obj.healthLabel and obj.humanoid then
            local hp, maxHp = obj.humanoid.Health, obj.humanoid.MaxHealth
            if S.espHealth and maxHp > 0 then
                local pct = math.floor((hp / maxHp) * 100)
                obj.healthLabel.Text = ("%d/%d (%d%%)"):format(math.floor(hp), math.floor(maxHp), pct)
                obj.healthLabel.TextColor3 = Color3.new(math.clamp(1 - hp/maxHp, 0, 1), math.clamp(hp/maxHp, 0, 1), 0)
                obj.healthLabel.Visible = true
            else
                obj.healthLabel.Visible = false
            end
        end
        if obj.distLabel then
            obj.distLabel.Text = S.espDistance and ("[%.0f]"):format(dist) or ""
            obj.distLabel.Visible = S.espDistance
        end
        if obj.nameLabel then obj.nameLabel.Visible = S.espNames end
    end
end))

regConn(Players.PlayerAdded:Connect(function(plr)
    regConn(plr.CharacterAdded:Connect(function()
        task.wait(0.5)
        if S.espEnabled then createESP(plr) end
    end))
end))
regConn(Players.PlayerRemoving:Connect(function(plr) cleanupESP(plr) end))
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer then
        regConn(plr.CharacterAdded:Connect(function()
            task.wait(0.5)
            if S.espEnabled then createESP(plr) end
        end))
    end
end

table.insert(cleanups, cleanupAllESP)

-- ======================================================================
-- MOVEMENT HACKS (same as rivals but standalone)
-- ======================================================================
local flyActive, flyBody, flyGyro = false, nil, nil

local function getHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function applySpeed()
    local hum = getHumanoid()
    if hum and S.speedEnabled then hum.WalkSpeed = S.speedValue end
end
local function resetSpeed()
    local hum = getHumanoid()
    if hum then hum.WalkSpeed = 16 end
end
local function applyJump()
    local hum = getHumanoid()
    if hum and S.jumpEnabled then hum.JumpPower = S.jumpValue; hum.UseJumpPower = true end
end
local function resetJump()
    local hum = getHumanoid()
    if hum then hum.JumpPower = 50 end
end

local function startFly()
    if flyActive then return end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    flyActive = true
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bv.Velocity = Vector3.zero
    bv.Parent = hrp
    flyBody = bv
    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
    bg.P = 9000
    bg.Parent = hrp
    flyGyro = bg
end
local function stopFly()
    flyActive = false
    if flyBody then pcall(game.Destroy, flyBody); flyBody = nil end
    if flyGyro then pcall(game.Destroy, flyGyro); flyGyro = nil end
end

regConn(RunService.RenderStepped:Connect(function()
    if not flyActive or not flyBody or not flyGyro then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local dir = Vector3.zero
    if IS_MOBILE then
        dir = cam.CFrame.LookVector
    else
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.yAxis end
    end
    flyBody.Velocity = dir.Magnitude > 0.01 and dir.Unit * S.flySpeed or Vector3.zero
    flyGyro.CFrame = cam.CFrame
end))

regConn(RunService.Stepped:Connect(function()
    if not S.noclipEnabled then return end
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then part.CanCollide = false end
    end
end))

regConn(UserInputService.JumpRequest:Connect(function()
    if not S.infJumpEnabled then return end
    local hum = getHumanoid()
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

regConn(LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.3)
    if S.speedEnabled then applySpeed() end
    if S.jumpEnabled then applyJump() end
    if S.flyEnabled then startFly() end
end))

local origAmbient = Lighting.Ambient
local origOutdoor = Lighting.OutdoorAmbient
local origBrightness = Lighting.Brightness
local origClock = Lighting.ClockTime

local function applyFullbright()
    if S.fullbrightEnabled then
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
    end
end
local function resetFullbright()
    Lighting.Ambient = origAmbient
    Lighting.OutdoorAmbient = origOutdoor
    Lighting.Brightness = origBrightness
    Lighting.ClockTime = origClock
end

table.insert(cleanups, function()
    stopFly(); resetSpeed(); resetJump(); resetFullbright()
end)

-- ======================================================================
-- UI
-- ======================================================================
local Window = Library:CreateWindow({
    Title    = "Titanus",
    Version  = "Death Ball",
    TabLayout = "Side",
    IconRail  = true,
    ModuleAccents = true,
    ShowProfile   = true,
    Username      = true,
    AdaptiveColumns = true,
    GlobalSearch    = true,
    Badge           = "v1.0",
    FooterLeft      = "Titanus · Death Ball",
    FooterRight     = "v1.0",
    Size            = IS_MOBILE and UDim2.fromOffset(460, 380) or UDim2.fromOffset(920, 560),
    SideTabsWidth   = IS_MOBILE and 120 or 160,
    Center          = true,
    AutoShow        = true,
    AlwaysOnTop     = true,
    CornerRadius    = 12,
    ToggleButtonIcon = "flame",
    Resizable       = not IS_MOBILE,
    NotifySide      = "Right",
    ToggleKeybind   = Enum.KeyCode.RightShift,
    Animations      = { ToggleWindow = true, TabSwitch = true, Groupbox = true, Dropdown = true, KeyPicker = true },
})

Window:SetProfile({ Name = LocalPlayer.DisplayName, Game = "Death Ball" })
Window:SetScriptStatus("Active", "Death Ball")

-- AUTO PARRY TAB
local tabParry = Window:AddTab({ Name = "Auto Parry", Icon = "shield", Description = "Automatic parrying" })
local grpParry = tabParry:AddLeftGroupbox("Auto Parry")

grpParry:AddToggle("autoParryEnabled", { Text = "Enable Auto Parry", Default = false, Callback = function(v) S.autoParryEnabled = v end })
grpParry:AddSlider("parryDistance", { Text = "Parry Distance (studs)", Default = 8, Min = 3, Max = 20, Rounding = 1, Callback = function(v) S.parryDistance = v end })
grpParry:AddSlider("parryVelocityGate", { Text = "Min Ball Velocity", Default = 2, Min = 0.5, Max = 10, Rounding = 1, Callback = function(v) S.parryVelocityGate = v end })
grpParry:AddSlider("parryCooldown", { Text = "Cooldown (sec)", Default = 0.3, Min = 0.1, Max = 1, Rounding = 2, Callback = function(v) S.parryCooldown = v end })

local grpBall = tabParry:AddRightGroupbox("Ball ESP")
grpBall:AddToggle("ballESPEnabled", { Text = "Ball ESP", Default = false, Callback = function(v) S.ballESPEnabled = v end })
grpBall:AddColorpicker("ballESPColor", { Title = "Ball Color", Default = Color3.fromRGB(255, 255, 0), Callback = function(v) S.ballESPColor = v end })

-- ESP TAB
local tabESP = Window:AddTab({ Name = "ESP", Icon = "eye", Description = "Player ESP" })
local grpESP = tabESP:AddLeftGroupbox("Player ESP")

grpESP:AddToggle("espEnabled", { Text = "Enable ESP", Default = false, Callback = function(v) S.espEnabled = v; if v then refreshAllESP() else cleanupAllESP() end end })
grpESP:AddToggle("espHighlight", { Text = "Highlight (Chams)", Default = true, Callback = function(v) S.espHighlight = v; refreshAllESP() end })
grpESP:AddToggle("espNames", { Text = "Show Names", Default = true, Callback = function(v) S.espNames = v end })
grpESP:AddToggle("espHealth", { Text = "Show Health", Default = true, Callback = function(v) S.espHealth = v end })
grpESP:AddToggle("espDistance", { Text = "Show Distance", Default = true, Callback = function(v) S.espDistance = v end })
grpESP:AddSlider("espMaxDistance", { Text = "Max Distance", Default = 2000, Min = 100, Max = 5000, Rounding = 0, Callback = function(v) S.espMaxDistance = v end })

local grpColors = tabESP:AddRightGroupbox("Colors")
grpColors:AddColorpicker("espHighlightColor", { Title = "Highlight Color", Default = Color3.fromRGB(255, 0, 0), Callback = function(v) S.espHighlightColor = v; refreshAllESP() end })
grpColors:AddSlider("espFillTransparency", { Text = "Fill Transparency", Default = 0.75, Min = 0, Max = 1, Rounding = 2, Callback = function(v) S.espFillTransparency = v; refreshAllESP() end })

-- MOVEMENT TAB
local tabMove = Window:AddTab({ Name = "Movement", Icon = "zap", Description = "Speed, Fly, Noclip" })
local grpSpeed = tabMove:AddLeftGroupbox("Speed & Jump")

grpSpeed:AddToggle("speedEnabled", { Text = "Speed Hack", Default = false, Callback = function(v) S.speedEnabled = v; if v then applySpeed() else resetSpeed() end end })
grpSpeed:AddSlider("speedValue", { Text = "Walk Speed", Default = 16, Min = 16, Max = 200, Rounding = 0, Callback = function(v) S.speedValue = v; if S.speedEnabled then applySpeed() end end })
grpSpeed:AddToggle("jumpEnabled", { Text = "Jump Power", Default = false, Callback = function(v) S.jumpEnabled = v; if v then applyJump() else resetJump() end end })
grpSpeed:AddSlider("jumpValue", { Text = "Jump Power", Default = 50, Min = 50, Max = 500, Rounding = 0, Callback = function(v) S.jumpValue = v; if S.jumpEnabled then applyJump() end end })
grpSpeed:AddToggle("infJumpEnabled", { Text = "Infinite Jump", Default = false, Callback = function(v) S.infJumpEnabled = v end })

local grpFly = tabMove:AddRightGroupbox("Fly & Noclip")
grpFly:AddToggle("flyEnabled", { Text = "Fly" .. (IS_MOBILE and " (camera forward)" or ""), Default = false, Callback = function(v) S.flyEnabled = v; if v then startFly() else stopFly() end end })
grpFly:AddSlider("flySpeed", { Text = "Fly Speed", Default = 50, Min = 10, Max = 300, Rounding = 0, Callback = function(v) S.flySpeed = v end })
grpFly:AddToggle("noclipEnabled", { Text = "Noclip", Default = false, Callback = function(v) S.noclipEnabled = v end })
grpFly:AddToggle("fullbrightEnabled", { Text = "Fullbright", Default = false, Callback = function(v) S.fullbrightEnabled = v; if v then applyFullbright() else resetFullbright() end end })

-- SETTINGS TAB
local tabSettings = Window:AddTab({ Name = "Settings", Icon = "settings", Description = "Themes & configs" })

if ThemeManager then
    ThemeManager:SetLibrary(Library)
    ThemeManager:SetFolder("Titanus")
    ThemeManager:ApplyToTab(tabSettings)
end
if SaveManager then
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetFolder("Titanus/DeathBall")
    SaveManager:BuildConfigSection(tabSettings)
    SaveManager:LoadAutoloadConfig()
end

Library:Notify("Titanus", "Death Ball script loaded. Press RightShift to toggle.", 4)
