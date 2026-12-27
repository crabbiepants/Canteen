## 1.4

- Rogues and Druids now have an optional checkbox under **Health** (`Eat and Stealth` for Rogues, `Eat and Prowl in Cat Form` for Druids, off by default) to eat and enter Stealth or Prowl on one press. Pressing the button again while already hidden is ignored with a red alert (`Canteen: ignored so Stealth/Prowl won't break.`) so double-tapping won't waste food or break stealth.
- Removed the inline icon next to Canteen in the Options > AddOns list so it matches other addons cleanly.
- Under-the-hood cleanup and efficiency improvements (less redundant work during bag updates, fewer events for non-Trolls, cached spell and form lookups, and cleaner internal scoping).
