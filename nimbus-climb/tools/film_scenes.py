"""The scenes of the melee films (PLAN_melee1.md 4.2), shared by film_melee.py and film_compare.py.

Every scene is a real fight: the real server simulation (BattleSim) sends its messages `delay` s late, the real client
draws them. start = studs from the enemy where my pet begins (it walks in, as in the game); trainer = (studs from the
enemy, studs to the side); zoom / yaw / pitch = the player's camera round the trainer (yaw 0 = straight down the
attack line, 45 = from the side); secs = the length at full speed.
"""

STORM2 = dict(my="stormfang", myEvo=2)

SCENES = {
    "s1_small_quick": dict(
        title="Maple Fox bites Biscuit Bear", mode="Duel", my="maple_fox", myEvo=0, foe="biscuit_bear", foeEvo=0,
        start=23, trainer=(18, 5.5), zoom=12.5, yaw=0, secs=5.5),
    "s2_big_titan_behind": dict(
        STORM2, title="Stormfang (evolved twice) bites the Storm Titan", mode="Raid", boss="storm_titan",
        start=30, trainer=(27, 5), zoom=22, yaw=0, secs=6.0),
    "s2_big_titan_45": dict(
        STORM2, title="Stormfang and the Storm Titan, from an angle", mode="Raid", boss="storm_titan",
        start=30, trainer=(22, 10), zoom=22, yaw=45, secs=6.0),
    "s2_big_titan_30fps": dict(
        STORM2, title="Stormfang and the Titan at 30 frames a second", mode="Raid", boss="storm_titan",
        start=30, trainer=(27, 5), zoom=22, yaw=0, secs=6.0, fps=30),
    "s2_big_titan_200ms": dict(
        STORM2, title="Stormfang and the Titan, slow internet", mode="Raid", boss="storm_titan",
        start=30, trainer=(27, 5), zoom=22, yaw=0, secs=6.0, delay=0.2),
    "s3_big_heavy": dict(
        title="Sunbeam Bear (evolved twice) bites a small frog", mode="Dungeon", my="sunbeam_bear", myEvo=2,
        foe="puddle_frog", foeEvo=0, start=24, trainer=(23, 5), zoom=16, yaw=0, secs=7.0),
    "s4_crowd": dict(
        STORM2, title="Eight pets on the Storm Titan at once", mode="Raid", boss="storm_titan",
        allies=[("maple_fox", 1), ("sunbeam_bear", 2), ("mallow_kitten", 1), ("aurora_fox", 2), ("biscuit_bear", 1),
                ("magma_cub", 2), ("storm_tabby", 1)],
        start=31, spread=0.42, trainer=(30, 5), zoom=22, yaw=0, secs=6.0),
    "s5_flurry": dict(
        STORM2, title="Fast biting: Stormfang with Attack Speed 10", mode="Raid", boss="storm_titan", speed=10,
        start=30, trainer=(24, 9), zoom=22, yaw=35, secs=5.0),
    "s6_double": dict(
        STORM2, title="Double strike (here always, in the game 1 in 5)", mode="Duel", foe="sunbeam_bear", foeEvo=2, twist="Double",
        start=27, trainer=(24, 6), zoom=18, yaw=15, secs=5.0),
    "s6_thorns": dict(
        STORM2, title="Thorns: the shield pricks my pet back", mode="Duel", foe="sunbeam_bear", foeEvo=2, twist="Thorns",
        start=27, trainer=(24, 6), zoom=18, yaw=15, secs=5.0),
}

# the six scenes of the plan and the film files that show each
PLAN = {
    1: ["s1_small_quick"],
    2: ["s2_big_titan_behind", "s2_big_titan_45", "s2_big_titan_30fps", "s2_big_titan_200ms"],
    3: ["s3_big_heavy"],
    4: ["s4_crowd"],
    5: ["s5_flurry"],
    6: ["s6_double", "s6_thorns"],
}


def scene(name):
    o = dict(delay=0.08, fps=60, seed=13, level=60, pitch=18)
    o.update(SCENES[name])
    o["name"] = name
    return o
