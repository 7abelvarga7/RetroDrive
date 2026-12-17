extends RefCounted
const Car := preload("res://simulation/car.gd")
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
	# The rig has real geometry. Preserve the frame index for gameplay
	# queries without baking and immediately discarding a 2D costume.
	var sprite := Sprite3D.new()
	sprite.hframes = 16
	sprite.vframes = ROWS
	sprite.set_meta("role",role)
	sprite.set_meta("variant",id)
	sprite.set_meta("catalog",catalog)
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

func cast_member(id: int) -> Sprite3D:
	var actor := civilian(id,"cast")
	style_actor(actor,id,0,0)
	return actor

static func style_actor(actor: Sprite3D,id: int,look: int,hair: int) -> void:
	var colors_for_actor := palette(id)
	var clothes := palette(look if look else id)
	for key in ["shirt","pants","shoes"]: colors_for_actor[key] = clothes[key]
	if hair: colors_for_actor.hair = palette(id+hair).hair
	var style := {"palette":colors_for_actor,"hair":hair,"look":look}
	if actor.get_meta("variant")==id and actor.get_meta("style",{})==style: return
	actor.set_meta("variant",id)
	actor.set_meta("style",style)
	var old := actor.get_node_or_null("Civilian")
	if old: old.free()

static func rig_for(sprite: Sprite3D) -> Civilian:
	var rig := sprite.get_node_or_null("Civilian") as Civilian
	if not rig:
		rig = Civilian.new()
		rig.name = "Civilian"
		sprite.add_child(rig)
		rig.configure(sprite.get_meta("catalog"),sprite.get_meta("variant"),sprite.get_meta("role"),sprite.get_meta("style",{}))
	return rig

static func pose(sprite: Sprite3D, pos: Vector2, direction: Vector2, speed: float, clock: float, aiming := false, fallen := false, crouching := false) -> void:
	var projected := direction.rotated(PI/4.0) * Vector2(1,0.57735)
	var column := posmod(roundi(projected.angle()*8/PI),16)
	var row := 0
	if speed > 0.1:
		row = (5 if speed > 4.0 else 1) + int(clock * (12 if speed > 4.0 else 8)) % 4
	if aiming: row = 10
	if fallen: row = 9
	sprite.frame = row*16 + column
	if sprite.has_meta("role"):
		var deck := 0.058 if pos.y>89 and pos.y<99 and Terrain.promenade(pos)>0 else 0.04
		sprite.transform = Transform3D(Basis.IDENTITY,Vector3(pos.x,Terrain.floor_level(pos)+deck,pos.y))
		if not sprite.visible: return
		var action: String = sprite.get_meta("gesture","")
		if fallen and action!="hit": action = "death"
		if sprite.has_meta("tourist"):
			sprite.get_meta("tourist").pose(direction,speed,clock,action)
		else:
			rig_for(sprite).animate(direction,speed,clock,action,aiming and not fallen,crouching and not fallen)
	else:
		sprite.position = Vector3(pos.x,0.12+Terrain.floor_level(pos),pos.y)

# Seat coordinates are local to the chassis, including its suspension and bank.
const SEATS := {
	"vela":Vector3(0.4,0.31,-0.125), "roadster":Vector3(0.41,0.32,-0.275), "convertible":Vector3(0.41,0.32,-0.275),
	"sunliner":Vector3(0.36,0.12,-0.24), "coral":Vector3(0.36,0.12,-0.24),
	"breeze":Vector3(-0.22,0.28,0.18), "lagoon":Vector3(0,0.382,-0.145),
	"rio":Vector3(0,0.48,-0.18), "atv":Vector3(0,0.49,-0.22)
}

static func seat(actor: Sprite3D,car: Node3D,clock: float,local: bool) -> void:
	var offset: Vector3 = SEATS.get(car.kind,Vector3(0,0.47,-0.22))
	actor.transform = Transform3D(Basis.IDENTITY,offset)
	if not local: actor.transform = car.transform*actor.transform
	var rig := rig_for(actor)
	rig.rotation.y = 0
	rig.animate(Vector2.DOWN,0,clock,"sit")
	var grip := Vector3(0.18,1.04,0.27)
	match car.kind:
		"rio": grip = Vector3(0.41,1.31,0.35)
		"lagoon": grip = Vector3(0.407,1.11,0.58)
		"breeze": grip = Vector3(0.14,0.95,0.57)
		"coral","sunliner": grip = Vector3(0.154,0.86,0.29)
		"atv": grip = Vector3(0.36,1.14,0.37)
		_:
			if car.category=="bike": grip = Vector3(0.285,1.05,0.39)
	rig.drive_pose(grip-Vector3(0,offset.y,offset.z),car.category=="bike" or car.kind=="atv")

func drivers(game: Node) -> void:
	for car: Car in game.cars:
		if car!=game.riding and not car.driver and car.pilot.is_empty(): continue
		var open: bool = car.category=="bike" or SEATS.has(car.kind)
		var active: bool = open and not car.wreck and not car.pilot.is_empty() and car.visible
		if car==game.riding:
			game.player.visible = active
			if active: seat(game.player,car,game.clock,false)
		var ai: bool = active and car!=game.riding and car.pos.distance_squared_to(game.pos)<1800
		if ai and not car.driver:
			car.driver = civilian(20+car.tint%8)
			car.add_child(car.driver)
		if car.driver:
			car.driver.visible = ai
			if ai: seat(car.driver,car,game.clock,true)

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
