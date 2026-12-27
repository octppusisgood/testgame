extends RefCounted
## Pre-deployment photo, uniform and live equipment viewer. Owns a disposable
## preview world so trying clothes cannot touch an active run or a locker.
const R=preload("res://hero/roster.gd")
const Badge=preload("res://hero/identity.gd")
const World=preload("res://world.gd")
const Pose=preload("res://hero/rig.gd")
const Bench=preload("res://hero/display.gd")
const PANEL=Rect2(288,91,408,548)
const MINT=Color("73ebd7")
const INK=Color("0b1a25")
const LIGHT=Color("f1f4ed")
const PALE=Color("bdd0d7")
const FAINT=Color("96afb7")
const EDGE=Color("29424e")
const SLOT=Color("152d39")
const GOLD=Color("ffcf61")
const PREFS="user://operatives.cfg"
var app:WeakRef
var a:
	get:return app.get_ref()
var origin:=""
var textures:={}
var pick:=0
var ops:=false
var detail:=0
var kind:=0
var stance:=0
var stage:=0
var yaw:=.67
var gun_yaw:=1.43
var dragging:=false
var row:Dictionary
var tint:Color
var actor
var bench
var scene
var clock:=0.
var hint:=""
var prefs:=ConfigFile.new()
var preference_file:=PREFS
var mouse:=Vector2.ZERO
var from_prior:=false

func attach(game):
	app=weakref(game)
	if game.profile_root!="user://profiles":
		preference_file=game.profile_root.get_base_dir().path_join("operatives.cfg")
	if prefs.load(preference_file)==OK:
		var id=prefs.get_value("loadout","id","sparrow")
		if id in R.IDS:game.selected_agent=R.chosen(id,prefs.get_value("uniform",id,false)==true)

func open():
	if a.page not in ["desk","prepare","home","radio"] or a.view.visible or a.batch_active:return
	if a.in_room and (a.link.phase not in ["room","offline"] or a.link.locked_seat(a.link.party_id)):return
	origin=a.page
	var selected:Dictionary=a.selected_agent
	if a.in_room and a.link.phase=="room":selected=a.link.room[a.link.party_id]
	pick=R.IDS.find(R.tag(selected))
	ops=R.outfit(selected)
	kind=0
	stance=0
	stage=0
	detail=0
	dragging=false
	hint=""
	from_prior=not a.in_room and not a.db.data.active.is_empty()
	if a.get_viewport().gui_get_focus_owner():a.get_viewport().gui_get_focus_owner().release_focus()
	a.change("operatives")
	if a.lobby:a.lobby.change_form()
	if a.memo:a.memo.hide()
	if a.finder:a.finder.hide()
	refresh()

func dispose():
	if is_instance_valid(actor):actor.queue_free()
	if is_instance_valid(bench):bench.queue_free()
	actor=null
	bench=null
	scene=null
	textures.clear()
	dragging=false

func close(apply:bool):
	if apply:
		var next:=R.chosen(row.id,ops)
		if a.in_room and not a.link.change_agent(next):
			hint="当前席位已锁定"
			return
		a.selected_agent=next
		prefs.set_value("loadout","id",row.id)
		prefs.set_value("uniform",row.id,ops)
		if prefs.save(preference_file)!=OK:a.status="本次已选择，暂时无法写入偏好"
	dispose()
	if origin=="radio":
		a.change("radio")
		a.lobby.change_form()
	elif origin=="prepare":
		a.change("prepare")
	elif origin=="desk":
		a.go("desk")
	else:
		a.change("home")
		if apply and not from_prior:a.action("enter")
	a.queue_redraw()

func texture(index:int,suit:bool)->Texture2D:
	var path:=R.path(R.IDS[index],suit)
	if not textures.has(path):textures[path]=load(path)
	return textures[path]

func select(index:int):
	if index==pick:return
	pick=posmod(index,R.IDS.size())
	# Keep the current outfit family when comparing teammates.
	refresh()

func refresh():
	row=R.read(R.IDS[pick])
	tint=Color(row.color)
	dragging=false
	hint=""
	a.buttons.clear()
	if kind>0:
		if scene==null:
			scene=World.new()
			scene.start(717,[0,1,2],[])
			scene.s.field.armor=0
			scene.s.field.worn={}
		R.issue(scene,R.chosen(row.id,ops))
		var d:Dictionary=scene.s.field
		d.imprint.clear()
		d.imprint["fa_"+row.id]=scene.field.VoidWeapon.rules.thresholds[stage]
		if kind==3:
			if not bench:
				bench=Bench.new()
				a.add_child(bench)
				bench.size=Vector2i(936,432)
			bench.yaw=gun_yaw
			bench.show_weapon(scene,d.weapon,stage)
		else:
			if not actor:
				actor=Pose.new()
				a.add_child(actor)
				actor.render_target_update_mode=SubViewport.UPDATE_DISABLED
			tick(0.)
	a.queue_redraw()

func tick(dt:float):
	if kind not in [1,2] or actor==null:return
	clock+=dt
	var s:Dictionary=scene.s
	var d:Dictionary=s.field
	s.time=clock
	var run:=stance==1 and kind==1
	s.vel=Vector2.from_angle(PI*.25-yaw)*259. if run else Vector2.ZERO
	s.face=PI*.25-yaw
	s.phase=clock*9.3 if run else 0.
	s.motion="run" if run else "idle"
	s["reload"]=0.
	s.pitch=0.
	d.fired_at=-10.
	d.fired_id=-1
	d.cast_at=-10.
	scene.actor().instrument={"special_at":-60.}
	if stance==2 and kind==1:
		var period:=maxf(.16,row.weapon.cooldown)
		d.fired_at=clock-fmod(clock,period)
		d.fired_id=d.weapon
	elif stance==3 and kind==1:
		if row.weapon.get("kind")=="tool":scene.actor().instrument.special_at=clock-fmod(clock,1.08)
		else:s["reload"]=maxf(0.,float(row.weapon.reload)-fmod(clock,float(row.weapon.reload)+.55))
	actor.update_character(scene)
	if kind==2:
		var mid:Vector3=actor.poses[actor.ids.head].origin*actor.stature+Vector3.UP*.011
		actor.camera.position=mid+Vector3(0,1.7,7.)
		actor.camera.look_at(mid)
		actor.camera.size=.744*actor.stature
	else:
		actor.camera.position=Vector3(0,1.58,7.4)
		actor.camera.look_at(Vector3(0,.903,0))
		actor.camera.size=2.27+.38*pow(absf(sin(yaw)),5)*float(pick in [1,3,4,5])
	actor.render_target_update_mode=SubViewport.UPDATE_ONCE
	a.queue_redraw()

func press(key:String,value:=0):
	match key:
		"pick":select(value)
		"look":
			ops=value==1
			refresh()
		"kind":
			kind=value
			if value==2:yaw=.12
			if value==1:yaw=.52 if row.weapon.get("kind")=="tool" else -.58
			refresh()
		"record":detail=value
		"partner":select(R.IDS.find(row.partner))
		"stance":stance=value;clock=0.
		"stage":stage=value;refresh()
		"rot":rotate_by(value*PI/4.)
		"trial":
			if origin in ["home","prepare"] and not a.in_room and not a.exercise:
				a.exercise=preload("res://hero/trial.gd").new()
				a.exercise.begin(a,R.chosen(row.id,ops),stage)
		"ok":close(true)
		"back":close(false)
	a.queue_redraw()

func rotate_by(amount:float):
	if kind==3:
		gun_yaw=wrapf(gun_yaw+amount,-PI,PI)
		bench.yaw=gun_yaw
		bench.refresh()
	else:yaw=wrapf(yaw+amount,-PI,PI)
	a.queue_redraw()

func input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:close(false)
			KEY_P:press("trial")
			KEY_ENTER,KEY_KP_ENTER:close(true)
			KEY_LEFT,KEY_UP:select(pick-1)
			KEY_RIGHT,KEY_DOWN:select(pick+1)
			KEY_TAB:press("look",int(not ops))
			KEY_A:if kind>0:rotate_by(-PI*.25)
			KEY_D:if kind>0:rotate_by(PI*.25)
			KEY_SPACE:press("kind",(kind+1)%4)
			_:
				if event.keycode>=KEY_1 and event.keycode<=KEY_6:select(event.keycode-KEY_1)
		a.get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var pos:Vector2=a.make_input_local(event).position
		if not event.pressed:dragging=false;return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			select(pick+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		for b in a.buttons:
			if b[0].has_point(pos) and b[1].begins_with("agent_"):
				press(b[1].trim_prefix("agent_"),b[2])
				a.get_viewport().set_input_as_handled()
				return
		if kind>0 and PANEL.has_point(pos):dragging=true
	elif event is InputEventMouseMotion:
		if dragging and kind>0:rotate_by(a.make_input_local(event).relative.x*.012)
		a.queue_redraw()

func word(x:float,y:float,s:String,px:=16,c:=LIGHT,bold:=false,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	a.draw_string(a.bold if bold else a.font,Vector2(x,y),s,align,width,px,c)
func center(r:Rect2,t:String,px:int,col:Color,bold:=false):
	word(r.position.x,r.get_center().y+px*.35,t,px,col,bold,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
func paragraph(x:float,y:float,s:String,px:int,col:Color,w:float,lead:int):
	var line:=""
	var total:=0.
	for letter in s:
		var glyph:float=a.font.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if total+glyph>w and letter not in "，。！、？』）”":
			word(x,y,line,px,col)
			line=""
			total=0.
			y+=lead
		line+=letter
		total+=glyph
	word(x,y,line,px,col)
func box(r:Rect2,c:Color):
	a.draw_rect(r,c)
func line(p:Vector2,q:Vector2,c:Color,w:=1.):
	a.draw_line(p,q,c,w,true)

func click(r:Rect2,key:String,n:=0)->bool:
	a.buttons.append([r,"agent_"+key,n])
	return r.has_point(mouse)
func tab(r:Rect2,s:String,key:String,n:int,on:bool,px:=16):
	var hot:=click(r,key,n)
	box(r,tint if on else (Color("305363") if hot else Color("172f3e")))
	if hot and not on:a.draw_rect(r,tint,false,1.5)
	center(r,s,px,INK if on else LIGHT,on)
func corners(r:Rect2):
	for i in [-1,1]:
		for j in [-1,1]:
			var u:=r.get_center()+r.size*.5*Vector2(i,j)
			line(u,u-Vector2(15*i,0),tint,2)
			line(u,u-Vector2(0,15*j),tint,2)

func draw():
	mouse=a.get_local_mouse_position()
	a.buttons.clear()
	box(Rect2(0,0,1280,720),Color("091925"))
	for i in 24:
		line(Vector2(768+i*32,0),Vector2(348+i*32,720),Color("19304152"))
	box(Rect2(0,0,1280,71),Color("102632"))
	box(Rect2(0,69,1280,2),EDGE)
	Badge.star(a,Vector2(51,35),21,MINT)
	a.draw_arc(Vector2(51,35),15,0.,TAU,36,MINT,1.3,true)
	word(86,44,"基金会",25,LIGHT,true)
	line(Vector2(191,24),Vector2(184,47),MINT,2.)
	word(211,43,"对位面入侵作战小队",20,PALE,true)
	word(521,42,"干员档案    /    %02d   —   06"%(pick+1),16,FAINT)
	word(831,42,"↑ ↓  选择      Tab  换装      空格  切换视图",15,PALE)
	tab(Rect2(1130,15,123,40),"返回  Esc","back",0,false,15)
	for i in 6:card(i)
	preview()
	profile()

func card(i:int):
	var r:=Rect2(26,91+i*101,242,91)
	var hover:=click(r,"pick",i)
	var record:=R.read(R.IDS[i])
	var color:=Color(record.color)
	var on:=pick==i
	box(r,Color("254753") if hover else (Color("1c3b48") if on else Color("122b38")))
	var pic:=Rect2(r.position+Vector2(3,0),Vector2(98,91))
	Badge.portrait(a,texture(i,ops),i,pic,true,Color.WHITE if on or hover else Color("cdd7da"))
	box(Rect2(r.position,Vector2(4,91)),color if on else EDGE)
	if on:
		a.draw_rect(r,color,false,1.6)
		Badge.star(a,r.position+Vector2(219,64),7,color)
	var y:=r.position.y
	word(144,y+38,record.call,23,LIGHT,true)
	word(145,y+69,record.role,15,color,true)
	word(230,y+34,R.BADGES[i],13,color if on else FAINT,true)

func preview():
	box(PANEL,Color("142f3c"))
	if kind==0:
		Badge.portrait(a,texture(pick,ops),pick,PANEL)
	else:
		draw_stage()
		if kind==3:show_arm()
		else:show_body()
		for i in [-1,1]:
			var r:=Rect2(299 if i<0 else 645,242 if kind==3 else 337,40,46)
			var hover:=click(r,"rot",i)
			box(r,Color("1f4854") if hover else Color("081821ba"))
			center(r,"‹" if i<0 else "›",31,tint if hover else PALE,true)
	corners(PANEL)
	for j in 4:
		tab(Rect2(288+j*103,651,99,36),["立绘","3D 模型","面部","专武"][j],"kind",j,kind==j,15)

func draw_stage():
	var c:=PANEL.get_center()
	for j in 12:
		line(Vector2(292,107+44*j),Vector2(692,107+44*j),Color("25434c"))
	for i in 9:line(Vector2(316+i*44,95),Vector2(316+i*44,635),Color("25434c"))
	for i in 3:a.draw_arc(c,152+i*18,0.,TAU,96,Color(tint,.19),1.,true)
	word(308,123,"FI   /   "+R.BADGES[pick],14,tint,true)
	word(544,123,"拖动旋转   A / D",14,FAINT)
	if kind==1:
		var shadow:=PackedVector2Array()
		var ground:Vector2=Vector2(492,359)+Vector2.DOWN*float(actor.camera.unproject_position(Vector3.ZERO).y-actor.size.y*.5)*463./actor.size.y
		for j in 40:shadow.append(ground+Vector2.from_angle(j*TAU/40.)*Vector2(91,10))
		a.draw_colored_polygon(shadow,Color("07121c88"))

func show_body():
	var size:=Vector2(actor.size)
	var area:=Vector2(406,466) if kind==2 else Vector2(406,463)
	var extent:=area*size.x/area.y
	a.draw_texture_rect_region(actor.get_texture(),Rect2(Vector2(492,359)-area*.5,area),Rect2((size-extent)*.5,extent))
	if kind==1:
		var tool:bool=row.weapon.get("kind")=="tool"
		if tool and stance>=2:
			var point:Vector2=Vector2(492,359)+(actor.camera.unproject_position((actor.poses[actor.ids.weapon]*actor.weapon.Housing)*actor.stature)-size*.5)*area.y/size.y
			var delta:float=clock-(scene.s.field.fired_at if stance==2 else scene.actor().instrument.special_at)
			if PANEL.grow(-46).has_point(point) and delta>=0. and delta<.39:
				var t:=delta/.39
				var ink=preload("res://hero/instrument_ink.gd")
				match row.id:
					"rue":
						if stance==2:ink.zap(a,point+Vector2(-26,0),point+Vector2(26,0),delta,Color(tint,1.-t))
						else:ink.Field.cross_at(a,point-Vector2(0,42.*t),11.,Color(tint,1.-t))
					"ratchet":
						if stance==2:ink.scatter(a,point,t,tint)
						else:ink.cogs(a,point,t,tint)
					"polaris":ink.Field.brackets(a,point-Vector2(0,t*29.),13.+16.*t,Color(tint,1.-t))
					"echo":
						for j in 3:a.draw_arc(point,5.+j*6.+22.*t,0.,TAU,22,Color(tint,1.-t),1.9,true)
		elif stance==2:
			var pose:Transform3D=actor.poses[actor.ids.weapon]
			var muzzle:Vector3=(pose*actor.weapon.Muzzle)*actor.stature
			var xy:Vector2=actor.camera.unproject_position(muzzle)
			var point:=Vector2(492,359)+(xy-size*.5)*area.y/size.y
			var d:Vector2=xy.direction_to(actor.camera.unproject_position(muzzle+pose.basis.z))
			var delta:float=clock-scene.s.field.fired_at
			if PANEL.grow(-14).has_point(point) and delta>=0. and delta<.134 and pose.basis.z.z>-.62:
				preload("res://hero/attack_ink.gd").muzzle(a,point,d,scene.field.model(scene.s.field.weapon),delta,tint)
				a.draw_circle(point,11.*(1.-delta/.134),Color(tint,.27),true,-1,true)
				a.draw_circle(point,6.*(1.-delta/.134),Color("fff7cf"),true,-1,true)
		var labels:=["警戒","跑步",row.weapon.primary,row.weapon.skill] if tool else ["警戒","跑步","射击","换弹"]
		for i in 4:tab(Rect2(307+i*94,592,87,34),labels[i],"stance",i,i==stance,14)
	else:center(Rect2(290,591,404,41),row.name+"    /    "+row.trait,14,LIGHT)
func show_arm():
	var gun:Dictionary=row.weapon
	word(312,186,gun.name,32,LIGHT,true)
	word(314,217,gun.type,17,tint)
	var tex:Texture2D=bench.get_texture()
	var dim:=Vector2(393.,393./tex.get_size().aspect())
	a.draw_texture_rect(tex,Rect2(Vector2(492,355)-dim*.5,dim),false)
	var tool:bool=gun.get("kind")=="tool"
	var labels:=["基础伤害","触及距离","动作间隔"] if tool else ["基础伤害","弹匣","换弹"]
	var stats=["%d"%gun.damage,"%d"%gun.reach,"%.2f s"%gun.cooldown] if tool else ["%d"%gun.damage+("×%d"%int(gun.pellets) if gun.get("pellets",1)>1 else ""),"%d"%gun.mag,"%0.2f s"%gun["reload"]]
	for j in 3:
		center(Rect2(303+j*126,459,126,28),labels[j],15,PALE)
		center(Rect2(303+j*126,486,126,35),stats[j],22,LIGHT,true)
	word(308,557,"异化外观预览",14,FAINT)
	for i in 5:tab(Rect2(307+i*75,576,69,40),["原型","轻度","中度","高度","完全"][i],"stage",i,i==stage,14)


func profile():
	box(Rect2(718,91,535,449),Color("0e2330ee"))
	box(Rect2(718,91,5,62),tint)
	word(743,139,row.call,40,LIGHT,true)
	word(850,135,row.name+"  /  %d 岁"%row.age,18,PALE)
	for i in 3:tab(Rect2(1022+i*70,106,65,36),["作战","履历","小队"][i],"record",i,detail==i,15)
	word(744,175,row.role+"   /   "+row.job,17,tint,true)
	word(744,213,"「 "+row.voice+" 」",18,LIGHT,true)
	line(Vector2(744,232),Vector2(1227,232),EDGE)
	if detail==2:
		word(744,265,"建队档案    /    失效的撤离令",18,tint,true)
		paragraph(744,299,"第一处裂隙出现时，六台车载电台同时收到了撤离令。签名属于一年前解散的救援队。顾砚秋切断自动调度，用手摇电话逐个找回队员。基金会由此成立对位面入侵作战小队。",16,PALE,465,25)
		var mate:=R.read(row.partner)
		line(Vector2(744,393),Vector2(1227,393),EDGE)
		var slot:=Rect2(744,404,481,43)
		var hot:=click(slot,"partner")
		box(slot,Color("28465a") if hot else Color("162e3c"))
		Badge.portrait(a,texture(R.IDS.find(row.partner),ops),R.IDS.find(row.partner),Rect2(744,404,53,43),true)
		word(813,432,"联络搭档    /    "+mate.call+"   ·   "+mate.job,16,Color(mate.color),true)
		word(1144,431,"查看  →",15,LIGHT)
		paragraph(744,475,row.contact,16,PALE,465,25)
	elif detail==1:
		word(744,265,row.trait,18,tint,true)
		paragraph(744,305,row.bio,16,PALE,465,26)
		word(744,414,"小队手记",17,tint,true)
		paragraph(744,449,row.bond,16,PALE,468,26)
	else:
		var key:String=a.key_hint(KEY_5)
		box(Rect2(743,251,39,31),tint)
		center(Rect2(743,251,39,31),key,15,INK,true)
		word(795,275,row.skill,22,LIGHT,true)
		word(1033,273,"干员专技    ·    %d 秒冷却"%row.recast,15,tint,true,194,HORIZONTAL_ALIGNMENT_RIGHT)
		paragraph(744,309,row.desc,16,PALE,467,25)
		line(Vector2(744,356),Vector2(1227,356),EDGE)
		var rect:=Rect2(739,360,496,114)
		if click(rect,"kind",3):box(rect,Color("28465a8c"))
		var gun:Dictionary=row.weapon
		word(744,390,"专武   /   "+gun.name,20,tint,true)
		word(896,389,gun.type,15,PALE)
		Badge.icon(a,row.id,stage,Rect2(1096,360,129,52))
		if gun.get("kind")=="tool":
			paragraph(744,421,"左键  "+gun.primary+"   "+gun.description,15,LIGHT,474,21)
			box(Rect2(739,457,491,71),Color("192f3c"))
			word(751,477,a.key_hint(KEY_Z)+"   "+gun.skill+"    ·    冷却 %d 秒"%gun.cooldown_skill,14,tint,true)
			paragraph(751,498,gun.explain,14,PALE,465,19)
		else:
			paragraph(744,429,gun.description,16,LIGHT,467,25)
			box(Rect2(739,480,491,43),Color("192f3c"))
			word(754,507,row.hint,15,PALE,false,467)
	tab(Rect2(718,555,262,53),"原服   /   "+row.outfit,"look",0,not ops,16)
	tab(Rect2(990,555,263,53),"制服   /   "+row.suit,"look",1,ops,16)
	var label="确认出战    →    出发准备" if origin=="home" and not from_prior else ("设为下局干员" if from_prior else "确认选择")
	if origin=="radio":label="确认选择    →    返回联机"
	var ready:bool=origin in ["home","prepare"] and not a.in_room
	var go:=Rect2(718,627,535,60)
	if ready:
		var level:String=preload("res://void_weapon.gd").LABEL[stage]
		tab(Rect2(718,627,193,60),"试训   ·   "+level+"    P","trial",0,false,18)
		label="出发准备" if origin=="home" and not from_prior else label
		go=Rect2(921,627,332,60)
	var hover:=click(go,"ok")
	box(go,GOLD.lightened(.21) if hover else GOLD)
	Badge.star(a,Vector2(go.position.x+32,657),13,INK)
	word(go.position.x+62,664,label,20,INK,true)
	word(1100,663,"Enter   ↵",17,INK,true,119,HORIZONTAL_ALIGNMENT_RIGHT)
	if hint!="":word(741,710,hint,14,GOLD)
	elif from_prior:word(741,710,"续玩保留原干员、服装、武器和冷却。",14,FAINT)

