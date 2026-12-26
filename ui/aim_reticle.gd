extends Node2D
class_name AimReticle

## Crosshair at the aim point, a dotted line from the player to it, and (while you draw) a
## preview of the spell you are about to cast: its name, where it will land and its range.
## It is drawn in screen space (UI layer) so the dark focus effect doesn't dim it.
## spells/casting_controller.gd moves it every frame while you focus.

var line_start: Vector2 = Vector2.ZERO
## Locked = you have started drawing, the aim no longer follows the mouse.
var locked: bool = false
## The crosshair is on an enemy (hovered or locked). Shown as four corners closing in around it.
var on_enemy: bool = false
## 0..1, animates the corners in and out.
var enemy_amount: float = 0.0
var time_alive: float = 0.0

var preview_text: String = ""
var preview_color: Color = Color(1, 1, 1)
## Where the spell will really land (can be different from the aim: range limit, aim assist).
var preview_target: Vector2 = Vector2.ZERO
var preview_range: float = 0.0

func _ready() -> void:
	hide()

func show_aim(player_screen_position: Vector2, aim_screen_position: Vector2, is_locked: bool, is_on_enemy: bool = false):
	line_start = player_screen_position
	position = aim_screen_position
	locked = is_locked
	on_enemy = is_on_enemy
	show()
	queue_redraw()

func _process(delta: float) -> void:
	# real time, the game is in slow motion while aiming
	var real_delta = delta / max(Engine.time_scale, 0.01)
	time_alive += real_delta
	enemy_amount = move_toward(enemy_amount, 1.0 if on_enemy else 0.0, real_delta * 8.0)

func hide_aim():
	hide()
	clear_preview()
	enemy_amount = 0.0

## All positions are in screen coordinates. range_px 0 = the spell has no range limit.
func set_preview(text: String, color: Color, target_screen_position: Vector2, range_px: float):
	preview_text = text
	preview_color = color
	preview_target = target_screen_position
	preview_range = range_px

func clear_preview():
	preview_text = ""
	preview_range = 0.0

func _draw() -> void:
	var color = Color(1, 1, 1, 0.75)
	if locked:
		color = Color(1, 0.85, 0.3, 1)
	var from_player = line_start - position

	# how far the spell can reach, around the player
	if preview_range > 0:
		draw_arc(from_player, preview_range, 0.0, TAU, 48, Color(preview_color.r, preview_color.g, preview_color.b, 0.25), 1.0)

	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 24, color, 1.5)
	draw_line(Vector2(-14, 0), Vector2(-5, 0), color, 1.5)
	draw_line(Vector2(5, 0), Vector2(14, 0), color, 1.5)
	draw_line(Vector2(0, -14), Vector2(0, -5), color, 1.5)
	draw_line(Vector2(0, 5), Vector2(0, 14), color, 1.5)
	draw_enemy_corners(color)
	# line_start is in screen space, this node is at the aim point, so subtract our position
	draw_dashed_line(Vector2.ZERO, from_player, Color(color.r, color.g, color.b, 0.35), 1.0, 4.0)

	if preview_text == "":
		return
	# where the spell will land, if that is not where you are aiming
	var landing = preview_target - position
	if landing.length() > 3.0:
		draw_arc(landing, 6.0, 0.0, TAU, 20, preview_color, 1.5)
		draw_line(Vector2.ZERO, landing, Color(preview_color.r, preview_color.g, preview_color.b, 0.5), 1.0)
	# name of the spell next to the crosshair
	var font = ThemeDB.fallback_font
	draw_string_outline(font, Vector2(14, -12), preview_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(14, -12), preview_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, preview_color)

## Four corners around the crosshair that close in when it's on an enemy, and slowly turn once the
## aim is locked onto it, so you can see the spell will follow that enemy.
func draw_enemy_corners(color: Color):
	if enemy_amount <= 0.0:
		return
	var distance = lerpf(24.0, 15.0, ease(enemy_amount, 0.4))
	var spin = time_alive * 1.5 if locked else 0.0
	var corner_color = Color(color.r, color.g, color.b, color.a * enemy_amount)
	for i in 4:
		var angle = TAU / 4.0 * i + PI / 4.0 + spin
		var corner = Vector2.from_angle(angle) * distance
		# the two arms point back along the sides, so it looks like the corner of a square
		draw_line(corner, corner + Vector2.from_angle(angle + PI * 0.75) * 5.0, corner_color, 1.5)
		draw_line(corner, corner + Vector2.from_angle(angle - PI * 0.75) * 5.0, corner_color, 1.5)
