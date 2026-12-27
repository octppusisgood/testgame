extends Control
## F9 runs independent fixed-step worlds. Each lane uses the actual weapon rules
## and the same renderer, without touching progress, controls, clips or supplies.
const World=preload("res://world.gd")
const Art=preload("res://armament.gd")
var lanes=[]
var comparison
var facing:=1
var gait:=0
const STANCES=["站立","行走","侧移","后退","静步","快跑","闪避"]
const DIRECTIONS=["右","右下","下","左下","左","左上","上","右上"]
var step_rate=.5
var stopped=false
var ammo=0
var clock=0
var fraction=0.
var muted=false
var layout=0
var sheet=0
var rows=[]
var pages=1
var active_count=0
var motion=false
var team_only:=false
var team_suit:=true
signal sound(id:int)

class Comparison extends "res://painter.gd":
	const Team=preload("res://hero/roster.gd")
	const Film=preload("res://hero/flat_agent.gd")
	const GAIT=["idle","walk","side","back","sneak","run","roll"]
	var board
	var poses:Dictionary={}
	var classic:Array
	var classic_pose
	func prepare_poses():
		if not visible:
			clear_poses()
			return
		var next:Dictionary={}
		for slot in board.active_count:
			var index:int=board.rows[board.sheet*9+slot][0]
			var spec:Dictionary=game.cfg.guns[index]
			if not spec.has("owner"):continue
			var id:String=spec.owner
			if poses.has(id) and poses[id].film.subset==GAIT[board.gait] and poses[id].film.key==Film.file_name(id,board.team_suit):
				next[id]=poses[id]
				continue
			Team.issue(game,Team.chosen(id,board.team_suit),false)
			var movie:=Film.new()
			if movie.prepare(self,GAIT[board.gait]):next[id]={"film":movie,"sheets":sheets}
		poses=next
		sheets=classic
		flat=classic_pose
	func clear_poses():
		poses.clear()
		sheets=classic
		flat=classic_pose
	func _ready():
		super._ready()
		motion_streaks=false
		var w=preload("res://world.gd").new()
		w.start(1,[0,1,2],[0,0,0,0])
		w.field.arm()
		w.s.field.armor=0
		mode(false)
		attach(w)
		classic=sheets
		classic_pose=flat
	func _draw():
		var s=game.s
		s.time=board.clock/60.
		s.phase=s.time*[.0,8.7,7.1,7.1,6.5,11.6,.0][board.gait]
		s.aiming=false
		var full:bool=board.team_only and board.active_count<=6
		var height:=268 if full else 177
		var heel:=208 if full else 151
		game.art_scale=1.24 if full else 1.
		for slot in board.active_count:
			var index:int=board.rows[board.sheet*9+slot][0]
			var i=game.field.model(index)
			var id:String=game.cfg.guns[index].get("owner","")
			var p=Vector2(35+(slot%3)*407,88+int(slot/3)*(height+9))
			if poses.has(id):
				sheets=poses[id].sheets
				flat=poses[id].film
				game.actor().agent_id=id
			else:
				sheets=classic
				flat=classic_pose
			draw_rect(Rect2(p,Vector2(396,height)),Color("203241"))
			draw_rect(Rect2(p,Vector2(4,height)),Art.COLOR[i])
			game.field.equip(index)
			s.ammo=game.mag()
			s.field.swap_at=-10.
			txt(p+Vector2(17,34),"%02d"%(index+1),15,Art.COLOR[i])
			txt(p+Vector2(17,66),game.cfg.guns[index].name,20,Color("f3f3e7"))
			if id!="":
				var agent:=Team.read(id)
				var tint:=Color(agent.color)
				txt(p+Vector2(17,92),agent.call+(" · 制服" if board.team_suit else " · 原服"),13,tint)
				if full:
					draw_rect(Rect2(p+Vector2(4,220),Vector2(392,48)),Color("152634"))
					txt(p+Vector2(17,250),agent.role+"    /    "+agent.skill,16,tint)
					txt(p+Vector2(219,250),agent.weapon.type,15,Color("b2c1cd"))
			if game.field.is_tool(index):
				txt(p+Vector2(17,123),game.cfg.guns[index].primary,14,Color("9fb4c4"))
				txt(p+Vector2(17,150),"Z  "+game.cfg.guns[index].skill,15,Color(game.cfg.guns[index].tint))
			else:
				txt(p+Vector2(17,123),"长度 / 身高",14,Color("9fb4c4"))
				txt(p+Vector2(17,150),"%.1f%%"%(Art.LENGTH_RATIO[i]*100),19,Art.COLOR[i])
			draw_line(p+Vector2(114,heel+1),p+Vector2(380,heel+1),Color("526777"),1.)
			for j in 2:
				var foot=p+Vector2(157+j*145,heel)
				var k=board.gait if j else 0
				s.face=game.ground(Vector2.from_angle(board.facing*j*PI/4)).angle()
				s.motion=["idle","walk","side","back","sneak","run","idle"][k]
				s.duck=1. if k==4 else 0.
				s.field.dash_dir=Vector2.from_angle(s.face)
				s.field.dash=maxf(.0,game.field.DASH_TIME-fposmod(s.time,.62)) if k==6 else 0.
				draw_hero(foot)
		sheets=classic
		flat=classic_pose

class Lane extends "res://painter.gd":
	var id=0
	var index=0
	var track=0
	var wide=false
	var extent=598
	var fire_count=0
	var hit_count=0
	var point=Vector2.ZERO
	var style=0
	var feet=Vector2(249,154)
	var tone=Color("223645")
	func start(weapon:int,k:int,which:int,format_id:int,suit:=true):
		index=weapon
		track=k
		wide=format_id==2
		extent=1210 if wide else 598
		style=which
		mode(true)
		var w=World.new()
		w.start(225,[0,1,2],[600,0,0,0])
		w.s.nests.clear()
		w.crowd.units.clear()
		w.blocks.clear()
		w.s.field.cars.clear() # Closed range, no parked vehicles on the lanes.
		w.s.player=Vector2.ZERO
		w.s.face=w.ground(Vector2.RIGHT).angle()
		w.testing=true
		w.field.arm()
		var d=w.s.field
		d.freeze=true
		d.safe=true
		d.armor=0
		w.field.equip(index)
		var spec:Dictionary=w.cfg.guns[index]
		if spec.has("owner"):
			var roster=preload("res://hero/roster.gd")
			roster.issue(w,roster.chosen(spec.owner,suit),false)
		id=w.field.model(index)
		if w.field.is_firearm(index):d.types[index]=style
		d.swap_at=-10.
		d.endless=true
		w.s.ammo=w.mag()
		w.s.cd=0.
		w.s.aiming=true
		w.s.aim_set=false
		var dist=282. if id==2 else 309.
		if spec.kind=="tool":dist={"rue":199.,"ratchet":102.,"polaris":238.,"echo":266.}[spec.owner]
		if id==8: dist=102.
		if id==6: dist=548.
		if id==7: dist=713.
		feet=Vector2(249 if not wide else (535 if id==8 else 309),154)
		w.look=Vector2(640,390)-feet
		point=w.ground(Vector2(dist,0.))
		w.crowd.spawn(point,1,false)
		w.crowd.units[0].hp=10000000.
		w.impact.connect(hit_record)
		w.fx.connect(fire_record)
		attach(w)
		ink.apex=62.
		ink.practice=true
		update_rig()
		queue_redraw()
	func hit_record(_e,_g,_t,_d): hit_count+=1
	func fire_record(kind,_p,_d):
		if kind=="explosion" and _p.distance_to(point)<_d.x: hit_count+=1
		if kind in ["shot","throw","rocket","slash","tool_rue","tool_ratchet","tool_polaris","tool_echo"]:fire_count+=1
	func step(auto_move:bool):
		var s=game.s
		var t=posmod(s.tick,150)
		if t==0:
			s.player=Vector2.ZERO
			s.vel=Vector2.ZERO
		var fire=t>=13 and t<[71,58,79,60,80,67,72,48,75][id]
		var spec:Dictionary=game.field.gun()
		if spec.kind=="tool":
			fire=(t>=7 and t<34) if spec.owner=="polaris" else (t>=38 and t<65)
			if t==97:
				# Every 150-tick repeat is an independent demonstration.
				s.field.special=0.
				if spec.owner=="rue":s.hp=43.
				if spec.owner=="ratchet":
					game.actor().duty.stock=2
					game.field.add_car(0,point)
					s.field.cars.back().hp=20.
				game.field.special()
				if spec.owner=="ratchet":s.field.cars.pop_back()
		if t==98 and game.field.is_firearm(index):
			s.ammo=0
			s.field.endless=false
			s["reload"]=.78
		if t==149:
			s.field.endless=true
			s.ammo=game.mag()
			s["reload"]=0.
			s.cd=0.
		var input={"move":Vector2.ZERO,"fire":fire,"aiming":true,"aim":game.iso(point-s.player)-Vector2(0,54)}
		if id==6 or spec.get("owner")=="polaris":input.aim.y+=54
		if auto_move and id<6:
			input.move=Vector2.UP if t<18 or t>115 else (Vector2.DOWN if t>43 and t<91 else Vector2.ZERO)
		game.advance(1./60,input)
		animate(1./60)
		kick=Vector2.ZERO
	func _draw():
		if game==null: return
		var s=game.s
		var color=Color(game.field.gun().tint) if game.field.gun().has("owner") else Art.COLOR[id]
		draw_rect(Rect2(0,0,extent,177),tone)
		for j in 9:
			var x=130*j
			draw_line(Vector2(x,0),Vector2(x,177),Color("c1edff0a"))
		for j in 5: draw_line(Vector2(0,39*j),Vector2(extent,39*j),Color("c1edff0a"))
		draw_rect(Rect2(0,150,extent,27),Color("172633"))
		for j in 14:
			draw_line(Vector2(196+j*83,150),Vector2(180+j*83,177),Color("6f8c9d25"),1,true)
		draw_line(Vector2(0,150),Vector2(extent,150),Color("6f91a05a"),1.)
		var target=game.screen(point)
		draw_line(target-Vector2(0,121),target,Color("c8deea30"),1)
		draw_line(target-Vector2(51,54),target+Vector2(51,-54),Color("b9d2df26"))
		shadow(target,28)
		draw_rect(Rect2(target.x-3,target.y-37,6,36),Color("0f1a25"))
		draw_rect(Rect2(target.x-22,target.y-4,44,6),Color("435b70"))
		var center=target-Vector2(0,54)
		draw_circle(center,32,Color("121f2c"),true,-1,true)
		draw_circle(center,29,Color("526679"),false,2,true)
		draw_circle(center,22,Color("9ab8c7"),false,1,true)
		draw_circle(center,14,Color("597684"),false,2,true)
		draw_circle(center,6,Color("f87b5f"),true,-1,true)
		for which in 4:
			var ray=Vector2.from_angle(which*PI/2)
			draw_line(center+ray*22,center+ray*35,Color("acb9c4"),1.5)
		draw_hero(game.screen(s.player))
		if s["reload"]>0:
			draw_rect(Rect2(329,104,95,3),Color("628396"))
			draw_rect(Rect2(329,104,(1.-s["reload"]/.78)*95,3),color)
			txt(Vector2(329,91),"装填演示",14,color)
		ink.draw_ink(self)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(0,0,184,177),Color("152534"))
		draw_rect(Rect2(0,0,4,177),color)
		txt(Vector2(19,32),"%02d    %s"%[index+1,game.cfg.guns[index].name],19,Color("ffffff"))
		var owner_id:String=game.cfg.guns[index].get("owner","")
		if owner_id!="":
			var card=preload("res://hero/identity.gd")
			card.icon(self,owner_id,0,Rect2(16,38,142,64))
			txt(Vector2(19,129),card.Roster.member(owner_id),16,Color(card.Roster.read(owner_id).color))
		else:
			Art.icon(self,id,Rect2(20,45,144,55),Color.WHITE,s.time-s.field.fired_at,clampf(s["reload"]/.78,0,1),game.field.skin(index))
			txt(Vector2(19,129),Art.SHORT[id],16,color)
		var subtitle=game.cfg.ammo[style].name if id<6 else ["引信与落点","尾焰与爆炸","弧形挥击"][id-6]
		var feed=game.field.ammo_color(style) if id<6 else color
		if game.field.is_tool(index):
			feed=color
			subtitle=game.field.gun().primary+"  ·  Z "+game.field.gun().skill
		draw_circle(Vector2(24,153),4,feed,true,-1,true)
		txt(Vector2(36,158),subtitle,14,feed)
		if wide:
			txt(Vector2(1060,38),"命中   %02d"%hit_count,16,Color("a2dae9"))
			if not s.field.blasts.is_empty(): txt(Vector2(1060,68),"%.2f 秒"%s.field.blasts[0].left,15,GOLD)
		draw_set_transform(Vector2.ZERO)

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	comparison=Comparison.new()
	comparison.board=self
	add_child(comparison)
	for j in 6:
		var holder=Control.new()
		holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
		holder.clip_contents=true
		add_child(holder)
		var lane=Lane.new()
		holder.add_child(lane)
		lanes.append(lane)
	restart()
func restart():
	fraction=0.
	clock=0
	var c=comparison.game.cfg
	rows.clear()
	if layout==1:
		for t in c.ammo.size():
			for gun in [1,3]: rows.append([gun,t])
	else:
		for i in c.guns.size():
			if team_only and layout in [0,3] and not c.guns[i].has("owner"):continue
			var main:bool=c.guns[i].kind in ["gun","tool"]
			if layout==3 or (layout==0 and main) or (layout==2 and not main):
				rows.append([i,ammo])
	var count=[6,6,3,9][layout]
	pages=ceili(rows.size()/float(count))
	sheet=clampi(sheet,0,pages-1)
	active_count=mini(count,rows.size()-sheet*count)
	comparison.visible=layout==3
	comparison.prepare_poses()
	comparison.queue_redraw()
	for j in 6:
		var lane=lanes[j]
		var holder=lane.get_parent()
		holder.visible=layout!=3 and j<active_count
		if not holder.visible:
			if lane.rig:lane.rig.render_target_update_mode=SubViewport.UPDATE_DISABLED
			continue
		holder.position=Vector2(35+(j%2)*612 if layout!=2 else 35,88+185*(int(j/2) if layout!=2 else j))
		holder.size=Vector2(1210 if layout==2 else 598,177)
		var row=rows[sheet*count+j]
		lane.hit_count=0
		lane.fire_count=0
		lane.start(row[0],j,row[1],layout,team_suit)
func tick():
	clock+=1
	if layout==3:
		comparison.queue_redraw()
		return
	for i in active_count:
		var v=lanes[i]
		var prev=v.fire_count
		v.step(motion)
		if v.fire_count!=prev and not muted and (i==(int(clock/150)%active_count) or layout==2):
			sound.emit(100+v.index if v.game.field.is_tool(v.index) else v.id)
func advance():
	if stopped: return
	fraction+=step_rate
	while fraction>=1.:
		fraction-=1.
		tick()
