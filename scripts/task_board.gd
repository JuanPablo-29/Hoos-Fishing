class_name TaskBoard
extends RefCounted

enum State { OFFERED, ACTIVE, READY }

const REROLL_COST: int = 25
const SECONDS_PER_FISH: int = 45
const FISH_DIR: String = "res://src/gameplay/fishing/fish/"

# Each row generates several Tasks
# Empty target means any fish
# Reward is requested number times rate
const POOL: Array[Dictionary] = [
	# Original tasks
	{"rule": "catch", "target": "", "min": 3, "max": 8, "rate": 15},
	{"rule": "catch", "target": "bass", "min": 2, "max": 6, "rate": 30},
	{"rule": "catch", "target": "bluegill", "min": 3, "max": 7, "rate": 20},
	{"rule": "catch", "target": "golden_trout", "min": 1, "max": 3, "rate": 60},
	{"rule": "streak", "target": "", "min": 2, "max": 5, "rate": 40},
	{"rule": "timed", "target": "", "min": 2, "max": 5, "rate": 35},
	{"rule": "timed", "target": "bass", "min": 2, "max": 4, "rate": 45},
	{"rule": "timed", "target": "bluegill", "min": 2, "max": 4, "rate": 35},
	{"rule": "variety", "target": "", "min": 2, "max": 3, "rate": 50},

	# Additional species catch tasks
	{"rule": "catch", "target": "crappie", "min": 3, "max": 6, "rate": 20},
	{"rule": "catch", "target": "yellow_perch", "min": 3, "max": 6, "rate": 25},
	{"rule": "catch", "target": "channel_catfish", "min": 2, "max": 4, "rate": 40},
	{"rule": "catch", "target": "rainbow_trout", "min": 2, "max": 4, "rate": 45},
	{"rule": "catch", "target": "northern_pike", "min": 2, "max": 4, "rate": 50},
	{"rule": "catch", "target": "muskellunge", "min": 1, "max": 3, "rate": 75},
	{"rule": "catch", "target": "lake_sturgeon", "min": 1, "max": 2, "rate": 90},
	{"rule": "catch", "target": "golden_koi", "min": 1, "max": 2, "rate": 120},
	{"rule": "catch", "target": "flappy", "min": 1, "max": 3, "rate": 70},

	# Additional timed tasks
	{"rule": "timed", "target": "crappie", "min": 2, "max": 4, "rate": 35},
	{"rule": "timed", "target": "yellow_perch", "min": 2, "max": 4, "rate": 40},
	{"rule": "timed", "target": "channel_catfish", "min": 1, "max": 3, "rate": 60},
	{"rule": "timed", "target": "rainbow_trout", "min": 1, "max": 3, "rate": 65},
	{"rule": "timed", "target": "northern_pike", "min": 1, "max": 3, "rate": 70},

	# Specific species streak tasks
	{"rule": "streak", "target": "bluegill", "min": 2, "max": 4, "rate": 40},
	{"rule": "streak", "target": "bass", "min": 2, "max": 3, "rate": 55},
	{"rule": "streak", "target": "crappie", "min": 2, "max": 3, "rate": 40},

	# Rarity-based tasks
	{"rule": "rarity", "target": "", "rarity": 0, "min": 3, "max": 6, "rate": 20},
	{"rule": "rarity", "target": "", "rarity": 1, "min": 2, "max": 4, "rate": 40},
	{"rule": "rarity", "target": "", "rarity": 2, "min": 1, "max": 3, "rate": 80},

	# More challenging variety tasks
	{"rule": "variety", "target": "", "min": 4, "max": 6, "rate": 65},

	# Timed variety tasks
	{"rule": "timed_variety", "target": "", "min": 2, "max": 4, "rate": 65},
	{"rule": "timed_variety", "target": "", "min": 5, "max": 6, "rate": 85}
]

var max_zone: int = 1
var state := State.OFFERED
var family: int = -1
var goal: int = 0
var progress: int = 0
var seconds_left: float = 0.0
var message: String = ""

# Used by tasks
var seen_species: Dictionary = {}

func _init() -> void:
	_roll_offer()

# Returns the resource path for the requested fish
func _fish_path(target: String) -> String:
	if target == "flappy":
		return "res://scenes/fish/FlappyFish/flappy_fish.tres"

	return FISH_DIR + target + ".tres"

# Returns fish that can spawn in the player's unlocked regions
func _accessible_fish() -> Array[Fish]:
	var result: Array[Fish] = []
	var checked: Dictionary = {}

	for offer in POOL:
		var target: String = offer["target"]

		# Skip general tasks and species already checked
		if target.is_empty() or checked.has(target):
			continue

		checked[target] = true

		var fish := load(_fish_path(target)) as Fish

		if fish != null and fish.min_zone <= max_zone and fish.spawn_weight > 0:
			result.append(fish)

	return result

# Checks whether a task can be completed with accessible fish
func _eligible(offer: Dictionary, fish_list: Array[Fish]) -> bool:
	var target: String = offer["target"]

	# Specific species tasks
	if not target.is_empty():
		for fish in fish_list:
			if fish.resource_path == _fish_path(target):
				return true

		return false

	# Rarity tasks
	if offer["rule"] == "rarity":
		for fish in fish_list:
			if fish.rarity == int(offer["rarity"]):
				return true

		return false

	# Variety tasks require enough accessible species
	if offer["rule"] in ["variety", "timed_variety"]:
		return fish_list.size() >= int(offer["min"])

	# General catch, timed and streak tasks
	return not fish_list.is_empty()

# Updates task availability when the boat level changes
func set_boat_level(level: int) -> void:
	max_zone = level + 1

	# Do not remove a completed task waiting to be claimed
	if state == State.READY:
		return

	var fish_list := _accessible_fish()
	var offer: Dictionary = POOL[family]

	# Replace tasks that cannot be completed in unlocked regions
	if not _eligible(offer, fish_list) or (offer["rule"] in ["variety", "timed_variety"] and goal > fish_list.size()):
		_roll_offer()
		message = "Task updated for your unlocked areas."

func _roll_offer() -> void:
	var fish_list := _accessible_fish()
	var choices: Array[int] = []

	# Only include tasks that the player can complete
	for i in range(POOL.size()):
		if i != family and _eligible(POOL[i], fish_list):
			choices.append(i)

	family = choices.pick_random()

	var offer: Dictionary = POOL[family]
	var max_goal: int = int(offer["max"])

	# Do not request more species than the player can access
	if offer["rule"] in ["variety", "timed_variety"]:
		max_goal = mini(max_goal, fish_list.size())

	goal = randi_range(int(offer["min"]), max_goal)

	# Reset progress for the new offer
	state = State.OFFERED
	progress = 0
	seconds_left = 0.0
	seen_species.clear()

func reward() -> int:
	return goal * int(POOL[family]["rate"])

func description() -> String:
	var offer: Dictionary = POOL[family]
	var target: String = offer["target"]
	var species: String = "fish"

	# Use the actual fish name from its resource
	if not target.is_empty():
		var fish := load(_fish_path(target)) as Fish
		species = fish.fish_name if fish != null else target.capitalize()

	match offer["rule"]:
		"streak":
			return "Catch %d %s in a row" % [goal, species]

		"timed":
			return "Catch %d %s in %ds" % [goal, species, goal * SECONDS_PER_FISH]

		"rarity":
			return "Catch %d %d-star fish" % [goal, int(offer["rarity"]) + 1]

		"timed_variety":
			return "Catch %d different species in %ds" % [goal, goal * SECONDS_PER_FISH]

		"variety":
			return "Catch %d different species" % goal

		_:
			return "Catch %d %s" % [goal, species]

func accept() -> void:
	if state != State.OFFERED:
		return

	state = State.ACTIVE
	progress = 0
	message = ""
	seen_species.clear()

	# Start the timer for either timed task type
	if POOL[family]["rule"] in ["timed", "timed_variety"]:
		seconds_left = goal * SECONDS_PER_FISH

# Abandon the current task without generating a new offer
func quit_task() -> void:
	if state != State.ACTIVE:
		return

	state = State.OFFERED
	progress = 0
	seconds_left = 0.0
	seen_species.clear()
	message = "Task abandoned. Accept again or reroll."

func reroll(wallet: PlayerWallet) -> void:
	if state != State.OFFERED:
		return

	if not wallet.spend_money(REROLL_COST):
		message = "Need $%d to reroll." % REROLL_COST
		return

	_roll_offer()
	message = ""

func claim(wallet: PlayerWallet) -> void:
	if state != State.READY:
		return

	# Remember this reward before generating the next offer
	var payout: int = reward()
	_roll_offer()
	wallet.add_money(payout)
	message = "Received $%d!" % payout

func record_catch(fish: Fish) -> void:
	if state != State.ACTIVE:
		return

	var offer: Dictionary = POOL[family]
	var target: String = offer["target"]

	# Check whether the caught fish matches the requested species
	if not target.is_empty():
		var target_path: String = _fish_path(target)

		if fish.resource_path != target_path:

			# Catching the wrong species breaks a species streak
			if offer["rule"] == "streak":
				progress = 0

			return

	# Rarity tasks only count fish of the requested rarity
	if offer["rule"] == "rarity":
		if fish.rarity != int(offer["rarity"]):
			return

	# Variety tasks only count unique fish species
	if offer["rule"] in ["variety", "timed_variety"]:
		seen_species[fish.resource_path] = true
		progress = seen_species.size()
	else:
		progress += 1

	# Mark the task as complete
	if progress >= goal:
		state = State.READY


func record_failure() -> void:
	# Failing to catch a fish breaks an active streak
	if state == State.ACTIVE and POOL[family]["rule"] == "streak":
		progress = 0

func advance_time(delta: float) -> void:
	# Only active timed tasks need to update their timer
	if state != State.ACTIVE:
		return

	if POOL[family]["rule"] not in ["timed", "timed_variety"]:
		return

	seconds_left = maxf(0.0, seconds_left - delta)

	# Allow the player to retry if time runs out
	if seconds_left <= 0.0:
		state = State.OFFERED
		progress = 0
		seen_species.clear()
		message = "Time up. Retry for free."
