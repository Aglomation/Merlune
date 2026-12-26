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
| `Ground` | TileMapLayer with `levels/ground_tileset.tres` | the painted map. Where you paint is where you can walk (see "Walls" below) |
| `Entities` | Node2D, Y Sort Enabled | everything that moves: NPCs, enemies, spells. The player is put in here |
| `SpawnPoints` | Node2D with Marker2D children | where the player can appear. The marker NAME is what you refer to |

Anything else (exits, decorations) can be a direct child of the level.

## Walls: paint the map, the walls come by themselves
There are no wall tiles to paint. When a level loads, `level_grid.gd` looks at `Ground` and:

- a painted cell is **walkable**
- an unpainted cell is a **wall** (it shows the dark background, so it looks like a drop into darkness)
- a cell with a tile that has **`blocks_walking`** ticked is a wall too. Water has it.

Level then builds one invisible `StaticBody2D` called `Walls` (physics layer 1, "world") with a rectangle along
every edge, so the player and enemies bump into the edge of what you painted. That means a map can be any shape:
rooms with corridors between them, holes in the floor, a channel of water with a bridge over it, dead ends.
The catacombs (`catacombs.tscn`) are an example of all of that. To see the walls while playing, turn on
**Debug > Visible Collision Shapes** in the editor.

**Make a tile block walking:** open `levels/ground_tileset.tres`, go to the TileSet tab at the bottom, pick
"Paint", choose the custom data `blocks_walking` and click the tile. New tile sheets from itch.io: add them as a
new atlas in the same tileset, then every level gets them.

**Corridors:** make them at least 3 tiles wide. The cat and the enemies are about one tile wide, and 1 tile wide
corridors make enemies bump into each other.

### What else uses the grid
- **Enemies** walk straight at you when they can see you, and otherwise follow a path around the walls (A*, see
  `Enemy.think`). An enemy with `can_pass_walls` (the phantom) ignores walls and floats straight through.
- **EnemySpawner** only spawns on walkable cells that you can walk to, so never in walls, water or on an island.
- **Spells:** fireballs and water splashes explode on walls (the splash still hits around the corner) and lightning
  stops at the first wall.
- Spawn points and exits that end up in a wall or in water after repainting give a warning in the Output panel.

## Wave rooms and doors (levels/rooms/)
A dungeon like the catacombs is a row of fights: you win a room and the door to the next part opens.

```
Door        a magic seal across a corridor. Blocks walking, spells and enemy paths while closed
WaveRoom    an Area2D over a room. Walk in -> the lock doors close -> waves come -> doors open
RoomWave    one wave: which enemies, how many, how fast they appear, the pause before it
```

**Make a wave room:**
1. Paint the room and the corridors to it. Corridors to a wave room should be 3 tiles wide (or set the door size).
2. Add a `Door` (Add Child Node > Door) in the corridor you come in through, a few tiles outside the room. Set
   `size_in_tiles` so it covers the whole corridor ((3, 1) for a corridor going up/down, (1, 3) for left/right).
   Leave `starts_closed` off. The editor shows the door as a rectangle so you can line it up with the tiles.
3. Add a `Door` in the corridor that leads ON, with `starts_closed` on.
4. Add a `WaveRoom`, give it a CollisionShape2D with a RectangleShape2D that covers the floor of the room, but
   a couple of tiles smaller, so the fight starts when you are inside and not while you're in the doorway.
5. On the WaveRoom: set `room_name`, add waves to `waves` (New RoomWave, then pick enemies and a count), put the
   door you came in through in `lock_doors` and the way on in `unlock_doors`.

When the room is won every door in both lists opens, you get `heal_when_cleared` health back, and
`GameHandler.room_cleared` is emitted (for quests later). The HUD shows the room name, "Wave 2 / 3" and
"Room cleared!".

Make sure the closed door really is the ONLY way on. If two rooms are painted so close that their edges touch,
there is a way around the door. Turn on Debug > Visible Collision Shapes and walk along the edges if unsure.

**Doors in code:** `door.close()` / `door.open()` from anything (a lever, a quest, a dialogue). A door never closes
on top of the player, it waits until they have walked out of the doorway.

**Sleeping enemies:** place an enemy scene in the level's `Entities` and set `notice_distance` (the catacombs use
150). It waits until you are that close and in sight, then wakes up the enemies around it too. Getting hit also
wakes it. If you get away (farther than `lose_track_distance`, or out of sight for `lose_track_time` seconds) it shows
a "?", floats back to where it was placed and falls asleep again. If it sees you on the way home it turns around.
Enemies from wave rooms and spawners always chase from the start and never give up.

## Make a new level
1. Duplicate `hub.tscn` (safe place, NPCs), `arena.tscn` (open field, endless enemies) or `catacombs.tscn` (a
   dungeon with wave rooms and doors), rename it and repaint `Ground`.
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
- The camera stops a bit outside the painted map (`camera_margin` on Main), so you see some darkness around it.
- If a level script has its own `_ready`, call `super()` in it first, otherwise the walls are never built.
