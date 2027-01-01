-- ============================================================================
-- Game/GameUI.lua - Zero-Overlap Responsive Portrait + Landscape Horror UI
-- Guaranteed Zero-Overlap Flexbox Architecture:
--   * Normal-flow Top HUD Bar -> Notification Band sits cleanly BELOW it with
--     an exact gap on BOTH Portrait Phones (390x844) & Landscape PC (1920x1080)!
--   * Title Screen separates Top Utility Row, Logo Row & Hero Cards Row cleanly!
--   * SAN, Battery, Ward & QTE ProgressBars use width="100%", height="100%"
--     inside overflow="hidden" frames -> ZERO bar overflow!
--   * Rift 3-Choice automatically stacks vertically on portrait & horizontally on landscape!
-- ============================================================================

local UI = require("urhox-libs/UI")
local Config = require("Game.Config")
local Locale = require("Game.Locale")
local HorrorOverlay = require("Game.HorrorOverlay")
local MenuModals = require("Game.MenuModals")

local fillRGBA = nvgFillColorRGBA or function(vg, r, g, b, a)
    nvgFillColor(vg, nvgRGBA(r, g, b, a or 255))
end
local strokeRGBA = nvgStrokeColorRGBA or function(vg, r, g, b, a)
    nvgStrokeColor(vg, nvgRGBA(r, g, b, a or 255))
end

local sharedAvatarsLoaded_ = false
local avatarImgMale_   = -1
local avatarImgFemale_ = -1

---@param nvg NVGContextWrapper
local function EnsureAvatarImages(nvg)
    if sharedAvatarsLoaded_ then return end
    sharedAvatarsLoaded_ = true
    avatarImgMale_   = nvgCreateImage(nvg, Config.CHARACTERS.male.avatarPath, 0)
    avatarImgFemale_ = nvgCreateImage(nvg, Config.CHARACTERS.female.avatarPath, 0)
end

---@param charId string
---@return integer
local function GetAvatarHandle(charId)
    return (charId == "female") and avatarImgFemale_ or avatarImgMale_
end

-- ============================================================================
-- Custom Widget 1: Responsive Eroded / Glitch Horror Logo
-- ============================================================================
---@class HorrorLogoWidget : Widget
local HorrorLogoWidget = UI.Widget:Extend("HorrorLogoWidget")

function HorrorLogoWidget:Init(props)
    props = props or {}
    props.width = props.width or "100%"
    props.height = props.height or 92
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.time_ = 0.0
    self.active_ = true
    self.title_ = Locale.T("game_title")
    self.subtitle_ = Locale.T("game_subtitle")
    self.bestText_ = ""
end

function HorrorLogoWidget:SetActive(active) self.active_ = active end
function HorrorLogoWidget:SetCopy(title, subtitle, bestText)
    self.title_ = title
    self.subtitle_ = subtitle
    if bestText ~= nil then self.bestText_ = bestText end
end
function HorrorLogoWidget:Update(dt) if self.active_ then self.time_ = self.time_ + dt end end

---@param nvg NVGContextWrapper
function HorrorLogoWidget:Render(nvg)
    if not self.active_ then return end
    local x, y, w, h = self:GetAbsoluteRect()
    if w <= 1 or h <= 1 then return end

    local compact = (w < 460)
    local t = self.time_
    local cx = x + w * 0.5
    local titleY = y + (compact and 26 or 32)
    local cycle = t % 2.75
    local glitching = (cycle > 2.52) or (cycle > 1.18 and cycle < 1.24)
    local gx = glitching and (math.sin(t * 145.0) * 5.5) or 0.0
    local gy = glitching and (math.cos(t * 117.0) * 1.5) or 0.0
    local flickAlpha = glitching and (175 + math.floor((math.sin(t * 90.0) * 0.5 + 0.5) * 80)) or 248

    local font = UI.Theme.FontFace("sans", "bold")
    local titleSize
    if compact then
        titleSize = (Locale.GetLang() == "en") and 22 or 26
    else
        titleSize = (Locale.GetLang() == "en") and 32 or 36
    end

    nvgSave(nvg)
    nvgFontFace(nvg, font)
    nvgFontSize(nvg, UI.Theme.FontSize(titleSize))
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)

    nvgFontBlur(nvg, 12); fillRGBA(nvg, 4, 8, 16, 220); nvgText(nvg, cx, titleY + 3, self.title_)
    nvgFontBlur(nvg, 7);  fillRGBA(nvg, 155, 16, 26, glitching and 215 or 135); nvgText(nvg, cx - 1, titleY + 1, self.title_)
    nvgFontBlur(nvg, 0)

    if glitching then
        fillRGBA(nvg, 64, 218, 255, 165); nvgText(nvg, cx - gx * 1.2, titleY - gy, self.title_)
        fillRGBA(nvg, 226, 26, 46, 175);  nvgText(nvg, cx + gx * 1.3, titleY + gy, self.title_)
    else
        fillRGBA(nvg, 88, 170, 215, 42);  nvgText(nvg, cx - 1.2, titleY, self.title_)
    end

    fillRGBA(nvg, 232, 236, 244, flickAlpha)
    nvgText(nvg, cx + gx * 0.25, titleY, self.title_)

    local lineW = math.min(w * 0.56, 186 + math.sin(t * 1.8) * 12)
    local lineY = titleY + (compact and 21 or 26)
    fillRGBA(nvg, 172, 26, 36, 190)
    nvgBeginPath(nvg); nvgRect(nvg, cx - lineW * 0.5, lineY, lineW, 1.5); nvgFill(nvg)

    nvgFontFace(nvg, UI.Theme.FontFace("sans", "normal"))
    nvgFontSize(nvg, UI.Theme.FontSize(compact and 10.5 or 12.5))
    fillRGBA(nvg, 174, 190, 212, 228)
    nvgText(nvg, cx, lineY + (compact and 14 or 16), self.subtitle_)

    if self.bestText_ ~= "" then
        nvgFontSize(nvg, UI.Theme.FontSize(compact and 10 or 11))
        fillRGBA(nvg, 196, 174, 134, 200)
        nvgText(nvg, cx, lineY + (compact and 28 or 33), self.bestText_)
    end
    nvgRestore(nvg)
end

-- ============================================================================
-- Custom Widget 2: Title Hero Selection Card (Male / Female)
-- ============================================================================
---@class HeroSelectCard : Widget
local HeroSelectCard = UI.Widget:Extend("HeroSelectCard")

function HeroSelectCard:Init(props)
    props = props or {}
    props.width = props.width or 168
    props.height = props.height or 54
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
    self.charId_ = props.charId or "male"
    self.nameText_ = props.nameText or ""
    self.roleText_ = props.roleText or ""
    self.hotkey_ = props.hotkey or ""
    self.selected_ = false
    self.hovered_ = false
    self.active_ = true
    self.onSelect_ = props.onSelect
    self.onHover_ = props.onHover
end

function HeroSelectCard:SetActive(active) self.active_ = active; if not active then self.hovered_ = false end end
function HeroSelectCard:SetSelected(selected) self.selected_ = selected end
function HeroSelectCard:SetCopy(n, r) self.nameText_ = n; self.roleText_ = r end
function HeroSelectCard:OnPointerEnter() if self.active_ then self.hovered_ = true; if self.onHover_ then self.onHover_() end end end
function HeroSelectCard:OnPointerLeave() self.hovered_ = false end
function HeroSelectCard:OnClick() if self.active_ and self.onSelect_ then self.onSelect_(self.charId_) end end

---@param nvg NVGContextWrapper
function HeroSelectCard:Render(nvg)
    if not self.active_ then return end
    EnsureAvatarImages(nvg)
    local x, y, w, h = self:GetAbsoluteRect()
    if w <= 1 or h <= 1 then return end

    nvgSave(nvg)
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 7)
    if self.selected_ then fillRGBA(nvg, 52, 12, 20, 232)
    elseif self.hovered_ then fillRGBA(nvg, 24, 28, 38, 224)
    else fillRGBA(nvg, 10, 14, 22, 208) end
    nvgFill(nvg)

    nvgStrokeWidth(nvg, self.selected_ and 2.0 or 1.1)
    if self.selected_ then strokeRGBA(nvg, 238, 52, 66, 255) else strokeRGBA(nvg, 82, 98, 124, 145) end
    nvgStroke(nvg)

    local pad = 5
    local av = h - pad * 2
    local img = GetAvatarHandle(self.charId_)
    if img > 0 then
        local paint = nvgImagePattern(nvg, x + pad, y + pad, av, av, 0, img, self.selected_ and 1.0 or 0.78)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x + pad, y + pad, av, av, 5); nvgFillPaint(nvg, paint); nvgFill(nvg)
    end
    nvgStrokeWidth(nvg, self.selected_ and 1.5 or 1.0)
    if self.selected_ then strokeRGBA(nvg, 255, 130, 140, 230) else strokeRGBA(nvg, 110, 126, 150, 130) end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x + pad, y + pad, av, av, 5); nvgStroke(nvg)

    local tx = x + pad + av + 7
    nvgTextAlign(nvg, NVG_ALIGN_LEFT | NVG_ALIGN_MIDDLE)
    nvgFontFace(nvg, UI.Theme.FontFace("sans", "bold"))
    nvgFontSize(nvg, UI.Theme.FontSize(13.5))
    fillRGBA(nvg, self.selected_ and 252 or 206, self.selected_ and 244 or 214, self.selected_ and 246 or 226, 255)
    nvgText(nvg, tx, y + h * 0.35, self.nameText_)

    nvgFontFace(nvg, UI.Theme.FontFace("sans", "normal"))
    nvgFontSize(nvg, UI.Theme.FontSize(9.5))
    if self.selected_ then fillRGBA(nvg, 242, 158, 166, 240) else fillRGBA(nvg, 142, 154, 174, 215) end
    nvgText(nvg, tx, y + h * 0.70, self.roleText_)

    if self.hotkey_ ~= "" and w >= 155 then
        nvgTextAlign(nvg, NVG_ALIGN_RIGHT | NVG_ALIGN_TOP)
        nvgFontSize(nvg, UI.Theme.FontSize(9))
        fillRGBA(nvg, 168, 180, 198, self.selected_ and 215 or 125)
        nvgText(nvg, x + w - 6, y + 5, "[" .. self.hotkey_ .. "]")
    end
    nvgRestore(nvg)
end

-- ============================================================================
-- Custom Widget 3: Live HUD / Game Over Hero Status Portrait
-- ============================================================================
---@class HeroAvatarWidget : Widget
local HeroAvatarWidget = UI.Widget:Extend("HeroAvatarWidget")

function HeroAvatarWidget:Init(props)
    props = props or {}
    props.width = props.width or 44
    props.height = props.height or 44
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.charId_ = "male"
    self.sanRatio_ = 1.0
    self.fallen_ = props.fallen == true
    self.time_ = 0.0
end

function HeroAvatarWidget:SetCharacter(charId) self.charId_ = (charId == "female") and "female" or "male" end
function HeroAvatarWidget:SetSanRatio(r) self.sanRatio_ = r end
function HeroAvatarWidget:Update(dt) self.time_ = self.time_ + dt end

---@param nvg NVGContextWrapper
function HeroAvatarWidget:Render(nvg)
    EnsureAvatarImages(nvg)
    local x, y, w, h = self:GetAbsoluteRect()
    if w <= 1 or h <= 1 then return end

    local img = GetAvatarHandle(self.charId_)
    local jx, jy = 0.0, 0.0
    if not self.fallen_ and self.sanRatio_ < 0.35 then
        jx = math.sin(self.time_ * 42.0) * 1.4
        jy = math.cos(self.time_ * 37.0) * 1.1
    end

    nvgSave(nvg)
    if img > 0 then
        local paint = nvgImagePattern(nvg, x + jx, y + jy, w, h, 0, img, self.fallen_ and 0.65 or 1.0)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x + jx, y + jy, w, h, 6); nvgFillPaint(nvg, paint); nvgFill(nvg)
    end
    if self.fallen_ then
        fillRGBA(nvg, 118, 10, 18, 110); nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 6); nvgFill(nvg)
    elseif self.sanRatio_ < 0.35 then
        local p = 0.5 + 0.5 * math.sin(self.time_ * 12.0)
        fillRGBA(nvg, 175, 16, 26, math.floor(40 + p * 65)); nvgBeginPath(nvg); nvgRoundedRect(nvg, x + jx, y + jy, w, h, 6); nvgFill(nvg)
    end

    nvgStrokeWidth(nvg, 2.0)
    if self.fallen_ or self.sanRatio_ < 0.35 then strokeRGBA(nvg, 238, 48, 58, 250)
    elseif self.sanRatio_ < 0.62 then strokeRGBA(nvg, 242, 178, 54, 240)
    else strokeRGBA(nvg, 66, 212, 152, 230) end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x + jx, y + jy, w, h, 6); nvgStroke(nvg)
    nvgRestore(nvg)
end

-- ============================================================================
-- Custom Widget 4: Breathing-Glow Horror Start Button
-- ============================================================================
---@class BreathingStartButton : Widget
local BreathingStartButton = UI.Widget:Extend("BreathingStartButton")

function BreathingStartButton:Init(props)
    props = props or {}
    props.width = props.width or 258
    props.height = props.height or 50
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
    self.text_ = props.text or Locale.T("btn_start")
    self.onPress_ = props.onPress
    self.onHover_ = props.onHover
    self.time_ = 0.0
    self.active_ = true
    self.locked_ = false
    self.hovered_ = false
    self.pressed_ = false
end

function BreathingStartButton:SetLocked(locked) self.locked_ = locked; if locked then self.hovered_, self.pressed_ = false, false end end
function BreathingStartButton:SetActive(active) self.active_ = active; if not active then self.hovered_, self.pressed_ = false, false end end
function BreathingStartButton:SetText(text) self.text_ = text end
function BreathingStartButton:Update(dt) if self.active_ then self.time_ = self.time_ + dt end end
function BreathingStartButton:OnPointerEnter() if self.active_ and not self.locked_ then self.hovered_ = true; if self.onHover_ then self.onHover_() end end end
function BreathingStartButton:OnPointerLeave() self.hovered_ = false; self.pressed_ = false end
function BreathingStartButton:OnPointerDown() if self.active_ and not self.locked_ then self.pressed_ = true end end
function BreathingStartButton:OnPointerUp() self.pressed_ = false end
function BreathingStartButton:OnClick() if self.active_ and not self.locked_ and self.onPress_ then self.onPress_() end end

---@param nvg NVGContextWrapper
function BreathingStartButton:Render(nvg)
    if not self.active_ then return end
    local x, y, w, h = self:GetAbsoluteRect()
    if w <= 1 or h <= 1 then return end

    local t = self.time_
    local breath = 0.5 + 0.5 * math.sin(t * 2.6)
    local hoverBoost = self.hovered_ and 1.0 or 0.0
    local pressOffset = self.pressed_ and 1.5 or 0.0
    local cut = 10.0

    local function DrawCutPath(px, py, pw, ph, c)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, px + c, py); nvgLineTo(nvg, px + pw, py)
        nvgLineTo(nvg, px + pw, py + ph - c); nvgLineTo(nvg, px + pw - c, py + ph)
        nvgLineTo(nvg, px, py + ph); nvgLineTo(nvg, px, py + c); nvgClosePath(nvg)
    end

    nvgSave(nvg)
    local pad = 5.0 + breath * 4.0 + hoverBoost * 2.5
    DrawCutPath(x - pad, y - pad + pressOffset, w + pad * 2.0, h + pad * 2.0, cut + 3.0)
    fillRGBA(nvg, 195, 24, 38, math.floor(38 + breath * 55 + hoverBoost * 65))
    nvgFill(nvg)

    DrawCutPath(x, y + pressOffset, w, h, cut)
    fillRGBA(nvg, math.floor(118 + breath * 26 + hoverBoost * 42 - (self.pressed_ and 32 or 0)),
        math.floor(16 + breath * 6 + hoverBoost * 12), math.floor(24 + breath * 8 + hoverBoost * 14), 234)
    nvgFill(nvg)

    nvgStrokeWidth(nvg, self.hovered_ and 2.2 or 1.6)
    strokeRGBA(nvg, 245, 118, 128, math.min(255, math.floor(155 + breath * 85 + hoverBoost * 15)))
    DrawCutPath(x, y + pressOffset, w, h, cut); nvgStroke(nvg)

    nvgFontFace(nvg, UI.Theme.FontFace("sans", "bold"))
    nvgFontSize(nvg, UI.Theme.FontSize(18))
    nvgTextAlign(nvg, NVG_ALIGN_CENTER | NVG_ALIGN_MIDDLE)
    fillRGBA(nvg, 248, 244, 246, 255)
    nvgText(nvg, x + w * 0.5, y + h * 0.5 + pressOffset, self.text_)
    nvgRestore(nvg)
end

-- ============================================================================
-- GameUI Module
-- ============================================================================
local GameUI = {}

---@class GameUICallbacks
---@field onStart fun()
---@field onRestart fun()
---@field onBackToTitle fun()
---@field onSelectDifficulty fun(diffId: string)
---@field onSelectCharacter fun(charId: string)
---@field onPickBuff fun(choiceIdx: integer)
---@field onQteTap fun()
---@field onSettingsChanged fun()
---@field onResume fun()
---@field onPause fun()
---@field onStrobe fun()
---@field onToggleLang fun()
---@field onToggleMute fun()
---@field onHover fun()
---@field onClickSfx fun()

---@type GameUICallbacks
local callbacks_
---@type Panel
local root_
---@type HorrorOverlay
local overlay_

---@type Panel
local titleLayer_
---@type Panel
local hudLayer_
---@type Panel
local riftChoiceLayer_
---@type Panel
local qteLayer_
---@type Panel
local pauseLayer_
---@type Panel
local gameOverLayer_

-- Title widgets
---@type HorrorLogoWidget
local titleLogo_
---@type HeroSelectCard
local maleCard_
---@type HeroSelectCard
local femaleCard_
---@type BreathingStartButton
local titleStartBtn_
---@type table<string, Button>
local diffBtns_ = {}
---@type Label
local titleDiffDescLbl_
---@type Label
local titleControlsLbl_
---@type Button
local titleLangBtn_
---@type Button
local titleMuteBtn_
---@type Button
local titleLoreBtn_
---@type Button
local titleRankBtn_
---@type Button
local titleSetBtn_

-- HUD widgets (100% Normal-Flow Non-Overlapping!)
---@type HeroAvatarWidget
local hudAvatar_
---@type Label
local hudHeroNameLbl_
---@type Label
local hudScoreValLbl_
---@type Label
local hudDistValLbl_
---@type Label
local hudBestValLbl_
---@type Label
local hudBiomeLbl_
---@type Label
local hudHpDiffLbl_
---@type Label
local hudSanLbl_
---@type ProgressBar
local hudSanBar_
---@type Label
local hudSanPctLbl_

---@type Panel
local hudEventBox_
---@type Label
local hudEventLbl_
---@type Panel
local hudWardBox_
---@type Label
local hudWardLbl_
---@type ProgressBar
local hudWardBar_
---@type Panel
local hudToastBox_
---@type Label
local hudToastLbl_

---@type Label
local hudBatTitleLbl_
---@type ProgressBar
local hudBatBar_
---@type Button
local hudStrobeBtn_
---@type Button
local hudLangBtn_
---@type Button
local hudMuteBtn_
---@type Button
local hudPauseBtn_

-- Rift 3-Choice Buff widgets
---@type Label
local riftTitleLbl_
---@type Label
local riftSubLbl_
---@type { btn: Button, titleLbl: Label, descLbl: Label, keyLbl: Label }[]
local riftCards_ = {}

-- QTE widgets
---@type Label
local qteTitleLbl_
---@type Label
local qteTimerLbl_
---@type ProgressBar
local qteBar_
---@type Button
local qteMashBtn_

-- Pause & Game Over widgets
---@type Label
local pauseTitleLbl_
---@type Button
local pauseResumeBtn_
---@type Button
local pauseRestartBtn_
---@type Button
local pauseTitleBtn_
---@type Button
local pauseLangBtn_

---@type HeroAvatarWidget
local goAvatar_
---@type Label
local goTitleLbl_
---@type Label
local goRecordLbl_
---@type Label
local goCauseLbl_
---@type Label
local goScoreTitleLbl_
---@type Label
local goScoreValLbl_
---@type Label
local goBestTitleLbl_
---@type Label
local goBestValLbl_
---@type Label
local goDistTitleLbl_
---@type Label
local goDistValLbl_
---@type Label
local goBestDistTitleLbl_
---@type Label
local goBestDistValLbl_
---@type Label
local goExtraStatsLbl_
---@type Button
local goRestartBtn_
---@type Button
local goBackTitleBtn_
---@type Button
local goLangBtn_

-- Single FIFO Toast Queue State
---@type { text: string, color: number[] }[]
local toastQueue_ = {}
local activeToastTimer_ = 0.0

local lastHudRefresh_ = 0.0
local lastStrobeReady_ = false
local lastScore_ = -1
local lastDist_ = -1
local lastBiomeId_ = -1
local lastSanInt_ = -1
local lastBatInt_ = -1
local lastHp_ = -1
local lastMaxHp_ = -1
local lastDiffId_ = "normal"
local lastCharId_ = "male"
local isAudioReady_ = false
local lastEventText_ = ""

local lastSummary_ = {
    score = 0, bestScore = 0, distance = 0, bestDistance = 0,
    portals = 0, strobes = 0, causeKey = "cause_monster",
    diffId = "normal", charId = "male", isNewRecord = false,
}

function GameUI.ResetHUDCache()
    toastQueue_ = {}
    activeToastTimer_ = 0.0
    lastHudRefresh_ = 1.0
    lastStrobeReady_ = false
    lastScore_ = -1
    lastDist_ = -1
    lastBiomeId_ = -1
    lastSanInt_ = -1
    lastBatInt_ = -1
    lastHp_ = -1
    lastMaxHp_ = -1
    lastEventText_ = ""
    if hudEventBox_ then hudEventBox_:SetVisible(false) end
    if hudWardBox_  then hudWardBox_:SetVisible(false) end
    if hudToastBox_ then hudToastBox_:SetVisible(false) end
end

---@param text string
---@param color? number[]
function GameUI.ShowToast(text, color)
    if hudToastBox_ == nil then return end
    local col = color or { 235, 240, 248, 255 }
    local n = #toastQueue_
    if n > 0 and toastQueue_[n].text == text then return end
    if n >= 3 then table.remove(toastQueue_, 1) end
    toastQueue_[#toastQueue_ + 1] = { text = text, color = col }
    if activeToastTimer_ <= 0.0 then
        local first = table.remove(toastQueue_, 1)
        hudToastLbl_:SetText(first.text)
        hudToastLbl_:SetFontColor(first.color)
        hudToastBox_:SetVisible(true)
        activeToastTimer_ = 1.55
    else
        activeToastTimer_ = math.min(activeToastTimer_, 0.50)
    end
end

function GameUI.ClearToasts()
    toastQueue_ = {}
    activeToastTimer_ = 0.0
    if hudToastBox_ then hudToastBox_:SetVisible(false) end
end

---@param cbs GameUICallbacks
function GameUI.Init(cbs)
    callbacks_ = cbs
    local isPortrait = (graphics:GetWidth() < graphics:GetHeight())

    local horrorTheme = UI.Theme.ExtendTheme(UI.Theme.GetRegisteredTheme("game-dark"), {
        colors = {
            primary      = { 196, 28, 40, 255 },
            primaryHover = { 224, 42, 54, 255 },
            primaryPress = { 154, 20, 30, 255 },
        },
    })
    UI.Init({ theme = horrorTheme, scale = UI.Scale.DEFAULT })

    overlay_ = HorrorOverlay {}

    local settingsLayer, rankLayer, loreLayer = MenuModals.Build(
        function() if callbacks_.onSettingsChanged then callbacks_.onSettingsChanged() end end,
        function() if callbacks_.onClickSfx then callbacks_.onClickSfx() end end
    )

    -- ========================================================================
    -- 1. TITLE SCREEN LAYER (Zero-Overlap Portrait & Landscape!)
    -- ========================================================================
    titleLogo_ = HorrorLogoWidget { height = isPortrait and 94 or 100 }

    local cardW = isPortrait and 160 or 176
    local cardH = isPortrait and 50  or 56
    maleCard_ = HeroSelectCard {
        charId = "male", width = cardW, height = cardH,
        nameText = Locale.T("char_male_name"), roleText = Locale.T("char_male_role"), hotkey = "Q",
        onHover = function() if callbacks_.onHover then callbacks_.onHover() end end,
        onSelect = function(id) if callbacks_.onSelectCharacter then callbacks_.onSelectCharacter(id) end end,
    }
    femaleCard_ = HeroSelectCard {
        charId = "female", width = cardW, height = cardH,
        nameText = Locale.T("char_female_name"), roleText = Locale.T("char_female_role"), hotkey = "E",
        onHover = function() if callbacks_.onHover then callbacks_.onHover() end end,
        onSelect = function(id) if callbacks_.onSelectCharacter then callbacks_.onSelectCharacter(id) end end,
    }

    diffBtns_ = {}
    local diffBtnW = isPortrait and 94 or 102
    local function MakeDiffBtn(diffId, labelKey)
        local btn = UI.Button {
            text = Locale.T(labelKey), variant = "secondary",
            width = diffBtnW, height = 36, fontSize = 12.5,
            backgroundColor = { 16, 20, 28, 224 },
            hoverBackgroundColor = { 34, 24, 32, 236 },
            pressedBackgroundColor = { 62, 16, 24, 245 },
            textColor = { 174, 186, 204, 230 },
            borderWidth = 1.2, borderColor = { 76, 92, 116, 150 },
            onClick = function() if callbacks_.onSelectDifficulty then callbacks_.onSelectDifficulty(diffId) end end,
        }
        diffBtns_[diffId] = btn
        return btn
    end
    local btnEasy   = MakeDiffBtn("easy",   "diff_easy")
    local btnNormal = MakeDiffBtn("normal", "diff_normal")
    local btnHard   = MakeDiffBtn("hard",   "diff_hard")

    titleDiffDescLbl_ = UI.Label {
        text = Locale.T("diff_desc_normal"), fontSize = 11, whiteSpace = "normal", width = "94%",
        fontColor = { 216, 198, 198, 232 }, textAlign = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 4, color = { 0, 0, 0, 235 } },
    }
    titleStartBtn_ = BreathingStartButton {
        width = isPortrait and 250 or 272, height = 50,
        text = Locale.T("btn_loading"),
        onHover = function() if callbacks_.onHover then callbacks_.onHover() end end,
        onPress = function() if callbacks_.onStart then callbacks_.onStart() end end,
    }
    titleStartBtn_:SetLocked(true)

    titleControlsLbl_ = UI.Label {
        text = Locale.T("controls_hint"), fontSize = 10, whiteSpace = "normal", width = "94%",
        fontColor = { 164, 178, 198, 210 }, textAlign = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 4, color = { 0, 0, 0, 230 } },
    }

    local utilBtnW = isPortrait and 62 or 74
    titleSetBtn_ = UI.Button {
        text = "⚙ " .. Locale.T("btn_settings"), variant = "secondary", width = utilBtnW, height = 34, fontSize = isPortrait and 10.5 or 11.5,
        onClick = function() if callbacks_.onClickSfx then callbacks_.onClickSfx() end; MenuModals.OpenSettings() end,
    }
    titleRankBtn_ = UI.Button {
        text = "🏆 " .. Locale.T("btn_rank"), variant = "secondary", width = utilBtnW, height = 34, fontSize = isPortrait and 10.5 or 11.5,
        onClick = function() if callbacks_.onClickSfx then callbacks_.onClickSfx() end; MenuModals.OpenLeaderboard() end,
    }
    titleLoreBtn_ = UI.Button {
        text = "📖 " .. Locale.T("btn_lore"), variant = "secondary", width = utilBtnW, height = 34, fontSize = isPortrait and 10.5 or 11.5,
        onClick = function() if callbacks_.onClickSfx then callbacks_.onClickSfx() end; MenuModals.OpenLore() end,
    }
    titleMuteBtn_ = UI.Button {
        text = "SFX", variant = "secondary", width = isPortrait and 54 or 70, height = 34, fontSize = 10.5,
        onClick = function() if callbacks_.onToggleMute then callbacks_.onToggleMute() end end,
    }
    titleLangBtn_ = UI.Button {
        text = Locale.T("btn_lang"), variant = "secondary", width = isPortrait and 44 or 58, height = 34, fontSize = 11.5,
        onClick = function() if callbacks_.onToggleLang then callbacks_.onToggleLang() end end,
    }

    -- Responsive Top Section: Portrait stacks Top Utility Row -> Logo -> Horizontal Hero Cards!
    -- Landscape keeps Top Utility Bar + Centered Logo + Right-Side Vertical Hero Cards!
    local titleTopSection
    if isPortrait then
        titleTopSection = UI.Panel {
            width = "100%", alignItems = "center", gap = 6, pointerEvents = "box-none",
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", justifyContent = "space-between", alignItems = "center", pointerEvents = "box-none",
                    children = {
                        UI.Panel { flexDirection = "row", gap = 4, pointerEvents = "box-none", children = { titleSetBtn_, titleRankBtn_, titleLoreBtn_ } },
                        UI.Panel { flexDirection = "row", gap = 4, pointerEvents = "box-none", children = { titleMuteBtn_, titleLangBtn_ } },
                    },
                },
                titleLogo_,
                UI.Panel { flexDirection = "row", gap = 8, justifyContent = "center", pointerEvents = "box-none", children = { maleCard_, femaleCard_ } },
            },
        }
    else
        titleTopSection = UI.Panel {
            width = "100%", alignItems = "center", pointerEvents = "box-none",
            children = {
                UI.Panel {
                    position = "absolute", top = 0, left = 0, gap = 6, pointerEvents = "box-none",
                    children = { titleSetBtn_, titleRankBtn_, titleLoreBtn_ },
                },
                UI.Panel {
                    position = "absolute", top = 0, right = 0, alignItems = "flex-end", gap = 8, pointerEvents = "box-none",
                    children = {
                        UI.Panel { flexDirection = "row", gap = 6, pointerEvents = "box-none", children = { titleMuteBtn_, titleLangBtn_ } },
                        UI.Panel { gap = 7, pointerEvents = "box-none", children = { maleCard_, femaleCard_ } },
                    },
                },
                titleLogo_,
            },
        }
    end

    titleLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0, pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%", paddingHorizontal = 12, paddingVertical = 10,
                justifyContent = "space-between", alignItems = "center", pointerEvents = "box-none",
                children = {
                    titleTopSection,
                    UI.Panel {
                        width = "100%", alignItems = "center", gap = 7, paddingBottom = 4, pointerEvents = "box-none",
                        children = {
                            UI.Panel { flexDirection = "row", gap = 7, alignItems = "center", pointerEvents = "box-none", children = { btnEasy, btnNormal, btnHard } },
                            titleDiffDescLbl_,
                            titleStartBtn_,
                            titleControlsLbl_,
                        },
                    },
                },
            },
        },
    }

    -- ========================================================================
    -- 2. IN-GAME HUD LAYER (100% NORMAL FLEXBOX FLOW -> ZERO OVERLAP EVER!)
    -- ========================================================================
    local avSize = isPortrait and 40 or 48
    local sanW   = isPortrait and 122 or 150
    hudAvatar_      = HeroAvatarWidget { width = avSize, height = avSize }
    hudHeroNameLbl_ = UI.Label { text = Locale.T("char_male_name"), fontSize = 10, fontWeight = "bold", fontColor = { 196, 212, 232, 235 } }
    hudScoreValLbl_ = UI.Label { text = "0", fontSize = isPortrait and 19 or 22, fontWeight = "bold", fontColor = { 244, 246, 250, 255 } }
    hudDistValLbl_  = UI.Label { text = "0m", fontSize = 11.5, fontColor = { 216, 196, 146, 255 } }
    hudBestValLbl_  = UI.Label { text = "BEST 0", fontSize = 10, fontColor = { 150, 162, 178, 210 } }
    hudBiomeLbl_    = UI.Label { text = Locale.T("biome_slaughter"), fontSize = 10, fontWeight = "bold", fontColor = { 216, 62, 68, 255 } }
    hudHpDiffLbl_   = UI.Label { text = "", fontSize = 10, fontWeight = "bold", fontColor = { 238, 186, 78, 255 } }

    hudSanLbl_    = UI.Label { text = Locale.T("hud_san"), fontSize = 10.5, fontWeight = "bold", fontColor = { 126, 232, 186, 255 } }
    hudSanPctLbl_ = UI.Label { text = "100%", fontSize = 10.5, fontWeight = "bold", fontColor = { 236, 242, 248, 255 } }
    hudSanBar_    = UI.ProgressBar {
        width = "100%", height = "100%", value = 100, max = 100,
        fillColor = { 54, 206, 146, 255 }, trackBgColor = { 18, 22, 28, 225 },
        trail = false, borderRadius = 3,
    }
    local sanBarClip = UI.Panel {
        width = sanW, height = 10, overflow = "hidden", borderRadius = 4,
        backgroundColor = { 18, 22, 28, 225 }, borderWidth = 1, borderColor = { 76, 98, 118, 150 },
        pointerEvents = "none",
        children = { hudSanBar_ },
    }

    local hBtnW = isPortrait and 40 or 48
    hudMuteBtn_  = UI.Button { text = "SFX", variant = "secondary", width = hBtnW, height = 32, fontSize = 10, onClick = function() if callbacks_.onToggleMute then callbacks_.onToggleMute() end end }
    hudLangBtn_  = UI.Button { text = Locale.T("btn_lang"), variant = "secondary", width = hBtnW, height = 32, fontSize = 10, onClick = function() if callbacks_.onToggleLang then callbacks_.onToggleLang() end end }
    hudPauseBtn_ = UI.Button { text = "||", variant = "secondary", width = 36, height = 32, fontSize = 11.5, onClick = function() if callbacks_.onPause then callbacks_.onPause() end end }

    -- Notification Band: Normal-flow children placed DIRECTLY BELOW the Top HUD Row!
    hudEventLbl_ = UI.Label { text = "", fontSize = isPortrait and 11.5 or 13, fontWeight = "bold", fontColor = { 252, 240, 255, 255 }, textAlign = "center" }
    hudEventBox_ = UI.Panel {
        maxWidth = "92%", paddingHorizontal = 12, paddingVertical = 5,
        backgroundColor = { 112, 18, 34, 232 }, borderWidth = 1.3, borderColor = { 246, 92, 108, 240 },
        borderRadius = 6, visible = false, pointerEvents = "none",
        children = { hudEventLbl_ },
    }

    hudWardLbl_ = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", fontColor = { 255, 222, 112, 255 }, textAlign = "center" }
    hudWardBar_ = UI.ProgressBar {
        width = "100%", height = "100%", value = 100, max = 100,
        fillColor = { 248, 202, 72, 255 }, trackBgColor = { 34, 26, 12, 220 },
        trail = false, borderRadius = 3,
    }
    hudWardBox_ = UI.Panel {
        paddingHorizontal = 10, paddingVertical = 4, gap = 3, alignItems = "center",
        backgroundColor = { 56, 40, 10, 222 }, borderWidth = 1.1, borderColor = { 246, 204, 82, 230 },
        borderRadius = 6, visible = false, pointerEvents = "none",
        children = {
            hudWardLbl_,
            UI.Panel { width = 166, height = 6, overflow = "hidden", borderRadius = 3, pointerEvents = "none", children = { hudWardBar_ } },
        },
    }

    hudToastLbl_ = UI.Label { text = "", fontSize = isPortrait and 11.5 or 12.5, fontWeight = "bold", fontColor = { 238, 244, 252, 255 }, textAlign = "center" }
    hudToastBox_ = UI.Panel {
        maxWidth = "88%", paddingHorizontal = 12, paddingVertical = 4,
        backgroundColor = { 10, 14, 22, 214 }, borderWidth = 1, borderColor = { 110, 140, 174, 165 },
        borderRadius = 6, visible = false, pointerEvents = "none",
        children = { hudToastLbl_ },
    }

    hudBatTitleLbl_ = UI.Label { text = Locale.T("hud_battery") .. " 34%", fontSize = 10, fontWeight = "bold", fontColor = { 132, 218, 252, 245 } }
    hudBatBar_ = UI.ProgressBar {
        width = "100%", height = "100%", value = 34, max = 100,
        fillColor = { 58, 198, 248, 255 }, trackBgColor = { 14, 22, 32, 220 }, trail = false, borderRadius = 4,
    }
    hudStrobeBtn_ = UI.Button {
        text = Locale.T("btn_strobe_charge"), variant = "secondary",
        width = 144, height = 50, fontSize = 15,
        onClick = function() if callbacks_.onStrobe then callbacks_.onStrobe() end end,
    }

    hudLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%", padding = 10,
                justifyContent = "space-between", pointerEvents = "box-none",
                children = {
                    -- TOP REGION: Top HUD Row + Non-Overlapping Normal-Flow Notification Band RIGHT BELOW!
                    UI.Panel {
                        width = "100%", gap = 8, pointerEvents = "box-none",
                        children = {
                            UI.Panel {
                                width = "100%", flexDirection = "row", justifyContent = "space-between",
                                alignItems = "flex-start", pointerEvents = "box-none",
                                children = {
                                    UI.Panel {
                                        paddingHorizontal = 7, paddingVertical = 6, gap = 7,
                                        flexDirection = "row", alignItems = "center",
                                        backgroundColor = { 8, 11, 16, 198 },
                                        borderWidth = 1, borderColor = { 128, 36, 46, 145 }, borderRadius = 8,
                                        pointerEvents = "none",
                                        children = {
                                            UI.Panel { alignItems = "center", gap = 2, pointerEvents = "none", children = { hudAvatar_, hudHeroNameLbl_ } },
                                            UI.Panel {
                                                gap = 1, pointerEvents = "none",
                                                children = {
                                                    hudScoreValLbl_,
                                                    UI.Panel { flexDirection = "row", gap = 5, alignItems = "center", pointerEvents = "none", children = { hudDistValLbl_, hudBestValLbl_ } },
                                                    hudBiomeLbl_,
                                                    hudHpDiffLbl_,
                                                },
                                            },
                                        },
                                    },
                                    UI.Panel {
                                        alignItems = "flex-end", gap = 4, pointerEvents = "box-none",
                                        children = {
                                            UI.Panel { flexDirection = "row", gap = 4, pointerEvents = "box-none", children = { hudMuteBtn_, hudLangBtn_, hudPauseBtn_ } },
                                            UI.Panel {
                                                paddingHorizontal = 8, paddingVertical = 6, gap = 4,
                                                backgroundColor = { 8, 11, 16, 198 },
                                                borderWidth = 1, borderColor = { 92, 116, 144, 120 }, borderRadius = 8,
                                                pointerEvents = "none",
                                                children = {
                                                    UI.Panel { width = sanW, flexDirection = "row", justifyContent = "space-between", pointerEvents = "none", children = { hudSanLbl_, hudSanPctLbl_ } },
                                                    sanBarClip,
                                                },
                                            },
                                        },
                                    },
                                },
                            },
                            -- Normal-flow notification band: GUARANTEED below Top HUD Row on EVERY resolution!
                            UI.Panel {
                                width = "100%", alignItems = "center", gap = 5, pointerEvents = "none",
                                children = { hudEventBox_, hudWardBox_, hudToastBox_ },
                            },
                        },
                    },

                    -- BOTTOM RIGHT: Enlarged Strobe Trigger
                    UI.Panel {
                        width = "100%", flexDirection = "row", justifyContent = "flex-end",
                        alignItems = "flex-end", pointerEvents = "box-none",
                        children = {
                            UI.Panel {
                                padding = 8, gap = 4, alignItems = "center",
                                backgroundColor = { 8, 12, 18, 204 },
                                borderWidth = 1, borderColor = { 66, 166, 218, 150 }, borderRadius = 8,
                                pointerEvents = "box-none",
                                children = {
                                    hudBatTitleLbl_,
                                    UI.Panel { width = 144, height = 9, overflow = "hidden", borderRadius = 4, pointerEvents = "none", children = { hudBatBar_ } },
                                    hudStrobeBtn_,
                                },
                            },
                        },
                    },
                },
            },
        },
    }

    -- ========================================================================
    -- 3. SPATIAL RIFT 3-CHOICE BUFF OVERLAY (Portrait=Column, Landscape=Row!)
    -- ========================================================================
    riftTitleLbl_ = UI.Label { text = Locale.T("rift_choice_title"), fontSize = isPortrait and 17 or 20, fontWeight = "bold", fontColor = { 160, 232, 255, 255 }, textAlign = "center" }
    riftSubLbl_   = UI.Label { text = Locale.T("rift_choice_sub"), fontSize = 11, fontColor = { 186, 198, 220, 235 }, textAlign = "center" }
    riftCards_ = {}
    local cardNodes = {}
    for idx = 1, 3 do
        local keyLbl   = UI.Label { text = "[" .. idx .. "]", fontSize = 11, fontWeight = "bold", fontColor = { 150, 216, 255, 230 } }
        local titleLbl = UI.Label { text = "", fontSize = 14.5, fontWeight = "bold", fontColor = { 248, 248, 254, 255 }, textAlign = "center" }
        local descLbl  = UI.Label { text = "", fontSize = 11, fontColor = { 196, 208, 226, 238 }, whiteSpace = "normal", textAlign = "center", width = "100%" }
        local pickBtn  = UI.Button {
            text = "[" .. idx .. "]", variant = "primary",
            backgroundColor = { 34, 88, 128, 240 }, hoverBackgroundColor = { 48, 118, 166, 250 },
            textColor = { 246, 252, 255, 255 }, width = "100%", height = 36, fontSize = 13,
            onClick = function() if callbacks_.onPickBuff then callbacks_.onPickBuff(idx) end end,
        }
        local card
        if isPortrait then
            card = UI.Panel {
                width = "100%", padding = 10, gap = 5, alignItems = "center",
                backgroundColor = { 14, 20, 32, 244 }, borderWidth = 1.5, borderColor = { 84, 184, 238, 205 }, borderRadius = 8,
                children = { titleLbl, descLbl, pickBtn },
            }
        else
            card = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 130, padding = 12, gap = 7, alignItems = "center",
                backgroundColor = { 14, 20, 32, 244 }, borderWidth = 1.5, borderColor = { 84, 184, 238, 205 }, borderRadius = 8,
                children = { keyLbl, titleLbl, descLbl, pickBtn },
            }
        end
        riftCards_[idx] = { btn = pickBtn, titleLbl = titleLbl, descLbl = descLbl, keyLbl = keyLbl }
        cardNodes[#cardNodes + 1] = card
    end

    riftChoiceLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 6, 8, 18, 188 },
        children = {
            UI.Panel {
                width = isPortrait and "92%" or 560, maxWidth = "95%", padding = 16, gap = 10, alignItems = "center",
                backgroundColor = { 10, 14, 24, 248 }, borderWidth = 1.6, borderColor = { 92, 198, 248, 215 }, borderRadius = 10,
                children = {
                    riftTitleLbl_,
                    riftSubLbl_,
                    UI.Panel { width = "100%", flexDirection = isPortrait and "column" or "row", gap = 9, children = cardNodes },
                },
            },
        },
    }

    -- ========================================================================
    -- 4. DESPERATE STRUGGLE 1.2s QTE OVERLAY
    -- ========================================================================
    qteTitleLbl_ = UI.Label { text = Locale.T("qte_title"), fontSize = 19, fontWeight = "bold", fontColor = { 255, 92, 102, 255 }, textAlign = "center" }
    qteTimerLbl_ = UI.Label { text = "1.20s", fontSize = 14, fontWeight = "bold", fontColor = { 255, 226, 132, 255 }, textAlign = "center" }
    qteBar_ = UI.ProgressBar {
        width = "100%", height = "100%", value = 0, max = 100,
        fillColor = { 246, 58, 72, 255 }, trackBgColor = { 34, 12, 16, 235 }, trail = false, borderRadius = 6,
    }
    qteMashBtn_ = UI.Button {
        text = Locale.T("qte_action"), variant = "primary",
        backgroundColor = { 216, 30, 44, 255 }, hoverBackgroundColor = { 246, 52, 66, 255 },
        pressedBackgroundColor = { 164, 18, 28, 255 }, textColor = { 255, 248, 248, 255 },
        borderWidth = 2, borderColor = { 255, 166, 172, 240 },
        width = "100%", height = 62, fontSize = 15,
        onClick = function() if callbacks_.onQteTap then callbacks_.onQteTap() end end,
    }

    qteLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 42, 4, 8, 128 },
        children = {
            UI.Panel {
                width = 330, maxWidth = "92%", padding = 18, gap = 10, alignItems = "center",
                backgroundColor = { 20, 8, 12, 242 }, borderWidth = 2, borderColor = { 244, 52, 66, 240 }, borderRadius = 10,
                children = {
                    qteTitleLbl_,
                    qteTimerLbl_,
                    UI.Panel { width = "100%", height = 16, overflow = "hidden", borderRadius = 6, children = { qteBar_ } },
                    qteMashBtn_,
                },
            },
        },
    }

    -- ========================================================================
    -- 5. PAUSE MODAL LAYER
    -- ========================================================================
    pauseTitleLbl_   = UI.Label { text = Locale.T("hud_paused"), fontSize = 24, fontWeight = "bold", fontColor = { 240, 244, 250, 255 }, textAlign = "center" }
    pauseResumeBtn_  = UI.Button { text = Locale.T("btn_resume"), variant = "primary", backgroundColor = { 188, 28, 40, 255 }, hoverBackgroundColor = { 218, 42, 54, 255 }, textColor = { 255, 248, 248, 255 }, width = 216, height = 44, fontSize = 16, onClick = function() if callbacks_.onResume then callbacks_.onResume() end end }
    pauseRestartBtn_ = UI.Button { text = Locale.T("btn_restart"), variant = "secondary", width = 216, height = 42, fontSize = 15, onClick = function() if callbacks_.onRestart then callbacks_.onRestart() end end }
    pauseTitleBtn_   = UI.Button { text = Locale.T("btn_back_title"), variant = "secondary", width = 216, height = 40, fontSize = 14, onClick = function() if callbacks_.onBackToTitle then callbacks_.onBackToTitle() end end }
    pauseLangBtn_    = UI.Button { text = Locale.T("btn_lang"), variant = "secondary", width = 120, height = 34, fontSize = 13, onClick = function() if callbacks_.onToggleLang then callbacks_.onToggleLang() end end }

    pauseLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 4, 6, 12, 186 },
        children = {
            UI.Panel {
                width = 294, maxWidth = "90%", padding = 20, gap = 10, alignItems = "center",
                backgroundColor = { 12, 14, 20, 244 }, borderWidth = 1.5, borderColor = { 172, 34, 46, 185 }, borderRadius = 10,
                children = { pauseTitleLbl_, pauseResumeBtn_, pauseRestartBtn_, pauseTitleBtn_, pauseLangBtn_ },
            },
        },
    }

    -- ========================================================================
    -- 6. GAME OVER LAYER
    -- ========================================================================
    goAvatar_   = HeroAvatarWidget { width = 56, height = 56, fallen = true }
    goTitleLbl_ = UI.Label { text = Locale.T("gameover_title"), fontSize = 22, fontWeight = "bold", fontColor = { 236, 62, 68, 255 }, textAlign = "left" }
    goRecordLbl_ = UI.Label { text = Locale.T("gameover_new_record"), fontSize = 12, fontWeight = "bold", fontColor = { 255, 214, 88, 255 }, textAlign = "left", visible = false }
    goCauseLbl_  = UI.Label { text = "", fontSize = 11.5, fontColor = { 214, 192, 198, 240 }, textAlign = "left", whiteSpace = "normal", width = "100%" }

    local function MakeStatCell(titleText)
        local tLbl = UI.Label { text = titleText, fontSize = 10.5, fontColor = { 150, 162, 178, 225 }, textAlign = "center" }
        local vLbl = UI.Label { text = "0", fontSize = 20, fontWeight = "bold", fontColor = { 242, 246, 252, 255 }, textAlign = "center" }
        local box = UI.Panel { flexGrow = 1, flexBasis = 0, padding = 8, gap = 2, alignItems = "center", backgroundColor = { 255, 255, 255, 11 }, borderRadius = 6, children = { tLbl, vLbl } }
        return box, tLbl, vLbl
    end
    local c1, c2, c3, c4
    c1, goScoreTitleLbl_, goScoreValLbl_       = MakeStatCell(Locale.T("stat_score"))
    c2, goBestTitleLbl_, goBestValLbl_         = MakeStatCell(Locale.T("stat_best_score"))
    c3, goDistTitleLbl_, goDistValLbl_         = MakeStatCell(Locale.T("stat_distance"))
    c4, goBestDistTitleLbl_, goBestDistValLbl_ = MakeStatCell(Locale.T("stat_best_distance"))

    goExtraStatsLbl_ = UI.Label { text = "", fontSize = 11, fontColor = { 170, 184, 202, 225 }, textAlign = "center", whiteSpace = "normal", width = "100%" }
    goRestartBtn_ = UI.Button {
        text = Locale.T("btn_restart"), variant = "primary",
        backgroundColor = { 192, 28, 40, 255 }, hoverBackgroundColor = { 224, 44, 56, 255 },
        textColor = { 255, 248, 248, 255 }, borderWidth = 1.5, borderColor = { 255, 118, 124, 210 },
        flexGrow = 1, flexBasis = 0, height = 46, fontSize = 15.5,
        onClick = function() if callbacks_.onRestart then callbacks_.onRestart() end end,
    }
    goBackTitleBtn_ = UI.Button {
        text = Locale.T("btn_back_title"), variant = "secondary",
        backgroundColor = { 28, 34, 46, 238 }, hoverBackgroundColor = { 42, 52, 68, 248 },
        textColor = { 222, 230, 242, 255 }, borderWidth = 1.2, borderColor = { 112, 134, 162, 165 },
        flexGrow = 1, flexBasis = 0, height = 46, fontSize = 15,
        onClick = function() if callbacks_.onBackToTitle then callbacks_.onBackToTitle() end end,
    }
    goLangBtn_ = UI.Button { text = Locale.T("btn_lang"), variant = "secondary", width = 84, height = 32, fontSize = 12, onClick = function() if callbacks_.onToggleLang then callbacks_.onToggleLang() end end }

    gameOverLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 6, 4, 10, 200 },
        children = {
            UI.Panel {
                width = 460, maxWidth = "94%", padding = 18, gap = 10, alignItems = "center",
                backgroundColor = { 12, 12, 18, 248 }, borderWidth = 1.5, borderColor = { 198, 38, 48, 212 }, borderRadius = 10,
                children = {
                    UI.Panel { width = "100%", flexDirection = "row", gap = 10, alignItems = "center", children = { goAvatar_, UI.Panel { flexGrow = 1, flexBasis = 0, gap = 2, children = { goTitleLbl_, goRecordLbl_, goCauseLbl_ } } } },
                    UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = { c1, c2 } },
                    UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = { c3, c4 } },
                    goExtraStatsLbl_,
                    UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = { goRestartBtn_, goBackTitleBtn_ } },
                    goLangBtn_,
                },
            },
        },
    }

    root_ = UI.Panel {
        id = "nightmareRoot", width = "100%", height = "100%", pointerEvents = "box-none",
        children = {
            overlay_, hudLayer_, riftChoiceLayer_, qteLayer_,
            titleLayer_, pauseLayer_, gameOverLayer_,
            settingsLayer, rankLayer, loreLayer,
        },
    }
    UI.SetRoot(root_)
end

---@return HorrorOverlay
function GameUI.GetOverlay() return overlay_ end
---@return boolean
function GameUI.IsModalOpen() return MenuModals.IsAnyOpen() end
function GameUI.CloseModals() MenuModals.CloseAll() end
function GameUI.OpenSettings() MenuModals.OpenSettings() end
function GameUI.OpenLeaderboard() MenuModals.OpenLeaderboard() end
function GameUI.OpenLore() MenuModals.OpenLore() end

---@param ready boolean
function GameUI.SetPreloadReady(ready)
    isAudioReady_ = ready
    if titleStartBtn_ ~= nil then
        titleStartBtn_:SetLocked(not ready)
        titleStartBtn_:SetText(ready and Locale.T("btn_start") or Locale.T("btn_loading"))
    end
end

---@param charId string
function GameUI.SetCharacter(charId)
    lastCharId_ = (charId == "female") and "female" or "male"
    if maleCard_   then maleCard_:SetSelected(lastCharId_ == "male") end
    if femaleCard_ then femaleCard_:SetSelected(lastCharId_ == "female") end
    if hudAvatar_  then hudAvatar_:SetCharacter(lastCharId_) end
    if goAvatar_   then goAvatar_:SetCharacter(lastCharId_) end
    if hudHeroNameLbl_ then
        hudHeroNameLbl_:SetText(Locale.T(lastCharId_ == "female" and "char_female_name" or "char_male_name"))
    end
end

---@param diffId string
function GameUI.SetDifficulty(diffId)
    lastDiffId_ = diffId
    lastHp_ = -1
    for id, btn in pairs(diffBtns_) do
        if id == diffId then
            btn:SetStyle({ backgroundColor = { 112, 16, 26, 245 }, textColor = { 255, 242, 244, 255 }, borderColor = { 242, 54, 68, 255 }, borderWidth = 2.0 })
        else
            btn:SetStyle({ backgroundColor = { 16, 20, 28, 220 }, textColor = { 164, 176, 196, 220 }, borderColor = { 70, 86, 110, 145 }, borderWidth = 1.2 })
        end
    end
    if titleDiffDescLbl_ ~= nil then
        titleDiffDescLbl_:SetText(Locale.T("diff_desc_" .. diffId))
        local cfg = Config.DIFFICULTIES[diffId]
        if cfg ~= nil then titleDiffDescLbl_:SetFontColor(cfg.badgeRGBA) end
    end
end

---@param mode string
function GameUI.SetMode(mode)
    local isTitle = (mode == "title" or mode == "loading")
    titleLayer_:SetVisible(isTitle)
    if titleLogo_     then titleLogo_:SetActive(isTitle) end
    if titleStartBtn_ then titleStartBtn_:SetActive(isTitle) end
    if maleCard_      then maleCard_:SetActive(isTitle) end
    if femaleCard_    then femaleCard_:SetActive(isTitle) end
    if not isTitle then MenuModals.CloseAll() end

    hudLayer_:SetVisible(mode == "playing" or mode == "paused" or mode == "rift_choice" or mode == "qte")
    riftChoiceLayer_:SetVisible(mode == "rift_choice")
    qteLayer_:SetVisible(mode == "qte")
    pauseLayer_:SetVisible(mode == "paused")
    gameOverLayer_:SetVisible(mode == "gameover")
end

---@param choices RiftBuffDef[]
function GameUI.ShowRiftChoices(choices)
    riftTitleLbl_:SetText("⚡ " .. Locale.T("rift_choice_title"))
    riftSubLbl_:SetText(Locale.T("rift_choice_sub"))
    local pickLabel = (Locale.GetLang() == "en") and "SELECT" or "選擇強化"
    for i = 1, 3 do
        local c = riftCards_[i]
        local def = choices[i]
        if c and def then
            c.titleLbl:SetText(Locale.T(def.titleKey))
            c.titleLbl:SetFontColor(def.accentRGBA)
            c.descLbl:SetText(Locale.T(def.descKey))
            c.btn:SetText(string.format("[%d] %s", i, pickLabel))
        end
    end
end

---@param remaining number
---@param progress number
function GameUI.UpdateQte(remaining, progress)
    qteTitleLbl_:SetText("🩸 " .. Locale.T("qte_title"))
    qteTimerLbl_:SetText(string.format("%.2fs", math.max(0.0, remaining)))
    qteBar_:SetValue(math.max(0, math.min(100, math.floor(progress * 100 + 0.5))))
    qteMashBtn_:SetText(Locale.T("qte_action"))
end

---@param bestScore integer
---@param bestDistance integer
function GameUI.UpdateBestBanner(bestScore, bestDistance)
    if titleLogo_ then
        local txt = (bestScore > 0 or bestDistance > 0)
            and string.format(Locale.T("best_banner"), math.floor(bestScore), math.floor(bestDistance))
            or ""
        titleLogo_:SetCopy(Locale.T("game_title"), Locale.T("game_subtitle"), txt)
    end
end

---@param muted boolean
function GameUI.SetMuted(muted)
    if titleMuteBtn_ then titleMuteBtn_:SetText(muted and "MUTE" or "SFX") end
    if hudMuteBtn_ then hudMuteBtn_:SetText(muted and "MUTE" or "SFX") end
end

function GameUI.RefreshLocale(bestScore, bestDistance, biomeId)
    GameUI.UpdateBestBanner(bestScore, bestDistance)
    titleStartBtn_:SetText(isAudioReady_ and Locale.T("btn_start") or Locale.T("btn_loading"))
    titleControlsLbl_:SetText(Locale.T("controls_hint"))
    titleLangBtn_:SetText(Locale.T("btn_lang"))
    titleLoreBtn_:SetText("📖 " .. Locale.T("btn_lore"))
    titleRankBtn_:SetText("🏆 " .. Locale.T("btn_rank"))
    titleSetBtn_:SetText("⚙ " .. Locale.T("btn_settings"))

    if maleCard_   then maleCard_:SetCopy(Locale.T("char_male_name"), Locale.T("char_male_role")) end
    if femaleCard_ then femaleCard_:SetCopy(Locale.T("char_female_name"), Locale.T("char_female_role")) end
    GameUI.SetCharacter(lastCharId_)

    if diffBtns_.easy   then diffBtns_.easy:SetText(Locale.T("diff_easy")) end
    if diffBtns_.normal then diffBtns_.normal:SetText(Locale.T("diff_normal")) end
    if diffBtns_.hard   then diffBtns_.hard:SetText(Locale.T("diff_hard")) end
    GameUI.SetDifficulty(lastDiffId_)

    hudSanLbl_:SetText(Locale.T("hud_san"))
    hudLangBtn_:SetText(Locale.T("btn_lang"))
    local bKey = Config.BIOMES[biomeId or 1].key
    hudBiomeLbl_:SetText("● " .. Locale.BiomeName(bKey))
    lastBiomeId_ = biomeId or 1
    lastBatInt_ = -1; lastScore_ = -1; lastDist_ = -1; lastHp_ = -1

    pauseTitleLbl_:SetText(Locale.T("hud_paused"))
    pauseResumeBtn_:SetText(Locale.T("btn_resume"))
    pauseRestartBtn_:SetText(Locale.T("btn_restart"))
    pauseTitleBtn_:SetText(Locale.T("btn_back_title"))
    pauseLangBtn_:SetText(Locale.T("btn_lang"))

    goTitleLbl_:SetText(Locale.T("gameover_title"))
    goRecordLbl_:SetText(Locale.T("gameover_new_record"))
    goScoreTitleLbl_:SetText(Locale.T("stat_score"))
    goBestTitleLbl_:SetText(Locale.T("stat_best_score"))
    goDistTitleLbl_:SetText(Locale.T("stat_distance"))
    goBestDistTitleLbl_:SetText(Locale.T("stat_best_distance"))
    goRestartBtn_:SetText(Locale.T("btn_restart"))
    goBackTitleBtn_:SetText(Locale.T("btn_back_title"))
    goLangBtn_:SetText(Locale.T("btn_lang"))

    MenuModals.RefreshSettingsUI()
    MenuModals.RefreshLeaderboardUI()
    MenuModals.RefreshLoreUI()
    GameUI.ShowGameOver(lastSummary_)
end

---@param summary table
function GameUI.ShowGameOver(summary)
    lastSummary_ = summary
    local cId = summary.charId or lastCharId_
    if goAvatar_ then goAvatar_:SetCharacter(cId) end
    local heroName = Locale.T(cId == "female" and "char_female_name" or "char_male_name")
    goRecordLbl_:SetVisible(summary.isNewRecord == true)
    goCauseLbl_:SetText(string.format("%s (%s) · %s",
        heroName, Locale.T("char_status_dead"), Locale.T(summary.causeKey or "cause_monster")))
    goScoreValLbl_:SetText(tostring(math.floor(summary.score)))
    goBestValLbl_:SetText(tostring(math.floor(summary.bestScore)))
    goDistValLbl_:SetText(string.format("%dm", math.floor(summary.distance)))
    goBestDistValLbl_:SetText(string.format("%dm", math.floor(summary.bestDistance)))
    local diffTag = Locale.T("diff_tag_" .. (summary.diffId or lastDiffId_))
    goExtraStatsLbl_:SetText(string.format(
        "%s: %s   |   %s: %d   |   %s: %d",
        Locale.T("stat_diff"), diffTag,
        Locale.T("stat_portals"), math.floor(summary.portals),
        Locale.T("stat_strobes"), math.floor(summary.strobes)
    ))
end

---@param dt number
---@param state table
function GameUI.UpdateHUD(dt, state)
    if activeToastTimer_ > 0.0 then
        activeToastTimer_ = activeToastTimer_ - dt
        if activeToastTimer_ <= 0.0 then
            if #toastQueue_ > 0 then
                local nxt = table.remove(toastQueue_, 1)
                hudToastLbl_:SetText(nxt.text)
                hudToastLbl_:SetFontColor(nxt.color)
                hudToastBox_:SetVisible(true)
                activeToastTimer_ = (#toastQueue_ > 0) and 0.90 or 1.40
            else
                hudToastBox_:SetVisible(false)
            end
        end
    end

    lastHudRefresh_ = lastHudRefresh_ + dt
    if lastHudRefresh_ < 0.06 then return end
    lastHudRefresh_ = 0.0

    local clampedSan = math.max(0.0, math.min(Config.SAN_MAX, state.san))
    local sanRatio = clampedSan / Config.SAN_MAX
    if hudAvatar_ then hudAvatar_:SetSanRatio(sanRatio) end

    local sc = math.floor(state.score)
    if sc ~= lastScore_ then
        lastScore_ = sc
        hudScoreValLbl_:SetText(tostring(sc))
        hudBestValLbl_:SetText(Locale.T("hud_best") .. " " .. tostring(math.floor(math.max(state.bestScore, sc))))
    end

    local dst = math.floor(state.distance)
    if dst ~= lastDist_ then
        lastDist_ = dst
        hudDistValLbl_:SetText(string.format("%d%s", dst, Locale.T("hud_meter")))
    end

    if state.biomeId ~= lastBiomeId_ then
        lastBiomeId_ = state.biomeId
        local bCfg = Config.BIOMES[state.biomeId]
        hudBiomeLbl_:SetText("● " .. Locale.BiomeName(bCfg.key))
        hudBiomeLbl_:SetFontColor(bCfg.accentRGBA)
    end

    if state.hp ~= lastHp_ or state.maxHp ~= lastMaxHp_ then
        lastHp_ = state.hp
        lastMaxHp_ = state.maxHp
        local dId = state.difficulty or "normal"
        local dTag = Locale.T("diff_tag_" .. dId)
        local dCfg = Config.DIFFICULTIES[dId]
        if state.maxHp <= 1 then
            hudHpDiffLbl_:SetText(string.format("[%s] %s", dTag, Locale.T("hud_onehit")))
        else
            local hearts = string.rep("♥", math.max(0, state.hp)) .. string.rep("♡", math.max(0, state.maxHp - state.hp))
            hudHpDiffLbl_:SetText(string.format("[%s] %s %s", dTag, Locale.T("hud_hp"), hearts))
        end
        if dCfg ~= nil then hudHpDiffLbl_:SetFontColor(dCfg.badgeRGBA) end
    end

    local sanInt = math.max(0, math.min(100, math.floor(clampedSan + 0.5)))
    if sanInt ~= lastSanInt_ then
        lastSanInt_ = sanInt
        hudSanBar_:SetValue(sanInt)
        hudSanPctLbl_:SetText(string.format("%d%%", sanInt))
        if sanInt >= 60 then
            hudSanBar_:SetStyle({ fillColor = { 54, 206, 146, 255 } })
            hudSanLbl_:SetFontColor({ 126, 232, 186, 255 })
        elseif sanInt >= 40 then
            hudSanBar_:SetStyle({ fillColor = { 242, 174, 52, 255 } })
            hudSanLbl_:SetFontColor({ 248, 204, 108, 255 })
        else
            hudSanBar_:SetStyle({ fillColor = { 230, 44, 54, 255 } })
            hudSanLbl_:SetFontColor({ 252, 88, 96, 255 })
        end
    end

    local clampedBat = math.max(0.0, math.min(Config.STROBE_MAX, state.battery))
    local batInt = math.floor(clampedBat + 0.5)
    local ready = (clampedBat >= Config.STROBE_MAX - 0.1)
    if batInt ~= lastBatInt_ or ready ~= lastStrobeReady_ then
        lastBatInt_ = batInt
        lastStrobeReady_ = ready
        hudBatBar_:SetValue(batInt)
        hudBatTitleLbl_:SetText(string.format("%s %d%%", Locale.T("hud_battery"), batInt))
        if ready then
            hudStrobeBtn_:SetText("⚡ " .. Locale.T("btn_strobe_ready"))
            hudStrobeBtn_:SetStyle({ backgroundColor = { 34, 196, 245, 255 }, textColor = { 8, 14, 22, 255 }, borderColor = { 188, 245, 255, 255 }, borderWidth = 2 })
        else
            hudStrobeBtn_:SetText(Locale.T("btn_strobe_charge") .. string.format(" %d%%", batInt))
            hudStrobeBtn_:SetStyle({ backgroundColor = { 26, 32, 44, 210 }, textColor = { 150, 170, 192, 220 }, borderColor = { 66, 102, 134, 140 }, borderWidth = 1 })
        end
    end

    if state.wardTimer > 0.0 then
        hudWardBox_:SetVisible(true)
        hudWardLbl_:SetText(string.format("★ %s  %.1fs", Locale.T("warn_talisman"), state.wardTimer))
        local pct = math.max(0, math.min(100, math.floor((state.wardTimer / math.max(1.0, state.wardMax or Config.SAN_TALISMAN_WARD_TIME)) * 100)))
        hudWardBar_:SetValue(pct)
    else
        hudWardBox_:SetVisible(false)
    end

    local evText = ""
    local evBg = { 82, 18, 112, 220 }
    local evBorder = { 222, 116, 255, 235 }

    if state.activeEvent == "blackout" and state.eventTimer > 0.0 then
        evText = string.format("%s  %.1fs", Locale.T("event_blackout"), state.eventTimer)
        evBg = { 32, 22, 12, 238 }; evBorder = { 252, 206, 68, 245 }
    elseif state.activeEvent == "bloodhand" and state.eventTimer > 0.0 then
        evText = string.format(Locale.T("event_bloodhand") .. "  %.1fs", state.eventLane, state.eventTimer)
        evBg = { 126, 14, 24, 238 }; evBorder = { 255, 86, 98, 250 }
    elseif state.activeEvent == "whispers" and state.eventTimer > 0.0 then
        evText = string.format("%s  %.1fs", Locale.T("event_whispers"), state.eventTimer)
        evBg = { 54, 18, 92, 235 }; evBorder = { 206, 126, 255, 245 }
    elseif state.invertTimer > 0.0 then
        evText = string.format("%s  %.1fs", Locale.T("warn_invert_active"), state.invertTimer)
        evBg = { 118, 20, 148, 235 }; evBorder = { 242, 130, 255, 255 }
    elseif state.invertWarnTimer > 0.0 then
        evText = Locale.T("warn_invert_soon")
        evBg = { 104, 22, 92, 224 }; evBorder = { 236, 102, 184, 240 }
    elseif state.portalBannerTimer > 0.0 then
        evText = Locale.T("portal_entering") .. " · " .. Locale.BiomeName(Config.BIOMES[state.biomeId].key)
        evBg = { 18, 48, 86, 228 }; evBorder = { 96, 206, 248, 245 }
    elseif sanInt < 32 then
        evText = Locale.T("warn_san_low")
        evBg = { 126, 16, 24, 228 }; evBorder = { 248, 82, 88, 245 }
    end

    if evText ~= lastEventText_ then
        lastEventText_ = evText
        if evText == "" then
            hudEventBox_:SetVisible(false)
        else
            hudEventLbl_:SetText(evText)
            hudEventBox_:SetStyle({ backgroundColor = evBg, borderColor = evBorder })
            hudEventBox_:SetVisible(true)
        end
    end
end

function GameUI.Shutdown()
    UI.Shutdown()
end

return GameUI
