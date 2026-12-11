import glob, os, json, re, shutil

SRC = "/downloads"
DST = "/downloads/coop-source/assets/vo/salma"
os.makedirs(DST, exist_ok=True)

files = sorted(glob.glob(os.path.join(SRC, "*.wav")))
mapping = []
for f in files:
    base = os.path.basename(f)
    m = re.match(r"^(\d{2}_[a-z0-9_]+)-[0-9a-f]+\.wav$", base)
    if not m:
        continue
    clean = m.group(1) + ".wav"
    shutil.copyfile(f, os.path.join(DST, clean))
    mapping.append(clean)
mapping.sort()
print("copied", len(mapping), "wavs")
print(mapping[:3], mapping[-2:])

# attach file names to the story JSON in the order the manifest used
order = [
    "01_open_a", "02_open_b", "03_open_c1", "04_open_c2",
    "05_gather_a", "06_gather_b",
    "07_theft_a", "08_theft_b", "09_theft_c", "10_theft_c1", "11_theft_c2",
    "12_smell_a", "13_smell_b", "14_smell_c",
    "15_door_a", "16_door_b", "17_door_c", "18_door_d", "19_door_c1", "20_door_c2",
    "21_end_give_a", "22_end_give_b", "23_end_refuse_a", "24_end_refuse_b",
]
jp = "/downloads/coop-source/assets/vo/story_salma_younes.json"
data = json.load(open(jp, encoding="utf-8"))
i = 0
for beat in data["beats"]:
    for line in beat.get("lines", []):
        line["file"] = order[i] + ".wav"
        i += 1
    if "choice" in beat:
        for c in beat["choice"]:
            c["line"]["file"] = order[i] + ".wav"
            i += 1
data["line_count"] = i
json.dump(data, open(jp, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("lines mapped:", i)
