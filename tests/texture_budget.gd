extends SceneTree

# Sample once the renderer has completed drawing each newly loaded texture set.
func capture(label:String) -> int:
	for i in 4: await RenderingServer.frame_post_draw
	var count := int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	print(label, " texture bytes ", count)
	return count

func _initialize():
	call_deferred("measure")

func measure():
	var initial=await capture("empty")
	var sheets=[]
	for action in ["run","walk","strafe","retreat","sneak","jump"]:
		sheets.append(load("res://sprites/"+action+".png"))
	var hero=await capture("with 2D hero")
	var beast=load("res://sprites/beast.png")
	var full=await capture("with one beast texture")
	var copies=[]
	for i in 1000: copies.append(load("res://sprites/beast.png"))
	var many=await capture("1000 references to beast")
	print("2D delta MiB ",snappedf((hero-initial)/1048576.0,.01)," beast MiB ",snappedf((full-hero)/1048576.0,.01)," beast shared ",copies.all(func(item): return item==beast)," reference delta bytes ",many-full)
	quit()
