extends Node2D
const Art=preload("res://armament.gd")
const SenseTiming=preload("res://tests/load_marks.gd")
const World=preload("res://world.gd")
const Profile=preload("res://progress.gd")
const Painter=preload("res://painter.gd")
const Skills=preload("res://talents.gd")
const GOLD=Color("ffca53")
const MINT=Color("72ebd7")
const FAINT=Color("aec1ca")
const DANGER=Color("ff8064")
const DARK=Color("0a1823f5")
const PALE=Color("f2f6ed")
const OUTCOMES={"gate":"传送门已摧毁","survive":"守过最后一夜","extract":"成功撤离","dead":"行动失败","abandon":"已放弃本局"}
const MOTIONS={"idle":"警戒","walk":"行走","run":"快跑","side":"侧移","back":"后退","sneak":"静步"}
var sim=World.new()
var db=Profile.new()
var view=Painter.new()
var audio=preload("res://foley.gd").new()
var mode:="normal"
var page:="home"
var font=SystemFont.new()
var bold=SystemFont.new()
var buttons:Array=[]
var cargo:Array=sim.Catalog.goods(sim.cfg)
var transfer_page=0
const Agents=preload("res://hero/roster.gd")
var selected_agent:=Agents.chosen(Agents.DEFAULT,false)
var chosen:Array=[0,1,2]
var choose_long:=false
var binds={}
var jump:=false
var accelerated:=false
var status:=""
var writable:=true
var hold_fire:=false
var pause_on_focus_loss:=true
var profile_root:="user://profiles"
var capture:=false
var title_art:Texture2D
var radar_paper
var preview:=false
var step_id:=0
var bench:=0
var timings:Array=[]
var start_us:=0
var bench_camp:=false
var bench_senses:=false
var sensory_load
var bench_mode:=false
var bench_energy:=false
var bench_peak:=0
var bench_pulled:=0
var bench_peak_flight:=0
var bench_duration:=420
var play_frame_pending:=false
var just_saved:=0.0
var preview_action:=""

func _ready():
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Arial"])
	bold.font_names=font.font_names
	bold.font_weight=800
	get_tree().auto_accept_quit=false
	view.z_index=-1
	add_child(view)
	add_child(audio)
	if DisplayServer.get_name()!="headless":
		radar_paper=preload("res://ui/radar_cache.gd").new()
		add_child(radar_paper)
	view.hide()
	var args=OS.get_cmdline_user_args()
	capture=args.has("--smoke")
	preview=args.has("--film")
	bench_mode=args.has("--bench")
	if capture or preview or bench_mode: profile_root="user://internal_test"
	if bench_mode:
		bench=int(args[args.find("--bench")+1])
		bench_energy=args.has("--energy-bench")
		bench_senses=args.has("--sense-bench")
		bench_camp=args.has("--camp-bench") or bench_senses
		if args.has("--long"): bench_duration=5460
		if args.has("--half-minute"): bench_duration=1860
	load_mode("normal")
	view.mode(not args.has("--flat"))
	if capture or preview or bench_mode:
		sim.start(648,[0,1,2],[90,15,4,2])
		open_city()
		if preview: sim.s.player=Vector2(-710,185)
		if bench_mode: prepare_bench()
		if capture: page="home"; view.hide()

func load_mode(key:String):
	mode=key
	writable=db.open(mode,profile_root)
	if not writable:
		page="error"
		status="无法安全读取存档。请检查存档文件。"
		return
	cargo=sim.Catalog.goods(sim.cfg);transfer_page=0
	chosen=[0,1,2]
	page="home" if db.data.pending.is_empty() else "result"
	status=""

func open_city():
	if view.reticle==null:view.reticle=preload("res://hero/reticle.gd").new()
	sim.pick_enemy=pick_visible
	view.load_city(sim)
	view.attach(sim)
	sim.fx.connect(sound)
	view.show()
	title_art=null
	view.placing=-1
	accelerated=false
	page="play"
	status=""
	hold_fire=true
	jump=false
	view.update_rig()

func sound(key:String,p:Vector2,direction:Vector2):
	if view.muted or (bench_mode and not bench_senses) or not audio.mixer:return
	audio.mixer.event(sim,key,p,direction)

func save(manual:=false)->bool:
	if preview or capture or bench_mode: return true
	if not db.save(sim,manual):
		status="存档写入失败，请检查磁盘后重试"
		return false
	just_saved=1.6
	return true

func live_play()->bool:
	return page=="play"

var draining:=false
func shutdown_game():
	if draining:return
	draining=true
	set_process_input(false)
	set_physics_process(false)
	set_process(false)
	if is_instance_valid(audio) and audio.mixer:
		view.muted=true
		audio.silence()
		# Let pending AudioStreamPlayer2D stops pass through the audio driver
		# before tearing down the buses. Nothing advances while we drain.
		await get_tree().create_timer(.12,true,false,true).timeout
	get_tree().quit()

func _notification(what):
	if sim and sim.party:return # Co-op owns its shutdown and never seals a solo save.
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		audio.silence()
		if view.visible and page!="fallen" and not preview and not capture and not bench_mode:
			if sim.s.outcome!="":
				if not db.seal(sim): return
			elif not save(): return
		shutdown_game()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and pause_on_focus_loss and live_play() and not (preview or capture or bench_mode):
		change("pause")

func change(which:String):
	page=which
	hold_fire=true
	jump=false
	view.placing=-1
	status=""
	buttons.clear()
	queue_redraw()

func _input(event):
	if page=="fallen":return
	if preview or capture or bench_mode: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT and view.placing>=0:
			view.placing=-1
			return
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		# Use the click's own position even when the cursor has already
		# moved between the event and the next rendered frame.
		var p=make_input_local(event).position
		if page=="play" and view.placing>=0:
			if sim.build(view.placing,sim.s.player+sim.ground_at(p-Vector2(640,390))): view.placing=-1
			hold_fire=true
			return
		for entry in buttons:
			if entry[0].has_point(p):
				action(entry[1],entry[2])
				return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var k=event.keycode
	if k==KEY_ESCAPE:
		if view.placing>=0: view.placing=-1
		elif page=="play": change("pause")
		elif page in ["prepare","help"]: change("home")
		elif page=="confirm": change("pause")
		elif page not in ["home","result","error","retry"]: change("play")
		return
	if page=="home" and k==KEY_ENTER: action("enter")
	elif page=="prepare" and k==KEY_ENTER: action("new")
	elif not live_play():
		if (page=="pack" and k==KEY_B) or (page=="map" and k==KEY_TAB) or (page=="camp" and k==KEY_X) or (page=="pause" and k==KEY_P): change("play")
	else:
		match k:
			KEY_SPACE: jump=true
			KEY_3: sim.field.holster(not sim.s.field.unarmed);hold_fire=true
			KEY_P: change("pause")
			KEY_M:
				view.muted=not view.muted
				if view.muted:audio.silence()
				sim.info("现场声音   ·   "+("关闭" if view.muted else "开启"))
			KEY_F6:
				view.mode(not view.use_rig)
				sim.info("角色表现  ·  "+("3D 骨骼" if view.use_rig else "2D 八方向"))
			KEY_E: sim.interact()
			KEY_1: sim.item(3)
			KEY_2: sim.item(2)
			KEY_X: change("camp")
			KEY_B: change("pack")
			KEY_TAB: change("map")
			KEY_U: change("skill")
			KEY_T: action("extract")
			KEY_F5:
				if mode=="normal": save(true)
				else: sim.info("硬核模式仅自动保存")
			KEY_G:
				if sim.front24: sim.info("三夜封锁按正常速度计时，摧毁传送门可提前获胜")
				elif sim.s.nests.is_empty() and sim.crowd.units.is_empty(): accelerated=not accelerated
				else: sim.info("清除能量点与余敌后可加速")

func action(key:String,n:=0):
	var a=db.data
	match key:
		"exit": shutdown_game()
		"home":
			if view.visible and not save(): return
			view.hide()
			load_mode(mode)
		"mode": load_mode("normal" if n==0 else "hardcore")
		"help","camp","pack","skill","map","pause","play","confirm": change(key)
		"enter":
			if not a.active.is_empty():
				sim=World.new()
				sim.restore(a.active)
				open_city()
			else:
				cargo=sim.Catalog.goods(sim.cfg);transfer_page=0
				change("prepare")
		"manual":
			if db.restore_manual(): action("enter")
			else: status="读取失败"
		"save": 
			if save(true): status="手动存档已保存"
		"new":
			sim=World.new()
			sim.configure(choose_long,not choose_long)
			if chosen.is_empty(): status="请至少选择一项能力"
			elif db.start(sim,chosen,cargo,selected_agent): open_city()
			else: status="进城失败，请确认物资和存档"
		"select":
			if n in chosen: chosen.erase(n)
			elif chosen.size()<3: chosen.append(n)
		"items_page": transfer_page=n
		"plus","minus":
			var stock=a.stock if page=="prepare" else (a.pending.cargo if page=="result" else sim.actor().bag)
			var cap=3 if page=="prepare" else (0 if page=="result" else sim.capacity())
			var old=cargo[n]
			var count=int(sim.cfg.stack[n]) if held(KEY_SHIFT) else 1
			cargo[n]=clampi(old+(count if key=="plus" else -count),0,stock[n])
			while page!="result" and sim.slots(cargo)>cap and cargo[n]>old: cargo[n]-=1
		"extract":
			cargo=sim.Catalog.goods(sim.cfg);transfer_page=0
			change("pad")
		"launch":
			if sim.project(cargo): change("play")
		"cancel":
			sim.cancel_pad()
			change("play")
		"abandon": sim.finish("abandon"); end_run()
		"settle":
			if db.settle(cargo,sim.cfg.sell): load_mode(mode)
			else: status="无法写入结算，请重试"
		"use": sim.item(n)
		"place": change("play"); view.placing=n
		"guard","job","take","load","meal","repair":
			sim.note=""
			sim.manage(key)
			status=sim.note
		"roll":
			if Skills.roll(sim.actor(),n,sim.cfg): save()
		"apply":
			var before=sim.life()
			if Skills.choose(sim.actor(),n):
				sim.s.hp+=sim.life()-before
				save()
				if sim.actor().credits==0: change("play")
		"retry": end_run()
	buttons.clear()
	queue_redraw()

func end_run():
	if db.seal(sim):
		cargo=sim.Catalog.goods(sim.cfg);transfer_page=0
		if sim.s.outcome=="dead" and view.use_rig and view.visible:
			sim.presentation_time=0.
			change("fallen")
		else:
			view.hide()
			change("result")
	else: change("retry")

func key_hint(key:int)->String:
	return OS.get_keycode_string(binds.get(str(key),key))
func hints(source:String)->String:
	if binds.is_empty(): return source
	var matcher=RegEx.new()
	matcher.compile("(?<![a-zA-Z0-9])(Shift|Ctrl|Alt|Tab|[A-Z])(?![a-zA-Z0-9])")
	var hits=matcher.search_all(source)
	hits.reverse()
	for hit in hits:
		var code=OS.find_keycode_from_string(hit.get_string())
		if binds.has(str(code)):
			source=source.left(hit.get_start())+key_hint(code)+source.substr(hit.get_end())
	return source
func held(key:int)->bool:
	return Input.is_key_pressed(binds.get(str(key),key))
func mouse_held(button:MouseButton)->bool:
	return Input.is_mouse_button_pressed(button)
func pick_visible()->Dictionary:
	if view.pointer_ui or view.placing>=0 or not live_play() or not sim.s.field.aim_set:return {}
	return view.reticle.pick(sim.s.field.aim+Vector2(640,390)-sim.look)

func controls()->Dictionary:
	var move=Vector2(int(held(KEY_D))-int(held(KEY_A)),int(held(KEY_S))-int(held(KEY_W)))
	if not mouse_held(MOUSE_BUTTON_LEFT): hold_fire=false
	var input={"move":move,"aim":get_local_mouse_position()-Vector2(640,390)+sim.look,"jump":jump,"quiet":held(KEY_CTRL),"sprint":held(KEY_SHIFT),"aiming":false,"fire":not hold_fire and view.placing<0,"melee":held(KEY_F),"reload":held(KEY_R)}
	input.fire=input.fire and mouse_held(MOUSE_BUTTON_LEFT)
	jump=false
	return input

func _physics_process(dt):
	if page=="fallen":
		sim.presentation_time+=dt
		view.animate(dt)
		queue_redraw()
		if sim.presentation_time>=1.45:
			view.hide()
			change("result")
		return
	# Godot may flush the draw queue between physics and idle callbacks.
	# Submit the latest simulation state once, even after catch-up ticks.
	var defer_paint:=is_processing() and live_play()
	if not defer_paint: queue_redraw()
	if capture: screenshots()
	if not live_play(): return
	if SenseTiming.active:SenseTiming.start("physics")
	var input=controls()
	if bench_mode: input=benchmark()
	elif preview: input=film()
	if preview and step_id in [66,162,244,380,503,602,708,773]: grab(step_id)
	just_saved=maxf(0,just_saved-dt)
	if sim.s.player.distance_to(sim.gate)<800 or not sim.s.pad.is_empty(): accelerated=false
	for i in (4 if accelerated else 1):
		sim.advance(dt,input)
		if bench_camp: preload("res://tests/camp_load.gd").replenish(sim,bench,step_id)
		if bench_senses:sensory_load.sample(sim)
		input.jump=false
		if sim.s.outcome!="":
			if not (preview or capture or bench_mode): end_run()
			break
		if sim.s.tick%(300 if mode=="hardcore" else 1800)==0 and not save():
			page="pause"
			break
	play_frame_pending=defer_paint
	if SenseTiming.active:SenseTiming.start("animate")
	view.animate(dt,not defer_paint)
	if SenseTiming.active:
		SenseTiming.stop("animate")
		SenseTiming.stop("physics")

func rect(x,y,w,h,col):
	draw_rect(Rect2(x,y,w,h),col)
func txt(x,y,t,sz:=17,col:=PALE,strong:=false):
	draw_string(bold if strong else font,Vector2(x,y),str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)
func btn(x,y,w,h,t,key,n:=0,accent:=false,enabled:=true):
	var bounds=Rect2(x,y,w,h)
	var hovered:bool=enabled and bounds.has_point(get_local_mouse_position())
	var col=Color("324653") if hovered else Color("213443")
	if accent: col=Color("ffe094") if hovered else GOLD
	draw_rect(bounds,col if enabled else Color("152634"))
	if hovered: draw_rect(bounds,MINT,false,2)
	txt(x+15,y+h*.5+6,t,17,(DARK if accent else PALE) if enabled else Color("69808d"),accent)
	if enabled: buttons.append([bounds,key,n])

func _draw():
	buttons=[]
	if not view.visible:
		if not title_art: title_art=load("res://sprites/cover.png")
		draw_texture_rect(title_art,Rect2(0,0,1280,720),false)
	if page=="play": hud(); return
	if page=="home":
		home()
		return
	rect(0,0,1280,720,Color("030b16a6"))
	rect(174,55,932,610,DARK)
	rect(174,55,6,610,GOLD)
	var titles={"prepare":"出发准备","help":"行动指南","pause":"行动暂停","pack":"随身背包","skill":"能力强化","camp":"营地管理","map":"城区地图","pad":"撤离投影","result":"行动结算","confirm":"放弃本局？","error":"存档不可用" if sim.Catalog.valid else "游戏内容配置不可用","retry":"结算未写入"}
	txt(216,116,titles.get(page,""),32,GOLD,true)
	if page not in ["result","error","retry"]: txt(943,110,"ESC   返回",16,FAINT)
	match page:
		"prepare","pad","result": transfer_menu()
		"camp": camp_menu()
		"map": city_map()
		"skill": abilities()
		"pack":
			for i in transfer_indices():
				txt(224,193+i%4*57,sim.cfg.items[i],21)
				txt(375,193+i%4*57,sim.actor().bag[i],22,MINT)
				if sim.cfg.goods[i].get("effect","")!="": btn(494,158+i%4*57,152,42,"使用 / 换装","use",i)
			txt(224,440,"左键攻击或操作器械，R 换弹，"+key_hint(KEY_3)+" 收起或取出武器。空手时左键出拳。",17,FAINT)
			txt(224,486,"口粮恢复饱食度，急救包恢复生命。饱食度耗尽后会持续失血。",17,FAINT)
			btn(220,563,222,49,"投影撤离   "+key_hint(KEY_T),"extract",0,true)
			btn(460,563,222,49,"能力强化   U","skill")
			btn(712,563,295,49,"武器装备   K","arms")
		"help","pause":
			var items=["存活至最后一夜结束，或直接摧毁传送门。短局 3 天，长局 15 天。","打开 Tab 地图寻找橙色补给箱，靠近按 E。救出市民可生产、守营。","I 建筑   J 成员   K 武器   L 车库与仓库   C 生产   N 建造   V 上下车","WASD 移动   Ctrl 静步   Shift 快跑   准星辅助   左键攻击   空格跳跃","R 换弹   F 近战   "+key_hint(KEY_3)+" 空手   1 急救   2 进食   B 背包   X 营地   U 升级   T 撤离","H  出发前选人、换装     "+key_hint(KEY_5)+"  干员专技     "+key_hint(KEY_Z)+"  武器技能     "+key_hint(KEY_4)+"  能量牵引    "+key_hint(KEY_6)+"  灯光    "+key_hint(KEY_7)+"  投石","守住投影 30 秒，人与所选物资一起离开。阵亡损失所有局内物资。","F5 普通存档    F6 角色表现    F7 回响    F8 基站与天气    M 静音    G 长局加速"]
			for i in items.size(): txt(220,169+i*45,hints(items[i]),17,PALE if i%3==0 else FAINT)
			if page=="pause":
				btn(220,480,202,40,"按键设置","keys")
				btn(436,480,184,40,"验收台   F1","desk")
				btn(635,480,207,40,"测试工具   F2","tools")
				btn(220,534,151,54,"继续行动","play",0,true)
				btn(386,534,156,54,"手动存档","save",0,false,mode=="normal")
				btn(557,534,150,54,"读取手动档","manual",0,false,not db.data.manual.is_empty())
				btn(722,534,155,54,"保存并返回","home")
				btn(892,534,155,54,"放弃本局","confirm")
			else: btn(220,543,200,55,"返回","home",0,true)
		"confirm":
			txt(223,212,"本局物资将全部损失，手动存档也将关闭。")
			btn(222,420,210,50,"继续本局","play",0,true)
			btn(460,420,220,50,"确认放弃","abandon")
		"retry": btn(220,350,260,55,"重试结算","retry")
		"error":
			if not sim.Catalog.valid:
				txt(218,216,"本次启动未写入游戏进度。",21,PALE)
				txt(218,260,"可在内容工作台查看错误、恢复历史版本，检查并重新发布。",18,MINT)
			btn(218,389,210,58,"退出","exit")
	if status!="": txt(221,642,status,16,DANGER)

func home():
	var a=db.data
	rect(38,50,453,630,Color("051521a8"))
	rect(70,89,59,5,GOLD)
	txt(69,168,"位面入侵保卫战",48,PALE,true)
	txt(73,211,"余  晖    /    旧 城 生 存 行 动",20,GOLD,true)
	btn(74,264,174,46,"普通模式","mode",0,mode=="normal")
	btn(261,264,175,46,"硬核模式","mode",1,mode=="hardcore")
	txt(75,348,"允许手动存档和重试" if mode=="normal" else "自动存档，阵亡无法回档",17,FAINT)
	txt(75,390,"通关印记  %d       点数  %d       能力  %d / 8"%[a.awards,a.points,a.unlocked.size()],16,MINT)
	btn(74,431,362,60,"继续行动     →" if not a.active.is_empty() else "进入旧城     →","enter",0,true)
	btn(74,502,175,44,"系统空间","store",0,false,a.active.is_empty())
	btn(263,502,173,44,"读取手动档","manual",0,false,not a.manual.is_empty())
	btn(74,559,175,44,"行动指南","help")
	btn(263,559,173,44,"退出游戏","exit")
	txt(76,647,"F1  验收台   /   三夜封锁 24 分钟 · 长局 4 小时",15,FAINT)

func transfer_indices():
	var pages=ceili(sim.cfg.items.size()/4.)
	transfer_page=clampi(transfer_page,0,pages-1)
	if pages>1:
		var x=751 if page=="pack" else 455
		var y=200 if page=="pack" else 562
		btn(x,y,71,44,"上一页","items_page",posmod(transfer_page-1,pages))
		txt(x+88,y+29,"%d / %d"%[transfer_page+1,pages],16,MINT)
		btn(x+166,y,71,44,"下一页","items_page",(transfer_page+1)%pages)
	return range(transfer_page*4,mini(sim.cfg.items.size(),transfer_page*4+4))

func goods_summary(row:Array):
	var labels=[]
	for i in row.size():
		if row[i]>0: labels.append("%s ×%d"%[sim.cfg.items[i],row[i]])
	if labels.is_empty(): return "无"
	return "    ".join(labels.slice(0,4))+("    等 %d 种"%labels.size() if labels.size()>4 else "")

func transfer_menu():
	var a=db.data
	var out:bool=page=="result"
	var prep:bool=page=="prepare"
	var inv:Array
	if prep:
		inv=a.stock
		txt(220,159,"携带能力   %d / 3    ·    点击选中或移除"%chosen.size(),17,MINT)
		for i in sim.cfg.skills.size():
			var d=sim.cfg.skills[i]
			btn(220+i%4*211,177+int(i/4)*47,202,41,d[0]+"  "+(d[1] if i in a.unlocked else ("救援解锁" if i==4 else ("撤离解锁" if i==5 else "商城解锁"))),"select",i,i in chosen,i in a.unlocked)
		btn(220,279,211,43,"三夜封锁  ·  24 分钟","duration",0,not choose_long)
		btn(443,279,222,43,"长局  ·  4 小时","duration",1,choose_long)
		var issue:Dictionary=Agents.read(Agents.tag(selected_agent)).weapon
		var status_label:String="专武无需弹药" if issue.get("kind")=="tool" else "专武满匣  %d 发"%issue.mag
		txt(704,307,"仓库带入  %d / 3 格  ·  "%sim.slots(cargo)+status_label,16,FAINT)
	elif out:
		var r=a.pending
		inv=r.cargo
		txt(220,177,OUTCOMES[r.outcome]+"    /    击杀 %d    /    %s"%[r.kills,clock(r.time)],24,MINT,true)
		txt(220,216,"通关印记 +1，独立于物资结算" if r.outcome in ["gate","survive"] else ("未带出的局内物资已损失" if r.outcome!="extract" else "已撤离，未计为通关"),17,GOLD)
		if r.get("epilogue","")!="": txt(488,216,r.epilogue,15,MINT)
		txt(220,262,"下方选择出售数量，剩余自动入库。未装入投影的物资不会带出。",17,FAINT)
		txt(220,309,"未带回    "+goods_summary(r.left),16,FAINT)
	else:
		if not sim.s.pad.is_empty():
			txt(220,203,"传送剩余 %d 秒     %s"%[ceili(sim.s.pad.left),sim.s.pad.reason],22)
			txt(220,273,"装载    "+goods_summary(sim.s.pad.goods),18)
			txt(220,341,"取消后物资留在原地，可按 E 拾回。")
			btn(220,522,270,52,"取消投影","cancel")
			btn(515,522,270,52,"继续守卫","play",0,true)
			return
		inv=sim.actor().bag
		txt(220,185,"信号 %d%%     已选 %d / %d 格    %s"%[roundi(100*sim.signal_power()),sim.slots(cargo),sim.capacity(),"交战中，格数减半" if sim.s.combat>0 else ""],22,MINT)
		txt(220,233,"确认后在脚下投影。离开区域或有敌人进入时暂停倒计时。",17,FAINT)
		txt(220,276,"未选择的物资将留在城内。零信号时可以空手撤离。",17,GOLD)
	var val:=0
	for i in transfer_indices():
		var y=350+i%4*49
		txt(221,y+25,sim.cfg.items[i]+"    × "+str(inv[i]),17)
		txt(416,y+25,"%d / 格"%sim.cfg.stack[i],16,FAINT)
		btn(541,y,55,38,"−","minus",i)
		txt(620,y+26,cargo[i],19,GOLD)
		btn(689,y,55,38,"+","plus",i)
		txt(776,y+25,("入库 %d    出售 %d"%( [inv[i]-cargo[i],cargo[i]] )) if out else ("剩余 %d"%(inv[i]-cargo[i])),16,FAINT)
	for i in cargo.size(): val+=int(cargo[i]*sim.cfg.sell[i])
	txt(222,596,"按住 Shift 每次调整一格",16,FAINT)
	btn(743,559,304,56,"确认结算   +%d 点"%val if out else ("进城    Enter" if prep else "投影并撤离   30 秒"),"settle" if out else ("new" if prep else "launch"),0,true)

func camp_menu():
	var s=sim.s
	txt(220,161,"建材 %d    ·    选择设施后，左键在身旁放置，右键取消。"%sim.actor().bag[1],17,MINT)
	for i in 4:
		var d=sim.cfg.builds[i]
		btn(220+210*i,185,197,53,"%s   × %d"%[d[1],d[2]],"place",i,i==0)
	txt(220,278,"核心提供 50 发初始库存。炮塔自动防守，加工站需安排工人。",16,FAINT)
	txt(220,322,"营地 Lv.%d    工人 %d    守卫 %d     库存弹药 %d     口粮 %d"%[s.camp_level,s.workers,s.guards,s.supply,s.ration],20,PALE)
	var near=sim.near_base()
	txt(220,365,("加工站   %s     进度 %d%%"%["生产口粮" if s.job==0 else "生产弹药",int(100*s.production/47)]) if near else "在核心附近可调整分工和生产。",17,GOLD)
	var items=["工人转守卫" if s.workers>0 else "全部转工人","切换生产","领取全部口粮","存入 30 发","取出 30 发","抢修  /  1 建材"]
	for i in 6: btn(220+i%3*279,392+int(i/3)*61,264,49,items[i],["guard","job","meal","load","take","repair"][i],0,false,near)
	txt(220,545,"守卫驻守核心。炮塔与守卫共用弹药，工人每 47 秒生产一批物资。",16,FAINT)
	btn(220,565,265,45,"更多设施   N","build")
	btn(500,565,265,45,"生产队列   "+key_hint(KEY_C),"industry")
	btn(780,565,265,45,"我方成员   J","crew")

func abilities():
	var a=sim.actor()
	txt(220,191,"等级 %d    可强化 %d 次    经验 %d / %d"%[a.level,a.credits,a.xp,25+a.level*5],21,MINT)
	if a.options.is_empty():
		txt(220,250,"先选一项已携带能力，再从三个随机强化中选一个。")
		for i in a.skills.size():
			var id=a.skills[i]
			btn(220,293+69*i,533,53,sim.cfg.skills[id][0]+"     "+sim.cfg.skills[id][1],"roll",id,false,a.credits>0)
	else:
		txt(220,253,"正在强化    "+sim.cfg.skills[a.selected][0],18,GOLD)
		for i in 3: btn(220,298+69*i,544,54,sim.cfg.effects[a.options[i]],"apply",i)
	txt(220,570,"经验来自搜刮、救援、建设、探索、清巢和吸收异界能量。",16,FAINT)

func map_point(p:Vector2,center:Vector2,k:float)->Vector2:
	return center+sim.iso(p)*k

func mark(p:Vector2,r:float,col:Color,pen:CanvasItem=self):
	pen.draw_circle(p,r+1,Color("0e0d18"))
	pen.draw_circle(p,r,col)

func map_paper(center:Vector2,k:float,full:bool,pen:CanvasItem):
	var s=sim.s
	var city=sim.city
	var atlas=k>.025
	var factor=Vector2(k,k*.5)*city.MAP_SPAN
	var outline=PackedVector2Array()
	for d in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]: outline.append(center+d*factor)
	pen.draw_colored_polygon(outline,Color("233946"))
	pen.draw_polyline(outline,Color("7c9aaa"),1.55,true)
	var axis=Transform2D(map_point(Vector2.RIGHT,Vector2.ZERO,k),map_point(Vector2.DOWN,Vector2.ZERO,k),center)
	pen.draw_set_transform_matrix(axis)
	pen.draw_rect(Rect2(-city.LIMIT,-city.LIMIT,2.*city.LIMIT,2.*city.LIMIT),Color("375c52"))
	pen.draw_rect(Rect2(-city.TOWN,-city.TOWN,city.WIDTH,city.WIDTH),Color("223949"))
	for t in city.TRAILS: pen.draw_polyline(PackedVector2Array(t),Color("bfad76"),67.)
	for rock in city.rocks: pen.draw_rect(rock,Color("738383"))
	var sand=PackedVector2Array([Vector2(-city.LIMIT,city.TOWN),Vector2(city.LIMIT,city.TOWN)])
	var sea=PackedVector2Array([Vector2(-city.LIMIT,city.LIMIT),Vector2(city.LIMIT,city.LIMIT)])
	for i in range(city.SHORE.size()-2,0,-1):
		sea.append(city.SHORE[i])
		sand.append(city.SHORE[i])
	pen.draw_colored_polygon(sand,Color("d1b787"))
	pen.draw_colored_polygon(sea,Color("1477a0"))
	for pier in city.PIERS: pen.draw_rect(pier,Color("f9deb6"))
	for way in city.streets: pen.draw_rect(way,Color("48616c"))
	for p in city.PARKS: pen.draw_rect(Rect2(p-Vector2(160,246),Vector2(320,492)),Color("407f66"))
	pen.draw_rect(Rect2(city.WEST,-city.LIMIT,city.EAST-city.WEST,city.MOUTH+city.LIMIT),Color("218bbc"))
	for bridge in city.BRIDGES:
		var deck=Rect2(city.WEST-38,bridge[0]-bridge[1],city.EAST-city.WEST+76,bridge[1]*2)
		pen.draw_rect(deck,Color("d9c691"))
	for item in sim.scenery:
		var hue=Color("162738")
		if atlas: hue=Color("91a9b2")
		if item.art in [8,11]: hue=Color("91b089") if atlas else Color("243e3b")
		if item.art==2: hue=Color("fff9ef")
		if item.art==5: hue=Color("5889ff")
		if item.house.hp>0: pen.draw_rect(item.bounds,hue)
	pen.draw_set_transform(Vector2.ZERO)
	for z in sim.field.grid:
		if not sim.field.active_tower(z): continue
		var p=map_point(z.p,center,k)
		pen.draw_set_transform(p,0,Vector2(1,.5))
		pen.draw_circle(Vector2.ZERO,z.r*k,Color("4dffe232"))
		pen.draw_arc(Vector2.ZERO,z.r*k,0,TAU,40,Color("7dffdbad"),1.4,true)
		pen.draw_set_transform(Vector2.ZERO)
		if full: txt(p.x-26,p.y+32,"%d%%"%roundi(z.factor*100),14,MINT)
	for b in s.buildings:
		if b.kind!="tower" or b.hp<=0: continue
		mark(map_point(b.p,center,k),3.5 if atlas else 2.5,MINT if sim.field.active_tower(b) else Color("94897a"),pen)
	if atlas:
		for h in s.field.houses:
			if h.kind==2 and h.hp>0:
				var pt=map_point(h.p,center,k)
				pen.draw_line(pt-Vector2(4,0),pt+Vector2(4,0),Color("de4348"),2.6,true)
				pen.draw_line(pt-Vector2(0,4),pt+Vector2(0,4),Color("de4348"),2.6,true)
	for e in s.boxes:
		if e.used or (not atlas and e.kind=="crate" and e.p.distance_to(s.player)>1550.): continue
		var p=map_point(e.p,center,k)
		mark(p,(4 if full else 2) if e.kind=="crate" else (6 if full else 3),GOLD if e.kind in ["crate","cache"] else MINT,pen)
		if full and e.kind not in ["crate","cache"]: txt(p.x+9,p.y+4,view.label(e.kind),14,MINT)
	var order=sim.Front.next_order(s) if sim.front24 else []
	for e in s.nests:
		var p=map_point(e.p,center,k)
		if not order.is_empty() and e.id in order[1]:
			pen.draw_arc(p,10 if atlas else 7,0,TAU,24,GOLD,2.,true)
		mark(p,7 if full else 4,DANGER,pen)
		if full: txt(p.x+9,p.y-7,"迅行巢" if e.kind==0 else "重甲巢",15,DANGER)
	if full:
		for site in s.field.stations:
			if site.state>=0:
				var dot=map_point(site.p,center,k)
				pen.draw_arc(dot,8,0,TAU,20,MINT if site.state else FAINT,2)
		for v in s.field.cars:
			if v.hp>0: mark(map_point(v.p,center,k),4,Color("69b6fa"),pen)
		for m in s.field.members:
			if m.hp>0: mark(map_point(m.p,center,k),3,MINT,pen)

func map_draw(center:Vector2,k:float,full:bool,pen:CanvasItem=self):
	var s=sim.s
	var mini:bool=radar_paper!=null and pen==self and not full and center==radar_paper.CENTER and k==radar_paper.K
	if mini:
		radar_paper.update_paper(sim)
		draw_texture_rect(radar_paper.get_texture(),radar_paper.QUAD,false)
	else:map_paper(center,k,full,pen)
	if k<.025 and sim.party:
		for slot in sim.party.actors:
			if slot.id==sim.active_player:continue
			mark(map_point(slot.body.player,center,k),2.8,sim.party.COLORS[slot.id-1],pen)
		for id in sim.party.markers:
			if id==sim.active_player:continue
			pen.draw_arc(map_point(sim.party.markers[id].p,center,k),5.,0,TAU,14,sim.party.COLORS[id-1],1.7,true)
	if s.get("survey_until",0.)>s.time:Painter.DutyInk.on_map(pen,self,center,k)
	if s.field.mark!=null: mark(map_point(s.field.mark,center,k),6,Color("ff88dc"),pen)
	if not sim.core().is_empty(): mark(map_point(sim.core().p,center,k),7 if full else 4,Color("61b5ff"),pen)
	var gate=map_point(sim.gate,center,k)
	mark(gate,8 if full else 5,Painter.PINK,pen)
	if full: txt(gate.x+13,gate.y,"传送门",15,Painter.PINK)
	if not s.pad.is_empty(): mark(map_point(s.pad.p,center,k),6,MINT,pen)
	var here=map_point(s.player,center,k)
	pen.draw_line(here,here+sim.iso(Vector2.from_angle(s.face)).normalized()*15,Color.WHITE,2)
	mark(here,6 if full else 4,Color.WHITE,pen)

func city_map():
	map_draw(Vector2(640,341),.0718,true)
	txt(211,151,"白  自己       黄  补给       红  能量点       蓝  营地       紫  拆门获胜       青  信号区",16,FAINT)
	txt(220,600,"能量点剩余 %d    下一次夜袭 %s    守门者 %s"%[sim.s.nests.size(),clock(sim.s.next_wave-sim.s.time) if not sim.s.nests.is_empty() else "无",sim.s.boss.mode if sim.s.boss.hp>0 else "重生中"],17)

func clock(t:float)->String:
	if t>=3600: return "%d:%02d:%02d"%[int(t/3600),int(t/60)%60,int(t)%60]
	return "%02d:%02d"%[int(maxf(0,t)/60),int(maxf(t,0))%60]

func bar(x,y,w,r,col):
	rect(x,y,w,6,Color("384e5a"))
	rect(x,y,w*clampf(r,0,1),6,col)

func hud():
	var s=sim.s
	var a=sim.actor()
	rect(20,19,255,116,DARK)
	rect(20,19,4,116,GOLD)
	txt(38,47,"第 %d 天   %s   /   %s"%[sim.day(),"夜间" if sim.night() else "白天",clock(sim.max_time-s.time)],18,PALE,true)
	for i in 3:
		txt(38,73+i*23,["生命","体力","饱食"][i],14,FAINT)
		var v:float=[s.hp,s.stamina,s.hunger][i]
		bar(83,64+i*23,128,v/(sim.life() if i==0 else (100.0+2*s.field.perks[1] if i==1 else 100.0)),[MINT,Color("71afff"),GOLD][i])
		txt(222,73+i*23,ceili(v),14)
	rect(20,142,255,65,DARK)
	txt(37,167,"生存 %d 天  /  或摧毁传送门"%sim.cfg.days,16,GOLD)
	txt(37,192,"能量点 %d    信号 %d%%    击杀 %d"%[s.nests.size(),roundi(sim.signal_power()*100),s.kills],14,FAINT)
	rect(1007,19,253,165,DARK)
	map_draw(Vector2(1134,90),.01885,false)
	txt(1024,168,"Tab  地图     紫门  /  红巢  /  黄箱",14)
	if not sim.core().is_empty():
		rect(1007,192,253,48,DARK)
		txt(1020,222,"营地 %d%%    弹药 %d   %s"%[roundi(100*sim.core().hp/sim.core().max),s.supply,"遇袭" if s.alarm>0 else ""],15,DANGER if s.alarm>0 else PALE)
	if s.hunger<24: txt(37,237,"饥饿   按 2 进食",18,DANGER,true)
	var msg=""
	if view.placing>=0: msg="左键放置"+sim.cfg.builds[view.placing][1]+"    右键取消"
	elif not s.pad.is_empty(): msg="撤离   "+clock(ceil(s.pad.left))+"    "+s.pad.reason+"    "+key_hint(KEY_T)+" 管理"
	elif sim.note_time>0: msg=sim.note
	elif s.player.distance_to(sim.gate)<710: msg="摧毁传送门即可获胜，红圈出现时及时闪避"
	elif accelerated: msg="时间 ×4    G 恢复"
	elif just_saved>0: msg="已保存"
	if msg!="":
		var w=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+40
		rect(640-w/2,29,w,40,DARK)
		txt(660-w/2,55,msg,16,GOLD)
	var e=sim.nearest()
	if not e.is_empty():
		rect(545,438,190,37,DARK)
		txt(561,463,(key_hint(KEY_E if e.has("used") else KEY_X)+"   ")+view.label(e.kind),16,MINT)
	var f=sim.field
	var d=s.field
	var i=d.weapon
	var other=d.slots[f.next_slot()]
	var tint=f.ammo_color(d.types[i]) if f.is_firearm(i) else Art.COLOR[f.model(i)]
	rect(20,491,263,207,DARK)
	rect(20,491,4,77,Art.COLOR[f.model(i)])
	txt(36,519,sim.cfg.slot_names[d.active_slot]+"  "+f.gun().name,17,PALE,true)
	if f.gun().has("owner"):preload("res://hero/identity.gd").icon(self,f.gun().owner,f.phase(i),Rect2(164,496,100,39))
	else:Art.icon(self,f.model(i),Rect2(164,500,101,30),Color.WHITE,9.,0.,f.skin(i))
	draw_circle(Vector2(41,543),4,tint)
	txt(52,549,f.ammo_label(i),15,tint)
	if f.is_firearm(i): txt(211,549,key_hint(KEY_Y)+" 切换",14,FAINT)
	var rounds="%02d  /  %d    备弹 %d"%[s.ammo,f.mag(),f.reserve()] if f.uses_ammo(i) else "无需弹药"
	if s["reload"]>0: rounds="装填中  %.1f 秒     备弹 %d"%[s["reload"],f.reserve()]
	txt(36,574,rounds,16,GOLD,true)
	txt(36,599,key_hint(KEY_Q)+"   "+(sim.cfg.guns[other].name if other>=0 else "空槽"),15,FAINT)
	txt(155,599,key_hint(KEY_H)+"   手雷 ×%d"%(d.grenades+f.loaded(6)),15,FAINT)
	var state=("生效 %.1f 秒"%d.buff) if d.buff>0 else (("冷却 %.1f 秒"%d.special) if d.special>0 else "已就绪")
	txt(36,624,key_hint(KEY_Z)+"   "+f.skill_for(i)+"    "+state,15,MINT if d.buff>0 or d.special<=0 else FAINT)
	rect(36,636,228,1,Color("344d5a"))
	txt(36,658,"%s  急救 ×%d    %s  口粮 ×%d"%[key_hint(KEY_1),a.bag[3],key_hint(KEY_2),a.bag[2]],15)
	txt(36,683,"Lv.%d   经验 %d/%d   %s  强化 %d"%[a.level,a.xp,25+a.level*5,key_hint(KEY_U),a.credits],15,MINT)
	if s["reload"]>0: bar(604-sim.look.x,404-sim.look.y,72,1-s["reload"]/sim.field.reload_time(),GOLD)
	if not preview:
		rect(297,651,962,47,DARK)
		txt(311,681,"F1 验收   F2 工具   "+key_hint(KEY_E)+" 交互   "+key_hint(KEY_I)+" 建筑   "+key_hint(KEY_K)+" 武器   "+key_hint(KEY_J)+" 成员   "+key_hint(KEY_X)+" 建营   "+key_hint(KEY_N)+" 工事   "+key_hint(KEY_C)+" 制造   "+key_hint(KEY_L)+" 车库   "+key_hint(KEY_B)+" 背包   "+key_hint(KEY_T)+" 撤离",16)
		var cur=get_local_mouse_position()
		draw_arc(cur,9,0,TAU,24,Color("1c222a"),4,true)
		draw_arc(cur,9,0,TAU,24,GOLD if view.hit_timer>0 else Color.WHITE,2,true)
		draw_circle(cur,1.9,PALE)
	rect(1039,597,220,43,DARK)
	txt(1053,625,("3D 骨骼" if view.use_rig else "2D 序列帧")+"   /   "+("闪避" if d.dash>0 else ("跳跃" if s.air>0 else MOTIONS[s.motion]))+("    F6" if not preview else ""),15,MINT)

func screenshots():
	step_id+=1
	var path:=""
	match step_id:
		2: path="home"
		4: page="prepare"
		5: path="prepare"
		7: page="play";view.show()
		11: path="street"
		12: page="map"
		14: path="map"
		16: page="play"; sim.s.player=sim.gate+Vector2(15,370)
		23: path="boss"
		24: sim.s.player=Vector2(0,300); sim.build(0,Vector2(-130,300));sim.build(2,Vector2(0,180))
		30: path="camp"
		32: page="camp"
		34: path="manage"
		36: page="play";view.mode(true)
		38: path="rig_compare"
		39: view.mode(false)
		40: path="flat"
		45: shutdown_game()
	if path!="":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://"+path+".png")

func grab(tick:int):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://"+("3d" if view.use_rig else "2d")+str(tick)+".png")
	print("POSE ",tick," ",sim.s.motion," ",sim.s.player," kills=",sim.s.kills)

func film()->Dictionary:
	step_id+=1
	var t=step_id/60.0
	var cmd={"move":Vector2(1,.5),"aim":Vector2(330,-72)}
	if t<1.8: cmd.quiet=true
	elif t<3.5: pass
	elif t<5.2: cmd.sprint=true
	elif t<7.4: cmd.move=Vector2.UP
	elif t<9.4: cmd.move=Vector2.LEFT
	else:
		cmd.move=Vector2.LEFT if t<12.15 else Vector2.ZERO
		cmd.fire=t<12.65
		cmd.jump=step_id==600
		if step_id==564:
			for i in 7: sim.crowd.spawn(sim.s.player+sim.ground(Vector2(280+32*i,-85+32*i)),i%2,false)
		var dist=INF
		for u in sim.crowd.units:
			var d=u.p.distance_to(sim.s.player)
			if d<dist:
				cmd.aim=sim.iso(u.p-sim.s.player)-Vector2(0,49)
				dist=d
	if step_id>773: view.muted=true
	sim.note_time=0
	return cmd

func prepare_bench():
	sim.testing=true
	sim.crowd.units.clear()
	sim.s.player=Vector2(0,290)
	sim.build(0,Vector2(-130,230))
	sim.build(2,Vector2(5,115))
	sim.s.supply=99999 if bench_camp else 9999
	if bench_camp: preload("res://tests/camp_load.gd").prepare(sim)
	for i in bench:
		sim.rift.spawn(sim,Vector2(-90,230)+Vector2.from_angle(i*2.39996)*sqrt(i+1)*15,i%6,i%2==0)
	if bench_senses:
		sensory_load=preload("res://senses/load_test.gd").new()
		sensory_load.setup(sim)
		view.profile_render=sensory_load.profile
	if bench_energy:
		sim.fx.connect(func(key,_p,d):
			if key=="xp": bench_pulled+=int(d.y))
		for j in 500:
			sim.energy.spill(sim.s,sim.s.player+Vector2.from_angle(j*2.39996)*(474.+float(j%120)),0)
	start_us=Time.get_ticks_usec()

func benchmark()->Dictionary:
	step_id+=1
	if bench_senses:sensory_load.stress(sim,step_id)
	if bench_energy:
		if step_id%240==100:
			for j in 250:
				var offset=Vector2.from_angle(j*2.39996)*(95.+float(j%210))
				sim.energy.spill(sim.s,sim.s.player+offset,0)
		bench_peak=maxi(bench_peak,sim.s.drops.size())
		bench_peak_flight=maxi(bench_peak_flight,sim.energy.flight.size())
	sim.s.hp=100
	sim.s.ammo=30
	for b in sim.s.buildings: b.hp=b.max
	while sim.crowd.units.size()<bench: sim.rift.spawn(sim,Vector2(150,330),step_id%6,true)
	return {"move":Vector2.from_angle(step_id*.025),"aim":Vector2.from_angle(step_id*.032)*245. if bench_senses else Vector2(-210,-72),"fire":true}

func _process(_dt):
	if is_instance_valid(audio) and audio.mixer:
		audio.mixer.step(sim,_dt,view.visible and not view.muted and (not bench_mode or bench_senses) and live_play())
	if play_frame_pending or bench_mode:
		play_frame_pending=false
		view.queue_redraw()
		queue_redraw()
	if not bench_mode: return
	if bench_senses:sensory_load.collect(view)
	var now=Time.get_ticks_usec()
	if step_id>=60: timings.append((now-start_us)/1000.0)
	start_us=now
	if step_id>=bench_duration and not timings.is_empty():
		var n=timings.size()
		if bench_camp:preload("res://tests/camp_load.gd").rolling(timings)
		if bench_senses:sensory_load.report(self)
		timings.sort()
		var over=timings.filter(func(ms):return ms>1000./60.).size()
		if bench_camp: preload("res://tests/camp_load.gd").report(sim)
		if bench_energy: print("ENERGY spawned=",sim.s.orb_serial," max_active=",bench_peak," max_in_flight=",bench_peak_flight," collected=",bench_pulled," remaining=",sim.s.drops.size())
		print("STATS frames_over_16.67ms=",over," of ",n," over_pct=",snappedf(100.*over/n,.01)," p50=",timings[n/2]," ticks=",sim.s.tick)
		print("BENCH count=",bench," rig=",view.use_rig," samples=",n," fps=",snappedf(1000*n/timings.reduce(func(x,y):return x+y),.1)," vram_MB=",snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576,.1)," p95=",timings[int(.95*n)]," p99=",timings[int(.99*n)]," max=",timings.back()," kills=",sim.s.kills," resolution=",get_viewport().size)
		shutdown_game()
