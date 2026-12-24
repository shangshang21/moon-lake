"""两个人：风（短发、苔绿外套、深色长裤）和月（长发、奶油色开衫、玫瑰色长裙）。

“纸娃娃”画法：头、身体、手臂、腿是分开的部件，每个部件按自己的形状算明暗
（光从左上来），组合好以后整体描一圈边。走路时腿真的迈开、手臂真的摆、身体上下起伏；
同一套部件出所有帧，所以每一帧比例一致。

精灵表：每格 32×64，脚底在第 62 行，6 列 6 行。
  第 0 行：朝下走 6 帧      第 1 行：朝上走 6 帧      第 2 行：朝右走 6 帧（朝左翻转）
  第 3 行：站立呼吸（下 0-1、上 2-3、右 4-5）
  第 4 行：坐在长椅上的背影：0/1 呼吸，2/3/4/5 头慢慢靠过去
  第 5 行：靠着时的呼吸 0/1
"""
import math
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import ellipse_points

ROOT = Path(__file__).resolve().parents[2]
CW, CH = 32, 64
FOOT = 62

STYLE = {
    "hero": {"hair": "hairm", "top": "jacket", "inner": ("cream", 4), "legs": "denim", "skirt": None, "long_hair": False},
    "moon": {"hair": "hairf", "top": "cream", "inner": ("flower", 1), "legs": "denim", "skirt": "ribbon", "long_hair": True},
}


class Doll:
    def __init__(self):
        self.img = Image.new("RGBA", (CW, CH), CLEAR)
        self.px = self.img.load()

    def set(self, x, y, col):
        x, y = int(x), int(y)
        if 0 <= x < CW and 0 <= y < CH:
            self.px[x, y] = col

    def get(self, x, y):
        if 0 <= x < CW and 0 <= y < CH:
            return self.px[x, y]
        return CLEAR

    def cylinder(self, x0, x1, y0, y1, ramp, lo=1, hi=4, top_hi=True):
        """竖着的圆柱明暗：左亮右暗，顶上一行再亮一格。"""
        n = len(pal.RAMPS[ramp])
        for y in range(int(y0), int(y1)):
            for x in range(int(x0), int(x1)):
                u = (x - x0 + 0.5) / max(1, (x1 - x0))
                idx = hi if u < 0.3 else (hi - 1 if u < 0.62 else (lo + 1 if u < 0.85 else lo))
                if top_hi and y == int(y0):
                    idx = min(n - 1, idx + 1)
                self.set(x, y, c(ramp, max(0, min(n - 1, idx))))

    def capsule(self, ax, ay, bx, by, r, ramp, lo=1, hi=4):
        """斜着的手臂、腿：两端圆头的粗线，按法线方向算左亮右暗。"""
        dx, dy = bx - ax, by - ay
        L2 = dx * dx + dy * dy or 1
        nx, ny = -dy, dx
        nl = math.hypot(nx, ny) or 1
        nx, ny = nx / nl, ny / nl
        n = len(pal.RAMPS[ramp])
        for y in range(int(min(ay, by) - r - 1), int(max(ay, by) + r + 2)):
            for x in range(int(min(ax, bx) - r - 1), int(max(ax, bx) + r + 2)):
                px_, py_ = x + 0.5, y + 0.5
                t = max(0, min(1, ((px_ - ax) * dx + (py_ - ay) * dy) / L2))
                qx, qy = ax + dx * t, ay + dy * t
                d = math.hypot(px_ - qx, py_ - qy)
                if d <= r:
                    side = ((px_ - qx) * nx + (py_ - qy) * ny) / r   # -1..1 横截面位置
                    if nx < 0:
                        side = -side
                    idx = hi if side < -0.35 else (hi - 1 if side < 0.35 else lo)
                    self.set(x, y, c(ramp, max(0, min(n - 1, idx))))

    def outline(self, col=None):
        col = col or c("ink", 1)
        src = [[self.px[x, y][3] > 0 for x in range(CW)] for y in range(CH)]
        for y in range(CH):
            for x in range(CW):
                if src[y][x]:
                    continue
                for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + ddx, y + ddy
                    if 0 <= nx < CW and 0 <= ny < CH and src[ny][nx]:
                        self.px[x, y] = col
                        break


# ---------------------------------------------------------------- 部件

def head_front(d, st, cx, cy, back=False):
    """正面/背面的头：脸、头发、眼睛、腮红。cx, cy 是头的中心。"""
    hair = st["hair"]
    # 脸
    for x, y in ellipse_points(cx + 0.5, cy + 1, 8.6, 9.2):
        u = (x - cx) / 9
        idx = 4 if u < -0.2 else (3 if u < 0.55 else 2)
        d.set(x, y, c("skin", idx))
    # 耳朵
    for ex in (cx - 9, cx + 9):
        d.set(ex, cy + 2, c("skin", 3))
        d.set(ex, cy + 3, c("skin", 2))
    # 头发：头顶的发盖 + 刘海（背面就整颗头都是头发）
    fringe = [1, 3, 4, 2, 0, 3, 5, 3, 1, 2, 4, 3, 1, 0, 2, 4, 3, 1, 2, 1, 0]
    for x, y in ellipse_points(cx + 0.5, cy - 1, 9.8, 9.0):
        if back or y < cy - 3 + fringe[(x - cx + 10) % len(fringe)]:
            u, v = (x - cx) / 10, (y - cy + 9) / 18
            lit = -u * 0.45 - v * 0.55 + 0.32 + (((x + y) % 2) - 0.5) * 0.12
            idx = 3 if lit > 0.42 else (2 if lit > -0.12 else 1)
            d.set(x, y, c(hair, idx))
    if not st["long_hair"]:
        d.set(cx + 1, cy - 10, c(hair, 2))           # 一撮翘起来的呆毛
        d.set(cx + 2, cy - 11, c(hair, 3))
        d.set(cx + 3, cy - 11, c(hair, 2))
    if back:
        for x, y in ellipse_points(cx + 0.5, cy + 3, 9.2, 8.0):
            if y > cy:
                u, v = (x - cx) / 10, (y - cy + 9) / 18
                lit = -u * 0.45 - v * 0.7 + 0.3 + (((x + y) % 2) - 0.5) * 0.12
                d.set(x, y, c(hair, 3 if lit > 0.42 else (2 if lit > -0.05 else 1)))
        # 发旋和几道高光丝：从头顶往下弯
        for k in range(-3, 4):
            d.set(cx + k, cy - 6 - (1 if abs(k) < 2 else 0), c(hair, 3))
        top_i = 4 if len(pal.RAMPS[hair]) > 4 else 3
        for sx, bend in ((-4, -1), (-1, 0), (3, 1)):
            for t in range(7):
                d.set(cx + sx + (bend if t > 3 else 0), cy - 4 + t, c(hair, top_i if t < 3 else 3))
        return
    # 侧发垂到脸颊两边
    for y in range(cy - 2, cy + 7 + (8 if st["long_hair"] else 0)):
        for x in (cx - 9, cx - 8, cx + 8, cx + 9):
            d.set(x, y, c(hair, 2 if x < cx else 1))
    # 刘海上的一道高光
    for k in range(4):
        d.set(cx - 5 + k, cy - 6 + (k // 2), c(hair, 3))
    # 眼睛：两格宽三格高，左上一个高光点
    for ex in (cx - 4, cx + 3):
        for yy in range(cy + 2, cy + 5):
            d.set(ex, yy, c("ink", 0))
            d.set(ex + 1, yy, c("ink", 0) if yy > cy + 2 else c("hairm", 1))
        d.set(ex, cy + 2, c("moon", 1))
    # 腮红与嘴
    for bx in (cx - 6, cx - 5, cx + 5, cx + 6):
        d.set(bx, cy + 6, c("ribbon", 2))
    d.set(cx, cy + 7, c("skin", 1))
    d.set(cx + 1, cy + 7, c("skin", 2))


def head_side(d, st, cx, cy):
    """朝右的侧脸：后脑勺是头发，脸朝右，一只眼睛，小鼻尖。"""
    hair = st["hair"]
    if st["long_hair"]:
        for y in range(cy - 2, cy + 22):
            for x in range(cx - 9, cx + 1 - max(0, (y - cy - 12) // 3)):
                d.set(x, y, c(hair, 2 if x > cx - 6 else 1))
    for x, y in ellipse_points(cx + 1.5, cy + 1, 8.4, 9.2):
        u = (x - cx) / 9
        d.set(x, y, c("skin", 4 if u > 0.1 else 3))
    d.set(cx + 10, cy + 4, c("skin", 3))           # 鼻尖
    d.set(cx + 10, cy + 3, c("skin", 4))
    for x, y in ellipse_points(cx, cy - 1, 9.6, 9.0):
        if x < cx + 2 or y < cy - 3 + (1 if x % 3 == 0 else 0):
            u, v = (x - cx) / 10, (y - cy + 9) / 18
            lit = -u * 0.4 - v * 0.9 + 0.35
            d.set(x, y, c(hair, 3 if lit > 0.45 else (2 if lit > 0.0 else 1)))
    for y in range(cy - 2, cy + 8):                  # 鬓角
        d.set(cx - 1, y, c(hair, 1))
    d.set(cx + 1, cy + 3, c("skin", 2))               # 耳朵
    d.set(cx + 1, cy + 4, c("skin", 2))
    for yy in range(cy + 2, cy + 5):                  # 眼睛
        d.set(cx + 6, yy, c("ink", 0))
    d.set(cx + 6, cy + 2, c("moon", 1))
    d.set(cx + 5, cy + 6, c("ribbon", 2))
    d.set(cx + 8, cy + 7, c("skin", 2))


def torso_front(d, st, cx, top, back=False):
    ramp = st["top"]
    lo, hi = (1, 4) if ramp == "jacket" else (2, 5)
    for y in range(top, top + 17):
        half = 9 if y < top + 3 else 8
        if y == top:
            half = 7
        d.cylinder(cx - half, cx + half + 1, y, y + 1, ramp, lo, hi, top_hi=False)
    for x in range(cx - 6, cx + 7):
        d.set(x, top, c(ramp, hi))
    if not back:
        # 敞开的外套里露出内搭，领口一个 V
        ir, ii = st["inner"]
        for y in range(top + 1, top + 14):
            w = 2 if y < top + 4 else 1
            for x in range(cx - w, cx + w + 1):
                d.set(x, y, c(ir, ii))
        for k in range(3):
            d.set(cx - 3 + k, top + k, c(ramp, hi))
            d.set(cx + 3 - k, top + k, c(ramp, lo + 1))
        d.set(cx, top + 1, c("skin", 3))
    else:
        for y in range(top + 3, top + 15):          # 背中线
            d.set(cx, y, c(ramp, lo + 1))
    # 衣摆一道暗线
    for x in range(cx - 8, cx + 9):
        d.set(x, top + 16, c(ramp, lo))


def legs_front(d, st, cx, hip, phase, back=False):
    """phase: 0..5 的走路相位；None 表示站着。前脚往下（离镜头近），后脚抬起。"""
    if st["skirt"]:
        sway = 0 if phase is None else [0, 1, 1, 0, -1, -1][phase]
        ramp = st["skirt"]
        for y in range(hip, hip + 16):
            half = 8 + (y - hip) // 4
            off = sway if y > hip + 8 else 0
            for x in range(cx - half + off, cx + half + 1 + off):
                u = (x - cx + half - off) / (2 * half + 1)
                idx = 2 if u < 0.3 else (1 if u < 0.75 else 0)
                if (x - cx) % 5 == 0 and y > hip + 5:
                    idx = max(0, idx - 1)                   # 裙褶
                d.set(x, y, c(ramp, idx))
        lift = (0, 0) if phase is None else [(0, 0), (2, 0), (1, 0), (0, 0), (0, 2), (0, 1)][phase]
        for k, fx in enumerate((cx - 4, cx + 2)):
            fy = hip + 16 - lift[k]
            for x in range(fx, fx + 4):
                d.set(x, fy, c("boot", 2 if x < fx + 2 else 1))
                d.set(x, fy + 1, c("boot", 1))
        return
    ramp = st["legs"]
    # 每帧：(左腿脚底偏移, 右腿脚底偏移)，负数是抬起
    steps = [(1, -2), (0, -3), (-1, -1), (-2, 1), (-3, 0), (-1, -1)]
    lf, rf = (0, 0) if phase is None else steps[phase]
    for k, (x0, off) in enumerate(((cx - 6, lf), (cx + 1, rf))):
        bottom = hip + 17 + off
        for y in range(hip, bottom - 3):
            for x in range(x0, x0 + 6):
                u = (x - x0) / 5
                idx = 3 if u < 0.3 else (2 if u < 0.75 else 1)
                d.set(x, y, c(ramp, idx))
        for y in range(bottom - 3, bottom + 1):          # 靴子
            for x in range(x0 - (0 if k else 1), x0 + 6 + (1 if k else 0)):
                idx = 2 if y == bottom - 3 else (1 if y < bottom else 0)
                d.set(x, y, c("boot", idx))
    for x in range(cx - 1, cx + 1):                       # 两腿之间的缝
        for y in range(hip + 3, hip + 14):
            if d.get(x, y)[3]:
                d.set(x, y, c(ramp, 0))


def arms_front(d, st, cx, top, swing):
    """正面的手臂垂在两侧，走路时一前一后：前面的手往下、后面的手往上。"""
    ramp = st["top"]
    lo, hi = (1, 4) if ramp == "jacket" else (2, 5)
    for side, sw in ((-1, swing), (1, -swing)):
        sx = cx + side * 10
        hand_y = top + 13 + sw
        for y in range(top + 1, hand_y):
            for x in (sx - 1, sx, sx + 1):
                u = (x - sx + 1) / 2
                idx = hi - 1 if (u < 0.5) == (side < 0) else lo + (1 if u == 0.5 else 0)
                d.set(x, y, c(ramp, idx))
        d.set(sx - side * 2, top + 2, c(ramp, lo))           # 袖子和身体之间的暗缝
        for y in range(hand_y, hand_y + 3):
            for x in (sx - 1, sx, sx + 1):
                d.set(x, y, c("skin", 4 if x != sx + 1 else 3))


def side_figure(d, st, phase, bob):
    """朝右的侧面：远侧手臂和腿先画（暗一格），身体，近侧手臂和腿后画。"""
    cx = 15
    head_cy = 13 + bob
    top = 25 + bob
    hip = 41 + bob
    ramp = st["top"]
    lo, hi = (1, 4) if ramp == "jacket" else (2, 5)
    a = 0 if phase is None else [0.45, 0.2, -0.2, -0.45, -0.2, 0.2][phase]
    # 远侧腿 / 手臂
    if not st["skirt"]:
        legs_side(d, st, cx, hip, -a, far=True)
    sh = (cx, top + 3)
    hand = (sh[0] - math.sin(-a) * 12, sh[1] + math.cos(a) * 12)
    d.capsule(sh[0], sh[1], hand[0], hand[1], 1.8, ramp, lo, hi - 2)
    # 身体
    for y in range(top, top + 17):
        half = 5 if y > top else 4
        d.cylinder(cx - half, cx + half + 1, y, y + 1, ramp, lo, hi, top_hi=False)
    ir, ii = st["inner"]
    for y in range(top + 1, top + 8):
        d.set(cx + 4, y, c(ir, ii))
    for x in range(cx - 5, cx + 6):
        d.set(x, top + 16, c(ramp, lo))
    if st["skirt"]:
        sway = 0 if phase is None else [1, 0, 0, -1, 0, 0][phase]
        for y in range(hip, hip + 16):
            half = 6 + (y - hip) // 4
            for x in range(cx - half + (sway if y > hip + 8 else 0), cx + half + 1 + (sway if y > hip + 8 else 0)):
                u = (x - cx + half) / (2 * half + 1)
                d.set(x, y, c(st["skirt"], 2 if u < 0.35 else (1 if u < 0.8 else 0)))
        for fx in (cx - 3 + int(a * 6), cx + 1 - int(a * 6)):
            for x in range(fx, fx + 5):
                d.set(x, hip + 16, c("boot", 2 if x < fx + 3 else 1))
                d.set(x, hip + 17, c("boot", 1))
    else:
        legs_side(d, st, cx, hip, a, far=False)
    head_side(d, st, cx, head_cy)
    # 近侧手臂（盖在身体上）
    hand = (sh[0] + math.sin(a) * 12, sh[1] + math.cos(a) * 12)
    d.capsule(sh[0], sh[1], hand[0], hand[1], 1.9, ramp, lo, hi)
    for y in range(int(hand[1]) - 1, int(hand[1]) + 2):
        for x in range(int(hand[0]) - 1, int(hand[0]) + 2):
            d.set(x, y, c("skin", 4 if x < int(hand[0]) + 1 else 3))


def legs_side(d, st, cx, hip, a, far):
    ramp = st["legs"]
    off = -1 if far else 1
    knee = (cx + off + math.sin(a) * 8, hip + math.cos(a) * 8)
    foot = (knee[0] + math.sin(a * 0.4) * 8 - (1.5 if a < 0 else 0), knee[1] + 8)
    lo, hi = (0, 2) if far else (1, 3)
    d.capsule(cx + off, hip, knee[0], knee[1], 2.6, ramp, lo, hi)
    d.capsule(knee[0], knee[1], foot[0], foot[1] - 2, 2.4, ramp, lo, hi)
    fy = int(foot[1])
    for y in range(fy - 3, fy + 1):
        for x in range(int(foot[0]) - 2, int(foot[0]) + 5):
            d.set(x, y, c("boot", (1 if far else 2) if y < fy else 0))


def long_hair_back(d, st, cx, top_y, length, shift_x=0):
    """背后的长发：一缕一缕，发梢参差，有两三道高光丝。"""
    hair = st["hair"]
    tips = [0, 2, 4, 2, 1, 3, 5, 3, 1, 0, 2, 4, 3, 1, 0, 2, 3]
    for y in range(top_y, top_y + length):
        half = 8 - max(0, (y - top_y - length + 8) // 2)
        sx = int(round(shift_x * max(0.0, 1 - (y - top_y) / max(1, length - 4))))
        for x in range(cx - half + sx, cx + half + 1 + sx):
            i = x - (cx - half + sx)
            if y > top_y + length - 1 - tips[i % len(tips)]:
                continue
            u = i / (2 * half + 1)
            idx = 3 if u < 0.25 else (2 if u < 0.7 else 1)
            if (x * 3 + y // 2) % 7 == 0:
                idx = max(0, idx - 1)
            d.set(x, y, c(hair, idx))
        for hx in (-4, 0, 3):
            if (y - top_y) % 9 < 6:
                d.set(cx + hx + sx + ((y - top_y) // 9) % 2, y, c(hair, 4))


# ---------------------------------------------------------------- 组装

def front_frame(st, phase, back=False, breath=0):
    d = Doll()
    bob = 0 if phase is None else (1 if phase in (1, 4) else 0)
    cx = 16
    top = 25 + bob + breath
    hip = 41 + bob
    head_cy = 13 + bob + breath
    if back and st["long_hair"]:
        pass
    if st["long_hair"] and not back:
        # 正面：长发在肩膀后面，只从身体两侧露出来，所以最先画
        for y in range(head_cy - 2, head_cy + 26):
            half = 11 if y < head_cy + 18 else 11 - (y - head_cy - 18)
            for x in range(cx - half, cx + half + 1):
                u = (x - cx + half) / (2 * half + 1)
                idx = 2 if u < 0.3 else (1 if u < 0.75 else 0)
                d.set(x, y, c(st["hair"], idx))
    legs_front(d, st, cx, hip, phase, back)
    swing = 0 if phase is None else [2, 1, 0, -2, -1, 0][phase]
    if back:
        swing = -swing
    torso_front(d, st, cx, top, back)
    arms_front(d, st, cx, top, swing)
    head_front(d, st, cx, head_cy, back)
    if back and st["long_hair"]:
        long_hair_back(d, st, cx, head_cy + 4, 26)
    d.outline()
    return d.img


def side_frame(st, phase, breath=0):
    d = Doll()
    bob = 0 if phase is None else (1 if phase in (1, 4) else 0)
    side_figure(d, st, phase, bob + breath)
    d.outline()
    return d.img


def seated_frame(st, lean, breath, toward):
    """坐着的背影：只到腰。lean 0..3 表示头往对方肩膀靠了几格。"""
    d = Doll()
    cx = 16
    top = 25 + breath
    head_cy = 13 + breath
    torso_front(d, st, cx, top, back=True)
    arms_front(d, st, cx, top, 0)
    if toward < 0:      # 月：把头靠到风的肩膀上
        hx = cx + toward * [0, 2, 4, 6][lean]
        hy = head_cy + [0, 1, 2, 4][lean]
    else:               # 风：微微侧过头迎上去
        hx = cx + toward * [0, 1, 1, 2][lean]
        hy = head_cy + [0, 0, 1, 1][lean]
    for y in range(hy + 6, top + 1):                 # 脖子跟着头歪过去
        for x in range(min(cx, hx) - 2, max(cx, hx) + 3):
            if not d.get(x, y)[3]:
                d.set(x, y, c("skin", 2))
    head_front(d, st, hx, hy, back=True)
    if st["long_hair"]:
        long_hair_back(d, st, cx, hy + 4, 26, hx - cx)
    # 腰以下被椅背挡住：剪掉
    for y in range(42, CH):
        for x in range(CW):
            d.px[x, y] = CLEAR
    d.outline()
    return d.img


def bend_frame(img):
    """弯腰（播种、收菜共用）：上半身往下沉 6px，腿只露出小腿和靴子，像蹲下去。"""
    out = Image.new("RGBA", (CW, CH), CLEAR)
    legs = img.crop((0, 48, CW, CH))
    out.alpha_composite(legs, (0, 48))
    upper = img.crop((0, 0, CW, 46))
    out.alpha_composite(upper, (0, 6))
    return out


def reach_front(st, back):
    """浇水时双手往前伸：正面看手在身前并在一起，背面看肩膀往前一耸。"""
    d = Doll()
    d.img.alpha_composite(front_frame(st, None, back=back), (0, 0))
    d.px = d.img.load()
    cx, top = 16, 25
    if not back:
        ramp = st["top"]
        hi = 4 if ramp == "jacket" else 5
        for k in range(6):                       # 两只袖子从肩膀斜着伸到身前
            d.set(cx - 8 + k, top + 4 + k, c(ramp, hi - 1))
            d.set(cx + 8 - k, top + 4 + k, c(ramp, hi - 2))
        for x in range(cx - 3, cx + 3):          # 并在一起的手
            for y in range(top + 10, top + 13):
                d.set(x, y, c("skin", 4 if x < cx else 3))
    else:
        out = Image.new("RGBA", (CW, CH), CLEAR)
        out.alpha_composite(d.img.crop((0, 0, CW, 44)), (0, 1))
        out.alpha_composite(d.img.crop((0, 44, CW, CH)), (0, 44))
        return out
    return d.img


def reach_side(st):
    d = Doll()
    d.img.alpha_composite(side_frame(st, None), (0, 0))
    d.px = d.img.load()
    ramp = st["top"]
    lo, hi = (1, 4) if ramp == "jacket" else (2, 5)
    d.capsule(15, 28, 26, 33, 1.9, ramp, lo, hi)  # 手臂往前平伸
    for y in range(32, 35):
        for x in range(26, 29):
            d.set(x, y, c("skin", 4))
    d.outline()
    return d.img


def build(name):
    st = STYLE[name]
    sheet = Image.new("RGBA", (CW * 6, CH * 7), CLEAR)
    for f in range(6):
        sheet.alpha_composite(front_frame(st, f), (f * CW, 0))
        sheet.alpha_composite(front_frame(st, f, back=True), (f * CW, CH))
        sheet.alpha_composite(side_frame(st, f), (f * CW, CH * 2))
    for b in range(2):
        sheet.alpha_composite(front_frame(st, None, breath=b), (b * CW, CH * 3))
        sheet.alpha_composite(front_frame(st, None, back=True, breath=b), ((2 + b) * CW, CH * 3))
        sheet.alpha_composite(side_frame(st, None, breath=b), ((4 + b) * CW, CH * 3))
    toward = 1 if name == "hero" else -1
    for k in range(6):
        if k < 2:
            img = seated_frame(st, 0, k, toward)
        else:
            img = seated_frame(st, k - 2, 0, toward)
        sheet.alpha_composite(img, (k * CW, CH * 4))
    for b in range(2):
        sheet.alpha_composite(seated_frame(st, 3, b, toward), (b * CW, CH * 5))
    # 第 6 行：干活。0-2 弯腰（下、上、右），3-5 往前伸手浇水（下、上、右）
    sheet.alpha_composite(bend_frame(front_frame(st, None)), (0, CH * 6))
    sheet.alpha_composite(bend_frame(front_frame(st, None, back=True)), (CW, CH * 6))
    sheet.alpha_composite(bend_frame(side_frame(st, None)), (2 * CW, CH * 6))
    sheet.alpha_composite(reach_front(st, False), (3 * CW, CH * 6))
    sheet.alpha_composite(reach_front(st, True), (4 * CW, CH * 6))
    sheet.alpha_composite(reach_side(st), (5 * CW, CH * 6))
    pal.save(sheet, ROOT / f"village/art/actors/{name}.png", name)
    return sheet


def main():
    a = build("hero")
    b = build("moon")
    prev = Image.new("RGBA", (CW * 12 + 8, CH * 7), (52, 64, 58, 255))
    prev.alpha_composite(a, (0, 0))
    prev.alpha_composite(b, (CW * 6 + 8, 0))
    prev.resize((prev.width * 3, prev.height * 3), Image.NEAREST).save("/tmp/claude-501/chars.png")
    print("characters ok")


if __name__ == "__main__":
    main()
