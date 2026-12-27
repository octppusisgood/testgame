extends RefCounted
## Isolated, disposable walk-through. No shortcuts are active in a regular save.
const Damage=preload("res://city/damage.gd")
const STOPS=[
	["中央广场",0,300],["市立医院",340,155,2],["中央警察局",-421,1065,5],
	["中央大桥",760,311],["北港钢桥",726,-2022],["空港机库",1710,-2157,16],
	["北门管制区",-568,-1335],["松岭山庄",-3500,845,30],["山顶观景道",-3920,0],
	["月牙湾",-1176,3715,28],["观海栈桥",-1920,3820],["白礁灯塔",183,3595,27],
	["东港游艇会",2058,3676,29],["渔港栈道",1640,3830],["东港大桥",750,1310],
	["南湾桥",755,2180],["西南中继塔",-705,1187]]
const ROLES=["医护","警员","救生员","护林员","军人","特种兵"]
var index=0
var role=0
var npc_step=-1
var building_index=0
var inspection=false

func start(a,driving:=false,street:=false,following:=false,parking:=false):
	var normal=a.test_root
	var prefix="user://" if normal=="user://sandbox/" else normal
	var demo_root=prefix+("drive_demo/" if driving else "city_demo/")
	if following: demo_root=prefix+"follow_demo/"
	if parking: demo_root=prefix+"parking_demo/"
	a.test_root=demo_root
	for i in a.Cases.LIST.size():
		for j in a.Cases.LIST[i].size():
			if a.Cases.LIST[i][j][0]=="loop": a.group_id=i;a.pick=j
	a.start_case()
	a.test_root=normal
	if not a.live_play() or not a.profile_root.begins_with(demo_root): return
	var w=a.sim
	w.field.arm()
	w.s.field.city_demo=true
	w.s.field.safe=true
	w.s.field.pause_spawn=true
	w.s.field.endless=true
	w.s.field.free=true
	w.crowd.units.clear()
	a.qa_help=0.
	a.just_saved=0.
	a.field_ui.collapsed=false
	role=0
	visit(a,1)
	if following:
		a.Cases.place(w,Vector2(400,187))
		w.look=Vector2.ZERO
		w.s.field.city_demo=false
		a.field_ui.collapsed=true
		for i in 3:
			w.field.recruit(w.s.player)
			var member=w.s.field.members.back()
			member.p=w.field.follow_slot(member)
			member.citizen=[1,4,5][i]
		w.field.order([0,1,2],5,w.s.player)
		a.field_ui.toast(a.hints("三人跟随    S + D 过桥    Shift 快跑    Ctrl 静步    F1 返回"))
	if parking:
		tank_gap(a)
		return
	if driving:
		index=3
		a.Cases.place(w,Vector2(1072,-1395) if street else Vector2(285,240))
		w.s.field.drive_demo=true
		a.action("give_car",5)
		# A parked vehicle at the far end leaves the opposite lane open.
		w.field.add_car(4,Vector2(1685,240))
		w.look=Vector2.ZERO
		a.field_ui.toast(a.hints("W 前进    A / D 绕开路灯    F11 测试损毁" if street else "按住 W 过桥    F11 测试损毁    F12 试撞路灯"))

# Recreate the reported parking gap in the actual northern district.
# Only this disposable tour places the two tanks and pauses the guard.
func tank_gap(a):
	var w=a.sim
	var d:Dictionary=w.s.field
	var at:=Vector2(-695.65,-1767.87)
	index=6
	d.drive_demo=true
	d.tank_escape=true
	# Keep the patrol visible without a blast confusing the damage reading.
	w.s.boss.cd=w.max_time
	var parked:Dictionary=d.cars[14]
	parked.p=Vector2(-570.,-1720.)
	parked.dir=Vector2.UP
	parked.hp=258.
	var tank:Dictionary=d.cars[15]
	tank.p=at
	tank.dir=Vector2.DOWN
	tank.hp=175.
	w.civilians._populate(w)
	var guard:Dictionary=d.citizens[5]
	guard.p=w.civilians.ROUTES[5].back()
	guard.prev=guard.p
	guard.heading=Vector2.RIGHT
	guard.pause=w.max_time
	w.field.board(15)
	w.look=Vector2.ZERO
	a.field_ui.toast("W 前进   S 倒车   A / D 转向   F12 重置车位")
	print("TANK_ESCAPE ",tank.p," model=",tank.model," hp=",tank.hp," guard=",guard.p)

func damage_vehicle(a):
	var f=a.sim.field
	var id=f.d.riding if f.d.riding>=0 else f.nearest_car()
	if id<0:
		a.field_ui.toast("靠近载具，或按 Shift + F11 重新试驾")
		return
	var car=f.d.cars[id]
	var cap=f.Fleet.max_hp(car.model)
	var level=f.Fleet.Wear.level(car.hp/cap)
	var desired=[.82,.48,.18,0.][level]
	f.damage_car(car,car.hp-cap*desired)
	a.field_ui.toast(f.Fleet.Wear.LABELS[level+1]+"    "+("Shift + F11 重新试驾" if level==3 else "F11 继续测试"))

func visit(a,i:int):
	index=posmod(i,STOPS.size())
	inspection=false
	var stop=STOPS[index]
	move(a,Vector2(stop[1],stop[2]),stop[0])
	if stop.size()>3: building_index=stop[3]

func move(a,point:Vector2,title:String):
	var w=a.sim
	w.civilians.preview(w,-1)
	npc_step=-1
	w.s.field.task={}
	w.s.field.rounds.clear()
	w.s.field.dash=0.
	w.s.field.roll=0.
	w.s.height=0.
	w.look=Vector2(0,-107.)
	w.s.field.inside=-1
	w.s.field.riding=-1
	a.Cases.place(w,w.walkable(point))
	a.go("play")
	w.note_time=0.
	a.field_ui.toast(title)

func visit_house(a,step:int):
	var w=a.sim
	inspection=true
	building_index=posmod(building_index+step,w.scenery.size())
	var h=w.scenery[building_index]
	var dist=h.bounds.size.x*.5+100.
	var dir=Vector2.RIGHT if h.flip else Vector2.DOWN
	for d in [dir,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
		var p=h.p+dist*d
		if not w.blocked(p):
			move(a,p,"%02d / %d    %s"%[building_index+1,w.scenery.size(),h.title])
			return
	move(a,h.p+dist*dir,h.title)

func closest(w)->int:
	var best=-1
	var dist=515.
	for h in w.scenery:
		var d=w.s.player.distance_to(h.p)
		if d<dist: best=h.house.id;dist=d
	return best

func change_state(a,stage:=-1):
	var w=a.sim
	var f=w.field
	var id=closest(w)
	if id<0:
		a.field_ui.toast("靠近建筑，或按 Home 定位下一栋")
		return
	var h=w.scenery[id].house
	if stage<0: stage=(1+(5 if h.claimed else Damage.state(h)))%6
	var core=w.core()
	if h.claimed or stage==5:
		if not core.is_empty() and not core.has("source_house"):
			a.field_ui.toast("已有自建营地，拆除后再测试占领")
			return
		if not core.is_empty():
			f.d.houses[core.source_house].claimed=false
			w.s.buildings.erase(core)
			f.power_grid(0.)
	if stage==4:
		f.damage_house(h,h.hp)
	else:
		h.hp=float(h.get("max",1000.))*[1.,.84,.48,.19,0.,1.][stage]
		h.hit=w.s.time-1.
		f.refresh_terrain()
		if w.blocked(w.s.player): a.Cases.place(w,w.walkable(w.s.player))
		if stage==5: f.claim_house(id)
	w.note_time=0.
	a.field_ui.toast(h.title+"   ·   "+Damage.describe(h))

func key(a,k:int,shift:bool)->bool:
	var w=a.sim
	match k:
		KEY_F11:
			if shift: start(a,true)
			else: damage_vehicle(a)
		KEY_F12:
			if shift or w.s.field.get("tank_escape",false): start(a,true,false,false,true)
			else: start(a,true,true)
		KEY_PAGEUP,KEY_PAGEDOWN: visit(a,index+(-1 if k==KEY_PAGEUP else 1))
		KEY_HOME: visit_house(a,-1 if shift else 1)
		KEY_F5: change_state(a,0 if shift else -1)
		KEY_F6:
			if shift:
				role=posmod(role+1,ROLES.size())
				npc_step=maxi(npc_step,0)
			else: npc_step=-1 if npc_step>=5 else npc_step+1
			w.civilians.preview(w,npc_step,role)
			a.field_ui.toast(ROLES[role]+"    "+w.civilians.STAGES[npc_step] if npc_step>=0 else "已关闭动作预览")
		KEY_END:
			var jump=float(w.cfg.day)*(.72 if not w.night() else 1.04)-fmod(w.s.time,w.cfg.day)
			w.s.tick+=roundi(jump*60.)
			w.s.time=w.s.tick/60.
			w.s.next_wave=w.s.time+w.cfg.day
		_: return false
	return true

func guide(a):
	if a.page!="play" or a.field_ui.collapsed: return
	var w=a.sim
	var title=w.city.district(w.s.player)
	var id=closest(w)
	if id>=0:
		var h=w.scenery[id].house
		title=h.title+"    "+Damage.describe(h)
	var y=maxf(191.,a.field_ui.vitals_bottom)
	var test_drive=w.s.field.get("drive_demo",false)
	var height=104 if test_drive else 84
	a.rect(18,y,279,height,Color("0c1c2ce6"))
	a.rect(18,y,3,height,a.MINT)
	if test_drive:
		var shortcut="F12  重置车位" if w.s.field.get("tank_escape",false) else "F12  试撞路灯"
		a.txt(30,y+96,"F11  测试损毁     "+shortcut,13,a.GOLD)
	a.txt(30,y+20,title,14,a.MINT,true)
	a.txt(30,y+40,"PgUp / PgDn  换景    End  昼夜",13,a.PALE)
	if w.s.field.riding>=0:
		a.txt(30,y+59,a.hints("W 前进   S 倒车   A / D 转向"),13,a.PALE)
		a.txt(30,y+77,a.field_ui.key(KEY_V)+"  下车        "+a.field_ui.key(KEY_L)+"  维修与换车",13,a.PALE)
	else:
		a.txt(30,y+59,"Home  换楼     F5  切换建筑状态",13,a.PALE)
		a.txt(30,y+77,"F6  看动作       Shift + F6  换人",13,a.PALE)
