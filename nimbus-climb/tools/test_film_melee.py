#!/usr/bin/env python3
"""Tests of the melee film tool: py -3.12 tools/test_film_melee.py   (light: no Lua world is booted, no film is made)"""
import contextlib
import io
import os
import re
import sys
import tempfile
import unittest

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import film_compare as FC  # noqa: E402
import film_draw as FD  # noqa: E402
import film_scenes  # noqa: E402


def line(gap, paws=2.4, mesh="true", through=False, unit=1, t=None, hit=None, fps=60):
    s = "12:00:01.123  [melee] unit %d DashIn: mouth %+.1f studs from the enemy (minus = inside it), run 6.5 studs, paws %.2f over the floor, %d fps, mesh=%s%s" % (
        unit, gap, paws, fps, mesh, "  RAN RIGHT THROUGH IT" if through else "")
    return s + (" | t=%.3f hit=%.3f" % (t, hit) if t is not None else "") + "  -  Client - Probe:101\n"


def look(**k):
    L = dict(life=[1, 1], speed=[2, 2], size=[[0, 1, 0], [1, 1, 0]], tr=[[0, 0, 0], [1, 0, 0]], col=[[0, 1, 1, 1], [1, 1, 1, 1]], acc=[0, 0, 0], drag=0, dir="Top", rot=[0, 0],
             spin=[0, 0], spread=[0, 0], z=0, orient="FacingCamera", shape="Box", style="Volume", inout="Outward", bright=1, flip="Grid4x4", mode="OneShot", fps=[16, 16], rnd=False,
             lock=False, ts=1, at=[0, 5, 0], R=[1, 0, 0, 0, 1, 0, 0, 0, 1], host=[0, 0, 0], tex="", le=0)
    L.update(k)
    return L


class Compare(unittest.TestCase):
    def run_on(self, film, studio, *args):
        with tempfile.TemporaryDirectory() as d:
            a, b = os.path.join(d, "f.txt"), os.path.join(d, "s.txt")
            for p, ls in ((a, film), (b, studio)):
                with open(p, "w", encoding="utf-8") as fh:
                    fh.writelines(["some other print\n"] + ls)
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                code = FC.main([a, b, *args])
            return code, out.getvalue()

    def test_same_passes(self):
        ls = [line(-2 + (i % 3) * 2, t=i, hit=i - 0.45) for i in range(20)]
        self.assertEqual(self.run_on(ls, ls)[0], 0)

    def test_paws_out_fails(self):
        a = [line(0, 2.4, t=i, hit=i - 0.45) for i in range(20)]
        b = [line(0, 2.7, t=i, hit=i - 0.45) for i in range(20)]
        code, out = self.run_on(a, b)
        self.assertEqual(code, 1)
        self.assertIn("FAIL  paws", out)

    def test_paws_edge_is_told_to_a_hundredth(self):
        a = [line(0, 3.40, t=i, hit=i - 0.45) for i in range(20)]
        for paws, want in ((3.60, 0), (3.61, 1), (3.19, 1)):
            self.assertEqual(self.run_on(a, [line(0, paws, t=i, hit=i - 0.45) for i in range(20)])[0], want, paws)

    def test_sixteen_of_twenty_is_the_edge(self):
        good = [line(0, t=i, hit=i - 0.45) for i in range(20)]
        for wrong, want in ((4, 0), (5, 1)):
            b = [line(-3, t=i, hit=i - 0.45) if i < wrong else good[i] for i in range(20)]
            self.assertEqual(self.run_on(good, b)[0], want, "%d wrong" % wrong)

    def test_run_time_within_a_frame(self):
        a = [line(0, t=i, hit=i - 0.45) for i in range(20)]
        for off, want in ((0.016, 0), (0.05, 1)):
            self.assertEqual(self.run_on(a, [line(0, t=i + off, hit=i - 0.45) for i in range(20)])[0], want)

    def test_not_measured_is_open_not_pass(self):
        a = [line(0, t=i, hit=i - 0.45) for i in range(20)]
        self.assertEqual(self.run_on(a, [line(0) for _ in range(20)])[0], 3)  # no times
        self.assertEqual(self.run_on(a[:9], a[:9])[0], 3)  # too few bites

    def test_part_built_pets_fail(self):
        a = [line(0, t=i, hit=i - 0.45) for i in range(20)]
        self.assertEqual(self.run_on(a, [line(0, mesh="nil", t=i, hit=i - 0.45) for i in range(20)])[0], 1)

    def test_a_bites_tail_is_not_a_bite(self):
        a = [line(0, t=i, hit=i - 0.45) for i in range(20)]
        b = [x for i in range(20) for x in (a[i], line(-9, t=i + 0.3, hit=i + 0.25))]
        self.assertEqual(self.run_on(a, b)[0], 0)

    def test_through_and_units(self):
        self.assertEqual(FC.klass(dict(gap=-3, through=True)), "through")
        a = [line(0, unit=1, t=1, hit=0.5)] * 20
        mixed = [x for i in range(20) for x in (line(0, unit=7, t=1, hit=0.5), line(-9, unit=2, t=1, hit=0.5))]
        self.assertEqual(self.run_on(a, mixed)[0], 0)  # the other unit's bites are left out
        self.assertEqual(self.run_on(a, ["nothing\n"])[0], 2)


class Particles(unittest.TestCase):
    def setUp(self):
        self.rng = np.random.default_rng(1)

    def test_straight_up_and_gravity(self):
        got = FD.Batch(self.rng, look(acc=[0, -4, 0]), 3, 0).at_time(0.5)
        np.testing.assert_allclose(got["pos"], [[0, 5 + 1 - 0.5, 0]] * 3)

    def test_drag_halves_the_speed(self):
        b = FD.Batch(self.rng, look(drag=2, life=[9, 9]), 1, 0)
        np.testing.assert_allclose(b.at_time(0.5)["vel"][0], [0, 1, 0], atol=1e-9)  # 2 halvings a second: one in 0.5 s
        self.assertLess(b.at_time(8)["pos"][0, 1], 5 + 2 / (2 * FD.LN2) + 1e-6)

    def test_life_and_sheet(self):
        b = FD.Batch(self.rng, look(life=[0.5, 0.5]), 4, 1.0)
        self.assertIsNone(b.at_time(0.9))
        self.assertIsNone(b.at_time(1.51))
        self.assertEqual(list(b.at_time(1.25)["fr"]), [8] * 4)  # OneShot: the 16 frames over the life

    def test_inward_sphere(self):
        b = FD.Batch(self.rng, look(shape="Sphere", style="Surface", inout="Inward", host=[4, 4, 4]), 50, 0)
        np.testing.assert_allclose(np.linalg.norm(b.p - [0, 5, 0], axis=1), 2)
        self.assertTrue((((b.p - [0, 5, 0]) * b.v).sum(1) < 0).all())

    def test_spread_keeps_speed(self):
        b = FD.Batch(self.rng, look(spread=[30, 30]), 200, 0)
        np.testing.assert_allclose(np.linalg.norm(b.v, axis=1), 2)
        self.assertGreater((b.v[:, 1] / 2).min(), np.cos(np.radians(43)))


class Bites(unittest.TestCase):
    def cur(self, near_z):
        box = FD._tris_of("Block")
        me = box * [1, 1, 2] + [0, 1, 0]  # front at z -1
        foe = box * [3, 4, 2] + [0, 2, near_z - 1]
        wing = box * [1, 1, 9] + [0, 1, 0]
        q = dict(a=1, name="x", group=False)
        return dict(parts=[dict(q, v=me, unit=1), dict(q, v=foe, unit=2), dict(q, v=wing, unit=1, group=True)])

    def test_gap_from_mouth_to_body(self):
        for near, want in ((-4, 3), (-1, 0), (0.5, -1.5)):
            self.assertAlmostEqual(FD.mesh_gap(self.cur(near), 1, 2, (0, -1))[0], want, places=5)

    def test_a_bosss_hanging_arm_is_no_body(self):
        # (hc-melee-swoop: a pet that dives past the Titan's arm at its chest was told as four studs inside the enemy)
        c = self.cur(-1)
        arm = dict(c["parts"][1], v=c["parts"][1]["v"] + [0, 0, 4], key="boss_storm_titan_ArmL")
        self.assertAlmostEqual(FD.mesh_gap(dict(c, parts=c["parts"] + [dict(arm, key="boss_storm_titan_Body")]), 1, 2, (0, -1))[0], -4, places=5)
        self.assertAlmostEqual(FD.mesh_gap(dict(c, parts=c["parts"] + [arm]), 1, 2, (0, -1))[0], 0, places=5)

    def test_nothing_in_front(self):
        c = self.cur(-4)
        c["parts"][1]["v"] = c["parts"][1]["v"] + [9, 0, 0]
        self.assertIsNone(FD.mesh_gap(c, 1, 2, (0, -1))[0])
        c = self.cur(-4)
        c["parts"][1]["v"] = c["parts"][1]["v"] * [1, 0.25, 1]  # a 1-stud enemy under a mouth 1.5 studs up (its lowest corner first)
        for q in (0, 2):
            c["parts"][q]["v"] = c["parts"][q]["v"] + [0, 3, 0]
        gap, over = FD.mesh_gap(c, 1, 2, (0, -1))
        self.assertIsNone(gap)
        self.assertGreater(over, 2)
        self.assertEqual(FD.klass(None, False), "misses")

    def test_nearest_is_told_at_the_height_both_have(self):
        for near, want in ((-4, 3), (-1, 0), (0.5, -1.5)):
            self.assertAlmostEqual(FD.nearest(self.cur(near), 1, 2, (0, -1)), want, places=5)
        c = self.cur(-4)
        crest = FD._tris_of("Block") * [1, 1, 3] + [0, 6, -1.5]  # over the enemy's head and 2 studs ahead of the nose: it touches nothing
        c["parts"].append(dict(c["parts"][0], v=crest))
        self.assertAlmostEqual(FD.nearest(c, 1, 2, (0, -1)), 3, places=5)
        self.assertIsNone(FD.mesh_gap(c, 1, 2, (0, -1))[0])
        c["parts"][1]["v"] = c["parts"][1]["v"] + [9, 0, 0]
        self.assertIsNone(FD.nearest(c, 1, 2, (0, -1)))

    def test_classes_are_the_compare_tools(self):
        for g in (-0.76, -0.75, 0, 0.75, 0.76):
            self.assertEqual(FD.klass(g, False), FC.klass(dict(gap=g, through=False)))
        self.assertEqual(FC.EDGE, 0.75)


class Raster(unittest.TestCase):
    def scene(self, **k):
        s = dict(lights=[], parts=[], flash=[], discs=[], dots=[], beams=[], trails=[], t=0)
        s.update(k)
        return s

    def paint(self, **k):
        view = FD.View([0, 3, 10], [0, 0, -1], 80, 60, fov=70)
        return FD.Painter().paint(view, self.scene(**k), FD.Textures("", {}), FD.SAND)

    def part(self, z, c, a=1.0, unit=1):
        v = FD._tris_of("Block") * [3, 3, 1] + [0, 3, z]
        return dict(v=v, c=np.tile(np.array(c, float), (len(v), 1)), a=a, unit=unit, shadow=False, group=False, name="x", person=False)

    def test_near_part_hides_far(self):
        for order in (1, -1):
            img = self.paint(parts=[self.part(0, (1, 0, 0)), self.part(3, (0, 0, 1))][::order])
            self.assertEqual(tuple(img[30, 40]), (0, 0, 255))

    def test_see_through_mixes_once(self):
        img = self.paint(parts=[self.part(0, (1, 0, 0)), self.part(3, (0, 0, 1), a=0.5)])
        self.assertTrue(abs(int(img[30, 40, 0]) - 127) <= 2 and abs(int(img[30, 40, 2]) - 127) <= 2, img[30, 40])

    def test_flash_tints_only_its_unit(self):
        img = self.paint(parts=[self.part(0, (1, 0, 0))], flash=[dict(unit=1, fc=[1, 1, 1], ft=0.25)])
        self.assertEqual(tuple(img[30, 40]), (255, 191, 191))
        sky = self.paint(parts=[])
        np.testing.assert_array_equal(img[2, 2], sky[2, 2])

    def test_particle_behind_a_body_is_hidden_but_zoffset_lifts_it(self):
        b = FD.Batch(np.random.default_rng(1), look(at=[0, 3, -1], speed=[0, 0], flip="None"), 1, 0)
        red = [self.part(0, (1, 0, 0))]
        self.assertEqual(tuple(self.paint(parts=red, dots=[b.at_time(0.1)])[30, 40]), (255, 0, 0))
        b.l["z"] = 3
        self.assertEqual(tuple(self.paint(parts=red, dots=[b.at_time(0.1)])[30, 40]), (255, 255, 255))


class Scenes(unittest.TestCase):
    def test_the_plan_is_covered(self):
        self.assertEqual(sorted(film_scenes.PLAN), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
        self.assertEqual(sorted(s for v in film_scenes.PLAN.values() for s in v), sorted(film_scenes.SCENES))
        self.assertEqual(film_scenes.scene("s2_big_titan_30fps")["fps"], 30)
        self.assertEqual(len(film_scenes.scene("s4_crowd")["allies"]), 7)

    def test_the_owners_ice_pet_is_filmed(self):
        self.assertEqual({film_scenes.scene(s)["my"] for s in film_scenes.PLAN[7]}, {"aurora_fox"})

    def test_fights_start_where_the_game_starts_them(self):
        for name in film_scenes.SCENES:
            o = film_scenes.scene(name)
            self.assertEqual((o["start"], o.get("foeZ", 0)), (41, 0) if o["mode"] == "Raid" else (34, -17), name)

    def test_what_is_set_up_is_said(self):
        said = {n: film_scenes.staged(film_scenes.scene(n)) for n in film_scenes.SCENES}
        self.assertTrue(all(said.values()))
        self.assertIn("FUSED", " ".join(said["s6_double"]))
        self.assertIn("full special meter", " ".join(said["s6_thorns"]))

    def test_the_title_leaves_room_for_the_bites_words(self):
        dr = FD.ImageDraw.Draw(FD.Image.new("RGB", (8, 8)))
        for n in film_scenes.SCENES:
            o = film_scenes.scene(n)
            words = ("DOUBLE BITE!" if o.get("twist") == "Double" else "BITE!") + "  the mouth: INSIDE THE ENEMY  (18.8 studs)"
            self.assertLess(dr.textlength(o["title"], font=FD.FONT(18)) + dr.textlength(words, font=FD.FONT(18)), FD.W - 24 - 12, n)
            for small in (o.get("note_now") or "", "set up for this film: " + "; ".join(film_scenes.staged(o))):
                self.assertLess(dr.textlength(small, font=FD.FONT(13, FD.SMALL)), FD.W - 24, n)


class Honest(unittest.TestCase):
    def test_the_dump_sets_no_hp_damage_shield_or_chance(self):
        with open(os.path.join(HERE, "film_dump.lua"), encoding="utf-8") as fh:
            code = re.sub(r"--[^\n]*", "", fh.read())
        self.assertEqual(re.findall(r"\.(?:hp|maxHp|hit|shield|shieldUntil|thorns|doubleUntil|Chance|damageMult)\b[^=\n<>~]*=(?!=)[^\n]*", code), [])

    def test_a_bite_is_told_against_the_enemy_it_goes_to(self):
        # (a bite that knocks its pup out: the server's target is the next one by then, and the film said "bites the air")
        with open(os.path.join(HERE, "film_dump.lua"), encoding="utf-8") as fh:
            code = fh.read()
        self.assertIn("local to = d and d.Tgt and d.Tgt.Unit or w.target and w.target.id", code)
        self.assertIn('ev("bite", T(), w.id, to, gap,', code)

    def film(self):
        f = FD.Film.__new__(FD.Film)
        f.mine = 1
        f.dash = [dict(t=1.03, unit=1, ok=True, land=1.45), dict(t=1.93, unit=1, ok=True, land=2.35)]
        f.srv = [dict(t=0.95, kind="Hit", a=1, what="-"), dict(t=1.85, kind="Hit", a=1, what="-"), dict(t=1.85, kind="Hit", a=1, what="double"), dict(t=1.0, kind="Hit", a=2, what="double")]
        return f

    def test_a_double_bite_is_the_servers(self):
        self.assertEqual(self.film().server_hit(1.45), (0.95, False))
        self.assertEqual(self.film().server_hit(2.35), (1.85, True))

    def test_the_boss_bar_is_the_huds(self):
        f = self.film()
        f.raid, f.o = True, dict(boss="storm_titan")

        def red(lit):
            img = FD.Image.new("RGB", (FD.W, 60))
            FD.boss_bar(img, dict(bar=(lit, 20, "806K / 822K")), f)
            return int((np.asarray(img)[18] == (214, 74, 84)).all(1).sum())
        self.assertEqual(red(0), 0)
        self.assertAlmostEqual(red(10) / red(20), 0.5, places=2)


if __name__ == "__main__":
    unittest.main(verbosity=1)
