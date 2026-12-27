extends "res://main.gd"
const Cases=preload("res://cases.gd")
const PANELS={"city":"城区通信","mut":"回响铭刻","tools":"测试工具","arms":"武器与装备","crew":"居民指挥","garage":"载具与仓库","industry":"制造队列","build":"营地工事","house":"建筑交互","store":"系统空间","keys":"按键设置"}
const HOT=[KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_ALT,KEY_E,KEY_R,KEY_F,KEY_H,KEY_Z,KEY_Q,KEY_Y,KEY_V,KEY_I,KEY_T,KEY_J,KEY_K,KEY_L,KEY_X,KEY_N,KEY_B,KEY_U,KEY_C,KEY_M,KEY_G,KEY_1,KEY_2,KEY_TAB,KEY_P,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]
const KEY_NAMES=["前进","向左","后退","向右","快跑","静步","跳跃","闪避","交互","换弹","近战","手雷","技能","切枪","弹种","上下车","建筑","投影","成员","武器","车库","营地","工事","背包","强化","制造","静音","加速","急救","进食","地图","暂停","空手 / 持械","能量牵引","干员专技","手电 / 车灯","投石引怪"]
var field_ui=preload("res://ui/field_ui.gd").new()
var return_state={}
var pause_state={}
var group_id=0
var pick=0
var running=""
var shooting
var return_from_lab="desk"
var test_root="user://sandbox/"
var results={}
var previous="home"
var desk_return="home"
var tab=0
var edit_slot=0
var slot_page=0
var stock_only=false
var stock_group=0
var recipe_filter=""
var recipe_material=-1
var recipe_page=0
var content_demo_mode=false
var sector_id=0
var chosen_crew=[]
var target_cmd=""
var orders_qty=1
var wave_tier=0
var selected_enemy=0
var rift_skin=0
var fast=1
var fps_on=false
var metrics=[]
var ms95=0.
var current_count=0
var binding=-1
var launchnote=""
var pic=false
var upgrading=false
var infusing=true
var replay={}
var max_frame=0.
var remaining=0
var memo:LineEdit
var finder:LineEdit
var legacy=JSON.parse_string(FileAccess.get_file_as_string("res://data/legacy.json"))
var subset=[]
var cursor=0
var inspection
var void_preview:=-1
func update_inspection():
	if page!="arms" or tab!=1:return
	if inspection==null:
		inspection=preload("res://hero/display.gd").new()
		add_child(inspection)
		inspection.size=Vector2i(752,324)
	var slot:int=sim.s.field.slots[edit_slot]
	inspection.show_weapon(sim,slot,void_preview)
var qa_help=0.
var tour=preload("res://city/tour.gd").new()
var selections={}
var load_id=0
const CHECK_PATH="user://checks.json"

func migrate_profiles():
	# Copy the previous standalone QA saves once, before the profile is opened.
	var dest=OS.get_user_data_dir()
	if FileAccess.file_exists("user://r5_initialized"): return
	var source=dest.get_base_dir().path_join("EchoCity-Check-R5.6")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.5")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.4")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.3.3")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.3.2")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.3.1")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.3")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5.2")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R5")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R4.4")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R4.3")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R4.2")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R4.1")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R4")
	if not DirAccess.dir_exists_absolute(source): source=dest.get_base_dir().path_join("EchoCity-Check-R3")
	var folders=["profiles"]
	for group in Cases.LIST:
		for row in group: folders.append("sandbox/"+row[0])
	var success=true
	for sub in folders:
		for variant in ["normal","hardcore"]:
			var rel=sub.path_join(variant).path_join("campaign.dat")
			var filename=dest.path_join(rel)
			if FileAccess.file_exists(filename) or FileAccess.file_exists(filename+".bak"): continue
			for suffix in ["",".bak"]:
				if not FileAccess.file_exists(source.path_join(rel)+suffix): continue
				if DirAccess.make_dir_recursive_absolute(filename.get_base_dir())!=OK or DirAccess.copy_absolute(source.path_join(rel)+suffix,filename+suffix)!=OK:
					success=false
	if success:
		var fd=FileAccess.open("user://r5_initialized",FileAccess.WRITE)
		if fd: fd.store_line("5");fd.close()
	else: launchnote="有进度未能复制，上一版的存档仍保留在原目录"

func _ready():
	field_ui.attach(self)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if "--field-perf" in OS.get_cmdline_user_args() and get_parent()==get_tree().root and name=="EchoCity":
		set_physics_process(false)
		set_process(false)
		set_process_input(false)
		hide()
		view.free()
		audio.free()
		add_child(load("res://tests/field_perf.gd").new())
		return
	for key in ["rules","systems","session","full_day","invasion","catalog","studio","wave","pedestrian_routes","pedestrian_controls","crew_drive","civilians"]:
		if OS.get_cmdline_user_args().has("--audit-"+key) and get_parent()==get_tree().root and name=="EchoCity":
			set_physics_process(false)
			set_process(false)
			set_process_input(false)
			hide()
			view.free()
			audio.free()
			add_child(load("res://tests/audit_"+key+".gd").new())
			return
	var quick24="--front24" in OS.get_cmdline_user_args() and profile_root=="user://profiles"
	if quick24: profile_root="user://front24/profiles"
	if "--auto-check" in OS.get_cmdline_user_args() and profile_root=="user://profiles":
		profile_root="user://automatic_tests/profiles"
		test_root="user://automatic_tests/cases/"
	content_demo_mode=profile_root=="user://profiles" and ("--content-demo" in OS.get_cmdline_user_args() or "--studio-preview" in OS.get_cmdline_user_args())
	if content_demo_mode:
		profile_root="user://content_demo/profiles"
		test_root="user://content_demo/cases/"
		if "--studio-preview" in OS.get_cmdline_user_args():
			var prefix="user://studio/"+str(OS.get_process_id())+"_"+str(Time.get_unix_time_from_system())+"/"
			profile_root=prefix+"profiles"
			test_root=prefix+"cases/"
	if sim.Catalog.valid and profile_root=="user://profiles" and not OS.get_cmdline_user_args().has("--smoke") and not OS.get_cmdline_user_args().has("--bench"): migrate_profiles()
	super._ready()
	memo=LineEdit.new()
	memo.position=Vector2(665,422)
	memo.size=Vector2(532,42)
	memo.placeholder_text="记录具体现象，可留空"
	memo.max_length=180
	memo.add_theme_font_override("font",font)
	memo.add_theme_font_size_override("font_size",16)
	memo.text_changed.connect(note_changed)
	memo.text_submitted.connect(func(_x): memo.release_focus())
	add_child(memo)
	memo.hide()
	finder=LineEdit.new()
	finder.position=Vector2(34,109)
	finder.size=Vector2(563,40)
	finder.placeholder_text="搜索序号、关键词或分类，比如 399、加油、营地"
	finder.add_theme_font_override("font",font)
	finder.add_theme_font_size_override("font_size",16)
	finder.text_changed.connect(filter_legacy)
	finder.text_submitted.connect(func(_x): finder.release_focus())
	add_child(finder)
	finder.hide()
	filter_legacy("")
	if profile_root=="user://profiles" and not (capture or preview or bench_mode):
		var origin=CHECK_PATH
		if not FileAccess.file_exists(origin):
			origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.6/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.5/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.4/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.3.3/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.3.2/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.3.1/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.3/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5.2/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R5/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R4.4/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R4.3/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R4.2/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R4.1/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R4/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R3/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-R2/checks.json")
			if not FileAccess.file_exists(origin): origin=OS.get_user_data_dir().get_base_dir().path_join("EchoCity-Check-2D/checks.json")
		if FileAccess.file_exists(origin):
			var record=JSON.parse_string(FileAccess.get_file_as_string(origin))
			if record is Dictionary and record.get("marks",{}) is Dictionary and record.get("binds",{}) is Dictionary:
				results=record.get("marks",{})
				field_ui.collapsed=record.get("compact_hud",false)==true
				for k in record.get("binds",{}): binds[k]=int(record.binds[k])
				if origin!=CHECK_PATH:
					store_notes()
					launchnote="已复制上一版的标记、备注和键位。复测后可手动修改结论。"
				if not results.is_empty(): group_id=3;pick=0
				# Keep previously customised actions on the original keys. Reserve
				# the defaults of all remaining actions when assigning a spare.
				for added in [KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:
					if binds.has(str(added)) or added not in binds.values():continue
					for spare in [KEY_6,KEY_7,KEY_8,KEY_9,KEY_0,KEY_SEMICOLON,KEY_APOSTROPHE,KEY_COMMA,KEY_PERIOD,KEY_SLASH,KEY_MINUS,KEY_EQUAL]:
						if spare not in binds.values() and spare not in HOT:
							binds[str(added)]=spare
							break
	if not sim.Catalog.valid:
		page="error"
		status=sim.Catalog.diagnostic
		if "--auto-check" in OS.get_cmdline_user_args(): get_tree().quit(2)
		return
	if bench_mode and OS.get_cmdline_user_args().has("--ui-bench"):
		field_ui.pointer_override=Vector2(414,303)
		go("build")
		print("UI_BENCH build ribbon open")
	if not (capture or preview or bench_mode):
		desk_return=page
		go("desk")
		if quick24:
			go(desk_return)
			if page=="home":
				action("enter")
				if page=="prepare": action("new")
			if page=="play": print("FRONT24 ",sim.s.get("stage","campaign")," ",sim.max_time," sites=",sim.s.nests.size()," tick=",sim.s.tick)
		elif OS.get_cmdline_user_args().has("--play"):go(desk_return)
		elif OS.get_cmdline_user_args().has("--combat54"): combat_demo()
		elif OS.get_cmdline_user_args().has("--auto-check"): run_batch()
		elif content_demo_mode: content_demo()
		elif OS.get_cmdline_user_args().has("--rift-demo"): rift_demo()
		elif OS.get_cmdline_user_args().has("--drive-demo"): tour.start(self,true)
		elif OS.get_cmdline_user_args().has("--lamp-demo"): tour.start(self,true,true)
		elif OS.get_cmdline_user_args().has("--city-demo"): tour.start(self)
		elif OS.get_cmdline_user_args().has("--follow-demo"): tour.start(self,false,false,true)
		elif OS.get_cmdline_user_args().has("--swarm-demo"): swarm_demo()
		elif OS.get_cmdline_user_args().has("--ui-demo"): interface_demo()
		elif OS.get_cmdline_user_args().has("--compare"):
			open_lab()
			action("bench_layout",3)

func studio_arg(key:String,default_value=""):
	var prefix="--"+key+"="
	for value in OS.get_cmdline_user_args():
		if value.begins_with(prefix): return value.trim_prefix(prefix)
	return default_value

func studio_mode_preview(which:String):
	var record=studio_arg("record")
	var table=studio_arg("table")
	var c=sim.cfg
	var gun_id=c.index.weapons.get(studio_arg("weapon"),1)
	var msg=""
	if table=="traits" and record in c.traits and which=="arsenal":
		# Only the current preview world receives the temporary rule. The
		# published pack and the editor document stay untouched.
		var gun=c.guns[gun_id]
		if not record in gun.get("traits",[]):
			gun.get_or_add("traits",[]).append(record)
			msg="临时试装  ·  "+c.traits[record].name
	if gun_id==sim.s.field.weapon and table=="traits": sim.field.equip(0)
	sim.field.equip(gun_id)
	edit_slot=sim.s.field.active_slot
	sector_id=int(gun_id/9)
	match which:
		"bag":
			stock_only=false
			go("pack")
			sector_id=int(c.index.items.get(record,0)/4)
		"recipe","supply":
			Cases.stations(sim)
			Cases.structure(sim,3,Vector2(-210,-95))
			Cases.structure(sim,11,Vector2(180,50))
			sim.field.power_grid(0.)
			go("industry")
			recipe_page=int(c.index.recipes.get(record,0)/6)
			var field=sim.s.field
			field.armor=0.
			field.energy=36.
			if which=="supply":
				field.free=false
				field.parts=65
				field.guns=field.slots.filter(func(id):return id>=0)
				field.exposure=65.
				sim.s.hp=25.
				sim.s.hunger=20.
				sim.actor().bag=c.items.map(func(_name):return 0)
				for id in ["wood","fabric","alcohol","herb","salve","grain","resin","helmet","neutralizer","powder","metal_scrap","battery","alloy","board","shard","ammo"]:
					if c.index.items.has(id):sim.actor().bag[c.index.items[id]]=maxi(2,c.stack[c.index.items[id]])
				stock_only=true
				go("pack")
				msg="B 试用补给   ·   L 原料入库   ·   C 无菌敷料 → 凝血药膏"
		"build":
			go("build")
			if table=="buildings":
				for j in c.builds.size():
					if c.builds[j][0]==record: field_ui.pick(j)
		"vehicle":
			var car_id=0
			for j in c.cars.size():
				if c.cars[j][0]==record: car_id=j
			var at=-1
			for j in sim.s.field.cars.size():
				if sim.s.field.cars[j].model==car_id and sim.s.field.cars[j].hp>0:
					at=j
					break
			if at<0:
				sim.field.add_car(car_id,Vector2(0,300))
				at=sim.s.field.cars.size()-1
			sim.field.board(at)
			go("play")
			msg=c.cars[car_id][1]+"  ·  W 前进   S 倒车   A/D 转向   V 下车   L 车辆"
		"drop":
			go("play")
			var goods=sim.Catalog.goods(c)
			var test_drop={}
			for rule in c.drops:
				if test_drop.is_empty() or rule.id==record: test_drop=rule
			if not test_drop.is_empty():
				var i=c.index.items[test_drop.item]
				goods[i]=sim.rng.randi_range(int(test_drop.minimum),int(test_drop.maximum))
				sim.add_box(sim.s.player+Vector2(5,6),"cache",goods)
				msg="强制掉落一次  ·  "+c.items[i]+" ×"+str(goods[i])+"   E 拾取   B 背包"
		"ability":
			var i=clampi(record.to_int(),0,c.skills.size()-1) if table=="skills" else 0
			var a=sim.actor()
			a.skills=[i]
			a.options.clear()
			a.credits=10
			sim.Skills.roll(a,i,c)
			go("skill")
		"driver":
			# Give the player time to inspect the scene before they start the trip.
			sim.field.add_car(0,Vector2(0,-910))
			var car=sim.s.field.cars.back()
			var door=sim.Driving.exit_point(sim,car)
			if door==null:
				go("play")
				sim.info("请先将车辆移至空地，再指派驾驶员")
				return
			var curb=car.p+Vector2(48,92)
			if sim.Driving.standable(sim,car,curb) and curb.distance_to(sim.Driving.closest(car,curb))<86.: door=curb
			Cases.place(sim,door)
			sim.s.field.mark=Vector2(1200,1310)
			sim.field.recruit(sim.walkable(Vector2(-414,-910)))
			sim.field.order([0],0,sim.s.field.members[0].p)
			go("crew")
			chosen_crew=[0]
			msg="单击「驾驶」 · 队员上车后按 Tab 看过桥路线"
		"crew":
			for j in maxi(4,c.npcs.size()):
				sim.field.recruit(sim.walkable(sim.s.player+Vector2.from_angle(j*2.4)*(90+sqrt(j)*21)))
			go("crew")
			if table=="npcs":
				for j in c.npcs.size():
					if c.npcs[j].id==record: sector_id=int(j/5)
		"range":
			open_lab()
			var group=0 if sim.field.is_firearm(gun_id) or sim.field.is_tool(gun_id) else 2
			shooting.layout=group
			var before=0
			for j in gun_id:
				if (sim.field.is_firearm(j) or sim.field.is_tool(j))==(group==0): before+=1
			shooting.sheet=int(before/(6 if group==0 else 3))
			shooting.restart()
		"traits":
			tab=1
			sector_id=0
			if table=="scopes":
				var j=c.index.scopes.get(record,0)
				sim.field.fit_scope(j)
				sector_id=int(j/5)
			if table=="mods":
				var j=c.index.mods.get(record,0)
				sim.field.modify(j+1)
				sector_id=int(j/4)
		_:
			if table=="ammo":
				sim.s.field.types[gun_id]=c.index.ammo.get(record,0)
			if table=="slots":
				edit_slot=c.index.slots.get(record,0)
				slot_page=int(edit_slot/2)
			if table=="traits":
				Cases.group(sim,4,2)
				go("play")
			else: Cases.group(sim,12,0)
	sim.info(msg if msg!="" else "工作台预览  ·  %s    K 武器   B 背包   C 生产   F9 试射"%sim.field.gun().name)
	if which in ["driver","supply"]: sim.note_time=12.
	print("STUDIO_PREVIEW ",which," ",page," / ",sim.field.gun().key," / ",sector_id)

func content_demo():
	var which=studio_arg("preview-mode","arsenal")
	if which=="tank_escape":
		tour.start(self,true,false,false,true)
		return
	var target="tiers" if which=="enemies" else "guns"
	for i in Cases.LIST.size():
		for j in Cases.LIST[i].size():
			if Cases.LIST[i][j][0]!=target: continue
			group_id=i
			pick=j
			start_case()
			if target=="tiers":
				if page=="play":
					var enemy_id=int(studio_arg("record","1"))-1 if studio_arg("table")=="enemies" else 0
					preview_enemy(enemy_id)
					print("STUDIO_PREVIEW enemies ",selected_enemy)
				return
			if page!="arms": return
			sim.crowd.units.clear()
			Cases.camp(sim)
			Cases.structure(sim,23,Vector2(188,-260))
			Cases.place(sim,Vector2(-23,171))
			sim.field.power_grid(0.)
			sim.field.arm()
			sim.s.field.safe=true
			sector_id=1
			if "--studio-preview" in OS.get_cmdline_user_args():
				qa_help=0.
				studio_mode_preview(which)
				return
			qa_help=0.
			sim.info("滚轮翻页   ·   K 选武器，背包第二页可试穿装备")
			print("CONTENT_DEMO ",sim.cfg.items.size()," items / ",sim.cfg.guns.size()," weapons")
			return

func rift_demo():
	for i in Cases.LIST.size():
		for j in Cases.LIST[i].size():
			if Cases.LIST[i][j][0]!="tiers": continue
			group_id=i
			pick=j
			var previous=test_root
			test_root="user://rift_demo/"
			start_case()
			test_root=previous
			if running=="tiers" and page=="play":
				preview_enemy(20)
				print("RIFT_LAB ready ",sim.rift.book.size()," species / ",sim.rift.book[selected_enemy].name)
			return

func preview_enemy(index:int):
	if running!="tiers": return
	view.invader_fx.reset()
	selected_enemy=posmod(index,27)
	wave_tier=int(selected_enemy/3)
	sim.crowd.units.clear()
	var d=sim.s.field
	d.freeze=false
	d.blasts.clear()
	d.rounds.clear()
	d.fallen.clear()
	d.snared=0.
	d.blind=0.
	d.rift_lab=true
	d.safe=true
	d.pause_spawn=true
	var p=sim.walkable(sim.s.player+sim.ground(Vector2(265,-24)),25.)
	sim.rift.spawn(sim,p,selected_enemy,false,rift_skin)
	var u=sim.crowd.units.back()
	u.alert=99999.
	u.dir=p.direction_to(sim.s.player)
	if wave_tier in [4,5]:
		for j in 4:
			sim.rift.spawn(sim,sim.walkable(p+Vector2.from_angle(j*1.57)*95.),j,false)
	change("play")
	qa_help=0.
	sim.note_time=0.
	view.queue_redraw()

func roster():
	var book=sim.rift.book
	var spec=book[selected_enemy]
	for t in 9:
		var y=197+t*45
		txt(127,y+25,"%d   %s"%[t+1,sim.rift.TITLES[t]],16,GOLD if t==wave_tier else FAINT)
		for j in 3:
			var k=t*3+j
			btn(269+j*152,y,145,39,book[k].name,"species",k,k==selected_enemy)
	txt(126,630,"选择名称后可单独演示，或追加到当前战场。",16,FAINT)
	rect(744,198,411,436,Color("0b1b26"))
	txt(762,234,spec.name+"   /   "+spec.skill,21,GOLD,true)
	txt(762,269,spec.origin+"   ·   "+spec.clan+"   /   "+spec.place,16,MINT)
	var tip=spec.counter
	if wave_tier==6: tip=["残影重演旧位置的轨迹。拆时标可阻止回放。","远离巢眼到你之间的冲刺路线。拆巢眼可逐条解除。","避开索网、抽吸或传送带。拆索结可逐条解除。"][selected_enemy%3]
	if wave_tier==7: tip="可直接强攻。按亮起顺序处理三处节点，打断当前技能并暴露弱点 12 秒。"
	if wave_tier==8:
		tip=["12 秒内完成三次校准。","第二处碑文必须在领主蓄力时处理。","按静止、移动、静止的顺序过秤。"][selected_enemy%3]+"近身按 O 使用"+sim.rift.ITEMS[selected_enemy%3]+"，首次花 4 材料。破防 10 秒。" 
	for j in ceili(tip.length()/21.): txt(762,302+j*25,tip.substr(j*21,21),16,PALE)
	if selected_enemy==20:
		for k in 3: btn(763+k*123,367,115,36,sim.rift.SKINS[k],"rift_skin",k,rift_skin==k)
	elif wave_tier>=6: txt(762,391,"靠近金色标记按 O，依次破除节点。",16,MINT)
	elif wave_tier in [4,5]: txt(762,391,"单体演示中会额外提供四只可吞噬小怪。",16,MINT)
	btn(762,421,375,46,"单独演示    /    重置战场" if running=="tiers" else "追加一只并返回","rift_preview",0,true)
	btn(762,478,183,42,"追加 1 只","test",30)
	btn(954,478,183,42,"追加 10 只","test",31)
	btn(762,531,183,42,"解冻" if sim.s.field.freeze else "冻结怪群","test",2)
	btn(954,531,183,42,"清空怪物","test",35)
	btn(762,584,375,40,"返回行动     F2","play")

func swarm_demo():
	for i in Cases.LIST.size():
		for j in Cases.LIST[i].size():
			if Cases.LIST[i][j][0]!="swarm": continue
			group_id=i
			pick=j
			var previous=test_root
			test_root="user://swarm_demo/"
			start_case()
			test_root=previous
			return

func entry():
	return Cases.LIST[group_id][pick]
func note_id():
	if page=="legacy" and not subset.is_empty(): return "classic_"+str(int(subset[cursor].id))
	return entry()[0]
func note_changed(t):
	var key=note_id()
	var r=results.get(key,{})
	r.note=t
	results[key]=r
	store_notes()
func store_notes():
	var file=FileAccess.open(CHECK_PATH,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"marks":results,"binds":binds,"compact_hud":field_ui.collapsed}))
		file.close()
	else: status="无法保存验收记录"
func sync_note():
	memo.text=results.get(note_id(),{}).get("note","")
	memo.release_focus()
func report():
	var loc="user://验收记录.txt"
	var f=FileAccess.open(loc,FileAccess.WRITE)
	if not f: status="无法保存文件";return
	f.store_string("\ufeff位面入侵保卫战 · 功能验收 R5.7    "+Time.get_datetime_string_from_system()+"\n")
	for i in Cases.GROUPS.size():
		f.store_line("\n"+Cases.GROUPS[i])
		for row in Cases.LIST[i]:
			var r=results.get(row[0],{})
			f.store_line("["+r.get("mark","未测")+"] "+row[1]+"   "+r.get("note",""))
			f.store_line("    "+hints(row[2])+"  "+hints(row[3]))
	f.store_line("\n旧版 3D 对照 · 按原自动检查项编号，以下为人工记录")
	for row in legacy:
		var r=results.get("classic_"+str(int(row.id)),{})
		f.store_line("[%s]  %03d  %s  %s    %s"%[r.get("mark","未测"),row.id,row.topic,row.label,r.get("note","")])
	f.close()
	launchnote="已导出验收记录.txt，点击上方「打开目录」查看"
func snap():
	if pic: return
	pic=true
	await RenderingServer.frame_post_draw
	var loc="user://"+(running if running!="" else "check")+"-"+Time.get_datetime_string_from_system().replace(":","-")+".png"
	var ok=get_viewport().get_texture().get_image().save_png(loc)==OK
	pic=false
	if view.visible and page not in ["desk","legacy"]: sim.info("画面已保存 · 验收台可打开目录" if ok else "截图失败")
	else: launchnote="画面已保存" if ok else "截图失败"
func live_play()->bool:
	return page in field_ui.HOT_PAGES and view.visible

func change(which:String):
	void_preview=-1
	if which=="pause" and live_play():
		pause_state={"page":page,"placing":view.placing,"tab":tab,"sector":sector_id,"target":target_cmd}
	if which=="play" and page in ["pause","confirm"] and not pause_state.is_empty():
		var resume=pause_state
		pause_state={}
		change(resume.page)
		tab=resume.tab
		sector_id=resume.sector
		view.placing=resume.placing
		target_cmd=resume.target
		return
	# A hotkey can open or close a live drawer without releasing an existing shot.
	# A press that began on a widget is already captured by route_pointer.
	var carry=live_play() and which in field_ui.HOT_PAGES
	var was_blocked=hold_fire or target_cmd!="" or view.placing>=0
	var was_jumping=jump
	field_ui.clear_motion()
	field_ui.hide_map()
	target_cmd=""
	super.change(which)
	if carry:
		hold_fire=was_blocked
		jump=was_jumping
	if which=="build": field_ui.open_builder(field_ui.last_section)
	if which=="arms" and tab>1: tab=0

func void_training()->bool:
	return profile_root.begins_with("user://combat_demo_54/") and OS.get_cmdline_user_args().has("--void-demo")

func combat_demo():
	var old_root=test_root
	test_root="user://combat_demo_54/"
	for g in Cases.LIST.size():
		for j in Cases.LIST[g].size():
			if Cases.LIST[g][j][0]=="guns":
				group_id=g
				pick=j
	start_case()
	test_root=old_root
	if not live_play() or not profile_root.begins_with("user://combat_demo_54/"):return
	sim.field.arm()
	sim.s.field.free=true
	sim.s.field.safe=true
	sim.s.field.pause_spawn=true
	sim.s.field.armor=0
	sim.crowd.units.clear()
	sim.field.equip(3)
	sim.s.ammo=sim.mag()
	qa_help=0.
	go("play")
	sim.info("独立训练  ·  K 改装    B 穿戴    Alt 翻滚    F9 试射")
	var here:Vector2=sim.s.player
	for n in 6:
		var p:Vector2=sim.walkable(here+Vector2.from_angle(n*TAU/6.)*(226.+n*17.),24.)
		if p.distance_to(here)>110.:sim.crowd.spawn(p,n%2,false)
	if void_training():
		for spec in sim.cfg.guns:sim.s.field.imprint[spec.key]=sim.field.VoidWeapon.rules.thresholds[4]
		sim.s.field.endless=true
		go("arms")
		tab=1
		sim.info("异化试射   ·   左侧切换实战阶段，按 K 收起或打开武器栏")
		print("VOID_DEMO ",sim.cfg.guns.size()," weapons / phase ",sim.field.phase(sim.s.field.weapon))
	view.update_rig()

func camp_training()->bool:
	return profile_root.begins_with("user://interface_demo/") and OS.get_cmdline_user_args().has("--void-camp")

func interface_demo():
	var normal_root=test_root
	test_root="user://interface_demo/"
	group_id=3
	pick=0
	start_case()
	test_root=normal_root
	if not live_play() or not profile_root.begins_with("user://interface_demo/"): return
	sim.actor().bag[1]=160
	sim.s.field.free=false
	sim.s.field.warehouse=sim.Catalog.goods(sim.cfg,[60,45,8,3])
	qa_help=0.
	sim.note_time=0.
	just_saved=0.
	go("build")
	if camp_training():
		preload("res://camp/training.gd").prepare(self)
		return
	field_ui.toast("点击营地核心，在角色身旁放置   ·   "+field_ui.key(KEY_N)+" 收起")

func go(which:String):
	if which=="desk" and page not in ["desk","legacy"]:
		desk_return=page
		return_state={"tab":tab,"sector":sector_id,"placing":view.placing,"target":target_cmd,"previous":previous}
	if which in PANELS: previous=page
	if which=="crew" and page!="map": chosen_crew=[]
	if which=="arms": edit_slot=sim.s.field.active_slot;slot_page=int(edit_slot/2)
	if which=="industry": recipe_page=0;recipe_filter="";recipe_material=-1
	if which in ["pack","pad","garage"]:stock_group=0
	if which=="build":upgrading=true;infusing=false
	tab=1 if which=="arms" and running in ["mod","optics"] else 0
	sector_id=0
	binding=-1
	target_cmd=""
	change(which)
	if memo:
		finder.visible=which=="legacy"
		memo.visible=which=="desk" or (which=="legacy" and not subset.is_empty())
		if memo.visible: sync_note()
func open_city():
	pause_state={}
	return_state={}
	stock_only=not sim.s.field.qa and running==""
	field_ui.last_section=0
	field_ui.last_item=-1
	field_ui.remembered.clear()
	field_ui.clear_motion()
	super.open_city()
	upgrading=true
	infusing=false
	if memo: memo.hide()
	chosen_crew=[]
	target_cmd=""
	metrics.clear()
func leave_case():
	if view.visible and sim.s.get("outcome","")=="" and not save(): launchnote="保存失败，未切换场景";return
	running=""
	replay={}
	fast=1
	fps_on=false
	view.hide()
	memo.hide()
	profile_root=test_root+"freeplay" if content_demo_mode else ("user://front24/profiles" if "--front24" in OS.get_cmdline_user_args() else "user://profiles")
	db=Profile.new()
	sim=World.new()
	load_mode("normal")
	buttons.clear()

func start_case(restore:=false):
	if view.visible and sim.s.get("outcome","")=="" and not save(): return
	running=entry()[0]
	fast=1
	replay={}
	fps_on=running in ["swarm","stress"]
	metrics.clear()
	qa_help=9.
	choose_long=running in ["long","survival"]
	memo.hide()
	view.hide()
	db=Profile.new()
	sim=World.new()
	profile_root=test_root+running
	mode="hardcore" if running=="hard" else "normal"
	if not db.open(mode,profile_root): change("error");return
	if restore:
		load_mode(mode)
		buttons.clear()
		if page=="home" and not db.data.active.is_empty():
			action("enter")
		return
	# Sample runs are disposable. Never reset the free-play profile or another case.
	var p={"stock":sim.Catalog.goods(sim.cfg),"points":0,"awards":0,"unlocked":[0,1,2,3],"paid":{},"active":{},"manual":{},"pending":{},"serial":db.data.serial,
		"body":[0,0,0,0,0,0,0],"mastery":0,"dna":[],"gate_marks":0,"blueprints":[]}
	if running in ["shop","dna","tree"]:
		p.points=1600
		p.stock=sim.Catalog.goods(sim.cfg,[120,24,12,6])
		p.dna=["林01","柳02","方03"]
	if not db.commit(p): change("error");return
	load_mode(mode)
	if running in ["shop","dna","tree"]:
		go("store")
		tab={"shop":0,"dna":2,"tree":1}[running]
		return
	sim.configure(choose_long)
	if not db.start(sim,chosen,cargo): change("error");return
	Cases.preset(sim,running)
	open_city()
	save()
	if running in ["guns","mod","optics"]: go("arms")
	if running in ["craft","short"]: go("industry")
	if running=="keys": go("keys")
	if running=="cars": go("garage");tab=1
	if running=="skills": change("skill")
	if running=="mut": go("mut")
	if running=="power": go("build");field_ui.select_section(1)
	if running in ["squad","rations","loadout"]: go("crew")
	if running in ["expand","siphon"]: go("garage")
	if running=="tiers": sim.info("F2 选择 27 种入侵者  ·  [ ] 切换单体")
	if running in ["artillery","fortify"]:
		go("build")
		field_ui.select_section(2)
		if running=="fortify":action("maint",1)

func reference(test:bool):
	var exe=OS.get_executable_path().get_base_dir().path_join("Reference/Classic.exe")
	if not OS.has_feature("template"): exe=ProjectSettings.globalize_path("res://../EchoCity-Check-R5.7-Windows/Reference/Classic.exe").simplify_path()
	if not FileAccess.file_exists(exe):
		launchnote="缺少 Reference 文件夹，请完整解压"
		return
	var args=PackedStringArray(["--","--test","--isolated-test"]) if test else PackedStringArray()
	launchnote="已在独立窗口打开旧版" if OS.create_process(exe,args)>0 else "无法打开旧版"
func _input(event):
	if page=="fallen":return
	if preview or capture or bench_mode: return
	if page=="range":
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE,KEY_F9: close_lab()
				KEY_F4: snap()
				KEY_SPACE: action("bench_pause")
				KEY_RIGHT: action("bench_turn",1) if shooting.layout==3 else action("bench_frame")
				KEY_LEFT:
					if shooting.layout==3: action("bench_turn",-1)
				KEY_TAB:if shooting.team_only:action("bench_outfit")
				KEY_R: action("bench_reset")
				KEY_Y: action("bench_type",(shooting.ammo+1)%sim.cfg.ammo.size())
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			for button in buttons:
				if button[0].has_point(get_local_mouse_position()):
					action(button[1],button[2]);break
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k=event.keycode
		if page=="legacy" and finder.has_focus() and k not in [KEY_F1,KEY_F4]:
			if k==KEY_ESCAPE: finder.release_focus()
			return
		if page in ["desk","legacy"] and memo.has_focus() and k not in [KEY_F1,KEY_F4]:
			if k==KEY_ESCAPE: memo.release_focus()
			return
		if binding>=0:
			if k!=KEY_ESCAPE and k not in [KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_ENTER]:
				var original=HOT[binding]
				var old=binds.get(str(original),original)
				for v in HOT:
					if v!=original and binds.get(str(v),v)==k: binds[str(v)]=old
				binds[str(original)]=k
				store_notes()
			binding=-1
			return
		if live_play() and sim.s.field.get("city_demo",false) and tour.key(self,k,event.shift_pressed): return
		if k==KEY_F5 and page=="pause" and mode=="normal": action("save");return
		if k==KEY_F4: snap();return
		if k==KEY_F9: open_lab();return
		if k==KEY_F1:
			if page=="desk": action("resume")
			else: go("desk")
			return
		if page=="legacy":
			if k==KEY_ESCAPE: go("desk")
			elif k in [KEY_RIGHT,KEY_DOWN,KEY_PAGEDOWN]: action("classic_step",9 if k==KEY_PAGEDOWN else 1)
			elif k in [KEY_LEFT,KEY_UP,KEY_PAGEUP]: action("classic_step",-9 if k==KEY_PAGEUP else -1)
			return
		if page=="desk":
			if k==KEY_ENTER: start_case()
			if k==KEY_ESCAPE: action("resume")
			return
		if live_play() and k==KEY_O and k not in binds.values():
			sim.rift.interact(sim)
			return
		if running=="tiers" and live_play():
			if k==KEY_BRACKETLEFT: preview_enemy(selected_enemy-1);return
			if k==KEY_BRACKETRIGHT: preview_enemy(selected_enemy+1);return
			if k==KEY_BACKSLASH: tool(2);return
		if k==KEY_F2 and view.visible and sim.s.outcome=="":
			go("play" if page=="tools" else "tools")
			if page=="tools" and running=="tiers": tab=3
			return
		if k==KEY_F3: fps_on=not fps_on;return
		if k==KEY_F10 and live_play() and k not in binds.values(): action("compact");return
		if k==KEY_ESCAPE:
			if live_play():
				if target_cmd!="": target_cmd="";return
				if view.placing>=0: view.placing=-1;return
				if page!="play": go("play");return
			elif page in PANELS:
				go("home" if page=="store" else ("pause" if page=="keys" and previous=="pause" else "play"))
				return
		var mapped=0
		for b in HOT:
			if binds.get(str(b),b)==k: mapped=b;break
		if mapped==0 and k in HOT: return
		if mapped!=0 and mapped!=k:
			event=event.duplicate()
			event.keycode=mapped
			k=mapped
		if live_play():
			var target={KEY_F8:"city",KEY_F7:"mut",KEY_K:"arms",KEY_J:"crew",KEY_C:"industry",KEY_N:"build",KEY_L:"garage",KEY_I:"house",KEY_B:"pack",KEY_X:"camp",KEY_TAB:"map",KEY_U:"skill",KEY_T:"pad"}
			if target.has(k):
				toggle_overlay(target[k])
				return
			var f=sim.field
			match k:
				KEY_E:
					if sim.s.field.inside>=0 or (sim.nearest().is_empty() and f.nearby_house()>=0): toggle_overlay("house");return
					if sim.nearest().is_empty() and f.nearest_car()>=0: toggle_overlay("garage");return
				KEY_H:
					var ray=sim.s.field.aim if field_ui.over(field_ui.pointer()) else field_ui.pointer()-Vector2(640,390)+sim.look
					f.grenade(sim.s.player+sim.ground_at(ray))
					return
				KEY_3:
					f.holster(not sim.s.field.unarmed)
					hold_fire=true
					return
				KEY_4:
					sim.energy.trigger(sim.s)
					return
				KEY_5: sim.Duty.activate(sim);return
				KEY_6: sim.senses.toggle(sim);return
				KEY_7:
					var cursor=field_ui.pointer()
					var ray=sim.s.field.aim if field_ui.over(cursor) else cursor-Vector2(640,390)+sim.look
					sim.senses.lure(sim,sim.s.player+sim.ground_at(ray))
					return
				KEY_Z: f.special();return
				KEY_V: f.vehicle(0);return
				KEY_Q:
					if page=="arms": action("arm_slot",(edit_slot+1)%sim.s.field.slots.size())
					else: f.switch_weapon()
					return
				KEY_Y: f.swap_ammo();return
				KEY_ALT: f.dodge(sim.ground(controls().move));return
	if event is InputEventMouse:
		var pos=make_input_local(event).position if field_ui.pointer_override==null else field_ui.pointer()
		if live_play():
			route_pointer(event,pos)
			return
		if event is InputEventMouseButton and memo.visible and memo.get_rect().has_point(pos): return
	super._input(event)

func toggle_overlay(which:String):
	if page==which: go("play")
	elif which=="pad": action("extract")
	else: go(which)

func route_pointer(event,pos:Vector2):
	if event is InputEventMouseMotion:
		if page=="map" and field_ui.map_drag: field_ui.map_drag_to(pos)
		if field_ui.scrolling: field_ui.drag_to(pos)
		return
	if not event is InputEventMouseButton: return
	var left=event.button_index==MOUSE_BUTTON_LEFT
	var right=event.button_index==MOUSE_BUTTON_RIGHT
	if not event.pressed:
		if left:
			field_ui.scrolling=false
			hold_fire=false
		if right:
			field_ui.map_drag=false
		return
	if page=="map" and field_ui.MAP_RECT.has_point(pos):
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				field_ui.map_wheel(pos,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
				return
			MOUSE_BUTTON_RIGHT:
				field_ui.map_drag=true
				field_ui.map_last=pos
				return
			MOUSE_BUTTON_MIDDLE:
				field_ui.map_reset()
				return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]:
		var direction=1 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_RIGHT] else -1
		if page=="build" and (field_ui.TRAY.has_point(pos) or not field_ui.over(pos)): field_ui.browse(direction,pos)
		elif field_ui.PANEL.has_point(pos): field_ui.turn_page(direction)
		return
	if right and (view.placing>=0 or target_cmd!=""):
		view.placing=-1
		target_cmd=""
		return
	if field_ui.over(pos):
		if not left: return
		hold_fire=true
		if page=="build" and tab!=2 and field_ui.TRACK.has_point(pos):
			field_ui.drag_begin(pos)
			return
		if page=="map" and field_ui.map_click(pos): return
		for item in buttons:
			if item[0].has_point(pos):
				action(item[1],item[2])
				return
		return
	if not left: return
	var at=sim.s.player+sim.ground_at(pos-Vector2(640,390)+sim.look)
	if target_cmd!="":
		if target_cmd=="order":
			sim.civilians.dispatch(sim,chosen_crew,at)
			sim.s.field.mark=at
		else: sim.field.support(int(target_cmd),at)
		target_cmd=""
		hold_fire=true
	elif view.placing>=0:
		var i=view.placing
		if sim.build(i,at) and not held(KEY_SHIFT) and sim.cfg.builds[i][0] not in ["wall","spikes"]: view.placing=-1
		hold_fire=true

func controls()->Dictionary:
	var cmd=super.controls()
	var pos=field_ui.pointer()
	view.pointer_ui=field_ui.over(pos)
	view.field_page=page
	view.interact_key=field_ui.key(KEY_I)
	view.compact_hud=field_ui.collapsed
	view.placement_cursor=field_ui.pointer_override
	if view.pointer_ui:
		if sim.s.field.aim_set: cmd.aim=sim.s.field.aim
		else: cmd.erase("aim")
	else: cmd.aim=pos-Vector2(640,390)+sim.look
	if view.pointer_ui or target_cmd!="" or view.placing>=0:
		cmd.fire=false
		cmd.aiming=false
	return cmd

func _physics_process(dt):
	if page=="fallen":
		super._physics_process(dt)
		return
	if page=="range": shooting.advance();queue_redraw();return
	var follow=false
	var origin=Vector2.ZERO
	var offset=Vector2.ZERO
	if live_play() and not (bench_mode or preview or capture):
		field_ui.tick(dt)
		update_inspection()
		follow=sim.s.field.riding>=0
		if follow:
			origin=sim.screen(Vector2.ZERO)
		elif sim.s.field.get("city_demo",false) and page=="play":
			var id=tour.closest(sim)
			if id>=0:
				var dist=sim.s.player.distance_to(sim.scenery[id].p)
				offset.y=-107.*(1.-smoothstep(360.,515.,dist))
		if not follow:
			sim.look=sim.look.lerp(offset,1.-exp(-14.*dt))
			if page in ["camp","build"]: sim.look.y=maxf(-88.,sim.look.y)
			elif page!="play": sim.look.x=maxf(-158.,sim.look.x)
	for step in (fast if live_play() else 1):
		super._physics_process(dt)
		if not live_play(): break
	if follow and live_play() and sim.s.field.riding>=0:
		# Anchor to the last view in projected space. Turn cells, buildings
		# and the vehicle's changing silhouette never move the camera.
		var travel=origin-sim.screen(Vector2.ZERO)
		var lag=(sim.look-offset-travel).limit_length(170.)
		sim.look=offset+lag*exp(-dt*18.)
	if live_play(): qa_help=maxf(0,qa_help-dt)

func _process(dt):
	super._process(dt)
	poll_tests()
	if live_play() and fps_on:
		metrics.append(dt*1000)
		if metrics.size()>180: metrics.pop_front()
		if Engine.get_process_frames()%12==0:
			var sorted=metrics.duplicate()
			sorted.sort()
			ms95=sorted[floori(.95*sorted.size())]

func action(key:String,n:=0):
	if key in PANELS or key=="desk": go(key);return
	var f=sim.field
	var s=sim.s
	status=""
	match key:
		"compact":
			field_ui.collapsed=not field_ui.collapsed
			field_ui.zones.clear()
			if not (capture or preview or bench_mode) and (profile_root=="user://profiles" or profile_root.begins_with("user://sandbox/") or profile_root.begins_with("user://interface_demo/")): store_notes()
		"city_demo": tour.start(self)
		"drive_demo": tour.start(self,true)
		"ui_demo": interface_demo()
		"dock_open": toggle_overlay(field_ui.HUD_PAGES[n])
		"toggle_map": toggle_overlay("map")
		"build_tab": field_ui.select_section(n)
		"scroll_by": field_ui.set_offset(field_ui.offset+n*3)
		"plan": field_ui.pick(n)
		"camp_plan": go("build");field_ui.pick(n)
		"maint": upgrading=n==1;infusing=n==2;field_ui.confirm_id=""
		"infuse":
			if camp_training() and n>=0 and n<s.buildings.size():
				var target:Dictionary=s.buildings[n]
				if f.Resonance.nearby(target,s.player) and f.Resonance.unlocked(target):
					target.imprint=f.Resonance.Rules.rules.thresholds[(f.Resonance.phase(target)+1)%5]
					f.power_grid(0.)
			else:f.Resonance.transfer(f,n)
		"clear_pin": s.field.mark=null
		"pin_crew": go("crew")
		"dispatch_crew": sim.civilians.dispatch(sim,chosen_crew,s.field.mark)
		"pin_casualty":
			if sim.civilians.mark_casualty(sim,n): go("map")
		"to_skills": go("skill")
		"back_map": go("map")
		"lab": open_lab()
		"lab_back": close_lab()
		"bench_type":
			if shooting.layout!=0: shooting.sheet=0
			shooting.ammo=n
			shooting.layout=0
			shooting.restart()
		"bench_outfit":
			shooting.team_suit=not shooting.team_suit
			shooting.restart()
		"bench_team":
			shooting.team_only=not shooting.team_only
			shooting.sheet=0
			shooting.restart()
		"bench_layout":
			if n in [1,2]:shooting.team_only=false
			shooting.layout=n;shooting.sheet=0;shooting.restart()
		"bench_page": shooting.sheet=posmod(shooting.sheet+n,shooting.pages);shooting.restart()
		"bench_gait":
			shooting.gait=n
			shooting.comparison.prepare_poses()
			shooting.clock=0
			shooting.comparison.queue_redraw()
		"bench_turn":
			shooting.facing=posmod(shooting.facing+n,8)
			shooting.comparison.queue_redraw()
		"bench_speed": shooting.step_rate=[.25,.5,1.][n];shooting.stopped=false
		"bench_pause": shooting.stopped=not shooting.stopped
		"bench_frame": shooting.stopped=true;shooting.tick()
		"bench_reset": shooting.restart();shooting.stopped=false
		"bench_move": shooting.motion=not shooting.motion;shooting.restart()
		"resume":
			var dest=desk_return
			if dest=="desk": dest="home"
			memo.hide()
			change(dest)
			if not return_state.is_empty():
				tab=return_state.tab
				sector_id=return_state.sector
				view.placing=return_state.placing
				target_cmd=return_state.target
				previous=return_state.previous
		"freeplay": leave_case()
		"legacy": go("legacy")
		"classic_step":
			if not subset.is_empty(): cursor=posmod(cursor+n,subset.size());sync_note()
		"classic_pick": cursor=n;sync_note()
		"related":
			group_id=int((n-1)/6)
			pick=(n-1)%6
			go("desk")
		"case": pick=n;sync_note()
		"group": group_id=n;pick=0;sync_note()
		"start_case": start_case()
		"restore_case": start_case(true)
		"weather":
			if running!="":
				s.field.weather=n
				f.power_grid(0.)
				f.broadcast("天气调整为"+["晴","阴","雨"][n])
		"select_site":
			var loc=s.field.stations[n].p
			s.field.mark=loc
			if running!="": Cases.place(sim,Cases.safe_spawn(sim,loc+Vector2(55,0),0.))
			else: change("map")
		"radio":
			if not field_ui.messages.has(n) or field_ui.messages[n].p==null: return
			s.field.mark=field_ui.messages[n].p
			change("map")
		"operate":
			if n%3!=2 or field_ui.confirm("station"+str(n)): f.operate_station(int(n/3),n%3)
		"mark":
			var id=note_id()
			var record=results.get(id,{})
			record.mark=["未测","通过","问题"][n]
			results[id]=record
			store_notes()
		"next_issue":
			var index=group_id*6+pick
			for step in range(1,Cases.GROUPS.size()*6+1):
				var pos=(index+step)%(Cases.GROUPS.size()*6)
				var entry_id=Cases.LIST[int(pos/6)][pos%6][0]
				if results.get(entry_id,{}).get("mark","")=="问题":
					group_id=int(pos/6)
					pick=pos%6
					sync_note()
					break
		"next":
			pick+=1
			if pick>=6:
				pick=0
				group_id=(group_id+1)%Cases.GROUPS.size()
			sync_note()
		"report": report()
		"audit": run_batch()
		"folder": OS.shell_open(OS.get_user_data_dir())
		"reference": reference(n==1)
		"tab": tab=n;sector_id=0
		"stock_only": stock_only=not stock_only;sector_id=0
		"stock_group":stock_group=posmod(n,f.Stock.GROUPS.size());sector_id=0
		"recipe_material":
			go("industry")
			recipe_material=n
		"recipe_filter":
			var stations=[""]
			for plan in sim.cfg.plans:
				if plan[0] not in stations:stations.append(plan[0])
			recipe_filter=stations[0 if recipe_material>=0 else posmod(stations.find(recipe_filter)+1,stations.size())]
			recipe_page=0
			recipe_material=-1
		"sector": sector_id=n
		"duration": choose_long=n>0
		"bind": binding=n
		"reset_keys": binds={};store_notes()
		"catalog_buy","catalog_sell":
			status="已保存" if db.trade("sell" if key=="catalog_sell" else "buy_item",n,sim.cfg) else "点数或库存不足"
		"trade":
			if not db.trade(["buy","body","tree","hire","sell"][n/100],n%100,sim.cfg): status="点数不足、缺少库存或已经解锁"
			else: status="已保存"
		"back_store": change("home")
		"nextcity": change("prepare");cargo=sim.Catalog.goods(sim.cfg);transfer_page=0;chosen=[0,1,2]
		"test": tool(n)
		"tier": wave_tier=n;selected_enemy=n*3
		"species": selected_enemy=n;wave_tier=int(n/3)
		"rift_skin": rift_skin=n
		"rift_preview":
			if running=="tiers": preview_enemy(selected_enemy)
			else: tool(30)
		"fine":
			if s.field.cash>=30:
				s.field.cash-=30
				s.field.bounty=0
				change("play")
			else: status="需要 30 现金"
		"engrave": f.engrave(sim.cfg.mutations.keys()[tab*4+n])
		"slot_page": action("arm_slot",n*2)
		"void_preview":
			if void_training() and n>=0 and s.field.slots[edit_slot]>=0:
				var id:int=s.field.slots[edit_slot]
				s.field.imprint[sim.cfg.guns[id].key]=f.VoidWeapon.rules.thresholds[mini(n,4)]
				void_preview=-1
			else:void_preview=clampi(n,-1,4)
		"arm_slot":
			void_preview=-1
			if n<0 or n>=s.field.slots.size(): return
			edit_slot=n
			slot_page=int(n/2)
			if s.field.slots[n]>=0: f.select_slot(n)
			else: tab=0
		"assign","equip","arm_buy":
			void_preview=-1
			if n<0 or n>=sim.cfg.guns.size(): return
			if n not in s.field.guns and not s.field.free and f.Production.grade(sim.cfg,sim.cfg.arm_inputs.get(n,{}))==2:
				if not field_ui.confirm("forge"+str(n)+"_"+str(edit_slot)):
					sim.info("高阶制造 · 再点一次确认消耗指定材料")
					return
			f.Production.gunsmith(f,n,edit_slot)
		"mod": f.modify(n)
		"ammo_type":
			if edit_slot==s.field.active_slot: f.swap_ammo()
		"skill_now":
			if edit_slot==s.field.active_slot: f.special()
		"vest":
			if s.field.armor>=100:status="护甲已满"
			elif f.spend(6): s.field.armor=100
		"serum":
			if s.field.serum>0 and s.field.exposure>0:
				s.field.serum-=1
				s.field.exposure=maxf(0,s.field.exposure-70)
			else: status="无血清或当前未感染"
		"convert":f.Stock.salvage(sim,1)
		"recycle":
			if n<0 or n>=sim.cfg.goods.size():return
			if sim.cfg.goods[n].get("effect","")!="gear" or field_ui.confirm("recycle"+str(n)):f.Stock.salvage(sim,n)
		"deposit_all":f.Stock.deposit_materials(sim)
		"drop":
			var bag=sim.actor().bag
			if bag[n]>0:
				var goods=sim.Catalog.goods(sim.cfg)
				goods[n]=mini(sim.cfg.stack[n],bag[n])
				bag[n]-=goods[n]
				sim.add_box(s.player,"cache",goods)
		"house_act":
			var id=f.nearby_house()
			if id!=field_ui.current_house or id<0: status="附近建筑已变化，请重新选择"
			elif n!=3 or field_ui.confirm("demolish"+str(id)):
				if f.house_action(id,n) and n in [0,1,3,4]: change("play")
		"all":
			chosen_crew=[] if not chosen_crew.is_empty() else range(s.field.members.size()).filter(func(i):return s.field.members[i].hp>0)
		"give_eq":
			if chosen_crew.size()!=1: status="选择一名成员后再操作"
			elif n!=3 or field_ui.confirm("release"+str(chosen_crew[0])):
				if f.outfit(chosen_crew[0],n) and n==3: chosen_crew=[]
		"fortify":
			if camp_training() and n>=0 and n<s.buildings.size() and f.Resonance.level(s.buildings[n])==f.Resonance.MAX_LEVEL:
				preload("res://camp/training.gd").reset_level(sim,s.buildings[n])
			else:f.fortify(n)
		"upgrade_toggle": upgrading=not upgrading;infusing=false
		"extend_store": f.extend_storage()
		"scope": f.fit_scope(n)
		"member":
			if n in chosen_crew: chosen_crew.erase(n)
			else: chosen_crew.append(n)
		"job_act":
			if chosen_crew.is_empty(): status="先选择成员"
			elif n==6:
				change("play")
				target_cmd="order"
			else: f.order(chosen_crew,n,s.player)
		"car":
			if field_ui.current_car==(s.field.riding if s.field.riding>=0 else f.nearest_car()): f.vehicle(n)
			else: status="附近车辆已变化，请重新选择"
		"give_car":
			var old=s.field.riding
			var reuse=old>=0 and s.field.cars[old].get("sample",false) and s.field.cars[old].cargo==0
			var pos=s.player
			f.add_car(n,pos)
			var sample=s.field.cars.pop_back()
			sample.sample=true
			var prev_hp=s.field.cars[old].hp if reuse else 0.
			if reuse:
				sample.dir=s.field.cars[old].dir
				s.field.cars[old].hp=0.
			var spot=f.Driving.parking(sim,sample,pos)
			if spot==null:
				if reuse: s.field.cars[old].hp=prev_hp
				field_ui.toast("附近没有足够的停车空间")
				return
			sample.p=spot
			if reuse: s.field.cars[old]=sample
			else:
				s.field.cars.append(sample)
				s.field.riding=s.field.cars.size()-1
			f.board(s.field.riding)
			change("play")
		"move_item":
			if not sim.near_base(): status="需要靠近营地核心"
			else:
				if n<0 or n>=sim.cfg.items.size()*2:return
				var j=n%sim.cfg.items.size()
				var qty:int=sim.cfg.stack[j] if held(KEY_SHIFT) else 1
				if f.Stock.move(sim,j,n<sim.cfg.items.size(),qty)==0:status="物资不足或仓库已满"
		"recipe_page": recipe_page=n
		"qty": orders_qty=maxi(1,orders_qty+n)
		"order_make": f.enqueue(n,orders_qty)
		"skip_order":
			if field_ui.tickets.has(n) and n<s.field.orders.size() and is_same(s.field.orders[n],field_ui.tickets[n]): s.field.orders.remove_at(n)
		"expand": f.expand()
		"remove":
			if n>=0 and n<s.buildings.size() and field_ui.confirm("remove"+str(s.buildings[n].id)): f.dismantle(n)
		"support":
			if n==2: f.support(n,s.player)
			elif n==3:
				if f.spend(5): s.field.shells+=1
			else: change("play");target_cmd=str(n)
		"launch_qa":
			if running=="": status="请从验收台启动一个测试场景"
			else: go("tools")
		_: super.action(key,n)
	if live_play() and status!="": field_ui.toast(status);status=""
	buttons.clear()
	queue_redraw()

func tool(n:int):
	var f=sim.field
	var s=sim.s
	var d=s.field
	var a=sim.actor()
	match n:
		0: d.safe=not d.safe
		1: d.endless=not d.endless
		2: d.freeze=not d.freeze
		3: d.free=not d.free
		4: fast=4 if fast==1 else (10 if fast==4 else 1)
		5: d.pause_spawn=not d.pause_spawn
		6: f.arm()
		7: s.hp=sim.life();s.hunger=100.;d.exposure=0.;s.stamina=100.
		8: Skills.grant(a,350)
		9: f.recruit(s.player+Vector2(42,0))
		10: s.hp=1.;d.exposure=95.;s.hunger=5.
		11: d.parts=0;d.fuel=0;d.energy=0;d.grid=false;f.power_grid(.0)
		12:
			var now=sim.cfg.day*(sim.day()-1)
			seek(now+(sim.cfg.day if sim.night() else sim.cfg.day*.625))
		13: seek(s.time+sim.cfg.day)
		14: seek(sim.max_time-8.)
		15: d.forced_signal=[.6,.0,1.,-1.][[-1.,.6,.0,1.].find(d.forced_signal)]
		16: s.combat=20. if s.combat<=0 else 0.
		17: s.hp=0.;d.safe=false;change("play")
		18: Cases.place(sim,Vector2(0,300))
		19: Cases.place(sim,sim.gate+Vector2(0,350))
		20:
			if not s.nests.is_empty(): Cases.place(sim,s.nests[0].p+Vector2(220,0))
		21: Cases.place(sim,sim.field.base_entry(sim.core()) if not sim.core().is_empty() else Vector2(-130,300))
		22: Cases.place(sim,d.stations[sim.City.RELAY].p)
		23: Cases.place(sim,d.houses[0].p+Vector2(230,0))
		24: Cases.camp(sim)
		25:
			if not sim.core().is_empty(): sim.damage_building(sim.core(),99999)
		26: s.nests.clear()
		27: f.deal(s.boss,999999)
		28: s.boss.hp=0;s.boss.revive=.001
		29: sim.gate_hit(maxf(0.,s.portal.hp-1.))
		30,31,32,33,34:
			if n>=32:
				view.invader_fx.reset()
				sim.crowd.units.clear()
				d.pause_spawn=true
			Cases.group(sim,[1,10,100,500,1000][n-30],wave_tier if n<32 else -1,false,selected_enemy%3,rift_skin)
			fps_on=true
			metrics.clear()
		35: sim.crowd.units.clear();view.invader_fx.reset()
		36:
			replay=sim.snapshot()
			status="当前现场已存为内存快照"
		37:
			if not replay.is_empty():
				sim=World.new()
				sim.restore(replay)
				open_city()
		38:
			if running!="":
				for i in Cases.LIST.size():
					for j in 6:
						if Cases.LIST[i][j][0]==running: group_id=i;pick=j
				start_case()
		39: Cases.group(sim,30,wave_tier,true,selected_enemy%3,rift_skin)
		40: s.field.armor=0;s.hurt=0;d.safe=false;sim.hurt(32.)
		41:
			for b in s.buildings:
				if b.hp>0: sim.damage_building(b,b.hp*.55)
		42: d.special=.0;d.support_cd=.0
		43: sim.s.field.exposure=100.
		44:
			for j in range(9):
				var origin=Vector2(-1280+j*312,300)
				f.add_car(j+11,origin)
				var sample=d.cars.pop_back()
				var spot=f.Driving.parking(sim,sample,origin,true)
				if spot!=null:
					sample.p=spot
					d.cars.append(sample)
		45:
			var q=f.nearest_car()
			if q>=0: d.cars[q].fuel=0.;d.fuel=0.
		46: s.field.energy+=300.;s.field.parts+=300
		47: sim.s.next_wave=sim.s.time+.5;d.pause_spawn=false
	if n in [12,13,14,15,16,18,19,20,21,22,23,27,28,29,30,31,32,33,34,39,44,47]: change("play")
func seek(t:float):
	var s=sim.s
	s.time=clampf(t,0,sim.max_time-1)
	s.tick=roundi(s.time*60)
	s.next_wave=sim.cfg.day*(sim.day()-1)+sim.cfg.day*.625
	if s.next_wave<s.time: s.next_wave+=sim.cfg.day
	s.field.next_refresh=sim.day()+1
	for e in s.nests: e.next=s.time+10
	sim.field.power_grid(.0)

func _draw():
	if page=="fallen":
		buttons.clear()
		var fade:=smoothstep(.82,1.45,sim.presentation_time)
		draw_rect(Rect2(0,0,1280,720),Color(.08,.016,.045,.12+.45*fade))
		return
	if page!="map" and field_ui.map_view and field_ui.map_view.visible: field_ui.hide_map()
	if page=="range":
		draw_lab()
		return
	if page=="legacy":
		legacy_desk()
		return
	if page=="desk":
		desk()
		return
	if page in ["confirm","pause"] and view.visible:
		field_ui.pause_drawer()
		return
	if live_play():
		hud()
		return
	if page in PANELS:
		panel()
		return
	super._draw()
	if page=="home":
		btn(515,612,155,53,"F1   功能验收台","desk")

func desk():
	buttons.clear()
	rect(0,0,1280,720,Color("0c151f"))
	rect(0,0,1280,87,Color("111f2c"))
	rect(32,23,5,39,GOLD)
	txt(53,52,"位面入侵保卫战",29,PALE,true)
	txt(289,51,"验收台   R5.7",19,GOLD,true)
	var count=0
	var bad=0
	for id in results:
		if id.begins_with("classic_"): continue
		var value=results[id]
		if value.get("mark","")=="通过": count+=1
		if value.get("mark","")=="问题": bad+=1
	txt(428,43,"%d / 60  已通过     %d 项问题"%[count,bad],16,MINT)
	bar(428,56,172,float(count+bad)/60.,MINT)
	btn(624,22,123,43,"一键自检" if not batch_active else "自检中","audit",0,false,not batch_active)
	btn(756,22,137,43,"导出记录","report")
	btn(904,22,142,43,"打开目录","folder")
	btn(1057,22,188,43,"返回现场   F1" if view.visible or running!="" else "自由游玩","resume" if view.visible or running!="" else "freeplay",0,true)
	txt(34,123,"测试分组",16,FAINT)
	txt(256,123,"检查项目",16,FAINT)
	for i in Cases.GROUPS.size():
		var y=140+i*43
		btn(32,y,201,39,"%02d    %s"%[i+1,Cases.GROUPS[i]],"group",i,group_id==i)
	for j in 6:
		var row=Cases.LIST[group_id][j]
		var y=140+j*72
		var result=results.get(row[0],{}).get("mark","未测")
		btn(254,y,349,63,row[1],"case",j)
		if pick==j:
			rect(254,y,4,63,GOLD)
			draw_rect(Rect2(254,y,349,63),GOLD,false,1.)
		txt(542,y+37,result,15,MINT if result=="通过" else (DANGER if result=="问题" else FAINT))
	rect(626,106,620,466,Color("142636"))
	var row=entry()
	txt(660,150,"项目    %02d  /  60"%(group_id*6+pick+1),15,MINT)
	var saved_path=test_root+row[0]+("/hardcore/" if row[0]=="hard" else "/normal/")+"campaign.dat"
	btn(891,126,161,39,"下一条问题","next_issue",0,false,bad>0)
	btn(1065,126,147,39,"继续该项存档","restore_case",0,false,FileAccess.file_exists(saved_path) or FileAccess.file_exists(saved_path+".bak"))
	txt(657,199,row[1],30,PALE,true)
	txt(660,246,"操作",15,GOLD)
	lines(660,277,hints(row[2]),532,17,PALE)
	txt(660,338,"预期现象",15,GOLD)
	lines(660,368,hints(row[3]),540,16,FAINT)
	btn(659,489,95,48,"通过","mark",1)
	btn(762,489,95,48,"问题","mark",2)
	btn(865,489,91,48,"清除","mark",0)
	btn(964,489,95,48,"下一项","next")
	btn(1067,489,151,48,"开始 / 重置","start_case",0,true)
	rect(32,591,1214,97,Color("132432"))
	btn(49,600,162,40,"F9   武器试射场","lab",0,true)
	btn(221,600,139,40,"实时建造体验","ui_demo")
	btn(370,600,111,40,"城市漫游","city_demo")
	btn(491,600,120,40,"车辆试驾","drive_demo",0,true)
	txt(51,662,launchnote if launchnote!="" else "旧版对照沿用原 3D 工程和旧规则，在独立窗口运行。",15,MINT)
	btn(626,599,170,39,"旧版 399 项对照","legacy")
	btn(814,608,193,55,"旧版完整流程","reference",0)
	btn(1019,608,198,55,"旧版测试模式","reference",1)
	if running!="": btn(640,642,150,35,"自由游玩","freeplay")
func filter_legacy(query:String):
	var term=query.strip_edges().to_lower()
	subset=legacy.filter(func(row): return term=="" or term in (str(row.topic)+str(row.label)).to_lower() or str(int(row.id))==term)
	cursor=0
	if page=="legacy":
		memo.visible=not subset.is_empty()
		sync_note()
		buttons.clear()
		queue_redraw()
func legacy_desk():
	buttons.clear()
	rect(0,0,1280,720,Color("0c151f"))
	rect(0,0,1280,87,Color("111f2c"))
	rect(32,23,5,39,GOLD)
	txt(53,52,"旧版逐条对照",27,PALE,true)
	var done=0
	var bad=0
	for id in results:
		if id.begins_with("classic_"):
			if results[id].get("mark","")=="通过": done+=1
			elif results[id].get("mark","")=="问题": bad+=1
	txt(275,50,"%d / 399 已通过     %d 项问题"%[done,bad],17,MINT)
	btn(673,22,161,43,"导出记录","report")
	btn(850,22,161,43,"打开目录","folder")
	btn(1027,22,218,43,"回到 2D 验收台","desk",0,true)
	var first=int(cursor/9)*9
	for j in 9:
		var n=first+j
		if n>=subset.size(): break
		var row=subset[n]
		var label=str(row.label)
		if label.length()>22: label=label.substr(0,21)+"…"
		var y=162+j*48
		btn(32,y,568,43,"%03d    %s"%[row.id,label],"classic_pick",n)
		if n==cursor: draw_rect(Rect2(32,y,568,43),GOLD,false,1.5)
		var mark=results.get("classic_"+str(int(row.id)),{}).get("mark","未测")
		txt(543,y+27,mark,15,MINT if mark=="通过" else (DANGER if mark=="问题" else FAINT))
	rect(626,106,620,472,Color("142636"))
	if not subset.is_empty():
		var row=subset[cursor]
		txt(660,153,"旧版    %03d     /     %s"%[row.id,row.topic],19,MINT,true)
		lines(660,201,row.label,540,21,PALE)
		txt(660,298,"按旧版原始条件核对，数值和实现可能与 2D 不同。",16,FAINT)
		var ref_id=int(row.related)
		if ref_id>0:
			var related=Cases.LIST[int((ref_id-1)/6)][(ref_id-1)%6]
			btn(660,332,536,53,"查看相关 2D 场景    %02d    %s"%[ref_id,related[1]],"related",ref_id,true)
		else: txt(660,361,"仅在旧版中核对。请使用下方旧版入口。",18,GOLD)
		for i in 3: btn(660+134*i,490,125,47,["通过","问题","清除"][i],"mark",[1,2,0][i])
		btn(1062,490,134,47,"下一项","classic_step",1)
		btn(32,620,137,45,"上一页","classic_pick",maxi(0,first-9),false,first>0)
		btn(181,620,137,45,"下一页","classic_pick",first+9,false,first+9<subset.size())
		txt(341,649,"筛选结果    %d / %d"%[cursor+1,subset.size()],17,MINT)
	else: txt(662,201,"没有匹配项，请更换关键词。",19,FAINT)
	btn(642,610,267,53,"旧版完整流程","reference",0)
	btn(925,610,278,53,"旧版测试模式","reference",1)
	txt(32,701,launchnote if launchnote!="" else "这里保留旧版自检的原始断言。自动结果见自检日志，人工结论独立保存。",16,FAINT)

func lines(x,y,words,width,sz,col):
	var line=""
	for ch in words:
		if font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>width:
			txt(x,y,line,sz,col)
			y+=sz+8
			line=""
		line+=ch
	txt(x,y,line,sz,col)

func hud():
	field_ui.draw()
	if sim.s.field.get("city_demo",false): tour.guide(self)
	if running=="tiers" and page=="play" and sim.s.field.get("rift_lab",false):
		var spec=sim.rift.book[selected_enemy]
		var tip=spec.skill+"   /   "+spec.origin
		if selected_enemy==20: tip+="  ·  "+sim.rift.SKINS[rift_skin]
		if selected_enemy>=18: tip+="    O 拆节点"
		if selected_enemy>=24: tip+="，再近身 O"
		rect(370,85,540,64,Color("081923df"))
		txt(385,109,"Lv.%d  %s    "%[wave_tier+1,spec.name]+tip,16,GOLD,true)
		txt(385,135,"[  ] 切换    F2 选怪    反斜杠 "+("解冻" if sim.s.field.freeze else "冻结")+("    ·    免伤演示" if sim.s.field.safe else "    ·    实战"),15,MINT)


func tabs(names:Array,y=145):
	var w=floori(1036./names.size())
	for i in names.size(): btn(125+i*w,y,w-8,42,names[i],"tab",i,i==tab)
func panel():
	buttons.clear()
	rect(0,0,1280,720,Color("050d17c9"))
	rect(88,36,1104,648,Color("102130fb"))
	rect(88,36,6,648,GOLD)
	txt(126,94,PANELS[page],31,GOLD,true)
	var s=sim.s
	if view.visible:
		var d=s.field
		txt(452,90,"建材 %d   制造材料 %d   现金 %d   异能 %d   电力 %d / %d"%[sim.actor().bag[1],d.parts,d.cash,d.energy,d.load,d.power],15,MINT)
	btn(1011,61,145,45,"返回   Esc","back_store" if page=="store" else "play")
	rect(126,119,1026,1,Color("3b5261"))
	match page:
		"tools": tools_panel()
		"store": store_panel()
		"keys":
			for i in HOT.size():
				var b=HOT[i]
				var caption="按下新键" if i==binding else OS.get_keycode_string(binds.get(str(b),b))
				btn(125+i%4*260,133+int(i/4)*45,248,39,KEY_NAMES[i]+"    "+caption,"bind",i,i==binding)
			btn(126,592,230,42,"恢复默认按键","reset_keys")
			txt(388,620,"点击后按下新键，重复的按键会对调。Esc 取消。",16,FAINT)
	if status!="": txt(127,660,status,16,GOLD)
	elif view.visible and sim.note_time>0: txt(127,660,sim.note,15,FAINT)

func tools_panel():
	tabs(["现场与时间","怪群与传送","营地与故障","入侵者 · 27 种"])
	if tab==3: roster();return
	var d=sim.s.field
	var labels=["免伤","无限弹药","冻结怪群","免费建造","时间 ×%d"%fast,"暂停刷怪","全装备与物资","恢复状态","增加经验","招募一人","濒死与饥饿","清空材料与能源","切换昼夜","推进一天","结束前 8 秒","信号 %.0f%%"%roundi(sim.signal_power()*100),"切换交战","模拟阵亡","回到出生点","前往传送门","前往能量点","前往营地","前往中继","前往建筑","建立营地","摧毁核心","清除能量点","击倒守门者","复活守门者","门剩 1 耐久","追加 1 只","追加 10 只","重置 100 只","重置 500 只","重置 1000 只","清空怪物","记住现场","还原现场","重开当前项","攻营 30 只","受伤 32","建筑受损","重置冷却","满感染","生成车队","耗尽油料","增加能源材料","下一波来袭"]
	var ids=[range(18),[18,19,20,21,22,23,30,31,32,33,34,35],[24,25,26,27,28,29,39,40,41,42,43,44,45,46,47]][tab]
	var toggles=[d.safe,d.endless,d.freeze,d.free,fast>1,d.pause_spawn]
	if tab==1:
		for i in 9:
			btn(126+i%5*206,206+int(i/5)*47,198,40,str(i+1)+"  "+sim.rift.TITLES[i],"tier",i,i==wave_tier)
	for j in ids.size():
		var id=ids[j]
		var flag=id<6 and toggles[id]
		btn(126+j%4*259,(307 if tab==1 else 203)+int(j/4)*57,248,48,labels[id]+("   开" if flag and id!=4 else ""),"test",id,flag)
	txt(127,524,"时间跳转只设置时钟，不补算跳过的战斗。怪群重置会清空旧怪，追加使用当前选中档位。",16,FAINT)
	for i in 3: btn(126+i*259,553,248,49,labels[36+i],"test",36+i,false,i==0 or (i==1 and not replay.is_empty()) or (i==2 and running!=""))
	btn(903,553,248,49,"回到行动   F2","play",0,true)

func store_panel():
	var p=db.data
	txt(405,91,"点数 %d     通关 %d     传送门印记 %d    %s"%[p.points,p.awards,p.gate_marks,"普通" if mode=="normal" else "硬核"],18,MINT)
	tabs(["商城与交易所","强化仓","基因库"])
	if tab==0:
		var pages=ceili(sim.cfg.items.size()/4.)
		sector_id=clampi(sector_id,0,pages-1)
		if sector_id==0:
			for i in sim.cfg.shop.size():
				var q=sim.cfg.shop[i]
				var owned=(i in [4,5] and i+2 in p.unlocked) or (i>=6 and i in p.blueprints)
				btn(126+i%2*518,205+int(i/2)*57,506,46,q[0]+("    已拥有" if owned else "    %d 点"%q[1]),"trade",i,false,not owned)
		for i in range(sector_id*4,mini(sector_id*4+4,sim.cfg.items.size())):
			var spec=sim.cfg.goods[i]
			if sector_id>0:
				btn(126+i%2*518,205+int(i%4/2)*57,506,46,spec.name+(" × %d    %d 点"%[spec.stack,spec.buy] if spec.has("buy") else "   仅限搜集"),"catalog_buy",i,false,spec.has("buy"))
			btn(126+i%4*258,471,245,46,"出售一组 "+spec.name+" · "+str(p.stock[i]),"catalog_sell",i,false,p.stock[i]>0)
		if pages>1:
			btn(848,526,130,41,"上一页","sector",posmod(sector_id-1,pages))
			btn(985,526,170,41,"下一页  %d / %d"%[sector_id+1,pages],"sector",(sector_id+1)%pages)
		txt(127,553,"图纸在下一局提供配件或制造材料，能力仍需在出发前选择。",16,FAINT)
	elif tab==1:
		for i in 7: btn(126,206+i*51,420,42,"%s    Lv.%d    %d 点"%[sim.cfg.body[i].name,p.body[i],12+5*p.body[i]],"trade",100+i)
		txt(587,251,"枪械技能树    %d / 10"%p.mastery,23,MINT)
		if p.mastery<10:
			var q=sim.cfg.tree[p.mastery]
			txt(586,312,q.name,21)
			txt(586,351,q.desc,17,FAINT)
			btn(587,382,317,51,"学习    %d 点"%q.cost,"trade",200,true)
		txt(586,501,"强化跨局保留，不同模式各自独立。",16,FAINT)
	else:
		txt(128,236,"撤离与胜利登记存活成员。每局可花 40 点召回一人。",19,MINT)
		for j in 12:
			var i=sector_id*12+j
			if i>=p.dna.size(): break
			btn(126+j%3*342,276+int(j/3)*56,327,47,p.dna[i]+("    已预约" if p.get("hire",-1)==i else "    召回"),"trade",300+i,false,p.get("hire",-1)<0)
		btn(126,516,169,40,"翻页","sector",(sector_id+1)%maxi(1,ceili(p.dna.size()/12.)))
	btn(867,584,275,47,"准备进城","nextcity",0,true)

const BATCH=["studio","catalog","rules","session","systems","invasion","civilians","pedestrian_routes","pedestrian_controls","crew_drive","full_day","classic"]
const SUITES=["正式内容包","物品与装备","2D 战斗与生存","菜单与存档","功能与控制台","位面入侵","市民战斗与救治","市民与队伍寻路","地图指令","队员驾驶","四小时模拟","旧版回归"]
var batch_pid=-1
var batch=-1
var result_lines=[]
var batch_loc=""
var last_poll=0
var batch_active=false
func run_batch():
	if batch_active: return
	batch_active=true
	batch=0
	result_lines=[]
	batch_loc=OS.get_user_data_dir().path_join("自检-"+Time.get_datetime_string_from_system().replace(":","-"))
	if DirAccess.make_dir_recursive_absolute(batch_loc)!=OK:
		batch_active=false
		launchnote="无法写入日志目录"
		return
	launch_part()
func launch_part():
	var key=BATCH[batch]
	var classic=key=="classic"
	var exe=OS.get_executable_path()
	var bin=exe.get_base_dir()
	var args=PackedStringArray(["--headless","--quit-after","3400","--log-file",batch_loc.path_join(key+".log")])
	if not OS.has_feature("template"):
		bin=ProjectSettings.globalize_path("res://../EchoCity-Check-R5.7-Windows/").simplify_path()
		if not classic: args.append_array(["--path",ProjectSettings.globalize_path("res://")])
	if classic: exe=bin.path_join("Reference/Classic.exe")
	args.append_array(["--","--audit" if classic else "--audit-"+key])
	if key=="pedestrian_routes": args.append("--survey")
	if classic: args.append("--isolated-test")
	batch_pid=OS.create_process(exe,args,false) if FileAccess.file_exists(exe) else -1
	launchnote="正在检查 %d / %d    %s"%[batch+1,BATCH.size(),SUITES[batch]]
func poll_tests():
	if not batch_active or Time.get_ticks_msec()<last_poll+300: return
	last_poll=Time.get_ticks_msec()
	if batch_pid>0 and OS.is_process_running(batch_pid): return
	var log_path=batch_loc.path_join(BATCH[batch]+".log")
	var log_text=FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var done=(("TEST OK:" in log_text) if BATCH[batch]=="classic" else ("AUDIT_RESULT 0" in log_text)) and not ("ERROR:" in log_text or "FAIL -" in log_text)
	result_lines.append(SUITES[batch]+"    "+("通过" if done else "请检查日志")+"    "+BATCH[batch]+".log")
	var code=FileAccess.open(batch_loc.path_join("自检汇总.txt"),FileAccess.WRITE)
	if code:
		code.store_string("\ufeff"+"\n".join(result_lines))
		code.close()
	batch+=1
	if batch<BATCH.size(): launch_part()
	else:
		batch_active=false
		var failed="\n".join(result_lines).count("请检查日志")
		launchnote="自检已完成    %d / %d 组通过    打开目录查看自检汇总"%[BATCH.size()-failed,BATCH.size()]
		print("QA_DONE ",BATCH.size()-failed," / ",BATCH.size())
		if OS.get_cmdline_user_args().has("--auto-check"): get_tree().quit(failed)
	queue_redraw()

func open_lab():
	if page=="range": return
	return_from_lab=page
	page="range"
	buttons.clear()
	memo.hide()
	finder.hide()
	if not shooting:
		shooting=preload("res://range_board.gd").new()
		add_child(shooting)
		shooting.sound.connect(range_sound)
	else:
		shooting.show()
		shooting.restart()
	shooting.muted=view.muted
	shooting.stopped=false
	queue_redraw()
func range_sound(i:int):
	if view.muted: return
	if i>=100:audio.play("tool_"+sim.cfg.guns[i-100].owner)
	else:audio.fire(i)
func close_lab():
	audio.silence()
	field_ui.scrolling=false
	shooting.hide()
	shooting.comparison.clear_poses()
	page=return_from_lab
	if page=="desk" or page=="legacy":
		memo.visible=page=="desk" or not subset.is_empty()
		finder.visible=page=="legacy"
		sync_note()
	hold_fire=true
	buttons.clear()
	queue_redraw()
func draw_lab():
	buttons.clear()
	rect(0,0,1280,720,Color("0c151f"))
	rect(0,0,1280,74,Color("111f2c"))
	rect(35,21,5,32,GOLD)
	txt(54,48,"试射场",24,PALE,true)
	for j in 4: btn(157+121*j,16,115,43,["六路演示","弹种比较","投掷与近战","持械动作"][j],"bench_layout",j,shooting.layout==j)
	if shooting.layout in [0,3]:btn(641,16,122,43,"干员专武","bench_team",0,shooting.team_only)
	if shooting.team_only:
		btn(771,16,145,43,("制服" if shooting.team_suit else "原服")+"    ⇄   Tab","bench_outfit")
		if shooting.layout==0:btn(924,16,161,43,"枪械 Y  "+sim.cfg.ammo[shooting.ammo].name,"bench_type",(shooting.ammo+1)%sim.cfg.ammo.size())
		else:txt(932,43,"左站立    右切换动作",15,MINT)
	elif shooting.pages>1:
		btn(771,16,46,43,"←","bench_page",-1)
		txt(830,43,"%d / %d"%[shooting.sheet+1,shooting.pages],15,MINT)
		btn(886,16,49,43,"→","bench_page",1)
		if shooting.layout==0: btn(942,16,143,43,"枪械 Y  "+sim.cfg.ammo[shooting.ammo].name,"bench_type",(shooting.ammo+1)%sim.cfg.ammo.size())
	elif shooting.layout==0:
		if sim.cfg.ammo.size()>3: btn(779,16,293,43,"Y  切换弹种    "+sim.cfg.ammo[shooting.ammo].name,"bench_type",(shooting.ammo+1)%sim.cfg.ammo.size())
		else:
			for j in sim.cfg.ammo.size(): btn(773+105*j,16,99,43,sim.cfg.ammo[j].name,"bench_type",j,j==shooting.ammo)
	elif shooting.layout==3: txt(786,43,"左侧站立    右侧切换动作和朝向",16,MINT)
	else: txt(732,43,"试射不消耗本局物资。",16,MINT)
	btn(1093,16,151,43,"返回     F9","lab_back")
	if shooting.layout==3:
		for i in shooting.STANCES.size(): btn(35+89*i,653,81,44,shooting.STANCES[i],"bench_gait",i,shooting.gait==i)
		btn(672,653,79,44,"←","bench_turn",-1)
		txt(779,682,shooting.DIRECTIONS[shooting.facing],17,MINT)
		btn(843,653,79,44,"→","bench_turn",1)
		btn(955,653,146,44,"继续   空格" if shooting.stopped else "暂停   空格","bench_pause")
		btn(1112,653,130,44,"逐帧","bench_frame")
		return
	for j in 3: btn(35+99*j,653,92,44,["0.25 ×","0.5 ×","1 ×"][j],"bench_speed",j,shooting.step_rate==[.25,.5,1.][j])
	btn(363,653,139,44,"继续   空格" if shooting.stopped else "暂停   空格","bench_pause")
	btn(513,653,134,44,"逐帧    →","bench_frame")
	btn(658,653,128,44,"重放    R","bench_reset")
	btn(796,653,134,44,"移动操作","bench_move",0,shooting.motion,shooting.layout!=2)
	txt(992,681,"第 %03d 帧      F4 截图"%(shooting.clock%150),16,MINT)
