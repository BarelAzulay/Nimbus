#!/usr/bin/env python3
"""Offline renders of the game's 2D UI: boot the REAL client (Main.client.lua) in the Roblox mock and draw PlayerGui.

    python3 tools/render_gui.py <scenario> [--size 1920x1080] [-o out.png] [--grid] [--json dump.json]
                                [--touch | --no-touch] [--bg lobby|grey|sky|dark] [--ss 2] [--boxes]
                                [--mark-small [PX]] [--no-chrome] [--no-labels] [--echo] [-v]
    python3 tools/render_gui.py --list

Scenarios (see tools/dump_gui.lua): gallery, signkit (kit B: every SignKit part and PixelIcon), lobby[:boosts], title, match[:hit], countdown, party, results,
pets[:phone|:pick|:sheet|:<key>], loss[:ring|:dungeon|:phone], menu:<Index|Shop|Stats>[:<Tab>], tutorial[:<step>], npc[:<n>], dev, toasts,
portal[:<Id>[:<players>[:<studs>]]] (a portal's world GUIs mirrored flat: the pixel billboard and the eye-level
countdown face as big as it looks from <studs> away; Phase 5: portal:Obby), battle[:<mode>[:<phase>]]
(battle:<fighter|raid|duel|spectate|dungeon|ring>), arena[:<view>] (arena:practice, arena:dungeon[:<view>]),
dungeon:<lobby|party|leader|countdown|run|loot|treasure|end|wipe>, obby[:party|toast], mainmenu, loading,
settings, updates (kit B U5: the WHAT'S NEW window), or a .json dump written earlier with --json.

How it works: tools/dump_gui.lua runs inside a lupa Lua world booted like tools/smoke.py boots its client world
(tools/robloxmock.lua, src/ mounted per default.project.json, the viewport set to --size, a touch device when the
smaller screen side is <= 500 px unless --touch / --no-touch; a touch device gets a phone's GuiService.TopbarInset,
Rect(112, 0, W - 72, 58), so the top bar's pill lays out at its real size), boots Main.client.lua, feeds it the fake server
events the smoke tests use, then dumps every visible GuiObject with its absolute geometry (the mock resolves
UDim2 / AnchorPoint / AutomaticSize / UIListLayout / UIGridLayout / UIPadding / UIScale / UIAspectRatio /
UISizeConstraint). This file passes the mock real font metrics (so AutomaticSize and TextBounds measure text like
the renderer draws it) and draws the dump with Pillow at --ss supersampling: ScreenGuis by DisplayOrder, siblings
by ZIndex (or globally), rounded corners, UIStrokes (border and text), UIGradients, legacy borders, text with
stroke, TextScaled + UITextSizeConstraint, wrapping, truncation, rich-text colours, colour emoji, Rotation,
CanvasGroups, clipping (ClipsDescendants, ScrollingFrames, with scroll bars) and labelled placeholders for
ImageLabels and ViewportFrames (an ImageLabel of Roblox's built-in rbxasset:// content, e.g. the egg stage plinth's
textures/whiteCircle.png, is drawn from a local Roblox install when one is found: env NC_RBX_CONTENT or
%LOCALAPPDATA%/Roblox/Versions/*/content), over a backdrop that resembles the lobby (or --bg grey). Roblox's own top bar
and, on touch devices, its thumbstick and jump button are sketched as faint ghosts.

Fonts: Roblox fonts are mapped to installed TTF/OTF files (fc-list): a bold rounded sans is preferred for
FredokaOne / BuilderSans / Gotham (Fredoka, Nunito, Varela Round, ...), then Inter, DejaVu Sans; symbols fall back
to DejaVu / FreeSans, emoji to Noto Color Emoji. `-v` prints the mapping. Glyph shapes differ from Roblox's
fonts, sizes and positions do not. kit B (U1): the real Luckiest Guy, Fredoka One and Nunito files in
tools/fixtures/fonts/ (copied from Roblox Studio's content/fonts, all OFL) come first, so the pitch's faces draw as
themselves. Roblox ships only Nunito Regular locally (its other weights are cloud assets), so a Nunito ExtraBold /
Bold / Heavy / Black face draws from Regular made heavier ("faux": a wider advance and a fill-coloured stroke);
`-v` marks it. The report also lists every text that overflows its box or is cut by a clipping ancestor, and the
kit B stroke rule (a classic stroke under an outline; an outline on an opaque panel).

The report on stdout ends with the smallest on-screen text size (px) and every text under the readability floor
(15 px on screens >= 1000 px tall, 14 px below; ARCHITECTURE_V3.md). --grid renders 1920x1080, 1280x720,
390x844 and 844x390 into one sheet.

Needs: lupa, numpy, Pillow (fontTools optional: exact glyph coverage for the font fallback).
"""
import argparse
import json
import math
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

try:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
except ImportError as exc:  # pragma: no cover
    sys.exit("render_gui.py needs numpy and Pillow (%s)" % exc)

try:  # optional: exact glyph coverage per font
    from fontTools.ttLib import TTFont
except Exception:  # pragma: no cover
    TTFont = None

GRID_SIZES = [(1920, 1080), (1280, 720), (390, 844), (844, 390)]
EGG_FILL = 0.9  # (egg-cards) HatchLook.Metrics.EGG_PIC.Fill: the egg's share of its card picture's height
SCENARIOS = ["gallery", "signkit", "lobby", "title", "match", "match:hit", "match:dash", "match:full", "countdown", "party", "party:leader", "results", "pets", "pets:phone", "pets:pick", "pets:sheet", "pets:busy", "loss", "loss:dungeon", "loss:phone",
             "menu:Index", "menu:Stats", "tutorial", "npc", "dev", "toasts", "portal", "portal:Saint:4",
             # kit B U9-9: the lost match's card, the tutorial card the player opened (phones fold it), the "press L" plank
             "results:loss", "tutorial:5:open", "mousehint",
             # Phase 4 (careui): the Home window, the Food Machine list, the garden picker, the Training Place, the EVOLVE
             # confirm, the Champion Ring window and the floating pet cards
             "home", "home:coins", "home:claim", "home:prestige", "homepay:on", "homepay:win", "homepay:guidewin", "feed", "garden", "train", "evolve", "ring", "ring:new", "petcards",
             # Phase 5: the fighter HUD (battleclient), the careui windows, the Neon kit (neonkit), the menu (menu)
             "battle:fighter", "battle:raid", "battle:duel", "battle:spectate", "battle:dungeon", "looks", "looks:epic",
             "stats", "fusion", "fusion:mix", "neon", "neon:window", "neon:hud", "neon:party", "mainmenu", "loading", "settings", "updates",
             # Phase 5 (dungeonclient): the Battle Arena window and its tabs, the Dungeon window / run card views, the
             # Sky Obby picker, the one obby portal
             "arena", "arena:duels", "arena:raid", "arena:leaders", "arena:practice", "arena:dare", "arena:dungeon", "arena:dungeon:party",
             "raidclosed", "raidclosed:page:mid", "raidclosed:gate:mid",  # hc-battle1: the raid closed after a win
             "dungeon", "dungeon:lobby", "dungeon:party", "dungeon:leader", "dungeon:countdown", "dungeon:run", "dungeon:loot",
             "dungeon:treasure", "dungeon:end", "dungeon:wipe", "obby", "obby:party", "obby:toast", "portal:Obby",
             # gui-redo (Task 6): the shared pet picker sheet in its Train, Upgrade and Mix contexts; (Task 8) the
             # Training Place's mats row; (Task 9) the Gifts window: ready, locked; (Task 10) the Play time tab (gift boxes);
             # (Task 11) the Fusion Machine window: fusion = fusion:upgrade (the stack of copies), fusion:mix (the two slots)
             "picker:train", "picker:upgrade", "picker:mix", "train:mats", "daily", "daily:locked", "daily:play",
             "fusion:upgrade",
             # lobby-shop (Task 15): the drawn cut gem (GemIcon) at every size, the piles, the chips, the HUD coin;
             # (Task 19) the three title tags over sketched characters, as they project from 14 / 10 / 30 / 60 studs;
             # (Task 20) the seven GUI eggs (EggArt) and the egg stage core (EggStage) at six moments of a roll;
             # (Task 26) the painted eggs with their VFX, and their small forms (eggs:simple);
             # (Tasks 21/22) the one Shop window on each of its own tabs (Eggs first), and the Eggs tab restricted;
             # (Task 24) the lobby board's SurfaceGui on its three pages, fitted to the screen and from 20 studs;
             # (Task 27) the dressed cutscene: hatch:<rarity>@<s> (a forced x1 pull at <s> s) and hatch3:<s> (x3)
             "gems", "gems:store", "titles", "titles:10", "titles:30", "titles:60",
             "eggs", "eggs:simple", "hatch:strip", "hatch:strip3", "hatch:crack", "hatch:reveal", "hatch:reveal3", "hatch:secret",
             "hatch:epic@3.9", "hatch:legendary@5.3", "hatch:secret@5.9", "hatch3:6.0",
             # (egg-cards, spec 16.18) the flags :pics (the egg_card ids stubbed: the cards draw blender/textures/eggs/*.png)
             # and :3d (Egg3D's MeshLibrary stubbed: the hero eggs' frames drawn from their card pictures, labelled)
             "hatch:strip:pics", "hatch:strip3:pics", "hatch3:4.6:3d:pics",
             "shop", "shop:restricted", "shop:Gems", "shop:Packs", "shop:Passes", "shop:Boosts",
             # (playtest 2026-11-28 C62) the Shop as it SHIPS (the Store switch off): one Eggs tab, and with the gem packs
             "shop:off", "shop:offgems",
             # (shop-area T3) the Secret card away from the Storm Altar (greyed, AltarChip, TRAVEL) and at it
             "shop_secret_locked", "shop_secret_altar",
             "lobbyboard", "lobbyboard:2", "lobbyboard:3",
             # (kit-b gate U9 round 3) every documented variant the U9 completeness gate missed (stroke_walk walks this
             # list; smoke_gate_scenarios.py fails when a documented form of dump_gui.lua's header is not in it):
             # the Sky Trove, the Credits / Settings / Updates over the HUD, the lobby gift / boost chips / side hint,
             # the week's confetti, the world boards (homes, arena), the gardening question, the battle phases and the
             # ring rounds, the arena's side card / Prestige team / new team, the ring with a record
             "trove", "trove:done", "trove:preview", "trove:soon", "mainmenu:credits", "settings:hud", "updates:hud",
             "lobby:gift", "lobby:boosts", "lobby:hint", "lobby:hintbad", "daily:week", "homepads", "arenaboards",
             "pets:recall",
             # (playtest 2026-11-28 C62) the Phase 3 battle:trial:* phases and battle:duel:overtime are gone: BattleSim 10.5
             # deleted the Trial setup and Overtime, so they rendered other states (a ring round, a plain duel); the fight
             # phases live on the Phase 5 modes (battle:dungeon:ready, battle:raid:ready ...)
             "battle:dungeon:ready", "battle:dungeon:lost", "battle:dungeon:cleared",
             "battle:ring:fight8", "battle:ring:next8", "battle:ring:result8", "battle:ring:record8",
             "arena:side", "arena:team4", "arena:newteam", "ring:record", "battle", "hatch3",
             # (Pitch 2 world lane, look review r0) the world parts of items 04 B / 13 A by their real builders, mirrored
             # into WorldMirror at their on-screen size, and the folded menu tab with its red '!' block
             "lobby:fold", "worldui", "worldui:npc", "worldui:prompt", "worldui:altar", "worldui:gates", "worldui:hits", "worldui:places", "worldui:places2", "worldui:poster",
             "worldui:guide", "worldui:guideahead", "worldui:guidenear", "worldui:guidetilt", "worldui:guidehere"]

# ---------------------------------------------------------------------------------------------------
# Lua world (booted the way tools/smoke.py boots its client world)
# ---------------------------------------------------------------------------------------------------
ENGINES = ["luajit21", "luajit20", "lua54", "lua53", "lua55", "lua52"]


def load_engine(preferred=None):
    import importlib

    try:
        import lupa  # noqa: F401
    except ImportError:
        sys.exit("render_gui.py needs lupa:  pip install lupa")
    order = ([preferred] if preferred else []) + [e for e in ENGINES if e != preferred]
    for name in order:
        try:
            return name, importlib.import_module("lupa." + name)
        except Exception:
            continue
    sys.exit("no usable lupa Lua engine found (pip install --upgrade lupa)")


def script_class(filename):
    if filename.endswith(".server.lua") or filename.endswith(".server.luau"):
        return "Script", filename.rsplit(".server.", 1)[0]
    if filename.endswith(".client.lua") or filename.endswith(".client.luau"):
        return "LocalScript", filename.rsplit(".client.", 1)[0]
    if filename.endswith(".lua") or filename.endswith(".luau"):
        return "ModuleScript", filename.rsplit(".", 1)[0]
    return None, None


def fs_node(path, name=None):
    """A file or directory under src/ as a mount spec, like Rojo would sync it."""
    if os.path.isdir(path):
        spec = {"name": name or os.path.basename(path), "class": "Folder", "children": []}
        entries = sorted(os.listdir(path))
        init = next((e for e in entries if e in ("init.lua", "init.server.lua", "init.client.lua")), None)
        for e in entries:
            if e == init or e.startswith(".") or e.endswith(".meta.json"):
                continue
            child = fs_node(os.path.join(path, e))
            if child:
                spec["children"].append(child)
        if init:
            spec["class"] = script_class(init)[0]
            spec["source"] = open(os.path.join(path, init), encoding="utf-8").read()
            spec["path"] = os.path.relpath(os.path.join(path, init), ROOT)
        return spec
    cls, stem = script_class(os.path.basename(path))
    if not cls:
        return None
    return {"name": name or stem, "class": cls, "source": open(path, encoding="utf-8").read(),
            "path": os.path.relpath(path, ROOT), "children": []}


def project_mounts():
    with open(os.path.join(ROOT, "default.project.json"), encoding="utf-8") as fh:
        project = json.load(fh)
    mounts = []

    def walk(node, path):
        for key, value in node.items():
            if key.startswith("$") or not isinstance(value, dict):
                continue
            sub = path + [key]
            if "$path" in value:
                mounts.append(("/".join(sub), os.path.join(ROOT, value["$path"])))
            walk(value, sub)

    walk(project["tree"], [])
    return mounts


class LuaWorld:
    """One booted mock client DataModel with src/ mounted."""

    def __init__(self, touch=False, engine=None, echo=False, measure=None):
        name, module = load_engine(engine)
        self.rt = module.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
        g = self.rt.globals()
        g.MOCK_SRC = open(os.path.join(HERE, "robloxmock.lua"), encoding="utf-8").read()
        self.mock = self.rt.eval(
            "function() local load_ = loadstring or load; local f, e = load_(MOCK_SRC, '=tools/robloxmock.lua'); "
            "if not f then error(e, 0) end; return f() end")()
        g.Mock = self.mock
        with open(os.path.join(HERE, "roblox-api.json"), encoding="utf-8") as fh:
            api = json.load(fh)
        t = self.rt.table_from
        self.mock.Configure(t({
            "creatableClasses": t(api.get("creatableClasses", [])),
            "services": t(api.get("services", [])),
            "options": t({"StrictMembers": False, "Echo": bool(echo), "Watchdog": False,
                          "StepSize": 1.0 / 30, "SliceLimit": 300.0}),
        }))
        self.mock.Boot("client", t({"localName": "SkyClimber", "localUserId": 4242, "touch": bool(touch)}))
        roots = {}
        for inst_path, directory in project_mounts():
            if not os.path.isdir(directory):
                continue
            parent = self.mock.GetPath("/".join(inst_path.split("/")[:-1]), "Folder")
            self.mock.Mount(parent, self.to_lua(fs_node(directory, inst_path.split("/")[-1])))
            roots[os.path.basename(directory)] = inst_path
        g.ROOTS = t(roots)
        if measure is not None:
            g.GUI_MEASURE = measure
        self.engine = name

    def to_lua(self, value):
        if isinstance(value, dict):
            return self.rt.table_from({k: self.to_lua(v) for k, v in value.items()})
        if isinstance(value, (list, tuple)):
            return self.rt.table_from([self.to_lua(v) for v in value])
        return value

    def script_errors(self):
        out = []
        errors = self.mock.Errors
        n = len(errors) if errors is not None else 0
        for i in range(1, n + 1):
            out.append(str(errors[i]["msg"]))
        return out

    def warnings(self):
        out = []
        lines = self.mock.Output
        n = len(lines) if lines is not None else 0
        for i in range(1, n + 1):
            if lines[i]["kind"] == "warn":
                out.append(str(lines[i]["text"]))
        return out

    def dump(self, scenario, width, height, touch, out=None, sheets=False, boss=None, fallback=False, hudslim=None, hudarc=None):
        g = self.rt.globals()
        spec = {"scenario": scenario, "width": width, "height": height, "touch": bool(touch)}
        if out:
            spec["out"] = out
        if hudslim:
            spec["hudslim"] = hudslim  # (pitch 6 mock-up) workspace.HudSlim, client/Controllers/HudSlimMock.lua
        if hudarc:
            spec.update(hudarc)  # (pitch 7 mock-up) workspace.HudArc, client/Controllers/HudArcMock.lua: hudarc_spec()
        if boss:
            # (fix6 look0 #1) a battle:raid* dump's boss id (dump_gui.lua; default storm_titan)
            spec["boss"] = boss
        if sheets:
            # (Pitch 2 items 9 B / 10 A) preview the upload sheets: stub ids for this render only (tools/dump_gui.lua)
            spec["sheets"] = True
        if fallback:
            # (I1 / I2 uploaded) Config.IconSheet.Id / MachineSheet.Id forced to 0 for this render only: the 9 x 9 glyphs
            # and the drawn machines a place without the sheets falls back to (tools/dump_gui.lua)
            spec["fallback"] = True
        g.DUMP = self.rt.table_from(spec)
        # (Pitch 2 fix round B) a phone's real top bar on a touch render: Roblox's buttons on the left (112 px), the "..."
        # button on the right (72 px), a 58 px band (GuiService.TopbarInset). Unset (nil, a desktop render) the game takes
        # its PC fallback, which squeezed a portrait phone's top-bar buttons to 31 px (tools/test_render_topbar.py)
        set_inset = self.rt.eval("function(w) if w then Mock.TopbarInset = Rect.new(112, 0, w - 72, 58) else Mock.TopbarInset = nil end end")
        set_inset(width if touch else None)
        g.DUMP_SRC = open(os.path.join(HERE, "dump_gui.lua"), encoding="utf-8").read()
        runner = self.rt.eval(
            "function() local load_ = loadstring or load; local f, e = load_(DUMP_SRC, '=tools/dump_gui.lua'); "
            "if not f then error(e, 0) end; return f() end")
        result = runner()
        text = result[0] if isinstance(result, tuple) else result
        if isinstance(text, bytes):
            text = text.decode("utf-8")
        return json.loads(text)


def hudarc_spec(args):
    """(pitch 7 mock-up) the switch, the pets' places on the backdrop (far to near; my two helpers = the two nearest to my
    pet on my side) and the helpers' faces, for tools/dump_gui.lua"""
    if not args.hudarc:
        return None
    out = {"hudarc": args.hudarc}
    if args.hudarc_heads:
        with open(args.hudarc_heads, encoding="utf-8") as fh:
            heads = json.load(fh)
        me = next((h for h in heads if h["mine"]), None)
        near = sorted((h for h in heads if h["side"] == 1 and not h["mine"]), key=lambda h: (h["x"] - me["x"]) ** 2 + (h["y"] - me["y"]) ** 2)[:2] if me else []
        kind = lambda h: "m" if h["mine"] else ("e" if h["side"] != 1 else ("h" if h in near else "a"))
        out["hudarc_heads"] = ";".join("%.1f,%.1f,%.3f,%s" % (h["x"], h["y"], h["hp"], kind(h)) for h in sorted(heads, key=lambda h: -h["z"]))
    for i, png in enumerate((args.hudarc_faces or "").split(",")):
        if png:
            out["hudarc_face%d" % (i + 1)] = os.path.abspath(png)
    return out


def is_touch(width, height, flag):
    if flag is not None:
        return flag
    return min(width, height) <= 500


def dump_scenario(scenario, width, height, touch, fonts, json_out=None, engine=None, echo=False, verbose=False, sheets=False,
                  boss=None, fallback=False, hudslim=None, hudarc=None):
    if sheets and fallback:
        raise SystemExit("--sheets and --fallback do not go together")
    world = LuaWorld(touch, engine, echo, fonts.measure_em)
    try:
        data = world.dump(scenario, width, height, touch, json_out, sheets=sheets, boss=boss, fallback=fallback, hudslim=hudslim, hudarc=hudarc)
    except Exception as exc:  # a Lua error: its message plus the game's own errors
        msg = str(exc).split("\nstack traceback:")[0].replace("dump_gui: ", "")
        extra = world.script_errors()
        if extra:
            msg += "\nscript errors:\n  " + "\n  ".join(e.splitlines()[0] for e in extra[:8])
        raise SystemExit("dump failed (%s at %dx%d): %s" % (scenario, width, height, msg))
    data["errors"] = world.script_errors()
    data["warnings"] = world.warnings()
    if json_out:  # keep the errors in the file too
        with open(json_out, "w", encoding="utf-8") as fh:
            json.dump(data, fh)
    return data


# ---------------------------------------------------------------------------------------------------
# Fonts: Roblox font names -> installed files, glyph fallback, colour emoji, metrics
# ---------------------------------------------------------------------------------------------------
HEAVY_ROUNDED = [("Fredoka One", None), ("Fredoka", "Bold"), ("Fredoka", "SemiBold"), ("Baloo 2", "ExtraBold"),
                 ("Nunito", "Black"), ("Nunito", "ExtraBold"), ("Varela Round", None), ("M PLUS Rounded 1c", "ExtraBold"),
                 ("Quicksand", "Bold"), ("Inter", "ExtraBold"), ("Montserrat", "ExtraBold"), ("DejaVu Sans", "Bold"),
                 ("Liberation Sans", "Bold"), ("FreeSans", "Bold")]
BLACK_ROUNDED = [("Nunito", "Black"), ("Fredoka", "Bold"), ("M PLUS Rounded 1c", "Black"), ("Baloo 2", "ExtraBold"),
                 ("Inter", "Black"), ("Montserrat", "Black"), ("DejaVu Sans", "Bold"), ("Liberation Sans", "Bold"),
                 ("FreeSans", "Bold")]
BOLD_ROUNDED = [("Nunito", "ExtraBold"), ("Nunito", "Bold"), ("Varela Round", None), ("Fredoka", "SemiBold"),
                ("M PLUS Rounded 1c", "Bold"), ("Quicksand", "Bold"), ("Inter", "Bold"), ("Montserrat", "Bold"),
                ("DejaVu Sans", "Bold"), ("Liberation Sans", "Bold"), ("FreeSans", "Bold")]
MEDIUM = [("Nunito", "SemiBold"), ("Inter", "SemiBold"), ("Inter", "Medium"), ("DejaVu Sans", "Book"),
          ("Liberation Sans", "Regular"), ("FreeSans", None)]
REGULAR = [("Liberation Sans", "Regular"), ("Inter", "Regular"), ("DejaVu Sans", "Book"), ("FreeSans", None)]
SANS_BOLD = [("Liberation Sans", "Bold"), ("Inter", "Bold"), ("DejaVu Sans", "Bold"), ("FreeSans", "Bold")]
SERIF = [("Caladea", "Bold Italic"), ("DejaVu Serif", "Bold"), ("Liberation Serif", "Bold"), ("FreeSerif", "Bold")]
MONO = [("DejaVu Sans Mono", "Book"), ("Liberation Mono", "Regular"), ("FreeMono", None)]
MONO_BOLD = [("DejaVu Sans Mono", "Bold"), ("Liberation Mono", "Bold"), ("FreeMono", "Bold")]
SYMBOL_FALLBACKS = [("DejaVu Sans", "Bold"), ("DejaVu Sans", "Book"), ("FreeSans", "Bold"), ("FreeSerif", None),
                    ("Unifont", None), ("Segoe UI Symbol", None)]
# a Windows machine has none of the above: its own fonts, so the sheets still show their text
WINDOWS_FALLBACKS = [("Arial Rounded MT Bold", None), ("Segoe UI", "Bold"), ("Arial", "Bold"), ("Arial", None)]

# kit B (U1): the pitch's faces first (tools/fixtures/fonts), then today's stand-ins; the heavy Nunito faces of the
# FontFace roles (dump_gui.lua names them "NunitoExtraBold", "NunitoBoldItalic", ...)
NUNITO_HEAVY = [("Nunito", "ExtraBold"), ("Nunito", "Bold"), ("Nunito", None)] + BOLD_ROUNDED
NUNITO_REGULAR = [("Nunito", None)] + MEDIUM
# a heavy face the fixtures only have as Regular: (advance scale, stroke in em) for the faux weight
FAUX_WEIGHT = {"nunitoextrabold": (1.07, 0.035), "nunitoextrabolditalic": (1.07, 0.035), "nunitoheavy": (1.09, 0.045),
               "nunitoblack": (1.10, 0.05), "nunitobold": (1.05, 0.025), "nunitobolditalic": (1.05, 0.025),
               "nunitosemibold": (1.03, 0.015)}
FIXTURE_FONT_DIR = os.path.join(HERE, "fixtures", "fonts")

ROBLOX_FONTS = {
    "nunitoextrabold": NUNITO_HEAVY, "nunitoextrabolditalic": NUNITO_HEAVY, "nunitoheavy": NUNITO_HEAVY,
    "nunitoblack": NUNITO_HEAVY, "nunitobold": NUNITO_HEAVY, "nunitobolditalic": NUNITO_HEAVY,
    "nunitosemibold": NUNITO_HEAVY,
    "fredokaone": HEAVY_ROUNDED, "bangers": HEAVY_ROUNDED, "cartoon": HEAVY_ROUNDED, "permanentmarker": HEAVY_ROUNDED,
    "luckiestguy": [("Luckiest Guy", None)] + BLACK_ROUNDED, "gothamblack": BLACK_ROUNDED, "buildersansextrabold": HEAVY_ROUNDED,
    "gothambold": BOLD_ROUNDED, "gothamsemibold": BOLD_ROUNDED, "gothamssm": BOLD_ROUNDED, "buildersansbold": BOLD_ROUNDED,
    "gothammedium": MEDIUM, "gotham": MEDIUM, "buildersans": MEDIUM, "buildersansmedium": MEDIUM, "nunito": NUNITO_REGULAR,
    "montserrat": MEDIUM, "sourcesans": REGULAR, "sourcesanslight": REGULAR, "sourcesansitalic": REGULAR,
    "arial": REGULAR, "legacy": REGULAR, "roboto": REGULAR, "ubuntu": REGULAR, "sourcesansbold": SANS_BOLD,
    "sourcesanssemibold": SANS_BOLD, "arialbold": SANS_BOLD, "highway": SANS_BOLD, "montserratbold": SANS_BOLD,
    "montserratblack": BLACK_ROUNDED, "fondamento": SERIF, "antique": SERIF, "garamond": SERIF, "merriweather": SERIF,
    "code": MONO, "robotomono": MONO, "arcade": MONO_BOLD, "sciFi": MONO_BOLD,
}
EMOJI_SIZE = 109  # Noto Color Emoji is a bitmap font with one strike
# code points below U+1F000 that default to emoji presentation (the rest of the BMP draws as text glyphs)
EMOJI_BMP = set([0x231A, 0x231B, 0x23F0, 0x23F3, 0x25FD, 0x25FE, 0x2614, 0x2615, 0x267F, 0x2693, 0x26A1, 0x26AA,
                 0x26AB, 0x26BD, 0x26BE, 0x26C4, 0x26C5, 0x26CE, 0x26D4, 0x26EA, 0x26F2, 0x26F3, 0x26F5, 0x26FA,
                 0x26FD, 0x2705, 0x270A, 0x270B, 0x2728, 0x274C, 0x274E, 0x2753, 0x2754, 0x2755, 0x2757, 0x2795,
                 0x2796, 0x2797, 0x27B0, 0x27BF, 0x2B1B, 0x2B1C, 0x2B50, 0x2B55]
                + list(range(0x23E9, 0x23ED)) + list(range(0x2648, 0x2654)))
ZERO_WIDTH = set([0x200B, 0x200C, 0x200D, 0xFE0E, 0xFE0F])
FONT_DIRS = ["/usr/share/fonts", "/usr/local/share/fonts", os.path.expanduser("~/.fonts"),
             os.path.expanduser("~/.local/share/fonts"), "/Library/Fonts", "/System/Library/Fonts",
             "C:\\Windows\\Fonts"]


def fixture_fonts():
    """The kit B faces in tools/fixtures/fonts (found first, whatever the machine has installed)."""
    out = []
    if not os.path.isdir(FIXTURE_FONT_DIR):
        return out
    for f in sorted(os.listdir(FIXTURE_FONT_DIR)):
        if not f.lower().endswith((".ttf", ".otf")):
            continue
        path = os.path.join(FIXTURE_FONT_DIR, f)
        try:
            fam, style = ImageFont.truetype(path, 12).getname()
        except Exception:
            continue
        out.append((path, [str(fam).lower()], [str(style).lower()], 0))
    return out


def discover_fonts():
    """Installed fonts: [(path, [families lower], [styles lower], index)]: the fixtures, then fc-list or the font dirs."""
    return fixture_fonts() + system_fonts()


def system_fonts():
    out = []
    try:
        proc = subprocess.run(["fc-list", "--format", "%{file}\t%{family}\t%{style}\t%{index}\n"],
                              capture_output=True, text=True, timeout=20)
        for line in proc.stdout.splitlines():
            parts = line.split("\t")
            if len(parts) < 4 or not parts[0]:
                continue
            fams = [f.strip().lower() for f in parts[1].split(",") if f.strip()]
            styles = [s.strip().lower() for s in parts[2].split(",") if s.strip()]
            try:
                index = int(parts[3] or 0)
            except ValueError:
                index = 0
            out.append((parts[0], fams, styles, index))
    except Exception:
        out = []
    if out:
        return out
    for base in FONT_DIRS:
        if not os.path.isdir(base):
            continue
        for dirpath, _, files in os.walk(base):
            for f in files:
                if not f.lower().endswith((".ttf", ".otf")):
                    continue
                path = os.path.join(dirpath, f)
                try:
                    fam, style = ImageFont.truetype(path, 12).getname()
                except Exception:
                    continue
                out.append((path, [str(fam).lower()], [str(style).lower()], 0))
    return out


class FontBook:
    def __init__(self):
        self.installed = discover_fonts()
        self.chains = {}
        self.faux = {}  # font name key -> (advance scale, stroke em) when a heavy face draws from a lighter file
        self.cmaps = {}
        self.fonts = {}
        self.em_cache = {}
        self.emoji_cache = {}
        self.symbols = [p for p in (self.find(f, s) for f, s in SYMBOL_FALLBACKS) if p]
        self.emoji_path = self.find("Noto Color Emoji", None)
        self.tool_path = self.find("DejaVu Sans", "Bold") or self.find("Inter", "Bold")
        self.emoji_font = None
        if self.emoji_path:
            try:
                self.emoji_font = ImageFont.truetype(self.emoji_path[0], EMOJI_SIZE, index=self.emoji_path[1])
            except Exception:
                self.emoji_font = None

    def find(self, family, style):
        family = family.lower()
        best = None
        for path, fams, styles, index in self.installed:
            if family not in fams:
                continue
            first = styles[0] if styles else "regular"
            if style is None:
                if "italic" in first or "oblique" in first:
                    continue
                score = 0 if first in ("regular", "book", "normal") else 1
            elif first == style.lower():
                score = 0
            else:
                continue
            if index:
                score += 2
            if best is None or score < best[0]:
                best = (score, path, index)
        return (best[1], best[2]) if best else None

    def chain(self, name):
        """[(path, index)...] for a Roblox font name: the first installed candidate, then the symbol fallbacks."""
        key = re.sub(r"[^a-z0-9]", "", str(name).lower())
        if key in self.chains:
            return self.chains[key]
        candidates = ROBLOX_FONTS.get(key)
        if candidates is None:
            candidates = BOLD_ROUNDED
        primary = None
        picked = None
        for fam, style in list(candidates) + WINDOWS_FALLBACKS:
            primary = self.find(fam, style)
            if primary:
                picked = (fam, style)
                break
        if key in FAUX_WEIGHT and picked == ("Nunito", None):
            self.faux[key] = FAUX_WEIGHT[key]
        out = []
        for p in ([primary] if primary else []) + self.symbols:
            if p not in out:
                out.append(p)
        self.chains[key] = out
        return out

    def mapping(self, names):
        lines = []
        for n in names:
            ch = self.chain(n)
            faux = self.faux_of(n)
            lines.append("  %-20s -> %s%s" % (n, os.path.basename(ch[0][0]) if ch else "Pillow default",
                                               "  (faux weight x%.2f)" % faux[0] if faux[1] else ""))
        return lines

    def faux_of(self, name):
        """(advance scale, stroke em) of a heavy face drawn from a lighter file; (1.0, 0.0) otherwise."""
        key = re.sub(r"[^a-z0-9]", "", str(name).lower())
        self.chain(name)
        return self.faux.get(key, (1.0, 0.0))

    def cmap(self, ref):
        if ref in self.cmaps:
            return self.cmaps[ref]
        cps = None
        if TTFont is not None:
            try:
                tt = TTFont(ref[0], fontNumber=ref[1], lazy=True)
                cps = set(tt.getBestCmap() or {})
                tt.close()
            except Exception:
                cps = None
        self.cmaps[ref] = cps
        return cps

    def has(self, ref, cp):
        cps = self.cmap(ref)
        if cps is None:  # no fontTools: assume the primary covers Latin, the fallbacks the rest
            return cp < 0x250 or ref in self.symbols
        return cp in cps

    def font(self, ref, size):
        key = (ref, round(size, 2))
        f = self.fonts.get(key)
        if f is None:
            try:
                f = ImageFont.truetype(ref[0], max(1.0, size), index=ref[1], layout_engine=ImageFont.Layout.BASIC)
            except Exception:
                try:
                    f = ImageFont.load_default(size=max(1.0, size))
                except TypeError:
                    f = ImageFont.load_default()
            self.fonts[key] = f
        return f

    def is_emoji(self, cp, nxt):
        if self.emoji_font is None or not self.has(self.emoji_path, cp):
            return False
        return cp >= 0x1F000 or cp in EMOJI_BMP or nxt == 0xFE0F

    def runs(self, name, text):
        """Splits text into [(ref | 'emoji', substring)] by glyph coverage."""
        chain = self.chain(name)
        out = []
        for i, ch in enumerate(text):
            cp = ord(ch)
            if cp in ZERO_WIDTH:
                continue
            nxt = ord(text[i + 1]) if i + 1 < len(text) else 0
            if self.is_emoji(cp, nxt):
                ref = "emoji"
            else:
                ref = chain[0] if chain else None
                if cp > 0x7E or ch == "\t":
                    for cand in chain:
                        if self.has(cand, cp):
                            ref = cand
                            break
            if out and out[-1][0] == ref:
                out[-1] = (ref, out[-1][1] + ch)
            else:
                out.append((ref, ch))
        return out

    def run_em(self, ref, s):
        key = (ref, s)
        w = self.em_cache.get(key)
        if w is None:
            s2 = s.replace("\t", "    ")
            if ref == "emoji":
                w = self.emoji_font.getlength(s2) / EMOJI_SIZE * 0.92
            elif ref is None:
                w = 0.55 * len(s2)
            else:
                w = self.font(ref, 1000).getlength(s2) / 1000.0
            self.em_cache[key] = w
        return w

    def measure_em(self, name, text):
        """Advance width of text in em (the GUI_MEASURE callback of dump_gui.lua)."""
        if isinstance(name, bytes):
            name = name.decode("utf-8", "replace")
        if isinstance(text, bytes):
            text = text.decode("utf-8", "replace")
        key = (name, text)
        w = self.em_cache.get(key)
        if w is None:
            chain = self.chain(name)
            scale = self.faux_of(name)[0]
            w = sum(self.run_em(ref, s) * (scale if chain and ref == chain[0] else 1.0) for ref, s in self.runs(name, text))
            self.em_cache[key] = w
        return w

    def width(self, name, text, size):
        return self.measure_em(name, text) * size

    def metrics(self, name, size):
        chain = self.chain(name)
        if not chain:
            return size * 0.8, size * 0.2
        asc, desc = self.font(chain[0], 1000).getmetrics()
        return asc / 1000.0 * size, desc / 1000.0 * size

    def emoji_image(self, s, size):
        key = (s, round(size, 1))
        img = self.emoji_cache.get(key)
        if img is None:
            f = self.emoji_font
            asc, desc = f.getmetrics()
            w = int(math.ceil(f.getlength(s))) + 4
            big = Image.new("RGBA", (w, asc + desc + 4), (0, 0, 0, 0))
            ImageDraw.Draw(big).text((2, asc + 2), s, font=f, embedded_color=True, anchor="ls")
            k = size * 0.92 / EMOJI_SIZE
            img = big.resize((max(1, int(round(big.width * k))), max(1, int(round(big.height * k)))), Image.LANCZOS)
            self.emoji_cache[key] = (img, (asc + 2) * k, 2 * k)
            img = self.emoji_cache[key]
        return img


# ---------------------------------------------------------------------------------------------------
# Text layout (rich text, wrapping, TextScaled, truncation)
# ---------------------------------------------------------------------------------------------------
ENTITIES = {"lt": "<", "gt": ">", "amp": "&", "quot": '"', "apos": "'"}


def parse_color(value):
    value = value.strip()
    m = re.match(r"^#?([0-9a-fA-F]{6})$", value)
    if m:
        h = m.group(1)
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
    m = re.match(r"^rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)$", value)
    if m:
        return tuple(min(255, int(m.group(i))) for i in (1, 2, 3))
    return None


def styled_chars(text, rich):
    """[(char, colour | None)] with <font color> / <br/> / entities resolved (other tags dropped)."""
    if not rich:
        return [(c, None) for c in text]
    out = []
    stack = []
    pos = 0
    for m in re.finditer(r"<[^>]*>|&(\w+);", text):
        for c in text[pos:m.start()]:
            out.append((c, stack[-1] if stack else None))
        token = m.group(0)
        if token.startswith("&"):
            out.append((ENTITIES.get(m.group(1), token), stack[-1] if stack else None))
        else:
            tag = token[1:-1].strip()
            low = tag.lower()
            if re.match(r"^br\s*/?$", low):
                out.append(("\n", None))
            elif low.startswith("font"):
                cm = re.search(r"color\s*=\s*[\"']([^\"']+)[\"']", tag, re.I)
                stack.append(parse_color(cm.group(1)) if cm else (stack[-1] if stack else None))
            elif low.startswith("/font") and stack:
                stack.pop()
        pos = m.end()
    for c in text[pos:]:
        out.append((c, stack[-1] if stack else None))
    return out


def join(chars):
    return "".join(c for c, _ in chars)


def wrap_lines(fonts, font, chars, size, limit):
    """Greedy word wrap on spaces like Roblox (long words break). limit None = no wrapping."""
    lines = []
    para = []
    paragraphs = []
    for item in chars:
        if item[0] == "\n":
            paragraphs.append(para)
            para = []
        else:
            para.append(item)
    paragraphs.append(para)
    for para in paragraphs:
        if limit is None or fonts.width(font, join(para), size) <= limit + 0.01:
            lines.append(para)
            continue
        words, cur = [], []
        for item in para:
            if item[0] == " ":
                if cur:
                    words.append(cur)
                cur = []
            else:
                cur.append(item)
        if cur:
            words.append(cur)
        line = []
        for word in words:
            candidate = line + [(" ", line[-1][1])] + word if line else word
            if fonts.width(font, join(candidate), size) <= limit + 0.01:
                line = candidate
                continue
            if line:
                lines.append(line)
                line = []
            if fonts.width(font, join(word), size) <= limit + 0.01:
                line = word
                continue
            piece = []  # a word longer than the line: break it
            for item in word:
                if piece and fonts.width(font, join(piece + [item]), size) > limit + 0.01:
                    lines.append(piece)
                    piece = []
                piece.append(item)
            line = piece
        lines.append(line)
    return lines


def text_fits(fonts, font, chars, size, w, h, line_height):
    lines = wrap_lines(fonts, font, chars, size, w)
    if len(lines) * size * line_height > h + 0.01:
        return False
    return all(fonts.width(font, join(l), size) <= w + 0.01 for l in lines)


def layout_text(fonts, tx, aw, ah):
    """-> (size px, [lines of (char, colour)]) for a text node inside an area of aw x ah px."""
    chars = styled_chars(tx.get("text", ""), tx.get("rich"))
    font = tx.get("font", "SourceSans")
    lh = float(tx.get("lineHeight", 1) or 1)
    size = float(tx.get("size", 14))
    if tx.get("scaled"):
        lo = max(1, int(math.floor(float(tx.get("minSize", 1)))))
        hi = max(lo, int(math.floor(float(tx.get("maxSize", 100)))))
        best = lo
        a, b = lo, hi
        while a <= b:  # largest size that fits (Roblox searches whole pixels)
            mid = (a + b) // 2
            if text_fits(fonts, font, chars, mid, aw, ah, lh):
                best = mid
                a = mid + 1
            else:
                b = mid - 1
        size = float(best)
    wrap = bool(tx.get("wrapped") or tx.get("scaled"))
    lines = wrap_lines(fonts, font, chars, size, aw if wrap else None)
    trunc = tx.get("truncate", "None")
    if trunc and trunc != "None":
        ell = "\u2026"
        if wrap:
            fit = max(1, int(math.floor((ah + 0.01) / (size * lh))))
            if len(lines) > fit:
                lines = lines[:fit]
                last = lines[-1]
                colour = last[-1][1] if last else None
                while last and fonts.width(font, join(last) + ell, size) > aw + 0.01:
                    last = last[:-1]
                lines[-1] = last + [(ell, colour)]
        else:
            out = []
            for line in lines:
                if fonts.width(font, join(line), size) > aw + 0.01:
                    colour = line[-1][1] if line else None
                    while line and fonts.width(font, join(line) + ell, size) > aw + 0.01:
                        line = line[:-1]
                    line = line + [(ell, colour)]
                out.append(line)
            lines = out
    return size, lines


# ---------------------------------------------------------------------------------------------------
# Paint helpers (all coordinates in supersampled canvas pixels)
# ---------------------------------------------------------------------------------------------------
def rr(draw, x0, y0, x1, y1, r, fill):
    if x1 - x0 < 0.5 or y1 - y0 < 0.5:
        return
    r = max(0.0, min(r, (x1 - x0) / 2.0, (y1 - y0) / 2.0))
    box = [x0, y0, x1 - 1, y1 - 1]
    if box[2] < box[0] or box[3] < box[1]:
        return
    if r < 0.75:
        draw.rectangle(box, fill=fill)
    else:
        draw.rounded_rectangle(box, radius=r, fill=fill)


def intersect(a, b):
    if a is None:
        return b
    if b is None:
        return a
    r = (max(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), min(a[3], b[3]))
    return r


# Roblox's built-in client content (rbxasset://textures/...): drawn from a local Roblox install when one is found (env
# NC_RBX_CONTENT = a content folder, else the newest %LOCALAPPDATA%/Roblox/Versions/*/content), else the placeholder
_BUILTIN = {}


def builtin_roots():
    roots = []
    env = os.environ.get("NC_RBX_CONTENT")
    if env and os.path.isdir(env):
        roots.append(env)
    for base in [os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "Versions"),
                 "C:\\Program Files (x86)\\Roblox\\Versions", "C:\\Program Files\\Roblox\\Versions"]:
        if not os.path.isdir(base):
            continue
        found = []
        for d in os.listdir(base):
            c = os.path.join(base, d, "content")
            if os.path.isdir(os.path.join(c, "textures")):
                found.append((os.path.getmtime(c), c))
        roots.extend(c for _, c in sorted(found, reverse=True))
    return roots


def builtin_texture(src):
    """rbxasset://<path> -> an RGBA PIL image of the client's own content file, or None."""
    m = re.match(r"^rbxasset://(.+)$", str(src or ""))
    if not m:
        return None
    rel = m.group(1)
    if rel in _BUILTIN:
        return _BUILTIN[rel]
    img = None
    for root in builtin_roots():
        path = os.path.join(root, *rel.split("/"))
        if os.path.isfile(path):
            try:
                img = Image.open(path).convert("RGBA")
            except Exception:
                img = None
            break
    _BUILTIN[rel] = img
    return img


def gradient_field(g, rect, px0, py0, pw, ph):
    """UIGradient over rect, sampled on a pw x ph patch at (px0, py0): (rgb 0..255 float [h,w,3], alpha [h,w])."""
    x0, y0, x1, y1 = rect
    rw, rh = max(x1 - x0, 1e-6), max(y1 - y0, 1e-6)
    off = g.get("offset") or [0, 0]
    xs = (np.arange(pw, dtype=np.float32) + px0 + 0.5 - x0) / rw - float(off[0]) - 0.5
    ys = (np.arange(ph, dtype=np.float32) + py0 + 0.5 - y0) / rh - float(off[1]) - 0.5
    th = math.radians(float(g.get("rot", 0) or 0))
    t = np.clip(0.5 + xs[None, :] * math.cos(th) + ys[:, None] * math.sin(th), 0.0, 1.0)
    cols = sorted(g.get("colors") or [[0, 255, 255, 255], [1, 255, 255, 255]], key=lambda k: k[0])
    times = [c[0] for c in cols]
    rgb = np.stack([np.interp(t, times, [c[i] for c in cols]) for i in (1, 2, 3)], axis=-1)
    tr = sorted(g.get("transparency") or [[0, 0], [1, 0]], key=lambda k: k[0])
    alpha = 1.0 - np.interp(t, [k[0] for k in tr], [k[1] for k in tr])
    return rgb.astype(np.float32), alpha.astype(np.float32)


class Layer:
    """An RGBA image whose top-left sits at (ox, oy) in canvas pixels."""

    def __init__(self, img, ox=0, oy=0):
        self.img, self.ox, self.oy = img, ox, oy


# ---------------------------------------------------------------------------------------------------
# Renderer
# ---------------------------------------------------------------------------------------------------
class GuiRenderer:
    def __init__(self, dump, fonts, ss=2, bg="lobby", chrome=True, labels=True, boxes=False, mark_small=None):
        self.dump = dump
        self.fonts = fonts
        self.ss = max(1, int(ss))
        self.W, self.H = int(dump["viewport"][0]), int(dump["viewport"][1])
        self.bg = bg
        self.chrome = chrome
        self.labels = labels
        self.boxes = boxes
        self.mark_small = mark_small
        self.texts = []
        self.drawn = 0
        self.box_list = []

    # -- geometry -----------------------------------------------------------------------------------
    def rect(self, n):
        s = self.ss
        return (n["x"] * s, n["y"] * s, (n["x"] + n["w"]) * s, (n["y"] + n["h"]) * s)

    def composite(self, layer, patch, x0, y0, clip):
        """alpha-composites patch (canvas coords x0, y0) onto layer, inside clip (canvas rect) and the layer."""
        lx0, ly0 = layer.ox, layer.oy
        lx1, ly1 = lx0 + layer.img.width, ly0 + layer.img.height
        bx0, by0 = int(x0), int(y0)
        bx1, by1 = bx0 + patch.width, by0 + patch.height
        ix0, iy0, ix1, iy1 = max(bx0, lx0), max(by0, ly0), min(bx1, lx1), min(by1, ly1)
        if clip is not None:
            ix0, iy0 = max(ix0, int(math.floor(clip[0]))), max(iy0, int(math.floor(clip[1])))
            ix1, iy1 = min(ix1, int(math.ceil(clip[2]))), min(iy1, int(math.ceil(clip[3])))
        if ix1 <= ix0 or iy1 <= iy0:
            return
        crop = patch.crop((ix0 - bx0, iy0 - by0, ix1 - bx0, iy1 - by0))
        layer.img.alpha_composite(crop, dest=(ix0 - lx0, iy0 - ly0))

    @staticmethod
    def with_alpha(img, factor):
        if factor >= 0.999:
            return img
        a = img.getchannel("A").point(lambda v: int(v * max(0.0, factor) + 0.5))
        img.putalpha(a)
        return img

    def fill_patch(self, mask, px0, py0, color, alpha, gradient=None, rect=None):
        """RGBA patch from an L mask: colour (or colour x gradient), opacity alpha."""
        pw, ph = mask.size
        if gradient is None:
            patch = Image.new("RGBA", (pw, ph), tuple(int(c) for c in color) + (255,))
            patch.putalpha(mask.point(lambda v: int(v * alpha + 0.5)) if alpha < 0.999 else mask)
            return patch
        grgb, galpha = gradient_field(gradient, rect, px0, py0, pw, ph)
        rgb = grgb * (np.array(color, dtype=np.float32) / 255.0)
        a = np.asarray(mask, dtype=np.float32) * galpha * alpha
        arr = np.dstack([np.clip(rgb, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8)
        return Image.fromarray(arr, "RGBA")

    # -- one GuiObject ------------------------------------------------------------------------------
    def paint(self, n, layer, clip):
        s = self.ss
        x0, y0, x1, y1 = self.rect(n)
        if (x1 - x0 <= 0 or y1 - y0 <= 0) and not n.get("text"):
            return
        self.drawn += 1
        self.box_list.append((x0, y0, x1, y1, n))
        r = float(n.get("corner") or 0) * s
        has_corner = n.get("corner") is not None
        bgT = float(n.get("bgT", 0))
        text_node = n.get("text") is not None
        strokes = n.get("strokes") or []
        box_strokes = [k for k in strokes if not (text_node and k.get("mode", "Contextual") == "Contextual")]
        text_strokes = [k for k in strokes if text_node and k.get("mode", "Contextual") == "Contextual"]
        grad = n.get("gradient")

        # background
        if bgT < 0.995 and x1 > x0 and y1 > y0:
            px0, py0 = int(math.floor(x0)), int(math.floor(y0))
            pw, ph = int(math.ceil(x1)) - px0, int(math.ceil(y1)) - py0
            mask = Image.new("L", (pw, ph), 0)
            rr(ImageDraw.Draw(mask), x0 - px0, y0 - py0, x1 - px0, y1 - py0, r, 255)
            patch = self.fill_patch(mask, px0, py0, n["bg"], 1.0 - bgT, grad, (x0, y0, x1, y1))
            self.composite(layer, patch, px0, py0, clip)
        # legacy border (drawn by Roblox only without a UICorner and with a visible background)
        border = n.get("border")
        if border and not has_corner and bgT < 0.995:
            t = float(border["size"]) * s
            mode = border.get("mode", "Outline")
            if mode == "Middle":
                o, i = t / 2.0, t / 2.0
            elif mode == "Inset":
                o, i = 0.0, t
            else:
                o, i = t, 0.0
            self.ring(layer, clip, x0, y0, x1, y1, 0.0, o, i, border["color"], 1.0 - bgT, None, "Miter")
        # image / viewport placeholder
        if n.get("image"):
            self.placeholder(n, layer, clip, x0, y0, x1, y1, r)
        # UIStroke around the box
        for k in box_strokes:
            t = float(k.get("thickness", 1)) * s
            if t <= 0 or float(k.get("t", 0)) >= 0.995:
                continue
            pos = k.get("position") or "Outer"
            if pos == "Center":
                o, i = t / 2.0, t / 2.0
            elif pos == "Inner":
                o, i = 0.0, t
            else:
                o, i = t, 0.0
            self.ring(layer, clip, x0, y0, x1, y1, r, o, i, k["color"], 1.0 - float(k.get("t", 0)), k.get("gradient"),
                      k.get("join") or "Round")
        if text_node:
            self.paint_text(n, layer, clip, text_strokes)

    def ring(self, layer, clip, x0, y0, x1, y1, r, out, inn, color, alpha, gradient, join):
        if out + inn <= 0:
            return
        ox0, oy0, ox1, oy1 = x0 - out, y0 - out, x1 + out, y1 + out
        px0, py0 = int(math.floor(ox0)) - 1, int(math.floor(oy0)) - 1
        pw, ph = int(math.ceil(ox1)) - px0 + 1, int(math.ceil(oy1)) - py0 + 1
        if pw <= 0 or ph <= 0:
            return
        mask = Image.new("L", (pw, ph), 0)
        d = ImageDraw.Draw(mask)
        r_out = r + out if (r > 0 or join == "Round") else r
        rr(d, ox0 - px0, oy0 - py0, ox1 - px0, oy1 - py0, r_out, 255)
        rr(d, x0 + inn - px0, y0 + inn - py0, x1 - inn - px0, y1 - inn - py0, max(0.0, r - inn), 0)
        patch = self.fill_patch(mask, px0, py0, color, alpha, gradient, (ox0, oy0, ox1, oy1))
        self.composite(layer, patch, px0, py0, clip)

    def label(self, layer, clip, cx, cy, text, max_w, color=(255, 255, 255), back=(20, 26, 50, 170), size_px=None):
        """A small annotation pill of the tool (not game text: never counted as on-screen text)."""
        if not self.labels or not text:
            return
        size = (size_px or max(8.0, min(12.0, max_w / self.ss / 8.0))) * self.ss
        f = self.fonts.font(self.fonts.tool_path, size) if self.fonts.tool_path else ImageFont.load_default()
        pad = 3 * self.ss
        room = max_w - 2 * pad - 2 * self.ss
        tw = f.getlength(text)
        while tw > room and len(text) > 4:  # stay inside the placeholder
            text = text[:-2] + "\u2026"
            tw = f.getlength(text)
        if tw > room:
            return
        w, h = int(tw + 2 * pad), int(size + 2 * pad)
        patch = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(patch)
        rr(d, 0, 0, w, h, h / 2.0, back)
        d.text((w / 2.0, h / 2.0), text, font=f, fill=color + (235,), anchor="mm")
        self.composite(layer, patch, cx - w / 2.0, cy - h / 2.0, clip)

    # (egg-cards, spec 16.18) a scene's stubbed asset ids mapped to local PNGs (the dump's localImages, repo paths)
    def local_png(self, path):
        cache = self.__dict__.setdefault("_local_pngs", {})
        if path not in cache:
            full = os.path.join(ROOT, *str(path).split("/"))
            try:
                cache[path] = Image.open(full).convert("RGBA") if os.path.isfile(full) else None
            except Exception:
                cache[path] = None
        return cache[path]

    def draw_fit(self, img, layer, clip, x0, y0, x1, y1, tint, alpha):
        """img fitted into the box (ScaleType Fit: centred, aspect kept) x tint, its alpha x alpha"""
        bw, bh = x1 - x0, y1 - y0
        k = min(bw / img.width, bh / img.height)
        w, h = max(1, int(round(img.width * k))), max(1, int(round(img.height * k)))
        px0, py0 = int(round(x0 + (bw - w) / 2.0)), int(round(y0 + (bh - h) / 2.0))
        arr = np.asarray(img.resize((w, h), Image.LANCZOS), dtype=np.float32)
        rgb = arr[..., :3] * tint
        a = arr[..., 3] * alpha
        out = np.dstack([np.clip(rgb, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8)
        self.composite(layer, Image.fromarray(out, "RGBA"), px0, py0, clip)

    def placeholder(self, n, layer, clip, x0, y0, x1, y1, r):
        im = n["image"]
        kind = im.get("kind", "Image")
        alpha = 1.0 - float(im.get("t", 0))
        tint = np.array(im.get("color", [255, 255, 255]), dtype=np.float32) / 255.0
        if (kind == "Image" and not im.get("image")) or alpha <= 0.01 or x1 - x0 < 1 or y1 - y0 < 1:
            return
        local = (self.dump.get("localImages") or {}).get(str(im.get("image", ""))) if kind == "Image" else None
        if local:
            png = self.local_png(local)
            if png is not None and im.get("rect"):
                # (Pitch 2 items 9 B / 10 A) a sprite sheet cell: ImageRectOffset / ImageRectSize cut out, stretched to
                # the box (ScaleType Stretch), nearest-neighbour when ResampleMode is Pixelated
                rx, ry, rw, rh = [int(v) for v in im["rect"]]
                cut = png.crop((rx, ry, rx + rw, ry + rh))
                pw, ph = max(1, int(round(x1 - x0))), max(1, int(round(y1 - y0)))
                cut = cut.resize((pw, ph), Image.NEAREST if im.get("pixelated") else Image.LANCZOS)
                arr = np.asarray(cut, dtype=np.float32)
                out = np.dstack([np.clip(arr[..., :3] * tint, 0, 255), np.clip(arr[..., 3] * alpha, 0, 255)]).astype(np.uint8)
                self.composite(layer, Image.fromarray(out, "RGBA"), int(round(x0)), int(round(y0)), clip)
                return
            if png is not None:
                # the stubbed id's own picture (what Roblox would draw once the id is real)
                self.draw_fit(png, layer, clip, x0, y0, x1, y1, tint, alpha)
                return
        if kind == "Viewport" and im.get("picture") and not im.get("split"):
            png = self.local_png(im["picture"])
            if png is not None:
                # an Egg3D egg drawn from its card picture (the same mesh at the same camera): the egg is eggShare of the
                # frame's height and EGG_FILL of the picture's; labelled, it is a stand-in for the 3D render
                side = (y1 - y0) * float(im.get("eggShare", 0.5)) / EGG_FILL
                cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
                self.draw_fit(png, layer, clip, cx - side / 2.0, cy - side / 2.0, cx + side / 2.0, cy + side / 2.0, tint, alpha)
                if side >= 60 * self.ss:
                    self.label(layer, clip, cx, cy + side / 2.0 + 7 * self.ss, "3D egg (picture stand-in)", max(side, 140 * self.ss), size_px=9)
                return
        px0, py0 = int(math.floor(x0)), int(math.floor(y0))
        pw, ph = int(math.ceil(x1)) - px0, int(math.ceil(y1)) - py0
        mask = Image.new("L", (pw, ph), 0)
        rr(ImageDraw.Draw(mask), x0 - px0, y0 - py0, x1 - px0, y1 - py0, r, 255)
        tex = builtin_texture(im.get("image")) if kind == "Image" else None
        if tex is not None:
            # built-in client content: the texture stretched to the box (ScaleType Stretch), x ImageColor3 x a UIGradient,
            # its alpha x (1 - ImageTransparency), inside the box's corner
            stretched = tex.resize((pw, ph), Image.LANCZOS)
            arr = np.asarray(stretched, dtype=np.float32)
            rgb = arr[..., :3] * tint
            a = arr[..., 3] * alpha * (np.asarray(mask, dtype=np.float32) / 255.0)
            grad = n.get("gradient")
            if grad:
                grgb, galpha = gradient_field(grad, (x0, y0, x1, y1), px0, py0, pw, ph)
                rgb = rgb * (grgb / 255.0)
                a = a * galpha
            out = np.dstack([np.clip(rgb, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8)
            self.composite(layer, Image.fromarray(out, "RGBA"), px0, py0, clip)
            return
        yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float32)
        if kind == "Viewport":
            # a soft blob where the 3D model sits (black for silhouettes: ImageColor3 tints it)
            cx, cy = (x0 + x1) / 2.0 - px0, (y0 + y1) / 2.0 - py0 + (y1 - y0) * 0.04
            rx, ry = (x1 - x0) * 0.30, (y1 - y0) * 0.33
            dist = ((xx - cx) / max(rx, 1)) ** 2 + ((yy - cy) / max(ry, 1)) ** 2
            shade = np.clip(1.15 - dist, 0, 1) ** 0.6
            base = np.array([196, 206, 232], dtype=np.float32) * tint
            light = base * (0.72 + 0.28 * np.clip(1.0 - (yy - cy + ry) / max(2 * ry, 1), 0, 1))[..., None]
            a = np.asarray(mask, dtype=np.float32) * shade * 0.9 * alpha
            arr = np.dstack([np.clip(light, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8)
            self.composite(layer, Image.fromarray(arr, "RGBA"), px0, py0, clip)
            caption = "3D " + (im.get("label") or "viewport")
        else:
            stripe = (((xx + yy) // (6 * self.ss)) % 2).astype(np.float32)
            base = (np.array([214, 220, 232], dtype=np.float32) + stripe[..., None] * 22.0) * tint
            a = np.asarray(mask, dtype=np.float32) * alpha
            arr = np.dstack([np.clip(base, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8)
            self.composite(layer, Image.fromarray(arr, "RGBA"), px0, py0, clip)
            src = str(im.get("image", ""))
            m = re.search(r"(\d{5,})", src)
            caption = "image " + (m.group(1)[:6] + "\u2026" if m else os.path.basename(src)[:14])
        if x1 - x0 >= 64 * self.ss and y1 - y0 >= 28 * self.ss:
            self.label(layer, clip, (x0 + x1) / 2.0, (y0 + y1) / 2.0, caption, x1 - x0)

    # -- text ---------------------------------------------------------------------------------------
    def paint_text(self, n, layer, clip, text_strokes):
        tx = n["text"]
        raw = tx.get("text", "")
        tT = float(tx.get("t", 0))
        if not str(raw).strip() or tT >= 0.99:
            return
        pad = n.get("pad") or [0, 0, 0, 0]
        ax, ay = n["x"] + pad[0], n["y"] + pad[2]
        aw, ah = max(0.0, n["w"] - pad[0] - pad[1]), max(0.0, n["h"] - pad[2] - pad[3])
        font = tx.get("font", "SourceSans")
        size, lines = layout_text(self.fonts, tx, aw, ah)
        lh = float(tx.get("lineHeight", 1) or 1)
        step = size * lh
        total = step * len(lines)
        ya = tx.get("ya", "Center")
        top = ay if ya == "Top" else (ay + ah - total if ya == "Bottom" else ay + (ah - total) / 2.0)
        xa = tx.get("xa", "Center")
        asc, desc = self.fonts.metrics(font, size)
        placed = []
        for i, line in enumerate(lines):
            lw = self.fonts.width(font, join(line), size)
            lx = ax if xa == "Left" else (ax + aw - lw if xa == "Right" else ax + (aw - lw) / 2.0)
            centre = top + (i + 0.5) * step
            placed.append((lx, centre + (asc - desc) / 2.0, line, lw))
        # what the player sees: the drawn text block, clipped by ancestors and the screen
        s = self.ss
        bx0 = min(p[0] for p in placed) if placed else ax
        bx1 = max(p[0] + p[3] for p in placed) if placed else ax
        limit = int(tx.get("maxGraphemes", -1))
        on_screen = limit != 0  # a typewriter at 0 shows nothing yet
        vis = intersect(clip, (0, 0, self.W * s, self.H * s))
        if vis is not None and on_screen:
            on_screen = bx1 * s > vis[0] and bx0 * s < vis[2] and (top + total) * s > vis[1] and top * s < vis[3]
        # (kit-b U1) what the new faces push out: a line wider than its box or more lines than it is tall (TextScaled
        # shrinks to fit, so it never overflows), and text cut by a clipping ancestor or the screen edge
        overflow = False
        if not tx.get("scaled") and aw >= 1 and ah >= 1:
            overflow = any(p[3] > aw + 1.0 for p in placed) or total > ah + 1.0
        clipped = False
        # (kit-b U9-6) a bar's split text copies (TextFill / TextTrail / TextTrack) are cut at the fill's edge on purpose
        split = any(part in ("TextFill", "TextTrail", "TextTrack") for part in str(n.get("path", "")).split("."))
        if on_screen and vis is not None and not split:
            clipped = (bx0 * s < vis[0] - s or bx1 * s > vis[2] + s or top * s < vis[1] - s
                       or (top + total) * s > vis[3] + s)
        self.texts.append({"size": size, "path": n.get("path", ""), "text": re.sub(r"<[^>]*>", "", raw).strip(),
                           "scaled": bool(tx.get("scaled")), "on_screen": on_screen,
                           "rect": (bx0, top, bx1, top + total), "overflow": overflow, "clipped": clipped,
                           "font": font})
        # supersampled patch around the text block
        stroke_w = 0.0
        stroke_col, stroke_a = (0, 0, 0), 0.0
        if text_strokes:
            k = text_strokes[0]
            stroke_w = float(k.get("thickness", 1))
            stroke_col = tuple(k["color"])
            stroke_a = (1.0 - float(k.get("t", 0))) * (1.0 - tT)
        elif float(tx.get("strokeT", 1)) < 0.995:
            stroke_w = 1.0
            stroke_col = tuple(tx.get("strokeColor", [0, 0, 0]))
            stroke_a = (1.0 - float(tx.get("strokeT", 1))) * (1.0 - tT)
        margin = (stroke_w + size * 0.6 + 4) * s
        px0 = int(math.floor(bx0 * s - margin))
        py0 = int(math.floor(top * s - margin))
        pw = int(math.ceil((bx1 - bx0) * s + 2 * margin))
        ph = int(math.ceil(total * s + 2 * margin))
        if pw <= 0 or ph <= 0 or pw * ph > 60000000:
            return
        fill = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        stroke = Image.new("RGBA", (pw, ph), (0, 0, 0, 0)) if stroke_a > 0.003 and stroke_w > 0 else None
        df = ImageDraw.Draw(fill)
        ds = ImageDraw.Draw(stroke) if stroke is not None else None
        sw = max(1, int(round(stroke_w * s)))
        base_col = tuple(tx.get("color", [255, 255, 255]))
        chain = self.fonts.chain(font)
        faux = self.fonts.faux_of(font)
        shown = 0
        for lx, base, line, _ in placed:
            x = lx
            for ch_run in self.colour_runs(line):
                colour, string = ch_run
                for ref, sub in self.fonts.runs(font, string):
                    if limit >= 0:
                        if shown >= limit:
                            break
                        sub = sub[:max(0, limit - shown)]
                    shown += len(sub)
                    primary = bool(chain) and ref == chain[0]
                    adv = self.fonts.run_em(ref, sub) * size * (faux[0] if primary else 1.0)
                    X, Y = x * s - px0, base * s - py0
                    if ref == "emoji":
                        img, asc_px, left = self.fonts.emoji_image(sub, size * s)
                        fill.alpha_composite(img, dest=(int(X - left), int(Y - asc_px)))
                    elif ref is not None:
                        f = self.fonts.font(ref, size * s)
                        ink = (colour or base_col) + (255,)
                        if primary and faux[1] > 0:  # a heavy face from a lighter file: spread each glyph, then thicken
                            fw = max(1, int(round(faux[1] * size * s)))
                            cx = X
                            for c in sub:
                                df.text((cx, Y), c, font=f, fill=ink, anchor="ls", stroke_width=fw, stroke_fill=ink)
                                cx += self.fonts.run_em(ref, c) * size * faux[0] * s
                        else:
                            df.text((X, Y), sub, font=f, fill=ink, anchor="ls")
                        if ds is not None:
                            ds.text((X, Y), sub, font=f, fill=stroke_col + (255,), anchor="ls", stroke_width=sw,
                                    stroke_fill=stroke_col + (255,))
                    x += adv
        grad = n.get("gradient")
        if grad:
            fill = self.tint(fill, grad, self.rect(n), px0, py0)
        if stroke is not None:
            self.composite(layer, self.with_alpha(stroke, stroke_a), px0, py0, clip)
        self.composite(layer, self.with_alpha(fill, 1.0 - tT), px0, py0, clip)

    @staticmethod
    def colour_runs(line):
        out = []
        for c, col in line:
            if out and out[-1][0] == col:
                out[-1] = (col, out[-1][1] + c)
            else:
                out.append((col, c))
        return out

    def tint(self, img, grad, rect, px0, py0):
        grgb, galpha = gradient_field(grad, rect, px0, py0, img.width, img.height)
        arr = np.asarray(img, dtype=np.float32).copy()
        arr[..., :3] *= grgb / 255.0
        arr[..., 3] *= galpha
        return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")

    # -- trees --------------------------------------------------------------------------------------
    @staticmethod
    def zkey(n):
        return (n.get("z", 1), n.get("order", 0))

    def subtree_extent(self, n, cx, cy):
        x0, y0, x1, y1 = self.rect(n)
        far = max(math.hypot(x - cx, y - cy) for x in (x0, x1) for y in (y0, y1))
        for c in n.get("children", []):
            far = max(far, self.subtree_extent(c, cx, cy))
        return far

    def draw_tree(self, n, layer, clip):
        rot = float(n.get("rot", 0) or 0)
        group = n.get("group")
        if abs(rot) < 0.01 and not group:
            self.draw_node(n, layer, clip)
            return
        x0, y0, x1, y1 = self.rect(n)
        cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
        if abs(rot) >= 0.01:  # room for everything the turn sweeps over
            half = int(self.subtree_extent(n, cx, cy) + 40 * self.ss)
            ox, oy, size_w, size_h = int(cx) - half, int(cy) - half, 2 * half, 2 * half
        else:  # a CanvasGroup only shows what lies inside its own box
            ox, oy, size_w, size_h = int(x0) - 2, int(y0) - 2, int(x1 - x0) + 4, int(y1 - y0) + 4
        size_w, size_h = max(1, min(size_w, 16000)), max(1, min(size_h, 16000))
        sub = Layer(Image.new("RGBA", (size_w, size_h), (0, 0, 0, 0)), ox, oy)
        self.draw_node(n, sub, None)
        if group:
            gt = float(group.get("t", 0))
            mask = Image.new("L", sub.img.size, 0)
            rr(ImageDraw.Draw(mask), x0 - ox, y0 - oy, x1 - ox, y1 - oy, float(n.get("corner") or 0) * self.ss, 255)
            arr = np.asarray(sub.img, dtype=np.float32).copy()
            arr[..., :3] *= np.array(group.get("color", [255, 255, 255]), dtype=np.float32) / 255.0
            arr[..., 3] *= (np.asarray(mask, dtype=np.float32) / 255.0) * (1.0 - gt)
            sub.img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        if abs(rot) >= 0.01:
            # Roblox turns clockwise for positive Rotation, around the object's centre
            sub.img = sub.img.rotate(-rot, resample=Image.BICUBIC, center=(cx - ox, cy - oy))
        self.composite(layer, sub.img, ox, oy, clip)

    def draw_node(self, n, layer, clip):
        self.paint(n, layer, clip)
        child_clip = intersect(clip, self.rect(n)) if n.get("clip") else clip
        if n.get("zGlobal"):  # (hc-playbugs1) a mirrored world gui left at Global: its content by ZIndex alone
            self.draw_global(n.get("children", []), layer, child_clip)
            return
        for c in sorted(n.get("children", []), key=self.zkey):
            self.draw_tree(c, layer, child_clip)
        if n.get("scroll"):
            self.scrollbar(n, layer, clip)

    def scrollbar(self, n, layer, clip):
        sc = n["scroll"]
        bar = float(sc.get("bar", 0))
        if bar <= 0 or float(sc.get("t", 0)) >= 0.99:
            return
        s = self.ss
        x0, y0, x1, y1 = self.rect(n)
        cw, ch = float(sc["canvas"][0]), float(sc["canvas"][1])
        posx, posy = float(sc["position"][0]), float(sc["position"][1])
        d = sc.get("direction", "XY")
        col = tuple(sc.get("color", [0, 0, 0])) + (int(255 * (1 - float(sc.get("t", 0)))),)
        patch_layer = []
        if d in ("Y", "XY") and ch > n["h"] + 0.5:
            length = max(bar * 2, n["h"] * n["h"] / ch)
            yy = n["y"] + (n["h"] - length) * min(1.0, posy / max(1e-6, ch - n["h"]))
            patch_layer.append(((n["x"] + n["w"] - bar) * s, yy * s, (n["x"] + n["w"]) * s, (yy + length) * s))
        if d in ("X", "XY") and cw > n["w"] + 0.5:
            length = max(bar * 2, n["w"] * n["w"] / cw)
            xx = n["x"] + (n["w"] - length) * min(1.0, posx / max(1e-6, cw - n["w"]))
            patch_layer.append((xx * s, (n["y"] + n["h"] - bar) * s, (xx + length) * s, (n["y"] + n["h"]) * s))
        for bx0, by0, bx1, by1 in patch_layer:
            px0, py0 = int(bx0), int(by0)
            patch = Image.new("RGBA", (int(bx1 - px0) + 1, int(by1 - py0) + 1), (0, 0, 0, 0))
            # round caps (Roblox's default images) unless the bar is squared (SignKit.ScrollBar, U9-7 look)
            radius = 0 if sc.get("square") else bar * s / 2.0
            rr(ImageDraw.Draw(patch), bx0 - px0, by0 - py0, bx1 - px0, by1 - py0, radius, col)
            self.composite(layer, patch, px0, py0, intersect(clip, (x0, y0, x1, y1)))

    def draw_global(self, nodes, layer, base_clip=None):
        flat = []

        def collect(n, clip):
            # a rotated object or a CanvasGroup takes its descendants along (one texture), whatever their ZIndex
            unit = abs(float(n.get("rot", 0) or 0)) >= 0.01 or bool(n.get("group"))
            flat.append((n, clip, len(flat), unit))
            if unit:
                return
            child_clip = intersect(clip, self.rect(n)) if n.get("clip") else clip
            for c in n.get("children", []):
                collect(c, child_clip)

        for n in nodes:
            collect(n, base_clip)
        for n, clip, _, unit in sorted(flat, key=lambda e: (e[0].get("z", 1), e[2])):
            if unit:
                self.draw_tree(n, layer, clip)
                continue
            single = dict(n)
            single["children"] = []  # the descendants come in their own ZIndex turn
            self.draw_tree(single, layer, clip)

    # -- backdrop + Roblox chrome --------------------------------------------------------------------
    def backdrop(self):
        W, H = self.W, self.H
        if getattr(self, "bg_image", None):
            im = Image.open(self.bg_image).convert("RGBA")
            k = max(W * self.ss / im.width, H * self.ss / im.height)
            im = im.resize((max(W * self.ss, round(im.width * k)), max(H * self.ss, round(im.height * k))), Image.LANCZOS)
            x, y = (im.width - W * self.ss) // 2, (im.height - H * self.ss) // 2
            return im.crop((x, y, x + W * self.ss, y + H * self.ss))
        if self.bg == "grey":
            return Image.new("RGBA", (W, H), (128, 128, 128, 255))
        if self.bg == "dark":
            return Image.new("RGBA", (W, H), (34, 38, 52, 255))
        y = np.linspace(0, 1, H, dtype=np.float32)[:, None]
        horizon = 1.0 if self.bg == "sky" else 0.56
        sky_t = np.clip(y / horizon, 0, 1)
        top, low = np.array([104, 162, 230], np.float32), np.array([198, 226, 250], np.float32)
        img = (top * (1 - sky_t[..., None]) + low * sky_t[..., None]) * np.ones((1, W, 1), np.float32)
        if self.bg != "sky":
            g = np.clip((y - horizon) / (1 - horizon), 0, 1)
            grass = np.array([126, 196, 98], np.float32) * (1 - g[..., None]) + np.array([84, 150, 66], np.float32) * g[..., None]
            ground = (y >= horizon)[..., None]
            img = np.where(ground, grass * np.ones((1, W, 1), np.float32), img)
        base = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
        hy = int(H * horizon)
        if self.bg != "sky":
            # a stone plaza in perspective with a path, and far cloud islands on the horizon
            d = ImageDraw.Draw(base)
            for i in range(9):
                cx = W * (0.05 + i * 0.12)
                d.ellipse([cx - W * 0.09, hy - H * 0.035, cx + W * 0.09, hy + H * 0.02], fill=(232, 240, 250, 255))
            d.polygon([(W * 0.28, hy), (W * 0.72, hy), (W * 1.05, H), (W * -0.05, H)], fill=(178, 182, 192, 255))
            d.polygon([(W * 0.46, hy), (W * 0.54, hy), (W * 0.64, H), (W * 0.36, H)], fill=(206, 192, 162, 255))
        over = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(over)
        rng = np.random.RandomState(7)
        for _ in range(7):
            cx, cy = rng.uniform(0, W), rng.uniform(0.05, 0.38) * H
            for k in range(4):
                big = max(W, H)
                rx, ry = big * rng.uniform(0.03, 0.06), big * rng.uniform(0.014, 0.028)
                ox = (k - 1.5) * rx * 0.9
                d.ellipse([cx + ox - rx, cy - ry, cx + ox + rx, cy + ry], fill=(255, 255, 255, 150))
        over = over.filter(ImageFilter.GaussianBlur(max(1, W // 400)))
        base.alpha_composite(over)
        return base

    def draw_chrome(self, layer):
        """Faint ghosts of Roblox's own top bar buttons and touch controls (drawn on an overlay, then blended)."""
        s = self.ss
        inset = float(self.dump.get("inset", 0) or 0)
        over = Layer(Image.new("RGBA", layer.img.size, (0, 0, 0, 0)), layer.ox, layer.oy)
        d = ImageDraw.Draw(over.img)
        ghost = (20, 22, 28, 120)
        if inset > 0:
            b = 44.0
            y = (inset - b) / 2.0
            for i, x in enumerate((12.0, 12.0 + b + 8)):
                rr(d, x * s, y * s, (x + b) * s, (y + b) * s, 10 * s, ghost)
                if i == 0:
                    for k in range(3):
                        yy = (y + 14 + k * 8) * s
                        d.rectangle([(x + 12) * s, yy, (x + b - 12) * s, yy + 2 * s], fill=(255, 255, 255, 170))
                else:
                    d.rounded_rectangle([(x + 11) * s, (y + 12) * s, (x + b - 11) * s, (y + b - 15) * s],
                                        radius=4 * s, outline=(255, 255, 255, 170), width=max(1, 2 * s))
            x = self.W - 12.0 - b
            rr(d, x * s, y * s, (x + b) * s, (y + b) * s, 10 * s, ghost)
            for k in range(3):
                cx = (x + 13 + k * 9) * s
                d.ellipse([cx - 2 * s, (y + b / 2 - 2) * s, cx + 2 * s, (y + b / 2 + 2) * s], fill=(255, 255, 255, 170))
        ghosts = self.dump.get("touch") and self.dump.get("touchControls", True) is not False  # (U9-5) hidden by a window: none
        if ghosts:
            small = min(self.W, self.H) <= 500
            j = 70.0 if small else 120.0
            jx0 = self.W - (j * 1.5 + 10)
            jy1 = self.H - (20.0 if small else j * 0.75)
            stick = j
            tx0 = (stick / 2.0 - 10) if small else stick / 2.0
            ty1 = self.H - (20.0 if small else stick * 0.75)
            for (x0, y1, size, name) in ((jx0, jy1, j, "jump"), (tx0, ty1, stick, "thumbstick")):
                if name == "jump" and self.dump.get("noJump"):  # (pitch 7 mock-up, option KC)
                    continue
                box = [x0 * s, (y1 - size) * s, (x0 + size) * s, y1 * s]
                d.ellipse(box, outline=(255, 255, 255, 150), width=max(1, int(3 * s)))
                d.ellipse([box[0] + 6 * s, box[1] + 6 * s, box[2] - 6 * s, box[3] - 6 * s], fill=(255, 255, 255, 38))
        layer.img.alpha_composite(over.img)
        if ghosts:
            for (x0, y1, size, name) in ((jx0, jy1, j, "jump"), (tx0, ty1, stick, "thumbstick")):
                if name == "jump" and self.dump.get("noJump"):
                    continue
                self.label(layer, None, (x0 + size / 2.0) * s, (y1 - size / 2.0) * s, "Roblox " + name, 140 * s,
                           (240, 244, 252), (20, 26, 50, 120), size_px=10)

    # -- debug overlays -----------------------------------------------------------------------------
    def draw_boxes(self, layer):
        over = Image.new("RGBA", layer.img.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(over)
        palette = [(255, 64, 160, 200), (64, 200, 255, 200), (255, 200, 40, 200), (120, 255, 120, 200)]
        for x0, y0, x1, y1, n in self.box_list:
            depth = n.get("path", "").count(".")
            d.rectangle([x0, y0, max(x0, x1 - 1), max(y0, y1 - 1)], outline=palette[depth % len(palette)], width=1)
        layer.img.alpha_composite(over)

    def draw_small_marks(self, layer, floor_px):
        d = ImageDraw.Draw(layer.img)
        s = self.ss
        for t in self.texts:
            if t["on_screen"] and t["size"] < floor_px - 0.05:
                x0, y0, x1, y1 = t["rect"]
                d.rectangle([x0 * s - 2 * s, y0 * s - 2 * s, x1 * s + 2 * s, y1 * s + 2 * s], outline=(255, 30, 30, 255),
                            width=max(2, 2 * s))

    # -- all ----------------------------------------------------------------------------------------
    def render(self, scale=1.0, crop=None):
        """The screen as an RGB image (scale x the screen size), or only crop = (x, y, w, h) screen px of it."""
        s = self.ss
        canvas = Layer(self.backdrop().resize((self.W * s, self.H * s), Image.BILINEAR))
        guis = sorted(self.dump.get("guis", []), key=lambda g: (g.get("displayOrder", 0), g.get("order", 0)))
        for gui in guis:
            if not gui.get("enabled", True):
                continue
            if gui.get("zBehavior") == "Global":
                self.draw_global(gui["nodes"], canvas)
            else:
                for n in sorted(gui.get("nodes", []), key=self.zkey):
                    self.draw_tree(n, canvas, None)
        if self.chrome:
            self.draw_chrome(canvas)
        if self.boxes:
            self.draw_boxes(canvas)
        if self.mark_small:
            self.draw_small_marks(canvas, self.mark_small)
        img = canvas.img
        x, y, w, h = crop if crop else (0, 0, self.W, self.H)
        x, y = max(0, min(int(x), self.W - 1)), max(0, min(int(y), self.H - 1))
        w, h = max(1, min(int(w), self.W - x)), max(1, min(int(h), self.H - y))
        if crop:
            img = img.crop((x * s, y * s, (x + w) * s, (y + h) * s))
        size = (max(1, int(round(w * scale))), max(1, int(round(h * scale))))
        return img.resize(size, Image.LANCZOS).convert("RGB")


# ---------------------------------------------------------------------------------------------------
# Report + sheets
# ---------------------------------------------------------------------------------------------------
def readability_floor(height):
    return 15.0 if height >= 1000 else 14.0


def text_report(renderer, height):
    shown = [t for t in renderer.texts if t["on_screen"]]
    floor_px = readability_floor(height)
    small = sorted([t for t in shown if t["size"] < floor_px - 0.05], key=lambda t: t["size"])
    smallest = min(shown, key=lambda t: t["size"]) if shown else None
    return shown, small, smallest, floor_px


OUTLINE_ON_PLATE = {"Title"}  # Theme.OutlineOnPlate: the roles that may keep ONE outline on a plate (sign/logo build, T1)


def stroke_rule(dump):
    """kit B "stroke or panel, never both" over a dump: [paths of texts with a classic stroke AND an outline],
    [paths of outlined texts whose nearest painted background (the text's own first) is opaque]. The world signs
    mirrored into the dump's WorldMirror (BillboardGui / SurfaceGui) keep their ONE outline on their plate (the World
    text rule of ARCHITECTURE_V3), so only the first list applies to them (kit-b U6). (sign/logo build) The owner's written
    exception (T1, 2026-11-13; Theme.OutlineOnPlate): a Title-role text (text.role) with ONE outline and no classic
    stroke may sit on a plate: the ribbon's gold letters and the logo's letters."""
    doubled, panelled = [], []

    def walk(n, backdrop, world):
        bgT = float(n.get("bgT", 1))
        here = backdrop
        if bgT < 0.99:
            here = (bgT < 0.3, n.get("path", ""))
        tx = n.get("text")
        if tx and str(tx.get("text", "")).strip() and float(tx.get("t", 0)) < 0.99:
            classic = float(tx.get("strokeT", 1)) < 0.95
            rings = sum(1 for k in (n.get("strokes") or []) if k.get("mode", "Contextual") == "Contextual"
                        and float(k.get("t", 0)) < 0.95 and float(k.get("thickness", 0)) > 0)
            ring = rings > 0
            excepted = tx.get("role") in OUTLINE_ON_PLATE and rings == 1 and not classic
            if classic and ring:
                doubled.append(n.get("path", ""))
            if (classic or ring) and here[0] and not world and not excepted:
                panelled.append(n.get("path", ""))
        for c in n.get("children", []):
            walk(c, here, world)

    for gui in dump.get("guis", []):
        world = gui.get("name") == "WorldMirror"
        for n in gui.get("nodes", []):
            walk(n, (False, ""), world)
    return doubled, panelled


def _lin(v):
    v = v / 255.0
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def contrast_ratio(a, b):
    """WCAG contrast of two 0..255 RGB colours."""
    la = 0.2126 * _lin(a[0]) + 0.7152 * _lin(a[1]) + 0.0722 * _lin(a[2])
    lb = 0.2126 * _lin(b[0]) + 0.7152 * _lin(b[1]) + 0.0722 * _lin(b[2])
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def paint_order(dump):
    """[(node, clip rect or None, turned, gui name)] in the order the renderer paints them (ScreenGuis by DisplayOrder;
    Sibling: a node, then its children by ZIndex; Global: every node of the gui by ZIndex)."""
    out = []
    guis = sorted(dump.get("guis", []), key=lambda g: (g.get("displayOrder", 0), g.get("order", 0)))
    for gui in guis:
        if not gui.get("enabled", True):
            continue
        flat = []

        def visit(n, clip, turned, ordered, into):
            turned = turned or abs(float(n.get("rot", 0) or 0)) >= 1
            into.append((n, clip, turned, gui.get("name", ""), len(into)))
            child_clip = clip
            if n.get("clip"):
                r = (n["x"], n["y"], n["x"] + n["w"], n["y"] + n["h"])
                child_clip = r if clip is None else (max(clip[0], r[0]), max(clip[1], r[1]), min(clip[2], r[2]), min(clip[3], r[3]))
            if ordered and n.get("zGlobal"):  # (hc-playbugs1) a mirrored world gui left at Global
                own = []
                for c in n.get("children", []):
                    walk_in(c, child_clip, turned, False, own)
                into.extend(sorted(own, key=lambda e: (e[0].get("z", 1), e[4])))
                return
            kids = n.get("children", [])
            if ordered:
                kids = sorted(kids, key=lambda k: (k.get("z", 1), k.get("order", 0)))
            for c in kids:
                walk_in(c, child_clip, turned, ordered, into)

        def walk_in(c, clip, turned, ordered, into):
            if c.get("group") and float(c["group"].get("t", 0)) > 0.5:
                return
            visit(c, clip, turned, ordered, into)

        is_global = gui.get("zBehavior") == "Global"
        tops = gui.get("nodes", [])
        if not is_global:
            tops = sorted(tops, key=lambda k: (k.get("z", 1), k.get("order", 0)))
        for n in tops:
            walk_in(n, None, False, not is_global, flat)
        if is_global:
            flat.sort(key=lambda e: (e[0].get("z", 1), e[4]))
        out.extend(e[:4] for e in flat)
    return out


def _grad_at(g, n, x, y):
    """a UIGradient of node n at screen point (x, y), as the renderer draws it: (rgb 0..255, transparency)."""
    rw, rh = max(float(n["w"]), 1e-6), max(float(n["h"]), 1e-6)
    off = g.get("offset") or [0, 0]
    xs = (x - n["x"]) / rw - float(off[0]) - 0.5
    ys = (y - n["y"]) / rh - float(off[1]) - 0.5
    th = math.radians(float(g.get("rot", 0) or 0))
    t = min(1.0, max(0.0, 0.5 + xs * math.cos(th) + ys * math.sin(th)))
    cols = sorted(g.get("colors") or [[0, 255, 255, 255], [1, 255, 255, 255]], key=lambda k: k[0])
    rgb = tuple(float(np.interp(t, [c[0] for c in cols], [c[i] for c in cols])) for i in (1, 2, 3))
    tr = sorted(g.get("transparency") or [[0, 0], [1, 0]], key=lambda k: k[0])
    return rgb, float(np.interp(t, [k[0] for k in tr], [k[1] for k in tr]))


def _fill_colors(n, points):
    """the colours an opaque fill shows at the sample points: its colour (times its UIGradient there) where it is 0.7
    opaque or more (BackgroundTransparency and the gradient's transparency); [] when it is opaque at none of them."""
    bg = n.get("bg") or [0, 0, 0]
    bg_a = 1.0 - float(n.get("bgT", 1))
    grad = n.get("gradient")
    if not grad:
        return [tuple(bg)] if bg_a > 0.7 else []
    out = []
    for (x, y) in points:
        rgb, t = _grad_at(grad, n, x, y)
        if bg_a * (1.0 - t) > 0.7:
            out.append(tuple(bg[i] * rgb[i] / 255.0 for i in range(3)))
    return out


def _colour_emoji(text):
    """True when every visible character is a colour emoji (U+1F000 and up, or a variation selector / joiner): Roblox
    draws those in their own colours, whatever TextColor3 says."""
    chars = [ch for ch in text if not ch.isspace()]
    return bool(chars) and all(ord(ch) >= 0x1F000 or ord(ch) in (0xFE0F, 0x200D) for ch in chars)


def _sample_point(n, clip):
    """[points] across a text node's glyphs (its dumped bounds placed by its alignment in its padded box), the centre
    first, those its clip shows; None when it shows none."""
    tx = n["text"]
    x0, y0, x1, y1 = n["x"], n["y"], n["x"] + n["w"], n["y"] + n["h"]
    pad = n.get("pad")
    if pad:
        x0, x1, y0, y1 = x0 + pad[0], x1 - pad[1], y0 + pad[2], y1 - pad[3]
    bw, bh = (tx.get("bounds") or [x1 - x0, y1 - y0])[:2]
    bw, bh = min(float(bw), x1 - x0), min(float(bh), y1 - y0)
    x, y = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    if tx.get("xa") == "Left":
        x = x0 + bw / 2.0
    elif tx.get("xa") == "Right":
        x = x1 - bw / 2.0
    if tx.get("ya") == "Top":
        y = y0 + bh / 2.0
    elif tx.get("ya") == "Bottom":
        y = y1 - bh / 2.0
    # the centre first, then four points across the glyphs (a gradient is judged where the letters are); a clip keeps the
    # points strictly inside it (the first one shown is where the backdrop is looked up; none shown: not read)
    pts = [(x, y)] + [(x + dx * bw * 0.35, y + dy * bh * 0.3) for dx in (-1, 1) for dy in (-1, 1)]
    if clip is not None:
        pts = [p for p in pts if clip[0] < p[0] < clip[2] and clip[1] < p[1] < clip[3]]
    return pts or None


def contrast_rule(dump):
    """kit B's contrast rule over a dump (kit-b U6 review; smoke_common.lua's SmokeCommon.Contrast is the same rule in the
    client run): a text with no outline reads by its colour against the last opaque fill painted before it under its
    glyph centre (opaque: 0.7 or more, BackgroundTransparency times the gradient's transparency), with the see-through
    plates painted between them blended in. A gradient fill is read where the glyphs are (the centre and four points
    across the text's bounds) and the worst point counts; 3:1 for text of 18 px and up, 4.5:1 below. An image, a
    viewport or a turned plate over the point is unknown (not checked); so is text with no fill under it (over the world:
    the stroke rule's single outline) and a text of colour emoji only. -> ([(path, text, ratio, need, text rgb, fill
    rgb, backdrop name)], texts read)."""
    order = paint_order(dump)
    bad, read = [], 0
    for idx, (n, clip, turned, gui) in enumerate(order):
        tx = n.get("text")
        if not tx or turned or gui == "WorldMirror":
            continue
        # (kit-b gate U9 round 3) SignKit.Header's TitleDrop: the title's drop line, a shadow copy under the title (read itself)
        if str(n.get("path", "")).endswith(".TitleDrop"):
            continue
        text = re.sub(r"<[^>]*>", "", str(tx.get("text", ""))).strip()
        if not text or _colour_emoji(text) or float(tx.get("t", 0)) > 0.5 or float(tx.get("strokeT", 1)) < 0.95:
            continue
        if any(k.get("mode", "Contextual") == "Contextual" and float(k.get("t", 0)) < 0.95 and float(k.get("thickness", 0)) > 0
               for k in (n.get("strokes") or [])):
            continue
        pts = _sample_point(n, clip)
        if pts is None:
            continue
        x, y = pts[0]
        top, unknown, veils = None, False, []
        for j in range(idx, -1, -1):
            m, mclip, mturned, _ = order[j]
            if not (m["x"] <= x <= m["x"] + m["w"] and m["y"] <= y <= m["y"] + m["h"]):
                continue
            if mclip is not None and not (mclip[0] <= x <= mclip[2] and mclip[1] <= y <= mclip[3]):
                continue
            img = m.get("image")
            inside = [p for p in pts if m["x"] <= p[0] <= m["x"] + m["w"] and m["y"] <= p[1] <= m["y"] + m["h"]]
            fills = _fill_colors(m, inside)
            if j < idx and ((img and (img.get("kind") != "Image" or (img.get("image") and float(img.get("t", 0)) < 0.3)))
                            or (mturned and fills)):
                unknown = True
                break
            if fills:
                top = m
                break
            a = 1.0 - float(m.get("bgT", 1))
            if 0.01 < a:
                vc = tuple(m.get("bg") or [0, 0, 0])
                if m.get("gradient"):
                    grgb, gt = _grad_at(m["gradient"], m, x, y)
                    vc, a = tuple(vc[i] * grgb[i] / 255.0 for i in range(3)), a * (1.0 - gt)
                veils.append((vc, a))  # a see-through plate over the fill: blended in
        if unknown or top is None:
            continue
        for (vc, va) in reversed(veils):
            fills = [tuple(f[i] * (1.0 - va) + vc[i] * va for i in range(3)) for f in fills]
        size = float(tx.get("size", 14))
        if tx.get("scaled"):
            size = min(float(n["h"]), float(tx.get("maxSize", 100)))
        need = 3.0 if size >= 18 else 4.5
        col = tx.get("color") or [255, 255, 255]
        worst, worst_fill = min((contrast_ratio(col, f), f) for f in fills)
        read += 1
        if worst < need:
            bad.append((n.get("path", ""), text, worst, need, tuple(col), tuple(int(round(v)) for v in worst_fill),
                        top.get("name", "")))
    return bad, read


CONTRAST_BACKLOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures", "contrast_backlog.txt")


def contrast_backlog(path=CONTRAST_BACKLOG):
    """[(pattern, compiled regex)] of tools/fixtures/contrast_backlog.txt: the texts U6 left below the contrast rule outside
    the review's families (one GUI path per line, "*" = any run of characters but a dot; "#" starts a comment). A hit
    there is reported, not failed; the list only shrinks (U9 sweeps those windows)."""
    out = []
    if not os.path.isfile(path):
        return out
    for line in open(path, encoding="utf-8"):
        line = line.split("#", 1)[0].strip()
        if line:
            out.append((line, re.compile("^" + re.escape(line).replace(r"\*", "[^.]*") + "$")))
    return out


def in_backlog(backlog, path):
    """the backlog pattern that holds `path`, or None."""
    for pattern, rx in backlog:
        if rx.match(path):
            return pattern
    return None


# kit-b U7a: the emoji rule. Kit B draws its icons (PixelIcon), so a shown text carries no emoji and no pictographic
# symbol: they draw from the device's emoji font or fall back out of LuckiestGuy / FredokaOne / Nunito (finding 7).
# Typography stays (the dashes, the middle dot, the guillemets, the times sign, the ellipsis). The same ranges are
# SmokeCommon.Emoji.Is (the client walk kitb_no_emoji_ui).
EMOJI_BACKLOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures", "emoji_backlog.txt")


def is_emoji(cp):
    """True for an emoji or pictographic symbol code point: arrows, technical symbols (the clocks), geometric shapes,
    miscellaneous symbols and dingbats (stars, cloud, ticks, swords), the supplemental arrows, the stars and squares
    block, everything from U+1F000, and the joiners / variation selector that build emoji."""
    return (cp >= 0x1F000 or cp in (0xFE0F, 0x200D, 0x20E3) or 0x2190 <= cp <= 0x21FF or 0x2300 <= cp <= 0x23FF
            or 0x25A0 <= cp <= 0x27BF or 0x2900 <= cp <= 0x297F or 0x2B00 <= cp <= 0x2BFF)


def emoji_rule(dump):
    """[(path, text, "U+XXXX ...")] of the shown texts of a dump that carry an emoji code point (rich-text tags dropped)."""
    out = []

    def walk(n):
        tx = n.get("text")
        if tx and float(tx.get("t", 0)) < 0.99:
            text = re.sub(r"<[^>]*>", "", str(tx.get("text", "")))
            cps = sorted(set(ord(ch) for ch in text if is_emoji(ord(ch))))
            if cps:
                out.append((n.get("path", ""), text, " ".join("U+%04X" % cp for cp in cps)))
        for c in n.get("children", []):
            walk(c)

    for gui in dump.get("guis", []):
        for n in gui.get("nodes", []):
            walk(n)
    return out


def describe(t):
    text = t["text"].replace("\n", " ")
    if len(text) > 34:
        text = text[:33] + "\u2026"
    path = t["path"]
    if len(path) > 70:
        path = "\u2026" + path[-69:]
    return "%5.1f px%s  \"%s\"  (%s)" % (t["size"], " (scaled)" if t["scaled"] else "", text, path)


def print_report(dump, renderer, label, verbose=False):
    W, H = dump["viewport"]
    shown, small, smallest, floor_px = text_report(renderer, H)
    print("%s: %d GuiObjects drawn, %d texts on screen" % (label, renderer.drawn, len(shown)))
    for note in dump.get("notes", []):
        print("  note: " + str(note))
    for e in dump.get("errors", []):
        print("  script error: " + str(e).splitlines()[0])
    if verbose:
        for w in dump.get("warnings", []):
            print("  warn: " + str(w))
    if small:
        print("  %d text(s) under the %.0f px readability floor:" % (len(small), floor_px))
        for t in small[:12]:
            print("    " + describe(t))
        if len(small) > 12:
            print("    ... %d more" % (len(small) - 12))
    if smallest:
        print("  smallest on-screen text: " + describe(smallest))
    else:
        print("  smallest on-screen text: none (no text on screen)")
    # (kit-b U1) the new faces' widths: texts that no longer fit, and the stroke rule (U6 drives both to zero)
    for key, what in (("overflow", "overflow their box"), ("clipped", "are cut by a clipping ancestor or the screen")):
        bad = [t for t in shown if t.get(key)]
        if bad:
            print("  %d text(s) %s:" % (len(bad), what))
            for t in bad[:12]:
                print("    %s  [%s]" % (describe(t), t.get("font", "?")))
            if len(bad) > 12:
                print("    ... %d more" % (len(bad) - 12))
    doubled, panelled = stroke_rule(dump)
    print("  kit B stroke rule: %d text(s) with a stroke under an outline, %d outlined on an opaque panel"
          % (len(doubled), len(panelled)))
    return smallest


def caption_font(fonts, size):
    if fonts.tool_path:
        return fonts.font(fonts.tool_path, size)
    return ImageFont.load_default()


def grid_sheet(cells, fonts, title):
    """cells: [(image, caption)] in the order of GRID_SIZES -> one sheet (desktop row, phone row)."""
    gap, head, cap = 24, 56, 52
    scales = [0.5, 0.75, 1.0, 1.0]
    scaled = []
    for (img, caption), k in zip(cells, scales):
        w, h = int(round(img.width * k)), int(round(img.height * k))
        scaled.append((img.resize((w, h), Image.LANCZOS) if k != 1.0 else img, caption, k))
    row1 = scaled[:2]
    row2 = scaled[2:]
    w1 = sum(i.width for i, _, _ in row1) + gap * (len(row1) + 1)
    w2 = sum(i.width for i, _, _ in row2) + gap * (len(row2) + 1)
    h1 = max(i.height for i, _, _ in row1) + cap
    h2 = max(i.height for i, _, _ in row2) + cap
    W = max(w1, w2)
    H = head + h1 + gap + h2 + gap
    sheet = Image.new("RGB", (W, H), (236, 240, 247))
    d = ImageDraw.Draw(sheet)
    d.text((gap, head / 2), title, font=caption_font(fonts, 26), fill=(30, 40, 82), anchor="lm")
    y = head
    for row, rh in ((row1, h1), (row2, h2)):
        x = gap
        for img, caption, k in row:
            first, _, second = caption.partition("|")
            d.text((x, y + 4), "%s  (x%.2g)" % (first.strip(), k), font=caption_font(fonts, 17), fill=(30, 40, 82), anchor="la")
            d.text((x, y + 26), second.strip(), font=caption_font(fonts, 15), fill=(70, 80, 120), anchor="la")
            sheet.paste(img, (x, y + cap))
            d.rectangle([x - 1, y + cap - 1, x + img.width, y + cap + img.height], outline=(30, 40, 82), width=1)
            x += img.width + gap
        y += rh + gap
    return sheet


def parse_size(text):
    m = re.match(r"^\s*(\d+)\s*[xX*,]\s*(\d+)\s*$", text or "")
    if not m:
        raise argparse.ArgumentTypeError("size must look like 1920x1080")
    w, h = int(m.group(1)), int(m.group(2))
    if w < 100 or h < 100 or w > 7680 or h > 4320:
        raise argparse.ArgumentTypeError("size out of range (100..7680 x 100..4320)")
    return w, h


def parse_crop(text):
    parts = [p for p in re.split(r"[,\s]+", text or "") if p]
    if len(parts) != 4:
        raise argparse.ArgumentTypeError("crop must look like X,Y,W,H (screen px)")
    try:
        x, y, w, h = [float(p) for p in parts]
    except ValueError:
        raise argparse.ArgumentTypeError("crop must look like X,Y,W,H (screen px)")
    if w <= 0 or h <= 0:
        raise argparse.ArgumentTypeError("crop width and height must be positive")
    return x, y, w, h


def render_one(dump, fonts, args):
    floor_px = None
    if args.mark_small is not None:
        floor_px = args.mark_small if args.mark_small > 0 else readability_floor(dump["viewport"][1])
    scale = max(0.1, float(getattr(args, "scale", 1.0) or 1.0))
    ss = max(args.ss, int(math.ceil(scale * 2))) if scale > 1 else args.ss  # enough pixels for a zoomed view
    r = GuiRenderer(dump, fonts, ss=ss, bg=args.bg, chrome=not args.no_chrome, labels=not args.no_labels,
                    boxes=args.boxes, mark_small=floor_px)
    r.bg_image = getattr(args, "bg_image", None)
    return r.render(scale, getattr(args, "crop", None)), r


def main():
    ap = argparse.ArgumentParser(description="Offline renders of the Nimbus Climb 2D UI (real client code + Pillow)")
    ap.add_argument("scenario", nargs="?", help="lobby, title, match[:hit], countdown, party, results[:loss], menu:<Window>[:<Tab>], "
                    "tutorial[:<step>[:open]], npc[:<n>], dev, toasts, mousehint, portal[:<Id>[:<players>[:<studs>]]], homepads[:<tier>[:signs[:<page>]]], "
                    "home[:coins], homepay[:<off|on|note|fold|win|top|guide|guidewin|guidebed>], feed, garden[:<slot>], train[:<key>], evolve, ring[:<new|record>], petcards, "
                    "battle[:<mode>[:<phase>]] (battle:ring:<fight|next|result|record><round>, battle:dungeon:<ready|lost|cleared>, "
                    "battle:<fighter|raid|duel|spectate|dungeon>), arena[:<view>] (arena:practice, arena:dungeon[:<view>]), "
                    "dungeon:<lobby|party|leader|countdown|run|loot|treasure|end|wipe>, obby[:party|toast], portal:Obby, "
                    "picker[:train|upgrade|mix], train:mats, daily[:locked|play|play<min>|week], fusion[:upgrade|mix], "
                    "gems[:store], titles[:<studs>], eggs[:simple], hatch[:strip|strip3|crack|reveal|reveal3|secret], "
                    "hatch:<rarity>@<seconds> (e.g. hatch:epic@3.9), hatch3:<seconds>, "
                    "shop[:<tab>], lobbyboard[:2|:3], or a dump .json")
    ap.add_argument("-o", "--out", help="output PNG (default: gui_<scenario>_<W>x<H>.png in the current directory)")
    ap.add_argument("--size", type=parse_size, default=(1920, 1080), help="screen size WxH (default 1920x1080)")
    ap.add_argument("--grid", action="store_true", help="render 1920x1080, 1280x720, 390x844 and 844x390 into one sheet")
    ap.add_argument("--touch", dest="touch", action="store_true", default=None, help="boot as a touch device")
    ap.add_argument("--no-touch", dest="touch", action="store_false", help="boot as a desktop (keyboard + mouse)")
    ap.add_argument("--bg", choices=["lobby", "grey", "sky", "dark"], default="lobby", help="backdrop (default lobby)")
    ap.add_argument("--bg-image", metavar="FILE", help="(pitch 6) a clean game picture behind the HUD, cut to the screen's shape")
    ap.add_argument("--hudslim", metavar="OPTIONS", help="(pitch 6 mock-up) e.g. T1A+T2A: the HUD-slim options to switch on")
    ap.add_argument("--hudarc", metavar="OPTIONS", help="(pitch 7 mock-up) e.g. KA+PB: the round-keys options to switch on")
    ap.add_argument("--hudarc-heads", metavar="JSON", help="(pitch 7) where the backdrop's pets stand (arc_scene.py)")
    ap.add_argument("--hudarc-faces", metavar="PNG,PNG", help="(pitch 7) the two helpers' faces on the keys")
    ap.add_argument("--ss", type=int, default=2, help="supersampling factor (default 2)")
    ap.add_argument("--crop", type=parse_crop, metavar="X,Y,W,H", help="only this part of the screen (screen px)")
    ap.add_argument("--scale", type=float, default=1.0, help="output scale, e.g. 3 with --crop to zoom in (default 1)")
    ap.add_argument("--boxes", action="store_true", help="outline every GuiObject's box (layout debugging)")
    ap.add_argument("--mark-small", type=float, nargs="?", const=-1.0, default=None, metavar="PX",
                    help="frame texts smaller than PX in red (default: the readability floor)")
    ap.add_argument("--no-chrome", action="store_true", help="do not sketch Roblox's top bar / touch controls")
    ap.add_argument("--no-labels", action="store_true", help="no captions on image / viewport placeholders")
    ap.add_argument("--json", metavar="FILE", help="also write the GUI dump as JSON")
    ap.add_argument("--sheets", action="store_true", help="preview the upload sheets (build/upload_sheets: icons_b, "
                    "machines_a) from stub ids for this render only; Config ships the uploaded ids, which a plain "
                    "render already draws from the same PNGs, so --sheets is for a rebuilt sheet not yet re-uploaded")
    ap.add_argument("--fallback", action="store_true", help="draw with Config.IconSheet.Id and Config.MachineSheet.Id "
                    "forced to 0 for this render only: the 9x9 glyphs and the drawn machines (the no-sheet fallback)")
    ap.add_argument("--boss", help="a battle:raid* render's boss id (default storm_titan; e.g. shadow_hydra)")
    ap.add_argument("--list", action="store_true", help="list the scenarios and exit")
    ap.add_argument("--engine", help="lupa engine (default: luajit21)")
    ap.add_argument("--echo", action="store_true", help="print the game's print()/warn() output while it runs")
    ap.add_argument("-v", "--verbose", action="store_true", help="print the font mapping and the game's warn() lines")
    args = ap.parse_args()

    if args.list:
        print("scenarios: " + ", ".join(SCENARIOS))
        print("(menu:<Window>[:<Tab>] also takes a tab or an Index group, e.g. menu:Index:Mythic; shop:<tab>;"
              " tutorial:<step>, npc:<n>)")
        return 0
    if not args.scenario:
        ap.error("a scenario is required (or --list)")
    fonts = FontBook()
    if args.verbose:
        print("fonts:")
        for line in fonts.mapping(["LuckiestGuy", "FredokaOne", "NunitoExtraBold", "NunitoBoldItalic", "Nunito",
                                   "BuilderSansBold", "GothamBlack", "SourceSans"]):
            print(line)
        print("  emoji                -> %s" % (os.path.basename(fonts.emoji_path[0]) if fonts.emoji_path else "none"))
    scenario = args.scenario
    is_file = scenario.lower().endswith(".json")
    if is_file and not os.path.isfile(scenario):
        sys.exit("no such dump file: " + scenario)
    safe = "".join(c if c.isalnum() or c in "-_" else "_" for c in os.path.basename(scenario).replace(".json", ""))

    t0 = time.time()
    if args.grid:
        if is_file:
            ap.error("--grid needs a scenario, not a dump file")
        if args.crop or args.scale != 1.0:
            ap.error("--crop / --scale work on single renders, not on --grid")
        cells = []
        for (w, h) in GRID_SIZES:
            touch = is_touch(w, h, args.touch)
            t1 = time.time()
            dump = dump_scenario(scenario, w, h, touch, fonts, None, args.engine, args.echo, args.verbose, sheets=args.sheets,
                                 boss=args.boss, fallback=args.fallback)
            img, r = render_one(dump, fonts, args)
            label = "%dx%d%s" % (w, h, " touch" if touch else "")
            smallest = print_report(dump, r, "%s %s (%.1fs)" % (scenario, label, time.time() - t1), args.verbose)
            cap = label + ("|smallest text %.1f px" % smallest["size"] if smallest else "|no text")
            cells.append((img, cap))
        sheet = grid_sheet(cells, fonts, "Nimbus Climb UI: " + scenario)
        out = args.out or ("gui_%s_grid.png" % safe)
        sheet.save(out)
        print("wrote %s (%dx%d) in %.1fs" % (out, sheet.width, sheet.height, time.time() - t0))
        return 0

    w, h = args.size
    if is_file:
        with open(scenario, encoding="utf-8") as fh:
            dump = json.load(fh)
        w, h = int(dump["viewport"][0]), int(dump["viewport"][1])
        label = "%s (%dx%d)" % (scenario, w, h)
    else:
        touch = is_touch(w, h, args.touch)
        dump = dump_scenario(scenario, w, h, touch, fonts, args.json, args.engine, args.echo, args.verbose, sheets=args.sheets,
                             boss=args.boss, fallback=args.fallback, hudslim=args.hudslim, hudarc=hudarc_spec(args))
        label = "%s at %dx%d%s" % (scenario, w, h, " (touch)" if touch else "")
        print("dumped %s in %.1fs (text metrics: %s)" % (label, time.time() - t0, dump.get("metrics", "?")))
    t1 = time.time()
    img, r = render_one(dump, fonts, args)
    print_report(dump, r, label, args.verbose)
    out = args.out or ("gui_%s_%dx%d.png" % (safe, w, h))
    img.save(out)
    print("wrote %s (%dx%d) in %.1fs" % (out, img.width, img.height, time.time() - t1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
