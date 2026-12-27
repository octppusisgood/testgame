extends RefCounted
const Growth=preload("res://camp/imprint.gd")
# Scripted training layout. No costs, saves or stage selectors leak into campaign play.
const PLOTS=[[0,-184,-58],[13,-366,-20],[12,-159,94],[4,128,-131],[7,330,-92],[11,-327,66],[17,-54,-144],[21,122,-23],[10,232,24],[6,424,133],[9,359,158],[9,298,127],[2,341,50],[8,429,4],[22,199,124],[1,-44,111],
	[5,78,104],[3,-493,49],[14,-633,56],[15,-765,36],[16,-557,-86],
	[18,-711,-97],[19,-503,180],[20,-656,180],[23,-861,202]]
static func reset_level(w,b:Dictionary):
	if not Growth.nearby(b,w.s.player) or b.has("source_house"):return
	b.max-=Growth.level(b)*Growth.HP_PER_LEVEL
	b.hp=b.max
	b.up=0
	w.field.power_grid(0.)

static func prepare(app):
	var w=app.sim
	var s=w.s
	s.player=Vector2(-465,-1470)
	w.crowd.units.clear()
	s.buildings.clear()
	s.boxes.clear()
	s.field.cars.clear()
	s.field.safe=true
	s.field.free=true
	s.field.pause_spawn=true
	s.field.fuel=320.
	s.field.energy=900.
	s.field.radius=1100.
	s.field.endless=true
	s.field.shells=90
	s.field.stations[0].p=s.player+w.ground(Vector2(436,-167))
	s.field.stations[0].state=1
	s.field.forced_signal=1.
	s.camp_level=4
	s.supply=500
	for j in PLOTS.size():
		var row=PLOTS[j]
		var p=s.player+w.ground(Vector2(row[1],row[2]))
		var b=app.Cases.structure(w,row[0],p-Vector2(-130,300))
		b.up=[5,4,2,3,1,0][j%6]
		b.max+=b.up*Growth.HP_PER_LEVEL
		b.hp=b.max
		if Growth.unlocked(b):b.imprint=Growth.Rules.rules.thresholds[(j+3)%5]
	w.field.power_grid(0.)
	app.field_ui.select_section(2)
	app.action("maint",1 if "--levels" in OS.get_cmdline_user_args() else 2)
	app.view.update_rig()
	app.field_ui.toast("独立训练   ·   升级可循环切换等级，3 级起可切换异化")
	print("VOID_CAMP ",s.buildings.size()," buildings")

