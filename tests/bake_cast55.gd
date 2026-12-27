extends SceneTree
## Offline 2D skeletal animation. Bake six strides, four strikes,
## two hit reactions and four collapse stages for each facing/race.
const Cast=preload("res://rift/cast55.gd")
const Painter=preload("res://painter.gd")
const COLS=42
const ROWS=36
var low=preload("res://rift/art/low.png")
var beast=preload("res://sprites/beast.png")
var book=JSON.parse_string(FileAccess.get_file_as_string("res://data/invaders.json"))
var bones:Array=[]
var meshes:Array=[]
var idx:=PackedInt32Array()
var node=Node2D.new()
var row:=0
var step:=0
var beat:=0.
var lift:=0.
var strike:=0.
var knock:=0.
var fall:=0.
var swing:=0.
var width:=0.
var height:=0.
var anchor:=Vector2.ZERO
func _initialize():call_deferred("bake")
func bake():
	var vp=SubViewport.new()
	vp.size=Vector2i(Cast.WIDTH*16,Cast.HEIGHT*11)
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.disable_3d=true
	vp.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	vp.add_child(node)
	for y in ROWS:
		for x in COLS:
			var j:=y*(COLS+1)+x
			idx.append_array(PackedInt32Array([j,j+1,j+COLS+2,j,j+COLS+2,j+COLS+1]))
	for i in 11:
		row=i
		for f in 16:
			step=f
			meshes.append(skin())
	node.draw.connect(paint)
	node.queue_redraw()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for j in 3:await RenderingServer.frame_post_draw
	var image:Image=vp.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.save_png(OS.get_cmdline_user_args()[0])
	if OS.get_cmdline_user_args()[0].contains("castbake"):
		var mask:=BitMap.new()
		mask.create_from_image_alpha(image,.14)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var tex:=PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer=true
		tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		print("SAVE ",ResourceSaver.save(tex,"res://rift/art/cast55.res")," ",ResourceSaver.save(mask,"res://hero/masks/cast55.res"))
	print("CAST55 ",meshes.size()," ",image.get_size())
	quit()
func paint():
	for i in meshes.size():node.draw_mesh(meshes[i],low if i<96 else beast)
func skin()->ArrayMesh:
	var src:Rect2
	if row<6:
		var box:Array=book[row].frames[0]
		src=Rect2(box[0],box[1],box[2],box[3])
	else:
		var k:=row-6
		var f:int=[0,0,1,2,2,3,3,0,1,2,0,1,3,0,0,0][step]
		var top:int=Painter.BEAST_Y[k]
		var bottom:int=Painter.BEAST_Y[k+1]-2
		if k==2:bottom=Painter.BEAST_BOTTOM[f]
		if k==1 and f==3:bottom=519
		if k==0 and f==3:bottom=245
		src=Rect2(Painter.BEAST_X[f]-132,top,264,bottom-top)
	height=Cast.BASE[row]
	width=height*src.size.aspect()
	beat=sin(step*TAU/6.) if step<6 else 0.
	lift=cos(step*TAU/6.) if step<6 else 0.
	strike=[0.,0.,0.,0.,0.,0.,-.49,1.,.73,.24,0.,0.,0.,0.,0.,0.][step]
	knock=[0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,1.,.46,1.,.59,.18,0.][step]
	fall=[0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,.09,.36,.76,1.][step]
	swing=1. if row<3 else .81
	var verts:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var sz:Vector2=low.get_size() if row<6 else beast.get_size()
	anchor=Cast.cell(row,step).position+Cast.ORIGIN
	for y in ROWS+1:
		for x in COLS+1:
			var uv:=Vector2(float(x)/COLS,float(y)/ROWS)
			var p:=Vector2((uv.x-.5)*width,(uv.y-1.)*height)
			if row<6:
				match row%3:
					0:p=hopper(p,uv)
					1:p=lizard(p,uv)
					2:p=wheel(p,uv)
			else:p=crystal(p,uv)
			verts.append(p+anchor)
			uvs.append((src.position+Vector2(.5,.5)+uv*(src.size-Vector2.ONE))/sz)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_INDEX]=idx
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
func spin(p:Vector2,origin:Vector2,angle:float)->Vector2:
	return origin+(p-origin).rotated(angle)
func hopper(p:Vector2,q:Vector2)->Vector2:
	var hip:=Vector2(-width*.09,-height*.376)
	var head:=smoothstep(.68,.825,q.x)
	var joint:=1.-smoothstep(.17,.66,q.y)
	var rear:=1.-smoothstep(.19,.42,q.x)
	var toe:=smoothstep(.63,.94,q.y)
	var front:=smoothstep(.54,.72,q.x)
	var height_up:float=maxf(lift,0.)*9.*swing+strike*4.
	var spring:=beat*6.*swing
	var side:=cos(14.*q.x)
	p+=Vector2(spring*-.4+strike*6.-6.*knock,-height_up+knock*2.)*(1.-toe)
	p=spin(p,hip,(.25*beat-.25*strike+.61*fall)*joint*(1.-head))
	p=spin(p,hip,(-.22*strike+.31*knock+.41*fall)*head)
	p+=Vector2(12.*strike,5.*strike-8.*knock)*head
	p.x+=toe*(side*spring*2.1-10.*rear*strike+4.*front*strike)
	p.y-=toe*(maxf(0.,side*beat)*11.+(front+rear)*maxf(0.,strike)*4.)
	p=spin(p,hip,(-.385*beat+.43*strike)*rear*toe)
	if fall>0.:
		p=spin(p,hip,fall*2.78)
		p.y=(p.y-hip.y)*(.7+.3*(1.-fall))+hip.y
		p.y-=fall*7.
	return p
func lizard(p:Vector2,q:Vector2)->Vector2:
	var torso:=Vector2(width*.13,-height*.432)
	var neck:=smoothstep(.56,.82,q.x)
	var tail:=1.-smoothstep(.015,.37,q.x)
	var leg:=smoothstep(.57,.91,q.y)
	var toes:=smoothstep(.76,.99,q.y)
	var fore:=smoothstep(.44,.53,q.x)
	var side:float=cos((q.x-.24)*17.1)
	p=spin(p,Vector2(-width*.19,-height*.48),tail*(.18*beat+.26*strike-.33*knock+.39*fall))
	p.y+=tail*lift*5.*sin(q.x*15.)
	p+=Vector2(-6.*knock+strike*4.,-4.*absf(beat)+knock*2.)*(1.-toes)
	p=spin(p,torso,neck*(.19*strike-.22*knock+.19*beat))
	p.x+=neck*(strike*7.-3.*knock)
	p=spin(p,Vector2(width*.11,-height*.33),leg*(side*.41*beat-.51*fore*strike+.14*lift))
	p.y-=toes*maxf(0.,side*beat)*8.
	p.x+=fore*leg*strike*12.
	if fall>0.:
		p=spin(p,torso,-fall*.36)
		p.y+=fall*(26.-32.*leg-4.*q.x)
		p.x+=leg*fall*(fore*2.-1.)*13.
	return p
func wheel(p:Vector2,q:Vector2)->Vector2:
	var axle:=Vector2(width*(-.18 if row==2 else -.20),height*(-.32 if row==2 else -.338))
	var hatch:=1.-smoothstep(.25,.615,q.y)
	var tread:float=clampf(1.-p.distance_to(axle)/31.,0.,1.)
	var tooth:=smoothstep(.56,.85,q.x)*smoothstep(.33,.56,q.y)
	p=spin(p,axle,(.21*beat+.32*lift)*tread)
	p=spin(p,axle,.083*beat*hatch+.23*strike-.41*knock+fall*1.46)
	p.x+=tooth*11.*strike
	p.y+=hatch*(2.*lift+9.*strike)+fall*3.
	return p
func crystal(p:Vector2,q:Vector2)->Vector2:
	var hip:=Vector2(0,-height*.51)
	var side:=signf(q.x-.5)
	var paw:=smoothstep(.46,.78,q.y)*smoothstep(.09,.28,absf(q.x-.5))
	var chest:=1.-smoothstep(.49,.89,q.y)
	var face:float=[0.,-.76,-1.,-.66,0.][row-6]
	var jet:=strike*(1.-.68*absf(face))
	p.x+=chest*(face*(strike*9.-knock*14.)+beat*1.3)
	p.y+=chest*(-3.*absf(beat)-knock*6.+7.*jet)
	p=spin(p,hip,paw*(side*strike*.45+beat*.08+side*knock*.32))
	p.x+=(face*strike*12.-side*strike*8.)*paw
	p.y+=paw*(jet*6.-knock*15.)
	if fall>0.:
		p=spin(p,hip,fall*(1.56 if row%2==0 else -1.56))
		p.y+=fall*8.
		p.y=lerpf(p.y,hip.y+11.+(p.y-hip.y)*.46,fall)
	return p

