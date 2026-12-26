extends Area2D
class_name WaveRoom

## A room where you have to win a fight to go on. When the player walks in:
##   1. the doors in lock_doors close behind them
##   2. the waves come one after the other: the next wave starts when every enemy of this one is dead
##   3. when the last wave is beaten, every door in lock_doors AND unlock_doors opens
##
## Setup: Add Child Node > WaveRoom, give it a CollisionShape2D with a RectangleShape2D that covers
## the floor of the room (a bit smaller than the room, so the fight starts when you are properly
## inside and not still standing in the door). Enemies spawn on walkable tiles inside that rectangle.
## Then add waves (New RoomWave) and pick the doors.

signal started
signal wave_started(wave_number, wave_count)
signal cleared

enum State { WAITING, FIGHTING, CLEARED }

@export var room_name: String = "Room"
@export var waves: Array[RoomWave] = []
## Doors that close when the fight starts so you can't run away (the ones behind you). They open again
## when the room is won. They should start OPEN.
@export var lock_doors: Array[NodePath] = []
## Doors that open when the room is won (the way forward). They should start CLOSED.
@export var unlock_doors: Array[NodePath] = []
## Enemies never appear closer to the player than this.
@export var min_spawn_distance: float = 80.0
## Health you get back when the room is won. 0 = nothing.
@export var heal_when_cleared: float = 15.0
@export var color: Color = Color(0.7, 0.55, 1.0)

var state: State = State.WAITING
var level: Level
var player: Node2D
var wave_index: int = -1
## True while a wave is still being spawned, so it isn't seen as beaten before everyone is out.
var spawning: bool = false
var enemies_left_to_spawn: int = 0
## Counts down to the next enemy (or to the start of the wave). A countdown in _physics_process instead
## of awaiting timers, so nothing is left waiting if the level is removed in the middle of a fight.
var time_until_spawn: float = 0.0
var wave_announced: bool = false
var enemies_alive: Array = []

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2   # the player's body
	monitorable = false
	body_entered.connect(_on_body_entered)
	level = find_level()
	if level == null:
		push_warning("WaveRoom '%s' is not inside a Level" % room_name)
	if get_room_rect().size == Vector2.ZERO:
		push_warning("WaveRoom '%s' needs a CollisionShape2D with a RectangleShape2D" % room_name)

func _on_body_entered(body: Node2D) -> void:
	if state == State.WAITING && body.is_in_group("Player"):
		start(body)

func start(player_who_entered):
	player = player_who_entered
	state = State.FIGHTING
	for door in get_doors(lock_doors):
		door.close()
	GameHandler.message_requested.emit(room_name, color)
	started.emit()
	start_next_wave()

func _physics_process(delta: float) -> void:
	if state != State.FIGHTING:
		return
	if spawning:
		spawn_step(delta)
		return
	# dead enemies leave the "Enemy" group when they die, and are freed a moment later
	enemies_alive = enemies_alive.filter(func(enemy): return is_instance_valid(enemy) && enemy.is_in_group("Enemy"))
	if enemies_alive.is_empty():
		start_next_wave()

func start_next_wave():
	wave_index += 1
	if wave_index >= waves.size():
		finish()
		return
	var wave = waves[wave_index]
	spawning = true
	wave_announced = false
	enemies_left_to_spawn = wave.count
	time_until_spawn = wave.delay_before

## The calm before the wave, then one enemy every spawn_interval seconds.
func spawn_step(delta: float):
	time_until_spawn -= delta
	if time_until_spawn > 0:
		return
	var wave = waves[wave_index]
	if !wave_announced:
		wave_announced = true
		GameHandler.message_requested.emit("Wave %d / %d" % [wave_index + 1, waves.size()], color)
		wave_started.emit(wave_index + 1, waves.size())
	if enemies_left_to_spawn > 0 && !wave.enemies.is_empty():
		spawn_enemy(wave.enemies.pick_random())
	enemies_left_to_spawn -= 1
	time_until_spawn = wave.spawn_interval
	if enemies_left_to_spawn <= 0:
		spawning = false

func spawn_enemy(scene: PackedScene):
	var point = find_spawn_point()
	var enemy = scene.instantiate()
	# wave enemies always know where you are
	enemy.notice_distance = 0.0
	level.entities.add_child(enemy)
	enemy.global_position = point
	enemies_alive.append(enemy)
	VFX.burst(point, color, 12, 60.0)

## A random walkable spot in the room that the player can walk to and isn't right next to them.
## Falls back to the middle of the room if the room is too cramped to find one.
func find_spawn_point() -> Vector2:
	var rect = get_room_rect()
	for attempt in 30:
		var point = Vector2(randf_range(rect.position.x, rect.end.x), randf_range(rect.position.y, rect.end.y))
		if !level.grid.is_walkable(point) || !level.grid.can_reach(point, player.global_position):
			continue
		if point.distance_to(player.global_position) >= min_spawn_distance:
			return level.grid.cell_center(level.grid.cell_at(point))
	return rect.get_center()

func finish():
	state = State.CLEARED
	for door in get_doors(lock_doors) + get_doors(unlock_doors):
		door.open()
	GameHandler.message_requested.emit("Room cleared!", Color(1, 0.88, 0.45))
	if heal_when_cleared > 0 && is_instance_valid(player):
		player.heal(heal_when_cleared)
	cleared.emit()
	GameHandler.room_cleared.emit(room_name)

## The rectangle of the CollisionShape2D, in world coordinates.
func get_room_rect() -> Rect2:
	for child in get_children():
		if child is CollisionShape2D && child.shape is RectangleShape2D:
			var size = child.shape.size * child.global_scale
			return Rect2(child.global_position - size / 2.0, size)
	return Rect2()

func get_doors(paths: Array[NodePath]) -> Array:
	var doors = []
	for path in paths:
		var door = get_node_or_null(path)
		if door is Door:
			doors.append(door)
		else:
			push_warning("WaveRoom '%s': '%s' is not a Door" % [room_name, path])
	return doors

func find_level():
	var node = get_parent()
	while node != null && !(node is Level):
		node = node.get_parent()
	return node
