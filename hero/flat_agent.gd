extends RefCounted
## Single-character 2D fallback. Only the selected costume is decoded.
## Each full-body frame owns a hand socket and the short interchangeable
## band containing the issued gun. Other guns use the independent 2D mount.
const R=preload("res://hero/roster.gd")
const Held=preload("res://held_item.gd")
const MOVES=[
	{"idle":1,"fire":2,"reload":3,"hurt":1,"pickup":1,"treat":1},
	{"walk":6,"back":4},
	{"run":8},
	{"sneak":6,"side":6},
	{"jump":3,"roll":5,"blade":2},
	{"free":1,"bare":6,"punch":2}]
const PX=256
const TARGET=76.*3.12/PX
const REV=1
var key:=""
var subset:=""
var frames:Dictionary={}
static func file_name(id:String,suit:bool)->String:
	return "res://hero/agents/flat_"+id+("_ops" if suit else "")+".meshbin"

func prepare(view,pose:="")->bool:
	var w=view.game
	if w==null or w.s.is_empty() or not w.actor().has("duty"):return false
	var a:Dictionary=w.actor()
	var wanted:=file_name(R.tag(a),R.outfit(a))
	if key==wanted and subset==pose and not frames.is_empty():return true
	if not FileAccess.file_exists(wanted):return false
	var file:=FileAccess.open(wanted,FileAccess.READ)
	if file==null or file.get_32()!=REV:return false
	var rows=file.get_var()
	if not rows is Dictionary:return false
	var next:=[]
	for group in MOVES:
		var size:=file.get_32()
		if size==0 or size>12582912:return false
		# F9 may compare six outfits. Decode just the standing pose and
		# selected gait, releasing the other sheets when switching pages.
		if pose!="" and not group.has("idle") and not group.has(pose):
			file.seek(file.get_position()+size)
			next.append(null)
			continue
		var img:=Image.new()
		if img.load_webp_from_buffer(file.get_buffer(size))!=OK:return false
		img.generate_mipmaps()
		next.append(ImageTexture.create_from_image(img))
	file.close()
	view.sheets=next
	frames=rows
	subset=pose
	key=wanted
	return true

func release():
	frames={}
	key=""
	subset=""

static func state(w)->String:
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	if d.dash>0:return "roll"
	if s.air>0. or s.land>0.:return "jump"
	if not d.unarmed and d.melee>0.:return "blade"
	if d.unarmed:
		if s.time-d.fist_at<.26:return "punch"
		return "free" if s.motion=="idle" else "bare"
	if w.field.is_tool(d.weapon) and s.time-w.actor().get("instrument",{}).get("special_at",-60.)<.462:return "reload"
	if s["reload"]>0.:return "reload"
	if s.hurt>.365:return "hurt"
	if d.fired_id==d.weapon and s.time-d.fired_at<=(.365 if w.field.is_tool(d.weapon) else .065):return "fire"
	var cue:Dictionary=w.performance_cue
	if not cue.is_empty() and s.time-cue.at<cue.duration and s.time-cue.at>.08:
		if cue.action=="pickup":return "pickup"
		if cue.action in ["eat","treat"]:return "treat"
	return "sneak" if s.duck>.64 else s.motion

static func choose(w,action:String,count:int)->int:
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	match action:
		"jump":return 2 if s.land>0. else 1 if s.height>32. else 0
		"roll":return clampi(int((1.-d.dash/w.field.DASH_TIME)*count),0,count-1)
		"reload":
			if w.field.is_tool(d.weapon):return clampi(int((s.time-w.actor().get("instrument",{}).get("special_at",-60.))/.154),0,count-1)
			return clampi(int((1.-s["reload"]/w.field.reload_time())*count),0,count-1)
		"fire":return clampi(int((s.time-d.fired_at)/.073),0,count-1) if w.field.is_tool(d.weapon) else int(s.time-d.fired_at>.035)
		"punch":return int(d.fist_side>0)
		"blade":return int(d.melee<.11)
	var t:float=s.phase
	if action=="side" and Vector2.from_angle(s.face).cross(s.vel)<0.:t=-t
	return posmod(roundi(t*count/TAU),count)

static func layer(v,tex:Texture2D,p:Vector2,src:Rect2,tint:Color):
	if src.size.y>0.:v.draw_texture_rect_region(tex,Rect2(p,src.size*TARGET),src,tint)

func draw(v,p:Vector2,col:Color):
	var w=v.game
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var action:=state(w)
	var row:Dictionary=frames.get(action,frames.idle)
	var ray:Vector2=w.iso(d.dash_dir if action=="roll" else Vector2.from_angle(s.face)).normalized()
	var facing:int=v.sector(ray.angle())
	var frame:Dictionary=row.cells[choose(w,action,row.n)*8+facing]
	var tex:Texture2D=v.sheets[row.slot]
	var top:Vector2=p+frame.offset*TARGET
	var mount:Vector2=p+frame.grip*TARGET
	var armed:bool=not d.unarmed and action!="blade" and w.field.gun().get("owner","")==s.players[w.active_player].agent_id
	var visible:bool=not d.unarmed and not armed and action!="roll"
	var src:Rect2=frame.src
	var view:int=v.ROWS[facing]
	var side:float=-1. if facing in [3,4,5] else 1.
	if visible and view>=3:
		Held.weapon(v,mount,p,side,view,col)
		v.draw_set_transform_matrix(v.figure_xform*Transform2D(0.,v.kick))
	if armed and frame.has("gun"):
		var n:float=frame.split
		var patch:Rect2=frame.gun
		var after:float=n+patch.size.y
		layer(v,tex,top,Rect2(src.position,Vector2(src.size.x,n)),col)
		layer(v,tex,top+Vector2.DOWN*(n*TARGET),patch,col)
		layer(v,tex,top+Vector2.DOWN*(after*TARGET),Rect2(src.position+Vector2.DOWN*after,Vector2(src.size.x,src.size.y-after)),col)
	else:layer(v,tex,top,src,col)
	if armed:
		v.gun_axis=frame.axis
		v.barrel=v.figure_xform*(p+frame.muzzle*TARGET+v.kick)-v.kick
		v.eject=v.figure_xform*(p+frame.port*TARGET+v.kick)-v.kick
	if visible and view<=2:Held.weapon(v,mount,p,side,view,col)
	v.draw_set_transform(v.kick)
	v.combat_overlay(p)

