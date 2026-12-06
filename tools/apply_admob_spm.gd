extends SceneTree

## R93.2: runs the AdMob plugin's own post-export Xcode step for headless iOS exports.
## On Godot 4.7 the plugin writes admob_spm/Package.swift in _export_end(), then patches
## project.pbxproj through call_deferred(); a headless --export-release quits before that
## deferred call runs, so the Xcode project never links the Google Mobile Ads / UMP packages.
## tools/export_mobile.py calls this right after the export and then verifies the result.
## Usage: godot --headless --path . --script res://tools/apply_admob_spm.gd -- <project.pbxproj>

const PbxprojService := preload("res://addons/admob/internal/services/pbxproj_service.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not FileAccess.file_exists(args[0]):
		printerr("ADMOB_SPM_PATCH needs the exported project.pbxproj path")
		quit(2)
		return
	PbxprojService.patch(args[0])
	var content := FileAccess.get_file_as_string(args[0])
	var linked := content.contains("XCLocalSwiftPackageReference \"admob_spm\"") and content.contains("PoingGodotAdMobDeps in Frameworks")
	print("ADMOB_SPM_PATCH linked=%s" % str(linked))
	quit(0 if linked else 1)
