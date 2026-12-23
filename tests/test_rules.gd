extends SceneTree
## Run with: godot --headless --path . --script res://tests/test_rules.gd

const Rules := preload("res://scripts/rules.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func pile(cards: Array) -> Array:
	var out := []
	for c: Array in cards:
		out.append({"id": 0, "suit": c[0], "rank": c[1], "up": true})
	return out


func _init() -> void:
	for suits: int in [1, 2, 4]:
		var g := Rules.new()
		g.new_game(suits, 7)
		var sizes := g.columns.map(func(c: Array) -> int: return c.size())
		check(sizes == [6, 6, 6, 6, 5, 5, 5, 5, 5, 5], "opening layout")
		check(g.stock.size() == 50, "50 cards in stock")
		var count := {}
		for c: Dictionary in g.stock + g.columns.reduce(func(a: Array, b: Array) -> Array: return a + b, []):
			var key := "%d-%d" % [c.suit, c.rank]
			count[key] = count.get(key, 0) + 1
		check(count.size() == 13 * suits and count.values().all(func(n: int) -> bool: return n == 8 / suits), "deck contents")

	var t := Rules.new()
	t.new_game(4, 1)
	for c in 10:
		t.columns[c] = pile([[0, 1]])
	t.columns[0] = pile([[0, 9], [0, 8], [0, 7]])
	t.columns[1] = pile([[1, 10]])
	t.columns[2] = pile([[1, 6], [0, 5]])
	t.columns[3] = pile([[0, 10]])
	check(t.can_move(0, 0, 1), "off-suit build is legal")
	check(not t.can_move(0, 1, 1), "wrong rank is illegal")
	check(not t.can_lift(2, 0), "mixed-suit run cannot be lifted")
	check(t.best_target(0, 0) == 3, "tap prefers the same suit")
	t.columns[4] = []
	check(t.can_move(0, 1, 4), "anything may go on an empty column")
	check(not t.deal(), "no deal with an empty column")

	var run := []
	for r in range(13, 1, -1):
		run.append([2, r])
	t.columns[5] = pile([[0, 4]]) + pile(run)
	t.columns[5][0].up = false
	t.columns[6] = pile([[2, 1]])
	check(t.move(6, 0, 5), "finishing move")
	check(t.completed.size() == 1 and t.columns[5].size() == 1 and t.columns[5][0].up, "run removed, card turned")
	check(t.score() == 599, "score")
	t.undo()
	check(t.completed.is_empty() and t.columns[5].size() == 13 and not t.columns[5][0].up, "undo restores")

	# Random play: no card may ever be lost or duplicated.
	for s in 200:
		var g := Rules.new()
		g.new_game([1, 2, 4][s % 3], s)
		seed(s)
		for step in 200:
			var from := randi() % 10
			if g.columns[from].is_empty() or not g.move(from, randi() % g.columns[from].size(), randi() % 10):
				if randf() < 0.02: g.deal()
				elif randf() < 0.02: g.undo()
		var ids := {}
		for group: Array in g.columns + g.completed + [g.stock]:
			for c: Dictionary in group: ids[c.id] = true
		check(ids.size() == 104, "all cards present")
	print("Rules tests: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	quit(failures)
