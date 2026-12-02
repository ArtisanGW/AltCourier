-- The popup on the controller UI: A and B click its buttons while it's open,
-- and are given back to the game once it closes, after the fight if it closed
-- in one. Run from the repo root: luajit tests/popup_test.lua
local eventFrames = {}
local function frame(name)
  local fakeFrame = setmetatable({ shown = false, scripts = {}, events = {} },
    { __index = function(_, key) if type(key) == "string" and key:match("^%u") then return function() end end end })
  fakeFrame.SetScript = function(self, scriptName, handler) self.scripts[scriptName] = handler end
  fakeFrame.RegisterEvent = function(self, event) self.events[event] = true; eventFrames[self] = true end
  fakeFrame.UnregisterEvent = function(self, event) self.events[event] = nil end
  fakeFrame.Show = function(self) self.shown = true end
  fakeFrame.Hide = function(self)
    local wasShown = self.shown
    self.shown = false
    if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
  end
  fakeFrame.SetShown = function(self, shown) if shown then self:Show() else self:Hide() end end
  fakeFrame.IsShown = function(self) return self.shown end
  fakeFrame.GetName = function() return name end
  fakeFrame.SetText = function(self, text) self.text = text end
  fakeFrame.GetText = function(self) return self.text or "" end
  fakeFrame.GetStringHeight = function() return 12 end
  fakeFrame.CreateFontString = function() return frame() end
  fakeFrame.Click = function(self) self.scripts.OnClick(self, "LeftButton") end
  if name then _G[name] = fakeFrame end
  return fakeFrame
end
local function fire(event)
  for eventFrame in pairs(eventFrames) do
    if eventFrame.events[event] then eventFrame.scripts.OnEvent(eventFrame, event) end
  end
end
CreateFrame = function(_, name) return frame(name) end
UIParent = frame("UIParent")
InputUtil = { IsGamepadUIEnabled = function() return true end }
local inCombat = false
InCombatLockdown = function() return inCombat end
local boundKeys = {}
SetOverrideBindingClick = function(_, _, key, buttonName) boundKeys[key] = buttonName end
ClearOverrideBindings = function() boundKeys = {} end
-- The game's secure wrap: its snippet runs before the button's own click, in a
-- fight too (the buttons are protected), and owner:ClearBindings() lets A and B go.
SecureHandlerWrapScript = function(button, script, _, preBody)
  assert(not inCombat, "SecureHandlerWrapScript in a fight")
  local ownScript = button.scripts[script]
  button.scripts[script] = function(self, ...)
    local snippet = assert(loadstring(preBody))
    setfenv(snippet, { owner = { ClearBindings = function() boundKeys = {} end } })
    snippet()
    ownScript(self, ...)
  end
end

local addon = {}
assert(loadfile("Code/Popup.lua"))("AltCourier", addon)
local answered = 0
local function showPopup()
  addon.Popup.Show({ text = "Mail other accounts?",
    buttons = { { text = "I understand", onClick = function() answered = answered + 1 end }, { text = "Cancel" } } })
end

showPopup()
assert(boundKeys.PAD1 == "AltCourierPopupButton1" and boundKeys.PAD2 == "AltCourierPopupButton2", "A and B click the popup's buttons")
AltCourierPopupButton2:Click()
assert(next(boundKeys) == nil, "closed: A and B are the game's again")

showPopup()
inCombat = true
AltCourierPopupButton2:Click()   -- B, pressed in the fight
assert(next(boundKeys) == nil, "B in a fight: A and B are the game's again at once")
assert(AltCourierPopup.shown, "the popup (protected) stays until the fight ends")
AltCourierPopupButton1:Click()   -- the mouse on the popup still on screen
assert(answered == 0, "the closed popup answers nothing")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
assert(not AltCourierPopup.shown, "the fight over: it closes")

inCombat = true
showPopup()
assert(not AltCourierPopup.shown, "asked for in a fight: not shown yet")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
assert(AltCourierPopup.shown, "the fight over: it opens")
AltCourierPopupButton2:Click()

showPopup()
AltCourierPopupButton1:Click()
assert(answered == 1, "out of a fight, A answers the open popup")
print("popup_test: ok")
