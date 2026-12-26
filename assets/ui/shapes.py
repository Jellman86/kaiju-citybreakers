# Shapes for both looks, as SVG strings. Seeded, so they come out the same each time.
import random, math
def path(pts): return 'M'+'L'.join(f'{x:.1f} {y:.1f}' for x,y in pts)+'Z'
def rough(w,h,seed,j=5,step=17,inset=8,lean=0):
    r=random.Random(seed);p=[]
    def edge(x0,y0,x1,y1,nx,ny):
        L=math.hypot(x1-x0,y1-y0);n=max(2,int(L/step))
        for i in range(n):
            t=(i+(r.random()-.5)*.55*(i>0))/n
            d=(r.random()*j)*(1 if i%2 else -.35)
            p.append((x0+(x1-x0)*t+nx*d,y0+(y1-y0)*t+ny*d))
    a=inset
    edge(a+lean,a,w-a,a,0,-1);edge(w-a,a,w-a-lean,h-a,1,0);edge(w-a-lean,h-a,a,h-a,0,1);edge(a,h-a,a+lean,a,-1,0)
    return p
def disc(R,cx,cy,seed,n=34,j=.06):
    r=random.Random(seed)
    return [(cx+math.cos(a)*R*(1-r.random()*j*(i%2)-r.random()*j*.4),cy+math.sin(a)*R*(1-r.random()*j*(i%2)-r.random()*j*.4)) for i in range(n) for a in [i/n*2*math.pi]]
def teeth(cx,cy,R,r_in,n,seed):
    r=random.Random(seed);s=''
    for i in range(n):
        a=i/n*2*math.pi;w=math.pi/n*(.78+.2*r.random());q=r_in*(1+.10*(i%2)+r.random()*.04)
        lean=.07*(1 if i%2 else -1)
        s+=path([(cx+math.cos(a-w)*R,cy+math.sin(a-w)*R),(cx+math.cos(a-w*.45)*(R*.6+q*.4),cy+math.sin(a-w*.45)*(R*.6+q*.4)),(cx+math.cos(a+lean)*q,cy+math.sin(a+lean)*q),(cx+math.cos(a+w*.6)*(R*.55+q*.45),cy+math.sin(a+w*.6)*(R*.55+q*.45)),(cx+math.cos(a+w)*R,cy+math.sin(a+w)*R)])
    return s
def claws(w,h,n=3,seed=1):
    # Long tapering scratches, thick in the middle.
    r=random.Random(seed);s=''
    for i in range(n):
        y=h*(i+.5)/n;k=h/n*.42*(1-.18*abs(i-(n-1)/2));x0=w*(.02+.07*r.random());x1=w*(.98-.10*r.random())
        up=[];dn=[]
        for t in range(0,21):
            u=t/20;x=x0+(x1-x0)*u;b=math.sin(math.pi*u**.75)**.8 if 0<u<1 else 0;c=y-h*.10*math.sin(math.pi*u)
            up.append((x,c-k*b*(1+.25*(r.random()-.5))));dn.append((x,c+k*b*(1+.25*(r.random()-.5))))
        s+=path(up+dn[::-1])
    return s
def cham(w,h,c,i=0): return [(i+c,i),(w-i-c,i),(w-i,i+c),(w-i,h-i-c),(w-i-c,h-i),(i+c,h-i),(i,h-i-c),(i,i+c)]
def burst(cx,cy,R,r_,n,seed):
    r=random.Random(seed);p=[]
    for i in range(n*2):
        a=i/(n*2)*2*math.pi+ (r.random()-.5)*.06;q=(R*(.80+.2*r.random())) if i%2==0 else r_*(.94+.1*r.random())
        p.append((cx+math.cos(a)*q,cy+math.sin(a)*q*.8))
    return path(p)
