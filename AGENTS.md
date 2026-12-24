# Canteen

A World of Warcraft addon for WoW Forever (Interface 16001, Lua 5.1). It keeps three macros, for health, mana and bandages, pointed at the best consumables in your bags.

It does one thing and does it well. Setup is: drag three icons to your bars. Keep it that way.

## Before you add anything

- Does it help someone eat, drink, heal or restock with these buttons? If not, it doesn't belong here. No junk selling, no unit frames, no extras.
- Can it work without a setting? A good default beats an option. Ask before adding a setting, a tab or a window.
- Ask before you remove or change how something works for people already using it.

## Native, no hacks

If it can't be done with what Blizzard supports, say so and leave it out. Don't work around it.

- Build with Blizzard's own templates, fonts, textures and dialogs, such as `ButtonFrameTemplate`, `PanelTabButtonTemplate`, `UIPanelButtonTemplate`, `WowStyle1DropdownTemplate`, `StaticPopupDialogs` and `GameFont*`. It should look like it came with the game.
- No libraries, custom skins or bundled fonts.
- Never replace or overwrite Blizzard functions or frames. Use `hooksecurefunc` or `HookScript`, and only when there's no event or API for it.
- Never touch action buttons themselves. The glow is our own frame on top.
- No one-press powershift macros. They can leave the action bar stuck.
- No tricks to get around combat lockdown, protected functions or secret values.
- Follow Blizzard's addon policy: free, readable code, no ads or donation requests in the game.

## Working with the API

- Check that a function, event or template exists in Forever before using it. Retail and Classic guides are often wrong here. Blizzard's code for Forever is on the `forever` branch of https://github.com/Gethe/wow-ui-source, with the API docs in `Interface/AddOns/Blizzard_APIDocumentationGenerated`.
- If you can't confirm something, say so. Don't guess at an API, item or spell ID.
- Macros can't change in combat. Work everything out before the fight, and check `InCombatLockdown()` before writing a macro or doing anything protected.
- Some values are secret in combat. Check with `issecretvalue` before comparing or doing math on them.
- Item data can load late. Ask for it and wait for the event. Don't assume it's there.
- Prefer events to polling. Bunch up busy events with `queue()` or a short `C_Timer.After`. `OnUpdate` is only for while something is being dragged.
- Use IDs instead of names where you can, since names change with the language. Reading item descriptions is the exception, and only works in English.

## Code

- Simple first. One job per function, clear names, no layers "for later".
- Keep the parts separate: reading items, choosing, writing macros, reminder, window. The window shows the plan. It doesn't decide what gets used.
- Everything is `local` except saved variables, slash commands and named frames, which start with `Canteen`.
- Lua 5.1 allows 200 locals at the top level of a file. Wrap helpers in `do ... end` if only one part needs them.
- Comments say why, in plain words, and stay short.
- Saved settings must keep working after an update. If one changes, convert the old value in `PLAYER_LOGIN`.
- Fix the cause, not the symptom. Delete code that's no longer used.

## Words people see

This goes for the window, tooltips, chat, the readme and CurseForge.

- Plain, friendly and short. A little snark is fine. No sales pitch, and nothing that sounds like a robot wrote it.
- Use the game's own words: "In combat", "Out of combat", "Well Fed".
- Say what happens and what to do about it.

## Testing

From the main folder, run both:

```
lua tests/canteen.lua
lua tests/canteen.lua MAGE
```

- Every fix or new behavior gets a check in `tests/canteen.lua`.
- The tests use a pretend WoW, so passing doesn't prove it works in the game. Say what still needs trying there.
- After changing how something looks, and before every release, check the pictures with the `update-pictures` skill.

On Windows, `tools\install.ps1` runs both and, if they pass, copies the addon into the game. Then type `/reload`. Changes to `Canteen.toc` or `Logo.tga` need a game restart.

## Files

- This folder is the original. Edit here, not in the game's AddOns folder.
- The addon is `Canteen.lua`, `Canteen.toc`, `LICENSE.txt` and `Logo.tga`. Only those go in the CurseForge zip, inside a folder named `Canteen`.
- Never edit the game's `WTF` folder while WoW is running.

## Git and releases

- Run the tests before every commit. Write commit messages as a short sentence about what changed for the player.
- Keep the history in a straight line, with no merge commits. Squash or rebase pull requests, and rebase a branch onto `main` instead of merging `main` into it.
- Commit, push, tag or upload to CurseForge only when asked.
- To release, set the version in `Canteen.toc`, put that version's notes in `CHANGELOG.md` (only the newest version goes in there), and push a matching tag like `v1.1`. `.github/workflows/release.yml` tests it and uploads it to CurseForge.
- Pushing a `v` tag publishes to players. Only do it when asked to release. To practice, run the Release workflow by hand. It never uploads.
- New files that aren't part of the addon go in the `ignore` list in `.pkgmeta`.
- Don't put real names, email addresses or anything about an employer in the code, commits or public pages. The author is `crabbiepants`.
