extends Node

@onready var hud = $HUD
@onready var player = $World/Player
@onready var world = $World      # everything in here is drawn sorted by height on screen
@onready var camera = $Camera2D

# the back wall covers the top of the screen; nothing may stand above this line
const WALL_BOTTOM := 80.0

var shake_strength := 0.0

@export var mob_scene: PackedScene
@export var spawn_marker_scene: PackedScene
@export var boss_scene: PackedScene

@export var max_mobs := 10
@export var max_waves := 5
@export var final_wave_mob_count := 10
@export var final_wave_boss_count := 2
@export var final_wave_spawn_interval := 0.8
@export var debug_skip_to_wave := 0
# Shadows get tougher: they start with shadow_base_hp and gain one more
# every shadow_hp_every_waves waves (2, 2, 3, 3, 4 with the defaults).
@export var shadow_base_hp := 2
@export var shadow_hp_every_waves := 2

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
var bosses_spawned := 0
var combo := 1
var combo_timer := 0.0
var highest_combo := 1
var enemies_killed := 0
var bosses_killed := 0
var survival_time := 0.0
# goes up every time a run starts or is left for the main menu, so code that
# was waiting (wave signs, timers) knows its run is over and stops
var run_id := 0
var leaving := false

const TOWER_ROOM := "res://ui/tower_room.tscn"

# Background music: an original lyre and frame drum loop, a little faster
# every wave. The music player itself lives in the UI autoload, so it
# keeps playing between scenes; its loudness is the Music volume in Settings.
const MUSIC_TRACKS := [
	preload("res://music/shinar.ogg"), preload("res://music/shinar_2.ogg"),
	preload("res://music/shinar_3.ogg"), preload("res://music/shinar_4.ogg"),
]
const MUSIC_FINAL := preload("res://music/shinar_final.ogg")


func _ready():
	screen_size = get_viewport().get_visible_rect().size

	$MobTimer.stop()
	$ScoreTimer.stop()

	# disable player BEFORE game starts
	player.set_process(false)
	player.set_physics_process(false)
	player.hide()

	if not player.hp_changed.is_connected(_on_player_hp_changed):
		player.hp_changed.connect(_on_player_hp_changed)
	
	if not player.died.is_connected(_on_player_died):
		player.died.connect(_on_player_died)

	add_to_group("game")

	load_high_score()

	UI.main_menu_pressed.connect(return_to_menu)
	hud.menu_requested.connect(return_to_menu)

	# the menus in the tower room start this scene: go straight into a run
	new_game()


# Leaves the run (from the pause screen or an end scroll) for the
# menu of the save you are playing on.
func return_to_menu():
	if leaving:
		return
	leaving = true
	run_id += 1
	game_running = false
	game_finished = true
	$MobTimer.stop()
	Settings.open_slot_menu_next = true
	UI.change_scene(TOWER_ROOM)


# Pausing only makes sense while a run is going on.
func can_pause() -> bool:
	return game_running and not game_finished and not player.is_dead


func _process(delta):
	update_shake(delta)

	if not game_running or game_finished:
		return

	if combo_timer > 0:
		combo_timer -= delta
	else:
		combo = 1

	survival_time += delta

	update_enemy_ui()

	check_level_complete()


func new_game():
	run_id += 1
	var run = run_id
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
	bosses_spawned = 0
	combo = 1
	combo_timer = 0.0
	highest_combo = 1
	enemies_killed = 0
	bosses_killed = 0
	survival_time = 0.0

	if debug_skip_to_wave > 0:
		level = debug_skip_to_wave

	# ensure player is fully disabled during intro
	player.set_process(false)
	player.set_physics_process(false)
	player.hide()
	player.start($StartPosition.position)

	hud.update_score(score)
	hud.update_hp(player.hp, player.max_hp)
	hud.hide_score_panel()
	hud.show_message("Get Ready")

	clear_arena(true)
	await get_tree().process_frame
	if run != run_id:
		return

	$StartTimer.start()


func _on_start_timer_timeout():
	start_level()


func start_level():
	var run = run_id
	level_transitioning = false
	await get_tree().process_frame
	if run != run_id:
		return
	game_running = true

	spawned_mobs = 0
	killed_mobs = 0
	bosses_spawned = 0

	mobs_per_level = 10 + (level - 1) * 10

	hud.update_wave_small(level, max_waves)
	update_enemy_ui()

	$MobTimer.stop()

	if level == max_waves:
		# the final wave spawns at its own steady pace instead of the
		# ever-faster normal wave timer
		$MobTimer.wait_time = final_wave_spawn_interval

	play_music_for_wave(level, level == max_waves)
	await hud.show_wave(level, level == max_waves, level == max_waves - 1)
	if run != run_id:
		return

	await get_tree().create_timer(0.5, false).timeout   # false: the wait stops while paused
	if run != run_id:
		return

	# NOW enable gameplay
	game_running = true
	player.show()
	player.set_process(true)
	player.set_physics_process(true)

	$MobTimer.start()


func _on_mob_timer_timeout():
	if not game_running or game_finished:
		return

	if level == max_waves:
		spawn_final_wave_tick()
	else:
		spawn_normal_wave_tick()


# Normal waves: one shadow per tick until the wave's total is reached,
# never more than max_mobs on screen (counting markers that are about to spawn).
func spawn_normal_wave_tick():
	if spawned_mobs >= mobs_per_level:
		return

	var on_screen = get_tree().get_nodes_in_group("enemies").size() \
		+ get_tree().get_nodes_in_group("spawn_markers").size()
	if on_screen >= max_mobs:
		return

	spawn_with_marker(mob_scene, random_spawn_position(min_distance))
	spawned_mobs += 1


# Final wave: first boss right away, second boss once half the shadows are out,
# shadows in between.
#
# The counters are increased right away (not after a wait), so a timer tick
# can never spawn the same boss twice. That race is what caused 5 bosses before.
func spawn_final_wave_tick():
	var shadows_for_next_boss = final_wave_mob_count * bosses_spawned / float(final_wave_boss_count)

	if bosses_spawned < final_wave_boss_count and spawned_mobs >= shadows_for_next_boss:
		spawn_with_marker(boss_scene, random_spawn_position(250))
		bosses_spawned += 1
		return

	if spawned_mobs < final_wave_mob_count:
		spawn_with_marker(mob_scene, random_spawn_position(min_distance))
		spawned_mobs += 1


# Shows the red target, which spawns `scene` when its animation ends.
func spawn_with_marker(scene: PackedScene, pos: Vector2):
	var marker = spawn_marker_scene.instantiate()
	marker.mob_scene = scene
	if scene == mob_scene:
		marker.mob_hp = shadow_hp_for_wave(level)
	marker.global_position = pos
	world.add_child(marker)


func shadow_hp_for_wave(wave: int) -> int:
	return shadow_base_hp + floori((wave - 1) / float(shadow_hp_every_waves))


func random_spawn_position(min_dist: float) -> Vector2:
	var margin := 64
	var pos: Vector2

	for i in 50:
		pos = Vector2(
			randf_range(margin, screen_size.x - margin),
			randf_range(WALL_BOTTOM + margin, screen_size.y - margin)
		)
		if pos.distance_to(player.position) > min_dist:
			break

	return pos


# Removes everything left over from the last run.
# Floor marks (boss splatters, goo) stay when a run ends and are only
# wiped when a new run starts.
func clear_arena(include_floor_marks := false):
	get_tree().call_group("enemies", "queue_free")
	get_tree().call_group("spawn_markers", "queue_free")
	get_tree().call_group("bullets", "queue_free")
	if include_floor_marks:
		get_tree().call_group("decals", "queue_free")


func check_level_complete():
	if level_transitioning or not game_running:
		return

	var alive = get_tree().get_nodes_in_group("enemies").size()
	var pending = get_tree().get_nodes_in_group("spawn_markers").size()

	# something is still alive or about to spawn
	if alive > 0 or pending > 0:
		return

	if level == max_waves:
		if bosses_spawned >= final_wave_boss_count and spawned_mobs >= final_wave_mob_count:
			level_transitioning = true
			win_game()
		return

	if spawned_mobs >= mobs_per_level:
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

	var run = run_id
	await wave_transition()
	if run != run_id:
		return
	start_level()


func wave_transition():
	$MobTimer.stop()
	await get_tree().create_timer(1.0, false).timeout   # false: the wait stops while paused


func win_game():
	if game_finished:
		return

	game_finished = true
	game_running = false

	# freeze the player so they can't walk around or get hit behind the panel
	player.set_process(false)
	player.set_physics_process(false)
	player.can_take_damage = false
	player.celebrate()
	stop_music()

	if score > high_score:
		high_score = score
	Settings.record_run(score, level, true, survival_time)

	$MobTimer.stop()
	$ScoreTimer.stop()

	clear_arena()

	await hud.show_win()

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
	Settings.record_run(score, level, false, survival_time)

	$MobTimer.stop()
	$ScoreTimer.stop()

	clear_arena()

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
	stop_music()
	$ScoreTimer.stop()
	$MobTimer.stop()

	if not player.death_animation_finished.is_connected(_on_player_death_animation_finished):
		player.death_animation_finished.connect(_on_player_death_animation_finished)


func _on_player_death_animation_finished():
	if player.death_animation_finished.is_connected(_on_player_death_animation_finished):
		player.death_animation_finished.disconnect(_on_player_death_animation_finished)

	game_over()


func _on_player_hp_changed(hp):
	hud.update_hp(hp, player.max_hp)


# Shows "killed / total" for the current wave.
func update_enemy_ui():
	hud.update_enemy_count(killed_mobs, wave_total())


func wave_total() -> int:
	if level == max_waves:
		return final_wave_mob_count + final_wave_boss_count
	return mobs_per_level


func on_enemy_killed():
	enemies_killed += 1
	killed_mobs += 1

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
	killed_mobs += 1
	score += 500
	hud.update_score(score)


# Switches to the music for this wave, crossfading from the old track.
# Each wave has its own slightly faster version; the final wave has an
# intense version with war drums.
func play_music_for_wave(wave: int, is_final := false):
	var track = MUSIC_FINAL if is_final else MUSIC_TRACKS[clamp(wave - 1, 0, MUSIC_TRACKS.size() - 1)]
	UI.play_music(track)


func stop_music(fade_time := 1.5):
	UI.stop_music(fade_time)


# The high score of the save you are playing on (see ui/settings.gd).
# It is saved together with the other stats when a run ends.
func load_high_score():
	high_score = Settings.load_slot(Settings.current_slot).high_score


# Screen shake: call shake(8) for a small bump, shake(20) for a big hit.
func shake(amount: float):
	shake_strength = max(shake_strength, amount)


func update_shake(delta):
	if shake_strength > 0.1:
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_strength
		shake_strength = lerp(shake_strength, 0.0, 10 * delta)
	else:
		camera.offset = Vector2.ZERO
