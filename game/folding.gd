extends Node3D

const DIRECTIONS := {"left":Vector3.LEFT,"right":Vector3.RIGHT,"up":Vector3.FORWARD,"down":Vector3.BACK}
const PAPER_TONES := {
	"kraft":Color("#b58b5f"),"cream":Color("#e5d8b1"),"rose":Color("#ab686b"),
	"blue":Color("#65838e"),"green":Color("#6c8871"),
}

var tabs: Dictionary[String, Label3D] = {}
var hinges: Dictionary[String, Node3D] = {}
var axes: Dictionary[String, Vector3] = {}
var angles: Dictionary[String, float] = {}
var inner_flaps: Dictionary[String, Node3D] = {}
var wraps := false
var board: StandardMaterial3D
var scored: StandardMaterial3D


func build(paper: String, loaded: bool, committed: Dictionary) -> void:
	wraps = loaded
	board = StandardMaterial3D.new()
	board.albedo_color = PAPER_TONES[paper]
	board.roughness = .93
	scored = board.duplicate()
	scored.albedo_color = board.albedo_color.darkened(.30)
	var base := Vector2(1.94,1.38)
	add_child(panel(Vector3(0,.028,0),Vector3(base.x,.056,base.y),board))
	for side: String in DIRECTIONS:
		var outward: Vector3 = DIRECTIONS[side]
		var horizontal := not is_zero_approx(outward.x)
		var reach := .42 if wraps else .70
		var span := base.y if horizontal else base.x
		var edge := (base.x if horizontal else base.y)*.5
		var hinge := Node3D.new()
		hinge.position = outward*edge + Vector3.UP*.040
		add_child(hinge)
		hinges[side] = hinge
		axes[side] = Vector3(-outward.z,0,outward.x)
		hinge.add_child(panel(outward*reach*.5,Vector3(reach,.038,span-.058) if horizontal else
			Vector3(span-.058,.038,reach),board))
		hinge.add_child(panel(outward*.026+Vector3.UP*.022,
			Vector3(.014,.006,span-.085) if horizontal else Vector3(span-.085,.006,.014),scored))
		var lip := Node3D.new()
		lip.position = outward*reach
		hinge.add_child(lip)
		inner_flaps[side] = lip
		var flap_size := .28 if wraps else .19
		lip.add_child(panel(outward*flap_size*.5,
			Vector3(flap_size,.030,span-.24) if horizontal else Vector3(span-.24,.030,flap_size),board))
		angles[side] = PI*.5 if committed.has(side) else 0.0
		pose_panel(side)
		var tab := Label3D.new()
		tab.text = {"left":"←","right":"→","up":"↑","down":"↓"}[side]
		tab.font_size = 42
		tab.pixel_size = .010
		tab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tab.outline_size = 9
		tab.modulate = Color("#fff0bc")
		tab.outline_modulate = Color("#544239")
		tab.position = hinge.position + outward*.34 + Vector3.UP*.045
		tab.visible = not committed.has(side)
		add_child(tab)
		tabs[side] = tab


func panel(at: Vector3, size_of_panel: Vector3, material: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size_of_panel
	result.mesh = shape
	result.position = at
	result.material_override = material
	return result


func pose_panel(side: String) -> void:
	hinges[side].rotation = axes[side]*angles[side]
	if wraps:
		inner_flaps[side].rotation = axes[side]*angles[side]*.92


func settle(delta: float, committed: Dictionary) -> bool:
	var settled := true
	for side: String in DIRECTIONS:
		var target := PI*.5 if committed.has(side) else 0.0
		angles[side] = move_toward(angles[side],target,delta*6.3)
		pose_panel(side)
		settled = settled and is_equal_approx(angles[side],target)
	return settled and committed.size() == DIRECTIONS.size()
