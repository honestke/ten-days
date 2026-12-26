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

Controls: `F` flashlight, `K` vote to skip the introduction, `E` interact.

## What works now

- Wonderlight Park, the masked man, the circus and the van
- Four holding rooms, each with its own mind, parkour and strength challenge
- Reunion in the atrium, then the ten-day countdown
- Checkpoints, damage, respawning, late joining and reconnecting
- Server checks on every answer, prompt and parkour crossing

## Still to come

1. Hunger, sleep, stress, energy and inventory
2. Beakers, abilities, poison, antidotes and transformation
3. Creatures, scientists, guards and cameras
4. Six keys, the power system, the detective and both story routes
5. The masked man's two forms and the endings
6. Saving, audio, animation, cosmetics and release

## Working on it

| Path | What it holds |
| --- | --- |
| `src/shared` | Settings (`Config`) and pure game rules (`Rules`) |
| `src/server` | World building, rooms, player sessions and story |
| `src/client` | HUD, screen effects, puzzle entry and controls |
| `test` | A small simulated engine and full playthroughs |

`npm test` checks the code against Roblox's published API and plays the whole
stage with one to four players. The layout also works with
[Rojo](https://rojo.space) through `default.project.json`.
