extends SceneTree

const Shift := preload("res://scripts/ten/Shift.gd")
var errors := 0
var result := ""

func check(condition: bool, context: String) -> void:
	if not condition:
		push_error(context)
		errors += 1

func sample(night: int, aid := false) -> Shift:
	var s := Shift.new(night, aid, 5)
	result = ""
	s.concluded.connect(func(ending: String) -> void: result = ending)
	return s

func _initialize() -> void:
	for n in range(1,11):
		check(Shift.checkpoint(n) == (1 if n < 3 else 3), "checkpoint %d" % n)
	for kind: String in Shift.TIMEOUT:
		var s := sample(10)
		s._events.clear()
		s._spawn(kind)
		s.tick(s.active[kind].limit - 0.01)
		check(s.active.has(kind) and result == "", "vanished: " + kind)
		s.tick(0.1)
		check(result == kind, "bypass: " + kind)
	var test := sample(5)
	test._events.clear()
	test._spawn("pit")
	test.observe(Shift.CHANNEL.pit)
	test.tick(20)
	test.act("pit")
	check(test.active.has("pit"), "early camera observation counted")
	test.observe(Shift.CHANNEL.pit)
	test.act("pit")
	check(test.active.has("pit"), "cooldown bypassed")
	test.tick(3.1)
	test.act("pit")
	check(not test.active.has("pit"), "pit did not drop")
	test._spawn("soldier")
	test.act("soldier_17")
	check(test.active.has("soldier"), "blind rescue")
	test.observe(Shift.CHANNEL.soldier)
	test.act("soldier_19")
	test.act("soldier_17")
	check(test.active.has("soldier"), "false code opened")
	test.tick(4.1)
	test.act("soldier_17")
	check(test.rescued == [17], "rescue")
	test._spawn("slow")
	test.act("gate_main")
	test.act("gate_b")
	check(test.active.slow.step == 0 and not test.gates.b, "slow gate sequence")
	test.act("gate_a")
	test.act("gate_b")
	check(not test.gates.b, "premature lock")
	test.tick(2.0)
	test.act("gate_b")
	test.tick(2.0)
	test.act("gate_c")
	test.tick(2.0)
	check(not test.active.has("slow"), "slow push")
	test.tick(9)
	check(not test.gates.values().has(true), "interlock")
	test._spawn("apex")
	test.tick(5.9, true)
	test.tick(0.01)
	test.tick(1.0, true)
	check(test.active.has("apex"), "apex ignored motion")
	test.tick(5, true)
	check(not test.active.has("apex"), "apex never retreated")
	for aid in [false, true]:
		for n in range(1, 11):
			var shift := sample(n, aid)
			for i in 3000:
				shift.tick(0.25, true)
				for kind: String in shift.active.keys():
					var a: Dictionary = shift.active[kind]
					if a.age < 1.5:
						continue
					match kind:
						"tree": shift.see_tree()
						"pit":
							shift.observe(Shift.CHANNEL.pit)
							if a.seen:
								shift.act("pit")
						"soldier":
							shift.observe(Shift.CHANNEL.soldier)
							shift.act("soldier_%02d" % a.code)
						"fence": shift.act("fence")
						"fast": shift.act("gate_main")
						"slow":
							if not shift.cooldowns.has("retreat"):
								shift.act(["gate_a","gate_b","gate_c"][a.step])
						"birds": shift.act("jam")
						"boar": shift.act("report")
				if shift.phase != "watch":
					break
			if n < 10:
				check(result == "dawn" and shift.clock_text() == "06:00","night %d: %s" % [n,result])
			else:
				check(shift.phase == "phone" and shift.command, "missing transfer")
				shift.tick(74.9)
				shift.act("help")
				check(result == "", "early help")
				shift.tick(0.11)
				shift.act("help")
				check(result == "help", "missing help")
	for bad in ["fight","escape"]:
		var end := sample(10)
		end._events.clear()
		end.tick(645)
		end.act(bad)
		check(result == bad and Shift.checkpoint(end.night) == 3, bad)
	print("TEN RULES: ", errors, " errors, 20 shifts, all endings")
	quit(0 if errors == 0 else 1)
