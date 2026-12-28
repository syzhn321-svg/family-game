@tool
extends EditorPlugin

var _export_plugin: EditorExportPlugin = null


func _enter_tree() -> void:
	_export_plugin = AndroidMicCaptureExportPlugin.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null


class AndroidMicCaptureExportPlugin extends EditorExportPlugin:
	func _get_name() -> String:
		return "AndroidMicCapture"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray(["android_mic_capture/bin/android_mic_capture.aar"])
