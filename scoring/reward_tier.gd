class_name RewardTier
extends GameData
## A band of pageant scores and the face table its dice roll on.

@export var tier_name: String
@export var min_score: int = 0
@export var faces: Array[RewardFace] = []


## The tier with the highest `min_score` that `score` reaches, or null when it reaches none.
static func reached(tiers: Array[RewardTier], score: int) -> RewardTier:
	var best: RewardTier = null
	for tier in tiers:
		if tier.min_score <= score and (best == null or tier.min_score > best.min_score):
			best = tier
	return best
