extends RefCounted
## One shared facet mesh per model and stage. Never modify a cached GLB or move a socket.
const Rack=preload("res://hero/armory.gd")
const COLORS=["211939","453076","7443c9","ac70ff","f6baff","12738c","3ceded","bcfffa"]
static var forms:Dictionary={}
static var shells:Dictionary={}
static var glass:ShaderMaterial
var tool:=SurfaceTool.new()
var pigments:=[]
var motif:=0

static func skin(n:int)->ShaderMaterial:
	if n==0:return Rack.style()
	if not shells.has(n):
		var m:=ShaderMaterial.new()
		m.shader=preload("res://hero/veins.gdshader")
		m.set_shader_parameter("level",float(n))
		m.next_pass=Rack.style().next_pass
		shells[n]=m
	return shells[n]

static func apply(parts:Dictionary,r:Dictionary,n:int):
	var paint:=skin(n)
	for part in Rack.PARTS.values():parts[part].material_override=paint
	for slot in ["FactoryTop","FactoryRest"]:
		parts.weapon.get_node(slot).material_override=paint
	grow(parts.weapon,r,n)

static func grow(parent:Node3D,r:Dictionary,n:int):
	var node:MeshInstance3D=parent.get_node_or_null("VoidForm")
	if n==0:
		if node:node.visible=false
		return
	if not node:
		node=MeshInstance3D.new()
		node.name="VoidForm"
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	if glass==null:
		glass=ShaderMaterial.new()
		glass.shader=preload("res://hero/crystal.gdshader")
	var key:String=r.key+"#"+str(n)
	if not forms.has(key):
		var builder=new()
		forms[key]=builder.generate(r,n)
	node.mesh=forms[key]
	node.material_override=glass
	node.visible=true

func tri(a:Vector3,b:Vector3,c:Vector3,k:int):
	var tint:Color=pigments[k]
	tool.set_uv(Vector2(tint.r,tint.g))
	tool.set_uv2(Vector2(tint.b,0))
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)

# Diamond-cut crystal. The near and far facets meet at a displaced ridge.
func shard(base:Vector3,tip:Vector3,width:Vector3,rise:Vector3,mode:=0):
	var hub:=base.lerp(tip,.38)
	var l:=hub-width
	var r:=hub+width
	var apex:=hub+rise
	var end:=hub-rise
	var paint:Array=[[1,2,3,4,0,1,2,3],[5,6,7,6,5,6,5,7],[0,1,2,1,0,1,0,2]][mode]
	tri(base,l,apex,paint[0])
	tri(base,apex,r,paint[1])
	tri(l,tip,apex,paint[2])
	tri(apex,tip,r,paint[3])
	tri(base,end,l,paint[4])
	tri(base,r,end,paint[5])
	tri(l,end,tip,paint[6])
	tri(end,r,tip,paint[7])

# Segmented rings face along the bore, leaving the projectile path open.
func halo(center:Vector3,rad:float,band:float,count:int):
	for j in count:
		var a:=TAU*j/count
		var b:=a+TAU*.83/count
		var l:=Vector3(cos(a),sin(a),0)
		var r:=Vector3(cos(b),sin(b),0)
		var edge:=Vector3.BACK*band*.76
		var c:=center-edge
		var d:=center+edge
		tri(c+l*rad,c+r*rad,d+r*rad,2)
		tri(c+l*rad,d+r*rad,d+l*rad,6 if j%3==0 else 4)
		for face in [c,d]:
			var y:Vector3=face+l*(rad-band)
			var z:Vector3=face+r*(rad-band)
			tri(y,face+l*rad,face+r*rad,3)
			tri(y,face+r*rad,z,6)

func generate(r:Dictionary,n:int)->ArrayMesh:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for color in COLORS:pigments.append(Color(color))
	if r.key in ["grenade","melee"]:
		prop(r.key=="grenade",n)
	else:
		motif=["base","coast","foundry","forest","prism"].find(r.series)
		# Preserve the original foundry, forest, coastal and prism identities.
		var facets:Array=[[],["1a4676","2676cc","79cfff","befffa"],["611d51","bc3a75","ff825c","ffe4ae"],["1f5268","279587","76e6af","dbffc4"],["46209e","a744ef","ec75fe","fff1ff"]][motif]
		for j in facets.size():pigments[1+j]=Color(facets[j]).lerp(pigments[1+j],.22)
		if r.get("kind")=="instrument":instrument(r,n)
		else:firearm(r,n)
	return tool.commit()

func prop(bomb:bool,n:int):
	var c:=Vector3(0,.054,.03) if bomb else Vector3(0,0,.1)
	var axis:=Vector3.UP if bomb else Vector3.BACK
	var cross:=Vector3.BACK if bomb else Vector3.UP
	for j in (6 if bomb else 2):
		var dir:=Vector3.RIGHT.rotated(axis,j*TAU/(6 if bomb else 2))
		var tangent:=dir.cross(axis)
		var hub:=c+dir*(.046 if bomb else .014)
		shard(hub-axis*.023,hub+axis*.043,tangent*.016,dir*.009,1)
		if n>=2:shard(c+axis*.002,hub+axis*.053+dir*.016,tangent*.019,dir*.014)
		if n>=3:shard(hub+axis*.006,hub+dir*.036-axis*.048,tangent*.017,dir*.014)
		if n==4:shard(hub+dir*.024,hub+dir*.045+axis*.028,tangent*.009,dir*.007,1)
	if not bomb:
		for side in [-1,1]:
			var at:Vector3=c+Vector3.RIGHT*.012*side
			shard(at,at+axis*(.055+n*.031),cross*(.004+.002*n),Vector3.RIGHT*.003,1)
		for j in n-1:
			var at:=c+axis*(.041+j*.044)
			shard(at,at+cross*(.063-.009*j)-axis*.026,axis*.024,Vector3.RIGHT*.015)
		if n==4:
			halo(c,.071,.007,10)
			shard(c-axis*.007-cross*.025,c+axis*.204-cross*.027,cross*.014,Vector3.RIGHT*.018,1)
			shard(c+axis*.026,c+axis*.183+cross*.036,cross*.026,Vector3.RIGHT*.02)
	else:
		for j in n:
			halo(c+Vector3.UP*(j*.024-.037),.064+.004*j,.006,10)

func firearm(r:Dictionary,n:int):
	var f:int=r.family
	var s:float=[.56,.82,1.,1.,1.1,1.16,1.37][f]
	var x:=Vector3.RIGHT*s
	var y:=Vector3.UP*s
	var z:=Vector3.BACK*s
	var core:Vector3=r.Housing
	var muzzle:Vector3=r.Muzzle
	var nose:=muzzle-z*(.26 if f==6 else .057)
	var span:=nose.z-core.z
	var front:=core+Vector3.BACK*span*.57
	var width:float=[.021,.025,.03,.031,.034,.042,.064][f]
	var back:Vector3=core.lerp(r.Butt,.68)
	for side in [-1.,1.]:
		var out:Vector3=x*side
		var at:Vector3=core+Vector3.RIGHT*width*side
		# First seam and luminous seed on both sides of the receiver.
		shard(at-z*.058,at+z*.092,y*.033,out*.014,2)
		shard(at-z*.034+out*.008,at+z*.055+out*.009,y*.019,out*.013,1)
		if n<2:continue
		var ridge:Vector3=at+out*.007
		shard(ridge-z*.022,ridge+z*.14+y*.039,y*.025,out*.017)
		shard(ridge+z*.03,ridge-z*.123-y*.034,y*.022,out*.015)
		shard(ridge+out*.015-z*.017,ridge+out*.02+z*.059,y*.018,out*.011,1)
		var count:int=[2,3,4,3,3,5,4][f]
		for j in count:
			var t:=float(j)/count
			var p:=front+Vector3.BACK*span*(t-.53)*.53
			p+=out*(.024 if f!=6 else .041)
			var length:float=(.071+.019*motif)*(.76+.3*cos(j*1.9))
			var skew:float=[-.78,.81,-.24,-.59,.43][motif]
			var tip:=p+(y+z*skew)*length+out*.026
			if n==2 and f in [0,1,3,5]:tip+=y*.034
			shard(p-y*.023-out*.016,tip,z*(.034 if f in [2,5,6] else .024),out*.017)
			shard(p+out*.009,tip+out*.003,z*.006,out*.006,1)
		if n<3:continue
		# Separate rear sweep, barrel armor and family-specific forward claws.
		if f>0:
			shard(back-y*.021,at+y*.026,y*.043,out*.031,2)
			for j in 3:
				var root:=back.lerp(core,.19+j*.19)+out*.024
				shard(root-y*.021,root-z*(.107-j*.014)+y*(.095-j*.015)+out*.024,z*.029,out*.016)
		var cheek:=front+out*.029
		shard(cheek-z*.074,nose+out*.023,y*.037,out*.018,2)
		shard(cheek+out*.013,nose+out*.027,y*.009,out*.009,1)
		var prongs:int=[1,2,3,2,1,3,3][f]
		for j in prongs:
			var lift:=float(j)-(prongs-1)*.5
			var start:=nose-z*.082+out*.024+y*.018*lift
			var end:=nose+z*(.056-.015*absf(lift))+out*.036+y*.061*lift
			shard(start,end,y*.022,out*.017)
		if n<4:continue
		# Exposed double heart with floating splinters above the handguard.
		var heart:=ridge+out*.031
		shard(heart-z*.066,heart+z*.093,y*.049,out*.025,2)
		shard(heart-z*.039+out*.021,heart+z*.052+out*.02,y*.033,out*.023,1)
		shard(heart+out*.043-y*.019,heart+out*.043+y*.021,z*.007,out*.006,2)
		var base:=front+out*.043
		for j in 3:
			var p:=base+z*(j-1)*.052+y*(.064+.018*sin(j*3.+motif))
			var tip:=p+y*(.102-j*.023)+z*(.034*motif-.092)
			match f:
				0:tip-=y*.036
				1:tip+=z*(.053*j-.046)
				2:tip=p-y*(.14+.022*j)+z*(.038+j*.021)
				4:tip=p+z*(.149-.037*j)+y*.023
				5:tip+=y*(.024 if j==1 else -.056)
				6:tip+=z*.155
			shard(p,tip,z*.021,out*.012)
			shard(tip+y*.012,tip+y*.034,z*.007,out*.006,1)
		shard(base-y*.012,nose-y*.093+out*.03,y*.024,out*.017)
		shard(base-y*.027+out*.012,nose-y*.098+out*.03,y*.006,out*.005,1)
	if n>=3:halo(nose,.061*s,.011*s,9+motif)
	if n==4:
		halo(nose-z*.049,.084*s,.012*s,12)
		if f in [4,6]:
			halo(nose-z*.124,.098*s,.009*s,16)
			halo(nose-z*.175,.074*s,.007*s,12)
		if f==5:
			for j in 4:halo(front+z*.042*j,.091*s,.01*s,10)
		if f==1:halo(front,.072*s,.008*s,8)


# Geometric motifs stay outside the functional face, hinge and grip.
func instrument(r:Dictionary,n:int):
	var growth:=float(n)*.012
	var blade:=Vector3.BACK
	var up:=Vector3.UP
	var side:=Vector3.RIGHT
	for h in [-1,1]:
		var wing:Vector3=side*h
		match r.key:
			"fa_rue":
				for k in [-1,1]:
					var origin:=Vector3(.066*h,-.182,.063+k*.119)
					for j in n:
						var p:=origin+up*(.033*j)
						shard(p,p+wing*(.023+.005*j)+blade*k*(.061+growth)+up*(.009+.024*j),up*.019,wing*.018,(j+1)%2)
					if n>=3:shard(origin,origin-up*(.025+growth)+blade*k*.063,blade*.023,wing*.016)
			"fa_ratchet":
				for k in [-1,1]:
					var center:=Vector3(.044*h,-.004,.371)
					for j in n:
						var p:Vector3=center-blade*(.052*j)+up*k*(.027 if j>1 else .068)
						shard(p,p+wing*.029+up*k*(.025+growth*.6)-blade*(.049+growth),blade*.027,wing*.015,j%2)
					if n==4:
						var edge:=Vector3(.017*h,k*.115,.492)
						shard(edge,edge+up*k*.055+blade*.135,up*.032,wing*.018,1)
			"fa_polaris":
				for k in [-1,1]:
					var edge:=Vector3(.019*h,.065,.193+k*.179)
					for j in n:
						var p:=edge-up*(.037*j)
						shard(p,p+wing*.019+blade*k*(.028+growth)+up*(.064+growth-.015*j),blade*.019,wing*.013,j%2)
				if n>=3:
					var mid:=Vector3(.044*h,.078,.187)
					for i in 8:
						var angle:=PI*.25*i
						var dir:=up*cos(angle)+blade*sin(angle)
						shard(mid,mid+dir*(.036 if i%2==1 else .071),dir.cross(wing)*.008,wing*.008,i%2)
			"fa_echo":
				for k in [-1,1]:
					var fork:=Vector3(h*.017,k*.111,.255)
					for j in n:
						var p:=fork-blade*(.045*j)
						shard(p,p+wing*.029+up*k*(.053+growth)+blade*(.045+growth-.023*j),blade*.025,wing*.014,j%2)
					if n==4:shard(fork,fork-up*k*.066+blade*.159,up*.024,wing*.019,1)
	if n==4:
		match r.key:
			"fa_echo":halo(Vector3(0,0,.341),.114,.011,14)
			"fa_polaris":halo(Vector3(0,.009,.436),.083,.009,8)
			"fa_rue":halo(Vector3(0,-.187,.063),.199,.009,12)

