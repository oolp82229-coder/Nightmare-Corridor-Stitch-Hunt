-- ============================================================================
-- Game/PlayerController.lua - Cinematic Handheld Flashlight Bobbing,
-- Low-SAN Breathing FOV, 1.2s Portal Protection, Seamless Jump/Slide Buffer,
-- Adrenaline Buff & Desperate QTE Struggle Sequence
-- ============================================================================

local Config = require("Game.Config")
local Materials = require("Game.Materials")
local Props = require("Game.Props")
local AudioManager = require("Game.AudioManager")

local PlayerController = {}

---@type Scene
local scene_
---@type Node
local runnerRoot_
---@type Node
local playerNode_
---@type Node
local playerVisual_
---@type Node
local maleVisual_
---@type Node
local femaleVisual_
---@type Light
local flashlight_
---@type Node
local flashlightNode_
---@type Node
local flashlightCone_
---@type Node
local strobeWaveNode_

---@type Node|nil
local pTorso_, pHead_, pPonytail_, pArmL_, pArmR_, pLegL_, pLegR_
local currentCharId_ = "male"

-- Pursuing Flesh Amalgam
---@type Node
local monsterNode_
---@type Node|nil
local mBody_, mHead_, mArmL_, mArmR_, mExtraL_, mExtraR_, mLegL_, mLegR_
---@type Light
local monsterGlow_

---@type Node
local cameraNode_
---@type Camera
local camera_

-- Player kinematics & 150ms seamless input buffering
local laneIdx_ = 2
local posX_ = 0.0
local posY_ = 0.0
local posZ_ = 0.0
local velY_ = 0.0
local isGrounded_ = true
local slideTimer_ = 0.0
local pendingSlide_ = false
local jumpBuffer_ = 0.0
local leanAngle_ = 0.0
local runCycle_ = 0.0
local breatheClock_ = 0.0
local lastStepPhase_ = 0.0
local invulnTimer_ = 0.0
local adrenalineMult_ = 1.0

-- Flesh Amalgam pursuit state
local monsterDist_ = Config.MONSTER_NORMAL_DIST
local monsterTargetDist_ = Config.MONSTER_NORMAL_DIST
local monsterX_ = 0.0
local monsterStunTimer_ = 0.0
local monsterCycle_ = 0.0

-- Strobe & camera FX
local strobeWaveTimer_ = 0.0
local strobeFlash_ = 0.0
local shakeIntensity_ = 0.0
local fovKick_ = 0.0
local portalWarpTimer_ = 0.0
local vibEnabled_ = true

-- Persistent scratch vectors, quaternion & colors (ZERO per-frame GC!)
local scratchPos_   = Vector3(0, 0, 0)
local scratchDir_   = Vector3(0, 0, 1)
local scratchScale_ = Vector3(1, 1, 1)
local scratchLook_  = Vector3(0, 0, 0)
local outPos_       = Vector3(0, 0, 0)
local scratchQ_     = Quaternion()
local TORCH_NORMAL_COL = Color(0.94, 0.97, 1.0)
local TORCH_STROBE_COL = Color(0.82, 0.96, 1.0)
local TORCH_PORTAL_COL = Color(0.68, 0.92, 1.0)

-- Active difficulty modifiers
local diffLaneSpeed_     = Config.LANE_SWITCH_SPEED
local diffTorchFov_      = 56.0
local diffTorchRange_    = 42.0
local diffTorchBright_   = 8.6
local diffMonsterNorm_   = Config.MONSTER_NORMAL_DIST
local diffMonsterAggro_  = 1.0
local diffMonsterDetect_ = 1.0

---@param style "light"|"medium"|"heavy"
local function Vibrate(style)
    if vibEnabled_ and sdk and sdk.VibrateShort then
        pcall(sdk.VibrateShort, sdk, style)
    end
end

---@param enabled boolean
function PlayerController.SetVibrationEnabled(enabled)
    vibEnabled_ = (enabled == true)
end

---@param scene Scene
---@param cameraNode Node
---@param enableShadows boolean
function PlayerController.Init(scene, cameraNode, enableShadows)
    scene_ = scene
    cameraNode_ = cameraNode
    camera_ = cameraNode_:GetComponent("Camera")

    runnerRoot_ = scene_:CreateChild("RunnerActorsRoot")

    playerNode_ = runnerRoot_:CreateChild("Player")
    playerVisual_ = playerNode_:CreateChild("PlayerVisual")

    maleVisual_ = playerVisual_:CreateChild("HeroMale")
    Props.Attach(maleVisual_, "survivor_male", "standard")

    femaleVisual_ = playerVisual_:CreateChild("HeroFemale")
    Props.Attach(femaleVisual_, "survivor_female", "standard")
    femaleVisual_:SetDeepEnabled(false)

    PlayerController.SetCharacter("male")

    -- Cinematic Handheld Tactical Flashlight SpotLight
    flashlightNode_ = playerNode_:CreateChild("Flashlight")
    flashlightNode_.position = Vector3(0.32, 1.20, 0.42)
    flashlightNode_.direction = Vector3(0.0, -0.06, 1.0)
    flashlight_ = flashlightNode_:CreateComponent("Light")
    flashlight_.lightType = LIGHT_SPOT
    flashlight_.color = TORCH_NORMAL_COL
    flashlight_.brightness = 8.6
    flashlight_.range = 42.0
    flashlight_.fov = 56.0
    flashlight_.castShadows = enableShadows
    if enableShadows then
        flashlight_.shadowBias = BiasParameters(0.00045, 0.5)
        flashlight_.shadowResolution = 0.5
    end

    local rimNode = playerNode_:CreateChild("PlayerRimLight")
    rimNode.position = Vector3(0.0, 2.1, -1.2)
    local rimLight = rimNode:CreateComponent("Light")
    rimLight.lightType = LIGHT_POINT
    rimLight.color = Color(0.62, 0.76, 0.94)
    rimLight.range = 6.5
    rimLight.brightness = 1.55
    rimLight.castShadows = false

    flashlightCone_ = flashlightNode_:CreateChild("FlashlightCone")
    flashlightCone_.position = Vector3(0, -0.05, 2.8)
    flashlightCone_.rotation = Quaternion(-90, Vector3.RIGHT)
    local coneSm = flashlightCone_:CreateComponent("StaticModel")
    coneSm.model = ConeGeometry(0.88, 5.4, 12, 1, true):ToModel()
    coneSm.material = Materials.Get("flashlightCone")
    coneSm.castShadows = false

    strobeWaveNode_ = runnerRoot_:CreateChild("StrobeWave")
    local waveSm = strobeWaveNode_:CreateComponent("StaticModel")
    waveSm.model = TorusGeometry(1.0, 0.14, 8, 22):ToModel()
    waveSm.material = Materials.Get("strobeWave")
    waveSm.castShadows = false
    strobeWaveNode_:SetDeepEnabled(false)

    monsterNode_ = runnerRoot_:CreateChild("FleshAmalgam")
    monsterNode_.scale = Vector3(0.78, 0.72, 0.78)
    Props.Attach(monsterNode_, "amalgam", "standard")
    mBody_   = monsterNode_:GetChild("body",      true)
    mHead_   = monsterNode_:GetChild("head",      true)
    mArmL_   = monsterNode_:GetChild("armL",      true)
    mArmR_   = monsterNode_:GetChild("armR",      true)
    mExtraL_ = monsterNode_:GetChild("extraArmL", true)
    mExtraR_ = monsterNode_:GetChild("extraArmR", true)
    mLegL_   = monsterNode_:GetChild("legL",      true)
    mLegR_   = monsterNode_:GetChild("legR",      true)

    local mgNode = monsterNode_:CreateChild("MonsterGlow")
    mgNode.position = Vector3(0, 2.0, 0.6)
    monsterGlow_ = mgNode:CreateComponent("Light")
    monsterGlow_.lightType = LIGHT_POINT
    monsterGlow_.color = Color(0.95, 0.12, 0.14)
    monsterGlow_.range = 8.5
    monsterGlow_.brightness = 2.6
    monsterGlow_.castShadows = false

    PlayerController.Reset()
end

---@param enableShadows boolean
function PlayerController.SetShadowsEnabled(enableShadows)
    if flashlight_ ~= nil then
        flashlight_.castShadows = enableShadows
    end
end

---@param charId string
function PlayerController.SetCharacter(charId)
    currentCharId_ = (charId == "female") and "female" or "male"
    if maleVisual_ == nil or femaleVisual_ == nil then return end
    local isFemale = (currentCharId_ == "female")
    maleVisual_:SetDeepEnabled(not isFemale)
    femaleVisual_:SetDeepEnabled(isFemale)

    local activeVis = isFemale and femaleVisual_ or maleVisual_
    pTorso_    = activeVis:GetChild("torso",    true)
    pHead_     = activeVis:GetChild("head",     true)
    pPonytail_ = activeVis:GetChild("ponytail", true)
    pArmL_     = activeVis:GetChild("armL",     true)
    pArmR_     = activeVis:GetChild("armR",     true)
    pLegL_     = activeVis:GetChild("legL",     true)
    pLegR_     = activeVis:GetChild("legR",     true)
end

---@param active boolean
function PlayerController.SetActive(active)
    if runnerRoot_ ~= nil then
        runnerRoot_:SetDeepEnabled(active)
        if active then PlayerController.SetCharacter(currentCharId_) end
    end
end

---@param diffCfg DifficultyConfig
function PlayerController.ApplyDifficulty(diffCfg)
    diffLaneSpeed_     = diffCfg.laneSwitchSpeed
    diffTorchFov_      = diffCfg.torchFov
    diffTorchRange_    = diffCfg.torchRange
    diffTorchBright_   = diffCfg.torchBrightness
    diffMonsterNorm_   = diffCfg.monsterNormalDist
    diffMonsterAggro_  = diffCfg.monsterAggroRate
    diffMonsterDetect_ = diffCfg.monsterDetectMult
    if flashlight_ ~= nil then
        flashlight_.fov = diffTorchFov_
        flashlight_.range = diffTorchRange_
        flashlight_.brightness = diffTorchBright_
    end
end

---@param mult number
function PlayerController.SetAdrenalineMult(mult)
    adrenalineMult_ = math.max(1.0, mult)
end

function PlayerController.Reset()
    laneIdx_ = 2
    posX_ = Config.LANES[2] or 0.0
    posY_ = 0.0
    posZ_ = 0.0
    velY_ = 0.0
    isGrounded_ = true
    slideTimer_ = 0.0
    pendingSlide_ = false
    jumpBuffer_ = 0.0
    leanAngle_ = 0.0
    runCycle_ = 0.0
    breatheClock_ = 0.0
    lastStepPhase_ = 0.0
    invulnTimer_ = 0.0
    adrenalineMult_ = 1.0

    monsterDist_ = diffMonsterNorm_
    monsterTargetDist_ = diffMonsterNorm_
    monsterX_ = 1.25
    monsterStunTimer_ = 0.0
    monsterCycle_ = 0.0

    strobeWaveTimer_ = 0.0
    strobeFlash_ = 0.0
    shakeIntensity_ = 0.0
    fovKick_ = 0.0
    portalWarpTimer_ = 0.0

    scratchPos_.x, scratchPos_.y, scratchPos_.z = posX_, posY_, posZ_
    playerNode_.position = scratchPos_
    playerVisual_.rotation = Quaternion.IDENTITY
    playerVisual_.scale = Vector3.ONE
    scratchPos_.x, scratchPos_.y, scratchPos_.z = monsterX_, 0.0, -monsterDist_
    monsterNode_.position = scratchPos_
    strobeWaveNode_:SetDeepEnabled(false)
end

--- Bug #4 Fix: Grant 1.2s Post-Portal Invulnerability Shield!
---@param duration number
function PlayerController.GrantPortalProtection(duration)
    invulnTimer_ = math.max(invulnTimer_, duration)
    portalWarpTimer_ = math.max(portalWarpTimer_, 0.72)
    fovKick_ = 15.0
    shakeIntensity_ = math.max(shakeIntensity_, 0.36)
    AudioManager.Play("horror_portal", 0.95)
    Vibrate("medium")
end

---@param invulnSeconds number
function PlayerController.TriggerWoundedHit(invulnSeconds)
    invulnTimer_ = math.max(invulnTimer_, invulnSeconds)
    monsterTargetDist_ = Config.MONSTER_CLOSE_DIST
    monsterDist_ = math.min(monsterDist_, Config.MONSTER_CLOSE_DIST + 0.35)
    shakeIntensity_ = math.max(shakeIntensity_, 0.72)
    fovKick_ = -8.0
    AudioManager.Play("horror_growl", 0.98, 1.15)
    Vibrate("heavy")
end

--- QTE Break-Free Success: blast Flesh Amalgam far away & grant invuln sprint!
function PlayerController.TriggerQteEscape()
    invulnTimer_ = math.max(invulnTimer_, Config.QTE_SUCCESS_INVULN)
    monsterStunTimer_ = 4.6
    monsterTargetDist_ = Config.MONSTER_FAR_DIST
    monsterDist_ = math.max(monsterDist_, 4.2)
    strobeFlash_ = 0.85
    shakeIntensity_ = 0.65
    fovKick_ = 14.0
    AudioManager.Play("horror_strobe", 0.95, 1.12)
    Vibrate("heavy")
end

--- Dramatic close-up camera shake during 1.2s Desperate Struggle QTE!
---@param dt number
---@param progress number 0..1
function PlayerController.UpdateQteStruggle(dt, progress)
    breatheClock_ = breatheClock_ + dt
    monsterCycle_ = monsterCycle_ + dt * 16.0
    local jitter = 0.16 * (1.0 - progress * 0.4)
    local sx = math.sin(breatheClock_ * 55.0) * jitter
    local sy = math.cos(breatheClock_ * 49.0) * jitter

    -- Pull monster right over survivor's shoulder!
    scratchPos_.x = posX_ + 0.42 + math.sin(monsterCycle_) * 0.08
    scratchPos_.y = 0.06
    scratchPos_.z = posZ_ - (1.10 + progress * 0.65)
    monsterNode_.position = scratchPos_

    scratchPos_.x = posX_ * 0.62 + sx
    scratchPos_.y = 2.65 + sy
    scratchPos_.z = posZ_ - 3.55
    cameraNode_.position = scratchPos_
    scratchLook_.x, scratchLook_.y, scratchLook_.z = posX_, 1.28, posZ_ + 1.8
    cameraNode_:LookAt(scratchLook_)
    camera_.fov = 54.0 + progress * 10.0 + math.sin(breatheClock_ * 40.0) * 1.6
end

---@param dir integer -1 left, +1 right
function PlayerController.MoveLane(dir)
    local nextLane = math.max(1, math.min(3, laneIdx_ + dir))
    if nextLane ~= laneIdx_ then
        laneIdx_ = nextLane
        local targetX = Config.LANES[laneIdx_] or 0.0
        posX_ = posX_ + (targetX - posX_) * 0.24
        AudioManager.Play("horror_swoosh", 0.72)
        Vibrate("light")
    end
end

function PlayerController.Jump()
    -- Bug #5 Fix: Always queue 150ms jump buffer if airborne; cancels active slide immediately!
    pendingSlide_ = false
    if isGrounded_ or (velY_ <= 0.0 and posY_ <= 0.30) then
        posY_ = 0.0
        velY_ = Config.JUMP_VELOCITY
        isGrounded_ = false
        slideTimer_ = 0.0
        jumpBuffer_ = 0.0
        AudioManager.Play("horror_jump", 0.75)
        Vibrate("light")
    else
        jumpBuffer_ = Config.INPUT_BUFFER_WINDOW
    end
end

function PlayerController.Slide()
    jumpBuffer_ = 0.0
    if not isGrounded_ then
        -- Fast-fall AND arm full ground slide on touchdown (never waste half the slide mid-air!)
        velY_ = math.min(velY_, Config.FAST_FALL_VELOCITY * adrenalineMult_)
        pendingSlide_ = true
    else
        pendingSlide_ = false
        slideTimer_ = Config.SLIDE_DURATION
    end
    AudioManager.Play("horror_slide", 0.75)
    Vibrate("light")
end

function PlayerController.TriggerStrobe()
    strobeFlash_ = 1.0
    strobeWaveTimer_ = 0.55
    invulnTimer_ = math.max(invulnTimer_, Config.STROBE_INVULN_TIME)
    monsterStunTimer_ = Config.STROBE_STUN_TIME
    monsterTargetDist_ = Config.MONSTER_FAR_DIST
    shakeIntensity_ = math.max(shakeIntensity_, 0.55)
    fovKick_ = 12.0

    scratchPos_.x, scratchPos_.y, scratchPos_.z = posX_, 1.25, posZ_ + 1.2
    strobeWaveNode_.position = scratchPos_
    scratchScale_.x, scratchScale_.y, scratchScale_.z = 0.8, 0.8, 0.8
    strobeWaveNode_.scale = scratchScale_
    strobeWaveNode_:SetDeepEnabled(true)
    AudioManager.Play("horror_strobe", 1.0)
    Vibrate("heavy")
end

function PlayerController.TriggerStumble()
    monsterTargetDist_ = Config.MONSTER_CLOSE_DIST
    monsterDist_ = math.min(monsterDist_, Config.MONSTER_CLOSE_DIST + 0.45)
    shakeIntensity_ = math.max(shakeIntensity_, 0.62)
    AudioManager.Play("horror_growl", 0.95, 1.1)
    Vibrate("heavy")
end

---@param amount number
function PlayerController.AddShake(amount)
    shakeIntensity_ = math.max(shakeIntensity_, amount)
end

---@return Vector3
function PlayerController.GetPosition()
    outPos_.x, outPos_.y, outPos_.z = posX_, posY_, posZ_
    return outPos_
end

---@return integer
function PlayerController.GetLane()
    return laneIdx_
end

---@return boolean
function PlayerController.IsSliding()
    return slideTimer_ > 0.0 and isGrounded_
end

---@return boolean
function PlayerController.IsMidLaneSwitch()
    return math.abs(posX_ - (Config.LANES[laneIdx_] or 0.0)) > 0.55
end

---@return boolean
function PlayerController.IsInvulnerable()
    return invulnTimer_ > 0.0
end

---@return number
function PlayerController.GetHitboxHeight()
    if slideTimer_ > 0.0 and isGrounded_ then
        return Config.PLAYER_SLIDE_HEIGHT
    end
    return Config.PLAYER_STAND_HEIGHT
end

---@return number
function PlayerController.GetRunCycle()
    return runCycle_
end

---@return number
function PlayerController.GetStrobeFlash()
    return strobeFlash_
end

---@return number
function PlayerController.GetDangerRatio()
    local span = Config.MONSTER_FAR_DIST - Config.MONSTER_MIN_DIST
    return math.max(0.0, math.min(1.0, 1.0 - (monsterDist_ - Config.MONSTER_MIN_DIST) / span))
end

---@param dt number
---@param speed number
---@param biomeId integer
---@param sanRatio number
---@param heartbeatPulse number
---@param isAlive boolean
---@return boolean caughtByMonster
function PlayerController.Update(dt, speed, biomeId, sanRatio, heartbeatPulse, isAlive)
    breatheClock_ = breatheClock_ + dt
    if isAlive then
        posZ_ = posZ_ + speed * dt
    end

    local targetX = Config.LANES[laneIdx_] or 0.0
    local dx = targetX - posX_
    posX_ = posX_ + dx * math.min(1.0, dt * diffLaneSpeed_ * adrenalineMult_)
    local targetLean = math.max(-22.0, math.min(22.0, -dx * 11.0))
    leanAngle_ = leanAngle_ + (targetLean - leanAngle_) * math.min(1.0, dt * 14.0)

    if jumpBuffer_ > 0.0 then jumpBuffer_ = math.max(0.0, jumpBuffer_ - dt) end
    if not isGrounded_ then
        velY_ = velY_ - Config.GRAVITY * dt
        posY_ = posY_ + velY_ * dt
        if posY_ <= 0.0 then
            posY_ = 0.0
            velY_ = 0.0
            isGrounded_ = true
            -- Execute buffered jump or armed fast-fall slide IMMEDIATELY on touchdown frame!
            if pendingSlide_ then
                pendingSlide_ = false
                slideTimer_ = Config.SLIDE_DURATION
            elseif jumpBuffer_ > 0.0 then
                jumpBuffer_ = 0.0
                velY_ = Config.JUMP_VELOCITY
                isGrounded_ = false
                slideTimer_ = 0.0
                AudioManager.Play("horror_jump", 0.75)
                Vibrate("light")
            end
        end
    end

    if slideTimer_ > 0.0 then slideTimer_ = math.max(0.0, slideTimer_ - dt) end
    if invulnTimer_ > 0.0 then invulnTimer_ = math.max(0.0, invulnTimer_ - dt) end

    scratchPos_.x, scratchPos_.y, scratchPos_.z = posX_, posY_, posZ_
    playerNode_.position = scratchPos_

    local slidingNow = (slideTimer_ > 0.0 and isGrounded_)
    if isAlive then
        runCycle_ = runCycle_ + dt * (speed * 0.72)
        if isGrounded_ and not slidingNow then
            local phase = math.floor(runCycle_ / math.pi)
            if phase ~= lastStepPhase_ then
                lastStepPhase_ = phase
                AudioManager.PlayFootstep(biomeId)
            end
        end
    end

    local stride = math.sin(runCycle_)
    local bob = (isGrounded_ and not slidingNow) and (math.abs(math.cos(runCycle_)) * 0.075) or 0.0
    if slidingNow then
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, -0.34, 0.0
        playerVisual_.position = scratchPos_
        scratchQ_:FromEulerAngles(-58.0, 0.0, leanAngle_ * 0.4)
        playerVisual_.rotation = scratchQ_
        scratchScale_.x, scratchScale_.y, scratchScale_.z = 1.0, 0.85, 1.0
        playerVisual_.scale = scratchScale_
    elseif not isGrounded_ then
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, 0.0
        playerVisual_.position = scratchPos_
        scratchQ_:FromEulerAngles(math.max(-18.0, math.min(20.0, -velY_ * 1.4)), 0.0, leanAngle_)
        playerVisual_.rotation = scratchQ_
        playerVisual_.scale = Vector3.ONE
    else
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, bob, 0.0
        playerVisual_.position = scratchPos_
        scratchQ_:FromEulerAngles(8.0, 0.0, leanAngle_)
        playerVisual_.rotation = scratchQ_
        playerVisual_.scale = Vector3.ONE
    end

    if pLegL_ and pLegR_ and pArmL_ and pArmR_ and pTorso_ then
        if slidingNow then
            scratchQ_:FromAngleAxis(-42.0, Vector3.RIGHT); pLegL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis( 18.0, Vector3.RIGHT); pLegR_.rotation = scratchQ_
            scratchQ_:FromAngleAxis( 35.0, Vector3.RIGHT); pArmL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-35.0, Vector3.RIGHT); pArmR_.rotation = scratchQ_
            scratchQ_:FromAngleAxis( 12.0, Vector3.RIGHT); pTorso_.rotation = scratchQ_
        elseif not isGrounded_ then
            scratchQ_:FromAngleAxis(-34.0, Vector3.RIGHT); pLegL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis( 28.0, Vector3.RIGHT); pLegR_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-52.0, Vector3.RIGHT); pArmL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-42.0, Vector3.RIGHT); pArmR_.rotation = scratchQ_
            scratchQ_:FromAngleAxis( 10.0, Vector3.RIGHT); pTorso_.rotation = scratchQ_
        else
            scratchQ_:FromAngleAxis( stride * 44.0, Vector3.RIGHT); pLegL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-stride * 44.0, Vector3.RIGHT); pLegR_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-stride * 38.0, Vector3.RIGHT); pArmL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-26.0 + stride * 8.0, Vector3.RIGHT); pArmR_.rotation = scratchQ_
            scratchQ_:FromEulerAngles(6.0, stride * 6.0, 0.0); pTorso_.rotation = scratchQ_
        end
    end
    if pPonytail_ then
        local ptPitch = slidingNow and -24.0 or (not isGrounded_ and (-velY_ * 1.6) or (12.0 + math.abs(stride) * 14.0))
        scratchQ_:FromEulerAngles(ptPitch, -leanAngle_ * 0.7, stride * 14.0)
        pPonytail_.rotation = scratchQ_
    end

    -- Cinematic Handheld Flashlight: Figure-8 Run-Rhythm Bobbing & Natural Attenuation!
    if strobeFlash_ > 0.0 then
        strobeFlash_ = math.max(0.0, strobeFlash_ - dt * 2.1)
    end
    local breathBobY = math.sin(runCycle_ * 2.0) * 0.055 + math.sin(breatheClock_ * 2.6) * 0.018
    local breathBobX = math.cos(runCycle_) * 0.042
    local swayPitch  = -0.07 + math.sin(runCycle_ * 2.0) * 0.036 + (slidingNow and -0.06 or 0.0)
    local swayYaw    = -leanAngle_ * 0.009 + math.cos(runCycle_) * 0.038

    scratchPos_.x = 0.32 + breathBobX
    scratchPos_.y = (slidingNow and 0.56 or 1.20) + breathBobY
    scratchPos_.z = 0.42
    flashlightNode_.position = scratchPos_
    scratchDir_.x, scratchDir_.y, scratchDir_.z = swayYaw, swayPitch, 1.0
    flashlightNode_.direction = scratchDir_:Normalized()

    local torchFlick = 1.0
    if sanRatio < 0.38 and strobeFlash_ < 0.1 and math.sin(runCycle_ * 5.7) > 0.80 then
        torchFlick = 0.34
    end
    local invulnBoost = (invulnTimer_ > 0.0) and 1.25 or 1.0
    flashlight_.brightness = (diffTorchBright_ * torchFlick * invulnBoost) + strobeFlash_ * 21.0
    flashlight_.fov = diffTorchFov_ + strobeFlash_ * 34.0
    flashlight_.range = diffTorchRange_ + strobeFlash_ * 24.0
    if strobeFlash_ > 0.1 then
        flashlight_.color = TORCH_STROBE_COL
    elseif invulnTimer_ > 0.0 then
        flashlight_.color = TORCH_PORTAL_COL
    else
        flashlight_.color = TORCH_NORMAL_COL
    end

    if strobeWaveTimer_ > 0.0 then
        strobeWaveTimer_ = strobeWaveTimer_ - dt
        local progress = 1.0 - (strobeWaveTimer_ / 0.55)
        local sc = 0.8 + progress * 10.5
        scratchPos_.x, scratchPos_.y, scratchPos_.z = posX_, 1.25, posZ_ + 1.2 + progress * 28.0
        strobeWaveNode_.position = scratchPos_
        scratchScale_.x, scratchScale_.y, scratchScale_.z = sc, sc * 0.65, sc * 0.4
        strobeWaveNode_.scale = scratchScale_
        if strobeWaveTimer_ <= 0.0 then
            strobeWaveNode_:SetDeepEnabled(false)
        end
    end

    -- Flesh Amalgam pursuit AI
    local caughtByMonster = false
    if monsterStunTimer_ > 0.0 then
        monsterStunTimer_ = math.max(0.0, monsterStunTimer_ - dt)
        monsterTargetDist_ = Config.MONSTER_FAR_DIST
    elseif isAlive then
        local sanThreshold = 0.28 * diffMonsterDetect_
        if sanRatio <= 0.01 then
            monsterTargetDist_ = Config.MONSTER_MIN_DIST - 0.1
        elseif sanRatio < sanThreshold then
            local creepT = (sanThreshold - sanRatio) / math.max(0.05, sanThreshold)
            monsterTargetDist_ = diffMonsterNorm_ - creepT * (diffMonsterNorm_ - 1.65)
        else
            monsterTargetDist_ = monsterTargetDist_ + (diffMonsterNorm_ - monsterTargetDist_) * math.min(1.0, dt * (0.24 / diffMonsterAggro_))
        end
    else
        monsterTargetDist_ = 1.25
    end

    local distRate = (monsterTargetDist_ > monsterDist_) and 6.5 or (1.45 * diffMonsterAggro_)
    monsterDist_ = monsterDist_ + (monsterTargetDist_ - monsterDist_) * math.min(1.0, dt * distRate)
    if isAlive and invulnTimer_ <= 0.0 and monsterDist_ <= Config.MONSTER_MIN_DIST then
        caughtByMonster = true
    end

    local sideBias = (laneIdx_ == 3) and -1.25 or 1.25
    local targetMX = posX_ * 0.85 + sideBias * math.min(1.0, (monsterDist_ - 1.35) / 1.4)
    monsterX_ = monsterX_ + (targetMX - monsterX_) * math.min(1.0, dt * (4.5 * diffMonsterDetect_))
    monsterCycle_ = monsterCycle_ + dt * (speed * 0.48 * diffMonsterAggro_)
    scratchPos_.x, scratchPos_.y, scratchPos_.z = monsterX_, math.abs(math.sin(monsterCycle_)) * 0.14, posZ_ - monsterDist_
    monsterNode_.position = scratchPos_

    local stunWobble = (monsterStunTimer_ > 0.0) and (math.sin(monsterCycle_ * 4.0) * 18.0) or 0.0
    scratchQ_:FromEulerAngles((monsterStunTimer_ > 0.0) and -16.0 or 16.0, stunWobble - sideBias * 10.0, math.sin(monsterCycle_) * 7.0)
    monsterNode_.rotation = scratchQ_

    if mBody_ and mHead_ and mArmL_ and mArmR_ and mLegL_ and mLegR_ then
        local ms = math.sin(monsterCycle_)
        local mc = math.cos(monsterCycle_)
        scratchQ_:FromAngleAxis( ms * 34.0, Vector3.RIGHT); mLegL_.rotation = scratchQ_
        scratchQ_:FromAngleAxis(-ms * 34.0, Vector3.RIGHT); mLegR_.rotation = scratchQ_
        if monsterStunTimer_ > 0.0 then
            scratchQ_:FromEulerAngles(-55.0 + ms * 16.0, -25.0, 0.0); mArmL_.rotation = scratchQ_
            scratchQ_:FromEulerAngles(-55.0 - ms * 16.0,  25.0, 0.0); mArmR_.rotation = scratchQ_
            scratchQ_:FromEulerAngles(-24.0, mc * 28.0, 0.0); mHead_.rotation = scratchQ_
        else
            scratchQ_:FromEulerAngles(-12.0 + ms * 26.0,  10.0,  ms * 10.0); mArmL_.rotation = scratchQ_
            scratchQ_:FromEulerAngles(-12.0 - ms * 28.0, -10.0, -ms * 10.0); mArmR_.rotation = scratchQ_
            scratchQ_:FromEulerAngles(8.0 + mc * 8.0, ms * 12.0, mc * 10.0); mHead_.rotation = scratchQ_
        end
        if mExtraL_ and mExtraR_ then
            scratchQ_:FromEulerAngles(math.sin(monsterCycle_ * 2.3) * 24.0, 0.0, math.cos(monsterCycle_ * 1.9) * 14.0)
            mExtraL_.rotation = scratchQ_
            scratchQ_:FromEulerAngles(math.cos(monsterCycle_ * 2.5) * 24.0, 0.0, -math.sin(monsterCycle_ * 2.1) * 14.0)
            mExtraR_.rotation = scratchQ_
        end
    end

    local danger = PlayerController.GetDangerRatio()
    monsterGlow_.brightness = 2.0 + danger * 2.8 + heartbeatPulse * 1.8

    -- Cinematic Camera Bobbing + Low-SAN (<40%) Breathing FOV Zoom!
    shakeIntensity_ = math.max(0.0, shakeIntensity_ - dt * 1.9)
    fovKick_ = fovKick_ + (0.0 - fovKick_) * math.min(1.0, dt * 5.0)
    if portalWarpTimer_ > 0.0 then portalWarpTimer_ = math.max(0.0, portalWarpTimer_ - dt) end

    local madness = 1.0 - sanRatio
    local shakeAmp = shakeIntensity_ * 0.22 + heartbeatPulse * (0.042 + danger * 0.05)
    local runCamBobY = (isGrounded_ and not slidingNow) and (math.sin(runCycle_ * 2.0) * 0.048) or 0.0
    local runCamBobX = (isGrounded_ and not slidingNow) and (math.cos(runCycle_) * 0.032) or 0.0
    local sx = math.sin(runCycle_ * 17.3) * shakeAmp + runCamBobX
    local sy = math.cos(runCycle_ * 21.1) * shakeAmp + runCamBobY

    scratchPos_.x = posX_ * 0.56 + sx
    scratchPos_.y = 3.75 + posY_ * 0.36 + (slidingNow and -0.25 or 0.0) + sy
    scratchPos_.z = posZ_ - 5.45 + heartbeatPulse * 0.12
    cameraNode_.position = scratchPos_

    scratchLook_.x = posX_ * 0.38
    scratchLook_.y = 1.25 + posY_ * 0.22
    scratchLook_.z = posZ_ + 11.8
    cameraNode_:LookAt(scratchLook_)

    local sanityRoll = math.sin(runCycle_ * 0.42) * madness * 7.5
    local warpRoll = math.sin(portalWarpTimer_ * 18.0) * portalWarpTimer_ * 12.0
    scratchQ_:FromAngleAxis(-leanAngle_ * 0.14 + sanityRoll + warpRoll, Vector3.FORWARD)
    cameraNode_:Rotate(scratchQ_, TS_LOCAL)

    -- Dynamic Low-SAN Breathing FOV (<40% SAN pulses smoothly ±3.8 deg!)
    local sanBreathFov = 0.0
    if sanRatio < 0.40 then
        local panicFactor = (0.40 - sanRatio) / 0.40
        sanBreathFov = math.sin(breatheClock_ * 3.8) * (3.8 * panicFactor)
    end
    local speedRatio = math.max(0.0, math.min(1.0, (speed - Config.BASE_SPEED) / (Config.MAX_SPEED - Config.BASE_SPEED)))
    camera_.fov = 66.0 + speedRatio * 10.0 + heartbeatPulse * 2.2 + sanBreathFov + fovKick_

    return caughtByMonster
end

return PlayerController
