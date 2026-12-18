extends RefCounted
# North-up survey. Keep the terrain and road in one cached texture, separate
# from the draggable handles. The inverse start-grid transform puts the
# baked grade, tunnels and launch stations back in editor coordinates.
const Route := preload("res://racing/courses.gd")
const Land := preload("res://racing/landscape.gd")
const PAD := Rect2(14,48,396,244)
const ORIGIN := Vector2(17,17)
const STEP := 19.0
const EDGE := Color("242034")
const GOLD := Color("ffce66")
const PAPER := Color("fff5d5")
const PINK := Color("fc5488")
const SKY := Color("78dfef")
const PALETTES := [["638f62","a2b774","eee4bd"],["986746","cc9461","f0cc97"],["355d56","648855","b4b489"],
	["638693","b8d5d5","f9f8ec"],["373750","525b76","89829e"],["627654","94a66c","cdcaa6"],
	["496348","7e915a","bfa379"],["608867","a2ba77","e6d798"]]
var image: ImageTexture
var road: Route
var frame: Transform2D
var zoom := 1.0
var offset := Vector2.ZERO
var trail := PackedVector2Array()
var profile := PackedVector2Array()
var cache := PackedInt32Array()
var nearest := 0

func cell(p: Vector2) -> Vector2:
	return ((offset+(p-PAD.position)/zoom-ORIGIN)/STEP).clamp(Vector2.ZERO,Vector2(19,11))

func at(p: Vector2) -> Vector2:
	return PAD.position+(p-offset)*zoom

func pin(id: int) -> Vector2:
	return at(ORIGIN+Route.Design.cell(id)*STEP)

func change_zoom(p: Vector2,factor: float) -> void:
	var local := (p-PAD.position).clamp(Vector2.ZERO,PAD.size)
	var focus := offset+local/zoom
	zoom = clampf(zoom*factor,1.0,3.0)
	offset = focus-local/zoom
	pan(Vector2.ZERO)

func pan(d: Vector2) -> void:
	offset = (offset-d/zoom).clamp(Vector2.ZERO,PAD.size-PAD.size/zoom)

func follow(id: int) -> void:
	var p := pin(id)
	pan(p-p.clamp(PAD.position+Vector2.ONE*15,PAD.end-Vector2.ONE*15))

func station(target: Vector2) -> int:
	if not road or trail.is_empty(): return 0
	var best := INF
	var index := 0
	for i in trail.size():
		var length := at(trail[i]).distance_squared_to(target)
		if length<best:
			index = i
			best = length
	nearest = mini(index*5,road.points.size()-1)
	return nearest

func bake(plan: Route.Design,layout: Route) -> void:
	var key := plan.pack() if layout else plan.pack().slice(0,4)
	if cache==key: return
	cache = key
	road = layout
	trail.clear()
	profile.clear()
	nearest = 0
	var surface := Image.create(int(PAD.size.x),int(PAD.size.y),false,Image.FORMAT_RGBA8)
	var id: int = Route.Design.THEMES[plan.theme]
	var field := Land.new()
	var inverse := Transform2D.IDENTITY
	if layout:
		field.course = layout
		field.heightfield()
		frame = plan.grid_frame()
		inverse = frame.affine_inverse()
		for i in range(0,layout.points.size(),5):
			trail.append(ORIGIN+(frame*layout.points[i])*STEP)
		for x in 225:
			var i := x*(layout.levels.size()-1)/224
			profile.append(Vector2(351+x,37-22*(layout.levels[i]-layout.low)/maxf(1,layout.high-layout.low)))
	var palette: Array = PALETTES[plan.theme]
	var low := Color(palette[0])
	var mid := Color(palette[1])
	var high := Color(palette[2])
	var noise := FastNoiseLite.new()
	noise.seed = 503+id+37*(1+plan.seed_id)
	noise.frequency = 0.0075
	noise.fractal_octaves = 3
	var above := PackedFloat32Array()
	above.resize(surface.get_width())
	var range_y := maxf(32,layout.high-layout.low) if layout else 96.0
	var base_y := (layout.low+layout.high)*0.5 if layout else 0.0
	var lattice := field.terrain
	for y in surface.get_height():
		var left := 0.0
		var point := inverse*(Vector2(-ORIGIN.x,y-ORIGIN.y)/STEP)
		for x in surface.get_width():
			var p := point if layout else Vector2(x,y)*9.4
			var grid := ((p-field.origin)/Land.CELL).round()
			var peak := noise.get_noise_2dv(p)
			var height := base_y+peak*range_y*0.45
			if layout and grid.x>=0 and grid.y>=0 and grid.x<field.size.x and grid.y<field.size.y:
				height = lattice[int(grid.x+grid.y*field.size.x)].y
			var value := clampf(0.45+0.65*(height-base_y)/range_y+peak*0.27,0.0,1.0)
			var c := low.lerp(mid,2*value) if value<=0.5 else mid.lerp(high,2*value-1)
			var side := (height-left if x else 0.0)
			var up := (height-above[x] if y else 0.0)
			var light := clampf((side+up)*0.012,-0.17,0.13)
			if plan.relief>0 and x and floori(left/24)!=floori(height/24): light -= 0.075
			c = c.lightened(light) if light>0 else c.darkened(-light)
			surface.set_pixel(x,y,c)
			above[x] = height
			left = height
			point += inverse.x/STEP
	if layout: _cartography(surface,plan)
	image = ImageTexture.create_from_image(surface)

func _cartography(surface: Image,plan: Route.Design) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 81+plan.theme*31+plan.seed_id*67
	var forest := Color("2c6149")
	if plan.theme==1: forest = Color("916340")
	if plan.theme==3: forest = Color("477578")
	if plan.theme==4: forest = Color("34314b")
	# Building and woodland symbols indicate land use, not collision footprints.
	for i in range(0,trail.size(),4):
		var s := road.step*i*5
		var side := (frame.basis_xform(road.side(s))).normalized()
		for sign_id: int in [-1,1]:
			var zone := road.districts.at(fposmod(s+sign_id*87,road.total))
			var urban := zone in Land.Regions.TOWN or zone in Land.Regions.INDUSTRY or zone in [10,19]
			var p := Vector2i((trail[i]+side*sign_id*rnd.randf_range(6,11)).round())
			if urban:
				var house := Rect2i(p,Vector2i(rnd.randi_range(2,5),rnd.randi_range(2,4)))
				surface.fill_rect(house.grow(1),Color("555361"))
				surface.fill_rect(house,Color("d4cbb2") if rnd.randf()>0.33 else Color("b88167"))
				if plan.theme==4: surface.fill_rect(Rect2i(p,Vector2i(1,1)),GOLD)
			else:
				for j in (6 if zone in Land.Regions.WOOD else 2):
					var q := p+Vector2i(rnd.randi_range(-5,5),rnd.randi_range(-5,5))
					if q.x<1 or q.y<1 or q.x>=395 or q.y>=243: continue
					surface.fill_rect(Rect2i(q,Vector2i(2,2)),forest)
					surface.set_pixelv(q,forest.lightened(rnd.randf_range(0.12,0.32)))
	var colors := [Color("dad9c8"),Color("e1b580"),Color("ffe994"),SKY,Color.WHITE,Color("e68f6b"),Color("b88976"),Color("cdb7b7")]
	for width: int in [7,5,3]:
		for i in trail.size():
			var k := i*5
			var col: Color = EDGE if width==7 else (Color("666069") if width==5 else colors[road.surfaces[k]])
			if road.tunnels[k] and width==3: col = GOLD if (i/3)%2 else EDGE
			var p := Vector2i(trail[i].round())
			surface.fill_rect(Rect2i(p-Vector2i.ONE*(width/2),Vector2i.ONE*width),col)
	for i: int in road.conditions.ramps:
		var p := Vector2i((ORIGIN+(frame*road.points[i])*STEP).round())
		surface.fill_rect(Rect2i(p-Vector2i(2,2),Vector2i(5,5)),EDGE)
		surface.fill_rect(Rect2i(p-Vector2i.ONE,Vector2i(3,3)),PINK)

func draw(h: Control) -> void:
	if not image: return
	h.draw_texture_rect_region(image,PAD,Rect2(offset,PAD.size/zoom))
	if not road: return
	for i in range(23,trail.size()-8,56):
		var m := at(trail[i])
		if not PAD.grow(-6).has_point(m): continue
		var dir := trail[i-4].direction_to(trail[i+4])
		for side: int in [-1,1]:
			h.draw_line(m+dir*3,m-dir*2+dir.orthogonal()*side*3,EDGE,1.5)
	var start := at(trail[0]).round()
	if PAD.grow(-7).has_point(start):
		h.draw_rect(Rect2(start-Vector2(6,5),Vector2(12,10)),EDGE)
		for i in 6:
			h.draw_rect(Rect2(start+Vector2(i%3*3-5,i/3*3-3),Vector2.ONE*3),PAPER if i%2==0 else GOLD)
	h.draw_polyline(profile,SKY,1.6)
	var idx := mini(224,roundi(nearest*225.0/road.points.size()))
	h.draw_circle(profile[idx],3,PINK)
