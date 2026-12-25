extends Node2D
## Draws the table, handles mouse/touch input and animates cards.
## Card art is loaded by name from assets/cards: <suit>_<rank>.png if present, else .svg

const Rules := preload("res://scripts/rules.gd")
const TABLE := Color("1f4d3a")
const SLOT := Color(1, 1, 1, 0.16)
const SHAPE := 2528.0 / 1696.0  ## Card height for a width of 1, as in the final artwork.
const STRIP := 0.43  ## Part of the card width that shows rank and suit: keep it visible.

var game := Rules.new()
var sprites: Array[Sprite2D] = []
var faces: Array = []
var icons: Array[Texture2D] = []
var back: Texture2D

var card := Vector2(100, 100 * SHAPE)
var column_x: Array[float] = []
var slot_x: Array[float] = []  ## Column positions at full card size.
var slot_width := 100.0
var touch := DisplayServer.is_touchscreen_available()
var top := 0.0
var bottom := 0.0
var stock_pos := Vector2.ZERO
var goal_pos: Array[Vector2] = []
var goal_size := 40.0
var ui := 1.0

var press := {}  ## {col, index, at, dragging} while a card is held.
var tween: Tween
var toast_tween: Tween

var bar: HBoxContainer
var info: Label
var undo_button: Button
var toast: Label
var menu: ColorRect
var menu_box: VBoxContainer
var menu_title: Label
var menu_text: Label
var resume_button: Button


func _ready() -> void:
	RenderingServer.set_default_clear_color(TABLE)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	back = _art("res://assets/cards/back")
	for suit in Rules.SUITS:
		icons.append(_art("res://assets/suits/" + suit))
		var row: Array[Texture2D] = []
		for rank in range(1, 14):
			row.append(_art("res://assets/cards/%s_%02d" % [suit, rank]))
		faces.append(row)
	for i in 104:
		var s := Sprite2D.new()
		s.centered = false
		add_child(s)
		sprites.append(s)
	_build_ui()
	game.new_game(1)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_show_menu("Jacobs Ladder", "Build each suit down from 13 to 1.", false)


func _art(path: String) -> Texture2D:
	return load(path + (".png" if ResourceLoader.exists(path + ".png") else ".svg"))


# --- Layout ---------------------------------------------------------------

func _layout() -> void:
	var size := get_viewport_rect().size
	var portrait := size.y > size.x
	if portrait:
		ui = size.x / 400.0
	else:
		ui = size.y / (400.0 if touch else 700.0)
	var bar_height := 44.0 * ui
	var margin := 6.0 * ui
	var gap := 0.07
	goal_pos.clear()
	slot_x.clear()
	var slots := 10.0 if portrait else 11.25  # Landscape keeps a side rail for the stock.
	card.x = (size.x - margin * 2.0) / (slots + gap * (slots - 1.0))
	if not portrait:
		card.x = minf(card.x, (size.y - bar_height) * 0.3 / SHAPE)
	card.y = card.x * SHAPE
	var step := card.x * (1.0 + gap)
	var left := (size.x - (step * slots - card.x * gap)) / 2.0
	for c in 10:
		slot_x.append(left + step * c)
	slot_width = card.x
	top = bar_height + margin
	bottom = size.y - margin
	if portrait:
		goal_size = card.x * 0.86
		for i in 8:
			goal_pos.append(Vector2(slot_x[i], top + (card.y - goal_size) / 2.0))
		stock_pos = Vector2(slot_x[9], top)
		top += card.y + margin * 2.0
	else:
		var rail := left + step * 10.25
		goal_size = card.x * 0.46
		for i in 8:
			goal_pos.append(Vector2(rail + (i % 2) * card.x * 0.54, top + (i / 2) * card.x * 0.54))
		stock_pos = Vector2(rail, bottom - card.y)

	bar.position = Vector2(margin, margin * 0.5)
	bar.size = Vector2(size.x - margin * 2.0, bar_height - margin)
	bar.add_theme_constant_override("separation", int(6 * ui))
	bar.theme.default_font_size = int(16 * ui)
	menu_box.theme.default_font_size = int(18 * ui)
	menu_title.add_theme_font_size_override("font_size", int(34 * ui))
	menu_box.add_theme_constant_override("separation", int(12 * ui))
	for b in menu_box.get_children():
		if b is Button:
			b.custom_minimum_size = Vector2(240, 46) * ui
	for b in bar.get_children():
		if b is Button:
			b.custom_minimum_size.x = 64 * ui
	toast.add_theme_font_size_override("font_size", int(16 * ui))
	queue_redraw()
	_refresh(false)


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.12)
	box.border_color = SLOT
	box.set_border_width_all(maxi(1, int(card.x * 0.02)))
	box.set_corner_radius_all(int(card.x * 0.07))
	for x in column_x:
		draw_style_box(box, Rect2(Vector2(x, top), card))
	draw_style_box(box, Rect2(stock_pos, card))
	for i in goal_pos.size():
		var rect := Rect2(goal_pos[i], Vector2.ONE * goal_size)
		if i < game.completed.size():
			draw_texture_rect(icons[game.completed[i][0].suit], rect, false)
		else:
			draw_arc(rect.get_center(), goal_size * 0.46, 0, TAU, 40, SLOT, goal_size * 0.05, true)


## Shrinks the cards a little when a column gets long, so ranks and suits are never cut off.
func _fit_cards() -> void:
	var width := slot_width
	for pile: Array in game.columns:
		var units := SHAPE
		for i in pile.size() - 1:
			units += STRIP if pile[i].up else 0.17 * 0.45
		width = minf(width, (bottom - top) / units)
	width = maxf(width, slot_width * 0.55)
	card = Vector2(width, width * SHAPE)
	column_x.clear()
	for x in slot_x:
		column_x.append(x + (slot_width - width) / 2.0)


## Position of every card in a column; long columns are squeezed to fit the screen.
func _column_positions(c: int) -> Array[Vector2]:
	var pile: Array = game.columns[c]
	var up := card.x * STRIP
	var down := card.x * 0.17
	var total_up := 0.0
	var total_down := 0.0
	for i in pile.size() - 1:
		if pile[i].up:
			total_up += up
		else:
			total_down += down
	var room := bottom - top - card.y
	if total_up + total_down > room:
		var down_scale := clampf((room - total_up) / maxf(total_down, 1.0), 0.45, 1.0)
		down *= down_scale
		up *= minf(1.0, (room - total_down * down_scale) / maxf(total_up, 1.0))
	var out: Array[Vector2] = []
	var y := top
	for i in pile.size():
		out.append(Vector2(column_x[c], y))
		y += up if pile[i].up else down
	return out


func _refresh(animate := true) -> void:
	if tween:
		tween.kill()
	_fit_cards()
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.01)
	for i in game.stock.size():
		var pack := i / 10  # One visible step for each deal that is left.
		var offset := Vector2(0, -pack * card.x * 0.06) if slot_x[9] < stock_pos.x else Vector2(-pack * card.x * 0.06, 0)
		_place(game.stock[i], stock_pos + offset, i, animate, 0.0)
	for c in game.columns.size():
		var spots := _column_positions(c)
		for i in spots.size():
			_place(game.columns[c][i], spots[i], i, animate, c * 0.02)
	for g in game.completed.size():
		for i in 13:
			var data: Dictionary = game.completed[g][i]
			var s := sprites[data.id]
			if s.visible and animate:
				_place(data, goal_pos[g], 100 + i, true, 0.15 + (12 - i) * 0.02)
				tween.tween_property(s, "scale", s.scale * 0.3, 0.3).set_delay(0.15 + (12 - i) * 0.02)
				tween.chain().tween_callback(s.hide)
				tween.set_parallel()
			else:
				s.hide()
	info.text = "Score %d   Moves %d" % [game.score(), game.moves]
	undo_button.disabled = game.history.is_empty()
	queue_redraw()


func _place(data: Dictionary, target: Vector2, z: int, animate: bool, delay: float) -> void:
	var s := sprites[data.id]
	var was_hidden := not s.visible
	s.show()
	s.texture = faces[data.suit][data.rank - 1] if data.up else back
	s.scale = card / s.texture.get_size()
	if not animate or was_hidden or s.position.distance_to(target) < 1.0:
		s.position = target
		s.z_index = z
		return
	s.z_index = z + 200  # Fly above cards that are standing still.
	tween.tween_property(s, "position", target, 0.22).set_delay(delay)
	tween.tween_callback(func() -> void: s.z_index = z).set_delay(delay + 0.22)


# --- Input (touch arrives as mouse events) ----------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position)
		elif not press.is_empty():
			_release()
	elif event is InputEventMouseMotion and not press.is_empty():
		_drag(event.position)


func _press(at: Vector2) -> void:
	if Rect2(stock_pos, card).grow(card.x * 0.1).has_point(at):
		_deal()
		return
	for c in game.columns.size():
		var spots := _column_positions(c)
		for i in range(spots.size() - 1, -1, -1):
			if Rect2(spots[i], card).has_point(at):
				if game.can_lift(c, i):
					press = {"col": c, "index": i, "at": at, "dragging": false}
				return


func _drag(at: Vector2) -> void:
	var offset: Vector2 = at - press.at
	if not press.dragging:
		if offset.length() < 8.0 * ui:
			return
		press.dragging = true
		_refresh(false)
	var spots := _column_positions(press.col)
	for i in range(press.index, spots.size()):
		var s := sprites[game.columns[press.col][i].id]
		s.position = spots[i] + offset
		s.z_index = 400 + i


func _release() -> void:
	var held := press
	press = {}
	var to := -1
	if held.dragging:
		var x := sprites[game.columns[held.col][held.index].id].position.x
		var nearest := card.x * 0.8
		for c in Rules.COLUMNS:
			var distance := absf(column_x[c] - x)
			if distance < nearest and game.can_move(held.col, held.index, c):
				nearest = distance
				to = c
	else:
		to = game.best_target(held.col, held.index)
		if to < 0:
			_say("No move for that card")
	if to >= 0:
		game.move(held.col, held.index, to)
	_refresh()
	_check_win()


func _deal() -> void:
	if game.stock.is_empty():
		_say("No cards left to deal")
	elif game.has_empty_column():
		_say("Fill every empty column before dealing")
	else:
		game.deal()
		_refresh()
		_check_win()


func _check_win() -> void:
	if game.is_won():
		_show_menu("You won!", "Score %d in %d moves" % [game.score(), game.moves], false)


# --- Buttons and menu -------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	bar = HBoxContainer.new()
	bar.theme = Theme.new()
	layer.add_child(bar)
	_button(bar, "New", func() -> void: _show_menu("New game", "Your current game will end.", true))
	undo_button = _button(bar, "Undo", func() -> void:
		game.undo()
		_refresh())
	info = Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(info)

	toast = Label.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0, 0, 0, 0.85)
	plate.set_content_margin_all(14)
	plate.set_corner_radius_all(10)
	toast.add_theme_stylebox_override("normal", plate)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.modulate.a = 0.0
	layer.add_child(toast)

	menu = ColorRect.new()
	menu.color = Color(0.03, 0.08, 0.07, 0.88)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	menu_box = VBoxContainer.new()
	menu_box.theme = Theme.new()
	center.add_child(menu_box)
	menu_title = Label.new()
	menu_text = Label.new()
	for label: Label in [menu_title, menu_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		menu_box.add_child(label)
	for entry: Array in [["1 suit - easy", 1], ["2 suits - medium", 2], ["4 suits - hard", 4]]:
		_button(menu_box, entry[0], func() -> void: _start(entry[1]))
	resume_button = _button(menu_box, "Keep playing", func() -> void: menu.hide())


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color("2f7358"), "hover": Color("3a8a6a"), "pressed": Color("24594a"), "disabled": Color("29594a")}[state]
		style.set_corner_radius_all(8)
		b.add_theme_stylebox_override(state, style)
	parent.add_child(b)
	return b


func _show_menu(title: String, text: String, can_resume: bool) -> void:
	menu_title.text = title
	menu_text.text = text
	resume_button.visible = can_resume
	menu.show()


func _start(suits: int) -> void:
	menu.hide()
	game.new_game(suits)
	for s in sprites:
		s.show()
		s.position = stock_pos
	_refresh()


func _say(text: String) -> void:
	toast.text = text
	if toast_tween:
		toast_tween.kill()
	toast.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(1.4)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
