from __future__ import annotations

import math
from dataclasses import dataclass, field

_EARTH_RADIUS_KM = 6371.0


def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    d_phi = math.radians(lat2 - lat1)
    d_lambda = math.radians(lng2 - lng1)
    a = math.sin(d_phi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2) ** 2
    return 2 * _EARTH_RADIUS_KM * math.asin(math.sqrt(a))


@dataclass(frozen=True)
class Region:
    id: str
    label: str
    center_lat: float
    center_lng: float
    trail_tokens: list[str] = field(default_factory=list)
    star_spot: dict | None = None


# Star spot names and coordinates follow TourAPI; build_snapshot.py writes the
# current TourAPI values to meta.json ("starSpots") for comparison.
REGIONS: list[Region] = [
    Region(
        id="ganghwa",
        label="인천 강화군",
        center_lat=37.7469,
        center_lng=126.4878,
        trail_tokens=["강화"],
        star_spot={
            "id": "star:ganghwa-astro",
            "name": "강화천문과학관",
            "lat": 37.7734,
            "lng": 126.3909,
        },
    ),
    Region(
        id="pyeongchang",
        label="강원 평창군",
        center_lat=37.3705,
        center_lng=128.3900,
        trail_tokens=["평창", "정선"],
        star_spot={
            "id": "star:pyeongchang-astro",
            "name": "청옥산 육백마지기",
            "lat": 37.4068,
            "lng": 128.5116,
        },
    ),
    Region(
        id="seosan",
        label="충남 서산시",
        # 천수만 간월호: the wintering ground, not the city hall.
        center_lat=36.64,
        center_lng=126.40,
        trail_tokens=["서산"],
        star_spot={
            "id": "star:seosan-ryubangtaek",
            "name": "류방택천문기상과학관",
            "lat": 36.7274,
            "lng": 126.4132,
        },
    ),
    Region(
        id="suncheon",
        label="전남 순천시",
        # 순천만습지: where people actually watch birds, not the city hall.
        center_lat=34.8858,
        center_lng=127.5092,
        trail_tokens=["순천"],
        star_spot=None,
    ),
    Region(
        id="yeongyang",
        label="경북 영양군",
        center_lat=36.6666,
        center_lng=129.1124,
        trail_tokens=["영양"],
        star_spot={
            "id": "star:yeongyang-astro",
            "name": "영양 반딧불이생태공원(국제밤하늘공원)",
            "lat": 36.8307,
            "lng": 129.2702,
        },
    ),
    Region(
        id="muju",
        label="전북 무주군",
        center_lat=36.0069,
        center_lng=127.6608,
        trail_tokens=["무주"],
        star_spot={
            "id": "star:muju-astro",
            "name": "무주 반디랜드",
            "lat": 36.0122,
            "lng": 127.7615,
        },
    ),
    Region(
        id="changnyeong",
        label="경남 창녕군",
        center_lat=35.5447,
        center_lng=128.4923,
        trail_tokens=["창녕"],
        star_spot=None,
    ),
    Region(
        id="inje",
        label="강원 인제군",
        center_lat=38.0695,
        center_lng=128.1707,
        trail_tokens=["인제"],
    ),
    Region(
        id="yeongwol",
        label="강원 영월군",
        center_lat=37.1837,
        center_lng=128.4617,
        trail_tokens=["영월"],
        star_spot={
            "id": "star:yeongwol-byeolmaro",
            "name": "별마로천문대",
            "lat": 37.1984,
            "lng": 128.4868,
        },
    ),
    Region(
        id="cheorwon",
        label="강원 철원군",
        # 철원평야: cranes winter in the fields around 동송읍.
        center_lat=38.2300,
        center_lng=127.2200,
        trail_tokens=["철원"],
    ),
    Region(
        id="sinan",
        label="전남 신안군",
        # 압해도 갯벌
        center_lat=34.8700,
        center_lng=126.3100,
        trail_tokens=["신안"],
    ),
    Region(
        id="jeju",
        label="제주 제주시",
        # 하도리 철새도래지
        center_lat=33.5100,
        center_lng=126.8800,
        trail_tokens=["제주"],
        star_spot={
            "id": "star:jeju-starlight",
            "name": "제주별빛누리공원",
            "lat": 33.4446,
            "lng": 126.5492,
        },
    ),
]


def sort_by_distance(lat: float, lng: float) -> list[tuple[Region, float]]:
    pairs = [
        (region, _haversine_km(lat, lng, region.center_lat, region.center_lng))
        for region in REGIONS
    ]
    pairs.sort(key=lambda pair: pair[1])
    return pairs


def nearest(lat: float, lng: float) -> Region:
    return min(REGIONS, key=lambda region: _haversine_km(lat, lng, region.center_lat, region.center_lng))


def get(region_id: str) -> Region | None:
    for region in REGIONS:
        if region.id == region_id:
            return region
    return None
