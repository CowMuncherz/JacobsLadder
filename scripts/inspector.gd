extends "res://scripts/screen.gd"
## Shows one card as large as the screen allows. Left and right go through the other cards;
## any other key or a click closes it. On a touch screen, swiping goes through the cards.

var cards: Array[Texture2D] = []
var index := 0
var large: Texture2D  ## The full-size picture of the card on show. Only one is kept, to save memory.
var face: Texture2D:
	get: return cards[index] if index < cards.size() else null
var hint: Label
var held := Vector2.INF  ## Where a click or swipe began.
var slide := 0.0         ## How far the card is being swiped.


func _build() -> void:
	hint = Label.new()
	hint.text = "Swipe: more cards     Tap: close" if DisplayServer.is_touchscreen_available() else "Left / Right: more cards     Any other key: close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", FONT)
	hint.add_theme_color_override("font_color", Color("d9b577"))
	add_child(hint)


func open(all: Array[Texture2D], first: int) -> void:
	cards = all
	index = first
	_load()
	held = Vector2.INF
	slide = 0.0
	queue_redraw()
	show()


func _load() -> void:
	large = load(face.resource_path.replace("/small/", "/").replace(".webp", ".png"))


func _layout() -> void:
	var strip := minf(size.y * 0.06, size.x * 0.08)
	hint.add_theme_font_size_override("font_size", int(strip * 0.45))
	place(hint, Rect2(0, area.end.y - strip, size.x, strip))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.09, 0.88))
	if large:
		var top := area.position.y + size.y * 0.02
		var room := Vector2(area.size.x * 0.94, hint.position.y - top)
		var shape := large.get_size()
		var card := shape * minf(room.x / shape.x, room.y / shape.y)
		draw_texture_rect(large, Rect2(Vector2(size.x - card.x + slide * 2.0, top + hint.position.y - card.y) / 2.0, card), false)


## Comes before the table and the buttons get the event, so closing does nothing else.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		var step := int(event.keycode == KEY_RIGHT) - int(event.keycode == KEY_LEFT)
		if step:
			if event.pressed:
				_turn(step)
		elif event.pressed and not event.echo:  # Echo: the key that opened this is still held.
			hide()
	elif event is InputEventMouseButton:
		# A release without a press is the finger that opened this being lifted.
		if event.pressed:
			held = event.position
			get_viewport().set_input_as_handled()
		elif held != Vector2.INF:
			get_viewport().set_input_as_handled()
			var moved: float = event.position.x - held.x
			held = Vector2.INF
			slide = 0.0
			if absf(moved) > minf(size.x, size.y) * 0.1:
				_turn(-1 if moved > 0.0 else 1)
			else:
				hide()
	elif event is InputEventMouseMotion and held != Vector2.INF:
		slide = event.position.x - held.x
		queue_redraw()


func _turn(step: int) -> void:
	index = posmod(index + step, cards.size())
	_load()
	queue_redraw()
