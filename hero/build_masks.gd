extends SceneTree
# Bake once after updating the enemy atlases. No GPU readback while firing.
func _initialize():
	var out:="res://hero/masks/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var paths:=["res://sprites/beast.png"]
	for file in DirAccess.get_files_at("res://rift/art"):
		if file.ends_with(".png"):paths.append("res://rift/art/"+file)
	for path in paths:
		var texture:Texture2D=load(path)
		var img:=texture.get_image()
		if img.is_compressed() and img.decompress()!=OK:
			push_error(path)
			quit(1)
			return
		var mask:=BitMap.new()
		mask.create_from_image_alpha(img,.14)
		var dest:=out+str(path).get_file().get_basename()+".res"
		if mask.get_true_bit_count()<1 or ResourceSaver.save(mask,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error(dest)
			quit(1)
			return
		print(path," ",mask.get_size()," ",texture.get_size())
	print("BAKED ",paths.size())
	quit()
