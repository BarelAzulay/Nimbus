"""keys look r4: tools/battle_hud_no_overlap.py measures what the player sees (a part's ink), not its layout box.

Offline (no game boot): hand-made dump nodes, the cases the look found by eye and the box rule passed:
  - the arrow over the target's dot and the bar under it: past the dot's disc, so a run chip whose box clears the disc but
    sits on the bar is closer than RUNCHIP_GAP; a PC's keycap is a part of its key;
  - the hearts' 16 px pixel art in a 14.4 px Lives box: the cells past the box count; the element badge's Outer frame
    under it touches it, so the fighter card's parts are under PART_GAP apart;
  - a clipping ancestor cuts a child's ink; an invisible-background node with no stroke paints nothing;
  - a helper's Lv tag above its cell: the cell's ink starts at the tag;
  - two parts 2 px apart fail MIN_GAP, 4 px apart pass.
Run: py -3.12 tools/test_battle_hud_no_overlap.py"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import battle_hud_no_overlap as T  # noqa: E402


def node(path, x, y, w, h, bgT=0.0, strokes=None, children=None, clip=False, **extra):
    n = {"path": path, "name": path.rsplit(".", 1)[-1], "x": x, "y": y, "w": w, "h": h, "bgT": bgT, "clip": clip,
         "children": children or []}
    if strokes:
        n["strokes"] = [{"thickness": t, "position": pos, "mode": "Border", "t": 0, "color": [0, 0, 0]} for t, pos in strokes]
    n.update(extra)
    return n


FAILS = []


def expect(ok, what):
    print(("  ok    " if ok else "  FAIL  ") + what)
    if not ok:
        FAILS.append(what)


def close(a, b, eps=0.01):
    return all(abs(p - q) <= eps for p, q in zip(a, b))


def main():
    B = "NimbusBattle.Root."
    # 1. the target's dot (32 x 32 at (600, 66) on a phone, its tap square 44): the arrow over it, the bar under it
    D = "NimbusBattle.Enemies.Dot7"
    dot = node(D, 594, 60, 44, 44, bgT=1, children=[
        node(D + ".Disc", 600, 66, 32, 32, bgT=1, children=[node(D + ".Disc.Px", 600, 66, 32, 32)]),
        node(D + ".Track", 602, 100, 28, 4), node(D + ".Arrow", 608, 56, 16, 10, bgT=1, children=[node(D + ".Arrow.Ring", 608, 56, 16, 10)])])
    chip = node("NimbusDungeonRun.RunChip", 545, 103, 82, 44.8)
    nodes = T.nodes_of({"guis": [{"nodes": [dot, chip]}]})
    ink = T.union(T.ink_of(nodes[D], None, None))
    expect(close(ink, (600, 56, 632, 104)), "the dot's ink runs from its arrow to its bar: %s" % (ink,))
    groups, inks = T.collect(nodes, None, None)
    expect(close(groups["ENEMY:Dot7"][0][1], ink), "collect() gives the dot its ink, not its tap square")
    d, _, _ = T.ink_gap(inks[D], inks["NimbusDungeonRun.RunChip"], ink, groups["RUNCHIP"][0][1], T.RUNCHIP_GAP)
    expect(d < T.RUNCHIP_GAP, "the chip on the bar is too near (%.1f px)" % d)
    # 1b. each dot, the name and "+n" are parts; a key's cap belongs to its key
    expect(T.group_of("NimbusBattle.Enemies.More") == "ENEMY:More" and T.group_of("NimbusBattle.Enemies.TargetName") == "ENEMY:TargetName", "the name and '+n' are parts of their own")
    expect(T.group_of("NimbusBattle.RingKeys.Helper1.KeyTag") == T.group_of("NimbusBattle.RingKeys.Helper1.Disc") == "FACE:Helper1", "a keycap is a part of its key")

    # 2. the hearts: a 14.4 px Lives box, a heart label 14.4 px, its pixel cells 16 px tall from 0.8 px above the label
    cells = [node(B + "Team.Fighter.Body.Lives.Heart1.Icon.C%d" % i, 156.8 + 2 * i, 113.2 + 2 * i, 2, 16 - 2 * i) for i in range(3)]
    lives = node(B + "Team.Fighter.Body.Lives", 156.8, 114.0, 46.4, 14.4, bgT=1, children=[
        node(B + "Team.Fighter.Body.Lives.Heart1", 156.8, 114.0, 14.4, 14.4, bgT=1, children=[
            node(B + "Team.Fighter.Body.Lives.Heart1.Icon", 156.8, 113.2, 18, 16, bgT=1, children=cells)])])
    badge = node(B + "Team.Fighter.Body.Element", 150, 131.2, 17.6, 17.6, strokes=[(2, "Outer")])
    li = T.ink_of(lives, None, None)
    lu = T.union(li)
    expect(abs(lu[3] - 129.2) < 0.01, "the hearts' ink ends at the cells' foot, 129.2 (the box at 128.4): %s" % (lu,))
    bi = T.ink_of(badge, None, None)
    d, _, _ = T.ink_gap(li, bi, lu, T.union(bi), T.PART_GAP)
    expect(d < T.PART_GAP, "the heart's tip on the badge's frame reads %.1f px, under PART_GAP" % d)

    # 3. a clipping ancestor cuts its child; a clear node with no stroke paints nothing
    clipped = node("X.Clip", 0, 0, 50, 50, bgT=1, clip=True, children=[node("X.Clip.Wide", -20, 10, 100, 10)])
    nodes = T.nodes_of({"guis": [{"nodes": [clipped]}]})
    ci = T.ink_of(nodes["X.Clip"], None, None)
    expect(len(ci) == 1 and close(ci[0], (0, 10, 50, 20)), "a clipped child's ink stops at its clip: %s" % (ci,))

    # 4. a helper's Lv tag 4 px above its cell: the cell's ink starts at the tag's ring
    cell = node(B + "Team.Helpers.Helper1", 9.6, 160, 144, 68.8, bgT=1, children=[
        node(B + "Team.Helpers.Helper1.Level", 54.4, 156, 51.2, 19.2, strokes=[(2, "Outer")])])
    hu = T.union(T.ink_of(cell, None, None))
    expect(abs(hu[1] - 154.0) < 0.01, "the cell's ink starts at its Lv tag's ring, 154 (the cell at 160): %s" % (hu,))

    # 5. MIN_GAP: two keys 2 px apart fail it, 4 px apart pass
    a, b, c = (0, 0, 50, 50), (52, 0, 100, 50), (54, 0, 100, 50)
    expect(T.ink_gap([a], [b], a, b, T.MIN_GAP)[0] < T.MIN_GAP, "2 px of air is under MIN_GAP")
    expect(T.ink_gap([a], [c], a, c, T.MIN_GAP)[0] >= T.MIN_GAP, "4 px of air is MIN_GAP")
    # 6. (hc-pc, owner decision 92 B) an old part on a fighter's screen is told
    for path, want in ((B + "Team.Fighter", True), (B + "Enemies.Row1", True), (B + "Cheer", True), (B + "TopCard", False), ("NimbusBattle.Enemies.Dot1", False)):
        expect(bool(T.OLD_PAT.match(path)) == want, "%s %s an old part" % (path, "is" if want else "is not"))
    print("test_battle_hud_no_overlap: %d failed" % len(FAILS))
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
