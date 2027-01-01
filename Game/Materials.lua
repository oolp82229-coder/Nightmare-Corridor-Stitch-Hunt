-- ============================================================================
-- Game/Materials.lua - Cinematic 6-Biome Horror PBR & Wet Specular Library
-- Biomes:
--   1. Slaughterhouse (wet concrete/brick + arterial crimson)
--   2. Puppet House (aged walnut timber + gothic shadows)
--   3. Mirror Corridor (abyssal reflective glass + icy blue)
--   4. Corroded Sub-Morgue (sickly green tiled floor + stainless morgue vaults)
--   5. Charred Chapel (scorched ash stone + shattered stained glass + embers)
--   6. Abyssal Bio-Lab (deep sea alloy + glowing specimen tanks + wet electrified floor)
-- ============================================================================

local TextureBaker = require("urhox-libs/Rendering/TextureBaker")

local Materials = {}

---@type table<string, Material>
local cache_ = {}

---@param color Color
---@param roughness number
---@param metallic number
---@param emission? Vector3
---@param pulseSpeed? number
---@param pulseAmount? number
---@return Material
local function MakeVertexPBR(color, roughness, metallic, emission, pulseSpeed, pulseAmount)
    local mat = Material:new()
    if mat:SetSurfaceShader("Shaders/BLGL/VertexPBR.shader") then
        mat:SetShaderParameter("base_color", Variant(color))
        mat:SetShaderParameter("roughness_value", Variant(roughness))
        mat:SetShaderParameter("metallic_value", Variant(metallic))
        mat:SetShaderParameter("emission_color", Variant(emission or Vector3(0.0, 0.0, 0.0)))
        mat:SetShaderParameter("pulse_speed", Variant(pulseSpeed or 0.0))
        mat:SetShaderParameter("pulse_amount", Variant(pulseAmount or 0.0))
        return mat
    end
    mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
    mat:SetShaderParameter("MatDiffColor", Variant(color))
    mat:SetShaderParameter("Roughness", Variant(roughness))
    mat:SetShaderParameter("Metallic", Variant(metallic))
    return mat
end

---@param preset string
---@param opts table
---@param fallbackColor Color
---@param fallbackRough number
---@param fallbackMetal number
---@return Material
local function MakeBaked(preset, opts, fallbackColor, fallbackRough, fallbackMetal)
    local ok, mat = pcall(TextureBaker.CreateMaterial, preset, opts)
    if ok and mat ~= nil then
        return mat
    end
    return MakeVertexPBR(fallbackColor, fallbackRough, fallbackMetal)
end

---@param color Color
---@param emission Color
---@return Material
local function MakeGlow(color, emission)
    local mat = Material:new()
    mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
    mat:SetShaderParameter("MatDiffColor", Variant(color))
    mat:SetShaderParameter("Metallic", Variant(0.1))
    mat:SetShaderParameter("Roughness", Variant(0.16))
    mat:SetShaderParameter("MatEmissiveColor", Variant(emission))
    return mat
end

---@param color Color
---@return Material
local function MakeUnlit(color)
    local mat = Material:new()
    mat:SetTechnique(0, cache:GetResource("Technique", "Techniques/NoTextureUnlit.xml"))
    mat:SetShaderParameter("MatDiffColor", Variant(color))
    return mat
end

function Materials.Init()
    -- Sculpted character/monster/obstacle vertex-colored PBR materials
    cache_.vertexMatte     = MakeVertexPBR(Color(0.95, 0.96, 1.0, 1.0), 0.74, 0.0)
    cache_.vertexSkin      = MakeVertexPBR(Color(1.0, 0.96, 0.94, 1.0), 0.44, 0.0)
    cache_.vertexFlesh     = MakeVertexPBR(Color(0.94, 0.86, 0.86, 1.0), 0.24, 0.06, Vector3(0.06, 0.008, 0.01), 3.4, 0.35)
    cache_.vertexMetal     = MakeVertexPBR(Color(0.94, 0.97, 1.0, 1.0), 0.22, 0.90)
    cache_.vertexRust      = MakeVertexPBR(Color(0.90, 0.88, 0.88, 1.0), 0.60, 0.64)
    cache_.vertexWood      = MakeVertexPBR(Color(0.92, 0.90, 0.92, 1.0), 0.68, 0.02)
    cache_.vertexPorcelain = MakeVertexPBR(Color(0.96, 0.97, 1.0, 1.0), 0.16, 0.03)
    cache_.vertexGlowRed   = MakeVertexPBR(Color(1.0, 0.16, 0.18, 1.0), 0.2, 0.0, Vector3(3.4, 0.22, 0.18), 5.0, 0.35)
    cache_.vertexGlowCyan  = MakeVertexPBR(Color(0.35, 0.92, 1.0, 1.0), 0.15, 0.1, Vector3(0.55, 2.4, 3.0), 4.0, 0.28)
    cache_.vertexGlowGold  = MakeVertexPBR(Color(1.0, 0.80, 0.32, 1.0), 0.2, 0.2, Vector3(2.5, 1.65, 0.35), 3.8, 0.25)
    cache_.vertexGlowGreen = MakeVertexPBR(Color(0.28, 0.98, 0.62, 1.0), 0.2, 0.0, Vector3(0.35, 2.4, 1.15), 4.2, 0.25)
    cache_.vertexGlowZombie = MakeVertexPBR(Color(0.75, 0.98, 0.25, 1.0), 0.2, 0.0, Vector3(1.5, 2.5, 0.28), 6.0, 0.3)
    cache_.vertexGlowViolet = MakeVertexPBR(Color(0.88, 0.45, 1.0, 1.0), 0.18, 0.25, Vector3(2.4, 0.72, 3.2), 4.5, 0.32)

    -- ========================================================================
    -- Biome 1: Wet Morgue Slaughterhouse (enhanced wet specular floor sheen!)
    -- ========================================================================
    cache_.slaughterFloor = MakeBaked("concrete_dirty", {
        color = Color(0.28, 0.32, 0.38),
        roughnessScale = 0.26, -- Glistening wet specular reflection under flashlight!
        normalScale = 1.65,
        vertexColor = true,
        macro = { grime = 0.82, frequency = 0.24, roughness = 0.24 },
    }, Color(0.20, 0.24, 0.28, 1.0), 0.22, 0.12)

    cache_.slaughterWall = MakeBaked("brick", {
        color = Color(0.30, 0.31, 0.37),
        roughnessScale = 0.52,
        normalScale = 1.75,
        vertexColor = true,
        macro = { grime = 0.80, frequency = 0.20, roughness = 0.25 },
    }, Color(0.22, 0.23, 0.28, 1.0), 0.44, 0.04)

    cache_.slaughterMetal = MakeBaked("steel_rust", {
        color = Color(0.48, 0.50, 0.56),
        roughnessScale = 0.64,
        normalScale = 1.45,
        vertexColor = true,
        macro = false,
    }, Color(0.28, 0.30, 0.34, 1.0), 0.48, 0.80)

    -- ========================================================================
    -- Biome 2: Watching Puppet House
    -- ========================================================================
    cache_.puppetFloor = MakeBaked("wood_dark", {
        color = Color(0.34, 0.31, 0.35),
        roughnessScale = 0.44, -- Waxed dusty specular plank reflections!
        normalScale = 1.55,
        vertexColor = true,
        macro = { grime = 0.68, frequency = 0.22 },
    }, Color(0.24, 0.22, 0.25, 1.0), 0.38, 0.0)

    cache_.puppetWall = MakeBaked("wood_pallet", {
        color = Color(0.28, 0.24, 0.31),
        roughnessScale = 0.70,
        normalScale = 1.55,
        vertexColor = true,
        macro = { grime = 0.66, frequency = 0.20 },
    }, Color(0.20, 0.18, 0.24, 1.0), 0.60, 0.0)

    -- ========================================================================
    -- Biome 3: Endless Mirror Corridor
    -- ========================================================================
    cache_.mirrorWall = MakeBaked("anodized_black", {
        color = Color(0.26, 0.38, 0.54),
        roughnessScale = 0.30,
        normalScale = 1.30,
        vertexColor = true,
        macro = { grime = 0.32, frequency = 0.18 },
    }, Color(0.10, 0.16, 0.24, 1.0), 0.18, 0.74)

    cache_.mirrorFrame = MakeBaked("steel_bare", {
        color = Color(0.56, 0.68, 0.82),
        roughnessScale = 0.20,
        vertexColor = true,
        macro = false,
    }, Color(0.45, 0.56, 0.70, 1.0), 0.14, 0.94)

    local mirrorFloor = Material:new()
    if mirrorFloor:SetSurfaceShader("Shaders/BLGL/MirrorFloor.shader") then
        cache_.mirrorFloor = mirrorFloor
    else
        mirrorFloor:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
        mirrorFloor:SetShaderParameter("MatDiffColor", Variant(Color(0.04, 0.08, 0.14, 0.34)))
        mirrorFloor:SetShaderParameter("Roughness", Variant(0.04))
        mirrorFloor:SetShaderParameter("Metallic", Variant(0.78))
        cache_.mirrorFloor = mirrorFloor
    end

    -- ========================================================================
    -- Biome 4 (NEW): Corroded Sub-Morgue (sickly green damp tile + stainless cold vaults!)
    -- ========================================================================
    cache_.morgueFloor = MakeBaked("concrete_dirty", {
        color = Color(0.22, 0.36, 0.30),
        roughnessScale = 0.22, -- Super wet embalming fluid floor sheen!
        normalScale = 1.50,
        vertexColor = true,
        macro = { grime = 0.72, frequency = 0.26 },
    }, Color(0.18, 0.30, 0.26, 1.0), 0.20, 0.15)

    cache_.morgueWall = MakeBaked("steel_bare", {
        color = Color(0.32, 0.44, 0.40),
        roughnessScale = 0.34,
        normalScale = 1.35,
        vertexColor = true,
        macro = { grime = 0.65, frequency = 0.22 },
    }, Color(0.26, 0.36, 0.34, 1.0), 0.30, 0.85)

    cache_.lampMorgue    = MakeGlow(Color(0.48, 0.96, 0.74, 1.0), Color(0.85, 2.55, 1.65))
    cache_.laneLineGreen = MakeGlow(Color(0.14, 0.62, 0.42, 1.0), Color(0.14, 0.56, 0.38))

    -- ========================================================================
    -- Biome 5 (NEW): Charred Chapel (scorched ash stone + glowing stained glass + embers!)
    -- ========================================================================
    cache_.chapelFloor = MakeBaked("brick", {
        color = Color(0.26, 0.20, 0.22),
        roughnessScale = 0.38,
        normalScale = 1.75,
        vertexColor = true,
        macro = { grime = 0.86, frequency = 0.22 },
    }, Color(0.20, 0.16, 0.18, 1.0), 0.36, 0.05)

    cache_.chapelWall = MakeBaked("concrete_dirty", {
        color = Color(0.22, 0.18, 0.20),
        roughnessScale = 0.64,
        normalScale = 1.80,
        vertexColor = true,
        macro = { grime = 0.88, frequency = 0.18 },
    }, Color(0.16, 0.14, 0.16, 1.0), 0.60, 0.04)

    cache_.stainedGlass  = MakeGlow(Color(0.86, 0.24, 0.18, 1.0), Color(1.65, 0.46, 0.22))
    cache_.lampChapel    = MakeGlow(Color(1.0, 0.56, 0.24, 1.0),  Color(2.60, 1.05, 0.30))
    cache_.laneLineEmber = MakeGlow(Color(0.76, 0.24, 0.10, 1.0), Color(0.72, 0.22, 0.08))

    -- ========================================================================
    -- Biome 6 (NEW): Abyssal Bio-Lab (electrified wet alloy + glowing glass bio-tanks!)
    -- ========================================================================
    cache_.labFloor = MakeBaked("anodized_black", {
        color = Color(0.16, 0.28, 0.42),
        roughnessScale = 0.16, -- Mirror-wet electrified puddle floor!
        normalScale = 1.40,
        vertexColor = true,
        macro = { grime = 0.48, frequency = 0.24 },
    }, Color(0.12, 0.22, 0.36, 1.0), 0.14, 0.78)

    cache_.labWall = MakeBaked("steel_rust", {
        color = Color(0.22, 0.34, 0.48),
        roughnessScale = 0.38,
        normalScale = 1.45,
        vertexColor = true,
        macro = { grime = 0.56, frequency = 0.20 },
    }, Color(0.18, 0.28, 0.42, 1.0), 0.36, 0.82)

    local bioGlass = Material:new()
    bioGlass:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    bioGlass:SetShaderParameter("MatDiffColor", Variant(Color(0.18, 0.68, 0.92, 0.36)))
    bioGlass:SetShaderParameter("MatEmissiveColor", Variant(Color(0.14, 0.56, 0.82)))
    bioGlass:SetShaderParameter("Roughness", Variant(0.08))
    cache_.bioTankGlass = bioGlass

    cache_.lampLab       = MakeGlow(Color(0.28, 0.74, 1.0, 1.0), Color(0.60, 1.90, 2.95))
    cache_.alarmRed      = MakeGlow(Color(1.0, 0.12, 0.16, 1.0), Color(3.20, 0.20, 0.24))

    -- Mirror reflection ghost & reflected player
    local ghostMat = Material:new()
    ghostMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    ghostMat:SetShaderParameter("MatDiffColor", Variant(Color(0.72, 0.86, 1.0, 0.74)))
    ghostMat:SetShaderParameter("MatEmissiveColor", Variant(Color(0.38, 0.64, 0.90)))
    ghostMat:SetShaderParameter("Roughness", Variant(0.24))
    cache_.mirrorGhost = ghostMat

    local mirrorPlayer = Material:new()
    mirrorPlayer:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    mirrorPlayer:SetShaderParameter("MatDiffColor", Variant(Color(0.28, 0.38, 0.52, 0.68)))
    mirrorPlayer:SetShaderParameter("MatEmissiveColor", Variant(Color(0.06, 0.11, 0.18)))
    mirrorPlayer:SetShaderParameter("Roughness", Variant(0.36))
    cache_.mirrorPlayer = mirrorPlayer

    -- Special Horror Shaders & Dynamic Event Props
    local bloodMat = Material:new()
    if bloodMat:SetSurfaceShader("Shaders/BLGL/BloodFluid.shader") then
        cache_.bloodFluid = bloodMat
    else
        cache_.bloodFluid = MakeGlow(Color(0.34, 0.015, 0.02, 1.0), Color(0.22, 0.01, 0.012))
    end

    local driedBlood = Material:new()
    driedBlood:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
    driedBlood:SetShaderParameter("MatDiffColor", Variant(Color(0.22, 0.015, 0.02, 1.0)))
    driedBlood:SetShaderParameter("Metallic", Variant(0.08))
    driedBlood:SetShaderParameter("Roughness", Variant(0.11))
    cache_.driedBlood = driedBlood

    local hallMat = Material:new()
    if hallMat:SetSurfaceShader("Shaders/BLGL/Hallucination.shader") then
        cache_.hallucination = hallMat
    else
        hallMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
        hallMat:SetShaderParameter("MatDiffColor", Variant(Color(0.75, 0.18, 0.45, 0.52)))
        hallMat:SetShaderParameter("MatEmissiveColor", Variant(Color(0.65, 0.14, 0.40)))
        cache_.hallucination = hallMat
    end

    local portalMat = Material:new()
    if portalMat:SetSurfaceShader("Shaders/BLGL/RiftPortal.shader") then
        cache_.riftPortal = portalMat
    else
        portalMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
        portalMat:SetShaderParameter("MatDiffColor", Variant(Color(0.75, 0.14, 0.35, 0.85)))
        portalMat:SetShaderParameter("MatEmissiveColor", Variant(Color(2.0, 0.35, 0.85)))
        cache_.riftPortal = portalMat
    end

    local beamMat = Material:new()
    if beamMat:SetSurfaceShader("Shaders/BLGL/FlashlightBeam.shader") then
        cache_.flashlightCone = beamMat
    else
        beamMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
        beamMat:SetShaderParameter("MatDiffColor", Variant(Color(0.88, 0.94, 1.0, 0.08)))
        beamMat:SetShaderParameter("MatEmissiveColor", Variant(Color(0.30, 0.38, 0.45)))
        beamMat.cullMode = CULL_NONE
        cache_.flashlightCone = beamMat
    end

    local waveMat = Material:new()
    waveMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    waveMat:SetShaderParameter("MatDiffColor", Variant(Color(0.72, 0.92, 1.0, 0.72)))
    waveMat:SetShaderParameter("MatEmissiveColor", Variant(Color(3.5, 4.5, 5.5)))
    waveMat.cullMode = CULL_NONE
    cache_.strobeWave = waveMat

    -- Title Screen Lurking Monster materials
    cache_.lurkerVoid = MakeUnlit(Color(0.008, 0.011, 0.016, 1.0))
    cache_.lurkerHand = MakeVertexPBR(Color(0.20, 0.23, 0.28, 1.0), 0.34, 0.08, Vector3(0.02, 0.03, 0.045), 0.0, 0.0)
    cache_.lurkerEye  = MakeVertexPBR(Color(1.0, 0.25, 0.20, 1.0), 0.1, 0.0, Vector3(3.2, 0.38, 0.24), 2.4, 0.28)

    -- Focal lane guides & ceiling lamps
    cache_.laneLineRed   = MakeGlow(Color(0.45, 0.04, 0.05, 1.0), Color(0.42, 0.04, 0.05))
    cache_.laneLineAmber = MakeGlow(Color(0.48, 0.38, 0.22, 1.0), Color(0.36, 0.26, 0.12))
    cache_.laneLineCyan  = MakeGlow(Color(0.18, 0.56, 0.82, 1.0), Color(0.18, 0.52, 0.84))
    cache_.lampSlaughter = MakeGlow(Color(0.75, 0.88, 0.96, 1.0), Color(1.75, 2.25, 2.65))
    cache_.lampPuppet    = MakeGlow(Color(0.86, 0.70, 0.44, 1.0), Color(1.85, 1.28, 0.62))
    cache_.lampMirror    = MakeGlow(Color(0.45, 0.82, 1.0, 1.0),  Color(0.82, 1.95, 2.85))
    cache_.warningRed    = MakeGlow(Color(0.92, 0.12, 0.14, 1.0), Color(2.0, 0.16, 0.16))
    cache_.blackVoid     = MakeUnlit(Color(0.008, 0.010, 0.015, 1.0))

    -- Billboard ghost face inside Mirror Corridor reflection
    local faceTex = cache:GetResource("Texture2D", "image/horror/jumpscare_ghost_20270101090548.png")
    if faceTex ~= nil then
        local faceMat = Material:new()
        faceMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/DiffUnlitAlpha.xml"))
        faceMat:SetTexture(TU_DIFFUSE, faceTex)
        faceMat:SetShaderParameter("MatDiffColor", Variant(Color(0.78, 0.88, 1.0, 0.82)))
        faceMat.cullMode = CULL_NONE
        cache_.mirrorGhostFace = faceMat
    end
end

---@param name string
---@return Material
function Materials.Get(name)
    return cache_[name] or cache_.vertexMatte
end

---@param coreColor Color
---@param edgeColor Color
function Materials.SetPortalColors(coreColor, edgeColor)
    local mat = cache_.riftPortal
    if mat then
        mat:SetShaderParameter("core_color", Variant(coreColor))
        mat:SetShaderParameter("edge_color", Variant(edgeColor))
    end
end

return Materials
