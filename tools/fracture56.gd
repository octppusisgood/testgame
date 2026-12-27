extends Node2D
## Local coordinates measured on each projected facade, 300 units wide.
## Offline only. Sample the actual sash, shutter or sign when dislodging it.
const O=Vector2(20,60)
const EXTENT=Vector2(340,480)
const INK=Color("161824")
const ICE=Color("ddf9ff")
const SHADE=Color("121523b8")
var source:Texture2D
var rng=RandomNumberGenerator.new()
var slot:int
var level:int
var hearth:=Vector2.ZERO
var fuel:=0.
func pts(a:Array)->PackedVector2Array:
	var p:=PackedVector2Array()
	for i in range(0,a.size(),2):p.append(Vector2(a[i],a[i+1]))
	return p
func line(a:Vector2,b:Vector2,c:Color,width:=1.):
	if a.distance_squared_to(b)>.001:draw_line(a,b,c,width,true)
func stroke(p:PackedVector2Array,c:Color,width:=1.):
	if p.size()>=2:draw_polyline(p,c,width,true)
func seal(p:PackedVector2Array,c:Color):
	if p.size()<3:return
	if Geometry2D.triangulate_polygon(p).is_empty():return
	draw_colored_polygon(p,c)
func randf2(a:float,b:float)->float:return rng.randf_range(a,b)
func wire(coords:Array,width:=1.45):
	var p:=pts(coords)
	stroke(p,SHADE,width+1.4)
	stroke(p,Color("332c30"),width)
	for k in range(1,p.size()):
		line(p[k-1]+Vector2.UP*.5,p[k]+Vector2.UP*.5,Color("bd9772"),.57)
func fold(a:Array,dx:float,dy:float,turn:float,back:="202435"):
	var p:=pts(a)
	var u:=PackedVector2Array()
	var q:=PackedVector2Array()
	for pt in p:
		u.append((pt+O)/EXTENT)
		q.append(p[0]+(pt-p[0]).rotated(turn)+Vector2(dx,dy))
	seal(p,Color(back))
	for j in range(1,p.size()):
		line(p[j-1],p[j],Color("090f1d"),1.8)
		line(p[j-1]+Vector2.DOWN*2,p[j]+Vector2.DOWN*2,Color("9aa1a5"),.8)
	var shadow:=PackedVector2Array()
	for pt in q:shadow.append(pt+Vector2(2,3))
	seal(shadow,Color("10101e96"))
	draw_polygon(q,PackedColorArray([Color(.86,.83,.83)]),u,source)
	line(q[0],q[1],Color("ffedc5"),1.05)
	for j in range(2,q.size()):line(q[j-1],q[j],INK,1.25)
	line(q[-1],q[0],Color("c5c9ce"),.75)
func scratch(a:Array):
	var p:=pts(a)
	for k in range(1,p.size()):
		line(p[k-1]+Vector2(1,1),p[k]+Vector2(1,1),Color("fff0cca6"),1.1)
		line(p[k-1],p[k],Color("28222af4"),1.55 if k<p.size()-1 else .72)
		if k%2==0:
			var d:=Vector2(randf2(2,7),randf2(-6,3))
			line(p[k],p[k]+d,Color("393444d0"),.72)
func prism(at:Vector2,d:Vector2,s:Vector2,hue:Color):
	var a=at-d
	var b=at+d
	var c=at+s
	seal(PackedVector2Array([a,b,c]),hue)
	line(a,c,Color(ICE,.83),.76)
	line(a,b,Color("25354bb8"),.83)
func spill(x:float,y:float,r:float,hue:="a4d9ef",slope:=.48):
	for j in 22:
		var u:=randf2(-r,r)
		var p:=Vector2(x+u,y+slope*u+randf2(-3,5))
		var w:=randf2(.55,2.65)
		line(p+Vector2(-w,1),p+Vector2(w*1.6,1),Color("2023359a"),2.)
		prism(p,Vector2(w,w*randf2(-.7,.7)),Vector2(w*.25,-w*.89),Color(hue).darkened(randf2(0,.6)))
func pane(x:float,y:float,w:float,h:float,s:float,power:=.68):
	# A star within one specific pane. Rays end at this pane's mullions.
	var center:=Vector2(x,y)
	var hit:=Vector2(randf2(-.28,.28)*w,randf2(-.24,.24)*h)
	var outline:=PackedVector2Array()
	var edges:=PackedVector2Array()
	var skew:=Transform2D(Vector2(1,s),Vector2.DOWN,center)
	var hub:=skew*hit
	for j in 17:
		var d:=Vector2.from_angle((j+randf2(-.24,.24))*TAU/17.)
		var r:float=minf((w*.5-signf(d.x)*hit.x)/maxf(.001,absf(d.x)),(h*.5-signf(d.y)*hit.y)/maxf(.001,absf(d.y)))
		var end:=skew*(hit+d*r)
		edges.append(end)
		outline.append(hub.lerp(end,clampf(power*power*randf2(.28,1.23),.04,.99)))
	seal(edges,Color("22395675"))
	# Larger shards remain seated in the rubber channel and reflect the sky.
	var pane_uv:=PackedVector2Array()
	for pt in outline:pane_uv.append((pt+O)/EXTENT)
	draw_polygon(outline,PackedColorArray([Color(.32,.38,.50)]),pane_uv,source)
	seal(outline,Color("0f1b2897"))
	for j in 17:
		var a:=outline[j]
		var b:=outline[(j+1)%17]
		var edge:=edges[j]
		if j%2==0:
			seal(PackedVector2Array([a,b,edge]),Color("ade4f397" if j%4==0 else "44749fb8"))
		if j%3!=0:
			var kink:Vector2=a.lerp(edge,.54)+Vector2(randf2(-1.2,1.2),.55)
			line(a,kink,INK,1.45)
			line(kink,edge,Color("edfaffdd"),.8)
			line(a-Vector2(.55,0),kink,ICE,.61)
		if j%4==0:
			var sa:=a.lerp(edge,.48)
			var sb:=b.lerp(edges[(j+1)%17],.56)
			line(sa,sb,Color("bce7f9bd"),.76)
			line(sb,edges[(j+2)%17],Color("729bb7bd"),.73)
		if j%3==1:
			var shard:=a.lerp(b,.35)
			prism(shard,(a-b)*.20,(edge-shard)*.48,Color("92d8edb7"))
		line(a,b,Color("d5f9ff") if j%3 else Color("6595b6"),.83)
		if j%5==0:line(a,a.lerp(hub,.21),ICE,.8)
	if power>.72:line(center+Vector2(-w*.5,-w*.5*s+h*.5),center+Vector2(w*.5,w*.5*s+h*.5),Color("bfecfa"),1.2)
func cavity(coords:Array,material:String,x:float,y:float,intensity:float):
	hearth=Vector2(x,y)
	fuel=intensity
	if level!=2:return
	var profile:=pts(coords)
	var p:=PackedVector2Array()
	var center:=Vector2.ZERO
	for t in profile:center+=t
	center/=profile.size()
	var hue:Color=Color({"tile":"9ca5af","stone":"d2bb9d","brick":"bb6440","steel":"8993a3","timber":"aa6335","glass":"78adbc","blue":"4988b3","red":"c04738","green":"4e9174"}[material])
	var metal:bool=material in ["steel","blue","red","green"]
	for k in profile.size():
		var a:=profile[k]
		var b:=profile[(k+1)%profile.size()]
		var n:=maxi(2,roundi(a.distance_to(b)/(8. if metal else 5.5)))
		for j in n:
			var t:=a.lerp(b,float(j)/n)
			p.append(t if j==0 else t+(t-center).normalized()*randf2(-3.1,3.1))
	# Scorch, torn liner and exposed wall thickness follow the authored rim.
	for n in 12:
		var scale:=1.29-n*.023
		var shape:=PackedVector2Array()
		for v in p:shape.append(center+(v-center)*scale+Vector2(randf2(-2.2,2.2),randf2(-3.,2.)))
		seal(shape,Color(.075,.045,.06,.034 if scale>1.14 else .129))
	seal(p,Color("362528"))
	var inner:=PackedVector2Array()
	for v in p:inner.append(v.lerp(center,randf2(.09,.25)))
	seal(inner,Color("120f19"))
	for j in p.size():
		var a:=p[j]
		var b:=p[(j+1)%p.size()]
		var q:=inner[j]
		var r:=inner[(j+1)%p.size()]
		var c:=hue.darkened(randf2(.19,.58) if a.y>center.y else randf2(.45,.79))
		seal(PackedVector2Array([a,b,r,q]),c)
		line(a,b,hue.lightened(.21) if j%3 else hue.darkened(.31),randf2(.8,2.3))
		line(q,r,INK,1.4)
		if j%2==0:line(q,a,c.lightened(.31),1.)
		var dir:=(a-center).normalized()
		if j%4==1:
			var tip:=a+dir*randf2(4,12)
			line(a,tip,Color("221f2a"),1.1)
			line(tip,tip+dir.rotated(.72)*6,Color("44323c"),.72)
		if j%5==0:
			var bar:=a-dir*randf2(10,21)
			line(q,bar,INK,2.4)
			line(q-Vector2(0,.7),bar-Vector2(0,.7),Color("c3875d"),.73)
		if metal and j%3==0:
			var tip:=a-dir*randf2(8,17)
			prism(q,(a-b)*.6,tip-q,hue.darkened(.23))
		elif j%2:
			var m:=a+dir*randf2(2,5)
			var t:=dir.orthogonal()*randf2(1.2,3.4)
			seal(PackedVector2Array([m-t,m+t,m+t+dir*2.6,m-t+dir*3.1]),hue.darkened(randf2(0,.57)))
			line(m-t,m+t,hue.lightened(.24),.65)
	# Framing members traverse only the original cavity, with bends and
	# snapped ends picked for each building rather than a radial pattern.
	detail(hue)
	for k in 25:
		var at:=hearth+Vector2(randf2(-14,14),randf2(-16,6))
		draw_circle(at,randf2(.5,1.7),Color("ff9049a0"))
func _draw():
	rng.seed=92841+slot*217
	draw_set_transform(O*2.,0,Vector2.ONE*2.)
	compose()
func compose():
	match slot:
		0: # Fresh market, torn striped valance and splintered sliding doors
			pane(96,194,34,44,.5)
			pane(72,296,15,46,.5,.91)
			fold([93,254,135,275,134,297,93,276],0,2,.28)
			spill(75,344,15)
			cavity([169,206,202,185,225,188,221,209,247,215,243,252,212,272,193,256,168,266],"brick",205,243,31)
		1: # Gun shop, brick return, display and metal shutter
			pane(71,289,17,49,.49,.92)
			pane(182,259,28,51,-.5)
			fold([101,253,124,265,125,339,103,331],-1,1,.118)
			scratch([137,175,128,183,133,191,127,207,131,217])
			spill(81,346,16)
			cavity([179,194,206,179,221,181,238,162,245,188,257,203,242,220,219,243,202,238,184,249,171,224],"brick",211,223,32)
		2: # Hospital, emergency airlock and curtain wall mullion
			pane(61,313,15,31,.5,.89)
			pane(79,320,15,33,.5,.63)
			pane(162,223,16,29,-.5,.88)
			pane(182,263,16,39,-.5,.64)
			fold([64,279,103,298,103,308,64,290],0,1,.17)
			spill(72,344,18)
			cavity([36,164,56,174,66,191,101,210,106,248,91,263,69,248,58,259,30,237,37,208,28,194],"tile",66,232,31)
		3: # Bank arched window, cracked marble and entrance leaf
			pane(185,233,25,61,-.49,.7)
			pane(82,281,11,54,.45,.89)
			scratch([122,220,120,234,127,244,119,258,122,273,115,280])
			fold([191,303,204,297,204,318,192,325],1,2,-.31)
			spill(185,365,20,"b8cbd6",-.5)
			cavity([37,147,62,151,79,174,107,193,98,218,111,252,92,262,69,231,48,222,54,189,32,170],"stone",78,212,35)
		4: # Fuel station, bent fascia, damaged pump cabinet
			pane(48,257,18,32,.48,.76)
			pane(220,260,26,44,-.5,.96)
			fold([90,178,133,199,146,206,145,231,127,222,90,204],0,0,.147)
			fold([140,309,151,314,151,349,140,344],-1,0,.23)
			wire([131,218,133,227,141,237,143,232])
			spill(211,321,19,"abddec",-.5)
			cavity([139,168,171,157,183,138,206,145,228,139,245,149,242,180,218,191,202,218,178,220,159,233,145,227],"red",187,201,41)
		5: # Police, broken entrance lights, upper ribbon glazing
			pane(54,302,16,41,.5,.97)
			pane(77,313,16,40,.5,.64)
			pane(216,241,26,35,-.5,.8)
			fold([69,233,99,246,99,256,69,243],0,1,.39)
			wire([85,248,94,267,103,268,108,263])
			spill(74,348,22)
			cavity([170,207,193,190,233,180,247,178,252,197,232,209,230,236,209,255,183,260,170,246],"tile",212,231,36)
		6: # Warehouse, folding roller shutter and cracked clerestory
			pane(189,241,41,14,-.5,.85)
			fold([56,266,91,284,90,326,56,308],-2,1,.192)
			for j in 5:line(Vector2(50,295+j*4),Vector2(87,300+j*5),Color("394654"),1.2)
			scratch([216,182,216,196,224,205,222,215])
			spill(68,338,17,"9ba8ae")
			cavity([40,168,63,149,91,162,104,182,137,197,137,227,111,248,104,265,71,242,72,225,43,203],"blue",87,221,40)
		7: # Substation, bent bus bar, shattered insulator and severed lead
			pane(85,244,22,17,-.5,.73)
			fold([47,239,61,245,62,296,46,287],2,1,.23)
			fold([165,179,174,178,177,212,167,213],-2,0,-.29)
			wire([147,144,155,186,171,223,188,229,197,216])
			spill(154,362,18,"c78142")
			cavity([114,245,130,234,155,245,169,236,185,261,174,299,149,306,125,297,114,281],"steel",147,278,39)
		8: # Elm apartments, balcony rail and living room window
			pane(78,151,36,34,.49,.92)
			pane(101,212,22,31,.5,.57)
			fold([47,146,98,171,99,184,47,158],0,2,.26)
			pane(65,306,18,52,.48,.74)
			spill(69,335,21)
			cavity([41,201,61,212,64,232,138,270,130,299,95,292,68,261,44,267,31,238],"brick",83,261,38)
		9: # Cafe, torn awning and curved bay panes
			pane(134,319,24,41,.14,.96)
			pane(158,321,19,40,-.17,.59)
			fold([25,228,63,247,48,282,15,263],-1,1,.205)
			fold([198,287,218,280,218,326,202,338],0,1,-.15)
			spill(135,359,25,"bedae7",.22)
			cavity([155,206,182,203,200,191,211,160,249,149,255,176,229,207,220,246,201,257,168,264,151,244],"glass",198,237,40)
		10: # Fire brigade, warped roll-up engine door and watch tower
			pane(65,153,26,46,.52,.73)
			pane(179,314,27,12,-.5,.89)
			fold([161,331,207,308,206,333,161,356],1,0,-.17)
			fold([72,275,118,297,117,305,70,287],1,0,.18)
			spill(183,358,18,"aa8884",-.48)
			cavity([45,109,73,122,80,104,108,115,127,154,115,168,115,226,82,214,76,188,49,171],"red",82,170,35)
		11: # Lake villa, loosened shutters and timber porch
			pane(62,189,20,33,.48,.86)
			pane(84,198,21,34,.45,.56)
			fold([54,249,72,258,73,315,54,306],0,0,-.224)
			fold([119,322,148,337,148,354,119,339],0,1,.32)
			spill(70,330,20,"dfc194")
			cavity([157,149,176,135,180,118,207,136,228,182,219,211,232,232,200,257,185,237,168,245,154,222],"timber",193,207,39)
		12: # Library, split front grille and tilted book emblem
			pane(167,255,26,47,-.52,.91)
			pane(190,250,16,39,-.52,.41)
			fold([84,211,128,228,128,256,84,241],1,1,.23)
			fold([55,169,64,174,64,271,56,270],0,0,-.09)
			spill(154,369,22,"d3e6ee",-.45)
			cavity([148,213,184,197,193,210,224,197,225,243,210,272,178,276,155,296,140,270,152,260],"glass",183,260,37)
		13: # Hotel, failed balcony and dropped marquee letter
			pane(67,293,23,40,.5,.89)
			pane(177,174,21,27,-.5,.69)
			fold([154,195,209,168,209,181,154,210],0,2,.28)
			fold([93,249,108,256,108,273,92,267],1,1,.41)
			spill(75,334,24)
			cavity([73,148,93,145,139,168,146,196,130,208,143,232,125,250,96,229,66,217,61,193,78,184],"tile",99,203,39)
		14: # Research centre, lab vitrines and fractured entrance canopy
			pane(164,261,23,44,-.53,.88)
			pane(193,282,23,31,-.47,.53)
			pane(77,321,19,33,.46,.83)
			fold([73,281,126,306,104,311,68,294],1,1,.236)
			spill(92,342,14)
			cavity([94,225,126,198,166,206,179,222,178,268,155,280,142,264,117,291,102,271],"tile",129,255,36)
		15: # Bus terminal, clock glass, clock hand and archway
			pane(76,218,24,30,.43,.42)
			wire([77,221,81,226,77,235],1.8)
			pane(64,305,17,35,.49,.8)
			fold([129,249,148,260,148,298,129,287],2,2,.3)
			spill(75,337,19)
			cavity([132,171,151,142,178,146,210,119,233,136,246,169,235,187,193,196,188,214,151,230,140,214],"blue",181,189,32)
		16: # Hangar One, broken arch and misaligned sliding panel
			pane(56,190,28,31,.44,.93)
			pane(87,209,23,41,.46,.58)
			fold([119,272,145,286,145,349,119,339],-2,1,.17)
			wire([72,218,71,240,78,250,83,247])
			spill(58,325,16,"a5b6ce")
			cavity([166,191,177,174,209,155,232,154,260,168,255,185,223,196,214,230,171,247,159,218],"blue",202,208,46)
		17: # Sports court, displaced backboard, bent mesh, concourse doors
			pane(71,314,21,35,.5,.89)
			pane(178,294,33,16,-.5,.69)
			fold([178,205,198,195,198,215,179,225],1,2,.51)
			fold([92,222,137,244,137,261,92,238],-1,0,.24)
			spill(71,341,23,"a1d4de")
			cavity([164,246,184,226,203,226,226,203,263,213,260,248,239,259,229,289,190,307,172,285],"tile",216,263,37)
		18: # Conservatory, cracked dome, sprung fanlight and split door
			pane(77,159,32,36,-.27,.9)
			pane(103,180,17,36,-.22,.49)
			pane(59,319,15,33,.5,.84)
			pane(168,297,16,53,-.5,.71)
			fold([42,269,86,291,80,301,35,277],0,0,.24)
			spill(175,367,22,"c9f5d6",-.48)
			cavity([99,151,120,110,149,103,170,125,174,143,202,177,190,193,175,222,129,207,127,179],"green",148,184,31)
		19: # Round office curtain wall, snapped canopy tie rod
			pane(144,229,28,35,.01,.84)
			pane(176,223,26,39,-.03,.51)
			pane(86,312,15,38,.02,.87)
			fold([62,262,124,277,102,291,56,281],1,2,.21)
			wire([120,229,105,265,103,279,95,294])
			spill(84,346,23,"99daea",.08)
			cavity([100,153,126,156,134,169,174,167,202,145,228,145,225,184,211,207,159,217,141,203,112,198],"glass",166,192,39)
		20: # Wutong villa, side windows and lifted dormer shingles
			pane(190,239,24,26,-.5,.84)
			pane(240,282,26,35,-.52,.62)
			fold([174,158,198,145,203,156,177,169],1,0,.36)
			fold([154,339,181,324,182,341,154,354],0,0,-.3)
			spill(228,343,19,"aec8ce",-.51)
			cavity([53,163,86,177,108,195,113,227,91,252,73,233,45,224,46,197],"timber",80,214,33)
		21: # Ring road apartments, eastern bedroom windows
			pane(190,199,27,32,-.5,.94)
			pane(245,172,30,29,-.5,.57)
			fold([173,227,219,204,218,216,173,238],0,1,.28)
			scratch([199,122,213,137,206,148,217,155,215,170])
			spill(221,341,23,"b9c6ce",-.5)
			cavity([164,133,196,121,204,130,233,116,263,114,258,156,231,189,214,184,172,210,162,177],"tile",210,169,35)
		22: # Hangar Two, roof lights and side service door
			pane(212,136,30,11,.81,.95)
			pane(236,224,42,15,-.49,.92)
			fold([166,322,179,317,179,355,165,362],0,0,.29)
			spill(192,364,18,"6798ae",-.47)
			cavity([37,206,66,180,87,184,109,205,137,221,129,257,109,250,101,283,61,264,54,232],"steel",85,238,34)
		23: # Cold store, buckled right door, detached loading light
			pane(230,220,32,15,-.5,.85)
			fold([104,275,142,293,143,346,105,327],1,1,-.221)
			fold([98,249,146,273,136,286,93,265],1,1,.21)
			wire([117,255,117,279,126,289])
			spill(124,356,18,"bfd5da")
			cavity([161,222,203,203,212,218,240,212,251,252,229,271,200,273,178,283,156,265],"steel",200,251,35)
		24: # Port minimart, dangling produce sign and side refrigerators
			pane(209,195,30,44,-.5,.9)
			pane(207,298,22,28,-.51,.69)
			fold([17,164,48,160,46,209,17,211],3,2,-.32)
			wire([25,154,24,171,36,201])
			spill(207,344,19,"c1e9ff",-.48)
			cavity([63,161,72,169,104,180,105,192,132,203,134,245,103,231,90,241,64,222],"brick",98,216,33)
		25: # Southern fuel stop, loose trim and service entry
			pane(97,257,22,31,.5,.9)
			pane(196,268,19,37,-.5,.63)
			fold([205,183,263,154,263,174,204,205],0,1,.221)
			wire([231,183,234,197,257,219,267,212])
			fold([80,262,102,272,101,282,82,272],0,1,.42)
			spill(87,329,18,"e7b796")
			cavity([40,149,66,141,101,164,106,188,125,204,115,229,83,210,58,217,38,189],"red",77,190,34)
		26: # Sunrise apartments, detached balcony screen and lobby
			pane(55,239,22,32,.5,.85)
			pane(91,258,29,24,.5,.78)
			fold([82,269,124,290,127,299,82,278],0,0,.37)
			fold([55,284,74,294,74,344,55,333],1,2,.25)
			spill(76,342,17)
			cavity([178,263,209,249,238,211,252,217,250,245,235,281,199,314,186,309,171,298],"brick",211,278,33)
		27: # White reef lighthouse, split lantern glass and bent gallery
			pane(98,31,13,31,.02,.83)
			pane(132,31,14,32,-.06,.96)
			pane(111,185,12,20,0.,.85)
			fold([110,291,123,289,124,333,110,333],1,1,-.26)
			fold([119,55,170,57,171,82,122,76],0,1,.22)
			scratch([63,229,92,236,99,246,92,257,89,268])
			spill(122,345,14,"f3d5ab",0.)
			cavity([77,121,101,127,114,139,134,132,151,150,141,183,117,198,81,190,91,163,69,150],"stone",113,172,34)
		28: # Lifeguard cabin, damaged windscreen and torn rail
			pane(104,158,22,37,.46,.83)
			pane(129,169,19,34,.51,.48)
			fold([166,209,202,193,204,231,164,251],1,1,.34)
			wire([181,223,182,252,198,264])
			spill(111,238,17,"d8e5ee")
			cavity([76,108,95,94,112,111,154,130,143,183,111,168,93,186,75,153],"timber",114,154,36)
		29: # Yacht club, broken blue folding doors
			pane(185,314,27,16,-.48,.91)
			pane(239,277,31,19,-.5,.79)
			pane(87,309,20,34,.46,.65)
			fold([165,322,199,305,197,342,166,357],1,1,.21)
			spill(181,358,19,"9ccef4",-.5)
			cavity([44,175,93,159,115,163,146,208,150,252,119,236,104,252,73,225,52,222],"blue",99,215,38)
		30: # Pine lodge, split wooden door and broken eaves
			pane(80,223,22,19,.52,.84)
			pane(129,326,20,32,.48,.73)
			fold([56,275,75,286,75,323,56,314],1,1,.29)
			fold([155,304,221,274,222,288,161,319],0,0,.213)
			spill(80,341,19,"b98955")
			cavity([137,210,151,204,162,185,178,193,186,230,199,258,169,275,151,260,124,255],"timber",165,240,40)

func member(a:Array,w:float,hue:Color):
	var p:=pts(a)
	stroke(p,Color("14111a"),w+2.1)
	stroke(p,hue.darkened(.55),w)
	for j in range(1,p.size()):
		var n:=p[j-1].direction_to(p[j]).orthogonal()*w*.38
		line(p[j-1]+n,p[j]+n,hue.lightened(.08),1.1)
		line(p[j-1]+n*.39,p[j]+n*.39,hue.darkened(.34),.8)
		draw_circle(p[j-1],w*.18,Color("d9aa79"))
func detail(hue:Color):
	var rust:=Color("b1693f")
	var alloy:=Color("93a6b4")
	var beam:=Color("c4854e")
	match slot:
		0:
			member([171,216,200,202,222,205,237,195],4.,alloy)
			member([190,197,189,222,195,240],3.,alloy)
			fold([192,256,232,236,244,246,196,271],0,2,.47)
		1:
			member([181,211,206,199,223,184],6.,rust)
			for j in 4:member([193+j*8,237-j*3,199+j*8,217-j*5],3.,beam)
			wire([236,169,232,188,243,210,239,222])
		2:
			member([32,187,62,201,71,213,97,226],7.,hue)
			fold([48,215,88,235,89,265,48,245],-3,2,.24)
			wire([47,169,54,197,91,220,102,215,107,194])
			scratch([46,157,53,143,42,132,53,118])
		3:
			member([46,179,68,190,84,197],8.,hue)
			member([61,187,64,213,66,248],6.,hue)
			fold([88,198,104,206,105,274,89,266],3,4,.27)
			scratch([110,210,123,204,130,190,125,184,134,170])
		4:
			member([151,196,170,184,195,191,240,163],8.,alloy)
			member([173,159,205,176,218,192],4.,rust)
			fold([180,197,234,169,234,191,180,219],-3,1,.56)
			wire([226,188,225,222,239,239,244,234])
		5:
			member([175,223,201,210,223,197,241,201],6.,alloy)
			fold([198,201,237,182,237,195,198,216],-6,9,.44)
			wire([208,213,207,241,222,259,231,242])
			scratch([178,248,168,264,171,284,162,294])
		6:
			for j in 4:member([65+j*15,161+j*9,57+j*15,179+j*9,69+j*15,191+j*9],5.,hue)
			fold([78,202,129,228,124,258,76,234],-3,6,.34)
		7:
			for j in 3:
				member([120+j*16,240,128+j*16,252+j*6,127+j*14,289],5.,rust)
			wire([129,201,112,244,109,278,130,299,167,292],2.6)
			fold([161,250,175,244,174,299,161,305],4,1,-.31)
		8:
			member([52,223,64,235,94,257,125,265],7.,hue)
			fold([91,268,133,288,130,303,91,283],0,0,.37)
			wire([70,206,66,237,71,251,89,265,121,274])
		9:
			member([168,209,185,222,193,247],4.,alloy)
			fold([159,256,212,238,214,263,165,280],-2,7,.28)
			wire([215,175,207,199,215,222,226,235])
		10:
			member([47,111,68,133,93,143,125,144],6.,alloy)
			member([88,137,89,178,101,208],4.,Color("cf4541"))
			fold([70,156,84,162,82,229,68,221],2,0,-.18)
			scratch([109,216,121,232,122,243,140,260])
		11:
			member([164,144,212,185,227,225],8.,beam)
			member([163,217,195,199,200,174,216,158],6.,beam)
			fold([179,223,221,202,221,229,179,250],3,1,.68)
		12:
			for j in 3:member([163+j*18,208-j*7,160+j*18,233-j*4,166+j*17,251-j*7],4.,alloy)
			fold([175,275,208,258,213,302,177,313],-3,0,-.26)
			wire([191,224,210,268,218,289,229,288])
		13:
			member([73,172,111,191,119,201,140,211],9.,hue)
			fold([67,192,132,225,132,238,67,206],-4,3,.36)
			scratch([94,155,82,138,89,124,76,114])
		14:
			member([110,214,136,236,152,253,181,244],5.,alloy)
			fold([137,206,161,215,159,231,137,223],-2,8,.34)
			wire([130,197,128,222,152,245,168,237])
		15:
			for j in 3:member([144+j*26,145-j*11,170+j*26,167-j*11,179+j*26,197-j*11],5.,alloy)
			fold([172,198,227,173,228,190,168,214],1,4,.33)
		16:
			for j in range(3):
				member([173+j*22,191-j*10,183+j*22,210-j*9,188+j*22,233-j*12],6.,alloy)
			fold([165,212,222,185,225,214,167,239],0,0,.49)
		17:
			member([179,242,207,238,238,219,256,234],8.,hue)
			fold([224,201,264,181,265,226,224,246],-7,12,.44)
			wire([245,193,234,228,233,263,244,272])
		18:
			for j in 3:member([135+j*7,118,115+j*24,158,126+j*28,202],3.,hue)
			member([102,162,124,154,142,157,178,148],4.,alloy)
			for j in 9:
				draw_circle(Vector2(randf2(126,174),randf2(165,192)),randf2(2,5),Color("476338"))
		19:
			member([99,154,134,154,148,174,202,174,225,165],8.,hue)
			member([130,196,152,201,189,201,224,192],5.,alloy)
			fold([176,161,201,158,203,203,176,207],0,1,-.35)
		20:
			member([53,201,97,223,99,245],6.,beam)
			fold([55,211,84,226,80,243,55,228],1,3,.54)
		21:
			member([176,161,216,144,234,159,260,146],7.,hue)
			fold([222,162,255,145,256,182,222,198],0,1,.47)
		22:
			member([56,197,84,211,128,248],6.,alloy)
			member([95,187,90,215,105,256],4.,alloy)
			wire([55,219,70,245,89,249,94,261])
		23:
			for j in 6:member([173+j*11,223-j*4,169+j*11,240-j*2,176+j*11,263-j*3],4.,hue)
			fold([180,260,231,235,235,263,181,289],3,4,-.21)
		24:
			member([70,183,95,198,119,207,130,227],5.,alloy)
			fold([79,248,119,267,122,292,79,272],0,2,.34)
		25:
			member([45,152,74,167,84,164,104,180],5.,alloy)
			fold([53,164,93,184,92,207,52,187],2,1,.5)
			wire([91,201,101,224,94,234,88,231])
		26:
			member([179,296,211,280,226,252,258,239],6.,hue)
			fold([207,262,249,242,247,272,207,294],2,2,.53)
		27:
			member([83,141,121,137,133,158,151,162],4.,rust)
			for j in 4:member([84+j*5,186-j*8,113+j*5,185-j*8],3.,alloy)
			scratch([136,183,127,207,130,219,120,238])
		28:
			member([81,112,104,137,148,156],6.,beam)
			fold([86,118,124,136,124,153,85,136],1,0,.69)
		29:
			for j in 4:member([54+j*14,166+j*6,84+j*14,185+j*7,85+j*14,228+j*3],4.,alloy)
			fold([82,202,118,219,119,237,84,224],0,1,.31)
		30:
			member([136,205,157,224,190,249],8.,beam)
			member([170,184,164,206,165,245],5.,beam)
			fold([131,232,164,249,162,279,129,260],0,1,.49)
	var x:=clampf(hearth.x,49.,251.)
	spill(x,380.-absf(150.-x)*.5,23.,hue.to_html(false),-.5 if x>150 else .5)

