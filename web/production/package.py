"""Assemble a fresh, allowlisted production tree. Never publish the repository."""
from pathlib import Path
from shutil import copy2
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
work = root / "build/production"
products = work / "linux/out/Products/Release-staticlinux-x86_64"
source = Path(__file__).resolve().parent
out = Path(tempfile.mkdtemp(prefix="release-", dir=work))


def stage(src, rel):
    dest = out / rel
    dest.parent.mkdir(exist_ok=True, parents=True)
    if src.is_symlink() or not src.is_file():
        raise ValueError(src)
    copy2(src, dest)


files = subprocess.check_output(["git", "ls-files", "-z", "frontend"], cwd=root).decode().split("\0")
for name in filter(None, files):
    path = Path(name)
    if path.suffix in {".css", ".js", ".woff2", ".html"} or path.name == "OFL.txt":
        stage(root / path, Path("public") / path.relative_to("frontend"))
stage(root / "website/assets/icon-180.png", "public/logo.png")
stage(root / "website/assets/favicon.png", "public/favicon.ico")
stage(source / "netlify.toml", "netlify.toml")
stage(source / "astral.mjs", "functions/astral.mjs")
stage(root / "ios/AstralJourney/Resources/places.tsv", "runtime/places.tsv")
stage(products / "BirthChart", "runtime/BirthChart")
for name in ("cities.json", "de440s.bsp", "Info.plist"):
    bundle = Path("AstralKit_AstralEngine.bundle") / name
    stage(products / bundle, Path("runtime") / bundle)
for label, path in [("Nirayana", "LICENSE"), ("ERFA", "Sources/CERFA/LICENSE")]:
    stage(root / "build/web/checkouts/nirayana-public" / path, "public/" + label + "-LICENSE.txt")
print(out)
