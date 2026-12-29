from __future__ import annotations

import importlib.util
import json
from datetime import timedelta
from pathlib import Path

import httpx
import pytest

_PATH = Path(__file__).resolve().parents[1] / "scripts" / "build_snapshot.py"
_spec = importlib.util.spec_from_file_location("build_snapshot", _PATH)
build_snapshot = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(build_snapshot)


def test_secret_forms_cover_encoded_and_decoded_key(monkeypatch) -> None:
    monkeypatch.setenv("DATA_GO_KR_SERVICE_KEY", "a%2Fb%3D")
    monkeypatch.delenv("KMA_APIHUB_KEY", raising=False)
    assert build_snapshot.secret_forms() == {"a%2Fb%3D", "a/b="}


@pytest.mark.parametrize(("age_hours", "kept"), [(1, True), (7, False)])
def test_failed_source_keeps_only_a_fresh_previous_file(tmp_path, age_hours, kept) -> None:
    snapshot = build_snapshot.Snapshot(tmp_path)
    old = (snapshot.now - timedelta(hours=age_hours)).isoformat()
    snapshot.previous = {"a.json": old}
    (tmp_path / "a.json").write_text('{"v": 1}', "utf-8")

    snapshot.save("a.json", None, False, "conditions")

    assert (tmp_path / "a.json").exists() is kept
    assert snapshot.files == ({"a.json": old} if kept else {})


def test_usable_payload_is_written(tmp_path) -> None:
    snapshot = build_snapshot.Snapshot(tmp_path)
    snapshot.save("regions/x/tide.json", {"found": True}, True, "conditions")
    assert json.loads((tmp_path / "regions/x/tide.json").read_text("utf-8")) == {"found": True}


def test_slug() -> None:
    assert build_snapshot.slug("Platalea minor") == "platalea-minor"


def test_area_name_uses_the_two_most_local_korean_parts() -> None:
    address = {"county": "강화군", "town": "하점면", "village": "신봉리", "country": "대한민국"}
    assert build_snapshot.area_name(address) == "하점면 신봉리 일대"
    assert build_snapshot.area_name({"city": "강화군"}) == "강화군 일대"
    assert build_snapshot.area_name({"city": "Seoul"}) is None


def test_place_names_replace_ids_and_stay_unique(tmp_path) -> None:
    path = tmp_path / "place-names.json"
    path.write_text(json.dumps({"37.100,126.100": "하점면 신봉리 일대"}), "utf-8")
    names = build_snapshot.PlaceNames(path)
    names.MAX_NEW = 0

    def spot(name: str, lat: float) -> dict:
        return {"kind": "bird", "name": name, "coord": {"lat": lat, "lng": 126.1}}

    spots = [spot("L123", 37.1), spot("Some place", 37.1), spot("동막해변", 37.2), spot("L9", 37.3)]
    names.apply(spots, "인천 강화군")

    assert [s["name"] for s in spots] == [
        "하점면 신봉리 일대",
        "하점면 신봉리 일대 2",
        "동막해변",
        "강화군 관찰 지점",
    ]


def test_identical_requests_are_sent_once_but_failures_are_retried(monkeypatch) -> None:
    monkeypatch.setattr(httpx.Client, "get", httpx.Client.get)
    build_snapshot.reuse_identical_requests()
    sent: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        sent.append(str(request.url))
        return httpx.Response(500 if "bad" in str(request.url) else 200, text="ok")

    for _ in range(2):
        with httpx.Client(transport=httpx.MockTransport(handler)) as client:
            assert client.get("https://x.test/list", params={"page": 1}).text == "ok"
            client.get("https://x.test/list", params={"page": 2})
            client.get("https://x.test/bad")

    assert len([url for url in sent if "page=1" in url]) == 1
    assert len([url for url in sent if "page=2" in url]) == 1
    assert len([url for url in sent if "bad" in url]) == 2


@pytest.mark.parametrize(
    ("age_hours", "force", "reused"),
    [(3, "false", True), (21, "false", False), (3, "true", False)],
)
def test_recent_places_are_reused_unless_forced(
    tmp_path, monkeypatch, age_hours, force, reused
) -> None:
    monkeypatch.setenv("SNAPSHOT_FORCE", force)
    snapshot = build_snapshot.Snapshot(tmp_path)
    snapshot.previous = {
        "a.json": (snapshot.now - timedelta(hours=age_hours)).isoformat()
    }
    (tmp_path / "a.json").write_text('{"v": 1}', "utf-8")
    assert snapshot.reuse("a.json") == ({"v": 1} if reused else None)


def test_contest_key_is_used_for_kto_services_only(monkeypatch) -> None:
    from app.suitability import config

    monkeypatch.delenv("DATA_GO_KR_SERVICE_KEY_DECODED", raising=False)
    monkeypatch.setenv("DATA_GO_KR_SERVICE_KEY", "new%2Fkey")
    monkeypatch.setenv("KTO_SERVICE_KEY", "old%2Fkey")
    assert config.get_trails_config().service_key == "old/key"
    assert config.get_astronomy_config().service_key == "new/key"
    assert config.get_tide_config().service_key == "new/key"
    assert "old/key" in build_snapshot.secret_forms()

    monkeypatch.setenv("KTO_SERVICE_KEY", "")
    assert config.get_trails_config().service_key == "new/key"


@pytest.mark.parametrize(
    ("weather", "moon", "age_hours", "expected"),
    [
        ("live", "live", 1, {"from": "new", "degraded": False}),
        ("live", "unavailable", 1, {"from": "old", "degraded": False}),
        ("live", "unavailable", 7, {"from": "new", "degraded": True}),
        ("live", "unavailable", None, {"from": "new", "degraded": True}),
        ("unavailable", "live", 1, {"from": "old", "degraded": False}),
        ("unavailable", "live", 7, {"from": "old", "degraded": True}),
        ("unavailable", "live", 25, None),
        ("unavailable", "live", None, None),
    ],
)
def test_last_complete_score_stands_in_when_a_source_fails(
    tmp_path, monkeypatch, weather, moon, age_hours, expected
) -> None:
    region = build_snapshot.registry.REGIONS[0]
    name = f"regions/{region.id}/suitability-day.json"
    snapshot = build_snapshot.Snapshot(tmp_path)
    if age_hours is not None:
        written_at = (snapshot.now - timedelta(hours=age_hours)).isoformat()
        snapshot.previous = {name: written_at}
        (tmp_path / name).parent.mkdir(parents=True)
        (tmp_path / name).write_text('{"from": "old", "degraded": false}', "utf-8")
    complete = weather == moon == "live"
    payload = {
        "from": "new",
        "degraded": not complete,
        "layers": [
            {"key": "environment", "status": weather},
            {"key": "astronomy", "status": moon},
        ],
    }
    monkeypatch.setattr(snapshot, "get", lambda path, **params: payload)

    assert snapshot.save_score(region, "day") is complete
    if expected is None:
        assert not (tmp_path / name).exists()
        assert name not in snapshot.files
        return
    saved = json.loads((tmp_path / name).read_text("utf-8"))
    assert {key: saved[key] for key in expected} == expected
    if expected["from"] == "old":  # the age keeps counting from the real score
        assert snapshot.files[name] == written_at


_COURSE = {"crsIdx": "A", "gpxUrl": "https://gpx/a", "start": {"lat": 1, "lng": 2},
           "end": {"lat": 3, "lng": 4}}


@pytest.mark.parametrize(
    ("answer", "courses", "stays"),
    [
        # The route file server was down: the API says "no courses".
        ({"degraded": False, "courses": [], "stays": [{"name": "new"}]}, [_COURSE], "new"),
        # The course API itself was down.
        ({"degraded": True, "courses": []}, [_COURSE], "old"),
        (None, [_COURSE], "old"),
        ({"degraded": False, "courses": [{"crsIdx": "B"}], "stays": []}, [{"crsIdx": "B"}], "old"),
    ],
)
def test_failed_lookups_do_not_remove_courses_or_places(
    tmp_path, monkeypatch, answer, courses, stays
) -> None:
    region = build_snapshot.registry.REGIONS[0]
    name = f"regions/{region.id}/trails.json"
    snapshot = build_snapshot.Snapshot(tmp_path)
    snapshot.save(name, {"courses": [_COURSE], "stays": [{"name": "old"}]}, True, "places")
    snapshot.previous, snapshot.files = snapshot.files, {}
    monkeypatch.setattr(snapshot, "get", lambda path, **params: answer)

    returned = snapshot.get_trails(region)

    saved = json.loads((tmp_path / name).read_text("utf-8"))
    assert saved == returned
    assert saved["courses"] == courses
    assert saved["stays"][0]["name"] == stays
    assert name in snapshot.files


def test_known_routes_do_not_need_the_route_file_server(tmp_path, monkeypatch) -> None:
    region = build_snapshot.registry.REGIONS[0]
    snapshot = build_snapshot.Snapshot(tmp_path)
    snapshot.save(f"regions/{region.id}/trails.json", {"courses": [_COURSE]}, True, "places")

    def down(*args, **kwargs):
        raise httpx.ConnectTimeout("down")

    monkeypatch.setattr(httpx, "get", down)
    monkeypatch.setattr("app.trails.durunubi.fetch_gpx_endpoints", lambda url: None)
    service = build_snapshot.get_trails_service()
    monkeypatch.setattr(service, "fetch_gpx_endpoints", None)

    snapshot.remember_routes()

    assert service.fetch_gpx_endpoints("https://gpx/a") == (_COURSE["start"], _COURSE["end"])
    assert service.fetch_gpx_endpoints("https://gpx/new") is None


_DATA_GO_KR = ("두루누비", "국문 관광정보", "천문연 출몰시각", "기상청 초단기예보")


@pytest.mark.parametrize(
    ("states", "blocked"),
    [
        (["ConnectTimeout"] * 4, True),
        (["ConnectTimeout", "ConnectError", "ConnectTimeout", "ConnectError"], True),
        (["ConnectTimeout"] * 3 + ["ok"], False),
        (["ReadTimeout"] * 4, False),
        (["HTTP 503"] * 4, False),
    ],
)
def test_only_a_machine_without_any_connection_is_blocked(states, blocked) -> None:
    sources = dict(zip(_DATA_GO_KR, states, strict=True))
    sources |= {"GBIF 새 관찰 기록": "ok", "위키백과": "ok"}
    assert build_snapshot.is_blocked(sources) is blocked


@pytest.mark.parametrize("may_retry", ["true", "false"])
def test_blocked_machine_gives_up_early_only_while_it_may_retry(
    tmp_path, monkeypatch, may_retry
) -> None:
    probes = []

    def probe() -> dict:
        probes.append(1)
        return {name: "ConnectTimeout" for name in _DATA_GO_KR}

    monkeypatch.setattr(build_snapshot, "probe_sources", probe)
    monkeypatch.setattr(build_snapshot, "reuse_identical_requests", lambda: None)
    monkeypatch.setattr(build_snapshot.Snapshot, "build", lambda self: None)
    monkeypatch.setattr(build_snapshot, "look_up_star_spots", dict)
    monkeypatch.setattr(build_snapshot.logging, "disable", lambda level: None)
    monkeypatch.setenv("KTO_SERVICE_KEY", "contest")
    monkeypatch.setenv("SNAPSHOT_MAY_RETRY", may_retry)
    monkeypatch.setattr("sys.argv", ["build_snapshot.py", str(tmp_path)])

    code = build_snapshot.main()

    assert len(probes) == 1  # another key does not help a blocked machine
    assert (code == build_snapshot.BLOCKED) is (may_retry == "true")
    assert (tmp_path / "meta.json").exists() is (may_retry == "false")
