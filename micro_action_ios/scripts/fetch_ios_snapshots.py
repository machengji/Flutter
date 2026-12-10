#!/usr/bin/env python3
"""Windows 本机一键触发 / 下载 iOS UI Fast Snapshot Preview 截图包脚本。"""

import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile

OWNER = "machengji"
REPO = "Flutter"
WORKFLOW = "ios-ui-snapshot.yml"
ARTIFACT_NAME = "ios-ui-snapshots"


class NoAuthRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new_req = super().redirect_request(req, fp, code, msg, headers, newurl)
        if new_req and "Authorization" in new_req.headers:
            del new_req.headers["Authorization"]
        if new_req and "Authorization" in new_req.unredirected_hdrs:
            del new_req.unredirected_hdrs["Authorization"]
        return new_req


def get_token() -> str:
    proc = subprocess.run(
        ["git", "credential", "fill"],
        input="protocol=https\nhost=github.com\n\n",
        text=True,
        capture_output=True,
        check=True,
    )
    for line in proc.stdout.splitlines():
        if line.startswith("password="):
            return line.split("=", 1)[1].strip()
    raise RuntimeError("未能从 git credential fill 获取 GitHub token")


def build_opener(use_redirect_strip: bool = False):
    proxy_proc = subprocess.run(
        ["git", "config", "--global", "--get", "https.proxy"],
        text=True,
        capture_output=True,
    )
    handlers = []
    proxy = proxy_proc.stdout.strip()
    if proxy:
        handlers.append(urllib.request.ProxyHandler({"http": proxy, "https": proxy}))
    if use_redirect_strip:
        handlers.append(NoAuthRedirect())
    return urllib.request.build_opener(*handlers)


def api_request(url: str, token: str, method: str = "GET", payload: dict | None = None):
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "User-Agent": "micro-action-snapshot-helper",
    }
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    opener = build_opener(use_redirect_strip=False)
    with opener.open(req, timeout=30) as resp:
        raw = resp.read()
        if not raw:
            return resp.status, None
        return resp.status, json.loads(raw.decode("utf-8"))


def trigger_workflow(token: str, branch: str, hour: str, seed: str, device: str) -> None:
    url = f"https://api.github.com/repos/{OWNER}/{REPO}/actions/workflows/{WORKFLOW}/dispatches"
    status, _ = api_request(
        url,
        token,
        method="POST",
        payload={
            "ref": branch,
            "inputs": {
                "period_hour": hour,
                "seed_mode": seed,
                "device_name": device,
            },
        },
    )
    if status not in (201, 204):
        raise RuntimeError(f"触发工作流返回异常状态码: HTTP {status}")
    print(f"TRIGGERED_OK: workflow={WORKFLOW} ref={branch} hour={hour} seed={seed} device={device}")


def download_snapshots(token: str, branch: str, run_id: int | None, output_dir: pathlib.Path) -> None:
    if run_id is not None:
        _, run = api_request(f"https://api.github.com/repos/{OWNER}/{REPO}/actions/runs/{run_id}", token)
    else:
        q = urllib.parse.urlencode({"branch": branch, "per_page": 20})
        _, data = api_request(
            f"https://api.github.com/repos/{OWNER}/{REPO}/actions/runs?{q}",
            token,
        )
        target_path = f".github/workflows/{WORKFLOW}"
        runs = [r for r in data.get("workflow_runs", []) if r.get("path") == target_path]
        if not runs:
            raise RuntimeError(f"分支 {branch} 上尚未找到任何 {WORKFLOW} 构建记录")
        completed = [r for r in runs if r.get("status") == "completed"]
        if not completed:
            latest = runs[0]
            raise RuntimeError(
                f"最新构建 Run {latest['id']} 仍在运行中 (status={latest.get('status')})，请稍后下载：{latest.get('html_url')}"
            )
        run = completed[0]

    rid = run["id"]
    status = run.get("status")
    conclusion = run.get("conclusion")
    print(f"RUN_ID={rid} STATUS={status} CONCLUSION={conclusion} URL={run.get('html_url')}")

    if status != "completed":
        raise RuntimeError(f"Run {rid} 尚未完成 (status={status})")
    if conclusion != "success":
        raise RuntimeError(f"Run {rid} 执行失败 (conclusion={conclusion})，请查看 URL 日志")

    _, arts_data = api_request(
        f"https://api.github.com/repos/{OWNER}/{REPO}/actions/runs/{rid}/artifacts",
        token,
    )
    matched = [a for a in arts_data.get("artifacts", []) if a.get("name") == ARTIFACT_NAME]
    if not matched:
        raise RuntimeError(f"Run {rid} 中未找到 Artifact: {ARTIFACT_NAME}")

    dl_url = matched[0]["archive_download_url"]
    zip_path = output_dir.parent / "ios-ui-snapshots.zip"
    output_dir.parent.mkdir(parents=True, exist_ok=True)

    opener = build_opener(use_redirect_strip=True)
    req = urllib.request.Request(
        dl_url,
        headers={
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github+json",
            "User-Agent": "micro-action-snapshot-helper",
        },
    )
    with opener.open(req, timeout=120) as resp, open(zip_path, "wb") as out:
        while True:
            chunk = resp.read(1024 * 1024)
            if not chunk:
                break
            out.write(chunk)

    if output_dir.exists():
        shutil.rmtree(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(zip_path, "r") as zf:
        zf.extractall(output_dir)

    pngs = sorted(output_dir.glob("*.png"))
    if not pngs:
        raise RuntimeError(f"解压后未在 {output_dir} 找到任何 PNG 截图")

    print(f"DOWNLOADED_PNG_COUNT={len(pngs)}")
    for p in pngs:
        print(f"PNG={p}")
    gallery = output_dir / "index.html"
    print(f"GALLERY_HTML={gallery} (exists={gallery.exists()})")


def main() -> int:
    default_out = pathlib.Path(__file__).resolve().parents[1] / "build" / "ios_snapshots"
    parser = argparse.ArgumentParser(description="触发或下载 GitHub Actions iOS 26 极速UI截图")
    parser.add_argument("--trigger", action="store_true", help="触发 workflow_dispatch")
    parser.add_argument("--download", action="store_true", help="下载最新完成的截图 Artifact")
    parser.add_argument("--branch", default="feature/tactile-3d-ui", help="目标分支")
    parser.add_argument("--hour", default="14", help="三时段固定小时 (8/14/18)")
    parser.add_argument("--seed", default="demo", choices=["demo", "empty"], help="预设数据集")
    parser.add_argument("--device", default="iPhone 16 Pro", help="目标模拟器")
    parser.add_argument("--run-id", type=int, default=None, help="指定要下载的 Run ID")
    parser.add_argument("--output-dir", default=str(default_out), help="本地保存目录")
    args = parser.parse_args()

    if not args.trigger and not args.download:
        parser.print_help()
        return 1

    token = get_token()
    if args.trigger:
        trigger_workflow(token, args.branch, args.hour, args.seed, args.device)
    if args.download:
        download_snapshots(token, args.branch, args.run_id, pathlib.Path(args.output_dir))
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
