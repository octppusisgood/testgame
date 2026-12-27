"""Original player models. Rebuild with python hero/build_agents.py.
All distances in metres, +Z forward. Uses exactly the courtyard rig sockets.
The face drawings are curved, pigmented meshes. No character image billboards.
"""
from math import *
from pathlib import Path
import numpy as np
import sculpt as S
from sculpt import V, X, up, Z, group, loft, ball, band, box, tube, mesh, smooth
ROOT=Path(__file__).resolve().parent
NAMES=('sparrow','flare','rue','ratchet','polaris','echo')
BASE=S.parts
SKIN=['ffdfc5','dc926d','ffe0c9','ffbf91','ffdfd1','ffe2ce']
# root, midtone, lit strands, fine highlights
HAIR=[('161a32','1e2946','364972','7687c2'),('541627','91182a','ce2f35','ff6a48'),
 ('122d32','234241','456457','9caa80'),('80301e','bd461d','ef7322','ffac42'),
 ('788298','b7c4d5','dce8f1','fffefa'),('645798','9581d5','c6adff','ffeaff')]
IRIS=[('372766','7064bb','adcdff'),('6b2817','d77518','ffda5d'),('153333','2b765f','adeda4'),
 ('582415','d0751e','ffd957'),('18365f','3a8bbc','c1f7ff'),('243882','418ced','8cfaff')]
INK='171727'
WHITE='fffaf4'
GOLD='ffc256'
NAVY='1b2b44'
SILVER='b9d4e7'
SIDES=(-1,1)

def model_face(r):
    group('head')
    skin=SKIN[r]
    # Cheek, jaw, chin and profile vary independently. The nose is continuous
    # with the face so it does not detach in the profile or during a blink.
    cheek=[.108,.113,.107,.114,.106,.112][r]
    chin=[-.17,-.172,-.176,-.163,-.178,-.157][r]
    jaw=[.059,.063,.057,.060,.055,.062][r]
    prof=V([(chin,.0015,.002,.080),(chin+.006,.015,.025,.065),
      (chin+.016,.031,.044,.055),(-.131,jaw,.076,.037),(-.102,cheek*.82,.094,.025),
      (-.071,cheek,.109,.014),(-.04,.117,.120,.007),(-.012,.12,.127,0),
      (.02,.124,.129,-.002),(.057,.123,.129,-.005),(.10,.111,.114,-.007),
      (.135,.088,.09,-.01),(.158,.053,.059,-.011),(.176,.003,.004,-.011)])
    power=.895
    def surface(x,y):
        w,d,z=[np.interp(y,prof[:,0],prof[:,j]) for j in (1,2,3)]
        return z+d*max(0.,1.-abs(x/w)**(2/power))**(power*.5)
    loft([(y,w,d,0,z) for y,w,d,z in prof],skin,1,64,power)
    def panel(data,c,l=.002,k=7,n=3):
        a=smooth(data,n)
        mesh(V([[(x,y,surface(x,y)+l) for x,y in zip(a[:,0],a[:,j])] for j in (1,2)]),c,k,False,flip=bool(a[-1,0]<a[0,0]))
    def arc(x,y,dx,dy,c,l,k=7):
        a=np.linspace(-1,1,22);b=dy*np.sqrt(np.maximum(0,1-a*a))
        panel(list(zip(x+dx*a,y-b,y+b)),c,l,k,1)
    def line(data,radius,c,l=.005,k=4):
        tube([(x,y,surface(x,y)+l) for x,y in data],radius,c,k,Z,4,7)
    f=IRIS[r]
    # Contoured eyelid on top of a clipped iris and sclera, with an
    # independent eye-ink ID for the rig's existing blink morph.
    height=[.019,.0136,.0145,.018,.0137,.022][r]
    tilt=[.008,.012,.001,.009,.008,.004][r]
    ew=[.037,.039,.037,.038,.038,.038][r]
    iy=-.031
    for i in SIDES:
        def mirror(p):return [(i*x,y) for x,y in p]
        ball((i*.114,-.055,.004),(.023,.035,.021),skin,1)
        ball((i*.122,-.059,.017),(.012,.020,.006),'c66d56',1)
        ball((i*.125,-.082,.013),(.0075,.0075,.0075),[GOLD,INK,'f8fff1','19ceea',GOLD,'57ecff'][r],3)
        if r==4:
            tube([(i*.125,-.085,.015),(i*.125,-.105,.015)],[.002,.004],GOLD,3)
            ball((i*.125,-.11,.016),(.006,.011,.006),'62cfff',3)
        def lid(t):
            top=sqrt(max(0.,1.-t*t))
            axis=iy+tilt*t
            return axis-height*(.88+.11*t)*top,axis+height*(1.12-.02*t)*top
        def xx(t):return i*(.054+ew*t)
        panel([(xx(t),*lid(t)) for t in np.linspace(-1.,1.,23)],'fff9ee',.002,7,1)
        def lens(ox,oy,dx,dy,c,z):
            strip=[]
            for a in np.linspace(-1.,1.,24):
                x=ox+dx*a
                q=dy*sqrt(max(0,1.-a*a))
                low,high=lid((i*x-.054)/ew)
                strip.append((x,min(high,max(low,oy-q)),min(high,max(low,oy+q))))
            panel(strip,c,z,7,1)
        u=.053*i
        rw=height*.48+.006
        lens(u,iy+.002,rw,height*1.14,INK,.003)
        lens(u,iy+.001,rw*.89,height*.99,f[0],.0039)
        lens(u,iy-height*.21,rw*.84,height*.73,f[1],.0045)
        lens(u,iy-height*.59,rw*.63,height*.29,f[2],.0051)
        lens(u,iy+.001,rw*.45,height*.76,'22192e',.0057)
        lens(u-.005,iy+.006,.0043,.0045,'ffffff',.0066)
        lens(u+.006,iy-.006,.0021,.0025,'fffce8',.0067)
        line([(xx(t),lid(t)[1]) for t in [-1,-.65,-.25,.27,.76,.95]]+[(xx(1.23),iy+tilt+.012)],[.0005,.002,.0034,.0045,.0051,.0048,.0002],INK,.008,8)
        line([(xx(.56),lid(.56)[1]),(xx(.86),lid(.86)[1]+.003),(xx(1.05),iy+tilt+.015)],[.003,.0027,.0003],INK,.008,8)
        line([(xx(t),lid(t)[0]) for t in [-.79,-.2,.33,.75,1]],[.0003,.00085,.00115,.0016,.00025],'81464b',.003,8)
        line([(xx(t),lid(t)[1]+.009) for t in [-.68,0,.63]],[.0002,.0011,.0002],'ba7259',.002,8)
        b=tilt*1.55
        line(mirror([(.019,.012-b*.57),(.042,.013),(.072,.011+b*.7),(.091,.006+b*.7)]),
            [.0006,.0038,.0034,.0003],['35243b','682426','34433c','853124','63566b','67558a'][r])
        if r in [0,2,3,5]:
            for j in range(3):
                line(mirror([(.065+.007*j,-.064),(.071+.007*j,-.056)]),.00075,'e89378',.0019)
        if r==3:
            for j in range(10):arc(i*(.022+.007*j),-.064+.007*sin(9*j+i),.0016,.00125,'ae542d',.0024,4)
    if r==2:arc(.077,-.057,.00225,.0024,'452f3e',.003,4)
    if r==1:line([(.066,.012),(.069,.021),(.072,.033)],[.001,.002,.0002],skin,.011)
    loft([(-.087,.001,.002,0,.116),(-.082,.006,.006,0,.12),(-.077,.006,.009,0,.124),(-.060,.002,.003,0,.123)],skin,1,16)
    line([(-.006,-.08),(-.003,-.082),(.001,-.083)],[.0003,.0012,.0004],'a75045',.009)
    line([(-.002,-.073),(-.002,-.077)],[.0005,.0014],'fff3d9',.009)
    y=[-.111,-.111,-.112,-.104,-.114,-.103][r]
    w=[.024,.029,.025,.029,.023,.021][r]
    bend=[.003,.006,.004,.006,-.001,.004][r]
    end=[.005,.004,.001,.002,0,.002][r]
    lift=[0,.005,0,.017,0,0][r]
    if lift:
        panel([(-w,y+bend,y+bend),(-w*.46,y-lift*.64,y+.001),(0,y-lift,y),(.5*w,y-lift*.69+.0001,y+.002),(w,y+bend+end,y+bend+end)],'732535',.002,4)
        panel([(-w*.86,y+.002,y+.004),(0,y-.001,y+.002),(w*.91,y+bend+end-.002,y+bend+end)],WHITE,.003,4)
        if r==3:arc(0,y-.012,.011,.004,'ec7763',.0038,4)
    line([(-w,y+bend),(-w*.51,y+.0005),(0,y),(.55*w,y+.001),(w,y+bend+end)],[.0005,.00135,.00135,.0015,.0003],'77323b',.004)
    line([(-.01,y-.005-lift),(0,y-.006-lift),(.01,y-.005-lift)],[.00025,.0015,.0001],'e38a77',.002)

def lock(p,r,c,axis=X,shine='',s=.51,k=2):
    tube(p,r,c,k,axis,4,10,s)
    if shine:
        a=V(p[1:-1],float)
        normals=S.unit(a*V([1,1,1.1]))
        a+=normals*V(r[1:-1])[:,None]*s
        tube(a,[.0004]+[.004]*(len(a)-2)+[.0002],shine,k,axis,3,6,.3)
def flower(center,size,c,axis='z'):
    pivot=V(center)
    for i in range(4):
        a=i*pi/2+.5
        v=V([sin(a),cos(a),0]) if axis=='z' else V([0,cos(a),sin(a)])
        tube([pivot,pivot+size*v*.5,pivot+size*v],[.002,.33*size,.001],c,6,Z if axis=='z' else X,4,9,.9)
    ball(pivot+(Z if axis=='z' else X)*.005,(.006,.006,.006),GOLD,3)
def star(center,size,edge=GOLD,normal=Z):
    pivot=V(center);u=X if normal is Z else Z
    for i in SIDES:
        for v,l in ((u,.84),(up,1.)):
            tube([pivot,pivot+v*.36*size*i,pivot+v*l*size*i],[size*.22,size*.14,.0004],edge,3,normal,2,6)
def headgear():
    # The original ribbon socket is hidden under a helmet. Offset these
    # pieces back into skull coordinates in the rig, without its flutter.
    group('ribbon')
def cut(r):
    h=HAIR[r]
    if r==0:
        # Keep the silhouette and tied ribbon, reuse no old facial surface.
        p=BASE['head']
        j=next(i for i,(_,c,_) in enumerate(p) if c[0,3]==2)
        for a,c,t in p[j:]:
            a=a.copy()
            a[:,0]*=.938
            S.g.append((a,c,t))
        S.parts['tail']=BASE['tail']
        S.parts['ribbon']=BASE['ribbon']
        return
    def cap(a,t,ext=0):
        t*=1.29+1.23*((1.-cos(a))*.5)**.67
        return V([(.146+ext)*sin(a)*sin(t),.014+(.174+ext)*cos(t),-.01+(.161+ext)*cos(a)*sin(t)])
    mesh(V([[cap(a,t) for a in np.arange(48)*pi/24] for t in np.linspace(.002,1,16)]),h[1],2,flip=True)
    for i in SIDES:
        for j in range(9):
            a=(j+.3)*pi/9
            line=[cap(i*(a+.29*(1-t)),t,.004) for t in (.018,.27,.56,.77,.99)]
            lock(line,[.009,.026,.032,.035,.002],h[1+(j%3==1)],up,s=.32)
        # layered side and nape sections
        for j in range(8):
            a=1.09+(j+.35)*2.11/8
            y=[0,-.116-.054*sin(a*3),-.132-.025*cos(a*4),-.102-.036*sin(a*4),-.129-.065*sin(a),-.142+.019*sin(j*1.31)][r]
            y+=.018*sin(8*j-2*i) if r!=4 else i*.031*sin(a)**2
            x,z=sin(a)*i,cos(a)
            tip=[0,.162+.027*sin(12*j),.113,.149,.128,.112][r]
            k=1 if r==1 else 0
            path=[(.048*x,.154,.068*z),(.132*x,.082,.144*z-.008),(.143*x,.003,.157*z-.005),(.137*x,y*.65,.14*z-.016),(tip*x+.018*cos(j),y,tip*z-.016-.045*k)]
            lock(path,[.011,.038,.039,.027,.0002],h[[0,1,2,1][j%4]],V([cos(a),0,-i*sin(a)]),h[3] if j in [1,4] else '',.59)
    if r==1:
        # Wind-swept uneven cut with a white forelock.
        for i in SIDES:
            for j in range(5):
                p=[(.029,.156,.058-.027*j),(.091*i,.15,.109-.034*j),((.13+.004*j)*i,.107-.026*j,.09-.04*j),(.159*i,.077-.024*j,.057-.047*j),((.19+.014*cos(j))*i,.092-.026*j,.04-.057*j)]
                lock(p,[.011,.042,.035,.018,.0002],h[1+j%2],Z,h[3] if j==1 else '',.53)
        for j in range(6):
            line=[(.029,.161,.064),(.016-j*.011,.139,.108),(.006-j*.023,.09,.156-.008*j),(-.016-j*.022,.037,.165-.009*j),((.022 if j==0 else -.054-j*.021),(-.051 if j==0 else -.013-.019*j),(.159 if j==0 else .168-.012*j))]
            if j==1:line[-1]=(-.11,-.027,.115)
            lock(line,[.017,.038,.033,.019,.0001],h[[2,1,2,1,2,1][j]],X,h[3] if j==1 else '')
        lock([(.013,.181,.078),(-.026,.142,.137),(-.067,.095,.163),(-.091,.033,.161),(-.155,-.061,.12)],[.004,.016,.018,.011,.0002],'ffecd9',X,WHITE,.44)
        lock([(.025,.153,.046),(.071,.131,.123),(.118,.059,.112),(.123,-.01,.079),(.089,-.067,.089)],[.011,.024,.026,.017,.0003],h[2],X)
        for i in SIDES:
            lock([(.05*i,.161,.056),(.077*i,.198,.001),(.116*i,.182,-.046),(.138*i,.147,-.077)],[.006,.005,.002,.0002],h[2],up)
    elif r==2:
        for i in SIDES:
            for j in range(3):
                p=[(.004,.151,.063),(.045*i,.132,.116-j*.01),((.062+.023*j)*i,.072,.141-j*.017),((.112+.018*j)*i,.006-.019*j,.099-.006*j),((.154+.01*j)*i,-.021-.034*j,.086-.006*j)]
                lock(p,[.009,.028,.022,.017,.0003],h[3-j],X,h[3] if j==1 else '')
            lock([(.112*i,.051,.091),(.115*i,-.011,.09),(.107*i,-.059,.099),(.127*i,-.114,.089),(.11*i,-.18,.107)],[.007,.01,.008,.006,.0002],h[2],X)
            tube([(.132*i,-.023,.02),(.157*i,-.073,.05),(.149*i,-.116,.058),(.133*i,-.129,.073)],[.004,.003,.002,.0003],h[3],2,X,6)
        lock([(.015,.15,.07),(-.025,.124,.129),(-.037,.062,.156),(-.01,.004,.155),(-.026,-.055,.135)],[.009,.021,.015,.008,.0004],h[3],X)
        lock([(.012,.139,.077),(.019,.115,.139),(.033,.075,.15),(.021,.033,.156),(.009,.007,.147)],[.01,.008,.006,.003,.0002],h[2],X)
        flower((.115,.041,.139),.034,WHITE)
        for i in SIDES:tube([(.115,.058,.114),(.144,.048+.014*i,.073),(.154,.012,.033)],[.002,.002,.001],GOLD,3,Z,5)
        # Nape joint meets the plait sewn into the chest socket.
        ball((-.09,-.106,-.033),(.06,.07,.077),h[1],2)
    elif r==3:
        for j in range(-3,4):
            x=.031*j
            p=[(.01,.158,.069),(.45*x,.126,.123),(.82*x,.078,.152-.008*abs(j)),(x,.043,.153-.008*abs(j)),(1.38*x+.018,[-.033,.002,.002,-.011,.022,.012,-.022][j+3],.14-.009*abs(j))]
            lock(p,[.01,.031,.026,.017,.0002],h[2 if j%2==0 else 1],X,h[3] if j==-1 else '')
        for i in SIDES:
            c=V([i*.133,-.096,-.048])
            for j in range(7):
                a=j*2*pi/7
                v=V([i*(.072+.023*sin(a)),.056*cos(a)-.014,.067*sin(a)])
                lock([c,c+v*.5+up*.012,c+v,c+v*1.12-up*.04,c+v*1.15-up*(.092+.028*sin(2*j))],[.01,.025,.036,.024,.0002],h[1+j%2],Z,h[3] if j==1 else '')
            ball(c,(.037,.043,.049),INK)
            lock([(.096*i,.129,.034),(.119*i,.062,.09),(.131*i,.016,.093),(.114*i,-.056,.095),(.077*i,-.09,.116)],[.017,.033,.032,.013,.0005],h[2],X)
        headgear()
        band(.101,.152,.154,.042,'532e24',0,p=.96)
        for i in SIDES:
            v=S.unit(V([.39*i,.43,.79]));o=V([i*.066,.124,.117])
            for z,y,x,d in [(-.03,0.,.062,INK),(-.01,.014,.056,'9b5725'),(.012,.021,.055,GOLD),(.02,.023,.048,'412d26'),(.022,.031,.044,'0486a3'),(.031,.033,.038,'1fcfdf')]:
                tube([o+v*z,o+v*y],x,d,3,X,n=24)
            angles=np.linspace(0,2*pi,25)[:-1]
            right=S.unit(np.cross(up,v));vertical=np.cross(v,right)
            ring=right[None,:]*np.sin(angles)[:,None]+vertical[None,:]*np.cos(angles)[:,None]
            for rad,z,paint in [(.054,.025,'d69533'),(.049,.028,'4d2d22'),(.045,.03,'027994'),(.039,.032,'15bfd3')]:
                mesh(V([o+v*z+ring*rad,o+v*(z+.002)+ring*.00002]),paint,4)
            tube([o+v*.036+right*(-.023),o+v*.037+vertical*.014-right*.009,o+v*.036+right*.011+vertical*.022],[.002,.005,.0005],'b7ffff',4,X,3)
        box((0,.119,.156),(.066,.022,.023),'b26d29',3)
        lock([(-.027,.174,.03),(-.054,.207,.048),(-.1,.216,.078),(-.139,.196,.096)],[.008,.009,.005,.0002],h[2],up)
    elif r==4:
        for j in range(4):
            p=[(.033,.124,.079),(.004-j*.012,.108,.125),(-.027-j*.017,.06+.008*j,.156-j*.008),(-.068-j*.018,.015+.005*j,.145-.012*j),(-.129-j*.009,-.028-.036*j,.119-.019*j)]
            lock(p,[.015,.036,.031,.021,.0004],h[2-j%2],X,h[3] if j==1 else '')
        lock([(.036,.114,.108),(.027,.084,.148),(.005,.024,.163),(-.031,-.049,.147),(-.066,-.08,.102)],[.012,.015,.006,.002,.0002],h[2],X)
        for i in SIDES:
            y=-.138+.073*i
            lock([(.09*i,.103,.05),(.139*i,.038,.065),(.144*i,-.057,.04),(.13*i,y-.008,.059),(.086*i,y-.049,.098)],[.024,.039,.035,.026,.0002],h[2],Z,h[3])
            # Open gold frames, bridge, temple arms. Never opaque across eyes.
            line=[(.009,-.047),(.015,-.043),(.092,-.04),(.098,-.045),(.091,-.066),(.082,-.069),(.024,-.069),(.014,-.064),(.009,-.047)]
            tube([(i*x,y,.151-.24*x) for x,y in line],.00165,'e6b864',3,Z,3,6)
            tube([(.096*i,-.044,.127),(.115*i,-.042,.097),(.135*i,-.019,.01)],.0027,GOLD,3,up)
        tube([(-.01,-.049,.148),(0,-.044,.151),(.01,-.049,.148)],.0022,GOLD,3,Z,3)
        headgear()
        def slant(a,b,j):
            a[:,1]+=a[:,0]*.28-.023*(a[:,2]<0)*np.abs(a[:,2])/.164
        loft([(.09,.146,.151),(.096,.15,.156),(.109,.15,.154)],INK,0,36,1,slant)
        loft([(.098,.147,.157),(.094,.166,.161,-.018),(.111,.179,.163,-.032),(.164,.164,.132,-.031),(.199,.112,.084,-.027),(.213,.022,.01,-.024)],'24254b',0,42,1,slant)
        tube([(-.199,.058,.017),(-.142,.119,.102),(-.074,.175,.118),(.003,.205,.043)],[.0006,.004,.007,.001],'424674',6,Z,4)
        star((.051,.15,.151),.037)
        ring=[(.051+.027*sin(a),.15+.027*cos(a),.149) for a in np.linspace(0,2*pi,20)]
        tube(ring,.002,GOLD,3,Z)
    elif r==5:
        for j in range(-4,5):
            x=.025*j
            line=[(.006,.151,.073),(.51*x,.124,.122),(.85*x,.072,.157-.005*abs(j)),(x,.035,.159-.006*abs(j)),(1.16*x+.011,.003+.014*sin(j*2.8)-.026*(abs(j)==4),.151-.005*abs(j))]
            lock(line,[.012,.029,.023,.015,.0004],h[2 if j%3 else 1],X)
        for i in SIDES:
            lock([(.098*i,.079,.088),(.122*i,.023,.089),(.126*i,-.045,.075),(.111*i,-.097,.087),(.062*i,-.112,.122)],[.009,.022,.021,.012,.0002],h[2],Z)
            for s in SIDES:tube([((.098-.018*s)*i,.031,.163+.012*s),((.098+.018*s)*i,.066,.149-.012*s)],.006,'38edff',3,Z)
        headgear()
        for i in SIDES:
            for x,w,c in [(.141,.07,INK),(.158,.064,'454668'),(.17,.054,'42fcfc'),(.176,.048,NAVY)]:
                ball((x*i,-.031,-.003),(.025,w,w*.87),c,3)
        tube([(.181*cos(a),.209*sin(a)-.017,-.012) for a in np.linspace(0,pi,19)],.012,NAVY,3,Z,2,10,1.6)
        tube([(.184*cos(a),.217*sin(a)-.017,-.012) for a in np.linspace(0,pi,19)],.005,'757ab1',3,Z,2,8)
        tube([(.177,-.053,.016),(.159,-.102,.056),(.114,-.116,.105),(.049,-.12,.14)],.004,INK,3,up,5)
        ball((.045,-.12,.143),(.014,.009,.009),NAVY)
        lock([(.005,.152,.074),(.014,.215,.059),(-.041,.243,.034),(-.099,.232,.036),(-.132,.193,.052)],[.011,.011,.0075,.003,.0002],h[2],up)

MAIN=['ffbc20','ac2430','fff6da','df6522','212440','22bbdb']
PANTS=['333c59','352433','365154','243f59','242a46','32335a']
TRIM=['ffca38','ff4c3b','22ad8d','ff9e26','b5aeff','43edff']
CUFF=['302a37','391c2a','edf4ef','633320','f0f4ff','6d4b9b']
def tint(data,palette):
    pairs={tuple(bytes.fromhex(k)):V(list(bytes.fromhex(v))) for k,v in palette.items()}
    ret=[]
    for a,col,t in data:
        c=col.copy()
        if tuple(c[0,:3]) in pairs:c[:,:3]=pairs[tuple(c[0,:3])]
        ret.append((a,c,t))
    return ret

def outfit(r,ops):
    native=MAIN[r];tr=TRIM[r]
    jacket='213451' if ops else native
    pant='25334b' if ops else PANTS[r]
    gauntlet=CUFF[r]
    lining='364864' if ops else ['b27318','501929','407468','874325','414572','266593'][r]
    rim='c4dded' if ops else tr
    carry='282f40' if ops else ['704025','3a2227','31554c','9f5725','181c31','363356'][r]
    for b,patches in BASE.items():
        if b.startswith(('head','tail','ribbon','chest','arm','sleeve')):continue
        palette={'333c59':pant,'303752':pant,'38415b':pant,'293049':lining,'48516a':lining,'c29658':tr,'705b47':tr,'36313a':carry,'756052':tr,'ffdfc5':SKIN[r]}
        if b.startswith('hand'):
            palette.update({'1b1c28':gauntlet,'404455':tr if r==1 else gauntlet})
            if r in (2,4,5) or ops:palette['ffdfc5']=gauntlet
        S.parts[b]=tint(patches,palette)
    if r==0 and not ops:
        for b in BASE:
            if b.startswith(('chest','arm','sleeve')):S.parts[b]=list(BASE[b])
        return
    # Upper body tailoring below follows the common rig seam coordinates.
    group('chest')
    def sewn(y,x0,x1,z0,z1,c=tr):
        tube([(x0,y,z0),((x0+x1)*.5,y+.004,(z0+z1)*.5+.004),(x1,y,z1)],.0035,c,3,up,3)
    loft([(.41,.092,.091),(.469,.07,.076),(.542,.065,.068),(.605,.081,.076)],SKIN[r],1)
    loose=(1.1 if r==5 else 1.03 if r==3 else .99)
    # Fully zipped jacket with visible shoulder and underarm seams.
    points=[(.061,.173,.134),(.083,.187,.142),(.112,.186,.14),(.145,.19,.148),(.177,.183,.139),(.22,.191,.154),(.263,.209,.164),(.31,.218,.177),(.351,.223,.168),(.39,.224,.15),(.424,.213,.128),(.45,.177,.112),(.469,.113,.095)]
    loft([(y,x*loose,z*loose) for y,x,z in points],jacket,0,40,.89,S.wrinkle)
    tube([(0,y,z*loose+.003) for y,x,z in points],.005,carry,3,X,2)
    tube([(.003,y,z*loose+.007) for y,x,z in points],.0017,rim,3,X,2)
    band(.094,.19*loose,.147*loose,.039,carry,0)
    box((0,.092,.151*loose),(.073,.038,.017),rim,3)
    box((0,.092,.161*loose),(.05,.023,.009),INK)
    band(.465,.108,.096,.071,jacket)
    band(.498,.106,.096,.008,tr,3)
    for i in SIDES:
        tube([(.083*i,.1,.128*loose),(.124*i,.16,.114*loose),(.139*i,.26,.142*loose),(.167*i,.363,.124*loose),(.16*i,.428,.096*loose)],[.002,.004,.004,.003,.0004],lining,4,X,4)
        tube([(.094*i,.145,.126),(.166*i,.198,.086),(.181*i,.22,.064)],[.002,.006,.001],carry,4,X,4)
        tube([(.084*i,.434,-.089),(.167*i,.39,-.11),(.19*i,.31,-.107),(.173*i,.218,-.07)],[.003,.007,.004,.0003],lining,4,X,4)
        tube([(.091*i,.222,-.132),(.071*i,.187,-.138),(.019*i,.161,-.15)],[.0002,.005,.0002],lining,4,up,4)
        if r in (0,1,3,5) or ops:
            # Harness wrapping to back.
            for s in SIDES:
                tube([(.11*i,.19,.126*s*loose),(.138*i,.298,.149*s*loose),(.164*i,.401,.102*s*loose),(.159*i,.451,.066*s),(.143*i,.463,0)],[.015,.021,.023,.025,.022],carry,0,X,4,8,.33)
                box((i*.142,.355,s*.141*loose),(.049,.037,.012),SILVER,3)
                box((i*.142,.355,s*.148*loose),(.035,.021,.006),INK,0)
    if ops:
        # Uniform yoke, lamellar chest protection, Foundation star.
        loft([(.167,.189,.152),(.203,.205,.171),(.257,.221,.18),(.318,.228,.194),(.368,.231,.18),(.39,.223,.156)],'15253e',0,36,.78)
        for j in range(3):
            band(.213+j*.057,.212+.008*j,.179+.009*j,.044,'304765',0,p=.77)
        for i in SIDES:
            for s in SIDES:
                path=[(.218*i,.421,0),(.178*i,.426,.096*s),(.124*i,.405,.141*s),(.052*i,.37,.18*s),(0,.36,.19*s)]
                tube(path,[.053,.055,.036,.029,.023],'e0eff5',3,up,3,8,.32)
                tube([(x,y-.027,z*1.05) for x,y,z in path],.006,tr,4,X,2)
            box((i*.111,.308,.18),(.071,.031,.015),INK)
            box((i*.111,.31,.19),(.054,.009,.008),'6dffff',4)
            for j in range(3):box((i*.167,.217+j*.026,.132),(.041,.014,.025),rim,0)
        star((0,.262,.206),.032,'74ffff')
        star((0,.272,-.209),.048,'74ffff')
    elif r==1:
        for i in SIDES:
            path=[(.093*i,.178,.132),(.135*i,.329,.142),(.123*i,.403,.123),(.162*i,.455,.086),(.14*i,.535,-.092)]
            tube(path,[.018,.058,.05,.057,.01],native,0,X,4,12,.32)
            tube([(x,y+.004,z+.011) for x,y,z in path],.005,'eb493c',3,X,3)
            for j in range(4):
                box((.065*i,.187+.044*j,.154+.014*j),(.114,.038,.026),'292534')
                box((.121*i,.184+.045*j,.17+.011*j),(.011,.023,.012),'ff6a27',4)
            box((.146*i,.151,-.12),(.068,.084,.054),INK)
        box((0,.316,-.172),(.188,.19,.044),'362439')
        for i in SIDES:tube([(.076*i,.363,-.202),(0,.275,-.202)],.013,'fc5232',4,up)
    elif r==2:
        band(.487,.096,.087,.062,'226655')
        for i in SIDES:
            points=[(.051*i,.396,.158),(.074*i,.466,.109),(.105*i,.491,.068),(.126*i,.499,0),(.094*i,.501,-.075),(0,.504,-.128)]
            tube(points,[.023,.032,.03,.039,.041,.042],native,0,Z,3,10,.74)
            tube([(x,y+.018,z+.012) for x,y,z in points],.005,tr,0,Z,4)
            tube([(.154*i,.289,.135),(.125*i,.223,.139),(.151*i,.169,.087)],[.001,.004,.0002],'a3a888',4,X,4)
        tube([(.055,.432,.142),(.068,.386,.159),(.087,.322,.175),(.061,.211,.151),(.07,.1,.144)],.006,tr,0,X,2)
        for j in range(4):ball((.052,.195+j*.062,.158+.024*sin(j)),(.008,.008,.006),GOLD,3)
        flower((.105,.322,.162),.043,tr)
        box((0,.287,-.171),(.225,.22,.041),native)
        flower((0,.287,-.203),.071,tr)
    elif r==3:
        loft([(.097,.209,.153),(.18,.201,.159),(.22,.212,.17),(.305,.232,.19),(.334,.229,.187)],pant,0,32,.8)
        box((0,.251,.189),(.18,.116,.017),'304d6b')
        box((0,.286,.203),(.204,.035,.012),pant)
        for i in SIDES:
            tube([(.101*i,.276,.177),(.138*i,.395,.12),(.144*i,.454,.078),(.14*i,.468,.005),(.133*i,.423,-.094),(.092*i,.296,-.198)],.027,pant,0,X,4,10,.24)
            box((.115*i,.342,.166),(.053,.038,.017),GOLD,3)
            ball((.098*i,.311,.192),(.014,.014,.006),GOLD,3)
            tube([(.09*i,.201,.204),(.09*i,.246,.204),(.09*i,.302,.204)],.0027,GOLD,0,X)
        sewn(.196,-.089,.089,.197,.197)
    elif r==4:
        for i in SIDES:
            tube([(.11*i,.11,.118),(.125*i,.26,.138),(.132*i,.33,.149),(.107*i,.392,.143),(.125*i,.414,.113)],.0047,GOLD,3,X,4)
            for j in range(5):ball((i*.081,.143+j*.056,.14+.034*sin(j*.62)),(.011,.011,.009),GOLD,3)
        tube([(-.119,.408,.129),(-.045,.402,.161),(.083,.437,.129),(.045,.461,.1),(.042,.5,.107)],.005,GOLD,3,up,4)
        for j in range(2):
            tube([(-.074,.361,.17),(.01,.324-j*.011,.188),(.095,.366,.162),(.165,.315-j*.01,.136)],.0038,GOLD,3,Z,6)
    elif r==5:
        band(.245,.231,.184,.043,'cedfea',3,p=.87)
        for i in SIDES:
            tube([(.1*i,.35,.176),(.12*i,.44,.134),(.18*i,.49,.076),(.217*i,.526,-.082),(.145*i,.49,-.141),(.0,.474,-.166)],[.016,.038,.046,.052,.067,.07],native,0,Z,4)
            tube([(.064*i,.41,.162),(.082*i,.334,.19),(.089*i,.298,.194)],.004,SILVER,3,X,3)
            box((.094*i,.285,.195),(.012,.024,.009),SILVER,3)
            tube([(.085*i,.117,.15),(.126*i,.21,.152)],.005,NAVY,0,up)
            box((.114*i,.189,.158),(.013,.046,.01),'9063cc',3)
        band(.324,.247,.203,.022,'202a40',0)
        box((0,.325,.209),(.071,.026,.012),SILVER,3)

    # Role identifiers that stay visible in either uniform. Gear in the
    # "fieldpack" group is stowed when a large inventory backpack is fitted.
    group('chest')
    if r==2:
        path=[(-.103,.546,-.043),(-.135,.518,.04),(-.161,.454,.114),(-.158,.35,.177),(-.154,.236,.197),(-.173,.183,.178)]
        lines=smooth(path,6)
        for j in range(3):
            pts=[];widths=[]
            for n,p in enumerate(lines):
                t=n/(len(lines)-1)
                a=2*pi*(j/3+t*3.2)
                pts.append(p+V([.031*cos(a),0,.022*sin(2*a)]))
                widths.append(.031-.01*t)
            tube(pts,widths,HAIR[r][j],2,X,1,10,.86)
            tube(V(pts)+Z*.024,.0026,'6c895f',2,X,1,6,.44)
        ball(path[-1],(.046,.028,.039),GOLD,3)
        for i in SIDES:
            lock([path[-1],(-.181+.015*i,.153,.177),(-.187+.023*i,.12,.185),(-.199+.027*i,.061,.212)],[.022,.033,.029,.0002],HAIR[r][i+1])
            tube([path[-1],(-.185+.058*i,.205,.181),(-.176+.052*i,.156,.192),path[-1]],.006,GOLD,6,Z,3)
    if r==4:
        # Asymmetric lined cape, opened on the primary arm for weapon reach.
        strips=[]
        for t in np.linspace(0.,1.,16):
            row=[]
            for a in np.linspace(-1.06,1.77,30):
                x=(.162+.158*t)*sin(a)+.081*t
                y=.432-t*(.641-.29*max(a*.61,0.))+.024*sin(a*4.6)*t
                z=-(.186+.106*t)*cos(a)-.09*t+.017*sin(a*8.)+.011*t*sin(14*a)
                row.append((x,y,z))
            strips.append(row)
        mesh(V(strips),'2c365b' if ops else '37385e',0,False,True)
        for line in (V(strips)[-1],V(strips)[:,0],V(strips)[:,-1],V(strips)[-2]):
            tube(line,.004,GOLD,3,Z,n=7)
        star((.014,.272,-.243),.057)
    if r==5:
        for j in range(3):
            band(.417+.035*j,.142+.009*j,.154,.06,'75469e' if j%2==0 else '9261be',0)
            tube([(-.126,.468-.034*j,.084),(-.05,.433+.02*j,.15),(.045,.445+.02*j,.17),(.144,.491-.019*j,.106)],.016,'8955bc',0,up,4)
    if r in (0,2,3,5):
        group('fieldpack')
        dark='28314a' if ops else carry
        if r==0:
            box((.018,.242,-.213),(.249,.144,.074),dark)
            box((.018,.26,-.254),(.251,.081,.019),jacket)
            for i in SIDES:tube([(.018+.069*i,.275,-.27),(.018,.228,-.27)],.011,tr,4,Z)
        elif r==2:
            box((0,.271,-.232),(.225,.25,.084),dark)
            box((0,.271,-.27),(.203,.172,.047),'f1eee3')
            flower((0,.276,-.31),.069,tr)
            for i in SIDES:box((.11*i,.211,-.25),(.038,.138,.064),tr)
        elif r==3:
            box((0,.302,-.192),(.265,.344,.063),dark)
            for i in SIDES:
                x=i*.119
                ball((x,.435,-.232),(.056,.057,.059),'108794',3)
                loft([(.16,.042,.043,x,-.238),(.2,.057,.056,x,-.238),(.418,.054,.055,x,-.238),(.459,.031,.036,x,-.238),(.472,.019,.022,x,-.238)],'198498',3,18)
                for y in (.184,.347,.461):band(y,.059,.06,.024,'da8c30',3,x,-.238)
                tube([(x,.472,-.239),(x,.541,-.203),(x*.58,.54,-.185),(x*.32,.337,-.234)],.009,INK,0,X,4)
                for j in range(3):tube([(x-.022,.24+j*.031,-.29),(x+.022,.266+j*.031,-.29)],.007,WHITE,4,Z)
            box((0,.219,-.256),(.102,.166,.057),'573f37')
            for j in range(3):box((0,.267-j*.031,-.286),(.058,.014,.015),'ffcd51',3)
        else:
            box((0,.308,-.211),(.29,.291,.119),dark)
            box((0,.355,-.276),(.257,.147,.041),NAVY)
            box((.118,.44,-.195),(.046,.114,.056),INK)
            for i in SIDES:
                x=.112*i;y=.629+.093*i
                tube([(x,.396,-.204),(x,.526,-.19),(x+.021*i,y,-.224)],[.012,.006,.004],INK,3,X,2)
                ball((x+.021*i,y,-.224),(.007,.012,.007),tr,4)
                box((.09*i,.244,-.27),(.024,.146,.018),'8963be',3)
            for j in range(5):box((-.085+j*.044,.347,-.3),(.021,.056-.007*j,.009),tr,4)
    for i in SIDES:
        t=str(i)
        group('arm'+t)
        m=1.09 if r==5 else .97 if r==4 else 1.
        cloth=jacket if not ops and r!=1 else ('333d55' if ops else '251f29')
        base=[(-.313,.064),(-.297,.077),(-.253,.081),(-.23,.074),(-.19,.09),(-.172,.082),(-.115,.091),(-.023,.103),(.033,.091),(.067,.068),(.08,.018)]
        loft([(y,w*m,w*m*1.05) for y,w in base],cloth,0,26,.94,S.wrinkle)
        band(-.259,.088*m,.093*m,.032,lining)
        band(-.252,.09*m,.095*m,.007,tr,3)
        tube([(.073*i,-.23,.054),(.085*i,-.17,.018),(.086*i,-.13,.036)],[.001,.005,.0002],lining,4,X,3)
        if ops:
            band(-.156,.097,.108,.025,tr)
            # dark sleeve badge and the four point Foundation star
            box((.094*i,-.086,0),(.032,.107,.104),'101f36')
            star((.114*i,-.087,0),.042,'68efff',X)
            loft([(-.061,.108,.116),(-.044,.115,.118),(.025,.108,.112),(.071,.072,.096),(.084,.011,.012)],'d5e6f1',3,22,.7)
        if r==1 and i>0:
            for n in range(3):
                y=-.17+n*.067;w=.113+.009*n
                loft([(y,w,.125,.03), (y+.04,w+.009,.134,.03),(y+.096,w-.009,.126,.018),(y+.114,w-.065,.081,.016)],'b22839' if n!=1 else '871925',3,18,.6)
                box((.032,y+.019,.134),(.101,.012,.012),'ff7125',4)
            for j in range(2):
                tube([(.154,-.078+.044*j,-.091),(.167,-.057+.044*j,0),(.157,-.029+.044*j,.095)],.013,WHITE,4,X)
            for x in (-.061,.08):ball((x,-.057,.133),(.011,.011,.006),SILVER,3)
        elif r==2:
            if not ops:
                loft([(-.171,.132,.133),(-.041,.114,.129),(.056,.093,.11),(.081,.021,.018)],native,0,22,.82)
                band(-.165,.134,.137,.022,tr)
            if i==1 or not ops:
                box((i*.124,-.08,.01),(.024,.135,.142),tr)
                flower((i*.14,-.08,.01),.057,WHITE,'x')
        elif r==4:
            box((0,.068,0),(.189,.042,.204),'c79750',3)
            box((0,.088,0),(.153,.013,.165),'fbd68d',3)
            for j in range(9):
                z=(j-4)*.021
                tube([(.085*i,.061,z),(.111*i,-.023+.015*abs(j-4),z)],[.009,.006],GOLD,6,X,n=7)
        elif r==5:
            band(-.145,.102,.116,.044,'dcebf9',3)
        elif r==0:
            for j in range(2):
                for side in SIDES:tube([(.12*i,-.104+j*.031,.042*side),(.12*i,-.123+j*.031,0)],.008,tr,4,X)
        elif not ops:
            box((i*.098,-.094,.0),(.017,.101,.102),carry)
            for j in range(2):box((.11*i,-.077-j*.019,0),(.01,.009,.072),tr,4)
        group('sleeve'+t)
        roll=not ops and r in [1,3]
        loft([(-.279,.043,.042),(-.238,.05,.05),(-.151,.063,.066),(-.077,.074,.076),(.032,.052,.051)],SKIN[r] if roll else jacket,1 if roll else 0)
        loft([(-.131,.073,.076),(-.108,.086,.09),(-.079,.081,.087),(-.042,.089,.089),(.008,.087,.088),(.056,.055,.067),(.072,.018,.024)],cloth,0,22,.93,S.wrinkle)
        band(-.128,.087,.087,.036,lining)
        band(-.145,.086,.088,.011,tr if r!=4 else GOLD,3)
        band(-.24,.061,.061,.076,gauntlet)
        band(-.206,.064,.064,.014,rim,3)
        if r==5:
            band(-.097,.091,.101,.039,WHITE)
            band(-.208,.075,.072,.047,tr)
        if i<0:
            box((-.072,-.226,.0),(.021,.074,.065),INK)
            for j in range(3):box((-.083,-.249+j*.019,0),(.005,.011,.041),tr,4)
        elif r in (2,3):
            for j in range(3):
                z=.031*(j-1)
                tube([(.078,-.12,z),(.065,-.202,z)],.012,'6affdd' if r==2 else GOLD,3,Z)
                box((.068,-.177,z),(.029,.018,.032),INK)
        group('hip')
        if r in (3,2,5):
            x=i*.198
            box((x,.005,-.023),(.093,.134,.164),carry)
            box((x+.041*i,.034,-.023),(.026,.089,.171),main_leather(r))
            box((x+.062*i,.012,-.023),(.009,.046,.046),GOLD if r==3 else tr,3)
        group('thigh'+t)
        if r in (1,3,5) or ops:
            band(-.33,.106,.114,.028,carry)
            box((.126*i,-.25,.019),(.05,.115,.144),lining)
            box((.156*i,-.25,.019),(.009,.036,.118),tr if not ops else rim,3)
        if r in (1,3) or ops:
            box((0,-.414,.088),(.141,.115,.069),lining)
            box((0,-.411,.126),(.111,.068,.014),carry)
            box((0,-.404,.139),(.074,.01,.011),tr,4)
        group('leg'+t)
        if r in (4,2):
            band(-.153,.098,.102,.185,carry)
            band(-.071,.098,.109,.012,GOLD if r==4 else tr,3)
        if r==5:
            band(-.167,.096,.106,.042,WHITE)
    if r in (2,4,5):
        group('hip')
        # Split coat panels, clear of front of both animated thighs.
        hem=-(.188 if r==5 else .28 if r==2 else .36)
        for i in SIDES:
            strip=[]
            for t in np.linspace(0,1,9):
                row=[]
                for a in np.linspace(.66,pi+.01,23):
                    y=.094+(hem-.092)*t+(.114*cos(a)+.025*cos(a*5))*t
                    row.append((i*(.191+.116*t)*sin(a),y,(.158+.094*t)*cos(a)-t*.068))
                strip.append(row)
            mesh(V(strip),jacket,0,False,i>0)
            tube(strip[-1],.006,GOLD if r==4 else tr,3,X)
            tube(V(strip)[:,0],.005,rim,0,Z)

def main_leather(r):return {2:'f3ebd7',3:'cc7631',5:'56458f'}[r]

def build(r):
    for uniform in (False,True):
        S.parts={}
        if not uniform:
            model_face(r)
            cut(r)
        outfit(r,uniform)
        if r and 'ribbon' in S.parts:
            # Shared bow originally packed at 86.5% scale. Other headgear is
            # measured in absolute head coordinates, not in ribbon units.
            for a,_,_ in S.parts['ribbon']:
                a[:,:3]/=.865
                if r==4:a[:,:3]*=[1.025,1.07,1.087]
                if r==3:a[:,:3]*=[1.035,1.046,1.084]
                if r==5:a[:,:3]*=[1.026,1.015,1.06]
        if 'fieldpack' in S.parts:
            for data,_,_ in S.parts['fieldpack']:data[:,:3]*=[.84,1.,.83]
        path=ROOT/'agents'/(NAMES[r]+('_ops' if uniform else '')+'.meshbin')
        if r==0 and not uniform:path=ROOT/'sparrow.meshbin'
        S.save_model(path,S.parts)

if __name__=='__main__':
    for role in range(6):build(role)

