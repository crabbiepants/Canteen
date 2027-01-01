<p align="center">
  <img src="images/logo.png" alt="Canteen's logo, an orange canteen" width="120">
</p>

<h1 align="center">Canteen</h1>

<p align="center">
  One button for health, one for mana. It works out the rest.<br>
  An addon for World of Warcraft: Forever.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#setup">Setup</a> ·
  <a href="#how-it-picks">How it picks</a> ·
  <a href="#good-to-know">Good to know</a>
</p>

Canteen keeps three auto-updating macros pointed at the best consumables in your bags: food, water, potions, healthstones, mana gems and bandages. Whether you need to eat, drink or heal in combat, they switch automatically when you find something better or run out.

<p align="center">
  <img src="images/window.png" alt="The Canteen window, with buttons for health, mana and bandages" width="600">
</p>

## Install

Get it from [CurseForge](https://www.curseforge.com/wow/addons/canteen).

To install it by hand, put `Canteen.lua`, `Canteen.toc` and `Logo.tga` in `World of Warcraft\_forever_\Interface\AddOns\Canteen`, then restart the game.

## The buttons

| Button | Out of combat | In combat |
| --- | --- | --- |
| **Health** | Your best food | Healthstone, then healing potion |
| **Mana** | Your best water | Mana potion. Mages use their mana gem first |
| **Bandage** | Your best bandage | The same |

- Rogues and Warriors (classes without mana) get a compact two-button layout (**Health** and **Bandage**) and leave any shared `MP (Canteen)` macro from mana alts untouched.
- Rather save your potions? Under **Use in combat**, pick **Healthstone only** for Health, or **Nothing** for either one.
- Bandages go on you, or on the friend under your mouse if you prefer. Trolls use **Rapid Regeneration** first when it's ready (with a checkbox to turn it off if you'd rather save it). Pressing again while channeling doesn't cancel or restart it.
- Rogues, Druids and Night Elves get a **Stealth** dropdown under **Eating and drinking** (**Eat and stealth** under **Health** for Rogues and Warriors), starting at **Off**. Night Elf Rogues and Druids can pick **Shadowmeld, then Prowl/Stealth** (to keep Stealth or Prowl ready for moving or combat) or **Prowl/Stealth, then Shadowmeld**, with the other as a fallback on cooldown. Pressing again while stealthed is ignored so double-tapping won't break it.

Here they are in the middle of a fight. Mana and Health have switched to potions on their own:

<p align="center">
  <img src="images/fight.png" alt="The action bar in combat, with the Mana and Health buttons showing potions and the Mana button's tooltip open" width="640">
</p>

### See what's next

Point at a button on your bar. The tooltip lists what it will use, in order, from what's in your bags.

<p align="center">
  <img src="images/tooltip.png" alt="The Mana button's tooltip, listing your drinks in order and the mana potion for combat" width="480">
</p>

## Setup

1. Log in. The Canteen window opens by itself the first time. After that, type `/canteen`.
2. Drag the three icons onto your action bars.
3. Want a keybind? Click the key button beside an icon, point at the glowing button on your bar and press the key.

That's all you need to know. The rest is here if you're curious, or picky about your food.

## How it picks

1. In a battleground, that battleground's food and water go first, since they're useless anywhere else.
2. Conjured food and water (like mage food and mage water) go next, because they're free.
3. After that, it's whatever restores the most.

To free up bag space, a small stack of food or water (5 or fewer) within 15% of the best in the same tier goes first. Potions that restore more than your full health or mana go last, so they aren't wasted. If your healthstone is on cooldown when a fight starts, your potion goes first. Anything you can't use yet is skipped.

### Buff food and drinks

Canteen leaves buff food and drinks alone until you say otherwise. Under **Eating and drinking** (**Eat buff food** under Health for Rogues and Warriors), set **Buff items** to **When I'm not Well Fed**, and it uses buff food on **Health** and buff drinks on **Mana** first (including non-Well Fed stat-buff consumables like Blessed Sunfruit Juice and Root Tea), then goes back to plain food and water once you have an active food-slot buff. Pick **Any time** to mix them in like plain food and water. Your bar buttons shine gold when a buff item is next, including the buff's last 30 seconds so you can refresh it before it drops.

<table align="center">
  <tr>
    <td align="center"><img src="images/glow.png" alt="The Health button shining, with buff food on it" width="285"></td>
    <td align="center"><img src="images/well-fed.png" alt="The Health button with plain bread on it, not shining" width="285"></td>
  </tr>
  <tr>
    <td align="center"><b>Not Well Fed:</b> buff food is next</td>
    <td align="center"><b>Well Fed:</b> back to plain food</td>
  </tr>
</table>

The buff order starts with what suits your class and talents. Pick another role, or drag the buffs into your own order. If you have the Forever Leveling BiS addon, Canteen uses its numbers for your level.

<p align="center">
  <img src="images/buff-order.png" alt="The buff order list, open beside the Canteen window" width="720">
</p>

### Don't Use

Saving something? Click it on the **Don't Use** tab, and your buttons leave it alone (even if you run out and pick up more later) until you click it again. Buffs line up in their own column with the matching icon from **Buff order**, and clicking an item skipped by **Don't Eat** opens **Buff order** and highlights the disabled buff. Items you aren't currently carrying stay remembered without cluttering the list.

<p align="center">
  <img src="images/dont-use.png" alt="The Don't Use tab, listing everything your buttons can use, with some items crossed out" width="600">
</p>

## Running low

There's an optional low supplies banner for when you're running short. It's off until you turn it on. In town, it lists what to restock. Anywhere else, it shows once when you're under half of what you like to carry, and never in combat. Click bandages on it to open First Aid.

<p align="center">
  <img src="images/restock.png" alt="The Restocking tab, with the Low on supplies banner beside it" width="720">
</p>

## Why I made it

I like simple addons that do one thing and do it well. A lot of the ones I tried were either a bit confusing to set up or didn't quite do what I wanted, so I built a straightforward one that looks like it came with the game.

## Good to know

- Canteen is made for WoW Forever, and only works in English.
- The game doesn't let macros change in combat. If something runs out or comes off cooldown mid-fight (like a healthstone or Rapid Regeneration), the button updates when the fight ends. For example, if your healthstone comes off cooldown during a fight, the macro can't know that and will use a potion instead because the healthstone wasn't ready when the fight started.
- Use your healthstone or mana gem from the Canteen button. Using it from a separate button won't move Canteen on to your potion during that fight. If you'd rather keep a separate button, turn it off on the **Don't Use** tab.
- Needs three free spots in your General macros (two for Rogues and Warriors; doesn't touch character-specific macros).
- No extra libraries or dependencies to install.
- I play a druid, so if you play a mage (mana gems), a rogue (Eat and stealth), a Night Elf (Shadowmeld), or a troll (Rapid Regeneration), let me know how they feel.

## Something's off?

[Tell me about it](https://github.com/crabbiepants/Canteen/issues/new/choose). There's a short form that asks for your class, your level and what you pressed. "It's broken" is harder to fix.

## For developers

The addon is one file, `Canteen.lua`. The standalone Lua tests run it against a pretend WoW. From the main folder:

```
lua tests/canteen.lua
lua tests/canteen.lua MAGE
```

The globally installed `wow-addons` plugin is authoritative for cross-addon testing, release and Git policy. This README and the local project docs add Canteen-specific details and must not contradict that ruleset.

`bun run test` runs the same two checks through the package script, and `bun run test:sim` runs `tests/load.lua` locally using native `WoW Sim Forever.app` when installed, falling back to the pinned `ghcr.io/crabbiepants/wow-ui-sim-forever` Docker image. `tests/load.lua` is run in CI through the shared `wow-forever-devkit` workflow in `.github/workflows/wow-ui-sim.yml`. Keep the Lua tests: simulator smoke coverage does not replace them or trying changes in the game.

Both CI and local runs use the **WoW Forever (`16001`)** profile. Even on the Forever profile, a final live WoW Forever check is still needed for combat lockdown, secret values, and in-game visuals/assets. See [AGENTS.md](AGENTS.md) for the full policy and sync rules.

## License

[MIT](LICENSE.txt)
