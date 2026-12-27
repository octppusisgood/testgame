extends SceneTree
const Game=preload("res://world.gd")
const Cases=preload("res://cases.gd")
const Round=preload("res://camp/ordnance.gd")
const Upgrade=preload("res://camp/imprint.gd")
var errors:=0
var total:=0
var received:=[]
func check(value:bool,label:String):
	total+=1
	if value:return
	if errors<10:push_error(label)
	errors+=1
func _initialize():
	var w=Game.new()
	w.start(2043,[0,1,2],[0,0,0,0])
	Cases.camp(w)
	var s=w.s
	var f=w.field
	s.tick=1
	s.player=w.core().p
	s.field.forced_signal=1.
	s.field.stations[0].state=1
	s.field.stations[0].p=s.player
	s.field.shells=90
	s.field.endless=false
	var mortar=Cases.structure(w,5,Vector2(-190,95))
	var cannon=Cases.structure(w,22,Vector2(-85,190))
	var reserve=Cases.structure(w,5,Vector2(-195,170))
	var goal=s.player+Vector2(277,253)
	w.shell_burst.connect(func(b):received.append(b))
	for id in [5,22]:
		var site=mortar if id==5 else cannon
		for lv in 6:
			for phase in (5 if lv>=3 else 1):
				site.up=lv
				site.imprint=Upgrade.Rules.rules.thresholds[phase]
				s.field.support_cd=0.
				f.power_grid(0.)
				var shells=s.field.shells
				check(f.support(0 if id==5 else 1,goal),"call")
				check(s.field.shells==shells-1 and s.field.blasts.size()==1,"one charge")
				check(not f.support(0,goal) and s.field.shells==shells-1,"locked out")
				var b=s.field.blasts.back()
				check(b.battery==id and b.origin==site.p and b.level==lv and b.phase==phase,"snapshot")
				check(is_equal_approx(b.damage,(148. if id==5 else 220.)*Upgrade.factor(phase)),"damage")
				var old:=received.size()
				site.imprint=0
				site.up=0
				f.field_step(.001)
				check(received.size()==old and b.left>1.99,"not early")
				b.left=.005
				f.field_step(.01)
				check(received.size()==old+1 and s.field.blasts.is_empty(),"exactly once")
				check(received.back().phase==phase and received.back().level==lv and received.back().p==goal,"impact stability")
				for frame in 32:
					var dir=Round.Salvo.forward(frame)
					for tip in Round.Salvo.Ports.OUTLETS[id][lv]:
						var port:Vector2=Round.Salvo.project(tip,dir)*48.
						var fan:=Vector2(6,4)
						check(Round.trajectory(port,goal,dir,160.,fan,0.)==port and Round.trajectory(port,goal,dir,160.,fan,1.).is_equal_approx(goal),"exact endpoints")
	reserve.up=3
	reserve.imprint=1800
	mortar.up=5
	mortar.imprint=60
	f.power_grid(0.)
	s.field.support_cd=0.
	check(f.support(0,goal) and s.field.blasts[0].origin==reserve.p,"strongest phase wins")
	var saved=w.snapshot()
	w.restore(saved)
	check(w.s.field.blasts.size()==1 and w.s.field.blasts[0].level==3 and w.s.field.blasts[0].phase==4,"restore")
	print("ORDNANCE checks=",total," impacts=",received.size()," errors=",errors)
	quit(1 if errors else 0)

