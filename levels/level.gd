extends Node2D
class_name Level

## Base for every level. A level is a scene in levels/ that Main puts inside its World node.
## Make a new one by duplicating hub.tscn or arena.tscn. A level needs these children:
##
##   Ground       TileMapLayer, the painted map. Its size is the walkable area and the camera limit
##   Entities     Node2D with "Y Sort Enabled" on. Everything that moves lives here: NPCs, enemies,
##                spells. Main puts the Player in here too, so everything is sorted by height
##   SpawnPoints  Node2D with Marker2D children. The marker's NAME is how other levels refer to it
##                ("start" is used when nothing else is said)
##
## Put LevelExit nodes where the player should be able to leave. For logic that belongs to this
## level only (enemy spawning...) extend this script and use on_player_entered / on_player_left.

@export var level_name: String = "Level"
## How bright the level is without any lights (white = fully lit, dark blue = night).
## Lights (GlowLight, lamps, spells) add to this, see lighting/README.md.
@export var ambient_color: Color = Color(0.55, 0.58, 0.72)
## Resets the kill counter when you enter. For levels where you fight.
@export var starts_run: bool = false

@onready var ground = $Ground
@onready var entities = $Entities
@onready var spawn_points = $SpawnPoints

## The size of the painted map in pixels. Used for the camera limits and to keep things inside.
func get_world_rect() -> Rect2:
	var used_tiles = ground.get_used_rect()
	var tile_size = Vector2(ground.tile_set.tile_size)
	return Rect2(Vector2(used_tiles.position) * tile_size, Vector2(used_tiles.size) * tile_size)

func get_spawn_position(spawn_name: String) -> Vector2:
	var marker = spawn_points.get_node_or_null(spawn_name)
	if marker == null:
		push_warning("Level '%s' has no spawn point called '%s', using the first one" % [level_name, spawn_name])
		marker = spawn_points.get_child(0)
	return marker.global_position

## Called by Main when the level is ready and the player stands in it.
func on_player_entered(_player):
	pass

## Called by Main just before the level is removed.
func on_player_left():
	pass
