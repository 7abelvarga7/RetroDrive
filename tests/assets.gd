extends RefCounted

func verify(game: Node,check: Callable) -> void:
	var catalog: RefCounted = game.fleet.catalog
	var assets := 0
	var missing := 0
	for id: String in catalog.entries:
		if not catalog.available(id):
			if "/miami/" in catalog.entries[id][0]:
				missing += 1
				continue
			check.call(false,"missing model "+id)
			continue
		var cached: bool = catalog.models.has(id)
		var mesh: ArrayMesh = catalog.model(id)
		var b := mesh.get_aabb()
		var base := b.get_center()
		base.y = b.position.y
		check.call(mesh.get_surface_count()>0 and base.length()<0.002 and b.size.is_finite(),"normalized "+id)
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as ShaderMaterial
			check.call(mat and mat.shader==game.fleet.material.shader,"shared lighting "+id)
		assets += 1
		if not cached: catalog.models.erase(id)
	check.call(missing in [0,20] and assets>=532,"complete licensed packs")
	print("Imported ",assets," normalized models, optional beach files absent ",missing)
	var models := 0
	for key: String in game.fleet.registry:
		var spec: Dictionary = game.fleet.registry[key]
		if not spec.has("model"): continue
		var box: AABB = game.fleet.model(key,2).get_aabb()
		var s: Array = spec["size"]
		check.call(box.size.distance_to(Vector3(s[0],s[2],s[1]))<0.003 and not spec.hu.is_empty(),"body and name "+key)
		models += 1
	check.call(models==21,"additional town fleet")
	var remaining: int = game.fleet.model("bayline",1).surface_get_array_len(0)
	for lost in range(1,5):
		var count: int = game.fleet.model("bayline",1,lost).surface_get_array_len(0)
		check.call(count<=remaining,"detached panels remain off")
		remaining = count
	for lot: Array in game.stream.landmarks.LOTS:
		check.call(not game.stream.landmarks.boxes[lot[0]].is_empty(),"landmark collision sections "+lot[0])
	for role: String in ["street","police","visitor","beach"]:
		var actor: Sprite3D = game.people.civilian(99 if role=="police" else 6,role)
		game.scene.add_child(actor)
		game.People.pose(actor,game.pos,Vector2.UP,0,0)
		var rig := actor.get_node("Civilian")
		for clip: String in ["idle","walk","run","talk","wave","sit","cower","attack","hit","death"]:
			rig.animate(Vector2.RIGHT,1.5,1,clip)
			check.call(rig.player.has_animation(clip) and rig.playing==clip,"rig "+role+" "+clip)
		check.call(rig.worn.size()>=4,"modular wardrobe "+role)
		actor.free()
	var road: Node = game.audio.road
	check.call(road.clips.size()==17,"vehicle audio bank")
	for pair: Array in road.clips.values():
		check.call(pair.size()==2 and pair[0].get_length()>0 and pair[1].get_length()>0,"audio variations")
	for key: String in ["van","bayline","arrow","lagoon","metro","medic","surf","sunliner","brush"]:
		var car: Node = game.Car.new()
		car.setup(game.fleet,key,Vector2.ZERO,0,1)
		road.change(car)
		check.call(road.engine.stream.loop and road.vehicle==car.get_instance_id(),"player loop "+key)
		if key in ["metro","brush","medic"]: check.call(road.idle=="truck_idle","diesel "+key)
		if key=="surf": check.call(road.idle=="idle_loop","light pickup audio")
		road.change(null)
		car.mesh = null
		car.free()
	check.call(road.vehicle==0 and not road.engine.playing,"engine shutdown")
