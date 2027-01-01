-- ============================================================================
-- Game/WorldBuilder.lua - 6-Biome Seamless Horror Corridor Engine
-- Biomes:
--   1. Bloody Slaughterhouse   4. Corroded Sub-Morgue
--   2. Watching Puppet House   5. Charred Chapel
--   3. Endless Mirror Corridor 6. Abyssal Bio-Lab
-- Features:
--   * Zero-GC pre-mounted 6-biome segment swapping (instant realm transitions!)
--   * Flickering bad-contact ceiling lamps + Blackout Event full darkness!
--   * Deep exponential-feel fog + Fog-Horizon Frustum Hibernation
--   * Flashlight-edge atmospheric dust motes (Cinematic mode)
-- ============================================================================

local Config = require("Game.Config")
local Materials = require("Game.Materials")
local Props = require("Game.Props")

local WorldBuilder = {}

---@class CorridorSegment
---@field root Node
---@field z number
---@field biomeId integer
---@field biomeGroups Node[]
---@field hooks Node[]
---@field dollHeads Node[]
---@field dollBodyYaws number[]
---@field phase number

---@type Scene
local scene_
---@type Zone
local zone_
---@type Light
local dirLight_
---@type Node
local corridorRoot_
---@type CorridorSegment[]
local segments_ = {}
---@type { node: Node, light: Light, phase: number }[]
local corridorLights_ = {}
---@type Node
local riftNode_
---@type Node
local riftVortex_
---@type Light
local riftLight_
---@type CascadeParticleSystem|nil
local dustRes_ = nil
---@type CascadeParticleSystemInstance|nil
local dustInst_ = nil
---@type Node|nil
local dustNode_ = nil

-- Mirror Corridor reflections (pre-built for both Male & Female!)
---@type Node
local mirrorReflectRoot_
---@type Node
local mirrorPlayerNode_
---@type Node
local mirrorMaleNode_
---@type Node
local mirrorFemaleNode_
---@type Node|nil
local mirrorLegL_ = nil
---@type Node|nil
local mirrorLegR_ = nil
---@type Node
local mirrorGhostNode_
local currentCharId_ = "male"
local perfTier_ = 2
local cinematicMode_ = true

-- Biome, blackout & portal state
local currentBiome_ = Config.BIOME_SLAUGHTER
local nextBiome_ = Config.BIOME_PUPPET
local nextPortalZ_ = Config.FIRST_PORTAL_DIST
local portalActive_ = false
local furthestZ_ = 0.0
local envTime_ = 0.0
local titleMode_ = true
local isMobile_ = false
local blackoutActive_ = false

-- Persistent smoothed colors & scratch objects (ZERO per-frame GC allocation!)
local curFogCol_   = Color(0.030, 0.040, 0.056, 1.0)
local curAmbCol_   = Color(0.078, 0.096, 0.122, 1.0)
local curDirCol_   = Color(0.46, 0.56, 0.70, 1.0)
local outFogCol_   = Color(0, 0, 0, 1)
local outAmbCol_   = Color(0, 0, 0, 1)
local outDirCol_   = Color(0, 0, 0, 1)
local scratchPos_  = Vector3(0, 0, 0)
local scratchQ_    = Quaternion()
local curFogStart_ = 8.5
local curFogEnd_   = 48.0
local diffFogStartScale_ = 1.0
local diffFogEndScale_   = 1.0

local FLASH_COL    = Color(0.75, 0.90, 1.0, 1.0)
local FLASH_AMB    = Color(0.82, 0.94, 1.0, 1.0)
local BLACKOUT_AMB = Color(0.010, 0.012, 0.018, 1.0)
local BLACKOUT_FOG = Color(0.006, 0.008, 0.012, 1.0)

---@param dst Color
---@param a Color
---@param b Color
---@param t number
local function LerpColorInto(dst, a, b, t)
    local k = (t < 0.0) and 0.0 or ((t > 1.0) and 1.0 or t)
    dst.r = a.r + (b.r - a.r) * k
    dst.g = a.g + (b.g - a.g) * k
    dst.b = a.b + (b.b - a.b) * k
    dst.a = 1.0
end

---@param seg CorridorSegment
local function PopulateSlaughter(seg)
    local g = seg.biomeGroups[Config.BIOME_SLAUGHTER]
    Props.Attach(g, "slaughterSeg", "standard")
    local H = Config.CORRIDOR_HEIGHT
    for _, side in ipairs({ { x = -3.85, z = -2.2 }, { x = 3.85, z = 2.6 } }) do
        local hook = g:CreateChild("MeatHook")
        hook.position = Vector3(side.x, H - 0.25, side.z)
        Props.Attach(hook, "meatHook", "standard")
        seg.hooks[#seg.hooks + 1] = hook
    end
end

---@param seg CorridorSegment
---@param idx integer
local function PopulatePuppet(seg, idx)
    local g = seg.biomeGroups[Config.BIOME_PUPPET]
    local halfW = Config.CORRIDOR_WIDTH * 0.5
    Props.Attach(g, "puppetSeg", "standard")
    local dollSpots = {
        { x = -halfW + 0.40, y = 1.32, z = -3.2, yaw =  90.0 },
        { x = -halfW + 0.40, y = 2.72, z =  2.4, yaw =  90.0 },
        { x =  halfW - 0.40, y = 2.72, z = -2.6, yaw = -90.0 },
        { x =  halfW - 0.40, y = 1.32, z =  2.8, yaw = -90.0 },
    }
    for dIdx, sp in ipairs(dollSpots) do
        local doll = g:CreateChild("Doll_" .. idx .. "_" .. dIdx)
        doll.position = Vector3(sp.x, sp.y, sp.z)
        doll.rotation = Quaternion(0, sp.yaw, 0)
        doll.scale = Vector3(1.18, 1.18, 1.18)
        Props.Attach(doll, "doll", "standard")
        local headBone = doll:GetChild("head", true)
        if headBone ~= nil then
            seg.dollHeads[#seg.dollHeads + 1] = headBone
            seg.dollBodyYaws[#seg.dollBodyYaws + 1] = sp.yaw
        end
    end
end

---@param seg CorridorSegment
---@param biomeId integer
local function ApplySegmentBiome(seg, biomeId)
    seg.biomeId = biomeId
    for bId = 1, Config.BIOME_COUNT do
        seg.biomeGroups[bId]:SetDeepEnabled(bId == biomeId)
    end
end

---@param scene Scene
---@param isMobile boolean
function WorldBuilder.Init(scene, isMobile)
    scene_ = scene
    isMobile_ = isMobile
    segments_ = {}
    corridorLights_ = {}

    local planeModel = cache:GetResource("Model", "Models/Plane.mdl")
    dustRes_ = cache:GetResource("CascadeParticleSystem", "Effects/DustMotes.effect")

    local zoneNode = scene_:CreateChild("HorrorZone")
    zone_ = zoneNode:CreateComponent("Zone")
    zone_.boundingBox = BoundingBox(Vector3(-250, -100, -300), Vector3(250, 100, 100000))
    zone_.ambientSource = AMBIENT_COLOR
    zone_.ambientColor = Config.BIOMES[1].ambientColor
    zone_.fogColor = Config.BIOMES[1].fogColor
    zone_.depthFogEnable = true
    zone_.depthFogStart = Config.BIOMES[1].fogStart
    zone_.depthFogEnd = Config.BIOMES[1].fogEnd
    zone_.depthFogDensity = 1.12
    zone_.heightFogEnable = not isMobile_
    if not isMobile_ then
        zone_.heightFogHeight = 1.55
        zone_.heightFogDensity = 0.48
        zone_.heightFogFalloff = 0.52
    end
    zone_.tonemapMode = TONEMAP_MODE_AGX
    zone_.tonemapAgXLook = TONEMAP_AGX_LOOK_PUNCHY
    zone_.colorSaturation = Vector4(0.84, 0.84, 0.88, 1.0)
    zone_.colorGainShadows = Vector4(0.86, 0.94, 1.08, 1.0)

    if isMobile_ then
        zone_.bloomMode = BLOOM_MODE_LEGACY
        zone_.bloomThreshold = 0.95
        zone_.bloomWeight = 0.34
    else
        zone_.bloomMode = BLOOM_MODE_MULTISCALE
        zone_.bloomMultiScaleThreshold = 1.06
        zone_.bloomMultiScaleIntensity = 0.45
        zone_.bloomMultiScaleSizeScale = 3.5
    end
    zone_.priority = 10

    local lightNode = scene_:CreateChild("HorrorDirLight")
    lightNode.direction = Vector3(0.20, -0.88, 0.42)
    dirLight_ = lightNode:CreateComponent("Light")
    dirLight_.lightType = LIGHT_DIRECTIONAL
    dirLight_.color = Config.BIOMES[1].dirLightColor
    dirLight_.brightness = Config.BIOMES[1].dirBrightness
    dirLight_.castShadows = false

    corridorRoot_ = scene_:CreateChild("CorridorRoot")

    for i = 1, Config.SEGMENT_COUNT do
        local root = corridorRoot_:CreateChild("Segment_" .. i)
        ---@type Node[]
        local groups = {}
        groups[Config.BIOME_SLAUGHTER] = root:CreateChild("Slaughter")
        groups[Config.BIOME_PUPPET]    = root:CreateChild("Puppet")
        groups[Config.BIOME_MIRROR]    = root:CreateChild("Mirror")
        groups[Config.BIOME_MORGUE]    = root:CreateChild("Morgue")
        groups[Config.BIOME_CHAPEL]    = root:CreateChild("Chapel")
        groups[Config.BIOME_LAB]       = root:CreateChild("BioLab")

        ---@type CorridorSegment
        local seg = {
            root = root,
            z = 0.0,
            biomeId = Config.BIOME_SLAUGHTER,
            biomeGroups = groups,
            hooks = {},
            dollHeads = {},
            dollBodyYaws = {},
            phase = i * 1.37,
        }
        PopulateSlaughter(seg)
        PopulatePuppet(seg, i)
        Props.Attach(groups[Config.BIOME_MIRROR], "mirrorSeg", "standard")
        Props.Attach(groups[Config.BIOME_MORGUE], "morgueSeg", "standard")
        Props.Attach(groups[Config.BIOME_CHAPEL], "chapelSeg", "standard")
        Props.Attach(groups[Config.BIOME_LAB],    "labSeg",    "standard")
        segments_[i] = seg
    end

    for i = 1, 3 do
        local ln = corridorRoot_:CreateChild("PooledLamp_" .. i)
        local l = ln:CreateComponent("Light")
        l.lightType = LIGHT_POINT
        l.range = 17.5
        l.brightness = 2.5
        l.castShadows = false
        corridorLights_[i] = { node = ln, light = l, phase = i * 2.13 }
    end

    riftNode_ = corridorRoot_:CreateChild("SpatialRiftPortal")
    Props.Attach(riftNode_, "riftArch", "standard")

    riftVortex_ = riftNode_:CreateChild("RiftVortexPlane")
    riftVortex_.position = Vector3(0, 2.55, 0)
    riftVortex_.rotation = Quaternion(-90, Vector3.RIGHT)
    riftVortex_.scale = Vector3(8.1, 1.0, 4.9)
    local vm = riftVortex_:CreateComponent("StaticModel")
    vm.model = planeModel
    vm.material = Materials.Get("riftPortal")
    vm.castShadows = false

    local riftLightNode = riftNode_:CreateChild("RiftLight")
    riftLightNode.position = Vector3(0, 2.6, -2.0)
    riftLight_ = riftLightNode:CreateComponent("Light")
    riftLight_.lightType = LIGHT_POINT
    riftLight_.range = 20.0
    riftLight_.brightness = 4.4
    riftLight_.color = Color(0.86, 0.20, 0.42)
    riftLight_.castShadows = false
    riftNode_:SetDeepEnabled(false)

    -- Mirror Corridor reflections
    mirrorReflectRoot_ = corridorRoot_:CreateChild("MirrorReflections")
    mirrorPlayerNode_ = mirrorReflectRoot_:CreateChild("MirrorPlayer")
    mirrorPlayerNode_.scale = Vector3(1.0, -1.0, 1.0)
    mirrorMaleNode_ = mirrorPlayerNode_:CreateChild("MirrorMale")
    Props.Attach(mirrorMaleNode_, "survivor_male", "mirror")
    mirrorFemaleNode_ = mirrorPlayerNode_:CreateChild("MirrorFemale")
    Props.Attach(mirrorFemaleNode_, "survivor_female", "mirror")
    mirrorFemaleNode_:SetDeepEnabled(false)
    WorldBuilder.SetCharacter("male")

    mirrorGhostNode_ = mirrorReflectRoot_:CreateChild("MirrorGhost")
    mirrorGhostNode_.scale = Vector3(1.18, -1.18, 1.18)
    Props.Attach(mirrorGhostNode_, "mirrorGhost", "standard")

    local faceMat = Materials.Get("mirrorGhostFace")
    if faceMat ~= nil then
        local face = mirrorGhostNode_:CreateChild("MirrorGhostFace")
        face.position = Vector3(0, 1.72, -0.26)
        face.rotation = Quaternion(90, Vector3.RIGHT)
        face.scale = Vector3(0.68, 1.0, 0.68)
        local fm = face:CreateComponent("StaticModel")
        fm.model = planeModel
        fm.material = faceMat
        fm.castShadows = false
    end
    mirrorReflectRoot_:SetDeepEnabled(false)

    WorldBuilder.Reset()
end

local function DestroyDustEmitter()
    if dustInst_ ~= nil then
        pcall(function() dustInst_:Deactivate() end)
        dustInst_ = nil
    end
    if dustNode_ ~= nil then
        dustNode_:Remove()
        dustNode_ = nil
    end
end

local function EnsureDustEmitter()
    if not cinematicMode_ or perfTier_ <= 0 or dustRes_ == nil or dustInst_ ~= nil then return end
    dustInst_ = CascadeParticle.SpawnEmitterAttached(
        dustRes_, corridorRoot_, Vector3(0, 1.1, 4.5), Quaternion.IDENTITY, Vector3.ONE, false
    )
    if dustInst_ ~= nil then
        dustNode_ = dustInst_:GetNode()
    end
end

---@param charId string
function WorldBuilder.SetCharacter(charId)
    currentCharId_ = (charId == "female") and "female" or "male"
    if mirrorMaleNode_ == nil or mirrorFemaleNode_ == nil then return end
    local isFemale = (currentCharId_ == "female")
    mirrorMaleNode_:SetDeepEnabled(not isFemale)
    mirrorFemaleNode_:SetDeepEnabled(isFemale)
    local activeMir = isFemale and mirrorFemaleNode_ or mirrorMaleNode_
    mirrorLegL_ = activeMir:GetChild("legL", true)
    mirrorLegR_ = activeMir:GetChild("legR", true)
end

---@param tier integer
function WorldBuilder.SetPerfTier(tier)
    perfTier_ = tier
    if tier <= 0 then DestroyDustEmitter() end
end

---@param mode string "power" | "cinematic"
function WorldBuilder.SetGraphicsMode(mode)
    cinematicMode_ = (mode ~= "power")
    if zone_ ~= nil then
        zone_.heightFogEnable = cinematicMode_ and (not isMobile_)
    end
    if not cinematicMode_ then
        DestroyDustEmitter()
    elseif not titleMode_ then
        EnsureDustEmitter()
    end
end

---@param active boolean
function WorldBuilder.SetBlackout(active)
    blackoutActive_ = active
end

---@return number
function WorldBuilder.GetActiveFogEnd()
    return curFogEnd_
end

---@param isTitle boolean
function WorldBuilder.SetTitleMode(isTitle)
    titleMode_ = isTitle
    if corridorRoot_ ~= nil then
        corridorRoot_:SetDeepEnabled(not isTitle)
    end
    if isTitle then
        blackoutActive_ = false
        DestroyDustEmitter()
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, -80.0
        zone_.node.position = scratchPos_
        zone_.fogColor = Color(0.014, 0.022, 0.036, 1.0)
        zone_.ambientColor = Color(0.042, 0.052, 0.072, 1.0)
        zone_.depthFogStart = 4.2
        zone_.depthFogEnd = 16.5
        dirLight_.brightness = 0.14
    else
        EnsureDustEmitter()
        local bCfg = Config.BIOMES[currentBiome_]
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, 0.0
        zone_.node.position = scratchPos_
        zone_.fogColor = bCfg.fogColor
        zone_.ambientColor = bCfg.ambientColor
        zone_.depthFogStart = bCfg.fogStart * diffFogStartScale_
        zone_.depthFogEnd = bCfg.fogEnd * diffFogEndScale_
        dirLight_.color = bCfg.dirLightColor
        dirLight_.brightness = bCfg.dirBrightness
    end
end

---@param diffCfg DifficultyConfig
function WorldBuilder.ApplyDifficulty(diffCfg)
    diffFogStartScale_ = diffCfg.fogStartScale
    diffFogEndScale_   = diffCfg.fogEndScale
    if not titleMode_ then
        local bCfg = Config.BIOMES[currentBiome_]
        curFogStart_ = bCfg.fogStart * diffFogStartScale_
        curFogEnd_   = bCfg.fogEnd * diffFogEndScale_
        zone_.depthFogStart = curFogStart_
        zone_.depthFogEnd   = curFogEnd_
    end
end

function WorldBuilder.Reset()
    currentBiome_ = Config.BIOME_SLAUGHTER
    nextBiome_ = Config.BIOME_PUPPET
    nextPortalZ_ = Config.FIRST_PORTAL_DIST
    portalActive_ = false
    blackoutActive_ = false
    envTime_ = 0.0

    local bCfg = Config.BIOMES[currentBiome_]
    curFogCol_.r, curFogCol_.g, curFogCol_.b = bCfg.fogColor.r, bCfg.fogColor.g, bCfg.fogColor.b
    curAmbCol_.r, curAmbCol_.g, curAmbCol_.b = bCfg.ambientColor.r, bCfg.ambientColor.g, bCfg.ambientColor.b
    curDirCol_.r, curDirCol_.g, curDirCol_.b = bCfg.dirLightColor.r, bCfg.dirLightColor.g, bCfg.dirLightColor.b
    curFogStart_ = bCfg.fogStart * diffFogStartScale_
    curFogEnd_   = bCfg.fogEnd * diffFogEndScale_

    if not titleMode_ then
        zone_.fogColor = curFogCol_
        zone_.ambientColor = curAmbCol_
        zone_.depthFogStart = curFogStart_
        zone_.depthFogEnd = curFogEnd_
        dirLight_.color = curDirCol_
        dirLight_.brightness = bCfg.dirBrightness
    end

    local startZ = -Config.SEGMENT_LENGTH
    for i = 1, #segments_ do
        local seg = segments_[i]
        local z = startZ + (i - 1) * Config.SEGMENT_LENGTH
        seg.z = z
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, z
        seg.root.position = scratchPos_
        ApplySegmentBiome(seg, currentBiome_)
        furthestZ_ = z
    end

    for i = 1, #corridorLights_ do
        local cl = corridorLights_[i]
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, Config.CORRIDOR_HEIGHT - 0.85, (i - 1) * 18.0 + 6.0
        cl.node.position = scratchPos_
        cl.light.color = (i == 2) and bCfg.lampAltColor or bCfg.lampColor
    end

    riftNode_:SetDeepEnabled(false)
    mirrorReflectRoot_:SetDeepEnabled(false)
end

--- Force immediate biome switch (useful for testing or scripting)
---@param biomeId integer
function WorldBuilder.ForceBiome(biomeId)
    if biomeId < 1 or biomeId > Config.BIOME_COUNT then return end
    currentBiome_ = biomeId
    nextBiome_ = (currentBiome_ % Config.BIOME_COUNT) + 1
    local bCfg = Config.BIOMES[currentBiome_]
    for i = 1, #segments_ do
        ApplySegmentBiome(segments_[i], currentBiome_)
    end
    for i = 1, #corridorLights_ do
        corridorLights_[i].light.color = (i == 2) and bCfg.lampAltColor or bCfg.lampColor
    end
end

---@return integer
function WorldBuilder.GetCurrentBiome()
    return currentBiome_
end

---@return number
function WorldBuilder.GetNextPortalZ()
    return nextPortalZ_
end

---@param dt number
---@param playerPos Vector3
---@param isSliding boolean
---@param runCycle number
---@param sanRatio number
---@param strobeFlash number
---@return boolean crossedPortal, integer newBiomeId
function WorldBuilder.Update(dt, playerPos, isSliding, runCycle, sanRatio, strobeFlash)
    if titleMode_ then return false, currentBiome_ end

    envTime_ = envTime_ + dt
    local crossedPortal = false
    local px, py, pz = playerPos.x, playerPos.y, playerPos.z

    -- 1. Activate Spatial Rift Portal & pre-switch segments past portal
    if not portalActive_ and (nextPortalZ_ - pz) < 88.0 then
        portalActive_ = true
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, nextPortalZ_
        riftNode_.position = scratchPos_
        riftNode_:SetDeepEnabled(true)
        local targetCfg = Config.BIOMES[nextBiome_]
        Materials.SetPortalColors(targetCfg.portalCore, targetCfg.portalEdge)
        riftLight_.color = targetCfg.lampColor
        for i = 1, #segments_ do
            if segments_[i].z >= nextPortalZ_ - 2.0 and segments_[i].biomeId ~= nextBiome_ then
                ApplySegmentBiome(segments_[i], nextBiome_)
            end
        end
    end

    -- 2. Crossing Spatial Rift Portal -> Cycle through ALL 6 Horror Biomes!
    if portalActive_ and pz >= nextPortalZ_ then
        crossedPortal = true
        currentBiome_ = nextBiome_
        nextBiome_ = (currentBiome_ % Config.BIOME_COUNT) + 1
        nextPortalZ_ = nextPortalZ_ + Config.PORTAL_INTERVAL
        portalActive_ = false
        riftNode_:SetDeepEnabled(false)
        local newCfg = Config.BIOMES[currentBiome_]
        for i = 1, #segments_ do
            if segments_[i].biomeId ~= currentBiome_ then
                ApplySegmentBiome(segments_[i], currentBiome_)
            end
        end
        for i = 1, #corridorLights_ do
            corridorLights_[i].light.color = (i == 2) and newCfg.lampAltColor or newCfg.lampColor
        end
    end

    -- 3. Recycle segments + Fog-Horizon Frustum Hibernation
    local recycleThreshold = pz - Config.SEGMENT_LENGTH * 1.45
    local cullFarZ = pz + curFogEnd_ + 16.0
    local cullNearZ = pz - 16.0
    for i = 1, #segments_ do
        local seg = segments_[i]
        if seg.z < recycleThreshold then
            furthestZ_ = furthestZ_ + Config.SEGMENT_LENGTH
            seg.z = furthestZ_
            scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, seg.z
            seg.root.position = scratchPos_
            local segBiome = (seg.z >= nextPortalZ_ - 2.0) and nextBiome_ or currentBiome_
            ApplySegmentBiome(seg, segBiome)
        end

        local inView = (seg.z >= cullNearZ and seg.z <= cullFarZ)
        if seg.root:IsEnabled() ~= inView then
            seg.root:SetDeepEnabled(inView)
            if inView then ApplySegmentBiome(seg, seg.biomeId) end
        end

        if inView and perfTier_ >= 1 then
            if seg.biomeId == Config.BIOME_SLAUGHTER then
                local dz = seg.z - pz
                if dz > -6.0 and dz < 34.0 then
                    local hooks = seg.hooks
                    for hIdx = 1, #hooks do
                        scratchQ_:FromAngleAxis(math.sin(envTime_ * 2.1 + seg.phase + hIdx * 1.7) * 8.5, Vector3.FORWARD)
                        hooks[hIdx].rotation = scratchQ_
                    end
                end
            elseif seg.biomeId == Config.BIOME_PUPPET then
                local dz = seg.z - pz
                if dz > -5.0 and dz < 28.0 then
                    local heads = seg.dollHeads
                    local yaws = seg.dollBodyYaws
                    for dIdx = 1, #heads do
                        local headBone = heads[dIdx]
                        local hw = headBone.worldPosition
                        local dx = px - hw.x
                        local dy = (py + 1.2) - hw.y
                        local ddz = pz - hw.z
                        local relYaw = math.deg(math.atan(dx, ddz)) - yaws[dIdx]
                        if relYaw > 180.0 then relYaw = relYaw - 360.0 elseif relYaw < -180.0 then relYaw = relYaw + 360.0 end
                        if relYaw > 72.0 then relYaw = 72.0 elseif relYaw < -72.0 then relYaw = -72.0 end
                        local horiz = math.sqrt(dx * dx + ddz * ddz) + 0.001
                        local pitch = -math.deg(math.atan(dy, horiz))
                        if pitch > 28.0 then pitch = 28.0 elseif pitch < -28.0 then pitch = -28.0 end
                        scratchQ_:FromEulerAngles(pitch, relYaw, 0.0)
                        headBone.rotation = scratchQ_
                    end
                end
            end
        end
    end

    -- 4. Bad-contact flickering ceiling lamps + Bio-Lab alarm pulse + Blackout total kill!
    local baseLightZ = math.floor(pz / 18.0) * 18.0
    local isLab = (currentBiome_ == Config.BIOME_LAB)
    for i = 1, #corridorLights_ do
        local cl = corridorLights_[i]
        local lz = baseLightZ + (i - 1) * 18.0 + 6.0
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, Config.CORRIDOR_HEIGHT - 0.85, lz
        cl.node.position = scratchPos_

        if blackoutActive_ then
            -- Total blackout! Only tiny electrical sputter every couple seconds!
            local spark = (math.sin(envTime_ * 39.0 + cl.phase) > 0.96) and 0.85 or 0.0
            cl.light.brightness = spark + strobeFlash * 2.6
        else
            local flick = 1.0
            local wave = math.sin(envTime_ * 8.6 + cl.phase) * math.sin(envTime_ * 23.4 + cl.phase * 2.0)
            if wave > 0.78 then
                flick = 0.14 -- Bad-contact electrical dropout!
            elseif wave > 0.62 then
                flick = 1.38 -- Short-circuit voltage surge!
            elseif wave > 0.48 then
                flick = 0.60
            end
            if isLab and i == 2 then
                -- Bio-Lab pulsing red breach siren!
                flick = 0.35 + 1.25 * (0.5 + 0.5 * math.sin(envTime_ * 8.5))
            end
            cl.light.brightness = (2.35 + strobeFlash * 2.4) * flick
        end
    end

    if portalActive_ then
        riftLight_.brightness = 4.2 + math.sin(envTime_ * 6.5) * 1.4
    end

    -- Flashlight beam-edge floating dust motes follow survivor beam!
    if dustNode_ ~= nil then
        scratchPos_.x, scratchPos_.y, scratchPos_.z = px * 0.75, py + 1.25, pz + 4.8
        dustNode_.position = scratchPos_
    end

    -- 5. Mirror Corridor inverted 3D reflections
    local inMirror = (currentBiome_ == Config.BIOME_MIRROR)
    if mirrorReflectRoot_:IsEnabled() ~= inMirror then
        mirrorReflectRoot_:SetDeepEnabled(inMirror)
        if inMirror then WorldBuilder.SetCharacter(currentCharId_) end
    end
    if inMirror then
        scratchPos_.x, scratchPos_.y, scratchPos_.z = px, -py - 0.06, pz
        mirrorPlayerNode_.position = scratchPos_
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 1.0, isSliding and -0.48 or -1.0, 1.0
        mirrorPlayerNode_.scale = scratchPos_
        if mirrorLegL_ and mirrorLegR_ then
            local swing = math.sin(runCycle) * 38.0
            scratchQ_:FromAngleAxis(swing, Vector3.RIGHT); mirrorLegL_.rotation = scratchQ_
            scratchQ_:FromAngleAxis(-swing, Vector3.RIGHT); mirrorLegR_.rotation = scratchQ_
        end
        local creep = 0.85 + (1.0 - sanRatio) * 0.35
        scratchPos_.x = px + math.sin(envTime_ * 3.4) * 0.20
        scratchPos_.y = -0.06 + math.sin(envTime_ * 4.8) * 0.06
        scratchPos_.z = pz - (1.15 - creep * 0.35)
        mirrorGhostNode_.position = scratchPos_
        scratchQ_:FromEulerAngles(math.sin(envTime_ * 2.6) * 8.0, 0.0, math.cos(envTime_ * 3.2) * 6.0)
        mirrorGhostNode_.rotation = scratchQ_
    end

    -- 6. Zero-allocation fog & lighting smoothing (deepened during Blackout!)
    local bCfg = Config.BIOMES[currentBiome_]
    local lerpRate = math.min(1.0, dt * (blackoutActive_ and 6.0 or 2.8))
    local tgtFog = blackoutActive_ and BLACKOUT_FOG or bCfg.fogColor
    local tgtAmb = blackoutActive_ and BLACKOUT_AMB or bCfg.ambientColor
    LerpColorInto(curFogCol_, curFogCol_, tgtFog, lerpRate)
    LerpColorInto(curAmbCol_, curAmbCol_, tgtAmb, lerpRate)
    LerpColorInto(curDirCol_, curDirCol_, bCfg.dirLightColor, lerpRate)

    local targetFogS = bCfg.fogStart * diffFogStartScale_ * (blackoutActive_ and 0.55 or 1.0)
    local targetFogE = bCfg.fogEnd   * diffFogEndScale_   * (blackoutActive_ and 0.62 or 1.0)
    curFogStart_ = curFogStart_ + (targetFogS - curFogStart_) * lerpRate
    curFogEnd_   = curFogEnd_   + (targetFogE - curFogEnd_)   * lerpRate

    LerpColorInto(outFogCol_, curFogCol_, FLASH_COL, strobeFlash * 0.65)
    LerpColorInto(outAmbCol_, curAmbCol_, FLASH_AMB, strobeFlash * 0.78)
    LerpColorInto(outDirCol_, curDirCol_, FLASH_COL, strobeFlash * 0.85)

    zone_.fogColor = outFogCol_
    zone_.ambientColor = outAmbCol_
    zone_.depthFogStart = curFogStart_ + strobeFlash * 14.0
    zone_.depthFogEnd = curFogEnd_ + strobeFlash * 24.0
    dirLight_.color = outDirCol_
    dirLight_.brightness = (blackoutActive_ and 0.05 or bCfg.dirBrightness) + strobeFlash * 3.0

    scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 0.0, pz
    zone_.node.position = scratchPos_

    return crossedPortal, currentBiome_
end

return WorldBuilder
