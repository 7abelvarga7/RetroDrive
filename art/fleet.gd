extends RefCounted
const Language := preload("res://ui/language.gd")

const Glyphs := preload("res://art/letters.gd")
const Geometry := preload("res://art/geometry.gd")
# Width, length, roof height, maximum speed
const SPECS := {
	"pickup":[2.06,4.9,1.78,25.0], "compact":[1.7,3.4,1.48,21.0],
	"sedan":[1.9,4.35,1.52,23.0], "taxi":[1.9,4.6,1.56,23.0],
	"suv":[2.0,4.75,1.9,24.0], "van":[2.1,5.3,2.3,19.0],
	"offroad":[2.1,4.0,1.96,22.0], "ambulance":[2.25,5.7,2.65,21.0],
	"icecream":[2.16,5.0,2.55,19.0], "tow":[2.18,5.65,2.0,20.0],
	"garbage":[2.4,6.5,2.95,16.0], "limo":[2.02,6.8,1.53,22.0],
	"supercar":[2.0,4.55,1.19,34.0], "cruiser":[2.0,4.8,1.49,29.0],
	"swat":[2.4,5.8,2.5,23.0], "seaplane":[1.54,7.8,2.48,32.0]
}
const FINISH := ["eb5340","4e92d0","f6cb4b","40c4a6","b391e7","ff8c5c","fff0ce","2a3450"]
const INK := Color("222337")
const GLASS := Color("25425c")
const CHROME := Color("e1e7dd")
const TRIM := Color("fff0d0")
const RED := Color("ff353d")
const BLUE := Color("36a6ff")
const GOLD := Color("ffb532")
const PARTS := ["bumper","hood","door_l","door_r"]
var cache := {}
var material := ShaderMaterial.new()

func _init() -> void:
	material.shader = preload("res://art/toon.gdshader")

func paint(kind: String, index: int) -> Color:
	if kind in ["swat","limo","cruiser"]:
		return INK
	if kind in ["ambulance","icecream","seaplane"]:
		return TRIM
	if kind in ["taxi","tow"]:
		return GOLD
	if kind == "garbage":
		return Color("379677")
	return Color(FINISH[index%8])

func model(kind: String, index: int, lost := 0, single := -1) -> ArrayMesh:
	var language := Language.selected if kind in ["swat","cruiser"] else 0
	var key := "%s/%d/%d/%d/%d" % [kind,index,lost,single,language]
	if cache.has(key):
		return cache[key]
	var m := Geometry.new()
	var s: Array = SPECS[kind]
	var w: float = s[0]
	var l: float = s[1]
	var h: float = s[2]
	var c := paint(kind,index)
	var patch := kind == "pickup" and index == 10
	var truck := kind in ["pickup","garbage","tow","van","icecream","ambulance","swat"]
	var cab := l*0.18 if truck else (0.1 if kind == "supercar" else -0.1)
	var roof := 1.58 if truck else l*(0.73 if kind in ["suv","compact","limo","offroad"] else 0.54)
	var top := minf(h,2.0)
	var belt := minf(0.94,h*0.56)
	var hood := l*0.5-cab-roof*0.5
	if single == -1 and kind == "seaplane":
		_plane(m)
	elif single == -1:
		m.box(Vector3(0,0.38,0),Vector3(w*0.96,0.34,l),c)
		m.box(Vector3(0,(belt+0.48)/2,0),Vector3(w*0.96,belt-0.48,l*0.97),c)
		m.box(Vector3(0,(top+belt)/2,cab),Vector3(w*0.94,top-belt,roof),GLASS,Basis.IDENTITY,Vector2(0.84,0.73 if not truck else 0.94))
		m.box(Vector3(0,top,cab),Vector3(w*0.84,0.1,roof*(0.97 if truck else 0.76)),TRIM if kind == "cruiser" else c)
		for side in [-1.0,1.0]:
			var x: float = side*w
			m.box(Vector3(x*0.42,(top+belt)/2,cab),Vector3(0.13,top-belt,0.12),c)
			m.box(Vector3(x*0.51,belt,cab+0.53),Vector3(0.22,0.16,0.16),INK)
			m.box(Vector3(x*0.34,belt*0.79,l*0.5),Vector3(0.45,0.21,0.08),Color(1,0.94,0.67,0.35))
			m.box(Vector3(x*0.34,0.56,-l*0.5),Vector3(0.48,0.22,0.06),RED)
			for axle in [-1,1]:
				_wheel(m,Vector3(x*0.464,0.34,l*0.31*int(axle)),side)
			if kind == "garbage":
				_wheel(m,Vector3(x*0.464,0.34,-l*0.17),side)
		m.box(Vector3(0,0.57,l*0.5),Vector3(w*0.41,0.18,0.07),INK)
		m.box(Vector3(0,0.37,-l*0.51),Vector3(w,0.15,0.14),CHROME)
		m.box(Vector3(0,0.54,-l*0.51),Vector3(0.45,0.2,0.08),TRIM)
		if kind in ["pickup","tow"]:
			m.box(Vector3(0,belt,-l*0.26),Vector3(w*0.85,0.05,l*0.4),INK)
			for x in [-0.46,0.46]:
				m.box(Vector3(x*w,1,-l*0.26),Vector3(0.13,0.28,l*0.44),c)
			if kind == "tow":
				m.beam(Vector3(0,1,-0.4),Vector3(0,2.3,-3),0.26,INK)
				m.beam(Vector3(0,2.3,-3),Vector3(0,1.5,-3),0.09,CHROME)
		elif truck:
			m.box(Vector3(0,(h+belt)/2,-0.235*l),Vector3(w,h-belt,l*0.53),c)
			var stripe := RED if kind == "ambulance" else (BLUE if kind == "icecream" else CHROME)
			m.box(Vector3(0,1.24,-0.235*l),Vector3(w+0.04,0.32,l*0.54),stripe)
			if kind == "icecream":
				m.box(Vector3(0,h+0.24,-1),Vector3(0.44,0.64,0.44),GOLD,Basis.IDENTITY,Vector2(1.7,1.7))
				m.box(Vector3(0,h+0.69,-1),Vector3(0.8,0.5,0.8),Color("ff82ab"),Basis.IDENTITY,Vector2(0.6,0.6))
			if kind == "garbage":
				for i in 5:
					m.box(Vector3(0,1.9,-0.5-i*0.6),Vector3(w+0.07,2.1,0.1),c.darkened(0.25))
		if kind in ["cruiser","ambulance","swat","tow"]:
			m.box(Vector3(-0.38,top+0.15,cab),Vector3(0.7,0.22,0.27),RED)
			m.box(Vector3(0.38,top+0.15,cab),Vector3(0.7,0.22,0.27),BLUE if kind != "tow" else GOLD)
		if kind == "swat":
			_livery(m,w*0.5+0.03,1.69,-l*0.24,"SWAT",0.087,TRIM)
		if kind == "ambulance":
			m.box(Vector3(0,1.89,-l*0.22),Vector3(w+0.04,0.82,0.26),RED)
			m.box(Vector3(0,1.89,-l*0.22),Vector3(w+0.05,0.26,0.82),RED)
		if kind == "cruiser":
			_livery(m,w*0.49+0.05,0.67,cab,"POLICE",0.034,INK)
		if kind == "taxi":
			m.box(Vector3(0,h+0.15,0),Vector3(0.78,0.28,0.4),TRIM)
			for i in 12:
				m.box(Vector3(0,0.65+0.11*(i%2),i*0.29-1.6),Vector3(w,0.12,0.15),INK)
		if kind == "offroad":
			m.box(Vector3(0,1,-l/2),Vector3(0.85,0.85,0.32),INK)
		if kind == "supercar":
			m.box(Vector3(0,0.93,-1.92),Vector3(1.98,0.1,0.32),INK)
			for x in [-0.7,0.7]:
				m.box(Vector3(x,0.8,-1.92),Vector3(0.1,0.24,0.15),c)
	if kind != "seaplane":
		for part in PARTS.size():
			if (single < 0 and part < lost) or (single >= 0 and single != part):
				continue
			match part:
				0: m.box(Vector3(0,0.34,l*0.505),Vector3(w,0.2,0.16),CHROME)
				1: m.box(Vector3(0,belt+0.05,l*0.5-hood*0.5),Vector3(w*0.92,0.1,hood),c.lightened(0.1))
				_:
					var x := w*(0.49 if part == 2 else -0.49)
					var paint_door := TRIM if kind == "cruiser" else c
					if patch and part == 3:
						paint_door = Color("2383ec")
					m.box(Vector3(x,0.68,cab),Vector3(0.09,0.53,1.26),paint_door)
					m.box(Vector3(x*1.05,0.82,cab-0.4),Vector3(0.09,0.07,0.24),CHROME)
	cache[key] = m.build(material)
	return cache[key]

func _livery(m: Geometry,x: float,y: float,z: float,title: String,px: float,col: Color) -> void:
	title = Language.get_text(title)
	if Language.selected == 1:
		px *= 0.56
	for i in title.length():
		for j in 5:
			var bits := Glyphs.display_column(title[i],j)
			for k in 10:
				if bits & (1<<k):
					for side in [-1.0,1.0]:
						var offset: float = (i*6+j-title.length()*3+1)*px*side
						var p := Vector3(side*x,y+(6-k)*px,z-offset)
						var a := Vector3(0,0,px*side*0.51)
						var b := Vector3.UP*px*0.51
						m.face(p+a-b,p-a-b,p-a+b,p+a+b,col)

func _wheel(m: Geometry, center: Vector3, side: float) -> void:
	for i in 4:
		m.box(center,Vector3(0.29,0.68,0.29),INK,Basis(Vector3.RIGHT,i*PI/4.0))
	m.box(center+Vector3(0.15*side,0,0),Vector3(0.04,0.36,0.36),CHROME)
	m.box(center+Vector3(0.18*side,0,0),Vector3(0.04,0.18,0.18),GLASS)

func _plane(m: Geometry) -> void:
	m.box(Vector3(0,1.37,0),Vector3(1.35,1,7.6),TRIM,Basis.IDENTITY,Vector2(0.73,0.90))
	m.box(Vector3(0,2,1.3),Vector3(1.28,0.86,2.55),GLASS,Basis.IDENTITY,Vector2(0.8,0.7))
	m.box(Vector3(0,2.47,0.66),Vector3(11.4,0.2,1.82),TRIM)
	m.box(Vector3(0,1.75,-3.34),Vector3(4,0.16,1),RED)
	m.box(Vector3(0,2.1,-3.36),Vector3(0.18,1.84,1.32),RED,Basis.IDENTITY,Vector2(1,0.45))
	m.box(Vector3(0,1.4,3.65),Vector3(1.14,0.94,0.55),RED)
	m.box(Vector3(0,1.4,4),Vector3(2.56,0.12,0.12),INK)
	for side in [-1.0,1.0]:
		m.box(Vector3(side*5.19,2.48,0.66),Vector3(0.85,0.22,1.84),RED)
		m.box(Vector3(side*1.1,0.24,0.6),Vector3(0.51,0.42,5.34),RED)
		m.beam(Vector3(0,1.15,0),Vector3(side*1.1,0.33,0.5),0.18,INK)
		m.beam(Vector3(0,1.15,0),Vector3(side*3.7,2.42,0.8),0.12,INK)
