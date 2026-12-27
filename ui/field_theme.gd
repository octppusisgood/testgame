extends RefCounted
## Common canvas primitives for the live HUD. Layout is in 1280 × 720 canvas units.
const Art=preload("res://armament.gd")
const SUPPLIES=preload("res://sprites/studio/icons.svg")
const Icons=preload("res://sprites/field_icons.svg")
const Portrait=preload("res://sprites/jump.png")
const GOLD=Color("ffca51")
const ICE=Color("77ecd9")
const SKY=Color("80c5fd")
const CORAL=Color("ff8b70")
const TEXT=Color("f4f6ec")
const SOFT=Color("b6c9d1")
const LOW=Color("83969e")
const INK=Color("0c1722")
const GLASS=Color("0d1925f2")
const TILE=Color("1d3140")
const EDGE=Color("38505f")
const HOVER=Color("304c5c")
const SHADOW=Color("03091182")
const PANEL=Rect2(874,16,390,612)
const DOCK=Rect2(299,636,963,67)
const MINI_DOCK=Rect2(1105,655,157,48)
const TRAY=Rect2(18,541,1244,162)
const TRACK=Rect2(268,684,930,16)
const VISIBLE=9
const RAIL_X=891
const RAIL_W=356
const HOT_PAGES=["play","camp","build","pack","arms","skill","map","house","crew","garage","industry","pad","mut","city"]
const SHORT_TITLES={"pack":"随身背包","arms":"武器装备","skill":"能力强化","house":"建筑交互","crew":"成员指挥","garage":"车库与仓库","industry":"制造队列","pad":"投影撤离","map":"城区地图","mut":"回响铭刻","city":"城区通信","build":"建造","camp":"营地"}
const HUD_KEYS=[KEY_N,KEY_X,KEY_B,KEY_K,KEY_J,KEY_C,KEY_L,KEY_I,KEY_U,KEY_T]
const HUD_PAGES=["build","camp","pack","arms","crew","industry","garage","house","skill","pad"]
const HUD_ICONS=[30,31,28,29,33,16,32,36,34,38]
const HUD_LABELS=["建造","营地","背包","武器","成员","制造","仓库","建筑","能力","撤离"]
const PALETTE=[GOLD,ICE,SKY,Color("dbb7ff"),Color("ffc284"),Color("a0d7af")]
var host:WeakRef
var a:
	get: return host.get_ref()
var w
var s
var f
var d
var actor
var cur=Vector2.ZERO
var zones=[]
var pointer_override:Variant=null
var confirm_id=""
var confirm_time=0.
var tooltip=""
var tip_rect=Rect2()
var cached_keys={}
var collapsed=false
var offset=0
var scrolling=false
var grab=0.
var feedback=""
var feedback_left=0.
var tickets={}

func attach(owner):
	host=weakref(owner)
func pointer()->Vector2:
	return pointer_override if pointer_override!=null else a.get_local_mouse_position()
func key(code:int)->String:
	var id=int(a.binds.get(str(code),code))
	if not cached_keys.has(id): cached_keys[id]=OS.get_keycode_string(id)
	return cached_keys[id]
func bounds(x,y,wi,hi):
	return Rect2(x,y,wi,hi)
func box(x,y,wi,hi,col):
	if wi>0 and hi>0: a.draw_rect(Rect2(x,y,wi,hi),col)
func line(x1,y1,x2,y2,col,weight=1.):
	a.draw_line(Vector2(x1,y1),Vector2(x2,y2),col,weight,true)
func circle(x,y,r,c):
	a.draw_circle(Vector2(x,y),r,c,true,-1,true)
func caption(x,y,words,sz=15,col=TEXT,strong=false,wi=-1.,align=HORIZONTAL_ALIGNMENT_LEFT):
	var face=a.bold if strong else a.font
	var msg=str(words)
	if wi>0 and msg.length()*sz>wi:
		while sz>12 and face.get_string_size(msg,0,-1,sz).x>wi: sz-=1
		if face.get_string_size(msg,0,-1,sz).x>wi:
			while msg.length()>1 and face.get_string_size(msg+"…",0,-1,sz).x>wi: msg=msg.left(-1)
			msg+="…"
	a.draw_string(face,Vector2(roundf(x),roundf(y)),msg,align,wi,sz,col)
func center(x,y,wi,t,sz=15,col=TEXT,strong=false):
	caption(x,y,t,sz,col,strong,wi,HORIZONTAL_ALIGNMENT_CENTER)
func right(x,y,wi,t,sz=15,col=TEXT,strong=false):
	caption(x,y,t,sz,col,strong,wi,HORIZONTAL_ALIGNMENT_RIGHT)
func glyph(i,x,y,size,col=TEXT):
	if i<0: return
	a.draw_texture_rect_region(Icons,Rect2(roundf(x),roundf(y),size,size),Rect2(128*(i%8),128*int(i/8),128,128),col)
func content_icon(spec,x,y,size,col=TEXT):
	if spec.has("art_icon"):
		a.draw_texture_rect(spec.art_icon,Rect2(roundf(x),roundf(y),size,size),false)
		return
	var index=int(spec.get("sprite",-1))
	if index<0:
		glyph(int(spec.get("icon",28)),x,y,size,col)
		return
	var cols=int(SUPPLIES.get_width()/96.)
	a.draw_texture_rect_region(SUPPLIES,Rect2(roundf(x),roundf(y),size,size),Rect2(96*(index%cols),96*int(index/cols),96,96),Color.WHITE)
func art_button(x,y,wi,hi,spec,cmd,n,on,enabled,tip):
	var art=spec.has("sprite")
	press(x,y,wi,hi,"" if art else spec.name,cmd,n,on,enabled,-1,ICE,tip)
	if art:
		var side=24 if wi>=80 else 19
		content_icon(spec,x+4,y+(hi-side)/2.,side)
		center(x+side+4,y+hi*.5+5.,wi-side-7,spec.name,13,INK if on else (TEXT if enabled else LOW),on)
func bevel(r:Rect2,color:Color,cut=7.,outline=Color.TRANSPARENT):
	var x=r.position.x
	var y=r.position.y
	var x2=r.end.x
	var y2=r.end.y
	var pts=PackedVector2Array([Vector2(x+cut,y),Vector2(x2,y),Vector2(x2,y2-cut),Vector2(x2-cut,y2),Vector2(x,y2),Vector2(x,y+cut)])
	a.draw_colored_polygon(pts,color)
	if outline.a>0:
		pts.append(pts[0])
		a.draw_polyline(pts,outline,1.,true)
func plate(r:Rect2,frost=GLASS,cut=9.,accent=EDGE):
	bevel(Rect2(r.position+Vector2(1,4),r.size),SHADOW,cut)
	bevel(r,frost,cut,accent)
func meter(x,y,wi,h,progress,tint,segments=0):
	box(x,y,wi,h,EDGE)
	box(x,y,clampf(progress,.0,1.)*wi,h,tint)
	for n in range(1,segments): box(x+roundf(wi*n/float(segments)),y,1,h,Color("0b162282"))
func top_line(x,y,wi,words,extra="",hue=ICE):
	box(x,y-12,3,13,hue)
	caption(x+10,y,words,14,SOFT,true,wi*.60)
	right(x+wi*.54,y,wi*.46,extra,14,hue)
func register(r:Rect2,cmd:String,n=0,enabled=true,hint="")->bool:
	if enabled: a.buttons.append([r,cmd,n])
	var on=r.has_point(cur)
	if on and hint!="":
		tooltip=hint
		tip_rect=r
	return enabled and on
func press(x,y,wi,hi,t,cmd,n=0,on=false,enabled=true,pic=-1,accent=GOLD,hint=""):
	var r=Rect2(x,y,wi,hi)
	var hover=register(r,cmd,n,enabled,hint)
	var fg=INK if on else (accent if hover else TEXT)
	var bg=accent if on else (HOVER if hover else TILE)
	if not enabled: fg=LOW;bg=Color("152633")
	elif on and hover: bg=accent.lightened(.17)
	bevel(r,bg,5,accent if hover else (Color("345060") if enabled and not on else Color.TRANSPARENT))
	if pic>=0:
		var size=mini(23,hi-9)
		if str(t)=="":
			glyph(pic,x+(wi-size)/2.,y+(hi-size)/2.,size,fg)
			return
		glyph(pic,x+8,y+(hi-size)/2.,size,fg if on or not enabled else accent)
		center(x+9+size,y+hi*.5+5.,wi-17-size,t,15,fg,on)
	else: center(x+4,y+hi*.5+5.,wi-8,t,15,fg,on)
func tab_row(y,names,ix=-1):
	var wi=floori((RAIL_W+5.)/names.size())
	for j in names.size(): press(RAIL_X+j*wi,y,wi-5,34,names[j],"tab",j,j==(a.tab if ix<0 else ix))
func page_nav(y,count,per_page):
	var pages=maxi(1,ceili(count/float(per_page)))
	a.sector_id=clampi(a.sector_id,0,pages-1)
	press(1110,y,37,30,"","sector",posmod(a.sector_id-1,pages),false,pages>1,48)
	center(1148,y+20,59,"%d / %d"%[a.sector_id+1,pages],14,SOFT)
	press(1209,y,37,30,"","sector",(a.sector_id+1)%pages,false,pages>1,49)
func keyboard_chip(x,y,label,wi=26,tint=SOFT):
	bevel(Rect2(x,y,wi,21),Color("0a151f"),3,Color("496273"))
	center(x+1,y+15,wi-2,label,13,tint,true)
func over(pos:Vector2)->bool:
	if scrolling: return true
	if a.page in ["build","camp"]:
		if TRAY.has_point(pos): return true
	elif a.page in HOT_PAGES:
		if a.page!="play" and PANEL.has_point(pos): return true
		if (MINI_DOCK if collapsed else DOCK).has_point(pos): return true
	if a.page in ["play","build","camp"] and Rect2(1036,16,226,170).has_point(pos): return true
	for r:Rect2 in zones:
		if r.has_point(pos): return true
	return false
func clear_motion():
	scrolling=false
	confirm_id=""
	confirm_time=0.
	tooltip=""
	feedback=""
	feedback_left=0.
	zones.clear()
	tickets.clear()
func prepare():
	w=a.sim
	s=w.s
	f=w.field
	d=s.field
	actor=w.actor()
	cur=pointer()
	a.buttons.clear()
	zones=[]
	tooltip=""
func tick(dt:float):
	confirm_time=maxf(0.,confirm_time-dt)
	feedback_left=maxf(0.,feedback_left-dt)
	if confirm_time<=0: confirm_id=""
	if feedback_left==0: feedback=""
func toast(message:String):
	feedback=message
	feedback_left=2.2
func confirm(id:String)->bool:
	if confirm_id==id and confirm_time>0:
		confirm_id=""
		return true
	confirm_id=id
	confirm_time=2.7
	return false
func hint_box():
	if tooltip=="" or scrolling: return
	var lines=tooltip.split("\n",false)
	var width=60.
	for words in lines: width=maxf(width,minf(456.,a.font.get_string_size(words,0,-1,14).x+30.))
	var height=35.+(lines.size()-1)*21.
	var x=clampf(tip_rect.get_center().x-width*.5,16.,1260.-width)
	var y=tip_rect.position.y-height-9.
	if y<8.: y=tip_rect.end.y+7.
	if PANEL.has_point(cur) and a.page not in ["play","build","camp"]:
		x=PANEL.position.x-width-8
		y=clampf(cur.y-20.,70.,575.)
	if a.page in ["build","camp"] and TRAY.has_point(cur): y=TRAY.position.y-height-9.
	y=clampf(y,9.,710.-height)
	bevel(Rect2(x,y,width,height),Color("081620fa"),6,EDGE)
	for i in lines.size():
		center(x+7,y+23+i*21,width-14,lines[i],14,TEXT if i==0 else ICE)
