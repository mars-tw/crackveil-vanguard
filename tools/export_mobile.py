"""Export unsigned native projects and verify real artifacts; no store operations."""
import argparse
import hashlib
import json
import os
import pathlib
import platform
import plistlib
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
# First headless startup loads the UI theme before Godot has written font data.
THEME_PRELOAD = re.compile(
    r"NotoSansCJKtc-Regular-UI-Subset|default_theme\.tres|Error loading custom project theme|res://\.godot/imported/"
)


def diagnostic_lines(output):
    lines = []
    capture_following = 0
    for line in output.splitlines():
        if re.search(r"token|password|secret|private.?key|authorization|BEGIN ", line, re.I):
            continue
        stripped = line.strip()[:240]
        if re.search(r"SCRIPT ERROR:|Parse Error:|Project export.*failed|ERROR:|No export template|configuration error", line, re.I):
            lines.append(stripped)
            if re.search(r"configuration error|No export template", line, re.I):
                capture_following = 6
            continue
        if capture_following and stripped:
            lines.append(stripped)
            capture_following -= 1
    return lines


def run(arguments, log=None, timeout=900, env=None, tolerate_theme_preload=False):
    result = subprocess.run([str(a) for a in arguments], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=timeout, env=env, cwd=ROOT)
    output = result.stdout + result.stderr
    if log:
        log.write_text(output, encoding="utf-8")
    if result.returncode or re.search(r"SCRIPT ERROR:|Parse Error:|Project export.*failed", output):
        lines = diagnostic_lines(output)
        preload_only = bool(lines) and all(THEME_PRELOAD.search(line) for line in lines)
        if tolerate_theme_preload and preload_only and "Traceback (most recent call last)" not in output:
            return output
        if not lines:
            lines = [line.strip()[:240] for line in output.splitlines() if line.strip()][-8:]
        raise RuntimeError("Native command failed (exit " + str(result.returncode) + "): " + " | ".join(lines)[:900])
    return output


# R93.2: the AdMob plugin (Godot 4.7) writes admob_spm/Package.swift during the iOS export, but
# links that local Swift package into the Xcode project through call_deferred(); a headless
# --export-release exits before the deferred call runs, so Google Mobile Ads and UMP were never
# linked. The export now runs the plugin's own patch (tools/apply_admob_spm.gd) and fails unless
# the Xcode project really references the package and the package pins both Google SDKs.
IOS_SPM_PACKAGES = {
    "https://github.com/googleads/swift-package-manager-google-mobile-ads.git": "GoogleMobileAds",
    "https://github.com/googleads/swift-package-manager-google-user-messaging-platform.git": "GoogleUserMessagingPlatform",
}
IOS_SPM_LOCAL_REF = 'XCLocalSwiftPackageReference "admob_spm"'


def verify_ios_spm(target, name):
    package = target / "admob_spm" / "Package.swift"
    pbxproj = target / (name + ".xcodeproj") / "project.pbxproj"
    if not package.is_file():
        raise ValueError("AdMob Swift package admob_spm/Package.swift was not generated")
    swift = package.read_text(encoding="utf-8")
    pinned = {}
    for url, product in IOS_SPM_PACKAGES.items():
        version = re.search(r'\.package\(url: "' + re.escape(url) + r'", exact: "(\d+\.\d+\.\d+)"\)', swift)
        repository = url.rsplit("/", 1)[1][:-len(".git")]
        if not version or '.product(name: "%s", package: "%s")' % (product, repository) not in swift:
            raise ValueError("AdMob Swift package does not pin " + product)
        pinned[product] = version.group(1)
    project = pbxproj.read_text(encoding="utf-8") if pbxproj.is_file() else ""
    local = re.search(r'(\w{24}) /\* ' + re.escape(IOS_SPM_LOCAL_REF) + r' \*/ = \{\s*isa = XCLocalSwiftPackageReference;\s*relativePath = "admob_spm";', project)
    product_dep = local and re.search(r'(\w{24}) /\* PoingGodotAdMobDeps \*/ = \{\s*isa = XCSwiftPackageProductDependency;\s*package = ' + local.group(1), project)
    build = product_dep and re.search(r'(\w{24}) /\* PoingGodotAdMobDeps in Frameworks \*/ = \{isa = PBXBuildFile; productRef = ' + product_dep.group(1), project)
    phase = project.find("isa = PBXFrameworksBuildPhase;")
    phase_files = project[phase:project.find(");", phase)] if phase >= 0 else ""
    linked = bool(local and product_dep and build
                  and re.search(r"packageReferences = \([^)]*" + local.group(1), project)
                  and re.search(r"packageProductDependencies = \([^)]*" + product_dep.group(1), project)
                  and build.group(1) in phase_files
                  and "$spm_package" not in project)
    if not linked:
        raise ValueError("Xcode project does not link the AdMob Swift package (Google Mobile Ads SDK)")
    return {"package": "admob_spm/Package.swift", "linkedProduct": "PoingGodotAdMobDeps", "pinned": pinned}


def prepare_ios_privacy(target):
    """Require ATT domains in the generated file and record opt-in online data."""
    manifest = target / "PrivacyInfo.xcprivacy"
    data = plistlib.loads(manifest.read_bytes())
    expected = {"googleads.g.doubleclick.net", "pagead2.googlesyndication.com"}
    domains = data.get("NSPrivacyTrackingDomains")
    if (data.get("NSPrivacyTracking") is not True or not isinstance(domains, list)
            or len(domains) != len(expected) or set(domains) != expected):
        raise ValueError("ITMS-91064: missing or inconsistent tracking domains in the iOS privacy manifest")
    prefix = "NSPrivacyCollectedDataType"
    rows = data["NSPrivacyCollectedDataTypes"]
    indexed = {row[prefix]: row for row in rows}
    if len(indexed) != len(rows):
        raise ValueError("Duplicate privacy data type")
    purpose = prefix + "PurposeAppFunctionality"
    product = indexed[prefix + "ProductInteraction"]
    if purpose not in product[prefix + "Purposes"]:
        product[prefix + "Purposes"].append(purpose)
    for item in ("UserID", "GameplayContent"):
        kind = prefix + item
        row = {prefix: kind, prefix + "Linked": True, prefix + "Tracking": False,
               prefix + "Purposes": [purpose]}
        if kind in indexed:
            if indexed[kind] != row:
                raise ValueError("Unexpected tracking declaration for online play")
        else:
            rows.append(row)
    manifest.write_bytes(plistlib.dumps(data, fmt=plistlib.FMT_XML, sort_keys=False))
    if plistlib.loads(manifest.read_bytes()) != data:
        raise ValueError("Privacy manifest readback failed")
    return {"sha256": hashlib.sha256(manifest.read_bytes()).hexdigest(),
            "trackingDomains": sorted(domains), "collectedTypes": len(rows)}


def link_ios_spm(godot, project, target, name, output):
    pbxproj = target / (name + ".xcodeproj") / "project.pbxproj"
    if not pbxproj.is_file():
        raise ValueError("Exported Xcode project has no project.pbxproj")
    if IOS_SPM_LOCAL_REF not in pbxproj.read_text(encoding="utf-8"):
        run([godot, "--headless", "--path", project, "--script", "res://tools/apply_admob_spm.gd", "--", pbxproj], output / "ios-admob-spm.log")
    return verify_ios_spm(target, name)


def marketing_version(config):
    version = config.get("nativeVersion")
    if not isinstance(version, str) or not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("nativeVersion must be a numeric dotted version")
    return version


def verify_android(apk, aab, config, sdk, jdk, bundletool):
    tools = sdk / "build-tools" / "36.1.0"
    binary = tools / ("aapt.exe" if os.name == "nt" else "aapt")
    # Windows aapt's legacy argument parser cannot read a Unicode absolute
    # project path. The same file is readable relative to our fixed repo cwd.
    apk_argument = apk.relative_to(ROOT) if apk.is_relative_to(ROOT) else apk
    aab_argument = aab.relative_to(ROOT) if aab.is_relative_to(ROOT) else aab
    badging = run([binary, "dump", "badging", apk_argument])
    version_name = marketing_version(config)
    identity = "package: name='%s' versionCode='%d' versionName='%s'" % (config["appId"], int(config["nativeBuild"]), version_name)
    if identity not in badging or "targetSdkVersion:'36'" not in badging or "application-debuggable" in badging:
        raise ValueError("APK identity/version/target/release mismatch")
    # R92 起內建 AdMob 激勵廣告，必須連網；原本「離線遊戲不得要求 INTERNET」的規則反過來。
    if "uses-permission: name='android.permission.INTERNET'" not in badging:
        raise ValueError("Ad-supported game must request INTERNET for AdMob rewarded ads")
    java = jdk / "bin" / ("java.exe" if os.name == "nt" else "java")
    xml = ET.fromstring(run([java, "-jar", bundletool, "dump", "manifest", "--bundle=" + str(aab_argument), "--module=base"]))
    ns = "{http://schemas.android.com/apk/res/android}"
    if xml.get("package") != config["appId"] or xml.get(ns + "versionCode") != str(config["nativeBuild"]) or xml.get(ns + "versionName") != version_name:
        raise ValueError("AAB identity/version mismatch")
    uses = xml.find("uses-sdk")
    if uses is None or uses.get(ns + "targetSdkVersion") != "36":
        raise ValueError("AAB target API mismatch")
    if xml.find("application").get(ns + "debuggable", "false") != "false":
        raise ValueError("AAB is a debug build")
    packages = []
    for path in (apk, aab):
        with zipfile.ZipFile(path) as archive:
            names = archive.namelist()
            if any(re.search(r"META-INF/[^/]+\.(RSA|DSA|EC|SF)$", n, re.I) for n in names):
                raise ValueError("Expected an unsigned package")
            # Godot AABs put the game in an install-time asset pack, not base.
            assets = [n for n in names if re.search(r"(?:^|/)assets/", n) and not n.endswith("/")]
            if not assets:
                raise ValueError("Native game assets are missing")
            if not any(n.endswith("lib/arm64-v8a/libgodot_android.so") for n in names):
                raise ValueError("ARM64 Godot engine is missing")
        packages.append({"file": path.name, "bytes": path.stat().st_size,
                         "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "nativeAssets": len(assets)})
    return packages


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", choices=["android", "ios"], required=True)
    parser.add_argument("--godot", type=pathlib.Path, required=True)
    parser.add_argument("--jdk", type=pathlib.Path)
    parser.add_argument("--android-sdk", type=pathlib.Path)
    parser.add_argument("--bundletool", type=pathlib.Path)
    parser.add_argument("--doctor", action="store_true")
    parser.add_argument("--source-only", action="store_true", help="Export Xcode project without compiling an archive")
    args = parser.parse_args()
    config = json.loads((ROOT / "native/build-config.json").read_text(encoding="utf-8"))
    project = (ROOT / config["projectPath"]).resolve()
    output = (ROOT / config["outputPath"]).resolve()
    if not project.is_relative_to(ROOT) or not output.is_relative_to(ROOT):
        raise ValueError("Native paths must remain in this repository")
    output.mkdir(parents=True, exist_ok=True)
    version_name = marketing_version(config)
    report = {"appId": config["appId"], "nativeVersion": version_name, "nativeBuild": int(config["nativeBuild"]),
              "engineVersion": "4.7.2", "sourceVersion": config["sourceVersion"], "target": args.target,
              "signed": False, "uploaded": False, "physicalDeviceTested": False,
              "sourceSha": run(["git", "rev-parse", "HEAD"]).strip(),
              "sourceWorkingTreeDirty": bool(run(["git", "status", "--porcelain"]).strip()), "status": "pending"}
    try:
        godot = args.godot.resolve()
        # The Windows console wrapper may retain handles inherited by Gradle.
        # Invoke the same official engine directly in headless mode instead.
        if godot.name.endswith("_console.exe"):
            direct = godot.with_name(godot.name.replace("_console.exe", ".exe"))
            if direct.is_file():
                godot = direct
        if not godot.is_file() or not run([godot, "--version"], timeout=60).startswith("4.7.2.stable.official."):
            raise ValueError("Official Godot 4.7.2 stable is required")
        if args.target == "ios":
            if not args.source_only:
                if platform.system() != "Darwin":
                    raise ValueError("iOS archive requires macOS + Xcode; use --source-only for the verified Godot 4.7.2 project export")
                run(["xcodebuild", "-version"], timeout=60)
        else:
            if not all(p and p.is_dir() for p in (args.jdk, args.android_sdk)) or not args.bundletool or not args.bundletool.is_file():
                raise ValueError("Provide JDK, Android SDK and the verified bundletool JAR")
            settings = godot.parent / "editor_data/editor_settings-4.7.tres"
            if not (godot.parent / "_sc_").exists():
                raise ValueError("Use the isolated portable Godot toolchain, not the user's global Editor settings")
            settings.parent.mkdir(parents=True, exist_ok=True)
            settings.write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' +
                'export/android/java_sdk_path = ' + json.dumps(str(args.jdk.resolve()).replace("\\", "/")) + '\n' +
                'export/android/android_sdk_path = ' + json.dumps(str(args.android_sdk.resolve()).replace("\\", "/")) + '\n', encoding="utf-8")
        if args.doctor:
            report["status"] = "toolchain-present-not-exported"
        else:
            font = project / "assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf"
            if not font.is_file():
                raise ValueError("UI font subset is missing from the project")
            # Load font data before validating the project theme.
            run([godot, "--headless", "--path", project, "--import"], output / "import-preload.log", tolerate_theme_preload=True)
            run([godot, "--headless", "--path", project, "--import"], output / "import.log")
            if args.target == "android":
                apk, aab = output / "native-unsigned.apk", output / "native-unsigned.aab"
                run([godot, "--headless", "--path", project, "--install-android-build-template", "--export-release", "Android APK unsigned", apk], output / "android-apk.log", timeout=1800)
                run([godot, "--headless", "--path", project, "--export-release", "Android AAB unsigned", aab], output / "android-aab.log", timeout=1800)
                report["packages"] = verify_android(apk, aab, config, args.android_sdk, args.jdk, args.bundletool)
                report["status"] = "unsigned-android-verified"
            else:
                target = output / "ios"
                if target.exists() and any(target.iterdir()):
                    raise ValueError("iOS export needs a fresh directory; existing files will not be erased")
                target.mkdir(exist_ok=True)
                name = config["xcodeProjectName"]
                # Godot validates the team field even for project-only exports.
                # Use an unsigned placeholder only during export. Select a team in Xcode.
                presets = project / "export_presets.cfg"
                original = presets.read_bytes()
                blank = b'application/app_store_team_id=""'
                transient = original.replace(blank, b'application/app_store_team_id="0000000000"')
                try:
                    if transient != original:
                        presets.write_bytes(transient)
                    run([godot, "--headless", "--path", project, "--export-release", "iOS Xcode unsigned", target / (name + ".ipa")], output / "ios-export.log")
                finally:
                    if transient != original and presets.read_bytes() == transient:
                        presets.write_bytes(original)
                xcode = target / (name + ".xcodeproj")
                if not xcode.is_dir() or not (target / (name + ".pck")).is_file():
                    raise ValueError("Xcode project or packed Godot game is missing")
                report["iosPrivacy"] = prepare_ios_privacy(target)
                report["iosSwiftPackages"] = link_ios_spm(godot, project, target, name, output)
                if args.source_only:
                    report["status"] = "ios-xcode-source-created-not-compiled"
                    (output / "ios-verification.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
                    print(json.dumps(report, ensure_ascii=False, indent=2))
                    return 0
                run(["xcodebuild", "-project", xcode, "-scheme", name, "-configuration", "Release", "-destination", "generic/platform=iOS",
                     "-archivePath", target / (name + ".xcarchive"), "CODE_SIGNING_ALLOWED=NO", "archive"], output / "ios-archive.log", timeout=1800)
                apps = list((target / (name + ".xcarchive/Products/Applications")).glob("*.app"))
                if len(apps) != 1:
                    raise ValueError("Expected one unsigned iOS device application")
                info = plistlib.loads((apps[0] / "Info.plist").read_bytes())
                if (info.get("CFBundleIdentifier") != config["appId"] or info.get("CFBundleShortVersionString") != version_name
                        or str(info.get("CFBundleVersion")) != str(config["nativeBuild"]) or info.get("CFBundleSupportedPlatforms") != ["iPhoneOS"]):
                    raise ValueError("Archived iOS identity/version/platform mismatch")
                report["status"] = "unsigned-ios-archive-created"
    except (ValueError, RuntimeError, OSError, subprocess.TimeoutExpired) as error:
        report.update(status="needs-tools-or-validation", error=str(error))
    (output / (args.target + "-verification.json")).write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report["status"] in ("toolchain-present-not-exported", "unsigned-android-verified", "unsigned-ios-archive-created") else 2


if __name__ == "__main__":
    raise SystemExit(main())
