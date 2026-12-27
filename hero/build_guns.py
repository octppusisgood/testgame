"""Build the original comic weapon set. All coordinates below are stylized
screen-art units. +Z is forward in the exported Godot/Blender assets.
Rebuild with python hero/build_guns.py then let Godot import the GLBs.
"""
from pathlib import Path
from math import sin,cos,pi,hypot
import numpy as np, struct,json,math
from functools import lru_cache
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'hero/guns'
OUT.mkdir(exist_ok=True)
V=np.array
ink='121829'; dark='202a40'; black='101624'; gun='36445d'; metal='63718b'; steel='a4b4c5'; bright='d5e7f4'
styles={
 'base':('465674','25314a','ffc14b','95e5fa','7589a0'),
 'coast':('d4e5ed','225b9b','ff5b39','5bffff','6b9fce'),
 'foundry':('fa7524','40485c','ffbf43','ff6122','824035'),
 'forest':('6d7944','9e4f30','f7c461','f4de75','cf7844'),
 'prism':('6947a2','322555','7ffcf1','6bfef6','b893ef')}
@lru_cache(None)
def rgba(hex):
 r=V(list(bytes.fromhex(hex)))/255.
 return np.where(r<=.04045,r/12.92,((r+.055)/1.055)**2.4)
def unit(a):return a/np.maximum(1e-9,np.linalg.norm(a,axis=-1,keepdims=True))
def rgb(c,k):return ''.join('%02x'%min(255,int(x*k)) for x in bytes.fromhex(c))
def group(k):
 global active
 active=pieces.setdefault(k,[])
def face(points,c,normal=None):
 p=V(points,dtype=float)
 if len(p)<3:return
 n=unit(np.cross(p[1]-p[0],p[2]-p[0]))
 if np.linalg.norm(n)<.1:return
 if normal is not None and n@normal<0:p=p[::-1];n=-n
 active.append((p,n,c))
def cross(a,b,c):
 return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def triangles(p):
 ids=list(range(len(p)))
 while len(ids)>3:
  for j,y in enumerate(ids):
   x,z=ids[j-1],ids[(j+1)%len(ids)]
   a,b,c=p[x],p[y],p[z]
   if cross(a,b,c)<.0001:continue
   if any(min(cross(a,b,p[q]),cross(b,c,p[q]),cross(c,a,p[q]))>=-.0001 for q in ids if q not in (x,y,z)):continue
   yield [x,y,z];del ids[j];break
  else: raise ValueError(('invalid polygon',p))
 yield ids
def plate(p,w,c,z=0,b=.55):
 # Beveled profiles, with the same winding on the near and far sides.
 a=V(p,float)
 if np.sum(a[:,0]*np.roll(a[:,1],-1)-a[:,1]*np.roll(a[:,0],-1))<0:a=a[::-1]
 edges=np.roll(a,-1,axis=0)-a
 normals=unit(edges[:,::-1]*[-1,1])
 b=min(w*.32,b,float(np.min(np.linalg.norm(edges,axis=1)))*.28)
 bis=normals+np.roll(normals,1,axis=0)
 offset=bis/np.maximum(.55,np.sum(bis*normals,axis=1,keepdims=True))*b
 tri=list(triangles(a))
 for i in [-1,1]:
  ring=np.column_stack((a,np.full(len(a),z+i*(w*.5-b))))
  cap=np.column_stack((a+offset,np.full(len(a),z+i*w*.5)))
  for pick in tri:face(cap[pick],c,[0,0,i])
  for j in range(len(a)):
   k=(j+1)%len(a)
   if b:face([ring[j],ring[k],cap[k],cap[j]],rgb(c,1.15),[*-normals[j],i])
   if i==-1:back=ring
   else:face([back[j],back[k],ring[k],ring[j]],c,[*-normals[j],0])
def box(x,y,l,h,w,c,z=0,s=.65):
 s=min(s,l*.35,h*.35)
 if s:plate([(x+s,y),(x+l-s,y),(x+l,y+s),(x+l,y+h-s),(x+l-s,y+h),(x+s,y+h),(x,y+h-s),(x,y+s)],w,c,z,min(.7,s*.75))
 else:plate([(x,y),(x+l,y),(x+l,y+h),(x,y+h)],w,c,z,.12)
def cyl(a,b,r,c,r2=None,n=16):
 a=V(a,float);b=V(b,float);d=unit(b-a)
 if r2 is None:r2=r
 u=unit(np.cross(d,[0,1,0] if abs(d[1])<.98 else [1,0,0]));v=np.cross(d,u)
 t=np.arange(n)*2*pi/n
 ring=np.cos(t[:,None])*u+np.sin(t[:,None])*v
 p=a+ring*r;q=b+ring*r2
 face(p,c,-d);face(q,c,d)
 for j in range(n):face([p[j-1],p[j],q[j],q[j-1]],c,ring[j]+ring[j-1])
def tube(x,end,y,r,c,r2=None,z=0,n=16):cyl([x,y,z],[end,y,z],r,c,r2,n)
def disk(x,y,r,w,c,z=0,n=16):cyl((x,y,z-w*.5),(x,y,z+w*.5),r,c,n=n)
def pair(x,y,l,h,at,c,b=.65,t=.7):
 for s in [-1,1]:box(x,y,l,h,t,c,s*at,b)
def slash(x,y,dx,dy,width,at,c):
 for s in [-1,1]:plate([(x,y),(x+width,y),(x+dx+width,y+dy),(x+dx,y+dy)],.5,c,s*at,.08)
def screw(x,y,at=6.2,r=1.2):
 for i in [-1,1]:
  disk(x,y,r,.65,ink,i*at,10)
  disk(x,y,r*.62,.4,steel,i*(at+.36),6)
def rail(x,y,length):
 box(x,y,length,2.3,6,ink)
 for i in range(int(length/3.5)):box(x+i*3.5,y-1.2,2.5,2,7,gun,0,.19)
def logo(x,y,w=6):
 if st==2:
  for j in range(3):slash(x+j*3,y,2,-4,1.65,w,accent)
 elif st==3:
  for s in [-1,1]:
   disk(x+2,y-2,3,.51,accent,s*w)
   disk(x+2,y-2,2.3,.5,dark,s*(w+.34))
  slash(x-.5,y,4,-4,1.4,w+.7,accent)
 elif st==4:
  for s in [-1,1]:plate([(x-2,y-2),(x+1.3,y-2.7),(x+2,y-6),(x+3,y-2.7),(x+6,y-2),(x+2.8,y-.8),(x+2,y+2),(x+1,y-.9)],.8,glow,s*w,.1)
 else:
  slash(x,y-3,2,3,1.9,w,second if st else accent)
  slash(x+2,y,3,-3,1.9,w,second if st else accent)
def glass(x,y,l,r):
 tube(x,x+l,y,r,black)
 tube(x-.2,x-.5,y,r*.72,glow)
 tube(x+l+.1,x+l+.5,y,r*.73,glow)
# Factory optics, carry handles and rests occupy removable sockets.
def modular(name):
 def wrap(fn):
  def separated(*args):
   global active
   parent=active
   if parent is not pieces.get('opt_'+key):group(name)
   fn(*args)
   active=parent
  return separated
 return wrap
@modular('FactoryTop')
def micro(x,y):
 box(x,y-2,17,3,9,dark)
 box(x+4,y-7.3,9,5.4,7,black)
 pair(x+5,y-6,6,2.1,3.55,glow)
 box(x+3,y-8,11,1.8,8,body)
@modular('FactoryTop')
def scope(x,y,l,wide):
 for p in (.30,.63):
  a=x+l*p
  box(a-4,y,8,12,9,dark)
  box(a-5,y+8,10,3.5,11,metal)
  tube(a-2,a+2,y,6.3,metal)
  screw(a,y+6,4.65,1)
 tube(x,x+l,y,4.7,gun)
 tube(x,x+13,y,7.3,dark)
 tube(x+13,x+19,y,7.3,metal,4.7)
 tube(x+2,x+4,y,7.6,body)
 tube(x+l-26,x+l-12,y,4.7,body,wide)
 tube(x+l-12,x+l,y,wide,dark)
 tube(x+l-7,x+l-5,y,wide+.3,accent)
 for a in [x+.1,x+l-2]:glass(a,y,2.1,7.7 if a<x+1 else wide+.4)
 mid=x+l*.46
 disk(mid,y,5.,15,dark)
 disk(mid,y,3.65,16,metal)
 disk(mid,y,1.7,17,black)
 cyl((mid,y-4,0),(mid,y-9,0),5,black)
 cyl((mid,y-9,0),(mid,y-10,0),4.6,body)
 if st==4:
  plate([(mid+8,y-4),(mid+15,y-11),(x+l+5,y-11),(x+l+12,y-4),(x+l+10,y),(x+l-3,y),(x+l-5,y-5)],6,body)
  pair(mid+18,y-9,17,2,3.1,glow)
def stock(x,end,y,style):
 # Five separate rear profiles, with open braces on the light patterns.
 l=end-x
 if style in [0,1]:
  tube(x+7,end+3,y,5,metal)
  plate([(x,y-7),(end-11,y-7),(end,y-4),(end,y+5),(x+8,y+22),(x,y+22)],11,second)
  plate([(x+1,y-10),(end-15,y-10),(end-4,y-5),(end-6,y),(x,y)],13,body)
  pair(x+7,y-7,l*.57,2,6.7,top)
  slash(x+7,y+14,l-18,-10,5,6.,black)
  if st==1:
   for j in range(3):slash(end-24+j*4,y-3,3,-4,2,7.2,accent)
 elif style==2:
  plate([(x,y-11),(end-7,y-11),(end+1,y-6),(end,y+5),(x+26,y+7),(x+13,y+20),(x,y+20)],12,gun)
  plate([(x,y-9),(end-9,y-9),(end,y-5),(end-2,y+2),(x+6,y+2)],13,body)
  pair(x+6,y-12,l*.56,4.8,4.9,metal)
  slash(x+5,y+13,13,-7,5,6.2,black)
  screw(x+9,y-3,6.6)
 elif style==3:
  plate([(x,y-10),(end-7,y-10),(end+1,y-5),(end+1,y+5),(end-17,y+6),(x+8,y+21),(x,y+20)],12,'985032')
  plate([(x+3,y-8),(end-10,y-8),(end-1,y-4),(end-12,y+1),(x+8,y+14),(x+3,y+14)],13,'be6538')
  for j in range(3):slash(x+5,y+3*j-1,l*.48,-4,2.,6.75,'e7a157')
  logo(x+10,y+5,7.3)
 else:
  plate([(x,y+1),(x+16,y-10),(end,y-10),(end+5,y-3),(end-5,y+3),(x+16,y+3),(x+4,y+16),(x,y+22)],10,body)
  plate([(x,y+17),(end-9,y),(end+3,y),(end+2,y+6),(x+4,y+24)],9,second)
  slash(x+3,y+19,l-14,-17,4,4.7,glow)
  pair(x+15,y-7,l-16,2.2,5.2,top)
 box(x-3,y-9,5,31,13,ink)
 for j in range(5):pair(x-2,y+4+j*3,3,1,6.6,metal)
def handle(x,y,small=False):
 h=22 if small else 25
 plate([(x-5,y),(x+8,y),(x+2,y+h-3),(x+4,y+h),(x-12,y+h),(x-12,y+h-4)],10,black)
 plate([(x-4,y+2),(x+6,y+2),(x+.6,y+h-3),(x-10,y+h-3)],10.8,second if st==3 else gun)
 for j in range(3):pair(x-5.1-j*1.25,y+6+j*4.6,7.5,1.95,5.5,accent if st==2 else dark)
 box(x+4,y+8,17,2.2,4.5,ink)
 box(x+18,y-3,3.3,12,5.3,dark)
 plate([(x+7,y-1),(x+12,y-1),(x+9,y+5),(x+11,y+7),(x+8,y+7),(x+6,y+4)],3.3,metal)
def tip(x,y,style,length=18):
 r=[4.,4.8,6.,4.,6.][style]
 tube(x-length,x-2,y,r,dark)
 if style==3:tube(x-length*.74,x-3,y,r,top,r+1)
 tube(x-4,x,y,r+.65,metal if style!=4 else body)
 tube(x-.2,x+.05,y,r*.77,black)
 tube(x-length+1,x-length+3,y,r+.37,accent)
 for j in range(1,int(length/5)-1):tube(x-length+2+j*4,x-length+3+j*4,y,r+.1,metal if style!=4 else glow)
def magazine(x,y,length,mode):
 group("Magazine")
 if mode=='drum':
  box(x-7,y-4,14,15,10,dark)
  cy=y+length*.5
  for radius,w,c in [(18,15,black),(16,16,second),(13.8,17,metal),(12.2,18,dark),(6.1,19,accent),(4.5,20,gun)]:
   disk(x,cy,radius,w,c,n=24)
  for j in range(12):
   disk(x+10*cos(j*pi/6),cy+10*sin(j*pi/6),1,19,top,n=6)
  logo(x-2,cy+2,10.2)
 elif mode=='belt':
  box(x-19,y,38,length,24,gun)
  box(x-17,y+4,34,length-7,25,second)
  box(x-20,y+1,40,4,26,metal)
  for i in range(4):slash(x-11+i*5,y+length-5,4,-9,3,13,accent)
  for j in range(7):
   for s in [-1,1]:
    a=x-14+4.4*j
    cyl([a,y-7+abs(3-j),s*9],[a,y+6,s*9],1.8,'deb16c',n=8)
    box(a-1.9,y-1,3.8,2,4,'814526',s*9)
 elif mode=='curved':
  plate([(x-10,y-3),(x+8,y-3),(x+12,y+14),(x+22,y+length-6),(x+4,y+length),(x-6,y+16)],11,dark)
  plate([(x-7,y),(x+6,y),(x+10,y+14),(x+18,y+length-7),(x+6,y+length-3),(x-4,y+16)],12,accent if st==3 else second)
  for j in range(3):slash(x-5+j*4,y+3,8,length-10,1.7,6.1,black)
  plate([(x+2,y+length-3),(x+22,y+length-10),(x+24,y+length-5),(x+4,y+length+2)],13,metal)
 elif mode=='shell':
  tube(x-14,x+14,y,3.45,'ea593e')
  tube(x-14,x-11,y,3.7,'fbd178')
  tube(x+13,x+14,y,3.6,black)
 else:
  w=14 if kind in ('smg','pistol') else 22
  a=w*.5;dx=-4 if mode=='rear' else (6 if kind=='smg' else 2)
  plate([(x-a,y-5),(x+a,y-5),(x+a+dx,y+length),(x-a+dx,y+length)],10,ink)
  slash(x-a+2,y+1,dx*.82,length-4,w-4,5.1,second)
  for j in range(3):slash(x-a+3+j*(w-7)*.5,y+3,dx*.65,length-10,1.6,5.5,glow if st==4 else ink)
  box(x-a+dx-1,y+length-2,w+2,4,12,metal if not st==4 else body)
  pair(x-a+dx,y+length-1,w,1.4,6.1,accent)
 group("Body")
def slide(x,y,length):
 group("Action")
 box(x,y,length,6,13.6,ink)
 pair(x+1,y+.4,length*.59,4,7,metal)
 pair(x+length*.59,y+1,length*.23,1.8,7,glow)
 box(x+1,y+1,3,4,20,gun)
 group("Body")
@modular('FactoryTop')
def carry(x,y,l):
 plate([(x,y),(x+10,y-14),(x+l-11,y-14),(x+l,y),(x+l-7,y),(x+l-14,y-9),(x+14,y-9),(x+6,y)],6,body)
 box(x+8,y-15,l-17,6,8,second)
 pair(x+11,y-13,l-24,1.5,4.3,top)
@modular('FactoryRest')
def feet(x,y):
 for i in [-1,1]:
  cyl((x,y,0),(x+13*i,y+29,12*i),1.85,metal)
  box(x+13*i-4,y+28,8,4,7,ink,12*i)
  disk(x,y,3.8,12,gun)
def pistol():
 x0=[52,52,54,55,53][st]; end=[135,143,148,144,146][st]
 handle(71,49,True)
 box(x0+3,42,62,10,11,dark)
 pair(82,47,34,3,5.6,second)
 screw(82,49,6.)
 if st==3:
  tube(96,143,41,3.4,metal)
  tip(end,41,st,11)
  box(59,36,45,13,11,second)
  tube(101,109,41,7.9,accent)
  group('Action')
  disk(78,42,10,15,body)
  pair(70,39,16,3,7.55,accent)
  for j in range(3):slash(71+j*5,39,2,-4,2,7.65,top)
  group('Body')
  box(55,31,44,5,9,body)
  box(58,28,6,5,5,metal)
  logo(90,48)
 else:
  l=[74,83,71,0,57][st]
  tube(x0+l-4,end,41,4,metal)
  if st==4:tip(end,41,4,31)
  if st==2:tip(end,41,2,19)
  group("Action")
  plate([(x0,36),(x0+6,30),(x0+l-5,30),(x0+l,34),(x0+l,45),(x0,45)],12,body)
  pair(x0+3,42,l-6,3,6.2,second)
  box(x0+6,27,6,4,8,gun)
  box(x0+l-10,27,3,4,3,accent)
  pair(x0+28,31,18,6,6.25,black)
  pair(x0+30,32,12,3,6.55,metal)
  for j in range(4):slash(x0+3+j*4,41,4,-9,2,6.4,ink)
  if st==4:
   plate([(x0+9,31),(x0+15,24),(x0+33,24),(x0+28,31)],8,second)
   pair(x0+15,25,11,1.8,4.2,glow)
   slash(x0+25,44,9,-12,3.,6.6,accent)
  elif st==2:
   pair(x0+22,33,28,9,6.65,gun)
   pair(x0+25,36,23,2,7,accent)
   box(101,51,19,6,10,gun)
  else:
   logo(x0+20,40,6.6)
   for j in range(3):slash(x0+l-19+j*4,41,3,-8,2,6.35,accent)
  group("Body")
  box(95,51,20,3,9,gun)
 group('Magazine')
 box(61,66,14,7,9,gun)
 box(59,71,18,4,12,black)
 pair(62,71,13,1.7,6.1,accent)
 group('Body')
 return x0,end,71,55,41,(68,64),(68,62),(83,38)
def smg():
 start=[22,20,19,18,19][st]
 end=[177,174,169,166,175][st]
 y=44
 if st in [0,1]:
  tube(start+3,73,y,4.4,metal)
  plate([(start,34),(56,34),(67,40),(64,45),(27,55),(start,66)],9,second)
  box(start-2,32,7,34,12,dark)
  pair(start+7,36,22,2,4.6,accent)
  slash(start+9,49,19,-5,4,4.7,ink)
 elif st==2:
  plate([(start,35),(34,30),(70,30),(76,53),(37,55),(30,69),(start,68)],12,gun)
  box(start-3,32,5,36,13,black)
  pair(start+8,32,38,8,6.25,body)
  for j in range(4):slash(31+j*5,40,3,-6,2,6.65,black)
 elif st==3:stock(start,68,y,3)
 else: stock(start+3,69,y,4)
 tube(100,end,y,4.4,metal)
 plate([(63,38),(70,33),(113,33),(128,39),(124,53),(68,53),(61,47)],12,body)
 handle(81,49)
 pair(70,49,50,3,6.3,second)
 screw(71,43);logo(76,43,6.35)
 slide(90,37,24)
 tip(end,y,st,23 if st==4 else 14)
 if st==0:
  box(113,35,36,16,11,gun)
  rail(66,32,73)
  for j in range(4):pair(117+j*7,39,4,4,5.75,ink)
  micro(81,30)
 elif st==1:
  rail(65,32,72)
  micro(82,30)
  plate([(111,35),(147,35),(151,47),(141,56),(117,56)],13,body)
  for j in range(4):slash(117+j*6,40,4,8,3,6.65,dark)
  box(145,28,4,9,4,gun)
 elif st==2:
  carry(63,34,57)
  box(121,34,26,17,12,gun)
  group('FactoryRest')
  plate([(122,50),(136,50),(142,74),(133,74)],10,body)
  group('Body')
  for j in range(3):slash(126+j*6,46,4,-9,3,6.15,ink)
 elif st==3:
  box(121,36,23,16,10,second)
  group('FactoryRest')
  plate([(125,48),(138,48),(135,72),(127,72)],8,second)
  group('Body')
  screw(135,42,5.3)
  box(74,28,6,6,6,accent)
 else:
  carry(59,34,70)
  plate([(121,35),(147,36),(152,50),(138,52),(121,52)],11,body)
  group('FactoryRest')
  plate([(127,50),(141,50),(128,70),(120,70)],11,body)
  group('Body')
  slash(123,49,18,-11,4,5.9,accent)
  tube(141,148,y,7,top)
 mode=['stick','stick','rear','drum','stick'][st]
 a=[108,108,48,113,104][st];l=[32,39,34,34,31][st]
 magazine(a,51,l,mode)
 return start,end,81,55,y,(a,52),(128,51),(96,39)
def scatter():
 x0=13
 end=[236,244,246,249,251][st]
 y=43
 stock(x0,76,y,st)
 handle(81,50)
 box(68,33,66,21,12,body)
 pair(73,49,52,4,6.2,second)
 logo(76,44,6.2);screw(89,47,6.2)
 pair(98,37,27,6,6.2,black)
 pair(99,38,19,4,6.5,metal)
 tube(129,end-6,y,4.3,metal)
 tube(128,end-26,y+9,4.,dark)
 if st==0:
  box(135,36,47,9,12,gun)
  rail(91,32,77)
  box(end-22,31,4,11,4,black)
 elif st==1:
  rail(85,32,54)
  box(129,34,73,13,12,gun)
  box(end-24,29,4,12,5,second)
  for j in range(3):
   x=24+j*9
   cyl((x,40,8),(x-3,53,8),3.2,accent)
   cyl((x+1,38,8),(x,41,8),3.5,'ffc14b')
 elif st==2:
  for j in range(4):
   box(76+j*9,30,7,12,14,ink)
   pair(77+j*9,31,5,10,7.2,body)
  box(124,31,68,15,12,body)
  for j in range(7):slash(132+j*7,42,4,-9,2.5,6.4,ink)
  group('FactoryRest')
  plate([(141,53),(157,53),(171,72),(159,76)],10,dark)
  group('Body')
 elif st==3:
  tube(126,end-4,46,6.,'845336',z=3.5)
  tube(126,end-4,46,6.,'845336',z=-3.5)
  tube(122,end-12,36,2.3,metal)
  box(85,29,5,7,5,accent)
  pair(90,34,17,9,6.3,top)
 else:
  plate([(126,35),(191,31),(218,38),(208,48),(135,49)],12,body)
  for j in range(5):slash(144+j*11,45,5,-11,4,6.25,glow)
  group('FactoryRest')
  plate([(135,51),(149,53),(156,66),(176,66),(186,52),(199,52),(184,73),(147,73)],8,second)
  slash(153,71,4,-2,23,4.1,top)
  group('Body')
  rail(73,32,45)
  micro(89,30)
 tip(end,y,st,[14,22,31,11,32][st])
 group('Action')
 l=[52,54,45,66,50][st]
 box(140,46,l,14,14,second)
 for j in range(int(l/6)):slash(143+j*6,49,2,8,2.1,7.25,top if st==3 else black)
 box(139,46,4,14,15,metal)
 group('Body')
 magazine(110,53,0,'shell')
 return x0-3,end,81,55,y,(110,53),(156,57),(107,40)
def longgun():
 sn=kind=='sniper';mg=kind=='lmg'
 x0=13
 y=43
 end=([267,282,280,284,286] if sn else [229,242,240,240,249] if mg else [229,235,231,227,240])[st]
 rear=mg and st==4 or kind=='rifle' and st==2 or sn and st==4
 stock(x0,73,y,st)
 handle(82,50)
 box(67,32,86 if not sn else 93,23,12,body)
 pair(72,47,77,6,6.3,second)
 screw(71,39,6.2);logo(78,44,6.4)
 rail(85,31,62)
 tube(122,end-5,y,5 if mg else 3.5,metal)
 tip(end,y,st,([19,51,30,13,41] if sn else [21,21,23,14,27])[st])
 if sn:
  scope(75,20,[77,91,104,80,99][st],[8,10,10,9,9][st])
  if st==2: feet(185,52)
  if st==1: tube(206,214,y,5,metal)
  if st==3: tube(199,208,y,4.5,top)
 elif mg:
  if st in [0,1]:micro(71,30)
  carry(98,31,49 if st!=4 else 58)
  if st==3:feet(186,52)
  if st==2:
   for j in range(6):
    a=j*pi/3
    tube(159,end-4,y+sin(a)*7.,2.8,metal,z=cos(a)*7)
   for a in [174,195,211]:tube(a,a+5,y,11,gun)
   tube(146,172,y,16,body)
   for j in range(4):tube(149+4*j,151+4*j,y,16.5,accent)
 elif st==1:micro(88,30)
 elif st==2:carry(75,31,68)
 elif st==3:
  box(68,25,7,9,5,metal)
  box(97,28,37,7,8,second)
 else:micro(83,30)
 if not (mg and st==2):
  front=[188,203,182,182,201][st]
  if sn: front=[189,209,195,201,222][st]
  L=front-139
  plate([(139,35),(front-7,35),(front,40),(front-5,51),(150,54),(139,51)],13,body if st!=3 else second)
  if st==0:
   rail(140,34,L-6)
   pair(143,39,L-10,9,6.6,ink)
   for j in range((L-15)//7):pair(146+7*j,40,3.5,6,7.,metal)
  elif st==1:
   for j in range((L-10)//7):slash(145+j*7,39,4,8,3,6.7,dark)
   box(146,52,L-6,3,11,second)
   if not sn:box(front-5,27,5,12,4,dark)
  elif st==2:
   box(137,36,L-5,13,13.8,gun)
   for j in range((L-9)//6):pair(141+j*6,40,3,5,7,black)
   if not sn:
    group('FactoryRest')
    plate([(141,52),(154,52),(149,67),(139,67)],10,metal)
    group('Body')
  elif st==3:
   if mg:
    tube(136,183,y,8,body)
    for j in range(6):disk(143+j*6,y,1.8,16.4,black)
   else:
    slash(144,45,L-17,-6,3,6.7,'e6954b')
    slash(145,49,L-19,-4,4,6.75,'85422d')
   if not sn:
    tube(184,194,y,6,metal)
    box(196,28,5,17,4,dark)
  else:
   tube(147,front,y,7,second)
   for j in range((L-5)//9):
    tube(145+j*9,148+j*9,y,10,top)
    tube(148+j*9,149+j*9,y,9,glow)
   if not sn:
    group('FactoryRest')
    plate([(135,54),(160,54),(152,63),(142,63)],8,dark)
    group('Body')
 if sn:
  group('Action')
  box(94,36,41,7,13.4,gun)
  cyl((110,40,6),(112,48,15),2.,steel)
  disk(112,48,3.4,6,metal,15)
  pair(99,38,23,3,7.,ink)
  group('Body')
 else:slide(95,37,28)
 a=52 if rear else 124 if mg or sn else 117
 mode='rear' if rear else ('drum' if st in [2,3] else 'belt') if mg else 'curved' if not sn and st in [0,1,3] else 'straight'
 mag_y=50 if not rear else 46
 magazine(a,mag_y,27 if mg or rear else 22 if sn else 37,mode)
 return x0-3,end,82,55,43,(a,mag_y),(155 if sn else 151,53),(110,39)
def rocket():
 tube(28,215,41,12,gun)
 tube(5,36,41,19,metal,11)
 tube(4,12,41,19,dark)
 tube(3.7,5,41,15,black)
 for x in [39,58,131,144,197]:tube(x,x+6,41,13,ink)
 tube(60,126,41,13,'9d633b')
 for j in range(9):tube(62+j*7,64+j*7,41,13.4,'d79c5a')
 box(112,52,66,9,11,gun)
 handle(125,56)
 box(165,56,11,24,9,dark)
 micro(113,28)
 group('Action')
 box(136,32,19,4,28,metal)
 group('Magazine')
 tube(201,213,41,11,'65795d')
 tube(213,233,41,10,'829252',20)
 tube(233,246,41,20,'96a062')
 tube(238,241,41,20.2,accent)
 tube(246,280,41,20,'71874f',2)
 tube(280,283,41,2,metal)
 group('Body')
 return 4,283,125,64,41,(222,41),(168,64),(132,41)
# The six assigned weapons share the nine sockets of the regular models.
# Each moving action, factory sight and magazine is a separate local mesh.
def badge(x,y,z=7.2,c=None):
 for s in [-1,1]:
  plate([(x,y-5),(x+1.5,y-1.2),(x+4.5,y),(x+1.5,y+1.2),(x,y+5),(x-1.5,y+1.2),(x-4.5,y),(x-1.5,y-1.2)],.54,c or glow,z*s,.04)
def assigned(key):
 if key=='fa_sparrow':
  # Folded swallow stock, raised reflex and open vented barrel frame.
  plate([(21,32),(65,32),(84,42),(69,46),(38,39),(24,54),(21,67),(15,67),(15,44)],10,body)
  box(15,35,5,32,12,ink)
  tube(25,73,42,3.7,steel)
  slash(19,50,43,-9,9,5.6,accent)
  pair(25,35,29,2,5.4,top)
  handle(75,50)
  plate([(59,34),(68,29),(113,29),(126,33),(149,33),(169,43),(162,51),(105,53),(98,48),(65,48)],13,second)
  plate([(64,32),(115,32),(119,35),(155,35),(155,48),(119,48),(107,43),(64,43)],14,body)
  for x in (67,90,111):screw(x,35,7.25,.85)
  for j in range(4):slash(119+8*j,45,5,-8,4,7.3,ink)
  for j in range(2):slash(65+6*j,46,3,-8,3,7.5,WHITE)
  tube(144,180,41,5.8,metal)
  tube(166,182,41,6.8,ink)
  for j in range(3):tube(168+4*j,169+4*j,41,6.95,glow)
  tube(182,184,41,5,body);tube(184,184.2,41,3.6,black)
  plate([(130,50),(147,50),(140,66),(137,68),(132,65)],8,dark)
  rail(75,30,44);micro(90,28);slide(81,36,27);magazine(108,48,34,'straight')
  badge(157,42,7.5)
  return 15,184,75,55,41,(108,48),(135,56),(93,39)
 if key=='fa_flare':
  # Short paired bore, diagonal shield frame and a separate broad pump.
  stock(13,80,43,2);handle(81,50)
  box(65,33,71,22,14,ink)
  plate([(62,35),(68,29),(93,29),(105,34),(122,34),(135,38),(126,53),(68,53)],15,body)
  pair(90,36,32,8,7.7,second);pair(93,38,18,3,8.1,glow)
  for i in [-1,1]:
   tube(124,239,42,5.55,metal,z=i*5.8)
   tube(196,240,42,5.85,ink,z=i*5.8)
   tube(201,209,42,6.3,accent,z=i*5.8)
   tube(235,244,42,6.65,body,z=i*5.8)
   tube(244,244.3,42,4.95,ink,z=i*5.8)
   tube(244.3,244.5,42,3.8,'c2432a',z=i*5.8)
   tube(244.5,244.7,42,3.,black,z=i*5.8)
  box(126,31,73,16,24,body)
  box(179,28,22,22,25,second)
  for j in range(5):slash(129+j*9,45,5,-10,5,12.4,ink)
  for x in (182,190):slash(x,47,4,-16,5,12.8,WHITE)
  for x in (217,226):box(x,33,4,18,25,body)
  rail(72,28,51);micro(90,26);badge(78,40,8.)
  group('Action')
  box(139,46,57,16,20,gun)
  for j in range(7):slash(142+j*7,48,2,11,3.4,10.2,accent if j in (0,6) else ink)
  box(139,48,5,11,22,body)
  group('Body');magazine(109,53,0,'shell')
  return 10,244,81,55,42,(109,53),(155,58),(107,40)
 return instruments(key)

# Instruments have their own pivots and envelope in metres. The runtime uses
# the existing 3 mesh channels for housing, slide and rotor. No gun parts are
# inherited. X is the long axis, Y increases downwards on the profile.
SPAN={'fa_rue':.428,'fa_ratchet':.709,'fa_polaris':.435,'fa_echo':.448}
def track(points,at,t,c):
 for s in (-1,1):
  for a,b in zip(points,points[1:]):cyl((*a,s*at),(*b,s*at),t,c,n=6)
def sector(x,y,r,band,at,depth,c,start,stop,n):
 for j in range(n):
  a,b=[(start+(stop-start)*(j+k)/n)*pi/180 for k in (0,1)]
  plate([(x+h*cos(t),y+h*sin(t)) for t,h in [(a,r),(b,r),(b,r-band),(a,r-band)]],depth,c,at,0)
def compass(x,y,r,at,c):
 for i in range(4):
  a=pi*i/2
  def pt(d,h):return x+d*cos(a)-h*sin(a),y+d*sin(a)+h*cos(a)
  plate([pt(0,0),pt(.23*r,-.21*r),pt(r,0),pt(.23*r,.21*r)],.85,c,at,.07)
def instruments(key):
 if key=='fa_rue':
  # Raised bridge grip, rubber bumpers, shock paddles, monitoring trace.
  box(10,33,141,81,48,second,s=11)
  box(8,32,145,77,52,body,s=10)
  box(6,37,149,67,45,'25525f',s=10)
  box(17,32,127,75,53,'e5f4f1',s=7)
  for x in (37,110):
   box(x,6,13,29,18,gun,s=3)
   box(x-2,20,17,14,26,accent,s=3)
   box(x-2,28,17,5,32,ink)
  box(39,2,83,12,15,'193b49',s=4)
  box(52,1,57,14,17,second,s=3)
  for x in range(56,109,8):box(x,2,2,12,17.7,accent,s=.55)
  for x in (8,130):
   for y in (29,91):
    box(x,y,23,22,56,second,s=6)
    box(x+1,y+5,20,9,57,accent,s=2)
    screw(x+10,y+9,29,2.6)
  for s in (-1,1):
   z=s*27.
   box(38,39,86,63,3,'b7dcd5',z,6)
   box(41,41,81,59,3,body,z+s,4)
   # Four-leaf identity, cream cross on deep mint.
   disk(70,70,25,2,second,z+2*s,32)
   disk(70,70,22.8,1.5,accent,z+3*s,32)
   box(63.5,52,13,36,2,WHITE,z+4*s,1.5)
   box(52,63.5,36,13,2,WHITE,z+4.2*s,1.5)
   box(98,48,20,42,2,'103342',z+2*s,3)
   for j,h in enumerate([6,13,21,26]):
    box(101+j*4,79-h,2.4,h,1.5,glow if j<3 else 'ffbc4a',z+3.3*s,.35)
   for j in range(2):disk(104+8*j,84,2.5,1.8,'ff7868' if j else glow,z+3.6*s,10)
   for x in (42,119): 
    for y in (41,99):disk(x,y,1.6,1.6,metal,z+3*s,8)
  for x in (28,121):
   for j in (0,1):box(x+7*j,29,5,9,52,gun,s=1)
  # Moving paddles hinge up on separate sides on discharge.
  for j,x in enumerate((4,139)):
   group('Action' if j==0 else 'Magazine')
   box(x,42,18,57,55,ink,s=5)
   box(x-1,46,20,49,57,body,s=4)
   pair(x+1,50,16,40,29,'178172',3,2)
   pair(x+3,53,12,23,30,glow,1,2)
   for k in range(3):pair(x+3,78+k*4,12,2,30,ink,.5,1)
   box(x+2,39,13,8,52,metal)
   box(x+4,38,9,5,48,'fbb44a')
  group('Body')
  return 3,160,57,9,53,(148,70),(106,9),(80,70)
 if key=='fa_ratchet':
  # Open offset jaws. The adjustable lower jaw rides a lead screw. An
  # exposed 12-tooth transmission turns independently beneath the axle.
  box(7,47,144,17,15,gun,s=5)
  box(12,44,74,23,20,ink,s=6)
  for j in range(8):box(19+j*7.8,43,4,25,21,second,s=1.8)
  for x in (8,76):
   box(x,41,10,29,24,body,s=3)
   pair(x+2,45,4,21,12,accent)
  disk(11,55.5,11,24,gun,n=16)
  disk(11,55.5,6.7,25,accent,n=16);disk(11,55.5,4.2,26,ink,n=16)
  plate([(81,39),(132,39),(146,32),(169,42),(177,69),(142,75),(121,70),(81,70)],22,body,b=1)
  pair(88,47,46,17,11,'392a30',2,2)
  for j in range(5):slash(89+8*j,61,6,-12,4,12.3,accent if j<4 else glow)
  for y in (36,74):
   tube(90,139,y,3.6,metal)
   tube(97,123,y,3.9,'84ebf1')
   for x in (88,122,130):tube(x,x+5,y,5,gun)
  plate([(133,43),(152,14),(174,4),(205,7),(225,20),(224,29),(198,25),(180,42),(183,66),(158,85),(132,70)],22,second,b=1.5)
  plate([(135,36),(155,9),(178,1),(205,5),(228,18),(225,29),(202,24),(179,35),(153,51)],26,body,b=1.8)
  plate([(177,29),(201,19),(226,23),(222,34),(199,31),(183,44)],28,steel,b=1)
  for j in range(5):box(196+5*j,28+.8*j,2.5,5,27,ink)
  for x,y in [(167,13),(182,11),(215,19)]:screw(x,y,13,2.6)
  box(161,31,11,63,18,metal,s=1.5)
  for j in range(7):box(162,52+6*j,13,3,19,dark)
  group('Action')
  plate([(154,67),(174,57),(182,69),(202,78),(225,71),(229,82),(201,98),(173,97),(154,87)],24,body,b=1.5)
  plate([(177,65),(200,73),(222,67),(225,79),(199,84),(179,76)],27,steel,b=1)
  for j in range(5):box(196+5*j,72-1.1*j,2.5,5,28,ink)
  pair(169,85,27,6,12,second,2,1.8)
  for x,y in ((164,80),(202,88)):screw(x,y,12.5,2.7)
  group('Body')
  disk(153,54,26,27,black,n=20)
  disk(153,54,23,29,metal,n=20)
  group('Magazine')
  for j in range(12):
   a=j*pi/6
   plate([(153+h*cos(a+k),54+h*sin(a+k)) for h,k in [(16,-.15),(22,-.10),(22,.10),(16,.15)]],31,accent,b=.65)
  for r,w,c,n in [(18.5,32,accent,24),(15.5,33,'7b4527',24),(12,34,ink,12),(9,35,glow,6),(5.6,36,second,6)]:disk(153,54,r,w,c,n=n)
  for j in range(6):screw(153+13*cos(j*pi/3),54+13*sin(j*pi/3),17,1.55)
  group('Body')
  return 0,229,32,55,53,(153,54),(91,55),(153,54)
 if key=='fa_polaris':
  # Folding brass-edged command slate. Double-sided tactical chart,
  # sliding route strip, compass dial and retractable signal aerial.
  box(8,21,158,87,14,ink,s=8)
  box(10,22,154,85,15,accent,s=7)
  box(11,23,152,83,17,body,s=6)
  box(20,27,123,75,18,'142943',s=4)
  for x in (2,151):
   box(x,31,21,70,21,second,s=7)
   box(x,39,19,54,23,dark,s=4)
   for j in range(5):box(x+2,45+8*j,15,4,24,gun,s=1.2)
   for y in (33,98):screw(x+10,y,11,2.2)
  for x in (25,107):
   box(x,100,36,9,17,gun,s=2)
   tube(x+1,x+35,107,5,second)
   for k in (5,10,28):tube(x+k,x+k+3,107,5.2,accent)
  for s in (-1,1):
   z=s*9.6
   box(27,31,105,65,1.5,'11384e',z,2)
   for x in range(33,131,12):box(x,32,.8,63,.6,'357390',z+s*.9,.12)
   for y in range(36,95,12):box(28,y,102,.8,.6,'357390',z+s*.9,.12)
   for p in [[(28,32),(64,32),(48,43),(55,55),(32,68),(28,64)],[(68,95),(85,82),(84,72),(96,60),(108,69),(125,63),(130,66),(130,95)]]:
    plate(p,.55,'176783',z+s*1.4,.09)
   for j in range(4):
    sector(81,62,25,1.2,z+s*1.9,.7,'66e9ef',j*90+6,j*90+84,9)
   sector(81,62,14,.9,z+s*1.9,.7,'9adedf',0,360,26)
   for x,y in [(81,62),(107,46),(57,72)]:
    plate([(x,y-6),(x+4.8,y+4),(x,y+2),(x-4.8,y+4)],1,glow if x==81 else 'ff7060',z+s*3,.12)
   box(134,37,12,22,1.9,ink,z,2)
   for j in range(3):box(137,40+6*j,6,3,1,glow if j!=1 else accent,z+2*s,.4)
   box(32,83,31,8,1,ink,z+2*s,.6)
   for j in range(5):box(35+j*5,85,3,3,1,glow if j<3 else top,z+s*3,.2)
  track([(41,49),(50,58),(66,58),(72,64),(81,62),(96,59),(107,46)],12.,.95,accent)
  group('Magazine')
  for r,w,c in [(17,25,ink),(15,26,accent),(13.5,27,body)]:disk(140,78,r,w,c,n=28)
  for s in (-1,1):
   compass(140,78,12.2,14*s,accent)
   disk(140,78,3.1,1.6,glow,15*s,n=8)
  group('Action')
  for x in (30,119):
   cyl((x,25,0),(x,8,0),3,metal)
   box(x-6,4,12,16,11,second,s=3)
   box(x-4,1,8,7,10,accent,s=1)
  box(45,16,62,10,16,second,s=2)
  pair(51,18,50,4,8.3,glow,1,1.4)
  group('Body')
  return 2,172,10,66,48,(140,78),(162,66),(81,62)
 # Hand-carried field scanner. Open twin tuning forks, three dampers,
 # exposed rotating watch face, needle, range ticks and woven wrist loop.
 assert key=='fa_echo'
 box(22,48,94,25,21,ink,s=6)
 box(18,45,56,31,24,second,s=8)
 for j in range(5):box(24+7*j,44,4,33,26,body if j in (0,4) else dark,s=1.7)
 disk(16,60.5,15,24,second,n=20)
 disk(16,60.5,11,25,body,n=20)
 disk(16,60.5,6.5,26,black,n=20)
 for sign in (-1,1):
  def mirror(p):return [(x,60+sign*(y-60)) for x,y in p]
  plate(mirror([(53,53),(55,30),(75,11),(94,6),(139,6),(164,15),(159,27),(112,24),(98,31),(80,47)]),18,second,b=1.3)
  plate(mirror([(64,27),(80,12),(101,8),(141,8),(162,14),(160,20),(111,20),(90,24),(69,41)]),20,body,b=1.4)
  for x in (115,124,133):box(x,60-sign*46-6,4,13,22,accent)
  screw(85,60-sign*40,10.5,2.15)
  for s in (-1,1):
   sector(98,60,42,3,13.7*s,1,accent,50 if sign<0 else 230,125 if sign<0 else 305,12)
  group('Action')
  plate(mirror([(138,18),(157,14),(179,4),(184,7),(178,21),(144,30),(136,26)]),15,second,b=1.1)
  for s in (-1,1):plate(mirror([(155,20),(180,9),(175,17),(146,25)]),1,glow,8*s,.1)
  tube(127,157,60-sign*31,3.5,glow)
  group('Body')
 for r,w,c in [(39.5,27,ink),(36.8,29,body),(32.5,30,second),(30.4,31,dark),(27,32,'14374d')]:disk(98,60,r,w,c,n=32)
 for s in (-1,1):
  for j in range(16):
   sector(98,60,33,3 if j%4==0 else 1.5,s*16.5,1,'fffef4' if j%4==0 else glow,j*22.5,j*22.5+12,2)
 group('Magazine')
 for s in (-1,1):
  for j in range(3):
   sector(98,60,10+j*7,1.9,s*16.8,1.1,accent if j==1 else glow,-85+j*90,205+j*90,20)
  plate([(98,60),(106,37),(117,48)],1,'308ba9',s*17.4,.05)
  plate([(96,61),(107,36),(101,60)],1,glow,s*18,.1)
  for x,y in [(86,69),(112,59),(81,48)]:disk(x,y,2.4,1.6,'ffbf5f',19*s,n=8)
 disk(98,60,5,39,glow,n=16)
 disk(98,60,2.8,40,WHITE,n=12)
 group('Body')
 return 1,184,39,60,60,(98,60),(98,89),(98,60)

def save(key,label,layout,accessories=False):
 lo,hi,grip,gy,by,mag,hand,eject=layout
 scale=(SPAN[key] if key in SPAN else [.265,.536,.905,.845,1.106,1.027,1.14][family])/(hi-lo)
 if accessories: scale=.0035
 def convert(q):
  a=np.array(q,dtype=float)
  return np.column_stack((a[:,2],gy-a[:,1],a[:,0]-grip))*scale
 def pin(q):return convert([[*q,0]])[0]
 sockets={'Grip':(0.,0.,0.),'Muzzle':pin((hi,by)),'Support':pin(hand),'Magwell':pin(mag),'Ejection':pin(eject)+[scale*7,0,0]}
 if accessories:sockets={}
 else:
  # Attachments use the same (+Z forward) coordinates as the encoded grip.
  sockets['Rail']=pin((79 if family==0 else 94 if family==1 else 107,26 if family==0 else 30 if family!=2 else 32))
  sockets['Butt']=pin((lo,by))
  sockets['Lower']=pin((109 if family==0 else 136 if family==1 else 162 if family==2 else 168,53 if family==0 else 55 if family==1 else 59 if family==2 or (family==5 and st==2) else 54))
  sockets['Housing']=pin((86 if family==0 else 79 if family==1 else 88,44))
 if key in SPAN:
  sockets.update(Rail=pin(eject),Lower=pin(hand),Housing=pin(eject))
 doc={'asset':{'version':'2.0','generator':'Echo City | Hero Lab 02'},'scene':0,'scenes':[{'name':key,'nodes':[0]}],
 'nodes':[{'name':key,'children':[],'extras':{'name_cn':label,'family':kind,'collection':style}}],'meshes':[],'materials':[{'name':'Enamel','pbrMetallicRoughness':{'metallicFactor':.18,'roughnessFactor':.54}}],'accessors':[],'bufferViews':[]}
 raw=bytearray()
 def buf(a,fmt,typ,bounds=False):
  a=a.astype(fmt); blob=a.tobytes();i=len(doc['accessors'])
  doc['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=len(blob),target=34963 if typ=='SCALAR' else 34962))
  att=dict(bufferView=i,componentType=5125 if fmt=='<u4' else 5126,count=len(a),type=typ)
  if bounds:att.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
  doc['accessors'].append(att);raw.extend(blob)
  return i
 def node(n):
  doc['nodes'][0]['children'].append(len(doc['nodes']))
  doc['nodes'].append(n)
 for part in pieces:
  if not pieces[part]:continue
  P=[];N=[];C=[];Uv=[];Uv2=[];I=[]
  for f,n,c in pieces[part]:
   base=len(P);P.extend(f);N.extend([n]*len(f));C.extend([rgba(c)]*len(f))
   r,g,b=bytes.fromhex(c)
   Uv.extend([(r/255,g/255)]*len(f));Uv2.extend([(b/255,float(c==glow))]*len(f))
   for j in range(1,len(f)-1):I.extend([base,base+j,base+j+1])
  pivot=pin(mag) if part=='Magazine' else np.zeros(3)
  points=convert(P)-pivot
  normals=V(N)[:,[2,1,0]]*[1,-1,1]
  attrs=dict(POSITION=buf(points,'<f4','VEC3',True),NORMAL=buf(normals,'<f4','VEC3'),COLOR_0=buf(V(C),'<f4','VEC3'),TEXCOORD_0=buf(V(Uv),'<f4','VEC2'),TEXCOORD_1=buf(V(Uv2),'<f4','VEC2'))
  node(dict(name=part,mesh=len(doc['meshes']),translation=pivot.tolist()))
  doc['meshes'].append({'name':part,'primitives':[dict(attributes=attrs,indices=buf(V(I),'<u4','SCALAR'),material=0)]})
 for name,t in sockets.items():node(dict(name=name,translation=list(t)))
 doc['buffers']=[{'byteLength':len(raw)}]
 meta=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode()
 meta+=b' '*(-len(meta)%4)
 dst=(ROOT/'hero' if accessories else OUT)/(key+'.glb')
 dst.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(meta)+len(raw),len(meta),0x4E4F534A)+meta+struct.pack('<I4s',len(raw),b'BIN\x00')+raw)
 if accessories:return
 info[key]=dict(name=label,kind=kind,series=style,feed=feed,length=round((hi-lo)*scale,4))
def read(name):return json.loads((ROOT/'data'/(name+'.json')).read_text('utf-8-sig'))
families=['pistol','smg','shotgun','rifle','sniper','lmg','rpg']
library=[(e['key'],e['name'],e['key'],'base') for e in read('rules')['guns'] if e['key'] in families]
library+=[(e['id'],e['name'],e['template'],e['attrs']['series']) for e in read('content')['weapons'] if e['template'] in families]
import sys
only_agents='--agents-only' in sys.argv
info=read('weapon_models') if only_agents else {}
for key,label,kind,style in ([] if only_agents else library):
 family=families.index(kind)
 st=list(styles).index(style)
 body,second,accent,glow,top=styles[style]
 feed=['grip','mag','shell','mag','mag','belt','rocket'][family]
 if key in ('pine_marten','forge_bell','moss_bear'):feed='drum'
 if key in ('night_array','null_star','iron_kite','fuse_box'):feed='rear'
 pieces={}
 group('Body')
 try:save(key,label,[pistol,smg,scatter,longgun,longgun,longgun,rocket][family]())
 except:print(key);raise
WHITE='fffaff'
finishes={
 'sparrow':('base','ffbc28','223051','ff6654','fff690','fff3b5','mag'),
 'flare':('foundry','b92632','472438','ff7633','fff180','e95225','shell'),
 'rue':('forest','e5efe5','18625e','17a289','88ffdf','8bc9bc','grip'),
 'ratchet':('foundry','d06c1b','285167','ffc244','4ff4fc','9cc6cf','drum'),
 'polaris':('coast','313c62','465584','f2bd69','c6bfff','fff6dd','mag'),
 'echo':('prism','25bede','473881','b793fc','92ffff','bdc5fe','mag')}
for row in read('operatives'):
 id=row['id'];key='fa_'+id
 style,body,second,accent,glow,top,feed=finishes[id]
 kind=row['weapon']['template'];family=0 if kind=='instrument' else families.index(kind)
 if kind=='instrument':feed='rotor'
 st=list(styles).index(style)
 pieces={};group('Body')
 save(key,row['weapon']['name'],assigned(key))
(ROOT/'data/weapon_models.json').write_text(json.dumps(info,ensure_ascii=False,indent=1),'utf8')
print(len(info),'independent models',sum(f.stat().st_size for f in OUT.glob('*.glb')),'bytes')

if only_agents:sys.exit(0)
# Shared modular accessories. One GLB contains independent local meshes,
# so every gun can reuse them without creating a GLB for each combination.
pieces={}; kind='rifle';st=0
body,second,accent,glow,top='44708b','293c51','f5b460','77f5ff','93a6b7'
def finish(x,r):
 tube(x-2,x,0,r,metal)
 tube(x-.1,x+.07,0,r*.68,black)
for part,l,r in [('suppressor',41,7),('brake',18,8),('compensator',19,7),('blastcone',22,10),('shroud',26,8)]:
 group(part)
 tube(-2,4,0,6.4,ink)
 tube(1,3,0,6.8,accent)
 if part=='suppressor':
  tube(3,l-1,0,r,dark)
  for i in range(4): tube(5+i*2,6+i*2,0,7.3,metal)
  pair(19,-2,13,2,7.1,body)
  tube(l-5,l-4,0,r+.2,accent)
 elif part=='brake':
  box(3,-7,l-4,14,14,metal)
  for i in range(3):slash(4+i*4,4,1,-8,2.7,7.1,black)
 elif part=='shroud':
  tube(3,l,0,r,dark)
  for i in range(4):tube(4+i*5,6+i*5,0,r+.45,steel)
 elif part=='blastcone':
  tube(2,l,0,5,gun,r)
  tube(l-5,l-2,0,r-.9,accent,r)
 else:
  tube(2,l,0,r,gun)
  for i in range(3):
   box(5+i*4,-7,2,5,10,black)
   pair(5+i*4,-2,2,2,7.1,accent)
 finish(l,r)
for n,length,mode in [('drum',39,'drum'),('fastmag',32,'straight'),('boxmag',30,'belt'),('shortmag',15,'straight')]:
 magazine(0,0,length,mode)
 pieces[n]=pieces.pop('Magazine')
 group(n)
 if n=='drum':
  for x in [-1,1]:disk(0,20,3,1,glow,x*10.6)
 elif n=='fastmag':
  box(-9,28,20,8,14,body)
  pair(-5,29,12,3,7.3,accent)
  for x in [-9,8]:box(x,33,3,11,5,ink)
  box(-9,42,20,3,5,metal)
 elif n=='shortmag':
  box(-10,12,23,5,13,accent)
  pair(-5,13,13,1.6,6.5,gun)
group('mag')
box(-9,-1,18,8,13,gun)
box(-11,5,22,4,14,black)
pair(-6,1,12,2,6.6,glow)
group('power')
for i in [-1,1]:
 box(-11,-6,22,13,4,black,i*8)
 box(-9,-5,18,11,3,body,i*9.4)
 for j in range(3):box(-7+j*5,-2,3,6,.6,glow,i*11)
group('grip')
box(-10,-4,20,8,14,metal)
plate([(-6,1),(7,1),(3,26),(5,29),(-11,29),(-9,24)],11,gun)
for j in range(4):pair(-5-j,7+j*4,9,2,5.7,black)
pair(-8,25,11,2,5.65,accent)
group('bipod')
box(-7,-4,14,8,14,gun)
for i in [-1,1]:
 cyl((0,0,0),(8,24,11*i),2.9,dark)
 cyl((8,24,11*i),(15,43,19*i),2,steel)
 cyl((7,21,10*i),(8.5,25,11.4*i),3.1,accent)
 box(11,42,10,5,8,black,19*i)
disk(0,0,5,19,black);disk(0,0,2,20,metal)
group('stock')
box(-27,-10,7,36,15,gun)
box(-29,-9,4,35,16,ink)
for i in [-1,1]:
 box(-22,-4,31,5,4,metal,i*4)
 box(-22,7,31,4,4,gun,i*4)
plate([(-24,-12),(-3,-12),(4,-8),(-2,-4),(-23,-4)],14,body)
pair(-19,-10,12,2,7.2,accent)
group('pad')
box(-8,-12,13,34,15,metal)
box(-11,-11,7,33,17,black)
for i in range(6):pair(-9,-7+4.5*i,6,2,8.7,body)
group('laser')
for i in [-1,1]:
 box(-14,-3,25,9,5,gun,i*7)
 tube(-13,11,0,4.7,ink,z=i*10)
 tube(-4,7,0,5.1,body,z=i*10)
 tube(7,11,0,5.2,accent,z=i*10)
 tube(11,12,0,3,glow,z=i*10)
for n in ['regulator','cooler','coil']:
 group(n)
 for i in [-1,1]:
  box(-12,-7,26,14,5,gun,i*7)
  box(-10,-5,22,10,3,black,i*9)
  if n=='regulator':
   disk(-3,0,6,5,metal,i*11)
   disk(-3,0,4,5.3,body,i*11.2)
   box(-4,-4,2,5,1,accent,i*14)
   box(6,-3,3,6,1,glow,i*11)
  elif n=='cooler':
   for j in range(6):box(-11+4*j,-7,2,15,5,steel,i*11)
  else:
   tube(-10,12,0,4,body,z=i*10)
   for j in range(5):tube(-9+4*j,-7+4*j,0,5,glow,z=i*10)
for key,l,r in [('2x',43,7),('4x',60,8),('8x',84,11),('field',48,8)]:
 group('opt_'+key)
 box(-14,-2,31,6,10,gun)
 scope(-l*.46,-11,l,r)
 if key=='field':
  box(-12,-20,27,7,14,body)
  pair(-8,-18,20,3,7.25,glow)
group('opt_red')
box(-10,-3,20,6,11,gun)
box(-6,-9,12,7,8,black)
tube(-9,8,-10,6,metal)
tube(4,7,-10,6.4,'ea6554');tube(8,9,-10,4,'ff5366')
group('opt_reflex')
box(-14,-4,28,7,13,gun)
box(-11,-9,14,6,10,black)
box(2,-19,5,17,15,body)
box(1.7,-17,5.6,10,11,glow)
pair(-10,-7,8,2,5.3,accent)
for key in ['thermal','rangefinder']:
 group('opt_'+key)
 box(-16,-4,33,8,12,metal)
 if key=='thermal':
  box(-22,-19,43,17,17,gun)
  tube(-29,-21,-11,7,black)
  tube(20,28,-11,9,body)
  tube(28,29,-11,7,'ff623c')
  for i in range(4):pair(-15+i*5,-16,3,10,8.6,metal)
  pair(9,-14,8,4,8.6,glow)
 else:
  box(-13,-18,26,16,18,black)
  for i in [-1,1]:
   tube(-18,19,-11,6,body,z=i*6)
   tube(16,19,-11,6.5,metal,z=i*6)
   tube(19,20,-11,4.5,glow,z=i*6)
  box(-9,-22,16,6,12,gun)
pieces.pop('Body',None)
save('parts54','模块化配件',(0,1,0,0,0,(0,0),(0,0),(0,0)),True)
print('accessories',len(pieces),list(pieces))

