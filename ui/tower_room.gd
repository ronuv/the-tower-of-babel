extends Control
# Inside the tower: the save files and the main menu.
#
#   Saves         pick one of three saves (empty ones start fresh)
#   Save menu     Play, Collection, Settings, Erase Save, Other Saves, Quit
#   Collection    Items and Enemies (both "coming soon" for now)
#
# Keyboard only: arrows to choose, Space or Enter to press, Esc to go back.
# The walls are moni's floor stones, darkened, with two torches.

const Sfx = preload("res://sfx/sfx.gd")
const GAME := "res://main.tscn"
const TITLE := "res://ui/title_screen.tscn"
const MUSIC := preload("res://music/shinar.ogg")
const WALL_TILES := [
	preload("res://art/grayTile1.png"), preload("res://art/grayTile2.png"),
	preload("res://art/grayTile3.png"), preload("res://art/grayTile4.png"),
]
const TORCH_FRAMES := [
	preload("res://art/room/torch1.png"), preload("res://art/room/torch2.png"),
	preload("res://art/room/torch3.png"), preload("res://art/room/torch4.png"),
]
const TORCH_GLOW := preload("res://art/room/torch_glow.png")
const TILE_SIZE := 72.0
const TILE_STONES := Rect2(10, 10, 80, 80)
const WALL_TINT := Color(0.74, 0.72, 0.8)
const MORTAR := 4.0         # the dark gap between two blocks

var screens := {}          # name -> the VBox for that screen
var current := ""
var slot_buttons := []
var slot_infos := []
var torches := []
var time := 0.0


func _ready():
	UI.play_music(MUSIC)
	build_wall()
	build_torches()
	build_screens()
	UI.make_keyboard_only(self)

	if Settings.open_slot_menu_next and Settings.current_slot > 0:
		Settings.open_slot_menu_next = false
		show_screen("slot_menu")
	else:
		show_screen("saves")


func _process(delta):
	time += delta
	# torches flicker: frames change at an uneven pace, the glow breathes
	for i in torches.size():
		var torch = torches[i]
		var flicker = sin(time * 9.0 + i * 2.0) * 0.5 + sin(time * 23.0 + i) * 0.3
		torch.flame.texture = TORCH_FRAMES[int(time * 8.0 + i * 2) % TORCH_FRAMES.size()]
		torch.glow.modulate.a = 0.42 + 0.08 * flicker
		torch.glow.scale = Vector2.ONE * (6.0 + 0.25 * flicker)


func _unhandled_input(event):
	if UI.is_open() or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	match current:
		"saves":
			UI.change_scene(TITLE)
		"slot_menu":
			show_screen("saves")
		"collection":
			show_screen("slot_menu")
		"items", "enemies":
			show_screen("collection")


# ---------------- the room ----------------

func build_wall():
	var rng = RandomNumberGenerator.new()
	rng.seed = 3
	var wall = Control.new()
	wall.name = "Wall"
	wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wall)
	var cols = ceili(size.x / (TILE_SIZE * 2)) + 1
	var rows = ceili(size.y / TILE_SIZE) + 1
	for y in rows:
		for x in cols:
			var tile = TextureRect.new()
			# mostly plain stones, now and then one with vines
			var pick = rng.randf()
			var atlas = AtlasTexture.new()
			atlas.atlas = WALL_TILES[0 if pick < 0.55 else (1 if pick < 0.75 else (2 if pick < 0.92 else 3))]
			atlas.region = TILE_STONES   # just the stones, without the tile's dark frame
			tile.texture = atlas
			tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			# big blocks, twice as wide as tall, with dark mortar in between;
			# every other row is shifted half a block, like a brick wall
			var block = Vector2(TILE_SIZE * 2 - MORTAR, TILE_SIZE - MORTAR)
			tile.size = block
			tile.stretch_mode = TextureRect.STRETCH_TILE
			tile.position = Vector2(x * TILE_SIZE * 2 - (TILE_SIZE if y % 2 else 0.0), y * TILE_SIZE)
			tile.modulate = WALL_TINT * rng.randf_range(0.92, 1.05)
			tile.modulate.a = 1.0
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wall.add_child(tile)

	# dark corners, so the light seems to come from the torches
	var shade = TextureRect.new()
	var gradient = Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0.02, 0.01, 0.02, 0.8))
	var texture = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.45)
	texture.fill_to = Vector2(1.05, 1.05)
	shade.texture = texture
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var title = Label.new()
	title.text = "The Tower of Babel"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 22
	title.offset_bottom = 90
	add_child(title)


func build_torches():
	var glow_material = CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for x in [190.0, size.x - 190.0]:
		var glow = Sprite2D.new()
		glow.texture = TORCH_GLOW
		glow.material = glow_material
		glow.position = Vector2(x, 238)
		add_child(glow)
		var flame = Sprite2D.new()
		flame.texture = TORCH_FRAMES[0]
		flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flame.scale = Vector2(4, 4)
		flame.position = Vector2(x, 270)
		add_child(flame)
		torches.append({"flame": flame, "glow": glow})


# ---------------- the menus ----------------

func build_screens():
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 60
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var stack = VBoxContainer.new()
	panel.add_child(stack)

	# --- the three saves ---
	var saves = add_screen(stack, "saves", "Choose a save")
	for slot in range(1, Settings.SLOT_COUNT + 1):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		saves.add_child(row)
		var button = Button.new()
		button.text = "Save " + str(slot)
		button.custom_minimum_size = Vector2(150, 0)
		button.pressed.connect(pick_slot.bind(slot))
		row.add_child(button)
		var info = Label.new()
		info.theme_type_variation = &"SmallLabel"
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		slot_buttons.append(button)
		slot_infos.append(info)
	var quit = Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(150, 0)
	quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quit.pressed.connect(UI.confirm_quit)
	saves.add_child(quit)
	# up and down go through the save buttons and Quit, round and round
	var order = slot_buttons + [quit]
	for i in order.size():
		var here: Control = order[i]
		here.focus_neighbor_top = here.get_path_to(order[i - 1])
		here.focus_neighbor_bottom = here.get_path_to(order[(i + 1) % order.size()])
		here.focus_neighbor_left = ^"."
		here.focus_neighbor_right = ^"."

	# --- one save's menu ---
	var menu = add_screen(stack, "slot_menu", "Save")
	var stats = Label.new()
	stats.name = "Stats"
	stats.theme_type_variation = &"SmallLabel"
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(stats)
	add_button(menu, "Play", play)
	add_button(menu, "Collection", show_screen.bind("collection"))
	add_button(menu, "Settings", func(): UI.open_settings())
	add_button(menu, "Erase Save", erase_current_slot)
	add_button(menu, "Other Saves", show_screen.bind("saves"))
	add_button(menu, "Quit", UI.confirm_quit)

	# --- collection ---
	var collection = add_screen(stack, "collection", "Collection")
	add_text(collection, "Everything you meet in the tower.")
	add_button(collection, "Items", show_screen.bind("items"))
	add_button(collection, "Enemies", show_screen.bind("enemies"))
	add_button(collection, "Back", show_screen.bind("slot_menu"))

	for page in ["items", "enemies"]:
		var screen = add_screen(stack, page, page.capitalize())
		add_text(screen, "Coming soon")
		add_button(screen, "Back", show_screen.bind("collection"))

	var hint = Label.new()
	hint.text = "Arrows to choose,  Space or Enter to pick,  Esc to go back"
	hint.theme_type_variation = &"SmallLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(hint)


func add_screen(stack: VBoxContainer, screen_name: String, heading: String) -> VBoxContainer:
	var screen = VBoxContainer.new()
	screen.name = screen_name
	screen.add_theme_constant_override("separation", 12)
	var label = Label.new()
	label.name = "Heading"
	label.text = heading
	label.theme_type_variation = &"HeadingLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(label)
	stack.add_child(screen)
	screens[screen_name] = screen
	return screen


func add_button(screen: VBoxContainer, text: String, action: Callable):
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(260, 0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	screen.add_child(button)


func add_text(screen: VBoxContainer, text: String):
	var label = Label.new()
	label.text = text
	label.theme_type_variation = &"ParchmentLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(label)


func show_screen(screen_name: String):
	var previous = current
	current = screen_name
	for key in screens:
		screens[key].visible = key == screen_name
	if screen_name == "saves":
		refresh_slots()
	elif screen_name == "slot_menu":
		refresh_slot_menu()
	UI.make_keyboard_only(screens[screen_name])
	UI.pop_in(screens[screen_name])

	# put the cursor somewhere sensible
	if screen_name == "saves":
		slot_buttons[max(Settings.current_slot, 1) - 1].grab_focus()
	elif screen_name == "collection" and previous in ["items", "enemies"]:
		screens[screen_name].get_child(2 if previous == "items" else 3).grab_focus()
	elif screen_name == "slot_menu" and previous == "collection":
		screens[screen_name].get_child(3).grab_focus()
	else:
		first_button(screens[screen_name]).grab_focus()


func first_button(screen: Control) -> Control:
	for child in screen.get_children():
		if child is Button:
			return child
	return screen


# ---------------- saves ----------------

func refresh_slots():
	for i in slot_buttons.size():
		var slot = i + 1
		if Settings.slot_exists(slot):
			var data = Settings.load_slot(slot)
			slot_infos[i].text = "High score %d,  best wave %d,  %s" % [
				data.high_score, data.best_wave, wins_text(data.wins)]
		else:
			slot_infos[i].text = "Empty, start a new game"


func refresh_slot_menu():
	var slot = Settings.current_slot
	screens.slot_menu.get_node("Heading").text = "Save " + str(slot)
	var stats = screens.slot_menu.get_node("Stats")
	if Settings.slot_exists(slot):
		var data = Settings.load_slot(slot)
		stats.text = "High score %d   Best wave %d   %s\n%s, %s played, last on %s" % [
			data.high_score, data.best_wave, wins_text(data.wins).capitalize() if data.wins else "No wins yet",
			"1 run" if data.runs == 1 else str(data.runs) + " runs", format_time(data.play_time), data.last_played]
	else:
		stats.text = "A new save"


func wins_text(wins: int) -> String:
	return "no wins yet" if wins == 0 else ("1 win" if wins == 1 else str(wins) + " wins")


func format_time(seconds: float) -> String:
	var minutes = int(seconds) / 60
	return "%dh %02dm" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d min" % minutes


func pick_slot(slot: int):
	Settings.current_slot = slot
	show_screen("slot_menu")


func play():
	var slot = Settings.current_slot
	if not Settings.slot_exists(slot):
		var data = Settings.load_slot(slot)
		data.last_played = Time.get_date_string_from_system()
		Settings.save_slot(slot, data)
	UI.change_scene(GAME)


func erase_current_slot():
	var slot = Settings.current_slot
	if not Settings.slot_exists(slot):
		return
	if await UI.ask("Erase save %d?" % slot, "Its high score and stats are gone for good.", "Erase", "Keep"):
		Settings.erase_slot(slot)
		show_screen("saves")
