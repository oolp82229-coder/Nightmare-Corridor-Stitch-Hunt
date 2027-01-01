-- ============================================================================
-- Game/InputManager.lua - Subway-Surfers-Grade Cross-Platform Input Manager
-- Guaranteed 1-Swipe = EXACTLY 1-Lane Precision + Zero Ghost-Mouse Double Fire:
--   * Built on urhox-libs/UI unified PointerEvent pipeline (Touch + Mouse)
--   * Same-Direction Lock per Touch + Tip-Following Anchor:
--       - One long swipe Left (even 200dp across screen!) triggers "left"
--         EXACTLY ONCE -> moves EXACTLY 1 lane (NEVER slides to the edge!)
--       - Continuing further in the locked direction advances the anchor tip
--         silently so orthogonal combos ("Left -> Slide", "Right -> Jump") or
--         deliberate reversals ("Left -> sharp Right") trigger cleanly WITHOUT
--         lifting the finger!
--   * 600ms Ghost-Mouse Suppression: prevents mobile WebViews/browsers from
--     firing both Touch AND emulated Mouse events for the same finger!
--   * 1-Frame Fast-Flick Rescue on PointerUp (only when no swipe fired yet)
--   * 150ms TTL Input Buffer Queue + strict UI button hit-test isolation!
-- ============================================================================

local UI = require("urhox-libs/UI")
local Config = require("Game.Config")

local InputManager = {}

local QUEUE_CAP = 20
---@type string[]
local qActions_ = {}
---@type number[]
local qExpires_ = {}
local qHead_ = 1
local qTail_ = 1
local qCount_ = 0

local clock_ = 0.0
local lastTouchClock_ = -10.0

-- DPI-independent thresholds in UI base pixels (consistent on 1x PC & 3x Retina phone!)
local SENS_DP = {
    low    = 40.0,
    medium = 28.0,
    high   = 18.0,
}
local swipeThresholdDp_ = SENS_DP.medium

local gameplaySwipeEnabled_ = false
local qteModeEnabled_ = false

-- Single-finger gesture tracker with Same-Direction Lock + Tip-Following Anchor!
local activePointerId_ = nil
local anchorBx_ = 0.0
local anchorBy_ = 0.0
---@type string|nil "left" | "right" | "jump" | "slide" | nil
local lastSwipeDir_ = nil
local chainCooldown_ = 0.0

local pointerListenerIds_ = {}
---@type fun()|nil
local onFirstGesture_ = nil

---@param action string
---@param ttl? number
local function PushAction(action, ttl)
    if qCount_ >= QUEUE_CAP then
        qHead_ = (qHead_ % QUEUE_CAP) + 1
        qCount_ = qCount_ - 1
    end
    qActions_[qTail_] = action
    qExpires_[qTail_] = clock_ + (ttl or Config.INPUT_BUFFER_WINDOW)
    qTail_ = (qTail_ % QUEUE_CAP) + 1
    qCount_ = qCount_ + 1
end

---@param screenX number
---@param screenY number
---@return number bx, number by
local function ToBasePx(screenX, screenY)
    local s = UI.GetScale()
    if s == nil or s <= 0.01 then s = 1.0 end
    return screenX / s, screenY / s
end

---@param bx number
---@param by number
---@return boolean
local function IsOverInteractiveUI(bx, by)
    return UI.FindWidgetAt(bx, by) ~= nil
end

---@param event PointerEvent
---@return boolean
local function IsGhostMouseEvent(event)
    if event.pointerType == "touch" then
        lastTouchClock_ = clock_
        return false
    end
    -- Suppress compatibility mouse events emitted by mobile browsers after touch!
    if event.pointerType == "mouse" and (clock_ - lastTouchClock_) < 0.60 then
        return true
    end
    return false
end

--- Advance the anchor tip silently along an already-fired direction so:
---   (1) One long swipe NEVER double-triggers the same lane direction!
---   (2) Bending 90 deg ("Left -> Slide") or reversing sharply triggers immediately!
---@param bx number
---@param by number
local function FollowLockedDirectionTip(bx, by)
    if lastSwipeDir_ == "left" and bx < anchorBx_ then
        anchorBx_ = bx
    elseif lastSwipeDir_ == "right" and bx > anchorBx_ then
        anchorBx_ = bx
    elseif lastSwipeDir_ == "jump" and by < anchorBy_ then
        anchorBy_ = by
    elseif lastSwipeDir_ == "slide" and by > anchorBy_ then
        anchorBy_ = by
    end
end

---@param bx number
---@param by number
---@param minMult number 1.0 on PointerMove, 0.68 on PointerUp fast-flick rescue
local function EvaluateSwipe(bx, by, minMult)
    if qteModeEnabled_ then
        if chainCooldown_ <= 0.0 then
            local dx = bx - anchorBx_
            local dy = by - anchorBy_
            if math.abs(dx) >= swipeThresholdDp_ * 0.75 or math.abs(dy) >= swipeThresholdDp_ * 0.75 then
                PushAction("qte_tap", 0.25)
                anchorBx_, anchorBy_ = bx, by
                chainCooldown_ = 0.06
            end
        end
        return
    end

    -- Silently follow furthest stroke tip along locked axis so same direction NEVER repeats!
    FollowLockedDirectionTip(bx, by)

    if chainCooldown_ > 0.0 then return end

    local dx = bx - anchorBx_
    local dy = by - anchorBy_
    local absX = math.abs(dx)
    local absY = math.abs(dy)
    local thr = swipeThresholdDp_ * minMult

    if absX < thr and absY < thr then return end

    ---@type string
    local dir
    if absX > absY then
        dir = (dx > 0) and "right" or "left"
    else
        dir = (dy < 0) and "jump" or "slide"
    end

    -- HARD GUARANTEE: Never fire the SAME direction twice during a single continuous touch!
    if dir == lastSwipeDir_ then
        anchorBx_ = bx
        anchorBy_ = by
        return
    end

    -- Require slightly stronger deliberate motion (1.2x) for an opposite-axis reversal without lift
    if (lastSwipeDir_ == "left" and dir == "right")
        or (lastSwipeDir_ == "right" and dir == "left")
        or (lastSwipeDir_ == "jump" and dir == "slide")
        or (lastSwipeDir_ == "slide" and dir == "jump") then
        local mag = (absX > absY) and absX or absY
        if mag < swipeThresholdDp_ * 1.20 then
            return
        end
    end

    PushAction(dir)
    lastSwipeDir_ = dir
    anchorBx_ = bx
    anchorBy_ = by
    chainCooldown_ = 0.075
end

---@param event PointerEvent
local function OnGlobalPointerDown(event)
    if IsGhostMouseEvent(event) then return end
    if onFirstGesture_ then onFirstGesture_() end
    if not gameplaySwipeEnabled_ and not qteModeEnabled_ then return end

    if event.pointerType == "mouse" and event.button ~= MOUSEB_LEFT then
        return
    end

    local bx, by = ToBasePx(event.x, event.y)

    if qteModeEnabled_ then
        PushAction("qte_tap", 0.25)
        if activePointerId_ == nil then
            activePointerId_ = event.pointerId
            anchorBx_ = bx
            anchorBy_ = by
            lastSwipeDir_ = nil
        end
        return
    end

    if IsOverInteractiveUI(bx, by) then
        return
    end

    if activePointerId_ == nil then
        activePointerId_ = event.pointerId
        anchorBx_ = bx
        anchorBy_ = by
        lastSwipeDir_ = nil
        chainCooldown_ = 0.0
    end
end

---@param event PointerEvent
local function OnGlobalPointerMove(event)
    if IsGhostMouseEvent(event) then return end
    if activePointerId_ == nil or event.pointerId ~= activePointerId_ then return end
    if not gameplaySwipeEnabled_ and not qteModeEnabled_ then
        activePointerId_ = nil
        lastSwipeDir_ = nil
        return
    end
    local bx, by = ToBasePx(event.x, event.y)
    EvaluateSwipe(bx, by, 1.0)
end

---@param event PointerEvent
local function OnGlobalPointerUp(event)
    if IsGhostMouseEvent(event) then return end
    if activePointerId_ == nil or event.pointerId ~= activePointerId_ then return end
    -- Fast-flick rescue ONLY if NO swipe has fired yet during this touch (never double-fires!)
    if (gameplaySwipeEnabled_ or qteModeEnabled_) and lastSwipeDir_ == nil then
        local bx, by = ToBasePx(event.x, event.y)
        EvaluateSwipe(bx, by, 0.68)
    end
    activePointerId_ = nil
    lastSwipeDir_ = nil
end

---@param event PointerEvent
local function OnGlobalPointerCancel(event)
    if activePointerId_ ~= nil and event.pointerId == activePointerId_ then
        activePointerId_ = nil
        lastSwipeDir_ = nil
    end
end

---@param firstGestureCb fun()
function InputManager.Init(firstGestureCb)
    onFirstGesture_ = firstGestureCb
    InputManager.Shutdown()
    InputManager.Reset()

    pointerListenerIds_[1] = { "PointerDown",   UI.Input.On("PointerDown",   OnGlobalPointerDown,   10) }
    pointerListenerIds_[2] = { "PointerMove",   UI.Input.On("PointerMove",   OnGlobalPointerMove,   10) }
    pointerListenerIds_[3] = { "PointerUp",     UI.Input.On("PointerUp",     OnGlobalPointerUp,     10) }
    pointerListenerIds_[4] = { "PointerCancel", UI.Input.On("PointerCancel", OnGlobalPointerCancel, 10) }

    SubscribeToEvent("KeyDown", "InputManager_OnKeyDown")
end

function InputManager.Shutdown()
    for i = 1, #pointerListenerIds_ do
        local rec = pointerListenerIds_[i]
        if rec then UI.Input.Off(rec[1], rec[2]) end
    end
    pointerListenerIds_ = {}
end

function InputManager.Reset()
    qHead_ = 1
    qTail_ = 1
    qCount_ = 0
    activePointerId_ = nil
    lastSwipeDir_ = nil
    chainCooldown_ = 0.0
end

---@param level string "low" | "medium" | "high"
function InputManager.SetSensitivity(level)
    swipeThresholdDp_ = SENS_DP[level] or SENS_DP.medium
end

---@param enabled boolean
function InputManager.SetGameplaySwipeEnabled(enabled)
    gameplaySwipeEnabled_ = enabled
    if not enabled and not qteModeEnabled_ then
        activePointerId_ = nil
        lastSwipeDir_ = nil
    end
end

---@param enabled boolean
function InputManager.SetQteMode(enabled)
    qteModeEnabled_ = enabled
    if not enabled and not gameplaySwipeEnabled_ then
        activePointerId_ = nil
        lastSwipeDir_ = nil
    end
end

---@param dt number
function InputManager.Tick(dt)
    clock_ = clock_ + dt
    if chainCooldown_ > 0.0 then
        chainCooldown_ = math.max(0.0, chainCooldown_ - dt)
    end
end

---@return string|nil
function InputManager.PeekAction()
    while qCount_ > 0 do
        if qExpires_[qHead_] >= clock_ then
            return qActions_[qHead_]
        end
        qHead_ = (qHead_ % QUEUE_CAP) + 1
        qCount_ = qCount_ - 1
    end
    return nil
end

---@return string|nil
function InputManager.PopAction()
    local act = InputManager.PeekAction()
    if act == nil then return nil end
    qHead_ = (qHead_ % QUEUE_CAP) + 1
    qCount_ = qCount_ - 1
    return act
end

---@param action string
function InputManager.InjectAction(action)
    PushAction(action, 0.20)
end

-- ============================================================================
-- Keyboard Handler
-- ============================================================================

---@param eventType string
---@param eventData KeyDownEventData
function InputManager_OnKeyDown(eventType, eventData)
    if onFirstGesture_ then onFirstGesture_() end
    if eventData:GetBool("Repeat") then return end

    local key = eventData:GetInt("Key")
    if qteModeEnabled_ then
        if key == KEY_SPACE or key == KEY_A or key == KEY_D or key == KEY_W or key == KEY_S
            or key == KEY_LEFT or key == KEY_RIGHT or key == KEY_UP or key == KEY_DOWN then
            PushAction("qte_tap", 0.25)
        end
        return
    end

    if key == KEY_A or key == KEY_LEFT then
        PushAction("left")
    elseif key == KEY_D or key == KEY_RIGHT then
        PushAction("right")
    elseif key == KEY_W or key == KEY_UP then
        PushAction("jump")
    elseif key == KEY_S or key == KEY_DOWN then
        PushAction("slide")
    elseif key == KEY_SPACE then
        PushAction("space")
    elseif key == KEY_F then
        PushAction("strobe")
    elseif key == KEY_RETURN then
        PushAction("confirm")
    elseif key == KEY_ESCAPE then
        PushAction("escape")
    elseif key == KEY_P then
        PushAction("pause")
    elseif key == KEY_1 then
        PushAction("key_1")
    elseif key == KEY_2 then
        PushAction("key_2")
    elseif key == KEY_3 then
        PushAction("key_3")
    elseif key == KEY_Q then
        PushAction("char_male")
    elseif key == KEY_E then
        PushAction("char_female")
    end
end

return InputManager
