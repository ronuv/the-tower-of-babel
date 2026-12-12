extends Area2D

const Effects = preload("res://effects/effects.gd")

signal hit
signal died
signal hp_changed(current_hp)
signal death_animation_finished

@export var speed = 400 # How fast the player will move (pixels/sec).
@export var bullet_scene: PackedScene
var screen_size # Size of the game window.

var max_hp = 3
var hp = max_hp
var can_take_damage = true
var is_dead = false
var can_shoot = true

# Called when the node enters the scene tree for the first time.
func _ready():
	screen_size = get_viewport_rect().size
	add_to_group("player")
	
	# Set default idle/start animation
	$AnimatedSprite2D.play("idle")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	if get_tree().paused:
		return

	var velocity = Vector2.ZERO # The player's movement vector.
	if Input.is_action_pressed("move_right"):
		velocity.x += 1
	if Input.is_action_pressed("move_left"):
		velocity.x -= 1
	if Input.is_action_pressed("move_down"):
		velocity.y += 1
	if Input.is_action_pressed("move_up"):
		velocity.y -= 1

	if velocity.length() > 0:
		velocity = velocity.normalized() * speed
		$Dust.emitting = true
	else:
		$AnimatedSprite2D.play("idle")
		$Dust.emitting = false
	
	position += velocity * delta
	# position is Shem's feet: keep them below the back wall and inside the screen
	position = position.clamp(Vector2(20, 84), Vector2(screen_size.x - 20, screen_size.y - 6))
	
	if velocity.x != 0:
		$AnimatedSprite2D.play("walk")
		# the drawing has the bandana tails on the right, so flip when
		# walking right to make them trail behind him
		$AnimatedSprite2D.flip_h = velocity.x > 0
	elif velocity.y != 0:
		$AnimatedSprite2D.play("up")
	
	var shoot_dir = get_shoot_direction()
	
	if shoot_dir != Vector2.ZERO:
		shoot(shoot_dir)

# signal: an enemy just touched us
func _on_body_entered(body):
	if body.is_in_group("enemies"):
		hit.emit()

# Keeps hurting the player while an enemy stays on top of them.
# body_entered alone only fires on the first touch, so once the
# 0.5s invincibility ended an enemy standing on you did nothing.
func _physics_process(_delta):
	if is_dead or not can_take_damage:
		return

	for body in get_overlapping_bodies():
		if body.is_in_group("enemies"):
			hit.emit()
			return

func start(pos):
	position = pos
	show()
	$CollisionShape2D.disabled = false
	hp = max_hp
	can_take_damage = true
	is_dead = false

	# Reset animation properly
	$AnimatedSprite2D.modulate = Color.WHITE
	$AnimatedSprite2D.scale = Vector2(0.75, 0.75)
	$GroundShadow.scale = Vector2.ONE
	$AnimatedSprite2D.play("idle")

func take_damage(amount: int = 1):
	if not can_take_damage:
		return

	can_take_damage = false

	hp = max(hp - amount, 0)
	hp_changed.emit(hp)

	# feedback: red flash + screen shake
	get_tree().call_group("game", "shake", 10)
	var sprite = $AnimatedSprite2D
	sprite.modulate = Color(1, 0.3, 0.3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.3)
	Effects.blood_drops(get_parent(), global_position)

	if hp == 0:
		die()
	else:
		$DamageCooldownTimer.start()

func die():
	is_dead = true
	died.emit()  # still notify Main something happened

	# Stop movement input and contact damage
	set_process(false)
	set_physics_process(false)

	$Dust.emitting = false

	# Death animation: hit, stagger, drop to the knees, fall flat.
	# _on_death_frame_changed adds the dust when he hits the ground.
	$AnimatedSprite2D.flip_h = false
	if not $AnimatedSprite2D.frame_changed.is_connected(_on_death_frame_changed):
		$AnimatedSprite2D.frame_changed.connect(_on_death_frame_changed)
	$AnimatedSprite2D.play("death")
	get_tree().call_group("game", "shake", 20)
	Effects.burst(get_parent(), global_position + Vector2(0, -28), Color(0.85, 0.85, 0.85), 24, 180.0, 200.0)
	Effects.burst(get_parent(), global_position + Vector2(0, -28), Color(0.6, 0.35, 0.24), 12, 120.0, 200.0)


func _on_death_frame_changed():
	var sprite = $AnimatedSprite2D
	if sprite.animation != "death":
		return
	if sprite.frame == 2:      # knees hit the ground
		get_tree().call_group("game", "shake", 6)
	elif sprite.frame == 3:    # falls flat
		get_tree().call_group("game", "shake", 12)
		Effects.burst(get_parent(), global_position, Color(0.85, 0.82, 0.78), 16, 120.0)
		$GroundShadow.scale = Vector2(1.7, 1.2)
		# slowly fade while lying there
		var tween = create_tween()
		tween.tween_interval(0.6)
		tween.tween_property(sprite, "modulate", Color(1, 1, 1, 0.5), 1.0)


# Victory: a few happy hops, turning around in the air, with gold sparkles.
func celebrate():
	var sprite = $AnimatedSprite2D
	var shadow = $GroundShadow
	var ground_y = sprite.position.y
	sprite.play("idle")
	$Dust.emitting = false

	var tween = create_tween()
	for i in 3:
		tween.tween_callback(func():
			sprite.flip_h = not sprite.flip_h
			Effects.burst(get_parent(), global_position + Vector2(0, -40), Color(1.0, 0.82, 0.25), 14, 160.0, 120.0))
		# jump up (shadow shrinks), come down (shadow grows), squash on landing
		tween.tween_property(sprite, "position:y", ground_y - 34, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(shadow, "scale", Vector2(0.6, 0.6), 0.22)
		tween.tween_property(sprite, "position:y", ground_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(shadow, "scale", Vector2.ONE, 0.18)
		tween.tween_property(sprite, "scale", Vector2(0.9, 0.6), 0.05)
		tween.tween_property(sprite, "scale", Vector2(0.75, 0.75), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# signal
func _on_hit():
	take_damage(1)

func _on_damage_cooldown_timer_timeout():
	can_take_damage = true

func _on_animated_sprite_2d_animation_finished():
	if is_dead:
		death_animation_finished.emit()

func shoot(direction):
	if not can_shoot:
		return

	can_shoot = false
	$ShootCooldownTimer.start()

	var bullet = bullet_scene.instantiate()
	bullet.global_position = global_position   # on the ground under Shem
	bullet.height = 28                         # thrown from hand height
	bullet.direction = direction

	get_parent().add_child(bullet)

func get_shoot_direction():
	var dir = Vector2.ZERO

	if Input.is_action_pressed("shoot_right"):
		dir.x += 1
	if Input.is_action_pressed("shoot_left"):
		dir.x -= 1
	if Input.is_action_pressed("shoot_down"):
		dir.y += 1
	if Input.is_action_pressed("shoot_up"):
		dir.y -= 1

	return dir.normalized()

func _on_shoot_cooldown_timer_timeout():
	can_shoot = true
