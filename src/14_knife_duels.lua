-- ============================================================================
-- TITANUS — 14 KNIFE DUELS
-- ============================================================================
-- Kill Aura, Auto Throw, Hitbox Expand, Knife ESP, Spin

do (function()
    if not TitanusGame or not TitanusGame:IsGame("knife_duels") then return end
    if not ClientCtx or ClientCtx.Unloaded then return end

    local Players       = game:GetService("Players")
    local RunService    = game:GetService("RunService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Workspace     = game:GetService("Workspace")
    local LocalPlayer   = Players.LocalPlayer

    local S = ClientCtx.S
    local isAliveEpoch = ClientCtx.isAliveEpoch
    local regConn = ClientCtx.regConn
    local spawnLoop = ClientCtx.spawnLoop

    if not S.knife_duels then
        S.knife_duels = {
            killAuraEnabled   = false,
            killAuraRange     = 15,
            autoThrowEnabled  = false,
            autoThrowRange    = 50,
            hitboxEnabled     = false,
            hitboxSize        = 8,
            knifeESPEnabled   = false,
            knifeESPColor     = Color3.fromRGB(255, 165, 0),
            spinEnabled       = false,
            spinSpeed         = 10,
            autoCollectEnabled = false,
            autoCollectRange  = 100,
        }
    end
    local KD = S.knife_duels

    -- ======================================================================
    -- HELPERS
    -- ======================================================================
    local function isAlive(character)
        if not character then return false end
        local hum = character:FindFirstChildOfClass("Humanoid")
        return hum and hum.Health > 0
    end

    local function getMyHRP()
        local char = LocalPlayer.Character
        return char and char:FindFirstChild("HumanoidRootPart")
    end

    -- ======================================================================
    -- KILL AURA — fires attack remote on nearby enemies
    -- ======================================================================
    local attackRemote = nil

    local function findAttackRemote()
        if attackRemote and attackRemote.Parent then return attackRemote end
        for _, remote in ipairs(ReplicatedStorage:GetDescendants()) do
            if remote:IsA("RemoteEvent") then
                local name = remote.Name:lower()
                if name:find("attack") or name:find("slash") or name:find("stab") or name:find("hit") or name:find("damage") then
                    attackRemote = remote
                    return remote
                end
            end
        end
        return nil
    end

    spawnLoop("KnifeDuelsAura", 0.15, function()
        if not KD.killAuraEnabled then return end
        local hrp = getMyHRP()
        if not hrp then return end

        local remote = findAttackRemote()

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LocalPlayer then continue end
            if not isAlive(plr.Character) then continue end
            local enemyHRP = plr.Character:FindFirstChild("HumanoidRootPart")
            if not enemyHRP then continue end

            local dist = (enemyHRP.Position - hrp.Position).Magnitude
            if dist > KD.killAuraRange then continue end

            if remote then
                pcall(function() remote:FireServer(plr.Character) end)
            end
        end
    end)

    -- ======================================================================
    -- AUTO THROW — fires throw remote at nearest enemy
    -- ======================================================================
    local throwRemote = nil

    local function findThrowRemote()
        if throwRemote and throwRemote.Parent then return throwRemote end
        for _, remote in ipairs(ReplicatedStorage:GetDescendants()) do
            if remote:IsA("RemoteEvent") then
                local name = remote.Name:lower()
                if name:find("throw") or name:find("launch") or name:find("toss") then
                    throwRemote = remote
                    return remote
                end
            end
        end
        return nil
    end

    spawnLoop("KnifeDuelsThrow", 0.5, function()
        if not KD.autoThrowEnabled then return end
        local hrp = getMyHRP()
        if not hrp then return end

        local bestPlr, bestDist = nil, KD.autoThrowRange
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LocalPlayer then continue end
            if not isAlive(plr.Character) then continue end
            local enemyHRP = plr.Character:FindFirstChild("HumanoidRootPart")
            if not enemyHRP then continue end
            local dist = (enemyHRP.Position - hrp.Position).Magnitude
            if dist < bestDist then
                bestDist = dist
                bestPlr = plr
            end
        end

        if bestPlr then
            local remote = findThrowRemote()
            if remote then
                local target = bestPlr.Character:FindFirstChild("HumanoidRootPart")
                if target then
                    pcall(function() remote:FireServer(target.Position) end)
                end
            end
        end
    end)

    -- ======================================================================
    -- HITBOX EXPAND
    -- ======================================================================
    local originalSizes = {}

    spawnLoop("KnifeDuelsHitbox", 0.5, function()
        if not KD.hitboxEnabled then
            for part, origSize in pairs(originalSizes) do
                if part and part.Parent then
                    pcall(function() part.Size = origSize; part.Transparency = 0 end)
                end
            end
            originalSizes = {}
            return
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LocalPlayer then continue end
            local char = plr.Character
            if not char then continue end
            for _, partName in ipairs({"Head", "UpperTorso", "LowerTorso", "Torso"}) do
                local part = char:FindFirstChild(partName)
                if part and part:IsA("BasePart") then
                    if not originalSizes[part] then
                        originalSizes[part] = part.Size
                    end
                    pcall(function()
                        part.Size = Vector3.new(KD.hitboxSize, KD.hitboxSize, KD.hitboxSize)
                        part.Transparency = 0.6
                        part.CanCollide = false
                    end)
                end
            end
        end
    end)

    -- ======================================================================
    -- KNIFE ESP — highlight dropped knives/collectibles
    -- ======================================================================
    local knifeHighlights = {}

    spawnLoop("KnifeDuelsESP", 0.5, function()
        for obj, hl in pairs(knifeHighlights) do
            if not obj or not obj.Parent then
                pcall(game.Destroy, hl)
                knifeHighlights[obj] = nil
            end
        end

        if not KD.knifeESPEnabled then
            for obj, hl in pairs(knifeHighlights) do
                pcall(game.Destroy, hl)
            end
            knifeHighlights = {}
            return
        end

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Tool") or (obj:IsA("BasePart") and obj.Name:lower():find("knife")) then
                if not obj:IsDescendantOf(LocalPlayer.Character or game) then
                    local isPlayerTool = false
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr.Character and obj:IsDescendantOf(plr.Character) then
                            isPlayerTool = true
                            break
                        end
                    end
                    if not isPlayerTool and not knifeHighlights[obj] then
                        local hl = Instance.new("Highlight")
                        hl.Name = "TitanusKnifeESP"
                        hl.FillColor = KD.knifeESPColor
                        hl.OutlineColor = KD.knifeESPColor
                        hl.FillTransparency = 0.5
                        hl.OutlineTransparency = 0
                        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        hl.Parent = obj
                        knifeHighlights[obj] = hl
                    end
                end
            end
        end
    end)

    -- ======================================================================
    -- SPIN
    -- ======================================================================
    regConn(RunService.RenderStepped:Connect(function(dt)
        if not isAliveEpoch() then return end
        if not KD.spinEnabled then return end
        local char = LocalPlayer.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(KD.spinSpeed * dt * 60), 0)
    end))

    -- ======================================================================
    -- AUTO COLLECT — teleport to nearby dropped knives
    -- ======================================================================
    spawnLoop("KnifeDuelsCollect", 1, function()
        if not KD.autoCollectEnabled then return end
        local hrp = getMyHRP()
        if not hrp then return end

        for _, obj in ipairs(Workspace:GetDescendants()) do
            if not (obj:IsA("Tool") or (obj:IsA("BasePart") and obj.Name:lower():find("knife"))) then continue end
            local isPlayerTool = false
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr.Character and obj:IsDescendantOf(plr.Character) then
                    isPlayerTool = true
                    break
                end
            end
            if isPlayerTool then continue end

            local pos = obj:IsA("BasePart") and obj.Position or (obj:FindFirstChild("Handle") and obj.Handle.Position)
            if not pos then continue end

            local dist = (pos - hrp.Position).Magnitude
            if dist < KD.autoCollectRange then
                pcall(function()
                    obj.Parent = LocalPlayer.Character or obj.Parent
                end)
            end
        end
    end)

    -- ======================================================================
    -- EXPORTS
    -- ======================================================================
    ClientCtx.KnifeDuels = {
        state = KD,
    }

    table.insert(ClientCtx.Cleanups, function()
        for part, origSize in pairs(originalSizes) do
            if part and part.Parent then
                pcall(function() part.Size = origSize; part.Transparency = 0 end)
            end
        end
        for obj, hl in pairs(knifeHighlights) do
            pcall(game.Destroy, hl)
        end
    end)

end)() end
