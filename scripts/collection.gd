extends "res://scripts/framed.gd"
## The card collection: every card, inside the frame from assets/screens/card_collection.jpg.

signal card_clicked(face: Texture2D)

const Rules := preload("res://scripts/rules.gd")
const NAMES := {"olivebranch": "Olive Branch", "pomegranate": "Pomegranate", "cross": "Cross", "crown": "Crown"}
const CARD_SHAPE := 2528.0 / 1696.0  ## Height of a card for a width of 1, as on the table.
const NOTE := "Click or tap a card, or press Tab, to see it large"
const ALL := -1

var faces: Array = []            ## Set these two before adding the screen.
var icons: Array[Texture2D] = []

var suit := ALL
var held := Vector2.INF  ## Where a click on a card began.
var note := Rect2()  ## Where NOTE is written, between the filters and the cards.
var note_size := 12
var filters: HBoxContainer
var scroll: ScrollContainer
var list: VBoxContainer
var headings: Array[Label] = []
var grids: Array[GridContainer] = []


func _build() -> void:
	super()
	title.text = "Card Collection"

	filters = HBoxContainer.new()
	filters.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(filters)
	_filter_button(ALL)
	for i in Rules.SUITS.size():
		_filter_button(i)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(list)
	for i in Rules.SUITS.size():
		var heading := Label.new()
		heading.text = NAMES[Rules.SUITS[i]]
		heading.add_theme_font_override("font", FONT)
		heading.add_theme_color_override("font_color", PAPER)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(heading)
		headings.append(heading)
		var grid := GridContainer.new()
		grid.size_flags_horizontal = SIZE_SHRINK_CENTER
		grid.mouse_filter = MOUSE_FILTER_PASS
		list.add_child(grid)
		grids.append(grid)
		for face: Texture2D in faces[i]:
			var card := TextureRect.new()
			card.texture = face
			card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			card.mouse_filter = MOUSE_FILTER_PASS  # So a finger on a card still scrolls the list.
			card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			card.gui_input.connect(_card_input.bind(card))
			grid.add_child(card)


## A click counts when it ends where it began: otherwise it was a finger scrolling the list.
func _card_input(event: InputEvent, card: TextureRect) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = card.get_global_transform() * event.position
		if event.pressed:
			held = at
		else:
			if held.distance_to(at) < card.size.x * 0.1:
				card_clicked.emit(card.texture)
			held = Vector2.INF


func _filter_button(which: int) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.expand_icon = true
	b.icon = null if which == ALL else icons[which]
	b.add_theme_font_override("font", FONT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var on := state.ends_with("pressed")
		b.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, INK if on else PAPER)
		var style := StyleBoxFlat.new()
		style.bg_color = PAPER if on else Color("33466f") if state == "hover" else Color("1b2a4d")
		style.border_color = GOLD
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(func() -> void: show_suit(which))
	filters.add_child(b)


## Shows one suit, or all of them.
func show_suit(which: int) -> void:
	suit = which
	scroll.scroll_vertical = 0
	_layout()


## The cards of the chosen suit, or all of them, in order.
func shown_cards() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for i in faces.size():
		if suit == ALL or suit == i:
			out.append_array(faces[i])
	return out


## The card at a point on the screen, or null.
func card_at(at: Vector2) -> Texture2D:
	if scroll.get_global_rect().has_point(at):
		for grid in grids:
			if grid.visible:
				for card: TextureRect in grid.get_children():
					if card.get_global_rect().has_point(at):
						return card.texture
	return null


func _layout() -> void:
	var portrait := is_portrait()
	var touch := DisplayServer.is_touchscreen_available()
	var ui := size.x / 400.0 if portrait else size.y / 700.0  # As on the table.
	var inside := frame()
	var row := 44.0 * ui if portrait else 84.0 * fit  # Height of the filter buttons.
	if touch and not portrait:  # Large enough for a finger on a phone.
		row = clampf(size.y / 400.0 * 40.0, row, inside.size.x / 16.5)

	var gap := 6.0 * ui
	filters.add_theme_constant_override("separation", int(gap))
	place(filters, Rect2(inside.position.x, inside.position.y, inside.size.x, row))
	for i in filters.get_child_count():
		var b: Button = filters.get_child(i)
		var which := i - 1
		b.set_pressed_no_signal(which == suit)
		b.text = "All" if which == ALL else "" if portrait else NAMES[Rules.SUITS[which]]
		b.tooltip_text = "" if which == ALL else NAMES[Rules.SUITS[which]]
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(row * (1.2 if portrait else 1.4 if which == ALL else 3.5 if touch else 4.4), row)
		b.add_theme_font_size_override("font_size", int(row * (0.36 if touch and not portrait else 0.4)))
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var style: StyleBoxFlat = b.get_theme_stylebox(state)
			style.set_corner_radius_all(int(row * 0.2))
			style.set_border_width_all(maxi(1, int(row * 0.04)))
			style.set_content_margin_all(row * 0.14)

	note_size = int(12.0 * (size.y / 400.0 if touch and not portrait else ui))
	note = Rect2(inside.position.x, inside.position.y + row + gap * 0.5, inside.size.x, note_size * 1.5)
	var above := note.end.y - inside.position.y + gap * 0.5
	place(scroll, Rect2(inside.position + Vector2(gap, above), inside.size - Vector2(gap * 2.0, above + gap)))
	var columns := 3 if portrait else 7
	var room := scroll.size.x - 14.0 * ui  # Leaves space for the scroll bar.
	var card := Vector2.ONE * (room - gap * (columns - 1)) / columns
	card.y = card.x * CARD_SHAPE
	if not portrait:  # Two rows, so that a whole suit is in view.
		card *= minf(1.0, (scroll.size.y - gap) / 2.0 / card.y)
	list.add_theme_constant_override("separation", int(gap))
	for i in grids.size():
		var shown := suit == ALL or suit == i
		headings[i].visible = shown and (suit == ALL or portrait)
		headings[i].add_theme_font_size_override("font_size", int(20 * ui))
		grids[i].visible = shown
		grids[i].columns = columns
		for side: String in ["h_separation", "v_separation"]:
			grids[i].add_theme_constant_override(side, int(gap))
		for face: Control in grids[i].get_children():
			face.custom_minimum_size = card.floor()
	queue_redraw()


func _draw() -> void:
	super()
	draw_string(FONT, note.position + Vector2(0, note_size * 1.12), NOTE, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, note_size, Color("e6cf9f"))
