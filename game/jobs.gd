extends RefCounted

const SCRAPS = [
	["cream", "scrap_cream", "Cream scrap"], ["rose", "scrap_rose", "Rose scrap"],
	["blue", "scrap_blue", "Blue scrap"], ["green", "scrap_green", "Green scrap"],
]
const LINERS = SCRAPS + [
	["kraft", "liner_kraft", "Kraft scrap"], ["lilac", "liner_lilac", "Lilac scrap"],
]
const STAMPS = [
	["fir","stamp_fir","Fir stamp"], ["moon","stamp_moon","Moon stamp"],
	["berry","stamp_berry","Berry stamp"],
]
const MAIL_ADDRESSES = {
	"campus":["Baker Hall","Doherty Hall","Gates Center","Hunt Library","Wean Hall","Morewood Gardens"],
	"local":["Squirrel Hill","Shadyside","Oakland","Bloomfield","South Side","Lawrenceville"],
	"home":["Dad · Ohio","Nana · Vermont","Aunt Mei · California","Uncle Luis · Texas","Grandpa · Maine","Cousin Jo · Illinois"],
}
const BOOKS = [
	["atlas","Atlas"],["guide","Field guide"],["paperback","Paperback"],
	["lexicon","Dictionary"],["ledger","Ledger"],["notes","Notebook"],
]
const BOOK_COVERS = [
	["book_blue","blue"],["book_green","green"],["book_red","red"],
	["book_gold","gold"],["book_cream","cream"],["book_rose","rose"],
]
const MITTENS = [
	["berry","mitten_berry","Berry"],["green","mitten_green","Green"],
	["cream","mitten_cream","Cream"],["navy","mitten_navy","Navy"],
]
const SNACKS = [
	["croissant","croissant","Croissant"],["pretzel","pretzel","Pretzel"],
	["juice","juice","Juice carton"],["apple","apple","Apple"],
	["chocolate","chocolate","Chocolate"],
]


static func stage(prompt: String, scene: String, items: Array, slots: Array, ordered := false) -> Dictionary:
	return {"prompt": prompt, "scene": scene, "items": items, "slots": slots, "ordered": ordered}


static func craft(kind: String) -> Dictionary:
	var setup := stage("","craft",[],[])
	setup.kind = kind
	return setup


static func fold(prompt: String, paper: String, prop_name := "") -> Dictionary:
	var setup := stage(prompt,"fold",[],[["left"],["right"],["up"],["down"]])
	setup.paper = paper
	setup.prop_name = prop_name
	return setup


static func shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size()-1,0,-1):
		var other := rng.randi_range(0,i)
		var item: Variant = items[i]
		items[i] = items[other]
		items[other] = item


static func stages(id: String, run_seed := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed ^ id.hash()
	var result: Array
	match id:
		"books":
			result = []
			var titles := BOOKS.duplicate()
			var covers := BOOK_COVERS.duplicate()
			shuffle(titles,rng)
			shuffle(covers,rng)
			var catalog: Array = []
			for i in range(titles.size()):
				catalog.append([titles[i][0],covers[i][0],titles[i][1],covers[i][1]])
			for target: Array in catalog.slice(0,3):
				var shelf := catalog.filter(func(book): return book[0] != target[0])
				shuffle(shelf,rng)
				result.append(stage("Find the %s with the %s cover for the returns tray." % [String(target[2]).to_lower(),target[3]],
					"books", [target]+shelf.slice(0,3), [["bag","Return tray",[target[0]]]]))
				result[-1].wrong = "Check the requested title and the cover color."
		"snacks":
			var menu := SNACKS.slice(1)
			shuffle(menu,rng)
			menu.push_front(SNACKS[0])
			var slots: Array = []
			var names: Array[String] = []
			for snack: Array in menu.slice(0,3):
				names.append(snack[2])
				slots.append([snack[0],snack[2]])
			var order := stage("Pack the croissant and the rest of today’s order: %s." % ", ".join(names.slice(1)), "tin", menu, slots)
			var allowed: Array = slots.map(func(slot: Array): return slot[0])
			for slot: Array in slots:
				slot[1] = ""
				slot.append(allowed)
			order.wrong = "That snack isn’t on today’s list. There’s room for three."
			result = [order]
		"lining":
			var pieces := LINERS.duplicate()
			shuffle(pieces,rng)
			pieces.resize(4)
			var slots: Array = []
			for i in range(pieces.size()):
				var piece: Array = pieces[i]
				slots.append(["corner%d" % i, piece[2], [piece[0]]])
			result = [stage("Fit all four scraps together along their torn edges.", "lining", pieces, slots)]
			result[0].wrong = "Check the torn edge where the papers meet."
		"postcard":
			var stamp: Array = STAMPS[("winter-postage/%d" % run_seed).hash() % STAMPS.size()]
			var recipients: Array = MAIL_ADDRESSES["home"]
			var recipient: String = recipients[rng.randi_range(0,recipients.size()-1)]
			result = [stage("Address the envelope to %s. Then put the %s in the top corner." % [
				recipient,String(stamp[2]).to_lower()], "postcard",
				[["address","address_label",recipient]] + STAMPS,
				[["address","Address"],["stamp","Top corner",[stamp[0]]]], true)]
			result[0].wrong = "Look for the stamp design named in this envelope’s instructions."
		"sort_mail":
			var letters: Array = []
			var colors := ["mail_blue","mail_rose","mail_gold"]
			shuffle(colors,rng)
			for category: String in MAIL_ADDRESSES:
				var addresses: Array = MAIL_ADDRESSES[category]
				letters.append([category,colors.pop_back(),addresses[rng.randi_range(0,addresses.size()-1)]])
			result = [stage("Sort by destination. Campus buildings, Pittsburgh neighborhoods, and out-of-state mail each have a tray.",
				"mail_trays",letters,[["local","Pittsburgh"],["campus","Campus"],["home","Out of state"]])]

		"mittens":
			var pairs := MITTENS.duplicate()
			shuffle(pairs,rng)
			var loose: Array = []
			var slots: Array = []
			for i in range(pairs.size()):
				var pair: Array = pairs[i]
				var on_right := i * 2 < pairs.size()
				var model: String = pair[1]
				loose.append([pair[0],model if on_right else model+"_mate",pair[2]])
				slots.append([pair[0],"",[pair[0]],model+"_mate" if on_right else model])
			shuffle(slots,rng)
			result = [stage("Match each knit pattern. Set each mitten beside its opposite hand with the thumbs facing.", "mittens", loose, slots)]
		_:
			result = base_stages(id)
	if id == "gifts":
		var paper := SCRAPS.duplicate()
		shuffle(paper,rng)
		result.push_front(fold("Book · Fold the four paper flaps around the book.",paper[0][0],"book_red"))
	for step: Dictionary in result:
		shuffle(step.items,rng)
		if step.scene in ["mail_trays","tin"]:
			shuffle(step.slots,rng)
	return result


static func base_stages(id: String) -> Array:
	match id:
		"box":
			return [
				fold("Raise all four sides along the scored folds.","kraft"),
				craft("tape"),
			]
		"laptop":
			return [
				craft("wind"),
				stage("Slip the laptop into the padded sleeve. Keep the wound cord in the side pocket.", "sleeve",
					[["laptop","laptop","Laptop"],["coil","coil","Coiled charger"],
					 ["guide","book_blue","Library atlas"]], [["laptop","Main pocket"],["coil","Cord pocket"]]),
			]
		"tea":
			return [
				stage("Set the mug down on its coaster.", "coaster", [["mug","tea_cup","Porcelain cup"]], [["mug","Coaster"]]),
				craft("pour"),
				stage("Close the full thermos.", "thermos", [["cap","tea_flask_cap","Threaded cap"]], [["cap","Bottle neck"]]),
			]
		"gifts":
			return [
				fold("Scarf · Fold the four sides around the scarf.","rose","scarf"),
				craft("ribbon"),
				fold("Ceramic house · Fold the four sides of the empty box.","green"),
				stage("Drag the tissue into the box, then the house, then the lid.", "gift_box",
					[["pad","parcel_tissue","Crumpled tissue"],["house","house","Ceramic house"],["lid","gift","Gift lid"]],
					[["pad","1. Tissue"],["house","2. House"],["lid","3. Lid"]], true),
			]
		"ornament":
			return [craft("gild"),craft("paint_ball")]
		"crates":
			return [stage("Set the matching crate inside each rim. Start with the wider crate.", "nest",
				[["small","crate_small","Small crate"],["medium","crate_medium","Medium crate"]],
				[["medium","Inside the large crate"],["small","Inside the medium crate"]], true)]
		"blanket":
			return [craft("roll")]

		"parcel":
			return [
				fold("Raise the four sides of the flat parcel carton.","kraft"),
				stage("Drag the tissue into the carton first, then put the holiday card on top.", "parcel",
					[["pad","parcel_tissue","Crumpled tissue"],["letter","mail_rose","Holiday card"]],
					[["pad","1. Tissue"],["letter","2. Holiday card"]], true),
				craft("tape"),
			]
		"winter_bag":
			return [
				stage("Lay the scarf in the long sleeve and tuck the beanie into the side pocket.", "satchel",
					[["scarf","scarf","Folded scarf"],["beanie","beanie","Beanie"],
					 ["mitt","mitten_berry","Spare mitten"],["mug","mug","Library mug"]],
					[["scarf","Long pocket"],["beanie","Side pocket"]]),
			]
		"lantern":
			return [
				stage("Match the gold positive ends to the brass contacts.", "batteries",
					[["one","battery","Battery"],["two","battery","Battery"]],
					[["left","Left bay",["one","two"]],["right","Right bay",["one","two"]]]),
				stage("Click the lantern to test the light.", "lantern_test", [], []),
			]
		"pages":
			return [stage("Stack the printout in order, starting with page 1.", "pages",
				[["2","paper","Page 2"],["3","paper","Page 3"],["1","paper","Page 1"]],
				[["1","First sheet"],["2","Second sheet"],["3","Third sheet"]], true),
				craft("staple")]
		"jam":
			return [craft("unjam")]
	return []
