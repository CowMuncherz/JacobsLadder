extends RefCounted
## The best scores of finished games, for each number of suits, kept on this device (in the browser on the web).

const KEEP := 5
static var path := "user://high_scores.cfg"

var lists := {1: [], 2: [], 4: []}  ## Each entry is [score, moves], best first.


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return  # No game has been won yet.
	for suits: int in lists:
		var saved: Variant = file.get_value("best", str(suits), [])
		if saved is Array:
			for entry: Variant in saved:
				if entry is Array and entry.size() == 2 and entry[0] is int and entry[1] is int:
					_insert(suits, entry)


## Adds a finished game. Returns its place on the list, from 0, or -1 if it is not among the best.
func add(suits: int, score: int, moves: int) -> int:
	var place := _insert(suits, [score, moves])
	if place >= 0:
		var file := ConfigFile.new()
		for key: int in lists:
			file.set_value("best", str(key), lists[key])
		if file.save(path) != OK:
			push_warning("The high scores could not be saved")
	return place


func _insert(suits: int, entry: Array) -> int:
	var list: Array = lists[suits]
	var place := 0
	while place < list.size() and list[place][0] >= entry[0]:  # An equal score goes below the older one.
		place += 1
	if place >= KEEP:
		return -1
	list.insert(place, entry)
	list.resize(mini(list.size(), KEEP))
	return place
