extends "res://ui/drawers.gd"

const Badge=preload("res://hero/identity.gd")
var vitals_bottom:=0.

func draw():
	prepare()
	var tray_open=a.page in ["camp","build"]
	var side=a.page!="play" and not tray_open
	vitals()
	if not side: radar()
	if tray_open: tray()
	else:
		weapon()
		quickbar()
		if side: drawer()
	if side: inspection()
	notices(side,tray_open)
	if (d.get("operator_trial",false) or d.get("perception_trial",false)) and a.page=="play" and a.exercise:a.exercise.ui(self)
	context(side,tray_open)
	hint_box()
	if not over(cur):
		var color=GOLD if a.view.hit_timer>0 or a.view.placing>=0 else Color.WHITE
		if a.view.placing>=0 and a.view.placing_feedback.get("why","")!="": color=CORAL
		a.draw_arc(cur,8,0,TAU,24,INK,3.5,true)
		a.draw_arc(cur,8,0,TAU,24,color,1.65,true)
		circle(cur.x,cur.y,1.7,color)

func inspection():
	if a.page=="arms" and a.tab==1 and a.inspection and a.edit_slot>=0:
		var i:int=d.slots[a.edit_slot]
		if i<0 or a.inspection.last_id!=w.cfg.guns[i].key:return
		var r:=Rect2(18,158,286,220)
		zones.append(r)
		bevel(r,Color("122032ee"),9,EDGE)
		caption(32,182,w.cfg.guns[i].name,16,GOLD,true)
		var training:bool=a.void_training()
		var level:int=f.phase(i) if a.void_preview<0 else a.void_preview
		right(148,182,138,("训练  ·  " if training else ("当前  ·  " if a.void_preview<0 else "预览  ·  "))+Imprint.LABEL[level],13,Imprint.TINT[level])
		a.draw_texture_rect(a.inspection.get_texture(),Rect2(23,187,274,118),false)
		for j in range(0 if training else -1,5):
			press(27+(j*54 if training else (j+1)*45),305,51 if training else 42,29,"当前" if j<0 else Imprint.LABEL[j],"void_preview",j,level==j if training else a.void_preview==j,true,-1,ICE if j<0 else Imprint.TINT[j],"切换训练武器的实战阶段" if training else "只预览外观，不改变异化进度")
		caption(31,360,"实际进度  ·  "+Imprint.status(f.charge(i)),13,Imprint.TINT[f.phase(i)],false,263)
	elif a.page=="pack" and a.view.use_rig and d.riding<0 and d.inside<0:
		var r:=Rect2(18,158,218,224)
		zones.append(r)
		bevel(r,Color("122032ec"),9,EDGE)
		caption(32,183,"当前穿戴",15,GOLD,true)
		right(132,183,88,"%d 件"%d.worn.size(),13,ICE)
		a.draw_texture_rect_region(a.view.rig.get_texture(),Rect2(22,190,210,188),Rect2(99,120,570,510))

func duty_bar(y:int)->int:
	var who:Dictionary=Badge.Roster.read(actor.agent_id)
	var k:Dictionary=actor.duty
	var accent:=Color(who.color)
	var t:float=s.time
	var recall:bool=w.Duty.second(actor,t)
	var busy:bool=k.stop>t
	var can:bool=(recall or t>=k.ready) and s.hp>0. and d.inside<0 and d.riding<0
	var status:="就绪" if t>=k.ready else "%.1f s"%(k.ready-t)
	if busy:status=("返回 " if recall else "生效 ")+"%.1f s"%(k.stop-t)
	elif who.id=="ratchet":status="件 %d  ·  "%k.stock+status if k.stock>0 else "回收 %d / 6"%k.progress
	elif who.id=="rue" and actor.get("instrument",{}).get("pulses",0)>0:status="%d/3  ·  "%actor.instrument.pulses+status
	if d.riding>=0 or d.inside>=0:status="下车后使用" if d.riding>=0 else "室外使用"
	var r:=Rect2(18,y,279,34)
	zones.append(r)
	var tip:String=who.name+"  /  "+who.role+"     "+who.skill+"  ·  %d 秒冷却"%who.recast+"\n"+short_lines(who.desc)
	tip+="\n"+short_lines(who.weapon.name+"  ·  "+who.weapon.description)
	if who.weapon.get("kind")=="tool":tip+="\n"+short_lines(key(KEY_Z)+"  "+who.weapon.skill+"  ·  "+who.weapon.explain)
	var hot:=register(r,"agent_cast",0,can,tip)
	bevel(r,HOVER if hot else GLASS,6,accent if hot else EDGE)
	bevel(Rect2(25,y+5,31,23),accent if can else TILE,4)
	center(25,y+22,31,key(KEY_5),14,INK if can else SOFT,true)
	caption(64,y+22,who.call+"  ·  "+who.skill,14,accent,true,124)
	right(185,y+22,101,status,13,accent if can or busy else SOFT,true)
	if busy or k.ready>t:
		meter(25,y+31,264,2,(k.stop-t)/who.duration if busy else 1.-(k.ready-t)/who.recast,accent)
	y+=39
	var command:float=s.get("command_until",0.)-t
	var radar:float=s.get("survey_until",0.)-t
	var buffs:=[]
	if command>0 and not (busy and who.id=="polaris"):buffs.append("统筹减伤 %.1fs"%command)
	if radar>0 and not (busy and who.id=="echo"):buffs.append("测绘共享 %.1fs"%radar)
	if not buffs.is_empty():
		bevel(Rect2(18,y,279 if buffs.size()==2 else 150,24),GLASS,5)
		caption(30,y+17,"    ".join(buffs),13,ICE,true)
		y+=28
	return y

func senses_row(y:int)->int:
	var k:Dictionary=actor.sense
	var v=w.senses.player_by_id.get(w.active_player)
	var exposure:float=v.glow if v!=null else 0.
	var volume:float=clampf(k.loud/790.,0.,1.) if s.time<k.fade else 0.
	var light:bool=k.torch
	var can:bool=s.hp>0 and d.inside<0
	var lamp:="手电"
	if d.riding>=0:
		var c:Dictionary=d.cars[d.riding]
		can=can and not c.fly and f.Fleet.Wear.level(c.hp/f.Fleet.max_hp(c.model))<3
		light=can and w.senses.lights.car_lit(w,c)
		lamp="车灯"
	var left:float=maxf(0.,k.stone-s.time)
	var r:=Rect2(18,y,279,34)
	zones.append(r)
	bevel(r,GLASS,6,EDGE)
	var tip:="站位亮度  %d%%    /    近期声响  %d%%\n光照影响视距，冲刺与车轮还会引起震动。\n静步能减轻脚步声，雨声只会掩盖听觉。"%[roundi(exposure*100.),roundi(volume*100.)]
	register(Rect2(18,y,116,34),"",0,false,tip)
	var hue=GOLD if exposure>.42 else ICE
	for i in 2:
		var x:=26+54*i
		var val:=exposure if i==0 else volume
		var color=hue if i==0 else (CORAL if volume>=.64 else ICE)
		caption(x,y+22,"光" if i==0 else "声",13,color,true)
		for j in 5:
			var h=4+j*2
			box(x+17+5*j,y+23-h,3,h,color if val>.001+j*.20 else EDGE)
	var focus=register(Rect2(133,y+2,80,30),"hand_lamp",0,can,"切换"+lamp+"   ·   光束会被掩体阻挡\n照亮前方也会让自己更容易被发现。")
	keyboard_chip(135,y+7,key(KEY_6),23,GOLD if light else SOFT)
	caption(163,y+22,lamp,13,GOLD if light else (ICE if focus else SOFT),light)
	var ready:bool=left<=0. and d.riding<0 and d.inside<0 and s.hp>0
	focus=register(Rect2(209,y+2,88,30),"cast_stone",0,ready,"朝指针投石   ·   冷却 7 秒\n引怪调查落点，遇到墙壁会在墙前落下。\n点击这里会沿上次朝向投掷。")
	keyboard_chip(209,y+7,key(KEY_7),23,ICE if ready else SOFT)
	caption(237,y+22,"%.1fs"%left if left>0. else "投石",13,GOLD if focus else (ICE if ready else SOFT),ready)
	if left>0.:meter(212,y+31,74,2,1.-left/w.senses.ROCK_COOLDOWN,ICE)
	return y+39

func vitals():
	plate(Rect2(18,16,279,93),GLASS,10)
	box(29,16,57,3,GOLD)
	bevel(Rect2(28,26,61,64),Color("374856"),7)
	if actor.has("duty") and a.has_method("agent_photo"):
		Badge.portrait(a,a.agent_photo(actor),Badge.Roster.IDS.find(actor.agent_id),Rect2(28,26,61,60),true)
	else:a.draw_texture_rect_region(Portrait,Rect2(28,26,61,64),Rect2(108,7,115,121))
	bevel(Rect2(28,84,61,19),GOLD,4)
	center(29,98,59,"LV. %d"%actor.level,13,INK,true)
	var values=[s.hp,s.stamina,s.hunger]
	var maxes=[w.life(),f.endurance(),100.]
	for i in 3:
		var y=32+22*i
		var tint=[CORAL,ICE,GOLD][i]
		glyph([39,40,26][i],99,y-6,16,tint)
		meter(120,y,122,6,values[i]/maxes[i],tint,5)
		right(246,y+8,38,ceili(values[i]),14,TEXT,true)
	meter(101,94,181,3,float(actor.xp)/(25+actor.level*5),SKY)
	var y=115
	if a.page=="play" and actor.has("duty"):y=duty_bar(y)
	if a.page=="play" and actor.has("sense") and not collapsed:y=senses_row(y)
	if a.page in ["build","camp"]:
		bevel(Rect2(18,y,279,38),GLASS,5)
		weapon_icon(d.weapon,Rect2(27,y+6,63,26),Color.WHITE)
		caption(100,y+25,(f.gun().primary if f.is_tool(d.weapon) else "∞" if f.is_blade(d.weapon) else "%d / %d"%[s.ammo,f.reserve()]),16,GOLD if s.ammo>0 or not f.uses_ammo(d.weapon) else CORAL,true,90)
		right(191,y+24,92,"换弹中" if s["reload"]>0 else (key(KEY_Z)+"  "+f.skill_for(d.weapon) if d.special<=0 else "冷却 %.1fs"%d.special),14,ICE if d.special<=0 else SOFT)
		if s["reload"]>0: meter(28,y+34,253,3,1.-s["reload"]/f.reload_time(),ICE)
		y+=43
	if d.riding>=0:
		var car=d.cars[d.riding]
		var maxhp=f.Fleet.max_hp(car.model)
		var ratio=car.hp/maxhp
		var hue=f.Fleet.health_color(ratio)
		bevel(Rect2(18,y,279,56),GLASS,6)
		glyph(32,28,y+6,20,hue)
		caption(55,y+22,w.cfg.cars[car.model][1],15,TEXT,true,123)
		right(170,y+21,114,"耐久 %d / %d"%[ceili(car.hp),int(maxhp)],14,hue,true)
		meter(31,y+31,168,7,ratio,hue,8)
		meter(31,y+43,168,4,car.fuel*.01,GOLD if car.fuel>=15 else CORAL)
		right(201,y+45,83,"油 %.1f L"%car.fuel,13,GOLD if car.fuel>=15 else CORAL)
		y+=60
	var pull:int=w.energy.pull_left(s)
	var wait:int=w.energy.cooldown(s)
	var scanning:bool=w.energy.sense_left(s)>0
	if a.page=="play" and (scanning or wait>0 or (not collapsed and not w.energy.cells.is_empty())):
		var label="气息感知" if wait>0 else "大范围吸取"
		var state="就绪"
		if wait>0: state="吸取还需 %ds"%ceili(wait/60.)
		if pull>0: state="吸取中 %.1fs"%(pull/60.)
		if scanning: label="未发现能量" if w.energy.sensed.is_empty() else "感知中"
		bevel(Rect2(18,y,230,26),GLASS,5)
		caption(30,y+18,key(KEY_4)+"  "+label,13,ICE,true,109)
		right(138,y+18,98,state,13,ICE if pull>0 or scanning else SOFT)
		if wait>0: meter(26,y+24,213,2,float(pull)/w.energy.PULL_TICKS if pull>0 else 1.-float(wait)/w.energy.RECAST_TICKS,ICE)
		y+=30
	var extra=[]
	if s.hp<.3*w.life(): extra.append("生命垂危    "+key(KEY_1)+" 急救")
	if s.hunger<24: extra.append("饥饿   "+key(KEY_2)+" 进食")
	if d.exposure>0: extra.append("感染 %d%%    %s 血清"%[d.exposure,key(KEY_B)])
	if d.bounty>0: extra.append("警戒 %d    %s 避难"%[d.bounty,key(KEY_I)])
	for msg in extra:
		bevel(Rect2(18,y,279,28),GLASS,5)
		caption(32,y+19,msg,14,CORAL,true,252)
		y+=31
	if a.running!="" or a.fps_on:
		var head=("测试   %02d"%case_index()) if a.running!="" else "监测"
		if d.get("city_demo",false): head="城市漫游"
		var value=head+"    怪物 %d"%w.crowd.units.size()
		if d.safe: value+="    免伤"
		if d.freeze: value+="    冻结"
		if a.fast>1: value+="    ×%d"%a.fast
		bevel(Rect2(18,y,279,53 if a.fps_on else 27),GLASS,5)
		caption(31,y+19,value,13,SOFT,false,251)
		if a.fps_on: caption(31,y+43,"%d FPS      P95   %.1f ms"%[Engine.get_frames_per_second(),a.ms95] if a.metrics.size()>=60 else "正在采集帧时间…",15,ICE,true)
		y+=58 if a.fps_on else 32
	vitals_bottom=y
func case_index()->int:
	if a.entry()[0]==a.running: return a.group_id*6+a.pick+1
	for i in a.Cases.LIST.size():
		for j in 6:
			if a.Cases.LIST[i][j][0]==a.running: return i*6+j+1
	return 0

func radar():
	var r=Rect2(1036,16,226,170)
	plate(r)
	zones.append(r)
	register(r,"toggle_map",0,true,key(KEY_TAB)+"   城区地图")
	glyph(43 if w.night() else (44 if d.weather==2 else 42),1047,23,20,GOLD)
	caption(1073,39,w.Front.phase(w) if w.front24 else "第 %d 天"%w.day(),15,GOLD if w.front24 and w.night() else TEXT,true)
	right(1156,39,93,a.clock(ceil(w.max_time-s.time)),15,SOFT)
	a.map_draw(Vector2(1149,99),.01665,false)
	glyph(37,1049,157,18,ICE)
	caption(1072,172,"%d%%"%roundi(w.signal_power()*100),14,ICE,true)
	caption(1134,172,"能量点 %d"%s.nests.size(),14,TEXT,false,80)
	keyboard_chip(1214,155,key(KEY_TAB),37)
	var core=w.core()
	if core.is_empty(): return
	var danger=s.alarm>0.
	var hue=CORAL if danger else ICE
	bevel(Rect2(1036,192,226,54),GLASS,7)
	glyph(31,1048,198,20,hue)
	caption(1076,214,("受袭  " if danger else "营地  ")+"%d%%"%ceili(core.hp/core.max*100.),14,hue,true)
	right(1158,214,91,"备弹 %d"%s.supply,14,TEXT)
	caption(1049,236,"电力 %d / %d     成员 %d"%[d.load,d.power,d.members.filter(func(m):return m.hp>0).size()],14,SOFT,false,202)

func weapon():
	if d.unarmed:
		var top=624 if collapsed else 549
		plate(Rect2(18,top,267,703-top),GLASS,8)
		box(30,top,79,3,ICE)
		caption(32,top+31,"空手",21,GOLD,true)
		right(96,top+30,174,"左键 / "+key(KEY_F)+"   出拳",15,TEXT)
		meter(31,top+42,240,3,1.-clampf(s.cd/.36,0.,1.),ICE)
		caption(32,top+66,key(KEY_3)+"   取出 "+f.gun().name,15,ICE,true,161)
		right(195,top+66,75,key(KEY_Q)+"  切枪",14,SOFT)
		if not collapsed:
			caption(32,top+98,"%s  急救 %d    %s  食物 %d    %s  雷 ×%d"%[key(KEY_1),actor.bag[3],key(KEY_2),actor.bag[2],key(KEY_H),d.grenades+f.loaded(6)],14,TEXT,false,242)
			caption(32,top+133,"异界能量 %d/%d"%[actor.xp,25+5*actor.level],13,SOFT,false,116)
			right(155,top+133,116,"%s  强化 %d"%[key(KEY_U),actor.credits],14,GOLD if actor.credits>0 else SOFT)
		return
	if collapsed:
		compact_weapon()
		return
	var i=d.weapon
	var other=d.slots[f.next_slot()]
	var hue=f.ammo_color(d.types[i]) if f.is_firearm(i) else (Color(f.gun().tint) if f.is_tool(i) else Art.COLOR[f.model(i)])
	var y=504
	plate(Rect2(18,y,270,199))
	box(30,y,79,3,hue)
	var n:int=f.phase(i)
	var title:String=w.cfg.slot_names[d.active_slot]+"   "+f.gun().name if n==0 else Imprint.LABEL[n]+"异化  "+f.gun().name
	caption(33,y+29,title,15 if n else 17,Imprint.TINT[n] if n else TEXT,true,143)
	weapon_icon(i,Rect2(177,y+8,95,30),Color.WHITE)
	var ammo=w.cfg.ammo[d.types[i]]
	if f.is_firearm(i) and ammo.has("sprite"):
		content_icon(ammo,30,y+41,23)
		caption(59,y+58,f.ammo_label(i),14,hue,false,152)
	else:
		circle(38,y+53,3.5,hue)
		caption(48,y+58,f.ammo_label(i),14,hue,false,163)
	if d.get("proc_until",0.)>s.time:
		bevel(Rect2(19,y-31,171,26),GLASS,4,EDGE)
		caption(31,y-12,"特性  ·  "+d.proc_note,14,ICE,true,153)
	if f.is_firearm(i): right(210,y+58,62,key(KEY_Y)+" 切换",13,SOFT)
	if f.is_tool(i):
		caption(32,y+93,"左键  "+f.gun().primary,18,GOLD,true,151)
		var detail:String="无需弹药"
		match f.gun().owner:
			"rue":detail="救护  %d / 3"%actor.get("instrument",{}).get("pulses",0)
			"ratchet":
				if actor.has("duty"):detail="回收件  %d / 4"%actor.duty.stock
			"polaris":
				if actor.get("instrument",{}).has("pending"):detail="打击在途"
			"echo":detail="追踪  4 秒"
		right(176,y+92,94,detail,14,SOFT)
		meter(32,y+103,237,4,clampf(1.-s.cd/f.gun().cooldown,0.,1.),hue)
	else:
		caption(32,y+94,"%02d"%s.ammo if not f.is_blade(i) else "∞",30,GOLD,true)
		if not f.is_blade(i): caption(95,y+93,"/  %d     备弹  %d"%[f.mag(),f.reserve()],16,SOFT,false,171)
		else: caption(95,y+93,"近战 · 无需弹药",15,SOFT)
		if s["reload"]>0: meter(32,y+103,237,4,1.-s["reload"]/f.reload_time(),ICE)
		else: meter(32,y+103,237,4,float(s.ammo)/maxi(1,f.mag()) if not f.is_blade(i) else 1.,hue,15)
	var state="生效 %.1fs"%d.buff if d.buff>0 else ("冷却 %.1fs"%d.special if d.special>0 else "就绪")
	caption(33,y+130,"%s  %s  %s"%[key(KEY_Z),f.skill_for(i),state],14,ICE if d.buff>0 or d.special<=0 else SOFT,false,154)
	right(189,y+130,84,key(KEY_H)+"  雷 ×%d"%(d.grenades+f.loaded(6)),14,SOFT)
	caption(33,y+154,"%s  %s   ·   %s  急救 %d    %s  食物 %d"%[key(KEY_Q),w.cfg.guns[other].name if other>=0 else "空槽",key(KEY_1),actor.bag[3],key(KEY_2),actor.bag[2]],14,TEXT,false,242)
	caption(33,y+182,"异界能量 %d/%d"%[actor.xp,25+5*actor.level],13,SOFT,false,116)
	caption(151,y+182,key(KEY_3)+"  空手",14,ICE)
	right(155,y+182,118,"%s  强化 %d"%[key(KEY_U),actor.credits],14,GOLD if actor.credits>0 else SOFT)

func compact_weapon():
	var i=d.weapon
	var hue=Art.COLOR[f.model(i)]
	plate(Rect2(18,624,267,79),GLASS,8)
	weapon_icon(i,Rect2(31,633,80,34),Color.WHITE)
	if f.is_tool(i):
		hue=Color(f.gun().tint)
		caption(121,656,"左键   "+f.gun().primary,16,GOLD,true,150)
		meter(30,667,241,4,clampf(1.-s.cd/f.gun().cooldown,0.,1.),hue)
	else:
		caption(127,657,"%02d"%s.ammo if not f.is_blade(i) else "∞",23,GOLD,true)
		if not f.is_blade(i):
			caption(171,656,"/ %d    +%d"%[f.mag(),f.reserve()],14,SOFT,false,104)
		else: caption(171,656,"近战",15,SOFT)
		meter(30,667,241,4,1.-s["reload"]/f.reload_time() if s["reload"]>0 else (s.ammo/float(maxi(1,f.mag())) if not f.is_blade(i) else 1.),ICE if s["reload"]>0 else hue)
	caption(31,692,key(KEY_Z)+"  "+f.skill_for(i)+("   %.1fs"%d.special if d.special>0 else "   就绪"),14,SOFT if d.special>0 else ICE,false,139)
	right(174,692,96,key(KEY_H)+"  雷 ×%d"%(d.grenades+f.loaded(6)),14,SOFT)
func quickbar():
	var shortcut="" if KEY_F10 in a.binds.values() else "   F10"
	if collapsed:
		zones.append(MINI_DOCK)
		plate(MINI_DOCK)
		press(1112,661,102,36,key(KEY_N)+"  建造","dock_open",0,false,true,30,GOLD)
		press(1221,661,34,36,"","compact",0,false,true,48,ICE,"展开工具栏"+shortcut)
		return
	var r=DOCK
	zones.append(r)
	plate(r,Color("0d1925f0"))
	for i in HUD_PAGES.size():
		var x=308+i*91
		var selected=a.page==HUD_PAGES[i]
		var hot=register(Rect2(x,642,87,55),"dock_open",i)
		var tint=GOLD if selected or hot or i==0 else SOFT
		if hot or selected: bevel(Rect2(x,642,87,55),Color("3c382b") if selected else TILE,5)
		elif i>0: box(x-3,650,1,39,EDGE)
		glyph(HUD_ICONS[i],x+9,648,26,tint)
		keyboard_chip(x+48,649,key(HUD_KEYS[i]),28,tint)
		center(x+2,691,82,HUD_LABELS[i],14,TEXT if not selected else GOLD,selected)
		if selected: box(x+10,699,68,3,GOLD)
		if i==8 and actor.credits: circle(x+35,650,4,GOLD)
	press(1220,643,34,53,"","compact",0,false,true,49,ICE,"收起工具栏"+shortcut)
func notices(side,_building):
	var middle=574. if side else 640.
	var maxw=520. if side else 667.
	var msg=""
	var col=GOLD
	if feedback_left>0 and feedback!="": msg=feedback
	elif a.status!="": msg=a.status
	elif not s.pad.is_empty(): msg="撤离  "+a.clock(ceil(s.pad.left))+"   "+s.pad.reason+"   "+key(KEY_T)+" 管理";col=ICE
	elif w.note_time>0 and w.note!="" and not w.note.begins_with("F1 "): msg=a.hints(w.note)
	elif a.target_cmd!="": msg="左键选定目标    右键取消"
	elif a.view.placing>=0: msg="左键放置     "+key(KEY_SHIFT)+" 连建     右键取消"
	elif w.gate.distance_to(s.player)<710: msg="摧毁传送门即可获胜，红圈出现时及时闪避"
	elif side and s.alarm>0. and not w.core().is_empty(): msg="营地受袭     核心耐久  %d%%"%ceili(w.core().hp/w.core().max*100.);col=CORAL
	elif a.accelerated: msg="时间 ×4    "+key(KEY_G)+" 恢复"
	elif a.just_saved>0: msg="已保存";col=ICE
	if msg!="":
		var wi=minf(maxw,a.font.get_string_size(msg,0,-1,15).x+37.)
		bevel(Rect2(middle-wi/2.,19,wi,35),GLASS,6)
		center(middle-wi/2.+9,42,wi-18,msg,15,col,true)
	if w.front24 and s.has("radio") and s.radio.until>s.time and a.page=="play":
		var r=s.radio
		var left=middle-255.
		var y=61 if msg!="" else 19
		bevel(Rect2(left,y,510,53),GLASS,6)
		box(left+1,y+6,3,41,ICE)
		caption(left+15,y+19,"▸  "+r.who+"    /    城区通信",13,ICE,true)
		caption(left+15,y+41,r.line,15,TEXT,false,485)
	if a.qa_help>0 and a.running!="" and a.entry()[0]==a.running:
		var line_text=a.hints(a.entry()[2])
		var width=minf(maxw,a.font.get_string_size(line_text,0,-1,14).x+32.)
		var yy=62 if msg!="" else 19
		bevel(Rect2(middle-width/2.,yy,width,33),GLASS,6)
		center(middle-width/2.+9,yy+22,width-18,line_text,14,SOFT)
	if d.slow>0:
		bevel(Rect2(578,186,124,35),GLASS,6)
		center(578,210,124,"完美闪避",18,ICE,true)
func context(side,building):
	var pt=w.screen(s.player)
	var text=""
	var nearest=w.nearest()
	if d.riding>=0:
		var car:Dictionary=d.cars[d.riding]
		# Eight painted views, one continuous steering direction.
		var nose:Vector2=f.Fleet.axis_on_map(car.dir,f.Fleet.slope(car))*(f.Driving.size(car.model).x+23.)
		var face:=nose.normalized()
		var arrow:Vector2=pt+nose-Vector2(0.,(104. if car.fly else 0.)+maxf(0.,-nose.y)*.9)
		var edge:=face.orthogonal()*6.
		var mark:=PackedVector2Array([arrow-face*7.+edge,arrow+face*3.,arrow-face*7.-edge])
		a.draw_polyline(mark,Color("092031d9"),5.,true)
		a.draw_polyline(mark,ICE,2.5,true)
		if not collapsed and s.vel.length_squared()<1. and not s.aiming:
			text=key(KEY_W)+" 前进   "+key(KEY_S)+" 倒车   "+key(KEY_A)+"/"+key(KEY_D)+" 转向    "+key(KEY_V)+" 下车   "+key(KEY_L)+" 载具"
	elif d.inside>=0: text="藏匿中    "+key(KEY_E)+" 建筑"
	elif not d.task.is_empty(): text="操作中   %.1f 秒   ·   移动取消"%d.task.t
	elif a.target_cmd=="" and a.view.placing<0 and not s.aiming:
		if not nearest.is_empty(): text=key(KEY_E if nearest.has("used") else KEY_X)+"   "+a.view.label(nearest.kind)
		elif f.nearby_house()>=0: text=key(KEY_I)+"   建筑交互"
		elif f.nearest_car()>=0: text=key(KEY_V)+"   上车"
	if text!="" and a.page not in ["house","camp","garage"]:
		var wi=a.font.get_string_size(text,0,-1,15).x+32.
		var x=clampf(pt.x,297.+wi*.5,(860. if side else 1220.)-wi*.5)
		var y=minf(pt.y+(88. if d.riding>=0 else 41.),494. if building else 578.)
		bevel(Rect2(x-wi*.5,y,wi,32),GLASS,6)
		center(x-wi*.5,y+22,wi,text,15,ICE,true)
	if s["reload"]>0: meter(pt.x-35,pt.y+18,70,4,1.-s["reload"]/f.reload_time(),GOLD)
	if d.mark!=null:
		var dir=w.screen(d.mark)-pt
		if dir.length()>216:
			var tip=pt+dir.normalized()*(116 if building else 164)
			a.draw_line(tip-dir.normalized()*22,tip,GOLD,2.5,true)
			a.draw_circle(tip,4,GOLD)

func pause_drawer():
	prepare()
	vitals()
	if d.get("operator_trial",false) and a.exercise:
		plate(Rect2(874,16,390,325),Color("0c1925fa"),11)
		caption(895,59,"干员试训已暂停",21,TEXT,true)
		caption(895,94,"本次试训不写入战局或仓库。",16,SOFT)
		press(895,128,348,50,"继续试训      "+key(KEY_P),"play",0,true,true,-1,ICE)
		press(895,190,348,50,"重置练习      F2","trial_reset")
		press(895,252,348,50,"返回名册      F1","trial_back")
		return
	var confirm_exit=a.page=="confirm"
	var left=891
	var height=313 if confirm_exit else 615
	plate(Rect2(874,16,390,height),Color("0c1925fa"),11)
	box(887,16,94,3,CORAL if confirm_exit else GOLD)
	glyph(38 if confirm_exit else 52,891,33,28,CORAL if confirm_exit else GOLD)
	caption(931,56,"放弃本局？" if confirm_exit else "行动已暂停",21,TEXT,true)
	keyboard_chip(1171,37,"Esc",34)
	press(1214,30,33,34,"","pause" if confirm_exit else "play",0,false,true,47,SOFT)
	line(891,77,1247,77,EDGE)
	if confirm_exit:
		caption(891,120,"本局物资将全部损失。",17,CORAL,true)
		caption(891,156,"手动存档也将关闭，操作无法撤销。",15,SOFT)
		press(891,202,174,50,"继续本局","play",0,true,true,-1,ICE)
		press(1073,202,174,50,"确认放弃","abandon",0,false,true,-1,CORAL)
		caption(891,294,"按 Esc 返回暂停菜单",14,SOFT)
		return
	top_line(left,108,356,("普通模式" if a.mode=="normal" else "硬核模式")+"    第 %d 天"%w.day(),"生存剩余 "+a.clock(ceil(w.max_time-s.time)))
	press(891,126,356,51,"继续行动     "+key(KEY_P),"play",0,true,true,49)
	press(891,188,174,40,"手动存档   F5","save",0,false,a.mode=="normal")
	press(1073,188,174,40,"读取手动档","manual",0,false,a.mode=="normal" and not a.db.data.manual.is_empty())
	press(891,238,174,40,"按键设置","keys")
	press(1073,238,174,40,"保存并返回","home")
	top_line(891,313,356,"行动指引","快捷键")
	var items=["N 底栏建造    X 营地    B 背包    K 武器","左键攻击或操作器械，Z 武器技能，Alt 闪避。","滚轮切换设施，Shift 连建，右键取消选择。","Tab 标记目的地，E 拾取，T 投影撤离。","存活至最后一夜，或直接摧毁传送门。"]
	for j in items.size(): caption(892,344+j*27,a.hints(items[j]),14,SOFT,false,355)
	press(891,486,174,38,"F1   验收台","desk")
	press(1073,486,174,38,"F2   测试工具","tools")
	press(891,534,174,38,"F9   试射场","lab")
	press(1073,534,174,38,"放弃本局","confirm",0,false,true,-1,CORAL)
	caption(892,605,a.status if a.status!="" else ("已暂停，恢复后返回之前的操作" if a.mode=="normal" else "硬核模式仅自动保存"),14,GOLD if a.status!="" else SOFT,false,355)
