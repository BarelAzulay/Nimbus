#!/usr/bin/env python3
"""Nimbus Climb: tycoon economy simulation (ARCHITECTURE_V3.md "Phase 5 build contract" 3.1, 3.3-3.5, 9.2, 12.3;
the Phase 4 contract 3.1-3.7 / 3.12 where Phase 5 is silent).

Phase 5: ONE Berry Farm (id Press1, 40 levels) raises the Food of every meal; the Coin Magnet is merged into the Pet
Garden (Radius / PileSeconds by Garden level); the Food Machine turns BERRIES into XP (the garden grows Berries.Share
berries per $1 of Cloud Cash into a 30-minute basket; no Cash is spent on food); PetPower uses PetCatalog.LevelFactor
(an evolution multiplies the LEVEL BONUS: x1.5 / x1.875); station prices are the Phase 4 prices x1.25 (House and decor
not scaled, decor 0.4x). This file is the port of the home design's `sim_p5.py` (+ the dungeon flag and --migrate5).

HOW TO RUN (from the repo root; Python 3.8+, no packages needed for the simulation itself)
    python3 tools/sim_tycoon.py                  timeline of one typical player + Monte Carlo + target check
    python3 tools/sim_tycoon.py --quiet          summary only (no purchase-by-purchase timeline)
    python3 tools/sim_tycoon.py --seed 7         another typical player (different roulette luck)
    python3 tools/sim_tycoon.py --runs 6         follow 6 prestiges in the timeline
    python3 tools/sim_tycoon.py --mode combat    the timeline player only ever gets Combat pets (they earn 1/1.6)
    python3 tools/sim_tycoon.py --mc 400         Monte Carlo size (default 120 players, 3 prestige runs each)
    python3 tools/sim_tycoon.py --ring 0.08      a kid who climbs the Champion Ring regularly (+8% Cash, from minute 30)
    python3 tools/sim_tycoon.py --dungeon 0.1    a kid who runs a dungeon floor every 10 minutes (contract 5.2 Cash; the
                                                 run takes 3+ minutes away from the yard; from minute 30)
    python3 tools/sim_tycoon.py --cash-mult 2    the x2 Cash pass: the Cash credited at the scoop, the Ring and the Dungeon
                                                 x2 (the lawn, the piles and the berries stay base)
    python3 tools/sim_tycoon.py --xp-mult 2      the x2 Pet XP pass / an XP potion: the feed XP x2 (battle XP is
                                                 sim_battle.lua's xpmult=N; the balance matrix runs both)
    python3 tools/sim_tycoon.py --daily          the daily gift ladders of Config.Daily on the sim clock: the day-1 streak
                                                 cell at minute 10 (it unlocks after Config.Daily.UnlockSeconds of play,
                                                 DAILY_UNLOCK_MIN), the play tiers at 10/20/30/60/90/120/180 min
    python3 tools/sim_tycoon.py --daily --vip    VIP doubles the Cash / Tokens streak cells of that ladder
    python3 tools/sim_tycoon.py --grant 2000@3,200   a one-time grant (the Sky Trove): $2,000 and 200 Tokens at minute 3;
                                                 the Tokens buy Cloud spins at 50 (repeatable)
    python3 tools/sim_tycoon.py --check          compare the constants below with src/shared/TycoonCatalog.lua (tables,
                                                 AvailablePads with stars, SignedPads, FoldLegacy, BasketCap,
                                                 FeedBerries, income) and run its Validate() (needs `pip install lupa`)
    python3 tools/sim_tycoon.py --gems           [lobby-shop] what gems are worth (spec 2026-11-07 16.1): free gems a day of a
                                                 player who never prestiges and of one in the prestige phase (Config /
                                                 BattleCatalog / the simulated runs), days (hours) per gem spin (printed,
                                                 never a stop), gems per Secret pet, Celestial's 2% Secret, the gem packs
                                                 with their bonus, the Chest line, Robux per spin in gems and in Tokens;
                                                 checks gems per Secret pet, rising packs, the Chest line and PACK_ROBUX
                                                 against Config (needs lupa)
    python3 tools/sim_tycoon.py --migrate5       300 Phase 4 homes (tools/fixtures/sim_tycoon_phase4.py, frozen) folded
                                                 by FoldLegacy: Home Level never down, food, dead ends, pad-time ratios
    python3 tools/sim_tycoon.py --plan plan.png  draw the yard layout of TycoonCatalog.lua from above (lupa + Pillow)
  The wave-2 knobs (held-calls PLAN.md 2.6; the numbers the owner approved, WAVE-2 KNOBS below; all off by default):
    python3 tools/sim_tycoon.py --pity           [I13] the luck meter: a sure top egg on spin PITY_AT of each machine
                                                 (Cloud 100 / Storm 40 / Sky 50 / Celestial 75), counted like the game
    python3 tools/sim_tycoon.py --index          [I14] the Pet Index: a set's prize (150 .. 30,000 Tokens) at the minute
                                                 this player finishes the set, and +1% Cash a claimed set (up to +7%)
    python3 tools/sim_tycoon.py --index 3        ...for a player who already held 3 sets at minute 0 (x1.03 from the
                                                 start, those prizes not paid again; 7 = the perk at its cap)
    python3 tools/sim_tycoon.py --obby-once      [I15] the one-time obby Tokens (first clear, bronze, silver, gold) at the
                                                 minutes of OBBY_NEW_PLAYER, or of "MIN:Level:flag+flag,..."
    python3 tools/sim_tycoon.py --tasks          [I5] the day's three Sky Tasks (65-80 Tokens) a play day; --tasks 75 = a
                                                 flat 75 a day; with --gems: the weekly task's 5 Gems a week
    python3 tools/sim_tycoon.py --double 0.125 --battle-tokens 135   [I4] 0.125 h of each play day inside a Double
                                                 Rewards window for a player who earns 135 battle Tokens an hour
                                                 (a stated input: the sim has no battle Tokens of its own)
    python3 tools/sim_tycoon.py --day-minutes 90 the length of a play day for --tasks and --double (default 30)
  Knob Tokens go into one wallet and buy Cloud spins at 50, the way --grant's Tokens do; the rest stays in the wallet.
Exit status 1 when a target is missed (or --check / --migrate5 finds a problem).

WHAT IT SIMULATES (one second per step)
  * An ACTIVE player claims a home at t = 0 with 0 Cash, scoops the Cloud Cash every SCOOP_EVERY seconds and spends
    BUY_OVERHEAD seconds walking to each pad.
  * Buying: the best-value pad (coins gained per Cash; a pad without coins counts as a small share of the current
    income, a new house as HOUSE_WEIGHT of it, the first Food Machine as FOOD_MACHINE_WEIGHT) among the pads it
    could afford within PATIENCE seconds, saving for it while buying any affordable pad that costs at most FILLER of
    that target. While the next house waits for Home Level (or the Sky Castle for Home Level 40) every level gets a
    bonus. Prices are x(1 + PRESTIGE_PRICE_STEP) ^ stars.
  * Pets: roulette rolls on a schedule (ROLLS), each with the real odds of Config.Roulettes and the real share of
    Economy / Combat pets per rarity; the best pets (by PetPower) fill the open garden places (3 + stars, at most 12).
  * Berries: the garden grows BERRY[0] berries per $1 of Cloud Cash into the basket (BasketCap); at every scoop the kid
    feeds (FeedBerries per feed, FEED_SHARE of the bar) the pet closest to an evolution first and presses EVOLVE.
  * Prestige as soon as the Sky Castle stands and the Home Level is 40: stations reset except the decor and the
    Garden (back to level 1), Cash and the coins on the lawn reset, pets keep their levels and evolutions, berries
    and DecorCredit stay, +1 star (coins x1.25, +1 garden place, Gems).

THE CONSTANTS BLOCK below must equal src/shared/TycoonCatalog.lua (and the pet data of PetCatalog / Config):
tools/smoke_p4_economy.lua (smoke scenario p2_economy) reads the block and fails on any difference, and `--check`
does the same from Python. Tune here, run the sim, then copy the numbers into the catalog (or the other way round).
"""
import argparse
import importlib
import importlib.util
import math
import os
import random
import re
import statistics
import sys
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

# ==== BEGIN SIM CONSTANTS ====
# Read by tools/smoke_p4_economy.lua: exactly one `NAME = value` per line, value = a number, a list of numbers or a
# "string"; '#' starts a comment. Station constants are named <KIND>_<StationId>.
# PRICE_<id>: BASE Cash to build / upgrade TO level 1, 2, ...   CAPS_<id>: max level at Cottage, Villa, Manor, Sky Castle
# REQ_<id>: "<stationId>=level ... House=<tier> Prestige=n" (station keys hide the pad until built)
PRICE_Press1 = [15, 70, 160, 450, 520, 1400, 1500, 3100, 4400, 7500, 11000, 19000, 22000, 25000, 28000, 31000, 45000, 48000, 110000, 120000, 150000, 160000, 200000, 220000, 320000, 340000, 360000, 380000, 460000, 510000, 610000, 790000, 850000, 1000000, 1400000, 1500000, 1800000, 2200000, 2800000, 4000000]
PRICE_Garden = [0, 15000, 38000, 140000, 360000, 750000, 1500000, 3000000]
PRICE_Kitchen = [120, 22000, 400000, 850000, 2400000]  # bug batch 2 #9: was 300, 44000
PRICE_Gym = [3800, 140000, 520000, 1200000, 2800000]
PRICE_Vault = [11000, 110000, 460000, 1000000, 2500000]
PRICE_House = [180, 24000, 200000, 880000]
PRICE_FusionMachine = [31000, 420000, 1800000]
PRICE_ArenaGate = [320000]
PRICE_DecorFence = [2800, 19000, 200000]
PRICE_DecorFountain = [18000, 200000, 600000]
PRICE_DecorPodium = [3600, 38000, 230000]
CAPS_Press1 = [10, 22, 37, 40]
CAPS_Garden = [2, 4, 6, 8]
CAPS_Kitchen = [1, 2, 4, 5]
CAPS_Gym = [1, 2, 4, 5]
CAPS_Vault = [1, 2, 4, 5]
CAPS_House = [4, 4, 4, 4]
CAPS_FusionMachine = [1, 2, 3, 3]
CAPS_ArenaGate = [1, 1, 1, 1]
CAPS_DecorFence = [1, 2, 3, 3]
CAPS_DecorFountain = [1, 2, 3, 3]
CAPS_DecorPodium = [1, 2, 3, 3]
REQ_Press1 = "Garden=1"
REQ_Garden = ""  # the root: a fresh home shows only the free Pet Garden
REQ_Kitchen = "Press1=1"
REQ_Gym = "Kitchen=1"
REQ_Vault = "Press1=6"
REQ_House = "Press1=2"
REQ_FusionMachine = "Kitchen=1 Prestige=1"
REQ_ArenaGate = "Gym=1"
REQ_DecorFence = "Garden=1"
REQ_DecorFountain = "Kitchen=1"
REQ_DecorPodium = "Garden=1"
KEEP_ON_PRESTIGE = "DecorFence DecorFountain DecorPodium"
RESET_LEVEL = "Garden=1"  # stations a Prestige sets to this level instead of 0 (the Garden: the coins never stop)
COMING_SOON = ""  # none since Phase 3
PLANT_FOOD_Press1 = [7, 9, 12, 15, 19, 25, 32, 41, 54, 69, 77, 90, 105, 122, 143, 166, 194, 227, 264, 309, 360, 420, 444, 483, 526, 573, 624, 680, 740, 806, 878, 956, 1041, 1133, 1234, 1344, 1463, 1585, 1838, 2132]  # Berry Farm Effects.Food
# effects (by station level)
GARDEN_LUCKY = [0, 0.02, 0.04, 0.06, 0.08, 0.1, 0.12, 0.15]  # chance a coin is Lucky (x LuckyMult)
GARDEN_RADIUS = [8, 10, 12, 14, 16, 19, 22, 26]  # scoop radius, studs (the Coin Magnet merged into the Garden)
GARDEN_PILE_SECONDS = [300, 330, 360, 390, 420, 480, 540, 600]  # a slot's lawn holds this many seconds of coins
LEGACY_MAGNET_RADIUS = [9, 12, 16, 20, 26]  # TycoonCatalog.LegacyMagnet: a folded Coin Magnet until the next Prestige
LEGACY_MAGNET_PILE_SECONDS = [300, 360, 420, 480, 600]
FEED_SHARE = [0.25, 0.3, 0.35, 0.42, 0.5]  # Food Machine (Kitchen): share of the XP bar per feed
TRAINING_SLOTS = [1, 2, 3, 4, 5]  # Training Place (Gym): pets training at once
VAULT_PILE_SECONDS = [300, 600, 900, 1200, 1800]  # added to the pile size
VAULT_OFFLINE_PERCENT = [0.1, 0.15, 0.2, 0.25, 0.3]
VAULT_OFFLINE_HOURS = [1, 2, 3, 4, 4]
OFFLINE_MIN_SECONDS = 120
FUSION_TOKEN_DISCOUNT = [0, 0.1, 0.2]
HOUSE_HOME_LEVEL = [0, 10, 20, 30]
PRESTIGE_HOME_LEVEL = 40
PRESTIGE_MULTIPLIER = 1.25  # coins x1.25 per star
PRESTIGE_GEMS = [100, 10, 25]  # first reward, minus per later star, floor
PRESTIGE_GARDEN_SLOTS = [3, 1, 12]  # GardenSlotsBase, GardenSlotsPerStar, GardenSlotsMax
PRESTIGE_PRICE_STEP = 0.5  # station prices x(1 + step) ^ stars
COINS = [8, 12, 5, 6, 240]  # MealSeconds, GrassFood, LuckyMult, BaseRadius, BasePileSeconds
COINS_POOP = [3, 3]  # PoopMeals (one poop = 3 meals), DropsPerPet
COINS_DROP_STAGES = [1, 2, 4, 8]  # a drop's stage 1..4 from that many poops of value
FEED_BASE = 2.0  # one feed costs XpToNext(level) x RarityScale x FEED_BASE
TRAINING = [10, 300, 1]  # MaxRank, CostBase (rank r costs CostBase x r^2 x RarityScale), MinutesPerRank
PET_XP = [100, 20, 1.6, 5]  # MaxLevel, Base, Exponent, Round: XpToNext(L) = round(Base * L ^ Exponent / Round) * Round
TIER_MULTIPLIER = [1, 1.5, 2.5]  # Normal, Golden, Rainbow
# pets (from Config + PetCatalog; the smoke check verifies them): rarity order Common .. Secret
RARITY_SCALE = [1, 1.5, 2.3, 3.5, 5.5, 8.5, 13]
LEVEL_CAPS = [100, 100, 100, 100, 100, 100, 100]  # PetCatalog.LevelCap by rarity (the player's rule: every pet to 100)
ROLE_MULT = [1.6, 1]  # PetCatalog.RoleMult Economy, Combat
EVOLUTION_LEVELS = [20, 50]  # PetCatalog.EvolutionLevels
EVOLUTION_BONUS = [1.5, 1.875]  # PetCatalog.EvolutionBonus[1], [2]: an evolution multiplies the LEVEL BONUS
EVOLVE_TWICE = [0, 0, 0, 1, 1, 1, 1]  # PetCatalog.MaxEvolution(rarity) == 2 (Epic and rarer)
PET_ROLLABLE = [6, 6, 5, 3, 4, 2, 4]  # rollable pets per rarity, Common .. Secret (the four Secrets: Celestial's 2% row)
PET_ECON_ROLLABLE = [3, 3, 3, 1, 2, 1, 1]  # ...of which Economy pets (the rest are Combat; Phantom Kitsune the one Economy Secret)
ODDS_Cloud = [60, 28, 10, 2, 0, 0, 0]  # Config.Roulettes weights, Common .. Secret
ODDS_Storm = [0, 35, 40, 20, 5, 0, 0]
ODDS_Sky = [0, 0, 35, 45, 17, 3, 0]
ODDS_Celestial = [0, 0, 0, 43, 40, 15, 2]
BERRY = [0.25, 30]  # Berries.Share (berries per $1 of Cloud Cash), Berries.BasketMinutes (the basket holds 30 min of berries)
BERRY_BASKET_MIN = 500  # Berries.BasketMin
BERRY_LEGACY_FOOD = [200, 1200, 6400]  # Berries.LegacyFood Snack, Meal, Feast (the P5Home step converts old food once)
SIGN_MAX = 3  # SignRules.MaxSigns
LEGACY_PLANT_FOOD_Press1 = [7, 9, 12, 16, 21, 27, 35, 45, 59, 76]  # TycoonCatalog.LegacyPlants (FoldLegacy's food floor)
LEGACY_PLANT_FOOD_Press2 = [19, 24, 32, 42, 53, 69, 91, 118, 153, 199]
LEGACY_PLANT_FOOD_Press3 = [49, 63, 82, 107, 140, 180, 235, 302, 396, 518]
LEGACY_PLANT_FOOD_Press4 = [127, 164, 215, 278, 360, 468, 612, 792, 1030, 1339]
DECOR_CREDIT_MAX = 18  # Home.DecorCredit 0..18
# [lobby-shop] gems: the owner's prices (docs/superpowers/specs/2026-11-07-lobby-shop-design.md 16.1, gemprice A with changes)
GEM_SPIN = [20, 40, 60, 180]  # Config.Gems.RouletteGemPrices Cloud, Storm, Sky, Celestial
GEM_SECRET = 500  # Config.Gems.SecretRoulette.GemPrice
SECRET_PITY = 7  # Config.Gems.SecretRoulette.PityAt: the 7th Secret Roulette spin in a row without a Secret gives one
GEM_MIX = [40, 100]  # TycoonCatalog.Fusion.Mix Mythic / Secret Gems
GEM_POTION = 100  # Config.Store.GemItems XpPotionGems Gems (a 30-minute XP Potion)
GEM_PACKS = [200, 670, 1950, 5300]  # Config.Gems.Products Gems (Pouch, Bag, Chest, Vault)
PACK_ROBUX = [49, 149, 399, 999]  # Config.Gems.Products Robux (the suggested Creator Hub prices)
TOKEN_PACKS = [1500, 7500, 30000]  # Config.Store.Items Tokens1 / Tokens2 / Tokens3 Grants.Tokens
# ==== END SIM CONSTANTS ====

STATION_ORDER = [
    "Press1", "Garden", "Kitchen", "Gym", "Vault", "House", "FusionMachine", "ArenaGate",
    "DecorFence", "DecorFountain", "DecorPodium",
]
KIND = {
    "Press1": "Farm",
    "Garden": "Garden", "Kitchen": "FoodMachine", "Gym": "Training", "Vault": "Vault", "House": "House",
    "FusionMachine": "Fusion", "ArenaGate": "Arena",
}
NAMES = {"Press1": "Berry Farm", "Garden": "Pet Garden", "Kitchen": "Food Machine", "Gym": "Training Place"}
PLANTS = ("Press1",)
TIERS = ["Cottage", "Villa", "Manor", "SkyCastle"]
TIER_NAMES = ["Cottage", "Villa", "Manor", "Sky Castle"]
RARITIES = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret"]
FOODS = ["Snack", "Meal", "Feast"]  # the Phase 2-4 leftover foods (berries now: BERRY_LEGACY_FOOD)
MEAL_SECONDS, GRASS_FOOD, LUCKY_MULT, BASE_RADIUS, BASE_PILE_SECONDS = COINS
GARDEN_BASE, GARDEN_PER_STAR, GARDEN_MAX = PRESTIGE_GARDEN_SLOTS

# ---- the player model (assumptions, not catalog data) ----
SCOOP_EVERY = 20  # seconds between scoops (the kid walks through the garden)
BUY_OVERHEAD = 4  # seconds to walk to a pad and hold E
PATIENCE = 300  # seconds of income the player is willing to save for one target
FILLER = 0.3  # while saving, buy any affordable pad costing at most this share of the target
HOUSE_WEIGHT = 0.3  # a new house is worth this share of the current income per second
CHORE_WEIGHT = 0.03  # a pad without coins (decor, training, vault...) is worth this share
FOOD_MACHINE_WEIGHT = 0.1  # the first Food Machine (feeding unlocks)
HL_PUSH = 0.2  # extra share for any level while the next house waits for Home Level
FEED_INCOME_SHARE = 0.25  # the kid spends a quarter of the coins at the Food Machine (--feed)
RING_BONUS = 0.0  # extra Cash per second as a share of garden income (a regular Champion Ring climber: --ring 0.08)
DUNGEON_RUNS = 0.0  # dungeon runs per minute of play (--dungeon 0.1: a run every 10 minutes)
# [store] the paid multipliers and the free gifts of the Store build (spec 2026-11-04-shop-retention-design.md section 10):
# every knob reads these module constants unless simulate() gets the keyword; main() sets them from the flags
CASH_MULT = 1.0  # --cash-mult: the x2 Cash pass scales the wallet credit at the scoop, the Ring Cash and the Dungeon Cash
XP_MULT = 1.0  # --xp-mult: the x2 Pet XP pass / potion scales the feed XP (the only XP this sim pays)
DAILY = False  # --daily: the Config.Daily ladders paid on the sim clock (DAILY_STREAK at minute DAILY_UNLOCK_MIN, DAILY_TIERS)
VIP = False  # --vip: doubles the Cash / Tokens STREAK cells (Config.Store.Perks.Vip.DailyMult; never Gems or the play tiers)
GRANT = []  # --grant CASH@MIN,TOKENS: (cash, minute, tokens) each; the Tokens buy Cloud spins at 50 (GRANT_SPIN_TOKENS)
DAILY_STREAK = (120, 400)  # Config.Daily.Days[1]: Cash = max(Min 400, income/s x 2 min)
DAILY_UNLOCK_MIN = 10  # Config.Daily.UnlockSeconds / 60: the streak cell pays at this play minute (gui-redo: the 10-minute unlock; --check compares)
# Config.Daily.Play.Tiers by minute: ("Cash", seconds of income, Min) | ("Tokens", n) | ("Gems", n) | ("Berries",) = the basket cap
DAILY_TIERS = {10: ("Cash", 60, 200), 20: ("Tokens", 40), 30: ("Cash", 180, 600), 60: ("Gems", 10), 90: ("Tokens", 150),
               120: ("Berries",), 180: ("Gems", 25)}
GRANT_SPIN_TOKENS = 50  # Config.Roulettes Cloud price: granted Tokens become Cloud spins at the grant's minute
# a dungeon run's Cash (contract 5.2, BattleCatalog.DungeonRewards; not catalog data here): per room
# max(20 + 10 x floor, income x RoomSeconds), RoomSeconds 3 / 4 / 5 / 12 (boss); the boss chest pays 30 s of income
# 60% of the time; the floor the kid runs: 1 + stars (at most 10)
DUNGEON_ROOM_SECONDS = [3, 4, 5, 12]
DUNGEON_FLOOR_CASH = [20, 10]
DUNGEON_CHEST = [0.6, 30]
BATTLE_START_MINUTES = 30  # Ring Cash and dungeon runs start here: tutorial chapter 3 (team -> dungeon -> raid -> ring)
                           # comes after the home chapter (steps 10-14), so the first half hour is home-only play
DUNGEON_RUN_MINUTES = [3.0, 0.25]  # a run takes 3 min on floor 1, +15 s per floor (dungeon design loot_proto): the kid is
                                   # away from the yard (no scoops, no buys; the lawn fills up to PileSeconds)
# roulette rolls: (minutes after the first claim, roulette). The tutorial gives one Cloud roll and its match pays
# another; afterwards an obby run every ~15-30 minutes buys a roll (Storm / Sky as the token income grows).
ROLLS = [(0, "Cloud"), (0, "Cloud"), (12, "Cloud"), (25, "Cloud"), (40, "Cloud"), (55, "Storm"), (75, "Cloud"),
         (95, "Storm"), (115, "Cloud"), (135, "Storm"), (160, "Storm"), (190, "Sky"), (220, "Storm"), (250, "Sky"),
         (280, "Storm"), (320, "Sky"), (360, "Storm"), (400, "Sky"), (440, "Storm"), (480, "Sky"), (540, "Sky"),
         (600, "Celestial"), (660, "Sky"), (720, "Celestial")]
# ---- WAVE-2 KNOBS (held-calls PLAN.md 2.6 and 12.1; tools/test_sim_knobs.py holds one check per knob) ----
# Every knob is off by default: with none of them a run prints what it printed before they existed. The numbers are the
# ones the owner approved (owner decision 9); the game gets them with wave 2b (hc-luck, hc-obby, hc-tasks), so they are
# NOT in the SIM CONSTANTS block above (smoke_p4_economy.lua compares that block with the game as it is today).
# --check compares PITY_AT, INDEX_PERK and INDEX_PRIZES as soon as Config has them, and INDEX_SET_SIZE today.
PITY = False  # --pity [I13]: a machine's spin without its top egg adds one; spin PITY_AT of a dry run gives the top egg
PITY_AT = {"Cloud": 100, "Storm": 40, "Sky": 50, "Celestial": 75}  # Config.Roulettes[i].PityAt (approved)
INDEX = None  # --index [SETS] [I14]: None = off; N = the sets (Common first) this player held before minute 0
INDEX_PRIZES = [150, 360, 900, 2400, 6000, 15000, 30000]  # Config.Index.Rewards Tokens, Common .. Secret (approved: x3)
INDEX_PERK = [0.01, 0.07]  # Config.Index.Perk Cash (a claimed set), Max: one factor in Multipliers.Cash, times the pass
INDEX_SET_SIZE = [6, 6, 5, 3, 4, 4, 5]  # pets in each PetCatalog.IndexGroups() set (--check compares). A roll can only
                                        # give a ROLLABLE pet (PET_ROLLABLE: 2 of the 4 Mythics, 4 of the 5 Secrets), so
                                        # the sim's player can finish Common .. Legendary; Mythic and Secret need raid pets
OBBY_ONCE = None  # --obby-once [I15]: None = off; a schedule [(minute, level, flag)]: each (level, flag) pays once
OBBY_LEVELS = ["Easy", "Medium", "Hard", "Extreme", "Saint"]
OBBY_PRIZES = {"first": [25, 50, 90, 150, 250], "bronze": [10, 20, 35, 60, 100], "silver": [15, 30, 55, 90, 150],
               "gold": [25, 50, 90, 150, 250]}  # ObbyLevels (approved): 1,695 Tokens in all, once per account
# ASSUMPTION (the numbers page's typical new player, pitch2/numbers/run_tycoon_series.py "obby_plan"): Easy first clear +
# bronze at minute 10, Easy silver + Medium first clear + bronze at 40, Medium silver + Hard first clear + bronze at 90:
# 275 of the 1,695 Tokens. The page gave no minute for the other eleven flags, so this player never earns them.
OBBY_NEW_PLAYER = [(10, "Easy", "first"), (10, "Easy", "bronze"), (40, "Easy", "silver"), (40, "Medium", "first"),
                   (40, "Medium", "bronze"), (90, "Medium", "silver"), (90, "Hard", "first"), (90, "Hard", "bronze")]
TASKS = None  # --tasks [TOKENS] [I5]: None = off; "approved" = three of TASK_PRIZES a play day; a number = that many a day
TASK_PRIZES = [20, 30, 25, 25, 20]  # SkyTasks (approved): Hatch 3 eggs, Clear a Dungeon room, Win 2 Sky Obby runs,
                                    # Win 3 Ring rounds, Feed your pets 5 times
TASKS_A_DAY = 3  # three of the five a day (65-80 Tokens, 72 on average); a fourth claim is refused
WEEKLY_GEMS = 5  # the weekly task (approved): --gems --tasks adds it to the free gems
# ASSUMPTIONS of the play day (the numbers page's, 12.2): a day is DAY_MINUTES of play (30 = the page's casual player; 90 its
# regular one); the player finishes all three tasks every day and claims them TASKS_CLAIM_BEFORE_END_MIN before the day's
# end (the page's grants sat at minutes 25, 55, ...; for a 90-minute day at 85, 175).
DAY_MINUTES = 30  # --day-minutes
TASKS_CLAIM_BEFORE_END_MIN = 5
DOUBLE_HOURS = 0.0  # --double HOURS [I4]: the hours of each play day this player is inside a Double Rewards window (the
                    # first HOURS of the day). 12 windows of 30 min a day: a quarter of the play time for a random log-in
                    # (0.125 h of a 30-minute day), all of it for a player who times every session (0.5 h)
BATTLE_TOKENS = 0.0  # --battle-tokens PER_HOUR: a STATED INPUT (the sim has no battle-token income; ROLLS stands for the
                     # spending). The window doubles them, so each hour met adds PER_HOUR Tokens. The page's model: 135 (a
                     # new player) / 516 (a mid player) battle Tokens an hour (pitch2/numbers/model.json players.*.battle_doubled)
KNOB_SPIN = "Cloud"  # knob Tokens buy this machine's spins, the way --grant's Tokens do (GRANT_SPIN_TOKENS)...
KNOB_SPIN_TOKENS = 50  # ...at Config.Roulettes Cloud price; what is left stays in the wallet for the next Tokens

# [hc-small2, PLAN_hc-small2.md item 2] --obby-chain LEVEL:CASE[:PACE]: the obby loop as an input (report-only: no target
# reads it). The Fable money audit (2026-12-21) found solo "Play again" started the next run at once, where the pad makes a
# solo player wait the party countdown; since lane hc-obbypay (the owner, 2026-12-22) it takes the party's 3.5 s note: the
# "note" case for everybody ("instant" is the old rule, kept to compare). One win = one
# run of the course + the wait before the next run starts; each win pays the haul (the pickups taken + a win bonus), into the
# knob wallet (Cloud spins at 50). The bonus: Config.Match.TokenBonusOnWin; since lane hc-obbypay2 (owner decision 53) a win
# of a "Play again" match pays TokenBonusOnAgain instead, so in the "note" case a day's first win (it came from the pad)
# pays in full and each later one the smaller bonus. Each play day the chain is its LAST OBBY_CHAIN_MINUTES, and the
# kid is away from the yard meanwhile (no scoops, so no purchases: the lawn fills to its pile and the pets nap).
# Read from src/shared/Config.lua (obby_config): Match.PartyCountdown, IntroCountdown, EndScreenSeconds, TokenBonusOnWin,
# TokenBonusOnAgain.
# ASSUMPTIONS (printed by --obby-rates): the run times and course Tokens are the numbers page's medians of 300 seeded runs
# (pitch2/numbers/obby_300.txt, econ_model.py); the share of the course's Tokens a run takes; the walk from the lobby back to
# the portal; when the kid taps "Play again" on the end screen; the restart's note (measured on hc-cards: party tap ->
# match 3.83 s where solo was 0.07 s, fa_money_probe_obby_cycle_head_8a82b77a.log; solo since hc-obbypay 3.57 to 3.77 s,
# evidence/obbypay/ob_probe_cycle_head_08f0466c.log: end -> play 10.70 s with a tap after 2 s, 10.8 here).
OBBY_CHAIN = None  # --obby-chain: None = off; (level, case) or (level, case, pace)
OBBY_CHAIN_MINUTES = 10  # --obby-minutes: the chain's minutes at the end of each play day
OBBY_CASES = ("pad", "note", "instant")  # the wait between two wins: back through the pad (end screen, walk, the party
                                         # countdown); "Play again" after the note (the game's rule); at once (the old solo rule)
OBBY_CASE_NAMES = {"pad": "pad", "note": "Play again after the note", "instant": "instant restart"}
OBBY_PACES = ("typical", "good", "clean")
OBBY_RUN_S = {  # seconds from the start to the finish, Easy .. Saint (the numbers page's medians)
    "typical": [62.2, 95.4, 125.1, 207.9, 304.4],
    "good": [41.2, 58.3, 70.0, 104.7, 138.3],
    "clean": [30.4, 41.1, 47.1, 67.6, 86.0],
}
OBBY_COURSE_TOKENS = [43, 67, 83.5, 133, 175]  # the Tokens on each course (the numbers page's medians)
OBBY_COLLECT = 0.85  # ASSUMPTION: the share of them a run takes (the numbers page's haul)
OBBY_WALK_S = 5  # ASSUMPTION: from the lobby back onto the portal pad after the end screen (the page's OBBY_OVERHEAD walk)
OBBY_TAP_S = 2  # ASSUMPTION: the kid taps "Play again" this long after the end screen shows
OBBY_NOTE_S = 3.8  # the note before a restart (MatchService RESTART.NOTE 3 + GRACE 0.5 + the tick, the frame, the round trip)
OBBY_CONFIG = os.path.join(ROOT, "src", "shared", "Config.lua")
_OBBY_CONFIG = {}


def obby_config(path=None):
    """Config.Match's obby timings and win bonuses, read from the Lua source (no lupa needed): {PartyCountdown,
    IntroCountdown, EndScreenSeconds: seconds; TokenBonusOnWin, TokenBonusOnAgain: {level: Tokens}}. Exit 2 when a field
    is missing."""
    path = path or OBBY_CONFIG
    if path in _OBBY_CONFIG:
        return _OBBY_CONFIG[path]
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    m = re.search(r"^Config\.Match\s*=\s*\{(.*?)^\}", text, re.S | re.M)
    body = m.group(1) if m else ""
    out = {}
    for key in ("PartyCountdown", "IntroCountdown", "EndScreenSeconds"):
        f = re.search(r"^\s*%s\s*=\s*([0-9.]+)\s*," % key, body, re.M) if body else None
        if f:
            out[key] = float(f.group(1)) if "." in f.group(1) else int(f.group(1))
    missing = [k for k in ("PartyCountdown", "IntroCountdown", "EndScreenSeconds") if k not in out]
    for key in ("TokenBonusOnWin", "TokenBonusOnAgain"):
        b = re.search(r"^\s*%s\s*=\s*\{([^}]*)\}" % key, body, re.M) if body else None
        if b:
            out[key] = {k: int(v) for k, v in re.findall(r"(\w+)\s*=\s*(\d+)", b.group(1))}
        if key not in out or any(lv not in out[key] for lv in OBBY_LEVELS):
            missing.append(key)
    if missing:
        print("obby_config: Config.Match in %s has no %s" % (path, ", ".join(missing)), file=sys.stderr)
        sys.exit(2)
    _OBBY_CONFIG[path] = out
    return out


def obby_loop(level, case, pace="typical", config=None):
    """One obby win of `level` at `pace` with the `case` wait before the next run: {run_s, wait_s, loop_s, wins_h,
    tokens_win_q (the haul of a win that came from the pad, exact, for the wallet; tokens_win the float), tokens_again_q (of
    each later win of the chain: note = "Play again", the smaller bonus), tokens_h, spins_h (of the later wins; Cloud spins
    at KNOB_SPIN_TOKENS)}."""
    c = config or obby_config()
    i = OBBY_LEVELS.index(level)
    intro = c["IntroCountdown"]
    if case == "pad":
        wait = c["EndScreenSeconds"] + OBBY_WALK_S + c["PartyCountdown"] + intro
    elif case == "note":
        wait = OBBY_TAP_S + OBBY_NOTE_S + intro
    elif case == "instant":
        wait = OBBY_TAP_S + intro
    else:
        raise ValueError("obby case %r (one of %s)" % (case, ", ".join(OBBY_CASES)))
    run_s = OBBY_RUN_S[pace][i]
    loop = run_s + wait
    coins = Fraction(str(OBBY_COLLECT)) * Fraction(str(OBBY_COURSE_TOKENS[i]))
    q = coins + c["TokenBonusOnWin"][level]
    again = coins + c["TokenBonusOnAgain"][level] if case == "note" else q
    wins_h = 3600.0 / loop
    tokens_h = wins_h * float(again)
    return {"run_s": run_s, "wait_s": wait, "loop_s": loop, "wins_h": wins_h, "tokens_win": float(q), "tokens_win_q": q,
            "tokens_again_q": again, "tokens_h": tokens_h, "spins_h": tokens_h / KNOB_SPIN_TOKENS}

# [lobby-shop] --gems: the free-gem player model (assumptions, not catalog data; spec 2026-11-07 5.3). Generous on purpose for a
# player who never prestiges, so a missed balance rule is not the model's fault:
GEM_PLAYERS = [("casual", 30), ("regular", 90)]  # play minutes a day (the pitch research: casual 30 min, regular 1.5 h)
GEM_RAID = (0.25, "High")  # every Raid.RewardMinutes of play a WON raid, Gold medal (damage share 0.25) at the High fight tier
GEM_DUNGEON = (10, 3)  # a dungeon run every 10 minutes of play (the --dungeon 0.1 kid) on floor 3, the first whose boss chest holds Gems
GEM_STREAK_KEPT = True  # the 7-day streak never breaks; the Week Wisp cell's Else (Gems) is not counted (it pays only with a full stack)
GEM_PRESTIGE_SEED = 3  # the prestiging player: this seed's first 10 runs (run_report's "Later runs"), prestige Gems of runs 2-10
GEM_DAY_CASUAL = 20  # ASSUMPTION, printed only: the pitch research's free gems a day of a casual player (30 min a day)
GEM_DAY_REGULAR = 58  # ASSUMPTION, printed only: the pitch research's free gems a day of a regular player (1.5 h a day)
# (spec 16.1: the owner's numbers are final; days per Secret spin are printed by --gems, never a stop)

# ---- targets (ARCHITECTURE_V3.md "Phase 4 build contract" 3.12 / 8.3) ----
TARGETS = dict(
    first_paid_s=60,  # every player: the first paid pad (after the free Garden) within a minute
    early_mean_gap=(0.5, 3.0),  # median player, first 30 minutes: a purchase every 0.5-3 min
    early_p90=3.0,  # 90% of the first-30-minute gaps of the median player
    villa=(25, 40),  # Monte Carlo median, minutes
    p1=(120, 180),  # first prestige: Monte Carlo median, minutes ("about 2-3 hours of active play")
    run_floor_min=12,  # every run of the first 10 (seed player) lasts at least this long
    gems_per_hour=135,  # prestige Gems per hour on runs 2-10 (Phase 3 ran 100-133)
    dead=6.0,  # longest stretch with NOTHING affordable, every player incl. a Combat-only one
    combat_p1=240,  # a Combat-pets-only player still prestiges within this many minutes
    evolve_min=(40, 100),  # the first EVOLVE moment (Monte Carlo median), minutes
    pile_scoops=10,  # an active player never fills a pile: the smallest pile >= 10x the scoop gap
    offline_hours=2.0,  # the best Vault pays at most 2 h of income (and more than nothing)
)


def TARGETS_PAID(m):
    """[store] the four targets a paid multiplier moves (spec section 10), m = max(cash_mult, xp_mult, 1): the lower bounds
    shrink by m (a paying player reaches the Villa, the first prestige and the first EVOLVE sooner), the prestige Gems per
    hour may grow by m; the other targets stay TARGETS."""
    return dict(villa=(25 / m, 40), p1=(120 / m, 180), evolve_min=(40 / m, 100), gems_per_hour=135 * m)


# ------------------------------------------------------------------------------------------------
# catalog model
# ------------------------------------------------------------------------------------------------
def parse_req(text):
    out = {}
    for tok in text.split():
        k, v = tok.split("=")
        out[k] = v if k == "House" else int(v)
    return out


class Station:
    def __init__(self, sid):
        g = globals()
        self.id = sid
        self.kind = KIND.get(sid, "Decor")
        self.price = list(g["PRICE_" + sid])
        self.max = len(self.price)
        self.caps = list(g["CAPS_" + sid])
        self.req = parse_req(g["REQ_" + sid])
        self.keep = sid in KEEP_ON_PRESTIGE.split()
        self.soon = sid in COMING_SOON.split()
        self.reset = parse_req(RESET_LEVEL).get(sid, 0)
        self.food = list(g.get("PLANT_FOOD_" + sid, []))


STATIONS = {sid: Station(sid) for sid in STATION_ORDER}


def xp_to_next(level):
    max_level, base, exp, rnd = PET_XP
    if level >= max_level:
        return math.inf
    return max(rnd, int(math.floor(base * level ** exp / rnd + 0.5)) * rnd)


def feed_xp(level, machine_level):
    """TycoonCatalog.FeedXp: max(1, round(XpToNext x FeedShare[machine])), 0 at the top level / without a machine."""
    if machine_level < 1:
        return 0
    need = xp_to_next(level)
    if need == math.inf:
        return 0
    return max(1, int(math.floor(need * FEED_SHARE[min(machine_level, len(FEED_SHARE)) - 1] + 0.5)))


def feed_price(rarity_index, level):
    """TycoonCatalog.FeedPrice: round(XpToNext x RarityScale x FeedBase); None at the top level."""
    need = xp_to_next(level)
    if need == math.inf:
        return None
    return int(math.floor(need * RARITY_SCALE[rarity_index] * FEED_BASE + 0.5))


def feed_berries(rarity_index, level):
    """TycoonCatalog.FeedBerries: a feed costs the Phase 4 FeedPrice, paid in berries (1 berry = the old $1 of food)."""
    return feed_price(rarity_index, level)


def basket_cap(inc):
    """TycoonCatalog.BasketCap: max(BasketMin, floor(income x Share x 60 x BasketMinutes)) whole berries."""
    return max(BERRY_BASKET_MIN, int(math.floor(max(0.0, inc) * BERRY[0] * 60 * BERRY[1] + 1e-9)))


def signed_pads(pad_list, cash, max_signs=SIGN_MAX):
    """TycoonCatalog.SignedPads over [(id, nextLevel, price, lock)] (+ ("Prestige", ..., lock) entries): the Prestige
    pad when not Locked, then the max_signs cheapest open pads with price <= cash (ties: pad order), else the single
    cheapest open pad."""
    out = set()
    open_ = []
    for i, (sid, _, price, lock) in enumerate(pad_list):
        if lock is not None:
            continue
        if sid == "Prestige":
            out.add(sid)
        else:
            open_.append((price, i, sid))
    open_.sort()
    signed = [sid for price, _, sid in open_ if price <= cash][:max_signs]
    out.update(signed)
    if not signed and open_:
        out.add(open_[0][2])
    return out


def farm_level_for_food(food_):
    for lv, f in enumerate(STATIONS["Press1"].food, 1):
        if f >= food_:
            return lv
    return STATIONS["Press1"].max


def fold_legacy(st, first_time, stars=0):
    """TycoonCatalog.FoldLegacy (9.2 step 3) on a Phase 4 station dict (+ DecorCredit / LegacyMagnet keys): returns
    (the Phase 5 dict, changed)."""
    st = dict(st)
    changed = False
    clamp = lambda v, top: max(0, min(int(v or 0), top))
    old = ("Press2", "Press3", "Press4")
    if first_time or any(k in st for k in old):
        levels = {"Press1": clamp(st.get("Press1", 0), 10 if first_time else STATIONS["Press1"].max)}
        for k in old:
            levels[k] = clamp(st.get(k, 0), 10)
            if k in st:
                del st[k]
                changed = True
        level = sum(levels.values())
        if first_time:
            food_ = sum(globals()["LEGACY_PLANT_FOOD_" + k][lv - 1] for k, lv in levels.items() if lv >= 1)
            if food_ > 0:
                level = max(level, farm_level_for_food(food_))
        level = min(STATIONS["Press1"].max, level)
        if level > 0 and st.get("Press1") != level:
            st["Press1"] = level
            changed = True
        elif level == 0 and "Press1" in st:
            del st["Press1"]
            changed = True
    if "Collector" in st:
        lv = clamp(st.pop("Collector"), len(LEGACY_MAGNET_RADIUS))
        changed = True
        if lv > 0:
            st["LegacyMagnet"] = max(st.get("LegacyMagnet", 0), lv)
    credit = st.get("DecorCredit", 0)
    for target, sources in (("DecorFence", ("DecorFlowers", "DecorBanners")), ("DecorFountain", ("DecorLamps",))):
        if any(k in st for k in sources):
            best = clamp(st.get(target, 0), 3)
            total = best
            for k in sources:
                lv = clamp(st.pop(k, 0), 3)
                total += lv
                best = max(best, lv)
            changed = True
            credit += total - best
            if best > 0:
                st[target] = best
    if credit != st.get("DecorCredit", 0):
        st["DecorCredit"] = min(DECOR_CREDIT_MAX, credit)
    return st, changed


def train_cost(rarity_index, rank):
    return int(math.floor(TRAINING[1] * rank * rank * RARITY_SCALE[rarity_index] + 0.5))


def train_seconds(rank):
    return rank * TRAINING[2] * 60


def tier_of(st):
    return max(1, st.get("House", 0))


# A home is a dict of station levels; two extra keys carry the Phase 5 fold (9.2): "DecorCredit" (the old decor levels
# that did not fit, kept through every Prestige) and "LegacyMagnet" (the old Coin Magnet level: Home Level, radius and
# pile until the next Prestige, which drops the key like TycoonCatalog.LegacyMagnetLevel does once the star moved on).
def home_level(st):
    return (sum(min(max(int(v), 0), STATIONS[k].max) for k, v in st.items() if k in STATIONS)
            + min(DECOR_CREDIT_MAX, st.get("DecorCredit", 0)) + st.get("LegacyMagnet", 0))


def food(st):
    if st.get("Garden", 0) < 1:
        return 0
    total = GRASS_FOOD
    for sid in PLANTS:
        lv = st.get(sid, 0)
        if lv:
            total += STATIONS[sid].food[lv - 1]
    return total


def lucky_chance(st):
    g = st.get("Garden", 0)
    return GARDEN_LUCKY[g - 1] if g else 0.0


def lucky_ev(st):
    return 1 + (LUCKY_MULT - 1) * lucky_chance(st)


def max_evolution(rarity_index):
    return 2 if EVOLVE_TWICE[rarity_index] else 1


def power(p):
    """TycoonCatalog.PetPower: RarityScale x PetCatalog.LevelFactor(level, stage) x tier x RoleMult, where
    LevelFactor = 1 + 0.1 x (level - 1) x EvolutionBonus[stage] (an evolution multiplies the LEVEL BONUS)."""
    evo = min(p["evo"], max_evolution(p["r"]))
    eb = EVOLUTION_BONUS[evo - 1] if evo >= 1 else 1.0
    level = max(1, min(p["level"], PET_XP[0]))
    return (RARITY_SCALE[p["r"]] * (1 + 0.1 * (level - 1) * eb) * p["tier"] * (ROLE_MULT[0] if p["econ"] else ROLE_MULT[1]))


def slots(stars, legacy=0, garden_level=1):
    """TycoonCatalog.GardenSlots (0 without a Garden)."""
    if garden_level < 1:
        return 0
    return min(GARDEN_MAX, max(GARDEN_BASE + GARDEN_PER_STAR * stars, legacy or 0))


def garden(pets, stars, legacy=0):
    """The kid fills the open places with the best pets (any role)."""
    return sorted(pets, key=lambda p: -power(p))[:slots(stars, legacy)]


def income(st, pets, stars, legacy=0):
    """TycoonCatalog.IncomePerSecond: Food / MealSeconds x sum(PetPower of the open places) x LuckyEV x 1.25 ^ stars."""
    return (food(st) / MEAL_SECONDS * sum(power(p) for p in garden(pets, stars, legacy)) * lucky_ev(st)
            * PRESTIGE_MULTIPLIER ** stars)


def pile_seconds(st):
    """TycoonCatalog.PileSeconds: max(Garden PileSeconds, LegacyMagnet pile) + Vault."""
    c, v, m = st.get("Garden", 0), st.get("Vault", 0), st.get("LegacyMagnet", 0)
    s = GARDEN_PILE_SECONDS[c - 1] if c else BASE_PILE_SECONDS
    if m:
        s = max(s, LEGACY_MAGNET_PILE_SECONDS[m - 1])
    return s + (VAULT_PILE_SECONDS[v - 1] if v else 0)


def scoop_radius(st):
    """TycoonCatalog.ScoopRadius: max(Garden Radius, LegacyMagnet radius), BaseRadius without a Garden."""
    c, m = st.get("Garden", 0), st.get("LegacyMagnet", 0)
    r = GARDEN_RADIUS[c - 1] if c else BASE_RADIUS
    return max(r, LEGACY_MAGNET_RADIUS[m - 1]) if m else r


def star_factor(stars, legacy_prices=False):
    """TycoonCatalog.StarPriceMultiplier: (1 + step) ^ stars, 1 while LegacyPrices."""
    if legacy_prices:
        return 1.0
    return (1 + PRESTIGE_PRICE_STEP) ** stars


def price_of(sid, lvl, stars, legacy_prices=False):
    """TycoonCatalog.PriceAt: floor(base price x star factor)."""
    return int(math.floor(STATIONS[sid].price[lvl - 1] * star_factor(stars, legacy_prices) + 1e-9))


def gem_reward(stars):
    first, step, floor_ = PRESTIGE_GEMS
    return max(floor_, first - step * (max(1, stars) - 1))


def stations_after_prestige(st):
    out = {k: v for k, v in st.items() if k in STATIONS and STATIONS[k].keep and v > 0}
    if st.get("DecorCredit", 0) > 0:
        out["DecorCredit"] = st["DecorCredit"]  # kept through every Prestige; the legacy magnet is not
    for sid in STATION_ORDER:
        s = STATIONS[sid]
        if s.reset and not s.keep:
            out[sid] = min(s.reset, s.max)
    return out


def offline_earnings(st, seconds, inc):
    v = st.get("Vault", 0)
    if v < 1 or seconds < OFFLINE_MIN_SECONDS:
        return 0
    return math.floor(inc * min(seconds, VAULT_OFFLINE_HOURS[v - 1] * 3600) * VAULT_OFFLINE_PERCENT[v - 1])


def pads(st, stars, legacy_prices=False):
    """[(id, nextLevel, price, lockReason|None)] exactly like TycoonCatalog.AvailablePads (without the prestige pad)."""
    hl = home_level(st)
    tier = tier_of(st)
    out = []
    for sid in STATION_ORDER:
        s = STATIONS[sid]
        lv = st.get(sid, 0)
        if lv >= s.max:
            continue
        if any(k in STATIONS and k != "House" and st.get(k, 0) < v for k, v in s.req.items()):
            continue
        nxt = lv + 1
        lock = None
        if s.soon:
            lock = "Coming soon"
        elif s.req.get("Prestige", 0) > stars:
            lock = "Unlocks at Prestige %d" % s.req["Prestige"]
        elif "House" in s.req and TIERS.index(s.req["House"]) + 1 > tier:
            lock = "Needs the " + TIER_NAMES[TIERS.index(s.req["House"])]
        elif sid == "House" and HOUSE_HOME_LEVEL[nxt - 1] > hl:
            lock = "Reach Home Level %d" % HOUSE_HOME_LEVEL[nxt - 1]
        elif nxt > s.caps[tier - 1]:
            lock = "Needs the " + next(TIER_NAMES[i] for i in range(4) if s.caps[i] >= nxt)
        out.append((sid, nxt, price_of(sid, nxt, stars, legacy_prices), lock))
    return out


def can_prestige(st):
    return tier_of(st) >= 4 and st.get("House", 0) >= 4 and home_level(st) >= PRESTIGE_HOME_LEVEL


# ------------------------------------------------------------------------------------------------
# pets
# ------------------------------------------------------------------------------------------------
def new_pet(rarity_index, econ):
    return {"r": rarity_index, "econ": econ, "level": 1, "xp": 0, "tier": 1.0, "evo": 0}


def top_egg(roulette):
    """The rarity index of a machine's top egg: the rarest row of its odds (Cloud Epic, Storm Legendary, Sky Mythic,
    Celestial Secret)."""
    weights = globals()["ODDS_" + roulette]
    return max(i for i, w in enumerate(weights) if w > 0)


def roll(rng, roulette, mode, pity=None):
    """One spin. pity = None (the knob is off: today's roll), or the luck meters {machine: spins since its last top
    egg} of --pity [I13]: a spin that does not give the machine's top egg adds one; at PITY_AT - 1 the next spin gives it
    for sure ("sure": True on the pet); any top egg of that machine, natural or sure, starts its count again. The sure
    pull still draws its random numbers, so a run with the meter differs from one without only from that pull on.
    The pet's "n" is its number among the rollable pets of its rarity (the draw that already decided Economy / Combat)."""
    weights = globals()["ODDS_" + roulette]
    r = rng.random() * sum(weights)
    ri = 0
    for i, w in enumerate(weights):
        r -= w
        if r < 0:
            ri = i
            break
    sure = False
    if pity is not None:
        top = top_egg(roulette)
        if ri != top and pity.get(roulette, 0) >= PITY_AT[roulette] - 1:
            ri = top
            sure = True
        pity[roulette] = 0 if ri == top else pity.get(roulette, 0) + 1
    n = rng.randrange(PET_ROLLABLE[ri])
    econ = n < PET_ECON_ROLLABLE[ri] and mode != "combat"
    p = new_pet(ri, econ)
    p["n"] = n
    if sure:
        p["sure"] = True
    return p


def index_perk(sets):
    """[I14] the Cash factor of `sets` claimed Index sets: 1 + Perk.Cash a set, never over 1 + Perk.Max (x1.07)."""
    return 1 + min(INDEX_PERK[1], INDEX_PERK[0] * max(0, int(sets)))


class IndexBook:
    """[I14] --index: the pets one player has discovered and the sets they have claimed. A set is claimed the moment its
    last pet is discovered (the sim's player claims at once) and pays its prize once; `held` sets (Common first) were
    claimed before minute 0: the perk counts them, their prize is not paid again."""

    def __init__(self, held=0):
        self.seen = [set() for _ in INDEX_SET_SIZE]
        self.done = [i < held for i in range(len(INDEX_SET_SIZE))]
        self.claimed = max(0, int(held))  # kept as given: junk above 7 must still stop at the cap (index_perk)

    def discover(self, rarity_index, n):
        """A pet was rolled: the Tokens paid now (the set's prize when this pet completes it, else 0)."""
        self.seen[rarity_index].add(n)
        if self.done[rarity_index] or len(self.seen[rarity_index]) < INDEX_SET_SIZE[rarity_index]:
            return 0
        self.done[rarity_index] = True
        self.claimed += 1
        return INDEX_PRIZES[rarity_index]

    def perk(self):
        return index_perk(self.claimed)


class Knobs:
    """The wave-2 knobs of one simulate() call: the luck meters, the Index book, the wallet of knob Tokens and the minute
    clock that pays the obby flags, the day's tasks and the doubled battle Tokens."""

    def __init__(self, seed, pity, index, obby, tasks, double, battle_tokens, day_minutes, chain=None, chain_minutes=None):
        self.pity = {} if pity else None
        self.book = IndexBook(index) if (index is not None and index is not False) else None
        self.perk = self.book.perk() if self.book else 1.0
        # the wallet counts in fractions (review round 2): a float wallet rounded each minute's Tokens and lost a spin, e.g.
        # 49.999999995 after a day's 50 at 200 battle Tokens an hour (3.333... a minute), so the spin waited a day
        self.wallet = Fraction(0)
        self.obby = sorted(obby, key=lambda e: e[0]) if obby else []
        self.obby_i = 0
        self.obby_done = set()
        self.tasks = None if (tasks is None or tasks is False or tasks == 0) else tasks
        self.tasks_rng = random.Random("sky tasks of player %d" % seed)  # its own stream: the pets' luck does not move
        self.day = max(1, int(day_minutes))
        self.met_s = int(round(double * 3600)) if (double > 0 and battle_tokens > 0) else 0
        self.rate = float(battle_tokens)  # the record's rate (Result.double_days, as printed)
        self.rate_q = exact_tokens(battle_tokens) if self.met_s else Fraction(0)  # the wallet's: the rate as given
        self.met_paid = []  # by play day: the seconds of its window already paid into the wallet
        self.minute = 0  # the next play minute the clock has not paid yet
        # [hc-small2] --obby-chain: the loop of one win, the chain's seconds at the end of each play day, the wins paid
        self.chain = obby_loop(*chain) if chain else None
        self.chain_s = int(round(60 * (OBBY_CHAIN_MINUTES if chain_minutes is None else chain_minutes))) if chain else 0
        self.chain_wins = 0
        self.chain_q = Fraction(0)
        self.timed = bool(self.obby) or self.tasks is not None or self.met_s > 0 or self.chain is not None

    def earned(self, res):
        return res.index_tokens + res.obby_tokens + res.task_tokens + res.double_tokens + res.chain_tokens

    def chain_due(self, t):
        """[hc-small2] obby wins finished by second t: each play day's chain starts chain_s before the day's end"""
        day_s = self.day * 60
        per = int(self.chain_s // self.chain["loop_s"])
        days, into = divmod(t, day_s)
        return days * per + int(min(max(0, into - (day_s - self.chain_s)), self.chain_s) // self.chain["loop_s"])

    def chain_pay(self, done, due):
        """[hc-obbypay] the Tokens (exact) of the chain's wins done + 1 .. due: [hc-obbypay2] each day's first win came
        from the pad, each later one by the case (note: "Play again")"""
        per = int(self.chain_s // self.chain["loop_s"])
        return sum((self.chain["tokens_again_q" if k % per else "tokens_win_q"] for k in range(done, due)), Fraction(0))

    def chain_away(self, t):
        """[hc-small2] the second the kid is back in the yard when t is inside a chain, else None"""
        day_s = self.day * 60
        into = t % day_s
        return t - into + day_s if into >= day_s - self.chain_s else None


def exact_tokens(x):
    """A Token amount as an exact fraction for the knob wallet: the decimal a flag or a constant gives (135, 75, 72.5)."""
    return Fraction(str(x))


def hatch(rng, roulette, mode, pets, minute, knobs, res):
    """One spin of the sim's player at `minute`: the pet (by the mode's rule), its Index discovery (the set's prize into
    the wallet, the perk up) and every Cloud spin the wallet can pay. True when the pets changed."""
    changed = False
    queue = [roulette]
    while queue:
        machine = queue.pop()
        if mode in ("random", "combat"):
            p = roll(rng, machine, mode, knobs.pity)
            p["m"] = minute
            pets.append(p)
            changed = True
            if "sure" in p:
                res.pity_sure[machine] += 1
            if knobs.book is not None:
                prize = knobs.book.discover(p["r"], p["n"])
                if prize:
                    res.index_sets.append((minute, p["r"], prize))
                    res.index_tokens += prize
                    if res.index_tokens > sum(INDEX_PRIZES):  # each set pays once; past that the prize spins would feed
                        # each other without end (and fill the PC's memory), so a broken rule stops the run instead
                        raise RuntimeError("--index paid %s Tokens, more than its seven prizes (%s): a set was paid twice" % (
                            money(res.index_tokens), money(sum(INDEX_PRIZES))))
                    knobs.wallet += prize
                    knobs.perk = knobs.book.perk()
        elif mode == "one" and not pets:
            pets.append(new_pet(0, False))
            changed = True
        while knobs.wallet >= KNOB_SPIN_TOKENS:
            knobs.wallet -= KNOB_SPIN_TOKENS
            res.knob_spins += 1
            queue.append(KNOB_SPIN)
    return changed


def knob_minute(rng, mode, pets, knobs, res):
    """Pay play minute knobs.minute (each minute once, in order, also when a purchase jumped the clock over its first
    second): the obby flags due [I15], the day's tasks [I5], the doubled battle Tokens of the seconds met [I4]; then the
    wallet's Cloud spins. True when the pets changed."""
    m = knobs.minute
    knobs.minute += 1
    got = 0  # this minute's Tokens for the wallet, exact: whole obby / task Tokens, the doubled share in fractions
    while knobs.obby_i < len(knobs.obby) and knobs.obby[knobs.obby_i][0] <= m:
        _, level, flag = knobs.obby[knobs.obby_i]
        knobs.obby_i += 1
        if (level, flag) not in knobs.obby_done:  # once per account: a second clear pays nothing
            knobs.obby_done.add((level, flag))
            tokens = OBBY_PRIZES[flag][OBBY_LEVELS.index(level)]
            res.obby_paid.append((m, level, flag, tokens))
            res.obby_tokens += tokens
            got += tokens
    day, into = divmod(m, knobs.day)
    if knobs.tasks is not None and into == max(0, knobs.day - TASKS_CLAIM_BEFORE_END_MIN):
        if knobs.tasks == "approved":  # the day's three of the five: one draw a day, so never a fourth
            ids = tuple(sorted(knobs.tasks_rng.sample(range(len(TASK_PRIZES)), TASKS_A_DAY)))
            tokens = sum(TASK_PRIZES[i] for i in ids)
        else:
            ids, tokens = (), knobs.tasks
        res.task_days.append((day, ids, tokens))
        res.task_tokens += tokens
        got += exact_tokens(tokens)
    if knobs.met_s:
        met = max(0, min(knobs.met_s, into * 60 + 60))  # seconds of this day inside a window up to this minute's end
        while len(res.double_days) <= day:
            res.double_days.append(0.0)
            knobs.met_paid.append(0)
        if met > knobs.met_paid[day]:  # PER_HOUR Tokens for each hour met: the new seconds, in fractions
            got += knobs.rate_q * (met - knobs.met_paid[day]) / 3600
            knobs.met_paid[day] = met
            total = knobs.rate * met / 3600.0  # the record: the day's doubled share so far
            res.double_tokens += total - res.double_days[day]
            res.double_days[day] = total
    if knobs.chain is not None:  # [hc-small2] the obby wins finished by this minute's end, each one's haul
        due = knobs.chain_due(m * 60 + 60)
        if due > knobs.chain_wins:
            q = knobs.chain_pay(knobs.chain_wins, due)
            knobs.chain_wins = due
            knobs.chain_q += q
            res.chain_wins = due
            res.chain_tokens = float(knobs.chain_q)
            got += q
    if got <= 0:
        return False
    knobs.wallet += got
    changed = False
    while knobs.wallet >= KNOB_SPIN_TOKENS:
        knobs.wallet -= KNOB_SPIN_TOKENS
        res.knob_spins += 1
        changed = hatch(rng, KNOB_SPIN, mode, pets, m, knobs, res) or changed
    return changed


# ------------------------------------------------------------------------------------------------
# the simulation
# ------------------------------------------------------------------------------------------------
class Result:
    def __init__(self):
        self.log = []  # (t, text, price, income, homeLevel, run)
        self.ms = {}  # milestone -> seconds (since the run start for house tiers / runs, absolute for P<n>)
        self.gaps = []  # (gap seconds, t, id, level, run, t_in_run)
        self.dead = (0, 0)  # longest stretch with nothing affordable: (seconds, t)
        self.feed_cash = 0  # berries spent at the Food Machine (Phase 5: no Cash)
        self.feeds = 0
        self.dungeon_cash = 0
        self.dungeon_runs = 0
        self.garden_cash = 0
        self.daily_cash = 0  # [store] --daily: the Cash of the streak cell and the Cash play tiers
        self.daily_tokens = 0  # recorded, never spent
        self.daily_gems = 0
        self.daily_berries = 0  # berries the Basket tier added
        self.grant_cash = 0  # [store] --grant
        self.grant_tokens = 0
        # [held-calls 2.6] the wave-2 knobs (all empty while they are off)
        self.pity_sure = {"Cloud": 0, "Storm": 0, "Sky": 0, "Celestial": 0}  # --pity: sure top eggs by machine
        self.index_sets = []  # --index: (minute, rarity index, Tokens) for each set claimed in the run
        self.index_tokens = 0
        self.index_claimed = 0  # sets claimed at the end (the ones held from minute 0 included)
        self.obby_paid = []  # --obby-once: (minute, level, flag, Tokens)
        self.obby_tokens = 0
        self.task_days = []  # --tasks: (day, the three task numbers, Tokens)
        self.task_tokens = 0
        self.double_days = []  # --double: the doubled battle Tokens by play day
        self.double_tokens = 0
        self.cash_factor = []  # (second, the Cash factor that scoop paid) at each scoop whose factor changed: --cash-mult
                               # x the Index perk [I14] (the first scoop included)
        self.knob_spins = 0  # Cloud spins the knob Tokens bought
        self.chain_wins = 0  # [hc-small2] --obby-chain: obby wins
        self.chain_tokens = 0  # ...and their Tokens (into the knob wallet)
        self.wallet = 0.0  # knob Tokens left at the end (under one spin)
        self.at_p1 = None  # at the first prestige: (sets claimed, knob Tokens earned, knob spins)
        self.evolve_t = None
        self.evolve2_t = None
        self.inc_at = {}  # minute -> income (first run)
        self.levels_at = {}  # every 30 min of the first run: the top-3 pet levels
        self.pile_ratio_min = math.inf  # smallest pile / scoop gap
        self.gems = 0
        self.pets = []
        self.stars = 0
        self.total_t = 0
        self.final_stations = {}


def pick_feed_pet(g):
    """The pet the kid feeds next: one that can evolve soon first, then the strongest."""
    def key(p):
        first = p["evo"] == 0 and p["level"] >= 10
        second = p["level"] >= EVOLUTION_LEVELS[0] and max_evolution(p["r"]) >= 2 and p["evo"] == 1
        return (first, second, power(p))
    return max(g, key=key)


def grow(p, xp, t, res):
    """Add XP (level-ups along XpToNext up to the cap); the kid presses EVOLVE as soon as it is offered."""
    cap = LEVEL_CAPS[p["r"]]
    p["xp"] += xp
    while p["level"] < cap and p["xp"] >= xp_to_next(p["level"]):
        p["xp"] -= xp_to_next(p["level"])
        p["level"] += 1
        if p["level"] >= EVOLUTION_LEVELS[0] and p["evo"] == 0:
            p["evo"] = 1
            if res.evolve_t is None:
                res.evolve_t = t
        if p["level"] >= EVOLUTION_LEVELS[1] and p["evo"] == 1 and max_evolution(p["r"]) >= 2:
            p["evo"] = 2
            if res.evolve2_t is None:
                res.evolve2_t = t
    if p["level"] >= cap:
        p["xp"] = 0


def dungeon_floor(stars):
    return min(10, 1 + stars)


def dungeon_cash(inc, stars):
    """the Cash of one dungeon run (all rooms + the expected boss chest) for a garden income of `inc` per second."""
    f = dungeon_floor(stars)
    rooms = sum(max(DUNGEON_FLOOR_CASH[0] + DUNGEON_FLOOR_CASH[1] * f, inc * s) for s in DUNGEON_ROOM_SECONDS)
    return rooms + DUNGEON_CHEST[0] * DUNGEON_CHEST[1] * inc


def simulate(seed=1, runs=3, mode="random", max_minutes=900, ring=None, feed_share=None, dungeon=None, cash_mult=None, xp_mult=None,
             daily=None, vip=None, grant=None, pity=None, index=None, obby=None, tasks=None, double=None, battle_tokens=None,
             day_minutes=None, obby_chain=None, obby_minutes=None):
    ring = RING_BONUS if ring is None else ring
    dungeon = DUNGEON_RUNS if dungeon is None else dungeon
    cash_mult = CASH_MULT if cash_mult is None else cash_mult
    xp_mult = XP_MULT if xp_mult is None else xp_mult
    daily = DAILY if daily is None else daily
    vip = VIP if vip is None else vip
    grant = GRANT if grant is None else grant
    # [held-calls 2.6] the wave-2 knobs: None = the module constant (main() sets it from the flag), like the store knobs
    knobs = Knobs(seed, PITY if pity is None else pity, INDEX if index is None else index, OBBY_ONCE if obby is None else obby,
                  TASKS if tasks is None else tasks, DOUBLE_HOURS if double is None else double,
                  BATTLE_TOKENS if battle_tokens is None else battle_tokens, DAY_MINUTES if day_minutes is None else day_minutes,
                  OBBY_CHAIN if obby_chain is None else obby_chain, obby_minutes)
    base_cash_mult = cash_mult
    cash_mult = base_cash_mult * knobs.perk  # [I14] the Index perk is one more factor of the Cash multiplier (x1.0 when off)
    rolls = ROLLS
    if grant:  # a grant's Tokens are Cloud spins at its minute, in a COPY of the schedule (sorted: the roll loop walks it in order)
        rolls = sorted(ROLLS + [(minute, "Cloud") for _, minute, tokens in grant for _ in range(int(tokens // GRANT_SPIN_TOKENS))],
                       key=lambda r: r[0])
    dungeon_every = int(round(60 / dungeon)) if dungeon > 0 else 0
    feed_share = FEED_INCOME_SHARE if feed_share is None else feed_share
    rng = random.Random(seed)
    res = Result()
    t = stars = run = run_start = last_buy = roll_i = 0
    st, pets = {}, []
    cash = lawn = feed_budget = 0.0
    berries = 0.0
    next_scoop = 3  # the player walks from the gate to the first pad
    last_scoop = 0
    pending_dungeon = None
    dead_start = None
    cache_key = None
    cheapest = math.inf
    inc = 0.0
    dirty = True
    while t < max_minutes * 60 and run < runs:
        while roll_i < len(rolls) and rolls[roll_i][0] * 60 <= t:
            if hatch(rng, rolls[roll_i][1], mode, pets, t // 60, knobs, res):
                dirty = True
            roll_i += 1
        while knobs.timed and knobs.minute * 60 <= t:
            if knob_minute(rng, mode, pets, knobs, res):
                dirty = True
        if knobs.book is not None:
            cash_mult = base_cash_mult * knobs.perk  # a set claimed just now pays its +1% from the next credit on
        if dirty:
            inc = income(st, pets, stars)
            dirty = False
        if run == 0 and t % 60 == 0:
            res.inc_at[t // 60] = inc
            if t % 1800 == 0:
                res.levels_at[t // 60] = sorted([p["level"] for p in pets], reverse=True)[:3]
        lawn = min(lawn + inc, inc * pile_seconds(st)) if inc > 0 else lawn  # a full lawn: the pets nap
        res.garden_cash += inc
        if t >= BATTLE_START_MINUTES * 60:
            cash += inc * ring * cash_mult
        if (dungeon_every and t >= BATTLE_START_MINUTES * 60 and t % dungeon_every == 0 and st.get("Garden", 0)):
            away = int(60 * (DUNGEON_RUN_MINUTES[0] + DUNGEON_RUN_MINUTES[1] * (dungeon_floor(stars) - 1)))
            next_scoop = max(next_scoop, t + away)
            pending_dungeon = (t + away, dungeon_cash(inc, stars), run)  # paid room by room: on the way back
            res.dungeon_runs += 1
        if knobs.chain is not None:  # [hc-small2] in the obby chain: away from the yard until it ends
            back = knobs.chain_away(t)
            if back is not None:
                next_scoop = max(next_scoop, back)
        if pending_dungeon and t >= pending_dungeon[0]:
            if pending_dungeon[2] == run:  # a prestige meanwhile resets Cash: nothing carried over
                cash += pending_dungeon[1] * cash_mult
                res.dungeon_cash += pending_dungeon[1]
            pending_dungeon = None
        # [store] the free gifts on the sim clock: the daily ladders (--daily) and the one-time grants (--grant); Tokens,
        # Gems and Berries are recorded, never spent (the sim buys pads with Cash only)
        if (daily or grant) and t % 60 == 0:
            minute = t // 60
            if daily:
                if minute == DAILY_UNLOCK_MIN:  # the streak cell unlocks after UnlockSeconds of play (gui-redo 5.3)
                    g = max(DAILY_STREAK[1], inc * DAILY_STREAK[0]) * (2 if vip else 1)
                    cash += g
                    res.daily_cash += g
                tier = DAILY_TIERS.get(minute)
                if tier:
                    if tier[0] == "Cash":
                        g = max(tier[2], inc * tier[1])
                        cash += g
                        res.daily_cash += g
                    elif tier[0] == "Tokens":
                        res.daily_tokens += tier[1]
                    elif tier[0] == "Gems":
                        res.daily_gems += tier[1]
                    else:
                        res.daily_berries += max(0.0, basket_cap(inc) - berries)
                        berries = max(berries, float(basket_cap(inc)))
            for g_cash, g_minute, g_tokens in grant:
                if g_minute == minute:
                    cash += g_cash
                    res.grant_cash += g_cash
                    res.grant_tokens += g_tokens
        feed_budget += inc * feed_share
        t += 1
        key = (tuple(sorted(st.items())), stars)
        if key != cache_key:
            cache_key = key
            cheapest = min([p[2] for p in pads(st, stars) if p[3] is None] or [math.inf])
        if cheapest < math.inf and cheapest > cash + lawn * cash_mult:  # what the next scoop really pays (the x2 Cash pass doubles it)
            if dead_start is None:
                dead_start = t
        elif dead_start is not None:
            if t - dead_start > res.dead[0]:
                res.dead = (t - dead_start, t)
            dead_start = None
        if t < next_scoop:
            continue
        res.pile_ratio_min = min(res.pile_ratio_min, pile_seconds(st) / SCOOP_EVERY)
        since = t - last_scoop
        last_scoop = t
        next_scoop = t + SCOOP_EVERY
        cash += lawn * cash_mult  # the x2 Cash pass pays at the scoop (the lawn, the piles and the berries stay base)
        if not res.cash_factor or res.cash_factor[-1][1] != cash_mult:
            res.cash_factor.append((t, cash_mult))
        lawn = 0
        kl = st.get("Kitchen", 0)
        # --- feeding: berries from the Berry Farm (no Cash); the kid feeds whenever it scoops ---
        cap = basket_cap(inc)
        if berries < cap:  # a cap that dropped below the berries removes none
            berries = min(cap, berries + inc * BERRY[0] * since)
        if kl:
            guard = 0
            while guard < 60:
                guard += 1
                g = [p for p in garden(pets, stars) if p["level"] < LEVEL_CAPS[p["r"]]]
                if not g:
                    break
                bp = pick_feed_pet(g)
                cost = feed_berries(bp["r"], bp["level"])
                if cost > berries:
                    break
                berries -= cost
                res.feeds += 1
                res.feed_cash += cost
                grow(bp, feed_xp(bp["level"], kl) * xp_mult, t, res)
                dirty = True
        # --- buying ---
        while True:
            hl = home_level(st)
            if can_prestige(st):
                stars += 1
                run += 1
                if stars == 1:
                    res.at_p1 = (knobs.book.claimed if knobs.book else 0, knobs.earned(res), res.knob_spins)
                res.gems += gem_reward(stars)
                res.ms["P%d" % stars] = t
                res.ms["run%d" % stars] = t - run_start
                res.log.append((t, "PRESTIGE -> %d stars (run %s, Home Level %d)" % (stars, fmt(t - run_start), hl), 0, inc, hl, run - 1))
                run_start = t
                st = stations_after_prestige(st)
                cash = lawn = 0
                feed_budget = 0
                last_buy = t
                dirty = True
                inc = income(st, pets, stars)
                break
            open_pads = [p for p in pads(st, stars) if p[3] is None]
            cur = max(income(st, pets, stars), 0.5)
            best, best_score = None, -1.0
            if open_pads:
                reach = [p for p in open_pads if p[2] - cash <= PATIENCE * cur] or [min(open_pads, key=lambda p: p[2])]
                push = HOUSE_HOME_LEVEL[min(st.get("House", 0), 3)] > hl if st.get("House", 0) < 4 else hl < PRESTIGE_HOME_LEVEL
                for sid, lvl, price, _ in reach:
                    st2 = dict(st)
                    st2[sid] = lvl
                    gain = income(st2, pets, stars) - cur
                    kind = STATIONS[sid].kind
                    if kind == "House":
                        value = cur * HOUSE_WEIGHT
                    elif gain > 1e-9:
                        value = gain
                    elif kind == "FoodMachine" and lvl == 1:
                        value = cur * FOOD_MACHINE_WEIGHT
                    else:
                        value = cur * CHORE_WEIGHT
                    if push:
                        value += cur * HL_PUSH
                    score = value / max(price, 1)
                    if score > best_score:
                        best, best_score = (sid, lvl, price), score
            if best and best[2] > cash:
                fillers = [p for p in open_pads if p[2] <= best[2] * FILLER and p[2] <= cash]
                if fillers:
                    f = min(fillers, key=lambda p: p[2])
                    best = (f[0], f[1], f[2])
            if not best or best[2] > cash:
                break
            sid, lvl, price = best
            cash -= price
            st[sid] = lvl
            t += BUY_OVERHEAD
            dirty = True
            res.gaps.append((t - last_buy, t, sid, lvl, run, t - run_start))
            last_buy = t
            res.log.append((t, "%s L%d" % (NAMES.get(sid, sid), lvl), price, income(st, pets, stars), home_level(st), run))
            if sid == "House":
                res.ms["%s%d" % (TIERS[lvl - 1], run)] = t - run_start
            if "first_paid" not in res.ms and price > 0:
                res.ms["first_paid"] = t
    res.pets = pets
    res.stars = stars
    res.total_t = t
    res.index_claimed = knobs.book.claimed if knobs.book else 0
    res.wallet = float(knobs.wallet)
    res.final_stations = st
    return res


# ------------------------------------------------------------------------------------------------
# reporting
# ------------------------------------------------------------------------------------------------
def fmt(seconds):
    s = int(round(seconds))
    if s >= 3600:
        return "%d:%02d:%02d" % (s // 3600, (s % 3600) // 60, s % 60)
    return "%d:%02d" % (s // 60, s % 60)


def money(n):
    return "{:,}".format(int(n))


def pct(values, q):
    v = sorted(values)
    if not v:
        return float("nan")
    return v[min(len(v) - 1, max(0, int(round(q * (len(v) - 1)))))]


def pet_text(p):
    return "%s%s L%d%s" % (RARITIES[p["r"]][:3], "E" if p["econ"] else "C", p["level"], "*" * p["evo"])


def print_timeline(res):
    run = -1
    for (t, text, price, inc, hl, r) in res.log:
        if r != run:
            run = r
            print("\n  -- run %d --" % (run + 1))
        print("  %9s  %-46s %12s   %10.1f Cash/s   Home Level %d" % (fmt(t), text, money(price) if price else "", inc, hl))


def offline_table():
    rows = []
    for v in range(1, len(VAULT_OFFLINE_HOURS) + 1):
        st = {"Vault": v}
        cells = []
        for hours in (1, 4, 12):
            got = offline_earnings(st, hours * 3600, 1.0)  # in seconds of income at 1 Cash/s
            cells.append("%3d min" % round(got / 60))
        rows.append("    Vault L%d (%2d%% for up to %dh): away 1h -> %s, 4h -> %s, 12h -> %s of active income"
                    % (v, VAULT_OFFLINE_PERCENT[v - 1] * 100, VAULT_OFFLINE_HOURS[v - 1], cells[0], cells[1], cells[2]))
    return rows


def xp_road_lines():
    """What the Food Machine charges to raise a pet (machine Lv1 / Lv5) and how much XP the roads take."""
    lines = []
    for target in (EVOLUTION_LEVELS[0], EVOLUTION_LEVELS[1], PET_XP[0]):
        xp = sum(xp_to_next(l) for l in range(1, target))
        cash = {}
        for kl in (1, len(FEED_SHARE)):
            total, lv, have = 0, 1, 0
            while lv < target:
                total += feed_berries(0, lv)
                have += feed_xp(lv, kl)
                while lv < target and have >= xp_to_next(lv):
                    have -= xp_to_next(lv)
                    lv += 1
            cash[kl] = total
        lines.append("    L1 -> %d: %s XP; a Common eats %s berries at a Lv1 Food Machine, %s at Lv5 (Legendary x%.1f)"
                     % (target, money(xp), money(cash[1]), money(cash[len(FEED_SHARE)]), RARITY_SCALE[4]))
    return lines


def knobs_on():
    return bool(PITY or INDEX is not None or OBBY_ONCE or TASKS is not None or (DOUBLE_HOURS > 0 and BATTLE_TOKENS > 0)
                or OBBY_CHAIN)


def index_held():
    """[I14] the Cash factor of the Index sets --index N holds from minute 0 (1 when the knob is off or N is 0)."""
    return index_perk(INDEX) if INDEX is not None else 1.0


def knob_settings():
    parts = []
    if PITY:
        parts.append("pity at %s spins" % " / ".join(str(PITY_AT[m]) for m in ("Cloud", "Storm", "Sky", "Celestial")))
    if INDEX is not None:
        parts.append("Index prizes %s and +%g%% Cash a set (cap +%g%%), %d set(s) held from minute 0" % (
            " / ".join(money(x) for x in INDEX_PRIZES), INDEX_PERK[0] * 100, INDEX_PERK[1] * 100, INDEX))
    if OBBY_ONCE:
        parts.append("obby one-time Tokens at minutes %s" % ", ".join(str(m) for m in sorted(set(e[0] for e in OBBY_ONCE))))
    if TASKS is not None:
        parts.append(("the day's three tasks (%d-%d Tokens)" % (sum(sorted(TASK_PRIZES)[:TASKS_A_DAY]), sum(sorted(TASK_PRIZES)[-TASKS_A_DAY:]))
                      if TASKS == "approved" else "tasks %g Tokens" % TASKS) + " a %d-minute play day" % DAY_MINUTES)
    if DOUBLE_HOURS > 0 and BATTLE_TOKENS > 0:
        parts.append("Double Rewards %g h of a %d-minute play day at %g battle Tokens an hour (%g a day)" % (
            DOUBLE_HOURS, DAY_MINUTES, BATTLE_TOKENS, DOUBLE_HOURS * BATTLE_TOKENS))
    if OBBY_CHAIN:
        loop = obby_loop(*OBBY_CHAIN)
        parts.append("obby chain %s (%s%s), %g min of each %d-minute play day (a win every %.1f s: %.1f run + %.1f wait, %.2f Tokens%s)" % (
            OBBY_CHAIN[0], OBBY_CASE_NAMES[OBBY_CHAIN[1]], (", %s pace" % OBBY_CHAIN[2]) if len(OBBY_CHAIN) > 2 else "",
            OBBY_CHAIN_MINUTES, DAY_MINUTES, loop["loop_s"], loop["run_s"], loop["wait_s"], loop["tokens_win"],
            ", %.2f after Play again" % loop["tokens_again_q"] if OBBY_CHAIN[1] == "note" else ""))
    return "; ".join(parts)


def run_report(args):
    failures = []

    def check(ok, text):
        print("  [%s] %s" % ("ok" if ok else "MISSED", text))
        if not ok:
            failures.append(text)

    ring, share, dng = args.ring, args.feed, args.dungeon
    one = simulate(seed=args.seed, runs=args.runs, mode=args.mode, ring=ring, feed_share=share, dungeon=dng)
    if not args.quiet:
        print("Timeline of one %s player (seed %d), %d prestige run(s), ring bonus %.2f, dungeon runs %.2f / min, "
              "feeding with berries:" % (args.mode, args.seed, args.runs, ring, dng))
        print_timeline(one)
        print("\n  pets: " + ", ".join(pet_text(p) for p in one.pets))
        print("  feeds: %d (berries %s), first EVOLVE at %s, first 2nd evolution at %s" % (
            one.feeds, money(one.feed_cash), fmt(one.evolve_t) if one.evolve_t else "never",
            fmt(one.evolve2_t) if one.evolve2_t else "never"))
    if dng > 0:
        print("\nDungeon runs (one every %.0f min): +%.1f%% Cash on top of the garden for this player" % (
            1 / dng, 100.0 * one.dungeon_cash / max(1.0, one.garden_cash)))
    print("\nThis player: income/s by minute: " + ", ".join(
        "%d: %.0f" % (m, one.inc_at[m]) for m in (1, 5, 10, 20, 30, 60, 90, 120, 150) if m in one.inc_at))
    if DAILY or GRANT or CASH_MULT != 1 or XP_MULT != 1:
        print("  store knobs: cash x%.2g, feed XP x%.2g%s; daily gifts %s$%.0f Cash, %d Tokens, %d Gems, %.0f berries; grants $%.0f Cash, %d Tokens" % (
            CASH_MULT, XP_MULT, ", VIP" if VIP else "", "(off) " if not DAILY else "", one.daily_cash, one.daily_tokens, one.daily_gems,
            one.daily_berries, one.grant_cash, one.grant_tokens))
    if knobs_on():  # [held-calls 2.6] printed only with a wave-2 knob on
        print("  wave-2 knobs: %s" % knob_settings())
        print("    this player: sure top eggs %s; Index sets claimed %d (%s), perk x%.2f; Tokens: Index %s, obby %s, tasks %s over %d day(s), "
              "double %.0f; they bought %d Cloud spins (%.0f left)" % (
                  " / ".join(str(one.pity_sure[m]) for m in ("Cloud", "Storm", "Sky", "Celestial")), one.index_claimed,
                  ", ".join("%s at %d min" % (RARITIES[ri], m) for m, ri, _ in one.index_sets) or "none in the run",
                  index_perk(one.index_claimed), money(one.index_tokens), money(one.obby_tokens), money(one.task_tokens),
                  len(one.task_days), one.double_tokens, one.knob_spins, one.wallet))
        if OBBY_CHAIN:  # [hc-small2] report-only
            print("    this player: %d obby wins, %s Tokens, %d Cloud spins from the knob Tokens (report only, no target)" % (
                one.chain_wins, money(one.chain_tokens), one.knob_spins))
    print("  top-3 pet levels every 30 min of run 1: %s" % one.levels_at)

    # Monte Carlo over pet luck
    n = args.mc
    ms = {}
    em, ep, dead, evo, evo2, piles = [], [], [], [], [], []
    at_p1, sure_players, sets_end = [], 0, []
    for seed in range(1000, 1000 + n):
        r = simulate(seed=seed, runs=3, ring=ring, feed_share=share, dungeon=dng)
        if r.at_p1:
            at_p1.append(r.at_p1)
        sure_players += 1 if sum(r.pity_sure.values()) else 0
        sets_end.append(r.index_claimed)
        for k, v in r.ms.items():
            ms.setdefault(k, []).append(v)
        eg = [g[0] for g in r.gaps if g[4] == 0 and g[5] <= 1800]
        em.append(sum(eg) / len(eg) if eg else 1e9)
        ep.append(pct(eg, 0.9) if eg else 1e9)
        dead.append(r.dead[0])
        evo.append(r.evolve_t if r.evolve_t else 1e9)
        evo2.append(r.evolve2_t if r.evolve2_t else 1e9)
        piles.append(r.pile_ratio_min)
    print("\nMonte Carlo: %d typical players (roulette luck varies), 3 prestige runs each" % n)
    for key, label in [("first_paid", "first paid buy"), ("Cottage0", "Cottage"), ("Villa0", "Villa"), ("Manor0", "Manor"),
                       ("SkyCastle0", "Sky Castle"), ("run1", "1st prestige"), ("run2", "2nd run"), ("run3", "3rd run")]:
        v = ms.get(key, [])
        if v:
            print("  %-16s p10 %9s   median %9s   p90 %9s   (%d players)" % (label, fmt(pct(v, .1)), fmt(pct(v, .5)), fmt(pct(v, .9)), len(v)))
    never = lambda v: "never" if v >= 1e9 else fmt(v)
    print("  %-16s p10 %9s   median %9s   p90 %9s" % ("first EVOLVE", never(pct(evo, .1)), never(pct(evo, .5)), never(pct(evo, .9))))
    e2 = [x for x in evo2 if x < 1e9]
    print("  second evolution (Epic+, level 50) within 3 runs: %d of %d players%s" % (
        len(e2), n, (" (median %s)" % fmt(pct(e2, .5))) if e2 else ""))
    print("  early purchase gap (first 30 min): median player mean %.2f min, 90th pct gap %.2f min" % (pct(em, .5) / 60, pct(ep, .5) / 60))
    print("  longest stretch with nothing affordable: median %.1f min, worst %.1f min" % (pct(dead, .5) / 60, max(dead) / 60))
    if knobs_on() and at_p1:  # [held-calls 2.6]
        print("  wave-2 knobs by the first prestige (median player): Index sets claimed %d (most %d), knob Tokens %.0f (most %.0f), "
              "Cloud spins from them %d (most %d); after 3 runs: sets claimed %d (most %d), players with a sure top egg %d of %d" % (
                  pct([a[0] for a in at_p1], .5), max(a[0] for a in at_p1), pct([a[1] for a in at_p1], .5), max(a[1] for a in at_p1),
                  pct([a[2] for a in at_p1], .5), max(a[2] for a in at_p1), pct(sets_end, .5), max(sets_end), sure_players, n))

    combat = simulate(seed=1, runs=2, mode="combat", ring=ring, feed_share=share, dungeon=dng)
    onepet = simulate(seed=1, runs=1, mode="one", max_minutes=600, ring=ring, feed_share=share, dungeon=dng)
    long = simulate(seed=args.seed, runs=10, max_minutes=3000, ring=ring, feed_share=share, dungeon=dng)
    runs = [long.ms["run%d" % i] / 60 for i in range(1, 11) if "run%d" % i in long.ms]
    print("\nLater runs (seed %d): %s" % (args.seed, ", ".join("P%d %s" % (i + 1, fmt(x * 60)) for i, x in enumerate(runs))))
    gph = [gem_reward(i + 1) / (x / 60) for i, x in enumerate(runs)]
    print("  prestige Gems per hour by run: %s" % ", ".join("P%d %.0f" % (i + 1, g) for i, g in enumerate(gph)))
    total_h = sum(runs) / 60 if runs else 0
    if total_h:
        print("  Gems over %d runs: %d in %.1f h = %.0f per hour" % (len(runs), long.gems, total_h, long.gems / total_h))
    top = sorted(long.pets, key=lambda p: -p["level"])[:5]
    print("  after %d runs the best pets are %s; %d of %d pets above level %d" % (
        len(runs), ", ".join(pet_text(p) for p in top), sum(1 for p in long.pets if p["level"] > EVOLUTION_LEVELS[1]),
        len(long.pets), EVOLUTION_LEVELS[1]))
    print("  a Combat-pets-only player: 1st prestige %s, worst dead time %.1f min" % (
        fmt(combat.ms["run1"]) if "run1" in combat.ms else "never", combat.dead[0] / 60))
    print("  a one-Common-pet-forever player: prestige %s, worst dead time %.1f min" % (
        fmt(onepet.ms["run1"]) if "run1" in onepet.ms else "never in 10 h", onepet.dead[0] / 60))
    print("\nThe Food Machine roads (FeedBase %.1f; every pet grows to level %d):" % (FEED_BASE, PET_XP[0]))
    for line in xp_road_lines():
        print(line)
    print("\nOffline earnings (the Vault; 0 without one, nothing for absences under %d s; paid into the Welcome-back pile):" % OFFLINE_MIN_SECONDS)
    for row in offline_table():
        print(row)

    print("\nTargets:")
    # [store] the four targets a paid multiplier moves; the rest stay TARGETS. [held-calls 2.6] Index sets HELD FROM
    # MINUTE 0 (--index N) are a Cash multiplier from the start, so they move the same four like --cash-mult does (PLAN
    # 2.6: "a row with the perk on is judged on its own floor"); a set claimed on the way moves no target. x1.0 when off.
    TP = TARGETS_PAID(max(CASH_MULT * index_held(), XP_MULT, 1))
    firsts = ms.get("first_paid", [])
    check(bool(firsts) and len(firsts) == n and max(firsts) <= TARGETS["first_paid_s"],
          "first paid purchase within %d s (worst %s)" % (TARGETS["first_paid_s"], fmt(max(firsts or [0]))))
    lo, hi = TARGETS["early_mean_gap"]
    check(lo <= pct(em, .5) / 60 <= hi, "a purchase every %.1f-%.0f min early on (median mean gap %.2f min)" % (lo, hi, pct(em, .5) / 60))
    check(pct(ep, .5) / 60 <= TARGETS["early_p90"], "early gaps short (p90 %.2f min <= %.0f)" % (pct(ep, .5) / 60, TARGETS["early_p90"]))
    v = pct(ms.get("Villa0", [1e9]), .5) / 60
    check(TP["villa"][0] <= v <= TP["villa"][1], "Villa at %.0f-%.0f min (median %.1f)" % (TP["villa"] + (v,)))
    p1 = pct(ms.get("run1", [1e9]), .5) / 60
    # C10 (lead, W1 gate): a player who also runs the Ring and the Dungeon may prestige a little sooner (floor 115)
    p1_lo = 115 if (ring > 0 and dng > 0) else TP["p1"][0]
    check(p1_lo <= p1 <= TP["p1"][1], "first Prestige after 2-3 h (median %.0f min, floor %.0f)" % (p1, p1_lo))
    r2, r3 = pct(ms.get("run2", [1e9]), .5) / 60, pct(ms.get("run3", [1e9]), .5) / 60
    check(r2 < p1 and r3 < r2, "later prestiges faster (%.0f -> %.0f -> %.0f min)" % (p1, r2, r3))
    check(len(runs) == 10 and min(runs) >= TARGETS["run_floor_min"],
          "no throw-away prestiges: every run of 10 >= %d min (shortest %.1f)" % (TARGETS["run_floor_min"], min(runs or [0])))
    check(len(gph) > 1 and max(gph[1:]) <= TP["gems_per_hour"],
          "prestige Gems <= %.0f per hour on runs 2-10 (max %.0f/h; Phase 3 ran 100-133)" % (TP["gems_per_hour"], max(gph[1:] or [0])))
    wd = max(max(dead), combat.dead[0]) / 60
    check(wd <= TARGETS["dead"], "never more than %.0f min with nothing to buy (worst %.1f, combat-only player included)" % (TARGETS["dead"], wd))
    cp1 = combat.ms.get("run1", 1e9) / 60
    check(cp1 <= TARGETS["combat_p1"], "a Combat-pets-only player still prestiges (%.0f min <= %d)" % (cp1, TARGETS["combat_p1"]))
    e = pct(evo, .5) / 60
    check(TP["evolve_min"][0] <= e <= TP["evolve_min"][1], "first EVOLVE moment after %.0f-%.0f min (median %.0f min)" % (TP["evolve_min"] + (e,)))
    check(min(piles) >= TARGETS["pile_scoops"],
          "an active player (scoops every %d s) never fills a pile (smallest pile = %.0fx the gap)" % (SCOOP_EVERY, min(piles)))
    best = max(offline_earnings({"Vault": v}, 48 * 3600, 1.0) for v in range(1, 6)) / 3600
    check(0 < best <= TARGETS["offline_hours"], "offline coins meaningful but capped (best Vault: %.1f h of income)" % best)
    print("\n%s" % ("ALL TARGETS MET" if not failures else "%d TARGET(S) MISSED" % len(failures)))
    return 0 if not failures else 1


# ------------------------------------------------------------------------------------------------
# --check / --plan: load the Lua catalog with lupa and tiny Roblox stand-ins
# ------------------------------------------------------------------------------------------------
LUA_STUBS = r"""
local function vec(x, y, z) return setmetatable({X = x, Y = y, Z = z}, VecMT) end
VecMT = {
  __add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
  __sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
  __mul = function(a, b) if type(a) == "number" then return vec(a * b.X, a * b.Y, a * b.Z) end
                         if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
                         return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end,
  __index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end end,
}
Vector3 = { new = function(x, y, z) return vec(x or 0, y or 0, z or 0) end }
-- CFrames are position + yaw (the catalog only turns about Y)
local function rot(yaw, x, z) local c, s = math.cos(yaw), math.sin(yaw) return x * c + z * s, -x * s + z * c end
local function cf(x, y, z, yaw) return setmetatable({x = x, y = y, z = z, yaw = yaw or 0}, CfMT) end
CfMT = {
  __mul = function(a, b)
    if getmetatable(b) == VecMT then local rx, rz = rot(a.yaw, b.X, b.Z) return vec(a.x + rx, a.y + b.Y, a.z + rz) end
    local rx, rz = rot(a.yaw, b.x, b.z) return cf(a.x + rx, a.y + b.y, a.z + rz, a.yaw + b.yaw)
  end,
  __index = function(c, k)
    if k == "Position" then return vec(c.x, c.y, c.z) end
    if k == "LookVector" then local x, z = rot(c.yaw, 0, -1) return vec(x, 0, z) end
    if k == "Yaw" then return c.yaw end
  end,
}
CFrame = {
  new = function(x, y, z) if type(x) == "table" then return cf(x.X, x.Y, x.Z, 0) end return cf(x or 0, y or 0, z or 0, 0) end,
  Angles = function(rx, ry, rz) return cf(0, 0, 0, ry or 0) end,
  lookAt = function(a, b) local dx, dz = b.X - a.X, b.Z - a.Z return cf(a.X, a.Y, a.Z, math.atan2(-dx, -dz)) end,
}
local colorMT = {}
Color3 = { fromRGB = function(r, g, b) return setmetatable({R = r / 255, G = g / 255, B = b / 255}, colorMT) end,
           new = function(r, g, b) return setmetatable({R = r, G = g, B = b}, colorMT) end }
function typeof(v)
  local mt = getmetatable(v)
  if mt == VecMT then return "Vector3" elseif mt == CfMT then return "CFrame" elseif mt == colorMT then return "Color3" end
  return type(v)
end
warn = function() end
"""


def load_catalog(with_pets=False, with_battle=False):
    """(runtime, TycoonCatalog[, PetCatalog, Config[, BattleCatalog]]) loaded with lupa. with_pets also loads PetCatalog, which
    TycoonCatalog then resolves through Shared:FindFirstChild("PetCatalog") like in the game; with_battle (needs with_pets)
    also loads BattleCatalog ([lobby-shop] --gems: the raid medals, the dungeon chest and first clears)."""
    runtime = None
    for name in ("lupa.luajit21", "lupa.luajit20", "lupa.lua51", "lupa"):  # Lua 5.1 semantics first, like smoke.py
        try:
            runtime = importlib.import_module(name).LuaRuntime
            break
        except (ImportError, AttributeError):
            continue
    if runtime is None:
        sys.exit("--check / --plan need lupa:  pip install lupa")
    rt = runtime(unpack_returned_tuples=True)
    rt.execute("math.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end")
    rt.execute(LUA_STUBS)
    g = rt.globals()
    shared = os.path.join(ROOT, "src", "shared")
    g.CONFIG_SRC = open(os.path.join(shared, "Config.lua"), encoding="utf-8").read()
    g.CATALOG_SRC = open(os.path.join(shared, "TycoonCatalog.lua"), encoding="utf-8").read()
    g.PETS_SRC = open(os.path.join(shared, "PetCatalog.lua"), encoding="utf-8").read() if with_pets else ""
    g.BATTLE_SRC = open(os.path.join(shared, "BattleCatalog.lua"), encoding="utf-8").read() if with_battle else ""
    rt.execute(r"""
      local load_ = loadstring or load
      -- Config.Audio reads shared/AudioIds; the economy reads no sound: an empty table keeps every sound silent here
      script = { Parent = { AudioIds = "AudioIds" } }
      require = function() return {} end
      local Config = assert(load_(CONFIG_SRC, "=Config"))()
      local loaded = { Config = Config }
      local Shared = { Config = "Config" }
      function Shared:FindFirstChild(name)
        if loaded[name] ~= nil and name ~= "Config" then return name end
        return nil
      end
      script = { Parent = Shared }
      require = function(m)
        if loaded[m] ~= nil then return loaded[m] end
        error("no module " .. tostring(m))
      end
      if PETS_SRC ~= "" then
        loaded.PetCatalog = assert(load_(PETS_SRC, "=PetCatalog"))()
      end
      CATALOG = assert(load_(CATALOG_SRC, "=TycoonCatalog"))()
      loaded.TycoonCatalog = CATALOG
      if BATTLE_SRC ~= "" then
        loaded.BattleCatalog = assert(load_(BATTLE_SRC, "=BattleCatalog"))()
      end
      PETS = loaded.PetCatalog
      BATTLE = loaded.BattleCatalog
      CONFIG = Config
    """)
    if with_battle:
        return rt, g.CATALOG, g.PETS, g.CONFIG, g.BATTLE
    if with_pets:
        return rt, g.CATALOG, g.PETS, g.CONFIG
    return rt, g.CATALOG


def lua_list(t):
    out = []
    i = 1
    while t[i] is not None:
        out.append(t[i])
        i += 1
    return out


def run_check():
    rt, cat, pc, config = load_catalog(with_pets=True)
    problems = []

    def same(name, a, b, tol=1e-9):
        if isinstance(a, list) and isinstance(b, list):
            def eq(x, y):
                if isinstance(x, (int, float)) and isinstance(y, (int, float)):
                    return abs(float(x) - float(y)) <= tol * max(1.0, abs(float(x)))
                return x == y
            ok = len(a) == len(b) and all(eq(x, y) for x, y in zip(a, b))
        elif isinstance(a, (int, float)) and isinstance(b, (int, float)):
            ok = abs(float(a) - float(b)) <= tol * max(1.0, abs(float(a)))
        else:
            ok = a == b
        if not ok:
            problems.append("%s: sim %r, catalog %r" % (name, a, b))

    by_id = cat.ById
    order = lua_list(cat.Order)
    same("station order", STATION_ORDER, order)
    same("Version", 5, cat.Version)
    kinds = lua_list(cat.Kinds)
    same("Kinds", ["Farm", "Garden", "FoodMachine", "Training", "Vault", "House", "Fusion", "Arena", "Decor"], kinds)
    for sid in STATION_ORDER:
        d = by_id[sid]
        if d is None:
            problems.append("catalog has no " + sid)
            continue
        s = STATIONS[sid]
        same("PRICE_" + sid, s.price, lua_list(d.Price))
        same("CAPS_" + sid, s.caps, [d.TierCaps[t] for t in TIERS])
        req = {}
        for k, v in d.Requires.items():
            req[k] = v
        same("REQ_" + sid, s.req, req)
        same("KEEP " + sid, s.keep, bool(d.KeepOnPrestige))
        same("COMING_SOON " + sid, s.soon, bool(d.ComingSoon))
        same("RESET_LEVEL " + sid, s.reset, d.ResetLevel or 0)
        same("KIND " + sid, s.kind, d.Kind)
        if d.Kind not in kinds:
            problems.append("%s: Kind %s is not in TycoonCatalog.Kinds" % (sid, d.Kind))
        if s.kind == "Farm":
            same("PLANT_FOOD_" + sid, s.food, [e.Food for e in lua_list(d.Effects)])
    eff = lambda sid, key: [e[key] for e in lua_list(by_id[sid].Effects)]
    same("GARDEN_LUCKY", GARDEN_LUCKY, eff("Garden", "Lucky"))
    same("GARDEN_RADIUS", GARDEN_RADIUS, eff("Garden", "Radius"))
    same("GARDEN_PILE_SECONDS", GARDEN_PILE_SECONDS, eff("Garden", "PileSeconds"))
    lm = cat.LegacyMagnet
    same("LEGACY_MAGNET_RADIUS", LEGACY_MAGNET_RADIUS, lua_list(lm.Radius))
    same("LEGACY_MAGNET_PILE_SECONDS", LEGACY_MAGNET_PILE_SECONDS, lua_list(lm.PileSeconds))
    for k in ("Press1", "Press2", "Press3", "Press4"):
        same("LEGACY_PLANT_FOOD_" + k, globals()["LEGACY_PLANT_FOOD_" + k], lua_list(cat.LegacyPlants[k]))
    same("FEED_SHARE", FEED_SHARE, eff("Kitchen", "FeedShare"))
    same("FEED_SHARE (TycoonCatalog.FeedShare)", FEED_SHARE, lua_list(cat.FeedShare))
    same("TRAINING_SLOTS", TRAINING_SLOTS, eff("Gym", "Slots"))
    same("VAULT_PILE_SECONDS", VAULT_PILE_SECONDS, eff("Vault", "PileSeconds"))
    same("VAULT_OFFLINE_PERCENT", VAULT_OFFLINE_PERCENT, eff("Vault", "OfflinePercent"))
    same("VAULT_OFFLINE_HOURS", VAULT_OFFLINE_HOURS, eff("Vault", "OfflineHours"))
    same("FUSION_TOKEN_DISCOUNT", FUSION_TOKEN_DISCOUNT, eff("FusionMachine", "TokenDiscount"))
    same("OFFLINE_MIN_SECONDS", OFFLINE_MIN_SECONDS, cat.OfflineMinSeconds)
    same("HOUSE_HOME_LEVEL", HOUSE_HOME_LEVEL, [t.HomeLevel for t in lua_list(cat.HouseTiers)])
    p = cat.Prestige
    same("PRESTIGE_HOME_LEVEL", PRESTIGE_HOME_LEVEL, p.HomeLevel)
    same("PRESTIGE_MULTIPLIER", PRESTIGE_MULTIPLIER, p.IncomeMultiplier)
    same("PRESTIGE_GEMS", PRESTIGE_GEMS, [p.GemReward, p.GemRewardStep, p.GemRewardMin])
    same("PRESTIGE_GARDEN_SLOTS", PRESTIGE_GARDEN_SLOTS, [p.GardenSlotsBase, p.GardenSlotsPerStar, p.GardenSlotsMax])
    same("PRESTIGE_PRICE_STEP", PRESTIGE_PRICE_STEP, p.PriceStep)
    same("Prestige.TeamSlotUnlock (deleted)", None, p.TeamSlotUnlock)
    c = cat.Coins
    same("COINS", COINS, [c.MealSeconds, c.GrassFood, c.LuckyMult, c.BaseRadius, c.BasePileSeconds])
    same("COINS_POOP", COINS_POOP, [c.PoopMeals, c.DropsPerPet])
    same("COINS_DROP_STAGES", COINS_DROP_STAGES, lua_list(c.DropStages))
    b = cat.Berries
    same("BERRY", BERRY, [b.Share, b.BasketMinutes])
    same("BERRY_BASKET_MIN", BERRY_BASKET_MIN, b.BasketMin)
    same("BERRY_LEGACY_FOOD", BERRY_LEGACY_FOOD, [b.LegacyFood[f] for f in FOODS])
    same("SIGN_MAX", SIGN_MAX, cat.SignRules.MaxSigns)
    same("FEED_BASE", FEED_BASE, cat.FeedBase)
    tr = cat.Training
    same("TRAINING", TRAINING, [tr.MaxRank, tr.CostBase, tr.MinutesPerRank])
    for gone in ("Foods", "FoodsById", "FoodById", "CollectorCap"):
        if cat[gone] is not None:
            problems.append("TycoonCatalog.%s should be deleted (Phase 5 3.5)" % gone)
    px = cat.PetXp
    same("PET_XP", PET_XP, [px.MaxLevel, px.Base, px.Exponent, px.Round])
    tm = cat.TierMultiplier
    same("TIER_MULTIPLIER", TIER_MULTIPLIER, [tm.Normal, tm.Golden, tm.Rainbow])
    same("RARITY_SCALE", RARITY_SCALE, [config.PetStats.RarityScale[r] for r in RARITIES])
    same("LEVEL_CAPS", LEVEL_CAPS, [pc.LevelCap(r) for r in RARITIES])
    same("ROLE_MULT", ROLE_MULT, [pc.RoleMult.Economy, pc.RoleMult.Combat])
    same("EVOLUTION_LEVELS", EVOLUTION_LEVELS, lua_list(pc.EvolutionLevels))
    same("EVOLUTION_BONUS", EVOLUTION_BONUS, [pc.EvolutionBonus[1], pc.EvolutionBonus[2]])
    same("EVOLUTION_BONUS (TycoonCatalog.Mirror)", EVOLUTION_BONUS, [cat.Mirror.EvolutionBonus[1], cat.Mirror.EvolutionBonus[2]])
    same("EVOLVE_TWICE", EVOLVE_TWICE, [1 if pc.MaxEvolution(r) == 2 else 0 for r in RARITIES])
    for lv in range(1, PET_XP[0] + 1):
        a, b_ = xp_to_next(lv), cat.XpToNext(lv)
        if a != b_:
            problems.append("XpToNext(%d): sim %r, catalog %r" % (lv, a, b_))
            break
    # the Food Machine (berries), the Training Place, the basket
    for ri, rarity in enumerate(RARITIES):
        for lv in range(1, PET_XP[0] + 1):
            if feed_berries(ri, lv) != cat.FeedBerries(rarity, lv) or feed_price(ri, lv) != cat.FeedPrice(rarity, lv):
                problems.append("FeedBerries(%s, %d): sim %r, catalog %r" % (rarity, lv, feed_berries(ri, lv), cat.FeedBerries(rarity, lv)))
                break
        for rank in range(1, TRAINING[0] + 1):
            if train_cost(ri, rank) != cat.TrainCost(rarity, rank):
                problems.append("TrainCost(%s, %d): sim %r, catalog %r" % (rarity, rank, train_cost(ri, rank), cat.TrainCost(rarity, rank)))
                break
    for kl in range(0, len(FEED_SHARE) + 1):
        for lv in range(1, PET_XP[0] + 1):
            if feed_xp(lv, kl) != cat.FeedXp(lv, kl):
                problems.append("FeedXp(%d, %d): sim %r, catalog %r" % (lv, kl, feed_xp(lv, kl), cat.FeedXp(lv, kl)))
                break
    same("TrainSeconds", [train_seconds(r) for r in range(1, TRAINING[0] + 1)], [cat.TrainSeconds(r) for r in range(1, TRAINING[0] + 1)])
    for ips in (0, 0.1, 0.4, 1.1, 2.5, 7.3, 40, 123.4, 999.9, 25000, -5):
        same("BasketCap(%r)" % ips, basket_cap(ips), cat.BasketCap(None, ips))
    # random homes: pads (ids, next levels, star prices, lock reasons), PriceAt, signs, food, slots, income, piles,
    # radius, offline, Home Level with the fold credits, StationsAfterPrestige
    rng = random.Random(7)
    lua_home = rt.eval("function(stars, legacyPrices, legacySlots, credit, magnet) return { Stations = {}, Prestige = stars, "
                       "LegacyPrices = legacyPrices, LegacySlots = legacySlots, DecorCredit = credit, LegacyMagnet = magnet, "
                       "LegacyMagnetStar = magnet and stars or nil } end")
    lua_entry = rt.eval("function(rarity, role, level, tier, stage) return { Def = { Rarity = rarity, Role = role }, "
                        "Level = level, Tier = tier, Stage = stage } end")
    lua_table = rt.eval("function() return {} end")
    tier_names = {1.0: "Normal", 1.5: "Golden", 2.5: "Rainbow"}
    pad_diffs = income_diffs = sign_diffs = 0
    for trial in range(400):
        st = {}
        stars = rng.choice([0, 0, 0, 1, 2, 3, 5])
        legacy_prices = stars > 0 and rng.random() < 0.3
        legacy_slots = rng.choice([None, None, rng.randint(1, 8)])
        for sid in STATION_ORDER:
            if rng.random() < 0.7:
                st[sid] = rng.randint(0, STATIONS[sid].max)
        credit = rng.choice([0, 0, rng.randint(1, 18)])
        magnet = rng.choice([0, 0, rng.randint(1, 5)])
        h = lua_home(stars, legacy_prices or None, legacy_slots, credit or None, magnet or None)
        for k, v in st.items():
            h.Stations[k] = v
        if credit:
            st["DecorCredit"] = credit
        if magnet:
            st["LegacyMagnet"] = magnet
        want = [(sid, nxt, price, lock) for (sid, nxt, price, lock) in pads(st, stars, legacy_prices)]
        lua_pads = cat.AvailablePads(h)
        got = [(q.StationId, q.NextLevel, q.Price, q.Locked) for q in lua_list(lua_pads) if q.StationId != "Prestige"]
        if want != got:
            pad_diffs += 1
            if pad_diffs <= 3:
                problems.append("pads differ for %r (stars %d, legacy prices %s):\n      sim     %r\n      catalog %r" % (st, stars, legacy_prices, want, got))
        all_pads = [(q.StationId, q.NextLevel, q.Price, q.Locked) for q in lua_list(lua_pads)]
        for cash in (0, 15, 500, 30000, 10 ** 7):
            a_ = signed_pads(all_pads, cash)
            b_ = set(k for k, v in cat.SignedPads(lua_pads, cash).items() if v)
            if a_ != b_:
                sign_diffs += 1
                if sign_diffs <= 3:
                    problems.append("SignedPads(cash %d) for %r: sim %r, catalog %r" % (cash, st, sorted(a_), sorted(b_)))
        same("HomeLevelOf %r" % st, home_level(st), cat.HomeLevelOf(h))
        for sid in STATION_ORDER:
            for lvl in range(1, STATIONS[sid].max + 1):
                if price_of(sid, lvl, stars, legacy_prices) != cat.PriceAt(sid, lvl, h):
                    pad_diffs += 1
                    if pad_diffs <= 3:
                        problems.append("PriceAt(%s, %d) stars %d legacy %s: sim %r, catalog %r" % (
                            sid, lvl, stars, legacy_prices, price_of(sid, lvl, stars, legacy_prices), cat.PriceAt(sid, lvl, h)))
        pets = []
        for _ in range(rng.randint(0, 14)):
            ri = rng.randrange(7)
            pet = new_pet(ri, rng.random() < 0.5)
            pet["level"] = rng.randint(1, PET_XP[0])
            pet["tier"] = rng.choice([1.0, 1.0, 1.5, 2.5])
            pet["evo"] = rng.choice([0, 0, 1, 2])
            pets.append(pet)
        entries = lua_table()
        for i, pet in enumerate(sorted(pets, key=lambda q: -power(q))):
            entries[i + 1] = lua_entry(RARITIES[pet["r"]], "Economy" if pet["econ"] else "Combat", pet["level"], tier_names[pet["tier"]], pet["evo"])
        a = income(st, pets, stars, legacy_slots or 0)
        b_, parts = cat.IncomePerSecond(h, entries)
        checks = [("IncomePerSecond", a, b_), ("FoodOf", food(st), cat.FoodOf(h)), ("LuckyChance", lucky_chance(st), cat.LuckyChance(h)),
                  ("GardenSlots", slots(stars, legacy_slots or 0, st.get("Garden", 0)), cat.GardenSlots(h)),
                  ("PileSeconds", pile_seconds(st), cat.PileSeconds(h)), ("ScoopRadius", scoop_radius(st), cat.ScoopRadius(h)),
                  ("TrainingSlots", TRAINING_SLOTS[st["Gym"] - 1] if st.get("Gym", 0) else 0, cat.TrainingSlots(h)),
                  ("OfflineEarnings", offline_earnings(st, 5000, 37.5), cat.OfflineEarnings(h, 5000, 37.5)[0])]
        for name, x, y in checks:
            if abs(float(x) - float(y)) > 1e-6 * max(1.0, abs(float(x))):
                income_diffs += 1
                if income_diffs <= 5:
                    problems.append("%s differs for %r (stars %d, legacy slots %r): sim %r, catalog %r" % (name, st, stars, legacy_slots, x, y))
        after = {}
        for k, v in cat.StationsAfterPrestige(h.Stations).items():
            after[k] = v
        want_after = {k: v for k, v in stations_after_prestige({k: v for k, v in st.items() if v > 0}).items() if k in STATIONS}
        if after != want_after:
            income_diffs += 1
            if income_diffs <= 5:
                problems.append("StationsAfterPrestige(%r): sim %r, catalog %r" % (st, want_after, after))
    # FoldLegacy on random Phase 4 homes (the frozen Phase 4 sim's station ids), first time and again (idempotent)
    fold_diffs = 0
    lua_fold = rt.eval("""function(stations, stars, first, credit, magnet, mstar)
        local home = { Stations = {}, Prestige = stars, DecorCredit = credit, LegacyMagnet = magnet, LegacyMagnetStar = mstar }
        for k, v in pairs(stations) do home.Stations[k] = v end
        local changed = CATALOG.FoldLegacy(home, first)
        local again = CATALOG.FoldLegacy(home, false)
        return home, changed, again
    end""")
    old_ids = ["Press1", "Press2", "Press3", "Press4", "Collector", "Garden", "Kitchen", "Gym", "Vault", "House",
               "FusionMachine", "ArenaGate", "DecorLamps", "DecorFence", "DecorFlowers", "DecorFountain", "DecorBanners", "DecorPodium"]
    old_max = {"Press1": 10, "Press2": 10, "Press3": 10, "Press4": 10, "Collector": 5, "Garden": 8, "Kitchen": 5, "Gym": 5,
               "Vault": 5, "House": 4, "FusionMachine": 3, "ArenaGate": 1}
    for trial in range(300):
        st = {k: rng.randint(0, old_max.get(k, 3)) for k in old_ids if rng.random() < 0.6}
        stars = rng.choice([0, 0, 1, 2])
        first = rng.random() < 0.8
        lst = lua_table()
        for k, v in st.items():
            lst[k] = v
        home, changed, again = lua_fold(lst, stars, first, None, None, None)
        got = {k: v for k, v in home.Stations.items()}
        if home.DecorCredit is not None:
            got["DecorCredit"] = home.DecorCredit
        if home.LegacyMagnet is not None:
            got["LegacyMagnet"] = home.LegacyMagnet
            if home.LegacyMagnetStar != stars:
                problems.append("FoldLegacy: LegacyMagnetStar %r, Prestige %r" % (home.LegacyMagnetStar, stars))
        want, want_changed = fold_legacy(st, first, stars)
        if got != want or bool(changed) != want_changed or again:
            fold_diffs += 1
            if fold_diffs <= 3:
                problems.append("FoldLegacy(%r, first %s): sim %r (%s), catalog %r (%s, again %s)" % (st, first, want, want_changed, got, changed, again))
    ok, probs = cat.Validate()
    if not ok:
        for pr in lua_list(probs):
            problems.append("Validate: " + pr)
    # [gui-redo] --daily pays the streak cell at the play minute the 10-minute unlock opens it
    daily_cfg = config.Daily
    unlock_s = daily_cfg.UnlockSeconds if daily_cfg is not None else None
    if not isinstance(unlock_s, (int, float)) or unlock_s / 60.0 != DAILY_UNLOCK_MIN:
        problems.append("Config.Daily.UnlockSeconds / 60: sim DAILY_UNLOCK_MIN %r, Config %r" % (DAILY_UNLOCK_MIN, None if unlock_s is None else unlock_s / 60.0))
    # [lobby-shop] the owner's gem prices, the gem packs and the token packs (spec 2026-11-07 16.1); GEM_DAY_* are assumptions
    gp = gem_prices_of(cat, config)
    for name in ("GEM_SPIN", "GEM_SECRET", "SECRET_PITY", "GEM_MIX", "GEM_POTION", "GEM_PACKS", "PACK_ROBUX", "TOKEN_PACKS"):
        same(name, globals()[name], gp[name])
    # [lobby-shop] the roll's seven odds columns (Common .. Secret; Celestial's 2% Secret row, spec 16.1) and the rollable
    # pets per rarity (PetCatalog.IsRollable: a Secret pet counts once a roulette with AllowSecret has a Secret row)
    for r in lua_list(config.Roulettes):
        same("ODDS_" + r.Id, globals().get("ODDS_" + r.Id), [r.Odds[x] or 0 for x in RARITIES])
    rollable, econ = [0] * len(RARITIES), [0] * len(RARITIES)
    for d in lua_list(pc.Pets):
        if d.Rarity in RARITIES and pc.IsRollable(d.Id):
            ri = RARITIES.index(d.Rarity)
            rollable[ri] += 1
            econ[ri] += 1 if d.Role == "Economy" else 0
    same("PET_ROLLABLE", PET_ROLLABLE, rollable)
    same("PET_ECON_ROLLABLE", PET_ECON_ROLLABLE, econ)
    # [held-calls 2.6] the wave-2 knobs. The Index set sizes are the catalog's today. The approved numbers are compared as
    # soon as the game has them (hc-luck writes Config.Roulettes[i].PityAt and Config.Index.Perk with the x3 Rewards);
    # until then Config has no such field and nothing is compared (the knob checks: tools/test_sim_knobs.py).
    # MERGE STEP (knobs reviews 1 and 2): at hc-luck's merge the integrator makes both compares below unconditional (a
    # missing field is a difference), in the same commit that adds --pity / --index to run_checks.sh's matrix lines
    group_size = {}
    for grp in lua_list(pc.IndexGroups()):
        group_size[grp.Id] = len(lua_list(grp.Pets))
    same("INDEX_SET_SIZE", INDEX_SET_SIZE, [group_size.get(r, 0) for r in RARITIES])
    for r in lua_list(config.Roulettes):
        if r.PityAt is not None:
            same("PITY_AT[%s]" % r.Id, PITY_AT.get(r.Id), r.PityAt)
    if config.Index.Perk is not None:
        same("INDEX_PERK", INDEX_PERK, [config.Index.Perk.Cash, config.Index.Perk.Max])
        same("INDEX_PRIZES", INDEX_PRIZES, [config.Index.Rewards[r].Tokens for r in RARITIES])
    if problems:
        print("sim_tycoon --check: %d difference(s)" % len(problems))
        for pr in problems:
            print("  " + pr)
        return 1
    print("sim_tycoon --check: the catalog matches the sim constants (%d stations, Version 5, the effect tables, Coins, "
          "Berries, SignRules, LegacyMagnet / LegacyPlants, Prestige, Food Machine, Training, pet data incl. "
          "EvolutionBonus); AvailablePads (with star prices and LegacyPrices), SignedPads, PriceAt, HomeLevelOf (with "
          "DecorCredit / LegacyMagnet), FoodOf, GardenSlots, IncomePerSecond, PileSeconds, ScoopRadius, OfflineEarnings "
          "and StationsAfterPrestige match the sim on 400 random homes; FoldLegacy matches on 300 Phase 4 homes and is "
          "idempotent; FeedXp / FeedBerries / TrainCost / TrainSeconds / BasketCap match; Validate() passes; "
          "Config.Daily.UnlockSeconds / 60 = DAILY_UNLOCK_MIN; the gem prices, gem packs (with Robux) and token packs "
          "match Config / TycoonCatalog; ODDS_<roulette> (7 columns) and PET_ROLLABLE / PET_ECON_ROLLABLE match Config / "
          "PetCatalog" % len(order))
    return 0


# ------------------------------------------------------------------------------------------------
# --gems: [lobby-shop] what gems are worth (docs/superpowers/specs/2026-11-07-lobby-shop-design.md 16.1, the owner's prices)
# ------------------------------------------------------------------------------------------------
def store_item(config, key):
    for it in lua_list(config.Store.Items):
        if it.Key == key:
            return it
    return None


def gem_prices_of(cat, config):
    """The game's values of the sim's gem constants (None where the game has none), keyed by the constant's name."""
    g = config.Gems
    roulettes = [r.Id for r in lua_list(config.Roulettes)]
    products = lua_list(g.Products)
    potion = [it.Gems for it in lua_list(config.Store.GemItems or rt_empty()) if it.Key == "XpPotionGems"]
    tokens = []
    for key in ("Tokens1", "Tokens2", "Tokens3"):
        it = store_item(config, key)
        tokens.append(it.Grants.Tokens if it is not None and it.Grants is not None else None)
    mix = cat.Fusion.Mix
    return {
        "GEM_SPIN": [g.RouletteGemPrices[r] for r in roulettes],
        "GEM_SECRET": g.SecretRoulette.GemPrice,
        "SECRET_PITY": g.SecretRoulette.PityAt,
        "GEM_MIX": [mix.Mythic.Gems, mix.Secret.Gems],
        "GEM_POTION": potion[0] if potion else None,
        "GEM_PACKS": [p.Gems for p in products],
        "PACK_ROBUX": [p.Robux for p in products],
        "TOKEN_PACKS": tokens,
    }


def rt_empty():
    """A stand-in for a missing Lua list (lua_list of {} is [])."""
    return {1: None}


def gem_income(config, battle, minutes, weekly_gems=0):
    """Free gems of a player who plays `minutes` a day and never prestiges, from Config and BattleCatalog, with the
    GEM_* player model: ([(source, gems a day, how)], [(source, one-time gems, how)]). weekly_gems ([I5], --gems --tasks):
    the weekly Sky Task's Gems, as a row of its own (0 = no row: today's output)."""
    rows, once = [], []
    days = lua_list(config.Daily.Days)
    streak = sum(c.Gems for c in days if c.Gems is not None)  # a Pet cell's Else pays only with a full stack: not counted
    rows.append(("daily streak", streak / float(len(days)) if GEM_STREAK_KEPT else 0.0,
                 "%d gems every %d kept days (Config.Daily.Days Gems cells)" % (streak, len(days))))
    tiers = [t for t in lua_list(config.Daily.Play.Tiers) if t.Gems is not None]
    got = sum(t.Gems for t in tiers if t.Min <= minutes)
    rows.append(("play-time gifts", float(got), "the Gems tiers at %s play minutes reached at %d min" % (
        " / ".join(str(t.Min) for t in tiers), minutes)))
    share, tier_id = GEM_RAID
    medal = battle.RaidTier(share, True, tier_id)
    wins = minutes // battle.Raid.RewardMinutes
    per_win = medal.Gems * medal.GemChance
    rows.append(("raids (the arena boss)", wins * per_win, "%d won raids a day (one paid win per %d min), %s medal at %s: %d gems x %.3f" % (
        wins, battle.Raid.RewardMinutes, medal.Id, medal.FightTier, medal.Gems, medal.GemChance)))
    every, floor_ = GEM_DUNGEON
    seeds = 4000
    chest = 0.0
    for seed in range(1, seeds + 1):
        c = battle.DungeonChest(floor_, seed)
        if c.Kind == "Gems":
            chest += c.Amount
    chest /= seeds
    runs = minutes / float(every)
    rows.append(("dungeon boss chests", runs * chest, "%.0f runs a day on floor %d, %.3f gems a chest (DungeonChest over %d seeds)" % (
        runs, floor_, chest, seeds)))
    first = [battle.DungeonFirstClear(f).Gems for f in range(1, len(lua_list(battle.Dungeon.FirstClearGems)) + 1)]
    once.append(("dungeon first clears", sum(first), "floors 1-%d (BattleCatalog.DungeonFirstClear)" % len(first)))
    index = sum((config.Index.Rewards[r].Gems or 0) for r in RARITIES if config.Index.Rewards[r] is not None)
    once.append(("Pet Index groups", index, "Config.Index.Rewards Gems (the groups pay Tokens)"))
    if weekly_gems:
        rows.append(("Sky Tasks weekly", weekly_gems / 7.0, "%d gems every 7 days (the weekly task, finished every week)" % weekly_gems))
    return rows, once


def secret_pet_gems(config):
    """Gems per Secret pet on average with the pity: GEM_SECRET x E[spins], E = sum_{k<PITY} (1 - p)^k."""
    odds = config.Gems.SecretRoulette.Odds
    total = sum(v for _, v in odds.items())
    p = odds["Secret"] / float(total)
    return GEM_SECRET * sum((1 - p) ** k for k in range(SECRET_PITY)), p


def run_gems(weekly_gems=0):
    rt, cat, pc, config, battle = load_catalog(with_pets=True, with_battle=True)
    failures = []

    def check(ok, text):
        print("  [%s] %s" % ("ok" if ok else "MISSED", text))
        if not ok:
            failures.append(text)

    roulettes = [(r.Id, r.Price) for r in lua_list(config.Roulettes)]
    prices = [("%s spin" % rid, GEM_SPIN[i]) for i, (rid, _) in enumerate(roulettes)]
    prices += [("Secret spin", GEM_SECRET), ("XP Potion 30 min", GEM_POTION), ("Mythic Mix", GEM_MIX[0]), ("Secret Mix", GEM_MIX[1])]
    print("What gems are worth (gem prices: spins %s, Secret %s with the pity at the %dth spin, Mix %s, XP Potion %d)" % (
        " / ".join(money(p) for p in GEM_SPIN), money(GEM_SECRET), SECRET_PITY, " / ".join(str(m) for m in GEM_MIX), GEM_POTION))
    print("  the pitch research's assumptions (not compared): casual %d gems a day, regular %d a day" % (GEM_DAY_CASUAL, GEM_DAY_REGULAR))
    day = {}
    for who, minutes in GEM_PLAYERS:
        rows, once = gem_income(config, battle, minutes, weekly_gems)
        day[who] = sum(r[1] for r in rows)
        print("\nA %s player who never prestiges (%d min a day): %.1f gems a day" % (who, minutes, day[who]))
        for name, gems, how in rows:
            print("    %-24s %6.2f a day   %s" % (name, gems, how))
        for name, gems, how in once:
            print("    %-24s %6d once    %s" % (name, gems, how))
        print("    days per: " + ", ".join("%s %.1f" % (n, p / day[who]) if day[who] > 0 else "%s never" % n for n, p in prices))
        one_time = sum(g for _, g, _ in once)
        if day[who] > 0:
            print("    the first Secret spin with every one-time gem: day %.1f" % (max(0, GEM_SECRET - one_time) / day[who]))
    # the prestiging player: the regular's free gems per hour + the prestige Gems of runs 2-10 (simulated)
    long = simulate(seed=GEM_PRESTIGE_SEED, runs=10, max_minutes=3000)
    runs = [long.ms["run%d" % i] / 3600.0 for i in range(1, 11) if "run%d" % i in long.ms]
    later_h = sum(runs[1:])
    later_gems = sum(gem_reward(i) for i in range(2, len(runs) + 1))
    p_per_h = later_gems / later_h if later_h > 0 else 0.0
    reg_minutes = dict(GEM_PLAYERS)["regular"]
    free_per_h = day["regular"] / (reg_minutes / 60.0)
    per_h = p_per_h + free_per_h
    print("\nA regular player in the prestige phase (seed %d, runs 2-%d: %s gems in %.1f h = %.0f prestige gems an hour, + %.1f free gems an hour): %.0f gems an hour" % (
        GEM_PRESTIGE_SEED, len(runs), money(later_gems), later_h, p_per_h, free_per_h, per_h))
    print("    first prestige after %.1f h of play (+%d gems)" % (runs[0] if runs else 0, gem_reward(1)))
    print("    hours of play per: " + ", ".join("%s %.1f" % (n, p / per_h) for n, p in prices))
    print("    at %d min a day: a Secret spin every %.1f days" % (reg_minutes, GEM_SECRET / per_h / (reg_minutes / 60.0)))
    # the Secret pet, the packs, Robux per spin
    per_pet, p = secret_pet_gems(config)
    print("\nGems per Secret pet on average: %s (Secret %.0f%% a spin, the %dth spin without one gives one; %.2f spins)" % (
        "{:,.1f}".format(per_pet), p * 100, SECRET_PITY, per_pet / GEM_SECRET))
    names = [pr.Name for pr in lua_list(config.Gems.Products)]
    print("\nGem packs (gems per Robux, bonus over the first pack):")
    gpr = [g / float(r) for g, r in zip(GEM_PACKS, PACK_ROBUX)]
    for i, (g, r) in enumerate(zip(GEM_PACKS, PACK_ROBUX)):
        print("    %-14s %6s gems  %4d R$  %.2f gems / R$  %+.0f%%" % (names[i] if i < len(names) else "?", money(g), r, gpr[i], (gpr[i] / gpr[0] - 1) * 100))
    tok_robux = [store_item(config, k).Robux for k in ("Tokens1", "Tokens2", "Tokens3")]
    tpr = [t / float(r) for t, r in zip(TOKEN_PACKS, tok_robux)]
    print("Robux per spin (gems at the %s R$ gem packs; Tokens at the %s R$ token packs of %s Tokens):" % (
        " / ".join(str(r) for r in PACK_ROBUX), " / ".join(str(r) for r in tok_robux), " / ".join(money(t) for t in TOKEN_PACKS)))
    for i, (rid, token_price) in enumerate(roulettes):
        print("    %-10s gems %4d -> %s R$   Tokens %5s -> %s R$" % (
            rid, GEM_SPIN[i], " / ".join("%.2f" % (GEM_SPIN[i] / x) for x in gpr), money(token_price),
            " / ".join("%.2f" % (token_price / x) for x in tpr)))
    print("    %-10s gems %4d -> %s R$   (gems only)" % ("Secret", GEM_SECRET, " / ".join("%.1f" % (GEM_SECRET / x) for x in gpr)))
    # Celestial's 2% Secret row (spec 16.1): the token player's long shot beside the altar's gem path
    cel = None
    for r in lua_list(config.Roulettes):
        if r.Id == "Celestial":
            cel = r
    cel_total = sum(v for _, v in cel.Odds.items()) if cel is not None else 0
    cel_p = (cel.Odds["Secret"] or 0) / float(cel_total) if cel_total else 0.0
    if cel_p > 0:
        print("A Secret pet from the Celestial Roulette (Secret %.0f%% a spin): about %s gems or %s tokens on average, against %s gems at the altar" % (
            cel_p * 100, money(GEM_SPIN[3] / cel_p), money(cel.Price / cel_p), money(per_pet)))
    else:
        print("The Celestial Roulette has no Secret row (Config.Roulettes Celestial Odds.Secret)")
    # the Gems hero's line (spec 16.1): the Chest (the 399 R$ pack) in Secret spins, then Celestial spins with the rest
    chest = GEM_PACKS[PACK_ROBUX.index(399)] if 399 in PACK_ROBUX else 0
    n_secret = chest // GEM_SECRET
    n_cel = (chest - n_secret * GEM_SECRET) // GEM_SPIN[3]
    print("Chest: %s gems buys %d Secret spins + %d Celestial spins" % (money(chest), n_secret, n_cel))

    print("\nChecks:")
    d = GEM_SECRET / day["regular"] if day["regular"] > 0 else float("inf")
    print("  [info] a regular player who never prestiges reaches a Secret spin every %.1f days (%.1f gems a day; printed, not checked: the owner's numbers are final)" % (
        d, day["regular"]))
    want = GEM_SECRET * (1 - (1 - p) ** SECRET_PITY) / p
    check(abs(per_pet - want) <= 1e-6 and abs(per_pet - 1215) <= 1, "gems per Secret pet = %d x (1 - %.2f^%d) / %.2f = %.1f (1,215 +- 1)" % (
        GEM_SECRET, 1 - p, SECRET_PITY, p, per_pet))
    check(all(gpr[i] < gpr[i + 1] for i in range(len(gpr) - 1)), "pack gems per Robux strictly rising (%s)" % " < ".join("%.2f" % x for x in gpr))
    check(chest > 0 and n_secret == 3 and n_cel == 2 and n_secret == chest // GEM_SECRET and n_cel == (chest - 3 * GEM_SECRET) // GEM_SPIN[3],
          "the Chest line: %s gems = %d Secret spins (floor(%s / %s)) + %d Celestial spins (floor((%s - 3 x %s) / %s)); 3 + 2 expected" % (
              money(chest), n_secret, money(chest), money(GEM_SECRET), n_cel, money(chest), money(GEM_SECRET), money(GEM_SPIN[3])))
    cfg_robux = [pr.Robux for pr in lua_list(config.Gems.Products)]
    check(cfg_robux == PACK_ROBUX, "PACK_ROBUX equal to the Config.Gems.Products Robux fields (sim %r, Config %r)" % (PACK_ROBUX, cfg_robux))
    print("\n%s" % ("ALL GEM CHECKS OK" if not failures else "%d GEM CHECK(S) MISSED" % len(failures)))
    return 0 if not failures else 1


# ------------------------------------------------------------------------------------------------
# --migrate5: Phase 4 homes on their first Phase 5 login (the port of the home design's fold_check.py)
# ------------------------------------------------------------------------------------------------
def load_phase4_sim():
    """The frozen Phase 4 sim (tools/fixtures/sim_tycoon_phase4.py), imported by path; only its pure model functions
    are used (simulate, home_level, food, income, pads, tier_of)."""
    path = os.path.join(HERE, "fixtures", "sim_tycoon_phase4.py")
    spec = importlib.util.spec_from_file_location("sim_tycoon_phase4", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def build_out(st, stars, legacy_prices):
    """No dead end: buying every unlocked pad (cheapest first, cash unlimited) reaches the prestige."""
    st = dict(st)
    for _ in range(400):
        if can_prestige(st):
            return True
        open_pads = [q for q in pads(st, stars, legacy_prices) if q[3] is None]
        if not open_pads:
            break
        best = min(open_pads, key=lambda q: q[2])
        st[best[0]] = best[1]
    return can_prestige(st)


def run_migrate5(n=300, seed=11):
    OLD = load_phase4_sim()
    rng = random.Random(seed)
    rows = []
    for _ in range(n):
        runs = rng.choice([1, 1, 1, 2, 3])
        minutes = rng.randint(3, 170)
        res = OLD.simulate(seed=rng.randint(1, 10 ** 6), runs=runs, max_minutes=(runs - 1) * 80 + minutes)
        st, stars, pets = dict(res.final_stations), res.stars, res.pets
        old_hl, old_food, old_inc = OLD.home_level(st), OLD.food(st), OLD.income(st, pets, stars)
        nst, _ = fold_legacy(st, True, stars)
        again, changed_again = fold_legacy(nst, False, stars)
        new_hl, new_food, new_inc = home_level(nst), food(nst), income(nst, pets, stars)
        old_open = [q for q in OLD.pads(st, stars) if q[3] is None]
        new_open = [q for q in pads(nst, stars) if q[3] is None]
        rows.append(dict(tier=OLD.tier_of(st), stars=stars, hl=old_hl, hl_new=new_hl, food=old_food, food_new=new_food,
                         inc=old_inc, inc_new=new_inc, credit=nst.get("DecorCredit", 0) + nst.get("LegacyMagnet", 0),
                         opad=min([q[2] for q in old_open] or [0]), npad=min([q[2] for q in new_open] or [0]),
                         dead=not build_out(nst, stars, False), idem=(again == nst and not changed_again)))
    failures = []
    drop = sum(1 for r in rows if r["hl_new"] < r["hl"])
    dead = sum(1 for r in rows if r["dead"])
    not_idem = sum(1 for r in rows if not r["idem"])
    food_low = sum(1 for r in rows if r["food"] and r["food_new"] < r["food"])
    print("sim_tycoon --migrate5: %d Phase 4 homes (tools/fixtures/sim_tycoon_phase4.py, stopped at random moments) on their "
          "first Phase 5 login (TycoonCatalog.FoldLegacy, 9.2 step 3)" % len(rows))
    print("  Home Level dropped in %d, rose in %d (median rise %s), homes newly at Home Level >= 40: %d" % (
        drop, sum(1 for r in rows if r["hl_new"] > r["hl"]),
        statistics.median([r["hl_new"] - r["hl"] for r in rows if r["hl_new"] > r["hl"]] or [0]),
        sum(1 for r in rows if r["hl_new"] >= 40 > r["hl"])))
    print("  food per meal lower in %d homes; dead ends %d; fold not idempotent in %d; homes with DecorCredit / LegacyMagnet %d" % (
        food_low, dead, not_idem, sum(1 for r in rows if r["credit"])))
    if drop:
        failures.append("Home Level dropped in %d homes" % drop)
    if dead:
        failures.append("%d homes hit a dead end" % dead)
    if not_idem:
        failures.append("FoldLegacy not idempotent in %d homes" % not_idem)
    if food_low:
        failures.append("food per meal dropped in %d homes" % food_low)
    by = {}
    for r in rows:
        by.setdefault((r["tier"], min(r["stars"], 2)), []).append(r)

    def q(v, f):
        v = sorted(v)
        return v[min(len(v) - 1, int(f * (len(v) - 1)))] if v else float("nan")

    print("\n  tier stars homes  income new/old p10 / med / p90   pad-time ratio med (x0.75: Phase 4 kids spent 25% of the coins on food)")
    for key in sorted(by):
        rs = [r for r in by[key] if r["inc"] > 0]
        ir = [r["inc_new"] / r["inc"] for r in rs]
        pt = [0.75 * (r["npad"] / r["inc_new"]) / (r["opad"] / r["inc"]) for r in rs if r["opad"] > 0 and r["npad"] > 0 and r["inc_new"] > 0]
        med = q(pt, .5)
        print("   %d     %d    %4d       %5.2f / %5.2f / %5.2f               %5.2f %s" % (
            key[0], key[1], len(by[key]), q(ir, .1), q(ir, .5), q(ir, .9), med, "" if (not pt or med <= 1.0) else "<- slower"))
        if pt and med > 1.0:
            failures.append("tier %d / stars %d: median pad-time ratio %.2f > 1.0" % (key[0], key[1], med))
    print("\n%s" % ("MIGRATION OK (Home Level never down, food never lower, no dead end, idempotent, median pad-time ratio <= 1.0 "
                    "in every tier / star bucket)" if not failures else "MIGRATION PROBLEMS: " + "; ".join(failures)))
    return 0 if not failures else 1


# ------------------------------------------------------------------------------------------------
# --plan: the yard from above
# ------------------------------------------------------------------------------------------------
def run_plan(path):
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        sys.exit("--plan needs Pillow:  pip install Pillow")
    rt, cat = load_catalog()
    mul = rt.eval("function(cf, v) return cf * v end")  # CFrame * Vector3 in Lua (lupa tables have no Python operators)
    S = 12  # pixels per stud
    half = cat.Layout.Half
    pad_size = cat.Layout.PadSize
    margin = 70
    size = int(2 * half * S + 2 * margin)
    img = Image.new("RGB", (size, size + 40), (52, 120, 70))
    dr = ImageDraw.Draw(img)

    def font(px):
        for name in ("DejaVuSans-Bold.ttf", "DejaVuSans.ttf"):
            try:
                return ImageFont.truetype(name, px)
            except OSError:
                continue
        return ImageFont.load_default()

    f_small, f_mid, f_big = font(11), font(13), font(18)

    # plot-local (x, z) -> image: the gate (-Z) at the BOTTOM, +X to the right
    def P(x, z):
        return (margin + (x + half) * S, margin + (half - z) * S)

    def rect(x0, x1, z0, z1, **kw):
        a, b = P(x0, z1), P(x1, z0)
        dr.rectangle([a[0], a[1], b[0], b[1]], **kw)

    rect(-half, half, -half, half, fill=(98, 170, 92))
    for i in range(6):  # mowed stripes
        z0 = -half + i * 2 * half / 6
        if i % 2:
            rect(-half, half, z0, z0 + 2 * half / 6, fill=(110, 182, 100))
    # paths
    for p in lua_list(cat.Layout.Paths):
        a, b, w = p.Start, p.Finish, p.Width
        x0, x1 = min(a.X, b.X) - (w / 2 if a.X == b.X else 0), max(a.X, b.X) + (w / 2 if a.X == b.X else 0)
        z0, z1 = min(a.Z, b.Z) - (w / 2 if a.Z == b.Z else 0), max(a.Z, b.Z) + (w / 2 if a.Z == b.Z else 0)
        rect(x0, x1, z0, z1, fill=(196, 188, 170))
    # fence + gate
    a, b = P(-half, half), P(half, -half)
    dr.rectangle([a[0], a[1], b[0], b[1]], outline=(110, 80, 50), width=4)
    gw = cat.Layout.GateWidth
    rect(-gw / 2, gw / 2, -half - 0.6, -half + 0.6, fill=(196, 188, 170))
    for s in (-1, 1):
        rect(s * 7.2 - 1.3, s * 7.2 + 1.3, -half - 1.3, -half + 1.3, fill=(150, 150, 160))
    gx, gy = P(0, -half - 3)
    dr.text((gx, gy), "GATE (street side)", fill=(255, 255, 255), font=f_mid, anchor="mt")
    sp = cat.Layout.Spawn
    sx, sy = P(sp.X, sp.Z)
    dr.ellipse([sx - 6, sy - 6, sx + 6, sy + 6], outline=(255, 255, 255), width=2)
    dr.text((sx + 9, sy), "spawn", fill=(255, 255, 255), font=f_small, anchor="lm")

    palette = {"Farm": (150, 60, 120), "Garden": (70, 150, 70), "FoodMachine": (232, 140, 90),
               "Training": (200, 90, 90), "Vault": (150, 150, 170), "House": (226, 214, 190), "Fusion": (170, 110, 220),
               "Arena": (210, 70, 70), "Decor": (250, 160, 200)}
    defs = [cat.ById[sid] for sid in lua_list(cat.Order)] + [cat.PrestigePad]
    rect_fn = cat.FootprintRect
    for d in defs:
        slot = d.Slot
        r = rect_fn(slot.CFrame, slot.Footprint)
        col = palette.get(d.Kind, (255, 255, 255))
        if slot.Perimeter:
            a, b = P(r[1] + 0.8, r[4] - 0.8), P(r[2] - 0.8, r[3] + 0.8)
            dr.rectangle([a[0], a[1], b[0], b[1]], outline=col, width=3)
        elif d.Kind == "Prestige":
            pass
        elif slot.Walkable is True:
            a, b = P(r[1], r[4]), P(r[2], r[3])
            dr.rectangle([a[0], a[1], b[0], b[1]], outline=col, width=2)
        else:
            rect(r[1], r[2], r[3], r[4], fill=col, outline=(40, 40, 40))
        if d.Id == "Garden":
            # the Phase 5 interior: lawn, fence ring with the entrance, the Food Bowl, 12 beds, the eat points
            lay = cat.RoamLayout()
            gr = r
            rect(gr[1], gr[2], gr[3], gr[4], fill=(120, 196, 110), outline=(60, 40, 20))
            ent = lay.Entrance
            rect(ent.X - 0.8, ent.X + 0.8, ent.Z - ent.Width / 2, ent.Z + ent.Width / 2, fill=(232, 214, 160))
            bowl = lay.Bowl
            bx, by = P(bowl.X, bowl.Z)
            rr = bowl.R * S
            dr.ellipse([bx - rr, by - rr, bx + rr, by + rr], fill=(200, 120, 220), outline=(80, 30, 90))
            dr.text((bx, by), "bowl", fill=(255, 255, 255), font=f_small, anchor="mm")
            for i, b in enumerate(lua_list(lay.Beds)):
                rect(b[1] - 1.25, b[1] + 1.25, b[2] - 1.25, b[2] + 1.25, fill=(130, 90, 60))
                cx, cy = P(b[1], b[2])
                dr.text((cx, cy), str(i + 1), fill=(255, 255, 255), font=f_small, anchor="mm")
            for k in range(12):
                ang = math.radians(k * 30)
                cx, cy = P(bowl.X + math.cos(ang) * lay.EatRing, bowl.Z + math.sin(ang) * lay.EatRing)
                dr.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(255, 210, 60), outline=(120, 80, 0))
            wp = slot.WelcomePile
            cx, cy = P(wp.X, wp.Z)
            dr.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(255, 120, 200), outline=(120, 0, 80))
        if d.Kind != "Prestige" and not slot.Perimeter:
            c = slot.CFrame.Position
            lk = slot.CFrame.LookVector
            cx, cy = P(c.X, c.Z)
            dr.text((cx - lk.X * 14, cy + lk.Z * 14), d.Id, fill=(20, 20, 20), font=f_mid, anchor="mm")
            # an arrow from the label toward the station's front (its pad side)
            sx0, sy0 = P(c.X + lk.X * 1.2, c.Z + lk.Z * 1.2)
            ex, ey = P(c.X + lk.X * 3.6, c.Z + lk.Z * 3.6)
            dr.line([sx0, sy0, ex, ey], fill=(20, 20, 20), width=3)
            ox, oz = -lk.Z, lk.X  # perpendicular
            h1 = P(c.X + lk.X * 2.6 + ox * 0.8, c.Z + lk.Z * 2.6 + oz * 0.8)
            h2 = P(c.X + lk.X * 2.6 - ox * 0.8, c.Z + lk.Z * 2.6 - oz * 0.8)
            dr.polygon([h1, h2, (ex, ey)], fill=(20, 20, 20))
        # pad
        pc = slot.Pad.Position
        hx, hz = pad_size.X / 2, pad_size.Z / 2
        rect(pc.X - hx, pc.X + hx, pc.Z - hz, pc.Z + hz, fill=(255, 236, 90) if d.Kind != "Prestige" else (255, 140, 40), outline=(90, 70, 10))
        px, py = P(pc.X, pc.Z)
        label = d.Id.replace("Decor", "").replace("Machine", "")[:9]
        dr.text((px, py), label, fill=(30, 30, 30), font=f_small, anchor="mm")
    # reachability
    reach = cat.ReachablePads(1, 1)[0]
    bad = [k for k, v in reach.items() if not v]
    ok, probs = cat.Validate()
    status = "Validate: %s   unreachable pads: %s" % ("ok" if ok else "%d problem(s)" % len(lua_list(probs)), ", ".join(bad) or "none")
    dr.text((margin, size + 8), status, fill=(255, 255, 255), font=f_big)
    dr.text((margin, 18), "Nimbus Climb home yard (TycoonCatalog.Layout, %d x %d studs, 1 stud = %d px)" % (2 * half, 2 * half, S), fill=(255, 255, 255), font=f_big)
    dr.text((margin, 42), "yellow = buy pads, brown = garden beds, purple = Food Bowl, gold dots = eat points, pink = Welcome-back pile", fill=(230, 240, 230), font=f_mid)
    img.save(path)
    print("wrote %s (%s)" % (path, status))
    if not ok:
        for pr in lua_list(probs):
            print("  " + pr)
    return 0 if ok else 1


def parse_grant(text):
    """[store] '2000@3,200' -> (2000, 3, 200): Cash at a minute plus Tokens at the same minute; exit 2 on a malformed value."""
    parts = text.strip().replace("@", ",").split(",")
    if len(parts) != 3 or not all(p.isdigit() for p in parts) or "@" not in text:
        print("--grant expects CASH@MIN,TOKENS (for example 2000@3,200), got %r" % text, file=sys.stderr)
        sys.exit(2)
    return int(parts[0]), int(parts[1]), int(parts[2])


def parse_tasks(text):
    """[I5] --tasks: 'approved' (no value given) or a flat number of Tokens a play day; exit 2 on anything else."""
    if text == "approved":
        return text
    try:
        value = float(text)
    except ValueError:
        value = -1
    if value < 0:
        print("--tasks expects no value (the day's three approved tasks) or TOKENS a play day (for example 75), got %r" % text, file=sys.stderr)
        sys.exit(2)
    return int(value) if value == int(value) else value


def parse_obby(text):
    """[I15] --obby-once: 'new' (no value given: OBBY_NEW_PLAYER) or 'MIN:Level:flag+flag,...' (for example
    '10:Easy:first+bronze,40:Medium:first'); exit 2 on a malformed value."""
    if text == "new":
        return list(OBBY_NEW_PLAYER)
    out = []
    for part in text.split(","):
        bits = part.strip().split(":")
        flags = bits[2].split("+") if len(bits) == 3 else []
        if len(bits) != 3 or not bits[0].isdigit() or bits[1] not in OBBY_LEVELS or not flags or any(f not in OBBY_PRIZES for f in flags):
            print("--obby-once expects no value or MIN:Level:flag+flag,... (levels %s; flags %s), got %r" % (
                " ".join(OBBY_LEVELS), " ".join(OBBY_PRIZES), text), file=sys.stderr)
            sys.exit(2)
        out += [(int(bits[0]), bits[1], f) for f in flags]
    return out


def run_obby_rates():
    """[hc-small2] --obby-rates: wins, Tokens and Cloud spins an hour of chained obby wins, each level and pace, for the
    three restart cases ([hc-obbypay2] note: the pay of a "Play again" win). Report only: no target, exit 0."""
    c = obby_config()
    print("Obby earn rates (report only, no target): chained wins of one level, Tokens into Cloud spins at %d" % KNOB_SPIN_TOKENS)
    print("  Config.Match (src/shared/Config.lua): PartyCountdown %s s, IntroCountdown %s s, EndScreenSeconds %s s, TokenBonusOnWin %s, "
          "TokenBonusOnAgain %s" % ((c["PartyCountdown"], c["IntroCountdown"], c["EndScreenSeconds"]) + tuple(
              " / ".join("%s %d" % (lv, c[key][lv]) for lv in OBBY_LEVELS) for key in ("TokenBonusOnWin", "TokenBonusOnAgain"))))
    print("  ASSUMPTIONS: run times and course Tokens = the numbers page's medians (obby_300); a run takes %g of the course's Tokens; "
          "walk back to the portal %g s; Play again tapped %g s into the end screen; the note %g s" % (
              OBBY_COLLECT, OBBY_WALK_S, OBBY_TAP_S, OBBY_NOTE_S))
    print("  wait between two wins: pad %s s (end screen + walk + party countdown + intro), note %s s (tap + note + intro), "
          "instant %s s (tap + intro)" % tuple("%g" % obby_loop("Easy", case)["wait_s"] for case in OBBY_CASES))
    print("  %-8s %-8s %6s %7s %7s | %-27s | %-27s | %-27s | %-10s | %s" % (
        "level", "pace", "run s", "Tokens", "(again)", "pad: wins/h Tokens/h spins/h", "note: wins/h Tokens/h spins/h",
        "instant: wins/h Tokens/h spins/h", "note / pad", "instant / pad"))
    for level in OBBY_LEVELS:
        for pace in OBBY_PACES:
            rows = [obby_loop(level, case, pace) for case in OBBY_CASES]
            print("  %-8s %-8s %6.1f %7.2f %7.2f | %s | %9.2fx | %.2fx" % (
                level, pace, rows[0]["run_s"], rows[0]["tokens_win"], rows[1]["tokens_again_q"],
                " | ".join("%7.1f %9.0f %9.1f" % (x["wins_h"], x["tokens_h"], x["spins_h"]) for x in rows),
                rows[1]["tokens_h"] / rows[0]["tokens_h"], rows[2]["tokens_h"] / rows[0]["tokens_h"]))
    return 0


def parse_obby_chain(text, minutes, day_minutes):
    """[hc-small2] --obby-chain LEVEL:CASE[:PACE] with --obby-minutes under the play day; exit 2 on a malformed value."""
    bits = text.split(":")
    if len(bits) not in (2, 3) or bits[0] not in OBBY_LEVELS or bits[1] not in OBBY_CASES or (len(bits) == 3 and bits[2] not in OBBY_PACES):
        print("--obby-chain expects LEVEL:CASE[:PACE] (levels %s; cases %s; paces %s), got %r" % (
            " ".join(OBBY_LEVELS), " ".join(OBBY_CASES), " ".join(OBBY_PACES), text), file=sys.stderr)
        sys.exit(2)
    if not (0 < minutes < day_minutes):
        print("--obby-minutes expects more than 0 and less than the play day (--day-minutes %d), got %g" % (day_minutes, minutes),
              file=sys.stderr)
        sys.exit(2)
    return tuple(bits)


def main():
    global CASH_MULT, XP_MULT, DAILY, VIP, GRANT, PITY, INDEX, OBBY_ONCE, TASKS, DOUBLE_HOURS, BATTLE_TOKENS, DAY_MINUTES
    global OBBY_CHAIN, OBBY_CHAIN_MINUTES
    ap = argparse.ArgumentParser(description="Nimbus Climb tycoon economy simulation (Phase 5: one Berry Farm, berries, roaming pets)")
    ap.add_argument("--seed", type=int, default=3, help="roulette luck of the timeline player (default 3)")
    ap.add_argument("--runs", type=int, default=3, help="prestige runs in the timeline (default 3)")
    ap.add_argument("--mc", type=int, default=120, help="Monte Carlo players (default 120)")
    ap.add_argument("--mode", choices=["random", "combat", "one"], default="random",
                    help="the timeline player's pets: random rolls, Combat pets only, or one Common pet forever")
    ap.add_argument("--ring", type=float, default=RING_BONUS, help="Champion Ring Cash as a share of garden income (default 0)")
    ap.add_argument("--feed", type=float, default=FEED_INCOME_SHARE, help="unused since Phase 5 (feeding spends berries); kept for old command lines")
    ap.add_argument("--dungeon", type=float, default=DUNGEON_RUNS, help="dungeon runs per minute of play (0.1 = one every 10 min; default 0)")
    ap.add_argument("--cash-mult", type=float, default=CASH_MULT, help="[store] the x2 Cash pass: the Cash credited at the scoop, the Ring and the Dungeon (default 1)")
    ap.add_argument("--xp-mult", type=float, default=XP_MULT, help="[store] the x2 Pet XP pass / potion: the feed XP (default 1; battle XP is sim_battle.lua xpmult=N)")
    ap.add_argument("--daily", action="store_true", help="[store] pay the Config.Daily ladders on the sim clock (day-1 streak cell at DAILY_UNLOCK_MIN = 10 min, after the 10-minute unlock; play tiers at 10..180 min)")
    ap.add_argument("--vip", action="store_true", help="[store] VIP: doubles the Cash / Tokens streak cells of --daily")
    ap.add_argument("--grant", action="append", default=[], metavar="CASH@MIN,TOKENS",
                    help="[store] a one-time grant, e.g. the Sky Trove 2000@3,200 (Cash and Tokens at that minute; Tokens = Cloud spins at 50); repeatable")
    ap.add_argument("--pity", action="store_true", help="[wave 2, I13] the luck meter: a sure top egg on spin 100 / 40 / 50 / 75 of a dry run (Cloud / Storm / Sky / Celestial)")
    ap.add_argument("--index", nargs="?", const=0, type=int, default=None, metavar="SETS",
                    help="[wave 2, I14] the Pet Index: each set's prize at the minute this player finishes it and +1%% Cash a claimed set (cap +7%%); "
                         "SETS = sets already held at minute 0 (default 0; their prizes are not paid again)")
    ap.add_argument("--obby-once", nargs="?", const="new", default=None, metavar="SCHEDULE",
                    help="[wave 2, I15] the one-time obby Tokens: no value = the new player of OBBY_NEW_PLAYER (275 Tokens by minute 90), "
                         "or MIN:Level:flag+flag,... (flags first bronze silver gold); each flag pays once")
    ap.add_argument("--tasks", nargs="?", const="approved", default=None, metavar="TOKENS",
                    help="[wave 2, I5] Sky Tasks: no value = the day's three approved tasks (65-80 Tokens) every play day, or a flat TOKENS a day; "
                         "with --gems: the weekly task's 5 Gems a week")
    ap.add_argument("--double", type=float, default=0.0, metavar="HOURS",
                    help="[wave 2, I4] the hours of each play day inside a Double Rewards window (needs --battle-tokens; default 0)")
    ap.add_argument("--battle-tokens", type=float, default=0.0, metavar="PER_HOUR",
                    help="[wave 2, I4] a stated input: the battle Tokens an hour this player earns (the page's model: 135 new, 516 mid); --double adds HOURS x PER_HOUR a play day")
    ap.add_argument("--day-minutes", type=int, default=DAY_MINUTES, metavar="MIN", help="[wave 2] play minutes in a day for --tasks and --double (default %d)" % DAY_MINUTES)
    ap.add_argument("--obby-chain", default=None, metavar="LEVEL:CASE[:PACE]",
                    help="[hc-small2] report only: chained obby wins of LEVEL (%s) the last --obby-minutes of each play day, the "
                         "kid away from the yard; CASE = the wait between two wins: pad (end screen, walk, the party countdown), note "
                         "(Play again after the 3.5 s note, the game's rule: its wins pay Config's TokenBonusOnAgain), instant (the old solo rule: at once, the full bonus); PACE = the "
                         "runs: %s (default typical); the haul buys Cloud spins at 50" % (" ".join(OBBY_LEVELS), " ".join(OBBY_PACES)))
    ap.add_argument("--obby-minutes", type=float, default=OBBY_CHAIN_MINUTES, metavar="MIN",
                    help="[hc-small2] the minutes of each play day in the --obby-chain (default %g)" % OBBY_CHAIN_MINUTES)
    ap.add_argument("--obby-rates", action="store_true",
                    help="[hc-small2] report only: wins, Tokens and Cloud spins an hour of chained obby wins, each level and pace, "
                         "the three restart cases (read from src/shared/Config.lua); exit 0")
    ap.add_argument("--quiet", action="store_true", help="no purchase-by-purchase timeline")
    ap.add_argument("--check", action="store_true", help="compare with src/shared/TycoonCatalog.lua (lupa) and Validate()")
    ap.add_argument("--migrate5", nargs="?", const=300, type=int, metavar="N",
                    help="Phase 4 homes on their first Phase 5 login: TycoonCatalog.FoldLegacy (default 300)")
    ap.add_argument("--plan", metavar="PNG", help="draw the yard layout of TycoonCatalog.lua")
    ap.add_argument("--gems", action="store_true", help="[lobby-shop] what gems are worth: free gems a day, days per spin, packs, Robux per spin; the balance checks (lupa)")
    args = ap.parse_args()
    if args.obby_rates:
        return run_obby_rates()
    if args.check:
        return run_check()
    if args.gems:
        return run_gems(WEEKLY_GEMS if args.tasks is not None else 0)  # [I5] --gems --tasks: the weekly task's Gems
    if args.migrate5:
        return run_migrate5(args.migrate5)
    if args.plan:
        return run_plan(args.plan)
    # [store] the knobs live in the module constants so run_report's five simulate() calls need no new arguments
    CASH_MULT, XP_MULT, DAILY, VIP = args.cash_mult, args.xp_mult, args.daily, args.vip
    GRANT = [parse_grant(g) for g in args.grant]
    # [held-calls 2.6] the wave-2 knobs, the same way
    if args.index is not None and args.index < 0:
        print("--index expects the number of sets held at minute 0 (0 to %d), got %d" % (len(INDEX_SET_SIZE), args.index), file=sys.stderr)
        sys.exit(2)
    if args.day_minutes < 10:
        print("--day-minutes expects at least 10 minutes, got %d" % args.day_minutes, file=sys.stderr)
        sys.exit(2)
    if args.double < 0 or args.battle_tokens < 0:
        print("--double and --battle-tokens expect 0 or more", file=sys.stderr)
        sys.exit(2)
    if args.double * 60 > args.day_minutes:
        print("--double %g h is longer than the play day (--day-minutes %d)" % (args.double, args.day_minutes), file=sys.stderr)
        sys.exit(2)
    PITY, INDEX, DAY_MINUTES = args.pity, args.index, args.day_minutes
    OBBY_ONCE = parse_obby(args.obby_once) if args.obby_once is not None else None
    TASKS = parse_tasks(args.tasks) if args.tasks is not None else None
    DOUBLE_HOURS, BATTLE_TOKENS = args.double, args.battle_tokens
    if args.obby_chain is not None:  # [hc-small2]
        OBBY_CHAIN = parse_obby_chain(args.obby_chain, args.obby_minutes, args.day_minutes)
        OBBY_CHAIN_MINUTES = args.obby_minutes
    return run_report(args)


if __name__ == "__main__":
    sys.exit(main())
