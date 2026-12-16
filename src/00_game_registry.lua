-- ============================================================================
-- TITANUS — 00 GAME REGISTRY & DETECTION
-- ============================================================================
-- Detects the current game and stores it for all modules to reference.
-- Add new games here: PlaceId → game key.

local GameRegistry = {}
GameRegistry.__index = GameRegistry

local PLACE_MAP = {
    -- Eld Forge (original game)
    ["102667004801396"] = "eldforge",
    -- Rivals (FPS by Nosniy Games)
    ["17625359962"]     = "rivals",
    -- Death Ball (deflection PvP by Small World Games)
    ["5166944221"]      = "deathball",
    -- Knife Duels
    ["9641502068"]      = "knife_duels",
    -- Link Start (placeholder — fill PlaceId when known)
    -- ["PLACEID_HERE"] = "link_start",
    -- Get to Area 51 (placeholder — fill PlaceId when known)
    -- ["PLACEID_HERE"] = "area51",
}

local GAME_ID_MAP = {
    ["9256885673"] = "eldforge",
}

local GAME_INFO = {
    eldforge = {
        Name        = "Eld Forge",
        ShortName   = "EldForge",
        HasLegacy   = true,
    },
    rivals = {
        Name        = "Rivals",
        ShortName   = "Rivals",
        HasLegacy   = false,
    },
    deathball = {
        Name        = "Death Ball",
        ShortName   = "DeathBall",
        HasLegacy   = false,
    },
    knife_duels = {
        Name        = "Knife Duels",
        ShortName   = "KnifeDuels",
        HasLegacy   = false,
    },
    link_start = {
        Name        = "Link Start",
        ShortName   = "LinkStart",
        HasLegacy   = false,
    },
    area51 = {
        Name        = "Get to Area 51",
        ShortName   = "Area51",
        HasLegacy   = false,
    },
}

local detected = PLACE_MAP[tostring(game.PlaceId)]
                  or GAME_ID_MAP[tostring(game.GameId)]
                  or "unknown"

local info = GAME_INFO[detected] or {
    Name      = "Unknown Game",
    ShortName = "Unknown",
    HasLegacy = false,
}

GameRegistry.CurrentGame   = detected
GameRegistry.GameName      = info.Name
GameRegistry.GameShortName = info.ShortName
GameRegistry.HasLegacy     = info.HasLegacy
GameRegistry.IsSupported   = (detected ~= "unknown")
GameRegistry.PlaceId       = tostring(game.PlaceId)
GameRegistry.GameId        = tostring(game.GameId)
GameRegistry.Info          = GAME_INFO
GameRegistry.PlaceMap      = PLACE_MAP

function GameRegistry:IsGame(key)
    return self.CurrentGame == key
end

function GameRegistry:IsAnyOf(...)
    for _, key in ipairs({...}) do
        if self.CurrentGame == key then return true end
    end
    return false
end

function GameRegistry:AddGame(placeId, key, name)
    PLACE_MAP[tostring(placeId)] = key
    GAME_INFO[key] = { Name = name, ShortName = name:gsub("%s+", ""), HasLegacy = false }
end

-- Export globally so all modules can read it
if type(getgenv) == "function" then
    getgenv().TitanusGame = GameRegistry
else
    _G.TitanusGame = GameRegistry
end

-- Announce
local tag = GameRegistry.IsSupported
    and ("[Titanus] Detected game: %s (PlaceId %s)"):format(GameRegistry.GameName, GameRegistry.PlaceId)
    or  ("[Titanus] Unknown game (PlaceId %s / GameId %s) — universal features only"):format(GameRegistry.PlaceId, GameRegistry.GameId)
print(tag)
