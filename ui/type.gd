extends RefCounted
const Language := preload("res://ui/language.gd")
const Bits := preload("res://art/letters.gd")
const INK := Color("211b33")
const CREAM := Color("fff1cc")
const GOLD := Color("ffbd52")
const CHARACTERS := Bits.CHARS + Bits.ACCENTED
var atlas: ImageTexture

func _init() -> void:
	var img := Image.create(CHARACTERS.length()*6,10,false,Image.FORMAT_RGBA8)
	for i in CHARACTERS.length():
		for j in 5:
			var bits := Bits.display_column(CHARACTERS[i],j)
			for k in 10:
				if bits & (1<<k):
					img.set_pixel(i*6+j,k,Color.WHITE)
	atlas = ImageTexture.create_from_image(img)

func text(node: CanvasItem,p: Vector2,message: String,color := CREAM,scale := 1,center := false,shadow := false) -> void:
	message = Language.get_text(message)
	var start := p.round()
	if center:
		start.x -= floorf(message.length()*scale*3.0)
	if shadow:
		text(node,start+Vector2(scale,scale),message,INK,scale)
	for ch: String in message.to_upper():
		var i := CHARACTERS.find(ch)
		if i >= 0:
			node.draw_texture_rect_region(atlas,Rect2(start-Vector2(0,3*scale),Vector2(6,10)*scale),Rect2(i*6,0,6,10),color)
		start.x += scale*6
