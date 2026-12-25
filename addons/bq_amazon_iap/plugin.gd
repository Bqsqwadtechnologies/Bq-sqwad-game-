@tool
extends EditorPlugin
## Enabled only by .github/workflows/amazon-release.yml. Adds the Amazon Appstore SDK + the AmazonIAP v2 plugin
## meta-data to the Android gradle build (the Java source is copied in by the workflow).
var _exp: EditorExportPlugin

func _enter_tree() -> void:
	_exp = preload("res://addons/bq_amazon_iap/export_plugin.gd").new()
	add_export_plugin(_exp)

func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null
