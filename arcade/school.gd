extends RefCounted
# Compact, repeatable sequences inside the Hangar. All goals are evaluated
# after contact resolution at the same tick rate as the regular events.
enum {FREE,SHOT,AIR,SAVE,WALL,SLALOM}
const TITLE := [[],["POWER SHOT","ERŐS LÖVÉS"],["MEET THE LOB","LÉGI ÉRINTÉS"],["LAST DEFENDER","UTOLSÓ VÉDŐ"],["WALL RUN","FALFUTÁS"],["DRIFT GATES","DRIFTSZLALOM"]]
const AIM := [[],
	["SCORE IN THE FAR GOAL.","LŐJ GÓLT A TÚLSÓ KAPUBA."],
	["HIT THE LOB IN THE AIR BEFORE IT BOUNCES.","ÉRD EL A LABDÁT A LEVEGŐBEN PATTANÁS ELŐTT."],
	["PARRY THE SHOT AWAY FROM YOUR GOAL.","ÜSD VISSZA A KAPUD FELÉ TARTÓ LABDÁT."],
	["DRIVE THROUGH THE RING WITH WHEELS ON THE WALL.","HAJTS ÁT A GYŰRŰN A FALON HALADVA."],
	["DRIFT AND CROSS ALL FOUR GATES IN ORDER.","DRIFTELJ ÉS HALADJ ÁT SORBAN A NÉGY KAPUN."]]
const TIP := [[],
	["BOOST STRAIGHT. FLIP FORWARD JUST BEFORE CONTACT.","TURBÓZZ EGYENESEN. ÜTKÖZÉS ELŐTT SZALTÓZZ ELŐRE."],
	["HOLD JUMP. TAP AGAIN WITH THE STICK CENTRED.","TARTSD AZ UGRÁST. UGORD A MÁSODIKAT IRÁNY NÉLKÜL."],
	["CLOSE THE GAP EARLY AND MEET THE BALL HEAD ON.","INDULJ KORÁN ÉS SZEMBŐL TALÁLD EL A LABDÁT."],
	["BUILD SPEED. KEEP BOOSTING THROUGH THE BANK.","GYORSÍTS FEL. TURBÓZZ VÉGIG AZ ÍVEN."],
	["TAP POWERSLIDE WHILE TURNING. RELEASE TO GRIP.","KANYARBAN HÚZD BE A KÉZIFÉKET. ENGEDD EL AZ ÍVEN."]]
const LIMIT := [0,8,4,5,7,14]
const GOLD := [0,3.50,1.12,1.16,1.68,5.75]
const SILVER := [0,4.3,1.52,1.64,2.6,8.0]
var id: int
var drift := 0.0
var count := 1

func _init(index: int,r: RefCounted) -> void:
	id = index
	r.marks.clear()
	r.springs.clear()
	r.countdown = 1.65
	var yaw := 0.0
	var b: RefCounted = r.ball()
	b.live = id<WALL
	match id:
		SHOT:
			r.start = Vector3(-8,0,32)
			yaw = -atan2(8,83)
			b.reset(r.start+Vector3.FORWARD.rotated(Vector3.UP,yaw)*12)
		AIR:
			r.start = Vector3(0,0,30)
			b.reset(Vector3(0,2,-8),Vector3(0,11,12))
		SAVE:
			r.start = Vector3(0,0,43)
			yaw = -atan2(3.5,45)
			b.reset(Vector3(3.5,2,-2),Vector3(0,0,24))
		WALL:
			r.start = Vector3(-3,0,0)
			yaw = -PI*0.5
			r.marks.append(Vector3(r.width-0.18,13,0))
		SLALOM:
			r.start = Vector3(0,0,39)
			r.marks.assign([Vector3(-5,2.5,18),Vector3(5,2.5,-1),Vector3(-5,2.5,-20),Vector3(5,2.5,-39)])
			count = r.marks.size()
	r.cleared.resize(r.marks.size())
	r.player.spawn(r.start,yaw)

func tick(r: RefCounted) -> void:
	var c: RefCounted = r.player
	var b: RefCounted = r.ball()
	var success := false
	var failed := false
	match id:
		SHOT:
			success = r._goal(b,-1)
			failed = not success and r._goal(b,1)
		AIR:
			success = b.impacts.x>0 and not c.grounded and c.p.y>=2 and not b.floor_hit
			failed = b.floor_hit or (b.impacts.x>0 and not success)
		SAVE:
			success = b.last==0 and b.v.z<0
			failed = r._goal(b,1)
		WALL:
			success = c.grounded and c.frame.y.x< -0.75 and c.p.distance_to(r.marks[0])<5.4
		SLALOM:
			if c.sliding and absf(c.stick.x)>0.2: drift += r.STEP
			var gate: Vector3 = r.marks[r.score]
			if c.prev.z>=gate.z and c.p.z<gate.z:
				var p: Vector3 = c.prev.lerp(c.p,inverse_lerp(c.prev.z,c.p.z,gate.z))
				if absf(p.x-gate.x)<4 and p.y<5:
					r.cleared[r.score] = 1
					r.score += 1
					r.splits.append(r.time)
					if r.score<count: r.notify("GATE",gate)
					else:
						success = drift>=0.15
						failed = not success
				else: failed = true
	if success:
		r.score = count
		r._finish(true)
		r.medal = 3 if r.time<=GOLD[id] else (2 if r.time<=SILVER[id] else 1)
	elif failed or r.time>=LIMIT[id]:
		r._finish(false)
