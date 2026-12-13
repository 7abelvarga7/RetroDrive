extends RefCounted
const Terrain := preload("res://world/terrain.gd")

const MASK := preload("res://art/people.gdshader")
const INK := Color("231c38")
const SKIN := Color.RED
const SHIRT := Color.GREEN
const ARMS := Color.BLUE
const PANTS := Color.YELLOW
const SHOES := Color.CYAN
const HAIR := Color.MAGENTA
static var colors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palettes.json"))
const FRAME := Vector2i(32,32)
const ROWS := 11
var sheets := {}
var outfits := {}
var catalog: RefCounted
const Civilian := preload("res://art/civilian.gd")

func civilian(id: int,role := "street") -> Sprite3D:
	var sprite := spawn(id)
	sprite.set_meta("role",role)
	sprite.set_meta("variant",id)
	sprite.set_meta("catalog",catalog)
	sprite.material_override = null
	sprite.texture = null
	sprite.rotation = Vector3.ZERO
	return sprite

static func palette(id: int) -> Dictionary:
	var outfit: Array = colors.cast.get(str(id),[
		colors.skin[id % colors.skin.size()], colors.tops[id % colors.tops.size()],
		colors.bottoms[(id*3)%colors.bottoms.size()],colors.hair[(id+1)%colors.hair.size()]])
	var skin := Color(outfit[0])
	return {"skin":skin,"arms":skin.darkened(0.12),"shirt":Color(outfit[1]),
		"pants":Color(outfit[2]),"hair":Color(outfit[3]),
		"shoes":Color("f8dfb3") if id%2 else Color("542b41")}

func spawn(id: int) -> Sprite3D:
	var body := id%3
	var accessory := (id/3)%4 if id != 99 else 2
	var key := body*4+accessory
	if not sheets.has(key):
		sheets[key] = _sheet(body,accessory)
	if not outfits.has(id):
		var mat := ShaderMaterial.new()
		mat.shader = MASK
		mat.set_shader_parameter("sheet",sheets[key])
		var colors := palette(id)
		for channel: String in colors:
			mat.set_shader_parameter(channel,colors[channel])
		outfits[id] = mat
	var sprite := Sprite3D.new()
	sprite.hframes = 16
	sprite.vframes = ROWS
	# 4.3's dummy renderer queries a missing Sprite3D mesh for material overrides.
	if DisplayServer.get_name() != "headless":
		sprite.texture = sheets[key]
		sprite.material_override = outfits[id]
	sprite.pixel_size = 1.0 / 15.0
	sprite.offset = Vector2(0,14)
	sprite.rotation = Vector3(deg_to_rad(-35.264), PI/4.0,0)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return sprite

static func pose(sprite: Sprite3D, pos: Vector2, direction: Vector2, speed: float, clock: float, aiming := false, fallen := false) -> void:
	if sprite.has_meta("role"):
		sprite.position = Vector3(pos.x,Terrain.floor_level(pos)+0.025,pos.y)
		if not sprite.visible: return
		var rig := sprite.get_node_or_null("Civilian") as Civilian
		if not rig:
			rig = Civilian.new()
			rig.name = "Civilian"
			sprite.add_child(rig)
			rig.configure(sprite.get_meta("catalog"),sprite.get_meta("variant"),sprite.get_meta("role"))
		var action: String = sprite.get_meta("gesture","")
		if fallen and action!="hit": action = "death"
		rig.animate(direction,speed,clock,action)
		return
	var projected := direction.rotated(PI/4.0) * Vector2(1,0.57735)
	var column := posmod(roundi(projected.angle()*8/PI),16)
	var row := 0
	if speed > 0.1:
		row = (5 if speed > 4.0 else 1) + int(clock * (12 if speed > 4.0 else 8)) % 4
	if aiming:
		row = 10
	if fallen:
		row = 9
	sprite.frame = row*16 + column
	sprite.position = Vector3(pos.x,0.12+Terrain.floor_level(pos),pos.y)

func rect(im: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	im.fill_rect(Rect2i(x-1,y-1,w+2,h+2),INK)
	im.fill_rect(Rect2i(x,y,w,h),col)

func _sheet(body: int, accessory: int) -> ImageTexture:
	var image := Image.create(32*16,32*ROWS,false,Image.FORMAT_RGBA8)
	for col in 16:
		var dir := Vector2.from_angle(col*PI/8)
		var side := roundi(dir.x*2.0)
		for row in ROWS:
			var tile := Image.create(32,32,false,Image.FORMAT_RGBA8)
			var stride := 0 if row == 0 or row >= 9 else [0,1,0,-1][(row-1)%4] as int
			var run := row >= 5 and row <= 8
			var y := 6 - absi(stride) - int(run)
			var w := [4,3,5][body] as int
			var x := 16 + (side if run else 0)
			for s in [-1,1]:
				var step := stride*int(s)*(2 if run else 1)
				var foot := 16+int(s)*2+roundi(step*dir.x*1.6)
				var fy := 28 - maxi(step,0)
				rect(tile,foot-1,y+15,3,fy-y-14,PANTS)
				rect(tile,foot-1+signi(side),fy,3,2,SHOES)
			rect(tile,x-w,y+9,w*2,8,SHIRT)
			rect(tile,x-w,y+16,w*2,2,PANTS)
			if body == 1:
				rect(tile,x-5,y+3,10,10,HAIR)
			rect(tile,x-4,y+1,8,8,SKIN)
			if dir.y < -0.5:
				rect(tile,x-4,y,8,7,HAIR)
			else:
				tile.fill_rect(Rect2i(x+side-2,y+5,1,2),INK)
				tile.fill_rect(Rect2i(x+side+1,y+5,1,2),INK)
			rect(tile,x-4,y,8,3,HAIR)
			if accessory == 1:
				rect(tile,x-5,y-1,10,3,SHIRT)
				rect(tile,x-6,y+2,12,1,SHIRT)
			if accessory == 2:
				rect(tile,x-4,y-1,8,4,HAIR)
				rect(tile,x+side-4,y+2,8,1,HAIR)
			if accessory == 3 and dir.y >= -0.5:
				tile.fill_rect(Rect2i(x+side-4,y+4,8,3),INK)
			for s in [-1,1]:
				if row == 10 and s == (1 if side >= 0 else -1):
					var origin := Vector2(x,y+11) + dir*3
					for j in 9:
						var tip := Vector2i((origin+dir*j).round())
						rect(tile,tip.x-1,tip.y-1,3,3,ARMS if j < 6 else INK)
				else:
					var ax := x+int(s)*w-1
					rect(tile,ax,y+10,2,3,SHIRT)
					rect(tile,ax,y+13,2,4+stride*int(s),ARMS)
			if row == 9:
				tile.rotate_90(CLOCKWISE)
				image.blit_rect(tile,Rect2i(0,0,32,22),Vector2i(col*32,row*32+10))
			else:
				image.blit_rect(tile,Rect2i(0,0,32,32),Vector2i(col*32,row*32))
	return ImageTexture.create_from_image(image)
