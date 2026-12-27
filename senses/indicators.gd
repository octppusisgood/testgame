extends Node2D
## World-space feedback. Alert glyphs follow a visible creature for less
## than a second. They never mark a hidden enemy through scenery.
const Rules=preload("res://senses/field.gd")
const Cover=preload("res://senses/cover.gd")
const Lens=preload("res://combat_ink.gd")
var view
var tick:=-1
var anchor:=Vector2.INF
var prior:=-1.
var shown:=0

func _process(_dt):
	if not is_visible_in_tree() or view.game==null or view.game.s.is_empty():return
	var w=view.game
	var offset:Vector2=w.screen(Vector2.ZERO)
	if w.s.tick==tick and offset==anchor and w.s.time==prior:return
	anchor=offset
	tick=w.s.tick
	prior=w.s.time
	queue_redraw()

func _draw():
	if not is_instance_valid(view) or view.game==null or not view.visible:return
	var w=view.game
	var s:Dictionary=w.s
	if not s.has("sensory"):return
	var f=w.senses
	var actor=f.player_by_id.get(w.active_player)
	if actor==null:return
	var t:float=s.time
	var darkness:float=1.-f.lights.daylight*.78
	if f.lights.night_mix>.0:
		for lens in view.district.lamps:
			var alpha:float=lens[2]*f.lights.night_mix
			Lens.glow(self,lens[1],18.,Color(1.,.86,.54,.34*alpha))
			draw_line(lens[1]-Vector2(7,-1.25),lens[1]+Vector2(7,-1.25),Color(1.,.93,.67,.74*alpha),2.,true)
	for person in f.people:
		if not person.torch:continue
		if person.id!=actor.id and not Cover.clear(person.p,actor.p,actor.shell):continue
		var at:Vector2=w.screen(person.p)
		var dir:Vector2=person.facing
		var dist:=Cover.ray(person.p,dir,150.,person.shell)
		var side:Vector2=w.iso(dir.orthogonal()*dist*.29)
		var grip:Vector2=at+w.iso(dir*16.)+Vector2.UP*(42.+(s.height*w.art_scale if person.id==actor.id else 0.))
		var end:Vector2=at+w.iso(dir*dist)
		if dist>29.:
			var pale:=Color(1.,.925,.72,.19*darkness)
			var out:=Color(1.,.93,.81,0.)
			draw_polygon(PackedVector2Array([grip,end+side,end-side]),PackedColorArray([pale,out,out]))
		Lens.glow(self,grip,16.,Color(1.,.92,.64,.65*darkness))
		draw_circle(grip,1.95,Color(1.,.99,.85,darkness),true,-1.,true)
	for b:Dictionary in s.sensory.stones:
		var u:float=clampf((t-b.time)/b.flight,0.,1.)
		var land:Vector2=w.screen(b.p)
		if u<1.:
			var at:Vector2=w.screen(b.from.lerp(b.p,u))-Vector2(0,(1.-u)*43.+65.*4.*u*(1.-u))
			var prev:float=maxf(0.,u-.052)
			var trail:Vector2=w.screen(b.from.lerp(b.p,prev))-Vector2(0,(1.-prev)*43.+65.*4.*prev*(1.-prev))
			draw_line(trail,at,Color("ffdeb591"),2.,true)
			draw_circle(at,4.,Color("112232"),true,-1.,true)
			draw_circle(at,2.7,Color("ffd896"),true,-1.,true)
		else:
			var age:float=t-b.time-b.flight
			draw_set_transform(land,0.,Vector2(1.,.5))
			for delay in [0.,.17,.34]:
				var k:float=(age-delay)/.54
				if k>0. and k<1.:draw_arc(Vector2.ZERO,6.+k*61.,0.,TAU,44,Color(.99,.82,.54,.82*(1.-k)),2.2,true)
			draw_set_transform(Vector2.ZERO)
	shown=0
	var used:Array[Vector2]=[]
	for i in range(f.notices.size()-1,-1,-1):
		if shown>=6:break
		var note:Array=f.notices[i]
		var u:Dictionary=note[4]
		if u.hp<=0. or u.mind!=note[2] or u.p.distance_squared_to(actor.p)>680.*680.:continue
		var age:float=t-note[0]
		if age<0. or age>=.9:continue
		if not Cover.clear(actor.p,u.p,actor.shell):continue
		var at:Vector2=w.screen(u.p)-Vector2(0,w.rift.HEIGHT[u.get("tier",0)]+17.+age*8.)
		var overlap:=false
		for prev in used:
			if prev.distance_squared_to(at)<1300.:overlap=true;break
		if overlap:continue
		used.append(at)
		shown+=1
		var col:=Color(Rules.COLORS[note[2]],smoothstep(0.,.075,age)*(1.-smoothstep(.53,.90,age)))
		var back:=Color(.035,.085,.132,.94*col.a)
		draw_circle(at,11.,back,true,-1.,true)
		draw_arc(at,10.,0,TAU,24,col,1.3,true)
		var text:="!" if note[2]==Rules.HUNT else ("?" if note[2]==Rules.SIGNAL else "…")
		draw_string(view.font,at+Vector2(-10.,4.7),text,HORIZONTAL_ALIGNMENT_CENTER,20,15,col)
