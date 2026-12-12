extends CharacterBody2D

@export var hp := 50
@export var speed := 90

@onready var sprite = $AnimatedSprite2D

var player

func _ready():
	add_to_group("enemies")
	add_to_group("boss")

	sprite.play("phase1")

func _physics_process(delta):
	if player == null:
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

func take_damage(amount := 1):
	get_tree().call_group("game", "on_boss_hit")
	hp -= amount

	update_phase()

	if hp <= 0:
		die()

func update_phase():
	if hp <= 35 and hp > 25:
		sprite.play("phase2")
		speed = 200

	elif hp <= 25:
		sprite.play("phase3")
		speed = 300

func set_player(p):
	player = p

func die():
	get_tree().call_group("game", "on_boss_died")
	queue_free()
