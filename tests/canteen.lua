-- Runs Canteen against a pretend WoW. Reads the real addon, writes nothing.
-- wow-ui-sim runs every Lua file in tests/ as a TestFramework suite, not as a standalone program.
if type(__addon_tests) == "table" and type(test) == "function" then return end

local FILE = "Canteen.lua" -- run this from the main folder: lua tests/canteen.lua, then again with MAGE
local fails, checks = 0, 0
local realPrint, said = print, {}
function print(...) said[#said + 1] = table.concat({ ... }, " ") end
local function check(ok, what) checks = checks + 1 if not ok then fails = fails + 1 realPrint("FAIL: " .. what) end end

local MEAL = "Must remain seated while "
local ITEMS = {
    [1710] = { "Greater Healing Potion", 0, 1, "Use: Restores 455 to 585 health." },
    [929]  = { "Healing Potion", 0, 1, "Use: Restores 280 to 360 health." },
    [3928] = { "Superior Healing Potion", 0, 1, "Use: Restores 700 to 900 health.", red = "Requires Level 45" },
    [3827] = { "Mana Potion", 0, 1, "Use: Restores 455 to 585 mana." },
    [1708] = { "Sweet Nectar", 0, 5, "Use: Restores 1,344 mana over 27 sec.  " .. MEAL .. "drinking." },
    [8077] = { "Conjured Mineral Water", 0, 5, "Use: Restores 835 mana over 24 sec.  " .. MEAL .. "drinking.", conjured = true },
    [4594] = { "Rockscale Cod", 0, 5, "Use: Restores 874 health over 27 sec.  " .. MEAL .. "eating." },
    [3729] = { "Soothing Turtle Bisque", 0, 5, "Use: Restores 1,392 health over 30 sec.  " .. MEAL .. "eating.  If you spend at least 10 seconds eating you will become well fed." },
    [5512] = { "Minor Healthstone", 0, 8, "Use: Instantly restores 120 life.", conjured = true },
    [8544] = { "Mageweave Bandage", 0, 7, "Use: Heals 800 damage over 8 sec." },
    [14529] = { "Runecloth Bandage", 0, 7, "Use: Heals 1360 damage over 8 sec.", red = "Requires First Aid (225)" },
    [19062] = { "Warsong Gulch Field Ration", 0, 5, "Use: Restores 500 health and 600 mana over 30 sec.  " .. MEAL .. "eating.  Usable only inside Warsong Gulch." },
    [19068] = { "Warsong Gulch Silk Bandage", 0, 7, "Use: Heals 800 damage over 8 sec.  Usable only inside Warsong Gulch." },
    [19067] = { "Warsong Gulch Runecloth Bandage", 0, 7, "Use: Heals 1,500 damage over 8 sec.  Usable only inside Warsong Gulch." },
    [6948] = { "Hearthstone", 15, 0, "Use: Returns you to your home." },
    [2459] = { "Swiftness Potion", 0, 1, "Use: Increases run speed by 50% for 15 sec." },
    [20031] = { "Percent Bread", 0, 5, "Use: Restores 50 % of your health over 30 sec.  " .. MEAL .. "eating." },
    [2589] = { "Linen Cloth", 7, 5 },
    [5405] = { "Rejuvenation Potion", 0, 1, "Use: Restores 90 to 150 mana and health." },
}

ITEMS[5513] = { "Mana Jade", 0, 8, "Use: Restores 550 to 650 mana.", conjured = true }
ITEMS[8078] = { "Conjured Banquet", 0, 5, "Use: Restores 900 health and 900 mana over 24 sec.  " .. MEAL .. "eating.", conjured = true }
local CLASS, RACE = arg[1] or "DRUID", arg[2] or "NightElf"
function UnitClass() return CLASS, CLASS end
function UnitRace() return RACE, RACE, RACE == "Troll" and 8 or 4 end
local TREES = {
    DRUID = { { 574, "Balance" }, { 134, "Feral Combat" }, { 573, "Restoration" } },
    MAGE = { { 237, "Arcane" }, { 8, "Fire" }, { 6, "Frost" } },
    ROGUE = { { 259, "Assassination" }, { 260, "Combat" }, { 261, "Subtlety" } },
    WARRIOR = { { 26, "Arms" }, { 256, "Fury" }, { 257, "Protection" } },
}
local spec, points, noConfig = 1, { { 0, 0, 0 }, { 0, 0, 0 } }, false
C_SpecializationInfo = { GetActiveSpecGroup = function() return spec end, GetCombatConfigIDForSpecGroup = function(g) if not noConfig then return 70 + g end end }
C_Traits = {
    GetConfigInfo = function(c) return { ID = c, treeIDs = { 1112 } } end,
    GetGroupDisplayInfoByTreeID = function() local all = {} for i, tree in ipairs(TREES[CLASS]) do all[i] = { groupID = 900 + i, skillLineID = tree[1], orderIndex = i - 1, displayName = tree[2] } end return all end,
    GetGroupCurrencyInfo = function(c, ids) local all = {} for i, id in ipairs(ids) do all[#ids + 1 - i] = { traitNodeGroupID = id, currencyInfos = { { spent = points[c - 70][id - 900] } } } end return all end,
}
local bag, cooldowns, macros, bars, unloaded = {}, {}, {}, {}, {}
local combat, instance, now, edits, maxMana, timers = false, 0, 1000, 0, 1500, {}

NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4
C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
    GetContainerItemInfo = function(b, s) local i = b == 0 and bag[s] return i and { itemID = i[1], stackCount = i[2], iconFileID = 100 + s } or nil end,
}
local needs, level = {}, 38
local textless, textAsked = {}, {} -- items whose Use: text hasn't loaded
local SPELLS = {
    [1260270] = { name = "Rapid Regeneration", spellID = 1260270, iconID = "iconRegen" },
    [1784] = { name = "Stealth", spellID = 1784, iconID = "iconStealth" },
    [20580] = { name = "Shadowmeld", spellID = 20580, iconID = "iconShadowmeld" },
    [5215] = { name = "Prowl", spellID = 5215, iconID = "iconProwl" },
    [5487] = { name = "Bear Form", spellID = 5487, iconID = "iconBear" },
    [1066] = { name = "Aquatic Form", spellID = 1066, iconID = "iconAquatic" },
    [768] = { name = "Cat Form", spellID = 768, iconID = "iconCat" },
}
for _, info in pairs({ unpack({ SPELLS[1260270], SPELLS[1784], SPELLS[20580], SPELLS[5215], SPELLS[5487], SPELLS[1066], SPELLS[768] }) }) do SPELLS[info.name] = info end
local spellCDs, knownSpells, forms = {}, { [1260270] = true, [1784] = true, [20580] = true, [5215] = true }, { 5487, 1066, 768 }
local stealthed, formNow, errors = false, 0, {}
function GetNumShapeshiftForms() return #forms end
function GetShapeshiftFormInfo(i) return "tex", false, true, forms[i] end
function GetShapeshiftForm() return formNow end
function IsStealthed() return stealthed end
UIErrorsFrame = { AddMessage = function(_, text, r, g, b) errors[#errors + 1] = { text = text, r = r, g = g, b = b } end }
C_Spell = {
    GetSpellTexture = function(id) return "icon" .. id end,
    IsSpellDataCached = function(s) return not textless[s / 10] end,
    RequestLoadSpellData = function(s) textAsked[s] = (textAsked[s] or 0) + 1 end,
    GetSpellInfo = function(id) return SPELLS[id] end,
    GetSpellCooldown = function(id) local c = spellCDs[id] return c and { startTime = c[1], duration = c[2], isEnabled = true, isActive = c[2] > 0 } or { startTime = 0, duration = 0, isEnabled = true, isActive = false } end,
}
C_SpellBook = { IsSpellKnown = function(id) return knownSpells[id] == true end }
function UnitLevel() return level end
local uncached, itemAsked = {}, {} -- items whose full data isn't cached yet, even if their name is
C_Item = {
    GetItemInfo = function(id) return ITEMS[id][1], "", 1, 1, needs[id] end,
    GetItemInfoInstant = function(id) return id, "", "", "", 1, ITEMS[id][2], ITEMS[id][3] end,
    GetItemNameByID = function(id) if not unloaded[id] then return ITEMS[id][1] end end,
    IsItemDataCachedByID = function(id) return not unloaded[id] and not uncached[id] end,
    RequestLoadItemDataByID = function(id) itemAsked[id] = (itemAsked[id] or 0) + 1 end,
    GetItemSpell = function(id) if ITEMS[id][4] then return "Use", id * 10 end end,
    GetItemCooldown = function(id) local c = cooldowns[id] if c then return c[1], c[2], 1 end return 0, 0, 1 end,
}
local WHITE = { r = 1, g = 1, b = 1 }
local function tooltipFor(id)
    local d = ITEMS[id]
    local lines = { { leftText = d[1], leftColor = WHITE } }
    if d.conjured then lines[#lines + 1] = { leftText = "Conjured Item", leftColor = WHITE } end
    if d.red then lines[#lines + 1] = { leftText = d.red, leftColor = { r = 1, g = 0.125, b = 0.125 } } end
    if d[4] and not textless[id] then lines[#lines + 1] = { leftText = d[4], leftColor = { r = 0, g = 1, b = 0 } } end
    return { lines = lines }
end
C_TooltipInfo = { GetBagItem = function(_, s) return tooltipFor(bag[s][1]) end, GetItemByID = tooltipFor }
local vendor, prices, stock, money, bought = { 1708, 4594, 1710, 3827, 8544 }, {}, {}, 100000, {}
function GetMerchantNumItems() return #vendor end
function GetMerchantItemID(i) return vendor[i] end
function GetMerchantItemMaxStack(i) return ITEMS[vendor[i] ][3] == 1 and 5 or 20 end
function GetMoney() return money end
function GetMoneyString(c) return c .. "c" end
C_MerchantFrame = { GetItemInfo = function(i)
    local id = vendor[i]
    return { name = ITEMS[id][1], texture = id, price = prices[id] or 100, stackCount = ITEMS[id][3] == 5 and 5 or 1, numAvailable = stock[id] or -1,
        isPurchasable = true, hasExtendedCost = prices[id] == "tokens" }
end }
local maxHealth = 1400
function UnitHealthMax() return maxHealth end
function UnitPowerMax() return maxMana end
local PLACES = { [0] = "Kalimdor", [30] = "Alterac Valley", [489] = "Warsong Gulch", [2996] = "Warsong Gulch (Winter)", [529] = "Arathi Basin", [2997] = "Darkspear Islands" }
function GetInstanceInfo() return PLACES[instance] or "Somewhere", instance ~= 0 and PLACES[instance] and "pvp" or "none", 0, "", 0, 0, false, instance end
function GetTime() return now end
function InCombatLockdown() return combat end
local function find(n) for i, m in ipairs(macros) do if m.name == n then return i, m end end end
function GetMacroIndexByName(n) return (find(n)) or 0 end
function GetNumMacros() return #macros, 0 end
function GetMacroInfo(i) local m = macros[i] return m.name, m.icon, m.body end
function CreateMacro(n, icon, body) assert(not combat and #n <= 16 and #body <= 255) macros[#macros + 1] = { name = n, icon = icon, body = body } edits = edits + 1 end
function EditMacro(i, n, icon, body) assert(not combat and #body <= 255) macros[i] = { name = n, icon = icon, body = body } edits = edits + 1 end
local function uncolored(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local sounds = 0
SOUNDKIT = { IG_ABILITY_ICON_DROP = 838 }
function PlaySound(id) assert(id == 838) sounds = sounds + 1 end
local picked
function PickupMacro(i) picked = macros[i].name end
function GetActionInfo(s) if bars[s] then return "macro", 1 end end
function GetActionText(s) return bars[s] end
function GetBindingKey(c) if c == "MULTIACTIONBAR3BUTTON6" then return "SHIFT-Z" end end
C_Timer = { After = function(d, f) timers[#timers + 1] = { now + d, f } end }
local function tick(seconds)
    now = now + seconds
    local due = {}
    for i = #timers, 1, -1 do if timers[i][1] <= now then table.insert(due, 1, table.remove(timers, i)[2]) end end
    for _, f in ipairs(due) do f() end
end
local function pass(seconds) repeat local s = math.min(seconds, 0.25) tick(s) seconds = seconds - s until seconds <= 0 end
SlashCmdList, UISpecialFrames, tinsert = {}, {}, table.insert
function ButtonFrameTemplate_HidePortrait() end
function ButtonFrameTemplate_HideButtonBar() end
function ButtonFrameTemplate_HideAttic() end

local widgets, texts = {}, {}
local function widget(kind)
    local w = { shown = true, scripts = {}, kind = kind }
    widgets[#widgets + 1] = w
    local own = {
        SetupMenu = function(s, f) s.menu = f s:GenerateMenu() end, GenerateMenu = function(s) s.radios, s.tips, s.text = {}, {}, nil s.menu(s, { CreateRadio = function(_, text, is, set)
            s.radios[text] = set if is() then assert(not s.text, "two chosen") s.text = text end return { SetTooltip = function(_, f) s.tips[text] = f end } end }) end,
        RegisterEvent = function(s, event) s.registered = s.registered or {} s.registered[event] = true end,
        RegisterUnitEvent = function(s, event, unit) s.registered = s.registered or {} s.registered[event] = unit end,
        UnregisterEvent = function(s, event) if s.registered then s.registered[event] = nil end end,
        SetTexture = function(s, v) s.texture = v end, SetDesaturated = function(s, v) s.gray = not not v end,
        SetEnabled = function(s, v) assert(type(v) == "boolean") s.enabled = v end, GetParent = function(s) return s.madeIn end,
        GetFrameLevel = function() return 1 end, GetRight = function(s) return s.right or 500 end, GetLeft = function(s) return s.left or 0 end, IsShown = function(s) return s.shown end, GetStringWidth = function() return 80 end, GetStringHeight = function(s) return 12 + 22 * select(2, s.text:gsub("\n", "")) end, SetSize = function(s, x, y) s.size = { x, y } end,
        Show = function(s) s.shown = true if s.scripts.OnShow then s.scripts.OnShow(s) end end,
        Hide = function(s) s.shown = false if s.scripts.OnHide then s.scripts.OnHide(s) end end, SetScript = function(s, n, f) s.scripts[n] = f end,
        SetPoint = function(s, ...) s.at = { ... } end, GetText = function(s) return s.text end, SetText = function(s, t) s.text = t end, SetVertexColor = function(s, ...) s.tint = { ... } end, SetAlpha = function(s, a) s.alpha = a end, SetChecked = function(s, v) s.checked = v end,
        IsVisible = function(s) return s.shown end, GetWidth = function() return 36 end, GetEffectiveScale = function() return 1 end,
        CreateAnimationGroup = function(s) local g = widget() local long = 0 g.CreateAnimation = function() local x = widget()
            x.SetDuration = function(_, d) long = long + d end x.SetStartDelay = x.SetDuration return x end g.Play = function()
            if not g.scripts.OnFinished then s.lit_now = true return end
            g.run = (g.run or 0) + 1 local run = g.run
            C_Timer.After(long, function() if g.run == run then g.scripts.OnFinished(g) end end)
        end g.Stop = function() s.lit_now = false g.run = (g.run or 0) + 1 end return g end,
        CreateFontString = function() local t = widget() texts[#texts + 1] = t return t end, CreateTexture = function(s) s.made = widget() return s.made end,
    }
    own.SetShown = function(s, v) if v then s:Show() else s:Hide() end end
    return setmetatable(w, { __index = function(t, k)
        if own[k] then return own[k] end
        if k == "Inset" or k == "Text" or k == "ScrollBar" then local i = widget() rawset(t, k, i) return i end
        if type(k) == "string" and k:match("^%u") then return function() end end
    end })
end
UIParent, GameTooltip = widget(), widget()
local tabNow function PanelTemplates_SetNumTabs(w, n) assert(#w.Tabs == n) end function PanelTemplates_SetTab(w, id) tabNow = id end
local wellFed, fedAura, hidden, sleepingBag = false, nil, false, false
C_Secrets = { ShouldAurasBeSecret = function() return hidden end }
C_UnitAuras = {
    GetAuraDataBySpellName = function(unit, name, filter)
        assert(unit == "player" and filter == "HELPFUL" and not combat)
        if name == "Well Fed" and wellFed then return { expirationTime = type(wellFed) == "number" and wellFed or nil } end
        if name == "Resting" and sleepingBag == "name" then return { spellId = 1331671, name = "Resting", duration = 0 } end
    end,
    GetPlayerAuraBySpellID = function(id)
        assert(not combat)
        if id == 1331671 and sleepingBag == true then return { spellId = 1331671, name = "Resting", duration = 0 } end
        if fedAura and fedAura.spellId == id then return fedAura end
    end,
}
local firstAid, opened = true, 0
function GetProfessions() return nil, 3, nil, nil, 5, firstAid and 6 or nil end
function GetProfessionInfo(i) return "x", 1, 1, 1, 1, 1, ({ [3] = 393, [5] = 185, [6] = 129 })[i] end
C_TradeSkillUI = { OpenTradeSkill = function(id) assert(id == 129 and not combat) opened = opened + 1 end }
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 }, ENERGY = { r = 1, g = 1, b = 0 } }
local barTip
function hooksecurefunc(t, name, f) assert(t == GameTooltip and name == "SetAction") barTip = f end
local resting = false
function IsResting() return resting end
local watcher
GameMenuFrame = widget() GameMenuFrame.shown = false
function ShowUIPanel(w) w:Show() end
function HideUIPanel(w) assert(not combat, "blocked in combat") w:Hide() end
local loads = 0
C_AddOns = { GetAddOnMetadata = function(name, field) return name == "Canteen" and field == "Version" and "1.0" end, LoadAddOn = function() loads = loads + 1 QuickKeybindFrame = widget() QuickKeybindFrame.shown = false
    QuickKeybindFrame.HookScript = function(w, n, f) w.scripts[n] = function() if optionsWait == 0 then SettingsPanel:Show() else C_Timer.After(optionsWait, function() SettingsPanel:Show() end) end f() end end end } -- Blizzard opens Options inside its own OnHide, before ours
SettingsPanel, optionsWait = widget(), 0 SettingsPanel.shown = false
SettingsPanel.Close = function(w, skip) assert(not combat, "blocked in combat") w:Hide() if not skip then GameMenuFrame:Show() end end
local optionsPage
Settings = { RegisterCanvasLayoutCategory = function(frame, name) return { frame = frame, name = name }, {} end, RegisterAddOnCategory = function(category, extra) assert(category.name == "Canteen" and extra == nil) optionsPage = category.frame end }
MerchantFrame = widget()
function CreateFrame(kind, name, parent) local w = widget(kind) w.madeIn = parent watcher = watcher or w if name then _G[name] = w end return w end

assert(loadfile(FILE))("Canteen", {})
local function fire(event, ...) watcher.scripts.OnEvent(watcher, event, ...) end
local MACRO_NAMES = { Health = "HP (Canteen)", Mana = "MP (Canteen)", Bandage = "Band (Canteen)" }
local function body(which) local _, m = find(MACRO_NAMES[which]) return m and m.body end
local function want(which, text, why) check(body(which) == text, why .. "\n  wanted: " .. text:gsub("\n", " | ") .. "\n  got:    " .. tostring(body(which)):gsub("\n", " | ")) end
local function bags(...) bag = {} for i, id in ipairs({ ... }) do bag[i] = { id, 5 } end fire("BAG_UPDATE_DELAYED") pass(1) end
local TIP = "#showtooltip\n"

-- Choices that are gone go back to healthstone or gem first. The ones that stay are kept.
for old, new in pairs({ ["potion-stone"] = "stone-potion", potion = "stone-potion", stone = "stone" }) do CanteenDB = { healWith = old } fire("PLAYER_LOGIN") pass(3) check(CanteenDB.healWith == new, "heal with " .. old) end
for old, new in pairs({ ["potion-gem"] = "gem-potion", potion = "gem-potion", gem = "gem" }) do CanteenDB = { manaWith = old } fire("PLAYER_LOGIN") pass(3) check(CanteenDB.manaWith == new, "mana from " .. old) end
-- An old 0 becomes unchecked, with the usual number back.
CanteenDB = { lowFood = 0, lowWater = 9 } fire("PLAYER_LOGIN") pass(3)
check(CanteenDB.lowFood == 20 and CanteenDB.lowFoodOn == false and CanteenDB.lowWater == 9 and CanteenDB.lowWaterOn == true, "old 0")
-- Login with nothing, then with real items. An older "never" carries over.
CanteenDB = { reminder = "never" } fire("PLAYER_LOGIN") pass(3)
check(CanteenDB.lowBanner == false and CanteenDB.reminder == nil, "old never")
CanteenDB = { reminder = "always" } fire("PLAYER_LOGIN") pass(3) check(CanteenDB.lowBanner == true, "old any time")
for i, old in ipairs({ { remindTown = true, remindAnywhere = false, remindVendor = true, vendorLevel = true, vendorLow = false, bannerLocked = true, shine = false }, { remindTown = false, remindAnywhere = true }, { remindTown = false, remindAnywhere = false, remindVendor = true }, { lowBanner = false, remindTown = true } }) do
    CanteenDB = old fire("PLAYER_LOGIN") pass(3) check(CanteenDB.lowBanner == (i < 3), "from 1.0, number " .. i)
    for _, k in ipairs({ "remindTown", "remindAnywhere", "remindVendor", "vendorLevel", "vendorLow", "bannerLocked", "shine" }) do check(CanteenDB[k] == nil, "cleaned up: " .. k) end
end
-- Macros from older names are renamed in place, keeping bar slots and leaving no old macros behind.
CanteenDB, macros = nil, { { name = "Other", icon = "", body = "x" }, { name = "Pantry Health", icon = "", body = "old" }, { name = "Canteen Mana", icon = "", body = "old" }, { name = "Canteen Bandage", icon = "", body = "old" } } fire("PLAYER_LOGIN") pass(3)
check(CanteenDB.lowBanner == false, "no banner to start with")
check(find("HP (Canteen)") == 2 and find("MP (Canteen)") == 3 and find("Band (Canteen)") == 4 and not find("Pantry Health") and not find("Canteen Mana") and not find("Canteen Bandage") and #macros == 4 and macros[1].body == "x", "old macros renamed in place")
said = {} fire("PLAYER_LOGIN") pass(3) check(#said == 0, "no welcome the second time")
CanteenDB, macros = nil, {}
fire("PLAYER_LOGIN") pass(3)
check(#said == 1 and said[1] == "|cffff7d0aCanteen 1.0:|r Drag the buttons to your bars. To open the window again later, type /canteen.", "welcome: " .. tostring(said[1]))
check(CanteenFrame.shown and CanteenDB.isNew == nil, "opens by itself the first time") CanteenFrame:Hide()
fire("PLAYER_LOGIN") pass(3) check(not CanteenFrame.shown, "but not the next time")
CanteenDB = nil combat = true fire("PLAYER_LOGIN") pass(3) check(not CanteenFrame.shown and CanteenDB.isNew, "waits in combat")
combat = false fire("PLAYER_REGEN_ENABLED") pass(1) check(CanteenFrame.shown and CanteenDB.isNew == nil, "opens after it") CanteenFrame:Hide() pass(1)
check(#macros == 3, "three macros after login")
want("Mana", "#showtooltip", "empty bags")
bags(6948, 2589, 2459, 1710, 929, 3928, 3827, 1708, 4594, 3729, 5512, 8544, 14529, 19067)
want("Mana", TIP .. "/use [combat] item:3827\n/use [nocombat] item:1708", "mana")
want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "health: plain food, stone first, no red potion")
want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:8544", "bandage: not the red or Warsong one")

-- Nothing is rewritten when nothing changed.
local before = edits
fire("BAG_UPDATE_DELAYED") pass(1)
check(edits == before, "an unchanged bag rewrote a macro")

-- Conjured first, Warsong bandage inside Warsong, buff food only, unusual wording.
bags(1708, 8077) want("Mana", TIP .. "/use [nocombat] item:8077", "conjured water first")
instance = 489 fire("PLAYER_ENTERING_WORLD") bags(8544, 19067) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:19067", "Warsong bandage")
bags(8544, 19068) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:19068", "a tie goes to the battleground one")
do local was = instance -- battleground supplies, by what their descriptions say
    local function there(place) instance = place fire("PLAYER_ENTERING_WORLD") end
    for place, name in pairs({ [489] = "Warsong Gulch", [2996] = "Warsong Gulch", [529] = "Arathi Basin", [2997] = "Darkspear Islands", [30] = "Alterac Valley" }) do
        ITEMS[9101] = { "Their Bandage", 0, 7, place == 30 and "Use: Heals 1384 damage over 8 sec." or "Use: Heals 1384 damage over 8 sec. Usable only inside " .. name .. ".", red = place == 30 and nil }
        ITEMS[9102] = { "Their Ration", 0, 5, "Use: Restores 700 health and 900 mana over 30 sec. " .. MEAL .. "eating. Usable only inside " .. name .. "." }
        ITEMS[9103] = { "Their Draught", 0, 1, "Use: Restores 700 to 900 health. This item may only be used in PvP Battlegrounds." }
        there(place) bags(4594, 9102) want("Health", TIP .. "/use [nocombat] item:9102", "rations first in " .. name) bags(8544, 9101) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:9101", "their bandage in " .. name)
        bags(9103) want("Health", TIP .. "/use [combat] item:9103", "a draught in " .. name)
        there(place == 529 and 489 or 529) bags(4594, 9102) want("Health", TIP .. "/use [nocombat] item:4594", "not in another battleground")
        there(0) bags(4594, 9102) want("Health", TIP .. "/use [nocombat] item:4594", "not outside") bags(9103, 1710) want("Health", TIP .. "/use [combat] item:1710", "no draughts outside")
    end
    ITEMS[9101] = { "Alterac Heavy Runecloth Bandage", 0, 7, "Use: Heals 2504 damage over 8 sec.", red = "\"May only be used in Alterac Valley.\"" }
    -- Filed under "Other", and amounts with decimals.
    ITEMS[9104], ITEMS[9105] = { "Combat Healing Potion", 0, 8, "Use: Restores 875 to 1125 health." }, { "Dense Runecloth Bandage", 0, 8, "Use: Heals 3400 damage over 8 sec." }
    ITEMS[9106], ITEMS[9107] = { "Weak Tea", 0, 5, "Use: Restores 191.5 mana over 18 sec.  " .. MEAL .. "drinking." }, { "Root Tea", 0, 5, "Use: Restores 1679.4 mana over 27 sec.  " .. MEAL .. "drinking." }
    bags(9104) want("Health", TIP .. "/use [combat] item:9104", "a potion by name") bags(8544, 9105) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:9105", "a bandage by name")
    bags(9106, 9107) want("Mana", TIP .. "/use [nocombat] item:9107", "decimals") bags(1708, 9107) want("Mana", TIP .. "/use [nocombat] item:9107", "1679.4 beats 1344")
    for id = 9101, 9107 do ITEMS[id] = nil end there(was)
end
bags(19067, 19068) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:19067", "otherwise the strongest")
do local was = instance bags(4594, 8077, 19062) want("Health", TIP .. "/use [nocombat] item:19062", "weaker rations first in there") want("Mana", TIP .. "/use [nocombat] item:19062", "even before conjured")
    instance = 0 fire("PLAYER_ENTERING_WORLD") bags(4594, 8077, 19062, 8544, 19068) want("Health", TIP .. "/use [nocombat] item:4594", "but not outside") want("Mana", TIP .. "/use [nocombat] item:8077", "conjured again outside")
    want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:8544", "and the usual bandage") instance = was fire("PLAYER_ENTERING_WORLD") pass(1) end
instance = 0 fire("PLAYER_ENTERING_WORLD") pass(1) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:8544", "back outside")
bags(3729, 1710) want("Health", TIP .. "/use [combat] item:1710", "buff food is left alone, and a potion is never used at rest")
bags(4594, 20031) want("Health", TIP .. "/use [nocombat] item:4594", "874 beats 50% of 1400")
bags(5405) want("Health", TIP .. "/use [combat] item:5405", "potion that restores both") want("Mana", TIP .. "/use [combat] item:5405", "potion that restores both")

-- Potions: the strongest that fits your health or mana bar, or the smallest if none does.
ITEMS[13446] = { "Major Healing Potion", 0, 1, "Use: Restores 1050 to 1750 health." }
ITEMS[2455] = { "Minor Mana Potion", 0, 1, "Use: Restores 140 to 180 mana." }
for _, t in ipairs({ { 5000, 13446 }, { 1400, 13446 }, { 1399, 1710 }, { 520, 1710 }, { 519, 929 }, { 200, 929 } }) do
    maxHealth = t[1] bags(1710, 13446, 929) want("Health", TIP .. "/use [combat] item:" .. t[2], "potion with " .. t[1] .. " health")
    bags(929, 13446, 1710) want("Health", TIP .. "/use [combat] item:" .. t[2], "same in another bag order")
end
maxHealth = 1400
bags(2455, 3827) want("Mana", TIP .. "/use [combat] item:3827", "mana potion fits")
maxMana = 400 bags(2455, 3827) want("Mana", TIP .. "/use [combat] item:2455", "mana potion too big") maxMana = 1500

-- Running out: the next best takes over, but only after combat.
bags(1710, 929) want("Health", TIP .. "/use [combat] item:1710", "best first")
combat = true bag = { { 929, 5 } } fire("BAG_UPDATE_DELAYED") pass(1) want("Health", TIP .. "/use [combat] item:1710", "locked in combat")
combat = false fire("PLAYER_REGEN_ENABLED") pass(1) want("Health", TIP .. "/use [combat] item:929", "next best after combat")
bags(8077, 1708) bags(1708) want("Mana", TIP .. "/use [nocombat] item:1708", "next best water")

-- Small stacks of food or water (5 or fewer) within 15% of the best go first, to free a bag slot.
do
    local function stack(...) bag = { ... } fire("BAG_UPDATE_DELAYED") pass(1) end
    ITEMS[9401] = { "Big Bread", 0, 5, "Use: Restores 1,000 health over 30 sec.  " .. MEAL .. "eating." }
    ITEMS[9402] = { "Near Bread", 0, 5, "Use: Restores 850 health over 30 sec.  " .. MEAL .. "eating." }
    ITEMS[9403] = { "Almost Bread", 0, 5, "Use: Restores 849 health over 30 sec.  " .. MEAL .. "eating." }
    ITEMS[9404] = { "Tiny Bread", 0, 5, "Use: Restores 900 health over 30 sec.  " .. MEAL .. "eating." }
    ITEMS[9405] = { "Big Water", 0, 5, "Use: Restores 1,000 mana over 30 sec.  " .. MEAL .. "drinking." }
    ITEMS[9406] = { "Near Water", 0, 5, "Use: Restores 900 mana over 30 sec.  " .. MEAL .. "drinking." }
    ITEMS[9407] = { "Conjured Near Bread", 0, 5, "Use: Restores 1,000 health over 30 sec.  " .. MEAL .. "eating.", conjured = true }
    ITEMS[9408] = { "Near Potion", 0, 1, "Use: Restores 490 health." } -- within 15% of Greater Healing Potion (520)

    stack({ 9401, 20 }, { 9402, 5 }) want("Health", TIP .. "/use [nocombat] item:9402", "exact 15% boundary, stack of 5 goes first")
    stack({ 9402, 5 }, { 9401, 20 }) want("Health", TIP .. "/use [nocombat] item:9402", "same in reverse bag order")
    stack({ 9401, 20 }, { 9402, 6 }) want("Health", TIP .. "/use [nocombat] item:9401", "stack of 6 is not small")
    stack({ 9401, 20 }, { 9403, 1 }) want("Health", TIP .. "/use [nocombat] item:9401", "just under 85% does not win")
    stack({ 9401, 4 }, { 9402, 1 }) want("Health", TIP .. "/use [nocombat] item:9401", "stronger small stack beats weaker small stack")
    stack({ 9401, 20 }, { 9404, 3 }, { 9402, 2 }) want("Health", TIP .. "/use [nocombat] item:9402", "smallest eligible stack goes first")
    stack({ 9405, 20 }, { 9406, 3 }) want("Mana", TIP .. "/use [nocombat] item:9406", "same for water")
    stack({ 9407, 20 }, { 9402, 1 }) want("Health", TIP .. "/use [nocombat] item:9407", "conjured still beats bought small stack")
    ITEMS[9410] = { "Big Buff Bread", 0, 5, "Use: Restores 1,000 health over 30 sec.  " .. MEAL .. "eating. If you spend at least 10 sec eating, you will become well fed and gain 10 Strength for 15 min." }
    ITEMS[9411] = { "Small Plain Bread", 0, 5, "Use: Restores 950 health over 30 sec.  " .. MEAL .. "eating." }
    local wasBuff, wasFed = CanteenDB.buffFood, wellFed
    CanteenDB.buffFood, wellFed = "unfed", false
    stack({ 9410, 20 }, { 9411, 1 }) want("Health", TIP .. "/use [nocombat] item:9410", "buff food still beats plain small stack when unfed")
    CanteenDB.buffFood, wellFed = wasBuff, wasFed
    stack({ 1710, 20 }, { 9408, 1 }) want("Health", TIP .. "/use [combat] item:1710", "potions stay strictly strongest")
    ITEMS[9409] = { "Near Bandage", 0, 7, "Use: Heals 750 damage over 8 sec." }
    stack({ 8544, 20 }, { 9409, 1 }) want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:8544", "bandages stay strictly strongest")
    for id = 9401, 9411 do ITEMS[id] = nil end
end

-- Cooldown: the stone goes second, then first again when it's ready.
cooldowns[5512] = { now, 120 }
bags(5512, 1710) want("Health", TIP .. "/castsequence [combat] reset=combat item:1710, item:5512", "stone on cooldown")
pass(125) pass(1) want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710", "stone ready again")

-- Combat: nothing changes until it ends.
combat = true
bag = { { 1710, 1 } } fire("BAG_UPDATE_DELAYED") pass(1)
combat = false fire("PLAYER_REGEN_ENABLED") pass(1)
want("Health", TIP .. "/use [combat] item:1710", "after combat")

-- The macro window being open holds changes back until it closes.
MacroFrame = widget() bags(929) want("Health", TIP .. "/use [combat] item:1710", "macro window open")
MacroFrame:Hide() pass(3) want("Health", TIP .. "/use [combat] item:929", "macro window closed")

-- An item the game hasn't loaded yet.
do local real, reads = C_TooltipInfo.GetBagItem, 0 -- descriptions are read once, and only supplies again
    C_TooltipInfo.GetBagItem = function(...) reads = reads + 1 return real(...) end
    ITEMS[9110], ITEMS[9111] = { "Odd Gadget", 0, 8, "Use: Makes a noise." }, { "New Patch Pie", 0, 5, "Use: Restores 9000 health over 30 sec.  " .. MEAL .. "eating." }
    fire("PLAYER_ENTERING_WORLD") reads = 0 bags(4594, 9110) pass(1) check(reads == 2, "each read once: " .. reads)
    reads = 0 bags(4594, 9110) pass(1) check(reads == 0, "not again for a bag change: " .. reads)
    fire("SKILL_LINES_CHANGED") pass(1) check(reads == 1, "only the food after a skill point: " .. reads)
    bags(4594, 9111) want("Health", TIP .. "/use [nocombat] item:9111", "an item it has never heard of")
    C_TooltipInfo.GetBagItem = real ITEMS[9110], ITEMS[9111] = nil, nil
end
unloaded[4594] = true fire("PLAYER_LEVEL_UP") bags(4594) want("Health", "#showtooltip", "not loaded")
unloaded[4594] = nil fire("ITEM_DATA_LOAD_RESULT", 4594, true) pass(1) want("Health", TIP .. "/use [nocombat] item:4594", "loaded")
do -- Jungle Stew-style late data: name ready before item/spell/tooltip data finishes loading
    ITEMS[12212] = { "Jungle Stew", 0, 5, "Use: Restores 290 health over 30 sec.  " .. MEAL .. "eating. If you spend at least 10 sec eating, you will become well fed and gain 15 Agility for 15 min. Additionally, experience gained from kills is increased by 5%." }
    local was = CanteenDB.buffFood CanteenDB.buffFood = "always"
    local realTip = C_TooltipInfo.GetBagItem

    -- Item name already known, but full item data isn't cached yet.
    local reads = 0
    C_TooltipInfo.GetBagItem = function(...) reads = reads + 1 return realTip(...) end
    uncached[12212], itemAsked[12212] = true, 0
    fire("PLAYER_ENTERING_WORLD") bags(12212)
    check(itemAsked[12212] == 1 and reads == 0, "waits for full item data before reading tooltip")
    want("Health", "#showtooltip", "not cached as food yet")
    fire("ITEM_DATA_LOAD_RESULT", 12212, false) pass(1)
    check(itemAsked[12212] == 1 and reads == 0, "failed item load doesn't loop")
    uncached[12212] = nil fire("BAG_UPDATE_DELAYED") pass(1)
    want("Health", TIP .. "/use [nocombat] item:12212", "reads Jungle Stew once item data is cached")

    -- Spell data not cached yet, and a failed spell load doesn't poison the cache with false.
    textless[12212], textAsked[122120] = true, 0
    fire("PLAYER_ENTERING_WORLD") bags(12212)
    check(textAsked[122120] == 1, "requests spell data for Use: text")
    want("Health", "#showtooltip", "waits for spell data")
    fire("SPELL_DATA_LOAD_RESULT", 122120, false) pass(1)
    check(textAsked[122120] == 1, "failed spell load doesn't loop")
    want("Health", "#showtooltip", "failed spell load doesn't read empty tooltip")
    bags(12212) check(textAsked[122120] == 2, "failed spell load can retry later")
    textless[12212] = nil fire("SPELL_DATA_LOAD_RESULT", 122120, true) pass(1)
    want("Health", TIP .. "/use [nocombat] item:12212", "reads Jungle Stew once spell data loads")

    -- Tooltip briefly missing its Use: line even after item and spell report cached.
    local calls = 0
    C_TooltipInfo.GetBagItem = function(b, s)
        calls = calls + 1
        local t = realTip(b, s)
        if calls == 1 then return { lines = { t.lines[1] } } end
        return t
    end
    fire("PLAYER_ENTERING_WORLD") bags(12212)
    check(calls >= 2, "retries tooltip missing Use: line: " .. calls)
    want("Health", TIP .. "/use [nocombat] item:12212", "recovers without a reload")

    -- An item with a spell that genuinely never gets a Use: line stops retrying and caches false.
    ITEMS[9112], calls = { "No Use Gadget", 0, 8, "Equip: Something." }, 0
    C_TooltipInfo.GetBagItem = function(b, s)
        calls = calls + 1
        return { lines = { { leftText = ITEMS[9112][1], leftColor = WHITE } } }
    end
    fire("PLAYER_ENTERING_WORLD") bags(9112) pass(2)
    check(calls == 3, "tries once plus two retries, then stops: " .. calls)
    calls = 0 fire("BAG_UPDATE_DELAYED") pass(1)
    check(calls == 0, "cached as false after retries")

    C_TooltipInfo.GetBagItem = realTip
    CanteenDB.buffFood = was
    ITEMS[12212], ITEMS[9112], uncached[12212], textless[12212] = nil, nil, nil, nil
    fire("PLAYER_ENTERING_WORLD")
end

-- Window: every control, by its label.
bags(1710, 929, 3827, 1708, 4594, 3729, 5512, 8544)
bars[30] = "HP (Canteen)"
SlashCmdList.CANTEEN("") pass(1)
local all = CanteenFrame.sections
local eatS, drinkS, buffS, wrapS = all[1], all[2], all[3], all[4]
local function row(setting) -- the row with this setting
    for _, s in ipairs(all) do for _, r in ipairs(s.settings) do
        if r.data.check == setting or r.data.number == setting then return r end
        for _, c in ipairs(r.data.choices or {}) do if c[2][setting] ~= nil then return r end end
    end end
    error("no such setting: " .. setting)
end
local function pick(setting, value)
    local r = row(setting)
    for _, c in ipairs(r.data.choices) do if c[2][setting] == value then r.dropdown.radios[c[1]]() pass(0) check(r.dropdown.text == c[1], setting .. " shows its new choice at once") return end end
    error("no such choice: " .. setting .. " " .. tostring(value))
end
local function click(setting, value) pick(setting, value) pass(1) end
local function when(want)
    local c = row("lowBanner").check
    if CanteenDB.lowBanner ~= want then c.scripts.OnClick(c) end
    check(CanteenDB.lowBanner == want and c.checked == want, "the banner's check box")
    pass(1)
end
local function status(section, want, why)
    local t = {}
    for _, r in ipairs(section.rows) do if r.what.text ~= "" then t[#t + 1] = (r.when.text .. " " .. r.what.text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ") end end
    local got = table.concat(t, " / "):gsub("%s+", " ")
    check(got == want, (why or "status") .. "\n  wanted: " .. want .. "\n  got:    " .. got)
end
local EAT, WATER = "\n/use [nocombat] item:4594", "\n/use [nocombat] item:1708"

for _, w in ipairs(widgets) do
    if w.at and w.at[1] == "LEFT" and w.at[3] == "TOPLEFT" and w ~= CanteenFrame.fewer then
        check(w.at[4] == 68 or w.at[4] == ({ Health = 90, Mana = 262, Bandage = 427, Food = 90, ["Healing potions"] = 90, Water = 262, ["Mana potions"] = 262, Bandages = 427, ["Use Rapid Regeneration first"] = 212 })[w.text] or w == all[6].heads[2].icon and w.at[4] == 240 or w.at[4] == 190 or w.at[4] == 405, "off the grid at " .. tostring(w.at[4])) check((w.at[5] + 22) % 20 == 0 or w.at[5] == -13, "off its line at " .. w.at[5]) end
end
local tipTitle, tipText
do -- the tabs
    local pages = CanteenFrame.pages
    check(tabNow == 1 and pages[1].shown and not pages[2].shown, "starts on the buttons")
    check(pages[3].refresh == nil, "Don't Use tab builds lazily on first visit")
    CanteenFrame.Tabs[2].scripts.OnClick() check(tabNow == 2 and pages[2].shown and not pages[1].shown and pages[3].refresh == nil, "the other tab")
    CanteenFrame.Tabs[1].scripts.OnClick() check(tabNow == 1 and pages[1].shown, "and back")
    do local buttons = { eatS, drinkS, wrapS } for i, h in ipairs(all[6].heads) do local was = buttons[i].icon.texture check(was ~= nil and h.icon.texture == was, "same icon as its button " .. i) end end
    local function y(i) return all[6].settings[i].frame.at[3] end check(y(1) == y(3) and y(3) == y(5) and y(2) == y(4) and y(2) == y(1) - 26, "three columns, two rows")
    local hasHide = CLASS == "DRUID" or CLASS == "ROGUE" or RACE == "NightElf"
    local hasManaHide = hasHide and CLASS ~= "ROGUE" and CLASS ~= "WARRIOR"
    local height = 494 + (hasHide and 26 or 0) + (hasManaHide and 26 or 0)
    for i = 1, 6 do local s = all[i] local last = s.settings[#s.settings].frame.at[3] check(last - 26 >= -height + 35, "fits in the window, above the bottom row: " .. last) end
    local on = CanteenFrame.fewer.madeIn check(on and on ~= pages[1] and on ~= pages[2] and on ~= pages[3] and CanteenFrame.reset == nil, "the tooltip check is on every tab")
end
GameTooltip.SetText = function(_, t) tipTitle, tipText = t, nil end
GameTooltip.AddLine = function(_, t) tipText = t end
local listed = {}
function BreakUpLargeNumbers(n) return (tostring(n):gsub("(%d)(%d%d%d)$", "%1,%2")) end
GameTooltip.AddDoubleLine = function(_, l, r) listed[#listed + 1] = l:gsub("|T.-|t ", "") .. " = " .. uncolored(r) end
local tips, seen = 0, {}
for _, w in ipairs(widgets) do
    if w.scripts.OnEnter and w.kind ~= "Frame" or w.scripts.OnEnter and w.item == nil and w.shown then
        tipTitle, tipText = nil, nil
        w.scripts.OnEnter(w) w.scripts.OnLeave(w)
        if tipTitle then
            tips = tips + 1
            check(tipTitle == "Keybind" and not w.shown or type(tipText) == "string" and #tipText > 10, "no description for " .. tipTitle) -- a hidden key button has none
            check(not tipTitle:find(":", 1, true), "colon in " .. tipTitle)
        end
    end
end
local hasHide = CLASS == "DRUID" or CLASS == "ROGUE" or RACE == "NightElf"
local drops = 4 + (hasHide and 1 or 0)
check(tips == 1 + 3 + 3 + 7 + drops + 2 + 1 + 5 * 2, "1 at the bottom, 3 icons, 3 keys, 7 info icons, " .. drops .. " dropdowns, 2 buttons, 1 check, 5 numbers with checks, got " .. tips)
local function order(section, i) local h = section.rows[i].hover listed = {} h.scripts.OnEnter(h) h.scripts.OnLeave(h) return h.shown and table.concat(listed, " / ") end
is_order = order
do
    local fewer = CanteenFrame.fewer
    check(CanteenDB.fewerTips == false and fewer.checked == false, "all tooltips to start with")
    local function tip(w) tipTitle, tipText = nil, nil w.scripts.OnEnter(w) w.scripts.OnLeave(w) return tipTitle end
    local answer, info, key = eatS.settings[1].hover, CanteenFrame.sections[4].info, eatS.keyButton
    check(tip(answer) and tip(info) and tip(key), "all there")
    fewer.scripts.OnClick(fewer) check(CanteenDB.fewerTips == true and fewer.checked == true, "checked")
    check(not tip(answer) and not tip(key), "explanations are gone")
    for i, s in ipairs(CanteenFrame.sections) do check(s.info.shown == false, "no info icon " .. i) end check(not tip(fewer), "its own goes too")
    tipText = nil check(order(eatS, 1) == "1.  Rockscale Cod (5) = 874 health" and tipText == nil, "the order stays, without the notes")
    fewer.scripts.OnClick(fewer) check(CanteenDB.fewerTips == false and tip(answer) and info.shown and CanteenFrame.sections[1].info.shown and tip(info), "and back")
end
tipText = nil order(eatS, 1) order(eatS, 3) check(tipText == "Click to pick what you don't want used", "the list, and that you can click") tipText = nil CanteenDB.fewerTips = true order(eatS, 1) CanteenDB.fewerTips = false check(tipText == nil, "just the list with fewer tooltips")
do -- the (i) icons explain the order
    local function says(i) local w = CanteenFrame.sections[i].info w.scripts.OnEnter(w) w.scripts.OnLeave(w) return tipText end
    local function has(i, t) return says(i):find(t, 1, true) ~= nil end
    local buff, fight, with = CanteenDB.buffFood, CanteenDB.eatFight, CanteenDB.healWith
    CanteenDB.buffFood, CanteenDB.eatFight, CanteenDB.healWith = "never", "healing", "stone-potion"
    check(has(1, "Food: conjured goes first, then whatever restores the most health.") and has(1, "5 or fewer") and has(1, "full health go last") and has(1, "moves on to the next"), says(1))
    CanteenDB.buffFood = "unfed" check(has(1, "by your buff order. After that, conjured goes first, then whatever"), says(1))
    CanteenDB.healWith = "stone" check(not has(1, "potions"), "no potions, nothing about them")
    CanteenDB.eatFight = "none" check(not has(1, "potions"), says(1))
    CanteenDB.buffFood, CanteenDB.eatFight, CanteenDB.healWith = buff, fight, with
    local was = instance instance = 489 check(has(1, "battleground food goes first, then conjured, then whatever") and has(2, "Water: battleground water goes first"), says(1)) instance = was
    check(has(2, "Water: conjured goes first") and has(2, "full mana go last"), says(2)) check(has(4, "strongest goes first") and has(4, "moves on"), says(4))
end
for i, text in ipairs({ "1.  Rockscale Cod (5) = 874 health", "1.  Minor Healthstone (5) = 120 health", "1.  Greater Healing Potion (5) = 520 health / 2.  Healing Potion (5) = 320 health" }) do
    check(order(eatS, i) == text, "order on line " .. i .. ": " .. tostring(order(eatS, i)))
end
check(not drinkS.rows[3].hover.shown, "an empty line has no tooltip")
bags(1708) check(not eatS.rows[1].hover.shown and drinkS.rows[1].hover.item.id == 1708, "a missing item has no tooltip")
bags(1710, 929, 3827, 1708, 4594, 3729, 5512, 8544)
local function iconTip(section, want)
    for _, w in ipairs(widgets) do
        if w.kind == "Button" and w.scripts.OnEnter and w.made == section.icon then
            local old = GameTooltip.AddLine
            listed = {} GameTooltip.AddLine = function(_, t) listed[#listed + 1] = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
            w.scripts.OnEnter(w) GameTooltip.AddLine = old
            local got = table.concat(listed, " / ") check(got == want, "icon tip\n  wanted: " .. want .. "\n  got:    " .. got) return
        end
    end
    error("no icon")
end
if CLASS == "DRUID" then
    local FOOD, STONE = "Out of combat:  Food / 1.  Rockscale Cod (5) = 874 health / ", "In combat:  Healthstone / 1.  Minor Healthstone (5) = 120 health / "
    local DRAG = "Drag this onto an action bar"
    iconTip(eatS, FOOD .. STONE .. "Next press:  Healing potion / 1.  Greater Healing Potion (5) = 520 health / 2.  Healing Potion (5) = 320 health / " .. DRAG)
    click("healWith", "stone") iconTip(eatS, FOOD .. STONE .. DRAG) click("healWith", "stone-potion")
    click("eatFight", "none") iconTip(eatS, FOOD .. "In combat:  nothing / " .. DRAG)
    CanteenDB.fewerTips = true iconTip(eatS, FOOD .. "In combat:  nothing") CanteenDB.fewerTips = false click("eatFight", "healing")
    iconTip(drinkS, "Out of combat:  Water / 1.  Sweet Nectar (5) = 1,344 mana / In combat:  Mana potion / 1.  Mana Potion (5) = 520 mana / " .. DRAG) iconTip(wrapS, "Any time:  Bandage / 1.  Mageweave Bandage (5) = 800 health / " .. DRAG)
end
-- Mages.
if CLASS == "MAGE" then
    bags(8077, 1708, 5513, 3827)
    status(drinkS, "Out of combat: Best water: Conjured Mineral Water (5) / In combat: Best mana gem: Mana Jade (5) / Next press: Best mana potion: Mana Potion (5)")
   
    check(CanteenDB.buffOrder == nil, "nothing is saved until you change it")
    click("manaWith", "gem") want("Mana", TIP .. "/use [combat] item:5513\n/use [nocombat] item:8077", "gem only")
    bags(8077, 3827) status(drinkS, "Out of combat: Best water: Conjured Mineral Water (5) / In combat: Mana gem: none in your bags")
    click("drinkFight", "none")
    realPrint(("mage, %d checks: %s"):format(checks, fails == 0 and "ALL PASSED" or fails .. " FAILED"))
    os.exit(fails == 0 and 0 or 1)
end
bags(1708, 5513) check(not body("Mana"):find("5513"), "only mages use gems")
bags(1710, 929, 3827, 1708, 4594, 3729, 5512, 8544)
-- Separate buttons.

for i, title in pairs({ [3] = "Eating and drinking", [5] = "Low supplies banner", [6] = "How many I like to carry", [7] = "Don't Use" }) do
    tipTitle, tipText = nil, nil all[i].info.scripts.OnEnter(all[i].info) check(tipTitle == title and #tipText > 40, "info: " .. title)
end
check(eatS.missing.text == "" and eatS.keyButton.shown and eatS.keyButton.text == "Key: Shift+Z" and not drinkS.keyButton.shown and drinkS.missing.text:find("Drag", 1, true), "keys")
status(eatS, "Out of combat: Best food: Rockscale Cod (5) / In combat: Best healthstone: Minor Healthstone (5) / Next press: Best healing potion: Greater Healing Potion (5)")
bars[30] = "MP (Canteen)" fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0)
check(drinkS.missing.text == "" and drinkS.keyButton.text == "Key: Shift+Z" and drinkS.keyButton.shown and not eatS.keyButton.shown and eatS.missing.text:find("Drag", 1, true), "key follows a drag at once")
bars[30], bars[31] = nil, "MP (Canteen)" fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0)
check(drinkS.missing.text == "" and drinkS.keyButton.shown and drinkS.keyButton.text == "Set a key", "on a bar without a key")
local function keyTip(s) s.keyButton.scripts.OnEnter(s.keyButton) return tipText end
check(keyTip(drinkS):find("Action Bar 4, button 7", 1, true), "says where: " .. keyTip(drinkS))
bars[31] = nil bars[4] = "MP (Canteen)" fire("ACTIONBAR_SLOT_CHANGED", 4) pass(0) check(keyTip(drinkS):find("Action Bar 1, button 4", 1, true), "main bar: " .. keyTip(drinkS))
bars[4] = nil bars[30] = "MP (Canteen)" fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0) check(keyTip(drinkS):find("Press Shift+Z or click", 1, true), "with a key")
bars[30], bars[31] = nil, "MP (Canteen)" fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0)
click("healWith", "stone") want("Health", TIP .. "/use [combat] item:5512" .. EAT, "stone only")

click("eatFight", "none") want("Health", TIP .. EAT:sub(2), "nothing in a fight")

status(eatS, "Out of combat: Best food: Rockscale Cod (5) / In combat: nothing")
click("drinkFight", "none") want("Mana", TIP .. WATER:sub(2), "water only")

-- A setting left over from the one-button version changes nothing.
CanteenDB.together, CanteenDB.oneFight = true, "mana"
click("eatFight", "healing") click("healWith", "stone-potion") click("drinkFight", "mana")
bags(1708, 1710, 3827, 4594)
want("Health", TIP .. "/use [combat] item:1710" .. EAT, "health stays on its own") want("Mana", TIP .. "/use [combat] item:3827" .. WATER, "mana stays on its own")
status(eatS, "Out of combat: Best food: Rockscale Cod (5) / In combat: Best healing potion: Greater Healing Potion (5) / Healthstone: none in your bags")
do -- what's next when the best one runs out
    ITEMS[4602], ITEMS[4536] = { "Weak Melon", 0, 5, "Use: Restores 552 health over 24 sec.  " .. MEAL .. "eating." }, { "Apple", 0, 5, "Use: Restores 61 health over 18 sec.  " .. MEAL .. "eating." }
    local function first(s) return (s.rows[1].what.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")) end
    ITEMS[4602][1] = "Melon" bags(4536, 4594, 4602) check(first(eatS) == "Best food: Rockscale Cod (5)", "just the best on the line: " .. first(eatS))
    check(is_order(eatS, 1) == "1.  Rockscale Cod (5) = 874 health / 2.  Melon (5) = 552 health / 3.  Apple (5) = 61 health", "the whole order: " .. tostring(is_order(eatS, 1)))
    bags(929, 1710) check(is_order(eatS, 2) == false or is_order(eatS, 3) == "1.  Greater Healing Potion (5) = 520 health / 2.  Healing Potion (5) = 320 health"
        or is_order(eatS, 2) == "1.  Greater Healing Potion (5) = 520 health / 2.  Healing Potion (5) = 320 health", "potions too: " .. tostring(is_order(eatS, 2)))
    bags(4536, 4602) check(first(eatS) == "Best food: Melon (5)", "moves up when the best runs out")
    ITEMS[4602], ITEMS[4536] = nil, nil
end
bags(1708, 3729) status(eatS, "Out of combat: Food: only buff food, so it's skipped / In combat: Healthstone: none in your bags / Healing potion: none in your bags")
do -- only when not Well Fed
    ITEMS[21072] = { "Smoked Sagefish", 0, 5, "Use: Restores 2,000 health over 21 sec.  " .. MEAL .. "eating.  Also restores 8 mana every 5 seconds for 10 min." }
    local function aura(on) wellFed = on fire("UNIT_AURA", "player") pass(1) end
    local plainFood, buffFood = TIP .. "/use [nocombat] item:4594", TIP .. "/use [nocombat] item:3729"
    bags(4594, 3729, 21072) want("Health", plainFood, "never: plain food")
    click("buffFood", "unfed") want("Health", buffFood, "not Well Fed: buff food")
    check(is_order(eatS, 1) == "1.  Soothing Turtle Bisque (5) = 1,392 health  Well Fed / 2.  Rockscale Cod (5) = 874 health", "in that order, without other bonuses: " .. tostring(is_order(eatS, 1)))
    aura(true) want("Health", plainFood, "Well Fed: plain food") local n = edits fire("UNIT_AURA", "player") pass(1) check(edits == n, "other buffs change nothing")
    aura(false) want("Health", buffFood, "worn off: buff food again")
    combat = true aura(true) want("Health", buffFood, "not during a fight") combat = false fire("PLAYER_REGEN_ENABLED") pass(1) want("Health", plainFood, "but right after")
    aura(false) hidden = true fire("UNIT_AURA", "player") pass(1) want("Health", plainFood, "saved when the game hides buffs") hidden = false aura(false) want("Health", buffFood, "back")
    bags(8078, 3729) want("Health", buffFood, "before conjured too") aura(true) want("Health", TIP .. "/use [nocombat] item:8078", "then conjured")
    bags(3729) check(eatS.rows[1].what.text:find("only buff food", 1, true), "nothing else to eat") aura(false) want("Health", buffFood, "until it wears off")
    -- Which bonus goes first, with the game's real wording.
    local function food(id, name, health, gain) ITEMS[id] = { name, 0, 5, "Use: Restores " .. health .. " health over 24 sec.  " .. MEAL .. "eating. If you spend at least 10 sec eating, you will become well fed and gain " .. gain .. " for 15 min. Additionally, experience gained from kills is increased by 5%." } end
    food(9001, "Halibut", 1673, "18 Fishing Skill") food(9002, "Bisque", 665, "5 Stamina") food(9003, "Steak", 600, "25 Strength and 10 Stamina") food(9004, "Squid", 900, "1% Critical Strike chance") food(9005, "Lollipop", 73, "2 Stamina and Spirit") food(9006, "Stew", 2000, "15% movement speed while in Westfall")
    bags(9001, 9002, 9003, 9004, 9005, 9006, 4594)
    local function eats(id, why) want("Health", TIP .. "/use [nocombat] item:" .. id, why) end
    local button = row("buffFood").button
    check(button.shown, "the button is there")
    CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffOrder = { "stamina", "strength", "agility" } fire("PLAYER_LOGIN") pass(3)
    eats(9003, "Stamina first")
    button.scripts.OnClick(button) local P = CanteenBuffOrder check(P.shown and P.at[1] == "TOPRIGHT", "opens on the side with room")
    P.list.GetTop = function() return 1000 end
    local mouse function GetCursorPosition() return 50, 1000 - (mouse - 0.5) * 22 end
    local function names() local n = {} for _, r in ipairs(P.rows) do n[#n + 1] = r.name.text end return table.concat(n, ", ") end
    check(names() == "Stamina, Strength, Agility, Attack power, Critical strike, Armor, Spell damage, Healing power, Intellect, Spirit, Don't Eat, Fishing", "every buff: " .. names())
    check(is_order(eatS, 1) == "1.  Steak (5) = 600 health  +25 Strength, +10 Stamina / 2.  Bisque (5) = 665 health  +5 Stamina / 3.  Lollipop (5) = 73 health  +2 Stamina, +2 Spirit / 4.  Squid (5) = 900 health  +1% Critical strike / 5.  Stew (5) = 2,000 health  Well Fed / 6.  Rockscale Cod (5) = 874 health", "the order: " .. tostring(is_order(eatS, 1)))
    check(P.ghost.scripts.OnUpdate == nil, "drag ghost has no idle OnUpdate before pickup")
    local function move(a, b) mouse = a P.rows[a].scripts.OnDragStart(P.rows[a]) check(P.ghost.shown and P.ghost.scripts.OnUpdate ~= nil and P.rows[a].alpha == 0.4, "picked up") mouse = b P.ghost.scripts.OnUpdate(P.ghost) P.rows[a].scripts.OnDragStop(P.rows[a]) pass(1) check(not P.ghost.shown and P.ghost.scripts.OnUpdate == nil and P.rows[math.max(1, math.min(b, 12))].alpha == 1, "put down") end
    move(10, 1) check(names():find("^Spirit, Stamina, Strength") and names():find("Intellect, Don't Eat, Fishing$"), "dragged up: " .. names()) eats(9005, "Spirit first")
    move(1, 10) check(names():find("^Stamina, Strength") and names():find("Spirit, Don't Eat, Fishing$"), "dragged down: " .. names()) eats(9003, "Stamina again")
    bags(9001, 4594) eats(4594, "Fishing is one you don't want") bags(9001, 9002, 9003, 9004, 9005, 9006, 4594) move(12, 1) check(names():find("Spirit, Don't Eat$"), "nothing left under it: " .. names()) eats(9001, "Fishing first") move(5, 5) check(names():find("^Fishing, Stamina"), "put back where it was") move(3, 40) check(names():find("Spirit, Don't Eat, Strength$"), "past the end is last: " .. names()) move(12, -5) check(names():find("^Strength, Fishing"), "past the top is first")
    bags(9002, 9004, 9005) eats(9002, "goes down the list to one you have: the bigger Stamina") bags(9004, 9006) eats(9004, "then the next") bags(9006, 4594) eats(9006, "a buff not on the list still counts")
    bags(9001, 9003) eats(9003, "Strength is first now") move(2, 1) eats(9001, "then Fishing") CanteenDB.lowFood = 33
    P.reset.scripts.OnClick(P.reset) pass(1) check(names():find("^Strength, Agility, Stamina") and names():find("Spirit, Don't Eat, Fishing$") and P.shown and CanteenDB.buffOrder == nil, "its own reset: " .. names()) eats(9003, "and the button follows") check(CanteenDB.lowFood == 33 and CanteenDB.buffFood == "unfed", "nothing else is reset") CanteenDB.lowFood = 20
    move(2, 1)
    mouse = 1 P.rows[1].scripts.OnDragStart(P.rows[1]) P:Hide() check(not P.ghost.shown and P.ghost.scripts.OnUpdate == nil, "closing it while dragging puts it down") button.scripts.OnClick(button) check(P.shown, "opens again") button.scripts.OnClick(button) check(not P.shown, "the button closes it too") button.scripts.OnClick(button)
    fire("PLAYER_LOGIN") pass(3) check(CanteenDB.buffFood == "unfed" and CanteenDB.buffOrder[1] == "agility" and #CanteenDB.buffOrder == 12, "both are kept after a reload")
    CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffOrder = { "spirit", "luck", "spirit" } fire("PLAYER_LOGIN") pass(3) check(table.concat(CanteenDB.buffOrder, " "):find("^spirit strength agility stamina.* never fishing$") and #CanteenDB.buffOrder == 12, "mends a broken list")
    CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffOrder = nil fire("PLAYER_LOGIN") pass(3)
    do -- the order follows your talents
        if P.shown then button.scripts.OnClick(button) end button.scripts.OnClick(button)
        function picked(order, reason, why) check(names():find("^" .. order), why .. ": " .. names()) check(P.reason.text == (reason and reason .. "\n" or "") .. "Drag to change it, or drop a buff under Don't Eat.", why .. ", says why: " .. tostring(P.reason.text)) check(#P.rows == 12 and select(2, names():gsub(",", "")) == 11, why .. ", has them all") end
        local NONE = "The usual order for your class (no main talent tree yet)."
        picked("Strength, Agility, Stamina", NONE, "no talents")
        points[1] = { 0, 20, 9 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) picked("Strength, Agility, Stamina", "Picked for Feral Combat, your main talent tree.", "feral")
        points[1] = { 5, 9, 15 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) picked("Healing power, Spirit, Intellect, Stamina", "Picked for Restoration, your main talent tree.", "restoration")
        bags(9003, 9005) eats(9005, "and the button follows: Spirit") check(CanteenDB.buffOrder == nil, "still not saved")
        points[2] = { 29, 0, 0 } spec = 2 fire("ACTIVE_COMBAT_CONFIG_CHANGED", 72) pass(1) picked("Spell damage, Intellect, Stamina", "Picked for Balance, your main talent tree.", "the other spec") eats(9003, "and the button follows back")
        points[2] = { 10, 10, 5 } fire("TRAIT_CONFIG_UPDATED", 72) pass(1) picked("Strength, Agility, Stamina", NONE, "two trees even")
        noConfig = true fire("PLAYER_LOGIN") pass(3) picked("Strength, Agility, Stamina", NONE, "talents not ready") noConfig, spec = false, 1 fire("PLAYER_ENTERING_WORLD") pass(1) picked("Healing power", "Picked for Restoration, your main talent tree.", "ready a moment later")
        move(4, 1) picked("Stamina, Healing power, Spirit", nil, "changed by you")
        points[1] = { 0, 29, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) picked("Stamina, Healing power, Spirit", nil, "new talents leave yours alone")
        P.reset.scripts.OnClick(P.reset) pass(1) picked("Strength, Agility, Stamina", "Picked for Feral Combat, your main talent tree.", "reset goes by talents")
        for _, old in ipairs({ "stamina,strength,agility,attack power,critical strike,armor,spell damage,healing power,intellect,spirit,fishing", "stamina,spell damage,intellect,critical strike,spirit,healing power,strength,agility,attack power,armor,fishing" }) do
            local list = {} for key in old:gmatch("[^,]+") do list[#list + 1] = key end CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffOrder = list fire("PLAYER_LOGIN") pass(3) check(CanteenDB.buffOrder == nil, "an order you never changed goes by talents now")
        end
        points[1] = { 0, 0, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1)
    end
    do -- picking a role
        local D = P.dropdown
        local function choose(name) check(D.radios[name] ~= nil, "a choice: " .. name) D.radios[name]() pass(1) check(D.text == name, "shows it: " .. tostring(D.text)) end
        local function choices() local n = {} for name in pairs(D.radios) do n[#n + 1] = name end table.sort(n) return table.concat(n, ", ") end
        points[1] = { 0, 29, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) P.reset.scripts.OnClick(P.reset) pass(1)
        check(D.text == "Match my talents" and choices() == "Casting, Healing, Match my talents, Melee damage, Tanking", "to start with: " .. choices())
        choose("Tanking") picked("Stamina, Armor, Strength, Agility", nil, "tanking") choose("Casting") picked("Spell damage, Intellect, Stamina", nil, "casting") choose("Melee damage") picked("Strength, Agility, Stamina", nil, "melee")
        choose("Healing") picked("Healing power, Spirit", nil, "healing") bags(9003, 9005) eats(9005, "and the button follows")
        points[1] = { 29, 0, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) picked("Healing power, Spirit", nil, "new talents leave the role alone") fire("PLAYER_LOGIN") pass(3) check(CanteenDB.buffRole == "heal", "kept after a reload")
        if P.shown then button.scripts.OnClick(button) end button.scripts.OnClick(button)
        -- Don't Eat is the same in all of them.
        move(4, 12) check(names():find("Don't Eat, Fishing, Stamina$") and D.text == "Healing", "out goes Stamina, still healing: " .. names() .. ", " .. tostring(D.text)) choose("Tanking") check(names():find("^Armor, Strength, Agility") and names():find("Don't Eat, Fishing, Stamina$"), "still out when tanking: " .. names())
        choose("Match my talents") picked("Spell damage, Intellect, Critical strike", "Picked for Balance, your main talent tree.", "and by talents") check(names():find("Stamina$"), "still out")
        -- Your own order.
        check(not D.radios["My own order"], "not listed until you make one") move(2, 1) check(D.text == "My own order" and names():find("^Intellect, Spell damage"), "dragging makes it yours: " .. tostring(D.text))
        choose("Healing") check(names():find("^Healing power"), "a role over it") choose("My own order") check(names():find("^Intellect, Spell damage") and names():find("Don't Eat, Fishing, Stamina$"), "and back to yours: " .. names())
        move(12, 1) check(names():find("^Stamina, Intellect") and names():find("Don't Eat, Fishing$"), "Stamina back in: " .. names()) choose("Tanking") check(names():find("^Stamina, Armor") and names():find("Don't Eat, Fishing$"), "in the others too: " .. names())
        CanteenDB.buffRole = "juggler" fire("PLAYER_LOGIN") pass(3) check(CanteenDB.buffRole == "own", "a role that isn't one")
        P.reset.scripts.OnClick(P.reset) pass(1) check(D.text == "Match my talents" and CanteenDB.buffOrder == nil and not D.radios["My own order"], "reset: " .. tostring(D.text))
        points[1] = { 0, 0, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1)
    end
    do -- with Forever Leveling BiS
        local D, spec38, picks, tell = P.dropdown, nil, "feral", nil
        local W = {
            feral = { str = 2, agi = 2.2, sta = 0.5, atkpwr = 1, critPct = 11.5, armor = 0.03 },
            bear = { str = 2, agi = 5, sta = 8.4, atkpwr = 1, critPct = 33, armor = 0.73 },
            balance = { splpwr = 1, int = 0.12, sta = 0.09, critPct = 1.7 }, restoration = { splheal = 1, splpwr = 1, int = 0.6, spi = 1.6 },
            feralpvp = { sta = 9, str = 1 },
        }
        local function choose(name) D.radios[name]() pass(1) check(D.text == name, "shows it: " .. tostring(D.text)) end
        local function using(name) return "Picked for " .. name .. " by Forever Leveling BiS." end
        points[1] = { 0, 29, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) P.reset.scripts.OnClick(P.reset) pass(1)
        ForeverLevelingBiS_API = { version = 9, OnChanged = function(f) assert(not tell, "listens twice") tell = f end, GetSpec = function() return picks end,
            GetBuild = function(_, s) return s == "feralpvp" and { parent = "feral" } or nil end, GetWeights = function(c, s) assert(c == "DRUID") return W[s] end }
        fire("PLAYER_LOGIN") pass(3) fire("PLAYER_LOGIN") pass(3) check(tell ~= nil, "listens for changes")
        if P.shown then button.scripts.OnClick(button) end button.scripts.OnClick(button)
        picked("Agility, Strength, Attack power, Critical strike, Stamina, Armor", using("Cat"), "a cat")
        choose("Tanking") picked("Stamina, Armor, Agility, Critical strike, Strength, Attack power", using("Bear"), "tanking is Bear, whatever is picked there")
        local shown = {} D.tips["Tanking"]({ SetText = function() end, AddLine = function(_, l) shown[1] = l end }) check(shown[1] == "Starts with Stamina, then Armor and Agility.", "the tip too: " .. tostring(shown[1]))
        choose("Casting") picked("Spell damage", using("Balance"), "casting") check(not names():find("^Spell damage, Healing"), "healing is no use to it: " .. names())
        choose("Healing") picked("Healing power, Spirit, Intellect", using("Restoration"), "healing") check(not names():find("^[^S]*Spell damage"), "spell damage is no use to it: " .. names())
        choose("Match my talents") picks = "bear" tell() tell() pass(2) picked("Stamina, Armor, Agility", using("Bear"), "picked Bear there, and Feral has both")
        picks = "restoration" tell() pass(2) picked("Agility, Strength", using("Cat"), "your talents over its spec")
        picks = "feralpvp" tell() pass(2) picked("Stamina, Strength", using("Cat"), "its PvP one") picks = "feral" tell() pass(2)
        W.feral.sta = 9 tell() picked("Agility, Strength", using("Cat"), "waits a moment") pass(2) picked("Stamina, Agility", using("Cat"), "then follows its numbers")
        bags(9003, 9005) eats(9003, "and so does the button") W.feral.sta = 0.5 fire("PLAYER_ENTERING_WORLD") pass(1)
        move(5, 1) picked("Stamina, Agility", nil, "your own order") tell() pass(2) picked("Stamina, Agility", nil, "its changes leave yours alone") P.reset.scripts.OnClick(P.reset) pass(1)
        local ask = ForeverLevelingBiS_API.GetWeights
        ForeverLevelingBiS_API.GetWeights = function() error("changed") end tell() pass(2) picked("Strength, Agility, Stamina", "Picked for Feral Combat, your main talent tree.", "if it breaks")
        ForeverLevelingBiS_API.GetWeights = function() return nil end tell() pass(2) picked("Strength, Agility, Stamina", "Picked for Feral Combat, your main talent tree.", "if it has nothing")
        ForeverLevelingBiS_API.GetWeights = ask tell() pass(2) picked("Agility, Strength", using("Cat"), "and back") ForeverLevelingBiS_API.version = 3 tell() pass(2) picked("Strength, Agility, Stamina", "Picked for Feral Combat, your main talent tree.", "an old version")
        ForeverLevelingBiS_API = nil fire("PLAYER_LOGIN") pass(3) picked("Strength, Agility, Stamina", "Picked for Feral Combat, your main talent tree.", "without it")
        points[1] = { 0, 0, 0 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1)
    end
    do -- buffs you don't want
        button.scripts.OnClick(button) button.scripts.OnClick(button)
        check(names() == "Strength, Agility, Stamina, Attack power, Critical strike, Armor, Spell damage, Healing power, Intellect, Spirit, Don't Eat, Fishing", "to start with: " .. names())
        bags(9002, 9003, 4594) move(3, 12) check(names():find("Don't Eat, Fishing, Stamina$"), "Stamina is out: " .. names())
        check(P.rows[10].number.text == "" and P.rows[11].number.text == "" and P.rows[9].number.text == "9.", "only the ones you want are numbered")
        eats(9003, "the steak still has Strength") bags(9002, 4594) eats(4594, "only Stamina, so it's skipped") bags(9006, 4594) eats(9006, "one with no buff listed is still eaten")
        bags(9002) check(eatS.rows[1].what.text:find("buff food", 1, true), "says why there's nothing: " .. tostring(eatS.rows[1].what.text))
        local before = names() P.rows[10].scripts.OnDragStart(P.rows[10]) check(not P.ghost.shown, "the line itself can't be dragged") P.rows[10].scripts.OnDragStop(P.rows[10]) check(names() == before, "and nothing moved")
        fire("PLAYER_LOGIN") pass(3) check(table.concat(CanteenDB.buffNever, " ") == "fishing stamina" and CanteenDB.buffRole == "auto" and CanteenDB.buffOrder == nil, "kept after a reload, and the order still goes by your talents")
        button.scripts.OnClick(button) button.scripts.OnClick(button) move(12, 1) bags(9002, 4594) eats(9002, "back in") check(names():find("^Stamina, Strength"), "at the top: " .. names())
        local function from(list, want, why) local l = {} for key in list:gmatch("[^,]+") do l[#l + 1] = key end CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffOrder = l fire("PLAYER_LOGIN") pass(3) local now = table.concat(CanteenDB.buffOrder, ",") check(now:find(want), why .. ": " .. now) end
        from("spirit,stamina,strength,agility,attack power,critical strike,armor,spell damage,healing power,intellect,fishing", "intellect,never,fishing$", "your order from before, Fishing last")
        from("fishing,stamina,strength,agility,attack power,critical strike,armor,spell damage,healing power,intellect,spirit", "^fishing,stamina.*spirit,never$", "your order from before, Fishing moved up")
        from("never,spirit", "never,spirit,fishing$", "a missing buff is one you want") check(CanteenDB.buffOrder[1] == "strength", "and starts in the usual order")
        CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffOrder = nil fire("PLAYER_LOGIN") pass(3)
    end
    for old, new in pairs({ [true] = "never", [false] = "always", unfed = "unfed" }) do CanteenDB.saveBuffFood = old fire("PLAYER_LOGIN") pass(3) check(CanteenDB.buffFood == new and CanteenDB.saveBuffFood == nil, "from the old setting: " .. new) end
    CanteenDB.buffFood = "unfed" fire("PLAYER_LOGIN") pass(3) bags(9001, 9002, 9003, 9004, 9005, 9006, 4594) aura(true) eats(4594, "plain food once Well Fed") aura(false)
    click("buffFood", "never") check(not button.shown and not P.shown, "only there when it matters") ITEMS[21072] = nil for id = 9001, 9006 do ITEMS[id] = nil end bags(1708, 3729)
end
click("buffFood", "always") check(eatS.rows[1].what.text:find("Bisque", 1, true), "buff food")
bags(8078, 1708) want("Mana", TIP .. "/use [nocombat] item:8078", "a meal that restores both, mana") want("Health", TIP .. "/use [nocombat] item:8078", "and health")
bags() status(wrapS, "Any time: Bandage: none you can use")
combat = true click("eatFight", "none") combat = false fire("PLAYER_REGEN_ENABLED") pass(1)
bags(8544) click("bandageOn", "friend")
want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@mouseover,help,nodead][@player] item:8544", "friend")
for _, w in ipairs(widgets) do if w.scripts.OnDragStart and w.scripts.OnEnter and w.kind == "Button" then w.scripts.OnEnter(w) w.scripts.OnDragStart(w) w.scripts.OnLeave(w) end end
check(picked == "Band (Canteen)", "dragging picks up the macro")

-- The gold pulse on icons that aren't on a bar.
bars = {} fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0) check(eatS.hint.shown and drinkS.hint.shown and wrapS.hint.shown and eatS.hint.lit_now, "all three pulse") check(eatS.back.shown and drinkS.back.shown and wrapS.back.shown and wrapS.missing.text:find("Not on your bars", 1, true), "and are gold, saying why")
bars = { [30] = "HP (Canteen)" } fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0) check(not eatS.hint.shown and drinkS.hint.shown, "stops once it's on a bar") check(not eatS.back.shown and eatS.missing.text == "" and drinkS.back.shown, "and that one looks normal again")
bars = {} fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0) check(eatS.hint.shown, "back when it's taken off")

-- Telling you the bar button changed.
local saidBefore = #said
local actionParent, multiParent = widget(), widget()
for i = 1, 12 do _G["MultiBarRightButton" .. i] = widget() _G["MultiBarRightButton" .. i].madeIn = multiParent
    _G["ActionButton" .. i] = widget() _G["ActionButton" .. i].madeIn = actionParent _G["ActionButton" .. i].action = 72 + i end
local function lit() local n = 0 for _, w in ipairs(widgets) do if w.lit_now and w ~= eatS.hint and w ~= drinkS.hint and w ~= wrapS.hint then n = n + 1 end end return n end
local function set(_, setting, value) pick(setting, value) pass(0) end -- without waiting for the note to go away
bag = { { 1710, 5 }, { 5512, 1 }, { 4594, 5 }, { 1708, 5 }, { 3827, 5 }, { 8544, 5 } } fire("BAG_UPDATE_DELAYED") pass(10)
click("eatFight", "healing") click("healWith", "stone-potion") pass(10)
bars = {} set(eatS, "healWith", "stone") check(eatS.note.text == "" and lit() == 0, "not on a bar: nothing to say")
bars = { [30] = "HP (Canteen)", [31] = "MP (Canteen)" }
set(eatS, "healWith", "stone-potion") check(eatS.note.text:find("Bar button updated", 1, true) and lit() == 1, "says so and glows " .. lit())
for _, w in ipairs(widgets) do
    if w.lit_now and w.at and w.at[2] then check(w.madeIn == w.at[2].madeIn, "the glow follows its action bar's visibility and alpha") end
end
check((drinkS.note.text or "") == "", "only the one that changed")
pass(4) check(eatS.note.text == "" and lit() == 0, "then stops")
set(eatS, "healWith", "stone") pass(2) set(eatS, "healWith", "stone-potion") pass(2) check(eatS.note.text ~= "", "a second change starts the fade over") pass(2) check(eatS.note.text == "", "then it fades")
set(eatS, "healWith", "stone") CanteenFrame:Hide() CanteenFrame:Show() check(eatS.note.text == "", "closing the window clears it") pass(1) set(eatS, "healWith", "stone-potion") pass(4)
set(eatS, "healWith", "stone-potion") check(eatS.note.text:find("Already up to date", 1, true) and lit() == 0, "same answer") pass(4)
bars = { [1] = "HP (Canteen)", [73] = "HP (Canteen)", [30] = "HP (Canteen)" }
set(eatS, "healWith", "stone") check(lit() == 2, "the main bar page you can see, and Bar 4: " .. lit()) pass(4) set(eatS, "healWith", "stone-potion") pass(4)
bag[1] = nil bag = { { 929, 5 }, { 4594, 5 } } fire("BAG_UPDATE_DELAYED") pass(1) check(lit() == 0 and eatS.note.text == "", "bag changes don't glow")
combat = true set(eatS, "eatFight", "none") check(eatS.note.text:find("Updates after combat", 1, true) and lit() == 0, "waits in combat") pass(20)
check(eatS.note.text:find("Updates after combat", 1, true), "and keeps saying so")
combat = false fire("PLAYER_REGEN_ENABLED") pass(0.3) check(eatS.note.text:find("Bar button updated", 1, true) and lit() == 2, "then updates") pass(4)
check(#said == saidBefore, "nothing in chat")
do -- a sound when something you change updates a macro
    local function heard(want, what) check(sounds == want, what .. ": " .. sounds) sounds = 0 end
    local keep = bag
    bag = { { 1710, 5 }, { 5512, 1 }, { 4594, 5 } } fire("BAG_UPDATE_DELAYED") pass(1) click("eatFight", "healing") click("healWith", "stone-potion") sounds = 0
    click("healWith", "stone") heard(1, "one sound for a change") click("healWith", "stone") heard(0, "none if the macro is the same")
    bag = { { 5512, 1 } } fire("BAG_UPDATE_DELAYED") pass(1) heard(0, "none when your bags change it")
    bag = { { 1710, 5 }, { 5512, 1 }, { 4594, 5 } } fire("BAG_UPDATE_DELAYED") pass(1) heard(0, "or change it back")
    combat = true click("healWith", "stone-potion") heard(0, "not in combat") combat = false fire("PLAYER_REGEN_ENABLED") pass(1) heard(1, "but right after it")
    click("healWith", "stone") sounds = 0
    fire("PLAYER_LOGIN") pass(5) heard(0, "quiet when you log in")
    click("eatFight", "healing") click("healWith", "stone-potion") bag = keep fire("BAG_UPDATE_DELAYED") pass(5)
end
do -- shining when buff food is next
    local function aura(v) wellFed = v fire("UNIT_AURA", "player") pass(1) end
    local plain, buff = TIP .. "/use [nocombat] item:4594", TIP .. "/use [nocombat] item:3729"
    click("eatFight", "healing") click("healWith", "stone-potion") bars = { [30] = "HP (Canteen)", [31] = "MP (Canteen)" } aura(false) bags(4594, 3729) pass(5)
    CanteenDB.buffFood = "always" fire("PLAYER_LOGIN") pass(5) check(lit() == 0, "only for the setting that goes by Well Fed")
    click("buffFood", "unfed") pass(5) want("Health", buff, "buff food is next") check(lit() == 1, "so it shines: " .. lit()) pass(60) check(lit() == 1, "and keeps shining")
    for _, w in ipairs(widgets) do
        if w.lit_now and w.at and w.at[2] then check(w.madeIn == w.at[2].madeIn, "the persistent shine follows its action bar's visibility and alpha") end
    end
    aura(true) check(lit() == 0, "stops once Well Fed") want("Health", plain, "plain food") aura(false) check(lit() == 1, "again when it wears off")
    aura(now + 900) check(lit() == 0, "15 minutes of it") pass(865) check(lit() == 0, "not with over 30 seconds left") want("Health", plain, "still plain food")
    pass(8) check(lit() == 1, "under 30 seconds left") want("Health", buff, "and buff food is next again")
    aura(now + 900) check(lit() == 0, "ate again") pass(300) aura(now + 900) pass(600) check(lit() == 0, "a fresh buff counts from its own time") want("Health", plain, "still plain") pass(275) check(lit() == 1, "then runs low too")
    aura(now + 100) check(lit() == 0, "a short one") combat = true fire("PLAYER_REGEN_DISABLED") pass(80) check(lit() == 0, "not in combat") combat = false fire("PLAYER_REGEN_ENABLED") pass(1) check(lit() == 1, "right after it") want("Health", buff, "with buff food")
    fire("PLAYER_REGEN_DISABLED") check(lit() == 0, "off when a fight starts") combat = true fire("ACTIONBAR_SLOT_CHANGED", 30) pass(1) check(lit() == 0, "stays off") combat = false fire("PLAYER_REGEN_ENABLED") pass(1)
    bags(4594) check(lit() == 0, "no buff food left") bags(4594, 3729) check(lit() == 1, "back with more")
    bars = { [1] = "HP (Canteen)", [73] = "HP (Canteen)" } fire("ACTIONBAR_SLOT_CHANGED", 1) pass(1) check(lit() == 1, "moved to the main bar, the page you can see")
    _G.ActionButton1.action = 97 fire("UPDATE_BONUS_ACTIONBAR") pass(1) check(lit() == 0, "another form without it") _G.ActionButton1.action = 73 fire("ACTIONBAR_PAGE_CHANGED") pass(1) check(lit() == 1, "and back")
    click("buffFood", "never") pass(5) check(lit() == 0, "off with Never") aura(false)
end
bars = {}
bag = { { 1710, 5 }, { 5512, 1 }, { 4594, 5 }, { 1708, 5 }, { 3827, 5 }, { 8544, 5 } } fire("BAG_UPDATE_DELAYED") pass(1)

-- The reminder.
local function plain(t) return (t:gsub("|T.-|t ", ""):gsub("%s+", " ")) end
local function rows() local out = {} for _, r in ipairs(CanteenReminder.rows) do if r.shown then out[#out + 1] = r.name.text .. ": " .. r.count.text end end return table.concat(out, " ") end
local function shown() return CanteenReminder and CanteenReminder.shown and (rows():gsub(": 0/%d+", ": none"):gsub("/%d+", "")) end
click("eatFight", "healing") click("healWith", "stone-potion") click("drinkFight", "mana") click("buffFood", "never")
CanteenDB.carried = {} said = {}
when(false) check(not shown(), "off hides it")
local function town() resting = false fire("PLAYER_UPDATE_RESTING") resting = true fire("PLAYER_UPDATE_RESTING") end
bag = { { 1708, 3 }, { 4594, 6 }, { 3729, 9 }, { 1710, 1 }, { 3827, 3 } } CanteenDB.carried = {} fire("BAG_UPDATE_DELAYED") pass(1000)
town() check(not shown(), "off stays off")
when(true) check(not shown(), "changing the setting shows nothing") pass(400)
local function lows(food, water, healing, mana, wraps) CanteenDB.lowFood, CanteenDB.lowWater, CanteenDB.lowHealing, CanteenDB.lowMana, CanteenDB.lowBandage = food, water, healing, mana, wraps fire("BAG_UPDATE_DELAYED") pass(1) end
lows(6, 6, 3, 3, 3) pass(400) -- small numbers for these
town() check(shown() == "Healing potions: 1 Water: 3", "reaching town: " .. tostring(shown()))
pass(10.5) check(shown() and CanteenReminder.fade.run, "fading after 10 seconds") pass(1) check(not shown(), "then gone")
town() check(not shown(), "not again so soon") pass(400) town() check(shown(), "later it does")
CanteenReminder.scripts.OnClick(CanteenReminder) check(not shown(), "a click closes it") pass(400)
fire("PLAYER_UPDATE_RESTING") check(not shown(), "still in town")
bag = { { 1708, 20 }, { 8077, 1 }, { 4594, 6 }, { 3827, 3 } } fire("BAG_UPDATE_DELAYED") pass(1)
town() check(shown() == "Healing potions: none", "ran out, and water counts together: " .. tostring(shown())) pass(400)
click("eatFight", "none") town() check(not shown(), "potions the button doesn't use don't count") pass(400)
click("eatFight", "healing") pass(400) combat = true town() check(not shown(), "never in combat") combat = false fire("PLAYER_REGEN_ENABLED") pass(1)
-- Portable sleeping bag (Cozy Sleeping Bag, Resting aura 1331671) doesn't count as town.
pass(400) resting = false fire("PLAYER_UPDATE_RESTING")
sleepingBag = true resting = true fire("PLAYER_UPDATE_RESTING") check(not shown(), "sleeping bag Resting aura 1331671 doesn't pop town banner")
resting = false fire("PLAYER_UPDATE_RESTING")
sleepingBag = "name" resting = true fire("PLAYER_UPDATE_RESTING") check(not shown(), "sleeping bag Resting name fallback doesn't pop town banner")
sleepingBag = false resting = false fire("PLAYER_UPDATE_RESTING")
pass(400) resting = true fire("PLAYER_UPDATE_RESTING") check(shown() == "Healing potions: none", "real town still pops after leaving sleeping bag: " .. tostring(shown())) pass(12)

-- Any time out of combat: once when low, again only after restocking.
resting = false fire("PLAYER_UPDATE_RESTING")
local function have(water, food) bag = { { 1708, water }, { 4594, food } } if water == 0 then table.remove(bag, 1) end fire("BAG_UPDATE_DELAYED") pass(1) end
click("eatFight", "none") click("drinkFight", "none") CanteenDB.carried = {} have(20, 20) pass(12)
have(20, 20) when(true) pass(12)
have(6, 20) check(not shown(), "6 isn't low")
have(5, 20) check(not shown(), "nor is 5, out here") have(3, 20) check(not shown(), "nor exactly half")
have(2, 20) check(shown() == "Water: 2", "under half is: " .. tostring(shown())) pass(12)
have(1, 20) check(not shown(), "not on every drink")
have(0, 20) check(not shown(), "nor when it runs out") have(20, 20)
combat = true have(0, 20) check(not shown(), "waits in combat") combat = false fire("PLAYER_REGEN_ENABLED") pass(1)
check(shown() == "Water: none", "after combat: " .. tostring(shown())) pass(12)
have(3, 20) check(not shown(), "picking some up isn't news") pass(12)
have(1, 20) have(0, 20) check(not shown(), "nor is running out again before you've restocked") have(5, 20) have(2, 20) check(not shown(), "nor getting low again, one short of enough")
fire("PLAYER_LOGIN") pass(5) check(not shown() and CanteenDB.told.Water == true, "nor logging in") have(6, 20) check(CanteenDB.told.Water == nil, "restocked")
have(5, 20) have(6, 20) have(5, 20) check(not shown(), "going back and forth at your number is quiet")
have(2, 20) check(shown() == "Water: 2", "low again after restocking") pass(12) fire("PLAYER_LOGIN") pass(5) check(not shown(), "logging in doesn't repeat it") have(0, 20) check(not shown(), "nor does running out")
have(20, 20) have(2, 5) check(shown() == "Water: 2", "lists only what's under half: " .. tostring(shown())) pass(400) resting = true fire("PLAYER_UPDATE_RESTING") check(shown() == "Food: 5 Water: 2", "and everything to top up in town: " .. tostring(shown())) pass(12)
resting = false fire("PLAYER_UPDATE_RESTING") have(20, 20) unloaded[1708] = true fire("PLAYER_ENTERING_WORLD") pass(1) check(not shown(), "not while your bags are loading") unloaded[1708] = nil fire("ITEM_DATA_LOAD_RESULT", 1708, true) pass(1) check(not shown() and next(CanteenDB.told) == nil, "nor after") pass(400)
have(20, 20) have(2, 20) check(shown() == "Water: 2", "still works")
-- The counts stay right while it's up, and making the first ones isn't news out in the world.
resting = false fire("PLAYER_UPDATE_RESTING") pass(12)
have(3, 20) check(shown() == "Water: 3" or shown() == false or shown() == nil, "sanity") pass(12)
have(20, 20) have(2, 20) check(shown() == "Water: 2", "low") have(5, 20) check(shown() == "Water: 5", "counts up while it's up, past half: " .. tostring(shown()))
have(3, 20) check(shown() == "Water: 3", "and down") pass(5) have(2, 20) pass(6) check(not shown(), "a new count doesn't restart the 10 seconds")
have(20, 20) have(2, 20) check(shown() == "Water: 2", "low once more") have(20, 20) check(not shown(), "gone as soon as you're not low")
do
    CanteenDB.carried["Bandages"] = nil
    local function wraps(n) bag = { { 1708, 20 }, { 4594, 20 }, n > 0 and { 8544, n } or nil } fire("BAG_UPDATE_DELAYED") pass(1) end
    wraps(0) wraps(1) check(not shown(), "making your first bandage isn't news") wraps(2) check(not shown(), "nor the second")
    wraps(1) check(not shown(), "still low, already known") wraps(3) wraps(0) check(shown() == "Bandages: none", "running out is") wraps(1) check(shown() == "Bandages: 1", "counts up as you make them") wraps(3) check(not shown(), "enough") 
    wraps(2) check(not shown(), "2 of 3 is fine") wraps(1) check(shown() == "Bandages: 1", "low from using them") pass(12) CanteenDB.carried["Bandages"] = nil have(20, 20)
end
do -- in town, it shows how far along you are
    local function wraps(n) bag = { { 1708, 20 }, { 4594, 20 }, n > 0 and { 8544, n } or nil } fire("BAG_UPDATE_DELAYED") pass(1) end
    local function text() return CanteenReminder.shown and rows() end
    CanteenDB.carried["Bandages"] = nil CanteenDB.lowBandage = 10 wraps(0) pass(400) resting = true fire("PLAYER_UPDATE_RESTING") pass(30) check(not shown(), "nothing low yet")
    wraps(1) check(text() == "Bandages: 1/10", "the first one: " .. tostring(text())) pass(6) wraps(2) check(text() == "Bandages: 2/10", "the next") pass(6) check(shown(), "each one keeps it up") pass(6) check(not shown(), "then it fades")
    wraps(3) check(text() == "Bandages: 3/10", "back for the next one") CanteenReminder.scripts.OnClick(CanteenReminder) wraps(4) check(not shown(), "not after you dismiss it")
    resting = false fire("PLAYER_UPDATE_RESTING") wraps(5) check(not shown(), "quiet out in the world") pass(400) when(false) resting = true fire("PLAYER_UPDATE_RESTING") wraps(6) check(not shown(), "nor with the notice off")
    when(true) pass(12) wraps(7) check(text() == "Bandages: 7/10", "a new visit: " .. tostring(text())) wraps(10) check(not shown(), "done at 10")
    -- Clicking the bandages opens First Aid.
    local b, over = CanteenReminder, false
    b.bandages.IsMouseOver = function() return over end
    pass(12) wraps(8) wraps(9) check(text() == "Bandages: 9/10" and b.bandages.shown, "bandages can be clicked")
    over = true pass(8) b.scripts.OnClick(b, "LeftButton") check(opened == 1 and shown(), "opens First Aid and stays") pass(8) check(shown(), "10 more seconds") wraps(8) wraps(9) check(shown(), "not dismissed")
    b.scripts.OnDragStart(b) b.scripts.OnDragStop(b) check(opened == 1, "dragging there doesn't open it")
    combat = true b.scripts.OnClick(b, "LeftButton") combat = false check(opened == 1 and not shown(), "in combat it only closes")
    resting = false fire("PLAYER_UPDATE_RESTING") wraps(10) wraps(2) check(shown(), "low out in the world") pass(8) b.scripts.OnClick(b, "LeftButton") check(opened == 2, "opens there too")
    pass(8) wraps(3) pass(8) check(text() == "Bandages: 3/10", "making more keeps it up") pass(4) check(not shown(), "then it fades")
    over = false wraps(10) wraps(2) b.scripts.OnClick(b, "LeftButton") check(opened == 2 and not shown(), "a click beside them closes it")
    over = true firstAid = false wraps(10) wraps(2) check(not b.bandages.shown, "not without First Aid") b.scripts.OnClick(b, "LeftButton") check(opened == 2 and not shown(), "so it just closes") firstAid = true
    wraps(10) bag = { { 1708, 2 }, { 4594, 20 }, { 8544, 10 } } fire("BAG_UPDATE_DELAYED") pass(1) check(shown() == "Water: 2" and not b.bandages.shown, "nothing to click when only water is low")
    bag = { { 1708, 2 }, { 4594, 2 }, { 8544, 4 } } fire("BAG_UPDATE_DELAYED") pass(1) check(text() == "Food: 2/6 Water: 2/6 Bandages: 4/10" and b.bandages.at[2] == b.rows[3] and b.bandages.shown, "a row each, in order: " .. text())
    check(b.size[2] == 114, "taller for each row: " .. b.size[2]) have(20, 20) over = false
    b.bandages.scripts.OnEnter(b.bandages) check(tipTitle == "Click to open First Aid", "says what a click does") b.scripts.OnEnter(b) check(tipTitle == "Low on supplies" and tipText == "Drag to move", "and what the rest does")
    CanteenDB.carried["Bandages"] = nil CanteenDB.lowBandage = 3 have(20, 20) pass(12)
end
lows(20, 20, 5, 5, 10) pass(12) -- the defaults again
-- Your own numbers.
local boxes = {}
for _, x in ipairs(CanteenFrame.boxes) do boxes[x.setting] = x end
local function number(setting, typed) local x = boxes[setting] x:SetText(typed) x.scripts.OnEditFocusLost(x) pass(12) end
check(boxes.lowFood.text == "20" and boxes.lowBandage.text == "10", "boxes show the numbers")
do
    local at, shift
    function IsShiftKeyDown() return shift end
    for name, x in pairs(boxes) do x.SetFocus = function() at = name end end
    local function tab(from, back) at, shift = nil, back boxes[from].scripts.OnTabPressed(boxes[from]) return at end
    check(tab("lowFood") == "lowHealing" and tab("lowHealing") == "lowWater" and tab("lowMana") == "lowBandage", "Tab goes to the next number")
    check(tab("lowBandage") == "lowFood", "and around to the first") check(tab("lowHealing", true) == "lowFood" and tab("lowFood", true) == "lowBandage", "Shift+Tab goes back")
    CanteenDB.lowWaterOn = false check(tab("lowHealing") == "lowMana" and tab("lowMana", true) == "lowHealing", "skips one that's unchecked") CanteenDB.lowWaterOn = true
end
number("lowWater", "20") check(CanteenDB.lowWater == 20, "saved") have(20, 20) check(not shown(), "20 isn't fewer than 20")
have(19, 20) check(not shown(), "19 is fine too, out here") have(10, 20) check(not shown(), "and 10") have(9, 20) check(shown() == "Water: 9", "9 isn't: " .. tostring(shown())) pass(12)
number("lowWater", "") check(CanteenDB.lowWater == 20 and boxes.lowWater.text == "20", "empty keeps the old number")
boxes.lowWater:SetText("7") boxes.lowWater.scripts.OnEscapePressed(boxes.lowWater) check(boxes.lowWater.text == "20", "Escape undoes")
number("lowWater", "1") have(20, 20) have(1, 20) check(not shown(), "1: one left is fine") have(0, 20) check(shown() == "Water: none", "1: gone") pass(12)
number("lowWater", "0") check(CanteenDB.lowWater == 1 and boxes.lowWater.text == "1", "0 keeps the old number")
local tick = row("lowWater").check
check(tick.checked == true, "checked to start with") tick.scripts.OnClick(tick) check(CanteenDB.lowWaterOn == false and tick.checked == false, "unchecked") pass(12)
have(20, 20) have(0, 20) check(not shown(), "unchecked: never") have(0, 2) check(shown() == "Food: 2", "the others still count: " .. tostring(shown())) pass(12) have(20, 20)
tick.scripts.OnClick(tick) check(CanteenDB.lowWaterOn and tick.checked == true, "checked again") pass(12)
number("lowWater", "6") have(20, 20) have(2, 20) check(shown() == "Water: 2", "back to 6")
-- Out in the world, and again in town a moment later.
resting = false fire("PLAYER_UPDATE_RESTING") pass(400) have(20, 20) have(2, 20) check(shown(), "in the world") pass(30) check(not shown(), "gone")
resting = true fire("PLAYER_UPDATE_RESTING") check(shown() == "Water: 2", "again in town") pass(30)
resting = false fire("PLAYER_UPDATE_RESTING") resting = true fire("PLAYER_UPDATE_RESTING") check(not shown(), "not each time you step outside") pass(400)
when(false) resting = false fire("PLAYER_UPDATE_RESTING") resting = true fire("PLAYER_UPDATE_RESTING") check(not shown(), "town unchecked")
when(true) have(20, 20) have(2, 20)
local function is(got, want, why) check(got == want, why .. "\n  wanted: " .. tostring(want) .. "\n  got:    " .. tostring(got)) end
-- Moving it.
local b = CanteenReminder
b.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 300, -40 end
b.scripts.OnDragStart(b) pass(20) check(shown(), "stays while you drag it")
b.scripts.OnDragStop(b) check(CanteenDB.bannerSpot[1] == "TOPLEFT" and CanteenDB.bannerSpot[3] == 300 and CanteenDB.bannerSpot[4] == -40, "spot saved")
pass(9) check(shown(), "10 more seconds after a move") pass(3) check(not shown(), "then gone")
have(20, 20) have(2, 20) pass(9.75) check(shown(), "fading") b.scripts.OnDragStart(b) pass(5) check(shown(), "grabbing it stops the fade") b.scripts.OnDragStop(b) pass(12) check(not shown(), "gone after that")
-- Right-clicking it.
CanteenFrame:Hide() have(20, 20) have(2, 20) check(shown(), "a banner to right-click") CanteenFrame.Tabs[1].scripts.OnClick() b.scripts.OnClick(b, "RightButton") check(tabNow == 2, "the banner opens the restocking tab")
check(CanteenFrame.shown and not shown(), "opens the settings and closes the banner") pass(12)
have(20, 20) have(2, 20) b.scripts.OnClick(b, "RightButton") check(CanteenFrame.shown and shown(), "with the settings open, both stay") b.scripts.OnClick(b, "LeftButton") check(not shown(), "a left click still dismisses it") pass(12)
-- Setting a key from the window.
do
    local before = bars
    bars = {} fire("ACTIONBAR_SLOT_CHANGED", 30) pass(0)
    local function press() drinkS.keyButton.scripts.OnClick(drinkS.keyButton) end
    if not CanteenFrame.shown then CanteenFrame:Show() end
    press() check(loads == 0 and CanteenFrame.shown, "not on a bar: nothing to set")
    bars = { [31] = "MP (Canteen)" } fire("ACTIONBAR_SLOT_CHANGED", 31) pass(0)
    combat = true press() check(loads == 0 and CanteenFrame.shown, "not in combat") combat = false
    press() check(loads == 1 and QuickKeybindFrame.shown and not CanteenFrame.shown and lit() == 1, "opens the game's mode and lights the button")
    local function back() return CanteenFrame.shown and not SettingsPanel.shown and not GameMenuFrame.shown end
    QuickKeybindFrame:Hide() check(back(), "Options is closed before a frame is drawn") pass(1) check(back(), "back in Canteen, without Options or the Game Menu") pass(4)
    optionsWait = 0.1 press() check(loads == 1 and QuickKeybindFrame.shown, "a second time") QuickKeybindFrame:Hide() pass(1) check(back(), "also when Options is slow to open") pass(4)
    optionsWait = 0 press() combat = true QuickKeybindFrame:Hide() pass(1) check(CanteenFrame.shown and SettingsPanel.shown, "leaves Options alone in combat") combat = false SettingsPanel:Hide() pass(4)
    CanteenFrame:Hide() QuickKeybindFrame:Show() QuickKeybindFrame:Hide() pass(1) check(SettingsPanel.shown and not CanteenFrame.shown, "opened without Canteen: untouched")
    SettingsPanel:Hide() CanteenFrame:Show() bars = before fire("ACTIONBAR_SLOT_CHANGED", 30) pass(1)
end
do -- the page under Options > AddOns
    local open for _, w in ipairs(widgets) do if w.madeIn == optionsPage and w.kind == "Button" then open = w end end
    check(optionsPage and not optionsPage.shown and open and open.text == "Open Canteen", "there's a page with a button")
    CanteenFrame:Hide() SettingsPanel:Show() open.scripts.OnClick(open) check(CanteenFrame.shown and not SettingsPanel.shown and not GameMenuFrame.shown, "opens the window in place of Options")
    SettingsPanel:Show() open.scripts.OnClick(open) check(CanteenFrame.shown and not SettingsPanel.shown, "and doesn't close one that's open")
    CanteenFrame:Hide() SettingsPanel:Show() combat = true open.scripts.OnClick(open) check(CanteenFrame.shown and SettingsPanel.shown, "leaves Options alone in combat") combat = false SettingsPanel:Hide() pass(1)
end
-- The test button.
local test = row("lowBanner").button
have(1, 20) if b.shown then b.scripts.OnClick(b) end test.scripts.OnClick(test) is(shown(), "Water: 1", "the test shows what you're really low on") test.scripts.OnClick(test) check(not shown(), "pressed again: closed")
have(20, 20) if b.shown then b.scripts.OnClick(b) end test.scripts.OnClick(test) is(shown(), "Food: 3 Water: 2", "or a sample if you're not low") check(b.title.text == "Low on supplies", "titled like the real one") pass(60) check(shown(), "the test stays")
b.scripts.OnDragStart(b) b.scripts.OnDragStop(b) pass(60) check(shown(), "and stays after a move")
test.scripts.OnClick(test) check(not shown(), "pressing again hides it")
test.scripts.OnClick(test) b.scripts.OnClick(b) check(not shown(), "clicking it hides it")
test.scripts.OnClick(test) check(shown(), "and it comes back") CanteenFrame:Hide() check(not shown(), "closing the window hides it") CanteenFrame:Show() pass(1)
test.scripts.OnClick(test) have(20, 20) have(1, 20) check(shown() == "Water: 1" and b.title.text == "Low on supplies", "a real one replaces the test") pass(12) check(not shown(), "and still times out")
test.scripts.OnClick(test) check(shown(), "a test is up") when(false) check(shown(), "the test works with the banner off") test.scripts.OnClick(test)
local food = row("lowFood") check(not food.check.enabled and not food.box.enabled and food.frame.alpha == 0.5 and all[6].heads[1].icon.alpha == 0.5, "the numbers are gray with it off") have(20, 20) have(1, 20) check(not shown(), "never")
when(true) check(food.check.enabled and food.box.enabled and food.frame.alpha == 1, "and not with it on") pass(12) click("drinkFight", "mana") click("eatFight", "healing")
bag = { { 1708, 20 }, { 8077, 1 }, { 4594, 6 }, { 3827, 3 } } fire("BAG_UPDATE_DELAYED") pass(1)

do -- the lists open right next to what you point at, like the game's own tooltips
    local icon for _, w in ipairs(widgets) do if w.kind == "Button" and w.scripts.OnEnter and w.made == drinkS.icon then icon = w end end
    local was, owner, anchor = GameTooltip.SetOwner, nil, nil
    GameTooltip.SetOwner = function(_, o, a) owner, anchor = o, a end
    for _, o in ipairs({ icon, drinkS.rows[1].hover }) do
        o.scripts.OnEnter(o) check(owner == o and anchor == "ANCHOR_RIGHT", "next to what you point at")
    end
    GameTooltip.SetOwner = was
end

-- Tooltips on the action bar.
local lines = {}
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = plain((t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l:gsub("|T.-|t ", "") .. " = " .. uncolored(r) end
bars = { [30] = "MP (Canteen)", [31] = "Something else" }
barTip(GameTooltip, 30) check(table.concat(lines, "/") == " /Out of combat: Water/1.  Conjured Mineral Water (1) = 835 mana/2.  Sweet Nectar (20) = 1,344 mana/In combat: Mana potion/1.  Mana Potion (3) = 520 mana", table.concat(lines, "/"))
lines = {} combat = true barTip(GameTooltip, 30) combat = false check(#lines > 3 and not table.concat(lines, "/"):find("%(%d"), "no counts in combat: " .. table.concat(lines, "/"))
lines = {} barTip(GameTooltip, 31) barTip(GameTooltip, 32) check(#lines == 0, "other buttons are left alone")

-- Turning items off.
ITEMS[4601] = { "Soft Banana Bread", 0, 5, "Use: Restores 1,392 health over 30 sec.  " .. MEAL .. "eating." }
do
    local page = CanteenFrame.pages[3]
    if not CanteenFrame.shown then SlashCmdList.CANTEEN("") pass(1) end
    CanteenDB.buffFood, CanteenDB.eatFight, CanteenDB.healWith, CanteenDB.drinkFight, CanteenDB.bandageOn, instance = "never", "healing", "stone-potion", "mana", "me", 0
    bags(4594, 4601, 1708, 5512, 1710, 929, 3827, 8544) CanteenFrame.Tabs[3].scripts.OnClick() check(tabNow == 3 and page.shown and not CanteenFrame.pages[1].shown, "its own tab")
    local function icons() local out = {} for _, b in ipairs(page.rows) do if b.shown then out[#out + 1] = b.entry.id .. (b.cross.shown and "x" or "") end end return table.concat(out, " ") end
    local function hit(id) for _, b in ipairs(page.rows) do if b.shown and b.entry.id == id then b.scripts.OnClick(b) pass(1) return end end error("no icon for " .. id) end
    local start = icons() check(not start:find("x") and select(2, start:gsub("%d+", "")) == 8, "everything you carry, all on: " .. start) check(start:find("5512") > start:find("4594") and start:find("1708") > start:find("1710") and start:find("8544") > start:find("3827"), "health, mana, then bandages: " .. start)
    local first = eatS.rows[1].what.text local best = first:find("Rockscale") and 4594 or 4601 local other = best == 4594 and 4601 or 4594
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:" .. best, "to start with")
    local function shows(id) for _, b in ipairs(page.rows) do if b.shown and b.entry.id == id then local buff = b.buff.shown and b.buff.text ~= "" and ("  " .. uncolored(b.buff.text)) or "" return b.number.text .. " " .. b.name.text .. " = " .. uncolored(b.why.text) .. buff end end end
    local function same(section, i, why) local list, old = {}, GameTooltip.AddDoubleLine GameTooltip.AddDoubleLine = function(_, l, r) list[#list + 1] = l:gsub("|T.-|t ", "") .. " = " .. uncolored(r) end section.rows[i].hover.scripts.OnEnter(section.rows[i].hover) GameTooltip.AddDoubleLine = old check(#list > 0, why .. ": has rows") for _, part in ipairs(list) do local id for _, b in ipairs(page.rows) do if b.shown and b.number.text ~= "" and part:find(".  " .. b.name.text, 1, true) then id = b.entry.id end end check(id and shows(id) == part:gsub("%.  ", ". "), why .. ": " .. part .. " / " .. tostring(id and shows(id))) end end
    same(eatS, 1, "the same rows as the food list") same(eatS, 3, "and the potion list") same(drinkS, 1, "and the water list")
    hit(best) check(shows(best):sub(1, 1) == " " and shows(other):sub(1, 2) == "1.", "the rest are renumbered: " .. shows(best) .. ", " .. shows(other)) same(eatS, 1, "still the same as the list") hit(best)
    hit(best) check(icons() == start:gsub(best, best .. "x"), "gray, and it stays put: " .. icons()) want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:" .. other, "food: on to the next")
    hit(5512) want("Health", TIP .. "/use [combat] item:1710\n/use [nocombat] item:" .. other, "a healthstone") check(eatS.rows[3].what.text:find("turned off", 1, true) or eatS.rows[2].what.text:find("turned off", 1, true), "says why")
    hit(1710) want("Health", TIP .. "/use [combat] item:929\n/use [nocombat] item:" .. other, "a potion") hit(8544) want("Bandage", "#showtooltip", "a bandage")
    CanteenDB.buffFood = "always" bags(best, other, 1708) want("Health", TIP .. "/use [nocombat] item:" .. other, "whatever the buff food setting is") CanteenDB.buffFood = "never"
    -- Gone and back again: remembered in db.skipped, hidden from Don't Use while not in your bags.
    bags(other, 1708) check(not icons():find(best .. "x") and not icons():find("8544x") and icons() == other .. " 1708", "hidden while not in your bags: " .. icons())
    check(CanteenDB.skipped[best] ~= nil and CanteenDB.skipped[8544] ~= nil, "still remembered while gone")
    bags(best, other, 1708) check(icons():find(best .. "x"), "reappears crossed out when you get more: " .. icons()) want("Health", TIP .. "/use [nocombat] item:" .. other, "and still not eaten")
    fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") pass(3) want("Health", TIP .. "/use [nocombat] item:" .. other, "still off after a reload") check(CanteenDB.skipped[best] and CanteenDB.skipped[best].group == 1, "saved")
    hit(other) check(eatS.rows[1].what.text:find("turned off", 1, true) or eatS.rows[1].what.text:find("Food", 1, true), "all your food is off: " .. eatS.rows[1].what.text) want("Health", TIP:gsub("\n$", ""), "so the button does nothing")
    sounds = 0 hit(other) check(sounds == 1, "a sound for turning an item on: " .. sounds)
    bags(best, other, 1708, 5512, 1710, 8544)
    for id in pairs({ [best] = 1, [5512] = 1, [1710] = 1, [8544] = 1 }) do check(CanteenDB.skipped[id] ~= nil, "off until clicked: " .. id) hit(id) end
    bags(best, other, 1708)
    check(next(CanteenDB.skipped) == nil and not icons():find("x"), "all back on: " .. icons()) want("Health", TIP .. "/use [nocombat] item:" .. best, "back to the best") check(icons() == "4594 4601 1708" or icons() == "4601 4594 1708", "and only what you carry: " .. icons())
    combat = true hit(best) check(icons():find(best .. "x"), "goes gray right away in combat") want("Health", TIP .. "/use [nocombat] item:" .. best, "but the button waits") combat = false fire("PLAYER_REGEN_ENABLED") pass(1) want("Health", TIP .. "/use [nocombat] item:" .. other, "until it ends") hit(best)
    local many = {} for id = 9201, 9212 do ITEMS[id] = { "Bread " .. id, 0, 5, "Use: Restores " .. id .. " health over 27 sec.  " .. MEAL .. "eating." } many[#many + 1] = id end local resized = false CanteenFrame.SetHeight = function() resized = true end bags(unpack(many)) local b = page.rows
    check(b[1].at[2] == b[12].at[2] and b[12].at[3] == b[1].at[3] - 11 * 20 and b[12].number.text == "12.", "one under the other")
    for id = 9213, 9220 do ITEMS[id] = ITEMS[9201] many[#many + 1] = id end bags(unpack(many)) CanteenFrame.Tabs[1].scripts.OnClick() CanteenFrame.Tabs[3].scripts.OnClick() check(b[16] and b[16].shown and not resized, "a long list scrolls, and the window stays the same size")
    bags(4594, 3729) check(icons() == "4594" and page.buffNote.text:find("disabled", 1, true), "buff food that's off isn't listed, and a note says so: " .. icons())
    do -- why a row is gray
        local old, line, said = GameTooltip.AddLine, nil, nil GameTooltip.AddLine = function(_, x) line = (line and line .. " / " or "") .. x end
        local function tip(id) line = nil for _, b in ipairs(page.rows) do if b.shown and b.entry.id == id then b.scripts.OnEnter(b) end end return line end
        local function note() return page.buffNote.text end check(page.note.text == "This is what's currently in your bags. Click anything you don't want to use.", "says what to do")
        check(note() == "Buff food is disabled and won't appear here.", "says so: " .. note())
        local function firstRow() for _, b in ipairs(page.rows) do if b.shown then return b.at[3] end end end check(firstRow() == -20, "the lists stay put: " .. tostring(firstRow()))
        CanteenDB.skipped[3729] = { group = 1 } bags(4594, 3729) check(icons() == "4594", "even if you turned it off too: " .. icons())
        CanteenDB.buffFood = "always" bags(4594, 3729) check(icons():find("3729x") and note() == "", "which still counts when the setting allows it: " .. icons()) hit(3729)
        ITEMS[9302] = { "Clams", 0, 5, "Use: Restores 500 health over 27 sec.  " .. MEAL .. "eating.  If you spend at least 10 seconds eating you will become well fed and gain 5 Stamina for 15 min." }
        for _, how in ipairs({ "always", "unfed" }) do CanteenDB.buffFood = how bags(4594, 9302) check(shows(9302):find("= 500 health  +5 Stamina", 1, true) and shows(4594):find("874 health", 1, true), "buffs are listed on " .. how .. ": " .. shows(9302))
            for _, b in ipairs(page.rows) do
                if b.shown and b.entry.id == 9302 then
                    check(b.why.text == "500 health" and b.buff.text == "|cffffd100+5 Stamina|r" and b.buffIcon.shown and b.buffIcon.texture == "icon1243" and not b.buffIcon.gray, "aligned gold buff column with Stamina icon on " .. how .. ": " .. b.why.text .. " / " .. b.buff.text)
                elseif b.shown and b.entry.id == 4594 then
                    check(not b.buff.shown and not b.buffIcon.shown, "plain food hides buff column and icon")
                end
            end
        end
        ITEMS[9304] = { "Sagefish", 0, 5, "Use: Restores 840 health and 1260 mana over 30 sec.  " .. MEAL .. "eating.  If you spend at least 10 seconds eating you will become well fed and gain 5 Stamina for 15 min." }
        bags(9304) do local seen = {} for _, b in ipairs(page.rows) do if b.shown then seen[#seen + 1] = uncolored(b.why.text) .. (b.buff.shown and "  " .. uncolored(b.buff.text) or "") end end seen = table.concat(seen, " / ") check(seen:find("840 health, 1,260 mana  +5 Stamina", 1, true), "health, mana and the buff: " .. seen) end
        ITEMS[9303] = { "Odd Stew", 0, 5, "Use: Restores 500 health over 27 sec.  " .. MEAL .. "eating.  Also restores 6 health every 5 seconds for 10 min." }
        CanteenDB.buffFood = "unfed" bags(4594, 3729, 9303) check(icons():find("3729") and not icons():find("9303") and note() == "Other buff food is disabled and won't appear here.", "only the kind this setting never eats: " .. icons())
        CanteenDB.buffFood = "never"
        ITEMS[9301] = { "Catfish", 0, 5, "Use: Restores 500 health over 27 sec.  " .. MEAL .. "eating.  If you spend at least 10 seconds eating you will become well fed and gain 8 Fishing Skill for 15 min." }
        CanteenDB.buffNever, CanteenDB.buffRole = nil, nil CanteenDB.buffFood, CanteenDB.buffOrder = "unfed", nil fire("PLAYER_LOGIN") pass(3) bags(4594, 9301, 9302)
        check(shows(9301) == " Catfish (5) = 500 health  Fishing off" and icons():find("9301x") and shows(9302):find("^1%. Clams"), "says it's Fishing: " .. shows(9301) .. ", " .. shows(9302))
        for _, b in ipairs(page.rows) do if b.shown and b.entry.id == 9301 then check(b.buffIcon.shown and b.buffIcon.texture == "icon7620" and b.buffIcon.gray, "disabled Fishing row shows desaturated Fishing icon") end end
        check(tip(9301) == "Skipped, because Fishing is under Don't Eat in your buff order. / Click to open your buff order.", "and the tooltip says where: " .. tostring(line))
        if CanteenBuffOrder.shown then CanteenBuffOrder:Hide() end hit(9301)
        local fishRow = CanteenBuffOrder.rows[12]
        check(CanteenBuffOrder.shown and CanteenDB.skipped[9301] == nil and page.shown, "clicking opens the buff order")
        check(fishRow.hint and fishRow.hint.shown and fishRow.hint.lit_now and CanteenBuffOrder.rows[1].hint == nil, "and pulses only the disabled Fishing row lazily")
        hit(9301) check(not CanteenBuffOrder.shown and not fishRow.hint.shown and not fishRow.hint.lit_now, "closing stops the pulse")
        hit(9301) check(fishRow.hint.shown and fishRow.hint.lit_now, "reopening pulses again")
        pass(3.5) check(not fishRow.hint.shown and not fishRow.hint.lit_now, "and stops on its own after 3 seconds")
        hit(9301) hit(9301)
        local oldCursor = GetCursorPosition
        GetCursorPosition = function() return 50, CanteenBuffOrder.list:GetTop() - 11.5 * 22 end
        fishRow.scripts.OnDragStart(fishRow) check(not fishRow.hint.shown and not fishRow.hint.lit_now, "picking up the row stops the pulse") fishRow.scripts.OnDragStop(fishRow)
        GetCursorPosition = oldCursor
        CanteenBuffOrder:Hide()
        local function aura(on) wellFed = on fire("UNIT_AURA", "player") pass(1) end aura(true) check(shows(9302):find("500 health  already Well Fed$") and tip(9302) == "Not used right now, because you're Well Fed. / Click to stop using this." and shows(9301):find("Fishing off"), "once Well Fed: " .. shows(9302) .. ", " .. tostring(line)) aura(false)
        hit(9302) check(shows(9302):find("+5 Stamina", 1, true) and tip(9302) == "Turned off. Click to use it again.", "one you clicked: " .. tostring(line)) hit(9302)
        GameTooltip.AddLine = old CanteenDB.buffFood = "never" pass(1)
    end
    bags() check(icons() == "", "empty bags")
    CanteenFrame.Tabs[1].scripts.OnClick() bags(4594, 1708) local name = eatS.rows[1].hover
    name.scripts.OnMouseUp(name, "RightButton") check(tabNow == 1, "not with a right-click") name.scripts.OnMouseUp(name, "LeftButton") check(tabNow == 3 and page.shown and icons() == "4594 1708", "clicking a name opens the tab: " .. icons())
    CanteenFrame.Tabs[1].scripts.OnClick()
end

-- A class without mana, and full macro lists.
maxMana = 0 bags(1708, 3827) want("Mana", "#showtooltip", "no mana bar")
said = {} macros = {} for i = 1, 120 do macros[i] = { name = "x" .. i, body = "" } end
fire("BAG_UPDATE_DELAYED") pass(1)
check(#macros == 120 and #said == 1, "full macro list says so once, said " .. #said)
check(#wrapS.settings == 1, "non-Troll has no Rapid Regeneration setting")

-- Troll racial: Rapid Regeneration before bandages, with its own Troll-only checkbox.
do
    CLASS, RACE, maxMana = "MAGE", "Troll", 1500
    CanteenDB, CanteenFrame, CanteenBuffOrder, CanteenReminder = nil, nil, nil, nil
    macros, bars, timers, watcher, spellCDs = {}, {}, {}, nil, {}
    knownSpells = { [1260270] = true }
    assert(loadfile(FILE))("Canteen", {})
    fire("PLAYER_LOGIN") pass(3)
    bags(4594, 1708, 5512, 1710, 5513, 3827, 8544)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/castsequence [@player] reset=180 Rapid Regeneration, item:8544", "Troll: Rapid Regeneration then bandage")
    local tWrap = CanteenFrame.sections[4]
    check(#tWrap.settings == 2 and tWrap.settings[2].data.check == "rapidRegen" and tWrap.settings[2].data.text == "Racial:" and tWrap.settings[2].data.label == "Use Rapid Regeneration first" and tWrap.settings[2].check.checked == true, "Troll has Rapid Regeneration checkbox on by default")
    local last = tWrap.settings[2].frame.at[3]
    check(last - 26 >= -540 + 35, "Troll Mage fits in window above bottom row: " .. last)
    status(tWrap, "Any time: Racial: Rapid Regeneration / Next press: Best bandage: Mageweave Bandage (5)", "Troll bandage status")
    check(not tWrap.rows[1].hover.shown and tWrap.rows[2].hover.shown, "only the bandage row has an order tooltip")

    -- Action bar tooltip for Troll Bandage shows the racial without a count, plus the bandage list.
    lines = {} bars[30] = "Band (Canteen)" barTip(GameTooltip, 30)
    check(table.concat(lines, "/") == " /Any time: Racial: Rapid Regeneration/Next press: Bandage/1.  Mageweave Bandage (5) = 800 health", "Troll bar tip: " .. table.concat(lines, "/"))

    -- Bandage (i) tooltip mentions Rapid Regeneration when enabled.
    lines = {} tWrap.info.scripts.OnEnter(tWrap.info) tWrap.info.scripts.OnLeave(tWrap.info)
    check(table.concat(lines, " "):find("Rapid Regeneration goes first", 1, true), "Troll (i) tip: " .. table.concat(lines, " "))

    -- Friend under mouse: still bandages the mouseover friend, then Rapid Regeneration / bandage on self.
    tWrap.settings[1].dropdown.radios["Friend under mouse"]() pass(1)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@mouseover,help,nodead] item:8544\n/castsequence [@player] reset=180 Rapid Regeneration, item:8544", "Troll friend under mouse")
    tWrap.settings[1].dropdown.radios["Me"]() pass(1)

    -- Works even with no bandages in bags, and keeps showing Rapid Regeneration while on cooldown instead of a ?.
    bags(4594)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/cast Rapid Regeneration", "Troll Rapid Regeneration with no bandages")
    status(tWrap, "Any time: Racial: Rapid Regeneration / Next press: Bandage: none you can use", "Troll status without bandages")
    spellCDs[1260270] = { now, 180 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/cast Rapid Regeneration", "keeps Rapid Regeneration on bar while on CD with no bandages")
    spellCDs[1260270] = nil pass(185) pass(1)
    bags(4594, 8544)

    -- Global cooldown does not swap away from Rapid Regeneration.
    spellCDs[1260270] = { now, 1.5 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/castsequence [@player] reset=180 Rapid Regeneration, item:8544", "GCD ignored for Rapid Regeneration")

    -- Real 3-minute cooldown swaps to bandage, then flips back when ready.
    spellCDs[1260270] = { now, 180 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:8544", "on cooldown: falls back to bandage")
    status(tWrap, "Any time: Best bandage: Mageweave Bandage (5)", "status on cooldown")
    pass(185) pass(1)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/castsequence [@player] reset=180 Rapid Regeneration, item:8544", "cooldown over: Rapid Regeneration is back")
    spellCDs[1260270] = nil

    -- Unchecking Use Rapid Regeneration switches to plain bandage and plays a sound.
    sounds = 0 local rc = tWrap.settings[2].check
    rc.scripts.OnClick(rc) pass(1)
    check(CanteenDB.rapidRegen == false and rc.checked == false and sounds == 1, "unchecked Rapid Regeneration")
    want("Bandage", TIP .. "/stopmacro [channeling]\n/use [@player] item:8544", "Rapid Regeneration turned off")
    lines = {} tWrap.info.scripts.OnEnter(tWrap.info) tWrap.info.scripts.OnLeave(tWrap.info)
    check(table.concat(lines, " "):find("Bandages: the strongest goes first.", 1, true), "plain (i) tip when unchecked: " .. table.concat(lines, " "))
    rc.scripts.OnClick(rc) pass(1)
    want("Bandage", TIP .. "/stopmacro [channeling]\n/castsequence [@player] reset=180 Rapid Regeneration, item:8544", "Rapid Regeneration turned back on")
    check(#CanteenFrame.sections[1].settings == 1, "Mage has no Eat and Stealth/Prowl setting")
end

local function loadHideProfile(class, race, spells, saved)
    CLASS, RACE, maxMana = class, race, (class == "ROGUE" or class == "WARRIOR") and 0 or 1500
    CanteenDB, CanteenFrame, CanteenBuffOrder, CanteenReminder = saved, nil, nil, nil
    macros, bars, timers, watcher, spellCDs = {}, {}, {}, nil, {}
    knownSpells, forms = spells or {}, { 5487, 1066, 768 }
    errors, stealthed, formNow, combat = {}, false, 0, false
    assert(loadfile(FILE))("Canteen", {})
    fire("PLAYER_LOGIN") pass(3)
    if not CanteenFrame then SlashCmdList.CANTEEN("") pass(1) end
    return CanteenFrame.sections
end

local function eatHideBags()
    bags(4594, 1708, 5512, 1710, 3827, 8544)
end

local function hideDropdown(settings, names, selected, index, label)
    index = index or 3
    label = label or (index == 2 and "Stealth:" or "Eat and stealth:")
    local setting = settings[index]
    check(#settings == index and setting.data.text == label and #setting.data.choices == #names, "single " .. label .. " dropdown at row " .. index)
    for i, name in ipairs(names) do
        check(setting.data.choices[i][1] == name and setting.dropdown.radios[name], "Stealth choice " .. name)
    end
    check(setting.dropdown.text == selected, "Stealth dropdown selects " .. selected)
    return setting.dropdown
end

local function pickHide(dropdown, name)
    dropdown.radios[name]() pass(1)
end

-- Night Elf Druid: one Stealth choice under Eating and drinking controls both Health and Mana.
do
    local sections = loadHideProfile("DRUID", "NightElf", { [20580] = true, [5215] = true })
    local dEat, dDrink, dShared, dWrap = sections[1], sections[2], sections[3], sections[4]
    check(#dEat.settings == 1 and #dDrink.settings == 1, "Druid Health and Mana omit separate Stealth dropdowns")
    local dc = hideDropdown(dShared.settings, { "Off", "Shadowmeld, then Prowl", "Prowl, then Shadowmeld" }, "Off", 2, "Stealth:")
    check(CanteenDB.stealthPriority == "shadowmeld" and CanteenDB.stealthEat == false
        and CanteenDB.stealthDrink == nil and CanteenDB.stealthDrinkPriority == nil, "Druid overlap defaults to single Off choice")
    check(dShared.settings[2].data.tip == "Off: eat or drink normally.\n\nShadowmeld or Prowl: choose which Canteen tries after eating or drinking. The other is the fallback when available.\n\nPressing again while stealthed does nothing.", "clear Druid Stealth tooltip")
    check(not dShared.settings[2].data.choices[2][3]:find("default", 1, true), "Druid Shadowmeld tooltip does not claim to be the default")
    check(dShared.settings[2].data.choices[3][3]:find("Other forms use Shadowmeld.", 1, true), "Druid Prowl tooltip explains Shadowmeld outside Cat Form")
    -- The event is registered by the combined overlap handler; the mock's event table proves it is race/class-gated.
    check(watcher.registered and watcher.registered.SPELL_UPDATE_COOLDOWN and watcher.registered.SPELLS_CHANGED
        and watcher.registered.UPDATE_SHAPESHIFT_FORMS, "Druid overlap registers stealth events")
    eatHideBags()
    check(dWrap.settings[1].frame.at[3] - 26 >= -520 + 35, "Night Elf Druid fits in 520px window: " .. dWrap.settings[1].frame.at[3])
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "Druid Shadowmeld off: plain food macro")
    want("Mana", TIP .. "/use [combat] item:3827\n/use [nocombat] item:1708", "Druid Shadowmeld off: plain water macro")

    sounds = 0 pickHide(dc, "Shadowmeld, then Prowl")
    check(CanteenDB.stealthEat == true and dc.text == "Shadowmeld, then Prowl" and sounds == 1, "Night Elf Druid picked Shadowmeld")
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Druid Shadowmeld first on Health")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat] !Shadowmeld", "Druid Shadowmeld first on Mana")
    lines = {} dEat.info.scripts.OnEnter(dEat.info) dEat.info.scripts.OnLeave(dEat.info)
    check(table.concat(lines, " "):find("In Cat Form, eating tries Shadowmeld first.", 1, true), "Druid Shadowmeld Health (i) tip")
    lines = {} dDrink.info.scripts.OnEnter(dDrink.info) dDrink.info.scripts.OnLeave(dDrink.info)
    check(table.concat(lines, " "):find("In Cat Form, drinking tries Shadowmeld first.", 1, true), "Druid Shadowmeld Mana (i) tip")
    check(#body("Health") <= 255 and #body("Mana") <= 255, "Druid overlap macros stay under 255 characters")

    pickHide(dc, "Prowl, then Shadowmeld")
    check(CanteenDB.stealthPriority == "class" and dc.text == "Prowl, then Shadowmeld", "Druid picked Prowl first")
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:3] !Prowl\n/cast [nocombat,noform:3] !Shadowmeld", "Druid Prowl first on Health, Shadowmeld outside Cat Form")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:3] !Prowl\n/cast [nocombat,noform:3] !Shadowmeld", "Druid Prowl first on Mana, Shadowmeld outside Cat Form")

    -- Cooldown expiry automatically restores Shadowmeld on both Health and Mana without another SPELL_UPDATE_COOLDOWN event.
    spellCDs[20580] = { now, 10 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:3] !Prowl", "Druid Prowl-first drops noform Shadowmeld on cooldown")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:3] !Prowl", "Druid Mana also drops noform Shadowmeld on cooldown")
    pass(11) pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:3] !Prowl\n/cast [nocombat,noform:3] !Shadowmeld", "Druid Prowl-first restores noform Shadowmeld when cooldown expires")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:3] !Prowl\n/cast [nocombat,noform:3] !Shadowmeld", "Druid Mana restores noform Shadowmeld when cooldown expires")
    spellCDs[20580] = nil

    pickHide(dc, "Shadowmeld, then Prowl")
    spellCDs[20580] = { now, 10 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:3] !Prowl", "Druid falls back to Prowl while Shadowmeld is on cooldown")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:3] !Prowl", "Druid Mana falls back to Prowl while Shadowmeld is on cooldown")
    pass(11) pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Druid switches back to Shadowmeld when cooldown expires without event")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat] !Shadowmeld", "Druid Mana switches back to Shadowmeld when cooldown expires")
    spellCDs[20580] = { now, 1.5 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Druid ignores global cooldown for priority")
    spellCDs[20580] = nil

    spellCDs[5215] = { now, 10 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Shadowmeld stays first while Prowl is on cooldown")
    spellCDs[5215] = nil pass(12)

    -- Water-only bags (no food) still refresh Mana on cooldown changes.
    bags(1708, 3827)
    spellCDs[20580] = { now, 10 } fire("SPELL_UPDATE_COOLDOWN") pass(1)
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:3] !Prowl", "water-only bags still fall back to Prowl on Mana")
    spellCDs[20580] = nil pass(12) pass(1)
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat] !Shadowmeld", "water-only bags still restore Shadowmeld on Mana")
    eatHideBags()

    -- Cat Form slot changes still rebuild Prowl conditions on both Health and Mana.
    pickHide(dc, "Prowl, then Shadowmeld")
    forms = { 5487, 768 } fire("UPDATE_SHAPESHIFT_FORMS") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:2] !Prowl\n/cast [nocombat,noform:2] !Shadowmeld", "Druid overlap Cat Form slot 2 on Health")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:2] !Prowl\n/cast [nocombat,noform:2] !Shadowmeld", "Druid overlap Cat Form slot 2 on Mana")
    forms = { 5487 } fire("UPDATE_SHAPESHIFT_FORMS") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Druid without Cat Form uses Shadowmeld")
    forms = { 5487, 1066, 768 } fire("UPDATE_SHAPESHIFT_FORMS") pass(1)

    knownSpells = { [5215] = true } fire("SPELLS_CHANGED") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:3] !Prowl", "Druid without Shadowmeld falls back to Prowl")
    knownSpells = { [20580] = true } fire("SPELLS_CHANGED") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Druid without Prowl uses Shadowmeld")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat] !Shadowmeld", "Druid Mana drops unavailable Prowl")
    knownSpells = {} fire("SPELLS_CHANGED") pass(1)
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "Druid with neither stealth spell eats normally")
    knownSpells = { [20580] = true, [5215] = true } fire("SPELLS_CHANGED") pass(1)
    bags(1710)
    want("Health", TIP .. "/use [combat] item:1710", "Druid without food omits stealth")
    -- Missing food and water should not queue refreshes on every SPELL_UPDATE_COOLDOWN.
    timers = {} fire("SPELL_UPDATE_COOLDOWN")
    check(#timers == 0, "no cooldown refresh queued when food and water are missing")
    eatHideBags()

    errors, stealthed, formNow, combat = {}, true, 3, false
    SlashCmdList.CANTEEN("stealth")
    check(#errors == 1 and errors[1].text == "Canteen: ignored so Prowl or Shadowmeld won't break.", "Druid red alert in Cat Form")
    errors, stealthed, formNow = {}, true, 1 SlashCmdList.CANTEEN("stealth")
    check(#errors == 1 and errors[1].text == "Canteen: ignored so Shadowmeld won't break.", "Druid red alert outside Cat Form")
    errors, stealthed = {}, false SlashCmdList.CANTEEN("stealth")
    check(#errors == 0, "Druid silent when not stealthed")
    errors, stealthed, combat = {}, true, true SlashCmdList.CANTEEN("stealth")
    check(#errors == 0, "Druid silent in combat")
    combat, stealthed = false, false

    pickHide(dc, "Off")
    check(CanteenDB.stealthEat == false and dc.text == "Off", "Druid turned stealth off")
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "Druid Health turned back off")
    want("Mana", TIP .. "/use [combat] item:3827\n/use [nocombat] item:1708", "Druid Mana turned back off together")
end

-- Night Elf Rogue: Shadowmeld first, Stealth fallback, inverse choice, and no Mana section or macro.
do
    local sections = loadHideProfile("ROGUE", "NightElf", { [20580] = true, [1784] = true })
    local rEat, rWrap = sections[1], sections[2]
    check(#sections == 5 and rEat.macro == "health" and rWrap.macro == "bandage", "Night Elf Rogue omits Mana section")
    local rc = hideDropdown(rEat.settings, { "Off", "Shadowmeld, then Stealth", "Stealth, then Shadowmeld" }, "Off", 3, "Eat and stealth:")
    check(CanteenDB.stealthDrink == nil and CanteenDB.stealthDrinkPriority == nil, "Night Elf Rogue keeps no drink stealth state")
    check(rEat.settings[3].data.tip:find("Off: eat normally.", 1, true), "Rogue Stealth tooltip mentions only eating")
    check(watcher.registered.SPELL_UPDATE_COOLDOWN, "Rogue overlap cooldown event")
    eatHideBags()
    check(rWrap.settings[1].frame.at[3] - 26 >= -362 + 35, "Night Elf Rogue fits in 362px window: " .. rWrap.settings[1].frame.at[3])
    check(#macros == 2 and body("Mana") == nil, "Night Elf Rogue creates only Health and Bandage macros")
    pickHide(rc, "Shadowmeld, then Stealth")
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Rogue Shadowmeld first")
    pickHide(rc, "Stealth, then Shadowmeld")
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Stealth", "Rogue picked Stealth first")
    pickHide(rc, "Shadowmeld, then Stealth")
    -- Both on cooldown: keeps preferred Shadowmeld, then swaps to Stealth once its shorter cooldown finishes, then back to Shadowmeld.
    spellCDs[1784] = { now, 4 } fire("SPELL_UPDATE_COOLDOWN") pass(0.5)
    spellCDs[20580] = { now, 10 } fire("SPELL_UPDATE_COOLDOWN") pass(0.5)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Rogue keeps preferred action when both are on cooldown")
    pass(4) pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Stealth", "Rogue swaps to Stealth once Stealth cooldown finishes")
    pass(6) pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Rogue swaps back to Shadowmeld once Shadowmeld cooldown finishes")
    spellCDs = {}

    errors, stealthed, combat = {}, true, false SlashCmdList.CANTEEN("stealth")
    check(#errors == 1 and errors[1].text == "Canteen: ignored so Stealth or Shadowmeld won't break.", "Rogue overlap red alert")
    knownSpells = { [1784] = true } fire("SPELLS_CHANGED") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Stealth", "Rogue without Shadowmeld")
    knownSpells = {} fire("SPELLS_CHANGED") pass(1)
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "Rogue without either hide spell")
end

-- Night Elf without class stealth: Mage gets shared Shadowmeld under Eating and drinking, Warrior gets Eat and stealth under Health; cold-login spell data recovers.
do
    local sections = loadHideProfile("MAGE", "NightElf", { [20580] = true })
    local shared = sections[3]
    local hide = hideDropdown(shared.settings, { "Off", "Shadowmeld" }, "Off", 2, "Stealth:")
    check(#sections[1].settings == 1 and #sections[2].settings == 1 and CanteenDB.stealthPriority == nil and CanteenDB.stealthDrink == nil, "Night Elf Mage has one Stealth choice and no overlap state")
    check(not shared.settings[2].data.choices[2][3]:find("default", 1, true), "Night Elf Mage Shadowmeld tooltip does not claim to be the default")
    check(watcher.registered.SPELLS_CHANGED and not watcher.registered.SPELL_UPDATE_COOLDOWN and not watcher.registered.UPDATE_SHAPESHIFT_FORMS, "Shadowmeld-only events")
    eatHideBags()

    -- Cold-login spell data missing on first lookup does not permanently disable Shadowmeld.
    local realInfo = C_Spell.GetSpellInfo
    C_Spell.GetSpellInfo = function(id) if id == "Shadowmeld" then return nil end return realInfo(id) end
    pickHide(hide, "Shadowmeld")
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "unloaded Shadowmeld spell data omits stealth temporarily")
    C_Spell.GetSpellInfo = realInfo
    fire("BAG_UPDATE_DELAYED") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Shadowmeld", "Night Elf Mage recovers Shadowmeld on Health once spell info loads")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat] !Shadowmeld", "Night Elf Mage recovers Shadowmeld on Mana once spell info loads")
    errors, stealthed = {}, true SlashCmdList.CANTEEN("stealth")
    check(#errors == 1 and errors[1].text == "Canteen: ignored so Shadowmeld won't break.", "Shadowmeld-only red alert")

    local wSections = loadHideProfile("WARRIOR", "NightElf", { [20580] = true })
    hideDropdown(wSections[1].settings, { "Off", "Shadowmeld" }, "Off", 3, "Eat and stealth:")
    check(#wSections == 5 and wSections[2].macro == "bandage" and CanteenDB.stealthPriority == nil and CanteenDB.stealthDrink == nil, "Night Elf Warrior omits Mana section")
    eatHideBags()
    check(wSections[2].settings[1].frame.at[3] - 26 >= -362 + 35, "Night Elf Warrior fits in 362px window: " .. wSections[2].settings[1].frame.at[3])
end

-- Non-mana class (Human Warrior): 2-section Buttons, 2-column Restocking, Bandages sample banner, and alt MP macro untouched.
do
    CLASS, RACE, maxMana = "WARRIOR", "Human", 0
    CanteenDB, CanteenFrame, CanteenBuffOrder, CanteenReminder = nil, nil, nil, nil
    local altMana = "#showtooltip\n/use [nocombat] item:8077"
    macros, bars, timers, watcher, spellCDs = { { name = "MP (Canteen)", body = altMana } }, {}, {}, nil, {}
    knownSpells, forms = {}, {}
    errors, stealthed, formNow, combat = {}, false, 0, false
    assert(loadfile(FILE))("Canteen", {})
    fire("PLAYER_LOGIN") pass(3)
    eatHideBags()
    local sections = CanteenFrame.sections
    check(#sections == 5 and sections[1].macro == "health" and sections[2].macro == "bandage", "Human Warrior has 5 sections without Mana")
    check(#sections[1].settings == 2 and #sections[2].settings == 1, "Human Warrior Buttons settings count")
    check(sections[2].settings[1].frame.at[3] - 26 >= -336 + 35, "Human Warrior fits in 336px window: " .. sections[2].settings[1].frame.at[3])
    local carry = sections[4]
    check(#carry.heads == 2 and carry.heads[1].macro == "health" and carry.heads[2].macro == "bandage", "Warrior Restocking has Health and Bandage columns")
    check(#carry.settings == 3 and carry.settings[1].data.number == "lowFood" and carry.settings[2].data.number == "lowHealing" and carry.settings[3].data.number == "lowBandage", "Warrior Restocking omits Water and Mana potions")
    check(carry.settings[1].frame.at[3] == carry.settings[3].frame.at[3] and carry.settings[2].frame.at[3] == carry.settings[1].frame.at[3] - 26, "Warrior Restocking aligns 2 columns")
    check(carry.settings[2].frame.at[3] - 26 >= -336 + 35, "Warrior Restocking fits in 336px window")
    check(#macros == 3 and body("Mana") == altMana, "Warrior leaves existing shared alt MP (Canteen) macro untouched")
    lines = {} bars[30] = "MP (Canteen)" barTip(GameTooltip, 30)
    check(#lines == 0, "hovering alt MP macro on Warrior bar stays silent")
    -- Test banner uses Food and Bandages as its sample when nothing is low.
    bag = { { 4594, 20 }, { 1710, 5 }, { 8544, 10 } } fire("BAG_UPDATE_DELAYED") pass(1)
    sections[3].settings[1].button.scripts.OnClick()
    check(rows() == "Food: 3/20 Bandages: 2/10", "Warrior test banner sample omits Water: " .. rows())
end

-- Inapplicable race/class combinations do not load any hide setting, state, lookup, or event.
do
    local reads, realInfo = 0, C_Spell.GetSpellInfo
    C_Spell.GetSpellInfo = function(id)
        if id == "Shadowmeld" or id == "Stealth" or id == "Prowl" then reads = reads + 1 end
        return realInfo(id)
    end
    local sections = loadHideProfile("MAGE", "Human", {})
    C_Spell.GetSpellInfo = realInfo
    check(#sections[1].settings == 1 and #sections[2].settings == 1 and #sections[3].settings == 1 and CanteenDB.stealthPriority == nil and reads == 0, "ineligible Mage loads no hide path")
    check(not watcher.registered.SPELLS_CHANGED and not watcher.registered.UPDATE_SHAPESHIFT_FORMS and not watcher.registered.SPELL_UPDATE_COOLDOWN, "ineligible Mage registers no hide events")
    eatHideBags()
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "ineligible Mage has ordinary Health macro")
end

-- Existing non-Night-Elf Rogue and Druid macros, labels and form behavior stay compatible.
do
    local sections = loadHideProfile("ROGUE", "Troll", { [1260270] = true, [1784] = true })
    local rEat, rWrap = sections[1], sections[2]
    local rc = hideDropdown(rEat.settings, { "Off", "Stealth" }, "Off", 3, "Eat and stealth:")
    check(#sections == 5 and rWrap.macro == "bandage" and CanteenDB.stealthPriority == nil and CanteenDB.stealthDrink == nil, "non-Night-Elf Rogue omits Mana section and priority state")
    eatHideBags()
    check(rWrap.settings[2].frame.at[3] - 26 >= -388 + 35, "Troll Rogue fits in 388px window: " .. rWrap.settings[2].frame.at[3])
    pickHide(rc, "Stealth")
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat] !Stealth", "Rogue Eat and Stealth unchanged")
    errors, stealthed = {}, true SlashCmdList.CANTEEN("stealth")
    check(#errors == 1 and errors[1].text == "Canteen: ignored so Stealth won't break.", "Rogue class-only alert unchanged")
    knownSpells = { [1260270] = true } fire("SPELLS_CHANGED") pass(1)
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "Rogue without Stealth omits stealth")

    sections = loadHideProfile("DRUID", "Tauren", { [5215] = true })
    local dc = hideDropdown(sections[3].settings, { "Off", "Prowl" }, "Off", 2, "Stealth:")
    check(#sections[1].settings == 1 and #sections[2].settings == 1 and CanteenDB.stealthPriority == nil, "non-Night-Elf Druid keeps one Stealth dropdown and no priority state")
    eatHideBags() pickHide(dc, "Prowl")
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,form:3,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:3] !Prowl", "Druid Eat and Prowl unchanged")
    want("Mana", TIP .. "/canteen stealth\n/stopmacro [nocombat,form:3,stealth]\n/use [combat] item:3827\n/use [nocombat] item:1708\n/cast [nocombat,form:3] !Prowl", "Druid Drink and Prowl enabled together")
    errors, stealthed, formNow = {}, true, 3 SlashCmdList.CANTEEN("stealth")
    check(#errors == 1 and errors[1].text == "Canteen: ignored so Prowl won't break.", "Druid class-only alert unchanged")
    errors, stealthed, formNow = {}, true, 1 SlashCmdList.CANTEEN("stealth")
    check(#errors == 0, "Druid class-only is silent outside Cat Form")
    forms = { 5487, 768 } fire("UPDATE_SHAPESHIFT_FORMS") pass(1)
    want("Health", TIP .. "/canteen stealth\n/stopmacro [nocombat,form:2,stealth]\n/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594\n/cast [nocombat,form:2] !Prowl", "Druid class-only Cat Form slot 2")
    forms = { 5487 } fire("UPDATE_SHAPESHIFT_FORMS") pass(1)
    want("Health", TIP .. "/castsequence [combat] reset=combat item:5512, item:1710\n/use [nocombat] item:4594", "Druid without Cat Form omits Prowl")
end

-- Saved values migrate cleanly: opt-in is preserved, priority defaults safely, and stale/invalid values are cleaned up.
do
    local fresh = loadHideProfile("DRUID", "NightElf", { [20580] = true, [5215] = true })
    check(CanteenDB.stealthEat == false and CanteenDB.stealthPriority == "shadowmeld"
        and CanteenDB.stealthDrink == nil and CanteenDB.stealthDrinkPriority == nil,
        "fresh user starts with Stealth Off")
    hideDropdown(fresh[3].settings, { "Off", "Shadowmeld, then Prowl", "Prowl, then Shadowmeld" }, "Off", 2, "Stealth:")

    for _, test in ipairs({
        { saved = { stealthEat = true }, eat = true, priority = "class" },
        { saved = { stealthEat = false }, eat = false, priority = "shadowmeld" },
        { saved = { stealthEat = true, stealthPriority = "bad" }, eat = true, priority = "class" },
        { saved = { stealthEat = true, stealthPriority = "shadowmeld" }, eat = true, priority = "shadowmeld" },
        { saved = { stealthEat = false, stealthPriority = "class" }, eat = false, priority = "class" },
        { saved = { stealthEat = true, stealthPriority = "class", stealthDrink = true, stealthDrinkPriority = "shadowmeld" }, eat = true, priority = "class" },
        { saved = { stealthEat = false, stealthDrink = "bad", stealthDrinkPriority = "bad" }, eat = false, priority = "shadowmeld" },
    }) do
        local sections = loadHideProfile("DRUID", "NightElf", { [20580] = true, [5215] = true }, test.saved)
        check(CanteenDB.stealthEat == test.eat and CanteenDB.stealthPriority == test.priority
            and CanteenDB.stealthDrink == nil and CanteenDB.stealthDrinkPriority == nil,
            "stealth migration preserves saved values and clears stale drink fields: " .. tostring(test.eat))
        hideDropdown(sections[3].settings, { "Off", "Shadowmeld, then Prowl", "Prowl, then Shadowmeld" },
            not test.eat and "Off" or test.priority == "class" and "Prowl, then Shadowmeld" or "Shadowmeld, then Prowl", 2, "Stealth:")
    end
    local migrated = loadHideProfile("ROGUE", "NightElf", { [20580] = true, [1784] = true }, { stealthEat = true, stealthDrink = true, stealthDrinkPriority = "class" })
    check(CanteenDB.stealthEat and CanteenDB.stealthPriority == "class" and CanteenDB.stealthDrink == nil and CanteenDB.stealthDrinkPriority == nil, "Rogue migration keeps class-first stealth and drops stale drink fields")
    hideDropdown(migrated[1].settings, { "Off", "Shadowmeld, then Stealth", "Stealth, then Shadowmeld" }, "Stealth, then Shadowmeld", 3, "Eat and stealth:")
    check(#migrated == 5 and migrated[2].macro == "bandage", "migrated Rogue omits Mana section")
    CanteenDB.stealthEat = "bogus" fire("PLAYER_LOGIN") pass(3)
    check(CanteenDB.stealthEat == false, "invalid stealthEat still resets to false")
end

-- Optional buff-food and low-supplies events register and unregister dynamically with settings.
do
    local sections = loadHideProfile("MAGE", "Human", {})
    check(not watcher.registered.UNIT_AURA and not watcher.registered.PLAYER_REGEN_DISABLED
        and not watcher.registered.ACTIONBAR_PAGE_CHANGED and not watcher.registered.UPDATE_BONUS_ACTIONBAR
        and not watcher.registered.PLAYER_UPDATE_RESTING, "default settings leave optional events unregistered")
    sections[3].settings[1].dropdown.radios["When I'm not Well Fed"]() pass(1)
    check(watcher.registered.UNIT_AURA == "player" and watcher.registered.PLAYER_REGEN_DISABLED
        and watcher.registered.ACTIONBAR_PAGE_CHANGED and watcher.registered.UPDATE_BONUS_ACTIONBAR,
        "unfed buff food registers Well Fed and shine events")
    sections[3].settings[1].dropdown.radios["Never"]() pass(1)
    check(not watcher.registered.UNIT_AURA and not watcher.registered.PLAYER_REGEN_DISABLED
        and not watcher.registered.ACTIONBAR_PAGE_CHANGED and not watcher.registered.UPDATE_BONUS_ACTIONBAR,
        "turning off unfed unregisters Well Fed and shine events")
    local bannerCheck = sections[5].settings[1].check
    bannerCheck.scripts.OnClick(bannerCheck) pass(1)
    check(watcher.registered.PLAYER_UPDATE_RESTING, "enabling low supplies banner registers PLAYER_UPDATE_RESTING")
    bannerCheck.scripts.OnClick(bannerCheck) pass(1)
    check(not watcher.registered.PLAYER_UPDATE_RESTING, "disabling low supplies banner unregisters PLAYER_UPDATE_RESTING")
    check(CanteenFrame.pages[3].refresh == nil, "fresh window still defers Don't Use build")
    CanteenFrame.Tabs[3].scripts.OnClick()
    check(type(CanteenFrame.pages[3].refresh) == "function", "clicking Don't Use builds it on demand")

    -- Shared Eating and drinking section, Blessed Sunfruit Juice, and food-slot buff auras.
    ITEMS[13813] = { "Blessed Sunfruit Juice", 0, 8, "Use: Restores 919 mana over 30 sec.  " .. MEAL .. "drinking. Also increases your Spirit by 10 for 10 min." }
    ITEMS[19318] = { "Bottled Alterac Spring Water", 0, 8, "Use: Restores 919 mana over 30 sec.  " .. MEAL .. "drinking. Also increases your Spirit by 10 for 10 min." }
    ITEMS[13810] = { "Blessed Sunfruit", 0, 5, "Use: Restores 448 health over 27 sec.  " .. MEAL .. "eating. Also increases your Strength by 10 for 10 min." }
    ITEMS[232438] = { "Smoked Redgill", 0, 5, "Use: Restores 500 health over 27 sec.  " .. MEAL .. "eating. If you eat for 10 seconds will also increase your Healing done by 33 for 15 min." }
    ITEMS[249867] = { "Root Tea", 0, 5, "Use: Restores 1,046 mana over 24 sec.  " .. MEAL .. "drinking. If you spend at least 10 sec eating, you will become well fed and gain 11 Healing Power for 15 min." }
    ITEMS[8766] = { "Morning Glory Dew", 0, 5, "Use: Restores 611 mana over 30 sec.  " .. MEAL .. "drinking." }
    ITEMS[1401] = { "Green Tea Leaf", 0, 5, "Use: Instantly heals 30 damage.  Also restores 30 mana over 10 sec.  " .. MEAL .. "drinking." }

    local w0 = #widgets
    local dSections = loadHideProfile("DRUID", "Human", {})
    local hSec, mSec, bSec = dSections[1], dSections[2], dSections[3]
    local buffDrop, orderBtn = bSec.settings[1].dropdown, bSec.settings[1].button
    check(#dSections == 7 and bSec.macro == nil and bSec.settings[1].data.text == "Buff items:" and orderBtn ~= nil and not orderBtn.shown, "dedicated Eating and drinking section between Mana and Bandage with one Buff order button")
    check(hSec.settings[1].data.text == "Use in combat:" and mSec.settings[1].data.text == "Use in combat:", "Health and Mana omit separate buff dropdowns for mana classes")

    -- Green Tea Leaf ("Also restores 30 mana over 10 sec") is plain water, not a buff drink.
    bags(1401)
    want("Mana", TIP .. "/use [nocombat] item:1401", "Green Tea Leaf is recognized as plain water")

    -- Timed MP5 food ("Also restores 8 mana every 5 seconds for 10 min") does not leak 8 mana onto the Mana button.
    ITEMS[21072] = { "Smoked Sagefish", 0, 5, "Use: Restores 2,000 health over 21 sec.  " .. MEAL .. "eating.  Also restores 8 mana every 5 seconds for 10 min." }
    buffDrop.radios["Any time"]() pass(1)
    bags(21072)
    want("Mana", "#showtooltip", "MP5 food buff text does not parse as drinking water")
    buffDrop.radios["Never"]() pass(1)

    -- With Buff food and drinks on Never, Blessed Sunfruit Juice is skipped with a clear Mana message and does not leak into Food.
    bags(13813)
    status(mSec, "Out of combat: Water: only buff drinks, so they're skipped / In combat: Mana potion: none in your bags", "Mana explains buff drinks are skipped")
    status(hSec, "Out of combat: Food: none in your bags / In combat: Healthstone: none in your bags / Healing potion: none in your bags", "buff drinks do not trigger Food skipped message")
    CanteenFrame.Tabs[3].scripts.OnClick()
    local dPage = CanteenFrame.pages[3]
    check(dPage.buffNote.text == "Buff drinks are disabled and won't appear here.", "Don't Use mentions buff drinks: " .. dPage.buffNote.text)
    bags(13813, 3729)
    check(dPage.buffNote.text == "Buff food and drinks are disabled and won't appear here.", "Don't Use mentions both food and drinks: " .. dPage.buffNote.text)
    buffDrop.radios["When I'm not Well Fed"]() pass(1)
    bags(13813, 21072)
    check(dPage.buffNote.text == "Other buff food is disabled and won't appear here.", "Don't Use distinguishes other buff food while Blessed Sunfruit Juice is enabled: " .. dPage.buffNote.text)
    buffDrop.radios["Never"]() pass(1)
    ITEMS[21072] = nil

    -- Enabling When I'm not Well Fed registers optional aura/shine events and shows the single Buff order button.
    wellFed, fedAura = false, nil
    buffDrop.radios["When I'm not Well Fed"]() pass(1)
    check(CanteenDB.buffFood == "unfed" and orderBtn.shown, "unfed shows the single Buff order button next to Buff items:")
    check(watcher.registered.UNIT_AURA == "player" and watcher.registered.PLAYER_REGEN_DISABLED, "unfed registers aura and shine events")
    lines = {} mSec.info.scripts.OnEnter(mSec.info) mSec.info.scripts.OnLeave(mSec.info)
    check(table.concat(lines, " "):find("drinks that give you a buff go first, by your buff order", 1, true), "Mana (i) tooltip mentions buff drink order")

    -- Blessed Sunfruit Juice, Root Tea, and Blessed Sunfruit follow the shared buff order on their respective buttons.
    points[1] = { 5, 9, 15 } fire("TRAIT_CONFIG_UPDATED", 71) pass(1) -- Restoration: Healing power > Spirit
    bags(8766, 13813, 249867, 4594, 13810)
    want("Health", TIP .. "/use [nocombat] item:13810", "Health picks Blessed Sunfruit (+10 Strength) when unfed")
    want("Mana", TIP .. "/use [nocombat] item:249867", "Restoration picks Root Tea (+11 Healing power) before Blessed Sunfruit Juice (+10 Spirit)")
    lines = {} mSec.rows[1].hover.scripts.OnEnter(mSec.rows[1].hover) mSec.rows[1].hover.scripts.OnLeave(mSec.rows[1].hover)
    check(table.concat(lines, " / "):find("1.  Root Tea (5) = 1,046 mana  +11 Healing power / 2.  Blessed Sunfruit Juice (5) = 919 mana  +10 Spirit / 3.  Morning Glory Dew (5) = 611 mana", 1, true), "Mana order tooltip lists both buff drinks with parsed stats: " .. table.concat(lines, " / "))

    -- Both HP and MP shine gold when unfed; Well Fed or Blessed Sunfruit Juice aura (18141) turns both off until last 30s.
    local function barGlows() local n = 0 for i = w0 + 1, #widgets do local w = widgets[i] if w.lit_now and w.madeIn == multiParent then n = n + 1 end end return n end
    bars = { [30] = "HP (Canteen)", [31] = "MP (Canteen)" }
    bags(8766, 13813, 4594, 13810) pass(3)
    want("Mana", TIP .. "/use [nocombat] item:13813", "Mana picks Blessed Sunfruit Juice when unfed")
    check(barGlows() == 2, "both HP and MP buttons shine when both have buff items next: " .. barGlows())
    wellFed = now + 900 fire("UNIT_AURA", "player") pass(1)
    want("Mana", TIP .. "/use [nocombat] item:8766", "Well Fed switches Mana back to plain water")
    want("Health", TIP .. "/use [nocombat] item:4594", "Well Fed switches Health back to plain food")
    check(barGlows() == 0, "both glows turn off once Well Fed")
    wellFed = false fire("UNIT_AURA", "player") pass(1)
    want("Mana", TIP .. "/use [nocombat] item:13813", "Mana returns to Blessed Sunfruit Juice when Well Fed ends")

    -- Drinking Blessed Sunfruit Juice applies aura 18141, gating BOTH Mana and Health until its last 30s.
    fedAura = { spellId = 18141, expirationTime = now + 600 } fire("UNIT_AURA", "player") pass(1)
    want("Mana", TIP .. "/use [nocombat] item:8766", "Blessed Sunfruit Juice aura (18141) switches Mana to plain water")
    want("Health", TIP .. "/use [nocombat] item:4594", "Blessed Sunfruit Juice aura (18141) also stops Health from overwriting it")
    check(barGlows() == 0, "both glows stop once Blessed Sunfruit Juice aura is active")
    pass(572) pass(1)
    want("Mana", TIP .. "/use [nocombat] item:13813", "Blessed Sunfruit Juice returns in its last 30 seconds")
    want("Health", TIP .. "/use [nocombat] item:13810", "Blessed Sunfruit returns in the last 30 seconds too")
    fedAura = nil

    -- Blessed Sunfruit (18125) and Smoked Redgill (470367, "healing done" -> Healing power) also gate both buttons.
    bags(4594, 232438, 8766, 13813)
    want("Health", TIP .. "/use [nocombat] item:232438", "Smoked Redgill (+33 Healing power) parsed and picked on Health")
    fedAura = { spellId = 470367, expirationTime = now + 900 } fire("UNIT_AURA", "player") pass(1)
    want("Health", TIP .. "/use [nocombat] item:4594", "Smoked Redgill aura (470367) switches Health to plain food")
    want("Mana", TIP .. "/use [nocombat] item:8766", "Smoked Redgill aura (470367) switches Mana to plain water")
    fedAura = { spellId = 18125, expirationTime = now + 900 } fire("UNIT_AURA", "player") pass(1)
    want("Mana", TIP .. "/use [nocombat] item:8766", "Blessed Sunfruit aura (18125) prevents Mana from overwriting it")
    fedAura = nil fire("UNIT_AURA", "player") pass(1)

    -- Moving Spirit under Don't Eat skips Blessed Sunfruit Juice under unfed and shows Spirit off in Don't Use.
    bags(8766, 13813)
    orderBtn.scripts.OnClick(orderBtn)
    check(CanteenBuffOrder.shown, "Buff order button opens CanteenBuffOrder")
    CanteenDB.buffNever = { "fishing", "spirit" } fire("PLAYER_LOGIN") pass(3)
    bags(8766, 13813)
    want("Mana", TIP .. "/use [nocombat] item:8766", "Blessed Sunfruit Juice skipped when Spirit is under Don't Eat")
    CanteenFrame.Tabs[3].scripts.OnClick()
    local juiceRow
    for _, r in ipairs(CanteenFrame.pages[3].rows) do if r.shown and r.entry.id == 13813 then juiceRow = r end end
    check(juiceRow and juiceRow.buff.text == "Spirit off" and juiceRow.buffIcon.shown and juiceRow.buffIcon.texture == "icon14752" and juiceRow.buffIcon.gray, "Don't Use shows Spirit off with desaturated Spirit icon for Blessed Sunfruit Juice")
    CanteenDB.buffNever = { "fishing" } fire("PLAYER_LOGIN") pass(3)

    -- Any time: drinks Blessed Sunfruit Juice even while Well Fed, and counts it in Low Supplies.
    wellFed = now + 900
    buffDrop.radios["Any time"]() pass(1)
    check(not watcher.registered.UNIT_AURA, "turning off unfed unregisters UNIT_AURA")
    bags(8766, 13813)
    want("Mana", TIP .. "/use [nocombat] item:13813", "Any time uses Blessed Sunfruit Juice (919 > 611) even when Well Fed")
    bags(8077, 13813)
    want("Mana", TIP .. "/use [nocombat] item:8077", "conjured water still beats Blessed Sunfruit Juice on Any time")
    CanteenDB.lowBanner, CanteenDB.lowWater, CanteenDB.carried = true, 10, { Water = "icon" }
    resting = false fire("PLAYER_UPDATE_RESTING")
    bag = { { 13813, 12 }, { 4594, 20 } } fire("BAG_UPDATE_DELAYED") pass(1)
    check(not (CanteenReminder and CanteenReminder.shown), "Blessed Sunfruit Juice counts toward Water supplies when Any time")
    bag = { { 13813, 3 }, { 4594, 20 } } fire("BAG_UPDATE_DELAYED") pass(1)
    check(CanteenReminder and CanteenReminder.shown and rows() == "Water: 3/10", "low count tracks Blessed Sunfruit Juice when Any time")
    pass(12)

    -- Cycling Buff items in town does not falsely pop the Low on supplies banner as restocking progress.
    resting = true fire("PLAYER_UPDATE_RESTING") pass(12)
    bag = { { 8766, 4 }, { 13813, 2 }, { 4594, 20 } } fire("BAG_UPDATE_DELAYED") pass(12)
    buffDrop.radios["When I'm not Well Fed"]() pass(1)
    check(not CanteenReminder.shown, "switching to When I'm not Well Fed in town stays quiet")
    buffDrop.radios["Any time"]() pass(1)
    check(not CanteenReminder.shown, "switching to Any time in town does not pop the low banner")
    buffDrop.radios["Never"]() pass(1)
    check(not CanteenReminder.shown, "switching to Never in town stays quiet")
    bag = { { 8766, 6 }, { 13813, 2 }, { 4594, 20 } } fire("BAG_UPDATE_DELAYED") pass(1)
    check(CanteenReminder.shown and rows() == "Water: 6/10", "actually buying more water in town still pops restocking progress")
    buffDrop.radios["Any time"]() pass(1)
    check(CanteenReminder.shown and rows() == "Water: 8/10", "an already-open banner still updates its count live")
    pass(12)

    -- Changing a setting during combat after using supplies does not swallow the post-combat low-supplies alert.
    resting = false fire("PLAYER_UPDATE_RESTING")
    bag = { { 8766, 12 }, { 4594, 20 } } fire("BAG_UPDATE_DELAYED") pass(1)
    combat = true
    bag = { { 8766, 2 }, { 4594, 20 } } fire("BAG_UPDATE_DELAYED")
    buffDrop.radios["Never"]()
    combat = false fire("PLAYER_REGEN_ENABLED") pass(1)
    check(CanteenReminder.shown and rows() == "Water: 2/10", "setting click in combat does not suppress post-combat low banner")
    pass(12)

    -- Saved values clean up temporary buffDrink and repair invalid buffFood.
    loadHideProfile("MAGE", "Human", {}, { buffFood = "bogus", buffDrink = "unfed" })
    check(CanteenDB.buffFood == "never" and CanteenDB.buffDrink == nil, "invalid buffFood resets to never and stale buffDrink is cleaned up")

    wellFed, fedAura, bars, points[1] = false, nil, {}, { 0, 0, 0 }
    for _, id in ipairs({ 13813, 19318, 13810, 232438, 249867, 8766, 1401 }) do ITEMS[id] = nil end
end

realPrint(("%d checks: %s"):format(checks, fails == 0 and "ALL PASSED" or fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
