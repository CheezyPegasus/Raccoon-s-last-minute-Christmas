extends Node3D

var model: Node3D
var gait := 0.0
var legs: Array[Node3D] = []
var leg_rest: Array[Vector3] = []
var head: Node3D
var tail: Node3D
var arm_l: Node3D
var arm_r: Node3D
var brows: Array[Node3D] = []
var emotion := 0.0
var is_raccoon := false
var tear: MeshInstance3D
var smile: Node3D
var frown: Node3D


func build(packed: PackedScene, animal: bool) -> void:
	is_raccoon = animal
	model = packed.instantiate()
	add_child(model)
	var leg_names := ["FrontL", "FrontR", "BackL", "BackR"] if animal else ["LegL", "LegR"]
	for id: String in leg_names:
		var leg := model.find_child(id, true, false) as Node3D
		if leg:
			legs.append(leg)
			leg_rest.append(leg.position)
	head = model.find_child("HeadPivot" if animal else "VisitorHead", true, false) as Node3D
	if animal:
		tail = model.find_child("TailPivot", true, false) as Node3D
		for id in ["BrowL", "BrowR"]:
			var brow := model.find_child(id, true, false) as Node3D
			if brow:
				brows.append(brow)
		smile = model.find_child("Tiny_mouth",true,false) as Node3D
		if not smile:
			smile = model.find_child("Tiny mouth",true,false) as Node3D
		frown = Node3D.new()
		frown.position = Vector3(0,-.072,.399)
		head.add_child(frown)
		var mouth_material := StandardMaterial3D.new()
		mouth_material.albedo_color = Color("#584047")
		mouth_material.roughness = .91
		var bead := SphereMesh.new()
		bead.radius = .010
		bead.height = .020
		for i in range(9):
			var t := (float(i)+.0)/8.0
			var point := MeshInstance3D.new()
			point.mesh = bead
			point.material_override = mouth_material
			point.position = Vector3(lerpf(-.058,.058,t),sin(t*PI)*.022,0)
			frown.add_child(point)
		frown.hide()
		tear = MeshInstance3D.new()
		var drop := SphereMesh.new()
		drop.radius = .045
		drop.height = .126
		tear.mesh = drop
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color("#a0dcf2")
		glass.roughness = .22
		glass.emission_enabled = true
		glass.emission = Color("#70bbd7")
		glass.emission_energy_multiplier = .35
		tear.material_override = glass
		add_child(tear)
		tear.hide()
	else:
		arm_l = model.find_child("ArmL", true, false) as Node3D
		arm_r = model.find_child("ArmR", true, false) as Node3D


func pose(direction: Vector3, distance: float, delta: float, mood: String, time: float) -> void:
	if direction.length_squared() > .0001:
		var angle := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, angle, minf(1.0, delta * 14.0))
	var moving := distance > .0002
	var stride := (.87 if is_raccoon else .73) * scale.x
	gait = fposmod(gait + distance / stride, 1.0)
	for i in range(legs.size()):
		var leg := legs[i]
		var phase := fposmod(gait + .5 * (1 if i == 1 or i == 2 else 0), 1.0) if is_raccoon else fposmod(gait + .5 * i, 1.0)
		if is_raccoon:
			var fore := .48 * (.5 - phase / .63) if phase < .63 else .48 * (-.5 + (phase - .63) / .37)
			var lift := 0.0 if phase < .63 else sin(PI * (phase - .63) / .37) * .15
			var target := leg_rest[i] + (Vector3(0, lift, fore) if moving else Vector3.ZERO)
			leg.position = leg.position.lerp(target, minf(delta * 22.0, 1.0))
		else:
			leg.rotation.x = lerpf(leg.rotation.x, sin(phase * TAU) * .57 if moving else 0.0, minf(delta * 20.0, 1.0))
	if not is_raccoon:
		if arm_l and arm_r:
			arm_l.rotation.x = -legs[0].rotation.x * .62
			arm_r.rotation.x = -legs[1].rotation.x * .62
		model.position.y = .046 * absf(sin(gait * TAU)) if moving else 0.0
		return
	emotion = move_toward(emotion, 1.0 if mood == "sad" else 0.0, delta * 4.0)
	model.position.y = (.032 * absf(sin(gait * TAU)) if moving else sin(time * 2.4) * .009) - emotion * .05
	head.rotation.x = emotion * .24 + (-.10 if mood == "surprised" else .0)
	head.rotation.z = -.13 * emotion + sin(time * 2.0) * .045
	for i in range(brows.size()):
		brows[i].rotation.z = (.60 if i == 0 else -.60) * emotion
	tail.rotation.y = sin((gait * TAU if moving else time * 2.15)) * (.27 if moving else .13)
	tail.rotation.x = emotion * .27
	tear.visible = emotion > .5
	frown.visible = tear.visible
	if smile:
		smile.visible = not tear.visible
	if tear.visible:
		tear.position = Vector3(.184, .79 - fposmod(time, .65) * .52, .625)
