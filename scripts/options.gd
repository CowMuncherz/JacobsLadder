extends "res://scripts/framed.gd"
## The options, each a wide button with a switch on it.

signal changed

const Settings := preload("res://scripts/settings.gd")
const NAME := "Hints"
const ABOUT := "Show a “Request a Hint” button during the game"

var settings: Settings  ## Set this before adding the screen.
var hints: Button
var unit := 1.0


func _build() -> void:
	super()
	title.text = "Options"
	hints = Button.new()
	hints.toggle_mode = true
	hints.focus_mode = FOCUS_NONE
	hints.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	hints.button_pressed = settings.hints
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("26375f") if state.begins_with("hover") else Color("1b2a4d")
		style.border_color = GOLD
		hints.add_theme_stylebox_override(state, style)
	hints.toggled.connect(func(on: bool) -> void:
		settings.hints = on
		settings.save()
		changed.emit())
	hints.draw.connect(_draw_option)
	add_child(hints)


func _layout() -> void:
	var inside := frame()
	unit = minf(size.x, size.y) / (400.0 if is_portrait() or DisplayServer.is_touchscreen_available() else 700.0)
	inside = inside.grow(-12.0 * unit)
	var width := minf(inside.size.x, 520.0 * unit)
	place(hints, Rect2(inside.position.x + (inside.size.x - width) / 2.0, inside.position.y + 12.0 * unit, width, 84.0 * unit), 10.0 * unit)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		hints.get_theme_stylebox(state).set_border_width_all(maxi(1, int(1.5 * unit)))
	queue_redraw()
	hints.queue_redraw()


## The space that the words on the option take up, left of the switch.
func words() -> Rect2:
	var width := hints.size.x - 128.0 * unit
	var height := 24.0 * unit + FONT.get_multiline_string_size(ABOUT, HORIZONTAL_ALIGNMENT_LEFT, width, int(12.0 * unit)).y
	return Rect2(16.0 * unit, (hints.size.y - height) / 2.0, width, height)


func _draw_option() -> void:
	var on := hints.button_pressed
	var space := words()
	hints.draw_string(FONT, space.position + Vector2(0, 18.0 * unit), NAME, HORIZONTAL_ALIGNMENT_LEFT, space.size.x, int(18.0 * unit), GOLD)
	hints.draw_multiline_string(FONT, space.position + Vector2(0, 37.0 * unit), ABOUT, HORIZONTAL_ALIGNMENT_LEFT, space.size.x, int(12.0 * unit), -1, PAPER)
	var track := Rect2(hints.size.x - 66.0 * unit, hints.size.y / 2.0 - 13.0 * unit, 50.0 * unit, 26.0 * unit)
	hints.draw_string(FONT, Vector2(track.position.x - 42.0 * unit, hints.size.y / 2.0 + 5.0 * unit), "On" if on else "Off", HORIZONTAL_ALIGNMENT_RIGHT, 34.0 * unit, int(14.0 * unit), PAPER)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("5f8a4c") if on else Color("10182c")
	plate.border_color = GOLD
	plate.set_border_width_all(maxi(1, int(1.5 * unit)))
	plate.set_corner_radius_all(int(track.size.y / 2.0))
	hints.draw_style_box(plate, track)
	var radius := track.size.y / 2.0
	hints.draw_circle(track.position + Vector2(track.size.x - radius if on else radius, radius), radius * 0.68, PAPER, true, -1.0, true)
