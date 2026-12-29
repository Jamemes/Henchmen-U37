"""Build texture-independent GUI rectangle runs from the original white-alpha DDS art."""
from pathlib import Path
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
DIM=48
LEVELS=7
groups={
    "ai_skills": ["crew_healthy","crew_sturdy","crew_evasive","crew_motivated","crew_regen","crew_quiet","crew_generous","crew_eager"],
    "ai_abilities": ["crew_inspire","crew_scavenge","crew_interact","crew_ai_ap_ammo","crew_ai_cable_ties","crew_ai_flashbang","crew_ai_counter_strike","crew_ai_counter_tase"]
}
def rectangles(image):
    rgba=image.convert("RGBA")
    assert all((r,g,b)==(255,255,255) for r,g,b,a in rgba.get_flattened_data() if a)
    mask=rgba.getchannel("A").resize((DIM,DIM),Image.Resampling.LANCZOS)
    q=[round(p*LEVELS/255) for p in mask.get_flattened_data()]
    active={}
    output=[]
    for y in range(DIM):
        runs={}
        x=0
        while x<DIM:
            v=q[y*DIM+x];start=x;x+=1
            while x<DIM and q[y*DIM+x]==v:x+=1
            key=(start,x-start,v)
            if v:runs[key]=active.pop(key,(start,y,x-start,0,v))
        output.extend(active.values())
        active={key:(r[0],r[1],r[2],r[3]+1,r[4]) for key,r in runs.items()}
    output.extend(active.values())
    # No overlap, every quantized pixel reconstructed exactly.
    reconstructed=[0]*(DIM*DIM)
    for x,y,w,h,a in output:
        for py in range(y,y+h):
            for px in range(x,x+w):
                k=py*DIM+px
                assert not reconstructed[k]
                reconstructed[k]=a
    assert reconstructed==q and any(q)
    return output

data={}
for file,ids in groups.items():
    im=Image.open(ROOT/f"assets/guis/dlcs/mom/textures/pd2/{file}.dds")
    for i,name in enumerate(ids):
        x,y=i%4*128,i//4*128
        data[name]=rectangles(im.crop((x,y,x+128,y+128)))
data["empty"]=rectangles(Image.open(ROOT/"assets/guis/textures/pd2/add_icon.dds"))
lines=["-- Generated from the user-supplied original DDS alpha masks by tools/build_crew_icon_art.py.",
       "-- Each 48x48 icon is encoded as nonoverlapping white rectangles: x,y,w,h,alpha (0..7).",
       "HenchmenU37 = HenchmenU37 or {}", "local art = {"]
for name,rects in data.items():
    lines.append("    "+name+" = {")
    for i in range(0,len(rects),12):
        lines.append("        "+",".join(str(v) for rect in rects[i:i+12] for v in rect)+",")
    lines.append("    },")
lines.extend(["}", "", "function HenchmenU37.has_crew_art(id)", "    return art[id] ~= nil", "end", "",
"""-- Render actual source art with U37's native solid GUI rectangles. No DB
-- registration, TextureCache, shader sampling or atlas coordinates are used.
function HenchmenU37.create_crew_art(parent, id, size, layer)
    local pixels = art[id]
    if not pixels or not parent or type(size) ~= "number" or size <= 0 then return nil end
    local icon
    local ok, err = pcall(function()
        icon = parent:panel({name = "hu37_crew_art", w = size, h = size, layer = layer or 1})
        icon:set_center(parent:w() / 2, parent:h() / 2)
        local unit = size / 48
        for i = 1, #pixels, 5 do
            icon:rect({
                x = pixels[i] * unit, y = pixels[i + 1] * unit,
                w = pixels[i + 2] * unit, h = pixels[i + 3] * unit,
                color = Color.white, alpha = pixels[i + 4] / 7,
                blend_mode = "normal"
            })
        end
    end)
    if ok then return icon end
    if icon then pcall(function() parent:remove(icon) end) end
    if Application and Application.error then
        Application:error("[HenchmenU37] Crew art render failed", tostring(id), tostring(err))
    end
    return nil
end
"""])
(ROOT/"hooks/crew_icon_art.lua").write_text("\n".join(lines),encoding="utf-8")
print("Generated", len(data), "icons;", sum(map(len,data.values())), "merged rects")
