extends Node

func _ready() -> void:
	var text := FileAccess.get_file_as_string("res://translations/ui.csv")
	if text.is_empty():
		push_warning("YardFPV: translations/ui.csv missing")
		return
	var lines := text.split("\n", false)
	if lines.is_empty():
		return
	var header := lines[0].split(",")
	for lang in range(1, header.size()):
		var tr := Translation.new()
		tr.locale = header[lang].strip_edges()
		for i in range(1, lines.size()):
			var line := lines[i].strip_edges()
			if line.is_empty():
				continue
			var cols := line.split(",")
			if cols.size() <= lang:
				continue
			tr.add_message(cols[0].strip_edges(), cols[lang].strip_edges())
		TranslationServer.add_translation(tr)
