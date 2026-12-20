extends RefCounted

# Source units vary from centimetres to whole city blocks. Asset transforms are
# applied once, before batching. The simulation's car nose is +Z, the library's -Z.
static var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/asset_catalog.json"))
# Only the fixed world landmarks use this cache. Raw geometry is shared
# across scene reloads. Lighting and shader parameters belong to each scene.
static var _landmarks := {}
var materials := {}
var lighting := Vector3.INF
var lit_materials := 0
var wardrobe := {}
var models := {}
var surfaces := {}

func available(id: String) -> bool:
	return entries.has(id) and ResourceLoader.exists("res://"+entries[id][0])

func ink(texture: Texture2D, dye := Color.WHITE) -> ShaderMaterial:
	var key := [texture,dye]
	if not materials.has(key):
		var shader := ShaderMaterial.new()
		shader.shader = preload("res://art/toon.gdshader")
		shader.set_shader_parameter("textured",texture!=null)
		if texture: shader.set_shader_parameter("paint_map",texture)
		shader.set_shader_parameter("dye",dye)
		materials[key] = shader
	return materials[key]

func daylight(night: float,sunset: float,clock: float,storm: float) -> void:
	# Only wet pavement uses the animated clock. Keep newly streamed
	# materials synchronized even when the sun and weather are stationary.
	var current := Vector3(night,sunset,storm)
	var fresh := lit_materials!=materials.size()
	var animate := storm>0.02
	if not fresh and current==lighting and not animate: return
	var darkness := fresh or current.x!=lighting.x
	var horizon := fresh or current.y!=lighting.y
	var weather := fresh or current.z!=lighting.z
	for mat: ShaderMaterial in materials.values():
		if darkness: mat.set_shader_parameter("night",night)
		if horizon: mat.set_shader_parameter("sunset",sunset)
		if weather: mat.set_shader_parameter("storm",storm)
		if animate: mat.set_shader_parameter("clock",clock)
	lighting = current
	lit_materials = materials.size()

class Batch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var axles := PackedVector2Array()
	var indices := PackedInt32Array()

	func add(a: Array,xf: Transform3D,color: Color,hub := Vector4.ZERO) -> void:
		var offset := vertices.size()
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normal_basis := xf.basis.inverse().transposed()
		vertices.append_array(xf*verts)
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		var tint: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		if a[Mesh.ARRAY_TEX_UV]!=null: uv.append_array(a[Mesh.ARRAY_TEX_UV])
		else: uv.resize(vertices.size())
		for i in verts.size():
			normals.append((normal_basis*n[i]).normalized() if not n.is_empty() else Vector3.UP)
			var shade := color
			if not tint.is_empty():
				shade *= tint[i]
				shade.a = color.a
			colors.append(shade)
		if hub.w>0:
			axles.resize(vertices.size())
			for i in range(offset,vertices.size()):
				uv[i] = Vector2(hub.x,hub.y)
				axles[i] = Vector2(hub.z,hub.w)
		var start := indices.size()
		if a[Mesh.ARRAY_INDEX]==null:
			for i in verts.size(): indices.append(offset+i)
		else:
			for i: int in a[Mesh.ARRAY_INDEX]: indices.append(offset+i)
		if xf.basis.determinant()<0:
			for i in range(start,indices.size(),3):
				var tmp := indices[i]
				indices[i] = indices[i+1]
				indices[i+1] = tmp

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vertices
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_TEX_UV] = uv
		if not axles.is_empty():
			axles.resize(vertices.size())
			a[Mesh.ARRAY_TEX_UV2] = axles
		a[Mesh.ARRAY_INDEX] = indices
		return a

func _read(id: String) -> Array:
	if surfaces.has(id): return surfaces[id]
	var spec: Array = entries[id]
	var root: Node = (load("res://"+spec[0]) as PackedScene).instantiate()
	var units: Variant = spec[1]
	var scale := Vector3(units[0],units[1],units[2]) if units is Array else Vector3.ONE*float(units)
	var axis := Basis(Vector3.UP,deg_to_rad(spec[2])).scaled(scale)
	var bounds := AABB()
	var parts := []
	for piece: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		var mesh := piece.mesh
		if not mesh: continue
		var xf := piece.transform
		var parent := piece.get_parent()
		var label := str(piece.name)
		while parent is Node3D:
			xf = parent.transform*xf
			label += "/"+str(parent.name)
			parent = parent.get_parent()
		# The display limo ships with a separate red carpet and two edge strips.
		# Exclude the entire display before computing the vehicle pivot.
		if id=="stretch-limousine" and "redcarpet" in label.to_lower():
			piece.mesh = null
			continue
		xf = Transform3D(axis,Vector3.ZERO)*xf
		for i in mesh.get_surface_count():
			var mat := piece.get_active_material(i) as BaseMaterial3D
			var a := mesh.surface_get_arrays(i)
			# A rotated local AABB can exaggerate the base of an angled prop.
			var vertices: PackedVector3Array = xf*a[Mesh.ARRAY_VERTEX]
			if parts.is_empty(): bounds = AABB(vertices[0],Vector3.ZERO)
			for p in vertices: bounds = bounds.expand(p)
			parts.append([xf,a,mat,label.to_lower()])
		piece.mesh = null
	root.free()
	var pivot := bounds.get_center()
	pivot.y = bounds.position.y
	for part: Array in parts: part[0].origin -= pivot
	if "/vehicles/" in spec[0]: surfaces[id] = parts
	return parts

# Collect in normalized car space so the hub, tyre and cap of each
# untextured donor rotate around the same point, including tandem axles.
func _hubs(parts: Array) -> Dictionary:
	var bounds := {}
	for part: Array in parts:
		var name: String = part[3].get_slice("/",0)
		if not name.begins_with("wheel_"): continue
		var key := name.get_slice("_",1)
		var xf: Transform3D = part[0]
		var verts: PackedVector3Array = xf*part[1][Mesh.ARRAY_VERTEX]
		var box: AABB = bounds.get(key,AABB(verts[0],Vector3.ZERO))
		for p in verts: box = box.expand(p)
		bounds[key] = box
	var hubs := {}
	for key: String in bounds:
		var box: AABB = bounds[key]
		var p := box.get_center()
		hubs[key] = Vector4(-p.x,p.y,-p.z,box.size.y*0.5)
	return hubs

func landmark(id: String) -> ArrayMesh:
	if models.has(id): return models[id]
	if not _landmarks.has(id):
		_landmarks[id] = _geometry(id,Color.WHITE,0,-1,"")
	models[id] = _assemble(_landmarks[id])
	return models[id]

func _assemble(groups: Dictionary) -> ArrayMesh:
	var result := ArrayMesh.new()
	for texture: Variant in groups:
		var a: Array = groups[texture]
		if a[Mesh.ARRAY_TEX_UV2]!=null: result.set_meta("axles",true)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		result.surface_set_material(result.get_surface_count()-1,ink(texture))
	return result

func model(id: String,paint := Color.WHITE,lost := 0,single := -1,trim := "") -> ArrayMesh:
	var car := paint!=Color.WHITE
	if not car and models.has(id): return models[id]
	var mesh := _assemble(_geometry(id,paint,lost,single,trim))
	if not car: models[id] = mesh
	return mesh

func _geometry(id: String,paint: Color,lost: int,single: int,trim: String) -> Dictionary:
	var car := paint!=Color.WHITE
	var batches := {}
	var parts := _read(id)
	var hubs := _hubs(parts) if car else {}
	for part: Array in parts:
		var xf: Transform3D = part[0]
		var mat: BaseMaterial3D = part[2]
		var label: String = part[3]
		var tag := mat.resource_name.to_lower() if mat else ""
		var texture: Texture2D = mat.albedo_texture if mat else null
		var color := mat.albedo_color if mat else Color.WHITE
		color.a = 1
		if car:
			xf = Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*xf
			var panel := -1
			if "bumper" in label and not "rear" in label: panel = 0
			elif "hood" in label or "bonnet" in label: panel = 1
			elif "door" in label: panel = 2 if "_l" in label or "_fl" in label else 3
			if single>=0 and panel!=single: continue
			if single<0 and panel>=0 and panel<lost: continue
			if tag in ["lightred","lightblue"]:
				color.a = 0.38
			elif id in ["low-poly-ambulance","brush-fire-truck","inflatable-rescue-boat"] and tag in ["paintred","paintyellow","paintorange","fire"]:
				color.a = 1.0
			elif "taillight" in label or "tail_light" in label or "brake_light" in label or tag=="fire" or (tag=="paintred" and id in ["pastel-mini-ev","pearl-white-minivan"]):
				color = Color(1,0.09,0.16,0.28)
			elif "headlight" in label or "headlamp" in label or tag in ["headlight","lampglow"]:
				color = Color(1,0.95,0.76,0.16)
			elif "glass" in tag: color = Color("274c68")
			elif tag.begins_with("paint") or tag=="plasticlime" or (tag=="metal" and id=="silver-family-sedan" and not "wheel" in label):
				color = paint.lerp(color,0.15)
		elif "glass" in tag or "window" in tag:
			color = Color(0.43,0.51,0.61,0.61)
		elif "lamp" in tag or "glow" in tag:
			color.a = 0.35
		elif texture: color *= Color("f7f4f2")
		if not batches.has(texture): batches[texture] = Batch.new()
		var hub := Vector4.ZERO
		if car and not texture and label.begins_with("wheel_"):
			hub = hubs.get(label.get_slice("/",0).get_slice("_",1),Vector4.ZERO)
		batches[texture].add(part[1],xf,color,hub)
	if single<0 and trim in ["surf","sunliner","rio","pearl"]:
		var detail := preload("res://art/geometry.gd").new()
		var aqua := Color("2fc5ba")
		var cream := Color("fff2c5")
		var dark := Color("22263e")
		if trim=="rio":
			# A compact headlamp mask and a red lens on the original dirt bike.
			detail.box(Vector3(0,0.98,0.73),Vector3(0.31,0.29,0.12),dark)
			detail.box(Vector3(0,0.98,0.794),Vector3(0.22,0.14,0.04),cream)
			detail.box(Vector3(0,0.96,-0.945),Vector3(0.21,0.12,0.162),Color("ea3948"))
		elif trim=="pearl":
			for side in [-1,1]:
				detail.box(Vector3(side*0.66,0.76,2.33),Vector3(0.41,0.23,0.11),dark)
				detail.box(Vector3(side*0.66,0.76,2.38),Vector3(0.34,0.17,0.05),cream)
		elif trim=="surf":
			# Two strapped boards, staggered in the bed with kicked-up noses.
			for side: int in [-1,1]:
				var x := 0.31*side
				var z := -1.28+side*0.08
				var tint := aqua if side<0 else Color("ff724a")
				for section in [[-0.91,0.25,0.22,0.07],[-0.66,0.48,0.31,0.025],[-0.02,0.55,1.0,0.0],[0.62,0.44,0.29,0.02],[0.85,0.22,0.18,0.04]]:
					detail.box(Vector3(x,1.32+section[3],z+section[0]),Vector3(section[1],0.12,section[2]),tint)
				detail.box(Vector3(x,1.39,z),Vector3(0.064,0.028,1.68),cream)
			for z in [-1.82,-0.78]:
				detail.box(Vector3(0,1.22,z),Vector3(1.89,0.12,0.14),dark)
				detail.box(Vector3(0,1.43,z),Vector3(1.27,0.05,0.098),dark)
				for side in [-1,1]: detail.box(Vector3(side*0.62,1.34,z),Vector3(0.055,0.21,0.097),dark)
		else:
			for side: int in [-1,1]:
				for post in [-1,1]:
					detail.box(Vector3(side*0.43+post*0.19,1.044,-0.62),Vector3(0.079,0.49,0.089),cream)
				detail.box(Vector3(side*0.43,1.29,-0.62),Vector3(0.44,0.08,0.09),cream)
				detail.box(Vector3(side*0.58,0.89,-1.83),Vector3(0.07,0.26,0.18),dark)
			detail.box(Vector3(0,1.024,-1.83),Vector3(1.73,0.075,0.22),dark,Basis.IDENTITY,Vector2(0.96,0.87))
			detail.box(Vector3(0,1.064,-1.87),Vector3(1.63,0.02,0.049),aqua)
		# Keep the detail in the donor’s vertex-colour surface.
		var body: Batch = batches.values()[0]
		body.add(detail.build(ink(null)).surface_get_arrays(0),Transform3D.IDENTITY,Color.WHITE)
	var groups := {}
	for texture: Variant in batches: groups[texture] = batches[texture].arrays()
	return groups
