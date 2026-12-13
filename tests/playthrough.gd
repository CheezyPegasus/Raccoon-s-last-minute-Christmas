extends SceneTree

const GAME = preload("res://game/main.tscn")
const Night = preload("res://game/night.gd")
const Jobs = preload("res://game/jobs.gd")
const Washing = preload("res://game/washing.gd")
const RaccoonPlayer = preload("res://game/raccoon_player.gd")
const Visitor = preload("res://game/library_visitor.gd")
var world
var failures: Array[String] = []
var capture_dir := ""
var capture_wash := false


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: ",message)


func tick(seconds: float) -> void:
	for i in range(ceili(seconds * 60.0)):
		world._process(1.0/60.0)


func take(name: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and not frame.is_empty(),"rendered frame "+name)
	if frame != null and not frame.is_empty():
		check(frame.save_png(capture_dir.path_join(name+".png")) == OK,"saved "+name)


func model_bounds(model: Node3D) -> AABB:
	if model is MeshInstance3D:
		return model.transform * model.get_aabb()
	var bounds := AABB()
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var part: AABB = (model.get_parent().global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(part) if bounds.has_volume() else part
	return bounds


func check_hall_roof_clearance() -> void:
	for id: String in world.room_roofs:
		if world.hall_roof_overlap(id):
			check(not world.room_roofs[id].visible,"occluding roof is cut away: "+id)
	check(not world.player.sprite.no_depth_test,"hallway movement retains world depth")


func check_ending_alignment() -> void:
	var text: Rect2 = world.cover_panel.get_rect()
	var art: Rect2 = world.ending_art.get_rect()
	check(is_equal_approx(text.get_center().y,art.get_center().y) and text.end.x < art.position.x,
		"the ending card shares the artwork midpoint with room between the frames")
	check(world.ending_card_frame.get_rect() == text and world.ending_art_frame.size == art.size,
		"both frames follow the dimensions of their contents")


func button_named(fragment: String) -> Button:
	for item: Node in world.desk_content.get_children():
		if item is Button and fragment in item.text:
			return item
	return null


func press(fragment: String) -> void:
	var item := button_named(fragment)
	check(item != null and not item.disabled,"available control: "+fragment)
	if item != null and not item.disabled:
		item.pressed.emit()


func move_to_room(id: String) -> void:
	if not world.active_task.is_empty():
		world.back_out()
	if not world.station.is_empty():
		world.back_out()
	tick(1.2)
	if id in world.room_buttons:
		world.room_buttons[id].pressed.emit()
	elif id == "P":
		world.printer_button.pressed.emit()
	elif id == "S":
		world.reception_button.pressed.emit()
	else:
		world.exit_button.pressed.emit()
	for i in range(610):
		if world.station == id:
			break
		tick(1.0/60.0)
	tick(1.1)
	check(world.station == id,"walking opened "+id)


func mouse_button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)


func drag(id: String, slot: String) -> void:
	check(world.bench.items.has(id),"visible source: "+id)
	check(world.bench.targets.has(slot),"visible destination: "+slot)
	if not world.bench.items.has(id) or not world.bench.targets.has(slot):
		return
	var source: Node3D = world.bench.items[id]
	var from: Vector2 = world.camera.unproject_position(source.global_position+Vector3.UP*.16)
	var endpoint: Vector3 = world.bench.to_global(world.bench.targets[slot])
	var to: Vector2 = world.camera.unproject_position(endpoint)
	mouse_button(from,true)
	for i in range(1,8):
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to,float(i)/7)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event,true)
		if i == 4 and world.bench.held == id and world.bench.moved:
			var bottom := model_bounds(source).position.y
			var bench_space: Transform3D = world.bench.global_transform.affine_inverse()
			for mesh: MeshInstance3D in world.bench.contents.find_children("*","MeshInstance3D",true,false):
				if not mesh.is_visible_in_tree() or mesh == source or source.is_ancestor_of(mesh):
					continue
				var bounds: AABB = (bench_space * mesh.global_transform) * mesh.get_aabb()
				check(bottom > bounds.end.y, "held %s clears the props in %s" % [id,world.bench.stage.scene])
	mouse_button(to,false)


func fold_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)


func craft_point(point: Vector2) -> Vector2:
	return world.camera.unproject_position(world.bench.to_global(world.bench.craft.at(point)))


func finish_stroke(stop := -1) -> void:
	var operation = world.bench.craft
	var route: PackedVector2Array = operation.paths[operation.phase]
	var start: int = operation.index
	var limit := route.size()-1 if stop < 0 else stop
	mouse_button(craft_point(route[start]),true)
	for i in range(start,limit+1):
		var point := route[i]
		var motion := InputEventMouseMotion.new()
		motion.position = craft_point(point)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
	mouse_button(craft_point(route[limit]),false)


func do_craft() -> void:
	tick(.8)
	var operation = world.bench.craft
	match operation.kind:
		"pour":
			var kettle := craft_point(Vector2(-1.09,-.12))
			mouse_button(kettle,true)
			tick(.56)
			await take("27-pouring-tea")
			mouse_button(kettle,false)
			check(not operation.done,"releasing tea early does not complete the pour")
			var stopped_amount: float = operation.tea.amount
			tick(.20)
			check(stopped_amount > 0.0 and is_equal_approx(stopped_amount,operation.tea.amount),
				"an interrupted pour keeps its level and stops flowing")
			mouse_button(kettle,true)
			tick(1.60)
			check(is_equal_approx(operation.tea.amount,1.0) and not operation.tea.stream.visible,
				"the fill stops exactly at the ring even while held")
			mouse_button(Vector2(20,15),false)
			check(operation.done,"release outside the kettle still completes the pour")
		"staple":
			var lever := craft_point(Vector2(-.52,-.48))
			mouse_button(lever,true)
			mouse_button(lever,false)
		_:
			while operation.phase < operation.paths.size():
				var before: int = operation.phase
				finish_stroke()
				if operation.phase == before:
					check(false,"pointer completes a stroke in "+operation.kind)
					break
	tick(.39)


func packing(id: String) -> void:
	press(Night.TASKS[id])
	for stage: Dictionary in Jobs.stages(id,world.game.run_seed):
		if stage.scene == "books":
			check(world.task_status.text == stage.prompt,"each shelf shows its own book request")
		if stage.scene == "craft":
			if stage.kind == "roll":
				finish_stroke()
				var tying = world.bench.craft
				check(tying.phase == 1 and tying.height > 1 and tying.gold.no_depth_test,
					"the blanket tie targets are rendered above the wool")
				await take("34-blanket-cord")
				for caption: Label3D in [tying.start_label, tying.end_label]:
					var hit: Vector2 = world.camera.unproject_position(caption.global_position)
					mouse_button(hit,true)
					mouse_button(hit,false)
				check(tying.done,"both visible blanket captions complete the tie")
				tick(.40)
				continue
			if stage.kind == "ribbon":
				tick(.25)
				var ribbon = world.bench.craft
				check(ribbon.height > .78 and ribbon.paths.size() == 2,"two visible ribbon passes clear the scarf")
				await take("28-ribbon-first")
				finish_stroke(3)
				world.back_out()
				press(Night.TASKS[id])
				check(world.bench.craft.index >= 3,"partially wrapped scarf resumes at the visible dot")
				finish_stroke()
				await take("29-ribbon-second")
				var vertical: PackedVector2Array = world.bench.craft.paths[1]
				for pin: Vector2 in [vertical[0],vertical[-1]]:
					mouse_button(craft_point(pin),true)
					mouse_button(craft_point(pin),false)
				check(world.bench.craft.done,"visible start and end clicks also tie the ribbon")
				tick(.40)
				continue
			await do_craft()
			continue
		if stage.scene == "fold":
			var flap: Label3D = world.bench.folding.tabs["left"]
			mouse_button(world.camera.unproject_position(flap.global_position),true)
			mouse_button(world.camera.unproject_position(flap.global_position),false)
			check(world.bench.placed.has("left"),"clicking the visible fold tab raises its flap")
			for key: Key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
				fold_key(key)
			tick(.31)
			continue
		if stage.scene == "lantern_test":
			var lantern: Vector2 = world.camera.unproject_position(world.bench.to_global(Vector3(1.80,.62,-.05)))
			mouse_button(lantern,true)
			mouse_button(lantern,false)
		if stage.scene == "parcel":
			check(world.bench.item_types["pad"] == "parcel_tissue","parcel uses the folded tissue model")
			await take("32-packing-tissue")
		var container_bounds := {}
		for slot: Array in stage.slots:
			var accepts: Array = slot[2] if slot.size() > 2 else [slot[0]]
			for item: String in accepts:
				if world.bench.items.has(item):
					if stage.scene == "batteries" and world.bench.item_flipped[item] != (slot[0] == "left"):
						var cell: Node3D = world.bench.items[item]
						var point: Vector2 = world.camera.unproject_position(cell.global_position+Vector3.UP*.16)
						mouse_button(point,true)
						mouse_button(point,false)
						fold_key(KEY_R)
					var fitted_index: int = world.bench.contents.get_child_count()
					if stage.scene == "parcel" and item == "letter":
						var card: Node3D = world.bench.items[item]
						var card_base := (model_bounds(card).position.y - card.position.y) / card.scale.y
						check(world.bench.targets[slot[0]].y + card_base > container_bounds.pad.end.y,
							"the holiday card rests above the tissue")
					drag(item,slot[0])
					if stage.scene in ["gift_box","parcel","satchel"] and world.bench.targets.has(slot[0]):
						var fitted := world.bench.contents.get_child(fitted_index) as Node3D
						var bounds := model_bounds(fitted)
						bounds.position.y += world.bench.targets[slot[0]].y - fitted.position.y
						container_bounds[item] = bounds
						if not capture_dir.is_empty():
							await create_timer(.30).timeout
						await take("packing-%s-%s" % [stage.scene,item])
					elif stage.scene == "nest":
						if not capture_dir.is_empty():
							await create_timer(.30).timeout
						await take("packing-crate-" + item)
					break
		if stage.scene in ["gift_box","parcel"] and container_bounds.has("pad"):
			check(container_bounds.pad.position.y > .285 and container_bounds.pad.size.x < 2.36 and container_bounds.pad.size.z < 1.59,
				"the tissue seats inside the sides and above the carton floor")
		if container_bounds.has_all(["house","lid"]):
			check(container_bounds.house.end.y < container_bounds.lid.position.y and container_bounds.lid.size.x > 2.61,
				"the ceramic roof fits under a lid that covers the full rim")
		if container_bounds.has_all(["scarf","beanie"]):
			check(container_bounds.scarf.position.y >= .389 and container_bounds.beanie.position.y >= .389,
				"both items rest above the satchel floor")
			check(container_bounds.scarf.position.x > .795 and container_bounds.scarf.end.x < 1.767 and
				container_bounds.beanie.position.x > 1.833 and container_bounds.beanie.end.x < 2.805,
				"the scarf and beanie fit between the divider and the sides")
	tick(.75 if id == "lantern" else .40)
	check(world.game.finished.has(id),"finished mini-task "+id)


func make_room_open(id: String) -> void:
	for key: String in world.game.open_rooms:
		world.game.open_rooms[key] = key == id
		world.game.closed_since[key] = world.game.clock
	world.game.available_at.clear()
	for key: String in world.game.open_rooms:
		if world.game.open_rooms[key]:
			world.game.available_at[key] = world.game.clock + 62
	world.refresh_hud()
	world.refresh_room_privacy()


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_dir = arg.substr(10)
		if arg == "--capture-wash":
			capture_wash = true
	root.size = Vector2i(1280,800)
	world = GAME.instantiate()
	root.add_child(world)
	world.set_process(false)
	world.requested_seed = 41
	world.current_save = "/tmp/raccoon-playthrough-synthetic.json"
	await process_frame
	check(RaccoonPlayer.TEXTURES.size() == 13 and RaccoonPlayer.TEXTURES.values().all(
		func(texture): return texture != null), "All raccoon frames imported")
	check(world.player.current_pose == "idle", "Opening uses the neutral sit")
	check(not world.eviction_panel.visible,"opening screen has no eviction counter")
	var cast := Visitor.STUDENTS.duplicate()
	cast.append(Visitor.LIBRARIAN)
	check(cast.size() == 13, "12 students and librarian registered")
	for identity: String in cast:
		for pose: String in Visitor.POSES:
			var frame := load(Visitor.ROOT + identity + "/" + pose + ".webp") as Texture2D
			check(frame != null and frame.get_size() == Vector2(640, 640),
				"Imported NPC frame: " + identity + "/" + pose)
	check(world.librarian.current_pose == "seated", "Librarian begins in the reading pose")
	for walls: Array in world.room_walls.values():
		for entry: Array in walls:
			check(not entry[0].visible,"the opening shot leaves translucent walls out of the frame")
	await take("01-cover")
	await world.start_game()
	for walls: Array in world.room_walls.values():
		for entry: Array in walls:
			check(entry[0].visible,"room walls return as soon as play starts")
	tick(.3)
	check(world.printer_button.disabled,"printer starts locked")
	world.head_to("P")
	check(world.route.is_empty() and world.station.is_empty(),"the printer cannot be routed to before homework")
	check(not world.solid_rooms.A and not world.room_roofs.A.visible,"an open room is transparent from the hall")
	check(world.solid_rooms.B and world.room_roofs.B.visible,"occupied rooms have solid walls, a closed door and a ceiling")
	check(world.room_doors.B.visible,"occupied room door normally stays closed")
	check(absf(world.cart.position.x-world.player.position.x) >= 1.8,"idle cart clears the raccoon silhouette")
	Input.action_press("right")
	tick(.2)
	Input.action_release("right")
	check(world.cart.position.x < world.player.position.x-1.8,"cart trails on the left when walking right")
	Input.action_press("left")
	tick(.2)
	Input.action_release("left")
	check(world.cart.position.x > world.player.position.x+1.8,"cart clears the raccoon when walking reverses")
	for motion: Vector3 in [Vector3.RIGHT,Vector3.LEFT]:
		world.update_cart(motion)
		check(absf(world.towing_grip.global_position.x-world.player.global_position.x) > 1.15,
			"the cart grip clears the tail in both directions")
	var occupied_door: Vector3 = world.points.B
	check(world.walkable(Vector3(occupied_door.x,.025,-1.40),
		Vector3(occupied_door.x,.025,-1.30)),"the whole hallway remains open beside a closed door")
	check(not world.walkable(Vector3(occupied_door.x,.025,-1.60),
		Vector3(occupied_door.x,.025,-1.50)),"keyboard walking stops at the closed doorway")
	var saved_position: Vector3 = world.player.position
	var mail_center: Vector3 = world.points.G
	make_room_open("G")
	world.player.position = Vector3(mail_center.x+2.98,.025,-4.01)
	Input.action_press("right")
	Input.action_press("up")
	tick(.25)
	Input.action_release("right")
	Input.action_release("up")
	check(world.player.position.x <= mail_center.x+3.14,"simultaneous arrow keys cannot cut through a side wall")
	check(world.collision_step(Vector3(world.points.S.x,.025,-3.45),Vector3(.10,0,-2.0)).z > -3.78,
		"a long diagonal movement cannot tunnel under the reception counter")
	world.refresh_room_privacy()
	for entry: Array in world.room_walls.G:
		check(entry[0].visible,"Mail Room walls stay drawn during normal movement")
	world.player.position = saved_position
	await world.start_game()
	tick(.3)
	var seated_identities: Array[String] = []
	for visitor: Visitor in world.room_visitors.values():
		if visitor.visible:
			check(visitor.current_pose == "seated", "Occupied room has a seated student")
			check(visitor.identity not in seated_identities, "Initial students have distinct identities")
			seated_identities.append(visitor.identity)
	check(seated_identities.size() == 6, "Six initially occupied rooms")
	# Exercise a booking at the precise instant of entering, for each room row.
	var original_hall: Vector3 = world.player.position
	for id: String in ["B","H"]:
		var room_center: Vector3 = world.points[id]
		var side := signf(room_center.z)
		var hall := Vector3(room_center.x+.9,.025,side*1.35)
		var slide: Vector3 = world.collision_step(hall,Vector3(1.0,0,side*.10))
		check(slide.x > hall.x+.95 and absf(slide.z) > absf(hall.z)+.08,
			"full diagonal movement beside occupied room "+id)
		var edge := Vector3(room_center.x+.30,.025,side*2.39)
		check(not world.walkable(edge+Vector3(0,0,side*.06),edge),
			"a step across the room threshold cannot enter a newly booked room: "+id)
		world.player.position = edge
		world.destination = id
		world.route.clear()
		world.route.append(room_center)
		world.update_cart(Vector3(0,0,side))
		var count: int = world.game.evictions
		world.begin_arrival(id)
		check(world.destination.is_empty() and world.cinema.is_empty() and world.game.evictions == count,
			"a booking in the doorway cancels entry without a false eviction: "+id)
		for frame in range(30):
			world.walking(1.0/60.0)
			world.visit_tick(1.0/60.0)
		check(absf(world.player.position.z) < world.HALL_LANE and world.cart_parked.is_empty(),
			"retreat from occupied doorway reconnects the cart: "+id)
		check(not world.room_visitors[id].sprite.no_depth_test and
			world.room_visitors[id].sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y,
			"arriving student stays upright and depth-tested: "+id)
		for frame in range(120):
			world.visit_tick(1.0/60.0)
	world.player.position = original_hall
	world.route.clear()
	world.update_cart(Vector3.ZERO)
	var hall_position: Vector3 = world.player.position
	for id: String in ["B","D","G","H"]:
		var front: Vector3 = world.points[id]
		world.player.position = Vector3(front.x+.23,.025,signf(front.z)*1.40)
		world.refresh_camera(1)
		world.refresh_room_privacy()
		check(not world.player.sprite.no_depth_test and world.player.sprite.billboard == BaseMaterial3D.BILLBOARD_DISABLED,
			"foreground geometry keeps its depth beside "+id)
		check(world.room_doors[id].visible,"the occupied door stays visible in "+id)
		if front.z > 0:
			for entry: Array in world.room_walls[id]:
				check((entry[0].material_override != null) == entry[2],
					"only the hall facade becomes translucent beside the raccoon")
			for door: MeshInstance3D in world.room_door_glass[id]:
				check(door.material_override != null,"the closed door stays drawn over the raccoon")
		await take("33-hall-door-"+id)
	world.player.position = hall_position
	world.refresh_camera(1)
	check(not world.player.sprite.no_depth_test,"ordinary movement retains world depth")
	await take("02-library")
	var room_point: Vector2 = world.camera.unproject_position(world.points.F + Vector3(0,.05,.75))
	mouse_button(room_point,true)
	mouse_button(room_point,false)
	var walk_frames := {}
	for i in range(84):
		tick(1.0/60.0)
		walk_frames[world.player.current_pose] = true
		check(absf(world.cart.position.x-world.player.position.x) >= 1.8,"cart stays behind the sprite during hallway travel")
	check(walk_frames.has_all(["walk_a", "walk_b"]), "Click-to-walk alternates both sprites")
	await take("02b-walking")
	check(world.player.gait > 0,"gait changes along the click-to-walk route")
	tick(4.8)
	check(world.station == "F","open Room F via HUD and walk")
	check(world.solid_rooms.F and not world.room_roofs.F.visible,"the room has opaque walls once inside")
	var parked: Vector3 = world.cart.position
	check(world.cart_parked == "F" and absf(parked.z) < 1.0,"cart parks in the hallway by the door")
	await take("02c-inside-room")
	check(button_named(Night.TASKS.lining).disabled and button_named(Night.TASKS.blanket).disabled,
		"the crate sequence locks the later tasks until nesting is done")
	world.open_task("lining")
	world.open_task("star")
	check(not world.bench.visible and button_named("Look for the Christmas star") == null,
		"skipping a task directly and searching before the finale are both blocked")
	await packing("crates")
	check(world.bench.sounds.feedback_player == null,"a subtask does not play the room completion cue")
	press(Night.TASKS.lining)
	check(world.bench.visible,"lining scene visible")
	check(world.bench.items.size() == 6,"the crate starts with six loose scraps")
	var crate_bounds: Array[AABB] = []
	for name: String in ["crate","crate_medium","crate_small"]:
		crate_bounds.append(model_bounds(world.bench.contents.get_node(name)))
	for i in range(1,crate_bounds.size()):
		check(crate_bounds[i].position.y > crate_bounds[i-1].position.y and
			crate_bounds[i].end.y < crate_bounds[i-1].end.y and
			crate_bounds[i].size.x < crate_bounds[i-1].size.x and crate_bounds[i].size.z < crate_bounds[i-1].size.z,
			"the nested crate has a raised base, a smaller footprint and its own rim")
	check(world.task_raccoon.texture == RaccoonPlayer.TEXTURES.tucked, "Bench uses the tucked-paws pose")
	var lining: Dictionary = Jobs.stages("lining",world.game.run_seed)[0]
	var first_guide: MeshInstance3D = world.bench.liner_slots.corner0
	check(world.bench.liner_slots.size() == 4 and first_guide.material_override is StandardMaterial3D,
		"each empty corner has one translucent guide")
	var corner_scraps: Array = lining.slots.map(func(slot: Array): return slot[2][0])
	var extras: Array = world.bench.items.keys().filter(func(scrap): return scrap not in corner_scraps)
	check(extras.size() == 2,"two scraps are extras")
	for extra: String in extras:
		for slot: Array in lining.slots:
			drag(extra,slot[0])
	check(world.bench.placed.is_empty() and world.bench.items.size() == 6,
		"neither extra is accepted in any of the four corners")
	drag(corner_scraps[0],"corner1")
	check(world.bench.placed.is_empty(),"a matching scrap cannot fit a different corner")
	drag(lining.slots[0][2][0],"corner0")
	drag(lining.slots[1][2][0],"corner1")
	check(world.game.state("lining").placed.size()==2,"real pointer drops place two paper scraps")
	check(world.bench.liner_slots.corner0 == first_guide and first_guide.material_override is ShaderMaterial,
		"the fitted scrap replaces the guide material on the same mesh")
	await take("03-crate")
	world.visit_until = world.game.clock
	world.game.available_at.F = world.game.clock + .045
	tick(.1)
	check(world.cinema == "arrival" and not world.bench.visible,"reservation interrupts table work")
	check(world.speaker.current_pose in ["walk_a", "walk_b"], "Visitor walks into the reserved room")
	var visitor_walk := {}
	for i in range(45):
		visitor_walk[world.speaker.current_pose] = true
		tick(1.0/60.0)
	check(visitor_walk.has_all(["walk_a", "walk_b"]), "Visitor arrival uses both walk frames")
	check(world.cinema == "speech" and world.pop.visible,"visitor speech visible")
	check(not world.header.visible,"eviction clears the panel above both actors")
	check(not world.room_roofs.F.visible and not world.room_doors.F.visible and not world.solid_rooms.F,
		"eviction camera sees into the booked room")
	for entry: Array in world.room_walls.F:
		check(entry[0].visible and entry[0].material_override == entry[1] and entry[1].albedo_color.a < .5,
			"Room F walls stay translucent behind the characters")
	check(world.speaker.current_pose == "talking", "Visitor uses the speaking pose")
	check(world.player.current_pose == "panicked", "Sweat-bead reaction during visitor speech")
	check(world.player.sprite.no_depth_test and not world.speaker.sprite.no_depth_test,
		"the staged raccoon stays visible and the student respects world depth")
	check(world.speaker.sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y and
		world.speaker.sprite.alpha_cut == SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS,
		"standing students are upright and render opaque pixels into depth")
	await take("04-visitor")
	tick(2.86)
	check(world.pop.visible,"three-second speech does not close early")
	tick(.20)
	check(not world.pop.visible and world.banner.text == "Evicted!","speech gives way to eviction")
	var eviction_sound: AudioStreamPlayer = world.bench.sounds.feedback_player
	check(eviction_sound.stream.resource_path.ends_with("evicted.wav") and is_equal_approx(eviction_sound.pitch_scale,1.67) and
		world.pleading_duration()+world.SCUTTLE_TIME >= world.bench.sounds.eviction_cue_length(),
		"the eviction cue starts on the eviction beat and the scene covers the accelerated clip")
	tick(.12)
	check(world.player.current_pose == "dash", "Dash frame for the eviction scuttle")
	tick(.65)
	check(world.cinema == "sad" and world.player.current_pose == "pleading",
		"Eviction swaps to the teary pleading pose")
	var head: Vector2 = world.camera.unproject_position(world.player.position + world.camera.global_basis.y*1.65)
	check(not world.banner.get_global_rect().has_point(head),"eviction title stays above the raccoon's head")
	check(not world.room_roofs.F.visible and world.cart.position == parked,
		"the roof stays cut away and the cart stays parked during eviction")
	check(world.room_visitors.F.current_pose != "seated" and world.room_visitors.F.visible,
		"The visitor only starts moving to the seat after the dash")
	check(not world.room_visitors.F.sprite.no_depth_test and world.room_visitors.F.sprite.render_priority == 0,
		"sitting down ends the student's foreground layer before the roof returns")
	await take("05-evicted")
	tick(world.pleading_duration()-.06-world.cinema_time)
	check(world.cinema == "sad","the pleading beat stays up until the eviction sound can finish")
	tick(.10)
	check(world.cinema.is_empty(),"movement returns after the sad beat")
	check(world.header.visible and (world.room_roofs.F.visible or world.hall_roof_overlap("F")),
		"game panels and unobstructed roofs return after eviction")
	check(world.room_visitors.F.current_pose == "seated","the visitor reaches the seat after the raccoon leaves")
	check(not world.speaker.sprite.no_depth_test,"the visitor returns to normal depth after eviction")
	check(not world.player.sprite.no_depth_test and absf(world.player.position.z) < .40,
		"eviction lands the raccoon clear of the door and restores world depth")
	check(world.cart_parked.is_empty() and world.towing_grip.visible,
		"cart is reattached before movement resumes after eviction")
	check(world.player.current_pose == "idle" and world.visit_room.is_empty(),
		"eviction restores the idle pose and clears the old room visit")
	var recovered: Vector3 = world.player.position
	await take("37-after-eviction")
	Input.action_press("down")
	Input.action_press("right")
	tick(.37)
	Input.action_release("down")
	Input.action_release("right")
	check(world.player.position.x > recovered.x+.8 and world.player.position.z > recovered.z+.8,
		"post-eviction diagonal movement is not clipped by the occupied doorway")
	check(world.cart_parked.is_empty() and world.towing_grip.visible and
		is_equal_approx(world.cart.position.x,world.player.position.x + world.cart_side * world.CART_CLEARANCE),
		"cart continues following at the front hallway edge")
	check_hall_roof_clearance()
	check(not world.speaker.sprite.no_depth_test,"the seated student retains normal depth")
	await take("37a-walking-after-eviction")
	if not capture_dir.is_empty():
		world.room_roofs.F.hide()
		await take("39-seated-uncovered")
		world.refresh_room_privacy()
	make_room_open("F")
	move_to_room("F")
	press(Night.TASKS.lining)
	check(world.game.state("lining").placed.size()==2,"crate retains both scraps after eviction")
	check(world.bench.items.size() == 4,"two matching scraps and two extras return after eviction")
	check(world.bench.liner_slots.corner0.material_override is ShaderMaterial and
		world.bench.liner_slots.corner3.material_override is StandardMaterial3D,
		"reopening restores solid paper in filled corners and guides in empty corners")
	drag(lining.slots[2][2][0],"corner2")
	drag(lining.slots[3][2][0],"corner3")
	check(world.game.finished.has("lining") and world.bench.items.size() == 2,
		"matching the four corners completes the task with both extras left over")
	await take("15-lining-complete")
	tick(.40)
	await packing("blanket")
	var blanket := model_bounds(world.packed_nodes.blanket)
	check(blanket.position.y >= .273 and blanket.end.y < .59 and
		blanket.position.x > -.41 and blanket.end.x < .41 and
		blanket.position.z > -.58 and blanket.end.z < .58,
		"the cart blanket rests above the lower shelf and inside its rails")
	await take("packing-blanket-cart")
	check(world.game.room_count()==1,"three F mini-tasks make one room objective")
	check(world.bench.sounds.feedback_player.stream.resource_path.ends_with("packed.wav"),
		"the completion cue plays when the room is fully packed")
	check(world.game.evictions == 1,"a forced room exit counts once")
	check(world.game.room_complete("F") and not world.game.available_at.has("F") and
		world.game.open_rooms.values().count(true) == 2, "a packed room frees a task slot immediately")
	check(not world.room_buttons.F.disabled and button_named("Look for the Christmas star") != null,
		"the first packed room opens its star search immediately")
	world.back_out()
	tick(1.2)
	var until_arrival: float = world.game.packed_bookings.F.at - world.game.clock
	check(until_arrival > 0.0 and until_arrival < 10.0,"a packed room schedules a student within ten seconds")
	tick(until_arrival+.10)
	check(world.room_visitors.F.visible and world.room_visitors.F.current_pose.begins_with("walk"),
		"a student walks into an already packed room")
	tick(2.1)
	check(world.game.room_occupied("F") and (world.room_roofs.F.visible or world.hall_roof_overlap("F")) and
		world.room_visitors.F.current_pose == "seated" and not world.room_visitors.F.sprite.no_depth_test,
		"the packed-room student sits beneath the frosted roof")
	await take("41-packed-room-occupied")
	var packed_save: Dictionary = world.game.checkpoint().duplicate(true)
	var packed_resume := Night.new(world.game.run_seed,world.bank)
	packed_resume.restore(packed_save)
	check(packed_resume.room_occupied("F") and packed_resume.packed_bookings.F.at == packed_save.packed_bookings.F.at,
		"resuming preserves the packed-room visitor's schedule")
	check(not packed_resume.bookings(120.0).has("F") and packed_resume.room_occupied("F"),
		"packed-room seats never reopen or schedule a second arrival")
	check(world.game.room_occupied("F") and world.game.can_visit_station("F"),
		"the player can return to search a packed room even after a student arrives")
	move_to_room("F")
	check((world.room_roofs.F.visible or world.hall_roof_overlap("F")) and world.zone(world.player.position).is_empty(),
		"the packed-room menu opens from the hall without crossing the door")
	check_hall_roof_clearance()
	await take("42-packed-room-doorway")
	world.back_out()
	Input.action_press("down")
	Input.action_press("left")
	for frame in range(40):
		tick(1.0 / 60.0)
		check_hall_roof_clearance()
	Input.action_release("down")
	Input.action_release("left")
	await take("43-walking-past-packed-rooms")
	make_room_open("A")
	move_to_room("A")
	press(Night.TASKS.box)
	await take("17-flat-box")
	fold_key(KEY_LEFT)
	tick(.28)
	check(world.bench.placed.has("left"),"left arrow commits a folded panel")
	world.visit_until = world.game.clock
	world.game.available_at.A = world.game.clock+.04
	tick(6.2+world.pleading_duration())
	var preserved: Dictionary = world.read_checkpoint()
	check(preserved.night.progress.box.placed.has("left"),"eviction stores the folded panel")
	check(preserved.night.finished.has_all(["crates","blanket","lining"]),"earlier cart cargo survives eviction")
	check(preserved.night.evictions == 2,"two forced exits persist in the checkpoint")
	await world.start_game(true)
	check(world.game.evictions == 2,"resuming preserves the eviction total")
	check(world.packed_nodes.has("blanket"),"resuming from disk restores the loaded cart")
	make_room_open("A")
	move_to_room("A")
	check(button_named("Resume · "+Night.TASKS.box) != null,"room offers to resume the unfinished box")
	press(Night.TASKS.box)
	check(world.bench.placed.has("left") and is_equal_approx(world.bench.folding.angles.left,PI*.5),
		"resumed folding panel restores as already standing")
	for key: Key in [KEY_RIGHT,KEY_UP,KEY_DOWN]:
		fold_key(key)
	tick(.22)
	await take("18-box-forming")
	tick(.13)
	await do_craft()
	tick(.40)
	check(world.packed_nodes.has("box"),"the folded moving box appears on the cart")
	packing("laptop")
	make_room_open("B")
	move_to_room("B")
	press(Night.TASKS.books)
	check(world.bench.items.size() == 4,"each shelf offers a correct book and three decoys")
	var book_prompt: String = world.bench.stage.prompt
	check(world.task_help.visible and world.task_status.text == book_prompt,
		"the first book's title and cover appear as soon as the task opens")
	check(world.task_detail.text == "Move the matching book to the returns tray." and
		world.task_detail.get_theme_color("font_color") == world.MUTED,
		"the shelf opens with a separate muted instruction")
	for book_info: Array in world.bench.stage.items:
		var book_label: Label3D = world.bench.item_labels[book_info[0]]
		check(book_label.text == "%s - %s" % [String(book_info[3]).capitalize(),book_info[2]],
			"the book label shows the model's cover color before its type")
	await take("12-book-shelf")
	var book_slot: Array = world.bench.stage.slots[0]
	for decoy: String in world.bench.items:
		if decoy not in book_slot[2]:
			var book: Node3D = world.bench.items[decoy]
			var click_point: Vector2 = world.camera.unproject_position(book.global_position+Vector3.UP*.16)
			mouse_button(click_point,true)
			mouse_button(click_point,false)
			check(world.task_status.text == book_prompt and world.bench.selected == decoy,
				"the request stays visible when a book is selected")
			drag(decoy,"bag")
			break
	check(world.bench.placed.is_empty() and world.task_status.text == book_prompt,
		"the wrong book stays on the shelf and the request stays visible")
	world.back_out()
	packing("books")
	make_room_open("C")
	move_to_room("C")
	press(Night.TASKS.snacks)
	await take("14-snacks")
	world.back_out()
	packing("snacks")
	await packing("tea")
	check(button_named(Night.TASKS.paws) == null,"snack room has no paw cleaning")
	move_to_room("S")
	check(world.librarian.current_pose == "talking","the librarian greets the player at the front desk")
	check(button_named("Christmas star") == null,"the front desk has no star hunt")
	check(world.player.sprite.no_depth_test,"the front desk cannot cover the raccoon’s face on approach")
	check(world.player.visual.position.y > .05 and world.librarian.visual.position.y > .05,
		"both sprites and their shadows sit above the raised rug")
	var start: Vector3 = world.player.position
	var finish: Vector3 = world.collision_step(start,Vector3(0,0,-2))
	check(finish.z > -3.48,"a direct walk into reception stops in front of the counter")
	await take("06a-front-desk")
	press(Night.TASKS.paws)
	check(world.bench.washing.toes_left.size() == 5 and world.bench.washing.toes_right.size() == 5,
		"both imported paws have five articulated toes")
	var reach = world.bench.washing
	check(reach.right_wrist_roll(.35) < reach.right_wrist_roll(0.0),
		"the receiving wrist turns in the reversed direction")
	check(reach.right_wrist_roll(.66) > deg_to_rad(-168.0) and
		is_equal_approx(reach.right_wrist_roll(Washing.RIGHT_TURN_END),deg_to_rad(-168.0)),
		"the receiving wrist uses the slower turn before reaching the cupped pose")
	for frame: Array in Washing.REACH:
		check(frame.size() == 6 and frame[4] >= 0.0 and frame[4] < 1.0 and frame[5] >= 0.0 and frame[5] < 1.0,
			"reach frames store finger curl separately from wrist rotation")
	var bottle_body := AABB(Washing.BOTTLE+Vector3(-.28,.0,-.215),Vector3(.56,.73,.43))
	for sample in range(145):
		reach.pose(sample/60.0)
		for digit: Node3D in reach.toes_left + reach.toes_right:
			check(absf(digit.rotation.x) < .78,"digits do not spin through a reach pose")
		for hand_index in range(2):
			var hand: Node3D = reach.left if hand_index == 0 else reach.right
			var arm: MeshInstance3D = reach.forelegs[hand_index]
			var wrist: Vector3 = hand.transform * Washing.WRIST_SOCKET
			check(wrist.y > .26,"the wrist stays above the mat during the reach")
			for point: Vector3 in [Washing.WRIST_SOCKET, Washing.PALM_CENTER,
					Vector3(0,.10,-.13),Vector3(-.065,.10,-.20),Vector3(.065,.10,-.20)]:
				var placed_point: Vector3 = hand.transform * point
				check(placed_point.y > .22 and not bottle_body.has_point(placed_point),
					"the palm and toes stay clear of the mat and dispenser body")
			var bone_axis: Vector3 = -arm.basis.y.normalized()
			check(bone_axis.dot(hand.basis.z.normalized()) > .97 and
				is_equal_approx(arm.scale.y,Washing.FOREARM_LENGTH),
				"the wrist shares the forearm angle and the forearm does not stretch")
			check((arm.transform * (Vector3.UP*.5)).distance_to(wrist) < .001,
				"the rounded forearm stays fixed to its wrist socket")
	reach.pose(0)
	await take("25-paws-ready")
	var button_point: Vector2 = world.camera.unproject_position(world.bench.washing.press_here.global_position)
	mouse_button(button_point,true)
	mouse_button(button_point,false)
	var pump_home: float = world.bench.washing.pump_home.y
	if capture_wash:
		for frame in range(21):
			await take("wash-%03d" % frame)
			tick(1.0/15)
	else:
		tick(.89)
		check(world.bench.washing.pump.position.y < pump_home-.06 and world.bench.washing.gel[0].visible,
			"the lever travels and dispenses from the moving nozzle")
		await take("26-pump-dispensing")
		tick(.51)
	await take("06b-front-desk-paws")
	check(world.game.state("paws").placed.wash_time > 1 and not world.game.finished.has("paws"),
		"pressing the pump starts animated washing")
	world.back_out()
	press(Night.TASKS.paws)
	if capture_wash:
		for frame in range(21,103):
			await take("wash-%03d" % frame)
			tick(1.0/15)
	else:
		var forearm: ArrayMesh = world.bench.washing.forelegs[0].mesh
		for i in range(15):
			tick(.20)
			var wash = world.bench.washing
			if float(wash.draft.wash_time) > 1.95 and float(wash.draft.wash_time) < 4.35:
				var left_normal: Vector3 = -wash.left.basis.y.normalized()
				var right_normal: Vector3 = -wash.right.basis.y.normalized()
				var left_pad: Vector3 = wash.left.transform * Washing.PALM_CENTER
				var right_pad: Vector3 = wash.right.transform * Washing.PALM_CENTER
				check(left_normal.x > .90 and right_normal.x < -.90,"both palm pads face inward during the scrub")
				check(right_pad.x > left_pad.x and left_pad.distance_to(right_pad) < .19,
					"the palms rub at close range without passing through each other")
			check(wash.forelegs[0].mesh == forearm and forearm.get_aabb().size.x > .30,
				"the rounded forearm mesh is reused through the animation")
		check(not world.game.finished.has("paws"),"washing does not finish too early")
		tick(2.60)
	check(world.game.finished.has("paws"),"washing completes automatically after the visible animation")
	tick(.45)
	world.back_out()
	tick(1.2)
	check(world.station.is_empty() and world.player.position.z > -.1,
		"leaving reception after washing puts the raccoon back in the hall")
	Input.action_press("right")
	tick(1.30)
	Input.action_release("right")
	Input.action_press("down")
	tick(.45)
	Input.action_release("down")
	check(world.player.position.z < world.HALL_LANE and not world.player.sprite.no_depth_test,
		"the raccoon cannot cross or draw over the wall after leaving reception")
	await take("38-after-washing")
	make_room_open("E")
	move_to_room("E")
	await packing("gifts")
	press(Night.TASKS.ornament)
	await take("21-ornament-brush")
	finish_stroke()
	check(world.bench.craft.phase == 1,"one brushed band commits")
	finish_stroke(4)
	world.back_out()
	press(Night.TASKS.ornament)
	check(world.bench.craft.phase == 1,"a brushed band stays gilt on reopening")
	check(world.bench.craft.index >= 4,"a partial brush stroke resumes at the next scale")
	await do_craft()
	tick(.65)
	var painting = world.bench.craft
	check(painting.kind == "paint_ball" and painting.step_count() == 4,
		"the seeded four-color bauble follows the pinecone")
	await take("22-ornament-paint")
	var center: Vector3 = painting.bauble.to_global(painting.bauble.CENTER)
	var origin: Vector2 = world.camera.unproject_position(center)
	var radius: float = origin.distance_to(world.camera.unproject_position(center + world.camera.global_basis.x * painting.bauble.RADIUS))
	var first_lane: float = -(painting.step_count() - 1) * .5 * painting.bauble.lane_spacing()
	var partial_start := origin + Vector2(first_lane,-.68) * radius
	var partial_end := origin + Vector2(first_lane,-.08) * radius
	var brush_tip: Vector3 = painting.BRUSH_TIP
	mouse_button(partial_start,true)
	mouse_button(partial_end,false)
	check(painting.index == 0 and not painting.state.get("brush_loaded",false),"a dry brush cannot paint")
	var wrong_pot: Vector2 = world.camera.unproject_position(painting.paint_wells[1].global_position)
	mouse_button(wrong_pot,true)
	mouse_button(wrong_pot,false)
	check(not painting.state.get("brush_loaded",false),"only the highlighted pot loads the current color")
	world.bench.sounds.last_played.erase("brush")
	var first_pot: Vector2 = world.camera.unproject_position(painting.paint_wells[0].global_position)
	mouse_button(first_pot,true)
	mouse_button(first_pot,false)
	check(painting.state.brush_loaded and not world.bench.sounds.last_played.has("brush"),
		"the highlighted pot loads the brush silently")
	var bristles: Array[Node] = painting.tool.find_children("Soft bristle*", "MeshInstance3D", true, false)
	check(not bristles.is_empty() and bristles[0].material_override == painting.brush_bristles and
		painting.brush_bristles.albedo_color == painting.bauble.pigments[0],
		"the loaded brush shows the first pigment on its bristles")
	mouse_button(partial_start,true)
	check(world.camera.unproject_position(painting.tool.to_global(brush_tip)).distance_to(partial_start) < .5,
		"the paintbrush tip snaps to the pointer when the stroke starts")
	var small_motion := InputEventMouseMotion.new()
	small_motion.position = partial_start + Vector2.DOWN * radius * .05
	small_motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(small_motion,true)
	check(painting.index == 0 and world.camera.unproject_position(
		painting.tool.to_global(brush_tip)).distance_to(small_motion.position) < .5,
		"the bristles follow even before the pointer moves far enough to paint")
	var paint_motion := InputEventMouseMotion.new()
	paint_motion.position = partial_end
	paint_motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(paint_motion,true)
	check(world.camera.unproject_position(painting.tool.to_global(brush_tip)).distance_to(partial_end) < .5,
		"the bristles stay under the pointer while painting")
	await take("22-ornament-brush-in-hand")
	mouse_button(partial_end,false)
	check(painting.phase == 0 and painting.index > 0 and world.bench.sounds.last_played.has("brush"),
		"paint movement plays the brush cue and saves partial progress")
	var saved_paint_index: int = painting.index
	world.back_out()
	press(Night.TASKS.ornament)
	painting = world.bench.craft
	check(painting.index == saved_paint_index and painting.state.brush_loaded,
		"partial paint and the dipped brush survive leaving the bench")
	var stripe_count: int = painting.step_count()
	for stripe in range(stripe_count):
		var lane: float = first_lane + stripe * painting.bauble.lane_spacing()
		var swipe_top := origin + Vector2(lane + .10, -.70) * radius
		var swipe_bottom := swipe_top + Vector2.DOWN * radius * 1.49
		if stripe > 0:
			mouse_button(swipe_top,true)
			mouse_button(swipe_bottom,false)
			check(painting.phase == stripe,"each finished stripe uses up its paint")
			var pot: Vector2 = world.camera.unproject_position(painting.paint_wells[stripe].global_position)
			mouse_button(pot,true)
			mouse_button(pot,false)
			check(painting.brush_bristles.albedo_color == painting.bauble.pigments[stripe],
				"the bristles take the current pot's color")
		mouse_button(swipe_top,true)
		if stripe != 1:
			var motion := InputEventMouseMotion.new()
			motion.position = swipe_bottom
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion,true)
		mouse_button(swipe_bottom,false)
		check(painting.phase == stripe + 1,"a straight downward drag paints stripe %d on the first try" % (stripe + 1))
	check(painting.done and painting.bauble.lacquer.get_shader_parameter("paint_progress") == float(stripe_count),
		"all four stripes are fully painted")
	await take("23-ornament-painted")
	tick(.76)
	check(world.game.finished.has("ornament") and world.packed_nodes.has("ornament"),
		"the two ornaments go on the cart after the three stripes are painted")
	make_room_open("G")
	move_to_room("G")
	press(Night.TASKS.postcard)
	await take("07-mail-room")
	drag("address","address")
	var stamp: String = world.bench.stage.slots[1][2][0]
	drag(stamp,"stamp")
	tick(.40)
	check(world.game.finished.has("postcard"),"addressed and stamped a card")
	packing("sort_mail")
	await packing("parcel")
	make_room_open("H")
	move_to_room("H")
	press(Night.TASKS.mittens)
	check(world.bench.targets.size() == 4,"four distinct mitten partners")
	var pair_stage: Dictionary = world.bench.stage
	var right_slots := 0
	for i in range(pair_stage.slots.size()):
		var slot: Array = pair_stage.slots[i]
		var fixed: String = slot[3]
		var loose: String = world.bench.item_types[slot[0]]
		var target_on_right: bool = world.bench.targets[slot[0]].x > (0.945 if i % 2 == 0 else 2.375)
		check(fixed.ends_with("_mate") != loose.ends_with("_mate") and target_on_right == fixed.ends_with("_mate"),
			"each slot puts matching opposite thumbs face to face")
		right_slots += int(target_on_right)
	check(right_slots == 2,"each layout requires placing mittens on both sides")
	await take("13-mitten-pairs")
	world.back_out()
	packing("mittens")
	await packing("winter_bag")
	packing("lantern")
	make_room_open("D")
	move_to_room("D")
	press(Night.TASKS.homework)
	var sheet: Dictionary = world.game.worksheet
	var draft: Dictionary = world.game.sheet
	draft.entries["0/0"] = str(int(sheet.slope)*2 + int(sheet.intercept))
	world.validate_sheet()
	draft.part = 1
	world.draw_worksheet()
	await process_frame
	for widget: Control in world.desk_content.get_children():
		if widget.get_script() != preload("res://game/worksheet_graph.gd"):
			continue
		for x in range(-1,2):
			var local: Vector2 = widget.coordinates(Vector2i(x,int(sheet.slope)*x+int(sheet.intercept)))
			mouse_button(widget.get_global_rect().position+local,true)
			mouse_button(widget.get_global_rect().position+local,false)
	check(draft.graph.size() == 3,"plotting on the paper records all three points")
	await take("24-worksheet-graph")
	world.validate_sheet()
	draft.part = 2
	world.draw_worksheet()
	check(world.worksheet_inputs.size() == 4,"the subtraction has a 2 by 2 answer matrix")
	await take("30-worksheet-subtract")
	for i in range(4):
		draft.entries["2/%d" % i] = str(int(sheet.left[i])-int(sheet.right[i]))
	world.validate_sheet()
	draft.part = 3
	world.draw_worksheet()
	check(world.worksheet_inputs.size() == 2,"the product has a 2 by 1 answer matrix")
	await take("31-worksheet-multiply")
	for i in range(2):
		draft.entries["3/%d" % i] = str(int(sheet.matrix[2*i])*int(sheet.vector[0])+int(sheet.matrix[2*i+1])*int(sheet.vector[1]))
	world.validate_sheet()
	check(world.printer_button.disabled,"checking homework keeps printer locked until submitted")
	press("Send to the printer")
	check(not world.printer_button.disabled,"submitting finished homework unlocks the printer")
	check(world.game.room_count()==8 and world.game.ending().is_empty(),
		"homework completes Room D, and the printout is still needed for the full ending")
	world.printer_button.pressed.emit()
	for i in range(570):
		if world.station == "P":
			break
		tick(1.0/60.0)
	check(world.station == "P","the printer button works directly from the worksheet room")
	tick(1.10)
	check(button_named("Christmas star") == null,"the printer has no star hunt")
	check(world.game.printer == "jam","the submitted job starts printing on its own")
	check(world.bench.sounds.last_played.has_all(["paw_step","claw_scrub","printer_feed","printer_jam"]),
		"actual movement, washing and printing each trigger their Foley")
	press("Open the rear panel")
	await take("08-printer")
	await do_craft()
	tick(5)
	check(world.bench.sounds.last_played.has("printer_eject"),"the printer sounds when the pages reach its tray")
	press("Collect and staple")
	for page in ["1","2","3"]:
		drag(page,page)
	await do_craft()
	tick(.45)
	check(world.game.finished.size()==19,"all room tasks and both stations completed")
	var star_room: String = world.game.star_room
	var wrong_room := "C" if star_room != "C" else "A"
	move_to_room(wrong_room)
	press("Look for the Christmas star")
	for i in range(Night.STAR_SPOT_COUNT):
		var empty_spot: Vector2 = world.camera.unproject_position(world.bench.to_global(Vector3(-2.55+2.53*i,.33,0)))
		mouse_button(empty_spot,true)
		mouse_button(empty_spot,false)
	check(not world.game.has_star,"rooms without the star remain empty after searching every spot")
	# Timers fire before node tweens. Give the return animation its own frame to settle.
	await create_timer(.54).timeout
	await process_frame
	for object: Node3D in world.bench.search_models:
		check(is_zero_approx(object.rotation.x) and is_equal_approx(object.position.y,.18),
			"checked objects return flush to the table after being put down")
	world.back_out()
	check(not button_named("Look for the Christmas star").disabled,"a checked room still offers the star search")
	press("Look for the Christmas star")
	check(world.bench.star_search.size() == Night.STAR_SPOT_COUNT,"reopening retains all checked hiding spots")
	for object: Node3D in world.bench.search_models:
		check(is_zero_approx(object.rotation.x),"reopening keeps checked objects flat")
	world.back_out()
	for row: Array in Night.ROOMS:
		var search_room: String = row[0]
		if search_room in [wrong_room,star_room]:
			continue
		move_to_room(search_room)
		press("Look for the Christmas star")
		for i in range(Night.STAR_SPOT_COUNT):
			var empty_spot: Vector2 = world.camera.unproject_position(world.bench.to_global(Vector3(-2.55+2.53*i,.33,0)))
			mouse_button(empty_spot,true)
			mouse_button(empty_spot,false)
		check(world.bench.star_search.size() == Night.STAR_SPOT_COUNT and not world.game.has_star,
			"all three objects can be checked in Room " + search_room)
	move_to_room(star_room)
	press("Look for the Christmas star")
	check(world.task_raccoon.texture == RaccoonPlayer.TEXTURES.hiding, "Star search uses the hiding pose")
	check(not is_instance_valid(world.bench.revealed_star),"there is no gold clue before searching the correct object")
	await take("35-star-hidden")
	for i in range(Night.STAR_SPOT_COUNT):
		if i == world.game.star_spot:
			continue
		var empty_spot: Vector2 = world.camera.unproject_position(world.bench.to_global(Vector3(-2.55+2.53*i,.33,0)))
		mouse_button(empty_spot,true)
		mouse_button(empty_spot,false)
	var objects_checked := 0
	for checked: Dictionary in world.star_searched.values():
		objects_checked += checked.size()
	check(objects_checked == Night.ROOMS.size()*Night.STAR_SPOT_COUNT-1,
		"every room and every other hiding spot can be searched before finding the star")
	var star_point: Vector2 = world.camera.unproject_position(world.bench.to_global(
		Vector3(-2.55+2.53*world.game.star_spot,.33,0)))
	mouse_button(star_point,true)
	mouse_button(star_point,false)
	check(world.task_raccoon.texture == RaccoonPlayer.TEXTURES.delighted, "Star discovery shows the delighted pose")
	check(world.game.has_star and not world.bench.revealed_star.visible and not world.packed_nodes.has("star"),
		"the star is awarded immediately and stays hidden until the object lifts")
	if not capture_dir.is_empty():
		await create_timer(.77).timeout
		check(world.bench.sounds.last_played.has("star_shimmer"),"the star sparkle plays on the reveal")
		check(world.bench.revealed_star.visible,"the lifted object reveals the star before the cart transfer")
		await take("36-star-reveal")
	tick(1.4)
	check(world.packed_nodes.has("star"),"the discovered star transfers to the cart after the reveal")
	check(world.packed_nodes.size()==20,"all 19 completed tasks and the star have entries on the cart")
	if not capture_dir.is_empty():
		await take("19-loaded-cart")
		world.back_out()
		tick(.76)
		Input.action_press("right")
		tick(.13)
		Input.action_release("right")
		var cart_focus: Vector3 = world.cart.position.lerp(world.player.position,.36)+Vector3.UP*.53
		world.camera.size = 5.6
		world.camera.position = cart_focus+Vector3(1.4,5.6,8.2)
		world.camera.look_at(cart_focus)
		await take("20-cart-detail")
		world.refresh_camera(1)
	check(world.game.room_count()==8,"all eight room objectives completed")
	move_to_room("X")
	press("Push the cart outside")
	check(world.ended,"reached the full ending")
	check(world.player.current_pose == "croissant", "Full ending uses the croissant pose")
	check(world.ending_art.visible and world.ending_star.visible,"full cove ending displays the earned tree topper")
	check(world.bench.sounds.feedback_player.stream.resource_path.ends_with("success.wav"),"the cove plays the success cue")
	check(world.eviction_panel.visible and world.eviction_panel.get_parent() == world.cover_card
		and world.eviction_label.text.ends_with(str(world.game.evictions)),
		"the star ending shows the eviction total")
	var elapsed: int = world.elapsed_seconds()
	var time_label: Label = world.cover_card.get_node("ElapsedTime").get_child(0)
	check(time_label.text == "Time elapsed  ·  %d:%02d" % [floori(elapsed/60.0),elapsed%60],
		"the victory card shows the elapsed time")
	await take("06-croissant")
	await process_frame
	check_ending_alignment()
	check(FileAccess.file_exists(world.current_save),"isolated run saved")
	if not world.server.is_empty():
		await create_timer(.30).timeout
	var control := Night.new(473,world.bank)
	var repeated := Night.new(473,world.bank)
	check(control.rules.open_min == 18 and control.rules.open_max == 30,
		"room bookings use the shorter window")
	var opening_orders := {}
	for seed_value in range(24):
		var opening := Night.new(seed_value,world.bank)
		check(opening.available_at.values().all(func(due): return due >= 18 and due <= 30),
			"both starting rooms use the full booking range")
		opening_orders[signf(opening.available_at.A - opening.available_at.F)] = true
	check(opening_orders.has(-1.0) and opening_orders.has(1.0),
		"either starting room can be booked first")
	check(control.rules.duration == 330, "the night timer starts at five minutes and thirty seconds")
	var older_bank: Dictionary = world.bank.duplicate(true)
	older_bank.rules.duration = 445
	older_bank.rules.open_min = 22
	older_bank.rules.open_max = 32
	var updated_rules: Dictionary = Night.new(473,older_bank).rules
	check(updated_rules.duration == 330 and updated_rules.open_min == 18 and updated_rules.open_max == 30,
		"older default rule sets respect the new timing")
	var room_durations := {"D":Vector2(56,60),"E":Vector2(20,24),"A":Vector2(23,27),
		"F":Vector2(26,30),"H":Vector2(29,33),"C":Vector2(33,37),"G":Vector2(33,37),"B":Vector2(38,42)}
	for id: String in room_durations:
		var observed := {}
		var limits: Vector2 = room_durations[id]
		for attempt in range(24):
			var duration := control.visit_window(id)
			check(duration >= limits.x and duration <= limits.y,"Room %s respects its grace bounds" % id)
			observed[duration] = true
		check(observed.size() > 1,"Room %s varies its grace period between visits" % id)
	var resumed_timing := Night.new(473,world.bank)
	resumed_timing.restore(control.checkpoint().duplicate(true))
	check(control.visit_window("D") == resumed_timing.visit_window("D"),
		"resuming a night preserves the visit timing sequence")
	check(control.ending().is_empty(),"the front exit stays locked on a new run")
	control.has_star = true
	check(control.ending().is_empty(),"a star cannot substitute for the core objectives")
	check(control.star_room == repeated.star_room and control.star_spot == repeated.star_spot,"star placement is seeded")
	var placements := {}
	for seed_value in range(512):
		var sample := Night.new(seed_value,world.bank)
		check(sample.star_room in "ABCDEFGH","star stays in a room")
		placements["%s:%d" % [sample.star_room,sample.star_spot]] = true
	check(placements.size() == Night.ROOMS.size()*Night.STAR_SPOT_COUNT,"all 24 hiding spots can be selected")
	for task: String in ["books","snacks","lining","mittens","gifts","laptop","winter_bag","postcard"]:
		var layout: Array = Jobs.stages(task,41)
		check(layout == Jobs.stages(task,41),"same layout when revisiting "+task)
		var variants := {}
		for seed_value in range(12):
			variants[JSON.stringify(Jobs.stages(task,seed_value))] = true
		check(variants.size() > 1,"replays deal different layouts for "+task)
	for seed_value in range(12):
		var liner: Dictionary = Jobs.stages("lining",seed_value)[0]
		var visible_scraps: Array = liner.items.map(func(piece: Array): return piece[0])
		var required_scraps: Array = liner.slots.map(func(slot: Array): return slot[2][0])
		check(visible_scraps.size() == 6 and visible_scraps.all(func(scrap): return visible_scraps.count(scrap) == 1),
			"every lining layout deals six distinct colors")
		check(required_scraps.size() == 4 and liner.slots.all(func(slot): return slot[2].size() == 1) and
			required_scraps.all(func(scrap): return scrap in visible_scraps and required_scraps.count(scrap) == 1),
			"each of the four corners accepts exactly one different scrap")
	var atlas_covers := {}
	for seed_value in range(12):
		for book_stage: Dictionary in Jobs.stages("books",seed_value):
			var target_id: String = book_stage.slots[0][2][0]
			var requested: Array = book_stage.items.filter(func(book): return book[0] == target_id)[0]
			check(book_stage.prompt == "Find the %s with the %s cover for the returns tray." % [
				String(requested[2]).to_lower(),requested[3]],"book clues keep the same sentence structure")
			for book: Array in book_stage.items:
				if book[0] == "atlas":
					atlas_covers[book[1]] = true
	check(atlas_covers.size() > 1,"a book title can appear with different cover colors")
	var stamp_options := {}
	var destinations := {}
	for seed_value in range(50):
		var postcard: Dictionary = Jobs.stages("postcard",seed_value)[0]
		stamp_options[postcard.slots[1][2][0]] = true
		for letter: Array in Jobs.stages("sort_mail",seed_value)[0].items:
			destinations[letter[2]] = true
	check(stamp_options.size() == 3 and destinations.size() == 18,"Room G draws every stamp and address across multiple games")

	var arrivals := control.bookings(300)
	check(arrivals == repeated.bookings(300) and control.open_rooms == repeated.open_rooms,"night schedule reproducible")
	var fair := Night.new(73,world.bank)
	var first_open := {"A":true,"F":true}
	for second in range(1,161):
		fair.bookings(1.0,"A",35.0)
		check(fair.open_rooms.values().count(true) == 2,"the booking rotation keeps two task rooms open")
		if second < 35:
			check(fair.can_enter("A"),"an active visit receives the full working window")
		for id: String in fair.open_rooms:
			if fair.can_enter(id):
				first_open[id] = true
			else:
				check(fair.clock - fair.closed_since[id] < Night.MAX_OCCUPIED_SECONDS,
					"no unfinished room is occupied past its deadline")
		if second == 40:
			check(first_open.size() == Night.ROOMS.size(),"every room becomes available in the first 40 seconds")
	var worksheet_visit := Night.new(71,world.bank)
	worksheet_visit.open_rooms["D"] = true
	worksheet_visit.open_rooms["A"] = false
	worksheet_visit.available_at.erase("A")
	worksheet_visit.available_at["D"] = 23.0
	var worksheet_window := worksheet_visit.visit_window("D")
	check(not worksheet_visit.bookings(worksheet_window - .05,"D",worksheet_window).has("D") and
		worksheet_visit.can_enter("D"),"Room D remains open throughout its longer grace period")
	check(worksheet_visit.bookings(.1,"D",worksheet_window).has("D") and
		worksheet_visit.room_occupied("D"),"a student can still take Room D after its grace period")
	var advancing := Night.new(71,world.bank)
	advancing.bookings(29.0,"F",INF)
	check(advancing.can_enter("F"),"the opening stays held while the player is walking there")
	advancing.bookings(34.0,"F",advancing.clock+35.0)
	check(advancing.can_enter("F"),"travel does not consume the room's working window")
	var complete_tasks: Dictionary = world.game.finished.duplicate()
	var seven_rooms := complete_tasks.duplicate()
	for job: String in Night.ROOMS[6][3]:
		seven_rooms.erase(job)
	await world.start_game()
	world.game.finished = seven_rooms.duplicate()
	world.game.sheet["sent"] = true
	world.game.printer = "done"
	check(world.game.room_count() == 7 and world.game.ending().is_empty(),"seven packed rooms alone do not unlock the exit")
	world.game.has_star = true
	world.game.finished.erase("paws")
	check(world.game.ending().is_empty(),"star credit still requires clean paws")
	world.game.finished["paws"] = true
	move_to_room("X")
	check(button_named("Push the cart outside") == null and not world.ended,
		"seven packed rooms plus the star cannot leave early")
	world.game.clock = float(world.game.rules.duration)-.04
	tick(.15)
	check(world.ended and world.ending_star.visible and world.game.room_count() == 7,
		"seven packed rooms plus the star leave automatically at closing")
	await take("40-seven-rooms-and-star")
	await world.start_game()
	world.game.finished = complete_tasks
	world.game.sheet["sent"] = true
	world.game.printer = "done"
	move_to_room("X")
	press("Push the cart outside")
	check(world.ended and world.player.current_pose == "croissant","a completed run without the star reaches the cove")
	check(world.ending_art.visible and not world.ending_star.visible,"the cove leaves the topper off when the star was missed")
	check(world.eviction_panel.visible and world.eviction_label.text.ends_with("0"),"a clean run displays zero evictions")
	await take("09-cove-without-star")
	await process_frame
	check_ending_alignment()
	if not world.server.is_empty():
		await create_timer(.30).timeout
	await world.start_game()
	world.game.has_star = true
	world.game.clock = float(world.game.rules.duration)-.04
	tick(.15)
	check(world.ended and world.player.current_pose == "pleading","an unfinished cart with the star still gets evicted at closing")
	check(world.ending_art.visible and not world.ending_star.visible,"eviction displays the closing-time panel")
	check(not world.cover_card.has_node("ElapsedTime"),"the timer panel only appears after a victory")
	check(world.bench.sounds.feedback_player.stream.resource_path.ends_with("failure.wav"),"the closing-time ending plays the failure cue")
	check(world.eviction_panel.visible and world.eviction_label.text.ends_with("1"),"closing-time removal counts once")
	await take("11-closed")
	await process_frame
	check_ending_alignment()
	if not world.server.is_empty():
		await create_timer(.30).timeout
	await world.start_game()
	make_room_open("G")
	move_to_room("G")
	world.visit_until = world.game.clock
	world.game.available_at.G = world.game.clock + .04
	tick(1.1)
	check(world.cinema == "speech" and not world.header.visible and not world.room_roofs.G.visible,
		"the north-row Mail Room keeps its conversation clear")
	for entry: Array in world.room_walls.G:
		check(entry[0].visible and entry[0].material_override == entry[1] and entry[1].albedo_color.a < .5,
			"Room G walls stay translucent behind the characters")
	await take("16-mail-eviction")
	tick(3.62)
	var mail_head: Vector2 = world.camera.unproject_position(world.player.position + world.camera.global_basis.y*1.65)
	check(world.cinema == "sad" and not world.room_roofs.G.visible and
		not world.banner.get_global_rect().has_point(mail_head),"the Mail Room roof and title clear the sad pose")
	tick(world.pleading_duration()+.06)
	check(world.room_roofs.G.visible and not world.room_visitors.G.sprite.no_depth_test and
		world.room_visitors.G.sprite.render_priority == 0,"the north-row student also returns below the frosted roof")
	await world.start_game()
	world.game.finished = seven_rooms.duplicate()
	world.game.finished.erase("printout")
	world.game.has_star = true
	check(world.game.ending().is_empty(),"star credit still requires the printout")
	world.game.sheet["sent"] = true
	world.game.printer = "jam"
	world.game.printer_at = world.game.clock+.08
	tick(2.0)
	check(world.game.printer == "output","the printer jam clears without player intervention")
	world.game.printer = "jam"
	world.game.printer_at = INF
	world.game.clock = float(world.game.rules.duration)-.04
	tick(.15)
	check(world.closing and not world.ended and world.game.printer == "output" and not world.printer_button.disabled,
		"the printer cannot strand a finished cart at closing time")
	move_to_room("P")
	press("Collect and staple")
	for page in ["1","2","3"]:
		drag(page,page)
	await do_craft()
	tick(.45)
	check(world.ended and world.ending_star.visible,"the last printout triggers the automatic star exit after closing")
	check(world.elapsed_seconds() > int(world.game.rules.duration),"elapsed time includes work finished after closing")
	await world.start_game()
	world.game.finished = complete_tasks.duplicate()
	world.game.finished.erase("paws")
	world.game.sheet["sent"] = true
	world.game.printer = "done"
	world.game.clock = float(world.game.rules.duration)-.04
	tick(.15)
	check(world.closing and not world.ended and not world.reception_button.disabled,
		"paws can be cleaned after closing when they are the last task")
	move_to_room("S")
	press(Night.TASKS.paws)
	var pump: Vector2 = world.camera.unproject_position(world.bench.washing.press_here.global_position)
	mouse_button(pump,true)
	mouse_button(pump,false)
	tick(Washing.DURATION + .50)
	check(not world.ended and world.game.ending() == "full","cleaning paws opens the manual exit without a star")
	move_to_room("X")
	press("Push the cart outside")
	check(world.ended and not world.ending_star.visible,"the manual exit still works after overtime")
	await world.start_game()
	world.game.star_room = "A"
	world.game.mark_finished("box","A")
	world.game.mark_finished("laptop","A")
	world.refresh_hud()
	check(not world.room_buttons.A.disabled and world.game.open_rooms.values().count(true) == 2,
		"a packed room can be searched without using either task slot")
	for row: Array in Night.ROOMS:
		if row[0] != "H":
			for task: String in row[3]:
				world.game.mark_finished(task,row[0])
			var remaining: int = Night.ROOMS.size() - world.game.room_count()
			var expected := 2 if remaining > 3 else 1
			check(world.game.open_rooms.values().count(true) == expected,
				"the number of task openings changes at three unfinished rooms")
	world.game.packed_bookings.A.occupied = true
	world.refresh_hud()
	check(not world.room_buttons.A.disabled and not world.game.can_enter("A"),
		"a packed room with a visitor keeps its doorway search")
	move_to_room("A")
	check(absf(world.player.position.z) < world.HALL_LANE,
		"the raccoon stays in the hallway while searching an occupied packed room")
	press("Look for the Christmas star")
	var packed_star: Vector2 = world.camera.unproject_position(world.bench.to_global(
		Vector3(-2.55+2.53*world.game.star_spot,.33,0)))
	mouse_button(packed_star,true)
	mouse_button(packed_star,false)
	tick(1.4)
	check(world.game.has_star and world.room_buttons.A.disabled,
		"collecting the star closes the exception immediately")
	world.back_out()
	tick(1.2)
	check(world.station.is_empty() and world.player.position.z > -.1,
		"the raccoon can still leave a packed room after finding the star")
	check(world.game.can_enter("H") and world.game.open_rooms.values().count(true) == 1,
		"the last unfinished room stays available")
	check(not world.game.bookings(130).has("H") and world.game.can_enter("H"),
		"booking timers never evict from the last available objective")
	var old := Night.new(41,world.bank)
	old.star_room = "G"
	old.finished = {"box":true,"laptop":true}
	var resumed := Night.new(41,world.bank)
	resumed.restore(old.checkpoint())
	check(not resumed.available_at.has("A") and resumed.open_rooms.values().count(true) == 2,
		"resuming an older checkpoint retires completed rooms and restores both slots")
	var late := Night.new(41,world.bank)
	for row: Array in Night.ROOMS:
		if row[0] not in ["A","F","H"]:
			for task: String in row[3]:
				late.finished[task] = true
	var late_resume := Night.new(41,world.bank)
	late_resume.restore(late.checkpoint())
	check(late_resume.open_rooms.values().count(true) == 1 and late_resume.can_enter("A"),
		"an older save with three unfinished rooms resumes with one task opening")
	check(not late_resume.bookings(40.0,"A",45.0).has("A") and late_resume.can_enter("A"),
		"the solo opening honors a protected visit past a waiting room deadline")
	check(late_resume.bookings(5.0,"A",45.0).has("A") and not late_resume.can_enter("A") and
		late_resume.open_rooms.values().count(true) == 1,"the solo opening rotates as soon as protection ends")
	world.bench.sounds.stop_feedback()
	world.bench.sounds.set_pouring(false)
	for voice: AudioStreamPlayer in world.bench.sounds.voices.values():
		voice.stop()
	await create_timer(.5).timeout
	world.free()
	await create_timer(.2).timeout
	print("CHRISTMAS PLAYTHROUGH: ", failures.size()," failures")
	quit(1 if not failures.is_empty() else 0)
