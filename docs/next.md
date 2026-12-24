# What's next

Last updated December 24, 2026. Keep this current: when something here is done or changes, update it in the same commit.

## Where things stand

- **1.0** is on CurseForge as an unlisted beta. It was still waiting for review when last checked, so look before you count on it.
- **1.1** is on `main` and tested, but not released. `Canteen.toc` still says 1.0. The draft notes are in `CHANGELOG.md`.
- **The CurseForge page** is waiting for 1.1. The new text is in [curseforge-page.md](curseforge-page.md).
- **The upload to CurseForge has never run for real.** The practice run passed, but it doesn't use the token. See [releasing.md](releasing.md).

## Planned

1. **Release 1.1,** when the owner says so and 1.0 is approved.
2. **`/canteen report`,** a box of text to paste into a bug report. The details are in [issue #2](https://github.com/crabbiepants/Canteen/issues/2). It says "planned for 1.1", but it isn't started or in the notes, so ask whether 1.1 waits for it.
3. **Make the GitHub repo public.** Ask the owner how first: the plan is a fresh repo, not switching this one over. Then turn on GitHub's own rules for `main`: no force pushes, no deleting, straight history.
4. **Take "Unlisted" off on CurseForge,** when the owner says so.

## Not seen in the game yet

The tests pass for these, but nobody has looked:

- The gold "Buff food is disabled" line in Don't Use, with Eat buff food on "Never"
- The order tooltip on "Best food" in the window
- Canteen's page in Options > AddOns
- Anything in a real battleground
- Mana gems, on a real mage

## Ideas without an answer

Don't build these without asking:

- Use up a small stack first when it's nearly as good, to free a bag slot
- Leave raw fish alone, since people cook it
- Move Stamina down the buff order for damage roles
- Take the counts, like "(4)", off Don't Use
