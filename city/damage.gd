extends RefCounted
## Visual damage is always derived from the authoritative structure HP.
## Ownership is a separate overlay: a captured building may also be burning.
const LABELS=["正常","轻度损坏","中度损坏","严重损坏","废墟","已占领"]
const COLORS=[Color("96dcd2"),Color("f6d988"),Color("ffa758"),Color("ff6857"),Color("958d89"),Color("62efcc")]
const SHEETS=[
	preload("res://sprites/city/heavy_civic.png"),
	preload("res://sprites/city/heavy_services.png"),
	preload("res://sprites/city/heavy_homes.png"),
	preload("res://sprites/city/heavy_cultural.png"),
	preload("res://sprites/city/heavy_special.png"),
	preload("res://sprites/city/heavy_shore.png")]
const DEBRIS=[
	preload("res://sprites/city/ruins_civic.png"),
	preload("res://sprites/city/ruins_services.png"),
	preload("res://sprites/city/ruins_homes.png"),
	preload("res://sprites/city/ruins_cultural.png"),
	preload("res://sprites/city/ruins_special.png"),
	preload("res://sprites/city/ruins_shore.png")]
const FACE=[
	[Rect2(23,55,580,564),Rect2(654,15,572,610),Rect2(23,642,576,590),Rect2(644,660,596,574)],
	[Rect2(27,51,572,550),Rect2(636,81,588,544),Rect2(17,656,610,540),Rect2(627,658,617,572)],
	[Rect2(31,15,578,604),Rect2(644,35,594,584),Rect2(11,628,616,620),Rect2(627,658,621,590)],
	[Rect2(23,27,582,600),Rect2(648,17,588,610),Rect2(13,627,606,605),Rect2(636,642,602,582)],
	[Rect2(11,33,604,570),Rect2(646,15,598,594),Rect2(29,628,580,616),Rect2(658,636,572,608)],
	[Rect2(73,7,482,618),Rect2(656,21,526,602),Rect2(7,644,620,598),Rect2(627,656,625,586)]]
const FLOOR=[
	[Rect2(13,207,592,326),Rect2(636,207,608,328),Rect2(11,826,596,340),Rect2(636,838,608,334)],
	[Rect2(11,221,606,348),Rect2(634,245,610,316),Rect2(11,834,610,340),Rect2(634,828,610,346)],
	[Rect2(17,219,590,304),Rect2(628,233,612,302),Rect2(15,814,592,358),Rect2(627,852,615,318)],
	[Rect2(13,191,602,330),Rect2(640,185,600,338),Rect2(11,798,604,352),Rect2(638,818,606,328)],
	[Rect2(13,201,606,348),Rect2(632,187,612,360),Rect2(9,822,612,330),Rect2(630,854,616,294)],
	[Rect2(7,341,592,256),Rect2(630,343,610,254),Rect2(5,926,608,264),Rect2(630,922,620,268)]]
# Architectural ID -> quadrant on the matching sheet.
const CELLS=[3,0,0,2,1,1,2,3,0,1,2,3,0,1,2,3,0,1,2,3,0,1,2,3]
const FRACTURE=preload("res://sprites/city/breaches.png")
const DEFENSE=preload("res://sprites/city/outpost.png")
const MARKS=[Rect2(37,10,551,541),Rect2(639,12,602,536),Rect2(4,558,608,687),Rect2(640,550,609,685)]
const KIT=[Rect2(27,9,600,610),Rect2(627,63,615,564),Rect2(7,642,620,596),Rect2(627,648,623,592)]
# Hot points on the structural collapse sprites, separate from light damage.
const HEAT=[Vector2(.28,.44),Vector2(.28,.42),Vector2(.17,.42),Vector2(.33,.44),
	Vector2(.25,.45),Vector2(.31,.39),Vector2(.31,.56),Vector2(.27,.41),
	Vector2(.28,.39),Vector2(.24,.45),Vector2(.26,.40),Vector2(.24,.39),
	Vector2(.27,.48),Vector2(.27,.36),Vector2(.27,.38),Vector2(.25,.4),
	Vector2(.31,.43),Vector2(.21,.28),Vector2(.27,.46),Vector2(.24,.5),
	Vector2(-.14,.34),Vector2(.21,.44),Vector2(.32,.48),Vector2(.22,.48)]

static func state(h:Dictionary)->int:
	if h.hp<=0: return 4
	var ratio:float=h.hp/float(h.get("max",1000.))
	if ratio>=.999999: return 0
	if ratio>.65: return 1
	if ratio>.30: return 2
	return 3

static func describe(h:Dictionary)->String:
	var i=state(h)
	if i==4: return LABELS[i]
	if h.get("claimed",false): return LABELS[5]+(" · "+LABELS[i] if i else "")
	return LABELS[i]

static func decal(v,index,pt:Vector2,w:float,flip:bool,alpha:float):
	var rect=MARKS[index]
	var ht=w/rect.size.aspect()
	v.sprite(FRACTURE,rect,pt+Vector2(0,ht*.5),ht,flip,Color(1.,1.,1.,alpha))

static func fire(v,p:Vector2,w:float,t:float,a:float):
	if a<.51: return
	v.ink.glow(v,p,w*(.13+.015*sin(t*13.)),Color(1.,.43,.105,.65*a))
	for i in 5:
		var time=fposmod(t*.57+i*.2,1.)
		var pos=p+Vector2(time*.081+sin(i*7+t*1.7)*.016,-time*.32)*w
		v.draw_circle(pos,w*(.015+time*.048),Color(.153,.155,.17,.41*a*(1.-time)),true,-1.,true)
		var ember=fposmod(t*1.42+i*.234,1.)
		v.draw_circle(p+Vector2(.031*cos(i+t*6.),-ember*.18)*w,maxf(.9,w*.005),Color(1.,.61,.16,(1.-ember)*a),true,-1.,true)

static func embers(v,art:int,foot:Vector2,w:float,ht:float,flip:bool,a:float):
	if a>.49: preload("res://city/breakage56.gd").blaze(v,foot+HEAT[art]*Vector2(-w if flip else w,-ht),w*.142,v.game.s.time+art)

static func claim(v,p:Vector2,w:float,flip:bool,a:float):
	var d=-1. if flip else 1.
	var flag=p+Vector2(-.32*d,.149)*w
	var shield=p+Vector2(.225*d,.202)*w
	v.sprite(DEFENSE,KIT[1],shield,w*.201,flip,Color(1.,1.,1.,a))
	v.sprite(DEFENSE,KIT[0],flag,w*.34,flip,Color(1.,1.,1.,a))
	v.ink.glow(v,flag+Vector2(0,-.075*w),.047*w,Color(.31,1.,.91,.75*a))

static func ruins(v,e,p:Vector2,sheet:int):
	var rect:Rect2=FLOOR[sheet][CELLS[e.art]]
	var width:float=e.width*1.05
	var ht:float=width/rect.size.aspect()
	var foot=p+Vector2(0,ht*.485)
	v.ellipse(p,width*.46,width*.207,Color("21263278"))
	v.sprite(DEBRIS[sheet],rect,foot,ht,e.flip)
	var elapsed=v.game.s.time-e.house.hit
	if elapsed>=0 and elapsed<1.2:
		for i in 14:
			var t=clampf(elapsed/1.2,0.,1.)
			var off=v.game.iso(Vector2.from_angle(i*2.4)*(.11+t*.36)*width)
			var q=p+off-Vector2(0,t*74.)
			v.draw_circle(q,(.022+t*.083)*width,Color(.72,.65,.58,.53*(1.-t)),true,-1.,true)

static func camp(v,e,p:Vector2,w:float,alpha:=1.):
	var level=state(e)
	if level==4:
		var id=2 if e.kind in ["core","wall","barricade","storage","lab","spikes"] else 3
		v.sprite(DEFENSE,KIT[id],p+Vector2(0,w*.18),w*.57,e.id%2==0)
		return
	if level==0: return
	var at=p-Vector2(.085,.231)*w
	decal(v,[0,0,2,3][level],at,w*[0.,.27,.38,.41][level],false,alpha)
	if level==3: fire(v,at,w,v.game.s.time,alpha)
