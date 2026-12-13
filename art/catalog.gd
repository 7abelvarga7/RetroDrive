extends RefCounted

# Source units vary from centimetres to whole city blocks. Asset transforms are
# applied once, before batching. The simulation's car nose is +Z, the library's -Z.
static var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/asset_catalog.json"))
var materials := {}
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
	for mat: ShaderMaterial in materials.values():
		mat.set_shader_parameter("night",night)
		mat.set_shader_parameter("sunset",sunset)
		mat.set_shader_parameter("clock",clock)
		mat.set_shader_parameter("storm",storm)

class Batch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()

	func add(a: Array,xf: Transform3D,color: Color) -> void:
		var offset := vertices.size()
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normal_basis := xf.basis.inverse().transposed()
		vertices.append_array(xf*verts)
		for i in verts.size():
			normals.append((normal_basis*a[Mesh.ARRAY_NORMAL][i]).normalized() if a[Mesh.ARRAY_NORMAL]!=null else Vector3.UP)
			var tint := color
			if a[Mesh.ARRAY_COLOR]!=null:
				tint *= a[Mesh.ARRAY_COLOR][i]
				tint.a = color.a
			colors.append(tint)
			if a[Mesh.ARRAY_TEX_UV]!=null: uv.append(a[Mesh.ARRAY_TEX_UV][i])
			else: uv.append(Vector2.ZERO)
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

	func finish(mesh: ArrayMesh,mat: Material) -> void:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vertices
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)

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

func model(id: String,paint := Color.WHITE,lost := 0,single := -1) -> ArrayMesh:
	var car := paint!=Color.WHITE
	if not car and models.has(id): return models[id]
	var batches := {}
	for part: Array in _read(id):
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
			if "taillight" in label or "tail_light" in label or "brake_light" in label or tag=="fire" or (tag=="paintred" and id not in ["red-wedge-sports-car","low-poly-hatchback"]):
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
		batches[texture].add(part[1],xf,color)
	var result := ArrayMesh.new()
	for texture: Variant in batches: batches[texture].finish(result,ink(texture))
	if not car: models[id] = result
	return result
