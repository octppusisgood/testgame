extends SceneTree
const City=preload("res://city/ink.gd")
const Damage=preload("res://city/damage.gd")
class Survey extends Node2D:
	var stage:=0
	var bank:=0
	var flip:=false
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("334153"))
		for idx in 12:
			var id:=idx+bank*12
			var data=City.SOURCES[id]
			var tex:Texture2D=Damage.SHEETS[data[0]] if stage==3 else City.BLOCKS[data[0]]
			var src:Rect2=Damage.FACE[data[0]][Damage.CELLS[id]] if stage==3 else data[1]
			var ht:=307.
			var w:=ht*src.size.aspect()
			var foot:=Vector2(107+213*(idx%6),308+352*floori(idx/6.))
			ht=minf(ht,182./src.size.aspect())
			w=ht*src.size.aspect()
			preload("res://city/facade55.gd").draw(self,tex,src,foot,w,ht,flip,Color.WHITE,id,stage,false)
			draw_string(ThemeDB.fallback_font,foot+Vector2(-98,15),str(id+1).pad_zeros(2),0,-1,15,Color("a1c6db"))
func _initialize():call_deferred("run")
func run():
	var painter:=Survey.new()
	root.add_child(painter)
	for s in [0,3]:
		for b in 2:
			painter.bank=b
			painter.stage=s
			painter.queue_redraw()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png",str(s)+str(b)+".png"))
	quit()

