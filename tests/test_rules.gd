extends SceneTree
## Run with: godot --headless --path . --script res://tests/test_rules.gd

const Rules := preload("res://scripts/rules.gd")
const Scores := preload("res://scripts/scores.gd")
const Settings := preload("res://scripts/settings.gd")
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
	check(t.is_mixed_run(2, 0) and not t.is_mixed_run(2, 1) and not t.is_mixed_run(0, 0), "mixed-suit run is recognised")
	t.columns[4] = pile([[1, 9], [0, 5]])
	check(not t.is_mixed_run(4, 0), "cards out of order are not a mixed-suit run")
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

	# No moves left: the deck is dealt out and no card can go anywhere useful.
	var e := Rules.new()
	e.new_game(4, 1)
	check(not e.is_stuck(), "a new game is not stuck")
	for c in 10:
		e.columns[c] = pile([[0, 13], [c % 4, 1 + c % 2 * 4]])
	check(not e.is_stuck(), "not stuck while there are cards to deal")
	e.stock = []
	check(e.is_stuck(), "stuck without a move or a deal")
	e.columns[3] = pile([[1, 13], [2, 6]])
	check(not e.is_stuck(), "not stuck while a card fits on another suit")
	e.columns[3] = pile([[0, 7], [1, 6], [0, 9]])
	check(e.is_stuck(), "covered cards are no use")
	e.columns[3] = []
	check(not e.is_stuck(), "not stuck with an empty column to use")
	for c in 10:
		e.columns[c] = pile([[0, 13]]) if c < 5 else []
	check(e.is_stuck(), "moving a whole column to an empty one is no use")
	for c in 10:
		e.columns[c] = pile([[0, 13], [0, 1]])
	e.columns[0] = pile([[0, 2]])
	e.columns[1] = pile([[0, 4], [0, 1]])
	check(not e.is_stuck() and e.move(1, 1, 0), "one move is left")
	e.columns[1] = pile([[0, 4]])
	check(e.is_stuck(), "stuck after the last move")
	e.undo()
	check(not e.is_stuck(), "undo gets out of it")
	for i in 8:
		e.completed.append([])
	e.columns = [[], [], [], [], [], [], [], [], [], []]
	check(not e.is_stuck(), "a won game is not stuck")

	# Hints: the most useful move first, then a deal, then moves that achieve nothing.
	var h := Rules.new()
	h.new_game(4, 1)
	for c in 10:
		h.columns[c] = pile([[0, 13], [0, 13]])
	check(h.hints().size() == 1 and h.hints()[0].from == -1, "hint to deal when no card can move")
	h.columns[2] = pile([[0, 13], [0, 11], [1, 5]])
	h.columns[2][1].up = false
	h.columns[4] = pile([[0, 13], [1, 6]])
	h.columns[5] = pile([[0, 13], [2, 6]])
	h.columns[7] = pile([[0, 13], [3, 5]])
	var hints := h.hints()
	check(hints.size() == 3 and [hints[0].from, hints[0].index, hints[0].to] == [2, 2, 4], "hint for the same suit, turning a card over")
	check(hints[1].from == 7 and hints[2].from == -1, "hint for another suit, then to deal")
	h.columns[2] = pile([[0, 13], [1, 6], [2, 5]])
	h.columns[7] = pile([[0, 13]])
	h.columns[5] = pile([[0, 13], [3, 6]])
	hints = h.hints()
	check(hints.size() == 2 and hints[0].from == -1 and hints[1].from == 2, "hint to deal before shifting cards about")
	h.stock = []
	h.columns[9] = []
	check(h.hints().all(func(m: Dictionary) -> bool: return m.from >= 0 and h.can_move(m.from, m.index, m.to)), "no hint to deal without stock")

	# The options, also in a file of their own.
	Settings.path = "user://test_options_%d.cfg" % OS.get_process_id()
	var chosen := Settings.new()
	check(chosen.hints, "hints are on at first")
	chosen.hints = false
	chosen.save()
	check(not Settings.new().hints, "options are saved")
	var damaged := FileAccess.open(Settings.path, FileAccess.WRITE)
	damaged.store_string('[options]\nhints="x"\n')
	damaged.close()
	check(Settings.new().hints, "damaged options do no harm")
	DirAccess.remove_absolute(Settings.path)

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
			if step % 20 == 0:
				for m in g.hints():
					check(g.can_deal() if m.from < 0 else g.can_move(m.from, m.index, m.to), "every hint can be done")
		var ids := {}
		for group: Array in g.columns + g.completed + [g.stock]:
			for c: Dictionary in group: ids[c.id] = true
		check(ids.size() == 104, "all cards present")
	# High scores, in a file of their own so that the player's are left alone.
	Scores.path = "user://test_scores_%d.cfg" % OS.get_process_id()
	var best := Scores.new()
	check(best.lists == {1: [], 2: [], 4: []}, "no scores at first")
	check(best.add(4, 1100, 200) == 0 and best.add(4, 1150, 150) == 0, "a better score comes first")
	check(best.add(4, 1100, 200) == 2, "an equal score goes below")
	check(best.add(4, 1120, 180) == 1 and best.add(4, 1000, 300) == 4, "scores in order")
	check(best.add(4, 900, 400) == -1 and best.add(4, 1000, 300) == -1, "only the best five are kept")
	check(best.add(1, 1190, 110) == 0, "each difficulty has its own list")
	var kept := [[1150, 150], [1120, 180], [1100, 200], [1100, 200], [1000, 300]]
	check(Scores.new().lists == {1: [[1190, 110]], 2: [], 4: kept}, "scores are saved")
	var file := FileAccess.open(Scores.path, FileAccess.WRITE)
	file.store_string('[best]\n1=7\n2=[[1, "x"], 3, [1010, 290]]\n')
	file.close()
	check(Scores.new().lists == {1: [], 2: [[1010, 290]], 4: []}, "a damaged file does no harm")
	DirAccess.remove_absolute(Scores.path)
	print("Rules tests: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	quit(failures)
