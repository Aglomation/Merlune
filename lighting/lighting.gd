class_name Lighting

## Helpers for the lighting. The game is lit like this:
##   - AmbientLight (a CanvasModulate in main.tscn) is how bright everything is WITHOUT any lights.
##     Every level sets its own, see Level.ambient_color.
##   - Every GlowLight adds light on top of that (spells, the player, enemies, lamps, fires...).
##   - Things that should never be dimmed (damage numbers, sparks) live in the Overlay layer of Main.

## The light texture is a soft round gradient. Its radius in pixels when texture_scale is 1.
const TEXTURE_RADIUS = 64.0

static var shared_texture: GradientTexture2D

## One soft round light texture shared by all lights. Made here in code, there is no image file.
static func get_light_texture() -> GradientTexture2D:
	if shared_texture == null:
		var gradient = Gradient.new()
		# bright in the middle and fading smoothly to nothing (brightness and alpha both fade)
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		gradient.colors = PackedColorArray([
			Color(1, 1, 1, 1),
			Color(0.55, 0.55, 0.55, 0.55),
			Color(0.12, 0.12, 0.12, 0.12),
			Color(0, 0, 0, 0),
		])
		var texture = GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		texture.width = int(TEXTURE_RADIUS * 2)
		texture.height = int(TEXTURE_RADIUS * 2)
		shared_texture = texture
	return shared_texture

## Where lights go so they light the world: the World node in Main (it is in the group "World").
static func world_root():
	return Engine.get_main_loop().get_first_node_in_group("World")

## A light that appears, fades away and removes itself. For explosions, impacts, lightning...
static func flash(position: Vector2, color: Color, radius: float, energy: float, duration: float = 0.25):
	var root = world_root()
	if root == null || radius <= 0.0:
		return
	var light = GlowLight.new()
	light.color = color
	light.radius = radius
	light.base_energy = energy
	root.add_child(light)
	light.global_position = position
	light.fade_out(duration, true)
