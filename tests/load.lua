test("Canteen loads and opens its window", function()
    assertTrue(C_AddOns.IsAddOnLoaded("Canteen"))
    assertType("function", SlashCmdList.CANTEEN)
    if not CanteenFrame or not CanteenFrame:IsShown() then
        SlashCmdList.CANTEEN("")
    end
    assertNotNil(CanteenFrame)
    assertTrue(CanteenFrame:IsShown())
end)

test("Eating, drinking, and stealth controls match the client character", function()
    local class = select(2, UnitClass("player"))
    local race = select(2, UnitRace("player"))
    local usesMana = class ~= "ROGUE" and class ~= "WARRIOR"
    local classHide = class == "ROGUE" or class == "DRUID"
    local shadowmeld = race == "NightElf"
    local hasHide = classHide or shadowmeld
    local overlap = classHide and shadowmeld
    local sections = CanteenFrame.sections
    local healthSettings = sections[1].settings
    local carrySettings = sections[usesMana and 6 or 4].settings

    assertEquals(usesMana and 7 or 5, #sections)
    assertEquals("health", sections[1].macro)
    assertEquals(usesMana and "mana" or "bandage", sections[2].macro)
    assertEquals(usesMana and 5 or 3, #carrySettings)
    assertType("boolean", CanteenDB.stealthEat)
    assertFalse(CanteenDB.stealthEat)
    assertTrue(CanteenDB.stealthDrink == nil)
    assertTrue(CanteenDB.stealthDrinkPriority == nil)
    assertEquals("never", CanteenDB.buffFood)
    assertTrue(CanteenDB.buffDrink == nil)
    if usesMana then
        local sharedSettings = sections[3].settings
        assertEquals(1, #healthSettings)
        assertEquals(1, #sections[2].settings)
        assertTrue(sections[3].macro == nil)
        assertEquals("Buff items:", sharedSettings[1].data.text)
        assertEquals("bandage", sections[4].macro)
        assertEquals(1 + (hasHide and 1 or 0), #sharedSettings)
        if hasHide then
            local stealth = sharedSettings[2]
            assertEquals("Stealth:", stealth.data.text)
            assertEquals("Off", stealth.data.choices[1][1])
            if overlap then
                local className = class == "DRUID" and "Prowl" or "Stealth"
                assertTrue(CanteenDB.stealthPriority == "shadowmeld" or CanteenDB.stealthPriority == "class")
                assertEquals(3, #stealth.data.choices)
                assertEquals("Shadowmeld, then " .. className, stealth.data.choices[2][1])
                assertEquals(className .. ", then Shadowmeld", stealth.data.choices[3][1])
            else
                assertTrue(CanteenDB.stealthPriority == nil)
                assertEquals(2, #stealth.data.choices)
            end
        else
            assertTrue(CanteenDB.stealthPriority == nil)
        end
    else
        assertEquals(2 + (hasHide and 1 or 0), #healthSettings)
        if hasHide then
            local stealth = healthSettings[3]
            assertEquals("Eat and stealth:", stealth.data.text)
            assertEquals("Off", stealth.data.choices[1][1])
            if overlap then
                local className = class == "DRUID" and "Prowl" or "Stealth"
                assertTrue(CanteenDB.stealthPriority == "shadowmeld" or CanteenDB.stealthPriority == "class")
                assertEquals(3, #stealth.data.choices)
                assertEquals("Shadowmeld, then " .. className, stealth.data.choices[2][1])
                assertEquals(className .. ", then Shadowmeld", stealth.data.choices[3][1])
            else
                assertTrue(CanteenDB.stealthPriority == nil)
                assertEquals(2, #stealth.data.choices)
            end
        else
            assertTrue(CanteenDB.stealthPriority == nil)
        end
    end
end)
