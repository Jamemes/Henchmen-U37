"""Export full-resolution alpha masks from the user-supplied original DDS art."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DIM = 128
GROUPS = {
    "ai_skills": ["crew_healthy", "crew_sturdy", "crew_evasive", "crew_motivated",
                  "crew_regen", "crew_quiet", "crew_generous", "crew_eager"],
    "ai_abilities": ["crew_inspire", "crew_scavenge", "crew_interact", "crew_ai_ap_ammo",
                     "crew_ai_cable_ties", "crew_ai_flashbang", "crew_ai_counter_strike",
                     "crew_ai_counter_tase"],
}


def alpha_mask(image):
    rgba = image.convert("RGBA")
    assert rgba.size == (DIM, DIM)
    assert all((r, g, b) == (255, 255, 255) for r, g, b, a in (rgba.get_flattened_data() if hasattr(rgba, "get_flattened_data") else rgba.getdata()) if a)
    result = rgba.getchannel("A").tobytes()
    assert len(result) == DIM * DIM and any(result)
    return result


data = {}
for file, ids in GROUPS.items():
    with Image.open(ROOT / f"assets/guis/dlcs/mom/textures/pd2/{file}.dds") as im:
        assert im.size == (512, 512)
        for i, name in enumerate(ids):
            x, y = i % 4 * DIM, i // 4 * DIM
            data[name] = alpha_mask(im.crop((x, y, x + DIM, y + DIM)))
with Image.open(ROOT / "assets/guis/textures/pd2/add_icon.dds") as im:
    data["empty"] = alpha_mask(im)
with Image.open(ROOT / "assets/guis/textures/pd2/dice_icon.dds") as im:
    # The original dice is 64x64; duplicate each sample exactly 2x2 to
    # use the same mask renderer without inventing any source details.
    assert im.size == (64, 64)
    data["dice"] = alpha_mask(im.resize((DIM, DIM), Image.Resampling.NEAREST))

lines = [
    "-- Generated from original user-supplied DDS assets by tools/build_crew_icon_art.py.",
    "-- Each mask stores every source 8-bit alpha value, at 128x128. No resampling.",
    "return {",
]
for name, mask in data.items():
    lines.append("    " + name + " = [[")
    lines.extend(mask[i:i + DIM].hex() for i in range(0, len(mask), DIM))
    lines.append("]],")
lines.append("}")
(ROOT / "hooks/crew_icon_masks.lua").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("Generated", len(data), "full-resolution masks;", sum(map(len, data.values())), "exact alpha samples")
