test("Canteen loads and opens its window", function()
    assertTrue(C_AddOns.IsAddOnLoaded("Canteen"))
    assertType("function", SlashCmdList.CANTEEN)
    if not CanteenFrame or not CanteenFrame:IsShown() then
        SlashCmdList.CANTEEN("")
    end
    assertNotNil(CanteenFrame)
    assertTrue(CanteenFrame:IsShown())
end)
