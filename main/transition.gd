extends CanvasLayer
class_name Transition

## Black fade between levels. Main calls these: `await transition.fade_out()` before changing
## the level and `await transition.fade_in()` after. It starts black so the first frame of the game
## isn't an empty world.

@onready var fade_rect = $FadeRect

var tween: Tween

func fade_out(duration: float = 0.35):
	await fade_to(1.0, duration)

func fade_in(duration: float = 0.35):
	await fade_to(0.0, duration)

func fade_to(alpha: float, duration: float):
	if tween:
		tween.kill()
	# ignores the time scale, so it works the same if the game is in slow motion
	tween = create_tween().set_ignore_time_scale(true)
	tween.tween_property(fade_rect, "color:a", alpha, duration)
	await tween.finished
