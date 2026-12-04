extends RefCounted

const GOLD := Color("#e6c689")
const INK := Color("#866d56")
const SILK := Color("#a9413b")
const Bauble = preload("res://game/bauble.gd")
const Tea = preload("res://game/tea.gd")
const STROKE_SOUNDS := {"gild":"brush", "wind":"cloth", "ribbon":"cloth",
	"roll":"cloth", "tape":"peel", "unjam":"paper"}
const RECIPE := {
	"gild": ["Gild the pinecone. Drag the brush from START toward the arrowhead.", "Follow each arrow to brush the scales"],
	"paint_ball": ["", "Click paint, then drag down"],
	"tape": ["Start at the gold dot at the back of the box. Drag straight toward you along the dotted seam.", "Drag along the dots, or click START then FINISH"],
	"wind": ["Wind the charger around the center, then tuck the plug under the coil.", "Hold and follow the coil inward"],
	"pour": ["Release the kettle when the tea reaches the gold fill line.", "Press and hold the kettle to pour"],
	"ribbon": ["Start on the left gold dot and drag across the scarf. Then follow the upright strip to tie the bow.", "Drag along the dots, or click START then FINISH"],
	"roll": ["Start at the gold dot and pull the blanket toward you to roll it.", "Drag along the dots, or click START then FINISH"],
	"staple": ["Press the stapler to bind the three sheets.", "Click the stapler"],
	"unjam": ["Ease the page straight out of the rollers.", "Hold the page and pull it toward you"],
}

var kind: String
var help: String
var paths: Array[PackedVector2Array] = []
var bench: Node3D
var state: Dictionary
var art: Node3D
var tool: Node3D
var tea: Tea
var bauble: Bauble
var tied_lines: Array[MeshInstance3D] = []
var dots: Array[MeshInstance3D] = []
var trail: Array[MeshInstance3D] = []
var bands: Array[Node3D] = []
const PAINT_TOP := -.68
const PAINT_BOTTOM := .72
const PAINT_STEPS := 10
const BRUSH_REST := Vector3(-1.25,.31,.73)
const BRUSH_TIP := Vector3(0,.013,-.19)
var paint_wells: Array[MeshInstance3D] = []
var dip_marker: MeshInstance3D
var brush_tween: Tween
var brush_bristles: StandardMaterial3D
var dry_bristles := Color("#e8d8b2")

var phase := 0
var index := 0
var down := false
var done := false
var feedback := ""
var armed := false
var start_label: Label3D
var end_label: Label3D
var height := .56

var previous := Vector2.ZERO
var finish_time := 0.0
var gold: StandardMaterial3D
var muted: StandardMaterial3D
var guide: StandardMaterial3D
var thread: StandardMaterial3D


func setup(owner: Node3D, recipe: String, saved: Dictionary, legacy: int, run_seed: int) -> void:
	bench = owner
	kind = recipe
	state = saved
	phase = int(state.get("phase",legacy))
	index = int(state.get("index",0))
	help = RECIPE[kind][1]
	gold = paint(GOLD,.27)
	muted = paint(INK,.83)
	guide = paint(Color("#f8e6b3"),.85)
	if uses_wrap_guides():
		guide.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color("#ffc451")
		guide.no_depth_test = true
		gold.no_depth_test = true
		guide.render_priority = 5
		gold.render_priority = 5
	thread = paint(SILK,.69)
	match kind:
		"gild", "paint_ball": ornament(run_seed)
		"tape":
			bench.draw_scene("cardboard_closed")
			# Recenter the same carton and seam in the close work view.
			for child: Node3D in bench.contents.get_children():
				child.position.x -= 1.80
			height = 1.05
			add_path([Vector2(0,-.74), Vector2(0,.72)],10)
			tool = bench.prop("tape",Vector3(-.67,1.06,-.70),.73)
		"wind":
			art = bench.prop("laptop",Vector3(-1.18,.22,.12),1.47)
			tool = bench.prop("battery",Vector3(.75,.56,-.60),.28)
			var coil: Array[Vector2] = []
			for i in range(15):
				var angle := float(i)*TAU/11
				var radius := .72 - .021*i
				coil.append(Vector2(.76,.04)+Vector2(sin(angle),-cos(angle))*radius)
			add_path(coil,14)
			thread.albedo_color = Color("#3e3437")
		"pour":
			height = .59
			tea = Tea.new()
			tea.setup(bench,state)
		"ribbon":
			bench.prop("scarf",Vector3(0,.22,0),2.24)
			# Keep the guide above the top fold. The second pass completes the cross-wrap.
			height = .81
			add_path([Vector2(-1.24,0),Vector2(1.24,0)],10)
			add_path([Vector2(0,-.67),Vector2(0,.66)],7)
			if not state.has("cross_wrap"):
				phase = 0 if phase == 0 else paths.size()
				index = 0
				state.merge({"cross_wrap":true,"phase":phase,"index":index},true)
		"roll":
			art = bench.prop("blanket",Vector3(0,.21,0),1.84)
			bench.prop("rags",Vector3(0,.36,-.59),1.48)
			tool = bench.prop("wool_roll",Vector3(0,.24,-.58),2.35)
			add_path([Vector2(0,-.68),Vector2(0,.67)],9)
			add_path([Vector2(0,-.18),Vector2(0,1.18)],8)
			if not state.has("straight_blanket_tie"):
				index = 0 if phase == 1 else index
				state.merge({"straight_blanket_tie":true,"index":index},true)
		"staple":
			for i in range(3):
				bench.prop("paper",Vector3(.22,.22+i*.034,.20-i*.074),1.77)
			art = bench.prop("desk_stapler",Vector3(-.52,.26,-.48),1.46)
			tool = art.find_child("StaplerArm",true,false)
			tool.rotation.x = -.46
		"unjam":
			bench.prop("printer",Vector3(0,.20,-.83),1.63).rotation.y = PI
			tool = bench.prop("paper",Vector3(0,.67,-.11),1.33)
			height = .69
			add_path([Vector2(0,.05),Vector2(0,.96)],9)
	if kind == "paint_ball":
		if phase >= step_count():
			finish()
		else:
			index = clampi(index, 0, PAINT_STEPS - 1)
			update_paint_guide()
		return
	if not paths.is_empty():
		if phase >= paths.size():
			phase = paths.size()-1
			update_path()
			phase += 1
			finish()
		else:
			index = clampi(index,0,paths[phase].size()-2)
			update_path()
			reveal_progress()


func uses_wrap_guides() -> bool:
	return kind in ["ribbon","tape","roll"] or uses_brush_arrow()


func uses_brush_arrow() -> bool:
	return kind == "gild"


func step_count() -> int:
	return bauble.pigments.size() if bauble != null else paths.size()


func paint_ball_input(screen_point: Vector2, pressed: bool, motion: bool) -> void:
	if done:
		return
	# Measure the gesture in screen space so a straight drag works at any camera tilt.
	var camera: Camera3D = bench.camera
	var center := bauble.to_global(Bauble.CENTER)
	var origin := camera.unproject_position(center)
	var radius := origin.distance_to(camera.unproject_position(center + camera.global_basis.x * Bauble.RADIUS))
	var point := (screen_point - origin) / radius
	var lane := (phase - (step_count() - 1) * .5) * bauble.lane_spacing()
	var near_lane := absf(point.x - lane) <= .34
	var travel := (point.y - PAINT_TOP) / (PAINT_BOTTOM - PAINT_TOP)
	if pressed:
		if not state.get("brush_loaded", false):
			var pot := camera.unproject_position(paint_wells[phase].global_position)
			if screen_point.distance_to(pot) <= radius * .28:
				dip_brush()
			return
		var start := lerpf(PAINT_TOP, PAINT_BOTTOM, float(index) / PAINT_STEPS)
		down = near_lane and point.y >= PAINT_TOP - .27 and point.y <= start + .27
		if down:
			if brush_tween != null and brush_tween.is_valid():
				brush_tween.kill()
			tool.rotation.x = -.80
			position_paint_brush(screen_point, center)
		return
	if not down:
		return

	position_paint_brush(screen_point, center)
	if near_lane:
		var reached := clampi(floori(travel * PAINT_STEPS + .001), index, PAINT_STEPS)
		if reached > index:
			index = reached
			state.index = index
			bauble.paint_to(phase + float(index) / PAINT_STEPS)
			bench.sounds.hit("brush", 155)
		if index == PAINT_STEPS:
			phase += 1
			index = 0
			down = false
			state.phase = phase
			state.index = 0
			state.brush_loaded = false
			if phase == step_count():
				finish()
			else:
				park_paint_brush()
				update_paint_guide()
				bench.updated.emit(instruction(), phase, step_count())
			bench.committed.emit()
			return
	if not motion:
		down = false
		park_paint_brush()
		bench.committed.emit()


func position_paint_brush(screen_point: Vector2, center: Vector3) -> void:
	var camera: Camera3D = bench.camera
	var origin := camera.project_ray_origin(screen_point)
	var ray := camera.project_ray_normal(screen_point)
	var nearest := origin + ray * (center - origin).dot(ray)
	# Set the bristles on the front of the ball or on the bench if the pointer leaves it.
	var radius := Bauble.RADIUS + .012
	var tip := nearest - ray * sqrt(maxf(0.0, radius * radius - nearest.distance_squared_to(center)))
	var table_y: float = bench.global_position.y + .29
	if tip.y < table_y and ray.y < -.01:
		tip += ray * ((table_y - tip.y) / ray.y)
	tool.global_position = tip - tool.global_basis * BRUSH_TIP


func park_paint_brush() -> void:
	brush_tween = tool.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	brush_tween.tween_property(tool, "position", BRUSH_REST, .20)
	brush_tween.tween_property(tool, "rotation:x", 0.0, .20)


func update_paint_guide() -> void:
	var loaded: bool = state.get("brush_loaded", false)
	brush_bristles.albedo_color = bauble.pigments[phase] if loaded else dry_bristles
	bauble.lacquer.set_shader_parameter("brush_loaded", loaded)
	bauble.paint_to(phase + float(index) / PAINT_STEPS)
	dip_marker.position = paint_wells[phase].position + Vector3.UP * .015
	dip_marker.visible = not loaded


func dip_brush() -> void:
	state.brush_loaded = true
	update_paint_guide()
	var pot: Vector3 = bench.contents.to_local(paint_wells[phase].global_position)
	if brush_tween != null and brush_tween.is_valid():
		brush_tween.kill()
	tool.rotation.x = 0.0
	brush_tween = tool.create_tween()
	var dipped := pot + Vector3.UP * .012 - tool.basis * BRUSH_TIP
	brush_tween.tween_property(tool, "position", dipped + Vector3.UP * .10, .16)
	brush_tween.tween_property(tool, "position", dipped, .08)
	brush_tween.tween_property(tool, "position", BRUSH_REST, .20)
	bench.updated.emit(instruction(), phase, step_count())
	bench.committed.emit()


func instruction() -> String:
	if done:
		return feedback
	if kind == "paint_ball":
		if state.get("brush_loaded", false):
			return "Drag straight down from the gold arrow to paint this stripe."
		return "Click the highlighted paint pot to dip the brush."
	if kind == "roll" and phase == 1:
		return "Pull the cord across the rolled blanket, from START to FINISH."
	if kind == "ribbon" and phase == 1:
		return "Pull the second strip toward you to finish the bow."
	return RECIPE[kind][0]


func reveal_progress() -> void:
	for i in range(index):
		dots[i].hide()
		trail[i].visible = not uses_brush_arrow()
	if index > 0:
		dots[index].material_override = gold
		position_tool(paths[phase][index])
		move_start_label()


func ornament(run_seed: int) -> void:
	var pad: MeshInstance3D = bench.mesh_box(Vector3(0,.225,-.06),Vector3(3.48,.076,2.44),Color("#344f4b"))
	bench.contents.add_child(pad)
	var inlay: MeshInstance3D = bench.mesh_box(Vector3(0,.267,-.06),Vector3(3.28,.014,2.24),Color("#4e6860"))
	bench.contents.add_child(inlay)
	for i in range(23):
		for edge in [-1,1]:
			var stitch: MeshInstance3D = bench.mesh_box(Vector3((i-11)*.136,.283,-.06+edge*1.075),
				Vector3(.054,.012,.015),Color("#b2a78b"))
			bench.contents.add_child(stitch)
	tool = bench.prop("gilding_brush",Vector3(-1.29,.31,.39),1.55)
	tool.rotation.y = -.66
	brush_bristles = paint(dry_bristles if kind == "paint_ball" else Color("#d4aa55"), .78)
	for bristle: MeshInstance3D in tool.find_children("Soft bristle*", "MeshInstance3D", true, false):
		bristle.material_override = brush_bristles
	if kind == "gild":
		art = bench.prop("pinecone_keepsake",Vector3(0,.28,0),2.64)
		bands.assign(art.find_children("GiltBand_*","MeshInstance3D",true,false))
		height = 1.20
		add_path([Vector2(-.68,.55),Vector2(.67,.55)],10)
		add_path([Vector2(.76,-.03),Vector2(-.75,-.03)],10)
		add_path([Vector2(-.52,-.60),Vector2(.53,-.60)],9)
		bench.prop("gilding_tin",Vector3(-1.26,.28,-.60),1.50)
	else:
		bauble = Bauble.new()
		bench.contents.add_child(bauble)
		bauble.position.y = .28
		if not state.has("stripe_count"):
			# Keep three lanes for saved drafts created before four-color baubles.
			state.stripe_count = 3 if state.has("phase") or state.has("index") else Bauble.stripe_count(run_seed)
		bauble.build(run_seed, int(state.stripe_count))
		tool.position = BRUSH_REST
		for i in range(step_count()):
			var well := CylinderMesh.new()
			well.top_radius = .13
			well.bottom_radius = .115
			well.height = .10
			var well_pos := Vector3(-1.18,.04,-.78 + i*.31)
			bauble.part(well,paint(Color("#d3c7a7"),.77),well_pos)
			var surface := CylinderMesh.new()
			surface.top_radius = .107
			surface.bottom_radius = .107
			surface.height = .009
			paint_wells.append(bauble.part(surface,paint(bauble.pigments[i],.42),well_pos+Vector3.UP*.055))
		var ring := TorusMesh.new()
		ring.inner_radius = .116
		ring.outer_radius = .144
		var glow := paint(Color("#ffc95b"), .36)
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dip_marker = bauble.part(ring, glow, Vector3.ZERO)


func add_path(points: Array, divisions: int) -> void:
	var length := 0.0
	for i in range(1,points.size()):
		length += points[i-1].distance_to(points[i])
	var path := PackedVector2Array([points[0]])
	for step in range(1,divisions+1):
		var remaining := float(step)*length/divisions
		for i in range(1,points.size()):
			var span: float = points[i-1].distance_to(points[i])
			if remaining <= span or i == points.size()-1:
				path.append(points[i-1].lerp(points[i],clampf(remaining/span,0,1)))
				break
			remaining -= span
	paths.append(path)


func at(point: Vector2) -> Vector3:
	return Vector3(point.x,height,point.y)


func update_path() -> void:
	for node in dots:
		node.queue_free()
	dots.clear()
	for node in trail:
		node.queue_free()
	trail.clear()
	for line in tied_lines:
		line.queue_free()
	tied_lines.clear()
	if is_instance_valid(start_label):
		start_label.queue_free()
		end_label.queue_free()
	if kind == "gild":
		paint_scales(0.0)
	if kind == "roll":
		art.visible = phase == 0
		tool.position.z = -.59 if phase == 0 else .52
		height = .61 if phase == 0 else 1.03
	for pass_index in range(phase+1):
		var path := paths[pass_index]
		for i in range(1,path.size()):
			if pass_index < phase and (uses_brush_arrow() or kind == "roll"):
				break
			var is_set := pass_index < phase
			if not is_set:
				var dot := bead(.032 if i<path.size()-1 else .053,
					guide if kind in ["gild","ribbon","tape","roll"] else muted)
				dot.position = at(path[i])
				bench.contents.add_child(dot)
				dot.visible = not uses_brush_arrow()
				dots.append(dot)
			var line := segment(at(path[i-1]),at(path[i]),thread,.049 if kind == "ribbon" else (.024 if kind == "tape" else .013))
			bench.contents.add_child(line)
			line.visible = is_set
			if not is_set:
				trail.append(line)
			else:
				tied_lines.append(line)
		if pass_index == phase:
			var start := bead(.067,gold)
			start.position = at(path[0])
			bench.contents.add_child(start)
			start.visible = not uses_brush_arrow()
			dots.push_front(start)
	if uses_brush_arrow():
		draw_brush_arrow(paths[phase])
	if uses_wrap_guides():
		start_label = bench.word("START",Vector3.ZERO,24)
		end_label = bench.word("FINISH",Vector3.ZERO,24)
		start_label.modulate = Color("#ffdb85")
		end_label.modulate = Color("#fff3d6")
		move_start_label()
		end_label.position = at(paths[phase][-1])+(
			Vector3(0,.07,.16) if uses_brush_arrow() else Vector3(.36,.05,.09))
	if kind == "tape":
		thread.albedo_color = Color("#ca9a61")


func move_start_label() -> void:
	if is_instance_valid(start_label):
		start_label.position = at(paths[phase][index])+(
			Vector3(0,.07,.16) if uses_brush_arrow() else Vector3(-.37,.05,.08))
		start_label.text = "START" if index == 0 else "RESUME"


func draw_brush_arrow(path: PackedVector2Array) -> void:
	var start := at(path[0])
	var tip := at(path[-1])
	var axis := (tip-start).normalized()
	var cross := Vector3.UP.cross(axis)
	for pair: Array in [[start,tip],[tip-axis*.16+cross*.10,tip],[tip-axis*.16-cross*.10,tip]]:
		var line := segment(pair[0],pair[1],gold,.016)
		bench.contents.add_child(line)
		tied_lines.append(line)


func event(point: Vector2, pressed: bool, motion: bool) -> void:
	if done:
		return
	if not motion and not pressed:
		var was_down := down
		down = false
		if was_down:
			bench.committed.emit()
		if tea != null and was_down:
			bench.sounds.set_pouring(false)
			if tea.amount >= 1.0:
				finish()
			elif tea.amount > 0.0:
				set_feedback("Hold again to finish the pour. The tea already in the flask stays there.")
		return
	if paths.is_empty():
		if motion:
			return
		if kind == "staple" and point.distance_to(Vector2(-.52,-.48)) < .65:
			finish()
		elif tea != null and point.distance_to(Vector2(Tea.KETTLE.x,Tea.KETTLE.z)) < .92:
			down = true
			set_feedback("At the gold ring. Release to finish." if tea.amount >= 1.0 else RECIPE[kind][0])
		return
	var path := paths[phase]
	if not motion:
		var straight := uses_wrap_guides()
		if straight and armed and point.distance_to(path[-1]) < .32:
			down = true
			previous = path[index]
			event(path[-1],false,true)
			return
		down = point.distance_to(path[index]) < .32
		armed = straight and (armed or down)
		previous = point
		if straight and not down:
			set_feedback("Start at the arrow tail, or at RESUME if you already began the stroke." if uses_brush_arrow()
				else "Start at the bright dot. You can lift and resume from the last dot you reached.")
		return
	if not down:
		return
	var before := index
	while index < path.size()-1:
		var closest := Geometry2D.get_closest_point_to_segment(path[index+1],previous,point)
		if closest.distance_to(path[index+1]) > (.24 if kind in ["ribbon","tape","roll"] else .16):
			break
		index += 1
		dots[index-1].hide()
		dots[index].material_override = gold
		trail[index-1].visible = not uses_brush_arrow()
	previous = point
	if index == before:
		return
	state.index = index
	if STROKE_SOUNDS.has(kind):
		bench.sounds.hit(STROKE_SOUNDS[kind],155)
	position_tool(point)
	move_start_label()
	if index == path.size()-1:
		phase += 1
		armed = false
		state.phase = phase
		state.index = 0
		index = 0
		down = false
		if phase == paths.size():
			if kind == "gild":
				for band in bands:
					band.show()
			elif kind == "unjam":
				tool.position.y = .23
			finish()
		else:
			update_path()
			feedback = ("Gilded scales catch the light." if kind == "gild" else
				instruction() if uses_wrap_guides() else
				"Pull the free end to snug the loop.")
		bench.committed.emit()
		bench.updated.emit(feedback if not feedback.is_empty() else RECIPE[kind][0],phase,paths.size())


func paint_scales(fraction: float) -> void:
	for band in bands:
		var row := int(String(band.name).get_slice("_",1).left(1))
		var horizontal: float = art.to_local(band.global_position).x
		var across := clampf(.5 + horizontal/.48 * (1.0 if phase != 1 else -1.0),.06,.97)
		band.visible = row < phase or (row == phase and across <= fraction)


func position_tool(point: Vector2) -> void:
	if uses_brush_arrow():
		tool.position = at(point)+Vector3(-.18,-.07,.27)
		var progress := float(index)/(paths[phase].size()-1)
		paint_scales(progress)
	elif kind in ["wind","unjam","tape"]:
		tool.position = at(point)+Vector3.DOWN*.025
	elif kind == "roll" and phase == 0:
		tool.position.z = point.y
		art.scale.z = lerpf(1.84,.24,float(index)/(paths[phase].size()-1))
		art.position.z = (point.y+.68)*.45



func set_feedback(message: String) -> void:
	if feedback != message:
		feedback = message
		bench.updated.emit(feedback,phase,paths.size())


func finish() -> void:
	done = true
	finish_time = .36
	if kind == "staple":
		bench.sounds.hit("staple")
	elif kind == "pour":
		bench.sounds.hit("ceramic")
	if uses_wrap_guides() and is_instance_valid(start_label):
		start_label.hide()
		end_label.hide()
	if kind == "ribbon":
		for side in [-1,1]:
			var bow := TorusMesh.new()
			bow.inner_radius = .105
			bow.outer_radius = .159
			var loop := MeshInstance3D.new()
			loop.mesh = bow
			loop.position = Vector3(side*.15,height+.04,0)
			loop.scale.x = 1.27
			loop.material_override = thread
			bench.contents.add_child(loop)
		var knot := bead(.063,thread)
		knot.position = Vector3(0,height+.065,0)
		bench.contents.add_child(knot)
	if uses_brush_arrow():
		for line in tied_lines:
			line.hide()
	if kind == "paint_ball":
		finish_time = .60
		bauble.paint_to(float(step_count()))
		dip_marker.hide()
		tool.hide()
	feedback = {"gild":"Gold leaf catches along each carved scale.","paint_ball":"All the stripes are painted. The bauble is ready for the tree.",
		"pour":"Tea at the fill line.","staple":"The pin caught all three pages.","unjam":"The page came free in one piece."}.get(kind,"That holds.")
	bench.updated.emit(feedback,phase,step_count())


func advance(delta: float) -> bool:
	if tea != null:
		tea.advance(down and not done,delta)
		bench.sounds.set_pouring(tea.stream.visible)
		if down and not done and tea.amount >= 1.0:
			set_feedback("At the gold ring. Release to finish.")
	elif kind == "paint_ball" and done:
		var lift := sin(clampf(1.0-finish_time/.60,0,1)*PI)
		bauble.position.y = .28 + .16*lift
		bauble.rotation.z = -.13*lift
	elif kind == "staple" and done:
		tool.rotation.x = -.46 + .43*sin(PI*(1.0-finish_time/.36))
	if done:
		finish_time -= delta
		return finish_time <= 0.0
	return false


func paint(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func bead(radius: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius*2
	mesh.radial_segments = 12
	mesh.rings = 6
	var dot := MeshInstance3D.new()
	dot.mesh = mesh
	dot.material_override = material
	return dot


func segment(a: Vector3, b: Vector3, material: Material, radius: float) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = a.distance_to(b)
	cylinder.radial_segments = 8
	var node := MeshInstance3D.new()
	node.mesh = cylinder
	node.material_override = material
	node.position = (a+b)*.5
	node.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return node
