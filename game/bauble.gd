extends Node3D

const PAINT = preload("res://game/bauble.gdshader")
const RADIUS := .55
const CENTER := Vector3.UP * RADIUS
const PIGMENT_SLOTS := ["pigment_0", "pigment_1", "pigment_2", "pigment_3"]
const COLORS := [
	Color("#bd3946"), Color("#2f669b"), Color("#2d7b61"), Color("#644887"),
	Color("#d57c37"), Color("#1a8790"), Color("#e4b350"),
]
var pigments: Array[Color] = []
var lacquer: ShaderMaterial


static func stripe_count(seed_value: int) -> int:
	return 3 + posmod(seed_value, 2)


func build(seed_value: int, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0xbd61e19
	var candidates := COLORS.duplicate()
	for i in range(count):
		pigments.append(candidates.pop_at(rng.randi_range(0,candidates.size()-1)))
	lacquer = ShaderMaterial.new()
	lacquer.shader = PAINT
	lacquer.set_shader_parameter("stripe_count", float(count))
	lacquer.set_shader_parameter("lane_spacing", lane_spacing())
	for i in range(count):
		lacquer.set_shader_parameter(PIGMENT_SLOTS[i], pigments[i])
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	part(sphere,lacquer,CENTER)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#bb8e4f")
	brass.metallic = .35
	brass.roughness = .46
	var cap := CylinderMesh.new()
	cap.top_radius = .103
	cap.bottom_radius = .128
	cap.height = .14
	part(cap,brass,Vector3(0,.59,-.55)).rotation.x = PI*.5
	var ring := TorusMesh.new()
	ring.inner_radius = .045
	ring.outer_radius = .066
	part(ring,brass,Vector3(0,.59,-.665))


func lane_spacing() -> float:
	return .53 if pigments.size() == 3 else .42


func paint_to(progress: float) -> void:
	lacquer.set_shader_parameter("paint_progress",progress)


func part(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	add_child(node)
	return node
