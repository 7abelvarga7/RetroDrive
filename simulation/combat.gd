extends RefCounted
const Car := preload("res://simulation/car.gd")
const NAMES := ["FISTS","BAT","KNIFE","PISTOL","REVOLVER","SHOTGUN","SMG","RIFLE","DINER BAGEL"]
const BAGEL := 8
const CENTER := Vector2(320,180)
const DELAYS := [0.34,0.58,0.29,0.31,0.54,0.79,0.11,0.18,0.45]
const REACH := [1.8,2.4,1.95,18,20,12,17,26,15]
const POWER := [6,13,10,10,22,30,6,13,0]
var slot := 0
var wheel := false
var cooldown := 0.0
var marker := 0.0
var aiming := false
var held := false

static func sector_center(index: int) -> Vector2:
	return (CENTER+Vector2.from_angle(index*TAU/NAMES.size()-PI/2)*100).round()

func select(mouse: Vector2) -> void:
	var dir := mouse-CENTER
	if dir.length() > 16:
		slot = posmod(roundi((dir.angle()+PI/2)*NAMES.size()/TAU),NAMES.size())

func update(game: Node,dt: float) -> void:
	cooldown = maxf(0,cooldown-dt)
	marker = maxf(0,marker-dt)
	var pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	aiming = not game.riding and (pressed or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	var trigger := pressed and (not held or slot in [6,7])
	held = pressed
	if not aiming:
		return
	var mouse: Vector2 = game.pixels.get_mouse_position()
	var origin: Vector3 = game.camera.project_ray_origin(mouse)
	var ray: Vector3 = game.camera.project_ray_normal(mouse)
	var point := origin+ray*((1.02-origin.y)/ray.y)
	var dir: Vector2 = game.pos.direction_to(Vector2(point.x,point.z))
	game.facing = dir
	if cooldown <= 0 and trigger:
		strike(game,dir)

func strike(game: Node,dir: Vector2) -> void:
	cooldown = DELAYS[slot]
	if slot == BAGEL:
		toss(game,dir)
		return
	var target: Variant = null
	var distance: float = REACH[slot]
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
	if slot >= 3:
		trail(game,game.pos,end)
		game.wanted.report(3)
		game.shake = 2.25 if slot in [4,5] else 1.0
	else:
		game.audio.play("impact",-16)
		game.effects.puff(game.ground(end)+Vector3.UP,Color("fff0ba"),0.18)
	if target == null:
		return
	marker = 0.17
	if target is Car:
		if slot>=3 and absf(dir.cross(target.pos-game.pos))>target.radius*0.56:
			target.puncture()
		if target.kind=="armored" and not target.door_open and (game.pos-target.pos).dot(target.forward())<0:
			target.door_open = true
			game.missions.cash += 500
			game.missions.notify(game,"CASH +500")
			for i in 12:
				game.effects.particle(game.effects.cube(Color("93fc87")),target.position+Vector3.UP,Vector3(randf_range(-2,2),3,randf_range(-2,2)),1.6,true,Vector3(0.34,0.09,0.19))
		target.damage(POWER[slot])
		game.wanted.report(5)
	elif target.has("hp"):
		target.hp -= 2 if POWER[slot] >= 13 else 1
		game.wanted.report(32)
	else:
		target.down = 5.0
		for bystander: Dictionary in game.traffic.walkers:
			if bystander != target and bystander.pos.distance_squared_to(end)<100:
				bystander.fear = 1.85
				bystander.escape = end.direction_to(bystander.pos)
		game.wanted.report(20)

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
	var destination: Vector2 = game.pos+dir*REACH[BAGEL]
	var distance: float = game.path_length(game.pos,destination)
	if game.story:
		var sensor: Vector2 = game.story.props.SENSOR-game.pos
		var along := sensor.dot(dir)
		if along > 0 and along <= distance and absf(sensor.cross(dir)) < 1.25:
			distance = along
			game.story.short_sensor(game)
	var shape := TorusMesh.new()
	shape.inner_radius = 0.12
	shape.outer_radius = 0.32
	shape.rings = 10
	shape.ring_segments = 5
	shape.material = game.effects.cube(Color("ffc052")).material
	var v: Vector3 = game.ground(dir)*distance/0.4+Vector3.UP*2.8
	game.effects.particle(shape,game.ground(game.pos)+Vector3.UP,v,0.4,true,Vector3.ONE)
	game.audio.play("ring",-16,0.69)
