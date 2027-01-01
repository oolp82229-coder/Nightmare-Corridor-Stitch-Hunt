-- ============================================================================
-- Game/TitleStage.lua - Real-Time 3D Dynamic Title Diorama with Strict
-- Lifecycle Isolation (Mount on Title / Full Unload & Destroy on Gameplay!)
-- ============================================================================

local Props = require("Game.Props")

local TitleStage = {}

local STAGE_ORIGIN = Vector3(0.0, 0.0, -80.0)

---@type Scene
local scene_
local enableShadows_ = false

-- Dynamically mounted scene nodes (completely destroyed on Unmount() -> 0 GPU/CPU leak!)
---@type Node|nil
local root_ = nil
---@type Node|nil
local survivorNode_ = nil
---@type Node|nil
local sTorso_, sHead_, sPupilL_, sPupilR_, sPonytail_, sArmL_, sArmR_
local currentCharId_ = "male"
---@type Node|nil
local lurkerNode_ = nil
---@type Node|nil
local lurkerEyes_ = nil
---@type Node|nil
local handNode_ = nil
---@type Node[]
local fingerBones_ = {}
---@type Light|nil
local overheadLight_ = nil
---@type Light|nil
local faceFillLight_ = nil
---@type Light|nil
local rimDoorLight_ = nil
---@type CascadeParticleSystem|nil
local dustRes_ = nil
---@type CascadeParticleSystemInstance|nil
local dustInst_ = nil

local mounted_ = false
local animTime_ = 0.0

-- Reusable scratch vectors & quaternion (ZERO Update GC allocations!)
local scratchCamPos_ = Vector3(0, 0, 0)
local scratchLookAt_ = Vector3(0, 0, 0)
local scratchVec_    = Vector3(0, 0, 0)
local scratchQ_      = Quaternion()

---@param scene Scene
---@param enableShadows boolean
function TitleStage.Init(scene, enableShadows)
    scene_ = scene
    enableShadows_ = enableShadows
    -- Preload dust particle template once at Loading phase!
    dustRes_ = cache:GetResource("CascadeParticleSystem", "Effects/DustMotes.effect")
end

local function MountSurvivorActor()
    if root_ == nil then return end
    if survivorNode_ ~= nil then
        survivorNode_:Remove()
        survivorNode_ = nil
    end
    local propName = (currentCharId_ == "female") and "survivor_female" or "survivor_male"
    survivorNode_ = root_:CreateChild("TitleSurvivor")
    survivorNode_.position = Vector3(-0.34, 0.0, 0.35)
    survivorNode_.rotation = Quaternion(0.0, 172.0, 0.0)
    Props.Attach(survivorNode_, propName, "standard")

    sTorso_    = survivorNode_:GetChild("torso",    true)
    sHead_     = survivorNode_:GetChild("head",     true)
    sPupilL_   = survivorNode_:GetChild("pupilL",   true)
    sPupilR_   = survivorNode_:GetChild("pupilR",   true)
    sPonytail_ = survivorNode_:GetChild("ponytail", true)
    sArmL_     = survivorNode_:GetChild("armL",     true)
    sArmR_     = survivorNode_:GetChild("armR",     true)
end

---@param charId string "male" | "female"
function TitleStage.SetCharacter(charId)
    if charId ~= "male" and charId ~= "female" then return end
    if currentCharId_ == charId and survivorNode_ ~= nil then return end
    currentCharId_ = charId
    if mounted_ then
        MountSurvivorActor()
    end
end

--- Mount the 3D Title Diorama cleanly from pre-cached Props models (<2ms!)
function TitleStage.Mount()
    if mounted_ then return end
    animTime_ = 0.0
    fingerBones_ = {}

    root_ = scene_:CreateChild("TitleStageRoot")
    root_.position = STAGE_ORIGIN

    -- 1. Single-batch merged decaying corridor corner with hollow pitch-black doorway!
    local roomNode = root_:CreateChild("TitleRoom")
    Props.Attach(roomNode, "titleStageRoom", "standard")

    -- 2. Hanging rusted meat hook in dark left shadow
    local hookNode = root_:CreateChild("TitleHook")
    hookNode.position = Vector3(-2.15, 4.0, 2.35)
    Props.Attach(hookNode, "meatHook", "standard")

    -- 3. Trembling Survivor standing center-left foreground (Male or Female!)
    MountSurvivorActor()

    -- 4. Lurking Monster hidden deep in pitch-black rear doorway (ONLY glowing eyes visible!)
    lurkerNode_ = root_:CreateChild("TitleLurker")
    lurkerNode_.position = Vector3(1.12, 0.05, 3.95)
    lurkerNode_.rotation = Quaternion(0.0, 188.0, 0.0)
    Props.Attach(lurkerNode_, "titleLurker", "standard")
    lurkerEyes_ = lurkerNode_:GetChild("eyes", true)

    -- 5. Gnarled 5-fingered Monster Claw Hand wrapping around the rusted doorframe lip
    handNode_ = root_:CreateChild("TitleLurkerHand")
    handNode_.position = Vector3(0.62, 1.50, 3.36)
    handNode_.rotation = Quaternion(2.0, 12.0, -6.0)
    handNode_.scale = Vector3(1.22, 1.22, 1.22)
    Props.Attach(handNode_, "titleLurkerHand", "standard")

    for i = 1, 5 do
        local fb = handNode_:GetChild("f" .. i, true)
        if fb ~= nil then
            fingerBones_[#fingerBones_ + 1] = fb
        end
    end

    -- 6. Lean Noir Lighting (3 focused lights -> crisp Rembrandt mood & locked 60 FPS!)
    local ovNode = root_:CreateChild("TitleOverheadLight")
    ovNode.position = Vector3(-0.35, 3.72, 0.72)
    ovNode:LookAt(STAGE_ORIGIN + Vector3(-0.20, 0.85, 0.90))
    overheadLight_ = ovNode:CreateComponent("Light")
    overheadLight_.lightType = LIGHT_SPOT
    overheadLight_.color = Color(0.66, 0.82, 0.98)
    overheadLight_.brightness = 5.4
    overheadLight_.range = 12.0
    overheadLight_.fov = 76.0
    overheadLight_.castShadows = enableShadows_
    if enableShadows_ then
        overheadLight_.shadowBias = BiasParameters(0.00045, 0.5)
        overheadLight_.shadowResolution = 0.5
    end

    local ffNode = root_:CreateChild("TitleFaceFill")
    ffNode.position = Vector3(-1.02, 1.44, -0.48)
    faceFillLight_ = ffNode:CreateComponent("Light")
    faceFillLight_.lightType = LIGHT_POINT
    faceFillLight_.color = Color(0.86, 0.93, 1.0)
    faceFillLight_.brightness = 2.6
    faceFillLight_.range = 3.6
    faceFillLight_.castShadows = false

    local rimNode = root_:CreateChild("TitleDoorEdgeRim")
    rimNode.position = Vector3(0.18, 1.66, 2.55)
    rimDoorLight_ = rimNode:CreateComponent("Light")
    rimDoorLight_.lightType = LIGHT_POINT
    rimDoorLight_.color = Color(0.62, 0.80, 1.0)
    rimDoorLight_.brightness = 2.25
    rimDoorLight_.range = 2.3
    rimDoorLight_.castShadows = false

    -- 7. Lightweight floating 3D dust motes (strictly destroyed on Unmount!)
    if dustRes_ ~= nil then
        dustInst_ = CascadeParticle.SpawnEmitterAttached(
            dustRes_, root_, Vector3(0, 0.5, 0.2), Quaternion.IDENTITY, Vector3.ONE, false
        )
    end

    mounted_ = true
    print("[TitleStage] Mounted dynamic 3D diorama")
end

--- COMPLETELY Pause, Unload & Destroy Title Screen 3D Stage (Zero background GPU/CPU cost!)
function TitleStage.Unmount()
    if not mounted_ then return end
    if dustInst_ ~= nil then
        pcall(function() dustInst_:Deactivate() end)
        dustInst_ = nil
    end
    if root_ ~= nil then
        root_:Remove()
        root_ = nil
    end
    survivorNode_ = nil
    sTorso_, sHead_, sPupilL_, sPupilR_, sPonytail_, sArmL_, sArmR_ = nil, nil, nil, nil, nil, nil, nil
    lurkerNode_ = nil
    lurkerEyes_ = nil
    handNode_ = nil
    fingerBones_ = {}
    overheadLight_ = nil
    faceFillLight_ = nil
    rimDoorLight_ = nil
    mounted_ = false
    print("[TitleStage] Unmounted & destroyed all Title 3D nodes, lights & animations")
end

---@return boolean
function TitleStage.IsActive()
    return mounted_
end

---@param dt number
---@param cameraNode Node
---@param camera Camera
---@param transitionProgress number 0 = idle title, 0..1 = smooth camera push-in
function TitleStage.Update(dt, cameraNode, camera, transitionProgress)
    if not mounted_ then return end
    animTime_ = animTime_ + dt
    local t = animTime_

    -- 1. Flickering broken cold fluorescent tube
    local flick = 1.0
    local w1 = math.sin(t * 9.7) * math.sin(t * 27.3)
    local w2 = math.sin(t * 43.1 + 1.4)
    if w1 > 0.78 and w2 > 0.15 then
        flick = 0.22
    elseif w1 > 0.58 then
        flick = 0.64
    end
    if overheadLight_ then overheadLight_.brightness = 5.4 * flick end
    if faceFillLight_ then faceFillLight_.brightness = 2.55 + (flick - 0.8) * 0.35 + math.sin(t * 14.0) * 0.08 end
    if rimDoorLight_  then rimDoorLight_.brightness  = 2.15 + math.sin(t * 3.1) * 0.24 end

    -- 2. Expressive trembling Survivor (anxious breathing + looking left/right + glancing back!)
    local breath = math.sin(t * 3.6)
    local shiverX = math.sin(t * 31.0) * 0.0045
    local shiverRot = math.cos(t * 27.0) * 0.65

    local cycle = t % 9.5
    local headYaw, headPitch, torsoYaw, eyeShiftX = 0.0, 2.0, 0.0, 0.0

    if cycle < 2.2 then
        local p = math.sin((cycle / 2.2) * math.pi)
        headYaw, torsoYaw, eyeShiftX = -26.0 * p, -7.0 * p, -0.011 * p
    elseif cycle < 4.5 then
        local p = (cycle - 2.2) / 2.3
        headYaw = math.sin(p * math.pi * 2.0) * 6.0
        eyeShiftX = math.sin(p * math.pi * 4.0) * 0.010
    elseif cycle < 6.8 then
        local p = math.sin(((cycle - 4.5) / 2.3) * math.pi)
        headYaw, torsoYaw, eyeShiftX = 28.0 * p, 8.0 * p, 0.011 * p
    else
        local p = math.sin(((cycle - 6.8) / 2.7) * math.pi)
        headYaw, headPitch, torsoYaw, eyeShiftX = -48.0 * p, -5.0 * p, -22.0 * p, -0.012 * p
    end

    if sTorso_ then
        scratchVec_.x, scratchVec_.y, scratchVec_.z = shiverX, 0.92 + breath * 0.018, 0.0
        sTorso_.position = scratchVec_
        scratchQ_:FromEulerAngles(4.0 + breath * 2.2, torsoYaw, shiverRot * 0.4)
        sTorso_.rotation = scratchQ_
    end
    if sHead_ then
        scratchQ_:FromEulerAngles(headPitch - breath * 1.4, headYaw + shiverRot * 0.3, math.sin(t * 2.1) * 2.8)
        sHead_.rotation = scratchQ_
    end
    if sPonytail_ then
        -- Flowing ponytail swings gently opposite head turns & breathing!
        scratchQ_:FromEulerAngles(4.0 + breath * 3.0, -headYaw * 0.25, math.sin(t * 2.4) * 5.0)
        sPonytail_.rotation = scratchQ_
    end
    if sPupilL_ and sPupilR_ then
        local jy = math.sin(t * 19.0) * 0.0018
        local pxOff = (currentCharId_ == "female") and 0.048 or 0.052
        local pyOff = (currentCharId_ == "female") and 0.172 or 0.175
        local pzOff = (currentCharId_ == "female") and 0.148 or 0.154
        scratchVec_.x, scratchVec_.y, scratchVec_.z = -pxOff + eyeShiftX, pyOff + jy, pzOff
        sPupilL_.position = scratchVec_
        scratchVec_.x = pxOff + eyeShiftX
        sPupilR_.position = scratchVec_
    end
    if sArmL_ and sArmR_ then
        scratchQ_:FromEulerAngles(-32.0 + breath * 4.0, 22.0, 12.0 + shiverRot)
        sArmL_.rotation = scratchQ_
        scratchQ_:FromEulerAngles(-26.0 + breath * 3.2, -24.0, -10.0 - shiverRot * 1.2)
        sArmR_.rotation = scratchQ_
    end

    -- 3. Lurking Monster in dark doorway: glowing eyes + involuntary finger twitches!
    if lurkerNode_ then
        local retreat = (cycle >= 7.2 and cycle <= 9.0) and 0.16 or 0.0
        scratchVec_.x = 1.12 + math.sin(t * 0.9) * 0.03
        scratchVec_.y = 0.05 + math.sin(t * 1.5) * 0.04
        scratchVec_.z = 3.95 + retreat
        lurkerNode_.position = scratchVec_
    end
    if lurkerEyes_ then
        scratchQ_:FromEulerAngles(0.0, 0.0, math.sin(t * 0.85) * 7.0)
        lurkerEyes_.rotation = scratchQ_
    end
    if handNode_ then
        for idx = 1, #fingerBones_ do
            local fb = fingerBones_[idx]
            local phase = t * (2.6 + idx * 0.75) + idx * 1.9
            local raw = math.sin(phase) * math.sin(phase * 3.7)
            local twitch = (raw > 0.62) and ((raw - 0.62) * 38.0) or 0.0
            scratchQ_:FromEulerAngles(twitch, 0.0, math.sin(t * 1.4 + idx) * 2.5)
            fb.rotation = scratchQ_
        end
    end

    -- 4. Handheld breathing camera + Portrait/Landscape responsive framing & smooth push-in!
    local isPortrait = (graphics:GetWidth() < graphics:GetHeight())
    local ease = transitionProgress * transitionProgress * (3.0 - 2.0 * transitionProgress)
    local swayX = math.sin(t * 0.65) * 0.050 * (1.0 - ease)
    local swayY = math.cos(t * 0.90) * 0.030 * (1.0 - ease)
    local baseCamX  = isPortrait and  0.18 or -0.12
    local baseCamZ  = isPortrait and -2.95 or -1.52
    local baseLookX = isPortrait and  0.22 or  0.20
    local baseFov   = isPortrait and  63.0 or  50.0

    scratchCamPos_.x = STAGE_ORIGIN.x + (baseCamX + swayX) * (1.0 - ease) + 0.55 * ease
    scratchCamPos_.y = STAGE_ORIGIN.y + (1.58 + swayY) * (1.0 - ease) + 1.62 * ease
    scratchCamPos_.z = STAGE_ORIGIN.z + baseCamZ * (1.0 - ease) + 1.85 * ease
    cameraNode.position = scratchCamPos_

    scratchLookAt_.x = STAGE_ORIGIN.x + baseLookX * (1.0 - ease) + 0.95 * ease
    scratchLookAt_.y = STAGE_ORIGIN.y + 1.46 * (1.0 - ease) + 1.65 * ease
    scratchLookAt_.z = STAGE_ORIGIN.z + 2.40 * (1.0 - ease) + 5.20 * ease
    cameraNode:LookAt(scratchLookAt_)

    camera.fov = baseFov + ease * 16.0
end

return TitleStage
