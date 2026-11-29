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
					drag(item,slot[0])
					break
	tick(.75 if id == "lantern" else .40)
	check(world.game.finished.has(id),"finished mini-task "+id)


func make_room_open(id: String) -> void:
	for key: String in world.game.open_rooms:
		world.game.open_rooms[key] = key == id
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
	var cast := Visitor.STUDENTS.duplicate()
	cast.append(Visitor.LIBRARIAN)
	check(cast.size() == 13, "12 students and librarian registered")
	for identity: String in cast:
		for pose: String in Visitor.POSES:
			var frame := load(Visitor.ROOT + identity + "/" + pose + ".webp") as Texture2D
			check(frame != null and frame.get_size() == Vector2(640, 640),
				"Imported NPC frame: " + identity + "/" + pose)
	check(world.librarian.current_pose == "seated", "Librarian begins in the reading pose")
	await take("01-cover")
	await world.start_game()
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
	var occupied_door: Vector3 = world.points.B
	check(not world.walkable(Vector3(occupied_door.x,.025,-1.31),
		Vector3(occupied_door.x,.025,-1.20)),"keyboard walking stops before a closed door")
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
	var hall_position: Vector3 = world.player.position
	for id: String in ["B","G","H"]:
		var front: Vector3 = world.points[id]
		world.player.position = Vector3(front.x+.23,.025,signf(front.z)*1.40)
		world.refresh_camera(1)
		world.refresh_room_privacy()
		check(world.player.sprite.no_depth_test,"the head draws clear of the door in "+id)
		check(world.room_doors[id].visible,"the occupied door stays visible in "+id)
		if id == "B":
			await take("33-hall-door-clear")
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
	packing("crates")
	press(Night.TASKS.lining)
	check(world.bench.visible,"lining scene visible")
	check(world.task_raccoon.texture == RaccoonPlayer.TEXTURES.tucked, "Bench uses the tucked-paws pose")
	var lining: Dictionary = Jobs.stages("lining",world.game.run_seed)[0]
	drag(lining.slots[0][2][0],"corner0")
	drag(lining.slots[1][2][0],"corner1")
	check(world.game.state("lining").placed.size()==2,"real pointer drops place two paper scraps")
	await take("03-crate")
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
	check(world.player.sprite.no_depth_test and world.speaker.sprite.no_depth_test,
		"both characters draw in front of furniture and floor trim during eviction")
	check(world.player.sprite.render_priority > 2 and world.speaker.sprite.render_priority > 2,
		"both transparent character sprites draw after the eviction backdrop")
	await take("04-visitor")
	tick(2.86)
	check(world.pop.visible,"three-second speech does not close early")
	tick(.20)
	check(not world.pop.visible and world.banner.text == "Evicted!","speech gives way to eviction")
	tick(.12)
	check(world.player.current_pose == "dash", "Dash frame for the eviction scuttle")
	tick(.65)
	check(world.cinema == "sad" and world.player.current_pose == "pleading",
		"Eviction swaps to the teary pleading pose")
	var head: Vector2 = world.camera.unproject_position(world.player.position + world.camera.global_basis.y*1.65)
	check(not world.banner.get_global_rect().has_point(head),"eviction title stays above the raccoon's head")
	check(not world.room_roofs.F.visible and world.cart.position == parked,
		"the roof stays cut away and the cart stays parked during eviction")
	check(world.room_visitors.F.current_pose == "seated" and world.room_visitors.F.visible,
		"Visitor settles into the reserved room after eviction")
	await take("05-evicted")
	tick(.94-world.cinema_time)
	check(world.cinema == "sad","the pleading beat is visible just before one second")
	tick(.10)
	check(world.cinema.is_empty(),"movement returns after the sad beat")
	check(world.header.visible and world.room_roofs.F.visible,"game panels and roof return after the eviction")
	check(not world.speaker.sprite.no_depth_test,"the visitor returns to normal depth after eviction")
	make_room_open("F")
	move_to_room("F")
	press(Night.TASKS.lining)
	check(world.game.state("lining").placed.size()==2,"crate retains both scraps after eviction")
	drag(lining.slots[2][2][0],"corner2")
	drag(lining.slots[3][2][0],"corner3")
	await take("15-lining-complete")
	tick(.40)
	await packing("blanket")
	check(world.game.room_count()==1,"three F mini-tasks make one room objective")
	var star_room: String = world.game.star_room
	var wrong_room := "B" if star_room == "A" else "A"
	make_room_open(wrong_room)
	move_to_room(wrong_room)
	press("Look for the Christmas star")
	for i in range(Night.STAR_SPOT_COUNT):
		var empty_spot: Vector2 = world.camera.unproject_position(world.bench.to_global(Vector3(-2.55+2.53*i,.33,0)))
		mouse_button(empty_spot,true)
		mouse_button(empty_spot,false)
	check(not world.game.has_star,"rooms without the star remain empty after searching every spot")
	world.back_out()
	check(button_named("Look for the Christmas star").disabled,"cleared room stays cleared")
	make_room_open(star_room)
	move_to_room(star_room)
	press("Look for the Christmas star")
	check(world.task_raccoon.texture == RaccoonPlayer.TEXTURES.hiding, "Star search uses the hiding pose")
	var star_point: Vector2 = world.camera.unproject_position(world.bench.to_global(
		Vector3(-2.55+2.53*world.game.star_spot,.33,0)))
	mouse_button(star_point,true)
	mouse_button(star_point,false)
	check(world.task_raccoon.texture == RaccoonPlayer.TEXTURES.delighted, "Star discovery shows the delighted pose")
	tick(.7)
	check(world.game.has_star,"randomized Christmas star can be found")
	check(world.game.ending().is_empty(),"finding the star does not unlock the exit")
	move_to_room("X")
	check(button_named("Push the cart outside") == null,"exit offers no departure with only the star and a partial cart")
	make_room_open("A")
	move_to_room("A")
	press(Night.TASKS.box)
	await take("17-flat-box")
	fold_key(KEY_LEFT)
	tick(.28)
	check(world.bench.placed.has("left"),"left arrow commits a folded panel")
	world.game.available_at.A = world.game.clock+.04
	tick(7.2)
	var preserved: Dictionary = world.read_checkpoint()
	check(preserved.night.progress.box.placed.has("left"),"eviction stores the folded panel")
	check(preserved.night.finished.has_all(["crates","blanket","lining"]),"earlier cart cargo survives eviction")
	await world.start_game(true)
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
	await take("12-book-shelf")
	var book_slot: Array = world.bench.stage.slots[0]
	for decoy: String in world.bench.items:
		if decoy not in book_slot[2]:
			drag(decoy,"bag")
			break
	check(world.bench.placed.is_empty(),"wrong book stays on the shelf")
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
	var bottle_body := AABB(Washing.BOTTLE+Vector3(-.28,.0,-.215),Vector3(.56,.73,.43))
	for sample in range(145):
		reach.pose(sample/60.0)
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
	await take("22-ornament-thread")
	finish_stroke()
	finish_stroke()
	await take("23-ornament-tied")
	tick(.76)
	check(world.game.finished.has("ornament") and world.packed_nodes.has("ornament"),
		"the thread is tied and the pinecone goes on the cart")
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
	await take("13-mitten-pairs")
	world.back_out()
	packing("mittens")
	packing("winter_bag")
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
	press("Open the rear panel")
	await take("08-printer")
	await do_craft()
	tick(5)
	press("Collect and staple")
	for page in ["1","2","3"]:
		drag(page,page)
	await do_craft()
	tick(.45)
	check(world.game.finished.size()==19,"all room tasks and both stations completed")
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
	await take("06-croissant")
	check(FileAccess.file_exists(world.current_save),"isolated run saved")
	if not world.server.is_empty():
		await create_timer(.30).timeout
	var control := Night.new(473,world.bank)
	var repeated := Night.new(473,world.bank)
	check(control.rules.open_min >= 28 and control.available_at.A >= 28,"the minimum reservation window is six seconds longer")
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
	var complete_tasks: Dictionary = world.game.finished.duplicate()
	await world.start_game()
	world.game.finished = complete_tasks
	world.game.sheet["sent"] = true
	world.game.printer = "done"
	move_to_room("X")
	press("Push the cart outside")
	check(world.ended and world.player.current_pose == "croissant","a completed run without the star reaches the cove")
	check(world.ending_art.visible and not world.ending_star.visible,"the cove leaves the topper off when the star was missed")
	await take("09-cove-without-star")
	if not world.server.is_empty():
		await create_timer(.30).timeout
	await world.start_game()
	world.game.has_star = true
	world.game.clock = float(world.game.rules.duration)-.04
	tick(.15)
	check(world.ended and world.player.current_pose == "pleading","an unfinished cart with the star still gets evicted at closing")
	check(world.ending_art.visible and not world.ending_star.visible,"eviction displays the closing-time panel")
	await take("11-closed")
	if not world.server.is_empty():
		await create_timer(.30).timeout
	await world.start_game()
	make_room_open("G")
	move_to_room("G")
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
	await world.start_game()
	world.game.finished = complete_tasks.duplicate()
	world.game.finished.erase("printout")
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
	check(not world.game.ending().is_empty(),"finishing the last printout unlocks the exit after closing time")
	print("CHRISTMAS PLAYTHROUGH: ", failures.size()," failures")
	quit(1 if not failures.is_empty() else 0)
