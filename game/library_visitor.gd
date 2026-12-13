extends Node3D

const STUDENTS: Array[String] = [
	"01-braids-sherpa", "02-glasses-overshirt", "03-lavender-hoodie",
	"04-silver-bob-plaid", "05-varsity-jacket", "06-auburn-braid",
	"07-bob-cargo", "08-teal-sweater", "09-olive-bomber",
	"10-denim-overalls", "11-blue-jacket", "12-pink-hair-beanie",
]
const LIBRARIAN := "13-older-librarian"
const POSES := ["walk_a", "walk_b", "seated", "talking"]
const ROOT := "res://assets/npcs/"
const STRIDE_LENGTH := 1.08
const STANDING_HEIGHT := 1.90

var identity := ""
var current_pose := ""
var frames: Dictionary[String, Texture2D] = {}
var sprite: Sprite3D
var visual: Node3D
var gait := 0.0


func _ready() -> void:
	visual = Node3D.new()
	add_child(visual)
	sprite = Sprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = STANDING_HEIGHT / 530.0
	sprite.shaded = false
	# Blend before the frosted pane, while keeping the opaque world depth test.
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# All frames share a floor anchor at y=580 in a 640-pixel canvas.
	sprite.offset.y = 260.0
	visual.add_child(sprite)

	var shadow := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.25, .95)
	shadow.mesh = mesh
	shadow.position.y = .014
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/character_shadow.gdshader")
	shadow.material_override = material
	visual.add_child(shadow)


func set_foreground(enabled: bool) -> void:
	if sprite.no_depth_test == enabled:
		return
	sprite.no_depth_test = enabled
	sprite.render_priority = 5 if enabled else 0


func assign_character(id: String) -> void:
	if identity == id:
		return
	identity = id
	current_pose = ""
	gait = 0.0
	for pose: String in POSES:
		frames[pose] = load(ROOT + id + "/" + pose + ".webp") as Texture2D


func set_pose(id: String, facing := Vector3.ZERO) -> void:
	if current_pose != id:
		current_pose = id
		sprite.texture = frames[id]
		# Keep standing feet anchored to the floor instead of tilting the entire
		# sprite into the doorway with the overhead camera. Write opaque pixels
		# into depth before the transparent wall/roof pass.
		var standing := id != "seated"
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if standing else BaseMaterial3D.BILLBOARD_ENABLED
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS if standing else SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.position.y = 0.0
	var camera := get_viewport().get_camera_3d()
	if camera != null and facing.length_squared() > .0001:
		var lateral := facing.normalized().dot(camera.global_basis.x)
		if absf(lateral) > .14:
			sprite.flip_h = lateral < 0.0


func walk(motion: Vector3) -> void:
	gait = fposmod(gait + motion.length() / STRIDE_LENGTH, 1.0)
	set_pose("walk_a" if gait < .5 else "walk_b", motion)
	sprite.position.y = .028 * absf(sin(gait * TAU * 2.0))
