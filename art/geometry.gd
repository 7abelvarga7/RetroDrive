extends RefCounted

# Flat normals and a per-vertex palette keep a whole street or chassis in one surface.
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	var start := points.size()
	points.append_array(PackedVector3Array([a,b,c,d]))
	for j in 4:
		normals.append(n)
		colors.append(paint)
	for i in [0,2,1,0,3,2]:
		indices.append(start + i)

# Join closed cross sections with flat shaded facets, including beveled shoulders.
func loft(sections: Array,paints: Array) -> void:
	for i in range(1,sections.size()):
		var a: PackedVector3Array = sections[i-1]
		var b: PackedVector3Array = sections[i]
		for j in a.size():
			var k := (j+1)%a.size()
			face(a[j],a[k],b[k],b[j],paints[j])
	for end: int in [0,-1]:
		var ring: PackedVector3Array = sections[end]
		for j in range(1,ring.size()-1):
			var a := ring[j]
			var b := ring[j+1]
			face(ring[0],a if end else b,b if end else a,ring[0],paints[2])

func box(p: Vector3, s: Vector3, paint: Color, basis := Basis.IDENTITY, taper := Vector2.ONE) -> void:
	var x := basis.x * s.x * 0.5
	var y := basis.y * s.y * 0.5
	var z := basis.z * s.z * 0.5
	var a := p-y-x-z
	var b := p-y+x-z
	var c := p-y+x+z
	var d := p-y-x+z
	x *= taper.x
	z *= taper.y
	var e := p+y-x-z
	var f := p+y+x-z
	var g := p+y+x+z
	var h := p+y-x+z
	face(a,b,c,d,paint)
	face(h,g,f,e,paint)
	face(d,c,g,h,paint)
	face(b,a,e,f,paint)
	face(a,d,h,e,paint)
	face(c,b,f,g,paint)

func beam(a: Vector3, b: Vector3, width: float, paint: Color) -> void:
	var axis := (b-a).normalized()
	var other := Vector3.RIGHT if absf(axis.y) > 0.98 else Vector3.UP
	var x := axis.cross(other).normalized()
	box((a+b)*0.5, Vector3(width,width,a.distance_to(b)),paint,Basis(x,axis.cross(x),axis))

var wheels: Array[Vector4] = []
var spans: Array[Vector2i] = []

# Mark complete vertex ranges while a mesh is being assembled. The body
# and animated axles still share their original draw call.
func wheel(start: int,p: Vector3,r: float) -> void:
	wheels.append(Vector4(p.x,p.y,p.z,r))
	spans.append(Vector2i(start,points.size()))

func build(mat: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if not wheels.is_empty():
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		uv.resize(points.size())
		uv2.resize(points.size())
		for j in wheels.size():
			var w := wheels[j]
			for i in range(spans[j].x,spans[j].y):
				uv[i] = Vector2(w.x,w.y)
				uv2[i] = Vector2(w.z,w.w)
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		mesh.set_meta("axles",true)
		mesh.set_meta("race_hubs",wheels.duplicate())
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	return mesh
