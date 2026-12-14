extends RefCounted
const Car := preload("res://simulation/car.gd")
static var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons.json"))
static var NAMES: Array = catalog.map(func(row: Dictionary) -> String: return row.name)
const CENTER := Vector2(320,180)
const BAGEL := 8
const PAGE_SIZE := 9
var page := 0
var armed: bool:
	get: return catalog[slot].mode in ["shot","auto","quiet","blast"]
var slot := 0
var wheel := false
var cooldown := 0.0
var marker := 0.0
var aiming := false
var held := false

static func sector_center(index: int) -> Vector2:
	return (CENTER+Vector2.from_angle(index*TAU/PAGE_SIZE-PI/2)*100).round()

func select(mouse: Vector2) -> void:
	var dir := mouse-CENTER
	if dir.length() > 16:
		slot = page*PAGE_SIZE+posmod(roundi((dir.angle()+PI/2)*PAGE_SIZE/TAU),PAGE_SIZE)

func update(game: Node,dt: float) -> void:
	cooldown = maxf(0,cooldown-dt)
	marker = maxf(0,marker-dt)
	var pressed: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (not game.riding and game.pad.trigger(true)>0.22)
	aiming = not game.riding and (pressed or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or (not game.view.active and game.pad.stick(true)!=Vector2.ZERO) or game.pad.trigger(false)>0.22)
	var trigger: bool = pressed and (not held or catalog[slot].mode == "auto")
	held = pressed
	if not aiming:
		return
	var dir: Vector2 = game.facing
	if not game.view.active:
		var mouse: Vector2 = game.pad.pointer(game)
		var origin: Vector3 = game.camera.project_ray_origin(mouse)
		var ray: Vector3 = game.camera.project_ray_normal(mouse)
		var point: Vector3 = origin+ray*((game.ground(game.pos).y+1.02-origin.y)/ray.y)
		dir = game.pos.direction_to(Vector2(point.x,point.z))
	game.facing = dir
	if cooldown <= 0 and trigger:
		strike(game,dir)

func strike(game: Node,dir: Vector2) -> void:
	var action: Dictionary = catalog[slot]
	game.life.train(1,0.35)
	cooldown = float(action.delay)*(1.0-float(game.life.heroes[game.life.current].skills[1])*0.001-(0.05 if game.life.current==0 else 0.0))
	if slot == BAGEL:
		toss(game,dir)
		return
	var target: Variant = null
	var distance: float = action.reach
	for car: Car in game.cars:
		if car.wreck or car.altitude > 2:
			continue
		var d: Vector2 = car.pos-game.pos
		var along := d.dot(dir)
		if along > 0 and along < distance and absf(d.cross(dir)) < car.radius+0.4:
			distance = along
			target = car
	for group: Array in [game.traffic.walkers,game.wanted.units]:
		for npc: Dictionary in group:
			if npc.get("down",0) > 0 or not npc.get("out",true):
				continue
			var d: Vector2 = npc.pos-game.pos
			if d.dot(dir) > 0 and d.dot(dir) < distance and absf(d.cross(dir)) < (1.03 if slot == 5 else 0.65):
				distance = d.dot(dir)
				target = npc
	var end: Vector2 = game.pos+dir*distance
	var obstruction: float = game.path_length(game.pos,end)
	if obstruction+0.02 < distance:
		end = game.pos+dir*obstruction
		target = null
	if action.mode not in ["shot","auto","quiet","melee"]:
		game.sandbox.gadget(game,action,end,target)
		return
	if armed:
		trail(game,game.pos,end)
		if action.mode!="quiet": game.sandbox.report(game,3)
		game.effects.particle(game.effects.cube(Color("e8ad48")),game.ground(game.pos)+Vector3.UP,game.ground(dir.orthogonal())*2+Vector3.UP*3,0.64,true,Vector3(0.08,0.11,0.19))
		game.shake = 2.25 if slot in [4,5] else 1.0
	else:
		game.audio.play("impact",-16)
		game.effects.puff(game.ground(end)+Vector3.UP,Color("fff0ba"),0.18)
	if target == null:
		return
	marker = 0.17
	if target is Car:
		if armed and absf(dir.cross(target.pos-game.pos))>target.radius*0.56:
			target.puncture()
		if target.kind=="armored" and not target.door_open and (game.pos-target.pos).dot(target.forward())<0:
			target.door_open = true
			game.missions.cash += 500
			game.missions.notify(game,"CASH +500")
			for i in 12:
				game.effects.particle(game.effects.cube(Color("93fc87")),target.position+Vector3.UP,Vector3(randf_range(-2,2),3,randf_range(-2,2)),1.6,true,Vector3(0.34,0.09,0.19))
		target.damage(float(action.power))
		game.sandbox.report(game,5)
	elif target.has("hp"):
		if game.sandbox.crouch and action.mode=="melee" and dir.dot(target.get("facing",Vector2.DOWN))>0.2:
			target.hp = 0
			return
		target.hp -= 2 if float(action.power) >= 13 else 1
		game.wanted.report(32)
	else:
		target.down = 5.0
		for bystander: Dictionary in game.traffic.walkers:
			if bystander != target and bystander.pos.distance_squared_to(end)<100:
				bystander.fear = 1.85
				bystander.escape = end.direction_to(bystander.pos)
		game.sandbox.report(game,20)

func trail(game: Node,a: Vector2,b: Vector2) -> void:
	var start: Vector3 = game.ground(a)+Vector3.UP*1.06
	var end: Vector3 = game.ground(b)+Vector3.UP*1.06
	if start.distance_squared_to(end) < 0.002:
		return
	game.audio.play("pop")
	game.effects.particle(game.effects.cube(Color("fff798")),start+start.direction_to(end)*0.85,Vector3.ZERO,0.085,false,Vector3.ONE*0.39)
	var line: MeshInstance3D = game.effects.particle(game.effects.cube(Color("ffce67")),(start+end)/2,Vector3.ZERO,0.067,false,Vector3(0.065,0.065,start.distance_to(end)))
	line.look_at(end)


func toss(game: Node,dir: Vector2) -> void:
	var destination: Vector2 = game.pos+dir*float(catalog[BAGEL].reach)
	var distance: float = game.path_length(game.pos,destination)
	if game.story:
		var sensor: Vector2 = game.story.props.SENSOR-game.pos
		var along := sensor.dot(dir)
		if along > 0 and along <= distance and absf(sensor.cross(dir)) < 1.25:
			distance = along
			game.story.short_sensor(game)
	for npc: Dictionary in game.traffic.walkers:
		if npc.pos.distance_to(game.pos+dir*distance)<8:
			npc.escape = npc.pos.direction_to(game.pos+dir*distance)
			npc.fear = 0.7
	var shape := TorusMesh.new()
	shape.inner_radius = 0.12
	shape.outer_radius = 0.32
	shape.rings = 10
	shape.ring_segments = 5
	shape.material = game.effects.cube(Color("ffc052")).material
	var v: Vector3 = game.ground(dir)*distance/0.4+Vector3.UP*2.8
	game.effects.particle(shape,game.ground(game.pos)+Vector3.UP,v,0.4,true,Vector3.ONE)
	game.audio.play("ring",-16,0.69)
