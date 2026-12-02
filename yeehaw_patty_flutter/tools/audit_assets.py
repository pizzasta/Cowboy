"""Audit artwork without modifying original assets. Requires Pillow."""
from pathlib import Path
from PIL import Image
import sys

root = Path(__file__).resolve().parents[1] / "assets"
rows = []
errors = []
for path in root.rglob("*"):
    if path.suffix.lower() not in {".png", ".jpg", ".jpeg", ".webp"}:
        continue
    try:
        with Image.open(path) as im:
            w, h = im.size
            im.verify()
        rows.append((w*h*4, path.stat().st_size, w, h, path.relative_to(root)))
    except Exception as exc:
        errors.append(f"{path}: {exc}")
print("Decoded MiB | Disk MiB | Dimensions | Asset")
for mem, disk, w, h, path in sorted(rows, reverse=True):
    flag = " REVIEW" if mem > 16*1024**2 or disk > 2*1024**2 else ""
    print(f"{mem/1024**2:11.2f} | {disk/1024**2:8.2f} | {w}x{h} | {path}{flag}")
print(f"Total estimated RGBA memory: {sum(r[0] for r in rows)/1024**2:.2f} MiB")
print(f"Total image disk size: {sum(r[1] for r in rows)/1024**2:.2f} MiB")
for error in errors:
    print(error, file=sys.stderr)
if errors or not rows:
    sys.exit(1)
