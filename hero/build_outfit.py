"""Generate lightweight socket meshes. Run in hero/ with Python and NumPy.
Use the same surface constructors and vertex pigment IDs as the base character.
"""
from pathlib import Path
from math import *
import numpy as np,struct,ast
base=Path(__file__).parent
# Only load the pure helpers from the body sculptor, never rebuild the heroine.
source=ast.parse((base/'sculpt.py').read_text('utf8'))
pure=[n for n in source.body if isinstance(n,ast.FunctionDef) and n.name in
      {'group','unit','mesh','signpow','loft','ball','box','smooth','tube','band'}]
V=np.array
X,Y,Z=np.eye(3)
up=Y
parts={}
exec(compile(ast.Module(pure,type_ignores=[]),'sculpt.py','exec'))
ink='171b30';black='202538';blue='354664';steel='657e94';gold='ffb528';ice='d5ebef'
mint='53eee5';red='fc4840';orange='ec722d';teal='2a676d';white='fff4d8'
def put(name,bone):group(name+'@'+str(bone))
def cube(x,y,z,w,h,d,c,k=0):box((x,y,z),(w,h,d),c,k)
def rail(p,r,c,k=0,axis=X,m=1):tube(p,r,c,k,axis,m,7)
def hull(rows,c,p=.6,k=0):loft(rows,c,k,24,p)
def dot(x,y,z,w,h,d,c,k=3):ball((x,y,z),(w,h,d),c,k,12,7)
def buckle(x,y,z,w=.037):
 cube(x,y,z,w,.028,.012,steel,3);cube(x,y,z+.007,w-.011,.013,.006,ink)
 cube(x,y,z+.011,w*.57,.006,.005,gold,4)
def badge(x,y,z,k=1.):
 for side in (-1,1):
  rail([(x+side*.027*k,y+.009*k,z),(x,y-.009*k,z)],.005*k,gold,4,Z)

# High-cut field helmet. The nape is open for the tied hair and red ribbon.
put('helmet','head')
def dome(t,a):
 # Front brim above the eyes and temple band below the ear line.
 end=1.57+.25*sin(a)**2-.14*cos(a)
 b=t*end
 return V([.174*sin(a)*sin(b),.025+.202*cos(b),-.003+.191*cos(a)*sin(b)])
angles=np.arange(48)*pi/24
mesh(V([[dome(t,a) for a in angles] for t in np.linspace(.002,1,13)]),blue,3,flip=True)
rail([dome(1,a) for a in np.linspace(-pi,pi,49)],.011,ink,0,Y)
rail([dome(.954,a)*1.005 for a in np.linspace(-pi,pi,49)],.0045,gold,4,Y)
for i in (-1,1):
 # Raised crown ridges, comms pads, ID lamps and fasteners.
 rail([dome(t,.48*i)+Z*.003 for t in np.linspace(.045,.85,12)],.008,steel,3)
 rail([dome(t,1.19*i)+X*.005*i for t in np.linspace(.26,.91,10)],.006,black)
 dot(.161*i,-.029,-.002,.029,.066,.057,ink,0)
 dot(.176*i,-.026,-.003,.021,.052,.048,steel)
 cube(.194*i,-.022,.0,.009,.05,.048,black)
 cube(.201*i,-.025,.0,.007,.014,.038,mint,4)
 cube(.172*i,.047,.015,.018,.049,.121,black)
 for j in range(3):cube(.183*i,.045,-.014+j*.027,.009,.033,.015,gold if j==0 else steel,3)
 for z in (-.056,.086):dot(.17*i,.014,z,.006,.005,.006,ice)
# Angled peak plus badge
hull([(.032,.146,.08,0,.121),(.036,.154,.095,0,.121),(.047,.15,.091,0,.12),(.066,.128,.073,0,.108)],ink,.75)
# Socket trim where the tied hair passes through the back.
rail([(sin(a)*.079,.135+cos(a)*.048,-.169+cos(a)*.033) for a in np.linspace(0,2*pi,25)],.009,ink,0,Z)
cube(0,.099,.174,.086,.066,.018,black)
cube(0,.101,.186,.062,.043,.009,steel,3)
badge(0,.1,.193,.82)
# Breathing mask, two replaceable circular filters and a central exhalation grille.
put('mask','head')
hull([(-.163,.028,.02,0,.072),(-.139,.066,.043,0,.085),(-.114,.087,.046,0,.108),(-.089,.083,.042,0,.116),(-.07,.04,.025,0,.129),(-.061,.009,.008,0,.132)],black,.69)
for i in (-1,1):
 rail([(.05*i,-.1,.127),(.091*i,-.084,.097),(.124*i,-.054,.031),(.133*i,-.048,-.016)],.009,blue,0,Y,3)
 dot(.066*i,-.119,.129,.036,.036,.026,steel)
 dot(.066*i,-.119,.144,.032,.032,.019,orange)
 dot(.066*i,-.119,.153,.025,.025,.014,ink)
 for j in (-1,0,1):cube(.066*i,-.119+.009*j,.167,.03,.003,.004,steel)
for j in range(3):cube(0,-.098-.011*j,.159,.038-.006*j,.005,.006,mint if j==0 else steel,4)
# Standard vest, flexible armor and assault cuirass occupy the same socket.
for style,name in enumerate(('body_armor','vest','heavy_vest')):
 put(name,'chest')
 cloth=[blue,teal,black][style]
 trim=[steel,'5a9b97','62718c'][style]
 hull([(.131,.14,.116),(.166,.154,.125),(.25,.181,.152),(.31,.192,.164),(.37,.187,.148),(.422,.135,.134),(.436,.084,.127)],cloth,.86)
 for i in (-1,1):
  rail([(.108*i,.339,.131),(.117*i,.413,.111),(.11*i,.466,.087),(.105*i,.507,-.014),(.107*i,.439,-.144),(.113*i,.35,-.143)],.029,ink,0,X,3)
  cube(.111*i,.383,.135,.051,.068,.023,trim)
  buckle(.111*i,.39,.151,.048)
  for j in range(3):cube(.159*i,.188+.044*j,.035,.044+j*.009,.028,.133,ink)
 # Compact front plate with bevels and status rail.
 hull([(.215,.096,.023,0,.134),(.25,.127,.022,0,.144),(.33,.128,.022,0,.146),(.379,.088,.018,0,.133)],ink,.37)
 cube(0,.298,.168,.167,.103,.022,trim)
 cube(0,.303,.181,.145,.081,.011,cloth)
 for j in range(3):cube(0,.279+.024*j,.19,.119,.01,.009,ink)
 if style==1:
  for i in (-1,1):rail([(.121*i,.325,.168),(.101*i,.29,.177),(.094*i,.255,.168)],.007,mint,4)
 if style==2:
  for i in (-1,1):
   put(name,'arm'+str(i))
   hull([(-.118,.08,.083),(-.085,.091,.097),(-.031,.089,.093),(.019,.086,.093),(.067,.063,.064),(.087,.007,.008)],blue,.75,3)
   cube(i*.087,-.048,.0,.024,.086,.138,steel,3)
   cube(i*.102,-.03,.0,.009,.021,.107,gold,4)
  put(name,'chest')
  for i in (-1,1):
   rail([(i*.122,.342,.158),(i*.089,.265,.169),(i*.064,.243,.17)],.018,steel,3)
   cube(i*.109,.216,.135,.065,.072,.061,blue)
   cube(i*.109,.22,.168,.036,.032,.014,ink)
 for j in (-1,0,1):
  cube(.062*j,.194,.139,.056,.084,.05,black)
  cube(.062*j,.207,.166,.052,.041,.009,trim)
  cube(.062*j,.191,.172,.014,.032,.008,ink)
  dot(.062*j,.185,.178,.005,.005,.003,gold)
 cube(0,.34,-.178,.207,.154,.032,ink)
 for j in range(3):cube(0,.292+.042*j,-.196,.163,.017,.01,trim)
put('plate_badge','chest')
cube(0,.302,.196,.089,.054,.012,black)
cube(0,.302,.203,.069,.04,.004,'39b4dd',3)
for j in (-1,1):rail([(.023*j,.309,.207),(0,.296,.207)],.005,ice,4,Z)

# Expedition pack, rolled storm cover, cinch straps, bottle and first-aid pouch.
put('pack','chest')
hull([(.066,.114,.044,0,-.178),(.087,.145,.074,0,-.179),(.21,.156,.084,0,-.191),(.331,.151,.087,0,-.212),(.39,.125,.062,0,-.209),(.411,.097,.05,0,-.217)],teal,.46)
cube(0,.208,-.271,.225,.209,.079,ink)
cube(0,.209,-.294,.203,.186,.053,'387982')
cube(0,.257,-.323,.178,.057,.017,'559798')
badge(0,.254,-.336)
rail([(-.146,.372,-.246),(.146,.372,-.246)],.048,'c77235',0,Y)
for i in (-1,1):
 dot(i*.146,.372,-.246,.011,.047,.047,gold)
 dot(i*.154,.372,-.246,.006,.031,.031,orange)
 rail([(.084*i,.406,-.2),(.084*i,.416,-.261),(.084*i,.388,-.295),(.084*i,.297,-.323),(.084*i,.092,-.317)],.011,black,0,X,2)
 cube(.084*i,.206,-.331,.033,.032,.011,steel,3)
 cube(.084*i,.207,-.338,.022,.014,.005,gold)
 rail([(.149*i,.222,-.184),(.145*i,.397,-.146),(.135*i,.489,-.038),(.111*i,.516,.018),(.108*i,.455,.105),(.131*i,.316,.141),(.148*i,.2,.065)],.019,black,0,X,3)
 rail([(.127*i,.471,-.072),(.109*i,.526,.024),(.114*i,.481,.106),(.125*i,.377,.147)],.007,teal,0,X,3)
cube(.151,.183,-.202,.061,.128,.091,red)
cube(.184,.183,-.202,.007,.063,.018,white,4)
cube(.184,.183,-.202,.007,.017,.059,white,4)
hull([(.104,.029,.029,-.15,-.206),(.118,.041,.041,-.15,-.206),(.251,.041,.041,-.15,-.206),(.267,.022,.022,-.15,-.206),(.29,.017,.017,-.15,-.206)],steel,1,3)
band(.276,.025,.025,.033,ink,0,-.15,-.206,1)
band(.164,.044,.044,.071,black,0,-.15,-.206,1)
cube(0,.166,-.327,.048,.023,.012,gold)
# Segmented utility belt, radio and quick-release cartridge clips.
put('belt','hip')
band(.05,.172,.137,.065,black,0,p=.87)
band(.067,.175,.14,.012,'b3713a',0,p=.87)
cube(0,.052,.139,.094,.057,.026,steel,3)
cube(0,.052,.155,.074,.04,.01,ink)
badge(0,.052,.163,.76)
for i in (-1,1):
 cube(.158*i,.033,-.057,.079,.111,.102,'5c4239')
 cube(.199*i,.056,-.057,.018,.048,.099,'a16e47')
 cube(.209*i,.032,-.057,.009,.046,.039,ink)
 cube(.213*i,.026,-.057,.007,.021,.028,gold)
 for j in range(3):
  x=i*(.071+.026*j);z=.131-.017*j
  cube(x,.049,z,.024,.064,.026,steel,3)
  cube(x,.076,z,.023,.02,.029,gold,3)
  cube(x,.041,z+.014,.023,.016,.01,ink)
# Inset watch, armored knuckles and shin guards.
put('watch','sleeve1')
band(-.188,.052,.051,.042,ink)
cube(.052,-.192,.002,.019,.055,.053,steel,3)
cube(.064,-.192,.002,.008,.044,.046,black)
for j in (0,1,2):cube(.069,-.199+j*.009,.002,.004,.005,.029-.005*j,mint,4)
for i in (-1,1):
 put('gloves','hand'+str(i))
 cube(.057*i,.004,.0,.028,.071,.076,blue)
 cube(.071*i,.008,.0,.008,.046,.046,steel,3)
 for j in range(4):
  y=.026-j*.018
  dot(.04*i,y,.04,.017,.011,.021,ink,0)
  cube(.057*i,y,.036,.01,.009,.022,gold if j==0 else steel,3)
 put('gloves','sleeve'+str(i))
 band(-.259,.048,.049,.066,black)
 band(-.251,.051,.052,.019,'a57a41',3)
 cube(.049*i,-.25,.003,.012,.029,.037,steel)
 put('pads','leg'+str(i))
 band(-.063,.079,.083,.049,ink)
 band(-.114,.076,.084,.023,black)
 hull([(-.122,.044,.019,0,.063),(-.093,.069,.038,0,.061),(-.023,.077,.042,0,.067),(.028,.072,.042,0,.057),(.051,.048,.021,0,.06)],black,.59)
 hull([(-.093,.023,.012,0,.09),(-.061,.052,.022,0,.091),(.008,.059,.024,0,.093),(.031,.042,.019,0,.079)],steel,.59,3)
 for j in range(3):cube(0,-.05+j*.022,.117,.058+j*.01,.009,.009,gold if j==2 else ink)
 # Ankle gaiters follow the shin. The sole and toe flex independently.
 for id in ('boots','snowboots'):
  arctic=id=='snowboots'
  trim=ice if arctic else gold
  color='466486' if arctic else 'ac542e'
  put(id,'leg'+str(i))
  band(-.347,.063,.072,.123 if arctic else .077,color)
  if arctic:
   band(-.257,.075,.08,.056,ice)
   band(-.29,.071,.077,.023,black)
  band(-.345,.067,.075,.022,black)
  cube(.059*i,-.343,.008,.018,.055,.048,trim,3)
  put(id,'boot'+str(i))
  hull([(-.089,.068,.126,0,.038),(-.064,.072,.133,0,.04),(-.038,.069,.126,0,.042),(-.012,.06,.12,0,.036),(.012,.061,.085,0,.011),(.043,.058,.075,0,.001)],color,.59)
  band(-.088,.074,.136,.05,black,0,0,.039,.61)
  band(-.067,.074,.136,.013,trim,3,0,.039,.61)
  hull([(-.07,.054,.038,0,.126),(-.056,.067,.049,0,.125),(-.035,.066,.052,0,.124),(-.004,.061,.043,0,.123),(.004,.045,.024,0,.12)],steel if arctic else ink,.53)
  rail([(-.05,-.002,.096),(0,.005,.094),(.05,-.002,.096)],.004,trim,4,Y,3)
  if arctic:
   for j in range(6):cube(0,-.112,-.064+.04*j,.143,.019,.021,steel,3)
  for j in (0,1):rail([(.069*i,-.047,.032-.035*j),(.066*i,-.008,.067-.035*j)],.007,trim,4,X)
# Signal shard and two-section chain, lifted when plates are equipped.
put('pendant','chest')
for i in (-1,1):
 rail([(.066*i,.477,.044),(.058*i,.433,.127),(.043*i,.406,.157),(0,.36,.18)],.0048,gold,3,X,3)
hull([(.312,.001,.007,0,.191),(.35,.027,.015,0,.189),(.372,.001,.009,0,.188)],gold,.75,3)
hull([(.322,.001,.002,0,.203),(.35,.018,.009,0,.2),(.364,.001,.003,0,.198)],mint,.75,4)

dest=base/'outfit.meshbin'
with dest.open('wb') as writer:
 writer.write(struct.pack('<I',len(parts)))
 count=0
 for name,data in parts.items():
  abc,colors,tris=zip(*data)
  offsets=np.cumsum([0]+[len(a) for a in abc])
  vertices=np.vstack(abc)
  t=np.vstack([value+offset for value,offset in zip(tris,offsets)]).astype('<i4')
  assert np.isfinite(vertices).all() and np.min(t)>=0 and np.max(t)<len(vertices)
  writer.write(struct.pack('<III',len(name),len(vertices),len(t)*3)+name.encode())
  writer.write(vertices[:,:3].tobytes()+vertices[:,3:].tobytes()+np.vstack(colors).tobytes()+t.tobytes())
  count+=len(t)
 print('Outfit',len(parts),'groups',count,'triangles',dest.stat().st_size)

