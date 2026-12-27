extends "res://hero/trial.gd"
## Reuses the memory-only training profile, actual field controls, camera,
## sensory rules and real species. No special AI or direct alert overrides.
const Field=preload("res://senses/field.gd")
const Cover=preload("res://senses/cover.gd")
const HOURS=[.733,.31,.603]
const DAY_NAMES=["夜间","白天","黄昏"]
const KEYS=[KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_F3,KEY_F4,KEY_F7,KEY_F8]
const HINTS=["切换到上一种怪物","切换到下一种怪物","切换白天、黄昏、夜间，重置本次试验","切换晴、阴、雨。大雨降低视距和空气传声。","放置或移开遮挡视线的墙，重置试验","显示当前视野和最后一次线索位置"]
var index:=2
var hour:=0
var clouds:=0
var cover_on:=false
var rays:=true
var test_subject:Dictionary={}
var trial_start:=0.
var seen:=0
var last_glow:=0.
var angle:=0.
var cone:=PackedVector2Array()
var history:Array[String]=[]

func reset(a):
	a.audio.silence()
	var w=World.new()
	w.start(772,[0,1,2],[650,90,6,4])
	w.crowd.units.clear()
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	Team.issue(w,choice)
	s.time=w.cfg.day*HOURS[hour]
	s.tick=roundi(s.time*60.)
	s.player=Vector2(0,300)
	s.face=0.
	trial_start=s.time
	w.testing=true
	s.hunger=100.
	d.next_refresh=20
	d.weather=clouds
	d.safe=true
	d.pause_spawn=true
	d.freeze=false
	d.free=true
	d.endless=true
	d.perception_trial=true
	d.grenades=6
	d.cars=d.cars.filter(func(c):return c.p.distance_squared_to(s.player)>428.*428.)
	for e in s.boxes:
		if e.p.distance_squared_to(s.player)<445.*445.:e.used=true
	# Park a working car on the cross street. The main test line stays clear.
	w.field.add_car(1,s.player+Vector2(-290,22))
	var enemy_pos:Vector2=s.player+Vector2(268,0)
	w.rift.spawn(w,enemy_pos,index,false)
	test_subject=w.crowd.units.back()
	test_subject.dir=Vector2.LEFT
	test_subject.post=enemy_pos
	if cover_on:
		for y in [-52.,0.,52.]:
			var spec:Array=w.cfg.builds[9]
			s.buildings.append({"kind":"wall","hp":float(spec[3]),"max":float(spec[3]),"p":s.player+Vector2(128,y),"id":s.next_id,"cost":int(spec[2]),"cd":0.})
			s.next_id+=1
	w.senses.prepare_mind(test_subject,s)
	w.senses.frame(w)
	a.buttons.clear()
	a.field_ui.zones.clear()
	a.field_ui.feedback_left=0.
	a.sim=w
	a.cargo=w.Catalog.goods(w.cfg)
	a.chosen=[0,1,2]
	a.open_city()
	history.clear()
	seen=-1
	advance(a)
	w.info("警戒试验   ·   免伤，独立运行   /   静步靠近，开灯或投石观察反应")
	a.queue_redraw()

func advance(a):
	var w=a.sim
	var s:Dictionary=w.s
	if not s.field.get("perception_trial",false):return
	s.hunger=100.
	var j:=int(fmod(s.time,w.cfg.day)*1000./w.cfg.day)
	if hour==2 and j>=636:hour=0
	elif hour==0 and j>=966:hour=1
	elif hour==1 and j>=560:hour=2
	var u:=test_subject
	var mode:int=u.mind if u.hp>0. else 7
	var evidence:int=u.evidence
	var status:=mode*10+evidence
	if seen!=status:
		seen=status
		var event:String=Field.PHASES[mode] if mode<7 else "消灭"
		if evidence>0 and mode<7:event+="·"+Field.CHANNELS[evidence]
		history.push_front("%4.1fs    %s"%[s.time-trial_start,event])
		if history.size()>2:history.pop_back()

func press(a,n:int):
	match n:
		0,1:index=posmod(index+(-1 if n==0 else 1),Field.profiles.size())
		2:hour=(hour+1)%HOURS.size()
		3:
			clouds=(clouds+1)%3
			a.sim.s.field.weather=clouds
			return
		4:cover_on=not cover_on
		5:rays=not rays;return
	reset(a)

func key(a,code:int)->bool:
	var j:=KEYS.find(code)
	if j<0:return false
	press(a,j)
	return true

func on_ground(v):
	if not rays or test_subject.get("hp",0.)<=0.:return
	var w=v.game
	var field=w.senses
	var person=field.player_by_id.get(1)
	if person==null:return
	var u:=test_subject
	var profile:Dictionary=Field.traits(u)
	var origin:Vector2=w.screen(u.p)
	var held:bool=u.watch_id==1 and (u.seen or u.mind==Field.SWEEP)
	var searching:bool=u.mind in [Field.SIGNAL,Field.CHECK,Field.SWEEP]
	var radius:float=Field.reach(u,profile,person,held)
	var half:=acos(profile.pursuit if held or searching else profile.edge)
	var walls:Array=field.cover.local(w,u.p,radius)
	var color:=Color(Field.COLORS[u.mind])
	var from:Vector2=origin
	var heading:float=u.dir.angle()
	last_glow=radius
	angle=rad_to_deg(half)*2.
	cone.clear()
	for i in 68:
		var dir:=Vector2.from_angle(heading-half+2.*half*i/67.)
		var end:Vector2=origin+w.iso(dir*Cover.ray(u.p,dir,radius,walls))
		if i>0 and absf((from-origin).cross(end-origin))>.1:
			v.draw_colored_polygon(PackedVector2Array([origin,from,end]),Color(color,.082))
		from=end
		cone.append(end)
	v.draw_polyline(cone,Color(color,.65),1.3,true)
	v.draw_dashed_line(origin,cone[0],Color(color,.5),1.,6.)
	v.draw_dashed_line(origin,cone[-1],Color(color,.5),1.,6.)
	if u.mind in [Field.SIGNAL,Field.CHECK,Field.SWEEP]:
		var point:Vector2=w.screen(u.trace)
		v.draw_plate(point,29.,Color(color,.96))
		v.draw_line(point-Vector2(4,0),point+Vector2(4,0),color,1.8,true)
		v.draw_line(point-Vector2(0,4),point+Vector2(0,4),color,1.8,true)
		v.draw_dashed_line(origin,point,Color(color,.62),1.6,7.)


func ui(panel):
	var u:=test_subject
	var spec:Dictionary=Field.profiles[index]
	var y:=int(panel.vitals_bottom)+3
	var rect:=Rect2(18,y,279,249)
	panel.zones.append(rect)
	panel.plate(rect,panel.GLASS,9)
	var living:bool=u.get("hp",0.)>0.
	var color:Color=Color(Field.COLORS[u.mind]) if living else panel.CORAL
	panel.box(18,y+9,3,16,color)
	panel.caption(30,y+22,"警戒试验    /    %02d · %s"%[index+1,spec.name],15,panel.TEXT,true,190)
	panel.right(218,y+22,66,spec.mode,14,panel.ICE,true)
	panel.press(29,y+32,66,27,"[   上个","lab_sense",0,false,true,-1,panel.ICE,HINTS[0])
	panel.press(100,y+32,66,27,"]   下个","lab_sense",1,false,true,-1,panel.ICE,HINTS[1])
	panel.right(164,y+51,120,Field.PHASES[u.mind]+"   /   "+Field.CHANNELS[u.evidence] if living else "已消灭",14,color,true)
	var length:float=u.p.distance_to(panel.s.player)
	var detail:="相距 %d    ·    视距 %d    ·    %d°"%[roundi(length),roundi(last_glow),roundi(angle)]
	if not rays:detail="视野辅助已关    ·    仅试验场显示"
	if not living:detail="按 F2 重新开始试验"
	panel.caption(30,y+81,detail,13,panel.SOFT,false,255)
	panel.line(30,y+91,283,y+91,panel.EDGE)
	var note:String=spec.tip
	var split:=mini(17,note.length())
	for j in range(split,7,-1):
		if note[j-1] in ["，","。","；"]:split=j;break
	panel.caption(30,y+111,note.left(split),14,panel.TEXT,false,253)
	panel.caption(30,y+130,note.substr(split),14,panel.TEXT,false,253)
	for i in 4:
		var label:String=["F3   "+DAY_NAMES[hour],"F4   "+["晴天","阴天","雨天"][clouds],"F7   "+("有墙" if cover_on else "无遮挡"),"F8   "+("显视野" if rays else "隐视野")][i]
		panel.press(29+(i%2)*130,y+141+int(i/2)*33,125,28,label,"lab_sense",i+2,false,true,-1,panel.ICE,HINTS[i+2])
	panel.press(29,y+210,125,29,"F2   重置","trial_reset",0,false,true,-1,panel.GOLD,"重置目标、光源和玩家状态")
	panel.press(159,y+210,125,29,"F1   返回","trial_back",0,false,true,-1,panel.ICE,"离开试验，不写入正式存档")
	if not history.is_empty():
		var shift:=0 if panel.w.core().is_empty() else 66
		var t:=Rect2(1036,194+shift,226,33+history.size()*21)
		panel.zones.append(t)
		panel.bevel(t,panel.GLASS,7)
		panel.caption(1049,214+shift,"观察记录",13,panel.SOFT,true)
		for i in history.size():panel.caption(1049,236+shift+i*21,history[i],14,color if i==0 else panel.SOFT,i==0,200)

func finish(a):
	if not a.exercise:return
	a.audio.silence()
	a.view.hide()
	a.buttons.clear()
	a.field_ui.zones.clear()
	a.field_ui.clear_motion()
	a.field_ui.hide_map()
	a.field_ui.feedback_left=0.
	a.target_cmd=""
	a.view.placing=-1
	a.play_frame_pending=false
	a.pause_state={}
	a.return_state={}
	a.hold_fire=true
	a.jump=false
	a.status=""
	for prop in saved:a.set(prop,saved[prop])
	a.exercise=null
	a.change("home")
	a.queue_redraw()
