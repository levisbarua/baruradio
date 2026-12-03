"""Generates updates/stations.json and updates/version.json from the Dart codebase."""
import datetime
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
STATION_SERVICE = ROOT / "lib" / "services" / "station_service.dart"
PUBSPEC = ROOT / "pubspec.yaml"
UPDATES_DIR = ROOT / "updates"


def extract_stations(source: str) -> list[dict]:
    blocks = re.findall(r"RadioStation\s*\((.*?)\n\s*\),", source, flags=re.DOTALL)
    stations = []
    fields = ("id", "name", "genre", "country", "bitrate", "streamUrl", "homepage", "favicon", "assetLogo", "description")
    for block in blocks:
        item = {}
        for field in fields:
            m = re.search(rf"{field}\s*:\s*'((?:\\'|[^'])*)'", block)
            if m:
                item[field] = m.group(1).replace("\\'", "'")
        if item.get("id") and item.get("streamUrl"):
            stations.append(item)
    return stations


def extract_version(pubspec_text: str) -> tuple[str, int]:
    m = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)", pubspec_text, flags=re.MULTILINE)
    if not m:
        return "1.1.0", 2
    return m.group(1), int(m.group(2))


def main() -> None:
    UPDATES_DIR.mkdir(parents=True, exist_ok=True)
    now_iso = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    stations = extract_stations(STATION_SERVICE.read_text(encoding="utf-8"))
    stations_payload = {
        "catalogVersion": 1,
        "updatedAt": now_iso,
        "deletedIds": [],
        "stations": stations,
    }
    (UPDATES_DIR / "stations.json").write_text(
        json.dumps(stations_payload, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    version_name, version_code = extract_version(PUBSPEC.read_text(encoding="utf-8"))
    version_payload = {
        "versionName": version_name,
        "versionCode": version_code,
        "apkUrl": f"https://github.com/levisbarua/baruradio/releases/download/v{version_name}/Baruradio-v{version_name}.apk",
        "releaseNotes": "Online station directory sync and GitHub Releases in-app APK updater.",
        "publishedAt": now_iso,
    }
    (UPDATES_DIR / "version.json").write_text(
        json.dumps(version_payload, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Generated {len(stations)} stations -> updates/stations.json")
    print(f"Generated version {version_name}+{version_code} -> updates/version.json")


if __name__ == "__main__":
    main()
