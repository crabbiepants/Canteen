test("Canteen loads", function()
    assertTrue(C_AddOns.IsAddOnLoaded("Canteen"))
    assertType("function", SlashCmdList.CANTEEN)
end)
