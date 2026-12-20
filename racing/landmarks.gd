extends RefCounted
# Small local coordinate system, x follows the road, positive z faces away.
# All shapes join the sector's existing mesh, including the roadside details.
const Geo := preload("res://art/geometry.gd")
const District := preload("res://racing/regions.gd")
const PAPER := Color("f6ead1")
const IRON := Color("373949")
const GLASS := Color("295676")
const WOOD := Color("865340")
const RUST := Color("c26743")
const SAND := Color("e4b974")
const SKY := Color("77c7cf")
const LAMP := Color("fff7c02c")
var mesh: Geo
var base: Vector3
var along: Vector3
var away: Vector3
var paint: Color
var rnd: RandomNumberGenerator
var basis: Basis

func place(batch: Geo,p: Vector3,d: Vector2,n: Vector2,tint: Color,rng: RandomNumberGenerator) -> void:
	mesh = batch
	base = p
	along = Vector3(d.x,0,d.y)
	away = Vector3(n.x,0,n.y)
	basis = Basis(along,Vector3.UP,along.cross(Vector3.UP))
	paint = tint
	rnd = rng

func _p(x: float,y: float,z: float) -> Vector3:
	return base+along*x+Vector3.UP*y+away*z

func _b(x: float,y: float,z: float,w: float,h: float,l: float,c: Color,taper := 1.0) -> void:
	mesh.box(_p(x,y,z),Vector3(w,h,l),c,basis,Vector2.ONE*taper)

func landmark(zone: int) -> void:
	var color := PAPER.lerp(paint,rnd.randf_range(0.13,0.65))
	match zone:
		10: # Roof on diagonal trusses, stepped spectator terraces.
			for i in 4:
				_b(0,0.5+0.36*i,i*1.65-2.5,13,1+i*0.72,1.66,IRON)
				for k in 12:
					if rnd.randf()<0.31: continue
					var x := k-5.5
					_b(x,1.42+0.72*i,i*1.65-2.55,0.61,0.9,0.52,[paint,RUST,SKY,PAPER][rnd.randi()%4])
					_b(x,2+0.72*i,i*1.65-2.55,0.4,0.39,0.4,SAND)
			for x: int in [-6,0,6]:
				mesh.beam(_p(x,0,3.8),_p(x,7,3.8),0.27,IRON)
				mesh.beam(_p(x,5.1,3.8),_p(x,7,-2),0.2,IRON)
			_b(0,7,0,13.4,0.5,8,paint)
			_b(0,7,-4.1,13.4,0.27,0.22,LAMP)
		11,24: # Quayside basin with timber slip and a moored day boat.
			_b(0,-0.47,0,14,0.9,11,IRON)
			_b(0,0,0,13.65,0.12,10.6,Color("328fa2") if zone==11 else Color("447c70"))
			for j in 9: _b(rnd.randf_range(-5,5),0.074,rnd.randf_range(-4,4),rnd.randf_range(0.3,1.7),0.02,0.069,SKY)
			_b(-4.3,0.35,0,1.5,0.43,10.7,WOOD)
			for j in 4: _b(-4.3,0.7,j*3-4.5,0.27,1.25,0.24,IRON)
			_b(0.6,0.37,0,6.7,0.64,2.4,PAPER,1.19)
			_b(0.6,0.74,0,8.1,0.15,2.9,paint)
			_b(-0.2,1.25,0,3.6,1,1.91,GLASS,0.76)
			_b(-0.2,1.82,0,3.2,0.16,2,PAPER)
			if zone==11:
				mesh.beam(_p(0.9,0.8,0),_p(0.9,9,0),0.12,IRON)
				mesh.beam(_p(0.9,8.6,0),_p(-3.1,0.77,0),0.05,PAPER)
		12: # Vines on trellises.
			_b(0,0,0,13,0.26,9,Color("af8154"))
			for j in 4:
				var z := j*2.35-3.5
				for x: int in [-6,0,6]: _b(x,1,z,0.14,2,0.14,WOOD)
				_b(0,1.26,z,11.8,1.32,1.42,Color("6b833e").lightened(rnd.randf()*0.22),0.83)
		13: # A light aircraft parked in front of an open hangar.
			_b(0,2.8,2.35,13.5,5.6,5.1,color)
			_b(0,2.35,-0.28,11.7,4.7,0.2,IRON)
			_b(0,6,2.1,14.4,1.02,6.3,paint,0.72)
			_b(0,1.18,-2.62,1.43,1.15,6.1,PAPER,0.74)
			_b(0,1.98,-3.18,1.12,0.65,2.05,GLASS,0.74)
			_b(0,1.23,-3.1,10.4,0.19,1.31,paint)
			_b(0,2.15,-0.65,0.19,2.1,1.16,paint,0.58)
			for x: int in [-1,1]: _b(x,0.5,-3.31,0.29,1,0.69,IRON)
			mesh.beam(_p(-0.81,0.21,-5.75),_p(0.81,2.12,-5.75),0.14,IRON)
		14: # Masonry arches, with curved imposts and capstones.
			for x: int in [-6,0,6]:
				_b(x,3.25,0,1.87,6.5,2.8,SAND,0.75)
				_b(x,6.31,0,2.18,0.52,3.1,PAPER)
			for x: int in [-3,3]:
				for i in 8:
					var v := Vector2.from_angle(PI*i/8)*2.12
					var u := Vector2.from_angle(PI*(i+1)/8)*2.12
					mesh.beam(_p(x+v.x,6.4+v.y,0),_p(x+u.x,6.4+u.y,0),1.03,SAND)
			_b(0,9.3,0,14.4,1.37,3.01,RUST)
			_b(0,10.06,0,14.64,0.25,3.29,PAPER)
		15,30:
			for j in 5:
				var y := 0.0
				var tint := Color("736c75") if zone==15 else Color("665858")
				for k in rnd.randi_range(2,5):
					var h := rnd.randf_range(1.7,4.7)
					_b(3*j-6,y+h/2,k*0.69,3.6,h+0.02,5,tint.lightened(0.075*k),0.8)
					y += h
		16: # Glasshouses with clerestories.
			for x: int in [-4,0,4]:
				_b(x,1.5,0,3.7,3,8.4,SKY)
				_b(x,3.53,0,3.8,1.18,8.5,PAPER,0.42)
				for j in 4: _b(x,1.53,j*2.67-4,3.76,3.06,0.13,PAPER)
		17,19:
			var house := WOOD if zone==19 else [PAPER,SAND,RUST,color][rnd.randi()%4] as Color
			var floors := rnd.randi_range(1,3)
			var h := 3.32*floors
			_b(0,h/2,0,11,h,7.3,house)
			for i in floors:
				for x: int in [-4,-2,0,2,4]:
					_b(x,1.7+i*3.32,-3.68,1.22,1.95,0.18,LAMP if rnd.randf()<0.23 else GLASS)
				_b(0,i*3.32+0.4,-3.9,11.5,0.26,1.91,IRON)
				_b(0,i*3.32+1.23,-4.8,11.6,0.16,0.12,color)
			_b(0,h+1.13,0,12.4,2.4,9,PAPER if zone==19 else RUST,0.31)
			_b(3.2,h+1.8,0,0.8,3.6,0.82,IRON)
		18:
			for k in 3:
				var x := k*4.1-4.1
				_b(x,6,0,3.86,12,4,color)
				for y: int in [2,8,11]: _b(x,y,0,3.97,0.22,4.11,IRON)
				_b(x,12.8,0,4,1.6,4.2,paint,0.17)
			_b(0,13.61,0,11,0.39,0.56,IRON)
			mesh.beam(_p(-5,0,-4),_p(1,13.6,0),0.66,IRON)

# Near-field cues remain readable in the overhead view. Keep the low props
# anchored below the sloping verge, outside the driveable apron.
func verge(zone: int,stone: bool,pattern: int) -> void:
	if zone in District.CLIFF or stone and zone!=10:
		for j in 3:
			var h := rnd.randf_range(1.4,5.4)
			_b((j-1)*2.8,h*0.5-2,j*0.49,3.66,h+3,4,Color("945947") if stone else Color("625e69"),rnd.randf_range(0.42,0.82))
	elif zone in District.FIELD or zone in District.WOOD:
		for x: int in [-3,0,3]: _b(x,-0.82,0,0.19,4.35,0.18,WOOD)
		for y: float in [0.35,1.04]: _b(0,y,0,6.16,0.16,0.15,SAND)
		for i in 4:
			_b(i*1.7-2.6,-1.16,1.57,1.48,rnd.randf_range(2.7,4.6),1.1,Color("547444"),0.54)
	elif zone in District.WATER or zone in [7,8,0]:
		_b(0,-2,0,6,4.2,4.9,SAND)
		for j: int in [-1,1]:
			_b(j*1.48,1.22,0,0.095,2.5,0.095,PAPER)
			_b(j*1.48,2.6,0,2.83,0.72,2.86,paint if j<0 else PAPER,0.26)
			_b(j*1.48,0.43,0,1.7,0.48,0.57,RUST if j<0 else SKY)
	elif zone in District.INDUSTRY:
		_b(0,-2,0,6.4,4.15,4,IRON)
		_b(0,1.18,0,6,2.2,2.4,RUST if pattern%2 else paint)
		for i in 7: _b(i*0.92-2.76,1.16,-1.22,0.1,2.18,0.12,PAPER)
	else:
		_b(0,-2,0,6.6,4.1,4,IRON)
		for x: int in [-2,2]:
			for z: int in [-1,1]: _b(x,1.5,z,0.15,3,0.15,PAPER)
		_b(0,3.18,0,5.4,1.1,3.38,paint,0.46)
		for j in 4:
			_b(j-1.6,0.8,0.15,0.52,1.48,0.52,[PAPER,RUST,SKY,SAND][j])
			_b(j-1.6,1.68,0.15,0.36,0.39,0.37,WOOD)
