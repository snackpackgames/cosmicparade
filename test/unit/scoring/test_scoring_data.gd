extends GutTest

const DEMANDS := "res://data/scoring/demand/%s.tres"
const OBJECTIVES := "res://data/scoring/objective/%s.tres"


func test_the_demand_pool() -> void:
	var table := {
		"meld": [Structure.Kind.MELD, 2, "Meld"],
		"burgeon": [Structure.Kind.BURGEON, 2, "Burgeon"],
		"meld_of_three": [Structure.Kind.MELD_OF_THREE, 5, "Meld of three"],
		"burgeon_stack": [Structure.Kind.BURGEON_STACK, 5, "Burgeon stack of three"],
		"chain_of_four": [Structure.Kind.CHAIN, 4, "Chain of 4"],
		"cascade": [Structure.Kind.CASCADE, 3, "Cascade"],
	}
	for file in table:
		var demand: Demand = load(DEMANDS % file)
		assert_eq(demand.structure.kind, table[file][0], file)
		assert_eq(demand.points, table[file][1], file)
		assert_eq(demand.structure.describe(), table[file][2], file)


func test_the_objective_pool() -> void:
	var table := {
		"chain_of_six": [Structure.Kind.CHAIN, 6, 1, "Build a chain of 6"],
		"three_burgeon_stacks":
		[Structure.Kind.BURGEON_STACK, 4, 3, "Have 3 burgeon stacks of three at once"],
		"two_melds_of_three": [Structure.Kind.MELD_OF_THREE, 4, 2, "Have 2 melds of three at once"],
		"cascade_of_three":
		[
			Structure.Kind.CASCADE,
			4,
			3,
			"Flip 3 tiles with other tiles' effects in one cascade",
		],
	}
	for file in table:
		var objective: Objective = load(OBJECTIVES % file)
		assert_eq(objective.structure.kind, table[file][0], file)
		assert_eq(objective.structure.size, table[file][1], file)
		assert_eq(objective.count, table[file][2], file)
		assert_eq(objective.objective_text, table[file][3], file)
