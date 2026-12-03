extends MeshInstance3D

static var topper_mesh: ArrayMesh


func _init() -> void:
	if topper_mesh == null:
		topper_mesh = build_topper()
	mesh = topper_mesh


static func build_topper() -> ArrayMesh:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#e8b44d")
	gold.metallic = .78
	gold.roughness = .24
	gold.emission_enabled = true
	gold.emission = Color("#ab6827")
	gold.emission_energy_multiplier = .16

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(gold)
	var outline := PackedVector3Array()
	for i in range(10):
		var angle := i * PI / 5
		var radius := .46 if i % 2 == 0 else .224
		outline.append(Vector3(sin(angle) * radius, 0, -cos(angle) * radius))
	for i in range(10):
		var a := outline[i]
		var b := outline[(i + 1) % 10]
		var edge_a := a + Vector3.UP * .044
		var edge_b := b + Vector3.UP * .044
		for sign_y: float in [1.0, -1.0]:
			var side := Vector3.UP * sign_y
			var bevel_a := a * .94 + Vector3.UP * (.044 + .024 * sign_y)
			var bevel_b := b * .94 + Vector3.UP * (.044 + .024 * sign_y)
			add_facet(surface, Vector3.UP * (.044 + .145 * sign_y), bevel_a, bevel_b, side)
			add_facet(surface, edge_a, edge_b, bevel_b, side)
			add_facet(surface, edge_a, bevel_b, bevel_a, side)
	return surface.commit()


static func add_facet(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(facing) < 0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	surface.set_normal(normal)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
