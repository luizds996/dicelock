class_name BatchExporter
extends RefCounted

## Generates clean offline printable HTML recovery cards for batch passphrases.
## Only writes to disk when the user explicitly clicks Export.


static func build_printable_html(results: Array[PassphraseResult], title: String = "DiceLock Offline Recovery Sheet") -> String:
	var rows := ""
	for i in range(results.size()):
		var res := results[i]
		var dice_list: PackedStringArray = PackedStringArray()
		for e in res.entries:
			dice_list.append(e.dice_key)
		var safe_phrase := _escape_html(res.passphrase)
		var safe_dice := _escape_html(" · ".join(dice_list))
		rows += (
			"<tr>"
			+ "<td class='idx'>#%d</td>" % (i + 1)
			+ "<td class='phrase'>%s</td>" % safe_phrase
			+ "<td class='dice'>%s</td>" % safe_dice
			+ "<td class='bits'>%.1f bits</td>" % res.entropy_bits
			+ "<td class='notes'></td>"
			+ "</tr>\n"
		)

	return (
		"<!DOCTYPE html>\n"
		+ "<html lang='en'>\n<head>\n<meta charset='utf-8'>\n"
		+ "<title>%s</title>\n" % _escape_html(title)
		+ "<style>\n"
		+ "body{font-family:-apple-system,Segoe UI,Roboto,sans-serif;color:#1a1816;margin:32px;}\n"
		+ "h1{font-size:20px;margin:0 0 4px 0;}\n"
		+ ".sub{color:#5a554e;font-size:12px;margin-bottom:18px;}\n"
		+ "table{width:100%%;border-collapse:collapse;font-size:13px;}\n"
		+ "th,td{border:1px solid #ccc;padding:9px 10px;text-align:left;}\n"
		+ "th{background:#f4f1ea;font-size:11px;text-transform:uppercase;letter-spacing:0.05em;}\n"
		+ ".phrase{font-family:'JetBrains Mono','SF Mono',Consolas,monospace;font-size:14px;font-weight:600;}\n"
		+ ".dice{font-family:monospace;color:#555;font-size:12px;}\n"
		+ ".notes{width:160px;}\n"
		+ ".footer{margin-top:16px;font-size:11px;color:#666;}\n"
		+ "</style>\n</head>\n<body>\n"
		+ "<h1>%s</h1>\n" % _escape_html(title)
		+ "<div class='sub'>Generated 100%% offline by DiceLock using OS CSPRNG &amp; EFF Diceware wordlists. Store securely and delete this file after printing.</div>\n"
		+ "<table>\n<thead><tr><th>#</th><th>Passphrase</th><th>Dice Rolls</th><th>Entropy</th><th>Account / Label</th></tr></thead>\n"
		+ "<tbody>\n%s</tbody>\n</table>\n" % rows
		+ "<div class='footer'>EFF Wordlists licensed under CC BY 3.0 US (eff.org/dice).</div>\n"
		+ "</body>\n</html>\n"
	)


static func save_html(path: String, results: Array[PassphraseResult]) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(build_printable_html(results))
	file.close()
	return OK


static func _escape_html(s: String) -> String:
	return (
		s.replace("&", "&amp;")
		.replace("<", "&lt;")
		.replace(">", "&gt;")
		.replace("\"", "&quot;")
		.replace("'", "&#39;")
	)
