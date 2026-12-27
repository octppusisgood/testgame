extends RefCounted
## Local widgets only choose an intent. All economic and combat changes have to
## pass through the ordered field step, even on the machine hosting the game.
const Orders=preload("res://coop/orders.gd")
const SAFE_UI=["compact","dock_open","toggle_map","build_tab","scroll_by","plan","camp_plan","maint","pin_crew","to_skills","back_map","tab","stock_only","stock_group","recipe_material","recipe_filter","sector","void_preview","all","upgrade_toggle","member","recipe_page","qty","play","city","mut","arms","crew","garage","industry","build","house","pack","camp","map","skill","place","extract","plus","minus","items_page"]

static func send(a,key:String,n:=0,aux:=0,at:=Vector2.ZERO,ids:=[]):
	if a.sim.party.alive(a.link.party_id):
		a.link.queue(Orders.request(key,n,aux,at,ids))

static func keypress(a,code:int)->bool:
	var k:=code
	if k==KEY_O and k not in a.binds.values():send(a,"seal");return true
	var hot:=0
	for v in a.HOT:
		if a.binds.get(str(v),v)==k:hot=v;break
	if hot==0 and k in a.HOT:return true
	if hot!=0:k=hot
	var w=a.sim
	var d=w.s.field
	match k:
		KEY_E:
			var box:Dictionary=w.nearest()
			if d.inside>=0 or (box.is_empty() and w.field.nearby_house()>=0):a.toggle_overlay("house")
			elif box.is_empty() and w.field.nearest_car()>=0:a.toggle_overlay("garage")
			else:send(a,"interact",0,box.get("id",-1))
		KEY_H:
			var p:Vector2=a.field_ui.pointer()
			var ray:Vector2=d.aim if a.field_ui.over(p) else p-Vector2(640,390)+w.look
			send(a,"grenade",0,0,w.s.player+w.ground_at(ray))
		KEY_3:send(a,"holster");a.hold_fire=true
		KEY_4:send(a,"pull")
		KEY_5:send(a,"duty")
		KEY_6:send(a,"light")
		KEY_7:
			var p:Vector2=a.field_ui.pointer()
			var ray:Vector2=d.aim if a.field_ui.over(p) else p-Vector2(640,390)+w.look
			send(a,"lure",0,0,w.s.player+w.ground_at(ray))
		KEY_Z:send(a,"skill_now")
		KEY_V:send(a,"car",0,d.riding if d.riding>=0 else w.field.nearest_car())
		KEY_Q:
			if a.page=="arms":a.action("arm_slot",(a.edit_slot+1)%d.slots.size())
			else:send(a,"switch")
		KEY_Y:send(a,"ammo_type")
		KEY_ALT:send(a,"dash",0,0,w.ground(a.controls().move))
		KEY_1:send(a,"use",3)
		KEY_2:send(a,"use",2)
		KEY_P:a.team_panel(true)
		KEY_G:a.field_ui.toast("联机战场按统一速度推进")
		_:return false
	return true

static func field_click(a,pos:Vector2)->bool:
	var w=a.sim
	var at:Vector2=w.s.player+w.ground_at(pos-Vector2(640,390)+w.look)
	if a.target_cmd!="":
		if a.target_cmd=="order":send(a,"dispatch",0,0,at,a.chosen_crew)
		else:send(a,"support",int(a.target_cmd),0,at)
		a.target_cmd=""
	elif a.view.placing>=0:
		var i:int=a.view.placing
		var footprint:Dictionary=w.placement(i,at)
		if footprint.why!="":a.field_ui.toast(footprint.why)
		else:
			send(a,"build",i,0,at)
			if not a.held(KEY_SHIFT) and w.cfg.builds[i][0] not in ["wall","spikes"]:a.view.placing=-1
	else:return false
	a.hold_fire=true
	return true

static func action(a,key:String,n:int)->bool:
	if key in SAFE_UI:return false
	var w=a.sim
	var s=w.s
	var d=s.field
	var f=w.field
	var ui=a.field_ui
	match key:
		"select_site":
			send(a,"ping",0,0,d.stations[n].p)
			a.change("map")
		"radio":
			if ui.messages.has(n) and ui.messages[n].p!=null:
				send(a,"ping",0,0,ui.messages[n].p)
				a.change("map")
		"pin_casualty":
			var before=d.mark
			if w.civilians.mark_casualty(w,n):
				send(a,"ping",0,0,d.mark)
				d.mark=before
				a.go("map")
		"dispatch_crew":
			if d.mark!=null and not a.chosen_crew.is_empty():send(a,"dispatch",0,0,d.mark,a.chosen_crew)
		"operate":
			if n%3!=2 or ui.confirm("station"+str(n)):send(a,key,n)
		"engrave":send(a,key,a.tab*4+n)
		"slot_page":a.action("arm_slot",n*2)
		"arm_slot":
			a.void_preview=-1
			if n<0 or n>=d.slots.size():return true
			a.edit_slot=n
			a.slot_page=int(n/2)
			if d.slots[n]>=0:send(a,key,n)
			else:a.tab=0
		"assign","equip","arm_buy":
			a.void_preview=-1
			if n<0 or n>=w.cfg.guns.size():return true
			if n not in d.guns and not d.free and f.Production.grade(w.cfg,w.cfg.arm_inputs.get(n,{}))==2:
				if not ui.confirm("forge"+str(n)+"_"+str(a.edit_slot)):
					ui.toast("高阶制造 · 再点一次确认消耗指定材料")
					return true
			send(a,"forge",n,a.edit_slot)
		"ammo_type","skill_now":
			if a.edit_slot==d.active_slot:send(a,key)
		"recycle":
			if n>=0 and n<w.cfg.goods.size() and (w.cfg.goods[n].get("effect","")!="gear" or ui.confirm("recycle"+str(n))):send(a,key,n)
		"house_act":
			var id:int=f.nearby_house()
			if id!=ui.current_house or id<0:ui.toast("附近建筑已变化，请重新选择")
			elif n!=3 or ui.confirm("demolish"+str(id)):
				send(a,key,n,id)
				if n in [0,1,3,4]:a.change("play")
		"give_eq":
			if a.chosen_crew.size()!=1:ui.toast("选择一名成员后再操作")
			elif n!=3 or ui.confirm("release"+str(a.chosen_crew[0])):
				send(a,key,n,0,Vector2.ZERO,a.chosen_crew)
				if n==3:a.chosen_crew=[]
		"fortify","infuse","remove":
			if n>=0 and n<s.buildings.size():
				var id:int=s.buildings[n].id
				if key!="remove" or ui.confirm("remove"+str(id)):send(a,key,n,id)
		"job_act":
			if a.chosen_crew.is_empty():ui.toast("先选择成员")
			elif n==6:
				a.change("play")
				a.target_cmd="order"
			else:send(a,key,n,int(d.mark!=null),Vector2.ZERO if d.mark==null else d.mark,a.chosen_crew)
		"car":send(a,key,n,ui.current_car)
		"move_item":send(a,key,n,int(a.held(KEY_SHIFT)))
		"order_make":send(a,key,n,a.orders_qty)
		"skip_order":
			if ui.tickets.has(n) and n<d.orders.size() and is_same(d.orders[n],ui.tickets[n]):send(a,key,n,d.orders[n].ticket)
			else:ui.toast("订单已变化，请重新选择")
		"support":
			if n in [2,3]:send(a,key,n)
			else:a.change("play");a.target_cmd=str(n)
		"launch":send(a,key,0,0,Vector2.ZERO,a.cargo)
		"cancel":send(a,key);a.change("play")
		"pause":a.team_panel(true)
		_:
			if key in Orders.KNOWN:send(a,key,n)
	return true
