extends Node3D

const TEXTURES := {
	"idle": preload("res://assets/raccoon-poses/idle.webp"),
	"walk_a": preload("res://assets/raccoon-poses/walk_a.webp"),
	"walk_b": preload("res://assets/raccoon-poses/walk_b.webp"),
	"crouch": preload("res://assets/raccoon-poses/crouch.webp"),
	"tucked": preload("res://assets/raccoon-poses/tucked.webp"),
	"hiding": preload("res://assets/raccoon-poses/hiding.webp"),
	"delighted": preload("res://assets/raccoon-poses/delighted.webp"),
	"panicked": preload("res://assets/raccoon-poses/panicked.webp"),
	"dash": preload("res://assets/raccoon-poses/dash.webp"),
	"dizzy": preload("res://assets/raccoon-poses/dizzy.webp"),
	"celebrate": preload("res://assets/raccoon-poses/celebrate.webp"),
	"croissant": preload("res://assets/raccoon-poses/croissant.webp"),
	"pleading": preload("res://assets/raccoon-poses/pleading.webp"),
}
const STRIDE_LENGTH := 1.30

var gait := 0.0
var current_pose := ""
var sprite: Sprite3D
var visual: Node3D
var shadow: MeshInstance3D


func _ready() -> void:
	visual = Node3D.new()
	add_child(visual)
	sprite = Sprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 1.0 / 400.0
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Every frame has its paw anchor at (384, 564) in a 768×640 canvas.
	sprite.offset.y = 244.0
	visual.add_child(sprite)

	shadow = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.88, 1.18)
	shadow.mesh = plane
	shadow.position.y = .015
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/character_shadow.gdshader")
	shadow.material_override = material
	visual.add_child(shadow)
	set_pose("idle")


func set_foreground(enabled: bool) -> void:
	if sprite.no_depth_test == enabled:
		return
	sprite.no_depth_test = enabled
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if enabled else SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.render_priority = 5 if enabled else 0


func align_sprite(camera: Camera3D, grounded: bool) -> void:
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED if grounded else BaseMaterial3D.BILLBOARD_ENABLED
	if grounded:
		# Keep the sprite upright so the camera sees it on the correct side of the wall.
		var view := camera.global_basis
		var height := 1.0 / maxf(.20, view.y.y)
		sprite.global_basis = Basis(view.x, Vector3.UP * height, view.x.cross(Vector3.UP))
	else:
		sprite.basis = Basis.IDENTITY


func set_pose(id: String) -> void:
	if id == current_pose:
		return
	current_pose = id
	sprite.texture = TEXTURES[id]
	if id in ["pleading", "dizzy", "delighted", "celebrate", "croissant"]:
		sprite.flip_h = false
	# The dash frame already has open space under its lowest paw.
	shadow.scale = Vector3(1.16, 1.0, .84) if id == "dash" else Vector3.ONE


func pose(direction: Vector3, distance: float, delta: float, expression := "") -> void:
	if direction.length_squared() > .0001:
		var angle := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, angle, minf(1.0, delta * 14.0))
	var moving := distance > .0002
	if moving:
		gait = fposmod(gait + distance / STRIDE_LENGTH, 1.0)
	elif current_pose in ["walk_a", "walk_b"]:
		gait = 0.0
	set_pose(expression if not expression.is_empty() else (
		("walk_a" if gait < .5 else "walk_b") if moving else "idle"))
	sprite.position.y = absf(sin(gait * TAU * 2.0)) * .035 if moving and expression.is_empty() else 0.0
	if direction.length_squared() > .0001 and current_pose in ["walk_a", "walk_b", "dash", "panicked"]:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var horizontal := direction.normalized().dot(camera.global_basis.x)
			if absf(horizontal) > .22:
				sprite.flip_h = horizontal < 0.0
