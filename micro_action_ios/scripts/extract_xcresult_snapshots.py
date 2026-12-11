#!/usr/bin/env python3
"""从 Xcode UITest 生成的 .xcresult 中导出高清截屏并生成对比预览画廊 index.html。"""

import argparse
import html
import json
import pathlib
import re
import shutil
import subprocess
import sys

SCENE_LABELS = {
    "01_plans_light": ("愿望主屏 · 浅色", "light"),
    "02_habits_light": ("习惯主屏 · 浅色", "light"),
    "03_anchors_light": ("锚点主屏 · 浅色", "light"),
    "04_insights_light": ("洞察主屏 · 零愧疚模型", "light"),
    "05_plans_dark": ("愿望主屏 · 深色", "dark"),
    "06_habits_dark": ("习惯主屏 · 深色", "dark"),
    "07_anchors_dark": ("锚点主屏 · 深色", "dark"),
    "08_insights_dark": ("洞察主屏 · 深色", "dark"),
    "09_plans_morning_light": ("愿望主屏 · 清晨 08:00", "light"),
    "10_plans_dusk_light": ("愿望主屏 · 暮色 18:30", "light"),
    "11_plans_empty_light": ("愿望主屏 · 空白态与存在入口", "light"),
    "12_plans_low_energy_light": ("低电量 · 单事温柔护盾", "light"),
    "13_celebration_praise_light": ("收藏卡 2.0 · 彩虹屁", "light"),
    "14_celebration_sweet_light": ("收藏卡 2.0 · 土味情话", "light"),
    "15_celebration_joke_light": ("收藏卡 2.0 · 冷笑话揭底前", "light"),
    "16_celebration_famous_light": ("收藏卡 2.0 · 名人名言", "light"),
    "17_celebration_fortune_light": ("收藏卡 2.0 · 松弛签", "light"),
    "18_celebration_dark": ("收藏卡 2.0 · 深森夜灯棉纸", "dark"),
    "19_celebration_l3_milestone_light": ("L3 里程碑 · 此刻仍在路上", "light"),
    "20_celebration_stamped_light": ("收藏卡 2.0 · 火漆落印暖金态", "light"),
    "21_quick_capture_light": ("三合一精美快录 · 浅色", "light"),
    "22_growth_tree_light": ("微步成长树 · 浅色", "light"),
    "23_growth_tree_dark": ("微步成长树 · 深色", "dark"),
    "24_forest_gallery_light": ("我的森林图鉴 · 浅色", "light"),
    "25_soft_reset_light": ("欢迎回家 · 零欠账软重启卡", "light"),
    "26_self_compassion_light": ("60 秒自我关怀三步安抚卡", "light"),
    "27_welcome_envelope_light": ("开局信封 · 浅色", "light"),
    "28_welcome_letter_light": ("开局信笺 · 浅色", "light"),
    "29_welcome_letter_dark": ("开局信笺 · 深色", "dark"),
    "30_drawer_light": ("侧边抽屉 · 浅色", "light"),
    "31_settings_light": ("设置页 · 浅色", "light"),
    "32_forest_gallery_dark": ("3D 藏品展柜 · 深色", "dark"),
    "33_launch_splash_light": ("高定水彩小圆雀启动页", "light"),
    "34_bird_companion_light": ("小圆雀倾诉卸压浮层", "light"),
}


def normalize_image_filename(suggested_name: str, exported_name: str, src_suffix: str) -> str:
    ext = src_suffix.lower() if src_suffix.lower() in (".png", ".jpg", ".jpeg") else ".png"
    candidate = suggested_name.strip() or exported_name.strip()
    base = pathlib.Path(candidate).stem
    matched = re.match(r"^(\d{2}_[a-z0-9_]+?)(?:_\d+)?(?:_[0-9A-Fa-f-]{8,})?$", base)
    if matched:
        return f"{matched.group(1)}{ext}"
    for known_key in SCENE_LABELS:
        if candidate.startswith(known_key):
            return f"{known_key}{ext}"
    safe = re.sub(r"[^A-Za-z0-9._-]+", "_", base).strip("_")
    if not safe:
        safe = pathlib.Path(exported_name).stem
    return f"{safe}{ext}"


def collect_attachments_from_manifest(manifest_data) -> list[dict]:
    items = []
    if isinstance(manifest_data, list):
        for test_entry in manifest_data:
            if isinstance(test_entry, dict):
                atts = test_entry.get("attachments", [])
                if isinstance(atts, list):
                    for att in atts:
                        if isinstance(att, dict):
                            items.append(att)
                elif "exportedFileName" in test_entry:
                    items.append(test_entry)
    elif isinstance(manifest_data, dict):
        atts = manifest_data.get("attachments", [])
        if isinstance(atts, list):
            for att in atts:
                if isinstance(att, dict):
                    items.append(att)
    return items


def export_xcresult_attachments(xcresult_path: pathlib.Path, raw_dir: pathlib.Path) -> None:
    if raw_dir.exists():
        shutil.rmtree(raw_dir)
    raw_dir.mkdir(parents=True, exist_ok=True)
    cmd = [
        "xcrun",
        "xcresulttool",
        "export",
        "attachments",
        "--path",
        str(xcresult_path),
        "--output-path",
        str(raw_dir),
    ]
    proc = subprocess.run(cmd, text=True, capture_output=True)
    if proc.returncode != 0:
        raise RuntimeError(
            f"xcresulttool export attachments 失败 (exit {proc.returncode}):\n{proc.stderr or proc.stdout}"
        )


def build_gallery_html(png_names: list[str], output_dir: pathlib.Path) -> None:
    cards_light = []
    cards_dark = []

    for fname in sorted(png_names):
        stem = pathlib.Path(fname).stem
        title, mode = SCENE_LABELS.get(stem, (stem, "dark" if stem.endswith("_dark") else "light"))
        card_html = f"""
        <figure class="card" data-mode="{html.escape(mode)}">
          <div class="shot-wrap">
            <img src="{html.escape(fname)}" alt="{html.escape(title)}" loading="lazy" onclick="openLightbox(this.src, '{html.escape(title)}')" />
          </div>
          <figcaption>
            <span class="title">{html.escape(title)}</span>
            <span class="badge badge-{html.escape(mode)}">{'深色' if mode == 'dark' else '浅色'}</span>
            <code class="fname">{html.escape(fname)}</code>
          </figcaption>
        </figure>
        """.strip()
        if mode == "dark":
            cards_dark.append(card_html)
        else:
            cards_light.append(card_html)

    html_doc = f"""<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>微步 iOS 26 原生真机级渲染快照预览</title>
  <style>
    :root {{
      --bg: #0f1713;
      --panel: rgba(24, 36, 30, 0.84);
      --border: rgba(154, 214, 182, 0.22);
      --text: #eef4f0;
      --muted: #9eb3a7;
      --accent: #6ecc9e;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      padding: 28px 24px 64px;
      background: radial-gradient(circle at top right, #1b2f25 0%, var(--bg) 52%);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Microsoft YaHei", sans-serif;
    }}
    header {{
      max-width: 1440px;
      margin: 0 auto 28px;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 18px 22px;
      border-radius: 20px;
      background: var(--panel);
      border: 1px solid var(--border);
      backdrop-filter: blur(18px);
    }}
    h1 {{ margin: 0; font-size: 20px; letter-spacing: 0.4px; }}
    .meta {{ color: var(--muted); font-size: 13px; }}
    section {{ max-width: 1440px; margin: 0 auto 36px; }}
    h2 {{
      margin: 0 0 16px;
      font-size: 16px;
      color: var(--accent);
      display: flex;
      align-items: center;
      gap: 8px;
    }}
    .grid {{
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(250px, 1fr));
      gap: 18px;
    }}
    .card {{
      margin: 0;
      padding: 12px;
      border-radius: 22px;
      background: var(--panel);
      border: 1px solid var(--border);
      display: flex;
      flex-direction: column;
      gap: 10px;
      transition: transform 0.2s ease, border-color 0.2s ease;
    }}
    .card:hover {{ transform: translateY(-2px); border-color: rgba(110, 204, 158, 0.5); }}
    .shot-wrap {{
      border-radius: 16px;
      overflow: hidden;
      background: #080d0a;
      border: 1px solid rgba(255,255,255,0.08);
      aspect-ratio: 9 / 19.5;
      display: flex;
      align-items: center;
      justify-content: center;
    }}
    .shot-wrap img {{
      width: 100%;
      height: 100%;
      object-fit: cover;
      cursor: zoom-in;
      display: block;
    }}
    figcaption {{
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 6px;
    }}
    .title {{ font-size: 13.5px; font-weight: 600; }}
    .badge {{
      font-size: 11px;
      padding: 2px 8px;
      border-radius: 999px;
      font-weight: 600;
    }}
    .badge-light {{ background: rgba(240, 232, 214, 0.16); color: #f2dfb8; }}
    .badge-dark {{ background: rgba(110, 204, 158, 0.16); color: #8ee0b7; }}
    .fname {{
      width: 100%;
      font-size: 11px;
      color: var(--muted);
    }}
    .lightbox {{
      position: fixed;
      inset: 0;
      background: rgba(5, 9, 7, 0.9);
      display: none;
      align-items: center;
      justify-content: center;
      flex-direction: column;
      gap: 12px;
      padding: 24px;
      z-index: 999;
    }}
    .lightbox.open {{ display: flex; }}
    .lightbox img {{
      max-height: 88vh;
      max-width: 92vw;
      border-radius: 22px;
      box-shadow: 0 24px 60px rgba(0,0,0,0.65);
    }}
    .lightbox-caption {{ color: var(--text); font-size: 14px; }}
  </style>
</head>
<body>
  <header>
    <div>
      <h1>微步 Native SwiftUI · iOS 26 模拟器真机级高清快照</h1>
      <div class="meta">共导出 {len(png_names)} 张高清截图（点击任意画面可放大原图）</div>
    </div>
  </header>

  <section>
    <h2>浅色模式页面（{len(cards_light)} 张）</h2>
    <div class="grid">{''.join(cards_light)}</div>
  </section>

  <section>
    <h2>深色模式页面（{len(cards_dark)} 张）</h2>
    <div class="grid">{''.join(cards_dark)}</div>
  </section>

  <div id="lightbox" class="lightbox" onclick="closeLightbox()">
    <img id="lightbox-img" src="" alt="" />
    <div id="lightbox-caption" class="lightbox-caption"></div>
  </div>

  <script>
    function openLightbox(src, title) {{
      document.getElementById('lightbox-img').src = src;
      document.getElementById('lightbox-caption').textContent = title;
      document.getElementById('lightbox').classList.add('open');
    }}
    function closeLightbox() {{
      document.getElementById('lightbox').classList.remove('open');
    }}
    document.addEventListener('keydown', (e) => {{
      if (e.key === 'Escape') closeLightbox();
    }});
  </script>
</body>
</html>
"""
    (output_dir / "index.html").write_text(html_doc, encoding="utf-8")


def process_exported_attachments(raw_dir: pathlib.Path, output_dir: pathlib.Path, expected_count: int) -> list[pathlib.Path]:
    manifest_path = raw_dir / "manifest.json"
    if not manifest_path.exists():
        raise FileNotFoundError(f"未找到导出清单 manifest.json: {manifest_path}")

    manifest_data = json.loads(manifest_path.read_text(encoding="utf-8"))
    attachments = collect_attachments_from_manifest(manifest_data)
    if not attachments:
        raise RuntimeError(f"manifest.json 中没有任何 attachment 记录: {manifest_path}")

    if output_dir.exists():
        shutil.rmtree(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    exported_files: list[pathlib.Path] = []
    seen_targets: set[str] = set()

    for att in attachments:
        exported_name = str(att.get("exportedFileName") or "").strip()
        suggested_name = str(att.get("suggestedHumanReadableName") or "").strip()
        if not exported_name:
            continue
        src_path = raw_dir / exported_name
        if not src_path.exists():
            raise FileNotFoundError(f"manifest 引用的截图文件不存在: {src_path}")
        allowed_exts = (".png", ".jpg", ".jpeg")
        src_ext = src_path.suffix.lower()
        suggested_ext = pathlib.Path(suggested_name).suffix.lower()
        if src_ext not in allowed_exts and suggested_ext not in allowed_exts:
            continue

        resolved_ext = src_ext if src_ext in allowed_exts else suggested_ext
        target_name = normalize_image_filename(suggested_name, exported_name, resolved_ext)
        if target_name in seen_targets:
            continue
        seen_targets.add(target_name)

        dst_path = output_dir / target_name
        shutil.copy2(src_path, dst_path)
        exported_files.append(dst_path)

    if len(exported_files) < expected_count:
        raise RuntimeError(
            f"导出 PNG 数量不足：预期至少 {expected_count} 张，实际仅 {len(exported_files)} 张"
        )

    build_gallery_html([p.name for p in exported_files], output_dir)
    return exported_files


def main() -> int:
    parser = argparse.ArgumentParser(description="提取 .xcresult 中的高清 UI 截屏并生成画廊")
    parser.add_argument("--xcresult", help="Xcode .xcresult 路径")
    parser.add_argument("--raw-dir", help="已预先导出的附件目录（含 manifest.json，测试与离线校验用）")
    parser.add_argument("--output-dir", required=True, help="最终 PNG 与 index.html 输出目录")
    parser.add_argument("--expected-count", type=int, default=30, help="最少期望导出的 PNG 张数")
    args = parser.parse_args()

    output_dir = pathlib.Path(args.output_dir)

    if args.raw_dir:
        raw_dir = pathlib.Path(args.raw_dir)
    else:
        if not args.xcresult:
            raise ValueError("必须提供 --xcresult 或 --raw-dir")
        xcresult_path = pathlib.Path(args.xcresult)
        if not xcresult_path.exists():
            raise FileNotFoundError(f"xcresult 不存在: {xcresult_path}")
        raw_dir = output_dir.parent / "_raw_xcresult_attachments"
        export_xcresult_attachments(xcresult_path, raw_dir)

    exported = process_exported_attachments(raw_dir, output_dir, args.expected_count)
    print(f"EXPORTED_SNAPSHOT_COUNT={len(exported)}")
    for p in sorted(exported):
        print(f"SNAPSHOT_PNG={p}")
    print(f"GALLERY_HTML={output_dir / 'index.html'}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
