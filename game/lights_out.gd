extends Node3D

const FINAL_MINUTE_SECONDS := 60.0
const FLASHLIGHT_HEIGHT := 2.45
const BENCH_LIGHT_HEIGHT := 4.45

var active := false
var flashlight: SpotLight3D
var environment: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var normal_background: Color
var normal_ambient: float
var normal_sun: float
var normal_fill: float


func setup(world_environment: Environment, key_light: DirectionalLight3D, fill_light: DirectionalLight3D) -> void:
	environment = world_environment
	sun = key_light
	fill = fill_light
	normal_background = environment.background_color
	normal_ambient = environment.ambient_light_energy
	normal_sun = sun.light_energy
	normal_fill = fill.light_energy

	flashlight = SpotLight3D.new()
	flashlight.name = "WarmFlashlight"
	flashlight.light_color = Color("#ffe09a")
	flashlight.light_energy = 3.2
	flashlight.spot_range = 7.0
	flashlight.spot_angle = 24.0
	flashlight.spot_attenuation = 1.6
	flashlight.hide()
	add_child(flashlight)


func update_for_time(seconds_left: float, playing: bool, focus: Vector3, at_bench: bool) -> void:
	var should_be_active := playing and seconds_left <= FINAL_MINUTE_SECONDS
	if should_be_active != active:
		active = should_be_active
		environment.background_color = Color("#10202a") if active else normal_background
		environment.ambient_light_energy = normal_ambient * .37 if active else normal_ambient
		sun.light_energy = normal_sun * .28 if active else normal_sun
		fill.light_energy = normal_fill * .30 if active else normal_fill
		flashlight.visible = active

	if active:
		var height := BENCH_LIGHT_HEIGHT if at_bench else FLASHLIGHT_HEIGHT
		flashlight.global_position = focus + Vector3(0, height, .48)
		flashlight.look_at(focus, Vector3.UP)
