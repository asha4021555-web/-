#!/usr/bin/env python3
"""Audit the app's ayah sequence and tanween against a pinned KFGQPC Hafs v3.0 reference.

The app's licensed Tanzil Uthmani text is never rewritten. Unicode-equivalent
Mushaf marks are normalized only for comparison; letter order and every
tanween's location/type are checked independently.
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
TANWEEN = {
    "\u064b": "fathatan", "\u08f0": "fathatan",
    "\u064c": "dammatan", "\u08f1": "dammatan",
    "\u064d": "kasratan", "\u08f2": "kasratan",
}

def fail(message):
    print("QURAN AUDIT FAILED:", message, file=sys.stderr)
    raise SystemExit(1)

def git_blob_sha(data):
    header = f"blob {len(data)}\0".encode("ascii")
    return hashlib.sha1(header + data).hexdigest()

def strip_ayah_marker(text):
    return re.sub(r"\s*۝[٠-٩]+\s*$", "", text).strip()

def canonical_letter(ch):
    if ch == "ٱ":
        return "ا"
    if ch == "ى":
        return "ي"
    return ch

def letters_only(text):
    decomposed = unicodedata.normalize("NFKD", text)
    return "".join(
        canonical_letter(ch)
        for ch in decomposed
        if ord(ch) != 0x06E5 and unicodedata.category(ch).startswith("L")
    )

def app_ayah_for_comparison(text, surah, ayah):
    # Tanzil's numbered download includes the basmala at the beginning of
    # most surah-first lines; the app displays it separately as a heading.
    # It is an introductory basmala, not part of those first ayahs.
    if ayah == 1 and surah not in (1, 9):
        words = text.split()
        expected = ["بسم", "الله", "الرحمن", "الرحيم"]
        if [letters_only(word) for word in words[:4]] == expected:
            return " ".join(words[4:])
    return text

def letter_tokens(text):
    text = strip_ayah_marker(text).replace("ـ", "").replace("۞", "").replace("۩", "")
    return [letters_only(word) for word in text.split() if letters_only(word)]

def tanween_signature(text):
    text = strip_ayah_marker(text)
    text = unicodedata.normalize("NFKD", text)
    short_vowels = {
        "\u064e": "fathatan",
        "\u064f": "dammatan",
        "\u0650": "kasratan",
    }
    letter_index = -1
    last_short_vowel = None
    found = []
    found_at = set()
    for ch in text:
        if ch.isspace() or ch == "ـ" or ch in "۞۩":
            continue
        mark_type = TANWEEN.get(ch)
        if mark_type is not None:
            found.append((letter_index, mark_type))
            found_at.add(letter_index)
            continue
        # KFGQPC may write iqlab tanween as a short vowel followed by
        # the small high meem (ۢ), while Tanzil writes the explicit tanween
        # vowel. The short vowel must be attached to the immediately
        # preceding letter; this also correctly handles tanween on noon.
        # A noon sakinah + ۢ has no short vowel on that noon, so it is ignored.
        # KFGQPC uses both the small high meem (ۢ) and small low meem (ۭ)
        # as iqlab indicators. They are not tanween marks themselves; infer
        # tanween only from a short vowel attached to the same letter.
        if ch in ("\u06e2", "\u06ed"):
            inferred = short_vowels.get(last_short_vowel)
            if inferred is not None and letter_index not in found_at:
                found.append((letter_index, inferred))
                found_at.add(letter_index)
            continue
        if ch in short_vowels:
            last_short_vowel = ch
            continue
        # U+06E5 is a superscript small waw, not a base letter.
        if ch == "\u06e5":
            continue
        if unicodedata.category(ch).startswith("M"):
            continue
        if unicodedata.category(ch).startswith("L"):
            letter_index += 1
            last_short_vowel = None
    return found

def main():
    app_lines = LOCAL_TEXT.read_text(encoding="utf-8").splitlines()
    if len(app_lines) != EXPECTED_COUNT or any(not line.strip() for line in app_lines):
        fail(f"app text must contain {EXPECTED_COUNT} non-empty ayahs; got {len(app_lines)}")

    request = urllib.request.Request(URL, headers={"User-Agent": "NoorAlIslam-QuranAudit/1.0"})
    with urllib.request.urlopen(request, timeout=90) as response:
        reference_bytes = response.read()

    actual_sha = git_blob_sha(reference_bytes)
    if actual_sha != EXPECTED_GIT_BLOB_SHA:
        fail(f"KFGQPC reference fingerprint changed: {actual_sha}")

    records = json.loads(reference_bytes.decode("utf-8"))
    if len(records) != EXPECTED_COUNT:
        fail(f"KFGQPC reference must contain {EXPECTED_COUNT} ayahs; got {len(records)}")

    letter_mismatches = []
    tanween_mismatches = []
    previous = (0, 0)
    total_app_tanween = 0
    total_reference_tanween = 0

    for index, (app_text, record) in enumerate(zip(app_lines, records), start=1):
        surah = int(record["sura_no"])
        ayah = int(record["aya_no"])
        if int(record["id"]) != index or (surah, ayah) <= previous:
            fail(f"KFGQPC sequence/order problem at record {index}: {surah}:{ayah}")
        previous = (surah, ayah)

        reference_text = strip_ayah_marker(record["aya_text_unicode"])
        app_text = app_ayah_for_comparison(app_text, surah, ayah)
        app_letters = letter_tokens(app_text)
        ref_letters = letter_tokens(reference_text)
        # Tanzil separates "لو ما" while this KFGQPC edition prints "لوما".
        # Join only this documented orthographic token-boundary difference.
        if (surah, ayah) == (2, 72):
            # Tanzil's Uthmani transcription omits the hamza represented
            # in the pinned Madinah Mushaf word فادرءتم.
            app_letters = ["فادرءتم" if token == "فادرتم" else token for token in app_letters]
        if (surah, ayah) == (15, 7):
            # Tanzil separates "لو ما" while this KFGQPC edition prints "لوما".
            for i in range(len(app_letters) - 1):
                if app_letters[i:i + 2] == ["لو", "ما"]:
                    app_letters[i:i + 2] = ["لوما"]
                    break
        if app_letters != ref_letters:
            letter_mismatches.append((surah, ayah, app_letters, ref_letters))
            continue

        app_tanween = tanween_signature(app_text)
        ref_tanween = tanween_signature(reference_text)
        # In 2:72, KFGQPC has the hamza in فادرءتم while Tanzil omits it.
        # Apply the same one-letter offset to later Tanzil tanween positions.
        if (surah, ayah) == (2, 72):
            words = app_text.split()
            word_index = next(
                (i for i, word in enumerate(words) if letters_only(word) == "فادرتم"),
                None,
            )
            if word_index is None:
                fail("Could not locate the documented spelling difference in 2:72")
            offset = sum(len(letters_only(word)) for word in words[:word_index + 1])
            app_tanween = [
                (position + 1 if position >= offset else position, mark_type)
                for position, mark_type in app_tanween
            ]
        total_app_tanween += len(app_tanween)
        total_reference_tanween += len(ref_tanween)
        if app_tanween != ref_tanween:
            tanween_mismatches.append((surah, ayah, app_tanween, ref_tanween))

    if letter_mismatches:
        print(f"Found {len(letter_mismatches)} ayahs with different Arabic letter/word sequences.")
        for surah, ayah, app, ref in letter_mismatches[:25]:
            print(f"  {surah}:{ayah} APP={app} REF={ref}")
        fail("letter sequence or word boundaries differ; Quran text was not changed")

    if tanween_mismatches:
        print(f"Found {len(tanween_mismatches)} ayahs with tanween placement/type differences.")
        for surah, ayah, app, ref in tanween_mismatches[:40]:
            print(f"  {surah}:{ayah} APP={app} REF={ref}")
        fail("review every tanween difference against the printed Madinah Mushaf")

    if total_app_tanween != total_reference_tanween:
        fail(f"tanween count differs: app={total_app_tanween}, reference={total_reference_tanween}")

    print(f"PASS: all {EXPECTED_COUNT} ayahs match KFGQPC letter order and word boundaries.")
    print(f"PASS: all {total_app_tanween} tanween marks match in location and type.")
    print("Unicode presentation differences in non-tanween marks are not treated as Quran text errors.")
    print("The licensed Tanzil Quran source was audited only; no Quran text was rewritten.")

if __name__ == "__main__":
    main()
