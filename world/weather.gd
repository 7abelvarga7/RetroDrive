extends RefCounted
var mode := 0
var rain := 0.0
var wind := Vector2.ZERO
var flash := 0.0
var beacon := OmniLight3D.new()
var search := SpotLight3D.new()
var spray := 0.0
var cones: Array[MeshInstance3D] = []

var leds := MultiMesh.new()
var used := 0

func setup(game: Node) -> void:
	var markers := MultiMeshInstance3D.new()
	var lens := StandardMaterial3D.new()
	lens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens.vertex_color_use_as_albedo = true
	lens.metallic_specular = 0
	lens.roughness = 1
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = lens
	leds.transform_format = MultiMesh.TRANSFORM_3D
	leds.use_colors = true
	leds.mesh = box
	leds.instance_count = 192
	leds.visible_instance_count = 0
	markers.multimesh = leds
	markers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.scene.add_child(markers)
	game.scene.add_child(beacon)
	beacon.omni_range = 10
	game.scene.add_child(search)
	search.spot_range = 33
	search.spot_angle = 17
	search.light_energy = 6
	search.visible = false
	var shape := CylinderMesh.new()
	shape.top_radius = 0.095
	shape.bottom_radius = 1.0
	shape.height = 1.0
	shape.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1,0.83,0.54,0.17)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# The ink screen copy runs at 100. Draw this depth-tested mist after it.
	mat.render_priority = 101
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var wash := GradientTexture2D.new()
	wash.width = 8
	wash.height = 32
	wash.gradient = gradient
	wash.fill_to = Vector2.DOWN
	mat.albedo_texture = wash
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shape.material = mat
	for lamp: SpotLight3D in game.daylight.headlights:
		var beam := MeshInstance3D.new()
		beam.mesh = shape
		beam.position.z = -0.5
		beam.rotation.x = PI/2
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(beam)
		cones.append(beam)

func marker(car: Node3D,offset: Vector3,size: Vector3,tint: Color) -> void:
	if used>=leds.instance_count: return
	leds.set_instance_transform(used,car.transform*Transform3D(Basis.from_scale(size),offset))
	leds.set_instance_color(used,tint)
	used += 1

func lamps(game: Node,t: float) -> void:
	used = 0
	beacon.visible = false
	var nearest := 625.0
	for car: Node in game.cars:
		var d: float = car.pos.distance_squared_to(game.pos)
		if d>1764 or car.wreck or car.flying: continue
		var spec: Dictionary = game.fleet.registry[car.kind]
		var urgent: bool = car.kind in ["cruiser","swat"] or spec.get("beacon",false)
		var top: float = spec["size"][2]
		if urgent:
			var pulse := sin(t*10.5+car.tint)
			for side: float in [-1,1]:
				var color := Color("ff2649") if side<0 else Color("329bff")
				marker(car,Vector3(side*0.34,top-0.025,0),Vector3(0.59,0.15,0.26),color if pulse*side>0 else color.darkened(0.63))
			if d<nearest:
				nearest = d
				beacon.visible = true
				beacon.position = car.position+Vector3.UP*(top+0.36)
				beacon.light_energy = 3.4
				beacon.light_color = Color("ff1646").lerp(Color("416fff"),smoothstep(-0.65,0.65,pulse))
		if car.pilot=="" or car.category=="boat": continue
		if car.kind=="metro" and car.door_open:
			for z in [3.49,-0.47]:
				marker(car,Vector3(-1.33,1.44,z),Vector3(0.068,1.93,0.69),Color("ffa850"))
				marker(car,Vector3(-1.37,0.42,z),Vector3(0.28,0.12,0.86),Color("ffe5b6"))
		if game.daylight.night>0.08:
			var lens := preload("res://art/fleet.gd").lens(car.kind)
			for sign_x in ([0] if car.category=="bike" else [-1,1]):
				marker(car,Vector3(sign_x*lens.x,lens.y,lens.z),Vector3(minf(0.31,0.16+car.radius*0.11),0.123,0.071),Color("fff2c9"))
		var reverse: bool = car.velocity.dot(car.forward())< -0.5
		if not reverse and not car.brakes and game.daylight.night<0.24: continue
		if car.category=="bike":
			marker(car,Vector3(0,0.67,-0.43*spec["size"][1]),Vector3(0.19,0.106,0.078),Color("ff342a"))
			continue
		var tail: float = -car.half_axis-car.radius-0.019
		for side: float in [-1,1]:
			var height := minf(0.84,top*0.48)
			marker(car,Vector3(side*car.radius*0.67,height,tail),Vector3(0.29*car.radius,0.13,0.105),Color("ff342a") if car.brakes else Color("ad2039"))
			if reverse:
				marker(car,Vector3(side*car.radius*0.42,height,tail),Vector3(0.13,0.11,0.09),Color("fffad7"))
	leds.visible_instance_count = used

func update(game: Node,dt: float) -> void:
	var t: float = game.clock
	var storm := mode == 2 or (mode == 0 and fmod(t,240)>172)
	rain = move_toward(rain,1.0 if storm else 0.0,dt*0.52)
	wind = Vector2(sin(t*1.6),cos(t*1.1))*rain
	flash = maxf(0,flash-dt*2)
	if rain>0.65 and fmod(t,9.7)<dt: flash = 1
	var mat: ShaderMaterial = game.street_material
	mat.set_shader_parameter("storm",rain)
	mat.set_shader_parameter("sunset",game.daylight.sunset)
	mat.set_shader_parameter("clock",t)
	game.daylight.water.set_shader_parameter("storm",rain)
	game.daylight.water.set_shader_parameter("time_of_day",game.daylight.seconds+t*0.2)
	for quad: QuadMesh in game.island.vegetation.meshes.values():
		quad.material.set_shader_parameter("wind",wind.x)
	var car: Node = game.riding
	spray -= dt
	if car == null: return
	if car.altitude > 1.5:
		car.velocity += wind*dt*5
	elif rain > 0.4 and car.velocity.length()>12:
		car.velocity += car.forward().orthogonal()*sin(t*3)*dt*rain*4.0
	if spray>0 or car.velocity.length()<4 or car.altitude>0.45: return
	spray = 0.07
	var tail: Vector3 = car.position-car.transform.basis.z*car.half_axis
	if rain>0.19 and car.category!="boat" and car.velocity.length_squared()>42:
		for s in [-1,1]:
			var tread: Vector3 = tail+car.transform.basis.x*(s*car.radius*0.78)
			game.effects.particle(game.effects.cube(Color("89b0c8")),tread+Vector3.UP*0.12,-car.velocity.length()*car.transform.basis.z*0.17+Vector3.UP*1.63,0.28,false,Vector3(0.13,0.12,0.28)*rain)
	if not game.Island.land(car.pos):
		game.effects.puff(tail,Color("aeffff"),0.57)
	elif game.regions.district(car.pos)==2:
		game.effects.puff(tail,Color("8f6545"),0.42)
	elif game.braking() or absf(car.velocity.cross(car.forward()))>3.4:
		for side in [-1,1]:
			var mark: Node3D = game.effects.particle(game.effects.cube(Color("393042")),tail+car.transform.basis.x*side*0.73,Vector3.ZERO,2.3,false,Vector3(0.22,0.01,1.8))
			mark.position.y = game.ground(car.pos).y+0.14
			mark.rotation.y = car.heading

func draw(hud: Control,time: float) -> void:
	if rain < 0.05: return
	for i in int(116*rain):
		var start := Vector2(fposmod(i*197-time*95,640),fposmod(i*53+time*(175+i%5*35),360)).floor()
		hud.draw_line(start,start+Vector2(-2,5),Color(0.7,0.82,1,0.48))
	if flash>0: hud.draw_rect(Rect2(0,0,640,360),Color(0.95,0.96,1,flash*0.44))
