-- ============================================================================
-- Game/SaveData.lua - Persistent JSON Save: Scores, Settings, Top-10
-- Escape Leaderboard (with 5 Horror NPCs) & Collectible Horror Lore Archives
-- ============================================================================

local Config = require("Game.Config")

local SaveData = {}

local SAVE_FILE = "nightmare_corridor_save.json"

---@class UserSettings
---@field bgmVolume number 0.0..1.0
---@field sfxVolume number 0.0..1.0
---@field touchSens string "low" | "medium" | "high"
---@field graphicsMode string "power" | "cinematic"
---@field vibration boolean

---@class LeaderboardEntry
---@field nameZh string
---@field nameEn string
---@field charId string "male" | "female"
---@field diffId string "easy" | "normal" | "hard"
---@field distance integer
---@field score integer
---@field isNpc boolean

---@class SaveRecord
---@field bestScore integer
---@field bestDistance integer
---@field totalRuns integer
---@field language string
---@field difficulty string
---@field character string
---@field settings UserSettings
---@field unlockedLore table<string, boolean>
---@field leaderboard LeaderboardEntry[]

---@return LeaderboardEntry[]
local function DefaultNpcLeaderboard()
    return {
        { nameZh = "無頭驗屍官", nameEn = "HEADLESS CORONER", charId = "male",   diffId = "hard",   distance = 920, score = 18600, isNpc = true },
        { nameZh = "09號逃逸體", nameEn = "SUBJECT-09",       charId = "female", diffId = "hard",   distance = 685, score = 13200, isNpc = true },
        { nameZh = "深淵潛水員", nameEn = "ABYSS DIVER",      charId = "male",   diffId = "normal", distance = 510, score =  8450, isNpc = true },
        { nameZh = "殘缺人偶師", nameEn = "DOLLMAKER",        charId = "female", diffId = "normal", distance = 340, score =  5120, isNpc = true },
        { nameZh = "失蹤巡夜警", nameEn = "LOST WATCHMAN",    charId = "male",   diffId = "easy",   distance = 195, score =  2480, isNpc = true },
    }
end

---@type SaveRecord
local data_ = {
    bestScore = 0,
    bestDistance = 0,
    totalRuns = 0,
    language = "zh-TW",
    difficulty = "normal",
    character = "male",
    settings = {
        bgmVolume = 0.85,
        sfxVolume = 0.90,
        touchSens = "medium",
        graphicsMode = "cinematic",
        vibration = true,
    },
    unlockedLore = {},
    leaderboard = DefaultNpcLeaderboard(),
}

local function SortAndTrimLeaderboard()
    table.sort(data_.leaderboard, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.distance > b.distance
    end)
    while #data_.leaderboard > 10 do
        table.remove(data_.leaderboard)
    end
end

function SaveData.Load()
    if IsServerMode and IsServerMode() then return data_ end
    if not fileSystem:FileExists(SAVE_FILE) then
        SortAndTrimLeaderboard()
        return data_
    end
    local file = File(SAVE_FILE, FILE_READ)
    if file and file:IsOpen() then
        local content = file:ReadString()
        file:Close()
        local ok, parsed = pcall(cjson.decode, content)
        if ok and type(parsed) == "table" then
            data_.bestScore    = math.floor(tonumber(parsed.bestScore) or 0)
            data_.bestDistance = math.floor(tonumber(parsed.bestDistance) or 0)
            data_.totalRuns    = math.floor(tonumber(parsed.totalRuns) or 0)
            if parsed.language == "zh-TW" or parsed.language == "en" then
                data_.language = parsed.language
            end
            if parsed.difficulty == "easy" or parsed.difficulty == "normal" or parsed.difficulty == "hard" then
                data_.difficulty = parsed.difficulty
            end
            if parsed.character == "male" or parsed.character == "female" then
                data_.character = parsed.character
            end

            if type(parsed.settings) == "table" then
                local s = parsed.settings
                local bv = tonumber(s.bgmVolume)
                if bv then data_.settings.bgmVolume = math.max(0.0, math.min(1.0, bv)) end
                local sv = tonumber(s.sfxVolume)
                if sv then data_.settings.sfxVolume = math.max(0.0, math.min(1.0, sv)) end
                if s.touchSens == "low" or s.touchSens == "medium" or s.touchSens == "high" then
                    data_.settings.touchSens = s.touchSens
                end
                if s.graphicsMode == "power" or s.graphicsMode == "cinematic" then
                    data_.settings.graphicsMode = s.graphicsMode
                end
                if type(s.vibration) == "boolean" then
                    data_.settings.vibration = s.vibration
                end
            end

            if type(parsed.unlockedLore) == "table" then
                data_.unlockedLore = {}
                for k, v in pairs(parsed.unlockedLore) do
                    if v == true and type(k) == "string" then
                        data_.unlockedLore[k] = true
                    end
                end
            end

            if type(parsed.leaderboard) == "table" and #parsed.leaderboard > 0 then
                local list = {}
                for i = 1, math.min(10, #parsed.leaderboard) do
                    local e = parsed.leaderboard[i]
                    if type(e) == "table" and tonumber(e.score) then
                        list[#list + 1] = {
                            nameZh = tostring(e.nameZh or "倖存者"),
                            nameEn = tostring(e.nameEn or "SURVIVOR"),
                            charId = (e.charId == "female") and "female" or "male",
                            diffId = (e.diffId == "easy" or e.diffId == "hard") and e.diffId or "normal",
                            distance = math.floor(tonumber(e.distance) or 0),
                            score = math.floor(tonumber(e.score) or 0),
                            isNpc = e.isNpc == true,
                        }
                    end
                end
                if #list > 0 then
                    data_.leaderboard = list
                end
            end
        end
    end
    SortAndTrimLeaderboard()
    return data_
end

function SaveData.Save()
    if IsServerMode and IsServerMode() then return end
    local ok, encoded = pcall(cjson.encode, data_)
    if not ok or not encoded then return end
    local file = File(SAVE_FILE, FILE_WRITE)
    if file and file:IsOpen() then
        file:WriteString(encoded)
        file:Close()
    end
end

---@return SaveRecord
function SaveData.Get()
    return data_
end

---@return UserSettings
function SaveData.GetSettings()
    return data_.settings
end

---@return LeaderboardEntry[]
function SaveData.GetLeaderboard()
    return data_.leaderboard
end

---@param score integer
---@param distance integer
---@param charId? string
---@param diffId? string
---@return boolean isNewRecord
function SaveData.RecordRun(score, distance, charId, diffId)
    local s = math.floor(score)
    local d = math.floor(distance)
    local cId = (charId == "female") and "female" or "male"
    local dId = (diffId == "easy" or diffId == "hard") and diffId or "normal"
    local isNew = false
    data_.totalRuns = data_.totalRuns + 1
    if s > data_.bestScore then
        data_.bestScore = s
        isNew = true
    end
    if d > data_.bestDistance then
        data_.bestDistance = d
    end

    -- Insert into Top-10 Escape Leaderboard if score > 0
    if s > 0 then
        data_.leaderboard[#data_.leaderboard + 1] = {
            nameZh = (cId == "female") and "蘇晚（玩家）" or "林默（玩家）",
            nameEn = (cId == "female") and "CLAIRE (YOU)" or "LEON (YOU)",
            charId = cId,
            diffId = dId,
            distance = d,
            score = s,
            isNpc = false,
        }
        SortAndTrimLeaderboard()
    end

    SaveData.Save()
    return isNew
end

--- Unlock next uncollected Horror Archive file; returns loreId if newly unlocked, nil if all collected
---@return string|nil newlyUnlockedId
function SaveData.UnlockNextLore()
    for i = 1, #Config.LORE_IDS do
        local id = Config.LORE_IDS[i]
        if not data_.unlockedLore[id] then
            data_.unlockedLore[id] = true
            SaveData.Save()
            return id
        end
    end
    return nil
end

---@param loreId string
---@return boolean
function SaveData.IsLoreUnlocked(loreId)
    return data_.unlockedLore[loreId] == true
end

---@return integer unlockedCount, integer totalCount
function SaveData.GetLoreProgress()
    local cnt = 0
    for i = 1, #Config.LORE_IDS do
        if data_.unlockedLore[Config.LORE_IDS[i]] then
            cnt = cnt + 1
        end
    end
    return cnt, #Config.LORE_IDS
end

---@param lang string
function SaveData.SetLanguage(lang)
    data_.language = lang
    SaveData.Save()
end

---@param diff string "easy" | "normal" | "hard"
function SaveData.SetDifficulty(diff)
    if diff == "easy" or diff == "normal" or diff == "hard" then
        data_.difficulty = diff
        SaveData.Save()
    end
end

---@param charId string "male" | "female"
function SaveData.SetCharacter(charId)
    if charId == "male" or charId == "female" then
        data_.character = charId
        SaveData.Save()
    end
end

---@param partial table
function SaveData.UpdateSettings(partial)
    local s = data_.settings
    if partial.bgmVolume ~= nil then s.bgmVolume = math.max(0.0, math.min(1.0, partial.bgmVolume)) end
    if partial.sfxVolume ~= nil then s.sfxVolume = math.max(0.0, math.min(1.0, partial.sfxVolume)) end
    if partial.touchSens == "low" or partial.touchSens == "medium" or partial.touchSens == "high" then
        s.touchSens = partial.touchSens
    end
    if partial.graphicsMode == "power" or partial.graphicsMode == "cinematic" then
        s.graphicsMode = partial.graphicsMode
    end
    if partial.vibration ~= nil then
        s.vibration = (partial.vibration == true)
    end
    SaveData.Save()
end

return SaveData
