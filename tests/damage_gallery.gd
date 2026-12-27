extends SceneTree
## Offscreen catalogue of the production building drawer. An isolated World
## supplies registration, mirrored variants and per-building damage anchors.
const World=preload("res://world.gd")
const Ink=preload("res://city/ink.gd")
const Damage=preload("res://city/damage.gd")
const GROUPS=[
	["重点建筑",[2,5,20,23]],
	["公共服务",[2,5,10,12,14,17]],
	["商业与住宅",[0,1,3,8,9,11]],
	["交通与工业",[4,6,7,15,16,19]],
	["山海与休闲",[13,18,20,21,22,23]]]
const CAPTIONS=["正常","轻损","中损","重损","废墟","占领"]
const HP=[100,80,50,20,0,100]
const LEFT:=237.
const TOP:=178.
const CW:=312.
const RH:=277.
const WIDTH:=2150
const BOTTOM:=69.

class Exhibit extends "res://painter.gd":
	var entity:Dictionary
	var ready_to_save=false
	func _draw():
		# The origin stays in Ink's normal cull area. Each Node2D carries the
		# entire transformation, including the shadow, decals and team assets.
		district.init_for_frame(self)
		district.building(entity,Vector2.ZERO)
		ready_to_save=true

class Board extends Node2D:
	var normal:=SystemFont.new()
	var title:=SystemFont.new()
	var page:=0
	var size_px:Vector2i
	var names=[]
	const FORE=Color("edf6fa")
	const SUBTLE=Color("a3b9c9")
	const ACCENT=Color("6af2d5")
	func _ready():
		normal.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Arial"])
		title.font_names=normal.font_names
		title.font_weight=700

	func label(message:String,x:float,y:float,size:int,hue:Color,bold:=false,centered:=false):
		var font=title if bold else normal
		var span=font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var baseline=y+.5*(font.get_ascent(size)-font.get_descent(size))
		draw_string(font,Vector2(roundf(x-span*.5 if centered else x),roundf(baseline)),message,HORIZONTAL_ALIGNMENT_LEFT,-1,size,hue)

	func rule(a:Vector2,b:Vector2,c:Color,width:=1.):
		draw_line(a,b,c,width,true)

	func _draw():
		var bottom=size_px.y-BOTTOM
		draw_rect(Rect2(Vector2.ZERO,Vector2(size_px)),Color("0f1a27"))
		draw_rect(Rect2(42,32,7,53),ACCENT)
		label("建筑受损与占领",72,56,43,FORE,true)
		label(GROUPS[page][0],424,59,26,ACCENT,true)
		var index="总览" if page==0 else "%02d  /  04"%page
		label("位面入侵保卫战",1640,61,23,SUBTLE,true)
		label(index,2030,60,25,FORE,true,true)
		rule(Vector2(42,107),Vector2(WIDTH-42,107),Color("374b5c"),1.5)
		label("建筑类型",53,139,24,SUBTLE,true)
		for i in 6:
			var x=LEFT+i*CW
			var colour=Damage.COLORS[i] if i!=4 else Color("c6bcb5")
			draw_rect(Rect2(x+2,112,CW-4,62),Color(colour,.061))
			draw_rect(Rect2(x+2,171,CW-4,3),colour)
			label(CAPTIONS[i],x+31,140,27,colour,true)
			label("归属标记" if i==5 else "耐久 %d%%"%HP[i],x+138,141,20,FORE)
		for j in names.size():
			var y=TOP+RH*j
			var row=Color("283c50") if j%2==0 else Color("243749")
			draw_rect(Rect2(42,y,LEFT-46.,RH-4.),Color("172838") if j%2==0 else Color("142332"))
			var art:int=GROUPS[page][1][j]
			label("%02d"%(art+1),56,y+RH*.5-36,22,ACCENT,true)
			var name_size=23 if names[j].length()<=7 else 20
			label(names[j],56,y+RH*.5+5,name_size,FORE,true)
			draw_rect(Rect2(56,y+RH*.5+40,33,3),Color("537284"))
			for col in 6:
				var x=LEFT+col*CW
				draw_rect(Rect2(x+2,y,CW-4,RH-4.),row)
				# Quiet tonal falloff beneath the ground plane. Never paint over
				# the game sprite, the ownership emblems or the fire VFX.
				var mid=Vector2(x+CW*.5-5,y+RH*.68)
				for k in 8:
					var u=1.-k*.10
					draw_set_transform(mid,0.,Vector2(1.,.49))
					draw_circle(Vector2.ZERO,138.*u,Color(.64,.79,.90,.023),true,-1.,true)
					draw_set_transform(Vector2.ZERO)
		label("耐久数值为示例。占领不会修复建筑，旗帜和沙袋标记据点归属。",47,bottom+31,21,SUBTLE)
		label("外观    /    R5.6",1897,bottom+31,21,ACCENT,true)

var source
var kinds={}
var captured:=0

func _initialize():
	call_deferred("run")

func run():
	source=World.new()
	source.start(514,[],[0,0,0,0])
	source.s.time=27.38
	source.s.player=Vector2.ZERO
	for e in source.scenery:
		if not kinds.has(e.art): kinds[e.art]=e
	var represented={}
	for j in range(1,GROUPS.size()):
		for art in GROUPS[j][1]:
			assert(kinds.has(art) and not represented.has(art))
			represented[art]=true
	assert(represented.size()==kinds.size())
	for page in GROUPS.size():
		if not await render_page(page):
			quit(1)
			return
	print("DAMAGE_GALLERY %d originals, %d states drawn, 5 pages"%[kinds.size(),captured])
	quit()

func render_page(page:int)->bool:
	var rows=GROUPS[page][1]
	var view=SubViewport.new()
	view.size=Vector2i(WIDTH,roundi(TOP+RH*rows.size()+BOTTOM))
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var board=Board.new()
	board.page=page
	board.size_px=view.size
	view.add_child(board)
	for j in rows.size():
		var art:int=rows[j]
		var source_entry:Dictionary=kinds[art]
		board.names.append(source_entry.title)
		var sheet=Ink.SOURCES[art][0]
		var base:Rect2=Ink.SOURCES[art][1]
		var heavy:Rect2=Damage.FACE[sheet][Damage.CELLS[art]]
		var sill:float=Ink.SILL[art]+3./source_entry.width
		var up=maxf(1./base.size.aspect(),1./heavy.size.aspect())-sill
		var down=maxf(.303,sill)
		var span=minf(229.,(RH-30.)/(up+down))
		var y=TOP+RH*j+(RH-4.)*.5+(up-down)*.5*span
		for k in 6:
			var sample=Exhibit.new()
			sample.muted=true
			sample.game=source
			sample.field_page="gallery"
			sample.entity=source_entry.duplicate(true)
			var house=sample.entity.house
			house.claimed=k==5
			house.hp=HP[k]*.01*house.get("max",1000.)
			house.hit=-100.
			assert(Damage.state(house)==(0 if k==5 else k))
			sample.scale=Vector2.ONE*(span/source_entry.width)
			sample.position=Vector2(LEFT+CW*(k+.5)-5,y)
			board.add_child(sample)
	for j in 2: await RenderingServer.frame_post_draw
	for child in board.get_children():
		if not child.ready_to_save: return false
		captured+=1
	var path="user://city_damage.png" if page==0 else "user://city_damage_%02d.png"%page
	var frame=view.get_texture().get_image()
	var rc=frame.save_png(path)
	print("GALLERY ",path," ",frame.get_size()," status ",rc)
	view.queue_free()
	await process_frame
	return rc==OK
