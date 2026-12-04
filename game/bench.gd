extends Node3D

signal updated(text: String, count: int, total: int)
signal completed
signal found_star
signal committed

const SERIF = preload("res://assets/alegreya-bold.ttf")
const JOBS = preload("res://game/jobs.gd")
const NIGHT = preload("res://game/night.gd")
const TreeStar = preload("res://game/tree_star.gd")
const TaskSounds = preload("res://game/task_sounds.gd")
const DROP_SOUNDS := {"books":"thud", "lining":"paper", "pages":"paper", "postcard":"paper",
	"mail_trays":"paper", "mittens":"cloth", "satchel":"cloth", "blanket":"cloth", "batteries":"click"}
const ITEM_SOUNDS := {"pad":"paper", "house":"ceramic", "scarf":"cloth", "charger":"cloth",
	"beanie":"cloth", "stamp":"paper", "letter":"paper"}
const STAR_PLACES := {
	"A": [["cardboard","Moving box"],["stool","Under the stool"],["sleeve","Laptop sleeve"]],
	"B": [["book_green","Field guide"],["book_red","Paperback"],["book_rose","Notebook"]],
	"C": [["tin","Snack tin"],["mug","Behind the mug"],["thermos","Behind the thermos"]],
	"D": [["sleeve","Worksheet folder"],["stool","Under the stool"],["book_blue","Under the textbook"]],
	"E": [["gift","Gift box"],["house","Ceramic house"],["blanket","Under the wrapping"]],
	"F": [["crate","Large crate"],["crate_small","Small crate"],["blanket","Folded blanket"]],
	"G": [["mail_tray","Mail tray"],["mail_envelope","Under the card"],["cardboard","Parcel box"]],
	"H": [["satchel","Satchel"],["beanie","Under the beanie"],["lantern","Behind the lantern"]],
}
const TABLE_Y := .12
const ITEM_Y := .20
const LANTERN_CENTER := Vector3(1.80, TABLE_Y, -.05)
const FOCUS_COLOR := Color("#fae9a7")
const DESTINATION_COLOR := Color("#a6c7a0")
const Folding = preload("res://game/folding.gd")
const Craft = preload("res://game/craft.gd")
const Washing = preload("res://game/washing.gd")
const LINER_SHADER = preload("res://game/lining.gdshader")
const CRATE_SCALE := 2.42
const CRATE_HEIGHT := CRATE_SCALE * .53
const MEDIUM_CRATE_Y := TABLE_Y + .134
const SMALL_CRATE_Y := MEDIUM_CRATE_Y + .105
const LINER_SURFACE_Y := SMALL_CRATE_Y + .063 * CRATE_HEIGHT + .006
const GIFT_LID_Y := TABLE_Y + .4235 * 2.04
const TISSUE_Y := .271
const TISSUE_HEIGHT_SCALE := .44
const CARRY_CLEARANCE := .10
const LINER_COLOR := {
	"cream":Color("#e8d8b7"), "rose":Color("#c87c7d"), "blue":Color("#7799ad"),
	"green":Color("#8bad84"), "kraft":Color("#a57654"), "lilac":Color("#ad9abd"),
}

var camera: Camera3D
var models: Node3D
var worktop: Node3D
var sounds: TaskSounds
var contents: Node3D
var task := ""
var stage: Dictionary
var placed: Dictionary
var items: Dictionary = {}
var targets: Dictionary = {}
var markers: Dictionary = {}
var item_home: Dictionary = {}
var item_types: Dictionary = {}
var item_labels: Dictionary = {}
var item_flipped: Dictionary = {}
var search_models: Array[Node3D] = []
var search_labels: Array[Label3D] = []
var selected := ""
var held := ""
var hover := ""
var start_mouse := Vector2.ZERO
var offset := Vector2.ZERO
var moved := false
var drag_height := 0.0
var seating: Tween
var seated_piece: Node3D
var seated_y := 0.0
var liner_pieces: Array[PackedVector2Array] = []
var liner_slots: Dictionary[String, MeshInstance3D] = {}
var craft: Craft
var folding: Folding
var washing: Washing
var correct_star := -1
var revealed_star: Node3D
var star_search: Dictionary


func initialize(asset_library: Node3D, view: Camera3D) -> void:
	models = asset_library
	camera = view
	sounds = TaskSounds.new()
	add_child(sounds)
	for food: String in ["croissant","pretzel","apple"]:
		for part: MeshInstance3D in models.get_node(food).find_children("*","MeshInstance3D",true,false):
			var paint := part.get_active_material(0) as StandardMaterial3D
			if paint != null and part.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR:
				paint.vertex_color_use_as_albedo = true
	position = Vector3(39, 0, 0)
	worktop = prop("worktop",Vector3.ZERO,1.0,self)
	hide()


func mesh_box(at: Vector3, dims: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dims
	node.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .86
	node.material_override = material
	node.position = at
	return node


func prop(kind: String, at: Vector3, scale_factor := 1.0, parent: Node3D = null) -> Node3D:
	var node: Node3D
	if kind == "tree_star":
		node = TreeStar.new()
	else:
		var source := models.get_node(NodePath(kind)) as Node3D
		node = source.duplicate() as Node3D
	(parent if parent != null else contents).add_child(node)
	node.position = at
	node.scale = Vector3.ONE * scale_factor
	return node


func clear() -> void:
	sounds.set_pouring(false)
	worktop.show()
	finish_seating()
	if is_instance_valid(contents):
		remove_child(contents)
		contents.queue_free()
	folding = null
	washing = null
	craft = null
	items.clear()
	targets.clear()
	markers.clear()
	item_home.clear()
	item_types.clear()
	item_labels.clear()
	item_flipped.clear()
	liner_slots.clear()
	search_models.clear()
	search_labels.clear()
	revealed_star = null
	selected = ""
	held = ""
	hover = ""
	contents = Node3D.new()
	add_child(contents)


func open_job(id: String, draft: Dictionary, run_seed: int) -> void:
	clear()
	show()
	task = id
	placed = draft.placed
	if id == "paws":
		worktop.hide()
		washing = Washing.new()
		washing.setup(self,placed)
		updated.emit("Click the blue pump to dispense sanitizer." if not placed.has("wash_time")
			else washing.status,0,0)
		return
	# A carton padded in the earlier recipe can resume directly at the new sealing step.
	if id == "parcel" and draft.step == 1 and placed.has_all(["pad","letter"]):
		draft.step = 2
		draft.placed = {}
		placed = draft.placed
	stage = JOBS.stages(id,run_seed)[draft.step]
	var scene: String = stage.scene
	if scene == "craft":
		craft = Craft.new()
		var legacy := placed.size() if stage.kind == "gild" and not placed.has("craft") else 0
		if not placed.has("craft"):
			placed["craft"] = {}
		if stage.kind == "paint_ball" and not placed.craft.has("paint_ball"):
			placed["craft"] = {"paint_ball":true}
		craft.setup(self,stage.kind,placed.craft,legacy,run_seed)
		updated.emit(craft.instruction(),craft.phase,craft.step_count())
		return
	if scene == "fold":
		folding = Folding.new()
		contents.add_child(folding)
		folding.position = Vector3(0,.24,0)
		folding.build(stage.paper,not String(stage.prop_name).is_empty(),placed)
		if not String(stage.prop_name).is_empty():
			prop(stage.prop_name,folding.position + Vector3.UP*.065,1.58)
		updated.emit(stage.prompt,placed.size(),4)
		return
	var slots: Array = stage.slots
	if scene == "lining":
		liner_pieces = lining_pattern(run_seed)
	draw_scene(scene)
	for i in range(slots.size()):
		var info: Array = slots[i]
		var key: String = info[0]
		var where := slot_position(scene, i, slots.size())
		targets[key] = where
		if scene == "lining":
			# The guide and the fitted scrap share one flat mesh at the bottom of the crate.
			liner_slots[key] = liner_mesh(i,where,info[2][0],not placed.has(key))
		elif placed.has(key):
			fit_piece(key, placed[key])
		else:
			draw_marker(key, where, get_slot_radius(scene), str(info[1]))
	var available: Array = stage.items
	var layout := RandomNumberGenerator.new()
	layout.seed = run_seed ^ id.hash() ^ (int(draft.step) * 6919)
	for i in range(available.size()):
		var info: Array = available[i]
		var key: String = info[0]
		if key in placed.values():
			continue
		var where := source_position(i, available.size())
		if scene == "books":
			where = Vector3(-3.52+.81*i,.39,-.23)
		elif available.size() > 1:
			where += Vector3(layout.randf_range(-.095,.095),0,layout.randf_range(-.12,.12))
		item_home[key] = where
		item_types[key] = info[1]
		var node: Node3D
		if scene == "lining":
			node = loose_liner(key,where)
		elif scene == "gift_box" and key == "lid":
			node = gift_lid(where, .52)
		else:
			node = prop(info[1],where,source_scale(scene,info[1]))
			if scene in ["gift_box","parcel"] and key == "pad":
				node.scale.y = TISSUE_HEIGHT_SCALE
		node.rotation.y = layout.randf_range(-.31,.31)
		if scene == "books":
			node.rotation.y = -.08
		elif scene == "batteries":
			item_flipped[key] = key == "two"
			node.rotation.y = PI if item_flipped[key] else 0.0
		items[key] = node
		var top := .29
		if info[1] in ["crate_medium", "crate_small", "kettle", "juice", "stool", "mug"]:
			top = .45
		var caption: String = info[2]
		var caption_at := where + Vector3(0, top, .50)
		if scene == "books":
			caption = "%s - %s" % [String(info[3]).capitalize(),caption]
			caption_at.z += .18 if i % 2 == 0 else .54
		var caption_size := 19 if scene == "books" else (23 if available.size() > 3 else 29)
		var item_label := word(caption, caption_at, caption_size)
		if scene == "books":
			item_label.pixel_size = .0065
		item_labels[key] = item_label
	updated.emit(stage.prompt, placed.size(), slots.size())


func draw_scene(scene: String) -> void:
	var center := Vector3(1.80, TABLE_Y, -.05)
	match scene:
		"nest":
			nested_crate("crate",center)
		"lining":
			nested_crate("crate",center)
			nested_crate("crate_medium",Vector3(center.x,MEDIUM_CRATE_Y,center.z))
			nested_crate("crate_small",Vector3(center.x,SMALL_CRATE_Y,center.z))
		"cardboard", "cardboard_closed", "gift_box":
			prop("cardboard", center, 2.04)
			if scene == "cardboard_closed":
				var cover := mesh_box(center + Vector3(0,.82,0), Vector3(2.50,.083,1.68), Color("#caa579"))
				contents.add_child(cover)
				contents.add_child(mesh_box(center + Vector3(0,.87,0), Vector3(.035,.014,1.64), Color("#714e3d")))
		"tin":
			prop("tin", center, 2.10)
			for x in [-.43,.45]:
				contents.add_child(mesh_box(center+Vector3(x,.247,.03),Vector3(.038,.25,1.04),Color("#a9b9a6")))
		"coaster":
			prop("tea_saucer",center,1.95)
		"thermos":
			prop("tea_flask",center,1.55)
		"cable":
			prop("coil", Vector3(-1.93,TABLE_Y,.08), 1.65)
		"sleeve":
			prop("sleeve", center, 2.54)
		"books":
			prop("mail_tray",center,1.78).rotation.y = PI
			contents.add_child(mesh_box(Vector3(-2.28,.27,-.21),Vector3(3.42,.22,1.07),Color("#946848")))
			contents.add_child(mesh_box(Vector3(-2.28,.51,-.75),Vector3(3.42,.65,.12),Color("#70533c")))
			for x in [-3.98,-.58]:
				contents.add_child(mesh_box(Vector3(x,.48,-.25),Vector3(.09,.57,1.04),Color("#70533c")))
		"blanket", "gift_scarf":
			prop("blanket", center, 2.14)
		"gift_book":
			prop("book_red", center, 1.72)
		"ornament_joined":
			prop("ornament_half", center + Vector3(-.21,0,0), 1.58)
			prop("ornament_half", center + Vector3(.21,0,0), 1.58)
		"staple":
			for i in range(3):
				prop("paper",center + Vector3(0,.055*i,.03*i),1.59)
		"pages":
			prop("printer", center + Vector3(0,0,-1.34), 1.08).rotation.y = PI
			prop("mail_tray",center+Vector3(0,0,.34),1.71).rotation.y = PI
		"jam":
			prop("printer",Vector3(-1.91,TABLE_Y,-.89),1.53).rotation.y = PI
			prop("mail_tray",center+Vector3(0,0,.34),1.71).rotation.y = PI
		"postcard":
			prop("envelope_face", center, 3.52)
			prop("mail_envelope",center+Vector3(-.34,.047,-1.18),1.54).rotation.y = -.16
		"mail_trays":
			for i in range(3):
				prop("mail_tray",slot_position(scene,i,3)-Vector3.UP*.16,1.32)
		"parcel":
			prop("cardboard",center,2.04)
		"mittens":
			for i in range(stage.slots.size()):
				var fixed_model: String = stage.slots[i][3]
				var offset_x := -.65 if fixed_model.ends_with("_mate") else .65
				prop(fixed_model,slot_position(scene,i,4)+Vector3(offset_x,0,0),1.03)
		"satchel":
			prop("satchel",center,1.74)
			contents.add_child(mesh_box(center+Vector3(0,.408,0),Vector3(.065,.274,1.07),Color("#b99776")))
		"batteries":
			prop("lantern",center+Vector3(.88,0,-.40),1.50)
			contents.add_child(mesh_box(center+Vector3(-.28,.07,.22),Vector3(1.05,.12,1.22),Color("#39433b")))
			for side in [-1,1]:
				for end in [-1,1]:
					var contact := center+Vector3(-.28+end*.39,.145,.22+side*.29)
					contents.add_child(mesh_box(contact,Vector3(.070,.13,.21),Color("#d8a15b") if side==end else Color("#999f98")))
				word("+" if side==1 else "−",center+Vector3(.31,.15,.22+side*.29),23)
				word("+" if side==-1 else "−",center+Vector3(-.88,.15,.22+side*.29),23)
		"lantern_test":
			prop("lantern",LANTERN_CENTER,1.84)


func slot_position(scene: String, i: int, n: int) -> Vector3:
	var center := Vector3(1.80, TABLE_Y + .06, -.05)
	match scene:
		"lining":
			return Vector3(center.x + (-.37 if i % 2 == 0 else .37),
				LINER_SURFACE_Y, center.z + (-.25 if i < 2 else .25))
		"nest":
			return Vector3(center.x,MEDIUM_CRATE_Y if i == 0 else SMALL_CRATE_Y,center.z)
		"cardboard", "gift_book", "ornament":
			return center + Vector3((i*2-1)*.51, .48 if scene == "cardboard" else .12, 0)
		"sleeve":
			return Vector3(center.x + (i*2-1)*.51,.495,center.z)
		"cardboard_closed":
			return center + Vector3(0,.83,0)
		"coaster":
			return Vector3(center.x,.236,center.z)
		"thermos":
			return Vector3(center.x,TABLE_Y + .667 * 1.55,center.z)
		"gift_box":
			return Vector3(center.x,[TISSUE_Y,.407,GIFT_LID_Y][i],center.z)
		"blanket", "gift_scarf":
			return center + Vector3(0,.29+.24*i,0)
		"books":
			return Vector3(center.x,.333,center.z)
		"ornament_joined":
			return center + Vector3(0,.29,-.30)
		"staple":
			return center + Vector3(-.34,.17,-.40)
		"pages", "jam":
			return Vector3(center.x,.324+i*.035,center.z+.34)
		"tin":
			return center + [Vector3(-.83,.158,-.09),Vector3(.02,.158,.03),Vector3(.83,.158,-.09)][i]
		"postcard":
			return center + [Vector3(-.29,.27,.12),Vector3(.78,.27,-.48)][i]
		"mail_trays":
			return center + [Vector3(-.62,.12,-.65),Vector3(.65,.12,-.65),Vector3(.02,.12,.72)][i]
		"parcel":
			return Vector3(center.x,TISSUE_Y if i == 0 else .472,center.z)
		"mittens":
			var pair_center: Vector3 = [Vector3(-.855,0,-.72),Vector3(.575,0,-.72),
				Vector3(-.855,0,.64),Vector3(.575,0,.64)][i]
			var target_side := .325 if String(stage.slots[i][3]).ends_with("_mate") else -.325
			return center + pair_center + Vector3(target_side,0,0)
		"satchel":
			return Vector3(center.x + (-.49 if i == 0 else .52),.404,center.z)
		"batteries":
			return center + Vector3(-.28,.073,-.075+.58*i)
	return center + Vector3((float(i)-(n-1)*.5)*.75,0,0)


func get_slot_radius(scene: String) -> float:
	return .29 if scene in ["lining","batteries","postcard"] else .42


func paper_edge(a: Vector2, b: Vector2, rng: RandomNumberGenerator, roughness: float) -> PackedVector2Array:
	var path := PackedVector2Array([a])
	var across := (b-a).orthogonal().normalized()
	for i in range(1,9):
		path.append(a.lerp(b, i/9.0) + across*rng.randf_range(-roughness,roughness))
	path.append(b)
	return path


func reversed_edge(edge: PackedVector2Array) -> PackedVector2Array:
	var copy := edge.duplicate()
	copy.reverse()
	return copy


func lining_pattern(run_seed: int) -> Array[PackedVector2Array]:
	var paper := RandomNumberGenerator.new()
	paper.seed = run_seed ^ 0x59be2
	var tl := Vector2(-.662,-.49)
	var top_right := Vector2(.662,-.49)
	var bl := Vector2(-.662,.49)
	var br := Vector2(.662,.49)
	var top := Vector2(paper.randf_range(-.12,.12),tl.y)
	var bottom := Vector2(paper.randf_range(-.12,.12),bl.y)
	var left := Vector2(tl.x,paper.randf_range(-.08,.08))
	var right := Vector2(top_right.x,paper.randf_range(-.08,.08))
	var joint := Vector2(paper.randf_range(-.10,.10),paper.randf_range(-.09,.09))
	var north := paper_edge(top,joint,paper,.048)
	var south := paper_edge(joint,bottom,paper,.048)
	var west := paper_edge(left,joint,paper,.040)
	var east := paper_edge(joint,right,paper,.040)
	var boundaries := [
		[paper_edge(tl,top,paper,.012),north,reversed_edge(west),paper_edge(left,tl,paper,.009)],
		[paper_edge(top,top_right,paper,.012),paper_edge(top_right,right,paper,.009),reversed_edge(east),reversed_edge(north)],
		[west,south,paper_edge(bottom,bl,paper,.012),paper_edge(bl,left,paper,.009)],
		[east,paper_edge(right,br,paper,.009),paper_edge(br,bottom,paper,.012),reversed_edge(south)],
	]
	var polygons: Array[PackedVector2Array] = []
	for i in range(boundaries.size()):
		var polygon := PackedVector2Array()
		var center := slot_position("lining",i,4)-Vector3(1.80,0,-.05)
		for edge: PackedVector2Array in boundaries[i]:
			for point in edge.slice(0,edge.size()-1):
				polygon.append(point-Vector2(center.x,center.z))
		polygons.append(polygon)
	return polygons


func loose_liner(item: String, where: Vector3) -> MeshInstance3D:
	for i in range(stage.slots.size()):
		if item in stage.slots[i][2]:
			return liner_mesh(i,where,item,false,true)
	var extra := liner_mesh(absi(item.hash())%liner_pieces.size(),where,item,false,true)
	extra.scale.x = .75
	return extra


func liner_mesh(index: int, where: Vector3, item: String, guide := false, loose := false) -> MeshInstance3D:
	var polygon := liner_pieces[index]
	var triangles := Geometry2D.triangulate_polygon(polygon)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in triangles:
		var point := polygon[i]
		var curl := .045*pow(absf(point.x)/.63,2.0) if loose else 0.0
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(point.x,curl,point.y))
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.material_override = liner_material(item,guide)
	node.position = where
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contents.add_child(node)
	return node


func liner_material(item: String, guide: bool) -> Material:
	var tint: Color = LINER_COLOR[item]
	if guide:
		var guide_material := StandardMaterial3D.new()
		guide_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		guide_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		guide_material.albedo_color = Color(tint,.40)
		guide_material.roughness = .96
		return guide_material
	var material := ShaderMaterial.new()
	material.shader = LINER_SHADER
	material.set_shader_parameter("paper_ink",tint)
	return material


func source_position(i: int, n: int) -> Vector3:
	if n == 1:
		return Vector3(-1.93, ITEM_Y, .0)
	if n == 2:
		return Vector3(-2.77 + 1.65*i, ITEM_Y, .0)
	if n > 4:
		return Vector3(-3.10+1.13*(i%3),ITEM_Y,-.80+1.64*floorf(i/3.0))
	return Vector3(-2.75+1.62*(i%2), ITEM_Y, -.80+1.64*floorf(i/2.0))


func source_scale(scene: String, kind: String) -> float:
	if scene == "nest":
		return 1.42
	if kind.begins_with("stamp_"):
		return 1.62
	if kind.begins_with("scrap"):
		return 1.52
	if scene == "tin":
		return .96
	if kind == "parcel_tissue":
		return .81
	if kind == "gift" or kind == "paper":
		return .91
	return 1.18


func word(message: String, at: Vector3, point_size: int) -> Label3D:
	if message.is_empty():
		return null
	var label := Label3D.new()
	label.text = message
	label.font = SERIF
	label.font_size = point_size
	label.pixel_size = .008
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color("#fff0d2")
	label.outline_modulate = Color("#2d2929")
	label.outline_size = 8
	label.position = at
	contents.add_child(label)
	return label


func draw_marker(key: String, at: Vector3, radius: float, title: String) -> void:
	if not slot_enabled(key):
		return
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - .025
	mesh.outer_radius = radius
	mesh.rings = 32
	mesh.ring_segments = 12
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = DESTINATION_COLOR
	node.material_override = material
	node.position = at + Vector3.UP * .02
	contents.add_child(node)
	markers[key] = node
	var caption: Label3D
	if stage.scene in ["gift_box","parcel"]:
		material.no_depth_test = true
		material.albedo_color = FOCUS_COLOR
		caption = word(title,at+Vector3(0,.30,.69),25)
	elif not title.is_empty() and stage.scene not in ["nest","pages","blanket","gift_box","gift_scarf","parcel","mittens"]:
		var caption_size := 21 if stage.scene == "satchel" else 25
		caption = word(title,at+Vector3(0,.074,.49),caption_size)
	if caption != null:
		node.set_meta("caption",caption)


func fit_piece(slot: String, item: String, animate := false) -> void:
	if stage.scene == "lining":
		liner_slots[slot].material_override = liner_material(item,false)
		return
	var mapping: Array = stage.items
	for info: Array in mapping:
		if info[0] != item:
			continue
		var where: Vector3 = targets[slot]
		var carry_y := carry_plane() if animate else where.y
		var base := 1.0
		match String(stage.scene):
			"cardboard": base = 1.47
			"pages": base = 1.10
			"postcard": base = 1.5 if slot == "stamp" else 1.0
			"batteries": base = 1.63
		var node: Node3D
		if stage.scene == "nest":
			node = nested_crate(info[1],where)
		elif stage.scene == "gift_box" and slot == "lid":
			node = gift_lid(where)
		else:
			node = prop(info[1], where, base)
			if stage.scene in ["gift_box","parcel"] and slot == "pad":
				node.scale.y = TISSUE_HEIGHT_SCALE
		if stage.scene == "postcard" and slot == "address":
			word(info[2],where+Vector3(0,.20,0),21)
		if stage.scene == "pages":
			node.rotation.y = -.045 * float(item)
		elif stage.scene == "batteries":
			node.rotation.y = PI if slot == "left" else 0.0
		elif stage.scene == "postcard" and slot == "stamp":
			node.rotation.y = -.13
		if not animate:
			return
		node.position.y = maxf(carry_y,where.y + CARRY_CLEARANCE)
		seated_piece = node
		seated_y = where.y
		seating = node.create_tween()
		var duration := clampf((node.position.y - where.y) * .36,.18,.29)
		seating.tween_property(node,"position:y",where.y,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		return


func finish_seating() -> void:
	if seating != null and seating.is_running():
		seating.kill()
		seated_piece.position.y = seated_y
	seating = null
	seated_piece = null


func carry_plane(excluded: Node3D = null) -> float:
	var top := .30
	var to_bench := global_transform.affine_inverse()
	for mesh: MeshInstance3D in contents.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree() or mesh == excluded or (excluded != null and excluded.is_ancestor_of(mesh)):
			continue
		var bounds: AABB = (to_bench * mesh.global_transform) * mesh.get_aabb()
		top = maxf(top,bounds.end.y)
	return top + CARRY_CLEARANCE


func nested_crate(kind: String, at: Vector3) -> Node3D:
	var crate := prop(kind,at,CRATE_SCALE)
	# Leave a gap between the outer faces and the receiving crate's corner posts.
	var width := {"crate_medium":.97,"crate_small":.94}.get(kind,1.0) as float
	crate.scale = Vector3(CRATE_SCALE * width,CRATE_HEIGHT,CRATE_SCALE * width)
	return crate


func gift_lid(at: Vector3, width := 1.0) -> Node3D:
	var lid := prop("gift",at)
	lid.get_node("Gift box").free()
	for part: Node3D in lid.get_children():
		part.position.y -= .344
	lid.scale = Vector3(3.78 * width,.84,2.92 * width)
	return lid


func slot_enabled(key: String) -> bool:
	if not stage.ordered:
		return true
	for row: Array in stage.slots:
		if not placed.has(row[0]):
			return key == row[0]
	return false


func project_mouse(point: Vector2, y: float) -> Variant:
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	var p: Variant = Plane(Vector3.UP, y).intersects_ray(origin, ray)
	if p == null:
		return null
	return p - global_position


func nearest_item(point: Vector2) -> String:
	var best := ""
	var measure := .69
	for key: String in items:
		var node: Node3D = items[key]
		var subject: Vector3 = node.position
		var hit: Variant = project_mouse(point, subject.y + .16)
		if hit == null:
			continue
		var d: float = Vector2(hit.x - subject.x, hit.z - subject.z).length()
		if d < measure:
			best = key
			measure = d
	return best


func nearest_target(point: Vector2) -> String:
	var best := ""
	var distance := .43 if stage.scene in ["lining","batteries","postcard"] else .65
	for key: String in targets:
		if placed.has(key) or not slot_enabled(key):
			continue
		var target: Vector3 = targets[key]
		var h: Variant = project_mouse(point, target.y)
		if h == null:
			continue
		var current: float = Vector2(target.x - h.x, target.z - h.z).length()
		if current < distance:
			distance = current
			best = key
	return best


func cancel_drag() -> void:
	sounds.set_pouring(false)
	if craft != null:
		if craft.bauble != null and craft.down:
			craft.park_paint_brush()
		craft.down = false
	if items.has(held):
		items[held].position = item_home[held]
	held = ""
	moved = false
	for marker: MeshInstance3D in markers.values():
		marker.material_override.albedo_color = DESTINATION_COLOR
	hover = ""


func screen_hits_label(point: Vector2, target: Label3D, radius: float) -> bool:
	return is_instance_valid(target) and point.distance_to(camera.unproject_position(target.global_position)) < radius


func input_at(event: InputEvent) -> void:
	if craft != null:
		if event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
			var motion := event is InputEventMouseMotion
			if craft.bauble != null:
				craft.paint_ball_input(event.position, not motion and event.pressed, motion)
				return
			var hit: Variant = project_mouse(event.position,craft.height)
			if event is InputEventMouseButton and event.pressed and craft.uses_wrap_guides() and not craft.done:
				var path: PackedVector2Array = craft.paths[craft.phase]
				if screen_hits_label(event.position,craft.start_label,36.0):
					hit = craft.at(path[craft.index])
				elif screen_hits_label(event.position,craft.end_label,36.0):
					hit = craft.at(path[-1])
			if hit != null:
				craft.event(Vector2(hit.x,hit.z),not motion and event.pressed,motion)

		return
	if task == "lantern" and stage.get("scene","") == "batteries":
		var rotates: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R) or (
			event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN])
		var cell := held if not held.is_empty() else selected
		if rotates and items.has(cell):
			item_flipped[cell] = not item_flipped[cell]
			items[cell].rotation.y = PI if item_flipped[cell] else 0.0
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if task == "paws":
			if event.pressed:
				paw_input(event.position)
		elif task == "star":
			if event.pressed:
				search_star(event.position)
		elif folding != null:
			if event.pressed:
				for side: String in folding.hinges:
					if placed.has(side):
						continue
					var tab: Vector3 = folding.tabs[side].global_position
					var on_screen := camera.unproject_position(tab)
					var edge := camera.unproject_position(tab+camera.global_basis.x*.29)
					if event.position.distance_to(on_screen) <= edge.distance_to(on_screen):
						fold_side(side)
						break
			return
		elif stage.scene == "lantern_test":
			if event.pressed:
				test_lantern(event.position)
		elif event.pressed:
			begin_drag(event.position)
		else:
			end_drag(event.position)
	elif event is InputEventMouseMotion and not held.is_empty():
		move_drag(event.position)


func fold_side(side: String) -> void:
	if folding == null or not folding.hinges.has(side) or placed.has(side):
		return
	placed[side] = true
	sounds.hit("paper")
	if folding.tabs.has(side):
		folding.tabs[side].hide()
	committed.emit()
	updated.emit(stage.prompt,placed.size(),4)


func advance(delta: float) -> void:
	if craft != null and craft.advance(delta):
		craft = null
		completed.emit()
		return
	if folding != null and folding.settle(delta,placed):
		folding = null
		completed.emit()
	elif washing != null:
		var previous: String = washing.status
		var before := float(placed.get("wash_time",-1.0))
		if washing.update(delta):
			washing = null
			completed.emit()
		elif placed.has("wash_time"):
			var now: float = placed.wash_time
			if now > 1.94 and now < 4.59 and floori(before * 2.0) != floori(now * 2.0):
				sounds.hit("claw_scrub",170)
			if previous != washing.status:
				updated.emit(washing.status,0,0)


func begin_drag(point: Vector2) -> void:
	held = nearest_item(point)
	if held.is_empty():
		if not selected.is_empty():
			try_drop(selected, nearest_target(point))
		return
	start_mouse = point
	moved = false
	var subject: Vector3 = items[held].position
	var hit: Variant = project_mouse(point, subject.y + .16)
	offset = Vector2.ZERO if hit == null else Vector2(subject.x-hit.x, subject.z-hit.z)


func move_drag(point: Vector2) -> void:
	if not moved and start_mouse.distance_to(point) < 6:
		return
	if not moved:
		finish_seating()
		drag_height = carry_plane(items[held])
		if DROP_SOUNDS.get(stage.scene) in ["cloth","paper"]:
			sounds.hit(DROP_SOUNDS[stage.scene])
	moved = true
	var target := nearest_target(point)
	var hit: Variant = project_mouse(point, drag_height + .16)
	if hit != null:
		items[held].position = Vector3(hit.x+offset.x,drag_height,hit.z+offset.y)
	if hover != target:
		for key: String in markers:
			markers[key].material_override.albedo_color = FOCUS_COLOR if key == target else DESTINATION_COLOR
		hover = target


func end_drag(point: Vector2) -> void:
	if held.is_empty():
		return
	var key := held
	held = ""
	items[key].position = item_home[key]
	if moved:
		try_drop(key, nearest_target(point))
	else:
		selected = "" if selected == key else key
		var feedback: String = stage.prompt
		if not selected.is_empty():
			feedback = "Click the returns tray to place the selected book." if stage.scene == "books" else (
				"Pick a destination for %s." % String(item_types[key]).replace("_", " "))
		updated.emit(feedback,placed.size(),targets.size())


func try_drop(item: String, slot: String) -> void:
	if slot.is_empty():
		return
	var accepts := [slot]
	for row: Array in stage.slots:
		if row[0] == slot and row.size() > 2:
			accepts = row[2]
	if item not in accepts:
		var hint: String = stage.get("wrong","Look at how the shapes fit.")
		if stage.scene in ["gift_box","parcel"]:
			var caption: Label3D = markers[slot].get_meta("caption")
			hint = "Place "+caption.text.get_slice(". ",1).to_lower()+" first. Look for the gold ring."
		updated.emit(hint,placed.size(),targets.size())
		return
	if stage.scene == "batteries" and item_flipped[item] != (slot == "left"):
		updated.emit("Turn the cell with R or the mouse wheel. Gold goes against +.",placed.size(),targets.size())
		return
	finish_seating()
	placed[slot] = item
	sounds.hit(ITEM_SOUNDS.get(item,DROP_SOUNDS.get(stage.scene,"thud")))
	committed.emit()
	selected = ""
	var node: Node3D = items[item]
	node.hide()
	item_labels[item].hide()
	items.erase(item)
	if markers.has(slot):
		var marker: Node3D = markers[slot]
		marker.hide()
		if marker.has_meta("caption"):
			marker.get_meta("caption").hide()
	fit_piece(slot, item, true)
	if placed.size() == targets.size():
		updated.emit(stage.prompt, placed.size(), targets.size())
		completed.emit()
		return
	if stage.ordered:
		for i in range(stage.slots.size()):
			var row: Array = stage.slots[i]
			if not placed.has(row[0]):
				var pos: Vector3 = targets[row[0]]
				draw_marker(row[0], pos, get_slot_radius(stage.scene), row[1])
				break
	updated.emit(stage.prompt, placed.size(), targets.size())


func paw_input(point: Vector2) -> void:
	if washing == null or placed.has("wash_time"):
		return
	var handle := camera.unproject_position(washing.press_here.global_position)
	var edge := camera.unproject_position(washing.press_here.global_position+camera.global_basis.x*.38)
	if point.distance_to(handle) <= edge.distance_to(handle):
		placed.wash_time = 0.0
		sounds.hit("click")
		committed.emit()
		updated.emit("A little gel in one paw.",0,0)


func test_lantern(point: Vector2) -> void:
	var hit: Variant = project_mouse(point,.62)
	if hit == null or Vector2(hit.x-LANTERN_CENTER.x,hit.z-LANTERN_CENTER.z).length() > .77:
		return
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ffce79")
	glow.light_energy = 3.0
	glow.omni_range = 2.72
	glow.position = LANTERN_CENTER + Vector3(0,.74,.33)
	contents.add_child(glow)
	sounds.hit("click")
	completed.emit()


func open_star(room: String, index: int, searched: Dictionary) -> void:
	clear()
	show()
	task = "star"
	correct_star = index
	star_search = searched
	var places: Array = STAR_PLACES[room]
	for i in range(places.size()):
		var at := Vector3(-2.55 + 2.53*i, .18, 0)
		var model := prop(places[i][0], at, 1.51)
		model.rotation.y = -.21 + .20*i
		search_models.append(model)
		search_labels.append(word(("✓  " if searched.has(i) else "")+places[i][1], at + Vector3(0,.22,.66), 29))
	var searched_all := searched.size() == NIGHT.STAR_SPOT_COUNT
	updated.emit("You already checked all three hiding spots here." if searched_all else "Look under the objects in this room.",
		searched.size(), NIGHT.STAR_SPOT_COUNT)


func search_star(point: Vector2) -> void:
	if is_instance_valid(revealed_star):
		return
	var h: Variant = project_mouse(point, .33)
	if h == null or absf(h.z) > .83:
		return
	var i := clampi(roundi((h.x + 2.55)/2.53), 0, search_models.size() - 1)
	if absf(h.x-(-2.55+2.53*i)) > .80 or star_search.has(i):
		return
	var object := search_models[i]
	sounds.hit("thud")
	var resting := object.position
	var resting_tilt := object.rotation.x
	var raised := resting + Vector3(0,.35,-.32)
	var peek := object.create_tween().set_trans(Tween.TRANS_SINE)
	peek.tween_property(object,"position",raised,.20)
	peek.parallel().tween_property(object,"rotation:x",.32,.20)
	if i == correct_star:
		revealed_star = prop("tree_star", object.position + Vector3(0,.11,.05), .37)
		revealed_star.rotation.y = -.28
		revealed_star.hide()
		peek.tween_callback(func():
			revealed_star.show()
			sounds.hit("star_shimmer"))
		peek.tween_property(revealed_star,"position",Vector3(0,1.15,-1.05),.52).set_ease(Tween.EASE_OUT)
		peek.parallel().tween_property(revealed_star,"scale",Vector3.ONE*.90,.52)
		peek.parallel().tween_property(revealed_star,"rotation",Vector3(.28,.12,-.12),.52)
		found_star.emit()
	else:
		peek.tween_property(object,"position",resting,.24)
		peek.parallel().tween_property(object,"rotation:x",resting_tilt,.24)
		star_search[i] = true
		search_labels[i].text = "✓  " + search_labels[i].text
		committed.emit()
		var message := "No star in this room." if star_search.size() == NIGHT.STAR_SPOT_COUNT else "Nothing under that one."
		updated.emit(message, star_search.size(), NIGHT.STAR_SPOT_COUNT)
