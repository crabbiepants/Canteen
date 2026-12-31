-- Keeps three macros pointed at the best consumables in your bags. Macros can't change in combat, so
-- everything is worked out before a fight. Items are read from their own descriptions (English client).

local CLASS = select(2, UnitClass("player"))
local IS_MAGE, IS_ROGUE, IS_DRUID = CLASS == "MAGE", CLASS == "ROGUE", CLASS == "DRUID"
local USES_MANA = CLASS ~= "ROGUE" and CLASS ~= "WARRIOR"
local RACE = UnitRace and select(2, UnitRace("player")) or nil
local IS_TROLL = RACE == "Troll" -- trolls have Rapid Regeneration
local IS_NIGHT_ELF = RACE == "NightElf"
local HAS_CLASS_HIDE, HAS_SHADOWMELD = IS_ROGUE or IS_DRUID, IS_NIGHT_ELF
local HAS_HIDE, HAS_OVERLAP_HIDE = HAS_CLASS_HIDE or HAS_SHADOWMELD, HAS_CLASS_HIDE and HAS_SHADOWMELD
local RAPID_REGEN = "Rapid Regeneration"
local CLASS_HIDE = IS_ROGUE and "Stealth" or IS_DRUID and "Prowl" or nil

local MACROS = { health = "HP (Canteen)", bandage = "Band (Canteen)" }
if USES_MANA then MACROS.mana = "MP (Canteen)" end
local OLD_MACROS = {
    mana = { "Canteen Mana", "Pantry Mana" },
    health = { "Canteen Health", "Pantry Health" },
    bandage = { "Canteen Bandage", "Pantry Bandage" },
}
local ICON = "INV_Misc_QuestionMark"
local MAX_GENERAL_MACROS = 120

local DEFAULTS = {
    buffFood = "never",        -- or "always": like any other food/water, or "unfed": only while you aren't Well Fed
    eatFight = "healing",      -- the health button in combat: "none" or "healing"
    drinkFight = "mana",       -- the mana button in combat: "none" or "mana"
    healWith = "stone-potion", -- or "stone": healthstones only
    manaWith = "gem-potion",   -- mages: or "gem": mana gems only
    lowBanner = false,         -- low supplies: in town, or once you're under half of what you like to carry
    lowFood = 20,              -- how many you like to carry: a stack, or half of one for bandages
    lowWater = 20,
    lowHealing = 5,
    lowMana = 5,
    lowBandage = 10,
    lowFoodOn = true,          -- whether running low on it counts at all
    lowWaterOn = true,
    lowHealingOn = true,
    lowManaOn = true,
    lowBandageOn = true,
    fewerTips = false,         -- hides the tooltips that explain things
    bandageOn = "me",          -- or "friend": the one under the mouse, then me
    rapidRegen = true,         -- trolls: use Rapid Regeneration before a bandage when it's ready
    stealthEat = false,        -- eligible races/classes: eat (and drink) and stealth on one press, ignoring presses while stealthed
}

local db
local plan = {}
local window, shine, refreshWindow, remindIfNew, showUpdated, toggleWindow, openRestocking, syncOptionalEvents
local LOGO = "Interface\\AddOns\\Canteen\\Logo.tga"
local clicked -- the macro whose setting you just changed, until it's written
local byYou = false -- you just changed something, so there's a sound if it changes a macro
local bagDirty = false -- a real BAG_UPDATE_DELAYED happened since the last low-supplies check

local function say(text) print("|cffff7d0aCanteen:|r " .. text) end

local function hidden(value) return issecretvalue and issecretvalue(value) end

local function plainNumber(value)
    if value == nil or hidden(value) then return nil end
    return tonumber(value)
end

-- Seconds until a spell can be cast again, ignoring the global cooldown.
local function spellCooldownLeft(spellID)
    local cd = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spellID)
    if not cd then return 0 end
    local start, duration = plainNumber(cd.startTime) or 0, plainNumber(cd.duration) or 0
    if start <= 0 or duration <= 1.5 then return 0 end
    return math.max(0, start + duration - GetTime())
end

-- Reading items --------------------------------------------------------------------------------

-- How much of "health", "mana", "life" or "damage" a description gives. most: your maximum, for percentages.
local function amount(text, word, most)
    local value
    local low, high = text:match("(%d[%d%.]*) to (%d[%d%.]*) [%a ]-" .. word)
    if low then
        value = (low + high) / 2
    else
        local percent = text:match("([%d%.]+)%% [%a ]-" .. word)
        value = percent and tonumber(percent) and percent * most / 100
            or tonumber((text:match("(%d[%d%.]*) [%a ]-" .. word))) -- some say "1679.4 mana"
    end
    if not value then return 0 end
    local seconds = text:match("per second for (%d+) sec") or text:match("every second for (%d+) sec")
    return seconds and value * seconds or value
end

-- What food can give you along with Well Fed, in the order it starts out, each with a spell that has a fitting icon.
local BONUSES = {
    { name = "Stamina", spell = 1243 },         -- Power Word: Fortitude
    { name = "Strength", spell = 8118 },        -- Scroll of Strength
    { name = "Agility", spell = 8115 },         -- Scroll of Agility
    { name = "Attack power", spell = 6673 },    -- Battle Shout
    { name = "Critical strike", spell = 1719 }, -- Recklessness
    { name = "Armor", spell = 465 },            -- Devotion Aura
    { name = "Spell damage", spell = 12042 },   -- Arcane Power
    { name = "Healing power", spell = 2061 },   -- Flash Heal
    { name = "Intellect", spell = 1459 },       -- Arcane Intellect
    { name = "Spirit", spell = 14752 },         -- Divine Spirit
    { name = "Fishing", spell = 7620 },
}
local BONUS = {} -- the same, by key
for _, bonus in ipairs(BONUSES) do
    bonus.key = bonus.name:lower()
    BONUS[bonus.key] = bonus
end

local function bonusIcon(bonus)
    bonus.icon = bonus.icon or C_Spell.GetSpellTexture(bonus.spell)
    return bonus.icon
end

local NEVER = "never" -- its spot in the buff order: the buffs after it are ones you don't want
local buffOrder = {} -- the order in use: the one for your talents, for a role you picked, or your own
local buffRoles = {} -- the roles your class can pick: { key, name, what gives the tooltip }
local orderReason = "" -- why it's that one, to show in the list
local checkBuffOrder
do
    -- Where the buff order starts out for each kind of character. Bonuses that aren't listed go after these.
    local STRONG = { "strength", "stamina", "attack power", "critical strike", "agility" }
    local CAT = { "strength", "agility", "stamina", "attack power", "critical strike" }
    local QUICK = { "agility", "attack power", "stamina", "critical strike", "strength" }
    local TANK = { "stamina", "armor", "strength", "agility" }
    local CASTER = { "spell damage", "intellect", "stamina", "critical strike", "spirit" }
    local HEALER = { "healing power", "spirit", "intellect", "stamina" }
    -- By class, for when no talent tree is ahead.
    local BY_CLASS = {
        WARRIOR = STRONG, PALADIN = STRONG, ROGUE = QUICK, HUNTER = QUICK, DRUID = CAT, SHAMAN = CAT,
        MAGE = CASTER, WARLOCK = CASTER, PRIEST = HEALER,
    }
    -- By talent tree, where it differs from the class. These are the game's skill line IDs, the same in every language.
    local BY_TREE = {
        [257] = TANK,                    -- Warrior: Protection
        [594] = HEALER, [267] = TANK,    -- Paladin: Holy, Protection
        [574] = CASTER, [573] = HEALER,  -- Druid: Balance, Restoration
        [375] = CASTER, [374] = HEALER,  -- Shaman: Elemental, Restoration
        [78] = CASTER,                   -- Priest: Shadow
    }

    -- The ones you can pick yourself.
    local MINE = select(2, UnitClass("player"))
    local ROLES = {
        melee = { "Melee damage", BY_CLASS[MINE] }, ranged = { "Ranged damage", QUICK },
        tank = { "Tanking", TANK }, heal = { "Healing", HEALER }, cast = { "Casting", CASTER },
    }
    local CLASS_ROLES = {
        WARRIOR = { "melee", "tank" }, PALADIN = { "melee", "tank", "heal" }, ROGUE = { "melee" }, HUNTER = { "ranged" },
        DRUID = { "melee", "tank", "heal", "cast" }, SHAMAN = { "melee", "tank", "heal", "cast" },
        MAGE = { "cast" }, WARLOCK = { "cast" }, PRIEST = { "heal", "cast" },
    }

    -- The addon Forever Leveling BiS works out what each stat is worth at your level, and lets other addons ask. If you
    -- have it, its numbers set the order and the ones above only fill in the rest.
    -- Its specs: { key, role, talent tree, name }. The first one that fits is used, unless you picked another in it.
    local SPECS = ({
        WARRIOR = { { "arms", "melee", 26, "Arms" }, { "fury", "melee", 256, "Fury" }, { "protection", "tank", 257, "Protection" } },
        PALADIN = { { "retribution", "melee", 184, "Retribution" }, { "protection", "tank", 267, "Protection" }, { "holy", "heal", 594, "Holy" } },
        HUNTER = {
            { "marksmanship", "ranged", 163, "Marksmanship" }, { "beastmastery", "ranged", 50, "Beast Mastery" },
            { "survival", "ranged", 51, "Survival" }, { "survivalmelee", "melee", 51, "Melee Survival" },
        },
        ROGUE = { { "combat", "melee", 38, "Combat" }, { "assassination", "melee", 253, "Assassination" }, { "subtlety", "melee", 39, "Subtlety" } },
        PRIEST = { { "holy", "heal", 56, "Holy" }, { "discipline", "heal", 613, "Discipline" }, { "shadow", "cast", 78, "Shadow" } },
        SHAMAN = { { "enhancement", "melee", 373, "Enhancement" }, { "elemental", "cast", 375, "Elemental" }, { "restoration", "heal", 374, "Restoration" } },
        MAGE = { { "frost", "cast", 6, "Frost" }, { "fire", "cast", 8, "Fire" }, { "arcane", "cast", 237, "Arcane" } },
        WARLOCK = { { "affliction", "cast", 355, "Affliction" }, { "demonology", "cast", 354, "Demonology" }, { "destruction", "cast", 593, "Destruction" } },
        DRUID = {
            { "feral", "melee", 134, "Cat" }, { "bear", "tank", 134, "Bear" }, { "balance", "cast", 574, "Balance" },
            { "restoration", "heal", 573, "Restoration" },
        },
    })[MINE] or {}
    -- What level 35 food gives, to compare 15 Agility with 1% crit. At other levels they grow about the same.
    local TYPICAL = {
        stamina = 15, strength = 15, agility = 15, intellect = 15, spirit = 15, armor = 150,
        ["attack power"] = 30, ["critical strike"] = 1, ["spell damage"] = 22, ["healing power"] = 33,
    }

    -- The order its numbers give, best first, and the name of the spec. nil if it has nothing for you.
    local function levelingOrder(role, tree)
        local api = ForeverLevelingBiS_API
        if not api or (api.version or 0) < 7 then return nil end
        local picked = api.GetSpec()
        local build = picked and api.GetBuild(MINE, picked) -- a way to play a spec, like its PvP one
        local base = build and build.parent or picked
        local best, most = nil, -1
        for _, spec in ipairs(SPECS) do
            local fit = (tree and spec[3] == tree.skillLineID and 2 or 0) + (spec[1] == base and 1 or 0)
            if (not role or spec[2] == role) and fit > most then best, most = spec, fit end
        end
        local w = best and api.GetWeights(MINE, best[1] == base and picked or best[1])
        if not w then return nil end
        local worth = {
            stamina = w.sta, strength = w.str, agility = w.agi, intellect = w.int, spirit = w.spi, armor = w.armorbonus or w.armor,
            ["attack power"] = math.max(w.atkpwr or 0, w.rgdatkpwr or 0), ["critical strike"] = w.critPct,
            ["spell damage"] = w.spldmg or not w.splheal and w.splpwr or 0, ["healing power"] = w.splheal,
        }
        local order, spots = {}, {}
        for spot, bonus in ipairs(BONUSES) do
            spots[bonus.key] = spot
            worth[bonus.key] = (worth[bonus.key] or 0) * (TYPICAL[bonus.key] or 0)
            if worth[bonus.key] > 0 then order[#order + 1] = bonus.key end
        end
        table.sort(order, function(a, b)
            if worth[a] ~= worth[b] then return worth[a] > worth[b] end
            return spots[a] < spots[b]
        end)
        if #order == 0 then return nil end
        return order, best[4]
    end

    -- The order for a role, or for your talents if role is nil, with every bonus once. Second result: the spec, if it
    -- came from Forever Leveling BiS.
    local function startingOrder(role, tree)
        local fine, leveling, name = pcall(levelingOrder, role, tree) -- a change in that addon shouldn't break this one
        if not fine then leveling, name = nil, nil end
        local order, listed = {}, {}
        local function add(keys)
            for _, key in ipairs(keys) do
                if not listed[key] then order[#order + 1], listed[key] = key, true end
            end
        end
        add(leveling or {})
        add(role and ROLES[role][2] or tree and BY_TREE[tree.skillLineID] or BY_CLASS[MINE] or {})
        for _, bonus in ipairs(BONUSES) do add({ bonus.key }) end
        return order, name
    end

    -- The talent tree with the most points in the spec you're using, read the same way the game's talent window does.
    -- nil if you haven't spent any or two are even.
    local function mainTree()
        if not C_SpecializationInfo or not C_SpecializationInfo.GetCombatConfigIDForSpecGroup
            or not C_SpecializationInfo.GetActiveSpecGroup or not C_Traits then return nil end
        local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup())
        local info = config and C_Traits.GetConfigInfo(config)
        if not info or not info.treeIDs[1] then return nil end
        local trees, ids = {}, {}
        for _, tree in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(info.treeIDs[1])) do
            trees[tree.groupID] = tree
            ids[#ids + 1] = tree.groupID
        end
        local most, main = 0, nil
        for _, group in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids)) do
            local points = group.currencyInfos[1] and group.currencyInfos[1].spent or 0
            if points > most then
                most, main = points, trees[group.traitNodeGroupID]
            elseif points == most then
                main = nil
            end
        end
        return main
    end

    -- The starting orders from before they went by talents, which were saved even if you never changed them.
    local OLD_ORDERS = {
        ["stamina,strength,agility,attack power,critical strike,armor,spell damage,healing power,intellect,spirit,fishing"] = true,
        ["stamina,spell damage,intellect,critical strike,spirit,healing power,strength,agility,attack power,armor,fishing"] = true,
    }

    -- What's under Don't Eat, from when it was only saved with your own order. Before that, Fishing was last unless you
    -- moved it, so there it counts too.
    local function oldNever(order)
        local skip, listed, under = {}, {}, false
        for spot, key in ipairs(order or {}) do
            if key == NEVER or key == "fishing" and spot == #order then under = true end
            if under then skip[#skip + 1] = key end
            listed[key] = true
        end
        if not listed.fishing then skip[#skip + 1] = "fishing" end
        return skip
    end

    for i, key in ipairs(CLASS_ROLES[MINE] or {}) do
        buffRoles[i] = { key, ROLES[key][1], function()
            local order = startingOrder(key, mainTree())
            return ("Starts with %s, then %s and %s."):format(BONUS[order[1] ].name, BONUS[order[2] ].name, BONUS[order[3] ].name)
        end }
    end

    -- Works out the buff order, making sure it has every bonus once, whatever was saved.
    -- buffRole is "auto" for your talents, a role, or "own" for buffOrder, the last one you made by dragging.
    -- buffNever is what's under Don't Eat. It's the same whichever order you pick.
    function checkBuffOrder()
        if type(db.buffOrder) ~= "table" or OLD_ORDERS[table.concat(db.buffOrder, ",")] then db.buffOrder = nil end
        if type(db.buffNever) ~= "table" then db.buffNever = oldNever(db.buffOrder) end
        local role = ROLES[db.buffRole] and db.buffRole or nil
        if not role and db.buffRole ~= "auto" or db.buffRole == "own" then db.buffRole = db.buffOrder and "own" or "auto" end

        local want, skip, listed = {}, {}, {}
        local function add(keys, list)
            for _, key in ipairs(keys) do
                if BONUS[key] and not listed[key] then
                    list[#list + 1], listed[key] = key, true
                end
            end
        end
        local tree = mainTree()
        add(db.buffNever, skip)
        if db.buffRole == "own" then add(db.buffOrder, want) end
        local order, spec = startingOrder(role, tree)
        add(order, want)
        db.buffNever = skip
        want[#want + 1] = NEVER
        for _, key in ipairs(skip) do want[#want + 1] = key end
        buffOrder = want
        if db.buffRole == "own" then db.buffOrder = { unpack(want) } end
        if db.buffRole == "own" then
            orderReason = ""
        elseif spec then
            orderReason = ("Picked for %s by Forever Leveling BiS."):format(spec)
        elseif role then
            orderReason = ""
        else
            orderReason = tree and ("Picked for %s, your main talent tree."):format(tree.displayName)
                or "The usual order for your class (no main talent tree yet)."
        end
    end
end

-- Reads "become well fed and gain 25 strength and 10 stamina for 15 min" or
-- "also increases your spirit by 10 for 10 min". Second result: the same, to show.
local readBonus
do
    local function addBonus(gives, shown, number, words)
        words = words:gsub("healing done", "healing power")
        for _, bonus in ipairs(BONUSES) do
            if words:find(bonus.key, 1, true) and not gives[bonus.key] then
                gives[bonus.key] = tonumber((number:gsub("%%", "")))
                shown[#shown + 1] = ("+%s %s"):format(number, bonus.name)
            end
        end
    end

    function readBonus(text, also)
        local gives, shown = {}, {}
        if also then
            for words, number in also:gmatch("([^%d]-)%s+by%s+(%d+%%?)") do addBonus(gives, shown, number, words) end
        else
            local gain = text:match("well fed and gain (.-) for %d+ min")
            if gain then
                for number, words in gain:gmatch("(%d+%%?)([^%d]+)") do addBonus(gives, shown, number, words) end
            end
        end
        return gives, table.concat(shown, ", ")
    end
end

-- What an item does, from its tooltip lines. nil when it isn't something these buttons use.
local function readItem(lines, classID, subclassID, maxHealth, maxMana)
    local use, conjured, usable, buff, fed, only = nil, false, true, false, false, nil
    local name = (lines[1] and lines[1].leftText or ""):lower()
    local bonus, bonusText = {}, ""
    for i = 2, #lines do
        local line = lines[i]
        local text = (line.leftText or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\194\160", " ")
        text = text:lower():gsub("(%d),(%d)", "%1%2"):gsub(" %%", "%%")
        local color = line.leftColor
        -- A red line is something you don't meet: level, First Aid skill, or the wrong place.
        if color and color.r > 0.9 and color.g < 0.2 and color.b < 0.2 and text ~= "" then usable = false end
        if text:find("conjured item", 1, true) then conjured = true end
        only = only or text:match("usable only inside ([^%.]+)") or text:match("may only be used in ([^%.]+)")
        if text:find("well fed", 1, true) then
            fed = true
            bonus, bonusText = readBonus(text)
        elseif not fed then
            local also = text:match("also increases? (.-) for %d+ min")
            if also then
                local b, bt = readBonus(text, also)
                if next(b) then
                    fed = true
                    bonus, bonusText = b, bt
                end
            end
        end
        if fed or text:find("also increase", 1, true) or text:find("also restore", 1, true) and text:find("for %d+ min") then buff = true end
        if not use then use = text:match("^%s*use: (.+)") end
    end
    if not use then return nil, true end

    local item = { conjured = conjured, usable = usable, buff = buff, fed = fed, bonus = bonus, bonusText = bonusText, only = only }
    -- The game files a few potions and bandages under "Other", so their names count too.
    if classID == 0 and (subclassID == 7 or name:find("bandage$")) then
        item.bandage = true
        item.health, item.mana = amount(use, "damage", maxHealth), 0
        return item.health > 0 and item or nil
    end
    if use:find("sleep", 1, true) or not use:find("restores", 1, true) then return nil end
    -- Ignore timed regen buff tails ("also restores 8 mana every 5 seconds for 10 min") so food buffs don't parse as water.
    local restore = use:match("^(.-)%s*also%s+restores?%s+%d.-for%s+%d+%s+min") or use
    item.health = math.max(amount(restore, "health", maxHealth), amount(restore, "life", maxHealth))
    item.mana = amount(restore, "mana", maxMana)
    if item.health <= 0 and item.mana <= 0 then return nil end

    if use:find("remain seated", 1, true) then
        item.meal = true
    elseif classID == 0 and (subclassID == 1 or name:find("potion$")) then
        item.potion = true
    elseif conjured and item.health > 0 then
        item.stone = true
    elseif conjured then
        item.gem = true
    else
        return nil
    end
    return item
end

local known = {}     -- what each item does, so descriptions are only read once
local waiting = {}   -- items the game hasn't loaded yet
local textReady = {} -- by spell: false while the game loads an item's "Use:" text, which can come after its name
local tries = {}     -- how many times an item with a spell was re-checked after its tooltip lacked a "Use:" line

-- Battleground supplies say where they work, like "Usable only inside Warsong Gulch".
local function allowedHere(item)
    if not item.only then return true end
    local place, kind = GetInstanceInfo()
    if item.only == "pvp battlegrounds" then return kind == "pvp" end
    return place:lower():find(item.only, 1, true) ~= nil
end

local function maxHealthAndMana()
    return plainNumber(UnitHealthMax("player")) or 0, plainNumber(UnitPowerMax("player", 0)) or 0
end

local queue

-- What an item does: false if it's nothing for these buttons, nil if the game hasn't loaded it yet.
local function describe(id, getTooltip, ...)
    if known[id] ~= nil then return known[id] end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
    if classID ~= 0 and classID ~= 7 and classID ~= 15 then
        known[id] = false
        return false
    end
    if not C_Item.IsItemDataCachedByID(id) then
        if not waiting[id] then
            waiting[id] = true
            C_Item.RequestLoadItemDataByID(id)
        end
        return nil
    end
    local name = C_Item.GetItemNameByID(id)
    local spell = name and select(2, C_Item.GetItemSpell(id))
    if spell and not textReady[spell] and not C_Spell.IsSpellDataCached(spell) then
        if textReady[spell] == nil then
            textReady[spell] = false
            C_Spell.RequestLoadSpellData(spell)
        end
        return nil
    end
    local tooltip = name and getTooltip(...)
    if tooltip and tooltip.lines then
        local parsed, noUse = readItem(tooltip.lines, classID, subclassID, maxHealthAndMana())
        -- A spell's "Use:" text can still lag behind IsItemDataCachedByID/IsSpellDataCached, so re-check briefly before caching false.
        if not parsed and noUse and spell and (tries[id] or 0) < 2 then
            tries[id] = (tries[id] or 0) + 1
            queue()
            return nil
        end
        known[id] = parsed or false
        if known[id] then known[id].id, known[id].name = id, name end
    elseif not waiting[id] then
        waiting[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
    return known[id]
end

-- Everything in the bags these buttons could use.
local readBags
do
    local bagSeen = {}
    function readBags()
        local found = {}
        for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                local id = info and info.itemID
                if id and bagSeen[id] then
                    bagSeen[id].count = bagSeen[id].count + (info.stackCount or 1)
                elseif id then
                    local item = describe(id, C_TooltipInfo.GetBagItem, bag, slot)
                    if item == nil then found.loading = true end
                    if item and item.usable and allowedHere(item) then
                        item.count, item.icon = info.stackCount or 1, info.iconFileID
                        bagSeen[id] = item
                        found[#found + 1] = item
                    end
                end
            end
        end
        for id in pairs(bagSeen) do bagSeen[id] = nil end
        return found, maxHealthAndMana()
    end
end

-- Seconds until an item can be used again.
local function cooldownLeft(item)
    local start, duration = C_Item.GetItemCooldown(item.id)
    start, duration = plainNumber(start) or 0, plainNumber(duration) or 0
    if start <= 0 or duration <= 0 then return 0 end
    return math.max(0, start + duration - GetTime())
end

-- Choosing -------------------------------------------------------------------------------------

local fed = true -- whether you're Well Fed (or have a food-slot buff that replaces it), for the setting that needs to know

-- In its last 30 seconds the buff counts as gone, so there's time to eat or drink again.
local isWellFed
do
    -- Food-slot buffs that replace Well Fed without using the name "Well Fed".
    local FED_BUFFS = {
        18125,  -- Blessed Sunfruit (+10 Strength)
        18141,  -- Blessed Sunfruit Juice (+10 Spirit)
        23697,  -- Alterac Spring Water (+10 Spirit)
        18191,  -- Windblossom Berries (Increased Stamina)
        25661,  -- Dirge's Kickin' Chimaerok Chops (Increased Stamina)
        470361, -- Darkclaw Bisque (Increased Spell Damage)
        470367, -- Smoked Redgill (Increased Healing Power)
    }
    local waitingFor, lastFedSpell -- expiration timer target, and last matched non-Well-Fed aura ID for 1-call steady checks

    local function findFedBuff()
        local byID = C_UnitAuras.GetPlayerAuraBySpellID
        if lastFedSpell and byID then
            local buff = byID(lastFedSpell)
            if buff then return buff end
            lastFedSpell = nil
        end
        local buff = C_UnitAuras.GetAuraDataBySpellName("player", "Well Fed", "HELPFUL")
        if buff then return buff end
        if byID then
            for i = 1, #FED_BUFFS do
                local id = FED_BUFFS[i]
                buff = byID(id)
                if buff then
                    lastFedSpell = id
                    return buff
                end
            end
        end
        return nil
    end

    function isWellFed()
        if C_Secrets and C_Secrets.ShouldAurasBeSecret() then return true end -- can't tell, so buff food and drinks are saved
        local buff = findFedBuff()
        if not buff then
            waitingFor = nil
            return false
        end
        local ends = plainNumber(buff.expirationTime) or 0
        if ends == 0 then return true end -- no time limit
        local left = ends - GetTime() - 30
        if left <= 0 then
            waitingFor = nil
            return false
        end
        if ends ~= waitingFor then
            waitingFor = ends
            C_Timer.After(left + 0.1, function()
                if waitingFor ~= ends then return end -- you ate or drank again since
                waitingFor = nil
                if db.buffFood == "unfed" and not InCombatLockdown() and isWellFed() ~= fed then queue() end
            end)
        end
        return true
    end
end

-- Buff food or drink the buttons leave alone for now.
local function saved(item)
    if not (item.meal and item.buff) or db.buffFood == "always" then return false end
    if db.buffFood ~= "unfed" or not item.fed or fed then return true end
    if not next(item.bonus) then return false end
    for _, key in ipairs(buffOrder) do -- skipped only if you don't want any of its buffs
        if key == NEVER then return true end
        if item.bonus[key] then return false end
    end
end

-- Whether this meal goes before that one because of its buff: buff items first, then by your buff order,
-- with more of the same bonus first. nil when they're even, so what they restore decides it.
local function buffWins(item, pick)
    if not item.meal or db.buffFood ~= "unfed" then return nil end
    if item.buff ~= pick.buff then return item.buff end
    if not item.buff then return nil end
    for _, key in ipairs(buffOrder) do
        if key == NEVER then break end
        local mine, theirs = item.bonus[key] or 0, pick.bonus[key] or 0
        if mine ~= theirs then return mine > theirs end
    end
    return nil
end

-- Battleground supplies can only be used there, so food and water go first, even before conjured. For potions and
-- bandages the strongest matters more, so there they only win a tie. Outside, they never get this far.
local SMALL_STACK, NEAR = 5, 85 -- finish a small stack of food or water if it's within 15% of the best

-- Everything of a kind in the order the button uses it, moving on as each one runs out.
-- full: your max health or mana, for potions. One that restores more than that is only used if nothing
-- smaller is there. How much you're missing can't count, because macros are locked once a fight starts.
-- preFiltered: true when items already holds only eligible entries of this kind (sorted/drained in place).
local inPriority
do
    local sortField, sortFull

    local function compareNonMeal(a, b)
        local av, bv = a[sortField], b[sortField]
        if av ~= bv then
            local tooMuch = sortFull and sortFull > 0 and (av > sortFull or bv > sortFull)
            return (av > bv) ~= (tooMuch or false)
        end
        local ao, bo = a.only ~= nil, b.only ~= nil
        if ao ~= bo then return ao end
        if a.count ~= b.count then return a.count < b.count end
        return a.id < b.id
    end

    local function pickBestMealIndex(cand, field, checkBuff)
        local pickIdx, pick = 1, cand[1]
        for i = 2, #cand do
            local item = cand[i]
            local bw
            if checkBuff then bw = buffWins(item, pick) end
            local wins
            if bw ~= nil then
                wins = bw
            elseif (item.only ~= nil) ~= (pick.only ~= nil) then
                wins = item.only ~= nil
            elseif item.conjured ~= pick.conjured then
                wins = item.conjured -- free, and gone when you log out
            elseif item[field] ~= pick[field] then
                wins = item[field] > pick[field]
            elseif item.count ~= pick.count then
                wins = item.count < pick.count
            else
                wins = item.id < pick.id
            end
            if wins then pickIdx, pick = i, item end
        end
        if pick.count <= SMALL_STACK then return pickIdx end
        -- Within the same tier (buff, battleground, conjured), finish a small stack that's nearly as good to free a bag slot.
        local bestAmount, pickOnly, pickConjured = pick[field], pick.only ~= nil, pick.conjured
        local smallIdx, small = nil, nil
        for i = 1, #cand do
            local item = cand[i]
            if item[field] * 100 >= bestAmount * NEAR and item.count <= SMALL_STACK
                and (not checkBuff or buffWins(item, pick) == nil)
                and (item.only ~= nil) == pickOnly and item.conjured == pickConjured then
                if not small
                    or item.count < small.count
                    or item.count == small.count and item[field] > small[field]
                    or item.count == small.count and item[field] == small[field] and item.id < small.id then
                    smallIdx, small = i, item
                end
            end
        end
        return smallIdx or pickIdx
    end

    function inPriority(items, field, kind, full, preFiltered)
        local cand
        if preFiltered then
            cand = items
        else
            cand = {}
            for i = 1, #items do
                local item = items[i]
                if item[kind] and item[field] > 0 and not saved(item) then
                    cand[#cand + 1] = item
                end
            end
        end
        local n = #cand
        if n <= 1 then return cand end
        if kind ~= "meal" then
            sortField, sortFull = field, full
            table.sort(cand, compareNonMeal)
            return cand
        end
        local checkBuff = db.buffFood == "unfed"
        local order = {}
        while n > 1 do
            local pickIdx = pickBestMealIndex(cand, field, checkBuff)
            order[#order + 1] = cand[pickIdx]
            cand[pickIdx] = cand[n]
            cand[n] = nil
            n = n - 1
        end
        order[#order + 1] = cand[1]
        return order
    end
end

local checkAgain = false

-- The items for a fight in pressing order. One that's still on cooldown goes last until it's ready.
local function inOrder(first, second)
    if first and second then
        local wait = cooldownLeft(first)
        if wait > 0 and not checkAgain then
            checkAgain = true
            C_Timer.After(wait + 0.5, function()
                checkAgain = false
                queue()
            end)
        end
        if wait > 0 and cooldownLeft(second) == 0 then return second, first end
    end
    return first or second, first and second or nil
end

local function fightLine(first, second)
    if not first then return nil end
    if not second then return "/use [combat] item:" .. first.id end
    return ("/castsequence [combat] reset=combat item:%d, item:%d"):format(first.id, second.id)
end

local function restLine(item)
    return item and "/use [nocombat] item:" .. item.id or nil
end

local body
do
    local bodyLines = { "#showtooltip" }
    function body(...)
        local n = 1
        for i = 1, select("#", ...) do
            local line = select(i, ...)
            if line then
                n = n + 1
                bodyLines[n] = line
            end
        end
        return table.concat(bodyLines, "\n", 1, n)
    end
end

local stealthEatLines, warnStealth, clearStealth, onStealthCooldown
if HAS_HIDE then
    local hideInfo, catSlot, lastCast = {}, nil, {}
    local hideWaitAt, hideWaitId = nil, 0
    local HIDE_NAMES = { shadowmeld = "Shadowmeld", class = CLASS_HIDE }
    local CAT_FORM = "Cat Form"

    -- Cat Form's stance slot depends on which forms are learned (2 without Aquatic Form, 3 with it).
    local function catFormSlot()
        if catSlot ~= nil then return catSlot or nil end
        if not GetNumShapeshiftForms or not GetShapeshiftFormInfo or not C_Spell.GetSpellInfo then return nil end
        for i = 1, GetNumShapeshiftForms() do
            local _, _, _, spellID = GetShapeshiftFormInfo(i)
            local info = spellID and C_Spell.GetSpellInfo(spellID)
            if info and info.name == CAT_FORM then
                catSlot = i
                return i
            end
        end
        catSlot = false
        return nil
    end

    local function knownHide(key)
        local name = HIDE_NAMES[key]
        if not name or not C_Spell.GetSpellInfo or not C_SpellBook or not C_SpellBook.IsSpellKnown then return nil end
        local info = hideInfo[key] or C_Spell.GetSpellInfo(name)
        if not info then return nil end
        hideInfo[key] = info
        if not C_SpellBook.IsSpellKnown(info.spellID) then return nil end
        return info
    end

    local function preferredHide(priority)
        local first, second = "shadowmeld", "class"
        if priority == "class" then first, second = second, first end
        local info1 = knownHide(first)
        if info1 and spellCooldownLeft(info1.spellID) == 0 then return info1 end
        local info2 = knownHide(second)
        if info2 and spellCooldownLeft(info2.spellID) == 0 then return info2 end
        return info1 or info2
    end

    local function hideCastLines(priority)
        local shadow = HAS_SHADOWMELD and knownHide("shadowmeld") or nil
        local class = HAS_CLASS_HIDE and knownHide("class") or nil
        if not shadow and not class then return nil end

        if not IS_DRUID then
            local action = HAS_OVERLAP_HIDE and preferredHide(priority) or shadow or class
            return action and ("/cast [nocombat] !%s"):format(action.name) or nil
        end

        local slot = class and catFormSlot() or nil
        if not slot then
            return shadow and ("/cast [nocombat] !%s"):format(shadow.name) or nil
        end
        if not shadow then return ("/cast [nocombat,form:%d] !%s"):format(slot, class.name) end

        local catAction = preferredHide(priority)
        if catAction == shadow then return ("/cast [nocombat] !%s"):format(shadow.name) end
        local cat = ("/cast [nocombat,form:%d] !%s"):format(slot, class.name)
        if spellCooldownLeft(shadow.spellID) == 0 then
            return cat .. ("\n/cast [nocombat,noform:%d] !%s"):format(slot, shadow.name)
        end
        return cat
    end

    -- WoW doesn't fire SPELL_UPDATE_COOLDOWN when a cooldown finishes, so wake up once the soonest one is ready.
    local function scheduleHideCooldown()
        if not HAS_OVERLAP_HIDE then return end
        local soonest
        local sInfo = knownHide("shadowmeld")
        if sInfo then
            local wait = spellCooldownLeft(sInfo.spellID)
            if wait > 0 then soonest = wait end
        end
        local cInfo = knownHide("class")
        if cInfo then
            local wait = spellCooldownLeft(cInfo.spellID)
            if wait > 0 and (not soonest or wait < soonest) then soonest = wait end
        end
        if not soonest then return end
        local readyAt = GetTime() + soonest + 0.5
        if hideWaitAt and hideWaitAt <= readyAt then return end
        hideWaitAt, hideWaitId = readyAt, hideWaitId + 1
        local id = hideWaitId
        C_Timer.After(soonest + 0.5, function()
            if hideWaitId ~= id then return end
            hideWaitAt = nil
            if db and db.stealthEat then queue() end
        end)
    end

    function clearStealth()
        hideInfo, catSlot, lastCast = {}, nil, {}
    end

    -- Out-of-combat stealth lines for HP and MP (Canteen). Always ignore presses while stealthed so double-tapping won't break it.
    function stealthEatLines(hasFood, drink)
        local slot = drink and "drink" or "eat"
        if not hasFood or not db.stealthEat or not C_Spell.GetSpellInfo or not C_SpellBook then
            lastCast[slot] = false
            return nil, nil
        end
        local cast = hideCastLines(db.stealthPriority)
        lastCast[slot] = cast or false
        if not cast then return nil, nil end
        scheduleHideCooldown()
        local cond = IS_DRUID and not HAS_SHADOWMELD and knownHide("class") and catFormSlot()
            and ("nocombat,form:" .. catFormSlot() .. ",stealth") or "nocombat,stealth"
        return ("/canteen stealth\n/stopmacro [%s]"):format(cond), cast
    end

    function warnStealth()
        if InCombatLockdown() or not (IsStealthed and IsStealthed()) then return end
        local what
        local shadow = HAS_SHADOWMELD and knownHide("shadowmeld") or nil
        local class = HAS_CLASS_HIDE and knownHide("class") or nil
        if IS_DRUID and not HAS_SHADOWMELD then
            local slot = catFormSlot()
            if not slot or not GetShapeshiftForm or GetShapeshiftForm() ~= slot then return end
            what = "Prowl"
        elseif IS_DRUID and HAS_SHADOWMELD then
            local slot = catFormSlot()
            local inCat = slot and GetShapeshiftForm and GetShapeshiftForm() == slot
            what = inCat and class and shadow and "Prowl or Shadowmeld"
                or inCat and class and "Prowl"
                or shadow and "Shadowmeld"
                or "Prowl or Shadowmeld"
        elseif IS_ROGUE and HAS_SHADOWMELD then
            what = class and shadow and "Stealth or Shadowmeld" or class and "Stealth" or "Shadowmeld"
        elseif HAS_SHADOWMELD then
            what = "Shadowmeld"
        else
            what = "Stealth"
        end
        if UIErrorsFrame and UIErrorsFrame.AddMessage then
            UIErrorsFrame:AddMessage(("Canteen: ignored so %s won't break."):format(what), 1, 0.1, 0.1)
        end
    end

    function onStealthCooldown()
        if not HAS_OVERLAP_HIDE or not db or not db.stealthEat or InCombatLockdown() then return end
        if not lastCast.eat and not lastCast.drink then return end
        local nowCast = hideCastLines(db.stealthPriority)
        if lastCast.eat and nowCast ~= lastCast.eat or lastCast.drink and nowCast ~= lastCast.drink then
            queue()
        else
            scheduleHideCooldown()
        end
    end
end

-- What one button does. lines is what the window says about it: when, what kind of item, and the item or why not.
local makePart
do
    local function addPartLine(lines, when, kind, item, none, order)
        lines[#lines + 1] = { when = when, kind = kind, item = item, none = none, order = order }
    end

    function makePart(fight, meal, have, allowStealth, drink)
        local lines = { { when = "Out of combat:", kind = meal.kind, item = meal.item, none = meal.none, order = meal.order } }
        local first, second

        -- Healing and mana work the same way: something conjured, a potion, or one after the other.
        if fight ~= "none" then
            local healing = fight == "healing"
            local with = healing and db.healWith or IS_MAGE and db.manaWith or "potion"
            local wantConjured = with ~= "potion"
            local wantPotion = with ~= "stone" and with ~= "gem"

            local cKind = healing and "Healthstone" or "Mana gem"
            local cItem = wantConjured and (healing and have.stone or not healing and have.gem) or nil
            local cOrder = healing and have.stones or have.gems
            local cNone = healing and have.noneStone or have.noneGem

            local pKind = healing and "Healing potion" or "Mana potion"
            local pItem = wantPotion and (healing and have.potion or not healing and have.manaPotion) or nil
            local pOrder = healing and have.potions or have.manaPotions
            local pNone = healing and have.nonePotion or have.noneManaPotion

            first, second = inOrder(cItem, pItem)
            if first then
                local fromConj = first == cItem
                addPartLine(lines, "In combat:", fromConj and cKind or pKind, first, nil, fromConj and cOrder or pOrder)
            end
            if second then
                local fromConj = second == cItem
                addPartLine(lines, "Next press:", fromConj and cKind or pKind, second, nil, fromConj and cOrder or pOrder)
            end
            local missCount = 0
            if wantConjured and not cItem then
                missCount = missCount + 1
                addPartLine(lines, not first and "In combat:" or "", cKind, nil, cNone)
            end
            if wantPotion and not pItem then
                missCount = missCount + 1
                addPartLine(lines, not first and missCount == 1 and "In combat:" or "", pKind, nil, pNone)
            end
        else
            addPartLine(lines, "In combat:", nil, nil, "nothing")
        end

        local stop, hide
        if allowStealth and stealthEatLines then stop, hide = stealthEatLines(meal.item, drink) end
        return {
            lines = lines,
            icon = meal.item or first,
            body = body(stop, fightLine(first, second), restLine(meal.item), hide),
        }
    end
end

local LOW = { Food = "lowFood", Water = "lowWater", Bandages = "lowBandage", ["Healing potions"] = "lowHealing", ["Mana potions"] = "lowMana" }

local function recordLow(low, counts, kind, used, count, icon)
    if count > 0 then db.carried[kind] = icon end
    if used then counts[kind] = count end
    local setting = LOW[kind]
    if used and db[setting .. "On"] and count < db[setting] and db.carried[kind] then
        low[#low + 1] = { kind = kind, count = count, icon = icon or db.carried[kind] }
    end
end

-- What's running low, out of the kinds these buttons use, counting everything of that kind and not just the best.
-- Buff food only counts if it's eaten like any other, so your amounts don't jump around with the Well Fed buff.
-- Kinds you've never carried don't count as low. Second result: how many you have of each kind the buttons use.
local function findLow(items, usesMana)
    local fCount, fIcon, hCount, hIcon, wCount, wIcon, mCount, mIcon, bCount, bIcon = 0, nil, 0, nil, 0, nil, 0, nil, 0, nil
    local skipBuff = db.buffFood ~= "always"
    for i = 1, #items do
        local item = items[i]
        local count = item.count
        if item.meal then
            if not (item.buff and skipBuff) then
                if item.health > 0 then fCount, fIcon = fCount + count, fIcon or item.icon end
                if item.mana > 0 then wCount, wIcon = wCount + count, wIcon or item.icon end
            end
        elseif item.potion then
            if item.health > 0 then hCount, hIcon = hCount + count, hIcon or item.icon end
            if item.mana > 0 then mCount, mIcon = mCount + count, mIcon or item.icon end
        elseif item.bandage and item.health > 0 then
            bCount, bIcon = bCount + count, bIcon or item.icon
        end
    end
    local low, counts = {}, {}
    -- Health, mana, then bandages, like the settings window.
    recordLow(low, counts, "Food", true, fCount, fIcon)
    recordLow(low, counts, "Healing potions", db.eatFight == "healing" and db.healWith ~= "stone", hCount, hIcon)
    recordLow(low, counts, "Water", usesMana, wCount, wIcon)
    recordLow(low, counts, "Mana potions", usesMana and db.drinkFight == "mana" and not (IS_MAGE and db.manaWith == "gem"), mCount, mIcon)
    recordLow(low, counts, "Bandages", true, bCount, bIcon)
    return low, counts
end

local rapidRegen, makeBandage, onSpellCooldown
do
    local regenOnCD, regenWait, regenInfo = false, false, nil
    local STOP_CHANNEL = "/stopmacro [channeling]" -- stops re-presses from restarting a channel without turning #showtooltip into ?

    local function getRegenInfo()
        if not IS_TROLL or not C_Spell.GetSpellInfo then return nil end
        regenInfo = regenInfo or C_Spell.GetSpellInfo(RAPID_REGEN)
        return regenInfo
    end

    -- Troll racial: Rapid Regeneration acts like a free self-bandage on a 3-minute cooldown.
    -- Second result: whether it's on cooldown right now.
    function rapidRegen()
        if not db.rapidRegen or not C_SpellBook then return nil, false end
        local info = getRegenInfo()
        if not info or not C_SpellBook.IsSpellKnown(info.spellID) then return nil, false end
        local wait = spellCooldownLeft(info.spellID)
        regenOnCD = wait > 0
        if wait > 0 and not regenWait then
            regenWait = true
            C_Timer.After(wait + 0.5, function()
                regenWait = false
                queue()
            end)
        end
        return { id = info.spellID, name = info.name, icon = info.iconID, spell = true }, wait > 0
    end

    function onSpellCooldown()
        if not db or not db.rapidRegen or InCombatLockdown() then return end
        local info = getRegenInfo()
        if info and (spellCooldownLeft(info.spellID) > 0) ~= regenOnCD then queue() end
    end

    function makeBandage(wrap, bandages, regen, regenCD)
        if regen and (not regenCD or not wrap) then
            local friend = not regenCD and db.bandageOn == "friend" and wrap and "/use [@mouseover,help,nodead] item:" .. wrap.id or nil
            local selfLine = not regenCD and wrap and ("/castsequence [@player] reset=180 %s, item:%d"):format(regen.name, wrap.id)
                or "/cast " .. regen.name
            return {
                icon = regen,
                lines = {
                    { when = "Any time:", kind = "Racial", item = regen },
                    { when = "Next press:", kind = "Bandage", item = wrap, order = bandages, none = "none you can use" },
                },
                body = body(STOP_CHANNEL, friend, selfLine),
            }
        end
        local target = db.bandageOn == "friend" and "[@mouseover,help,nodead]" or ""
        return {
            icon = wrap,
            lines = { { when = "Any time:", kind = "Bandage", item = wrap, order = bandages, none = "none you can use" } },
            body = body(wrap and STOP_CHANNEL, wrap and "/use " .. target .. "[@player] item:" .. wrap.id),
        }
    end
end

local makePlan
do
    local NONE_IN_BAGS, TURNED_OFF = "none in your bags", "only ones you've turned off"

    function makePlan()
        local bag, maxHealth, maxMana = readBags()
        local usesMana = USES_MANA and maxMana > 0
        fed = db.buffFood ~= "unfed" or isWellFed()
        local items = {} -- without the ones you've turned off
        local stones, potions, gems, manaPotions, waters, foods, bandages = {}, {}, {}, {}, {}, {}, {}
        local skipMealH, skipMealM, skipPotH, skipPotM, skipStone, skipGem = false, false, false, false, false, false
        local hasSavedFood, hasSavedDrink = false, false
        for i = 1, #bag do
            local item = bag[i]
            if db.skipped[item.id] then
                if item.meal then
                    if item.health > 0 then skipMealH = true end
                    if item.mana > 0 then skipMealM = true end
                elseif item.potion then
                    if item.health > 0 then skipPotH = true end
                    if item.mana > 0 then skipPotM = true end
                elseif item.stone and item.health > 0 then
                    skipStone = true
                elseif item.gem and item.mana > 0 then
                    skipGem = true
                end
            else
                items[#items + 1] = item
                if item.meal then
                    if saved(item) then
                        if item.health > 0 then hasSavedFood = true end
                        if usesMana and item.mana > 0 then hasSavedDrink = true end
                    else
                        if item.health > 0 then foods[#foods + 1] = item end
                        if usesMana and item.mana > 0 then waters[#waters + 1] = item end
                    end
                elseif item.potion then
                    if item.health > 0 then potions[#potions + 1] = item end
                    if usesMana and item.mana > 0 then manaPotions[#manaPotions + 1] = item end
                elseif item.stone and item.health > 0 then
                    stones[#stones + 1] = item
                elseif usesMana and IS_MAGE and item.gem and item.mana > 0 then
                    gems[#gems + 1] = item
                elseif item.bandage and item.health > 0 then
                    bandages[#bandages + 1] = item
                end
            end
        end
        stones = inPriority(stones, "health", "stone", nil, true)
        potions = inPriority(potions, "health", "potion", maxHealth, true)
        if usesMana and IS_MAGE then gems = inPriority(gems, "mana", "gem", nil, true) end
        if usesMana then
            manaPotions = inPriority(manaPotions, "mana", "potion", maxMana, true)
            waters = inPriority(waters, "mana", "meal", nil, true)
        end
        foods = inPriority(foods, "health", "meal", nil, true)
        bandages = inPriority(bandages, "health", "bandage", nil, true)
        local have = {
            stone = stones[1], potion = potions[1], gem = gems[1], manaPotion = manaPotions[1],
            stones = stones, potions = potions, gems = gems, manaPotions = manaPotions,
            noneStone = skipStone and TURNED_OFF or NONE_IN_BAGS,
            nonePotion = skipPotH and TURNED_OFF or NONE_IN_BAGS,
            noneGem = skipGem and TURNED_OFF or NONE_IN_BAGS,
            noneManaPotion = skipPotM and TURNED_OFF or NONE_IN_BAGS,
        }
        local water = { kind = "Water", order = waters, item = waters[1],
            none = hasSavedDrink and "only buff drinks, so they're skipped" or (skipMealM and TURNED_OFF or NONE_IN_BAGS) }
        local food = { kind = "Food", order = foods, item = foods[1],
            none = hasSavedFood and "only buff food, so it's skipped" or (skipMealH and TURNED_OFF or NONE_IN_BAGS) }

        local regen, regenCD = rapidRegen()
        local low, counts = findLow(items, usesMana)
        return {
            bag = bag,
            low = low,
            counts = counts,
            health = makePart(db.eatFight, food, have, true),
            mana = USES_MANA and makePart(db.drinkFight, water, have, true, true) or nil,
            bandage = makeBandage(bandages[1], bandages, regen, regenCD),
        }
    end
end

-- Writing the macros ---------------------------------------------------------------------------

local warned

-- Returns whether the macro changed.
local function writeMacro(key, text)
    local name = MACROS[key]
    local index = GetMacroIndexByName(name)
    local old = 0
    if index == 0 then
        for _, prior in ipairs(OLD_MACROS[key]) do
            old = GetMacroIndexByName(prior)
            if old > 0 then break end
        end
    end
    if old > 0 then -- renamed, so it keeps its place on your bars
        EditMacro(old, name, ICON, text)
        return true
    elseif index == 0 then
        if GetNumMacros() >= MAX_GENERAL_MACROS then
            if not warned then say("your General macros are full. Delete one, then type /reload.") end
            warned = true
        else
            CreateMacro(name, ICON, text)
            return true
        end
    elseif select(3, GetMacroInfo(index)) ~= text then
        EditMacro(index, name, ICON, text)
        return true
    end
    return false
end

do
    local queued = false
    local macroChanged = {}

    -- Skipped in combat, because the end of every fight asks for an update.
    local function update()
        queued = false
        if not db or InCombatLockdown() then return end
        if MacroFrame and MacroFrame:IsShown() then -- it would overwrite the change when it closes
            queued = true
            C_Timer.After(2, update)
            return
        end
        plan = makePlan()
        macroChanged.health, macroChanged.mana, macroChanged.bandage = false, false, false
        for key in pairs(MACROS) do macroChanged[key] = writeMacro(key, plan[key].body) end
        if byYou and (macroChanged.health or macroChanged.mana or macroChanged.bandage) then PlaySound(SOUNDKIT.IG_ABILITY_ICON_DROP) end
        byYou = false
        shine()
        refreshWindow()
        if clicked then
            local anyChanged = false
            for key in pairs(MACROS) do
                if macroChanged[key] then
                    anyChanged = true
                    showUpdated(key, true)
                elseif key == clicked then
                    showUpdated(key, false)
                end
            end
            if clicked == "both" and not anyChanged then
                showUpdated("health", false)
                if USES_MANA then showUpdated("mana", false) end
            end
            clicked = nil
        end
        if db.isNew then -- opens by itself once, so the first step is easy to find
            db.isNew = nil
            if not window or not window:IsShown() then toggleWindow() end
        end
        remindIfNew()
    end

    function queue(delay)
        if queued or InCombatLockdown() then return end
        queued = true
        C_Timer.After(delay or 0.3, update)
    end
end

local function inTown()
    if not IsResting() then return false end
    if InCombatLockdown() or (C_Secrets and C_Secrets.ShouldAurasBeSecret()) then return true end
    if C_UnitAuras then
        -- Cozy Sleeping Bag grants IsResting() out in the world via its "Resting" aura (1331671 in Forever).
        if C_UnitAuras.GetPlayerAuraBySpellID and C_UnitAuras.GetPlayerAuraBySpellID(1331671) then return false end
        if C_UnitAuras.GetAuraDataBySpellName and C_UnitAuras.GetAuraDataBySpellName("player", "Resting", "HELPFUL") then return false end
    end
    return true
end

-- Low supplies reminder ------------------------------------------------------------------------

local remind, resetBanner, hideTest, toggleTest
do
    local SHOW_FOR, FADE_FOR = 10, 1 -- seconds

    local banner
    local lastShown = -math.huge
    local dismissed = false -- clicked away, so no progress until your next visit to town

    local function stopFade()
        banner.fade:Stop()
        banner:SetAlpha(1)
    end

    local function hideSoon()
        if banner.test then return end -- stays until you're done placing it
        lastShown = GetTime()
        local shownAt = lastShown
        C_Timer.After(SHOW_FOR, function()
            if lastShown == shownAt and banner:IsShown() and not banner.moving and not banner.test then banner.fade:Play() end
        end)
    end

    local FIRST_AID = 129 -- the game's number for the profession

    local function hasFirstAid(...)
        for i = 1, select("#", ...) do
            local index = select(i, ...)
            if index and select(7, GetProfessionInfo(index)) == FIRST_AID then return true end
        end
        return false
    end

    local function knowsFirstAid()
        return hasFirstAid(GetProfessions())
    end

    local function bannerTip(frame, title, getLines)
        frame:SetScript("OnEnter", function(self)
            if db.fewerTips then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title)
            for _, line in ipairs(getLines and getLines() or {}) do GameTooltip:AddLine(line, 1, 1, 1) end
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    -- Lights up the bandages when you point at them. Clicks go through to the banner, so dragging still works there.
    local function buildBandages()
        local spot = CreateFrame("Frame", nil, banner)
        local light = spot:CreateTexture(nil, "HIGHLIGHT")
        light:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        light:SetBlendMode("ADD")
        light:SetAllPoints()
        bannerTip(spot, "Click to open First Aid")
        spot:SetMouseMotionEnabled(true)
        spot:SetMouseClickEnabled(false)
        return spot
    end

    local function buildBanner()
        banner = CreateFrame("Button", "CanteenReminder", UIParent, "TooltipBackdropTemplate")
        local spot = db.bannerSpot
        if spot then
            banner:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
        else
            banner:SetPoint("TOP", 0, -80)
        end
        banner:SetFrameStrata("HIGH")
        banner.title = banner:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        banner.title:SetPoint("TOP", 0, -12)
        banner.rows = {}
        bannerTip(banner, "Low on supplies", function()
            return { "Click to dismiss", "Right-click for settings", "Drag to move" }
        end)
        banner.bandages = buildBandages()
        banner:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        banner:SetScript("OnClick", function(_, mouseButton)
            if mouseButton == "RightButton" then
                local open = CanteenFrame and CanteenFrame:IsShown()
                openRestocking()
                if open then return end -- so a test banner stays up
            elseif banner.bandages:IsShown() and banner.bandages:IsMouseOver() and not InCombatLockdown() then
                C_TradeSkillUI.OpenTradeSkill(FIRST_AID)
                stopFade()
                return hideSoon() -- stays up, so you can watch the count
            end
            if not banner.test then dismissed = true end
            banner:Hide()
        end)
        banner.fade = banner:CreateAnimationGroup()
        banner.fade:SetToFinalAlpha(true)
        local fade = banner.fade:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
        fade:SetDuration(FADE_FOR)
        banner.fade:SetScript("OnFinished", function() banner:Hide() end)

        banner:SetMovable(true)
        banner:SetClampedToScreen(true)
        banner:RegisterForDrag("LeftButton")
        banner:SetScript("OnDragStart", function()
            banner.moving = true
            stopFade()
            banner:StartMoving()
        end)
        banner:SetScript("OnDragStop", function()
            if not banner.moving then return end
            banner.moving = false
            banner:StopMovingOrSizing()
            banner:SetUserPlaced(false) -- Canteen remembers the spot itself
            local point, _, onScreen, x, y = banner:GetPoint()
            db.bannerSpot = { point, onScreen, x, y }
            hideSoon()
        end)
    end

    local ROW, ICON = 22, 18

    local function buildRow(i)
        local row = CreateFrame("Frame", nil, banner)
        row:SetPoint("TOP", banner.title, "BOTTOM", 0, -8 - (i - 1) * ROW)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ICON, ICON)
        row.icon:SetPoint("LEFT")
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.count:SetPoint("RIGHT")
        return row
    end

    -- A row for each kind, with the counts lined up on the right.
    local function fillBanner(list)
        local name, count = 0, 0 -- the widest of each
        banner.bandages:Hide()
        for i, low in ipairs(list) do
            local row = banner.rows[i] or buildRow(i)
            banner.rows[i] = row
            row.icon:SetTexture(low.icon)
            row.name:SetText(low.kind)
            row.count:SetText(low.count .. "/" .. (low.goal or db[LOW[low.kind] ]))
            name, count = math.max(name, row.name:GetStringWidth()), math.max(count, row.count:GetStringWidth())
            if low.kind == "Bandages" and knowsFirstAid() then
                banner.bandages:SetPoint("TOPLEFT", row, "TOPLEFT", -8, 0)
                banner.bandages:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 8, 0)
                banner.bandages:Show()
            end
        end
        local width = ICON + 8 + name + 24 + count
        for i, row in ipairs(banner.rows) do
            row:SetSize(width, ROW)
            row:SetShown(i <= #list)
        end
        banner:SetSize(math.max(width, banner.title:GetStringWidth()) + 32, #list * ROW + 48)
    end

    local function showBanner(list, test)
        if not banner then buildBanner() end
        stopFade()
        banner.test = test
        banner.title:SetText("Low on supplies")
        fillBanner(list)
        banner:Show()
        hideSoon()
    end

    -- Shows what's low, unless the banner was up in the last "wait" seconds. Returns whether it showed.
    function remind(wait)
        if InCombatLockdown() or GetTime() - lastShown < wait then return false end
        if not plan.low or #plan.low == 0 then return false end
        showBanner(plan.low)
        return true
    end

    function resetBanner() dismissed = false end

    local SAMPLE = {
        { kind = "Food", count = 3, goal = 20, icon = "Interface\\Icons\\INV_Misc_Food_15" },
        USES_MANA and { kind = "Water", count = 2, goal = 20, icon = "Interface\\Icons\\INV_Drink_07" }
            or { kind = "Bandages", count = 2, goal = 10, icon = "Interface\\Icons\\INV_Misc_Bandage_12" },
    }

    -- What the banner lists: in town, everything you could top up. Out in the world, only what it told you about.
    local function toShow()
        if inTown() or not db.lowBanner then return plan.low end
        local list = {}
        for _, low in ipairs(plan.low) do
            if db.told[low.kind] then list[#list + 1] = low end
        end
        return list
    end

    -- Out in the world: once for each kind, when you're under half of what you like to carry. Then it's quiet about that kind
    -- until you've restocked all the way. db.told remembers that, so logging in doesn't bring it up again.
    -- Getting more isn't news, but in town, or with the banner up, it shows how far along you are.
    -- A banner that's already up keeps its counts right, and goes away once you're not low.
    local before = {} -- how many you had last time
    function remindIfNew()
        if plan.bag.loading then return end -- not everything is counted yet
        local fromBags = bagDirty
        bagDirty = false
        if type(db.told) ~= "table" or not db.lowBanner then db.told = {} end
        local told, short, new, restocking = db.told, {}, false, false
        for _, low in ipairs(plan.low) do
            short[low.kind] = true
            local more = low.count > (before[low.kind] or low.count)
            restocking = restocking or more
            if db.lowBanner and not told[low.kind] and low.count < db[LOW[low.kind] ] / 2 then
                told[low.kind] = true
                new = new or fromBags and not more
            end
        end
        for kind in pairs(told) do
            if not short[kind] then told[kind] = nil end -- restocked, so it can tell you again
        end
        before = plan.counts
        if #plan.low == 0 then dismissed = false end
        local up = banner and banner:IsShown()
        local testing = up and banner.test
        restocking = restocking and fromBags and (inTown() or up) and db.lowBanner and not dismissed and not testing
        local list = testing and plan.low or toShow()
        if #list > 0 and (new or restocking) then
            showBanner(list)
        elseif up then
            if #list == 0 and testing then list = SAMPLE end
            if #list > 0 then fillBanner(list) else banner:Hide() end
        end
    end

    function hideTest()
        if banner and banner.test then banner:Hide() end
    end

    -- Looks just like the real one: what you're low on now, or a sample if that's nothing.
    function toggleTest()
        if banner and banner.test and banner:IsShown() then return hideTest() end
        showBanner(plan.low and #plan.low > 0 and plan.low or SAMPLE, true)
    end
end

-- What a line says, for the window and the action bar.
local function lineText(line, hideCount)
    return (line.kind and "|cffffd100" .. line.kind .. ":|r  " or "") .. (line.item
        and ((hideCount or not line.item.count) and line.item.name or ("%s (%d)"):format(line.item.name, line.item.count))
        or "|cff808080" .. line.none .. "|r")
end

local GOLD, DIM_GOLD = "|cffffd100", "|cffb39200" -- for buffs, like the glow on your bar

-- What you get from an item: how much it restores, and its buff (if any). Some food gives both health and mana.
local function formatRestore(amount, kind)
    return ("%s %s"):format(BreakUpLargeNumbers(math.floor(amount)), kind)
end

local function reasonParts(item, field)
    local other = field == "health" and "mana" or "health"
    local text = formatRestore(item[field], field) .. (item[other] > 0 and ", " .. formatRestore(item[other], other) or "")
    if not item.buff then return text, nil end
    return text, item.bonusText ~= "" and item.bonusText or item.fed and "Well Fed" or "plus a buff"
end

local function reasonFor(item, field, buffColor)
    local text, buff = reasonParts(item, field)
    if not buff then return text end
    return text .. "  " .. (buffColor and buffColor .. buff .. "|r" or buff)
end

-- Everything of one kind you're carrying, in the order it gets used.
-- Counts are from before the fight, so they're left out during one.
local function addOrder(tooltip, line)
    local kind = line.kind:lower()
    local field = (kind == "water" or kind:find("mana", 1, true)) and "mana" or "health"
    for i, item in ipairs(line.order) do
        local shade = i == 1 and 1 or 0.7
        local count = InCombatLockdown() and "" or (" (%d)"):format(item.count)
        tooltip:AddDoubleLine(("%d.  |T%s:16|t %s%s"):format(i, item.icon, item.name, count),
            reasonFor(item, field, i == 1 and GOLD or DIM_GOLD), shade, shade, shade, shade, shade, shade)
    end
end

-- The order for everything a button uses.
local function addWholeOrder(tooltip, part)
    for _, line in ipairs(part.lines) do
        local when = line.when ~= "" and line.when .. "  " or ""
        if line.item and line.order then
            tooltip:AddLine(when .. line.kind, 1, 0.82, 0)
            addOrder(tooltip, line)
        else
            tooltip:AddLine(when .. lineText(line, InCombatLockdown()), 1, 0.82, 0)
        end
    end
end

-- Action bar tooltips --------------------------------------------------------------------------

hooksecurefunc(GameTooltip, "SetAction", function(tooltip, slot)
    if not plan.health or not slot then return end
    local kind = GetActionInfo(slot)
    if hidden(kind) or kind ~= "macro" then return end
    local name = GetActionText(slot)
    if hidden(name) then return end
    for key, macro in pairs(MACROS) do
        if name == macro then
            tooltip:AddLine(" ")
            addWholeOrder(tooltip, plan[key])
            tooltip:Show()
        end
    end
end)

-- Window ---------------------------------------------------------------------------------------

-- What's in the window: tabs of sections, with one setting on each row. A setting has choices, a check or a number.
-- Choices are { text, what it sets, tooltip }. One with "needs" is grayed out until that's true.
-- The numbers are in columns: health, mana and bandages.
local toggleOrder, hideOrder, refreshOrder

local TABS = { "Buttons", "Restocking", "Don't Use" }

local SECTIONS
do
    local HEAL_CHOICES = {
        { "Healthstone, then potion", { eatFight = "healing", healWith = "stone-potion" }, "The first press uses your healthstone and the next uses a healing potion, "
            .. "or whichever you have. Picks the strongest potion that doesn't restore more than your max health." },
        { "Healthstone only", { eatFight = "healing", healWith = "stone" }, "Never uses your healing potions." },
        { "Nothing", { eatFight = "none" }, "This button only eats. Pressing it in combat does nothing." },
    }

    local MANA_CHOICES = IS_MAGE and {
        { "Mana gem, then potion", { drinkFight = "mana", manaWith = "gem-potion" }, "The first press uses a mana gem and the next uses a mana potion, "
            .. "or whichever you have. Picks the strongest potion that doesn't restore more than your max mana." },
        { "Mana gem only", { drinkFight = "mana", manaWith = "gem" }, "Never uses your mana potions." },
    } or {
        { "Mana potion", { drinkFight = "mana" }, "Picks the strongest mana potion that doesn't restore more than your max mana." },
    }
    MANA_CHOICES[#MANA_CHOICES + 1] = { "Nothing", { drinkFight = "none" }, "This button only drinks. Pressing it in combat does nothing." }

    local function bannerOn() return db.lowBanner end

    local AMOUNT_TIP = "Counts everything of that kind in your bags, not just the best. Uncheck it if you don't need reminders about these."

    -- For the (i) icons: the order things get used in.
    local MOVES_ON = "\n\nWhen one runs out, the button moves on to the next. In combat, that waits until combat ends."

    local function potionOrder(kind, what)
        return ("\n\n%s: the strongest goes first, but any that restore more than your full %s go last."):format(kind, what)
    end

    -- Only mentioned while you're in a battleground.
    local function mealOrder(kind)
        local there = select(2, GetInstanceInfo()) == "pvp"
        return there and "battleground " .. kind .. " goes first, then conjured" or "conjured goes first"
    end

    local SMALL_NOTE = " A small stack (5 or fewer) within 15% of the best goes first, to free a bag slot."

    local function stealthOrder(drink)
        if not HAS_HIDE or not db.stealthEat then return "" end
        local resting = drink and "Drinking" or "Eating"
        if not HAS_SHADOWMELD then
            return IS_DRUID
                and ("\n\nIn Cat Form, %s also casts Prowl, and presses while prowling do nothing."):format(resting:lower())
                or ("\n\n%s also casts Stealth, and presses while stealthed do nothing."):format(resting)
        end
        if not HAS_CLASS_HIDE then
            return ("\n\n%s also casts Shadowmeld, and presses while stealthed do nothing."):format(resting)
        end
        local first = db.stealthPriority == "class" and CLASS_HIDE or "Shadowmeld"
        return IS_DRUID
            and ("\n\nIn Cat Form, %s tries %s first. Outside Cat Form it uses Shadowmeld. Presses while stealthed do nothing."):format(resting:lower(), first)
            or ("\n\n%s tries %s first, then the other stealth ability if it is on cooldown. Presses while stealthed do nothing."):format(resting, first)
    end

    local function healthOrder()
        return "Food: " .. (db.buffFood == "unfed" and "until you're Well Fed, food that gives you that buff goes first, by your buff order. After that, " or "") .. mealOrder("food") .. ", then whatever restores the most health." .. SMALL_NOTE
            .. (db.eatFight == "healing" and db.healWith ~= "stone" and potionOrder("Healing potions", "health") or "") .. stealthOrder(false) .. MOVES_ON
    end

    local function manaOrder()
        return "Water: " .. (db.buffFood == "unfed" and "until you're Well Fed, drinks that give you a buff go first, by your buff order. After that, " or "") .. mealOrder("water") .. ", then whatever restores the most mana." .. SMALL_NOTE
            .. (db.drinkFight == "mana" and not (IS_MAGE and db.manaWith == "gem") and potionOrder("Mana potions", "mana") or "") .. stealthOrder(true) .. MOVES_ON
    end

    local function bandageOrder()
        return (IS_TROLL and db.rapidRegen and "Rapid Regeneration goes first when it's ready, then your strongest bandage."
            or "Bandages: the strongest goes first.") .. " Pressing again while it's healing doesn't restart it." .. MOVES_ON
    end

    local function hideChoices()
        local meal = USES_MANA and "food or water" or "food"
        local choices = { { "Off", { stealthEat = false }, ("Uses %s normally. Your stealth %s ready for something else."):format(meal, HAS_OVERLAP_HIDE and "abilities stay" or "ability stays") } }
        if HAS_SHADOWMELD then
            choices[#choices + 1] = {
                HAS_OVERLAP_HIDE and ("Shadowmeld, then " .. CLASS_HIDE) or "Shadowmeld",
                HAS_OVERLAP_HIDE and { stealthEat = true, stealthPriority = "shadowmeld" } or { stealthEat = true },
                ("Uses %s, then casts Shadowmeld on the same press."):format(meal)
                    .. (HAS_OVERLAP_HIDE and (" Keeps %s ready for moving or combat, and uses it as a fallback when Shadowmeld is on cooldown."):format(CLASS_HIDE) or ""),
            }
        end
        if HAS_CLASS_HIDE then
            choices[#choices + 1] = {
                HAS_OVERLAP_HIDE and (CLASS_HIDE .. ", then Shadowmeld") or CLASS_HIDE,
                HAS_OVERLAP_HIDE and { stealthEat = true, stealthPriority = "class" } or { stealthEat = true },
                IS_DRUID and ("In Cat Form, uses %s, then casts Prowl on the same press. "):format(meal)
                        .. (HAS_SHADOWMELD and "Other forms use Shadowmeld." or "Other forms eat or drink normally.")
                    or ("Uses %s, then casts Stealth on the same press."):format(meal),
            }
            if HAS_OVERLAP_HIDE then
                choices[#choices][3] = choices[#choices][3]
                    .. " Shadowmeld is the fallback when " .. CLASS_HIDE .. " is on cooldown."
            end
        end
        return choices
    end

    local HIDE_TIP
    if HAS_HIDE then
        local action = USES_MANA and "eat or drink" or "eat"
        local after = USES_MANA and "eating or drinking" or "eating"
        local spell = HAS_SHADOWMELD and "Shadowmeld" or CLASS_HIDE
        HIDE_TIP = HAS_OVERLAP_HIDE
            and ("Off: " .. action .. " normally.\n\nShadowmeld or " .. CLASS_HIDE
                .. ": choose which Canteen tries after " .. after .. ". The other is the fallback when available."
                .. "\n\nPressing again while stealthed does nothing.")
            or ("Off: " .. action .. " normally.\n\n" .. spell
                .. ": " .. action .. ", then cast " .. spell .. ".\n\nPressing again while stealthed does nothing.")
    end

    local BUFF_SETTING = {
        text = USES_MANA and "Buff items:" or "Eat buff food:",
        tip = USES_MANA
            and "Food and drinks that also make you Well Fed or give you a stat buff, such as Blessed Sunfruit Juice or Root Tea."
            or "Buff food is food that also makes you Well Fed or gives you another bonus.",
        choices = USES_MANA and {
            { "Never", { buffFood = "never" }, "Only uses plain food and water and leaves your buff food and drinks alone." },
            { "When I'm not Well Fed", { buffFood = "unfed" }, "Uses buff food and drinks first until you have a Well Fed or stat buff, then goes back to plain food and water.\n\n"
                .. "In the buff's last 30 seconds, buff items are next again, and your bar buttons shine when they are.\n\n"
                .. "Items with other bonuses are still left alone." },
            { "Any time", { buffFood = "always" }, "Treats buff food and drinks like plain food and water. Conjured items still go first, then whatever restores the most." },
        } or {
            { "Never", { buffFood = "never" }, "Only eats plain food and leaves your buff food alone." },
            { "When I'm not Well Fed", { buffFood = "unfed" }, "Eats food that gives you a Well Fed or stat buff first, then goes back to plain food once you have one.\n\n"
                .. "In the buff's last 30 seconds, buff food is next again, and the button on your bar shines when it is.\n\n"
                .. "Food with other bonuses is still left alone." },
            { "Any time", { buffFood = "always" }, "Treats buff food like plain food. Conjured food still goes first, then whatever restores the most health." },
        },
        button = {
            "Buff order",
            function() toggleOrder() end,
            "Opens the list of buffs so you can pick a role or drag them into the order you want.\n\n"
                .. "Canteen goes down the list until it finds one you have " .. (USES_MANA and "food or a drink" or "food") .. " for. If two give the same buff, the bigger one goes first.\n\n"
                .. (USES_MANA and "Food or drinks are skipped if you don't want any of their buffs." or "Food is skipped if you don't want any of its buffs."),
            when = function() return db.buffFood == "unfed" end,
        },
    }

    SECTIONS = {}
    local function addSection(section) SECTIONS[#SECTIONS + 1] = section end
    local healthSection = { tab = 1, title = "Health", macro = "health", order = healthOrder }
    if not USES_MANA then healthSection[#healthSection + 1] = BUFF_SETTING end
    healthSection[#healthSection + 1] = {
        text = "Use in combat:", choices = HEAL_CHOICES,
        tip = "Each press uses one item. The healthstone goes first because it's free and has its own cooldown, so your potion stays ready. "
            .. "If it's still on cooldown when combat starts, the potion goes first.",
    }
    if not USES_MANA and HAS_HIDE then
        healthSection[#healthSection + 1] = {
            text = "Eat and stealth:", choices = hideChoices(),
            tip = HIDE_TIP,
        }
    end
    addSection(healthSection)
    if USES_MANA then
        addSection({
            tab = 1, title = "Mana", macro = "mana", order = manaOrder,
            {
                text = "Use in combat:", choices = MANA_CHOICES,
                tip = IS_MAGE and "Each press uses one item. The mana gem goes first because it's free and has its own cooldown, so your potion stays ready. "
                    .. "If it's still on cooldown when combat starts, the potion goes first." or "Mana and healing potions share a cooldown.",
            },
        })
        addSection({
            tab = 1, title = "Eating and drinking", affects = "both",
            tip = "Settings that apply to both food on Health and water on Mana.\n\n"
                .. "Buff food and drinks share the same buff slot, so one setting controls both. Click an item in Don't Use if you want to skip just that one.",
            BUFF_SETTING,
            HAS_HIDE and {
                text = "Stealth:", choices = hideChoices(),
                tip = HIDE_TIP,
            } or nil,
        })
    end
    addSection({
        tab = 1, title = "Bandage", macro = "bandage",
        order = bandageOrder,
        {
            text = "Use on:", tip = "Moving or taking damage stops a bandage. After one, that person can't be bandaged again for a minute.",
            choices = {
                { "Me", { bandageOn = "me" }, "Always bandages you, whoever you're targeting." },
                { "Friend under mouse", { bandageOn = "friend" }, "Bandages the friend your mouse is over. If it isn't over one, it bandages you." },
            },
        },
        IS_TROLL and {
            text = "Racial:", check = "rapidRegen", label = "Use Rapid Regeneration first",
            tip = "Uses your Troll racial Rapid Regeneration before a bandage when it's ready, since it's free. When Use on is set to Friend under mouse, hovering a friend still bandages them.",
        } or nil,
    })
    addSection({
        tab = 2, title = "Low supplies banner",
        tip = "Shows a banner on your screen when you're running low on "
            .. (USES_MANA and "food, water, potions or bandages" or "food, potions or bandages") .. ", so you know to restock.\n\n"
            .. "It only counts what your buttons use, and things you've carried before. Click the bandages on it to open First Aid.",
        {
            text = "Show when I'm low", check = "lowBanner",
            tip = "In town, it lists what you could restock. Anywhere else, it shows once when you're under half of what you like to carry, "
                .. "then leaves you alone until you've fully restocked. It never shows in combat.",
            button = { "Test banner", toggleTest, "Shows the banner as it will look, so you can drag it where you want it. This one stays until you click it, "
                .. "press this again or close this window." },
        },
    })
    local carry = {
        tab = 2, title = "How many I like to carry",
        columns = USES_MANA and { { "Health", "health" }, { "Mana", "mana" }, { "Bandage", "bandage" } }
            or { { "Health", "health" }, { "Bandage", "bandage" } },
        tip = "In town, the banner helps you get back up to these. Anywhere else, it waits until you're under half.",
        { text = "Food", number = "lowFood", column = 1, needs = bannerOn, tip = AMOUNT_TIP },
        { text = "Healing potions", number = "lowHealing", column = 1, needs = bannerOn, tip = AMOUNT_TIP },
    }
    if USES_MANA then
        carry[#carry + 1] = { text = "Water", number = "lowWater", column = 2, needs = bannerOn, tip = AMOUNT_TIP }
        carry[#carry + 1] = { text = "Mana potions", number = "lowMana", column = 2, needs = bannerOn, tip = AMOUNT_TIP }
    end
    carry[#carry + 1] = { text = "Bandages", number = "lowBandage", column = USES_MANA and 3 or 2, needs = bannerOn, tip = AMOUNT_TIP }
    addSection(carry)
    addSection({
        tab = 3, title = "Don't Use",
        tip = "Everything you're carrying that your buttons can use. Click one to turn it off, and they'll leave it alone.\n\n"
            .. "It stays off even if you run out and get more later, until you click it again.",
    })
end

-- Everything lines up on these: icons, labels, what they're set to, and the buttons on the right.
local WIDTH, HEIGHT, LINE, SETTING = 555, (USES_MANA and 494 or 336) + (IS_TROLL and (IS_MAGE and 46 or 26) or 0)
    + (HAS_HIDE and 26 or 0), 20, 26 -- the last two: a line of text, and a row with a setting
local ICON_X, LABEL_X, CONTROL_X, SIDE_X, SIDE_WIDTH = 20, 68, 190, 405, 130
local FOOTER = 20 -- the middle of the bottom row, from the bottom
local COLUMNS = USES_MANA
    and { { LABEL_X, 114 }, { 240, 104 }, { SIDE_X, 84 } }
    or { { LABEL_X, 114 }, { 240, 84 } } -- where each starts, and how far in its boxes are
local MOST_LINES = 3

local GLOW_SIZE = 1.75 -- the edge picture is this much bigger than the button it goes around
local newGlow, glow, onBars, setNote, keyText
do
    -- The action bars: first slot, key name and button name. The main bar has a page for each form.
    local BARS = {
        { 1, "ACTIONBUTTON", "ActionButton" }, { 73, "ACTIONBUTTON", "ActionButton" }, { 85, "ACTIONBUTTON", "ActionButton" },
        { 97, "ACTIONBUTTON", "ActionButton" }, { 109, "ACTIONBUTTON", "ActionButton" },
        { 61, "MULTIACTIONBAR1BUTTON", "MultiBarBottomLeftButton" }, { 49, "MULTIACTIONBAR2BUTTON", "MultiBarBottomRightButton" },
        { 25, "MULTIACTIONBAR3BUTTON", "MultiBarRightButton" }, { 37, "MULTIACTIONBAR4BUTTON", "MultiBarLeftButton" },
        { 145, "MULTIACTIONBAR5BUTTON", "MultiBar5Button" }, { 157, "MULTIACTIONBAR6BUTTON", "MultiBar6Button" },
        { 169, "MULTIACTIONBAR7BUTTON", "MultiBar7Button" },
    }

    -- A colored edge around a button that fades between two strengths.
    function newGlow(parent, button, color, faint, strong, seconds)
        local frame = CreateFrame("Frame", nil, parent)
        frame:SetPoint("CENTER", button, "CENTER")
        local border = frame:CreateTexture(nil, "OVERLAY")
        border:SetAllPoints()
        border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        border:SetBlendMode("ADD")
        border:SetVertexColor(color[1], color[2], color[3])
        frame.pulse = frame:CreateAnimationGroup()
        frame.pulse:SetLooping("BOUNCE")
        local fade = frame.pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(strong)
        fade:SetToAlpha(faint)
        fade:SetDuration(seconds)
        return frame
    end

    local glows = {}

    local function glowParent(button)
        local ok, parent = pcall(button.GetParent, button)
        return ok and parent or UIParent
    end

    local function fitGlow(frame, button)
        local size = button:GetWidth() * button:GetEffectiveScale() / frame:GetEffectiveScale() * GLOW_SIZE
        frame:SetSize(size, size)
    end

    -- A green glow over a bar button for a couple of seconds. It sits on top and never touches the button itself.
    function glow(button)
        local frame = glows[button]
        if not frame then
            frame = newGlow(glowParent(button), button, { 0.2, 1, 0.2 }, 0.2, 1, 0.35)
            frame:SetFrameStrata("HIGH")
            glows[button] = frame
        end
        fitGlow(frame, button)
        frame:Show()
        frame.pulse:Play()
        frame.lit = (frame.lit or 0) + 1
        local lit = frame.lit
        C_Timer.After(2.5, function()
            if frame.lit == lit then
                frame.pulse:Stop()
                frame:Hide()
            end
        end)
    end

    -- Whether the macro is on any bar. light is called with each of its buttons that you can see.
    function onBars(name, light)
        local found = false
        for _, bar in ipairs(BARS) do
            for i = 0, 11 do
                local slot = bar[1] + i
                if GetActionInfo(slot) == "macro" and GetActionText(slot) == name then
                    found = true
                    local button = _G[bar[3] .. (i + 1)]
                    if light and button and button:IsVisible() and (bar[3] ~= "ActionButton" or button.action == slot) then light(button) end
                end
            end
        end
        return found
    end

    local shining = {} -- a frame for each button that has needed one
    local shiningOn = {}
    local anyShining = false

    local function lightShine(button)
        local frame = shining[button]
        if not frame then
            frame = newGlow(glowParent(button), button, { 1, 0.82, 0.2 }, 0.25, 1, 0.8)
            shining[button] = frame
        end
        shiningOn[button] = true
        fitGlow(frame, button)
        frame:SetFrameStrata(button:GetFrameStrata()) -- so your bags still go over it
        frame:SetFrameLevel(button:GetFrameLevel() + 10)
        if not frame.on then
            frame.on = true
            frame:Show()
            frame.pulse:Play()
        end
        anyShining = true
    end

    -- A soft gold glow on the health or mana button for as long as a buff food or drink is what it uses next.
    -- Like the green one, it never touches the button itself. off: a fight is starting.
    function shine(off)
        local food = plan.health and plan.health.lines[1].item
        local drink = USES_MANA and plan.mana and plan.mana.lines[1].item
        local active = db.buffFood == "unfed" and not off and not InCombatLockdown()
        local wantFood = active and food and food.fed
        local wantDrink = active and drink and drink.fed
        if not wantFood and not wantDrink and not anyShining then return end
        for button in pairs(shiningOn) do shiningOn[button] = nil end
        anyShining = false
        if wantFood then onBars(MACROS.health, lightShine) end
        if wantDrink then onBars(MACROS.mana, lightShine) end
        for button, frame in pairs(shining) do
            if frame.on and not shiningOn[button] then
                frame.on = false
                frame.pulse:Stop()
                frame:Hide()
            end
        end
    end

    -- A short note beside a section's title. It stays, or fades out after a moment.
    function setNote(macro, message, fades)
        if not onBars(MACROS[macro]) then message = "" end -- it says so there instead
        for _, section in ipairs(window and window.sections or {}) do
            if section.macro == macro then
                section.fade:Stop()
                section.noteFrame:SetAlpha(1)
                section.note:SetText(message)
                section.fading = fades
                if fades then section.fade:Play() end
            end
        end
    end

    function showUpdated(macro, changed)
        if not onBars(MACROS[macro], changed and glow) then
            setNote(macro, "")
        elseif changed then
            setNote(macro, "|cff40ff40Bar button updated|r", true)
        else
            setNote(macro, "|cff808080Already up to date|r", true)
        end
    end

    -- The key a macro is on, and where it is as the keybinding screen names it. Both nil if it isn't on a bar.
    local function keyFor(name)
        local place
        for _, bar in ipairs(BARS) do
            for i = 0, 11 do
                if GetActionInfo(bar[1] + i) == "macro" and GetActionText(bar[1] + i) == name then
                    local number = tonumber(bar[2]:match("BAR(%d)")) -- MULTIACTIONBAR1 is Action Bar 2, and so on
                    place = place or ("Action Bar %d, button %d"):format(number and number + 1 or 1, i + 1)
                    local key = GetBindingKey(bar[2] .. (i + 1))
                    if key then
                        key = key:gsub("SHIFT%-", "Shift+"):gsub("CTRL%-", "Ctrl+"):gsub("ALT%-", "Alt+")
                        return key, place
                    end
                end
            end
        end
        return nil, place
    end

    -- What the key button says, and its tooltip. Nothing if the macro isn't on a bar yet.
    function keyText(macro)
        local key, place = keyFor(MACROS[macro])
        if key then
            return "Key: " .. key, ("Press %s or click the button on your bar.\n\nTo change the key, click here. Then point at the glowing button on your bar and press the new key."):format(key)
        elseif place then
            return "Set a key", ("Click it on your bar to use it. It's on %s.\n\nIf you'd like a key too, click here. Then point at the glowing button on your bar and press the key."):format(place)
        end
    end
end

do
    -- "Best food", because it's only the best for now. Pointing at it shows what's next.
    local function windowLine(line)
        if not line then return "" end
        if not line.item or line.item.spell then return lineText(line) end
        return ("|cffffd100Best %s:|r  %s (%d)"):format(line.kind:lower(), line.item.name, line.item.count)
    end

    -- The item a button uses now, or a gray question mark if there isn't one.
    local function showIcon(icon, part)
        icon:SetTexture(part.icon and part.icon.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        icon:SetDesaturated(not part.icon)
    end

    -- Fills in what the button does right now. Returns how many lines that took.
    local function refreshSection(section)
        local part = plan[section.macro]
        if not InCombatLockdown() then
            local text, tip = keyText(section.macro)
            section.missing:SetText(text and "" or "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:16|t Not on your bars yet. Drag the icon to one.")
            section.keyButton:SetText(text or "")
            section.keyButton:SetShown(text ~= nil)
            section.keyTip = tip
            section.hint:SetShown(not text)
            section.back:SetShown(not text)
        end
        showIcon(section.icon, part)
        for i, row in ipairs(section.rows) do
            local line = part.lines[i]
            row.when:SetText(line and line.when or "")
            row.what:SetText(windowLine(line))
            row.hover.item, row.hover.line = line and line.item, line
            row.hover:SetShown(row.hover.item ~= nil and row.hover.line.order ~= nil)
            row.hover:SetWidth(math.max(1, math.min(row.what:GetStringWidth(), WIDTH - CONTROL_X - ICON_X)))
        end
        return #part.lines
    end

    local function refreshSetting(row)
        local data = row.data
        local on = not data.needs or data.needs()
        row.frame:SetAlpha(on and 1 or 0.5)
        if row.dropdown then row.dropdown:GenerateMenu() end -- shows the current choice
        if row.check then
            row.check:SetChecked(db[row.check.setting])
            row.check:SetEnabled(on)
        end
        if row.box then
            local counts = on and db[data.number .. "On"]
            if not row.box:HasFocus() then row.box:SetText(tostring(db[data.number])) end
            row.box:SetEnabled(counts)
            row.box:SetAlpha(counts and 1 or 0.4)
        end
        if row.button then row.button:SetShown(not data.button.when or data.button.when()) end
    end

    function refreshWindow()
        if not window or not window:IsShown() or not plan.health then return end
        window.fewer:SetChecked(db.fewerTips)
        for _, section in ipairs(window.sections) do section.info:SetShown(not db.fewerTips) end
        if db.buffFood ~= "unfed" then hideOrder() end
        local top = {} -- how far down each tab is filled
        for _, section in ipairs(window.sections) do
            local y = top[section.tab] or -26 -- under the title bar
            section.header:SetPoint("TOPLEFT", 0, y)
            section.header:SetPoint("TOPRIGHT", 0, y)
            local height = 18 + LINE * (1 + (section.macro and refreshSection(section) or section.heads and 1 or 0))
            if section.heads then
                for _, head in ipairs(section.heads) do
                    showIcon(head.icon, plan[head.macro])
                    head.icon:SetAlpha(db.lowBanner and 1 or 0.5)
                    head.name:SetAlpha(db.lowBanner and 1 or 0.5)
                end
            end
            if section.back then section.back:SetHeight(height - 6) end
            y = y - height
            local first, lowest, column = y, y, nil
            for _, row in ipairs(section.settings) do
                if row.data.column ~= column then y, column = first, row.data.column end -- back up for the next column
                row.frame:SetPoint("TOPLEFT", 0, y)
                row.frame:SetPoint("TOPRIGHT", 0, y)
                refreshSetting(row)
                y = y - SETTING
                lowest = math.min(lowest, y)
            end
            top[section.tab] = lowest - 8
        end
        if window.pages[3]:IsShown() and window.pages[3].refresh then window.pages[3].refresh() end
    end
end

local function hideTip() GameTooltip:Hide() end

local function addTip(frame, title, tip)
    frame:SetScript("OnEnter", function(self)
        if db.fewerTips then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(type(tip) == "function" and tip() or tip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", hideTip)
end

local function showOrder(owner, line)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText("Order for " .. line.kind:lower())
    addOrder(GameTooltip, line)
    if not db.fewerTips then GameTooltip:AddLine("Click to pick what you don't want used", 0.1, 1, 0.1) end
    GameTooltip:Show()
end

-- For the icon in the window: the same list as on your action bar.
local function showWholeOrder(owner, title, macro)
    if not plan[macro] then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    addWholeOrder(GameTooltip, plan[macro])
    if not db.fewerTips then GameTooltip:AddLine("Drag this onto an action bar", 0.1, 1, 0.1) end
    GameTooltip:Show()
end

-- Text centered on a line, so everything on that line is level.
local function addText(parent, font, x, middle, text)
    local line = parent:CreateFontString(nil, "ARTWORK", font)
    line:SetPoint("LEFT", parent, "TOPLEFT", x, middle)
    line:SetJustifyH("LEFT")
    if text then line:SetText(text) end
    return line
end

local changed

-- The check box covers the setting's name too, so you can click either.
local function newCheck(row, setting, name, tip, macro)
    local check = CreateFrame("CheckButton", nil, row.frame, "UICheckButtonTemplate")
    check.setting = setting
    check:SetSize(24, 24)
    check:SetMotionScriptsWhileDisabled(true)
    check:SetScript("OnClick", function()
        if row.box then row.box:ClearFocus() end
        db[setting] = not db[setting]
        if macro then return changed(macro) end
        syncOptionalEvents()
        refreshWindow()
        if row.box then queue(0) end
    end)
    addTip(check, name, tip)
    return check
end

local function buildCheck(row, setting, name, tip, macro)
    row.check = newCheck(row, setting, name, tip, macro)
    row.check:SetPoint("LEFT", CONTROL_X - 4, 0)
    row.check:SetHitRectInsets(LABEL_X - CONTROL_X, 0, 0, 0) -- the name can be clicked too
end

-- One with its name after it.
local function checkFirst(row, setting, name, tip, x, macro)
    local label = addText(row.frame, "GameFontHighlightSmall", x + 22, -SETTING / 2, name)
    local check = newCheck(row, setting, name, tip, macro)
    check:SetPoint("LEFT", x - 4, 0)
    check:SetHitRectInsets(0, -4 - label:GetStringWidth(), 0, 0)
    return check
end

-- A box to type a number in.
local function buildNumber(row, setting, name, x)
    local box = CreateFrame("EditBox", nil, row.frame, "InputBoxTemplate")
    box.setting = setting
    box:SetSize(34, 18)
    box:SetPoint("LEFT", x, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(3)
    box:SetJustifyH("CENTER")
    box:SetFontObject("GameFontHighlightSmall")
    local boxes = window.boxes
    boxes[#boxes + 1] = box
    local i = #boxes
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnTabPressed", function() -- to the next checked one, or back with Shift
        local step, count = IsShiftKeyDown() and -1 or 1, #boxes
        for away = 1, count - 1 do
            local other = boxes[(i - 1 + step * away) % count + 1]
            if db[other.setting .. "On"] then return other:SetFocus() end
        end
    end)
    box:SetScript("OnEscapePressed", function()
        box:SetText(tostring(db[setting]))
        box:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function()
        local typed = tonumber(box:GetText())
        if typed and typed > 0 then db[setting] = typed end -- empty or 0: keep the old number
        box:SetText(tostring(db[setting]))
        box:HighlightText(0, 0)
        queue(0)
    end)
    box:SetScript("OnEditFocusGained", function() box:HighlightText() end)
    addTip(box, name, function()
        local number = db[setting]
        if not db[setting .. "On"] then return "Not checked, so you won't be reminded about these." end
        if number == 1 then return "You're only reminded once you've run out." end
        return ("In town, you're reminded when you have fewer than %d in total. Out in the world, it's fewer than %d."):format(number, math.ceil(number / 2))
    end)
    row.box = box
end

function changed(macro)
    clicked, byYou = macro, true
    syncOptionalEvents()
    refreshWindow()
    queue(0)
    if InCombatLockdown() then
        if macro == "both" then
            setNote("health", "|cffffd100Updates after combat|r")
            if USES_MANA then setNote("mana", "|cffffd100Updates after combat|r") end
        else
            setNote(macro, "|cffffd100Updates after combat|r")
        end
    end
end

-- The buff order, beside the window. The list rearranges itself while you drag.
do
    local orderPanel
    local ORDER_ROW, ORDER_WIDTH = 22, 200
    local held -- the spot of the buff you're dragging

    function refreshOrder()
        if not orderPanel then return end
        local wanted = true
        for spot, row in ipairs(orderPanel.rows) do
            local bonus = BONUS[buffOrder[spot] ] -- nil for the line between what you want and what you don't
            if not bonus then wanted = false end
            row.icon:SetShown(bonus ~= nil)
            if bonus then
                row.icon:SetTexture(bonusIcon(bonus))
                row.icon:SetDesaturated(not wanted)
            end
            row.name:SetFontObject(not bonus and "GameFontNormal" or wanted and "GameFontHighlight" or "GameFontDisable")
            row.name:SetPoint("LEFT", bonus and 52 or 4, 0)
            row.name:SetText(bonus and bonus.name or "Don't Eat")
            row.number:SetText(wanted and spot .. "." or "")
            row.glow:SetAlpha(bonus and 1 or 0)
            row:SetAlpha(spot == held and 0.4 or 1)
        end
        if not held then orderPanel.dropdown:GenerateMenu() end -- shows the current choice
        orderPanel.reason:SetText((orderReason ~= "" and orderReason .. "\n" or "") .. "Drag to change it, or drop a buff under Don't Eat.")
    end

    function hideOrder()
        if orderPanel then orderPanel:Hide() end
    end

    local function drag(ghost)
        local x, y = GetCursorPosition()
        local scale = ghost:GetEffectiveScale()
        ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        local list = orderPanel.list
        local spot = math.floor((list:GetTop() - y / list:GetEffectiveScale()) / ORDER_ROW) + 1
        spot = math.max(1, math.min(spot, #buffOrder))
        if spot ~= held then
            table.insert(buffOrder, spot, table.remove(buffOrder, held))
            held = spot
            refreshOrder()
        end
    end

    local function stopHints()
        if not orderPanel then return end
        for _, row in ipairs(orderPanel.rows) do
            if row.hint and row.hint:IsShown() then
                row.hint.lit = (row.hint.lit or 0) + 1
                row.hint.pulse:Stop()
                row.hint:Hide()
            end
        end
    end

    local function ensureHint(row)
        if row.hint then return row.hint end
        local hint = CreateFrame("Frame", nil, row)
        hint:SetPoint("TOPLEFT", row, "TOPLEFT", 20, 1)
        hint:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, -1)
        hint:SetFrameLevel(row:GetFrameLevel() + 2)
        local fill = hint:CreateTexture(nil, "OVERLAY")
        fill:SetAllPoints()
        fill:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        fill:SetBlendMode("ADD")
        fill:SetVertexColor(1, 0.82, 0.2, 0.55)
        local top = hint:CreateTexture(nil, "OVERLAY")
        top:SetColorTexture(1, 0.82, 0.2, 0.85)
        top:SetPoint("TOPLEFT") top:SetPoint("TOPRIGHT") top:SetHeight(1)
        local bottom = hint:CreateTexture(nil, "OVERLAY")
        bottom:SetColorTexture(1, 0.82, 0.2, 0.85)
        bottom:SetPoint("BOTTOMLEFT") bottom:SetPoint("BOTTOMRIGHT") bottom:SetHeight(1)
        local left = hint:CreateTexture(nil, "OVERLAY")
        left:SetColorTexture(1, 0.82, 0.2, 0.85)
        left:SetPoint("TOPLEFT") left:SetPoint("BOTTOMLEFT") left:SetWidth(1)
        local right = hint:CreateTexture(nil, "OVERLAY")
        right:SetColorTexture(1, 0.82, 0.2, 0.85)
        right:SetPoint("TOPRIGHT") right:SetPoint("BOTTOMRIGHT") right:SetWidth(1)
        hint.pulse = hint:CreateAnimationGroup()
        hint.pulse:SetLooping("BOUNCE")
        local fade = hint.pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.25)
        fade:SetDuration(0.45)
        hint:Hide()
        row.hint = hint
        return hint
    end

    local function pulseBuffs(keys)
        stopHints()
        if not keys or not orderPanel then return end
        for spot, key in ipairs(buffOrder) do
            if keys[key] then
                local hint = ensureHint(orderPanel.rows[spot])
                hint.lit = (hint.lit or 0) + 1
                local lit = hint.lit
                hint:Show()
                hint.pulse:Play()
                C_Timer.After(3, function()
                    if hint.lit == lit then
                        hint.pulse:Stop()
                        hint:Hide()
                    end
                end)
            end
        end
    end

    local function pickUp(row)
        if not BONUS[buffOrder[row.spot] ] then return end
        stopHints()
        held = row.spot
        orderPanel.ghost.icon:SetTexture(bonusIcon(BONUS[buffOrder[held] ]))
        drag(orderPanel.ghost)
        orderPanel.ghost:SetScript("OnUpdate", drag)
        orderPanel.ghost:Show()
        refreshOrder()
    end

    local function drop()
        if not held then return end
        held = nil
        orderPanel.ghost:Hide()
        orderPanel.ghost:SetScript("OnUpdate", nil)
        local dragged = buffOrder
        db.buffNever = {}
        for spot, key in ipairs(dragged) do
            if key == NEVER then db.buffNever = { unpack(dragged, spot + 1) } end
        end
        if db.buffRole == "own" then db.buffOrder = dragged end
        checkBuffOrder()
        -- Only moving a buff in or out of Don't Eat keeps the order you picked. Anything else makes it your own.
        if table.concat(buffOrder, ",") ~= table.concat(dragged, ",") then
            db.buffRole, db.buffOrder = "own", dragged
            checkBuffOrder()
        end
        refreshOrder()
        changed(USES_MANA and "both" or "health")
    end

    local function resetOrder()
        stopHints()
        db.buffRole, db.buffOrder, db.buffNever = nil, nil, nil
        checkBuffOrder()
        refreshOrder()
    end

    local function buildOrderRow(spot)
        local row = CreateFrame("Button", nil, orderPanel.list)
        row.spot = spot
        row:SetHeight(ORDER_ROW)
        row:SetPoint("TOPLEFT", 0, -(spot - 1) * ORDER_ROW)
        row:SetPoint("TOPRIGHT", 0, -(spot - 1) * ORDER_ROW)
        row.glow = row:CreateTexture(nil, "HIGHLIGHT")
        row.glow:SetAllPoints()
        row.glow:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.glow:SetBlendMode("ADD")
        row.number = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        row.number:SetPoint("RIGHT", row, "LEFT", 20, 0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", 26, 0)
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", pickUp)
        row:SetScript("OnDragStop", drop)
        return row
    end

    local function buildOrderPanel()
        orderPanel = CreateFrame("Frame", "CanteenBuffOrder", window, "ButtonFrameTemplate") -- like the main window
        orderPanel:Hide()
        ButtonFrameTemplate_HidePortrait(orderPanel)
        ButtonFrameTemplate_HideButtonBar(orderPanel)
        ButtonFrameTemplate_HideAttic(orderPanel)
        orderPanel:SetTitle("Buff order")
        orderPanel:SetSize(ORDER_WIDTH, 156 + (#BONUSES + 1) * ORDER_ROW)
        orderPanel:EnableMouse(true)
        orderPanel:SetScript("OnHide", function()
            stopHints()
            drop()
        end)
        local content = CreateFrame("Frame", nil, orderPanel)
        content:SetAllPoints()
        content:SetFrameLevel(orderPanel.Inset:GetFrameLevel() + 5)
        orderPanel.reason = content:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        orderPanel.reason:SetPoint("TOPLEFT", 16, -64)
        orderPanel.reason:SetWidth(ORDER_WIDTH - 32)
        orderPanel.reason:SetJustifyH("LEFT")
        orderPanel.dropdown = CreateFrame("DropdownButton", nil, content, "WowStyle1DropdownTemplate")
        orderPanel.dropdown:SetPoint("TOPLEFT", 14, -32)
        orderPanel.dropdown:SetWidth(ORDER_WIDTH - 28)
        orderPanel.dropdown:SetupMenu(function(_, menu)
            local function add(role, name, tip)
                local radio = menu:CreateRadio(name, function() return db.buffRole == role end, function()
                    C_Timer.After(0, function() -- once the menu has closed
                        db.buffRole = role
                        checkBuffOrder()
                        refreshOrder()
                        changed(USES_MANA and "both" or "health")
                    end)
                end)
                radio:SetTooltip(function(tooltip)
                    if db.fewerTips then return end
                    tooltip:SetText(name)
                    tooltip:AddLine(type(tip) == "function" and tip() or tip, 1, 1, 1, true)
                end)
            end
            add("auto", "Match my talents", "Goes by the talent tree you have the most points in, and changes if you respec.")
            for _, role in ipairs(buffRoles) do add(unpack(role)) end
            if db.buffOrder then add("own", "My own order", "The last order you made by dragging.") end
        end)
        orderPanel.list = CreateFrame("Frame", nil, content)
        orderPanel.list:SetPoint("TOPLEFT", 12, -114)
        orderPanel.list:SetPoint("BOTTOMRIGHT", -12, 42)
        orderPanel.rows = {}
        for spot = 1, #BONUSES + 1 do orderPanel.rows[spot] = buildOrderRow(spot) end

        local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        reset:SetSize(120, 22)
        reset:SetPoint("BOTTOM", 0, 12)
        reset:SetText("Reset to default")
        reset:SetScript("OnClick", function()
            resetOrder()
            changed(USES_MANA and "both" or "health")
        end)
        addTip(reset, "Reset to default", "Goes back to matching your talents, with only Fishing under Don't Eat. Your other settings stay the same.")
        orderPanel.reset = reset

        -- The icon that follows your mouse.
        local ghost = CreateFrame("Frame", nil, UIParent)
        ghost:Hide()
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetSize(26, 26)
        ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
        ghost.icon:SetAllPoints()
        orderPanel.ghost = ghost
    end

    function toggleOrder(highlight)
        if not orderPanel then buildOrderPanel() end
        if orderPanel:IsShown() then return orderPanel:Hide() end
        orderPanel:ClearAllPoints()
        if window:GetRight() + ORDER_WIDTH <= UIParent:GetRight() then
            orderPanel:SetPoint("TOPLEFT", window, "TOPRIGHT", 6, 0)
        else
            orderPanel:SetPoint("TOPRIGHT", window, "TOPLEFT", -6, 0)
        end
        refreshOrder()
        orderPanel:Show()
        if highlight then pulseBuffs(highlight) end
    end
end

-- The game's own dropdown.
local function buildDropdown(row, choices, macro)
    local function isSet(settings)
        for setting, value in pairs(settings) do
            if db[setting] ~= value then return false end
        end
        return true
    end
    local dropdown = CreateFrame("DropdownButton", nil, row.frame, "WowStyle1DropdownTemplate")
    dropdown:SetPoint("LEFT", CONTROL_X, 0)
    dropdown:SetWidth(SIDE_X - CONTROL_X - 8)
    dropdown:SetupMenu(function(_, menu)
        for _, choice in ipairs(choices) do
            local radio = menu:CreateRadio(choice[1], function() return isSet(choice[2]) end, function()
                for setting, value in pairs(choice[2]) do db[setting] = value end
                C_Timer.After(0, function() changed(macro) end) -- once the menu has closed
            end)
            radio:SetTooltip(function(tooltip)
                if db.fewerTips then return end
                tooltip:SetText(choice[1])
                tooltip:AddLine(choice[3], 1, 1, 1, true)
            end)
        end
    end)
    row.dropdown = dropdown
end

-- One setting: its name on the left, what it's set to in the middle, and sometimes a button on the right.
local function buildSetting(parent, data, macro)
    local row = { data = data, frame = CreateFrame("Frame", nil, parent) }
    row.frame:SetHeight(SETTING)
    if data.number then
        local x, boxX = unpack(COLUMNS[data.column])
        buildNumber(row, data.number, data.text, x + boxX)
        row.check = checkFirst(row, data.number .. "On", data.text, data.tip, x)
        return row
    end
    local label = addText(row.frame, "GameFontHighlightSmall", LABEL_X, -SETTING / 2, data.text)
    if data.choices then
        row.hover = CreateFrame("Frame", nil, row.frame)
        row.hover:SetPoint("LEFT", LABEL_X, 0)
        row.hover:SetSize(label:GetStringWidth(), SETTING)
        row.hover:EnableMouse(true)
        addTip(row.hover, (data.text:gsub(":$", "")), data.tip)
        buildDropdown(row, data.choices, macro)
    elseif data.label then
        row.check = checkFirst(row, data.check, data.label, data.tip, CONTROL_X, macro)
    else
        buildCheck(row, data.check, data.text, data.tip, macro)
    end
    if data.button then
        local button = CreateFrame("Button", nil, row.frame, "UIPanelButtonTemplate")
        button:SetSize(SIDE_WIDTH, 22)
        button:SetPoint("LEFT", SIDE_X, 0)
        button:SetText(data.button[1])
        button:SetScript("OnClick", data.button[2])
        addTip(button, data.button[1], data.button[3])
        row.button = button
    end
    return row
end

local function addDivider(parent)
    local divider = parent:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.12)
    divider:SetPoint("TOPLEFT", ICON_X, 0)
    divider:SetPoint("TOPRIGHT", -ICON_X, 0)
    divider:SetHeight(1)
end

local setKey
do
    -- Leaving Quick Keybind mode opens the game's Options. When Canteen opened the mode, its settings come back instead.
    local function comeBack(tries)
        if not InCombatLockdown() then
            if SettingsPanel and SettingsPanel:IsShown() then
                SettingsPanel:Close(true) -- true: don't go on to the Game Menu
            elseif GameMenuFrame:IsShown() then
                HideUIPanel(GameMenuFrame)
            elseif tries < 5 then -- not open yet
                return C_Timer.After(0.05, function() comeBack(tries + 1) end)
            end
        end
        if not window:IsShown() then toggleWindow() end
    end

    -- Opens the game's Quick Keybind mode and lights up the button.
    local returning, hooked = false, false
    function setKey(macro)
        if not onBars(MACROS[macro]) then return end
        if InCombatLockdown() then return say("you can set a key when combat ends.") end
        if not QuickKeybindFrame then C_AddOns.LoadAddOn("Blizzard_QuickKeybind") end
        local mode = QuickKeybindFrame
        if not mode then return Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID) end
        if not hooked then
            hooked = true
            mode:HookScript("OnHide", function()
                if not returning then return end
                returning = false
                comeBack(1) -- right away, so Options is never seen
            end)
        end
        window:Hide()
        ShowUIPanel(mode)
        returning = mode:IsShown()
        if not returning then return toggleWindow() end
        onBars(MACROS[macro], glow)
    end
end

-- The (i) after a section's name.
local function buildInfo(header, title, name, tip)
    local info = CreateFrame("Frame", nil, header)
    info:SetSize(LINE, LINE)
    info:SetPoint("LEFT", title, "RIGHT", 2, 0)
    info:EnableMouse(true)
    local picture = info:CreateTexture(nil, "ARTWORK")
    picture:SetPoint("CENTER")
    picture:SetSize(28, 28) -- the picture has empty space around the i
    picture:SetTexture("Interface\\common\\help-i")
    addTip(info, name, tip)
    return info
end

-- The names over the columns, with the same icons as the buttons.
local function buildHeads(header, section, columns)
    section.heads = {}
    for i, column in ipairs(columns) do
        local x, middle = COLUMNS[i][1], -12 - LINE * 1.5
        local icon = header:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16)
        icon:SetPoint("LEFT", header, "TOPLEFT", x, middle)
        section.heads[i] = { macro = column[2], icon = icon, name = addText(header, "GameFontNormalSmall", x + 22, middle, column[1]) }
    end
end

local function buildHeader(content, section, data)
    local header = CreateFrame("Frame", nil, content)
    header:SetHeight(LINE)
    section.header = header
    if content.started then addDivider(header) end -- the first one is right under the title bar
    content.started = true
    if not data.macro then -- a section without a button
        local title = addText(header, "GameFontNormal", LABEL_X, -12 - LINE / 2, data.title)
        section.info = buildInfo(header, title, data.title, data.tip)
        if data.columns then buildHeads(header, section, data.columns) end
        return
    end
    local button = CreateFrame("Button", nil, header)
    button:SetSize(38, 38)
    button:SetPoint("TOPLEFT", ICON_X, -14)
    section.icon = button:CreateTexture(nil, "ARTWORK")
    section.icon:SetAllPoints()
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
        local index = GetMacroIndexByName(MACROS[data.macro])
        if index > 0 and not InCombatLockdown() then PickupMacro(index) end
    end)
    button:SetScript("OnEnter", function(self) showWholeOrder(self, data.title, data.macro) end)
    button:SetScript("OnLeave", hideTip)
    -- A slow gold pulse until it's on a bar.
    section.hint = newGlow(header, button, { 1, 0.82, 0 }, 0.25, 0.8, 1)
    section.hint:SetSize(38 * GLOW_SIZE, 38 * GLOW_SIZE)
    section.hint:SetScript("OnShow", function() section.hint.pulse:Play() end)
    section.hint.pulse:Play()

    local middle = -12 - LINE / 2
    section.title = addText(header, "GameFontNormal", LABEL_X, middle, data.title)
    section.info = buildInfo(header, section.title, data.title, data.order)
    -- When it isn't on a bar: a gold section that says so.
    section.missing = addText(header, "GameFontNormal", CONTROL_X, middle)
    section.back = header:CreateTexture(nil, "BACKGROUND")
    section.back:SetPoint("TOPLEFT", ICON_X - 8, -3)
    section.back:SetPoint("TOPRIGHT", 8 - ICON_X, -3)
    section.back:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    section.back:SetVertexColor(1, 0.82, 0)
    section.back:SetAlpha(0.2)
    -- The same button as the game's own keybinding screen.
    section.keyButton = CreateFrame("Button", nil, header, "UIMenuButtonStretchTemplate")
    section.keyButton:SetSize(SIDE_WIDTH, 22)
    section.keyButton:SetPoint("LEFT", header, "TOPLEFT", SIDE_X, middle)
    section.keyButton.Text:SetWidth(SIDE_WIDTH - 12)
    section.keyButton.Text:SetWordWrap(false)
    section.keyButton:SetScript("OnClick", function() setKey(data.macro) end)
    addTip(section.keyButton, "Keybind", function() return section.keyTip or "" end)
    section.noteFrame = CreateFrame("Frame", nil, header)
    section.noteFrame:SetAllPoints()
    section.note = addText(section.noteFrame, "GameFontHighlightSmall", CONTROL_X, middle)
    section.fade = section.noteFrame:CreateAnimationGroup()
    section.fade:SetToFinalAlpha(true)
    local fade = section.fade:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetStartDelay(1.5)
    fade:SetDuration(1)
    section.fade:SetScript("OnFinished", function() section.note:SetText("") end)
    section.rows = {}
    for i = 1, MOST_LINES do
        local row = {
            when = addText(header, "GameFontHighlightSmall", LABEL_X, middle - LINE * i),
            what = addText(header, "GameFontHighlightSmall", CONTROL_X, middle - LINE * i),
        }
        row.what:SetWidth(WIDTH - CONTROL_X - ICON_X)
        row.what:SetWordWrap(false)
        -- Covers just the text. Shows the whole order, and opens the Don't Use tab.
        row.hover = CreateFrame("Frame", nil, header)
        row.hover:SetPoint("LEFT", header, "TOPLEFT", CONTROL_X, middle - LINE * i)
        row.hover:SetHeight(LINE)
        row.hover:EnableMouse(true)
        row.hover:SetScript("OnEnter", function(self)
            if self.item then showOrder(self, self.line) end
        end)
        row.hover:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then window.showTab(3) end
        end)
        row.hover:SetScript("OnLeave", hideTip)
        section.rows[i] = row
    end
end

local buildItems

local function showTab(id)
    if id == 3 and not window.pages[3].refresh then buildItems(window.pages[3]) end
    PanelTemplates_SetTab(window, id)
    for i, page in ipairs(window.pages) do page:SetShown(i == id) end
    hideOrder()
    for _, box in ipairs(window.boxes) do box:ClearFocus() end
    refreshWindow()
end

-- The Don't Use tab: the same numbered lists as the tooltips, where you can click a row to turn it off. It stays in its
-- place, gray, and the rest are numbered without it. Items you aren't carrying stay remembered in db.skipped, and only
-- appear here while they're in your bags.
function buildItems(tab)
    -- Their places here are saved with the items you've turned off, so add new ones at the end.
    local GROUPS = {
        { "Food", "health", "meal" }, { "Water", "mana", "meal" }, { "Healing potions", "health", "potion" }, { "Bandages", "health", "bandage" },
        { "Healthstones", "health", "stone" }, { "Mana potions", "mana", "potion" }, { "Mana gems", "mana", "gem" },
    }
    local SHOWN = { 1, 5, 3, 2, 7, 6, 4 } -- health, mana, then bandages, like the first tab
    local TOP, NAME_X, WHY_X, BUFF_X = -84, 41, 215, 305 -- in a row: number, icon, name, restore amount, buff icon + text
    local labels, rows = {}, {}

    -- Scrolls when it's long.
    local scroll = CreateFrame("ScrollFrame", nil, tab, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, TOP)
    scroll:SetPoint("BOTTOMRIGHT", -34, FOOTER + 21) -- above the bottom row
    scroll.ScrollBar:SetHideIfUnscrollable(true)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(WIDTH - 34, 1)
    scroll:SetScrollChild(list)

    local function newText(parent, font, x, y, text)
        local line = parent:CreateFontString(nil, "ARTWORK", font)
        line:SetPoint("TOPLEFT", x, y)
        line:SetText(text)
        return line
    end
    tab.note = newText(tab, "GameFontHighlightSmall", LABEL_X, -62, "This is what's currently in your bags. Click anything you don't want to use.")
    tab.buffNote = newText(tab, "GameFontNormalSmall", LABEL_X, -78, "")
    local empty = newText(tab, "GameFontDisable", LABEL_X, 0, "You aren't carrying anything your buttons can use.")
    empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", LABEL_X, -4)
    for i, group in ipairs(GROUPS) do labels[i] = newText(list, "GameFontNormalSmall", LABEL_X, 0, group[1]) end

    -- Buff food or drinks the setting never uses aren't listed, because turning them off here would change nothing.
    -- A line under the title says so instead.
    local function ruledOut(item)
        return item.meal and item.buff and (db.buffFood == "never" or db.buffFood == "unfed" and not item.fed)
    end

    local function refreshNote(maxMana)
        local foodOff, drinkOff = false, false
        local checkDrink = USES_MANA and maxMana > 0
        for _, item in ipairs(plan.bag) do
            if ruledOut(item) then
                if item.health > 0 then foodOff = true end
                if checkDrink and item.mana > 0 then drinkOff = true end
                if foodOff and (drinkOff or not checkDrink) then break end
            end
        end
        local other = db.buffFood == "unfed" and "Other buff " or "Buff "
        local note = ""
        if foodOff and drinkOff then
            note = other .. "food and drinks are disabled and won't appear here."
        elseif foodOff then
            note = other .. "food is disabled and won't appear here."
        elseif drinkOff then
            note = other .. "drinks are disabled and won't appear here."
        end
        tab.buffNote:SetText(note)
        scroll:SetPoint("TOPLEFT", 0, note ~= "" and TOP - 16 or TOP) -- below the second line, if there is one
    end

    -- Why other buff food isn't being used: a word or two for the row, the whole reason for its tooltip, and the
    -- disabled buff keys (nil when it isn't skipped for Don't Eat).
    local function whySaved(item)
        local wanted, names, keys = true, {}, {}
        for _, key in ipairs(buffOrder) do
            if key == NEVER then
                wanted = false
            elseif item.bonus[key] then
                if wanted then return "already Well Fed", "Not used right now, because you're Well Fed." end
                names[#names + 1] = BONUS[key].name
                keys[key] = true
            end
        end
        if #names == 0 then return "already Well Fed", "Not used right now, because you're Well Fed." end
        return (#names == 1 and names[1] or "buffs") .. " off", ("Skipped, because %s %s under Don't Eat in your buff order."):format(table.concat(names, " and "), #names == 1 and "is" or "are"), keys
    end

    local function showTip(self)
        local entry = self.entry
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(entry.id)
        if db.skipped[entry.id] then
            GameTooltip:AddLine("Turned off. Click to use it again.", 1, 0.3, 0.3)
        else
            if entry.reason then GameTooltip:AddLine(entry.reason, 1, entry.buffOff and 0.3 or 1, entry.buffOff and 0.3 or 1, true) end
            GameTooltip:AddLine(entry.buffOff and "Click to open your buff order." or "Click to stop using this.", 0.1, 1, 0.1)
        end
        GameTooltip:Show()
    end

    local function click(self)
        local entry = self.entry
        if db.skipped[entry.id] then
            db.skipped[entry.id] = nil
        elseif entry.buffOff then
            return toggleOrder(entry.buffOff) -- that's where it was turned off
        else
            db.skipped[entry.id] = { group = entry.group, icon = entry.icon, name = entry.name }
        end
        refreshWindow()
        if self:IsShown() then showTip(self) else hideTip() end
        byYou = true
        queue(0)
    end

    local function buffIconFor(item)
        if not item.bonus then return nil end
        for _, key in ipairs(buffOrder) do
            if item.bonus[key] and BONUS[key] then return bonusIcon(BONUS[key]) end
        end
        for _, bonus in ipairs(BONUSES) do
            if item.bonus[bonus.key] then return bonusIcon(bonus) end
        end
    end

    local function newRow()
        local row = CreateFrame("Button", nil, list)
        row:SetSize(450, LINE)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.number = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.number:SetPoint("LEFT", 0, 0) -- right under the heading
        row.cross = row:CreateTexture(nil, "ARTWORK")
        row.cross:SetSize(14, 14)
        row.cross:SetPoint("LEFT", 0, 0)
        row.cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 20, 0)
        row.buffIcon = row:CreateTexture(nil, "ARTWORK")
        row.buffIcon:SetSize(14, 14)
        row.buffIcon:SetPoint("LEFT", BUFF_X, 0)
        row.buff = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.buff:SetPoint("LEFT", BUFF_X + 18, 0)
        row.buff:SetPoint("RIGHT")
        row.buff:SetJustifyH("LEFT")
        row.buff:SetWordWrap(false)
        row.why = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.why:SetPoint("LEFT", WHY_X, 0)
        row.why:SetJustifyH("LEFT")
        row.why:SetWordWrap(false)
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", NAME_X, 0)
        row.name:SetPoint("RIGHT", row.why, "LEFT", -6, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row:SetScript("OnClick", click)
        row:SetScript("OnEnter", showTip)
        row:SetScript("OnLeave", hideTip)
        return row
    end

    -- A group's rows: in the order they get used, then buff food that's waiting. Only lists items currently in your bags.
    local function entriesFor(i, maxHealth, maxMana)
        local field, kind = GROUPS[i][2], GROUPS[i][3]
        local entries, placed, number = {}, {}, 0
        local function add(item, used)
            local off = db.skipped[item.id] ~= nil
            if used and not off then number = number + 1 end
            placed[item.id] = true
            local why, buff = reasonParts(item, field)
            local reason, buffOff = nil, nil
            if not used and not off then
                buff, reason, buffOff = whySaved(item)
            elseif buff and used and not off then
                buff = GOLD .. buff .. "|r"
            end
            entries[#entries + 1] = { id = item.id, group = i, icon = item.icon, name = item.name, why = why,
                buff = buff, buffIcon = buff and buffIconFor(item) or nil, off = off or buffOff ~= nil,
                count = item.count, number = used and not off and number or nil, reason = reason, buffOff = buffOff }
        end
        for _, item in ipairs(inPriority(plan.bag, field, kind, kind == "potion" and (field == "health" and maxHealth or maxMana) or nil)) do add(item, true) end
        for _, item in ipairs(plan.bag) do
            if item[kind] and item[field] > 0 and not placed[item.id] and not ruledOut(item) then add(item, false) end
        end
        return entries
    end

    function tab.refresh()
        local maxHealth, maxMana = maxHealthAndMana()
        refreshNote(maxMana)
        local used, y = 0, 0
        for _, i in ipairs(SHOWN) do
            local mine = (GROUPS[i][2] ~= "mana" or USES_MANA and maxMana > 0) and (GROUPS[i][3] ~= "gem" or IS_MAGE)
            local entries = mine and entriesFor(i, maxHealth, maxMana) or {}
            labels[i]:SetShown(#entries > 0)
            if #entries > 0 then
                labels[i]:SetPoint("TOPLEFT", LABEL_X, y - 4)
                y = y - LINE
                for _, entry in ipairs(entries) do
                    used = used + 1
                    local row = rows[used] or newRow()
                    rows[used], row.entry = row, entry
                    row:SetPoint("TOPLEFT", LABEL_X, y)
                    local font = entry.number and "GameFontHighlightSmall" or "GameFontDisableSmall"
                    row.name:SetFontObject(font)
                    row.why:SetFontObject(font)
                    row.buff:SetFontObject(font)
                    row.number:SetText(entry.number and entry.number .. "." or "")
                    row.cross:SetShown(entry.off)
                    row.icon:SetTexture(entry.icon)
                    row.icon:SetDesaturated(entry.off)
                    row.name:SetText(entry.count and not InCombatLockdown() and ("%s (%d)"):format(entry.name, entry.count) or entry.name)
                    row.why:SetText(entry.why)
                    if entry.buff then
                        local buffX = math.max(BUFF_X, WHY_X + math.ceil(row.why:GetStringWidth()) + 10)
                        row.buffIcon:SetShown(entry.buffIcon ~= nil)
                        if entry.buffIcon then
                            row.buffIcon:SetPoint("LEFT", buffX, 0)
                            row.buffIcon:SetTexture(entry.buffIcon)
                            row.buffIcon:SetDesaturated(not entry.number)
                        end
                        row.buff:SetPoint("LEFT", entry.buffIcon and buffX + 18 or buffX, 0)
                        row.buff:SetText(entry.buff)
                        row.buff:Show()
                    else
                        row.buffIcon:Hide()
                        row.buff:SetText("")
                        row.buff:Hide()
                    end
                    row:Show()
                    y = y - LINE
                end
                y = y - 8
            end
        end
        for i = used + 1, #rows do rows[i]:Hide() end
        empty:SetShown(used == 0)
        list:SetHeight(math.max(1, -y))
        tab.rows = rows
    end
end
-- The game's own tabs, under the window.
local function buildTabs()
    local tabs = {}
    for id, name in ipairs(TABS) do
        local tab = CreateFrame("Button", "CanteenFrameTab" .. id, window, "PanelTabButtonTemplate")
        tab:SetID(id)
        tab:SetText(name)
        if id == 1 then
            tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 11, 2)
        else
            tab:SetPoint("TOPLEFT", tabs[id - 1], "TOPRIGHT", 3, 0)
        end
        tab:SetScript("OnClick", function() showTab(id) end)
        tabs[id] = tab
    end
    window.Tabs = tabs -- where the game's own code looks for them
    PanelTemplates_SetNumTabs(window, #tabs)
    window:SetClampRectInsets(0, 0, 0, -30) -- keeps the tabs on the screen too
end

local function buildWindow()
    window = CreateFrame("Frame", "CanteenFrame", UIParent, "ButtonFrameTemplate")
    window:Hide()
    ButtonFrameTemplate_HidePortrait(window)
    ButtonFrameTemplate_HideButtonBar(window)
    ButtonFrameTemplate_HideAttic(window)
    window:SetTitle("Canteen")
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("TOP", 0, -160)
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetScript("OnShow", function()
        refreshWindow()
        queue(0)
    end)
    window:SetScript("OnHide", function()
        hideTest()
        for _, section in ipairs(window.sections) do
            if section.fading then setNote(section.macro, "") end
        end
    end)
    tinsert(UISpecialFrames, "CanteenFrame") -- Escape closes it

    local content = CreateFrame("Frame", nil, window)
    content:SetAllPoints()
    content:SetFrameLevel(window.Inset:GetFrameLevel() + 5)
    window.sections, window.boxes, window.pages = {}, {}, {}
    for id = 1, #TABS do
        window.pages[id] = CreateFrame("Frame", nil, content)
        window.pages[id]:SetAllPoints()
    end

    -- Along the bottom, on every tab.
    local divider = content:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.12)
    divider:SetPoint("BOTTOMLEFT", ICON_X, FOOTER + 15)
    divider:SetPoint("BOTTOMRIGHT", -ICON_X, FOOTER + 15)
    divider:SetHeight(1)
    window.fewer = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    window.fewer:SetSize(24, 24)
    window.fewer:SetPoint("LEFT", content, "BOTTOMLEFT", ICON_X - 4, FOOTER)
    local label = window.fewer:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("LEFT", window.fewer, "RIGHT", -1, 0)
    label:SetText("I know how this works, show fewer tooltips")
    window.fewer:SetHitRectInsets(0, -(label:GetStringWidth() + 6), 0, 0)
    window.fewer:SetScript("OnClick", function()
        db.fewerTips = not db.fewerTips
        hideTip()
        refreshWindow()
    end)
    addTip(window.fewer, "Fewer tooltips", "Hides the ones that explain how things work, and the (i) icons. "
        .. (USES_MANA and "You can still point at your food, water and other items to see their order." or "You can still point at your food and other items to see their order."))

    for i, data in ipairs(SECTIONS) do
        local page = window.pages[data.tab]
        local section = { macro = data.macro, tab = data.tab, settings = {} }
        buildHeader(page, section, data)
        for j, setting in ipairs(data) do section.settings[j] = buildSetting(page, setting, data.macro or data.affects) end
        window.sections[i] = section
    end
    buildTabs()
    window.showTab = showTab
    showTab(1)
end

function toggleWindow()
    if not db then return end
    if not window then buildWindow() end
    window:SetShown(not window:IsShown())
end

-- For the banner, since its settings are on that tab.
function openRestocking()
    if not window or not window:IsShown() then toggleWindow() end
    if window then showTab(2) end
end

-- A page under Options > AddOns, for people who look there first. The settings stay in Canteen's own window.
local function addToOptions()
    local page = CreateFrame("Frame")
    page:Hide()
    local logo = page:CreateTexture(nil, "ARTWORK")
    logo:SetSize(32, 32)
    logo:SetPoint("TOPLEFT", 16, -16)
    logo:SetTexture(LOGO)
    local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText("Canteen")
    local text = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -10)
    text:SetText("Your buttons and settings are in Canteen's own window. You can also type /canteen.")
    local open = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    open:SetSize(130, 22)
    open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
    open:SetText("Open Canteen")
    open:SetScript("OnClick", function()
        if not window or not window:IsShown() then toggleWindow() end
        if InCombatLockdown() then return say("it's open behind Options, which can't be closed for you in combat.") end
        SettingsPanel:Close(true) -- true: don't go on to the Game Menu
    end)
    Settings.RegisterAddOnCategory((Settings.RegisterCanvasLayoutCategory(page, "Canteen")))
end

SLASH_CANTEEN1 = "/canteen"
SlashCmdList.CANTEEN = function(msg)
    if msg and msg:match("^%s*stealth%s*$") then
        if warnStealth then return warnStealth() end
        return
    end
    toggleWindow()
end

-- Events ---------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
local handlers = {}

function handlers.PLAYER_LOGIN()
    if not CanteenDB then -- this character's first time
        CanteenDB = { isNew = true }
        print(("|cffff7d0aCanteen %s:|r Drag the buttons to your bars. To open the window again later, type /canteen."):format(C_AddOns.GetAddOnMetadata("Canteen", "Version")))
    end
    db = CanteenDB
    local oldStealthEat = db.stealthEat
    if ForeverLevelingBiS_API and ForeverLevelingBiS_API.OnChanged and not events.listening then
        events.listening = true
        local waiting = false
        ForeverLevelingBiS_API.OnChanged(function() -- your level, spec or weights, but also bags and gear, so not every time
            if waiting then return end
            waiting = true
            C_Timer.After(1, function()
                waiting = false
                handlers.TRAIT_CONFIG_UPDATED()
            end)
        end)
    end
    -- From when the banner had more settings, and there was a panel at vendors.
    if db.lowBanner == nil then db.lowBanner = db.remindTown or db.remindAnywhere or db.reminder ~= nil and db.reminder ~= "never" end
    for _, old in ipairs({ "reminder", "remindTown", "remindAnywhere", "remindVendor", "vendorLevel", "vendorLow", "bannerLocked", "shine" }) do db[old] = nil end
    if db.saveBuffFood ~= nil then -- from when it was yes or no
        db.buffFood = db.saveBuffFood == "unfed" and "unfed" or db.saveBuffFood and "never" or "always"
        db.saveBuffFood, db.buffFirst, db.buffSecond = nil, nil, nil
    end
    checkBuffOrder()
    for setting, value in pairs(DEFAULTS) do
        if db[setting] == 0 then db[setting], db[setting .. "On"] = value, false end -- 0 used to mean never
        if type(db[setting]) ~= type(value) then db[setting] = value end
    end
    if HAS_OVERLAP_HIDE then
        if db.stealthPriority ~= "shadowmeld" and db.stealthPriority ~= "class" then
            db.stealthPriority = oldStealthEat == true and "class" or "shadowmeld"
        end
    else
        db.stealthPriority = nil
    end
    db.stealthDrink, db.stealthDrinkPriority = nil, nil
    if db.buffFood ~= "never" and db.buffFood ~= "unfed" and db.buffFood ~= "always" then db.buffFood = DEFAULTS.buffFood end
    db.buffDrink = nil -- removed in favor of one shared Buff items setting
    if db.healWith ~= "stone-potion" and db.healWith ~= "stone" then db.healWith = DEFAULTS.healWith end -- choices that are gone now
    if db.manaWith ~= "gem" then db.manaWith = DEFAULTS.manaWith end
    if type(db.skipped) ~= "table" then db.skipped = {} end -- items you've turned off, each with its group and icon
    if type(db.carried) ~= "table" then db.carried = {} end -- kinds of supplies you've had, with an icon for each
    if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
        AddonCompartmentFrame:RegisterAddon({
            text = "Canteen",
            icon = LOGO,
            notCheckable = true,
            func = toggleWindow,
        })
    end
    addToOptions()
    syncOptionalEvents()
    queue(2)
end

function handlers.BAG_UPDATE_DELAYED() bagDirty = true queue() end

function handlers.PLAYER_REGEN_ENABLED() queue() end

function handlers.PLAYER_REGEN_DISABLED() if db then shine(true) end end

-- Town has its own timer, so it tells you again even if you were told on the way there.
local syncResting
do
    local wasResting, lastTown = false, -math.huge
    function syncResting()
        local resting = inTown()
        if resting ~= wasResting then resetBanner() end
        wasResting = resting
    end
    function handlers.PLAYER_UPDATE_RESTING()
        local resting = inTown()
        if resting ~= wasResting then resetBanner() end
        if resting and not wasResting and db and db.lowBanner and GetTime() - lastTown > 300 and remind(20) then lastTown = GetTime() end
        wasResting = resting
    end
end

-- Keeps the key in the window right while you drag icons around or change keys.
do -- the button can move, or its page can turn when you change form
    local keysChanged = false
    local function showKeys()
        if keysChanged or not window or not window:IsShown() then return end
        keysChanged = true
        C_Timer.After(0, function()
            keysChanged = false
            refreshWindow()
        end)
    end
    local soon = false
    local function lookAgain()
        if soon or not db then return end
        soon = true
        C_Timer.After(0, function()
            soon = false
            shine()
        end)
    end
    handlers.ACTIONBAR_PAGE_CHANGED = lookAgain
    handlers.UPDATE_BONUS_ACTIONBAR = lookAgain
    function handlers.ACTIONBAR_SLOT_CHANGED()
        showKeys()
        if db and db.buffFood == "unfed" then lookAgain() end
    end
    handlers.UPDATE_BINDINGS = showKeys
end

function handlers.ITEM_DATA_LOAD_RESULT(id, success)
    if waiting[id] then
        waiting[id] = nil
        if success then queue() end
    end
end

function handlers.SPELL_DATA_LOAD_RESULT(spell, success)
    if textReady[spell] == false then
        textReady[spell] = success and true or nil
        if success then queue() end
    end
end

if IS_TROLL then handlers.SPELL_UPDATE_COOLDOWN = onSpellCooldown end
if HAS_OVERLAP_HIDE then
    local cooldown = handlers.SPELL_UPDATE_COOLDOWN
    handlers.SPELL_UPDATE_COOLDOWN = function()
        if cooldown then cooldown() end
        onStealthCooldown()
    end
end
if HAS_HIDE then
    local function onStealthChange()
        clearStealth()
        if db and db.stealthEat then queue() end
    end
    handlers.SPELLS_CHANGED = onStealthChange
    if IS_DRUID then handlers.UPDATE_SHAPESHIFT_FORMS = onStealthChange end
end

-- What you can use may have changed, so read your supplies again. Everything else in your bags stays known,
-- because these happen often: every skill point is one.
local function readAgain()
    for id, item in pairs(known) do
        if item then known[id] = nil end
    end
    queue()
end

-- New talents, your other spec or a new level can mean another buff order, unless it's your own.
function handlers.TRAIT_CONFIG_UPDATED()
    if not db or db.buffRole == "own" then return end
    local before = table.concat(buffOrder, ",") .. orderReason
    checkBuffOrder()
    if table.concat(buffOrder, ",") .. orderReason == before then return end
    refreshOrder()
    queue()
end
handlers.ACTIVE_COMBAT_CONFIG_CHANGED = handlers.TRAIT_CONFIG_UPDATED
handlers.ACTIVE_TALENT_GROUP_CHANGED = handlers.TRAIT_CONFIG_UPDATED

function handlers.PLAYER_ENTERING_WORLD()
    known, tries = {}, {}
    handlers.TRAIT_CONFIG_UPDATED() -- they may not have been ready when you logged in
    queue()
end
handlers.PLAYER_LEVEL_UP = readAgain
handlers.ZONE_CHANGED_NEW_AREA = readAgain
handlers.SKILL_LINES_CHANGED = readAgain

-- Only yours, because this one happens constantly.
function handlers.UNIT_AURA()
    if db and db.buffFood == "unfed" and not InCombatLockdown() and isWellFed() ~= fed then queue() end
end

do
    local OPTIONAL = {
        UNIT_AURA = true,
        PLAYER_REGEN_DISABLED = true,
        ACTIONBAR_PAGE_CHANGED = true,
        UPDATE_BONUS_ACTIONBAR = true,
        PLAYER_UPDATE_RESTING = true,
    }
    for event in pairs(handlers) do
        if not OPTIONAL[event] then events:RegisterEvent(event) end
    end

    local buffEventsOn, restEventOn = false, false
    function syncOptionalEvents()
        if not db then return end
        local wantBuff = db.buffFood == "unfed"
        if wantBuff ~= buffEventsOn then
            buffEventsOn = wantBuff
            if wantBuff then
                events:RegisterUnitEvent("UNIT_AURA", "player")
                events:RegisterEvent("PLAYER_REGEN_DISABLED")
                events:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
                events:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
            else
                events:UnregisterEvent("UNIT_AURA")
                events:UnregisterEvent("PLAYER_REGEN_DISABLED")
                events:UnregisterEvent("ACTIONBAR_PAGE_CHANGED")
                events:UnregisterEvent("UPDATE_BONUS_ACTIONBAR")
            end
        end
        local wantRest = db.lowBanner == true
        if wantRest ~= restEventOn then
            restEventOn = wantRest
            if wantRest then
                syncResting()
                events:RegisterEvent("PLAYER_UPDATE_RESTING")
            else
                events:UnregisterEvent("PLAYER_UPDATE_RESTING")
            end
        end
    end
end
events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
