-- ============================================================================
-- TITANUS — 13 DEATH BALL (deflection PvP by Small World Games)
-- ============================================================================
-- Auto Parry, Ball ESP, Auto Dodge, Speed Boost

do (function()
    if not TitanusGame or not TitanusGame:IsGame("deathball") then return end
    if not ClientCtx or ClientCtx.Unloaded then return end

    local Players       = game:GetService("Players")
    local RunService    = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Workspace     = game:GetService("Workspace")
    local LocalPlayer   = Players.LocalPlayer
    local VirtualInputManager = game:GetService("VirtualInputManager")

    local S = ClientCtx.S
    local isAliveEpoch = ClientCtx.isAliveEpoch
    local regConn = ClientCtx.regConn
    local spawnLoop = ClientCtx.spawnLoop

    if not S.deathball then
        S.deathball = {
            autoParryEnabled   = false,
            autoParryDistance   = 15,
            autoParryTiming    = 0.2,
            ballESPEnabled     = false,
            ballESPColor       = Color3.fromRGB(255, 255, 0),
            autoDodgeEnabled   = false,
            autoDodgeDistance   = 20,
        }
    end
    local DB = S.deathball

    -- ======================================================================
    -- BALL FINDER
    -- ======================================================================
    local function findBall()
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") then
                local name = obj.Name:lower()
                if name:find("ball") or name:find("orb") or name:find("projectile") then
                    if obj:FindFirstChildOfClass("BodyVelocity")
                        or obj:FindFirstChildOfClass("BodyForce")
                        or obj:FindFirstChildOfClass("LinearVelocity")
                        or obj:GetAttribute("IsBall")
                        or (obj.Parent and obj.Parent.Name:lower():find("ball")) then
                        return obj
                    end
                end
            end
        end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") and obj.Name:lower():find("ball") then
                return obj
            end
        end
        return nil
    end

    -- ======================================================================
    -- AUTO PARRY
    -- ======================================================================
    local lastParryTick = 0

    local function tryParry()
        local now = tick()
        if now - lastParryTick < 0.3 then return end

        local char = LocalPlayer.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        local ball = findBall()
        if not ball then return end

        local dist = (ball.Position - hrp.Position).Magnitude
        if dist > DB.autoParryDistance then return end

        local ballVel = ball.Velocity
        if ballVel.Magnitude < 1 then return end

        local toPlayer = (hrp.Position - ball.Position).Unit
        local dot = ballVel.Unit:Dot(toPlayer)
        if dot < 0.3 then return end

        local timeToHit = dist / math.max(ballVel.Magnitude, 1)
        if timeToHit > DB.autoParryTiming then return end

        lastParryTick = now

        local parryRemote = nil
        for _, remote in ipairs(ReplicatedStorage:GetDescendants()) do
            if remote:IsA("RemoteEvent") then
                local rName = remote.Name:lower()
                if rName:find("parry") or rName:find("deflect") or rName:find("block") or rName:find("swing") or rName:find("hit") then
                    parryRemote = remote
                    break
                end
            end
        end

        if parryRemote then
            pcall(function() parryRemote:FireServer() end)
        else
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                task.delay(0.05, function()
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
                end)
            end)
        end
    end

    regConn(RunService.Heartbeat:Connect(function()
        if not isAliveEpoch() then return end
        if DB.autoParryEnabled then
            tryParry()
        end
    end))

    -- ======================================================================
    -- BALL ESP
    -- ======================================================================
    local ballHighlight = nil

    spawnLoop("DeathBallESP", 0.2, function()
        if not DB.ballESPEnabled then
            if ballHighlight then
                pcall(game.Destroy, ballHighlight)
                ballHighlight = nil
            end
            return
        end

        local ball = findBall()
        if ball then
            if not ballHighlight or ballHighlight.Parent ~= ball then
                if ballHighlight then pcall(game.Destroy, ballHighlight) end
                local hl = Instance.new("Highlight")
                hl.Name = "TitanusBallESP"
                hl.Adornee = ball
                hl.FillColor = DB.ballESPColor
                hl.OutlineColor = DB.ballESPColor
                hl.FillTransparency = 0.3
                hl.OutlineTransparency = 0
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = ball
                ballHighlight = hl
            end
        else
            if ballHighlight then
                pcall(game.Destroy, ballHighlight)
                ballHighlight = nil
            end
        end
    end)

    -- ======================================================================
    -- AUTO DODGE
    -- ======================================================================
    local lastDodgeTick = 0

    regConn(RunService.Heartbeat:Connect(function()
        if not isAliveEpoch() then return end
        if not DB.autoDodgeEnabled then return end

        local now = tick()
        if now - lastDodgeTick < 0.5 then return end

        local char = LocalPlayer.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end

        local ball = findBall()
        if not ball then return end

        local dist = (ball.Position - hrp.Position).Magnitude
        if dist > DB.autoDodgeDistance then return end

        local ballVel = ball.Velocity
        if ballVel.Magnitude < 5 then return end

        local toPlayer = (hrp.Position - ball.Position).Unit
        local dot = ballVel.Unit:Dot(toPlayer)
        if dot < 0.5 then return end

        lastDodgeTick = now
        local dodge = hrp.CFrame.RightVector * 15
        hrp.CFrame = hrp.CFrame + dodge
    end)  )

    -- ======================================================================
    -- EXPORTS
    -- ======================================================================
    ClientCtx.DeathBall = {
        findBall = findBall,
        state = DB,
    }

    table.insert(ClientCtx.Cleanups, function()
        if ballHighlight then pcall(game.Destroy, ballHighlight) end
    end)

end)() end
