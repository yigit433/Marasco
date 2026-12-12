#!/bin/sh
# Koddaki her arayüz metninin bütün dillerde çevirisi olduğunu denetler. Anahtarları derleyici çıkarır.
set -e
cd "$(dirname "$0")/.."
keys=$(mktemp -d)
trap 'rm -rf "$keys"' EXIT
# Her hedefin metinleri ayrı klasöre: aynı adlı dosyalar (main.swift) birbirinin çıktısını ezmesin.
for target in marasco-app marasco-cli marasco-launcher; do
    mkdir "$keys/$target"
    swift build --target "$target" --scratch-path "$keys/build" \
        -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$keys/$target" >"$keys/log" 2>&1 ||
        { cat "$keys/log"; exit 1; }
done
python3 - "$keys" <<'P'
import glob, json, plistlib, re, subprocess, sys

used = set()
for path in glob.glob(sys.argv[1] + "/marasco-*/*.stringsdata"):
    with open(path) as file:
        for entries in json.load(file).get("tables", {}).values():
            used |= {entry["key"] for entry in entries}
if not used:
    sys.exit("Derleyici hiç metin çıkarmadı.")

problems = []
for path in sorted(glob.glob("Resources/*.lproj/Localizable.strings")):
    xml = subprocess.run(["plutil", "-convert", "xml1", "-o", "-", path], check=True, capture_output=True).stdout
    table = plistlib.loads(xml)
    problems += [f"{path}: çeviri yok: {key!r}" for key in sorted(used - table.keys())]
    problems += [f"{path}: kullanılmıyor: {key!r}" for key in sorted(table.keys() - used)]
    marks = lambda text: re.findall(r"%(?:lld|[@d])", text)
    problems += [f"{path}: yer tutucular farklı: {key!r}" for key, text in table.items() if marks(key) != marks(text)]
if problems:
    sys.exit("\n".join(problems))
print(f"{len(used)} metin bütün dillerde çevrili.")
P
