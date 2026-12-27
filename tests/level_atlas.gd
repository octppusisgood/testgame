extends SceneTree
func _initialize():
	var used:=0
	var errors:=0
	for atlas in ["levels","void3","void4","void_modules","rotors","motion"]:
		var image:=Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://camp/"+atlas+".png"))!=OK:
			quit(1)
			return
		var moving:bool=atlas in ["rotors","motion"]
		var cell:=Vector2i(168,168) if moving else Vector2i(288,336)
		var cols:=24 if moving else 12
		var rows:=24 if moving else 10 if atlas=="levels" else 8
		if image.get_size()!=cell*Vector2i(cols,rows):errors+=1
		for j in rows*cols:
			var tile=image.get_region(Rect2i(Vector2i(j%cols,j/cols)*cell,cell))
			var rect=tile.get_used_rect()
			if rect.size.x<15 or rect.size.y<15 or rect.position.x<=0 or rect.position.y<=0 or rect.end.x>=cell.x or rect.end.y>=cell.y:
				if errors<10:print("check ",atlas," ",j," ",rect)
				errors+=1
			used+=1
	print("LEVEL_ATLAS checks=",used," errors=",errors)
	quit(1 if errors>0 else 0)

