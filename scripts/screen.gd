extends Control
## A full screen painted as one picture, with working buttons laid over it.
## Positions named in capitals are pixels on that picture (2752 x 1536).

const FONT := preload("res://assets/fonts/NotoSerif-Bold.ttf")
const FRAME := preload("res://assets/screens/card_collection.jpg")
const PLATE := Rect2(190, 41, 491, 139)  ## The empty button on FRAME.
const PICTURE := Vector2(2752, 1536)
const INK := Color("4a3517")

## Space to keep clear at the left, top, right and bottom, as parts of the screen. For trying out a notch.
static var notch := Vector4.ZERO

var area := Rect2()  ## The part of the screen that no notch or rounded corner covers.


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_STOP  # Nothing behind this screen can be pressed.
	_build()
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	area = safe_area(Rect2(Vector2.ZERO, size))
	_layout()


static func safe_area(view: Rect2) -> Rect2:
	if notch != Vector4.ZERO:
		return Rect2(view.size * Vector2(notch.x, notch.y), view.size * Vector2(1.0 - notch.x - notch.z, 1.0 - notch.y - notch.w))
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return view
	var pixel := view.size / Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	safe.position -= Vector2(DisplayServer.window_get_position())
	safe = view.intersection(Rect2(safe.position * pixel, safe.size * pixel))
	return safe if safe.has_area() else view


func _build() -> void:
	pass


func _layout() -> void:
	pass


func is_portrait() -> bool:
	return size.y > size.x * 1.2


## Draws part of a picture. A negative source size mirrors it. The two colours tint the
## left and right edges, or the top and bottom ones, and blend in between.
func piece(texture: Texture2D, target: Rect2, source: Rect2, from := Color.WHITE, to := Color.WHITE, down := false) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		points.append(target.position + target.size * corner)
		uvs.append((source.position + source.size * corner) / PICTURE)
	var colors := PackedColorArray([from, from, to, to] if down else [from, to, to, from])
	draw_polygon(points, colors, uvs, texture)


## A button that is already painted: only a light tint shows when it is pointed at or pressed.
func painted_button(action: Callable, text := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(action)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, INK)
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color.TRANSPARENT, "hover": Color(1, 1, 1, 0.16)}.get(state, Color(0, 0, 0, 0.2))
		b.add_theme_stylebox_override(state, style)
	add_child(b)
	return b


func place(control: Control, rect: Rect2, radius := 0.0) -> void:
	control.position = rect.position
	control.size = rect.size
	if control is Button:
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			control.get_theme_stylebox(state).set_corner_radius_all(int(radius))
