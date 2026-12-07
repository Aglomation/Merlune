extends PointLight2D
class_name GlowLight

## A round light. Use it for anything that glows: add it as a child, set the colour, the radius
## and (for fires and lamps) a bit of flicker. It sets up the light texture by itself.
## Unlike a plain PointLight2D, `radius` is in pixels.
##
## Lights ADD to the ambient light of the level, so they show most in dark places.

## How far the light reaches, in pixels.
@export var radius: float = 64.0:
	set(value):
		radius = value
		apply_radius()
## How bright it is. 1 = about the same as full daylight in the middle.
@export var base_energy: float = 1.0
## 0 = steady, 1 = flickers a lot (a campfire is about 0.3, a lamp 0.05).
@export_range(0.0, 1.0) var flicker: float = 0.0
@export var flicker_speed: float = 9.0

var time_offset: float = randf() * 100.0
var fade_tween: Tween

func _ready() -> void:
	texture = Lighting.get_light_texture()
	apply_radius()
	energy = base_energy

func apply_radius():
	texture_scale = radius / Lighting.TEXTURE_RADIUS

func _process(_delta: float) -> void:
	var factor = 1.0
	if flicker > 0.0:
		# a few sine waves on top of each other look random enough, and every light is a bit different
		var t = Time.get_ticks_msec() / 1000.0 * flicker_speed + time_offset
		factor += flicker * (0.5 * sin(t) + 0.3 * sin(t * 2.3 + 1.7) + 0.2 * sin(t * 4.1 + 0.4))
	energy = max(base_energy * factor, 0.0)

## Fades the light to nothing. free_when_done removes the node afterwards.
func fade_out(duration: float, free_when_done: bool = false):
	fade_to(0.0, duration)
	if free_when_done:
		await fade_tween.finished
		queue_free()

## Changes base_energy smoothly.
func fade_to(target_energy: float, duration: float):
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(self, "base_energy", target_energy, duration)
