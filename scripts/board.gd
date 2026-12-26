extends Node2D
## Draws the table, handles mouse/touch input and animates cards.
## Cards are shown from the half-size copies in assets/cards/small; inspector.gd loads the full size.

const Rules := preload("res://scripts/rules.gd")
const MainMenu := preload("res://scripts/main_menu.gd")
const Collection := preload("res://scripts/collection.gd")
const Screen := preload("res://scripts/screen.gd")
const HighScores := preload("res://scripts/high_scores.gd")
const Scores := preload("res://scripts/scores.gd")
const Options := preload("res://scripts/options.gd")
const Settings := preload("res://scripts/settings.gd")
const Inspector := preload("res://scripts/inspector.gd")
const TABLE := preload("res://assets/screens/gameplay_background.jpg")
const SLOT := Color(1, 1, 1, 0.3)
const SHAPE := 2528.0 / 1696.0  ## Card height for a width of 1, as in the final artwork.
const INKS := {"olivebranch": Color("33452b"), "pomegranate": Color("7d1a2e"), "cross": Color("1f3a73"), "crown": Color("7a4a08")}
const SMALL := 72.0  ## Cards narrower than this get a large number and suit across the top. About 160 to an inch.
const NOTE := "Long-press a card, or press Tab, to see it large"
const HINT := Color("ffd24a")
const HINT_EDGE := Color("1b2a4d")
const STRIP := 0.43  ## Part of the card width that shows rank and suit: keep it visible.

var game := Rules.new()
var scores := Scores.new()
var settings := Settings.new()
var sprites: Array[Sprite2D] = []
var tags: Array[Node2D] = []  ## The large number and suit on each sprite, for small screens.
var small := false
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

var pointer := Vector2.ZERO  ## Where the mouse was last seen.
var press := {}  ## {col, index, at, dragging} while a card is held.
var mixed := false  ## The card pressed cannot be lifted, as the cards on it are of other suits.
var held_at := Vector2.ZERO  ## Where the mouse button or finger last went down.
var hold: Timer  ## Runs while a card is pressed without moving: the card is then shown large.
var tween: Tween
var toast_tween: Tween

var bar: HBoxContainer
var info: Label
var stacked := false  ## Score and moves are on two lines, to leave room for the hint button.
var undo_button: Button
var hint_button: Button
var hint_mark: Node2D  ## Draws the hint, over the cards.
var hint := {}  ## The hint that is shown: one of Rules.hints().
var more_hints: Array[Dictionary] = []  ## What to show when a hint is asked for again.
var toast: Label
var note := Rect2()  ## Where NOTE is written, below the cards.
var playing := false  ## A game has been started and not yet won.
var main_menu: MainMenu
var collection: Collection
var high_scores: HighScores
var options: Options
var inspector: Inspector
var win: ColorRect
var win_box: VBoxContainer
var win_text: Label
var win_place := -1  ## Place of the last win among the high scores, or -1.
var stuck: ColorRect  ## Shown when no moves are left. It stays open below the main menu.
var stuck_box: VBoxContainer
var stuck_text: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2b3348"))
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	back = load("res://assets/cards/small/back.webp")
	for suit in Rules.SUITS:
		icons.append(load("res://assets/suits/%s.svg" % suit))
		var row: Array[Texture2D] = []
		for rank in range(1, 14):
			row.append(load("res://assets/cards/small/%s_%02d.webp" % [suit, rank]))
		faces.append(row)
	for i in 104:
		var s := Sprite2D.new()
		s.centered = false
		add_child(s)
		sprites.append(s)
		var tag := Node2D.new()
		tag.draw.connect(_draw_tag.bind(tag))
		s.add_child(tag)
		tags.append(tag)
	hint_mark = Node2D.new()
	hint_mark.z_index = 1000
	hint_mark.draw.connect(_draw_hint)
	add_child(hint_mark)
	hold = Timer.new()
	hold.one_shot = true
	hold.wait_time = 0.45
	hold.timeout.connect(_on_hold)
	add_child(hold)
	OS.low_processor_usage_mode = true  # Draws only when something changes, which spares the battery.
	get_tree().quit_on_go_back = false  # See _notification.
	_build_ui()
	game.new_game(1)
	get_viewport().size_changed.connect(_layout)
	_layout()
	main_menu.open(false)


# --- Layout ---------------------------------------------------------------

func _layout() -> void:
	var area := Screen.safe_area(get_viewport_rect())
	var size := area.size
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
	var left := area.position.x + (size.x - (step * slots - card.x * gap)) / 2.0
	for c in 10:
		slot_x.append(left + step * c)
	slot_width = card.x
	top = area.position.y + bar_height + margin
	var note_height := 20.0 * ui
	bottom = area.end.y - note_height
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

	bar.position = area.position + Vector2(margin, margin * 0.5)
	bar.size = Vector2(size.x - margin * 2.0, bar_height - margin)
	bar.add_theme_constant_override("separation", int(6 * ui))
	bar.theme.default_font_size = int(16 * ui)
	hint_button.visible = settings.hints
	stacked = settings.hints and bar.size.x < 480.0 * ui
	info.add_theme_font_size_override("font_size", int((13 if stacked else 16) * ui))
	info.add_theme_constant_override("line_spacing", 0)
	for box: VBoxContainer in [win_box, stuck_box]:
		box.theme.default_font_size = int(18 * ui)
		box.get_child(0).add_theme_font_size_override("font_size", int(34 * ui))
		box.add_theme_constant_override("separation", int(12 * ui))
		for b in box.get_children():
			if b is Button:
				b.custom_minimum_size = Vector2(240, 46) * ui
	for b in bar.get_children():
		if b is Button:
			b.custom_minimum_size.x = (136 if b == hint_button else 64) * ui
	toast.add_theme_font_size_override("font_size", int(16 * ui))
	note = Rect2(area.position.x, area.end.y - note_height, area.size.x, note_height)
	queue_redraw()
	_refresh(false)


## Fills the screen with the background picture, turned on its side for a tall screen.
func _draw_table() -> void:
	var size := get_viewport_rect().size
	var tall := size.y > size.x
	var wide := Vector2(size.y, size.x) if tall else size
	var picture := TABLE.get_size()
	var part := wide / maxf(wide.x / picture.x, wide.y / picture.y)
	if tall:
		draw_set_transform(Vector2(size.x, 0), PI / 2.0)
	draw_texture_rect_region(TABLE, Rect2(Vector2.ZERO, wide), Rect2((picture - part) / 2.0, part))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	_draw_table()
	if not inspector.visible:  # It would show through behind the large card.
		draw_string(Screen.FONT, note.position + Vector2(0, 14.0 * ui), NOTE, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, int(12 * ui), Color("e6cf9f"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.2)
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
	var pixels := get_viewport().get_final_transform().get_scale().x / maxf(1.0, DisplayServer.screen_get_scale())
	small = slot_width * pixels < SMALL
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
	_clear_hint()
	_fit_cards()
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.01)
	for i in game.stock.size():
		_place(game.stock[i], _stock_place(i), i, animate, 0.0)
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
	info.text = ("Score %d\nMoves %d" if stacked else "Score %d   Moves %d") % [game.score(), game.moves]
	undo_button.disabled = game.history.is_empty()
	queue_redraw()


func _stock_place(i: int) -> Vector2:
	var pack := i / 10  # One visible step for each deal that is left.
	return stock_pos + (Vector2(0, -pack * card.x * 0.06) if slot_x[9] < stock_pos.x else Vector2(-pack * card.x * 0.06, 0))


func _place(data: Dictionary, target: Vector2, z: int, animate: bool, delay: float) -> void:
	var s := sprites[data.id]
	var was_hidden := not s.visible
	s.show()
	s.texture = faces[data.suit][data.rank - 1] if data.up else back
	s.scale = card / s.texture.get_size()
	var tag := tags[data.id]
	tag.visible = small and data.up
	if tag.visible:
		tag.scale = Vector2.ONE / s.scale  # Drawn at screen size, so that it stays sharp.
		tag.set_meta("card", data)
		tag.queue_redraw()
	if not animate or was_hidden or s.position.distance_to(target) < 1.0:
		s.position = target
		s.z_index = z
		return
	s.z_index = z + 200  # Fly above cards that are standing still.
	tween.tween_property(s, "position", target, 0.22).set_delay(delay)
	tween.tween_callback(func() -> void: s.z_index = z).set_delay(delay + 0.22)


## Covers the part of a card that shows when others lie on it.
func _draw_tag(tag: Node2D) -> void:
	var data: Dictionary = tag.get_meta("card", {})
	if data.is_empty():
		return
	var ink: Color = INKS[Rules.SUITS[data.suit]]
	var strip := Vector2(card.x, card.x * STRIP * 0.97)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("fffaf0")
	paper.border_color = ink
	paper.border_width_bottom = maxi(1, int(card.x * 0.02))
	paper.corner_radius_top_left = int(card.x * 0.06)
	paper.corner_radius_top_right = paper.corner_radius_top_left
	tag.draw_style_box(paper, Rect2(Vector2.ZERO, strip))
	var font_size := int(card.x * 0.46)
	var baseline := strip.y / 2.0 + font_size * 0.355  # Half the height of a digit.
	tag.draw_string(Screen.FONT, Vector2(card.x * 0.05, baseline), str(data.rank), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	var icon := card.x * 0.33
	tag.draw_texture_rect(icons[data.suit], Rect2(card.x * 0.96 - icon, (strip.y - icon) / 2.0, icon, icon), false)


# --- Input (touch arrives as mouse events) ----------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			held_at = event.position
			if _face_up_at(held_at):
				hold.start()
			_press(event.position)
		else:
			hold.stop()
			_explain_mixed()
			if not press.is_empty():
				_release()
	elif event is InputEventMouseMotion:
		if event.position.distance_to(held_at) >= 8.0 * ui:
			hold.stop()
			_explain_mixed()
		if not press.is_empty():
			_drag(event.position)


## A long press on a card does the same as Tab, which touch screens do not have.
func _on_hold() -> void:
	press = {}
	mixed = false
	pointer = held_at
	_inspect_on_table()


func _face_up_at(at: Vector2) -> bool:
	var here := _card_at(at)
	return here.x >= 0 and game.columns[here.x][here.y].up


## The Back button on Android goes back one screen, and leaves the game only from the main menu.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if inspector.visible:
		inspector.hide()
	elif collection.visible:
		collection.hide()
	elif high_scores.visible:
		high_scores.hide()
	elif options.visible:
		options.hide()
	elif main_menu.visible:
		get_tree().quit()
	else:
		win.hide()
		main_menu.open(playing)


## Tab opens a large view of the card under the pointer, on the table or in the collection.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB):
		return
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	if collection.visible:
		_inspect_in_collection(collection.card_at(pointer))
	elif main_menu.visible or win.visible or stuck.visible or not press.is_empty():
		return
	else:
		_inspect_on_table()
	get_viewport().set_input_as_handled()


func _inspect_in_collection(face: Texture2D) -> void:
	if face:
		var cards := collection.shown_cards()
		inspector.open(cards, cards.find(face))


func _inspect_on_table() -> void:
	var cards: Array[Texture2D] = []
	var first := -1
	var here := _card_at(pointer)
	for c in game.columns.size():
		for i in game.columns[c].size():
			var data: Dictionary = game.columns[c][i]
			if data.up:  # Face-down cards stay secret.
				if here == Vector2i(c, i):
					first = cards.size()
				cards.append(faces[data.suit][data.rank - 1])
	if first >= 0:
		inspector.open(cards, first)
	else:
		_say("Point at a face-up card, then press Tab")


## The column and place of the table card at a point, or (-1, -1) if there is none.
func _card_at(at: Vector2) -> Vector2i:
	for c in game.columns.size():
		var spots := _column_positions(c)
		for i in range(spots.size() - 1, -1, -1):
			if Rect2(spots[i], card).has_point(at):
				return Vector2i(c, i)
	return Vector2i(-1, -1)


## Says why a stack stays put, once per press. A long press shows the card large instead.
func _explain_mixed() -> void:
	if mixed:
		mixed = false
		_say("Only cards of the same suit move together")


func _press(at: Vector2) -> void:
	mixed = false
	_clear_hint()
	if Rect2(stock_pos, card).grow(card.x * 0.1).has_point(at):
		_deal()
		return
	for c in game.columns.size():
		var spots := _column_positions(c)
		for i in range(spots.size() - 1, -1, -1):
			if Rect2(spots[i], card).has_point(at):
				if game.can_lift(c, i):
					press = {"col": c, "index": i, "at": at, "dragging": false}
				else:
					mixed = game.is_mixed_run(c, i)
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
	_check_end()


func _deal() -> void:
	if game.stock.is_empty():
		_say("No cards left to deal")
	elif game.has_empty_column():
		_say("Fill every empty column before dealing")
	else:
		game.deal()
		_refresh()
		_check_end()


## Shows a message if the game is won, or if no moves are left.
func _check_end() -> void:
	if playing and game.is_won():
		playing = false
		win_place = scores.add(game.suit_count, game.score(), game.moves)
		win_text.text = "Score %d in %d moves\n" % [game.score(), game.moves]
		if win_place == 0:
			win_text.text += "New high score!"
		elif win_place > 0:
			win_text.text += "Number %d on your list. " % (win_place + 1)
		if win_place != 0:
			win_text.text += "Your best is %d" % scores.lists[game.suit_count][0][0]
		win.show()
	elif playing and game.is_stuck():
		stuck_text.text = "Score %d in %d moves\nUndo to try another way, or start again" % [game.score(), game.moves]
		stuck.show()


func _undo() -> void:
	stuck.hide()
	game.undo()
	_refresh()


# --- Hints ------------------------------------------------------------------

## Shows the best move there is, or the next best one each time it is asked again.
func _request_hint() -> void:
	if more_hints.is_empty():
		more_hints = game.hints()
	hint = {} if more_hints.is_empty() else more_hints.pop_front()
	hint_mark.queue_redraw()
	if hint.is_empty():
		_say("No moves left")
	elif hint.from < 0:
		_say("Deal more cards")


func _clear_hint() -> void:
	hint = {}
	more_hints = []
	hint_mark.queue_redraw()


## The cards to move and the place where they can go, or only the stock if the hint is to deal.
func _hint_places() -> Array[Rect2]:
	if hint.from < 0:
		return [Rect2(stock_pos, card).merge(Rect2(_stock_place(game.stock.size() - 1), card))]
	var spots := _column_positions(hint.from)
	var target := _column_positions(hint.to)
	return [
		Rect2(spots[hint.index], spots[-1] - spots[hint.index] + card),
		Rect2(Vector2(column_x[hint.to], top) if target.is_empty() else target[-1], card),
	]


## Where the arrow starts and ends: below the ranks and suits, so that these stay readable.
func _hint_arrow() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for place in _hint_places():
		out.append(place.position + card * Vector2(0.5, 0.65))
	return out


func _draw_hint() -> void:
	if hint.is_empty():
		return
	var line := maxf(2.0, card.x * 0.05)
	for place in _hint_places():
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.set_corner_radius_all(int(card.x * 0.07 + line))
		for edge: Array in [[HINT_EDGE, line * 1.6], [HINT, line]]:
			frame.border_color = edge[0]
			frame.set_border_width_all(int(ceilf(edge[1])))
			hint_mark.draw_style_box(frame, place.grow(line))
	if hint.from < 0:
		return
	var ends := _hint_arrow()
	var way := (ends[1] - ends[0]).normalized()
	var side := way.orthogonal()
	var neck := ends[1] - way * card.x * 0.36
	for edge: Array in [[HINT_EDGE, line * 0.7], [HINT, 0.0]]:
		var grow: float = edge[1]
		var shaft := side * (card.x * 0.07 + grow)
		var wing := side * (card.x * 0.22 + grow * 1.8)
		var start := ends[0] - way * grow
		var base := neck - way * grow
		hint_mark.draw_colored_polygon(PackedVector2Array([start + shaft, base + shaft, base + wing,
				ends[1] + way * grow * 1.6, base - wing, base - shaft, start - shaft]), edge[0])


# --- Buttons and screens ----------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	bar = HBoxContainer.new()
	bar.theme = Theme.new()
	layer.add_child(bar)
	_button(bar, "Menu", func() -> void: main_menu.open(playing))
	undo_button = _button(bar, "Undo", _undo)
	hint_button = _button(bar, "Request a Hint", _request_hint)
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

	win_box = _message(layer, "You won!")
	win = win_box.get_parent().get_parent()
	win_text = win_box.get_child(1)
	_button(win_box, "Play again", func() -> void: _start(game.suit_count))
	_button(win_box, "High scores", func() -> void: high_scores.open(game.suit_count, win_place))
	_button(win_box, "Main menu", func() -> void:
		win.hide()
		main_menu.open(false))

	stuck_box = _message(layer, "No moves left")
	stuck = stuck_box.get_parent().get_parent()
	stuck_text = stuck_box.get_child(1)
	_button(stuck_box, "Undo", _undo)
	_button(stuck_box, "New game", func() -> void: _start(game.suit_count))
	_button(stuck_box, "Main menu", func() -> void: main_menu.open(true))

	main_menu = MainMenu.new()
	layer.add_child(main_menu)
	main_menu.chosen.connect(_start)
	main_menu.resumed.connect(main_menu.hide)
	collection = Collection.new()
	collection.faces = faces
	collection.icons = icons
	collection.hide()
	layer.add_child(collection)
	main_menu.collection_opened.connect(collection.show)
	collection.closed.connect(collection.hide)
	collection.card_clicked.connect(_inspect_in_collection)
	high_scores = HighScores.new()
	high_scores.scores = scores
	high_scores.hide()
	layer.add_child(high_scores)
	main_menu.scores_opened.connect(high_scores.open)
	high_scores.closed.connect(high_scores.hide)
	options = Options.new()
	options.settings = settings
	options.hide()
	layer.add_child(options)
	main_menu.options_opened.connect(options.show)
	options.closed.connect(options.hide)
	options.changed.connect(_layout)
	inspector = Inspector.new()
	inspector.hide()
	inspector.visibility_changed.connect(queue_redraw)
	layer.add_child(inspector)


## A hidden message that covers the table: a title and a line of text, in a box that buttons can be added to.
func _message(layer: CanvasLayer, title: String) -> VBoxContainer:
	var cover := ColorRect.new()
	cover.color = Color(0.02, 0.04, 0.09, 0.88)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.hide()
	layer.add_child(cover)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(center)
	var box := VBoxContainer.new()
	box.theme = Theme.new()
	center.add_child(box)
	for text: String in [title, ""]:
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	return box


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color("1b2a4d"), "hover": Color("33466f"), "pressed": Color("121c36"), "disabled": Color("1b2a4d", 0.5)}[state]
		style.border_color = Color("d9b577", 0.35 if state == "disabled" else 1.0)
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		b.add_theme_stylebox_override(state, style)
	parent.add_child(b)
	return b


func _start(suits: int) -> void:
	main_menu.hide()
	win.hide()
	stuck.hide()
	playing = true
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
