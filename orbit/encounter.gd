extends RefCounted
const Planet := preload("res://orbit/planet.gd")
const Props := preload("res://orbit/props.gd")
const Story := preload("res://orbit/serial.gd")
const TUNE := [1,3,0,2,1,0]
const PITCH := [0.75,0.94,1.12,1.5]
const TOTALS := [6,3,6,10,6,5,6,15,3,17]
var world: Planet
var id := 0
var count := 0
var total := 0
var at := PackedVector2Array()
var objects: Array[MeshInstance3D] = []
var used := {}
var buddy: MeshInstance3D
var icon: MeshInstance3D
var escort := Vector2.ZERO
var waypoint := Vector2.ZERO
var clock := 0.0
var timer := 0.0
var wave := 0
var ripple: MeshInstance3D
var crossed := false
var integrity := 100.0
var waiting := 0.0
var note := -1
var revealed := 0.0
var pulse_delay := 0.0
var locked := false
var finished := false
var failed := false
var enemies: Array[Dictionary] = []
var bot_mesh: ArrayMesh
var middle := false
var heat := 100.0

func setup(parent: Node,planet: Planet) -> void:
	world = planet
	id = world.index
	total = TOTALS[id]
	timer = 15
	var prop := Props.make(id)
	match id:
		1,3,4,5:
			var shape := Props.make(3,1) if id==1 else prop
			for i in total:
				var z := -(i+1)*float([0,44,0,56,35,135][id])
				var x := world.road(z)
				var h := 1.4
				if id==4: h = 3.9+float(i%2)*1.24
				_add(parent,Vector2(x,z),shape,h)
			if id==1:
				escort = Vector2(1,-2)
				buddy = Props.node(parent,prop,world.at(escort,1.2))
		2:
			for i in 4: _add(parent,Vector2(-12+i*8,-17),Props.make(2,i),1)
			waiting = 5.55
		7,9:
			_add(parent,Vector2(0,-16),Props.make(5) if id==7 else prop,2.4)
			objects[0].scale = Vector3.ONE*(2.4 if id==7 else 2.9)
			if id==9:
				var art := Props.Art.new()
				Props.ring(art,1.0,Props.CORAL,Vector3.RIGHT,Vector3.BACK,0.039)
				ripple = art.make(parent,world.at(at[0],0.84))
				ripple.hide()
			bot_mesh = Props.make(7)
			_spawn_wave(parent)
		_:
			for i in total:
				var p := Vector2(10*sin(i*1.72),-24-i*33) if id==0 else Vector2(sin(i*2.35)*30,-28-i*11)
				if id==0 and i==5: p = Vector2(0,5)
				if id==8: p = Vector2([27,-28,43][i],-53-i*60)
				var mesh := Props.make(8) if id==0 and i==5 else prop
				_add(parent,p,mesh,1.2)
				if id==8: objects[-1].hide()
	icon = Props.node(parent,Props.make(10),Vector3.ZERO)
	icon.scale = Vector3.ONE*0.41

func _add(root: Node,p: Vector2,mesh: Mesh,h: float) -> void:
	at.append(p)
	world.keep_clear.append(p)
	objects.append(Props.node(root,mesh,world.at(p,h)))

func _spawn_wave(parent: Node) -> void:
	wave += 1
	var amount := 3+wave if id==7 else 4
	for j in amount:
		var dir := Vector2.from_angle(j*TAU/amount+wave*1.3)
		var p := at[0]+dir*(30+j*2)
		enemies.append({"p":p,"body":Props.node(parent,bot_mesh,world.at(p,2)),"hp":2,"cool":1.0+j*0.37,"seed":dir.angle()})

func _advance(a: RefCounted,i: int) -> void:
	if i>=0:
		objects[i].hide()
		used[i] = true
	count += 1
	a.audio.play("ring",-16,0.85+0.045*count)
	a.pop(world.at(a.p,1),Props.GOLD)
	if count>=total: finished = true
	elif not middle and count>=total/2:
		middle = true
		a.radio = 5.2

func _nearest(p: Vector2) -> int:
	var near := -1
	var best := INF
	for i in at.size():
		if used.has(i): continue
		var d := p.distance_squared_to(at[i])
		if d<best:
			best = d
			near = i
	return near

func tick(a: RefCounted,dt: float,fire: bool) -> void:
	if finished or failed: return
	clock += dt
	var p: Vector2 = a.p
	var i := mini(count,at.size()-1)
	pulse_delay = maxf(0,pulse_delay-dt)
	revealed = maxf(0,revealed-dt)
	match id:
		0:
			objects[i].position = world.at(at[i],1.45+0.34*sin(clock*3))
			objects[i].rotation.y = clock*1.5
			if p.distance_to(at[i])<(a.parts.reach() if count<5 else 4): _advance(a,i)
		1:
			var dist := escort.distance_to(p)
			locked = dist>22
			if not locked and dist>1.8: escort = escort.move_toward(p,dt*(10 if a.chosen==3 else 7.9))
			buddy.position = world.at(escort,1.31+sin(clock*6)*0.15)
			buddy.rotation.y = atan2(p.x-escort.x,p.y-escort.y)
			if escort.distance_to(at[i])<6: _advance(a,i)
		2:
			waiting = maxf(0,waiting-dt)
			if waiting>0:
				i = TUNE[clampi(int((5.55-waiting)/0.88),0,5)]
				if note!=i:
					note = i
					a.audio.play("ring",-12,PITCH[i])
			else:
				i = _nearest(p)
				if fire and p.distance_to(at[i])<=4.2 and pulse_delay==0:
					pulse_delay = 0.44
					if i==TUNE[count]:
						_advance(a,-1)
						a.audio.play("ring",-11,PITCH[i])
					else:
						count = 0
						waiting = 5.55
						note = -1
						a.audio.play("impact",-19)
			for j in 4: objects[j].scale = Vector3.ONE*(1.55 if j==i else 1.0)
		3:
			timer -= dt
			if timer<=0: failed = true
			elif p.distance_to(at[i])<4.7:
				timer += 4.0
				_advance(a,i)
		4:
			objects[i].rotation.y = 0.26*sin(clock)
			var delta: float = a.altitude+1.1-(objects[i].position.y-world.height(at[i]))
			if p.distance_to(at[i])<3.6 and absf(delta)<2.35: _advance(a,i)
		5:
			heat = maxf(0,heat-6.4*dt)
			for j in range(maxi(0,count-1),mini(total,count+1)):
				if p.distance_to(at[j])<6.2:
					heat = minf(100,heat+65*dt)
					if j==count and heat>91: _advance(a,-1)
			if heat<=0: failed = true
		6:
			for j in total:
				if used.has(j): continue
				var t := clock*(0.66+j*0.035)+j*1.61
				at[j] = Vector2(7*sin(t*2),-18-j*12+5*cos(t))
				objects[j].position = world.at(at[j],1.15+absf(sin(clock*8))*0.23)
				objects[j].rotation.y = atan2(14*cos(2*t),-5*sin(t))
			i = _nearest(p)
			if fire and p.distance_to(at[i])<a.parts.reach(): _advance(a,i)
		7,9:
			i = 0
			_fight(a,dt,fire)
		8:
			if fire and pulse_delay<=0:
				pulse_delay = 1.2
				revealed = 3
				var distance := p.distance_to(at[i])
				a.pop(world.at(p,0.5),Props.MINT)
				a.audio.play("ring",-12,lerpf(1.7,0.61,minf(1,distance/100)))
				if distance<=7: _advance(a,i)
			objects[i].visible = not used.has(i) and (revealed>0 or p.distance_to(at[i])<10)
	waypoint = escort if locked else at[i]
	if id in [7,9] and not enemies.is_empty(): waypoint = enemies[_closest(p)].p
	icon.visible = not finished and (id!=8 or revealed>0 or p.distance_to(at[i])<10)
	icon.position = world.at(waypoint,(7.3 if id in [3,4] else 4.9)+0.4*sin(clock*3))
	icon.rotation.y = clock*1.8

func _closest(p: Vector2) -> int:
	var best := 0
	for i in enemies.size():
		if p.distance_squared_to(enemies[i].p)<p.distance_squared_to(enemies[best].p): best = i
	return best

func _fight(a: RefCounted,dt: float,fire: bool) -> void:
	var p: Vector2 = a.p
	for e in enemies:
		var dest: Vector2 = at[0] if id==7 else p
		var dir: Vector2 = e.p.direction_to(dest)
		var d: float = e.p.distance_to(dest)
		e.p += (dir*(3.3+wave*0.5 if d>4.5 else 0)+dir.orthogonal()*sin(clock+e.seed)*2.1)*dt
		e.body.position = world.at(e.p,2.15+0.49*sin(clock*3+e.seed))
		e.body.rotation.y = atan2(dir.x,dir.y)
		e.cool -= dt
		if d<9 and e.cool<=0:
			e.cool = 1.55
			if id==7: integrity -= 6
			elif not a.guard: a.hit(8)
			a.beam(e.body.position,world.at(dest,1.7),Props.CORAL)
	if integrity<=0: failed = true
	if id==9:
		objects[0].rotation.z = 0.13*sin(clock)
		objects[0].rotation.y = atan2(p.x-at[0].x,p.y-at[0].y)
		ripple.visible = enemies.is_empty()
		if enemies.is_empty():
			var phase := fposmod(clock,3.8)
			var radius := 1.0+phase*9.2
			if phase<dt: crossed = false
			ripple.scale = Vector3(radius,3.5,radius)
			if not crossed and absf(p.distance_to(at[0])-radius)<0.94:
				crossed = true
				if not a.guard and a.altitude<1.6: a.hit(18)
			objects[0].scale = Vector3.ONE*(2.9 if phase>1 else 2.24)
	if not fire or pulse_delay>0: return
	var target := _closest(p) if not enemies.is_empty() else -1
	var q: Vector2 = at[0] if target<0 else enemies[target].p
	if q.distance_to(p)>29: return
	pulse_delay = 0.32
	var power: int = 1+a.parts.items[7]
	a.beam(world.at(p,a.altitude+1.2),world.at(q,2.2),Props.MINT)
	if target<0:
		if id!=9 or fposmod(clock,3.8)<1: return
		for j in mini(total-count,power): _advance(a,-1)
		if count>=9 and wave==1:
			ripple.hide()
			_spawn_wave(world)
	else:
		var e: Dictionary = enemies[target]
		e.hp -= power
		if e.hp>0: return
		Planet.retire(e.body)
		enemies.remove_at(target)
		_advance(a,-1)
		if enemies.is_empty() and id==7 and wave<3: _spawn_wave(world)

func status() -> String:
	match id:
		1:
			if locked: return Story.t("CALF LOST / GO BACK","BORJÚ ELVESZETT / FORDULJ VISSZA")
		2: return Story.t("LISTEN","FIGYELJ") if waiting>0 else Story.t("PLAY","LEJÁTSZÁS")
		3: return "%.1f S"%timer
		5: return Story.t("HEAT ","HŐ ")+str(ceili(heat))+"%"
		7: return Story.t("KILN ","KEMENCE ")+str(ceili(integrity))+"%"
		8: return Story.t("PING","JEL")
		9:
			if enemies.is_empty(): return Story.t("OPEN","NYITVA") if fposmod(clock,3.8)>1 else Story.t("SHIELD","PAJZS")
	return "%02d / %02d"%[count,total]
