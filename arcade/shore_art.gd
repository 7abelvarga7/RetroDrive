extends RefCounted
const Catalog := preload("res://arcade/shore_catalog.gd")
const Shore := preload("res://simulation/afterburn/shore.gd")
const Kit := preload("res://arcade/workshop.gd")
const Riders := preload("res://arcade/riders.gd")
const Geo := Kit.Geo

static func model(fleet: RefCounted,mat: Material,setup: Shore,manta: Color) -> ArrayMesh:
	var data := setup.values
	var index: int = data[Shore.CAR]
	var spec := setup.spec
	var primary := setup.color(Shore.COLOR,manta if index==0 else Color(spec[Catalog.PAINT]))
	var accent := setup.color(Shore.ACCENT,Color(spec[Catalog.TRIM]))
	var rim := setup.color(Shore.RIM,Color("d4d7e4"))
	if index==0: return Kit.manta(mat,primary)
	if index<3:
		var finish := 3
		var distance := INF
		if data[Shore.COLOR]:
			for i in fleet.ENAMEL.size():
				var p := Color(fleet.ENAMEL[i])
				var diff := Vector3(primary.r-p.r,primary.g-p.g,primary.b-p.b).length_squared()
				if diff<distance:
					distance = diff
					finish = 96+i
		return fleet.model("talon" if index==1 else "pickup",finish)
	var g := Geo.new()
	if Catalog.small(index):
		var pet: Array = Catalog.RIDERS[data[Shore.PET]]
		var fur := setup.color(Shore.FUR,Color(pet[2]))
		Riders.new().build(g,spec[Catalog.ID],primary,accent,pet[0],fur)
		for end: int in [-1,1]:
			var axle := Vector3(0,0.245,0.815*end)
			g.box(axle,Vector3(1.47,0.089,0.14),Kit.INK)
			for side: int in [-1,1]:
				Kit.Modern._wheel(g,axle+Vector3.RIGHT*side*0.71,side,0.245,rim)
				g.box(Vector3(side*0.38,0.31,end*1.12),Vector3(0.17,0.065,0.086),Kit.lit(Kit.ICE if end>0 else Kit.ROSE))
	else:
		_coachwork(g,spec,primary,accent,rim,Catalog.hull(index)==2)
	return g.build(mat)

static func _coachwork(g: Geo,spec: Array,c: Color,trim: Color,rim: Color,heavy: bool) -> void:
	var id: String = spec[Catalog.ID]
	var stations: Array = Catalog.BODIES[id]
	var roof: Array = Catalog.TOPS[id]
	var half := 2.32 if heavy else 2.23
	var scale_z: float = 2*half/(stations[-1][0]-stations[0][0])
	var centre: float = (stations[-1][0]+stations[0][0])*0.5
	var scale_x := 0.0
	for station: Array in stations: scale_x = maxf(scale_x,station[1])
	scale_x = (1.01 if heavy else 0.96)/scale_x
	var floor_y := 0.60 if heavy else 0.48
	var scale_y := 0.0
	for station: Array in roof: scale_y = maxf(scale_y,station[3])
	scale_y = (1.19 if heavy else 0.85)/scale_y
	var glass := Color(spec[Catalog.GLASS])
	var dark := c.darkened(0.29)
	var belt := c.lightened(0.12)
	for top: bool in [false,true]:
		var cuts := []
		var rows := roof if top else stations
		for i in range(rows.size()-1,-1,-1):
			var row: Array = rows[i]
			var z: float = (centre-row[0])*scale_z
			var w: float = row[1]*scale_x
			var lo: float = floor_y+row[2]*scale_y
			var hi: float = floor_y+row[3]*scale_y
			var mid := lerpf(lo,hi,0.76)
			var crown := w*(0.78 if top else 0.88)
			cuts.append(PackedVector3Array([Vector3(-w,lo,z),Vector3(w,lo,z),Vector3(w,mid,z),
				Vector3(crown,hi,z),Vector3(-crown,hi,z),Vector3(-w,mid,z)]))
		g.loft(cuts,[glass,glass,glass.lightened(0.09),c,glass.lightened(0.09),glass] if top else [dark,c,belt,c,belt,c])
	# Axles and rim weights use the shared wheel shader and per-axle slip.
	var radius := 0.405 if heavy else 0.342
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var hub := Vector3(side*(0.94 if heavy else 0.90),radius,end*half*0.625)
			Kit.Modern._wheel(g,hub,side,radius,rim)
			g.box(Vector3(side*0.63,floor_y+0.086,end*(half+0.012)),Vector3(0.37,0.123,0.055),Kit.lit(Kit.ICE if end>0 else Kit.ROSE))
		g.box(Vector3(side*0.952,floor_y-0.09,0),Vector3(0.077,0.126,1.92),trim)
		g.box(Vector3(side*0.95,floor_y+0.36,0.52),Vector3(0.22,0.094,0.18),dark)
		# Window pillars follow each glasshouse's actual widest section.
		for i in range(1,roof.size()-1):
			var r: Array = roof[i]
			var z: float = (centre-r[0])*scale_z
			g.beam(Vector3(side*r[1]*scale_x,floor_y+r[2]*scale_y,z),Vector3(side*r[1]*scale_x*0.8,floor_y+r[3]*scale_y,z),0.065,c)
		if spec[Catalog.WING]:
			g.box(Vector3(side*0.63,floor_y+0.45,-1.89),Vector3(0.075,0.49,0.16),Kit.INK)
	if spec[Catalog.WING]: g.box(Vector3(0,floor_y+0.70,-1.89),Vector3(1.95,0.086,0.35),trim)
	if id in ["rally","jeep","suv","van"]:
		for side: int in [-1,1]:
			g.box(Vector3(0.50*side,floor_y+(1.21 if heavy else 0.86),-0.24),Vector3(0.084,0.085,1.38),trim)
	g.box(Vector3(0,floor_y,half+0.014),Vector3(0.73,0.155,0.053),Kit.INK)
	g.box(Vector3(0,floor_y-0.106,-half-0.01),Vector3(0.51,0.15,0.043),trim)
