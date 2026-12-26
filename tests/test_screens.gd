extends SceneTree
## Presses the main menu and card collection buttons at several screen shapes.
## Run with: godot --headless --path . --script res://tests/test_screens.gd
## Add "-- 0" up to "-- 4" to run only that screen shape, so that all five can run at the same time.

const SIZES := [Vector2i(1600, 900), Vector2i(2000, 900), Vector2i(1200, 900), Vector2i(450, 975), Vector2i(768, 1024)]
const Screen := preload("res://scripts/screen.gd")
const Scores := preload("res://scripts/scores.gd")
var failures := 0
var last := Vector2.ZERO  ## Where the pointer was.


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func press(button: Control, drag := Vector2.ZERO) -> void:
	var at := root.get_final_transform() * button.get_global_rect().get_center()
	for down: bool in [true, false]:
		if not down:
			at += root.get_final_transform().basis_xform(drag)
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event)
		await process_frame


func point(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	event.relative = event.position - last
	last = event.position
	root.push_input(event)
	await process_frame


func key(code: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	await process_frame


func check_inspector(board: Node, face: Texture2D, what: String) -> void:
	var view: Control = board.inspector
	for closing: Key in [KEY_TAB, KEY_SPACE, KEY_ESCAPE]:
		await key(KEY_TAB)
		check(view.visible and view.face == face, "Tab opens the card " + what)
		check(view.large.get_width() == 2 * face.get_width() and view.large.resource_path.get_file().get_basename() == face.resource_path.get_file().get_basename(), "at full size " + what)
		await key(KEY_TAB, true)
		check(view.visible, "holding Tab keeps it open " + what)
		await key(closing)
		check(not view.visible, "key %d closes it " % closing + what)


func touch(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	last = event.position
	root.push_input(event)
	await process_frame


func finger(down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	event.position = last
	root.push_input(event)
	await process_frame


## Rests a finger on a card, then swipes both ways, then taps. A mouse can do the same.
func check_hold(board: Node, at: Vector2, cards: Array, first: int, what: String) -> void:
	var view: Control = board.inspector
	await touch(at, true)
	await create_timer(0.6).timeout
	check(view.visible, "holding a card" + what)
	await touch(at, false)
	check(view.visible and view.face == cards[first], "lifting the finger keeps the card open" + what)
	var far := Vector2(minf(view.size.x, view.size.y) * 0.3, 0)
	for step: int in [1, -1, -1]:
		first += step
		await touch(at, true)
		await point(at - far * step)
		await touch(at - far * step, false)
		check(view.visible and view.face == cards[first], "swipe %d" % step + what)
	await touch(at, true)
	await touch(at, false)
	check(not view.visible, "a tap closes it" + what)
	await touch(at, true)
	await point(at + Vector2(0, 20.0 * board.ui))
	await create_timer(0.6).timeout
	check(not view.visible, "dragging a card does not open it" + what)
	await point(at)
	await touch(at, false)
	if board.game.moves:
		board.game.undo()
		board.game.moves = 0


## A stack of mixed suits stays put and says why, whether tapped or dragged, but not when held to see it large.
func check_mixed(board: Node, what: String) -> void:
	var kept: Array = board.game.columns[9]
	board.game.columns[9] = [{"id": kept[0].id, "suit": 1, "rank": 6, "up": true}, {"id": kept[1].id, "suit": 0, "rank": 5, "up": true}]
	var at: Vector2 = board._column_positions(9)[0] + Vector2(board.card.x / 2.0, 2.0)
	for way: String in ["tap", "drag", "hold"]:
		board.toast.text = ""
		await touch(at, true)
		if way == "drag":
			await point(at + Vector2(0, 20.0 * board.ui))
		elif way == "hold":
			await create_timer(0.6).timeout
		await touch(at, false)
		check(board.toast.text.begins_with("Only cards of the same suit") == (way != "hold"), "mixed suits, %s" % way + what)
		check(board.inspector.visible == (way == "hold"), "mixed suits shown large, %s" % way + what)
	board.inspector.hide()
	check(board.game.moves == 0 and board.game.columns[9].size() == 2, "mixed suits stay put" + what)
	board.game.columns[9] = kept
	board._refresh(false)


## Opens the card under the pointer and goes right through all the cards, then back past the first one.
func check_cycle(board: Node, cards: Array, first: int, what: String) -> void:
	var view: Control = board.inspector
	await key(KEY_TAB)
	for i in range(1, cards.size() + 1):
		await key(KEY_RIGHT)
		check(view.visible and view.face == cards[(first + i) % cards.size()], "right, %d times " % i + what)
	for i in range(1, first + 2):
		await key(KEY_LEFT)
		check(view.visible and view.face == cards[posmod(first - i, cards.size())], "left, %d times " % i + what)
	await key(KEY_UP)
	check(not view.visible, "other arrows close it " + what)


func _init() -> void:
	_run()


## Wins the game that is being played after a number of moves, and looks at the high scores.
func check_win(board: Node, moves: int, place: int, what: String) -> void:
	var list: Control = board.high_scores
	var suits: int = board.game.suit_count
	for i in 8:
		var run := []
		for rank in range(13, 0, -1):
			run.append({"id": i * 13 + 13 - rank, "suit": 0, "rank": rank, "up": true})
		board.game.completed.append(run)
	board.game.columns = [[], [], [], [], [], [], [], [], [], []]
	board.game.stock = []
	board.game.moves = moves
	board._refresh(false)
	board._check_end()
	check(board.win.visible and board.win_place == place, "a win takes place %d" % place + what)
	check(("New high score" in board.win_text.text) == (place == 0), "the win is announced" + what)
	board._check_end()
	check(board.scores.lists[suits].count([1300 - moves, moves]) == (1 if place >= 0 else 0), "a win counts once" + what)
	await process_frame
	check(Rect2(Vector2.ZERO, list.size).encloses(board.win_box.get_global_rect()), "win message on screen" + what)
	await press(board.win_box.get_child(3))
	check(list.visible and list.latest == Vector2i(suits, place), "high scores after a win" + what)
	await press(list.back)
	check(not list.visible and board.win.visible, "back to the win" + what)


## Makes the last move there is, then tries every way on from the message that no moves are left.
func check_stuck(board: Node, what: String) -> void:
	var menu: Control = board.main_menu
	var suits: int = board.game.suit_count
	var kings := []
	for c in 10:
		kings.append([{"id": c, "suit": 0, "rank": 13, "up": true}])
	kings[0].append({"id": 10, "suit": 0, "rank": 5, "up": true})
	kings[1].append({"id": 11, "suit": 0, "rank": 2, "up": true})
	kings[2].append({"id": 12, "suit": 0, "rank": 1, "up": true})
	kings[1][0].rank = 9
	board.game.columns = kings
	board.game.stock = []
	board.game.history = []
	board._refresh(false)
	board._check_end()
	check(not board.stuck.visible, "no message while a move is left" + what)
	var at: Vector2 = board._column_positions(2)[1] + board.card / 2.0
	await touch(at, true)
	await touch(at, false)
	check(board.game.columns[1].size() == 3 and board.stuck.visible and not board.win.visible, "the last move brings up the message" + what)
	check("Score %d in %d moves" % [board.game.score(), board.game.moves] in board.stuck_text.text, "the message gives the score" + what)
	await process_frame
	check(Rect2(Vector2.ZERO, menu.size).encloses(board.stuck_box.get_global_rect()), "no moves message on screen" + what)
	await point(at)
	await key(KEY_TAB)
	check(not board.inspector.visible, "no card on the no moves message" + what)
	await press(board.stuck_box.get_child(4))
	check(menu.visible and menu.resume.visible, "main menu from the no moves message" + what)
	await press(menu.resume)
	check(not menu.visible and board.stuck.visible, "keep playing goes back to the no moves message" + what)
	board.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(menu.visible and menu.resume.visible, "Back leaves the no moves message" + what)
	await press(menu.resume)
	await press(board.stuck_box.get_child(2))
	check(not board.stuck.visible and board.playing and board.game.columns[2].size() == 2, "undo takes the last move back" + what)
	board.game.move(2, 1, 1)
	board._check_end()
	check(board.stuck.visible, "the message comes again" + what)
	await press(board.stuck_box.get_child(3))
	check(not board.stuck.visible and board.playing and board.game.moves == 0 and board.game.suit_count == suits, "new game from the no moves message" + what)


func _run() -> void:
	Scores.path = "user://test_scores_%d.cfg" % OS.get_process_id()  # Leaves the player's scores alone.
	var board: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(board)
	await process_frame
	var menu: Control = board.main_menu
	var cards: Control = board.collection
	var only := OS.get_cmdline_user_args()
	var rounds := 0
	for round in SIZES.size() * 2:  # Once with a mouse, then as on a phone with a notch.
		if only and str(round % SIZES.size()) not in only:
			continue
		rounds += 1
		var size: Vector2i = SIZES[round % SIZES.size()]
		if round >= SIZES.size() and not board.touch:
			board.free()
			Input.emulate_touch_from_mouse = true  # Makes Godot report a touch screen.
			Screen.notch = Vector4(0.0, 0.05, 0.0, 0.03)
			board = load("res://scenes/main.tscn").instantiate()
			root.size = size + Vector2i.ONE
			root.add_child(board)
			menu = board.main_menu
			cards = board.collection
			check(board.touch, "touch screen")
			check(board.scores.lists[4].size() == 5, "high scores are kept")
		root.size = size
		await process_frame
		await process_frame
		var at := " at %s%s" % [size, " (touch)" if board.touch else ""]
		var screen := Rect2(Vector2.ZERO, menu.size)
		check(is_equal_approx(menu.size.x / menu.size.y, float(size.x) / size.y), "menu fills the screen" + at)
		board.playing = false
		menu.open(false)
		check(not menu.resume.visible, "nothing to keep playing" + at)
		for suits: int in [1, 2, 4]:
			menu.open(board.playing)
			check(screen.encloses(menu.levels[suits].get_global_rect()), "level button on screen" + at)
			await press(menu.levels[suits])
			check(not menu.visible and board.game.suit_count == suits, "start with %d suits" % suits + at)
		check(board.small == (size.x < 800), "large numbers on small cards only" + at)
		for data: Dictionary in board.game.columns[0]:
			check(board.tags[data.id].visible == (board.small and data.up), "large number on face-up cards only" + at)
		var pile: Array = board.game.columns[3]
		var spots: Array = board._column_positions(3)
		await point(spots[-1] + board.card / 2.0)
		await check_inspector(board, board.faces[pile[-1].suit][pile[-1].rank - 1], "on the table" + at)
		var up := []
		for column: Array in board.game.columns:
			for data: Dictionary in column:
				if data.up:
					up.append(board.faces[data.suit][data.rank - 1])
		await check_cycle(board, up, 3, "on the table" + at)
		var note: Rect2 = board.note
		var text := Screen.FONT.get_string_size(board.NOTE, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * board.ui))
		check(screen.encloses(note) and note.end.y <= screen.size.y * (1.0 - Screen.notch.w) + 1.0, "note on screen" + at)
		check(text.x <= note.size.x, "note fits the width" + at)
		check(board.stock_pos.y + board.card.y <= note.position.y + 1.0 and board.bottom <= note.position.y + 1.0, "cards stay above the note" + at)
		check(board.bar.position.y >= board.get_viewport_rect().size.y * Screen.notch.y, "bar below the notch" + at)
		await check_hold(board, spots[-1] + board.card / 2.0, up, 3, at)
		check(board.game.moves == 0, "holding and swiping moves no card" + at)
		await check_mixed(board, at)
		await point(spots[-1] + board.card / 2.0)
		await key(KEY_TAB)
		await press(board.bar.get_child(0))
		check(not board.inspector.visible and not menu.visible, "a click only closes the card" + at)
		await point(spots[0] + Vector2(board.card.x / 2.0, 2.0))
		await key(KEY_TAB)
		check(not board.inspector.visible, "face-down cards stay hidden" + at)
		await press(board.bar.get_child(0))
		await key(KEY_TAB)
		check(not board.inspector.visible, "no card on the main menu" + at)
		check(menu.visible and menu.resume.visible, "menu during a game" + at)
		check(screen.encloses(menu.resume.get_global_rect()), "keep playing on screen" + at)
		check(screen.encloses(menu.collection.get_global_rect()), "collection button on screen" + at)
		var spaces: Array[Rect2] = [menu.resume.get_global_rect(), menu.scores.get_global_rect(), menu.collection.get_global_rect()]
		for suits: int in menu.levels:
			spaces.append(menu.levels[suits].get_global_rect())
		for i in spaces.size():
			for j in i:
				check(not spaces[i].intersects(spaces[j]), "buttons apart" + at)
		var list: Control = board.high_scores
		await press(menu.scores)
		check(list.visible and list.latest.y == -1, "high scores open" + at)
		var letters: int = list.font_size()
		for suits: int in list.boxes:
			var box: Rect2 = list.boxes[suits]
			check(screen.encloses(box) and box.position.y >= list.note.end.y and box.position.y >= list.back.get_global_rect().end.y, "score lists on screen" + at)
			check(Screen.FONT.get_string_size(list.LEVELS[suits], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x <= box.size.x * 0.95, "difficulty fits its box" + at)
			check(letters * 1.7 + Screen.FONT.get_string_size("1234  1234 moves", HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x <= box.size.x * 0.86, "scores fit their box" + at)
		await key(KEY_TAB)
		check(not board.inspector.visible, "no card on the high scores" + at)
		await press(list.back)
		check(not list.visible and menu.visible, "back from the high scores" + at)
		await press(menu.collection)
		check(cards.visible, "collection opens" + at)
		check(Screen.FONT.get_string_size(cards.NOTE, HORIZONTAL_ALIGNMENT_LEFT, -1, cards.note_size).x <= cards.note.size.x, "collection note fits the width" + at)
		check(cards.filters.get_global_rect().end.y <= cards.note.position.y and cards.note.end.y <= cards.scroll.global_position.y, "collection note clear of filters and cards" + at)
		for i in range(4, -1, -1):
			var button: Control = cards.filters.get_child(i)
			check(screen.encloses(button.get_global_rect()), "filter on screen" + at)
			await press(button)
			await process_frame
			var shown := 0
			for grid: Control in cards.grids:
				shown += grid.get_child_count() if grid.is_visible_in_tree() else 0
			check(cards.suit == i - 1 and shown == (52 if i == 0 else 13), "filter %d" % i + at)
			check(cards.list.size.x <= cards.scroll.size.x, "cards fit the width" + at)
		await point(cards.grids[0].get_child(1).get_global_rect().get_center())
		await check_inspector(board, board.faces[0][1], "in the collection" + at)
		check(cards.visible, "the collection stays open" + at)
		await check_cycle(board, board.faces[0] + board.faces[1] + board.faces[2] + board.faces[3], 1, "in the collection" + at)
		var third: Control = cards.grids[0].get_child(2)
		await press(third)
		check(board.inspector.visible and board.inspector.face == board.faces[0][2], "a click opens the card" + at)
		await key(KEY_RIGHT)
		check(board.inspector.face == board.faces[0][3], "right after a click" + at)
		await press(third)
		check(not board.inspector.visible and cards.visible, "a second click closes it" + at)
		await press(third, Vector2(0, third.size.y * 0.3))
		check(not board.inspector.visible, "dragging does not open a card" + at)
		await press(cards.filters.get_child(4))
		await process_frame
		await point(cards.grids[3].get_child(2).get_global_rect().get_center())
		await check_cycle(board, board.faces[3], 2, "in one suit" + at)
		cards.show_suit(-1)
		await process_frame
		var bar: ScrollContainer = cards.scroll
		if board.touch:
			var from := bar.get_global_rect().get_center()
			await touch(from, true)
			await finger(true)
			for i in range(1, 8):  # A finger sends both of these: the list scrolls on the second.
				await point(from - Vector2(0, i * 0.04 * cards.size.y))
				var drag := InputEventScreenDrag.new()
				drag.position = last
				drag.relative = root.get_final_transform().basis_xform(Vector2(0, -0.04 * cards.size.y))
				root.push_input(drag)
				await process_frame
			await touch(from - Vector2(0, 0.28 * cards.size.y), false)
			await finger(false)
			check(bar.scroll_vertical > 0 and not board.inspector.visible, "a finger scrolls the cards" + at)
			for button: Control in cards.filters.get_children():
				check(button.size.y * 400.0 / minf(cards.size.x, cards.size.y) >= 28.0, "filters large enough for a finger" + at)
			board.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(not cards.visible and menu.visible, "Back leaves the collection" + at)
			menu.hide()
			board.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(menu.visible and menu.resume.visible, "Back leaves the table" + at)
			board.high_scores.open()
			board.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(not board.high_scores.visible and menu.visible, "Back leaves the high scores" + at)
			cards.show()
		await press(cards.back)
		check(not cards.visible and menu.visible, "back to the menu" + at)
		await press(menu.resume)
		check(not menu.visible and board.game.suit_count == 4, "keep playing" + at)
		await check_stuck(board, at)
		board.scores.lists[4] = []
		var tries := {200: 0, 150: 0, 180: 1, 210: 3, 220: 4, 300: -1}
		for moves: int in tries:
			await check_win(board, moves, tries[moves], at)
			await press(board.win_box.get_child(2))
			check(board.playing and not board.win.visible, "play again" + at)
	DirAccess.remove_absolute(Scores.path)
	check(rounds == (only.size() if only else SIZES.size()) * 2, "every shape was tried")
	print("Screen tests: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	quit(failures)
