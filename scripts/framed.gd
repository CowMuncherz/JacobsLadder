extends "res://scripts/screen.gd"
## A screen inside the frame from assets/screens/card_collection.jpg, with a title and a button to leave.

signal closed

const TITLE := Rect2(983, 41, 790, 109)      ## The empty banner on the picture.
const INSIDE := Rect2(147, 152, 2460, 1237)  ## The space inside the frame.
const PAPER := Color("fbf1d9")
const GOLD := Color("d9b577")

var fit := 1.0  ## Screen pixels for each pixel of the frame picture.
var title: Label
var back: Button


func _build() -> void:
	title = Label.new()
	title.add_theme_font_override("font", FONT)
	title.add_theme_color_override("font_color", INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(title)
	back = painted_button(func() -> void: closed.emit(), "Main Menu")


## Puts the frame, title and button in place. Returns the space that is left inside.
func frame() -> Rect2:
	var inside: Rect2
	if is_portrait():
		var ui := size.x / 400.0
		fit = area.size.x / 1600.0
		inside = area.grow(-150 * fit)
		var banner := TITLE.size * (size.x * 0.6 / TITLE.size.x)
		place(title, Rect2(Vector2((size.x - banner.x) / 2.0, area.position.y + 95 * fit - banner.y / 2.0), banner))
		place(back, Rect2(inside.position + Vector2(8, 14) * ui, PLATE.size * (40.0 * ui / PLATE.size.y)))
		inside = inside.grow_side(SIDE_TOP, -62.0 * ui)
	else:
		fit = minf(size.x / PICTURE.x, size.y / PICTURE.y)
		var corner := (size - PICTURE * fit) / 2.0
		inside = Rect2(corner + INSIDE.position * fit, INSIDE.size * fit)
		place(title, Rect2(corner + TITLE.position * fit, TITLE.size * fit))
		place(back, Rect2(corner + PLATE.position * fit, PLATE.size * fit))
		inside = inside.grow_side(SIDE_TOP, -44.0 * fit)
	title.add_theme_font_size_override("font_size", int(title.size.y * 0.5))
	back.add_theme_font_size_override("font_size", int(back.size.y * 0.36))
	return inside


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)  # The picture has a paper edge: carry it on around it.
	if is_portrait():
		_draw_tall_frame()
		piece(FRAME, Rect2(title.position, title.size), TITLE)
		piece(FRAME, Rect2(back.position, back.size), PLATE)
	else:
		piece(FRAME, Rect2((size - PICTURE * fit) / 2.0, PICTURE * fit), Rect2(Vector2.ZERO, PICTURE))


## The picture is wide, so on a portrait screen its frame is put together again in a tall shape.
func _draw_tall_frame() -> void:
	var edge := 150.0
	var b := edge * fit
	var tall := area.size
	var half := tall.x / 2.0
	draw_set_transform(area.position)
	var span := half / fit  # Picture pixels in each half of the top and bottom edges.
	piece(FRAME, Rect2(b, b, tall.x - b * 2.0, tall.y - b * 2.0), Rect2(700, 200, 1300, 1150))
	# The sides, each as the top part of the picture, a middle part as often as needed, and the bottom part.
	var parts: Array[Vector2] = [Vector2(edge, 1068)]  # From and to, down the picture.
	var needed := tall.y / fit - edge * 2.0
	for i in maxi(0, roundi((needed - (PICTURE.y - edge * 2.0)) / 598.0)):
		parts.append(Vector2(470, 1068))
	parts.append(Vector2(1068, PICTURE.y - edge))
	var total := 0.0
	for part in parts:
		total += part.y - part.x
	var y := b
	for part in parts:
		var h := (part.y - part.x) / total * (tall.y - b * 2.0)
		piece(FRAME, Rect2(0, y, b, h), Rect2(0, part.x, edge, part.y - part.x))
		piece(FRAME, Rect2(tall.x - b, y, b, h), Rect2(PICTURE.x - edge, part.x, edge, part.y - part.x))
		y += h
	# The top edge of the picture has the banner on it, so the bottom edge is used for both.
	for x: Vector2 in [Vector2(0, 0), Vector2(half, PICTURE.x - span)]:
		piece(FRAME, Rect2(x.x, tall.y - b, half, b), Rect2(x.y, PICTURE.y - edge, span, edge))
		piece(FRAME, Rect2(x.x, 0, half, b), Rect2(x.y, PICTURE.y, span, -edge))
	draw_set_transform(Vector2.ZERO)
