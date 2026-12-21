extends RefCounted
## All tunable numbers live here.
## Everything marked PROVISIONAL is a prototype default chosen for Stage 1,
## NOT an established Omegaverse rule. Change freely while balancing.

# --- World layout (pixels, viewport is 1152x648) ---
const TERRITORY = Rect2(24, 124, 788, 500)
const PLAYER_SPEED = 210.0
const PLAYER_RADIUS = 14.0
const INTERACT_RANGE = 52.0          # measured from the edge of the object to the player centre

# --- Resources (PROVISIONAL) ---
const RESOURCE_CHARGES = 3           # gathers before a node is depleted
# Environmental respawn: a used-up node regrows on its own after this many seconds.
# Trees and grass regrow slowly. A felled tree also gives 1 leaf. (PROVISIONAL ~1 minute)
const RESPAWN_SECONDS = {"wood": 60.0, "grass": 60.0, "leaves": 60.0}
const INVENTORY_CAP_PER_TYPE = 1000000  # effectively unlimited: Ronin can carry as much of anything as he likes
const INVENTORY_CAP_WOOD = 1000000

static func inventory_cap(item: String) -> int:
	return INVENTORY_CAP_WOOD if item == "wood" else INVENTORY_CAP_PER_TYPE
const GATHER_OBJECTIVE_AMOUNT = 6    # "gather materials" objective: total items gathered

# --- Farming (PROVISIONAL) ---
const CROP_GROW_SECONDS = 12.0

# --- Nest (PROVISIONAL) ---
const NEST_RADIUS = 46.0
const NEST_COST = {"wood": 8, "grass": 6, "leaves": 10}   # leaves: 10 so each felled tree's leaf = 10% of the leaf section; total needed for 100%
const NEST_MILESTONE_STEP = 25       # visual upgrade every 25%

# --- Happiness / influence (PROVISIONAL stand-ins) ---
const HAPPINESS_PER_NEST_PERCENT = 0.9   # nest 100% -> 90 happiness
const HAPPINESS_CROP_BONUS = 10.0        # first harvest adds +10
const INFLUENCE_FROM_HAPPINESS = 0.8     # influence = happiness * 0.8 (stand-in only)
# Future link (NOT implemented): pack happiness needs a much higher threshold than
# individual happiness and only exists in multiplayer.
const PACK_HAPPINESS_THRESHOLD_FUTURE = 95.0

# --- Scent (PROVISIONAL) ---
const SCENT_UNLOCK_NEST_PERCENT = 50.0   # provisional unlock threshold
const SCENT_BASE_RANGE = 160.0
const SCENT_RANGE_PER_INFLUENCE = 3.0    # extra visible range per influence point
const POSTS_TO_MARK = 4

# --- Pastel palette ---
const COL_BG = Color("f7e7ed")
const COL_GRASS = Color("cfebd6")
const COL_SPECKLE = Color("b6dcc1")
const COL_BORDER = Color("a18aca")
const COL_SOIL = Color("d8b8a8")
const COL_TEXT = Color("5b4b66")
const COL_PINK = Color("f4a6c0")
const COL_LAVENDER = Color("a18aca")
const COL_MINT = Color("9fdcb5")

# Trader (PROVISIONAL, not in the original design docs: direct item swaps, unlimited stock, no coins).
const SHOP_POS = Vector2(688, 292)      # bottom-centre of the shop building
const TRADER_POS = Vector2(702, 322)    # where the trader stands (feet)
const TRADE_OFFERS = [
	{"give": "wood", "amount": 5, "get": "leaves", "gain": 1},
	{"give": "grass", "amount": 4, "get": "leaves", "gain": 1},
]

# ---- Scouts (PROVISIONAL, version 1: not final game-balance rules) ----
const SCOUT_FIRST_VISIT_SECONDS = 30.0
const SCOUT_VISIT_GAP_MIN = 75.0         # seconds between visits (random in this range)
const SCOUT_VISIT_GAP_MAX = 140.0
const SCOUT_WALK_SPEED = 95.0
const SCOUT_TALK_RANGE = 95.0            # scout starts talking when this close to Ronin
const SCOUT_APPROACH_GIVE_UP = 45.0      # seconds before an unreachable scout gives up and leaves
const SCOUT_TALK_TIMEOUT = 25.0          # seconds without an answer before the scout wanders off
const SCOUT_MAX_EXCHANGES = 5            # a scout wraps the conversation up after this many exchanges
const SCOUT_RETURN_CHANCE = 0.5          # chance a visitor is a scout we have met before
const SCOUT_PERSONALITY_WEIGHTS = {"hostile": 30, "neutral": 35, "friendly": 35}
const SCOUT_BASE_MOOD = {"hostile": -40, "neutral": 0, "friendly": 40}   # mood a personality starts/returns to
const SCOUT_BIAS = {"hostile": -10, "neutral": 0, "friendly": 10}        # small constant pull of the personality
const SCOUT_FRIENDLY_AT = 15.0           # score >= this: acts Friendly. score <= -this: Hostile. In between: Neutral
const SCOUT_SWING_CHANCE = 0.18          # chance of a random mood swing after an exchange (never twice in a row)
const SCOUT_SWING_MIN = 25
const SCOUT_SWING_MAX = 55
const SCOUT_OFFER_CHANCE = {"hostile": 0.25, "neutral": 0.35, "friendly": 0.5}   # chance a scout proposes a trade after Engage
const SCOUT_FRIENDLY_RATE = 1.25         # friendly scouts give a bit more, hostile a bit less
const SCOUT_HOSTILE_RATE = 0.75
# What Ronin gives -> what the scout gives (before the attitude rate is applied)
const SCOUT_TRADES = [
	{"give": "wood", "amount": 4, "get": "grass", "gain": 4},
	{"give": "grass", "amount": 4, "get": "wood", "gain": 3},
	{"give": "leaves", "amount": 1, "get": "wood", "gain": 4},
	{"give": "crops", "amount": 1, "get": "leaves", "gain": 2},
	{"give": "crops", "amount": 1, "get": "wood", "gain": 4},
]
# [mood change, relationship change] for each event, by the scout's CURRENT attitude
const SCOUT_EFFECTS = {
	"engage":        {"hostile": [30, 5],   "neutral": [18, 3],  "friendly": [8, 2]},
	"trade_accept":  {"hostile": [70, 35],  "neutral": [40, 25], "friendly": [25, 15]},
	"trade_decline": {"hostile": [-10, -5], "neutral": [-25, -8], "friendly": [-70, -25]},
	"negotiate_ok":  {"hostile": [3, 2],    "neutral": [3, 2],   "friendly": [3, 2]},
	"negotiate_fail": {"hostile": [-8, -2], "neutral": [-8, -2], "friendly": [-8, -2]},
	"dismiss":       {"hostile": [-5, 0],   "neutral": [-5, 0],  "friendly": [-10, -3]},
	"ignore":        {"hostile": [-30, -10], "neutral": [-50, -15], "friendly": [-60, -20]},
	"timeout":       {"hostile": [-10, -3], "neutral": [-10, -3], "friendly": [-10, -3]},
}
