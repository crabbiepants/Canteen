# Decisions

What was decided and why, so nobody has to work it out again. If you want to change one of these, ask first. When a new one is made, add it here.

## The idea

You don't have to think about it. Hit one button when you need health, and another when you need mana. It has to be simple to set up and work out of the box. Settings are there for people who want them, and have to be easy to understand.

Plenty of addons keep "best food" macros up to date, and a few also switch in combat. Canteen's difference is how little there is to set up, so extra features cost more than they look.

## How the buttons work

- **Two smart buttons, plus bandages.** One button for both health and mana was dropped, because in a fight it would use up both potions at once. Bandages have their own button, since you use them at a different time. Rogues and Warriors (classes without mana) omit the Mana section, the Restocking Mana column, and `MP (Canteen)` macro writes altogether — never deleting an existing `MP (Canteen)` macro, since General macros are account-wide and deleting it would wipe it off mana alts' action bars.
- **General macros, not character-specific.** You get 120 General macro slots, while character-specific slots are much tighter and classes with stance/mouseover macros fill them fast. Canteen updates the shared macros on login for whoever you're on, and moving to character-specific macros would force every existing player to re-drag every button on every character.
- **Healthstone before potion.** There's no good reason to want it the other way around, so there's no setting for it. The potion only goes first while the healthstone is on cooldown.
- **The strongest potion, not the smallest.** One that restores more than your full health or mana goes last. How much you're missing can't count: the macro is locked once the fight starts.
- **Conjured food and water go before bought.** They're free, and gone when you log out.
- **Battleground food and water go first of all in that battleground.** Potions and bandages still go by strength, because battleground ones can be weaker. There, they only win a tie.
- **Same strength:** the smaller stack goes first, to free up a bag slot.
- **Small stacks of food and water:** a stack of 5 or fewer within 15% of the best in the same tier (same buff, battleground, conjured) goes first, to free a bag slot. Potions, bandages, healthstones and mana gems stay strictly strongest.
- **Troll Rapid Regeneration on the Bandage button:** Trolls get a "Use Rapid Regeneration" checkbox (on by default) that puts Rapid Regeneration ahead of bandages when it's ready, since it acts like a free self-bandage. Other racials (like Cannibalize, which needs a nearby corpse) and class defensives stay out.
- **Eat/drink and hide on Health and Mana:** Rogues, Druids and Night Elves get a `Hide` dropdown on Health, and mana-using classes among them get a separate one on Mana, both starting at `Off`. Overlap choices show the full sequence: `Shadowmeld, then Prowl/Stealth` or `Prowl/Stealth, then Shadowmeld`. The controls are independent so adding drinking support cannot surprise an existing user by making Mana hide when only Health was enabled. An existing enabled Stealth/Prowl choice migrates to class-first; fresh overlap priorities start at Shadowmeld-first. The other eligible ability is the fallback when the first is on cooldown, and a timer swaps back once the cooldown expires. Hidden presses are always ignored (with a red `UIErrorsFrame` alert), and Druids still look up Cat Form's stance slot dynamically for Prowl. Engineering effects such as the Gnomish Cloaking Device stay out: they are equipped item effects with long cooldowns, not equivalent hiding spells, and work differently around forms.
- **Items are read from their descriptions, not a list of IDs.** New items work without an update. The cost is that it only works in English.
- **Buff food is off until you turn it on.** People save it. With "When I'm not Well Fed", it goes by the buff and not by how much it restores, and counts the buff as gone in its last 30 seconds.
- **The buff order starts from your talents.** If Forever Leveling BiS is installed, its numbers are used instead. It's optional, and Canteen has to work without it.
- **Don't Use remembers items** after they leave your bags, until you turn them back on—but only lists what's currently in your bags so old items don't clutter the tab or vanish unexpectedly when re-enabled.

## How it looks and talks

- **Macro names start with the short label:** `HP (Canteen)`, `MP (Canteen)`, and `Band (Canteen)` instead of `Canteen *`, so action bar buttons don't all truncate to `Cante`, while still showing Canteen ownership in `/m` and avoiding collisions with a player's own `HP`/`MP` macros. Old `Canteen *` and `Pantry *` macros are renamed in place.
- **The window opens by itself once per character,** so the first step is hard to miss.
- **The shine is soft.** It can stay on for a while, and the game's bright proc glow means "press this now".
- **Tooltips on the bar show the whole order.** That answers "what am I about to eat?" without opening anything.
- **Don't Use is one column,** with what each item gives and buffs in gold. Two columns and a title off to the side were harder to read.
- **"Buff food is disabled" is a quiet line of text,** not a button or a warning. Louder versions looked like something was broken.
- **The low supplies banner is off by default** and has one switch. In town it lists everything to top up. Anywhere else it shows once per kind, when you're under half of what you carry, then stays quiet until you've restocked. Showing it at every bite got old.

## Tried or asked for, and left out

| Idea | Why not |
| --- | --- |
| Panel at vendors for restocking | It was built, then cut. It's a shopping feature, and other addons do it. It might become its own addon, and the owner has a copy of the code |
| Mage button that conjures when you're full | Clunky, and it's hard to know when to stop conjuring and drink |
| Minimap button | The game's addon menu, `/canteen` and Options > AddOns already open the window |
| Logo in the window's title | Tried it, didn't like it. It stays in Options and the addon menu |
| "Reset to defaults" | There's little to reset. The buff order keeps its own, because dragging is easy to mess up |
| Check boxes for the shine and for locking the banner | Settings nobody needs |
| One-press powershift macros | They can leave the action bar stuck |
| Selling junk | Every other addon does it. This one doesn't |

## Other people's addons

Looking at how others solve something is fine if their license allows it. Never copy their code. Some licenses forbid AI use, so check before opening the files.

## Testing policy

- **Standalone Lua tests stay separate from client simulation.** The fast pretend-WoW checks cover the full race/class matrix, choices and macro plans; `wow-ui-sim` smoke tests cover TOC loading, client-facing globals, the active profile's hide controls and SavedVariables under `tests/*.lua`.
- **Simulation does not replace WoW Forever.** A default Retail `wow-ui-sim` result is a smoke check, not proof of Forever compatibility. Client-specific APIs, combat protection, assets and edge cases still get a live check in the Forever game.
