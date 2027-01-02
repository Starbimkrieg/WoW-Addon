# Zeppelin Command

Turn-based squad tactics inside World of Warcraft: Forever, for flights and dungeon queues.
Recruit guildies (they don't need the addon), fly them by zeppelin to threats around Azeroth, and keep
Dread from swallowing the world. The dead stay dead, and a lost campaign starts over from day one.
Fighters level up into talents, wear weapons, chests and trinkets won on
missions, and have their weapons upgraded from recipes their enemies carry.
Trolls, furbolgs, undead, satyrs, ogres, silithid, Dark Iron dwarves and dragonkin each fight their own way. Missions
range from clearing an area to freeing captives, stopping rituals and holding out against waves. You place your squad before each battle.
Every zone has five places to fight in, each with its own lay of the land, and no visit looks the same twice. Cover can be attacked and broken:
trees leave logs, walls and boulders leave rubble, and kegs blow up.
Enemies rally against a guild that grows strong: more of them, tougher, and led by elites with traits. Every victory brings you
closer to the lair of the final boss (Hakkar, Onyxia, Emperor Thaurissan or King Gordok, drawn at random): win there and the campaign is won.
Win on Normal to open Hard, and on Hard to open Mythic. Threats can carry affixes (Bolstering, Sanguine, Quaking and more) for better pay and loot.
Close calls, fire, lost friends and great deeds leave fighters with quirks, fears, friendships and rivalries that change how they fight.
Gold builds up the guild hall: better healing, pay, loot and recruits, a fifth seat on the zeppelin, and totems,
and class blessings to take along.
Progress is kept per character and saved by logging out or `/reload`, even in the middle of a battle.

## Install

Copy the `ZeppelinCommand` folder into `World of Warcraft\_forever_\Interface\AddOns`, restart the
game (or `/reload`), then type `/zc`.

Commands: `/zc skirmish` (a one-off fight outside the campaign; add `satyrs`, `ogres`, `silithid`, `dwarves`, `dragonkin`, `rescue`, `ritual`, `hold`, `hakkar`, `onyxia`, `thaurissan` or `gordok` to choose, or a zone and one of its five places, such as `feralas 3`, and affixes such as `bursting quaking` to go with it), `/zc camp` (back from it), `/zc scale 0.9`, `/zc tokens` (portraits instead of 3D models), `/zc sound`,
`/zc debug`.

## Layout

- `ZeppelinCommand/Game`: rules, content, battle state and AI. No WoW API, so it runs outside the game.
- A new final boss needs an entry in `Data.bosses`, a lair zone and a fighter with `boss = true` in `Game/Enemies.lua`, and his
  tricks in `Game/Bosses.lua`.
- `Game/Maps.lua` grows the battlefields: `Data.sites` lists the places, `LAND` shapes them. Boss lairs are drawn by hand in `Game/Enemies.lua`.
- `ZeppelinCommand/UI`: camera, tile board, 3D fighters, panels and input.
- `tests`: `pip install lupa`, then `python3 tests/run.py`.
- `tools/preview.py`: draws the screen without the game. `tools/make_media.py`: paints the textures.
