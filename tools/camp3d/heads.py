"""Camp tooling. Each head is built around one pivot. All outlet coordinates
are recorded while building the actual tips, in the same +X facing basis.
"""
def bind(factory):
 globals().update({k:factory[k] for k in (
  'box','tube','cyl','fan','mast','pipe','panel','stripe','vent','tank','dish','ring','rail',
  'D','I','G','M','S','W','Y','O','R','A','T','B','H','P','K','L','F','pi','sin','cos')})

brass='ffc046';navy='193760';ice='+46f5ff';coal='070e1c';olive='586733';tan='c0965b'
heads=[2,5,8,22,7,13]
wind_blades=[3,3,4,5,6,8]
ports={}
def optic(x,y,z,r,col=ice):
 box(x,y,z,r*2.8,r*2.4,2*r,I)
 tube((x+r,y,z),(x+1.62*r,y,z),r,S,12)
 tube((x+1.62*r,y,z),(x+1.72*r,y,z),r*.72,col,12)
 box(x,y,z+r,r*2.89,r*2.05,.046,A if col==ice else R)

def hub(w,h,color):
 cyl(0,0,.032,.57,.1,M,16,.51)
 cyl(0,0,.132,.519,.13,D,16)
 box(-.105,0,h*.5+.136,.835,w,h,I)
 box(-.273,0,h+.143,.496,w*.88,.081,color)
 for s in [-1,1]:
  box(.006,s*w*.429,h*.5+.15,.523,.11,h*.8,G,roll=-.16)

def piece(y,z,x0,x1,r,c,end=None):
 tube((x0,y,z),(x1,y,z),r,c,12,end)

def tip(k,n,x,y,z,r):
 # The dark disc is the actual muzzle, independent of decorative cooling fins.
 piece(y,z,x-.042,x-.008,r,S if n<5 else brass)
 piece(y,z,x-.009,x,r*.75,coal)
 ports[k,n].append((x,y,z))

def side_armor(y,z,side,w,h,col,n):
 box(-.155,side*y,z,w,.19,h,col,roll=-.14)
 box(-.201,side*(y+.101),z+.026,w*.72,.049,h*.547,D,roll=-.14)
 for i in range(3):
  box(-.2+(i-1)*w*.175,side*(y+.132),z+.018,.062,.028,h*.37,ice if n>=4 else M,roll=.22)
 box(-.273,side*y,z+h*.48,w*.69,.21,.089,brass if n==5 else S)

def sentry(n):
 # 1, 2, 3, 4, 6, 8. At 3 the single breech splits into two elevated pods.
 hub([.59,.94,1.13,1.45,1.59,1.736][n],.39 if n<3 else .549,A)
 if n<3:
  for s in [-1,1]:
   side_armor([.332,.49,.616][n],.427,s,.809,.438,S,n)
  optic(-.067,0,.651 if n<2 else .77,.107,'+ff4432')
  if n==2:
   box(-.225,0,.583,.721,1.089,.126,A)
   for s in [-1,1]:box(-.34,s*.408,.72,.46,.2,.237,T,roll=.23)
  offsets=[[(0,.406)], [(-.278,.426),(.278,.426)], [(-.437,.424),(0,.551),(.437,.424)]][n]
 else:
  box(-.218,0,.794,.647,.491,.284,navy)
  optic(.034,0,1.02 if n>=4 else .894,.149)
  offsets=[]
  for s in [-1,1]:
   y=s*[.52,.573,.603][n-3]
   box(-.106,y,.591,.968,.592,.726,T,roll=-.072)
   side_armor(abs(y)+.333,.606,s,1.039,.649,A if n==3 else W,n)
   if n==3:offsets+=[(y,.416),(y,.806)]
   elif n==4:
    offsets+=[(y-.185,.448),(y+.185,.448),(y,.804)]
    box(-.28,y,.973,.512,.518,.132,A)
   else:
    offsets+=[(y-.181,.422),(y+.181,.422),(y-.181,.829),(y+.181,.829)]
    box(-.116,y,1.037,.901,.636,.225,navy,roll=.154)
    box(-.037,y,1.144,.71,.485,.062,brass,roll=.154)
    box(-.031,y,1.18,.511,.136,.047,ice,roll=.154)
    mast(-.48,y,1.104,.429)
  if n>=4:
   box(-.58,0,.864,.323,1.653,.341,G)
   for y in [-.31,0,.31]:box(-.591,y,1.06,.29,.155,.097,A)
 for y,z in offsets:
  x=[1.31,1.468,1.584,1.561,1.694,1.791][n]
  if n==2 and y==0:x+=.195
  if n>=3 and z>.6:x-=.193
  r=[.136,.117,.107,.115,.098,.102][n]
  piece(y,z,.204,.763,r*1.49,I)
  piece(y,z,.701,.867,r*1.577,A if n<5 else brass)
  piece(y,z,.863,x-.19,r,M)
  piece(y,z,x-.247,x-.029,r*1.341,D)
  if n>=3:piece(y,z,x-.22,x-.15,r*1.387,A if n<5 else brass)
  tip(2,n,x,y,z,r*1.143)

def belt(s,y,z,drum=False):
 if drum:
  tube((-.25,s*(y-.27),z),(-.25,s*(y+.13),z),.299,olive,16)
  for off in [-.239,.086]:tube((-.25,s*(y+off),z),(-.25,s*(y+off+.043),z),.307,I,16)
  tube((-.25,s*(y+.127),z),(-.25,s*(y+.162),z),.168,Y,12)
 else:
  box(-.21,s*y,z,.688,.291,.503,olive)
  box(-.21,s*y,z+.249,.702,.31,.061,G)
  for x in [-.431,.009]:box(x,s*y,z,.071,.315,.52,I)
 for i in range(7):
  a=i*pi/11
  x=-.256+.273*sin(a)
  zz=z+.257+.185*sin(a)
  tube((x-.087,s*(y-i*.049),zz),(x+.137,s*(y-i*.049),zz),.034,brass,8)
  tube((x+.137,s*(y-i*.049),zz),(x+.219,s*(y-i*.049),zz),.035,O,8,.002)

def machine(n):
 # Open yoke -> box feed -> drum feed -> offset weapons -> paired rotary banks.
 hub([.41,.76,.87,1.27,1.42,1.48][n],.267 if n<3 else .42,Y)
 centers=[[0],[-.233,.233],[-.334,.334],[-.482,0,.482],[-.523,.523],[-.546,.546]][n]
 for s in [-1,1]:
  if s<0 or n>1:belt(s,[.391,.59,.669,.861,.968,.968][n],.396 if n<3 else .597,n in (2,4,5))
  if n>=3:
   box(-.45,s*.649,.759,.484,.165,.531,Y,tilt=s*-.26)
   box(-.45,s*.721,.997,.505,.172,.12,I)
 if n>=2:
  optic(-.154,0,.95 if n>=4 else .85 if n==3 else .714,.093,'+ff5b24')
  box(-.267,0,.625 if n==2 else .77,.253,.131,.37,G)
 if n>=4:
  box(-.49,0,.937,.245,1.32,.135,Y if n==4 else brass)
  for s in [-1,1]:
   box(-.083,.519*s,1.03,.947,.563,.143,olive if n==4 else Y,roll=.22)
   for j in [-1,1]:box(-.079,.519*s+j*.14,1.107,.732,.079,.048,D,roll=.22)
 if n==5:
  box(-.56,0,1.152,.398,.655,.341,I)
  optic(-.351,0,1.21,.146)
  mast(-.721,-.23,1.22,.423)
 for center in centers:
  z=.439 if n<3 else .582
  box(-.049,center,z,.8,.284 if n<4 else .415,.289 if n<4 else .651,D)
  box(-.059,center,z+(.144 if n<4 else .323),.752,.225 if n<4 else .386,.071,Y if n<5 else brass)
  offsets=[(0,0)] if n<4 else [(0,-.179),(0,.179)] if n==4 else [(-.151,-.132),(.151,-.132),(0,.152)]
  for dy,dz in offsets:
   y=center+dy;zz=z+dz
   end=[1.351,1.539,1.714,1.698,1.72,1.805][n]-(.133 if dz>0 or n==3 and center!=0 else 0.)
   piece(y,zz,.25,1.057,.115,I)
   for j in range(4):piece(y,zz,.425+j*.166,.491+j*.166,.136,G)
   piece(y,zz,1.053,end-.108,.068 if n<4 else .081,S)
   piece(y,zz,end-.231,end-.017,.111,D)
   piece(y,zz,end-.239,end-.173,.114,Y if n>=2 else G)
   tip(8,n,end,y,zz,.088)
  if n==5:
   for x in [.427,1.052,1.339]:piece(center,z,x,x+.107,.322,I if x!=1.052 else brass)

def howitzer(n):
 # Long stepped brakes on a single rail, then split receivers and a raised deck.
 hub([.787,1.013,1.263,1.364,1.668,1.812][n],.555 if n<3 else .661,R)
 for s in [-1,1]:
  y=[.429,.541,.677,.796,.949,1.021][n]
  side_armor(y,.484 if n<3 else .599,s,.906 if n==0 else 1.245,.604 if n<3 else .791,R if n!=5 else W,n)
  if n>=1:
   box(-.286,s*(y-.15),.831 if n<3 else 1.002,.727,.331,.144,I)
   box(-.297,s*(y-.15),.901 if n<3 else 1.077,.549,.304,.085,R if n<5 else brass)
  if n>=3:
   tank(-.736,.332*s,.421,.199,.629,R,brass)
   box(-.089,s*y,1.101,.691,.207,.223,R,roll=-.23)
 if n>=2:optic(-.277,0,.949 if n<4 else 1.244,.128)
 if n==5:
  box(-.386,0,1.242,.571,1.669,.19,I)
  for s in [-1,1]:
   box(-.314,s*.569,1.367,.625,.495,.151,R)
   for j in range(3):box(-.484+.181*j,s*.569,1.453,.081,.377,.056,brass)
   mast(-.738,.549*s,.886,.675)
 offsets=[[(0,.486)],[(0,.553)],[(-.347,.519),(.347,.519)],[(-.471,.568),(.471,.568)],[(-.657,.513),(.657,.513),(0,.904)],[(-.58,.48),(.58,.48),(-.58,.992),(.58,.992)]][n]
 for y,z in offsets:
  x=[1.586,1.854,1.766,1.908,1.887,1.948][n]-(.293 if z>.8 else 0.)
  r=.167 if n<2 else .131 if n!=3 else .154
  piece(y,z,.239,.791,r*1.47,I)
  piece(y,z,.648,.874,r*1.52,R)
  piece(y,z,.871,x-.298,r,M)
  if n>=1:
   piece(y,z,.95,1.096,r*1.162,brass if n==5 else I)
   box(x-.205,y,z,.37,r*2.55,r*2.441,D)
   for q in [-.319,-.158]:box(x+q,y,z,.068,r*2.629,r*2.512,R if n<5 else brass)
  else:piece(y,z,x-.354,x-.04,r*1.27,D)
  piece(y,z,x-.153,x-.025,r*1.208,I)
  tip(22,n,x,y,z,r*1.065)
  if n in [1,3]:
   for s in [-1,1]:
    yy=y+s*.271
    piece(yy,z,.248,.786,.081,G)
    piece(yy,z,.791,1.126,.057,S)
    box(1.083,yy-s*.066,z,.11,.225,.111,I)

def mortar(n):
 # Split the inclined rack front-to-back without changing the firing vector.
 hub([.726,.993,1.327,1.369,1.696,1.77][n],.236,O)
 rack=[[(0,0)],[(-.36,0),(.36,0)],[(-.599,0),(0,0),(.599,0)],[(-.357,-.345),(.357,-.345),(-.357,.345),(.357,.345)],[(i*.601,j*.289) for j in [-1,1] for i in [-1,0,1]],[(i*.507,j*.291) for j in [-1,1] for i in [-1.5,-.5,.5,1.5]]][n]
 for s in [-1,1]:
  y=[.379,.702,.906,.786,.947,1.097][n]
  box(-.076,s*y,.451,.737,.139,.662,O if n>=2 else S,roll=.218)
  tube((0,s*(y-.196),.477),(0,s*(y+.145),.477),.174,I)
  tube((0,s*(y+.131),.477),(0,s*(y+.177),.477),.097,brass if n>=4 else M,8)
  if n>=3:
   tube((-.517,y*s,.2),(-.16,y*s,1.114),.08,M,10)
   box(-.187,y*s,1.07,.423,.167,.322,I,roll=.42)
   box(-.184,(y+.093)*s,1.077,.306,.041,.116,ice,roll=.42)
 if n>=4:
  box(-.712,0,.546,.358,1.531,.447,G,roll=-.26)
  for j in [-1,0,1]:box(-.783,.416*j,.812,.317,.294,.152,O,roll=-.26)
 if n==5:
  for q in [-.569,.569]:
   box(.056,q,.818,1.143,1.075,.382,navy,roll=.48)
   box(.117,q,.963,1.135,1.045,.088,brass,roll=.48)
 for y,d in rack:
  r=[.257,.233,.206,.226,.202,.194][n]
  end=[1.525,1.68,1.77,1.652,1.702,1.798][n]-(.094 if d>0 else .0)
  if n==2 and y==0:end+=.216
  def point(u):return (u*.46+d*.888-.081,y,.346+u*.888-d*.46)
  def shell(a,b,radius,c):tube(point(a),point(b),radius,c,16)
  shell(-.076,.579,r*1.114,I)
  shell(.526,end-.155,r*.852,G if n!=3 else S)
  shell(.795,.963,r*1.095,O if n<5 else brass)
  shell(end-.429,end-.222,r*.923,O)
  shell(end-.234,end-.064,r*1.114,D)
  shell(end-.069,end-.008,r*1.042,brass if n==5 else S)
  shell(end-.011,end,r*.756,coal)
  ports[5,n].append(point(end))


def scan(n):
 cyl(0,0,.077,.269,.201,I)
 box(.0,0,.373,.283,.307,.541,M)
 if n==0:
  dish((0,0,.418),(.85,0,.69),.843)
 elif n in [1,2,3]:
  if n==1:
   dish((0,0,.433),(.85,0,.69),.741)
   for s in [-1,1]:
    box(0,s*.878,.42,.246,.253,.961,T,roll=-.22)
    box(.121,s*.878,.42,.035,.193,.782,ice,roll=-.22)
  else:
   box(-.027,0,.43,.279,1.75,.236,G)
   for s in [-1,1]:
    dish((.036,s*.608,.476),(.86,s*.211,.661),.579)
    if n==3:
     box(-.165,s*.916,.78,.262,.198,.853,T)
     mast(-.164,s*.916,1.156,.536)
   if n==3:
    box(-.251,0,.976,.319,.291,1.147,I)
    dish((-.031,0,1.206),(.92,0,.453),.521)
    box(-.311,0,.959,.41,1.911,.141,A)
 else:
  box(-.042,0,.466,.452,2.106,.298,I)
  for s in [-1,1]:
   box(-.125,s*.926,.779,.262,.232,1.147,S)
   box(-.117,s*.926,1.354,.267,.244,.158,O if n==4 else brass)
   if n==5:
    dish((-.021,s*1.362,.71),(.778,s*.49,.544),.463)
    box(-.128,s*1.189,.662,.249,.687,.265,D)
    mast(-.153,.918*s,1.397,.557)
  box(.096,0,.821,.223,1.693,1.152,D,roll=-.26)
  for y in range(-3,4):
   for i in range(4):
    z=(i-1.5)*.245
    box(.221-z*.258,y*.224,.851+z*.966,.062,.189,.213,[A,T,B][(y+i)%3],roll=-.26)
  for i in [-1,1]:
   box(.213-.145*i,0,.859+.561*i,.108,1.782,.089,brass if n==5 else W,roll=-.26)
  if n==5:
   dish((-.113,0,1.468),(.83,0,.732),.394)
   box(-.183,0,1.39,.303,.583,.201,brass)

def turbine(n):
 count=wind_blades[n]
 for j in range(count):
  a=j*2*pi/count
  def p(r,y=0,offset=0):return (sin(a)*r+cos(a)*offset,y,cos(a)*r-sin(a)*offset)
  tube(p(.018),p(.467),.049 if n<2 else .081,M,10)
  if n==0:
   for r,h,c,w in [(.531,.462,W,.163),(.924,.341,S,.123),(1.137,.106,R,.11)]:
    box(*p(r),w,.059,h,c,roll=a)
  elif n==1:
   box(*p(.567),.285,.119,.546,B,roll=a)
   box(*p(.981,0,.087),.224,.095,.486,W,roll=a+.317)
   box(*p(1.187,0,.153),.224,.106,.138,R,roll=a+.317)
  else:
   box(*p(.5),.261,.133,.412,I,roll=a)
   box(*p(.884,0,.102),.233 if n<4 else .288,.094,.684,W if n in (2,4) else B,roll=a+.296)
   box(*p(1.144,0,.183),.253 if n<4 else .307,.112,.185,R if n<5 else brass,roll=a+.296)
   box(*p(.484,-.071),.139,.027,.306,R if n==2 else ice,roll=a)
   if n>=4:box(*p(.912,-.051,.054),.083,.03,.46,B if n==4 else ice,roll=a+.296)
  if n>=3:
   for r,c,wire in ([(1.256,brass,.054),(.644,G,.038)] if n==5 else [(.666,R if n==3 else D,.046)]):
    for i in range(6):
     start=(j+i/6.)*2*pi/count
     stop=(j+(i+1)/6.)*2*pi/count
     tube((sin(start)*r,-.014,cos(start)*r),(sin(stop)*r,-.014,cos(stop)*r),wire,c,8)
 r=.153 if n==0 else .206 if n<3 else .28
 tube((0,.09,0),(0,-.135,0),r,G)
 tube((0,-.138,0),(0,-.266,0),r,R if n<4 else brass,18,r*.428)
 if n>=3:tube((0,-.265,0),(0,-.286,0),r*.426,ice,16)

def head(k,n):
 ports[k,n]=[]
 {2:sentry,5:mortar,8:machine,22:howitzer,7:scan,13:turbine}[k](n)
 return ports[k,n]

