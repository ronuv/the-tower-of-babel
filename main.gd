extends Node

@onready var hud = $HUD

@export var mob_scene: PackedScene
@export var spawn_marker_scene: PackedScene
@export var boss_scene: PackedScene

@export var max_mobs := 10
@export var max_waves := 5
@export var final_wave_mob_count := 5
@export var debug_skip_to_wave := 0

var score := 0
var high_score := 0
var screen_size
var min_distance := 100
var spawned_mobs := 0
var killed_mobs := 0
var level := 1
var mobs_per_level := 10
var level_transitioning := false
var game_running := false
var game_finished := false
var boss_spawned := false
var combo := 1
var combo_timer := 0.0
var highest_combo := 1
var enemies_killed := 0
var bosses_killed := 0
var survival_time := 0.0


func _ready():
	screen_size = get_viewport().get_visible_rect().size

	$MobTimer.stop()
	$ScoreTimer.stop()

	# disable player BEFORE game starts
	$Player.set_process(false)
	$Player.set_physics_process(false)
	$Player.hide()

	if not $Player.hp_changed.is_connected(_on_player_hp_changed):
		$Player.hp_changed.connect(_on_player_hp_changed)
	
	if not $Player.died.is_connected(_on_player_died):
		$Player.died.connect(_on_player_died)

	add_to_group("game")


func _process(delta):
	if not game_running or game_finished:
		return

	if combo_timer > 0:
		combo_timer -= delta
	else:
		combo = 1

	survival_time += delta

	var alive = get_tree().get_nodes_in_group("enemies").size()
	hud.update_enemy_count(alive, mobs_per_level)

	check_level_complete()


func new_game():
	game_finished = false
	game_running = false

	$MobTimer.stop()
	$ScoreTimer.stop()

	# RESETS
	$MobTimer.wait_time = 1.0
	score = 0
	level = 1
	mobs_per_level = 10
	spawned_mobs = 0
	killed_mobs = 0
	boss_spawned = false
	combo = 1
	combo_timer = 0.0
	highest_combo = 1
	enemies_killed = 0
	bosses_killed = 0
	survival_time = 0.0

	# ensure player is fully disabled during intro
	$Player.set_process(false)
	$Player.set_physics_process(false)
	$Player.hide()
	$Player.start($StartPosition.position)

	hud.update_score(score)
	hud.update_hp($Player.hp, $Player.max_hp)
	hud.hide_score_panel()
	hud.show_message("Get Ready")

	get_tree().call_group("enemies", "queue_free")
	await get_tree().process_frame

	$StartTimer.start()


func _on_start_timer_timeout():
	start_level()


func start_level():
	level_transitioning = false
	await get_tree().process_frame
	game_running = true

	spawned_mobs = 0
	killed_mobs = 0
	boss_spawned = false

	if debug_skip_to_wave > 0:
		level = debug_skip_to_wave

	mobs_per_level = 10 + (level - 1) * 10

	hud.update_wave_small(level)
	update_enemy_ui()

	$MobTimer.stop()

	await hud.show_wave(level)

	await get_tree().create_timer(0.5).timeout

	# NOW enable gameplay
	game_running = true
	$Player.show()
	$Player.set_process(true)
	$Player.set_physics_process(true)

	$MobTimer.start()


func _on_mob_timer_timeout():
	if not game_running or game_finished:
		return

	var margin := 64
	var pos: Vector2

	if level == max_waves:

		if not boss_spawned:
			var boss_marker = spawn_marker_scene.instantiate()
			boss_marker.global_position = $StartPosition.global_position
			add_child(boss_marker)

			await get_tree().create_timer(1.0).timeout

			# safety check
			if game_finished or not game_running:
				return

			var boss = boss_scene.instantiate()

			# IMPORTANT
			boss.global_position = $StartPosition.global_position

			# assign player BEFORE adding to tree
			boss.player = $Player

			add_child(boss)

			boss_spawned = true

		if spawned_mobs < final_wave_mob_count:

			var marker = spawn_marker_scene.instantiate()

			while true:
				pos = Vector2(
					randf_range(margin, screen_size.x - margin),
					randf_range(margin, screen_size.y - margin)
				)

				if pos.distance_to($Player.position) > min_distance:
					break

			marker.global_position = pos
			add_child(marker)

			await get_tree().create_timer(0.5).timeout

			var mob = mob_scene.instantiate()
			mob.player = $Player
			mob.global_position = pos
			add_child(mob)

			spawned_mobs += 1

		return

	var alive = get_tree().get_nodes_in_group("enemies").size()

	if spawned_mobs >= mobs_per_level:
		return

	if alive >= max_mobs:
		return

	var marker = spawn_marker_scene.instantiate()

	while true:
		pos = Vector2(
			randf_range(margin, screen_size.x - margin),
			randf_range(margin, screen_size.y - margin)
		)

		if pos.distance_to($Player.position) > min_distance:
			break

	marker.global_position = pos
	add_child(marker)

	spawned_mobs += 1


func check_level_complete():
	if level_transitioning or not game_running:
		return

	if level == max_waves:

	# don't check victory until boss actually spawned
		if not boss_spawned:
			return

		var boss_alive = not get_tree().get_nodes_in_group("boss").is_empty()
		var enemies_alive = get_tree().get_nodes_in_group("enemies").size()

		# ONLY win after boss existed and everything died
		if not boss_alive and enemies_alive == 0:
			level_transitioning = true
			win_game()

		return

	var alive = get_tree().get_nodes_in_group("enemies").size()

	if spawned_mobs >= mobs_per_level and alive == 0:
		level_transitioning = true
		next_level()


func next_level():
	if level >= max_waves:
		win_game()
		return

	score += level * 100
	level += 1
	mobs_per_level += 10
	$MobTimer.wait_time *= 0.7

	await wave_transition()
	start_level()


func wave_transition():
	$MobTimer.stop()
	await get_tree().create_timer(1.0).timeout


func win_game():
	if game_finished:
		return

	game_finished = true
	game_running = false

	# UPDATE HIGH SCORE
	if score > high_score:
		high_score = score

	$MobTimer.stop()
	$ScoreTimer.stop()

	get_tree().call_group("enemies", "queue_free")

	await hud.show_message("You Win!")

	hud.show_victory(
		score,
		high_score,
		survival_time,
		enemies_killed,
		bosses_killed,
		highest_combo
	)


func game_over():
	if game_finished:
		return

	game_finished = true
	game_running = false

	if score > high_score:
		high_score = score
	
	$MobTimer.stop()
	$ScoreTimer.stop()

	get_tree().call_group("enemies", "queue_free")

	await hud.show_game_over()
	hud.show_score_panel(
		score,
		high_score,
		survival_time,
		enemies_killed,
		bosses_killed,
		highest_combo
	)


func _on_player_died():
	$ScoreTimer.stop()
	$MobTimer.stop()

	if not $Player.death_animation_finished.is_connected(_on_player_death_animation_finished):
		$Player.death_animation_finished.connect(_on_player_death_animation_finished)


func _on_player_death_animation_finished():
	if $Player.death_animation_finished.is_connected(_on_player_death_animation_finished):
		$Player.death_animation_finished.disconnect(_on_player_death_animation_finished)

	game_over()


func _on_player_hp_changed(hp):
	hud.update_hp(hp, $Player.max_hp)


func update_enemy_ui():
	var alive = get_tree().get_nodes_in_group("enemies").size()
	hud.update_enemy_count(alive, max_mobs)


func on_enemy_killed():
	enemies_killed += 1

	combo += 1
	combo_timer = 2.0

	if combo > highest_combo:
		highest_combo = combo

	score += 10 * combo

	hud.update_score(score)


func on_boss_hit():
	score += 25
	hud.update_score(score)


func on_boss_died():
	bosses_killed += 1
	score += 500
	hud.update_score(score)
