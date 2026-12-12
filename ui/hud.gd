extends Control
const Lettering := preload("res://ui/type.gd")
const Combat := preload("res://simulation/combat.gd")
const INK := Lettering.INK
const GOLD := Lettering.GOLD
const CREAM := Lettering.CREAM
var font := Lettering.new()
var game: Node

func setup(parent: Node) -> void:
	game = parent
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640,360)
	game.pixels.add_child(self)

func _draw() -> void:
	if game.outcome != "":
		draw_rect(Rect2(0,154,640,52),Color(0.06,0.04,0.12,0.8))
		font.text(self,Vector2(320,162),game.outcome,Color("f65860"),3,true,true)
		font.text(self,Vector2(320,192),"ENTER TO RETURN",CREAM,1,true)
		return
	if game.combat.wheel:
		draw_rect(Rect2(0,0,640,360),Color(0.05,0.04,0.15,0.5))
		draw_circle(Vector2(320,180),111,INK)
		draw_circle(Vector2(320,180),109,Color("4c3e68"))
		draw_circle(Vector2(320,180),104,INK)
		for i in 8:
			var c := Vector2(320,180)+Vector2.from_angle(i*PI/4-PI/2)*74
			var selected: bool = i == game.combat.slot
			draw_rect(Rect2(c.round()-Vector2(27,10),Vector2(54,20)),GOLD if selected else Color("473457"))
			font.text(self,c-Vector2(0,3),Combat.NAMES[i],INK if selected else CREAM,1,true)
		font.text(self,Vector2(320,169),"RELEASE",GOLD,1,true)
		font.text(self,Vector2(320,182),"TAB",CREAM,2,true)
		return
	if game.combat.aiming:
		var p: Vector2 = game.pixels.get_mouse_position().round()
		var hit: bool = game.combat.marker > 0
		for i in 4:
			var dir := Vector2.from_angle(PI*i/2+(PI/4 if hit else 0.0))
			draw_line(p+dir*3,p+dir*7,Color("ff454a") if hit else CREAM,1)
