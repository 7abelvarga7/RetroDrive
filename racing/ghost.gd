extends RefCounted
# Only a mesh replays the solo lap. No collision, AI, lights or fleet entry.
const Car := preload("res://simulation/car.gd")
const INTERVAL := 1.0/15
const MAX_SAMPLES := 108001 # Two hours at 15 Hz for multi-lap endurance races.
const STRIDE := 7 # time, distance, X, Z, heading, wheel travel, rack
const FORMAT := 1
var enabled := true
var reference := PackedFloat32Array()
var attempt := PackedFloat32Array()
var split_times := PackedFloat32Array()
var split_distances := PackedFloat32Array()
var key := ""
var shadow: MeshInstance3D
var paint: ShaderMaterial
var cursor := 0
var valid := false
var visible := false
var delta := INF
var best := 0.0
var fresh := false
var fault := false
var pin := Vector2.ZERO
var sector := 0
var split := 0.0
var sectors := PackedFloat32Array()
var comparison := PackedFloat32Array()
var split_at := -5.0
var last_stamp := 0.0

func _path() -> String:
	return "user://gp-"+key.sha256_text()+".dat"

func _index() -> void:
	split_distances.clear()
	split_times.clear()
	var high := -INF
	for i in range(0,reference.size(),STRIDE):
		if reference[i+1]<=high: continue
		high = reference[i+1]
		split_distances.append(high)
		split_times.append(reference[i])
	best = reference[reference.size()-STRIDE] if not reference.is_empty() else 0.0

func load_run(path: String,finish: float) -> bool:
	if not FileAccess.file_exists(path): return false
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<16 or f.get_length()>MAX_SAMPLES*STRIDE*4+1024: return false
	if f.get_32()!=FORMAT: return false
	var size := f.get_32()
	if size!=key.to_utf8_buffer().size() or f.get_buffer(size).get_string_from_utf8()!=key: return false
	var count := f.get_32()
	if count<STRIDE*2 or count%STRIDE or count>MAX_SAMPLES*STRIDE: return false
	if f.get_length()-f.get_position()!=count*4: return false
	var trace := f.get_buffer(count*4).to_float32_array()
	if trace[0]!=0 or absf(trace[1]+4)>0.05 or absf(trace[trace.size()-STRIDE+1]-finish)>0.05: return false
	for i in trace.size():
		if not is_finite(trace[i]) or absf(trace[i])>1000000: return false
		if i%STRIDE==0 and i>0 and (trace[i]<=trace[i-STRIDE] or trace[i]-trace[i-STRIDE]>0.25): return false
	reference = trace
	_index()
	return true

func save_run(path: String) -> bool:
	var tmp := path+".new"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if not f: return false
	f.store_32(FORMAT)
	f.store_pascal_string(key)
	f.store_32(reference.size())
	f.store_buffer(reference.to_byte_array())
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path))==OK

func prepare(r: RefCounted,testing: bool) -> void:
	if r.amount!=0: return
	var tag: String = r._record_key()
	if tag!=key:
		key = tag
		reference = PackedFloat32Array()
		_index()
		if not testing: load_run(_path(),r.laps*r.route.total)
	shadow = MeshInstance3D.new()
	shadow.name = "PersonalBest"
	shadow.mesh = r.racers[0].car.mesh
	paint = ShaderMaterial.new()
	paint.shader = preload("res://art/ghost.gdshader")
	shadow.material_override = paint
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.hide()
	r.site.add_child(shadow)

func reset(r: RefCounted) -> void:
	valid = r.amount==0
	visible = false
	delta = INF
	fresh = false
	fault = false
	sector = 0
	sectors.clear()
	comparison.clear()
	last_stamp = 0
	split_at = -5
	cursor = 0
	attempt = PackedFloat32Array()
	if is_instance_valid(shadow): shadow.hide()
	if valid: _sample(0,r.racers[0].s,r.racers[0].car)

func _sample(t: float,s: float,c: Car) -> void:
	if attempt.size()>=STRIDE*MAX_SAMPLES:
		valid = false
		return
	attempt.append_array(PackedFloat32Array([t,s,c.pos.x,c.pos.y,c.heading,c.travel,c.lock_angle]))

func time_at(s: float) -> float:
	if split_distances.size()<2: return INF
	var i := clampi(split_distances.bsearch(s),1,split_distances.size()-1)
	var blend := clampf(inverse_lerp(split_distances[i-1],split_distances[i],s),0,1)
	return lerpf(split_times[i-1],split_times[i],blend)

func _play(t: float,s: float,c: Car) -> void:
	delta = t-time_at(s) if enabled and best>0 else INF
	visible = enabled and best>0 and t<best
	if not visible:
		if is_instance_valid(shadow): shadow.hide()
		return
	while cursor+2*STRIDE<reference.size() and reference[cursor+STRIDE]<=t: cursor += STRIDE
	var j := cursor+STRIDE
	var w := inverse_lerp(reference[cursor],reference[j],t)
	pin = Vector2(lerpf(reference[cursor+2],reference[j+2],w),lerpf(reference[cursor+3],reference[j+3],w))
	var alpha := smoothstep(1.4,4.7,c.pos.distance_to(pin))
	shadow.visible = alpha>0.01
	if not shadow.visible: return
	shadow.position = Vector3(pin.x,0.095+c.spring,pin.y)
	shadow.rotation.y = lerp_angle(reference[cursor+4],reference[j+4],w)
	if c.dynamics:
		var road := c.dynamics.road
		var at := lerpf(reference[cursor+1],reference[j+1],w)
		var lane := road.side(at).dot(pin-road.at(at))
		var slope := Vector2(road.grade(at),road.banks[road.station(at)])
		var relative := road.dir(at).angle_to(Vector2(sin(shadow.rotation.y),cos(shadow.rotation.y)))
		slope = slope.rotated(-relative)
		shadow.position.y = road.road(at,lane)+0.01
		shadow.rotation.x = -atan(slope.x)
		shadow.rotation.z = -atan(slope.y)
	paint.set_shader_parameter("opacity",alpha*0.64)
	paint.set_shader_parameter("wheel_state",Vector2(lerpf(reference[cursor+5],reference[j+5],w),lerpf(reference[cursor+6],reference[j+6],w)))

func tick(r: RefCounted,before: float,dt: float) -> void:
	if r.amount!=0: return
	var row: Dictionary = r.racers[0]
	var t: float = r.timer
	var line: float = (sector+1)*r.route.total/3.0
	if before<line and row.s>=line:
		var crossing := t-dt*(1.0-inverse_lerp(before,row.s,line))
		sector += 1
		split = crossing-last_stamp
		sectors.append(split)
		var prev := time_at(line-r.route.total/3.0) if sector>1 else 0.0
		comparison.append(split-(time_at(line)-prev) if best>0 and enabled else INF)
		last_stamp = crossing
		split_at = crossing
	if valid and row.finish<=0 and t-attempt[attempt.size()-STRIDE]>=INTERVAL-0.00001:
		_sample(t,row.s,row.car)
	_play(t,row.s,row.car)

func finish(r: RefCounted,testing: bool) -> void:
	if r.amount!=0: return
	shadow.hide()
	visible = false
	var t: float = r.timer
	if not valid or (best>0 and t>=best) or t<=0: return
	var total: float = r.route.total*r.laps
	if t-attempt[attempt.size()-STRIDE]<0.0005 and attempt.size()>STRIDE: attempt.resize(attempt.size()-STRIDE)
	_sample(t,total,r.racers[0].car)
	if not valid or attempt.size()<STRIDE*2: return
	fresh = true
	reference = attempt
	_index()
	if not testing: fault = not save_run(_path())
