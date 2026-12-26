extends CharacterBody2D
class_name Enemy

## Base enemy: walks towards the player, hurts on contact and takes spell hits.
## New enemy type: make an inherited scene of enemy.tscn (see ghost.tscn), change the sprite
## and the numbers below. For different movement, extend this script and rewrite
## physics_process or chase_velocity().
##
## Walls: enemies walk straight at the player when they can see them, otherwise they follow a path
## around the walls (A*, from the level's LevelGrid). can_pass_walls skips all that and lets the enemy
## float through walls and over the darkness instead (phantoms do it).
##
## Sleeping: an enemy placed in a level with a notice_distance sleeps until it sees you. If you then
## get away (out of sight for a while, or very far), it gives up, floats back home and falls asleep again.

@export var display_name: String = "Enemy"
@export var max_health: float = 30.0
@export var max_speed: float = 38.0
## Heavier enemies get pushed back less.
@export var weight: float = 1.0
@export var contact_damage: float = 8.0
@export var contact_knockback: float = 110.0
## Seconds between contact hits.
@export var contact_cooldown: float = 0.9
@export var bob_height: float = 2.0
## Colour of the sprite. Phantoms use a dark purple.
@export var base_tint: Color = Color(1, 1, 1)
## The soft light around the enemy, so it can be seen in the dark.
@export var glow_color: Color = Color(0.7, 0.85, 1.0)
@export var glow_radius: float = 42.0
@export var glow_energy: float = 0.6
## Ignores walls: no collision with the map and no pathfinding, just straight at the player.
@export var can_pass_walls: bool = false
## Enemies placed in a level wait until the player comes this close AND can be seen, then they start
## chasing (and wake up the enemies next to them). Getting hurt wakes them too.
## 0 = chases from the start and never gives up (enemies from spawners and wave rooms are always 0).
@export var notice_distance: float = 0.0
## A sleeper that is chasing you gives up when you are farther away than this...
@export var lose_track_distance: float = 320.0
## ...or when it hasn't seen you for this many seconds (while you are farther than notice_distance,
## so hiding right around the corner doesn't work).
@export var lose_track_time: float = 3.0

## What the enemy is doing. Only enemies with a notice_distance ever sleep or go home.
enum Mood { SLEEPING, CHASING, GOING_HOME }

## How often (seconds) the enemy looks around: can it see the player, should it wake up or give up,
## and which way to walk. Not every frame, because seeing and pathfinding cost a bit.
const THINK_TIME = 0.3
## How close to a corner of the path the enemy has to get before it heads for the next one.
const PATH_POINT_REACHED = 6.0
## Half the width of the "can I see the player" check. A bit less than the collision radius (6), so
## an enemy that sees you around a corner doesn't get stuck on that corner.
const SIGHT_HALF_WIDTH = 5.0
## Sleeping enemies this close to one that notices the player wake up too.
const WAKE_UP_RADIUS = 110.0

@onready var sprite = $Sprite2D
@onready var health = $Health
@onready var status = $Status
@onready var hitbox = $Hitbox
@onready var glow = $Glow

var player: Node2D
var is_stunned: bool = false
var can_attack: bool = true
var flash_tween: Tween
var bob_time: float = 0.0
## The level this enemy is in, for pathfinding. Null if it's not inside a Level.
var level: Level
## Points to walk through to reach the player (or home). Empty while the goal is in sight.
var path: PackedVector2Array = PackedVector2Array()
var time_until_think: float = 0.0
var mood: Mood = Mood.CHASING
## Where a sleeper was placed. It goes back here when it loses you.
var home_position: Vector2
var time_out_of_sight: float = 0.0

func _ready() -> void:
	add_to_group("Enemy")
	health.max_health = max_health
	health.health = max_health
	health.health_changed.connect(queue_redraw)
	status.burn_tick.connect(_on_burn_tick)
	status.reaction.connect(_on_reaction)
	sprite.self_modulate = base_tint
	glow.color = glow_color
	glow.radius = glow_radius
	glow.base_energy = glow_energy
	# random start so the enemies don't all float up and down in sync
	bob_time = randf() * TAU
	# and so they don't all do their path search in the same frame
	time_until_think = randf() * THINK_TIME
	level = find_level()
	# only sleepers use it, and they are placed in the scene, so they already have their position here
	home_position = global_position
	mood = Mood.SLEEPING if notice_distance > 0.0 else Mood.CHASING
	if can_pass_walls:
		set_collision_mask_value(1, false)

func _physics_process(delta: float) -> void:
	if health.dead:
		return
	if !is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	# after being hit the enemy slides in the knockback direction instead of walking
	if is_stunned:
		velocity = velocity.move_toward(Vector2.ZERO, 400 * delta)
		move_and_slide()
		return

	time_until_think -= delta
	if time_until_think <= 0:
		time_until_think = THINK_TIME
		think()

	match mood:
		Mood.SLEEPING:
			return
		Mood.CHASING:
			velocity = chase_velocity()
			move_and_slide()
			attack_player_on_contact()
		Mood.GOING_HOME:
			# checked every frame (not in think) so it doesn't float past home and back
			if global_position.distance_to(home_position) <= PATH_POINT_REACHED:
				fall_asleep()
				return
			velocity = direction_along_path(home_position) * max_speed * status.speed_multiplier()
			move_and_slide()

func _process(delta: float) -> void:
	bob_time += delta * 4.0
	sprite.position.y = sin(bob_time) * bob_height
	# look at the player while chasing, otherwise look where it's going
	if mood == Mood.CHASING && is_instance_valid(player):
		sprite.flip_h = player.global_position.x < global_position.x
	elif absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x < 0
	sprite.modulate = status.tint()

func chase_velocity():
	var to_player = player.global_position - global_position
	# stops right next to the player instead of shaking on top of them
	if to_player.length() <= 8:
		return Vector2.ZERO
	var direction = (direction_along_path(player.global_position) + separation_push() * 0.8).normalized()
	return direction * max_speed * status.speed_multiplier()

## Straight at the goal if nothing is in the way, otherwise towards the next point of the path.
func direction_along_path(goal: Vector2):
	if path.is_empty():
		return global_position.direction_to(goal)
	while path.size() > 1 && global_position.distance_to(path[0]) < PATH_POINT_REACHED:
		path.remove_at(0)
	return global_position.direction_to(path[0])

## Every THINK_TIME seconds: wake up, give up or get home, and find the way to where it's going.
## (The player moves, so an old path goes out of date.)
func think():
	var distance = global_position.distance_to(player.global_position)
	var sees_player = can_see(player.global_position)

	if mood != Mood.CHASING && distance <= notice_distance && sees_player:
		notice_player()
	elif mood == Mood.CHASING && player_got_away(distance, sees_player):
		give_up()

	match mood:
		Mood.CHASING:
			path = find_path_to(player.global_position, sees_player)
		Mood.GOING_HOME:
			path = find_path_to(home_position, can_see(home_position))

## Empty when the enemy can walk straight there (or there is no way at all, then it tries straight).
func find_path_to(goal: Vector2, goal_in_sight: bool) -> PackedVector2Array:
	if can_pass_walls || level == null || goal_in_sight:
		return PackedVector2Array()
	return level.grid.find_path(global_position, goal)

## True if there is no wall between the enemy and the point. Checks two lines, one on each side of
## the enemy, so it doesn't count as "seen" when only the middle of the enemy would fit past a corner.
func can_see(point: Vector2) -> bool:
	var space = get_world_2d().direct_space_state
	var sideways = global_position.direction_to(point).orthogonal() * SIGHT_HALF_WIDTH
	for offset in [sideways, -sideways]:
		# 1 = only the "world" physics layer (walls, NPCs)
		var query = PhysicsRayQueryParameters2D.create(global_position + offset, point + offset, 1)
		if !space.intersect_ray(query).is_empty():
			return false
	return true

## Wakes up (or turns around on the way home) and chases the player.
func notice_player():
	if mood == Mood.CHASING:
		return
	mood = Mood.CHASING
	time_out_of_sight = 0.0
	path = PackedVector2Array()
	VFX.floating_text(global_position + Vector2(0, -22), "!", Color(1, 0.85, 0.3), 12)
	for other in get_tree().get_nodes_in_group("Enemy"):
		if other != self && other.global_position.distance_to(global_position) <= WAKE_UP_RADIUS:
			other.notice_player()

## Only sleepers give up, enemies from wave rooms and spawners chase you forever.
func player_got_away(distance: float, sees_player: bool) -> bool:
	if notice_distance <= 0.0:
		return false
	if distance > lose_track_distance:
		return true
	if sees_player || distance <= notice_distance:
		time_out_of_sight = 0.0
	else:
		time_out_of_sight += THINK_TIME
	return time_out_of_sight >= lose_track_time

func give_up():
	mood = Mood.GOING_HOME
	path = PackedVector2Array()
	VFX.floating_text(global_position + Vector2(0, -22), "?", Color(0.75, 0.8, 0.95), 12)

func fall_asleep():
	mood = Mood.SLEEPING
	velocity = Vector2.ZERO
	path = PackedVector2Array()

func find_level():
	var node = get_parent()
	while node != null && !(node is Level):
		node = node.get_parent()
	return node

## Pushes away from other enemies that are too close so they don't stack into one blob.
func separation_push():
	const PUSH_DISTANCE = 22.0
	var push = Vector2.ZERO
	for other in get_tree().get_nodes_in_group("Enemy"):
		if other == self:
			continue
		var away = global_position - other.global_position
		var distance = away.length()
		if distance > 0.01 && distance < PUSH_DISTANCE:
			push += away / distance * (1.0 - distance / PUSH_DISTANCE)
	return push

func attack_player_on_contact():
	if !can_attack:
		return
	for area in $ContactArea.get_overlapping_areas():
		if area is HitboxComponent:
			var attack = Attack.new()
			attack.attack_damage = contact_damage
			attack.knockback_force = contact_knockback
			attack.attack_position = global_position
			area.damage(attack)
			can_attack = false
			await get_tree().create_timer(contact_cooldown).timeout
			can_attack = true
			return

## Called by HealthComponent after it has subtracted the damage.
func damage(attack):
	notice_player()
	start_white_flash()
	VFX.floating_text(global_position + Vector2(0, -14), str(roundi(attack.attack_damage)), Attack.element_color(attack.element).lightened(0.3))
	# attacks without stun (burning) shouldn't interrupt walking
	if attack.stun_time <= 0:
		return

	is_stunned = true
	velocity = (global_position - attack.attack_position).normalized() * attack.knockback_force / weight
	await get_tree().create_timer(attack.stun_time).timeout
	is_stunned = false

## Called by HealthComponent when health reaches 0. The enemy is freed after this finishes.
func death():
	remove_from_group("Enemy")
	set_process(false)
	status.set_process(false)
	# can't be hit anymore while fading out
	hitbox.set_deferred("monitorable", false)
	GameHandler.enemy_died.emit(display_name, global_position)
	glow.fade_out(0.25)
	VFX.burst(global_position, Color(0.85, 0.92, 1), 18, 70.0)
	var tween = create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
	await tween.finished

# health bar above the head, only visible after taking damage
func _draw() -> void:
	if health.dead || health.health >= health.max_health:
		return
	var ratio = health.health / health.max_health
	draw_rect(Rect2(-8, -22, 16, 2), Color(0.1, 0, 0, 0.8))
	draw_rect(Rect2(-8, -22, 16 * ratio, 2), Color(0.9, 0.2, 0.25))

func start_white_flash():
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()

	sprite.self_modulate = Color(10, 10, 10)

	flash_tween = create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	flash_tween.tween_property(sprite, "self_modulate", base_tint, 0.3)

# Burning damage goes straight to health so it doesn't trigger element reactions.
func _on_burn_tick(damage_amount):
	var attack = Attack.new()
	attack.attack_damage = damage_amount
	attack.stun_time = 0.0
	attack.element = Attack.Element.FIRE
	health.damage(attack)

func _on_reaction(text, color):
	VFX.floating_text(global_position + Vector2(0, -26), text, color, 9)
