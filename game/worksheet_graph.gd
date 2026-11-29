extends Control

signal selected(x: int, y: int)

const PAPER := Color("#fff5dd")
const GRID := Color("#b7c4b0")
const AXIS := Color("#657267")
const PENCIL := Color("#70429c")
const TYPE = preload("res://assets/alegreya-bold.ttf")
var points: Dictionary
var cursor := Vector2i.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(225,228)
	focus_mode = Control.FOCUS_ALL
	tooltip_text = "Click where each point goes, or use the arrow keys and Enter."
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func coordinates(cell: Vector2i) -> Vector2:
	return Vector2(size.x*.5+cell.x*size.x*.234,109-cell.y*27)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	var line_left := Vector2(size.x*.14,28)
	var line_right := Vector2(size.x*.86,190)
	for x in range(-1,2):
		var at := coordinates(Vector2i(x,0))
		draw_line(Vector2(at.x,line_left.y),Vector2(at.x,line_right.y),AXIS if x==0 else GRID)
		draw_string(TYPE,Vector2(at.x-7,212),str(x),HORIZONTAL_ALIGNMENT_LEFT,-1,14,AXIS)
	for y in range(-3,4):
		var at := coordinates(Vector2i(0,y))
		draw_line(Vector2(line_left.x,at.y),Vector2(line_right.x,at.y),AXIS if y==0 else GRID)
		draw_string(TYPE,Vector2(8,at.y+5),str(y),HORIZONTAL_ALIGNMENT_LEFT,-1,14,AXIS)
	for x in range(-1,1):
		if points.has(x) and points.has(x+1):
			draw_line(coordinates(Vector2i(x,points[x])),coordinates(Vector2i(x+1,points[x+1])),PENCIL,2.8,true)
	for x: int in points:
		var at := coordinates(Vector2i(x,points[x]))
		draw_circle(at,6.2,PAPER,true,-1,true)
		draw_circle(at,4.5,PENCIL,true,-1,true)
	if has_focus():
		draw_arc(coordinates(cursor),10,0,TAU,24,PENCIL,1.4,true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = event.position
		var cell := Vector2i(clampi(roundi((local.x-size.x*.5)/(size.x*.234)),-1,1),
			clampi(roundi((109-local.y)/27),-3,3))
		if local.distance_to(coordinates(cell)) <= 19:
			cursor = cell
			grab_focus()
			plot()
		accept_event()
	elif event is InputEventKey and event.pressed:
		var offset: Vector2i = {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,
			KEY_UP:Vector2i.DOWN,KEY_DOWN:Vector2i.UP}.get(event.keycode,Vector2i.ZERO)
		if offset != Vector2i.ZERO:
			cursor = (cursor+offset).clamp(Vector2i(-1,-3),Vector2i(1,3))
			queue_redraw()
			accept_event()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			plot()
			accept_event()


func plot() -> void:
	selected.emit(cursor.x,cursor.y)
	queue_redraw()
