--@login race=NightElf,class=DRUID,level=38
wait(3)
expect(G.C_AddOns.IsAddOnLoaded("Canteen"), "Canteen loads")
expect(G.CanteenFrame and G.CanteenFrame:IsShown(), "the first-login window opens")
