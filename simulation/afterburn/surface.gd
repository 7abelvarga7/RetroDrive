extends RefCounted
# The two analytic quarter pipes are continuous, including across render seams.
# Flat solid fixtures are queried in the arena's own Godot physics space.
const R := 6.0
const BUMPER := 2.45
const SOLID := 1 << 10
const CAMERA := 1 << 11
var width := 0.0
var depth := 0.0
var roof := 0.0
var space: PhysicsDirectSpaceState3D
var lens := PhysicsRayQueryParameters3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var sphere := SphereShape3D.new()
var box := BoxShape3D.new()
var elapsed := 0
var count := 0
var fixtures: Array[Vector3] = []

static func sample(pos: Vector3,width: float,roof: float) -> Vector4:
	var top := pos.y>roof*0.5
	var y := roof-pos.y if top else pos.y
	var sign_y := -1.0 if top else 1.0
	var x := absf(pos.x)-width+R
	if x<=0: return Vector4(0,sign_y,0,y)
	if y>=R: return Vector4(-signf(pos.x),0,0,width-absf(pos.x))
	var d := Vector2(x,y-R)
	var n := -d.normalized()
	return Vector4(n.x*signf(pos.x),n.y*sign_y,0,R-d.length())

func _fixture(root: Node3D,at: Vector3,shape: Shape3D,mask: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = mask
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.position = at
	root.add_child(body)

func build(root: Node3D,run: RefCounted) -> void:
	width = run.width
	depth = run.depth
	roof = run.roof
	for p: Vector3 in run.bumpers:
		var cap := CapsuleShape3D.new()
		cap.radius = run.BUMPER
		cap.height = (run.BUMPER+1.8)*2
		_fixture(root,p,cap,SOLID|CAMERA)
		fixtures.append(p)
	for side in [-1,1]:
		var end := BoxShape3D.new()
		end.size = Vector3(run.width*2,run.roof,0.25)
		_fixture(root,Vector3(0,run.roof*0.5,run.depth*side),end,CAMERA)
		var wall := BoxShape3D.new()
		wall.size = Vector3(0.25,run.roof,run.depth*2)
		_fixture(root,Vector3(run.width*side,run.roof*0.5,0),wall,CAMERA)
	if run.mode==run.DUNK:
		var board := BoxShape3D.new()
		board.size = Vector3(20,10,0.42)
		_fixture(root,Vector3(0,10,-run.depth-0.2),board,CAMERA)

func near_fixture(pos: Vector3) -> bool:
	if not space or pos.y>8: return false
	for f in fixtures:
		if pos.distance_squared_to(f)<100: return true
	return false

# Reuse query objects for both the camera and the fixed-step simulation.
func sweep(p: Vector3,delta: Vector3,r: float,mask := SOLID,basis := Basis.IDENTITY,half := Vector3.ZERO) -> float:
	if not space or delta.is_zero_approx(): return 1
	var before := Time.get_ticks_usec()
	if half.is_zero_approx():
		sphere.radius = r
		query.shape = sphere
	else:
		box.size = half*2.0
		query.shape = box
	query.collision_mask = mask
	query.transform = Transform3D(basis,p)
	query.motion = delta
	var fractions := space.cast_motion(query)
	count += 1
	elapsed += Time.get_ticks_usec()-before
	return fractions[0] if not fractions.is_empty() else 1.0

# Five parallel probes, matching the WorldCraft chase camera. The arena's
# analytic bank and ceiling clamps still run even without a physics space.
func chase_clearance(pivot: Vector3,offset: Vector3,right: Vector3) -> float:
	var allowed := offset.length()
	if not space: return allowed
	var before := Time.get_ticks_usec()
	lens.collision_mask = CAMERA
	var side := right*0.22
	var up := Vector3.UP*0.22
	for probe: Vector3 in [Vector3.ZERO,side,-side,up,-up]:
		lens.from = pivot+probe
		lens.to = lens.from+offset
		var hit := space.intersect_ray(lens)
		if not hit.is_empty():
			allowed = minf(allowed,maxf(0.3,lens.from.distance_to(hit.position)-0.35))
	count += 5
	elapsed += Time.get_ticks_usec()-before
	return allowed
