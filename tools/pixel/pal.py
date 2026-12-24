"""月见调色板：小家新手村全部像素素材只许用这里的颜色。

规则：
- 每条色阶从暗到亮排列。暗部偏冷偏紫，亮部偏暖偏黄（色相偏移），不要纯灰阶。
- 描边不用纯黑，用 INK。
- 光从左上来。
- check() 在出图时强制检查：混进一个色板外的颜色、或出现半透明像素，就直接报错。
"""
from pathlib import Path

RAMPS = {
    "ink":     ["17151f", "241f2c"],
    "grass":   ["1d2b29", "283d33", "36513a", "4a663f", "647d48", "86985a", "aab273"],
    "leaf":    ["141f1d", "1d2e27", "29402f", "3a5735", "51703e", "6f8a4c", "93a660"],
    "moss":    ["3d4a2c", "5a6534", "7d8240"],
    "dirt":    ["2e2224", "46302b", "624232", "7f593d", "9c774f", "b99566", "d3b585"],
    "wood":    ["261b1d", "3d2a26", "573a2f", "72503a", "8f6a48", "ad8a5e", "c9a97a"],
    "bark":    ["1f1a1f", "33282a", "4a3832", "66503f"],
    "stone":   ["1f2029", "2e2f3a", "434350", "5c5b66", "7a7780", "9b968f", "bdb6a7"],
    "water":   ["101b2e", "15253e", "1c3250", "254364", "33597b", "4a7393", "6a93ab", "9dbdc4", "d7e6dc"],
    "skin":    ["3e2628", "6b4038", "9c6350", "c98a6a", "e6b48c", "f5d3ad"],
    "hairm":   ["1a1416", "2c201f", "443027", "5e4331"],
    "hairf":   ["1c1517", "31231f", "4b3428", "694a35", "86603f"],
    "jacket":  ["1e2722", "2c3b2f", "3f5340", "566e50", "728a61"],
    "cream":   ["4a4448", "71675f", "9c8f7d", "c4b69b", "e3d7bc", "f4ecd8"],
    "denim":   ["1f2230", "2c3144", "3f4660", "56607c"],
    "boot":    ["231a1b", "3b2924", "56392c"],
    "warm":    ["5c2621", "8c3a26", "bd5a2c", "e08a3c", "f4b85c", "ffe08f", "fff4cf"],
    "moon":    ["e9e6d8", "fbf8ee"],
    "flower":  ["8a6f8f", "b49abd", "d8c6dc", "f1ecef", "e7c86a"],
    "reed":    ["3f2f26", "6a4a32", "93693f"],
    "lily":    ["1f3a2e", "2f5338", "467046", "679055"],
    "paper":   ["3a2e2b", "5e4a3c", "8a7258", "b89f7c", "d8c4a0", "ebdcbd", "f6eedb"],
    "cloth":   ["2a2e3a", "3b4257", "52607a"],
    "ribbon":  ["5e2531", "8d3a43", "b45a55"],
    "gold":    ["7a5a2a", "b08a3e", "dcb760", "f3dc94"],
}

HEX = []
for ramp in RAMPS.values():
    for h in ramp:
        if h not in HEX:
            HEX.append(h)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def c(ramp, i, a=255):
    """取色：c('grass', 3) -> RGBA。i 可以是负数，-1 表示最亮。"""
    return rgb(RAMPS[ramp][i]) + (a,)


ALLOWED = {rgb(h) for h in HEX}
CLEAR = (0, 0, 0, 0)


def check(img, name):
    img = img.convert("RGBA")
    bad = set()
    for px in img.getdata():
        if px[3] == 0:
            continue
        if px[3] != 255:
            raise SystemExit(f"{name}: 有半透明像素 {px}")
        if px[:3] not in ALLOWED:
            bad.add(px[:3])
    if bad:
        raise SystemExit(f"{name}: {len(bad)} 个色板外颜色，例如 {list(bad)[:4]}")


def save(img, path, name=None):
    check(img, name or str(path))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def write_hex(path):
    Path(path).write_text("\n".join(HEX) + "\n")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    write_hex(root / "art/moonlit-palette.hex")
    print(len(HEX), "colours")
