extends Node
# Settings that are kept between games (saved in user://settings.cfg),
# and the three save files (user://save_1.cfg, save_2.cfg, save_3.cfg).
# This script is an autoload called "Settings" (Project > Project Settings >
# Globals), so any script can use Settings.set_volume("Music", 0.5).
#
# Volumes are 0.0 (silent) to 1.0 (full) and set the loudness of the audio
# buses Master, Music and SFX (see the Audio tab at the bottom of the editor).

const SETTINGS_PATH := "user://settings.cfg"
const BUSES := ["Master", "Music", "SFX"]

var volumes := {"Master": 0.8, "Music": 0.8, "SFX": 0.8}


func _ready():
	load_settings()
	for bus in BUSES:
		apply_volume(bus)
	# menus are played with the keyboard only, so the mouse pointer is hidden
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	migrate_old_save()


func get_volume(bus: String) -> float:
	return volumes.get(bus, 1.0)


func set_volume(bus: String, value: float):
	volumes[bus] = clamp(value, 0.0, 1.0)
	apply_volume(bus)


func apply_volume(bus: String):
	var index = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var value: float = volumes[bus]
	AudioServer.set_bus_volume_db(index, linear_to_db(value))
	AudioServer.set_bus_mute(index, value <= 0.001)


func load_settings():
	var config = ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for bus in BUSES:
		volumes[bus] = config.get_value("volume", bus, volumes[bus])


func save_settings():
	var config = ConfigFile.new()
	for bus in BUSES:
		config.set_value("volume", bus, volumes[bus])
	config.save(SETTINGS_PATH)


# ---------------- save files ----------------
# Each save keeps its own high score and a few stats. The run in progress
# isn't saved: a run is short, so a save is your record, like an arcade.

const SLOT_COUNT := 3
const OLD_SAVE_PATH := "user://save.cfg"

var current_slot := 0               # 0 = none picked yet
var open_slot_menu_next := false    # coming back from a run: skip the save list


func slot_path(slot: int) -> String:
	return "user://save_%d.cfg" % slot


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


# Everything a save holds, with defaults for a new one.
func load_slot(slot: int) -> Dictionary:
	var data := {"high_score": 0, "best_wave": 0, "wins": 0, "runs": 0,
		"play_time": 0.0, "last_played": ""}
	var config = ConfigFile.new()
	if config.load(slot_path(slot)) == OK:
		for key in data:
			data[key] = config.get_value("save", key, data[key])
	return data


func save_slot(slot: int, data: Dictionary):
	var config = ConfigFile.new()
	for key in data:
		config.set_value("save", key, data[key])
	config.save(slot_path(slot))


func erase_slot(slot: int):
	if slot_exists(slot):
		DirAccess.remove_absolute(slot_path(slot))


# Adds one finished run to the current save.
func record_run(score: int, wave: int, won: bool, time: float):
	if current_slot == 0:
		return
	var data = load_slot(current_slot)
	data.high_score = max(data.high_score, score)
	data.best_wave = max(data.best_wave, wave)
	data.wins += 1 if won else 0
	data.runs += 1
	data.play_time += time
	data.last_played = Time.get_date_string_from_system()
	save_slot(current_slot, data)


# The high score from before save files existed moves into save 1.
func migrate_old_save():
	if not FileAccess.file_exists(OLD_SAVE_PATH) or slot_exists(1):
		return
	var old = ConfigFile.new()
	if old.load(OLD_SAVE_PATH) != OK:
		return
	var data = load_slot(1)
	data.high_score = old.get_value("scores", "high_score", 0)
	data.last_played = Time.get_date_string_from_system()
	save_slot(1, data)
