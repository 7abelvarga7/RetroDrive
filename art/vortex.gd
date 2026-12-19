extends RefCounted
const Geo := preload("res://art/geometry.gd")
const Detail := preload("res://art/modern.gd")
const DARK := Color("202235")
const STRIPE := Color("fff3dc")

# Vortex F. Local +Z points forward, all four wheel pivots share the fleet shader.
static func build(g: Geo,c: Color,alloy: Color) -> void:
	var rings := []
	for p: Vector3 in [Vector3(0.24,0.44,-2.16),Vector3(0.67,0.73,-0.65),
			Vector3(0.66,0.61,0.59),Vector3(0.27,0.49,1.35),Vector3(0.104,0.25,2.52)]:
		rings.append(PackedVector3Array([Vector3(-p.x,0.12,p.z),Vector3(p.x,0.12,p.z),
			Vector3(p.x,p.y*0.8,p.z),Vector3(p.x*0.58,p.y,p.z),
			Vector3(-p.x*0.58,p.y,p.z),Vector3(-p.x,p.y*0.8,p.z)]))
	g.loft(rings,[DARK,c,c,c.lightened(0.1),c,c])
	g.box(Vector3(0,0.117,-0.29),Vector3(1.59,0.071,2.26),DARK)
	g.box(Vector3(0,0.72,-0.98),Vector3(0.48,0.46,0.98),c,Basis(Vector3.RIGHT,-0.22),Vector2(0.55,0.68))
	g.box(Vector3(0,1.015,-0.65),Vector3(0.26,0.21,0.34),STRIPE)
	g.box(Vector3(0,1.02,-0.464),Vector3(0.2,0.15,0.04),DARK)
	g.box(Vector3(0,0.681,-0.037),Vector3(0.54,0.14,0.86),DARK)
	g.box(Vector3(0,0.848,-0.2),Vector3(0.317,0.31,0.33),Color("ffba35"),Basis.IDENTITY,Vector2.ONE*0.72)
	g.box(Vector3(0,0.865,-0.047),Vector3(0.294,0.104,0.042),Color("153454"))
	g.beam(Vector3(0,0.65,0.46),Vector3(0,0.929,0.32),0.041,DARK)
	g.beam(Vector3(0,0.683,0.48),Vector3(0,0.258,2.53),0.064,STRIPE)
	g.box(Vector3(0,0.898,-2.27),Vector3(1.73,0.103,0.505),c,Basis(Vector3.RIGHT,0.17))
	g.box(Vector3(0,1.015,-2.41),Vector3(1.79,0.077,0.24),DARK)
	g.box(Vector3(0,0.157,2.318),Vector3(1.99,0.072,0.52),DARK)
	g.box(Vector3(0,0.353,-2.207),Vector3(0.187,0.16,0.15),Detail.STOP)
	for sign_id: float in [-1,1]:
		g.box(Vector3(sign_id*0.204,0.622,-2.23),Vector3(0.06,0.57,0.169),DARK)
		g.box(Vector3(sign_id*0.88,0.856,-2.279),Vector3(0.043,0.446,0.64),c)
		g.box(Vector3(sign_id*0.59,0.248,2.206),Vector3(0.77,0.075,0.33),c,Basis(Vector3.RIGHT,0.18))
		g.box(Vector3(sign_id*0.979,0.219,2.309),Vector3(0.049,0.25,0.576),STRIPE)
		g.box(Vector3(sign_id*0.567,0.421,-0.302),Vector3(0.39,0.351,1.48),c)
		g.box(Vector3(sign_id*0.607,0.414,0.446),Vector3(0.282,0.203,0.051),DARK)
		g.box(Vector3(sign_id*0.76,0.448,-0.284),Vector3(0.027,0.114,1.447),STRIPE)
		g.beam(Vector3(sign_id*0.32,0.869,-0.5),Vector3(sign_id*0.31,0.924,0.14),0.055,DARK)
		g.beam(Vector3(sign_id*0.31,0.924,0.14),Vector3(0,0.929,0.32),0.055,DARK)
		g.box(Vector3(sign_id*0.60,0.219,2.514),Vector3(0.26,0.066,0.083),Detail.LED)
		g.box(Vector3(sign_id*0.71,0.93,-2.49),Vector3(0.21,0.089,0.071),Detail.STOP)
		for axle: float in [-1.57,1.57]:
			var hub := Vector3(sign_id*0.86,0.36,axle)
			for offset: float in [-0.29,0.29]:
				g.beam(hub,Vector3(0.21*sign_id,0.271,axle+offset),0.067,DARK)
			Detail._wheel(g,hub,sign_id,0.36,STRIPE if alloy.a==0 else alloy)
