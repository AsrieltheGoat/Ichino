import os
import json
import xml.etree.ElementTree as ET

BASE = r"G:\Package\Sinmai_Data\StreamingAssets\A000"
OUT = r"E:\projects\Ichino\assets\data\a000_mapping.json"


def txt(node, tag):
    el = node.find(tag)
    return (el.text or "").strip() if el is not None else ""


def ref(node, tag):
    el = node.find(tag)
    if el is None:
        return {"id": 0, "str": ""}
    i = el.find("id")
    s = el.find("str")
    id_text = (i.text or "").strip() if i is not None else ""
    return {
        "id": int(id_text) if id_text.lstrip("-").isdigit() else 0,
        "str": (s.text or "").strip() if s is not None else "",
    }


def first_xml(folder):
    for f in sorted(os.listdir(folder)):
        if f.lower().endswith(".xml"):
            return os.path.join(folder, f)
    return None


def collect(folder_name):
    out = {}
    root = os.path.join(BASE, folder_name)
    if not os.path.isdir(root):
        return out
    for name in sorted(os.listdir(root)):
        folder = os.path.join(root, name)
        if not os.path.isdir(folder):
            continue
        path = first_xml(folder)
        if not path:
            continue
        try:
            node = ET.parse(path).getroot()
        except Exception as exc:
            print("skip", path, exc)
            continue
        nm = ref(node, "name")
        if not nm["id"] or not nm["str"]:
            continue
        out[nm["id"]] = {
            "id": nm["id"],
            "name": nm["str"],
            "genre": ref(node, "genre")["str"],
        }
    return out


collections = {}
labels = {"title": (2, "Title"), "icon": (3, "Icon"), "plate": (1, "Nameplate"), "frame": (11, "Background")}
for folder, (kind, label) in labels.items():
    found = collect(folder)
    items = [found[k] for k in sorted(found)]
    collections[str(kind)] = {"kind": kind, "label": label, "items": items}
    print("collection", folder, kind, len(items))

found_partners = collect("partner")
partners = [found_partners[k] for k in sorted(found_partners)]
print("partners", len(partners))

tickets = []
troot = os.path.join(BASE, "ticket")
for name in sorted(os.listdir(troot)):
    folder = os.path.join(troot, name)
    if not os.path.isdir(folder):
        continue
    path = first_xml(folder)
    if not path:
        continue
    node = ET.parse(path).getroot()
    nm = ref(node, "name")
    if not nm["id"] or not nm["str"]:
        continue
    tk = ref(node, "ticketKind")
    tickets.append({
        "id": nm["id"],
        "name": nm["str"],
        "ticketKind": tk["id"],
        "kindName": tk["str"],
        "isMoney": txt(node, "isMoney") == "true",
        "areaPercent": int(txt(node, "areaPercent") or 0),
        "maxCount": int(txt(node, "maxCount") or 0),
        "detail": txt(node, "detail"),
    })
tickets.sort(key=lambda t: t["id"])
print("tickets", len(tickets))

songs = []
sroot = os.path.join(BASE, "music")
seen = set()
for name in sorted(os.listdir(sroot)):
    folder = os.path.join(sroot, name)
    if not os.path.isdir(folder):
        continue
    path = os.path.join(folder, "Music.xml")
    if not os.path.exists(path):
        continue
    try:
        node = ET.parse(path).getroot()
    except Exception as exc:
        print("skip", path, exc)
        continue
    nm = ref(node, "name")
    mid = nm["id"]
    if not mid or mid in seen:
        continue
    seen.add(mid)
    ev = ref(node, "eventName")
    songs.append({
        "id": mid,
        "name": nm["str"],
        "artist": ref(node, "artistName")["str"],
        "genre": ref(node, "genreName")["str"],
        "version": int(txt(node, "version") or 0),
        "versionName": ref(node, "AddVersion")["str"],
        "lockType": int(txt(node, "lockType") or 0),
        "subLockType": int(txt(node, "subLockType") or 0),
        "eventId": ev["id"],
        "disable": txt(node, "disable") == "true",
    })
songs.sort(key=lambda s: s["id"])
print("songs", len(songs))

collection_types = []
ctroot = os.path.join(BASE, "collectionType")
for name in sorted(os.listdir(ctroot)):
    folder = os.path.join(ctroot, name)
    if not os.path.isdir(folder):
        continue
    path = first_xml(folder)
    if not path:
        continue
    node = ET.parse(path).getroot()
    nm = ref(node, "name")
    collection_types.append({
        "id": nm["id"],
        "key": nm["str"],
        "genreName": txt(node, "genreName"),
        "twoLine": txt(node, "genreNameTwoLine"),
    })
collection_types.sort(key=lambda x: x["id"])

data = {
    "source": "Sinmai_Data/StreamingAssets",
    "generatedAt": "2026-12-16",
    "collectionTypes": collection_types,
    "collections": collections,
    "partners": partners,
    "tickets": tickets,
    "songs": songs,
}
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(data, fh, ensure_ascii=False, separators=(",", ":"))
print("wrote", OUT, os.path.getsize(OUT), "bytes")
print("hidden-lock songs", sum(1 for s in songs if s["lockType"] != 0))
