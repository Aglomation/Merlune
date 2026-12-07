extends Level
class_name ArenaLevel

## A level where enemies keep spawning while you are in it. The spawner is a child of
## Entities, so the enemies it makes are sorted with the player and the NPCs.

@onready var spawner = $Entities/EnemySpawner

func on_player_entered(player):
	spawner.world_bounds = get_world_rect().grow(-10.0)
	spawner.start(player)

func on_player_left():
	spawner.stop()
