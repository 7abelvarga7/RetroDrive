extends RefCounted
const Bits := preload("res://art/letters.gd")
const INK := Color("211b33")
const CREAM := Color("fff1cc")
const GOLD := Color("ffbd52")
var atlas: ImageTexture

func _init() -> void:
	var img := Image.create(Bits.CHARS.length()*6,8,false,Image.FORMAT_RGBA8)
	for i in Bits.CHARS.length():
		for j in 5:
			var bits := Bits.column(Bits.CHARS[i],j)
			for k in 7:
				if bits & (1<<k):
					img.set_pixel(i*6+j,k,Color.WHITE)
	atlas = ImageTexture.create_from_image(img)

func text(node: CanvasItem,p: Vector2,message: String,color := CREAM,scale := 1,center := false,shadow := false) -> void:
	var start := p.round()
	if center:
		start.x -= floorf(message.length()*scale*3.0)
	if shadow:
		text(node,start+Vector2(scale,scale),message,INK,scale)
	for ch: String in message.to_upper():
		var i := Bits.CHARS.find(ch)
		if i >= 0:
			node.draw_texture_rect_region(atlas,Rect2(start,Vector2(6,8)*scale),Rect2(i*6,0,6,8),color)
		start.x += scale*6
