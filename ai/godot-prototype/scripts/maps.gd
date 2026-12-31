class_name Maps
extends RefCounted

## Every floor plan in the game, as data. World builds whichever one it is told
## to; adding a map means adding an entry here and nothing else.
##
## All coordinates are design units (1600 x 900, 40 to the metre), +X right and
## +Z down the page. A wall is 24 thick and named by its near edge.
##
##   walls_h      [z, from_x, to_x, [doorway x spans]]
##   walls_v      [x, from_z, to_z, [doorway z spans]]
##   furniture    [rect, height, model]     solid, not possessable
##   objects      [kind, x, z, facing in degrees, extra]
##                facing: 0 out of a north wall, 180 south, 90 west, -90 east
##   doors        [x, z, across a north-south wall?, doorway width]
##   storeys      instead of all that: one such plan for each floor, bottom to top,
##                with "stairs" [{from, rect, up}] between them. "up" is the way you
##                climb. Spawns and the body are then Vector3(x, floor, z).
##   decor        optional; without it the walls are dressed automatically
##
## The rule every plan is drawn to (ai/notes/Manor Design.md): a trap only
## threatens the body if the body has to walk past it. So corridors are lined,
## rooms have their middles taken up, and every room has two ways out.
## scenes/maptest.tscn checks each one for sealed or empty rooms.

const ORDER := ["manor", "nursery", "cellars", "great"]

const TABLE := 0.78             # stops books: cover
const LOW := 0.40               # body only; books pass over
const TALL := 1.30

const CRIMSON := Color(0.36, 0.04, 0.07)
const GOLD := Color(0.78, 0.56, 0.24)

static func get_map(id: String) -> Dictionary:
	return DATA.get(id, DATA["manor"])

## A house's floors, bottom to top. One with a single floor is its own.
static func storeys(map: Dictionary) -> Array:
	return map.get("storeys", [map])

static func room_count(id: String) -> int:
	return storeys(get_map(id)).reduce(func(n, f): return n + f.rooms.size(), 0)

const DATA := {
	#       0         430      900    1180        1576
	#       +---------+--------+------+-----------+  24
	#       | LIBRARY | DINING | STUDY|CONSERVATRY|
	#       +---[]----+--[]----+-[]---+----[]-----+  360     [] = doorway
	#       |              THE GALLERY            |
	#       +--[]--+-[]-+-[]--[]-+--[]--+---[]----+  500
	#       |KITCHEN|SCU| ENTRANCE |DRAWING|BILLRD|
	#       +-------+---+----------+-------+------+  876
	"manor": {
		"name": "The Old Manor",
		"blurb": "One long gallery with the whole house hanging off it.",
		"rooms": [
			{"name": "Library", "rect": Rect2(24, 24, 406, 336)},
			{"name": "Dining Room", "rect": Rect2(454, 24, 446, 336)},
			{"name": "Study", "rect": Rect2(924, 24, 256, 336)},
			{"name": "Conservatory", "rect": Rect2(1204, 24, 372, 336)},
			{"name": "The Gallery", "rect": Rect2(24, 384, 1552, 116)},
			{"name": "Kitchen", "rect": Rect2(24, 524, 376, 352)},
			{"name": "Scullery", "rect": Rect2(424, 524, 136, 352)},
			{"name": "Entrance Hall", "rect": Rect2(584, 524, 446, 352)},
			{"name": "Drawing Room", "rect": Rect2(1054, 524, 276, 352)},
			{"name": "Billiard Room", "rect": Rect2(1354, 524, 222, 352)},
		],
		"walls_h": [
			[360, 24, 1576, [Vector2(150, 240), Vector2(600, 690), Vector2(1010, 1100), Vector2(1330, 1420)]],
			[500, 24, 1576, [Vector2(120, 210), Vector2(470, 545), Vector2(700, 790), Vector2(850, 940),
				Vector2(1150, 1240), Vector2(1430, 1510)]],
		],
		"walls_v": [
			[430, 24, 384, [Vector2(120, 210)]],
			[900, 24, 384, [Vector2(230, 320)]],
			[1180, 24, 384, [Vector2(100, 190)]],
			[400, 500, 876, [Vector2(700, 780)]],
			[560, 500, 876, [Vector2(760, 840)]],
			[1030, 500, 876, [Vector2(560, 650)]],
			[1330, 500, 876, [Vector2(620, 710)]],
		],
		"furniture": [
			[Rect2(140, 150, 180, 90), TABLE, "library_table"],
			# The long table: the room's whole job is to deny the middle.
			[Rect2(520, 150, 320, 80), TABLE, "dining_table"],
			[Rect2(990, 140, 140, 70), TABLE, "desk"],
			[Rect2(1320, 140, 160, 110), LOW, "planter"],
			[Rect2(24, 560, 61, 260), TABLE, "counter"],
			[Rect2(150, 660, 170, 90), TABLE, "island"],
			[Rect2(700, 762, 220, 114), TALL, "stairs"],
			[Rect2(760, 620, 100, 70), TABLE, "hall_table"],
			# Low, so books cross the room even when the body cannot.
			[Rect2(1075, 560, 120, 40), LOW, "sofa_n"],
			[Rect2(1075, 800, 120, 40), LOW, "sofa_s"],
			[Rect2(1400, 655, 120, 100), TABLE, "billiards"],
			[Rect2(24, 240, 12, 80), TALL, "hearth"],
			[Rect2(1318, 745, 12, 80), TALL, "hearth"],
		],
		"fires": [["Library", "W", 280.0], ["Drawing Room", "E", 785.0]],
		"objects": [
			# The Gallery: the fastest way across, and the most watched.
			["box", 300, 410], ["clock", 745, 408], ["box", 980, 474], ["box", 1270, 410],
			["shelf", 1562, 442, -90], ["rug", 440, 446, 90], ["window", 24, 442, 90],
			["painting", 1210, 384, 0],
			# North range
			["shelf", 110, 35], ["shelf", 300, 35], ["doll", 395, 300], ["mirror", 24, 120, 90, "red"],
			["shelf", 520, 35], ["dishes", 790, 62], ["box", 640, 325], ["painting", 900, 120, -90],
			["shelf", 960, 35], ["lamp", 950, 325], ["chair", 1150, 250, -90],
			["candle", 1250, 62], ["mirror", 1240, 360, 180, "blue"],
			# South range
			["box", 115, 700], ["mirror", 110, 876, 180, "blue"], ["dresser", 330, 535],
			["barrel", 492, 640], ["clock", 612, 600, 90], ["box", 980, 720], ["painting", 1030, 740, -90],
			["shelf", 1316, 700, -90], ["piano", 1280, 568], ["chair", 1420, 575], ["mirror", 1576, 640, -90, "red"],
		],
		"doors": [
			[442, 165, true, 90.0],     # Library <-> Dining, cuts the north loop
			[645, 372, false, 90.0],    # Dining off the Gallery
			[1042, 605, true, 90.0],    # Hall <-> Drawing, cuts the south-east loop
			[572, 800, true, 80.0],     # the Scullery service door
		],
		"spawns": [Vector2(200, 200), Vector2(1400, 200), Vector2(200, 800), Vector2(1480, 820),
			Vector2(760, 120), Vector2(1050, 200), Vector2(900, 640), Vector2(1200, 800)],
		"body": Vector2(820, 575),
		"front": ["Entrance Hall", "S", 640.0],
		"decor": {
			"rugs": [
				[230, 195, 6.6, 4.4, Color(0.10, 0.20, 0.14), GOLD],
				[680, 190, 10.2, 4.2, CRIMSON, GOLD],
				[1055, 185, 4.8, 3.6, Color(0.08, 0.13, 0.30), GOLD],
				[800, 442, 37.0, 1.7, CRIMSON, GOLD],
				[810, 640, 6.4, 4.0, CRIMSON, GOLD],
				[1192, 700, 5.2, 4.2, Color(0.30, 0.14, 0.26), Color(0.85, 0.70, 0.52)],
				[1460, 705, 4.8, 4.6, Color(0.05, 0.20, 0.18), GOLD],
			],
			"sconces": [
				["The Gallery", "N", 275], ["The Gallery", "N", 480], ["The Gallery", "N", 860],
				["The Gallery", "N", 1150], ["The Gallery", "N", 1470], ["The Gallery", "S", 260],
				["The Gallery", "S", 640], ["The Gallery", "S", 1080], ["The Gallery", "S", 1390],
				["Library", "S", 90], ["Library", "S", 290], ["Dining Room", "S", 545], ["Dining Room", "S", 760],
				["Study", "S", 960], ["Study", "S", 1140], ["Entrance Hall", "N", 645], ["Entrance Hall", "N", 985],
				["Drawing Room", "N", 1090], ["Drawing Room", "N", 1290], ["Billiard Room", "N", 1390],
				["Kitchen", "N", 260], ["Scullery", "N", 445],
			],
			"chandeliers": [["Library", 230, 195], ["Dining Room", 600, 190], ["Dining Room", 760, 190],
				["Study", 1055, 185], ["Conservatory", 1395, 195], ["The Gallery", 130, 442],
				["The Gallery", 440, 442], ["The Gallery", 800, 442], ["The Gallery", 1120, 442],
				["The Gallery", 1450, 442], ["Kitchen", 235, 700], ["Scullery", 490, 700],
				["Entrance Hall", 810, 640], ["Drawing Room", 1192, 700], ["Billiard Room", 1460, 705]],
			"windows": [
				["Library", "N", 205, 1.1], ["Dining Room", "N", 620, 1.1], ["Dining Room", "N", 710, 1.1],
				["Study", "N", 1080, 1.1], ["Conservatory", "N", 1310, 1.9], ["Conservatory", "N", 1400, 1.9],
				["Conservatory", "N", 1490, 1.9], ["Conservatory", "E", 110, 1.9], ["Conservatory", "E", 210, 1.9],
				["The Gallery", "W", 442, 1.1], ["Kitchen", "S", 200, 1.1], ["Kitchen", "S", 310, 1.1],
				["Scullery", "S", 490, 0.9], ["Entrance Hall", "S", 975, 1.1], ["Drawing Room", "S", 1135, 1.1],
				["Billiard Room", "S", 1465, 1.1], ["Billiard Room", "E", 780, 1.1],
			],
			"pictures": [
				["Library", "W", 120, 0.8, 1.0], ["Library", "E", 290, 0.7, 0.9], ["Dining Room", "W", 290, 0.8, 1.0],
				["Dining Room", "E", 120, 1.2, 0.9], ["Dining Room", "S", 490, 0.7, 0.9], ["Dining Room", "S", 840, 0.7, 0.9],
				["Study", "W", 110, 0.8, 1.0], ["Study", "E", 290, 0.7, 0.9],
				["The Gallery", "N", 85, 0.7, 0.9], ["The Gallery", "N", 375, 1.2, 0.9], ["The Gallery", "N", 545, 0.7, 0.9],
				["The Gallery", "N", 930, 0.9, 1.1], ["The Gallery", "N", 1210, 0.8, 1.0], ["The Gallery", "S", 330, 0.8, 1.0],
				["The Gallery", "S", 410, 0.7, 0.9], ["The Gallery", "S", 1020, 0.8, 1.0], ["The Gallery", "S", 1310, 1.1, 0.85],
				["Entrance Hall", "E", 740, 0.9, 1.1], ["Entrance Hall", "W", 690, 0.8, 1.0], ["Entrance Hall", "N", 820, 0.8, 1.0],
				["Drawing Room", "W", 750, 0.9, 1.1], ["Billiard Room", "W", 800, 0.8, 1.0], ["Billiard Room", "E", 640, 1.2, 0.85],
			],
		},
	},

	#       24     400  540       1036  1176      1576
	#       +--------+--+----------+--+---------+  24
	#       | NIGHT  |W | PLAYROOM |E |  NANNY  |
	#       | NURSERY[] []        [] [] 'S ROOM |
	#       +--[]----+P +---[]-----+P +-----[]--+  288
	#       | SCHOOL-[]A[]  TOY   []A[]  DOLL   |
	#       | ROOM   |S | THEATRE  |S | HOSPITAL|
	#       +----[]--+S +-[]-------+S +-[]------+  588
	#       | LINEN  [] []  BACK   [] [] SEWING |
	#       | ROOM   |  | LANDING  |  |  ROOM   |
	#       +--------+--+----------+--+---------+  876
	"nursery": {
		"name": "The Nursery Wing",
		"blurb": "Two long passages, rooms strung between them, and a great many dolls.",
		"rooms": [
			{"name": "Night Nursery", "rect": Rect2(24, 24, 376, 264)},
			{"name": "Schoolroom", "rect": Rect2(24, 312, 376, 276)},
			{"name": "Linen Room", "rect": Rect2(24, 612, 376, 264)},
			{"name": "West Passage", "rect": Rect2(424, 24, 116, 852), "hall": true},
			{"name": "Playroom", "rect": Rect2(564, 24, 472, 264)},
			{"name": "Toy Theatre", "rect": Rect2(564, 312, 472, 276)},
			{"name": "Back Landing", "rect": Rect2(564, 612, 472, 264)},
			{"name": "East Passage", "rect": Rect2(1060, 24, 116, 852), "hall": true},
			{"name": "Nanny's Room", "rect": Rect2(1200, 24, 376, 264)},
			{"name": "Doll Hospital", "rect": Rect2(1200, 312, 376, 276)},
			{"name": "Sewing Room", "rect": Rect2(1200, 612, 376, 264)},
		],
		"walls_v": [
			[400, 24, 876, [Vector2(110, 200), Vector2(400, 490), Vector2(690, 780)]],
			[540, 24, 876, [Vector2(150, 240), Vector2(405, 495), Vector2(660, 750)]],
			[1036, 24, 876, [Vector2(70, 160), Vector2(405, 495), Vector2(740, 830)]],
			[1176, 24, 876, [Vector2(110, 200), Vector2(400, 490), Vector2(690, 780)]],
		],
		"walls_h": [
			[288, 24, 400, [Vector2(60, 150)]], [588, 24, 400, [Vector2(270, 360)]],
			[288, 564, 1036, [Vector2(755, 845)]], [588, 564, 1036, [Vector2(600, 690)]],
			[288, 1200, 1576, [Vector2(1440, 1530)]], [588, 1200, 1576, [Vector2(1230, 1320)]],
		],
		"furniture": [
			[Rect2(170, 125, 110, 60), LOW, "horse"],
			[Rect2(130, 395, 180, 110), TABLE, "school_desks"],
			[Rect2(150, 700, 140, 90), TABLE, "hampers"],
			[Rect2(715, 110, 110, 80), TABLE, "blocks"],
			[Rect2(925, 175, 70, 60), TALL, "dollhouse"],
			[Rect2(705, 415, 190, 60), TALL, "puppets"],
			[Rect2(600, 768, 190, 108), TALL, "stairs"],
			[Rect2(1320, 56, 120, 40), LOW, "sofa_n"],
			[Rect2(1340, 160, 90, 60), TABLE, "hall_table"],
			[Rect2(1295, 415, 190, 70), TABLE, "workbench"],
			[Rect2(1315, 715, 150, 70), TABLE, "sewing"],
			[Rect2(1564, 170, 12, 80), TALL, "hearth"],
		],
		"fires": [["Nanny's Room", "E", 210.0]],
		"objects": [
			["doll", 90, 90, 45], ["mirror", 24, 230, 90, "red"], ["lamp", 370, 55], ["chair", 330, 235, 180],
			["shelf", 100, 577, 180], ["chair", 90, 350, 45], ["painting", 24, 450, 90], ["doll", 360, 340, -45],
			["dresser", 110, 623], ["box", 345, 835], ["mirror", 24, 830, 90, "blue"],
			["window", 482, 24, 0], ["clock", 436, 255, 90], ["rug", 482, 520, 0], ["painting", 540, 330, -90],
			["shelf", 690, 35], ["doll", 620, 85, 30], ["dishes", 870, 60], ["doll", 975, 255, 180],
			["piano", 978, 352], ["candle", 600, 350], ["doll", 960, 550, 180],
			["box", 595, 640], ["painting", 860, 612, 0], ["window", 1005, 876, 180],
			["window", 1118, 24, 0], ["clock", 1164, 330, -90], ["rug", 1118, 560, 180], ["chair", 1118, 850, 180],
			["dresser", 1280, 35], ["lamp", 1235, 255], ["mirror", 1576, 75, -90, "blue"],
			["doll", 1540, 350, -45], ["box", 1535, 555], ["painting", 1400, 588, 180],
			["dresser", 1480, 623], ["chair", 1290, 810], ["mirror", 1576, 760, -90, "red"], ["doll", 1545, 845, -135],
		],
		"doors": [
			[552, 195, true, 90.0], [412, 445, true, 90.0], [1048, 785, true, 90.0], [1485, 300, false, 90.0],
		],
		"spawns": [Vector2(200, 220), Vector2(1400, 260), Vector2(200, 830), Vector2(1400, 830),
			Vector2(800, 240), Vector2(300, 540), Vector2(1250, 540), Vector2(800, 540)],
		"body": Vector2(860, 690),
		"front": ["Back Landing", "S", 900.0],
	},

	#       24     352 376    788 812   1224 1248  1576
	#       +--------+----------+---------+---------+  24
	#       | BOILER [] ICE    [] STRONG- []  CRYPT |
	#       | ROOM   | HOUSE    | ROOM    |         |
	#       |        +---[]-----+----[]---+         |  182
	#       |        |      NORTH TUNNEL  |         |
	#       |        [] W +----[]-----+ E []        |  306
	#       +---[]---+    []  WINE    []  +---[]----+  430
	#       |  ROOT  [] T |  VAULT    | T [] STILL  |
	#       | CELLAR |    +----[]-----+   |  ROOM   |  570
	#       |        |      SOUTH TUNNEL  |         |
	#       |        +---[]---------[]----+         |  694
	#       |        [] CATACOMBS[] STEPS []        |
	#       +--------+----------+---------+---------+  876
	"cellars": {
		"name": "The Cellars",
		"blurb": "A ring of tunnels around a wine vault. Barrels love a straight line.",
		"rooms": [
			{"name": "Boiler Room", "rect": Rect2(24, 24, 328, 406)},
			{"name": "Root Cellar", "rect": Rect2(24, 454, 328, 422)},
			{"name": "Ice House", "rect": Rect2(376, 24, 412, 158)},
			{"name": "Strongroom", "rect": Rect2(812, 24, 412, 158)},
			{"name": "Crypt", "rect": Rect2(1248, 24, 328, 406)},
			{"name": "Still Room", "rect": Rect2(1248, 454, 328, 422)},
			{"name": "Catacombs", "rect": Rect2(376, 718, 412, 158)},
			{"name": "Cellar Steps", "rect": Rect2(812, 718, 412, 158)},
			{"name": "North Tunnel", "rect": Rect2(376, 206, 848, 100), "hall": true},
			{"name": "South Tunnel", "rect": Rect2(376, 594, 848, 100), "hall": true},
			{"name": "West Tunnel", "rect": Rect2(376, 306, 100, 288), "hall": true},
			{"name": "East Tunnel", "rect": Rect2(1124, 306, 100, 288), "hall": true},
			{"name": "Wine Vault", "rect": Rect2(500, 330, 600, 240)},
		],
		"walls_v": [
			[352, 24, 876, [Vector2(70, 150), Vector2(330, 410), Vector2(500, 580), Vector2(760, 840)]],
			[1224, 24, 876, [Vector2(70, 150), Vector2(330, 410), Vector2(500, 580), Vector2(760, 840)]],
			[788, 24, 182, [Vector2(60, 140)]], [788, 718, 876, [Vector2(760, 840)]],
			[476, 306, 594, [Vector2(405, 495)]], [1100, 306, 594, [Vector2(405, 495)]],
		],
		"walls_h": [
			[430, 24, 352, [Vector2(150, 240)]], [430, 1248, 1576, [Vector2(1370, 1460)]],
			[182, 376, 1224, [Vector2(520, 610), Vector2(970, 1060)]],
			[694, 376, 1224, [Vector2(520, 610), Vector2(970, 1060)]],
			[306, 500, 1100, [Vector2(755, 845)]], [570, 500, 1100, [Vector2(755, 845)]],
		],
		"furniture": [
			[Rect2(120, 170, 130, 90), TALL, "boiler"], [Rect2(36, 330, 80, 70), LOW, "coal"],
			[Rect2(140, 620, 120, 80), TABLE, "crates"],
			[Rect2(645, 75, 90, 50), TABLE, "ice"], [Rect2(900, 72, 110, 50), TABLE, "gold"],
			[Rect2(1360, 125, 110, 54), TABLE, "tomb"], [Rect2(1360, 265, 110, 54), TABLE, "tomb"],
			[Rect2(1370, 610, 120, 90), TALL, "still"], [Rect2(425, 775, 70, 50), LOW, "bones"],
			[Rect2(990, 790, 150, 86), TALL, "stairs"],
			[Rect2(580, 372, 130, 26), TALL, "wine_rack"], [Rect2(580, 502, 130, 26), TALL, "wine_rack"],
			[Rect2(890, 372, 130, 26), TALL, "wine_rack"], [Rect2(890, 502, 130, 26), TALL, "wine_rack"],
			[Rect2(762, 425, 76, 50), TABLE, "crates"],
		],
		"fires": [],
		"objects": [
			["shelf", 180, 35], ["lamp", 320, 45], ["mirror", 24, 110, 90, "red"], ["barrel", 300, 300],
			["barrel", 80, 500], ["barrel", 310, 840], ["box", 80, 820], ["chair", 300, 480, 180], ["painting", 24, 660, 90],
			["box", 420, 55], ["doll", 745, 45, -45], ["candle", 500, 60],
			["clock", 835, 52, 90], ["box", 850, 155], ["mirror", 1170, 24, 0, "green"],
			["candle", 1285, 55], ["doll", 1540, 60, -90], ["painting", 1410, 24, 0], ["mirror", 1576, 330, -90, "red"], ["box", 1290, 395],
			["shelf", 1290, 465], ["barrel", 1540, 490], ["lamp", 1280, 850], ["dishes", 1530, 760], ["dresser", 1430, 865, 180],
			["doll", 745, 745, -135], ["box", 640, 850], ["mirror", 410, 876, 180, "green"], ["candle", 400, 740],
			["barrel", 850, 750], ["chair", 1190, 735, 180],
			["barrel", 410, 256], ["painting", 800, 206, 0], ["rug", 900, 256, 90],
			["clock", 660, 682, 180], ["barrel", 1190, 644], ["rug", 700, 644, -90], ["painting", 860, 694, 180],
			["box", 400, 560], ["chair", 1200, 340, -90],
			["dishes", 535, 360], ["barrel", 540, 545], ["doll", 1065, 360, -90], ["chair", 1060, 545, 180],
		],
		"doors": [
			[364, 370, true, 80.0], [1236, 540, true, 80.0], [800, 318, false, 90.0], [1015, 706, false, 90.0],
		],
		"spawns": [Vector2(200, 350), Vector2(1400, 380), Vector2(200, 780), Vector2(1400, 780),
			Vector2(600, 100), Vector2(1100, 100), Vector2(600, 800), Vector2(800, 550)],
		"body": Vector2(925, 780),
		"front": ["Cellar Steps", "S", 930.0],
	},

	# Four storeys, bottom to top, standing on top of each other. Stairs take up
	# the same spot on the floor they leave and the one they reach, so whatever is
	# on either has to keep clear of both.
	"great": {
		"name": "The Great House",
		"blurb": "Four floors and forty rooms. The living take the stairs; the dead go through the ceiling.",
		"stairs": [
			{"from": 0, "rect": Rect2(90, 294, 240, 110), "up": "E"},      # Lower Stair -> Smoking Room
			{"from": 0, "rect": Rect2(1280, 766, 230, 110), "up": "W"},    # River Gate -> Winter Garden
			{"from": 1, "rect": Rect2(725, 400, 150, 240), "up": "N"},     # Great Hall -> the Landing
			{"from": 1, "rect": Rect2(100, 766, 240, 110), "up": "E"},     # Great Kitchen -> Servants' Hall
			{"from": 2, "rect": Rect2(120, 324, 240, 110), "up": "E"},     # Dressing Room -> West Loft
			{"from": 2, "rect": Rect2(1220, 564, 240, 110), "up": "W"},    # East Stair -> East Loft
		],
		"storeys": [
			{
				"floor": "Cellars",
				"rooms": [
					{"name": "Coal Hole", "rect": Rect2(24, 24, 396, 246)},
					{"name": "Lower Stair", "rect": Rect2(24, 294, 396, 246)},
					{"name": "Larder", "rect": Rect2(24, 564, 396, 312)},
					{"name": "Ossuary", "rect": Rect2(444, 24, 712, 256)},
					{"name": "Long Vault", "rect": Rect2(444, 304, 712, 120), "hall": true},
					{"name": "Dungeon", "rect": Rect2(444, 448, 344, 428)},
					{"name": "Laboratory", "rect": Rect2(812, 448, 344, 428)},
					{"name": "Buried Chapel", "rect": Rect2(1180, 24, 396, 276)},
					{"name": "Cold Store", "rect": Rect2(1180, 324, 396, 236)},
					{"name": "River Gate", "rect": Rect2(1180, 584, 396, 292)},
				],
				"walls_v": [
					[420, 24, 876, [Vector2(100, 190), Vector2(330, 410), Vector2(640, 730)]],
					[788, 424, 876, [Vector2(600, 690)]],
					[1156, 24, 876, [Vector2(100, 190), Vector2(330, 410), Vector2(640, 730)]],
				],
				"walls_h": [
					[270, 24, 420, [Vector2(338, 402)]], [540, 24, 420, [Vector2(180, 270)]],
					[280, 444, 1156, [Vector2(560, 650), Vector2(950, 1040)]],
					[424, 444, 1156, [Vector2(600, 690), Vector2(900, 990)]],
					[300, 1180, 1576, [Vector2(1440, 1530)]], [560, 1180, 1576, [Vector2(1240, 1330)]],
				],
				"furniture": [
					[Rect2(60, 60, 90, 70), LOW, "coal"], [Rect2(230, 120, 120, 80), TABLE, "crates"],
					[Rect2(150, 680, 120, 80), TABLE, "crates"],
					[Rect2(640, 120, 110, 54), TABLE, "tomb"], [Rect2(860, 120, 110, 54), TABLE, "tomb"],
					[Rect2(480, 500, 70, 50), LOW, "bones"], [Rect2(560, 640, 120, 80), TABLE, "crates"],
					[Rect2(920, 540, 120, 90), TALL, "still"], [Rect2(890, 740, 190, 70), TABLE, "workbench"],
					[Rect2(1320, 130, 110, 54), TABLE, "tomb"], [Rect2(1340, 420, 90, 50), TABLE, "ice"],
				],
				"fires": [],
				"objects": [
					["barrel", 200, 225], ["lamp", 390, 50], ["mirror", 24, 190, 90, "red"], ["candle", 200, 60],
					["box", 200, 500], ["painting", 24, 470, 90], ["clock", 408, 480, -90],
					["shelf", 100, 575], ["barrel", 60, 830], ["dishes", 380, 800], ["dresser", 300, 865, 180],
					["doll", 480, 60, 45], ["candle", 1120, 60], ["box", 800, 240], ["shelf", 700, 35], ["barrel", 1020, 80],
					["rug", 700, 364, 90], ["barrel", 480, 390], ["painting", 800, 304, 0], ["clock", 780, 412, 180],
					["chair", 480, 840, 135], ["mirror", 600, 876, 180, "green"], ["doll", 750, 480, -45], ["box", 720, 800],
					["dishes", 850, 480], ["candle", 1120, 850], ["shelf", 980, 865, 180], ["lamp", 835, 850],
					["painting", 1576, 200, -90], ["candle", 1210, 50], ["piano", 1480, 75], ["doll", 1210, 270, 90],
					["barrel", 1540, 360], ["box", 1220, 500], ["chair", 1540, 530, -135],
					["barrel", 1215, 850], ["box", 1400, 640], ["lamp", 1550, 610], ["mirror", 1180, 780, 90, "violet"],
				],
				"doors": [[432, 370, true, 80.0], [1168, 370, true, 80.0], [800, 645, true, 90.0]],
			},
			{
				"floor": "Ground floor",
				"rooms": [
					{"name": "Music Room", "rect": Rect2(24, 24, 356, 246)},
					{"name": "Smoking Room", "rect": Rect2(24, 294, 356, 226)},
					{"name": "Great Kitchen", "rect": Rect2(24, 544, 356, 332)},
					{"name": "Ballroom", "rect": Rect2(404, 24, 792, 276)},
					{"name": "Servants' Passage", "rect": Rect2(404, 324, 116, 552), "hall": true},
					{"name": "Great Hall", "rect": Rect2(544, 324, 512, 552)},
					{"name": "Picture Gallery", "rect": Rect2(1080, 324, 116, 552), "hall": true},
					{"name": "Banquet Hall", "rect": Rect2(1220, 24, 356, 306)},
					{"name": "Trophy Room", "rect": Rect2(1220, 354, 356, 206)},
					{"name": "Winter Garden", "rect": Rect2(1220, 584, 356, 292)},
				],
				"walls_v": [
					[380, 24, 876, [Vector2(110, 200), Vector2(415, 500), Vector2(640, 730)]],
					[520, 300, 876, [Vector2(370, 460), Vector2(740, 830)]],
					[1056, 300, 876, [Vector2(540, 640), Vector2(760, 850)]],
					[1196, 24, 876, [Vector2(110, 200), Vector2(400, 490), Vector2(650, 740)]],
				],
				"walls_h": [
					[270, 24, 380, [Vector2(28, 88)]], [520, 24, 380, [Vector2(200, 290)]],
					[300, 404, 1196, [Vector2(420, 505), Vector2(745, 855), Vector2(1095, 1180)]],
					[330, 1220, 1576, [Vector2(1450, 1540)]], [560, 1220, 1576, [Vector2(1260, 1350)]],
				],
				"furniture": [
					[Rect2(150, 120, 120, 40), LOW, "sofa_s"], [Rect2(24, 100, 12, 80), TALL, "hearth"],
					[Rect2(130, 630, 170, 80), TABLE, "island"],
					[Rect2(600, 130, 100, 70), TABLE, "hall_table"], [Rect2(900, 130, 100, 70), TABLE, "hall_table"],
					[Rect2(1270, 130, 250, 80), TABLE, "dining_table"], [Rect2(1564, 230, 12, 80), TALL, "hearth"],
					[Rect2(1340, 430, 140, 70), TABLE, "desk"], [Rect2(1340, 630, 160, 90), LOW, "planter"],
				],
				"fires": [["Music Room", "W", 140.0], ["Banquet Hall", "E", 270.0]],
				"objects": [
					["piano", 290, 215], ["chair", 70, 60, 45], ["window", 200, 24, 0], ["mirror", 24, 235, 90, "gold"],
					["chair", 60, 490, 135], ["box", 320, 480], ["painting", 24, 445, 90], ["lamp", 140, 445],
					["dishes", 60, 580], ["dresser", 335, 555], ["barrel", 350, 745], ["box", 60, 700],
					["window", 700, 24, 0], ["window", 1000, 24, 0], ["candle", 430, 60], ["candle", 1165, 60], ["clock", 800, 36],
					["doll", 700, 270, 180], ["chair", 560, 270, 180], ["chair", 940, 270, 180], ["painting", 404, 250, 90],
					["rug", 462, 510, 0], ["painting", 404, 580, 90], ["clock", 508, 690, -90], ["box", 490, 850], ["window", 440, 876, 180],
					["box", 580, 350], ["shelf", 1045, 480, -90], ["candle", 585, 850], ["painting", 544, 600, 90],
					["mirror", 1056, 700, -90, "blue"], ["chair", 1010, 355], ["lamp", 670, 690], ["rug", 640, 440, 0], ["doll", 960, 850, -135],
					["painting", 1080, 480, 90], ["painting", 1196, 590, -90], ["clock", 1092, 700, 90], ["rug", 1138, 520, 0],
					["box", 1110, 855], ["window", 1160, 876, 180],
					["dresser", 1300, 35], ["window", 1420, 24, 0], ["dishes", 1250, 300], ["chair", 1420, 300, 180], ["candle", 1245, 60],
					["shelf", 1290, 365], ["painting", 1576, 440, -90], ["lamp", 1550, 380], ["box", 1420, 535],
					["window", 1576, 650, -90], ["barrel", 1550, 740], ["box", 1420, 605], ["doll", 1245, 610, 45],
				],
				"doors": [[392, 155, true, 90.0], [800, 312, false, 110.0], [1208, 445, true, 90.0], [532, 785, true, 90.0]],
				"front": ["Great Hall", "S", 800.0],
			},
			{
				"floor": "First floor",
				"rooms": [
					{"name": "Upper Library", "rect": Rect2(24, 24, 456, 276)},
					{"name": "Dressing Room", "rect": Rect2(24, 324, 456, 216)},
					{"name": "Servants' Hall", "rect": Rect2(24, 564, 456, 312)},
					{"name": "Blue Parlour", "rect": Rect2(504, 24, 284, 276)},
					{"name": "Card Room", "rect": Rect2(812, 24, 284, 276)},
					{"name": "The Landing", "rect": Rect2(504, 324, 592, 392)},
					{"name": "Portrait Room", "rect": Rect2(504, 740, 592, 136), "hall": true},
					{"name": "Lady's Parlour", "rect": Rect2(1120, 24, 456, 276)},
					{"name": "Museum", "rect": Rect2(1120, 324, 456, 216)},
					{"name": "East Stair", "rect": Rect2(1120, 564, 456, 312)},
				],
				"walls_v": [
					[480, 24, 876, [Vector2(110, 200), Vector2(440, 530), Vector2(600, 690), Vector2(765, 850)]],
					[788, 24, 300, [Vector2(180, 270)]],
					[1096, 24, 876, [Vector2(110, 200), Vector2(420, 510), Vector2(600, 690), Vector2(765, 850)]],
				],
				"walls_h": [
					[300, 24, 480, [Vector2(380, 460)]], [540, 24, 480, [Vector2(200, 290)]],
					[300, 504, 1096, [Vector2(600, 690), Vector2(910, 1000)]], [716, 504, 1096, [Vector2(755, 845)]],
					[300, 1120, 1576, [Vector2(1440, 1530)]], [540, 1120, 1576, [Vector2(1480, 1560)]],
				],
				"furniture": [
					[Rect2(130, 120, 180, 90), TABLE, "library_table"], [Rect2(160, 620, 180, 90), TABLE, "library_table"],
					[Rect2(580, 60, 120, 40), LOW, "sofa_n"], [Rect2(600, 165, 90, 60), TABLE, "hall_table"],
					[Rect2(890, 120, 120, 100), TABLE, "billiards"], [Rect2(930, 480, 100, 70), TABLE, "hall_table"],
					[Rect2(1290, 130, 150, 70), TABLE, "sewing"], [Rect2(1564, 110, 12, 80), TALL, "hearth"],
					[Rect2(1300, 410, 110, 54), TABLE, "tomb"], [Rect2(1220, 755, 110, 50), TABLE, "gold"],
				],
				"fires": [["Lady's Parlour", "E", 150.0]],
				"objects": [
					["shelf", 100, 35], ["shelf", 320, 35], ["window", 210, 24, 0], ["chair", 60, 260, 45], ["lamp", 445, 60], ["mirror", 24, 160, 90, "blue"],
					["dresser", 100, 529, 180], ["chair", 400, 500, -135], ["candle", 60, 470], ["painting", 24, 420, 90],
					["box", 440, 580], ["dishes", 60, 600], ["barrel", 425, 735], ["clock", 36, 710, 90],
					["doll", 540, 60, 45], ["painting", 504, 250, 90], ["candle", 760, 60], ["chair", 740, 140, -90],
					["dresser", 1000, 35], ["lamp", 840, 60], ["box", 850, 260], ["doll", 1060, 255, -135],
					["rug", 600, 440, 0], ["shelf", 515, 385, 90], ["painting", 504, 565, 90], ["clock", 740, 336], ["painting", 1096, 370, -90],
					["chair", 1060, 685, -135], ["box", 560, 680], ["lamp", 1060, 560], ["mirror", 650, 716, 180, "violet"], ["candle", 950, 690],
					["window", 700, 876, 180], ["window", 900, 876, 180], ["painting", 570, 740, 0], ["painting", 1000, 740, 0],
					["rug", 560, 808, 90], ["doll", 1050, 855, -135], ["box", 800, 850],
					["piano", 1200, 75], ["doll", 1540, 60, -45], ["mirror", 1576, 250, -90, "green"], ["dresser", 1350, 289, 180], ["chair", 1160, 260, 45],
					["shelf", 1200, 335], ["painting", 1330, 324, 0], ["clock", 1564, 440, -90], ["box", 1160, 380], ["doll", 1480, 480, 180],
					["window", 1576, 740, -90], ["barrel", 1540, 840], ["box", 1300, 845], ["lamp", 1150, 730], ["dresser", 1420, 865, 180],
				],
				"doors": [[492, 485, true, 90.0], [1108, 465, true, 90.0], [800, 728, false, 90.0], [1108, 155, true, 90.0]],
			},
			{
				"floor": "Attic",
				"rooms": [
					{"name": "Telescope Room", "rect": Rect2(24, 24, 476, 276)},
					{"name": "West Loft", "rect": Rect2(24, 324, 476, 216)},
					{"name": "Sewing Loft", "rect": Rect2(24, 564, 476, 312)},
					{"name": "Box Room", "rect": Rect2(524, 24, 512, 226)},
					{"name": "The Rafters", "rect": Rect2(524, 274, 512, 126), "hall": true},
					{"name": "Costume Store", "rect": Rect2(524, 424, 512, 216)},
					{"name": "Séance Room", "rect": Rect2(524, 664, 512, 212)},
					{"name": "Clock Loft", "rect": Rect2(1060, 24, 516, 276)},
					{"name": "Bird Loft", "rect": Rect2(1060, 324, 516, 196)},
					{"name": "East Loft", "rect": Rect2(1060, 544, 516, 332)},
				],
				"walls_v": [
					[500, 24, 876, [Vector2(110, 200), Vector2(328, 398), Vector2(450, 535), Vector2(740, 830)]],
					[1036, 24, 876, [Vector2(100, 190), Vector2(328, 398), Vector2(555, 635), Vector2(740, 830)]],
				],
				"walls_h": [
					[300, 24, 500, [Vector2(385, 475)]], [540, 24, 500, [Vector2(200, 290)]],
					[250, 524, 1036, [Vector2(600, 690), Vector2(880, 970)]], [400, 524, 1036, [Vector2(735, 825)]],
					[640, 524, 1036, [Vector2(600, 690), Vector2(890, 980)]],
					[300, 1060, 1576, [Vector2(1300, 1390)]], [520, 1060, 1576, [Vector2(1090, 1180), Vector2(1480, 1560)]],
				],
				"furniture": [
					[Rect2(180, 130, 140, 70), TABLE, "desk"], [Rect2(180, 690, 150, 70), TABLE, "sewing"],
					[Rect2(640, 110, 120, 80), TABLE, "crates"], [Rect2(850, 100, 140, 90), TABLE, "hampers"],
					[Rect2(690, 500, 190, 60), TALL, "puppets"], [Rect2(740, 740, 100, 70), TABLE, "hall_table"],
					[Rect2(1230, 130, 190, 70), TABLE, "workbench"], [Rect2(1290, 390, 120, 80), TABLE, "crates"],
					[Rect2(1200, 750, 110, 60), LOW, "horse"], [Rect2(1400, 740, 70, 60), TALL, "dollhouse"],
				],
				"fires": [],
				"objects": [
					["window", 24, 220, 90], ["window", 250, 24, 0], ["chair", 440, 60, -45], ["lamp", 60, 60], ["box", 100, 265], ["mirror", 500, 250, -90, "gold"],
					["box", 60, 505], ["painting", 24, 440, 90], ["candle", 330, 500], ["dresser", 410, 529, 180],
					["doll", 60, 600, 45], ["doll", 460, 600, -45], ["shelf", 120, 865, 180], ["clock", 488, 690, -90], ["chair", 380, 840, 180],
					["box", 560, 60], ["box", 1000, 60], ["box", 780, 220], ["window", 800, 24, 0], ["barrel", 560, 215], ["mirror", 1036, 222, -90, "red"],
					["rug", 620, 337, 90], ["candle", 560, 380], ["painting", 780, 274, 0], ["barrel", 1005, 295],
					["dresser", 600, 435], ["dresser", 950, 435], ["doll", 850, 610, 180], ["painting", 524, 590, 90], ["chair", 1000, 490, -90],
					["lamp", 560, 700], ["candle", 1000, 850], ["chair", 690, 845, 180], ["window", 800, 876, 180], ["painting", 800, 664, 0], ["clock", 1024, 700, -90],
					["clock", 1100, 36], ["clock", 1500, 36], ["clock", 1564, 200, -90], ["shelf", 1300, 35], ["box", 1100, 260], ["doll", 1540, 265, -135],
					["window", 1576, 420, -90], ["candle", 1240, 355], ["box", 1440, 490], ["chair", 1220, 485, 180],
					["barrel", 1540, 720], ["window", 1576, 820, -90], ["box", 1100, 840], ["painting", 1060, 700, 90], ["dishes", 1260, 850], ["shelf", 1450, 865, 180],
				],
				"doors": [[512, 155, true, 90.0], [780, 412, false, 90.0], [1048, 595, true, 80.0], [1345, 312, false, 90.0]],
			},
		],
		"spawns": [Vector3(110, 1, 220), Vector3(1240, 1, 250), Vector3(380, 2, 230), Vector3(1240, 2, 240),
			Vector3(700, 0, 220), Vector3(1080, 0, 480), Vector3(900, 3, 337), Vector3(420, 3, 800)],
		"body": Vector3(800, 1, 740),
	},
}
