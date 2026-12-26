extends Node2D
class_name Level

## Base for every level. A level is a scene in levels/ that Main puts inside its World node.
## Make a new one by duplicating hub.tscn or arena.tscn. A level needs these children:
##
##   Ground       TileMapLayer using levels/ground_tileset.tres. Where you paint is where you can walk:
##                unpainted cells and water become walls when the level loads (see level_grid.gd),
##                so the map can have any shape: rooms, corridors, a maze
##   Entities     Node2D with "Y Sort Enabled" on. Everything that moves lives here: NPCs, enemies,
##                spells. Main puts the Player in here too, so everything is sorted by height
##   SpawnPoints  Node2D with Marker2D children. The marker's NAME is how other levels refer to it
##                ("start" is used when nothing else is said)
##
## Put LevelExit nodes where the player should be able to leave. For logic that belongs to this
## level only (enemy spawning...) extend this script and use on_player_entered / on_player_left.
## If you give the extending script its own _ready, call super() first so the walls are still built.

@export var level_name: String = "Level"
## How bright the level is without any lights (white = fully lit, dark blue = night).
## Lights (GlowLight, lamps, spells) add to this, see lighting/README.md.
@export var ambient_color: Color = Color(0.55, 0.58, 0.72)
## Resets the kill counter when you enter. For levels where you fight.
@export var starts_run: bool = false

@onready var ground = $Ground
@onready var entities = $Entities
@onready var spawn_points = $SpawnPoints

## Which cells you can walk on. Enemies use it to find their way and the spawner to find free spots.
var grid: LevelGrid

func _ready() -> void:
	grid = LevelGrid.new(ground)
	build_walls()
	connect_doors()
	warn_about_markers_in_walls()

## Doors (levels/rooms/door.gd) tell the grid which cells they block. They are ready before the
## level is (children are always ready first), so the level hands them the grid here.
func connect_doors():
	for door in get_tree().get_nodes_in_group("Door"):
		if is_ancestor_of(door):
			door.attach_to_grid(grid)

## One StaticBody2D on the "world" physics layer with a rectangle for every piece of wall, so the
## player and enemies bump into the edge of the painted map. It's added under Ground so the shapes
## use the same coordinates as the tiles. Turn on Debug > Visible Collision Shapes to see them.
func build_walls():
	var walls = StaticBody2D.new()
	walls.name = "Walls"
	walls.collision_layer = 1
	walls.collision_mask = 0
	var tile_size = Vector2(ground.tile_set.tile_size)
	for rect in grid.wall_rects():
		var shape = RectangleShape2D.new()
		shape.size = Vector2(rect.size) * tile_size
		var collision = CollisionShape2D.new()
		collision.shape = shape
		collision.position = Vector2(rect.position) * tile_size + shape.size / 2.0
		walls.add_child(collision)
	ground.add_child(walls)

## Easy mistake after repainting a map: a spawn point or exit is left standing in a wall or in water.
func warn_about_markers_in_walls():
	var markers = spawn_points.get_children()
	for child in get_children():
		if child is LevelExit:
			markers.append(child)
	for marker in markers:
		if !grid.is_walkable(marker.global_position):
			push_warning("Level '%s': '%s' is not on a walkable tile" % [level_name, marker.name])

## The size of the painted map in pixels (a rectangle around everything, walls included).
## Used for the camera limits.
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
