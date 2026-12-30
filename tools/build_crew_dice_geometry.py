"""Embed the original 64x64 white-alpha dice as exact coalesced GUI rectangles."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
with Image.open(root / "assets/guis/textures/pd2/dice_icon.dds") as src:
    rgba = src.convert("RGBA")
    assert rgba.size == (64, 64)
    assert all((r, g, b) == (255, 255, 255) for r, g, b, a in (rgba.get_flattened_data() if hasattr(rgba, "get_flattened_data") else rgba.getdata()) if a)
    pixels = rgba.getchannel("A").tobytes()

rects, active = [], {}
for y in range(64):
    row = {}
    x = 0
    while x < 64:
        v = pixels[y * 64 + x]
        start = x
        x += 1
        while x < 64 and pixels[y * 64 + x] == v:
            x += 1
        if v:
            key = start, x - start, v
            row[key] = active.pop(key, (start, y, x - start, 0, v))
    rects.extend(active.values())
    active = {k: (r[0], r[1], r[2], r[3] + 1, r[4]) for k, r in row.items()}
rects.extend(active.values())
rects.sort(key=lambda v: (v[1], v[0]))

reconstructed = bytearray(4096)
for x, y, w, h, a in rects:
    for py in range(y, y + h):
        for px in range(x, x + w):
            k = py * 64 + px
            assert not reconstructed[k]
            reconstructed[k] = a
assert reconstructed == pixels
# A test-only fixture keeps exact source-pixel verification independent
# from the runtime mask atlas and is not packaged with the mod.
fixture = root / "tests/fixtures/dice_alpha.hex"
fixture.parent.mkdir(parents=True, exist_ok=True)
fixture.write_text("\n".join(pixels[i:i+64].hex() for i in range(0, len(pixels), 64)) + "\n", encoding="utf-8")

lines = ["-- BEGIN GENERATED ORIGINAL DICE GEOMETRY",
         "-- Original user-supplied dice_icon.dds, exact 8-bit source alpha.",
         "local _hu37_dice_runs = {"]
for i in range(0, len(rects), 12):
    lines.append("    " + ",".join(str(v) for r in rects[i:i+12] for v in r) + ",")
lines += ["}", "-- END GENERATED ORIGINAL DICE GEOMETRY"]
p = root / "hooks/crewmanagementgui.lua"
s = p.read_text(encoding="utf-8")
start = s.index("-- BEGIN GENERATED ORIGINAL DICE GEOMETRY")
end = s.index("-- END GENERATED ORIGINAL DICE GEOMETRY", start) + len("-- END GENERATED ORIGINAL DICE GEOMETRY")
p.write_text(s[:start] + "\n".join(lines) + s[end:], encoding="utf-8")
print("Embedded", len(rects), "nonoverlapping exact-alpha rectangles")
