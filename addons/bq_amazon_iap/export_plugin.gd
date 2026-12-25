@tool
extends EditorExportPlugin

const SDK := "com.amazon.device:amazon-appstore-sdk:3.0.9"

func _get_name() -> String:
	return "BQAmazonIAP"

func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid

func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([SDK])

func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	return '<meta-data android:name="org.godotengine.plugin.v2.AmazonIAP" android:value="com.bqsquad.amazoniap.AmazonIAP" />\n'
