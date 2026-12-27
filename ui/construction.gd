extends "res://ui/field_theme.gd"
## The world remains selectable above the tool belt. Only this strip takes pointer input.
const CATALOG=[
	[0,9,1,6,2,8,5,22,4,7,10,23,3,11,12,13,14,15,16,17,18,19,20,21],
	[11,12,13,14,15,10],[],
	[9,1,6,2,8,5,22],
	[3,16,17,18,19,20,21],
	[0,4,7,10,23,15]]
const CATEGORIES=["全部","防御","供电","生产","后勤","维护与支援"]
const SECTIONS=[0,3,1,4,5,2]
const COLORS=[GOLD,Color("ffa16d"),CORAL,ICE,SKY,CORAL,Color("ffa16d"),SKY,CORAL,Color("ffb26b"),GOLD,GOLD,GOLD,GOLD,Color("c8b7ff"),Color("c8b7ff"),ICE,ICE,ICE,ICE,ICE,ICE,CORAL,SKY]
const DETAILS=["建立营地，提供 10 kW","阻挡敌人前进","自动消耗营地弹药","安排工人持续生产","延伸信号，可营外建造","中距离范围炮击","伤害靠近的敌人","标记雷达设施","需要指派操作员","连续放置，自动吸附","提供夜间照明","消耗燃油，提供 50 kW","白天发电，受天气影响","发电量随风力变化","消耗异能，提供 30 kW","增加异能储量上限","制造当前武器弹药","将材料转换为异能","制作防弹衣","生产口粮","制造急救包","制造血清","远距离范围炮击","仓库容量增加 100"]
const SHORT=["营地核心","路障","自动炮塔","加工站","信号塔","迫击炮","地刺","雷达站","重机枪","围墙","照明灯","发电机","太阳能板","风力发电","异能发电","异能仓","弹药加工","异能转换","装备制作","食品加工","药品制作","医疗台","火炮","仓库"]
const Styles=preload("res://camp/upgrades.gd")
const Growth=preload("res://camp/imprint.gd")
var remembered={}
var last_item=-1
var detail_item=-1
var last_section=0

func section():
	return CATALOG[clampi(a.tab,0,CATALOG.size()-1)]
func max_scroll()->int:
	return maxi(0,section().size()-VISIBLE)
func set_offset(to:int):
	offset=clampi(to,0,max_scroll())
	remembered[a.tab]=offset
func select_section(i):
	a.tab=clampi(i,0,CATALOG.size()-1)
	last_section=a.tab
	a.sector_id=0
	a.view.placing=-1
	confirm_id=""
	scrolling=false
	set_offset(remembered.get(a.tab,0))
func open_builder(tab_id):
	select_section(tab_id)
func reveal(id):
	if id not in section(): select_section(0)
	var slot=section().find(id)
	if slot<offset: set_offset(slot)
	elif slot>=offset+VISIBLE: set_offset(slot-VISIBLE+1)
func pick(id):
	reveal(id)
	a.view.placing=id if a.view.placing!=id else -1
	last_item=id
	a.hold_fire=true
func thumb()->Rect2:
	var width=TRACK.size.x*minf(1.,VISIBLE/float(maxi(1,section().size())))
	var start=TRACK.position.x+offset*(TRACK.size.x-width)/maxi(max_scroll(),1)
	return Rect2(start,TRACK.position.y,width,TRACK.size.y)
func drag_begin(pos):
	if max_scroll()==0: return
	var knob=thumb()
	grab=pos.x-knob.position.x if knob.has_point(pos) else knob.size.x*.5
	scrolling=true
	drag_to(pos)
func drag_to(pos):
	var travel=TRACK.size.x-thumb().size.x
	if travel>0: set_offset(roundi(max_scroll()*(pos.x-TRACK.position.x-grab)/travel))
func browse(delta:int,at:Vector2):
	if a.tab==2:
		var count=nearby().size()
		a.sector_id=clampi(a.sector_id+delta,0,maxi(0,ceili(count/4.)-1))
	elif TRAY.has_point(at):
		set_offset(offset+delta*2)
	else:
		var items=section()
		var index=items.find(a.view.placing)
		var next=posmod(index+delta,items.size()) if index>=0 else offset
		a.view.placing=items[next]
		last_item=a.view.placing
		reveal(last_item)
		a.hold_fire=true

func resources():
	glyph(25,792,552,23,GOLD)
	caption(819,570,"建材 %d"%actor.bag[1] if not d.free else "免费建造",15,GOLD,true,93)
	glyph(40,920,553,20,ICE if d.load<=d.power else CORAL)
	caption(945,570,"%d / %d kW"%[d.load,d.power],14,ICE if d.load<=d.power else CORAL,false,101)
	press(1061,549,139,30,key(KEY_X)+"   营地","dock_open",1,false,true,31)
	press(1211,549,35,30,"","play",0,false,true,47,SOFT)
func tray():
	zones.append(TRAY)
	plate(TRAY,Color("0c1925f8"),12,Color("4a6372"))
	box(31,541,125,3,GOLD)
	line(35,584,1244,584,EDGE)
	if a.page=="camp":
		camp()
		return
	glyph(30,36,550,25,GOLD)
	caption(67,571,"建造",19,TEXT,true)
	var x=142
	for j in CATEGORIES.size():
		var i=SECTIONS[j]
		var width=126 if i==2 else 91
		var label=CATEGORIES[j]+("  24" if i==0 else "")
		press(x,549,width,30,label,"build_tab",i,a.tab==i)
		x+=width+6
	resources()
	if a.tab==2:
		maintenance()
		return
	var items=section()
	set_offset(offset)
	var focus=-1
	for j in mini(VISIBLE,items.size()-offset):
		var id=items[j+offset]
		var left=268+j*104
		var r=Rect2(left,591,98,88)
		var select=a.view.placing==id
		var hover=register(r,"plan",id)
		if hover: focus=id
		var spec=w.cfg.builds[id]
		var color=COLORS[id]
		var enough=d.free or actor.bag[1]>=spec[2]
		var ready=(spec[0] in ["core","tower"] or not w.core().is_empty()) and not (id==0 and not w.core().is_empty())
		bevel(r,Color("3b3524") if select else (HOVER if hover else TILE),7,GOLD if select else (ICE if hover else EDGE))
		if select:
			box(left+8,591,82,3,GOLD)
			glyph(46,left+74,595,17,GOLD)
		preload("res://camp/render.gd").icon(a,id,Vector2(left+49,611),Color.WHITE if ready or hover or select else Color(.68,.71,.78))
		center(left+2,648,94,SHORT[id],15,TEXT if ready or hover or select else SOFT,select)
		if id==0 and not ready:
			center(left+3,670,92,"已有核心",13,LOW)
		elif d.free:
			center(left+3,670,92,"免费",13,ICE)
		else:
			glyph(25,left+30,656,16,SOFT if enough else CORAL)
			caption(left+51,669,int(spec[2]),14,GOLD if enough else CORAL,true)
	if focus<0: focus=a.view.placing
	if focus<0 and last_item in items:
		var last_index=items.find(last_item)
		if last_index>=offset and last_index<offset+VISIBLE: focus=last_item
	if focus<0: focus=items[offset]
	detail_item=focus
	var info=w.cfg.builds[focus]
	glyph(focus,36,598,29,COLORS[focus])
	caption(72,620,info[1],17,TEXT,true,144)
	var needs_core=info[0] not in ["core","tower"] and w.core().is_empty()
	caption(37,646,"需先放置营地核心" if needs_core else DETAILS[focus],14,GOLD if needs_core else SOFT,false,185)
	caption(37,670,"耐久 %d   ·   建材 %d"%[info[3],info[2]],14,COLORS[focus],false,188)
	if scrolling or (max_scroll()>0 and TRACK.has_point(cur)): caption(37,691,"第 %d 至 %d 项   /   共 %d 项"%[offset+1,mini(offset+VISIBLE,items.size()),items.size()],13,ICE)
	elif a.view.placing>=0: caption(37,691,"左键放置    右键取消",13,GOLD)
	else: caption(37,691,"滚轮浏览    点击选择",13,LOW)
	press(229,593,30,85,"","scroll_by",-1,false,offset>0,48,ICE)
	press(1208,593,36,85,"","scroll_by",1,false,offset<max_scroll(),49,ICE)
	if max_scroll()>0:
		var knob=thumb()
		box(TRACK.position.x,690,TRACK.size.x,4,EDGE)
		var focus_bar=scrolling or TRACK.has_point(cur)
		box(knob.position.x,688,knob.size.x,8,ICE if focus_bar else GOLD)
		for j in 3: box(knob.get_center().x+j*5-5,689,2,6,INK)
	else:
		caption(269,697,"共 %d 项"%items.size(),13,LOW)
		box(350,691,846,2,EDGE)
func nearby():
	var list=[]
	var world=a.sim
	for i in world.s.buildings.size():
		var b=world.s.buildings[i]
		if Growth.nearby(b,world.s.player): list.append(i)
	return list
func maintenance():
	caption(37,612,"远程支援",16,TEXT,true)
	caption(37,637,"炮弹  %d"%d.shells,15,GOLD)
	caption(37,664,"冷却 %.1f 秒"%d.support_cd if d.support_cd>0 else "可请求支援",14,SOFT if d.support_cd>0 else ICE)
	for j in 4:
		press(154+j%2*146,598+int(j/2)*45,138,39,["迫击炮","火炮","空投 30 发","制弹 ×5 材料"][j],"support",j,false,j==3 or d.support_cd<=0,[5,22,24,16][j],ICE)
	line(458,598,458,688,EDGE)
	var ids=nearby()
	press(475,596,90,33,"设施异化","maint",2,a.infusing,true,-1,ICE,"3 级起，附近设施同步吸收异界能量，也可点击注入库存异能")
	press(571,596,90,33,"设施升级","maint",1,a.upgrading)
	press(667,596,90,33,"拆除回收","maint",0,not a.upgrading and not a.infusing,true,-1,CORAL)
	var demo:bool=a.camp_training()
	var hint="点击两次拆除，返还部分建材"
	if a.upgrading:
		hint="训练  ·  点击切换 0～5 级，3 级解锁异化" if demo else "仓库 %d  ·  每级 %d 建材  ·  3 级解锁异化"%[d.warehouse[1],Growth.MATERIALS]
	if a.infusing:hint="训练  ·  3 级起可循环切换异化" if demo else "库存异能 %d  ·  每点注入 +%d  ·  单次最多 %d"%[d.energy,Growth.YIELD,Growth.TRANSFER]
	caption(769,618,hint,14,SOFT,false,332)
	page_nav(597,ids.size(),4)
	if ids.is_empty(): caption(477,669,"附近没有可维护设施，走近后会自动列出。",16,SOFT)
	for j in 4:
		var k=a.sector_id*4+j
		if k>=ids.size(): break
		var id=ids[k]
		var b=s.buildings[id]
		if a.infusing:
			infusion_card(b,id,475+j*193,demo)
			continue
		if a.upgrading:
			upgrade_card(b,id,475+j*193,demo)
			continue
		var label=a.view.label(b.kind)+"  "+("Lv.%d"%b.get("up",0))
		var warn=not a.upgrading and confirm_id=="remove"+str(b.id)
		var rr=Rect2(475+j*193,637,185,50)
		press(rr.position.x,637,185,50,"再次点击拆除" if warn else label,"remove",id,warn,true,-1,CORAL)
		if rr.has_point(cur):
			var pt=w.screen(b.p)
			a.draw_arc(pt,42,0,TAU,36,CORAL,3,true)

func facility_icon(b:Dictionary,x:int):
	var idx=preload("res://city/equipment55.gd").IDS.find(b.kind)
	if idx>=0:preload("res://camp/render.gd").icon(a,idx,Vector2(x+26,660),Color.WHITE,Growth.phase(b),Growth.level(b))

func upgrade_card(b:Dictionary,id:int,x:int,demo:bool):
	var zone:=Rect2(x,635,185,54)
	var lv:=Growth.level(b)
	var full:=lv==Growth.MAX_LEVEL
	var cycle:=demo and not b.has("source_house")
	var text:="训练模式下点击回到初始等级" if cycle and full else "已升至最高等级" if full else "耐久 +%d"%Growth.HP_PER_LEVEL
	if not full:
		if b.kind in ["core","gun","hmg","spikes"]:text+="   防御伤害 +%d"%(3 if b.kind=="spikes" else 8)
		if lv+1==Growth.UNLOCK:text+="   解锁异化"
		if not d.free:text+="\n消耗仓库建材 ×%d"%Growth.MATERIALS
	if Styles.STYLES.has(b.kind) and not b.has("source_house"):
		text=("当前外观   "+Styles.STYLES[b.kind][lv] if full else "升级外观   "+Styles.STYLES[b.kind][lv]+"  →  "+Styles.STYLES[b.kind][lv+1])+"\n"+text
	var hot=register(zone,"fortify",id,not full or cycle,text)
	bevel(zone,HOVER if hot else TILE,5,GOLD if hot else EDGE)
	facility_icon(b,x)
	caption(x+52,655,a.view.label(b.kind),14,TEXT,true,90)
	right(x+143,655,35,"%d/5"%lv,13,GOLD,true)
	var n:=Growth.phase(b)
	var status:String=Growth.Rules.LABEL[n]+"异化" if n else "可异化" if Growth.unlocked(b) else "3 级解锁异化"
	if full and cycle:status="点击回到初始"
	caption(x+52,674,status,12,Growth.Rules.TINT[n] if n else SOFT,false,125)
	meter(x+52,680,122,4,float(lv)/Growth.MAX_LEVEL,GOLD,Growth.MAX_LEVEL)
	if zone.has_point(cur):a.draw_arc(w.screen(b.p),42,0,TAU,36,GOLD,3,true)

func infusion_card(b:Dictionary,id:int,x:int,demo:bool):
	var zone:=Rect2(x,635,185,54)
	var n:=Growth.phase(b)
	var spend:=Growth.cost(b,d.energy)
	var tone:Color=Growth.Rules.TINT[n] if n else ICE
	var tip:=Growth.effect(b)+"　·　"+Growth.progress(b)
	var open:=Growth.unlocked(b)
	if not open:
		tone=SOFT
		tip="请先在「设施升级」中升到 3 级"
		if b.get("imprint",0)>0:tip+="\n已保存 %d 点进度，达到 3 级时恢复"%b.imprint
	elif not demo and n<4:
		tip+="\n本次消耗 %d 点库存异能，进度 +%d"%[spend,mini(spend*Growth.YIELD,Growth.Rules.rules.thresholds[4]-b.get("imprint",0))] if spend else "\n库存不足，附近吸收能量也可异化"
	var hot=register(zone,"infuse",id,open and (demo or spend>0),tip)
	bevel(zone,HOVER if hot else TILE,5,tone if hot else EDGE)
	facility_icon(b,x)
	caption(x+52,655,a.view.label(b.kind),14,TEXT,true,97)
	if not demo and spend>0:right(x+143,655,35,"−%d"%spend,13,GOLD)
	else:right(x+143,655,35,"Lv.%d"%Growth.level(b),12,SOFT)
	caption(x+52,675,Growth.progress(b),13,tone,false,126)
	var progress:=1. if open else 0.
	if n<4 and open:
		var lower:float=Growth.Rules.rules.thresholds[n]
		progress=(b.get("imprint",0)-lower)/(Growth.Rules.rules.thresholds[n+1]-lower)
	meter(x+52,681,122,3,progress,tone)
	if zone.has_point(cur):a.draw_arc(w.screen(b.p),42,0,TAU,36,tone,3,true)

func camp():
	var core=w.core()
	var near=w.near_base()
	glyph(31,35,550,24,GOLD)
	caption(67,570,"营地   Lv.%d"%s.camp_level,18,TEXT,true)
	caption(233,570,"建材 %d     工人 %d     守卫 %d     库存弹药 %d     口粮 %d"%[actor.bag[1],s.workers,s.guards,s.supply,s.ration],15,SOFT)
	for j in 3:
		var i=[0,5,4][j]
		press(803+j*132,549,124,30,key(HUD_KEYS[i])+"   "+HUD_LABELS[i],"dock_open",i,j==0,true,HUD_ICONS[i])
	press(1211,549,35,30,"","play",0,false,true,47,SOFT)
	caption(37,613,"建立新据点" if core.is_empty() else ("据点运转中" if near else "请回到核心附近"),17,GOLD if core.is_empty() else ICE,true)
	if core.is_empty():
		caption(37,640,"空地建造或占领城区建筑",14,SOFT)
		caption(37,668,"核心初始供电 10 kW",14,ICE)
	else:
		caption(37,639,"耐久 %d / %d"%[ceili(core.hp),core.max],15,TEXT)
		meter(37,651,196,6,core.hp/core.max,ICE)
		caption(37,682,"半径 %d   ·   用电 %d / %d"%[d.radius,d.load,d.power],14,SOFT)
	for j in 4:
		var i=[0,9,2,3][j]
		var x=259+j*102
		var rr=Rect2(x,595,95,94)
		var hover=register(rr,"camp_plan",i,true,DETAILS[i])
		bevel(rr,HOVER if hover else TILE,6,ICE if hover else EDGE)
		glyph(i,x+29,599,38,COLORS[i])
		center(x+4,655,87,SHORT[i],14,TEXT,true)
		center(x+4,678,87,"建材 ×%d"%w.cfg.builds[i][2],13,GOLD)
	var commands=["guard","job","meal","repair","load","take","expand","dock_open"]
	var names=["转为守卫" if s.workers>0 else "转为工人","切换生产","领取口粮","抢修 ×1","存入 30 发","取出 30 发","扩建 ×4","营地仓库"]
	for i in 8:
		press(682+i%4*142,595+int(i/4)*38,134,34,names[i],commands[i],6 if i==7 else 0,false,near if i!=7 else true,-1,ICE)
	caption(683,690,("生产%s   %d%%"%["口粮" if s.job==0 else "弹药",s.production*100./47.] if near else "在营地核心附近分配人手、补给与修复"),14,SOFT)
	if near: meter(842,681,394,6,s.production/47.,ICE)
