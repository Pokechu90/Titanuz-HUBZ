-- ============================================================================
-- TITANUS — 11 UNIVERSAL FEATURES (all games)
-- ============================================================================
-- Player ESP, Speed, Jump, Fly, Noclip, Infinite Jump, Fullbright
-- These run on any game, not just Eldforge.

do (function()
    if TitanusGame and TitanusGame:IsGame("eldforge") then return end
    if not ClientCtx or ClientCtx.Unloaded then return end

    local Players       = game:GetService("Players")
    local RunService    = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Lighting      = game:GetService("Lighting")
    local Workspace     = game:GetService("Workspace")
    local LocalPlayer   = Players.LocalPlayer

    local S = ClientCtx.S
    local isAliveEpoch = ClientCtx.isAliveEpoch
    local regConn = ClientCtx.regConn
    local spawnLoop = ClientCtx.spawnLoop

    -- ======================================================================
    -- STATE
    -- ======================================================================
    if not S.universal then
        S.universal = {
            -- ESP
            espEnabled       = false,
            espBoxes         = false,
            espNames         = true,
            espHealth        = true,
            espDistance       = true,
            espHighlight     = true,
            espHighlightColor = Color3.fromRGB(255, 0, 0),
            espFillTransparency = 0.75,
            espOutlineTransparency = 0,
            espMaxDistance    = 2000,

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
    end
    local U = S.universal

    -- ======================================================================
    -- ESP SYSTEM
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
        for plr, _ in pairs(espObjects) do
            cleanupESP(plr)
        end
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

        if U.espHighlight then
            local hl = Instance.new("Highlight")
            hl.Name = "TitanusESP"
            hl.Adornee = char
            hl.FillColor = U.espHighlightColor
            hl.OutlineColor = U.espHighlightColor
            hl.FillTransparency = U.espFillTransparency
            hl.OutlineTransparency = U.espOutlineTransparency
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = char
            obj.highlight = hl
        end

        if U.espNames or U.espHealth or U.espDistance then
            local bb = Instance.new("BillboardGui")
            bb.Name = "TitanusESPInfo"
            bb.Adornee = hrp
            bb.Size = UDim2.fromOffset(200, 60)
            bb.StudsOffset = Vector3.new(0, 3, 0)
            bb.AlwaysOnTop = true
            bb.LightInfluence = 0
            bb.Parent = char

            local nameLabel = Instance.new("TextLabel")
            nameLabel.Name = "NameLabel"
            nameLabel.Size = UDim2.new(1, 0, 0.33, 0)
            nameLabel.Position = UDim2.new(0, 0, 0, 0)
            nameLabel.BackgroundTransparency = 1
            nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
            nameLabel.TextStrokeTransparency = 0.3
            nameLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            nameLabel.Font = Enum.Font.GothamBold
            nameLabel.TextSize = 13
            nameLabel.TextScaled = false
            nameLabel.Text = player.DisplayName
            nameLabel.Parent = bb

            local healthLabel = Instance.new("TextLabel")
            healthLabel.Name = "HealthLabel"
            healthLabel.Size = UDim2.new(1, 0, 0.33, 0)
            healthLabel.Position = UDim2.new(0, 0, 0.33, 0)
            healthLabel.BackgroundTransparency = 1
            healthLabel.TextColor3 = Color3.fromRGB(0, 255, 0)
            healthLabel.TextStrokeTransparency = 0.3
            healthLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            healthLabel.Font = Enum.Font.Gotham
            healthLabel.TextSize = 12
            healthLabel.TextScaled = false
            healthLabel.Text = ""
            healthLabel.Parent = bb

            local distLabel = Instance.new("TextLabel")
            distLabel.Name = "DistLabel"
            distLabel.Size = UDim2.new(1, 0, 0.33, 0)
            distLabel.Position = UDim2.new(0, 0, 0.66, 0)
            distLabel.BackgroundTransparency = 1
            distLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
            distLabel.TextStrokeTransparency = 0.3
            distLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            distLabel.Font = Enum.Font.Gotham
            distLabel.TextSize = 11
            distLabel.TextScaled = false
            distLabel.Text = ""
            distLabel.Parent = bb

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
        if not U.espEnabled then return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                createESP(plr)
            end
        end
    end

    local function updateESP()
        if not U.espEnabled then return end
        local myHRP = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not myHRP then return end
        local myPos = myHRP.Position

        for plr, obj in pairs(espObjects) do
            local char = plr.Character
            if not char or not char:FindFirstChild("HumanoidRootPart") then
                cleanupESP(plr)
                continue
            end
            local hrp = char.HumanoidRootPart
            local dist = (hrp.Position - myPos).Magnitude

            if dist > U.espMaxDistance then
                if obj.highlight then obj.highlight.Enabled = false end
                if obj.billboard then obj.billboard.Enabled = false end
                continue
            else
                if obj.highlight then obj.highlight.Enabled = true end
                if obj.billboard then obj.billboard.Enabled = true end
            end

            if obj.healthLabel and obj.humanoid then
                local hp = obj.humanoid.Health
                local maxHp = obj.humanoid.MaxHealth
                if U.espHealth and maxHp > 0 then
                    local pct = math.floor((hp / maxHp) * 100)
                    obj.healthLabel.Text = ("%d / %d (%d%%)"):format(math.floor(hp), math.floor(maxHp), pct)
                    local r = math.clamp(1 - (hp / maxHp), 0, 1)
                    local g = math.clamp(hp / maxHp, 0, 1)
                    obj.healthLabel.TextColor3 = Color3.new(r, g, 0)
                    obj.healthLabel.Visible = true
                else
                    obj.healthLabel.Visible = false
                end
            end

            if obj.distLabel then
                if U.espDistance then
                    obj.distLabel.Text = ("[%.0f studs]"):format(dist)
                    obj.distLabel.Visible = true
                else
                    obj.distLabel.Visible = false
                end
            end

            if obj.nameLabel then
                obj.nameLabel.Visible = U.espNames
            end
        end
    end

    -- ESP update loop
    spawnLoop("UniversalESPUpdate", 0.1, function()
        if not U.espEnabled then return end
        updateESP()
    end)

    -- Player added/removed
    regConn(Players.PlayerAdded:Connect(function(plr)
        if not U.espEnabled then return end
        regConn(plr.CharacterAdded:Connect(function()
            task.wait(0.5)
            if U.espEnabled and isAliveEpoch() then
                createESP(plr)
            end
        end))
    end))

    regConn(Players.PlayerRemoving:Connect(function(plr)
        cleanupESP(plr)
    end))

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            regConn(plr.CharacterAdded:Connect(function()
                task.wait(0.5)
                if U.espEnabled and isAliveEpoch() then
                    createESP(plr)
                end
            end))
        end
    end

    ClientCtx.UniversalESP = {
        refresh = refreshAllESP,
        cleanup = cleanupAllESP,
        update  = updateESP,
        create  = createESP,
        objects = espObjects,
    }

    -- ======================================================================
    -- MOVEMENT HACKS
    -- ======================================================================
    local flyActive = false
    local flyBody   = nil
    local flyGyro   = nil

    local function getHumanoid()
        local char = LocalPlayer.Character
        return char and char:FindFirstChildOfClass("Humanoid")
    end

    local function applySpeed()
        local hum = getHumanoid()
        if hum and U.speedEnabled then
            hum.WalkSpeed = U.speedValue
        end
    end

    local function resetSpeed()
        local hum = getHumanoid()
        if hum then
            hum.WalkSpeed = 16
        end
    end

    local function applyJump()
        local hum = getHumanoid()
        if hum and U.jumpEnabled then
            hum.JumpPower = U.jumpValue
            hum.UseJumpPower = true
        end
    end

    local function resetJump()
        local hum = getHumanoid()
        if hum then
            hum.JumpPower = 50
        end
    end

    local function startFly()
        if flyActive then return end
        local char = LocalPlayer.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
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

    local function updateFly()
        if not flyActive or not flyBody or not flyGyro then return end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local dir = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end

        if dir.Magnitude > 0.01 then
            flyBody.Velocity = dir.Unit * U.flySpeed
        else
            flyBody.Velocity = Vector3.zero
        end
        flyGyro.CFrame = cam.CFrame
    end

    regConn(RunService.RenderStepped:Connect(function()
        if not isAliveEpoch() then return end
        if U.flyEnabled and flyActive then
            updateFly()
        end
    end))

    -- Noclip
    regConn(RunService.Stepped:Connect(function()
        if not isAliveEpoch() then return end
        if not U.noclipEnabled then return end
        local char = LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end))

    -- Infinite Jump
    regConn(UserInputService.JumpRequest:Connect(function()
        if not isAliveEpoch() then return end
        if not U.infJumpEnabled then return end
        local hum = getHumanoid()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end))

    -- Speed/Jump reapply on respawn
    regConn(LocalPlayer.CharacterAdded:Connect(function(char)
        task.wait(0.3)
        if not isAliveEpoch() then return end
        if U.speedEnabled then applySpeed() end
        if U.jumpEnabled then applyJump() end
        if U.flyEnabled then startFly() end
    end))

    -- Fullbright
    local origAmbient = Lighting.Ambient
    local origOutdoor = Lighting.OutdoorAmbient
    local origBrightness = Lighting.Brightness
    local origClock = Lighting.ClockTime

    local function applyFullbright()
        if U.fullbrightEnabled then
            Lighting.Ambient = Color3.fromRGB(255, 255, 255)
            Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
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

    -- ======================================================================
    -- EXPORTS
    -- ======================================================================
    ClientCtx.UniversalMovement = {
        applySpeed     = applySpeed,
        resetSpeed     = resetSpeed,
        applyJump      = applyJump,
        resetJump      = resetJump,
        startFly       = startFly,
        stopFly        = stopFly,
        applyFullbright = applyFullbright,
        resetFullbright = resetFullbright,
    }

    -- Cleanup registration
    table.insert(ClientCtx.Cleanups, function()
        cleanupAllESP()
        stopFly()
        resetSpeed()
        resetJump()
        resetFullbright()
    end)

end)() end
