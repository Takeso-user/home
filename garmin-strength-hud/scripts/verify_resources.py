#!/usr/bin/env python3
"""Static contract & integrity tests for Strength HUD resources, i18n, schema, and companion IDs."""

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ERRORS: list[str] = []


def fail(msg: str) -> None:
    ERRORS.append(msg)
    print(f"[FAIL] {msg}")


def ok(msg: str) -> None:
    print(f"[PASS] {msg}")


def load_strings(path: Path) -> dict[str, str]:
    tree = ET.parse(path)
    result: dict[str, str] = {}
    for elem in tree.getroot().findall("string"):
        key = elem.attrib.get("id", "")
        val = (elem.text or "").strip()
        if not key:
            fail(f"{path}: <string> missing id")
        if key in result:
            fail(f"{path}: duplicate string id '{key}'")
        if not val:
            fail(f"{path}: empty value for string id '{key}'")
        result[key] = val
    return result


def test_i18n_parity() -> dict[str, str]:
    en = load_strings(ROOT / "resources/strings/strings.xml")
    locales = {
        "DE": ROOT / "resources-deu/strings/strings.xml",
        "ES": ROOT / "resources-spa/strings/strings.xml",
        "FR": ROOT / "resources-fre/strings/strings.xml",
        "PL": ROOT / "resources-pol/strings/strings.xml",
        "RU": ROOT / "resources-rus/strings/strings.xml",
    }

    en_keys = set(en)
    for lang, path in locales.items():
        if not path.exists():
            fail(f"Missing Watch strings.xml for {lang}: {path}")
            continue
        keys = set(load_strings(path))
        missing = sorted(en_keys - keys)
        extra = sorted(keys - en_keys)
        if missing:
            fail(f"{lang} strings.xml missing keys: {missing}")
        if extra:
            fail(f"{lang} strings.xml has extra keys not in EN: {extra}")

    if not ERRORS:
        ok(f"i18n parity verified across EN/DE/ES/FR/PL/RU ({len(en_keys)} string keys each)")
    return en


def test_code_and_xml_references(en_strings: dict[str, str]) -> None:
    # 1. Rez.Strings.* in Monkey C source
    rez_refs: set[str] = set()
    for mc_file in (ROOT / "source").rglob("*.mc"):
        text = mc_file.read_text(encoding="utf-8")
        for match in re.findall(r"Rez\.Strings\.([A-Za-z0-9_]+)", text):
            rez_refs.add(match)
            if match not in en_strings:
                fail(f"{mc_file.relative_to(ROOT)} references missing Rez.Strings.{match}")

    # 2. @Strings.* in manifest/settings/fit XMLs
    for xml_rel in [
        "manifest.xml",
        "resources/settings/settings.xml",
        "resources/fit/fit_contributions.xml",
    ]:
        xml_text = (ROOT / xml_rel).read_text(encoding="utf-8")
        for match in re.findall(r"@Strings\.([A-Za-z0-9_]+)", xml_text):
            if match not in en_strings:
                fail(f"{xml_rel} references missing @Strings.{match}")

    # 3. @Properties.* in settings.xml exist in properties.xml
    props_root = ET.parse(ROOT / "resources/settings/properties.xml").getroot()
    prop_ids = {el.attrib.get("id", "") for el in props_root.findall("property")}
    settings_text = (ROOT / "resources/settings/settings.xml").read_text(encoding="utf-8")
    for match in re.findall(r"@Properties\.([A-Za-z0-9_]+)", settings_text):
        if match not in prop_ids:
            fail(f"settings.xml references missing @Properties.{match}")

    ok(f"All Rez.Strings ({len(rez_refs)}), @Strings, and @Properties references valid")


def test_schedule_json_schema() -> None:
    sched_path = ROOT / "schedule.json"
    raw = sched_path.read_bytes()
    if len(raw) >= 8192:
        fail(f"schedule.json is {len(raw)} bytes (must stay < 8192 bytes for Connect IQ)")
    data = json.loads(raw.decode("utf-8"))
    if data.get("version") != 2:
        fail(f"schedule.json expected version 2, got {data.get('version')}")
    catalog = data.get("catalog", [])
    workouts = data.get("workouts", [])
    if not catalog or not workouts:
        fail("schedule.json must contain non-empty catalog and workouts")
    cat_ids = {item["id"] for item in catalog if "id" in item}
    for w in workouts:
        if not w.get("id") or not w.get("title"):
            fail(f"schedule.json workout missing id/title: {w}")
        for ex in w.get("exercises", []):
            if ex.get("id") not in cat_ids:
                fail(f"schedule.json workout '{w['id']}' references unknown catalog id '{ex.get('id')}'")
    ok(f"schedule.json v2 valid ({len(raw)} bytes, {len(workouts)} workouts, {len(cat_ids)} catalog items)")


def test_watch_uuid_consistency() -> None:
    manifest_text = (ROOT / "manifest.xml").read_text(encoding="utf-8")
    m = re.search(r'id="([0-9a-f-]{36})"', manifest_text)
    if not m:
        fail("Could not find Watch App UUID in manifest.xml")
        return
    uuid = m.group(1)

    for rel in [
        "companion/PROTOCOL.md",
        "companion/ios/StrengthHudCompanion/Services/GarminCompanionManager.swift",
        "companion/android/app/src/main/java/pl/sergiuszmalcew/strengthhud/service/GarminCompanionService.kt",
    ]:
        txt = (ROOT / rel).read_text(encoding="utf-8")
        if uuid not in txt:
            fail(f"{rel} does not contain Watch App UUID {uuid}")

    ok(f"Watch App UUID ({uuid}) consistent across manifest, PROTOCOL.md, iOS, and Android")


def test_ios_localization_and_bundle_id() -> None:
    ios_res = ROOT / "companion/ios/StrengthHudCompanion/Resources"
    langs = ["en", "de", "es", "fr", "pl", "ru"]
    parsed: dict[str, set[str]] = {}
    for lang in langs:
        path = ios_res / f"{lang}.lproj/Localizable.strings"
        if not path.exists():
            fail(f"Missing iOS localization file: {path}")
            continue
        keys = set(re.findall(r'^"([^"]+)"\s*=\s*"[^"]*";', path.read_text(encoding="utf-8"), re.M))
        parsed[lang] = keys

    if "en" in parsed:
        en_keys = parsed["en"]
        for lang in ["de", "es", "fr", "pl", "ru"]:
            if lang in parsed:
                missing = sorted(en_keys - parsed[lang])
                extra = sorted(parsed[lang] - en_keys)
                if missing:
                    fail(f"iOS {lang}.lproj missing keys: {missing}")
                if extra:
                    fail(f"iOS {lang}.lproj extra keys: {extra}")
        ok(f"iOS Localizable.strings EN/DE/ES/FR/PL/RU parity verified ({len(en_keys)} keys each)")

    proj_yml = (ROOT / "companion/ios/project.yml").read_text(encoding="utf-8")
    if "pl.sergiuszmalcew.strengthhud" not in proj_yml:
        fail("iOS project.yml missing Bundle ID pl.sergiuszmalcew.strengthhud")
    else:
        ok("iOS Bundle ID pl.sergiuszmalcew.strengthhud verified")


def test_android_localization_and_app_id() -> None:
    res_dir = ROOT / "companion/android/app/src/main/res"
    files = {
        "en": res_dir / "values/strings.xml",
        "de": res_dir / "values-de/strings.xml",
        "es": res_dir / "values-es/strings.xml",
        "fr": res_dir / "values-fr/strings.xml",
        "pl": res_dir / "values-pl/strings.xml",
        "ru": res_dir / "values-ru/strings.xml",
    }
    parsed: dict[str, set[str]] = {}
    for lang, path in files.items():
        if not path.exists():
            fail(f"Missing Android strings.xml: {path}")
            continue
        tree = ET.parse(path)
        parsed[lang] = {el.attrib.get("name", "") for el in tree.getroot().findall("string") if el.attrib.get("name")}

    if "en" in parsed:
        en_keys = parsed["en"]
        for lang in ["de", "es", "fr", "pl", "ru"]:
            if lang in parsed:
                missing = sorted(en_keys - parsed[lang])
                extra = sorted(parsed[lang] - en_keys)
                if missing:
                    fail(f"Android values-{lang}/strings.xml missing keys: {missing}")
                if extra:
                    fail(f"Android values-{lang}/strings.xml extra keys: {extra}")
        ok(f"Android strings.xml EN/DE/ES/FR/PL/RU parity verified ({len(en_keys)} keys each)")

    gradle_txt = (ROOT / "companion/android/app/build.gradle.kts").read_text(encoding="utf-8")
    if 'applicationId = "pl.sergiuszmalcew.strengthhud"' not in gradle_txt:
        fail("Android build.gradle.kts missing applicationId pl.sergiuszmalcew.strengthhud")
    else:
        ok("Android applicationId pl.sergiuszmalcew.strengthhud verified")


def test_web_companion_and_legal_pages() -> None:
    web_root = ROOT / "companion/web"
    required_files = [
        "package.json",
        "Dockerfile",
        "railway.json",
        "src/server.mjs",
        "src/schema.mjs",
        "src/storage.mjs",
        "src/firebaseAuth.mjs",
        "public/index.html",
        "public/app.mjs",
        "public/importer.mjs",
        "public/styles.css",
        "public/manifest.webmanifest",
        "public/sw.js",
        "public/privacy.html",
        "public/support.html",
    ]
    missing = [rel for rel in required_files if not (web_root / rel).exists()]
    if missing:
        fail(f"Web Companion missing files: {missing}")
        return

    privacy = (web_root / "public/privacy.html").read_text(encoding="utf-8")
    if "pl.sergiuszmalcew.strengthhud" not in privacy:
        fail("companion/web/public/privacy.html missing Bundle ID pl.sergiuszmalcew.strengthhud")
    else:
        ok(f"Web Companion PWA + Sync API + legal pages verified ({len(required_files)} files)")


def test_amoled_icons_store_pack_and_apple_311() -> None:
    # 1. AMOLED high-res launcher icons present
    for folder in [
        "resources-round-390x390/drawables/launcher_icon.png",
        "resources-round-416x416/drawables/launcher_icon.png",
        "resources-round-454x454/drawables/launcher_icon.png",
    ]:
        if not (ROOT / folder).exists():
            fail(f"Missing AMOLED launcher icon: {folder}")

    # 2. Store release pack present
    if not (ROOT / "store/RELEASE_CHECKLIST.md").exists():
        fail("Missing store/RELEASE_CHECKLIST.md")

    # 3. Apple Guideline 3.1.1 audit: iOS & Android free companions must contain ZERO external checkout/payment links
    forbidden = re.compile(r"(lemonsqueezy|paddle\.com|stripe\.com|kiezelpay|checkout\.|buy\s+pro|unlock\s+lifetime)", re.I)
    scanned = 0
    for base_rel in ["companion/ios/StrengthHudCompanion", "companion/android/app/src/main"]:
        for path in (ROOT / base_rel).rglob("*"):
            if path.is_file() and path.suffix in {".swift", ".kt", ".strings", ".xml"}:
                scanned += 1
                txt = path.read_text(encoding="utf-8", errors="ignore")
                m = forbidden.search(txt)
                if m:
                    fail(f"Apple 3.1.1 violation in {path.relative_to(ROOT)}: matched '{m.group(0)}'")

    ok(f"AMOLED icons, Store Release Pack, and Apple 3.1.1 audit PASS ({scanned} iOS/Android files clean)")


def main() -> int:
    en = test_i18n_parity()
    test_code_and_xml_references(en)
    test_schedule_json_schema()
    test_watch_uuid_consistency()
    test_ios_localization_and_bundle_id()
    test_android_localization_and_app_id()
    test_web_companion_and_legal_pages()
    test_amoled_icons_store_pack_and_apple_311()

    if ERRORS:
        print(f"\nFAILED: {len(ERRORS)} error(s) found.")
        return 1
    print("\nALL STATIC & CONTRACT TESTS PASSED.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
