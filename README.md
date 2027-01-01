# Zeppelin Command

Turn-based squad tactics inside World of Warcraft: Forever, for flights and dungeon queues.
Version 0.1 is a single playable battle: four champions against Gurubashi trolls.

## Install

Copy the `ZeppelinCommand` folder into `World of Warcraft\_forever_\Interface\AddOns`, restart the
game (or `/reload`), then type `/zc`.

Commands: `/zc new`, `/zc scale 0.9`, `/zc tokens` (portraits instead of 3D models), `/zc sound`,
`/zc debug`.

## Layout

- `ZeppelinCommand/Game`: rules, content, battle state and AI. No WoW API, so it runs outside the game.
- `ZeppelinCommand/UI`: camera, tile board, 3D fighters, panels and input.
- `tests`: `pip install lupa`, then `python3 tests/run.py`.
- `tools/preview.py`: draws the screen without the game. `tools/make_media.py`: paints the textures.
