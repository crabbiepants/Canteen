# Canteen

A small addon for WoW Forever. You get three buttons: health, mana and bandages. They always use the best thing in your bags.

![The Canteen window, with buttons for health, mana and bandages](images/window.png)

- **Out of combat**, they eat and drink.
- **In combat**, they use your healthstone, mana gem or potion.
- **Point at a button** to see what's next, in order.

![The Mana button's tooltip, listing your drinks in order and the mana potion for combat](images/tooltip.png)

## Setup

1. Log in. The Canteen window opens by itself the first time. After that, type `/canteen`.
2. Drag the three icons onto your action bars.

That's it.

## Install

Get it from [CurseForge](https://www.curseforge.com/wow/addons/canteen). The full description is there too.

To install it by hand, put `Canteen.lua`, `Canteen.toc` and `Logo.tga` in `World of Warcraft\_forever_\Interface\AddOns\Canteen`, then restart the game.

## Something's off?

Open an issue with your class, your level and what you pressed. "It's broken" is harder to fix.

## Tests

The tests run Canteen against a pretend WoW, so you need Lua 5.1 but not the game. From the main folder:

```
lua tests/canteen.lua
lua tests/canteen.lua MAGE
```

## License

[MIT](LICENSE.txt)
