#!/usr/bin/env python3
"""Compare the app's complete Tanzil Uthmani text with the KFGQPC Hafs v3.0
Unicode ayah dataset. This is an audit only: it never rewrites Quran text.
"""
import hashlib
import json
import re
import sys
import unicodedata
import urllib.request
from pathlib import Path

URL = (
    "https://raw.githubusercontent.com/abofahad506/-quran-uthmani-text/"
    "160a9d9fc4b3ae6e87669685af849c09964bceba/src/kfgqpc_hafs_v30.json"
)
EXPECTED_GIT_BLOB_SHA = "d416ad1232981eca63a8f8d37737a4d8f2fcc949"
EXPECTED_COUNT = 6236
LOCAL_TEXT = Path("assets/quran-uthmani.txt")

def fail(message):
    print("QURAN AUDIT FAILED:", message, file=sys.stderr)
    raise SystemExit(1)

def git_blob_sha(data):
    header = f"blob {len(data)}\\0".encode("ascii")
    return hashlib.sha1(header + data).hexdigest()

def strip_ayah_marker(text):
    # KFGQPC stores the ayah-end medallion and Eastern Arabic verse number
    # in the same field; the app stores the verse number separately.
    return re.sub(r"\\s*۝[٠-٩]+\\s*$", "", text).strip()

def comparison_form(text):
    # Comparison only. The original source strings are never modified.
    return unicodedata.normalize("NFC", " ".join(text.split()))

def main():
    raw = LOCAL_TEXT.read_text(encoding="utf-8").splitlines()
    if len(raw) != EXPECTED_COUNT or any(not line.strip() for line in raw):
        fail(f"app text must contain {EXPECTED_COUNT} non-empty ayahs; got {len(raw)}")

    request = urllib.request.Request(URL, headers={"User-Agent": "NoorAlIslam-QuranAudit/1.0"})
    with urllib.request.urlopen(request, timeout=90) as response:
        reference_bytes = response.read()

    actual_sha = git_blob_sha(reference_bytes)
    if actual_sha != EXPECTED_GIT_BLOB_SHA:
        fail(f"KFGQPC reference fingerprint changed: {actual_sha}")

    records = json.loads(reference_bytes.decode("utf-8"))
    if len(records) != EXPECTED_COUNT:
        fail(f"KFGQPC reference must contain {EXPECTED_COUNT} ayahs; got {len(records)}")

    mismatches = []
    previous = (0, 0)
    for index, (app_text, record) in enumerate(zip(raw, records), start=1):
        surah = int(record["sura_no"])
        ayah = int(record["aya_no"])
        if int(record["id"]) != index or (surah, ayah) <= previous:
            fail(f"KFGQPC sequence/order problem at record {index}: {surah}:{ayah}")
        previous = (surah, ayah)

        reference_text = strip_ayah_marker(record["aya_text_unicode"])
        if comparison_form(app_text) != comparison_form(reference_text):
            mismatches.append((surah, ayah, app_text, reference_text))

    if mismatches:
        print(f"Found {len(mismatches)} exact Unicode differences against KFGQPC Hafs v3.0.")
        print("No Quran text was changed. First 30 differences:")
        for surah, ayah, app_text, reference_text in mismatches[:30]:
            print(f"  {surah}:{ayah}")
            print(f"    APP:  {app_text}")
            print(f"    KFGQPC: {reference_text}")
        fail("resolve and document every difference before approving the Quran text")

    print("PASS: all 6,236 ayahs match the pinned KFGQPC Hafs v3.0 Unicode source exactly.")
    print("The Quran text was audited only; no source text was edited.")

if __name__ == "__main__":
    main()
