"""Check and package the public developer ZIP with Python 3.9+."""
import hashlib
import json
from pathlib import Path
import re
import struct
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

BASE = Path(__file__).resolve().parents[1]
ROKU = BASE / "roku"
TARGET = BASE / "downloads" / "Mahvareh-Live-Roku.zip"
ALLOWED = re.compile(
    r"manifest|NOTICE\.txt|(?:catalog|sources)\.json|"
    r"source/[\w-]+\.brs|components/[\w-]+\.(?:brs|xml)|"
    r"fonts/[\w-]+\.(?:ttf|txt)|images/[\w-]+\.png|feeds/[\w-]+\.json"
)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def check_url(value):
    parts = urlsplit(value)
    require(parts.scheme in ("http", "https") and parts.hostname and
            parts.username is None and parts.password is None and
            "?" not in value and "#" not in value, "Review catalog URL before packaging")


def check_catalog(names):
    def read(name):
        return json.loads((ROKU / name).read_text(encoding="utf-8"))
    catalog = read("catalog.json")
    sources = read("sources.json")
    for address in sources["feeds"]:
        check_url(address)
    unique = set()
    feeds = set()
    groups = [catalog["items"], catalog["radio"]]
    for directory in catalog["world"]:
        name = "feeds/" + directory["local"] + ".json"
        require(name in names, "Missing directory " + name)
        feeds.add(name)
        groups.append(read(name))
        for address in directory["feeds"]:
            check_url(address)
    require(feeds == {s for s in names if s.startswith("feeds/")}, "Unlisted feed files")
    for entries in groups:
        for row in entries:
            require(row["urls"] and row["name"] and not row.get("mature"), "Check live listing")
            for address in row["urls"]:
                check_url(address)
                unique.add(address)
    for group in ("movies", "episodes"):
        for row in catalog[group]:
            require(row["urls"] and row["name"] and not row.get("mature"), "Check VOD listing")
            for address in row["urls"]:
                check_url(address)
    print(len(unique), "distinct live addresses in the offline snapshot")
    print({k: len(catalog[k]) for k in ("items", "world", "radio", "movies", "episodes")})


def main():
    names = []
    for path in ROKU.rglob("*"):
        require(not path.is_symlink(), "No symlinks in the package")
        if path.is_file():
            name = path.relative_to(ROKU).as_posix()
            require(ALLOWED.fullmatch(name) and path.stat().st_size, "Unexpected or empty file " + name)
            names.append(name)
    names.sort(key=lambda s: (s != "manifest", s))
    require("source/main.brs" in names and names[0] == "manifest", "Check the package root")
    for name in names:
        path = ROKU / name
        if path.suffix == ".xml":
            ET.parse(path)
        if path.suffix in (".xml", ".brs") or name == "manifest":
            for ref in re.findall(r"pkg:/([\w./-]+[.]\w+)", path.read_text(encoding="utf-8")):
                require(ref in names, "Missing package asset " + ref)
    lines = (ROKU / "manifest").read_text(encoding="utf-8").splitlines()
    manifest = dict(line.split("=", 1) for line in lines if "=" in line)
    require(manifest.get("rsg_version") == "1.3", "Check SceneGraph version")
    sizes = {"mm_icon_focus_hd": (290, 218), "mm_icon_focus_fhd": (540, 405),
             "splash_screen_hd": (1280, 720), "splash_screen_fhd": (1920, 1080)}
    for key, expected in sizes.items():
        asset = manifest[key].removeprefix("pkg:/")
        require(asset in names, "Missing " + key)
        header = (ROKU / asset).read_bytes()[:24]
        require(header.startswith(b"\x89PNG") and struct.unpack(">II", header[16:24]) == expected, key)
    check_catalog(names)
    TARGET.parent.mkdir(exist_ok=True)
    temp = TARGET.with_suffix(".tmp")
    with ZipFile(temp, "w", compression=ZIP_DEFLATED, allowZip64=False) as archive:
        for name in names:
            entry = ZipInfo(name, (2026, 12, 31, 14, 0, 0))
            entry.create_system = 0
            entry.external_attr = 32
            entry.compress_type = ZIP_DEFLATED
            archive.writestr(entry, (ROKU / name).read_bytes())
    with ZipFile(temp) as built:
        require(built.testzip() is None and built.namelist() == names, "Bad ZIP")
        for name in names:
            require(built.read(name) == (ROKU / name).read_bytes(), name)
    temp.replace(TARGET)
    print(TARGET.name, TARGET.stat().st_size, "bytes", len(names), "files")
    print("SHA-256", hashlib.sha256(TARGET.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
