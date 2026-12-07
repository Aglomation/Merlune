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
		if !aim_locked:
			aim_position = player.get_global_mouse_position()
		update_aim_reticle()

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
	preview_spell = null
	preview_gesture_name = ""

# The reticle lives in the UI layer so it isn't darkened, so world positions have to be
# converted to screen positions.
func update_aim_reticle():
	var world_to_screen = player.get_viewport().get_canvas_transform()
	aim_reticle.show_aim(world_to_screen * player.global_position, world_to_screen * aim_position, aim_locked)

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
	# the mouse is exactly where the left button was pressed
	aim_position = player.get_global_mouse_position()
	aim_locked = true

func _on_draw_complete(gesture_name):
	aim_locked = false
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
