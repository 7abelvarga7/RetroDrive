extends RefCounted
static func make(brian: bool) -> ImageTexture:
	var img := Image.create(36,36,false,Image.FORMAT_RGBA8)
	img.fill(Color("48a99e") if brian else Color("f29961"))
	var dark := Color("2a203c")
	var skin := Color("af6249") if brian else Color("f2aa70")
	var hi := Color("db865e") if brian else Color("ffd195")
	var hair := Color("665064") if brian else Color("372542")
	var white := Color("fff0ce")
	var shirt := white if brian else Color("4886aa")
	for y in 36:
		for x in 36:
			var d := Vector2(x-18,y-17)
			if y > 27 and absf(d.x)<y-19:
				img.set_pixel(x,y,shirt if (x*3+y)%7 else Color("dd7955"))
			if y >= 23 and y <= 31 and absi(x-18) < 5:
				img.set_pixel(x,y,skin.darkened(0.24))
			if (d*Vector2(1,0.82)).length() < 11.5:
				img.set_pixel(x,y,hi if x<18 else skin)
			if (d*Vector2(1,0.82)).length() < 12 and (y<8 or (absf(d.x)>9 and y<15)):
				img.set_pixel(x,y,hair)
	for x in [5,29]:
		img.fill_rect(Rect2i(x,15,3,5),skin)
	for x in [10,21]:
		img.fill_rect(Rect2i(x,12,6,2),dark)
		img.fill_rect(Rect2i(x,15,6,2),white)
		img.fill_rect(Rect2i(x+2,15,2,3),dark)
		if brian:
			img.fill_rect(Rect2i(x-1,14,8,1),hair)
			img.fill_rect(Rect2i(x-1,18,8,1),hair)
	img.fill_rect(Rect2i(17,17,2,4),skin.darkened(0.2))
	img.fill_rect(Rect2i(14,23,9,2),dark)
	img.fill_rect(Rect2i(15,23,7,1),white)
	if brian:
		img.fill_rect(Rect2i(13,21,11,2),white)
		img.fill_rect(Rect2i(15,26,7,2),white)
	else:
		img.fill_rect(Rect2i(10,6,14,5),dark)
		img.fill_rect(Rect2i(20,5,6,4),hair)
	return ImageTexture.create_from_image(img)
