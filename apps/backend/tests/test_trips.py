from __future__ import annotations

from app.regions import registry
from app.trips import build_trip


def _place(name: str, image: str | None = None) -> dict:
    return {
        "name": name, "addr": f"{name} 주소", "distanceM": 10, "lat": 34.9, "lng": 127.5,
        "contentId": name, "imageUrl": image,
    }


def _bird(name: str, lat: float, lng: float, count: int, species=("흑두루미", "Grus monacha")) -> dict:
    top = {"nameKo": species[0], "nameSci": species[1], "speciesCode": "1", "count": 5, "obsDt": "2025-12-01"}
    return {
        "kind": "bird", "name": name, "coord": {"lat": lat, "lng": lng},
        "birds": {"speciesCount": count, "topSpecies": [top]}, "nightSky": None,
    }


_PLACES = {
    "heritageEats": [_place("밥집")],
    "stays": [_place("한옥")],
    "attractions": [_place("순천만습지", "https://img.test/a.jpg"), _place("낙안읍성")],
}


def _course() -> dict:
    return {
        "name": "남파랑길 61코스", "distanceKm": 13.8, "durationMin": 270, "level": 1,
        "start": {"lat": 34.85, "lng": 127.45}, "end": {"lat": 34.80, "lng": 127.40},
    }


def test_coastal_trip_follows_day_night_order() -> None:
    region = registry.get("suncheon")
    spots = [_bird("가까운 갯벌", 34.89, 127.51, 40), _bird("먼 산", 35.3, 127.9, 99)]
    trip = build_trip(region, {"courses": [_course()], **_PLACES}, {"spots": spots}, lambda lat, lng: 21 - lat / 100)

    assert trip["title"] == "순천 흑두루미와 별밤"
    assert trip["category"] == "coast"
    assert trip["imageUrl"] == "https://img.test/a.jpg"
    assert [(s["day"], s["kind"], s["title"]) for s in trip["stops"]] == [
        (1, "bird", "가까운 갯벌"),
        (1, "food", "밥집"),
        (1, "star", "남파랑길 61코스 종점"),  # darkest place, no observatory
        (1, "stay", "한옥"),
        (2, "trail", "남파랑길 61코스"),
        (2, "attraction", "순천만습지"),
    ]
    assert "13.8km · 약 4시간 30분 · 난이도 쉬움" in trip["stops"][4]["description"]


def test_inland_trip_without_course_uses_star_spot_and_two_attractions() -> None:
    region = registry.get("muju")
    star = {
        "kind": "star", "name": "무주 반디랜드", "coord": {"lat": 36.0, "lng": 127.7},
        "nightSky": {"sqmValue": 21.2},
    }
    spots = [_bird("남대천", 36.0, 127.66, 12, ("물닭", "Fulica atra")), star]
    trip = build_trip(region, {"courses": [], **_PLACES}, {"spots": spots}, lambda lat, lng: 0)

    assert trip["title"] == "무주 물닭과 별밤"
    assert trip["category"] == "inland"
    assert [s["title"] for s in trip["stops"] if s["kind"] == "star"] == ["무주 반디랜드"]
    assert [s["title"] for s in trip["stops"] if s["day"] == 2] == ["순천만습지", "낙안읍성"]
    assert "만조" not in trip["stops"][0]["description"]


def test_far_or_reservation_only_courses_are_not_used() -> None:
    region = registry.get("suncheon")
    far = {**_course(), "name": "먼 코스", "start": {"lat": 35.5, "lng": 127.5}}
    booking = {**_course(), "name": "DMZ 평화의 길 (예약노선)"}
    trails = {"courses": [far, booking], **_PLACES}
    spots = [_bird("갯벌", 34.89, 127.51, 40)]

    trip = build_trip(region, trails, {"spots": spots}, lambda lat, lng: 20)

    assert [s["kind"] for s in trip["stops"] if s["day"] == 2] == ["attraction", "attraction"]


def test_no_trip_without_a_bird_place_nearby() -> None:
    region = registry.get("muju")
    assert build_trip(region, {"courses": [], **_PLACES}, {"spots": []}, lambda lat, lng: 0) is None
