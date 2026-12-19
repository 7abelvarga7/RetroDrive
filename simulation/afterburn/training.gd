extends RefCounted
# Compact local input and telemetry tape. Never deserialize engine objects.
const Profile := preload("res://simulation/afterburn/profile.gd")
var path := "user://afterburn-replay-v4.dat"
const SOLVER := 4
const LIMIT := 3600
var recording := false
var playing := false
var samples: Array = []
var cursor := 0
var header := {}
var error := 0.0
var angle_error := 0.0
var mismatch := 0
var status := ""
var solver_us := 0
var render_us := 0
var dropped := 0
var frames := PackedFloat32Array()

func begin(r: RefCounted,options: Dictionary) -> void:
	samples.clear()
	header = {"solver":SOLVER,"revision":Profile.REV,"step":Profile.STEP,"scale":Profile.S,"seed":88421+r.mode,
		"body":r.player.body,"ball":r.ball().kind,"options":options.duplicate(),
		"start":Transform3D(r.player.frame,r.player.p),"serve":r.ball().p}
	if r.player.setup: header.shore = r.player.setup.values.duplicate()
	recording = true
	playing = false
	status = "REC"

func save(testing: bool) -> void:
	recording = false
	status = "READY"
	if testing: return
	var f := FileAccess.open(path,FileAccess.WRITE)
	if not f:
		status = "ERR"
		return
	f.store_var(header)
	f.store_var(samples)
	if f.get_error()!=OK: status = "ERR"
	f.close()

func load_tape(testing: bool) -> bool:
	status = "ERR"
	if not testing:
		var f := FileAccess.open(path,FileAccess.READ)
		if not f or f.get_length()>16000000: return false
		var h: Variant = f.get_var(false)
		var frames_in: Variant = f.get_var(false)
		if not h is Dictionary or not frames_in is Array: return false
		header = h
		samples = frames_in
	if samples.is_empty() or samples.size()>LIMIT or header.get("revision")!=Profile.REV: return false
	if header.get("solver")!=SOLVER: return false
	if header.get("step")!=Profile.STEP or header.get("scale")!=Profile.S: return false
	if not header.get("start") is Transform3D or not header.get("serve") is Vector3: return false
	if header.get("body") not in [0,1,2] or header.get("ball") not in [0,1,2,3,4]: return false
	if not header.start.is_finite() or not header.serve.is_finite() or not header.start.basis.is_equal_approx(Basis.IDENTITY): return false
	if header.has("shore"):
		const Shore := preload("res://simulation/afterburn/shore.gd")
		if not Shore.valid(header.shore) or Shore.Catalog.hull(header.shore[0])!=header.body: return false
	if not header.get("options") is Dictionary: return false
	for key in header.options:
		if not key is String: return false
	for item in samples:
		if not item is Dictionary or not item.get("input") is Dictionary: return false
		if not item.input.has_all(["raw","gas","held","pressed","jump","look"]): return false
		if not item.input.raw is Vector2 or not item.input.jump is Vector2 or not item.input.look is Vector2: return false
		if not item.input.held is int or not item.input.pressed is int or not (item.input.gas is float or item.input.gas is int): return false
		if not item.input.raw.is_finite() or not item.input.look.is_finite() or not is_finite(item.input.gas): return false
		if item.input.jump!=Vector2.INF and not item.input.jump.is_finite(): return false
		if not item.get("car") is Transform3D or not item.get("orb") is Transform3D: return false
		if not item.has_all(["mask","charge","velocity","spin","ball_v","ball_spin","fuel","flip"]): return false
	cursor = 0
	error = 0
	angle_error = 0
	mismatch = 0
	return true

func sample(r: RefCounted,data: Dictionary,cam: Camera3D,testing: bool) -> void:
	var c = r.player
	var b = r.ball()
	var car := Transform3D(c.frame,c.p)
	var orb := Transform3D(b.frame,b.p)
	var charge := Vector3(c.hold_ticks,c.dodge,int(c.release_charge))
	if recording:
		samples.append({"input":data,"car":car,"velocity":c.v,"spin":c.spin,"fuel":c.fuel,"mask":c.wheels.mask,
			"charge":charge,"flip":c.flip,"orb":orb,"impulse":b.base_impulse,"extra":b.correction,"ball_v":b.v,"ball_spin":b.spin,"camera":cam.transform})
		if samples.size()>=LIMIT: save(testing)
	elif playing:
		var expected: Dictionary = samples[cursor]
		error = maxf(error,maxf(car.origin.distance_to(expected.car.origin),orb.origin.distance_to(expected.orb.origin)))
		angle_error = maxf(angle_error,car.basis.get_rotation_quaternion().angle_to(expected.car.basis.get_rotation_quaternion()))
		if c.flip!=expected.flip or b.spin!=expected.ball_spin or c.wheels.mask!=expected.mask or charge!=expected.charge or c.v!=expected.velocity or c.spin!=expected.spin or b.v!=expected.ball_v or c.fuel!=expected.fuel: mismatch += 1
		cursor += 1
		if cursor==samples.size():
			playing = false
			status = "END"

func stats(dt: float) -> void:
	frames.append(dt*1000)
	if frames.size()>600: frames.remove_at(0)

func report() -> String:
	if frames.is_empty(): return ""
	var copy := frames.duplicate()
	copy.sort()
	return "%.1f / %.1f / %.1f MS"%[copy[copy.size()/2],copy[int(copy.size()*0.95)],copy[int(copy.size()*0.99)]]
