#!/usr/bin/env python3
"""Gera os modelos .glb (low poly, originais) com animações idle e walk.
Uso: python3 tools/make_models.py   (precisa só de numpy). Frente do modelo = +Z, pés em y=0."""
import json, math, struct, os
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models")

def rot(rx=0, ry=0, rz=0):
    cx, sx = math.cos(rx), math.sin(rx); cy, sy = math.cos(ry), math.sin(ry); cz, sz = math.cos(rz), math.sin(rz)
    X = np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]]); Y = np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]]); Z = np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
    return Y @ X @ Z

def quat(axis, ang):
    v = {"x": (1,0,0), "y": (0,1,0), "z": (0,0,1)}[axis]
    s = math.sin(ang/2)
    return [v[0]*s, v[1]*s, v[2]*s, math.cos(ang/2)]

def _place(tris, at, r):
    R = rot(*[math.radians(a) for a in r])
    return tris @ R.T + np.array(at)

def ball(color, at, size, r=(0,0,0), seg=10, rings=7, glow=False, dome=False):
    def p(i, j):
        t = math.pi*(j/rings)*(0.5 if dome else 1.0); a = 2*math.pi*i/seg
        return [math.sin(t)*math.cos(a)*size[0], math.cos(t)*size[1], math.sin(t)*math.sin(a)*size[2]]
    tris = []
    for j in range(rings):
        for i in range(seg):
            a, b, c, d = p(i,j), p(i+1,j), p(i+1,j+1), p(i,j+1)
            if j > 0: tris.append([a,b,c])
            if j < rings-1 or dome: tris.append([a,c,d])
    return (color, glow, _place(np.array(tris), at, r))

def cone(color, at, radius, height, r=(0,0,0), seg=7, top=0.0, glow=False):
    tris = []
    for i in range(seg):
        a0, a1 = 2*math.pi*i/seg, 2*math.pi*(i+1)/seg
        b0 = [radius*math.cos(a0), 0, radius*math.sin(a0)]; b1 = [radius*math.cos(a1), 0, radius*math.sin(a1)]
        t0 = [top*math.cos(a0), height, top*math.sin(a0)]; t1 = [top*math.cos(a1), height, top*math.sin(a1)]
        tris.append([b0, t0, b1])
        if top > 0: tris.append([b1, t0, t1]); tris.append([[0,height,0], t1, t0])
        tris.append([[0,0,0], b0, b1])
    return (color, glow, _place(np.array(tris), at, r))

class Part:
    """Nó animável: pivô + formas relativas ao pivô."""
    def __init__(self, name, pivot, shapes, children=()):
        self.name, self.pivot, self.shapes, self.children = name, pivot, shapes, list(children)

def write_glb(path, root, anims):
    bin_ = bytearray(); views = []; accessors = []; meshes = []; nodes = []; materials = []; mat_ids = {}
    def acc(arr, kind, minmax=False):
        data = np.asarray(arr, dtype=np.float32)
        while len(bin_) % 4: bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": data.nbytes}); bin_.extend(data.tobytes())
        a = {"bufferView": len(views)-1, "componentType": 5126, "count": len(data), "type": kind}
        if minmax:
            flat = data.reshape(len(data), -1); a["min"] = flat.min(0).tolist(); a["max"] = flat.max(0).tolist()
        accessors.append(a); return len(accessors)-1
    def material(color, glow):
        key = (tuple(color), glow)
        if key not in mat_ids:
            lin = [c ** 2.2 for c in color]
            m = {"pbrMetallicRoughness": {"baseColorFactor": lin+[1.0], "metallicFactor": 0.0, "roughnessFactor": 0.85}, "doubleSided": True}
            if glow: m["emissiveFactor"] = [c*0.5 for c in lin]
            mat_ids[key] = len(materials); materials.append(m)
        return mat_ids[key]
    names = {}
    def add(part, parent_pivot):
        idx = len(nodes); node = {"name": part.name, "translation": [float(a-b) for a,b in zip(part.pivot, parent_pivot)]}
        nodes.append(node); names[part.name] = (idx, node["translation"])
        grouped = {}
        for color, glow, tris in part.shapes:
            grouped.setdefault(material(color, glow), []).append(tris)
        prims = []
        for mat, lst in grouped.items():
            tris = np.concatenate(lst).astype(np.float32)
            n = np.cross(tris[:,1]-tris[:,0], tris[:,2]-tris[:,0])
            length = np.linalg.norm(n, axis=1, keepdims=True); keep = length[:,0] > 1e-9
            tris, n = tris[keep], n[keep] / length[keep]
            # normais apontando para fora do centro de cada forma
            prims.append({"attributes": {"POSITION": acc(tris.reshape(-1,3), "VEC3", True), "NORMAL": acc(np.repeat(n,3,axis=0), "VEC3")}, "material": mat})
        if prims:
            node["mesh"] = len(meshes); meshes.append({"primitives": prims})
        kids = [add(c, part.pivot) for c in part.children]
        if kids: node["children"] = kids
        return idx
    add(root, (0,0,0))
    animations = []
    for anim_name, (duration, tracks) in anims.items():
        samplers, channels = [], []
        for node_name, prop, fn in tracks:
            if node_name not in names: continue
            idx, base = names[node_name]
            times = np.linspace(0, duration, 17)
            values = []
            for t in times:
                phase = 2*math.pi*t/duration
                if prop == "translation": values.append([base[0], base[1]+fn(phase), base[2]])
                else: values.append(quat(*fn(phase)))
            samplers.append({"input": acc(times, "SCALAR", True), "output": acc(values, "VEC3" if prop == "translation" else "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers)-1, "target": {"node": idx, "path": prop}})
        animations.append({"name": anim_name, "samplers": samplers, "channels": channels})
    gltf = {"asset": {"version": "2.0", "generator": "aetheris make_models"}, "scene": 0, "scenes": [{"nodes": [0]}],
            "nodes": nodes, "meshes": meshes, "materials": materials, "accessors": accessors, "bufferViews": views,
            "buffers": [{"byteLength": len(bin_)}], "animations": animations}
    js = json.dumps(gltf, separators=(",",":")).encode(); js += b" " * (-len(js) % 4); bin_.extend(b"\0" * (-len(bin_) % 4))
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12+8+len(js)+8+len(bin_)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack("<II", len(bin_), 0x004E4942)); f.write(bytes(bin_))

WHITE=(0.97,0.97,0.95); BLACK=(0.06,0.06,0.09)

def eyes(x, y, z, s=0.07):
    out = []
    for side in (-1,1):
        out += [ball(WHITE,(side*x,y,z),(s,s*1.15,s*0.7)), ball(BLACK,(side*x,y,z+s*0.55),(s*0.55,s*0.7,s*0.4))]
    return out

def standard_anims(bob=0.04, legs=(), wings=(), tails=(), float_h=0.0):
    out = {}
    for name, dur, speed in (("idle", 1.8, 0.3), ("walk", 0.7, 1.0)):
        tr = [("body", "translation", lambda p, a=bob*(1 if name=="idle" else 1.6)+float_h: a*math.sin(p)),
              ("head", "rotation", lambda p, a=0.07: ("x", a*math.sin(p+0.8)))]
        for i, leg in enumerate(legs):
            off = 0 if i in (0,3) else math.pi
            tr.append((leg, "rotation", lambda p, o=off, a=0.65*speed if name=="walk" else 0.0: ("x", a*math.sin(p+o))))
        for i, w in enumerate(wings):
            side = -1 if i == 0 else 1
            tr.append((w, "rotation", lambda p, s=side, a=0.25+0.35*speed: ("z", s*a*math.sin(p))))
        for i, t in enumerate(tails):
            tr.append((t, "rotation", lambda p, i=i: ("y", 0.3*math.sin(p+i*1.3))))
        out[name] = (dur, tr)
    return out

def quad_legs(color, paw, x, zf, zb, h, rad):
    names = ["leg_fl","leg_fr","leg_bl","leg_br"]
    spots = [(x,zf),(-x,zf),(x,zb),(-x,zb)]
    return [Part(n,(px,h,pz),[cone(color,(0,-h+0.05,0),rad*0.8,h,top=rad), ball(paw,(0,-h+0.07,0.04),(rad*1.15,0.07,rad*1.35))]) for n,(px,pz) in zip(names,spots)], names

def fox(evolved):
    main = (0.8,0.12,0.08) if evolved else (0.95,0.42,0.13); belly=(1.0,0.86,0.62); dark=(0.25,0.08,0.06); flame=(1.0,0.78,0.1); hot=(1.0,0.45,0.05)
    legs, ln = quad_legs(main, dark, 0.22, 0.3, -0.3, 0.45, 0.1)
    head = [ball(main,(0,0.18,0.12),(0.34,0.3,0.3)), ball(belly,(0,0.08,0.36),(0.2,0.13,0.18)), ball(BLACK,(0,0.12,0.54),(0.05,0.04,0.04))] + eyes(0.14,0.24,0.36)
    for s in (-1,1):
        head += [cone(main,(s*0.2,0.36,0.08),0.13,0.42 if evolved else 0.34,r=(0,0,-s*22),seg=4), cone(dark,(s*0.2,0.38,0.14),0.07,0.24,r=(0,0,-s*22),seg=4)]
    if evolved:
        for a in range(-2,3):
            head.append(cone(hot if a%2 else flame,(a*0.12,0.38,-0.02),0.08,0.4-abs(a)*0.06,r=(-35,0,-a*20),glow=True))
    tails = []
    for i,a in enumerate((-38,0,38) if evolved else (0,)):
        tails.append(Part(f"tail{i}",(0,0.62,-0.42),[ball(main,(0,0.14,-0.28),(0.18,0.18,0.38),r=(28,0,0)), cone(flame,(0,0.28,-0.56),0.15,0.4,r=(-45,0,0),glow=True), cone(hot,(0,0.27,-0.54),0.17,0.2,r=(-45,0,0),glow=True)]))
        if a:  # abre as caudas laterais em leque
            tails[-1].shapes = [(c,g,t @ rot(0,math.radians(a),0).T) for c,g,t in tails[-1].shapes]
    body = Part("body",(0,0.6,0),[ball(main,(0,0,0),(0.34,0.3,0.5)), ball(belly,(0,-0.05,0.24),(0.26,0.24,0.28))], [Part("head",(0,0.18,0.38),head)])
    body.children += [Part(t.name,(0,0.04,-0.42),t.shapes) for t in tails]
    return Part("root",(0,0,0),[],[body]+legs), standard_anims(legs=ln, tails=[t.name for t in tails])

def turtle(evolved):
    skin = (0.12,0.42,0.75) if evolved else (0.3,0.7,0.95); shell = (0.2,0.27,0.45) if evolved else (0.12,0.45,0.85); rim=(0.95,0.88,0.65); coral=(0.98,0.42,0.5)
    legs, ln = quad_legs(skin, rim, 0.4, 0.32, -0.32, 0.3, 0.14)
    shapes = [ball(rim,(0,-0.02,0),(0.56,0.14,0.62)), ball(shell,(0,0.02,0),(0.52,0.48 if evolved else 0.4,0.58),dome=True,rings=4)]
    if evolved:
        for x,y,z,h in ((0,0.42,0,0.45),(0.28,0.3,0.15,0.32),(-0.26,0.3,-0.2,0.38),(-0.2,0.34,0.2,0.26),(0.22,0.3,-0.25,0.3)):
            shapes += [cone(coral,(x,y,z),0.09,h,r=(z*60,0,-x*60),top=0.04,glow=True), ball(coral,(x*1.18,y+h*0.9,z*1.18),(0.07,0.07,0.07))]
    else:
        for x,z in ((0,0),(0.24,0.2),(-0.24,0.2),(0.2,-0.26),(-0.2,-0.26)):
            shapes.append(ball(rim,(x,0.39-(x*x+z*z)*1.0,z),(0.09,0.05,0.09)))
    head = [ball(skin,(0,0.1,0.14),(0.27,0.25,0.27)), ball(rim,(0,0.0,0.32),(0.15,0.08,0.1))] + eyes(0.13,0.16,0.34)
    body = Part("body",(0,0.42,0),shapes,[Part("head",(0,0.05,0.52),head), Part("tail0",(0,0,-0.58),[cone(skin,(0,0,0),0.09,0.28,r=(-90,0,0))])])
    return Part("root",(0,0,0),[],[body]+legs), standard_anims(bob=0.025, legs=ln, tails=["tail0"])

def sprite(evolved):
    main = (0.8,0.32,0.72) if evolved else (0.3,0.8,0.4); leaf=(0.2,0.65,0.28); light=(0.85,0.97,0.7); petal=(1.0,0.62,0.82); gold=(1.0,0.85,0.2)
    head = [ball(main,(0,0.22,0),(0.32,0.3,0.3))] + eyes(0.13,0.24,0.26,0.08)
    if evolved:
        for i in range(7):
            a = 2*math.pi*i/7
            head.append(ball(petal,(math.cos(a)*0.3,0.46,math.sin(a)*0.3),(0.2,0.05,0.12),r=(0,-math.degrees(a),22)))
        head.append(ball(gold,(0,0.52,0),(0.14,0.1,0.14),glow=True))
    else:
        head += [cone(leaf,(0,0.48,0),0.03,0.2), ball(leaf,(0.13,0.68,0),(0.17,0.04,0.09),r=(0,0,25)), ball(leaf,(-0.13,0.68,0),(0.17,0.04,0.09),r=(0,0,-25))]
    shapes = [cone(main,(0,-0.36,0),0.3,0.5,top=0.12), ball(light,(0,-0.05,0.14),(0.14,0.18,0.1))]
    if evolved:
        for i in range(6):
            a = 2*math.pi*i/6
            shapes.append(cone(leaf,(math.cos(a)*0.2,-0.22,math.sin(a)*0.2),0.12,0.4,r=(180-math.sin(a)*35,0,math.cos(a)*35),seg=4))
    wings = []
    for n,s in (("wing_l",-1),("wing_r",1)):
        w = [ball(leaf,(s*0.32,0.12,0),(0.34,0.14,0.04),r=(0,0,s*28)), ball(light,(s*0.28,-0.08,0),(0.24,0.09,0.035),r=(0,0,-s*15))]
        wings.append(Part(n,(s*0.16,0.02,-0.12),w))
    body = Part("body",(0,0.75 if evolved else 0.68,0),shapes,[Part("head",(0,0.14,0),head)]+wings)
    return Part("root",(0,0,0),[],[body]), standard_anims(bob=0.08, wings=["wing_l","wing_r"])

def raptor(evolved):
    main = (0.5,0.48,0.42) if evolved else (0.8,0.74,0.52); wing=(0.35,0.33,0.3) if evolved else (0.62,0.55,0.38); beak=(0.98,0.68,0.12); rock=(0.3,0.28,0.26); belly=(0.95,0.92,0.8)
    head = [ball(main,(0,0.14,0.04),(0.28,0.26,0.27)), cone(beak,(0,0.1,0.26),0.11,0.28,r=(100,0,0),seg=4)] + eyes(0.13,0.2,0.26)
    for i in range(3):
        head.append(cone(rock if evolved else wing,(0,0.34-i*0.04,-0.02-i*0.1),0.07,0.34-i*0.05,r=(-35-i*20,0,0),seg=4))
    legs = []
    for n,s in (("leg_fl",1),("leg_fr",-1)):
        shp = [cone(beak,(0,-0.34,0),0.05,0.36,top=0.07)]
        for a in (-35,0,35):
            shp.append(cone(rock,(0,-0.32,0.02),0.045,0.22,r=(92,a,0),seg=4))
        legs.append(Part(n,(s*0.18,0.36,0),shp))
    wings = []
    for n,s in (("wing_l",-1),("wing_r",1)):
        w = [ball(wing,(s*0.3,0,-0.05),(0.36 if evolved else 0.26,0.08,0.24),r=(0,0,-s*20))]
        for i in range(3):
            w.append(cone(rock if evolved else main,(s*(0.4+i*0.08),-0.08-i*0.03,-0.12-i*0.08),0.06,0.34 if evolved else 0.24,r=(-70,0,-s*60),seg=4))
        wings.append(Part(n,(s*0.28,0.1,0),w))
    shapes = [ball(main,(0,0,0),(0.34,0.38,0.34)), ball(belly,(0,-0.04,0.18),(0.22,0.26,0.18))]
    if evolved:
        for x,y,z in ((0.2,0.28,-0.1),(-0.2,0.28,-0.1),(0,0.3,-0.2)):
            shapes.append(cone(rock,(x,y,z),0.14,0.34,r=(-30,0,-x*100),seg=5))
    tail = [cone(wing,(0,0,0),0.16,0.45,r=(-105,0,0),seg=4)]
    body = Part("body",(0,0.7,0),shapes,[Part("head",(0,0.3,0.14),head), Part("tail0",(0,-0.08,-0.28),tail)]+wings)
    return Part("root",(0,0,0),[],[body]+legs), standard_anims(legs=["leg_fl","leg_fr"], wings=["wing_l","wing_r"], tails=["tail0"])

def human(cloth, accent):
    skin=(0.93,0.72,0.55); hair=(0.22,0.12,0.07); pants=(0.16,0.18,0.28)
    head = [ball(skin,(0,0.2,0),(0.23,0.23,0.22)), ball(hair,(0,0.25,-0.03),(0.25,0.22,0.25),dome=True,rings=4), ball(accent,(0,0.34,0.02),(0.26,0.1,0.26),dome=True,rings=3), ball(accent,(0,0.34,0.24),(0.17,0.025,0.12))]
    head += [ball(BLACK,(s*0.08,0.2,0.21),(0.03,0.04,0.02)) for s in (-1,1)]
    limbs = []
    for n,s in (("leg_fl",1),("leg_fr",-1)):
        limbs.append(Part(n,(s*0.13,0.62,0),[cone(pants,(0,-0.55,0),0.085,0.56,top=0.11), ball(hair,(0,-0.56,0.05),(0.11,0.08,0.16))]))
    arms = []
    for n,s in (("leg_bl",1),("leg_br",-1)):  # braços balançam invertidos em relação às pernas
        arms.append(Part(n,(s*0.31,0.4,0),[cone(cloth,(0,-0.34,0),0.065,0.36,top=0.085), ball(skin,(0,-0.38,0),(0.07,0.08,0.07))]))
    shapes = [cone(cloth,(0,-0.03,0),0.24,0.5,top=0.22,seg=8), ball(cloth,(0,0.44,0),(0.25,0.1,0.22)), cone(accent,(0,-0.04,0),0.255,0.09,top=0.255,seg=8), ball(accent,(0,0.22,-0.24),(0.18,0.22,0.12))]
    body = Part("body",(0,0.64,0),shapes,[Part("head",(0,0.5,0),head)]+arms)
    return Part("root",(0,0,0),[],[body]+limbs), standard_anims(bob=0.015, legs=["leg_fl","leg_fr","leg_bl","leg_br"])

MODELS = {"ignisfox": lambda: fox(False), "pyrovulp": lambda: fox(True), "marishell": lambda: turtle(False), "coraltort": lambda: turtle(True),
          "sylphling": lambda: sprite(False), "floravale": lambda: sprite(True), "brisaclaw": lambda: raptor(False), "galeroc": lambda: raptor(True),
          "player": lambda: human((0.16,0.45,0.85),(0.25,0.85,0.8)), "nina": lambda: human((0.95,0.75,0.2),(0.9,0.35,0.3)),
          "bruno": lambda: human((0.45,0.28,0.12),(0.3,0.55,0.25)), "dara": lambda: human((0.55,0.1,0.35),(0.98,0.55,0.2))}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in MODELS.items():
        write_glb(os.path.join(OUT, name + ".glb"), *fn())
    print("modelos gerados:", len(MODELS))
