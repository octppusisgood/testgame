"""Regenerate six original street roles from the shared comic character primitives."""
from pathlib import Path
source=Path(__file__).with_name("sculpt.py").read_text("utf8")
exec(source[:source.index("# Material groups")])
face_code=source[source.index("group('head')"):source.index("# Scalp")]
out={}
white='f5f8ff'
for role,(body,trim,trouser,hair,skin) in enumerate([
 ('d9eff1','17858b','354663','582b46','ffd6c3'),
 ('294674','fdbe32','1a243b','1b1929','e6a983'),
 ('ff691c','ffe037','12566b','f1b253','f1ac77'),
 ('587244','b67b44','463934','6d3922','ca8f6b'),
 ('89915b','4b503a','66734e','3e292a','ffc6a7'),
 ('242e43','33d8ef','1b2131','213356','e6af92')]):
 parts={}
 soldier=role>=4
 slim=role in (0,2)
 exec(face_code.replace('ffdfc5',skin).replace('484077',['962c43','326677','3a897d','77412d','724340','29516d'][role]))
 ball((0,.052,-.033),(.144,.145,.148),hair,2)
 for i in (-1,1):
  for j in range(4):
   tube([(.02*i,.16,.015),(.13*i,.092,.06-j*.041),(.134*i,-.01,.047-j*.045),(.105*i,-(.19 if slim else .097)+j*.008,.054-j*.057)],[.015,.036,.029,.002],hair,2,Z,3,8)
  for j in range(3):
   tube([(.03,.164,.026),(.04*i*j,.116,.117),(.05*i*j,.061,.137-j*.01),(.052*i*j-.022,.006+.014*j,.151-j*.014)],[.019,.039,.03,.001],hair,2,X,3,10,.45)
 if role==0:
  ball((0,.142,-.141),(.109,.085,.09),hair,2)
  for i in [-1,1]:
   tube([(i*(.057+.047*cos(t)),-.033+.034*sin(t),.139-.017*cos(t)) for t in np.linspace(0,2*pi,19)],.0035,ink,3,Z)
   tube([(.011*i,-.03,.156),(.0,-.026,.16)],.004,ink,3)
   box((.129*i,.043,.088),(.018,.015,.071),trim)
 elif role<4:
  cap=[ink,'1e3254','ff7024','664331'][role]
  peak=role==3
  loft([(.017,.15,.17),(.05,.166,.171),(.105,.185 if role==1 else .152,.177),(.182,.136,.138),(.207,.01,.01)],cap,0,22,.71)
  band(.056,.17,.18,.019,trim)
  ball((0,.03,.016 if peak else .132),(.25 if peak else .133,.015,.247 if peak else .125),cap if role!=1 else ink)
  box((0,.103,.18),(.053,.066,.011),trim,3)
  if peak:
   loft([(-.18,.025,.03,0,.059),(-.133,.089,.091,0,.029),(-.095,.111,.109,0,.018),(-.08,.109,.115,0,.01)],hair,2,16)
  if role==2:
   for j in range(6):ball((sin(j*3)*.021,.038-j*.048,-.193),(.051,.071,.056),hair,2,12,7)
 else:
  loft([(-.005,.166,.188),(.064,.182,.202),(.146,.161,.164),(.202,.103,.111),(.22,.01,.01)],body,0,24,.78)
  band(.018,.177,.207,.031,ink)
  box((0,.089,.199),(.078,.085,.035),steel,3)
  for i in [-1,1]:
   box((.162*i,-.04,0),(.058,.126,.102),ink)
   box((.192*i,-.033,0),(.01,.05,.052),trim,3)
  if role==5:
   box((0,-.032,.123),(.267,.09,.063),ink)
   for i in (-1,1):box((.065*i,-.025,.159),(.106,.045,.018),trim,4)
   loft([(-.174,.063,.061,0,.035),(-.13,.103,.1,0,.041),(-.076,.129,.14,0,.017)],ink,0,18,.7)
   for j in range(-2,3):box((j*.018,-.098,.157),(.009,.031,.01),steel)
 group('chest')
 w=.16 if slim else .19
 loft([(-.16 if role==0 else -.052,.174,.135),(.1,.146,.116),(.29,w,.137),(.408,w,.112),(.458,.073,.083)],body,0,18,.81)
 band(.486,.069,.073,.149,skin,1)
 band(.45,.092,.102,.073,trim if slim else ink)
 box((0,.204,.13),(.017,.417,.018),ink,3)
 for i in (-1,1):
  box((i*.102,.386,0),(.045,.145,.234),trim if slim else black)
  box((i*.087,.301,.133),(.104,.075,.021),body)
  box((i*.087,.325,.147),(.109,.023,.01),trim)
  if soldier:
   box((0,.225,.132),(.315,.274,.079),black if role==5 else trim)
   for j in (0,1):
    x=i*(.04+j*.08)
    box((x,.151,.185),(.068,.135,.069),body)
    box((x,.194,.219),(.07,.029,.008),ink)
    box((x,.293,.176),(.071,.013,.01),steel)
 if role==0:
  tube([(-.081,.447,.09),(-.081,.269,.157),(.01,.212,.163),(.082,.264,.16),(.077,.449,.094)],.008,black,3,X,3)
  ball((.007,.216,.166),(.031,.031,.012),steel,3)
  box((0,.228,-.166),(.28,.285,.121),trim)
  for sx,sy in [(1,3),(3,1)]:box((0,.235,-.231),(.045*sx,.045*sy,.014),white)
 elif role==1:
  ball((.094,.337,.157),(.031,.043,.012),trim,3)
  box((-.12,.388,.124),(.066,.105,.043),ink)
  box((-.12,.459,.126),(.01,.092,.011),black)
  for j in range(3):box((-.12,.383+j*.013,.148),(.05,.006,.006),steel)
 elif role==2:
  for j in (.124,.19): band(j,.171,.141,.03,trim)
  ball((0,.267,-.17),(.301,.077,.083),red,0,18,9)
  for i in [-1,1]:ball((.15*i,.267,-.17),(.043,.076,.079),white)
 else:
  box((0,.227,-.19),(.307,.335,.158),trim if role==3 else body)
  box((0,.221,-.269),(.24,.206,.06),black)
  if role==3:
   tube([(-.216,.42,-.206),(.216,.42,-.206)],.087,'a89964',0,Z)
   for i in (-1,1):ball((.124*i,.42,-.206),(.032,.093,.093),black)
 group('hip')
 band(-.012,.158,.129,.167,trouser)
 band(.035,.173,.14,.052,ink)
 box((0,.035,.144),(.063,.048,.016),steel,3)
 for i in (-1,1):
  group("hip")
  box((.157*i,.002,.042),(.074,.096,.099),black)
  group('arm'+str(i))
  loft([(-.313,.061,.062),(-.18,.076,.074),(-.03,.088,.089),(.046,.064,.061),(.062,.005,.006)],body,0,13)
  band(-.141,.08,.08,.027,trim)
  if soldier:
   ball((i*.063,-.038,0),(.055,.104,.094),black)
   box((i*.115,-.038,0),(.016,.036,.063),trim)
  group('sleeve'+str(i))
  loft([(-.284,.043,.044),(-.145,.059,.061),(-.027,.071,.072),(.031,.041,.042)],skin if role==2 else body,int(role==2),12)
  band(-.229,.056,.057,.054,black if not slim else trim)
  group('hand'+str(i))
  ball((0,0,0),(.053,.074,.056),ink if soldier else skin,int(not soldier),12,8)
  group('thigh'+str(i))
  loft([(-.47,.064,.066),(-.235,.084,.087),(-.08,.093,.109),(.036,.075,.09)],trouser,0,14,.8)
  if not slim:
   box((i*.073,-.19,0),(.059,.147,.128),body)
   band(-.287,.089,.088,.033,ink)
  group('leg'+str(i))
  loft([(-.469,.052,.054),(-.183,.072,.078),(-.033,.073,.076),(.041,.067,.066)],trouser,0,13)
  if soldier:box((0,-.032,.068),(.116,.149,.051),ink)
  band(-.365,.071,.079,.159,black)
  group('boot'+str(i))
  box((0,-.034,.042),(.149,.116,.26),black,b=.03)
  box((0,-.088,.042),(.155,.039,.27),trim if slim else ink)
 for name,data in parts.items():out[str(role)+'@'+name]=data
with Path(__file__).with_name("people.meshbin").open("wb") as f:
 f.write(struct.pack('<I',len(out)))
 for name,data in out.items():
  abc,colors,tris=zip(*data)
  offsets=np.cumsum([0]+[len(q) for q in abc])
  a=np.vstack(abc)
  t=np.vstack([v+o for v,o in zip(tris,offsets)]).astype('<i4')
  assert np.isfinite(a).all()
  f.write(struct.pack('<III',len(name),len(a),len(t)*3)+name.encode())
  f.write(a[:,:3].tobytes()+a[:,3:].tobytes()+np.vstack(colors).tobytes()+t.tobytes())
 print("NPC meshes",len(out),f.tell())
