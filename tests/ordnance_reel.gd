extends "res://tests/salvo_reel.gd"
const Round=preload("res://camp/ordnance.gd")
const STEP:=96
func frame_count():return STEP*20
func keep_frame(j):return j%STEP in [26,69,74,80] and j/STEP in [0,3,5,9,15,19]
func redraw():
	var v=board
	var w=app.sim
	var page:=cursor/STEP
	var level:=mini(5,page%10)
	var phase:=maxi(0,page%10-5)
	var local:=cursor%STEP
	var id:=5 if page<10 else 22
	var kind:String=w.cfg.builds[id][0]
	var hue:=Round.tint(level,phase)
	var elapsed:float=(local-5)/30.
	var age:=elapsed-2.
	var k:float=Model.PPM*Model.Size.UNITS[id]*1.39
	var base:=Vector2(237,473)
	var target:=Vector2(917,493)
	var fact:=1.04
	var b:={"frame":0,"battery":id,"level":level,"phase":phase,"total":2.,"r":195. if id==5 else 285.}
	var obj:={"id":id,"kind":kind,"up":level,"imprint":Growth.Rules.rules.thresholds[phase]}
	w.s.time=2.+cursor/30.
	w.defense_shots[id]=[w.s.time-(elapsed if elapsed>=0 else 3.),Vector2.RIGHT,target-base]
	v.draw_rect(Rect2(0,0,1280,720),Color("0a1723"))
	v.draw_rect(Rect2(0,96,1280,535),Color("172e41"))
	for j in range(-10,22):
		var x:=j*85
		for s in [-1,1]:
			var a:=maxf(0,x-530)
			var z:=minf(1280,x+530)
			if z>a:v.draw_line(Vector2(a,364+(a-x)*.5*s),Vector2(z,364+(z-x)*.5*s),Color(.51,.757,.98,.073),1.,true)
	v.draw_rect(Rect2(36,23,7,50),hue)
	v.txt(Vector2(64,49),"位面入侵保卫战    /    "+w.cfg.builds[id][1],27,PALE)
	v.txt(Vector2(65,74),"支 援 火 力     /     弹 道 与 命 中",14,ICE)
	v.txt(Vector2(718,54),"初始" if level==0 else "%d 级"%level,27,hue)
	v.txt(Vector2(816,54),Names.STYLES[kind][level],24,PALE)
	v.txt(Vector2(1071,54),"常规形态" if phase==0 else Growth.Rules.LABEL[phase]+"异化",23,hue)
	v.draw_rect(Rect2(35,123,133,31),Color(hue,.143))
	v.txt(Vector2(47,146),"命 中" if age>=0. else "飞 行" if elapsed>=0. else "就 绪",19,hue)
	v.txt(Vector2(112,144),"%.2f"%maxf(0.,elapsed),15,PALE)
	if age<0:
		v.draw_set_transform(target,0.,Vector2(1.,.5))
		var radius:float=b.r*fact
		v.draw_arc(Vector2.ZERO,radius,0,TAU,96,Color(hue,.43),1.3,true)
		for j in range(4):
			v.draw_arc(Vector2.ZERO,radius*(.91+.024*cos(elapsed*7.)),j*PI/2.,j*PI/2.+.44,12,hue,3.,true)
		v.draw_set_transform(Vector2.ZERO)
		v.draw_line(target-Vector2.RIGHT*23,target+Vector2.RIGHT*23,hue,2.,true)
		v.draw_line(target-Vector2.DOWN*13,target+Vector2.DOWN*13,hue,2.,true)
		v.draw_circle(target,4.,PALE,true,-1.,true)
	Model.draw(v,id,base,Model.width(id)*1.39,Color.WHITE,obj,true)
	if elapsed>=0. and age<0.:Round.flight(v,b,base,target,k,elapsed,fact)
	if age>=0.:Round.detonate(v,target,b,age,fact)
	v.draw_rect(Rect2(0,639,1280,81),Color("0a1723"))
	v.draw_rect(Rect2(34,645,1211,3),Color("324657"))
	v.draw_rect(Rect2(34,645,1211.*clampf(elapsed/2.,0.,1.),3),hue)
	v.txt(Vector2(39,690),"弹体",16,ICE)
	v.txt(Vector2(103,691),Round.NAME[level],23,PALE)
	v.txt(Vector2(335,690),"命中",16,ICE)
	v.txt(Vector2(399,691),Round.BURST[level],23,PALE)
	v.txt(Vector2(916,690),"2 秒抵达    /    一次伤害结算",17,PALE)

