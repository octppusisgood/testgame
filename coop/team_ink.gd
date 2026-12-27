extends RefCounted
## Teammates use the same outfit, weapon sockets and animation layers as the
## focused character. Their render targets are scaled to actual city size.
const Rig=preload("res://hero/rig.gd")
const Attack=preload("res://hero/attack_ink.gd")
const Party=preload("res://coop/party.gd")
const INK=Color("071324ec")
const FRAME=Rect2(-94,-62,1468,892)
const PEER_PX=384
var rigs:={}
var onscreen:=[]
var last_pose:={}
var muzzle:={}

func reset():
	for rig in rigs.values():
		if is_instance_valid(rig):rig.queue_free()
	rigs.clear()
	onscreen.clear()
	last_pose.clear()
	muzzle.clear()

func animate(view):
	var w=view.game
	var team=w.party
	onscreen.clear()
	if not team or DisplayServer.get_name()=="headless":return
	var original:int=w.active_player
	var crowded:bool=w.crowd.units.size()>=180
	var visible_ids:=[]
	team.record()
	for person in team.actors:
		if person.id==original:continue
		if FRAME.has_point(w.screen(person.body.player)):visible_ids.append(person.id)
	for id:int in visible_ids:
		var who:Dictionary=team.personal[id]
		onscreen.append({"p":who.body.player,"partner":id})
		if who.kit.inside>=0:continue
		if who.kit.riding>=0 and (who.gesture.get("action","")!="enter" or w.s.time-who.gesture.get("at",0.)>.7):continue
		if not rigs.has(id):
			var rig=Rig.new()
			view.add_child(rig)
			rig.size=Vector2i(PEER_PX,PEER_PX)
			rig.foot=rig.camera.unproject_position(Vector3.ZERO)
			rig.render_target_update_mode=SubViewport.UPDATE_DISABLED
			rigs[id]=rig
		var stride:=2 if crowded else 1
		if who.body.vel.length_squared()<.05 and w.s.time-who.kit.fired_at>.4 and who.body.reload<=0. and who.body.height<=0.:stride=4 if crowded else 2
		if last_pose.has(id) and posmod(w.s.tick+id,stride)!=0 and w.s.tick-last_pose[id]<stride:continue
		if last_pose.get(id,-1)==w.s.tick:continue
		last_pose[id]=w.s.tick
		team.focus(id)
		var pose=rigs[id]
		pose.update_character(w)
		pose.render_target_update_mode=SubViewport.UPDATE_ONCE
	team.focus(original)

func draw(v,id:int,feet:Vector2):
	var w=v.game
	var slot:Dictionary=w.party.personal[id]
	var b:Dictionary=slot.body
	var kit:Dictionary=slot.kit
	if not rigs.has(id) or kit.inside>=0:return
	var rig=rigs[id]
	if kit.riding>=0 and not (rig.actions.seat_visible and w.s.time-slot.gesture.get("at",-2.)<.6):return
	if rig.actions.seat_visible:feet+=rig.actions.visit
	var tint:Color=Party.COLORS[id-1]
	var k:float=w.art_scale
	var scale:float=rig.DISPLAY*k*rig.PIX/PEER_PX
	var body:=feet-Vector2(0,b.height*k)
	v.shadow(feet,31.*k,b.height*k)
	v.ellipse(feet,22.,9.,Color(tint,.19))
	v.draw_arc(feet-Vector2(0,7),15.,.78,2.36,14,tint,2.,true)
	var light=Color(1.75,.55,.4) if b.hurt>.4 else Color.WHITE.lerp(tint,.17)
	if rig.actions.seat_visible:light.a=.58
	v.draw_texture_rect(rig.get_texture(),Rect2(body-rig.foot*scale,Vector2(rig.size)*scale),false,light)
	muzzle[id]=body+rig.muzzle*scale-feet

func label_position(w,start:Vector2,width:float,occupied:Array)->Vector2:
	var best:=start
	var best_penalty:=INF
	for y in [0.,-22.,-44.,-66.,-88.]:
		for x in [0.,-width*.68,width*.68,-width*1.16,width*1.16]:
			var corner:=(start+Vector2(x,y)).round()
			var r:=Rect2(corner,Vector2(width,21.))
			var score:=absf(x)+absf(y)
			if score>=best_penalty:continue
			if corner.y<20.:score+=170.
			for body:Rect2 in occupied:
				if r.intersects(body):score+=230.
			if score<best_penalty:
				best_penalty=score
				best=corner
			if best_penalty==0.:return best
	return best

func effects(v):
	var w=v.game
	var team=w.party
	if not team:return
	v.draw_set_transform(Vector2.ZERO)
	var occupied:=[]
	for slot in team.actors:
		var p:Vector2=w.screen(slot.body.player)
		var h:float=(128.+slot.body.height)*w.art_scale
		occupied.append(Rect2(p-Vector2(21.,h),Vector2(42.,h)))
	for who in team.actors:
		var id:int=who.id
		if id==team.view_id:continue
		var k:Dictionary=who.kit
		var b:Dictionary=who.body
		var at:Vector2=w.screen(b.player)
		var socket:Vector2=muzzle.get(id,k.fire_vec*38.*w.art_scale-Vector2(0,76+b.height)*w.art_scale)
		for q in k.rounds:v.ink.tracer(v,w,q,socket)
		if not FRAME.has_point(at):continue
		var dt:float=w.s.time-k.fired_at
		if k.fired_id>=0 and not w.field.is_tool(k.fired_id) and dt>=0. and dt<.134 and k.riding<0 and not k.mods[k.fired_id][2]:
			var art:int=w.field.model(k.fired_id)
			var spec:Dictionary=w.cfg.guns[k.fired_id]
			var hue:Color=Color(spec.tint) if spec.has("owner") and k.fire_type==0 else w.field.ammo_color(k.fire_type)
			if art<6:Attack.muzzle(v,at+socket,k.fire_vec.normalized(),art,dt,hue)
		var tint:Color=Party.COLORS[id-1]
		var label:String=str(id)+"  "+team.names.get(id,"队员").left(6)
		if who.offline_since>=0:label+="  离线";tint=Color("aac1c6")
		elif k.riding>=0:label+="  驾驶"
		elif k.inside>=0:label+="  室内"
		var y:float=at.y-(80. if k.riding>=0 else (140.+b.height)*w.art_scale+10.)
		var width:float=v.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+12.
		var initial:=Vector2(roundf(at.x-width*.5),roundf(y-16.))
		var corner:=label_position(w,initial,width,occupied)
		occupied.append(Rect2(corner,Vector2(width,21.)))
		if corner!=initial:
			var lead:=corner+Vector2(width*.5,20.)
			var end:=initial+Vector2(width*.5,22.)
			v.draw_line(lead,end,Color(tint,.67),1.,true)
		v.draw_rect(Rect2(corner,Vector2(width,19)),INK)
		v.txt(corner+Vector2(6,14),label,12,tint)
		v.draw_rect(Rect2(corner+Vector2(0,18),Vector2(width*clampf(b.hp/maxf(1.,who.get("life",100.)),0.,1.),2)),tint)
	for id:int in team.markers:
		if id==team.local_id:continue
		var pin:Dictionary=team.markers[id]
		var at:Vector2=w.screen(pin.p)
		if not FRAME.has_point(at):continue
		var tint:Color=Party.COLORS[id-1]
		v.draw_arc(at,9.+fposmod(w.s.time*5.,11.),0,TAU,22,Color(tint,.8),2.,true)
		v.draw_line(at-Vector2(0,27),at,tint,2.5,true)
		v.draw_circle(at-Vector2(0,28),10.,INK)
		v.txt(at-Vector2(4,24),str(id),12,tint)
	v.draw_set_transform(v.kick)

static func atlas(ui,team):
	for actor in team.actors:
		var at:Vector2=ui.map_project(actor.body.player)
		var tint:Color=Party.COLORS[actor.id-1]
		ui.map_ink.draw_circle(at,8.,INK)
		ui.map_ink.draw_arc(at,8.,0,TAU,18,tint,1.7,true)
		ui.map_ink.draw_string(ui.a.bold,at+Vector2(-4,4),str(actor.id),HORIZONTAL_ALIGNMENT_LEFT,-1,12,tint)
	for id in team.markers:
		if id==team.local_id:continue
		var at:Vector2=ui.map_project(team.markers[id].p)
		ui.map_ink.draw_arc(at,6.,0,TAU,18,Party.COLORS[id-1],2.,true)
		ui.map_ink.draw_line(at,at-Vector2(0,12),Party.COLORS[id-1],2.,true)
