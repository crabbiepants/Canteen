# What's next

Last updated December 28, 2026. Keep this current: when something here is done or changes, update it in the same commit.

## Where things stand

- **1.4** is releasing to CurseForge (`Canteen-v1.4-forever.zip`): adds optional `Eat and Stealth` / `Eat and Prowl in Cat Form` with red alert text for Rogues and Druids, removes the inline icon from Options > AddOns, and cleans up internal scoping and caching.
- **GitHub** (`crabbiepants/Canteen`) is public with branch protection on `main` (no force pushes, no deleting, linear history).
- **`wow-ui-sim` smoke coverage** checks that the TOC loads and the Canteen slash command is registered through the shared plugin workflow. Its default published image is Retail, so macro, specialization and other Forever-specific paths still need checking in the live game.
- **The CurseForge page** is **public** and updated for 1.4 from [curseforge-page.md](curseforge-page.md).
- **The upload to CurseForge** ran for real on `v1.1`, `v1.2`, and `v1.3` and succeeded. See [releasing.md](releasing.md).

## Planned

1. **`/canteen report`,** a box of text to paste into a bug report. The details are in [issue #2](https://github.com/crabbiepants/Canteen/issues/2). It says "planned for 1.1", but it isn't started or in the notes.

## Not seen in the game yet

The tests pass for these, but nobody has looked:

- `Eat and Stealth` on a Rogue and `Eat and Prowl in Cat Form` on a Druid (confirming `/use` followed by `!Stealth`/`!Prowl` keeps you seated and eating, `/canteen stealth` shows the red `UIErrorsFrame` alert and `/stopmacro` keeps the food icon on `#showtooltip`, and Druid layout / Troll Rogue window height look right)
- Troll Rapid Regeneration paired with bandages and "Friend under mouse" in game (solo casting, layout, `/stopmacro [channeling]`, and macro rename were verified on a level 1 Troll)
- Cold login with buff food like Jungle Stew already in your bags, confirming it appears without `/reload`
- The gold "Buff food is disabled" line in Don't Use, with Eat buff food on "Never"
- The order tooltip on "Best food" in the window
- Canteen's page in Options > AddOns
- Anything in a real battleground
- Mana gems, on a real mage
- Canteen's temporary and persistent action-bar glows staying hidden when Fishing Companion fades the interface

## Ideas without an answer

Don't build these without asking:

- Leave raw fish alone, since people cook it
- Move Stamina down the buff order for damage roles
- Take the counts, like "(4)", off Don't Use
- Optional UI sound alongside the red alert when Eat and Stealth/Prowl ignores a press while hidden ([issue #3](https://github.com/crabbiepants/Canteen/issues/3))
- Extend Druid Cat Form Prowl to MP (Canteen) when drinking while already in Cat Form
