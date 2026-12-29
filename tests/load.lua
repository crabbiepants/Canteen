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
    local classHide = class == "ROGUE" or class == "DRUID"
    local shadowmeld = race == "NightElf"
    local overlap = classHide and shadowmeld
    local healthSettings = CanteenFrame.sections[1].settings
    local manaSettings = CanteenFrame.sections[2].settings

    assertType("boolean", CanteenDB.stealthEat)
    assertType("boolean", CanteenDB.stealthDrink)
    assertFalse(CanteenDB.stealthEat)
    assertFalse(CanteenDB.stealthDrink)
    assertEquals(2 + ((classHide or shadowmeld) and 1 or 0), #healthSettings)
    assertEquals(1 + ((classHide or shadowmeld) and 1 or 0), #manaSettings)
    if classHide or shadowmeld then
        local healthHide, manaHide = healthSettings[3], manaSettings[2]
        assertEquals("Hide:", healthHide.data.text)
        assertEquals("Hide:", manaHide.data.text)
        assertEquals("Off", healthHide.data.choices[1][1])
        local expected = "Off"
        if CanteenDB.stealthEat then
            if overlap and CanteenDB.stealthPriority == "shadowmeld" or shadowmeld and not classHide then
                expected = overlap and ("Shadowmeld, then " .. (class == "DRUID" and "Prowl" or "Stealth")) or "Shadowmeld"
            else
                local className = class == "DRUID" and "Prowl" or "Stealth"
                expected = overlap and (className .. ", then Shadowmeld") or className
            end
        end
        for _, hide in ipairs({ healthHide, manaHide }) do
            local found = false
            for _, choice in ipairs(hide.data.choices) do
                if choice[1] == expected then found = true end
            end
            assertTrue(found)
        end
        if overlap then
            assertTrue(CanteenDB.stealthPriority == "shadowmeld" or CanteenDB.stealthPriority == "class")
            assertEquals(3, #healthHide.data.choices)
            assertEquals("Shadowmeld, then " .. (class == "DRUID" and "Prowl" or "Stealth"), healthHide.data.choices[2][1])
            assertEquals((class == "DRUID" and "Prowl" or "Stealth") .. ", then Shadowmeld", healthHide.data.choices[3][1])
        else
            assertTrue(CanteenDB.stealthPriority == nil)
            assertEquals(2, #healthHide.data.choices)
        end
        assertTrue(healthSettings[4] == nil)
        assertTrue(manaSettings[3] == nil)
    else
        assertTrue(CanteenDB.stealthPriority == nil)
        assertTrue(healthSettings[3] == nil)
        assertTrue(manaSettings[2] == nil)
    end
end)
