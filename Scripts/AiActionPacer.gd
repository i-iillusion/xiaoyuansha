# Presentation-only gate. No payment, random decision or rule mutation here.
class_name AiActionPacer
extends RefCounted

enum Speed { SLOW, STANDARD, FAST }
const SECONDS = [1.2, 0.6, 0.0]
const LABELS = ["慢（1.2秒）", "标准（0.6秒）", "快（0秒）"]
static var preferred_speed: Speed = Speed.STANDARD
var speed: Speed = Speed.STANDARD
var wait_override: Callable # Dedicated test clock, not a response timeout.

func _init():
	speed = preferred_speed

static func valid_speed(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= Speed.SLOW and value <= Speed.FAST

static func set_preference(value: Variant) -> bool:
	if not valid_speed(value): return false
	preferred_speed = value
	return true

func before_action(owner: Node, valid: Callable, eligible: Callable) -> bool:
	var reference = weakref(owner)
	var tree = owner.get_tree()
	if tree == null or owner.is_queued_for_deletion() or not valid.call() or not eligible.call(): return false
	var seconds: float = SECONDS[speed]
	if seconds <= 0: return true
	var gate = AiPaceWait.new()
	gate.valid = valid
	gate.eligible = eligible
	gate.deadline = Time.get_ticks_usec() + int(seconds * 1000000)
	var exiting = gate.complete.bind(false)
	owner.tree_exiting.connect(exiting)
	# A previous gate can finish during scene teardown and wake the AI driver.
	# Wait until the tree is mutable before attaching another child.
	_attach_gate.call_deferred(reference, gate, seconds, wait_override)
	var accepted: bool = await gate.finished
	var current = reference.get_ref()
	if current != null and current.tree_exiting.is_connected(exiting): current.tree_exiting.disconnect(exiting)
	if is_instance_valid(gate): gate.queue_free()
	return accepted and current != null and not current.is_queued_for_deletion() \
		and current.is_inside_tree() and valid.call() and eligible.call()

func _attach_gate(reference: WeakRef, gate: AiPaceWait, seconds: float, clock: Callable) -> void:
	if not is_instance_valid(gate) or gate.settled: return
	var owner = reference.get_ref()
	if owner == null or not owner.is_inside_tree() or owner.is_queued_for_deletion():
		gate.complete(false)
		return
	if clock.is_valid(): gate.set_process(false)
	owner.add_child(gate)
	if clock.is_valid(): _finish_clock.call_deferred(gate, seconds, clock)

func _finish_clock(gate: AiPaceWait, seconds: float, clock: Callable) -> void:
	await clock.call(seconds)
	if is_instance_valid(gate) and not gate.settled:
		gate.complete(gate.valid.call() and gate.eligible.call())
