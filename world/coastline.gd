extends RefCounted
# Signed metres to land. Sample this once at startup and interpolate in
# streaming workers. Both the atlas and the actual waterline use this field.
const PITCH := 64.0
const WIDTH := 401
const HEIGHT := 309
var field := PackedFloat32Array()
var half: Vector2
var noise: FastNoiseLite

func build(bounds: Vector2,centres: PackedVector2Array,passes: PackedVector2Array,source: FastNoiseLite) -> void:
	half = bounds
	noise = source
	field.resize(WIDTH*HEIGHT)
	for j in HEIGHT:
		for i in WIDTH:
			var p := Vector2(i,j)*PITCH-half
			var a := p.abs()
			var outside := maxf(a.x-4096,a.y-3072)
			if outside<0:
				field[j*WIDTH+i] = -320
				continue
			var warp := Vector2(noise.get_noise_2dv(p*0.24),noise.get_noise_2dv(p*0.24+Vector2(8170,-5632)))
			var q := p+warp*1030.0
			var d := _outline(q)
			var shore := noise.get_noise_2dv(p*0.94)*305.0
			d = minf(d,_inlets(q))+shore
			# Preserve the existing circuit clearings, passes and original islands.
			for hub: Vector2 in centres:
				d = maxf(d,935.0-p.distance_to(hub)+0.4*shore)
			if p.y< -6650:
				for tunnel: Vector2 in passes: d = maxf(d,355.0-p.distance_to(tunnel))
			var strait := 300+shore*0.68+120*sin(p.x*0.0015+p.y*0.0022)
			d = minf(d,minf(outside-strait,minf(half.x-a.x,half.y-a.y)-164))
			field[j*WIDTH+i] = d

func _oval(p: Vector2,x: float,y: float,rx: float,ry: float) -> float:
	return (((p-Vector2(x,y))/Vector2(rx,ry)).length()-1.0)*minf(rx,ry)

# Rocky north coast, indented harbours to the east, low western salt
# marshes and a chain of sand spits along the south-facing shelf.
func _outline(q: Vector2) -> float:
	var a := q.abs()
	var corner := (a-Vector2(7730,4760)).max(Vector2.ZERO)
	var rim := 4200.0-corner.length()
	rim += 460*sin(q.y*0.00069+q.x*0.00073)+340*cos(q.x*0.0014-q.y*0.00054)
	if q.y<0:
		rim = minf(rim,_oval(q,-2680,-10320,2350,2210))
		rim = minf(rim,_oval(q,6320,-10080,1010,1940))
		rim = minf(rim,_oval(q,12220,-3050,2480,930))
		rim = maxf(rim,-_oval(q,2720,-8430,1510,960))
		rim = maxf(rim,-_oval(q,-8430,-7220,1540,1420))
	else:
		rim = minf(rim,_oval(q,-7370,9810,2010,2370))
		rim = minf(rim,_oval(q,3100,10380,1010,3220))
		rim = minf(rim,_oval(q,12270,4150,3320,1150))
		rim = maxf(rim,-_oval(q,7700,7880,2780,1020))
		rim = maxf(rim,-_oval(q,-8850,6610,2550,1180))
	rim = minf(rim,_oval(q,-12600,430,2450,1370))
	var gulf := _oval(q,180,120,5560,4170)
	gulf = minf(gulf,_oval(q,-3340,-1840,2540,2040))
	gulf = minf(gulf,_oval(q,2660,2700,2480,1770))
	return minf(rim,gulf)

func _inlets(q: Vector2) -> float:
	var d := minf(_oval(q,-320,-5430,1490,490),_oval(q,-1260,-5850,680,600))
	d = minf(d,_oval(q,-1390,5930,950,1080))
	d = minf(d,_oval(q,1330,7310,540,990))
	if q.x>2700:
		# A tidal cut runs all the way from the central gulf to the ocean.
		var centre := -1080+580*sin(q.x*0.00094)+250*sin(q.x*0.0024)
		d = minf(d,maxf(3300-q.x,absf(q.y-centre)-(256+115*sin(q.x*0.0018))))
		d = minf(d,_oval(q,7470,-1110,1170,700))
		d = minf(d,_oval(q,7350,5780,1280,410))
		d = minf(d,_oval(q,6300,3730,580,1050))
		d = minf(d,_oval(q,7090,-5320,650,1510))
		d = minf(d,_oval(q,4820,-4870,1250,440))
	elif q.x< -2800:
		var delta := 4680+650*sin(q.x*0.00132)-470*cos(q.x*0.00064)
		d = minf(d,maxf(q.x+3620,absf(q.y-delta)-205))
		d = minf(d,_oval(q,-7070,4030,1160,810))
		d = minf(d,_oval(q,-7520,1470,910,370))
		d = minf(d,_oval(q,-8230,-2920,1340,680))
		d = minf(d,_oval(q,-4870,-5440,530,880))
	return d

func distance_at(p: Vector2) -> float:
	var uv := ((p+half)/PITCH).clamp(Vector2.ZERO,Vector2(WIDTH-1.001,HEIGHT-1.001))
	var index := floori(uv.x)+floori(uv.y)*WIDTH
	var f := uv-uv.floor()
	var d := lerpf(lerpf(field[index],field[index+1],f.x),lerpf(field[index+WIDTH],field[index+WIDTH+1],f.x),f.y)
	if absf(d)<260: d += noise.get_noise_2dv(p*3.48)*54*(1.0-smoothstep(120,260,absf(d)))
	return d
