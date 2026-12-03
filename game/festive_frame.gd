extends Control

const GOLD := Color("#ebca87")
const PALE_GOLD := Color("#f2d7a2")
const FAINT_GOLD := Color("#d9b678a0")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x < 110.0 or size.y < 110.0:
		return
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = GOLD
	edge.set_border_width_all(1)
	edge.set_corner_radius_all(15)
	edge.anti_aliasing = true
	draw_style_box(edge, Rect2(Vector2(.5,.5),size-Vector2.ONE))
	for side in [7.0,size.y-7.0]:
		draw_line(Vector2(54,side),Vector2(size.x-54,side),FAINT_GOLD,1.0,true)
		draw_snowflake(Vector2(size.x*.5,side))
	for side in [7.0,size.x-7.0]:
		draw_line(Vector2(side,54),Vector2(side,size.y-54),FAINT_GOLD,1.0,true)
		draw_snowflake(Vector2(side,size.y*.5))
	for horizontal in [0,1]:
		for vertical in [0,1]:
			var inset := Vector2(1.0 if horizontal == 0 else size.x-1.0,1.0 if vertical == 0 else size.y-1.0)
			draw_set_transform(inset,0,Vector2(1-2*horizontal,1-2*vertical))
			draw_holly_corner()
	draw_set_transform(Vector2.ZERO)


func draw_holly_corner() -> void:
	var stem_a := Vector2(8,50)
	var stem_b := Vector2(50,8)
	curve(stem_a,Vector2(8,21),Vector2(21,8),stem_b)
	curve(Vector2(14,32),Vector2(10,21),Vector2(15,15),Vector2(22,14))
	curve(Vector2(32,14),Vector2(22,13),Vector2(20,9),Vector2(25,8))
	for leaf: Array in [
		[Vector2(9,39),Vector2(4,29),3.0],
		[Vector2(11,34),Vector2(20,27),3.1],
		[Vector2(18,22),Vector2(12,16),2.9],
		[Vector2(23,19),Vector2(27,27),3.2],
		[Vector2(35,11),Vector2(29,5),2.9],
		[Vector2(41,9),Vector2(35,18),3.0],
	]:
		draw_leaf(leaf[0],leaf[1],leaf[2])
	for berry: Vector2 in [Vector2(23,11),Vector2(28,12),Vector2(25,16)]:
		draw_arc(berry,1.8,0,TAU,12,PALE_GOLD,1.0,true)


func draw_leaf(base: Vector2, tip: Vector2, width: float) -> void:
	var stem := tip-base
	var crosswise := stem.normalized().orthogonal()*width
	curve(base,base+stem*.28+crosswise,tip-stem*.32+crosswise,tip)
	curve(tip,tip-stem*.32-crosswise,base+stem*.28-crosswise,base)
	draw_line(base,base+stem*.67,FAINT_GOLD,1.0,true)


func curve(start: Vector2, a: Vector2, b: Vector2, stop: Vector2) -> void:
	var points := PackedVector2Array()
	for i in range(13):
		points.append(start.bezier_interpolate(a,b,stop,i/12.0))
	draw_polyline(points,PALE_GOLD,1.0,true)


func draw_snowflake(at: Vector2) -> void:
	for i in range(6):
		var ray := Vector2.from_angle(i*TAU/6.0)
		var fork := at+ray*3.1
		draw_line(at,at+ray*4.5,PALE_GOLD,1.0,true)
		for side in [-1,1]:
			draw_line(fork,fork-ray.rotated(side*.68)*1.6,FAINT_GOLD,1.0,true)
