extends Node
class_name CastingController

## Everything about the way you cast: the right click "aim" mode, the slow motion, locking the aim,
## showing what you are about to cast and finally casting it. Child of Main, which calls setup().
##
##   1. Hold right click: aim mode. A crosshair follows the mouse. While you have focus left, time
##      slows down and the world gets darker.
##   2. Press left click on the thing you want to hit. The aim is locked to that spot.
##   3. Keep the left button down and draw the symbol anywhere on the screen.
##   4. Let go of the left button: the spell is cast at the locked aim point.
##
## TARGET LOCK: you don't have to click exactly on an enemy. When the mouse is close to one, the
## crosshair slides onto it, and if you start drawing then, the aim locks onto the ENEMY instead of
## the spot: the crosshair follows it while you draw and the spell goes where it is when you finish.
##
## Esc while drawing cancels the spell. Once you have started drawing, letting go of right click
## doesn't cancel it, only letting go of the left button finishes it.
##
## FOCUS METER: the slow motion costs focus (it is only the slow motion that costs, you can always aim
## and draw). It refills when you are not aiming. When it runs out the game goes back to normal speed in
## the middle of your drawing, so use it for the spells that matter.

signal focus_changed(current, maximum)
## The slow motion ended because the focus ran out, or couldn't start because there is too little.
signal focus_empty

const SLOW_TIME_SCALE = 0.2

@export var max_focus: float = 100.0
## Focus used per REAL second while time is slowed down (20 = 5 seconds from full).
@export var drain_per_second: float = 20.0
## Focus gained per real second when you are not aiming.
@export var regen_per_second: float = 18.0
## Real seconds after you stop aiming before the focus starts to refill.
@export var regen_delay: float = 0.7
## Slow motion only starts if you have at least this much, so you never get tiny slowdowns.
@export var min_focus_to_slow: float = 25.0
## The crosshair is pulled onto an enemy when the mouse is this close to it (world pixels).
@export var target_lock_radius: float = 28.0
## How fast the crosshair slides onto an enemy and back off it. Higher = snappier.
@export var target_slide_speed: float = 20.0

## Turned off during level changes and the death screen. Turning it off ends aim mode.
var enabled: bool = true:
	set(value):
		enabled = value
		if !enabled and is_aiming:
			set_aiming(false)

var player: Player
var gesture_canvas: GestureCanvas
var aim_reticle: AimReticle
var ambient: AmbientLight

var focus: float = 100.0
## Right click held (or drawing): crosshair and drawing work.
var is_aiming: bool = false
## Time is slowed down. Only possible while aiming and with focus left.
var is_slow: bool = false
var aim_locked: bool = false
## Where the spell will go, in world coordinates.
var aim_position: Vector2 = Vector2.ZERO
## The enemy the crosshair is pulled onto (null = no enemy near the mouse).
var hovered_enemy: Node2D
## How far the crosshair is from the mouse. Slides towards (enemy - mouse) when an enemy is hovered
## and back to zero when not, so the crosshair never jumps but also never lags behind the mouse.
var aim_offset: Vector2 = Vector2.ZERO
## While drawing: the enemy the aim is locked onto. Null = locked onto a spot on the ground.
var locked_enemy: Node2D
## The spell the current drawing looks like (null = not a spell).
var preview_spell: SpellData
var preview_gesture_name: String = ""
var regen_pause_left: float = 0.0

func _ready() -> void:
	focus = max_focus

func setup(player_node, canvas, reticle, ambient_light):
	player = player_node
	gesture_canvas = canvas
	aim_reticle = reticle
	ambient = ambient_light

	# drawing only works while aiming
	gesture_canvas.enabled = false
	gesture_canvas.starting_draw.connect(_on_draw_started)
	gesture_canvas.draw_complete.connect(_on_draw_complete)
	gesture_canvas.match_changed.connect(_on_match_changed)
	color_strokes_like_spells()
	focus_changed.emit(focus, max_focus)

# Time must never stay slowed (and the mouse hidden) when the game closes.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if player == null:
		return
	# the slow motion makes delta smaller, the meter has to run on real time
	var real_delta = delta / max(Engine.time_scale, 0.01)

	# letting go of right click doesn't stop a drawing that has already started
	var wants_aim = enabled && (Input.is_action_pressed("mouse_right") || gesture_canvas.is_drawing) && !player.health.dead
	if wants_aim != is_aiming:
		set_aiming(wants_aim)

	if gesture_canvas.is_drawing && Input.is_action_just_pressed("ui_cancel"):
		cancel_drawing()

	update_focus_meter(real_delta)

	if is_aiming:
		update_aim(real_delta)
		update_aim_reticle()

func update_aim(real_delta: float):
	if aim_locked:
		# follow the locked enemy; if it dies the aim stays where it died
		if is_alive_enemy(locked_enemy):
			aim_position = locked_enemy.global_position
		return

	var mouse = player.get_global_mouse_position()
	hovered_enemy = find_enemy_to_lock(mouse)
	var wanted_offset = Vector2.ZERO
	if hovered_enemy != null:
		wanted_offset = hovered_enemy.global_position - mouse
	# real time, so the slide is just as fast in slow motion. 1 - exp(...) makes it the same on any frame rate
	aim_offset = aim_offset.lerp(wanted_offset, 1.0 - exp(-target_slide_speed * real_delta))
	aim_position = mouse + aim_offset

## The closest enemy within target_lock_radius of the point. The one already hovered stays a bit
## longer (1.4x the radius), so the crosshair doesn't flicker between enemy and ground at the edge.
func find_enemy_to_lock(point: Vector2):
	if is_alive_enemy(hovered_enemy) && hovered_enemy.global_position.distance_to(point) <= target_lock_radius * 1.4:
		return hovered_enemy
	var closest = null
	var closest_distance = target_lock_radius
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		var distance = enemy.global_position.distance_to(point)
		if distance <= closest_distance:
			closest = enemy
			closest_distance = distance
	return closest

## Dead enemies leave the "Enemy" group straight away but stay around a moment for the fade out.
func is_alive_enemy(node) -> bool:
	return is_instance_valid(node) && node.is_in_group("Enemy")

func update_focus_meter(real_delta: float):
	var focus_before = focus
	if is_slow:
		focus = max(focus - drain_per_second * real_delta, 0.0)
		if focus <= 0.0:
			set_slow_motion(false)
			focus_empty.emit()
	elif !is_aiming:
		# nothing refills while you aim, even when the slow motion is off
		regen_pause_left -= real_delta
		if regen_pause_left <= 0.0:
			focus = min(focus + regen_per_second * real_delta, max_focus)
	if focus != focus_before:
		focus_changed.emit(focus, max_focus)

func refill_focus():
	focus = max_focus
	focus_changed.emit(focus, max_focus)

func set_aiming(on: bool):
	is_aiming = on
	gesture_canvas.enabled = on
	# the crosshair replaces the mouse cursor while aiming
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE

	if on:
		if focus >= min_focus_to_slow:
			set_slow_motion(true)
		else:
			focus_empty.emit()
		return

	set_slow_motion(false)
	regen_pause_left = regen_delay
	cancel_drawing()
	hovered_enemy = null
	aim_offset = Vector2.ZERO
	aim_reticle.hide_aim()

func set_slow_motion(on: bool):
	if is_slow == on:
		return
	is_slow = on
	Engine.time_scale = SLOW_TIME_SCALE if on else 1.0

	# the world gets darker (the lights stay) and the player's own light gets brighter
	ambient.set_focus(on)
	player.set_focus_glow(on)

## Throws away the drawing without casting anything.
func cancel_drawing():
	gesture_canvas.cancel_stroke()
	aim_locked = false
	locked_enemy = null
	# the mouse has moved while drawing, the old slide doesn't fit anymore
	aim_offset = Vector2.ZERO
	preview_spell = null
	preview_gesture_name = ""

# The reticle lives in the UI layer so it isn't darkened, so world positions have to be
# converted to screen positions.
func update_aim_reticle():
	var world_to_screen = player.get_viewport().get_canvas_transform()
	var on_enemy = is_alive_enemy(locked_enemy) if aim_locked else is_alive_enemy(hovered_enemy)
	aim_reticle.show_aim(world_to_screen * player.global_position, world_to_screen * aim_position, aim_locked, on_enemy)

	if preview_spell != null:
		# the spell the drawing looks like. Greyed out and with a timer while it can't be cast yet
		var text = preview_spell.display_name
		var color = preview_spell.color
		var delay = player.spell_caster.get_remaining_delay(preview_spell)
		if delay > 0:
			text += " (%.1fs)" % delay
			color = Color(0.6, 0.6, 0.65)
		var target = player.spell_caster.get_target(preview_spell, aim_position)
		aim_reticle.set_preview(text, color, world_to_screen * target, preview_spell.cast_range * world_to_screen.get_scale().x)
	elif preview_gesture_name != "":
		# looks like a shape that is not a spell (a circle...)
		aim_reticle.set_preview(preview_gesture_name + "?", Color(0.6, 0.6, 0.65), world_to_screen * aim_position, 0.0)
	else:
		aim_reticle.clear_preview()

func _on_match_changed(gesture_name):
	preview_gesture_name = gesture_name
	preview_spell = player.spell_caster.get_spell(gesture_name)

func _on_draw_started(_start_position):
	# the aim stays where the crosshair is (on the hovered enemy if there is one), not exactly where
	# the button went down, so you can be a bit off
	aim_locked = true
	locked_enemy = hovered_enemy if is_alive_enemy(hovered_enemy) else null
	if locked_enemy != null:
		aim_position = locked_enemy.global_position

func _on_draw_complete(gesture_name):
	aim_locked = false
	locked_enemy = null
	aim_offset = Vector2.ZERO
	preview_spell = null
	preview_gesture_name = ""
	player.spell_caster.cast_gesture(gesture_name, aim_position)

# While drawing, the line gets the colour of the gesture it looks like.
# This makes that the colour of the spell it will cast.
func color_strokes_like_spells():
	for spell in player.spell_caster.spells:
		for template in gesture_canvas.gesture_templates:
			if template.gesture_name.to_lower() == spell.gesture_name.to_lower():
				template.spell_color = spell.color
