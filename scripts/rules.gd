extends RefCounted
## Jacobs Ladder rules (Spider Solitaire with ranks 1-13). No visuals in here.
## A card is {id, suit, rank, up}. The last card in an array is the top one.

const SUITS: Array[String] = ["olivebranch", "pomegranate", "cross", "crown"]
const COLUMNS := 10

var suit_count := 1
var columns: Array = []
var stock: Array = []
var completed: Array = []  ## Finished runs, each an array of 13 cards.
var moves := 0
var history: Array = []


func new_game(suits: int, game_seed: int = -1) -> void:
	suit_count = suits
	columns = []
	completed = []
	history = []
	moves = 0
	stock = []
	for i in 104:
		stock.append({"id": i, "suit": (i / 13) % suits, "rank": i % 13 + 1, "up": false})
	var rng := RandomNumberGenerator.new()
	if game_seed >= 0:
		rng.seed = game_seed
	else:
		rng.randomize()
	for i in range(103, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Dictionary = stock[i]
		stock[i] = stock[j]
		stock[j] = swap
	for c in COLUMNS:
		columns.append([])
	for i in 54:
		columns[i % COLUMNS].append(stock.pop_back())
	for col: Array in columns:
		col[-1].up = true


func score() -> int:
	return 500 - moves + 100 * completed.size()


func is_won() -> bool:
	return completed.size() == 8


## True if the cards from index down are face up, in suit and descending by one.
func can_lift(col: int, index: int) -> bool:
	var pile: Array = columns[col]
	if index < 0 or index >= pile.size() or not pile[index].up:
		return false
	for i in range(index, pile.size() - 1):
		if pile[i].suit != pile[i + 1].suit or pile[i].rank != pile[i + 1].rank + 1:
			return false
	return true


## True if the cards from index down are in order, and only their different suits keep them from being lifted.
func is_mixed_run(col: int, index: int) -> bool:
	var pile: Array = columns[col]
	if index < 0 or index >= pile.size() or not pile[index].up:
		return false
	for i in range(index, pile.size() - 1):
		if pile[i].rank != pile[i + 1].rank + 1:
			return false
	return not can_lift(col, index)


func can_move(from: int, index: int, to: int) -> bool:
	if from == to or not can_lift(from, index):
		return false
	return columns[to].is_empty() or columns[to][-1].rank == columns[from][index].rank + 1


func move(from: int, index: int, to: int) -> bool:
	if not can_move(from, index, to):
		return false
	_remember()
	moves += 1
	columns[to].append_array(columns[from].slice(index))
	columns[from].resize(index)
	_settle(from)
	_settle(to)
	return true


## Best destination for a tapped card: same suit, then any suit, then empty. -1 if none.
func best_target(from: int, index: int) -> int:
	var best := -1
	var best_value := 0
	for to in COLUMNS:
		if not can_move(from, index, to):
			continue
		var value := 1
		if not columns[to].is_empty():
			value = 3 if columns[to][-1].suit == columns[from][index].suit else 2
		elif index == 0:
			continue  # Moving a whole column to an empty one achieves nothing.
		if value > best_value:
			best_value = value
			best = to
	return best


func has_empty_column() -> bool:
	return columns.any(func(c: Array) -> bool: return c.is_empty())


func can_deal() -> bool:
	return not stock.is_empty() and not has_empty_column()


func deal() -> bool:
	if not can_deal():
		return false
	_remember()
	moves += 1
	for col: Array in columns:
		var card: Dictionary = stock.pop_back()
		card.up = true
		col.append(card)
	for c in COLUMNS:
		_settle(c)
	return true


## True if nothing is left to do but undo: no deal, and no card that can go anywhere useful.
func is_stuck() -> bool:
	return not is_won() and hints().is_empty()


## Everything that can be done, best first, each as {from, index, to, gain}. Dealing has -1 for from: it
## comes after the moves that gain something, but before those that only shift cards about.
func hints() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for from in COLUMNS:
		for index in columns[from].size():
			var to := best_target(from, index)
			if to >= 0:
				found.append({"from": from, "index": index, "to": to, "gain": _gain(from, index, to)})
	if can_deal():
		found.append({"from": -1, "index": -1, "to": -1, "gain": 0.5})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.gain != b.gain:
			return a.gain > b.gain
		return a.index < b.index if a.from == b.from else a.from < b.from)
	return found


## How much better the cards lie after a move. Zero or less means that it achieves nothing by itself.
func _gain(from: int, index: int, to: int) -> float:
	var pile: Array = columns[from]
	var gain := 0.0
	if columns[to].is_empty():
		gain -= 3.0  # Empty columns are worth keeping.
	else:
		gain += _bond(columns[to][-1], pile[index])
	if index == 0:
		gain += 3.0  # Empties a column.
	elif not pile[index - 1].up:
		gain += 3.0  # Turns a card over.
	else:
		gain -= _bond(pile[index - 1], pile[index])
	return gain


## How well a card lies on another one: in order and in suit, only in order, or neither.
func _bond(under: Dictionary, card: Dictionary) -> float:
	if under.rank != card.rank + 1:
		return 0.0
	return 4.0 if under.suit == card.suit else 2.0


func undo() -> bool:
	if history.is_empty():
		return false
	var state: Dictionary = history.pop_back()
	columns = state.columns
	stock = state.stock
	completed = state.completed
	moves += 1  # An undo costs a point too.
	return true


func _remember() -> void:
	history.append({
		"columns": columns.duplicate(true),
		"stock": stock.duplicate(true),
		"completed": completed.duplicate(true),
	})


## Removes a finished 13-to-1 run, then turns over a newly exposed card.
func _settle(c: int) -> void:
	var pile: Array = columns[c]
	var start := pile.size() - 13
	if start >= 0 and pile[start].rank == 13 and can_lift(c, start):
		completed.append(pile.slice(start))
		pile.resize(start)
	if not pile.is_empty():
		pile[-1].up = true
