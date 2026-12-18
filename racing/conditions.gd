extends RefCounted
# Signed track coordinates are metres to the driver's right. The same baked
# samples describe the rendered verge, the vehicle contact strip and AI pace.
const Book := preload("res://racing/roadbook.gd")
# Maximum outside runoff (m), prevailing wind (m/s), crest height (m).
# Exposed airfields, ridges and docks. Enclosed street circuits have short
# escapes. The banked oval gets a shallow paved apron instead of a sand pit.
const ESCAPE := [4.1,3.8,3.2,5.4,1.8,2.4,3.3,2.7,4.2,4.7,
	5.9,4.5,3.4,5.2,2.5,2.7,4.6,2.1,3.8,4.2,
	6.0,4.4,3.1,1.65,4.9,4.5,5.0,3.8,3.5,4.7]
const BREEZE := [6,3,7,10,2,7,8,4,7,10,5,8,7,11,8,9,3,4,6,6,5,9,10,2,4,12,10,13,5,8]
const CREST := {2:0.72,11:1.55,12:0.88,13:1.9,16:1.38,18:1.19,21:1.74,22:0.92,24:1.16,26:1.98,28:1.35,29:0.86}
# Patch = lateral centre, half width, intensity. Tarmac has rubber marbles,
# wet sectors standing water, snow glazed ice, loose sections deeper deposits.
const TINT := ["39384a","8c6c58","eabf77","709bc4","8cbed6","843f33","523b38","676374"]
const GRIP_LOSS := [0.19,0.22,0.19,0.46,0.51,0.25,0.27,0.17]
const RESISTANCE := [0.12,0.89,1.55,0.58,0.07,0.88,1.85,0.66]
var apron := PackedVector2Array() # left, right
var wind := PackedVector2Array()
var patches := PackedVector3Array()
var jumps := PackedInt32Array()
var trap := Book.GRAVEL
var count := 0
var step := 2.0

func bake(id: int,width: float,spacing: float,surfaces: PackedByteArray,tunnels: PackedByteArray,curves: PackedFloat32Array,levels: PackedFloat32Array) -> void:
	count = surfaces.size()
	step = spacing
	apron.resize(count)
	wind.resize(count)
	patches.resize(count)
	trap = Book.SAND if id in Book.DESERT else Book.GRAVEL
	if id in [12,22]: trap = Book.SNOW
	elif id in [16,24,28]: trap = Book.MUD
	elif id in [4,7,14,17,23,27]: trap = Book.TARMAC
	var direction := Vector2.from_angle(id*2.399+0.58)
	var cross := direction.orthogonal()
	var crest: float = CREST.get(id,0.0)
	var next_jump := 150+id*7
	var next_patch := 88+id%19
	var noise := RandomNumberGenerator.new()
	noise.seed = 50381+id
	for i in count:
		var s := i*step
		var grid := minf(s,(count-i)*step)
		if grid<86 or tunnels[i]: continue
		var bend := curves[i]
		var strength := smoothstep(0.0007,0.0026 if id==17 else 0.0065,absf(bend))
		var apron_width: float = ESCAPE[id]*strength
		apron[i] = Vector2(apron_width,0) if bend>0 else Vector2(0,apron_width)
		var gust := 0.72+0.21*sin(s*0.037+id)+0.15*sin(s*0.011)
		wind[i] = (direction*gust+cross*0.26*cos(s*0.023))*BREEZE[id]*smoothstep(86,150,grid)
		var material := surfaces[i]
		if i>=next_jump and crest>0 and grid>140 and Book.loose(material) and absf(bend)<0.0003:
			var clear := true
			for j in range(i-22,i+23):
				if tunnels[j] or absf(curves[j])>0.0015 or surfaces[j]!=material:
					clear = false
					break
			if clear:
				# A smooth crest and a wider compression on the far side.
				# Center it on a straight with clear sight lines for landing.
				var rise := crest*noise.randf_range(0.81,1.0)
				var slope := 0.0
				for k in range(i-12,i+19):
					slope = maxf(slope,absf(levels[k]-levels[k-1])/step)
				rise = minf(rise,maxf(0.0,(0.21-slope)*13.0))
				if rise<0.56: continue
				for k in range(-12,19):
					var phase := (k+12)*PI/24
					var hill := sin(phase)*sin(phase) if k<=12 else 0.0
					if k>=6: hill -= 0.14*pow(sin((k-6)*PI/12),2)
					levels[i+k] += rise*hill
				jumps.append(i)
				next_jump = i+noise.randi_range(327,515)
		if i<next_patch or grid<125: continue
		var paved := material==Book.TARMAC
		if paved and absf(bend)<0.002: continue
		var length := noise.randi_range(5,11) if not paved else 13
		var side := -signf(bend) if paved else (-1.0 if noise.randi()%2 else 1.0)
		var lane := side*(width-2.85 if paved else noise.randf_range(1.05,width-3.1))
		var breadth := 1.03 if paved else noise.randf_range(1.05,2.23)
		var valid := true
		for k in range(i-length,i+length+1):
			if surfaces[k]!=material or tunnels[k]: valid = false
		if not valid: continue
		for k in range(-length,length+1):
			var factor := cos(k*PI/(2*length))
			var x := lane+0.32*sin(k*0.34+id)
			# Keep the entire footprint off the raised kerb at every slice.
			var reach := minf(breadth*(0.06+factor*0.94),width-1.66-absf(x))
			patches[i+k] = Vector3(x,reach,factor)
		next_patch = i+noise.randi_range(42,91)
	# Limit both approaches to a taper of 1 in 5. No abrupt hidden wall
	# where the escape area narrows into a tunnel portal.
	for pass_id in 2:
		var previous := Vector2.ZERO
		for k in count:
			var i := k if pass_id==0 else count-1-k
			previous = apron[i].clamp(Vector2.ZERO,previous+Vector2.ONE*step*0.19)
			apron[i] = previous
	# Ease the wind entering and leaving a bore.
	for pass_id in 2:
		var strength := 0.0
		for k in count:
			var i := k if pass_id==0 else count-1-k
			strength = 0 if tunnels[i] else minf(1,strength+step/30)
			wind[i] *= strength

func extra(s: float,side: float) -> float:
	var t := s/step
	var i := posmod(floori(t),count)
	var axis := 0 if side<0 else 1
	return lerpf(apron[i][axis],apron[(i+1)%count][axis],t-floorf(t))

func depth(i: int,t: float,x: float) -> float:
	var a := patches[i]
	if a.z<=0 and patches[(i+1)%count].z<=0: return 0
	var zone := a.lerp(patches[(i+1)%count],t)
	return zone.z*(1-smoothstep(0.58,1.0,absf(x-zone.x)/maxf(0.01,zone.y)))
