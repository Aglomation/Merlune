# Lighting

The game is dark and lit from the things in it. It works with three pieces:

```
Ambient light   how bright the world is WITHOUT any lights. One per level (Level.ambient_color)
Lights          add light on top of that. GlowLight is the one to use for everything
Overlay layer   a layer in Main for things that must never be dimmed (damage numbers, sparks)
```

Lights ADD to the ambient light. A dark level with lights looks the best, and a bright level makes the
lights hardly show.

```
lighting/
  glow_light.gd     GlowLight: a round light with a radius in pixels, a colour and optional flicker
  ambient_light.gd  AmbientLight: the CanvasModulate in Main. Level colour + the focus darkening
  lighting.gd       the light texture (made in code) and Lighting.flash() for short flashes
  lamp.tscn         a steady warm light
  campfire.tscn     a strong, flickering light
```
`lamp.tscn` and `campfire.tscn` use the Godot logo as a placeholder sprite, replace it with real art.

## Put a lamp or a fire in a level
Drag `lighting/lamp.tscn` (or `campfire.tscn`) into the `Entities` node of a level and move it. Select its `Light`
node and change `color`, `radius`, `base_energy` and `flicker`.

## Make a new kind of light source
Make a scene with your sprite and a `PointLight2D` node. Give the PointLight2D the script `lighting/glow_light.gd`
(Script > Load). You can now set `radius` (in pixels), `base_energy` and `flicker`. No texture is needed, it is
set up by the script. Save the scene in `lighting/` and drag it into levels like the lamp.

## Make the level darker or brighter
Select the root node of the level and change `ambient_color`. White is fully lit, dark blue is night.
Hub (0.6, 0.6, 0.74) is a dusk, the arena (0.36, 0.4, 0.58) is darker.

## Light from spells
Every SpellData has a Light section: `light_radius` (0 = no light), `light_energy` and `light_flicker`.
- projectile: the light follows it and a brighter flash is left where it hits
- zone (lava): a flickering light that fades together with the zone
- lightning: a light every 70 pixels along the bolt, all flickering and fading with it
- self (heal): a pulse of light on the player

## Focus mode and the darkness
While you are in slow motion the ambient light gets darker and bluer, but the lights keep their brightness. So
the fireballs, lightning and lamps stand out more. The player's own glow also gets brighter so the cat isn't
lost. The size of the darkening is `FOCUS_MULTIPLIER` in `ambient_light.gd`.

## Things that should not be dimmed
Everything in `vfx/vfx.gd` (particles, rings, damage numbers) is added to the Overlay layer of Main, which isn't
affected by the ambient light. If a label in a level looks too dark, give it a `modulate` brighter than white,
like (1.7, 1.7, 1.7), it is multiplied with the ambient light (the NPC prompt and the exit labels do that).

## Later: shadows
`GlowLight` is a PointLight2D, so you can turn on `Shadow > Enabled` on it and add `LightOccluder2D` nodes to
walls and trees. It costs more the more lights have shadows on, so only do it for the important ones.
