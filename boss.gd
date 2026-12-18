extends CharacterBody2D

const Effects = preload("res://effects/effects.gd")
const Sfx = preload("res://sfx/sfx.gd")

@export var hp := 58   # 15 hits in phase 1, 10 in phase 2, 33 in phase 3
@export var speed := 90

@onready var sprite = $AnimatedSprite2D

var player
var landed := false
var phase := 1
const PHASE2_HP := 43
const PHASE3_HP := 33
var hurt_time := 0.0      # while > 0 the hurt frame is shown
var goo_timer := 0.0      # counts down to the next goo drop on the floor

func _ready():
	add_to_group("enemies")
	add_to_group("boss")

	sprite.play("phase1")

	drop_in(500.0, 0.6)

func _process(delta):
	# go back to the normal wobble once the hurt frame has been shown
	if hurt_time > 0:
		hurt_time -= delta
		if hurt_time <= 0:
			sprite.play("phase" + str(phase))

func _physics_process(delta):
	if player == null or not landed:
		return

	var dir = (player.global_position - global_position).normalized()

	if dir.x != 0:
		sprite.flip_h = dir.x < 0

	# optional: slight slowdown when many mobs exist
	var mob_pressure = get_tree().get_nodes_in_group("enemies").size()
	var pressure_factor = clamp(1.0 - mob_pressure * 0.05, 0.5, 1.0)

	velocity = dir * speed * pressure_factor
	move_and_slide()
	# (damage to the player is handled by the player's own hitbox)

	# leave a trail of goo; faster phases drip more
	goo_timer -= delta
	if goo_timer <= 0:
		goo_timer = 0.35 / phase
		Effects.goo_drop(get_parent(), global_position)

func take_damage(amount := 1):
	get_tree().call_group("game", "on_boss_hit")
	hp -= amount

	update_phase()

	# in its last phase every hit squeals a little higher: it's nearly dead
	var pitch = 1.0
	if phase == 3:
		pitch = 1.0 + 1.2 * (PHASE3_HP - max(hp, 0)) / float(PHASE3_HP)
	Sfx.play(self, "boss_hit", 0.05, 0.0, pitch)

	if hp <= 0:
		die()
		return

	sprite.play("phase" + str(phase) + "_hurt")
	hurt_time = 0.12
	flash()

func update_phase():
	var new_phase = phase
	if hp <= PHASE3_HP:
		new_phase = 3
		speed = 300
	elif hp <= PHASE2_HP:
		new_phase = 2
		speed = 200

	if new_phase != phase:
		phase = new_phase
		$Trail.amount = 12 * phase
		squash()
		get_tree().call_group("game", "shake", 8)
		if phase == 3:
			Sfx.play(self, "creepling_growl", 0.03)
		else:
			Sfx.play(self, "boss_angry", 0.03)

func set_player(p):
	player = p

func die():
	get_tree().call_group("game", "on_boss_died")
	get_tree().call_group("game", "shake", 22)
	Effects.boss_splat(get_parent(), global_position)
	Sfx.play(self, "boss_die", 0.04)
	queue_free()


# ---- 2.5D spawn: fall from the sky onto the spawn marker ----
# The node (and its ground shadow) is already where it will land; only the
# sprite starts high up. The shadow grows as the enemy gets closer.
func drop_in(drop_height := 300.0, fall_time := 0.35):
	var ground_shadow = $GroundShadow
	var sprite_y = sprite.position.y
	var shadow_scale = ground_shadow.scale

	$CollisionShape2D.set_deferred("disabled", true)
	$Trail.emitting = false
	sprite.position.y = sprite_y - drop_height
	ground_shadow.scale = shadow_scale * 0.2

	var tween = create_tween().set_parallel()
	tween.tween_property(sprite, "position:y", sprite_y, fall_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(ground_shadow, "scale", shadow_scale, fall_time)
	tween.chain().tween_callback(_on_landed)


func _on_landed():
	landed = true
	$CollisionShape2D.disabled = false
	$Trail.emitting = true
	squash()
	get_tree().call_group("game", "shake", 18)   # heavy landing
	Sfx.play(self, "boss_land", 0.05)
	Effects.burst(get_parent(), global_position, Color(0.6, 0.0, 0.19), 16, 160.0)


# quick squash-and-stretch, used on landing
func squash():
	var base = Vector2.ONE
	sprite.scale = base * Vector2(1.3, 0.7)
	create_tween().tween_property(sprite, "scale", base, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func flash():
	sprite.modulate = Color(1, 0.6, 0.6)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
