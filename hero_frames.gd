extends RefCounted
## Registration for the painted cels. Every grounded action uses the exact same
## jacket, head, arms and SMG for a given view. Leg pieces have a separate pivot.
enum {RUN, WALK, SIDE, BACK, SNEAK, STAND}
const MOTIONS={"run":RUN,"walk":WALK,"side":SIDE,"back":BACK,"sneak":SNEAK}
const NAMES=["run","walk","strafe","retreat","sneak","jump"]
const SCALE:=.452
# S, SE, E, NE, N. The other three views use a reflected parent transform.
const UPPER_TOP=[0,289,567,838,1109]
const BELT_X=[165,160,149,155,163]
const BELT_Y=[141,417,687,952,1227]
const MUZZLE=[Vector2(166,92),Vector2(238,379),Vector2(263,648),Vector2(238,907),Vector2(161,1117)]

# Source pixel guides. Each row lists the pelvis centre and sole for four steps.
const ANCHORS=[
	[ # Sprint
		[142,[166,426,693,956],[280,281,279,279]],
		[416,[157,414,688,956],[562,557,562,557]],
		[685,[139,407,676,940],[830,822,822,822]],
		[950,[156,421,690,954],[1103,1105,1108,1097]],
		[1230,[160,423,694,959],[1395,1390,1395,1393]]
	],
	[ # Walk
		[142,[164,417,682,947],[283,283,283,283]],
		[422,[164,419,681,950],[559,559,559,559]],
		[686,[157,417,679,947],[830,831,830,832]],
		[954,[163,423,684,954],[1108,1107,1107,1101]],
		[1232,[161,419,681,946],[1393,1392,1393,1392]]
	],
	[ # Lateral steps
		[145,[164,450,701,975],[274,273,274,272]],
		[429,[161,439,688,963],[559,559,559,559]],
		[702,[149,417,675,952],[833,833,833,833]],
		[970,[151,424,679,964],[1104,1105,1105,1102]],
		[1245,[160,436,684,974],[1388,1388,1388,1387]]
	],
	[ # Backpedal
		[142,[159,413,677,949],[284,286,279,285]],
		[431,[154,406,670,939],[570,573,565,573]],
		[713,[135,396,653,931],[846,849,844,848]],
		[974,[134,390,648,919],[1107,1116,1111,1115]],
		[1251,[149,403,659,926],[1385,1397,1390,1396]]
	],
	[ # Low, bent-knee steps
		[216,[158,433,699,974],[302,297,302,294]],
		[485,[121,403,683,961],[579,570,579,574]],
		[736,[109,393,673,944],[838,833,838,836]],
		[1004,[137,417,699,976],[1109,1106,1105,1105]],
		[1280,[155,433,711,984],[1377,1374,1377,1374]]
	],
	[ # Neutral stance
		[141,[165],[285]],[417,[160],[564]],[687,[149],[836]],
		[952,[155],[1103]],[1227,[163],[1386]]
	]
]
# Cell edges in the original atlases. Wide lateral steps need extra space.
const EDGES=[
	[20,290,555,822,1093],[26,292,550,808,1081],
	[1,310,584,807,1119],[12,278,534,796,1092],
	[12,298,563,850,1119],[32,290]
]
# Uniform leg scales preserve the line width and allow a lower stance without
# changing the size of the face or weapon. Tall rear views include foreshortening.
const LEG_SCALE=[
	[1.0,.98,1.0,.96,.91],[1.02,1.05,1.0,.97,.94],
	[.91,.90,.90,.91,.88],[.89,.90,.94,.90,.90],
	[.76,.78,.79,.77,.75],[1.,1.,1.,1.,1.]
]
# Short contour paths in hip-local coordinates. On low poses the knees come
# above the belt. The silhouette follows the tops of the thighs, not the arms.
const KNEES=[
	[[-78,27],[-70,13],[-61,3],[-49,0],[-24,-2],[31,-2],[48,4],[58,9],[67,21],[74,27]],
	[[-65,24],[-56,8],[-49,-9],[-37,-19],[-19,-12],[1,-2],[32,5],[55,6],[63,10],[73,26]],
	[[-60,29],[-49,9],[-44,-2],[-35,-9],[-24,-12],[-4,-5],[12,5],[36,15],[63,15],[75,20],[86,28]],
	[[-68,25],[-57,9],[-46,-2],[-34,-9],[-6,-7],[22,1],[39,11],[54,13],[65,25]],
	[[-69,27],[-61,11],[-50,3],[-34,-5],[8,-7],[29,-2],[45,8],[55,17],[61,28]]
]
const LEAN=[.085,.015,.0,-.09,.12,0.]
const SWAY=[1.3,.7,1.2,.85,.6,0.]
# Jump poses already share the base reference sheet. Their raised knees cover
# the belt, so use the intact full-body cels for takeoff, flight and landing.
const AIR_X=[427,694,959]
const AIR_TOP=[[55,334,607,871,1151],[0,289,567,838,1109],[49,335,611,869,1141]]
const AIR_BOTTOM=[[284,563,833,1092,1384],[219,500,774,1046,1310],[286,563,834,1099,1386]]
const AIR_TIP=[
	[Vector2(5,97),Vector2(78,97),Vector2(100,89),Vector2(77,77),Vector2(0,8)],
	[Vector2(0,92),Vector2(71,90),Vector2(90,81),Vector2(73,69),Vector2(0,8)],
	[Vector2(6,98),Vector2(80,99),Vector2(107,86),Vector2(83,78),Vector2(0,8)]
]

static func pose(s, row:int, flip:bool)->Dictionary:
	var motion:int=MOTIONS.get(s.motion,STAND)
	if s.duck>=.75: motion=SNEAK
	elif motion==SNEAK: motion=WALK
	var step:=posmod(int(s.phase*2/PI),4)
	if motion==SIDE and (Vector2.from_angle(s.face).cross(s.vel)<0)!=flip:
		step=3-step
	if motion==STAND: step=0
	var key:Array=ANCHORS[motion][row]
	var y:int=key[0]
	var x:int=key[1][step]
	var floor_y:int=key[2][step]
	var left:int=EDGES[motion][step]
	var right:int=EDGES[motion][step+1]
	var leg_scale:float=LEG_SCALE[motion][row]*SCALE
	var sway:float=SWAY[motion]*sin(s.phase)
	return {"motion":motion,"step":step,"x":x,"floor_y":floor_y,
		"legs":Rect2(left,y,right-left,floor_y-y),"leg_scale":leg_scale,
		"hip":Vector2(sway,-(floor_y-y)*leg_scale)}
