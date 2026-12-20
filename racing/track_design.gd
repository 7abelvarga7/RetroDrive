extends RefCounted
# Compact versioned plans. Coordinates are in grid cells; the longest edge
# becomes the grid straight, centred at the origin and pointing east.
const SLOTS := 8
const COLS := 20
const ROWS := 12
const UNIT := 180.0
const MAX_PINS := 32
const THEMES := [20,21,28,12,23,29,24,0]
const LABELS := [["FORMULA","FORMULA"],["BAJA 4X4","BAJA 4X4"],["FOREST RALLY","ERDEI RALI"],
	["SNOW RALLY","HÓRALI"],["NIGHT GP","ÉJSZAKAI GP"],["ENDURANCE","HOSSZÚTÁV"],["MUD CROSS","SÁRRALI"],["COAST GT","PARTI GT"]]
const SHAPES := [
	[21,32,55,57,79,139,177,175,134,132,192,209,204,182,142,125,127,87,41],
	[20,27,51,34,38,78,96,138,197,214,171,168,206,201,160,103,105,66,60],
	[41,45,68,31,37,59,96,113,111,130,133,156,198,216,212,190,187,145,163,203,201,121,81],
	[21,33,57,78,76,53,50,91,97,138,158,195,211,209,186,142,103,108,66,61],
	[22,35,75,79,139,134,94,91,211,206,166,163,203,201,121,127,87,82],
	[40,48,70,34,38,59,99,117,155,158,218,214,191,169,186,206,202,160,123,126,107,80],
	[42,47,69,32,36,78,119,157,154,112,110,147,168,191,212,206,163,161,101,102,82],
	[21,31,55,79,138,175,211,207,166,149,132,93,91,87,124,145,184,181,101,60]]
var theme := 0
var seed_id := 0
var relief := 1
var ramps := false
var reversed := false
var pins := PackedInt32Array()

func preset(id: int) -> void:
	theme = id
	relief = 1
	ramps = id in [1,2,3,6]
	seed_id = 0
	reversed = false
	pins = PackedInt32Array(SHAPES[id])

func pack() -> PackedInt32Array:
	return PackedInt32Array([1,theme,seed_id,relief,int(ramps),int(reversed)])+pins

func unpack(raw: Variant) -> bool:
	if not raw is PackedInt32Array or raw.size()<10 or raw.size()>MAX_PINS+6: return false
	if raw[0]!=1 or raw[1]<0 or raw[1]>=THEMES.size() or raw[2]<0 or raw[2]>15: return false
	if raw[3]<0 or raw[3]>3 or raw[4] not in [0,1] or raw[5] not in [0,1]: return false
	var list: PackedInt32Array = raw.slice(6)
	if error(list)!=0: return false
	theme = raw[1]
	seed_id = raw[2]
	relief = raw[3]
	ramps = raw[4]==1
	reversed = raw[5]==1
	pins = list
	return true

static func cell(id: int) -> Vector2:
	return Vector2(id%COLS,id/COLS)

static func error(list: PackedInt32Array) -> int:
	if list.size()<4: return 1
	if list.size()>MAX_PINS: return 2
	var length := 0.0
	for i in list.size():
		if list[i]<0 or list[i]>=COLS*ROWS or list.find(list[i])!=i: return 3
		var b := cell(list[i])
		var a := cell(list[i-1])
		var c := cell(list[(i+1)%list.size()])
		length += a.distance_to(b)
		# Protect sharp corners from overlapping kerbs and cuttings.
		if (b-a).normalized().dot((c-b).normalized())< -0.75: return 4
		for j in list.size():
			if i==j or j==(i+1)%list.size(): continue
			var u := cell(list[j-1])
			var v := cell(list[j])
			if b.distance_to(Geometry2D.get_closest_point_to_segment(b,u,v))<0.7: return 5
			if j<i-1 and not (i==list.size()-1 and j==0):
				if Geometry2D.segment_intersects_segment(a,b,u,v)!=null: return 5
	if length<9: return 6
	if length>96: return 7
	return 0

func _grid() -> PackedVector2Array:
	var controls := pins.duplicate()
	if reversed: controls.reverse()
	var longest := 0.0
	var first := 0
	for i in controls.size():
		var length := cell(controls[i-1]).distance_to(cell(controls[i]))
		if length>longest:
			longest = length
			first = i
	var result := PackedVector2Array()
	for i in controls.size(): result.append(cell(controls[(first+i)%controls.size()]))
	return result

func grid_frame() -> Transform2D:
	var grid := _grid()
	var start := (grid[-1]+grid[0])*0.5
	return Transform2D((grid[0]-grid[-1]).angle(),start).scaled_local(Vector2.ONE/UNIT)

func plan() -> PackedVector2Array:
	var grid := _grid()
	var start := (grid[-1]+grid[0])*0.5
	var heading := (grid[0]-grid[-1]).angle()
	var result := PackedVector2Array([Vector2.ZERO])
	for p in grid: result.append((p-start).rotated(-heading)*UNIT)
	return result
