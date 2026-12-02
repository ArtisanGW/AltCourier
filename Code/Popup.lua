-- A popup that looks like the game's own: its dialog border (DialogBorderTemplate,
-- the frame of the game's popups), its fonts and buttons. A message, an optional
-- line to type in, and one or two buttons.
--   addon.Popup.Show({ text = "...", input = true,
--       buttons = { { text = "Add", onClick = function(typed) end }, { text = "Cancel" } } })
-- A button without onClick just closes the popup.
--
-- On the controller UI, while it's open, the controller's bottom face button (A)
-- clicks the first button and the right one (B) the last, through the popup's own
-- override bindings, cleared when it closes (after the fight, if closed in one).
-- It's our own frame, not the game's
-- StaticPopup (shared windows the controller steers: our code in them breaks its
-- navigation).
--
-- The popup's buttons are protected (to let A and B go in a fight, below), and so
-- is the popup: it can't be shown or hidden in a fight. Asked for in one, it
-- opens once the fight is over; closed in one, it closes then.
-- A and B are let go at once, also in a fight, where addon code can't clear
-- bindings (ClearOverrideBindings is blocked): the popup is a secure handler
-- header (SecureHandlerBaseTemplate), and each button's click first runs
-- owner:ClearBindings() in the game's restricted environment
-- (SecureHandlerWrapScript, SecureHandlers.lua:602; HANDLE:ClearBindings,
-- RestrictedFrames.lua:537, forever branch). That only runs for a protected
-- button clicked by the player (mouse or bound key), so the buttons are
-- protected (SecureFrameTemplate). Else A, often Jump, would click the popup's
-- button until the fight ends. Escape or Popup.Hide() in a fight is addon code:
-- the popup, A and B stay until the fight ends.
local _, addon = ...

local Popup = { WIDTH = 440, BUTTON_WIDTH = 170, BUTTON_HEIGHT = 24, BUTTONS = 2, HINT_HEIGHT = 18 }
addon.Popup = Popup

local frame                -- the popup, built on its first show
local combatEndFrame       -- waits for the fight to end to close or show the popup
local hideAfterCombat      -- closed in a fight: it hides when the fight ends
local pendingOptions       -- the options of a popup asked for in a fight

local function onCombatEnd(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    -- the close first: a popup asked for after it opens
    if hideAfterCombat then
        hideAfterCombat = false
        frame:Hide()
    end
    if pendingOptions then
        local waitingOptions = pendingOptions
        pendingOptions = nil
        Popup.Show(waitingOptions)
    end
end

local function waitForCombatEnd()
    if not combatEndFrame then
        combatEndFrame = CreateFrame("Frame")
        combatEndFrame:SetScript("OnEvent", onCombatEnd)
    end
    combatEndFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- Closes the popup, or in a fight once it's over.
local function hidePopup()
    if not frame then return end
    frame.editBox:ClearFocus()   -- the keys go back to the game now, also in a fight
    if InCombatLockdown() then
        hideAfterCombat = true
        waitForCombatEnd()
        return
    end
    frame:Hide()
end

-- A button's click: the popup closes, then the button does what it's for, with
-- the typed line. Addon code calls this, never button:Click(): the secure wrap
-- on the click errors when insecure code clicks.
local function clickButton(button)
    -- Closed in a fight, it stays on screen until the fight ends: a second click
    -- (the mouse) answers nothing more.
    if hideAfterCombat then return end
    local onClick, typed = button.onClick, frame.editBox:GetText()
    hidePopup()
    if onClick then onClick(typed) end
end

local function controllerUIOn()
    return type(InputUtil) == "table" and type(InputUtil.IsGamepadUIEnabled) == "function"
        and InputUtil.IsGamepadUIEnabled() == true
end

-- A controller button's name as the game shows it, else a plain letter.
local function buttonLabel(key, fallback)
    local text = type(GetBindingText) == "function" and GetBindingText(key) or nil
    if type(text) ~= "string" or text == "" or text == key then return fallback end
    return text
end

-- Gives A and B back to the game. Override bindings can't change in a fight:
-- a popup closed in one gives them back once the fight is over.
local releaseAfterCombat
local function releaseControllerButtons()
    if not frame or type(ClearOverrideBindings) ~= "function" then return end
    if InCombatLockdown() then
        if not releaseAfterCombat then
            releaseAfterCombat = CreateFrame("Frame")
            releaseAfterCombat:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                if not frame:IsShown() then ClearOverrideBindings(frame) end
            end)
        end
        releaseAfterCombat:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    ClearOverrideBindings(frame)
end

local function build()
    frame = CreateFrame("Frame", "AltCourierPopup", UIParent, "SecureHandlerBaseTemplate")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetWidth(Popup.WIDTH)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -135)   -- where the game's popups open
    frame.Border = CreateFrame("Frame", nil, frame, "DialogBorderTemplate")
    frame.Border:SetAllPoints()

    frame.text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.text:SetPoint("TOP", frame, "TOP", 0, -20)
    frame.text:SetWidth(Popup.WIDTH - 50)

    frame.editBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    frame.editBox:SetSize(Popup.WIDTH - 70, 24)
    frame.editBox:SetPoint("TOP", frame.text, "BOTTOM", 0, -12)
    frame.editBox:SetAutoFocus(false)
    frame.editBox:SetScript("OnEscapePressed", hidePopup)

    frame.buttons = {}
    for index = 1, Popup.BUTTONS do
        local button = CreateFrame("Button", "AltCourierPopupButton" .. index, frame,
            "SecureFrameTemplate,UIPanelButtonTemplate")
        button:SetSize(Popup.BUTTON_WIDTH, Popup.BUTTON_HEIGHT)
        button:RegisterForClicks("AnyUp")
        button:SetScript("OnClick", clickButton)
        -- Before the click above: A and B let go, in a fight too.
        SecureHandlerWrapScript(button, "OnClick", frame, "owner:ClearBindings()")
        frame.buttons[index] = button
    end
    frame.hint = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.hint:SetPoint("BOTTOM", frame, "BOTTOM", 0, 12)
    frame:SetScript("OnHide", releaseControllerButtons)
end

-- A confirms the first button, B the last, while the popup is open. Returns the
-- hint line's height (0 when there is no controller UI).
local function takeControllerButtons(first, last)
    frame.hint:SetText("")
    if not (controllerUIOn() and type(SetOverrideBindingClick) == "function" and not InCombatLockdown()) then return 0 end
    local confirmKey, backKey = GAMEPAD_FACE_BOTTOM or "PAD1", GAMEPAD_FACE_RIGHT or "PAD2"
    ClearOverrideBindings(frame)
    SetOverrideBindingClick(frame, true, confirmKey, first:GetName(), "LeftButton")
    local hint = buttonLabel(confirmKey, "A") .. ": " .. first:GetText()
    if last ~= first then
        SetOverrideBindingClick(frame, true, backKey, last:GetName(), "LeftButton")
        hint = hint .. "      " .. buttonLabel(backKey, "B") .. ": " .. last:GetText()
    end
    frame.hint:SetText(hint)
    return Popup.HINT_HEIGHT
end

function Popup.Show(options)
    if InCombatLockdown() then
        -- A protected frame can't be shown in combat: after the fight.
        pendingOptions = options
        waitForCombatEnd()
        return false
    end
    hideAfterCombat = false   -- shown again: a close waiting for the fight's end is off
    if not frame then build() end
    frame.text:SetText(options.text or "")
    frame.text:SetJustifyH("CENTER")
    local height = 20 + (frame.text:GetStringHeight() or 40) + 16
    frame.editBox:SetShown(options.input == true)
    frame.editBox:SetText("")
    if options.input then height = height + 36 end

    local shown = {}
    for _, button in ipairs(frame.buttons) do button:Hide() end
    for index, spec in ipairs(options.buttons or { { text = CLOSE or "Close" } }) do
        local button = frame.buttons[index]
        if not button then break end
        button.onClick = spec.onClick
        button:SetText(spec.text)
        shown[#shown + 1] = button
    end
    -- The buttons in a centered row at the bottom, as the game's popups have them.
    local gap = 10
    local rowWidth = #shown * Popup.BUTTON_WIDTH + (#shown - 1) * gap
    for _, button in ipairs(shown) do
        button:ClearAllPoints()
        button:Show()
    end
    local hintHeight = takeControllerButtons(shown[1], shown[#shown])
    for index, button in ipairs(shown) do
        button:SetPoint("BOTTOMLEFT", frame, "BOTTOM", -rowWidth / 2 + (index - 1) * (Popup.BUTTON_WIDTH + gap), 16 + hintHeight)
    end
    frame:SetHeight(height + Popup.BUTTON_HEIGHT + 16 + hintHeight)
    frame:Show()
    if options.input then frame.editBox:SetFocus() end
    return true
end

function Popup.Hide()
    hidePopup()
end
