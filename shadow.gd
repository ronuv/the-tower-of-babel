extends CharacterBody2D

const Effects = preload("res://effects/effects.gd")

@export var speed := 120
@export var hp := 2

var player = null
var landed := false

func _ready():
	# Animation
	var mob_types = Array($AnimatedSprite2D.sprite_frames.get_animation_names())
	$AnimatedSprite2D.animation = mob_types[randi() % mob_types.size()]
	$AnimatedSprite2D.play()

	# Groups
	add_to_group("enemies")
	add_to_group("mobs")

	# Safety check
	if player == null:
		push_error("Shadow has NO player reference!")

	drop_in()

func _physics_process(delta):
	if player == null or not landed:
		return

	# SIMPLE DIRECT MOVEMENT (no navigation)
	var direction = (player.global_position - global_position)

	if direction.length() < 1:
		return

	velocity = direction.normalized() * speed
	move_and_slide()

	# lean into the direction it's moving
	$AnimatedSprite2D.flip_h = velocity.x < 0

func take_damage(amount := 1):
	hp -= amount
	flash()

	if hp <= 0:
		die()

func die():
	get_tree().call_group("game", "on_enemy_killed")
	Effects.shadow_puff(get_parent(), global_position)
	queue_free()


# ---- 2.5D spawn: fall from the sky onto the spawn marker ----
# The node (and its ground shadow) is already where it will land; only the
# sprite starts high up. The shadow grows as the enemy gets closer.
func drop_in(drop_height := 300.0, fall_time := 0.35):
	var sprite = $AnimatedSprite2D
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


# quick squash-and-stretch, used on landing
func squash():
	var sprite = $AnimatedSprite2D
	var base = sprite.scale
	sprite.scale = base * Vector2(1.3, 0.7)
	create_tween().tween_property(sprite, "scale", base, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func flash():
	var sprite = $AnimatedSprite2D
	sprite.modulate = Color(1, 0.35, 0.35)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
