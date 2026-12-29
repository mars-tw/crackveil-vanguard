"""Apply to a staging copy after the title's Android overlay and before Godot export."""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAMES = {"crackveilvanguard"}

def install(project, package):
    game = package.removeprefix("tw.mars.")
    if game not in GAMES or package != "tw.mars." + game:
        raise ValueError("Unknown Google Play package")
    project = Path(project)
    edits = {}

    def patch(name, anchor, value, before=False, replace=False):
        path = project / name
        old = edits.get(path) or path.read_bytes().decode("utf-8").replace("\r\r\n","\n").replace("\r\n","\n")
        new = value if replace else (value + anchor if before else anchor + value)
        if old.count(new) == 1:
            return
        if old.count(anchor) != 1:
            raise ValueError(f"{path}: expected one {anchor!r}, got {old.count(anchor)}")
        edits[path] = old.replace(anchor, new)

    config = project / "project.godot"
    if "[autoload]" not in config.read_text("utf-8"):
        edits[config] = config.read_text("utf-8").rstrip()+"\n\n[autoload]\n"
    patch("project.godot", "[autoload]\n", 'MarsGames="*res://mars_games.gd"\n')
    plugin = "android/build/src/main/"
    manifest = project / plugin / "AndroidManifest.xml"
    xml = manifest.read_text("utf-8")
    registration = '<meta-data android:name="org.godotengine.plugin.v2.MarsPlayPlugin" android:value="tw.mars.pgs.MarsPlayPlugin" />'
    if xml.count("org.godotengine.plugin.v2.MarsPlayPlugin") != xml.count(registration):
        raise ValueError("Unexpected existing MarsPlayPlugin registration")
    if registration in xml:
        first, rest = xml.split(registration, 1)
        edits[manifest] = first + registration + rest.replace(registration, "")
    else:
        patch(plugin+"AndroidManifest.xml", "</application>", registration + "\n    ", True)
    ui = "scripts/ui/ui.gd"
    main = "scripts/run/game.gd"
    patch(ui, '\tbutton("report_ad","btn_side",o+Vector2(-52,228),Vector2(188,56),sheet,"檢舉廣告",22)\n',
          '\tif MarsGames.available() and not game.iron.active and game.mode=="village":\n\t\tbutton("pgs","btn_side",o+Vector2(-123,113),Vector2(156,56),sheet,"Play Games",20)\n')
    patch(main, '\t\t"hints26":\n', '\t\t"pgs": MarsGames.open()\n', True)
    patch(main, '\tif cloud:cloud.touched()\n', '\tMarsGames.score(points.level)\n')
    patch(main, '\tif _query("spend")!="":', '\tif not iron.active and not old.is_empty(): MarsGames.score(points.level)\n', True)

    target = project / plugin / "java/tw/mars/pgs/MarsPlayPlugin.java"
    target.parent.mkdir(exist_ok=True, parents=True)
    edits[target] = (HERE / target.name).read_text("utf-8")
    edits[project / "mars_games.gd"] = (HERE / "common.gd").read_text("utf-8").replace("@GAME@",game) + "\n" + (HERE / (game+".gd")).read_text("utf-8")
    for path, source in edits.items():
        path.write_text(source, encoding="utf-8", newline="\n")
    return game


if __name__ == "__main__":
    import argparse
    import apply
    parser = argparse.ArgumentParser()
    parser.add_argument("project", type=Path)
    parser.add_argument("--live", action="store_true")
    args = parser.parse_args()
    package = "tw.mars.crackveilvanguard"
    module = args.project / "android/build"
    if args.live and not apply.GAMES[package]["approvedConfig"]:
        raise SystemExit("Set your own verified Play Games IDs first")
    install(args.project, package)
    apply.install(module, package, test=not args.live)
