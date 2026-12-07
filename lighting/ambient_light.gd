extends CanvasModulate
class_name AmbientLight

## The brightness of the world before any lights are added (Main has one, called Ambient).
## Two things decide the colour:
##   base_color    set by the level (Level.ambient_color)
##   focus amount  0 = normal, 1 = full focus. While you are in slow motion the world gets darker and
##                 bluer around the lights, so the spells you cast stand out more.
## CastingController calls set_focus(), Main sets base_color when a level loads.

## What the base colour is multiplied with at full focus.
const FOCUS_MULTIPLIER = Color(0.55, 0.55, 0.8)

var base_color: Color = Color(1, 1, 1):
	set(value):
		base_color = value
		update_color()

var focus_amount: float = 0.0:
	set(value):
		focus_amount = value
		update_color()

var focus_tween: Tween

func update_color():
	color = base_color.lerp(base_color * FOCUS_MULTIPLIER, focus_amount)

func set_focus(on: bool, duration: float = 0.15):
	if focus_tween:
		focus_tween.kill()
	# ignores the time scale, otherwise the fade would be 5 times slower in slow motion
	focus_tween = create_tween().set_ignore_time_scale(true)
	focus_tween.tween_property(self, "focus_amount", 1.0 if on else 0.0, duration)
