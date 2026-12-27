extends SceneTree
# Read-only atlas inspection. It emits source rectangles for cutouts, never new pixels.
func _initialize():
	var names=OS.get_cmdline_user_args()
	for key in names:
		var img=Image.load_from_file("res://sprites/city/"+key+".png")
		if img==null: continue
		var n=4 if key.begins_with("npc") or key.begins_with("military") else 2
		var w=img.get_width()
		var h=img.get_height()
		var table=[]
		for j in n:
			for i in n:
				var xmin=w
				var ymin=h
				var xmax=-1
				var ymax=-1
				for y in range(h*j/n,h*(j+1)/n,2):
					for x in range(w*i/n,w*(i+1)/n,2):
						if img.get_pixel(x,y).a<.53: continue
						xmin=mini(x,xmin)
						ymin=mini(y,ymin)
						xmax=maxi(x,xmax)
						ymax=maxi(y,ymax)
				var rect=Rect2i(xmin,ymin,xmax-xmin+2,ymax-ymin+2).grow(3).intersection(Rect2i(i*w/n,j*h/n,w/n,h/n))
				table.append([rect.position.x,rect.position.y,rect.size.x,rect.size.y])
		print("BOUNDS ",key," ",JSON.stringify(table))
	quit()
