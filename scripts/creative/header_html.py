import sys, json

L = {
 "sv": dict(title="Släktträd", tag="Bygg ditt släktträd.<br>Samla XP. Upptäck din historia.",
   chips=["Intervjua mormor","Lås upp märken","Allt stannar på telefonen"], level="Nivå 4 · Släktdetektiv",
   xp="+25 XP", toast="Nytt minne sparat",
   g1=[("Birgitta","Mormor","#FF7A59"),("Lars","Morfar","#5B8DEF"),("?","Farmor?",None),("Sven","Farfar","#5B8DEF")],
   g2=[("Anna","Mamma","#FF7A59"),("Johan","Pappa","#5B8DEF")], g3=[("Elsa","Jag","#FFB830"),("Oskar","Bror","#5B8DEF")]),
 "no": dict(title="Slektstre", tag="Bygg slektstreet ditt.<br>Samle XP. Oppdag historien din.",
   chips=["Intervju bestemor","Lås opp merker","Alt blir på telefonen"], level="Nivå 4 · Slektsdetektiv",
   xp="+25 XP", toast="Nytt minne lagret",
   g1=[("Solveig","Mormor","#FF7A59"),("Arne","Morfar","#5B8DEF"),("?","Farmor?",None),("Knut","Farfar","#5B8DEF")],
   g2=[("Kari","Mamma","#FF7A59"),("Ola","Pappa","#5B8DEF")], g3=[("Ingrid","Meg","#FFB830"),("Jonas","Bror","#5B8DEF")]),
 "en-US": dict(title="Släktträd", tag="Build your family tree.<br>Earn XP. Discover your story.",
   chips=["Interview grandma","Unlock badges","Stays on your phone"], level="Level 4 · Family detective",
   xp="+25 XP", toast="New memory saved",
   g1=[("Margaret","Grandma","#FF7A59"),("Robert","Grandpa","#5B8DEF"),("?","Grandma?",None),("David","Grandpa","#5B8DEF")],
   g2=[("Sarah","Mom","#FF7A59"),("James","Dad","#5B8DEF")], g3=[("Emma","Me","#FFB830"),("Noah","Brother","#5B8DEF")]),
}

def node(x, y, name, role, color, r=78):
    if color is None:
        return f'''<g><circle cx="{x}" cy="{y}" r="{r}" fill="#FFF4EF" stroke="#FF7A59" stroke-width="6" stroke-dasharray="16 12"/>
<text x="{x}" y="{y+22}" text-anchor="middle" font-size="64" font-weight="800" fill="#FF7A59">+</text>
<text x="{x}" y="{y+r+56}" text-anchor="middle" font-size="34" font-weight="600" fill="#FF7A59">{role}</text></g>'''
    ini = name[0]
    return f'''<g><circle cx="{x}" cy="{y}" r="{r}" fill="{color}"/>
<text x="{x}" y="{y+24}" text-anchor="middle" font-size="68" font-weight="800" fill="#fff">{ini}</text>
<text x="{x}" y="{y+r+52}" text-anchor="middle" font-size="36" font-weight="700" fill="#13261F">{name}</text>
<text x="{x}" y="{y+r+94}" text-anchor="middle" font-size="30" font-weight="500" fill="#6B7A73">{role}</text></g>'''

def tree(d):
    W, H = 1060, 1080
    g1x = [130, 380, 680, 930]; g2x = [255, 805]; g3x = [420, 640]
    y1, y2, y3 = 150, 520, 890
    lines = []
    def link(x1,y1_,x2,y2_, dashed=False):
        mid=(y1_+y2_)/2
        da = 'stroke-dasharray="14 12" stroke="#FF7A59"' if dashed else 'stroke="#C9D8D0"'
        return f'<path d="M{x1},{y1_+80} C{x1},{mid} {x2},{mid} {x2},{y2_-80}" fill="none" stroke-width="7" {da} stroke-linecap="round"/>'
    lines += [link(g1x[0],y1,g2x[0],y2), link(g1x[1],y1,g2x[0],y2), link(g1x[2],y1,g2x[1],y2,True), link(g1x[3],y1,g2x[1],y2)]
    for p in g2x:
        for c in g3x: lines.append(link(p,y2,c,y3))
    nodes = [node(x,y1,*n) for x,n in zip(g1x,d["g1"])] + [node(x,y2,*n) for x,n in zip(g2x,d["g2"])] + [node(x,y3,*n, r=90) for x,n in zip(g3x,d["g3"])]
    return f'<svg width="880" height="897" viewBox="0 0 {W} {H}" font-family="Inter">{"".join(lines)}{"".join(nodes)}</svg>'

def html(d):
    chips = "".join(f'<div class="chip"><span></span>{c}</div>' for c in d["chips"])
    return f'''<!DOCTYPE html><html><head><style>
*{{margin:0;box-sizing:border-box}}
body{{width:2622px;height:1475px;overflow:hidden;font-family:Inter,sans-serif;
 background:radial-gradient(1400px 900px at 78% 40%, #2C8A66 0%, #1F6B4F 45%, #164F3A 100%);position:relative}}
.leaf{{position:absolute;border-radius:0 100% 0 100%;background:rgba(255,255,255,.05)}}
.left{{position:absolute;left:380px;top:290px;width:900px}}
.level{{display:inline-flex;align-items:center;gap:16px;background:#FFB830;color:#13261F;font-weight:800;font-size:38px;padding:16px 30px;border-radius:999px}}
.level i{{width:22px;height:22px;border-radius:50%;background:#13261F;display:block}}
h1{{font-family:"Inter Display",Inter;font-size:170px;line-height:1;color:#fff;letter-spacing:-6px;margin:44px 0 28px;font-weight:800}}
p{{font-size:56px;line-height:1.25;color:#F6F4EE;font-weight:500}}
.chips{{display:flex;flex-wrap:wrap;gap:20px;margin-top:56px}}
.chip{{display:flex;align-items:center;gap:16px;background:rgba(255,255,255,.12);border:2px solid rgba(255,255,255,.18);color:#fff;font-size:38px;font-weight:600;padding:18px 30px;border-radius:999px}}
.chip span{{width:18px;height:18px;border-radius:50%;background:#FFB830}}
.card{{position:absolute;left:1330px;top:270px;width:920px;height:940px;background:#F6F4EE;border-radius:90px;box-shadow:0 60px 120px rgba(0,0,0,.28);padding:10px 20px}}
.toast{{position:absolute;left:380px;top:1020px;background:#fff;border-radius:40px;padding:26px 40px;display:flex;align-items:center;gap:26px;box-shadow:0 30px 60px rgba(0,0,0,.22)}}
.toast b{{background:#FFB830;color:#13261F;font-size:44px;font-weight:800;padding:12px 24px;border-radius:24px}}
.toast span{{font-size:40px;font-weight:700;color:#13261F}}
.badge{{position:absolute;left:2150px;top:220px;width:150px;height:150px;border-radius:50%;background:#FF7A59;box-shadow:0 30px 60px rgba(0,0,0,.25);display:grid;place-items:center}}
.badge div{{width:84px;height:84px;background:#fff;clip-path:polygon(50% 0,61% 35%,98% 35%,68% 57%,79% 91%,50% 70%,21% 91%,32% 57%,2% 35%,39% 35%)}}
</style></head><body>
<div class="leaf" style="width:520px;height:520px;left:-160px;top:-180px"></div>
<div class="leaf" style="width:380px;height:380px;left:1050px;top:1250px"></div>
<div class="leaf" style="width:300px;height:300px;left:2450px;top:1180px"></div>
<div class="left"><div class="level"><i></i>{d["level"]}</div><h1>{d["title"]}</h1><p>{d["tag"]}</p><div class="chips">{chips}</div></div>
<div class="card">{tree(d)}</div>
<div class="badge"><div></div></div>
<div class="toast"><b>{d["xp"]}</b><span>{d["toast"]}</span></div>
</body></html>'''

out = sys.argv[1]
for loc, d in L.items():
    open(f"{out}/{loc}.html","w").write(html(d))
