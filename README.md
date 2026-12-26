# Merlune

2D game where you cast spells by drawing symbols with the mouse. Godot 4.7.

## Controls
| Input | Does |
|---|---|
| WASD / arrow keys | Walk |
| Hold right click | Focus: time slows to 0.2x, the world gets darker, a crosshair follows the mouse |
| Left click while focusing | Locks the aim at the cursor, then draw the symbol anywhere while holding the button |
| Let go of left click | Casts the spell at the locked aim point |
| F near an NPC | Talk (Space / F / click for next page, 1-4 to pick a choice) |

**Focus meter** (blue bar under the health): the slow motion costs focus, 5 seconds from full. It only costs
while time is slowed, you can always aim and draw. When it runs out the game goes back to normal speed, in the middle of
your drawing if that is where you are, so use it for the spells that matter. It refills when you are not aiming
(after 0.7 seconds), slow motion is back at 25% and it is full after about 6 seconds. A spell about every 4.5
seconds keeps the slow motion going, casting faster than that mixes slow and normal speed. Tune it with the exports on
`CastingController` in main/main.tscn (`drain_per_second`, `regen_per_second`, `regen_delay`, `min_focus_to_slow`).
Press **Esc** while drawing to cancel the spell.

Once you have started drawing, letting go of right click doesn't matter, the spell is finished when you let go of the left button.

**Target lock:** you don't have to click exactly on an enemy. When the mouse is near one, the crosshair slides onto it and
four corners close in around it. Start drawing then and the aim locks onto that enemy: the crosshair follows it while you
draw (the corners turn) and the spell goes where the enemy is when you finish. Away from enemies the crosshair is exactly
on the mouse. Tune it with `target_lock_radius` and `target_slide_speed` on `CastingController`.
While you draw, the crosshair shows which spell your drawing looks like, where it will land (aim assist and range
are included) and how long until it can be cast again. A grey name with a question mark means the shape isn't a spell.

| Shape | Spell | Notes |
|---|---|---|
| Lightning bolt (down-left, across, down-left) | Lightning | Fast, weak, hits everything on the line |
| Star | Fireball | Explodes, sets things on fire |
| Water drop (point at the top) | Water Splash | Makes enemies wet and slower |
| Heart | Heal | 15 HP, 8 second delay |
| Zigzag | Lava | Area on the ground. Hurts you a bit too if you stand in it |

Combos: water then fire = Steam!, water then lightning = Shocked!, water puts out burning.

## Folders
```
autoload/    game_handler.gd (kills, deaths and global events, survives scene reloads)
combat/      attack, health_component, hitbox_component, status_component
dialogue/    dialogue_manager (autoload) + dialogue box. See dialogue/README.md
npcs/        npc.tscn (base), dog + owl, conversations/ (one JSON per NPC)
quests/      quest_handler (autoload), quest_data, library/ (one .tres per quest). See quests/README.md
entities/    player/ and enemies/ (enemy.tscn is the base, ghost + phantom inherit it)
gestures/    drawing + recognizing: gesture_canvas, gesture_recognizer, gesture_template, templates/ (spells), decoys/ (shapes that cast nothing). See gestures/README.md
spells/      casting_controller (focus, aiming, casting), spell_data, spell_caster, library/ (the spells), effects/ (what spells do). See spells/README.md
ui/          hud, spell_slot, aim_reticle
lighting/    GlowLight, ambient light, lamp.tscn, campfire.tscn. See lighting/README.md
vfx/         particles, rings and floating numbers
main/        main.tscn: the permanent root (always loaded). Owns the World (current level), Player, UI and the level fade
levels/      the levels (hub, arena, catacombs), level.gd (base), level_grid (walls + pathfinding), ground_tileset, level_exit, enemy_spawner,
             rooms/ (Door, WaveRoom, RoomWave). See levels/README.md
Assets/      sprites and tiles
```

## How a hit works
`HitboxComponent.damage(attack)` -> `StatusComponent.react(attack)` (element combos) ->
`HealthComponent.damage(attack)` -> `damage(attack)` on the owner (flash, knockback) ->
`death()` on the owner when health is 0.

## Add things
- **Spell:** see spells/README.md
- **Enemy:** make an inherited scene of `entities/enemies/enemy.tscn` (like ghost.tscn), then add it to `enemy_scenes` on the EnemySpawner (arena.tscn) or to a RoomWave in a WaveRoom (catacombs.tscn), or place it in a level with a `notice_distance` so it sleeps until you come close (and goes back to sleep if you get away). Tick `can_pass_walls` if it should float through walls like the phantom.
- **Level:** see levels/README.md

## NPCs and quests
Two NPCs stand next to the start: **Biscuit** (the dog, gives tips that depend on how many times you have died,
and a quest to make Steam) and the **Old Owl** (hands out quests that raise your max health).
What they say depends on conditions in their dialogue files, for example deaths, quest status, health or
things you have said before. See `dialogue/README.md` and `quests/README.md`.

## How the game is put together
`main/main.tscn` is the only scene that is always loaded. It holds the player, the UI and the fade, and the
current level is a child of its `World` node. Walking into a `LevelExit` (or dying) makes Main fade out, swap
the level and fade in, so the player keeps their health and upgrades between levels. Death sends you back to
the hub. See levels/README.md.

## Maps
Where you paint tiles is where you can walk. Unpainted cells and water become walls when a level loads, so a map
can be any shape: rooms joined by corridors, dead ends, a maze. Enemies find their way
around the walls with A*, phantoms float straight through them, and spells stop at them. See levels/README.md.

## The catacombs
A dungeon in the style of Minecraft Dungeons: about 2600 x 1800 pixels of rooms and corridors (almost a minute
of just walking from the entrance to the way out). Four of the rooms are **wave rooms**: when you walk in, the door
behind you seals, waves of enemies come, and when the last wave is beaten the doors open, including the one to
the next part of the dungeon. Between them there are quieter rooms with sleeping enemies that wake up when they
see you, a shrine with a campfire, and side rooms off the main path. See levels/README.md.

## Lighting
The levels are dark and lit by lights: the player, enemies, spells (lightning lights up the ground along the bolt),
portals, lamps and campfires. In slow motion the world gets even darker and the lights stay. See lighting/README.md.
