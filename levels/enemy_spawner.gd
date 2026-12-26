extends Node
class_name EnemySpawner

## Spawns enemies just outside the screen, more and faster the longer you survive.
## The enemies are added to the parent of this node, so put it in the level's Entities node.
## Enemies only spawn on walkable cells that the player can walk to (not in walls, water or on an
## island), using the level's LevelGrid.

@export var enemy_scenes: Array[PackedScene] = []
## Enemies placed close to the player when the run starts.
@export var start_count: int = 3
@export var starting_max_alive: int = 6
@export var absolute_max_alive: int = 14
@export var starting_spawn_interval: float = 3.0
@export var fastest_spawn_interval: float = 1.0
## Every this many seconds one more enemy is allowed and spawns get faster.
@export var seconds_per_difficulty_level: float = 15.0
@export var min_spawn_distance: float = 380.0
@export var max_spawn_distance: float = 480.0

## The level to spawn in. Set by start().
var level: Level
var player: Node2D
var running: bool = false
var time_until_spawn: float = 1.5
var time_running: float = 0.0

func start(player_to_chase, level_to_spawn_in: Level):
	player = player_to_chase
	level = level_to_spawn_in
	running = true
	for i in start_count:
		var point = level.grid.random_point_near(player.global_position, 120.0, 200.0)
		if point != null:
			spawn_enemy_at(point)

func stop():
	running = false

func _process(delta: float) -> void:
	if !running || !is_instance_valid(player):
		return
	time_running += delta
	var difficulty = int(time_running / seconds_per_difficulty_level)
	var max_alive = min(starting_max_alive + difficulty, absolute_max_alive)
	var interval = max(starting_spawn_interval * pow(0.9, difficulty), fastest_spawn_interval)

	time_until_spawn -= delta
	if time_until_spawn > 0:
		return
	time_until_spawn = interval
	if get_tree().get_nodes_in_group("Enemy").size() >= max_alive:
		return

	var spawn_point = find_offscreen_point()
	if spawn_point != null:
		spawn_enemy_at(spawn_point)

func spawn_enemy_at(position: Vector2):
	if enemy_scenes.is_empty():
		return
	var enemy = enemy_scenes.pick_random().instantiate()
	get_parent().add_child(enemy)
	enemy.global_position = position
	VFX.burst(position, Color(0.7, 0.5, 1), 12, 60.0)

## A walkable point around the player that is not visible on screen. Null if none was found.
## First tries at the normal spawn distance. In a narrow maze that is often a wall, so after that
## any point in the level that the player can walk to is fine, as long as it's off screen.
func find_offscreen_point():
	var viewport = get_viewport()
	var visible_world_area = (viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect()).grow(24.0)
	for attempt in 6:
		var point = level.grid.random_point_near(player.global_position, min_spawn_distance, max_spawn_distance)
		if point != null && !visible_world_area.has_point(point):
			return point
	for attempt in 6:
		var point = level.grid.random_point_anywhere(player.global_position)
		if point != null && !visible_world_area.has_point(point):
			return point
	return null
