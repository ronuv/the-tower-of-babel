extends CharacterBody2D

@export var speed := 120
@export var hp := 2

var player = null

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
	else:
		print("Shadow ready. Player =", player)

func _physics_process(delta):
	if player == null:
		print("NO PLAYER FOUND")
		return

	# SIMPLE DIRECT MOVEMENT (no navigation)
	var direction = (player.global_position - global_position)

	if direction.length() < 1:
		return

	velocity = direction.normalized() * speed
	move_and_slide()

func take_damage(amount := 1):
	hp -= amount
	
	if hp <= 0:
		die()

func die():
	get_tree().call_group("game", "on_enemy_killed")
	queue_free()
