extends RefCounted
## Local art coordinates are shared by the live sprite, bench and two slot cards.
## Draw layers separately so reload and recoil never rescale the actor.
const ATLAS=preload("res://sprites/arsenal.svg")
const LAYERS=[preload("res://sprites/studio/weapons.svg"),preload("res://sprites/studio/actions.svg"),preload("res://sprites/studio/magazines.svg")]
const FLAME=preload("res://sprites/bursts.png")
const CELL=Vector2(480,176)
const GRIP=[Vector2(119,77),Vector2(133,78),Vector2(136,77),Vector2(133,75),Vector2(135,76),Vector2(133,75),Vector2(146,87),Vector2(133,82),Vector2(129,79)]
const NOSE=[Vector2(233,68),Vector2(275,75),Vector2(390,69),Vector2(368,71),Vector2(453,71),Vector2(383,71),Vector2(160,55),Vector2(347,71),Vector2(386,48)]
const CENTER=[Vector2(162,95),Vector2(153,101),Vector2(204,91),Vector2(194,98),Vector2(234,77),Vector2(200,85),Vector2(148,79),Vector2(234,74),Vector2(233,73)]
const WIDTH=[150.,250.,380.,350.,444.,370.,113.,441.,306.]
const HEIGHT=[107.,126.,83.,122.,138.,146.,145.,119.,63.]
# Projected length on an unforeshortened side view. Screen height of the
# standing character is 124 px. Only world art uses this scale, never UI icons.
const STATURE=124.
const LENGTH_RATIO=[.15,.29,.48,.445,.59,.55,.085,.61,.255]
static func held_scale(i:int)->float:
	return STATURE*LENGTH_RATIO[i]/WIDTH[i]
const COLOR=[Color("65e1eb"),Color("ffb531"),Color("f47143"),Color("4ce5c8"),Color("caadff"),Color("d9d77a"),Color("badb65"),Color("fe8254"),Color("f0f3ec")]
const AMMO=[Color("ffda7a"),Color("67deff"),Color("ff7145")]
const CALIBER=["手枪弹","冲锋枪弹","霰弹","步枪弹","狙击弹","机枪弹","破片手雷","火箭弹","短刃"]
const SHORT=["滑套回弹","短促连射","扇面散射","点射回稳","拉栓抛壳","弹链供弹","抛物线投掷","尾焰推进","挥砍"]
const SKILL=["双击","超频","震荡","贯穿","致命狙击","压制","集束","重爆","旋斩"]
const EXPLAIN=["单发打出双倍伤害","缩短连射间隔","提高散射弹丸伤害","额外穿透两个目标","狙击伤害翻倍","提升持续射速","爆炸伤害翻倍","提高火箭爆炸伤害","扩大挥砍距离并群攻"]
const SPEED=[2400.,2950.,2200.,3760.,5600.,3210.]
const KICK=[.31,.069,.235,.115,.155,.09,0.,.185,.0]
const PULL=[3.1,2.65,7.2,4.35,8.,5.3,0.,7.5,0.]
const RETURN=[.19,.072,.40,.137,.55,.18,.0,.51,.0]
const DELAY=[.026,.018,.041,.021,.036,.025,0.,.042,.0]
const FLASH_SEC=[.075,.047,.126,.067,.115,.092]
const FLASH_LEN=[31.,38.,72.,58.,94.,66.]
const FX_CELL=[Rect2(72,10,295,244),Rect2(523,81,406,143),Rect2(1048,1,453,284),Rect2(35,310,422,301),Rect2(509,283,497,352),Rect2(1024,301,510,317),Rect2(39,638,421,352),Rect2(528,644,405,340),Rect2(1026,639,466,351)]
const FX_BASE=[Vector2(183,144),Vector2(576,153),Vector2(1086,156),Vector2(111,462),Vector2(539,466),Vector2(1065,469),Vector2(239,814),Vector2(731,817),Vector2(1248,809)]

static func pulse(t:float,peak:float,end:float)->float:
	if t<0. or t>=end or peak==0.: return 0.
	if t<peak: return sin(t/peak*PI*.5)
	return 1.-smoothstep(peak,end,t)
static func recoil(i:int,t:float)->float:
	return pulse(t,DELAY[i],RETURN[i])
static func cycle(i:int,t:float)->Vector2:
	match i:
		0: return Vector2(-30*pulse(t,.035,.13),0)
		1: return Vector2(-13*pulse(t,.024,.07),0)
		2: return Vector2(-45*pulse(t-.16,.135,.38),0)
		3: return Vector2(-17*pulse(t,.032,.11),0)
		4: return Vector2(-43*pulse(t-.26,.215,.56),-13*pulse(t-.21,.09,.56))
		5: return Vector2(-13*pulse(t,.037,.18),-7*pulse(t,.097,.18))
	return Vector2.ZERO

static func layer(canvas:CanvasItem,i:int,k:int,delta:Vector2=Vector2.ZERO,tint:Color=Color.WHITE,skin:Variant=-1):
	if skin is Array:
		if skin[k]!=null: canvas.draw_texture_rect(skin[k],Rect2(delta,CELL),false,tint)
		return
	if skin>=0:
		var tex:Texture2D=LAYERS[k]
		var cols=int(tex.get_width()/CELL.x)
		var start=Vector2(skin%cols,int(skin/cols))*CELL
		canvas.draw_texture_rect_region(tex,Rect2(delta,CELL),Rect2(start,CELL),tint)
		return
	var uv=Vector2(i%3,int(i/3)+k*3)*CELL
	canvas.draw_texture_rect_region(ATLAS,Rect2(delta,CELL),Rect2(uv,CELL),tint)
static func draw(canvas:CanvasItem,i:int,pose:Transform2D,age:float=9.,reload_amount:float=0.,loaded:=true,tint:=Color.WHITE,skin:Variant=-1):
	canvas.draw_set_transform_matrix(pose)
	var rack=cycle(i,age)
	var move_mag=Vector2(2.,65.)*sin(reload_amount*PI)
	if i==2: rack.x-=23*maxf(0.,sin(reload_amount*TAU*3.))
	if i in [0,1,3,4]: rack.x-=19*pulse(reload_amount-.7,.1,.26)
	if i not in [2,6,7,8]: layer(canvas,i,2,move_mag,tint,skin)
	layer(canvas,i,0,Vector2.ZERO,tint,skin)
	if i<6: layer(canvas,i,1,rack,tint,skin)
	if i==7 and (loaded or (reload_amount>0 and reload_amount<.55)):
		layer(canvas,i,2,Vector2(8,-42.)*smoothstep(.1,.55,reload_amount) if reload_amount>0 else Vector2.ZERO,tint)
	canvas.draw_set_transform(Vector2.ZERO)
static func icon(canvas:CanvasItem,i:int,rect:Rect2,tint:=Color.WHITE,age:=9.,reload_amount:=0.,skin:Variant=-1):
	if i<0 or i>8: return
	var zoom=minf(rect.size.x/WIDTH[i],rect.size.y/HEIGHT[i])
	var kick=recoil(i,age)
	var center=rect.get_center()+Vector2(-PULL[i]*kick,-2.*kick)
	var pose=Transform2D(-KICK[i]*kick*.45,center).scaled_local(Vector2.ONE*zoom).translated_local(-CENTER[i])
	draw(canvas,i,pose,age,reload_amount,true,tint,skin)
static func burst(canvas:CanvasItem,idx:int,p:Vector2,angle:float,length:float,color:Color,yscale:=1.):
	var src=FX_CELL[idx]
	var scale=length/src.size.x
	var size=Vector2(scale,scale*yscale)
	canvas.draw_set_transform(p,angle,size)
	canvas.draw_texture_rect_region(FLAME,Rect2(src.position-FX_BASE[idx],src.size),src,color)
	canvas.draw_set_transform(Vector2.ZERO)
