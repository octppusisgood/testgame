extends "res://ui/tactical_map.gd"
## Light, non-modal field panels. The camera and actor stay in their world coordinates.
const DRAWER_PICS={"pack":28,"arms":29,"skill":34,"house":36,"crew":33,"garage":32,"industry":16,"pad":38,"map":35,"mut":34,"city":37}
const GOODS_COLORS=[GOLD,SKY,ICE,CORAL]
const Imprint=preload("res://void_weapon.gd")
const VoidIcons=preload("res://hero/void_icons.png")
static var icon_rows:Dictionary={}
func weapon_icon(i:int,r:Rect2,tint:Color):
	var n:int=f.phase(i)
	if w.cfg.guns[i].has("owner"):
		preload("res://hero/identity.gd").icon(a,w.cfg.guns[i].owner,n,r,tint)
		if n>0:
			for j in 4:box(r.position.x+j*6,r.end.y-2,4,3,Imprint.TINT[n] if j<n else EDGE)
		return
	if n==0:
		Art.icon(a,f.model(i),r,tint,9.,0.,f.skin(i))
		return
	if icon_rows.is_empty():
		var keys:Array=preload("res://hero/armory.gd").keys().filter(func(id):return not id.begins_with("fa_"))+["grenade","melee"]
		for j in keys.size():icon_rows[keys[j]]=j
	var row:int=icon_rows.get(w.cfg.guns[i].key,-1)
	if row>=0:
		var size:=Vector2(220,100)*minf(r.size.x/220.,r.size.y/100.)
		a.draw_texture_rect_region(VoidIcons,Rect2(r.get_center()-size*.5,size),Rect2((n-1)*220,row*100,220,100),tint)
	else:Art.icon(a,f.model(i),r,tint,9.,0.,f.skin(i))
	for j in 4:
		box(r.position.x+j*6,r.end.y-2,4,3,Imprint.TINT[n] if j<n else EDGE)
var current_house=-1
var current_car=-1
var messages={}
func drawer():
	zones.append(PANEL)
	plate(PANEL,Color("0c1925f7"),11)
	box(886,16,94,3,GOLD)
	glyph(DRAWER_PICS[a.page],891,31,29,GOLD)
	caption(930,54,SHORT_TITLES[a.page],21,TEXT,true)
	if a.page in ["pack","garage","pad"] and w.cfg.items.size()>4:
		press(1023,30,76,32,"持有" if a.stock_only else "全部","stock_only",0,a.stock_only,true,-1,ICE,"切换显示全部物资或仅显示持有及已装载的物资")
	if a.page in ["pack","pad","garage"] and w.cfg.items.size()>4:
		press(1105,30,57,32,f.Stock.GROUPS[a.stock_group],"stock_group",a.stock_group+1,a.stock_group!=0,true,-1,GOLD,"按用途筛选   ·   全部 / 补给 / 原料 / 装备 / 后勤")
	else:
		circle(1110,47,3.5,ICE)
		caption(1122,52,"实时",14,ICE)
	keyboard_chip(1170,36,"Esc",35)
	press(1213,29,34,34,"","play",0,false,true,47,SOFT)
	line(891,72,1247,72,EDGE)
	match a.page:
		"pack": inventory()
		"arms": armory()
		"skill": skills()
		"mut": imprints()
		"map": area_map()
		"pad": extraction()
		"city": radio()
		"crew": squad()
		"garage": garage()
		"industry": crafting()
		"house": housing()

func turn_page(dir:int):
	var field=a.sim.s.field
	var pages=1
	match a.page:
		"pack","garage","pad": pages=ceili(item_ids().size()/4.)
		"arms": pages=arm_pages()
		"industry": pages=ceili(field.orders.size()/3.)
		"crew": pages=ceili(field.members.size()/5.)
		"city": pages=ceili(field.stations.size()/4.) if a.tab==0 else ceili(field.news.size()/8.)
		_: return
	a.sector_id=clampi(a.sector_id+dir,0,maxi(0,pages-1))

func arm_pages():
	var c=a.sim.cfg
	var selected:int=a.sim.s.field.slots[a.edit_slot]
	if a.tab==1 and selected>=0 and a.sim.field.is_tool(selected):return 1
	return ceili(c.guns.size()/9.) if a.tab==0 else maxi(ceili(c.mods.size()/4.),ceili(c.scopes.size()/5.))

func item_ids():
	var index=[]
	var sim=a.sim
	var bag=sim.actor().bag
	var field=sim.s.field
	var selected=a.cargo if sim.s.pad.is_empty() else sim.s.pad.goods
	for j in sim.cfg.items.size():
		if a.stock_group>0 and sim.field.Stock.group(sim.cfg.goods[j])!=a.stock_group:continue
		if not a.stock_only or bag[j]>0 or (a.page=="garage" and field.warehouse[j]>0) or (a.page=="pad" and j<selected.size() and selected[j]>0) or (a.page=="pack" and sim.cfg.goods[j].id in field.worn.values()): index.append(j)
	return index

func shown_items(y):
	var ids=item_ids()
	if w.cfg.items.size()>4: page_nav(y,ids.size(),4)
	if ids.is_empty(): center(891,y+95,356,"当前没有物资，可切换为全部",15,SOFT)
	return ids.slice(a.sector_id*4,a.sector_id*4+4)

func item_tip(spec):
	return f.Production.item_hint(f,w.cfg.index.items[spec.id])

func item_link(r:Rect2,j:int):
	var linked:bool=w.cfg.used_by.has(j)
	if not linked:
		for out in w.cfg.outputs.values():
			if out.item==j:linked=true;break
	var hint=item_tip(w.cfg.goods[j])
	register(r,"recipe_material",j,linked,hint+("\n点击查看相关配方" if linked else ""))
	if linked:box(r.position.x+2,r.position.y+3,4,4,GOLD)

func inventory():
	var badge="随身物资    %d 格"%w.slots(actor.bag)
	if not d.recovery.is_empty():
		var treatment=d.recovery.back()
		badge+="   ·   %s +%ds"%[f.Stock.NAMES[treatment.effect],ceili(treatment.left)]
	caption(891,103,badge,15,ICE if not d.recovery.is_empty() else TEXT,true,214)
	var visible=shown_items(81)
	for n in visible.size():
		var j=visible[n]
		var spec=w.cfg.goods[j]
		var y=117+n*61
		bevel(Rect2(891,y,356,54),TILE,6)
		preload("res://city/loot55.gd").chip(a,spec,j,Rect2(896,y+6,42,42),spec.get("effect","")=="gear" and d.worn.get(spec.get("slot",""),"")==spec.id)
		item_link(Rect2(891,y,161,54),j)
		caption(942,y+22,w.cfg.items[j],16,TEXT,true,71)
		caption(942,y+42,"%d / 格"%w.cfg.stack[j],13,SOFT)
		right(1006,y+32,48,"× %d"%actor.bag[j],17,GOODS_COLORS[j%GOODS_COLORS.size()],true)
		var effect=spec.get("effect","")
		if effect=="gear":
			var worn=d.worn.get(spec.slot,"")==spec.id
			press(1060,y+9,87,36,"卸下" if worn else "穿戴","use",j,worn,worn or actor.bag[j]>0,-1,ICE,item_tip(spec))
		elif effect!="":
			var hotkey=key(KEY_2)+"  " if j==2 else (key(KEY_1)+"  " if j==3 else "")
			var delay:float=f.Stock.ready_in(w,spec)
			press(1060,y+9,87,36,"%.1f 秒"%delay if delay>0 else hotkey+("拆解" if effect=="parts" else "使用"),"use",j,false,actor.bag[j]>0 and delay<=0,-1,ICE,item_tip(spec))
		elif spec.get("salvage",0)>0:
			press(1060,y+9,87,36,"拆解 +%d"%spec.salvage,"recycle",j,false,actor.bag[j]>0,-1,GOLD,"拆解 1 件，获得 %d 制造材料\n生产会直接使用原料，请按需拆解"%spec.salvage)
		else:center(1054,y+32,99,"普通备弹" if j==0 else ("营地建设" if j==1 else "物资"),14,SOFT)
		var spare:bool=effect=="gear" and spec.get("salvage",0)>0
		if spare:
			var again:bool=confirm_id=="recycle"+str(j) and confirm_time>0
			press(1152,y+9,41,36,"确认" if again else "拆解","recycle",j,again,actor.bag[j]>0,-1,GOLD,"再次点击拆解 1 件备用装备，回收 %d 制造材料\n不会拆解正在穿戴的装备"%spec.salvage)
		press(1197 if spare else 1154,y+9,41 if spare else 84,36,"丢弃" if spare else "丢一格","drop",j,false,actor.bag[j]>0,-1,CORAL,"在脚下放下一格，按 "+key(KEY_E)+" 可重新拾取")
	top_line(891,388,356,"其他物品","现金  %d"%d.cash)
	caption(893,427,"制造材料   %d"%d.parts,16,TEXT,true)
	press(1035,402,212,38,"拆 1 建材换 4 材料","convert",0,false,actor.bag[1]>0,53,ICE)
	caption(893,472,"感染  %d%%"%d.exposure,16,CORAL if d.exposure>0 else SOFT)
	press(1035,447,212,38,"血清  × %d"%d.serum,"serum",0,false,d.serum>0 and d.exposure>0,27,ICE,"使用一支，感染降低 70%")
	line(891,506,1247,506,EDGE)
	press(891,522,174,37,key(KEY_K)+"   武器","arms",0,false,true,29)
	press(1073,522,174,37,key(KEY_L)+"   仓库","garage",0,false,true,32)
	press(891,568,356,42,key(KEY_T)+"   "+("管理投影" if not s.pad.is_empty() else "选择物资撤离"),"dock_open",9,true,true,38,ICE)

func armory():
	var pages=arm_pages()
	if pages>1: page_nav(464,pages,1)
	if d.slots.size()>2:
		var slot_pages=ceili(d.slots.size()/2.)
		press(1023,30,76,32,"槽 %d/%d"%[a.slot_page+1,slot_pages],"slot_page",(a.slot_page+1)%slot_pages,false,true,-1,GOLD,"点击切换槽位页")
	for j in range(a.slot_page*2,mini(d.slots.size(),a.slot_page*2+2)):
		var x=891+j%2*181
		var r=Rect2(x,85,175,83)
		var i=d.slots[j]
		var hot=register(r,"arm_slot",j)
		var on=a.edit_slot==j
		bevel(r,Color("403829") if on else (HOVER if hot else TILE),6,GOLD if on else EDGE)
		caption(x+11,108,w.cfg.slot_names[j],15,GOLD if on else SOFT,true,50)
		right(x+58,108,106,w.cfg.guns[i].name if i>=0 else "空槽",16,TEXT,true)
		if i>=0:
			weapon_icon(i,Rect2(x+9,117,99,39),Color.WHITE)
			right(x+110,143,55,"%d / %d"%[f.loaded(i),f.reserve_for(i)] if f.uses_ammo(i) else ("器械" if f.is_tool(i) else "∞"),13,Color(w.cfg.guns[i].tint) if f.is_tool(i) else Art.COLOR[f.model(i)],true)
		else: center(x+4,142,167,"从下方选择",14,SOFT)
	var i=d.slots[a.edit_slot]
	press(891,178,113,33,"选择武器","tab",0,a.tab==0)
	press(1010,178,131,33,"操作与强化" if i>=0 and f.is_tool(i) else "配件与强化","tab",1,a.tab==1,i>=0)
	press(1147,178,100,33,"F9  试射场","lab",0,false,true,-1,GOLD,"进入试射场后，当前行动会暂停")
	if a.tab==0:
		for j in range(a.sector_id*9,mini(w.cfg.guns.size(),a.sector_id*9+9)):
			var x=891+j%3*121
			var y=221+int(j%9/3)*82
			var owned=j in d.guns
			var other=j in d.slots and i!=j
			var gun=w.cfg.guns[j]
			var r=Rect2(x,y,114,75)
			var tip="%s  ·  %s    伤害 %s    间隔 %.3f 秒"%[gun.name,gun.type if f.is_tool(j) else Art.SHORT[f.model(j)],str(gun.damage)+("×%d"%gun.pellets if gun.get("pellets",1)>1 else ""),gun.cooldown]
			if gun.get("description","")!="": tip+="\n"+short_lines(gun.description)
			if f.is_tool(j):tip+="\n"+short_lines(key(KEY_Z)+"  "+gun.skill+"    "+gun.explain)
			if owned:tip+="\n"+Imprint.status(f.charge(j))
			else:tip+="\n"+f.Production.gun_hint(f,j)
			var locked=gun.has("owner") and not owned
			var hot=register(r,"assign",j,not other and not locked,tip)
			var on=i==j
			bevel(r,Color("233e42") if on else (HOVER if hot else TILE),6,ICE if on else (GOLD if hot else EDGE))
			caption(x+8,y+19,gun.name,14,SOFT if other else TEXT,true,55)
			var state=w.cfg.slot_names[d.slots.find(j)] if other else ("装备" if on else ("Lv.%d"%d.level[j] if owned else "造 ×%d"%gun.cost))
			if locked:state=preload("res://hero/roster.gd").read(gun.owner).call
			var inputs:Dictionary=w.cfg.arm_inputs.get(j,{})
			var detailed:bool=not owned and not inputs.is_empty()
			var confirm_forge:bool=not owned and confirm_id=="forge"+str(j)+"_"+str(a.edit_slot) and confirm_time>0.
			right(x+59,y+19,48,"确认" if confirm_forge else state,12,SOFT if other else (ICE if owned else GOLD))
			weapon_icon(j,Rect2(x+8,y+21 if detailed else y+26,98,34 if detailed else 41),Color("8296a4") if other or locked else TEXT)
			if detailed:
				var pieces=[]
				for k in inputs:pieces.append(w.cfg.items[k]+("×"+str(inputs[k]) if inputs[k]>1 else ""))
				var part_color=GOLD if f.Production.grade(w.cfg,inputs)==2 else SKY
				center(x+2,y+69,110,"再点确认" if confirm_forge else (pieces[0]+" 等 %d 种"%pieces.size() if pieces.size()>1 else pieces[0]),12,part_color)
	else:
		if i<0: return
		var firearm=f.is_firearm(i)
		if f.is_tool(i):
			var hand:Dictionary=w.cfg.guns[i]
			var shade:=Color(hand.tint)
			top_line(891,237,356,"左键    "+hand.primary,"作用距离 %d"%hand.reach,shade)
			var lead:int=0
			for text in tool_lines(hand.description):
				caption(891,259+18*lead,text,14,TEXT,false,354)
				lead+=1
			top_line(891,314,356,key(KEY_Z)+"    "+hand.skill,"%d 秒冷却"%hand.cooldown_skill,shade)
			lead=0
			for text in tool_lines(hand.explain):
				caption(891,336+18*lead,text,14,SOFT,false,353)
				lead+=1
		else:
			top_line(891,240,356,"枪械配件","点击装卸" if firearm else "不支持配件")
			for j in range(a.sector_id*4,mini(w.cfg.mods.size(),a.sector_id*4+4)):
				var mod=w.cfg.mods[j]
				var desc=mod.name+"  ·  "+mod.get("mount","通用")+"  ·  安装 %d 材料"%mod.get("cost",4)
				if mod.get("description","")!="": desc+="\n"+mod.description
				if not d.mods[i][j] and mod.get("mount","")!="":
					for z in w.cfg.mods.size():
						if d.mods[i][z] and w.cfg.mods[z].get("mount","")==mod.mount: desc+="\n将替换 "+w.cfg.mods[z].name
				art_button(891+j%4*91,249,83,39,mod,"mod",j+1,d.mods[i][j],firearm,desc)
			top_line(891,311,356,"瞄准镜","自动辅助命中")
			var subpage=a.sector_id%ceili(w.cfg.scopes.size()/5.)
			for j in range(subpage*5,mini(w.cfg.scopes.size(),subpage*5+5)):
				var scope=w.cfg.scopes[j]
				var desc=scope.name+"  ·  射程 +%d%%  ·  安装 %d 材料"%[roundi(scope.get("reach",0.)*100.),scope.get("cost",4)] if j>0 else "卸下瞄准镜"
				if scope.get("description","")!="": desc+="\n"+scope.description
				art_button(891+j%5*72,320,67,39,scope,"scope",j,d.scopes[i]==j,firearm,desc)
		top_line(891,387,356,"武器   Lv.%d / 10"%d.level[i],"护甲  %d / 100"%d.armor)
		press(891,402,174,46,"升级   × %d"%(d.level[i]+2),"mod",0,false,d.level[i]<10,50,ICE)
		press(1073,402,174,46,"补满护甲 × 6","vest",0,false,d.armor<100,41,ICE,"消耗 6 制造材料，修复至 100 护甲\n护甲吸收部分伤害，与穿戴装备的减伤叠加")
	caption(893,485,"材料 %d"%d.parts,14,GOLD,true,75)
	if i>=0:
		var n:int=f.phase(i)
		var progress:String=str(f.charge(i))+"/"+str(int(Imprint.rules.thresholds[n+1])) if n<4 else "已满"
		caption(972,485,Imprint.LABEL[n]+"  "+progress,13,Imprint.TINT[n],false,128)
	line(891,498,1247,498,EDGE)
	if i<0:
		center(891,559,356,"请先选择武器",16,SOFT)
		return
	caption(893,526,f.skill_for(i),17,Color(w.cfg.guns[i].tint) if f.is_tool(i) else Art.COLOR[f.model(i)],true)
	right(978,526,269,("冷却 %d 秒   ·   无需弹药"%w.cfg.guns[i].cooldown_skill) if f.is_tool(i) else f.explain_for(i)+"，持续 5 秒",14,SOFT)
	var cd=("生效 %.1f 秒"%d.buff if d.buff>0 else "冷却 %.1f 秒"%d.special)
	var ammo=w.cfg.ammo[d.types[i]]
	var show_icon=f.is_firearm(i) and ammo.has("sprite")
	press(891,542,175,45,key(KEY_Y)+"  "+ammo.name if f.is_firearm(i) else f.ammo_label(i),"ammo_type",0,false,f.is_firearm(i),-1 if show_icon else 24,ICE,("切换当前武器的弹种\n"+ammo.get("description","")) if f.is_firearm(i) else "")
	if show_icon: content_icon(ammo,899,551,26)
	press(1073,542,174,45,key(KEY_Z)+"   使用技能" if d.special<=0 else cd,"skill_now",0,true,d.special<=0,34)
	if d.special>0: meter(1081,596,156,4,1.-d.special/w.cfg.guns[i].cooldown_skill,ICE)

func skills():
	top_line(891,107,356,"等级   %d"%actor.level,"可强化  %d 次"%actor.credits,GOLD)
	meter(891,122,356,7,actor.xp/float(25+actor.level*5),SKY,10)
	right(891,155,356,"经验  %d / %d"%[actor.xp,25+actor.level*5],14,SOFT)
	var rolling=actor.options.is_empty()
	caption(891,193,"选择携带的能力" if rolling else "强化  /  "+w.cfg.skills[actor.selected][0],18,TEXT,true)
	caption(891,220,"选择后随机提供三种强化" if rolling else "选择其中一项，本局内生效",15,SOFT)
	var opts=actor.skills if rolling else actor.options
	for j in opts.size():
		var id=opts[j]
		var name=w.cfg.skills[id][0]+"      "+w.cfg.skills[id][1] if rolling else w.cfg.effects[id]
		press(891,239+j*67,356,57,name,"roll" if rolling else "apply",id if rolling else j,false,actor.credits>0,[34,40,30][j] if rolling else 50,[GOLD,ICE,SKY][j])
	caption(892,473,"搜刮、救援、建设和探索都能获得经验。",15,SOFT)
	caption(892,500,"摧毁能量点和吸收异界能量也能升级。",15,SOFT)
	press(891,555,356,49,"F7    回响铭刻","mut",0,false,true,34,ICE)
func imprints():
	tab_row(85,["生命","耐力","恢复","身法","枪械","近战","医疗"])
	caption(891,149,"验收场景可免费铭刻" if d.qa else "每次消耗一次强化机会    剩余 %d 次"%actor.credits,15,ICE)
	for j in 4:
		var id=w.cfg.mutations.keys()[a.tab*4+j]
		var mut=w.cfg.mutations[id]
		var lvl=d.mut.get(id,0)
		var values=[]
		for k in mut.from.size(): values.append("%.1f"%lerpf(mut.from[k],mut.to[k],(maxi(1,lvl)-1.)/9.))
		var y=167+92*j
		press(891,y,356,42,"%s       %d / 10"%[mut.name,lvl],"engrave",j,false,lvl<10 and (d.qa or actor.credits>0),34,ICE)
		caption(893,y+67,mut.desc%values,14,SOFT,false,350)
	caption(891,551,"未学习时显示第一阶效果，回响仅本局生效。",14,SOFT,false,356)
	press(891,566,356,43,key(KEY_U)+"   能力强化","to_skills",0,false,true,50,GOLD)

func radio():
	# Radio events may arrive between drawing the row and clicking its coordinates.
	tab_row(85,["信号基站","城区广播"])
	caption(891,154,"天气",15,SOFT)
	for j in 3: press(957+98*j,129,92,34,["晴朗","阴天","降雨"][j],"weather",j,d.weather==j,a.running!="",-1,GOLD,"只有验收场景可切换天气")
	page_nav(178,d.stations.size() if a.tab==0 else d.news.size(),4 if a.tab==0 else 8)
	caption(891,198,"在线  %d  /  %d"%[d.stations.filter(func(item):return item.state>0).size(),d.stations.size()] if a.tab==0 else "最近 %d 条广播"%d.news.size(),15,ICE)
	if a.tab==0:
		for j in 4:
			var i=a.sector_id*4+j
			if i>=d.stations.size(): break
			var site=d.stations[i]
			var y=217+80*j
			var near=site.p.distance_to(s.player)<=198
			var state="已拆除" if site.state<0 else ("在线" if site.state==1 else ("%.1fs"%site.repair if site.repair>0 else "离线"))
			caption(891,y+18,site.name,16,TEXT,true,148)
			right(1040,y+18,206,state+"   ·   "+("可操作" if near else "超出范围"),14,ICE if site.state==1 else GOLD)
			press(891,y+26,103,35,"传送" if a.running!="" else "地图定位","select_site",i)
			for k in 3:
				var id=i*3+k
				var warn=k==2 and confirm_id=="station"+str(id)
				var enabled=near and [site.state==0,site.state==1,site.state>=0][k]
				press(1000+k*84,y+26,78,35,"确认拆除" if warn else ["修复","破坏","拆除"][k],"operate",id,warn,enabled,-1,CORAL if k==2 else ICE)
		caption(891,548,"修复需 2 材料，破坏后 20 秒恢复，拆除为永久。",14,SOFT,false,356)
	else:
		messages.clear()
		if d.news.is_empty():
			glyph(37,1041,318,56,EDGE)
			center(891,407,356,"暂未收到广播",16,SOFT)
		for j in 8:
			var i=a.sector_id*8+j
			if i>=d.news.size(): break
			var msg=d.news[i]
			messages[i]=msg
			var y=217+j*40
			var r=Rect2(891,y,356,36)
			var hover=register(r,"radio",i,msg.p!=null,msg.title)
			bevel(r,HOVER if hover else TILE,5)
			caption(901,y+23,"第 %d 天"%(1+floori(msg.time/w.cfg.day)),13,SOFT,false,60)
			caption(965,y+23,msg.title,14,ICE if msg.p!=null else TEXT,false,252)
			if msg.p!=null: glyph(55,1219,y+8,19,ICE)
		caption(891,551,"点击带坐标的消息，在地图上查看位置。",14,SOFT)
	press(891,568,356,41,key(KEY_TAB)+"   城区地图","back_map",0,false,true,35,ICE)

func extraction():
	var active=not s.pad.is_empty()
	var goods=s.pad.goods if active else a.cargo
	var slots=w.slots(goods)
	var cap=s.pad.cap if active else w.capacity()
	var valid=true
	for j in goods.size():
		if not active and goods[j]>actor.bag[j]: valid=false
	var tint=CORAL if not valid or slots>cap else ICE
	top_line(891,105,356,("投影信号   %d%%"%roundi(f.signal_at(s.pad.p)*100.) if active else "当前信号   %d%%"%roundi(w.signal_power()*100.)),"装载  %d / %d 格"%[slots,cap],tint)
	meter(891,119,356,8,slots/float(maxi(1,cap)),tint,cap)
	var help="撤离中    "+a.clock(ceil(s.pad.left)) if active else (("交战中，容量减半    " if s.combat>0 else "")+key(KEY_SHIFT)+"  整格调整")
	caption(892,158,help,15,GOLD if active or s.combat>0 else SOFT,false,211)
	var visible=shown_items(135)
	for n in visible.size():
		var j=visible[n]
		var y=175+n*62
		bevel(Rect2(891,y,356,55),TILE,6)
		content_icon(w.cfg.goods[j],896,y+7,41,GOODS_COLORS[j%GOODS_COLORS.size()])
		register(Rect2(891,y,185,55),"",0,false,item_tip(w.cfg.goods[j])+"\n选中物品价值 %d 点"%(goods[j]*w.cfg.sell[j]))
		caption(941,y+23,w.cfg.items[j]+"  × %d"%actor.bag[j],15,TEXT,true,134)
		caption(941,y+43,"%d / 格"%w.cfg.stack[j],13,SOFT)
		if active:
			right(1064,y+34,162,"装载  × %d"%goods[j],16,ICE,true)
			continue
		var next=goods.duplicate()
		next[j]+=1
		press(1080,y+9,41,37,"−","minus",j,false,goods[j]>0)
		center(1124,y+34,68,goods[j],18,CORAL if goods[j]>actor.bag[j] else GOLD,true)
		press(1196,y+9,41,37,"+","plus",j,false,goods[j]<actor.bag[j] and w.slots(next)<=cap)
	if active:
		meter(892,438,354,7,1.-s.pad.left/w.cfg.extraction,ICE)
		caption(892,478,s.pad.reason+"，计时暂停" if s.pad.reason!="" else "守住投影区，等待传送",16,CORAL if s.pad.reason!="" else ICE,true)
		caption(892,514,"取消后物资留在原地，可按 "+key(KEY_E)+" 拾回。",15,SOFT)
		press(891,553,167,50,"取消投影","cancel",0,false,true,-1,CORAL)
		press(1066,553,181,50,"继续守卫","play",0,true,true,41,ICE)
	else:
		var reason="背包数量发生变化，请减少装载" if not valid else ("信号变化，已超出可用格数" if slots>cap else "只带出所选物资，未选择的将留在城内")
		caption(892,456,reason,15,tint,true,354)
		caption(892,490,"在脚下投影，倒计时结束后人和物资一起撤离。",14,SOFT,false,354)
		caption(892,517,"离开、敌人闯入或信号容量不够时暂停计时。",14,SOFT)
		press(891,553,356,50,("空手撤离" if slots==0 else "投影撤离")+"     %d 秒"%w.cfg.extraction,"launch",0,true,valid and slots<=cap,38,ICE)

func crafting():
	var filtered=[]
	for i in w.cfg.plans.size():
		if a.recipe_material>=0:
			if w.cfg.outputs.get(i,{}).get("item",-1)!=a.recipe_material and not w.cfg.ingredients.get(i,{}).has(a.recipe_material):continue
		elif a.recipe_filter!="" and w.cfg.plans[i][0]!=a.recipe_filter:continue
		filtered.append(i)
	var source="所有工位" if a.recipe_filter=="" else a.view.label(a.recipe_filter)
	if a.recipe_material>=0:source=w.cfg.items[a.recipe_material]+" ×"
	press(891,77,109,35,source,"recipe_filter",0,a.recipe_filter!="" or a.recipe_material>=0,true,-1,ICE,"点击轮换制作工位" if a.recipe_material<0 else "当前显示此物品的来源和用途，点击返回全部")
	center(1002,100,88,"批数 ×%d"%a.orders_qty,15,TEXT,true)
	for i in 4:
		press(891+91*i,116,83,34,["−10","−1","+1","+10"][i],"qty",[-10,-1,1,10][i])
	var pages=maxi(1,ceili(filtered.size()/6.))
	a.recipe_page=clampi(a.recipe_page,0,pages-1)
	press(1094,77,36,35,"","recipe_page",posmod(a.recipe_page-1,pages),false,pages>1,48)
	center(1131,100,78,"%d / %d"%[a.recipe_page+1,pages],15,TEXT)
	press(1210,77,37,35,"","recipe_page",(a.recipe_page+1)%pages,false,pages>1,49)
	for pos in range(a.recipe_page*6,mini(filtered.size(),a.recipe_page*6+6)):
		var i:int=filtered[pos]
		var q=w.cfg.plans[i]
		var x=891+pos%2*181
		var y=162+int(pos%6/2)*54
		var r=Rect2(x,y,175,48)
		var active=f.has(q[0]) and (i!=3 or f.uses_ammo(d.weapon))
		var why="缺少"+a.view.label(q[0]) if not f.has(q[0]) else "无需弹药"
		var tip=f.Production.recipe_hint(f,i,d.weapon,d.types[d.weapon],a.orders_qty)
		if not active:tip+="\n"+why
		var hot=register(r,"order_make",i,active,tip)
		bevel(r,HOVER if hot else TILE,5,ICE if hot else EDGE)
		if i<6: glyph([41,27,26,24,40,21][i],x+9,y+9,30,ICE if active else LOW)
		else: content_icon(w.cfg.goods[w.cfg.outputs[i].item],x+7,y+6,36,ICE if active else LOW)
		var label=f.Production.result_label(f,i,d.weapon,d.types[d.weapon])
		var need:Dictionary=w.cfg.ingredients.get(i,{})
		var missing:int=0
		for id in need:
			if d.warehouse[id]+(actor.bag[id] if w.near_base() else 0)<need[id]:missing+=1
		var ready:bool=d.free or (missing==0 and d.parts>=q[3])
		caption(x+48,y+20,label,15,TEXT if active else SOFT,true,121)
		var price="材料 %d%s  %d秒"%[q[3]," +%d种"%need.size() if need.size() else "",q[2]]
		caption(x+48,y+39,price if active else why,13,(SOFT if ready else CORAL) if active else LOW,false,121)
	page_nav(334,d.orders.size(),3)
	caption(891,354,"队列 %d 项    ·    材料 %d"%[d.orders.size(),d.parts],15,ICE,true,213)
	tickets.clear()
	if d.orders.is_empty():
		center(891,438,356,"点击上方配方加入队列",16,SOFT)
		center(891,468,356,"缺料或断电时自动暂停",14,LOW)
	for j in 3:
		var n=a.sector_id*3+j
		if n>=d.orders.size(): break
		var q=d.orders[n]
		tickets[n]=q
		var y=377+j*55
		var plan=w.cfg.plans[q.id]
		var hue=ICE if q.state=="生产中" else (SOFT if q.state in ["等待","排队"] else CORAL)
		var result=f.Production.result_label(f,q.id,q.gun,q.ammo)
		var hint=f.Production.recipe_hint(f,q.id,q.gun,q.ammo,q.count)
		register(Rect2(891,y,277,43),"",0,false,q.state+"   ·   剩余 %d 批\n"%q.count+hint)
		caption(891,y+19,result+"  / %d 批"%q.count,14,TEXT,true,150)
		right(1044,y+19,119,q.state+("  %.1fs"%q.elapsed if q.state=="生产中" else ""),14,hue)
		meter(891,y+31,269,4,q.elapsed/plan[2],hue)
		press(1174,y,73,37,"取消","skip_order",n,false,true,-1,CORAL)
	line(891,545,1247,545,EDGE)
	press(891,561,173,43,key(KEY_L)+"   仓库","garage",0,false,true,32)
	press(1073,561,174,43,key(KEY_N)+"   建造","build",0,false,true,30)

func housing():
	current_house=f.nearby_house()
	var id=current_house
	if id<0:
		glyph(36,1030,192,78,EDGE)
		center(891,313,356,"正在寻找附近建筑",19,TEXT,true)
		center(891,352,356,"靠近大型建筑外墙即可交互",15,SOFT)
		press(891,553,356,49,key(KEY_TAB)+"   打开地图","back_map",0,false,true,35)
		return
	var h=d.houses[id]
	glyph(36,892,94,36,ICE)
	caption(938,119,h.title,17,TEXT,true,152)
	right(1063,119,184,"市民 %d     现金 %d"%[h.citizens,d.cash],15,SOFT)
	meter(891,141,356,6,h.hp/float(h.get("max",1000)),ICE)
	caption(891,175,"%s   %d / %d"%[preload("res://city/damage.gd").describe(h),ceili(h.hp),h.get("max",1000.)],14,SOFT)
	right(1117,175,130,"今日已搜刮" if h.looted else "可以搜刮",14,ICE)
	var labels=["搜刮    2.5 秒","离开建筑" if d.inside>=0 else "进入藏匿","驱逐    1 发","拆解    3 秒","管理据点  "+key(KEY_X) if h.claimed else "占领据点   ×%d 建材"%w.cfg.builds[0][2],"招募   20 现金","加油   12 现金","已接入电网" if d.grid else "接入电网   ×6 材料",("购弹 ×%d"% (35 if f.is_firearm(d.weapon) else 2) if h.kind==1 else ("急救包 ×1" if h.kind==2 else "口粮 ×2"))+" · 15 现金"]
	for j in 9:
		var available=(j!=6 or h.kind==4) and (j!=7 or (h.kind==7 and not d.grid)) and (j!=0 or not h.looted)
		var hint="仅在加油站可用" if j==6 else ("仅在变电站可用" if j==7 else "")
		var warn=j==3 and confirm_id=="demolish"+str(id)
		press(891+j%2*181,194+int(j/2)*50,175,43,"再次点击拆解" if warn else labels[j],"camp" if j==4 and h.claimed else "house_act",j,warn or j==4,available,-1,CORAL if j==3 else GOLD,hint)
	if d.bounty>0: press(1072,394,175,43,"缴纳罚款   30 现金","fine",0,false,true,-1,CORAL)
	line(891,461,1247,461,EDGE)
	caption(891,490,"移动或受伤会中断搜刮与拆解。",14,SOFT)
	caption(891,515,"建筑被占领后将成为营地核心，共用耐久。",14,SOFT)
	caption(891,540,"藏匿时建筑代为承伤，倒塌后自动离开。",14,SOFT)
	press(891,558,174,47,key(KEY_X)+"   营地","camp",0,false,true,31)
	press(1073,558,174,47,key(KEY_L)+"   仓库","garage",0,false,true,32)

func squad():
	a.chosen_crew=a.chosen_crew.filter(func(idx):return idx>=0 and idx<d.members.size() and d.members[idx].hp>0)
	var count=a.chosen_crew.size()
	press(891,85,84,30,"清除" if count>0 else "全选","all",0,false,not d.members.is_empty())
	caption(988,106,"已选 %d 人"%count,15,ICE)
	page_nav(85,d.members.size(),5)
	if d.members.is_empty():
		glyph(33,1040,162,58,EDGE)
		center(891,250,356,"当前没有成员",17,TEXT,true)
		center(891,280,356,"救援市民或进入建筑招募",14,SOFT)
	for j in 5:
		var i=a.sector_id*5+j
		if i>=d.members.size(): break
		var m=d.members[i]
		var y=127+j*42
		var rr=Rect2(891,y,356,37)
		var chosen=i in a.chosen_crew
		var active=m.hp>0
		var down=m.hp<=0 and m.get("down_until",0.)>s.time
		var hot=register(rr,"pin_casualty" if down else "member",i,active or down)
		bevel(rr,Color("3f3726") if chosen else (HOVER if hot else TILE),5,GOLD if chosen else EDGE)
		glyph(46 if chosen else 33,901,y+7,22,GOLD if chosen else SOFT)
		caption(933,y+24,m.name,15,TEXT if active else LOW,true,65)
		var task=f.JOBS[m.job] if active else ("倒地" if down else ("离队" if m.get("left",false) else "阵亡"))
		if active and m.job==6:
			if m.has("pending_car"): task="登车中"
			elif m.p.is_equal_approx(m.dest): task="已抵达"
			elif w.civilians.paths.waiting(m): task="受阻"
		caption(1007,y+24,task,15,(GOLD if task=="受阻" else ICE) if active else CORAL)
		if down:
			right(1067,y+24,169,"救治剩余 %d 秒 · 定位"%ceili(m.down_until-s.time),14,CORAL,true)
		if active:
			caption(1071,y+24,(w.cfg.guns[m.gun].name+(" · "+Imprint.LABEL[Imprint.stage(m.imprint)] if m.get("imprint",0)>0 and Imprint.stage(m.imprint)>0 else "")) if m.get("gun",-1)>=0 else "徒手",14,SOFT)
			right(1150,y+24,86,"HP %d"%ceili(m.hp),14,ICE if m.hp>=40 else CORAL)
	top_line(891,364,356,"成员指令","营地口粮 %d"%s.ration)
	for j in f.JOBS.size():
		press(891+j%5*72,377+int(j/5)*43,67,37,f.JOBS[j],"job_act",j,false,count>0,-1,ICE,"随后点击地面选择目的地" if j==6 else ("在车旁单选一人，标记地图位置可指定目的地" if j==9 else ""))
	top_line(891,483,356,"装备管理","需单选成员")
	for j in 4:
		var warn=j==3 and count==1 and confirm_id=="release"+str(a.chosen_crew[0])
		press(891+j%2*181,496+int(j/2)*42,175,36,"再次点击解散" if warn else ["交出当前枪械","交出防弹衣","收回装备","解散并掉落装备"][j],"give_eq",j,warn,count==1,-1,CORAL if j==3 else GOLD)
	if count>0 or a.previous=="map":
		caption(891,604,"黎明每人需 1 份口粮",14,SOFT)
		press(1069,580,178,34,"返回地图" if not count else "地图指挥","back_map",0,false,true,35,GOLD)
	else: caption(891,604,"黎明时每人消耗 1 份口粮，断供会离队。",14,SOFT)

func garage():
	if a.running!="": tab_row(85,["载具与仓库","验收载具库"])
	else: top_line(891,107,356,"当前载具","备用油 %.1f"%d.fuel)
	if a.tab==1 and a.running!="":
		caption(891,145,"选择后生成并驾驶，按 "+key(KEY_V)+" 下车。",14,SOFT)
		for j in w.cfg.cars.size():
			var spec=w.cfg.cars[j]
			press(891+j%2*181,157+int(j/2)*41,175,36,"%s   %d 格"%[spec[1],spec[2]],"give_car",j)
		return
	current_car=d.riding if d.riding>=0 else f.nearest_car()
	if current_car>=0:
		var car=d.cars[current_car]
		glyph(32,891,131,30,GOLD)
		caption(930,153,w.cfg.cars[car.model][1],17,TEXT,true)
		right(1058,153,189,"车斗 %d / %d"%[car.cargo,car.capacity],15,GOLD)
		var maxhp=f.Fleet.max_hp(car.model)
		caption(891,177,"耐久 %d / %d      油量 %.1f     备用燃料 %.1f"%[ceili(car.hp),int(maxhp),car.fuel,d.fuel],14,SOFT,false,354)
		meter(891,183,356,5,car.hp/maxhp,f.Fleet.health_color(car.hp/maxhp),10)
		for j in 6:
			press(891+j%3*121,194+int(j/3)*41,114,35,[key(KEY_V)+("   下车" if d.riding>=0 else "   上车"),"补充燃料","维修 ×3","装入建材","卸货","抽油 30 升"][j],"car",j)
	else:
		glyph(32,1043,148,52,EDGE)
		center(891,240,356,"靠近载具后可查看、存取和维修",15,SOFT)
	line(891,287,1247,287,EDGE)
	top_line(891,315,356,"营地仓库   %d / %d"%[f.used_space(),f.capacity()],key(KEY_SHIFT)+"   整格转移" if w.cfg.items.size()<=4 else "")
	var visible=shown_items(292)
	meter(891,328,356,5,f.used_space()/float(f.capacity()),ICE)
	var near=w.near_base()
	for n in visible.size():
		var j=visible[n]
		var y=345+n*49
		content_icon(w.cfg.goods[j],888,y+2,33,GOODS_COLORS[j%GOODS_COLORS.size()])
		item_link(Rect2(889,y,178,39),j)
		caption(925,y+23,w.cfg.items[j],15,TEXT,true,55)
		caption(982,y+15,"背包  %d"%actor.bag[j],13,SOFT)
		caption(982,y+34,"仓库  %d"%d.warehouse[j],13,ICE)
		press(1073,y,84,38,"存入","move_item",j,false,near and actor.bag[j]>0)
		press(1163,y,84,38,"取出","move_item",j+w.cfg.items.size(),false,near and d.warehouse[j]>0)
	press(891,558,162,47,"原料全部入库" if near else "靠近营地核心","deposit_all",0,false,near,25,ICE,"自动存放随身原料，保留建材与补给\n按住 "+key(KEY_SHIFT)+" 再点存取可整格移动")
	press(1060,558,187,47,"扩容 100 · 15 建材","extend_store",0,false,near,-1,ICE,"使用仓库中的 15 建材扩容")

func tool_lines(message:String)->PackedStringArray:
	# Keep quantities together and punctuation off the next line. The
	# information card has room for three 23-character lines per action.
	var result:=PackedStringArray()
	while message.length()>23:
		var low:=maxi(9,message.length()-(2-result.size())*23)
		var cut:=23
		var best:=-1
		for i in range(23,low-1,-1):
			var l:=message[i-1]
			var r:=message[i]
			if r in "。，、%）" or (l.is_valid_int() and r in "0123456789."):continue
			var rank:=i+(33 if l in "。，" else (10 if r==" " else 0))
			if rank>best:
				cut=i
				best=rank
		result.append(message.left(cut).strip_edges())
		message=message.substr(cut).strip_edges()
	result.append(message)
	return result

func short_lines(message:String,limit:=27)->String:
	var lines:PackedStringArray=[]
	while message.length()>limit:
		var break_at:=limit
		for i in range(limit-1,limit-10,-1):
			if message[i] in ["，","。","、"," "]:
				break_at=i+1
				break
		lines.append(message.left(break_at))
		message=message.substr(break_at)
	lines.append(message)
	return "\n".join(lines)

