"""Render workshop modules and supply icons into Godot atlases."""
from pathlib import Path
from math import sin,cos,pi
dest=Path(__file__).resolve().parents[1]/'sprites/city'
ink='1b2b40';steel='526a83';light='dfeef1';white='f8fcff';mint='56ffda';blue='3691bc';red='dc5452';gold='ffb547';wood='bb7952';leaf='4fb883'
def tone(c,k):return ''.join('%02x'%min(255,int(int(c[i:i+2],16)*k)) for i in (0,2,4))
def pt(x,y,z):return cx+x-y,cy+(x+y)*.5-z
def xy(ps):return ' '.join('%.1f,%.1f'%pt(*v) for v in ps)
def face(ps,c,w=1.65,s=ink):add(f'<polygon points="{xy(ps)}" fill="#{c}" stroke="#{s}" stroke-width="{w}"/>')
def line(ps,c=ink,w=2):add(f'<polyline points="{xy(ps)}" fill="none" stroke="#{c}" stroke-width="{w}"/>')
def disc(x,y,z,r,c,w=1.6):
 a,b=pt(x,y,z);add(f'<ellipse cx="{a:g}" cy="{b:g}" rx="{r:g}" ry="{r*.5:g}" fill="#{c}" stroke="#{ink}" stroke-width="{w}"/>')
def box(x,y,z,a,b,h,c,t=None,w=1.65):
 X=x+a;Y=y+b;Z=z+h
 face([(x,Y,z),(X,Y,z),(X,Y,Z),(x,Y,Z)],tone(c,.84),w)
 face([(X,Y,z),(X,y,z),(X,y,Z),(X,Y,Z)],tone(c,.62),w)
 face([(x,y,Z),(X,y,Z),(X,Y,Z),(x,Y,Z)],t or c,w)
def cyl(x,y,z,r,h,c):
 a,b=pt(x,y,z)
 disc(x,y,z,r,tone(c,.63));add(f'<path d="M{a-r},{b} v-{h} h{2*r} v{h}" fill="#{tone(c,.63)}" stroke="#{ink}" stroke-width="2"/>')
 add(f'<path d="M{a-r*.6},{b+r*.29} v-{h}" stroke="#{c}" stroke-width="{r*.27}" stroke-linecap="butt"/>')
 disc(x,y,z+h,r,c)
def tube(ps,c,w):line(ps,ink,w+3);line(ps,c,w)
def plant(x,y,z=0):
 cyl(x,y,z,11,14,light)
 for i in range(7):
  a=i*2.4;u=x+15*sin(a);v=y+15*cos(a)
  face([(x,y,z+11),(u-6,v,z+22),(u,v,z+32+i%3*5),(u+5,v,z+24)],leaf if i%2 else '377d64',1)
def screen(x,y,z,c=mint):
 box(x,y,z,5,12,9,steel)
 box(x-2,y-7,z+6,5,25,17,ink)
 line([(x+3,y-4,z+15),(x+3,y+14,z+15)],c,9)
 line([(x+3,y,z+16),(x+3,y+12,z+16)],ink,1.5)
def cross(x,y,z,c):
 line([(x-11,y,z),(x+11,y,z)],c,7);line([(x,y,z-12),(x,y,z+12)],c,8)
def atlas(name,n,w,h,baseline,draw):
 global cx,cy,add
 data=[];add=data.append
 add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{4*w}" height="{(n+3)//4*h}" stroke-linejoin="round" stroke-linecap="round">')
 for i in range(n):
  cx=i%4*w+w//2;cy=i//4*h+baseline
  draw(i)
 add('</svg>')
 (dest/(name+'55.svg')).write_text('\n'.join(data),'utf8')
def device(i):
 if i in (0,1,4,6,9,23):return
 c={2:gold,3:blue,5:leaf,7:blue,8:red,10:gold,11:gold,12:blue,13:red,14:'a877d1',15:mint,16:wood,17:gold,18:blue,19:leaf,20:red,21:'b782d8',22:'b6c2a1'}[i]
 box(-66,-66,-6,132,132,10,ink,steel,3)
 box(-60,-60,4,120,120,7,steel,'78899b',3)
 for x in (-54,54):
  for y in (-54,54):cyl(x,y,11,7,5,ink);disc(x,y,17,3,white,0)
 if i in (2,5,8,22):
  cyl(0,0,11,61,18,steel);cyl(0,0,29,52,9,ink);cyl(0,0,38,46,15,c)
  for j in (-51,35):
   box(-31,j,32,62,16,37,steel,c)
   for k in range(4):line([(-25+12*k,j+16,41),(-21+12*k,j+16,61)],ink,5)
  if i==8:box(-33,-32,50,9,64,40,steel);box(-26,-10,50,20,20,23,red)
  if i==5:cyl(0,0,51,33,18,steel)
  if i==22:box(-33,-24,52,60,48,29,c)
  cyl(0,0,54,24,26,ink)
 elif i in (7,10,13):
  cyl(0,0,11,44,25,steel);cyl(0,0,36,35,10,c);cyl(0,0,46,16,105,light)
  for h in [48,89,129]:cyl(0,0,h,17,9,steel)
  if i==10:
   for j in (-35,35):
    tube([(0,0,130),(0,j,158)],steel,8);box(-12,j-18,132,24,36,21,steel)
    box(12,j-17,134,3,32,16,'fff2b3')
  if i==7:
   cyl(0,0,147,53,11,steel);cyl(0,0,158,50,6,'244b65')
   for r in (17,34,48):disc(0,0,165,r,'234254',1)
  if i==13:box(-15,-17,135,30,35,24,red,white)
 elif i==12:
  box(-36,-32,11,72,64,32,steel)
  for x in range(-60,60,20):
   for y in range(-60,60,30):
    def P(a,b):return a,b,62-b*.58
    face([P(x,y),P(x+20,y),P(x+20,y+30),P(x,y+30)],'285689',2,light)
    for k in (5,10,15):line([P(x+k,y),P(x+k,y+29)],'628ce9',1)
 elif i in (11,17):
  box(-47,-42,11,94,84,60,steel,c);box(-46,41,18,91,4,46,c)
  for x in range(-38,12,7):line([(x,47,24),(x,47,57)],ink,4)
  for y in range(-35,35,10):line([(47,y,26),(47,y,50)],ink,4)
  cyl(0,0,71,39,5,ink)
  for y in [-30,24]:
   cyl(-34,y,72,10,23,steel);cyl(-34,y,95,13,6,ink)
  if i==17:tube([(36,24,76),(36,24,115),(-30,24,115),(-30,24,75)],gold,9)
  box(19,46,32,21,3,26,ink)
  if i==17:
   for j in (-28,28):
    box(47,j-8,13,8,16,51,steel)
    line([(55,j,21),(55,j,54)],mint,5)
   box(-42,-44,78,10,84,33,steel)
   for j in (-31,-15,1,17):line([(-31,j,85),(-31,j,104)],mint,6)
 elif i in (14,15,21):
  cyl(0,0,11,60,22,steel);cyl(0,0,33,55,7,c);cyl(0,0,40,42,72,tone(c,.76))
  for x in (-14,5):line([(x,28,40),(x,28,110)],light,3)
  for x,y in ((32,-32),(-32,32),(32,32),(-32,-32)):box(x-5,y-5,38,10,10,76,steel)
  cyl(0,0,112,55,13,steel);cyl(0,0,125,43,8,c)
  if i==21:
   tube([(0,0,130),(0,0,160),(48,0,160),(48,0,89)],gold,7)
   cyl(48,0,12,19,77,blue)
  elif i==14:
   for x in (-17,17):tube([(x,0,129),(x,0,157)],ink,5)
  else:cyl(0,0,132,20,6,light)
 else:
  box(-49,-45,11,98,90,45,steel)
  for x in (-46,1):
   box(x,45,12,44,4,42,c)
   for j in (24,42):line([(x+12,49,j),(x+32,49,j)],ink,4)
  box(-52,-48,56,104,96,8,steel,wood if i==16 else light)
  box(-52,-48,64,12,96,67,steel,c)
  for j in range(4):line([(-39,-42,73+14*j),(-39,42,73+14*j)],ink,3)
  if i==16:
   for y in (-23,3,25):
    tube([(-36,y,86),(-36,y,114)],gold,6);tube([(-36,y-8,115),(-36,y+9,115)],light,7)
   box(14,20,65,27,17,11,red);box(10,-36,65,25,25,4,steel)
  elif i==20:
   box(-37,-23,73,6,46,49,white)
   line([(-30,0,80),(-30,0,115)],red,11);line([(-30,-17,98),(-30,17,98)],red,10)
   box(-26,6,64,73,31,9,blue,white)
   screen(6,-21,64)
  elif i==19:
   for x in (3,28):
    for y in (-23,20):plant(x,y,64)
  elif i==18:
   for y in (-31,31):tube([(-24,y,66),(-24,y,125),(28,y,125),(28,y,66)],steel,6)
   tube([(5,-31,125),(5,31,125)],ink,6);box(-4,-8,101,17,16,23,c);box(-12,-12,64,28,25,8,blue)
  else:
   screen(-24,19,64)
   for y in (-26,0,26):cyl(26,y,65,11,22,mint);cyl(26,y,87,9,5,steel)
atlas('devices',24,320,320,228,device)
def supply(i):
 if i==0:
  box(-25,-15,0,50,30,27,'899951',gold)
  for x in (-17,-5,7,19):cyl(x,0,27,5,14,gold);cyl(x,0,41,3,6,wood)
  line([(-18,15,15),(15,15,15)],ink,6)
 if i==1:
  for j in (0,10,20):
   for y in (-17,1):box(-26,y,j,52,16,9,wood,'efb97b')
  for x in (-12,13):tube([(x,-18,30),(x,18,30),(x,18,0)],steel,4)
 if i==2:
  cyl(0,0,0,25,7,steel);cyl(0,0,7,23,31,'eb7136');cyl(0,0,38,25,4,light);disc(0,0,43,14,steel);disc(4,0,44,7,white)
  line([(-13,11,18),(3,15,22),(14,11,29)],gold,5)
 if i==3:
  box(-24,-14,0,48,28,34,red);tube([(-9,0,34),(-9,0,43),(9,0,43),(9,0,34)],steel,4);cross(0,14,17,white)
atlas('supplies',4,96,96,68,supply)
