extends Node2D
class_name SpellEffect

## Base for what a spell does in the world. SpellCaster creates the effect scene of the spell
## and calls setup(). Make a new kind of effect by extending this and overriding on_setup().
## (_ready runs BEFORE setup, so don't read `data` in _ready.)
##
## Existing effects:  projectile_effect, zone_effect, self_effect, lightning_effect

## The light that belongs to this spell (see add_light()). Null if the spell has no light.
var light: GlowLight
var data: SpellData
var caster: Node2D
var target_position: Vector2

func setup(spell_caster_node, origin: Vector2, target: Vector2, spell_data: SpellData):
	caster = spell_caster_node
	data = spell_data
	target_position = target
	global_position = origin
	z_index = 10
	on_setup()

func on_setup():
	pass

func enemies_near(center: Vector2, radius: float):
	var found = []
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if enemy.global_position.distance_to(center) <= radius:
			found.append(enemy)
	return found

## Adds a light to this effect, using the Light settings of the SpellData. It follows the effect.
## Does nothing if the spell has no light_radius.
func add_light(at: Vector2 = Vector2.ZERO):
	if data.light_radius <= 0.0:
		return null
	var new_light = GlowLight.new()
	new_light.color = data.color.lightened(0.25)
	new_light.radius = data.light_radius
	new_light.base_energy = data.light_energy
	new_light.flicker = data.light_flicker
	new_light.position = at
	add_child(new_light)
	light = new_light
	return new_light

## A short flash of light where the effect is (explosion, impact). Stays after the effect is gone.
func flash_light(at: Vector2, size: float = 1.6, duration: float = 0.3):
	if data.light_radius <= 0.0:
		return
	Lighting.flash(at, data.color.lightened(0.25), data.light_radius * size, data.light_energy * size, duration)
