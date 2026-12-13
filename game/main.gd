extends Node3D

const Night = preload("res://game/night.gd")
const Bench = preload("res://game/bench.gd")
const Visitor = preload("res://game/library_visitor.gd")
const RaccoonPlayer = preload("res://game/raccoon_player.gd")
const Jobs = preload("res://game/jobs.gd")
const Washing = preload("res://game/washing.gd")
const Bauble = preload("res://game/bauble.gd")
const TreeStar = preload("res://game/tree_star.gd")
const FestiveFrame = preload("res://game/festive_frame.gd")
const LightsOut = preload("res://game/lights_out.gd")
const SET = preload("res://assets/library.glb")
const PROPS = preload("res://assets/props.glb")
const FONT = preload("res://assets/alegreya.ttf")
const BOLD = preload("res://assets/alegreya-bold.ttf")
const DISPLAY = preload("res://assets/berkshire-swash.ttf")
const IVORY := Color("#fff0d4")
const MUTED := Color("#b9cab5")
const GOLD := Color("#edc375")
const GREEN := Color("#203a36")
const INK := Color("#17302f")
const ROSE := Color("#ac665d")
const MAIN_LOOK := Vector3(3.27, .33, 0)
const MAIN_ANGLE := Vector3(2.55, 26.0, 13.2)
const MAIN_ZOOM := 26.5
const ROOM_X := [-7.40, -.25, 6.90, 14.05]
const ROOM_ORDER := "ABCGDEFH"
const FRONT_DESK_X := -13.72
const SERV_X := 19.95
const SERVICES := ["S", "P", "X"]
const WALK_SPEED := 4.85
const CART_CLEARANCE := 2.95
const CARGO := {
	"box":["closed_parcel",.43], "laptop":["laptop",.47], "books":["book_green",.49],
	"snacks":["tin",.30], "tea":["tea_flask",.41], "homework":["paper",.39],
	"gifts":["gift",.45], "ornament":["finished_pinecone",.54], "crates":["crate_small",.45],
	"lining":["scrap_blue",.63], "blanket":["blanket",.39], "postcard":["mail_envelope",.45],
	"sort_mail":["mail_rose",.45], "parcel":["closed_parcel",.37], "mittens":["mitten_berry",.55],
	"winter_bag":["satchel",.36], "lantern":["lantern",.47], "paws":["sanitizer",.45],
	"printout":["paper",.50],
}
const CART_PARK_LINE := .74
const FRONT_CART_PARK_LINE := .74
# The floor clearance is physical, not a function of camera angle or bookings.
const HALL_LANE := 1.55
const FRONT_HALL_LANE := HALL_LANE
const ROOM_THRESHOLD := 2.42
const DOOR_HALF_WIDTH := .67
const PACKED_FRONT_STOP := .42
const VISITOR_ARRIVAL_TIME := .76
const SCUTTLE_TIME := .55
const SCUTTLE_SPEED := 8.5
const LIBRARIAN_SEAT := Vector3(FRONT_DESK_X + 1.27, .025, -3.76)
const LIBRARIAN_DESK := Vector3(FRONT_DESK_X + 1.33, .025, -3.37)
const RECEPTION_RUG := Rect2(FRONT_DESK_X - 1.67,-3.52,3.34,1.52)
const RECEPTION_RISE := .062

var player: RaccoonPlayer
var cart: Node3D
var cart_parked := ""
var cart_side := -1.0
var cargo: Node3D
var towing_grip: Node3D
var packed_nodes: Dictionary[String, Node3D] = {}
var camera: Camera3D
var lights_out: LightsOut
var bench: Node3D
var props: Node3D
var points := {}
var room_marks := {}
var room_buttons := {}
var mark_open: Material
var mark_busy: Material
const BODY_RADIUS := .31
const DESK_WIDTHS := [2.06,2.32,2.48,2.62,2.14,2.58,2.50,2.24]
const DESK_DEPTHS := [1.22,1.26,1.25,1.16,1.31,1.37,1.30,1.22]
var furniture: Array[Rect2] = []
var room_walls: Dictionary[String, Array] = {}
var room_door_glass: Dictionary[String, Dictionary] = {}
var room_roofs: Dictionary[String, Node3D] = {}
var room_doors: Dictionary[String, Node3D] = {}
var solid_rooms: Dictionary[String, bool] = {}
var guests: Dictionary = {}
var room_visitors: Dictionary[String, Visitor] = {}
var visitor_roster: Array[String] = []
var librarian: Visitor
var speaker: Visitor
var visitors_rng := RandomNumberGenerator.new()
var route: Array[Vector3] = []
var destination := ""
var room := ""
var station := ""
var active_task := ""
var scene := ""
var cinema := ""
var cinema_time := 0.0
var cinema_room := ""
var visit_room := ""
var visit_until := 0.0
var task_end_delay := 0.0
var step_remaining := .24
var task_reaction := ""
var task_reaction_time := 0.0
var scene_line := ""
var bank: Dictionary
var game
var started := false
var ended := false
var closing := false
var notice := ""
var notice_remaining := 0.0
var printer_rng := RandomNumberGenerator.new()
var server := ""
var requested_seed := -1
var loading := false
var scuttle_route := PackedVector3Array()
var scuttle_speed := 0.0
var overtime := 0.0
var star_searched: Dictionary = {}
var displayed_second := -1
var camera_look := MAIN_LOOK
var camera_offset := MAIN_ANGLE
var camera_zoom := MAIN_ZOOM
var help_card: Control

var ui: Control
var header: Control
var room_bar: Control
var cover: Control
var cover_panel: PanelContainer
var cover_card: VBoxContainer
var ending_art: TextureRect
var ending_art_frame: FestiveFrame
var ending_card_frame: FestiveFrame
var ending_star: TextureRect
var eviction_panel: PanelContainer
var eviction_label: Label
var desk: Control
var desk_content: VBoxContainer
var task_status: Label
var task_detail: Label
var task_progress: Label
var task_help: Control
var fold_controls: HBoxContainer
var fold_buttons: Dictionary[String, Button] = {}
var checkpoint_second := -1
var task_raccoon: TextureRect
var pop: PanelContainer
var pop_text: Label
var pop_pointer: Polygon2D
var clock_label: Label
var goal_label: Label
var toast: Label
var banner: Label
var reception_button: Button
var printer_button: Button
var exit_button: Button
var star_status: Label
var worksheet_inputs: Array[LineEdit] = []
var current_save := ""


func _ready() -> void:
	configure_input()
	bank = JSON.parse_string(FileAccess.get_file_as_string("res://game/bank.json"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and arg.substr(7).is_valid_int():
			requested_seed = clampi(int(arg.substr(7)), 0, 4294967295)
		elif arg.begins_with("--server="):
			server = arg.substr(9).trim_suffix("/")
	build_world()
	build_ui()
	show_cover()
	refresh_camera(1)
	get_viewport().size_changed.connect(layout_ui)


func configure_input() -> void:
	var map := {"left":[KEY_A,KEY_LEFT],"right":[KEY_D,KEY_RIGHT],
		"up":[KEY_W,KEY_UP],"down":[KEY_S,KEY_DOWN]}
	for id: String in map:
		if InputMap.has_action(id):
			continue
		InputMap.add_action(id)
		for key: int in map[id]:
			var event := InputEventKey.new()
			event.physical_keycode = key as Key
			InputMap.action_add_event(id,event)


func build_world() -> void:
	var library := SET.instantiate()
	add_child(library)
	props = PROPS.instantiate()
	var roof_glass := paint(Color("#777f87"),true)
	roof_glass.albedo_color.a = .35
	roof_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	roof_glass.render_priority = 2
	for row: Array in Night.ROOMS:
		var id: String = row[0]
		var index := ROOM_ORDER.find(id)
		points[id] = Vector3(ROOM_X[index%4],.0,-3.54 if index<4 else 3.54)
		var center: Vector3 = points[id]
		var depth := signf(center.z)
		var room_index := id.unicode_at(0)-65
		add_obstacle(Vector2(center.x,depth*(5.77 if depth < 0 else 5.63)),
			Vector2(DESK_WIDTHS[room_index],DESK_DEPTHS[room_index]))
		add_obstacle(Vector2(center.x-.86,depth*4.70),Vector2(.61,.59))
		add_obstacle(Vector2(center.x+(.72 if id != "F" else 1.12),depth*(4.70 if id != "F" else 4.94)),
			Vector2(.62,.58) if id != "F" else Vector2(.98,.65))
		if depth < 0:
			for side in [-1,1]:
				add_obstacle(Vector2(center.x+side*2.76,-6.89),Vector2(.78,.60))
		var walls: Array = []
		for wall: MeshInstance3D in library.get_node("Walls_" + id).get_children():
			walls.append([wall, translucent_wall(wall, .17), false])
		var hall_wall := library.get_node_or_null("HallWall_" + id)
		if hall_wall != null:
			for wall: MeshInstance3D in hall_wall.get_children():
				walls.append([wall, translucent_wall(wall, .26), true])
		room_walls[id] = walls
		room_roofs[id] = library.get_node("Roof_" + id)
		room_doors[id] = library.get_node("Door_" + id)
		if hall_wall != null:
			var glass_surfaces := {}
			for door: MeshInstance3D in room_doors[id].get_children():
				glass_surfaces[door] = translucent_wall(door, .31)
			room_door_glass[id] = glass_surfaces
		var pane := MeshInstance3D.new()
		var glass := PlaneMesh.new()
		glass.size = Vector2(6.90,5.38)
		pane.mesh = glass
		pane.material_override = roof_glass
		pane.position = Vector3(points[id].x,2.325,signf(points[id].z)*4.74)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room_roofs[id].add_child(pane)
	add_obstacle(Vector2(FRONT_DESK_X-.48,-4.63),Vector2(2.60,1.70))
	add_obstacle(Vector2(FRONT_DESK_X+1.27,-3.95),Vector2(.70,.74))
	add_obstacle(Vector2(FRONT_DESK_X,5.30),Vector2(2.85,.79))
	add_obstacle(Vector2(SERV_X+.37,-4.70),Vector2(2.45,1.35))
	add_obstacle(Vector2(SERV_X-.02,5.09),Vector2(1.0,1.0))
	add_obstacle(Vector2(SERV_X+1.71,6.08),Vector2(.78,1.49))
	points["S"] = Vector3(FRONT_DESK_X,0,-2.92)
	points["P"] = Vector3(SERV_X,0,-2.92)
	points["X"] = Vector3(SERV_X,0,3.55)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#173131")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("#e7decd")
	sky.environment.ambient_light_energy = .45
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-33,0)
	sun.light_energy = .49
	sun.light_color = Color("#f5ebdf")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 58
	sun.shadow_bias = .05
	sun.shadow_normal_bias = 1.20
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25,142,0)
	fill.light_color = Color("#c4dce9")
	fill.light_energy = .23
	add_child(fill)
	lights_out = LightsOut.new()
	add_child(lights_out)
	lights_out.setup(sky.environment, sun, fill)
	var plane := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(160,90)
	plane.mesh = ground
	plane.position = Vector3(10,-.72,0)
	plane.material_override = paint(Color("#253b37"))
	add_child(plane)
	for x: float in ROOM_X:
		for z: float in [-5.64,5.70]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x-.77,1.63,z)
			lamp.light_color = Color("#ffcd83")
			lamp.light_energy = .36
			lamp.omni_range = 3.30
			add_child(lamp)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 79.0
	add_child(camera)
	camera.current = true
	bench = Bench.new()
	add_child(bench)
	bench.initialize(props,camera)
	bench.updated.connect(bench_update)
	bench.completed.connect(bench_complete)
	bench.found_star.connect(finish_star)
	bench.committed.connect(save_checkpoint)
	player = RaccoonPlayer.new()
	add_child(player)
	player.scale = Vector3.ONE * 1.29
	player.position = Vector3(SERV_X-1.1,.03,3.93)
	player.rotation.y = .24
	cart = bench.prop("cart",player.position+Vector3(-CART_CLEARANCE,0,0),1.24,self)
	cart.rotation.y = PI * .5
	cargo = Node3D.new()
	cart.add_child(cargo)
	towing_grip = bench.prop("washing_left",Vector3(0,.53,1.31),.25,cart)
	mark_open = paint(Color("#d6c98b"),true)
	mark_busy = paint(Color("#806659"),true)
	for row: Array in Night.ROOMS:
		make_door_sign(row[0])
	for id: String in SERVICES:
		make_door_sign(id)
	for row: Array in Night.ROOMS:
		make_privacy_sign(row[0],row[1])
	add_festive_details()
	for row: Array in Night.ROOMS:
		var guest := Visitor.new()
		add_child(guest)
		guest.hide()
		room_visitors[row[0]] = guest
	librarian = Visitor.new()
	add_child(librarian)
	librarian.assign_character(Visitor.LIBRARIAN)
	librarian.position = LIBRARIAN_SEAT
	librarian.set_pose("seated", Vector3(-1, 0, 0))
	refresh_room_privacy()


func translucent_wall(mesh: MeshInstance3D, opacity: float) -> StandardMaterial3D:
	var material := mesh.get_active_material(0).duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = opacity
	return material


# Project the floor footprints onto the roof plane from the current camera.
# Cut away only foreground roofs that actually occlude the hall; never narrow the floor.
func hall_roof_overlap(id: String) -> bool:
	if not started or ended or not cinema.is_empty() or bench.visible or points[id].z <= 0.0:
		return false
	if absf(player.position.z) >= ROOM_THRESHOLD:
		return false
	var view := camera.global_basis.z
	if view.y <= .01:
		return false
	var center: Vector3 = points[id]
	var roof_rect := Rect2(center.x-3.45,2.05,6.90,5.38)
	var paws := player.global_position + view*((2.325-player.global_position.y)/view.y)
	var body := Rect2(paws.x-.85,paws.z-.28,1.70,.56)
	if roof_rect.intersects(body):
		return true
	if cart_parked.is_empty():
		var wheels := cart.global_position + view*((2.325-cart.global_position.y)/view.y)
		var cart_footprint := Rect2(wheels.x-1.55,wheels.z-.70,3.10,1.40)
		return roof_rect.intersects(cart_footprint)
	return false


func refresh_room_privacy() -> void:
	var inside := zone(player.position)
	for id: String in room_walls:
		var occupied: bool = game != null and game.room_occupied(id)
		var cutaway := id == cinema_room and not cinema.is_empty()
		var entering := guests.has(id) and float(guests[id].elapsed) < VISITOR_ARRIVAL_TIME
		var solid := not cutaway and (inside == id or occupied)
		var hall_cutaway := hall_roof_overlap(id)
		room_roofs[id].visible = occupied and inside != id and not cutaway and not hall_cutaway
		room_doors[id].visible = occupied and inside != id and not cutaway and not entering
		solid_rooms[id] = solid
		var facade_cutaway: bool = room_door_glass.has(id) and inside != id and (
			(hall_cutaway or (player.position.z > .68 and player.position.z < ROOM_THRESHOLD and
			absf(player.position.x - points[id].x) < 4.10)))
		if room_door_glass.has(id):
			for door: MeshInstance3D in room_door_glass[id]:
				door.material_override = room_door_glass[id][door] if facade_cutaway else null
				door.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if facade_cutaway
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		for entry: Array in room_walls[id]:
			var wall: MeshInstance3D = entry[0]
			var opaque: bool = solid and not (entry[2] and facade_cutaway) and not wall_blocks_eviction(wall)
			# The opening camera is a cutaway; show translucent room walls from gameplay onward.
			wall.visible = started or opaque
			var material: Material = null if opaque else entry[1]
			if wall.material_override == material:
				continue
			wall.material_override = material
			wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if opaque else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func wall_blocks_eviction(wall: MeshInstance3D) -> bool:
	if cinema.is_empty():
		return false
	var bounds := wall.get_aabb().grow(.06)
	var view := -camera.global_basis.z
	# Project along the orthographic view, so both silhouettes stay clear of neighboring walls.
	var actors: Array[Vector3] = [player.global_position+camera.global_basis.y*.99]
	if is_instance_valid(speaker):
		actors.append(speaker.global_position+camera.global_basis.y*(.70 if speaker.current_pose == "seated" else 1.46))
	for actor in actors:
		var from := wall.to_local(actor-view*camera.position.distance_to(actor))
		if bounds.intersects_segment(from,wall.to_local(actor)) != null:
			return true
	return false


func paint(color: Color, emissive := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .76
	if emissive:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func make_door_sign(id: String) -> void:
	var place: Vector3 = points[id]
	var board: MeshInstance3D = bench.mesh_box(Vector3(place.x,.022,signf(place.z)*1.51),
		Vector3(1.08,.044,.35),Color("#567b68"))
	add_child(board)
	room_marks[id] = board
	var sign_text := Label3D.new()
	sign_text.position = Vector3(place.x,.085,signf(place.z)*1.53)
	sign_text.rotation_degrees.x = -90
	sign_text.text = {"S":"DESK","P":"PRINT","X":"EXIT"}.get(id,id)
	sign_text.font = BOLD
	sign_text.font_size = 42 if id in SERVICES else 65
	sign_text.pixel_size = .0063
	sign_text.modulate = Color("#243c35")
	add_child(sign_text)


func make_privacy_sign(id: String, name_text: String) -> void:
	var location: Vector3 = points[id]
	var sign_text := Label3D.new()
	sign_text.position = Vector3(location.x,2.356,signf(location.z)*4.09)
	sign_text.rotation_degrees.x = -90
	sign_text.text = "%s  ·  %s" % [id,name_text.to_upper()]
	sign_text.font = BOLD
	sign_text.font_size = 54
	sign_text.pixel_size = .0076
	sign_text.modulate = Color("#283c33")
	sign_text.outline_size = 0
	room_roofs[id].add_child(sign_text)


func add_festive_details() -> void:
	var palette := [Color("#d6b893"),Color("#b8b17d"),Color("#de9169"),Color("#f1cf88")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 705
	for j in range(2):
		var beam_z := -7.52 if j == 0 else 7.47
		for i in range(52):
			var bulb := MeshInstance3D.new()
			var shape := SphereMesh.new()
			shape.radius = .065
			shape.height = .144
			shape.radial_segments = 12
			shape.rings = 7
			bulb.mesh = shape
			bulb.material_override = paint(palette[i%4],true)
			bulb.position = Vector3(-15.65+.735*i,1.20-sin(i*PI/6)*.095,beam_z + (.14 if j == 0 else -.15))
			add_child(bulb)
	for i in range(36):
		var flake := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = rng.randf_range(.021,.051)
		shape.height = shape.radius*2
		shape.radial_segments = 8
		shape.rings = 4
		flake.mesh = shape
		flake.material_override = paint(Color("#a9c9bc"),true)
		flake.position = Vector3(rng.randf_range(-18,20),-.685,(-1 if i%2 else 1)*rng.randf_range(9,12))
		add_child(flake)


func label(value: String, point_size := 20, font: Font = FONT, color := IVORY) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size",point_size)
	node.add_theme_color_override("font_color",color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func style(color: Color, edge: Color, radius := 12, margin := 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = maxf(5,margin * .65)
	box.content_margin_bottom = maxf(5,margin * .65)
	return box


func panel(color: Color, edge: Color, radius := 12, margin := 10) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel",style(color,edge,radius,margin))
	return node


func button(value: String, pressed: Callable, accent := false) -> Button:
	var node := Button.new()
	node.text = value
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font",BOLD)
	node.add_theme_font_size_override("font_size",19)
	node.add_theme_color_override("font_color",INK if accent else IVORY)
	node.add_theme_color_override("font_hover_color",INK if accent else IVORY)
	node.add_theme_color_override("font_pressed_color",INK if accent else IVORY)
	node.add_theme_color_override("font_focus_color",INK if accent else IVORY)
	node.add_theme_color_override("font_disabled_color",Color("#84968a"))
	node.add_theme_stylebox_override("normal",style(GOLD if accent else Color("#2b4942"),Color("#82927a"),8,14))
	node.add_theme_stylebox_override("hover",style(Color("#ffe0a4") if accent else Color("#456156"),GOLD,8,14))
	node.add_theme_stylebox_override("pressed",style(Color("#d8a866") if accent else Color("#20332f"),GOLD,8,14))
	node.add_theme_stylebox_override("disabled",style(Color("#263a34"),Color("#51635a"),8,14))
	var ring := style(Color.TRANSPARENT,GOLD,8,0)
	ring.set_border_width_all(2)
	node.add_theme_stylebox_override("focus",ring)
	node.pressed.connect(pressed)
	return node


func vbox(parent: Node, spacing: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",spacing)
	parent.add_child(box)
	return box


func hbox(parent: Node, spacing: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation",spacing)
	parent.add_child(box)
	return box


func add_spacer(parent: Node) -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)


func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header = panel(Color("#193431"),Color("#658071"),12,16)
	ui.add_child(header)
	var top := hbox(header,16)
	var title := vbox(top,0)
	title.add_child(label("Raccoon's Last-Minute Christmas",28,DISPLAY))
	title.add_child(label("SORRELLS LIBRARY",13,BOLD,MUTED))
	add_spacer(top)
	var run_info := vbox(top,0)
	clock_label = label("",28,BOLD,GOLD)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	run_info.add_child(clock_label)
	goal_label = label("0 of %d rooms packed" % Night.ROOMS.size(),16,FONT,MUTED)
	run_info.add_child(goal_label)
	room_bar = panel(Color("#193431"),Color("#658071"),12,10)
	ui.add_child(room_bar)
	var lower := hbox(room_bar,10)
	var rooms := GridContainer.new()
	rooms.columns = 4
	rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms.add_theme_constant_override("h_separation",5)
	rooms.add_theme_constant_override("v_separation",5)
	lower.add_child(rooms)
	for i in range(ROOM_ORDER.length()):
		var id := ROOM_ORDER.substr(i,1)
		var item := button("",func(): head_to(id))
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rooms.add_child(item)
		room_buttons[id] = item
	var stops := hbox(lower,5)
	stops.alignment = BoxContainer.ALIGNMENT_CENTER
	reception_button = button("Front desk",func(): head_to("S"))
	stops.add_child(reception_button)
	printer_button = button("Printer",func(): head_to("P"))
	stops.add_child(printer_button)
	exit_button = button("Exit",func(): head_to("X"))
	stops.add_child(exit_button)
	star_status = label("",18,BOLD,GOLD)
	ui.add_child(star_status)
	toast = label("",20,BOLD,IVORY)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(toast)
	banner = label("",38,DISPLAY,Color("#ffead4"))
	banner.add_theme_color_override("font_outline_color",Color("#713c31"))
	banner.add_theme_constant_override("outline_size",10)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(banner)
	desk = panel(Color("#fbecd0"),Color("#b59975"),14,16)
	ui.add_child(desk)
	desk_content = vbox(desk,8)
	desk.hide()
	pop = panel(Color("#fbecd0"),Color("#b89164"),12,14)
	ui.add_child(pop)
	pop_text = label("",22,BOLD,INK)
	pop_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pop_text.custom_minimum_size.x = 228
	pop.add_child(pop_text)
	pop_pointer = Polygon2D.new()
	pop_pointer.color = Color("#fbecd0")
	pop_pointer.polygon = PackedVector2Array([Vector2(0,-9),Vector2(0,9),Vector2(-17,0)])
	pop.add_child(pop_pointer)
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.hide()
	task_help = panel(Color("#193431"),Color("#658071"),12,14)
	ui.add_child(task_help)
	var task_row := hbox(task_help,12)
	task_raccoon = TextureRect.new()
	task_raccoon.custom_minimum_size = Vector2(112,84)
	task_raccoon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	task_raccoon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	task_raccoon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_row.add_child(task_raccoon)
	var task_box := vbox(task_row,1)
	task_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_status = label("",24,DISPLAY,GOLD)
	task_box.add_child(task_status)
	task_detail = label("",20,FONT,IVORY)
	task_box.add_child(task_detail)
	var task_bottom := hbox(task_box,12)
	task_progress = label("",17,BOLD,MUTED)
	task_bottom.add_child(task_progress)
	add_spacer(task_bottom)
	fold_controls = hbox(task_bottom,5)
	for side: String in ["left","up","down","right"]:
		var arrows := {"left":"←","up":"↑","down":"↓","right":"→"}
		var control := button(arrows[side],func(): bench.fold_side(side))
		control.focus_mode = Control.FOCUS_NONE
		fold_controls.add_child(control)
		fold_buttons[side] = control
	fold_controls.hide()
	task_bottom.add_child(button("Put down  ·  Esc",back_out))
	task_help.hide()
	cover = ColorRect.new()
	cover.color = Color(0.06, .11, .10, .38)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(cover)
	ending_art = TextureRect.new()
	ending_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ending_art.stretch_mode = TextureRect.STRETCH_SCALE
	ending_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(ending_art)
	ending_star = make_ending_star()
	ending_art.add_child(ending_star)
	ending_art_frame = FestiveFrame.new()
	ending_art.add_child(ending_art_frame)
	ending_art_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	eviction_panel = panel(Color("#f7e5c4"),Color("#b88f64"),11,15)
	eviction_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eviction_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eviction_label = label("",21,DISPLAY,Color("#30221c"))
	eviction_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eviction_panel.add_child(eviction_label)
	cover.add_child(eviction_panel)
	cover_panel = panel(Color("#193431"),Color("#9f9973"),19,24)
	cover.add_child(cover_panel)
	cover_card = vbox(cover_panel,10)
	ending_card_frame = FestiveFrame.new()
	cover.add_child(ending_card_frame)
	ending_card_frame.hide()
	cover_panel.resized.connect(func(): layout_ending.call_deferred())
	layout_ui()


func make_ending_star() -> TextureRect:
	var topper := TextureRect.new()
	topper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var view := SubViewport.new()
	view.size = Vector2i(192,192)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	topper.add_child(view)
	topper.texture = view.get_texture()
	var display_camera := Camera3D.new()
	display_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	display_camera.size = 1.05
	display_camera.position = Vector3(0,0,2)
	view.add_child(display_camera)
	display_camera.make_current()
	var ornament := TreeStar.new()
	ornament.rotation_degrees = Vector3(83,-3,7)
	view.add_child(ornament)
	var studio := WorldEnvironment.new()
	studio.environment = Environment.new()
	studio.environment.sky = Sky.new()
	studio.environment.sky.sky_material = ProceduralSkyMaterial.new()
	studio.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	studio.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.environment.ambient_light_color = Color("#ffe6bc")
	studio.environment.ambient_light_energy = .5
	view.add_child(studio)
	for angle: Vector3 in [Vector3(-27,-35,0),Vector3(39,44,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.35 if angle.x < 0 else .55
		light.light_color = Color("#fff2d8")
		view.add_child(light)
	topper.visibility_changed.connect(func():
		if topper.is_visible_in_tree():
			view.render_target_update_mode = SubViewport.UPDATE_ONCE)
	return topper


func layout_ui() -> void:
	var bounds := ui.size
	header.position = Vector2(26,20)
	header.size.x = bounds.x - 52
	room_bar.position = Vector2(26,bounds.y - 114)
	room_bar.size.x = bounds.x - 52
	star_status.position = Vector2(30,96)
	toast.position = Vector2(25,bounds.y-151)
	toast.size.x = bounds.x-50
	banner.position = Vector2(50,19)
	banner.size.x = bounds.x-100
	desk.position = Vector2(bounds.x-395,122)
	desk.custom_minimum_size.x = 365
	task_help.position = Vector2(40,bounds.y-131)
	task_help.size.x = bounds.x-80
	var finale := ending_art.visible and ending_art.texture != null
	cover_panel.custom_minimum_size.x = 338 if finale else 420
	cover_panel.reset_size()
	if finale:
		layout_ending()
	else:
		cover_panel.position = Vector2(70,158)


func layout_ending() -> void:
	if not ending_art.visible or ending_art.texture == null:
		return
	var bounds := ui.size
	var card_left := 40.0
	var gap := 22.0
	var room_for_art := bounds.x - 2.0*card_left - cover_panel.size.x - gap
	var art_width := minf(room_for_art,(bounds.y-100)*1.5)
	ending_art.size = Vector2(art_width,art_width/1.5)
	ending_art.position = Vector2(bounds.x-art_width-card_left,(bounds.y-ending_art.size.y)/2)
	cover_panel.position = Vector2(card_left,ending_art.get_rect().get_center().y-cover_panel.size.y*.5)
	ending_card_frame.position = cover_panel.position
	ending_card_frame.size = cover_panel.size
	ending_star.size = Vector2.ONE * (art_width * .083)
	ending_star.position = ending_art.size*Vector2(.903,.055) - ending_star.size*.5


func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func show_cover(ending := "") -> void:
	cover.show()
	cover.color = Color("#193431") if not ending.is_empty() else Color(.06,.11,.10,.38)
	ending_art.texture = null if ending.is_empty() else load("res://assets/endings/%s.webp" % ending)
	ending_art.visible = not ending.is_empty()
	ending_card_frame.visible = not ending.is_empty()
	var card_style := style(Color("#193431"),Color("#9f9973"),19,24)
	if ending_card_frame.visible:
		card_style = style(Color.TRANSPARENT,Color.TRANSPARENT,19,27)
		card_style.content_margin_top = 28
		card_style.content_margin_bottom = 28
	cover_panel.add_theme_stylebox_override("panel",card_style)
	ending_star.visible = ending == "full" and game.has_star
	eviction_panel.visible = not ending.is_empty()
	header.hide()
	room_bar.hide()
	star_status.hide()
	toast.hide()
	banner.hide()
	pop.hide()
	if eviction_panel.get_parent() == cover_card:
		eviction_panel.reparent(cover,false)
	clear_children(cover_card)
	var series_title := label("EVICTED RACCOON II",19,BOLD,GOLD)
	if not ending.is_empty():
		series_title.text = "Evicted Raccoon II —\nRaccoon's last-minute Christmas"
	cover_card.add_child(series_title)
	var title := "Raccoon's\nLast-Minute\nChristmas"
	var detail := "Winter break starts tonight.\nEverything under the study table\nhas to fit on one library cart."
	var expression := "idle"
	match ending:
		"full":
			expression = "croissant"
			title = "Moved out!"
			detail = "The crates hold up the blanket.\nThe cart is unpacked.\nHe finally takes a bite of croissant."
		"closed":
			expression = "pleading"
			title = "Evicted."
			detail = "Sorrells closed before he was ready.\nThe cart’s still a mess."
	player.set_pose(expression)
	var heading := label(title,53 if ending.is_empty() else 56,DISPLAY)
	heading.add_theme_constant_override("line_spacing",-8)
	cover_card.add_child(heading)
	cover_card.add_child(label(detail,23,FONT,IVORY))
	if ending.is_empty():
		cover_card.add_child(label("WASD / arrows to walk  ·  E to work\nClick a room to walk to it",17,BOLD,MUTED))
	else:
		cover_card.add_child(label("%d of %d room objectives completed" % [game.room_count(),Night.ROOMS.size()],18,BOLD,MUTED))
		if game.has_star:
			var star_line := "★  The star covered the last room" if ending == "full" and game.room_count() < Night.ROOMS.size() else "★  Christmas star found"
			cover_card.add_child(label(star_line,18,BOLD,GOLD))
		eviction_label.text = "Evictions  ·  %d" % game.evictions
		eviction_panel.reparent(cover_card,false)
		if ending == "full":
			var elapsed := elapsed_seconds()
			var time_panel := panel(Color("#f7e5c4"),Color("#b88f64"),11,15)
			time_panel.name = "ElapsedTime"
			time_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			time_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			time_panel.add_child(label("Time elapsed  ·  %d:%02d" % [floori(elapsed / 60.0), elapsed % 60],
				21, DISPLAY, Color("#30221c")))
			cover_card.add_child(time_panel)
	var resume_button: Button
	if ending.is_empty() and not read_checkpoint().is_empty():
		resume_button = button("Continue the night  →",start_game.bind(true),true)
		cover_card.add_child(resume_button)
	var play := button("Start a new night  →" if resume_button != null else
		("Start the night  →" if ending.is_empty() else "Play another Friday  →"),start_game,resume_button == null)
	cover_card.add_child(play)
	(resume_button if resume_button != null else play).grab_focus()
	layout_ui()


func start_game(resume := false) -> void:
	if loading:
		return
	loading = true
	var run_seed := requested_seed if requested_seed >= 0 else int(randi())
	var live_bank := bank
	var saved := read_checkpoint() if resume else {}
	if not saved.is_empty():
		run_seed = saved.night.seed
		live_bank = saved.night
	elif not server.is_empty():
		var request := HTTPRequest.new()
		request.timeout = 2.0
		add_child(request)
		if request.request(server + "/api/new-run?seed=%d" % run_seed) == OK:
			var result: Array = await request.request_completed
			if result[1] == 200:
				var value: Variant = JSON.parse_string(result[3].get_string_from_utf8())
				if value is Dictionary and value.has_all(["rules","evictionLines","worksheet"]):
					live_bank = {"rules":value.rules,"dialogue":value.evictionLines,"worksheet":value.worksheet}
		request.queue_free()
	game = Night.new(run_seed,live_bank)
	printer_rng.seed = run_seed ^ 0x21a3440d
	visitors_rng.seed = run_seed ^ 0x45c23609
	star_searched.clear()
	if not saved.is_empty():
		game.restore(saved.night)
		star_searched = saved.star_searched
		printer_rng.state = saved.printer_state
	bench.sounds.stop_feedback()
	bench.sounds.update_printer("",0.0)
	step_remaining = .24
	started = true
	ended = false
	closing = false
	overtime = float(saved.get("overtime", 0.0))
	loading = false
	route.clear()
	destination = ""
	room = ""
	station = ""
	cinema = ""
	visit_room = ""
	visit_until = 0.0
	active_task = ""
	scene = ""
	desk.hide()
	bench.hide()
	task_help.hide()
	pop.hide()
	task_end_delay = 0
	task_reaction = ""
	task_reaction_time = 0.0
	player.gait = 0.0
	player.sprite.flip_h = false
	player.set_pose("idle")
	displayed_second = -1
	checkpoint_second = -1
	player.position = Vector3(float(saved.get("hall_x",-7.40)),.025,0)
	player.rotation.y = PI
	cart_parked = ""
	cart_side = -1.0
	cart.position = player.position+Vector3(-CART_CLEARANCE,0,0)
	cart.rotation.y = PI*.5
	towing_grip.show()
	clear_children(cargo)
	packed_nodes.clear()
	refresh_cargo()
	if is_instance_valid(speaker):
		speaker.set_foreground(false)
	speaker = null
	guests.clear()
	visitor_roster.assign(Visitor.STUDENTS)
	for guest: Visitor in room_visitors.values():
		guest.hide()
	for id: String in room_visitors:
		if game.room_occupied(id):
			room_visitors[id].assign_character(draw_student())
			seat_student(id)
	librarian.position = LIBRARIAN_SEAT
	librarian.set_pose("seated", Vector3(-1, 0, 0))
	cover.hide()
	header.show()
	room_bar.show()
	star_status.show()
	toast.show()
	banner.show()
	banner.text = ""
	show_notice("Your cart and drafts are right where you left them." if not saved.is_empty()
		else "Rooms A and F are open. Click a room to walk over.",5)
	save_checkpoint()
	refresh_room_privacy()
	refresh_hud()
	refresh_camera(1)


func refresh_hud() -> void:
	if game == null:
		return
	var left := maxi(0,ceili(float(game.rules.duration)-game.clock))
	clock_label.text = "%d:%02d" % [floori(left/60.0),left%60]
	goal_label.text = "%d of %d rooms packed" % [game.room_count(),Night.ROOMS.size()]
	star_status.text = "★  Christmas star · Room credit at closing" if game.has_star else ""
	for row: Array in Night.ROOMS:
		var id: String = row[0]
		var occupied: bool = game.room_occupied(id)
		var done: int = game.room_progress(id)
		var marker: MeshInstance3D = room_marks[id]
		marker.material_override = mark_busy if occupied else mark_open
		var state := "Packed" if done == row[3].size() else ("Occupied" if occupied else "Open")
		var card: Button = room_buttons[id]
		card.text = "%s   %s  ·  %d/%d" % [id,state,done,row[3].size()]
		card.tooltip_text = "%s — %s" % [row[1],row[2]]
		if game.can_search_star(id):
			card.tooltip_text += "\nStar search · %d/%d objects checked" % [
				star_searched.get(id,{}).size(), Night.STAR_SPOT_COUNT]
		card.disabled = closing or (state == "Packed" and not game.can_visit_station(id))
	reception_button.text = "Paws clean ✓" if game.finished.has("paws") else "Front desk"
	reception_button.disabled = closing and remaining_service_station() != "S"
	printer_button.text = {"waiting":"Printer · locked","printing":"Printing…","jam":"Printer jam","output":"Pages ready",
		"tail":"Finishing…","done":"Printed"}.get(game.printer,"Printer")
	printer_button.disabled = not game.sheet.has("sent")
	printer_button.tooltip_text = "Finish and send the homework in Room D to unlock the printer."
	exit_button.text = "Exit ready" if not game.ending().is_empty() else "Exit"


func show_notice(message: String, duration := 3.6) -> void:
	notice = message
	notice_remaining = duration
	toast.text = message


func room_at(point: Vector2) -> String:
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var roof: Variant = Plane(Vector3.UP,2.32).intersects_ray(origin,direction)
	if roof != null:
		for id: String in room_roofs:
			if room_roofs[id].visible and absf(roof.x-points[id].x) < 3.51 and absf(roof.z-signf(points[id].z)*4.74) < 2.77:
				return id
	var ground: Variant = Plane(Vector3.UP,.05).intersects_ray(origin,direction)
	if ground == null:
		return ""
	for id: String in points:
		var sign_z := signf(points[id].z)
		var center := Vector3(points[id].x,0,sign_z*4.68)
		if absf(ground.x-center.x) < (2.65 if id in SERVICES else 3.48) and absf(ground.z-center.z) < 2.72:
			return id
	return ""


func _input(event: InputEvent) -> void:
	if not started or ended or not bench.visible:
		return
	if bench.craft != null and bench.craft.down and (
			event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
		if bench.craft.bauble != null:
			bench.input_at(event)
		else:
			bench.craft.event(Vector2.ZERO,false,false)
		get_viewport().set_input_as_handled()
		return
	if bench.folding == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var directions := {KEY_LEFT:"left",KEY_RIGHT:"right",KEY_UP:"up",KEY_DOWN:"down",
			KEY_A:"left",KEY_D:"right",KEY_W:"up",KEY_S:"down"}
		if directions.has(event.keycode):
			bench.fold_side(directions[event.keycode])
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not started or ended or not cinema.is_empty() or task_end_delay > 0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			back_out()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_E and station.is_empty() and not bench.visible:
			work_nearby()
			get_viewport().set_input_as_handled()
			return
	if bench.visible:
		bench.input_at(event)
		return
	if not station.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var target := room_at(event.position)
		if not target.is_empty():
			head_to(target)


func zone(at: Vector3) -> String:
	if absf(at.z) < 2.05:
		return ""
	for id: String in points:
		var loc: Vector3 = points[id]
		if signf(at.z) == signf(loc.z) and absf(at.x-loc.x) <= (2.4 if id in SERVICES else 3.36):
			return id
	return ""


func work_nearby() -> void:
	var nearest := zone(player.position)
	if nearest.is_empty():
		var d := 1.60
		for id: String in points:
			var p: Vector3 = points[id]
			var current := Vector2(player.position.x-p.x,player.position.z-signf(p.z)*1.71).length()
			if current < d:
				nearest = id
				d = current
	if not nearest.is_empty():
		head_to(nearest)


func head_to(id: String) -> void:
	if not started or ended or not cinema.is_empty() or not active_task.is_empty() or station == id:
		return
	if closing and id not in ["X",remaining_service_station()]:
		return
	if id == "P" and not game.sheet.has("sent"):
		show_notice("Finish and send the homework in Room D to unlock the printer.")
		return
	if game.open_rooms.has(id) and not game.can_visit_station(id):
		var title: String = Night.ROOMS[id.unicode_at(0)-65][1]
		show_notice("%s is occupied." % title if game.room_occupied(id) else "%s is already packed." % title)
		return
	if not station.is_empty():
		close_station()
	route.clear()
	destination = id
	var target: Vector3 = points[id]
	if game.open_rooms.has(id) and game.room_complete(id):
		target.z = PACKED_FRONT_STOP if target.z > 0.0 else -.88
	var from := zone(player.position) if absf(player.position.z) >= ROOM_THRESHOLD else ""
	if from != id and not from.is_empty():
		append_room_exit(from)
		route.append(Vector3(points[from].x,.025,0))
	elif from.is_empty() and absf(player.position.z) > hall_edge(player.position.z):
		# Back out of the narrow doorway before walking sideways to another room.
		route.append(Vector3(player.position.x,.025,0))
	if from != id:
		route.append(Vector3(target.x,.025,0))
	route.append(target + Vector3.UP*.025)


func add_obstacle(center: Vector2, size: Vector2) -> void:
	furniture.append(Rect2(center-size*.5,size).grow(BODY_RADIUS))


func hall_edge(z: float) -> float:
	return FRONT_HALL_LANE if z > 0.0 else HALL_LANE


func walkable(at: Vector3, before: Vector3) -> bool:
	if at.x < -16.03 or at.x > 22.28 or absf(at.z) > 6.36:
		return false
	var ground := Vector2(at.x,at.z)
	var previous := Vector2(before.x,before.z)
	for obstacle in furniture:
		if obstacle.has_point(ground):
			if not obstacle.has_point(previous):
				return false
			# Let an older saved position escape a newly solid piece of furniture.
			if ground.distance_squared_to(obstacle.get_center()) <= previous.distance_squared_to(obstacle.get_center()):
				return false
	var depth := absf(at.z)
	var from := zone(before)
	var into := zone(at)
	if into == "P" and not game.sheet.has("sent"):
		return false
	# The entire corridor is always walkable. Only the doorway throat depends on a booking.
	if depth <= hall_edge(at.z):
		return true
	if depth < ROOM_THRESHOLD:
		for id: String in points:
			if signf(points[id].z) != signf(at.z):
				continue
			var offset := absf(at.x-points[id].x)
			if id in SERVICES and offset < 1.01:
				return id != "P" or game.sheet.has("sent")
			if offset <= DOOR_HALF_WIDTH:
				# A closed door blocks entering, never retreating from its own throat.
				var retreating := signf(before.z) == signf(at.z) and depth < absf(before.z)
				return game.can_enter(id) or retreating
		return false
	if depth >= ROOM_THRESHOLD and into.is_empty():
		return false
	if not from.is_empty() and not into.is_empty() and from != into:
		return false
	if game.open_rooms.has(into) and not game.can_enter(into) and (
			from != into or absf(before.z) < ROOM_THRESHOLD):
		return false
	if game.open_rooms.has(into) and absf(at.x-points[into].x) > 3.13:
		return false
	return true


func collision_step(origin: Vector3, movement: Vector3) -> Vector3:
	var current := origin
	var steps := maxi(1,ceili(movement.length()/.09))
	var stride := movement/steps
	for i in range(steps):
		# Preserve full diagonal motion where it is legal; slide only on actual obstacles.
		var diagonal := current + stride
		if walkable(diagonal,current):
			current = diagonal
			continue
		var next_x := current + Vector3(stride.x,0,0)
		if walkable(next_x,current):
			current = next_x
		var next_z := current + Vector3(0,0,stride.z)
		if walkable(next_z,current):
			current = next_z
	return current


func walking(delta: float) -> void:
	var before: Vector3 = player.position
	var input := Input.get_vector("left","right","up","down")
	if input.length_squared() > .01 and station.is_empty() and not bench.visible:
		route.clear()
		destination = ""
		player.position = collision_step(before,Vector3(input.x,0,input.y)*WALK_SPEED*delta)
	elif not route.is_empty():
		if game.open_rooms.has(destination) and not game.can_visit_station(destination):
			cancel_room_approach(destination)
		if route.is_empty():
			return
		var next := before.move_toward(route[0],WALK_SPEED*delta)
		player.position = collision_step(before,next-before)
		if player.position.is_equal_approx(before) and player.position.distance_to(route[0]) >= .025:
			route.clear()
			destination = ""
			show_notice("The way is blocked. Head back toward the hall.")
			return
		if player.position.distance_to(route[0]) < .025:
			route.pop_front()
		if route.is_empty() and not destination.is_empty():
			var id := destination
			destination = ""
			if not game.open_rooms.has(id) or game.can_visit_station(id):
				open_station(id)
			else:
				cancel_room_approach(id)
	var move: Vector3 = player.position-before
	if move.length_squared() > .00001:
		room = zone(player.position)
		if absf(player.position.z) <= hall_edge(player.position.z):
			visit_room = ""
		elif game.open_rooms.has(room) and room != visit_room and game.can_enter(room):
			visit_room = room
			visit_until = game.clock + game.visit_window(room)
		var distance := move.length()
		player.pose(move,distance,delta)
		step_remaining -= distance
		if step_remaining <= 0.0:
			bench.sounds.hit("paw_step")
			step_remaining += .83
		update_cart(move)
	else:
		player.pose(Vector3.ZERO,0,delta,task_reaction if task_reaction_time > 0 else "")


func update_cart(motion: Vector3) -> void:
	var edge := hall_edge(player.position.z)
	# Follow throughout the hallway, including during purely vertical movement.
	var position_in_hall := absf(player.position.z) <= edge + .0001
	if position_in_hall:
		cart_parked = ""
		if absf(motion.x) > .012:
			cart_side = -signf(motion.x)
		cart.position = Vector3(player.position.x + cart_side*CART_CLEARANCE,.025,
			clampf(player.position.z,-CART_PARK_LINE,FRONT_CART_PARK_LINE))
		cart.rotation.y = -cart_side*PI*.5
	elif cart_parked.is_empty():
		for id: String in points:
			var point: Vector3 = points[id]
			if signf(player.position.z) == signf(point.z) and absf(player.position.x-point.x) < .95:
				cart_parked = id
				cart.position = Vector3(point.x + cart_side*CART_CLEARANCE,.025,
					FRONT_CART_PARK_LINE if point.z > 0.0 else -CART_PARK_LINE)
				break
	towing_grip.visible = cart_parked.is_empty()


func refresh_cargo() -> void:
	for id: String in game.finished:
		if packed_nodes.has(id) or not CARGO.has(id):
			continue
		var index := packed_nodes.size() - int(packed_nodes.has("star")) - int(packed_nodes.has("blanket"))
		var shelf: float = [1.065,.675,.275][mini(floori(index/7.0),2)]
		var slot := index%7
		var place := Vector3(-.191 if slot%2 == 0 else .185,shelf,-.452+.284*floorf(slot/2.0))
		var model: Array = CARGO[id]
		# The folded blanket spans both columns at the back of the lower shelf.
		if id == "blanket":
			place = Vector3(0,.275,.35)
		var packed: Node3D = bench.prop(model[0],place,model[1],cargo)
		if id != "blanket":
			packed.rotation.y = -.13 if slot%2 == 0 else .19
		packed_nodes[id] = packed
		match id:
			"ornament":
				var bauble := Bauble.new()
				packed.add_child(bauble)
				var stripes := int(game.progress.get(id, {}).get("stripe_count", 3))
				bauble.build(game.run_seed, stripes)
				bauble.paint_to(float(stripes))
				bauble.position = Vector3(.21,.02,.28)
				bauble.scale = Vector3.ONE*.45
			"snacks":
				var snacks: Array = Jobs.stages(id,game.run_seed)[0].slots
				for i in range(snacks.size()):
					bench.prop(snacks[i][0],Vector3(-.42+.42*i,.14,0),.49,packed)
			"laptop":
				bench.prop("coil",Vector3(.17,.13,-.05),.52,packed)
			"sort_mail":
				bench.prop("mail_blue",Vector3(.12,.064,.06),.90,packed)
				bench.prop("mail_gold",Vector3(-.11,.12,.09),.84,packed)
			"gifts":
				bench.prop("gift",Vector3(-.25,.47,.12),.58,packed)
	if game.has_star and active_task != "star" and not packed_nodes.has("star"):
		var topper: Node3D = bench.prop("tree_star",Vector3(.185,1.065,.40),.34,cargo)
		topper.rotation.y = .26
		packed_nodes["star"] = topper


func append_room_exit(id: String) -> void:
	var target: Vector3 = points[id]
	var depth := signf(target.z)*2.65
	var x: float = player.position.x
	var approach := Vector3(x,.025,depth)
	# If the raccoon walked behind a desk, take the aisle beside it first.
	var line := Vector2(x,player.position.z)
	var end := Vector2(x,depth)
	var blocked := false
	for obstacle in furniture:
		if x >= obstacle.position.x and x <= obstacle.end.x and (
				maxf(line.y,end.y) > obstacle.position.y and minf(line.y,end.y) < obstacle.end.y):
			blocked = true
			break
	if blocked and id not in SERVICES:
		var aisle := target.x + (2.28 if x >= target.x else -2.28)
		route.append(Vector3(aisle,.025,player.position.z))
		approach.x = aisle
	route.append(approach)
	route.append(Vector3(target.x,.025,depth))


func exit_walk(id: String) -> void:
	var target: Vector3 = points[id]
	route.clear()
	if zone(player.position) == id and absf(player.position.z) >= ROOM_THRESHOLD:
		append_room_exit(id)
		route.append(Vector3(target.x,.025,0))
	else:
		# A retreat through the doorway must keep its current x until it reaches the hall.
		route.append(Vector3(player.position.x,.025,0))


func cancel_room_approach(id: String) -> void:
	var target: Vector3 = points[id]
	destination = ""
	route.clear()
	if visit_room == id:
		visit_room = ""
		visit_until = 0.0
	var in_throat := signf(player.position.z) == signf(target.z) and (
		absf(player.position.z) > hall_edge(player.position.z) and
		absf(player.position.x-target.x) <= DOOR_HALF_WIDTH + .01)
	if in_throat or (zone(player.position) == id and absf(player.position.z) >= ROOM_THRESHOLD):
		exit_walk(id)
	else:
		update_cart(Vector3.ZERO)
	show_notice("Someone got to that room first.")


func set_reception_footing(actor: Node3D) -> void:
	var at := Vector2(actor.position.x,actor.position.z)
	var nearest := at.clamp(RECEPTION_RUG.position,RECEPTION_RUG.end)
	actor.visual.position.y = RECEPTION_RISE * (1.0-smoothstep(.10,.29,at.distance_to(nearest)))


func refresh_camera(delta: float) -> void:
	var look := MAIN_LOOK
	var angle := MAIN_ANGLE
	var zoom := MAIN_ZOOM
	if not started or ended:
		look = player.position + Vector3(-2.20,.55,.10)
		angle = Vector3(2.25,7.2,11.3)
		zoom = 8.1
	elif cinema in ["sad","scuttle"]:
		look = player.position + Vector3(-.48,.54,-.36)
		angle = Vector3(.33,6.70,.97)
		zoom = 4.95 if cinema == "sad" else 5.85
	elif not cinema.is_empty():
		look = player.position.lerp(speaker.position,.32) + Vector3.UP * .59 if is_instance_valid(speaker) else player.position
		angle = Vector3(1.75,8.1,5.1)
		zoom = 5.35 if cinema == "speech" else 6.15
		look += Vector3(-.10,.24,-.39)
	elif bench.visible:
		look = bench.position+Vector3(0,.42,.02)
		var packing_scene: String = bench.stage.get("scene","") if active_task != "star" else ""
		angle = Vector3(.0,7.52,3.92) if packing_scene in ["gift_box","nest","lining","parcel","satchel"] else Vector3(.42,6.50,5.15)
		zoom = 7.95
		if active_task == "paws":
			look = bench.position+Vector3(-.10,.50,.57)
			angle = Vector3(.61,5.9,4.75)
			zoom = 3.95
		elif bench.craft != null:
			look = bench.position+Vector3(0,.42,-.06)
			angle = Vector3(.18,7.80,5.05)
			zoom = 5.10 if active_task == "ornament" else 5.55
		elif bench.folding != null:
			look = bench.position+Vector3(0,.36,0)
			angle = Vector3(0,7.0,5.7)
			zoom = 5.3
	elif station in ["S","P"]:
		look = points[station] + Vector3(1.10, .52, -.30)
		angle = Vector3(1.65, 5.70, 8.20)
		zoom = 7.25
	elif not station.is_empty() and station != "X":
		look = points[station] + Vector3(1.28,-.20,-.1)
		angle = Vector3(2.4,10.0,12.0)
		zoom = 12.4
	var snap := camera_look.distance_to(look) > 19.0
	var easing := 1.0 if snap else minf(1.0,delta*6.0)
	camera_look = camera_look.lerp(look,easing)
	camera_offset = camera_offset.lerp(angle,easing)
	camera_zoom = lerpf(camera_zoom,zoom,easing)
	camera.size = camera_zoom
	camera.position = camera_look+camera_offset
	camera.look_at(camera_look,Vector3.UP)
	refresh_lighting()
	var in_front_of_desk := player.position.z > -3.48 and player.position.z < -2.05 and (
		absf(player.position.x - FRONT_DESK_X + .22) < 2.0)
	set_reception_footing(player)
	set_reception_footing(librarian)
	var staged := (not cinema.is_empty() and cinema != "scuttle") or in_front_of_desk
	player.set_foreground(staged)
	player.align_sprite(camera, started and not ended and not staged and not bench.visible)
	if pop.visible and is_instance_valid(speaker):
		var head := speaker.position + camera.global_basis.y * Visitor.STANDING_HEIGHT*.94
		var on_screen := camera.unproject_position(head)
		var raccoon_head := camera.unproject_position(player.position+camera.global_basis.y*1.64)
		var put_right := on_screen.x >= raccoon_head.x
		var x := maxf(on_screen.x+86.0,raccoon_head.x+148.0) if put_right else (
			minf(on_screen.x-86.0,raccoon_head.x-148.0)-pop.size.x)
		var y := clampf(on_screen.y-pop.size.y*.48,22.0,ui.size.y-pop.size.y-22.0)
		pop.position = Vector2(clampf(x,20.0,ui.size.x-pop.size.x-20.0),y)
		pop_pointer.scale.x = 1.0 if put_right else -1.0
		pop_pointer.position = Vector2(1.0 if put_right else pop.size.x-1.0,
			clampf(on_screen.y-y,15.0,pop.size.y-15.0))


func refresh_lighting() -> void:
	var playing := started and not ended
	var seconds_left := float(game.rules.duration) - float(game.clock) if playing else INF
	var focus := player.global_position + player.global_basis.z * .48
	if bench.visible:
		focus = bench.global_position + Vector3.UP * .24
	lights_out.update_for_time(seconds_left, playing, focus, bench.visible)


func open_station(id: String) -> void:
	station = id
	room = id
	if game.open_rooms.has(id) and game.can_enter(id) and visit_room != id:
		visit_room = id
		visit_until = game.clock + game.visit_window(id)
	route.clear()
	if id == "P":
		draw_printer()
	elif id == "S":
		draw_front_desk()
	elif id == "X":
		draw_exit()
	else:
		draw_desk()


func start_card(eyebrow: String, title: String) -> void:
	clear_children(desk_content)
	desk_content.add_child(label(eyebrow,15,BOLD,Color("#765646")))
	desk_content.add_child(label(title,27,DISPLAY,INK))
	desk.show()


func draw_desk() -> void:
	var row: Array = Night.ROOMS[station.unicode_at(0)-65]
	var next_task: String = game.next_room_task(station)
	start_card("%s  ·  %s" % [station,row[1].to_upper()],row[2])
	for key: String in row[3]:
		var done: bool = game.finished.has(key)
		var draft: Dictionary = game.progress.get(key,{})
		var title: String = Night.TASKS[key]
		if key == "homework" and game.sheet.has("sent"):
			title = "Worksheet sent to printer"
		var partial: bool = draft.get("step",0) > 0 or not draft.get("placed",{}).is_empty()
		if key == "homework" and not game.sheet.checked.is_empty():
			partial = true
		var item := button(("✓  " if done else ("Resume · " if partial else ""))+title,func(): open_task(key))
		item.disabled = key != next_task
		if not done and item.disabled:
			item.tooltip_text = "Finish this first: %s" % Night.TASKS[next_task]
		desk_content.add_child(item)
	if game.can_search_star(station):
		var checked: int = star_searched.get(station,{}).size()
		var search_label := "Look for the Christmas star · %d/%d" % [checked, Night.STAR_SPOT_COUNT]
		desk_content.add_child(button(search_label,func(): open_task("star")))
	desk_content.add_child(button("←  Hallway",back_out))


func draw_front_desk() -> void:
	start_card("FRONT DESK","Sanitize your paws")
	var clean: bool = game.finished.has("paws")
	desk_content.add_child(label("All clean." if clean else "The librarian left a pump of gel by the register.",18,FONT,INK))
	var scrub := button("✓  Paws clean" if clean else Night.TASKS.paws,func(): open_task("paws"),true)
	scrub.disabled = clean
	desk_content.add_child(scrub)
	desk_content.add_child(button("←  Hallway",back_out))


func open_task(id: String) -> void:
	if id == "star":
		if not game.can_search_star(station):
			return
	elif game.open_rooms.has(station) and id != game.next_room_task(station):
		return
	active_task = id
	desk.hide()
	room_bar.hide()
	toast.hide()
	star_status.hide()
	if id == "homework":
		scene = "worksheet"
		task_help.hide()
		draw_worksheet()
		return
	scene = "bench"
	task_help.show()
	task_raccoon.visible = id != "paws"
	show_task_raccoon()
	task_status.text = Night.TASKS[id]
	if id == "star":
		if not star_searched.has(station):
			star_searched[station] = {}
		bench.open_star(station,game.star_spot if game.star_room == station else -1,star_searched[station])
	else:
		var draft: Dictionary = game.state(id)
		bench.open_job(id,draft,game.run_seed)
	refresh_camera(1)


func show_task_raccoon() -> void:
	var expression := "hiding" if active_task == "star" else ("crouch" if not bench.held.is_empty() else "tucked")
	if task_end_delay > 0:
		expression = task_reaction
	var texture: Texture2D = RaccoonPlayer.TEXTURES[expression]
	if task_raccoon.texture != texture:
		task_raccoon.texture = texture


func bench_update(prompt: String, count: int, total: int) -> void:
	var is_books := active_task == "books"
	task_detail.add_theme_color_override("font_color", MUTED if is_books else IVORY)
	task_detail.add_theme_font_size_override("font_size", 17 if is_books else 20)
	task_detail.text = prompt
	if is_books:
		task_status.text = bench.stage.prompt
		if prompt == bench.stage.prompt:
			task_detail.text = "Move the matching book to the returns tray."
	fold_controls.visible = bench.folding != null
	for side: String in fold_buttons:
		fold_buttons[side].disabled = bench.folding == null or bench.placed.has(side)
	task_progress.text = ("  %d/%d  ·  " % [count,total] if total > 0 else "") + (
		"Click objects to look under them" if active_task == "star" else
		"Mouse / trackpad  ·  Click the lantern" if active_task == "lantern" and total == 0 else
		"Click the pump · The raccoon does the rest" if active_task == "paws" else
		"Click a flap, or use arrow keys" if bench.folding != null else
		"Select a cell · R or wheel turns it · Drop into the bay" if active_task == "lantern" and total > 0 else
		bench.craft.help if bench.craft != null else
		"Mouse / trackpad  ·  Drag, or click an object and then its destination")


func bench_complete() -> void:
	if active_task.is_empty() or task_end_delay > 0:
		return
	var id := active_task
	var draft: Dictionary = game.state(id)
	if id == "ornament" and draft.placed.get("craft", {}).has("stripe_count"):
		draft.stripe_count = draft.placed.craft.stripe_count
	draft.step += 1
	draft.placed = {}
	if id != "paws" and draft.step < Jobs.stages(id,game.run_seed).size():
		bench.open_job(id,draft,game.run_seed)
		save_checkpoint()
		return
	if id == "jam":
		game.printer = "tail"
		game.printer_at = game.clock + 1.1
	elif id == "pages":
		game.printer = "done"
		game.mark_finished("printout")
	else:
		game.mark_finished(id,station)
	if id in ["paws","pages"] or (game.open_rooms.has(station) and game.room_complete(station)):
		bench.sounds.feedback("packed")
	fold_controls.hide()
	refresh_cargo()
	save_checkpoint()
	task_detail.text = {"jam":"Paper freed. The last pages are feeding.","lantern":"The lantern lights up.","paws":"Clean paws!"}.get(id,"Packed into the cart.")
	task_end_delay = .64 if id == "lantern" else .34
	task_reaction = "celebrate"
	task_reaction_time = 1.4
	show_task_raccoon()
	refresh_hud()


func finish_star() -> void:
	if game.has_star:
		return
	game.has_star = true
	save_checkpoint()
	task_detail.text = "You found the Christmas star."
	task_progress.text = "It counts as one room at closing and goes on the tree when you get home."
	task_end_delay = 1.35
	task_reaction = "delighted"
	task_reaction_time = 1.55
	show_task_raccoon()
	refresh_hud()


func return_desk() -> void:
	bench.cancel_drag()
	bench.hide()
	task_help.hide()
	room_bar.show()
	toast.show()
	star_status.show()
	active_task = ""
	scene = ""
	task_end_delay = 0
	refresh_cargo()
	save_checkpoint()
	if station == "P":
		draw_printer()
	elif station == "S":
		draw_front_desk()
	elif not station.is_empty():
		draw_desk()
	refresh_camera(1)


func back_out() -> void:
	if not cinema.is_empty() or task_end_delay > 0:
		return
	if not active_task.is_empty():
		return_desk()
	elif not station.is_empty():
		var previous := station
		close_station()
		exit_walk(previous)
	elif not route.is_empty():
		route.clear()
		destination = ""


func close_station() -> void:
	save_checkpoint()
	bench.cancel_drag()
	desk.hide()
	bench.hide()
	task_help.hide()
	room_bar.show()
	toast.show()
	star_status.show()
	station = ""
	active_task = ""
	scene = ""
	task_end_delay = 0
	refresh_cargo()
	if camera_look.x > 25:
		refresh_camera(1)


func draw_exit() -> void:
	start_card("FRONT EXIT","Ready to head home?")
	var ending: String = game.ending()
	var message := "Pack eight rooms to leave early.\nSeven rooms + star? Wait for closing.\nBring your printout and clean paws."
	if not ending.is_empty():
		message = "The star covers the last room.\nYour cart is ready." if game.room_count() < Night.ROOMS.size() else "Everything fits on one cart."
	if closing and ending.is_empty():
		message = ("Clean your paws at the front desk.\nThen you’re ready to go."
			if remaining_service_station() == "S" else "Your printout is at the printer.\nPick it up before you go.")
	desk_content.add_child(label(message,20,FONT,INK))
	if not ending.is_empty():
		desk_content.add_child(button("Push the cart outside  →",func(): finish(ending),true))
	desk_content.add_child(button("←  Hallway",back_out))


func draw_worksheet() -> void:
	start_card("D  ·  WHITEBOARD ROOM","Work through the worksheet")
	var nav := hbox(desk_content,4)
	for i in range(4):
		var names := ["Warmup","Graph","Subtract","Multiply"]
		var title: String = ("✓ " if game.sheet.checked.has(i) else "")+names[i]
		var item := button(title,func(): game.sheet.part = i; draw_worksheet())
		item.add_theme_font_size_override("font_size",15)
		nav.add_child(item)
	var sheet: Dictionary = game.worksheet
	var part: int = game.sheet.part
	var m := int(sheet.slope)
	var b := int(sheet.intercept)
	var equation := "y = %dx %s %d" % [m,"+" if b >= 0 else "−",absi(b)]
	worksheet_inputs.clear()
	if part == 1:
		desk_content.add_child(label(equation+"\nPlot x = −1, 0 and 1.",20,BOLD,INK))
		var plot: Control = preload("res://game/worksheet_graph.gd").new()
		plot.points = game.sheet.graph
		plot.selected.connect(func(x: int,y: int):
			bench.sounds.hit("pencil")
			game.sheet.graph[x] = y
			game.sheet.checked.erase(1)
			save_checkpoint()
			worksheet_feedback.text = "Check all three points.")
		desk_content.add_child(plot)
	elif part == 0:
		desk_content.add_child(label(equation+"\nWhat is y when x = 2?",20,BOLD,INK))
		var answer := hbox(desk_content,8)
		answer.add_child(label("y =",20,FONT,INK))
		answer.add_child(worksheet_entry(part,0))
	else:
		var subtract := part == 2
		desk_content.add_child(label("Subtract the matrices." if subtract else "Multiply the matrices.",20,BOLD,INK))
		var expression := hbox(desk_content,5)
		expression.alignment = BoxContainer.ALIGNMENT_CENTER
		matrix_operand(expression,2,sheet.left if subtract else sheet.matrix)
		expression.add_child(label("−" if subtract else "×",23,BOLD,INK))
		matrix_operand(expression,2 if subtract else 1,sheet.right if subtract else sheet.vector)
		var hint := label("Subtract the corresponding entries." if subtract else
			"Multiply each row of the first matrix by the column of the second matrix. Add the products in each row.",16,FONT,Color("#665b52"))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desk_content.add_child(hint)
		var answer := hbox(desk_content,7)
		answer.alignment = BoxContainer.ALIGNMENT_CENTER
		answer.add_child(label("Answer",17,BOLD,INK))
		matrix_operand(answer,2 if subtract else 1,[],part)

	desk_content.add_child(button("Check this part",validate_sheet))
	if game.sheet.checked.size() == 4:
		desk_content.add_child(button("Send to the printer",send_sheet,true))
	worksheet_feedback = label("This part checks out." if game.sheet.checked.has(part) else "",18,BOLD,Color("#6b6342"))
	desk_content.add_child(worksheet_feedback)
	desk_content.add_child(button("Put down  ·  Esc",back_out))
	if not worksheet_inputs.is_empty():
		worksheet_inputs[0].grab_focus()


func worksheet_entry(part: int, cell: int) -> LineEdit:
	var input := LineEdit.new()
	input.custom_minimum_size = Vector2(47 if part >= 2 else 82,32)
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.max_length = 4
	var key := "%d/%d" % [part,cell]
	input.text = str(game.sheet.entries.get(key,""))
	input.add_theme_font_override("font",BOLD)
	input.add_theme_color_override("font_color",INK)
	input.add_theme_stylebox_override("normal",style(Color("#fff8ec"),Color("#a58d66"),5,6))
	input.text_changed.connect(func(value):
		bench.sounds.hit("pencil")
		game.sheet.entries[key] = value
		game.sheet.checked.erase(part)
		save_checkpoint())
	input.text_submitted.connect(func(_value): validate_sheet())
	worksheet_inputs.append(input)
	return input


func matrix_operand(parent: Control, columns: int, values: Array, answer_part := -1) -> void:
	var matrix := hbox(parent,1)
	for edge in [true,false]:
		if not edge:
			var cells := GridContainer.new()
			cells.columns = columns
			cells.add_theme_constant_override("h_separation",5)
			cells.add_theme_constant_override("v_separation",3)
			matrix.add_child(cells)
			for i in range(columns*2):
				if answer_part >= 0:
					cells.add_child(worksheet_entry(answer_part,i))
				else:
					var digit := label(str(int(values[i])),20,BOLD,INK)
					digit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					digit.custom_minimum_size = Vector2(21,29)
					cells.add_child(digit)
		var bracket := Panel.new()
		bracket.custom_minimum_size.x = 6
		bracket.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var drawing := StyleBoxFlat.new()
		drawing.bg_color = Color.TRANSPARENT
		drawing.border_color = INK
		drawing.border_width_top = 2
		drawing.border_width_bottom = 2
		drawing.border_width_left = 2 if edge else 0
		drawing.border_width_right = 0 if edge else 2
		bracket.add_theme_stylebox_override("panel",drawing)
		matrix.add_child(bracket)


var worksheet_feedback: Label


func validate_sheet() -> void:
	var sheet: Dictionary = game.worksheet
	var part: int = game.sheet.part
	var answers: Array = []
	match part:
		0:
			answers = [int(sheet.slope)*2 + int(sheet.intercept)]
		1:
			for x in range(-1,2):
				if game.sheet.graph.get(x,INF) != int(sheet.slope)*x+int(sheet.intercept):
					worksheet_feedback.text = "Check the three points on your line."
					return
		2:
			for i in range(4):
				answers.append(int(sheet.left[i])-int(sheet.right[i]))
		3:
			for i in range(2):
				answers.append(int(sheet.matrix[2*i])*int(sheet.vector[0])+int(sheet.matrix[2*i+1])*int(sheet.vector[1]))
	for i in range(answers.size()):
		var typed := str(game.sheet.entries.get("%d/%d" % [part,i],""))
		if not typed.is_valid_int() or int(typed) != answers[i]:
			worksheet_feedback.text = "Something is off. Check your entries."
			return
	game.sheet.checked[part] = true
	save_checkpoint()
	draw_worksheet()


func send_sheet() -> void:
	if game.sheet.checked.size() != 4:
		worksheet_feedback.text = "Check each part before sending."
		return
	game.sheet["sent"] = true
	game.mark_finished("homework",station)
	bench.sounds.feedback("packed")
	game.printer = "printing"
	game.printer_at = game.clock + printer_rng.randf_range(1.9,3.1)
	refresh_cargo()
	save_checkpoint()
	return_desk()
	show_notice("Worksheet sent. Pick it up at the printer.")
	refresh_hud()


func draw_printer() -> void:
	start_card("PRINT STATION","The library printer")
	var messages := {"waiting":"The printer is waiting for your worksheet.","ready":"Your worksheet is in the queue.",
		"printing":"The first page is feeding.","jam":"Paper jam. The printer is blinking.",
		"tail":"The last pages are feeding.","output":"Three sheets are in the tray.","done":"The packet is in your cart."}
	desk_content.add_child(label(messages[game.printer],20,FONT,INK))
	if game.printer == "ready":
		desk_content.add_child(button("Release print job",release_printer,true))
	if game.printer == "jam":
		desk_content.add_child(button("Open the rear panel",func(): open_task("jam"),true))
		desk_content.add_child(button("Let the printer clear itself",yield_printer))
	if game.printer == "output":
		desk_content.add_child(button("Collect and staple the pages",func(): open_task("pages"),true))
	desk_content.add_child(button("←  Hallway",back_out))


func release_printer() -> void:
	game.printer = "printing"
	game.printer_at = game.clock+2.5
	save_checkpoint()
	draw_printer()
	refresh_hud()


func yield_printer() -> void:
	game.printer = "tail"
	game.printer_at = game.clock+1.2
	save_checkpoint()
	draw_printer()
	refresh_hud()


func printer_tick() -> void:
	if game.clock < game.printer_at:
		return
	if game.printer == "printing":
		game.printer = "jam"
		game.printer_at = game.clock+8.0
		show_notice("Paper jam. The printer will retry in a few seconds.")
	elif game.printer == "jam":
		game.printer = "tail"
		game.printer_at = game.clock+1.2
		if active_task == "jam":
			return_desk()
	elif game.printer == "tail":
		game.printer = "output"
		game.printer_at = INF
		show_notice("Your homework is ready at the printer.")
	save_checkpoint()
	if station == "P" and active_task.is_empty():
		draw_printer()
	refresh_hud()


func draw_student() -> String:
	var visible_ids: Array[String] = []
	for guest: Visitor in room_visitors.values():
		if guest.visible:
			visible_ids.append(guest.identity)
	var choices := visitor_roster.filter(func(candidate): return candidate not in visible_ids)
	if choices.is_empty():
		visitor_roster.assign(Visitor.STUDENTS)
		choices = visitor_roster.filter(func(candidate): return candidate not in visible_ids)
	var id: String = choices[visitors_rng.randi_range(0, choices.size() - 1)]
	visitor_roster.erase(id)
	return id


func student_seat(id: String) -> Vector3:
	var room_position: Vector3 = points[id]
	return Vector3(room_position.x + 2.23, .025, signf(room_position.z) * 3.93)


func seat_student(id: String) -> void:
	var guest: Visitor = room_visitors[id]
	guest.set_foreground(false)
	guest.visible = game.room_occupied(id)
	if guest.visible:
		guest.position = student_seat(id)
		guest.set_pose("seated", Vector3(-1, 0, 0))


func begin_arrival(id: String) -> void:
	var guest: Visitor = room_visitors[id]
	guest.hide()
	guest.assign_character(draw_student())
	var place: Vector3 = points[id]
	var direction := signf(place.z)
	var interrupts := zone(player.position) == id and absf(player.position.z) >= ROOM_THRESHOLD and cinema.is_empty()
	# Walking sprites must be occluded by actual wall geometry, including during eviction.
	guest.set_foreground(false)
	var standing_side := -1.0 if interrupts and player.position.x > place.x+.32 else 1.0
	var first := Vector3(place.x,.02,direction*.79)
	var last := Vector3(place.x+1.57*standing_side,.02,direction*3.08)
	guest.position = first
	guest.gait = 0.0
	guest.set_pose("walk_a", last - first)
	guest.show()
	guests[id] = {"from":first,"to":last,"elapsed":0.0}
	if not interrupts:
		var in_throat := signf(player.position.z) == direction and (
			absf(player.position.z) > hall_edge(player.position.z) and
			absf(player.position.x-place.x) <= DOOR_HALF_WIDTH + .01)
		if cinema.is_empty() and (in_throat or (destination == id and not game.can_visit_station(id))):
			cancel_room_approach(id)
		return
	close_station()
	route.clear()
	destination = ""
	room = id
	cinema_room = id
	cinema = "arrival"
	cinema_time = 0.0
	scene_line = game.next_line()
	game.evictions += 1
	save_checkpoint()
	speaker = guest
	header.hide()
	room_bar.hide()
	toast.hide()
	star_status.hide()


func visit_tick(delta: float) -> void:
	for id: String in room_visitors:
		var visitor: Visitor = room_visitors[id]
		var in_cutscene := id == cinema_room and not cinema.is_empty()
		if not game.room_occupied(id) and not in_cutscene:
			visitor.hide()
			guests.erase(id)
			continue
		if not guests.has(id):
			continue
		var entry: Dictionary = guests[id]
		if entry.elapsed < VISITOR_ARRIVAL_TIME:
			var previous := visitor.position
			entry.elapsed += delta
			var approach := minf(entry.elapsed / VISITOR_ARRIVAL_TIME, 1.0)
			visitor.position = entry.from.lerp(entry.to,approach)
			visitor.position.x = lerpf(entry.from.x,entry.to.x,smoothstep(.76,1.0,approach))
			visitor.walk(visitor.position - previous)
		elif not in_cutscene or cinema == "sad":
			var seat := student_seat(id)
			var previous := visitor.position
			visitor.position = previous.move_toward(seat, 2.6 * delta)
			if visitor.position.is_equal_approx(seat):
				seat_student(id)
				guests.erase(id)
			else:
				visitor.walk(visitor.position - previous)

	var at_front_desk := station == "S"
	var target := LIBRARIAN_DESK if at_front_desk else LIBRARIAN_SEAT
	var movement := librarian.position.move_toward(target, 1.85 * delta) - librarian.position
	librarian.position += movement
	if movement.length_squared() > .00001:
		librarian.walk(movement)
	elif at_front_desk:
		librarian.set_pose("talking", player.position - librarian.position)
	else:
		librarian.set_pose("seated", Vector3(-1, 0, 0))


func make_scuttle_route(room_id: String, start: Vector3) -> PackedVector3Array:
	var place: Vector3 = points[room_id]
	var direction := signf(place.z)
	var doorway := Vector3(place.x, .025, direction * 2.53)
	var hall := Vector3(place.x, .025, 0.0)
	if absf(start.z) < absf(doorway.z):
		return PackedVector3Array([start, Vector3(place.x, .025, start.z), hall])

	# Connect the doorway and furniture corners with clear, room-contained segments.
	var room_floor := Rect2(place.x - 3.13, minf(doorway.z, direction * 6.36), 6.26, 6.36 - absf(doorway.z))
	var blockers: Array[AABB] = []
	var corners: Array[Vector3] = [start, doorway]
	for obstacle in furniture:
		if not room_floor.intersects(obstacle):
			continue
		blockers.append(AABB(Vector3(obstacle.position.x, 0, obstacle.position.y),
			Vector3(obstacle.size.x, 1, obstacle.size.y)))
		var clearance := obstacle.grow(.045)
		for point: Vector2 in [clearance.position, clearance.end,
				Vector2(clearance.position.x, clearance.end.y), Vector2(clearance.end.x, clearance.position.y)]:
			if room_floor.has_point(point):
				corners.append(Vector3(point.x, .025, point.y))

	var graph := AStar3D.new()
	for i in range(corners.size()):
		graph.add_point(i, corners[i])
		for j in range(i):
			var blocked := false
			for box in blockers:
				if box.intersects_segment(corners[i], corners[j]) != null:
					blocked = true
					break
			if not blocked:
				graph.connect_points(i,j)
	var path := graph.get_point_path(0,1)
	if not path.is_empty():
		path.append(hall)
	return path


func begin_scuttle() -> void:
	scuttle_route = make_scuttle_route(cinema_room, player.position)
	var distance := 0.0
	for i in range(1, scuttle_route.size()):
		distance += scuttle_route[i - 1].distance_to(scuttle_route[i])
	if not scuttle_route.is_empty():
		scuttle_route.remove_at(0)
	scuttle_speed = minf(SCUTTLE_SPEED, distance / SCUTTLE_TIME)


func eviction_tick(delta: float) -> void:
	cinema_time += delta
	var facing: Vector3 = Vector3(.48,0,.87)
	var motion := Vector3.ZERO
	var mood := ""
	match cinema:
		"arrival":
			facing = speaker.position-player.position
			if cinema_time >= VISITOR_ARRIVAL_TIME:
				cinema = "speech"
				cinema_time = 0
				speaker.set_pose("talking", player.position - speaker.position)
				pop_text.text = scene_line
				pop.size = Vector2(260,0)
				pop.show()
		"speech":
			facing = speaker.position-player.position
			mood = "panicked"
			speaker.set_pose("talking", player.position - speaker.position)
			if cinema_time >= 3.0:
				pop.hide()
				cinema = "scuttle"
				cinema_time = 0
				speaker.set_foreground(false)
				begin_scuttle()
				banner.text = "Evicted!"
				bench.sounds.feedback("evicted")
				room = ""
		"scuttle":
			var old: Vector3 = player.position
			var remaining := scuttle_speed * delta
			while remaining > 0.0 and not scuttle_route.is_empty():
				var waypoint := scuttle_route[0]
				var distance := player.position.distance_to(waypoint)
				player.position = player.position.move_toward(waypoint, remaining)
				if distance > remaining:
					break
				remaining -= distance
				scuttle_route.remove_at(0)
			motion = player.position-old
			facing = motion
			mood = "dash"
			if cinema_time >= SCUTTLE_TIME and scuttle_route.is_empty():
				cinema = "sad"
				cinema_time = 0
		"sad":
			mood = "pleading"
			if cinema_time >= pleading_duration():
				# Normally the scuttle is already in the hall; recover only if its route failed.
				if absf(player.position.z) > hall_edge(player.position.z):
					player.position = Vector3(points[cinema_room].x,.025,0)
				route.clear()
				destination = ""
				room = ""
				visit_room = ""
				visit_until = 0.0
				scuttle_route.clear()
				scuttle_speed = 0.0
				task_reaction = ""
				task_reaction_time = 0.0
				cinema = ""
				cinema_room = ""
				update_cart(Vector3.ZERO)
				mood = ""
				facing = Vector3.ZERO
				banner.text = ""
				header.show()
				room_bar.show()
				toast.show()
				star_status.show()
				show_notice("Your work is still there when the room reopens.",3.2)
	player.pose(facing,motion.length(),delta,mood)


func pleading_duration() -> float:
	return maxf(1.0, bench.sounds.eviction_cue_length() - SCUTTLE_TIME + .06)


func finish(outcome: String) -> void:
	if ended:
		return
	ended = true
	if outcome == "closed":
		game.evictions += 1
	DirAccess.remove_absolute(checkpoint_path())
	close_station()
	route.clear()
	pop.hide()
	if is_instance_valid(speaker):
		speaker.set_foreground(false)
	cinema = ""
	cinema_room = ""
	banner.hide()
	save_result(outcome)
	if outcome == "full":
		# Keep the ending pose visible beside the tree.
		player.position = points["X"] + Vector3(.60, .025, -1.40)
	show_cover(outcome)
	bench.sounds.update_printer("",0.0)
	bench.sounds.feedback("success" if outcome == "full" else "failure")
	refresh_camera(1)


func checkpoint_path() -> String:
	return "user://active-christmas-night.save" if current_save.is_empty() else current_save+".resume"


func read_checkpoint() -> Dictionary:
	var file := FileAccess.open(checkpoint_path(),FileAccess.READ)
	if file == null:
		return {}
	var result: Variant = file.get_var(false)
	file.close()
	if result is Dictionary and result.get("version") == 1 and result.has_all(
			["night","star_searched","printer_state","hall_x"]):
		return result
	return {}


func save_checkpoint() -> void:
	if not started or ended:
		return
	var path := checkpoint_path()
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		return
	file.store_var({"version":1,"night":game.checkpoint(),"star_searched":star_searched,
		"printer_state":printer_rng.state,"hall_x":player.position.x,"overtime":overtime})
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if written:
		DirAccess.rename_absolute(path+".tmp",path)


func elapsed_seconds() -> int:
	return floori(float(game.clock) + overtime)


func remaining_service_station() -> String:
	if not game.room_goal_met():
		return ""
	var clean: bool = game.finished.has("paws")
	var printed: bool = game.finished.has("printout")
	if clean and not printed and game.sheet.has("sent"):
		return "P"
	if printed and not clean:
		return "S"
	return ""


func save_result(outcome: String) -> void:
	var result: Dictionary = {"seed":game.run_seed,"rooms":game.room_count(),
		"tasks":game.finished.size(),"star":game.has_star,"elapsed":elapsed_seconds(),"ending":outcome,
		"evictions":game.evictions}
	var path := "user://christmas-runs.json" if current_save.is_empty() else current_save
	var existing: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else []
	var history: Array = existing if existing is Array else []
	history.push_front(result)
	if history.size() > 12:
		history.resize(12)
	var handle := FileAccess.open(path,FileAccess.WRITE)
	if handle != null:
		handle.store_string(JSON.stringify(history))
		handle.close()
	if server.is_empty():
		return
	var request := HTTPRequest.new()
	request.timeout = 3.0
	add_child(request)
	request.request_completed.connect(func(_code, _status, _heads, _body): request.queue_free())
	var body := {"id":"godot-%d-%d" % [Time.get_unix_time_from_system(),randi()],
		"seed":game.run_seed,"completed":game.finished.size(),"star":game.has_star,
		"elapsed":elapsed_seconds(),"ending":outcome,"edition":"room_credit",
		"rooms":game.room_count(),"clean_paws":game.finished.has("paws"),"printed":game.finished.has("printout")}
	if request.request(server+"/api/runs",["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(body)) != OK:
		request.queue_free()


func _process(delta: float) -> void:
	if not started or ended:
		return
	if not closing:
		var to_close := maxf(0.0,float(game.rules.duration)-game.clock)
		var reserved := destination if game.open_rooms.has(destination) else ""
		var protected_room := reserved if not reserved.is_empty() else visit_room
		var protected_until := INF if not reserved.is_empty() else visit_until
		for id: String in game.bookings(minf(delta,to_close),protected_room,protected_until):
			begin_arrival(id)
		printer_tick()
		if game.clock >= float(game.rules.duration):
			var ending: String = game.ending()
			if game.has_star and ending == "full":
				finish(ending)
				return
			if cinema.is_empty():
				if not start_closing(ending):
					return
	else:
		overtime += delta
		if game.has_star and task_end_delay <= 0.0 and game.ending() == "full":
			finish("full")
			return
	bench.sounds.update_printer(game.printer,delta)
	visit_tick(delta)
	if not cinema.is_empty():
		eviction_tick(delta)
	elif bench.visible:
		bench.advance(delta)
		show_task_raccoon()
	else:
		walking(delta)
	task_reaction_time = maxf(0.0, task_reaction_time - delta)
	if task_end_delay > 0:
		task_end_delay -= delta
		if task_end_delay <= 0:
			return_desk()
	var second := floori(game.clock)
	if second != displayed_second:
		displayed_second = second
		refresh_hud()
	if second / 4.0 >= checkpoint_second + 1:
		checkpoint_second = floori(second / 4.0)
		save_checkpoint()
	if notice_remaining > 0:
		notice_remaining -= delta
	elif toast.text == notice:
		toast.text = "WASD / arrows  ·  Click a room, or walk to its door and press E"
	refresh_camera(delta)
	refresh_room_privacy()


func start_closing(ending: String) -> bool:
	var service := remaining_service_station()
	if ending.is_empty() and service.is_empty():
		finish("closed")
		return false
	closing = true
	if service == "P":
		game.printer = "output"
		game.printer_at = INF
	var from := station
	if not service.is_empty() and from == service:
		if service == "P" and active_task != "pages":
			return_desk()
	elif service.is_empty() or destination != service:
		close_station()
		route.clear()
		destination = ""
		if not from.is_empty() and from != "X":
			exit_walk(from)
	show_notice({"P":"Collect your printout. It’s the last thing you need.",
		"S":"Clean your paws at the front desk. It’s the last thing you need."}.get(service,
		"Closing time. Take your cart to the front exit."),8)
	refresh_hud()
	save_checkpoint()
	return true


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST] and is_instance_valid(bench):
		bench.cancel_drag()
		save_checkpoint()


func _exit_tree() -> void:
	if is_instance_valid(props):
		props.free()
