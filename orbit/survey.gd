extends RefCounted
# Optional untimed field trips. Flight has free yaw, lift and momentum, and
# remote pickup keeps a pilot who explored on foot from getting stranded.
const Planet := preload("res://orbit/planet.gd")
const Story := preload("res://orbit/serial.gd")
const Props := preload("res://orbit/props.gd")
const NOTES := [
	["A stamp licked back.","Visszanyalt egy bélyeg."],
	["These flowers hum when they miss the bus.","A virágok dúdolnak, ha lekésik a buszt."],
	["Every echo has its own lawyer.","Minden visszhangnak saját ügyvédje van."],
	["Monday lasts eleven years here.","Itt tizenegy évig tart a hétfő."],
	["Local gravity is sold by the spoonful.","Kanállal mérik a gravitációt."],
	["We found a snowman dreaming of soup.","Találtunk egy levesről álmodó hóembert."],
	["The finish line is an omelette.","A célvonal egy rántotta."],
	["Their national anthem is a busy signal.","A himnuszuk a foglalt jelzés."],
	["The fish are broadcasting the weather.","A halak mondják az időjárást."],
	["We need a permit to finish this sentence.","A mondat végéhez engedély kell."]]
var flying := true
var beacons: Array[Node3D] = []
var current := 0
var nearest := 0.0
var sight := Vector2.ZERO
var message := ""
var left := 0.0
var height := 35.0
var found := 0
var swivel := Vector2.ZERO

func setup(a: RefCounted) -> void:
	var w: Planet = a.world
	var model := Props.make(10)
	var relic := Props.make(w.index)
	for i in 3:
		var q := Vector2.from_angle(-PI/2+i*2.39+w.index*0.42)*(131+i*197)
		w.keep_clear.append(q)
		var post := Props.node(w,model,w.at(q,4.2))
		var geo := Props.Art.new()
		geo.tube(Vector3.DOWN*7,Vector3.DOWN*2,2.4,w.stem,0.65,7)
		geo.tube(Vector3.UP*2,Vector3.UP*26,0.097,w.neon,0.033,5)
		geo.ball(Vector3.UP*26,Vector3.ONE,w.neon)
		geo.make(post)
		Props.node(post,relic,Vector3.ZERO).scale *= 0.36
		beacons.append(post)
		post.visible = (a.stamps&(1<<(w.index*3+i)))==0
		if not post.visible: found += 1
	a.ship.position = w.at(a.p,height)
	_track(a)

func _track(a: RefCounted) -> void:
	nearest = INF
	current = -1
	for i in beacons.size():
		var b := beacons[i]
		if not b.visible: continue
		var v: Vector2 = Vector2(b.position.x,b.position.z)-a.p
		if v.length()<nearest:
			nearest = v.length()
			current = i
			sight = v

func scan(a: RefCounted) -> void:
	left = 3.4
	if current<0:
		message = Story.t("COLLECTION COMPLETE","TELJES GYŰJTEMÉNY")
		return
	if nearest>25 or (flying and height>20):
		message = Story.t("SCAN WITHIN 25 M AND BELOW 20 M","MENJ 25 MÉTEREN BELÜL ÉS 20 MÉTER ALÁ")
		a.audio.play("ring",-20,0.67)
		return
	var index: int = a.episode
	a.stamps |= 1<<(index*3+current)
	beacons[current].hide()
	a.pop(beacons[current].position,Props.MINT)
	a.audio.play("jingle",-14,1.3)
	found += 1
	message = NOTES[index][Story.Lang.selected] if found==3 else Story.t("SPECIMEN LOGGED","MINTA RÖGZÍTVE")
	a.save()
	_track(a)

func toggle(a: RefCounted) -> void:
	var w: Planet = a.world
	var pos: Vector2 = a.p
	if flying:
		var clear := w.resolve(pos,4.75)
		if clear.distance_to(pos)>0.25 or height>10:
			message = Story.t("LAND BELOW 10 M IN OPEN GROUND","SZÁLLJ LE NYÍLT TEREPEN 10 MÉTER ALATT")
			left = 3
			return
		a.ship.position = w.at(pos,1.72)
		a.ship.rotation = Vector3(0,a.ship.heading,0)
		a.p = w.resolve(pos+Vector2.UP.rotated(-a.ship.heading)*4.6,0.5)
		a.yaw = -a.ship.heading+0.78
		a.pitch = 0.25
		a.face = Vector2.UP.rotated(a.yaw)
		a.speed = Vector2.ZERO
		a.pilot.position = w.at(a.p)
		a.pilot.show()
		a.halo.show()
		for actor in a.cast: actor.hide()
	else:
		a._ride(-1)
		a.pilot.hide()
		a.halo.hide()
		for actor in a.cast: actor.show()
		a.ship.heading = -a.yaw
		a.ship.speed = 0
		height = 27.0
		a.ship.position = w.at(a.p,height)
	a.audio.play("hydraulic",-14)
	flying = not flying
	left = 0

func tick(a: RefCounted,dt: float,move: Vector2,vertical: float,fast: bool,pan: Vector2) -> void:
	left = maxf(0,left-dt)
	for b in beacons: b.rotation.y += dt
	_track(a)
	if not flying: return
	var w: Planet = a.world
	var craft: Node3D = a.ship
	var v: Vector3 = craft.step(dt,-move.y,move.x,vertical,fast,false)
	a.p = (a.p+Vector2(v.x,v.z)*dt).clamp(Vector2.ONE*-Planet.LIMIT,Vector2.ONE*Planet.LIMIT)
	w.update(a.p,a.time)
	height = clampf(height+v.y*dt,3.8,94)
	var clear := w.resolve(a.p,4)
	if height<33 and clear.distance_to(a.p)>0.12:
		if vertical<0: height = maxf(height,33)
		else: a.p = clear
	var target := w.at(a.p,height)
	target.y = maxf(target.y-height+3.4,lerpf(craft.position.y,target.y,1-exp(-dt*5.2)))
	craft.position = target
	swivel = (swivel+pan*dt*1.72).clamp(Vector2(-PI,-0.66),Vector2(PI,0.81))
	if pan.length()<0.05: swivel = swivel.lerp(Vector2.ZERO,1-exp(-dt*3))
	var back := Vector3(0,7.8+swivel.y*9.5,14).rotated(Vector3.UP,craft.heading-swivel.x)
	a.cam.position = target+back
	a.cam.look_at(target+Vector3.UP*0.6)
	a.yaw = -craft.heading+swivel.x
	a.cam.fov = lerpf(a.cam.fov,66+absf(craft.speed)*0.17,1-exp(-dt*4))
