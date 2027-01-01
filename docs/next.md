# What's next

Last updated December 30, 2026. Keep this current: when something here is done or changes, update it in the same commit.

## Where things stand

- **2.0** is approved and live on CurseForge (`Canteen-v2.0-forever.zip`): adds buff drinks and non-Well Fed food-slot stat-buff tracking (Blessed Sunfruit Juice, Blessed Sunfruit, Bottled Alterac Spring Water, Windblossom Berries, Darkclaw Bisque, Smoked Redgill, Forever teas/smoothies), unifies **Buff items** (`Never`, `When I'm not Well Fed`, `Any time`) and **Stealth** (including Night Elf Shadowmeld with overlap cooldown fallback) into a shared **Eating and drinking** section, streamlines Rogues and Warriors to two buttons, upgrades **Don't Use** with aligned stat icons and disabled-buff pulsing, ignores Cozy Sleeping Bag's `Resting` aura for the town banner, prevents settings edits from popping restocking progress, and reduces bag-update and tooltip overhead.
- **GitHub** (`crabbiepants/Canteen`) is public with branch protection on `main` (no force pushes, no deleting, linear history).
- **`wow-ui-sim` smoke coverage** checks that the TOC loads, the slash command is registered, and stealth/buff controls match the active client's race/class under the **WoW Forever (`16001`)** profile via `wow-forever-devkit`'s shared workflow in `.github/workflows/wow-ui-sim.yml`. Run locally with `bun run test:sim` (prefers native `WoW Sim Forever.app`, falls back to Docker `ghcr.io/crabbiepants/wow-ui-sim-forever:0.1.44`). Macro, combat lockdown, secret value, and asset checks still need verification in the live game.
- **The CurseForge page** is **public** and updated for **2.0** from [curseforge-page.md](curseforge-page.md), with all 3 updated screenshots (`window.png`, `buff-order.png`, `dont-use.png`) live in the gallery.
- **The upload to CurseForge** ran for real on `v1.1` through `v2.0` and succeeded. See [releasing.md](releasing.md).

## Planned

1. **`/canteen report`,** a box of text to paste into a bug report. The details are in [issue #2](https://github.com/crabbiepants/Canteen/issues/2). It says "planned for 1.1", but it isn't started or in the notes.

## Not seen in the game yet

The tests pass for these, but nobody has looked:

- Non-Well Fed food-slot buff items/auras (`Blessed Sunfruit Juice` `13813`/`18141`, `Blessed Sunfruit` `18125`, `Alterac Spring Water` `23697`, `Windblossom Berries` `18191`, `Darkclaw Bisque` `470361`, `Smoked Redgill` `470367`) on a level 55+ character in live WoW Forever (the **Eating and drinking** layout, **Any time** / **Buff order** / **Don't Use** aligned buff icons, Peace Tea / Venomous Smoothie switching, Well Fed gating, gold shine, and Stealth on Night Elf Druid were verified in game)
- Shadowmeld/class cooldown-expiry auto-switchback, `/canteen stealth` red alerts across overlap/class-only variants, and layouts on Night Elf Mage/Rogue/Warrior, Troll Rogue, and Troll Mage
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
- Optional UI sound alongside the red alert when Stealth ignores a press while stealthed ([issue #3](https://github.com/crabbiepants/Canteen/issues/3))
- Re-show the Low on supplies banner when opening a vendor that sells a supply category you're low on ([issue #14](https://github.com/crabbiepants/Canteen/issues/14))
