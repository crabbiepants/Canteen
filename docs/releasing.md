# Releasing to CurseForge

Pushing to `main` never reaches players. Pushing a tag like `v1.1` does, so only do it when the owner asks for a release.

```
push to main    ->  saved on GitHub, nothing else happens
push a v* tag   ->  checks  ->  tests  ->  zip  ->  CurseForge upload  ->  CurseForge review  ->  players
```

## The parts

| What | Where |
| --- | --- |
| The pipeline | `.github/workflows/release.yml` |
| What stays out of the zip | `.pkgmeta`. Files and folders starting with a dot are left out anyway |
| The version | `## Version` in `Canteen.toc` |
| What's new, as players see it | `CHANGELOG.md`, only the newest version |
| Which CurseForge project | `## X-Curse-Project-ID` in `Canteen.toc` (1897917) |
| The CurseForge token | The `CF_API_KEY` secret in the GitHub repo's settings |

GitHub builds the zip with [BigWigs' packager](https://github.com/BigWigsMods/packager), pinned to one version. It works out that this is a Forever addon from `Canteen.toc`.

## Steps

1. Check that CurseForge approved the last version.
2. Run the `update-pictures` skill, and go through "Not seen in the game yet" in [next.md](next.md).
3. Set the version in `Canteen.toc`.
4. Put the notes in `CHANGELOG.md` under `## <version>`, and show them to the owner.
5. Run both tests, commit and push to `main`.
6. Tag it and push the tag:

   ```
   git tag v1.1
   git push origin v1.1
   ```

7. Watch the run with `gh run watch`. It has to finish green.
8. Look at the file on CurseForge. It gets reviewed before players can download it.
9. Once they can, update the page (below) and [next.md](next.md).

## What stops a bad release

The run fails before uploading if:

- the tag doesn't match the version in `Canteen.toc`
- `CHANGELOG.md` has no notes for that version
- the token is missing. Without this check, the packager skips the upload and still says it worked
- either test run fails
- the zip has anything but `Canteen.lua`, `Canteen.toc`, `LICENSE.txt` and `Logo.tga`

If it failed before uploading, fix it, push to `main`, then move the tag: delete it here and on GitHub, and push it again. If the file did reach CurseForge, use a new version number instead.

**To practice,** run the workflow by hand: `gh workflow run release.yml`. It does everything except upload, and it doesn't check the version, notes or token.

## The token

It can upload as the owner, so only the owner makes or replaces it, on [CurseForge's token page](https://www.curseforge.com/account/api-tokens). It goes straight into the GitHub secret. Never put it in a chat, a file or a commit. A new repo needs the secret added again.

It hasn't been used yet, so the first real release is also its first test.

## The page itself

The pipeline only sends the file and its notes. CurseForge's API can't change the description or the pictures, so those are done in the browser, on the [author site](https://authors.curseforge.com/#/projects/1897917/files). Skip the unofficial tools that copy your browser login.

- The page's text is in [curseforge-page.md](curseforge-page.md). Change it there first, then on the site.
- The page should only show a version people can download.
- Check the live page before pasting over it, in case the owner edited it there.
- After saving, reload it. It can show the old text for a bit.
