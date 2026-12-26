extends RefCounted
## What the player chose on the options screen, kept on this device (in the browser on the web).

static var path := "user://options.cfg"

var hints := true  ## The table has a button that shows a move.


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		var saved: Variant = file.get_value("options", "hints", hints)
		if saved is bool:
			hints = saved


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("options", "hints", hints)
	if file.save(path) != OK:
		push_warning("The options could not be saved")
