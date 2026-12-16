extends Node
# Melvor Idle 2 简体中文翻译 - 运行时文字替换
#
# 覆盖层做法与本脚本结构，以 bmlee9527 / YukoCat 的繁体中文社区包为参考：
#   https://github.com/bmlee9527/melvor-idle-2-zh-tw
#   Steam 指南：https://steamcommunity.com/sharedfiles/filedetails/?id=3841417206
# 感谢他们公开了 Godot override.cfg + 松散 PO + 运行时 GDScript 这条安装路径。
# Melvor Mod Loader 版由 C# 入口（ZhCNLocalization.dll）在运行时载入本脚本，
# 不再使用覆盖层的 override.cfg，以免和 Loader 抢同一份配置。
# 桥接方式参考了 CyPh3R 的 Localization Pack（Mod Loader 版）：
#   https://github.com/Mr-CyPh3R/Melvor-Idle-2-Localization-Pack
# 本文件已改为语系 zh_CN、简体用词，并补上复数 msgstr[1] 样板与时间单位二次替换；
# 译文内容来自我们自己的简体中文包，不是繁体社区包或 Localization Pack 的译文。
#
# 游戏有些文字是程序直接显示原文、没有经过翻译系统，翻译文件管不到。
# 这个脚本检查 Label / RichTextLabel / Button 的文字：新控件立刻处理；
# 被游戏改回英文过的每帧检查；其余轮流检查（每帧 1/8）。
# 能在翻译文件里找到对应中文的就换掉，并处理数字样板、时间单位、逗号列表等格式。
# 只在游戏语言设为简体中文（zh_CN）时动作；切回英文时，把改过的文字还原成原文。

# ---------------------------------------------------------------------------
# 常量与对照表
# 加译法或特例时先改这里。LOG_UNTRANSLATED / DEBUG 默认关闭，排查漏译时再打开。
# ---------------------------------------------------------------------------
# 设成 true 会把仍是英文的文字记到 user://zh_CN_untranslated.txt，方便补翻译
# Windows 实际路径：%APPDATA%\Games By Malcs\Melvor Idle 2\zh_CN_untranslated.txt
const LOG_UNTRANSLATED := false
const LOG_PATH := "user://zh_CN_untranslated.txt"
const PO_NAME := "zh_CN.po"
# 调试用：记录每段英文文字的节点类型与替换结果，以及每 600 帧的耗时
const DEBUG := false
const DEBUG_PATH := "user://zh_CN_debug.txt"
const CACHE_LIMIT := 20000
# 语言设置按钮上，Godot 可能显示英文语系名；改成本包的显示名
const LANG_BUTTON_NAMES := {
	"Chinese, China": "简体中文",
	"Chinese": "简体中文",
	"Chinese (Simplified)": "简体中文",
	"Chinese (Simplified), China": "简体中文",
	"Chinese, Simplified": "简体中文",
}

const UNITS := {
	"day": "天", "days": "天",
	"hour": "小时", "hours": "小时",
	"minute": "分钟", "minutes": "分钟",
	"second": "秒", "seconds": "秒",
}
# 中英混合的句子里直接替换的片语
const PHRASES := {
	"less than ": "不到 ",
}

# 灵巧障碍卡片右上角状态。C# UpdateObstacleStatus 用 Status.Clear(); Status.AppendText(bbcode)
# 写死英文，不经过翻译系统。append_text 不更新 text，_check 走 built 路径，
# s = get_parsed_text() 得到纯文本 Waiting / Success 等。
# 官方只在 Bind 与 StatusChanged 时调用（非每帧），BBCode 与下表键一致。
# 但写回中文后若 _last 误存滞后的英文 get_parsed_text，下帧 s == _last 会跳过，英文锁死；
# 且 _sets>=2 才进 _hot 时，状态一更新可能要等冷队列才换回中文。
# 命中本表后立刻进 _hot，_last 用译文去标签后的中文纯文本。
# po 已有 msgid "Waiting" →「等待中」（捏窃配方界面），这里必须在 _tr 之前拦截，
# 灵巧用「等待」。不要改那条 po，也不要新增通用 msgid "Success" / "Failed"。
# 键同时覆盖 BBCode 原串和纯文本；值一律是带原始加粗/颜色的译文，built 写回才不会丢掉样式。
const AGILITY_OBSTACLE_STATUS := {
	"[b]Waiting[/b]": "[b]等待[/b]",
	"Waiting": "[b]等待[/b]",
	"[b][color=aqua]Attempting[/color][/b]": "[b][color=aqua]尝试中[/color][/b]",
	"Attempting": "[b][color=aqua]尝试中[/color][/b]",
	"[b][color=green]Success[/color][/b]": "[b][color=green]成功[/color][/b]",
	"Success": "[b][color=green]成功[/color][/b]",
	"[b][color=orange_red]Failed[/color][/b]": "[b][color=orange_red]失败[/color][/b]",
	"Failed": "[b][color=orange_red]失败[/color][/b]",
	"[b][color=grey]Yeeted[/color][/b]": "[b][color=grey]已捷径[/color][/b]",
	"Yeeted": "[b][color=grey]已捷径[/color][/b]",
	"[b][color=orange]Skipped[/color][/b]": "[b][color=orange]跳过[/color][/b]",
	"Skipped": "[b][color=orange]跳过[/color][/b]",
	"Status: No idea I think it broke": "状态异常",
}

# 狩猎日志页 JournalTabBar 的三个子分类标签。写在 hunting_journal_view.tscn
# 的 tab_0/title、tab_1/title、tab_2/title，官方 po 未收录（抽取不到 TabBar 标题），
# TabBar 也没有 .text，现有 Label / RichTextLabel / Button 扫描管不到。
# 只改节点名为 JournalTabBar 的标题，避免误伤其他界面里单独出现的 Journal / Collectables。
# 不往 po 里加这些过于宽泛的 msgid。
# 「Rare Species」沿用包内已有译名「稀有品种」（如「已发现品种：」「稀有品种捕获数量」），不用「稀有物种」。
# 「Collectables」与物品后缀「（收藏品）」、以及「已发现收藏品：」一致。
# 「Journal」译作「日志」，以免和顶栏已译的「狩猎日志」重复。
const HUNTING_JOURNAL_TAB_TITLES := {
	"Journal": "日志",
	"Rare Species": "稀有品种",
	"Collectables": "收藏品",
}

const PRAYER_BASE_COSTS := {
	"Guard": 1,
	"守卫": 1,
	"Evade": 1,
	"躲避": 1,
	"Protect": 1,
	"防护": 1,
	"Strength": 1,
	"力量": 1,
	"Power": 1,
	"Will": 1,
	"意志": 1,
	"Piercing Guard": 1,
	"穿透守护": 1,
	"Protect Item": 4,
	"防护物品": 4,
	"Tough Skin": 3,
	"坚韧之肤": 3,
	"Steel Skin": 3,
	"钢铁之肤": 3,
	"Swiftness": 3,
	"迅捷": 3,
	"Ward": 3,
	"结界": 3,
	"Powerful Strength": 4,
	"强大力量": 4,
	"Broad Precision": 4,
	"广域精准": 4,
	"Elemental Lore": 4,
	"元素学识": 4,
	"Piercing Light": 3,
	"穿透之光": 3,
	"Unyielding Spirit": 5,
	"不屈精神": 5,
	"Guidance": 5,
	"导航": 5,
	"Battleharden": 6,
	"久经沙场": 6,
	"Vigilance": 5,
	"警觉": 5,
	"Elusion": 5,
	"逃避": 5,
	"Barrier": 5,
	"屏障": 5,
	"Chivalry": 7,
	"骑士精神": 7,
	"Deadeye": 7,
	"死射": 7,
	"Empowerment": 7,
	"赋能": 7,
	"Retribution": 8,
	"报应": 8,
	"Stoic": 7,
	"禁欲": 7,
	"Rally": 6,
	"团结": 6,
	"Awakening": 9,
	"苏醒": 9,
	"Piety": 9,
	"虔诚": 9,
	"Rigour": 9,
	"缜密": 9,
	"Augury": 9,
	"全知": 9,
	"Defiance": 6,
	"反抗": 6,
	"Faith": 10,
	"信仰": 10,
	"Radiance": 4,
	"光辉": 4,
	"Dispersion": 7,
	"弥散": 7,
	"Penance": 7,
	"忏悔": 7,
	"Solstice": 4,
	"至点": 4,
	"Zenith": 6,
	"天顶": 6,
	"Revelation": 9,
	"启示": 9,
	"Inhibitance": 1,
	"压制": 1,
}

# ---------------------------------------------------------------------------
# 状态
# 每帧检查全部控件太花时间，所以分三种：新出现的立刻处理；被游戏改回英文过的
#（计时器等）每帧检查；其余轮流检查，每帧 1/8。祝祭短时重试和 just_shown 是双保险。
# ---------------------------------------------------------------------------
const COLD_SLICES := 8
const PRAYER_RETRY_FRAMES := 90
var _nodes := {}      # instance_id -> Control
var _fresh := []      # 刚出现、还没检查过的 instance_id
var _cold := []       # 轮流检查的 instance_id
var _cold_pos := 0
var _hot := {}        # 每帧检查的 instance_id
var _agility_status_ids := {}  # 灵巧障碍 Status 节点的 instance_id（场景默认 text 非空，需始终读 parsed）
var _sets := {}       # instance_id -> 被脚本改写的次数
var _prayer_ids := {}          # 已知 BaseCostLabel 的 instance_id
var _prayer_retry := {}        # instance_id -> 剩余重试帧数
var _prayer_was_visible := {}  # instance_id -> 上一帧是否在树中可见
var _last := {}       # instance_id -> 上次看到（或写入）的文字
var _orig := {}       # instance_id -> 被改写前的英文，切回英文时还原用
var _popups := {}     # 弹出菜单 instance_id -> PopupMenu
var _popup_orig := {} # 弹出菜单 instance_id -> {选项索引: 英文}
var _journal_tabs := {}      # instance_id -> JournalTabBar
var _journal_tab_orig := {}  # instance_id -> {标签索引: 英文}
var _active := false  # 目前游戏语言是不是简体中文
var _cache := {}      # 原文 -> 替换结果
var _seen := {}
var _templates := {}  # 关键字 -> [{re, tokens, dst}]
var _rich := {}       # 去掉 BBCode 的原文 -> 带 BBCode 的译文
var _unit_re := RegEx.new()
var _latin_re := RegEx.new()
var _word_re := RegEx.new()
var _run_re := RegEx.new()
var _tag_re := RegEx.new()
var _space_re := RegEx.new()
var _cjk_re := RegEx.new()
var _ph_re := RegEx.new()
var _item_qty_re := RegEx.new()
var _leading_int_re := RegEx.new()
var _item_row_re := RegEx.new()
var _item_icon_re := RegEx.new()
var _pct_color_re := RegEx.new()
var _item_icons := {}
var _item_icons_scanned := false
var _ranch_ui := {}  # instance_id -> 是否位于畜牧界面
var _log: FileAccess
var _dbg: FileAccess
var _dbg_seen := {}
var _dbg_usec := 0
var _dbg_frames := 0

# ---------------------------------------------------------------------------
# 生命周期
# 只在 locale 为 zh_CN 时检查；切回英文时还原。process_priority 必须排在游戏写入文字之后。
# ---------------------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_unit_re.compile("(\\d+(?:[.,]\\d+)?) ?(days?|hours?|minutes?|seconds?)\\b")
	_latin_re.compile("[A-Za-z]{3,}")
	_word_re.compile("[A-Za-z]{3,}")
	_run_re.compile("[A-Za-z][A-Za-z']*(?: [A-Za-z][A-Za-z']*)*")
	_tag_re.compile("\\[img[^\\]]*\\][^\\[]*\\[/img\\]|\\[[^\\]]*\\]")
	_space_re.compile("\\s{2,}")
	_cjk_re.compile("[\\x{4e00}-\\x{9fff}]")
	_ph_re.compile("\\{[^{}]+\\}|\\[Player Name\\]|\\[Companion Name\\]")
	_leading_int_re.compile("^(\\d{1,3}(?:,\\d{3})*|\\d+)")
	_item_qty_re.compile("\\b([A-Z][A-Za-z0-9'-]*(?: (?!x )[A-Za-z0-9][A-Za-z0-9'-]*)*(?: \\([^)]+\\))?) x (\\d{1,3}(?:,\\d{3})+|\\d+)")
	_item_row_re.compile("(x (?:\\d{1,3}(?:,\\d{3})+|\\d+)(?: \\([^\\n]*?\\))?)(\\[img)")
	# 只匹配物品条目的字段顺序：DisplayName.Singular / Plural、Description、Icon（官方路径）
	_item_icon_re.compile("\"Singular\":\\s*\"([^\"]+)\"\\s*,\\s*\"Plural\":\\s*\"[^\"]+\"\\s*\\}\\s*,\\s*\"Description\":\\s*(?:null|\"[^\"]*\")\\s*,\\s*\"Icon\":\\s*\"(res://[^\"]+)\"")
	_pct_color_re.compile("\\(\\+(\\d+)\\s?%\\)")
	_load_templates()
	if LOG_UNTRANSLATED:
		_log = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if DEBUG:
		_dbg = FileAccess.open(DEBUG_PATH, FileAccess.WRITE)
	get_tree().node_added.connect(_track)
	_track_tree(get_tree().root)
	_reveal_language_button(get_tree().root)
	# 排在所有节点的 _process 之后执行：游戏每帧重设文字后立刻换掉，
	# 重绘排程还来得及在同一帧画出中文（frame_pre_draw 太晚，会一直显示英文）
	process_priority = 1 << 30

func _is_zh_cn() -> bool:
	# 只在简体中文时动作，避免与繁体包或其他 zh_* 语系互相干扰
	var loc := TranslationServer.get_locale().replace("-", "_")
	return loc == "zh_CN" or loc.begins_with("zh_CN_")

func _process(_delta: float) -> void:
	var zh := _is_zh_cn()
	if zh != _active:
		_active = zh
		if zh:
			# 刚切到中文：冷队列全部再检查一次；热控件本来每帧都会检查
			_last.clear()
			_prayer_retry.clear()
			_fresh.append_array(_cold)
			_cold.clear()
		else:
			_restore_all()
	if not _active:
		return
	_refresh_popups()
	_refresh_journal_tabs()
	if DEBUG:
		_refresh_timed()
	else:
		_refresh()


func _refresh_timed() -> void:
	var t0 := Time.get_ticks_usec()
	_refresh()
	_dbg_usec += Time.get_ticks_usec() - t0
	_dbg_frames += 1
	if _dbg_frames == 600 and _dbg:
		_dbg.store_line("#perf %d nodes (%d hot, %d prayer retry), %.3f ms/frame, %d fps" % [_nodes.size(), _hot.size(), _prayer_retry.size(), _dbg_usec / 600000.0, Engine.get_frames_per_second()])
		_dbg.flush()
		_dbg_frames = 0
		_dbg_usec = 0

# 切回英文：仍显示脚本写入文字的控件改回原文；游戏自己翻译的部分由游戏重绘
func _restore_all() -> void:
	for id in _orig.keys():
		var n = _nodes.get(id)
		if n == null or not is_instance_valid(n):
			continue
		var cur: String = n.text
		if n is RichTextLabel and (cur == "" or _agility_status_ids.has(id)):
			cur = n.get_parsed_text()
		var o: String = _orig[id]
		if n is RichTextLabel and (n.text == "" or _agility_status_ids.has(id)):
			n.clear()
			n.append_text(o)
		elif cur == _last.get(id, ""):
			n.text = o
	for pid in _popup_orig.keys():
		var p = instance_from_id(pid)
		if p is PopupMenu:
			for i in _popup_orig[pid]:
				if i < p.item_count:
					p.set_item_text(i, _popup_orig[pid][i])
	for jid in _journal_tab_orig.keys():
		var bar = instance_from_id(jid)
		if bar is TabBar:
			for i in _journal_tab_orig[jid]:
				if i < bar.tab_count:
					bar.set_tab_title(i, _journal_tab_orig[jid][i])
	_orig.clear()
	_popup_orig.clear()
	_journal_tab_orig.clear()
	_last.clear()
	_prayer_retry.clear()
	_hot.clear()
	_sets.clear()

# ---------------------------------------------------------------------------
# 跟踪与扫描
# 新控件入列后立刻 _check，再进入冷队列；热控件每帧检查；其余每帧扫 1/8。
# 节点释放时从队列和集合清掉。开着的 PopupMenu 每帧翻译（数量少）。
# 切到 zh_CN 时，把冷队列里的已见控件再检查一次。
# ---------------------------------------------------------------------------

func _track_tree(n: Node) -> void:
	_track(n)
	for c in n.get_children():
		_track_tree(c)

func _track(n: Node) -> void:
	if n is Button and String(n.name) == "LanguageSettingsButton":
		n.visible = TranslationServer.get_loaded_locales().size() > 1
	if n is Button and LANG_BUTTON_NAMES.has(n.text):
		n.text = LANG_BUTTON_NAMES[n.text]
	if n is Label or n is RichTextLabel or n is Button:
		var id := n.get_instance_id()
		var existing = _nodes.get(id)
		if existing == null or not is_instance_valid(existing):
			if _nodes.has(id):
				_forget_node(id)
			_nodes[id] = n
			_fresh.append(id)
			n.tree_exiting.connect(_on_tracked_exiting.bind(id), CONNECT_ONE_SHOT)
	elif n is PopupMenu:
		# 弹出菜单的选项不是文字控件（例如左下角的追踪时段「1 hour」），打开时才翻译
		_popups[n.get_instance_id()] = n
	elif n is TabBar and String(n.name) == "JournalTabBar":
		_journal_tabs[n.get_instance_id()] = n
		if _active:
			_translate_journal_tabbar(n)

# 游戏可能在打开菜单的同时才填入选项，所以每帧检查开着的菜单（数量很少）
func _refresh_popups() -> void:
	for id in _popups.keys():
		var p = _popups[id]
		if not is_instance_valid(p):
			_popups.erase(id)
			_popup_orig.erase(id)
		elif p.visible:
			_translate_popup(p)

func _translate_popup(p: PopupMenu) -> void:
	var id := p.get_instance_id()
	var orig: Dictionary = _popup_orig.get(id, {})
	for i in p.item_count:
		var s := p.get_item_text(i)
		var t := _convert(s)
		if "鸡肉" in t and (_is_ranch_chicken_context(t) or _in_ranching_ui(p)):
			t = _replace_animal_chicken_name(t)
		if t != s:
			if not _cjk_re.search(s):
				orig[i] = s
			p.set_item_text(i, t)
	if not orig.is_empty():
		_popup_orig[id] = orig

# 狩猎日志分类标签：只处理 JournalTabBar，按完整标题精确替换。
func _refresh_journal_tabs() -> void:
	for id in _journal_tabs.keys():
		var bar = _journal_tabs[id]
		if not is_instance_valid(bar):
			_journal_tabs.erase(id)
			_journal_tab_orig.erase(id)
		else:
			_translate_journal_tabbar(bar)

func _translate_journal_tabbar(bar: TabBar) -> void:
	var id := bar.get_instance_id()
	var orig: Dictionary = _journal_tab_orig.get(id, {})
	for i in bar.tab_count:
		var s := bar.get_tab_title(i)
		if not HUNTING_JOURNAL_TAB_TITLES.has(s):
			continue
		if not orig.has(i):
			orig[i] = s
		bar.set_tab_title(i, String(HUNTING_JOURNAL_TAB_TITLES[s]))
	if not orig.is_empty():
		_journal_tab_orig[id] = orig

func _on_tracked_exiting(id: int) -> void:
	_forget_node(id)


func _forget_node(id: int) -> void:
	_nodes.erase(id)
	_last.erase(id)
	_orig.erase(id)
	_ranch_ui.erase(id)
	_hot.erase(id)
	_agility_status_ids.erase(id)
	_sets.erase(id)
	_prayer_ids.erase(id)
	_prayer_retry.erase(id)
	_prayer_was_visible.erase(id)
	var fi: int = _fresh.find(id)
	if fi >= 0:
		_fresh.remove_at(fi)
	var ci: int = _cold.find(id)
	if ci >= 0:
		_cold.remove_at(ci)
		if _cold_pos > ci:
			_cold_pos -= 1
		if _cold_pos >= _cold.size():
			_cold_pos = 0

func _refresh() -> void:
	var fresh_ids: Array = _fresh.duplicate()
	_fresh.clear()
	for id in fresh_ids:
		if _check(id):
			# 与取消扫描前一致：通过首次检查的控件进入冷队列；热控件也会留在冷队列里
			_cold.append(id)
	for id in _hot.keys():
		_check(id)
	var batch := ceili(_cold.size() / float(COLD_SLICES))
	for i in batch:
		if _cold.is_empty():
			break
		if _cold_pos >= _cold.size():
			_cold_pos = 0
		var cid: int = _cold[_cold_pos]
		if _check(cid):
			if _cold_pos < _cold.size() and _cold[_cold_pos] == cid:
				_cold_pos += 1
		elif _cold_pos < _cold.size() and _cold[_cold_pos] == cid:
			# 控件已释放：从冷队列去掉；若 _forget_node 已经删过，这里不要误删下一个
			_cold.remove_at(_cold_pos)
	_refresh_prayer_costs()

# ---------------------------------------------------------------------------
# 祝祭基础消耗特例
# 场景占位写成了「10 + res://icon.svg + Prayer Points」。游戏只在 Bind() 时
# 用 clear/append_text 写入真实消耗，第一次打开或从其他页面回来时常常仍是占位符；
# 若按普通英文去翻译，会把错误的 10 和图标写死。
# 按同面板 NameLabel 查 PRAYER_BASE_COSTS，写成「%d [img] Prayer.png 祝祭点」。
# 无 icon.svg、数字已对、parsed 含「祝祭点」则不写。短时重试最多 90 帧；just_shown 再修。
# Strength / Power 都译「力量」、消耗都是 1，共享一条。
# ---------------------------------------------------------------------------

func _note_prayer_label(n: RichTextLabel, id: int) -> void:
	_prayer_ids[id] = true
	_prayer_was_visible[id] = n.is_visible_in_tree()
	if _fix_prayer_base_cost(n):
		_prayer_retry.erase(id)
	else:
		_prayer_retry[id] = PRAYER_RETRY_FRAMES
	# 通用扫描也会覆盖后改文字；标成热控件与取消扫描前一致，并配合短时重试
	_hot[id] = true

# 祝祭基础消耗双保险：短时重试，以及从隐藏变回可见时再修一次。主路径仍是全局 _hot/_cold 扫描。
func _refresh_prayer_costs() -> void:
	for id in _prayer_retry.keys():
		var n = _nodes.get(id)
		if n == null or not is_instance_valid(n):
			_forget_node(id)
			continue
		if _fix_prayer_base_cost(n):
			_prayer_retry.erase(id)
			continue
		var left: int = int(_prayer_retry[id]) - 1
		if left <= 0:
			_prayer_retry.erase(id)
		else:
			_prayer_retry[id] = left
	for id in _prayer_ids.keys():
		var n = _nodes.get(id)
		if n == null or not is_instance_valid(n):
			_forget_node(id)
			continue
		var vis: bool = n.is_visible_in_tree()
		var was: bool = bool(_prayer_was_visible.get(id, false))
		_prayer_was_visible[id] = vis
		if vis and not was:
			if _fix_prayer_base_cost(n):
				_prayer_retry.erase(id)
			else:
				_prayer_retry[id] = PRAYER_RETRY_FRAMES

func _leading_int(s: String) -> int:
	var m: RegExMatch = _leading_int_re.search(s.strip_edges())
	if m == null:
		return -1
	return int(m.get_string(1).replace(",", ""))

func _fix_prayer_base_cost(n: RichTextLabel) -> bool:
	var box: Node = n.get_parent()
	var name_l: Node = null
	if box != null:
		name_l = box.get_node_or_null("NameLabel")
		if name_l == null:
			name_l = box.find_child("NameLabel", true, false)
		if name_l == null and box.get_parent() != null:
			name_l = box.get_parent().find_child("NameLabel", true, false)
	if name_l == null or not (name_l is Label):
		return false
	var pname: String = name_l.text
	if pname == "" or pname.begins_with("<<<") or not PRAYER_BASE_COSTS.has(pname):
		return false
	var qty: int = int(PRAYER_BASE_COSTS[pname])
	var raw: String = n.text
	var parsed: String = raw
	if parsed == "":
		parsed = n.get_parsed_text()
	# 数字已经正确，且不是场景占位图标，就不要反复写
	if "icon.svg" not in raw and _leading_int(_plain_key(parsed)) == qty and "祝祭点" in parsed:
		return true
	var bb: String = "%d [img height=1.25em]res://Assets/Icons/Prayer.png[/img] 祝祭点" % qty
	n.clear()
	n.append_text(bb)
	return true

# 检查单个控件：语言按钮 / 祝祭 / 取文本 / 查表翻译 / 物品行 / 鸡语境 / 写回。

# 检查并替换一个控件的文字；控件已被释放时回传 false
# 灵巧障碍 Status：精确匹配整串（含 BBCode 或 get_parsed_text 纯文本）。
# 纯文本只在 RichTextLabel 的 built 路径（或节点名就是 Status）生效，
# 避免把捏窃界面的 "Waiting" 改成「等待」，也不把「Success Chance」等长句误换。
func _agility_obstacle_status(n: Node, s: String, built: bool) -> String:
	var key := s.strip_edges()
	if not AGILITY_OBSTACLE_STATUS.has(key):
		return ""
	if "[" in key:
		return String(AGILITY_OBSTACLE_STATUS[key])
	if n is RichTextLabel and (built or String(n.name) == "Status"):
		return String(AGILITY_OBSTACLE_STATUS[key])
	return ""


func _check(id: int) -> bool:
	var n = _nodes.get(id)
	if n == null or not is_instance_valid(n):
		_forget_node(id)
		return false
	var s: String = n.text
	if _apply_language_button(n, s):
		_last[id] = n.text
		return true
	if n is RichTextLabel and String(n.name) == "BaseCostLabel":
		_note_prayer_label(n, id)
		return true
	var built := false
	if _agility_status_ids.has(id) or (n is RichTextLabel and String(n.name) == "Status" and AGILITY_OBSTACLE_STATUS.has(s.strip_edges())):
		if not n.is_visible_in_tree():
			return true
		built = true
		s = n.get_parsed_text()
	elif s == "":
		if not (n is RichTextLabel) or not n.is_visible_in_tree():
			return true
		built = true
		s = n.get_parsed_text()
	if s == _last.get(id, ""):
		return true
	# 先比对文字（便宜），有变才检查是否可见；隐藏的控件等显示出来再处理
	if not built and not n.is_visible_in_tree():
		return true
	var agility := _agility_obstacle_status(n, s, built)
	if agility != "":
		_debug_log_text(n, s, agility, built)
		_commit_text(n, id, s, agility, built)
		# C# Bind / StatusChanged 会再次 Clear+AppendText 英文；命中障碍状态表后立刻进 _hot，
		# 同帧（process_priority 在游戏之后）换回中文，不要等 _sets>=2。
		# 同时记入 _agility_status_ids：场景默认 .text 为 "[b]Waiting[/b]" 非空，Godot 4 的
		# clear()/append_text() 不清空 .text，后续必须始终读 get_parsed_text()。
		_agility_status_ids[id] = true
		_hot[id] = true
		# append_text 后 get_parsed_text 可能仍滞后返回英文；若写入 _last，下帧 s == _last
		# 会直接 return，状态永久停在英文。_last 用译文去标签后的中文纯文本。
		var expected: String = _plain_key(agility)
		_last[id] = expected if expected != "" else agility
		return true
	var t := _lookup_or_convert(n, s, built)
	var item: Dictionary = _apply_item_lines(s, t, built)
	t = String(item.text)
	if bool(item.stop):
		# 已是中文的 built 行（如祝祭基础消耗）：保持游戏原来的 BBCode，不要覆盖
		_last[id] = s
		return true
	t = _apply_ranch_chicken(t, n, not built)
	_debug_log_text(n, s, t, built)
	_last[id] = _commit_text(n, id, s, t, built)
	return true

# 语言按钮：Godot 可能显示英文语系名，改成本包显示名。

func _apply_language_button(n: Node, s: String) -> bool:
	if n is Button and LANG_BUTTON_NAMES.has(s):
		n.text = LANG_BUTTON_NAMES[s]
		return true
	return false

func _reveal_language_button(n: Node) -> void:
	if n is Button and String(n.name) == "LanguageSettingsButton":
		n.visible = TranslationServer.get_loaded_locales().size() > 1
		return
	for c in n.get_children():
		_reveal_language_button(c)

# 查表或按规则翻译。精通公会等带图标英文先对去掉标签的纯文本查 _rich，以免对不上。
func _lookup_or_convert(n: Node, s: String, built: bool) -> String:
	var t := s
	var plain := _plain_key(s)
	if _rich.has(plain):
		t = _rich[plain]
	elif _rich.has(s.strip_edges()):
		t = _rich[s.strip_edges()]
	elif n is RichTextLabel and n.text != "" and "[" in n.text and _tr(n.text) != n.text:
		t = _tr(n.text)
	# 其他拼出来的富文本只能整段重写，会失去原本的图标和颜色，所以只处理不含中文的短句
	elif not built or (s.length() < 100 and not _cjk_re.search(s)):
		t = _convert(s)
		if t == s and plain != s and _tr(plain) != plain:
			t = _tr(plain)
	return t


# 畜牧详情等物品数量行：有 BBCode 原文时只替换片段；built 解析文本则重建带图标的行。
# stop=true 表示已是中文且不是物品数量行，调用方应保持原文并返回。
func _apply_item_lines(s: String, t: String, built: bool) -> Dictionary:
	if not built:
		t = _polish(t)
		if t != s:
			t = _break_item_rows(t)
		return {"text": t, "stop": false}
	var rebuilt: String = _rebuild_item_qty_bbcode(s, true)
	if rebuilt != "":
		return {"text": rebuilt, "stop": false}
	if _apply_item_qty(s) != s:
		# 有物品数量行但找不到官方图标路径：不改写，以免丢掉 [img]
		return {"text": s, "stop": false}
	if _cjk_re.search(s):
		return {"text": s, "stop": true}
	return {"text": _polish(t), "stop": false}


func _commit_text(n: Node, id: int, s: String, t: String, built: bool) -> String:
	if t != s:
		if not _cjk_re.search(s):
			if built and _apply_item_qty(s) != s:
				var orig_bb: String = _rebuild_item_qty_bbcode(s, false)
				_orig[id] = orig_bb if orig_bb != "" else s
			else:
				_orig[id] = s
		if built:
			n.clear()
			n.append_text(t)
			# append_text 不更新 text 属性；必须显式标注类型，4.7 无法对 get_parsed_text() 做 := 推断。
			# 灵巧障碍状态的 _last 在 _check 里改用译文去标签结果，不依赖这里可能滞后的 parsed。
			var parsed: String = n.get_parsed_text()
			if parsed != "":
				t = parsed
		else:
			n.text = t
		# 改写过又被游戏改回去，代表它会一直更新，之后每帧检查。
		# 灵巧 Status 在 _check 命中表时已立刻进 _hot，不依赖这里的 _sets>=2。
		var c: int = _sets.get(id, 0) + 1
		_sets[id] = c
		if c >= 2:
			_hot[id] = true
	return t


func _debug_log_text(n: Node, s: String, t: String, built: bool) -> void:
	if DEBUG and _dbg and not _dbg_seen.has(s) and _latin_re.search(s):
		_dbg_seen[s] = true
		_dbg.store_line("%s|%s|%s|%s => %s" % [n.get_class(), n.can_auto_translate(), built, s.c_escape(), t.c_escape()])
		_dbg.flush()

# ---------------------------------------------------------------------------
# 通用翻译
# 整句、去空白、逗号列表、{占位符} 样板、短词组，以及中文句子里夹着的英文。
# ---------------------------------------------------------------------------

func _convert(s: String) -> String:
	var key := s
	if _cache.has(key):
		return _cache[key]
	var t := _translate(s)
	if _cache.size() > CACHE_LIMIT:
		_cache.clear()
	_cache[key] = t
	if LOG_UNTRANSLATED and _log and t == s and _tr(s) == s and not _seen.has(s) and _latin_re.search(s):
		_seen[s] = true
		_log.store_line(s.c_escape())
		_log.flush()
	return t

func _translate(s: String) -> String:
	if s.is_empty() or not _latin_re.search(s):
		return s
	# 整句在翻译文件里
	# 有些节点标示会自动翻译、画面上却仍是英文，所以一律直接换成中文
	var t := _tr(s)
	if t != s:
		return _polish(t)
	# 前后有空白的情况
	var core := s.strip_edges()
	if core != s and _tr(core) != core:
		return _polish(s.replace(core, _tr(core)))
	# 「Stab, Slash, Crush」这类逗号列表：每一项都有翻译才换
	if ", " in s:
		var parts := s.split(", ")
		var out := PackedStringArray()
		for p in parts:
			var tp := _tr(p.strip_edges())
			if tp == p.strip_edges():
				out.clear()
				break
			out.append(tp)
		if out.size() == parts.size():
			return _polish("、".join(out))
	# 翻译文件里带 {0} 的样板：「5 Available」对上「{0:N0} Available」
	t = _match_template(s)
	if t != s:
		return _polish(t)
	# 短的英文词组逐字翻译：「Normal Resistance」→「普通抗性」，每个字都有翻译才换
	if not _cjk_re.search(s) and s.count(" ") < 4 and _run_re.search(s) and _run_re.search(s).get_string() == s:
		var words := PackedStringArray()
		for w in s.split(" "):
			var tw := _tr(w)
			if tw == w:
				words.clear()
				break
			words.append(tw)
		if not words.is_empty():
			return _polish("".join(words))
	var result := s
	# 中文句子里夹着的英文名称：「…后 Rune Essence 耗尽」
	if _cjk_re.search(s):
		result = _replace_runs(result)
		for p in PHRASES:
			result = result.replace(p, PHRASES[p])
	# 物品数量「Grain x 30」和时间单位「10 minutes」只替换其中片段
	return _polish(result)

func _tr(s: String) -> String:
	return String(TranslationServer.translate(s))

func _match_template(s: String) -> String:
	var tried := {}
	for wm in _word_re.search_all(s):
		var w := wm.get_string().to_lower()
		if tried.has(w) or not _templates.has(w):
			continue
		tried[w] = true
		for tpl in _templates[w]:
			var m: RegExMatch = tpl.re.search(s)
			if m == null:
				continue
			var out: String = tpl.dst
			var ok := true
			for i in tpl.tokens.size():
				var v := m.get_string(i + 1)
				var tv := _tr(v)
				# 「Level {0}」不该吃下整句「Level up your …」：占位符抓到没翻译的英文句子就不算符合
				if tv == v and v.count(" ") >= 2 and _latin_re.search(v):
					ok = false
					break
				out = out.replace(tpl.tokens[i], tv)
			if ok:
				return out
	return s

# 只替换 BBCode 标签以外的部分，避免动到图片路径。_plain_key 去掉标签；_replace_runs 只改标签外的英文。
func _plain_key(s: String) -> String:
	var t := s
	if "[" in t:
		t = _tag_re.sub(t, "", true)
	return _space_re.sub(t, " ", true).strip_edges()

func _replace_runs(s: String) -> String:
	var out := ""
	var pos := 0
	for m in _tag_re.search_all(s):
		out += _replace_runs_plain(s.substr(pos, m.get_start() - pos)) + m.get_string()
		pos = m.get_end()
	return out + _replace_runs_plain(s.substr(pos))

func _replace_runs_plain(s: String) -> String:
	var out := s
	for m in _run_re.search_all(s):
		var w := m.get_string()
		var t := _tr(w)
		if t != w:
			out = out.replace(w, t)
	return out

# ---------------------------------------------------------------------------
# 畜牧、物品数量行、鸡语境
# 动物「Chicken」与熟食共用 msgid「鸡肉」，不能改 po：只在活体语境把「鸡肉」改成「鸡」。
# 带图标的「物品名 x 数量」用 item_icons / MelvorBase.json 重建 BBCode，避免丢掉 [img]。
# ---------------------------------------------------------------------------

# 畜牧动物 Chicken 与熟食/配方「鸡肉」共用同一条 PluralName 词条。
# 不能改 po，否则仓库里的鸡肉和烹饪配方也会变成「鸡」。
# 只在饲养/围栏等动物语境，或畜牧界面节点里，把独立的「鸡肉」显示成「鸡」。
# 生鸡肉、鸡肉三明治、鸡肉味保持不变。
func _apply_ranch_chicken(s: String, n: Node, allow_parsed: bool) -> String:
	if not ("鸡肉" in s):
		return s
	if not allow_parsed and "[" not in s:
		return s
	# 同一句里是熟食/三明治物品图标、又没有畜牧动物图标时，保持「鸡肉」
	if "Assets/Items/Chicken" in s and "AnimalHusbandry" not in s:
		return s
	if _is_ranch_chicken_context(s) or _in_ranching_ui(n):
		return _replace_animal_chicken_name(s)
	return s

func _is_ranch_chicken_context(s: String) -> bool:
	if "AnimalHusbandry" in s:
		return true
	for m in ["围栏", "饲养", "抚摸", "漏喂", "赶走", "鸡舍", "想让你摸摸", "安然离去", "已经成年", "没吃上东西", "累计存活", "生了个宝宝", "快去照顾", "只鸡肉"]:
		if m in s:
			return true
	return false

func _in_ranching_ui(n: Node) -> bool:
	var id := n.get_instance_id()
	if _ranch_ui.has(id):
		return _ranch_ui[id]
	var found := false
	var cur: Node = n
	var hops := 0
	while cur != null and hops < 20:
		var nm := String(cur.name) + " " + cur.get_class()
		var scene := String(cur.scene_file_path)
		if "Ranching" in nm or "AddAnimal" in nm or "AnimalHusbandry" in nm or "Ranching" in scene or "AnimalHusbandry" in scene:
			found = true
			break
		cur = cur.get_parent()
		hops += 1
	_ranch_ui[id] = found
	return found

func _bbcode_prev_char(s: String, idx: int) -> String:
	var i := idx
	while i > 0:
		i -= 1
		var ch := s.substr(i, 1)
		if ch == "]":
			var k := s.rfind("[", i)
			if k >= 0:
				i = k
				continue
		if ch == " " or ch == "\t" or ch == "\n":
			continue
		return ch
	return ""

func _bbcode_following(s: String, idx: int) -> String:
	var i := idx
	var n := s.length()
	var out := ""
	while i < n and out.length() < 8:
		if s.substr(i, 1) == "[":
			var k := s.find("]", i)
			if k < 0:
				break
			i = k + 1
			continue
		out += s.substr(i, 1)
		i += 1
	return out

func _replace_animal_chicken_name(s: String) -> String:
	var out := ""
	var i := 0
	var n := s.length()
	while i < n:
		var j := s.find("鸡肉", i)
		if j < 0:
			out += s.substr(i)
			break
		var prev := _bbcode_prev_char(s, j)
		var rest := _bbcode_following(s, j + 2)
		if prev == "生" or rest.begins_with("三明治") or rest.begins_with("味"):
			out += s.substr(i, j + 2 - i)
			i = j + 2
			continue
		out += s.substr(i, j - i) + "鸡"
		i = j + 2
	return out

func _fix_water_element(s: String) -> String:
	if not ("水域" in s):
		return s
	return s.replace("水域元素", "流水元素").replace("来自水域的", "来自流水的").replace("魔法咒语水域", "魔法咒语流水")

func _polish(s: String) -> String:
	return _fix_water_element(_apply_units(_apply_item_qty(s)))

# 畜牧动物详情会把英文物品名填进「{1} x {2}」里，整段对不上翻译，也不能整段重写（会丢掉 [img] 图标）。
# 只替换物品名，图标、「 x 」、数量和后面的加成说明都保留。
func _item_name_tr(raw: String) -> PackedStringArray:
	var name: String = raw
	var trn: String = _tr(name)
	if trn == name:
		# 若正则把「and Grain」整段抓进来，从右边缩短到能翻译的物品名
		var words: PackedStringArray = raw.split(" ")
		var i: int = 1
		while i < words.size():
			var cand: String = " ".join(words.slice(i))
			var ct: String = _tr(cand)
			if ct != cand:
				name = cand
				trn = ct
				break
			i += 1
	return PackedStringArray([name, trn])

func _is_icon_gap_char(s: String, idx: int) -> bool:
	if idx < 0 or idx >= s.length():
		return false
	var code: int = s.unicode_at(idx)
	# 图标占位可能是普通空格、不间断空格，或对象替换符 U+FFFC
	return code == 0x20 or code == 0x00A0 or code == 0xFFFC

func _icon_gap_start(s: String, name_start: int) -> int:
	# 图标真正加载成功时，get_parsed_text() 会留下「图标空格 + 模板里 [/img] 后面的空格」，共两个空格。
	# 旧逻辑只看名字前一个字符，且要求再前一个是数字或换行，会把这种情况判成没有图标。
	var i: int = name_start - 1
	while _is_icon_gap_char(s, i):
		i -= 1
	return i + 1

func _item_icon_path(english_name: String) -> String:
	if _item_icons.has(english_name):
		return String(_item_icons[english_name])
	_load_item_icons()
	if _item_icons.has(english_name):
		return String(_item_icons[english_name])
	return ""

func _icon_map_candidates() -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	var exe: String = OS.get_executable_path().get_base_dir()
	if get_script():
		var script_path: String = String(get_script().resource_path)
		if script_path != "":
			paths.append(script_path.get_base_dir().path_join("item_icons.json"))
	for folder in ["mods/zh-CN", "Mods/zh-CN", "mod"]:
		paths.append(exe.path_join(folder).path_join("item_icons.json"))
	paths.append("res://mods/zh-CN/item_icons.json")
	paths.append("res://Mods/zh-CN/item_icons.json")
	paths.append("res://mod/item_icons.json")
	paths.append("user://item_icons.json")
	return paths

func _load_item_icons() -> void:
	if _item_icons_scanned:
		return
	_item_icons_scanned = true
	# 优先读汉化包里预生成的对照表，避免运行时解析 15MB 的 MelvorBase.json，也不依赖 res:// 是否可见
	var f: FileAccess = null
	for p in _icon_map_candidates():
		f = FileAccess.open(p, FileAccess.READ)
		if f != null:
			break
	if f != null:
		var raw_map: String = f.get_as_text()
		f.close()
		var data: Variant = JSON.parse_string(raw_map)
		if data is Dictionary:
			var d: Dictionary = data
			for k in d.keys():
				var path: String = String(d[k])
				if String(k) != "" and path != "":
					_item_icons[String(k)] = path
			if not _item_icons.is_empty():
				return
	# 对照表缺失时，再从游戏数据包里按官方字段顺序提取 Icon 路径
	f = FileAccess.open("res://Data/Packages/MelvorBase.json", FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var found: Array = _item_icon_re.search_all(raw)
	var i: int = 0
	while i < found.size():
		var m: RegExMatch = found[i]
		var name: String = m.get_string(1)
		var path: String = m.get_string(2)
		if name != "" and path != "":
			_item_icons[name] = path
		i += 1

# 把解析文本里的「[图标空格]Grain x 30」还原成带 [img] 的 BBCode。
# do_tr 为 true 时译出物品名；为 false 时保留英文名（切回英文时用来还原，并保住图标）。
# 找不到官方路径时回传空字符串，不改写，以免丢掉已有图标。
func _rebuild_item_qty_bbcode(s: String, do_tr: bool) -> String:
	var matches: Array = _item_qty_re.search_all(s)
	if matches.is_empty():
		return ""
	var out: String = ""
	var pos: int = 0
	var i: int = 0
	while i < matches.size():
		var m: RegExMatch = matches[i]
		var pair: PackedStringArray = _item_name_tr(m.get_string(1))
		var name: String = pair[0]
		var trn: String = pair[1] if do_tr else name
		var name_start: int = m.get_end(1) - name.length()
		var gap_start: int = _icon_gap_start(s, name_start)
		var path: String = _item_icon_path(name)
		if path == "":
			return ""
		out += s.substr(pos, gap_start - pos)
		out += "[img height=1.25em]%s[/img] " % path
		pos = name_start
		out += trn if trn != name else name
		pos = m.get_end(1)
		i += 1
	out += s.substr(pos)
	out = _apply_units(out)
	out = _pct_color_re.sub(out, "([color=green]+$1%[/color])", true)
	return _break_item_rows(out)

func _apply_item_qty(s: String) -> String:
	var out: String = ""
	var pos: int = 0
	var matches: Array = _item_qty_re.search_all(s)
	var i: int = 0
	while i < matches.size():
		var m: RegExMatch = matches[i]
		var pair: PackedStringArray = _item_name_tr(m.get_string(1))
		var name: String = pair[0]
		var trn: String = pair[1]
		var name_start: int = m.get_end(1) - name.length()
		out += s.substr(pos, name_start - pos)
		out += trn if trn != name else name
		pos = m.get_end(1)
		i += 1
	return out + s.substr(pos)

# 多个物品原本用 PushParagraph 分行；改写 text 后段落会丢，在相邻条目之间补换行。
func _break_item_rows(s: String) -> String:
	return _item_row_re.sub(s, "$1\n$2", true)

func _apply_units(s: String) -> String:
	var result := s
	for m in _unit_re.search_all(result):
		result = result.replace(m.get_string(), m.get_string(1) + " " + UNITS[m.get_string(2)])
	return result

# ---------------------------------------------------------------------------
# 语言包模板加载
# 从 zh_CN.po 读出含占位符的条目，做成正则样板，并给带图标的 msgid 建 _rich 对照。
# ---------------------------------------------------------------------------

func _po_candidates() -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	var exe := OS.get_executable_path().get_base_dir()
	if get_script():
		var script_path := String(get_script().resource_path)
		if script_path != "":
			paths.append(script_path.get_base_dir().path_join(PO_NAME))
	for folder in ["mods/zh-CN", "Mods/zh-CN", "mod"]:
		paths.append(exe.path_join(folder).path_join(PO_NAME))
	paths.append("res://mods/zh-CN/" + PO_NAME)
	paths.append("res://Mods/zh-CN/" + PO_NAME)
	paths.append("res://mod/" + PO_NAME)
	paths.append("user://" + PO_NAME)
	return paths

func _load_templates() -> void:
	# Windows 版的翻译文件在游戏文件夹的 mod 里；若有人参考繁体包的 Mac 做法，也会试 user://
	var f: FileAccess = null
	for p in _po_candidates():
		f = FileAccess.open(p, FileAccess.READ)
		if f != null:
			break
	if f == null:
		return
	var cur := {}
	var field := ""
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.begins_with("msgid_plural "):
			field = "msgid_plural"
			cur[field] = _unquote(line.substr(13))
		elif line.begins_with("msgid "):
			_add_template(cur)
			cur = {}
			field = "msgid"
			cur[field] = _unquote(line.substr(6))
		elif line.begins_with("msgstr[0] "):
			field = "msgstr"
			cur[field] = _unquote(line.substr(10))
		elif line.begins_with("msgstr[1] "):
			# 保留复数译文，供 msgid_plural 样板使用（目标进度 Current / Max 等）
			field = "msgstr1"
			cur[field] = _unquote(line.substr(10))
		elif line.begins_with("msgstr "):
			field = "msgstr"
			cur[field] = _unquote(line.substr(7))
		elif line.begins_with("\"") and field != "":
			cur[field] += _unquote(line)
		else:
			field = ""
	_add_template(cur)

func _unquote(q: String) -> String:
	return q.substr(1, q.length() - 2).c_unescape()

func _add_template(e: Dictionary) -> void:
	if not e.has("msgid") or e.get("msgstr", "") == "":
		return
	_build_template(e.msgid, e.msgstr)
	if "[" in e.msgid and not "{" in e.msgid:
		_rich[_plain_key(e.msgid)] = e.msgstr
		var raw_msgid := _tag_re.sub(e.msgid, "", true).strip_edges()
		if raw_msgid != "":
			_rich[raw_msgid] = e.msgstr
	if e.has("msgid_plural"):
		var pdst: String = e.get("msgstr1", "")
		if pdst == "":
			pdst = e.get("msgstr", "")
		if pdst != "":
			_build_template(e.msgid_plural, pdst)
			if "[" in e.msgid_plural and not "{" in e.msgid_plural:
				_rich[_plain_key(e.msgid_plural)] = pdst
				var raw_plural := _tag_re.sub(e.msgid_plural, "", true).strip_edges()
				if raw_plural != "":
					_rich[raw_plural] = pdst

func _build_template(src: String, dst: String) -> void:
	# 任务概要等会先把 [Player Name] / [Companion Name] 换成角色名再写入界面，
	# 这些句子通常超过 150 字，也没有 {0}，旧逻辑不会做成样板，概要就会一直停在英文。
	var has_named := "[Player Name]" in src or "[Companion Name]" in src
	if not has_named and (src.length() > 150 or not "{" in src):
		return
	var pattern := "^"
	var tokens := []
	var literal := ""
	var pos := 0
	for m in _ph_re.search_all(src):
		var lit := src.substr(pos, m.get_start() - pos)
		literal += lit + " "
		pattern += _escape(lit) + "(.+?)"
		tokens.append(m.get_string())
		pos = m.get_end()
	if tokens.is_empty():
		return
	var tail := src.substr(pos)
	literal += tail
	pattern += _escape(tail) + "$"
	for m in _ph_re.search_all(dst):
		if not tokens.has(m.get_string()):
			return
	# 用最长的英文字当索引，没有英文字的样板（如「{0}: {1}」）太笼统，不采用
	var key := ""
	for wm in _word_re.search_all(literal):
		if wm.get_string().length() > key.length():
			key = wm.get_string()
	if key == "":
		return
	var re := RegEx.new()
	if re.compile(pattern) != OK:
		return
	key = key.to_lower()
	if not _templates.has(key):
		_templates[key] = []
	_templates[key].append({"re": re, "tokens": tokens, "dst": dst})

func _escape(s: String) -> String:
	var out := ""
	for c in s:
		if c in "\\.^$|?*+()[]{}":
			out += "\\"
		out += c
	return out
