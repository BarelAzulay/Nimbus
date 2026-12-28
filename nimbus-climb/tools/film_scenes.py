"""The scenes of the melee films (PLAN_melee1.md 4.2), shared by film_melee.py and film_compare.py.

Every scene is a real fight: the real server simulation (BattleSim) sends its messages `delay` s late, the real client
draws them. start = studs from the enemy where my pet begins (it walks in, as in the game); trainer = (studs from the
enemy, studs to the side); zoom / yaw / pitch = the player's camera round the trainer (yaw 0 = straight down the
attack line, 45 = from the side); secs = the length at full speed. note_now = one line under the title of the film of
today's move: what it really shows where the title alone could mislead.
HP, damage, shields and chances are never set here: they are BattleSim's for these pets at these levels. What a scene does
set up is listed by staged() and stands in every film.
"""

STORM2 = dict(my="stormfang", myEvo=2)
ELEMENTS = ["Frost", "Nature", "Earth", "Water", "Flame", "Storm", "Celestial", "Shadow"]

SCENES = {
    "s1_small_quick": dict(
        title="Maple Fox bites Biscuit Bear", mode="Duel", my="maple_fox", myEvo=0, foe="biscuit_bear", foeEvo=0,
        start=34, foeZ=-17, trainer=(18, 9), zoom=12.5, yaw=0, secs=5.5),
    "s2_big_titan_behind": dict(
        STORM2, title="Stormfang (evolved twice) bites the Storm Titan", mode="Raid", boss="storm_titan",
        start=41, trainer=(27, 5), zoom=22, yaw=0, secs=6.0),
    "s2_big_titan_45": dict(
        STORM2, title="Stormfang and the Storm Titan, from an angle", mode="Raid", boss="storm_titan",
        start=41, trainer=(16, 22), zoom=22, yaw=45, pitch=3, secs=6.0),
    "s2_big_titan_30fps": dict(
        STORM2, title="Stormfang and the Titan at 30 frames a second", mode="Raid", boss="storm_titan",
        start=41, trainer=(27, 5), zoom=22, yaw=0, secs=6.0, fps=30),
    "s2_big_titan_200ms": dict(
        STORM2, title="Stormfang and the Titan, slow internet", mode="Raid", boss="storm_titan",
        start=41, trainer=(27, 5), zoom=22, yaw=0, secs=6.0, delay=0.2),
    # (floor 4 of the game's dungeon sends this frog at level 32 to 36; a level-20 bear needs about ten bites for it)
    "s3_big_heavy": dict(
        title="Sunbeam Bear (evolved twice) bites a small frog", mode="Dungeon", my="sunbeam_bear", myEvo=2, level=20, floor=4,
        foe="puddle_frog", foeEvo=0, foeLevel=33, start=34, foeZ=-17, trainer=(23, 5), zoom=16, yaw=0, secs=7.0),
    # (hc-melee-proto) the same fight from an angle: from behind, the trainer stands in front of a big pet
    "s3_big_heavy_45": dict(
        title="The big bear and the frog, from an angle", mode="Dungeon", my="sunbeam_bear", myEvo=2, level=20, floor=4,
        foe="puddle_frog", foeEvo=0, foeLevel=33, start=34, foeZ=-17, trainer=(15, 18), zoom=16, yaw=32, pitch=14, secs=7.0),
    # (hc-melee-proto) a heavy pet at its full size, for the looks: in the Dungeon the newer builds draw pets smaller (decision 69), so "now"
    # and the looks could not be compared there. A duel, the same size in every build; foeStill: the enemy does not bite back over the bite
    "s3_heavy_duel_45": dict(
        title="The big Sunbeam Bear at its full size, in a duel", mode="Duel", my="sunbeam_bear", myEvo=2, foe="biscuit_bear", foeEvo=0, foeLevel=100, foeStill=True,
        start=34, foeZ=-17, trainer=(12, 14), zoom=15, yaw=48, pitch=8, secs=7.0),
    "s4_crowd": dict(
        STORM2, title="Eight pets on the Storm Titan at once", mode="Raid", boss="storm_titan",
        allies=[("maple_fox", 1), ("sunbeam_bear", 2), ("mallow_kitten", 1), ("aurora_fox", 2), ("biscuit_bear", 1),
                ("magma_cub", 2), ("storm_tabby", 1)],
        start=41, spread=0.42, trainer=(30, 5), zoom=22, yaw=0, secs=6.0),
    "s5_flurry": dict(
        STORM2, title="Fast biting: Stormfang with Attack Speed 10", mode="Raid", boss="storm_titan", speed=10,
        start=41, trainer=(24, 9), zoom=22, yaw=35, secs=5.0),
    "s6_double": dict(
        title="Double strike: 1 bite in 5 hits twice", mode="Duel", my="aurora_fox", myEvo=2, twist="Double", specialFrom="candy_unicorn", castAt=2.5,
        note_now="after its special the fox bites from too far away, single and double bites alike: the run's fault (plan C1), not the Double strike's",
        foe="sunbeam_bear", foeEvo=1, start=34, foeZ=-17, trainer=(22, 9), zoom=16, yaw=15, secs=9.0),
    "s6_thorns": dict(
        title="Thorns: the shield pricks my pet back", mode="Duel", my="maple_fox", myEvo=0, foe="biscuit_bear", foeEvo=1, twist="Thorns",
        note_now="the mouth ends inside the bear with and without the shield: the run's fault (plan C1), not the shield's",
        start=34, foeZ=-17, trainer=(20, 9), zoom=14, yaw=15, secs=8.0),
    # (hc-melee-swoop) a dungeon room as it is: two enemies, the trainer close, the run's camera; the pet goes from one to the other
    "s9_room_two": dict(
        title="A dungeon room: the ice pet and two pups", mode="Dungeon", my="aurora_fox", myEvo=1, level=30, floor=4,
        foe="pebble_pup", foeEvo=0, foeLevel=30, foes=2, start=34, foeZ=-17, trainer=(10, 10), zoom=12, yaw=-36, pitch=14, secs=7.0),
    # (hc-melee-swoop) as it is played: the trainer stands in the lane, the pet beside them, five to eight studs from the camera
    "s10_play_duel": dict(
        title="The ice pet, from where you play", mode="Duel", my="aurora_fox", myEvo=0, foe="biscuit_bear", foeEvo=0,
        start=34, foeZ=-17, trainer=(12, 3), zoom=12.5, yaw=0, secs=6.5),
    # the owner's own words (2026-12-26): "a melee short range ice element pet". Aurora Fox is the only melee ice pet of the game
    "s7_ice_duel": dict(
        title="Aurora Fox, the ice pet, bites Biscuit Bear", mode="Duel", my="aurora_fox", myEvo=0, foe="biscuit_bear", foeEvo=0,
        start=34, foeZ=-17, trainer=(18, 9), zoom=12.5, yaw=0, secs=5.5),
    "s7_ice_titan": dict(
        title="The ice pet, evolved twice, bites the Titan", mode="Raid", boss="storm_titan", my="aurora_fox", myEvo=2,
        start=41, trainer=(27, 5), zoom=22, yaw=0, secs=6.0),
    # (hc-melee-fix) one bite of every element, one after the other: what the owner saw with the ice pet can sit in any of them
    "s8_elements": dict(
        title="Every element, one bite each", mode="Duel", my="maple_fox", myEvo=0,
        foe="biscuit_bear", foeEvo=1, start=34, foeZ=-17, trainer=(18, 9), zoom=12.5, yaw=0, secs=8.2, looks=[[e, "Epic", 0] for e in ELEMENTS]),
    "s8_elements_big": dict(
        STORM2, title="Every element on a big Secret pet", mode="Duel",
        foe="sunbeam_bear", foeEvo=1, start=34, foeZ=-17, trainer=(21, 11), zoom=16, yaw=15, secs=8.0, looks=[[e, "Secret", 2] for e in ELEMENTS]),
}

# the six scenes of the plan and the film files that show each; 7 = the plan's line of the owner (an ice melee pet must be in the films);
# 8 = every element (hc-melee-fix); 9 = a dungeon room with two enemies, 10 = a duel at the camera it is played at (hc-melee-swoop)
PLAN = {
    1: ["s1_small_quick"],
    2: ["s2_big_titan_behind", "s2_big_titan_45", "s2_big_titan_30fps", "s2_big_titan_200ms"],
    3: ["s3_big_heavy", "s3_big_heavy_45", "s3_heavy_duel_45"],
    4: ["s4_crowd"],
    5: ["s5_flurry"],
    6: ["s6_double", "s6_thorns"],
    7: ["s7_ice_duel", "s7_ice_titan"],
    8: ["s8_elements", "s8_elements_big"],
    9: ["s9_room_two"],
    10: ["s10_play_duel"],
}


def scene(name):
    o = dict(delay=0.08, fps=60, seed=13, level=60, pitch=18)
    o.update(SCENES[name])
    o["name"] = name
    return o


def staged(o):
    """what is set up for the film and is not simply the game running: shown in the film and kept in its numbers"""
    out = []
    if o["mode"] == "Raid":
        out.append("the boss's own area attacks and helpers are held back")
    if o["mode"] == "Dungeon" and o.get("foes", 1) < 2:
        out.append("one enemy instead of two")
    if o.get("allies"):
        out.append("all eight start on one side")
    if o.get("twist") == "Double":
        out.append("only a FUSED pet can do this in the game: here this fox has the unicorn's Sugar Rush, ready at the start")
    elif o.get("twist") == "Thorns":
        out.append("the bear starts with a full special meter")
    else:
        out.append("no special moves")
    if o.get("foeStill"):
        out.append("the enemy's own bites are held back")
    if o.get("looks"):
        out.append("each bite wears the next element's effects (%s)" % ", ".join(e.lower() for e, _, _ in o["looks"]))
    return out
