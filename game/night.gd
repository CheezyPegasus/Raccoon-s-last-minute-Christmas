extends RefCounted

const ROOMS = [
	["A", "Usual room", "Pack up the study", ["box", "laptop"]],
	["B", "Corner study", "Recover the library stash", ["books"]],
	["C", "Snack room", "Get ready for the road", ["snacks", "tea"]],
	["D", "Whiteboard room", "Finish the homework", ["homework"]],
	["E", "Gift room", "Pack the Christmas gifts", ["gifts", "ornament"]],
	["F", "Group room", "Prepare the cove kit", ["crates", "lining", "blanket"]],
	["G", "Mail room", "Send the holiday mail", ["postcard", "sort_mail", "parcel"]],
	["H", "Coat room", "Bundle up for the walk home", ["mittens", "winter_bag", "lantern"]],
]
const TASKS = {
	"box": "Fold the moving box", "laptop": "Pack the laptop and charger",
	"books": "Recover the marked books", "snacks": "Pack the snack tin",
	"tea": "Make tea for the road", "paws": "Clean the raccoon's paws",
	"homework": "Finish the worksheet",
	"gifts": "Wrap three gifts", "ornament": "Make a tree ornament",
	"crates": "Nest the crates", "lining": "Line the small crate",
	"blanket": "Roll and tie the blanket", "star": "Find the Christmas star",
	"pages": "Stack the worksheet pages", "jam": "Free the jammed sheet",
	"postcard": "Address and stamp a card", "sort_mail": "Sort the outgoing mail",
	"parcel": "Pad and seal the parcel", "mittens": "Match the mitten pairs",
	"winter_bag": "Pack the scarf and beanie", "lantern": "Load and test the lantern"
}
const STAR_SPOT_COUNT := 3

var rules: Dictionary
var dialogue: Array
var worksheet: Dictionary
var run_seed: int
var clock := 0.0
var open_rooms: Dictionary = {}
var available_at: Dictionary
var closed_since: Dictionary
var progress: Dictionary = {}
var finished: Dictionary = {}
var star_room: String
var star_spot: int
var has_star := false
var layout_rng := RandomNumberGenerator.new()
var dialogue_rng := RandomNumberGenerator.new()
var star_rng := RandomNumberGenerator.new()
var last_line := ""
var sheet: Dictionary
var printer := "waiting"
var printer_at := INF


func _init(the_seed: int, bank: Dictionary) -> void:
	run_seed = the_seed
	layout_rng.seed = the_seed ^ 0x41a23d73
	dialogue_rng.seed = the_seed ^ 0x93ab2943
	star_rng.seed = the_seed ^ 0xb76cde01
	rules = bank.rules.duplicate()
	if int(rules.open_min) == 22 and int(rules.open_max) == 39:
		rules.open_min = 28
	dialogue = bank.dialogue
	worksheet = bank.worksheet if bank.has("worksheet") else bank.worksheets[the_seed % bank.worksheets.size()]
	star_room = ROOMS[star_rng.randi_range(0, ROOMS.size() - 1)][0]
	star_spot = star_rng.randi_range(0, STAR_SPOT_COUNT - 1)
	available_at = {"A": layout_rng.randi_range(int(rules.open_min), int(rules.open_min) + 3),
		"F": layout_rng.randi_range(int(rules.open_max) - 3, int(rules.open_max))}
	for room: Array in ROOMS:
		open_rooms[room[0]] = available_at.has(room[0])
		closed_since[room[0]] = -layout_rng.randi_range(1, 15)
	sheet = {"part": 0, "entries": {}, "graph": {}, "checked": {}}


func bookings(delta: float) -> Array[String]:
	clock += delta
	var taken: Array[String] = []
	while true:
		var next := ""
		var next_at := INF
		for id: String in available_at:
			if float(available_at[id]) <= clock and float(available_at[id]) < next_at:
				next = id
				next_at = float(available_at[id])
		if next.is_empty():
			break
		var candidates: Array = open_rooms.keys().filter(func(id): return not open_rooms[id])
		candidates.sort_custom(func(a, b): return closed_since[a] < closed_since[b])
		var threshold: float = float(closed_since[candidates[0]]) + 7
		candidates = candidates.filter(func(id): return closed_since[id] <= threshold)
		var released: String = candidates[layout_rng.randi_range(0, candidates.size() - 1)]
		open_rooms[next] = false
		open_rooms[released] = true
		available_at.erase(next)
		available_at[released] = next_at + layout_rng.randi_range(int(rules.open_min), int(rules.open_max))
		closed_since[next] = next_at
		taken.append(next)
	return taken


func next_line() -> String:
	var lines := dialogue.filter(func(value): return value != last_line)
	if lines.is_empty():
		lines = dialogue
	if lines.is_empty():
		return "Sorry, buddy. We reserved this room."
	last_line = str(lines[dialogue_rng.randi_range(0, lines.size() - 1)])
	return last_line


func state(id: String) -> Dictionary:
	if not progress.has(id):
		progress[id] = {"step": 0, "placed": {}}
	return progress[id]


func checkpoint() -> Dictionary:
	return {"seed":run_seed,"rules":rules,"dialogue":dialogue,"worksheet":worksheet,
		"clock":clock,"open":open_rooms,"availability":available_at,"closed_since":closed_since,
		"progress":progress,"finished":finished,"sheet":sheet,"printer":printer,
		"printer_at":printer_at,"star":has_star,"last_line":last_line,
		"layout_state":layout_rng.state,"dialogue_state":dialogue_rng.state}


func restore(snapshot: Dictionary) -> void:
	clock = snapshot.clock
	open_rooms = snapshot.open
	available_at = snapshot.availability
	closed_since = snapshot.closed_since
	progress = snapshot.progress
	finished = snapshot.finished
	sheet = snapshot.sheet
	printer = snapshot.printer
	printer_at = snapshot.printer_at
	has_star = snapshot.star
	last_line = snapshot.last_line
	layout_rng.state = snapshot.layout_state
	dialogue_rng.state = snapshot.dialogue_state


func room_progress(id: String) -> int:
	var row: Array = ROOMS[id.unicode_at(0) - 65]
	return row[3].filter(func(task): return finished.has(task)).size()


func room_count() -> int:
	var count := 0
	for row: Array in ROOMS:
		if room_progress(row[0]) == row[3].size():
			count += 1
	return count


func ending() -> String:
	if room_count() == ROOMS.size() and finished.has_all(["paws","printout"]):
		return "full"
	return ""
