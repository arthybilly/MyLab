extends VBoxContainer

signal picked(item)
signal focus_requested
signal rename_requested
const UI = preload("res://workshop/widgets.gd")
var search := LineEdit.new()
var tree := Tree.new()
var count: Label
var entries := {}
var items: Node3D
var icons: Array
var syncing := false
var current

func build(objects, textures):
    items = objects
    icons = textures
    count = UI.label(self,"场景列表",16)
    add_child(search)
    search.placeholder_text = "搜索物体"
    search.clear_button_enabled = true
    search.add_theme_font_size_override("font_size",14)
    search.text_changed.connect(filter)
    add_child(tree)
    UI.grow(tree)
    tree.hide_root = true
    tree.create_item()
    tree.add_theme_font_size_override("font_size",14)
    tree.add_theme_stylebox_override("panel",UI.skin(Color("101e30"),3,5))
    tree.add_theme_stylebox_override("selected",UI.skin(Color("216486"),3,3))
    tree.add_theme_stylebox_override("selected_focus",UI.skin(Color("216486"),3,3))
    tree.focus_mode = FOCUS_NONE
    tree.item_selected.connect(func():
        if not syncing and tree.get_selected():
            picked.emit(tree.get_selected().get_metadata(0)))
    tree.item_activated.connect(func():
        focus_requested.emit()
        if tree.get_local_mouse_position().x>40:
            rename_requested.emit())

func add_entry(obj, index: int):
    var row := tree.create_item(tree.get_root(),index)
    row.set_metadata(0,obj)
    row.set_icon(0,icons[10 if obj.role=="spawn" else (8 if obj.kind==1 else 9) if obj.role=="target" else obj.kind if obj.kind<8 else 0])
    row.set_icon_max_width(0,28)
    entries[obj.uid] = row
    update_entry(obj)
    count.text = "场景列表     "+str(entries.size())

func update_entry(obj):
    var row: TreeItem = entries[obj.uid]
    row.set_text(0,obj.title)
    row.set_tooltip_text(0,obj.title+"   ·   F 聚焦   /   F2 重命名")
    row.visible = search.text.strip_edges()=="" or obj.title.containsn(search.text.strip_edges())

func remove_entry(obj):
    entries[obj.uid].free()
    entries.erase(obj.uid)
    count.text = "场景列表     "+str(entries.size())

func filter(_text):
    for obj in items.get_children():
        update_entry(obj)

func select(obj):
    syncing = true
    current = obj
    tree.deselect_all()
    if obj:
        var row: TreeItem = entries[obj.uid]
        if not row.visible:
            search.clear()
            filter("")
        row.select(0)
        tree.scroll_to_item(row)
    syncing = false


