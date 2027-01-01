# Canteen

A World of Warcraft addon for WoW Forever (Interface 16001, Lua 5.1). It keeps up to three macros—health, mana (for mana-using classes) and bandages—pointed at the best consumables in your bags (Rogues and Warriors omit Mana).

It does one thing and does it well. Setup is: drag the icons to your bars. Keep it that way.

## Start here

- The globally installed `wow-addons` plugin rules in `crabbiepants/wow-forever-devkit/rules/AGENTS.md` are authoritative for cross-addon policy (owner workflow, product/backward-compatibility discipline, native WoW Forever UI & API rules, performance/memory, testing, AddOns sync, and Git/release standards). This file adds Canteen-specific details and must not contradict it.
- Global skills (`bootstrap-addon`, `see-game`, `update-pictures`, `release-curseforge`, `code-review`, `create-story`) live in `wow-forever-devkit`.
- [docs/next.md](docs/next.md): where things stand, what's planned, and what hasn't been tried in the game. Read it first, and keep it current.
- [docs/decisions.md](docs/decisions.md): what was decided and why, and what was left out. Check it before suggesting a feature, and add new decisions.
- [docs/releasing.md](docs/releasing.md): Canteen-specific release details (project ID, shipped files, page links).
- [docs/curseforge-page.md](docs/curseforge-page.md): the text for the CurseForge page.
- [docs/screenshots.md](docs/screenshots.md): screenshot shot list, framing rules, and optional local mirror path.

`CLAUDE.md` and `.github/copilot-instructions.md` only point here, so update this file rather than those.

## Goal and scope

- Critique every feature through the eyes of a player expecting consistent, simple, native, do-everything buttons for **more HP**, **more Mana** (for mana-using classes), and **bandages** (channeled healing with its own cooldown), plus an **optional restocking alert** (off by default).
- If it doesn't help someone eat, drink, heal, or restock with these buttons, leave it out. No junk selling, no unit frames, no extras.
- No external libraries, custom skins, or bundled fonts.
- No one-press powershift macros—they can leave the action bar stuck.

## Canteen architecture and constraints

- **Keep the parts separate:** reading items, choosing, writing macros, reminder, window. The window displays the plan; it doesn't decide what gets used.
- **Globals:** everything is `local` except `CanteenDB`, slash commands, and named frames starting with `Canteen`.
- **English-only parsing exception:** Canteen reads item descriptions (`"Use:"` lines) and a few English spell/aura names (`"Well Fed"` and hide/racial spells) instead of hardcoded item ID lists so new consumables work automatically; this only works in English.
- **Busy events:** bunch up bursts with `queue()` or a short `C_Timer.After`; `OnUpdate` is only attached while dragging in the buff-order panel.
- **Migrations:** convert any changed saved setting cleanly in `PLAYER_LOGIN`.
- **Distributable files:** `Canteen.lua`, `Canteen.toc`, `LICENSE.txt`, and `Logo.tga` (packaged inside a `Canteen` folder).

## Testing, sync, and workflows

Run both standalone Lua checks from the repo root (or `bun run test` / `bun run test:lua`):

```sh
lua tests/canteen.lua
lua tests/canteen.lua MAGE
```

- Every fix or new behavior gets a check in `tests/canteen.lua`.
- CI (`.github/workflows/lua-tests.yml`) also runs `luac5.1 -p` across `Canteen.lua`, `tests/canteen.lua`, and `tests/load.lua`.
- `tests/load.lua` is the `wow-ui-sim` smoke test. Run locally with `bun run test:sim` (prefers native `WoW Sim Forever.app` when installed, falling back to the pinned WoW Forever Docker image with `--platform linux/amd64` on Apple Silicon).
- `.github/workflows/wow-ui-sim.yml` calls the shared `crabbiepants/wow-forever-devkit` reusable workflow (`addon: Canteen`). Keep `package.json`'s fallback Docker image tag aligned with `wow-forever-devkit`.
- **Link once per computer:** `./tools/link.sh` (macOS) or `.\tools\link.ps1` (Windows). **Fallback when unlinked:** on Windows, `tools\install.ps1` runs both Lua tests and copies the four distributable files (skipping copy if already linked); on macOS, copy the four files to `/Applications/World of Warcraft/_forever_/Interface/AddOns/Canteen`.
- **Repo hooks (run once after cloning):**
  ```sh
  git config core.hooksPath tools/hooks
  ```
  (Together with the global `user.name crabbiepants`, noreply email, `pull.rebase true`, and `merge.ff only` setup; `tools/hooks` blocks work emails, force pushes, and merge commits.)
- **GitHub workflows:** PRs must target `main` (`require-main-base.yml`) and run `lua-tests.yml`, `wow-ui-sim.yml`, and non-blocking `gemini-review.yml`; `v*` tags publish via `release.yml`.
