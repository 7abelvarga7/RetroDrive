extends SceneTree
# Generate a printable travel chart directly from the runtime coastline and road data.
const Terrain := preload("res://world/terrain.gd")
const Regions := preload("res://world/regions.gd")
const Island := preload("res://world/island.gd")
const Letters := preload("res://art/letters.gd")
const NAVY := Color("1a2238")
const PAPER := Color("fff2cb")
const AMBER := Color("ffc857")
const SEA := Color("6cf1dc")
var chart: Image

func point(p: Vector2) -> Vector2i:
	return Vector2i(((p+Terrain.HALF)/4).round())

func mark(at: Vector2i,r: int,tint: Color) -> void:
	for y in range(-r,r+1):
		var n := roundi(sqrt(r*r-y*y))
		chart.fill_rect(Rect2i(at+Vector2i(-n,y),Vector2i(n*2+1,1)),tint)

func title(at: Vector2i,line: String,color: Color,scale := 2) -> void:
	for ch in line:
		for i in 5:
			var bits := Letters.column(ch,i)
			for j in 7:
				if bits&(1<<j):
					chart.fill_rect(Rect2i(at+Vector2i(i,j)*scale,Vector2i.ONE*scale),color)
		at.x += scale*6

func pin(name: String,p: Vector2,offset: Vector2i,tint: Color) -> void:
	var at := point(p)
	var target := at+offset
	var w := name.length()*12+12
	var xy := target-Vector2i(w/2,11)
	if offset.length()>23:
		for i in 71:
			var spot := Vector2(at).lerp(Vector2(target),i/70.0)
			mark(Vector2i(spot),1,NAVY)
	chart.fill_rect(Rect2i(xy,Vector2i(w,22)),NAVY)
	title(xy+Vector2i(7,4),name,tint)
	mark(at,7,NAVY)
	mark(at,4,tint)

func _initialize() -> void:
	var regions := Regions.new()
	chart = Terrain.chart.duplicate()
	for width_px in [5,3]:
		for path: PackedVector2Array in Terrain.routes:
			for p: Vector2 in path:
				var q := Vector2i(((p+Terrain.HALF)/Terrain.STEP).round())
				chart.fill_rect(Rect2i(q-Vector2i.ONE*(width_px/2),Vector2i.ONE*width_px),Color("59516a") if width_px==5 else Color("f8dfad"))

	for x in range(-204,204,4):
		var a := point(Vector2(x,-Island.coast(x)))
		var b := point(Vector2(x,Island.south(x)))
		chart.fill_rect(Rect2i(a,Vector2i(1,b.y-a.y)),Color("e8c585"))
		chart.fill_rect(Rect2i(a+Vector2i(0,3),Vector2i(1,b.y-a.y-6)),Color("85ac51"))
	for bridge: Rect2 in Regions.BRIDGES:
		chart.fill_rect(Rect2i(point(bridge.position),Vector2i(bridge.size/4)),PAPER)
	chart.fill_rect(Rect2i(957,767,134,3),PAPER)
	chart.fill_rect(Rect2i(1035,728,3,40),PAPER)
	for row: Dictionary in Regions.districts.slice(1):
		for n in [-128,0,128]:
			chart.fill_rect(Rect2i(point(row.center+Vector2(-row.extent.x,n-5)),Vector2i(row.extent.x/2,3)),PAPER)
			chart.fill_rect(Rect2i(point(row.center+Vector2(n-5,-row.extent.y)),Vector2i(3,row.extent.y/2)),PAPER)
	for pier: Array in regions.villages.landings:
		mark(point(pier[0]),6,NAVY)
		mark(point(pier[0]),3,SEA)
	for name: String in Terrain.towns:
		pin(name,Terrain.towns[name],Vector2i(0,-24),PAPER)
	var offsets := [Vector2i(0,51),Vector2i(0,50),Vector2i(0,51),Vector2i(-67,-34),Vector2i(-55,27)]
	for i in Regions.districts.size():
		var row: Dictionary = Regions.districts[i]
		pin(row.name,row.center,offsets[i],AMBER)
	pin("PRISON ISLAND",Vector2(528,-1100),Vector2i(96,0),AMBER)
	chart.fill_rect(Rect2i(0,0,2048,68),NAVY)
	title(Vector2i(30,17),"LEONIDA",AMBER,6)
	title(Vector2i(325,27),"THE WEIGHT OF NO CHAINS",PAPER,3)
	title(Vector2i(1694,27),"ISLAND ATLAS   01",SEA,3)
	chart.fill_rect(Rect2i(0,68,2048,4),AMBER)
	chart.fill_rect(Rect2i(0,1465,2048,71),NAVY)
	title(Vector2i(29,1479),"M  ATLAS    SPACE  KEY LENTO    WHEEL  ZOOM    ARROWS  PAN    CLICK  GPS",PAPER)
	title(Vector2i(29,1506),"P  PHONE   /   GPS   /   CHOOSE A TOWN   /   ENTER   /   F  BUS ON FOOT",SEA)
	var x := 1010
	for label in ["DISTRICT","TOWN","BOAT LAUNCH"]:
		var color := AMBER if label=="DISTRICT" else (PAPER if label=="TOWN" else SEA)
		mark(Vector2i(x,1490),6,color)
		title(Vector2i(x+20,1484),label,color)
		x += 185
	chart.fill_rect(Rect2i(1750,1501,250,5),PAPER)
	chart.fill_rect(Rect2i(1875,1501,125,5),AMBER)
	title(Vector2i(1750,1475),"0               1 KM",PAPER)
	var path := "res://.godot/islands"
	DirAccess.make_dir_recursive_absolute(path)
	quit(chart.save_png(path+"/LEONIDA-Atlas.png"))
