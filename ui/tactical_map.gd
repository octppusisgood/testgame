extends "res://ui/construction.gd"
## The same isometric projection serves every scale. The clipped child holds
## map ink only, so wheel and drag never change the game camera or aim.
const MAP_CENTER=Vector2(1069,185)
const MAP_SCALE=.0285
const MAP_RECT=Rect2(890,82,357,202)
const MAP_ZOOMS=[1.,1.5,2.,3.,4.,6.,8.]
const MapLayout=preload("res://city/layout.gd")
var map_view:Control
var map_ink:Node2D
var map_zoom:=0
var map_origin:=MAP_CENTER
var map_drag:=false
var map_last:=Vector2.ZERO
var map_world={}
var map_routes=[]
var map_k:float:
	get: return MAP_SCALE*MAP_ZOOMS[map_zoom]

func attach(owner):
	super.attach(owner)
	map_view=Control.new()
	map_view.name="CityMapClip"
	map_view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_view.position=MAP_RECT.position
	map_view.size=MAP_RECT.size
	map_view.clip_contents=true
	map_view.z_index=5
	map_view.hide()
	owner.add_child(map_view)
	map_ink=Node2D.new()
	map_ink.position=-MAP_RECT.position
	map_view.add_child(map_ink)
	map_ink.draw.connect(draw_atlas)

func hide_map():
	map_drag=false
	if map_view: map_view.hide()

func map_reset():
	map_zoom=0
	map_origin=MAP_CENTER
	map_drag=false

func map_limit():
	if map_zoom==0:
		map_origin=MAP_CENTER
		return
	var radius:float=MapLayout.LIMIT*(1.-1./MAP_ZOOMS[map_zoom])
	var focus:Vector2=a.sim.ground((MAP_CENTER-map_origin)/map_k)
	focus=focus.clamp(-Vector2.ONE*radius,Vector2.ONE*radius)
	map_origin=MAP_CENTER-a.sim.iso(focus)*map_k

func map_wheel(pos:Vector2,direction:int):
	var under:Vector2=(pos-map_origin)/map_k
	map_zoom=clampi(map_zoom-direction,0,MAP_ZOOMS.size()-1)
	map_origin=pos-under*map_k
	map_limit()

func map_drag_to(pos:Vector2):
	if map_drag:
		map_origin+=pos-map_last
		map_last=pos
		map_limit()

func map_project(p:Vector2)->Vector2:
	return a.map_point(p,map_origin,map_k)

func map_world_at(pos:Vector2)->Vector2:
	return a.sim.ground((pos-map_origin)/map_k)

func map_member_at(pos:Vector2,fallen:bool)->int:
	var state=a.sim.s
	var nearest:=-1
	var best:=36.
	for i in state.field.members.size():
		var m:Dictionary=state.field.members[i]
		if fallen:
			if m.hp>0 or m.get("down_until",0.)<=state.time: continue
		elif m.hp<=0: continue
		var distance:=pos.distance_squared_to(map_project(m.p))
		if distance<best:
			nearest=i
			best=distance
	return nearest

func map_driver_path(m:Dictionary)->PackedVector2Array:
	var path:=PackedVector2Array()
	var field:Dictionary=a.sim.s.field
	if m.job!=9 or m.hp<=0 or m.seat<0 or m.seat>=field.cars.size() or m.seat==field.riding: return path
	var car:Dictionary=field.cars[m.seat]
	if car.fly or car.hp<=0 or car.fuel<=0: return path
	var pilot=preload("res://city/motor_route.gd").for_car(a.sim,car)
	if pilot.request!=m.dest or pilot.pending or pilot.parked or pilot.cursor>=pilot.path.size(): return path
	path.append(car.p)
	path.append_array(pilot.path.slice(pilot.cursor))
	return path

func map_click(pos:Vector2)->bool:
	if not MAP_RECT.has_point(pos): return false
	var teleport=a.held(KEY_SHIFT) and a.running!=""
	if not teleport:
		if a.held(KEY_CTRL):
			var i:=map_member_at(pos,false)
			if i>=0:
				a.action("member",i)
				toast(a.sim.s.field.members[i].name+(" · 已选中" if i in a.chosen_crew else " · 取消选择"))
			else: toast("请点击成员的圆点")
			return true
		var down:=map_member_at(pos,true)
		if down>=0:
			a.sim.civilians.mark_casualty(a.sim,down)
			return true
	var point=map_world_at(pos)
	if maxf(absf(point.x),absf(point.y))<=MapLayout.LIMIT:
		a.sim.s.field.mark=point
		if teleport:
			a.Cases.place(a.sim,a.Cases.safe_spawn(a.sim,point,0.))
		else: toast("已设置目的地")
	return true
func area_map():
	if not is_same(map_world,d):
		map_world=d
		map_reset()
	bevel(MAP_RECT,Color("091521"))
	var chosen:=0
	var longest:=0.
	var held:=0
	var driving:=0
	map_routes.clear()
	for i:int in a.chosen_crew:
		if i<0 or i>=d.members.size() or d.members[i].hp<=0: continue
		chosen+=1
		var driver:bool=d.members[i].job==9
		var path:PackedVector2Array=map_driver_path(d.members[i]) if driver else w.civilians.paths.remaining(d.members[i])
		if path.size()<2:
			if w.civilians.paths.waiting(d.members[i]): held+=1
			continue
		if driver: driving+=1
		else:
			var length:=0.
			for j in range(1,path.size()): length+=path[j-1].distance_to(path[j])
			longest=maxf(longest,length)
		for j in path.size(): path[j]=map_project(path[j])
		map_routes.append([path,driver])
	var urgent:Dictionary={}
	for m:Dictionary in d.members:
		if m.hp<=0 and m.get("down_until",0.)>s.time and (urgent.is_empty() or m.down_until<urgent.down_until): urgent=m
	map_view.show()
	map_ink.queue_redraw()
	var names=["自己","补给","能量点","营地","基站","载具","传送门","标记"]
	for j in 8:
		var x=901+j%4*89
		var y=308+int(j/4)*25
		var c=[TEXT,GOLD,CORAL,Color("61b5ff"),ICE,SKY,a.Painter.PINK,Color("ff88dc")][j]
		if j==4: a.draw_arc(Vector2(x,y-5),4,0,TAU,16,c,1.6,true)
		else: circle(x,y-5,4,c)
		caption(x+11,y,names[j],14,SOFT)
	line(891,354,1247,354,EDGE)
	top_line(891,383,356,("三夜封锁  /  "+w.Front.phase(w) if w.front24 else "第 %d 天   /   "%w.day()+["晴朗","阴天","降雨"][d.weather]),"生存剩余 "+a.clock(ceil(w.max_time-s.time)))
	caption(892,418,"能量点  %d"%s.nests.size(),15,TEXT)
	if w.front24:
		var order=w.Front.next_order(s)
		right(1013,418,233,"金圈出击   "+a.clock(ceil(order[0]-s.time)) if not order.is_empty() else "无后续攻势",15,GOLD)
	else:
		right(1013,418,233,"下一次夜袭   "+(a.clock(maxf(0.,s.next_wave-s.time)) if not s.nests.is_empty() else "无"),15,SOFT)
	caption(892,450,"守门者  "+("存活" if s.boss.hp>0 else "重生中"),15,TEXT)
	right(1038,450,208,"传送门耐久  %d"%ceili(s.portal.hp),15,Color("e2a8ff"))
	if not urgent.is_empty():
		caption(892,491,"%s 倒地 · %d 秒内救治"%[urgent.name,ceili(urgent.down_until-s.time)],14,CORAL,true,210)
	elif held:
		caption(892,491,"%d 人受阻，正在寻找新路线"%held,14,GOLD,true,195)
	elif longest>1.:
		caption(892,491,"步行队员约 %d 秒后抵达"%ceili(longest/w.civilians.PACE),14,GOLD,true,195)
	elif driving:
		caption(892,491,"%d 辆车正在前往目的地"%driving,14,SKY,true,195)
	else:
		caption(892,491,"点击标记 · "+key(KEY_SHIFT)+" + 点击传送" if a.running!="" else "点击标记 · "+key(KEY_CTRL)+" + 点击选人",14,ICE,false,195)
	if d.mark!=null: right(1076,491,169,"距离  %d"%roundi(s.player.distance_to(d.mark)),14,SOFT)
	press(891,506,169,39,"已选 %d 人"%chosen if chosen else "选择成员","pin_crew",0,false,true,33,GOLD,"选择成员，点击倒地成员可定位")
	press(1069,506,178,39,"前往标记","dispatch_crew",0,false,chosen>0 and d.mark!=null,35,ICE,"金线表示步行路线，蓝线表示代驾路线")
	press(891,559,169,47,"清除标记","clear_pin",0,false,d.mark!=null,55,ICE)
	press(1069,559,178,47,"F8  城区通信","city",0,false,true,37)


func atlas_label(x:int,y:int,t:String,col:Color,sz:=13):
	var width:float=ceilf(a.font.get_string_size(t,0,-1,sz).x)
	map_ink.draw_rect(Rect2(x-5,y-sz-3,width+10,sz+8),Color("071622de"))
	map_ink.draw_string(a.font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func draw_atlas():
	if not map_view.visible or a.page!="map" or not is_same(a.sim.s.field,map_world): return
	a.map_draw(map_origin,map_k,false,map_ink)
	for site in d.stations:
		if site.state<0: continue
		map_ink.draw_arc(map_project(site.p),6.,0.,TAU,24,ICE if site.state else LOW,1.7,true)
	for car in d.cars:
		if car.hp>0: a.mark(map_project(car.p),2. if map_zoom==0 else 3.,Color("70b9ed") if map_routes.is_empty() else Color("678eaa"),map_ink)
	# Draw roads and idle cars below routes. Dark edging separates intersections,
	# followed by the selected members, the marker and any downed crew.
	for route in map_routes:
		var path:PackedVector2Array=route[0]
		var tint:=Color("64ceff") if route[1] else Color("ffcf52")
		map_ink.draw_polyline(path,Color("07141f"),5.4,true)
		map_ink.draw_polyline(path,tint,2.6,true)
		for j in range(1,path.size()):
			if path[j].distance_squared_to(path[j-1])<30.*30.: continue
			var tip:=path[j-1].lerp(path[j],.55)
			var back:=path[j].direction_to(path[j-1])
			map_ink.draw_polyline(PackedVector2Array([tip+back.rotated(.67)*6.,tip,tip+back.rotated(-.67)*6.]),tint,2.,true)
		a.mark(path[-1],3.,tint,map_ink)
	a.mark(map_project(s.player),3.5,TEXT,map_ink)
	for i in d.members.size():
		var m:Dictionary=d.members[i]
		if m.hp<=0: continue
		var pt:=map_project(m.p)
		var selected:bool=i in a.chosen_crew
		a.mark(pt,3.5 if selected else 2.5,ICE,map_ink)
		if selected:
			map_ink.draw_arc(pt,6.3,0.,TAU,24,Color("091521"),3.8,true)
			map_ink.draw_arc(pt,6.3,0.,TAU,24,GOLD,1.85,true)
	if d.mark!=null:
		var p:=map_project(d.mark)
		a.mark(p,4.,Color("ff88dc"),map_ink)
		map_ink.draw_arc(p,8.,0.,TAU,24,Color("ff88dc"),1.7,true)
	for m:Dictionary in d.members:
		if m.hp<=0 and m.get("down_until",0.)>s.time:
			var pt:=map_project(m.p)
			map_ink.draw_circle(pt,7.,Color("091521"))
			map_ink.draw_line(pt-Vector2(5,0),pt+Vector2(5,0),CORAL,3.)
			map_ink.draw_line(pt-Vector2(0,5),pt+Vector2(0,5),CORAL,3.)
	if w.party:preload("res://coop/team_ink.gd").atlas(self,w.party)
	var hover:bool=MAP_RECT.has_point(cur)
	var at:=map_world_at(cur)
	var valid:bool=hover and maxf(absf(at.x),absf(at.y))<=MapLayout.LIMIT
	if valid:
		map_ink.draw_arc(cur,7,0,TAU,16,GOLD,1.7,true)
		atlas_label(902,104,"信号 %d%%"%roundi(f.signal_at(at)*100.),ICE)
		var down:=-1 if a.held(KEY_CTRL) else map_member_at(cur,true)
		var live:=map_member_at(cur,false)
		if down>=0:
			atlas_label(902,272,d.members[down].name.left(8)+" · 点击定位救治",CORAL)
		elif live>=0:
			atlas_label(902,272,d.members[live].name.left(8)+" · "+key(KEY_CTRL)+" + 点击"+("取消" if live in a.chosen_crew else "选中"),GOLD)
		else:
			var location=w.city.desc(at).left(14)
			if w.front24:
				var nearest=11.
				for n in s.nests:
					var dist=map_project(n.p).distance_to(cur)
					if dist<nearest:
						nearest=dist
						location=n.title+"裂隙  /  "+n.zone+"  /  耐久 "+str(ceili(n.hp))
				if map_project(w.gate).distance_to(cur)<nearest: location="空港传送门  /  摧毁即获胜"
			atlas_label(902,272,location,GOLD)
		atlas_label(1157,272,"距离 %d"%roundi(at.distance_to(s.player)),SOFT)
	else:
		var tip:="滚轮缩放   右键拖动   中键复位"
		if not map_routes.is_empty():
			tip="金线 步行    蓝线 驾车    滚轮缩放" if map_zoom==0 else "右键拖动    中键复位"
		atlas_label(902,272,tip,SOFT,12)
	atlas_label(1193,104,"× "+str(MAP_ZOOMS[map_zoom]),TEXT,12)
