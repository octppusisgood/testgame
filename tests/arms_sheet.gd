extends SceneTree
class Sheet extends Node2D:
	const A=preload("res://armament.gd")
	var font:=SystemFont.new()
	func _draw():
		font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei"])
		draw_rect(Rect2(0,0,1280,720),Color("101722"))
		var names=["手枪","冲锋枪","霰弹枪","步枪","狙击枪","重机枪","手榴弹","火箭炮","近战刀"]
		for i in 9:
			var at=Vector2(23+(i%3)*415,18+int(i/3)*231)
			draw_rect(Rect2(at,Vector2(403,220)),Color("1d2d3e"))
			draw_rect(Rect2(at,Vector2(4,220)),A.COLOR[i])
			draw_string(font,at+Vector2(26,38),"%02d    %s"%( [i+1,names[i]] ),0,-1,20,A.COLOR[i])
			draw_string(font,at+Vector2(291,38),A.SHORT[i],0,-1,16,Color("acbfd5"))
			A.icon(self,i,Rect2(at+Vector2(37,58),Vector2(330,131)))
func _initialize():
	call_deferred("run")
func run():
	root.add_child(Sheet.new())
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://arsenal.png")
	quit()
