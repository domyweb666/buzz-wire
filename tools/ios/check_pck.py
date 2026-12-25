# 檢查要放進 iPhone 的遊戲檔（.pck）：不該帶出去的不能在裡面，遊戲要用的不能少。
# 用法：python3 tools/ios/check_pck.py build/buzzwire.pck [--list]
import pathlib
import struct
import sys

# 開頭是這些的都不准進包（自動試玩工具、內部文件、打包用的檔案）
FORBIDDEN = [
    "features/run/smoke", "features/hud/ad_smoke", "features/hud/lesson_smoke", "features/run/sim_", "features/hazards/push_rows_tool", "features/hazards/passage_check", "features/run/survival_run", "tools/", "build/", "dl/", ".vibe/", ".claude/", ".github/",
]
REQUIRED = [
    "project.binary", "features/run/main.tscn.remap", "features/run/game.gdc",
    "features/hud/noto_sans_tc_ofl.txt", "features/hud/noto_sans_tc_bold_subset.otf.import",
]


def read_paths(path: pathlib.Path) -> dict[str, int]:
    """讀 .pck 的目錄，回傳 路徑 → 大小。格式見 Godot 原始碼 core/io/file_access_pack.cpp。"""
    with path.open("rb") as f:
        magic, version, *_engine, flags, _base = struct.unpack("<4sIIIIIQ", f.read(32))
        if magic != b"GDPC" or version not in (3, 4) or flags & 1:
            sys.exit(f"{path} 不是看得懂的 .pck（標頭 {magic!r}、格式 {version}、旗標 {flags}）")
        f.seek(struct.unpack("<Q", f.read(8))[0])
        files = {}
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            length = struct.unpack("<I", f.read(4))[0]
            name = f.read(length).rstrip(b"\0").decode("utf-8").removeprefix("res://")
            _offset, size = struct.unpack("<QQ", f.read(16))
            f.read(20)
            files[name] = size
    return files


def main() -> None:
    files = read_paths(pathlib.Path(sys.argv[1]))
    if "--list" in sys.argv:
        for name in sorted(files):
            print(f"{files[name]:>9}  {name}")
    leaked = [n for n in files if n.startswith(tuple(FORBIDDEN)) or "_test.gd" in n]
    missing = [n for n in REQUIRED if n not in files]
    for name in leaked:
        print(f"::error::不該進包：{name}")
    for name in missing:
        print(f"::error::包裡少了：{name}")
    if leaked or missing:
        sys.exit(1)
    print(f"包裡 {len(files)} 個檔，共 {sum(files.values()) / 1e6:.1f} MB，沒有不該帶的，該有的都在")


if __name__ == "__main__":
    main()
