# Canteen

A World of Warcraft addon for WoW Forever (Interface 16001, Lua 5.1). It keeps up to three macros—health, mana (for mana-using classes) and bandages—pointed at the best consumables in your bags (Rogues and Warriors omit Mana).

It does one thing and does it well. Setup is: drag the icons to your bars. Keep it that way.

## Start here

Everything you need is in this repo, whatever tool or computer you're on. Don't leave anything important only in a chat.

- The globally installed `wow-addons` plugin rules in `crabbiepants/wow-addons-plugin/rules/AGENTS.md` are authoritative for cross-addon testing, release and Git policy. These local files add Canteen-specific details and must not contradict it. If the two disagree, follow the plugin and update this file in the same change.
- [docs/next.md](docs/next.md): where things stand, what's planned, and what hasn't been tried in the game. Read it first, and keep it current.
- [docs/decisions.md](docs/decisions.md): what was decided and why, and what was left out. Check it before suggesting a feature, and add new decisions.
- [docs/releasing.md](docs/releasing.md): how a version gets from GitHub to CurseForge.
- [docs/curseforge-page.md](docs/curseforge-page.md): the text for the CurseForge page.

Two skills are plain instructions any tool can follow. If yours doesn't load them by itself, read the file:

- `.cursor/skills/see-game/SKILL.md`: take a picture of the running game to check how something looks.
- `.cursor/skills/update-pictures/SKILL.md`: keep the pictures in the readme and on CurseForge up to date.

`CLAUDE.md` and `.github/copilot-instructions.md` only point here, so change this file and not those. `.cursor/permissions.json` tells Cursor what it can do without asking. In any other tool, the rules here are what counts.

## Working with the owner

- Answer in plain words, short, with the point first. Say what changed and what to try in the game.
- Do the work instead of handing over steps. Use `gh` for GitHub, and the browser only for what can't be done another way.
- Look things up before saying them. If something was wrong, say so.
- Ask before force pushing, deleting files outside this project, or changing GitHub repo settings.

## Before you add anything

- **Critique every feature against the goal:** Is it simple, native-looking, and simple to use? Put yourself in the shoes of a player expecting consistent, do-everything buttons for more HP, more Mana, and bandages (channeled healing with its own cooldown), plus an optional restocking alert (off by default). If it doesn't help someone eat, drink, heal or restock with these buttons, it doesn't belong here. No junk selling, no unit frames, no extras.
- **Can it work without a setting?** A good default beats an option. Ask before adding a setting, a tab or a window.
- **Backward compatibility is paramount:** Never change existing addon behavior just because of a new feature. Any behavior change without user opt-in is a breaking change—ask before changing or removing how something works for existing players, default new behavior-changing options off, and migrate saved settings cleanly in `PLAYER_LOGIN`.
- **Stop scope creep:** Stay focused on the current feature. If the work starts going off the rails, pause, call back to the owner, and suggest a separate future story instead of bloating the current focus.

## Native, no hacks

If it can't be done with what Blizzard supports, say so and leave it out. Don't work around it.

- Build with Blizzard's own templates, fonts, textures and dialogs, such as `ButtonFrameTemplate`, `PanelTabButtonTemplate`, `UIPanelButtonTemplate`, `WowStyle1DropdownTemplate`, `StaticPopupDialogs` and `GameFont*`. It should look like it came with the game.
- Follow Blizzard's WoW Forever UI design cues: keep elements aligned on a consistent grid, leave comfortable breathing room between text and button/input borders (standard 22px button height, 8–12px panel insets, never cramming labels against arrows or frames), make sure nothing clips or gets cut off across class/race variants, and keep controls in a clear, logical top-to-bottom flow (what the button does → how it behaves → secondary actions).
- No libraries, custom skins or bundled fonts.
- Never replace or overwrite Blizzard functions or frames. Use `hooksecurefunc` or `HookScript`, and only when there's no event or API for it.
- Never mutate, hook, or parent directly onto Blizzard's action buttons themselves. Keep glows as our own overlay frames parented to the button's parent bar (`button:GetParent()`, falling back to `UIParent`) so they hide and fade with the action bar.
- No one-press powershift macros. They can leave the action bar stuck.
- No tricks to get around combat lockdown, protected functions or secret values.
- Follow Blizzard's addon policy: free, readable code, no ads or donation requests in the game.

## Working with the API

- This is **WoW Forever**, not Classic or Retail. Never assume APIs, events, templates, spells, items or stats behave like Classic or Retail. WoW Forever changes often with updates, so verify against a current Forever reference before using anything—check the `forever` branch of https://github.com/Gethe/wow-ui-source (with API docs in `Interface/AddOns/Blizzard_APIDocumentationGenerated`) and confirm in the live Forever game.
- If you can't confirm something, say so. Don't guess at an API, item, spell ID or stat.
- Macros can't change in combat. Work everything out before the fight, and check `InCombatLockdown()` before writing a macro or doing anything protected.
- Some values are secret in combat. Check with `issecretvalue` before comparing or doing math on them.
- Item and spell data can load late (and tooltip `"Use:"` lines can lag behind). Ask for it, wait for the event (`ITEM_DATA_LOAD_RESULT` / `SPELL_DATA_LOAD_RESULT`), and don't assume it's there.
- Prefer events to polling. Bunch up busy events with `queue()` or a short `C_Timer.After`. `OnUpdate` is only for while something is being dragged.
- Use IDs instead of names where you can, since names change with the language. Reading item descriptions (and a few English spell/aura lookups like `"Well Fed"` and hide/racial spells) is the exception, and only works in English.

## Code

- Simple first. One job per function, clear names, no layers "for later".
- Keep the parts separate: reading items, choosing, writing macros, reminder, window. The window shows the plan. It doesn't decide what gets used.
- Everything is `local` except saved variables, slash commands and named frames, which start with `Canteen`.
- Lua 5.1 allows 200 locals at the top level of a file. Wrap helpers in `do ... end` if only one part needs them.
- Comments say why, in plain words, and stay short.
- Saved settings must keep working after an update. If one changes, convert the old value in `PLAYER_LOGIN`.
- Fix the cause, not the symptom. Delete code that's no longer used.

## Performance and memory

Keep CPU, memory, and garbage collection low—especially during combat, looting, aura churn, and idle play.

- **Build and load lazily:** Don't create frames, tabs, textures, or feature state until actually needed. Build windows, panels, and heavy tabs on first open/show (like `buildWindow`/`buildOrderPanel`, FishingCompanion's deferred `buildCustomPage` / lazy `MapCard`, and Formwise's lazy `OnShow` options pages), and never create widgets or run lookups for features/classes/races that don't apply.
- **Keep GC pressure low in hot paths:** Avoid throwaway tables (`ipairs({ a, b })`, `{ unpack(...) }`, `pairs({ ... })`) and per-call closures inside frequent event handlers or refreshes. Hoist constant tables to module scope (like Formwise's `ROUNDED_CORNERS`), unroll tiny fixed-element loops, and update cached/scratch tables in place (like Formwise's `anchorRects` and cached callbacks).
- **Cache smartly, invalidate cleanly:** Fast-reject irrelevant items via `C_Item.GetItemInfoInstant` before reading tooltips, cache expensive WoW API lookups (like item descriptions in `known` or Formwise's cached trait `nodeID`), and clear stale cache entries unconditionally on state-change events without rebuilding unaffected data.
- **Dispose of timers, scripts, events, and animations properly:**
  - Prefer native `AnimationGroup`s (stopped when hidden or inactive, like Formwise's `Combo.lua`) over `OnUpdate`. Whenever `OnUpdate` is used, detach it (`SetScript("OnUpdate", nil)`, like FishingCompanion's `Overlay.lua`) the moment it finishes.
  - Cancel and `nil` out `C_Timer.NewTimer` / `C_Timer.NewTicker` handles when replaced, hidden, or finished (like FishingCompanion's `sessionTimer`/`releaseTimer`/`tourneyTicker` and Formwise's self-stopping on-demand tickers).
  - Register events only when relevant—gate by class, race, and enabled settings (dynamically registering/unregistering optional events as settings toggle, like Formwise, and unregistering one-shot startup events like `ADDON_LOADED`).
  - Reuse pooled UI rows/frames (hiding extras) instead of creating new frames or textures on each refresh.
- **Avoid inefficient loops and no-op work:** Bucket/filter in a single pass instead of repeated `O(n²)` scans or copying whole lists per category; hoist loop invariants; skip hidden tabs/windows and unchanged updates early (like Formwise's `Options.Refresh` skipping hidden pages and `SPELLS_CHANGED` skipping no-op refreshes).
- **Measure and report optimizations:** Verify CPU and memory wins with an in-Lua before/after benchmark (`os.clock()` plus `collectgarbage("collect")`, `collectgarbage("stop")`, and `collectgarbage("count")`, as in `Formwise/tests/standalone/test_formwise.lua`), and report clear before/after numbers (time, memory/allocations, and hot API call counts) back to the owner.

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
- `bun run test` or `bun run test:lua` runs both standalone Lua checks. CI (`.github/workflows/lua-tests.yml`) also runs `luac5.1 -p` syntax checks across `Canteen.lua`, `tests/canteen.lua` and `tests/load.lua`.
- `tests/load.lua` is the `wow-ui-sim` client-level smoke test. Simulator behavior tests belong under `tests/*.lua` and should cover TOC loading, addon globals, slash commands, frames, events and SavedVariables that the standalone Lua harness cannot cover.
- `.github/workflows/wow-ui-sim.yml` calls the pinned `osso/wow-ui-sim@v0.1.43` action directly (`addon: Canteen`, `image-tag: 0.1.43`), because `Canteen` is a public repo and cannot call the private reusable workflow in `crabbiepants/wow-addons-plugin`. Keep the pinned version aligned with `wow-addons-plugin/rules/AGENTS.md` and `package.json`.
- Run the pinned simulator image locally with `bun run test:sim` (uses Docker and `--platform linux/amd64` on Apple Silicon). Run both the standalone Lua tests and `bun run test:sim` before syncing or committing when code, `Canteen.toc`, tests, or test workflows change—skip them for docs-only or other non-functional edits. When tests apply and Docker or the simulator isn't available, report it explicitly and never silently count it as passing.
- The ordinary published `wow-ui-sim` build is Retail unless its profile is explicitly identified as `wowforever`. Do not claim a Retail run proves WoW Forever compatibility. Keep a final live Forever check for client-specific APIs, combat/protection, assets and edge cases.
- After changing how something looks, and before every release, check the pictures with the `update-pictures` skill.

**Standard setup (link once per computer):** run `./tools/link.sh` on macOS or `.\tools\link.ps1` on Windows to link `_forever_/Interface/AddOns/Canteen` to this repo (and remove or ignore Canteen in the CurseForge app on that machine). Then `/reload` picks up Lua changes.

**Fallback (unlinked setup):** after passing the tests, copy `Canteen.lua`, `Canteen.toc`, `LICENSE.txt` and `Logo.tga` into `_forever_/Interface/AddOns/Canteen` (including after version bumps in `Canteen.toc`). On Windows, `tools\install.ps1` runs both Lua tests and copies the four files (or skips copying if already linked); on macOS, copy them to `/Applications/World of Warcraft/_forever_/Interface/AddOns/Canteen`. Then type `/reload`. Changes to `Canteen.toc` or `Logo.tga` need a game restart.

## On a new computer

You need Git, Lua 5.1 (as `lua`) and the [GitHub CLI](https://cli.github.com), signed in as `crabbiepants` and not a work account. Bun and Docker are optional (for `bun run test` and local `bun run test:sim` runs). The tests run anywhere. `tools\link.ps1`, `tools\install.ps1` and `tools\see.ps1` need Windows and the game. On macOS, `tools/link.sh` links the addon and `tools/see.sh` captures the game window (needs Screen Recording permission).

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

- Before committing changes to code, `Canteen.toc`, tests, or test workflows, run the standalone Lua tests and `bun run test:sim` (report explicitly if Docker isn't available). Docs-only and other non-functional edits don't need test runs. Write commit messages as a short sentence about what changed for the player.
- Keep the history in a straight line, with no merge commits and no stacked PRs (`.github/workflows/require-main-base.yml` requires PRs to target `main`). Squash or rebase pull requests, and rebase a branch onto `main` instead of merging `main` into it.
- Commit, push, tag or upload to CurseForge only when asked.
- Commit straight to `main` for small, verified changes in single-agent sessions where the owner is watching. Use a pull request for larger or riskier changes, parallel work, multi-repo sweeps, or anything that should pass CI (`.github/workflows/lua-tests.yml`, `wow-ui-sim.yml`, and automated review in `gemini-review.yml`) before landing on a linked `main`.
- Pushing a `v` tag publishes to players, through `.github/workflows/release.yml`. Only do it when asked to release, and follow [docs/releasing.md](docs/releasing.md).
- Never put the CurseForge token, or any other key, in a file, a commit or a chat.
- New non-dot files or folders that aren't part of the addon go in the `ignore` list in `.pkgmeta` (dot-files and dot-folders are excluded automatically).
- Don't put real names, email addresses or anything about an employer in the code, commits or public pages. The author is `crabbiepants`.
