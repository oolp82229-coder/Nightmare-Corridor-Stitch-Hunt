-- ============================================================================
-- Game/AudioManager.lua - Zero-Glitch Pre-Decoded PCM Hardware Audio Engine
-- Ultimate Edition: Independent BGM / SFX Volume Sliders + New Event/QTE/Tape SFX
-- ============================================================================

local SoundSynth = require("urhox-libs/Audio/SoundSynth")
local SoundPlayer = require("urhox-libs/Audio/SoundPlayer")
local Config = require("Game.Config")

local AudioManager = {}

local initialized_ = false
local ready_ = false
local defined_ = false
local unlocked_ = false
local muted_ = false
local userBgmVol_ = 0.85
local userSfxVol_ = 0.90

---@class PcmBgmChannel
---@field bus string
---@field sound Sound|nil
---@field node Node|nil
---@field source SoundSource|nil
---@field gainFx AudioGainEffect|nil
---@field gain number
---@field startGain number
---@field targetGain number
---@field rampElapsed number
---@field rampDuration number
---@field stopWhenSilent boolean

---@type PcmBgmChannel
local titleCh_ = {
    bus = "BGMTitleBus", sound = nil, node = nil, source = nil, gainFx = nil,
    gain = 0.0, startGain = 0.0, targetGain = 0.0, rampElapsed = 0.0, rampDuration = 0.0,
    stopWhenSilent = false,
}
---@type PcmBgmChannel
local gameCh_ = {
    bus = "BGMGameBus", sound = nil, node = nil, source = nil, gainFx = nil,
    gain = 0.0, startGain = 0.0, targetGain = 0.0, rampElapsed = 0.0, rampDuration = 0.0,
    stopWhenSilent = true,
}

local activeTrackName_ = "title"
local heartbeatTimer_ = 0.0
local heartbeatPulse_ = 0.0
local growlTimer_ = 4.0

local function ApplyBusVolumes()
    if muted_ then
        audio:SetMasterGain(SOUND_MASTER, 0.0)
    else
        audio:SetMasterGain(SOUND_MASTER, 0.95)
    end
    audio:SetMasterGain(SOUND_MUSIC, userBgmVol_)
    audio:SetMasterGain(SOUND_EFFECT, userSfxVol_)
end

local function DefineHorrorSFX()
    if defined_ then return end
    defined_ = true

    SoundSynth.Define("horror_heartbeat", {
        sampleRate = 22050, variants = 2, peak = 0.90,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.40)
            buf:Mix(T.Thump(r, 0.13, 92, 34, 0.045, 0.055), 0.00, 1.0)
            buf:Mix(T.Thump(r, 0.15, 76, 30, 0.05, 0.065), 0.14, 0.78)
            return buf
        end,
    })

    SoundSynth.Define("horror_swoosh", {
        sampleRate = 22050, variants = 2, peak = 0.55,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = T.Noise(r, 0.12, ctx.rng)
            buf:Biquad(BIQUAD_BANDPASS, T.ExpSweep(r, 0.12, 420, 1500), 1.4)
            return buf:Decay(0.045, 0.012)
        end,
    })

    SoundSynth.Define("horror_jump", {
        sampleRate = 22050, variants = 2, peak = 0.55,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.16)
            buf:Mix(T.Thump(r, 0.09, 130, 58, 0.04, 0.04), 0, 0.7)
            buf:Mix(T.Burst(r, ctx.rng, 0.12, 0.038, { bandpass = 900, q = 1.1 }), 0.01, 0.5)
            return buf
        end,
    })

    SoundSynth.Define("horror_slide", {
        sampleRate = 22050, variants = 2, peak = 0.58,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = T.Noise(r, 0.30, ctx.rng)
            buf:Biquad(BIQUAD_BANDPASS, T.ExpSweep(r, 0.30, 1800, 420), 1.3)
            return buf:Decay(0.12, 0.010)
        end,
    })

    SoundSynth.Define("horror_pill", {
        sampleRate = 22050, variants = 1, peak = 0.65,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.34)
            buf:Mix(T.Bell(r, 784, 0.22), 0.0, 0.7)
            buf:Mix(T.Bell(r, 1175, 0.24), 0.07, 0.8)
            return buf
        end,
    })

    SoundSynth.Define("horror_talisman", {
        sampleRate = 22050, variants = 1, peak = 0.72,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.58)
            buf:Mix(T.Bell(r, 528, 0.52), 0.0, 0.85)
            buf:Mix(T.Bell(r, 1056, 0.38), 0.06, 0.55)
            return buf
        end,
    })

    SoundSynth.Define("horror_battery", {
        sampleRate = 22050, variants = 1, peak = 0.70,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.30)
            buf:Mix(T.Chirp(r, 0.22, 320, 1950), 0.0, 0.75)
            buf:Mix(T.Grains(r, ctx.rng, 0.20, 14, { highpass = 2400 }), 0.02, 0.45)
            return buf:Decay(0.13)
        end,
    })

    SoundSynth.Define("horror_tape", {
        sampleRate = 22050, variants = 1, peak = 0.76,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.48)
            buf:Mix(T.Bell(r, 440, 0.30), 0.00, 0.72)
            buf:Mix(T.Bell(r, 659, 0.30), 0.08, 0.76)
            buf:Mix(T.Bell(r, 880, 0.36), 0.16, 0.82)
            return buf:Fade(0, 0.06)
        end,
    })

    SoundSynth.Define("horror_buff", {
        sampleRate = 22050, variants = 1, peak = 0.82,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.52)
            buf:Mix(T.Thump(r, 0.18, 120, 48, 0.06, 0.08), 0.0, 0.75)
            buf:Mix(T.Bell(r, 587, 0.35), 0.03, 0.70)
            buf:Mix(T.Bell(r, 880, 0.42), 0.10, 0.80)
            return buf:Fade(0, 0.08)
        end,
    })

    SoundSynth.Define("horror_blackout", {
        sampleRate = 22050, variants = 1, peak = 0.90,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.65)
            buf:Mix(T.Thump(r, 0.24, 140, 26, 0.06, 0.12), 0.0, 0.95)
            buf:Mix(T.Chirp(r, 0.48, 920, 68), 0.02, 0.75)
            buf:Mix(T.Burst(r, ctx.rng, 0.18, 0.06, { highpass = 1800 }), 0.0, 0.65)
            return buf:Fade(0, 0.10)
        end,
    })

    SoundSynth.Define("horror_whisper", {
        sampleRate = 22050, variants = 1, peak = 0.72,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = T.Noise(r, 0.82, ctx.rng)
            buf:Biquad(BIQUAD_BANDPASS, T.ExpSweep(r, 0.82, 1600, 680), 4.2)
            return buf:Fade(0.14, 0.22)
        end,
    })

    SoundSynth.Define("horror_qte_hit", {
        sampleRate = 22050, variants = 2, peak = 0.82,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.16)
            buf:Mix(T.Thump(r, 0.10, 210, 64, 0.03, 0.04), 0.0, 0.90)
            buf:Mix(T.Burst(r, ctx.rng, 0.09, 0.03, { highpass = 1400 }), 0.0, 0.60)
            return buf
        end,
    })

    SoundSynth.Define("horror_strobe", {
        sampleRate = 22050, variants = 1, peak = 0.96,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.88)
            buf:Mix(T.Burst(r, ctx.rng, 0.26, 0.075, { highpass = 1200 }), 0.0, 0.95)
            buf:Mix(T.Thump(r, 0.32, 190, 32, 0.09, 0.13), 0.0, 0.90)
            buf:Mix(T.Chirp(r, 0.50, 2200, 460), 0.04, 0.60)
            buf:Mix(T.Ratchet(r, ctx.rng, 0.60, 1100, 220, 32), 0.10, 0.62)
            return buf:Fade(0, 0.12)
        end,
    })

    SoundSynth.Define("horror_portal", {
        sampleRate = 22050, variants = 1, peak = 0.88,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.85)
            buf:Mix(T.Thump(r, 0.48, 140, 28, 0.16, 0.24), 0.0, 0.90)
            local whoosh = T.Noise(r, 0.75, ctx.rng)
            whoosh:Biquad(BIQUAD_BANDPASS, T.ExpSweep(r, 0.75, 220, 2400, 0.8), 2.0)
            buf:Mix(whoosh:Decay(0.32, 0.05), 0.02, 0.82)
            buf:Mix(T.BrassSwell(r, 98, 0.68), 0.05, 0.52)
            return buf:Fade(0, 0.14)
        end,
    })

    SoundSynth.Define("horror_hallucination", {
        sampleRate = 22050, variants = 1, peak = 0.68,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.40)
            buf:Mix(T.Ratchet(r, ctx.rng, 0.34, 2600, 640, 44), 0.0, 0.72)
            buf:Mix(T.Chirp(r, 0.25, 1280, 420), 0.04, 0.42)
            return buf
        end,
    })

    SoundSynth.Define("horror_jumpscare", {
        sampleRate = 22050, variants = 1, peak = 0.96,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.72)
            buf:Mix(T.Thump(r, 0.22, 180, 28, 0.06, 0.11), 0.0, 0.90)
            buf:Mix(T.BrassSwell(r, 622, 0.56), 0.0, 0.72)
            buf:Mix(T.BrassSwell(r, 880, 0.54), 0.0, 0.70)
            buf:Mix(T.Burst(r, ctx.rng, 0.40, 0.13, { bandpass = 2400, q = 1.6 }), 0.0, 0.72)
            return buf:Fade(0, 0.11)
        end,
    })

    SoundSynth.Define("horror_growl", {
        sampleRate = 22050, variants = 2, peak = 0.76,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local base = 62 + ctx.variant * 9
            local buf = AudioBuffer(r, 0.72)
            buf:Mix(T.BrassSwell(r, base, 0.64), 0.0, 0.82)
            buf:Mix(T.Ratchet(r, ctx.rng, 0.66, 340, 120, 22), 0.03, 0.65)
            return buf:Fade(0.03, 0.12)
        end,
    })

    SoundSynth.Define("horror_death", {
        sampleRate = 22050, variants = 1, peak = 0.96,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 1.10)
            buf:Mix(T.Thump(r, 0.40, 150, 26, 0.11, 0.20), 0.0, 1.0)
            buf:Mix(T.Burst(r, ctx.rng, 0.32, 0.11, { lowpass = 1200 }), 0.0, 0.82)
            buf:Mix(T.Bell(r, 110, 1.00), 0.04, 0.78)
            buf:Mix(T.Bell(r, 156, 0.92), 0.06, 0.56)
            return buf:Fade(0, 0.18)
        end,
    })

    SoundSynth.Define("horror_start_boom", {
        sampleRate = 22050, variants = 1, peak = 0.90,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 1.00)
            buf:Mix(T.Thump(r, 0.48, 110, 28, 0.16, 0.24), 0.0, 1.0)
            buf:Mix(T.Bell(r, 138, 0.92), 0.02, 0.68)
            buf:Mix(T.Burst(r, ctx.rng, 0.40, 0.14, { bandpass = 850, q = 1.5 }), 0.0, 0.44)
            return buf:Fade(0, 0.18)
        end,
    })

    SoundSynth.Define("horror_diff_tick", {
        sampleRate = 22050, variants = 1, peak = 0.72,
        build = function(ctx)
            local T = ctx.toolbox; local r = ctx.sampleRate
            local buf = AudioBuffer(r, 0.14)
            buf:Mix(T.Thump(r, 0.055, 240, 72, 0.018, 0.022), 0.0, 0.78)
            buf:Mix(T.Bell(r, 620, 0.12), 0.005, 0.52)
            return buf:Fade(0, 0.03)
        end,
    })
end

---@param ch PcmBgmChannel
local function EnsureChannelPlaying(ch)
    if ch.source == nil or ch.sound == nil then return end
    if not ch.source:IsPlaying() then
        ch.source:Play(ch.sound, 0, 1.0)
    end
end

---@param ch PcmBgmChannel
---@param target number
---@param duration number
---@param stopAtZero boolean
local function BeginChannelRamp(ch, target, duration, stopAtZero)
    ch.startGain = ch.gain
    ch.targetGain = math.max(0.0, math.min(1.0, target))
    ch.rampElapsed = 0.0
    ch.rampDuration = math.max(0.05, duration)
    ch.stopWhenSilent = stopAtZero
    if ch.targetGain > 0.001 then
        EnsureChannelPlaying(ch)
    end
end

---@param ch PcmBgmChannel
---@param dt number
local function StepChannelRamp(ch, dt)
    if ch.gainFx == nil or ch.source == nil then return end
    if ch.gain == ch.targetGain then
        if ch.gain <= 0.001 and ch.stopWhenSilent and ch.source:IsPlaying() then
            ch.source:StopImmediate()
        end
        return
    end

    ch.rampElapsed = ch.rampElapsed + dt
    local t = ch.rampElapsed / ch.rampDuration
    if t >= 1.0 then
        ch.gain = ch.targetGain
    else
        ch.gain = ch.startGain + (ch.targetGain - ch.startGain) * t
    end
    ch.gainFx.gain = ch.gain

    if ch.gain <= 0.001 and ch.targetGain <= 0.001 and ch.stopWhenSilent then
        ch.gain = 0.0
        ch.gainFx.gain = 0.0
        if ch.source:IsPlaying() then
            ch.source:StopImmediate()
        end
    end
end

---@param scene Scene
---@param ch PcmBgmChannel
---@param nodeName string
---@param resPath string
---@return boolean
local function InitPcmChannel(scene, ch, nodeName, resPath)
    local snd = cache:GetResource("Sound", resPath)
    if snd == nil then
        print("[AudioManager] ERROR: Failed to load pre-decoded PCM BGM: " .. resPath)
        return false
    end
    snd:SetLooped(true)
    if not snd:IsCompressed() then
        snd:FixInterpolation()
    end
    ch.sound = snd
    ch.node = scene:CreateChild(nodeName, LOCAL)
    ch.source = ch.node:CreateComponent("SoundSource")
    ch.source:SetSoundType(ch.bus)
    ch.source:SetDeclickEnabled(true)

    audio:SetBusOutput(ch.bus, SOUND_MUSIC)
    audio:ClearBusEffects(ch.bus)
    ch.gainFx = AudioGainEffect(0.0)
    audio:AddBusEffect(ch.bus, ch.gainFx)
    ch.gain = 0.0
    ch.startGain = 0.0
    ch.targetGain = 0.0

    print(string.format("[AudioManager] Pre-decoded PCM loaded: %s | %.1fs | compressed=%s | %dHz",
        resPath, snd:GetLength(), tostring(snd:IsCompressed()), snd:GetIntFrequency()))
    return true
end

---@param scene Scene
---@param cameraNode Node
function AudioManager.Init(scene, cameraNode)
    if initialized_ then
        AudioManager.Shutdown()
    end
    DefineHorrorSFX()

    if audio.initialized then
        local rate = audio.mixRate
        if rate <= 0 then rate = 44100 end
        pcall(function()
            audio:SetMode(Config.AUDIO_HARDWARE_BUFFER_MS, rate, true, true)
        end)
    end

    local listener = cameraNode:GetOrCreateComponent("SoundListener")
    audio:SetListener(listener)
    ApplyBusVolumes()

    local ok1 = InitPcmChannel(scene, titleCh_, "BGMTitlePlayer", Config.AUDIO_BGM_TITLE)
    local ok2 = InitPcmChannel(scene, gameCh_,  "BGMGamePlayer",  Config.AUDIO_BGM_GAME)
    activeTrackName_ = "title"

    SoundPlayer.Init({
        scene = scene,
        voices = { SFX = 12, Dry = 8 },
    })

    SoundPlayer.Register("footstep_concrete", { bus = "SFX", max = 3, priority = 2, gain = 0.36 })
    SoundPlayer.Register("footstep_water",    { bus = "SFX", max = 3, priority = 2, gain = 0.40 })
    SoundPlayer.Register("footstep_metal",    { bus = "SFX", max = 3, priority = 2, gain = 0.36 })
    SoundPlayer.Register("ui_click",          { bus = "Dry", max = 3, priority = 6, gain = 0.60 })
    SoundPlayer.Register("ui_hover",          { bus = "Dry", max = 2, priority = 4, gain = 0.35 })
    SoundPlayer.Register("horror_diff_tick",  { bus = "Dry", max = 2, priority = 7, gain = 0.68 })

    SoundPlayer.Register("horror_heartbeat",     { bus = "Dry", max = 2, priority = 8, gain = 0.82, pitchJitter = 0.01 })
    SoundPlayer.Register("horror_swoosh",        { bus = "SFX", max = 3, priority = 5, gain = 0.55 })
    SoundPlayer.Register("horror_jump",          { bus = "SFX", max = 2, priority = 5, gain = 0.60 })
    SoundPlayer.Register("horror_slide",         { bus = "SFX", max = 2, priority = 5, gain = 0.60 })
    SoundPlayer.Register("horror_pill",          { bus = "Dry", max = 2, priority = 7, gain = 0.72 })
    SoundPlayer.Register("horror_talisman",      { bus = "Dry", max = 2, priority = 7, gain = 0.76 })
    SoundPlayer.Register("horror_battery",       { bus = "Dry", max = 2, priority = 7, gain = 0.72 })
    SoundPlayer.Register("horror_tape",          { bus = "Dry", max = 2, priority = 8, gain = 0.78 })
    SoundPlayer.Register("horror_buff",          { bus = "Dry", max = 2, priority = 8, gain = 0.80 })
    SoundPlayer.Register("horror_blackout",      { bus = "Dry", max = 2, priority = 9, gain = 0.88 })
    SoundPlayer.Register("horror_whisper",       { bus = "Dry", max = 2, priority = 8, gain = 0.75 })
    SoundPlayer.Register("horror_qte_hit",       { bus = "Dry", max = 3, priority = 9, gain = 0.80 })
    SoundPlayer.Register("horror_strobe",        { bus = "Dry", max = 2, priority = 10, gain = 0.94 })
    SoundPlayer.Register("horror_portal",        { bus = "Dry", max = 2, priority = 9, gain = 0.86 })
    SoundPlayer.Register("horror_hallucination", { bus = "Dry", max = 2, priority = 7, gain = 0.70 })
    SoundPlayer.Register("horror_jumpscare",     { bus = "Dry", max = 2, priority = 10, gain = 0.95 })
    SoundPlayer.Register("horror_growl",         { bus = "SFX", max = 2, priority = 6, gain = 0.66 })
    SoundPlayer.Register("horror_death",         { bus = "Dry", max = 1, priority = 10, gain = 0.95 })
    SoundPlayer.Register("horror_start_boom",    { bus = "Dry", max = 1, priority = 9, gain = 0.88 })

    local preloadList = {
        "ui_click", "ui_hover", "horror_diff_tick", "horror_start_boom",
        "horror_swoosh", "horror_jump", "horror_slide", "horror_heartbeat",
        "horror_pill", "horror_talisman", "horror_battery", "horror_tape",
        "horror_buff", "horror_blackout", "horror_whisper", "horror_qte_hit",
        "horror_strobe", "horror_portal", "horror_hallucination", "horror_jumpscare",
        "horror_growl", "horror_death", "footstep_concrete", "footstep_water", "footstep_metal",
    }
    for i = 1, #preloadList do
        local name = preloadList[i]
        local variants = SoundSynth.GetVariants(name) or 1
        for v = 1, variants do
            SoundSynth.Get(name, v)
        end
    end

    initialized_ = true
    ready_ = ok1 and ok2

    if ok1 then
        BeginChannelRamp(titleCh_, 0.72, 1.3, false)
    end
end

---@param bgmVol number 0..1
---@param sfxVol number 0..1
function AudioManager.SetVolumes(bgmVol, sfxVol)
    userBgmVol_ = math.max(0.0, math.min(1.0, bgmVol))
    userSfxVol_ = math.max(0.0, math.min(1.0, sfxVol))
    ApplyBusVolumes()
end

---@return boolean
function AudioManager.IsReady()
    return ready_
end

---@return boolean
function AudioManager.AreTracksUncompressed()
    if titleCh_.sound == nil or gameCh_.sound == nil then return false end
    return (not titleCh_.sound:IsCompressed()) and (not gameCh_.sound:IsCompressed())
end

function AudioManager.Unlock()
    if not initialized_ then return end
    if not unlocked_ then
        unlocked_ = true
        if audio.initialized and not audio.playing then
            pcall(function() audio:Play() end)
        end
    end
    if activeTrackName_ == "title" and titleCh_.targetGain > 0.001 then
        EnsureChannelPlaying(titleCh_)
    elseif activeTrackName_ == "game" and gameCh_.targetGain > 0.001 then
        EnsureChannelPlaying(gameCh_)
    end
end

---@param duration? number
function AudioManager.CrossfadeToGame(duration)
    local dur = math.max(0.1, duration or Config.AUDIO_CROSSFADE_DURATION)
    activeTrackName_ = "game"
    BeginChannelRamp(titleCh_, 0.0, dur, true)
    BeginChannelRamp(gameCh_, 0.86, dur, false)
end

---@param duration? number
function AudioManager.CrossfadeToTitle(duration)
    local dur = math.max(0.1, duration or Config.AUDIO_CROSSFADE_DURATION)
    activeTrackName_ = "title"
    BeginChannelRamp(gameCh_, 0.0, dur, true)
    BeginChannelRamp(titleCh_, 0.72, dur, false)
end

---@param targetGain number
---@param duration? number
function AudioManager.SetGameBgmGain(targetGain, duration)
    BeginChannelRamp(gameCh_, targetGain, duration or 0.6, false)
end

---@return string "title" | "game"
function AudioManager.GetActiveTrack()
    return activeTrackName_
end

---@param name string
---@param gain? number
---@param pitch? number
function AudioManager.Play(name, gain, pitch)
    if not initialized_ then return end
    SoundPlayer.Play(name, { gain = gain or 1.0, pitch = pitch or 1.0 })
end

---@param biomeId integer
function AudioManager.PlayFootstep(biomeId)
    if not initialized_ then return end
    if biomeId == Config.BIOME_SLAUGHTER or biomeId == Config.BIOME_LAB then
        SoundPlayer.Play("footstep_water", { gain = 0.48, pitch = (biomeId == Config.BIOME_LAB) and 1.12 or 0.95 })
    elseif biomeId == Config.BIOME_PUPPET or biomeId == Config.BIOME_CHAPEL then
        SoundPlayer.Play("footstep_concrete", { gain = 0.50, pitch = (biomeId == Config.BIOME_CHAPEL) and 0.78 or 0.86 })
    else
        SoundPlayer.Play("footstep_metal", { gain = 0.44, pitch = (biomeId == Config.BIOME_MORGUE) and 1.24 or 1.15 })
    end
end

---@param dt number
---@param isPlaying boolean
---@param speedRatio number 0..1
---@param sanRatio number 0..1
---@param dangerRatio number 0..1
---@return number heartbeatPulse 0..1
function AudioManager.Update(dt, isPlaying, speedRatio, sanRatio, dangerRatio)
    if not initialized_ then return 0.0 end
    heartbeatPulse_ = math.max(0.0, heartbeatPulse_ - dt * 3.4)
    StepChannelRamp(titleCh_, dt)
    StepChannelRamp(gameCh_, dt)

    if isPlaying then
        local stress = math.max(dangerRatio, (1.0 - sanRatio) * 0.9, speedRatio * 0.55)
        local beatInterval = 0.94 - stress * 0.56
        heartbeatTimer_ = heartbeatTimer_ + dt
        if heartbeatTimer_ >= beatInterval then
            heartbeatTimer_ = 0.0
            heartbeatPulse_ = 0.35 + stress * 0.65
            if not muted_ and stress > 0.14 then
                SoundPlayer.Play("horror_heartbeat", { gain = 0.25 + stress * 0.70, pitch = 0.94 + stress * 0.22 })
            end
        end

        growlTimer_ = growlTimer_ - dt
        if growlTimer_ <= 0.0 then
            growlTimer_ = 6.5 - dangerRatio * 3.0 + math.random() * 2.5
            if not muted_ and dangerRatio > 0.22 then
                SoundPlayer.Play("horror_growl", { gain = 0.30 + dangerRatio * 0.55 })
            end
        end
    else
        heartbeatTimer_ = 0.0
    end
    return heartbeatPulse_
end

function AudioManager.ToggleMute()
    muted_ = not muted_
    ApplyBusVolumes()
    return muted_
end

function AudioManager.IsMuted()
    return muted_
end

function AudioManager.Shutdown()
    if not initialized_ then return end
    if titleCh_.source then titleCh_.source:StopImmediate() end
    if gameCh_.source  then gameCh_.source:StopImmediate() end
    audio:ClearBusEffects(titleCh_.bus)
    audio:ClearBusEffects(gameCh_.bus)
    titleCh_.gainFx = nil; gameCh_.gainFx = nil
    titleCh_.source = nil; gameCh_.source = nil
    titleCh_.node   = nil; gameCh_.node   = nil
    SoundPlayer.Shutdown()
    initialized_ = false
    ready_ = false
end

return AudioManager
