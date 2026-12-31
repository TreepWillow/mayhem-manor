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
##   decor        optional; without it the walls are dressed automatically
##
## The rule every plan is drawn to (ai/notes/Manor Design.md): a trap only
## threatens the body if the body has to walk past it. So corridors are lined,
## rooms have their middles taken up, and every room has two ways out.
## scenes/maptest.tscn checks each one for sealed or empty rooms.

const ORDER := ["manor", "nursery", "cellars"]

const TABLE := 0.78             # stops books: cover
const LOW := 0.40               # body only; books pass over
const TALL := 1.30

const CRIMSON := Color(0.36, 0.04, 0.07)
const GOLD := Color(0.78, 0.56, 0.24)

static func get_map(id: String) -> Dictionary:
	return DATA.get(id, DATA["manor"])

static func room_count(id: String) -> int:
	return get_map(id).rooms.size()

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
}
