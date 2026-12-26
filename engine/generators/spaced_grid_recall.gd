extends RefCounted
static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	return SpacedGrids.generate(d, rng, ctx)
