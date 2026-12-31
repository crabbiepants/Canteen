# Releasing Canteen to CurseForge

Follow the global `release-curseforge` skill in `wow-forever-devkit` for the full release workflow, copy-review gate, bad-release checks, and CurseForge page rules. This file keeps only Canteen-specific details.

## Canteen release details

| What | Where |
| --- | --- |
| Pipeline | `.github/workflows/release.yml` (supports `gh workflow run release.yml` for a no-upload dry run) |
| Packaging exclusions | `.pkgmeta` (dot-files/folders are excluded automatically) |
| Shipped zip contents | Only `Canteen.lua`, `Canteen.toc`, `LICENSE.txt`, and `Logo.tga` inside `Canteen/` |
| Version & project ID | `## Version` and `## X-Curse-Project-ID: 1897917` in `Canteen.toc` |
| Changelog | `CHANGELOG.md` (only the newest version under `## <version>`) |
| CurseForge token | `CF_API_KEY` secret in GitHub repo settings (never put in a file, commit, or chat) |
| CurseForge author site | https://authors.curseforge.com/#/projects/1897917/files |
| Pre-release checks | Run `update-pictures` (see [screenshots.md](screenshots.md)) if UI changed, and review "Not seen in the game yet" in [next.md](next.md) |
| Description text | [curseforge-page.md](curseforge-page.md) (keep aligned with `README.md`; update live page only after the new version is approved and downloadable) |
