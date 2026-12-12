# PROTOTYPE - NOT FOR PRODUCTION
# Question: does draining anchor power faster under heavy CASSANDRA use create good tension?
class_name AnchorPower
extends RefCounted
## The time device's finite power. Time passing drains it; heavy CASSANDRA use drains it faster.

var max_power: float = 60.0
var current: float = 60.0
var query_cost: float = 1.0
var base_beat_drain: float = 1.0
var load_per_query: float = 1.0
var load_cap: float = 8.0
var load_drain_factor: float = 0.25
var load_decay: float = 1.0
## Recent CASSANDRA activity. Raises the per-beat drain, decays as beats pass.
var load: float = 0.0


func configure(t: Dictionary) -> void:
	max_power = float(t.get("max_power", max_power))
	query_cost = float(t.get("query_cost", query_cost))
	base_beat_drain = float(t.get("base_beat_drain", base_beat_drain))
	load_per_query = float(t.get("load_per_query", load_per_query))
	load_cap = float(t.get("load_cap", load_cap))
	load_drain_factor = float(t.get("load_drain_factor", load_drain_factor))
	load_decay = float(t.get("load_decay", load_decay))
	current = max_power
	load = 0.0


func is_depleted() -> bool:
	return current <= 0.0


## Drain applied by one passing beat at the present load.
func beat_drain() -> float:
	return base_beat_drain + load_drain_factor * load


## One beat of time passes. Returns the power drained.
func tick_beat() -> float:
	var drain := minf(beat_drain(), current)
	current -= drain
	load = maxf(0.0, load - load_decay)
	return drain


## A CASSANDRA query or first-time record open. Costs power now and raises load.
func spend_query() -> void:
	current = maxf(0.0, current - query_cost)
	load = minf(load_cap, load + load_per_query)
