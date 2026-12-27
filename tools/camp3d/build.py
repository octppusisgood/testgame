"""Blender background generator for the buildable camp. Run with -- all OUTPUT_DIR."""
import bpy as b,math,sys,json,random
from math import sin,cos,pi,atan2,sqrt
from mathutils import Vector as V,Matrix
from pathlib import Path
mode,out=sys.argv[sys.argv.index('--')+1:]
out=Path(out)
root=Path(__file__).resolve().parents[2]
specs=json.loads((root/'data/rules.json').read_text('utf8'))['builds']
b.ops.wm.read_factory_settings(use_empty=True)
scene=b.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=12
scene.cycles.max_bounces=2
scene.cycles.use_denoising=True
scene.render.film_transparent=True
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGBA'
scene.render.resolution_percentage=100
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=.4
scene.world=b.data.worlds.new('Sky')
scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.54,.68,.94,1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value=.62
def sun(name,xyz,power,col,angle):
 d=b.data.lights.new(name,'SUN');d.energy=power;d.color=col;d.angle=angle
 ob=b.data.objects.new(name,d);scene.collection.objects.link(ob)
 ob.rotation_euler=V(xyz).to_track_quat('Z','Y').to_euler()
sun('Key',(-4,-6,9),3.2,(1,.89,.74),.16)
sun('Sky edge',(2,5,3),2.4,(.65,.83,1.),.26)
sun('Fill',(4,-1,3),.76,(.68,.8,1.),.45)
D='142038';I='26364d';G='435973';M='778fa7';S='afc5d3';W='eef4ee';Y='ffad19';O='ee591a';R='df3234';A='19a7af';T='166678';B='235eb0';H='91fff1';P='a053ee';K='6f4994';L='65b640';F='94704b'
mats={}
def mat(c):
 if c in mats:return mats[c]
 emit=c.startswith('+')
 rgb=tuple((int(c[-6:][i:i+2],16)/255)**2.2 for i in (0,2,4))+(1.,)
 m=b.data.materials.new(c);m.diffuse_color=rgb;m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF')
 p.inputs['Base Color'].default_value=rgb
 p.inputs['Roughness'].default_value=.32 if c not in (D,I,F) else .52
 p.inputs['Metallic'].default_value=.48 if c in [G,M,S] else .13
 if emit:
  p.inputs['Emission Color'].default_value=rgb;p.inputs['Emission Strength'].default_value=2.3
 mats[c]=m
 return m
verts=[];faces=[];colors=[]
def mesh(v,f,c):
 i=len(verts);verts.extend(v);faces.extend([tuple(i+j for j in poly) for poly in f]);colors.extend([c]*len(f))
def finish(name,parent=None,bevel=.012):
 data=b.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update()
 idx={}
 for c in dict.fromkeys(colors):idx[c]=len(idx);data.materials.append(mat(c))
 for p,c in zip(data.polygons,colors):p.material_index=idx[c]
 verts.clear();faces.clear();colors.clear()
 obj=b.data.objects.new(name,data);collection.objects.link(obj)
 if bevel:
  mod=obj.modifiers.new('Machined edges','BEVEL');mod.width=bevel;mod.segments=2;mod.limit_method='ANGLE';mod.angle_limit=.55;mod.harden_normals=True
  mod=obj.modifiers.new('Panel normals','WEIGHTED_NORMAL');mod.keep_sharp=True
 if parent:obj.parent=parent
 return obj
def frame(axis):
 n=V(axis).normalized()
 u=n.cross(V((0,0,1)) if abs(n.z)<.98 else V((0,1,0))).normalized()
 return u,n.cross(u),n
def box(x,y,z,w,d,h,c,rot=0,tilt=0,roll=0):
 a=V((x,y,z));r=Matrix.Rotation(rot,3,'Z')@Matrix.Rotation(tilt,3,'X')@Matrix.Rotation(roll,3,'Y')
 mesh([a+r@V((i*w*.5,j*d*.5,k*h*.5)) for k in [-1,1] for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],c)
def tube(a,e,r,c,n=16,top=None):
 a=V(a);e=V(e);u,v,_=frame(e-a)
 pts=[q+(u*cos(j*2*pi/n)+v*sin(j*2*pi/n))*rr for q,rr in [(a,r),(e,r if top is None else top)] for j in range(n)]
 mesh(pts,[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)],c)
def cyl(x,y,z,r,h,c,n=24,top=None):tube((x,y,z-h/2),(x,y,z+h/2),r,c,n,top)
def pipe(*pts,r=.025,c=M):
 for a,e in zip(pts,pts[1:]):tube(a,e,r,c,10)
def ring(x,y,z,r,wire,c,n=32):
 for j in range(n):
  a=j*2*pi/n;d=(j+1)*2*pi/n
  tube((x+r*cos(a),y+r*sin(a),z),(x+r*cos(d),y+r*sin(d),z),wire,c,8)
def feet(w=1.98,d=1.72,col=M):
 box(0,0,.075,w,d,.13,D)
 box(0,0,.175,w*.97,d*.97,.1,col)
 box(0,0,.232,w*.89,d*.89,.03,G)
 for i in [-1,1]:
  for j in [-1,1]:
   x=i*(w/2-.14);y=j*(d/2-.14)
   box(x,y,.15,.32,.32,.25,I)
   box(x,y,.276,.26,.26,.025,S)
   cyl(x,y,.31,.064,.05,D,6)
def vent(x,y,z,w,h,right=False):
 for j in range(max(2,int(h/.062))):
  box(x,y,z-h*.45+j*.062,.045 if right else w,w if right else .045,.036,D)
def stripe(x,y,z,l):
 box(x,y,z,l,.045,.18,Y)
 for j in range(int(l/.19)):
  box(x-l/2+.095+j*.19,y-.026,z,.092,.021,.215,D,roll=-.56)
def panel(x,y,z,w=.38,h=.37):
 box(x,y,z,w,.115,h,D)
 box(x,y-.065,z+.04,w*.82,.02,h*.58,T)
 for j in range(3):box(x-w*.32+.035,y-.086,z+.085-j*.055,w*(.43 if j==1 else .62),.013,.018,'+'+H)
 for i in range(3):box(x+(i-1)*w*.25,y-.075,z-h*.31,.05,.024,.04,['+'+O,'+'+H,W][i])
def mast(x,y,z,h):
 for a,q,r,c in [(0,.22,.065,I),(.22,.6,.036,M),(.6,.95,.019,D),(.95,1,.036,'+'+R)]:
  cyl(x,y,z+h*(a+q)/2,r,h*(q-a),c,10)
def tank(x,y,z,r,h,c,band=S):
 cyl(x,y,z+h/2,r,h,c)
 for off in [.055,h-.055]:cyl(x,y,z+off,r+.028,.11,I);cyl(x,y,z+off,r+.041,.045,band)
 cyl(x,y,z+h+.05,r*.65,.085,M,16,r*.45)
 cyl(x,y,z+h+.12,r*.32,.08,D)
def fan(x,y,z,r):
 cyl(x,y,z,r,.055,D,32)
 ring(x,y,z+.04,r,.023,S)
 for j in range(8):
  a=j*pi/4
  box(x+cos(a)*r*.58,y+sin(a)*r*.58,z+.042,r*.68,r*.24,.027,M,a+.3)
 cyl(x,y,z+.08,r*.21,.07,I)
 for j in range(4):
  a=j*pi/4
  box(x,y,z+.13,r*2,.015,.02,G,a)
def rail(x,y,z,l):
 for j in [-1,0,1]:cyl(x+j*l*.5,y,z+.145,.019,.29,Y,8)
 box(x,y,z+.29,l+.025,.038,.04,Y)

def module(k,tier=0):
 # Headquarters and supply depot
 if k in (0,23):
  c=B if k==0 else O
  feet(2.18,1.94)
  box(0,0,.85,2,1.72,1.26,I)
  for i in [-1,1]:
   box(i*.91,0,.91,.2,1.82,1.38,W)
   box(i*.91,-.92,.53,.2,.04,.4,c)
   for j in [-1,1]:box(i, .74*j,.93,.09,.14,1.31,G)
  box(0,0,1.54,2.16,1.91,.14,S)
  box(0,0,1.645,2.08,1.85,.08,W)
  box(.02,0,1.69,1.86,1.6,.04,G)
  box(0,-.963,1.415,2.08,.12,.16,c)
  if k==0:
   for i in [-1,1]:
    box(i*.55,-.898,.77,.44,.04,.95,W)
    box(i*.55,-.93,1.03,.4,.04,.26,T)
    box(i*.55,-.96,1.08,.36,.02,.042,'+'+H)
    box(i*.14,-.903,.74,.258,.038,1.05,G)
    box(i*.053,-.936,.706,.022,.04,.14,Y)
    box(i*.13,-.93,.86,.16,.04,.24,A)
   box(0,-.97,1.298,.65,.1,.08,'+'+H)
   box(0,-1.09,.154,.85,.34,.122,M)
   for j in range(5):box(0,-1.21+j*.056,.221,.803,.018,.016,I)
   for x in [-.78,.78]:
    box(x,-.965,.805,.045,.057,1.039,M)
    for z in [.38,1.14]:box(x,-.993,z,.064,.059,.086,I)
   for y in [-.7,.674]:box(1.07,y,.893,.049,.056,1.12,D)
   for j in range(10):box(1.09,-.5+j*.111,.52,.029,.091,.193,G)
   panel(.59,-.99,.59,.33,.32)
   for i in range(3):
    y=-.45+i*.44
    box(1.02,y,.92,.05,.38,.88,S)
    box(1.06,y,1.03,.04,.37,.33,T)
    box(1.084,y,1.13,.02,.365,.063,'+'+H)
   if tier>=3:return  # Raised command deck carries the projection unit.
   cyl(0,.1,1.785,.66,.16,D,8)
   cyl(0,.1,1.91,.54,.13,W,8)
   cyl(0,.1,2.02,.44,.13,B,8)
   ring(0,.1,2.1,.37,.041,'+'+H)
   cyl(0,.1,2.12,.28,.1,D,8)
   cyl(0,.1,2.34,.018,.34,'+'+H,6,.217)
   cyl(0,.1,2.645,.217,.27,'+'+H,6,0)
   for i in [-1,1]:mast(i*.83,.64,1.72,.43 if i==1 else .52)
   rail(0,-.8,1.72,1.54)
   for i in [-1,1]:fan(i*.69,-.45,1.72,.19)
  else:
   for i in range(12):box(0,-.89,.3+i*.085,1.56,.08,.071,M if i%2 else S)
   stripe(0,-.952,.37,1.53)
   for j in range(9):box(1.03,-.68+j*.17,.92,.085,.08,1.19,O)
   for i in range(11):box(0,-.75+i*.148,1.72,1.91,.115,.05,M)
   for i in [-1,1]:box(.94*i,-.98,1.21,.085,.052,.22,'+'+Y)
   crates=[(-.47,.29,1.98,.49),(.18,.41,1.95,.42),(.59,-.98,.42,.52),(.1,-1.13,.39,.37)]
   for x,y,z,r in (crates if tier==0 else crates[2:]):
    box(x,y,z,r,r,r,F)
    for j in [-1,1]:
     box(x+j*r*.32,y,z,.048,r+.025,r+.032,D)
    box(x,y,z+.005,r+.025,.045,r+.032,Y)
   panel(-.92,-.99,.8,.24,.28)
   for t in [-1,1]:box(1.098,0,.9,.042,1.31,.063,I,tilt=t*.633)
   box(1.119,0,.9,.049,.62,.355,W)
   for j in range(5):box(1.15,-.166+j*.084,.9,.018,.031,.17,I)
 elif k in [1,9]:
  wall=k==9;h=1.44 if wall else .73
  for i in [-1,1]:
   box(i*1.04,0,.12,.37,.94,.22,D)
   box(i*1.04,0,h/2+.11,.28,.54,h,M)
   box(i*1.04,0,h+.07,.32,.58,.13,I)
   box(i*1.04,0,h+.16,.19,.4,.08,'+'+Y)
   box(i*1.04,-.28,h*.44,.16,.04,.25,O)
  box(0,0,h*.54,1.94,.36,h,G)
  if wall:
   for j in range(4):
    x=(j-1.5)*.441
    box(x,-.21,.78,.412,.126,1.26,S)
    for z in [.25,1.22]:tube((x,-.26,z),(x,-.302,z),.049,I,6)
   box(0,0,1.49,1.9,.48,.18,I)
   box(0,0,1.605,1.77,.41,.065,W)
   stripe(0,-.297,.49,1.785)
  else:
   box(0,-.195,.5,1.91,.09,.46,W)
   for j in range(5):box((j-2)*.36,-.25,.5,.16,.023,.447,O,roll=.44)
   for j in [-1,1]:tube((j*.58,0,.8),(j*.58,.34,1.22),.048,S,10)
 elif k==6:
  feet(1.94,1.72,I)
  if tier:return
  for i in range(5):
   x=(i-2)*.352
   for j in range(4):
    y=(j-1.5)*.385
    cyl(x,y,.277,.154,.106,G,8)
    cyl(x,y,.345,.115,.08,Y,8)
    cyl(x,y,.65,.1,.58,S,6,.002)
  stripe(0,-.862,.146,1.3)
 elif k in [2,5,8,22]:
  c={2:A,5:O,8:Y,22:R}[k]
  for i in [-1,1]:
   for j in [-1,1]:
    tube((.4*i,.4*j,.35),(.78*i,.78*j,.13),.141,M,8)
    cyl(.78*i,.78*j,.088,.18,.16,D,8)
    cyl(.78*i,.78*j,.198,.098,.09,c,6)
  for z,r,h,col,t in [(.157,.97,.2,I,.94),(.326,.96,.17,M,.79),(.48,.786,.16,G,.77),(.605,.8,.11,c,.8),(.724,.82,.135,D,.686),(.82,.681,.066,S,.68)]:
   cyl(0,0,z,r,h,col,12,t)
  for i in range(12):
   a=i*pi/6
   cyl(.85*cos(a),.85*sin(a),.389,.046,.08,D,6)
  panel(0,-.772,.496,.42,.25)
 elif k==4:
  feet(1.46,1.31)
  for j in range(4):
   a=j*pi/2+pi/4
   def leg(t,a):return (cos(a)*(.72-.51*t),sin(a)*(.72-.51*t),.23+t*2.62)
   for i in range(4):
    v=i/4;u=v+.25
    tube(leg(v,a),leg(u,a),.063 if i<2 else .048,R if i%2==0 else W,8)
    tube(leg(v,a),leg(v,a+pi/2),.039,G,8)
    tube(leg(v,a),leg(u,a+pi/2),.031,S,8)
    tube(leg(u,a),leg(v,a+pi/2),.031,S,8)
  box(0,0,2.89,.55,.54,.13,R)
  cyl(0,0,3.15,.078,.45,I)
  cyl(0,0,3.43,.075,.15,'+'+H)
  for a in ([] if tier>=2 else [0,2.094,4.188]):
   box(.41*cos(a),.41*sin(a),2.74,.14,.21,.77,W,a)
   box(.49*cos(a),.49*sin(a),2.74,.03,.08,.62,S,a)
  box(.34,-.49,.59,.52,.39,.67,M)
  panel(.34,-.703,.615,.43,.45)
  if tier==0:dish((.45,-.21,1.78),(.8,-.36,.42),.363)
 elif k==7:
  feet(1.85,1.64)
  box(0,0,.54,1.53,1.36,.62,W)
  box(0,0,.88,1.64,1.41,.13,T)
  panel(-.32,-.691,.544,.59,.4)
  vent(.38,-.691,.54,.54,.35)
  vent(.78,0,.55,.86,.4,True)
  cyl(0,0,1.065,.5,.25,D)
  cyl(0,0,1.25,.47,.13,A)
  cyl(0,0,1.462,.23,.36,M)
  mast(-.71,.56,.97,1.04)
 elif k==10:
  feet(1.12,1.1)
  cyl(0,0,.6,.32,.71,G,10,.24)
  box(.02,-.252,.65,.23,.076,.45,Y)
  cyl(0,0,1.85,.094,1.96,S)
  for z in [.91,2.48,2.71]:cyl(0,0,z,.15,.14,D)
  if tier:return
  box(0,0,2.7,1.67,.16,.16,I)
  for i in [-1,1]:
   box(i*.58,0,2.79,.8,.44,.49,G,tilt=.32)
   box(i*.58,-.217,2.715,.751,.06,.39,Y,tilt=.32)
   box(i*.58,-.251,2.694,.67,.04,.317,'+'+W,tilt=.32)
   for j in [-1,0,1]:box(i*.58+.17*j,-.287,2.69,.018,.022,.345,M,tilt=.32)
 elif k==13:
  feet(1.34,1.32)
  cyl(0,0,1.4,.195,2.44,W,20,.088)
  for z,r,c in [(.44,.21,D),(.67,.182,R),(2.39,.126,G)]:cyl(0,0,z,r,.17,c)
  box(0,.16,2.64,.47,.85,.43,W)
  box(0,.49,2.66,.48,.21,.32,R)
  vent(.248,.2,2.64,.21,.2,True)
  box(.39,-.18,.53,.39,.56,.59,I)
  panel(.39,-.47,.55,.37,.39)
 elif k==12:
  feet(1.88,1.55)
  for x in [-.72,.72]:
   for y in [-.49,.49]:box(x,y,.586+y*.27,.12,.12,.76+y*.54,M)
  if tier:return
  box(0,0,1,2.22,1.77,.12,W,tilt=.52)
  for i in range(6):
   for j in range(5):
    y=(j-2)*.326;x=(i-2.5)*.35
    box(x,y*.867-.044,1.085+y*.497,.338,.314,.032,['184694','2264b1','2662a2'][(i+j)%3],tilt=.52)
    box(x,y*.867-.059,1.104+y*.497,.01,.307,.012,S,tilt=.52)
  box(.56,-.731,.43,.58,.22,.38,Y)
 elif k==11:
  feet()
  box(-.17,0,.752,1.36,1.43,1.01,Y)
  box(-.17,0,1.264,1.44,1.51,.112,I)
  box(-.17,0,1.329,1.39,1.46,.063,Y)
  if tier<2:fan(-.24,0,1.382,.501)
  box(-.165,-.736,.74,1.23,.054,.81,G)
  vent(-.416,-.78,.747,.57,.66)
  panel(.148,-.758,.84,.411,.473)
  for x in [-.777,.449]:box(x,0,.81,.064,1.565,1.19,I)
  if tier>=2:return
  for i in range(2):
   x=.69;y=.39-i*.74
   tank(x,y,.24,.256,.933,G)
   pipe((x,y,1.2),(x,y,1.63),(x-.16,y,1.78),(x-.16,y,1.98),c=M,r=.091)
   cyl(x-.16,y,2,.119,.08,D)
  stripe(-.18,-.795,.307,.94)
 elif k in (14,15,17): exotic(k)
 else: workshop(k,tier)

def dish(loc,axis,r):
 p=V(loc);n=V(axis).normalized();u,v,_=frame(n)
 tube(p,p+n*r*.48,r*.32,G,32,r)
 tube(p+n*r*.482,p+n*r*.546,r,W,32,r)
 tube(p+n*r*.548,p+n*r*.561,r*.87,S,32)
 for i in range(3):
  a=2*pi*i/3
  tube(p+n*r*.55+(u*cos(a)+v*sin(a))*r*.86,p+n*r*1.19,r*.024,G,8)
 tube(p+n*r*1.15,p+n*r*1.34,r*.115,'+'+O)

def exotic(k):
 feet()
 c={14:P,15:A,17:O}[k]
 if k==14:
  for z,r,h,col in [(.33,.87,.21,I),(.46,.82,.07,P),(.57,.73,.16,G),(.73,.49,.11,'+'+P),(1.15,.413,.8,K),(1.65,.46,.18,I)]:
   cyl(0,0,z,r,h,col,12)
  for j in range(6):
   a=j*pi/3
   x=cos(a);y=sin(a)
   box(.41*x,.41*y,1.17,.035,.142,.706,'+bd8cff',a)
   box(.742*x,.742*y,.905,.22,.279,.9,S,a)
   box(.742*x,.742*y,1.421,.253,.325,.15,I,a)
   box(.87*x,.87*y,1.03,.034,.122,.36,P,a)
  ring(0,0,1.829,.712,.065,M)
  ring(0,0,1.876,.709,.031,'+'+H)
  cyl(0,0,2.045,.01,.443,'+'+P,5,.245)
  cyl(0,0,2.471,.245,.407,'+bc73ff',5,.001)
 elif k==15:
  for j in range(3):
   x,y=[(-.38,-.335),(.391,-.314),(.014,.379)][j]
   tank(x,y,.264,.315,1.35,T)
   for a in range(7):
    cyl(x,y,.585+a*.122,.319,.062,'+13cdd5' if a<5 else G)
   for i in range(4):
    m=i*pi/2
    cyl(x+cos(m)*.318,y+sin(m)*.318,.954,.046,1.241,M,8)
   pipe((x,y,1.79),(x,y,1.997),(0,.1,1.997),r=.055,c=Y)
  box(.61,-.671,.523,.45,.3,.565,I)
  panel(.61,-.82,.59,.38,.378)
 else:
  box(0,0,.53,1.717,1.43,.586,M)
  box(0,0,.855,1.88,1.57,.133,D)
  for x,col in [(-.562,O),(.562,A)]:
   cyl(x,.176,1.28,.269,.722,I)
   for i in range(7):cyl(x,.176,1.02+i*.095,.298,.056,col)
   cyl(x,.176,1.682,.209,.115,S)
   pipe((x,.176,1.74),(x,.176,1.98),(x*.55,.176,2.12),(0,.176,2.12),r=.056,c=M)
  cyl(0,.176,1.495,.119,.693,'+'+P,6)
  panel(0,-.752,.532,.633,.453)
  for i in [-1,1]:vent(.56*i,-.74,.537,.345,.34)
def workshop(k,tier=0):
 c={3:O,16:Y,18:B,19:L,20:A,21:R}[k]
 if k==21:
  feet(1.92,1.67)
  box(-.08,0,.508,1.452,1.587,.521,S)
  box(-.08,0,.787,1.544,1.643,.123,I)
  box(-.07,-.236,.93,1.241,1.066,.203,'6ab8cb')
  box(-.07,.451,1.118,1.241,.536,.214,'6ab8cb',tilt=.48)
  box(-.07,.481,1.249,.716,.336,.099,W,tilt=.48)
  for x in [-.782,.653]:pipe((x,-.591,.85),(x,-.591,1.145),(x,.15,1.145),(x,.15,.85),r=.038,c=W)
  box(0,.763,1.33,1.61,.19,1.55,W)
  box(0,.657,1.7,.55,.045,.176,R);box(0,.65,1.7,.187,.05,.547,R)
  cyl(.842,-.08,1.109,.043,1.815,S)
  panel(.842,-.18,1.579,.445,.381)
  tank(-.871,.699,.3,.194,1.168,A)
  stripe(0,-.813,.5,.753)
  return
 feet(2.03,1.78)
 box(0,.015,.605,1.814,1.5,.716,I)
 for j in range(3):
  x=(j-1)*.574
  box(x,-.756,.609,.543,.061,.599,c if j!=1 else S)
  for h in [.467,.685]:
   box(x,-.818,h,.36,.045,.054,G)
   box(x,-.846,h+.008,.255,.02,.029,W)
 box(.922,0,.622,.046,1.373,.561,S)
 vent(.962,.06,.624,.88,.451,True)
 box(0,0,1.003,2.051,1.719,.134,G)
 box(0,0,1.081,1.974,1.64,.066,W)
 if k==18 and tier>=2:
  cyl(0,.04,1.209,.603,.152,I,8)
  ring(0,.04,1.29,.382,.039,'+'+H)
  panel(.75,-.435,1.374,.539,.419)
  return
 if k in [3,18]:
  for x in [-.819,.819]:
   box(x,.362,1.645,.229,.519,1.199,I)
   box(x,.174,1.637,.123,.15,.896,S)
   box(x,.36,2.086,.327,.628,.331,c)
  box(0,.32,2.231,1.962,.694,.21,G)
  box(0,.32,2.39,1.914,.715,.115,c)
  stripe(0,-.051,2.208,1.32)
  box(0,.087,2.018,.64,.546,.329,M)
  cyl(0,.06,1.839,.17,.257,D)
  if k==3:
   cyl(0,.06,1.685,.32,.129,O)
   box(0,-.127,1.175,1.258,.956,.127,I)
   for i in range(6):tube((-.631,.125-i*.12,1.272),(.631,.125-i*.12,1.272),.046,M,12)
   box(-.078,.02,1.433,.427,.435,.268,F)
   box(-.078,.02,1.433,.073,.45,.28,Y)
  else:
   cyl(0,.06,1.629,.105,.25,A,12,.024)
   cyl(0,.04,1.209,.603,.152,I,8)
   ring(0,.04,1.29,.382,.039,'+'+H)
   fan(.484,.317,2.48,.228)
  panel(.75,-.435,1.374,.539,.419)
 elif k==16:
  box(0,.68,1.632,1.871,.122,1.172,G)
  box(0,.598,1.614,1.734,.064,.927,D)
  for j in range(6):
   x=j*.254-.64
   box(x,.521,1.71,.041,.076,.572,S,roll=.155)
   box(x+.028,.521,1.938,.127,.083,.112,Y)
  box(0,.64,2.246,1.987,.426,.107,Y)
  box(0,.41,2.179,1.653,.079,.046,'+'+W)
  box(-.31,-.23,1.259,.923,.546,.257,'59623e')
  for i in range(7):
   x=-.7+.124*i
   cyl(x,-.296,1.508,.042,.233,Y,10)
   cyl(x,-.296,1.666,.042,.089,O,10,.002)
  cyl(.524,-.119,1.297,.263,.351,I)
  box(.524,-.109,1.629,.124,.142,.654,R)
  tube((.504,-.105,1.91),(.843,-.36,2.09),.041,S)
  cyl(.846,-.36,2.091,.072,.115,D)
 elif k==19:
  box(-.421,.112,1.593,.837,1.15,.948,L)
  box(-.421,-.49,1.573,.683,.099,.564,I)
  for j in range(3):box(-.421,-.547,1.418+j*.156,.544,.025,.101,'+'+Y if j==1 else F)
  cyl(-.418,.149,2.198,.224,.266,M,16,.436)
  cyl(-.418,.149,2.351,.442,.059,I)
  for i in range(9):cyl(-.418+cos(i*2.39)*.234,.149+sin(i*2.39)*.234,2.42,.098,.156,L if i%2 else O,6,.056)
  tank(.495,.293,1.11,.331,.779,S,L)
  for j in range(3):
   x=.16+.281*j
   cyl(x,-.48,1.264,.12,.292,W)
   cyl(x,-.48,1.286,.123,.118,L)
 else:
  box(-.372,.551,1.643,1.049,.476,1.05,W)
  box(-.38,.285,1.665,.92,.078,.854,T)
  for j in range(2):
   for i in range(4):
    x=-.719+.227*i;z=1.464+j*.354
    cyl(x,.191,z,.076,.218,'+'+H if i%2 else S)
    cyl(x,.191,z+.14,.051,.056,R)
   box(-.375,.169,1.326+j*.354,.92,.251,.055,W)
  box(.541,.31,1.596,.68,.746,.942,A)
  box(.546,-.084,1.792,.376,.056,.121,W);box(.546,-.085,1.792,.118,.059,.367,W)
  panel(.546,-.109,1.373,.448,.287)
  for i in range(2):
   for j in range(4):
    x=-.754+j*.232;y=-.617+i*.317
    cyl(x,y,1.284,.083,.321,'+'+P if j%2 else T)
    cyl(x,y,1.476,.069,.067,W)
  box(.598,-.55,1.215,.487,.389,.185,W)
  box(.598,-.55,1.31,.486,.126,.039,R)

import runpy
assembly=runpy.run_path(str(Path(__file__).with_name("heads.py")))
assembly['bind'](globals())
def top(k):
 assembly['head'](k,0)

cam=b.data.objects.new('Ortho 30',b.data.cameras.new('Axonometric'))
scene.collection.objects.link(cam)
cam.data.type='ORTHO'
cam.rotation_euler=V((1,-1,sqrt(2/3))).to_track_quat('Z','Y').to_euler()
scene.camera=cam
mx=cam.rotation_euler.to_matrix()
def layout(cols,rows,cw,ch,span):
 scene.render.resolution_x=cols*cw
 scene.render.resolution_y=rows*ch
 cam.data.ortho_scale=max(cols,rows*ch/cw)*span
 cam.location=mx@V((0,0,36))
 def place(i,anchor):
  return mx@V(((i%cols-cols/2+.5)*span,(rows/2-i//cols-anchor)*ch*span/cw,0))
 return place
def render(name):
 scene.render.filepath=str(out/(name+'.png'))
 print('RENDER',name,flush=True)
 b.ops.render.render(write_still=True)
units=[1.86,.843,.85,.92,1.57,.79,.86,1.045,.88,.84,1.18,.93,1.01,1.46,1.04,1.02,.86,.87,.93,.85,.845,1.06,1.02,1.78]
stretches={0:(.91,.91,1.04),23:(.97,.97,1.103),9:(1.,1.,1.21),21:(.787,1.21,.915),6:(1.,1.,.63),10:(.8,.8,1.)}
parts={}
place=layout(6,4,384,448,3.95)
mount={2:(0,0,.85),5:(0,0,.85),8:(0,0,.85),22:(0,0,.85),7:(0,0,1.64),13:(0,-.39,2.64)}
for i,spec in enumerate(specs):
 collection=b.data.collections.new('%02d  %s'%(i+1,spec[1]))
 scene.collection.children.link(collection)
 module(i)
 body=finish(spec[0],bevel=.015)
 stretch=stretches.get(i,(1.,1.,1.))
 for v in body.data.vertices:
  for j in range(3):v.co[j]*=stretch[j]
 body.location=place(i,.75)
 parts[i]=[body]
 if i in mount:
  top(i)
  ob=finish(spec[0]+' • Rotor',body,.012)
  ob.location=mount[i]
  parts[i].append(ob)
print('MODELLED',len(parts),flush=True)
# Working .blend has individually named base and articulating meshes, in an editable grid.
if mode in ['all','models']:
 dims=[]
 for i,objs in parts.items():
  objs[0].scale=(units[i],)*3
  objs[0].location=((i%6-2.5)*5.3,(1.5-i//6)*5.3,0)
  points=[(v.co+V(mount[i]) if j else v.co)*units[i] for j,o in enumerate(objs) for v in o.data.vertices]
  dims.append([round(max(v[k] for v in points)-min(v[k] for v in points),3) for k in range(3)])
 (out/'sizes.gd').write_text('extends RefCounted\nconst UNITS='+str(units)+'\nconst METRES='+str(dims)+'\n')
 (out/'dimensions.json').write_text(json.dumps(dims))
 cam.data.ortho_scale=41
 b.ops.wm.save_as_mainfile(filepath=str(out/'Camp.blend'),compress=True)
 for i,objs in parts.items():objs[0].location=place(i,.75);objs[0].scale=(1,1,1)
 cam.data.ortho_scale=6*3.95
if mode in ['all','static','draft']:
 for items in parts.values():
  if len(items)==2:items[1].hide_render=True
 if mode=='draft': scene.cycles.samples=3;scene.render.resolution_percentage=58
 render('modules')
if mode in ['all','moving']:
 bake=runpy.run_path(str(Path(__file__).with_name("moving_levels.py")))['bake']
 for atlas in ('motion','rotors'):bake(globals(),atlas)


