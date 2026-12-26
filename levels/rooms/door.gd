@tool
extends StaticBody2D
class_name Door

## A magic seal across a corridor. While it's closed nothing can walk, shoot or path through it.
## WaveRoom closes and opens doors, but anything can call close() and open().
##
## Put it in a level (Add Child Node > Door), move it to the middle of a corridor and set
## size_in_tiles so it covers the whole width of the corridor: a corridor going up/down that is
## 3 tiles wide needs (3, 1), one going left/right needs (1, 3). Snap it to the tile grid
## (the editor shows the door, so you can see if it fits).
##
## The look is drawn in code as a placeholder until there is art for it.

signal opened
signal closed

@export var size_in_tiles: Vector2i = Vector2i(3, 1):
	set(value):
		size_in_tiles = value
		queue_redraw()
## A door on the way forward starts closed and is opened by winning a WaveRoom.
## A door behind you starts open and is closed when the fight starts.
@export var starts_closed: bool = false:
	set(value):
		starts_closed = value
		queue_redraw()
@export var color: Color = Color(0.7, 0.55, 1.0)

const TILE_SIZE = 16.0
## When asked to close while the player stands in the doorway, the door waits until they have moved.
const DOORWAY_MARGIN = 8.0

var is_closed: bool = false
## close() was called but the player was still in the doorway.
var waiting_to_close: bool = false
var grid: LevelGrid
var collision: CollisionShape2D
var glow: GlowLight
## 0 = open (invisible), 1 = closed. Tweened, so the seal fades in and out.
var visibility: float = 0.0
## visibility the last time it was drawn, so the very last frame of the fade (0) is drawn too
var drawn_visibility: float = 0.0
var time_alive: float = 0.0

func _enter_tree() -> void:
	if !Engine.is_editor_hint():
		add_to_group("Door")

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 1   # "world", like the walls
	collision_mask = 0

	collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = pixel_size()
	collision.shape = shape
	add_child(collision)

	glow = GlowLight.new()
	glow.color = color
	glow.radius = max(pixel_size().x, pixel_size().y) * 1.2
	glow.flicker = 0.15
	glow.flicker_speed = 4.0
	add_child(glow)

	# brighter than white so the seal still shows in a dark level (same trick as the labels)
	modulate = Color(1.6, 1.6, 1.6)
	set_closed_now(starts_closed)

## Level calls this once the grid is built.
func attach_to_grid(level_grid: LevelGrid):
	grid = level_grid
	if is_closed:
		grid.set_cells_blocked(covered_cells(), true)

func close():
	if is_closed:
		return
	# never shut the door on top of the player, wait until they have walked out of the doorway
	if player_in_doorway():
		waiting_to_close = true
		return
	set_closed_now(true)
	VFX.burst(global_position, color, 16, 70.0)
	closed.emit()

func open():
	waiting_to_close = false
	if !is_closed:
		return
	set_closed_now(false)
	VFX.burst(global_position, color, 20, 90.0)
	opened.emit()

func set_closed_now(should_be_closed: bool):
	is_closed = should_be_closed
	collision.set_deferred("disabled", !is_closed)
	if grid:
		grid.set_cells_blocked(covered_cells(), is_closed)
	var target = 1.0 if is_closed else 0.0
	create_tween().tween_property(self, "visibility", target, 0.35)
	glow.fade_to(0.8 if is_closed else 0.0, 0.35)

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if waiting_to_close && !player_in_doorway():
		waiting_to_close = false
		close()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	time_alive += delta
	if visibility > 0.0 || drawn_visibility > 0.0:
		drawn_visibility = visibility
		queue_redraw()

func player_in_doorway() -> bool:
	var player = get_tree().get_first_node_in_group("Player")
	return player != null && global_rect().grow(DOORWAY_MARGIN).has_point(player.global_position)

func pixel_size() -> Vector2:
	return Vector2(size_in_tiles) * TILE_SIZE

func global_rect() -> Rect2:
	return Rect2(global_position - pixel_size() / 2.0, pixel_size())

## The tiles under the door, for the grid.
func covered_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var top_left = global_position - pixel_size() / 2.0
	for x in size_in_tiles.x:
		for y in size_in_tiles.y:
			cells.append(grid.cell_at(top_left + (Vector2(x, y) + Vector2(0.5, 0.5)) * TILE_SIZE))
	return cells

func _draw() -> void:
	var rect = Rect2(-pixel_size() / 2.0, pixel_size())
	if Engine.is_editor_hint():
		# in the editor: just show where it is and if it starts closed
		draw_rect(rect, Color(color.r, color.g, color.b, 0.5 if starts_closed else 0.2))
		draw_rect(rect, color, false, 1.0)
		return
	if visibility <= 0.0:
		return
	var pulse = 0.5 + 0.5 * sin(time_alive * 3.0)
	draw_rect(rect, Color(color.r * 0.3, color.g * 0.3, color.b * 0.4, 0.75 * visibility))
	# lines along the door that slowly move, so it looks like magic and not like a wall
	var along_x = rect.size.x >= rect.size.y
	var length = rect.size.x if along_x else rect.size.y
	var thickness = rect.size.y if along_x else rect.size.x
	for i in 3:
		var offset = (float(i) + 0.5) / 3.0 * thickness - thickness / 2.0 + sin(time_alive * 2.0 + i) * 2.0
		var from = Vector2(-length / 2.0, offset) if along_x else Vector2(offset, -length / 2.0)
		var to = Vector2(length / 2.0, offset) if along_x else Vector2(offset, length / 2.0)
		draw_line(from, to, Color(color.r, color.g, color.b, (0.4 + 0.4 * pulse) * visibility), 1.0)
	draw_rect(rect, Color(color.r, color.g, color.b, (0.6 + 0.3 * pulse) * visibility), false, 1.0)
