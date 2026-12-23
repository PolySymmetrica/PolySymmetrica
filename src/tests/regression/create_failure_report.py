#!/usr/bin/env python3
"""Build a portable HTML review bundle for visual regression failures."""

from __future__ import annotations

import argparse
import html
import shutil
from pathlib import Path


def image_name(case_path: str, index: str, name: str) -> Path:
    case = Path(case_path)
    return case.with_suffix("").with_name(
        f"{case.stem}_{int(index):02d}_{name}.png"
    )


def read_failures(status_root: Path) -> list[tuple[str, str, str, str, str]]:
    failures = []
    for status_file in sorted(status_root.rglob("*.status")):
        for line in status_file.read_text(encoding="utf-8").splitlines():
            fields = line.split("\t", 4)
            if len(fields) == 5 and fields[0] == "FAIL":
                failures.append(tuple(fields))
    return failures


def copy_image(source_root: Path, image: Path, destination_root: Path) -> str:
    source = source_root / image
    if not source.is_file():
        raise FileNotFoundError(f"missing regression image: {source}")
    destination = destination_root / image
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
    return destination.relative_to(destination_root.parent).as_posix()


def render_report(
    failures: list[tuple[str, str, str, str, str]],
    baseline_root: Path,
    actual_root: Path,
    diff_root: Path,
    report_root: Path,
) -> None:
    if report_root.exists():
        shutil.rmtree(report_root)
    report_root.mkdir(parents=True)

    cards = []
    for _, case_path, index, name, detail in failures:
        image = image_name(case_path, index, name)
        baseline = copy_image(baseline_root, image, report_root / "baseline")
        actual = copy_image(actual_root, image, report_root / "actual")
        difference = copy_image(diff_root, image, report_root / "diff")
        title = f"{case_path} · T={int(index)} · {name}"
        safe_title = html.escape(title)
        detail_items = "".join(
            f"<li>{html.escape(item.strip())}</li>"
            for item in detail.split(";")
            if item.strip()
        )
        cards.append(
            f"""<article class="failure">
  <h2>{safe_title}</h2>
  <div class="comparison" aria-label="Baseline and actual image comparison">
    <img class="baseline" src="{html.escape(baseline, quote=True)}" alt="Baseline: {safe_title}">
    <img class="actual" src="{html.escape(actual, quote=True)}" alt="Actual: {safe_title}">
  </div>
  <label class="slider-label">Wipe comparison
    <input class="wipe" type="range" min="0" max="100" value="0" aria-label="Wipe between baseline and actual">
  </label>
  <button class="switcher" type="button">Show actual</button>
  <div class="legend"><span>Baseline</span><span>Actual</span></div>
  <details><summary>Run details</summary><ul class="detail">{detail_items}</ul></details>
  <details><summary>Show difference image</summary>
    <img class="difference" src="{html.escape(difference, quote=True)}" alt="ImageMagick difference: {safe_title}">
  </details>
</article>"""
        )

    report = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Visual regression failures</title>
  <style>
    :root {{ color-scheme: light dark; font: 16px/1.5 system-ui, sans-serif; }}
    body {{ max-width: 1100px; margin: 2rem auto; padding: 0 1rem; }}
    h1 {{ margin-bottom: .25rem; }}
    .intro {{ color: #777; margin-top: 0; }}
    .failure {{ border: 1px solid #8886; border-radius: 10px; padding: 1rem; margin: 1.5rem 0; }}
    .failure h2 {{ font-size: 1.1rem; overflow-wrap: anywhere; }}
    .detail {{ color: #777; overflow-wrap: anywhere; }}
    .comparison {{ position: relative; width: 100%; aspect-ratio: 4 / 3; overflow: hidden; background: #8882; }}
    .comparison img {{ position: absolute; inset: 0; width: 100%; height: 100%; object-fit: contain; }}
    .comparison .actual {{ clip-path: inset(0 100% 0 0); }}
    .slider-label {{ display: block; margin-top: .75rem; }}
    .wipe {{ display: block; width: 100%; }}
    .legend {{ display: flex; justify-content: space-between; color: #777; font-size: .85rem; }}
    details {{ margin-top: 1rem; }}
    .difference {{ display: block; max-width: 100%; margin-top: .75rem; }}
  </style>
</head>
<body>
  <h1>Visual regression failures</h1>
  <p class="intro">{len(failures)} failing comparison(s). The baseline images below are copies of the exact files used by this run.</p>
  {''.join(cards)}
  <script>
    document.querySelectorAll('.failure').forEach((card) => {{
      const slider = card.querySelector('.wipe');
      const actual = card.querySelector('.actual');
      const switcher = card.querySelector('.switcher');
      const update = () => {{
        const value = Number(slider.value);
        actual.style.clipPath = `inset(0 ${{100 - value}}% 0 0)`;
        switcher.textContent = value >= 50 ? 'Show baseline' : 'Show actual';
      }};
      slider.addEventListener('input', update);
      switcher.addEventListener('click', () => {{
        slider.value = Number(slider.value) >= 50 ? '0' : '100';
        update();
      }});
      update();
    }});
  </script>
</body>
</html>
"""
    (report_root / "index.html").write_text(report, encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--status-root", type=Path, required=True)
    parser.add_argument("--baseline-root", type=Path, required=True)
    parser.add_argument("--actual-root", type=Path, required=True)
    parser.add_argument("--diff-root", type=Path, required=True)
    parser.add_argument("--report-root", type=Path, required=True)
    args = parser.parse_args()

    failures = read_failures(args.status_root)
    if not failures:
        raise SystemExit("No image failures were recorded; report not created.")
    render_report(
        failures,
        args.baseline_root,
        args.actual_root,
        args.diff_root,
        args.report_root,
    )


if __name__ == "__main__":
    main()
