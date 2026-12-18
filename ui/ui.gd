extends CanvasLayer
# Screens that work everywhere: pause, settings, the "are you sure?" box,
# fading between scenes, and the music. This is an autoload called "UI"
# (Project > Project Settings > Globals), so any script can call for example
# UI.open_settings() or UI.play_music(track).
#
# All menus are played with the keyboard only: arrow keys to choose,
# Space or Enter to press, Esc to go back. Mouse clicks are ignored.
const Sfx = preload("res://sfx/sfx.gd")

signal main_menu_pressed   # "Main Menu" on the pause screen
signal confirm_answered(yes: bool)

# the volume sliders on the settings screen: audio bus -> name shown
const VOLUME_ROWS := [["Master", "Volume"], ["Music", "Music"], ["SFX", "Sound effects"]]
const MUSIC_VOLUME_DB := -12.0

var volume_labels := {}
var settings_closed: Callable     # what to do when Settings closes
var focus_before := []            # focus to give back when a box closes
var music: AudioStreamPlayer


func _ready():
	# the window's close button asks first, like the Quit buttons
	get_tree().set_auto_accept_quit(false)

	%ResumeButton.pressed.connect(resume)
	%PauseSettingsButton.pressed.connect(func(): open_settings())
	%MainMenuButton.pressed.connect(func():
		resume()
		main_menu_pressed.emit())
	%PauseQuitButton.pressed.connect(confirm_quit)
	%BackButton.pressed.connect(close_settings)
	%YesButton.pressed.connect(func(): answer(true))
	%NoButton.pressed.connect(func(): answer(false))

	build_volume_rows()
	make_keyboard_only($Root)
	trap_focus()
	hide_all()


# Arrow keys stay inside the box that is open, and never wander onto
# buttons of the screen behind it.
func trap_focus():
	var sliders = %Volumes.get_children().filter(func(c): return c is Slider)
	var order = sliders + [%BackButton]
	for i in order.size():
		var here: Control = order[i]
		here.focus_neighbor_top = here.get_path_to(order[i - 1])
		here.focus_neighbor_bottom = here.get_path_to(order[(i + 1) % order.size()])
	%BackButton.focus_neighbor_left = ^"."
	%BackButton.focus_neighbor_right = ^"."
	for button in [%YesButton, %NoButton]:
		button.focus_neighbor_top = ^"."
		button.focus_neighbor_bottom = ^"."
	%NoButton.focus_neighbor_left = %NoButton.get_path_to(%YesButton)
	%NoButton.focus_neighbor_right = %NoButton.get_path_to(%YesButton)
	%YesButton.focus_neighbor_left = %YesButton.get_path_to(%NoButton)
	%YesButton.focus_neighbor_right = %YesButton.get_path_to(%NoButton)
	for button in %PauseMenu.find_children("*", "Button", true, false):
		button.focus_neighbor_left = ^"."
		button.focus_neighbor_right = ^"."


func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		confirm_quit()


# Esc or P pauses while playing. Inside these screens Esc goes one step back.
func _unhandled_input(event):
	if %Confirm.visible:
		if event.is_action_pressed("ui_cancel"):
			answer(false)
			get_viewport().set_input_as_handled()
		return
	if not (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		return
	if %SettingsMenu.visible:
		close_settings()
	elif %PauseMenu.visible:
		resume()
	elif event.is_action_pressed("pause") and can_pause():
		pause()
	else:
		return
	get_viewport().set_input_as_handled()


# true while one of these screens is showing, so the scene underneath
# knows to leave the keys alone
func is_open() -> bool:
	return %PauseMenu.visible or %SettingsMenu.visible or %Confirm.visible


func can_pause() -> bool:
	var game = get_tree().get_first_node_in_group("game")
	return game != null and game.can_pause()


func hide_all():
	%Dim.hide()
	%PauseMenu.hide()
	%SettingsMenu.hide()
	%Confirm.hide()


# ---------------- pause ----------------

func pause():
	get_tree().paused = true
	hide_all()
	%Dim.show()
	%PauseMenu.show()
	pop_in(%PauseMenu)
	%ResumeButton.grab_focus()


func resume():
	hide_all()
	get_tree().paused = false


# ---------------- settings ----------------

# Opens Settings over whatever is showing. on_close runs when it closes.
func open_settings(on_close := Callable()):
	remember_focus()
	settings_closed = on_close
	%PauseMenu.hide()
	%Dim.show()
	%SettingsMenu.show()
	pop_in(%SettingsMenu)
	%Volumes.get_child(1).grab_focus()   # the first slider


func close_settings():
	Settings.save_settings()
	%SettingsMenu.hide()
	if get_tree().paused:
		%PauseMenu.show()
		pop_in(%PauseMenu)
		%PauseSettingsButton.grab_focus()
		focus_before.pop_back()
	else:
		%Dim.hide()
		give_back_focus()
	if settings_closed.is_valid():
		settings_closed.call()


# One row per volume: name, slider, percentage.
func build_volume_rows():
	for row in VOLUME_ROWS:
		var bus: String = row[0]

		var name_label = Label.new()
		name_label.text = row[1]
		name_label.theme_type_variation = &"ParchmentLabel"
		%Volumes.add_child(name_label)

		var slider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(200, 24)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value = Settings.get_volume(bus)
		%Volumes.add_child(slider)

		var value_label = Label.new()
		value_label.theme_type_variation = &"ParchmentLabel"
		value_label.custom_minimum_size = Vector2(56, 0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		%Volumes.add_child(value_label)
		volume_labels[bus] = value_label
		show_volume(bus, slider.value)

		# the row you're on turns red
		slider.focus_entered.connect(func(): name_label.theme_type_variation = &"SelectedLabel")
		slider.focus_exited.connect(func(): name_label.theme_type_variation = &"ParchmentLabel")
		slider.value_changed.connect(func(value: float):
			Settings.set_volume(bus, value)
			show_volume(bus, value)
			# a little tick so you hear how loud it is
			if bus != "Music":
				Sfx.play(self, "ui_hover", 0.05))


func show_volume(bus: String, value: float):
	volume_labels[bus].text = str(roundi(value * 100)) + "%"


# ---------------- "are you sure?" ----------------

# Shows a yes/no box and waits for the answer:
#     if await UI.ask("Erase save 2?", "This can't be undone.", "Erase", "Keep"):
# "No" is picked to start with, so a stray Enter never does the risky thing.
func ask(heading: String, text: String, yes_text := "Yes", no_text := "No") -> bool:
	remember_focus()
	%ConfirmHeading.text = heading
	%ConfirmText.text = text
	%ConfirmText.visible = text != ""
	%YesButton.text = yes_text
	%NoButton.text = no_text
	%Dim.show()
	%Confirm.show()
	pop_in(%Confirm)
	%NoButton.grab_focus()
	return await confirm_answered


func answer(yes: bool):
	%Confirm.hide()
	if not %PauseMenu.visible and not %SettingsMenu.visible:
		%Dim.hide()
	give_back_focus()
	confirm_answered.emit(yes)


# Every Quit (and the window's close button) asks first.
func confirm_quit():
	if %Confirm.visible:
		return
	var text = "Your high scores are saved, but the run you are on will be lost." \
		if can_pause() or get_tree().paused else "Your saves are kept."
	if await ask("Leave the tower?", text, "Quit", "Stay"):
		Settings.save_settings()
		get_tree().quit()


# ---------------- moving between screens ----------------

# Fades to black, swaps the scene, and fades back in.
func change_scene(path: String, fade_time := 0.4):
	var fade = %Fade
	var tween = create_tween()
	tween.tween_property(fade, "color:a", 1.0, fade_time)
	await tween.finished
	get_tree().paused = false
	hide_all()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	tween = create_tween()
	tween.tween_property(fade, "color:a", 0.0, fade_time)


# ---------------- music ----------------

# Crossfades to another track. The same track keeps playing.
func play_music(track: AudioStream, fade_time := 1.5):
	if music and music.stream == track and music.playing:
		return
	stop_music(1.0)
	music = AudioStreamPlayer.new()
	music.stream = track
	music.stream.loop = true
	music.bus = "Music"          # follows the "Music" volume in Settings
	music.volume_db = -40.0
	add_child(music)
	music.play()
	create_tween().tween_property(music, "volume_db", MUSIC_VOLUME_DB, fade_time)


func stop_music(fade_time := 1.5):
	if music == null:
		return
	var old = music
	music = null
	var tween = old.create_tween()
	tween.tween_property(old, "volume_db", -40.0, fade_time)
	tween.tween_callback(old.queue_free)


# ---------------- keyboard only ----------------

# Makes every button and slider under `root` ignore the mouse, tick when
# you move onto it and pluck when pressed. Lists wrap around, so pressing
# up on the first button jumps to the last.
static func make_keyboard_only(root: Node):
	for control in root.find_children("*", "Control", true, false):
		if control is BaseButton or control is Slider:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
			control.focus_mode = Control.FOCUS_ALL
			if not control.has_meta("keyboard_ready"):
				control.set_meta("keyboard_ready", true)
				control.focus_entered.connect(func(): Sfx.play(control, "ui_hover", 0.05))
				if control is BaseButton:
					control.pressed.connect(func(): Sfx.play(control, "ui_click", 0.02))
		if control is VBoxContainer:
			wrap_list(control)


static func wrap_list(list: VBoxContainer):
	var items = list.get_children().filter(func(c): return c is BaseButton and c.visible)
	if items.size() < 2:
		return
	items[0].focus_neighbor_top = items[0].get_path_to(items[-1])
	items[-1].focus_neighbor_bottom = items[-1].get_path_to(items[0])


func remember_focus():
	focus_before.append(get_viewport().gui_get_focus_owner())


func give_back_focus():
	if focus_before.is_empty():
		return
	var control = focus_before.pop_back()
	if is_instance_valid(control) and control.is_visible_in_tree():
		control.grab_focus()


# a small bounce when a screen opens
func pop_in(screen: Control):
	screen.pivot_offset = screen.size / 2
	screen.scale = Vector2(0.92, 0.92)
	screen.modulate.a = 0.0
	var tween = screen.create_tween().set_parallel()
	tween.tween_property(screen, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(screen, "modulate:a", 1.0, 0.12)
