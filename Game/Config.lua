-- ============================================================================
-- Game/Config.lua - Ultimate Edition Config (6 Biomes, Dynamic Events,
-- Rift 3-Choice Buffs, Desperate QTE, Lore Archives, Settings & Leaderboard)
-- ============================================================================

local Config = {}

-- Cross-Platform Dynamic DPR Cap & Performance Budgets
Config.MOBILE_MAX_DPR = 1.5          -- Hard cap <= 1.5 on mobile/Web for locked 60 FPS
Config.DESKTOP_MAX_DPR = 2.0
Config.MOBILE_MAX_SHORT_SIDE = 640
Config.DESKTOP_MAX_SHORT_SIDE = 1080
Config.FIXED_DT = 1.0 / 60.0
Config.MAX_FRAME_DT = 0.05
Config.MAX_SUBSTEPS = 3
Config.TITLE_TRANSITION_DURATION = 0.90
Config.AUDIO_CROSSFADE_DURATION = 1.5
Config.AUDIO_HARDWARE_BUFFER_MS = 120

-- Input Buffering & Adjustable Touch Sensitivity Presets
Config.INPUT_BUFFER_WINDOW = 0.150   -- 150ms zero-drop input buffer!
Config.SWIPE_CHAIN_COOLDOWN = 0.055  -- Allows continuous swipe chains without lifting finger!
Config.SWIPE_THRESHOLDS = {
    low    = 28,
    medium = 18,
    high   = 11,
}
Config.SWIPE_THRESHOLD_PX = 18

-- 3-lane track layout (meters)
---@type number[]
Config.LANES = { -2.4, 0.0, 2.4 }
Config.LANE_WIDTH = 2.4
Config.CORRIDOR_WIDTH = 9.2
Config.CORRIDOR_HEIGHT = 5.4
Config.SEGMENT_LENGTH = 12.0
Config.SEGMENT_COUNT = 9

-- Base player kinematics
Config.BASE_SPEED = 15.5
Config.MAX_SPEED = 34.5
Config.SPEED_RAMP_PER_METER = 0.0135
Config.FIRST_PORTAL_DIST = 165.0
Config.PORTAL_INTERVAL = 210.0
Config.PORTAL_SAFE_CLEAR_DIST = 18.0 -- Clears >= 15m ahead on portal crossing!
Config.PORTAL_INVULN_TIME = 1.20     -- 1.2s post-portal invulnerability!

Config.LANE_SWITCH_SPEED = 24.0
Config.JUMP_VELOCITY = 12.6
Config.GRAVITY = 34.0
Config.FAST_FALL_VELOCITY = -26.0
Config.SLIDE_DURATION = 0.64
Config.PLAYER_STAND_HEIGHT = 1.75
Config.PLAYER_SLIDE_HEIGHT = 0.72
Config.PLAYER_HALF_WIDTH = 0.42

-- Sanity (SAN) & Hallucinations
Config.SAN_MAX = 100.0
Config.SAN_BASE_DRAIN = 3.2
Config.SAN_SPEED_DRAIN = 1.8
Config.SAN_MONSTER_DRAIN = 2.2
Config.SAN_PILL_RESTORE = 24.0
Config.SAN_TALISMAN_RESTORE = 34.0
Config.SAN_TALISMAN_WARD_TIME = 5.0
Config.SAN_STROBE_RESTORE = 10.0
Config.SAN_STUMBLE_LOSS = 18.0
Config.SAN_VEINS_THRESHOLD = 40.0    -- SAN < 40% triggers pulsing crimson veins & FOV breathing!

Config.SAN_FAKE_OBSTACLE_THRESHOLD = 60.0
Config.SAN_INVERSION_THRESHOLD = 46.0
Config.INVERSION_WARN_TIME = 1.05
Config.INVERSION_DURATION = 5.2
Config.INVERSION_COOLDOWN = 14.0

-- Flashlight Strobe Counterattack
Config.STROBE_MAX = 100.0
Config.STROBE_START = 34.0
Config.STROBE_BATTERY_GAIN = 34.0
Config.STROBE_NEARMISS_GAIN = 6.0
Config.STROBE_CLEAR_RANGE = 32.0
Config.STROBE_INVULN_TIME = 1.05
Config.STROBE_STUN_TIME = 4.2

-- Flesh Amalgam baseline distances
Config.MONSTER_MIN_DIST = 1.35
Config.MONSTER_CLOSE_DIST = 2.20
Config.MONSTER_NORMAL_DIST = 3.85
Config.MONSTER_FAR_DIST = 7.2

-- Desperate Struggle QTE (死裡逃生)
Config.QTE_DURATION = 1.20
Config.QTE_TAPS_REQUIRED = 5
Config.QTE_SUCCESS_SCORE = 500
Config.QTE_SUCCESS_INVULN = 1.60

-- Dynamic Horror Events (動態恐怖突發事件)
Config.EVENT_MIN_COOLDOWN = 24.0
Config.EVENT_MAX_COOLDOWN = 34.0
Config.EVENT_DURATIONS = {
    blackout  = 5.0,
    bloodhand = 5.5,
    whispers  = 6.0,
}

-- Rift 3-Choice Buff Definitions (空間撕裂・局內三選一強化)
---@class RiftBuffDef
---@field id string
---@field titleKey string
---@field descKey string
---@field accentRGBA number[]

---@type RiftBuffDef[]
Config.RIFT_BUFFS = {
    { id = "overload",   titleKey = "buff_overload_title",   descKey = "buff_overload_desc",   accentRGBA = { 76, 218, 255, 255 } },
    { id = "adrenaline", titleKey = "buff_adrenaline_title", descKey = "buff_adrenaline_desc", accentRGBA = { 255, 198, 78, 255 } },
    { id = "mindaegis",  titleKey = "buff_mindaegis_title",  descKey = "buff_mindaegis_desc",  accentRGBA = { 128, 242, 186, 255 } },
    { id = "bloodpact",  titleKey = "buff_bloodpact_title",  descKey = "buff_bloodpact_desc",  accentRGBA = { 246, 78, 92, 255 } },
    { id = "secondwind", titleKey = "buff_secondwind_title", descKey = "buff_secondwind_desc", accentRGBA = { 212, 138, 255, 255 } },
}

-- Collectible Horror Archives & Monster Lore (6 unlockable files!)
---@type string[]
Config.LORE_IDS = {
    "lore_01", "lore_02", "lore_03", "lore_04", "lore_05", "lore_06",
}

-- Scoring
Config.SCORE_PER_METER = 10
Config.SCORE_PILL = 80
Config.SCORE_TALISMAN = 140
Config.SCORE_BATTERY = 100
Config.SCORE_TAPE = 220
Config.SCORE_NEARMISS = 45
Config.SCORE_HALLUCINATION = 60
Config.SCORE_STROBE_KILL = 150
Config.SCORE_PORTAL = 250

-- ============================================================================
-- Protagonist Profiles: Male (Leon / 林默) & Female (Claire / 蘇晚)
-- ============================================================================
---@class CharacterConfig
---@field id string "male" | "female"
---@field propName string
---@field avatarPath string
---@field accentRGBA number[]

---@type table<string, CharacterConfig>
Config.CHARACTERS = {
    male = {
        id = "male",
        propName = "survivor_male",
        avatarPath = "image/horror/avatar_male_20270101123121.png",
        accentRGBA = { 108, 178, 232, 255 },
    },
    female = {
        id = "female",
        propName = "survivor_female",
        avatarPath = "image/horror/avatar_female_20270101123249.png",
        accentRGBA = { 226, 86, 102, 255 },
    },
}

-- ============================================================================
-- 3-Tier Horror Difficulty Presets: Easy / Normal / Hard
-- ============================================================================
---@class DifficultyConfig
---@field id string "easy" | "normal" | "hard"
---@field maxHp integer
---@field baseSpeed number
---@field maxSpeed number
---@field speedRamp number
---@field laneSwitchSpeed number
---@field torchFov number
---@field torchRange number
---@field torchBrightness number
---@field fogStartScale number
---@field fogEndScale number
---@field vignetteScale number
---@field monsterNormalDist number
---@field monsterAggroRate number
---@field monsterDetectMult number
---@field sanDrainMult number
---@field invertCooldown number
---@field fakeObstacleMult number
---@field spacingMult number
---@field scoreMult number
---@field badgeRGBA number[]

---@type table<string, DifficultyConfig>
Config.DIFFICULTIES = {
    easy = {
        id = "easy",
        maxHp = 3,
        baseSpeed = 16.8,
        maxSpeed = 30.5,
        speedRamp = 0.0095,
        laneSwitchSpeed = 27.0,
        torchFov = 68.0,
        torchRange = 54.0,
        torchBrightness = 10.6,
        fogStartScale = 1.48,
        fogEndScale = 1.38,
        vignetteScale = 0.70,
        monsterNormalDist = 4.95,
        monsterAggroRate = 0.72,
        monsterDetectMult = 0.72,
        sanDrainMult = 0.70,
        invertCooldown = 20.0,
        fakeObstacleMult = 0.65,
        spacingMult = 1.18,
        scoreMult = 1.0,
        badgeRGBA = { 92, 218, 152, 255 },
    },
    normal = {
        id = "normal",
        maxHp = 2,
        baseSpeed = 15.5,
        maxSpeed = 34.5,
        speedRamp = 0.0135,
        laneSwitchSpeed = 24.0,
        torchFov = 56.0,
        torchRange = 42.0,
        torchBrightness = 8.6,
        fogStartScale = 1.0,
        fogEndScale = 1.0,
        vignetteScale = 1.0,
        monsterNormalDist = 3.85,
        monsterAggroRate = 1.0,
        monsterDetectMult = 1.0,
        sanDrainMult = 1.0,
        invertCooldown = 14.0,
        fakeObstacleMult = 1.0,
        spacingMult = 1.0,
        scoreMult = 1.25,
        badgeRGBA = { 238, 186, 78, 255 },
    },
    hard = {
        id = "hard",
        maxHp = 1,
        baseSpeed = 18.0,
        maxSpeed = 39.0,
        speedRamp = 0.0185,
        laneSwitchSpeed = 25.0,
        torchFov = 41.0,
        torchRange = 27.0,
        torchBrightness = 6.6,
        fogStartScale = 0.56,
        fogEndScale = 0.58,
        vignetteScale = 1.38,
        monsterNormalDist = 2.65,
        monsterAggroRate = 1.65,
        monsterDetectMult = 1.60,
        sanDrainMult = 1.42,
        invertCooldown = 9.5,
        fakeObstacleMult = 1.45,
        spacingMult = 0.88,
        scoreMult = 1.75,
        badgeRGBA = { 244, 62, 68, 255 },
    },
}

-- ============================================================================
-- 6 Seamless Horror Biomes (3 Classic + 3 Brand-New Realms!)
-- ============================================================================
Config.BIOME_SLAUGHTER = 1
Config.BIOME_PUPPET    = 2
Config.BIOME_MIRROR    = 3
Config.BIOME_MORGUE    = 4
Config.BIOME_CHAPEL    = 5
Config.BIOME_LAB       = 6
Config.BIOME_COUNT     = 6

Config.BIOMES = {
    [1] = {
        id = 1,
        key = "slaughter",
        fogColor = Color(0.030, 0.040, 0.056, 1.0),
        fogStart = 8.5,
        fogEnd = 48.0,
        ambientColor = Color(0.078, 0.096, 0.122, 1.0),
        dirLightColor = Color(0.46, 0.56, 0.70, 1.0),
        dirBrightness = 0.42,
        lampColor = Color(0.72, 0.86, 0.96, 1.0),
        lampAltColor = Color(0.88, 0.16, 0.16, 1.0),
        accentRGBA = { 216, 62, 68, 255 },
        portalCore = Color(0.86, 0.14, 0.24, 0.92),
        portalEdge = Color(0.18, 0.34, 0.68, 0.88),
    },
    [2] = {
        id = 2,
        key = "puppet",
        fogColor = Color(0.034, 0.034, 0.052, 1.0),
        fogStart = 9.0,
        fogEnd = 50.0,
        ambientColor = Color(0.088, 0.084, 0.108, 1.0),
        dirLightColor = Color(0.58, 0.56, 0.62, 1.0),
        dirBrightness = 0.43,
        lampColor = Color(0.84, 0.66, 0.44, 1.0),
        lampAltColor = Color(0.44, 0.52, 0.78, 1.0),
        accentRGBA = { 196, 152, 102, 255 },
        portalCore = Color(0.74, 0.42, 0.24, 0.92),
        portalEdge = Color(0.28, 0.24, 0.58, 0.88),
    },
    [3] = {
        id = 3,
        key = "mirror",
        fogColor = Color(0.016, 0.038, 0.068, 1.0),
        fogStart = 10.5,
        fogEnd = 56.0,
        ambientColor = Color(0.072, 0.110, 0.156, 1.0),
        dirLightColor = Color(0.38, 0.62, 0.86, 1.0),
        dirBrightness = 0.48,
        lampColor = Color(0.42, 0.78, 0.98, 1.0),
        lampAltColor = Color(0.78, 0.18, 0.28, 1.0),
        accentRGBA = { 102, 194, 245, 255 },
        portalCore = Color(0.26, 0.72, 0.96, 0.92),
        portalEdge = Color(0.66, 0.14, 0.28, 0.88),
    },
    [4] = {
        id = 4,
        key = "morgue",
        fogColor = Color(0.018, 0.056, 0.046, 1.0),
        fogStart = 7.2,
        fogEnd = 42.0,
        ambientColor = Color(0.060, 0.118, 0.098, 1.0),
        dirLightColor = Color(0.42, 0.76, 0.62, 1.0),
        dirBrightness = 0.40,
        lampColor = Color(0.44, 0.96, 0.72, 1.0),
        lampAltColor = Color(0.30, 0.68, 0.58, 1.0),
        accentRGBA = { 82, 234, 172, 255 },
        portalCore = Color(0.18, 0.86, 0.54, 0.92),
        portalEdge = Color(0.10, 0.36, 0.38, 0.88),
    },
    [5] = {
        id = 5,
        key = "chapel",
        fogColor = Color(0.052, 0.022, 0.024, 1.0),
        fogStart = 7.8,
        fogEnd = 45.0,
        ambientColor = Color(0.118, 0.060, 0.056, 1.0),
        dirLightColor = Color(0.80, 0.38, 0.28, 1.0),
        dirBrightness = 0.42,
        lampColor = Color(0.98, 0.46, 0.20, 1.0),
        lampAltColor = Color(0.90, 0.18, 0.26, 1.0),
        accentRGBA = { 246, 128, 66, 255 },
        portalCore = Color(0.95, 0.34, 0.12, 0.92),
        portalEdge = Color(0.44, 0.08, 0.16, 0.88),
    },
    [6] = {
        id = 6,
        key = "lab",
        fogColor = Color(0.014, 0.032, 0.064, 1.0),
        fogStart = 8.2,
        fogEnd = 47.0,
        ambientColor = Color(0.056, 0.094, 0.152, 1.0),
        dirLightColor = Color(0.32, 0.58, 0.90, 1.0),
        dirBrightness = 0.44,
        lampColor = Color(0.24, 0.68, 1.0, 1.0),
        lampAltColor = Color(0.98, 0.14, 0.18, 1.0), -- Flashing red alarm light!
        accentRGBA = { 76, 168, 255, 255 },
        portalCore = Color(0.18, 0.58, 0.98, 0.92),
        portalEdge = Color(0.92, 0.12, 0.22, 0.88),
    },
}

-- Asset paths (relative to assets/)
Config.IMG_JUMPSCARE   = "image/horror/jumpscare_ghost_20270101090548.png"
Config.IMG_SHADOW_HAND = "image/horror/shadow_hand_20270101090625.png"
Config.IMG_VIG_COLD    = "image/horror/vignette_cold_cache.png"
Config.IMG_VIG_BLOOD   = "image/horror/vignette_blood_cache.png"
Config.IMG_FILM_GRAIN  = "image/horror/film_grain_cache.png"
Config.AUDIO_BGM_TITLE = "audio/bgm_title_pcm.wav"
Config.AUDIO_BGM_GAME  = "audio/bgm_game_pcm.wav"

return Config
