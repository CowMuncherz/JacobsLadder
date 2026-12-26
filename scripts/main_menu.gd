extends "res://scripts/screen.gd"
## The main menu: assets/screens/main_menu_options.jpg with its painted buttons made to work.

signal chosen(suits: int)
signal collection_opened
signal resumed
signal scores_opened
signal options_opened

const MENU := preload("res://assets/screens/main_menu_options.jpg")
const LEVELS := {1: Rect2(887, 679, 977, 174), 2: Rect2(887, 878, 977, 173), 4: Rect2(887, 1077, 977, 173)}
const COLLECTION := Rect2(2466, 1287, 232, 212)
const OPTIONS := Rect2(76, 1284, 216, 216)  ## A circle.
const SCORES := Rect2(340, 1350, 424, 120)  ## Not on the picture: drawn on it, as is "Keep playing" above it while a game is waiting.
const BOTTOM_WIDTH := 658.0  ## On portrait screens, the part of the picture shown below the menu.

var levels := {}
var collection: Button
var resume: Button
var scores: Button
var options: Button
var blurred: Texture2D
var main := Rect2()    ## Where the menu part of the picture goes on the screen...
var source := Rect2()  ## ...and what part that is.
var lower := Rect2()   ## The same for the bottom part, on portrait screens only.
var lower_source := Rect2()


func _build() -> void:
	for suits: int in LEVELS:
		levels[suits] = painted_button(func() -> void: chosen.emit(suits))
	collection = painted_button(func() -> void: collection_opened.emit())
	options = painted_button(func() -> void: options_opened.emit())
	scores = painted_button(func() -> void: scores_opened.emit(), "High scores")
	resume = painted_button(func() -> void: resumed.emit(), "Keep playing")
	resume.hide()
	var small := MENU.get_image()  # A soft copy, to continue the picture past its edges.
	small.clear_mipmaps()
	small.resize(43, 24, Image.INTERPOLATE_LANCZOS)
	small.resize(688, 384, Image.INTERPOLATE_CUBIC)
	blurred = ImageTexture.create_from_image(small)


func open(can_resume: bool) -> void:
	resume.visible = can_resume
	queue_redraw()
	show()


func _layout() -> void:
	if is_portrait():
		# The middle of the picture fills the width; its bottom right corner goes underneath.
		var width := clampf(PICTURE.y / ((size.y - area.position.y) / size.x - 0.42), 1496.0, 2136.0)
		source = Rect2((PICTURE.x - width) / 2.0, 0, width, PICTURE.y)
		main = Rect2(0, area.position.y, size.x, size.x * PICTURE.y / width)
		var y := main.position.y + main.size.y * 0.955
		lower = Rect2(0, y, size.x, size.y - y)
		var height := BOTTOM_WIDTH * lower.size.y / size.x
		lower_source = Rect2(PICTURE.x - BOTTOM_WIDTH, PICTURE.y - height, BOTTOM_WIDTH, height)
	else:
		source = Rect2(Vector2.ZERO, PICTURE)
		var fit := minf(size.x / PICTURE.x, size.y / PICTURE.y)
		main = Rect2((size - PICTURE * fit) / 2.0, PICTURE * fit)
		lower = main
		lower_source = source
	for suits: int in LEVELS:
		var rect := _on_screen(LEVELS[suits], main, source)
		place(levels[suits], rect.grow(-rect.size.y * 0.03), rect.size.y * 0.2)
	var spot := _on_screen(COLLECTION, lower, lower_source)
	place(collection, spot, spot.size.y * 0.3)
	var plate := _on_screen(SCORES, main, source)
	if is_portrait():
		var part := 0.42 if size.y > size.x * 1.6 else 0.34  # Smaller on a tablet, which has less space below the menu.
		plate.size = Vector2(part, part * PLATE.size.y / PLATE.size.x) * size.x
		plate.position = Vector2(size.x * 0.05, spot.end.y - plate.size.y)
	var above := plate
	above.position.y -= plate.size.y * 1.15
	var circle := _on_screen(OPTIONS, main, source)
	if is_portrait():  # That corner of the picture is not shown: its button goes between the other two, clear of the verse.
		var gap := plate.size.y * 0.15
		var verse := main.position.y + main.size.y * 0.975
		circle.size = Vector2.ONE * minf(size.x * 0.28, above.position.y - gap - verse)
		circle.position = Vector2(plate.get_center().x - circle.size.x / 2.0, plate.position.y - gap - circle.size.y)
		above.position.y = circle.position.y - gap - plate.size.y
	place(options, circle, circle.size.x / 2.0)
	place(scores, plate)
	place(resume, above)
	for button: Button in [scores, resume]:
		button.add_theme_font_size_override("font_size", int(plate.size.y * 0.36))
	queue_redraw()


func _on_screen(rect: Rect2, target: Rect2, from: Rect2) -> Rect2:
	var fit := target.size.x / from.size.x
	return Rect2(target.position + (rect.position - from.position) * fit, rect.size * fit)


func _draw() -> void:
	if is_portrait():
		piece(MENU, lower, lower_source)
		var solid := 0.955
		piece(MENU, Rect2(main.position, main.size * Vector2(1, solid)), Rect2(source.position, source.size * Vector2(1, solid)))
		piece(MENU, Rect2(0, lower.position.y, main.size.x, main.size.y * (1.0 - solid)),
				Rect2(source.position.x, source.size.y * solid, source.size.x, source.size.y * (1.0 - solid)),
				Color.WHITE, Color(1, 1, 1, 0), true)
		_continue_up()
		_draw_options()
	else:
		piece(MENU, main, source)
		_continue_sides()
	for button: Button in [scores, resume]:
		if button.visible:
			piece(FRAME, Rect2(button.position, button.size), PLATE)


## Cuts the round options button out of the picture.
func _draw_options() -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 64:
		var at := Vector2.from_angle(TAU * i / 64.0) / 2.0
		points.append(options.position + options.size * (at + Vector2(0.5, 0.5)))
		uvs.append((OPTIONS.get_center() + OPTIONS.size * at) / PICTURE)
	draw_colored_polygon(points, Color.WHITE, uvs, MENU)
	draw_arc(options.position + options.size / 2.0, options.size.x / 2.0, 0, TAU, 64, Color("7a4f24"), maxf(1.5, options.size.x * 0.012), true)


## Fills the space around a picture of another shape than the screen: its mirrored edge, which
## fades into a soft, darkening stretch of the same colours.
func _continue_sides() -> void:
	var fit := main.size.x / PICTURE.x
	var dark := Color(0.3, 0.3, 0.3)
	var clear := Color(1, 1, 1, 0)
	var gap := main.position.x / fit  # In picture pixels, as is the sharp strip next to the edge.
	var strip := minf(gap, 45.0)
	if gap > 0.5:
		var h := size.y
		piece(blurred, Rect2(0, 0, gap * fit, h), Rect2(strip, 0, -strip, PICTURE.y), dark, Color.WHITE)
		piece(MENU, Rect2((gap - strip) * fit, 0, strip * fit, h), Rect2(strip, 0, -strip, PICTURE.y), clear, Color.WHITE)
		piece(blurred, Rect2(main.end.x, 0, gap * fit, h), Rect2(PICTURE.x, 0, -strip, PICTURE.y), Color.WHITE, dark)
		piece(MENU, Rect2(main.end.x, 0, strip * fit, h), Rect2(PICTURE.x, 0, -strip, PICTURE.y), Color.WHITE, clear)
	_continue_up()
	gap = main.position.y / fit
	strip = minf(gap, 30.0)
	if gap > 0.5:
		var w := size.x
		piece(blurred, Rect2(0, main.end.y, w, gap * fit), Rect2(0, PICTURE.y, PICTURE.x, -strip), Color.WHITE, dark, true)
		piece(MENU, Rect2(0, main.end.y, w, strip * fit), Rect2(0, PICTURE.y, PICTURE.x, -strip), Color.WHITE, clear, true)


## The same above the picture: on a wide screen, or behind the notch of a tall one.
func _continue_up() -> void:
	var fit := main.size.x / source.size.x
	var gap := main.position.y / fit
	var strip := minf(gap, 30.0)
	if gap > 0.5:
		var from := Rect2(source.position.x, strip, source.size.x, -strip)
		piece(blurred, Rect2(0, 0, size.x, gap * fit), from, Color(0.3, 0.3, 0.3), Color.WHITE, true)
		piece(MENU, Rect2(0, (gap - strip) * fit, size.x, strip * fit), from, Color(1, 1, 1, 0), Color.WHITE, true)
