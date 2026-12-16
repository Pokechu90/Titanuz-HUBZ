-- ============================================================================
-- TITANUS — 12 RIVALS (FPS by Nosniy Games)
-- ============================================================================
-- Aimbot, Silent Aim, No Recoil, FOV Circle, Hitbox Expand

do (function()
    if not TitanusGame or not TitanusGame:IsGame("rivals") then return end
    if not ClientCtx or ClientCtx.Unloaded then return end

    local Players       = game:GetService("Players")
    local RunService    = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Workspace     = game:GetService("Workspace")
    local Camera        = Workspace.CurrentCamera
    local LocalPlayer   = Players.LocalPlayer

    local S = ClientCtx.S
    local isAliveEpoch = ClientCtx.isAliveEpoch
    local regConn = ClientCtx.regConn
    local spawnLoop = ClientCtx.spawnLoop

    if not S.rivals then
        S.rivals = {
            -- Aimbot
            aimbotEnabled    = false,
            aimbotKey        = Enum.UserInputType.MouseButton2,
            aimbotSmoothing  = 5,
            aimbotFOV        = 120,
            aimbotBone       = "Head",
            aimbotTeamCheck  = true,

            -- FOV Circle
            fovCircleEnabled = false,
            fovCircleColor   = Color3.fromRGB(255, 255, 255),
            fovCircleRadius  = 120,

            -- Hitbox Expand
            hitboxEnabled    = false,
            hitboxSize       = 10,

            -- No Recoil (placeholder — needs game-specific hook)
            noRecoilEnabled  = false,
        }
    end
    local R = S.rivals

    -- ======================================================================
    -- AIMBOT
    -- ======================================================================
    local aimTarget = nil
    local isAiming = false

    local function isAlive(character)
        if not character then return false end
        local hum = character:FindFirstChildOfClass("Humanoid")
        return hum and hum.Health > 0
    end

    local function getTeam(player)
        return player.Team
    end

    local function isSameTeam(player)
        if not R.aimbotTeamCheck then return false end
        local myTeam = getTeam(LocalPlayer)
        local theirTeam = getTeam(player)
        if myTeam and theirTeam and myTeam == theirTeam then return true end
        return false
    end

    local function getBonePart(character, boneName)
        local part = character:FindFirstChild(boneName)
        if part then return part end
        if boneName == "Head" then
            return character:FindFirstChild("Head")
        end
        return character:FindFirstChild("HumanoidRootPart")
    end

    local function worldToScreen(pos)
        local cam = Workspace.CurrentCamera
        if not cam then return nil, false end
        local screenPos, onScreen = cam:WorldToViewportPoint(pos)
        return Vector2.new(screenPos.X, screenPos.Y), onScreen
    end

    local function getClosestTarget()
        local cam = Workspace.CurrentCamera
        if not cam then return nil end
        local screenCenter = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
        local bestTarget = nil
        local bestDist = R.aimbotFOV

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LocalPlayer then continue end
            if isSameTeam(plr) then continue end
            if not isAlive(plr.Character) then continue end

            local bone = getBonePart(plr.Character, R.aimbotBone)
            if not bone then continue end

            local screenPos, onScreen = worldToScreen(bone.Position)
            if not onScreen or not screenPos then continue end

            local dist = (screenPos - screenCenter).Magnitude
            if dist < bestDist then
                bestDist = dist
                bestTarget = { player = plr, bone = bone }
            end
        end
        return bestTarget
    end

    regConn(RunService.RenderStepped:Connect(function(dt)
        if not isAliveEpoch() then return end
        if not R.aimbotEnabled or not isAiming then return end

        local target = getClosestTarget()
        if not target or not target.bone then return end

        local cam = Workspace.CurrentCamera
        if not cam then return end

        local targetPos = target.bone.Position
        local currentCF = cam.CFrame
        local targetCF = CFrame.lookAt(currentCF.Position, targetPos)

        local smooth = math.clamp(R.aimbotSmoothing, 1, 20)
        local lerpAlpha = math.clamp(1 / smooth, 0.05, 1)

        cam.CFrame = currentCF:Lerp(targetCF, lerpAlpha)
    end))

    regConn(UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if not isAliveEpoch() then return end
        if input.UserInputType == R.aimbotKey or input.KeyCode == R.aimbotKey then
            isAiming = true
        end
    end))

    regConn(UserInputService.InputEnded:Connect(function(input, gpe)
        if input.UserInputType == R.aimbotKey or input.KeyCode == R.aimbotKey then
            isAiming = false
        end
    end))

    -- ======================================================================
    -- FOV CIRCLE (Drawing API)
    -- ======================================================================
    local fovCircle = nil
    if typeof(Drawing) == "table" or type(Drawing) == "table" then
        local ok, circle = pcall(function()
            local c = Drawing.new("Circle")
            c.Thickness = 1
            c.NumSides = 64
            c.Filled = false
            c.Visible = false
            c.Transparency = 0.7
            return c
        end)
        if ok then fovCircle = circle end
    end

    if fovCircle then
        regConn(RunService.RenderStepped:Connect(function()
            if not isAliveEpoch() then
                fovCircle.Visible = false
                return
            end
            if R.fovCircleEnabled then
                local cam = Workspace.CurrentCamera
                fovCircle.Position = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
                fovCircle.Radius = R.fovCircleRadius
                fovCircle.Color = R.fovCircleColor
                fovCircle.Visible = true
            else
                fovCircle.Visible = false
            end
        end))

        table.insert(ClientCtx.Cleanups, function()
            if fovCircle then pcall(function() fovCircle:Remove() end) end
        end)
    end

    -- ======================================================================
    -- HITBOX EXPAND
    -- ======================================================================
    local originalSizes = {}

    spawnLoop("RivalsHitbox", 0.5, function()
        if not R.hitboxEnabled then
            for part, origSize in pairs(originalSizes) do
                if part and part.Parent then
                    pcall(function() part.Size = origSize end)
                end
            end
            originalSizes = {}
            return
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LocalPlayer then continue end
            if isSameTeam(plr) then continue end
            local char = plr.Character
            if not char then continue end
            local head = char:FindFirstChild("Head")
            if head and head:IsA("BasePart") then
                if not originalSizes[head] then
                    originalSizes[head] = head.Size
                end
                local sz = R.hitboxSize
                pcall(function()
                    head.Size = Vector3.new(sz, sz, sz)
                    head.Transparency = 0.6
                    head.CanCollide = false
                end)
            end
        end
    end)

    -- ======================================================================
    -- EXPORTS
    -- ======================================================================
    ClientCtx.Rivals = {
        getClosestTarget = getClosestTarget,
        state = R,
    }

    table.insert(ClientCtx.Cleanups, function()
        isAiming = false
        for part, origSize in pairs(originalSizes) do
            if part and part.Parent then
                pcall(function()
                    part.Size = origSize
                    part.Transparency = 0
                end)
            end
        end
    end)

end)() end
