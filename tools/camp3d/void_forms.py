"""Blender --background --python tools/camp3d/void_forms.py -- levels OUT
Set mode to levels or void3 / void4 / void5. Use exactly the same bases, pivots and orthographic lens as build.py.
Bake the base upgrades first. Each void atlas combines the same upgrade parts with four phases.
"""
import runpy
from pathlib import Path
lib=runpy.run_path(str(Path(__file__).with_name("build.py")))
globals().update({k:v for k,v in lib.items() if not k.startswith('__')})
for group in parts.values():
 for ob in group:ob.hide_render=True
place=layout(12,10 if mode=="levels" else 8,288,336,3.95)
purple='8739d6';cyan='+26f4eb';lilac='+d270ff';shell='372866'
def crystal(x,y,z,h,r=.1,dx=0,dy=0):
 base=V((x,y,z));tip=base+V((dx,dy,h))
 u,v,_=frame(tip-base)
 pts=[base+(cos(j*pi/3)*u+sin(j*pi/3)*v)*r*.66 for j in range(6)]
 pts+=[base.lerp(tip,.62)+(cos(j*pi/3)*u+sin(j*pi/3)*v)*r for j in range(6)]
 pts.append(tip)
 for j in range(6):
  a=(j+1)%6
  mesh(pts,[(j,a,a+6,j+6)],(shell,purple,'522aa7','286db4','44278a',purple)[j])
  mesh(pts,[(j+6,a+6,12)],('8444d7','ac70ff',lilac,'48dfe9','6838e5','479fdb')[j])
 tube(pts[3],pts[9],r*.105,cyan,5)
def growth(x,y,z,h,dx=0,dy=0):
 crystal(x,y,z,h,h*.215,dx,dy)
 if phase>2:
  for sign in [-1,1]:crystal(x+sign*h*.12,y-.04,z,h*.61,h*.14,sign*h*.31+dx*.56,dy*.6-.08)
def arc(x,y,z,r,offset=0):
 for j in range(12):
  a=pi*j/6+offset
  def pt(k):return (x+r*cos(k),y+r*sin(k),z)
  tube(pt(a),pt(a+.405),.023 if r<.6 else .033,cyan if j%3 else lilac,6)
  if j%3==0:crystal(*pt(a),.138,.043)
def veins(w,d,z):
 # Broken facets across the two exposed faces
 for x,y,tx,ty in [(0,-d,w,0),(w,0,0,d)]:
  pts=[(x+tx*t,y+ty*t,z+h) for t,h in [(-.94,0),(-.61,.035),(-.47,-.05),(-.16,.034),(.09,-.036),(.42,.027),(.65,-.028),(.94,0)]]
  pipe(*pts,r=.024,c=cyan if phase<3 else lilac)
def pair(x,y,z,h):
 for s in (-1,1):growth(s*x,y,z,h,s*.15,.025)
def mutate(k,n):
 if k in [0,23]:
  veins(1.195,1.252,1.441)
  if n>=2:pair(.87,-.766,2.359 if k==0 else 1.779,.29+n*.091)
  if n>=3:
   pair(.9,-.94,.19,.78)
   for y in (-.67,.69):growth(1.025,y,.2,.94,.18,.02)
  if n==4:
   if k==0:
    arc(0,.026,3.173,.692)
    for i in (-1,1):crystal(.54*i,-.12,2.83,.491,.102,.11*i)
   else:
    for j in range(4):growth(.67,.56-.33*j,1.7,.83-.125*j,.19,.04)
    for z in [.58,.79,1.]:box(0,-.958,z,1.31,.032,.032,cyan)
 elif k in [1,9]:
  h=({3:2.219,4:2.287,5:2.762}[level] if k==9 else {3:1.243,4:1.522,5:1.642}[level])
  pipe(*[(x,-.566,h*.52+sin(x*8)*.1) for x in [-1,-.7,-.41,-.28,.15,.34,.59,.89]],c=cyan)
  if n>=2:pair(.963,-.054,h,.219+.045*n)
  if n>=3:
   for j in range(5):crystal((j-2)*.33,-.08,h,.28+.16*(j%2),.105,.11,-.09)
  if n==4:
   for i in [-1,1]:
    pipe((i*.98,-.33,.32),(i*.68,-.32,h*.53),(i*.45,-.32,h*.47),(0,-.324,h*.93),r=.036,c=lilac)
   growth(0,-.492,h*.61,h*.39+.42,0,-.14)
 elif k==6:
  veins(.97,.88,.19)
  for i in range(5):
   for j in range(4):
    if (i+j*3)%4<n:crystal((i-2)*.352,(j-1.5)*.385,.814,.838+.119*n,.147,.05,0)
 elif k in (2,5,8,22):
  ring(0,0,.523,.79,.034,cyan,12)
  if n>=2:
   for j in range(4):
    a=pi/4+j*pi/2
    crystal(.966*cos(a),.966*sin(a),.438,.273+n*.105,.151,.221*cos(a),.221*sin(a))
  if n>=3:
   count={2:6,5:5,8:8,22:4}[k]
   for j in range(count):
    a=2*pi*j/count
    crystal(.879*cos(a),.879*sin(a),.371,.412+.118*(j%2),.138,.327*cos(a),.327*sin(a))
  if n==4:arc(0,0,.857,1.199,k*.12)
 elif k in [4,10,13]:
  ring(0,0,.39,{4:.716,10:.298,13:.235}[k],.029,cyan,12)
  if n>=2:
   pair({4:.49,10:.27,13:.29}[k],-.28,.21,.24+.082*n)
   for j in range(n+1):
    z=.97+j*.33
    ring(0,0,z,({4:.81-.19*z,10:.125,13:.188}[k]),.026,lilac if j%2 else cyan,12)
  if n>=3:
   if k==4:pair(.36,-.18,2.64,.63)
   if k==10:pair(.88,-.079,3.147,.361)
   if k==13:growth(.13,.35,2.77,.52,.21,.1)
  if n==4:arc(0,0,{4:3.08,10:2.32,13:1.77}[k],.64 if k==4 else .47)
 elif k==7:
  veins(.83,.724,.87)
  if n>=2:pair(.676,-.47,.92,.33+.057*n)
  if n>=3:arc(0,0,1.28,.621)
  if n==4:arc(0,0,1.5,.49,.2)
 elif k==11:
  ring(-.24,0,1.669,.55,.029,cyan)
  if n>=2:
   for y in [-.35,.39]:ring(.69,y,1.,.286,.033,lilac)
   growth(-.77,-.56,1.34,.48,-.1)
  if n>=3:pair(.71,-.68,.21,.59)
  if n==4:
   for y in [-.35,.39]:crystal(.741,y,2.514 if level!=4 else 1.933,.419,.116,.073)
   arc(-.24,0,1.63,.54)
 elif k==12:
  for i in range(n):
   x=(i-1.5)*.35
   for y,z,angle,length in {3:[(.063,1.363,.575,1.882)],4:[(-.499,1.117,.594,1.173),(.481,1.954,.594,1.173)],5:[(-.612,.984,.475,.859),(.119,1.577,.475,.859),(.771,2.211,.475,.859)]}[level]:
    pipe(*[(x+sin(j*3+i)*.076,y+cos(angle)*j*length/8-.058,z+.093+j*length/8*sin(angle)) for j in range(-4,5)],c=cyan if i%2==0 else lilac)
  if n>=2:pair(.976,-.678,.837,.433)
  if n>=3:pair(.923,.691,{3:1.414,4:2.191,5:2.354}[level],.488)
  if n==4:
   for j in range(5):crystal((j-2)*.32,.747,{3:1.918,4:2.223,5:2.401}[level],.405-.061*abs(j-2),.116,0,.08)
 elif k in [14,15,17]:
  if k==17:veins(.94,.802,.865)
  else:ring(0,0,.384,.906,.041,cyan,16)
  if n>=2:
   for j in range(4 if k==14 else 3):
    a=j*pi/(2 if k==14 else 1.5)+.36
    growth(.741*cos(a),.741*sin(a),.239,.24+n*.13,.238*cos(a),.238*sin(a))
  if n>=3:
   if k==14:arc(0,0,2.17,.66)
   elif k==15:
    for x,y in [(-.38,-.335),(.391,-.314),(.014,.379)]:crystal(x,y,{3:2.281,4:2.763,5:2.767}[level],.585,.171)
   else:pair(.577,-.388,2.162,.62)
  if n==4:arc(0,0,{14:2.44,15:2.36,17:2.37}[k],.9)
 elif k==21:
  veins(.776,.832,.753)
  if n>=2:pair(.688,.557,2.418,.511)
  if n>=3:pair(.716,-.694,.66,.74)
  if n==4:
   arc(0,-.12,1.277,.558)
   box(0,.598,1.7,.56,.045,.17,cyan);box(0,.596,1.7,.17,.045,.56,cyan)
 else:
  veins(1.143,.891,1.024)
  if n>=2:growth(-.803,-.546,1.071,.215+.115*n,-.139)
  if n>=3:
   growth(.886,-.646,.19,.832,.13,-.157)
   growth(-.894,-.68,.19,.691,-.11,-.13)
  if n==4:
   if k in [3,18]:
    pair(.742,.236,2.686 if level>=4 else 2.397,.465)
    arc(0,.06,1.406,.59 if k==18 else .435)
   elif k==16:
    for i in range(7):crystal(-.7+.124*i,-.296,1.51,.268,.057)
    pair(.811,.556,2.666,.422)
   elif k==19:
    for j in range(5):crystal(-.418+cos(j*2.39)*.192,.149+sin(j*2.39)*.19,2.4,.426,.126,cos(j*2.39)*.179)
    arc(.495,.293,1.88,.362)
   elif k==20:
    growth(-.563,.517,2.116,.54)
    arc(.541,.31,2.211,.42)
palettes=[{}, {G:'435478',I:'242649'}, {G:'454079',I:'222345',M:'7865af',D:'180e31',S:'94a9dc'}, {G:'493774',M:'7662ab',S:'7475b4',I:'281949',D:'130e2a',W:'9fbee0'}, {G:'38245b',M:'58349c',S:'624194',W:'7562ac',I:'211338',D:'180e2c',A:'008bbc',T:'095f85',B:'45309a',Y:'e59756',O:'bc4773',R:'bb3984',L:'14899b'}]
upgrade=runpy.run_path(str(Path(__file__).with_name('upgrade_parts.py')))
upgrade['bind'](lib)
# Generate placement data for visual occlusion, highlights and card framing.
max_heights=[[0.0]*24 for _ in range(5)]
for row in range(5 if mode=='levels' else 4):
 phase=0 if mode=='levels' else row+1
 level=row+1 if not phase else int(mode[-1])
 coll=b.data.collections.new('Lv.%d '%level+['普通','轻度','中度','高度','完全'][phase])
 scene.collection.children.link(coll)
 lib['finish'].__globals__['collection']=coll
 for k in range(24):
  module(k,level)
  ob=finish(specs[k][1]+'_L%d_V%d'%(level,phase),bevel=.015)
  stretch=stretches.get(k,(1.,1.,1.))
  for vertex in ob.data.vertices:
   for axis in range(3):vertex.co[axis]*=stretch[axis]
  ob.location=place(row*24+k,277/336)
  upgrade['enhance'](k,level)
  kit=finish(ob.name+' • Hardware',ob,.009)
  kit.scale=stretches.get(k,(1.,1.,1.))
  for item in [ob,kit]:
   for slot in item.material_slots:
    c=slot.material.name
    if c in palettes[phase]:slot.material=mat(palettes[phase][c])
  if phase:
   mutate(k,phase)
   detail=finish(ob.name+' • Shards',ob,0)
   detail.scale=stretches.get(k,(1.,1.,1.))
  # Report projection errors before rendering. Keep at least 3px around the tile.
  for obj in [ob]+list(ob.children):
   pts=[(v.co.x*obj.scale.x,v.co.y*obj.scale.y,v.co.z*obj.scale.z) for v in obj.data.vertices]
   if not phase:max_heights[row][k]=max(max_heights[row][k],round(max(p[2] for p in pts),3))
   bounds=[max(abs(.70710678*(x+y)) for x,y,z in pts),max(.8660254*z-.35355339*(x-y) for x,y,z in pts),max(.35355339*(x-y)-.8660254*z for x,y,z in pts)]
   if any(a>bnd for a,bnd in zip(bounds,[1.928,3.754,.761])):
    print('OUTSIDE',obj.name,[round(v,3) for v in bounds],flush=True)
  if k in mount:
   assembly['head'](k,level)
   moving=finish(specs[k][1]+' • Rotor Lv.%d'%level,ob,.01)
   moving.location=mount[k]
   moving.hide_render=True
   moving.hide_viewport=False
   if k!=13:moving.rotation_euler.z=pi/4
   if not phase:max_heights[row][k]=max(max_heights[row][k],round(max(v.co.z for v in moving.data.vertices)+mount[k][2],3))
if mode=='levels':
 def vector(p):return 'Vector4('+','.join(str(round(v,5)) for v in p)+')'
 def table(data):return '[\n'+''.join('\t['+', '.join(map(vector,row))+'],\n' for row in data)+']'
 lamps=[[(.8*x,.8*(y-.274),z-.093,w*.746) for x,y,z,w,h in row] for row in upgrade['lights']]
 (out/'fixtures.gd').write_text('extends RefCounted\n# Exported by tools/camp3d/void_forms.py\nconst LAMPS:='+table(lamps)+'\nconst FANS:='+table(upgrade['fans'])+'\nconst HEIGHTS:=[\n'+''.join('\t'+str(row)+',\n' for row in max_heights)+']\n','utf8')
scene.cycles.samples=7
scene.cycles.max_bounces=1
for group in parts.values():
 for ob in group:ob.hide_viewport=True
b.ops.wm.save_as_mainfile(filepath=str(out/(mode+'.blend')),compress=True)
render(mode)
