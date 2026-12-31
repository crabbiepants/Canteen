---
name: update-pictures
description: Compares Canteen's pictures in the readme and on CurseForge with how it looks in the game now, and replaces the old ones. Use after changing the window, tooltips, glow or banner, before a release, or when the user says "update the pictures", "update the screenshots" or asks if they're up to date.
---

# Update the pictures

The originals are in `images`, and the readme shows all of these. Taking them uses `tools/see.sh` (macOS) or `tools/see.ps1` (Windows), so read the `see-game` skill first and follow its rules and troubleshooting steps: only look, never click or type in the game.

| File | Title on CurseForge | What the user opens |
| --- | --- | --- |
| `window.png` | Drag the buttons to your bars | Buttons tab. The icons only shine while they're off the bars |
| `buff-order.png` | Choose your buff food order | Buttons tab, Eat buff food on "When I'm not Well Fed", then Buff order |
| `glow.png` | Shines when buff food is next | The three buttons on the bars, with buff food and no Well Fed |
| `dont-use.png` | Pick what you don't want used | Don't Use tab, with one or two things turned off |
| `restock.png` | Choose when to restock | Restocking tab, then Test banner, dragged next to the window |
| `tooltip.png` | See what's next | Mouse on the Mana button on the bars, no keys showing |
| `well-fed.png` | Only in the readme | The same as `glow.png`, right after getting Well Fed |
| `fight.png` | Only in the readme | In combat, mouse on the Mana button |

The last two and `glow.png` are cut from the user's own Print Screens, since they're about timing.
"Show fewer tooltips" is unticked in all of them, because that's what new players see. The first two can come from one shot with Buff order open.

`before-after.png` is `glow.png` and `well-fed.png` side by side. It's only for the CurseForge page. Remake it when either one changes.

The owner's main PC also has copies named by title, like `6 See what's next.png`, in `OneDrive\OneNote notebooks\Canteen\Canteen pictures`. If that folder isn't there, skip it. `images` is what counts.

## 1. Find what's out of date

For each picture, see what changed since it was last saved:

```
git log -1 --format=%h -- images/window.png
git diff <that commit> -- Canteen.lua
```

Read the changes and list only the pictures they affect. A changed calculation or macro doesn't count. If nothing visible changed, say so and stop.

## 2. Take new ones

1. Check that the game has the same `Canteen.lua` as this folder. If not, install it, and ask the user to `/reload`.
2. Tell the user what to open for the first picture, and wait for them to say it's ready. One at a time, in the table's order.
3. Take the whole window, find Canteen in it, and cut the picture out of that same file. Its spot can change between shots. Use the old picture's framing, and its size if the game's UI scale hasn't changed. For the tooltip, use `--wait 5` (macOS) or `-Wait 5` (Windows).
4. Look at the result. Take it again if an edge is cut off, or if chat, names or anything else that isn't Canteen is in it.

## 3. Compare

Open the old and new pictures and compare by eye. Different items, counts and scenery don't matter, so don't compare pixels. Look for text, buttons, layout and colors that changed, and verify visual polish:

- Elements line up cleanly across rows and columns.
- Reasonable padding between text and button, dropdown, input, and panel borders.
- Nothing is cut off, clipped, or overlapping (including across different class/race layouts).
- Sections and controls follow a clear, logical flow and match WoW Forever's native look.

- **Looks the same:** keep the old one.
- **Looks different:** show the user both, and say what changed in a line.
- **Looks wrong:** it's a bug in the addon. Report it, and don't save the picture.

## 4. Replace

Once the user likes them, copy the new ones over `images` and the OneDrive copies. Check that the readme's descriptions of the pictures still fit. Commit only when asked.

CurseForge is public, so ask before changing it, and wait until the version in the pictures is the one players can download. There, in the browser, replace the picture in the gallery, keeping its title, caption and star. The description also uses pictures from the gallery, by link, so point those at the new ones before deleting the old ones. `docs/curseforge-page.md` shows which go where. Then check the page.

Finish by saying which pictures changed, which didn't, and which still need taking.
