extends RefCounted
## Chibi no Americano bodies (BERT-FORGE §9.7): one recipe each. Colours are ["lit", "shade"]: two
## flat tones, both picked by hand. Characters, NPCs and enemies use a body by its name here.

const BODIES := {
	# a courier in a mustard bomber jacket, goggles pushed up into a high-top
	"mox": {
		"build": {"height": 1.0, "legs": 1.02},
		"colors": {
			"skin": ["#9a5f3e", "#6b3a30"], "hair": ["#2e2630", "#1f1824"],
			"jacket": ["#e9b13c", "#b36c2c"], "rib": ["#4a4f63", "#333449"], "shirt": ["#f3ead9", "#b9a8b4"],
			"trousers": ["#3f7f86", "#2b5268"], "boots": ["#e8563f", "#a03038"], "sole": ["#f4ecdc", "#b3a4ae"],
			"strap": ["#7a4a34", "#53302e"], "bag": ["#8f5a3c", "#623a34"], "flap": ["#a86c46", "#734338"], "metal": ["#f2d489", "#b98a4c"],
			"frame": ["#59606f", "#3c4056"],
		},
		"face": {"brow_tilt": 0.10, "mouth_w": 0.024},
		"hair": {"color": "hair", "volume": 0.030, "top": 0.050, "lines": false,
			"edge": [[0, 0.110], [40, 0.095], [62, 0.040], [76, 0.024], [100, 0.026], [116, -0.06], [180, -0.10], [244, -0.06], [260, 0.026], [284, 0.024], [298, 0.040], [320, 0.095]],
			"puffs": [[0, 0.232, 0.085, 0.0], [40, 0.225, 0.090, 0.0], [-40, 0.225, 0.090, 0.0], [70, 0.160, 0.090, 0.005], [-70, 0.160, 0.090, 0.005], [92, 0.070, 0.088, 0.005], [-92, 0.070, 0.088, 0.005],
				[122, 0.150, 0.100, 0.0], [-122, 0.150, 0.100, 0.0], [120, 0.0, 0.088, 0.0], [-120, 0.0, 0.088, 0.0], [152, 0.060, 0.100, 0.005], [-152, 0.060, 0.100, 0.005], [180, 0.150, 0.105, 0.0], [180, -0.040, 0.092, 0.0], [150, -0.055, 0.080, 0.0], [-150, -0.055, 0.080, 0.0],
				[30, 0.262, 0.090, 0.0], [-40, 0.262, 0.095, 0.0], [180, 0.255, 0.100, 0.0]]},
		"wear": [
			["trousers", {"color": "trousers", "hem": 0.20, "width": 0.018, "balloon": 0.020}],
			["boots", {"color": "boots", "top": 0.20, "sole_color": "sole", "toe_color": "sole", "size": 1.06, "laces": true}],
			["shirt", {"color": "shirt", "sleeve": 0.0, "hem": 0.72}],
			["jacket", {"color": "jacket", "hem": 0.70, "out": 0.034, "flare": -0.008, "open": [[0.7, 13], [1.0, 17], [1.2, 34]], "sleeve_width": 0.028, "sleeve_end": 0.86, "cuff_color": "rib", "rib_color": "rib", "collar": "stand", "collar_color": "rib"}],
			["strap", {"color": "strap"}],
			["bag", {"color": "bag", "flap_color": "flap", "at": [54, 0.70], "size": [0.17, 0.145, 0.075], "buckle_color": "metal"}],
			["glasses", {"kind": "goggles", "up": 0.158, "out": 0.024, "color": "frame", "lens_color": "#f0913d"}],
		],
	},
	# runs the diner: mint uniform, paper hat, a bob that flips out at the ends
	"dot": {
		"build": {"height": 0.97, "girth": 0.96, "shoulders": 0.92, "hands": 0.88, "feet": 0.92},
		"colors": {
			"skin": ["#f2c39c", "#d18a72"], "hair": ["#8e3a5a", "#5c2547"],
			"dress": ["#8fd3b6", "#5a9ca0"], "white": ["#fbf4e6", "#bdb0c0"], "red": ["#e2483d", "#9b2b38"],
			"sock": ["#fbf4e6", "#bdb0c0"], "gold": ["#f3c65a", "#b9833c"],
		},
		"face": {"lash": 0.0085, "blush": 0.45, "freckles": 1.0, "brow_tilt": -0.04, "brow_len": 0.052, "brow_thick": 0.0098, "eye_h": 0.045, "mouth_w": 0.026},
		"hair": {"color": "hair", "volume": 0.034, "top": 0.034, "hang": 1.02, "sway": 0.7,
			"edge": [[0, 0.112], [16, 0.075, 0.018], [34, 0.098], [54, 0.020, 0.02], [66, 0.045], [84, -0.175, 0.055], [100, -0.120], [122, -0.205, 0.060], [146, -0.140], [180, -0.215, 0.050],
				[214, -0.140], [238, -0.205, 0.060], [260, -0.120], [276, -0.175, 0.055], [294, 0.045], [306, 0.020, 0.02], [328, 0.052, 0.02], [344, 0.090]]},
		"wear": [
			["legs", {"bottom": 0.10}],
			["legs", {"color": "sock", "bottom": 0.10, "top": 0.27, "out": 0.007}],
			["boots", {"color": "red", "top": 0.13, "sole_color": "white", "toe_color": "white", "laces": true}],
			["shirt", {"color": "dress", "sleeve": 0.30, "puff": 0.016, "sleeve_width": 0.016, "cuff_color": "white", "cuff": 0.03, "hem": 0.76, "folds": false}],
			["skirt", {"color": "dress", "hem": 0.43, "flare": 0.115, "trim_color": "white"}],
			["panel", {"color": "white", "shape": [[0.47, 34], [0.62, 42], [0.83, 46]], "sway": 0.6}],
			["panel", {"color": "white", "shape": [[0.82, 34], [1.02, 28]]}],
			["belt", {"color": "red", "at": 0.825, "width": 0.044, "out": 0.021}],
			["bow", {"color": "red", "at": [180, 0.83]}],
			["collar", {"color": "white", "kind": "fold", "open": 9, "size": 1.02}],
			["badge", {"color": "gold", "at": [40, 1.045]}],
			["hat", {"kind": "paper", "color": "white", "band_color": "dress", "lean": 7, "size": 1.18, "at": 0.175}],
		],
	},
	# the mechanic next door: dungarees, work gloves, a quiff that arrives before he does
	"rooster": {
		"build": {"height": 1.05, "girth": 1.16, "shoulders": 1.14, "head": 0.95, "hands": 1.08, "feet": 1.05},
		"colors": {
			"skin": ["#eab488", "#c27a62"], "hair": ["#c96a34", "#8c3f34"],
			"denim": ["#4a6d9e", "#304370"], "turnup": ["#8fb0d0", "#5f78a6"], "shirt": ["#f1e3c4", "#bb9f98"], "stripe": "#c0483c",
			"leather": ["#b98148", "#7f5038"], "boots": ["#7b4f35", "#503330"], "sole": ["#4a3c40", "#33292f"], "gold": ["#f0c25c", "#b5803a"],
		},
		"face": {"stubble": 0.35, "brow_len": 0.082, "brow_thick": 0.0165, "brow_tilt": 0.02, "eye_h": 0.038, "mouth_w": 0.026},
		"hair": {"color": "hair", "volume": 0.020, "top": 0.030, "sway": 0.3,
			"edge": [[0, 0.132], [36, 0.118], [56, 0.070], [66, -0.050, 0.004], [76, -0.045, 0.004], [83, 0.022], [102, 0.026], [118, -0.060], [140, -0.135, 0.015], [162, -0.115], [180, -0.150, 0.015], [198, -0.115], [220, -0.135, 0.015], [242, -0.060], [258, 0.026], [277, 0.022], [284, -0.045, 0.004], [294, -0.050, 0.004], [304, 0.070], [324, 0.118]],
			"puffs": [
				{"at": [0.012, 0.262, 0.176], "size": [0.156, 0.142, 0.106], "turn": [36, 0, -8], "lines": [[[-0.62, -0.62], [-0.50, -0.05], [-0.16, 0.36]], [[0.30, -0.80], [0.44, -0.30], [0.36, 0.10]]]},
				{"at": [-0.118, 0.236, 0.070], "size": [0.104, 0.118, 0.110], "turn": [16, 0, 18]},
				{"at": [0.126, 0.226, 0.066], "size": [0.100, 0.110, 0.108], "turn": [16, 0, -22]}]},
		"wear": [
			["shirt", {"color": "shirt", "sleeve": 0.55, "cuff_color": "shirt", "cuff": 0.045, "sleeve_width": 0.018, "hem": 0.74}],
			["trousers", {"color": "denim", "hem": 0.155, "width": 0.022, "cuff_color": "turnup"}],
			["boots", {"color": "boots", "top": 0.20, "sole_color": "sole"}],
			["panel", {"color": "denim", "shape": [[0.74, 62], [0.90, 48], [1.055, 34]], "out": 0.012}],
			["panel", {"color": "denim", "shape": [[0.90, 20], [0.985, 20]], "out": 0.020}],
			["strap", {"color": "denim", "closed": false, "width": 0.046, "path": [[27, 1.045], [42, 1.115], [80, 1.185], [130, 1.13], [158, 0.98], [172, 0.80]]}],
			["strap", {"color": "denim", "closed": false, "width": 0.046, "path": [[-27, 1.045], [-42, 1.115], [-80, 1.185], [-130, 1.13], [-158, 0.98], [-172, 0.80]]}],
			["buttons", {"color": "gold", "count": 1, "from": 1.045, "to": 1.045, "turn": 27, "size": 0.017}],
			["buttons", {"color": "gold", "count": 1, "from": 1.045, "to": 1.045, "turn": -27, "size": 0.017}],
			["gloves", {"color": "leather", "cuff": 0.75, "cuff_len": 0.10}],
			["scarf", {"color": "stripe", "size": 0.92}],
			["moustache", {"color": "hair", "size": 1.25}],
		],
	},
	# the county's one sheriff: silver braid, brown waistcoat, a hat with opinions
	"ida": {
		"build": {"height": 1.01, "legs": 1.04, "shoulders": 0.98},
		"colors": {
			"skin": ["#c98a62", "#94564a"], "hair": ["#d3d3da", "#9190a6"],
			"shirt": ["#dcc48e", "#a5805f"], "vest": ["#7d4a35", "#502f30"], "trousers": ["#4f5668", "#343650"], "boots": ["#a5683d", "#6c3f34"], "sole": ["#4a3a3c", "#30262c"],
			"hat": ["#c9a066", "#8f6547"], "band": ["#5a3730", "#3c2529"], "gold": ["#f6cf5e", "#bd8a3a"], "belt": ["#5a3730", "#3c2529"], "red": ["#cc4a40", "#8d2f3a"],
		},
		"face": {"brow_tilt": 0.14, "brow_len": 0.066, "brow_thick": 0.0115, "eye_h": 0.036, "lash": 0.0070, "mouth_w": 0.024},
		"hair": {"color": "hair", "volume": 0.022, "top": 0.006, "sway": 0.6,
			"edge": [[0, 0.100], [22, 0.060, 0.015], [40, 0.085], [60, -0.060, 0.012], [77, 0.022], [102, 0.026], [122, -0.110], [180, -0.170, 0.012], [238, -0.110], [258, 0.026], [283, 0.022], [300, -0.060, 0.012], [320, 0.085], [340, 0.070, 0.015]],
			"braids": [{"from": [172, -0.120], "path": [[0.0, -0.055, -0.045], [0.055, -0.170, -0.060], [0.105, -0.300, -0.030], [0.115, -0.400, 0.005]], "size": 0.056, "beads": 7, "tie_color": "red"}]},
		"wear": [
			["trousers", {"color": "trousers", "hem": 0.30, "width": 0.008}],
			["boots", {"color": "boots", "top": 0.34, "sole_color": "sole", "cuff_color": "boots"}],
			["shirt", {"color": "shirt", "hem": 0.72, "sleeve": 1.0, "sleeve_width": 0.018, "sleeve_end": 0.9, "cuff_color": "shirt"}],
			["belt", {"color": "belt", "at": 0.785, "width": 0.052, "buckle_color": "gold"}],
			["jacket", {"color": "vest", "sleeve": 0.0, "hem": 0.70, "out": 0.026, "open": [[0.7, 26], [0.95, 14], [1.2, 34]], "collar": ""}],
			["collar", {"color": "shirt", "kind": "fold", "open": 10}],
			["scarf", {"color": "red", "size": 0.80, "tail": 0.0}],
			["badge", {"color": "gold", "at": [40, 1.035], "size": [0.095, 0.095], "star": 5}],
			["hat", {"kind": "brim", "color": "hat", "band_color": "band", "tilt": -4, "size": 1.10}],
		],
	},
	# the repo crew: charcoal suits, red ties, nobody's idea of a good evening
	"repo": {
		"build": {"height": 1.0, "legs": 1.02},
		"colors": {
			"skin": ["#e6b793", "#b67b6e"], "hair": ["#3b3440", "#262230"],
			"suit": ["#565a6c", "#34344d"], "white": ["#f4eee6", "#aea6bd"], "red": ["#d8413c", "#8f2738"], "shoe": ["#33303c", "#201d29"], "glove": ["#3a3643", "#25222e"], "hat": ["#4a4d5f", "#2d2d43"],
		},
		"face": {"brow_tilt": 0.20, "brow_thick": 0.0135, "mouth_w": 0.030},
		"hair": {"color": "hair", "volume": 0.014, "top": 0.004, "lines": false,
			"edge": [[0, 0.110], [48, 0.090], [66, -0.040, 0.004], [76, -0.036, 0.004], [83, 0.022], [102, 0.026], [128, -0.110], [180, -0.130], [232, -0.110], [258, 0.026], [277, 0.022], [284, -0.036, 0.004], [294, -0.040, 0.004], [312, 0.090]]},
		"wear": [
			["trousers", {"color": "suit", "hem": 0.12, "width": 0.012}],
			["boots", {"color": "shoe", "top": 0.13, "sole_color": "shoe"}],
			["shirt", {"color": "white", "sleeve": 0.0, "folds": false}],
			["tie", {"color": "red", "to": 0.86}],
			["jacket", {"color": "suit", "hem": 0.62, "out": 0.030, "flare": 0.012, "open": [[0.62, 16], [0.82, 3.5], [0.92, 7], [1.2, 40]], "sleeve_width": 0.020, "collar": "fold", "collar_color": "suit", "collar_size": 1.05, "legs": 0.35}],
			["buttons", {"color": "shoe", "count": 2, "from": 0.80, "to": 0.87, "turn": 7, "size": 0.011}],
			["gloves", {"color": "glove"}],
			["hat", {"kind": "brim", "color": "hat", "band_color": "red", "brim": 0.315, "curl": 0.7, "tilt": 3}],
			["glasses", {"kind": "shades", "color": "shoe"}],
		],
	},
	# and the one they send in when talking hasn't worked
	"bruiser": {
		"build": {"height": 1.12, "girth": 1.36, "shoulders": 1.42, "head": 0.86, "hands": 1.24, "feet": 1.10, "legs": 0.94},
		"colors": {
			"skin": ["#d99d78", "#a7665c"], "hair": ["#4a3a3a", "#2f2530"],
			"suit": ["#4c5063", "#2e2f47"], "white": ["#f4eee6", "#aea6bd"], "red": ["#d8413c", "#8f2738"], "shoe": ["#33303c", "#201d29"], "gold": ["#efc154", "#b27c36"],
		},
		"face": {"brow_tilt": 0.22, "brow_thick": 0.0190, "brow_len": 0.086, "eye_h": 0.028, "eye_y": -0.010, "mouth_w": 0.034, "stubble": 0.45},
		"wear": [
			["trousers", {"color": "suit", "hem": 0.12, "width": 0.014}],
			["boots", {"color": "shoe", "top": 0.13, "sole_color": "shoe"}],
			["shirt", {"color": "white", "sleeve": 0.62, "cuff_color": "white", "cuff": 0.045, "sleeve_width": 0.016, "hem": 0.70, "flare": 0.0, "out": 0.004}],
			["tie", {"color": "red", "to": 0.90, "width": 0.036}],
			["jacket", {"color": "suit", "sleeve": 0.0, "hem": 0.742, "out": 0.020, "flare": 0.0, "open": [[0.77, 0.5], [0.84, 1.5], [0.95, 9], [1.2, 40]], "collar": ""}],
			["belt", {"color": "shoe", "at": 0.735, "width": 0.05, "out": 0.020, "buckle_color": "gold"}],
			["moustache", {"color": "hair", "size": 1.5}],
		],
	},
}
