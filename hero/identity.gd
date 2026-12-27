extends RefCounted
const Roster=preload("res://hero/roster.gd")
const Sheet=preload("res://hero/agents/weapon_sheet.png")
const EYES=[Vector2(.53,.238),Vector2(.485,.194),Vector2(.512,.218),Vector2(.51,.205),Vector2(.50,.222),Vector2(.49,.249)]
static func icon(canvas,id:String,stage:int,r:Rect2,tint:=Color.WHITE):
	var row:int=Roster.IDS.find(id)
	if row<0:return
	var dim:=Vector2(312,144)*minf(r.size.x/312.,r.size.y/144.)
	canvas.draw_texture_rect_region(Sheet,Rect2(r.get_center()-.5*dim,dim),Rect2(312*stage,144*row,312,144),tint)

static func portrait(canvas,texture:Texture2D,idx:int,r:Rect2,crop:=false,tint:=Color.WHITE):
	var dim:=texture.get_size()
	var s:=maxf(r.size.x/dim.x,r.size.y/dim.y)
	if crop:s*=1.71
	var uv:=r.size/s
	var p:Vector2=dim*(EYES[idx] if crop else Vector2(.5,.24))-uv*.5
	if not crop:p.y=0.
	p=p.clamp(Vector2.ZERO,(dim-uv).max(Vector2.ZERO))
	canvas.draw_texture_rect_region(texture,r,Rect2(p,uv),tint)

static func star(canvas,at:Vector2,radius:float,tint:Color):
	var p:=PackedVector2Array()
	for j in 8:p.append(at+Vector2.UP.rotated(PI*.25*j)*radius*(1. if j%2==0 else .32))
	canvas.draw_colored_polygon(p,tint)

