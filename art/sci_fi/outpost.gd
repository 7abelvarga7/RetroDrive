extends RefCounted
# Build the local architecture once per world. Blocks share a silhouette,
# but floor count, window spacing and roof equipment follow the terrain.
const Art := preload("res://art/sci_fi/ink_mesh.gd")
const Props := preload("res://art/sci_fi/props.gd")
var flock: MultiMeshInstance3D
var convoy: MultiMeshInstance3D
var blocks: Array[Mesh] = []

func build(w: Node3D) -> void:
	for i in 3: blocks.append(_block(w,i))
	var a := Art.new()
	if w.index in [1,2,4,6,8]:
		# School of flying rays.
		a.ball(Vector3.ZERO,Vector3(0.65,0.31,1.4),w.high,8,4)
		for s in [-1,1]:
			a.tube(Vector3(0,0,0.28),Vector3(s*2.7,0.47,-0.5),0.47,w.neon,0.02,4)
			a.ball(Vector3(s*0.28,0.1,1.11),Vector3.ONE*0.107,w.stem,5,4)
		a.tube(Vector3.ZERO,Vector3(0,0.53,-3.1),0.29,w.low,0.01,4)
	else:
		# Winged mail skiffs.
		a.box(Vector3.ZERO,Vector3(1.3,1.16,2.4),w.stem)
		a.box(Vector3(0,0.25,1.2),Vector3(1.1,0.4,0.16),w.neon)
		for s in [-1,1]:
			a.box(Vector3(s*1.35,0,0),Vector3(1.54,0.18,1.3),w.high)
			a.tube(Vector3(s,0,-0.7),Vector3(s,0,-1.7),0.25,w.neon,0.089)
	var poses: Array[Transform3D] = []
	for i in 24: poses.append(Transform3D.IDENTITY)
	flock = a.scatter(w,poses)
	poses.resize(9)
	var train := Art.new()
	train.box(Vector3.ZERO,Vector3(2,1.8,5.4),w.stem)
	train.box(Vector3.UP*0.4,Vector3(2.12,0.54,5.58),w.neon)
	for i in 5: train.box(Vector3(0,0.31,i-2),Vector3(2.14,0.84,0.21),w.low)
	train.tube(Vector3.FORWARD*2.8,Vector3.FORWARD*3.7,0.36,w.high)
	convoy = train.scatter(w,poses)

func _block(w: Node3D,variant: int) -> Mesh:
	var a := Art.new()
	var h := 4.0+variant*2.6
	var up := Vector3.UP
	var light: Color = w.neon
	var paint: Color = w.low.lerp(w.high,0.29+0.29*variant)
	a.tube(-up*6,up*0.61,4.52,w.stem,4.3,8)
	if w.index in [1,4,8]:
		a.tube(-up,up*h,2.3,paint,3.8,7)
		a.ball(up*h,Vector3(4,2.3,4),w.high)
		Props.ring(a,3.84,light,Vector3.RIGHT,Vector3.BACK,0.24)
		for i in 7:
			var d := Vector3.RIGHT.rotated(up,i*TAU/7)
			a.ball(up*(h-0.65)+d*3.59,Vector3(0.51,0.72,0.53),light,6,4)
		for i in 3:
			a.tube(up*h,up*(h+3+i*0.8)+Vector3(i-1,0,0),0.38,light,0.08)
	else:
		a.box(up*(h*0.5),Vector3(5.5,h,5.7),paint)
		for j in 4:
			var r := Basis(up,j*PI/2)
			for k in variant+1:
				for col in [-1,0,1]:
					a.box(up*(2.44+k*2.6)+r.z*2.86+r.x*col*1.6,Vector3(1.1,0.89,0.32),light if (j+k+col)%3 else w.stem,r)
		a.box(up*h,Vector3(6.6,0.41,6.6),w.stem)
		if w.index in [2,5,6]:
			for s in [-1,1]:
				a.box(up*(h+0.94)+Vector3(s*1.51,0,0),Vector3(3.88,0.32,7.23),w.high,Basis(Vector3.BACK,-s*0.55))
		else:
			a.box(up*(h+0.75)+Vector3.LEFT,Vector3(2,1.43,2),w.high)
			a.tube(up*h,up*(h+4+variant),0.11,light,0.064,5)
			a.ball(up*(h+4+variant),Vector3.ONE*0.37,light,6,3)
	a.box(Vector3(0,1.61,3.19),Vector3(1.61,2.49,0.39),w.stem)
	a.box(Vector3(0,2.96,3.37),Vector3(2.91,0.21,1.74),light)
	return a.mesh()

func step(w: Node3D,p: Vector2,time: float) -> void:
	# Wrap at the haze boundary, never within view. One draw per swarm.
	for j in 24:
		var lane := j/6
		var t := time*(0.39+lane*0.08)+j*0.19
		var x := p.x+fposmod(time*(7+lane)+lane*83+j*3.7-p.x,310)-155
		var z := p.y+fposmod(110*lane+j*3.0+10.0*sin(t)-p.y,282)-141
		var at := Vector3(x,43+lane*6+sin(t*3)*1.5,z)
		var rot := Basis(Vector3.UP,PI/2-0.34*cos(t))*Basis(Vector3.BACK,sin(t*4)*0.46)
		flock.multimesh.set_instance_transform(j,Transform3D(rot,at))
	convoy.visible = absf(p.x-w.road(p.y))<159
	if not convoy.visible: return
	for i in 9:
		var z := p.y+fposmod(time*14-i*5.96-p.y,348)-174
		var pt := Vector3(w.road(z),28+sin(z*0.015)*3.1,z)
		var angle := atan2(w.road(z+2)-w.road(z-2),4)
		convoy.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,angle),pt))
