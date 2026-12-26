# Ten Days

A co-op survival horror game for Roblox, for one to four players. A night at the
park ends in a cell under a research facility. Get out of your room, find the
others, and stay alive for ten days.

"Ten Days" is a working title. The full design is in [docs/spec.md](docs/spec.md).

## Play it

1. Install [Roblox Studio](https://create.roblox.com/).
2. Run `npm install`, then `npm run build`.
3. Open `build/TenDays.rbxlx` in Studio and press Play.

To test as a group, start a local server with 2 to 4 players from Studio's Test tab.
When you publish, set the maximum players per server to 4.

### Controls

| Key | Action |
| --- | --- |
| `E` | Use, take, hide, help someone up |
| Click | Strike |
| `Shift` / `C` | Run / crouch |
| `F` | Flashlight |
| `B` | Bag, crafting and records |
| `1` / `2` | Abilities |
| `Q` | Adrenaline, when stress is high |
| `Space` | Leave a locker, or struggle free |
| `K` | Vote to skip the introduction |

Touch screens get buttons for all of these, and gamepads are supported.

## What is in the game

- **The way in.** Wonderlight Park, the circus, the van, and four holding rooms,
  each with a mind, a parkour and a strength challenge.
- **Ten days.** Hunger, sleep, stress, energy and strain. Four wings and 24 rooms
  to search, with crafting, hiding places and beds.
- **Beakers.** Super Strength, Super Speed, Forcefield and Enhanced Agility. You
  can hold two, and each has a price. Adrenaline Mode works once a day.
- **Trust.** Food may be poisoned. Whoever eats it chooses whether to say so.
- **Death.** Teammates can help you up, or bring you back with a syringe. After
  that you turn, and hunt them.
- **The building.** Four kinds of creature, guards, scientists, cameras, alarms,
  power cuts, lockdowns and the masked man himself.
- **Two ways out.** Cut the power, find six keys and escape, or gather evidence
  and hold on until help comes. Both end with a two-stage boss and have two
  endings each.
- **Saved progress.** Endings, achievements, documents and flashlight colours.

## Before you publish

- Set the maximum players per server to 4.
- Saving works once the game is published. To test it in Studio, turn on access to
  API services in the game settings.
- Sounds are ones that ship with Roblox, reshaped. Swap in your own through
  `Sounds` in `src/shared/Config.lua`.
- Flashlight colours can be sold as game passes. Put their IDs in `Passes` in the
  same file. They never affect play.
- A full game is about two hours. `DayLength` changes that.

## Working on it

| Path | What it holds |
| --- | --- |
| `src/shared` | Settings (`Config`) and pure game rules (`Rules`) |
| `src/server` | The world, survival, creatures, the boss, saves and story |
| `src/client` | HUD, bag, effects, creature animation, sound and controls |
| `src/character` | Replaces the healing Roblox gives every character |
| `test` | A small simulated engine and full playthroughs |

`npm test` checks the code against Roblox's published API, then plays the opening,
each survival system, and both routes to their endings in a simulated engine. To
skip ahead in Studio, run `npm run build -- SURVIVE` or `npm run build -- BOSS`
and open the copy it makes. The layout also works with
[Rojo](https://rojo.space) through `default.project.json`.
