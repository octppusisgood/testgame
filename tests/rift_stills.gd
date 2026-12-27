extends SceneTree
var app
func _initialize(): call_deferred("run")
func snap(label):
	app.view.queue_redraw()
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://rift_"+label+".png")
func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.load_sample("tiers")
	await RenderingServer.frame_post_draw
	await snap("all")
	app.preview_enemy(20)
	app.step(97)
	await snap("harbor")
	app.press_key(KEY_F2)
	await snap("menu")
	app.press_key(KEY_F2)
	for i in [1,6,13,24,26]:
		app.preview_enemy(i)
		app.step(107)
		await snap(str(i))
	quit()

