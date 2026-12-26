import argparse
import hashlib
from pathlib import Path

import numpy as np
from PIL import Image


# Slot order and UV atlas layout match geometry.SLOTS.
SLOTS = ("steel", "edge", "dark", "gold", "trim", "grip", "wrap", "inset",
         "core", "light", "leather", "bone", "patina", "wood", "lacquer", "cloth")
METAL = (.73,.85,.66,.78,.83,.06,.03,.33,.18,.14,.02,.06,.27,.01,.13,.01)
ROUGH = (.38,.26,.49,.34,.28,.78,.71,.54,.31,.26,.77,.59,.79,.65,.31,.80)
DEFAULT = ("788591","c5d6e5","30323e","a97d47","dfc78f","443640","504055","565265",
           "658ba8","c1d9de","3e2b2a","daccac","8f5745","735249","352b45","7a535a")
SIZE = 512


def _noise(rng, n):
    tile = Image.fromarray(rng.uniform(0, 255, (n,n)).astype("uint8"))
    return np.asarray(tile.resize((SIZE,SIZE), Image.Resampling.BICUBIC)).astype(np.float32)/255-.5


def bake(folder, palette, emissive, name):
    folder.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:12],16))
    textures = {id_:np.zeros((2048,2048,4 if id_=="MetallicRoughness" else 3),dtype=np.uint8)
                for id_ in ("Albedo","MetallicRoughness","Normal","Emission")}
    y,x = np.mgrid[0:SIZE,0:SIZE].astype(np.float32)/SIZE
    for i,slot in enumerate(SLOTS):
        raw = palette.get(slot, DEFAULT[i])
        col = np.array([int(raw[j:j+2],16) for j in range(0,6,2)])
        broad,grain,grit = (_noise(rng,n) for n in (8,41,117))
        metal,rough = METAL[i],ROUGH[i]
        if metal>.5:
            striae = np.sin((x*69+y*3+grain*.28)*2*np.pi)*.15+np.sin((x*117-y*.56)*2*np.pi)*.065
            tooling = np.sin((32*x+1.2*np.sin(y*13)+grain*.16)*2*np.pi)
            stroke = .38*grain+.17*striae+.20*broad+.055*tooling
            height = .28*grain+.09*striae+.031*tooling+.13*grit
        elif slot in {"grip","wrap","cloth","leather"}:
            warp = np.sin(x*2*np.pi*36)*np.sin(y*2*np.pi*38)
            stitch = (np.sin((x+y)*2*np.pi*17)*np.sin((x-y)*2*np.pi*22))
            stroke = .18*warp+.18*broad+.20*grain+.12*stitch
            height = .23*warp+.19*stitch+.12*grain+.07*grit
        elif slot=="bone":
            pores = np.minimum(0,grit+.19)
            stroke=.23*broad+.21*grain+pores*.41
            height=.10*grain+.62*pores
        elif slot=="wood":
            wood=np.sin(x*2*np.pi*12+broad*4+np.sin(y*10)*.6)
            stroke=.20*broad+.11*wood+.11*grain
            height=.20*wood+.13*grain
        else:
            stroke=.28*broad+.23*grain+.10*grit
            height=.19*grain+.13*grit
        painted=np.select([broad+.21*sin_diag(x,y)>.16,broad+.21*sin_diag(x,y)<-.13],
                          [1.057,.83],default=.97)+stroke*.31
        base=col[None,None,:]*painted[:,:,None]
        if slot in {"gold","trim","wood","bone","patina"}:
            base+=stroke[:,:,None]*np.array([22,11,-8])[None,None,:]
        grad_y,grad_x=np.gradient(height)
        normal=np.stack((-grad_x*4.2,grad_y*4.2,np.ones_like(grad_y)),axis=-1)
        normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
        rect=(slice((3-i//4)*SIZE,(4-i//4)*SIZE),slice((i%4)*SIZE,(i%4+1)*SIZE))
        textures["Albedo"][rect]=np.clip(base,0,255).astype("uint8")
        mr=textures["MetallicRoughness"][rect]
        mr[:,:,0]=np.clip((metal+stroke*.12)*255,0,255)
        mr[:,:,1]=np.clip((rough-stroke*.18)*255,0,255)
        mr[:,:,2]=np.clip((1+np.minimum(stroke,0)*.18)*255,0,255)
        mr[:,:,3]=255-mr[:,:,1]
        textures["Normal"][rect]=np.clip(normal*127.5+127.5,0,255).astype("uint8")
        if emissive and slot in {"core","light"}:
            glow=np.clip(painted*(.65 if slot=="core" else .89)+grain*.22,0,1)
            textures["Emission"][rect]=np.clip(col[None,None,:]*glow[:,:,None],0,255).astype("uint8")
    for id_,pixels in textures.items():
        Image.fromarray(pixels).save(folder/(id_+".png"),compress_level=6)


def sin_diag(x,y):
    return np.sin((x*.7+y*.84)*2*np.pi)


if __name__ == "__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("folder",type=Path)
    cli.add_argument("name")
    cli.add_argument("emission",type=int)
    cli.add_argument("palette",nargs="*")
    args=cli.parse_args()
    bake(args.folder,dict(pair.split("=",1) for pair in args.palette),args.emission,args.name)
