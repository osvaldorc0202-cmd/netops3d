class_name TerminalUI
extends CanvasLayer
## Terminal táctil: ocupa la mitad superior (para que el teclado virtual de Android no la tape)
## y tiene botones rápidos: Tab, flechas, ping, ip a, sudo, nano.

signal opened
signal closed

const COMMANDS := ["help", "clear", "exit", "hostname", "ip", "ping", "arp", "ethtool", "sensors", "nano", "show", "whoami"]

var cli: TerminalCLI
var _out: RichTextLabel
var _in: LineEdit
var _prompt: Label
var _title: Label
var _root: PanelContainer
var _history: Array[String] = []
var _hist_i := 0
var _busy := false

func _ready() -> void:
    layer = 20
    _root = PanelContainer.new()
    _root.set_anchors_preset(Control.PRESET_TOP_WIDE)
    _root.anchor_bottom = 0.55
    _root.offset_bottom = 0
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.03, 0.05, 0.04, 0.97)
    sb.set_content_margin_all(8)
    _root.add_theme_stylebox_override("panel", sb)
    add_child(_root)
    var vb := VBoxContainer.new()
    _root.add_child(vb)
    # Cabecera
    var head := HBoxContainer.new()
    vb.add_child(head)
    _title = Label.new()
    _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(_title)
    head.add_child(_btn("Cerrar", close))
    # Salida
    _out = RichTextLabel.new()
    _out.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _out.scroll_following = true
    _out.add_theme_color_override("default_color", Color(0.55, 1.0, 0.65))
    _out.add_theme_font_size_override("normal_font_size", 17)
    vb.add_child(_out)
    # Botones rápidos
    var quick := HBoxContainer.new()
    vb.add_child(quick)
    quick.add_child(_btn("Tab", _autocomplete))
    quick.add_child(_btn("↑", func(): _history_step(-1)))
    quick.add_child(_btn("↓", func(): _history_step(1)))
    quick.add_child(_btn("ping", func(): _append("ping ")))
    quick.add_child(_btn("ip a", func(): _submit("ip a")))
    quick.add_child(_btn("sudo", _sudo))
    quick.add_child(_btn("nano", func(): _append("nano ")))
    # Entrada
    var row := HBoxContainer.new()
    vb.add_child(row)
    _prompt = Label.new()
    row.add_child(_prompt)
    _in = LineEdit.new()
    _in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _in.custom_minimum_size.y = 44
    _in.add_theme_font_size_override("font_size", 18)
    _in.text_submitted.connect(_submit)
    row.add_child(_in)
    visible = false

func _btn(text: String, cb: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE    # no roba el foco (el teclado virtual no se cierra)
    b.custom_minimum_size = Vector2(70, 44)
    b.pressed.connect(cb)
    return b

func open(dev: NetDevice) -> void:
    cli = TerminalCLI.new(dev, get_tree())
    cli.printed.connect(func(t: String): _out.add_text(t + "\n"))
    cli.cleared.connect(func(): _out.clear())
    cli.exit_requested.connect(close)
    _title.text = "Terminal - %s" % dev.hostname
    _prompt.text = cli.prompt()
    _out.clear()
    _out.add_text(cli.banner() + "\n")
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    visible = true
    opened.emit()
    _in.grab_focus()

func close() -> void:
    if not visible:
        return
    visible = false
    _in.release_focus()
    DisplayServer.virtual_keyboard_hide()
    closed.emit()

func _submit(text: String) -> void:
    if _busy or cli == null:
        return
    _out.add_text(cli.prompt() + text + "\n")
    if text.strip_edges() != "":
        _history.append(text)
    _hist_i = _history.size()
    _in.text = ""
    _busy = true
    await cli.run(text)
    _prompt.text = cli.prompt()      # por si cambió el hostname
    _busy = false

func _append(s: String) -> void:
    _in.text += s
    _focus_end()

func _sudo() -> void:
    if not _in.text.begins_with("sudo "):
        _in.text = "sudo " + _in.text
    _focus_end()

func _focus_end() -> void:
    _in.caret_column = _in.text.length()
    _in.grab_focus()

func _history_step(d: int) -> void:
    if _history.is_empty():
        return
    _hist_i = clampi(_hist_i + d, 0, _history.size())
    _in.text = "" if _hist_i == _history.size() else _history[_hist_i]
    _focus_end()

func _autocomplete() -> void:
    var t := _in.text
    if t.contains(" "):
        return
    var found: Array[String] = []
    for c in COMMANDS:
        if c.begins_with(t):
            found.append(c)
    if found.size() == 1:
        _in.text = found[0] + " "
        _focus_end()
    elif found.size() > 1:
        _out.add_text("  ".join(PackedStringArray(found)) + "\n")

func _unhandled_input(e: InputEvent) -> void:
    if visible and e.is_action_pressed("ui_cancel"):
        close()
