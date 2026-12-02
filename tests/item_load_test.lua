-- An item the game hasn't loaded yet (right after login): its bind type isn't
-- known, so it waits instead of going to the wrong category, and is sorted
-- once the game has it (GET_ITEM_INFO_RECEIVED). Run from the repo root.
local handlers, registered = {}, {}
local function frame()
  local fakeFrame = setmetatable({}, {__index=function(_,key) if type(key)=="string" and key:match("^%u") then return function() end end end})
  fakeFrame.SetScript=function(self,scriptName,handler) if scriptName=="OnEvent" then handlers[#handlers+1]=handler end end
  fakeFrame.RegisterEvent=function(self,event) registered[event]=true end
  return fakeFrame
end
CreateFrame=function() return frame() end
CreateFramePool=function() return {} end
C_Timer={After=function() end}
wipe=function(wiped) for key in pairs(wiped) do wiped[key]=nil end return wiped end
UnitName=function() return "Me" end; UnitFullName=function() return "Me","Forever" end
GetNormalizedRealmName=function() return "Forever" end; UnitFactionGroup=function() return "Alliance" end
UnitClass=function() return "Mage","MAGE" end
DEFAULT_CHAT_FRAME={AddMessage=function() end}; SlashCmdList={}

-- One Bind on Equip sword in the backpack, not loaded yet.
local SWORD = 1
local loaded = false
BACKPACK_CONTAINER = 0; NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
  GetContainerItemInfo = function() return { itemID = SWORD, hyperlink = "|Hitem:1:|h[Sword]|h", isLocked = false } end }
C_Item = { GetItemInfoInstant = function(itemID) return itemID, nil, nil, nil, nil, 2, 7 end,
  -- As in the game: nil until the item is loaded (asking starts the load).
  GetItemInfo = function()
    if not loaded then return nil end
    local itemInfo = {}; itemInfo[1], itemInfo[14] = "Sword", 2   -- Bind on Equip
    return unpack(itemInfo, 1, 17)
  end }

AltCourierDB={chars={["Bob Smith-Forever"]={name="Bob",last="Smith",realm="Forever",faction="Alliance"},
                     ["Carol Jones-Forever"]={name="Carol",last="Jones",realm="Forever",faction="Alliance"}},
  categories={{rule="boe",target="Bob Smith-Forever"},{rule="everything",target="Carol Jones-Forever"}}}
local addon=dofile("tests/loader.lua")("AltCourier")
local function fire(event,...) for _,handler in ipairs(handlers) do handler(nil,event,...) end end
fire("ADDON_LOADED","AltCourier"); fire("PLAYER_LOGIN")

-- The panel is open at the mailbox, nothing being sent.
local shownIdle = 0
addon.Run.IsOpen = function() return true end
addon.Run.IsRunning = function() return false end
addon.Run.ShowIdle = function() shownIdle = shownIdle + 1 end
addon.Panel.Frame = function() return { IsShown = function() return true end } end

local batch = addon.Bags.NextBatch({})
assert(not (batch and batch.target == "Carol Jones-Forever"), "a BoE item not loaded yet goes to Everything else")
assert(batch == nil, "an item not loaded yet waits")

assert(registered.GET_ITEM_INFO_RECEIVED, "listens for items the game loads")
fire("GET_ITEM_INFO_RECEIVED", 99, true)
assert(shownIdle == 0, "another item loading leaves the panel alone")
loaded = true
fire("GET_ITEM_INFO_RECEIVED", SWORD, true)
assert(shownIdle == 1, "the waiting item loaded: the panel's Ready line follows")
fire("GET_ITEM_INFO_RECEIVED", SWORD, true)
assert(shownIdle == 1, "only once per item waited for")

batch = addon.Bags.NextBatch({})
assert(batch and batch.target == "Bob Smith-Forever" and batch.rules[1] == "boe", "loaded: the BoE category takes it")
print("item_load_test: ok")
