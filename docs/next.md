# What's next

Last updated December 30, 2026. Keep this current: when something here is done or changes, update it in the same commit.

## Where things stand

- **1.4** is releasing to CurseForge (`Canteen-v1.4-forever.zip`): adds optional `Eat and Stealth` / `Eat and Prowl in Cat Form` with red alert text for Rogues and Druids, removes the inline icon from Options > AddOns, and cleans up internal scoping and caching.
- **GitHub** (`crabbiepants/Canteen`) is public with branch protection on `main` (no force pushes, no deleting, linear history).
- **Eat/drink and Shadowmeld** is implemented on this branch for Night Elves, with a Hide choice under Health and a separate one under Mana for mana-using classes. Existing Health opt-in keeps its old class-first behavior, Mana starts Off on upgrade, overlap priorities start Shadowmeld-first with automatic cooldown-expiry recovery, and unrelated classes/races do not initialize it.
- **Non-mana classes (Rogues and Warriors)** omit the Mana section on Buttons, the Mana column on Restocking, and `MP (Canteen)` macro writes on this branch (issue #10), shrinking the window and leaving any shared alt `MP (Canteen)` macro untouched.
- **`wow-ui-sim` smoke coverage** checks that the TOC loads, the slash command is registered, and hide controls match the active client's race/class through the pinned `osso/wow-ui-sim` action in `.github/workflows/wow-ui-sim.yml`. Run the pinned local image with `bun run test:sim` (Docker Desktop on Apple Silicon uses `--platform linux/amd64`). Its default published image is Retail, so macro, specialization and other Forever-specific paths still need checking in the live game.
- **The CurseForge page** is **public** and updated for 1.4 from [curseforge-page.md](curseforge-page.md).
- **The upload to CurseForge** ran for real on `v1.1`, `v1.2`, and `v1.3` and succeeded. See [releasing.md](releasing.md).

## Planned

1. **`/canteen report`,** a box of text to paste into a bug report. The details are in [issue #2](https://github.com/crabbiepants/Canteen/issues/2). It says "planned for 1.1", but it isn't started or in the notes.

## Not seen in the game yet

The tests pass for these, but nobody has looked:

- `Eat/drink and Shadowmeld`, its Shadowmeld/class priority fallback, and the existing Stealth/Prowl paths (confirming `[stealth]` and `IsStealthed()` detect Shadowmeld, the cast keeps you seated while eating or drinking, the priority switches back automatically when a cooldown finishes, `/canteen stealth` shows the right red alert, `/stopmacro` keeps the consumable icon on `#showtooltip`, layouts fit across Night Elf Druid/Rogue/Mage/Warrior and Troll Rogue, and old Health settings do not enable Mana)
- Non-mana class layout on a Rogue or Warrior (2-section Buttons tab, 2-column Restocking tab, Bandages sample banner, and confirming an existing shared `MP (Canteen)` macro from a mana alt is left untouched)
- Troll Rapid Regeneration paired with bandages and "Friend under mouse" in game (solo casting, layout, `/stopmacro [channeling]`, and macro rename were verified on a level 1 Troll)
- Cold login with buff food like Jungle Stew already in your bags, confirming it appears without `/reload`
- The gold "Buff food is disabled" line in Don't Use, with Eat buff food on "Never"
- The order tooltip on "Best food" in the window
- Canteen's page in Options > AddOns
- Anything in a real battleground
- Mana gems, on a real mage
- Canteen's temporary and persistent action-bar glows staying hidden when Fishing Companion fades the interface
- Cozy Sleeping Bag (`1331671` `Resting` aura) keeping the town Low on supplies banner quiet out in the world while real cities/inns still pop normally, pulsing disabled buff rows under **Don't Eat** when clicked in **Don't Use**, and hiding out-of-bag skipped items from **Don't Use** while still remembering them

## Ideas without an answer

Don't build these without asking:

- Leave raw fish alone, since people cook it
- Move Stamina down the buff order for damage roles
- Take the counts, like "(4)", off Don't Use
- Optional UI sound alongside the red alert when Eat and Stealth/Prowl ignores a press while hidden ([issue #3](https://github.com/crabbiepants/Canteen/issues/3))
- Extend Druid Cat Form Prowl to MP (Canteen) when drinking while already in Cat Form
- Re-show the Low on supplies banner when opening a vendor that sells a supply category you're low on ([issue #14](https://github.com/crabbiepants/Canteen/issues/14))
