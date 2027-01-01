-- ============================================================================
-- Game/Props.lua - Sculpted 3D Horror Assets & Batched Corridor Segments
-- Uses PropBuilder static mesh merging (minimal Draw Calls, GPU instancing!)
-- + rigid-skinned bones for expressive Survivor, Flesh Amalgam & Title Lurker
-- ============================================================================

local PropBuilder = require("urhox-libs/Geometry/PropBuilder")
local Config = require("Game.Config")
local Materials = require("Game.Materials")

local Props = {}

---@type table<string, PropBuilderProp>
local built_ = {}

---@param a Vector3
---@param b Vector3
---@param radius number
---@param segments? integer
---@return ProceduralGeometry
local function CylinderBetween(a, b, radius, segments)
    local dir = b - a
    local len = dir:Length()
    if len < 0.001 then len = 0.001 end
    local mid = (a + b) * 0.5
    return CylinderGeometry(radius, radius, len, segments or 8, 1, false)
        :ApplyQuaternion(Quaternion(Vector3.UP, dir))
        :Translate(mid.x, mid.y, mid.z)
end

-- Helper: world-meter UV scaled box for merged TextureBaker architecture
---@param w number
---@param h number
---@param d number
---@param x number
---@param y number
---@param z number
---@return ProceduralGeometry
local function MeterBox(w, h, d, x, y, z)
    return BoxGeometry(w, h, d):ScaleUVToMeters(1.0):Translate(x, y, z)
end

-- ============================================================================
-- 1. SURVIVOR (Rigged + Expressive Terrified Face + Darting Constricted Pupils!)
-- Bones: root, torso, head, pupilL, pupilR, armL, armR, legL, legR
-- ============================================================================
local function BuildSurvivorProp()
    local b = PropBuilder.new()
    b:Bone("root")
    b:Bone("torso",  "root",  Vector3(0.0, 0.92, 0.0))
    b:Bone("head",   "torso", Vector3(0.0, 0.56, 0.02))
    b:Bone("pupilL", "head",  Vector3(-0.056, 0.175, 0.156))
    b:Bone("pupilR", "head",  Vector3( 0.056, 0.175, 0.156))
    b:Bone("armL",   "torso", Vector3(-0.30, 0.42, 0.0))
    b:Bone("armR",   "torso", Vector3( 0.30, 0.42, 0.0))
    b:Bone("legL",   "root",  Vector3(-0.14, 0.88, 0.0))
    b:Bone("legR",   "root",  Vector3( 0.14, 0.88, 0.0))

    -- Desaturated cold survivalist palette
    local coatCol   = Color(0.18, 0.22, 0.28)
    local hoodCol   = Color(0.13, 0.16, 0.21)
    local packCol   = Color(0.24, 0.21, 0.18)
    local skinCol   = Color(0.84, 0.76, 0.70) -- Pale frightened complexion
    local shadowEye = Color(0.46, 0.40, 0.44) -- Tired/terrified under-eye shadows
    local hairCol   = Color(0.08, 0.08, 0.10)
    local jeansCol  = Color(0.12, 0.15, 0.20)
    local bootCol   = Color(0.09, 0.09, 0.10)
    local torchCol  = Color(0.22, 0.25, 0.30)
    local stripeCol = Color(0.68, 0.78, 0.88)

    -- Pelvis
    b:Add("matte", ChamferBoxGeometry(0.42, 0.20, 0.24, 0.03):Translate(0, 0.88, 0), { color = jeansCol, bone = "root" })

    -- Torso + tailored collar + jacket + rounded shoulders + backpack
    b:PushBone("torso")
    b:Add("matte", ChamferBoxGeometry(0.46, 0.54, 0.25, 0.055):Translate(0, 0.26, 0), { color = coatCol, bone = "torso" })
    b:Add("matte", CylinderGeometry(0.16, 0.20, 0.14, 12):Translate(0, 0.50, -0.01), { color = hoodCol, bone = "torso" })
    -- Smooth tailored jacket shoulder caps (natural silhouette)
    b:Add("matte", SphereGeometry(0.078, 10, 8):Translate(-0.23, 0.43, 0.0), { color = coatCol, bone = "torso" })
    b:Add("matte", SphereGeometry(0.078, 10, 8):Translate( 0.23, 0.43, 0.0), { color = coatCol, bone = "torso" })
    -- Subtle jacket lapels & dark zipper
    b:Add("metal", BoxGeometry(0.020, 0.44, 0.016):Translate(0, 0.24, 0.128), { color = Color(0.42, 0.46, 0.52), bone = "torso" })
    -- Reflective safety strip on jacket back (reads crisply while sprinting in dark fog!)
    b:Add("glowCyan", BoxGeometry(0.34, 0.040, 0.02):Translate(0, 0.34, -0.138), { color = stripeCol, bone = "torso", castShadows = false })
    -- Weathered backpack
    b:Add("matte", ChamferBoxGeometry(0.36, 0.42, 0.18, 0.035):Translate(0, 0.26, -0.19), { color = packCol, bone = "torso" })
    b:Add("metal", BoxGeometry(0.10, 0.05, 0.03):Translate(0, 0.34, -0.29), { color = Color(0.62, 0.60, 0.56), bone = "torso" })
    b:Pop()

    -- Expressive sculpted terrified head (front face faces +Z!)
    b:PushBone("head")
    b:Add("skin", CylinderGeometry(0.058, 0.072, 0.12, 12):Translate(0, 0.03, 0), { color = skinCol, bone = "head" })
    -- Natural oval head & chin contour
    b:Add("skin", SphereGeometry(0.145, 18, 14):Scale(0.92, 1.07, 1.00):Translate(0, 0.175, 0.0), { color = skinCol, bone = "head" })
    -- Subtle nose bridge
    b:Add("skin", ConeGeometry(0.022, 0.056, 8):ApplyQuaternion(Quaternion(74, Vector3.RIGHT)):Translate(0, 0.145, 0.144), { color = skinCol, bone = "head" })
    -- Dark frightened under-eye shadows
    b:Add("skin", SphereGeometry(0.040, 8, 6):Scale(1.16, 0.68, 0.42):Translate(-0.052, 0.167, 0.123), { color = shadowEye, bone = "head" })
    b:Add("skin", SphereGeometry(0.040, 8, 6):Scale(1.16, 0.68, 0.42):Translate( 0.052, 0.167, 0.123), { color = shadowEye, bone = "head" })
    -- Wide-open terrified white sclera eyes!
    b:Add("porcelain", SphereGeometry(0.032, 10, 8):Scale(1.10, 1.04, 0.62):Translate(-0.052, 0.175, 0.133), { color = Color(0.96, 0.97, 1.0), bone = "head" })
    b:Add("porcelain", SphereGeometry(0.032, 10, 8):Scale(1.10, 1.04, 0.62):Translate( 0.052, 0.175, 0.133), { color = Color(0.96, 0.97, 1.0), bone = "head" })
    -- Fearful/panicked eyebrows (INNER ends lifted up in sheer dread: / \ !)
    b:Add("matte", CapsuleGeometry(0.0065, 0.044, 4, 6):ApplyQuaternion(Quaternion(-74, Vector3.FORWARD)):Translate(-0.054, 0.220, 0.135), { color = hairCol, bone = "head" })
    b:Add("matte", CapsuleGeometry(0.0065, 0.044, 4, 6):ApplyQuaternion(Quaternion( 74, Vector3.FORWARD)):Translate( 0.054, 0.220, 0.135), { color = hairCol, bone = "head" })
    -- Parted gasping/trembling mouth
    b:Add("matte", SphereGeometry(0.029, 10, 8):Scale(1.30, 0.72, 0.52):Translate(0, 0.092, 0.128), { color = Color(0.14, 0.04, 0.05), bone = "head" })
    b:Add("porcelain", BoxGeometry(0.040, 0.009, 0.012):Translate(0, 0.102, 0.140), { color = Color(0.88, 0.88, 0.86), bone = "head" })
    -- Smooth organic tousled dark hair cap + tapered side locks + organic swept bangs (zero boxy squares!)
    b:Add("matte", SphereGeometry(0.154, 16, 12):Scale(0.98, 0.90, 1.02):Translate(0, 0.222, -0.028), { color = hairCol, bone = "head" })
    b:Add("matte", SphereGeometry(0.088, 10, 8):Scale(1.15, 0.55, 0.82):ApplyQuaternion(Quaternion(16, Vector3.FORWARD)):Translate(-0.062, 0.270, 0.068), { color = hairCol, bone = "head" })
    b:Add("matte", SphereGeometry(0.092, 10, 8):Scale(1.15, 0.52, 0.82):ApplyQuaternion(Quaternion(-18, Vector3.FORWARD)):Translate( 0.058, 0.272, 0.068), { color = hairCol, bone = "head" })
    b:Add("matte", CapsuleGeometry(0.032, 0.095, 5, 8):Translate(-0.126, 0.168, 0.00), { color = hairCol, bone = "head" })
    b:Add("matte", CapsuleGeometry(0.032, 0.095, 5, 8):Translate( 0.126, 0.168, 0.00), { color = hairCol, bone = "head" })
    b:Pop()

    -- Tiny constricted terrified dark pupils + sharp catchlight
    b:PushBone("pupilL")
    b:Add("matte", SphereGeometry(0.0115, 8, 6):Scale(1.0, 1.0, 0.6):Translate(0, 0, 0), { color = Color(0.01, 0.01, 0.02), bone = "pupilL" })
    b:Add("glowCyan", SphereGeometry(0.0036, 6, 6):Translate(0.004, 0.004, 0.006), { color = Color(0.95, 0.98, 1.0), bone = "pupilL", castShadows = false })
    b:Pop()

    b:PushBone("pupilR")
    b:Add("matte", SphereGeometry(0.0115, 8, 6):Scale(1.0, 1.0, 0.6):Translate(0, 0, 0), { color = Color(0.01, 0.01, 0.02), bone = "pupilR" })
    b:Add("glowCyan", SphereGeometry(0.0036, 6, 6):Translate(0.004, 0.004, 0.006), { color = Color(0.95, 0.98, 1.0), bone = "pupilR", castShadows = false })
    b:Pop()

    -- Left arm
    b:PushBone("armL")
    b:Add("matte", CapsuleGeometry(0.065, 0.22, 6, 10):Translate(0, -0.15, 0), { color = coatCol, bone = "armL" })
    b:Add("matte", CapsuleGeometry(0.055, 0.20, 6, 10):Translate(0, -0.40, 0.04), { color = coatCol, bone = "armL" })
    b:Add("skin", SphereGeometry(0.055, 8, 8):Translate(0, -0.54, 0.06), { color = skinCol, bone = "armL" })
    b:Pop()

    -- Right arm clutching tactical flashlight
    b:PushBone("armR")
    b:Add("matte", CapsuleGeometry(0.065, 0.22, 6, 10):Translate(0, -0.15, 0), { color = coatCol, bone = "armR" })
    b:Add("matte", CapsuleGeometry(0.055, 0.20, 6, 10):ApplyQuaternion(Quaternion(-45, Vector3.RIGHT)):Translate(0, -0.34, 0.12), { color = coatCol, bone = "armR" })
    b:Add("skin", SphereGeometry(0.055, 8, 8):Translate(0, -0.42, 0.24), { color = skinCol, bone = "armR" })
    b:Add("metal", CylinderGeometry(0.042, 0.032, 0.26, 12):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0, -0.42, 0.34), { color = torchCol, bone = "armR" })
    b:Add("glowCyan", CylinderGeometry(0.046, 0.046, 0.03, 12):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0, -0.42, 0.48), { color = Color(0.92, 0.97, 1.0), bone = "armR", castShadows = false })
    b:Pop()

    -- Legs
    for _, side in ipairs({ { name = "legL" }, { name = "legR" } }) do
        b:PushBone(side.name)
        b:Add("matte", CapsuleGeometry(0.085, 0.28, 6, 10):Translate(0, -0.22, 0), { color = jeansCol, bone = side.name })
        b:Add("matte", CapsuleGeometry(0.072, 0.28, 6, 10):Translate(0, -0.56, 0), { color = jeansCol, bone = side.name })
        b:Add("matte", ChamferBoxGeometry(0.14, 0.12, 0.26, 0.02):Translate(0, -0.80, 0.04), { color = bootCol, bone = side.name })
        b:Pop()
    end

    return b:Build({ grime = { seed = 11, strength = 0.20 } })
end

-- ============================================================================
-- 1B. FEMALE SURVIVOR — Claire / 蘇晚 (Distinct Slender Trench Coat + Animated Ponytail!)
-- Bones: root, torso, head, pupilL, pupilR, ponytail, armL, armR, legL, legR
-- ============================================================================
local function BuildSurvivorFemaleProp()
    local b = PropBuilder.new()
    b:Bone("root")
    b:Bone("torso",    "root",  Vector3(0.0, 0.90, 0.0))
    b:Bone("head",     "torso", Vector3(0.0, 0.54, 0.02))
    b:Bone("pupilL",   "head",  Vector3(-0.048, 0.172, 0.148))
    b:Bone("pupilR",   "head",  Vector3( 0.048, 0.172, 0.148))
    b:Bone("ponytail", "head",  Vector3(0.0, 0.225, -0.145))
    b:Bone("armL",     "torso", Vector3(-0.25, 0.40, 0.0))
    b:Bone("armR",     "torso", Vector3( 0.25, 0.40, 0.0))
    b:Bone("legL",     "root",  Vector3(-0.12, 0.86, 0.0))
    b:Bone("legR",     "root",  Vector3( 0.12, 0.86, 0.0))

    -- Distinct burgundy-crimson trench + ash scarf palette matching avatar_female!
    local coatCol   = Color(0.34, 0.11, 0.15)  -- Deep wine-burgundy survival trench
    local scarfCol  = Color(0.16, 0.18, 0.22)  -- Dark ash-grey knitted scarf
    local satchelC  = Color(0.18, 0.14, 0.13)
    local skinCol   = Color(0.88, 0.80, 0.75)
    local shadowEye = Color(0.48, 0.41, 0.46)
    local hairCol   = Color(0.07, 0.07, 0.09)
    local pantsCol  = Color(0.11, 0.12, 0.16)
    local bootCol   = Color(0.08, 0.07, 0.08)
    local torchCol  = Color(0.22, 0.25, 0.30)
    local trimCol   = Color(0.92, 0.56, 0.62)

    -- Flared lower trench coat skirt hem over pelvis (distinct feminine silhouette from behind!)
    b:Add("matte", CylinderGeometry(0.19, 0.27, 0.34, 12):Translate(0, 0.76, 0), { color = coatCol, bone = "root" })

    -- Slender torso + wine trench coat + dark scarf + compact leather satchel
    b:PushBone("torso")
    b:Add("matte", CylinderGeometry(0.19, 0.17, 0.48, 12):Scale(1.12, 1.0, 0.72):Translate(0, 0.24, 0), { color = coatCol, bone = "torso" })
    b:Add("matte", TorusGeometry(0.135, 0.052, 8, 14):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0, 0.47, 0.0), { color = scarfCol, bone = "torso" })
    b:Add("matte", SphereGeometry(0.068, 8, 8):Translate(-0.20, 0.41, 0.0), { color = coatCol, bone = "torso" })
    b:Add("matte", SphereGeometry(0.068, 8, 8):Translate( 0.20, 0.41, 0.0), { color = coatCol, bone = "torso" })
    -- Trench coat belt & pale reflective safety trim on back
    b:Add("matte", CylinderGeometry(0.175, 0.178, 0.055, 12):Scale(1.14, 1.0, 0.74):Translate(0, 0.06, 0), { color = satchelC, bone = "torso" })
    b:Add("glowRed", BoxGeometry(0.28, 0.036, 0.02):Translate(0, 0.32, -0.135), { color = trimCol, bone = "torso", castShadows = false })
    -- Compact leather crossbody satchel on back-hip
    b:Add("matte", ChamferBoxGeometry(0.28, 0.30, 0.14, 0.03):Translate(0.02, 0.20, -0.175), { color = satchelC, bone = "torso" })
    b:Add("metal", BoxGeometry(0.07, 0.04, 0.025):Translate(0.02, 0.24, -0.25), { color = Color(0.72, 0.64, 0.48), bone = "torso" })
    b:Pop()

    -- Expressive sculpted feminine terrified face (faces +Z!)
    b:PushBone("head")
    b:Add("skin", CylinderGeometry(0.048, 0.060, 0.12, 10):Translate(0, 0.03, 0), { color = skinCol, bone = "head" })
    b:Add("skin", SphereGeometry(0.136, 18, 14):Scale(0.90, 1.05, 0.98):Translate(0, 0.170, 0.0), { color = skinCol, bone = "head" })
    b:Add("skin", ConeGeometry(0.018, 0.048, 8):ApplyQuaternion(Quaternion(74, Vector3.RIGHT)):Translate(0, 0.142, 0.136), { color = skinCol, bone = "head" })
    -- Under-eye fear shadows + subtle dark upper lashes
    b:Add("skin", SphereGeometry(0.038, 8, 6):Scale(1.16, 0.64, 0.40):Translate(-0.048, 0.164, 0.118), { color = shadowEye, bone = "head" })
    b:Add("skin", SphereGeometry(0.038, 8, 6):Scale(1.16, 0.64, 0.40):Translate( 0.048, 0.164, 0.118), { color = shadowEye, bone = "head" })
    b:Add("porcelain", SphereGeometry(0.031, 10, 8):Scale(1.12, 1.06, 0.62):Translate(-0.048, 0.172, 0.126), { color = Color(0.97, 0.98, 1.0), bone = "head" })
    b:Add("porcelain", SphereGeometry(0.031, 10, 8):Scale(1.12, 1.06, 0.62):Translate( 0.048, 0.172, 0.126), { color = Color(0.97, 0.98, 1.0), bone = "head" })
    b:Add("matte", BoxGeometry(0.056, 0.008, 0.014):Translate(-0.048, 0.194, 0.132), { color = hairCol, bone = "head" })
    b:Add("matte", BoxGeometry(0.056, 0.008, 0.014):Translate( 0.048, 0.194, 0.132), { color = hairCol, bone = "head" })
    -- Fearful lifted inner eyebrows (/ \)
    b:Add("matte", CapsuleGeometry(0.0055, 0.040, 4, 6):ApplyQuaternion(Quaternion(-74, Vector3.FORWARD)):Translate(-0.049, 0.215, 0.129), { color = hairCol, bone = "head" })
    b:Add("matte", CapsuleGeometry(0.0055, 0.040, 4, 6):ApplyQuaternion(Quaternion( 74, Vector3.FORWARD)):Translate( 0.049, 0.215, 0.129), { color = hairCol, bone = "head" })
    -- Parted gasping mouth
    b:Add("matte", SphereGeometry(0.025, 10, 8):Scale(1.26, 0.72, 0.50):Translate(0, 0.092, 0.122), { color = Color(0.24, 0.06, 0.09), bone = "head" })
    b:Add("porcelain", BoxGeometry(0.034, 0.008, 0.012):Translate(0, 0.100, 0.133), { color = Color(0.90, 0.90, 0.88), bone = "head" })
    -- Sleek dark hair crown + framing cheek strands
    b:Add("matte", SphereGeometry(0.146, 16, 12):Scale(0.98, 0.92, 1.02):Translate(0, 0.216, -0.026), { color = hairCol, bone = "head" })
    b:Add("matte", SphereGeometry(0.082, 10, 8):Scale(1.12, 0.52, 0.78):ApplyQuaternion(Quaternion(18, Vector3.FORWARD)):Translate(-0.056, 0.262, 0.064), { color = hairCol, bone = "head" })
    b:Add("matte", SphereGeometry(0.086, 10, 8):Scale(1.12, 0.50, 0.78):ApplyQuaternion(Quaternion(-18, Vector3.FORWARD)):Translate( 0.054, 0.264, 0.064), { color = hairCol, bone = "head" })
    b:Add("matte", CapsuleGeometry(0.024, 0.135, 5, 8):Translate(-0.114, 0.145, 0.045), { color = hairCol, bone = "head" })
    b:Add("matte", CapsuleGeometry(0.024, 0.135, 5, 8):Translate( 0.114, 0.145, 0.045), { color = hairCol, bone = "head" })
    b:Pop()

    -- Flowing rigged high ponytail (sways dynamically in Title Screen & Sprint!)
    b:PushBone("ponytail")
    b:Add("matte", TorusGeometry(0.040, 0.014, 6, 10):Translate(0, 0, 0), { color = coatCol, bone = "ponytail" })
    b:Add("matte", CapsuleGeometry(0.052, 0.24, 6, 10):ApplyQuaternion(Quaternion(22, Vector3.RIGHT)):Translate(0, -0.14, -0.08), { color = hairCol, bone = "ponytail" })
    b:Add("matte", ConeGeometry(0.048, 0.22, 8):ApplyQuaternion(Quaternion(162, Vector3.RIGHT)):Translate(0, -0.34, -0.14), { color = hairCol, bone = "ponytail" })
    b:Pop()

    -- Darting constricted pupils
    b:PushBone("pupilL")
    b:Add("matte", SphereGeometry(0.011, 8, 6):Scale(1.0, 1.0, 0.6):Translate(0, 0, 0), { color = Color(0.01, 0.01, 0.02), bone = "pupilL" })
    b:Add("glowCyan", SphereGeometry(0.0035, 6, 6):Translate(0.004, 0.004, 0.006), { color = Color(0.95, 0.98, 1.0), bone = "pupilL", castShadows = false })
    b:Pop()

    b:PushBone("pupilR")
    b:Add("matte", SphereGeometry(0.011, 8, 6):Scale(1.0, 1.0, 0.6):Translate(0, 0, 0), { color = Color(0.01, 0.01, 0.02), bone = "pupilR" })
    b:Add("glowCyan", SphereGeometry(0.0035, 6, 6):Translate(0.004, 0.004, 0.006), { color = Color(0.95, 0.98, 1.0), bone = "pupilR", castShadows = false })
    b:Pop()

    -- Slender arms
    b:PushBone("armL")
    b:Add("matte", CapsuleGeometry(0.054, 0.21, 5, 8):Translate(0, -0.14, 0), { color = coatCol, bone = "armL" })
    b:Add("matte", CapsuleGeometry(0.046, 0.19, 5, 8):Translate(0, -0.38, 0.04), { color = coatCol, bone = "armL" })
    b:Add("skin", SphereGeometry(0.048, 8, 8):Translate(0, -0.51, 0.06), { color = skinCol, bone = "armL" })
    b:Pop()

    b:PushBone("armR")
    b:Add("matte", CapsuleGeometry(0.054, 0.21, 5, 8):Translate(0, -0.14, 0), { color = coatCol, bone = "armR" })
    b:Add("matte", CapsuleGeometry(0.046, 0.19, 5, 8):ApplyQuaternion(Quaternion(-45, Vector3.RIGHT)):Translate(0, -0.32, 0.11), { color = coatCol, bone = "armR" })
    b:Add("skin", SphereGeometry(0.048, 8, 8):Translate(0, -0.40, 0.23), { color = skinCol, bone = "armR" })
    b:Add("metal", CylinderGeometry(0.040, 0.030, 0.25, 10):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0, -0.40, 0.33), { color = torchCol, bone = "armR" })
    b:Add("glowCyan", CylinderGeometry(0.044, 0.044, 0.03, 10):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0, -0.40, 0.46), { color = Color(0.92, 0.97, 1.0), bone = "armR", castShadows = false })
    b:Pop()

    -- Slender legs & tall boots
    for _, side in ipairs({ { name = "legL" }, { name = "legR" } }) do
        b:PushBone(side.name)
        b:Add("matte", CapsuleGeometry(0.072, 0.27, 5, 8):Translate(0, -0.21, 0), { color = pantsCol, bone = side.name })
        b:Add("matte", CapsuleGeometry(0.060, 0.27, 5, 8):Translate(0, -0.54, 0), { color = bootCol, bone = side.name })
        b:Add("matte", ChamferBoxGeometry(0.12, 0.11, 0.24, 0.02):Translate(0, -0.78, 0.04), { color = bootCol, bone = side.name })
        b:Pop()
    end

    return b:Build({ grime = { seed = 17, strength = 0.18 } })
end

-- ============================================================================
-- 2. FLESH AMALGAM / 血肉縫合怪 (Rigged 9-bone grotesque pursuer!)
-- ============================================================================
local function BuildFleshAmalgamProp()
    local b = PropBuilder.new()
    b:Bone("root")
    b:Bone("body",      "root", Vector3(0.0, 1.05, 0.0))
    b:Bone("head",      "body", Vector3(0.0, 0.98, 0.24))
    b:Bone("armL",      "body", Vector3(-0.78, 0.72, 0.08))
    b:Bone("armR",      "body", Vector3( 0.82, 0.78, 0.08))
    b:Bone("extraArmL", "body", Vector3(-0.55, 0.96, -0.18))
    b:Bone("extraArmR", "body", Vector3( 0.55, 0.92, -0.18))
    b:Bone("legL",      "root", Vector3(-0.38, 1.02, 0.0))
    b:Bone("legR",      "root", Vector3( 0.38, 1.02, 0.0))

    -- Desaturated corpse-ash & focal dried-gore flesh palette
    local flesh1 = Color(0.46, 0.24, 0.24)
    local flesh2 = Color(0.32, 0.14, 0.16)
    local pale   = Color(0.56, 0.48, 0.46)
    local gore   = Color(0.34, 0.03, 0.04)
    local stitch = Color(0.14, 0.16, 0.18)
    local boneC  = Color(0.74, 0.72, 0.66)
    local blade  = Color(0.58, 0.62, 0.68)

    b:Add("flesh", SphereGeometry(0.54, 12, 10):Scale(1.15, 0.85, 0.95):Translate(0, 1.0, 0), { color = flesh2, bone = "root" })

    b:PushBone("body")
    b:Add("flesh", SphereGeometry(0.76, 14, 10):Scale(1.15, 1.12, 0.96):Translate(0, 0.46, 0.04), { color = flesh1, bone = "body" })
    b:Add("flesh", SphereGeometry(0.56, 12, 10):Scale(1.05, 0.92, 0.90):Translate(-0.28, 0.72, -0.10), { color = pale, bone = "body" })
    b:Add("flesh", SphereGeometry(0.60, 12, 10):Scale(1.0, 0.98, 0.94):Translate(0.30, 0.78, -0.06), { color = flesh2, bone = "body" })
    b:Add("flesh", BoxGeometry(0.08, 1.05, 0.08):Translate(0, 0.48, 0.72), { color = gore, bone = "body" })
    b:Add("flesh", BoxGeometry(0.08, 1.05, 0.08):Translate(0, 0.48, -0.66), { color = gore, bone = "body" })
    for i = 0, 5 do
        local sy = 0.08 + i * 0.16
        b:Add("metal", BoxGeometry(0.28, 0.032, 0.045):ApplyQuaternion(Quaternion((i % 2 == 0 and 14 or -14), Vector3.FORWARD)):Translate(0, sy, 0.75), { color = stitch, bone = "body" })
        b:Add("metal", BoxGeometry(0.28, 0.032, 0.045):ApplyQuaternion(Quaternion((i % 2 == 0 and -12 or 12), Vector3.FORWARD)):Translate(0, sy, -0.68), { color = stitch, bone = "body" })
    end
    for i = 0, 3 do
        local ry = 0.25 + i * 0.18
        b:Add("matte", BoxGeometry(0.09, 0.07, 0.22):Translate(0, ry, -0.70), { color = boneC, bone = "body" })
        b:Add("matte", TorusGeometry(0.45, 0.035, 6, 12, math.pi * 0.75):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0.26, ry, 0.34), { color = boneC, bone = "body" })
    end
    b:Pop()

    b:PushBone("head")
    b:Add("flesh", SphereGeometry(0.36, 12, 10):Scale(1.12, 1.02, 1.10):Translate(0, 0.20, 0.06), { color = pale, bone = "head" })
    b:Add("flesh", SphereGeometry(0.26, 10, 8):Translate(-0.18, 0.30, -0.02), { color = flesh2, bone = "head" })
    b:Add("glowRed", SphereGeometry(0.062, 8, 6):Translate(-0.13, 0.26, 0.38), { color = Color(1, 0.15, 0.12), bone = "head", castShadows = false })
    b:Add("glowRed", SphereGeometry(0.052, 8, 6):Translate( 0.14, 0.29, 0.37), { color = Color(1, 0.15, 0.12), bone = "head", castShadows = false })
    b:Add("glowRed", SphereGeometry(0.044, 8, 6):Translate( 0.02, 0.39, 0.35), { color = Color(1, 0.22, 0.12), bone = "head", castShadows = false })
    b:Add("glowRed", SphereGeometry(0.045, 6, 6):Translate(-0.34, 0.26, -0.06), { color = Color(1, 0.12, 0.12), bone = "head", castShadows = false })
    b:Add("glowRed", SphereGeometry(0.045, 6, 6):Translate( 0.34, 0.22, -0.08), { color = Color(1, 0.12, 0.12), bone = "head", castShadows = false })
    b:Add("flesh", BoxGeometry(0.36, 0.14, 0.22):Translate(0, 0.04, 0.30), { color = gore, bone = "head" })
    for i = -2, 2 do
        b:Add("matte", ConeGeometry(0.028, 0.09, 5):Translate(i * 0.065, 0.06, 0.40), { color = boneC, bone = "head" })
    end
    b:Pop()

    b:PushBone("armL")
    b:Add("flesh", CapsuleGeometry(0.20, 0.56, 6, 10):ApplyQuaternion(Quaternion(65, Vector3.RIGHT)):Translate(-0.10, -0.14, 0.32), { color = flesh1, bone = "armL" })
    b:Add("flesh", CapsuleGeometry(0.22, 0.62, 6, 10):ApplyQuaternion(Quaternion(85, Vector3.RIGHT)):Translate(-0.14, -0.22, 0.92), { color = pale, bone = "armL" })
    b:Add("metal", TorusGeometry(0.21, 0.025, 6, 10):Translate(-0.12, -0.20, 0.64), { color = stitch, bone = "armL" })
    for i = -1.5, 1.5, 1.0 do
        b:Add("matte", ConeGeometry(0.042, 0.42, 5):ApplyQuaternion(Quaternion(92, Vector3.RIGHT)):Translate(-0.14 + i * 0.09, -0.22 + math.abs(i) * 0.02, 1.46), { color = boneC, bone = "armL" })
    end
    b:Pop()

    b:PushBone("armR")
    b:Add("flesh", CapsuleGeometry(0.22, 0.58, 6, 10):ApplyQuaternion(Quaternion(68, Vector3.RIGHT)):Translate(0.10, -0.12, 0.34), { color = flesh2, bone = "armR" })
    b:Add("flesh", CapsuleGeometry(0.20, 0.56, 6, 10):ApplyQuaternion(Quaternion(84, Vector3.RIGHT)):Translate(0.14, -0.18, 0.90), { color = flesh1, bone = "armR" })
    b:Add("rust", ChamferBoxGeometry(0.06, 0.36, 0.85, 0.01):Translate(0.16, -0.22, 1.56), { color = blade, bone = "armR" })
    b:Add("flesh", BoxGeometry(0.075, 0.14, 0.72):Translate(0.16, -0.34, 1.58), { color = gore, bone = "armR" })
    b:Pop()

    for _, ex in ipairs({ { name = "extraArmL", sx = -1 }, { name = "extraArmR", sx = 1 } }) do
        b:PushBone(ex.name)
        b:Add("flesh", SphereGeometry(0.13, 8, 8):Translate(0, 0, 0), { color = gore, bone = ex.name })
        b:Add("flesh", CapsuleGeometry(0.085, 0.38, 6, 8):ApplyQuaternion(Quaternion(38 * ex.sx, Vector3.FORWARD)):Translate(ex.sx * 0.14, 0.18, 0.06), { color = pale, bone = ex.name })
        b:Add("flesh", CapsuleGeometry(0.072, 0.38, 6, 8):ApplyQuaternion(Quaternion(72, Vector3.RIGHT)):Translate(ex.sx * 0.28, 0.32, 0.28), { color = pale, bone = ex.name })
        for k = -1, 1 do
            b:Add("matte", ConeGeometry(0.024, 0.22, 5):ApplyQuaternion(Quaternion(85, Vector3.RIGHT)):Translate(ex.sx * 0.28 + k * 0.055, 0.34, 0.56), { color = boneC, bone = ex.name })
        end
        b:Pop()
    end

    for _, lg in ipairs({ { name = "legL" }, { name = "legR" } }) do
        b:PushBone(lg.name)
        b:Add("flesh", CapsuleGeometry(0.20, 0.42, 6, 8):Translate(0, -0.30, 0), { color = flesh2, bone = lg.name })
        b:Add("flesh", CapsuleGeometry(0.17, 0.40, 6, 8):Translate(0, -0.72, 0), { color = flesh1, bone = lg.name })
        b:Add("matte", ChamferBoxGeometry(0.32, 0.18, 0.48, 0.03):Translate(0, -0.94, 0.08), { color = gore, bone = lg.name })
        b:Pop()
    end

    return b:Build({ grime = { seed = 66, strength = 0.55 } })
end

-- ============================================================================
-- 3. OBSTACLES
-- ============================================================================

local function BuildGuillotineHighProp()
    local b = PropBuilder.new()
    local woodC  = Color(0.22, 0.18, 0.17)
    local ironC  = Color(0.18, 0.20, 0.23)
    local bladeC = Color(0.72, 0.76, 0.82)
    local bloodC = Color(0.45, 0.025, 0.03)

    b:Add("wood", ChamferBoxGeometry(0.22, 3.35, 0.26, 0.02):Translate(-0.98, 1.675, 0), { color = woodC })
    b:Add("wood", ChamferBoxGeometry(0.22, 3.35, 0.26, 0.02):Translate( 0.98, 1.675, 0), { color = woodC })
    b:Add("wood", ChamferBoxGeometry(2.35, 0.28, 0.34, 0.02):Translate(0, 3.25, 0), { color = woodC })
    b:Add("rust", ChamferBoxGeometry(2.15, 0.18, 0.30, 0.015):Translate(0, 2.38, 0), { color = ironC })
    local bladeShape = {
        Vector2(-0.84, 2.32),
        Vector2( 0.84, 2.32),
        Vector2( 0.84, 1.56),
        Vector2(-0.84, 1.18),
    }
    b:Add("metal", ExtrudeGeometry(bladeShape, 0.06):Translate(0, 0, -0.03), { color = bladeC })
    b:Add("glowRed", CylinderBetween(Vector3(-0.84, 1.18, 0), Vector3(0.84, 1.56, 0), 0.034, 8), { color = Color(1, 0.14, 0.12), castShadows = false })
    b:Add("flesh", BoxGeometry(1.66, 0.14, 0.075):ApplyQuaternion(Quaternion(12.5, Vector3.FORWARD)):Translate(0, 1.44, 0), { color = bloodC })

    return b:Build({ grime = { seed = 21, strength = 0.48 } })
end

local function BuildBarricadeProp()
    local b = PropBuilder.new()
    local woodC = Color(0.20, 0.17, 0.16)
    local rustC = Color(0.25, 0.22, 0.22)
    local goreC = Color(0.42, 0.03, 0.04)

    b:Add("wood", ChamferBoxGeometry(2.05, 0.32, 0.60, 0.025):Translate(0, 0.16, 0), { color = woodC })
    b:Add("wood", ChamferBoxGeometry(0.24, 2.55, 0.34, 0.02):Translate(-0.90, 1.275, 0), { color = woodC })
    b:Add("wood", ChamferBoxGeometry(0.24, 2.55, 0.34, 0.02):Translate( 0.90, 1.275, 0), { color = woodC })
    b:Add("wood", ChamferBoxGeometry(2.15, 0.26, 0.38, 0.02):Translate(0, 2.48, 0), { color = woodC })
    for i = -2, 2 do
        b:Add("rust", CylinderGeometry(0.045, 0.045, 2.25, 6):Translate(i * 0.34, 1.32, 0), { color = rustC })
    end
    b:Add("rust", CylinderBetween(Vector3(-0.82, 0.38, -0.10), Vector3(0.82, 2.28, -0.10), 0.055, 6), { color = rustC })
    b:Add("rust", CylinderBetween(Vector3( 0.82, 0.38, -0.10), Vector3(-0.82, 2.28, -0.10), 0.055, 6), { color = rustC })
    b:Add("flesh", ChamferBoxGeometry(1.55, 0.42, 0.24, 0.03):Translate(0, 1.25, 0), { color = goreC })
    b:Add("glowRed", BoxGeometry(1.62, 0.065, 0.08):Translate(0, 1.92, -0.16), { color = Color(0.95, 0.14, 0.14), castShadows = false })
    b:Add("glowRed", BoxGeometry(1.62, 0.065, 0.08):Translate(0, 0.72, -0.16), { color = Color(0.95, 0.14, 0.14), castShadows = false })

    return b:Build({ grime = { seed = 33, strength = 0.52 } })
end

local function BuildBloodPitProp()
    local b = PropBuilder.new()
    local rimC  = Color(0.16, 0.17, 0.20)
    local boneC = Color(0.72, 0.70, 0.66)

    b:Add("matte", ChamferBoxGeometry(2.15, 0.16, 0.22, 0.02):Translate(0, 0.08, -1.15), { color = rimC })
    b:Add("matte", ChamferBoxGeometry(2.15, 0.16, 0.22, 0.02):Translate(0, 0.08,  1.15), { color = rimC })
    b:Add("matte", ChamferBoxGeometry(0.22, 0.16, 2.40, 0.02):Translate(-0.98, 0.08, 0), { color = rimC })
    b:Add("matte", ChamferBoxGeometry(0.22, 0.16, 2.40, 0.02):Translate( 0.98, 0.08, 0), { color = rimC })
    b:Add("blood", BoxGeometry(1.88, 0.08, 2.22):Translate(0, 0.06, 0), { color = Color(1, 1, 1), castShadows = false })

    local hands = {
        { x = -0.46, z = -0.35, h = 0.56, tilt = 14 },
        { x =  0.05, z =  0.22, h = 0.66, tilt = -10 },
        { x =  0.48, z = -0.18, h = 0.52, tilt = 18 },
    }
    for _, hnd in ipairs(hands) do
        b:Push(Vector3(hnd.x, 0.06, hnd.z), Quaternion(hnd.tilt, Vector3.FORWARD))
        b:Add("matte", CylinderGeometry(0.036, 0.048, hnd.h, 6):Translate(0, hnd.h * 0.5, 0), { color = boneC })
        b:Add("matte", BoxGeometry(0.11, 0.10, 0.05):Translate(0, hnd.h + 0.03, 0), { color = boneC })
        for f = -1.5, 1.5, 1.0 do
            b:Add("matte", CylinderGeometry(0.014, 0.018, 0.16, 5):ApplyQuaternion(Quaternion(f * 12, Vector3.FORWARD)):Translate(f * 0.035, hnd.h + 0.14, 0), { color = boneC })
        end
        b:Pop()
    end

    return b:Build({ grime = { seed = 44, strength = 0.42 } })
end

local function BuildCrawlingZombieProp()
    local b = PropBuilder.new()
    b:Bone("root")
    b:Bone("torso", "root", Vector3(0, 0.34, 0))
    b:Bone("head",  "torso", Vector3(0, 0.14, -0.42))
    b:Bone("armL",  "torso", Vector3(-0.32, 0.08, -0.26))
    b:Bone("armR",  "torso", Vector3( 0.32, 0.08, -0.26))

    local rotSkin = Color(0.32, 0.38, 0.34)
    local ragCol  = Color(0.18, 0.19, 0.21)
    local goreC   = Color(0.40, 0.03, 0.04)

    b:Add("matte", ChamferBoxGeometry(0.48, 0.26, 0.62, 0.04):Translate(0, 0.18, 0.36), { color = ragCol, bone = "root" })
    b:Add("flesh", BoxGeometry(0.36, 0.14, 0.26):Translate(0, 0.14, 0.70), { color = goreC, bone = "root" })

    b:PushBone("torso")
    b:Add("matte", ChamferBoxGeometry(0.56, 0.34, 0.54, 0.05):Translate(0, 0.04, -0.08), { color = rotSkin, bone = "torso" })
    b:Add("flesh", SphereGeometry(0.16, 8, 8):Translate(0.08, 0.18, 0.04), { color = goreC, bone = "torso" })
    b:Pop()

    b:PushBone("head")
    b:Add("matte", SphereGeometry(0.19, 10, 8):Scale(1.0, 0.96, 1.08):Translate(0, 0.06, -0.06), { color = rotSkin, bone = "head" })
    b:Add("glowZombie", SphereGeometry(0.045, 6, 6):Translate(-0.075, 0.10, -0.22), { color = Color(0.85, 1.0, 0.2), bone = "head", castShadows = false })
    b:Add("glowZombie", SphereGeometry(0.045, 6, 6):Translate( 0.075, 0.10, -0.22), { color = Color(0.85, 1.0, 0.2), bone = "head", castShadows = false })
    b:Add("flesh", BoxGeometry(0.16, 0.07, 0.08):Translate(0, -0.03, -0.21), { color = goreC, bone = "head" })
    b:Pop()

    for _, side in ipairs({ { name = "armL", sx = -1 }, { name = "armR", sx = 1 } }) do
        b:PushBone(side.name)
        b:Add("matte", CapsuleGeometry(0.07, 0.44, 5, 8):ApplyQuaternion(Quaternion(-80, Vector3.RIGHT)):Translate(side.sx * 0.06, -0.08, -0.26), { color = rotSkin, bone = side.name })
        b:Add("matte", BoxGeometry(0.14, 0.06, 0.18):Translate(side.sx * 0.08, -0.18, -0.58), { color = rotSkin, bone = side.name })
        b:Pop()
    end

    return b:Build({ grime = { seed = 55, strength = 0.46 } })
end

local function BuildHangingNooseProp()
    local b = PropBuilder.new()
    local ropeC  = Color(0.46, 0.40, 0.32)
    local ironC  = Color(0.18, 0.20, 0.22)
    local bloodC = Color(0.46, 0.05, 0.06)

    b:Add("rust", ChamferBoxGeometry(2.20, 0.20, 0.24, 0.02):Translate(0, 5.20, 0), { color = ironC })
    b:Add("rust", TorusGeometry(0.12, 0.03, 6, 10):Translate(0, 5.02, 0), { color = ironC })
    b:Add("wood", CylinderGeometry(0.042, 0.046, 3.05, 8):Translate(0, 3.55, 0), { color = ropeC })
    for i = 0, 4 do
        b:Add("wood", TorusGeometry(0.078, 0.032, 6, 10):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(0, 2.02 + i * 0.055, 0), { color = ropeC })
    end
    b:Add("wood", TorusGeometry(0.36, 0.046, 8, 16):Translate(0, 1.56, 0), { color = ropeC })
    b:Add("glowRed", TorusGeometry(0.39, 0.018, 6, 16):Translate(0, 1.56, 0), { color = Color(0.95, 0.16, 0.14), castShadows = false })
    b:Add("rust", CylinderGeometry(0.025, 0.025, 3.2, 6):Translate(-0.92, 3.6, 0), { color = bloodC })
    b:Add("rust", CylinderGeometry(0.025, 0.025, 3.2, 6):Translate( 0.92, 3.6, 0), { color = bloodC })

    return b:Build({ grime = { seed = 77, strength = 0.36 } })
end

-- ============================================================================
-- 4. PICKUPS
-- ============================================================================

local function BuildPillBottleProp()
    local b = PropBuilder.new()
    b:Add("glowGreen", CylinderGeometry(0.24, 0.24, 0.48, 12):Translate(0, 0, 0), { color = Color(0.25, 0.95, 0.65), castShadows = false })
    b:Add("porcelain", CylinderGeometry(0.20, 0.22, 0.14, 12):Translate(0, 0.31, 0), { color = Color(0.95, 0.97, 1.0), castShadows = false })
    b:Add("porcelain", BoxGeometry(0.24, 0.07, 0.52):Translate(0, 0, 0), { color = Color(1, 1, 1), castShadows = false })
    b:Add("porcelain", BoxGeometry(0.07, 0.24, 0.52):Translate(0, 0, 0), { color = Color(1, 1, 1), castShadows = false })
    b:Add("glowGreen", TorusGeometry(0.42, 0.024, 6, 18):ApplyQuaternion(Quaternion(65, Vector3.RIGHT)):Translate(0, 0, 0), { color = Color(0.4, 1.0, 0.75), castShadows = false })
    return b:Build()
end

local function BuildTalismanProp()
    local b = PropBuilder.new()
    b:Add("glowGold", ChamferBoxGeometry(0.36, 0.74, 0.05, 0.01):Translate(0, 0, 0), { color = Color(1.0, 0.80, 0.28), castShadows = false })
    b:Add("glowRed", BoxGeometry(0.20, 0.06, 0.07):Translate(0, 0.18, 0), { color = Color(1.0, 0.22, 0.12), castShadows = false })
    b:Add("glowRed", BoxGeometry(0.06, 0.34, 0.07):Translate(0, -0.02, 0), { color = Color(1.0, 0.22, 0.12), castShadows = false })
    b:Add("glowRed", BoxGeometry(0.22, 0.06, 0.07):Translate(0, -0.18, 0), { color = Color(1.0, 0.22, 0.12), castShadows = false })
    b:Add("glowGold", TorusGeometry(0.50, 0.020, 6, 18):Translate(0, 0, 0), { color = Color(1.0, 0.84, 0.35), castShadows = false })
    return b:Build()
end

local function BuildBatteryProp()
    local b = PropBuilder.new()
    b:Add("metal", ChamferBoxGeometry(0.42, 0.56, 0.30, 0.03):Translate(0, 0, 0), { color = Color(0.14, 0.18, 0.26), castShadows = false })
    b:Add("glowCyan", BoxGeometry(0.45, 0.24, 0.33):Translate(0, 0.02, 0), { color = Color(0.28, 0.90, 1.0), castShadows = false })
    b:Add("glowGold", CylinderGeometry(0.055, 0.055, 0.14, 8):Translate(-0.11, 0.33, 0), { color = Color(1.0, 0.80, 0.22), castShadows = false })
    b:Add("glowGold", CylinderGeometry(0.055, 0.055, 0.14, 8):Translate( 0.11, 0.33, 0), { color = Color(1.0, 0.80, 0.22), castShadows = false })
    b:Add("glowCyan", TorusGeometry(0.46, 0.024, 6, 18):ApplyQuaternion(Quaternion(55, Vector3.FORWARD)):Translate(0, 0, 0), { color = Color(0.45, 0.94, 1.0), castShadows = false })
    return b:Build()
end

-- ============================================================================
-- 5. BIOME PROPS & BATCHED CORRIDOR SEGMENTS (Draw Call Optimization!)
-- ============================================================================

local function BuildWatchingDollProp()
    local b = PropBuilder.new()
    b:Bone("base")
    b:Bone("head", "base", Vector3(0, 0.54, 0))

    local dressC  = Color(0.19, 0.15, 0.22)
    local laceC   = Color(0.68, 0.68, 0.72)
    local faceC   = Color(0.90, 0.90, 0.92)
    local hairC   = Color(0.07, 0.07, 0.09)
    local eyeDark = Color(0.02, 0.02, 0.03)

    b:Add("matte", CylinderGeometry(0.10, 0.24, 0.52, 8):Translate(0, 0.26, 0), { color = dressC, bone = "base" })
    b:Add("matte", CylinderGeometry(0.12, 0.12, 0.07, 8):Translate(0, 0.48, 0), { color = laceC, bone = "base" })
    b:Add("porcelain", CapsuleGeometry(0.035, 0.22, 4, 6):ApplyQuaternion(Quaternion(18, Vector3.FORWARD)):Translate(-0.16, 0.36, 0.04), { color = faceC, bone = "base" })
    b:Add("porcelain", CapsuleGeometry(0.035, 0.22, 4, 6):ApplyQuaternion(Quaternion(-18, Vector3.FORWARD)):Translate( 0.16, 0.36, 0.04), { color = faceC, bone = "base" })

    b:PushBone("head")
    b:Add("porcelain", SphereGeometry(0.16, 10, 8):Translate(0, 0.14, 0), { color = faceC, bone = "head" })
    b:Add("matte", SphereGeometry(0.172, 10, 8):Scale(1.04, 0.96, 1.02):Translate(0, 0.18, -0.04), { color = hairC, bone = "head" })
    b:Add("matte", SphereGeometry(0.042, 6, 6):Translate(-0.058, 0.15, 0.135), { color = eyeDark, bone = "head" })
    b:Add("matte", SphereGeometry(0.042, 6, 6):Translate( 0.058, 0.15, 0.135), { color = eyeDark, bone = "head" })
    b:Add("glowRed", SphereGeometry(0.014, 6, 6):Translate(-0.058, 0.15, 0.172), { color = Color(1.0, 0.14, 0.14), bone = "head", castShadows = false })
    b:Add("glowRed", SphereGeometry(0.014, 6, 6):Translate( 0.058, 0.15, 0.172), { color = Color(1.0, 0.14, 0.14), bone = "head", castShadows = false })
    b:Add("matte", BoxGeometry(0.09, 0.018, 0.02):Translate(0, 0.06, 0.152), { color = Color(0.32, 0.03, 0.05), bone = "head" })
    b:Pop()

    return b:Build({ grime = { seed = 88, strength = 0.28 } })
end

local function BuildMeatHookProp()
    local b = PropBuilder.new()
    local rustC    = Color(0.24, 0.22, 0.24)
    local darkIron = Color(0.15, 0.16, 0.18)
    local clothC   = Color(0.22, 0.21, 0.22)
    local bloodC   = Color(0.30, 0.03, 0.04)
    for i = 0, 5 do
        local rotY = (i % 2 == 0) and 0 or 90
        b:Add("rust", TorusGeometry(0.055, 0.018, 5, 8):ApplyQuaternion(Quaternion(rotY, Vector3.UP)):Translate(0, -0.14 - i * 0.16, 0), { color = rustC })
    end
    b:Add("rust", BoxGeometry(0.26, 0.06, 0.06):Translate(0, -1.16, 0), { color = darkIron })
    b:Add("metal", TorusGeometry(0.16, 0.026, 5, 12, math.pi * 1.45):Translate(0, -1.36, 0), { color = Color(0.50, 0.52, 0.56) })
    b:Add("metal", ConeGeometry(0.032, 0.14, 5):ApplyQuaternion(Quaternion(-35, Vector3.FORWARD)):Translate(0.14, -1.28, 0), { color = bloodC })
    b:Add("matte", CylinderGeometry(0.10, 0.20, 0.52, 8):Translate(0, -1.78, 0), { color = clothC })
    b:Add("flesh", SphereGeometry(0.18, 8, 6):Scale(0.95, 1.15, 0.88):Translate(0.02, -2.06, 0), { color = bloodC })
    return b:Build({ grime = { seed = 91, strength = 0.72 } })
end

local function BuildMirrorGhostProp()
    local b = PropBuilder.new()
    b:Add("ghost", ConeGeometry(0.46, 1.85, 10):Translate(0, 0.92, 0), { color = Color(0.82, 0.90, 1.0), castShadows = false })
    b:Add("ghost", SphereGeometry(0.22, 10, 8):Translate(0, 1.72, 0.06), { color = Color(0.92, 0.96, 1.0), castShadows = false })
    b:Add("ghost", CapsuleGeometry(0.065, 0.85, 5, 8):ApplyQuaternion(Quaternion(72, Vector3.RIGHT)):Translate(-0.34, 1.42, 0.46), { color = Color(0.82, 0.90, 1.0), castShadows = false })
    b:Add("ghost", CapsuleGeometry(0.065, 0.85, 5, 8):ApplyQuaternion(Quaternion(72, Vector3.RIGHT)):Translate( 0.34, 1.42, 0.46), { color = Color(0.82, 0.90, 1.0), castShadows = false })
    b:Add("glowRed", SphereGeometry(0.044, 6, 6):Translate(-0.08, 1.76, 0.25), { color = Color(1.0, 0.14, 0.18), castShadows = false })
    b:Add("glowRed", SphereGeometry(0.044, 6, 6):Translate( 0.08, 1.76, 0.25), { color = Color(1.0, 0.14, 0.18), castShadows = false })
    return b:Build()
end

local function BuildRiftArchProp()
    local b = PropBuilder.new()
    local obsC = Color(0.08, 0.09, 0.14)
    local rimC = Color(0.88, 0.18, 0.38)
    b:Add("matte", ChamferBoxGeometry(0.68, 5.2, 0.72, 0.05):Translate(-4.35, 2.6, 0), { color = obsC })
    b:Add("matte", ChamferBoxGeometry(0.68, 5.2, 0.72, 0.05):Translate( 4.35, 2.6, 0), { color = obsC })
    b:Add("matte", ChamferBoxGeometry(9.4, 0.65, 0.78, 0.05):Translate(0, 5.1, 0), { color = obsC })
    b:Add("glowRed", BoxGeometry(0.14, 4.9, 0.14):Translate(-3.98, 2.5, -0.35), { color = rimC, castShadows = false })
    b:Add("glowRed", BoxGeometry(0.14, 4.9, 0.14):Translate( 3.98, 2.5, -0.35), { color = rimC, castShadows = false })
    b:Add("glowRed", BoxGeometry(8.1, 0.14, 0.14):Translate(0, 4.78, -0.35), { color = rimC, castShadows = false })
    return b:Build()
end

-- ============================================================================
-- 6. SINGLE-BATCH MERGED STATIC CORRIDOR SEGMENTS (5x-8x Fewer Draw Calls!)
-- ============================================================================

local function BuildSlaughterSegmentProp()
    local b = PropBuilder.new()
    local L = Config.SEGMENT_LENGTH
    local W = Config.CORRIDOR_WIDTH
    local H = Config.CORRIDOR_HEIGHT
    local halfW = W * 0.5

    b:Add("sFloor", MeterBox(W, 0.5, L, 0, -0.25, 0), { castShadows = false })
    b:Add("sWall",  MeterBox(W + 0.6, 0.5, L, 0, H + 0.25, 0), { castShadows = false })
    b:Add("sWall",  MeterBox(0.5, H, L, -halfW - 0.25, H * 0.5, 0), { castShadows = false })
    b:Add("sWall",  MeterBox(0.5, H, L,  halfW + 0.25, H * 0.5, 0), { castShadows = false })

    -- Two glossy arterial blood floor drains + focal dark red edge rails
    b:Add("blood",   MeterBox(0.16, 0.03, L, -1.2, 0.015, 0), { castShadows = false })
    b:Add("blood",   MeterBox(0.16, 0.03, L,  1.2, 0.015, 0), { castShadows = false })
    b:Add("laneRed", BoxGeometry(0.09, 0.035, L):Translate(-3.65, 0.018, 0), { castShadows = false })
    b:Add("laneRed", BoxGeometry(0.09, 0.035, L):Translate( 3.65, 0.018, 0), { castShadows = false })

    -- Rusted steel pillars, ceiling girders & exposed horror drainage pipes
    for _, zOff in ipairs({ -L * 0.25, L * 0.25 }) do
        b:Add("sMetal", MeterBox(0.32, H, 0.36, -halfW + 0.16, H * 0.5, zOff), { castShadows = false })
        b:Add("sMetal", MeterBox(0.32, H, 0.36,  halfW - 0.16, H * 0.5, zOff), { castShadows = false })
        b:Add("sMetal", MeterBox(W, 0.34, 0.36, 0, H - 0.20, zOff), { castShadows = false })
    end
    b:Add("sMetal", MeterBox(0.14, 0.14, L, -halfW + 0.14, 3.65, 0), { castShadows = false })
    b:Add("sMetal", MeterBox(0.14, 0.14, L,  halfW - 0.14, 3.65, 0), { castShadows = false })
    b:Add("sMetal", MeterBox(0.10, 0.10, L, -halfW + 0.12, 3.92, 0), { castShadows = false })
    b:Add("sMetal", MeterBox(0.10, 0.10, L,  halfW - 0.12, 3.92, 0), { castShadows = false })

    -- Wet dark dried blood streaks dripping down cold brick walls
    b:Add("driedBlood", BoxGeometry(0.04, 2.5, 0.16):Translate(-halfW + 0.03, 1.8, -2.1), { castShadows = false })
    b:Add("driedBlood", BoxGeometry(0.04, 1.4, 0.09):Translate(-halfW + 0.03, 1.2, -1.75), { castShadows = false })
    b:Add("driedBlood", BoxGeometry(0.04, 2.7, 0.18):Translate( halfW - 0.03, 2.0,  2.3), { castShadows = false })
    b:Add("driedBlood", BoxGeometry(0.04, 1.5, 0.10):Translate( halfW - 0.03, 1.3,  2.65), { castShadows = false })

    -- Overhead cold morgue fluorescent tube
    b:Add("lampS", BoxGeometry(2.1, 0.09, 0.20):Translate(0, H - 0.42, 0), { castShadows = false })

    return b:Build({ grime = { seed = 101, strength = 0.35 } })
end

local function BuildPuppetSegmentProp()
    local b = PropBuilder.new()
    local L = Config.SEGMENT_LENGTH
    local W = Config.CORRIDOR_WIDTH
    local H = Config.CORRIDOR_HEIGHT
    local halfW = W * 0.5

    b:Add("pFloor", MeterBox(W, 0.5, L, 0, -0.25, 0), { castShadows = false })
    b:Add("pWall",  MeterBox(W + 0.6, 0.5, L, 0, H + 0.25, 0), { castShadows = false })
    b:Add("pWall",  MeterBox(0.5, H, L, -halfW - 0.25, H * 0.5, 0), { castShadows = false })
    b:Add("pWall",  MeterBox(0.5, H, L,  halfW + 0.25, H * 0.5, 0), { castShadows = false })

    b:Add("laneAmb", BoxGeometry(0.09, 0.025, L):Translate(-1.2, 0.014, 0), { castShadows = false })
    b:Add("laneAmb", BoxGeometry(0.09, 0.025, L):Translate( 1.2, 0.014, 0), { castShadows = false })

    for _, yShelf in ipairs({ 1.25, 2.65 }) do
        b:Add("pFloor", MeterBox(0.68, 0.12, L, -halfW + 0.34, yShelf, 0), { castShadows = false })
        b:Add("pFloor", MeterBox(0.68, 0.12, L,  halfW - 0.34, yShelf, 0), { castShadows = false })
    end
    for _, zOff in ipairs({ -L * 0.33, L * 0.33 }) do
        b:Add("pFloor", MeterBox(0.24, H, 0.28, -halfW + 0.12, H * 0.5, zOff), { castShadows = false })
        b:Add("pFloor", MeterBox(0.24, H, 0.28,  halfW - 0.12, H * 0.5, zOff), { castShadows = false })
        b:Add("pFloor", MeterBox(W, 0.30, 0.28, 0, H - 0.22, zOff), { castShadows = false })
    end
    -- Dangling marionette strings merged right into static segment!
    for _, xStr in ipairs({ -3.3, -1.6, 1.6, 3.3 }) do
        b:Add("wood", CylinderGeometry(0.016, 0.016, 2.2, 5):Translate(xStr, H - 1.15, (xStr > 0) and 1.8 or -1.8), { color = Color(0.55, 0.52, 0.48), castShadows = false })
    end
    b:Add("lampP", BoxGeometry(1.8, 0.10, 0.26):Translate(0, H - 0.42, 0), { castShadows = false })

    return b:Build({ grime = { seed = 102, strength = 0.32 } })
end

local function BuildMirrorSegmentProp()
    local b = PropBuilder.new()
    local L = Config.SEGMENT_LENGTH
    local W = Config.CORRIDOR_WIDTH
    local H = Config.CORRIDOR_HEIGHT
    local halfW = W * 0.5

    b:Add("mFloor", MeterBox(W, 0.08, L, 0, -0.04, 0), { castShadows = false })
    b:Add("void",   BoxGeometry(W + 2.0, 0.4, L):Translate(0, -6.2, 0), { castShadows = false })

    b:Add("laneCyn", BoxGeometry(0.075, 0.02, L):Translate(-1.2, 0.014, 0), { castShadows = false })
    b:Add("laneCyn", BoxGeometry(0.075, 0.02, L):Translate( 1.2, 0.014, 0), { castShadows = false })

    b:Add("mWall", MeterBox(W + 0.6, 0.5, L, 0, H + 0.25, 0), { castShadows = false })
    b:Add("mWall", MeterBox(0.5, H, L, -halfW - 0.25,  H * 0.5, 0), { castShadows = false })
    b:Add("mWall", MeterBox(0.5, H, L,  halfW + 0.25,  H * 0.5, 0), { castShadows = false })
    b:Add("mWall", MeterBox(0.5, H, L, -halfW - 0.25, -H * 0.5, 0), { castShadows = false })
    b:Add("mWall", MeterBox(0.5, H, L,  halfW + 0.25, -H * 0.5, 0), { castShadows = false })

    for _, zOff in ipairs({ -3.0, 3.0 }) do
        b:Add("mFrame", MeterBox(0.24, 4.4, 0.26, -halfW + 0.14,  2.5, zOff), { castShadows = false })
        b:Add("mFrame", MeterBox(0.24, 4.4, 0.26,  halfW - 0.14,  2.5, zOff), { castShadows = false })
        b:Add("mFrame", MeterBox(W, 0.24, 0.26, 0,  H - 0.18, zOff), { castShadows = false })

        b:Add("mFrame", MeterBox(0.24, 4.4, 0.26, -halfW + 0.14, -2.5, zOff), { castShadows = false })
        b:Add("mFrame", MeterBox(0.24, 4.4, 0.26,  halfW - 0.14, -2.5, zOff), { castShadows = false })
        b:Add("mFrame", MeterBox(W, 0.24, 0.26, 0, -H + 0.18, zOff), { castShadows = false })
    end

    b:Add("lampM",   BoxGeometry(2.4, 0.10, 0.22):Translate(0,  H - 0.36, 0), { castShadows = false })
    b:Add("lampM",   BoxGeometry(2.4, 0.10, 0.22):Translate(0, -H + 0.36, 0), { castShadows = false })
    b:Add("laneCyn", BoxGeometry(W - 0.6, 0.08, 0.16):Translate(0, -1.6, -2.0), { castShadows = false })
    b:Add("laneCyn", BoxGeometry(W - 0.6, 0.08, 0.16):Translate(0, -3.2,  2.0), { castShadows = false })

    return b:Build()
end

-- Biome 4 (NEW): Corroded Sub-Morgue (stainless mortuary vault drawers + overturned gurney rails + sickly green light)
local function BuildMorgueSegmentProp()
    local b = PropBuilder.new()
    local L = Config.SEGMENT_LENGTH
    local W = Config.CORRIDOR_WIDTH
    local H = Config.CORRIDOR_HEIGHT
    local halfW = W * 0.5

    b:Add("morgFloor", MeterBox(W, 0.5, L, 0, -0.25, 0), { castShadows = false })
    b:Add("morgWall",  MeterBox(W + 0.6, 0.5, L, 0, H + 0.25, 0), { castShadows = false })
    b:Add("morgWall",  MeterBox(0.5, H, L, -halfW - 0.25, H * 0.5, 0), { castShadows = false })
    b:Add("morgWall",  MeterBox(0.5, H, L,  halfW + 0.25, H * 0.5, 0), { castShadows = false })

    -- Sickly green wet drainage lane guides
    b:Add("laneGrn", BoxGeometry(0.10, 0.025, L):Translate(-1.2, 0.015, 0), { castShadows = false })
    b:Add("laneGrn", BoxGeometry(0.10, 0.025, L):Translate( 1.2, 0.015, 0), { castShadows = false })

    -- Stainless steel mortuary cold-storage vault drawers along both walls (3 tiers x 3 columns!)
    for _, sideX in ipairs({ -halfW + 0.18, halfW - 0.18 }) do
        local hDir = (sideX < 0) and 0.16 or -0.16
        for _, zOff in ipairs({ -3.6, 0.0, 3.6 }) do
            for _, yRow in ipairs({ 0.72, 1.75, 2.78 }) do
                b:Add("morgWall", BoxGeometry(0.24, 0.86, 2.65):Translate(sideX, yRow, zOff), { color = Color(0.52, 0.64, 0.60), castShadows = false })
                b:Add("sMetal",   BoxGeometry(0.08, 0.08, 0.52):Translate(sideX + hDir, yRow, zOff), { castShadows = false })
            end
        end
    end

    -- Overturned medical gurney steel side frames & rusted overhead cooling ducts
    b:Add("sMetal", MeterBox(0.58, 0.92, 1.85, -halfW + 0.52, 0.46, -2.4), { castShadows = false })
    b:Add("sMetal", MeterBox(0.58, 0.74, 1.65,  halfW - 0.52, 0.37,  2.8), { castShadows = false })
    b:Add("sMetal", CylinderGeometry(0.16, 0.16, L, 8):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(-halfW + 0.6, H - 0.45, 0), { castShadows = false })
    b:Add("sMetal", CylinderGeometry(0.16, 0.16, L, 8):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate( halfW - 0.6, H - 0.45, 0), { castShadows = false })

    b:Add("lampMorg", BoxGeometry(2.2, 0.09, 0.22):Translate(0, H - 0.38, 0), { castShadows = false })
    return b:Build({ grime = { seed = 404, strength = 0.42 } })
end

-- Biome 5 (NEW): Charred Chapel (scorched gothic ribs + shattered stained glass + flaming wall candelabras & iron chains)
local function BuildChapelSegmentProp()
    local b = PropBuilder.new()
    local L = Config.SEGMENT_LENGTH
    local W = Config.CORRIDOR_WIDTH
    local H = Config.CORRIDOR_HEIGHT
    local halfW = W * 0.5

    b:Add("chapFloor", MeterBox(W, 0.5, L, 0, -0.25, 0), { castShadows = false })
    b:Add("chapWall",  MeterBox(W + 0.6, 0.5, L, 0, H + 0.25, 0), { castShadows = false })
    b:Add("chapWall",  MeterBox(0.5, H, L, -halfW - 0.25, H * 0.5, 0), { castShadows = false })
    b:Add("chapWall",  MeterBox(0.5, H, L,  halfW + 0.25, H * 0.5, 0), { castShadows = false })

    b:Add("laneEmb", BoxGeometry(0.09, 0.025, L):Translate(-1.2, 0.015, 0), { castShadows = false })
    b:Add("laneEmb", BoxGeometry(0.09, 0.025, L):Translate( 1.2, 0.015, 0), { castShadows = false })

    -- Scorched gothic stone pillars & angled cathedral arch ribs
    for _, zOff in ipairs({ -3.0, 3.0 }) do
        b:Add("chapWall", MeterBox(0.46, H, 0.46, -halfW + 0.22, H * 0.5, zOff), { castShadows = false })
        b:Add("chapWall", MeterBox(0.46, H, 0.46,  halfW - 0.22, H * 0.5, zOff), { castShadows = false })
        b:Add("chapWall", BoxGeometry(W * 0.54, 0.34, 0.42):ApplyQuaternion(Quaternion(22, Vector3.FORWARD)):Translate(-halfW * 0.46, H - 0.65, zOff), { castShadows = false })
        b:Add("chapWall", BoxGeometry(W * 0.54, 0.34, 0.42):ApplyQuaternion(Quaternion(-22, Vector3.FORWARD)):Translate( halfW * 0.46, H - 0.65, zOff), { castShadows = false })
    end

    -- Shattered glowing crimson-amber stained glass lancet windows on both walls!
    for _, sideX in ipairs({ -halfW + 0.04, halfW - 0.04 }) do
        b:Add("stained", BoxGeometry(0.06, 2.65, 1.35):Translate(sideX, 2.75, 0.0), { castShadows = false })
        -- Wall iron candelabra torches
        local tX = (sideX < 0) and (-halfW + 0.42) or (halfW - 0.42)
        b:Add("sMetal", CylinderGeometry(0.05, 0.07, 1.15, 6):Translate(tX, 1.05, -2.6), { castShadows = false })
        b:Add("lampChap", SphereGeometry(0.14, 7, 6):Translate(tX, 1.72, -2.6), { castShadows = false })
        b:Add("sMetal", CylinderGeometry(0.05, 0.07, 1.15, 6):Translate(tX, 1.05,  2.6), { castShadows = false })
        b:Add("lampChap", SphereGeometry(0.14, 7, 6):Translate(tX, 1.72,  2.6), { castShadows = false })
    end

    -- Hanging rusted iron cathedral chains from ceiling
    for _, cx in ipairs({ -3.35, 3.35 }) do
        b:Add("sMetal", CylinderGeometry(0.03, 0.03, 2.4, 5):Translate(cx, H - 1.25, (cx < 0) and -1.6 or 1.6), { castShadows = false })
    end
    b:Add("lampChap", BoxGeometry(1.6, 0.10, 0.24):Translate(0, H - 0.44, 0), { castShadows = false })

    return b:Build({ grime = { seed = 505, strength = 0.55 } })
end

-- Biome 6 (NEW): Abyssal Bio-Lab (cracked towering glass specimen bio-tanks with shadows + wet electrified deck + red alarm beacons!)
local function BuildLabSegmentProp()
    local b = PropBuilder.new()
    local L = Config.SEGMENT_LENGTH
    local W = Config.CORRIDOR_WIDTH
    local H = Config.CORRIDOR_HEIGHT
    local halfW = W * 0.5

    b:Add("labFloor", MeterBox(W, 0.5, L, 0, -0.25, 0), { castShadows = false })
    b:Add("labWall",  MeterBox(W + 0.6, 0.5, L, 0, H + 0.25, 0), { castShadows = false })
    b:Add("labWall",  MeterBox(0.5, H, L, -halfW - 0.25, H * 0.5, 0), { castShadows = false })
    b:Add("labWall",  MeterBox(0.5, H, L,  halfW + 0.25, H * 0.5, 0), { castShadows = false })

    b:Add("laneCyn", BoxGeometry(0.09, 0.025, L):Translate(-1.2, 0.015, 0), { castShadows = false })
    b:Add("laneCyn", BoxGeometry(0.09, 0.025, L):Translate( 1.2, 0.015, 0), { castShadows = false })

    -- Towering cracked bio-containment specimen pods along both sides with shadowed specimens floating inside!
    for _, sideX in ipairs({ -halfW + 0.56, halfW - 0.56 }) do
        for _, zOff in ipairs({ -3.0, 3.0 }) do
            b:Add("sMetal",   CylinderGeometry(0.52, 0.56, 0.34, 10):Translate(sideX, 0.17, zOff), { castShadows = false })
            b:Add("sMetal",   CylinderGeometry(0.52, 0.52, 0.34, 10):Translate(sideX, 3.65, zOff), { castShadows = false })
            b:Add("bioGlass", CylinderGeometry(0.46, 0.46, 3.15, 10):Translate(sideX, 1.92, zOff), { castShadows = false })
            -- Dark suspended silhouette inside the specimen pod!
            b:Add("void",     CapsuleGeometry(0.18, 1.35, 6, 8):Translate(sideX, 1.95, zOff), { castShadows = false })
            b:Add("void",     SphereGeometry(0.22, 7, 6):Translate(sideX, 2.75, zOff), { castShadows = false })
        end
    end

    -- Overhead submarine bulkhead ribs + dual blue lab tube & red breach alarm beacon!
    for _, zOff in ipairs({ -5.5, 0.0, 5.5 }) do
        b:Add("labWall", MeterBox(W, 0.34, 0.34, 0, H - 0.22, zOff), { castShadows = false })
    end
    b:Add("lampLab",  BoxGeometry(2.1, 0.09, 0.22):Translate(0, H - 0.42, -2.2), { castShadows = false })
    b:Add("alarmRed", BoxGeometry(0.55, 0.14, 0.24):Translate(0, H - 0.42,  2.2), { castShadows = false })

    return b:Build({ grime = { seed = 606, strength = 0.35 } })
end

-- Collectible Lore Item: Glowing Experiment Cassette Tape / Torn Diary!
local function BuildTapeProp()
    local b = PropBuilder.new()
    local bodyCol  = Color(0.14, 0.12, 0.22)
    local labelCol = Color(0.88, 0.56, 0.96)
    b:Add("matte",      BoxGeometry(0.56, 0.36, 0.11), { color = bodyCol })
    b:Add("glowViolet", BoxGeometry(0.46, 0.14, 0.12):Translate(0, 0.06, 0), { color = labelCol })
    b:Add("glowGold",   CylinderGeometry(0.06, 0.06, 0.13, 8):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate(-0.13, -0.05, 0), { color = Color(1.0, 0.85, 0.35) })
    b:Add("glowGold",   CylinderGeometry(0.06, 0.06, 0.13, 8):ApplyQuaternion(Quaternion(90, Vector3.RIGHT)):Translate( 0.13, -0.05, 0), { color = Color(1.0, 0.85, 0.35) })
    return b:Build()
end

-- Dynamic Event Hazard: Blood Hand Lane Lockdown (巨型血手封路!)
local function BuildBloodHandLockProp()
    local b = PropBuilder.new()
    local clawCol = Color(0.14, 0.03, 0.05)
    local veinCol = Color(0.85, 0.10, 0.14)
    b:Add("blood",   BoxGeometry(2.15, 0.12, 2.20):Translate(0, 0.06, 0))
    b:Add("flesh",   SphereGeometry(0.52, 10, 8):Scale(1.3, 0.8, 0.8):Translate(0, 0.45, 0), { color = clawCol })
    for i = -2, 2 do
        local xOff = i * 0.36
        local h = 1.95 - math.abs(i) * 0.22
        b:Add("flesh",   CapsuleGeometry(0.12, h, 6, 8):ApplyQuaternion(Quaternion(i * 7, Vector3.FORWARD)):Translate(xOff, h * 0.55 + 0.3, 0), { color = clawCol })
        b:Add("glowRed", ConeGeometry(0.11, 0.36, 5):Translate(xOff * 1.08, h + 0.52, 0.08), { color = veinCol })
    end
    return b:Build()
end

-- ============================================================================
-- 7. IMMERSIVE DYNAMIC TITLE SCREEN STAGE & LURKING CORNER MONSTER
-- ============================================================================

-- Claustrophobic decaying morgue/corridor corner with recessed pitch-black doorway!
local function BuildTitleStageRoomProp()
    local b = PropBuilder.new()
    -- Wet cracked cold concrete floor & heavy ceiling
    b:Add("sFloor", MeterBox(7.2, 0.4, 11.0, 0, -0.20, 1.5), { castShadows = false })
    b:Add("sWall",  MeterBox(7.6, 0.4, 11.0, 0,  4.25, 1.5), { castShadows = false })
    -- Left & right decaying wet brick walls
    b:Add("sWall",  MeterBox(0.45, 4.4, 11.0, -3.2, 2.1, 1.5), { castShadows = false })
    b:Add("sWall",  MeterBox(0.45, 4.4, 11.0,  3.2, 2.1, 1.5), { castShadows = false })
    -- Back wall with DEEP RECESSED DARK DOORWAY on the right-rear (x = +0.55..+2.25) where monster lurks!
    b:Add("sWall",  MeterBox(3.9, 4.4, 0.45, -1.40, 2.1, 3.6), { castShadows = true })  -- Left section of back wall
    b:Add("sWall",  MeterBox(1.1, 4.4, 0.45,  2.80, 2.1, 3.6), { castShadows = true })  -- Far right section
    b:Add("sWall",  MeterBox(2.2, 1.35, 0.45, 1.40, 3.65, 3.6), { castShadows = true }) -- Doorway lintel
    -- Hollow pitch-black abyssal alcove behind the open doorway (z = 3.7..5.7) so monster stands INSIDE it!
    b:Add("void",   BoxGeometry(4.2, 4.4, 0.25):Translate(1.40, 2.1, 5.75), { castShadows = false }) -- Deep back wall
    b:Add("void",   BoxGeometry(0.25, 4.4, 2.4):Translate(0.35, 2.1, 4.70), { castShadows = false }) -- Left inner alcove wall
    b:Add("void",   BoxGeometry(0.25, 4.4, 2.4):Translate(2.55, 2.1, 4.70), { castShadows = false }) -- Right inner alcove wall
    b:Add("void",   BoxGeometry(2.6, 0.25, 2.4):Translate(1.40, 4.1, 4.70), { castShadows = false }) -- Inner alcove ceiling
    b:Add("void",   BoxGeometry(2.6, 0.20, 2.4):Translate(1.40, -0.05, 4.70), { castShadows = false }) -- Inner dark floor

    -- Heavy rusted iron doorway frame (the vertical edge at x = 0.56 where monster's hand grips!)
    b:Add("sMetal", MeterBox(0.18, 3.05, 0.54, 0.56, 1.52, 3.58), { castShadows = true })
    b:Add("sMetal", MeterBox(0.18, 3.05, 0.54, 2.24, 1.52, 3.58), { castShadows = true })
    b:Add("sMetal", MeterBox(1.88, 0.20, 0.54, 1.40, 3.02, 3.58), { castShadows = true })
    -- Half-ajar rusted iron door swung deep open to the right so the pitch-black doorway gap stays wide open!
    b:Push(Vector3(2.22, 1.48, 3.85), Quaternion(74, Vector3.UP))
    b:Add("sMetal", MeterBox(1.45, 2.92, 0.08, -0.72, 0, 0), { castShadows = false })
    b:Pop()

    -- Industrial grime details: wall structural pillars, exposed vertical/horizontal rusted pipes, dark blood puddle
    b:Add("sMetal", MeterBox(0.28, 4.2, 0.30, -2.95, 2.1, 1.2), { castShadows = true })
    b:Add("sMetal", MeterBox(0.28, 4.2, 0.30,  2.95, 2.1, 1.2), { castShadows = true })
    b:Add("sMetal", MeterBox(6.4,  0.26, 0.30, 0, 3.92, 1.2), { castShadows = false })
    b:Add("sMetal", CylinderGeometry(0.065, 0.065, 4.2, 8):Translate(-2.72, 2.1, 2.95), { castShadows = true })
    b:Add("sMetal", CylinderGeometry(0.045, 0.045, 4.2, 8):Translate(-2.52, 2.1, 3.02), { castShadows = true })
    b:Add("sMetal", BoxGeometry(6.0, 0.12, 0.12):Translate(0, 3.55, 3.30), { castShadows = false })
    -- Dark wet blood trail & dried wall drips near the shadowed doorway!
    b:Add("driedBlood", BoxGeometry(1.15, 0.02, 1.45):Translate(1.15, 0.012, 2.95), { castShadows = false })
    b:Add("driedBlood", BoxGeometry(0.14, 1.85, 0.04):Translate(-1.25, 1.4, 3.36), { castShadows = false })
    b:Add("driedBlood", BoxGeometry(0.09, 1.15, 0.04):Translate(-1.02, 1.0, 3.36), { castShadows = false })
    -- Hanging overhead rusted metal lamp housing
    b:Add("sMetal", BoxGeometry(1.35, 0.12, 0.24):Translate(-0.2, 3.88, 0.9), { castShadows = false })
    b:Add("lampS",  BoxGeometry(1.20, 0.06, 0.14):Translate(-0.2, 3.80, 0.9), { castShadows = false })

    return b:Build({ grime = { seed = 207, strength = 0.55 } })
end

-- Pitch-black lurking monster silhouette + ONLY its eerie glowing eyes visible in the dark!
local function BuildTitleLurkerProp()
    local b = PropBuilder.new()
    b:Bone("root")
    -- Eyes placed cleanly IN FRONT of the shadowed head silhouette so they pierce the pitch-black doorway!
    b:Bone("eyes", "root", Vector3(0, 1.88, 0.40))

    -- Huge shadowy silhouette completely merged into pitch-black doorway darkness
    b:Add("void", SphereGeometry(0.58, 12, 10):Scale(1.15, 1.25, 0.72):Translate(0, 1.32, -0.18), { bone = "root", castShadows = false })
    b:Add("void", SphereGeometry(0.28, 10, 8):Translate(0, 1.88, -0.02), { bone = "root", castShadows = false })

    -- Two eerie faintly-glowing pinpoint predator eyes piercing the pitch-black doorway abyss!
    b:PushBone("eyes")
    b:Add("lurkerEye", SphereGeometry(0.042, 8, 6):Scale(1.45, 0.62, 0.65):Translate(-0.095, 0.014, 0), { color = Color(1.0, 0.26, 0.18), bone = "eyes", castShadows = false })
    b:Add("lurkerEye", SphereGeometry(0.036, 8, 6):Scale(1.45, 0.62, 0.65):Translate( 0.095, -0.006, 0), { color = Color(1.0, 0.26, 0.18), bone = "eyes", castShadows = false })
    b:Pop()

    return b:Build()
end

-- Gnarled 5-fingered monster claw hand emerging from behind the doorframe to grip its outer edge!
local function BuildTitleLurkerHandProp()
    local b = PropBuilder.new()
    b:Bone("wrist")
    b:Bone("f1", "wrist", Vector3(-0.04,  0.13, -0.06))
    b:Bone("f2", "wrist", Vector3(-0.05,  0.05, -0.08))
    b:Bone("f3", "wrist", Vector3(-0.05, -0.03, -0.08))
    b:Bone("f4", "wrist", Vector3(-0.04, -0.11, -0.06))
    b:Bone("f5", "wrist", Vector3(-0.01, -0.19, -0.03))

    local shadowSkin = Color(0.08, 0.09, 0.12) -- Wrist fades seamlessly into pitch-black doorway!
    local palmCol    = Color(0.32, 0.34, 0.40) -- Cold corpse-pale knuckles catching rim light
    local fingerCol  = Color(0.42, 0.44, 0.50)
    local nailCol    = Color(0.18, 0.05, 0.06)

    -- Wrist recedes BACK (+Z) into the pitch-black doorway interior (never floating across air!)
    b:Add("lurkerHand", CapsuleGeometry(0.062, 0.34, 6, 8):ApplyQuaternion(Quaternion(78, Vector3.RIGHT)):Translate(0.08, -0.02, 0.22), { color = shadowSkin, bone = "wrist" })
    b:Add("lurkerHand", SphereGeometry(0.105, 10, 8):Scale(0.75, 1.38, 0.85):Translate(0.02, -0.01, 0.02), { color = palmCol, bone = "wrist" })

    -- 5 organic crooked talons curling tightly AROUND the front rim of the doorframe!
    local fingerSpecs = {
        { name = "f1", len = 0.24, thick = 0.019, splay =  22 },
        { name = "f2", len = 0.31, thick = 0.021, splay =   8 },
        { name = "f3", len = 0.35, thick = 0.022, splay =  -2 },
        { name = "f4", len = 0.29, thick = 0.020, splay = -14 },
        { name = "f5", len = 0.22, thick = 0.021, splay = -28 },
    }
    for _, f in ipairs(fingerSpecs) do
        b:PushBone(f.name)
        -- First phalanx curving out over doorframe lip
        b:Add("lurkerHand", CapsuleGeometry(f.thick, f.len * 0.52, 5, 6):ApplyQuaternion(Quaternion(90 + f.splay * 0.5, Vector3.FORWARD)):Translate(-f.len * 0.24, f.splay * 0.0014, -0.03), { color = fingerCol, bone = f.name })
        -- Knuckle bulge
        b:Add("lurkerHand", SphereGeometry(f.thick * 1.15, 6, 6):Translate(-f.len * 0.45, f.splay * 0.0022, -0.055), { color = palmCol, bone = f.name })
        -- Crooked gripping distal claw curving down into frame
        b:Add("lurkerHand", CapsuleGeometry(f.thick * 0.78, f.len * 0.44, 5, 6):ApplyQuaternion(Quaternion(52, Vector3.RIGHT)):Translate(-f.len * 0.52, f.splay * 0.0024 - 0.018, -0.12), { color = fingerCol, bone = f.name })
        -- Sharp dark talon
        b:Add("matte", ConeGeometry(f.thick * 0.65, 0.085, 5):ApplyQuaternion(Quaternion(-115, Vector3.RIGHT)):Translate(-f.len * 0.55, f.splay * 0.0024 - 0.032, -0.20), { color = nailCol, bone = f.name })
        b:Pop()
    end

    return b:Build({ grime = { seed = 303, strength = 0.58 } })
end

-- ============================================================================
-- Public API
-- ============================================================================

function Props.Init()
    built_.survivor_male   = BuildSurvivorProp()
    built_.survivor_female = BuildSurvivorFemaleProp()
    built_.survivor        = built_.survivor_male
    built_.amalgam         = BuildFleshAmalgamProp()
    built_.guillotineHigh = BuildGuillotineHighProp()
    built_.barricade      = BuildBarricadeProp()
    built_.bloodPit       = BuildBloodPitProp()
    built_.zombie         = BuildCrawlingZombieProp()
    built_.noose          = BuildHangingNooseProp()
    built_.pill           = BuildPillBottleProp()
    built_.talisman       = BuildTalismanProp()
    built_.battery        = BuildBatteryProp()
    built_.tape           = BuildTapeProp()
    built_.bloodHandLock  = BuildBloodHandLockProp()
    built_.doll           = BuildWatchingDollProp()
    built_.meatHook       = BuildMeatHookProp()
    built_.mirrorGhost    = BuildMirrorGhostProp()
    built_.riftArch       = BuildRiftArchProp()

    -- Single-batch merged corridor segments for ALL 6 Horror Biomes!
    built_.slaughterSeg   = BuildSlaughterSegmentProp()
    built_.puppetSeg      = BuildPuppetSegmentProp()
    built_.mirrorSeg      = BuildMirrorSegmentProp()
    built_.morgueSeg      = BuildMorgueSegmentProp()
    built_.chapelSeg      = BuildChapelSegmentProp()
    built_.labSeg         = BuildLabSegmentProp()

    -- Immersive Dynamic Title Screen Diorama & Lurking Corner Monster
    built_.titleStageRoom  = BuildTitleStageRoomProp()
    built_.titleLurker     = BuildTitleLurkerProp()
    built_.titleLurkerHand = BuildTitleLurkerHandProp()
end

---@return table<string, Material>
local function StandardMaterialMap()
    return {
        matte      = Materials.Get("vertexMatte"),
        skin       = Materials.Get("vertexSkin"),
        flesh      = Materials.Get("vertexFlesh"),
        metal      = Materials.Get("vertexMetal"),
        rust       = Materials.Get("vertexRust"),
        wood       = Materials.Get("vertexWood"),
        porcelain  = Materials.Get("vertexPorcelain"),
        glowRed    = Materials.Get("vertexGlowRed"),
        glowCyan   = Materials.Get("vertexGlowCyan"),
        glowGold   = Materials.Get("vertexGlowGold"),
        glowGreen  = Materials.Get("vertexGlowGreen"),
        glowZombie = Materials.Get("vertexGlowZombie"),
        glowViolet = Materials.Get("vertexGlowViolet"),
        blood      = Materials.Get("bloodFluid"),
        driedBlood = Materials.Get("driedBlood"),
        ghost      = Materials.Get("mirrorGhost"),
        -- Merged 6-biome architecture materials
        sFloor     = Materials.Get("slaughterFloor"),
        sWall      = Materials.Get("slaughterWall"),
        sMetal     = Materials.Get("slaughterMetal"),
        pFloor     = Materials.Get("puppetFloor"),
        pWall      = Materials.Get("puppetWall"),
        mFloor     = Materials.Get("mirrorFloor"),
        mWall      = Materials.Get("mirrorWall"),
        mFrame     = Materials.Get("mirrorFrame"),
        morgFloor  = Materials.Get("morgueFloor"),
        morgWall   = Materials.Get("morgueWall"),
        chapFloor  = Materials.Get("chapelFloor"),
        chapWall   = Materials.Get("chapelWall"),
        stained    = Materials.Get("stainedGlass"),
        labFloor   = Materials.Get("labFloor"),
        labWall    = Materials.Get("labWall"),
        bioGlass   = Materials.Get("bioTankGlass"),
        laneRed    = Materials.Get("laneLineRed"),
        laneAmb    = Materials.Get("laneLineAmber"),
        laneCyn    = Materials.Get("laneLineCyan"),
        laneGrn    = Materials.Get("laneLineGreen"),
        laneEmb    = Materials.Get("laneLineEmber"),
        lampS      = Materials.Get("lampSlaughter"),
        lampP      = Materials.Get("lampPuppet"),
        lampM      = Materials.Get("lampMirror"),
        lampMorg   = Materials.Get("lampMorgue"),
        lampChap   = Materials.Get("lampChapel"),
        lampLab    = Materials.Get("lampLab"),
        alarmRed   = Materials.Get("alarmRed"),
        void       = Materials.Get("blackVoid"),
        -- Title lurking monster materials
        lurkerVoid = Materials.Get("lurkerVoid"),
        lurkerHand = Materials.Get("lurkerHand"),
        lurkerEye  = Materials.Get("lurkerEye"),
    }
end

---@return table<string, Material>
local function HallucinationMaterialMap()
    local h = Materials.Get("hallucination")
    return {
        matte      = h, skin = h, flesh = h, metal = h, rust = h, wood = h,
        porcelain  = h, glowRed = h, glowCyan = h, glowGold = h, glowGreen = h,
        glowZombie = h, blood = h, driedBlood = h, ghost = h,
    }
end

---@return table<string, Material>
local function MirrorReflectionMaterialMap()
    local mp = Materials.Get("mirrorPlayer")
    return {
        matte      = mp, skin = mp, flesh = mp, metal = mp, rust = mp, wood = mp,
        porcelain  = mp, glowRed = Materials.Get("vertexGlowRed"),
        glowCyan   = Materials.Get("vertexGlowCyan"),
        glowGold   = mp, glowGreen = mp, glowZombie = mp, blood = mp,
        ghost      = Materials.Get("mirrorGhost"),
    }
end

---@param node Node
---@param propName string
---@param mode? string "standard" | "hallucination" | "mirror"
function Props.Attach(node, propName, mode)
    local prop = built_[propName]
    if prop == nil then
        print("[Props] ERROR: unknown prop " .. tostring(propName))
        return nil
    end
    local matMap
    if mode == "hallucination" then
        matMap = HallucinationMaterialMap()
    elseif mode == "mirror" then
        matMap = MirrorReflectionMaterialMap()
    else
        matMap = StandardMaterialMap()
    end
    return PropBuilder.Attach(node, prop, matMap)
end

return Props
