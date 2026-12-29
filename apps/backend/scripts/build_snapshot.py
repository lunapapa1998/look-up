"""Build the static data snapshot the Android app reads.

Runs in GitHub Actions (.github/workflows/public-data.yml). It calls the same
API handlers the FastAPI app serves, once per region, and writes the responses
as JSON files. Service keys therefore stay in GitHub Secrets: they are never
inside the APK, the output files, or the logs.

    uv run python scripts/build_snapshot.py OUT_DIR
"""

from __future__ import annotations

import json
import logging
import os
import re
import sys
import time
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote, unquote

import httpx
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.main import app  # noqa: E402
from app.regions import registry  # noqa: E402
from app.species.wikipedia import _USER_AGENT  # noqa: E402
from app.suitability import config  # noqa: E402
from app.suitability.providers.weather import (  # noqa: E402
    WeatherProvider,
    latlng_to_grid,
)
from app.suitability.providers.light_pollution import LightPollutionProvider  # noqa: E402
from app.suitability.service import get_suitability_service  # noqa: E402
from app.trails.service import get_trails_service  # noqa: E402
from app.trips import build_trip  # noqa: E402

KST = timezone(timedelta(hours=9))
# How long an older good file may stand in when a source fails this run.
# Places, courses and species change slowly, so a run reuses files younger than
# this. With the hourly schedule each service then stays under about 500 of the
# 1,000 calls a day a development key allows. Pushes and manual runs set
# SNAPSHOT_FORCE=true to fetch everything.
PLACES_REFRESH = timedelta(hours=20)
MAX_AGE = {
    "conditions": timedelta(hours=6),
    # Between the two limits a score is marked degraded, see save_score().
    "scores": timedelta(hours=24),
    "places": timedelta(days=7),
}


KTO_SOURCES = ("두루누비", "국문 관광정보")
OTHER_SOURCES = ("GBIF 새 관찰 기록", "위키백과")
# Exit code: data.go.kr cannot be reached from this machine, try another one.
BLOCKED = 75


def is_blocked(sources: dict[str, str]) -> bool:
    """Whether no data.go.kr service accepts a connection.

    Some GitHub machines never get through while the next one does at once, so
    waiting on the same machine does not help.
    """
    return all(
        state in ("ConnectTimeout", "ConnectError")
        for name, state in sources.items()
        if name not in OTHER_SOURCES
    )


def secret_forms() -> set[str]:
    forms: set[str] = set()
    for name in ("DATA_GO_KR_SERVICE_KEY", "KTO_SERVICE_KEY", "KMA_APIHUB_KEY"):
        value = os.getenv(name, "").strip()
        if value:
            decoded = unquote(value)
            forms |= {value, decoded, quote(decoded, safe="")}
    return forms


def reuse_identical_requests() -> None:
    """Answer a repeated GET from memory for the rest of this run.

    Regions and courses ask for the same course list, GPX files and moon data
    many times; data.go.kr development keys allow 1,000 calls a day.
    """
    seen: dict[str, httpx.Response] = {}
    original = httpx.Client.get

    def get(self: httpx.Client, url, *, params=None, **kwargs) -> httpx.Response:
        if isinstance(self, TestClient):
            return original(self, url, params=params, **kwargs)
        key = str(httpx.URL(url, params=params) if params else url)
        if key not in seen:
            response = original(self, url, params=params, **kwargs)
            if response.status_code != 200:
                return response
            seen[key] = response
        return seen[key]

    httpx.Client.get = get


def probe_sources() -> dict[str, str]:
    """One request per source: "ok", or a short reason that is safe to publish."""
    keys = {name: config.get_trails_config().service_key for name in KTO_SOURCES}
    default_key = config.get_tide_config().service_key
    now = datetime.now(KST)
    base = (now - timedelta(minutes=45)).replace(minute=30)
    nx, ny = latlng_to_grid(37.5921, 126.3984)
    tour = {"MobileOS": "ETC", "MobileApp": "lookup", "_type": "json", "numOfRows": 1, "pageNo": 1}
    ymd = now.strftime("%Y%m%d")
    trails, astro = config.get_trails_config(), config.get_astronomy_config()
    requests = {
        "두루누비": (f"{trails.durunubi_base_url}/courseList", tour),
        "국문 관광정보": (
            f"{trails.tourapi_base_url}/locationBasedList2",
            {**tour, "mapX": 126.3984, "mapY": 37.5921, "radius": 5000, "contentTypeId": 39},
        ),
        "천문연 출몰시각": (
            f"{astro.riseset_base_url}/getLCRiseSetInfo",
            {"locdate": ymd, "longitude": 126.3984, "latitude": 37.5921, "_type": "json"},
        ),
        "천문연 월령": (
            f"{astro.lunph_base_url}/getLunPhInfo",
            {"solYear": ymd[:4], "solMonth": ymd[4:6], "solDay": ymd[6:], "_type": "json"},
        ),
        "해양조사원 조석": (config.get_tide_config().base_url, {"obsCode": "DT_0001"}),
        "기상청 초단기예보": (
            f"{config.get_weather_config().data_go_kr_base_url}/getUltraSrtFcst",
            {
                "pageNo": 1, "numOfRows": 1, "dataType": "JSON", "nx": nx, "ny": ny,
                "base_date": base.strftime("%Y%m%d"), "base_time": base.strftime("%H%M"),
            },
        ),
    }
    result: dict[str, str] = {}
    with httpx.Client(timeout=15) as client:
        for name, (url, params) in requests.items():
            key = keys.get(name, default_key)
            if not key:
                result[name] = "키 없음"
                continue
            try:
                response = client.get(url, params={"serviceKey": key, **params})
                body = response.text
                error = re.search(r"returnAuthMsg>([A-Z_ ]+)<", body) or re.search(
                    r'"?resultMsg"?[>:"\s]+([A-Z_ ]+)[<"]', body
                )
                failed = response.status_code != 200 or "SERVICE ERROR" in body or (
                    error is not None and not error[1].startswith(("NORMAL", "OK"))
                )
                detail = f" {error[1]}" if error else ""
                result[name] = f"HTTP {response.status_code}{detail}" if failed else "ok"
            except httpx.HTTPError as exc:
                result[name] = type(exc).__name__
        for name, url, params in (
            ("GBIF 새 관찰 기록", "https://api.gbif.org/v1/occurrence/search", {"limit": 0}),
            ("위키백과", "https://ko.wikipedia.org/api/rest_v1/page/summary/저어새", {}),
        ):
            try:
                response = client.get(url, params=params, headers={"User-Agent": _USER_AGENT})
                ok = response.status_code == 200
                result[name] = "ok" if ok else f"HTTP {response.status_code}"
            except httpx.HTTPError as exc:
                result[name] = type(exc).__name__
    return result


def look_up_star_spots() -> dict[str, list[dict]]:
    """Official TourAPI name/address/coordinates, to check regions/registry.py."""
    trails = config.get_trails_config()
    found: dict[str, list[dict]] = {}
    # Only needed after a code change, so scheduled runs skip these calls.
    if not trails.service_key or os.getenv("SNAPSHOT_FORCE") != "true":
        return found
    with httpx.Client(timeout=15) as client:
        for keyword in (
            "강화천문과학관", "육백마지기", "영양반딧불이", "반디랜드",
            "별마로천문대", "제주별빛누리공원", "류방택천문", "순천만천문대", "인제 천문",
        ):
            try:
                response = client.get(
                    f"{trails.tourapi_base_url}/searchKeyword2",
                    params={
                        "serviceKey": trails.service_key, "MobileOS": "ETC",
                        "MobileApp": "lookup", "_type": "json", "numOfRows": 5,
                        "pageNo": 1, "keyword": keyword,
                    },
                )
                items = response.json()["response"]["body"]["items"]["item"]
                found[keyword] = [
                    {k: item.get(k) for k in ("title", "addr1", "mapy", "mapx")} for item in items
                ]
            except (httpx.HTTPError, ValueError, KeyError, TypeError):
                found[keyword] = []
    return found


def sqm_at(lat: float, lng: float) -> float:
    return LightPollutionProvider().fetch(lat, lng, "night").evidence["sqmValue"]


def slug(sci_name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", sci_name.lower()).strip("-")


def area_name(address: dict) -> str | None:
    """'하점면 신봉리 일대' from a Nominatim address, or None without Hangul."""
    wide = next((address[k] for k in ("town", "suburb", "borough", "county", "city") if k in address), "")
    near = next((address[k] for k in ("village", "quarter", "neighbourhood", "hamlet") if k in address), "")
    parts = [part for part in dict.fromkeys((wide, near)) if re.search("[가-힣]", part)]
    return f"{' '.join(parts)} 일대" if parts else None


class PlaceNames:
    """Korean area names for bird spots whose record has only an ID or English.

    Names are kept in the snapshot, so each coordinate is asked once. New ones
    follow the OpenStreetMap Nominatim policy: one request per second.
    """

    MAX_NEW = 120

    def __init__(self, path: Path):
        self.path = path
        self.names: dict[str, str | None] = (
            json.loads(path.read_text("utf-8")) if path.exists() else {}
        )
        self.asked = 0

    def look_up(self, lat: float, lng: float) -> str | None:
        key = f"{lat:.3f},{lng:.3f}"
        if key not in self.names and self.asked < self.MAX_NEW:
            self.asked += 1
            time.sleep(1.1)
            try:
                response = httpx.get(
                    "https://nominatim.openstreetmap.org/reverse",
                    params={"lat": lat, "lon": lng, "format": "jsonv2", "zoom": 16, "accept-language": "ko"},
                    headers={"User-Agent": _USER_AGENT},
                    timeout=10,
                )
                response.raise_for_status()
                self.names[key] = area_name(response.json().get("address", {}))
            except (httpx.HTTPError, ValueError):
                return None  # not remembered: ask again next run
        return self.names.get(key)

    def apply(self, spots: list[dict], region_label: str) -> None:
        used: Counter[str] = Counter()
        for spot in spots:
            if spot["kind"] != "bird":
                continue
            if not re.search("[가-힣]", spot["name"]):
                spot["name"] = (
                    self.look_up(spot["coord"]["lat"], spot["coord"]["lng"])
                    or f"{region_label.split()[-1]} 관찰 지점"
                )
            used[spot["name"]] += 1
            if used[spot["name"]] > 1:
                spot["name"] += f" {used[spot['name']]}"

    def save(self) -> None:
        self.path.write_text(json.dumps(self.names, ensure_ascii=False), "utf-8")


class Snapshot:
    def __init__(self, out: Path):
        self.out = out
        self.now = datetime.now(KST)
        self.client = TestClient(app, raise_server_exceptions=False)
        self.previous = {}
        if (out / "meta.json").exists():
            self.previous = json.loads((out / "meta.json").read_text("utf-8")).get("files", {})
        self.files: dict[str, str] = {}

    def get(self, path: str, **params) -> dict | None:
        response = self.client.get(path, params=params)
        return response.json() if response.status_code == 200 else None

    def reuse(self, name: str) -> dict | None:
        """The previous file, if it is recent enough not to ask again."""
        written_at = self.previous.get(name)
        if os.getenv("SNAPSHOT_FORCE") == "true" or not written_at:
            return None
        if self.now - datetime.fromisoformat(written_at) > PLACES_REFRESH:
            return None
        self.files[name] = written_at
        return json.loads((self.out / name).read_text("utf-8"))

    def published(self, name: str) -> dict:
        """What the app shows now, however old it is."""
        target = self.out / name
        return json.loads(target.read_text("utf-8")) if target.exists() else {}

    def remember_routes(self) -> None:
        """Take start and end points of known courses from the published files.

        They come from a route file on another server than the API. When that
        server does not answer, every course would disappear.
        """
        known = {
            course["gpxUrl"]: (course["start"], course["end"])
            for region in registry.REGIONS
            for course in self.published(f"regions/{region.id}/trails.json").get("courses", [])
        }
        service = get_trails_service()
        fetch = type(service)().fetch_gpx_endpoints
        service.fetch_gpx_endpoints = lambda url: known.get(url) or fetch(url)
        for url in list(known)[:1]:
            try:
                state = f"HTTP {httpx.get(url, timeout=10).status_code}"
            except httpx.HTTPError as exc:
                state = type(exc).__name__
            print(f"두루누비 경로 파일 서버: {state}", flush=True)

    def get_trails(self, region) -> dict | None:
        """Courses and places near a region; empty lists keep what was there.

        A failed lookup looks the same as "nothing found" in this response.
        """
        name = f"regions/{region.id}/trails.json"
        before = self.published(name)
        trails = self.get(
            "/api/trails", region=region.id, lat=region.center_lat, lng=region.center_lng
        )
        if not trails or trails["degraded"]:
            self.save(name, None, False, "places")
            return before if name in self.files else trails
        for key in ("courses", "attractions", "heritageEats", "stays"):
            trails[key] = trails.get(key) or before.get(key, [])
        self.save(name, trails, True, "places")
        return trails

    def refresh_scores(self, name: str, trails: dict) -> None:
        """Reused courses still get today's score for the featured one."""
        if not trails["courses"]:
            return
        course = trails["courses"][0]
        for mode in ("day", "night"):
            data = self.get("/api/suitability", mode=mode, **course["end"])
            course[f"{mode}Suitability"] = data and {
                "score": data["score"],
                "label": data["label"],
                "status": "approx" if data["degraded"] else "live",
            }
        (self.out / name).write_text(json.dumps(trails, ensure_ascii=False), "utf-8")

    def save(self, name: str, payload: dict | None, usable: bool, kind: str) -> None:
        """Write a good payload; otherwise keep the previous file while fresh."""
        target = self.out / name
        if payload is not None and usable:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(json.dumps(payload, ensure_ascii=False), "utf-8")
            self.files[name] = self.now.isoformat(timespec="seconds")
            return
        if self.recent(name, kind):
            self.files[name] = self.previous[name]
        else:
            target.unlink(missing_ok=True)

    def recent(self, name: str, kind: str) -> bool:
        """Whether the previous file may still stand in for a failed one."""
        written_at = self.previous.get(name)
        return bool(written_at) and (
            self.now - datetime.fromisoformat(written_at) < MAX_AGE[kind]
        )

    def save_score(self, region, mode: str) -> bool:
        """Write a region's score; True when every source answered."""
        name = f"regions/{region.id}/suitability-{mode}.json"
        data = self.get(
            "/api/suitability", mode=mode, lat=region.center_lat, lng=region.center_lng
        )
        complete = data is not None and not data["degraded"]
        weather = data is not None and any(
            layer["key"] == "environment" and layer["status"] in ("live", "approx")
            for layer in data["layers"]
        )
        # A missing source is left out of the average, so without the moon or the
        # weather a poor night scores too high. A recent complete score is better,
        # and without weather even an older one is.
        recent = self.recent(name, "conditions")
        usable = complete or (weather and not recent)
        self.save(name, data, usable, "scores")
        if not usable and not recent and name in self.files:
            # The app then says that some data could not be loaded.
            target = self.out / name
            kept = {**json.loads(target.read_text("utf-8")), "degraded": True}
            target.write_text(json.dumps(kept, ensure_ascii=False), "utf-8")
        return complete

    def build(self) -> None:
        # The server refreshes weather in the background; here we wait for it.
        get_suitability_service()._providers["environment"] = WeatherProvider()
        center = registry.REGIONS[0]
        regions = self.get("/api/regions", lat=center.center_lat, lng=center.center_lng)
        self.save("regions.json", regions, regions is not None, "places")
        place_names = PlaceNames(self.out / "place-names.json")
        self.remember_routes()
        courses: set[str] = set()
        species: dict[str, dict] = {}
        trips: list[dict] = []
        incomplete: list[tuple] = []
        for region in registry.REGIONS:
            print(f"{datetime.now(KST):%H:%M:%S} {region.label}", flush=True)
            base = f"regions/{region.id}"
            at = {"lat": region.center_lat, "lng": region.center_lng}
            for mode in ("day", "night"):
                if not self.save_score(region, mode):
                    incomplete.append((region, mode))
            sky = self.get("/api/starlight-forecast", **at)
            self.save(f"{base}/starlight.json", sky, bool(sky) and not sky.get("degraded"), "conditions")
            tide = self.get("/api/tide/today", **at)
            self.save(f"{base}/tide.json", tide, bool(tide) and not tide.get("degraded"), "conditions")
            name = f"{base}/trails.json"
            trails = self.reuse(name)
            if trails:
                self.refresh_scores(name, trails)
            else:
                trails = self.get_trails(region)
            name = f"{base}/observation-map.json"
            spots = self.reuse(name)
            if not spots:
                spots = self.get("/api/observation-map", region=region.id, **at)
                if spots:
                    place_names.apply(spots["spots"], region.label)
                self.save(name, spots, bool(spots and spots["spots"]), "places")
            if trails and spots and not trails["degraded"]:
                trip = build_trip(region, trails, spots, sqm_at)
                if trip:
                    trips.append(trip)
            courses |= {c["crsIdx"] for c in (trails or {}).get("courses", [])}
            for spot in (spots or {}).get("spots", []):
                for bird in (spot.get("birds") or {}).get("topSpecies", []):
                    if bird.get("nameSci"):
                        species[bird["nameSci"]] = bird
        self.save("trips.json", {"trips": trips}, bool(trips), "places")
        place_names.save()
        print(f"{datetime.now(KST):%H:%M:%S} 코스 {len(courses)}, 새 {len(species)}종", flush=True)
        for crs_idx in sorted(courses):
            name = f"trails/{crs_idx}.json"
            if self.reuse(name):
                continue
            data = self.get("/api/trails/detail", crsIdx=crs_idx)
            if data and not data["elevationProfile"]:
                data["elevationProfile"] = self.published(name).get("elevationProfile", [])
            self.save(name, data, bool(data) and not data.get("degraded"), "places")
        for sci, bird in sorted(species.items()):
            name = f"species/{slug(sci)}.json"
            if self.reuse(name):
                continue
            data = self.get("/api/species", sci=sci, ko=bird.get("nameKo"))
            # "none" still carries the conservation grade, so keep it unless an
            # earlier run already found the article.
            found = bool(data) and (data["source"] != "none" or name not in self.previous)
            self.save(name, data, found, "places")
        # One more try for sources that failed a few minutes ago. Stop at the
        # first failure so that an outage does not add minutes of timeouts.
        recovered = 0
        for region, mode in incomplete:
            if not self.save_score(region, mode):
                break
            recovered += 1
        if incomplete:
            print(f"불완전한 점수 {len(incomplete)}건, 재시도로 복구 {recovered}건", flush=True)


def main() -> int:
    # httpx logs full request URLs, which carry the service key.
    logging.disable(logging.CRITICAL)
    secrets = secret_forms()
    if os.getenv("GITHUB_ACTIONS"):
        for value in secrets:
            print(f"::add-mask::{value}")

    reuse_identical_requests()
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    sources = probe_sources()
    blocked = is_blocked(sources)
    if blocked and os.getenv("SNAPSHOT_MAY_RETRY") == "true":
        print("공공데이터 서버에 접속할 수 없는 컴퓨터, 다른 컴퓨터에서 다시 시도", flush=True)
        return BLOCKED
    if (
        os.getenv("KTO_SERVICE_KEY")
        and not blocked
        and any(sources[name] != "ok" for name in KTO_SOURCES)
    ):
        # Never let a dead contest key take the courses and places down.
        print("KTO_SERVICE_KEY 사용 불가, 기본 키로 전환:",
              {name: sources[name] for name in KTO_SOURCES}, flush=True)
        del os.environ["KTO_SERVICE_KEY"]
        sources = probe_sources()
    kto_key = "공모전 등록 키" if os.getenv("KTO_SERVICE_KEY") else "기본 키"
    print(f"관광공사 API: {kto_key} 사용", flush=True)
    for name, state in sources.items():
        print(f"{name}: {state}", flush=True)

    snapshot = Snapshot(out)
    snapshot.build()
    meta = {
        "generatedAt": snapshot.now.isoformat(timespec="seconds"),
        "sources": sources,
        "ktoKey": kto_key,
        "starSpots": look_up_star_spots(),
        "files": dict(sorted(snapshot.files.items())),
    }
    (out / "meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), "utf-8")

    for path in out.rglob("*.json"):
        text = path.read_text("utf-8")
        if any(value in text for value in secrets):
            path.unlink()
            print(f"error: {path.name} contained a key and was removed")
            return 1
    print(f"{len(snapshot.files)} files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
