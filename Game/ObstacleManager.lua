-- ============================================================================
-- Game/ObstacleManager.lua - Zero-GC Object Pool + 3-Lane Spatial Collision +
-- Portal Safe-Zone Clearing (Bug #4 Fix) + Lore Tape Pickups + Blood Hand Lock!
-- ============================================================================

local Config = require("Game.Config")
local Props = require("Game.Props")

local ObstacleManager = {}

---@class ObstacleEntry
---@field node Node
---@field kind string "guillotine" | "noose" | "pit" | "zombie" | "barricade"
---@field lane integer
---@field z number
---@field isFake boolean
---@field active boolean
---@field cleared boolean
---@field nearMissed boolean
---@field phase number
---@field armL Node|nil
---@field armR Node|nil
---@field head Node|nil

---@class PickupEntry
---@field node Node
---@field kind string "pill" | "talisman" | "battery" | "tape"
---@field lane integer
---@field x number
---@field y number
---@field z number
---@field active boolean
---@field phase number

---@class ObstacleStepResult
---@field hitKind string|nil
---@field stumbled boolean
---@field fakeBroken boolean
---@field nearMiss boolean
---@field pickupKind string|nil

---@type Scene
local scene_
---@type Node
local poolRoot_
---@type ObstacleEntry[]
local obstaclePool_ = {}
---@type PickupEntry[]
local pickupPool_ = {}
---@type Node[]
local bloodHandLocks_ = {}
local lockedLane_ = 0 -- 0 = none, 1..3 = sealed lane during Blood Hand Event!

---@type CascadeParticleSystem|nil
local strobeEffect_ = nil
---@type CascadeParticleSystem|nil
local bloodEffect_ = nil
---@type CascadeParticleSystemInstance[]
local activeBursts_ = {}

local nextWaveZ_ = 36.0
local waveCount_ = 0
local animTime_ = 0.0

-- Persistent scratch objects & Spatial Lane Buckets (ZERO GC!)
local scratchPos_ = Vector3(0, 0, 0)
local scratchQ_   = Quaternion()
local diffFakeMult_    = 1.0
local diffSpacingMult_ = 1.0
local perfTier_ = 2
local maxBursts_ = 8

---@type ObstacleEntry[][]
local laneBuckets_ = { {}, {}, {} }
local laneCounts_  = { 0, 0, 0 }
---@type ObstacleStepResult
local stepResult_ = {
    hitKind = nil,
    stumbled = false,
    fakeBroken = false,
    nearMiss = false,
    pickupKind = nil,
}
local LANE_SLOTS = { 1, 2, 3 }
local HIGH_POOL = { "guillotine", "noose" }
local LOW_POOL  = { "pit", "zombie" }
local ALL_POOL  = { "guillotine", "noose", "pit", "zombie", "barricade" }

local PROP_MAP = {
    guillotine = "guillotineHigh",
    noose      = "noose",
    pit        = "bloodPit",
    zombie     = "zombie",
    barricade  = "barricade",
}

---@param kind string
---@param count integer
---@param isFake boolean
local function PrewarmObstacles(kind, count, isFake)
    local mode = isFake and "hallucination" or "standard"
    local propName = PROP_MAP[kind] or "barricade"
    for i = 1, count do
        local node = poolRoot_:CreateChild((isFake and "Fake_" or "Obs_") .. kind .. "_" .. i)
        Props.Attach(node, propName, mode)
        node:SetDeepEnabled(false)
        ---@type ObstacleEntry
        local entry = {
            node = node,
            kind = kind,
            lane = 2,
            z = -500.0,
            isFake = isFake,
            active = false,
            cleared = true,
            nearMissed = false,
            phase = 0.0,
            armL = (kind == "zombie") and node:GetChild("armL", true) or nil,
            armR = (kind == "zombie") and node:GetChild("armR", true) or nil,
            head = (kind == "zombie") and node:GetChild("head", true) or nil,
        }
        obstaclePool_[#obstaclePool_ + 1] = entry
    end
end

---@param kind string
---@param count integer
local function PrewarmPickups(kind, count)
    for i = 1, count do
        local node = poolRoot_:CreateChild("Pickup_" .. kind .. "_" .. i)
        Props.Attach(node, kind, "standard")
        node:SetDeepEnabled(false)
        ---@type PickupEntry
        local entry = {
            node = node,
            kind = kind,
            lane = 2,
            x = 0.0,
            y = 1.15,
            z = -500.0,
            active = false,
            phase = 0.0,
        }
        pickupPool_[#pickupPool_ + 1] = entry
    end
end

---@param scene Scene
function ObstacleManager.Init(scene)
    scene_ = scene
    obstaclePool_ = {}
    pickupPool_ = {}
    bloodHandLocks_ = {}

    poolRoot_ = scene_:CreateChild("ObstaclePoolRoot")
    strobeEffect_ = cache:GetResource("CascadeParticleSystem", "Effects/StrobeBlast.effect")
    bloodEffect_  = cache:GetResource("CascadeParticleSystem", "Effects/BloodBurst.effect")

    PrewarmObstacles("guillotine", 8, false)
    PrewarmObstacles("noose",      8, false)
    PrewarmObstacles("pit",        8, false)
    PrewarmObstacles("zombie",     8, false)
    PrewarmObstacles("barricade",  8, false)

    PrewarmObstacles("guillotine", 2, true)
    PrewarmObstacles("noose",      2, true)
    PrewarmObstacles("pit",        2, true)
    PrewarmObstacles("zombie",     2, true)
    PrewarmObstacles("barricade",  2, true)

    PrewarmPickups("pill",     6)
    PrewarmPickups("talisman", 4)
    PrewarmPickups("battery",  6)
    PrewarmPickups("tape",     3) -- Collectible Horror Archive Tapes!

    -- Pre-build 4 giant Blood Hand Wall Lockdown barriers (zero runtime spawning!)
    for i = 1, 4 do
        local bh = poolRoot_:CreateChild("BloodHandLock_" .. i)
        Props.Attach(bh, "bloodHandLock", "standard")
        bh:SetDeepEnabled(false)
        bloodHandLocks_[i] = bh
    end
end

---@param active boolean
function ObstacleManager.SetActive(active)
    if poolRoot_ ~= nil then
        poolRoot_:SetDeepEnabled(active)
    end
end

---@param tier integer
function ObstacleManager.SetPerfTier(tier)
    perfTier_ = tier
    maxBursts_ = (tier == 0) and 2 or ((tier == 1) and 4 or 8)
end

---@param lane integer 0 to unlock, 1..3 to seal a lane with Blood Hands!
function ObstacleManager.SetLockedLane(lane)
    lockedLane_ = lane
    if lane <= 0 then
        for i = 1, #bloodHandLocks_ do
            bloodHandLocks_[i]:SetDeepEnabled(false)
        end
    end
end

---@param effectRes CascadeParticleSystem|nil
---@param pos Vector3
---@param scale Vector3
local function SpawnTrackedBurst(effectRes, pos, scale)
    if effectRes == nil or maxBursts_ <= 0 then return end
    local inst = CascadeParticle.SpawnEmitterAtLocation(
        scene_, effectRes, pos, Quaternion.IDENTITY, scale,
        true, CASCADE_POOL_AUTO_RELEASE
    )
    if inst ~= nil then
        if #activeBursts_ >= maxBursts_ then
            local oldest = activeBursts_[1]
            if oldest ~= nil then pcall(function() oldest:Deactivate() end) end
            table.remove(activeBursts_, 1)
        end
        activeBursts_[#activeBursts_ + 1] = inst
    end
end

function ObstacleManager.ClearAllParticles()
    for i = 1, #activeBursts_ do
        local inst = activeBursts_[i]
        if inst ~= nil then pcall(function() inst:Deactivate() end) end
    end
    activeBursts_ = {}
end

---@param diffCfg DifficultyConfig
function ObstacleManager.ApplyDifficulty(diffCfg)
    diffFakeMult_    = diffCfg.fakeObstacleMult
    diffSpacingMult_ = diffCfg.spacingMult
end

function ObstacleManager.Reset()
    ObstacleManager.ClearAllParticles()
    ObstacleManager.SetLockedLane(0)
    for i = 1, #obstaclePool_ do
        local o = obstaclePool_[i]
        o.active = false
        o.cleared = true
        o.nearMissed = false
        o.node:SetDeepEnabled(false)
    end
    for i = 1, #pickupPool_ do
        local p = pickupPool_[i]
        p.active = false
        p.node:SetDeepEnabled(false)
    end
    nextWaveZ_ = 36.0
    waveCount_ = 0
    animTime_ = 0.0
end

--- Bug #4 Fix: Immediately clear ALL obstacles within `clearDist` (>=15m) ahead of player!
---@param playerZ number
---@param clearDist number
function ObstacleManager.ClearPortalSafeZone(playerZ, clearDist)
    local endZ = playerZ + math.max(15.0, clearDist or Config.PORTAL_SAFE_CLEAR_DIST)
    for i = 1, #obstaclePool_ do
        local o = obstaclePool_[i]
        if o.active and o.z >= (playerZ - 3.0) and o.z <= endZ then
            o.active = false
            o.cleared = true
            o.node:SetDeepEnabled(false)
        end
    end
    if nextWaveZ_ < endZ + 4.0 then
        nextWaveZ_ = endZ + 4.0
    end
end

---@param kind string
---@param lane integer
---@param z number
---@param isFake boolean
local function AcquireObstacle(kind, lane, z, isFake)
    for i = 1, #obstaclePool_ do
        local o = obstaclePool_[i]
        if not o.active and o.kind == kind and o.isFake == isFake then
            o.active = true
            o.cleared = false
            o.nearMissed = false
            o.lane = lane
            o.z = z
            o.phase = z * 0.37 + lane * 1.1
            scratchPos_.x = Config.LANES[lane] or 0.0
            scratchPos_.y = 0.0
            scratchPos_.z = z
            o.node.position = scratchPos_
            o.node.rotation = Quaternion.IDENTITY
            o.node:SetDeepEnabled(true)
            return
        end
    end
end

---@param kind string
---@param lane integer
---@param y number
---@param z number
local function AcquirePickup(kind, lane, y, z)
    for i = 1, #pickupPool_ do
        local p = pickupPool_[i]
        if not p.active and p.kind == kind then
            p.active = true
            p.lane = lane
            p.x = Config.LANES[lane] or 0.0
            p.y = y
            p.z = z
            p.phase = z * 0.41 + lane
            scratchPos_.x, scratchPos_.y, scratchPos_.z = p.x, y, z
            p.node.position = scratchPos_
            p.node:SetDeepEnabled(true)
            return
        end
    end
end

---@param z number
---@param san number
---@param battery number
---@param nextPortalZ number
---@param biomeId integer
local function SpawnWave(z, san, battery, nextPortalZ, biomeId)
    if math.abs(z - nextPortalZ) < 16.0 then return end
    waveCount_ = waveCount_ + 1

    local difficulty = math.min(1.0, waveCount_ / 30.0)
    LANE_SLOTS[1], LANE_SLOTS[2], LANE_SLOTS[3] = 1, 2, 3
    for i = 3, 2, -1 do
        local j = math.random(1, i)
        LANE_SLOTS[i], LANE_SLOTS[j] = LANE_SLOTS[j], LANE_SLOTS[i]
    end

    -- Ensure an unsealed lane stays open when Blood Hand Lockdown is active!
    local openLane = LANE_SLOTS[1]
    if lockedLane_ > 0 and openLane == lockedLane_ then
        openLane = LANE_SLOTS[2]
        LANE_SLOTS[1], LANE_SLOTS[2] = LANE_SLOTS[2], LANE_SLOTS[1]
    end

    local blockedCount = (math.random() < (0.45 + difficulty * 0.42)) and 2 or 1
    if lockedLane_ > 0 then blockedCount = 1 end

    for idx = 2, 1 + blockedCount do
        local lane = LANE_SLOTS[idx]
        if lane ~= lockedLane_ then
            local obsKind = ALL_POOL[math.random(1, #ALL_POOL)]
            if waveCount_ < 4 and obsKind == "barricade" then
                obsKind = LOW_POOL[math.random(1, #LOW_POOL)]
            end
            AcquireObstacle(obsKind, lane, z, false)
        end
    end

    local thirdHasObstacle = false
    if san < Config.SAN_FAKE_OBSTACLE_THRESHOLD then
        local fakeChance = math.min(0.85, (0.28 + (1.0 - san / Config.SAN_FAKE_OBSTACLE_THRESHOLD) * 0.42) * diffFakeMult_)
        if math.random() < fakeChance then
            AcquireObstacle(ALL_POOL[math.random(1, #ALL_POOL)], openLane, z, true)
            thirdHasObstacle = true
        end
    end

    if not thirdHasObstacle and lockedLane_ == 0 and waveCount_ > 6 and math.random() < (0.18 + difficulty * 0.22) then
        local passKind = (math.random() < 0.5)
            and LOW_POOL[math.random(1, #LOW_POOL)]
            or HIGH_POOL[math.random(1, #HIGH_POOL)]
        AcquireObstacle(passKind, openLane, z, false)
    end

    -- Pickups placed safely outside any locked lane (includes Lore Tape every ~7 waves!)
    local pickupLane = openLane
    local pickupZ = z + ((math.random() < 0.5) and 6.0 or -5.5)
    if math.abs(pickupZ - nextPortalZ) > 9.0 then
        if waveCount_ % 7 == 3 then
            AcquirePickup("tape", pickupLane, 1.25, pickupZ)
        else
            local roll = math.random()
            if san < 65.0 and roll < 0.52 then
                AcquirePickup((math.random() < 0.28) and "talisman" or "pill", pickupLane, 1.15, pickupZ)
            elseif battery < 100.0 and roll < 0.78 then
                AcquirePickup("battery", pickupLane, 1.15, pickupZ)
            elseif roll < 0.65 then
                local pKind = (math.random() < 0.25) and "talisman" or ((math.random() < 0.55) and "pill" or "battery")
                AcquirePickup(pKind, pickupLane, 1.15, pickupZ)
            end
        end
    end
end

---@param playerZ number
---@param extraRange? number
---@return integer clearedCount
function ObstacleManager.ClearAheadWithStrobe(playerZ, extraRange)
    local clearRange = Config.STROBE_CLEAR_RANGE + (extraRange or 0.0)
    local clearedCount = 0
    for i = 1, #obstaclePool_ do
        local o = obstaclePool_[i]
        if o.active and not o.cleared and o.z >= (playerZ - 2.0) and o.z <= (playerZ + clearRange) then
            o.cleared = true
            o.active = false
            o.node:SetDeepEnabled(false)
            clearedCount = clearedCount + 1
            if strobeEffect_ ~= nil then
                scratchPos_.x, scratchPos_.y, scratchPos_.z = Config.LANES[o.lane] or 0.0, 1.2, o.z
                SpawnTrackedBurst(strobeEffect_, scratchPos_, Vector3.ONE)
            end
        end
    end
    if strobeEffect_ ~= nil then
        scratchPos_.x, scratchPos_.y, scratchPos_.z = 0.0, 1.3, playerZ + 4.0
        SpawnTrackedBurst(strobeEffect_, scratchPos_, Vector3(1.5, 1.5, 1.5))
    end
    return clearedCount
end

---@param pos Vector3
function ObstacleManager.SpawnBloodBurst(pos)
    SpawnTrackedBurst(bloodEffect_, pos, Vector3.ONE)
end

---@param dt number
---@param playerPos Vector3
---@param playerHeight number
---@param isMidSwitch boolean
---@param isInvuln boolean
---@param speed number
---@param san number
---@param battery number
---@param nextPortalZ number
---@param biomeId integer
---@param activeFogEnd? number
---@return ObstacleStepResult
function ObstacleManager.Update(dt, playerPos, playerHeight, isMidSwitch, isInvuln, speed, san, battery, nextPortalZ, biomeId, activeFogEnd)
    animTime_ = animTime_ + dt

    stepResult_.hitKind = nil
    stepResult_.stumbled = false
    stepResult_.fakeBroken = false
    stepResult_.nearMiss = false
    stepResult_.pickupKind = nil
    laneCounts_[1], laneCounts_[2], laneCounts_[3] = 0, 0, 0

    local pX, pY, pZ = playerPos.x, playerPos.y, playerPos.z
    local pTop = pY + playerHeight
    local visFarZ = pZ + (activeFogEnd or 56.0) + 14.0
    local spawnHorizon = pZ + math.min(84.0, (activeFogEnd or 56.0) + 26.0)
    while nextWaveZ_ < spawnHorizon do
        SpawnWave(nextWaveZ_, san, battery, nextPortalZ, biomeId)
        local spacing = math.max(11.8, speed * 0.84 * diffSpacingMult_)
        nextWaveZ_ = nextWaveZ_ + spacing + math.random() * (3.2 * diffSpacingMult_)
    end

    -- 1. Blood Hand Lane Lockdown hazard update!
    if lockedLane_ > 0 then
        local lx = Config.LANES[lockedLane_] or 0.0
        local baseZ = math.floor(pZ / 9.0) * 9.0
        for i = 1, #bloodHandLocks_ do
            local bh = bloodHandLocks_[i]
            local hz = baseZ + (i - 1) * 9.0 + 4.5
            bh:SetDeepEnabled(hz <= visFarZ)
            scratchPos_.x = lx
            scratchPos_.y = math.sin(animTime_ * 9.0 + i * 1.4) * 0.08
            scratchPos_.z = hz
            bh.position = scratchPos_
            if not isInvuln and math.abs(pZ - hz) < 0.95 and math.abs(pX - lx) < 0.92 then
                stepResult_.hitKind = "bloodhand"
                scratchPos_.x, scratchPos_.y, scratchPos_.z = pX, pY + 0.9, pZ
                ObstacleManager.SpawnBloodBurst(scratchPos_)
            end
        end
    end

    -- 2. Frustum/Fog-Horizon Hibernation + Populate 3-Lane Spatial Collision Grid!
    for i = 1, #obstaclePool_ do
        local o = obstaclePool_[i]
        if o.active then
            if o.z < pZ - 12.0 then
                o.active = false
                o.cleared = true
                o.node:SetDeepEnabled(false)
            elseif not o.cleared then
                local visible = (o.z <= visFarZ)
                if o.node:IsEnabled() ~= visible then
                    o.node:SetDeepEnabled(visible)
                end

                local obsX = Config.LANES[o.lane] or 0.0
                if visible then
                    if o.kind == "zombie" then
                        o.z = o.z - dt * 2.2
                        scratchPos_.x, scratchPos_.y, scratchPos_.z = obsX, 0.0, o.z
                        o.node.position = scratchPos_
                        if perfTier_ >= 1 and (o.z - pZ) < 28.0 then
                            local crawl = math.sin(animTime_ * 7.5 + o.phase)
                            if o.armL and o.armR then
                                scratchQ_:FromAngleAxis( crawl * 35.0, Vector3.RIGHT); o.armL.rotation = scratchQ_
                                scratchQ_:FromAngleAxis(-crawl * 35.0, Vector3.RIGHT); o.armR.rotation = scratchQ_
                            end
                            if o.head then
                                scratchQ_:FromEulerAngles(0.0, crawl * 16.0, crawl * 10.0)
                                o.head.rotation = scratchQ_
                            end
                        end
                    elseif o.kind == "noose" and perfTier_ >= 1 and (o.z - pZ) < 28.0 then
                        scratchQ_:FromAngleAxis(math.sin(animTime_ * 2.8 + o.phase) * 7.0, Vector3.FORWARD)
                        o.node.rotation = scratchQ_
                    elseif o.kind == "guillotine" and perfTier_ >= 2 and (o.z - pZ) < 24.0 then
                        local vib = math.sin(animTime_ * 11.0 + o.phase) * 0.015
                        scratchPos_.x, scratchPos_.y, scratchPos_.z = obsX + vib, 0.0, o.z
                        o.node.position = scratchPos_
                    end
                end

                local dz = o.z - pZ
                if dz > -1.8 and dz < 1.8 then
                    local ln = o.lane
                    local cnt = laneCounts_[ln] + 1
                    laneCounts_[ln] = cnt
                    laneBuckets_[ln][cnt] = o
                end
            end
        end
    end

    -- 3. O(1) Spatial Lane-Bucket Narrowphase Collision
    if stepResult_.hitKind == nil then
        for ln = 1, 3 do
            local cnt = laneCounts_[ln]
            if cnt > 0 then
                local bucket = laneBuckets_[ln]
                local obsX = Config.LANES[ln] or 0.0
                local dx = math.abs(pX - obsX)
                if dx < 1.55 then
                    for k = 1, cnt do
                        local o = bucket[k]
                        if not o.cleared then
                            local dz = math.abs(pZ - o.z)
                            local zDepth = (o.kind == "pit") and 1.05 or 0.56
                            local xHalf = 0.68

                            if dz < zDepth and dx < xHalf then
                                local vertHit = false
                                if o.kind == "pit" then
                                    vertHit = (pY < 0.52)
                                elseif o.kind == "zombie" then
                                    vertHit = (pY < 0.72)
                                elseif o.kind == "guillotine" or o.kind == "noose" then
                                    vertHit = (pTop > 1.04)
                                else
                                    vertHit = (pY < 2.45)
                                end

                                if vertHit then
                                    if o.isFake then
                                        o.cleared = true
                                        o.active = false
                                        o.node:SetDeepEnabled(false)
                                        stepResult_.fakeBroken = true
                                    elseif not isInvuln then
                                        if isMidSwitch and dx > 0.44 and o.kind ~= "pit" then
                                            o.cleared = true
                                            o.active = false
                                            o.node:SetDeepEnabled(false)
                                            stepResult_.stumbled = true
                                        else
                                            o.cleared = true
                                            stepResult_.hitKind = o.kind
                                            scratchPos_.x, scratchPos_.y, scratchPos_.z = pX, pY + 0.9, pZ
                                            ObstacleManager.SpawnBloodBurst(scratchPos_)
                                        end
                                    end
                                elseif not o.nearMissed and not o.isFake then
                                    o.nearMissed = true
                                    stepResult_.nearMiss = true
                                end
                            elseif not o.nearMissed and not o.isFake and dz < 0.55 and dx >= xHalf then
                                o.nearMissed = true
                                stepResult_.nearMiss = true
                            end
                        end
                    end
                end
            end
        end
    end

    -- 4. Update pooled pickups (including glowing Lore Tapes!)
    for j = 1, #pickupPool_ do
        local p = pickupPool_[j]
        if p.active then
            if p.z < pZ - 10.0 then
                p.active = false
                p.node:SetDeepEnabled(false)
            else
                local visible = (p.z <= visFarZ)
                if p.node:IsEnabled() ~= visible then
                    p.node:SetDeepEnabled(visible)
                end
                if visible then
                    local bob = math.sin(animTime_ * 4.2 + p.phase) * 0.16
                    scratchPos_.x, scratchPos_.y, scratchPos_.z = p.x, p.y + bob, p.z
                    p.node.position = scratchPos_
                    scratchQ_:FromAngleAxis(115.0 * dt, Vector3.UP)
                    p.node:Rotate(scratchQ_)
                end

                local dz = math.abs(pZ - p.z)
                if dz < 1.15 then
                    local dx = math.abs(pX - p.x)
                    local dy = math.abs((pY + playerHeight * 0.5) - p.y)
                    if dx < 1.05 and dy < 1.35 then
                        p.active = false
                        p.node:SetDeepEnabled(false)
                        stepResult_.pickupKind = p.kind
                        if strobeEffect_ ~= nil then
                            scratchPos_.x, scratchPos_.y, scratchPos_.z = p.x, p.y, p.z
                            SpawnTrackedBurst(strobeEffect_, scratchPos_, Vector3(0.42, 0.42, 0.42))
                        end
                    end
                end
            end
        end
    end

    return stepResult_
end

return ObstacleManager
