extends SceneTree
const World=preload("res://world.gd")
const Rack=preload("res://hero/armory.gd")
const Display=preload("res://hero/display.gd")
const Mounts=preload("res://hero/attachments.gd")
var checks:=0
var errors:=0
func expect(ok:bool,desc:String):
	checks+=1
	if not ok:
		if errors<10:push_error(desc)
		errors+=1
func _initialize():call_deferred("run")
func run():
	var w=World.new()
	w.start(715,[0,1,2],[600,0,0,0])
	w.field.arm()
	w.s.field.free=true
	var rig=load("res://hero/rig.gd").new()
	root.add_child(rig)
	var stage=Display.new()
	root.add_child(stage)
	for key in Rack.keys():
		var i:int=w.cfg.index.weapons[key]
		expect(w.field.equip(i),key+" equip")
		stage.show_weapon(w,i)
		var m=stage.mounts
		var mag=stage.parts.magazine
		var body=stage.parts.weapon
		var original=Rack.get_model(key)
		var base:Vector3=original.Muzzle
		rig.update_character(w)
		expect(rig.weapon.key==key and rig.weapon.Muzzle==base,key+" clean rig")
		expect(not is_same(rig.weapon,original),key+" per-character data")
		expect(stage.info.Muzzle==original.Muzzle,key+" clean")
		if not w.field.is_firearm(i):continue
		for j in w.cfg.scopes.size():
			var name:String=w.cfg.scopes[j].id
			expect(w.field.fit_scope(j),key+" "+name)
			stage.show_weapon(w,i)
			if j>0:
				expect(m.pool.sight.visible and m.pool.sight.mesh==Mounts.meshes["opt_"+name],key+" "+name+" mesh")
				expect(not body.get_node("FactoryTop").visible,key+" hidden factory")
		w.field.fit_scope(0)
		stage.show_weapon(w,i)
		expect(not m.pool.sight.visible and body.get_node("FactoryTop").visible==(original.FactoryTop!=null),key+" restore top")
		for j in w.cfg.mods.size():
			var name:String=w.cfg.mods[j].id
			if name=="sight":continue
			expect(w.field.modify(j+1),key+" add "+name)
			stage.show_weapon(w,i)
			rig.update_character(w)
			expect(rig.weapon.Muzzle==stage.info.Muzzle and rig.weapon.Support==stage.info.Support,key+" preview match")
			expect(rig.pieces.magazine.mesh==mag.mesh and rig.pieces.magazine.scale==mag.scale,key+" in-hand feed")
			expect(rig.muzzle.is_finite() and original.Muzzle==base,key+" cached socket is immutable")
			var seen:bool=mag.mesh==Mounts.meshes[name]
			for obj in m.pool.values():
				if obj.visible and obj.mesh==Mounts.meshes[name]:seen=true
			expect(seen,key+" mesh "+name)
			expect(stage.info.bounds.is_finite(),key+" finite")
			if name in Mounts.MUZZLE:
				expect(stage.info.Muzzle.z>original.Muzzle.z,key+" nose")
			if name in Mounts.FEED:
				expect(mag.mesh!=original.magazine and stage.info.feed!="shell",key+" replacement")
			expect(w.field.modify(j+1),key+" remove "+name)
			stage.show_weapon(w,i)
			expect(mag.mesh==original.magazine and mag.scale==Vector3.ONE and stage.info.Muzzle==original.Muzzle,key+" restore "+name)
			for obj in m.pool.values():expect(not obj.visible,key+" cleared "+name)
		for name in ["suppressor","brake","drum","grip","laser","stock","cooler","power","mag"]:
			w.field.modify(w.cfg.index.mods[name]+1)
		w.field.fit_scope(3)
		stage.show_weapon(w,i)
		expect(m.pool.muzzle.visible and not m.pool.suppressor.visible and stage.info.Muzzle.z>original.Muzzle.z,key+" muzzle swap")
		expect(mag.mesh==original.magazine and mag.scale.y>1. and m.pool.extension.visible if original.feed!="shell" else m.pool.reservoir.visible,key+" drum to extension")
		w.field.modify(w.cfg.index.mods.shortmag+1)
		stage.show_weapon(w,i)
		expect(mag.mesh==Mounts.meshes.shortmag,key+" swap")
		rig.update_character(w)
		expect(rig.pieces.magazine.mesh==Mounts.meshes.shortmag,key+" rig swap")
		expect(rig.attachments.pool.sight.visible and not rig.pieces.weapon.get_node("FactoryTop").visible,key+" rig scope")
		expect(rig.attachments.pool.under.visible and not rig.pieces.weapon.get_node("FactoryRest").visible,key+" rig rest")
		expect(not rig.attachments.pool.extension.visible,key+" rig extension removed")
		w.field.modify(w.cfg.index.mods.suppressor+1)
		for j in 8:
			w.s.face=j*TAU/8
			rig.update_character(w)
			var socket:Transform3D=rig.poses[rig.ids.weapon]
			var expected:Vector2=rig.camera.unproject_position(socket*rig.weapon.Muzzle)-rig.foot
			expect(expected.distance_to(rig.muzzle)<.001,key+" muzzle projection")
			expect(original.Muzzle==base and rig.weapon.Muzzle.z>base.z,key+" no shared changes")
	print("PARTS54 meshes=",Mounts.meshes.size()," checks=",checks," errors=",errors)
	quit(1 if errors else 0)
