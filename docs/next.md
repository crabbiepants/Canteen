# What's next

Last updated December 24, 2026. Keep this current: when something here is done or changes, update it in the same commit.

## Where things stand

- **1.0** is approved on CurseForge as an unlisted beta.
- **1.2** is released on CurseForge (`Canteen-v1.2-forever.zip`).
- **GitHub** (`crabbiepants/Canteen`) is public with branch protection on `main` (no force pushes, no deleting, linear history).
- **The CurseForge page** is up to date (including small stacks, separate healthstone/mana gem note, and the refreshed copy). The project is still unlisted.
- **The upload to CurseForge** ran for real on `v1.1` and `v1.2` and succeeded. See [releasing.md](releasing.md).

## Planned

1. **`/canteen report`,** a box of text to paste into a bug report. The details are in [issue #2](https://github.com/crabbiepants/Canteen/issues/2). It says "planned for 1.1", but it isn't started or in the notes.
2. **Take "Unlisted" off on CurseForge,** when the owner says so.

## Not seen in the game yet

The tests pass for these, but nobody has looked:

- Cold login with buff food like Jungle Stew already in your bags, confirming it appears without `/reload`
- The gold "Buff food is disabled" line in Don't Use, with Eat buff food on "Never"
- The order tooltip on "Best food" in the window
- Canteen's page in Options > AddOns
- Anything in a real battleground
- Mana gems, on a real mage

## Ideas without an answer

Don't build these without asking:

- Leave raw fish alone, since people cook it
- Move Stamina down the buff order for damage roles
- Take the counts, like "(4)", off Don't Use
