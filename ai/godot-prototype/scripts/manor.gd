class_name Manor
extends RefCounted

## Everything the manor looks like, and nothing about how it plays.
##
## World owns the floor plan and the colliders; this dresses them. Each piece of
## furniture is modelled to sit inside the collider World gave it, so what you
## can see is what you can bump into.
##
## Coordinates arrive in design units, like the plan, and are converted by `du`.

const CEILING := 3.4
const RAIL := 0.98             # wainscot height
const DOOR_TOP := 2.3

const WALNUT := Color(0.33, 0.19, 0.11)
const MAHOGANY := Color(0.40, 0.16, 0.10)
const OAK := Color(0.52, 0.34, 0.19)
const EBONY := Color(0.13, 0.09, 0.08)
const BRASS := Color(0.83, 0.62, 0.28)
const IRON := Color(0.20, 0.20, 0.23)
const CREAM := Color(0.90, 0.84, 0.70)
const WAX := Color(0.95, 0.90, 0.76)

const BOARDS := 0
const CHECKER := 1
const LOZENGE := 2
const PARQUET := 3
const FLAGS := 4

const PINK := Color(0.50, 0.24, 0.30)
const MINT := Color(0.24, 0.42, 0.36)
const WHITEWASH := Color(0.62, 0.60, 0.54)
const ROCK := Color(0.30, 0.29, 0.31)

## Paper and panelling, floor (pattern, two tints, gloss), and how the room is lit.
const THEME := {
	"Library": {"paper": Color(0.10, 0.24, 0.17), "panel": WALNUT, "floor": [PARQUET, Color(0.46, 0.28, 0.15), Color(0.24, 0.13, 0.07), 0.7], "light": Color(1.0, 0.72, 0.42), "power": 2.6},
	"Dining Room": {"paper": Color(0.40, 0.08, 0.11), "panel": MAHOGANY, "floor": [PARQUET, Color(0.42, 0.22, 0.12), Color(0.22, 0.10, 0.06), 0.8], "light": Color(1.0, 0.70, 0.40), "power": 3.0},
	"Study": {"paper": Color(0.11, 0.17, 0.32), "panel": WALNUT, "floor": [BOARDS, Color(0.40, 0.25, 0.14), Color(0.21, 0.12, 0.07), 0.6], "light": Color(1.0, 0.74, 0.45), "power": 2.3},
	"Conservatory": {"paper": Color(0.40, 0.52, 0.44), "panel": Color(0.62, 0.70, 0.62), "floor": [FLAGS, Color(0.42, 0.44, 0.40), Color(0.24, 0.28, 0.25), 0.3], "light": Color(0.62, 0.82, 1.0), "power": 2.2},
	"The Gallery": {"paper": Color(0.27, 0.13, 0.33), "panel": Color(0.22, 0.12, 0.10), "floor": [BOARDS, Color(0.36, 0.19, 0.11), Color(0.18, 0.09, 0.06), 0.8], "light": Color(1.0, 0.68, 0.40), "power": 2.3},
	"Kitchen": {"paper": Color(0.62, 0.52, 0.34), "panel": Color(0.36, 0.44, 0.42), "floor": [CHECKER, Color(0.66, 0.63, 0.55), Color(0.12, 0.13, 0.15), 0.6], "light": Color(1.0, 0.76, 0.48), "power": 2.8},
	"Scullery": {"paper": Color(0.44, 0.46, 0.42), "panel": Color(0.30, 0.34, 0.36), "floor": [FLAGS, Color(0.36, 0.36, 0.38), Color(0.20, 0.20, 0.23), 0.3], "light": Color(1.0, 0.80, 0.55), "power": 1.6},
	"Entrance Hall": {"paper": Color(0.36, 0.22, 0.10), "panel": MAHOGANY, "floor": [LOZENGE, Color(0.72, 0.68, 0.62), Color(0.09, 0.08, 0.11), 1.0], "light": Color(1.0, 0.73, 0.44), "power": 3.2},
	"Drawing Room": {"paper": Color(0.42, 0.20, 0.30), "panel": Color(0.62, 0.54, 0.44), "floor": [PARQUET, Color(0.50, 0.31, 0.17), Color(0.28, 0.16, 0.09), 0.8], "light": Color(1.0, 0.70, 0.46), "power": 2.4},
	"Billiard Room": {"paper": Color(0.09, 0.26, 0.24), "panel": EBONY, "floor": [BOARDS, Color(0.34, 0.20, 0.12), Color(0.17, 0.09, 0.06), 0.7], "light": Color(1.0, 0.76, 0.46), "power": 2.4},

	# --- the Nursery Wing: pretty colours, gone slightly off ---
	"Night Nursery": {"paper": Color(0.20, 0.24, 0.42), "panel": WHITEWASH, "floor": [BOARDS, Color(0.46, 0.33, 0.22), Color(0.26, 0.17, 0.11), 0.5], "light": Color(1.0, 0.74, 0.50), "power": 2.3, "rug": Color(0.14, 0.18, 0.36)},
	"Schoolroom": {"paper": Color(0.36, 0.38, 0.22), "panel": OAK, "floor": [BOARDS, Color(0.42, 0.28, 0.17), Color(0.22, 0.14, 0.08), 0.5], "light": Color(1.0, 0.78, 0.50), "power": 2.6},
	"Linen Room": {"paper": Color(0.48, 0.46, 0.40), "panel": WHITEWASH, "floor": [CHECKER, Color(0.62, 0.60, 0.56), Color(0.26, 0.32, 0.36), 0.5], "light": Color(1.0, 0.80, 0.56), "power": 2.4},
	"West Passage": {"paper": Color(0.40, 0.14, 0.22), "panel": WALNUT, "floor": [BOARDS, Color(0.36, 0.21, 0.13), Color(0.18, 0.10, 0.07), 0.7], "light": Color(1.0, 0.70, 0.42), "power": 2.2},
	"Playroom": {"paper": PINK, "panel": WHITEWASH, "floor": [PARQUET, Color(0.52, 0.36, 0.22), Color(0.32, 0.20, 0.12), 0.6], "light": Color(1.0, 0.74, 0.50), "power": 3.0, "rug": Color(0.42, 0.14, 0.20)},
	"Toy Theatre": {"paper": Color(0.34, 0.05, 0.10), "panel": EBONY, "floor": [BOARDS, Color(0.30, 0.17, 0.10), Color(0.15, 0.08, 0.05), 0.8], "light": Color(1.0, 0.64, 0.36), "power": 2.8},
	"Back Landing": {"paper": Color(0.32, 0.24, 0.13), "panel": MAHOGANY, "floor": [LOZENGE, Color(0.66, 0.60, 0.52), Color(0.20, 0.08, 0.10), 0.9], "light": Color(1.0, 0.73, 0.44), "power": 3.0, "rug": Color(0.30, 0.05, 0.08)},
	"East Passage": {"paper": Color(0.12, 0.26, 0.30), "panel": WALNUT, "floor": [BOARDS, Color(0.36, 0.21, 0.13), Color(0.18, 0.10, 0.07), 0.7], "light": Color(1.0, 0.70, 0.42), "power": 2.2},
	"Nanny's Room": {"paper": Color(0.34, 0.22, 0.38), "panel": Color(0.56, 0.48, 0.42), "floor": [PARQUET, Color(0.46, 0.29, 0.17), Color(0.26, 0.15, 0.09), 0.7], "light": Color(1.0, 0.70, 0.46), "power": 2.3, "rug": Color(0.24, 0.10, 0.28)},
	"Doll Hospital": {"paper": MINT, "panel": WHITEWASH, "floor": [CHECKER, Color(0.70, 0.70, 0.66), Color(0.18, 0.28, 0.26), 0.7], "light": Color(0.90, 0.92, 0.80), "power": 2.7},
	"Sewing Room": {"paper": Color(0.44, 0.30, 0.14), "panel": OAK, "floor": [BOARDS, Color(0.44, 0.29, 0.17), Color(0.24, 0.14, 0.08), 0.6], "light": Color(1.0, 0.76, 0.48), "power": 2.5, "rug": Color(0.34, 0.16, 0.08)},

	# --- the Cellars: bare stone, so no paper, no panels, no pictures ---
	"Boiler Room": {"stone": true, "paper": Color(0.34, 0.25, 0.22), "panel": ROCK, "floor": [FLAGS, Color(0.30, 0.26, 0.25), Color(0.15, 0.13, 0.13), 0.3], "light": Color(1.0, 0.52, 0.24), "power": 2.6},
	"Root Cellar": {"stone": true, "paper": Color(0.33, 0.31, 0.25), "panel": ROCK, "floor": [FLAGS, Color(0.32, 0.29, 0.23), Color(0.17, 0.15, 0.12), 0.2], "light": Color(1.0, 0.72, 0.40), "power": 2.4},
	"Ice House": {"stone": true, "paper": Color(0.30, 0.38, 0.46), "panel": ROCK, "floor": [FLAGS, Color(0.36, 0.44, 0.52), Color(0.18, 0.24, 0.32), 0.9], "light": Color(0.55, 0.80, 1.0), "power": 2.4},
	"Strongroom": {"stone": true, "paper": Color(0.30, 0.29, 0.34), "panel": ROCK, "floor": [CHECKER, Color(0.38, 0.37, 0.40), Color(0.12, 0.11, 0.14), 0.7], "light": Color(1.0, 0.78, 0.40), "power": 2.4},
	"Crypt": {"stone": true, "paper": Color(0.27, 0.32, 0.31), "panel": ROCK, "floor": [LOZENGE, Color(0.44, 0.46, 0.44), Color(0.12, 0.15, 0.16), 0.5], "light": Color(0.62, 0.90, 0.70), "power": 2.4},
	"Still Room": {"stone": true, "paper": Color(0.36, 0.28, 0.22), "panel": ROCK, "floor": [FLAGS, Color(0.36, 0.28, 0.22), Color(0.18, 0.13, 0.10), 0.4], "light": Color(1.0, 0.70, 0.38), "power": 2.6},
	"Catacombs": {"stone": true, "paper": Color(0.36, 0.33, 0.27), "panel": ROCK, "floor": [FLAGS, Color(0.34, 0.31, 0.26), Color(0.16, 0.14, 0.12), 0.2], "light": Color(0.80, 0.90, 0.55), "power": 2.0},
	"Cellar Steps": {"stone": true, "paper": Color(0.35, 0.31, 0.30), "panel": ROCK, "floor": [FLAGS, Color(0.38, 0.35, 0.34), Color(0.19, 0.17, 0.17), 0.4], "light": Color(1.0, 0.74, 0.46), "power": 2.8},
	"North Tunnel": {"stone": true, "paper": Color(0.30, 0.28, 0.32), "panel": ROCK, "floor": [FLAGS, Color(0.30, 0.28, 0.30), Color(0.15, 0.14, 0.16), 0.5], "light": Color(1.0, 0.66, 0.36), "power": 2.2},
	"South Tunnel": {"stone": true, "paper": Color(0.30, 0.28, 0.32), "panel": ROCK, "floor": [FLAGS, Color(0.30, 0.28, 0.30), Color(0.15, 0.14, 0.16), 0.5], "light": Color(1.0, 0.66, 0.36), "power": 2.2},
	"West Tunnel": {"stone": true, "paper": Color(0.30, 0.28, 0.32), "panel": ROCK, "floor": [FLAGS, Color(0.30, 0.28, 0.30), Color(0.15, 0.14, 0.16), 0.5], "light": Color(1.0, 0.66, 0.36), "power": 2.2},
	"East Tunnel": {"stone": true, "paper": Color(0.30, 0.28, 0.32), "panel": ROCK, "floor": [FLAGS, Color(0.30, 0.28, 0.30), Color(0.15, 0.14, 0.16), 0.5], "light": Color(1.0, 0.66, 0.36), "power": 2.2},
	"Wine Vault": {"stone": true, "paper": Color(0.36, 0.24, 0.24), "panel": ROCK, "floor": [LOZENGE, Color(0.42, 0.34, 0.30), Color(0.20, 0.10, 0.11), 0.5], "light": Color(1.0, 0.68, 0.38), "power": 2.8},
	# --- the Great House, from the bottom up ---
	"Coal Hole": {"stone": true, "paper": Color(0.26, 0.24, 0.25), "panel": ROCK, "floor": [FLAGS, Color(0.24, 0.22, 0.22), Color(0.12, 0.11, 0.11), 0.3], "light": Color(1.00, 0.60, 0.30), "power": 2.2},
	"Lower Stair": {"stone": true, "paper": Color(0.36, 0.32, 0.29), "panel": ROCK, "floor": [FLAGS, Color(0.38, 0.34, 0.31), Color(0.19, 0.17, 0.15), 0.3], "light": Color(1.00, 0.72, 0.42), "power": 2.6},
	"Larder": {"stone": true, "paper": Color(0.38, 0.35, 0.27), "panel": ROCK, "floor": [FLAGS, Color(0.36, 0.33, 0.26), Color(0.18, 0.17, 0.13), 0.3], "light": Color(1.00, 0.76, 0.46), "power": 2.4},
	"Ossuary": {"stone": true, "paper": Color(0.36, 0.36, 0.30), "panel": ROCK, "floor": [LOZENGE, Color(0.34, 0.33, 0.28), Color(0.17, 0.17, 0.14), 0.5], "light": Color(0.78, 0.92, 0.60), "power": 2.4},
	"Long Vault": {"stone": true, "paper": Color(0.31, 0.28, 0.32), "panel": ROCK, "floor": [FLAGS, Color(0.31, 0.28, 0.31), Color(0.15, 0.14, 0.15), 0.3], "light": Color(1.00, 0.66, 0.36), "power": 2.2},
	"Dungeon": {"stone": true, "paper": Color(0.27, 0.30, 0.29), "panel": ROCK, "floor": [FLAGS, Color(0.27, 0.29, 0.28), Color(0.14, 0.14, 0.14), 0.3], "light": Color(0.70, 0.86, 0.62), "power": 2.2},
	"Laboratory": {"stone": true, "paper": Color(0.24, 0.34, 0.30), "panel": ROCK, "floor": [CHECKER, Color(0.40, 0.44, 0.40), Color(0.20, 0.22, 0.20), 0.7], "light": Color(0.55, 1.00, 0.66), "power": 2.6},
	"Buried Chapel": {"stone": true, "paper": Color(0.33, 0.28, 0.38), "panel": ROCK, "floor": [LOZENGE, Color(0.42, 0.38, 0.46), Color(0.21, 0.19, 0.23), 0.6], "light": Color(0.80, 0.66, 1.00), "power": 2.6},
	"Cold Store": {"stone": true, "paper": Color(0.30, 0.38, 0.46), "panel": ROCK, "floor": [FLAGS, Color(0.35, 0.43, 0.50), Color(0.17, 0.21, 0.25), 0.8], "light": Color(0.58, 0.82, 1.00), "power": 2.3},
	"River Gate": {"stone": true, "paper": Color(0.27, 0.33, 0.35), "panel": ROCK, "floor": [FLAGS, Color(0.27, 0.33, 0.34), Color(0.14, 0.17, 0.17), 0.9], "light": Color(0.62, 0.86, 0.92), "power": 2.3},
	"Music Room": {"paper": Color(0.20, 0.14, 0.34), "panel": MAHOGANY, "floor": [PARQUET, Color(0.48, 0.30, 0.17), Color(0.25, 0.16, 0.09), 0.8], "light": Color(1.00, 0.72, 0.42), "power": 2.5, "rug": Color(0.22, 0.10, 0.28)},
	"Smoking Room": {"paper": Color(0.28, 0.13, 0.08), "panel": WALNUT, "floor": [BOARDS, Color(0.38, 0.22, 0.13), Color(0.20, 0.11, 0.07), 0.7], "light": Color(1.00, 0.62, 0.34), "power": 2.3},
	"Great Kitchen": {"paper": Color(0.58, 0.50, 0.36), "panel": Color(0.34, 0.42, 0.40), "floor": [CHECKER, Color(0.66, 0.62, 0.54), Color(0.34, 0.32, 0.28), 0.6], "light": Color(1.00, 0.76, 0.48), "power": 2.8},
	"Ballroom": {"paper": Color(0.52, 0.42, 0.22), "panel": CREAM * 0.7, "floor": [PARQUET, Color(0.58, 0.40, 0.22), Color(0.30, 0.21, 0.11), 1.0], "light": Color(1.00, 0.80, 0.52), "power": 3.2},
	"Servants' Passage": {"paper": Color(0.34, 0.36, 0.30), "panel": OAK, "floor": [BOARDS, Color(0.36, 0.25, 0.16), Color(0.19, 0.13, 0.08), 0.4], "light": Color(1.00, 0.72, 0.42), "power": 2.1},
	"Great Hall": {"paper": Color(0.34, 0.07, 0.10), "panel": MAHOGANY, "floor": [LOZENGE, Color(0.72, 0.68, 0.62), Color(0.37, 0.35, 0.32), 1.0], "light": Color(1.00, 0.72, 0.42), "power": 3.4},
	"Picture Gallery": {"paper": Color(0.12, 0.24, 0.26), "panel": WALNUT, "floor": [BOARDS, Color(0.38, 0.21, 0.12), Color(0.20, 0.11, 0.06), 0.8], "light": Color(1.00, 0.72, 0.42), "power": 2.2},
	"Banquet Hall": {"paper": Color(0.40, 0.10, 0.08), "panel": MAHOGANY, "floor": [PARQUET, Color(0.44, 0.24, 0.13), Color(0.23, 0.12, 0.07), 0.8], "light": Color(1.00, 0.68, 0.38), "power": 3.0},
	"Trophy Room": {"paper": Color(0.14, 0.24, 0.13), "panel": WALNUT, "floor": [BOARDS, Color(0.38, 0.23, 0.13), Color(0.20, 0.12, 0.07), 0.7], "light": Color(1.00, 0.72, 0.42), "power": 2.4, "rug": Color(0.10, 0.20, 0.12)},
	"Winter Garden": {"paper": Color(0.36, 0.50, 0.42), "panel": Color(0.60, 0.70, 0.62), "floor": [FLAGS, Color(0.42, 0.45, 0.40), Color(0.22, 0.23, 0.21), 0.3], "light": Color(0.62, 0.84, 1.00), "power": 2.4},
	"Upper Library": {"paper": Color(0.09, 0.21, 0.18), "panel": WALNUT, "floor": [PARQUET, Color(0.44, 0.27, 0.15), Color(0.23, 0.14, 0.08), 0.7], "light": Color(1.00, 0.72, 0.42), "power": 2.6, "rug": Color(0.10, 0.22, 0.16)},
	"Dressing Room": {"paper": Color(0.46, 0.28, 0.34), "panel": WHITEWASH, "floor": [BOARDS, Color(0.46, 0.31, 0.20), Color(0.24, 0.16, 0.10), 0.6], "light": Color(1.00, 0.74, 0.52), "power": 2.4},
	"Servants' Hall": {"paper": Color(0.44, 0.42, 0.33), "panel": OAK, "floor": [BOARDS, Color(0.42, 0.29, 0.18), Color(0.22, 0.15, 0.09), 0.4], "light": Color(1.00, 0.76, 0.48), "power": 2.4},
	"Blue Parlour": {"paper": Color(0.13, 0.20, 0.40), "panel": WHITEWASH, "floor": [PARQUET, Color(0.48, 0.32, 0.19), Color(0.25, 0.17, 0.10), 0.8], "light": Color(1.00, 0.76, 0.52), "power": 2.5, "rug": Color(0.10, 0.15, 0.34)},
	"Card Room": {"paper": Color(0.38, 0.07, 0.12), "panel": EBONY, "floor": [BOARDS, Color(0.32, 0.18, 0.11), Color(0.17, 0.09, 0.06), 0.8], "light": Color(1.00, 0.68, 0.38), "power": 2.5, "rug": Color(0.30, 0.05, 0.08)},
	"The Landing": {"paper": Color(0.30, 0.10, 0.14), "panel": MAHOGANY, "floor": [PARQUET, Color(0.46, 0.27, 0.15), Color(0.24, 0.14, 0.08), 0.8], "light": Color(1.00, 0.72, 0.42), "power": 3.2},
	"Portrait Room": {"paper": Color(0.22, 0.12, 0.28), "panel": EBONY, "floor": [BOARDS, Color(0.34, 0.19, 0.12), Color(0.18, 0.10, 0.06), 0.8], "light": Color(1.00, 0.72, 0.42), "power": 2.3},
	"Lady's Parlour": {"paper": Color(0.50, 0.30, 0.38), "panel": WHITEWASH, "floor": [PARQUET, Color(0.52, 0.35, 0.21), Color(0.27, 0.18, 0.11), 0.7], "light": Color(1.00, 0.74, 0.52), "power": 2.7, "rug": Color(0.44, 0.18, 0.28)},
	"Museum": {"paper": Color(0.32, 0.28, 0.16), "panel": WALNUT, "floor": [LOZENGE, Color(0.58, 0.53, 0.44), Color(0.30, 0.28, 0.23), 0.8], "light": Color(1.00, 0.80, 0.52), "power": 2.5},
	"East Stair": {"paper": Color(0.16, 0.24, 0.32), "panel": WALNUT, "floor": [BOARDS, Color(0.40, 0.25, 0.15), Color(0.21, 0.13, 0.08), 0.6], "light": Color(1.00, 0.72, 0.42), "power": 2.5},
	"Telescope Room": {"paper": Color(0.10, 0.12, 0.28), "panel": OAK, "floor": [BOARDS, Color(0.40, 0.28, 0.18), Color(0.21, 0.15, 0.09), 0.4], "light": Color(0.72, 0.80, 1.00), "power": 2.4, "rug": Color(0.10, 0.10, 0.26)},
	"West Loft": {"paper": Color(0.34, 0.27, 0.18), "panel": OAK, "floor": [BOARDS, Color(0.40, 0.28, 0.18), Color(0.21, 0.15, 0.09), 0.3], "light": Color(1.00, 0.72, 0.42), "power": 2.2},
	"Sewing Loft": {"paper": Color(0.42, 0.30, 0.20), "panel": OAK, "floor": [BOARDS, Color(0.40, 0.28, 0.18), Color(0.21, 0.15, 0.09), 0.4], "light": Color(1.00, 0.76, 0.48), "power": 2.3, "rug": Color(0.34, 0.18, 0.12)},
	"Box Room": {"paper": Color(0.29, 0.25, 0.20), "panel": OAK, "floor": [BOARDS, Color(0.36, 0.26, 0.17), Color(0.19, 0.14, 0.09), 0.2], "light": Color(1.00, 0.72, 0.42), "power": 2.3},
	"The Rafters": {"paper": Color(0.25, 0.21, 0.18), "panel": WALNUT, "floor": [BOARDS, Color(0.34, 0.24, 0.16), Color(0.18, 0.12, 0.08), 0.3], "light": Color(1.00, 0.66, 0.38), "power": 2.1},
	"Costume Store": {"paper": Color(0.38, 0.10, 0.22), "panel": OAK, "floor": [BOARDS, Color(0.40, 0.28, 0.18), Color(0.21, 0.15, 0.09), 0.4], "light": Color(1.00, 0.70, 0.46), "power": 2.5},
	"Séance Room": {"paper": Color(0.18, 0.07, 0.26), "panel": EBONY, "floor": [BOARDS, Color(0.27, 0.16, 0.13), Color(0.14, 0.08, 0.07), 0.6], "light": Color(0.86, 0.56, 1.00), "power": 2.5, "rug": Color(0.24, 0.06, 0.30)},
	"Clock Loft": {"paper": Color(0.36, 0.30, 0.14), "panel": WALNUT, "floor": [BOARDS, Color(0.40, 0.28, 0.18), Color(0.21, 0.15, 0.09), 0.5], "light": Color(1.00, 0.78, 0.44), "power": 2.5},
	"Bird Loft": {"paper": Color(0.40, 0.42, 0.38), "panel": WHITEWASH, "floor": [BOARDS, Color(0.44, 0.35, 0.25), Color(0.23, 0.18, 0.13), 0.2], "light": Color(0.80, 0.88, 1.00), "power": 2.3},
	"East Loft": {"paper": Color(0.32, 0.22, 0.22), "panel": OAK, "floor": [BOARDS, Color(0.40, 0.28, 0.18), Color(0.21, 0.15, 0.09), 0.3], "light": Color(1.00, 0.72, 0.42), "power": 2.4},
}

var world: World
var plan: FloorPlan             # the storey this is
var root: Node3D                # all of it, standing at that storey's height
var walls: Node3D               # scaled down under the shared-screen camera
var upper: Node3D               # ceilings, lintels, chandeliers: hidden by it
var moon: DirectionalLight3D
var _shell := Sculpt.new()
var _lintels := Sculpt.new()
var _decor := Sculpt.new()
var _lights: Array[OmniLight3D] = []
var _all: Array[OmniLight3D] = []
var _fires: Array = []          # [light, base energy, phase]
var _t := 0.0

func _room_at(p: Vector3) -> String:         # p is on this floor, from its own zero
	return world.room_at(p + Vector3(0, plan.base, 0))

static func du(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(x * Tuning.S, y, z * Tuning.S)

func _init(p_world: World, p_plan: FloorPlan) -> void:
	world = p_world
	plan = p_plan
	root = Node3D.new()
	root.position.y = plan.base
	world.add_child(root)
	walls = Node3D.new()
	upper = Node3D.new()
	root.add_child(walls)
	root.add_child(upper)

func build() -> void:
	_plan_decor()
	_floors()
	for r in plan.walls:
		var c: Vector2 = r.get_center()
		_shell.box(Sculpt.PAINT, du(c.x, c.y, CEILING / 2.0),
			Vector3(r.size.x * Tuning.S, CEILING, r.size.y * Tuning.S), Color(0.10, 0.07, 0.08), 0.004)
	for room in plan.rooms:
		for side in "NSWE":
			_dress(room, side)
	for d in plan.doorways:
		_doorway(d)
	_windows()
	_pictures()
	_sconces()
	_chandeliers()
	for f in plan.plan.fires:
		_fireplace(f[0], f[1], f[2])
	if plan.plan.has("front"):
		_front_door()
	_flights()
	_shell.node(walls)
	_lintels.node(upper)
	_decor.node(walls)
	_ceilings()
	_motes()

# ---------------------------------------------------------------------------
# Shell
# ---------------------------------------------------------------------------

func _plane(at: Vector3, size: Vector2, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else root).add_child(mi)
	return mi

static func shader_mat(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _floors() -> void:
	# Upper floors are as thick as the gap between storeys, and show it at the stairs.
	var thick := 0.2 if plan.index == 0 else Tuning.STOREY - CEILING - 0.04
	for q in FloorPlan.minus(Rect2(0, 0, Tuning.ROOM_W_DU, Tuning.ROOM_H_DU), plan.holes):
		var base := Vis.box(Vector3(q.size.x * Tuning.S, thick, q.size.y * Tuning.S), Color(0.05, 0.03, 0.03))
		base.position = du(q.get_center().x, q.get_center().y, -thick / 2.0 - 0.01)
		root.add_child(base)
	for r in plan.rooms:
		var f: Array = THEME[r.name].floor
		var mat := shader_mat("floor", {"pattern": f[0], "tint_a": f[1], "tint_b": f[2], "gloss": f[3]})
		for q in FloorPlan.minus(r.rect, plan.holes):
			_plane(du(q.get_center().x, q.get_center().y), q.size * Tuning.S, mat)
	for d in plan.doorways:
		var c: Vector2 = (d.rect as Rect2).get_center()
		_plane(du(c.x, c.y), d.rect.size * Tuning.S, shader_mat("floor",
			{"pattern": BOARDS, "tint_a": Color(0.30, 0.17, 0.10), "tint_b": Color(0.15, 0.08, 0.05), "gloss": 0.6}))
	for g in _decor_list("rugs"):
		_plane(du(g[0], g[1], 0.012), Vector2(g[2], g[3]), shader_mat("rug",
			{"size": Vector2(g[2], g[3]), "field": g[4], "trim": g[5]}))

## Position `along` a room's wall, facing into the room: +Z is the way out of the
## wall, +X runs along it, so decor is all modelled facing the same way.
func on_wall(room: String, side: String, along: float) -> Transform3D:
	var r := Rect2()
	for q in plan.rooms:
		if q.name == room:
			r = q.rect
	match side:
		"N": return Transform3D(Basis.IDENTITY, du(along, r.position.y))
		"S": return Transform3D(Basis(Vector3.UP, PI), du(along, r.end.y))
		"W": return Transform3D(Basis(Vector3.UP, PI / 2.0), du(r.position.x, along))
		_: return Transform3D(Basis(Vector3.UP, -PI / 2.0), du(r.end.x, along))

## The stretches of wall this side of a room actually has: Vector2(from, to).
func _runs(room: Dictionary, side: String) -> Array:
	var r: Rect2 = room.rect
	var horiz := side == "N" or side == "S"
	var out: Array = []
	for w in plan.walls:
		var touching := false
		match side:
			"N": touching = absf(w.end.y - r.position.y) < 1.0
			"S": touching = absf(w.position.y - r.end.y) < 1.0
			"W": touching = absf(w.end.x - r.position.x) < 1.0
			"E": touching = absf(w.position.x - r.end.x) < 1.0
		if not touching:
			continue
		var a: float = maxf(w.position.x if horiz else w.position.y, r.position.x if horiz else r.position.y)
		var b: float = minf(w.end.x if horiz else w.end.y, r.end.x if horiz else r.end.y)
		if b - a >= 2.0:
			out.append(Vector2(a, b))
	return out

func _dress(room: Dictionary, side: String) -> void:
	for q in _runs(room, side):
		_panel_run(on_wall(room.name, side, (q.x + q.y) / 2.0), (q.y - q.x) * Tuning.S, THEME[room.name])

func _is_hall(room: String) -> bool:
	for r in plan.rooms:
		if r.name == room:
			return r.get("hall", false)
	return false

var _plan := {}

func _decor_list(what: String) -> Array:
	return _plan.get(what, [])

## What hangs where. A plan can say so itself; otherwise every run of wall is
## filled in turn with windows (outside walls), pictures and sconces, leaving
## room for whatever possessable things already stand against it.
func _plan_decor() -> void:
	const HUNG := ["painting", "mirror", "window"]
	const STOOD := ["shelf", "dresser", "clock", "piano"]
	var given: Dictionary = plan.plan.get("decor", {})
	var clear := func(room: String, side: String, along: float, kinds: Array, gap: float) -> bool:
		var p := on_wall(room, side, along).origin / Tuning.S
		for o in plan.plan.objects:
			if o[0] in kinds and Vector2(o[1], o[2]).distance_to(Vector2(p.x, p.z)) < gap:
				return false
		return true
	if not given.is_empty():
		for what in given:
			_plan[what] = given[what]
			if what in ["sconces", "windows", "pictures"]:
				_plan[what] = given[what].filter(func(q): return clear.call(q[0], q[1], q[2], HUNG, 44.0 if what != "sconces" else 34.0))
		return
	for what in ["sconces", "windows", "pictures", "chandeliers", "rugs"]:
		_plan[what] = []
	var front: Array = plan.plan.get("front", ["", "", 0.0])
	for room in plan.rooms:
		var r: Rect2 = room.rect
		var th: Dictionary = THEME[room.name]
		var stone: bool = th.get("stone", false)
		var n := 0
		for side in "NSWE":
			var outer: bool = {"N": r.position.y < 25.0, "S": r.end.y > 875.0, "W": r.position.x < 25.0, "E": r.end.x > 1575.0}[side]
			for q in _runs(room, side):
				var count := int((q.y - q.x) / 92.0)
				for i in count:
					var along: float = q.x + (q.y - q.x) * (i + 0.5) / count
					n += 1
					if not clear.call(room.name, side, along, HUNG + STOOD, 52.0):
						continue
					if room.name == front[0] and side == front[1] and absf(along - front[2]) < 80.0:
						continue
					var hearth := false
					for f in plan.plan.fires:
						hearth = hearth or (f[0] == room.name and f[1] == side and absf(along - f[2]) < 70.0)
					if hearth:
						continue
					if stone:
						if n % 2 == 0:
							_plan.sconces.append([room.name, side, along])
					elif outer and n % 2 == 1:
						_plan.windows.append([room.name, side, along, 1.1])
					elif n % 3 == 0:
						_plan.sconces.append([room.name, side, along])
					else:
						_plan.pictures.append([room.name, side, along, 1.1 if n % 5 == 0 else 0.75, 0.85 if n % 5 == 0 else 0.95])
		var wide := r.size.x >= r.size.y
		var lamps := maxi(1, roundi(maxf(r.size.x, r.size.y) / (290.0 if room.get("hall", false) else 420.0)))
		for i in lamps:
			var u := (i + 0.5) / lamps
			var at := Vector2(r.position.x + r.size.x * (u if wide else 0.5), r.position.y + r.size.y * (0.5 if wide else u))
			# Not where the stairs come through: over the biggest part of what is left.
			if plan.open_above.any(func(h): return (h as Rect2).grow(30.0).has_point(at)):
				var best := Rect2()
				for q in FloorPlan.minus(r, plan.open_above.map(func(h): return (h as Rect2).grow(20.0))):
					if q.get_area() > best.get_area():
						best = q
				at = best.get_center()
			_plan.chandeliers.append([room.name, at.x, at.y])
		if th.has("rug") and not (plan.holes + plan.open_above).any(func(h): return r.intersects(h)):
			_plan.rugs.append([r.get_center().x, r.get_center().y, r.size.x * Tuning.S * 0.62, r.size.y * Tuning.S * 0.62, th.rug, Maps.GOLD])

func _panel_run(x: Transform3D, len: float, th: Dictionary) -> void:
	var s := _shell
	var panel: Color = th.panel
	var rot := x.basis
	if th.get("stone", false):
		var off := Vector2(x.origin.x + x.origin.z, 0)
		s.sheet(Sculpt.STONE, x * Vector3(-len / 2.0, 0, 0.012), rot.x * len, Vector3.UP * CEILING, rot.z, th.paper, off)
		s.box(Sculpt.STONE, x * Vector3(0, 0.12, 0.05), Vector3(len, 0.24, 0.1), th.paper * 0.75, 0.03, rot)
		s.box(Sculpt.STONE, x * Vector3(0, CEILING - 0.16, 0.07), Vector3(len, 0.2, 0.14), th.paper * 0.9, 0.04, rot)
		var piers := int(len / 2.6)
		for i in piers:
			var lx := -len / 2.0 + len * (i + 1.0) / (piers + 1.0)
			s.box(Sculpt.STONE, x * Vector3(lx, CEILING / 2.0, 0.07), Vector3(0.42, CEILING, 0.14), th.paper * 1.1, 0.03, rot)
			s.box(Sculpt.STONE, x * Vector3(lx, CEILING - 0.42, 0.13), Vector3(0.56, 0.2, 0.26), th.paper * 1.2, 0.05, rot)
		return
	var at := func(lx: float, ly: float, lz: float) -> Vector3: return x * Vector3(lx, ly, lz)
	var kind: int = Sculpt.WOOD if panel.get_luminance() < 0.35 else Sculpt.PAINT
	s.box(kind, at.call(0, RAIL / 2.0, 0.01), Vector3(len, RAIL, 0.03), panel * 0.8, 0.004, rot)
	s.box(kind, at.call(0, 0.11, 0.03), Vector3(len, 0.22, 0.06), panel * 0.7, 0.015, rot)
	s.box(kind, at.call(0, RAIL, 0.04), Vector3(len, 0.07, 0.09), panel * 1.1, 0.02, rot)
	var n := maxi(int(round(len / 0.85)), 1)
	var pitch := len / n
	if pitch > 0.35:
		for i in n:
			s.box(kind, at.call(-len / 2.0 + pitch * (i + 0.5), 0.59, 0.025),
				Vector3(pitch - 0.2, 0.52, 0.04), panel, 0.018, rot)
	s.sheet(Sculpt.PAPER, at.call(-len / 2.0, RAIL, 0.012), rot.x * len,
		Vector3.UP * (CEILING - RAIL), rot.z, th.paper, Vector2(x.origin.x + x.origin.z, 0))
	s.box(kind, at.call(0, CEILING - 0.33, 0.03), Vector3(len, 0.05, 0.05), panel, 0.015, rot)
	s.box(kind, at.call(0, CEILING - 0.13, 0.04), Vector3(len, 0.14, 0.08), panel * 0.9, 0.03, rot)
	s.box(kind, at.call(0, CEILING - 0.04, 0.08), Vector3(len, 0.08, 0.16), panel, 0.03, rot)

func _doorway(d: Dictionary) -> void:
	var r: Rect2 = d.rect
	var c := r.get_center()
	var rot := Basis(Vector3.UP, PI / 2.0) if d.vertical else Basis.IDENTITY
	var span: float = (r.size.y if d.vertical else r.size.x) * Tuning.S
	var deep: float = (r.size.x if d.vertical else r.size.y) * Tuning.S
	var o := du(c.x, c.y)
	for q in [-1.0, 1.0]:
		_shell.box(Sculpt.WOOD, o + rot * Vector3(q * (span / 2.0 + 0.035), DOOR_TOP / 2.0, 0),
			Vector3(0.09, DOOR_TOP, deep + 0.02), WALNUT * 1.7, 0.01, rot)
		for f in [-1.0, 1.0]:
			_shell.box(Sculpt.WOOD, o + rot * Vector3(q * (span / 2.0 + 0.09), DOOR_TOP / 2.0, f * (deep / 2.0 + 0.04)),
				Vector3(0.2, DOOR_TOP, 0.08), WALNUT * 1.1, 0.025, rot)
			_lintels.box(Sculpt.WOOD, o + rot * Vector3(0, DOOR_TOP + 0.1, f * (deep / 2.0 + 0.05)),
				Vector3(span + 0.44, 0.24, 0.11), WALNUT * 1.1, 0.03, rot)
			_lintels.box(Sculpt.WOOD, o + rot * Vector3(0, DOOR_TOP + 0.25, f * (deep / 2.0 + 0.07)),
				Vector3(span + 0.56, 0.07, 0.17), WALNUT, 0.02, rot)
			# The strip of wall over the door takes the paper of the room it faces.
			var face := o + rot * Vector3(0, 0, f * (deep / 2.0 + 0.3))
			var paper: Color = THEME.get(_room_at(face), THEME[plan.rooms[0].name]).paper
			var bare: bool = THEME.get(_room_at(face), {}).get("stone", false)
			_lintels.sheet(Sculpt.STONE if bare else Sculpt.PAPER, o + rot * Vector3(-span / 2.0, DOOR_TOP, f * (deep / 2.0 + 0.008)),
				rot.x * span, Vector3.UP * (CEILING - DOOR_TOP), rot.z * f, paper, Vector2(o.x + o.z, 0))
	_lintels.box(Sculpt.PAINT, o + Vector3(0, (CEILING + DOOR_TOP) / 2.0, 0),
		Vector3(span, CEILING - DOOR_TOP, deep), Color(0.10, 0.07, 0.08), 0.004, rot)

func _ceilings() -> void:
	for r in plan.rooms:
		var c: Vector2 = (r.rect as Rect2).get_center()
		var size: Vector2 = r.rect.size * Tuning.S
		var s := Sculpt.new()
		var o := du(c.x, c.y, CEILING)
		for q in FloorPlan.minus(r.rect, plan.open_above):
			s.sheet(Sculpt.PAINT, du(q.position.x, q.position.y, CEILING), Vector3(q.size.x * Tuning.S, 0, 0),
				Vector3(0, 0, q.size.y * Tuning.S), Vector3.DOWN, Color(0.34, 0.29, 0.25))
		var stone: bool = THEME[r.name].get("stone", false)
		var beams := maxi(int(size.x / 2.2), 1)
		for i in beams:
			var bx: float = r.rect.position.x + r.rect.size.x * (i + 0.5) / beams
			for q in FloorPlan.minus(Rect2(bx - 1, r.rect.position.y, 2, r.rect.size.y), plan.open_above.map(func(h): return (h as Rect2).grow(5.0))):
				s.box(Sculpt.STONE if stone else Sculpt.WOOD, du(bx, q.get_center().y, CEILING - 0.09),
					Vector3(0.36 if stone else 0.22, 0.24 if stone else 0.2, q.size.y * Tuning.S), (THEME[r.name].paper as Color) * 0.9 if stone else WALNUT * 0.8, 0.04)
		if stone or plan.open_above.any(func(h): return (h as Rect2).has_point(c)):
			s.node(upper)
			continue
		# The rose the chandelier hangs from.
		s.lathe(Sculpt.PAINT, o, [Vector2(0.75, 0.0), Vector2(0.7, -0.05), Vector2(0.45, -0.06),
			Vector2(0.3, -0.12), Vector2(0.0, -0.14)], Color(0.45, 0.39, 0.32), 20)
		s.node(upper)

# ---------------------------------------------------------------------------
# Light
# ---------------------------------------------------------------------------

func _omni(at: Vector3, col: Color, energy: float, reach: float, shadow: bool, flicker: bool,
		parent: Node3D = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_size = 0.12
	l.shadow_enabled = shadow
	l.shadow_blur = 1.6
	l.distance_fade_enabled = true
	l.distance_fade_begin = 24.0
	l.distance_fade_shadow = 16.0
	l.distance_fade_length = 6.0
	(parent if parent != null else root).add_child(l)
	_all.append(l)
	if shadow:
		_lights.append(l)
	if flicker:
		_fires.append([l, energy, randf() * 50.0])
	return l

## Rooms at the far end of the house stop costing anything. Not for the shared
## camera, which is further than that from all of them.
func set_distance_fade(on: bool) -> void:
	for l in _all:
		l.distance_fade_enabled = on

## Fancy lighting off drops every room light's shadow, by far the dearest thing here.
func set_shadows(on: bool) -> void:
	for l in _lights:
		l.shadow_enabled = on

func flicker(delta: float) -> void:
	_t += delta
	for f in _fires:
		var t: float = _t + f[2]
		f[0].light_energy = f[1] * (0.90 + 0.07 * sin(t * 7.3) * sin(t * 3.1) + 0.05 * sin(t * 17.0))

static var _flame_mat: ShaderMaterial
static var _flame_mesh: QuadMesh
static var _halo_mat: ShaderMaterial

static func flame(parent: Node3D, at: Vector3, size := 0.16) -> void:
	if _flame_mat == null:
		_flame_mat = shader_mat("flame")
		_flame_mesh = QuadMesh.new()
		_flame_mesh.size = Vector2(0.6, 1.0)
		_flame_mesh.center_offset = Vector3(0, 0.42, 0)
		_halo_mat = shader_mat("soft")
	var f := MeshInstance3D.new()
	f.mesh = _flame_mesh
	f.material_override = _flame_mat
	f.position = at
	f.scale = Vector3.ONE * size
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(f)
	var h := MeshInstance3D.new()
	h.mesh = QuadMesh.new()
	h.material_override = _halo_mat
	h.position = at + Vector3(0, size * 0.4, 0)
	h.scale = Vector3.ONE * size * 5.0
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.set_instance_shader_parameter("tone", Color(1.0, 0.55, 0.2, 0.20))
	parent.add_child(h)

func _candle(s: Sculpt, holder: Node3D, at: Vector3, h := 0.16, lit := true) -> void:
	s.cyl(Sculpt.PAINT, at, 0.022, 0.018, h, WAX, 8)
	s.cyl(Sculpt.METAL, at - Vector3(0, 0.012, 0), 0.045, 0.05, 0.02, BRASS, 10)
	if lit:
		flame(holder, at + Vector3(0, h, 0), 0.13)

func _sconces() -> void:
	for q in _decor_list("sconces"):
		var x := on_wall(q[0], q[1], q[2])
		var at := x * Vector3(0, 1.75, 0.03)
		_decor.lathe(Sculpt.METAL, at, [Vector2(0, 0.0), Vector2(0.075, 0.01), Vector2(0.06, 0.03),
			Vector2(0.03, 0.05), Vector2(0, 0.06)], BRASS, 12, x.basis * Basis(Vector3.RIGHT, PI / 2))
		for k in [-1.0, 1.0]:
			var tip := x * Vector3(0.13 * k, 1.8, 0.16)
			_decor.rod(Sculpt.METAL, at + x.basis.z * 0.04, x * Vector3(0.13 * k, 1.72, 0.16), 0.012, BRASS)
			_decor.rod(Sculpt.METAL, x * Vector3(0.13 * k, 1.72, 0.16), tip, 0.012, BRASS)
			_candle(_decor, walls, tip, 0.12)

func _chandeliers() -> void:
	for q in _decor_list("chandeliers"):
		var th: Dictionary = THEME[q[0]]
		var at := du(q[1], q[2])
		var big: bool = q[0] != "The Gallery" and q[0] != "Scullery" and not _is_hall(q[0])
		var r := 0.52 if big else 0.32
		var y := 2.62
		var s := Sculpt.new()
		s.rod(Sculpt.METAL, at + Vector3(0, y, 0), at + Vector3(0, CEILING - 0.1, 0), 0.012, IRON)
		s.lathe(Sculpt.METAL, at + Vector3(0, y - 0.16, 0), [Vector2(0, 0), Vector2(0.05, 0.03), Vector2(0.03, 0.08),
			Vector2(0.09, 0.15), Vector2(0.04, 0.24), Vector2(0.06, 0.3), Vector2(0, 0.34)], BRASS, 12)
		var arms := 6 if big else 4
		for i in arms:
			var dir := Vector3(sin(TAU * i / arms), 0, cos(TAU * i / arms))
			var tip := at + dir * r + Vector3(0, y, 0)
			s.rod(Sculpt.METAL, at + Vector3(0, y - 0.05, 0), at + dir * r * 0.6 + Vector3(0, y - 0.13, 0), 0.013, BRASS)
			s.rod(Sculpt.METAL, at + dir * r * 0.6 + Vector3(0, y - 0.13, 0), tip, 0.013, BRASS)
			_candle(s, upper, tip, 0.13)
		s.node(upper, Vector3.ZERO, false)
		var share := 0.62 if q[0] == "Dining Room" else 1.0
		_omni(at + Vector3(0, y - 0.35, 0), th.light, th.power * share, 8.5 if big else 6.0, true, true)

func _motes() -> void:
	var p := GPUParticles3D.new()
	p.amount = 420
	p.lifetime = 14.0
	p.preprocess = 14.0
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(Tuning.ROOM_W / 2, 1.4, Tuning.ROOM_H / 2)
	m.gravity = Vector3.ZERO
	m.initial_velocity_min = 0.02
	m.initial_velocity_max = 0.10
	m.spread = 180.0
	m.scale_min = 0.5
	m.scale_max = 1.6
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	q.material = shader_mat("soft")
	(q.material as ShaderMaterial).set_shader_parameter("tone", Color(1, 0.85, 0.6, 0.5))
	p.draw_pass_1 = q
	p.position = Vector3(Tuning.ROOM_W / 2, 1.6, Tuning.ROOM_H / 2)
	p.visibility_aabb = AABB(Vector3(-22, -2, -13), Vector3(44, 5, 26))
	root.add_child(p)

# ---------------------------------------------------------------------------
# Walls: windows, pictures, fireplaces, the front door
# ---------------------------------------------------------------------------

func _windows() -> void:
	for q in _decor_list("windows"):
		_window(on_wall(q[0], q[1], q[2]), q[3], not q[0] in ["Conservatory", "Kitchen", "Scullery", "Playroom", "Linen Room"],
			(THEME[q[0]].paper as Color))

func _window(x: Transform3D, w: float, curtains: bool, tone: Color) -> void:
	var s := _decor
	var rot := x.basis
	var lo := 0.85
	var hi := 2.85
	var h := hi - lo
	var mid := (lo + hi) / 2.0
	# Night outside: a deep blue pane that glows a little, brighter towards the moon.
	s.box(Sculpt.GLOW, x * Vector3(0, mid, 0.02), Vector3(w, h, 0.02), Color(0.16, 0.24, 0.44), 0.002, rot)
	s.ball(Sculpt.GLOW, x * Vector3(w * 0.2, hi - 0.45, 0.028), Vector3(0.13, 0.13, 0.008), Color(0.75, 0.82, 0.95), 14, rot)
	for k in [-1.0, 0.0, 1.0]:
		s.box(Sculpt.WOOD, x * Vector3(k * w / 2, mid, 0.05), Vector3(0.09 if k != 0.0 else 0.045, h + 0.1, 0.09), CREAM * 0.7, 0.012, rot)
	for i in 5:
		var edge := i == 0 or i == 4
		s.box(Sculpt.WOOD, x * Vector3(0, lo + h * i / 4.0, 0.05), Vector3(w + 0.1, 0.10 if edge else 0.035, 0.10 if edge else 0.06), CREAM * 0.7, 0.012, rot)
	s.box(Sculpt.WOOD, x * Vector3(0, lo - 0.05, 0.11), Vector3(w + 0.3, 0.06, 0.2), CREAM * 0.75, 0.02, rot)
	if curtains:
		var cloth := (tone * 1.5).lerp(Color(0.45, 0.08, 0.1), 0.35)
		cloth.a = 1.0
		s.rod(Sculpt.METAL, x * Vector3(-w / 2 - 0.4, hi + 0.12, 0.13), x * Vector3(w / 2 + 0.4, hi + 0.12, 0.13), 0.018, BRASS)
		for k in [-1.0, 1.0]:
			for f in 5:
				# Folds: overlapping tapering columns, gathered at the waist.
				var fx: float = k * (w / 2 + 0.28 - f * 0.085)
				s.lathe(Sculpt.CLOTH, x * Vector3(fx, 0.12, 0.11 + 0.02 * (f % 2)), [Vector2(0.07, 0.0), Vector2(0.06, 0.6),
					Vector2(0.035, 1.05), Vector2(0.05, 1.5), Vector2(0.062, hi - 0.02)], cloth * (0.9 + 0.1 * (f % 2)), 8)
	var patch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w * 1.15, 2.1)
	patch.mesh = pm
	patch.material_override = shader_mat("moonlight")
	patch.transform = x * Transform3D(Basis.IDENTITY, Vector3(0, 0.022, 1.35))
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(patch)
	var glow := _omni(x * Vector3(0, 1.8, 0.7), Color(0.42, 0.56, 1.0), 0.55, 3.6, false, false)
	glow.light_specular = 0.3

func _pictures() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7                       # the same ancestors hang here every night
	for q in _decor_list("pictures"):
		_portrait(on_wall(q[0], q[1], q[2]), q[3], q[4], 1.85, rng)
	if world.map_id() == "manor":
		_portrait(on_wall("Entrance Hall", "S", 810), 1.7, 1.25, 2.55, rng)

func _portrait(x: Transform3D, w: float, h: float, y: float, rng: RandomNumberGenerator) -> void:
	var s := _decor
	var rot := x.basis
	var gilt := BRASS * rng.randf_range(0.75, 1.0)
	s.box(Sculpt.PAINT, x * Vector3(0, y, 0.03), Vector3(w, h, 0.04), Color.from_hsv(rng.randf(), 0.45, 0.13), 0.004, rot)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.METAL, x * Vector3(k * w / 2, y, 0.05), Vector3(0.09, h + 0.09, 0.08), gilt, 0.03, rot)
		s.box(Sculpt.METAL, x * Vector3(0, y + k * h / 2, 0.05), Vector3(w + 0.09, 0.09, 0.08), gilt, 0.03, rot)
		for j in [-1.0, 1.0]:
			s.ball(Sculpt.METAL, x * Vector3(k * w / 2, y + j * h / 2, 0.08), Vector3(0.07, 0.07, 0.035), gilt, 10, rot)
	if w > h:
		# A landscape: hills, a moon, and this house, small.
		var sky := Color(0.22, 0.24, 0.34)
		s.box(Sculpt.PAINT, x * Vector3(0, y + h * 0.12, 0.052), Vector3(w - 0.06, h * 0.72, 0.004), sky, 0.001, rot)
		s.ball(Sculpt.PAINT, x * Vector3(w * 0.27, y + h * 0.3, 0.055), Vector3(0.07, 0.07, 0.006), CREAM, 12, rot)
		s.ball(Sculpt.PAINT, x * Vector3(-w * 0.2, y - h * 0.32, 0.054), Vector3(w * 0.28, h * 0.18, 0.01), Color(0.10, 0.15, 0.10), 14, rot)
		s.ball(Sculpt.PAINT, x * Vector3(w * 0.2, y - h * 0.36, 0.056), Vector3(w * 0.28, h * 0.13, 0.01), Color(0.07, 0.10, 0.08), 14, rot)
		s.box(Sculpt.PAINT, x * Vector3(-w * 0.18, y - h * 0.06, 0.056), Vector3(0.2, 0.16, 0.012), Color(0.05, 0.04, 0.07), 0.002, rot)
		s.box(Sculpt.GLOW, x * Vector3(-w * 0.15, y - h * 0.06, 0.064), Vector3(0.022, 0.03, 0.004), Color(0.8, 0.5, 0.15), 0.001, rot)
		return
	var skin := Color(0.66, 0.60, 0.50).lerp(Color(0.42, 0.50, 0.46), rng.randf())
	var coat := Color.from_hsv(rng.randf(), 0.5, 0.18)
	var k2 := minf(w, h * 0.8)
	s.ball(Sculpt.PAINT, x * Vector3(0, y - h * 0.36, 0.055), Vector3(k2 * 0.36, h * 0.2, 0.02), coat, 14, rot)
	s.ball(Sculpt.PAINT, x * Vector3(0, y + 0.02, 0.06), Vector3(k2 * 0.17, h * 0.2, 0.025), skin, 14, rot)
	s.ball(Sculpt.PAINT, x * Vector3(0, y + h * 0.16, 0.06), Vector3(k2 * 0.2, h * 0.11, 0.028), Color.from_hsv(0.08, 0.4, rng.randf_range(0.05, 0.5)), 12, rot)
	s.box(Sculpt.PAINT, x * Vector3(0, y - h * 0.2, 0.07), Vector3(k2 * 0.16, h * 0.05, 0.02), CREAM, 0.008, rot)
	for e in [-1.0, 1.0]:
		s.ball(Sculpt.GLOW, x * Vector3(e * k2 * 0.065, y + h * 0.05, 0.086), Vector3(0.013, 0.010, 0.006), Color(0.9, 0.75, 0.3), 8, rot)
	if rng.randf() < 0.5:
		s.box(Sculpt.PAINT, x * Vector3(0, y - h * 0.055, 0.086), Vector3(k2 * 0.16, 0.022, 0.012), Color(0.12, 0.08, 0.06), 0.006, rot)

# ---------------------------------------------------------------------------
# Stairs from one storey to the next
# ---------------------------------------------------------------------------

func _flights() -> void:
	for st in world.stairs:
		if st.from == plan.index:
			_flight(st)
		elif st.from + 1 == plan.index:
			_well(st)

func _on_stairs(st: Stairs) -> Node3D:
	var n := Node3D.new()
	var c := st.rect.get_center()
	n.transform = Transform3D(st.facing(), du(c.x, c.y))
	root.add_child(n)
	return n

func _flight(st: Stairs) -> void:
	var n := _on_stairs(st)
	var s := Sculpt.new()
	var c := st.rect.get_center()
	var stone: bool = THEME.get(_room_at(du(c.x, c.y)), {}).get("stone", false)
	var kind := Sculpt.STONE if stone else Sculpt.WOOD
	var tread := ROCK * 1.5 if stone else MAHOGANY * 1.1
	var w := st.width() * Tuning.S
	var l := st.length * Tuning.S
	var steps := 20
	var rise := Tuning.STOREY / steps
	var run := l / steps
	for i in steps:
		var z := -l / 2 + run * (i + 0.5)
		var h := rise * (i + 1)
		s.box(kind, Vector3(0, h / 2, z), Vector3(w - 0.1, h, run), tread * 0.7, 0.004)
		s.box(kind, Vector3(0, h - 0.02, z - 0.02), Vector3(w - 0.06, 0.045, run + 0.04), tread, 0.012)
		if not stone:
			s.box(Sculpt.CLOTH, Vector3(0, h + 0.008, z - 0.02), Vector3(w * 0.55, 0.012, run + 0.04), Color(0.50, 0.05, 0.08), 0.004)
			s.box(Sculpt.CLOTH, Vector3(0, h - rise / 2, z - run / 2 - 0.01), Vector3(w * 0.55, rise, 0.012), Color(0.42, 0.04, 0.07), 0.003)
		for k in [-1.0, 1.0]:
			s.turned(kind, Vector3(k * (w / 2 - 0.09), h, z), 0.82, 0.035, tread * 0.9, 8)
	for k in [-1.0, 1.0]:
		var x: float = k * (w / 2 - 0.09)
		s.rod(kind, Vector3(x, rise + 0.84, -l / 2 + 0.1), Vector3(x, Tuning.STOREY + 0.84, l / 2 - 0.1), 0.05, tread)
		s.box(kind, Vector3(x, 0.6, -l / 2 + 0.05), Vector3(0.2, 1.2, 0.2), tread, 0.025)
		s.ball(Sculpt.GLOW, Vector3(x, 1.32, -l / 2 + 0.05), Vector3.ONE * 0.11, Color(0.95, 0.62, 0.28), 12)
	_omni(Vector3(0, 1.7, -l / 2 - 0.2), Color(1.0, 0.7, 0.4), 1.1, 4.5, false, true, n)
	_omni(Vector3(0, Tuning.STOREY * 0.5 + 1.8, 0), Color(1.0, 0.72, 0.45), 1.0, 5.0, false, true, n)
	s.node(n)

## The hole it comes up through, railed off on the three sides you could fall in by.
func _well(st: Stairs) -> void:
	var n := _on_stairs(st)
	var s := Sculpt.new()
	var c := st.rect.get_center()
	var stone: bool = THEME.get(_room_at(du(c.x, c.y)), {}).get("stone", false)
	var kind := Sculpt.STONE if stone else Sculpt.WOOD
	var wood := ROCK * 1.4 if stone else MAHOGANY
	var w := st.width() * Tuning.S
	var l := st.length * Tuning.S
	var corners := [Vector3(w / 2 - 0.09, 0, l / 2 - 0.05), Vector3(w / 2 - 0.09, 0, -l / 2 + 0.07),
		Vector3(-w / 2 + 0.09, 0, -l / 2 + 0.07), Vector3(-w / 2 + 0.09, 0, l / 2 - 0.05)]
	for i in 3:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i + 1]
		s.rod(kind, a + Vector3(0, 0.95, 0), b + Vector3(0, 0.95, 0), 0.05, wood)
		s.box(kind, (a + b) / 2 + Vector3(0, 0.05, 0), Vector3(absf(a.x - b.x) + 0.12, 0.1, absf(a.z - b.z) + 0.12), wood * 0.8, 0.015)
		var posts := int(a.distance_to(b) / 0.3)
		for j in range(1, posts):
			s.turned(kind, a.lerp(b, j / float(posts)), 0.93, 0.032, wood * 1.15, 8)
	for q in corners:
		s.box(kind, q + Vector3(0, 0.55, 0), Vector3(0.17, 1.1, 0.17), wood, 0.025)
		s.ball(kind, q + Vector3(0, 1.16, 0), Vector3.ONE * 0.09, wood * 1.2, 10)
	s.node(n)

func _fireplace(room: String, side: String, along: float) -> void:
	var x := on_wall(room, side, along)
	var rot := x.basis
	var s := _decor
	var stone := Color(0.50, 0.46, 0.44)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.MARBLE, x * Vector3(k * 0.82, 0.6, 0.15), Vector3(0.32, 1.2, 0.3), stone, 0.03, rot)
		s.box(Sculpt.MARBLE, x * Vector3(k * 0.82, 0.08, 0.16), Vector3(0.4, 0.16, 0.34), stone * 0.9, 0.02, rot)
		s.ball(Sculpt.MARBLE, x * Vector3(k * 0.82, 1.02, 0.31), Vector3(0.09, 0.12, 0.04), stone * 1.1, 10, rot)
	s.box(Sculpt.MARBLE, x * Vector3(0, 1.17, 0.15), Vector3(1.96, 0.28, 0.3), stone, 0.03, rot)
	s.box(Sculpt.MARBLE, x * Vector3(0, 1.35, 0.16), Vector3(2.16, 0.09, 0.40), stone * 1.05, 0.025, rot)
	s.box(Sculpt.PAINT, x * Vector3(0, 0.55, 0.04), Vector3(1.34, 1.1, 0.04), Color(0.03, 0.025, 0.025), 0.004, rot)
	s.box(Sculpt.PAINT, x * Vector3(0, 0.03, 0.2), Vector3(1.34, 0.06, 0.36), Color(0.07, 0.06, 0.06), 0.01, rot)
	for i in 3:
		s.rod(Sculpt.WOOD, x * Vector3(-0.38, 0.12 + 0.07 * (i % 2), 0.10 + 0.07 * i), x * Vector3(0.38, 0.14 + 0.07 * ((i + 1) % 2), 0.12 + 0.05 * i), 0.055, Color(0.10, 0.06, 0.04))
	s.box(Sculpt.GLOW, x * Vector3(0, 0.1, 0.16), Vector3(0.7, 0.05, 0.2), Color(0.55, 0.12, 0.02), 0.02, rot)
	# On the mantel: candles, a skull, somebody's urn.
	_candle(s, walls, x * Vector3(-0.85, 1.4, 0.17), 0.2)
	_candle(s, walls, x * Vector3(0.85, 1.4, 0.17), 0.14)
	s.ball(Sculpt.PAINT, x * Vector3(-0.4, 1.49, 0.18), Vector3(0.085, 0.085, 0.10), CREAM, 12, rot)
	for e in [-1.0, 1.0]:
		s.ball(Sculpt.PAINT, x * Vector3(-0.4 + e * 0.033, 1.49, 0.265), Vector3(0.023, 0.026, 0.02), Color(0.03, 0.02, 0.02), 8, rot)
	s.lathe(Sculpt.METAL, x * Vector3(0.4, 1.4, 0.17), [Vector2(0.05, 0), Vector2(0.03, 0.04), Vector2(0.10, 0.15),
		Vector2(0.06, 0.25), Vector2(0.08, 0.27), Vector2(0.02, 0.33), Vector2(0, 0.35)], BRASS, 12)
	_portrait(x, 0.95, 1.15, 2.3, _seeded(int(along)))
	var f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 0.85)
	qm.center_offset = Vector3(0, 0.42, 0)
	f.mesh = qm
	f.material_override = shader_mat("flame", {"wide": 2.0})
	f.position = x * Vector3(0, 0.1, 0.17)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	walls.add_child(f)
	_omni(x * Vector3(0, 0.55, 0.75), Color(1.0, 0.42, 0.14), 2.4, 5.5, true, true)

static func _seeded(n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = n
	return r

func _front_door() -> void:
	var x := on_wall(plan.plan.front[0], plan.plan.front[1], plan.plan.front[2])
	var rot := x.basis
	var s := _decor
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, x * Vector3(k * 0.56, 1.2, 0.06), Vector3(1.1, 2.4, 0.09), MAHOGANY, 0.015, rot)
		for j in 3:
			s.box(Sculpt.WOOD, x * Vector3(k * 0.56, 0.5 + j * 0.72, 0.11), Vector3(0.74, 0.54, 0.05), MAHOGANY * 1.25, 0.025, rot)
		s.box(Sculpt.WOOD, x * Vector3(k * 1.24, 1.3, 0.1), Vector3(0.24, 2.6, 0.2), WALNUT, 0.03, rot)
		s.ball(Sculpt.METAL, x * Vector3(k * 0.12, 1.1, 0.17), Vector3(0.05, 0.05, 0.05), BRASS, 12)
		s.lathe(Sculpt.METAL, x * Vector3(k * 0.56, 1.55, 0.14), [Vector2(0.06, 0), Vector2(0.085, 0.015), Vector2(0.11, 0),
			Vector2(0.085, -0.015), Vector2(0.06, 0)], BRASS, 14, rot * Basis(Vector3.RIGHT, PI / 2))
	s.box(Sculpt.WOOD, x * Vector3(0, 2.68, 0.12), Vector3(2.9, 0.22, 0.28), WALNUT, 0.04, rot)

# ---------------------------------------------------------------------------
# Furniture: each modelled to fill the collider it stands in
# ---------------------------------------------------------------------------

func furnish(id: String, r: Rect2) -> void:
	var c := r.get_center()
	var w := r.size.x * Tuning.S
	var d := r.size.y * Tuning.S
	var n := Node3D.new()
	n.position = du(c.x, c.y)
	root.add_child(n)
	var s := Sculpt.new()
	match id:
		"library_table": _library_table(s, n, w, d)
		"dining_table": _dining_table(s, n, w, d)
		"desk": _desk(s, n, w, d)
		"planter": _planter(s, n, w, d)
		"counter": _counter(s, n, w, d)
		"island": _island(s, n, w, d)
		"stairs": _stairs(s, n, w, d)
		"hall_table": _hall_table(s, n, w, d)
		"sofa_n": _sofa(s, w, d, 1.0)
		"sofa_s": _sofa(s, w, d, -1.0)
		"billiards": _billiards(s, w, d)
		"hearth": return               # dressed by _fireplace
		_: Props.build(id, s, n, w, d, self)
	s.node(n)

func _table(s: Sculpt, w: float, d: float, h: float, col: Color, legs := 2) -> void:
	s.box(Sculpt.WOOD, Vector3(0, h - 0.035, 0), Vector3(w, 0.07, d), col, 0.02)
	s.box(Sculpt.WOOD, Vector3(0, h - 0.13, 0), Vector3(w - 0.24, 0.14, d - 0.24), col * 0.8, 0.01)
	for i in legs:
		for k in [-1.0, 1.0]:
			s.turned(Sculpt.WOOD, Vector3(lerpf(-w / 2 + 0.16, w / 2 - 0.16, i / float(legs - 1)), 0, k * (d / 2 - 0.16)),
				h - 0.1, 0.075, col * 0.85)

func _chair(s: Sculpt, at: Vector3, yaw: float, wood: Color, seat: Color) -> void:
	var r := Basis(Vector3.UP, yaw)
	s.box(Sculpt.WOOD, at + Vector3(0, 0.42, 0), Vector3(0.44, 0.05, 0.42), wood, 0.015, r)
	s.box(Sculpt.CLOTH, at + Vector3(0, 0.47, 0), Vector3(0.38, 0.07, 0.36), seat, 0.03, r)
	for a in [-1.0, 1.0]:
		s.rod(Sculpt.WOOD, at + r * Vector3(a * 0.18, 0, 0.17), at + r * Vector3(a * 0.18, 0.42, 0.17), 0.022, wood)
		s.rod(Sculpt.WOOD, at + r * Vector3(a * 0.19, 0, -0.22), at + r * Vector3(a * 0.19, 1.12, -0.24), 0.024, wood)
		s.ball(Sculpt.WOOD, at + r * Vector3(a * 0.19, 1.15, -0.24), Vector3(0.035, 0.045, 0.035), wood, 8)
	s.box(Sculpt.CLOTH, at + r * Vector3(0, 0.82, -0.22), Vector3(0.32, 0.4, 0.05), seat, 0.02, r)
	s.box(Sculpt.WOOD, at + r * Vector3(0, 1.08, -0.235), Vector3(0.42, 0.09, 0.05), wood, 0.02, r)

func _book_pile(s: Sculpt, at: Vector3, n: int, rng: RandomNumberGenerator) -> void:
	var y := at.y
	for i in n:
		var h := rng.randf_range(0.03, 0.06)
		var r := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5))
		var col := Color.from_hsv(rng.randf(), 0.6, rng.randf_range(0.2, 0.45))
		s.box(Sculpt.PAINT, Vector3(at.x, y + h / 2, at.z), Vector3(0.26, h, 0.19), col, 0.006, r)
		s.box(Sculpt.PAINT, Vector3(at.x, y + h / 2, at.z) + r * Vector3(0.012, 0, 0), Vector3(0.25, h * 0.7, 0.194), CREAM, 0.002, r)
		y += h

func _lamp(s: Sculpt, n: Node3D, at: Vector3, shade: Color) -> void:
	s.lathe(Sculpt.METAL, at, [Vector2(0.09, 0), Vector2(0.08, 0.02), Vector2(0.02, 0.04), Vector2(0.015, 0.28)], BRASS, 12)
	s.lathe(Sculpt.GLOW, at + Vector3(0, 0.27, 0), [Vector2(0.15, 0), Vector2(0.13, 0.07), Vector2(0.05, 0.12), Vector2(0, 0.125)], shade, 14)
	_omni(at + Vector3(0, 0.2, 0), shade.lerp(Color(1, 0.8, 0.5), 0.6), 0.8, 2.6, false, true, n)

func _library_table(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	var rng := _seeded(3)
	_table(s, w - 0.1, 1.3, 0.78, WALNUT, 3)
	for i in 3:
		for k in [-1.0, 1.0]:
			_chair(s, Vector3(-1.35 + 1.35 * i, 0, k * (d / 2 - 0.28)), 0.0 if k < 0 else PI, WALNUT, Color(0.10, 0.28, 0.18))
	_lamp(s, n, Vector3(-0.8, 0.78, 0), Color(0.12, 0.55, 0.28))
	_lamp(s, n, Vector3(1.1, 0.78, 0), Color(0.12, 0.55, 0.28))
	_book_pile(s, Vector3(-1.7, 0.78, 0.25), 5, rng)
	_book_pile(s, Vector3(0.35, 0.78, -0.35), 3, rng)
	_book_pile(s, Vector3(1.8, 0.78, -0.2), 6, rng)
	for k in [-1.0, 1.0]:       # an open book
		s.box(Sculpt.PAINT, Vector3(0.1 + k * 0.11, 0.80, 0.32), Vector3(0.21, 0.025, 0.28), CREAM, 0.008, Basis(Vector3.BACK, k * 0.12))
	s.ball(Sculpt.PAINT, Vector3(-0.15, 1.02, -0.1), Vector3(0.16, 0.16, 0.16), Color(0.25, 0.42, 0.48), 16)
	s.lathe(Sculpt.METAL, Vector3(-0.15, 0.78, -0.1), [Vector2(0.1, 0), Vector2(0.03, 0.03), Vector2(0.02, 0.08)], BRASS, 12)

func _dining_table(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	_table(s, w - 0.3, 1.1, 0.78, MAHOGANY, 4)
	s.box(Sculpt.CLOTH, Vector3(0, 0.787, 0), Vector3(w - 0.9, 0.012, 0.42), Color(0.72, 0.66, 0.56), 0.004)
	for i in 7:
		var x := lerpf(-w / 2 + 0.75, w / 2 - 0.75, i / 6.0)
		for k in [-1.0, 1.0]:
			_chair(s, Vector3(x, 0, k * (d / 2 - 0.27)), 0.0 if k < 0 else PI, MAHOGANY, Color(0.45, 0.07, 0.10))
			s.lathe(Sculpt.PAINT, Vector3(x, 0.785, k * 0.38), [Vector2(0, 0.004), Vector2(0.08, 0.004), Vector2(0.13, 0.022), Vector2(0.125, 0.028), Vector2(0.075, 0.012), Vector2(0, 0.012)], CREAM, 14)
			s.lathe(Sculpt.METAL, Vector3(x + 0.19, 0.785, k * 0.30), [Vector2(0.035, 0), Vector2(0.008, 0.012), Vector2(0.008, 0.07), Vector2(0.035, 0.11), Vector2(0.03, 0.17)], BRASS, 10)
	for x in [-2.4, 0.0, 2.4]:
		s.lathe(Sculpt.METAL, Vector3(x, 0.79, 0), [Vector2(0.11, 0), Vector2(0.09, 0.025), Vector2(0.025, 0.05), Vector2(0.035, 0.18), Vector2(0.015, 0.3)], BRASS, 12)
		for k in [-1.0, 0.0, 1.0]:
			s.rod(Sculpt.METAL, Vector3(x, 1.0, 0), Vector3(x + k * 0.17, 1.09, 0), 0.011, BRASS)
			_candle(s, n, Vector3(x + k * 0.17, 1.09 + (0.05 if k == 0.0 else 0.0), 0), 0.16)
	# Dinner, some years on.
	s.ball(Sculpt.PAINT, Vector3(-1.2, 0.90, 0), Vector3(0.24, 0.12, 0.15), Color(0.45, 0.22, 0.08), 12)
	s.lathe(Sculpt.METAL, Vector3(-1.2, 0.79, 0), [Vector2(0, 0), Vector2(0.3, 0.0), Vector2(0.34, 0.02), Vector2(0, 0.012)], Color(0.7, 0.7, 0.74), 18)
	for i in 5:
		s.ball(Sculpt.PAINT, Vector3(1.2 + 0.09 * cos(i * 1.26), 0.90, 0.09 * sin(i * 1.26)), Vector3.ONE * 0.06, [Color(0.5, 0.06, 0.06), Color(0.32, 0.42, 0.08), Color(0.6, 0.35, 0.05)][i % 3], 10)
	s.lathe(Sculpt.METAL, Vector3(1.2, 0.79, 0), [Vector2(0.08, 0), Vector2(0.03, 0.03), Vector2(0.17, 0.09), Vector2(0.18, 0.11)], BRASS, 14)

func _desk(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * (w / 2 - 0.45), 0.38, 0.15), Vector3(0.8, 0.7, d - 0.65), WALNUT, 0.02)
		for j in 3:
			s.box(Sculpt.WOOD, Vector3(k * (w / 2 - 0.45), 0.17 + j * 0.22, d / 2 - 0.16), Vector3(0.66, 0.18, 0.03), WALNUT * 1.3, 0.012)
			s.ball(Sculpt.METAL, Vector3(k * (w / 2 - 0.45), 0.17 + j * 0.22, d / 2 - 0.13), Vector3.ONE * 0.025, BRASS, 8)
	s.box(Sculpt.WOOD, Vector3(0, 0.745, 0.15), Vector3(w - 0.05, 0.07, d - 0.45), WALNUT * 1.1, 0.02)
	s.box(Sculpt.CLOTH, Vector3(0, 0.783, 0.15), Vector3(w - 0.9, 0.008, d - 0.9), Color(0.07, 0.20, 0.13), 0.002)
	_chair(s, Vector3(0, 0, -d / 2 + 0.3), 0.0, WALNUT, Color(0.35, 0.14, 0.08))
	_lamp(s, n, Vector3(-1.2, 0.78, 0.1), Color(0.70, 0.42, 0.12))
	var rng := _seeded(9)
	for i in 6:
		s.box(Sculpt.PAINT, Vector3(rng.randf_range(-0.5, 0.6), 0.79 + i * 0.002, rng.randf_range(-0.05, 0.4)), Vector3(0.21, 0.003, 0.29), CREAM, 0.001, Basis(Vector3.UP, rng.randf() * TAU))
	_book_pile(s, Vector3(1.3, 0.78, 0.2), 5, rng)
	s.ball(Sculpt.PAINT, Vector3(0.85, 0.87, 0.0), Vector3(0.085, 0.085, 0.1), CREAM, 12)
	for e in [-1.0, 1.0]:
		s.ball(Sculpt.PAINT, Vector3(0.85 + e * 0.033, 0.87, 0.085), Vector3(0.022, 0.026, 0.02), Color(0.03, 0.02, 0.02), 8)
	_candle(s, n, Vector3(0.62, 0.79, 0.45), 0.09)

func _planter(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	var stone := Color(0.50, 0.52, 0.48)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.MARBLE, Vector3(0, 0.2, k * (d / 2 - 0.12)), Vector3(w, 0.4, 0.24), stone, 0.03)
		s.box(Sculpt.MARBLE, Vector3(k * (w / 2 - 0.12), 0.2, 0), Vector3(0.24, 0.4, d - 0.4), stone, 0.03)
	s.box(Sculpt.PAINT, Vector3(0, 0.15, 0), Vector3(w - 0.3, 0.3, d - 0.3), Color(0.10, 0.07, 0.05), 0.02)
	var rng := _seeded(21)
	for i in 34:
		var at := Vector3(rng.randf_range(-w / 2 + 0.4, w / 2 - 0.4), 0.3, rng.randf_range(-d / 2 + 0.4, d / 2 - 0.4))
		_fern(s, at, rng.randf_range(0.3, 0.6), rng)
	for t in [Vector3(-1.05, 0.3, 0.1), Vector3(1.0, 0.3, -0.25)]:
		var top: Vector3 = t + Vector3(0.12, 1.75, 0.05)
		s.rod(Sculpt.WOOD, t, t + Vector3(0.1, 0.9, 0), 0.07, Color(0.32, 0.22, 0.14))
		s.rod(Sculpt.WOOD, t + Vector3(0.1, 0.88, 0), top, 0.055, Color(0.32, 0.22, 0.14))
		for i in 14:
			var a := TAU * i / 14.0 + rng.randf() * 0.4
			_frond(s, top, a, rng.randf_range(0.7, 1.25), Color(0.13, 0.36, 0.14))
	for i in 9:       # mushrooms that light themselves
		var at := Vector3(rng.randf_range(-w / 2 + 0.4, w / 2 - 0.4), 0.3, d / 2 - rng.randf_range(0.32, 0.6))
		s.cyl(Sculpt.PAINT, at, 0.02, 0.015, 0.1, CREAM, 8)
		s.lathe(Sculpt.GLOW, at + Vector3(0, 0.09, 0), [Vector2(0.065, 0), Vector2(0.05, 0.04), Vector2(0, 0.06)], Color(0.10, 0.62, 0.55), 10)
	_omni(Vector3(0, 0.75, d / 2 - 0.1), Color(0.25, 0.95, 0.85), 0.7, 3.0, false, true, n)

func _frond(s: Sculpt, at: Vector3, a: float, l: float, col: Color) -> void:
	var dir := Vector3(sin(a), 0, cos(a))
	var side := Vector3(dir.z, 0, -dir.x)
	var steps := 7
	var prev := at
	var was := 0.012
	for i in steps:
		var t := (i + 1) / float(steps)
		var p := at + dir * l * t + Vector3.UP * l * (0.55 * sin(t * 2.4) - 0.62 * t * t)
		var wide := 0.0 if i == steps - 1 else l * 0.095 * pow(sin(t * PI), 0.7) + 0.004
		var up := side.cross(p - prev).normalized()
		if up.y < 0.0:
			up = -up
		# Two halves folded along the midrib, so light catches one of them.
		for k in [-1.0, 1.0]:
			var fold := Vector3.UP * 0.35
			var e0: Vector3 = prev + (side * k + fold) * was
			var e1: Vector3 = p + (side * k + fold) * wide
			for f in [1.0, -1.0]:
				s.quad(Sculpt.LEAF, [prev + up * 0.001 * f, e0 + up * 0.001 * f, e1 + up * 0.001 * f, p + up * 0.001 * f],
					((up - side * k * 0.4) * f).normalized(), col * (0.75 + 0.4 * t))
		prev = p
		was = wide

func _fern(s: Sculpt, at: Vector3, l: float, rng: RandomNumberGenerator) -> void:
	var col := Color(0.12, 0.34, 0.15).lerp(Color(0.30, 0.42, 0.12), rng.randf())
	for i in 9:
		_frond(s, at, TAU * i / 9.0 + rng.randf(), l * rng.randf_range(0.7, 1.0), col)

func _counter(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	var paint := Color(0.30, 0.40, 0.38)
	s.box(Sculpt.PAINT, Vector3(-0.05, 0.36, 0), Vector3(w - 0.1, 0.72, d), paint, 0.02)
	s.box(Sculpt.MARBLE, Vector3(0, 0.75, 0), Vector3(w, 0.07, d + 0.02), Color(0.62, 0.60, 0.56), 0.02)
	for i in 8:
		var z := lerpf(-d / 2 + 0.42, d / 2 - 0.42, i / 7.0)
		if i == 3 or i == 4:
			continue
		s.box(Sculpt.PAINT, Vector3(w / 2 - 0.09, 0.36, z), Vector3(0.04, 0.56, 0.68), paint * 1.25, 0.015)
		s.ball(Sculpt.METAL, Vector3(w / 2 - 0.05, 0.5, z + 0.24), Vector3.ONE * 0.025, BRASS, 8)
	# The range, still lit.
	s.box(Sculpt.METAL, Vector3(0.0, 0.39, 0), Vector3(w + 0.02, 0.78, 1.7), IRON, 0.03)
	s.box(Sculpt.GLOW, Vector3(w / 2 + 0.01, 0.3, -0.35), Vector3(0.02, 0.22, 0.45), Color(0.75, 0.22, 0.04), 0.004)
	for j in 4:
		s.rod(Sculpt.METAL, Vector3(w / 2 + 0.03, 0.18, -0.53 + j * 0.12), Vector3(w / 2 + 0.03, 0.42, -0.53 + j * 0.12), 0.012, IRON)
	s.box(Sculpt.METAL, Vector3(w / 2 + 0.01, 0.35, 0.4), Vector3(0.03, 0.42, 0.55), IRON * 1.4, 0.01)
	s.cyl(Sculpt.METAL, Vector3(-0.4, 0.78, 0), 0.13, 0.13, 2.7, IRON, 12)
	for p in [[0.1, -0.45, 0.2, 0.2, Color(0.72, 0.36, 0.18)], [0.15, 0.4, 0.16, 0.26, IRON * 1.3]]:
		s.lathe(Sculpt.METAL, Vector3(p[0], 0.78, p[1]), [Vector2(p[2] * 0.9, 0), Vector2(p[2], 0.03), Vector2(p[2], p[3]), Vector2(p[2] * 1.06, p[3] + 0.01), Vector2(p[2] * 0.7, p[3] + 0.05), Vector2(0, p[3] + 0.07)], p[4], 16)
	_omni(Vector3(w / 2 + 0.4, 0.4, -0.3), Color(1.0, 0.45, 0.15), 1.1, 3.0, false, true, n)
	# Jars along the back.
	var rng := _seeded(5)
	for i in 7:
		var z := (-d / 2 + 0.3 + i * 0.28) if i < 4 else (d / 2 - 0.3 - (i - 4) * 0.3)
		var h := rng.randf_range(0.15, 0.3)
		s.lathe(Sculpt.PAINT, Vector3(-0.35, 0.785, z), [Vector2(0.08, 0), Vector2(0.09, 0.03), Vector2(0.09, h), Vector2(0.05, h + 0.03), Vector2(0.06, h + 0.05), Vector2(0, h + 0.07)], Color.from_hsv(rng.randf(), 0.35, 0.6), 12)

func _island(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	_table(s, w - 0.05, d - 0.1, 0.78, OAK, 3)
	s.box(Sculpt.WOOD, Vector3(0, 0.22, 0), Vector3(w - 0.5, 0.05, d - 0.5), OAK * 0.8, 0.01)
	for i in 5:
		s.lathe(Sculpt.METAL, Vector3(-1.4 + i * 0.7, 0.245, 0.2 * (i % 2)), [Vector2(0.18, 0), Vector2(0.2, 0.04), Vector2(0.2, 0.18), Vector2(0.17, 0.2), Vector2(0, 0.24)], [IRON, Color(0.72, 0.36, 0.18)][i % 2] * 1.1, 14)
	# A pumpkin with opinions.
	for i in 9:
		var a := TAU * i / 9.0
		s.ball(Sculpt.PAINT, Vector3(1.2 + cos(a) * 0.11, 0.97, sin(a) * 0.11), Vector3(0.15, 0.19, 0.15), Color(0.85, 0.36, 0.06), 10)
	s.rod(Sculpt.PAINT, Vector3(1.2, 1.12, 0), Vector3(1.24, 1.24, 0.02), 0.025, Color(0.20, 0.30, 0.10))
	for e in [-1.0, 1.0]:
		s.ball(Sculpt.GLOW, Vector3(1.2 + e * 0.09, 1.02, 0.235), Vector3(0.04, 0.045, 0.03), Color(1.0, 0.55, 0.08), 8)
	s.box(Sculpt.GLOW, Vector3(1.2, 0.90, 0.25), Vector3(0.2, 0.04, 0.03), Color(1.0, 0.55, 0.08), 0.01)
	_omni(Vector3(1.2, 1.05, 0.5), Color(1.0, 0.55, 0.15), 0.8, 2.2, false, true, n)
	s.box(Sculpt.WOOD, Vector3(-0.9, 0.80, 0.2), Vector3(0.7, 0.04, 0.42), OAK * 1.25, 0.01)
	s.box(Sculpt.METAL, Vector3(-0.8, 0.835, 0.2), Vector3(0.3, 0.012, 0.06), Color(0.75, 0.76, 0.8), 0.004, Basis(Vector3.UP, 0.5))
	for i in 4:
		s.ball(Sculpt.PAINT, Vector3(-1.05 + i * 0.08, 0.86, 0.1 + 0.05 * (i % 2)), Vector3(0.045, 0.04, 0.045), Color(0.55, 0.10, 0.08), 8)
	s.lathe(Sculpt.PAINT, Vector3(0.1, 0.78, -0.4), [Vector2(0.1, 0), Vector2(0.22, 0.1), Vector2(0.24, 0.14), Vector2(0.21, 0.12), Vector2(0, 0.03)], Color(0.40, 0.50, 0.62), 16)

func _stairs(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	var steps := 9
	var rise := 2.05 / steps
	var run := (d - 0.12) / steps
	for i in steps:
		var z := -d / 2 + run * (i + 0.5) + 0.06
		var h := rise * (i + 1)
		s.box(Sculpt.WOOD, Vector3(0, h / 2, z), Vector3(w - 0.5, h, run), MAHOGANY * 0.8, 0.006)
		s.box(Sculpt.WOOD, Vector3(0, h, z - 0.02), Vector3(w - 0.44, 0.045, run + 0.05), MAHOGANY * 1.1, 0.014)
		s.box(Sculpt.CLOTH, Vector3(0, h + 0.028, z - 0.02), Vector3(2.2, 0.014, run + 0.05), Color(0.50, 0.05, 0.08), 0.005)
		s.box(Sculpt.CLOTH, Vector3(0, h - rise / 2, z - run / 2 - 0.012), Vector3(2.2, rise, 0.014), Color(0.42, 0.04, 0.07), 0.004)
		s.rod(Sculpt.METAL, Vector3(-1.13, h - rise + 0.045, z - run / 2 - 0.03), Vector3(1.13, h - rise + 0.045, z - run / 2 - 0.03), 0.011, BRASS)
		for k in [-1.0, 1.0]:
			s.turned(Sculpt.WOOD, Vector3(k * (w / 2 - 0.13), h, z), 0.72, 0.04, CREAM * 0.75, 8)
	for k in [-1.0, 1.0]:
		var x: float = k * (w / 2 - 0.13)
		s.box(Sculpt.WOOD, Vector3(x, 0.55, -d / 2 + 0.12), Vector3(0.22, 1.1, 0.22), MAHOGANY, 0.025)
		s.box(Sculpt.WOOD, Vector3(x, 1.12, -d / 2 + 0.12), Vector3(0.28, 0.07, 0.28), MAHOGANY * 1.2, 0.02)
		s.ball(Sculpt.GLOW, Vector3(x, 1.28, -d / 2 + 0.12), Vector3.ONE * 0.13, Color(0.95, 0.62, 0.28), 14)
		_omni(Vector3(x, 1.35, -d / 2 - 0.05), Color(1.0, 0.7, 0.4), 0.9, 3.2, false, true, n)
		var a := Vector3(x, 1.0, -d / 2 + 0.15)
		var b := Vector3(x, 2.05 + 0.76, d / 2 - 0.1)
		s.rod(Sculpt.WOOD, a, b, 0.05, MAHOGANY)
		s.box(Sculpt.WOOD, Vector3(x, 0.5, 0), Vector3(0.12, 1.0, d - 0.2), MAHOGANY * 0.7, 0.01)

func _hall_table(s: Sculpt, n: Node3D, w: float, d: float) -> void:
	var sq := Vector3(w / 2.0, 1.0, d / 2.0)
	s.lathe(Sculpt.MARBLE, Vector3.ZERO, [Vector2(0, 0.72), Vector2(0.98, 0.72), Vector2(1.0, 0.75), Vector2(0.98, 0.785), Vector2(0, 0.785)], Color(0.30, 0.24, 0.27), 28, Basis.IDENTITY, sq)
	s.lathe(Sculpt.WOOD, Vector3.ZERO, [Vector2(0.55, 0), Vector2(0.5, 0.07), Vector2(0.2, 0.12), Vector2(0.14, 0.25), Vector2(0.26, 0.42), Vector2(0.14, 0.6), Vector2(0.4, 0.72)], MAHOGANY, 18)
	s.lathe(Sculpt.PAINT, Vector3(0, 0.785, 0), [Vector2(0.09, 0), Vector2(0.17, 0.12), Vector2(0.15, 0.25), Vector2(0.07, 0.33), Vector2(0.10, 0.38)], Color(0.16, 0.30, 0.48), 18)
	var rng := _seeded(12)
	for i in 11:
		var a := TAU * i / 11.0
		var tip := Vector3(sin(a) * rng.randf_range(0.12, 0.34), rng.randf_range(1.45, 1.75), cos(a) * rng.randf_range(0.12, 0.34))
		s.rod(Sculpt.LEAF, Vector3(sin(a) * 0.04, 1.15, cos(a) * 0.04), tip, 0.008, Color(0.16, 0.30, 0.12), 5)
		for p in 5:
			var b := TAU * p / 5.0
			s.ball(Sculpt.LEAF, tip + Vector3(sin(b) * 0.05, 0.0, cos(b) * 0.05), Vector3(0.045, 0.018, 0.045), Color(0.62, 0.10, 0.14) if i % 3 else CREAM, 6)
	_candle(s, n, Vector3(0.7, 0.79, 0.2), 0.2)
	_candle(s, n, Vector3(0.62, 0.79, 0.32), 0.12)
	_candle(s, n, Vector3(-0.7, 0.79, -0.2), 0.16)

## Low backed on purpose: books have to be able to pass over it.
func _sofa(s: Sculpt, w: float, d: float, facing: float) -> void:
	var velvet := Color(0.36, 0.12, 0.26)
	s.box(Sculpt.WOOD, Vector3(0, 0.13, 0), Vector3(w - 0.1, 0.1, d - 0.12), WALNUT, 0.03)
	for i in 3:
		s.box(Sculpt.CLOTH, Vector3((i - 1) * (w - 0.5) / 3.0, 0.27, 0.08 * facing), Vector3((w - 0.55) / 3.0, 0.2, d - 0.32), velvet * 1.15, 0.06)
	s.box(Sculpt.CLOTH, Vector3(0, 0.36, -facing * (d / 2 - 0.12)), Vector3(w - 0.1, 0.38, 0.22), velvet, 0.09)
	for k in [-1.0, 1.0]:
		s.cyl(Sculpt.CLOTH, Vector3(k * (w / 2 - 0.13), 0.42, -d / 2 + 0.05), 0.12, 0.12, d - 0.1, velvet, 14, Basis(Vector3.RIGHT, PI / 2))
		s.box(Sculpt.CLOTH, Vector3(k * (w / 2 - 0.13), 0.28, 0), Vector3(0.18, 0.24, d - 0.12), velvet * 0.9, 0.03)
		s.box(Sculpt.CLOTH, Vector3(k * (w / 2 - 0.5), 0.44, -facing * 0.1), Vector3(0.36, 0.13, 0.32), BRASS * 0.75, 0.06, Basis(Vector3.UP, k * 0.35))
		for j in [-1.0, 1.0]:
			s.turned(Sculpt.WOOD, Vector3(k * (w / 2 - 0.16), 0, j * (d / 2 - 0.16)), 0.12, 0.05, WALNUT, 8)

func _billiards(s: Sculpt, w: float, d: float) -> void:
	var h := 0.78
	s.box(Sculpt.WOOD, Vector3(0, h - 0.16, 0), Vector3(w, 0.24, d), MAHOGANY, 0.03)
	s.box(Sculpt.CLOTH, Vector3(0, h - 0.035, 0), Vector3(w - 0.3, 0.04, d - 0.3), Color(0.05, 0.36, 0.18), 0.004)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(0, h, k * (d / 2 - 0.09)), Vector3(w, 0.09, 0.18), MAHOGANY * 1.2, 0.025)
		s.box(Sculpt.WOOD, Vector3(k * (w / 2 - 0.09), h, 0), Vector3(0.18, 0.09, d), MAHOGANY * 1.2, 0.025)
		for j in [-1.0, 1.0]:
			s.turned(Sculpt.WOOD, Vector3(k * (w / 2 - 0.25), 0, j * (d / 2 - 0.25)), h - 0.26, 0.15, MAHOGANY)
		for j in [-1.0, 0.0, 1.0]:
			s.cyl(Sculpt.PAINT, Vector3(j * (w / 2 - 0.17), h + 0.03, k * (d / 2 - 0.17)), 0.065, 0.065, 0.02, Color(0.01, 0.01, 0.01), 14)
	var cols := [Color(0.85, 0.65, 0.08), Color(0.10, 0.16, 0.6), Color(0.7, 0.06, 0.06), Color(0.3, 0.08, 0.4), Color(0.85, 0.35, 0.05), Color(0.05, 0.35, 0.15), Color(0.03, 0.03, 0.04)]
	var i := 0
	for row in 4:
		for q in row + 1:
			s.ball(Sculpt.MARBLE, Vector3(0.45 + row * 0.095, h + 0.035, (q - row / 2.0) * 0.105), Vector3.ONE * 0.05, cols[i % 7], 12)
			i += 1
	s.ball(Sculpt.MARBLE, Vector3(-0.7, h + 0.035, 0.12), Vector3.ONE * 0.05, CREAM, 12)
	s.rod(Sculpt.WOOD, Vector3(-1.2, h + 0.08, 0.75), Vector3(0.4, h + 0.06, 0.5), 0.016, OAK * 1.3)
