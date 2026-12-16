extends RefCounted
const Car := preload("res://arcade/chassis.gd")
enum {PULSE,FOAM,CORE,COMET,ORBIT}
const NAMES := ["PULSE","FOAM","CORE","COMET","ORBIT"]
const TINT := [Color("ffba43"),Color("52eece"),Color("e081ff"),Color("ff644a"),Color("95ccff")]
const SIZE := [1.92,2.1,1.48,1.36,1.68]
const BOUNCE := [0.64,0.70,0.39,0.89,0.56]
const GRAVITY := [13.65,9.0,19.5,14.4,10.0]
const POWER := [1.0,1.10,0.76,1.17,0.96]
var kind: int
var radius: float
var p := Vector3.ZERO
var v := Vector3.ZERO
var spin := Vector3.ZERO
var frame := Basis.IDENTITY
var cooldown := Vector2.ZERO
var last := -1
var floor_hit := false
var bounce := 0.0
var live := true
var pad_lock := 0.0
var prev := Vector3.ZERO

func _init(type: int,at: Vector3) -> void:
	kind = type
	radius = SIZE[type]
	reset(at)

func reset(at: Vector3,velocity := Vector3.ZERO) -> void:
	p = at
	p.y = maxf(radius,p.y)
	prev = p
	v = velocity
	spin = Vector3.ZERO
	cooldown = Vector2.ZERO
	last = -1
	pad_lock = 0
	live = true

func reflect(n: Vector3,gap: float) -> void:
	if gap>=0: return
	p -= n*gap
	var approach := -v.dot(n)
	if approach<0: return
	var roll := n.cross(v)/radius
	var slow := approach<1.6
	v += n*approach*(1.0 if slow else 1.0+BOUNCE[kind])
	v += (spin.cross(n)*radius-v.slide(n))*(0.012 if slow else 0.095)
	spin = spin.lerp(roll,0.12 if slow else 0.45)
	bounce = maxf(bounce,approach)
	if n.y>0.85:
		floor_hit = true
		if slow: v *= 0.995 if kind==CORE else 0.9978

func step(dt: float,width: float,depth: float,ceiling: float) -> void:
	prev = p
	floor_hit = false
	bounce = 0
	cooldown = (cooldown-Vector2.ONE*dt).max(Vector2.ZERO)
	pad_lock = maxf(0,pad_lock-dt)
	v.y -= GRAVITY[kind]*dt
	v += spin.cross(v).limit_length(520)*0.004*dt
	v *= exp(-dt*0.045)
	v = v.limit_length(64.0)
	p += v*dt
	var s := Car.bank(p,width)
	reflect(Vector3(s.x,s.y,0),s.w-radius)
	reflect(Vector3.DOWN,ceiling-p.y-radius)
	reflect(Vector3.BACK,depth+p.z-radius)
	reflect(Vector3.FORWARD,depth-p.z-radius)
	spin *= exp(-0.3*dt)
	if spin.length_squared()>0.0001:
		frame = (Basis(spin.normalized(),spin.length()*dt)*frame).orthonormalized()

# Oriented closest-point contact keeps hood carries, side cuts, roof bounces
# and soft traps distinct. Tangential contact adds spin to later rebounds.
func touch(car: Car,id: int) -> float:
	var rel := p-car.p
	if rel.length_squared()>26: return 0
	var local := car.frame.transposed()*rel
	var nearest := local.clamp(-car.half,car.half)
	var from_body := car.frame*(local-nearest)
	var dist := from_body.length()
	if dist>=radius: return 0
	var n := from_body/dist if dist>0.0001 else Vector3.UP
	p += n*(radius-dist)
	var hit := car.v+(car.frame*car.spin).cross(car.frame*nearest)-v
	var closing := hit.dot(n)
	if closing<=0: return 0
	# A square four-wheel touch earns a new dodge, even after the first
	# flip window expired. A grazing bumper or side panel cannot grant it.
	if not car.grounded and car.air>0.14 and car.reset_lock<=0 and car.flip<=0 and p.y>radius+0.35:
		if local.y < -car.half.y and absf(local.x)<car.half.x*0.49 and absf(local.z)<car.half.z*0.53:
			car.dodge = 1.65
			car.reset_lock = 0.55
			car.reset_touch = true
	if cooldown[id]>0:
		v += n*closing
		return 0
	var strength: float = closing*(1.0+POWER[kind]*0.49)
	var aim := (n*0.78+rel.normalized()*0.22).normalized()
	if car.kick>0: strength += 7.8
	if car.boosting: strength += 1.5
	if car.body==2: strength *= 1.06
	var tangent := hit.slide(n)
	v += aim*strength + tangent*0.105
	spin = (spin*0.54 + tangent.cross(n)*0.52).limit_length(17)
	v = v.limit_length(64)
	car.v -= n*strength*(0.10 if kind==CORE else 0.052)
	cooldown[id] = 0.093
	last = id
	return strength

func bump(other: RefCounted) -> void:
	var delta: Vector3 = other.p-p
	var gap: float = radius+other.radius-delta.length()
	if gap<=0: return
	var n := delta.normalized() if delta.length_squared()>0.001 else Vector3.RIGHT
	p -= n*gap*0.5
	other.p += n*gap*0.5
	var impulse := maxf(0,(v-other.v).dot(n))*0.85
	v -= n*impulse
	other.v += n*impulse
