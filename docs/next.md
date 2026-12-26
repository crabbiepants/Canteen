# What's next

Last updated December 24, 2026. Keep this current: when something here is done or changes, update it in the same commit.

## Where things stand

- **1.0** is approved on CurseForge as an unlisted beta.
- **1.1** is approved on CurseForge (`Canteen-v1.1-forever.zip`).
- **The CurseForge page** is up to date for 1.1, with the 7 new screenshots and text from [curseforge-page.md](curseforge-page.md). The project is still unlisted.
- **The upload to CurseForge** ran for real on `v1.1` and succeeded. See [releasing.md](releasing.md).

## Planned

1. **`/canteen report`,** a box of text to paste into a bug report. The details are in [issue #2](https://github.com/crabbiepants/Canteen/issues/2). It says "planned for 1.1", but it isn't started or in the notes.
2. **Make the GitHub repo public.** Ask the owner how first: the plan is a fresh repo, not switching this one over. Then turn on GitHub's own rules for `main`: no force pushes, no deleting, straight history.
3. **Take "Unlisted" off on CurseForge,** when the owner says so.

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
