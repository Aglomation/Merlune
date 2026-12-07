extends Control
class_name GestureCanvas

## Lets the player draw with the left mouse button and checks what the drawing looks like.
## Only listens while `enabled` is true (spells/casting_controller.gd turns it on while focusing).
## The recognizing itself is done by GestureRecognizer, this script handles mouse + feedback line.

## Emitted when the left button is pressed. start_position is in screen coordinates.
signal starting_draw(start_position)
## Emitted when the left button is released after a real attempt. gesture_name is "" when
## nothing matched. Plain clicks and tiny wiggles don't emit anything.
signal draw_complete(gesture_name)
## Emitted while drawing when what the drawing looks like changes ("" = nothing).
## Used to show which spell you are about to cast.
signal match_changed(gesture_name)

@export var gesture_templates: Array[GestureTemplate] = []
## Max average distance to still count as a match. Lower = stricter.
## Only used by templates that don't have their own max_score.
@export_range(0.1, 0.5) var match_threshold: float = 0.20
@export_range(0.05, 1.0) var closed_shape_gap_tolerance: float = 0.35
## Drawings smaller than this (in screen pixels) never match anything.
@export var min_gesture_size_px: float = 40.0
@export var default_line_color: Color = Color.WEB_GRAY
@export var none_line_color: Color = Color.WHITE
@export var line_width: float = 6.0
## Turn off to stop listening to the mouse (death screen, menus...).
@export var enabled: bool = true
## Prints every recognition attempt to the output panel.
@export var debug_print: bool = false

## A new point is only added when the mouse has moved this far (screen pixels).
const MIN_POINT_DISTANCE = 4.0
## The "what does it look like" check while drawing runs at most this often. It is the slowest
## part, and the final check when you let go is always done.
const PREVIEW_INTERVAL_MSEC = 50

var current_stroke: Array[Vector2] = []
var is_drawing: bool = false
var feedback_line: Line2D
var previewed_name: String = ""
var last_preview_msec: int = 0

func _ready() -> void:
	# Adds the visual feedback stuff
	feedback_line = Line2D.new()
	feedback_line.default_color = default_line_color
	feedback_line.width = line_width
	feedback_line.antialiased = true
	feedback_line.joint_mode = Line2D.LINE_JOINT_ROUND
	feedback_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	feedback_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(feedback_line)

func _exit_tree() -> void:
	Input.use_accumulated_input = true

# Alt-tabbing in the middle of a drawing would otherwise leave it stuck
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_stroke()

# Detects user input and starts the guessing thing
func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			start_stroke(event.position)
		else:
			end_stroke()
	elif event is InputEventMouseMotion and is_drawing:
		continue_stroke(event.position)

# Starts stroking it.
func start_stroke(pos: Vector2) -> void:
	is_drawing = true
	current_stroke = [pos]
	feedback_line.points = current_stroke
	feedback_line.default_color = default_line_color
	previewed_name = ""
	# By default Godot merges all the mouse movement of a frame into one event. A fast stroke
	# then has few points and the corners of a star get cut off. Off while drawing.
	Input.use_accumulated_input = false
	starting_draw.emit(pos)

# Passes the mouse location to the gesture alg thingy
func continue_stroke(pos: Vector2) -> void:
	if current_stroke.is_empty() or current_stroke[-1].distance_to(pos) > MIN_POINT_DISTANCE:
		current_stroke.append(pos)
		feedback_line.add_point(pos)
		update_preview()

# Checks what the drawing looks like so far and colours the line (not more often than PREVIEW_INTERVAL_MSEC)
func update_preview() -> void:
	var now := Time.get_ticks_msec()
	if now - last_preview_msec < PREVIEW_INTERVAL_MSEC:
		return
	last_preview_msec = now

	var result := _recognize(current_stroke)
	var matched_name: String = result["name"]

	if matched_name != "":
		if debug_print:
			print("It's a %s (%.3f)" % [matched_name, result["score"]])
		# Changes color to the spell color if matched
		for template in gesture_templates:
			if template.gesture_name == matched_name:
				feedback_line.default_color = template.spell_color
				break
	else:
		if debug_print:
			print("Closest'%s' (%.3f)" % [result["closest"], result["score"]])
		# Reverts to default color if you mess it up
		if result["score"] == INF:
			feedback_line.default_color = default_line_color
		else:
			feedback_line.default_color = none_line_color

	if matched_name != previewed_name:
		previewed_name = matched_name
		match_changed.emit(matched_name)

# When you stop stroking it or smth
func end_stroke() -> void:
	if not is_drawing:
		return
	is_drawing = false
	Input.use_accumulated_input = true

	# Plain clicks and tiny wiggles aren't spell attempts, just ignore those
	var size_px := GestureRecognizer.get_bounding_box_diagonal(current_stroke)
	if current_stroke.size() >= 4 and size_px >= min_gesture_size_px * 0.5:
		# Gets final result (always checked, the preview above might be a bit old)
		var result := _recognize(current_stroke)
		var gesture_name: String = result["name"]
		if debug_print:
			print("Final: '%s', closest '%s' (%.3f)" % [gesture_name, result["closest"], result["score"]])
		draw_complete.emit(gesture_name)
		# (optional) a Label child called "Label" shows the result, handy for testing
		if has_node("Label"):
			$Label.text = gesture_name if gesture_name else "Fail"

	# Removes the lines
	feedback_line.clear_points()
	current_stroke.clear()
	_reset_preview()

# Throws the current stroke away without recognizing it
func cancel_stroke() -> void:
	is_drawing = false
	Input.use_accumulated_input = true
	if feedback_line != null:
		feedback_line.clear_points()
	current_stroke.clear()
	_reset_preview()

func _reset_preview() -> void:
	if previewed_name != "":
		previewed_name = ""
		match_changed.emit("")

# Single place that wires up the thresholds, so the live-preview
# and final-commit calls can never drift out of sync with each other.
# Returns the whole result dict (name, closest, score, scores).
func _recognize(stroke: Array[Vector2]) -> Dictionary:
	return GestureRecognizer.recognize_scored(
		stroke,
		gesture_templates,
		match_threshold,
		closed_shape_gap_tolerance,
		min_gesture_size_px
	)
