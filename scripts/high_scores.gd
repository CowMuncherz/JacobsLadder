extends "res://scripts/framed.gd"
## The high scores: the best finished games for each difficulty.

const Scores := preload("res://scripts/scores.gd")
const LEVELS := {1: "1 Suit — Easy", 2: "2 Suits — Medium", 4: "4 Suits — Hard"}
const NOTE := "Win a game to get on the list"

var scores: Scores  ## Set this before adding the screen.
var latest := Vector2i(0, -1)  ## Suits and place of the game just won, which is lit up.
var boxes := {}  ## Where the list of each difficulty goes.
var note := Rect2()
var note_size := 12


func _build() -> void:
	super()
	title.text = "High Scores"


## From the main menu, or right after a win with the place that game took.
func open(suits := 0, at := -1) -> void:
	latest = Vector2i(suits, at)
	back.text = "Back" if suits else "Main Menu"
	queue_redraw()
	show()


func _layout() -> void:
	var inside := frame()
	var unit := minf(size.x, size.y) / (400.0 if is_portrait() or DisplayServer.is_touchscreen_available() else 700.0)
	var gap := 8.0 * unit
	note_size = int(12.0 * unit)
	note = Rect2(inside.position.x, inside.position.y, inside.size.x, note_size * 1.5)
	inside = inside.grow_individual(-gap, -note.size.y - gap, -gap, -gap)
	var box := (inside.size - Vector2(gap * 2.0, 0)) / Vector2(3, 1)
	var step := Vector2(box.x + gap, 0)
	if is_portrait():
		box = (inside.size - Vector2(0, gap * 2.0)) / Vector2(1, 3)
		step = Vector2(0, box.y + gap)
	for i in 3:
		boxes[LEVELS.keys()[i]] = Rect2(inside.position + step * i, box)
	queue_redraw()


func font_size() -> int:
	var box: Vector2 = boxes[1].size
	return int(minf(box.y / (Scores.KEEP + 1.6) * 0.6, box.x * 0.075))


func _draw() -> void:
	super()
	draw_string(FONT, note.position + Vector2(0, note_size * 1.12), NOTE, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, note_size, Color("e6cf9f"))
	var letters := font_size()
	for suits: int in boxes:
		var box: Rect2 = boxes[suits]
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("1b2a4d")
		plate.border_color = GOLD
		plate.set_border_width_all(maxi(1, int(letters * 0.08)))
		plate.set_corner_radius_all(int(letters * 0.6))
		draw_style_box(plate, box)
		var row := box.size.y / (Scores.KEEP + 1.6)
		var pad := box.size.x * 0.07
		var width := box.size.x - pad * 2.0
		var y := box.position.y + row * 0.8 + letters * 0.36
		draw_string(FONT, Vector2(box.position.x, y), LEVELS[suits], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, letters, GOLD)
		for i in Scores.KEEP:
			y += row
			var list: Array = scores.lists[suits]
			var won := i < list.size()
			var color := Color(PAPER, 1.0 if won else 0.4)
			if latest == Vector2i(suits, i):
				draw_rect(Rect2(box.position.x + pad * 0.5, y - letters * 0.36 - row * 0.45, box.size.x - pad, row * 0.9), Color(GOLD, 0.3))
			var x := box.position.x + pad
			draw_string(FONT, Vector2(x, y), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(GOLD, color.a))
			draw_string(FONT, Vector2(x + letters * 1.7, y), str(list[i][0]) if won else "–", HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)
			if won:
				draw_string(FONT, Vector2(x, y), "%d moves" % list[i][1], HORIZONTAL_ALIGNMENT_RIGHT, width, int(letters * 0.8), color)
