# Canteen

A World of Warcraft addon for WoW Forever (Interface 16001, Lua 5.1). It keeps three macros, for health, mana and bandages, pointed at the best consumables in your bags.

It does one thing and does it well. Setup is: drag three icons to your bars. Keep it that way.

## Start here

Everything you need is in this repo, whatever tool or computer you're on. Don't leave anything important only in a chat.

- [docs/next.md](docs/next.md): where things stand, what's planned, and what hasn't been tried in the game. Read it first, and keep it current.
- [docs/decisions.md](docs/decisions.md): what was decided and why, and what was left out. Check it before suggesting a feature, and add new decisions.
- [docs/releasing.md](docs/releasing.md): how a version gets from GitHub to CurseForge.
- [docs/curseforge-page.md](docs/curseforge-page.md): the text for the CurseForge page.

Two skills are plain instructions any tool can follow. If yours doesn't load them by itself, read the file:

- `.cursor/skills/see-game/SKILL.md`: take a picture of the running game to check how something looks.
- `.cursor/skills/update-pictures/SKILL.md`: keep the pictures in the readme and on CurseForge up to date.

`CLAUDE.md` only points here, so change this file and not that one. `.cursor/permissions.json` tells Cursor what it can do without asking. In any other tool, the rules here are what counts.

## Working with the owner

- Answer in plain words, short, with the point first. Say what changed and what to try in the game.
- Do the work instead of handing over steps. Use `gh` for GitHub, and the browser only for what can't be done another way.
- Look things up before saying them. If something was wrong, say so.
- Ask before force pushing, deleting files outside this project, or changing GitHub repo settings.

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
- AddonSim is the standard client simulator for addon development and testing here. Do not use `wow-ui-sim`; leave its source repository and local clone untouched.
- Add or update an AddonSim scenario in `sim/scenarios` for addon behavior that needs the Forever interface or client APIs. Run `bun addonsim test` and `bun addonsim check`; use `bun addonsim run <scenario>` while working and inspect the UI with `bun addonsim ui` or `bun addonsim shot` when needed. Review any stand-ins reported by `check` and try those paths in the game. These complement the Lua tests and don't replace checks in the game.
- After changing how something looks, and before every release, check the pictures with the `update-pictures` skill.
- After making addon changes and passing both tests, always copy `Canteen.lua`, `Canteen.toc`, `LICENSE.txt` and `Logo.tga` into the local WoW `_forever_/Interface/AddOns/Canteen` folder (including after version bumps in `Canteen.toc`).

### AddonSim setup

AddonSim comes from `https://github.com/crabbiepants/wow-client-sim`. Use an existing checkout, or clone it, then link it to Canteen:

```
# Only if a checkout isn't already present:
git clone https://github.com/crabbiepants/wow-client-sim.git /path/to/wow-client-sim
cd /path/to/wow-client-sim
bun install
bun link
cd /path/to/Canteen
bun link addonsim --save
bun install
```

`sim/addons/Canteen` links to the addon's files at the repository root so AddonSim loads it under the correct name. Don't run `bun addonsim init` at the repository root: it would use the worktree directory name as the addon's name.

On Windows, `tools\install.ps1` runs both and, if they pass, copies the addon into the game. On macOS, copy those four files to `/Applications/World of Warcraft/_forever_/Interface/AddOns/Canteen`. Then type `/reload`. Changes to `Canteen.toc` or `Logo.tga` need a game restart.

## On a new computer

You need Git, Lua 5.1 (as `lua`) and the [GitHub CLI](https://cli.github.com), signed in as `crabbiepants` and not a work account. The tests run anywhere. `tools\install.ps1` and `tools\see.ps1` need Windows and the game. On macOS, `tools/see.sh` does the same window capture (needs Screen Recording permission).

After cloning, run these once in the main folder. They set the right name on commits and turn on the checks in `tools/hooks`, which stop work emails, force pushes and merge commits:

```
git config user.name crabbiepants
git config user.email "$(git log -1 --format=%ae v1.0)"
git config core.hooksPath tools/hooks
git config pull.rebase true
git config merge.ff only
```

Never skip those checks with `--no-verify`.

## Files

- This folder is the original. Edit here, not in the game's AddOns folder.
- The addon is `Canteen.lua`, `Canteen.toc`, `LICENSE.txt` and `Logo.tga`. Only those go in the CurseForge zip, inside a folder named `Canteen`.
- Never edit the game's `WTF` folder while WoW is running.

## Git and releases

- Run the tests before every commit. Write commit messages as a short sentence about what changed for the player.
- Keep the history in a straight line, with no merge commits. Squash or rebase pull requests, and rebase a branch onto `main` instead of merging `main` into it.
- Commit, push, tag or upload to CurseForge only when asked.
- Everyday changes go straight to `main`. Use a branch for bigger experiments, and a pull request only if the owner wants to look it over.
- Pushing a `v` tag publishes to players, through `.github/workflows/release.yml`. Only do it when asked to release, and follow [docs/releasing.md](docs/releasing.md).
- Never put the CurseForge token, or any other key, in a file, a commit or a chat.
- New files that aren't part of the addon go in the `ignore` list in `.pkgmeta`.
- Don't put real names, email addresses or anything about an employer in the code, commits or public pages. The author is `crabbiepants`.
