class_name GestureTemplate
extends Resource

@export var gesture_name: String = "New Gesture"
@export var points: Array[Vector2] = []
@export var spell_color: Color = Color.WHITE
@export var bidirectional: bool = true
## If true, the system will test every possible starting point along the loop.
@export var is_closed_shape: bool = false
@export var allow_flipped_h: bool = false
@export var normalize_on_load: bool = true
## Highest score that still counts as this gesture. Lower = stricter.
## 0 = use the match_threshold of the GestureCanvas. Simple shapes (a line) need a low number or
## almost anything matches them, shapes with lots of detail (a star) can have a higher one.
@export var max_score: float = 0.0
## How many degrees the drawing can be turned, in both directions, and still match.
## 0 = it has to be drawn exactly like the template. A straight line can use 90 so every
## direction counts. Keep it low for closed shapes, every extra step makes matching slower.
@export var rotation_tolerance_deg: float = 0.0

## Cached versions of the points (flipped / backwards) so they aren't rebuilt for every comparison.
var _variants: Array = []

func _init() -> void:
	call_deferred("_check_optimize")

func _check_optimize() -> void:
	if normalize_on_load and not points.is_empty():
		optimize_template()

## Every way the shape is allowed to be drawn: flipped and/or backwards if the template allows it.
func get_variants() -> Array:
	if _variants.is_empty():
		var flip_options: Array[bool] = [false]
		if allow_flipped_h:
			flip_options.append(true)
		var reverse_options: Array[bool] = [false]
		if bidirectional:
			reverse_options.append(true)

		for flip in flip_options:
			for backwards in reverse_options:
				var variant: Array[Vector2] = points.duplicate()
				if flip:
					variant = GestureRecognizer.flip_horizontal(variant)
				if backwards:
					variant.reverse()
				_variants.append(variant)
	return _variants

func optimize_template() -> void:
	_variants.clear()
	if is_closed_shape:
		points = GestureRecognizer.resample_closed(points, GestureRecognizer.NUM_POINTS)
	else:
		points = GestureRecognizer.resample(points, GestureRecognizer.NUM_POINTS)
	points = GestureRecognizer.normalize_shape(points)
