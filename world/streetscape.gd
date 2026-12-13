extends RefCounted
const Terrain := preload("res://world/terrain.gd")
const CREAM := Color("ffe6b5")
const CURB := Color("b1a294")
const DARK := Color("354158")
const WOOD := Color("ad694a")
const TEAL := Color("1b9e9f")
const SUN := Color("fdb047")
const INK := Color("2c2642")
const NEON := Color(0.32,0.97,0.93,0.25)
const PORCH := Color(0.99,0.70,0.39,0.61)
const PAVEMENT := Color("807786")

static func bake(w: Node) -> void:
	# Street furniture, painted edges and structures share the original batches.
	for cx in [-100,0,100]:
		for s in [-1,1]:
			for j in range(-42,44,4):
				var x: float = cx+j
				w.block(x,0.068,s*8.34,3.98,0.096,0.26,CURB if j%12 else CREAM)
				if j%3==0: w.paving(x,s*9.55,0.055,2.26,0.041,CURB)
			for offset in [-34,34]:
				var x: float = cx+offset
				w.block(x,0.17,s*14,5.45,0.29,1.38,CREAM)
				w.block(x,0.32,s*14,5.12,0.06,1.09,WOOD)
				for i in 6: w.vegetation.plant("palmetto",Vector2(x-2.25+i*0.9,s*14),1.12)
		for j in [-1,1]:
			var x: float = cx+j*24
			w.block(x,0.12,0,16,0.14,0.54,CURB)
			for n in [-7,0,7]: w.block(x+n,0.21,0,0.3,0.06,0.32,SUN)
	# Recessed utility bays leave the centre of the service alley open.
	for x in [-120,-80,-31,-16,16,31,80,120]:
		w.paving(x,-42.6,14.8,8.1,0.024,PAVEMENT)
		for j in 8:
			w.block(x,0.28+j*0.29,-38.56,4.16,0.285,0.11,DARK if j%2 else Color("5d5e79"))
		w.block(x,2.86,-39.55,5.1,0.2,2.34,TEAL if x<0 else WOOD)
		w.block(x,2.75,-40.57,3.4,0.11,0.15,PORCH)
		for s in [-1,1]:
			w.block(x+s*2.34,0.58,-39.1,0.19,1.12,0.19,SUN)
			w.block(x+s*2.34,0.78,-39.1,0.205,0.26,0.205,INK)
			w.paving(x+s*2.52,-41.6,0.13,5.4,0.049,CREAM)
		for n in 4:
			w.block(x+3.5+n*0.79,0.38,-39.26,0.76,0.72,0.93,WOOD)
			w.block(x+3.5+n*0.79,0.75,-39.26,0.12,0.035,0.96,CREAM)
		w.lamps.append(Vector3(x,2.68,-40.45))
	# Civic and commercial campuses. Stripes, drainage, parking and paths are
	# in the ground mesh. Rails and movable props live in the collision grid.
	for row in [[252,-576,33,9],[252,-451,34,13],[-32,-307,36,12],[-164,-304,28,12],[328,-583,19,12]]:
		var x: int = row[0]
		var z: int = row[1]
		w.paving(x,z,row[2],row[3],0.029,PAVEMENT)
		for s in [-1,1]:
			for i in 5:
				w.paving(x+s*(4+i*2.7),z,0.09,5.3,0.067,CREAM)
			w.block(x+s*(row[2]*0.5-0.5),0.12,z,0.26,0.17,row[3],CURB)
			if row[2]>30: w.vegetation.plant("royal",Vector2(x+s*13.9,z-4.5))
			else: w.vegetation.plant("palmetto",Vector2(x+s*7.9,z-4.5))
	for i in 12:
		w.paving(245+i*1.26,-448,0.64,3.72,0.079,CREAM)
		w.paving(247+i*0.96,-577,0.46,2.54,0.079,CREAM)
	for s in [-1,1]:
		w.block(252+s*6,1.85,-579.25,0.33,3.7,0.35,CREAM)
		w.block(252+s*6,2.53,-579.25,0.37,0.49,0.39,TEAL)
	w.block(252,3.84,-579.7,13.4,0.31,3.4,TEAL)
	w.block(252,3.84,-577.96,12.7,0.16,0.13,NEON)
	w.paving(252,-574.7,2.85,0.82,0.072,Color("ef5458"))
	w.paving(252,-574.7,0.82,2.85,0.074,Color("ef5458"))
	# Harbor mooring fingers and bollards. The central seaplane slip stays open.
	for x in [-144,-108,-72,72,108,144]:
		w.block(x,0.03,-100,18,0.15,2.6,WOOD)
		for i in range(-9,10): w.paving(x+i,-100,0.044,2.6,0.113,INK)
		for s in [-1,1]:
			w.block(x+s*8.6,0.38,-100,0.32,0.74,0.32,DARK)
			w.block(x+s*8.6,0.83,-100,0.46,0.19,0.46,CREAM)
			w.batch(x,-100).beam(Vector3(x+s*8.6,0.68,-100),Vector3(x+s*5.6,0.51,-100),0.055,CREAM)
			w.block(x+s*5.6,0.38,-100,0.21,0.72,0.24,WOOD)
	for p: Vector2 in Terrain.PROMENADES: esplanade(w,p)

static func esplanade(w: Node,p: Vector2) -> void:
	var geo: RefCounted = w.batch(p.x,p.y)
	# Continuous wagon ramps on each end, with six steps at the midpoint.
	for i in range(-15,15):
		for j in range(-10,10):
			var a := p+Vector2(i,j*0.48)
			var b := a+Vector2.RIGHT
			var c := b+Vector2(0,0.48)
			var d := a+Vector2(0,0.48)
			var col := WOOD if absf(i+0.5)<11 else CURB
			if absf(i+0.5)<2 and absf(j+0.5)>4:
				var h := Terrain.promenade((a+c)/2)
				geo.box(Vector3(a.x+0.5,(h+0.055)/2,a.y+0.24),Vector3(1,h+0.055,0.48),CREAM if j%2 else CURB)
			else:
				geo.face(Vector3(d.x,0.053+Terrain.promenade(d),d.y),Vector3(c.x,0.053+Terrain.promenade(c),c.y),
					Vector3(b.x,0.053+Terrain.promenade(b),b.y),Vector3(a.x,0.053+Terrain.promenade(a),a.y),col.lightened(0.065) if j%2 else col)
	for s in [-1,1]:
		for j in range(4,11,2):
			w.block(p.x+j*s,0.48,p.y+1.68,0.23,2.2,0.23,DARK)
			w.block(p.x+j*s,1.62,p.y+1.68,0.28,0.14,0.28,NEON)
		w.block(p.x+s*7,1.52,p.y+1.68,6.1,0.12,0.15,CREAM)
		w.vegetation.plant("coconut",p+Vector2(s*15.7,2.65))
		for n in 8: w.vegetation.plant("dune",p+Vector2(s*(2.5+n*1.5),5.1))
