extends SceneTree
## Validate every packed plate independently of the current camera or level.
const Fleet=preload("res://city/fleet.gd")
func _initialize():
	var manifest=Fleet.Wear.new().atlas
	var count=0
	var failures=0
	var unique={}
	for id in 22:
		for stage in range(1,5):
			var path=Fleet.Wear.PATH%[id,stage]
			var png=Image.new()
			if png.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:
				failures+=1
				continue
			var x=0
			for crop in manifest[path]:
				var rect=Rect2i(crop[0],0,crop[3],crop[4])
				var dst=Rect2i(crop[1],crop[2],crop[3],crop[4])
				var cell=png.get_region(rect)
				var key=hash(cell.get_data())
				var valid=rect.position.x==x and Rect2i(Vector2i.ZERO,Fleet.CELL).encloses(dst)
				valid=valid and Rect2i(Vector2i.ZERO,png.get_size()).encloses(rect)
				var used=cell.get_used_rect()
				if not valid or unique.has(key) or used.size.x<60 or used.size.y<30 or not Rect2i(Vector2i.ZERO,rect.size).encloses(used.grow(3)):
					print("Bad damage cell ",path," ",x," ",used)
					failures+=1
				unique[key]=1
				x+=rect.size.x
				count+=1
			if x!=png.get_width(): failures+=1
	print("ATLAS sheets=",manifest.size()," cels=",count," distinct=",unique.size()," failures=",failures)
	quit(0 if failures==0 and count==704 else 1)

