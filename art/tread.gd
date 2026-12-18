extends MultiMeshInstance3D
# A pair of short ribbons follows the rear axle. One ring buffer per world
# bounds draw cost independently of session length or frame rate.
const Car := preload("res://simulation/car.gd")
const CAP := 320
var paint := ShaderMaterial.new()
var clock := 0.0
var last := -10.0
var vehicle := 0
var index := 0
var previous := [Vector3.ZERO,Vector3.ZERO]

func _init() -> void:
	paint.shader = preload("res://art/tread.gdshader")
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	strip.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = strip
	multimesh.instance_count = CAP
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clear()

func clear() -> void:
	clock = 0
	last = -10
	index = 0
	vehicle = 0
	multimesh.visible_instance_count = 0
	hide()

func track(car: Car,dt: float,brake: bool,wet := 0.0) -> void:
	clock += dt
	if visible:
		if clock-last>6: clear()
		else: paint.set_shader_parameter("clock",clock)
	if not car or car.flying or car.category=="boat" or car.altitude>0.15 or car.velocity.length_squared()<25:
		vehicle = 0
		return
	var slip := absf(car.velocity.cross(car.forward()))
	var soft: bool = car.dynamics and (car.dynamics.loose or car.dynamics.off_track>0.42)
	var print_track: bool = soft and (car.dynamics.surface in [car.dynamics.Book.MUD,car.dynamics.Book.SNOW,car.dynamics.Book.SAND] or car.dynamics.spin>0.8 or car.dynamics.off_track>0.42)
	if (car.dynamics and not car.dynamics.contact) or (not brake and slip<3.4 and not print_track):
		vehicle = 0
		return
	var strength := clampf((slip-2)/6,0.18,0.62)
	if brake: strength = maxf(strength,0.44)
	elif print_track: strength = maxf(strength,0.29)
	strength *= 1.0-wet*0.52
	var direction := car.forward()
	var axle := car.pos-direction*car.half_axis
	var bike := car.category=="bike"
	var span := 0.0 if bike else car.radius*0.78
	if car.dynamics:
		axle = car.pos-direction*car.dynamics.axle
		span = car.dynamics.half_track
	var id := car.get_instance_id()
	for i in (1 if bike else 2):
		var p := axle+direction.orthogonal()*(2*i-1)*span
		var height := 0.116 if car.circuit else car._surface(p)+0.031
		if car.dynamics: height = car.dynamics.heights[2+i]+0.017
		var tip := Vector3(p.x,height,p.y)
		var prev: Vector3 = previous[i]
		var step := tip-prev
		if car.dynamics and car.dynamics.support[2+i]<0.16:
			previous[i] = Vector3.INF
			continue
		if vehicle==id and step.length_squared()<0.075: continue
		previous[i] = tip
		if vehicle!=id or step.length_squared()>12 or absf(step.y)>0.5: continue
		var side := Vector3.UP.cross(step).normalized()
		var basis := Basis(side*clampf(car.radius*0.22,0.12,0.28),Vector3.UP,step*1.04)
		multimesh.set_instance_transform(index,Transform3D(basis,(tip+prev)*0.5))
		var palette := 0.0
		if soft: palette = 1.0 if car.dynamics.compound[2+i]==car.dynamics.Book.SNOW else 0.5
		multimesh.set_instance_custom_data(index,Color(clock,strength,palette))
		index = (index+1)%CAP
		multimesh.visible_instance_count = mini(CAP,multimesh.visible_instance_count+1)
		last = clock
		if not visible:
			paint.set_shader_parameter("clock",clock)
			show()
	vehicle = id
