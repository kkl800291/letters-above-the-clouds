#!/bin/sh
# 本地回归。只启动无窗口 Godot，不导入资源、不调用编辑器。
set -eu
if [ "$#" -gt 1 ]; then
    echo "用法: $0 [报告目录]" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec python3 - "$root" "$@" <<'PY'
import json, re, shutil, subprocess, sys, tempfile
from pathlib import Path

root = Path(sys.argv[1])
out = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else Path(tempfile.mkdtemp(prefix="cloud-mail-"))
out.mkdir(parents=True, exist_ok=True)
print(f"验收目录 {out}", flush=True)
godot = shutil.which("godot")
if not godot:
    sys.exit("PATH 中未找到 godot")

def seasons(log):
    # 四季套件只打印断言。在 _process 返回 true 时，不能单凭进程退出码判定通过。
    rows = [{"name": name, "status": "passed" if result == "PASS" else "failed"}
            for result, name in re.findall(r"^\[(PASS|FAIL)\] (.+)$", log, re.M)]
    end = re.search(r"^=== Seasons Headless Verification Done: (\d+) passed, (\d+) failed ===$", log, re.M)
    passed = sum(r["status"] == "passed" for r in rows)
    if not end or tuple(map(int, end.groups())) != (passed, len(rows) - passed):
        raise ValueError("四季测试缺少完整结束标记或断言计数不符")
    return rows

def run(suite, work):
    cmd = [godot, "--headless", "--audio-driver", "Dummy", "--path", str(root), "--fixed-fps", "60",
           "--log-file", str(out / (suite + "-engine.log")), "--script", f"res://tests/{suite}.gd"]
    # 入场测试接收目录，其余 JSON 套件接收文件路径。只读取本轮生成的文件。
    report = work / (suite + ".json")
    if suite == "title_room":
        report = work / "tests.json"
        cmd += ["--", str(work)]
    elif suite != "seasons":
        cmd += ["--", str(report)]
    path = out / (suite + ".log")
    with path.open("w") as stream:
        proc = subprocess.run(cmd, cwd=root, stdout=stream, stderr=subprocess.STDOUT, timeout=90)
    log = path.read_text(errors="replace")
    if proc.returncode or re.search(r"^(?:SCRIPT |SHADER )?ERROR:", log, re.M):
        raise ValueError(f"进程退出码 {proc.returncode}，请检查 {path}")
    rows = seasons(log) if suite == "seasons" else json.loads(report.read_text())
    if not isinstance(rows, list) or not rows or not all(isinstance(r, dict) and r.get("name")
                                                       and r.get("status") in ("passed", "failed") for r in rows):
        raise ValueError("断言报告为空或格式不完整")
    return rows

overall = []
with tempfile.TemporaryDirectory(dir=out) as scratch:
    for suite in ("title_room", "arrival_fallback", "camera_controls", "windmill_route", "emerald_forest_route", "postman_motion", "world_clock", "seasons", "music", "soundscape", "letter_ui", "residents", "resident_events", "encounters", "archipelago_flight", "mail_loop_save", "outer_life", "p1_atmosphere"):
        try:
            rows = run(suite, Path(scratch))
        except (OSError, ValueError, subprocess.TimeoutExpired) as error:
            rows = [{"name": suite, "status": "failed", "message": str(error)}]
            print(f"{suite} 失败，{error}", file=sys.stderr)
        (out / (suite + ".json")).write_text(json.dumps(rows, ensure_ascii=False, indent=2))
        overall.extend(dict(r, file=f"tests/{suite}.gd") for r in rows)
        print(f"{suite} 通过 {sum(r['status'] == 'passed' for r in rows)}/{len(rows)}", flush=True)
(out / "overall.json").write_text(json.dumps(overall, ensure_ascii=False, indent=2))
failed = sum(r["status"] != "passed" for r in overall)
print(f"共 {len(overall)} 项，失败 {failed} 项")
sys.exit(1 if failed else 0)
PY
