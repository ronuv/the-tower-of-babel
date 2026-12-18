extends CharacterBody2D

const Effects = preload("res://effects/effects.gd")
const Sfx = preload("res://sfx/sfx.gd")
const HIT_FLASH = preload("res://effects/hit_flash.gdshader")
const GROWLS = ["shadow_growl1", "shadow_growl2", "shadow_growl3"]

@export var speed := 120
@export var hp := 2

var player = null
var landed := false
var growl_timer := randf_range(2.0, 8.0)
var knockback := Vector2.ZERO   # push from being hit, fades out quickly

func _ready():
	# Animation
	var mob_types = Array($AnimatedSprite2D.sprite_frames.get_animation_names())
	$AnimatedSprite2D.animation = mob_types[randi() % mob_types.size()]
	$AnimatedSprite2D.play()

	# its own copy of the flash shader, so only this shadow lights up when hit
	var flash_mat = ShaderMaterial.new()
	flash_mat.shader = HIT_FLASH
	flash_mat.set_shader_parameter("flash_color", Color(0.95, 0.9, 1.0))
	$AnimatedSprite2D.material = flash_mat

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

	# now and then a shadow growls (only one at a time across all shadows)
	growl_timer -= delta
	if growl_timer <= 0:
		growl_timer = randf_range(6.0, 14.0)
		Sfx.play_random(self, GROWLS, "shadow_growl", 2500)

	# SIMPLE DIRECT MOVEMENT (no navigation)
	var direction = (player.global_position - global_position)

	if direction.length() < 1:
		return

	velocity = direction.normalized() * speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 1500 * delta)
	move_and_slide()

	# lean into the direction it's moving
	$AnimatedSprite2D.flip_h = velocity.x < 0

func take_damage(amount := 1):
	hp -= amount
	flash()

	if hp <= 0:
		die()
	else:
		Sfx.play(self, "shadow_hit")

func die():
	get_tree().call_group("game", "on_enemy_killed")
	Effects.shadow_puff(get_parent(), global_position)
	Sfx.play(self, "shadow_die", 0.15)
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
	Sfx.play(self, "shadow_land", 0.15)
	if randf() < 0.3:
		Sfx.play_random(self, GROWLS, "shadow_growl", 2500)


# quick squash-and-stretch, used on landing
func squash():
	var sprite = $AnimatedSprite2D
	var base = sprite.scale
	sprite.scale = base * Vector2(1.3, 0.7)
	create_tween().tween_property(sprite, "scale", base, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Hit: the shadow flashes pale, gets knocked back a little, squashes,
# and some pale sparks fly off it.
func flash():
	var sprite = $AnimatedSprite2D
	sprite.material.set_shader_parameter("amount", 1.0)
	create_tween().tween_method(func(a): sprite.material.set_shader_parameter("amount", a), 1.0, 0.0, 0.18)

	if player:
		knockback = (global_position - player.global_position).normalized() * 380.0
	squash()
	Effects.burst(get_parent(), global_position + Vector2(0, -28), Color(0.85, 0.8, 0.95), 8, 110.0)
