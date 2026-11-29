extends RefCounted

const FLASK := Vector3(.55,.22,-.12)
const FLASK_SCALE := 1.42
const KETTLE := Vector3(-1.09,.23,-.12)
const FILL_TIME := 1.22
const MOUTH_Y := .667
const FILL_Y := .609
var kettle: Node3D
var spout: Node3D
var liquid: MeshInstance3D
var stream: MeshInstance3D
var glint: MeshInstance3D
var state: Dictionary
var tilt := 0.0
var amount := 0.0


func setup(bench: Node3D, draft: Dictionary) -> void:
	state = draft
	amount = clampf(float(state.get("tea_amount",float(state.get("fill",0.0))/.79)),0,1)
	kettle = bench.prop("pouring_kettle",KETTLE,1.42)
	spout = kettle.find_child("TeaSpout",true,false)
	bench.prop("tea_flask",FLASK,FLASK_SCALE)
	bench.prop("tea_saucer",Vector3(-1.02,.215,-.12),1.79)
	bench.word("Gold fill ring",Vector3(1.18,.62,-.17),23)
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("#a75725")
	amber.roughness = .19
	liquid = rod(bench,.172*FLASK_SCALE,amber)
	liquid.scale.y = .014
	var flow := amber.duplicate() as StandardMaterial3D
	flow.albedo_color = Color("#c08443")
	stream = rod(bench,.014,flow)
	stream.hide()
	var shine := flow.duplicate() as StandardMaterial3D
	shine.albedo_color = Color("#e2a56a")
	glint = rod(bench,.057,shine)
	glint.scale.y = .005
	glint.hide()
	draw_liquid()


func rod(bench: Node3D, radius: float, material: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = 1.0
	shape.radial_segments = 36
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bench.contents.add_child(node)
	return node


func draw_liquid() -> void:
	liquid.position = FLASK + Vector3.UP * (lerpf(.080,FILL_Y,amount)*FLASK_SCALE)
	liquid.visible = amount > .005


func advance(held: bool, delta: float) -> void:
	var pouring := held and amount < 1.0
	tilt = move_toward(tilt,1.0 if pouring else 0.0,delta*4.2)
	var turn := smoothstep(0.0,1.0,tilt)
	kettle.position = KETTLE.lerp(Vector3(-.52,1.04,-.12),turn)
	kettle.rotation.z = -.38*turn
	var runs := pouring and tilt >= .86
	if runs:
		amount = minf(1.0,amount+delta/FILL_TIME)
		state.tea_amount = amount
		draw_liquid()
	var from := stream.get_parent_node_3d().to_local(spout.global_position)
	var to := FLASK + Vector3.UP*(MOUTH_Y*FLASK_SCALE)
	var span := to-from
	stream.visible = runs and amount < 1.0 and span.length_squared() > .0001
	glint.visible = stream.visible
	if stream.visible:
		stream.position = from.lerp(to,.50)
		stream.quaternion = Quaternion(Vector3.UP,span.normalized())
		stream.scale.y = span.length()
		glint.position = liquid.position+Vector3.UP*.008
