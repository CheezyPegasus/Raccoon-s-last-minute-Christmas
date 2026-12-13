extends SceneTree

const GAME = preload("res://game/main.tscn")
const Night = preload("res://game/night.gd")
const Washing = preload("res://game/washing.gd")

var world
var failures := 0
var capture_dir := ""


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_dir = arg.substr(10)
	root.size = Vector2i(1280, 800)
	var cases := {
		"Lights out across views and saved runs": test_lights_out,
		"Paw pump, joints, and wash completion": test_paws,
		"Eviction cutaway, seated depth, and saved draft": test_eviction,
		"Room rotation and permanent packed-room visitor": test_rotation,
		"Christmas star grants one room of credit": test_star_credit,
		"Footstep and printer Foley": test_foley,
	}
	var passed := 0
	for title: String in cases:
		world = GAME.instantiate()
		root.add_child(world)
		world.set_process(false)
		world.requested_seed = 41
		world.current_save = "user://demo-cases-%s.json" % OS.get_process_id()
		await world.start_game()
		var before := failures
		await cases[title].call()
		if failures == before:
			passed += 1
			print("PASS  ", title)
		else:
			printerr("FAIL  ", title)
		for path: String in [world.current_save, world.checkpoint_path(), world.checkpoint_path() + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		var sounds = world.bench.sounds
		sounds.stop_feedback()
		sounds.set_pouring(false)
		for voice: AudioStreamPlayer in sounds.voices.values():
			voice.stop()
		await create_timer(.5).timeout
		world.free()
		await process_frame
	await create_timer(.2).timeout
	print("%d/%d demo cases passed" % [passed, cases.size()])
	quit(0 if failures == 0 else 1)


func expect(condition: bool, detail: String) -> void:
	if not condition:
		failures += 1
		printerr("  ", detail)


func tick(seconds: float) -> void:
	for frame in range(ceili(seconds * 60.0)):
		world._process(1.0 / 60.0)


func click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	expect(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "Capture saves " + name)


func test_lights_out() -> void:
	var light = world.lights_out
	var daytime: float = light.environment.ambient_light_energy
	var elapsed := float(world.game.rules.duration) - 60.05
	world.game.clock = elapsed
	for id: String in world.game.available_at:
		world.game.available_at[id] += elapsed
	for id: String in world.game.closed_since:
		world.game.closed_since[id] += elapsed
	world.refresh_hud()
	world.refresh_camera(1.0)
	expect(not light.active and not light.flashlight.visible, "Room remains lit above 60 seconds")
	await capture("01-hall-before")

	tick(.07)
	expect(light.active and light.flashlight.visible, "Flashlight turns on when the countdown crosses 60 seconds")
	expect(light.environment.ambient_light_energy < daytime, "The shared environment dims")
	await capture("02-hall-lights-out")

	Input.action_press("right")
	tick(.35)
	Input.action_release("right")
	var beam_target: Vector3 = world.player.global_position + world.player.global_basis.z * .48
	expect(is_equal_approx(light.flashlight.global_position.x, beam_target.x),
		"Flashlight follows the moving raccoon")

	world.open_station("S")
	world.open_task("paws")
	expect(light.active and is_equal_approx(light.flashlight.position.x, world.bench.position.x),
		"The warm pool moves onto the work surface")
	await capture("03-bench-lights-out")

	world.return_desk()
	world.open_station("D")
	world.open_task("homework")
	tick(.02)
	expect(light.active and world.scene == "worksheet" and world.header.visible,
		"Worksheet keeps the dark backdrop and readable HUD")
	await capture("04-worksheet-lights-out")
	world.save_checkpoint()
	await world.start_game(true)
	expect(light.active, "A late checkpoint resumes in lights-out mode")
	world.finish("closed")
	expect(not light.active and is_equal_approx(light.environment.ambient_light_energy, daytime),
		"Ending restores the normal environment")
	await world.start_game()
	expect(not light.active and not light.flashlight.visible, "A new night starts with the lights on")


func test_paws() -> void:
	world.open_station("S")
	world.open_task("paws")
	var wash = world.bench.washing
	click(world.camera.unproject_position(wash.press_here.global_position))
	tick(.9)
	expect(wash.gel[0].visible and wash.pump.position.y < wash.pump_home.y,
		"The clicked dispenser lowers and releases gel")
	for sample in range(90):
		for index in range(2):
			var paw: Node3D = wash.left if index == 0 else wash.right
			var wrist: Vector3 = paw.transform * Washing.WRIST_SOCKET
			var arm: MeshInstance3D = wash.forelegs[index]
			expect(wrist.y > .26 and (arm.transform * (Vector3.UP * .5)).distance_to(wrist) < .001,
				"Each wrist stays above the mat and attached through the reach")
		tick(1.0 / 60.0)
	expect(not world.game.finished.has("paws"), "Washing stays active after the first two seconds")
	tick(Washing.DURATION - 2.20)
	expect(world.game.finished.has("paws") and world.bench.sounds.last_played.has("claw_scrub"),
		"Automatic scrub completes and emits the claw Foley")


func test_eviction() -> void:
	world.player.position = world.points["F"]
	world.game.mark_finished("crates","F")
	world.open_station("F")
	world.open_task("lining")
	world.game.state("lining").placed["corner0"] = "scrap_blue"
	world.visit_until = world.game.clock
	world.game.available_at.F = world.game.clock + .05
	tick(.95)
	expect(world.cinema == "speech" and not world.room_roofs.F.visible and not world.bench.visible,
		"Student arrival interrupts the task and cuts away the roof")
	expect(world.player.sprite.no_depth_test and not world.room_visitors.F.sprite.no_depth_test,
		"The raccoon stays visible while the visitor respects the room geometry")
	for entry: Array in world.room_walls.F:
		expect(entry[0].visible and entry[0].material_override == entry[1],
			"Room F walls stay visible and translucent")
	# Exercise a real eviction from the side of a desk, past the chairs and threshold.
	var place: Vector3 = world.points["F"]
	var student: Node3D = world.room_visitors.F
	var talking_spot := student.position
	world.player.position = Vector3(place.x + 1.96, .025, 5.89)
	tick(3.03)
	expect(world.cinema == "scuttle" and not world.scuttle_route.is_empty(),
		"The dash plans a route around the desk")
	while world.cinema == "scuttle":
		tick(1.0 / 60.0)
		var step: Vector3 = world.player.position
		for obstacle: Rect2 in world.furniture:
			expect(not obstacle.has_point(Vector2(step.x, step.z)), "The raccoon does not cross furniture")
		if absf(step.z) >= world.HALL_LANE and absf(step.z) < world.ROOM_THRESHOLD:
			expect(is_equal_approx(step.x, place.x), "The raccoon crosses the wall at the doorway")
		expect(not world.player.sprite.no_depth_test or world.cinema == "sad",
			"The dash uses scene depth")
		expect(student.position.is_equal_approx(talking_spot) and not student.sprite.no_depth_test,
			"The student stays put with normal depth while the raccoon leaves")
		if world.cinema_time > 3.0:
			expect(false, "The raccoon leaves within the duration of the dash")
			break
	tick(world.pleading_duration() + .08)
	expect(world.cinema.is_empty() and (world.room_roofs.F.visible or world.hall_roof_overlap("F")) and student.current_pose == "seated",
		"Occupied roof returns wherever it clears the hallway")
	expect(not student.sprite.no_depth_test and student.sprite.render_priority == 0 and not world.player.sprite.no_depth_test,
		"Both actors restore normal depth testing")
	expect(world.game.evictions == 1 and world.read_checkpoint().night.progress.lining.placed.has("corner0"),
		"One eviction and the unfinished lining survive in the checkpoint")


func test_rotation() -> void:
	var night := Night.new(41, world.bank)
	for index in range(8):
		var remaining := 8 - index
		expect(night.open_rooms.values().count(true) == (2 if remaining > 3 else 1),
			"Correct number of open task rooms with %d remaining" % remaining)
		var id: String = night.open_rooms.find_key(true)
		var running_work: Array = Night.ROOMS[id.unicode_at(0) - 65][3]
		expect(not night.can_search_star(id), "An unfinished room cannot be searched")
		for task: String in running_work:
			night.mark_finished(task, id)
		expect(not night.can_enter(id) and not night.available_at.has(id) and night.can_visit_station(id),
			"Packed rooms leave rotation and immediately allow a doorway search")
		expect(not night.bookings(7.9).has(id) and night.bookings(.2).has(id),
			"The packed-room visitor arrives around eight seconds")
		night.bookings(40.0)
		expect(night.room_occupied(id), "The packed-room visitor keeps the room")
	expect(night.open_rooms.values().count(true) == 0, "No task rooms remain open when all are packed")


func test_star_credit() -> void:
	var missing := "G"
	world.game.star_room = "H"
	for row: Array in Night.ROOMS:
		if row[0] != missing:
			for task: String in row[3]:
				world.game.mark_finished(task, row[0])
	var hiding_room: String = world.game.star_room
	expect(world.game.can_search_star(hiding_room) and not world.game.can_search_star(missing),
		"Search access is based on the room's tasks alone")
	world.open_station(hiding_room)
	world.open_task("star")
	var hiding_spot: Vector3 = world.bench.to_global(Vector3(-2.55 + 2.53 * world.game.star_spot, .33, 0))
	click(world.camera.unproject_position(hiding_spot))
	expect(world.game.has_star and not world.game.can_search_star(hiding_room),
		"The hunt ends when the player finds the star")
	world.game.finished["paws"] = true
	world.game.finished["printout"] = true
	expect(world.game.ending().is_empty(), "Finding the star cannot unlock an early departure with seven rooms")
	world.game.clock = float(world.game.rules.duration)
	expect(world.game.has_star and world.game.room_count() == 7 and world.game.ending() == "full",
		"At closing, the star satisfies the room goal without inflating the packed-room count")
	world.game.finished.erase("printout")
	expect(world.game.ending().is_empty(), "Star credit cannot replace the printout")
	world.game.finished["printout"] = true
	world.game.finished.erase("paws")
	expect(world.game.ending().is_empty(), "Star credit cannot replace sanitized paws")


func test_foley() -> void:
	Input.action_press("right")
	tick(.35)
	Input.action_release("right")
	var sounds = world.bench.sounds
	expect(sounds.last_played.has("paw_step"), "Walking plays a paw step")
	world.game.sheet["sent"] = true
	world.game.printer = "queue"
	world.release_printer()
	tick(1.0)
	expect(sounds.last_played.has("printer_feed"), "The submitted job plays the printer feed")
	tick(25.0)
	expect(sounds.last_played.has_all(["printer_jam", "printer_eject"]),
		"The jam and completed pages each play their own cue")
