extends RefCounted
## Riverbend. World-space lots, curbs, crossings and radios are shared by the
## simulation and both maps. Save identifiers are stable indices, never draw order.
const FIGURE:=.575
const TOWN := 3200.
const LIMIT := 4200.
const GRADE:=.185
const MOUTH:=3620.
const PIERS:=[Rect2(-2010,3260,180,832),Rect2(1540,3260,200,871),Rect2(2820,3260,160,768)]
const RIDGE:=[Vector2(-3200,300),Vector2(-3570,300),Vector2(-3910,-65),Vector2(-3920,-365),Vector2(-3570,-910),Vector2(-3530,-1480),Vector2(-3870,-2030),Vector2(-3660,-2420),Vector2(-3660,-3030),Vector2(-3080,-3620),Vector2(-2220,-3550),Vector2(-1540,-3780),Vector2(-1000,-3490),Vector2(300,-3540)]
const LOOP:=[Vector2(-3570,300),Vector2(-3500,848),Vector2(-3880,1310),Vector2(-3510,1950),Vector2(-3620,2480),Vector2(-3360,2960),Vector2(-3110,3260)]
const EAST_PATH:=[Vector2(1200,-3200),Vector2(1200,-3580),Vector2(2620,-3580),Vector2(3540,-3150),Vector2(3590,-2130),Vector2(3725,-1220),Vector2(3520,-990),Vector2(3670,225),Vector2(3580,1530),Vector2(3680,3035),Vector2(3320,3260)]
const TRAILS:=[RIDGE,LOOP,EAST_PATH]
const SHORE:=[Vector2(-5800,3710),Vector2(-4200,3570),Vector2(-3200,3650),Vector2(-2580,3780),Vector2(-2040,3690),Vector2(-1590,3820),Vector2(-1120,3870),Vector2(-380,3840),Vector2(215,3670),Vector2(580,MOUTH),Vector2(934,MOUTH),Vector2(1520,3760),Vector2(1990,3730),Vector2(2400,3630),Vector2(2960,3740),Vector2(3700,3830),Vector2(4200,3730),Vector2(5800,3710)]
const WIDTH := 6400.
const MAP_SPAN := LIMIT * 1.41421356237
const XS := [-3000,-2040,-1030,0,1200,2140,3000]
const YS := [-3000,-2030,-910,300,1310,2180,3000]
const WEST := 580.
const EAST := 934.
const MID := (WEST+EAST)*.5
const BRIDGES := [[-2030,180,"北港钢桥"],[300,214,"中央大桥"],[1310,166,"东港大桥"],[2180,171,"南湾桥"]]
const STATIONS := [
	["中央广场塔",-263,514,550,1.,1],
	["东岸电力塔",997,-534,530,.6,1],
	["西南中继塔",-838,1072,615,.85,0],
	["北门通信塔",-824,-1118,610,.7,0],
	["南湾信号塔",1423,1524,625,.75,0],
	["西城消防塔",-2260,560,630,.65,0],
	["西北公园塔",-2260,-2250,610,.9,0],
	["机场调度塔",2360,-2256,675,.85,0],
	["客运总站塔",-2260,2396,590,.75,0],
	["滨水公园塔",2346,1980,650,.8,0],
	["松岭瞭望塔",-3920,236,735,.95,0],
	["渔港导航塔",1327,3422,630,.8,0]]
const RELAY:=2
# kind, x, y, footprint side, horizontal reflection, local name.
const NAMES := ["食品店","枪店","医院","银行","加油站","警察局","仓储站","变电站","公寓","咖啡馆","消防局","住宅","图书馆","酒店","研究所","车站","机库","体育馆","温室","写字楼","灯塔","救生站","港务站","山间驿站"]
const HOUSES := [
	[0,-519,-203,340,false,"中央生鲜超市"],
	[1,-1595,-1490,338,true,"北街装备店"],
	[2,366,-176,306,false,"市立医院"],
	[3,-1538,780,388,true,"西城银行"],
	[4,-2530,-330,368,false,"西环加油站"],
	[5,-468,768,374,false,"中央警察局"],
	[6,1664,792,362,false,"东港货运站"],
	[7,1668,-358,367,false,"东岸变电站"],
	[8,-1548,-320,374,true,"榆树公寓"],
	[9,-548,1716,332,false,"南街咖啡馆"],
	[10,-2520,796,389,true,"西环消防局"],
	[11,-2538,-2544,298,true,"湖光别墅"],
	[12,-1526,-2510,402,false,"市立图书馆"],
	[13,1665,1736,355,false,"南湾大酒店"],
	[14,-510,-2514,373,true,"生命科学研究所"],
	[15,-2520,2580,390,false,"西南客运站"],
	[16,1663,-2496,375,false,"空港一号机库"],
	[17,-1520,2576,352,true,"新城体育中心"],
	[18,-2510,1740,341,false,"植物园温室"],
	[19,2553,-356,350,true,"东港商务中心"],
	[11,-1556,1743,316,false,"梧桐别墅"],
	[8,-2532,-1470,352,false,"环城公寓"],
	[16,2568,-1470,332,true,"空港二号机库"],
	[6,2576,799,326,true,"东区冷链库"],
	[0,2548,2582,311,true,"新港便利店"],
	[4,1670,2573,342,true,"南郊加油站"],
	[8,-521,2582,318,false,"朝阳公寓"],
	[20,282,3430,207,false,"白礁灯塔"],
	[21,-1190,3494,182,false,"月牙湾救生站"],
	[22,2120,3454,243,false,"东港游艇会"],
	[23,-3850,780,271,true,"松岭山庄"]]
# The order of the first four slots is preserved for imported test runs.
# Front direction in ground octants (0 east on the world axes, 2 south).
const PARKED := [
	[0,371,404,0],[5,-151,793,2],[15,1470,-1750,0],[20,2565,-2540,2],
	[1,-1333,1178,4],[2,-2380,-1886,0],[3,-2350,2273,4],[4,-1360,-2876,0],
	[6,115,-171,2],[7,-880,-249,2],[8,1330,778,2],[9,-2195,829,2],
	[10,2282,684,6],[11,1860,1163,4],[12,-570,-1720,6],[13,-626,-1215,0],
	[14,-889,633,2],[16,-1302,-1772,2],[17,1690,-1230,0],[18,2490,-1794,4],
	[19,2040,-2450,2],[21,365,-2550,0],[3,1326,1765,2],[2,-905,1789,6],
	[1,2281,-495,2],[0,-1882,-600,6],[7,2838,2469,6],[4,-435,2876,0],
	[8,-400,-767,0],[0,-1840,2804,6],[3,110,-486,2],[11,2935,980,2],
	[6,441,-557,0],[5,-538,1132,4],[1,-2255,-657,6],[2,2025,2630,6]]
const HELIPADS:=[Vector2(2565,-2540),Vector2(365,-2550)]
const PARKS:=[Vector2(354,811),Vector2(365,1752),Vector2(2568,1733),Vector2(363,2588)]
const ZONES := ["中央商务区","东岸工业区","河畔公园","北门管制区","西北住宅区","南站社区","国际空港","港湾新区"]
const LAMP:=0
const BIN:=1
const HYDRANT:=2
const TREE:=3
const BENCH:=4
const LIGHT:=5
const STOP:=6
const SKIP:=7
const MAPLE:=8
const STREET_WIDTHS:=[74.,26.,24.,163.,77.,70.,152.,77.,166.]
# Ground footprints of curb fixtures, excluding tree canopies and lamp arms.
const POST_HALF:=[Vector2(9,9),Vector2(11,11),Vector2(9,9),Vector2(16,16),Vector2(30,12),Vector2(11,11),Vector2(49,17),Vector2(28,22),Vector2(16,16)]
var water:Array[Rect2]=[]
var rocks:Array[Rect2]=[]
var sea:Array[Rect2]=[]
var navigation_water:Array=[]
var solids:Array[Rect2]=[]
var buildings:Array=[]
var furniture:Array=[]
var streets:Array=[]
var plots:Array=[]
var street_index:Dictionary={}
var vehicle_posts:Dictionary={}
const CELL_SIZE:=600.

func _init():
	var last=-LIMIT-1500.
	for bridge in BRIDGES:
		water.append(Rect2(WEST,last,EAST-WEST,bridge[0]-bridge[1]-last))
		last=bridge[0]+bridge[1]
	water.append(Rect2(WEST,last,EAST-WEST,MOUTH-last))
	for h in HOUSES:
		var p:=Vector2(h[1],h[2])
		var side:float=h[3]
		var bounds:=Rect2(p-Vector2.ONE*side*.5,Vector2.ONE*side)
		solids.append(bounds)
		buildings.append({"art":h[0],"p":p,"width":side*1.465,"flip":h[4],"title":h[5],"bounds":bounds})
	for x in XS:
		var r=road_r(x)
		streets.append(Rect2(x-r,-TOWN,2*r,WIDTH))
	for y in YS:
		var r=road_r(y)
		if bridge_at(y)>=0: streets.append(Rect2(-TOWN,y-r,WIDTH,2*r))
		else:
			streets.append(Rect2(-TOWN,y-r,WEST+TOWN-72,2*r))
			streets.append(Rect2(EAST+72,y-r,TOWN-EAST-72,2*r))
	for i in XS.size()-1:
		var x1=XS[i]+road_r(XS[i])
		var x2=XS[i+1]-road_r(XS[i+1])
		for j in YS.size()-1:
			var y1=YS[j]+road_r(YS[j])
			var y2=YS[j+1]-road_r(YS[j+1])
			if i==3:
				plots.append(Rect2(x1,y1,WEST-x1,y2-y1))
				plots.append(Rect2(EAST,y1,x2-EAST,y2-y1))
			else: plots.append(Rect2(x1,y1,x2-x1,y2-y1))
	_dress()
	_outskirts()

static func road_r(coord:int)->float:
	if coord in [0,300,1200]: return 159.
	if coord in [-2030,-2040,2180]: return 147.
	return 131.

static func bridge_at(y:float)->int:
	for i in BRIDGES.size():
		if absf(y-BRIDGES[i][0])<=BRIDGES[i][1]: return i
	return -1

static func district(p:Vector2)->String:
	if p.y>=TOWN:
		for pier in PIERS:
			if pier.has_point(p): return "观海栈桥"
		if p.y>=coast_y(p.x): return "望海湾"
		if p.x<WEST: return "月牙海滩" if p.x<0 else "白礁岬"
		if p.x>EAST: return "东港码头"
	if p.x< -TOWN: return "松岭步道"
	if p.y< -TOWN and (p.x<WEST or p.x>EAST): return "北山林场"
	if p.x>TOWN: return "东郊绿道"
	if p.x>WEST and p.x<EAST:
		var bridge=bridge_at(p.y)
		return BRIDGES[bridge][2] if bridge>=0 else "澄江"
	if p.x>=EAST:
		if p.y< -910: return ZONES[6]
		if p.y>1310: return ZONES[7]
		return ZONES[1]
	if p.x>155 and p.y>459: return ZONES[2]
	if p.y< -910: return ZONES[4] if p.x< -1030 else ZONES[3]
	if p.y>1310: return ZONES[5]
	return ZONES[0]

func water_blocked(p:Vector2,margin:float)->bool:
	if p.y>3500.-margin and p.y+margin>=coast_y(p.x):
		for pier in PIERS:
			if margin*2.>=minf(pier.size.x,pier.size.y):continue
			if pier.grow(-margin).has_point(p): return false
		return true
	if p.x<WEST-margin or p.x>=EAST+margin: return false
	for segment in water:
		if segment.grow(margin).has_point(p): return true
	return false

func desc(p:Vector2)->String:
	for e in buildings:
		if e.bounds.grow(16).has_point(p): return e.title
	return district(p)

func furnish(id:int,p:Vector2,flip:=false,scale:=1.):
	if id==LAMP and p.distance_squared_to(Vector2(-1550,150))<110.*110.: return
	if maxf(absf(p.x),absf(p.y))>LIMIT-32 or water_blocked(p,20.): return
	for rect in solids:
		if rect.grow(32.).has_point(p): return
	for loc in STATIONS:
		var access:=182. if id in [BENCH,STOP,SKIP] else 128.
		if p.distance_squared_to(Vector2(loc[1],loc[2]))<access*access: return
	for v in PARKED:
		var apron:=195. if v[0]>=20 else 128.
		if p.distance_squared_to(Vector2(v[1],v[2]))<apron*apron: return
	for other in furniture:
		if p.distance_squared_to(other.p)<maxf(69.,(other.width+STREET_WIDTHS[id]*scale)*.48)**2: return
	var fresh={"prop_id":id,"p":p,"flip":flip,"width":STREET_WIDTHS[id]*scale}
	furniture.append(fresh)
	var key:=Vector2i((p/CELL_SIZE).floor())
	if not street_index.has(key): street_index[key]=[]
	street_index[key].append(fresh)
	var half:Vector2=POST_HALF[id]*scale
	if flip: half=Vector2(half.y,half.x)
	if not vehicle_posts.has(key): vehicle_posts[key]=[]
	vehicle_posts[key].append(Rect2(p-half,half*2.))

func visible_props(p:Vector2)->Array:
	var sector:=Vector2i((p/CELL_SIZE).floor())
	var out:=[]
	for x in range(sector.x-2,sector.x+3):
		for y in range(sector.y-2,sector.y+3):
			var a=street_index.get(Vector2i(x,y))
			if a!=null: out.append_array(a)
	return out

func _dress():
	for k in range(0,14):
		var y=-2910+k*440
		if bridge_at(y)!=-1: continue
		furnish(LAMP,Vector2(EAST+42,y),true,.88)
		if y< -430 or y>400: furnish(LAMP,Vector2(WEST-40,y),false,.88)
	# Reserve the bus platforms and park paths before adding regular curb fixtures.
	for row in [[-1280,492],[-1870,-702],[1396,543],[-822,2334],[2330,2437],[-2720,2345],[1886,-1834],[195,1054],[-2623,-1118]]:
		furnish(STOP,Vector2(row[0],row[1]),row[0]>0)
	for i in PARKS.size():
		var park=PARKS[i]
		for j in [-1,1]:
			for k in [-1,1]:
				furnish(TREE if (i+j+k)%3 else MAPLE,park+Vector2(j*121,k*174),j>0,1.+.065*j)
			furnish(BENCH,park+Vector2(97*j,0),j>0)
			furnish(BIN,park+Vector2(91*j,82*j),j>0)
	for i in XS.size():
		var x=XS[i]
		var rx=road_r(x)
		for j in YS.size():
			var y=YS[j]
			var ry=road_r(y)
			var facing=1 if (i+j)%2 else -1
			var q=Vector2(x,y)
			var edge=Vector2(rx+30,ry+30)
			if x in [0,1200,-1030,2140] or y in [-2030,300,2180]:
				furnish(LIGHT,q+edge*Vector2(facing,-facing),facing<0)
				furnish(LIGHT,q+edge*Vector2(-facing,facing),facing>0)
			furnish(LAMP,q+edge*facing,facing>0)
			furnish(HYDRANT,q+Vector2(-edge.x*facing,-edge.y*facing),facing<0)
			if i+1<XS.size() and i!=3:
				var cx=(x+XS[i+1])*.5
				furnish(LAMP,Vector2(cx,y-edge.y),false)
				furnish(MAPLE if (i+j)%3==1 else TREE,Vector2(cx-100,y+edge.y),true,.85)
				furnish(BENCH if (i+j)%2 else BIN,Vector2(cx+77,y+edge.y))
			if j+1<YS.size():
				var cy=(y+YS[j+1])*.5
				furnish(LAMP,Vector2(x+edge.x,cy+75),true)
				furnish(BIN,Vector2(x+edge.x,cy-49))
				furnish(TREE if (i+j)%3 else MAPLE,Vector2(x-edge.x,cy),false,.88)
	for h in buildings:
		var p=h.p
		var extent=h.bounds.size.x*.5
		if h.art in [0,1,6,7,8,9,10,16]:
			furnish(SKIP,p+Vector2(-extent-60,extent-72),true)
		if h.art in [2,5,9,12,13,15,19]:
			furnish(BENCH,p+Vector2(extent-6,extent+46),true)
			furnish(BIN,p+Vector2(-extent+18,extent+48))
		if h.art in [11,12,18,13,15,17]:
			furnish(TREE,p+Vector2(-extent-61,-80),true,1.17)
			furnish(MAPLE,p+Vector2(extent+63,90))

static func coast_y(x:float)->float:
	for i in range(1,SHORE.size()):
		var a:Vector2=SHORE[i-1]
		var b:Vector2=SHORE[i]
		if x<=b.x: return remap(x,a.x,b.x,a.y,b.y)
	return SHORE.back().y

static func elevation(x:float)->float:
	return maxf(0.,-TOWN-x)*GRADE

static func projected(p:Vector2)->Vector2:
	return p-Vector2.ONE*(elevation(p.x)*1.41421356)

func forest(id:int,p:Vector2,width:float,solid:=0.,flip:=false):
	var key:=Vector2i((p/CELL_SIZE).floor())
	if not street_index.has(key): street_index[key]=[]
	street_index[key].append({"p":p,"nature":id,"width":width,"flip":flip})
	if solid>0.: rocks.append(Rect2(p-Vector2.ONE*solid*.5,Vector2.ONE*solid))

func _outskirts():
	# Obstacles on the headland share the same footprint for bullets, walking and routing.
	for v in [[-3940,-1100,565,320],[-3470,-480,337,164],[-3990,-2710,430,230],[-3440,-1880,267,123],[-3910,1810,411,217],[-4010,2730,490,254],[-3480,1400,303,140],[-2370,-3990,565,320],[-1000,-3950,543,316],[2075,-3990,588,328],[3630,-3790,609,340],[4030,530,468,238]]:
		forest(1 if v[2]>355 else 2,Vector2(v[0],v[1]),v[2],v[3],v[0]%3==0)
	var rng=RandomNumberGenerator.new()
	rng.seed=4049
	for i in range(19):
		var u=-4620+i*506
		var snow=i%4 in [1,2]
		forest(0 if snow else 1,Vector2(-4540+rng.randf_range(-95,66),u),rng.randf_range(731,1050),0.,i%2==0)
		if u<460 or u>1160: forest(1 if snow else 0,Vector2(u,-4530+rng.randf_range(-70,75)),rng.randf_range(820,1230),0.,i%3==0)
		forest(1,Vector2(4430,u),rng.randf_range(550,790),0.,i%2==0)
	for i in range(36):
		var u=-4040+i*204.
		for p in [Vector2(rng.randf_range(-4180,-3320),u),Vector2(u,rng.randf_range(-4190,-3340)),Vector2(rng.randf_range(3370,4190),u)]:
			if p.x>315 and p.x<1140 or p.y>3160: continue
			if p.distance_to(Vector2(-3920,236))<220 or p.distance_to(Vector2(-3850,780))<356: continue
			if p.x< -3200 and (absf(p.y-300)<165 or absf(p.y+2030)<127 or absf(p.y+910)<120): continue
			var clear=true
			for trail in TRAILS:
				for j in range(1,trail.size()):
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p,trail[j-1],trail[j]))<147.: clear=false;break
			if clear: forest(3,p,rng.randf_range(179,288),0.,i%2==0)
	for x in [-3720,-3400,-2912,-2520,-2170,-1615,-1440,-902,-535,-197,61,442,1080,1820,2470,2690,3210,3620,3980]:
		forest(4,Vector2(x,3350+rng.randf_range(-7,174)),rng.randf_range(143,200),0.,x%3==0)
	for x in [-3460,-2750,-2400,-1560,-784,-470,-95,1090,2430,3200,3480,3830]:
		forest(5,Vector2(x,coast_y(x)-143),132.+rng.randf_range(-7,8),0.,x%3==0)
	for v in [[-2160,3930,6],[-1660,4090,7],[1380,3980,6],[1970,4060,7],[2610,3870,7],[3140,3990,6],[3850,4310,7],[-510,4140,6]]:
		forest(v[2],Vector2(v[0],v[1]),242. if v[2]==6 else 331.,0.,v[0]>1700)
	for x in [-3790,-3340,-2400,-1750,-953,-120,475,1020,1480,2430,3070,3650]:
		furnish(LAMP,Vector2(x,3220),x>0)
	for x in [-2820,-1330,-680,1200,2620,3430]:
		furnish(BENCH,Vector2(x,3320),true)
		furnish(BIN,Vector2(x+95,3320))
	# Approximate the surf conservatively for the shared routing field.
	var cuts=[]
	for x in range(-4320,4321,48): cuts.append(float(x))
	for r in PIERS: cuts.append(r.position.x);cuts.append(r.end.x)
	cuts.sort()
	for j in range(1,cuts.size()):
		var x:float=cuts[j-1]
		var x2:float=cuts[j]
		if x2==x: continue
		var top=minf(coast_y(x),coast_y(x2))
		for r in PIERS:
			if x>=r.position.x and x2<=r.end.x: top=r.end.y
		sea.append(Rect2(x,top,x2-x,4600.-top))
	navigation_water=water+sea
