extends SubViewport
## Cache the small map separately. The full map remains vector-drawn at
## arbitrary zoom. Avatars, aim and pings are always drawn at display rate.
const CENTER:=Vector2(1149,99)
const K:=.01665
const QUAD:=Rect2(1036,40,226,118)
var ink:=Node2D.new()
var identity:=0
var refreshed:=-1
var revision:=[]
var active:=false

func _ready():
	transparent_bg=true
	disable_3d=true
	gui_disable_input=true
	handle_input_locally=false
	size=Vector2i(QUAD.size*2.)
	canvas_transform=Transform2D(Vector2.RIGHT*2.,Vector2.DOWN*2.,-QUAD.position*2.)
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(ink)
	ink.draw.connect(paint)
func paint():
	var app=get_parent()
	if not active or not app or app.sim.s.is_empty():return
	if identity!=app.sim.get_instance_id():return
	app.map_paper(CENTER,K,false,ink)

func update_paper(w):
	active=true
	var s:Dictionary=w.s
	var version:=[w.cover_version,s.boxes.size(),s.buildings.size(),s.nests.size(),w.field.grid.size(),s.field.power>=s.field.load]
	if identity==w.get_instance_id() and refreshed<=s.tick and refreshed+9>s.tick and version==revision:return
	identity=w.get_instance_id()
	revision=version
	refreshed=s.tick
	ink.queue_redraw()
	render_target_update_mode=SubViewport.UPDATE_ONCE
