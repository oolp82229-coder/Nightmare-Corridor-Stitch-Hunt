-- ============================================================================
-- main.lua - Nightmare Corridor: Stitched Pursuit (ULTIMATE EDITION)
-- Full Architecture:
--   * 5 Critical Bug Fixes: Single-Queue Non-Overlapping Toasts, Clamped
--     overflow-hidden SAN Bar, Single Static Ward Bar, 1.2s + 18m Post-Portal
--     Protection, 150ms Input Buffering + Single-Finger Continuous Chain Swipes
--   * 6 Seamless Horror Biomes (Slaughterhouse / Puppet / Mirror /
--     Corroded Sub-Morgue / Charred Chapel / Abyssal Bio-Lab)
--   * Dynamic Horror Events (Blackout 2x / Blood Hand Lockdown / Whispers 2x)
--   * Spatial Rift 3-Choice Buffs, 1.2s Desperate Struggle QTE, 6 Lore Tapes,
--     System Settings Modal & Top-10 Escape Leaderboard!
-- ============================================================================

local Config           = require("Game.Config")
local Locale           = require("Game.Locale")
local SaveData         = require("Game.SaveData")
local InputManager     = require("Game.InputManager")
local AudioManager     = require("Game.AudioManager")
local Materials        = require("Game.Materials")
local Props            = require("Game.Props")
local TitleStage       = require("Game.TitleStage")
local WorldBuilder     = require("Game.WorldBuilder")
local PlayerController = require("Game.PlayerController")
local ObstacleManager  = require("Game.ObstacleManager")
local GameUI           = require("Game.GameUI")

-- ============================================================================
-- Global State
-- ============================================================================

---@type Scene
local scene_
---@type Node
local cameraNode_
---@type Camera
local camera_
---@type Node|nil
local warmupRoot_ = nil

local isMobileOrWeb_ = false
local simAccumulator_ = 0.0
local warmupFramesLeft_ = 3

local perfTier_ = 2
local emaFrameDt_ = 0.0166
local perfSampleCount_ = 0
local baseShortSide_ = 720
local vibEnabled_ = true

---@type RiftBuffDef[]
local currentRiftChoices_ = {}

---@class RuntimeGameState
---@field mode string "loading"|"title"|"transition"|"playing"|"rift_choice"|"qte"|"paused"|"gameover"
---@field difficulty string
---@field character string
---@field hp integer
---@field maxHp integer
---@field score number
---@field distance number
---@field bestScore integer
---@field bestDistance integer
---@field speed number
---@field san number
---@field battery number
---@field biomeId integer
---@field portalsCrossed integer
---@field strobesUsed integer
---@field invertWarnTimer number
---@field invertTimer number
---@field invertCooldown number
---@field wardTimer number
---@field wardMax number
---@field portalBannerTimer number
---@field portalFlash number
---@field transitionTimer number
---@field transitionFade number
---@field entryFadeTimer number
---@field jumpscareCooldown number
---@field causeKey string
---@field activeEvent string|nil "blackout"|"bloodhand"|"whispers"|nil
---@field eventTimer number
---@field eventCooldown number
---@field eventLane integer
---@field qteTimer number
---@field qteTaps integer
---@field qteUsesLeft integer
---@field buffStrobeRange number
---@field buffStrobeRefund number
---@field buffAdrenaline number
---@field buffMindAegis integer
---@field buffScoreMult number
GameState = {
    mode = "loading",
    difficulty = "normal",
    character = "male",
    hp = 2,
    maxHp = 2,
    score = 0.0,
    distance = 0.0,
    bestScore = 0,
    bestDistance = 0,
    speed = Config.BASE_SPEED,
    san = Config.SAN_MAX,
    battery = Config.STROBE_START,
    biomeId = Config.BIOME_SLAUGHTER,
    portalsCrossed = 0,
    strobesUsed = 0,
    invertWarnTimer = 0.0,
    invertTimer = 0.0,
    invertCooldown = 10.0,
    wardTimer = 0.0,
    wardMax = Config.SAN_TALISMAN_WARD_TIME,
    portalBannerTimer = 0.0,
    portalFlash = 0.0,
    transitionTimer = 0.0,
    transitionFade = 1.0,
    entryFadeTimer = 0.0,
    jumpscareCooldown = 14.0,
    causeKey = "cause_monster",
    activeEvent = nil,
    eventTimer = 0.0,
    eventCooldown = 26.0,
    eventLane = 0,
    qteTimer = 0.0,
    qteTaps = 0,
    qteUsesLeft = 2,
    buffStrobeRange = 0.0,
    buffStrobeRefund = 0.0,
    buffAdrenaline = 1.0,
    buffMindAegis = 0,
    buffScoreMult = 1.0,
}

---@param style "light"|"medium"|"heavy"
local function Vibrate(style)
    if vibEnabled_ and sdk and sdk.VibrateShort then
        pcall(sdk.VibrateShort, sdk, style)
    end
end

--- Bug #2 Helper: Clamp SAN strictly inside [0, 100]!
---@param delta number
local function AdjustSan(delta)
    GameState.san = math.max(0.0, math.min(Config.SAN_MAX, GameState.san + delta))
end

-- ============================================================================
-- Performance, Graphics Settings & 6-Biome Pre-Warming
-- ============================================================================

---@param tier integer
local function ApplyPerfTier(tier)
    perfTier_ = tier
    WorldBuilder.SetPerfTier(tier)
    ObstacleManager.SetPerfTier(tier)
    local overlay = GameUI.GetOverlay()
    if overlay then overlay:SetPerfTier(tier) end
    if renderer.SetMaxRenderShortSide then
        local scale = (tier == 2) and 1.0 or ((tier == 1) and 0.88 or 0.76)
        renderer:SetMaxRenderShortSide(math.max(360, math.floor(baseShortSide_ * scale)))
    end
end

local function ApplyUserSettings()
    local s = SaveData.GetSettings()
    AudioManager.SetVolumes(s.bgmVolume, s.sfxVolume)
    InputManager.SetSensitivity(s.touchSens)
    vibEnabled_ = s.vibration
    PlayerController.SetVibrationEnabled(s.vibration)

    local cinematic = (s.graphicsMode ~= "power")
    WorldBuilder.SetGraphicsMode(s.graphicsMode)
    local overlay = GameUI.GetOverlay()
    if overlay then overlay:SetCinematicMode(cinematic) end

    if isMobileOrWeb_ then
        renderer:SetDrawShadows(false)
        PlayerController.SetShadowsEnabled(false)
        ApplyPerfTier(cinematic and 1 or 0)
    else
        renderer:SetDrawShadows(cinematic)
        PlayerController.SetShadowsEnabled(cinematic)
        ApplyPerfTier(cinematic and 2 or 0)
    end
end

local function ConfigureRendererPerformance()
    renderer:SetHDRRendering(true)
    local platform = GetPlatform()
    isMobileOrWeb_ = (platform == "Android" or platform == "iOS" or platform == "HarmonyOS" or platform == "Web")

    local dpr = math.max(1.0, graphics:GetDPR())
    local maxDpr = isMobileOrWeb_ and Config.MOBILE_MAX_DPR or Config.DESKTOP_MAX_DPR
    local shortSide = math.max(360, math.min(graphics:GetWidth(), graphics:GetHeight()))
    local dprLimited = math.floor(shortSide * math.min(1.0, maxDpr / dpr))
    local platformCap = isMobileOrWeb_ and Config.MOBILE_MAX_SHORT_SIDE or Config.DESKTOP_MAX_SHORT_SIDE
    baseShortSide_ = math.max(360, math.min(dprLimited, platformCap))

    if renderer.SetMaxRenderShortSide then
        renderer:SetMaxRenderShortSide(baseShortSide_)
    end
    if not isMobileOrWeb_ then
        renderer:SetReuseShadowMaps(true)
        renderer:SetShadowMapSize(512)
        renderer:SetShadowQuality(SHADOWQUALITY_PCF_16BIT)
        renderer:SetShadowPCFSamples(4)
    end
    renderer:SetMinInstances(2)
    print(string.format("[Perf] Platform=%s | DPR=%.2f (cap<=%.1f) | ShortSide=%d",
        tostring(platform), dpr, maxDpr, baseShortSide_))
end

local function UpdatePerfGovernor(rawDt)
    if GameState.mode ~= "playing" or rawDt <= 0.0 or rawDt > 0.25 then return end
    emaFrameDt_ = emaFrameDt_ * 0.94 + rawDt * 0.06
    perfSampleCount_ = perfSampleCount_ + 1
    if perfSampleCount_ >= 90 then
        perfSampleCount_ = 0
        if emaFrameDt_ > 0.022 and perfTier_ > 0 then
            ApplyPerfTier(perfTier_ - 1)
        end
    end
end

-- Pre-warm ALL 6 biomes + special shaders during Loading screen (ZERO realm-switch hitch!)
local function MountShaderWarmupRig()
    warmupRoot_ = scene_:CreateChild("ShaderWarmupRoot", LOCAL)
    warmupRoot_.position = Vector3(0.0, 1.58, -79.2)
    local planeModel = cache:GetResource("Model", "Models/Plane.mdl")
    local mats = {
        "vertexMatte", "vertexFlesh", "vertexGlowRed", "vertexGlowViolet",
        "slaughterFloor", "slaughterWall", "puppetFloor", "mirrorWall", "mirrorFloor",
        "morgueFloor", "morgueWall", "chapelFloor", "chapelWall", "stainedGlass",
        "labFloor", "labWall", "bioTankGlass", "bloodFluid", "hallucination",
        "riftPortal", "flashlightCone",
    }
    for i = 1, #mats do
        local n = warmupRoot_:CreateChild("Warm_" .. i, LOCAL)
        n.position = Vector3((i - 11) * 0.05, 0.0, 0.0)
        n.rotation = Quaternion(-90, Vector3.RIGHT)
        n.scale = Vector3(0.04, 0.04, 0.04)
        local sm = n:CreateComponent("StaticModel")
        sm.model = planeModel
        sm.material = Materials.Get(mats[i])
        sm.castShadows = false
    end
end

local function DestroyShaderWarmupRig()
    if warmupRoot_ ~= nil then
        warmupRoot_:Remove()
        warmupRoot_ = nil
        print("[Warmup] All 6 Biomes, Shaders, Offscreen Caches & PCM Audio Pre-Warmed!")
    end
end

-- ============================================================================
-- Protagonist, Difficulty & Dynamic Events Helpers
-- ============================================================================

---@return DifficultyConfig
local function GetDiffCfg()
    return Config.DIFFICULTIES[GameState.difficulty] or Config.DIFFICULTIES.normal
end

local function ApplyActiveDifficulty()
    local dCfg = GetDiffCfg()
    WorldBuilder.ApplyDifficulty(dCfg)
    PlayerController.ApplyDifficulty(dCfg)
    ObstacleManager.ApplyDifficulty(dCfg)
    local overlay = GameUI.GetOverlay()
    if overlay then overlay:SetVignetteScale(dCfg.vignetteScale) end
end

local function ApplyActiveCharacter()
    local charId = GameState.character
    TitleStage.SetCharacter(charId)
    PlayerController.SetCharacter(charId)
    WorldBuilder.SetCharacter(charId)
    GameUI.SetCharacter(charId)
end

---@param charId string
function SelectCharacter(charId)
    if charId ~= "male" and charId ~= "female" then return end
    AudioManager.Unlock()
    GameState.character = charId
    SaveData.SetCharacter(charId)
    ApplyActiveCharacter()
    AudioManager.Play("horror_diff_tick", 0.75, (charId == "female") and 1.15 or 0.92)
    Vibrate("light")
end

---@param diffId string
function SelectDifficulty(diffId)
    if not Config.DIFFICULTIES[diffId] then return end
    AudioManager.Unlock()
    GameState.difficulty = diffId
    SaveData.SetDifficulty(diffId)
    GameUI.SetDifficulty(diffId)
    ApplyActiveDifficulty()
    AudioManager.Play("horror_diff_tick", 0.78)
    Vibrate("light")
end

local function TriggerJumpscare(duration)
    local overlay = GameUI.GetOverlay()
    if overlay then overlay:TriggerJumpscare(duration or 0.44) end
    PlayerController.AddShake(0.68)
    AudioManager.Play("horror_jumpscare", 0.95)
    Vibrate("heavy")
end

local function EndActiveEvent()
    if GameState.activeEvent == "blackout" then
        WorldBuilder.SetBlackout(false)
    elseif GameState.activeEvent == "bloodhand" then
        ObstacleManager.SetLockedLane(0)
    end
    GameState.activeEvent = nil
    GameState.eventTimer = 0.0
    GameState.eventLane = 0
end

local function TriggerRandomHorrorEvent()
    EndActiveEvent()
    local roll = math.random(1, 3)
    if roll == 1 then
        GameState.activeEvent = "blackout"
        GameState.eventTimer = Config.EVENT_DURATIONS.blackout
        WorldBuilder.SetBlackout(true)
        AudioManager.Play("horror_blackout", 0.92)
        Vibrate("medium")
    elseif roll == 2 then
        GameState.activeEvent = "bloodhand"
        GameState.eventTimer = Config.EVENT_DURATIONS.bloodhand
        -- Seal a lane that player is NOT standing on for fair split-second reaction!
        local pLane = PlayerController.GetLane()
        local cand = {}
        for l = 1, 3 do if l ~= pLane then cand[#cand + 1] = l end end
        local sealLane = cand[math.random(1, #cand)]
        GameState.eventLane = sealLane
        ObstacleManager.SetLockedLane(sealLane)
        AudioManager.Play("horror_growl", 0.90, 0.85)
        Vibrate("medium")
    else
        GameState.activeEvent = "whispers"
        GameState.eventTimer = Config.EVENT_DURATIONS.whispers
        AudioManager.Play("horror_whisper", 0.88)
    end
    GameState.eventCooldown = Config.EVENT_MIN_COOLDOWN + math.random() * (Config.EVENT_MAX_COOLDOWN - Config.EVENT_MIN_COOLDOWN)
end

-- ============================================================================
-- Spatial Rift 3-Choice Buff System (空間撕裂・局內三選一強化)
-- ============================================================================

local function OpenRiftBuffChoice()
    -- Draw 3 distinct random buffs from Config.RIFT_BUFFS
    local pool = {}
    for i = 1, #Config.RIFT_BUFFS do pool[i] = Config.RIFT_BUFFS[i] end
    for i = #pool, 2, -1 do
        local j = math.random(1, i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    currentRiftChoices_ = { pool[1], pool[2], pool[3] }
    GameUI.ShowRiftChoices(currentRiftChoices_)
    GameState.mode = "rift_choice"
    InputManager.SetGameplaySwipeEnabled(false)
    GameUI.SetMode("rift_choice")
end

---@param choiceIdx integer 1..3
function PickRiftBuff(choiceIdx)
    if GameState.mode ~= "rift_choice" then return end
    local def = currentRiftChoices_[choiceIdx]
    if def == nil then return end

    AudioManager.Play("horror_buff", 0.88)
    Vibrate("medium")

    if def.id == "overload" then
        GameState.buffStrobeRange = GameState.buffStrobeRange + 18.0
        GameState.buffStrobeRefund = GameState.buffStrobeRefund + 6.0
    elseif def.id == "adrenaline" then
        GameState.buffAdrenaline = math.min(1.75, GameState.buffAdrenaline + 0.25)
        PlayerController.SetAdrenalineMult(GameState.buffAdrenaline)
        AdjustSan(15.0)
    elseif def.id == "mindaegis" then
        GameState.buffMindAegis = GameState.buffMindAegis + 1
        AdjustSan(20.0)
    elseif def.id == "bloodpact" then
        GameState.buffScoreMult = GameState.buffScoreMult + 0.35
        GameState.battery = math.min(Config.STROBE_MAX, GameState.battery + 25.0)
    elseif def.id == "secondwind" then
        if GameState.hp < GameState.maxHp then
            GameState.hp = GameState.hp + 1
        else
            GameState.wardMax = 6.0
            GameState.wardTimer = 6.0
        end
    end

    GameUI.ShowToast("★ " .. Locale.T(def.titleKey), def.accentRGBA)
    -- Resume gameplay immediately with post-portal 1.2s invulnerability still active!
    GameState.mode = "playing"
    InputManager.SetGameplaySwipeEnabled(true)
    GameUI.SetMode("playing")
end

-- ============================================================================
-- Desperate Struggle 1.2s QTE Escape (死裡逃生・極限 QTE)
-- ============================================================================

local function BeginDesperateQte()
    GameState.mode = "qte"
    GameState.qteTimer = Config.QTE_DURATION
    GameState.qteTaps = 0
    GameState.qteUsesLeft = math.max(0, GameState.qteUsesLeft - 1)
    InputManager.Reset()
    InputManager.SetGameplaySwipeEnabled(false)
    InputManager.SetQteMode(true)
    AudioManager.Play("horror_growl", 1.0, 0.85)
    Vibrate("heavy")
    GameUI.UpdateQte(GameState.qteTimer, 0.0)
    GameUI.SetMode("qte")
end

function HandleQteTap()
    if GameState.mode ~= "qte" then return end
    GameState.qteTaps = GameState.qteTaps + 1
    AudioManager.Play("horror_qte_hit", 0.86, 0.95 + GameState.qteTaps * 0.06)
    Vibrate("light")

    local prog = math.min(1.0, GameState.qteTaps / Config.QTE_TAPS_REQUIRED)
    GameUI.UpdateQte(GameState.qteTimer, prog)

    if GameState.qteTaps >= Config.QTE_TAPS_REQUIRED then
        -- BREAK FREE SUCCESS! Restore 1 HP if player entered QTE at 0 HP!
        local dCfg = GetDiffCfg()
        if GameState.hp <= 0 then GameState.hp = 1 end
        GameState.score = GameState.score + Config.QTE_SUCCESS_SCORE * dCfg.scoreMult * GameState.buffScoreMult
        AdjustSan(18.0)
        PlayerController.TriggerQteEscape()
        ObstacleManager.ClearPortalSafeZone(PlayerController.GetPosition().z, 15.0)
        InputManager.SetQteMode(false)
        InputManager.SetGameplaySwipeEnabled(true)
        GameState.mode = "playing"
        GameUI.SetMode("playing")
        GameUI.ShowToast(Locale.T("qte_success"), { 255, 224, 96, 255 })
    end
end

-- ============================================================================
-- Game Loop State Machine
-- ============================================================================

function BeginTitleTransition()
    if GameState.mode ~= "title" then return end
    if GameUI.IsModalOpen() then return end
    if not AudioManager.IsReady() then return end

    AudioManager.Unlock()
    AudioManager.Play("horror_start_boom", 0.90)
    AudioManager.CrossfadeToGame(Config.AUDIO_CROSSFADE_DURATION)
    Vibrate("medium")

    GameState.mode = "transition"
    GameState.transitionTimer = 0.0
    GameState.transitionFade = 0.0
    InputManager.SetGameplaySwipeEnabled(false)
    GameUI.SetMode("transition")
end

function StartNewRun()
    local dCfg = GetDiffCfg()
    print(string.format("[NightmareCorridor] Start run | Hero=%s | Difficulty=%s | HP=%d",
        GameState.character, dCfg.id, dCfg.maxHp))

    AudioManager.Unlock()
    if AudioManager.GetActiveTrack() ~= "game" then
        AudioManager.CrossfadeToGame(Config.AUDIO_CROSSFADE_DURATION)
    else
        AudioManager.SetGameBgmGain(0.86, 0.55)
    end

    TitleStage.Unmount()
    EndActiveEvent()
    ApplyActiveDifficulty()
    WorldBuilder.SetTitleMode(false)
    WorldBuilder.Reset()
    PlayerController.SetActive(true)
    PlayerController.SetCharacter(GameState.character)
    WorldBuilder.SetCharacter(GameState.character)
    PlayerController.Reset()
    ObstacleManager.SetActive(true)
    ObstacleManager.Reset()
    ApplyUserSettings()
    GameUI.ResetHUDCache()

    local overlay = GameUI.GetOverlay()
    if overlay then
        overlay:ResetFX()
        overlay:SetVignetteScale(dCfg.vignetteScale)
    end

    simAccumulator_ = 0.0
    perfSampleCount_ = 0
    emaFrameDt_ = 0.0166
    InputManager.Reset()
    InputManager.SetQteMode(false)
    InputManager.SetGameplaySwipeEnabled(true)

    GameState.mode = "playing"
    GameState.maxHp = dCfg.maxHp
    GameState.hp = dCfg.maxHp
    GameState.score = 0.0
    GameState.distance = 0.0
    GameState.speed = dCfg.baseSpeed
    GameState.san = Config.SAN_MAX
    GameState.battery = Config.STROBE_START
    GameState.biomeId = Config.BIOME_SLAUGHTER
    GameState.portalsCrossed = 0
    GameState.strobesUsed = 0
    GameState.invertWarnTimer = 0.0
    GameState.invertTimer = 0.0
    GameState.invertCooldown = dCfg.invertCooldown * 0.7
    GameState.wardTimer = 0.0
    GameState.wardMax = Config.SAN_TALISMAN_WARD_TIME
    GameState.portalBannerTimer = 0.0
    GameState.portalFlash = 0.0
    GameState.entryFadeTimer = 0.40
    GameState.transitionFade = 0.80
    GameState.jumpscareCooldown = (dCfg.id == "hard") and 9.0 or 14.0
    GameState.causeKey = "cause_monster"

    GameState.activeEvent = nil
    GameState.eventTimer = 0.0
    GameState.eventCooldown = 22.0 + math.random() * 8.0
    GameState.eventLane = 0
    GameState.qteTimer = 0.0
    GameState.qteTaps = 0
    GameState.qteUsesLeft = (dCfg.id == "hard") and 0 or 2

    GameState.buffStrobeRange = 0.0
    GameState.buffStrobeRefund = 0.0
    GameState.buffAdrenaline = 1.0
    GameState.buffMindAegis = 0
    GameState.buffScoreMult = 1.0

    GameUI.SetCharacter(GameState.character)
    GameUI.SetMode("playing")
end

function ReturnToTitle()
    print("[NightmareCorridor] Returning to Title Screen (clean reset + reverse PCM crossfade)")
    AudioManager.Unlock()
    AudioManager.Play("ui_click", 0.72)
    Vibrate("light")

    EndActiveEvent()
    ObstacleManager.Reset()
    ObstacleManager.SetActive(false)
    PlayerController.Reset()
    PlayerController.SetActive(false)
    WorldBuilder.Reset()
    WorldBuilder.SetTitleMode(true)
    InputManager.Reset()
    InputManager.SetQteMode(false)
    InputManager.SetGameplaySwipeEnabled(false)
    GameUI.ResetHUDCache()

    local overlay = GameUI.GetOverlay()
    if overlay then
        overlay:ResetFX()
        overlay:SetVignetteScale(1.0)
    end

    simAccumulator_ = 0.0
    GameState.mode = "title"
    GameState.score = 0.0
    GameState.distance = 0.0
    GameState.speed = GetDiffCfg().baseSpeed
    GameState.san = Config.SAN_MAX
    GameState.battery = Config.STROBE_START
    GameState.biomeId = Config.BIOME_SLAUGHTER
    GameState.invertWarnTimer = 0.0
    GameState.invertTimer = 0.0
    GameState.wardTimer = 0.0
    GameState.portalBannerTimer = 0.0
    GameState.portalFlash = 0.0
    GameState.transitionTimer = 0.0
    GameState.entryFadeTimer = 0.0
    GameState.transitionFade = 0.85

    TitleStage.SetCharacter(GameState.character)
    TitleStage.Mount()
    AudioManager.CrossfadeToTitle(Config.AUDIO_CROSSFADE_DURATION)
    GameUI.UpdateBestBanner(GameState.bestScore, GameState.bestDistance)
    GameUI.SetCharacter(GameState.character)
    GameUI.SetDifficulty(GameState.difficulty)
    GameUI.SetMode("title")
end

function TriggerStrobeAction()
    if GameState.mode ~= "playing" then return end
    if GameState.battery < Config.STROBE_MAX - 0.1 then return end

    local dCfg = GetDiffCfg()
    GameState.battery = 0.0
    GameState.strobesUsed = GameState.strobesUsed + 1
    AdjustSan(Config.SAN_STROBE_RESTORE)
    GameState.invertTimer = 0.0
    GameState.invertWarnTimer = 0.0

    PlayerController.TriggerStrobe()
    local cleared = ObstacleManager.ClearAheadWithStrobe(PlayerController.GetPosition().z, GameState.buffStrobeRange)
    if cleared > 0 then
        local mult = dCfg.scoreMult * GameState.buffScoreMult * ((GameState.activeEvent == "blackout") and 2.0 or 1.0)
        GameState.score = GameState.score + cleared * Config.SCORE_STROBE_KILL * mult
        if GameState.buffStrobeRefund > 0.0 then
            GameState.battery = math.min(Config.STROBE_MAX, GameState.battery + cleared * GameState.buffStrobeRefund)
        end
    end
    GameUI.ShowToast(Locale.T("toast_strobe"), { 130, 238, 255, 255 })
end

---@param causeKey string
local function TriggerGameOver(causeKey)
    if GameState.mode == "gameover" then return end
    EndActiveEvent()
    GameState.mode = "gameover"
    GameState.hp = 0
    GameState.causeKey = causeKey
    GameState.invertTimer = 0.0
    GameState.invertWarnTimer = 0.0
    simAccumulator_ = 0.0
    InputManager.Reset()
    InputManager.SetQteMode(false)
    InputManager.SetGameplaySwipeEnabled(false)

    local finalScore = math.floor(GameState.score)
    local finalDist  = math.floor(GameState.distance)
    local isNewRecord = SaveData.RecordRun(finalScore, finalDist, GameState.character, GameState.difficulty)
    local rec = SaveData.Get()
    GameState.bestScore = rec.bestScore
    GameState.bestDistance = rec.bestDistance

    AudioManager.Play("horror_death", 1.0)
    AudioManager.SetGameBgmGain(0.36, 0.8)
    TriggerJumpscare(0.46)
    local overlay = GameUI.GetOverlay()
    if overlay then overlay:TriggerScratch() end

    GameUI.ShowGameOver({
        score = finalScore,
        bestScore = rec.bestScore,
        distance = finalDist,
        bestDistance = rec.bestDistance,
        portals = GameState.portalsCrossed,
        strobes = GameState.strobesUsed,
        causeKey = causeKey,
        diffId = GameState.difficulty,
        charId = GameState.character,
        isNewRecord = isNewRecord,
    })
    GameUI.UpdateBestBanner(rec.bestScore, rec.bestDistance)
    GameUI.SetMode("gameover")
end

-- ============================================================================
-- Unified 150ms-Buffered Input Dispatch (Bug #5 Fix!)
-- ============================================================================

---@param dir integer
local function ApplyHorizontalInput(dir)
    if GameState.mode ~= "playing" then return end
    if GameState.invertTimer > 0.0 then dir = -dir end
    PlayerController.MoveLane(dir)
end

---@param dt number
local function ProcessUnifiedInputs(dt)
    InputManager.Tick(dt)

    while true do
        local act = InputManager.PopAction()
        if act == nil then break end

        if GameState.mode == "qte" then
            if act == "qte_tap" or act == "space" or act == "left" or act == "right" or act == "jump" or act == "slide" then
                HandleQteTap()
            end
        elseif GameState.mode == "rift_choice" then
            if act == "key_1" then PickRiftBuff(1)
            elseif act == "key_2" then PickRiftBuff(2)
            elseif act == "key_3" then PickRiftBuff(3)
            end
        elseif GameState.mode == "title" then
            if act == "escape" and GameUI.IsModalOpen() then
                GameUI.CloseModals()
            elseif not GameUI.IsModalOpen() then
                if act == "key_1" then SelectDifficulty("easy")
                elseif act == "key_2" then SelectDifficulty("normal")
                elseif act == "key_3" then SelectDifficulty("hard")
                elseif act == "char_male" or act == "left" then SelectCharacter("male")
                elseif act == "char_female" or act == "right" then SelectCharacter("female")
                elseif act == "space" or act == "confirm" then BeginTitleTransition()
                end
            end
        elseif GameState.mode == "gameover" then
            if act == "space" or act == "confirm" then StartNewRun()
            elseif act == "escape" then ReturnToTitle()
            end
        elseif GameState.mode == "paused" then
            if act == "escape" or act == "pause" then
                GameState.mode = "playing"
                InputManager.SetGameplaySwipeEnabled(true)
                GameUI.SetMode("playing")
                AudioManager.SetGameBgmGain(0.86, 0.5)
            end
        elseif GameState.mode == "playing" then
            if act == "left" then ApplyHorizontalInput(-1)
            elseif act == "right" then ApplyHorizontalInput(1)
            elseif act == "jump" then PlayerController.Jump()
            elseif act == "slide" then PlayerController.Slide()
            elseif act == "space" or act == "strobe" then TriggerStrobeAction()
            elseif act == "escape" or act == "pause" then
                GameState.mode = "paused"
                InputManager.SetGameplaySwipeEnabled(false)
                GameUI.SetMode("paused")
                AudioManager.SetGameBgmGain(0.32, 0.5)
            end
        end
    end
end

-- ============================================================================
-- Engine Lifecycle
-- ============================================================================

function Start()
    math.randomseed(os.time())
    graphics.windowTitle = "噩夢迴廊：縫合追獵 | Nightmare Corridor"
    ConfigureRendererPerformance()

    local saved = SaveData.Load()
    GameState.bestScore = saved.bestScore
    GameState.bestDistance = saved.bestDistance
    GameState.difficulty = saved.difficulty or "normal"
    GameState.character  = saved.character  or "male"
    Locale.SetLang(saved.language)

    scene_ = Scene()
    scene_:CreateComponent("Octree")

    cameraNode_ = scene_:CreateChild("Camera")
    cameraNode_.position = Vector3(0.0, 1.58, -81.52)
    camera_ = cameraNode_:CreateComponent("Camera")
    camera_.nearClip = 0.12
    camera_.farClip = 82.0
    camera_.fov = 50.0
    renderer:SetViewport(0, Viewport:new(scene_, camera_))

    local allowShadows = (not isMobileOrWeb_) and (saved.settings.graphicsMode ~= "power")
    Materials.Init()
    Props.Init()
    WorldBuilder.Init(scene_, isMobileOrWeb_)
    TitleStage.Init(scene_, allowShadows)
    PlayerController.Init(scene_, cameraNode_, allowShadows)
    ObstacleManager.Init(scene_)
    AudioManager.Init(scene_, cameraNode_)

    PlayerController.SetActive(false)
    ObstacleManager.SetActive(false)
    WorldBuilder.SetTitleMode(true)
    TitleStage.SetCharacter(GameState.character)
    TitleStage.Mount()
    MountShaderWarmupRig()

    GameUI.Init({
        onHover = function() AudioManager.Unlock(); AudioManager.Play("ui_hover", 0.55) end,
        onClickSfx = function() AudioManager.Unlock(); AudioManager.Play("ui_click", 0.68); Vibrate("light") end,
        onSelectCharacter = function(charId) SelectCharacter(charId) end,
        onSelectDifficulty = function(diffId) SelectDifficulty(diffId) end,
        onPickBuff = function(idx) PickRiftBuff(idx) end,
        onQteTap = function() HandleQteTap() end,
        onSettingsChanged = function() ApplyUserSettings() end,
        onStart = function() BeginTitleTransition() end,
        onRestart = function() AudioManager.Play("ui_click", 0.72); Vibrate("light"); StartNewRun() end,
        onBackToTitle = function() ReturnToTitle() end,
        onResume = function()
            if GameState.mode == "paused" then
                GameState.mode = "playing"
                InputManager.SetGameplaySwipeEnabled(true)
                GameUI.SetMode("playing")
                AudioManager.SetGameBgmGain(0.86, 0.5)
                AudioManager.Play("ui_click", 0.7)
            end
        end,
        onPause = function()
            if GameState.mode == "playing" then
                GameState.mode = "paused"
                InputManager.SetGameplaySwipeEnabled(false)
                GameUI.SetMode("paused")
                AudioManager.SetGameBgmGain(0.32, 0.5)
                AudioManager.Play("ui_click", 0.7)
            end
        end,
        onStrobe = function() AudioManager.Unlock(); TriggerStrobeAction() end,
        onToggleLang = function()
            AudioManager.Unlock()
            local newLang = Locale.ToggleLang()
            SaveData.SetLanguage(newLang)
            GameUI.RefreshLocale(GameState.bestScore, GameState.bestDistance, GameState.biomeId)
            AudioManager.Play("ui_click", 0.65)
            Vibrate("light")
        end,
        onToggleMute = function()
            AudioManager.Unlock()
            local muted = AudioManager.ToggleMute()
            GameUI.SetMuted(muted)
        end,
    })

    GameUI.UpdateBestBanner(GameState.bestScore, GameState.bestDistance)
    ApplyActiveCharacter()
    GameUI.SetDifficulty(GameState.difficulty)
    ApplyActiveDifficulty()
    ApplyUserSettings()
    GameUI.SetMuted(AudioManager.IsMuted())
    GameUI.SetPreloadReady(false)
    GameState.mode = "loading"
    warmupFramesLeft_ = 3
    GameUI.SetMode("loading")

    InputManager.Init(function() AudioManager.Unlock() end)
    SubscribeToEvent("Update", "HandleUpdate")

    print("=== [NightmareCorridor] ULTIMATE EDITION (6 Biomes + Zero-Bug HUD + QTE + Rift Buffs) Ready ===")
end

function Stop()
    DestroyShaderWarmupRig()
    TitleStage.Unmount()
    InputManager.Shutdown()
    AudioManager.Shutdown()
    GameUI.Shutdown()
end

-- ============================================================================
-- Fixed-Timestep Gameplay Physics Step (60 Hz)
-- ============================================================================

---@param fixedDt number
---@param heartbeat number
local function StepGameplayPhysics(fixedDt, heartbeat)
    if GameState.mode ~= "playing" then return end

    local dCfg = GetDiffCfg()
    local blackoutBonus = (GameState.activeEvent == "blackout") and 2.0 or 1.0
    local totalScoreMult = dCfg.scoreMult * GameState.buffScoreMult * blackoutBonus

    GameState.distance = GameState.distance + GameState.speed * fixedDt
    GameState.speed = math.min(dCfg.maxSpeed, dCfg.baseSpeed + GameState.distance * dCfg.speedRamp)
    GameState.score = GameState.score + GameState.speed * fixedDt * Config.SCORE_PER_METER * totalScoreMult

    local speedSpan = math.max(1.0, dCfg.maxSpeed - dCfg.baseSpeed)
    local speedRatio = math.max(0.0, math.min(1.0, (GameState.speed - dCfg.baseSpeed) / speedSpan))
    local sanRatio = math.max(0.0, math.min(1.0, GameState.san / Config.SAN_MAX))
    local dangerRatio = PlayerController.GetDangerRatio()

    -- Dynamic Horror Event scheduler
    if GameState.activeEvent ~= nil then
        GameState.eventTimer = GameState.eventTimer - fixedDt
        if GameState.eventTimer <= 0.0 then
            EndActiveEvent()
        end
    else
        GameState.eventCooldown = GameState.eventCooldown - fixedDt
        if GameState.eventCooldown <= 0.0 then
            TriggerRandomHorrorEvent()
        end
    end

    local caughtByMonster = PlayerController.Update(
        fixedDt, GameState.speed, GameState.biomeId, sanRatio, heartbeat, true
    )
    local playerPos = PlayerController.GetPosition()

    local strobeFlash = PlayerController.GetStrobeFlash()
    local crossedPortal, newBiomeId = WorldBuilder.Update(
        fixedDt, playerPos, PlayerController.IsSliding(), PlayerController.GetRunCycle(), sanRatio, strobeFlash
    )

    if GameState.portalFlash > 0.0 then
        GameState.portalFlash = math.max(0.0, GameState.portalFlash - fixedDt * 1.8)
    end
    if GameState.portalBannerTimer > 0.0 then
        GameState.portalBannerTimer = math.max(0.0, GameState.portalBannerTimer - fixedDt)
    end

    -- Bug #4 Fix + Rift 3-Choice Buff Trigger!
    if crossedPortal then
        GameState.biomeId = newBiomeId
        GameState.portalFlash = 1.0
        GameState.portalsCrossed = GameState.portalsCrossed + 1
        GameState.score = GameState.score + Config.SCORE_PORTAL * totalScoreMult
        GameState.portalBannerTimer = 3.0

        -- Clear 18m ahead & grant 1.2s post-portal invulnerability shield!
        ObstacleManager.ClearPortalSafeZone(playerPos.z, Config.PORTAL_SAFE_CLEAR_DIST)
        PlayerController.GrantPortalProtection(Config.PORTAL_INVULN_TIME)
        GameUI.ShowToast(Locale.T("portal_shield"), { 126, 232, 255, 255 })

        if newBiomeId == Config.BIOME_MIRROR then
            GameUI.ShowToast(Locale.T("toast_mirror_ghost"), { 135, 224, 255, 255 })
            GameState.jumpscareCooldown = math.min(GameState.jumpscareCooldown, 4.8)
        end
        GameUI.UpdateHUD(0.1, GameState)
        OpenRiftBuffChoice()
        return
    end

    local obsRes = ObstacleManager.Update(
        fixedDt,
        playerPos,
        PlayerController.GetHitboxHeight(),
        PlayerController.IsMidLaneSwitch(),
        PlayerController.IsInvulnerable(),
        GameState.speed,
        GameState.san,
        GameState.battery,
        WorldBuilder.GetNextPortalZ(),
        GameState.biomeId,
        WorldBuilder.GetActiveFogEnd()
    )

    -- Pickups (with Bug #2 SAN clamping, Bug #3 Ward refresh, Whispers 2x heal & Lore Tapes!)
    local healMult = (GameState.activeEvent == "whispers") and 2.0 or 1.0
    if obsRes.pickupKind == "pill" then
        local gain = math.floor(Config.SAN_PILL_RESTORE * healMult)
        AdjustSan(gain)
        GameState.score = GameState.score + Config.SCORE_PILL * totalScoreMult
        AudioManager.Play("horror_pill", 0.85)
        GameUI.ShowToast(string.format(Locale.T("toast_pill"), gain), { 110, 245, 185, 255 })
    elseif obsRes.pickupKind == "talisman" then
        local gain = math.floor(Config.SAN_TALISMAN_RESTORE * healMult)
        AdjustSan(gain)
        -- Bug #3 Fix: Refresh existing ward timer cleanly instead of spawning duplicate UI!
        GameState.wardMax = Config.SAN_TALISMAN_WARD_TIME
        GameState.wardTimer = Config.SAN_TALISMAN_WARD_TIME
        GameState.invertTimer = 0.0
        GameState.invertWarnTimer = 0.0
        GameState.score = GameState.score + Config.SCORE_TALISMAN * totalScoreMult
        AudioManager.Play("horror_talisman", 0.90)
        GameUI.ShowToast(string.format(Locale.T("toast_talisman"), gain), { 255, 215, 92, 255 })
    elseif obsRes.pickupKind == "battery" then
        GameState.battery = math.min(Config.STROBE_MAX, GameState.battery + Config.STROBE_BATTERY_GAIN)
        GameState.score = GameState.score + Config.SCORE_BATTERY * totalScoreMult
        AudioManager.Play("horror_battery", 0.85)
        GameUI.ShowToast(Locale.T("toast_battery"), { 115, 228, 255, 255 })
    elseif obsRes.pickupKind == "tape" then
        GameState.score = GameState.score + Config.SCORE_TAPE * totalScoreMult
        AudioManager.Play("horror_tape", 0.90)
        Vibrate("medium")
        local newLore = SaveData.UnlockNextLore()
        if newLore ~= nil then
            GameUI.ShowToast(string.format(Locale.T("toast_tape_new"), Locale.T(newLore .. "_title")), { 232, 162, 255, 255 })
        else
            GameUI.ShowToast(Locale.T("toast_tape_dup"), { 232, 162, 255, 255 })
        end
    end

    if obsRes.fakeBroken then
        GameState.score = GameState.score + Config.SCORE_HALLUCINATION * totalScoreMult
        PlayerController.AddShake(0.28)
        AudioManager.Play("horror_hallucination", 0.85)
        GameUI.ShowToast(Locale.T("toast_hallucination"), { 228, 132, 255, 255 })
    end

    if obsRes.nearMiss then
        GameState.score = GameState.score + Config.SCORE_NEARMISS * totalScoreMult
        GameState.battery = math.min(Config.STROBE_MAX, GameState.battery + Config.STROBE_NEARMISS_GAIN)
    end

    if obsRes.stumbled then
        AdjustSan(-Config.SAN_STUMBLE_LOSS * dCfg.sanDrainMult)
        PlayerController.TriggerStumble()
        local overlay = GameUI.GetOverlay()
        if overlay then overlay:TriggerScratch() end
        GameUI.ShowToast(Locale.T("toast_stumble"), { 255, 95, 95, 255 })
    end

    if obsRes.hitKind ~= nil then
        local causeMap = {
            guillotine = "cause_guillotine",
            noose      = "cause_noose",
            pit        = "cause_pit",
            zombie     = "cause_zombie",
            barricade  = "cause_barricade",
            bloodhand  = "cause_bloodhand",
        }
        GameState.hp = GameState.hp - 1
        if GameState.hp <= 0 then
            -- Desperate QTE save on lethal hit if non-Hard with QTE charges OR holding Talisman Ward!
            if GameState.qteUsesLeft > 0 or GameState.wardTimer > 0.0 then
                if GameState.wardTimer > 0.0 then GameState.wardTimer = 0.0 end
                GameState.causeKey = causeMap[obsRes.hitKind] or "cause_monster"
                BeginDesperateQte()
                return
            end
            TriggerGameOver(causeMap[obsRes.hitKind] or "cause_barricade")
            return
        else
            AdjustSan(-16.0)
            PlayerController.TriggerWoundedHit(1.45)
            local overlay = GameUI.GetOverlay()
            if overlay then overlay:TriggerScratch() end
            GameUI.ShowToast(string.format(Locale.T("toast_hit_survive"), GameState.hp), { 255, 92, 92, 255 })
        end
    elseif caughtByMonster then
        -- Desperate QTE Escape when non-Hard with QTE charges OR protected by Talisman Ward!
        if GameState.qteUsesLeft > 0 or GameState.wardTimer > 0.0 then
            if GameState.wardTimer > 0.0 then GameState.wardTimer = 0.0 end
            BeginDesperateQte()
            return
        else
            TriggerGameOver("cause_monster")
            return
        end
    end

    if GameState.wardTimer > 0.0 then
        GameState.wardTimer = math.max(0.0, GameState.wardTimer - fixedDt)
    end

    local drainRate = (Config.SAN_BASE_DRAIN
        + speedRatio * Config.SAN_SPEED_DRAIN
        + dangerRatio * Config.SAN_MONSTER_DRAIN) * dCfg.sanDrainMult
    if GameState.wardTimer > 0.0 then drainRate = drainRate * 0.25 end
    AdjustSan(-drainRate * fixedDt)

    if GameState.invertTimer > 0.0 then
        GameState.invertTimer = math.max(0.0, GameState.invertTimer - fixedDt)
    elseif GameState.invertWarnTimer > 0.0 then
        GameState.invertWarnTimer = GameState.invertWarnTimer - fixedDt
        if GameState.invertWarnTimer <= 0.0 then
            if GameState.buffMindAegis > 0 then
                GameState.buffMindAegis = GameState.buffMindAegis - 1
                GameState.invertCooldown = dCfg.invertCooldown
                AudioManager.Play("horror_talisman", 0.85)
                GameUI.ShowToast(Locale.T("toast_aegis_block"), { 126, 246, 192, 255 })
            else
                GameState.invertTimer = Config.INVERSION_DURATION
                GameState.invertCooldown = dCfg.invertCooldown
                AudioManager.Play("horror_hallucination", 0.9, 0.8)
            end
        end
    else
        GameState.invertCooldown = math.max(0.0, GameState.invertCooldown - fixedDt)
        if GameState.san < Config.SAN_INVERSION_THRESHOLD
            and GameState.wardTimer <= 0.0
            and GameState.invertCooldown <= 0.0 then
            GameState.invertWarnTimer = Config.INVERSION_WARN_TIME
            AudioManager.Play("horror_hallucination", 0.7, 1.15)
        end
    end

    GameState.jumpscareCooldown = GameState.jumpscareCooldown - fixedDt
    if GameState.jumpscareCooldown <= 0.0 then
        local inMirror = (GameState.biomeId == Config.BIOME_MIRROR)
        if inMirror or GameState.san < 40.0 then
            TriggerJumpscare(0.38)
            local minGap = (dCfg.id == "hard") and 8.0 or 12.0
            GameState.jumpscareCooldown = minGap + math.random() * 6.0
        else
            GameState.jumpscareCooldown = 5.0
        end
    end
end

-- ============================================================================
-- Main Frame Update
-- ============================================================================

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local rawDt = eventData["TimeStep"]:GetFloat()
    UpdatePerfGovernor(rawDt)
    local dt = (rawDt > Config.MAX_FRAME_DT) and Config.MAX_FRAME_DT or rawDt
    if dt <= 0.0 then return end

    -- 1. HIGHEST PRIORITY: Tick 150ms Input Buffer & Poll Single-Finger Continuous Touch!
    ProcessUnifiedInputs(dt)

    local overlay = GameUI.GetOverlay()

    if GameState.mode == "loading" then
        TitleStage.Update(dt, cameraNode_, camera_, 0.0)
        AudioManager.Update(dt, false, 0.0, 1.0, 0.0)
        warmupFramesLeft_ = warmupFramesLeft_ - 1
        if warmupFramesLeft_ <= 0 and AudioManager.IsReady() then
            DestroyShaderWarmupRig()
            GameState.mode = "title"
            GameUI.SetPreloadReady(true)
            GameUI.SetMode("title")
        end
        if overlay then
            overlay:SetEventFlags(false, false, false)
            overlay:SetState(1.0, 0.0, 0.0, 0.0, 0.0, GameState.transitionFade, false, false, false, false)
        end
        return
    end

    if GameState.mode == "title" or GameState.mode == "transition" then
        local transProg = 0.0
        if GameState.mode == "transition" then
            GameState.transitionTimer = GameState.transitionTimer + dt
            transProg = math.min(1.0, GameState.transitionTimer / Config.TITLE_TRANSITION_DURATION)
            GameState.transitionFade = math.max(0.0, (transProg - 0.50) / 0.48)
            if transProg >= 1.0 then
                StartNewRun()
                return
            end
        else
            GameState.transitionFade = math.max(0.0, GameState.transitionFade - dt * 1.8)
        end

        TitleStage.Update(dt, cameraNode_, camera_, transProg)
        AudioManager.Update(dt, false, 0.0, 1.0, 0.0)
        if overlay then
            overlay:SetEventFlags(false, false, false)
            overlay:SetState(1.0, 0.0, 0.0, 0.0, 0.0, GameState.transitionFade, false, false, false, false)
        end
        return
    end

    if GameState.mode == "qte" then
        GameState.qteTimer = GameState.qteTimer - dt
        local prog = math.min(1.0, GameState.qteTaps / Config.QTE_TAPS_REQUIRED)
        PlayerController.UpdateQteStruggle(dt, prog)
        GameUI.UpdateQte(GameState.qteTimer, prog)
        local beat = AudioManager.Update(dt, true, 0.85, 0.25, 1.0)
        if overlay then
            overlay:SetEventFlags(false, false, true)
            overlay:SetState(math.max(0.0, GameState.san / Config.SAN_MAX), 1.0, beat, 0.0, 0.0, 0.0, false, false, true, true)
        end
        if GameState.qteTimer <= 0.0 then
            InputManager.SetQteMode(false)
            TriggerGameOver("cause_monster")
        end
        return
    end

    if GameState.mode == "paused" or GameState.mode == "gameover" or GameState.mode == "rift_choice" then
        AudioManager.Update(dt, false, 0.0, 1.0, 0.0)
        if overlay and GameState.mode == "gameover" then
            overlay:SetEventFlags(false, false, false)
            overlay:SetState(math.max(0.0, GameState.san / Config.SAN_MAX), 1.0, 0.0, 0.0, 0.0, 0.0, false, false, false, true)
        end
        return
    end

    if GameState.entryFadeTimer > 0.0 then
        GameState.entryFadeTimer = math.max(0.0, GameState.entryFadeTimer - dt)
        GameState.transitionFade = (GameState.entryFadeTimer / 0.40) * 0.80
    else
        GameState.transitionFade = 0.0
    end

    local dCfg = GetDiffCfg()
    local speedRatio = math.max(0.0, math.min(1.0,
        (GameState.speed - dCfg.baseSpeed) / math.max(1.0, dCfg.maxSpeed - dCfg.baseSpeed)))
    local sanRatio = math.max(0.0, math.min(1.0, GameState.san / Config.SAN_MAX))
    local dangerRatio = PlayerController.GetDangerRatio()
    local heartbeat = AudioManager.Update(dt, true, speedRatio, sanRatio, dangerRatio)

    simAccumulator_ = simAccumulator_ + dt
    local steps = 0
    while simAccumulator_ >= Config.FIXED_DT and steps < Config.MAX_SUBSTEPS do
        StepGameplayPhysics(Config.FIXED_DT, heartbeat)
        simAccumulator_ = simAccumulator_ - Config.FIXED_DT
        steps = steps + 1
        if GameState.mode ~= "playing" then
            simAccumulator_ = 0.0
            break
        end
    end
    if simAccumulator_ > Config.FIXED_DT * 2.0 then
        simAccumulator_ = 0.0
    end

    if overlay then
        overlay:SetEventFlags(GameState.activeEvent == "blackout", GameState.activeEvent == "whispers", false)
        overlay:SetState(
            math.max(0.0, math.min(1.0, GameState.san / Config.SAN_MAX)),
            PlayerController.GetDangerRatio(),
            heartbeat,
            PlayerController.GetStrobeFlash(),
            GameState.portalFlash,
            GameState.transitionFade,
            GameState.invertTimer > 0.0,
            GameState.invertWarnTimer > 0.0,
            GameState.mode == "playing",
            true
        )
    end

    if GameState.mode == "playing" then
        GameUI.UpdateHUD(dt, GameState)
    end
end
