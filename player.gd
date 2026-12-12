extends Area2D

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
	$AnimatedSprite2D.animation = "walk"  # or "idle" if you have one
	$AnimatedSprite2D.stop()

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
		$AnimatedSprite2D.play()
	else:
		$AnimatedSprite2D.stop()
	
	position += velocity * delta
	position = position.clamp(Vector2.ZERO, screen_size)
	
	if velocity.x != 0:
		$AnimatedSprite2D.animation = "walk"
		$AnimatedSprite2D.flip_v = false
		$AnimatedSprite2D.flip_h = velocity.x < 0
	elif velocity.y != 0:
		$AnimatedSprite2D.animation = "up"
		#$AnimatedSprite2D.flip_v = velocity.y > 0
	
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
	$AnimatedSprite2D.animation = "walk"
	$AnimatedSprite2D.play()

func take_damage(amount: int = 1):
	if not can_take_damage:
		return

	can_take_damage = false

	hp = max(hp - amount, 0)
	hp_changed.emit(hp)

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

	# Play death animation
	$AnimatedSprite2D.animation = "death"
	$AnimatedSprite2D.play()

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
	bullet.global_position = global_position
	bullet.direction = direction

	get_tree().current_scene.add_child(bullet)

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
