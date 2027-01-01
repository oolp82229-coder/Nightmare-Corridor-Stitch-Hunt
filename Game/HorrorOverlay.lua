-- ============================================================================
-- Game/HorrorOverlay.lua - Cinematic Offscreen-Cached Horror Post-FX Layer
-- Includes:
--   * 1-Draw-Call Offscreen Cached Cold & Blood Vignettes + 35mm Film Grain
--   * SAN < 40% Pulsing Dark-Crimson Corner Veins + RGB Chromatic Tears
--   * Blackout Abyssal Darkening, Whisper Static, QTE Struggle Pulse & Jumpscare
-- ============================================================================

local UI = require("urhox-libs/UI")
local Config = require("Game.Config")

local fillRGBA = nvgFillColorRGBA or function(vg, r, g, b, a)
    nvgFillColor(vg, nvgRGBA(r, g, b, a or 255))
end
local strokeRGBA = nvgStrokeColorRGBA or function(vg, r, g, b, a)
    nvgStrokeColor(vg, nvgRGBA(r, g, b, a or 255))
end

local INV_255 = 1.0 / 255.0

---@param col NVGcolor
---@param r number
---@param g number
---@param b number
---@param a number
local function SetColor255(col, r, g, b, a)
    col.r = r * INV_255
    col.g = g * INV_255
    col.b = b * INV_255
    col.a = a * INV_255
end

---@class HorrorOverlay : Widget
local HorrorOverlay = UI.Widget:Extend("HorrorOverlay")

function HorrorOverlay:Init(props)
    props = props or {}
    props.width = "100%"
    props.height = "100%"
    props.position = "absolute"
    props.top = 0
    props.left = 0
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)

    self.time_ = 0.0
    self.sanRatio_ = 1.0
    self.dangerRatio_ = 0.0
    self.heartbeat_ = 0.0
    self.strobeFlash_ = 0.0
    self.portalFlash_ = 0.0
    self.transitionFade_ = 0.0
    self.jumpscareTimer_ = 0.0
    self.jumpscareDur_ = 0.42
    self.invertActive_ = false
    self.invertWarning_ = false
    self.isPlaying_ = false
    self.showHands_ = false
    self.scratchTimer_ = 0.0
    self.vignetteScale_ = 1.0
    self.perfTier_ = 2
    self.cinematic_ = true
    self.blackout_ = false
    self.whispers_ = false
    self.qteActive_ = false

    self.strobeInner_ = nvgRGBA(255, 255, 255, 0)
    self.strobeOuter_ = nvgRGBA(140, 225, 255, 0)

    self.imagesLoaded_ = false
    self.ghostImg_    = -1
    self.handImg_     = -1
    self.vigColdImg_  = -1
    self.vigBloodImg_ = -1
    self.grainImg_    = -1
end

---@param scale number
function HorrorOverlay:SetVignetteScale(scale)
    self.vignetteScale_ = scale or 1.0
end

---@param tier integer
function HorrorOverlay:SetPerfTier(tier)
    self.perfTier_ = tier
end

---@param cinematic boolean
function HorrorOverlay:SetCinematicMode(cinematic)
    self.cinematic_ = cinematic
end

---@param blackout boolean
---@param whispers boolean
---@param qteActive boolean
function HorrorOverlay:SetEventFlags(blackout, whispers, qteActive)
    self.blackout_ = blackout
    self.whispers_ = whispers
    self.qteActive_ = qteActive
end

---@param sanRatio number
---@param dangerRatio number
---@param heartbeat number
---@param strobeFlash number
---@param portalFlash number
---@param transitionFade number
---@param invertActive boolean
---@param invertWarning boolean
---@param isPlaying boolean
---@param showHands boolean
function HorrorOverlay:SetState(sanRatio, dangerRatio, heartbeat, strobeFlash, portalFlash, transitionFade, invertActive, invertWarning, isPlaying, showHands)
    self.sanRatio_ = sanRatio
    self.dangerRatio_ = dangerRatio
    self.heartbeat_ = heartbeat
    self.strobeFlash_ = strobeFlash
    self.portalFlash_ = portalFlash
    self.transitionFade_ = transitionFade
    self.invertActive_ = invertActive
    self.invertWarning_ = invertWarning
    self.isPlaying_ = isPlaying
    self.showHands_ = showHands
end

---@param duration? number
function HorrorOverlay:TriggerJumpscare(duration)
    self.jumpscareDur_ = duration or 0.44
    self.jumpscareTimer_ = self.jumpscareDur_
end

function HorrorOverlay:TriggerScratch()
    self.scratchTimer_ = 0.55
end

function HorrorOverlay:ResetFX()
    self.jumpscareTimer_ = 0.0
    self.scratchTimer_ = 0.0
    self.strobeFlash_ = 0.0
    self.portalFlash_ = 0.0
    self.invertActive_ = false
    self.invertWarning_ = false
    self.blackout_ = false
    self.whispers_ = false
    self.qteActive_ = false
    self.sanRatio_ = 1.0
    self.dangerRatio_ = 0.0
    self.heartbeat_ = 0.0
end

---@param dt number
function HorrorOverlay:Update(dt)
    self.time_ = self.time_ + dt
    if self.jumpscareTimer_ > 0.0 then
        self.jumpscareTimer_ = math.max(0.0, self.jumpscareTimer_ - dt)
    end
    if self.scratchTimer_ > 0.0 then
        self.scratchTimer_ = math.max(0.0, self.scratchTimer_ - dt)
    end
end

---@param nvg NVGContextWrapper
function HorrorOverlay:EnsureImages(nvg)
    if self.imagesLoaded_ then return end
    self.imagesLoaded_ = true
    self.ghostImg_    = nvgCreateImage(nvg, Config.IMG_JUMPSCARE, 0)
    self.handImg_     = nvgCreateImage(nvg, Config.IMG_SHADOW_HAND, 0)
    self.vigColdImg_  = nvgCreateImage(nvg, Config.IMG_VIG_COLD, 0)
    self.vigBloodImg_ = nvgCreateImage(nvg, Config.IMG_VIG_BLOOD, 0)
    self.grainImg_    = nvgCreateImage(nvg, Config.IMG_FILM_GRAIN, NVG_IMAGE_REPEATX | NVG_IMAGE_REPEATY)
end

---@param nvg NVGContextWrapper
---@param cx number
---@param cy number
---@param drawW number
---@param drawH number
---@param angleRad number
---@param alpha number
function HorrorOverlay:DrawShadowHand(nvg, cx, cy, drawW, drawH, angleRad, alpha)
    if alpha <= 0.02 or self.handImg_ <= 0 then return end
    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgRotate(nvg, angleRad)
    local paint = nvgImagePattern(nvg, -drawW * 0.5, -drawH * 0.5, drawW, drawH, 0, self.handImg_, alpha)
    nvgBeginPath(nvg)
    nvgRect(nvg, -drawW * 0.5, -drawH * 0.5, drawW, drawH)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    nvgRestore(nvg)
end

--- Procedural branching dark-crimson blood veins pulsing from screen edges when SAN < 40%!
---@param nvg NVGContextWrapper
---@param x number
---@param y number
---@param w number
---@param h number
---@param intensity number 0..1
---@param t number
function HorrorOverlay:DrawSanityVeins(nvg, x, y, w, h, intensity, t)
    local pulse = 0.65 + 0.35 * math.sin(t * 7.8 + self.heartbeat_ * 3.0)
    local alpha = math.floor(math.min(205, intensity * pulse * 195))
    if alpha < 12 then return end

    local reach = math.min(w, h) * (0.14 + intensity * 0.16)
    nvgStrokeWidth(nvg, 1.5 + intensity * 1.4)
    strokeRGBA(nvg, 152, 14, 24, alpha)

    nvgBeginPath(nvg)
    -- 4-corner organic vein branches (single batched stroke call!)
    local corners = {
        { x,     y,      1,  1 },
        { x + w, y,     -1,  1 },
        { x,     y + h,  1, -1 },
        { x + w, y + h, -1, -1 },
    }
    for c = 1, 4 do
        local cx = corners[c][1]; local cy = corners[c][2]
        local sx = corners[c][3]; local sy = corners[c][4]
        local wob = math.sin(t * 4.5 + c * 1.7) * 6.0
        -- Main vein
        nvgMoveTo(nvg, cx, cy)
        nvgLineTo(nvg, cx + sx * reach * 0.45, cy + sy * reach * 0.32 + wob)
        nvgLineTo(nvg, cx + sx * reach * 0.88, cy + sy * reach * 0.68 - wob)
        -- Upper fork
        nvgMoveTo(nvg, cx + sx * reach * 0.45, cy + sy * reach * 0.32 + wob)
        nvgLineTo(nvg, cx + sx * reach * 0.96, cy + sy * reach * 0.22 + wob * 0.5)
        -- Lower fork
        nvgMoveTo(nvg, cx + sx * reach * 0.45, cy + sy * reach * 0.32 + wob)
        nvgLineTo(nvg, cx + sx * reach * 0.36, cy + sy * reach * 0.84)
    end
    nvgStroke(nvg)
end

---@param nvg NVGContextWrapper
function HorrorOverlay:Render(nvg)
    self:EnsureImages(nvg)
    local x, y, w, h = self:GetAbsoluteRect()
    if w <= 1 or h <= 1 then return end

    local t = self.time_
    local madness = math.max(0.0, math.min(1.0, 1.0 - self.sanRatio_))
    local danger  = math.max(0.0, math.min(1.0, self.dangerRatio_))
    local beat    = self.heartbeat_
    local vScale  = self.vignetteScale_

    -- 1. Offscreen-Cached Cold & Blood Vignettes (1-2 single-quad blits!)
    if self.vigColdImg_ > 0 then
        local blackoutBoost = self.blackout_ and 0.35 or 0.0
        local coldAlpha = self.isPlaying_
            and math.min(1.0, (0.54 + madness * 0.26 + danger * 0.16 + blackoutBoost) * vScale)
            or 0.78
        local squeeze = self.isPlaying_ and math.max(0.0, (vScale - 1.0) * 0.18 + (self.blackout_ and 0.12 or 0.0)) or 0.0
        local vw = w * (1.0 - squeeze)
        local vh = h * (1.0 - squeeze)
        local vx = x + (w - vw) * 0.5
        local vy = y + (h - vh) * 0.5
        local cp = nvgImagePattern(nvg, vx, vy, vw, vh, 0, self.vigColdImg_, coldAlpha)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, cp)
        nvgFill(nvg)
    end

    if (self.isPlaying_ or self.qteActive_) and self.vigBloodImg_ > 0 then
        local qteBoost = self.qteActive_ and (0.55 + 0.35 * math.sin(t * 22.0)) or 0.0
        local bloodAlpha = math.min(0.95, (danger * 0.45 + beat * 0.55 + self.scratchTimer_ * 0.9 + qteBoost) * vScale)
        if bloodAlpha > 0.04 then
            local bp = nvgImagePattern(nvg, x, y, w, h, 0, self.vigBloodImg_, bloodAlpha)
            nvgBeginPath(nvg)
            nvgRect(nvg, x, y, w, h)
            nvgFillPaint(nvg, bp)
            nvgFill(nvg)
        end
    end

    -- 2. Offscreen-Cached 35mm Film Grain (1 single tiled quad blit, active in Cinematic mode!)
    if self.grainImg_ > 0 and self.cinematic_ and self.perfTier_ >= 1 then
        local gf = math.floor(t * 18.0)
        local ox = ((gf * 73) % 256)
        local oy = ((gf * 137) % 256)
        local whisperBoost = self.whispers_ and 0.32 or 0.0
        local grainAlpha = math.min(0.95, (self.isPlaying_ and (0.46 + madness * 0.40 + whisperBoost) or 0.40))
        local gp = nvgImagePattern(nvg, x - ox, y - oy, 256, 256, 0, self.grainImg_, grainAlpha)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, gp)
        nvgFill(nvg)
    end

    -- 3. SAN < 40% Dark-Crimson Pulsing Veins (Cinematic Psychological Horror!)
    if self.isPlaying_ and self.sanRatio_ < 0.40 then
        local veinIntensity = (0.40 - self.sanRatio_) / 0.40
        self:DrawSanityVeins(nvg, x, y, w, h, veinIntensity, t)
    end

    -- 4. Clutching Black Shadow Hands
    if self.showHands_ then
        local handIntensity = math.max(danger * 0.95, madness * 1.05, self.qteActive_ and 1.0 or 0.0, self.isPlaying_ and 0.28 or 0.45)
        if handIntensity > 0.15 then
            local handScale = math.min(w, h) * 0.40
            local hw = handScale * 0.68
            local hh = handScale

            local reachL = (math.sin(t * 2.1) * 0.5 + 0.5) * handIntensity
            self:DrawShadowHand(nvg, x - hw * 0.38 + reachL * hw * 0.55, y + h * 0.56 + math.cos(t * 1.6) * 24,
                hw, hh, 1.32 + math.sin(t * 19.0) * 0.05 * handIntensity, math.min(0.92, handIntensity * (0.45 + reachL * 0.55)))

            local reachR = (math.sin(t * 2.4 + 2.1) * 0.5 + 0.5) * handIntensity
            self:DrawShadowHand(nvg, x + w + hw * 0.38 - reachR * hw * 0.55, y + h * 0.48 + math.sin(t * 1.9) * 26,
                hw, hh, -1.32 + math.cos(t * 17.5) * 0.05 * handIntensity, math.min(0.92, handIntensity * (0.45 + reachR * 0.55)))

            if handIntensity > 0.48 and self.perfTier_ >= 1 then
                local extraA = math.min(0.92, (handIntensity - 0.42) * 1.4)
                self:DrawShadowHand(nvg, x + w * 0.14, y + h + hh * 0.18 - extraA * hh * 0.34 + math.sin(t * 3.8) * 16.0,
                    hw * 0.88, hh * 0.88, 0.35, extraA)
                self:DrawShadowHand(nvg, x + w * 0.86, y + h + hh * 0.18 - extraA * hh * 0.34 + math.cos(t * 4.1) * 16.0,
                    hw * 0.88, hh * 0.88, -0.35, extraA)
            end
        end
    end

    if self.scratchTimer_ > 0.0 then
        local sa = math.floor(math.min(225, (self.scratchTimer_ / 0.55) * 225))
        nvgStrokeWidth(nvg, 4.0)
        strokeRGBA(nvg, 185, 18, 24, sa)
        nvgBeginPath(nvg)
        for s = -1, 1 do
            nvgMoveTo(nvg, x + w * 0.22 + s * 28, y + h * 0.18 + s * 14)
            nvgLineTo(nvg, x + w * 0.76 + s * 24, y + h * 0.74 + s * 16)
        end
        nvgStroke(nvg)
    end

    -- 5. Batched Low-SAN / Whispers Chromatic Glitch Tears
    local chromaPower = math.max(
        0.0,
        (self.sanRatio_ < 0.40) and ((0.40 - self.sanRatio_) / 0.40) or 0.0,
        self.whispers_ and 0.42 or 0.0,
        (danger > 0.72) and ((danger - 0.72) * 1.8) or 0.0,
        self.scratchTimer_
    )
    if chromaPower > 0.05 and self.isPlaying_ then
        local seed = math.floor(t * 28.0) * 131
        local barCount = math.floor(2 + math.min(1.0, chromaPower) * 3)
        local ba = math.floor(math.min(125, 30 + chromaPower * 70))

        fillRGBA(nvg, 215, 28, 56, ba)
        nvgBeginPath(nvg)
        for b = 1, barCount do
            local bh1 = ((seed + b * 3571) % 997) / 997.0
            local shift = math.sin(t * 24.0 + b * 3.1) * (10.0 + chromaPower * 20.0)
            nvgRect(nvg, x + shift, y + bh1 * h, w, 2.0 + chromaPower * 4.5)
        end
        nvgFill(nvg)

        fillRGBA(nvg, 52, 215, 248, math.floor(ba * 0.56))
        nvgBeginPath(nvg)
        for b = 1, barCount do
            local bh1 = ((seed + b * 3571) % 997) / 997.0
            local bh = 2.0 + chromaPower * 4.5
            local shift = math.sin(t * 24.0 + b * 3.1) * (10.0 + chromaPower * 20.0)
            nvgRect(nvg, x - shift * 0.8, y + bh1 * h + bh * 0.6, w, bh * 0.7)
        end
        nvgFill(nvg)
    end

    -- 6. Control Inversion Violet Border, Portal Flash & Strobe Whiteout
    if self.invertActive_ or self.invertWarning_ then
        local pulse = 0.5 + 0.5 * math.sin(t * 14.0)
        local borderA = math.floor((self.invertActive_ and (110 + pulse * 95) or (55 + pulse * 65)))
        nvgStrokeWidth(nvg, self.invertActive_ and 8.0 or 4.0)
        strokeRGBA(nvg, 195, 58, 255, borderA)
        nvgBeginPath(nvg)
        nvgRect(nvg, x + 4, y + 4, w - 8, h - 8)
        nvgStroke(nvg)
    end

    if self.portalFlash_ > 0.01 then
        fillRGBA(nvg, 130, 48, 215, math.floor(math.min(200, self.portalFlash_ * 190)))
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFill(nvg)
    end

    if self.strobeFlash_ > 0.01 then
        local fa = math.min(235, self.strobeFlash_ * 235)
        SetColor255(self.strobeInner_, 255, 255, 255, fa)
        SetColor255(self.strobeOuter_, 140, 225, 255, fa * 0.52)
        local stPaint = nvgRadialGradient(
            nvg, x + w * 0.5, y + h * 0.52,
            math.min(w, h) * 0.08, math.max(w, h) * 0.75,
            self.strobeInner_, self.strobeOuter_
        )
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, stPaint)
        nvgFill(nvg)
    end

    -- 7. Sudden Ghost Face Jumpscare Flash & Velvet Transition Curtain
    if self.jumpscareTimer_ > 0.0 then
        local frac = self.jumpscareTimer_ / math.max(0.01, self.jumpscareDur_)
        local alpha = math.min(1.0, frac * 1.65)
        local bgA = math.floor(math.min(195, alpha * 180))
        if math.floor(t * 48.0) % 2 == 0 then
            fillRGBA(nvg, 10, 4, 8, bgA)
        else
            fillRGBA(nvg, 82, 10, 14, math.floor(bgA * 0.75))
        end
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFill(nvg)

        local faceSize = math.min(w, h) * (0.86 + (1.0 - frac) * 0.24)
        local fx = x + (w - faceSize) * 0.5 + math.sin(t * 97.0) * 16.0 * alpha
        local fy = y + (h - faceSize) * 0.5 + math.cos(t * 83.0) * 14.0 * alpha

        if self.ghostImg_ > 0 then
            local gPaint = nvgImagePattern(nvg, fx, fy, faceSize, faceSize, 0, self.ghostImg_, alpha)
            nvgBeginPath(nvg)
            nvgRect(nvg, fx, fy, faceSize, faceSize)
            nvgFillPaint(nvg, gPaint)
            nvgFill(nvg)
        end
    end

    if self.transitionFade_ > 0.005 then
        fillRGBA(nvg, 4, 6, 10, math.floor(math.min(255, self.transitionFade_ * 255)))
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFill(nvg)
    end
end

return HorrorOverlay
