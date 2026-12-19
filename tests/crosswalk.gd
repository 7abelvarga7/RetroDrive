extends SceneTree
const Traffic := preload("res://simulation/traffic.gd")
const Car := preload("res://simulation/car.gd")

class Street:
	extends Node
	var family := true
	var pos := Vector2(40,0)
	var clock := 0.0
	var island := self
	func resolve(point: Vector2,_radius: float,_previous: Vector2) -> Vector2:
		return point

var failed := false

func check(ok: bool,label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _initialize() -> void:
	var traffic := Traffic.new()
	var street := Street.new()
	var sprite := Sprite3D.new()
	sprite.hframes = 16
	sprite.vframes = 10
	var walker := {"pos":Vector2(44,0),"last":Vector2(44,-9.5),"next":Vector2(44,9.5),
		"sprite":sprite,"fear":0.0,"down":0.0,"speed":1.5,"crossing":true,"greeting":1.12}
	for tick in 60:
		traffic._walk(street,walker,1.0/60)
	check(absf(walker.pos.x-44)<0.001 and walker.pos.y>2.4,"Greeting must not steer a walker into oncoming traffic")
	var car := Car.new()
	car.pos = Vector2(44,0)
	car.radius = 1.0
	car.half_axis = 1.0
	car.velocity = Vector2.DOWN*8
	car.position.y = 6.0
	var cars: Array[Car] = [car]
	traffic.index_cars(cars)
	traffic._walk(street,walker,1.0/60)
	check(not car.brakes and car.velocity.y==8,"An overpass must not brake for a walker below")
	car.position.y = sprite.position.y
	traffic._walk(street,walker,1.0/60)
	check(car.brakes and car.velocity.y==0,"A walker at road level must retain priority")
	car.path = PackedVector2Array([Vector2(44,8),Vector2(47,12),Vector2(44,2)])
	car.cursor = 2
	check(traffic._in_lane(car,Vector2(44,6),true),"Closed routes check the first segment after the final waypoint")
	check(not traffic._in_lane(car,Vector2(44,6),false),"Open routes end at their final waypoint")
	car.free()
	traffic.junctions.lamps.free()
	street.free()
	sprite.free()
	if not failed: print("Crosswalk, overpass and traffic loop checks passed")
	quit(1 if failed else 0)
