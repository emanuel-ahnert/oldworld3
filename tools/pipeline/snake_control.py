"""Depth control image (ControlNet, gen3d --control-type depth) of a long snake lying stretched
out, seen from above at an angle, the head nearest (left), raised a little with its hood
spread: SDXL otherwise coils every snake up. Writes ctl2.pgm here (magick ctl2.pgm ctl2.png).

python3 tools/pipeline/snake_control.py
"""
import numpy as np, math, sys
W,H=1344,768
el=math.radians(38); az=math.radians(-18)
fwd=np.array([math.cos(el)*math.sin(az), math.cos(el)*math.cos(az), -math.sin(el)])
right=np.cross(fwd,[0,0,1.0]); right/=np.linalg.norm(right); up=np.cross(right,fwd)
zb=np.full((H,W),-1e9)
yy,xx=np.mgrid[0:H,0:W]
scale=430; cx,cy=W/2,H/2+10
for k in range(500):
    t=k/499
    s=-(t-0.5)*2.9
    lat=0.12*math.sin(t*2*math.pi*1.2+0.5)*min(1,t*5)
    zc=(0.09-t)/0.09*0.16 if t<0.09 else 0.0
    p=np.array([s,lat,zc])
    if t<0.012: r=0.035+t/0.012*0.02; sx=1.0
    elif t<0.04: r=0.055; sx=1.25
    elif t<0.055: r=0.045; sx=1.0
    elif t<0.12: r=0.05; sx=1+math.sin((t-0.055)/0.065*math.pi)*1.6
    else: r=0.012+0.055*(1-((t-0.12)/0.88)**1.5); sx=1.0
    u=(p@right)*scale+cx; v=-(p@up)*scale+cy; depth=-(p@fwd)
    dx=(xx-u)/(r*scale); dy=(yy-v)/(r*scale*(1+(sx-1)*0.8))
    q=dx*dx+dy*dy; m=q<1
    dz=depth+np.sqrt(np.clip(1-q,0,1))*r
    zb=np.where(m&(dz>zb),dz,zb)
fg=zb>-1e8; img=np.zeros((H,W)); lo,hi=zb[fg].min(),zb[fg].max()
img[fg]=0.35+0.6*(zb[fg]-lo)/(hi-lo)
img=img[:,::-1]
open('ctl2.pgm','wb').write(b'P5 %d %d 255\n'%(W,H)+(img*255).astype(np.uint8).tobytes())
