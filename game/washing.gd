extends RefCounted

const DURATION := 6.60
const PALM_CENTER := Vector3(0,.047,-.028)
const COAT = preload("res://game/paw_coat.gdshader")
const BOTTLE := Vector3(-1.08,.23,.34)
const BOTTLE_SCALE := 1.39
const WRIST_SOCKET := Vector3(0,.119,.12)
const FOREARM_LENGTH := .96
const PAW_SCALE := 1.68
const PRESS_START := .66
const PRESS_BOTTOM := .81
const PRESS_RELEASE := 1.04
const PRESS_END := 1.19
const RIGHT_TURN_END := .66/.73
const SCRUB_IN := 1.94
const SCRUB_OUT := 4.59
# Time, left/right wrist positions, left roll in degrees, and left/right digit curl.
# Lift on the clear side of the dispenser before reaching over its head.
const REACH := [
	[0.00,Vector3(-.48,.37,.99),Vector3(.43,.37,1.05),-12,.13,.19],
	[.29,Vector3(-.77,.98,1.03),Vector3(.15,.49,1.00),-11,.14,.44],
	[.50,Vector3(-.91,1.255,.93),Vector3(-.24,.60,.74),-9,.16,.44],
	[.66,Vector3(-.96,1.225,.625),Vector3(-.47,.66,.52),-8,.21,.46],
	[.81,Vector3(-.96,1.064,.625),Vector3(-.47,.67,.51),-8,.30,.46],
	[1.04,Vector3(-.96,1.064,.625),Vector3(-.47,.67,.51),-8,.30,.46],
	[1.19,Vector3(-.96,1.225,.625),Vector3(-.44,.67,.56),-8,.21,.45],
	[1.39,Vector3(-.81,1.16,1.03),Vector3(-.12,.58,.74),4,.27,.43],
	[1.69,Vector3(-.42,.68,.92),Vector3(.23,.53,.84),52,.31,.39],
	[2.10,Vector3(-.31,.57,.80),Vector3(.27,.56,.81),80,.28,.32],
	[4.43,Vector3(-.31,.57,.80),Vector3(.27,.56,.81),80,.28,.32],
	[4.95,Vector3(-.43,.47,.74),Vector3(.41,.47,.76),30,.20,.25],
	[5.55,Vector3(-.48,.43,.85),Vector3(.46,.42,.90),-13,.14,.21],
	[6.18,Vector3(-.48,.37,.99),Vector3(.43,.37,1.05),-12,.13,.19],
	[6.60,Vector3(-.48,.37,.99),Vector3(.43,.37,1.05),-12,.13,.19],
]
var left: Node3D
var right: Node3D
var forelegs: Array[MeshInstance3D] = []

var toes_left: Array[Node] = []
var toes_right: Array[Node] = []
var pump: Node3D
var nozzle: Node3D
var press_here: Node3D
var pump_home := Vector3.ZERO
var gel: Array[MeshInstance3D] = []
var draft: Dictionary
var status := ""


func setup(bench: Node3D, progress: Dictionary) -> void:
	draft = progress
	var counter: MeshInstance3D = bench.mesh_box(Vector3(-.04,.020,-.15),Vector3(6.34,.30,3.85),Color("#bc946a"))
	bench.contents.add_child(counter)
	for i in range(7):
		var grain: MeshInstance3D = bench.mesh_box(Vector3(0,.170,-1.73+i*.54),
			Vector3(6.31,.012,.013),Color("#a77c58"))
		bench.contents.add_child(grain)
	var mat: MeshInstance3D = bench.mesh_box(Vector3(-.06,.186,.06),Vector3(3.32,.042,2.25),Color("#526e63"))
	bench.contents.add_child(mat)
	for edge in [-1,1]:
		for i in range(21):
			var seam: MeshInstance3D = bench.mesh_box(Vector3((i-10)*.150,.211,edge*1.08+.06),
				Vector3(.050,.008,.014),Color("#b6a586"))
			bench.contents.add_child(seam)
	var coat := ShaderMaterial.new()
	coat.shader = COAT
	coat.set_shader_parameter("forearm",true)
	var forearm := make_forearm()
	for i in range(2):
		var limb := MeshInstance3D.new()
		limb.mesh = forearm
		limb.material_override = coat.duplicate()
		limb.extra_cull_margin = 2.0
		bench.contents.add_child(limb)
		forelegs.append(limb)

	left = bench.prop("plush_left",Vector3.ZERO,PAW_SCALE)
	right = bench.prop("plush_right",Vector3.ZERO,PAW_SCALE)
	var palm_coat := ShaderMaterial.new()
	palm_coat.shader = COAT
	for paw in [left,right]:
		var palm := paw.find_child("RaccoonPalm*",true,false) as MeshInstance3D
		palm.material_override = palm_coat
	toes_left = left.find_children("Toe_*","Node3D",true,false)
	toes_right = right.find_children("Toe_*","Node3D",true,false)
	var bottle: Node3D = bench.prop("clear_sanitizer",BOTTLE,BOTTLE_SCALE)
	var shell := bottle.find_child("TranslucentShell",true,false) as MeshInstance3D
	var glass := shell.get_active_material(0).duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color("#b6ebf28c")
	glass.roughness = .22
	shell.material_override = glass
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	press_here = bottle.find_child("PressHere",true,false)
	nozzle = bottle.find_child("NozzleTip",true,false)
	pump = nozzle.get_parent_node_3d()
	pump_home = pump.position
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color("#b3e8eece")
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.roughness = .13
	for i in range(6):
		var bead := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = .053 if i == 0 else .015+.003*(i%3)
		shape.height = shape.radius*2
		bead.mesh = shape
		bead.material_override = tint
		bench.contents.add_child(bead)
		bead.hide()
		gel.append(bead)
	pose(float(draft.get("wash_time",0.0)))


func update(delta: float) -> bool:
	if not draft.has("wash_time"):
		return false
	var t := minf(DURATION,float(draft.wash_time)+delta)
	draft.wash_time = t
	pose(t)
	return t >= DURATION


func pose(t: float) -> void:
	var step := 0
	while step < REACH.size()-2 and t > REACH[step+1][0]:
		step += 1
	var a: Array = REACH[step]
	var b: Array = REACH[step+1]
	var mix := smoothstep(float(a[0]),float(b[0]),t)
	var rubbing := smoothstep(1.67,SCRUB_IN,t)*(1.0-smoothstep(4.37,SCRUB_OUT,t))
	var shake := smoothstep(4.91,5.10,t)*(1.0-smoothstep(5.46,5.73,t))
	var beat := (t-SCRUB_IN)*7.2 + .42*sin((t-SCRUB_IN)*4.2)
	var glide := sin(beat)
	var roll := sin(beat*.52)
	left.position = (a[1] as Vector3).lerp(b[1],mix)
	right.position = (a[2] as Vector3).lerp(b[2],mix)
	var left_roll := deg_to_rad(lerpf(a[3],b[3],mix))
	var right_roll := right_wrist_roll(t)
	var left_arm := Vector3(lerpf(.22,0.0,rubbing),lerpf(-.36,-.13,rubbing),1.0).normalized()
	var right_arm := Vector3(lerpf(.31,0.0,rubbing),lerpf(-.18,-.13,rubbing),1.0).normalized()
	orient_paw(left,left_arm,lerp_angle(left_roll,PI*.49+roll*.08,rubbing),.12*shake*sin(t*20))
	orient_paw(right,right_arm,lerp_angle(right_roll,-PI*.49+roll*.08,rubbing),.09*shake*sin(t*23))
	# Begin with longer palm-to-palm sweeps, then alternate smaller fingertip strokes.
	var fingertip := smoothstep(2.85,3.26,t)
	var sweep := lerpf(.085,.039,fingertip)*glide
	var common := Vector3(.015*roll,.60+.019*roll,.83+.036*sin(beat*.45))
	var left_pad := common+Vector3(-.027,.012*fingertip,sweep)
	var right_pad := common+Vector3(.027,-.012*fingertip,-sweep)
	left.position = left.position.lerp(left_pad-left.basis*PALM_CENTER,rubbing)
	right.position = right.position.lerp(right_pad-right.basis*PALM_CENTER,rubbing)
	curl(toes_left,lerpf(a[4],b[4],mix),rubbing,glide)
	curl(toes_right,lerpf(a[5],b[5],mix),rubbing,-glide)
	pump.position.y = pump_home.y - .116*smoothstep(PRESS_START,PRESS_BOTTOM,t)*(
		1.0-smoothstep(PRESS_RELEASE,PRESS_END,t))
	draw_arm(0,left,left_arm,-1.0)
	draw_arm(1,right,right_arm,1.0)
	update_gel(t)
	status = ("A little gel in one paw." if t < 1.61 else
		"Rub the palms, then the fingertips." if t < 4.76 else "A little shake to finish.")


func right_wrist_roll(t: float) -> float:
	# Signed interpolation preserves the requested path around the right wrist.
	if t < 1.19:
		return deg_to_rad(lerpf(16.0,-168.0,smoothstep(0.0,RIGHT_TURN_END,t)))
	if t < SCRUB_IN:
		return deg_to_rad(lerpf(-168.0,-86.0,smoothstep(1.19,SCRUB_IN,t)))
	return deg_to_rad(lerpf(-86.0,16.0,smoothstep(4.43,5.55,t)))


func make_forearm() -> ArrayMesh:
	var profile := [
		Vector2(-1.42,.014),Vector2(-1.39,.114),Vector2(-1.28,.160),Vector2(-1.11,.163),
		Vector2(-.89,.148),Vector2(-.69,.132),Vector2(-.51,.128),Vector2(-.37,.140),
		Vector2(-.20,.157),Vector2(-.03,.153),Vector2(.15,.137),Vector2(.32,.113),Vector2(.43,.097),
		Vector2(.48,.090),Vector2(.50,.063),Vector2(.505,.010),
	]
	const SIDES := 24
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size()-1):
		for side in range(SIDES):
			for corner: Vector2i in [Vector2i(row,side),Vector2i(row,side+1),Vector2i(row+1,side),
					Vector2i(row,side+1),Vector2i(row+1,side+1),Vector2i(row+1,side)]:
				var ring: Vector2 = profile[corner.x]
				var angle := TAU*float(corner.y)/SIDES
				mesh.set_uv(Vector2(float(corner.y)/SIDES,ring.x+.5))
				mesh.add_vertex(Vector3(ring.y*cos(angle),ring.x,ring.y*sin(angle)*.86))
	mesh.index()
	mesh.generate_normals()
	return mesh.commit()


func orient_paw(paw: Node3D, back: Vector3, roll: float, flex: float) -> void:
	var across := Vector3.UP.cross(back).normalized()
	var upright := back.cross(across)
	var forearm_frame := Basis(across,upright,back)
	paw.basis = (forearm_frame * Basis(Vector3.RIGHT,flex) * Basis(Vector3.BACK,roll)).scaled(Vector3.ONE*PAW_SCALE)


func draw_arm(index: int, paw: Node3D, back: Vector3, side: float) -> void:
	var wrist := paw.transform * WRIST_SOCKET
	var elbow := wrist + back*FOREARM_LENGTH
	var shoulder_heading := Vector3(.16*side,clampf((.35-elbow.y)/.76,-.60,.12),1.0).normalized()
	var limb := forelegs[index]
	draw_segment(limb,elbow,wrist,1.0)
	var coat := limb.material_override as ShaderMaterial
	var heading := limb.basis.orthonormalized().inverse()*shoulder_heading
	coat.set_shader_parameter("upper_direction",heading.normalized())


func draw_segment(limb: MeshInstance3D, base: Vector3, tip: Vector3, width: float) -> void:
	var axis := tip-base
	limb.position = base.lerp(tip,.5)
	limb.quaternion = Quaternion(Vector3.UP,axis.normalized())
	limb.scale = Vector3(width,axis.length(),width)


func curl(digits: Array[Node], amount: float, rub: float, beat: float) -> void:
	for i in range(digits.size()):
		digits[i].rotation.x = -.12-.95*amount+(.02*i+.135*beat)*rub


func update_gel(t: float) -> void:
	var tip := nozzle.global_position
	var palm := right.to_global(Vector3(-.045,.060,-.047))
	for i in range(gel.size()):
		var bead := gel[i]
		var begin := .86+i*.035
		var fall := clampf((t-begin)/.145,0,1)
		var fade := 1.0-smoothstep(1.58+i*.13,2.60+i*.20,t)
		bead.visible = t > begin and fade > .01 and (i<3 or t > 1.10)
		var offset := Vector3(cos(i*2.7)*.050,.018,sin(i*2.7)*.068)
		bead.global_position = tip.lerp(palm+offset,fall*fall)
		bead.scale = Vector3(fade,fade*(1.0+.58*sin(fall*PI)),fade)
