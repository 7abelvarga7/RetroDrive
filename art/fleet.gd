extends RefCounted
const Language := preload("res://ui/language.gd")

const Modern := preload("res://art/modern.gd")
const Glyphs := preload("res://art/letters.gd")
const Geometry := preload("res://art/geometry.gd")
# Width, length, roof height, maximum speed
static var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles.json"))
static var SPECS: Dictionary = sizes()

static func sizes() -> Dictionary:
	var result := {}
	for name: String in registry:
		result[name] = registry[name]["size"]
	return result

const FINISH := ["eb5340","4e92d0","f6cb4b","40c4a6","b391e7","ff8c5c","fff0ce","2a3450"]
const ENAMEL := ["f64d44","fc844a","ffc135","e5ed67","8dce44","32ab69","14cdc1","5de8ff",
	"1e81dc","425fc8","6651bc","a05ccf","df66be","fc5980","952941","6d442f",
	"fff5dc","d5e0ed","7892af","46526c","272739","14244c","236058","bf854c"]
const INK := Color("222337")
const GLASS := Color("25425c")
const CHROME := Color("e1e7dd")
const TRIM := Color("fff0d0")
const RED := Color("ff353d")
const BLUE := Color("36a6ff")
const GOLD := Color("ffb532")
const PARTS := ["bumper","hood","door_l","door_r"]
var catalog := preload("res://art/catalog.gd").new()
var cache := {}
var material := ShaderMaterial.new()

func _init() -> void:
	material.shader = preload("res://art/toon.gdshader")

func paint(kind: String, index: int) -> Color:
	if index>=64:
		var id := (index-64)%64
		return Color(ENAMEL[id-32]) if id>=32 and id<56 else paint(kind,id%32)
	if index >= 16: return Color(FINISH[index%8])
	if kind in ["patrol4","interceptor"]: return INK
	if kind=="surf": return Color("f8a648")
	if kind=="sunliner": return Color("ef597f")
	if kind == "firetruck": return RED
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
	var alloy := Color.TRANSPARENT
	if index>=128: alloy = Color(FINISH[((index-128)/64)%8])
	if kind=="formula":
		preload("res://art/vortex.gd").build(m,c,alloy)
		cache[key] = m.build(material)
		return cache[key]
	if kind=="metro" and single<0:
		_coach(m,w,l,lost)
		cache[key] = m.build(material)
		return cache[key]
	if registry[kind].has("model"):
		var mesh := catalog.model(registry[kind].model,c,lost,single,kind)
		if mesh.get_surface_count()>0:
			cache[key] = mesh
			return mesh
	var patch := kind == "pickup" and index == 10
	var category: String = registry[kind].type
	var style: int = registry[kind].get("style",0)
	if registry[kind].has("body"):
		Modern.build(m,kind,w,l,h,c,lost,single,alloy)
		cache[key] = m.build(material)
		return cache[key]
	var truck := category == "truck"
	var cab := l*0.18 if truck else (0.1 if kind == "supercar" else -0.1)
	var roof := 1.58 if truck else l*0.54
	if kind in ["suv","compact","limo","offroad","wagon","hatchback"]: roof = l*0.73
	if category=="exotic" or kind in ["supercar","coupe","muscle"]:
		roof = l*(0.48+0.022*(style%4))
		cab = -0.11 if kind=="muscle" else l*(0.013+0.014*(style%3))
	var top := minf(h,2.0)
	var belt := minf(0.94,h*0.56)
	var hood := l*0.5-cab-roof*0.5
	var stripes := category=="exotic" or kind in ["rally","muscle","lowrider","drift","coupe","roadster","hatchback","convertible","wagon"]
	var accent := Color(FINISH[(index+3+style%4)%8])
	if category in ["bike","quad","boat","heli"] or (category == "plane" and kind != "seaplane"):
		_special(m,kind,category,c,w,l,h)
		cache[key] = m.build(material)
		return cache[key]
	if single == -1 and kind == "seaplane":
		_plane(m)
	elif single == -1:
		var sports := category=="exotic" or kind in ["supercar","coupe","roadster","drift","muscle"]
		var tire := 0.412 if truck or kind in ["suv","offroad"] else (0.315 if sports else 0.348)
		_bodywork(m,c,w,l,belt,tire,sports,truck)
		var open := kind in ["roadster","convertible"]
		if open:
			var base := roof*0.5+cab
			m.box(Vector3(0,belt+0.018,cab-0.19),Vector3(w*0.81,0.062,roof*0.75),INK)
			m.box(Vector3(0,(belt+top)/2,base-0.33),Vector3(w*0.807,0.089,Vector2(top-belt,0.66).length()),GLASS,Basis(Vector3.RIGHT,atan2(top-belt,0.66)))
			m.box(Vector3(0,top,base-0.66),Vector3(w*0.83,0.085,0.074),CHROME)
			m.box(Vector3(0,belt+0.085,-l*0.28),Vector3(w*0.77,0.196,0.43),INK)
		else:
			_glasshouse(m,kind,c,w,belt,top,cab,roof,truck,sports)
		for side in [-1.0,1.0]:
			var x: float = side*w
			if open:
				m.box(Vector3(x*0.21,belt+0.141,-0.55),Vector3(0.52,0.41,0.23),Color("cd854f"),Basis(Vector3.RIGHT,-0.18))
				m.beam(Vector3(x*0.423,belt,roof*0.5+cab),Vector3(x*0.401,top,roof*0.5+cab-0.66),0.083,c)
			var mirror_z := cab+roof*0.31
			m.box(Vector3(x*0.493,belt+0.042,mirror_z),Vector3(0.237,0.127,0.16),INK)
			m.box(Vector3(x*0.516,belt+0.058,mirror_z-0.085),Vector3(0.12,0.08,0.024),CHROME)
			m.box(Vector3(x*0.34,belt*0.79,l*0.496),Vector3(0.511,0.26,0.083),INK)
			m.box(Vector3(x*0.34,0.56,-l*0.496),Vector3(0.509,0.275,0.077),INK)
			m.box(Vector3(x*0.34,belt*0.79,l*0.5),Vector3(0.45,0.21,0.08),Color(1,0.94,0.67,0.35))
			m.box(Vector3(x*0.34,0.56,-l*0.5),Vector3(0.48,0.22,0.06),RED)
			for axle in [-1,1]:
				Modern._wheel(m,Vector3(x*0.459,tire,l*0.31*int(axle)),side,tire,alloy if alloy.a>0 else (CHROME if not sports else Color("dba560")))
			if kind == "garbage":
				Modern._wheel(m,Vector3(x*0.459,tire,-l*0.17),side,tire,CHROME)
		m.box(Vector3(0,0.54,l*0.5),Vector3(w*0.39,0.208,0.07),INK)
		for row in 2:
			m.box(Vector3(0,0.50+row*0.079,l*0.5+0.039),Vector3(w*0.35,0.025,0.018),CHROME if not sports else GLASS)
		m.box(Vector3(0,0.54,l*0.5+0.053),Vector3(0.11,0.104,0.018),GOLD)
		m.box(Vector3(0,0.37,-l*0.51),Vector3(w,0.15,0.14),CHROME)
		m.box(Vector3(0,0.54,-l*0.51),Vector3(0.45,0.2,0.08),TRIM)
		if kind in ["pickup","tow"]:
			# A ribbed bed with a rolled lip and recessed tailgate.
			m.box(Vector3(0,belt+0.023,-l*0.231),Vector3(w*0.84,0.06,l*0.478),INK)
			for rib in 7:
				m.box(Vector3((rib-3)*w*0.108,belt+0.068,-l*0.24),Vector3(0.055,0.042,l*0.42),GLASS)
			for x in [-0.45,0.45]:
				m.box(Vector3(x*w,belt+0.09,-l*0.24),Vector3(0.134,0.31,l*0.49),c)
				m.box(Vector3(x*w,belt+0.256,-l*0.24),Vector3(0.151,0.044,l*0.49),c.lightened(0.21))
			m.box(Vector3(0,belt+0.071,-l*0.479),Vector3(w*0.919,0.37,0.143),c)
			m.box(Vector3(0,belt+0.089,-l*0.494),Vector3(w*0.64,0.182,0.031),c.darkened(0.16))
			m.box(Vector3(0,belt+0.119,-l*0.501),Vector3(0.343,0.072,0.047),CHROME)
			if kind == "tow":
				m.beam(Vector3(0,1,-0.4),Vector3(0,2.3,-3),0.26,INK)
				m.beam(Vector3(0,2.3,-3),Vector3(0,1.5,-3),0.09,CHROME)
		elif truck:
			m.box(Vector3(0,(h+belt)/2,-0.235*l),Vector3(w,h-belt,l*0.53),c)
			if kind=="van":
				# A panel van has pressed side panels and split rear doors.
				for side: float in [-1,1]:
					m.box(Vector3(side*w*0.5,1.57,-0.25*l),Vector3(0.04,0.82,l*0.38),c.darkened(0.12))
					m.box(Vector3(side*w*0.24,1.61,-l*0.503),Vector3(w*0.39,0.64,0.06),GLASS)
					m.box(Vector3(side*w*0.505,1.12,-0.25*l),Vector3(0.053,0.12,l*0.46),TRIM)
					m.box(Vector3(side*w*0.515,1.43,-0.103*l),Vector3(0.054,0.204,0.07),CHROME)
					m.box(Vector3(side*w*0.11,1.061,-l*0.507),Vector3(0.235,0.083,0.095),INK)
				m.box(Vector3(0,1.44,-l*0.507),Vector3(0.05,1.54,0.05),INK)
				m.box(Vector3(0,h+0.025,-l*0.232),Vector3(w*0.98,0.089,l*0.526),c.lightened(0.11),Basis.IDENTITY,Vector2(0.96,0.97))
				for channel in 5:
					m.box(Vector3(w*(channel-2)*0.147,h+0.073,-l*0.23),Vector3(0.069,0.043,l*0.419),c.darkened(0.08))
			elif kind in ["ambulance","icecream"]:
				m.box(Vector3(0,1.24,-0.235*l),Vector3(w+0.04,0.32,l*0.54),RED if kind=="ambulance" else BLUE)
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
			for side: float in [-1,1]:
				m.box(Vector3(side*w*0.25,1.62,-l*0.504),Vector3(w*0.415,1.81,0.066),CHROME)
				m.box(Vector3(side*w*0.25,1.89,-l*0.511),Vector3(w*0.36,0.64,0.065),GLASS)
				m.box(Vector3(side*w*0.409,h-0.15,-l*0.505),Vector3(w*0.14,0.118,0.071),RED)
		if kind == "cruiser":
			_livery(m,w*0.49+0.05,0.67,cab,"POLICE",0.034,INK)
		if kind == "taxi":
			m.box(Vector3(0,h+0.15,0),Vector3(0.78,0.28,0.4),TRIM)
			for side: float in [-1,1]:
				for i in 9:
					m.box(Vector3(w*side*0.491+side*0.049,0.583+0.127*(i%2),i*0.144-0.66),Vector3(0.037,0.137,0.145),INK)
		if kind == "offroad":
			m.box(Vector3(0,1,-l/2),Vector3(0.85,0.85,0.32),INK)
		if stripes:
			for side in [-1,1]:
				m.box(Vector3(side*w*0.49,0.4,0),Vector3(0.1,0.1+style*0.017,l*0.8),accent)
			if style%3 != 0 and kind not in ["wagon","hatchback"]:
				var wing := maxf(belt+0.211,top*0.78)
				for post: float in [-1,1]:
					m.box(Vector3(w*post*0.314,(wing+belt)*0.5,-l*0.44),Vector3(0.071,wing-belt+0.05,0.141),INK)
				m.box(Vector3(0,wing,-l*0.44),Vector3(w,0.091,0.261),INK)
				m.box(Vector3(0,wing+0.044,-l*0.46),Vector3(w*0.95,0.035,0.057),accent)
			if category == "exotic":
				for j in 4:
					m.box(Vector3(0,belt+0.11,-l*0.43+j*0.17),Vector3(w*0.67,0.06,0.09),INK)
		if kind == "firetruck":
			m.box(Vector3(0,h+0.12,-0.9),Vector3(0.9,0.36,2),TRIM)
			m.box(Vector3(0,h+0.36,0.6),Vector3(0.38,0.38,2.6),BLUE)
		if kind == "news":
			m.box(Vector3(0,h+0.63,0),Vector3(1.45,1.22,0.2),TRIM,Basis(Vector3.RIGHT,-0.7))
		if kind in ["armored","trailer","tanker","semi","bus","delivery"]:
			for i in 5:
				m.box(Vector3(0,h*0.68,-l*0.45+i*0.64),Vector3(w+0.12,0.68,0.35),GLASS if kind=="bus" else INK)
			if kind == "tanker":
				m.box(Vector3(0,h,-1),Vector3(1.9,0.7,3.3),GOLD,Basis.IDENTITY,Vector2(0.6,1))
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
				1:
					var middle := (l-hood)*0.5
					m.box(Vector3(0,belt+0.05,middle),Vector3(w*0.903,0.1,hood),c.lightened(0.1),Basis.IDENTITY,Vector2(0.914,0.987))
					if stripes:
						for side: float in [-1,1]:
							m.box(Vector3(side*(0.15+0.03*style),belt+0.108,middle),Vector3(0.1+style*0.015,0.024,hood*0.975),accent)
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

# Sculpt the classic fleet around the original axle and lamp coordinates.
# All the trim shares the body's single surface and damage stays detachable.
static func _bodywork(m: Geometry,c: Color,w: float,l: float,belt: float,tire: float,sports: bool,truck: bool) -> void:
	var rings := []
	var sill := 0.24 if truck else (0.124 if sports else 0.186)
	var edge := c.lightened(0.12)
	for section in [[-0.5,0.446],[-0.434,0.482],[-0.309,0.499],[-0.155,0.471],
			[0.151,0.471],[0.31,0.498],[0.421,0.477],[0.5,0.414 if sports else 0.448]]:
		var x: float = w*section[1]
		var z: float = l*section[0]
		var crown := belt+(0.038 if absf(absf(section[0])-0.31)<0.006 else 0.0)
		rings.append(PackedVector3Array([
			Vector3(-x*0.89,sill,z),Vector3(x*0.89,sill,z),Vector3(x,sill+0.138,z),
			Vector3(x,crown-0.112,z),Vector3(x*0.884,crown,z),Vector3(x*0.66,belt+0.019,z),
			Vector3(-x*0.66,belt+0.019,z),Vector3(-x*0.884,crown,z),Vector3(-x,crown-0.112,z),Vector3(-x,sill+0.138,z)]))
	m.loft(rings,[INK,c.darkened(0.23),c,edge,c,c,c,edge,c,c.darkened(0.23)])
	for side: float in [-1,1]:
		m.box(Vector3(side*w*0.482,sill+0.107,0),Vector3(0.105,0.089,l*0.4),INK)
		# Shallow wheel surrounds trace the shoulders without widening the tires.
		for axle: float in [-1,1]:
			var hub := Vector3(w*side*0.489,tire,l*0.31*axle)
			for i in 6:
				var a := PI*i/6.0
				var b := PI*(i+1)/6.0
				m.beam(hub+Vector3(0,sin(a),cos(a))*(tire+0.031),hub+Vector3(0,sin(b),cos(b))*(tire+0.031),0.068,INK if truck else edge)

static func _glasshouse(m: Geometry,kind: String,c: Color,w: float,belt: float,top: float,cab: float,roof: float,truck: bool,sports: bool) -> void:
	var length := roof*(0.924 if truck else (0.595 if sports else 0.736))
	var width := w*(0.843 if truck else (0.745 if sports else 0.803))
	var rise := top-belt
	var cap := TRIM if kind=="cruiser" else (INK if kind in ["muscle","limo"] else c)
	m.box(Vector3(0,belt+rise*0.5,cab),Vector3(w*0.922,rise,roof),GLASS,Basis.IDENTITY,Vector2(width/(w*0.922),length/roof))
	m.box(Vector3(0,top,cab),Vector3(width+0.07,0.098,length+0.062),cap,Basis.IDENTITY,Vector2(0.924,0.962))
	# A band of pale glass follows the rake of the windshield.
	var rake := (roof-length)*0.5
	var slope := Vector2(rise,rake)
	m.box(Vector3(0,belt+rise*0.81,cab+roof*0.5-rake*0.81+0.009),Vector3(width*0.98,slope.length()*0.165,0.022),Color("36556b"),Basis(Vector3.RIGHT,-atan2(rake,rise)))
	if kind in ["limo","sedan","coupe","suv"]:
		m.box(Vector3(0,top+0.051,cab+length*0.12),Vector3(width*0.71,0.025,length*0.483),Color("28465a"))
	for side: float in [-1,1]:
		for end: float in [-1,1]:
			m.beam(Vector3(side*w*0.462,belt,cab+end*roof*0.5),Vector3(side*width*0.5,top,cab+end*length*0.5),0.086,c)
		m.box(Vector3(side*w*0.46,belt+0.011,cab),Vector3(0.059,0.052,roof),CHROME if not truck else INK)
		if not sports and not truck:
			var pillars := 3 if kind=="limo" else (2 if kind in ["suv","wagon","offroad"] else 1)
			for n in pillars:
				var z := cab+length*((n+1.0)/(pillars+1)-0.5)
				m.beam(Vector3(side*w*0.466,belt,z),Vector3(side*width*0.5,top,z),0.107,INK if pillars>1 else c)
		if kind in ["wagon","suv","offroad"]:
			m.box(Vector3(side*width*0.391,top+0.075,cab),Vector3(0.066,0.095,length*0.91),CHROME)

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

# Positive Z in chassis space is the nose. Lens centres also drive the
# near-field light and beam so a turn cannot separate them from the body.
# Half spacing, height and longitudinal lens face, measured after
# normalization. The bumpers, wing and rear spare are not lamp positions.
const LIGHTS := {
	"formula":[Vector3(0.60,0.22,2.553),Vector3(0.71,0.93,-2.523)],
	"interceptor":[Vector3(0.61,0.58,1.888),Vector3(0.61,0.69,-2.045)],
	"patrol4":[Vector3(0.75,0.84,2.219),Vector3(0.88,0.95,-2.389)],
	"medic":[Vector3(0.79,1.14,3.11),Vector3(0.92,0.85,-3.018)],
	"brush":[Vector3(0.44,0.97,1.86),Vector3(0.50,0.74,-2.205)],
	"parcel":[Vector3(0.78,0.94,2.625),Vector3(0.93,1.36,-2.455)],
	"coral":[Vector3(0.59,0.65,2.06),Vector3(0.64,0.65,-2.055)],
	"bayline":[Vector3(0.57,0.51,2.36),Vector3(0.61,0.55,-2.335)],
	"dune":[Vector3(0.65,0.74,2.476),Vector3(0.73,0.78,-2.236)],
	"sierra":[Vector3(0.67,0.71,2.284),Vector3(0.83,0.89,-2.055)],
	"orbit":[Vector3(0.51,0.50,1.90),Vector3(0.58,0.63,-1.89)],
	"lilac":[Vector3(0.48,0.45,1.61),Vector3(0.51,0.58,-1.58)],
	"pearl":[Vector3(0.66,0.76,2.405),Vector3(0.78,0.58,-2.41)],
	"arrow":[Vector3(0.61,0.61,1.999),Vector3(0.65,0.64,-2.241)],
	"sable":[Vector3(0.66,0.55,3.115),Vector3(0.69,0.61,-3.115)],
	"breeze":[Vector3(0.28,0.47,1.38),Vector3(0.33,0.41,-1.21)],
	"lagoon":[Vector3(0,1.06,0.821),Vector3(0,0.58,-1.005)],
	"rio":[Vector3(0,0.98,0.815),Vector3(0,0.96,-1.027)],
	"monster":[Vector3(0.84,1.43,2.58),Vector3(0.84,1.43,-2.58)],
	"buggy":[Vector3(0.52,0.81,1.54),Vector3(0.52,0.81,-1.54)],
	"metro":[Vector3(0.79,0.78,4.44),Vector3(0.96,0.94,-4.44)]
}

static func lens(kind: String,rear := false) -> Vector3:
	if kind=="sunliner": kind = "coral"
	if kind=="surf": kind = "dune"
	if LIGHTS.has(kind): return LIGHTS[kind][int(rear)]
	var s: Array = SPECS[kind]
	var l: float = s[1]
	var w: float = s[0]
	var h: float = s[2]
	if registry[kind].type in ["bike","quad"]:
		if rear: return Vector3(0,0.69,-l*0.428-0.043)
		return Vector3(0 if registry[kind].type=="bike" else w*0.19,0.764,l*0.42+0.09)
	if Modern.SHAPE.has(kind):
		var belt := h*(0.665 if kind in ["talon","altair","vela"] else 0.606)
		if rear: return Vector3(w*0.28,belt*0.74,-l*0.502-0.04)
		return Vector3(w*0.3175,belt*Modern.SHAPE[kind][5]-0.028,l*0.48)
	if rear: return Vector3(w*0.34,0.56,-l*0.5-0.031)
	return Vector3(w*0.34,minf(0.94,h*0.56)*0.79,l*0.5+0.041)

static func beacon_mount(kind: String) -> Vector3:
	match kind:
		"interceptor": return Vector3(0.30,1.60,-0.31)
		"patrol4": return Vector3(0.41,2.36,-0.30)
		"medic": return Vector3(0.45,2.55,1.76)
		"brush": return Vector3(0.25,2.38,0.30)
		"rescue": return Vector3(0.32,1.70,-1.13)
	var spec: Array = SPECS[kind]
	return Vector3(0.38,minf(2.0,spec[2])+0.15,spec[1]*0.18 if registry[kind].type=="truck" else -0.1)

func _offroad(m: Geometry,kind: String,c: Color,w: float,l: float,h: float) -> void:
	var big := kind=="monster"
	var tire := 0.73 if big else 0.407
	var belt := h*0.579
	var cab := -l*0.061
	var steel := Color("8490a7")
	var lower := belt*0.56
	var lamp := lens(kind)
	m.box(Vector3(0,lower,0),Vector3(w*0.54,0.22,l*0.8),INK)
	m.box(Vector3(0,(lower+belt)*0.5,0),Vector3(w*0.735,belt-lower,l*0.96),c,Basis.IDENTITY,Vector2(0.94,0.96))
	m.box(Vector3(0,belt*1.01,l*0.332),Vector3(w*0.65,0.13,l*0.237),c.lightened(0.1),Basis.IDENTITY,Vector2(0.88,0.87))
	m.box(Vector3(0,belt+(h-belt)*0.46,cab),Vector3(w*0.67,(h-belt)*0.92,l*0.46),GLASS,Basis.IDENTITY,Vector2(0.81,0.65))
	m.box(Vector3(0,h-0.068,cab),Vector3(w*0.58,0.136,l*0.33),c)
	m.box(Vector3(0,belt+0.03,-l*0.369),Vector3(w*0.575,0.08,l*0.144),INK)
	m.box(Vector3(0,lamp.y,l*0.483),Vector3(w*0.38,h*0.128,0.09),INK)
	for n in 4:
		m.box(Vector3((n-1.5)*w*0.087,lamp.y,l*0.492),Vector3(0.058,h*0.106,0.032),steel)
	for axle: float in [-1,1]:
		var z := axle*l*0.33
		m.box(Vector3(0,tire,z),Vector3(w*0.82,0.18,0.25),INK)
		m.box(Vector3(0,lower+0.056,l*0.483*axle),Vector3(w*0.77,0.172,0.16),steel)
		for side: float in [-1,1]:
			var x := side*w
			var p := Vector3(x*0.411,tire,z)
			var start := m.points.size()
			for tread in 12:
				var rot := Basis(Vector3.RIGHT,tread*PI/6)
				m.box(p+rot.y*tire*0.89,Vector3(w*0.176,tire*0.22,tire*0.47),INK,rot)
			m.wheel(start,p,tire)
			Modern._wheel(m,p+Vector3.RIGHT*side*(w*0.088-0.13),side,tire*0.858,CHROME)
			m.beam(p,Vector3(x*0.24,belt*0.93,z*0.6),0.113,steel)
			m.box(Vector3(x*0.34,2.03*tire,z),Vector3(w*0.14,0.13,l*0.29),c.darkened(0.16))
			m.beam(Vector3(x*0.336,belt,cab+axle*l*0.225),Vector3(x*0.265,h-0.09,cab+axle*l*0.14),0.107,c)
			m.box(Vector3(x*0.353,belt+0.092,l*0.11),Vector3(0.212,0.129,0.135),INK)
			var light := Vector3(lamp.x*side,lamp.y,axle*(lamp.z-0.049))
			m.box(light,Vector3(w*0.123,0.15,0.12),TRIM if axle>0 else RED)
			if big: m.box(Vector3(x*0.361,belt*0.866,0.52*axle),Vector3(0.081,0.18,1.04),GOLD)

func _special(m: Geometry,kind: String,category: String,c: Color,w: float,l: float,h: float) -> void:
	match category:
		"bike","quad":
			if kind in ["buggy","monster"]:
				_offroad(m,kind,c,w,l,h)
				return
			var r := 0.36
			m.box(Vector3(0,r*1.65,0),Vector3(w*0.7,r,l*0.85),c)
			m.box(Vector3(0,r*2.3,-0.22),Vector3(w*0.62,r*0.46,l*0.38),INK)
			m.box(Vector3(0,r*2.8,l*0.22),Vector3(w,0.12,0.13),CHROME)
			m.box(Vector3(0,r*2.1,l*0.35),Vector3(w*0.72,r,0.32),c)
			m.box(Vector3(0,r*2.12,l*0.42),Vector3(w*0.45,0.17,0.18),TRIM)
			for axle in [-1,1]:
				for side in ([0] if category=="bike" else [-1,1]):
					var p := Vector3(w*0.42*side,r,l*0.31*axle)
					var start := m.points.size()
					for j in 4:
						m.box(p,Vector3(r*0.78,2*r,r*0.77),INK,Basis(Vector3.RIGHT,j*PI/4))
					m.box(p,Vector3(r*0.86,r,r),CHROME)
					m.wheel(start,p,r)
			for side: float in [-1,1]:
				m.beam(Vector3(side*0.104,r,l*0.31),Vector3(side*0.104,1.04,l*0.211),0.065,CHROME)
				m.box(Vector3(side*w*0.4,1.022,l*0.207),Vector3(0.175,0.089,0.106),INK)
				m.box(Vector3(side*w*0.35,0.39,-l*0.29),Vector3(0.115,0.115,l*0.36),CHROME)
			m.box(Vector3(0,0.69,-l*0.428),Vector3(w*0.46,0.137,0.085),RED)
		"boat":
			var hull := []
			for row in [[-0.50,0.73],[-0.395,0.98],[0.12,1.0],[0.34,0.71],[0.50,0.09]]:
				var x: float = w*0.5*row[1]
				var z: float = l*row[0]
				var bow := maxf(0.0,row[0]-0.1)*0.45
				hull.append(PackedVector3Array([
					Vector3(-x*0.54,-0.45+bow,z),Vector3(x*0.54,-0.45+bow,z),
					Vector3(x,0.48+bow,z),Vector3(x,0.68+bow,z),
					Vector3(-x,0.68+bow,z),Vector3(-x,0.48+bow,z)]))
			m.loft(hull,[INK,c,TRIM,c,TRIM,c])
			if kind=="jetski":
				m.box(Vector3(0,0.79,-0.31),Vector3(w*0.6,0.26,l*0.58),INK,Basis.IDENTITY,Vector2(0.77,0.85))
				m.box(Vector3(0,0.845,0.46),Vector3(0.64,0.33,0.72),c,Basis(Vector3.RIGHT,0.24),Vector2(0.8,0.68))
				m.box(Vector3(0,1.09,0.24),Vector3(0.86,0.091,0.105),INK)
			else:
				m.box(Vector3(0,1,0),Vector3(w*0.73,h*0.55,l*0.45),GLASS,Basis.IDENTITY,Vector2(0.81,0.64))
				for side in [-1,1]:
					m.beam(Vector3(side*w*0.45,0.76,l*0.07),Vector3(side*w*0.29,0.86,l*0.34),0.09,CHROME)
					m.box(Vector3(side*w*0.26,0.73,-l*0.34),Vector3(w*0.36,0.2,l*0.12),TRIM)
			if kind in ["coastguard","yacht","submarine"]:
				m.box(Vector3(0,1+h*0.29,0),Vector3(w*0.68,0.23,l*0.35),c)
				m.box(Vector3(0,h,0),Vector3(0.28,1.1,0.28),INK)
			if kind=="airboat":
				for i in 6:
					m.box(Vector3(0,1.8,-2),Vector3(2,0.13,0.2),INK,Basis(Vector3.BACK,i*PI/6))
		"heli","plane":
			m.box(Vector3(0,1.26,0.42),Vector3(w,1.6,l*0.71),c,Basis.IDENTITY,Vector2(0.65,0.84))
			m.box(Vector3(0,1.93,l*0.24),Vector3(w*0.89,1.1,2.4),GLASS,Basis.IDENTITY,Vector2(0.66,0.52))
			m.box(Vector3(0,1.3,-l*0.35),Vector3(0.56,0.57,3.2),c)
			m.box(Vector3(0,1.84,-l*0.49),Vector3(0.18,1.46,1.23),RED)
			for side in [-1,1]:
				m.box(Vector3(0.75*side,0.28,0),Vector3(0.21,0.53,3.5),INK)
			if category=="heli":
				m.box(Vector3(0,2.51,0),Vector3(0.28,1.15,0.28),CHROME)
				m.box(Vector3(0,1.76,-l*0.49),Vector3(0.35,0.16,2.4),INK,Basis(Vector3.RIGHT,0.45))
			else:
				for side in [-1,1]:
					var wing := Basis(Vector3.UP,side*(0.61 if kind=="jet" else 0.06))
					m.box(Vector3(side*2.3,1.4,0),Vector3(5.8,0.23,1.6),c,wing)
					if kind=="biplane":
						m.box(Vector3(side*2.3,2.8,0),Vector3(5.8,0.21,1.6),RED,wing)
						m.box(Vector3(side*4,2,0),Vector3(0.12,1.56,0.12),CHROME)
				m.box(Vector3(0,1.46,-l*0.43),Vector3(4,0.16,1),RED)

# Low-floor transit coach. Rounded shoulders, inset glazing, twin-leaf doors,
# destination boards, climate pods and wheel faces bake into one draw.
func _coach(m: Geometry,w: float,l: float,lost: int) -> void:
	var jade := Color("15a5a2")
	var orange := Color("f48b35")
	var ivory := Color("fff0c9")
	var glass := Color("20344f")
	var led := Color(1,0.61,0.13,0.13)
	var sections := []
	for row in [[-0.5,0.90],[-0.475,1.0],[0.451,1.0],[0.493,0.945],[0.5,0.82]]:
		var half: float = w*row[1]*0.5
		var z: float = l*row[0]
		var ring := PackedVector3Array()
		for point in [[-0.94,0.31],[0.94,0.31],[1,0.53],[1,1.17],[1,1.33],[1,2.54],[0.91,2.89],[0.79,3.01],[-0.79,3.01],[-0.91,2.89],[-1,2.54],[-1,1.33],[-1,1.17],[-1,0.53]]:
			ring.append(Vector3(half*point[0],point[1],z))
		sections.append(ring)
	m.loft(sections,[INK,jade,jade,orange,ivory,ivory,TRIM,ivory,TRIM,ivory,ivory,orange,jade,jade])
	for side: float in [-1,1]:
		for index in 8:
			var z := index*0.99-3.44
			var door := side<0 and index in [3,7]
			m.box(Vector3(side*1.26,1.48 if door else 1.99,z),Vector3(0.036,2.02 if door else 1.03,0.908),glass)
			m.box(Vector3(side*1.29,2.35,z),Vector3(0.034,0.13,0.85),Color("487a8c"))
			if door: m.box(Vector3(side*1.293,1.43,z),Vector3(0.045,2.04,0.052),CHROME)
			else: m.box(Vector3(side*1.27,1.65,z),Vector3(0.043,0.07,0.82),Color("375375"))
		for z in [-2.85,2.79]:
			Modern._wheel(m,Vector3(side*1.22,0.45,z),side,0.45,CHROME)
		m.box(Vector3(side*1.22,2.13,4.06),Vector3(0.25,0.35,0.18),INK)
		m.box(Vector3(side*0.79,0.78,4.41),Vector3(0.38,0.21,0.052),Color(1,0.98,0.77,0.14))
		m.box(Vector3(side*0.96,0.94,-4.414),Vector3(0.17,0.62,0.042),Color(1,0.04,0.08,0.47))
	for z in [-2.2,0.54]:
		m.box(Vector3(0,3.035,z),Vector3(1.56,0.16,1.73),CHROME)
		for i in 6: m.box(Vector3(0,3.126,z-0.55+i*0.22),Vector3(1.23,0.032,0.09),GLASS)
	m.box(Vector3(0,1.91,4.42),Vector3(2.1,1.26,0.065),glass)
	m.box(Vector3(0,2.62,4.41),Vector3(1.82,0.34,0.092),INK)
	for i in 10: m.box(Vector3(-0.65+i*0.14,2.62,4.47),Vector3(0.085,0.17 if i%3 else 0.104,0.052),led)
	m.box(Vector3(0,1.93,-4.415),Vector3(1.93,0.93,0.07),GLASS)
	for i in 5: m.box(Vector3(0,0.62+0.108*i,-4.42),Vector3(1.36,0.065,0.084),INK)
	if lost==0: m.box(Vector3(0,0.39,4.4),Vector3(w*0.91,0.23,0.2),CHROME)
