extends Control
## Cena curta de transformação. A evolução já foi aplicada e salva; aqui só se mostra.

signal finished

var queue: Array[Dictionary] = []
var title: Label
var detail: Label
var next_button: Button
var preview: ModelPreview
var tween: Tween

func _ready() -> void:
	theme = UiKit.theme()
	var background := ColorRect.new()
	background.color = Color(0.04, 0.08, 0.15)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	UiKit.safe_margin(self).add_child(center)
	var column := UiKit.box(true, 20)
	column.custom_minimum_size.x = 700
	center.add_child(column)
	title = UiKit.label("", 34)
	column.add_child(title)
	preview = ModelPreview.new(260.0)
	column.add_child(preview)
	detail = UiKit.label("")
	column.add_child(detail)
	next_button = UiKit.button("Continuar", _next)
	column.add_child(next_button)

func play(evolved: Array[Dictionary]) -> void:
	queue = evolved.duplicate()
	_next()

func _next() -> void:
	if queue.is_empty():
		finished.emit()
		return
	var step: Dictionary = queue.pop_front()
	title.text = "%s está evoluindo!" % step["from"]
	detail.text = " "
	next_button.disabled = true
	preview.show_model(step["fromId"])
	preview.holder.scale = Vector3.ONE
	Sfx.play("evolve")
	tween = create_tween()
	for i in 3:
		tween.tween_property(preview.holder, "scale", Vector3.ONE * 1.15, 0.25)
		tween.tween_property(preview.holder, "scale", Vector3.ONE * 0.75, 0.25)
	tween.tween_callback(preview.show_model.bind(str(step["toId"])))
	tween.tween_property(preview.holder, "scale", Vector3.ONE, 0.4).from(Vector3.ONE * 0.2).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(func() -> void:
		title.text = "%s evoluiu para %s!" % [step["from"], step["to"]]
		detail.text = " " if step["learned"].is_empty() else "Aprendeu %s." % ", ".join(step["learned"])
		next_button.disabled = false
		next_button.grab_focus())
