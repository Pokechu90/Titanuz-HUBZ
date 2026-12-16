-- ============================================================================
-- TITANUS — 06 TASK RUNNER, BOARDS & GATHERING
-- ============================================================================
do (function()
    if TitanusGame and not TitanusGame:IsGame("eldforge") then return end
    local S                  = ClientCtx.S
    local ELD                = ClientCtx.ELD
    local isAliveEpoch       = ClientCtx.isAliveEpoch
    local regConn            = ClientCtx.regConn
    local spawnLoop          = ClientCtx.spawnLoop
    local getChar            = ClientCtx.getChar
    local getHRP             = ClientCtx.getHRP
    local getModelPos        = ClientCtx.getModelPos
    local isMobAlive         = ClientCtx.isMobAlive
    local getMobDisplayName  = ClientCtx.getMobDisplayName
    local matchesMobType     = ClientCtx.matchesMobType
    local getAllMobs          = ClientCtx.getAllMobs
    local isLocalAlive       = ClientCtx.isLocalAlive
    local getAddonRemote     = ClientCtx.getAddonRemote
    local getPlayerDataFolder= ClientCtx.getPlayerDataFolder
    local getStatVal         = ClientCtx.getStatVal
    local findGroundY        = ClientCtx.findGroundY
    local getBossWorldPos    = ClientCtx.getBossWorldPos
    local isInMossrootGrottoPos = ClientCtx.isInMossrootGrottoPos
    local moveToCFrame       = ClientCtx.moveToCFrame
    local triggerPrompt      = ClientCtx.triggerPrompt
    local isHoneypotNode     = ClientCtx.isHoneypotNode
    local notify             = ClientCtx.notify

    ClientCtx.QuestsState = {
        guildRank       = "?",
        guildDone       = 0,
        guildTotal      = 0,
        activeHuntText  = "None",
        bountyText      = "None",
        tutorialStep    = "?",
        registered      = false,
        storyQuestName  = "Idle",
        storyObjText    = "None",
        storyDoneCount  = 0,
        storyTotalCount = 27,
        chestsLooted    = 0,
        nodesGathered   = 0,
        honeypotsSkipped = 0,
        gatherStatus    = "Idle",
        toolUpgradeStatus = "Idle",
        kaitunPhase     = "Idle",
        kaitunStatus    = "Off",
    }
    local QS = ClientCtx.QuestsState
    local honeypotBlacklist = setmetatable({}, { __mode = "k" })

    local function checkAndBlacklistHoneypot(inst, pp)
        if not inst then return false, nil end
        local cached = honeypotBlacklist[inst]
        if cached then return true, cached end
        if type(isHoneypotNode) ~= "function" then return false, nil end
        local isHp, reason = isHoneypotNode(inst, pp)
        if isHp then
            local why = tostring(reason or "honeypot")
            honeypotBlacklist[inst] = why
            QS.honeypotsSkipped = (tonumber(QS.honeypotsSkipped) or 0) + 1
            local log = ClientCtx.HoneypotLog
            if type(log) == "table" and #log < 50 then
                local p = getModelPos(inst)
                table.insert(log, {
                    name = tostring(inst.Name),
                    reason = why,
                    pos = p and { math.floor(p.X + 0.5), math.floor(p.Y + 0.5), math.floor(p.Z + 0.5) } or nil,
                    at = os.clock(),
                })
            end
            return true, why
        end
        return false, nil
    end
    local function isGuardPaused()
        local c = ClientCtx.Combat
        return c ~= nil and (c.playerGuardPaused == true or c.acAlertPaused == true or (c.movement and c.movement.blocked == true))
    end

    -- Known item drop / resource / craft sources for HaveItem quest objectives
    local ITEM_SOURCE_MAP = {
        slime_gel         = { kind = "Mob",  target = "Slime" },
        raccoon_tail      = { kind = "Mob",  target = "Raccoon" },
        wolf_fang         = { kind = "Mob",  target = "Wolf" },
        goblin_ear        = { kind = "Mob",  target = "Goblin Warrior" },
        boar_hide         = { kind = "Mob",  target = "Boar" },
        bear_pelt         = { kind = "Mob",  target = "Bear" },
        mosquito_needle   = { kind = "Mob",  target = "Mosquito" },
        mantis_blade      = { kind = "Mob",  target = "Mantis" },
        elite_silk        = { kind = "Mob",  target = "Elite Spider" },
        pine_log          = { kind = "Tree", target = "pine" },
        herb_moss         = { kind = "Herb", target = "Herb_moss" },
        herb_vitalcap     = { kind = "Herb", target = "Herb_vitalcap" },
        herb_pineroot     = { kind = "Herb", target = "Herb_pineroot" },
        herb_glowcap      = { kind = "Herb", target = "Herb_glowcap" },
        herb_cotton       = { kind = "Herb", target = "Herb_cotton" },
        herb_emberthorn   = { kind = "Herb", target = "Herb_emberthorn" },
        herb_honeycomb    = { kind = "Herb", target = "Herb_honeycomb" },
        potion_heal_minor = { kind = "Brew", target = "potion_heal_minor" },
        potion_antidote   = { kind = "Brew", target = "potion_antidote" },
        potion_stamina    = { kind = "Brew", target = "potion_stamina" },
        potion_heal       = { kind = "Brew", target = "potion_heal" },
    }

    -- Zone / NPC coordinate fallback table if NPC isn't streamed yet
    local NPC_ZONE_FALLBACK = {
        ["Bram the Guildmaster"]    = Vector3.new(1656.5, -35.9, 374.6),
        ["Old Corvin"]              = Vector3.new(1790.5, -78.3, 217.1),
        ["Fern Mossgrove"]          = Vector3.new(1810.4, -72.6, 114.0),
        ["Captain Halvard"]         = Vector3.new(1670.1, -36.1, 319.9),
        ["Tobin the Stable Master"] = Vector3.new(2147.5, -80.3, 77.9),
        ["Nils Netmender"]          = Vector3.new(1938.2, -75.7, 41.8),
        ["Greta Ashford"]           = Vector3.new(1696.7, -18.8, 343.5),
        ["Joren Thorne"]            = Vector3.new(1695.1, -18.0, 404.4),
        ["Farmer Hollis"]           = Vector3.new(1997.0, -80.5, 156.0),
        ["Dorn Stonebeard"]         = Vector3.new(1769.7, -78.1, 189.9),
        ["Bjorn Timberfell"]        = Vector3.new(1721.5, -76.9, 95.4),
        ["Scout Wren"]              = Vector3.new(1313.3, -85.6, -358.0),
        ["Hunter Kael"]             = Vector3.new(1316.9, 37.0, 567.4),
        ["Rook the Trapper"]        = Vector3.new(1310.9, 36.3, 555.7),
        ["Hayato the Ronin"]        = Vector3.new(1377.0, -12.0, 330.0),
        ["Foreman Gritt"]           = Vector3.new(33.0, 55.5, 1562.0),
        ["Corran Vale"]             = Vector3.new(-1463.3, 744.9, -208.5),
        ["Mother Hesper"]           = Vector3.new(-822.3, 90.7, 104.0),
        ["Gravekeeper Mott"]        = Vector3.new(-1158.0, 78.2, -1676.0),
    }

    local MOB_ZONE_FALLBACK = {
        slime           = "Hearthvale",
        raccoon         = "Hearthvale",
        calf            = "Hearthvale",
        ["big gloop"]   = "Hearthvale",
        deer            = "Hearthvale",
        goblin          = "GoblinWarrens",
        boar            = "Fangwood",
        wolf            = "Fangwood",
        bear            = "Fangwood",
        tiger           = "Fangwood",
        buffalo         = "Fangwood",
        mossback        = "Fangwood",
        ["mutant bear"] = "Fangwood",
        greyhowl        = "Fangwood",
        werebear        = "Fangwood",
        bandit          = "Fangwood",
        ["bandit duelist"] = "Fangwood",
        scorpion        = "Viperstone",
        centipede       = "Viperstone",
        dragon          = "Viperstone",
        mosquito        = "Gloomfen",
        mantis          = "Gloomfen",
        lizard          = "Gloomfen",
        toad            = "Gloomfen",
        ape             = "Gloomfen",
        ["king kong"]   = "Gloomfen",
        ["marsh croc"]  = "Gloomfen",
        bloodmother     = "Gloomfen",
        golem           = "Gloomfen",
        snake           = "HydraLair",
        hydra           = "HydraLair",
        spider          = "Bonegrave",
        skeleton        = "Bonegrave",
    }

    -- Cache RojoShared.SideQuestData & ProfessionData cleanly
    local _sqData, _profData = nil, nil
    local function getSideQuestData()
        if _sqData ~= nil then return _sqData end
        local rs = ReplicatedStorage:FindFirstChild("RojoShared")
        local m = rs and rs:FindFirstChild("SideQuestData")
        if m then
            local ok, tbl = pcall(require, m)
            _sqData = (ok and type(tbl) == "table") and tbl or false
        else
            _sqData = false
        end
        return _sqData
    end

    local function getProfessionData()
        if _profData ~= nil then return _profData end
        local rs = ReplicatedStorage:FindFirstChild("RojoShared")
        local m = rs and rs:FindFirstChild("ProfessionData")
        if m then
            local ok, tbl = pcall(require, m)
            _profData = (ok and type(tbl) == "table") and tbl or false
        else
            _profData = false
        end
        return _profData
    end

    function ClientCtx.getStoryQuestOptions()
        local out = {}
        local sqd = getSideQuestData()
        if type(sqd) == "table" and type(sqd.Order) == "table" and type(sqd.Quests) == "table" then
            QS.storyTotalCount = #sqd.Order
            for i, qid in ipairs(sqd.Order) do
                local q = sqd.Quests[qid]
                if q then
                    table.insert(out, ("%02d. [Lv.%d] %s (%s)"):format(i, tonumber(q.MinLevel) or 1, tostring(q.Name or qid), tostring(qid)))
                end
            end
        end
        return out
    end

    -- SideQuests.OnClientEvent marker + active-step cache
    local activeNpcMarkers = {}
    local activeQuestStepMap = {}
    local markersVersion = 0
    local lastMarkersPoll = 0
    do
        local sqEv = getAddonRemote("SideQuests")
        if sqEv and sqEv:IsA("RemoteEvent") then
            regConn(sqEv.OnClientEvent:Connect(function(kind, payload, stepMap)
                if not isAliveEpoch() then return end
                if kind == "Markers" and type(payload) == "table" then
                    activeNpcMarkers = payload
                    if type(stepMap) == "table" then
                        activeQuestStepMap = stepMap
                    end
                    markersVersion = markersVersion + 1
                elseif kind == "QuestDone" then
                    QS.storyObjText = "Quest Completed!"
                    lastMarkersPoll = 0
                end
            end))
        end
    end

    local function refreshSideQuestMarkers(forceWait)
        local sqFn = getAddonRemote("SideQuestsFn")
        if not sqFn or not sqFn:IsA("RemoteFunction") then return false end
        local prevVer = markersVersion
        lastMarkersPoll = os.clock()
        local ok = pcall(function() return sqFn:InvokeServer("Markers") end)
        if not ok then return false end
        if forceWait then
            local t0 = os.clock()
            while isAliveEpoch() and markersVersion == prevVer and (os.clock() - t0) < 0.65 do
                task.wait(0.05)
            end
        end
        return true
    end

    local function findPromptIn(inst, preferredName)
        if not inst then return nil end
        if inst:IsA("ProximityPrompt") then return inst end
        if preferredName then
            local exact = inst:FindFirstChild(preferredName, true)
            if exact and exact:IsA("ProximityPrompt") then return exact end
        end
        return inst:FindFirstChildWhichIsA("ProximityPrompt", true)
    end

    local function dismissSideQuestModal()
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local sqGui = pg and pg:FindFirstChild("SideQuests")
        if sqGui then
            for _, ch in ipairs(sqGui:GetChildren()) do
                if ch:IsA("Frame") and ch.Visible and ch.Name ~= "GloopStir" then
                    ch.Visible = false
                end
            end
        end
    end

    local function getLiveNpc(npcName)
        local inter = Workspace:FindFirstChild("Interactive")
        local npcs = inter and inter:FindFirstChild("NPCs")
        local npc = npcs and npcs:FindFirstChild(npcName)
        if npc then
            local ok, pv = pcall(function() return npc:GetPivot() end)
            if ok and pv then return npc, pv end
        end
        return nil, nil
    end

    local function computeGroundedNpcApproach(pv)
        local npcPos = pv.Position
        local frontPos = (pv * CFrame.new(0, 0, -4.0)).Position
        local gy = findGroundY(frontPos.X, frontPos.Z, npcPos.Y + 8)
        if math.abs(gy - npcPos.Y) > 10 then
            gy = npcPos.Y + 0.5
        end
        local standPos = Vector3.new(frontPos.X, gy, frontPos.Z)
        local lookPos = Vector3.new(npcPos.X, gy, npcPos.Z)
        if (lookPos - standPos).Magnitude < 0.2 then
            return CFrame.new(standPos)
        end
        return CFrame.lookAt(standPos, lookPos)
    end

    -- Move reliably within SideQuest / Dialogue interaction range
    local function travelToNPC(npcName, maxDist)
        if type(ClientCtx.clearCombatHold) == "function" then
            ClientCtx.clearCombatHold()
        end
        local limit = tonumber(maxDist) or 12.0
        local npc, pv = getLiveNpc(npcName)
        local targetPos = pv and pv.Position or NPC_ZONE_FALLBACK[npcName]
        if not targetPos then return false, nil end

        local approachCF = pv and computeGroundedNpcApproach(pv) or CFrame.new(targetPos.X, findGroundY(targetPos.X, targetPos.Z, targetPos.Y + 12), targetPos.Z)
        moveToCFrame(approachCF, false)
        task.wait(0.15)

        -- Re-check after streaming in; finish close approach if still outside server Talk radius
        npc, pv = getLiveNpc(npcName)
        local hrp = getHRP()
        if pv and hrp and (hrp.Position - pv.Position).Magnitude > math.min(limit - 1.0, 10.0) then
            moveToCFrame(computeGroundedNpcApproach(pv), false)
            task.wait(0.12)
            hrp = getHRP()
        end
        local finalRef = pv and pv.Position or targetPos
        local arrived = hrp ~= nil and (hrp.Position - finalRef).Magnitude <= limit
        return arrived, npc
    end

    -- ========================================================================
    -- AUTO GUILD BOARD & BOSS BOUNTY
    -- ========================================================================
    local lastGuildPoll = 0
    local lastBountyPoll = 0

    local function formatHuntOption(h)
        local id = tostring(h.Id or "")
        local mob = tostring(h.Mob or h.Target or id)
        local lv = tonumber(h.Level)
        local tag = h.Boss and ("Boss Lv." .. tostring(lv or "?")) or ("Lv." .. tostring(lv or "?"))
        return ("%s · %s (%s)"):format(id, mob, tag)
    end

    local function buildHuntOptionsFromList(hunts)
        local opts = { "Auto (Easiest)", "Highest XP (Non-Boss)" }
        local seen = { ["Auto (Easiest)"] = true, ["Highest XP (Non-Boss)"] = true }
        for _, h in ipairs(type(hunts) == "table" and hunts or {}) do
            if type(h) == "table" and h.Id and h.Status ~= "locked" and h.Status ~= "soon" and h.Available ~= false then
                local label = formatHuntOption(h)
                if not seen[label] then
                    seen[label] = true
                    table.insert(opts, label)
                end
            end
        end
        return opts
    end

    function ClientCtx.getGuildHuntOptions()
        local gbFn = getAddonRemote("GuildBoardFn")
        if gbFn and gbFn:IsA("RemoteFunction") then
            local ok, st = pcall(function() return gbFn:InvokeServer("State") end)
            if ok and type(st) == "table" and type(st.Hunts) == "table" then
                return buildHuntOptionsFromList(st.Hunts)
            end
        end
        local rs = ReplicatedStorage:FindFirstChild("RojoShared")
        local gbdMod = rs and rs:FindFirstChild("GuildBoardData")
        if gbdMod then
            local ok, gbd = pcall(require, gbdMod)
            if ok and type(gbd) == "table" and type(gbd.Hunts) == "table" then
                local rank = tostring(LocalPlayer:GetAttribute("GuildRank") or "F")
                return buildHuntOptionsFromList(gbd.Hunts[rank] or {})
            end
        end
        return { "Auto (Easiest)" }
    end

    local FREE_GUILD_ALLOWED_RANKS = { F = true, E = true }
    local function isFreeGuildBlocked(rankStr, mobName, huntId)
        if not ClientCtx.IsFreeEdition then return false, nil, nil end
        local r = tostring(rankStr or ""):upper():gsub("^%s+", ""):gsub("%s+$", "")
        if r ~= "" and r ~= "?" and not FREE_GUILD_ALLOWED_RANKS[r] then
            return true, r, mobName
        end
        local hid = tostring(huntId or ""):upper()
        local hPrefix = hid:match("^([A-Z])_")
        if hPrefix and not FREE_GUILD_ALLOWED_RANKS[hPrefix] then
            return true, hPrefix, mobName
        end
        local ml = tostring(mobName or ""):lower()
        if ml:find("scorpion", 1, true) or ml:find("centipede", 1, true) or ml:find("greyhowl", 1, true) then
            return true, (r ~= "" and r ~= "?") and r or "D", mobName
        end
        return false, nil, nil
    end

    local function disableFreeGuildHuntLimit(rankLabel, mobHint)
        S.quests.autoGuildBoard = false
        if ClientCtx.Combat then
            ClientCtx.Combat.activeHuntMob = nil
        end
        QS.activeHuntText = "Free Limit (Rank D+ · Premium)"
        if S.farm and S.farm.enabled and S.farm.mode == "Guild Hunt / Bounty" then
            S.farm.enabled = false
            local tf = ClientCtx.Toggles and ClientCtx.Toggles.FarmEnabled
            if tf and tf.Value and type(tf.SetValue) == "function" then
                pcall(function() tf:SetValue(false) end)
            end
        end
        local tg = ClientCtx.Toggles and ClientCtx.Toggles.AutoGuildBoard
        if tg and tg.Value and type(tg.SetValue) == "function" then
            pcall(function() tg:SetValue(false) end)
        end
        if type(ClientCtx.cancelMove) == "function" then pcall(ClientCtx.cancelMove) end
        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
        local rk = tostring(rankLabel or "D")
        local suffix = (type(mobHint) == "string" and mobHint ~= "") and (" (" .. mobHint .. ")") or " (Scorpion / Viperstone)"
        notify("Guild Hunt · Free Limit", ("Auto Guild Hunt versi Free dibatasi sampai Promosi ke-2 (Rank E -> D). Rank %s%s khusus Premium — fitur otomatis dimatikan."):format(rk, suffix), 7)
    end

    function ClientCtx.checkFreeGuildHuntLimit()
        if not ClientCtx.IsFreeEdition then return false end
        local curRank = tostring(LocalPlayer:GetAttribute("GuildRank") or QS.guildRank or "")
        local blocked, rk, mobHint = isFreeGuildBlocked(curRank, ClientCtx.Combat and ClientCtx.Combat.activeHuntMob, nil)
        if blocked then
            disableFreeGuildHuntLimit(rk, mobHint)
            return true
        end
        return false
    end

    local lastHuntOptsSig = ""
    local function pollGuildBoard(forceAccept)
        local gbFn = getAddonRemote("GuildBoardFn")
        if not gbFn or not gbFn:IsA("RemoteFunction") then return nil end

        local ok, st = pcall(function() return gbFn:InvokeServer("State") end)
        if not ok or type(st) ~= "table" then return nil end

        QS.guildRank  = tostring(st.Rank or "?")
        QS.guildDone  = tonumber(st.Done) or 0
        QS.guildTotal = tonumber(st.Total) or 0

        if ClientCtx.IsFreeEdition then
            local blockedRank, rk = isFreeGuildBlocked(st.Rank or LocalPlayer:GetAttribute("GuildRank"), nil, nil)
            if blockedRank then
                disableFreeGuildHuntLimit(rk, "Scorpion / Viperstone")
                return nil, st
            end
        end

        local hunts = type(st.Hunts) == "table" and st.Hunts or {}
        if type(ClientCtx.onGuildHuntOptions) == "function" then
            local opts = buildHuntOptionsFromList(hunts)
            local sig = table.concat(opts, "|")
            if sig ~= lastHuntOptsSig then
                lastHuntOptsSig = sig
                pcall(ClientCtx.onGuildHuntOptions, opts)
            end
        end

        if type(st.Promo) == "table" and S.quests.autoAcceptPromo then
            local pmRaw = tostring(st.Promo.Mob or "")
            local blockedPromo, rkP = isFreeGuildBlocked(st.Rank, pmRaw, nil)
            if blockedPromo then
                disableFreeGuildHuntLimit(rkP, pmRaw)
                return nil, st
            end
            if st.Promo.Status == "active" then
                ClientCtx.Combat.activeHuntMob = pmRaw
                QS.activeHuntText = "PROMO: " .. pmRaw
                return pmRaw, st
            elseif st.Promo.Status == "ready" then
                local okP, resP = pcall(function() return gbFn:InvokeServer("AcceptPromo") end)
                if okP and resP then
                    notify("Guild Board", "Accepted Promotion Trial: " .. pmRaw, 4)
                    ClientCtx.Combat.activeHuntMob = pmRaw
                    QS.activeHuntText = "PROMO: " .. pmRaw
                    return pmRaw, st
                end
            end
        end

        for _, h in ipairs(hunts) do
            if type(h) == "table" and h.Status == "active" then
                local hm = tostring(h.Mob or h.Target or "")
                local blockedAct, rkA = isFreeGuildBlocked(st.Rank, hm, h.Id)
                if blockedAct then
                    disableFreeGuildHuntLimit(rkA, hm)
                    return nil, st
                end
                ClientCtx.Combat.activeHuntMob = hm
                QS.activeHuntText = ("%s (%d/%d)"):format(hm, tonumber(h.Progress) or 0, tonumber(h.Count) or 1)
                return hm, st
            end
        end

        ClientCtx.Combat.activeHuntMob = nil
        QS.activeHuntText = "Idle"

        local eligible = {}
        for _, h in ipairs(hunts) do
            if type(h) == "table"
                and h.Available ~= false
                and (h.Status == "open" or h.Status == "available" or h.Status == "ready" or h.Status == nil)
                and h.Status ~= "done" and h.Status ~= "locked" and h.Status ~= "soon" then
                table.insert(eligible, h)
            end
        end

        local bestHunt = nil
        local wanted = tostring(S.quests.preferHuntTarget or "Auto (Easiest)")
        if wanted == "Highest XP (Non-Boss)" then
            local bestXpScore = -math.huge
            for _, h in ipairs(eligible) do
                if not h.Boss then
                    local rawXp = tonumber(h.Exp or h.XP or h.RewardExp or h.RewardXP)
                    local lvVal = tonumber(h.Level) or 1
                    local cnt = math.max(tonumber(h.Count) or 1, 1)
                    local xpScore = rawXp and (rawXp / cnt) or (lvVal * 1000 - cnt * 5)
                    if xpScore > bestXpScore then
                        bestXpScore = xpScore
                        bestHunt = h
                    end
                end
            end
        elseif wanted ~= "" and wanted ~= "Auto (Easiest)" then
            local wantedId = wanted:match("^(.-)%s*·") or wanted
            for _, h in ipairs(eligible) do
                if tostring(h.Id or "") == wantedId or tostring(h.Mob or "") == wanted or tostring(h.Mob or "") == wantedId then
                    bestHunt = h
                    break
                end
            end
        end

        if not bestHunt then
            local pref = S.quests.preferHuntType
            local bestScore = math.huge
            for _, h in ipairs(eligible) do
                local allow = true
                if pref == "Non-Boss Only" and h.Boss then allow = false end
                if pref == "Boss Only" and not h.Boss then allow = false end
                if allow then
                    local score = (h.Boss and 10000 or 0) + (tonumber(h.Level) or 99) * 100 + (tonumber(h.Count) or 10)
                    if score < bestScore then
                        bestScore = score
                        bestHunt = h
                    end
                end
            end
        end

        if bestHunt and bestHunt.Id then
            local blockedBest, rkB = isFreeGuildBlocked(st.Rank, bestHunt.Mob or bestHunt.Id, bestHunt.Id)
            if blockedBest then
                disableFreeGuildHuntLimit(rkB, tostring(bestHunt.Mob or bestHunt.Id))
                return nil, st
            end
            local okA = pcall(function() return gbFn:InvokeServer("Accept", bestHunt.Id) end)
            if okA then
                local hm = tostring(bestHunt.Mob or bestHunt.Id)
                ClientCtx.Combat.activeHuntMob = hm
                QS.activeHuntText = "Accepted: " .. hm
                notify("Guild Board", "Accepted Hunt: " .. hm, 3)
                return hm, st
            end
        end
        return nil, st
    end

    local function pollBossBounty()
        local bbFn = getAddonRemote("BossBountyFn")
        if not bbFn or not bbFn:IsA("RemoteFunction") then return end

        local ok, st = pcall(function() return bbFn:InvokeServer("State") end)
        if not ok or type(st) ~= "table" then return end

        if st.state == "claim" then
            pcall(function() return bbFn:InvokeServer("Claim") end)
            notify("Boss Bounty", "Claimed Boss Bounty reward!", 4)
            ClientCtx.Combat.activeBountyMob = nil
            QS.bountyText = "Claimed"
        elseif st.state == "offer" then
            local okA, res = pcall(function() return bbFn:InvokeServer("Accept") end)
            if okA and type(res) == "table" then
                local mob = tostring(res.mob or res.boss or st.mob or "")
                ClientCtx.Combat.activeBountyMob = (mob ~= "") and mob or nil
                QS.bountyText = "Accepted: " .. (mob ~= "" and mob or "Bounty")
                notify("Boss Bounty", "Accepted Boss Bounty: " .. tostring(mob), 3.5)
            end
        elseif st.state == "hunt" or st.state == "active" then
            local mob = tostring(st.boss or st.mob or "")
            local disp = tostring(st.bossName or mob)
            ClientCtx.Combat.activeBountyMob = (mob ~= "") and mob or nil
            QS.bountyText = (disp ~= "") and ("Hunt: " .. disp) or "Hunting"
        elseif st.state == "wait" then
            ClientCtx.Combat.activeBountyMob = nil
            local leftSec = math.max(0, math.floor(tonumber(st.left) or 0))
            QS.bountyText = leftSec > 0
                and ("Cooldown (%02d:%02d:%02d)"):format(math.floor(leftSec / 3600), math.floor((leftSec % 3600) / 60), leftSec % 60)
                or "Cooldown"
        else
            ClientCtx.Combat.activeBountyMob = nil
            QS.bountyText = tostring(st.state or "Cooldown")
        end
    end

    -- ========================================================================
    -- AUTO STORY & SIDE QUEST ENGINE HELPERS (REWORKED)
    -- ========================================================================
    local npcSkipUntil = {}
    local nodeSkipUntil = {}

    local function getCompletedSideQuestSet()
        local done = {}
        local count = 0
        local pd = getPlayerDataFolder()
        local ap = pd and pd:FindFirstChild("AddonProgress")
        local side = ap and ap:FindFirstChild("Side")
        local doneFolder = side and side:FindFirstChild("Done")
        if doneFolder then
            for _, v in ipairs(doneFolder:GetChildren()) do
                done[v.Name] = true
                count = count + 1
            end
        end
        QS.storyDoneCount = count
        return done
    end

    local function parseSideQuestIdFromTypeId(typeId, folderName)
        local raw = tostring(typeId or folderName or "")
        local qid = raw:match("^Side_([^_]+)_%d+")
        if qid then return qid end
        local qid2 = raw:match("^Side_([^_]+)")
        return qid2
    end

    local function getActiveQuestState()
        local activeIds = {}
        local objs = {}
        for qid, stepNum in pairs(activeQuestStepMap) do
            if stepNum then activeIds[qid] = true end
        end

        local pd = getPlayerDataFolder()
        local qf = pd and pd:FindFirstChild("Quests")
        if not qf then return activeIds, objs end

        local sqd = getSideQuestData()
        for _, qFolder in ipairs(qf:GetChildren()) do
            local isComp = qFolder:FindFirstChild("IsCompleted")
            local statusVal = qFolder:FindFirstChild("Status")
            local ratingVal = qFolder:FindFirstChild("Rating")
            local typeIdVal = qFolder:FindFirstChild("TypeId")
            local nameVal = qFolder:FindFirstChild("Name")
            local reqVal = qFolder:FindFirstChild("RequirementsJSON")

            local isDone = (isComp and isComp:IsA("BoolValue") and isComp.Value == true)
                or (statusVal and statusVal:IsA("StringValue") and statusVal.Value == "Completed")

            local typeId = typeIdVal and typeIdVal:IsA("StringValue") and typeIdVal.Value or qFolder.Name
            local isSide = (ratingVal and ratingVal:IsA("StringValue") and ratingVal.Value == "Side")
                or tostring(typeId):sub(1, 5) == "Side_"

            if not isDone and isSide then
                local qid = parseSideQuestIdFromTypeId(typeId, qFolder.Name)
                if qid then activeIds[qid] = true end

                if reqVal and reqVal:IsA("StringValue") then
                    local ok, reqs = pcall(HttpService.JSONDecode, HttpService, reqVal.Value)
                    if ok and type(reqs) == "table" then
                        local qMeta = (type(sqd) == "table" and sqd.Quests and qid) and sqd.Quests[qid] or nil
                        local pendingNonTalk = 0
                        local parsed = {}
                        for idx, obj in ipairs(reqs) do
                            if type(obj) == "table" then
                                local prog = tonumber(obj.Progress) or 0
                                local goal = math.max(tonumber(obj.Goal) or tonumber(obj.Amount) or 1, 1)
                                local kind = tostring(obj.Type or "KillEnemy")
                                local doneObj = (obj.Completed == true) or (prog >= goal)
                                if not doneObj then
                                    if kind ~= "Talk" then
                                        pendingNonTalk = pendingNonTalk + 1
                                    end
                                    table.insert(parsed, {
                                        questId        = qid,
                                        questFolder    = qFolder.Name,
                                        questName      = tostring((nameVal and nameVal.Value) or (qMeta and qMeta.Name) or qFolder.Name),
                                        zone           = qMeta and qMeta.Zone or nil,
                                        giver          = qMeta and qMeta.Giver or nil,
                                        objIndex       = idx,
                                        kind           = kind,
                                        target         = tostring(obj.Target or ""),
                                        text           = tostring(obj.Text or obj.Target or qFolder.Name),
                                        prog           = prog,
                                        goal           = goal,
                                        take           = obj.Take == true,
                                    })
                                end
                            end
                        end
                        for _, entry in ipairs(parsed) do
                            entry.nonTalkRemaining = pendingNonTalk
                            table.insert(objs, entry)
                        end
                    end
                end
            end
        end
        return activeIds, objs
    end

    local _worldZonesData = nil
    local function getWorldZonesData()
        if _worldZonesData ~= nil then return _worldZonesData end
        local rs = ReplicatedStorage and ReplicatedStorage:FindFirstChild("RojoShared")
        local wz = rs and rs:FindFirstChild("WorldZones")
        if wz then
            local ok, mod = pcall(require, wz)
            _worldZonesData = (ok and type(mod) == "table") and mod or false
        else
            _worldZonesData = false
        end
        return _worldZonesData
    end

    local function normalizeMobKey(s)
        if type(s) ~= "string" then return "" end
        return s:lower():gsub("_%d+$", ""):gsub("[^%w]", "")
    end

    local function pointInPolyXZ(x, z, poly)
        if type(poly) ~= "table" or #poly < 3 then return false end
        local inside = false
        local j = #poly
        for i = 1, #poly do
            local xi, zi = poly[i][1], poly[i][2]
            local xj, zj = poly[j][1], poly[j][2]
            if ((zi > z) ~= (zj > z)) and (x < (xj - xi) * (z - zi) / ((zj - zi) ~= 0 and (zj - zi) or 1e-9) + xi) then
                inside = not inside
            end
            j = i
        end
        return inside
    end

    local function resolveZoneNameForMob(mobTypeName, preferredZone)
        if type(preferredZone) == "string" and preferredZone ~= "" then
            return preferredZone
        end
        local normTarget = normalizeMobKey(mobTypeName)
        if type(ELD.BOSSES) == "table" then
            for _, b in ipairs(ELD.BOSSES) do
                if normalizeMobKey(b.id) == normTarget or normalizeMobKey(b.name) == normTarget then
                    return b.zone
                end
            end
        end
        local wz = getWorldZonesData()
        if type(wz) == "table" and type(wz.Mobs) == "table" then
            for zName, mobList in pairs(wz.Mobs) do
                if type(mobList) == "table" then
                    for _, entry in ipairs(mobList) do
                        local mName = type(entry) == "table" and entry[1] or entry
                        if normalizeMobKey(mName) == normTarget then
                            return zName
                        end
                    end
                end
            end
        end
        local low = tostring(mobTypeName or ""):lower()
        for key, zn in pairs(MOB_ZONE_FALLBACK) do
            if low == key or low:find(key, 1, true) then
                return zn
            end
        end
        return nil
    end

    local function resolveZoneCenterForMob(mobTypeName, preferredZone)
        local normTarget = normalizeMobKey(mobTypeName)
        if type(ELD.BOSSES) == "table" then
            for _, b in ipairs(ELD.BOSSES) do
                if normalizeMobKey(b.id) == normTarget or normalizeMobKey(b.name) == normTarget then
                    local livePos = type(getBossWorldPos) == "function" and getBossWorldPos(b) or nil
                    if livePos then return livePos end
                    if tonumber(b.x) and tonumber(b.z) then
                        local y = tonumber(b.y) or findGroundY(b.x, b.z, 550)
                        return Vector3.new(b.x, y, b.z)
                    end
                    break
                end
            end
        end
        local zoneName = resolveZoneNameForMob(mobTypeName, preferredZone)
        if zoneName and type(ELD.ZONES) == "table" then
            for _, z in ipairs(ELD.ZONES) do
                if z.name == zoneName then
                    return Vector3.new(z.center.X, findGroundY(z.center.X, z.center.Z, 500), z.center.Z)
                end
            end
        end
        return nil
    end

    local function appendUniqueXZPoint(list, x, y, z, minGap)
        local gapSq = (minGap or 120) ^ 2
        for _, p in ipairs(list) do
            local dx, dz = p.X - x, p.Z - z
            if (dx * dx + dz * dz) < gapSq then
                return false
            end
        end
        table.insert(list, Vector3.new(x, y, z))
        return true
    end

    local function buildZonePatrolPoints(zoneName, fallbackCenter)
        local pts = {}
        local wz = getWorldZonesData()
        local zInfo = (type(wz) == "table" and type(wz.Zones) == "table" and zoneName) and wz.Zones[zoneName] or nil
        local poly = zInfo and zInfo.Poly
        if type(poly) == "table" and #poly >= 3 then
            local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
            local sumX, sumZ = 0, 0
            for _, v in ipairs(poly) do
                local vx, vz = v[1], v[2]
                if vx < minX then minX = vx end
                if vx > maxX then maxX = vx end
                if vz < minZ then minZ = vz end
                if vz > maxZ then maxZ = vz end
                sumX = sumX + vx
                sumZ = sumZ + vz
            end
            local cx, cz = sumX / #poly, sumZ / #poly
            local baseY = fallbackCenter and fallbackCenter.Y or 80
            if pointInPolyXZ(cx, cz, poly) then
                appendUniqueXZPoint(pts, cx, baseY, cz, 220)
            elseif fallbackCenter then
                appendUniqueXZPoint(pts, fallbackCenter.X, fallbackCenter.Y, fallbackCenter.Z, 220)
            end
            for _, fx in ipairs({ 0.2, 0.4, 0.6, 0.8 }) do
                for _, fz in ipairs({ 0.2, 0.4, 0.6, 0.8 }) do
                    local px = minX + (maxX - minX) * fx
                    local pz = minZ + (maxZ - minZ) * fz
                    if pointInPolyXZ(px, pz, poly) then
                        appendUniqueXZPoint(pts, px, baseY, pz, 230)
                    end
                end
            end
            if #pts < 4 then
                for _, v in ipairs(poly) do
                    local mx, mz = (cx + v[1]) * 0.5, (cz + v[2]) * 0.5
                    if pointInPolyXZ(mx, mz, poly) then
                        appendUniqueXZPoint(pts, mx, baseY, mz, 200)
                    end
                end
            end
            if #pts > 2 then
                local atan2Fn = math.atan2 or math.atan
                table.sort(pts, function(a, b)
                    return atan2Fn(a.Z - cz, a.X - cx) < atan2Fn(b.Z - cz, b.X - cx)
                end)
            end
            return pts
        end
        if fallbackCenter then
            local cx, cy, cz = fallbackCenter.X, fallbackCenter.Y, fallbackCenter.Z
            local step = 220
            appendUniqueXZPoint(pts, cx, cy, cz, 50)
            appendUniqueXZPoint(pts, cx + step, cy, cz + step, 50)
            appendUniqueXZPoint(pts, cx - step, cy, cz + step, 50)
            appendUniqueXZPoint(pts, cx - step, cy, cz - step, 50)
            appendUniqueXZPoint(pts, cx + step, cy, cz - step, 50)
        end
        return pts
    end

    local mobPatrolState = { key = nil, idx = 0 }
    local function buildPatrolPointsForMob(mobTypeName, fallbackPos, preferredZone)
        local pts, exactYMap = {}, {}
        local normTarget = normalizeMobKey(mobTypeName)
        local function pushPt(x, y, z, minGap, isExactY)
            if appendUniqueXZPoint(pts, x, y, z, minGap) then
                if isExactY then exactYMap[#pts] = true end
                return true
            end
            return false
        end

        if type(ELD.BOSSES) == "table" then
            for _, b in ipairs(ELD.BOSSES) do
                if normalizeMobKey(b.id) == normTarget or normalizeMobKey(b.name) == normTarget then
                    local pos = type(getBossWorldPos) == "function" and getBossWorldPos(b) or nil
                    if pos then
                        pushPt(pos.X, pos.Y, pos.Z, 50, true)
                        return pts, exactYMap
                    end
                    if tonumber(b.x) and tonumber(b.z) then
                        local y = tonumber(b.y) or findGroundY(b.x, b.z, 550)
                        pushPt(b.x, y, b.z, 50, true)
                        return pts, exactYMap
                    end
                    break
                end
            end
        end

        if fallbackPos then
            pushPt(fallbackPos.X, fallbackPos.Y, fallbackPos.Z, 80, true)
        end

        local spawners = Workspace and Workspace:FindFirstChild("Spawners")
        local wildPts = spawners and spawners:FindFirstChild("WildPoints")
        if wildPts and normTarget ~= "" then
            for _, folder in ipairs(wildPts:GetChildren()) do
                for _, pt in ipairs(folder:GetChildren()) do
                    local rawMob = tostring((pt.GetAttribute and pt:GetAttribute("Mob")) or pt.Name or "")
                    if normalizeMobKey(rawMob) == normTarget then
                        local okP, pv = pcall(function() return pt:GetPivot() end)
                        local pos = (okP and pv and pv.Position) or getModelPos(pt)
                        if pos then
                            pushPt(pos.X, pos.Y, pos.Z, 90, true)
                        end
                    end
                end
            end
        end

        local zoneName = resolveZoneNameForMob(mobTypeName, preferredZone)
        local zoneCenter = resolveZoneCenterForMob(mobTypeName, zoneName)
        for _, zp in ipairs(buildZonePatrolPoints(zoneName, zoneCenter)) do
            pushPt(zp.X, zp.Y, zp.Z, 220, false)
        end
        return pts, exactYMap
    end

    local function patrolMissingMob(mobTypeName, fallbackPos, preferredZone, useInstant)
        local pts, exactYMap = buildPatrolPointsForMob(mobTypeName, fallbackPos, preferredZone)
        if #pts == 0 then return false end
        local key = tostring(mobTypeName or ""):lower() .. "|" .. tostring(preferredZone or "")
        if mobPatrolState.key ~= key then
            mobPatrolState.key = key
            mobPatrolState.idx = 0
        end
        mobPatrolState.idx = (mobPatrolState.idx % #pts) + 1
        local dest = pts[mobPatrolState.idx]
        local gy = (exactYMap and exactYMap[mobPatrolState.idx])
            and (dest.Y + 2)
            or findGroundY(dest.X, dest.Z, (dest.Y or 80) + 250)
        local destPos = Vector3.new(dest.X, gy, dest.Z)
        local hrpNow = getHRP()
        if #pts == 1 and hrpNow then
            local sameGrotto = (type(isInMossrootGrottoPos) ~= "function")
                or (isInMossrootGrottoPos(hrpNow.Position) == isInMossrootGrottoPos(destPos))
            if sameGrotto and (hrpNow.Position - destPos).Magnitude <= 16 then
                if ClientCtx.Combat then
                    ClientCtx.Combat.currentTargetName = "Waiting respawn -> " .. tostring(mobTypeName)
                end
                task.wait(0.4)
                return true
            end
        end
        if ClientCtx.Combat then
            ClientCtx.Combat.currentTargetName = ("Patrolling -> %s (%d/%d)"):format(tostring(mobTypeName), mobPatrolState.idx, #pts)
        end
        local lastMobCheck = 0
        local function patrolStillWanted()
            local bountyActive = S.quests and S.quests.autoBossBounty and ClientCtx.Combat and ClientCtx.Combat.activeBountyMob ~= nil
            if not (S.farm.enabled or S.quests.autoStoryQuest or bountyActive) then return false end
            if isGuardPaused() then return false end
            local now = os.clock()
            if (now - lastMobCheck) >= 0.35 then
                lastMobCheck = now
                local curHrp = getHRP()
                local curPos = curHrp and curHrp.Position or nil
                local curInGrotto = (curPos and type(isInMossrootGrottoPos) == "function") and isInMossrootGrottoPos(curPos) or false
                if type(getAllMobs) == "function" and type(matchesMobType) == "function" then
                    for _, m in ipairs(getAllMobs(650)) do
                        local isFriendly = m.GetAttribute and (m:GetAttribute("PetOwner") ~= nil or m:GetAttribute("AddonHPFriendly") == true)
                        if not isFriendly and matchesMobType(m, mobTypeName) then
                            local mp = getModelPos(m)
                            local mobInGrotto = (mp and type(isInMossrootGrottoPos) == "function") and isInMossrootGrottoPos(mp) or false
                            if curInGrotto == mobInGrotto then
                                return false
                            end
                        end
                    end
                end
            end
            return true
        end
        moveToCFrame(CFrame.new(destPos), useInstant == true, patrolStillWanted)
        task.wait(0.25)
        return true
    end
    ClientCtx.patrolMissingMob = patrolMissingMob

    local zonePatrolState = { key = nil, idx = 0 }
    local function patrolZone(zoneName, useInstant)
        local wanted = tostring(zoneName or "")
        if wanted == "" then return false end
        local wantedLow = wanted:lower()
        local fallbackCenter = nil
        for _, z in ipairs(ELD.ZONES or {}) do
            if tostring(z.name or ""):lower() == wantedLow then
                fallbackCenter = z.center
                wanted = z.name
                break
            end
        end
        local pts = buildZonePatrolPoints(wanted, fallbackCenter)
        if #pts == 0 then return false end
        if zonePatrolState.key ~= wantedLow then
            zonePatrolState.key = wantedLow
            zonePatrolState.idx = 0
        end
        zonePatrolState.idx = (zonePatrolState.idx % #pts) + 1
        local dest = pts[zonePatrolState.idx]
        if ClientCtx.Combat then
            ClientCtx.Combat.currentTargetName = ("Patrolling %s (%d/%d)"):format(wanted, zonePatrolState.idx, #pts)
        end
        local gy = findGroundY(dest.X, dest.Z, (dest.Y or 80) + 250)
        local lastMobCheck = 0
        local function zonePatrolStillWanted()
            if not S.farm.enabled or S.farm.mode ~= "Selected Zone" then return false end
            if isGuardPaused() then return false end
            local now = os.clock()
            if (now - lastMobCheck) >= 0.35 then
                lastMobCheck = now
                if type(getAllMobs) == "function" and type(ClientCtx.getMobZoneName) == "function" then
                    for _, m in ipairs(getAllMobs(650)) do
                        if tostring(ClientCtx.getMobZoneName(m) or ""):lower() == wantedLow then
                            return false
                        end
                    end
                end
            end
            return true
        end
        moveToCFrame(CFrame.new(dest.X, gy, dest.Z), useInstant == true, zonePatrolStillWanted)
        task.wait(0.25)
        return true
    end
    ClientCtx.patrolZone = patrolZone

    -- Auto-bind the nearest free village spawn point (Hearthvale vs Elderbough / TreeVillage)
    -- Verified from ReplicatedStorage.RojoShared.SpawnPointsData + HearthInnkeeper/BoughReceptionist dialogues.
    local SPAWN_VILLAGES = {
        { attr = "Hearthvale",  label = "Hearthvale", npcId = "HearthInnkeeper",   npcName = "Barnaby Hearthbrew", pos = Vector3.new(1661, -77, 79) },
        { attr = "TreeVillage", label = "Elderbough", npcId = "BoughReceptionist", npcName = "Tamsin Reedwhistle", pos = Vector3.new(-1497, 740, -192) },
    }
    local lastSpawnTryAt = {}
    local function pickNearestSpawnVillage(targetPos)
        if typeof(targetPos) ~= "Vector3" then return SPAWN_VILLAGES[1] end
        local best, bestD = SPAWN_VILLAGES[1], math.huge
        for _, v in ipairs(SPAWN_VILLAGES) do
            local dx, dz = targetPos.X - v.pos.X, targetPos.Z - v.pos.Z
            local d = math.sqrt(dx * dx + dz * dz)
            if d < bestD then bestD, best = d, v end
        end
        return best
    end
    local function ensureNearestVillageSpawn(targetPos)
        if not S.quests or not S.quests.autoSetSpawn then return false end
        if typeof(targetPos) ~= "Vector3" then return false end
        local desired = pickNearestSpawnVillage(targetPos)
        if not desired then return false end
        local curSpawn = tostring(LocalPlayer:GetAttribute("SpawnPoint") or LocalPlayer:GetAttribute("SpawnLast") or "")
        if curSpawn == desired.attr then return true end
        local now = os.clock()
        if (now - (lastSpawnTryAt[desired.attr] or 0)) < 60 then return false end
        lastSpawnTryAt[desired.attr] = now

        local Events = type(getEvents) == "function" and getEvents() or nil
        local function fireSpawnDialogue()
            if Events and Events.Server and type(Events.Server.Fire) == "function" then
                pcall(function() Events.Server:Fire("DialogueServer", "SelectOption", { NpcId = desired.npcId, OptionIndex = 1 }) end)
                task.wait(0.35)
                pcall(function() Events.Server:Fire("DialogueServer", "SelectOption", { NpcId = desired.npcId, OptionIndex = 1 }) end)
                task.wait(0.35)
            end
        end

        -- Try fast remote dialogue first; if server enforces proximity, travel to the innkeeper.
        fireSpawnDialogue()
        if tostring(LocalPlayer:GetAttribute("SpawnPoint") or LocalPlayer:GetAttribute("SpawnLast") or "") == desired.attr then
            notify("Auto Spawn", "Spawn set to " .. desired.label .. ".", 3)
            return true
        end

        QS.storyObjText = "Setting spawn -> " .. desired.label
        if desired.attr == "TreeVillage" then
            -- Elderbough sits at Y=737 in the Great Tree; never fly 700 studs vertically (triggers airtime snapback).
            -- Instead travel on the ground to the Great Tree roots and use the official Great Vine climb prompt.
            local hrpCheck = getHRP()
            if not hrpCheck or hrpCheck.Position.Y < 650 then
                local function findBottomVinePrompt()
                    local bestPP, bestPos = nil, nil
                    local function scanContainer(root)
                        if not root then return end
                        for _, d in ipairs(root:GetDescendants()) do
                            if d:IsA("ProximityPrompt") and d.Enabled then
                                local act = tostring(d.ActionText or ""):lower()
                                local obj = tostring(d.ObjectText or ""):lower()
                                if act:find("climb") and not act:find("down") and (obj:find("vine") or root.Name == "VineClimbPrompts") then
                                    local par = d.Parent
                                    local pos = par and (par:IsA("BasePart") and par.Position or (par:IsA("Attachment") and par.WorldPosition))
                                    if pos and pos.Y < 300 then
                                        bestPP, bestPos = d, pos
                                        return
                                    end
                                end
                            end
                        end
                    end
                    local decor = Workspace:FindFirstChild("EldforgeAddonsDecor")
                    scanContainer(decor and decor:FindFirstChild("VineClimbPrompts"))
                    if not bestPP and game:GetService("CollectionService") then
                        for _, inst in ipairs(game:GetService("CollectionService"):GetTagged("ClimbVine")) do
                            scanContainer(inst)
                            if bestPP then break end
                        end
                    end
                    return bestPP, bestPos
                end

                local vinePP, vinePos = findBottomVinePrompt()
                if not vinePos then
                    local gy = findGroundY(-1430, -230, 220)
                    moveToCFrame(CFrame.new(-1430, gy, -230), false)
                    task.wait(0.4)
                    vinePP, vinePos = findBottomVinePrompt()
                end
                if vinePP and vinePos then
                    moveToCFrame(CFrame.new(vinePos + Vector3.new(0, 2, 0)), false)
                    task.wait(0.2)
                    pcall(triggerPrompt, vinePP, 0.6)
                    local tWarp = os.clock()
                    while isAliveEpoch() and (os.clock() - tWarp) < 6.0 do
                        local h = getHRP()
                        if h and h.Position.Y >= 680 then break end
                        task.wait(0.2)
                    end
                    task.wait(0.35)
                else
                    -- Don't fly 700 studs up if vine prompt isn't found; abort safely so we never snapback.
                    return false
                end
            end
            local hNow = getHRP()
            if not hNow or hNow.Position.Y < 650 then return false end
            travelToNPC(desired.npcName, 12)
        else
            local reached = travelToNPC(desired.npcName, 12)
            if not reached then
                moveToCFrame(CFrame.new(desired.pos + Vector3.new(0, 3, 0)), false)
            end
        end
        task.wait(0.25)
        -- Trigger TalkPrompt if nearby
        local hrpNow = getHRP()
        local inter = Workspace:FindFirstChild("Interactive")
        local npcsFolder = inter and inter:FindFirstChild("NPCs")
        local npc = (npcsFolder and npcsFolder:FindFirstChild(desired.npcName)) or Workspace:FindFirstChild(desired.npcName, true)
        if npc and hrpNow then
            local pp = npc:FindFirstChildWhichIsA("ProximityPrompt", true)
            if pp then pcall(triggerPrompt, pp, 0.1) end
            task.wait(0.3)
        end
        fireSpawnDialogue()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local hud = pg and pg:FindFirstChild("HUD")
        local dlgFrame = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("GameplayHUD") and hud.Root.GameplayHUD:FindFirstChild("Dialogue")
        if dlgFrame and dlgFrame.Visible then pcall(function() dlgFrame.Visible = false end) end

        if tostring(LocalPlayer:GetAttribute("SpawnPoint") or LocalPlayer:GetAttribute("SpawnLast") or "") == desired.attr then
            notify("Auto Spawn", "Spawn set to " .. desired.label .. ".", 3)
            return true
        end
        return false
    end
    ClientCtx.ensureNearestVillageSpawn = ensureNearestVillageSpawn

    -- Find and fight a specific mob by MobType / Name / PlateName / SideBoss cleanly
    local function fightMobType(mobTypeName, fallbackPos, preferredZone)
        if not mobTypeName or mobTypeName == "" then return false end
        if S.quests and S.quests.autoStoryQuest and S.quests.autoSetSpawn then
            local refPos = fallbackPos or resolveZoneCenterForMob(mobTypeName, preferredZone)
            if refPos then ensureNearestVillageSpawn(refPos) end
        end
        local combat = ClientCtx.Combat
        if combat and combat.holdTarget and not matchesMobType(combat.holdTarget, mobTypeName) then
            if type(ClientCtx.clearCombatHold) == "function" then ClientCtx.clearCombatHold() end
            combat.currentTarget, combat.currentTargetName = nil, "Searching: " .. mobTypeName
        end
        local hrp = getHRP()
        if not hrp then return false end

        local bestMob, bestD = nil, math.huge
        local bestPerch, bestPerchD = nil, math.huge
        local nowFight = os.clock()
        local isPerchedFn = ClientCtx.isCeilingAmbushMob
        local perchSkip = ClientCtx.CeilingPerchSkipUntil
        for _, m in ipairs(getAllMobs(3000)) do
            local isFriendly = m:GetAttribute("PetOwner") ~= nil or m:GetAttribute("AddonHPFriendly") == true
            if not isFriendly then
                local matched = matchesMobType(m, mobTypeName)
                if matched then
                    local perched = (type(isPerchedFn) == "function") and isPerchedFn(m) or false
                    if not (perched and type(perchSkip) == "table" and (perchSkip[m] or 0) > nowFight) then
                        local p = getModelPos(m)
                        if p then
                            local d = (p - hrp.Position).Magnitude
                            if perched then
                                if d < bestPerchD then bestPerchD = d; bestPerch = m end
                            else
                                if d < bestD then bestD = d; bestMob = m end
                            end
                        end
                    end
                end
            end
        end
        bestMob = bestMob or bestPerch

        if not bestMob then
            if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
            if type(ClientCtx.patrolMissingMob) == "function" then
                ClientCtx.patrolMissingMob(mobTypeName, fallbackPos, preferredZone, false)
            else
                local dest = fallbackPos or resolveZoneCenterForMob(mobTypeName, preferredZone)
                if dest then
                    local gy = (type(isInMossrootGrottoPos) == "function" and isInMossrootGrottoPos(dest))
                        and dest.Y
                        or findGroundY(dest.X, dest.Z, dest.Y + 250)
                    moveToCFrame(CFrame.new(dest.X, gy, dest.Z), false)
                end
            end
            return false
        end

        if type(ClientCtx.stepCombatAgainst) == "function" then
            ClientCtx.stepCombatAgainst(bestMob)
        elseif type(ClientCtx.fireCombatRotation) == "function" then
            ClientCtx.fireCombatRotation(bestMob)
        end
        return true
    end

    -- Collect nearest spot from Workspace._SideQuestSpots (optionally filtered by group name)
    local function handleSideQuestSpots(preferredGroup)
        local spots = Workspace:FindFirstChild("_SideQuestSpots")
        if not spots then return false end
        local hrp = getHRP()
        if not hrp then return false end

        local prefLow = preferredGroup and preferredGroup ~= "" and preferredGroup:lower() or nil
        local bestModel, bestPP, bestD = nil, nil, math.huge
        for _, child in ipairs(spots:GetChildren()) do
            local matchGroup = (not prefLow) or child.Name:lower():find(prefLow, 1, true) ~= nil
            if matchGroup then
                local pp = findPromptIn(child)
                local p = getModelPos(child)
                if p and pp and pp.Enabled then
                    local d = (p - hrp.Position).Magnitude
                    if d < bestD then bestD = d; bestModel = child; bestPP = pp end
                end
            end
        end

        if bestModel and bestPP then
            if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
            local p = getModelPos(bestModel)
            local gy = findGroundY(p.X, p.Z, p.Y + 12)
            if math.abs(gy - p.Y) > 10 then gy = p.Y + 1.5 end
            moveToCFrame(CFrame.new(p.X, gy, p.Z) * CFrame.new(0, 0, 2.5), false)
            task.wait(0.15)
            triggerPrompt(bestPP, math.min(bestPP.HoldDuration or 0.5, 1.8))
            task.wait(0.2)
            return true
        end
        return false
    end

    -- Talk & handle Offer / Begin / Turn-in (Done) seamlessly with arrival verification
    local function talkAndAcceptSideQuest(npcName, specificQuestId, allowAccept, allowBegin)
        local sqFn = getAddonRemote("SideQuestsFn")
        if not sqFn or not sqFn:IsA("RemoteFunction") then return false, "No SideQuestsFn" end

        local canAccept = S.quests.autoAcceptQuests
        if allowAccept ~= nil then canAccept = allowAccept == true end
        local canBegin = S.quests.autoMiniEvents
        if allowBegin ~= nil then canBegin = allowBegin == true end

        local arrived, npc = travelToNPC(npcName)
        if not arrived then
            return false, "Could not reach " .. tostring(npcName)
        end

        local anyAction = false
        local lastKind = "None"
        for _turn = 1, 3 do
            local ok, dlg = pcall(function() return sqFn:InvokeServer("Talk", npcName) end)
            if (not ok or type(dlg) ~= "table" or dlg.Kind == "None") then
                task.wait(0.25)
                ok, dlg = pcall(function() return sqFn:InvokeServer("Talk", npcName) end)
            end
            if not ok or type(dlg) ~= "table" then
                return anyAction, anyAction and "Done" or "Talk failed"
            end

            lastKind = tostring(dlg.Kind or "None")
            if lastKind == "Offer" then
                if not canAccept then
                    return anyAction, "Accept disabled"
                end
                local qid = dlg.Quest or dlg.QuestId or specificQuestId
                if qid then
                    local okA, resA = pcall(function() return sqFn:InvokeServer("Accept", qid) end)
                    if okA and type(resA) == "table" and (resA.Ok or resA.ok) then
                        anyAction = true
                        npcSkipUntil[npcName] = nil
                        notify("Auto Quest", "Accepted: " .. tostring(dlg.Title or qid), 3)
                        refreshSideQuestMarkers(true)
                        task.wait(0.18)
                    else
                        return anyAction, "Accept rejected: " .. tostring(resA and resA.Text or qid)
                    end
                else
                    return anyAction, "Missing Quest id"
                end
            elseif lastKind == "Begin" then
                if not canBegin then
                    return anyAction, "Mini-event disabled"
                end
                local qid = dlg.Quest or dlg.QuestId or specificQuestId
                if qid then
                    local okB, resB = pcall(function() return sqFn:InvokeServer("Begin", qid) end)
                    if okB and type(resB) == "table" and (resB.Ok or resB.ok) then
                        anyAction = true
                        npcSkipUntil[npcName] = nil
                        notify("Auto Quest", "Started: " .. tostring(dlg.Title or qid), 3)
                        refreshSideQuestMarkers(true)
                        return true, "Started " .. tostring(qid)
                    else
                        return anyAction, "Begin rejected"
                    end
                else
                    return anyAction, "Missing Begin Quest id"
                end
            elseif lastKind == "Done" then
                anyAction = true
                npcSkipUntil[npcName] = nil
                dismissSideQuestModal()
                notify("Auto Quest", "Completed: " .. tostring(dlg.Title or npcName), 3)
                refreshSideQuestMarkers(true)
                task.wait(0.2)
                -- Loop again so if NPC immediately offers the next step/quest, we pick it up seamlessly
            else
                -- Close-range fallback: if SideQuestPrompt is enabled, trigger it once
                if not anyAction and npc then
                    local sqPrompt = findPromptIn(npc, "SideQuestPrompt")
                    if sqPrompt and sqPrompt.Enabled then
                        triggerPrompt(sqPrompt, 0)
                        task.wait(0.25)
                        dismissSideQuestModal()
                        refreshSideQuestMarkers(true)
                    end
                end
                break
            end
        end

        return anyAction, anyAction and "Handled" or lastKind
    end

    -- Learn a profession (Herbalism, Alchemy, Mining, Woodcutting) via NPC DialogueServer
    local function handleLearnObjective(profName)
        if not profName or profName == "" then return false end
        if LocalPlayer:GetAttribute("Prof" .. profName .. "Learned") == true then
            return true
        end

        local profData = getProfessionData()
        local info = type(profData) == "table" and profData.Info and profData.Info[profName]
        local trainerName = info and info.Trainer
        local trainerId = info and info.TrainerId
        if not trainerName or not trainerId then return false end

        QS.storyObjText = ("Learning %s from %s"):format(profName, trainerName)
        local arrived, npc = travelToNPC(trainerName, 6.5)
        if not arrived or not npc then return false end

        local talkPP = findPromptIn(npc, "TalkPrompt") or findPromptIn(npc)
        if not talkPP or not talkPP.Enabled then return false end

        triggerPrompt(talkPP, 0)
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local hud = pg and pg:FindFirstChild("HUD")
        local dlgFrame = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("GameplayHUD") and hud.Root.GameplayHUD:FindFirstChild("Dialogue")

        local t0 = os.clock()
        while isAliveEpoch() and (os.clock() - t0) < 1.8 do
            if dlgFrame and dlgFrame.Visible then break end
            task.wait(0.05)
        end

        local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
        if not Events then
            local net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Shared") and ReplicatedStorage.Modules.Shared:FindFirstChild("Network") and ReplicatedStorage.Modules.Shared.Network:FindFirstChild("Events")
            if net then
                local okE, tblE = pcall(require, net)
                if okE then Events = tblE end
            end
        end
        if Events and Events.Server and type(Events.Server.Fire) == "function" then
            pcall(function()
                Events.Server:Fire("DialogueServer", "SelectOption", { NpcId = trainerId, OptionIndex = 1 })
            end)
        end

        local t1 = os.clock()
        while isAliveEpoch() and (os.clock() - t1) < 2.0 do
            if LocalPlayer:GetAttribute("Prof" .. profName .. "Learned") == true then
                break
            end
            task.wait(0.1)
        end

        if Events and Events.Server and type(Events.Server.Fire) == "function" then
            pcall(function()
                Events.Server:Fire("DialogueServer", "SelectOption", { NpcId = trainerId, OptionIndex = 2 })
            end)
        end
        if dlgFrame and dlgFrame.Visible then
            pcall(function() dlgFrame.Visible = false end)
        end
        return LocalPlayer:GetAttribute("Prof" .. profName .. "Learned") == true
    end

    local gatherQuestNode
    local handleHaveItemObjective

    -- Brew required potions at the Alchemy Cauldron (auto-learning Alchemy & gathering missing herbs!)
    local function handleBrewObjective(potionId, needAmount)
        local alch = getAddonRemote("Alchemy")
        if not alch or not alch:IsA("RemoteFunction") then return false end

        local ok, info = pcall(function() return alch:InvokeServer("Info") end)
        if not ok or type(info) ~= "table" then return false end

        if not info.Learned then
            if not handleLearnObjective("Alchemy") then return false end
            ok, info = pcall(function() return alch:InvokeServer("Info") end)
            if not ok or type(info) ~= "table" or not info.Learned then return false end
        end

        local recipe = nil
        for _, r in ipairs(info.Recipes or {}) do
            if r.Id == potionId then recipe = r; break end
        end
        if not recipe then return false end

        if (tonumber(recipe.Can) or 0) >= 1 and not recipe.Locked then
            if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
            local cauldronPos = Vector3.new(1792, -78, 212)
            local brewPP = nil
            local mapModel = Workspace:FindFirstChild("Map")
            if mapModel then
                local pp = mapModel:FindFirstChild("BrewPrompt", true)
                if pp and pp:IsA("ProximityPrompt") then
                    brewPP = pp
                    local p = getModelPos(pp.Parent)
                    if p then cauldronPos = p end
                end
            end
            local gy = findGroundY(cauldronPos.X, cauldronPos.Z, cauldronPos.Y + 12)
            if math.abs(gy - cauldronPos.Y) > 10 then gy = cauldronPos.Y + 1 end
            moveToCFrame(CFrame.new(cauldronPos.X + 3, gy, cauldronPos.Z + 3), false)
            if brewPP then
                local hrp = getHRP()
                if hrp and (hrp.Position - cauldronPos).Magnitude > 10 then
                    moveToCFrame(CFrame.new(cauldronPos + Vector3.new(0, 1.5, 3)), false)
                end
            end

            local count = math.min(math.max(tonumber(needAmount) or 1, 1), tonumber(recipe.Can) or 1, tonumber(info.Max) or 10)
            QS.storyObjText = ("Brewing %dx %s"):format(count, tostring(recipe.Name or potionId))
            local okB, resB = pcall(function() return alch:InvokeServer("Brew", potionId, count) end)
            if okB and type(resB) == "table" and resB.Ok ~= false then
                local waitSecs = (tonumber(recipe.Time) or 2.5) * count + 0.6
                local t0 = os.clock()
                while isAliveEpoch() and S.quests.autoStoryQuest and not isGuardPaused() and (os.clock() - t0) < waitSecs do
                    task.wait(0.25)
                end
                return true
            end
            return false
        end

        -- Missing ingredients: gather the first missing ingredient automatically!
        for _, ing in ipairs(recipe.Ingredients or {}) do
            if (tonumber(ing.Have) or 0) < (tonumber(ing.Need) or 1) then
                QS.storyObjText = ("Need %s for %s"):format(tostring(ing.Name or ing.Id), tostring(recipe.Name or potionId))
                return handleHaveItemObjective(ing.Id)
            end
        end
        return false
    end

    gatherQuestNode = function(kind, targetName)
        local hrpNow = getHRP()
        local myPos = hrpNow and hrpNow.Position
        if not myPos then return false end

        if kind == "Herb" and LocalPlayer:GetAttribute("ProfHerbalismLearned") == false then
            handleLearnObjective("Herbalism")
        end

        local folder = (kind == "Herb") and Workspace:FindFirstChild("HerbNodes")
            or (Workspace:FindFirstChild("Spawners") and Workspace.Spawners:FindFirstChild("Resources") and Workspace.Spawners.Resources:FindFirstChild("Trees"))
        if not folder then return false end

        local now = os.clock()
        local tLow = tostring(targetName or ""):lower()
        local bestNode, bestPP, bestD = nil, nil, math.huge
        for _, node in ipairs(folder:GetChildren()) do
            if (nodeSkipUntil[node] or 0) <= now then
                local hp = tonumber(node:GetAttribute("Health"))
                if not hp or hp > 0 then
                    local pp = findPromptIn(node)
                    if not checkAndBlacklistHoneypot(node, pp) then
                        local p = getModelPos(node)
                        local nameMatch = (tLow == "" or node.Name:lower():find(tLow, 1, true) ~= nil)
                        if pp and pp.Enabled and p and nameMatch then
                            local d = (p - myPos).Magnitude
                            if d < bestD then bestD = d; bestNode = node; bestPP = pp end
                        end
                    end
                end
            end
        end
        -- Fallback to any tree if specific tree name (e.g. pine) isn't streamed nearby
        if not bestNode and kind == "Tree" and tLow ~= "" then
            for _, node in ipairs(folder:GetChildren()) do
                if (nodeSkipUntil[node] or 0) <= now then
                    local hp = tonumber(node:GetAttribute("Health"))
                    if not hp or hp > 0 then
                        local pp = findPromptIn(node)
                        if not checkAndBlacklistHoneypot(node, pp) then
                            local p = getModelPos(node)
                            if pp and pp.Enabled and p then
                                local d = (p - myPos).Magnitude
                                if d < bestD then bestD = d; bestNode = node; bestPP = pp end
                            end
                        end
                    end
                end
            end
        end

        if not bestNode or not bestPP then return false end
        if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
            ClientCtx.clearCombatHold()
        end
        local nPos = getModelPos(bestNode)
        local gy = findGroundY(nPos.X, nPos.Z, nPos.Y + 12)
        if math.abs(gy - nPos.Y) > 10 then gy = nPos.Y + 1.5 end
        moveToCFrame(CFrame.new(nPos.X, gy, nPos.Z) * CFrame.new(0, 0, 2.5), false)
        task.wait(0.12)

        if kind == "Tree" then
            pcall(function() bestPP:InputHoldBegin() end)
            local t0 = os.clock()
            while isAliveEpoch() and S.quests.autoStoryQuest and not isGuardPaused() and bestNode.Parent do
                local hp = tonumber(bestNode:GetAttribute("Health"))
                if (hp and hp <= 0) or not bestPP.Enabled or (os.clock() - t0) > 10 then break end
                task.wait(0.25)
            end
            pcall(function() bestPP:InputHoldEnd() end)
        else
            local okP = triggerPrompt(bestPP, math.min((bestPP.HoldDuration or 0.5) + 0.1, 2.2))
            if not okP then
                nodeSkipUntil[bestNode] = os.clock() + 8
            end
        end
        task.wait(0.2)
        return true
    end

    handleHaveItemObjective = function(itemId, needQty, zoneHint)
        local src = ITEM_SOURCE_MAP[itemId]
        if not src then return false end
        if src.kind == "Brew" then
            return handleBrewObjective(src.target, needQty or 1)
        elseif src.kind == "Mob" then
            return fightMobType(src.target, nil, zoneHint)
        elseif src.kind == "Herb" or src.kind == "Tree" then
            return gatherQuestNode(src.kind, src.target)
        end
        return false
    end

    local function handleInteractObjective(obj)
        if handleSideQuestSpots(obj.target) then
            return true
        end
        local sqd = getSideQuestData()
        local spotDef = type(sqd) == "table" and sqd.Spots and sqd.Spots[obj.target]
        if type(spotDef) == "table" and type(spotDef.Points) == "table" and #spotDef.Points > 0 then
            local hrp = getHRP()
            local pt = nil
            if spotDef.Ordered then
                local idx = math.clamp((tonumber(obj.prog) or 0) + 1, 1, #spotDef.Points)
                pt = spotDef.Points[idx]
            elseif hrp then
                local bestD = math.huge
                for _, cand in ipairs(spotDef.Points) do
                    local d = (cand - hrp.Position).Magnitude
                    if d < bestD then bestD = d; pt = cand end
                end
            else
                pt = spotDef.Points[1]
            end
            if typeof(pt) == "Vector3" then
                if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                    ClientCtx.clearCombatHold()
                end
                local gy = findGroundY(pt.X, pt.Z, pt.Y + 12)
                if math.abs(gy - pt.Y) > 10 then gy = pt.Y + 1.5 end
                moveToCFrame(CFrame.new(pt.X, gy, pt.Z), false)
                task.wait(0.25)
                if handleSideQuestSpots(obj.target) then
                    return true
                end
                -- Try direct SideQuestsFn Interact if spot is active server-side
                local sqFn = getAddonRemote("SideQuestsFn")
                if sqFn and sqFn:IsA("RemoteFunction") then
                    local idx = spotDef.Ordered and math.clamp((tonumber(obj.prog) or 0) + 1, 1, #spotDef.Points) or 1
                    pcall(function() return sqFn:InvokeServer("Interact", obj.target, idx) end)
                end
                return true
            end
        end
        return false
    end

    local function findBeeCatchRing(beeBody)
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local sh = pg and pg:FindFirstChild("SideHearth")
        if not sh then return nil end
        for _, d in ipairs(sh:GetChildren()) do
            if d:IsA("BillboardGui") and d.Name == "CatchRing" and d.Adornee == beeBody then
                return d
            end
        end
        return nil
    end

    local function handleEventObjective(obj)
        local target = obj.target
        if target == "BigGloop" then
            local sqFolder = ReplicatedStorage:FindFirstChild("EldforgeAddons") and ReplicatedStorage.EldforgeAddons:FindFirstChild("SideQuests")
            local gloopUp = sqFolder and sqFolder:GetAttribute("GloopUp") == true
            if gloopUp then
                QS.storyObjText = "Slaying Big Gloop!"
                return fightMobType("Big Gloop", Vector3.new(2070, -73.5, 170), "Hearthvale")
            else
                local stir = sqFolder and tonumber(sqFolder:GetAttribute("GloopStir")) or 0
                local need = sqFolder and tonumber(sqFolder:GetAttribute("GloopNeed")) or 40
                QS.storyObjText = ("Stirring Big Gloop (%d/%d slimes)"):format(stir, need)
                return fightMobType("Slime", Vector3.new(1900, -78, 140), "Hearthvale")
            end
        elseif target == "MossbackDown" then
            return fightMobType("Mossback", Vector3.new(1068, -296, 960), "Fangwood")
        elseif target == "HutApe" then
            return fightMobType("Ape", Vector3.new(-816, 77, 105), "Gloomfen")
        elseif target == "BeeCaught" then
            local fx = Workspace:FindFirstChild("_SideHearthFx")
            local hrp = getHRP()
            if fx and hrp then
                local bestBee, bestPP, bestBody, bestD = nil, nil, nil, math.huge
                for _, ch in ipairs(fx:GetChildren()) do
                    if ch:IsA("Model") and ch.Name == "Bee" then
                        local pp = ch:FindFirstChild("CatchPrompt", true)
                        local body = ch.PrimaryPart or ch:FindFirstChild("Body")
                        if pp and pp:IsA("ProximityPrompt") and body and body:IsA("BasePart") then
                            local d = (body.Position - hrp.Position).Magnitude
                            if d < bestD then bestD = d; bestBee = ch; bestPP = pp; bestBody = body end
                        end
                    end
                end
                if bestBee and bestPP and bestBody then
                    if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                        ClientCtx.clearCombatHold()
                    end
                    local bPos = bestBody.Position
                    local gy = findGroundY(bPos.X, bPos.Z, bPos.Y + 10)
                    moveToCFrame(CFrame.new(bPos.X, gy, bPos.Z), false)
                    local ring = findBeeCatchRing(bestBody)
                    local t0 = os.clock()
                    while isAliveEpoch() and S.quests.autoStoryQuest and not isGuardPaused() and bestBee.Parent and (os.clock() - t0) < 2.4 do
                        local hrpNow = getHRP()
                        if hrpNow then
                            if ClientCtx.isGroundedMovement and ClientCtx.isGroundedMovement() then
                                local humNow = getHum()
                                if humNow and (hrpNow.Position - bestBody.Position).Magnitude > 7.5 then
                                    pcall(humNow.MoveTo, humNow, Vector3.new(bestBody.Position.X, hrpNow.Position.Y, bestBody.Position.Z))
                                end
                            else
                                hrpNow.AssemblyLinearVelocity = Vector3.zero
                                if (hrpNow.Position - bestBody.Position).Magnitude > 7.5 then
                                    moveToCFrame(CFrame.new(bestBody.Position.X, hrpNow.Position.Y, bestBody.Position.Z), false, function()
                                        return S.quests.autoStoryQuest and not isGuardPaused() and bestBee.Parent ~= nil
                                    end)
                                end
                            end
                        end
                        local moving = ring and ring:FindFirstChild("Moving")
                        local scaleX = moving and moving:IsA("GuiObject") and moving.Size.X.Scale or nil
                        if bestPP.Enabled and (not scaleX or (scaleX >= 0.34 and scaleX <= 0.54)) then
                            triggerPrompt(bestPP, 0)
                            task.wait(0.2)
                            return true
                        end
                        task.wait(0.05)
                    end
                    return true
                end
            end
            -- No bees flying yet: harvest a honeycomb hive to spawn them
            return gatherQuestNode("Herb", "Herb_honeycomb")
        end
        return false
    end

    local function scoreObjective(obj)
        local k = obj.kind
        if k == "Talk" then
            if obj.nonTalkRemaining == 0 and S.quests.autoTurnIn then
                return 1
            end
            return 99
        elseif k == "Learn" then
            local profData = getProfessionData()
            return (type(profData) == "table" and profData.Info and profData.Info[obj.target]) and 2 or 99
        elseif k == "Interact" then
            if not S.quests.autoInteractSpots then return 99 end
            local sqd = getSideQuestData()
            local hasSpot = (type(sqd) == "table" and sqd.Spots and sqd.Spots[obj.target] ~= nil)
            local liveSpots = Workspace:FindFirstChild("_SideQuestSpots")
            if liveSpots then
                local tLow = obj.target:lower()
                for _, ch in ipairs(liveSpots:GetChildren()) do
                    if ch.Name:lower():find(tLow, 1, true) then hasSpot = true; break end
                end
            end
            return hasSpot and 3 or 99
        elseif k == "Brew" then
            return 4
        elseif k == "KillEnemy" or k == "KillMob" or k == "Kill" then
            return 5
        elseif k == "HaveItem" or k == "Collect" then
            return ITEM_SOURCE_MAP[obj.target] and 5 or 99
        elseif k == "Event" then
            if obj.target == "BigGloop" then
                local sqFolder = ReplicatedStorage:FindFirstChild("EldforgeAddons") and ReplicatedStorage.EldforgeAddons:FindFirstChild("SideQuests")
                return (sqFolder and sqFolder:GetAttribute("GloopUp") == true) and 4 or 6
            elseif obj.target == "MossbackDown" or obj.target == "HutApe" or obj.target == "BeeCaught" then
                return 5
            end
            return 99
        end
        return 99
    end

    local function pickBestObjective(objs)
        local best, bestScore = nil, 98
        for _, obj in ipairs(objs) do
            local s = scoreObjective(obj)
            if s < bestScore then
                bestScore = s
                best = obj
            end
        end
        return best, bestScore
    end

    local function arePrereqsMet(q, doneMap)
        if type(q.Requires) ~= "table" then return true end
        for _, reqId in ipairs(q.Requires) do
            if not doneMap[reqId] then
                return false
            end
        end
        return true
    end

    local function pickNextEligibleStoryQuest(doneMap, activeMap, sqd, myLv, now)
        if type(sqd) ~= "table" or type(sqd.Order) ~= "table" or type(sqd.Quests) ~= "table" then
            return nil, nil
        end
        local hrp = getHRP()
        local myPos = hrp and hrp.Position
        local bestOfferQid, bestOfferQ, bestOfferDist = nil, nil, math.huge
        local fallbackQid, fallbackQ = nil, nil

        for _, qid in ipairs(sqd.Order) do
            local q = sqd.Quests[qid]
            if q and not doneMap[qid] and not activeMap[qid] and myLv >= (tonumber(q.MinLevel) or 1) and arePrereqsMet(q, doneMap) then
                local giver = tostring(q.Giver or "")
                local skipAt = npcSkipUntil[giver] or 0
                local mark = activeNpcMarkers[giver]
                local blockedByMark = (mark == "low" or mark == "chat")
                if giver ~= "" and skipAt <= now and not blockedByMark then
                    if mark ~= nil and mark ~= "low" and mark ~= "chat" then
                        local _, pv = getLiveNpc(giver)
                        local pos = pv and pv.Position or NPC_ZONE_FALLBACK[giver]
                        local d = (myPos and pos) and (pos - myPos).Magnitude or 9999
                        if d < bestOfferDist then
                            bestOfferDist = d
                            bestOfferQid = qid
                            bestOfferQ = q
                        end
                    elseif not fallbackQ then
                        fallbackQid = qid
                        fallbackQ = q
                    end
                end
            end
        end

        if bestOfferQ then return bestOfferQid, bestOfferQ end
        return fallbackQid, fallbackQ
    end

    function ClientCtx.acceptSpecificStoryQuest(optionLabel)
        local qid = tostring(optionLabel or ""):match("%(([^%)]+)%)$") or tostring(optionLabel or "")
        local sqd = getSideQuestData()
        local q = sqd and sqd.Quests and sqd.Quests[qid]
        if not q then
            notify("Story Quest", "Select a story quest first.", 3)
            return
        end
        local ok, msg = talkAndAcceptSideQuest(q.Giver, q.Id or qid, true, true)
        if not ok then
            notify("Story Quest", ("%s (%s): %s"):format(tostring(q.Name), tostring(q.Giver), tostring(msg)), 4)
        end
    end

    function ClientCtx.completeTutorialStepNow()
        local adv = getAddonRemote("AdventurerFn")
        if not adv then
            notify("Tutorial", "Guild registration service is unavailable.", 3)
            return
        end
        local okS, st = pcall(function() return adv:InvokeServer("State") end)
        if okS and type(st) == "table" then
            QS.tutorialStep = tostring(st.tutorial or "?")
            QS.registered   = st.registered == true
            if not st.registered or st.tutorial == "toBram" then
                travelToNPC("Bram the Guildmaster")
                pcall(function() adv:InvokeServer("Register") end)
                notify("Tutorial", "Registered with Bram the Guildmaster.", 3)
            elseif st.tutorial == "toBoard" then
                pollGuildBoard(true)
            else
                pcall(function() adv:InvokeServer("Done") end)
                notify("Tutorial", "Completed Adventurer tutorial step.", 3)
            end
        end
    end

    -- Legacy alias kept cleanly
    ClientCtx.registerTutorialGuildNow = ClientCtx.completeTutorialStepNow

    -- Main Auto Story Quest & Guild / Bounty Coordination Loop
    local lastStoryNpcCheck = 0

    spawnLoop("StoryAndGuildLoop", function()
        local now = os.clock()
        if ClientCtx.IsFreeEdition then
            S.quests.autoStoryQuest = false
            S.quests.autoBossBounty = false
        end

        -- 1. Independent Guild Board / Boss Bounty toggles (if enabled directly)
        if S.quests.autoGuildBoard and not S.quests.autoStoryQuest and not isGuardPaused() then
            if (now - lastGuildPoll) >= 4.0 then
                lastGuildPoll = now
                pollGuildBoard(false)
            end
        elseif not S.quests.autoGuildBoard and not S.quests.autoStoryQuest then
            if ClientCtx.Combat then ClientCtx.Combat.activeHuntMob = nil end
        end

        if S.quests.autoBossBounty and not isGuardPaused() then
            if (now - lastBountyPoll) >= 5.0 then
                lastBountyPoll = now
                pollBossBounty()
            end
        elseif not S.quests.autoBossBounty then
            if ClientCtx.Combat then ClientCtx.Combat.activeBountyMob = nil end
        end

        -- 2. Master Auto Story / Main Quest Loop
        if not S.quests.autoStoryQuest or isGuardPaused() then
            if not S.quests.autoStoryQuest then
                QS.storyQuestName = "Idle"
                QS.storyObjText = "Off"
            elseif isGuardPaused() then
                QS.storyObjText = "Paused"
            end
            -- Standalone Auto Boss Bounty: hunt active bounty boss even when Auto Story Quest & Auto Farm are off
            if S.quests.autoBossBounty and not isGuardPaused() and not S.farm.enabled
                and ClientCtx.Combat and ClientCtx.Combat.activeBountyMob and ClientCtx.Combat.activeBountyMob ~= "" then
                if isLocalAlive() then
                    fightMobType(ClientCtx.Combat.activeBountyMob)
                    task.wait(0.12)
                    return
                end
            end
            -- Standalone Auto Guild Hunts: actively hunt the accepted guild board target even when Auto Farm is off
            if S.quests.autoGuildBoard and not isGuardPaused() and not S.farm.enabled
                and ClientCtx.Combat and ClientCtx.Combat.activeHuntMob and ClientCtx.Combat.activeHuntMob ~= "" then
                if ClientCtx.IsFreeEdition and ClientCtx.checkFreeGuildHuntLimit() then
                    task.wait(0.4)
                    return
                end
                if isLocalAlive() then
                    fightMobType(ClientCtx.Combat.activeHuntMob)
                    task.wait(0.12)
                    return
                end
            end
            local guildHunting = (S.quests.autoGuildBoard and ClientCtx.Combat and ClientCtx.Combat.activeHuntMob ~= nil)
            local kaitunHunting = (S.kaitun and S.kaitun.enabled and ClientCtx.Combat and ClientCtx.Combat.activeHuntMob ~= nil)
            if not S.farm.enabled and not kaitunHunting and not guildHunting and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
            task.wait(0.4)
            return
        end
        if not isLocalAlive() then
            if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
            task.wait(0.3)
            return
        end

        local mode = S.quests.storyMode
        local allowTutorial = (mode == "Everything" or mode == "Auto All (Tutorial + Story + Guild)" or mode == "Tutorial Only")
        local allowStory    = (mode == "Everything" or mode == "Auto All (Tutorial + Story + Guild)" or mode == "Story & Side Quests" or mode == "Story / Side Quests Only")
        local allowGuild    = (mode == "Everything" or mode == "Auto All (Tutorial + Story + Guild)" or mode == "Guild Hunts Only")

        -- Phase A: Tutorial / Adventurer Onboarding (Lion Brando -> Bram -> Guild Board)
        if allowTutorial then
            local adv = getAddonRemote("AdventurerFn")
            if adv and adv:IsA("RemoteFunction") then
                local okA, stA = pcall(function() return adv:InvokeServer("State") end)
                if okA and type(stA) == "table" then
                    QS.tutorialStep = tostring(stA.tutorial or "done")
                    QS.registered   = stA.registered == true
                    if QS.tutorialStep ~= "done" then
                        QS.storyQuestName = "Tutorial: " .. QS.tutorialStep
                        if (not QS.registered) or QS.tutorialStep == "toBram" then
                            QS.storyObjText = "Registering at Bram the Guildmaster"
                            travelToNPC("Bram the Guildmaster")
                            pcall(function() adv:InvokeServer("Register") end)
                            task.wait(0.5)
                            return
                        elseif QS.tutorialStep == "toBoard" then
                            if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
                                ClientCtx.clearCombatHold()
                            end
                            QS.storyObjText = "Accepting 1st Guild Board Hunt"
                            moveToCFrame(CFrame.new(1650, findGroundY(1650, 345, 300), 345), false)
                            pollGuildBoard(true)
                            task.wait(0.6)
                            return
                        elseif QS.tutorialStep == "finishing" then
                            QS.storyObjText = "Finishing Tutorial..."
                            pcall(function() adv:InvokeServer("Done") end)
                            task.wait(0.5)
                            return
                        end
                    end
                end
            end
        end

        if mode == "Tutorial Only" then
            task.wait(0.6)
            return
        end

        -- Keep NPC quest markers fresh periodically
        if allowStory and (now - lastMarkersPoll) >= 4.0 then
            refreshSideQuestMarkers(false)
        end

        -- Phase B: Active Quests from PlayerData.Quests (prioritize ready Turn-ins -> Learn -> Interact -> Brew -> Combat/Gather -> Events)
        local activeMap, activeObjs = getActiveQuestState()
        if allowStory and #activeObjs > 0 then
            local obj = pickBestObjective(activeObjs)
            if obj then
                QS.storyQuestName = obj.questName
                QS.storyObjText   = ("%s: %s (%d/%d)"):format(obj.kind, obj.text, obj.prog, obj.goal)

                if obj.kind == "Talk" and S.quests.autoTurnIn then
                    local okTurn = talkAndAcceptSideQuest(obj.target, obj.questId, S.quests.autoAcceptQuests, S.quests.autoMiniEvents)
                    if not okTurn then
                        npcSkipUntil[obj.target] = os.clock() + 10
                    end
                    task.wait(0.35)
                    return
                elseif obj.kind == "Learn" then
                    handleLearnObjective(obj.target)
                    task.wait(0.25)
                    return
                elseif obj.kind == "Interact" and S.quests.autoInteractSpots then
                    if handleInteractObjective(obj) then
                        task.wait(0.25)
                        return
                    end
                elseif obj.kind == "Brew" then
                    if handleBrewObjective(obj.target, math.max(obj.goal - obj.prog, 1)) then
                        task.wait(0.25)
                        return
                    end
                elseif obj.kind == "KillEnemy" or obj.kind == "KillMob" or obj.kind == "Kill" then
                    fightMobType(obj.target, nil, obj.zone)
                    task.wait(0.14)
                    return
                elseif obj.kind == "HaveItem" or obj.kind == "Collect" then
                    if handleHaveItemObjective(obj.target, math.max(obj.goal - obj.prog, 1), obj.zone) then
                        task.wait(0.14)
                        return
                    end
                elseif obj.kind == "Event" then
                    if handleEventObjective(obj) then
                        task.wait(0.14)
                        return
                    end
                end
            end
        end

        -- Phase C: Opportunistic nearby _SideQuestSpots (for quests using world spots)
        if allowStory and S.quests.autoInteractSpots and handleSideQuestSpots(nil) then
            QS.storyQuestName = "Side Quest Spot"
            QS.storyObjText = "Interacting with quest spot"
            task.wait(0.25)
            return
        end

        -- Phase D: Eligible Next Story / Side Quest (Marker-guided + Prerequisite/Active filtered)
        if allowStory and S.quests.autoAcceptQuests then
            local doneMap = getCompletedSideQuestSet()
            local sqd = getSideQuestData()
            local myLv = tonumber(getStatVal("Level")) or 0
            if (now - lastStoryNpcCheck) >= 2.5 then
                lastStoryNpcCheck = now
                local qid, q = pickNextEligibleStoryQuest(doneMap, activeMap, sqd, myLv, now)
                if qid and q then
                    QS.storyQuestName = tostring(q.Name or qid)
                    QS.storyObjText   = "Talking to " .. tostring(q.Giver)
                    local accepted, reason = talkAndAcceptSideQuest(q.Giver, qid, true, S.quests.autoMiniEvents)
                    if accepted then
                        task.wait(0.3)
                        return
                    else
                        npcSkipUntil[tostring(q.Giver)] = os.clock() + 20
                        QS.storyObjText = ("%s: %s"):format(tostring(q.Giver), tostring(reason))
                    end
                end
            end
        end

        -- Phase E: Guild Board Hunt (when mode includes Guild OR fallback leveling when side quests locked/unready)
        if allowGuild or (S.quests.fallbackGuildLvl and (mode == "Story & Side Quests" or mode == "Story / Side Quests Only")) then
            if (now - lastGuildPoll) >= 4.0 or not ClientCtx.Combat.activeHuntMob then
                lastGuildPoll = now
                pollGuildBoard(true)
            end
            if ClientCtx.Combat.activeHuntMob and ClientCtx.Combat.activeHuntMob ~= "" then
                QS.storyQuestName = "Guild Hunt"
                QS.storyObjText   = QS.activeHuntText
                fightMobType(ClientCtx.Combat.activeHuntMob)
                task.wait(0.12)
                return
            end
        end

        -- Phase F: Active Boss Bounty fallback when Auto Boss Bounty is enabled alongside Auto Quest
        if S.quests.autoBossBounty and ClientCtx.Combat and ClientCtx.Combat.activeBountyMob and ClientCtx.Combat.activeBountyMob ~= "" then
            QS.storyQuestName = "Boss Bounty"
            QS.storyObjText   = QS.bountyText
            fightMobType(ClientCtx.Combat.activeBountyMob)
            task.wait(0.12)
            return
        end

        if not S.farm.enabled and type(ClientCtx.clearCombatHold) == "function" then
            ClientCtx.clearCombatHold()
        end
        task.wait(0.35)
    end)

    -- ========================================================================
    -- AUTO GATHER 2.0 (TREES, ORES, HERBS, COIN CHESTS, RELICS & SATCHELS)
    -- ========================================================================
    local gatherBlacklist = {}
    local _gatherData, _herbData = nil, nil

    local function getGatherData()
        if _gatherData ~= nil then return _gatherData end
        local rs = ReplicatedStorage:FindFirstChild("RojoShared")
        local m = rs and rs:FindFirstChild("GatherData")
        if m then
            local ok, tbl = pcall(require, m)
            _gatherData = (ok and type(tbl) == "table") and tbl or false
        else
            _gatherData = false
        end
        return _gatherData
    end

    local function getHerbData()
        if _herbData ~= nil then return _herbData end
        local rs = ReplicatedStorage:FindFirstChild("RojoShared")
        local m = rs and rs:FindFirstChild("HerbData")
        if m then
            local ok, tbl = pcall(require, m)
            _herbData = (ok and type(tbl) == "table") and tbl or false
        else
            _herbData = false
        end
        return _herbData
    end

    local function getPromptWorldPos(pp, inst)
        if pp and pp.Parent then
            local p = pp.Parent
            if p:IsA("Attachment") then return p.WorldPosition end
            if p:IsA("BasePart") then return p.Position end
            if p:IsA("Model") then
                local ok, pv = pcall(function() return p:GetPivot() end)
                if ok and pv then return pv.Position end
            end
        end
        return getModelPos(inst)
    end

    local function getBestGatherToolTier(kind)
        local gd = getGatherData()
        local toolTierMap = type(gd) == "table" and gd.ToolTier or nil
        if type(toolTierMap) ~= "table" then return 5 end

        local bestTier = 0
        local pd = getPlayerDataFolder()
        local eq = pd and pd:FindFirstChild("Equipment")
        local hidden = eq and eq:FindFirstChild("HiddenTools")
        local slotName = (kind == "Tree") and "Axe" or "Pickaxe"
        local slotVal = hidden and hidden:FindFirstChild(slotName)
        local inv = pd and pd:FindFirstChild("Inventory")

        if slotVal and slotVal:IsA("StringValue") and slotVal.Value ~= "" and inv then
            local item = inv:FindFirstChild(slotVal.Value)
            local uid = item and item:FindFirstChild("uid") and item.uid.Value
            if uid and toolTierMap[uid] ~= nil then
                bestTier = math.max(bestTier, tonumber(toolTierMap[uid]) or 0)
            end
        end

        local function matchesGatherToolKind(rawName, wantKind)
            local low = tostring(rawName or ""):lower()
            if wantKind == "Tree" then
                return low:find("axe", 1, true) ~= nil and low:find("pick", 1, true) == nil
            end
            return low:find("pick", 1, true) ~= nil
        end

        if inv then
            for _, item in ipairs(inv:GetChildren()) do
                local isEq = item:FindFirstChild("isEquip")
                local uidV = item:FindFirstChild("uid")
                if isEq and isEq:IsA("BoolValue") and isEq.Value and uidV and uidV:IsA("StringValue") then
                    if matchesGatherToolKind(uidV.Value, kind) and toolTierMap[uidV.Value] ~= nil then
                        bestTier = math.max(bestTier, tonumber(toolTierMap[uidV.Value]) or 0)
                    end
                end
            end
        end

        for _, loc in ipairs({ LocalPlayer:FindFirstChild("Backpack"), getChar() }) do
            if loc then
                for _, t in ipairs(loc:GetChildren()) do
                    if matchesGatherToolKind(t.Name, kind) and toolTierMap[t.Name] ~= nil then
                        bestTier = math.max(bestTier, tonumber(toolTierMap[t.Name]) or 0)
                    end
                end
            end
        end
        return bestTier
    end

    local function oreDisplayName(inst)
        local nLow = tostring(inst and inst.Name or ""):lower()
        if nLow:find("copper", 1, true) then return "Copper Ore", 1
        elseif nLow:find("iron", 1, true) then return "Iron Ore", 2
        elseif nLow:find("silver", 1, true) then return "Silver Ore", 3
        elseif nLow:find("mithril", 1, true) then return "Mithril Ore", 4
        elseif nLow:find("eldrite", 1, true) then return "Eldrite Ore", 5
        else return "Rock", 0 end
    end

    local function treeCategoryName(inst)
        local tid = tostring((inst and inst:GetAttribute("TreeId")) or (inst and inst.Name) or ""):lower()
        if tid:find("pine", 1, true) then return "Pine"
        elseif tid:find("forest", 1, true) or tid:find("swamp_small", 1, true) then return "Elderwood"
        elseif tid:find("ancient", 1, true) or tid:find("swamp_big", 1, true) then return "Ancient"
        else return "Oak" end
    end

    local HERB_DISPLAY_NAMES = {
        moss       = "Moss",
        cotton     = "Cotton",
        vitalcap   = "Vitalcap",
        honeycomb  = "Honeycomb",
        pineroot   = "Pineroot",
        glowcap    = "Glowcap",
        emberthorn = "Emberthorn",
    }

    local function herbDisplayName(inst)
        local hid = tostring((inst and inst:GetAttribute("HerbId")) or (inst and tostring(inst.Name):gsub("^Herb_", "")) or ""):lower()
        if HERB_DISPLAY_NAMES[hid] then return HERB_DISPLAY_NAMES[hid] end
        local hd = getHerbData()
        local meta = type(hd) == "table" and hd.Herbs and hd.Herbs[hid]
        if type(meta) == "table" and type(meta.Name) == "string" and meta.Name ~= "" then
            return meta.Name
        end
        return hid ~= "" and (hid:sub(1, 1):upper() .. hid:sub(2)) or "Herb"
    end

    local function hasSelectedFilter(map)
        if type(map) ~= "table" then return false end
        for _, v in pairs(map) do
            if v then return true end
        end
        return false
    end

    local function canGatherNode(kind, inst)
        if kind == "Herb" then
            if hasSelectedFilter(S.gather.herbTargets) then
                local disp = herbDisplayName(inst)
                if not S.gather.herbTargets[disp] then
                    return false, nil
                end
            end
            if LocalPlayer:GetAttribute("ProfHerbalismLearned") == false then
                return false, "Learn Herbalism"
            end
            local hd = getHerbData()
            local herbId = tostring(inst:GetAttribute("HerbId") or inst.Name:gsub("^Herb_", "")):lower()
            local herbMeta = type(hd) == "table" and hd.Herbs and hd.Herbs[herbId]
            local reqLv = herbMeta and tonumber(herbMeta.Level) or 1
            if reqLv > 1 then
                local profData = getProfessionData()
                local xp = tonumber(LocalPlayer:GetAttribute("ProfHerbalismXP")) or 0
                local curLv = (type(profData) == "table" and type(profData.LevelFromXP) == "function")
                    and (select(1, profData.LevelFromXP(xp)) or 1)
                    or 1
                if curLv < reqLv then
                    return false, "Need Herb Lv." .. tostring(reqLv)
                end
            end
            return true, nil
        elseif kind == "Tree" or kind == "Ore" then
            if kind == "Ore" and hasSelectedFilter(S.gather.oreTargets) then
                local disp = oreDisplayName(inst)
                if not S.gather.oreTargets[disp] then
                    return false, nil
                end
            elseif kind == "Tree" and hasSelectedFilter(S.gather.treeTargets) then
                local cat = treeCategoryName(inst)
                if not S.gather.treeTargets[cat] then
                    return false, nil
                end
            end

            local gd = getGatherData()
            if type(gd) ~= "table" or type(gd.CanGather) ~= "function" then
                return true, nil
            end
            local myTier = getBestGatherToolTier(kind)
            local nodeTier = 0
            if kind == "Tree" then
                local tid = tostring(inst:GetAttribute("TreeId") or inst.Name)
                nodeTier = tonumber(gd.TreeTier and gd.TreeTier[tid]) or 1
            else
                local _, tier = oreDisplayName(inst)
                nodeTier = tier
            end
            local okCan, allowed = pcall(gd.CanGather, myTier, nodeTier)
            if okCan and allowed == false then
                local needToolTier = math.max(1, nodeTier - 1)
                local toolLabel = (kind == "Tree") and "Axe" or "Pickaxe"
                return false, ("Need Tier %d+ %s (now Tier %d)"):format(needToolTier, toolLabel, myTier)
            end
            return true, nil
        end
        return true, nil
    end

    -- Underground gather/mining removed; ensure no stale Gather owner remains on cleanup.
    if type(ClientCtx.regCleanup) == "function" then
        ClientCtx.regCleanup(function()
            if type(ClientCtx.setSwimHold) == "function" then pcall(ClientCtx.setSwimHold, "Gather", false) end
            if type(ClientCtx.setPhysicsHold) == "function" then pcall(ClientCtx.setPhysicsHold, "Gather", false) end
            if type(ClientCtx.setNoclipOwner) == "function" then pcall(ClientCtx.setNoclipOwner, "Gather", false) end
        end)
    end

    local function findAggressiveHiveBees()
        local out = {}
        local hrp = getHRP()
        local myPos = hrp and hrp.Position
        local myUid = LocalPlayer and LocalPlayer.UserId
        if not myPos then return out end

        for _, m in ipairs(getAllMobs(140)) do
            local mt = tostring(m:GetAttribute("MobType") or m:GetAttribute("NPCType") or ""):lower()
            if mt == "bee" or m.Name:lower():find("^bee_") then
                local owner = m:GetAttribute("BeeOwner")
                local p = getModelPos(m)
                if p and ((myUid and owner == myUid) or (p - myPos).Magnitude <= 75) then
                    table.insert(out, { mob = m, dist = (p - myPos).Magnitude })
                end
            end
        end
        table.sort(out, function(a, b) return a.dist < b.dist end)
        return out
    end

    local function clearHiveBeesIfAny(waitSpawnSecs)
        if (waitSpawnSecs or 0) > 0 then
            local tWait = os.clock()
            while isAliveEpoch() and S.gather.enabled and not isGuardPaused() and (os.clock() - tWait) < waitSpawnSecs do
                if #findAggressiveHiveBees() > 0 then break end
                task.wait(0.08)
            end
        end

        local startAt = os.clock()
        local killed = 0
        while isAliveEpoch() and S.gather.enabled and not isGuardPaused() and (os.clock() - startAt) < 16 do
            local list = findAggressiveHiveBees()
            local first = list[1]
            if not first then break end
            local bee = first.mob
            QS.gatherStatus = ("Killing Bee (%d left)"):format(#list)
            local beeStart = os.clock()
            while isAliveEpoch() and S.gather.enabled and not isGuardPaused() and isMobAlive(bee) and (os.clock() - beeStart) < 10 do
                if type(ClientCtx.burstAttackTarget) == "function" then
                    ClientCtx.burstAttackTarget(bee)
                elseif type(ClientCtx.stepCombatAgainst) == "function" then
                    ClientCtx.stepCombatAgainst(bee)
                end
                task.wait(0.12)
            end
            if not isMobAlive(bee) then
                killed = killed + 1
            end
        end
        if killed > 0 or (ClientCtx.Combat and ClientCtx.Combat.holdTarget ~= nil) then
            if not S.farm.enabled and not S.quests.autoStoryQuest and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
        end
        return killed
    end

    local RESOURCE_ZONE_ANCHORS = {
        Oak = { Vector3.new(1704, -75, 136), Vector3.new(1500, -80, 120) },
        Pine = { Vector3.new(1304, -74, 237), Vector3.new(1103, 52, 623) },
        Elderwood = { Vector3.new(-750, 86, -400), Vector3.new(-120, 80, 1540) },
        Ancient = { Vector3.new(-1291, 88, -1120), Vector3.new(-1020, 80, -1750) },
        Rock = { Vector3.new(1940, -72, 84) },
        ["Copper Ore"] = { Vector3.new(1807, -76, -447), Vector3.new(1860, -82, -490) },
        ["Iron Ore"] = { Vector3.new(1274, -70, -72), Vector3.new(1135, -86, -595), Vector3.new(1400, 55, 950) },
        ["Silver Ore"] = { Vector3.new(-270, 54, 1905), Vector3.new(1462, -48, -224) },
        ["Mithril Ore"] = { Vector3.new(-1080, 77, -225), Vector3.new(-1000, 77, 640), Vector3.new(-240, 60, 1884) },
        -- Verified live: all Ores use PersistentPerPlayer; Bonegrave & HydraLair have 0 ore spawners.
        -- Real non-honeypot EldriteOre spawns in Glimmerdeep Cavern (honeypots are filtered by checkAndBlacklistHoneypot).
        ["Eldrite Ore"] = { Vector3.new(-1080, 77, -225) },
        Moss            = { Vector3.new(1768, -64, 324), Vector3.new(1367, -85, 104) },
        Cotton          = { Vector3.new(1450, -78, 70), Vector3.new(970, -88, 85) },
        Vitalcap        = { Vector3.new(1504, -81, -63), Vector3.new(1686, 54, 849) },
        Honeycomb       = { Vector3.new(1915, -83, 121), Vector3.new(1760, -81, -45) },
        Pineroot        = { Vector3.new(1007, 50, 667), Vector3.new(1640, 66, 998) },
        Glowcap         = { Vector3.new(1431, 52, -468), Vector3.new(1300, 15, -800) },
        Emberthorn      = { Vector3.new(-276, 92, 877), Vector3.new(-200, 80, 1300) },
    }
    local lastTierWarnAt = 0
    local gatherAnchorIdx = 0
    local lastGatherAnchorHopAt = 0

    local MINE_AREA_PRESETS = {
        ["Glimmerdeep Cavern"]     = { pos = Vector3.new(-1080, 77, -225), radius = 220, indoor = true },
        ["Glimmerdeep + Gloomfen"] = {
            pos = Vector3.new(-1080, 77, -225),
            radius = 220,
            indoor = true,
            zones = {
                { pos = Vector3.new(-1080, 77, -225), radius = 220, indoor = true },
                { pos = Vector3.new(-1000, 77, 640),  radius = 180, indoor = false },
            },
        },
        ["Silvervein Mine"]        = { pos = Vector3.new(-270, 54, 1905),  radius = 220, indoor = true },
        ["Goblin Warrens"]         = { pos = Vector3.new(1135, -88, -595), radius = 280, indoor = false },
        ["Hearthvale East"]        = { pos = Vector3.new(1860, -83, -490), radius = 220, indoor = false },
        ["Gloomfen North"]         = { pos = Vector3.new(-1000, 77, 640),  radius = 180, indoor = false },
        ["Fangwood Ridge"]         = { pos = Vector3.new(1920, 48, 1650),  radius = 450, indoor = false },
        ["Hearthvale"]             = { pos = Vector3.new(1511, -60, 83),   radius = 450, indoor = false },
    }

    function ClientCtx.setMineAnchorFromCurrent()
        local hrp = getHRP()
        if not hrp then return nil end
        S.gather.mineAnchorPos = hrp.Position
        return hrp.Position
    end

    local function getMineAreaConstraint()
        local area = tostring((S.gather and S.gather.mineArea) or "All Areas")
        if area == "" or area == "All Areas" then
            return nil, nil, nil, false, nil
        end
        local rad = math.max(50, tonumber(S.gather.mineAreaRadius) or 220)
        if area == "Current Area" then
            if typeof(S.gather.mineAnchorPos) ~= "Vector3" then
                local hrp = getHRP()
                if hrp then S.gather.mineAnchorPos = hrp.Position end
            end
            if typeof(S.gather.mineAnchorPos) ~= "Vector3" then
                return nil, nil, nil, false, nil
            end
            return S.gather.mineAnchorPos, rad, "Current Area", true, nil
        end
        local preset = MINE_AREA_PRESETS[area]
        if not preset then return nil, nil, nil, false, nil end
        return preset.pos, rad, area, preset.indoor == true, preset.zones
    end

    local function isPosWithinMineArea(pos, mineAreaPos, mineAreaRad, mineAreaZones)
        if mineAreaZones then
            for _, z in ipairs(mineAreaZones) do
                local zRad = math.max(mineAreaRad, tonumber(z.radius) or 180)
                if (pos - z.pos).Magnitude <= zRad then
                    return true
                end
            end
            return false
        end
        return (pos - mineAreaPos).Magnitude <= mineAreaRad
    end

    local function collectGatherTargets(ignoreScanRange)
        local myPos = getHRP() and getHRP().Position
        if not myPos then return {}, nil end
        local maxD = ignoreScanRange and math.huge or (tonumber(S.gather.scanRange) or 1500)
        local mineAreaPos, mineAreaRad, _, _, mineAreaZones = getMineAreaConstraint()
        local now = os.clock()
        local list = {}
        local skipReason = nil

        local function pushNode(inst, kind, pp, isHoldResource, priorityBonus)
            if checkAndBlacklistHoneypot(inst, pp) then return end
            if (gatherBlacklist[inst] or 0) > now then return end
            local pos = getPromptWorldPos(pp, inst)
            if not pos then return end
            local d = (pos - myPos).Magnitude
            if kind == "Ore" and mineAreaPos ~= nil then
                if not isPosWithinMineArea(pos, mineAreaPos, mineAreaRad, mineAreaZones) then return end
            elseif d > maxD then
                return
            end

            local allowed, reason = canGatherNode(kind, inst)
            if not allowed then
                skipReason = skipReason or reason
                return
            end

            local score = d + (priorityBonus or 0)
            -- Strongly favor finishing clusters within 120 studs instead of cross-map ping-pong
            if d <= 120 then
                score = score - 90
            end
            -- Prefer partially damaged nodes so we finish them instead of abandoning
            local hp = tonumber(inst:GetAttribute("Health"))
            if isHoldResource and hp and hp > 0 and hp <= 25 then
                score = score - 25
            end
            table.insert(list, {
                inst = inst,
                kind = kind,
                pos = pos,
                dist = d,
                score = score,
                prompt = pp,
                isHold = isHoldResource,
            })
        end

        if S.gather.harvestEnabled and S.gather.relicsDrops then
            for _, folderName in ipairs({ "RelicSpawns", "RaidSatchelDrops" }) do
                local f = Workspace:FindFirstChild(folderName)
                if f then
                    for _, item in ipairs(f:GetChildren()) do
                        local pp = findPromptIn(item)
                        if (pp and pp.Enabled) or item:IsA("BasePart") then
                            pushNode(item, folderName, pp, false, -350)
                        end
                    end
                end
            end
        end

        if S.gather.harvestEnabled and S.gather.coinChests then
            local decor = Workspace:FindFirstChild("EldforgeAddonsDecor")
            local chests = decor and decor:FindFirstChild("GoblinCoinChests")
            if chests then
                local srvNow = Workspace:GetServerTimeNow()
                for _, ch in ipairs(chests:GetChildren()) do
                    local readyAt = tonumber(ch:GetAttribute("ChestReadyAt")) or 0
                    if readyAt <= srvNow then
                        local pp = findPromptIn(ch)
                        if pp and pp.Enabled then
                            pushNode(ch, "CoinChest", pp, false, -140)
                        end
                    end
                end
            end
        end

        if S.gather.harvestEnabled and S.gather.herbs then
            local hf = Workspace:FindFirstChild("HerbNodes")
            if hf then
                for _, node in ipairs(hf:GetChildren()) do
                    local pp = findPromptIn(node)
                    if pp and pp.Enabled then
                        pushNode(node, "Herb", pp, false, -45)
                    end
                end
            end
        end

        local spawners = Workspace:FindFirstChild("Spawners")
        local res = spawners and spawners:FindFirstChild("Resources")
        if res then
            if S.gather.mineEnabled then
                local ores = res:FindFirstChild("Ores")
                if ores then
                    for _, ore in ipairs(ores:GetChildren()) do
                        local hp = tonumber(ore:GetAttribute("Health"))
                        if not hp or hp > 0 then
                            local pp = findPromptIn(ore)
                            if pp and pp.Enabled then
                                pushNode(ore, "Ore", pp, true, -10)
                            end
                        end
                    end
                end
            end
            if S.gather.chopEnabled then
                local trees = res:FindFirstChild("Trees")
                if trees then
                    for _, tr in ipairs(trees:GetChildren()) do
                        local hp = tonumber(tr:GetAttribute("Health"))
                        if not hp or hp > 0 then
                            local pp = findPromptIn(tr)
                            if pp and pp.Enabled then
                                pushNode(tr, "Tree", pp, true, 0)
                            end
                        end
                    end
                end
            end
        end

        table.sort(list, function(a, b) return a.score < b.score end)
        return list, skipReason
    end

    local function getTreeGatherParts(target)
        if target._treeParts then return target._treeParts end
        local parts = {}
        if target.inst:IsA("BasePart") then parts[1] = target.inst end
        for _, part in ipairs(target.inst:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then parts[#parts + 1] = part end
        end
        target._treeParts = parts
        return parts
    end

    local function treeBodyPadding()
        local root = getHRP()
        local size = root and root.Size
        return size and math.max(2.25, math.max(size.X,size.Y,size.Z)*0.5+0.75) or 2.25
    end

    local function isTreeGatherPositionClear(target, position)
        local pad = treeBodyPadding()
        for _, part in ipairs(getTreeGatherParts(target)) do
            if part.Parent and part.CanCollide then
                local p = part.CFrame:PointToObjectSpace(position)
                local half = part.Size * 0.5
                if math.abs(p.X) <= half.X + pad and math.abs(p.Y) <= half.Y + pad and math.abs(p.Z) <= half.Z + pad then return false end
            end
        end
        return true
    end

    local function treeStandDistance(target, promptPos, direction, y, preferred)
        local intervals = {}
        local pad = treeBodyPadding()
        for _, part in ipairs(getTreeGatherParts(target)) do
            if part.Parent and part.CanCollide then
                local o = part.CFrame:PointToObjectSpace(Vector3.new(promptPos.X,y,promptPos.Z))
                local d = part.CFrame:VectorToObjectSpace(direction)
                local half = part.Size * 0.5
                local enter, leave, intersects = -math.huge, math.huge, true
                for _, axis in ipairs({"X","Y","Z"}) do
                    local extent = half[axis] + pad
                    if math.abs(d[axis]) < 1e-8 then
                        if math.abs(o[axis]) > extent then intersects = false; break end
                    else
                        local a,b = (-extent-o[axis])/d[axis], (extent-o[axis])/d[axis]
                        if a > b then a,b=b,a end
                        enter,leave = math.max(enter,a),math.min(leave,b)
                        if enter > leave then intersects = false; break end
                    end
                end
                if intersects and leave >= 0 then intervals[#intervals+1] = {enter,leave} end
            end
        end
        table.sort(intervals,function(a,b)return a[1]<b[1]end)
        local distance = preferred
        for _, interval in ipairs(intervals) do
            if distance >= interval[1]-1e-5 and distance <= interval[2]+1e-5 then distance = interval[2]+0.2 end
        end
        return distance
    end

    local function computeTreeGatherStandCF(target, promptPos, maxAct, preferred)
        local root = getHRP()
        local toward = root and Vector3.new(root.Position.X-promptPos.X,0,root.Position.Z-promptPos.Z) or Vector3.new(0,0,1)
        if toward.Magnitude < 0.05 then toward = Vector3.new(0,0,1) end
        toward = toward.Unit
        local cached = target._treeStandCF
        if cached and (cached.Position-promptPos).Magnitude <= maxAct-0.6 and isTreeGatherPositionClear(target,cached.Position) then
            local offset = cached.Position-promptPos
            if offset.X*toward.X+offset.Z*toward.Z > 0 then return cached end
        end
        local hum = type(ClientCtx.getHum)=="function" and ClientCtx.getHum() or nil
        local groundOffset = math.max(3,(hum and hum.HipHeight or 0)+(root and root.Size and root.Size.Y*0.5 or 1))
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = {getChar(),target.inst}
        rp.RespectCanCollide = true
        local function groundY(x,z)
            -- Never stand on the tree's own roots, branches or canopy.
            local hit = Workspace:Raycast(Vector3.new(x,promptPos.Y+12,z),Vector3.new(0,-1200,0),rp)
            if hit and hit.Normal.Y >= 0.45 then return hit.Position.Y+groundOffset end
            return nil
        end
        local best,bestScore
        for i=0,7 do
            local angle = i*math.pi/4
            local c,s = math.cos(angle),math.sin(angle)
            local dir = Vector3.new(toward.X*c-toward.Z*s,0,toward.X*s+toward.Z*c)
            local distance,y = preferred,nil
            for _=1,3 do
                y = groundY(promptPos.X+dir.X*distance,promptPos.Z+dir.Z*distance)
                if not y then break end
                local nextDistance = treeStandDistance(target,promptPos,dir,y,preferred)
                if math.abs(nextDistance-distance)<0.05 then distance=nextDistance;break end
                distance = nextDistance
            end
            if y then
                y = groundY(promptPos.X+dir.X*distance,promptPos.Z+dir.Z*distance)
                if y then
                    local position = Vector3.new(promptPos.X+dir.X*distance,y,promptPos.Z+dir.Z*distance)
                    if (position-promptPos).Magnitude <= maxAct-0.8 and isTreeGatherPositionClear(target,position) then
                        local score = root and (position-root.Position).Magnitude or distance
                        if not bestScore or score<bestScore then
                            best,bestScore = CFrame.lookAt(position,Vector3.new(promptPos.X,y,promptPos.Z)),score
                        end
                    end
                end
            end
        end
        target._treeStandCF = best
        return best
    end

    local function getGatherStandingClearance()
        local hum = getHum()
        local root = getHRP()
        if hum and root then
            local isR6 = Enum and Enum.HumanoidRigType and hum.RigType == Enum.HumanoidRigType.R6
            if isR6 then return 3.0 end
            local hh = tonumber(hum.HipHeight) or 2.0
            local halfY = (root.Size and root.Size.Y or 2.0) * 0.5
            return math.clamp(hh + halfY, 2.6, 4.2)
        end
        return 3.0
    end

    local function buildGatherRayParams(ignoreInst)
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        local excl = {}
        local char = getChar()
        if char then table.insert(excl, char) end
        if ignoreInst then table.insert(excl, ignoreInst) end
        for _, folderName in ipairs({ "Mobs", "Characters", "Visuals", "EldforgeAddonsFX", "_MobFx" }) do
            local f = Workspace:FindFirstChild(folderName)
            if f then table.insert(excl, f) end
        end
        rp.FilterDescendantsInstances = excl
        return rp
    end

    -- Cave-safe local floor resolver: raycasts locally near refY so indoor caverns/mines
    -- (Glimmerdeep Cavern, Silvervein Mine, etc.) never snap onto the mountain roof above Y=350.
    local function resolveLocalGatherFloorY(x, z, refY, rp)
        local clearance = getGatherStandingClearance()
        for _, lift in ipairs({ 5.5, 2.5 }) do
            local hit = Workspace:Raycast(Vector3.new(x, refY + lift, z), Vector3.new(0, -(lift + 12), 0), rp)
            if hit and hit.Instance and hit.Instance.CanCollide then
                local gy = hit.Position.Y + clearance
                if gy >= (refY - 7.5) and gy <= (refY + 6.0) then
                    return gy, hit.Position.Y
                end
            end
        end
        return nil, nil
    end

    local GATHER_ANGLE_OFFSETS = {
        0,
        math.rad(45), math.rad(-45),
        math.rad(90), math.rad(-90),
        math.rad(135), math.rad(-135),
        math.rad(180),
    }

    local function computeGatherStandCF(target)
        local pp = target.prompt
        local maxAct = (pp and pp.MaxActivationDistance) or 8
        local safeDist = math.clamp(maxAct * 0.55, 2.6, 4.8)
        local p = getPromptWorldPos(pp, target.inst) or target.pos
        if target.kind == "Tree" then
            return computeTreeGatherStandCF(target, p, maxAct, safeDist)
        end
        local hrp = getHRP()
        local baseDir = hrp and Vector3.new(hrp.Position.X - p.X, 0, hrp.Position.Z - p.Z) or Vector3.new(0, 0, 1)
        if baseDir.Magnitude < 0.05 then baseDir = Vector3.new(0, 0, 1) end
        baseDir = baseDir.Unit

        local rp = buildGatherRayParams(target.inst)
        local probeOrigin = Vector3.new(p.X, p.Y + 1.5, p.Z)
        local fallbackStand = nil
        local blockedCount = 0

        for _, ang in ipairs(GATHER_ANGLE_OFFSETS) do
            local c, s = math.cos(ang), math.sin(ang)
            local dir = Vector3.new(baseDir.X * c - baseDir.Z * s, 0, baseDir.X * s + baseDir.Z * c)
            local candXZ = p + dir * safeDist
            -- Reject positions embedded behind or inside a cave wall / solid rock
            local wallRay = Workspace:Raycast(probeOrigin, Vector3.new(dir.X * (safeDist + 1.2), 0, dir.Z * (safeDist + 1.2)), rp)
            local blocked = wallRay and wallRay.Instance and wallRay.Instance.CanCollide and wallRay.Distance < (safeDist + 0.6)
            if blocked then blockedCount = blockedCount + 1 end
            local gy = resolveLocalGatherFloorY(candXZ.X, candXZ.Z, p.Y, rp)
            if gy then
                local standPos = Vector3.new(candXZ.X, gy, candXZ.Z)
                if (standPos - p).Magnitude <= (maxAct - 0.5) then
                    local standCF = CFrame.lookAt(standPos, Vector3.new(p.X, gy, p.Z))
                    if not blocked then
                        -- Confirm headroom at standing spot is clear of low cave walls/ledges
                        local headHit = Workspace:Raycast(Vector3.new(standPos.X, gy - 1.5, standPos.Z), Vector3.new(0, 3.2, 0), rp)
                        if not (headHit and headHit.Instance and headHit.Instance.CanCollide) then
                            return standCF
                        end
                    end
                    if not fallbackStand then fallbackStand = standCF end
                end
            end
        end

        if fallbackStand then return fallbackStand end
        -- If an ore is completely sealed inside collidable rock in all 8 directions, refuse to enter it.
        if target.kind == "Ore" and blockedCount >= #GATHER_ANGLE_OFFSETS then
            return nil
        end
        local localY = resolveLocalGatherFloorY(p.X, p.Z, p.Y, rp) or (p.Y + 1.5)
        local fallbackPos = Vector3.new(p.X + baseDir.X * 2.2, localY, p.Z + baseDir.Z * 2.2)
        return CFrame.lookAt(fallbackPos, Vector3.new(p.X, localY, p.Z))
    end
    ClientCtx.computeGatherStandCF = computeGatherStandCF
    ClientCtx.isTreeGatherPositionClear = isTreeGatherPositionClear
    ClientCtx.getBestGatherToolTier = getBestGatherToolTier

    -- ========================================================================
    -- AUTO UPGRADE MINING / CHOPPING TOOLS (1-CLICK END-TO-END AUTOMATION)
    -- Verified against RojoShared.GatherData, RojoShared.CraftingExtra,
    -- RojoClient.Smelting, CraftingController & InventoryController.
    -- ========================================================================
    local runToolUpgradeStep
    do
        local TOOL_TIERS = {
            { tier = 1, metal = "Copper",  level = 5,  pickUid = "copper_pickaxe",  axeUid = "copper_axe",  pickIng = { { id = "copper_bar", n = 2 }, { id = "oak_log", n = 1 } },                           axeIng = { { id = "copper_bar", n = 2 }, { id = "oak_log", n = 2 } } },
            { tier = 2, metal = "Iron",    level = 12, pickUid = "iron_pickaxe",    axeUid = "iron_axe",    pickIng = { { id = "iron_bar", n = 2 }, { id = "pine_log", n = 1 } },                            axeIng = { { id = "iron_bar", n = 2 }, { id = "pine_log", n = 2 } } },
            { tier = 3, metal = "Silver",  level = 20, pickUid = "silver_pickaxe",  axeUid = "silver_axe",  pickIng = { { id = "silver_bar", n = 2 }, { id = "elderwood_log", n = 1 } },                     axeIng = { { id = "silver_bar", n = 2 }, { id = "elderwood_log", n = 2 } } },
            { tier = 4, metal = "Mithril", level = 30, pickUid = "mithril_pickaxe", axeUid = "mithril_axe", pickIng = { { id = "mithril_bar", n = 2 }, { id = "ancientwood_log", n = 1 } },                  axeIng = { { id = "mithril_bar", n = 2 }, { id = "ancientwood_log", n = 2 } } },
            { tier = 5, metal = "Eldrite", level = 40, pickUid = "eldrite_pickaxe", axeUid = "eldrite_axe", pickIng = { { id = "eldrite_bar", n = 2 }, { id = "ancientwood_log", n = 1 }, { id = "gold_bar", n = 1 } }, axeIng = { { id = "eldrite_bar", n = 2 }, { id = "ancientwood_log", n = 2 }, { id = "gold_bar", n = 1 } } },
        }
        local BAR_SMELT_MAP = {
            copper_bar  = { oreId = "copper_ore",  oreCount = 2, oreName = "Copper Ore",  oreTier = 1, time = 1.2 },
            iron_bar    = { oreId = "iron_ore",    oreCount = 2, oreName = "Iron Ore",    oreTier = 2, time = 1.4 },
            silver_bar  = { oreId = "silver_ore",  oreCount = 2, oreName = "Silver Ore",  oreTier = 3, time = 1.6 },
            mithril_bar = { oreId = "mithril_ore", oreCount = 2, oreName = "Mithril Ore", oreTier = 4, time = 1.8 },
            eldrite_bar = { oreId = "eldrite_ore", oreCount = 2, oreName = "Eldrite Ore", oreTier = 5, time = 2.0 },
            gold_bar    = { oreId = "gold_nugget", oreCount = 3, oreName = "Eldrite Ore", oreTier = 5, time = 2.0 },
        }
        local LOG_TREE_MAP = {
            oak_log         = { treeCat = "Oak",       treeTier = 1 },
            pine_log        = { treeCat = "Pine",      treeTier = 2 },
            elderwood_log   = { treeCat = "Elderwood", treeTier = 3 },
            ancientwood_log = { treeCat = "Ancient",   treeTier = 4 },
        }
        local INDOOR_UPGRADE_ORES = { ["Mithril Ore"] = true, ["Silver Ore"] = true, ["Eldrite Ore"] = true }
        local HEARTHVALE_FURNACE_POS = Vector3.new(1742, -78, 233)
        local ELDERBOUGH_FURNACE_POS = Vector3.new(-1513, 738, -185)
        local SUTZ_FORGE_POS         = Vector3.new(1757, -79, 218)
        local upgradeAnchorIdx = 0

        local function readLiveToolTiers()
            local gd = getGatherData()
            if type(gd) == "table" and type(gd.Tools) == "table" then
                for _, t in ipairs(gd.Tools) do
                    local tierNum = tonumber(t.Tier)
                    if tierNum and TOOL_TIERS[tierNum] and tonumber(t.Level) then
                        TOOL_TIERS[tierNum].level = tonumber(t.Level)
                    end
                end
            end
            return TOOL_TIERS
        end

        local function readInventorySnapshot()
            local invCounts, ownedTools = {}, {}
            local pd = getPlayerDataFolder()
            local inv = pd and pd:FindFirstChild("Inventory")
            if inv then
                for _, ch in ipairs(inv:GetChildren()) do
                    local uidV = ch:FindFirstChild("uid")
                    if uidV and uidV:IsA("StringValue") and uidV.Value ~= "" then
                        local uid = uidV.Value
                        local qtyV = ch:FindFirstChild("quantity")
                        local qty = (qtyV and (qtyV:IsA("NumberValue") or qtyV:IsA("IntValue"))) and tonumber(qtyV.Value) or 1
                        invCounts[uid] = (invCounts[uid] or 0) + qty
                        local instV = ch:FindFirstChild("instanceID")
                        local instId = (instV and instV:IsA("StringValue") and instV.Value ~= "") and instV.Value or ch.Name
                        local isEqV = ch:FindFirstChild("isEquip")
                        local isEq = (isEqV and isEqV:IsA("BoolValue") and isEqV.Value == true) or false
                        if uid:find("_pickaxe", 1, true) or uid:find("_axe", 1, true) then
                            local prev = ownedTools[uid]
                            if (not prev) or (isEq and not prev.isEquip) then
                                ownedTools[uid] = { instanceID = instId, isEquip = isEq }
                            end
                        end
                    end
                end
            end
            return invCounts, ownedTools
        end

        local function hasAllIngredients(ingList, invCounts)
            for _, ing in ipairs(ingList) do
                if (invCounts[ing.id] or 0) < ing.n then
                    return false
                end
            end
            return true
        end

        -- Pure deterministic planner (exported as ClientCtx.computeToolUpgradePlan for verification).
        local function computeToolUpgradePlan(st)
            local tiers = readLiveToolTiers()
            local playerLevel = tonumber(st.playerLevel) or 1
            local scope = tostring(st.scope or "Both (Pickaxe + Axe)")
            local wantPick = (scope ~= "Axe Only")
            local wantAxe  = (scope ~= "Pickaxe Only")
            local curPick  = math.max(0, tonumber(st.equippedPickTier) or 0)
            local curAxe   = math.max(0, tonumber(st.equippedAxeTier) or 0)
            local owned    = type(st.ownedTools) == "table" and st.ownedTools or {}
            local inv      = type(st.invCounts) == "table" and st.invCounts or {}

            local goalTier = 0
            for _, t in ipairs(tiers) do
                if t.level <= playerLevel and t.tier > goalTier then
                    goalTier = t.tier
                end
            end
            if goalTier <= 0 then
                return {
                    action = "DONE",
                    goalTier = 0,
                    reason = ("Need Lv.%d+ for Copper tools (now Lv.%d)"):format(tiers[1].level, playerLevel),
                }
            end

            -- Step 0: Always equip any owned higher-tier usable tool first (saves redundant crafting!).
            for tierIdx = goalTier, 1, -1 do
                local t = tiers[tierIdx]
                if t then
                    if tierIdx > curPick and owned[t.pickUid] then
                        return { action = "EQUIP", kind = "Pickaxe", uid = t.pickUid, instanceID = owned[t.pickUid].instanceID, tier = tierIdx, metal = t.metal }
                    end
                    if tierIdx > curAxe and owned[t.axeUid] then
                        return { action = "EQUIP", kind = "Axe", uid = t.axeUid, instanceID = owned[t.axeUid].instanceID, tier = tierIdx, metal = t.metal }
                    end
                end
            end

            local pickDone = (not wantPick) or (curPick >= goalTier)
            local axeDone  = (not wantAxe) or (curAxe >= goalTier)
            if pickDone and axeDone then
                local gMeta = tiers[goalTier]
                local nextMeta = tiers[goalTier + 1]
                local nextHint = nextMeta and (" · next: " .. nextMeta.metal .. " @ Lv." .. tostring(nextMeta.level)) or " · MAX"
                return {
                    action = "DONE",
                    goalTier = goalTier,
                    reason = ("Max for Lv.%d (%s T%d%s)"):format(playerLevel, gMeta and gMeta.metal or "?", goalTier, nextHint),
                }
            end

            local function resolveStep(targetTier, needPick, needAxe, depth)
                local t = tiers[targetTier]
                if not t then
                    return { action = "DONE", goalTier = goalTier, reason = "Invalid tool tier" }
                end
                needPick = needPick and (curPick < targetTier) and (owned[t.pickUid] == nil)
                needAxe  = needAxe  and (curAxe  < targetTier) and (owned[t.axeUid]  == nil)
                if not needPick and not needAxe then
                    return { action = "DONE", goalTier = goalTier, reason = "Tools already owned" }
                end

                -- 1. If we already have all ingredients to craft either tool right now, craft immediately!
                if needPick and hasAllIngredients(t.pickIng, inv) then
                    return { action = "CRAFT", kind = "Pickaxe", uid = t.pickUid, tier = targetTier, metal = t.metal, label = t.metal .. " Pickaxe" }
                end
                if needAxe and hasAllIngredients(t.axeIng, inv) then
                    return { action = "CRAFT", kind = "Axe", uid = t.axeUid, tier = targetTier, metal = t.metal, label = t.metal .. " Axe" }
                end

                -- 2. Aggregate combined batch requirements for this tier (so 1 gather/smelt trip covers both tools).
                local combinedReq = {}
                local order = {}
                local function addIngs(list)
                    for _, ing in ipairs(list) do
                        if combinedReq[ing.id] == nil then
                            combinedReq[ing.id] = 0
                            table.insert(order, ing.id)
                        end
                        combinedReq[ing.id] = combinedReq[ing.id] + ing.n
                    end
                end
                if needPick then addIngs(t.pickIng) end
                if needAxe  then addIngs(t.axeIng)  end

                -- 3. Check if any missing raw material requires upgrading Pickaxe/Axe to a prerequisite tier first.
                local reqPickPrereq, reqAxePrereq = 0, 0
                for _, itemId in ipairs(order) do
                    local reqAmt = combinedReq[itemId]
                    local haveAmt = inv[itemId] or 0
                    if haveAmt < reqAmt then
                        local sm = BAR_SMELT_MAP[itemId]
                        local tm = LOG_TREE_MAP[itemId]
                        if sm then
                            local needBars = reqAmt - haveAmt
                            local needRaw = needBars * sm.oreCount
                            local haveRaw = inv[sm.oreId] or 0
                            if haveRaw < needRaw then
                                local needPickTier = math.max(0, sm.oreTier - 1)
                                if curPick < needPickTier and needPickTier > reqPickPrereq then
                                    reqPickPrereq = needPickTier
                                end
                            end
                        elseif tm then
                            local needAxeTier = math.max(0, tm.treeTier - 1)
                            if curAxe < needAxeTier and needAxeTier > reqAxePrereq then
                                reqAxePrereq = needAxeTier
                            end
                        end
                    end
                end

                if depth < 6 and (reqPickPrereq > 0 or reqAxePrereq > 0) then
                    if reqPickPrereq > 0 and reqAxePrereq > 0 and reqPickPrereq == reqAxePrereq then
                        return resolveStep(reqPickPrereq, true, true, depth + 1)
                    elseif reqPickPrereq > 0 and (reqAxePrereq == 0 or reqPickPrereq <= reqAxePrereq) then
                        return resolveStep(reqPickPrereq, true, false, depth + 1)
                    else
                        return resolveStep(reqAxePrereq, false, true, depth + 1)
                    end
                end

                -- 4. Gather all missing raw ores & logs first so we only visit the furnace once per tier!
                for _, itemId in ipairs(order) do
                    local reqAmt = combinedReq[itemId]
                    local haveAmt = inv[itemId] or 0
                    if haveAmt < reqAmt then
                        local sm = BAR_SMELT_MAP[itemId]
                        if sm then
                            local needBars = reqAmt - haveAmt
                            local needRaw = needBars * sm.oreCount
                            local haveRaw = inv[sm.oreId] or 0
                            if haveRaw < needRaw then
                                return {
                                    action = "MINE",
                                    oreName = sm.oreName,
                                    rawId = sm.oreId,
                                    haveRaw = haveRaw,
                                    needRaw = needRaw,
                                    forTier = targetTier,
                                    forMetal = t.metal,
                                }
                            end
                        end
                    end
                end
                for _, itemId in ipairs(order) do
                    local reqAmt = combinedReq[itemId]
                    local haveAmt = inv[itemId] or 0
                    if haveAmt < reqAmt then
                        local tm = LOG_TREE_MAP[itemId]
                        if tm then
                            return {
                                action = "CHOP",
                                treeCat = tm.treeCat,
                                rawId = itemId,
                                haveRaw = haveAmt,
                                needRaw = reqAmt,
                                forTier = targetTier,
                                forMetal = t.metal,
                            }
                        end
                    end
                end

                -- 5. All raw materials ready -> smelt the missing bars in batch!
                for _, itemId in ipairs(order) do
                    local reqAmt = combinedReq[itemId]
                    local haveAmt = inv[itemId] or 0
                    if haveAmt < reqAmt then
                        local sm = BAR_SMELT_MAP[itemId]
                        if sm then
                            local needBars = reqAmt - haveAmt
                            local canSmelt = math.floor((inv[sm.oreId] or 0) / sm.oreCount)
                            local count = math.min(needBars, canSmelt, 20)
                            if count >= 1 then
                                return {
                                    action = "SMELT",
                                    barId = itemId,
                                    count = count,
                                    targetBars = haveAmt + count,
                                    timePerBar = sm.time,
                                    forTier = targetTier,
                                    forMetal = t.metal,
                                }
                            end
                        end
                    end
                end

                return { action = "WAIT", reason = "Rechecking materials" }
            end

            return resolveStep(goalTier, wantPick and curPick < goalTier, wantAxe and curAxe < goalTier, 0)
        end
        ClientCtx.computeToolUpgradePlan = computeToolUpgradePlan

        local function stopAutoUpgrade(reasonText, shouldNotify)
            S.gather.autoUpgradeTools = false
            QS.toolUpgradeStatus = tostring(reasonText or "Done")
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
            if ClientCtx.Toggles and ClientCtx.Toggles.AutoUpgradeTools then
                pcall(function() ClientCtx.Toggles.AutoUpgradeTools:SetValue(false) end)
            end
            if shouldNotify then
                notify("Auto Upgrade Tools", QS.toolUpgradeStatus, 5)
            end
        end

        local function upgradeStillWanted()
            return isAliveEpoch() and S.gather.autoUpgradeTools == true and not isGuardPaused()
        end

        local function equipToolByInstance(plan)
            local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
            if not Events or not Events.Server or type(Events.Server.Fire) ~= "function" then
                QS.toolUpgradeStatus = "Events.Server unavailable"
                task.wait(0.6)
                return false
            end
            QS.toolUpgradeStatus = ("Equipping %s %s (T%d)"):format(plan.metal, plan.kind, plan.tier)
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
            pcall(function()
                Events.Server:Fire("InventoryServer", "Equip", plan.instanceID)
            end)
            local gatherKind = (plan.kind == "Axe") and "Tree" or "Ore"
            local t0 = os.clock()
            while upgradeStillWanted() and (os.clock() - t0) < 3.0 do
                if getBestGatherToolTier(gatherKind) >= plan.tier then
                    notify("Auto Upgrade Tools", ("Equipped %s %s (Tier %d)"):format(plan.metal, plan.kind, plan.tier), 3)
                    return true
                end
                task.wait(0.15)
            end
            return getBestGatherToolTier(gatherKind) >= plan.tier
        end

        local function findReachableFurnace()
            local hrp = getHRP()
            local useElderbough = hrp and hrp.Position.Y >= 650
            local desiredPos = useElderbough and ELDERBOUGH_FURNACE_POS or HEARTHVALE_FURNACE_POS
            local bestPos, bestPP, bestD = desiredPos, nil, math.huge
            local decor = Workspace:FindFirstChild("EldforgeAddonsDecor")
            if decor then
                for _, ch in ipairs(decor:GetChildren()) do
                    if ch.Name == "SmeltingFurnace" then
                        local okP, pv = pcall(function() return ch:GetPivot() end)
                        local p = okP and pv and pv.Position or getModelPos(ch)
                        if p then
                            local isHigh = p.Y >= 650
                            if isHigh == useElderbough then
                                local d = (p - desiredPos).Magnitude
                                if d < bestD then
                                    bestD = d
                                    bestPos = p
                                    bestPP = ch:FindFirstChild("SmeltPrompt", true)
                                end
                            end
                        end
                    end
                end
            end
            return bestPos, bestPP
        end

        local function dismissSmeltAndCraftWindows()
            local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
            if not pg then return end
            local sw = pg:FindFirstChild("SmeltingWindow")
            if sw then pcall(function() sw:Destroy() end) end
            local hud = pg:FindFirstChild("HUD")
            local gp = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("GameplayHUD")
            if gp then
                local cr = gp:FindFirstChild("Crafting")
                if cr and cr:IsA("GuiObject") and cr.Visible then pcall(function() cr.Visible = false end) end
                local dl = gp:FindFirstChild("Dialogue")
                if dl and dl:IsA("GuiObject") and dl.Visible then pcall(function() dl.Visible = false end) end
            end
        end

        local function smeltBarAtFurnace(plan)
            local smeltFn = getAddonRemote("Smelting")
            if not smeltFn or not smeltFn:IsA("RemoteFunction") then
                QS.toolUpgradeStatus = "Smelting remote unavailable"
                task.wait(0.8)
                return false
            end

            local fPos, fPrompt = findReachableFurnace()
            QS.toolUpgradeStatus = ("Going to Furnace -> %dx %s"):format(plan.count, plan.barId)
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus

            local standPos = Vector3.new(fPos.X, fPos.Y + 2, fPos.Z + 4)
            local okMove = moveToCFrame(CFrame.new(standPos), false, upgradeStillWanted)
            if not okMove or not upgradeStillWanted() then return false end

            local hrp = getHRP()
            if not hrp or (hrp.Position - fPos).Magnitude > 13.5 then
                -- Re-center closer to furnace prompt
                local _, freshPP = findReachableFurnace()
                fPrompt = freshPP or fPrompt
                local ppPos = fPrompt and getPromptWorldPos(fPrompt, fPrompt.Parent) or fPos
                moveToCFrame(CFrame.new(ppPos.X, ppPos.Y + 1.5, ppPos.Z + 3), false, upgradeStillWanted)
            end
            hrp = getHRP()
            if not hrp or (hrp.Position - fPos).Magnitude > 13.5 then
                task.wait(0.4)
                return false
            end

            -- Wait if a previous furnace session is still active
            local okInfo, info = pcall(function() return smeltFn:InvokeServer("Info") end)
            if okInfo and type(info) == "table" and info.Session ~= nil then
                QS.toolUpgradeStatus = "Waiting active furnace session..."
                QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                local wt = os.clock()
                while upgradeStillWanted() and (os.clock() - wt) < 15 do
                    local okI2, i2 = pcall(function() return smeltFn:InvokeServer("Info") end)
                    if not okI2 or type(i2) ~= "table" or i2.Session == nil then break end
                    task.wait(0.45)
                end
            end

            QS.toolUpgradeStatus = ("Smelting %dx %s (%s)"):format(plan.count, plan.barId, plan.forMetal)
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus

            local okStart, res = pcall(function() return smeltFn:InvokeServer("Start", plan.barId, plan.count) end)
            if not (okStart and type(res) == "table" and res.Ok) then
                -- Retry once after opening the furnace prompt in case server requires session open
                local _, freshPP = findReachableFurnace()
                if freshPP and freshPP.Enabled then
                    pcall(triggerPrompt, freshPP, 0)
                    task.wait(0.25)
                    dismissSmeltAndCraftWindows()
                    okStart, res = pcall(function() return smeltFn:InvokeServer("Start", plan.barId, plan.count) end)
                end
            end
            if not (okStart and type(res) == "table" and res.Ok) then
                QS.toolUpgradeStatus = "Smelt failed: " .. tostring(type(res) == "table" and res.Msg or "retry")
                QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                task.wait(0.8)
                return false
            end

            -- Stay next to the furnace until all requested bars finish smelting
            local maxWait = math.max(5, plan.count * (tonumber(plan.timePerBar) or 2.0) + 6)
            local t0 = os.clock()
            while upgradeStillWanted() and (os.clock() - t0) < maxWait do
                local countsNow = readInventorySnapshot()
                local barsNow = countsNow[plan.barId] or 0
                QS.toolUpgradeStatus = ("Smelting %s (%d/%d)"):format(plan.barId, barsNow, plan.targetBars)
                QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                if barsNow >= plan.targetBars then break end
                local okChk, chk = pcall(function() return smeltFn:InvokeServer("Info") end)
                if okChk and type(chk) == "table" and chk.Session == nil and (os.clock() - t0) > 1.2 then
                    break
                end
                task.wait(0.4)
            end
            pcall(function() smeltFn:InvokeServer("Close") end)
            dismissSmeltAndCraftWindows()
            return true
        end

        local function craftToolAtForge(plan)
            local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
            if not Events or not Events.Server or type(Events.Server.Fire) ~= "function" then
                QS.toolUpgradeStatus = "Events.Server unavailable"
                task.wait(0.8)
                return false
            end

            QS.toolUpgradeStatus = ("Going to Sutz -> Craft %s"):format(plan.label)
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus

            local arrived = travelToNPC("Sutz the Blacksmith", 12)
            if not arrived and upgradeStillWanted() then
                moveToCFrame(CFrame.new(SUTZ_FORGE_POS.X, SUTZ_FORGE_POS.Y + 2, SUTZ_FORGE_POS.Z + 3), false, upgradeStillWanted)
            end
            if not upgradeStillWanted() then return false end

            QS.toolUpgradeStatus = ("Crafting %s..."):format(plan.label)
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus

            local function fireCraftAndWait()
                pcall(function() Events.Server:Fire("CraftingServer", "Craft", plan.uid) end)
                local wt = os.clock()
                while upgradeStillWanted() and (os.clock() - wt) < 2.8 do
                    local _, ownedNow = readInventorySnapshot()
                    if ownedNow[plan.uid] then return true end
                    task.wait(0.18)
                end
                return false
            end

            if fireCraftAndWait() then
                notify("Auto Upgrade Tools", "Crafted " .. plan.label .. "!", 3)
                return true
            end

            -- Fallback: nudge Sutz TalkPrompt once in case server expects Forge interaction, then retry
            local sutzNpc = select(1, getLiveNpc("Sutz the Blacksmith"))
            local pp = sutzNpc and (findPromptIn(sutzNpc, "TalkPrompt") or findPromptIn(sutzNpc))
            if pp and pp.Enabled then
                pcall(triggerPrompt, pp, 0)
                task.wait(0.25)
            end
            local okCraft = fireCraftAndWait()
            dismissSmeltAndCraftWindows()
            if okCraft then
                notify("Auto Upgrade Tools", "Crafted " .. plan.label .. "!", 3)
            end
            return okCraft
        end

        local function findNearestUpgradeNode(kind, targetName)
            local hrp = getHRP()
            if not hrp then return nil end
            local myPos = hrp.Position
            local spawners = Workspace:FindFirstChild("Spawners")
            local resFolder = spawners and spawners:FindFirstChild("Resources")
            local folder = resFolder and resFolder:FindFirstChild(kind == "Ore" and "Ores" or "Trees")
            if not folder then return nil end

            local now = os.clock()
            local best, bestD = nil, math.huge
            local gd = getGatherData()
            local myTier = getBestGatherToolTier(kind)

            for _, inst in ipairs(folder:GetChildren()) do
                if (gatherBlacklist[inst] or 0) <= now then
                    local matched = (kind == "Ore")
                        and (oreDisplayName(inst) == targetName)
                        or (treeCategoryName(inst) == targetName)
                    if matched then
                        local hp = tonumber(inst:GetAttribute("Health"))
                        if not hp or hp > 0 then
                            local pp = findPromptIn(inst)
                            if pp and pp.Enabled and not checkAndBlacklistHoneypot(inst, pp) then
                                local nodeTier = 0
                                if kind == "Ore" then
                                    local _, t = oreDisplayName(inst)
                                    nodeTier = t
                                else
                                    local tid = tostring(inst:GetAttribute("TreeId") or inst.Name)
                                    nodeTier = tonumber(gd and gd.TreeTier and gd.TreeTier[tid]) or 1
                                end
                                local canMine = (type(gd) ~= "table" or type(gd.CanGather) ~= "function")
                                    or (select(2, pcall(gd.CanGather, myTier, nodeTier)) ~= false)
                                if canMine then
                                    local pos = getPromptWorldPos(pp, inst)
                                    if pos then
                                        local d = (pos - myPos).Magnitude
                                        if d < bestD then
                                            bestD = d
                                            best = { inst = inst, kind = kind, pos = pos, dist = d, prompt = pp, isHold = true }
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            return best
        end

        local function gatherResourceForUpgrade(plan)
            local kind = (plan.action == "MINE") and "Ore" or "Tree"
            local targetName = (kind == "Ore") and plan.oreName or plan.treeCat
            local verb = (kind == "Ore") and "Mining" or "Chopping"

            local target = findNearestUpgradeNode(kind, targetName)
            if not target then
                local anchors = RESOURCE_ZONE_ANCHORS[targetName]
                local hrpCur = getHRP()
                if type(anchors) == "table" and #anchors > 0 and hrpCur then
                    local anchorPos = nil
                    if kind == "Ore" then
                        -- Ores are PersistentPerPlayer; move once to nearest anchor and wait for respawn (no ping-pong)
                        local bestD = math.huge
                        for _, pos in ipairs(anchors) do
                            local d = (hrpCur.Position - pos).Magnitude
                            if d < bestD then
                                bestD = d
                                anchorPos = pos
                            end
                        end
                        if bestD <= 140 then anchorPos = nil end
                    else
                        upgradeAnchorIdx = (upgradeAnchorIdx % #anchors) + 1
                        anchorPos = anchors[upgradeAnchorIdx]
                    end
                    if anchorPos and (hrpCur.Position - anchorPos).Magnitude > 130 then
                        QS.toolUpgradeStatus = ("Seeking %s (%d/%d %s)"):format(targetName, plan.haveRaw, plan.needRaw, plan.rawId)
                        QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                        local isOutdoorMithril = (targetName == "Mithril Ore") and (math.abs(anchorPos.Z - 640) < 60)
                        local isIndoor = (kind == "Ore") and (INDOOR_UPGRADE_ORES[targetName] == true) and not isOutdoorMithril
                        local targetY = isIndoor and (anchorPos.Y + 2) or (findGroundY(anchorPos.X, anchorPos.Z, anchorPos.Y + 40) + 2)
                        moveToCFrame(CFrame.new(anchorPos.X, targetY, anchorPos.Z), false, upgradeStillWanted)
                        task.wait(0.35)
                        return true
                    end
                end
                QS.toolUpgradeStatus = ("Waiting %s respawn (%d/%d)"):format(targetName, plan.haveRaw, plan.needRaw)
                QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                task.wait(0.6)
                return true
            end

            if not S.farm.enabled and not S.quests.autoStoryQuest and type(ClientCtx.clearCombatHold) == "function" then
                ClientCtx.clearCombatHold()
            end
            if checkAndBlacklistHoneypot(target.inst, target.prompt) then
                return true
            end

            local destCF = computeGatherStandCF(target)
            if not destCF then
                gatherBlacklist[target.inst] = os.clock() + 20
                return true
            end

            QS.toolUpgradeStatus = ("%s %s (%d/%d) -> %s"):format(verb, targetName, plan.haveRaw, plan.needRaw, plan.forMetal)
            QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus

            local okMove = moveToCFrame(destCF, false, upgradeStillWanted)
            if not okMove or not upgradeStillWanted() or not target.inst.Parent then
                task.wait(0.15)
                return false
            end

            local livePos = getPromptWorldPos(target.prompt, target.inst)
            local maxAct = (target.prompt and target.prompt.MaxActivationDistance) or 8
            local hrpNow = getHRP()
            local treeOutside = (kind == "Tree")
            if livePos and hrpNow and ((hrpNow.Position - livePos).Magnitude > (maxAct - 0.3)
                or (treeOutside and not isTreeGatherPositionClear(target, hrpNow.Position))) then
                local retryCF = computeGatherStandCF(target)
                if retryCF then
                    moveToCFrame(retryCF, false, upgradeStillWanted)
                end
                hrpNow = getHRP()
                livePos = getPromptWorldPos(target.prompt, target.inst)
                if not retryCF or (livePos and hrpNow and ((hrpNow.Position - livePos).Magnitude > maxAct
                    or (treeOutside and not isTreeGatherPositionClear(target, hrpNow.Position)))) then
                    gatherBlacklist[target.inst] = os.clock() + 15
                    return true
                end
            end

            if target.prompt and target.prompt.Parent and target.prompt.Enabled then
                if checkAndBlacklistHoneypot(target.inst, target.prompt) then return true end
                local pp = target.prompt
                local startHp = tonumber(target.inst:GetAttribute("Health")) or 20
                local lastHp = startHp
                local t0 = os.clock()
                local lastDropAt = t0
                pcall(function() pp:InputHoldBegin() end)
                while upgradeStillWanted() and target.inst.Parent do
                    local hpNow = tonumber(target.inst:GetAttribute("Health"))
                    local now = os.clock()
                    if (hpNow and hpNow <= 0) or not pp.Enabled then break end
                    if hpNow and hpNow < lastHp then
                        lastHp = hpNow
                        lastDropAt = now
                    end
                    QS.toolUpgradeStatus = ("%s %s (%d HP) [%d/%d]"):format(verb, targetName, math.ceil(hpNow or 0), plan.haveRaw, plan.needRaw)
                    QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                    if (now - lastDropAt) > 6.5 or (now - t0) > 55 then
                        if lastHp >= startHp then
                            gatherBlacklist[target.inst] = now + 30
                        end
                        break
                    end
                    local hrp = getHRP()
                    local curPos = getPromptWorldPos(pp, target.inst) or target.pos
                    if hrp and ((hrp.Position - curPos).Magnitude > (maxAct - 0.6)
                        or (treeOutside and not isTreeGatherPositionClear(target, hrp.Position))) then
                        local recoveryCF = computeGatherStandCF(target)
                        if not recoveryCF then gatherBlacklist[target.inst] = now + 20; break end
                        if not moveToCFrame(recoveryCF, false, upgradeStillWanted) then break end
                    end
                    task.wait(0.18)
                end
                pcall(function() pp:InputHoldEnd() end)
                local endHp = tonumber(target.inst:GetAttribute("Health"))
                if not target.inst.Parent or not pp.Enabled or (endHp and endHp < startHp) then
                    QS.nodesGathered = QS.nodesGathered + 1
                else
                    gatherBlacklist[target.inst] = os.clock() + 20
                end
            end
            task.wait(0.2)
            return true
        end

        runToolUpgradeStep = function()
            local invCounts, ownedTools = readInventorySnapshot()
            local plan = computeToolUpgradePlan({
                playerLevel      = tonumber(getStatVal("Level")) or 1,
                scope            = S.gather.upgradeToolScope,
                equippedPickTier = getBestGatherToolTier("Ore"),
                equippedAxeTier  = getBestGatherToolTier("Tree"),
                ownedTools       = ownedTools,
                invCounts        = invCounts,
            })

            if plan.action == "DONE" then
                stopAutoUpgrade(plan.reason, true)
                return
            elseif plan.action == "EQUIP" then
                equipToolByInstance(plan)
            elseif plan.action == "CRAFT" then
                craftToolAtForge(plan)
            elseif plan.action == "SMELT" then
                smeltBarAtFurnace(plan)
            elseif plan.action == "MINE" or plan.action == "CHOP" then
                gatherResourceForUpgrade(plan)
            else
                QS.toolUpgradeStatus = tostring(plan.reason or "Checking...")
                QS.gatherStatus = "Upgrade: " .. QS.toolUpgradeStatus
                task.wait(0.5)
            end
        end
    end

    spawnLoop("AutoGather", function()
        if ClientCtx.IsFreeEdition then
            S.gather.mineEnabled = false
            S.gather.harvestEnabled = false
            S.gather.autoUpgradeTools = false
        end
        S.gather.enabled = (S.gather.mineEnabled == true) or (S.gather.chopEnabled == true) or (S.gather.harvestEnabled == true) or (S.gather.autoUpgradeTools == true)
        if not S.gather.enabled or isGuardPaused() then
            QS.gatherStatus = S.gather.enabled and "Paused" or "Idle"
            if not S.gather.autoUpgradeTools then
                local curUpg = tostring(QS.toolUpgradeStatus or "")
                if curUpg ~= "" and curUpg:sub(1, 3) ~= "Max" and curUpg:sub(1, 7) ~= "Need Lv" then
                    QS.toolUpgradeStatus = "Idle"
                end
            end
            task.wait(0.35)
            return
        end
        if not isLocalAlive() or (type(ClientCtx.isCharacterDeployed) == "function" and not ClientCtx.isCharacterDeployed()) then
            QS.gatherStatus = "Dead / Menu"
            task.wait(0.35)
            return
        end

        -- Kill any angry hive bees chasing us BEFORE chopping trees / mining / moving to next node
        if #findAggressiveHiveBees() > 0 then
            clearHiveBeesIfAny(0)
            task.wait(0.1)
            return
        end

        -- 1-click Auto Upgrade Tools takes clean priority while active so transit never conflicts
        if S.gather.autoUpgradeTools == true and type(runToolUpgradeStep) == "function" then
            runToolUpgradeStep()
            task.wait(0.15)
            return
        end

        local nodes, skipReason = collectGatherTargets(false)
        if #nodes == 0 and not skipReason then
            -- Cross-map fallback: travel even > 1500 studs to reach filtered trees/ores (Pine, Mithril, Eldrite, etc.)
            nodes, skipReason = collectGatherTargets(true)
        end
        local target = nodes[1]
        if not target then
            if skipReason then
                QS.gatherStatus = "Waiting (" .. skipReason .. ")"
                if (os.clock() - lastTierWarnAt) >= 15 and skipReason:find("Need Tier", 1, true) then
                    lastTierWarnAt = os.clock()
                    notify("Auto Gather", skipReason, 4)
                end
                task.wait(0.6)
                return
            end

            local mineAreaPos, mineAreaRad, mineAreaName, mineAreaIndoor, mineAreaZones = getMineAreaConstraint()
            -- StreamingEnabled fallback: move toward a known biome anchor matching selected tree/ore filters.
            -- Ores use PersistentPerPlayer so they are visible map-wide; never ping-pong between ore anchors!
            local streamAnchors = {}
            local oreAnchors = {}
            local INDOOR_ORE_ANCHORS = { ["Mithril Ore"] = true, ["Eldrite Ore"] = true, ["Silver Ore"] = true }
            if S.gather.chopEnabled and hasSelectedFilter(S.gather.treeTargets) then
                for cat, on in pairs(S.gather.treeTargets) do
                    if on and RESOURCE_ZONE_ANCHORS[cat] then
                        for _, pos in ipairs(RESOURCE_ZONE_ANCHORS[cat]) do table.insert(streamAnchors, { pos = pos, indoor = false }) end
                    end
                end
            end
            if S.gather.mineEnabled and mineAreaPos == nil and hasSelectedFilter(S.gather.oreTargets) then
                for ore, on in pairs(S.gather.oreTargets) do
                    if on and RESOURCE_ZONE_ANCHORS[ore] then
                        for _, pos in ipairs(RESOURCE_ZONE_ANCHORS[ore]) do
                            local isOutdoorMithril = (ore == "Mithril Ore") and (math.abs(pos.Z - 640) < 60)
                            local isIndoor = (INDOOR_ORE_ANCHORS[ore] == true) and not isOutdoorMithril
                            table.insert(oreAnchors, { pos = pos, indoor = isIndoor })
                        end
                    end
                end
            end
            if S.gather.harvestEnabled and S.gather.herbs and hasSelectedFilter(S.gather.herbTargets) then
                for herb, on in pairs(S.gather.herbTargets) do
                    if on and RESOURCE_ZONE_ANCHORS[herb] then
                        for _, pos in ipairs(RESOURCE_ZONE_ANCHORS[herb]) do table.insert(streamAnchors, { pos = pos, indoor = false }) end
                    end
                end
            end

            local hrpCur = getHRP()
            if #streamAnchors > 0 and hrpCur then
                if (os.clock() - lastGatherAnchorHopAt) >= 10 then
                    gatherAnchorIdx = (gatherAnchorIdx % #streamAnchors) + 1
                    local anchorEntry = streamAnchors[gatherAnchorIdx]
                    local anchorPos = anchorEntry.pos
                    if (hrpCur.Position - anchorPos).Magnitude > 140 then
                        lastGatherAnchorHopAt = os.clock()
                        QS.gatherStatus = ("Traveling -> biome (%.0fm)"):format((hrpCur.Position - anchorPos).Magnitude)
                        local targetY = anchorEntry.indoor and (anchorPos.Y + 2) or (findGroundY(anchorPos.X, anchorPos.Z, anchorPos.Y + 40) + 2)
                        moveToCFrame(CFrame.new(anchorPos.X, targetY, anchorPos.Z), false, function()
                            return S.gather.enabled and not isGuardPaused()
                        end)
                        task.wait(0.4)
                        return
                    end
                end
                QS.gatherStatus = "Waiting respawn (biome)"
                task.wait(0.6)
                return
            elseif #oreAnchors > 0 and hrpCur then
                local nearestEntry, nearestDist = nil, math.huge
                for _, entry in ipairs(oreAnchors) do
                    local d = (hrpCur.Position - entry.pos).Magnitude
                    if d < nearestDist then
                        nearestDist = d
                        nearestEntry = entry
                    end
                end
                if nearestEntry and nearestDist > 140 then
                    local anchorPos = nearestEntry.pos
                    QS.gatherStatus = ("Traveling -> ore biome (%.0fm)"):format(nearestDist)
                    local targetY = nearestEntry.indoor and (anchorPos.Y + 2) or (findGroundY(anchorPos.X, anchorPos.Z, anchorPos.Y + 40) + 2)
                    moveToCFrame(CFrame.new(anchorPos.X, targetY, anchorPos.Z), false, function()
                        return S.gather.enabled and not isGuardPaused()
                    end)
                    task.wait(0.4)
                    return
                end
                QS.gatherStatus = "Waiting respawn (All Areas)"
                task.wait(0.6)
                return
            elseif S.gather.mineEnabled and mineAreaPos ~= nil then
                local stayThreshold = math.min(mineAreaRad * 0.75, 140)
                local insideAnyZone = false
                if hrpCur then
                    if mineAreaZones then
                        for _, z in ipairs(mineAreaZones) do
                            local zStay = math.min((tonumber(z.radius) or mineAreaRad) * 0.75, 140)
                            if (hrpCur.Position - z.pos).Magnitude <= zStay then
                                insideAnyZone = true
                                break
                            end
                        end
                    else
                        insideAnyZone = (hrpCur.Position - mineAreaPos).Magnitude <= stayThreshold
                    end
                end
                if hrpCur and not insideAnyZone then
                    QS.gatherStatus = ("Traveling -> %s (%.0fm)"):format(mineAreaName, (hrpCur.Position - mineAreaPos).Magnitude)
                    local targetY = mineAreaIndoor and (mineAreaPos.Y + 2) or (findGroundY(mineAreaPos.X, mineAreaPos.Z, mineAreaPos.Y + 40) + 2)
                    moveToCFrame(CFrame.new(mineAreaPos.X, targetY, mineAreaPos.Z), false, function()
                        return S.gather.enabled and not isGuardPaused()
                    end)
                    task.wait(0.4)
                    return
                end
                -- When stealth underground mining is enabled and waiting for respawn, tuck below terrain safely (>= -86)
                if hrpCur and S.gather.stealthUnderground and mineAreaPos.Y > -88 then
                    local depth = math.clamp(tonumber(S.gather.stealthDepth) or 14, 8, 28)
                    local waitY = math.clamp(mineAreaPos.Y - depth, -86, mineAreaPos.Y - 4)
                    if hrpCur.Position.Y > (waitY + 3) then
                        QS.gatherStatus = ("Stealth wait (%s)"):format(mineAreaName)
                        moveToCFrame(CFrame.new(hrpCur.Position.X, waitY, hrpCur.Position.Z), false, function()
                            return S.gather.enabled and S.gather.stealthUnderground and not isGuardPaused()
                        end, true)
                    end
                end
                QS.gatherStatus = ("Waiting respawn (%s)"):format(mineAreaName)
                task.wait(0.6)
                return
            end

            QS.gatherStatus = "Scanning (no nodes)"
            task.wait(0.6)
            return
        end

        if not S.farm.enabled and not S.quests.autoStoryQuest and type(ClientCtx.clearCombatHold) == "function" then
            ClientCtx.clearCombatHold()
        end

        -- Defense-in-depth honeypot gate right before travel & interaction
        if checkAndBlacklistHoneypot(target.inst, target.prompt) then
            QS.gatherStatus = "Skipped honeypot trap"
            task.wait(0.1)
            return
        end

        QS.gatherStatus = ("Moving -> %s (%.0fm)"):format(tostring(target.inst.Name), target.dist)
        local destCF = computeGatherStandCF(target)
        if not destCF then
            gatherBlacklist[target.inst] = os.clock()+20
            QS.gatherStatus = target.kind == "Ore" and "Skipped sealed/unreachable ore" or "No safe position outside tree"
            task.wait(0.2)
            return
        end
        local okMove = moveToCFrame(destCF, false, function()
            return S.gather.enabled and not isGuardPaused()
        end)
        if not okMove or not S.gather.enabled or isGuardPaused() or not target.inst.Parent then
            task.wait(0.15)
            return
        end

        local livePos = getPromptWorldPos(target.prompt, target.inst)
        local maxAct = (target.prompt and target.prompt.MaxActivationDistance) or 8
        local hrpNow = getHRP()
        local treeOutside = (target.kind == "Tree")
        if livePos and hrpNow and ((hrpNow.Position - livePos).Magnitude > (maxAct - 0.3)
            or (treeOutside and not isTreeGatherPositionClear(target,hrpNow.Position))) then
            -- Re-snap closer if target shifted slightly
            local retryCF = computeGatherStandCF(target)
            if retryCF then
                moveToCFrame(retryCF, false, function()
                    return S.gather.enabled and not isGuardPaused()
                end)
            end
            hrpNow = getHRP()
            livePos = getPromptWorldPos(target.prompt, target.inst)
            if not retryCF or (livePos and hrpNow and ((hrpNow.Position - livePos).Magnitude > maxAct
                or (treeOutside and not isTreeGatherPositionClear(target,hrpNow.Position)))) then
                gatherBlacklist[target.inst] = os.clock() + 15
                task.wait(0.1)
                return
            end
        end

        if target.prompt and target.prompt.Parent and target.prompt.Enabled then
            if checkAndBlacklistHoneypot(target.inst, target.prompt) then
                QS.gatherStatus = "Aborted honeypot trap"
                task.wait(0.1)
                return
            end
            local pp = target.prompt
            if target.isHold then
                local startHp = tonumber(target.inst:GetAttribute("Health")) or 20
                local lastHp = startHp
                local t0 = os.clock()
                local lastDropAt = t0
                pcall(function() pp:InputHoldBegin() end)
                while isAliveEpoch() and S.gather.enabled and not isGuardPaused() and target.inst.Parent do
                    local hpNow = tonumber(target.inst:GetAttribute("Health"))
                    local now = os.clock()
                    if hpNow and hpNow <= 0 then break end
                    if not pp.Enabled then break end
                    if hpNow and hpNow < lastHp then
                        lastHp = hpNow
                        lastDropAt = now
                    end
                    QS.gatherStatus = ("%s %s (%d HP)"):format(target.kind == "Ore" and "Mining" or "Chopping", target.inst.Name, math.ceil(hpNow or 0))
                    -- Stall guard: if node takes no damage for 4.2s, abort & blacklist
                    if (now - lastDropAt) > 4.2 or (now - t0) > 45 then
                        if lastHp >= startHp then
                            gatherBlacklist[target.inst] = now + 30
                        end
                        break
                    end
                    local hrp = getHRP()
                    local curPos = getPromptWorldPos(pp, target.inst) or target.pos
                    if hrp then
                        if (hrp.Position - curPos).Magnitude > (maxAct - 0.6)
                            or (treeOutside and not isTreeGatherPositionClear(target,hrp.Position)) then
                            local recoveryCF = computeGatherStandCF(target)
                            if not recoveryCF then gatherBlacklist[target.inst]=now+20;break end
                            if not moveToCFrame(recoveryCF, false, function()
                                return S.gather.enabled and not isGuardPaused()
                            end) then break end
                        end
                    end
                    task.wait(0.18)
                end
                pcall(function() pp:InputHoldEnd() end)
                local endHp = tonumber(target.inst:GetAttribute("Health"))
                if not target.inst.Parent or not pp.Enabled or (endHp and endHp < startHp) then
                    QS.nodesGathered = QS.nodesGathered + 1
                else
                    gatherBlacklist[target.inst] = os.clock() + 20
                end
            else
                QS.gatherStatus = ("Gathering %s"):format(target.inst.Name)
                local holdDur = math.min((pp.HoldDuration or 0.35) + 0.15, 3.0)
                triggerPrompt(pp, holdDur)
                task.wait(0.12)
                -- Verify collection; if prompt still enabled, try pure hold once
                if target.inst.Parent and pp.Parent and pp.Enabled then
                    pcall(function() pp:InputHoldBegin() end)
                    local t0 = os.clock()
                    while isAliveEpoch() and S.gather.enabled and not isGuardPaused() and target.inst.Parent and pp.Parent and pp.Enabled and (os.clock() - t0) < (holdDur + 0.4) do
                        task.wait(0.1)
                    end
                    pcall(function() pp:InputHoldEnd() end)
                end
                local collected = (not target.inst.Parent)
                    or (not pp.Parent)
                    or (not pp.Enabled)
                    or (target.kind == "CoinChest" and (tonumber(target.inst:GetAttribute("ChestReadyAt")) or 0) > Workspace:GetServerTimeNow())
                if collected then
                    if target.kind == "CoinChest" then
                        QS.chestsLooted = QS.chestsLooted + 1
                    else
                        QS.nodesGathered = QS.nodesGathered + 1
                        local herbId = tostring(target.inst:GetAttribute("HerbId") or ""):lower()
                        if target.kind == "Herb" and (herbId == "honeycomb" or target.inst.Name:lower():find("honeycomb", 1, true)) then
                            clearHiveBeesIfAny(0.9)
                        end
                    end
                else
                    gatherBlacklist[target.inst] = os.clock() + 20
                end
            end
        elseif target.inst:IsA("BasePart") and type(firetouchinterest) == "function" then
            local hrp = getHRP()
            if hrp then
                pcall(firetouchinterest, hrp, target.inst, 0)
                task.wait(0.05)
                pcall(firetouchinterest, hrp, target.inst, 1)
                QS.nodesGathered = QS.nodesGathered + 1
            end
        else
            gatherBlacklist[target.inst] = os.clock() + 15
        end

        task.wait(0.12)
    end)

    function ClientCtx.collectAllReadyCoinChestsNow()
        local hrp = getHRP()
        if not hrp then return end
        local origCF = hrp.CFrame
        local decor = Workspace:FindFirstChild("EldforgeAddonsDecor")
        local chests = decor and decor:FindFirstChild("GoblinCoinChests")
        if not chests then
            notify("Coin Chests", "No coin chests found in this area.", 3)
            return
        end
        local srvNow = Workspace:GetServerTimeNow()
        local count = 0
        for _, ch in ipairs(chests:GetChildren()) do
            if not isAliveEpoch() then break end
            local readyAt = tonumber(ch:GetAttribute("ChestReadyAt")) or 0
            local pp = findPromptIn(ch)
            if readyAt <= srvNow and pp and pp.Enabled and not checkAndBlacklistHoneypot(ch, pp) then
                local pos = getPromptWorldPos(pp, ch)
                if pos then
                    local standCF = computeGatherStandCF({ inst = ch, kind = "CoinChest", pos = pos, prompt = pp })
                    local okMove = standCF and moveToCFrame(standCF, false) or false
                    local hrpNow = getHRP()
                    local livePos = getPromptWorldPos(pp, ch) or pos
                    local maxAct = tonumber(pp.MaxActivationDistance) or 8
                    if okMove and hrpNow and (hrpNow.Position - livePos).Magnitude <= (maxAct - 0.5) then
                        task.wait(0.1)
                        triggerPrompt(pp, math.min((pp.HoldDuration or 0.5) + 0.15, 1.5))
                        count = count + 1
                        QS.chestsLooted = QS.chestsLooted + 1
                        task.wait(0.12)
                    end
                end
            end
        end
        moveToCFrame(origCF, false)
        notify("Coin Chests", count > 0 and ("Collected %d ready coin %s."):format(count, count == 1 and "chest" or "chests") or "No ready coin chests to collect.", 3.5)
    end
end)() end

-- ============================================================================
-- CHRISTMAS / SNOW RIFT ENGINE (FULL AFK CYCLE: KEYS -> RIFT -> KRAMPUS)
-- ============================================================================
do (function()
    local S             = ClientCtx.S
    local isAliveEpoch  = ClientCtx.isAliveEpoch
    local spawnLoop     = ClientCtx.spawnLoop
    local getHRP        = ClientCtx.getHRP
    local isLocalAlive  = ClientCtx.isLocalAlive
    local moveToCFrame  = ClientCtx.moveToCFrame
    local notify        = ClientCtx.notify
    local CollectionService = game:GetService("CollectionService")
    local TeleportService   = game:GetService("TeleportService")

    local XMAS_FAMILIES = {
        ["Nutcracker Sentry"] = "Toys", ["Drum Major"] = "Toys", ["Tin Grenadier"] = "Toys", ["Jack Boxer"] = "Toys",
        ["Chimney Creeper"] = "Soot", ["Soot Slinger"] = "Soot", ["Stocking Snatcher"] = "Soot", ["Rooftop Poacher"] = "Soot",
        ["Snowglobe Hex"] = "Ornaments", ["Bauble Watcher"] = "Ornaments", ["Frostlantern Wisp"] = "Ornaments", ["Tinsel Wyrm"] = "Ornaments",
        ["Bellwisp"] = "Hymns", ["Candle Acolyte"] = "Hymns", ["Star Seraph"] = "Hymns", ["Hymn Wisps"] = "Hymns",
    }

    local XS = {
        inRift           = false,
        isRed            = false,
        timeLeftSec      = 0,
        warmthPct        = 100,
        coldState        = "warm",
        familiesText     = "Unknown",
        krampusGateFound = false,
        krampusGateDist  = 0,
        krampusGateInst  = nil,
        krampusGatePos   = nil,
        krampusBossAlive = false,
        coalgrinAlive    = false,
        keysCount        = 0,
        snowmanKeyCount  = 0,
        candyCount       = 0,
        cottonCount      = 0,
        peltCount        = 0,
        wickCount        = 0,
        hasWarmCape      = false,
        wearingWarmCape  = false,
        capeInstId       = nil,
        status           = "Idle",
        warmupsDone      = 0,
        escapesDone      = 0,
        cottonPicked     = 0,
        krampusEntered   = 0,
        capsulesOpened   = 0,
        busy             = false,
    }
    ClientCtx.XmasState = XS

    local function isGuardPaused()
        local cs = ClientCtx.Combat
        return cs and (cs.playerGuardPaused or cs.acAlertPaused or (cs.movement and cs.movement.blocked))
    end

    local function getAddonRemote(name)
        local addons = ReplicatedStorage:FindFirstChild("EldforgeAddons")
        local rems = addons and addons:FindFirstChild("Remotes")
        return rems and rems:FindFirstChild(name) or nil
    end

    local function isInSnowRift()
        local hrp = getHRP()
        if hrp and hrp.Position.Z > 15000 then return true end
        if Workspace:GetAttribute("XmasRiftK0712zt") == true then return true end
        if Workspace:FindFirstChild("XmasSnowRiftLiveK0712zw") ~= nil then return true end
        return false
    end
    ClientCtx.isInSnowRift = isInSnowRift

    local function getObjPos(inst)
        if not inst or not inst.Parent then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then
            local ok, piv = pcall(function() return inst:GetPivot().Position end)
            if ok and typeof(piv) == "Vector3" then return piv end
            local p = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
            return p and p.Position or nil
        end
        return nil
    end

    local function isInBossRoom(pos)
        return pos ~= nil and pos.Z > 15000 and pos.Y > 400
    end

    local function readXmasInventory()
        local keys, snowKeys, candy, cotton, pelt, wick = 0, 0, 0, 0, 0, 0
        local hasCape, capeInstId = false, nil
        local gd = ReplicatedStorage:FindFirstChild("GameData")
        local pd = gd and gd:FindFirstChild("PlayerData")
        local mine = pd and pd:FindFirstChild(tostring(LocalPlayer.UserId))
        local inv = mine and mine:FindFirstChild("Inventory")
        if inv then
            for _, ch in ipairs(inv:GetChildren()) do
                local uV = ch:FindFirstChild("uid")
                if uV and uV:IsA("StringValue") then
                    local u = uV.Value
                    local qV = ch:FindFirstChild("quantity")
                    local q = (qV and (qV:IsA("NumberValue") or qV:IsA("IntValue"))) and tonumber(qV.Value) or 1
                    if u == "xmas_rift_key" then keys = keys + q
                    elseif u == "xmas_snowman_key" then snowKeys = snowKeys + q
                    elseif u == "xmas_candy" then candy = candy + q
                    elseif u == "herb_snow_cotton" then cotton = cotton + q
                    elseif u == "frost_pelt" then pelt = pelt + q
                    elseif u == "ember_wick" then wick = wick + q
                    elseif u == "white_fur_cape" or u == "krampus_chained_cloak" then
                        hasCape = true
                        local idV = ch:FindFirstChild("instanceID")
                        capeInstId = idV and idV.Value or ch.Name
                    end
                end
            end
        end
        local eqCape = tostring(LocalPlayer:GetAttribute("EqCape") or "")
        local wearing = (eqCape == "white_fur_cape" or eqCape == "krampus_chained_cloak")
        XS.keysCount, XS.snowmanKeyCount, XS.candyCount = keys, snowKeys, candy
        XS.cottonCount, XS.peltCount, XS.wickCount = cotton, pelt, wick
        XS.hasWarmCape, XS.wearingWarmCape, XS.capeInstId = hasCape, wearing, capeInstId
        return keys, candy, cotton, pelt, wick, hasCape, wearing, capeInstId
    end

    local function findFrozenDoor()
        local live = Workspace:FindFirstChild("XmasSnowRiftLiveK0712zw") or Workspace
        for _, d in ipairs(live:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then
                local obj = tostring(d.ObjectText or ""):lower()
                local act = tostring(d.ActionText or ""):lower()
                local pName = d.Parent and d.Parent.Name:lower() or ""
                if obj:find("frozen door", 1, true) or pName == "dimensionpane" then
                    local p = getObjPos(d.Parent)
                    if p and p.Z > 15000 then
                        return d, p, act
                    end
                end
            end
        end
        return nil, nil, ""
    end

    local function findNearestWarmSource(fromPos)
        local bestPos, bestD, bestInst = nil, math.huge, nil
        for _, inst in ipairs(CollectionService:GetTagged("WarmSourceK0712zp")) do
            if inst:IsDescendantOf(Workspace) and inst:GetAttribute("Lit") ~= false then
                local pos = getObjPos(inst)
                if pos and pos.Z > 15000 then
                    local d = (pos - fromPos).Magnitude
                    if d < bestD then
                        bestD, bestPos, bestInst = d, pos, inst
                    end
                end
            end
        end
        return bestPos, bestD, bestInst
    end
    ClientCtx.findNearestWarmSource = findNearestWarmSource

    local function findKrampusGate()
        local bestInst, bestPos, bestPP = nil, nil, nil
        local function checkCandidate(obj)
            local nl = obj.Name:lower()
            local pp = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
            local ppObj = pp and tostring(pp.ObjectText or ""):lower() or ""
            local ppAct = pp and tostring(pp.ActionText or ""):lower() or ""
            local isMatch = (nl == "snowriftportal" or nl == "bossgate" or nl:find("bossgate", 1, true) or nl:find("krampusgate", 1, true))
                or (pp and (ppObj:find("krampus", 1, true) or ppAct:find("krampus", 1, true)))
            if isMatch then
                local pos = (pp and getObjPos(pp.Parent)) or getObjPos(obj)
                if pos and pos.Z > 15000 then
                    bestInst = obj
                    bestPos = pos
                    bestPP = pp
                    return true
                end
            end
            return false
        end
        for _, c in ipairs(Workspace:GetChildren()) do
            if checkCandidate(c) then return bestInst, bestPos, bestPP end
        end
        local live = Workspace:FindFirstChild("XmasSnowRiftLiveK0712zw")
        if live then
            for _, d in ipairs(live:GetDescendants()) do
                if checkCandidate(d) then return bestInst, bestPos, bestPP end
            end
        end
        return nil, nil, nil
    end
    ClientCtx.findKrampusGate = findKrampusGate

    local function findKrampusRoom()
        local live = Workspace:FindFirstChild("XmasSnowRiftLiveK0712zw")
        if not live then return nil end
        for _, c in ipairs(live:GetChildren()) do
            if c.Name:sub(1, 11) == "KrampusRoom" then
                return c
            end
        end
        return nil
    end

    local function syncMainFarm(wantOn, mode, prioXmas, bossRoute)
        local lib = ClientCtx.Library
        local tg = lib and lib.Toggles and lib.Toggles.FarmEnabled
        local opts = lib and lib.Options
        if wantOn then
            if mode and S.farm.mode ~= mode then
                S.farm.mode = mode
            end
            if mode and opts and opts.FarmMode and opts.FarmMode.Value ~= mode then
                pcall(function() opts.FarmMode:SetValue(mode) end)
            end
            local optFlagsChanged = false
            if prioXmas ~= nil and S.farm.prioritizeXmasMobs ~= prioXmas then
                S.farm.prioritizeXmasMobs = prioXmas
                optFlagsChanged = true
            end
            if bossRoute ~= nil and S.farm.bossRoute ~= bossRoute then
                S.farm.bossRoute = bossRoute
                optFlagsChanged = true
            end
            if optFlagsChanged and opts and opts.FarmOptions and type(opts.FarmOptions.SetValue) == "function" then
                local cur = {}
                if type(opts.FarmOptions.Value) == "table" then
                    for k, v in pairs(opts.FarmOptions.Value) do cur[k] = v end
                end
                if prioXmas ~= nil then cur["Prioritize Xmas mobs"] = prioXmas or nil end
                if bossRoute ~= nil then cur["Boss route"] = bossRoute or nil end
                pcall(function() opts.FarmOptions:SetValue(cur) end)
            end
            if (tonumber(S.farm.scanRange) or 900) < 1500 then S.farm.scanRange = 1500 end
            if not S.farm.enabled then
                if type(ClientCtx.resetCombatMovement) == "function" then pcall(ClientCtx.resetCombatMovement) end
                S.farm.enabled = true
                if tg and tg.Value ~= true then pcall(function() tg:SetValue(true) end) end
            end
        else
            if S.farm.enabled then
                S.farm.enabled = false
                if tg and tg.Value ~= false then pcall(function() tg:SetValue(false) end) end
            end
            if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
        end
    end

    local gateEspGui = nil
    local alertedGateInst = nil
    local enteredGateInst = nil
    local gateAttempts = {}
    local cottonSkipUntil = {}
    local lastOpenRiftAt = 0
    local lastDailyTryAt = 0
    local lastCapsuleAt = 0
    local lastPatrolAt = 0
    local patrolIdx = 0
    local noTargetSince = 0
    local xmasOwnedFarm = false

    local function clearGateEsp()
        if gateEspGui then
            pcall(function() gateEspGui:Destroy() end)
            gateEspGui = nil
        end
    end

    local function updateGateEsp(inst, pos, dist)
        if not (S.xmas and S.xmas.krampusGateEsp) or not inst or not inst.Parent then
            clearGateEsp()
            return
        end
        local adornee = inst:IsA("BasePart") and inst or inst:FindFirstChildWhichIsA("BasePart", true)
        if not adornee then clearGateEsp(); return end
        if not gateEspGui or not gateEspGui.Parent or gateEspGui.Adornee ~= adornee then
            clearGateEsp()
            local bg = Instance.new("BillboardGui")
            bg.Name = "TitanusKrampusGateESP"
            bg.AlwaysOnTop = true
            bg.Size = UDim2.fromOffset(180, 44)
            bg.StudsOffset = Vector3.new(0, 6, 0)
            bg.Adornee = adornee
            local lbl = Instance.new("TextLabel")
            lbl.Name = "Label"
            lbl.BackgroundColor3 = Color3.fromRGB(160, 22, 32)
            lbl.BackgroundTransparency = 0.2
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.Font = Enum.Font.GothamBold
            lbl.TextColor3 = Color3.fromRGB(255, 235, 190)
            lbl.TextSize = 14
            lbl.Text = "KRAMPUS GATE"
            lbl.Parent = bg
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 6)
            corner.Parent = lbl
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            bg.Parent = pg or Workspace
            gateEspGui = bg
        end
        local lbl = gateEspGui and gateEspGui:FindFirstChild("Label")
        if lbl then
            lbl.Text = ("KRAMPUS GATE (%.0fm)"):format(dist or 0)
        end
    end

    function ClientCtx.warmUpNow()
        if not isInSnowRift() then
            notify("Christmas", "You need to be inside a Snow Rift to warm up.", 3)
            return false
        end
        local hrp = getHRP()
        if not hrp then return false end
        local wp = findNearestWarmSource(hrp.Position)
        if not wp then
            notify("Christmas", "No lit fire source found nearby.", 3)
            return false
        end
        XS.busy = true
        XS.status = "Warming up..."
        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
        moveToCFrame(CFrame.new(wp.X, wp.Y + 3, wp.Z), false, function() return isAliveEpoch() and not isGuardPaused() end)
        local wt = os.clock()
        while isAliveEpoch() and not isGuardPaused() and (tonumber(LocalPlayer:GetAttribute("WarmthK0712zp")) or 1) < 0.94 and (os.clock() - wt) < 8 do
            task.wait(0.25)
        end
        XS.warmupsDone = XS.warmupsDone + 1
        XS.busy = false
        XS.status = "Idle"
        return true
    end

    function ClientCtx.glideToKrampusGate()
        local inst, pos, pp = findKrampusGate()
        if not inst or not pos then
            notify("Christmas", "No Krampus Gate found right now.", 3)
            return false
        end
        XS.busy = true
        XS.status = "Heading to Krampus Gate..."
        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
        local beforePos = getHRP() and getHRP().Position
        local ok = moveToCFrame(CFrame.new(pos.X, pos.Y + 3, pos.Z), false, function() return isAliveEpoch() and not isGuardPaused() end)
        task.wait(0.2)
        if ok and pp and pp.Parent and pp.Enabled then
            triggerPrompt(pp, math.min(math.max(tonumber(pp.HoldDuration) or 0.5, 0.25), 2.2))
            task.wait(0.35)
        end
        local entered = false
        local t0 = os.clock()
        while (os.clock() - t0) < 3.5 do
            local hrpNow = getHRP()
            if beforePos and hrpNow and ((hrpNow.Position - beforePos).Magnitude > 120 or isInBossRoom(hrpNow.Position)) then
                entered = true
                XS.krampusEntered = XS.krampusEntered + 1
                break
            end
            task.wait(0.2)
        end
        gateAttempts[inst] = (gateAttempts[inst] or 0) + 1
        if entered or gateAttempts[inst] >= 3 then
            enteredGateInst = inst
        end
        XS.busy = false
        XS.status = entered and "In Krampus Room" or "Gate retry..."
        return entered
    end

    function ClientCtx.openAndEnterSnowRift()
        if isInSnowRift() then
            notify("Christmas", "Already inside a Snow Rift.", 3)
            return false
        end
        local keys = readXmasInventory()
        if keys < 1 then
            notify("Christmas", "No Snow Rift Keys in bag. Turn on Farm Rift Keys first.", 3.5)
            return false
        end
        local riftRem = getAddonRemote("XmasRiftK0712zt")
        if not riftRem or not riftRem:IsA("RemoteEvent") then
            notify("Christmas", "Rift remote not found.", 3)
            return false
        end
        lastOpenRiftAt = os.clock()
        XS.busy = true
        XS.status = "Surfacing for Rift portal..."
        syncMainFarm(false)
        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold, true) end
        -- Ensure queue_on_teleport is armed before Rift teleport so Full Auto resumes inside Rift
        if type(ClientCtx.queueReexecOnTeleport) == "function" then
            pcall(ClientCtx.queueReexecOnTeleport, true)
        end
        -- Surface to open ground if currently underground (Below hover / stealth) or in a cave so "Open" never blocks
        local hrpO = getHRP()
        if hrpO then
            local p = hrpO.Position
            if p.Y < -90 or (type(isInMossrootGrottoPos) == "function" and isInMossrootGrottoPos(p)) then
                local gyH = findGroundY(1780, 200, 120)
                moveToCFrame(CFrame.new(1780, gyH + 4, 200), false, function() return isAliveEpoch() and not isGuardPaused() end, true)
            else
                local gyHere = findGroundY(p.X, p.Z, p.Y + 80)
                if p.Y < (gyHere - 1.5) then
                    moveToCFrame(CFrame.new(p.X, gyHere + 4, p.Z), false, function() return isAliveEpoch() and not isGuardPaused() end, true)
                end
            end
        end
        task.wait(0.3)
        XS.status = "Opening Snow Rift..."
        pcall(function() riftRem:FireServer("Open") end)
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local gui = pg and pg:FindFirstChild("XmasRiftK0712zt")
        local grp = gui and gui:FindFirstChild("Group")
        local opened = false
        local t0 = os.clock()
        while (os.clock() - t0) < 4.5 do
            if grp and grp.Visible then opened = true; break end
            task.wait(0.2)
        end
        if not opened then
            -- Fallback: glide to Hearthvale open plaza and retry once
            local gyH = findGroundY(1780, 200, 120)
            moveToCFrame(CFrame.new(1780, gyH + 4, 200), false, function() return isAliveEpoch() and not isGuardPaused() end, true)
            task.wait(0.3)
            pcall(function() riftRem:FireServer("Open") end)
            local t1 = os.clock()
            while (os.clock() - t1) < 3.5 do
                if grp and grp.Visible then opened = true; break end
                task.wait(0.2)
            end
        end
        if not opened then
            XS.busy = false
            XS.status = "Portal blocked (retrying...)"
            notify("Christmas", "Couldn't open portal here. Retrying shortly.", 3.5)
            return false
        end
        -- Wait until START button is ready (isOwner) and keep firing Start every 1.0s until state == "going" (Start hidden)
        local startFrame = grp and grp:FindFirstChild("Start")
        local tStart = os.clock()
        XS.status = "Starting Snow Rift..."
        while isAliveEpoch() and not isInSnowRift() and (os.clock() - tStart) < 12.0 do
            if not (grp and grp.Visible) then break end
            if startFrame and not startFrame.Visible then
                -- state == "going" (already teleporting!)
                XS.status = "Teleporting to Snow Rift..."
                task.wait(0.4)
            else
                pcall(function() riftRem:FireServer("Start") end)
                if startFrame and type(firesignal) == "function" then
                    local btn = startFrame:FindFirstChildWhichIsA("TextButton", true)
                    if btn then pcall(firesignal, btn.Activated) end
                end
                task.wait(1.0)
            end
        end
        XS.busy = false
        return true
    end

    function ClientCtx.craftWhiteFurCapeNow()
        local _, _, cotton, pelt, wick, hasCape, wearing, capeId = readXmasInventory()
        local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
        if hasCape then
            if not wearing and capeId and Events and Events.Server then
                pcall(function() Events.Server:Fire("InventoryServer", "Equip", capeId) end)
                notify("Christmas", "Equipped White Fur Cape.", 3)
            else
                notify("Christmas", "White Fur Cape is already equipped.", 3)
            end
            return true
        end
        if cotton < 12 or pelt < 4 or wick < 2 then
            notify("Christmas", ("Missing mats: Cotton %d/12, Pelt %d/4, Wick %d/2"):format(cotton, pelt, wick), 4)
            return false
        end
        if not Events or not Events.Server then
            notify("Christmas", "Crafting service unavailable.", 3)
            return false
        end
        XS.busy = true
        XS.status = "Crafting White Fur Cape..."
        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
        local anvilPos = nil
        if isInSnowRift() then
            local live = Workspace:FindFirstChild("XmasSnowRiftLiveK0712zw")
            if live then
                for _, d in ipairs(live:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Name == "CraftPrompt" then
                        anvilPos = getObjPos(d.Parent)
                        break
                    end
                end
            end
        else
            local npcs = Workspace:FindFirstChild("Interactive") and Workspace.Interactive:FindFirstChild("NPCs")
            local sutz = npcs and npcs:FindFirstChild("Sutz the Blacksmith")
            anvilPos = sutz and getObjPos(sutz) or Vector3.new(1748, -76, 146)
        end
        if anvilPos then
            moveToCFrame(CFrame.new(anvilPos.X, anvilPos.Y + 3, anvilPos.Z), false, function() return isAliveEpoch() and not isGuardPaused() end)
            task.wait(0.3)
        end
        pcall(function() Events.Server:Fire("CraftingServer", "Craft", "white_fur_cape") end)
        local t0 = os.clock()
        while (os.clock() - t0) < 3.5 do
            local _, _, _, _, _, nowHas, _, nowId = readXmasInventory()
            if nowHas then
                if nowId then
                    pcall(function() Events.Server:Fire("InventoryServer", "Equip", nowId) end)
                end
                notify("Christmas", "Crafted and equipped White Fur Cape!", 4)
                XS.busy = false
                XS.status = "Cape equipped"
                return true
            end
            task.wait(0.25)
        end
        XS.busy = false
        XS.status = "Craft timed out"
        return false
    end

    function ClientCtx.claimXmasDailyNow()
        local rem = getAddonRemote("XmasDailyK0812xq")
        if not rem or not rem:IsA("RemoteFunction") then
            notify("Christmas", "Daily reward remote not found.", 3)
            return false
        end
        local ok, res = pcall(function() return rem:InvokeServer("Claim") end)
        if ok and type(res) == "table" and res.ok then
            notify("Christmas", ("Claimed Christmas Daily (Day %s)!"):format(tostring(res.claimedDay or "?")), 4)
            return true
        end
        notify("Christmas", "Daily reward already claimed today.", 3)
        return false
    end

    function ClientCtx.openXmasCapsulesNow(count)
        local n = math.clamp(math.floor(tonumber(count) or 1), 1, 10)
        local rem = getAddonRemote("XmasShopK0712a")
        if not rem or not rem:IsA("RemoteFunction") then
            notify("Christmas", "Christmas shop remote not found.", 3)
            return false
        end
        local _, candy = readXmasInventory()
        if candy < n * 150 then
            n = math.floor(candy / 150)
        end
        if n < 1 then
            notify("Christmas", ("Not enough Candy (%d, need 150 per capsule)."):format(candy), 3)
            return false
        end
        local ok, res = pcall(function() return rem:InvokeServer("Open", n) end)
        if ok and res then
            XS.capsulesOpened = XS.capsulesOpened + n
            notify("Christmas", ("Opened %d Christmas %s!"):format(n, n == 1 and "Capsule" or "Capsules"), 3.5)
            return true
        end
        return false
    end

    function ClientCtx.leaveSnowRift()
        if type(ClientCtx.queueReexecOnTeleport) == "function" then
            pcall(ClientCtx.queueReexecOnTeleport, true)
        end
        notify("Christmas", "Returning to Overworld...", 3)
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
    end

    local riftReexecQueued = false
    local krampusSeenAliveInRoom = false
    local krampusRoomCleared = false
    local krampusRoomEnteredAt = 0

    -- Juniper the Elf Scout (Snowman Door Key: Fragment 1 minigames + Fragment 2 Golden Lantern + Key Pickup)
    local elfQuest = { active = false, accepted = false, frag1 = false, frag2 = false, carrier = false, keyDropped = false, cooldown = 0 }
    local elfMissionFx = { realPresentPos = nil, bellSeq = {}, lastBellAt = 0, ringingBells = false }
    local elfSyncedThisRift = false
    local elfAcceptTries = 0
    local elfLastAcceptAt = 0
    local elfFrag1StartAt = 0
    local elfFrag1LastProg = -1
    local elfFrag1Skipped = false
    local elfVisitedHooves = setmetatable({}, { __mode = "k" })

    task.spawn(function()
        local mobsRem = getAddonRemote("XmasRiftMobsK0812e")
        if not mobsRem and ReplicatedStorage then
            local ea = ReplicatedStorage:FindFirstChild("EldforgeAddons")
            local rems = ea and ea:FindFirstChild("Remotes")
            mobsRem = rems and rems:WaitForChild("XmasRiftMobsK0812e", 15)
        end
        if mobsRem and mobsRem:IsA("RemoteEvent") then
            regConn(mobsRem.OnClientEvent:Connect(function(tag, payload)
                if not isAliveEpoch() then return end
                if (tag == "state" or tag == "dialog") and type(payload) == "table" then
                    elfQuest = payload
                    XS.elfQuest = payload
                    if payload.frag1 then elfFrag1Skipped = false end
                end
            end))
        end
        local missRem = getAddonRemote("XmasRiftMissionsK1012o")
        if not missRem and ReplicatedStorage then
            local ea = ReplicatedStorage:FindFirstChild("EldforgeAddons")
            local rems = ea and ea:FindFirstChild("Remotes")
            missRem = rems and rems:WaitForChild("XmasRiftMissionsK1012o", 15)
        end
        if missRem and missRem:IsA("RemoteEvent") then
            regConn(missRem.OnClientEvent:Connect(function(tag, kind, pos, meta)
                if not isAliveEpoch() or tag ~= "fx" then return end
                if kind == "jingle" and typeof(pos) == "Vector3" then
                    elfMissionFx.realPresentPos = pos
                elseif kind == "present" then
                    elfMissionFx.realPresentPos = nil
                elseif kind == "wrong" then
                    table.clear(elfMissionFx.bellSeq)
                elseif kind == "bell" and typeof(pos) == "Vector3" and not elfMissionFx.ringingBells then
                    local now = os.clock()
                    if (now - (elfMissionFx.lastBellAt or 0)) > 3.5 then
                        table.clear(elfMissionFx.bellSeq)
                    end
                    if type(meta) == "table" and meta.wrong == true then
                        table.clear(elfMissionFx.bellSeq)
                    else
                        local bPos = (type(meta) == "table" and typeof(meta.base) == "Vector3") and meta.base or pos
                        table.insert(elfMissionFx.bellSeq, { i = (type(meta) == "table" and tonumber(meta.i)) or 1, pos = bPos })
                        elfMissionFx.lastBellAt = now
                    end
                end
            end))
        end
    end)

    local function findJuniperNpcPos()
        for _, root in ipairs({ Workspace:FindFirstChild("XmasSnowRiftLiveK0712zw"), Workspace:FindFirstChild("XmasQuestK0812eLive"), Workspace }) do
            if root then
                for _, d in ipairs(root:GetDescendants()) do
                    if d:IsA("Model") and (d.Name:lower():find("juniper", 1, true) or tostring(d:GetAttribute("npcID") or ""):lower():find("juniper", 1, true)) then
                        local p = getObjPos(d)
                        if p and p.Z > 15000 then return p, d end
                    end
                end
            end
        end
        return nil, nil
    end

    local function runJuniperKeyStep(hrp, wantCoalgrin)
        if XS.isRed or XS.snowmanKeyCount >= 1 or XS.coalgrinAlive or XS.krampusBossAlive then
            return false
        end
        local mobsRem = getAddonRemote("XmasRiftMobsK0812e")
        if not elfSyncedThisRift and mobsRem and mobsRem:IsA("RemoteEvent") then
            elfSyncedThisRift = true
            pcall(function() mobsRem:FireServer("sync") end)
            task.wait(0.35)
        end

        local eq = elfQuest
        if type(eq) ~= "table" or not eq.active then return false end

        -- Step 1: Snowman Door Key already dropped next to Juniper -> pick it up immediately!
        if eq.keyDropped then
            local qf = Workspace:FindFirstChild("XmasQuestK0812eLive")
            local keyPP, keyPos = nil, nil
            if qf then
                for _, d in ipairs(qf:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then
                        local t = (tostring(d.ObjectText or "") .. " " .. tostring(d.ActionText or "") .. " " .. tostring(d.Parent and d.Parent.Name or "")):lower()
                        if t:find("key", 1, true) or t:find("pick", 1, true) or t:find("take", 1, true) then
                            keyPP = d
                            keyPos = getObjPos(d.Parent)
                            break
                        end
                    end
                end
            end
            if not keyPos then keyPos = select(1, findJuniperNpcPos()) end
            if keyPos then
                XS.busy = true
                XS.status = "Picking up Snowman Door Key..."
                if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                moveToCFrame(CFrame.new(keyPos.X, keyPos.Y + 3, keyPos.Z), false, function()
                    return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                end)
                if keyPP and keyPP.Parent and keyPP.Enabled then
                    triggerPrompt(keyPP, math.min(math.max(tonumber(keyPP.HoldDuration) or 0.4, 0.2), 2.0))
                end
                task.wait(0.6)
                readXmasInventory()
                XS.busy = false
                if XS.snowmanKeyCount >= 1 then
                    notify("Christmas", "Picked up Snowman Door Key! Ready for Coalgrin.", 4)
                end
                return true
            end
            return false
        end

        -- Step 2: Accept Juniper's Snowman Door Key quest if not yet accepted
        if not eq.accepted and (tonumber(eq.cooldown) or 0) <= 0 then
            if (os.clock() - elfLastAcceptAt) >= 3.0 and elfAcceptTries < 4 then
                elfLastAcceptAt = os.clock()
                elfAcceptTries = elfAcceptTries + 1
                if elfAcceptTries >= 2 then
                    local jp = select(1, findJuniperNpcPos())
                    if jp then
                        XS.busy = true
                        XS.status = "Accepting Juniper's Key Quest..."
                        moveToCFrame(CFrame.new(jp.X, jp.Y + 3, jp.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end)
                        XS.busy = false
                    end
                end
                if mobsRem and mobsRem:IsA("RemoteEvent") then
                    pcall(function() mobsRem:FireServer("accept") end)
                    task.wait(0.45)
                    pcall(function() mobsRem:FireServer("sync") end)
                end
                local pg = LocalPlayer:FindFirstChild("PlayerGui")
                local dlg = pg and pg:FindFirstChild("XmasElfDialogK0812e")
                if dlg then pcall(function() dlg:Destroy() end) end
                return true
            end
            return false
        end

        -- Step 3: Solve Fragment 1 (6 random minigames from Juniper; 75s NO-PROGRESS stall guard so active progress never times out!)
        if eq.accepted and not eq.frag1 and not elfFrag1Skipped then
            local mInfo = type(eq.missionK1012o) == "table" and eq.missionK1012o or {}
            local curProg = (tonumber(mInfo.prog) or 0) + (tonumber(eq.lostFound) or 0)
            if elfFrag1StartAt == 0 or curProg ~= elfFrag1LastProg then
                elfFrag1LastProg = curProg
                elfFrag1StartAt = os.clock()
            end
            if (os.clock() - elfFrag1StartAt) > 75 then
                elfFrag1Skipped = true
                return false
            end

            local mId = tostring(mInfo.id or "elves"):lower()
            local qf = Workspace:FindFirstChild("XmasQuestK0812eLive")

            -- 3a. Sack Thief (Stocking Snatcher quest mob)
            if mId == "thief" then
                local thiefMob = nil
                local mf = Workspace:FindFirstChild("Mobs")
                if mf then
                    for _, m in ipairs(mf:GetChildren()) do
                        local n = m.Name:lower()
                        local mt = tostring(m:GetAttribute("MobType") or ""):lower()
                        if (n:find("thief", 1, true) or mt == "stocking snatcher") and m:FindFirstChildOfClass("Humanoid") and m:FindFirstChildOfClass("Humanoid").Health > 0 then
                            local hum = m:FindFirstChildOfClass("Humanoid")
                            if n:find("thief", 1, true) or (hum.MaxHealth or 0) > 2500 then
                                thiefMob = m
                                break
                            end
                        end
                    end
                end
                if thiefMob and type(ClientCtx.stepCombatAgainst) == "function" then
                    XS.status = "Juniper: Hunting Sack Thief..."
                    ClientCtx.stepCombatAgainst(thiefMob)
                    return true
                end
                return false
            end

            if not qf then return false end

            -- 3b. Lost Elves: find enabled ProximityPrompts on lost elves and guide them home
            if mId == "elves" then
                local bestPP, bestPos, bestD = nil, nil, math.huge
                for _, d in ipairs(qf:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then
                        local p = getObjPos(d.Parent)
                        local objL = tostring(d.ObjectText or ""):lower()
                        if p and p.Z > 15000 and not objL:find("juniper", 1, true) then
                            local dist = (p - hrp.Position).Magnitude
                            if dist < bestD then bestD, bestPP, bestPos = dist, d, p end
                        end
                    end
                end
                if bestPP and bestPos then
                    XS.busy = true
                    XS.status = ("Juniper: Saving Lost Elf (%.0fm)"):format(bestD)
                    if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                    local ok = moveToCFrame(CFrame.new(bestPos.X, bestPos.Y + 3, bestPos.Z), false, function()
                        return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                    end)
                    if ok and bestPP.Parent and bestPP.Enabled then
                        triggerPrompt(bestPP, math.min(math.max(tonumber(bestPP.HoldDuration) or 1.0, 0.35), 3.0))
                        task.wait(0.35)
                    end
                    XS.busy = false
                    return true
                end
                return false
            end

            -- 3c. Reindeer Tracks: follow glowing hoofprints -> clear guards -> hold E to calm reindeer
            if mId == "reindeer" then
                local calmPP, calmPos = nil, nil
                local hoofInst, hoofPos, hoofD = nil, nil, math.huge
                for _, d in ipairs(qf:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then
                        local p = getObjPos(d.Parent)
                        if p and p.Z > 15000 then calmPP, calmPos = d, p; break end
                    elseif (d:IsA("BasePart") or d:IsA("Model")) and not elfVisitedHooves[d] then
                        local nl = d.Name:lower()
                        if nl:find("hoof", 1, true) or nl:find("clue", 1, true) or nl:find("track", 1, true) or nl:find("reindeer", 1, true) then
                            local p = getObjPos(d)
                            if p and p.Z > 15000 then
                                local dist = (p - hrp.Position).Magnitude
                                if dist < hoofD then hoofD, hoofInst, hoofPos = dist, d, p end
                            end
                        end
                    end
                end
                if calmPP and calmPos then
                    XS.busy = true
                    XS.status = "Juniper: Calming Bone Reindeer..."
                    if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                    local ok = moveToCFrame(CFrame.new(calmPos.X, calmPos.Y + 3, calmPos.Z), false, function()
                        return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                    end)
                    if ok and calmPP.Parent and calmPP.Enabled then
                        triggerPrompt(calmPP, math.min(math.max(tonumber(calmPP.HoldDuration) or 2.0, 0.5), 3.5))
                        task.wait(0.4)
                    end
                    XS.busy = false
                    return true
                elseif hoofInst and hoofPos then
                    XS.busy = true
                    XS.status = ("Juniper: Reindeer Track (%.0fm)"):format(hoofD)
                    if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                    moveToCFrame(CFrame.new(hoofPos.X, hoofPos.Y + 3, hoofPos.Z), false, function()
                        return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                    end)
                    elfVisitedHooves[hoofInst] = true
                    task.wait(0.4)
                    XS.busy = false
                    return true
                end
                return false
            end

            -- 3d. Mimic Presents: use exact XmasRiftMissionsK1012o "jingle" FX position to open ONLY the real present!
            if mId == "mimic" then
                local realPos = elfMissionFx.realPresentPos
                if realPos then
                    local bestPP, bestD = nil, math.huge
                    for _, d in ipairs(qf:GetDescendants()) do
                        if d:IsA("ProximityPrompt") and d.Enabled then
                            local p = getObjPos(d.Parent)
                            if p then
                                local dist = (p - realPos).Magnitude
                                if dist < bestD then bestD, bestPP = dist, d end
                            end
                        end
                    end
                    if bestPP and bestD <= 14 then
                        XS.busy = true
                        XS.status = "Juniper: Opening real Jingle Present!"
                        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                        local ok = moveToCFrame(CFrame.new(realPos.X, realPos.Y + 3, realPos.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end)
                        if ok and bestPP.Parent and bestPP.Enabled then
                            triggerPrompt(bestPP, math.min(math.max(tonumber(bestPP.HoldDuration) or 1.0, 0.35), 2.5))
                            task.wait(0.4)
                        end
                        XS.busy = false
                        return true
                    end
                else
                    -- Move near crashed sled presents to trigger the 40-stud jingle FX
                    local firstPos = nil
                    for _, d in ipairs(qf:GetDescendants()) do
                        if d:IsA("ProximityPrompt") and d.Enabled then
                            local p = getObjPos(d.Parent)
                            if p and p.Z > 15000 then firstPos = p; break end
                        end
                    end
                    if firstPos and (hrp.Position - firstPos).Magnitude > 28 then
                        XS.busy = true
                        XS.status = "Juniper: Listening for Jingle Present..."
                        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                        moveToCFrame(CFrame.new(firstPos.X, firstPos.Y + 4, firstPos.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end)
                        task.wait(2.2)
                        XS.busy = false
                        return true
                    end
                end
                return false
            end

            -- 3e. Bell Melody: listen to server "bell" FX sequence, then ring towers in exact order!
            if mId == "bells" then
                local bells = {}
                for _, d in ipairs(qf:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then
                        local p = getObjPos(d.Parent)
                        if p and p.Z > 15000 then table.insert(bells, { pp = d, pos = p }) end
                    end
                end
                if #bells > 0 then
                    local center = Vector3.zero
                    for _, b in ipairs(bells) do center = center + b.pos end
                    center = center / #bells
                    if (hrp.Position - center).Magnitude > 65 then
                        XS.busy = true
                        XS.status = "Juniper: Moving to Bell Towers..."
                        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                        moveToCFrame(CFrame.new(center.X, center.Y + 5, center.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end)
                        XS.busy = false
                        return true
                    end
                    if #elfMissionFx.bellSeq >= 3 and (os.clock() - (elfMissionFx.lastBellAt or 0)) >= 1.25 then
                        local seq = table.clone(elfMissionFx.bellSeq)
                        table.clear(elfMissionFx.bellSeq)
                        elfMissionFx.ringingBells = true
                        XS.busy = true
                        for idx, step in ipairs(seq) do
                            if not isAliveEpoch() or isGuardPaused() or elfQuest.frag1 then break end
                            local bestB, bestD = nil, math.huge
                            for _, b in ipairs(bells) do
                                local d = (b.pos - step.pos).Magnitude
                                if d < bestD then bestD, bestB = d, b end
                            end
                            if bestB and bestB.pp.Parent and bestB.pp.Enabled then
                                XS.status = ("Juniper: Ringing Bell %d/%d"):format(idx, #seq)
                                moveToCFrame(CFrame.new(bestB.pos.X, bestB.pos.Y + 3, bestB.pos.Z), false, function()
                                    return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                                end, true)
                                triggerPrompt(bestB.pp, math.min(math.max(tonumber(bestB.pp.HoldDuration) or 0.5, 0.25), 2.0))
                                task.wait(0.35)
                            end
                        end
                        XS.busy = false
                        elfMissionFx.ringingBells = false
                        return true
                    end
                    XS.status = ("Juniper: Listening Bell Melody (%d notes)..."):format(#elfMissionFx.bellSeq)
                    task.wait(0.4)
                    return true
                end
                return false
            end

            -- 3f. Fennick's Sleigh: stay inside the 20-stud ring around the sleigh & clear ambush mobs!
            if mId == "sleigh" then
                local sleighPos = nil
                for _, ch in ipairs(qf:GetChildren()) do
                    if ch.Name:lower():find("sleigh", 1, true) then
                        local p = getObjPos(ch)
                        if p and p.Z > 15000 then sleighPos = p; break end
                    end
                end
                if sleighPos then
                    if (hrp.Position - sleighPos).Magnitude > 16 then
                        XS.busy = true
                        XS.status = "Juniper: Escorting Fennick's Sleigh..."
                        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                        moveToCFrame(CFrame.new(sleighPos.X, sleighPos.Y + 3, sleighPos.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end, true)
                        XS.busy = false
                        return true
                    end
                    -- Stand inside ring; let MobFarm handle any ambush mobs within 45 studs
                    xmasOwnedFarm = true
                    syncMainFarm(true, "Nearest Mob")
                    XS.status = "Juniper: Defending Sleigh..."
                    task.wait(0.4)
                    return true
                end
                return false
            end
        end

        return false
    end

    -- Monitor loop: Rift status, inventory, families, Krampus Gate & Bosses
    spawnLoop("XmasRiftMonitor", function()
        if ClientCtx.IsFreeEdition then task.wait(5); return end
        readXmasInventory()
        local inRift = isInSnowRift()
        XS.inRift = inRift

        local wantRewards = S.xmas and (S.xmas.autoDailyAndCapsules or S.xmas.autoClaimDaily)
        local wantCapsules = S.xmas and (S.xmas.autoDailyAndCapsules or S.xmas.autoOpenCapsules)

        -- Auto Claim Christmas Daily (works anywhere)
        if wantRewards and LocalPlayer:GetAttribute("XmasDailyClaimableK0812xq") == true then
            if (os.clock() - lastDailyTryAt) >= 30 then
                lastDailyTryAt = os.clock()
                task.spawn(function()
                    local rem = getAddonRemote("XmasDailyK0812xq")
                    if rem and rem:IsA("RemoteFunction") then
                        local ok, res = pcall(function() return rem:InvokeServer("Claim") end)
                        if ok and type(res) == "table" and res.ok then
                            notify("Christmas", ("Auto-claimed Daily Day %s!"):format(tostring(res.claimedDay or "?")), 4)
                        end
                    end
                end)
            end
        end

        -- Auto Open Christmas Capsules (paused during live Rift boss fights to prevent remote stutter)
        if wantCapsules and not XS.krampusBossAlive and not XS.coalgrinAlive and (os.clock() - lastCapsuleAt) >= 2.5 then
            local keep = math.max(0, tonumber(S.xmas.capsuleKeepCandy) or 0)
            local spendable = XS.candyCount - keep
            if spendable >= 150 then
                lastCapsuleAt = os.clock()
                local batch = math.min(10, math.floor(spendable / 150))
                task.spawn(function()
                    local rem = getAddonRemote("XmasShopK0712a")
                    if rem and rem:IsA("RemoteFunction") then
                        local ok, res = pcall(function() return rem:InvokeServer("Open", batch) end)
                        if ok and res then
                            XS.capsulesOpened = XS.capsulesOpened + batch
                        end
                    end
                end)
            end
        end

        if not inRift then
            riftReexecQueued = false
            krampusSeenAliveInRoom = false
            krampusRoomCleared = false
            krampusRoomEnteredAt = 0
            elfSyncedThisRift = false
            elfAcceptTries = 0
            elfFrag1StartAt = 0
            elfFrag1LastProg = -1
            elfFrag1Skipped = false
            elfMissionFx.realPresentPos = nil
            table.clear(elfMissionFx.bellSeq)
            elfQuest = { active = false, accepted = false, frag1 = false, frag2 = false, carrier = false, keyDropped = false, cooldown = 0 }
            XS.isRed = false
            XS.timeLeftSec = 0
            XS.warmthPct = 100
            XS.coldState = "warm"
            XS.familiesText = "Overworld"
            XS.krampusGateFound = false
            XS.krampusGateDist = 0
            XS.krampusGateInst = nil
            XS.krampusGatePos = nil
            XS.krampusBossAlive = false
            XS.coalgrinAlive = false
            clearGateEsp()
            task.wait(1.5)
            return
        end

        -- Arm queue_on_teleport as soon as we enter Snow Rift while Full Auto is active so return to Overworld auto-loads
        if not riftReexecQueued and S.xmas and S.xmas.autoCycle then
            riftReexecQueued = true
            if type(ClientCtx.queueReexecOnTeleport) == "function" then
                pcall(ClientCtx.queueReexecOnTeleport, true)
            end
        end

        XS.isRed = (Workspace:GetAttribute("XmasRiftRedK0812b") == true)
        local endsAt = tonumber(Workspace:GetAttribute("XmasRiftEndsK0712zt"))
        local srvNow = Workspace:GetServerTimeNow()
        XS.timeLeftSec = endsAt and math.max(0, math.floor(endsAt - srvNow)) or 0
        local w = tonumber(LocalPlayer:GetAttribute("WarmthK0712zp"))
        XS.warmthPct = w and math.floor(math.clamp(w * 100, 0, 100) + 0.5) or 100
        XS.coldState = tostring(LocalPlayer:GetAttribute("ColdStateK0712zp") or "warm")

        -- Detect active island mob families & live Rift bosses (realm-isolated: Island Y <= 400 vs Boss Room Y > 400)
        local famSet, famList = {}, {}
        local krampusLive, coalgrinLive = false, false
        local hrpMon = getHRP()
        local monInBossRoom = hrpMon and isInBossRoom(hrpMon.Position) or false
        local function scanMobModel(m)
            local mp = getObjPos(m)
            if not mp or mp.Z <= 15000 then return end
            local hum = m:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then return end
            local mt = tostring(m:GetAttribute("MobType") or m.Name)
            local ml = mt:lower()
            local isIntroProp = ml:find("intro", 1, true) ~= nil
            local mobInBossRoom = (mp.Y > 400)
            if hum and not isIntroProp and (mobInBossRoom == monInBossRoom) then
                if ml:find("krampus", 1, true) then krampusLive = true end
                if ml:find("coalgrin", 1, true) then coalgrinLive = true end
            end
            local fam = XMAS_FAMILIES[mt]
            if fam and not famSet[fam] then
                famSet[fam] = true
                table.insert(famList, fam)
            end
        end
        local mf = Workspace:FindFirstChild("Mobs")
        if mf then for _, m in ipairs(mf:GetChildren()) do scanMobModel(m) end end
        local bf = Workspace:FindFirstChild("XmasBossK0812b")
        if bf then for _, m in ipairs(bf:GetChildren()) do if m:IsA("Model") then scanMobModel(m) end end end

        if krampusLive then
            krampusSeenAliveInRoom = true
        elseif krampusSeenAliveInRoom and monInBossRoom and not krampusLive then
            krampusRoomCleared = true
        end

        XS.krampusBossAlive = krampusLive
        XS.coalgrinAlive = coalgrinLive
        table.sort(famList)
        local famText = (#famList > 0) and table.concat(famList, " + ") or "Patrolling..."
        if #famList >= 2 and S.xmas then
            local rf = tostring(S.xmas.riftDropFocus or "All Mobs")
            if rf == "Frostbitten Pelt" and not famSet["Soot"] then
                famText = famText .. " (No Pelt!)"
            elseif rf == "Ember Wick" and not famSet["Hymns"] and not famSet["Ornaments"] then
                famText = famText .. " (No Wick!)"
            end
        end
        XS.familiesText = famText

        -- Detect Krampus Gate (SnowRiftPortal / BossGate) — built-in Alert & ESP when Auto Krampus or Full Auto is ON
        local gInst, gPos = findKrampusGate()
        local hrp = getHRP()
        local wantGateTrack = S.xmas and (S.xmas.autoKrampus or S.xmas.autoCycle or S.xmas.krampusGateEsp)
        if gInst and gPos and wantGateTrack then
            local gDist = hrp and (gPos - hrp.Position).Magnitude or 0
            XS.krampusGateFound = true
            XS.krampusGateDist = math.floor(gDist)
            XS.krampusGateInst = gInst
            XS.krampusGatePos = gPos
            S.xmas.krampusGateEsp = true
            updateGateEsp(gInst, gPos, gDist)
            if alertedGateInst ~= gInst then
                alertedGateInst = gInst
                notify("Krampus Gate", ("Krampus Gate spawned %.0fm away (open 2 min)."):format(gDist), 8)
            end
        else
            XS.krampusGateFound = (gInst ~= nil and gPos ~= nil)
            XS.krampusGateDist = (gPos and hrp) and math.floor((gPos - hrp.Position).Magnitude) or 0
            XS.krampusGateInst = gInst
            XS.krampusGatePos = gPos
            clearGateEsp()
        end

        task.wait(1.0)
    end)

    -- Fast Built-in Auto-Escape loop for Snow Rift specials (runs automatically whenever any Christmas feature is ON):
    -- 1) Stocking Over Head (PlayerGui.XmasHoodK0812zn) -> instant clear
    -- 2) Krampus Naughty Sack & Coalgrin Freeze Jail (PlayerGui.XmasBossMashK0812b) -> FireServer("mash") every 0.09s
    local lastMashAt = 0
    local activeMashGui = nil
    spawnLoop("XmasAutoEscape", function()
        if ClientCtx.IsFreeEdition then task.wait(5); return end
        local xmas = S.xmas
        local wantEscape = xmas and (xmas.autoEscapeSpecials or xmas.autoCycle or xmas.autoRiftMobs or xmas.autoKrampus or xmas.autoCoalgrin)
        if not wantEscape then
            task.wait(0.35)
            return
        end
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then task.wait(0.35); return end

        local hood = pg:FindFirstChild("XmasHoodK0812zn")
        if hood and hood:IsA("ScreenGui") and hood.Enabled then
            pcall(function() hood.Enabled = false end)
            XS.escapesDone = XS.escapesDone + 1
        end

        local mashGui = pg:FindFirstChild("XmasBossMashK0812b")
        if mashGui and mashGui.Parent then
            local now = os.clock()
            if (now - lastMashAt) >= 0.09 then
                lastMashAt = now
                local bossRem = getAddonRemote("XmasBossK0812b")
                if bossRem and bossRem:IsA("RemoteEvent") then
                    pcall(function() bossRem:FireServer("mash") end)
                end
            end
            if activeMashGui ~= mashGui then
                activeMashGui = mashGui
                XS.escapesDone = XS.escapesDone + 1
            end
            task.wait(0.05)
            return
        else
            activeMashGui = nil
        end

        task.wait(0.15)
    end)

    -- Master Autonomous Runner:
    -- Overworld: Keys First (if < Min Keys) -> Surface & Auto Enter Rift (if >= Min Keys)
    -- Snow Rift: Auto-Equip Warm Cape -> P1 Warmup -> P2 Escape -> P3 Coalgrin (Red Rift + Frozen Door) -> P4 Krampus Gate/Boss -> P5 Cape Craft -> P6 Mobs -> P7 Early-Break Patrol
    local xmasWasActive = false
    local xmasKeyGoalNotified = false
    local xmasCapeEquipTried = false
    local wasDeadInRift = false
    local frozenDoorLastTryAt = 0
    local snowmanWakeLastAt = 0

    spawnLoop("XmasRiftRunner", function()
        if ClientCtx.IsFreeEdition then task.wait(5); return end
        local xmas = S.xmas
        if not xmas then task.wait(0.5); return end

        local wantCycle   = (xmas.autoCycle == true)
        local wantAnyXmas = wantCycle or xmas.autoFarmKeys or xmas.autoRiftMobs or xmas.autoKrampus or xmas.autoCoalgrin or xmas.autoCraftCape

        if not wantAnyXmas then
            if xmasWasActive then
                xmasWasActive = false
                xmasKeyGoalNotified = false
                xmasOwnedFarm = false
                xmas.autoEscapeSpecials = false
                xmas.autoDodgeAoE = false
                xmas.autoWarmup = false
                S.farm.instaKill = false
                syncMainFarm(false)
                if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold, true) end
                XS.busy = false
                XS.status = XS.inRift and "Ready (In Rift)" or ("Overworld · %d Key(s)"):format(XS.keysCount)
            end
            task.wait(0.5)
            return
        end

        xmasWasActive = true
        -- Built-in combat & survivability enforcement while Christmas automation is active
        S.player.autoRespawn = true
        S.player.antiAfk = true
        S.farm.autoAttack = true
        S.farm.autoEquip = true
        xmas.autoEscapeSpecials = true
        xmas.autoDodgeAoE = true
        if ClientCtx.AllowInstaKill ~= false then
            S.farm.instaKill = true
        end
        if wantCycle and S.session then
            S.session.autoReexec = true
            S.session.autoPickSlot = true
            S.session.autoDeploy = true
        end

        if isGuardPaused() then
            if XS.busy then XS.busy = false end
            task.wait(0.5)
            return
        end
        if not isLocalAlive() then
            if XS.inRift then wasDeadInRift = true end
            if XS.busy then XS.busy = false end
            task.wait(0.4)
            return
        end
        if type(ClientCtx.isCharacterDeployed) == "function" and not ClientCtx.isCharacterDeployed() then
            task.wait(0.5)
            return
        end

        -- Edge Case #23: If player died inside KrampusRoom and respawned while BossGate is still open & Krampus not cleared,
        -- clear enteredGateInst so Auto Krampus immediately re-enters the gate!
        if wasDeadInRift and XS.inRift then
            wasDeadInRift = false
            if not krampusRoomCleared then
                enteredGateInst = nil
                gateAttempts = {}
            end
        end

        local hrp = getHRP()
        if not hrp then task.wait(0.4); return end

        -- ====================================================================
        -- PHASE A: OVERWORLD (Cape Craft -> Keys Check -> Enter Rift OR Farm Keys)
        -- ====================================================================
        if not XS.inRift then
            xmasCapeEquipTried = false
            -- 1. Auto Craft White Fur Cape if materials ready
            if xmas.autoCraftCape and not XS.hasWarmCape and XS.cottonCount >= 12 and XS.peltCount >= 4 and XS.wickCount >= 2 then
                ClientCtx.craftWhiteFurCapeNow()
                task.wait(0.5)
                return
            end

            -- 2. If a Snow Rift portal group is ALREADY open and we are owner (Start button visible), press Start immediately!
            local pgR = LocalPlayer:FindFirstChild("PlayerGui")
            local riftGui = pgR and pgR:FindFirstChild("XmasRiftK0712zt")
            local grpR = riftGui and riftGui:FindFirstChild("Group")
            local startR = grpR and grpR:FindFirstChild("Start")
            if grpR and grpR.Visible then
                if startR and startR.Visible then
                    local riftRem = getAddonRemote("XmasRiftK0712zt")
                    if riftRem and riftRem:IsA("RemoteEvent") then
                        if type(ClientCtx.queueReexecOnTeleport) == "function" then
                            pcall(ClientCtx.queueReexecOnTeleport, true)
                        end
                        XS.status = "Starting open Snow Rift..."
                        pcall(function() riftRem:FireServer("Start") end)
                        if type(firesignal) == "function" then
                            local btn = startR:FindFirstChildWhichIsA("TextButton", true)
                            if btn then pcall(firesignal, btn.Activated) end
                        end
                    end
                    task.wait(1.0)
                    return
                else
                    XS.status = "Teleporting to Snow Rift..."
                    task.wait(0.5)
                    return
                end
            end

            -- 2b. Auto Open & Enter Snow Rift immediately once keys >= Min Keys (Full Auto)
            local minKeys = math.clamp(tonumber(xmas.targetKeys) or 1, 1, 10)
            if wantCycle and XS.keysCount >= minKeys then
                xmasKeyGoalNotified = false
                if (os.clock() - lastOpenRiftAt) >= 15 then
                    xmasOwnedFarm = false
                    ClientCtx.openAndEnterSnowRift()
                    task.wait(1.0)
                    return
                else
                    XS.status = ("Waiting Rift teleport (%ds)..."):format(math.max(0, math.ceil(15 - (os.clock() - lastOpenRiftAt))))
                    task.wait(0.6)
                    return
                end
            end

            -- 3. Overworld Key Farm: only runs when keys < Min Keys (or standalone Farm Rift Keys until Min Keys)
            local wantKeyFarm = (wantCycle and XS.keysCount < minKeys) or (xmas.autoFarmKeys == true)
            if wantKeyFarm then
                if (not wantCycle) and XS.keysCount >= minKeys then
                    if xmasOwnedFarm then
                        xmasOwnedFarm = false
                        syncMainFarm(false)
                    end
                    if not xmasKeyGoalNotified then
                        xmasKeyGoalNotified = true
                        notify("Christmas", ("Reached target %d/%d Rift Keys!"):format(XS.keysCount, minKeys), 4)
                    end
                    XS.status = ("Keys Ready (%d/%d)"):format(XS.keysCount, minKeys)
                    task.wait(0.8)
                    return
                end
                xmasKeyGoalNotified = false
                local method = tostring(xmas.keyFarmMethod or "Festive + Bosses")
                xmasOwnedFarm = true
                if method == "World Bosses (30%)" or method == "World Bosses Only (30% Key)" then
                    syncMainFarm(true, "Bosses Only", true, true)
                elseif method == "Festive Mobs (5%)" or method == "Festive Mobs Only" then
                    syncMainFarm(true, "Festive Mobs (Xmas)", true, false)
                else
                    syncMainFarm(true, "Festive Mobs (Xmas)", true, true)
                end
                local cs = ClientCtx.Combat
                XS.status = ("Key Farm (%d/%d): %s"):format(XS.keysCount, minKeys, tostring(cs and cs.currentTargetName or "Scanning"))
                task.wait(0.5)
                return
            elseif xmasOwnedFarm then
                xmasOwnedFarm = false
                syncMainFarm(false)
            end

            XS.status = ("Overworld · %d Key(s)"):format(XS.keysCount)
            task.wait(0.6)
            return
        end

        -- ====================================================================
        -- PHASE B: INSIDE SNOW RIFT
        -- Order: Auto-Equip Cape -> P1 Warmup -> P2 Escape -> P3 Coalgrin -> P4 Krampus -> P5 Cape -> P6 Mobs -> P7 Patrol
        -- ====================================================================

        -- Auto-Equip White Fur Cape / Krampus Cloak once on Rift entry if owned in bag
        if not xmasCapeEquipTried and XS.hasWarmCape and not XS.wearingWarmCape and XS.capeInstId then
            xmasCapeEquipTried = true
            local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
            if Events and Events.Server and type(Events.Server.Fire) == "function" then
                pcall(function() Events.Server:Fire("InventoryServer", "Equip", XS.capeInstId) end)
                notify("Christmas", "Auto-equipped White Fur Cape for Snow Rift.", 3)
                task.wait(0.35)
            end
        end

        local inBossRm = isInBossRoom(hrp.Position)

        -- Priority 1: Built-in Auto Warmup (triggers whenever warmth actually drops <= 30% outside a Boss Room;
        -- White Fur Cape slows cold drain rather than giving 100% immunity, so never skip warmup if warmth <= 30%!)
        if not inBossRm and XS.warmthPct <= 30 then
            local wp, wd = findNearestWarmSource(hrp.Position)
            if wp then
                XS.busy = true
                XS.status = ("Warming up (%.0fm)"):format(wd or 0)
                if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                moveToCFrame(CFrame.new(wp.X, wp.Y + 3, wp.Z), false, function()
                    return isAliveEpoch() and wantAnyXmas and not isGuardPaused()
                end)
                local wt = os.clock()
                while isAliveEpoch() and wantAnyXmas and not isGuardPaused()
                    and (tonumber(LocalPlayer:GetAttribute("WarmthK0712zp")) or 1) < 0.92
                    and (os.clock() - wt) < 8 do
                    XS.status = ("Refilling warmth (%d%%)"):format(XS.warmthPct)
                    task.wait(0.25)
                end
                XS.warmupsDone = XS.warmupsDone + 1
                XS.busy = false
                XS.status = "Warmth full"
                task.wait(0.2)
                return
            end
        end

        -- Priority 3: Auto Coalgrin (controlled explicitly by Auto Coalgrin toggle even when Full Auto is ON)
        local wantCoalgrin = (xmas.autoCoalgrin == true)
        if wantCoalgrin then
            -- If Coalgrin is ALREADY alive (woken by us or another player), fight immediately so we never miss 3% ContribMin!
            if XS.coalgrinAlive then
                xmasOwnedFarm = true
                syncMainFarm(true, "Nearest Mob")
                XS.status = "Fighting Coalgrin!"
                task.wait(0.4)
                return
            end

            if not XS.krampusBossAlive then
                local timingMode = tostring(xmas.coalgrinTiming or "Last 3 Min")
                local timingOk = (timingMode == "Immediate") or (XS.timeLeftSec > 0 and XS.timeLeftSec <= 180)
                local snowCenter = Vector3.new(2229, 526, 20070)

                -- If already inside SnowmanRoom, wake Coalgrin immediately!
                if inBossRm and (hrp.Position - snowCenter).Magnitude < 650 then
                    if (os.clock() - snowmanWakeLastAt) >= 12 then
                        snowmanWakeLastAt = os.clock()
                        XS.busy = true
                        XS.status = "Waking Coalgrin in SnowmanRoom..."
                        moveToCFrame(CFrame.new(snowCenter.X, snowCenter.Y + 4, snowCenter.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end, true)
                        task.wait(2.5)
                        XS.busy = false
                        return
                    end
                elseif XS.isRed and timingOk and (os.clock() - (XS._lastCoalgrinWakeAt or 0)) >= 25 then
                    -- Red Rift: Coalgrin sleeps on main island at RedBossSpawnK0812b
                    local wakePos = nil
                    for _, inst in ipairs(Workspace:GetDescendants()) do
                        if inst.Name == "RedBossSpawnK0812b" or inst:GetAttribute("RedBossSpawnK0812b") == true then
                            local p = getObjPos(inst)
                            if p and p.Z > 15000 then wakePos = p; break end
                        end
                    end
                    if wakePos then
                        XS._lastCoalgrinWakeAt = os.clock()
                        XS.busy = true
                        XS.status = ("Waking Red Rift Coalgrin (%.0fm)..."):format((hrp.Position - wakePos).Magnitude)
                        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                        moveToCFrame(CFrame.new(wakePos.X, wakePos.Y + 4, wakePos.Z), false, function()
                            return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                        end)
                        local wt = os.clock()
                        while isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused() and (os.clock() - wt) < 5.5 do
                            XS.status = "Waiting Coalgrin wake..."
                            local mfW = Workspace:FindFirstChild("Mobs")
                            local spawned = false
                            if mfW then
                                for _, m in ipairs(mfW:GetChildren()) do
                                    if m:IsA("Model") and m.Name:lower():find("coalgrin", 1, true) and m:FindFirstChildOfClass("Humanoid") then
                                        spawned = true
                                        break
                                    end
                                end
                            end
                            if spawned then break end
                            task.wait(0.3)
                        end
                        XS.busy = false
                        return
                    end
                elseif (not XS.isRed) and (not inBossRm) then
                    -- Normal Snow Rift:
                    -- 1) First auto-complete Juniper's Snowman Door Key quest (Fragment 1 minigame + Key pickup)
                    --    while Fragment 2 (Golden Lantern mob) is prioritized automatically during mob farming!
                    if XS.snowmanKeyCount == 0 and runJuniperKeyStep(hrp, wantCoalgrin) then
                        task.wait(0.25)
                        return
                    end
                    -- 2) Once holding Snowman Door Key (at timingOk: Last 3 Min or Immediate) OR door already unlocked -> enter Frozen Door!
                    if (os.clock() - frozenDoorLastTryAt) >= 15 then
                        local doorPP, doorPos, doorAct = findFrozenDoor()
                        local isUnlocked = doorPP and (doorAct:find("enter", 1, true) or doorAct:find("open", 1, true))
                        local canUnlock = doorPP and doorAct:find("unlock", 1, true) and XS.snowmanKeyCount >= 1 and timingOk
                        if doorPos and (isUnlocked or canUnlock) then
                            frozenDoorLastTryAt = os.clock()
                            XS.busy = true
                            XS.status = isUnlocked and "Entering Frozen Door..." or "Unlocking Frozen Door..."
                            if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                            local okD = moveToCFrame(CFrame.new(doorPos.X, doorPos.Y + 3, doorPos.Z), false, function()
                                return isAliveEpoch() and (S.xmas and S.xmas.autoCoalgrin == true) and not isGuardPaused()
                            end)
                            if okD and doorPP and doorPP.Parent and doorPP.Enabled then
                                triggerPrompt(doorPP, math.min(math.max(tonumber(doorPP.HoldDuration) or 0.5, 0.3), 2.5))
                                if canUnlock then
                                    -- Frozen Door unlock animation takes 4.8s (DOOR_ANIM.DoorEnd = 4.8)
                                    XS.status = "Frozen Door opening (5s)..."
                                    task.wait(5.2)
                                    local doorPP2 = select(1, findFrozenDoor())
                                    if doorPP2 and doorPP2.Parent and doorPP2.Enabled then
                                        triggerPrompt(doorPP2, math.min(math.max(tonumber(doorPP2.HoldDuration) or 0.4, 0.25), 2.0))
                                        task.wait(1.0)
                                    end
                                else
                                    task.wait(1.2)
                                end
                            end
                            XS.busy = false
                            return
                        end
                    end
                end
            end
        end

        -- Priority 4: Auto Krampus (Enter BossGate -> Wake & Fight Krampus Claus!)
        local wantKrampus = wantCycle or (xmas.autoKrampus == true)
        if wantKrampus then
            if XS.krampusGateFound and XS.krampusGateInst and XS.krampusGateInst ~= enteredGateInst and not krampusRoomCleared then
                ClientCtx.glideToKrampusGate()
                krampusRoomEnteredAt = os.clock()
                task.wait(0.4)
                return
            end
            if XS.krampusBossAlive then
                xmasOwnedFarm = true
                syncMainFarm(true, "Nearest Mob")
                XS.status = "Fighting Krampus Claus!"
                task.wait(0.4)
                return
            end
            -- If inside KrampusRoom and Krampus hasn't woken yet (and room isn't already cleared), move to wake him
            local kRoom = findKrampusRoom()
            if kRoom and not krampusRoomCleared then
                local rSpawn = kRoom:FindFirstChild("RoomSpawn", true)
                local rPos = getObjPos(rSpawn) or getObjPos(kRoom)
                if rPos and (hrp.Position - rPos).Magnitude < 700 then
                    if krampusRoomEnteredAt == 0 then krampusRoomEnteredAt = os.clock() end
                    if (os.clock() - krampusRoomEnteredAt) > 22 and not krampusSeenAliveInRoom then
                        krampusRoomCleared = true
                    else
                        local wakePos = rPos + Vector3.new(-3, 5, -360)
                        if (hrp.Position - wakePos).Magnitude > 140 then
                            XS.busy = true
                            XS.status = "Waking Krampus Claus..."
                            moveToCFrame(CFrame.new(wakePos), false, function() return isAliveEpoch() and wantKrampus and not isGuardPaused() end, true)
                            XS.busy = false
                            task.wait(0.5)
                            return
                        end
                    end
                end
            end
        end

        -- Priority 5: Auto White Fur Cape (collect up to 12 Snow Cotton + craft & equip when 4 Pelt & 2 Wick ready; skipped inside boss rooms)
        if xmas.autoCraftCape and not XS.hasWarmCape and not inBossRm then
            if XS.cottonCount >= 12 and XS.peltCount >= 4 and XS.wickCount >= 2 then
                ClientCtx.craftWhiteFurCapeNow()
                task.wait(0.5)
                return
            elseif XS.cottonCount < 12 then
                local hf = Workspace:FindFirstChild("HerbNodes")
                local bestNode, bestPP, bestPos, bestD = nil, nil, nil, math.huge
                local now = os.clock()
                if hf then
                    for _, node in ipairs(hf:GetChildren()) do
                        if node.Name:lower():find("snow_cotton", 1, true) and (cottonSkipUntil[node] or 0) < now then
                            local pp = node:FindFirstChildWhichIsA("ProximityPrompt", true)
                            if pp and pp.Enabled then
                                local p = getObjPos(pp.Parent) or getObjPos(node)
                                if p and p.Z > 15000 then
                                    local d = (p - hrp.Position).Magnitude
                                    if d < bestD then
                                        bestD, bestNode, bestPP, bestPos = d, node, pp, p
                                    end
                                end
                            end
                        end
                    end
                end
                if bestNode and bestPos then
                    XS.busy = true
                    XS.status = ("Snow Cotton (%.0fm, %d/12)"):format(bestD, XS.cottonCount)
                    if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                    local ok = moveToCFrame(CFrame.new(bestPos.X, bestPos.Y + 2.5, bestPos.Z), false, function()
                        return isAliveEpoch() and xmas.autoCraftCape and not isGuardPaused()
                    end)
                    if ok and bestPP and bestPP.Parent and bestPP.Enabled then
                        triggerPrompt(bestPP, math.min(math.max(tonumber(bestPP.HoldDuration) or 0.3, 0.2), 1.8))
                        XS.cottonPicked = XS.cottonPicked + 1
                    end
                    cottonSkipUntil[bestNode] = os.clock() + 15
                    XS.busy = false
                    return
                end
            end
        end

        -- Priority 6 & 7: Auto Farm Rift Mobs + Early-Break Smart Island Patrol
        local wantRiftFarm = wantCycle or (xmas.autoRiftMobs == true)
        if wantRiftFarm then
            xmasOwnedFarm = true
            syncMainFarm(true, "Nearest Mob")
            local cs = ClientCtx.Combat
            local curTarget = cs and cs.currentTarget
            if curTarget and curTarget.Parent then
                noTargetSince = 0
                XS.status = XS.coalgrinAlive and "Fighting Coalgrin!" or ("Farming: " .. tostring(cs.currentTargetName or curTarget.Name))
            elseif not inBossRm then
                if noTargetSince == 0 then noTargetSince = os.clock() end
                if (os.clock() - noTargetSince) >= 3.0 and (os.clock() - lastPatrolAt) >= 5.5 then
                    local pts = {}
                    for _, inst in ipairs(CollectionService:GetTagged("WarmSourceK0712zp")) do
                        if inst:IsDescendantOf(Workspace) then
                            local p = getObjPos(inst)
                            if p and p.Z > 15000 and p.Y < 350 then table.insert(pts, p) end
                        end
                    end
                    if #pts > 0 then
                        patrolIdx = (patrolIdx % #pts) + 1
                        local wp = pts[patrolIdx]
                        lastPatrolAt = os.clock()
                        noTargetSince = 0
                        XS.busy = true
                        XS.status = ("Patrolling Rift (%.0fm)..."):format((wp - hrp.Position).Magnitude)
                        if type(ClientCtx.clearCombatHold) == "function" then pcall(ClientCtx.clearCombatHold) end
                        moveToCFrame(CFrame.new(wp.X, wp.Y + 4, wp.Z), false, function()
                            if not (isAliveEpoch() and (xmas.autoCycle or xmas.autoRiftMobs) and not isGuardPaused()) then
                                return false
                            end
                            -- Early-break patrol the instant any live Rift mob streams within 320 studs!
                            local lh = getHRP()
                            local mfP = Workspace:FindFirstChild("Mobs")
                            if lh and mfP then
                                for _, m in ipairs(mfP:GetChildren()) do
                                    local mp = getObjPos(m)
                                    if mp and mp.Z > 15000 and (mp - lh.Position).Magnitude <= 320 then
                                        local hm = m:FindFirstChildOfClass("Humanoid")
                                        if hm and hm.Health > 0 then return false end
                                    end
                                end
                            end
                            return true
                        end)
                        XS.busy = false
                        return
                    end
                end
                XS.status = "Scanning Rift mobs..."
            else
                XS.status = krampusRoomCleared and "Boss cleared (returning soon)" or "Inside Boss Room..."
            end
        elseif xmasOwnedFarm then
            xmasOwnedFarm = false
            syncMainFarm(false)
            XS.status = "Ready (In Rift)"
        else
            XS.status = "Ready (In Rift)"
        end

        XS.busy = false
        task.wait(0.4)
    end)

    -- ========================================================================
    -- KAITUN MINING (FRESH ACCOUNT -> LV 30 MITHRIL PICKAXE -> STEALTH MINE)
    -- ========================================================================
    local kaitunWasOn = false
    local kaitunTutDone = false
    local kaitunGearDone = {}
    local kaitunLastEquipAt = 0
    local kaitunLastGuildPollAt = 0
    local kaitunItemDbCache = nil

    local function getKaitunItemInfo(uid)
        if kaitunItemDbCache == nil then
            local ok, gd = pcall(function()
                local mods = ReplicatedStorage:FindFirstChild("Modules")
                local sharedM = mods and mods:FindFirstChild("Shared")
                local gdMod = sharedM and sharedM:FindFirstChild("GameData")
                return gdMod and require(gdMod) or nil
            end)
            kaitunItemDbCache = (ok and type(gd) == "table") and gd or false
        end
        local gd = kaitunItemDbCache
        if type(gd) ~= "table" then return nil end
        if type(gd.func) == "table" and type(gd.func.get) == "function" then
            local ok, info = pcall(gd.func.get, uid)
            if ok and type(info) == "table" then return info end
        end
        return nil
    end

    local function autoEquipBestDroppedGear(myLv)
        local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
        if not Events or not Events.Server or type(Events.Server.Fire) ~= "function" then return end
        local pd = getPlayerDataFolder()
        local eq = pd and pd:FindFirstChild("Equipment")
        if not eq then return end
        local bestBySlot = {}
        local eqBySlot = {}
        for _, item in ipairs(eq:GetChildren()) do
            local uidV = item:FindFirstChild("itemUID") or item:FindFirstChild("UID") or item:FindFirstChild("ItemId")
            local uid = uidV and tostring(uidV.Value or "") or tostring(item.Name)
            local instV = item:FindFirstChild("instanceID") or item:FindFirstChild("InstanceID")
            local instId = instV and tostring(instV.Value or "") or tostring(item.Name)
            local isEqV = item:FindFirstChild("isEquip")
            local isEq = isEqV and isEqV.Value == true
            local info = getKaitunItemInfo(uid)
            local slot = nil
            local score = 0
            local reqLv = 0
            if type(info) == "table" then
                local cat = tostring(info.Type or info.Category or info.Slot or ""):lower()
                reqLv = tonumber(info.Level or info.LevelReq or info.MinLevel) or 0
                if cat:find("helmet", 1, true) or cat:find("head", 1, true) then slot = "Helmet"
                elseif cat:find("chest", 1, true) or cat:find("armor", 1, true) then slot = "Chest"
                elseif cat:find("leg", 1, true) or cat:find("pants", 1, true) then slot = "Legs"
                elseif cat:find("boot", 1, true) or cat:find("feet", 1, true) then slot = "Boots"
                elseif cat:find("sword", 1, true) or cat:find("weapon", 1, true) then slot = "Weapon"
                end
                score = (tonumber(info.Damage or info.Attack or info.Defense or info.HP or info.Health) or 0) * 10 + reqLv * 25
            end
            if slot and reqLv <= myLv and instId ~= "" then
                if isEq then
                    if not eqBySlot[slot] or score > eqBySlot[slot].score then
                        eqBySlot[slot] = { instId = instId, score = score, uid = uid }
                    end
                end
                if not bestBySlot[slot] or score > bestBySlot[slot].score then
                    bestBySlot[slot] = { instId = instId, score = score, uid = uid, isEq = isEq }
                end
            end
        end
        for slot, best in pairs(bestBySlot) do
            local cur = eqBySlot[slot]
            if not best.isEq and (not cur or best.score > cur.score) then
                pcall(function() Events.Server:Fire("InventoryServer", "Equip", best.instId) end)
                task.wait(0.15)
            end
        end
    end

    local function tryCraftKaitunWeapon(checkpointLv)
        local Events = type(ClientCtx.getEvents) == "function" and ClientCtx.getEvents() or nil
        if not Events or not Events.Server or type(Events.Server.Fire) ~= "function" then return false end
        local pd = getPlayerDataFolder()
        if not pd then return false end
        local recipe = (checkpointLv >= 30)
            and { uid = "mithril_sword", label = "Mithril Sword", req = { mithril_bar = 4, heavy_leather = 2, sapphire = 1, mantis_blade = 2 } }
            or  { uid = "iron_sword",    label = "Iron Sword",    req = { iron_bar = 4, medium_leather = 2 } }

        -- Check if already owned
        local eq = pd:FindFirstChild("Equipment")
        if eq then
            for _, item in ipairs(eq:GetChildren()) do
                local uidV = item:FindFirstChild("itemUID") or item:FindFirstChild("UID")
                if uidV and tostring(uidV.Value) == recipe.uid then
                    local isEqV = item:FindFirstChild("isEquip")
                    local instV = item:FindFirstChild("instanceID")
                    if instV and not (isEqV and isEqV.Value == true) then
                        pcall(function() Events.Server:Fire("InventoryServer", "Equip", tostring(instV.Value)) end)
                    end
                    return true
                end
            end
        end

        -- Check material counts (only craft if materials are already on hand so we never stall leveling)
        local counts = {}
        for _, folderName in ipairs({ "Materials", "Items", "Inventory", "Resources" }) do
            local f = pd:FindFirstChild(folderName)
            if f then
                for _, ch in ipairs(f:GetChildren()) do
                    local id = ch:FindFirstChild("itemUID") and tostring(ch.itemUID.Value) or tostring(ch.Name)
                    local amt = ch:IsA("ValueBase") and tonumber(ch.Value)
                        or (ch:FindFirstChild("Amount") and tonumber(ch.Amount.Value))
                        or (ch:FindFirstChild("Count") and tonumber(ch.Count.Value)) or 1
                    counts[id] = (counts[id] or 0) + (amt or 0)
                end
            end
        end
        for matId, need in pairs(recipe.req) do
            if (counts[matId] or 0) < need then
                return false
            end
        end

        QS.kaitunStatus = "Crafting " .. recipe.label .. " at Sutz..."
        travelToNPC("Sutz the Blacksmith", 12)
        pcall(function() Events.Server:Fire("CraftingServer", "Craft", recipe.uid) end)
        task.wait(0.8)
        autoEquipBestDroppedGear(checkpointLv)
        notify("Kaitun Mining", "Crafted & equipped " .. recipe.label .. "!", 3)
        return true
    end

    local function runKaitunTutorialSkip()
        local adv = getAddonRemote("AdventurerFn")
        if not adv or not adv:IsA("RemoteFunction") then
            kaitunTutDone = true
            return true
        end
        local okA, stA = pcall(function() return adv:InvokeServer("State") end)
        if not okA or type(stA) ~= "table" then return false end
        local step = tostring(stA.tutorial or "done")
        local reg = stA.registered == true
        QS.tutorialStep = step
        QS.registered = reg
        if step == "done" then
            kaitunTutDone = true
            return true
        end
        QS.kaitunPhase = "Tutorial Skip"
        if (not reg) or step == "toBram" then
            QS.kaitunStatus = "Tutorial: Registering at Bram"
            travelToNPC("Bram the Guildmaster")
            pcall(function() adv:InvokeServer("Register") end)
            task.wait(0.5)
            return false
        elseif step == "toBoard" then
            QS.kaitunStatus = "Tutorial: Taking 1st Guild Hunt"
            if type(ClientCtx.clearCombatHold) == "function" then ClientCtx.clearCombatHold() end
            moveToCFrame(CFrame.new(1650, findGroundY(1650, 345, 300), 345), false, function()
                return S.kaitun and S.kaitun.enabled and not isGuardPaused()
            end)
            pollGuildBoard(true)
            task.wait(0.6)
            return false
        elseif step == "quest" then
            QS.kaitunStatus = "Tutorial: Skipping 1st Hunt..."
            local huntName = nil
            local gbFn = getAddonRemote("GuildBoardFn")
            if gbFn and gbFn:IsA("RemoteFunction") then
                local okG, stG = pcall(function() return gbFn:InvokeServer("State") end)
                if okG and type(stG) == "table" and type(stG.Hunts) == "table" then
                    for _, h in ipairs(stG.Hunts) do
                        if type(h) == "table" and h.Status == "active" then
                            huntName = tostring(h.Id or h.Name or h.Mob or "")
                            break
                        end
                    end
                end
            end
            local okSkip, resSkip = pcall(function() return adv:InvokeServer("SkipQuest", huntName) end)
            if okSkip and type(resSkip) == "table" and resSkip.ok then
                kaitunTutDone = true
                notify("Kaitun Mining", "Tutorial skipped cleanly!", 3)
                task.wait(0.4)
                return true
            end
            task.wait(0.6)
            return false
        elseif step == "finishing" then
            QS.kaitunStatus = "Tutorial: Completing..."
            pcall(function() adv:InvokeServer("Done") end)
            kaitunTutDone = true
            task.wait(0.4)
            return true
        end
        return false
    end

    spawnLoop("KaitunMining", function()
        if ClientCtx.IsFreeEdition then
            if S.kaitun then S.kaitun.enabled = false end
            task.wait(5)
            return
        end
        local K = S.kaitun
        if not K or not K.enabled then
            if kaitunWasOn then
                kaitunWasOn = false
                S.gather.mineEnabled = false
                S.gather.autoUpgradeTools = false
                S.quests.autoGuildBoard = false
                S.farm.instaKill = false
                if type(ClientCtx.clearCombatHold) == "function" then ClientCtx.clearCombatHold() end
                QS.kaitunPhase = "Idle"
                QS.kaitunStatus = "Off"
            end
            task.wait(0.6)
            return
        end

        kaitunWasOn = true
        -- Keep AFK survivability & combat basics active while Kaitun runs on fresh/alt accounts
        S.player.autoRespawn = true
        S.player.antiAfk = true
        S.farm.autoAttack = true
        S.farm.autoEquip = true
        if isGuardPaused() then
            QS.kaitunStatus = "Paused (Safety Guard)"
            task.wait(0.5)
            return
        end
        if not isLocalAlive() or (type(ClientCtx.isCharacterDeployed) == "function" and not ClientCtx.isCharacterDeployed()) then
            QS.kaitunPhase = "Onboarding"
            QS.kaitunStatus = "Menu / Deploying..."
            task.wait(0.6)
            return
        end

        local myLv = tonumber(getStatVal("Level")) or 1
        local targetLv = math.max(tonumber(K.targetLevel) or 30, 1)
        local pickTier = getBestGatherToolTier("Ore")
        local now = os.clock()

        -- Smart Lv 30+ Resume: jump straight to Mithril Pickaxe (if missing) or Stealth Underground Auto Mine
        if myLv >= targetLv then
            S.quests.autoGuildBoard = false
            S.farm.instaKill = false
            if pickTier < 4 then
                QS.kaitunPhase = "Mithril Pickaxe"
                QS.kaitunStatus = ("Crafting Pickaxe (Tier %d -> 4): %s"):format(pickTier, tostring(QS.toolUpgradeStatus or ""))
                S.gather.mineEnabled = false
                S.gather.stealthUnderground = false
                S.gather.upgradeToolScope = "Pickaxe Only"
                S.gather.autoUpgradeTools = true
                task.wait(0.6)
                return
            end

            if K.gearUpgradeLv30 and not kaitunGearDone[30] then
                kaitunGearDone[30] = true
                if K.autoEquipDrops then pcall(autoEquipBestDroppedGear, myLv) end
                pcall(tryCraftKaitunWeapon, 30)
            end

            QS.kaitunPhase = "Stealth Mining"
            S.gather.autoUpgradeTools = false
            S.gather.ores = true
            S.gather.mineArea = tostring(K.mineArea or "Glimmerdeep Cavern")
            S.gather.stealthUnderground = (K.stealthUnderground ~= false)
            S.gather.stealthDepth = math.clamp(tonumber(K.stealthDepth) or 14, 8, 28)
            local ores = {}
            local anyOre = false
            if type(K.targetOres) == "table" then
                for k, v in pairs(K.targetOres) do
                    if v == true then ores[k] = true; anyOre = true end
                end
            end
            if not anyOre then
                ores["Mithril Ore"] = true
                ores["Eldrite Ore"] = true
            end
            S.gather.oreTargets = ores
            S.gather.mineEnabled = true
            QS.kaitunStatus = ("%s | %s"):format(S.gather.mineArea, tostring(QS.gatherStatus or "Mining"))
            task.wait(0.6)
            return
        end

        -- Phase 1: Tutorial Skip (Register Bram -> Take 1st Hunt -> SkipQuest)
        if not kaitunTutDone then
            if not runKaitunTutorialSkip() then
                task.wait(0.4)
                return
            end
        end

        -- Phase 2b: Lv 15 Gear Checkpoint (Iron Pickaxe Tier 2 + simple Sword craft if mats available + best drops)
        if myLv >= 15 and K.gearUpgradeLv15 and not kaitunGearDone[15] then
            if pickTier < 2 then
                QS.kaitunPhase = "Lv 15 Gear"
                QS.kaitunStatus = ("Iron Pickaxe (Tier %d -> 2): %s"):format(pickTier, tostring(QS.toolUpgradeStatus or ""))
                S.quests.autoGuildBoard = false
                S.gather.mineEnabled = false
                S.gather.upgradeToolScope = "Pickaxe Only"
                S.gather.autoUpgradeTools = true
                task.wait(0.6)
                return
            end
            S.gather.autoUpgradeTools = false
            kaitunGearDone[15] = true
            if K.autoEquipDrops then pcall(autoEquipBestDroppedGear, myLv) end
            pcall(tryCraftKaitunWeapon, 15)
        end

        -- Phase 2a: Lv 1 -> 30 Grind (InstaKill + Highest-XP Non-Boss Guild Hunt + Auto Promote)
        S.gather.mineEnabled = false
        S.gather.autoUpgradeTools = false
        S.farm.instaKill = true
        S.quests.autoGuildBoard = true
        S.quests.autoAcceptPromo = true
        S.quests.preferHuntType = "Non-Boss Only"
        S.quests.preferHuntTarget = "Highest XP (Non-Boss)"

        if K.autoEquipDrops and (now - kaitunLastEquipAt) >= 15 then
            kaitunLastEquipAt = now
            pcall(autoEquipBestDroppedGear, myLv)
        end

        if (now - kaitunLastGuildPollAt) >= 4.0 or not (ClientCtx.Combat and ClientCtx.Combat.activeHuntMob) then
            kaitunLastGuildPollAt = now
            pollGuildBoard(true)
        end

        QS.kaitunPhase = ("Leveling Lv %d/%d"):format(myLv, targetLv)
        local huntMob = ClientCtx.Combat and ClientCtx.Combat.activeHuntMob
        if huntMob and huntMob ~= "" then
            QS.kaitunStatus = tostring(QS.activeHuntText or ("Hunting " .. huntMob))
            fightMobType(huntMob)
            task.wait(0.12)
            return
        end

        QS.kaitunStatus = "Waiting Guild Board hunt..."
        task.wait(0.5)
    end)
end)() end
