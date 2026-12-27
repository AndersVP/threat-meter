"""Build a versioned runtime-only WoW addon ZIP."""
import argparse
import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "ThreatMeter"
TOC = ADDON / "ThreatMeter.toc"


def build(output_dir):
    text = TOC.read_text(encoding="utf-8")
    version = re.search(r"^## Version:\s*([\w.-]+)\s*$", text, re.MULTILINE)
    if not version:
        raise ValueError("Missing version")
    files = [TOC]
    for line in text.splitlines():
        name = line.strip()
        if name and not name.startswith("#"):
            path = (ADDON / name).resolve()
            if path.parent != ADDON.resolve() or not path.is_file():
                raise ValueError(f"Invalid TOC file: {name}")
            files.append(path)
    output_dir.mkdir(parents=True, exist_ok=True)
    package = output_dir / f"Threat_Meter_{version.group(1)}.zip"
    with ZipFile(package, "w", compression=ZIP_DEFLATED) as archive:
        for path in files:
            info = ZipInfo(f"{ADDON.name}/{path.name}", date_time=(1980, 1, 1, 0, 0, 0))
            info.external_attr = 0o100644 << 16
            archive.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED)
    with ZipFile(package) as archive:
        assert archive.testzip() is None
        assert archive.namelist() == [f"{ADDON.name}/{path.name}" for path in files]
    return package


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "dist")
    print(build(parser.parse_args().output_dir.resolve()))
