"""Blender --background --python tools/camp3d/moving_levels.py -- motion|rotors OUT
Both sheets follow the same layout. Each bake also exports all six tiers of
local muzzle positions, directly from the exit geometry in heads.py.
"""
from pathlib import Path
import runpy

def bake(lib,atlas):
 assert atlas in ('motion','rotors')
 b=lib['b'];scene=lib['scene'];out=lib['out'];pi=lib['pi'];assembly=lib['assembly']
 # Keep the templates editable but hidden. All 32 linked views reuse a single evaluated mesh.
 for ob in list(scene.objects):
  if ob.type=='MESH':ob.hide_render=True;ob.hide_viewport=True
 span=4.52
 anchor=.60
 place=lib['layout'](24,24,168,168,span)
 sheet_start=0 if atlas=='motion' else 3
 lines=['extends RefCounted','# Exported by tools/camp3d/moving_levels.py. +X points downrange, +Z is above pivot.',
  'const SPAN:='+str(span),'const ANCHOR:='+str(anchor),'const BLADES:='+str(assembly['wind_blades']),'const OUTLETS:={']
 all_heads={}
 for level in range(6):
  shown=sheet_start<=level<sheet_start+3
  if shown:
   coll=b.data.collections.new('Rotors %d'%level)
   scene.collection.children.link(coll)
   lib['finish'].__globals__['collection']=coll
  for row,k in enumerate(assembly['heads']):
   tips=assembly['head'](k,level)
   if tips:
    vectors=['Vector3('+','.join(str(round(v,5)) for v in coord)+')' for coord in tips]
    all_heads.setdefault(k,[]).append('['+', '.join(vectors)+']')
   if not shown:
    for key in ('verts','faces','colors'):lib[key].clear()
    continue
   title=lib['specs'][k][1]+' • Lv.%d'%level
   hardware=lib['finish'](title,bevel=.01)
   graph=b.context.evaluated_depsgraph_get()
   data=b.data.meshes.new_from_object(hardware.evaluated_get(graph))
   hardware.hide_render=True
   hardware.hide_viewport=True
   for j in range(32):
    ob=b.data.objects.new(title+' %02d'%j,data)
    coll.objects.link(ob)
    ob.location=place((level-sheet_start)*192+row*32+j,anchor)
    if k==13:ob.rotation_euler.y=j*pi*2/(32*assembly['wind_blades'][level])
    else:ob.rotation_euler.z=pi/4-j*pi/16
 for k,levels in all_heads.items():
  assert len(levels)==6
  lines.append('\t%d:[\n\t\t'%k+',\n\t\t'.join(levels)+'\n\t],')
 lines.append('}')
 (out/'ports.gd').write_text('\n'.join(lines)+'\n','utf8')
 scene.cycles.samples=9
 scene.cycles.max_bounces=1
 b.ops.wm.save_as_mainfile(filepath=str(out/(atlas+'.blend')),compress=True)
 lib['render'](atlas)

if __name__=='__main__':
 lib=runpy.run_path(str(Path(__file__).with_name('build.py')))
 bake(lib,lib['mode'])

