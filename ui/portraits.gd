extends RefCounted
const People := preload("res://art/people.gd")
const CAST := {"BRIAN":24,"JASON":0,"DALE":7,"MARI":16,"DEACON":12,"VIC":30,"BRIGGS":99}
static func make(who: String) -> ImageTexture:
	var brian := who == "BRIAN"
	var colors := People.palette(CAST[who])
	var img := Image.create(36,36,false,Image.FORMAT_RGBA8)
	img.fill(colors.shirt.darkened(0.33) if not brian else Color("48a99e"))
	var dark := Color("2a203c")
	var skin: Color = colors.skin
	var hi := skin.lightened(0.22)
	var hair: Color = colors.hair
	var white := Color("fff0ce")
	var shirt: Color = colors.shirt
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
	match who:
		"DALE":
			img.fill_rect(Rect2i(7,3,23,7),white)
			img.fill_rect(Rect2i(7,7,23,2),Color("de5147"))
			img.fill_rect(Rect2i(12,22,11,2),hair)
		"MARI":
			for x in [5,28]:
				img.fill_rect(Rect2i(x,10,4,17),hair)
				img.fill_rect(Rect2i(x+1,20,2,3),Color("ffcf45"))
			img.fill_rect(Rect2i(7,6,24,4),Color("ff7544"))
			img.fill_rect(Rect2i(4,5,4,3),white)
			img.fill_rect(Rect2i(14,23,9,2),Color("d54552"))
		"DEACON":
			img.fill_rect(Rect2i(7,3,23,8),Color("ffd464"))
			img.fill_rect(Rect2i(5,8,27,3),Color("e6944d"))
			img.fill_rect(Rect2i(12,22,13,2),hair)
			img.fill_rect(Rect2i(14,26,9,3),hair)
		"VIC":
			img.fill_rect(Rect2i(7,14,23,2),dark)
			for x in [9,20]:
				img.fill_rect(Rect2i(x,14,9,6),dark)
				img.fill_rect(Rect2i(x+1,15,5,1),Color("a584f7"))
			img.fill_rect(Rect2i(11,4,10,2),Color("bbaab9"))
		"BRIGGS":
			img.fill_rect(Rect2i(5,2,26,6),shirt)
			img.fill_rect(Rect2i(6,8,25,3),dark)
			img.fill_rect(Rect2i(16,4,5,4),Color("ffcc58"))
			img.fill_rect(Rect2i(11,21,15,3),dark)
	return ImageTexture.create_from_image(img)
