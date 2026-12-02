-- /altcourier (or /altc): alts, exclusions, the list and the settings by command.
local _, addon = ...

-- What's never sent: the words in quotes, then the items by name.
local function excludedList()
    local Exclusions, excluded = addon.Exclusions, {}
    for _, word in ipairs(Exclusions.Words()) do excluded[#excluded + 1] = "\"" .. word .. "\"" end
    for _, item in ipairs(Exclusions.Items()) do excluded[#excluded + 1] = item.name end
    return excluded
end

local function printList()
    local Characters = addon.Characters
    for _, category in ipairs(addon.Categories.Ordered()) do
        addon.Print(addon.Rules.byId[category.rule].label .. " to " .. Characters.ColoredName(category.target) .. ".")
    end
    local names = {}
    for index, key in ipairs(Characters.Mailable()) do names[index] = Characters.ColoredName(key) end
    addon.Print(#names > 0 and ("Alts you can mail from here: " .. table.concat(names, ", "))
        or "No alts you can mail from here yet.")
end

local function printHelp()
    addon.Print("Open a mailbox and set up your categories in the panel beside it, then press Start.")
    addon.Print("/altc list - who gets what, and which alts are known")
    addon.Print("/altc add First Last - add an alt you haven't logged into yet")
    addon.Print("/altc remove Name - forget an alt")
    addon.Print("/altc exclude word|[item] - never send items with that word in their name, or that item")
    addon.Print("/altc include word|[item] - send it again")
    addon.Print("/altc excluded - what's never sent (or Alt-click an attachment to add one)")
    addon.Print("/altc settings - open the settings (mailing other accounts)")
end

-- Each command, given the text typed after it.
local commands = {}

function commands.add(typed)
    local key = addon.Characters.Add(typed, false)
    if key then addon.Print("Added " .. addon.Characters.ColoredName(key) .. ".") end
end

function commands.remove(typed)
    if addon.Characters.Remove(typed) then
        addon.Print("Removed " .. typed .. ".")
    else
        addon.Print("No such alt: " .. typed)
    end
end

function commands.exclude(typed)
    local Exclusions = addon.Exclusions
    local itemID = Exclusions.ItemIDOf(typed)
    if itemID then Exclusions.AddItem(itemID, Exclusions.NameOf(typed)) else Exclusions.AddWord(typed) end
    if addon.Run.HoldsBatch() then addon.Run.Refill() end
end

function commands.include(typed)
    addon.Exclusions.Include(typed)
    addon.Print("Will send " .. typed .. " again.")
    if addon.Run.HoldsBatch() then addon.Run.Refill() end
end

function commands.excluded()
    local excluded = excludedList()
    addon.Print(#excluded > 0 and ("Never sent: " .. table.concat(excluded, ", ")) or "Nothing excluded.")
end

commands.list = printList
commands.settings = function() addon.OpenSettings() end

-- These need something typed after them; without it, the help shows.
local NEEDS_TEXT = { add = true, remove = true, exclude = true, include = true }

SLASH_ALTCOURIER1 = "/altcourier"
SLASH_ALTCOURIER2 = "/altc"
SlashCmdList.ALTCOURIER = function(message)
    local command, typed = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    local runCommand = commands[command]
    if runCommand and not (NEEDS_TEXT[command] and typed == "") then
        runCommand(typed)
    else
        printHelp()
    end
    addon.Refresh()
end
