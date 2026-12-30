test("Canteen loads and opens its window", function()
    assertTrue(C_AddOns.IsAddOnLoaded("Canteen"))
    assertType("function", SlashCmdList.CANTEEN)
    if not CanteenFrame or not CanteenFrame:IsShown() then
        SlashCmdList.CANTEEN("")
    end
    assertNotNil(CanteenFrame)
    assertTrue(CanteenFrame:IsShown())
end)

test("Eat and hide controls match the client character", function()
    local class = select(2, UnitClass("player"))
    local race = select(2, UnitRace("player"))
    local usesMana = class ~= "ROGUE" and class ~= "WARRIOR"
    local classHide = class == "ROGUE" or class == "DRUID"
    local shadowmeld = race == "NightElf"
    local hasHide = classHide or shadowmeld
    local hasManaHide = hasHide and usesMana
    local overlap = classHide and shadowmeld
    local sections = CanteenFrame.sections
    local healthSettings = sections[1].settings
    local carrySettings = sections[usesMana and 5 or 4].settings

    assertEquals(usesMana and 6 or 5, #sections)
    assertEquals("health", sections[1].macro)
    assertEquals(usesMana and "mana" or "bandage", sections[2].macro)
    assertEquals(usesMana and 5 or 3, #carrySettings)
    assertType("boolean", CanteenDB.stealthEat)
    assertType("boolean", CanteenDB.stealthDrink)
    assertFalse(CanteenDB.stealthEat)
    assertFalse(CanteenDB.stealthDrink)
    assertEquals(2 + (hasHide and 1 or 0), #healthSettings)
    if usesMana then
        assertEquals(1 + (hasManaHide and 1 or 0), #sections[2].settings)
    end
    if hasHide then
        local healthHide = healthSettings[3]
        assertEquals("Hide:", healthHide.data.text)
        assertEquals("Off", healthHide.data.choices[1][1])
        if overlap then
            local className = class == "DRUID" and "Prowl" or "Stealth"
            assertTrue(CanteenDB.stealthPriority == "shadowmeld" or CanteenDB.stealthPriority == "class")
            assertEquals(3, #healthHide.data.choices)
            assertEquals("Shadowmeld, then " .. className, healthHide.data.choices[2][1])
            assertEquals(className .. ", then Shadowmeld", healthHide.data.choices[3][1])
            if hasManaHide then
                assertTrue(CanteenDB.stealthDrinkPriority == "shadowmeld" or CanteenDB.stealthDrinkPriority == "class")
            else
                assertTrue(CanteenDB.stealthDrinkPriority == nil)
            end
        else
            assertTrue(CanteenDB.stealthPriority == nil)
            assertTrue(CanteenDB.stealthDrinkPriority == nil)
            assertEquals(2, #healthHide.data.choices)
        end
        if hasManaHide then
            local manaHide = sections[2].settings[2]
            assertEquals("Hide:", manaHide.data.text)
            assertEquals("Off", manaHide.data.choices[1][1])
            assertEquals(#healthHide.data.choices, #manaHide.data.choices)
            assertTrue(sections[2].settings[3] == nil)
        elseif usesMana then
            assertTrue(sections[2].settings[2] == nil)
        end
        assertTrue(healthSettings[4] == nil)
    else
        assertTrue(CanteenDB.stealthPriority == nil)
        assertTrue(CanteenDB.stealthDrinkPriority == nil)
        assertTrue(healthSettings[3] == nil)
        if usesMana then
            assertTrue(sections[2].settings[2] == nil)
        end
    end
end)
