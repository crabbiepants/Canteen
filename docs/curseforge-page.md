<!-- The text for Canteen's CurseForge page, ready for 2.0. It's the readme without the GitHub parts, so change both together. How to put it up is in releasing.md. -->

**Need health? Hit one button. Need mana? Hit the other.** You don't have to think about it.

Canteen keeps three auto-updating macros pointed at the best consumables in your bags: food, water, potions, healthstones, mana gems and bandages. Whether you need to eat, drink or heal in combat, they switch automatically when you find something better or run out.

![](../images/window.png)

## The buttons

- **Health:** your best food. In combat, your healthstone, then a healing potion.
- **Mana:** your best water. In combat, a mana potion. Mages use their mana gem first.
- **Bandage:** your best bandage, on you or on the friend under your mouse. Trolls use **Rapid Regeneration** first when it's ready (with a checkbox to turn it off if you'd rather save it). Pressing again while channeling doesn't cancel or restart it.

Rogues and Warriors (classes without mana) get a compact two-button layout (**Health** and **Bandage**) and leave any shared `MP (Canteen)` macro from mana alts untouched.

Rather save your potions? Under **Use in combat**, pick **Healthstone only** for Health, or **Nothing** for either one.

Rogues, Druids and Night Elves also get a **Stealth** dropdown under **Eating and drinking** (**Eat and stealth** under **Health** for Rogues and Warriors), starting at **Off**. Night Elf Rogues and Druids can pick **Shadowmeld, then Prowl/Stealth** or **Prowl/Stealth, then Shadowmeld**, with the other as a fallback on cooldown. Pressing again while stealthed is ignored so double-tapping won't break it.

Here they are in the middle of a fight. Mana and Health have switched to potions on their own:

![](../images/fight.png)

### See what's next

Point at a button on your bar. The tooltip lists what it will use, in order, from what's in your bags.

![](../images/tooltip.png)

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

On the left, buff food is next. On the right, you're Well Fed and it's back to plain food:

![](../images/before-after.png)

The buff order starts with what suits your class and talents. Pick another role, or drag the buffs into your own order. If you have the Forever Leveling BiS addon, Canteen uses its numbers for your level.

![](../images/buff-order.png)

### Don't Use

Saving something? Click it on the **Don't Use** tab, and your buttons leave it alone (even if you run out and pick up more later) until you click it again. Buffs line up in their own column with the matching icon from **Buff order**, and clicking an item skipped by **Don't Eat** opens **Buff order** and highlights the disabled buff. Items you aren't currently carrying stay remembered without cluttering the list.

![](../images/dont-use.png)

## Running low

There's an optional low supplies banner for when you're running short. It's off until you turn it on. In town, it lists what to restock. Anywhere else, it shows once when you're under half of what you like to carry, and never in combat. Click bandages on it to open First Aid.

![](../images/restock.png)

## Why I made it

I like simple addons that do one thing and do it well. A lot of the ones I tried were either a bit confusing to set up or didn't quite do what I wanted, so I built a straightforward one that looks like it came with the game.

## Good to know

- Canteen is made for WoW Forever, and only works in English.
- The game doesn't let macros change in combat. If something runs out or comes off cooldown mid-fight (like a healthstone or Rapid Regeneration), the button updates when the fight ends. For example, if your healthstone comes off cooldown during a fight, the macro can't know that and will use a potion instead because the healthstone wasn't ready when the fight started.
- Use your healthstone or mana gem from the Canteen button. Using it from a separate button won't move Canteen on to your potion during that fight. If you'd rather keep a separate button, turn it off on the **Don't Use** tab.
- Needs three free spots in your General macros (two for Rogues and Warriors; doesn't touch character-specific macros).
- No extra libraries or dependencies to install.
- I play a druid, so if you play a mage (mana gems), a rogue (Eat and stealth), a Night Elf (Shadowmeld), or a troll (Rapid Regeneration), let me know how they feel.
- If something's off, leave a comment with your class, level and what you pressed. "It's broken" is harder to fix.
- Open source under the MIT license.
