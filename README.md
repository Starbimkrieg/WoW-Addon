# Zeppelin Command

Turn-based squad tactics inside World of Warcraft: Forever, for flights and dungeon queues.
Recruit guildies (they don't need the addon), fly them by zeppelin to threats around Azeroth, and keep
Dread from swallowing the world. The dead stay dead, and a lost campaign starts over from day one.
Fighters level up into talents, wear weapons, chests and trinkets won on
missions, and have their weapons upgraded from recipes that trolls, furbolgs and undead carry.
Gold builds up the guild hall: better healing, pay, loot and recruits, a fifth seat on the zeppelin, and totems,
class blessings and a Soulstone to take along.
Progress is kept per character and saved by logging out or `/reload`, even in the middle of a battle.

## Install

Copy the `ZeppelinCommand` folder into `World of Warcraft\_forever_\Interface\AddOns`, restart the
game (or `/reload`), then type `/zc`.

Commands: `/zc skirmish` (a one-off fight outside the campaign), `/zc camp` (back from it), `/zc scale 0.9`, `/zc tokens` (portraits instead of 3D models), `/zc sound`,
`/zc debug`.

## Layout

- `ZeppelinCommand/Game`: rules, content, battle state and AI. No WoW API, so it runs outside the game.
- `ZeppelinCommand/UI`: camera, tile board, 3D fighters, panels and input.
- `tests`: `pip install lupa`, then `python3 tests/run.py`.
- `tools/preview.py`: draws the screen without the game. `tools/make_media.py`: paints the textures.
