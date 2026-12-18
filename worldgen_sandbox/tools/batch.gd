extends SceneTree
## Checks a range of seeds. Exit code 1 when any seed has a finding.
##   godot --headless -s res://tools/batch.gd -- --from=1 --count=100 [--out=report.json]

const Generator := preload("res://gen/world_generator.gd")
const Validator := preload("res://check/validator.gd")


func _init() -> void:
	var args := {"from": "1", "count": "100", "out": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var rows := []
	var flagged := 0
	for s in range(int(args.from), int(args.from) + int(args.count)):
		var m := Generator.generate(s)
		var row := {"seed": s, "findings": []}
		if m.is_empty():
			row.findings = [{"code": "no_layout", "detail": "generator gave up"}]
		else:
			var r := Validator.check(m)
			for f in r.findings:
				row.findings.append({"code": f.code, "cell": [f.cell.x, f.cell.y, f.cell.z], "detail": f.detail})
			row["stats"] = r.stats
			row["attempt"] = m.attempt
			row["digest"] = m.world.digest()
			row["main_rooms"] = m.main.size()
			for k: String in ["branch", "loop"]:
				row[k] = m.corridors.filter(func(c: Dictionary) -> bool: return c.kind == StringName(k)).size()
			row["rooms"] = m.rooms.map(func(x: Dictionary) -> String: return x.id)
		if not row.findings.is_empty():
			flagged += 1
			for f in row.findings:
				print("seed %d  %s  %s  %s" % [s, f.code, f.get("cell", ""), f.detail])
		rows.append(row)
	if args.out != "":
		var file := FileAccess.open(args.out, FileAccess.WRITE)
		file.store_string(JSON.stringify(rows))
	print("seeds %s+%s: %d checked, %d flagged" % [args.from, args.count, rows.size(), flagged])
	quit(1 if flagged > 0 else 0)
