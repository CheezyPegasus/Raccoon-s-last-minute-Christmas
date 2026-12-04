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
const MAX_NIGHT_SECONDS := 330
const MAX_OCCUPIED_SECONDS := 36.0
const VISIT_EARLY_SECONDS := 3
const VISIT_LATE_SECONDS := 1
# Tighter tasks get less spare time. D gets a longer window for the worksheet.
const VISIT_SECONDS := {"D":59.0, "E":23.0, "A":26.0, "F":29.0,
	"H":32.0, "C":36.0, "G":36.0, "B":41.0}
const PACKED_ARRIVAL_SECONDS := 8.0

var rules: Dictionary
var dialogue: Array
var worksheet: Dictionary
var run_seed: int
var clock := 0.0
var open_rooms: Dictionary = {}
var available_at: Dictionary
var closed_since: Dictionary
var packed_bookings: Dictionary = {}
var progress: Dictionary = {}
var finished: Dictionary = {}
var star_room: String
var star_spot: int
var has_star := false
var evictions := 0
var layout_rng := RandomNumberGenerator.new()
var visit_rng := RandomNumberGenerator.new()
var dialogue_rng := RandomNumberGenerator.new()
var star_rng := RandomNumberGenerator.new()
var last_line := ""
var sheet: Dictionary
var printer := "waiting"
var printer_at := INF


func _init(the_seed: int, bank: Dictionary) -> void:
	run_seed = the_seed
	layout_rng.seed = the_seed ^ 0x41a23d73
	visit_rng.seed = the_seed ^ 0x520f1bcd
	dialogue_rng.seed = the_seed ^ 0x93ab2943
	star_rng.seed = the_seed ^ 0xb76cde01
	rules = bank.rules.duplicate()
	rules.duration = mini(int(rules.duration), MAX_NIGHT_SECONDS)
	# Update older default windows while preserving custom server settings.
	var old_window := Vector2i(int(rules.open_min), int(rules.open_max))
	if old_window in [Vector2i(22,32),Vector2i(22,39),Vector2i(28,39)]:
		rules.open_min = 18
		rules.open_max = 30
	dialogue = bank.dialogue
	worksheet = bank.worksheet if bank.has("worksheet") else bank.worksheets[the_seed % bank.worksheets.size()]
	star_room = ROOMS[star_rng.randi_range(0, ROOMS.size() - 1)][0]
	star_spot = star_rng.randi_range(0, STAR_SPOT_COUNT - 1)
	available_at = {"A": layout_rng.randi_range(int(rules.open_min), int(rules.open_max)),
		"F": layout_rng.randi_range(int(rules.open_min), int(rules.open_max))}
	var occupied: Array[String] = []
	for row: Array in ROOMS:
		var id: String = row[0]
		open_rooms[id] = available_at.has(id)
		closed_since[id] = 0.0
		if not open_rooms[id]:
			occupied.append(id)
	# Start the existing reservations at different ages so their deadlines arrive in waves.
	for i in range(occupied.size()):
		var other := layout_rng.randi_range(i, occupied.size() - 1)
		var id := occupied[other]
		occupied[other] = occupied[i]
		occupied[i] = id
		closed_since[id] = -5.0 * i - layout_rng.randi_range(0,2)
	sheet = {"part": 0, "entries": {}, "graph": {}, "checked": {}}


func visit_window(room_id: String) -> float:
	return VISIT_SECONDS[room_id] + visit_rng.randi_range(-VISIT_EARLY_SECONDS, VISIT_LATE_SECONDS)


func bookings(delta: float, protected_room := "", protected_until := 0.0) -> Array[String]:
	var previous_clock := clock
	clock += delta
	var taken: Array[String] = []
	while true:
		var candidates := waiting_rooms()
		if candidates.is_empty():
			break
		var oldest: String = candidates[0]
		for id: String in candidates:
			if closed_since[id] < closed_since[oldest]:
				oldest = id
		var deadline: float = closed_since[oldest] + MAX_OCCUPIED_SECONDS
		var next := ""
		var next_at := INF
		var forced := ""
		var forced_at := INF
		var forced_due := INF
		for id: String in available_at:
			var protection := protected_until if id == protected_room else 0.0
			var due := maxf(available_at[id], protection)
			if due < next_at:
				next = id
				next_at = due
			# On a missed occupancy deadline, the oldest waiting room gets the next slot.
			var cutover := maxf(deadline, protection)
			if cutover < forced_at or (cutover == forced_at and due < forced_due):
				forced = id
				forced_at = cutover
				forced_due = due
		if forced_at <= next_at:
			next = forced
			next_at = forced_at
			candidates = [oldest]
		if next.is_empty() or next_at > clock:
			break
		next_at = maxf(next_at, previous_clock)
		open_rooms[next] = false
		available_at.erase(next)
		release_room(candidates, next_at)
		closed_since[next] = next_at
		taken.append(next)
	advance_packed_bookings(taken)
	return taken


func waiting_rooms() -> Array:
	return open_rooms.keys().filter(func(id): return not open_rooms[id] and not room_complete(id))


func release_room(candidates: Array, at: float) -> void:
	candidates.sort_custom(func(a, b): return closed_since[a] < closed_since[b])
	var threshold: float = float(closed_since[candidates[0]]) + 7
	candidates = candidates.filter(func(id): return closed_since[id] <= threshold)
	var released: String = candidates[layout_rng.randi_range(0, candidates.size() - 1)]
	open_rooms[released] = true
	available_at[released] = at + layout_rng.randi_range(int(rules.open_min), int(rules.open_max))


func advance_packed_bookings(arrivals: Array[String]) -> void:
	for id: String in packed_bookings:
		var booking: Dictionary = packed_bookings[id]
		if not booking.occupied and clock >= float(booking.at):
			booking.occupied = true
			arrivals.append(id)


func reconcile_rooms() -> void:
	var remaining := ROOMS.size() - room_count()
	var limit := 2 if remaining > 3 else mini(1, remaining)
	var open_count := 0
	for id: String in open_rooms:
		var complete := room_complete(id)
		if complete and not packed_bookings.has(id):
			packed_bookings[id] = {"occupied":false,"at":clock + PACKED_ARRIVAL_SECONDS}
		if complete or open_count >= limit:
			if open_rooms[id]:
				closed_since[id] = clock
			open_rooms[id] = false
			available_at.erase(id)
		open_count += int(open_rooms[id])
	while open_count < limit:
		release_room(waiting_rooms(), clock)
		open_count += 1


func mark_finished(task: String, room := "") -> void:
	finished[task] = true
	if open_rooms.has(room) and room_complete(room):
		reconcile_rooms()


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
		"packed_bookings":packed_bookings,
		"progress":progress,"finished":finished,"sheet":sheet,"printer":printer,
		"printer_at":printer_at,"star":has_star,"last_line":last_line,
		"star_room":star_room,"star_spot":star_spot,"evictions":evictions,
		"layout_state":layout_rng.state,"visit_state":visit_rng.state,"dialogue_state":dialogue_rng.state}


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
	star_room = snapshot.get("star_room", star_room)
	star_spot = snapshot.get("star_spot", star_spot)
	evictions = snapshot.get("evictions", 0)
	last_line = snapshot.last_line
	layout_rng.state = snapshot.layout_state
	visit_rng.state = snapshot.get("visit_state", visit_rng.state)
	packed_bookings = snapshot.get("packed_bookings",{})
	for booking: Dictionary in packed_bookings.values():
		if not booking.occupied:
			booking.at = minf(booking.at, clock + PACKED_ARRIVAL_SECONDS)
	dialogue_rng.state = snapshot.dialogue_state
	reconcile_rooms()


func room_progress(id: String) -> int:
	var row: Array = ROOMS[id.unicode_at(0) - 65]
	return row[3].filter(func(task): return finished.has(task)).size()


func room_complete(id: String) -> bool:
	return finished.has_all(ROOMS[id.unicode_at(0) - 65][3])


func next_room_task(id: String) -> String:
	for task: String in ROOMS[id.unicode_at(0) - 65][3]:
		if not finished.has(task):
			return task
	return ""


func room_occupied(id: String) -> bool:
	if room_complete(id):
		return packed_bookings.get(id,{}).get("occupied",false)
	return not open_rooms[id]


func can_enter(id: String) -> bool:
	return not room_complete(id) and not room_occupied(id)


func can_visit_station(id: String) -> bool:
	return can_enter(id) or can_search_star(id)


func can_search_star(id: String) -> bool:
	return not has_star and open_rooms.has(id) and room_complete(id)


func room_count() -> int:
	var count := 0
	for row: Array in ROOMS:
		if room_complete(row[0]):
			count += 1
	return count


func room_goal_met() -> bool:
	var star_credit := int(has_star and clock >= float(rules.duration))
	return room_count() + star_credit >= ROOMS.size()


func ending() -> String:
	if room_goal_met() and finished.has_all(["paws","printout"]):
		return "full"
	return ""
