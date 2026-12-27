extends RefCounted
const GROUPS=["角色与物资","武器与战斗","城区与载具","营地与供电","居民与生产","怪群与守门者","撤离与存档","局外与成长","专项复测","装备与后勤"]
# ID, label, input, expected observation. Presets only prepare the world.
const LIST=[
[
["walk","八向移动与射击","WASD 移动，鼠标转向，左键射击，Shift 快跑，Ctrl 静步。","转向时腰身保持一致，侧移和后退独立，射击出现火光与后坐。"],
["dodge","跳跃与完美闪避","空格跳跃，移动时按 Alt 滑步闪避。","可见起步、滑行与起身，能沿八向闪避，躲过攻击时触发短暂减速。"],
["needs","饥饿、受伤与医疗","按 1 急救、2 进食，再打开 B 查看数量。","生命与饱食回升，药品和食物各少一份。"],
["bag","背包与仓库","B 查看背包，在 L 仓库逐格存取，Shift 可整组转移。","营地核心与仓库可辨认，存取后总数不变，现金不占物资格。"],
["poison","感染、血清与护甲","感染已达上限。打开 B 使用血清，K 检查护甲。","感染发作会扣血，血清降低暴露值，受击消耗防弹衣耐久。"],
["keys","改键与暂停","Esc 打开设置并选中一项，按新键后回到行动。","改键可保存和恢复。设置期间暂停，建造、背包等常用界面继续计时。"]
],[
["guns","武器与多槽切换","K 选槽位，滚轮翻页选武器。Q 切换，左键攻击，枪械按 R 装填。","专属器械无需装弹。用 F9 慢放比较持械动作、攻击特效和弹道。"],
["ammo","口径与弹药切换","K 选择枪械，按 Y 循环切换弹种。","左下显示口径和弹种。黄、蓝、橙分别对应普通、穿甲和燃烧，F9 可慢放逐帧检查。"],
["mod","配件、升级与异能","K 装枪械配件或升级。Z 武器技能，U 选择能力强化。","每件武器有技能与独立冷却。该场景提供局内升级次数，可选能力并查看三个分支。"],
["burst","武器技能与冷却","K 选枪，按 R 装弹，按 Z 发动特殊技能后射击。","技能持续 5 秒，冷却间隔内不能重复释放。"],
["frag","手雷与近战","鼠标指向目标按 H 投雷，靠近怪物后按 F 近战。","手雷有实体、弧线、落点与爆炸效果，短刃有挥砍动画且不耗弹。"],
["loot","掉落与经验吸附","靠近三团青紫色异界能量，再击倒靶群并按 U 查看成长。","靠近自动吸收。能量牵引就绪时可大范围吸取，冷却时按同一键可感知能量方向。"]
],[
["search","建筑搜刮与中断","按 I 搜刮，移动打断，再重新完成。点占领为据点。","每日可搜刮一次。占领后整栋建筑成为核心，按 X 管理、L 存取。"],
["hide","藏匿与攻楼","I 进入建筑。让怪物攻击一阵，再离开。","角色隐藏，建筑代为承伤，受击显示血条，倒塌后离开。"],
["evict","招募、驱逐与占领","I 花费现金招募，驱逐余下市民，E 救援，再占为据点。","驱逐消耗一发，楼内人数变化。原建筑就是据点，外墙承伤，耐久与核心同步。"],
["break","拆除与车斗","V 上车，I 点两次拆解，反复操作至倒塌，L 查看车斗。","拆解产出建材，建筑归零后废墟可通行，车斗可卸货。"],
["cars","载具库与驾驶","L 选择载具，V 上下车。W 前进，S 倒车，A / D 转向。下车后可射击车身。","倒车保持车头，反向转向。转弯时镜头平稳。车身阻挡人和子弹，受击扣耐久。直升机飞行时可越障。"],
["fuel","燃料、维修与货运","L 检查停车位置，尝试补油、维修、装货，再开回核心。","缺油时停车，维修消耗材料，车斗建材回营入库。"]
],[
["base","据点、扩建与修复","N 打开底部建造栏，左右滚动选择设施。X 扩建或抢修。","建造扣除建材，范围和等级变化，修复不超出生命上限。"],
["snap","围墙和尖刺吸附","N 选围墙或地刺，在同类设施旁放置。滚轮换设施。","相邻段对齐，右键取消连续放置，地刺对接近者造成伤害。"],
["power","供电、停机与恢复","N 建发电机、太阳能或风车。F2 切换昼夜或清空燃料。","发电量随燃料、时间变化，断电时生产暂停，供电后继续。"],
["gunsentry","自动塔与有人重机枪","J 指派操作员到重机枪，再用 F2 增加攻营怪物。","自动塔可独立工作，重机枪需要操作员在位，两者消耗营地弹药。"],
["artillery","炮击与补给","N 在维护与支援页呼叫迫击炮或火炮，鼠标左键选点。尝试呼叫补给。","显示范围预警，延时命中并扣弹，补给从营地库存扣除。"],
["relay","中继、信号塔和雷达","E 修复中继，F8 测试破坏、修复、拆除和天气，Tab 查看信号区，N 布置信号塔。","破坏后 20 秒自动恢复，拆除不可逆。脱网后撤离格数和支援权限变化。"]
],[
["squad","居民分工与批量命令","J 选择单人或全员，指派守营、建设或跟随。","同一成员只有一种岗位，生产与守营人数同步更新。"],
["gather","拾荒与战利品收集","J 指派拾荒或收集，F2 开四倍速，L 检查库存。","NPC 前往目标，拾取后返回营地，已取走的物资无法重复领取。"],
["orders","标记、驾驶和藏匿","J 选前往并点击目标，也可指派驾驶或驻扎，重新选跟随。","成员移动到指令点，解除驻扎后人物重新可见。"],
["craft","六种制作台与队列","C 选择制作数量与配方，观察剩余批次，再到 L 取货。","制作扣除材料，成品入库或直接装备，订单可以取消。"],
["short","制造缺料与恢复","C 检查停工状态，B 拆解建材，再返回 C。","缺料时不扣费、不丢失进度，补料后自动恢复。"],
["defense","离营作战与重建","Tab 查看营地，F2 可摧毁核心并传回，X 重建。","离开后炮塔与居民仍作战。失守保留营地等级和幸存设施。"]
],[
["tiers","九级入侵者","F2 选怪，或用 [ ] 切换单体，反斜杠冻结。","检查 27 种外观与出招。靠近发亮的节点按 O，领主还需近身再按 O。"],
["swarm","500 只围攻","F3 查看实时帧率，移动射击或离开营地。","刷新后有 500 个怪物实体，战斗可继续，记录帧间隔。"],
["stress","1000 只极限压力","F3 观察帧间隔。F2 可冻结、清空或重新布置怪群。","数量与帧率可见，可暂停重置，压力测试不保证稳定 60 帧。"],
["nest","能量点与永久清除","射击巢穴。F2 可传送至下一个巢或清空所有巢。","拆除后该巢不再生成，既有敌人保留，全部清除后没有新波次。"],
["boss","巡逻、回防和重生","射击传送门引回守门者，瞄准守门者将其击倒。","存活时脱战约 8 秒后回耐久，守门者死亡时暂停，25 秒后重生。"],
["gate","无营地拆门通关","守门者仍存活，直接瞄准紫色传送门连射。","门归零即胜利，独立记录通关印记，不需要营地或击杀守门者。"]
],[
["extract","信号投影与撤离","T 选货物后投影，走出光圈再回来，守满 30 秒。","离开或有敌人时暂停，人与所选货物一起撤离，未选物资丢失。"],
["cancel","中断撤离与拾回","投影已开始。T 取消，再在脚下按 E。","货物留在原地，只能拾取一次，仓库不会多出物资。"],
["capacity","弱信号、战斗与无信号","先按 T 看格数。F2 可切换信号和战斗状态。","弱信号为 6 格，交战减半，无信号允许空手撤离。"],
["save","普通存档与回读","F5 手动保存，移动和消耗物资，Esc 读取手动档。","还原位置、物资、营地、强化候选、制造进度及敌人。"],
["hard","硬核隔离与死亡","尝试 F5，再用 F2 模拟阵亡并确认结算。","禁止手动回档，死亡不带出物资，普通档不受影响。"],
["survival","最后一夜与生存结算","已到长局结束前 12 秒，守到倒计时归零即可。","达成 15 天生存结局。拆门和生存都可独立通关。"]
],[
["skills","经验来源与随机强化","按 U 指定能力，选一次强化再比较下一组。","每次给三个不同选项，读档不能重抽，强化只影响本局。"],
["shop","系统空间与交易","在系统空间买物资、卖仓库物品、购买永久能力。","点数和仓库即时变化，重复解锁被阻止，带入最多 3 格。"],
["dna","基因库与召回","在系统空间选择成员召回，再进城按 J。","消耗点数，指定成员进入本局，不能重复领取。"],
["tree","强化仓与枪械技能树","在系统空间购买身体属性和十级枪械强化，再进入游戏。","扣除点数，下一局生效。切换模式后两份进度互相隔离。"],
["loop","跨局完整循环","搜刮、撤离、选择出售量，再用仓库物资重新进城。","结算只发生一次，带入从仓库扣除，死亡损失本局携带品。"],
["long","综合生存长局","体验 15 个昼夜，Tab 查看 6 个能源点，F2 可推进天数。","总长约 4 小时。入夜触发围攻，白天补给刷新，守门者逐天增强。"]
],[
["mut","回响铭刻与异变","F7 选择七大类别中的任意异变，点击升阶，返回行动。","共 28 种效果，每项最高 10 阶，角色值和效果随等级改变。"],
["bank","银行警戒与避难","按 I 搜刮银行。出现警戒后再次按 I，缴纳罚款或躲进楼内。","警戒期间每隔数秒受伤，藏匿时警戒逐渐下降。"],
["station","变电站接入","靠近变电站按 I 接入城市电网，按 N 复查供电。","第一次接入扣除 6 份材料，供电增加 45 kW。"],
["fuelshop","加油站与补给","I 购买燃油，按 L 选择车辆并检查备用油。","现金扣除 12，备用油增加 30，可用来补充车辆。"],
["gridtest","跨区信号中断","N 建造信号塔后按 Tab 查看，使用维护与支援页点两次拆除起点塔。","脱网塔停止发射信号，重新接入后恢复。"],
["storage","仓库与缴获","靠近仓库按 L，转移物资后测试 F5 保存和读取。","存入、取回不复制物品，载入后仓库与背包匹配。"]
],[
["optics","瞄具与辅助命中","K 依次装上红点、二倍、四倍、八倍镜。让准星压住怪物轮廓开火。","更换瞄具后检查外观和射程。准星压住敌人时辅助命中，右键不拉镜头。"],
["loadout","成员装备与解散","J 选中一名成员，交给她当前枪械和护甲。尝试收回或解散，再靠近掉落。","主角自动切枪，护甲交出后成员生命增加 40。解散掉落装备，靠近可拾回。"],
["fortify","设施升级和回收","N 在维护与支援页选择设施升级，对同一座炮塔连续升级，切换到拆除回收后点两次拆除。","每级扣除仓库 15 建材，耐久和炮塔火力提高，3 级解锁异化，最高 5 级。拆除后设施停止工作。"],
["expand","满仓与扩容","L 尝试存入物品，点击扩容后再存入。Shift 可一次转移一格。","满仓不能继续存入，扩容消耗仓库 15 建材，容量增加 100。"],
["siphon","抽油与回填","L 对附近载具抽油，多次抽至空，补回后按 V 驾驶。","每次抽取不超过 30 升。备用油与车内油量总和不变，驾驶会消耗燃料。"],
["rations","成员口粮与断供","按 J 检查三名成员，回到行动，等到次日黎明，再按 J、L、B 检查。","仓库和背包各有一份口粮，依次扣完后最后一名成员因断粮离开，广播记录事件。"]
]]
static func safe_spawn(w,p:Vector2,angle:float)->Vector2:
	for j in 16:
		var q=p+Vector2.from_angle(angle+j*.5)*(j*27)
		if not w.pedestrian_blocked(q,24): return q
	return Vector2(0,450)

static func group(w,n:int,tier:=-1,raid:=false,variant:=0,skin:=0):
	var center=w.core().p if raid and not w.core().is_empty() else w.s.player
	for i in n:
		var angle=i*2.399963
		var p=safe_spawn(w,center+Vector2.from_angle(angle)*(176+sqrt(i+1)*15),angle)
		if tier>=0: w.rift.spawn(w,p,tier*3+variant,raid,skin)
		else: w.rift.spawn(w,p,i%6,raid or i%2==0)
		w.crowd.units.back().alert=0.0 if raid else 99999.0

static func structure(w,k:int,offset:Vector2):
	var src=w.cfg.builds[k]
	var p=Vector2(-130,300)+offset
	var obj={"id":w.s.next_id,"p":p,"kind":src[0],"hp":float(src[3]),"max":float(src[3]),"cost":int(src[2]),"cd":.0}
	w.s.buildings.append(obj)
	w.s.next_id+=1
	return obj
static func camp(w):
	if not w.core().is_empty(): return
	structure(w,0,Vector2.ZERO)
	w.s.camp_level=2
	w.s.supply=650
	w.s.field.radius=470.
	w.field.power_grid(.0)
static func stations(w):
	for i in 6: structure(w,i+16,Vector2(-200+(i%3)*105,165+int(i/3)*115))
	w.field.power_grid(.0)

static func place(w,p:Vector2):
	w.s.field.inside=-1
	w.s.field.riding=-1
	w.s.player=w.walkable(p) if w.Driving.obstructs(w,p,w.Driving.WALKER) else p
	w.s.vel=Vector2.ZERO

static func preset(w,key:String):
	var s=w.s
	var f=w.field
	var d=s.field
	d.qa=true
	w.crowd.units.clear()
	d.pause_spawn=key not in ["long","loop","nest","defense","survival"]
	if key not in ["loop","long","extract","survival"]:
		f.arm()
	if key in ["guns","ammo","mod","burst","frag","loot","tiers","swarm","stress","boss","gate","gunsentry","defense","hide","dodge","artillery"]:
		d.safe=key not in ["hide","dodge"]
	if key in ["storage","station","gridtest","bag","snap","power","gunsentry","artillery","squad","gather","orders","craft","short","defense","save","swarm","stress","fuel"]:
		camp(w)
	if key in ["squad","gather","orders","craft","defense","gunsentry","save"]:
		for i in 4: f.recruit(Vector2(-60+60*i,375))
		# These fixtures measure job assignment, resource costs and production in isolation.
		f.order([0,1,2,3],2,s.player)
	match key:
		"optics": group(w,12,0);d.safe=true
		"loadout": f.recruit(s.player+Vector2(142,0));f.order([0],0,s.player)
		"fortify":
			camp(w)
			structure(w,2,Vector2(0,105))
			d.warehouse[1]=75
		"expand": camp(w);d.warehouse=w.Catalog.goods(w.cfg,[120,30,0,0])
		"siphon": d.cars[0].p=s.player+Vector2(146,0);d.fuel=0.
		"rations":
			camp(w)
			for j in 3: f.recruit(s.player+Vector2(90,j*50))
			f.order([0,1,2],2,s.player)
			d.warehouse[2]=1
			w.actor().bag[2]=1
			s.tick=int((w.cfg.day-12)*60)
			s.time=s.tick/60.
		"bank","station","fuelshop":
			var idx={"bank":3,"station":7,"fuelshop":4}[key]
			place(w,d.houses[idx].p+Vector2(234,0))
			if key=="fuelshop":
				f.add_car(0,s.player+Vector2(140,-45))
		"gridtest":
			d.cars[1].p=Vector2(-151,640)
			for j in 3:
				var b=structure(w,4,Vector2(0,560+j*530))
				b.p.x=-120
			place(w,Vector2(-35,837))
		"storage": structure(w,23,Vector2(188,-260));place(w,Vector2(-23,171));d.warehouse=w.Catalog.goods(w.cfg,[128,40,12,5])
		"needs": s.hp=32.;s.hunger=12.
		"poison": d.exposure=100.;s.hp=90.
		"dodge": group(w,3,0)
		"bag": structure(w,23,Vector2(188,-260));place(w,Vector2(-23,171));d.warehouse=w.Catalog.goods(w.cfg,[100,30,8,4])
		"guns","ammo","mod","burst","frag","loot":
			group(w,18,0)
			if key=="loot":
				s.kills=11
				for offset in [Vector2(-281,16),Vector2(265,-45),Vector2(-85,-167)]:
					s.drops.append({"p":s.player+w.ground(offset),"xp":12,"ammo":6,"born":-.5})
			if key=="ammo": group(w,3,5)
			if key=="mod": w.Skills.grant(w.actor(),145)
		"search","hide","evict","break":
			place(w,d.houses[0].p+Vector2(220,0))
			if key=="hide": group(w,5,0)
			if key=="break":
				f.add_car(11,s.player+Vector2(10,-165))
				d.cars.back().dir=Vector2.DOWN
		"cars","fuel":
			var car=d.cars[0]
			car.p=s.player+Vector2(152,78)
			if key=="fuel":
				car.hp=50.
				car.fuel=0.
				d.fuel=45.
		"snap":
			structure(w,9,Vector2(-42,140))
			structure(w,6,Vector2(218,-100))
		"power","craft","short","save":
			stations(w)
			if key!="power": structure(w,11,Vector2(-180,-90))
			f.power_grid(.0)
			if key!="craft": f.enqueue(2,24)
			if key=="craft":
				d.armor=0
				d.energy=36.
			if key=="short": d.parts=0
		"gunsentry":
			structure(w,8,Vector2(0,-120))
			structure(w,2,Vector2(-129,0))
			group(w,12,0,true)
		"artillery":
			structure(w,5,Vector2(-123,0))
			structure(w,22,Vector2(25,-110))
			group(w,15,0,true)
			d.freeze=true
		"relay": place(w,d.stations[w.City.RELAY].p)
		"squad":
			structure(w,3,Vector2(-120,0))
			group(w,5,0,true)
		"gather":
			for i in 8: s.drops.append({"p":Vector2(222+i*49,-96),"xp":5})
		"orders":
			place(w,d.houses[0].p+Vector2(240,0))
			f.add_car(13,s.player+Vector2(114,68))
		"defense":
			structure(w,2,Vector2(0,-130))
			structure(w,1,Vector2(144,91))
			group(w,26,0,true)
			place(w,Vector2(1060,840))
		"tiers":
			for i in 9:
				var q=s.player+w.ground(Vector2(-440+i*110,-105 if i%2 else 30))
				w.rift.spawn(w,w.walkable(q,23.),i*3,true)
			d.endless=true
			d.freeze=true
		"swarm","stress": group(w,500 if key=="swarm" else 1000)
		"nest": place(w,s.nests[0].p+Vector2(330,0))
		"gate","boss":
			place(w,w.gate+Vector2(0,355))
			if key=="boss": s.boss.p=w.gate+Vector2(-350,0)
		"cancel":
			w.interact()
			w.project([30,4,0,0])
		"extract": w.interact()
		"capacity": place(w,Vector2(980,-530))
		"hard": s.hp=12.;d.armor=0
		"survival":
			w.crowd.units.clear()
			s.nests.clear()
			s.tick=int((w.max_time-12)*60)
			s.time=s.tick/60.
		"skills": w.Skills.grant(w.actor(),365)
	f.power_grid(.0)
	w.info("F1 验收台    F2 测试工具    F3 性能    F4 留图")
