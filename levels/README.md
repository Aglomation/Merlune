# Levels

The game has ONE permanent scene, `main/main.tscn`. A level is a separate scene that Main puts inside its
`World` node, and removes again when you go somewhere else. The player, the UI and the fade belong to Main,
so they are never reloaded.

```
Main (always loaded)
|- World            <- the current level is a child of this
|   '- Hub / Arena / ...
|- Player           <- moved into the level's Entities node when a level loads
|- CastingController
|- UI               HUD, dialogue box, gesture canvas, aim reticle
'- Transition       fade between levels
```

## What a level looks like
A level is a scene whose root uses `level.gd` (or a script that extends `Level`). Copy `hub.tscn` and keep these children:

| Node | Is | For |
|---|---|---|
| `Ground` | TileMapLayer | the painted map. Its size is the walkable area and the camera limit |
| `Entities` | Node2D, Y Sort Enabled | everything that moves: NPCs, enemies, spells. The player is put in here |
| `SpawnPoints` | Node2D with Marker2D children | where the player can appear. The marker NAME is what you refer to |

Anything else (exits, decorations) can be a direct child of the level.

## Make a new level
1. Duplicate `hub.tscn` (safe place, NPCs) or `arena.tscn` (enemies), rename it and repaint `Ground`.
2. Move or add Marker2Ds under `SpawnPoints`. `start` is used when no name is given.
3. Add a `LevelExit` (levels/level_exit.tscn). Set `target_level` to the scene to go to and `target_spawn` to
   the name of a marker in THAT level. `label_text` is shown above it.
4. In the OTHER level add an exit back, and a marker for where you arrive.

You can also change level from code, for example from a dialogue action or a quest:
`GameHandler.level_change_requested.emit("res://levels/arena.tscn", "start")`.

## Level-specific logic
Extend `Level` (see `arena_level.gd`) and use
- `on_player_entered(player)`: the level is ready and the player stands in it (start spawners, music...)
- `on_player_left()`: just before the level is removed

`starts_run` resets the kill counter when you enter (the arena uses it). `ambient_color` is how bright the level is
without lights (see lighting/README.md).

## Good to know
- Put NPCs and the enemy spawner inside `Entities`, they are then sorted by height with the player.
- Spells you cast are added next to the player, so they disappear with the level.
- Dying puts you back in `respawn_level` (Main's export, the hub). Health, max health and quests are kept.
- Levels are loaded in the background while the screen fades, so big levels don't freeze the game.
