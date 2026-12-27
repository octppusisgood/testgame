extends Node2D
## One map and one color pass, independent of crowd size. World only, before
## HUD and hands-free ally indicators. AI and saves have no render dependency.
const Mask=preload("res://senses/mask.gd")
var lightmap:=SubViewport.new()
var fans:=Mask.new()
var view
var shown:=false
var clock:=-1.
var previous:=Vector2.INF
var tick:=-1

func setup(v):
	view=v
	name="WorldLighting"
	material=ShaderMaterial.new()
	material.shader=preload("res://senses/light_grade.gdshader")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat=CanvasItem.TEXTURE_REPEAT_DISABLED
	lightmap.name="LightMap"
	lightmap.gui_disable_input=true
	lightmap.disable_3d=true
	lightmap.transparent_bg=true
	lightmap.size=Vector2i(640,360)
	lightmap.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	add_child(lightmap)
	fans.setup(view)
	lightmap.add_child(fans)

func reset():
	fans.cache.clear()
	tick=-1
	clock=-1.
	previous=Vector2.INF
	shown=false
	queue_redraw()

func _process(_delta):
	if not is_visible_in_tree() or view.game==null or view.game.s.is_empty():return
	var w=view.game
	var s:Dictionary=w.s
	var offset:Vector2=w.screen(Vector2.ZERO)
	if tick==s.tick and is_equal_approx(clock,s.time) and previous==offset:return
	previous=offset
	clock=s.time
	tick=s.tick
	var l=w.senses.lights
	var active:bool=l.daylight<.999 or s.field.weather>0 or not l.sources.is_empty()
	if active!=shown:
		shown=active
		queue_redraw()
	if not active:return
	material.set_shader_parameter("day",l.daylight)
	material.set_shader_parameter("sunset",l.twilight)
	material.set_shader_parameter("clouds",s.field.weather*.5)
	material.set_shader_parameter("rain",1. if s.field.weather==2 else 0.)
	fans.queue_redraw()

func _draw():
	if shown:draw_texture_rect(lightmap.get_texture(),Rect2(0,0,1280,720),false)
