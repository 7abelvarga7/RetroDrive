extends RefCounted
# Reference SI units. The 2.478 m Manta represents a 1.18 m collision box.
# Other chassis use this same field scale, with different geometry and inertia.
const REV := 2
const STEP := 1.0/120.0
const S := 2.478/1.18
const G := 6.50*S
const JUMP := 2.917*S
const HOLD := 14.583*S
const STICK := 3.25*S
const BOOST := 9.917*S
const THRUST := 10.583*S
const AIR := 0.667*S
const BRAKE := 35.0*S
const COAST := 5.25*S
const CRUISE := 14.10*S
const MAX_SPEED := 23.0*S
const FAST := 22.0*S
const RADIUS := 0.9125*S
const MAX_BALL := 60.0*S
const MASS := 180.0
const BALL := 30.0
const TORQUE := Vector3(12.46,9.11,38.34)
const DAMP := Vector3(2.74,1.89,4.47)
const MAX_SPIN := 5.5
# https://www.smish.dev/rocket_league/ground_control/
# Speed in m/s before scaling. Radius inverse in 1/m, throttle in m/s².
const CURVE := [Vector2(0,0.69),Vector2(5,0.398),Vector2(10,0.235),Vector2(15,0.1375),Vector2(17.5,0.11),Vector2(25,0.08)]
const DRIVE := [Vector2(0,16),Vector2(14,1.6),Vector2(14.1,0)]

static func sample(points: Array,speed: float) -> float:
	var a: Vector2 = points[0]
	if speed<a.x: return a.y
	for i in range(1,points.size()):
		var b: Vector2 = points[i]
		if speed<=b.x: return lerpf(a.y,b.y,(speed-a.x)/(b.x-a.x))
		a = b
	return a.y

static func curvature(speed: float,scale := S) -> float:
	return sample(CURVE,absf(speed)/scale)/scale

static func drive(speed: float,scale := S) -> float:
	return sample(DRIVE,absf(speed)/scale)*scale

static func inertia_inv(half: Vector3) -> Vector3:
	var d := half*half
	return Vector3.ONE*3.0/(MASS*Vector3(d.y+d.z,d.x+d.z,d.x+d.y))
