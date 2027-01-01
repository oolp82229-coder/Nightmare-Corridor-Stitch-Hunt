-- ============================================================================
-- Game/MenuModals.lua - Responsive Title Screen Modals:
--   1. System Settings (BGM/SFX sliders, Touch Sensitivity, Graphics Mode, Vibration)
--   2. Top-10 Escape Leaderboard (with 5 Horror NPCs + Player Records)
--   3. Horror Archives & Monster Bestiary (6 Unlockable Lore Dossiers)
-- ============================================================================

local UI = require("urhox-libs/UI")
local Config = require("Game.Config")
local Locale = require("Game.Locale")
local SaveData = require("Game.SaveData")

local MenuModals = {}

---@type fun()|nil
local onSettingsChanged_ = nil
---@type fun()|nil
local onClickSfx_ = nil

---@type Panel
local settingsLayer_
---@type Panel
local rankLayer_
---@type Panel
local loreLayer_

-- Settings controls
---@type Label
local setTitleLbl_
---@type Label
local setBgmTitleLbl_
---@type Label
local setBgmPctLbl_
---@type ProgressBar
local setBgmBar_
---@type Label
local setSfxTitleLbl_
---@type Label
local setSfxPctLbl_
---@type ProgressBar
local setSfxBar_
---@type Label
local setSensTitleLbl_
---@type table<string, Button>
local sensBtns_ = {}
---@type Label
local setGfxTitleLbl_
---@type table<string, Button>
local gfxBtns_ = {}
---@type Label
local setVibTitleLbl_
---@type Button
local vibBtn_
---@type Button
local setCloseBtn_

-- Leaderboard controls
---@type Label
local rankTitleLbl_
---@type Label
local rankSubLbl_
---@type ScrollView
local rankListBox_
---@type Button
local rankCloseBtn_
---@type { row: Panel, posLbl: Label, heroLbl: Label, diffLbl: Label, distLbl: Label, scoreLbl: Label }[]
local rankRows_ = {}

-- Lore controls
---@type Label
local loreTitleLbl_
---@type Label
local loreProgLbl_
---@type Button
local loreCloseBtn_
---@type { card: Panel, titleLbl: Label, bodyLbl: Label }[]
local loreCards_ = {}

local function ClickSfx()
    if onClickSfx_ then onClickSfx_() end
end

local function ApplyActiveStyle(btn, active)
    if active then
        btn:SetStyle({
            backgroundColor = { 132, 22, 34, 248 },
            textColor = { 255, 244, 246, 255 },
            borderColor = { 246, 68, 80, 255 },
            borderWidth = 1.6,
        })
    else
        btn:SetStyle({
            backgroundColor = { 22, 26, 36, 232 },
            textColor = { 174, 186, 204, 230 },
            borderColor = { 76, 92, 116, 150 },
            borderWidth = 1.0,
        })
    end
end

function MenuModals.RefreshSettingsUI()
    local s = SaveData.GetSettings()
    local bgmPct = math.floor(s.bgmVolume * 100 + 0.5)
    local sfxPct = math.floor(s.sfxVolume * 100 + 0.5)

    setTitleLbl_:SetText("⚙  " .. Locale.T("settings_title"))
    setBgmTitleLbl_:SetText(Locale.T("set_bgm"))
    setBgmPctLbl_:SetText(string.format("%d%%", bgmPct))
    setBgmBar_:SetValue(math.max(0, math.min(100, bgmPct)))

    setSfxTitleLbl_:SetText(Locale.T("set_sfx"))
    setSfxPctLbl_:SetText(string.format("%d%%", sfxPct))
    setSfxBar_:SetValue(math.max(0, math.min(100, sfxPct)))

    setSensTitleLbl_:SetText(Locale.T("set_sens"))
    for k, btn in pairs(sensBtns_) do
        btn:SetText(Locale.T("sens_" .. k))
        ApplyActiveStyle(btn, s.touchSens == k)
    end

    setGfxTitleLbl_:SetText(Locale.T("set_gfx"))
    for k, btn in pairs(gfxBtns_) do
        btn:SetText(Locale.T("gfx_" .. k))
        ApplyActiveStyle(btn, s.graphicsMode == k)
    end

    setVibTitleLbl_:SetText(Locale.T("set_vib"))
    vibBtn_:SetText(s.vibration and Locale.T("opt_on") or Locale.T("opt_off"))
    ApplyActiveStyle(vibBtn_, s.vibration)
    setCloseBtn_:SetText(Locale.T("btn_close"))
end

function MenuModals.RefreshLeaderboardUI()
    rankTitleLbl_:SetText("🏆  " .. Locale.T("rank_title"))
    rankSubLbl_:SetText(Locale.T("rank_sub"))
    rankCloseBtn_:SetText(Locale.T("btn_close"))

    local list = SaveData.GetLeaderboard()
    local isEn = (Locale.GetLang() == "en")
    for i = 1, 10 do
        local r = rankRows_[i]
        local entry = list[i]
        if entry ~= nil then
            r.row:SetVisible(true)
            r.posLbl:SetText("#" .. tostring(i))
            r.heroLbl:SetText(isEn and entry.nameEn or entry.nameZh)
            r.diffLbl:SetText(Locale.T("diff_tag_" .. entry.diffId))
            r.distLbl:SetText(string.format("%dm", entry.distance))
            r.scoreLbl:SetText(tostring(entry.score))

            if not entry.isNpc then
                r.row:SetStyle({ backgroundColor = { 82, 20, 30, 220 }, borderColor = { 236, 72, 84, 210 }, borderWidth = 1.2 })
                r.heroLbl:SetFontColor({ 255, 224, 150, 255 })
            elseif i == 1 then
                r.row:SetStyle({ backgroundColor = { 34, 28, 22, 210 }, borderColor = { 218, 174, 72, 160 }, borderWidth = 1.0 })
                r.heroLbl:SetFontColor({ 238, 214, 158, 255 })
            else
                r.row:SetStyle({ backgroundColor = { 18, 22, 30, 205 }, borderColor = { 66, 80, 102, 100 }, borderWidth = 1.0 })
                r.heroLbl:SetFontColor({ 208, 218, 232, 240 })
            end
            local dCfg = Config.DIFFICULTIES[entry.diffId]
            if dCfg then r.diffLbl:SetFontColor(dCfg.badgeRGBA) end
        else
            r.row:SetVisible(false)
        end
    end
end

function MenuModals.RefreshLoreUI()
    local got, total = SaveData.GetLoreProgress()
    loreTitleLbl_:SetText("📖  " .. Locale.T("lore_title"))
    loreProgLbl_:SetText(string.format(Locale.T("lore_progress"), got, total))
    loreCloseBtn_:SetText(Locale.T("btn_close"))

    for i = 1, #Config.LORE_IDS do
        local id = Config.LORE_IDS[i]
        local c = loreCards_[i]
        local unlocked = SaveData.IsLoreUnlocked(id)
        if unlocked then
            c.titleLbl:SetText("✓  " .. Locale.T(id .. "_title"))
            c.titleLbl:SetFontColor({ 248, 208, 118, 255 })
            c.bodyLbl:SetText(Locale.T(id .. "_body"))
            c.bodyLbl:SetFontColor({ 218, 224, 236, 242 })
            c.card:SetStyle({ backgroundColor = { 30, 18, 28, 232 }, borderColor = { 212, 134, 248, 185 }, borderWidth = 1.2 })
        else
            c.titleLbl:SetText("🔒  " .. Locale.T(id .. "_title"))
            c.titleLbl:SetFontColor({ 134, 144, 162, 210 })
            c.bodyLbl:SetText(Locale.T("lore_locked"))
            c.bodyLbl:SetFontColor({ 118, 128, 146, 190 })
            c.card:SetStyle({ backgroundColor = { 16, 18, 26, 210 }, borderColor = { 62, 74, 96, 120 }, borderWidth = 1.0 })
        end
    end
end

---@param onSettingsChanged fun()
---@param onClickSfx fun()
---@return Panel settingsLayer, Panel rankLayer, Panel loreLayer
function MenuModals.Build(onSettingsChanged, onClickSfx)
    onSettingsChanged_ = onSettingsChanged
    onClickSfx_ = onClickSfx

    -- ========================================================================
    -- 1. SYSTEM SETTINGS MODAL
    -- ========================================================================
    setTitleLbl_ = UI.Label { text = "", fontSize = 20, fontWeight = "bold", fontColor = { 244, 246, 252, 255 } }

    local function StepVol(field, delta)
        ClickSfx()
        local s = SaveData.GetSettings()
        local cur = (field == "bgmVolume") and s.bgmVolume or s.sfxVolume
        local nxt = math.max(0.0, math.min(1.0, math.floor((cur + delta) * 10 + 0.5) / 10.0))
        local patch = {}
        patch[field] = nxt
        SaveData.UpdateSettings(patch)
        MenuModals.RefreshSettingsUI()
        if onSettingsChanged_ then onSettingsChanged_() end
    end

    setBgmTitleLbl_ = UI.Label { text = "", fontSize = 13, fontColor = { 210, 220, 234, 245 } }
    setBgmPctLbl_   = UI.Label { text = "85%", fontSize = 12, fontWeight = "bold", fontColor = { 248, 196, 108, 255 }, width = 42, textAlign = "right" }
    setBgmBar_      = UI.ProgressBar { width = "100%", height = "100%", value = 85, max = 100, fillColor = { 218, 56, 68, 255 }, trackBgColor = { 20, 24, 34, 230 }, trail = false, borderRadius = 4 }

    setSfxTitleLbl_ = UI.Label { text = "", fontSize = 13, fontColor = { 210, 220, 234, 245 } }
    setSfxPctLbl_   = UI.Label { text = "90%", fontSize = 12, fontWeight = "bold", fontColor = { 126, 226, 248, 255 }, width = 42, textAlign = "right" }
    setSfxBar_      = UI.ProgressBar { width = "100%", height = "100%", value = 90, max = 100, fillColor = { 62, 196, 238, 255 }, trackBgColor = { 20, 24, 34, 230 }, trail = false, borderRadius = 4 }

    setSensTitleLbl_ = UI.Label { text = "", fontSize = 13, fontColor = { 210, 220, 234, 245 } }
    sensBtns_ = {}
    for _, k in ipairs({ "low", "medium", "high" }) do
        sensBtns_[k] = UI.Button {
            text = k, variant = "secondary", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
            onClick = function()
                ClickSfx()
                SaveData.UpdateSettings({ touchSens = k })
                MenuModals.RefreshSettingsUI()
                if onSettingsChanged_ then onSettingsChanged_() end
            end,
        }
    end

    setGfxTitleLbl_ = UI.Label { text = "", fontSize = 13, fontColor = { 210, 220, 234, 245 } }
    gfxBtns_ = {}
    for _, k in ipairs({ "power", "cinematic" }) do
        gfxBtns_[k] = UI.Button {
            text = k, variant = "secondary", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12,
            onClick = function()
                ClickSfx()
                SaveData.UpdateSettings({ graphicsMode = k })
                MenuModals.RefreshSettingsUI()
                if onSettingsChanged_ then onSettingsChanged_() end
            end,
        }
    end

    setVibTitleLbl_ = UI.Label { text = "", fontSize = 13, fontColor = { 210, 220, 234, 245 } }
    vibBtn_ = UI.Button {
        text = "ON", variant = "secondary", width = 110, height = 34, fontSize = 13,
        onClick = function()
            ClickSfx()
            SaveData.UpdateSettings({ vibration = not SaveData.GetSettings().vibration })
            MenuModals.RefreshSettingsUI()
            if onSettingsChanged_ then onSettingsChanged_() end
        end,
    }

    setCloseBtn_ = UI.Button {
        text = Locale.T("btn_close"), variant = "primary",
        backgroundColor = { 182, 28, 40, 255 }, hoverBackgroundColor = { 214, 42, 54, 255 },
        textColor = { 255, 246, 248, 255 }, width = 180, height = 40, fontSize = 15,
        onClick = function() ClickSfx(); settingsLayer_:SetVisible(false) end,
    }

    settingsLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 4, 6, 12, 206 },
        children = {
            UI.Panel {
                width = 430, maxWidth = "92%", padding = 20, gap = 12, alignItems = "center",
                backgroundColor = { 12, 15, 24, 248 },
                borderWidth = 1.5, borderColor = { 188, 44, 56, 200 }, borderRadius = 10,
                children = {
                    setTitleLbl_,
                    -- BGM row
                    UI.Panel {
                        width = "100%", gap = 4,
                        children = {
                            UI.Panel { width = "100%", flexDirection = "row", justifyContent = "space-between", children = { setBgmTitleLbl_, setBgmPctLbl_ } },
                            UI.Panel {
                                width = "100%", flexDirection = "row", gap = 8, alignItems = "center",
                                children = {
                                    UI.Button { text = "-", variant = "secondary", width = 38, height = 32, fontSize = 16, onClick = function() StepVol("bgmVolume", -0.1) end },
                                    UI.Panel { flexGrow = 1, flexBasis = 0, height = 10, overflow = "hidden", borderRadius = 4, children = { setBgmBar_ } },
                                    UI.Button { text = "+", variant = "secondary", width = 38, height = 32, fontSize = 16, onClick = function() StepVol("bgmVolume",  0.1) end },
                                },
                            },
                        },
                    },
                    -- SFX row
                    UI.Panel {
                        width = "100%", gap = 4,
                        children = {
                            UI.Panel { width = "100%", flexDirection = "row", justifyContent = "space-between", children = { setSfxTitleLbl_, setSfxPctLbl_ } },
                            UI.Panel {
                                width = "100%", flexDirection = "row", gap = 8, alignItems = "center",
                                children = {
                                    UI.Button { text = "-", variant = "secondary", width = 38, height = 32, fontSize = 16, onClick = function() StepVol("sfxVolume", -0.1) end },
                                    UI.Panel { flexGrow = 1, flexBasis = 0, height = 10, overflow = "hidden", borderRadius = 4, children = { setSfxBar_ } },
                                    UI.Button { text = "+", variant = "secondary", width = 38, height = 32, fontSize = 16, onClick = function() StepVol("sfxVolume",  0.1) end },
                                },
                            },
                        },
                    },
                    -- Touch sensitivity
                    UI.Panel {
                        width = "100%", gap = 5,
                        children = {
                            setSensTitleLbl_,
                            UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = { sensBtns_.low, sensBtns_.medium, sensBtns_.high } },
                        },
                    },
                    -- Graphics quality
                    UI.Panel {
                        width = "100%", gap = 5,
                        children = {
                            setGfxTitleLbl_,
                            UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = { gfxBtns_.power, gfxBtns_.cinematic } },
                        },
                    },
                    -- Vibration
                    UI.Panel {
                        width = "100%", flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                        children = { setVibTitleLbl_, vibBtn_ },
                    },
                    setCloseBtn_,
                },
            },
        },
    }

    -- ========================================================================
    -- 2. TOP-10 ESCAPE LEADERBOARD MODAL
    -- ========================================================================
    rankTitleLbl_ = UI.Label { text = "", fontSize = 20, fontWeight = "bold", fontColor = { 252, 214, 110, 255 } }
    rankSubLbl_   = UI.Label { text = "", fontSize = 11, fontColor = { 166, 178, 198, 225 } }
    rankRows_ = {}
    local rowChildren = {}
    for i = 1, 10 do
        local posLbl   = UI.Label { text = "#" .. i, fontSize = 12, fontWeight = "bold", fontColor = { 242, 194, 96, 255 }, width = 32 }
        local heroLbl  = UI.Label { text = "", fontSize = 12, fontWeight = "bold", fontColor = { 226, 232, 244, 255 }, flexGrow = 1, flexBasis = 0 }
        local diffLbl  = UI.Label { text = "", fontSize = 11, fontWeight = "bold", fontColor = { 238, 186, 78, 255 }, width = 56, textAlign = "center" }
        local distLbl  = UI.Label { text = "0m", fontSize = 12, fontColor = { 156, 214, 245, 245 }, width = 62, textAlign = "right" }
        local scoreLbl = UI.Label { text = "0", fontSize = 13, fontWeight = "bold", fontColor = { 250, 250, 254, 255 }, width = 76, textAlign = "right" }
        local row = UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center", paddingHorizontal = 10, paddingVertical = 5,
            backgroundColor = { 18, 22, 30, 205 }, borderRadius = 5,
            children = { posLbl, heroLbl, diffLbl, distLbl, scoreLbl },
        }
        rankRows_[i] = { row = row, posLbl = posLbl, heroLbl = heroLbl, diffLbl = diffLbl, distLbl = distLbl, scoreLbl = scoreLbl }
        rowChildren[#rowChildren + 1] = row
    end

    rankListBox_ = UI.ScrollView {
        width = "100%", height = 285,
        children = {
            UI.Panel { width = "100%", gap = 5, children = rowChildren },
        },
    }
    rankCloseBtn_ = UI.Button {
        text = Locale.T("btn_close"), variant = "primary",
        backgroundColor = { 182, 28, 40, 255 }, hoverBackgroundColor = { 214, 42, 54, 255 },
        textColor = { 255, 246, 248, 255 }, width = 180, height = 40, fontSize = 15,
        onClick = function() ClickSfx(); rankLayer_:SetVisible(false) end,
    }

    rankLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 4, 6, 12, 206 },
        children = {
            UI.Panel {
                width = 480, maxWidth = "94%", padding = 20, gap = 10, alignItems = "center",
                backgroundColor = { 12, 15, 24, 248 },
                borderWidth = 1.5, borderColor = { 226, 174, 72, 200 }, borderRadius = 10,
                children = { rankTitleLbl_, rankSubLbl_, rankListBox_, rankCloseBtn_ },
            },
        },
    }

    -- ========================================================================
    -- 3. HORROR ARCHIVES & MONSTER BESTIARY MODAL
    -- ========================================================================
    loreTitleLbl_ = UI.Label { text = "", fontSize = 20, fontWeight = "bold", fontColor = { 228, 152, 255, 255 } }
    loreProgLbl_  = UI.Label { text = "", fontSize = 11, fontColor = { 184, 194, 212, 232 } }
    loreCards_ = {}
    local loreItems = {}
    for i = 1, #Config.LORE_IDS do
        local tLbl = UI.Label { text = "", fontSize = 13, fontWeight = "bold", fontColor = { 248, 208, 118, 255 }, width = "100%" }
        local bLbl = UI.Label { text = "", fontSize = 11.5, fontColor = { 210, 218, 232, 235 }, whiteSpace = "normal", width = "100%" }
        local card = UI.Panel {
            width = "100%", padding = 10, gap = 4,
            backgroundColor = { 18, 18, 28, 224 }, borderRadius = 6,
            children = { tLbl, bLbl },
        }
        loreCards_[i] = { card = card, titleLbl = tLbl, bodyLbl = bLbl }
        loreItems[#loreItems + 1] = card
    end

    local loreScroll = UI.ScrollView {
        width = "100%", height = 285,
        children = {
            UI.Panel { width = "100%", gap = 8, children = loreItems },
        },
    }
    loreCloseBtn_ = UI.Button {
        text = Locale.T("btn_close"), variant = "primary",
        backgroundColor = { 182, 28, 40, 255 }, hoverBackgroundColor = { 214, 42, 54, 255 },
        textColor = { 255, 246, 248, 255 }, width = 180, height = 40, fontSize = 15,
        onClick = function() ClickSfx(); loreLayer_:SetVisible(false) end,
    }

    loreLayer_ = UI.Panel {
        width = "100%", height = "100%", position = "absolute", top = 0, left = 0,
        visible = false, justifyContent = "center", alignItems = "center",
        backgroundColor = { 4, 6, 12, 206 },
        children = {
            UI.Panel {
                width = 490, maxWidth = "94%", padding = 20, gap = 10, alignItems = "center",
                backgroundColor = { 12, 14, 22, 248 },
                borderWidth = 1.5, borderColor = { 188, 96, 238, 205 }, borderRadius = 10,
                children = { loreTitleLbl_, loreProgLbl_, loreScroll, loreCloseBtn_ },
            },
        },
    }

    MenuModals.RefreshSettingsUI()
    MenuModals.RefreshLeaderboardUI()
    MenuModals.RefreshLoreUI()

    return settingsLayer_, rankLayer_, loreLayer_
end

function MenuModals.OpenSettings()
    rankLayer_:SetVisible(false)
    loreLayer_:SetVisible(false)
    MenuModals.RefreshSettingsUI()
    settingsLayer_:SetVisible(true)
end

function MenuModals.OpenLeaderboard()
    settingsLayer_:SetVisible(false)
    loreLayer_:SetVisible(false)
    MenuModals.RefreshLeaderboardUI()
    rankLayer_:SetVisible(true)
end

function MenuModals.OpenLore()
    settingsLayer_:SetVisible(false)
    rankLayer_:SetVisible(false)
    MenuModals.RefreshLoreUI()
    loreLayer_:SetVisible(true)
end

function MenuModals.CloseAll()
    if settingsLayer_ then settingsLayer_:SetVisible(false) end
    if rankLayer_     then rankLayer_:SetVisible(false) end
    if loreLayer_     then loreLayer_:SetVisible(false) end
end

---@return boolean
function MenuModals.IsAnyOpen()
    return (settingsLayer_ ~= nil and settingsLayer_:IsVisible())
        or (rankLayer_ ~= nil and rankLayer_:IsVisible())
        or (loreLayer_ ~= nil and loreLayer_:IsVisible())
end

return MenuModals
