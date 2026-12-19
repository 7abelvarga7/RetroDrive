extends RefCounted
# Driver and vehicle preferences are small independent ConfigFiles. Never
# truncate one in place. Keep the last known readable generation for recovery.
var loaded := false
var restored := false
var protected := false

func read(path: String,config: ConfigFile) -> bool:
	if loaded: return not protected
	loaded = true
	var found := false
	for suffix in ["",".bak"]:
		var source: String = path+suffix
		if not FileAccess.file_exists(source): continue
		found = true
		var candidate := ConfigFile.new()
		if candidate.load(source)!=OK or candidate.get_sections().is_empty(): continue
		restored = not suffix.is_empty()
		config.clear()
		for section in candidate.get_sections():
			for key in candidate.get_section_keys(section):
				config.set_value(section,key,candidate.get_value(section,key))
		return true
	protected = found
	return not protected

func write(path: String,config: ConfigFile) -> bool:
	if protected: return false
	var dst := ProjectSettings.globalize_path(path)
	var temp := dst+".new"
	if config.save(temp)!=OK: return false
	var probe := ConfigFile.new()
	if probe.load(temp)!=OK or probe.get_sections().is_empty(): return false
	if FileAccess.file_exists(dst) and not restored:
		if DirAccess.copy_absolute(dst,dst+".bak.new")!=OK: return false
		if DirAccess.rename_absolute(dst+".bak.new",dst+".bak")!=OK: return false
	if DirAccess.rename_absolute(temp,dst)!=OK: return false
	restored = false
	return true

static func number(cfg: ConfigFile,section: String,key: String,initial: int,lo: int,hi: int) -> int:
	var value: Variant = cfg.get_value(section,key,initial)
	return clampi(value,lo,hi) if value is int else initial
