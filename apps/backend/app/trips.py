"""One 1박 2일 (day birds -> night stars) itinerary per region.

Pure assembly of data the snapshot already holds: GBIF bird places, TourAPI
food/stays/attractions, 두루누비 courses and the light-pollution grid. Nothing is
for sale, so there is no price and no invented benefit.
"""

from __future__ import annotations

from collections.abc import Callable

from app.regions.registry import Region, _haversine_km
from app.species.conservation import lookup_conservation
from app.suitability.providers.tide_stations import station_in_range

_MAX_FROM_CENTER_KM = 15.0
_MAX_COURSE_KM = 25.0
_LEVELS = {1: "쉬움", 2: "보통", 3: "어려움"}


def _has_hangul(text: str) -> bool:
    return any("가" <= char <= "힣" for char in text)


def _and(word: str) -> str:
    """'흑두루미와', '물닭과': the particle depends on the final consonant."""
    return word + ("과" if (ord(word[-1]) - ord("가")) % 28 else "와")


def _headline_bird(species: list[dict]) -> str | None:
    named = [bird for bird in species if _has_hangul(bird["nameKo"])]
    protected = [b for b in named if lookup_conservation(b["nameSci"], b["nameKo"])]
    best = (protected or named or [None])[0]
    return best and best["nameKo"]


def _stop(day: int, time: str, kind: str, title: str, text: str, coord: dict, image=None) -> dict:
    return {
        "day": day, "time": time, "kind": kind, "title": title, "description": text,
        "lat": coord["lat"], "lng": coord["lng"], "imageUrl": image,
    }


def _place_stop(day: int, time: str, kind: str, place: dict) -> dict:
    return _stop(day, time, kind, place["name"], place["addr"], place, place.get("imageUrl"))


def _nearby_course(region: Region, courses: list[dict]) -> dict | None:
    """Closest course that can simply be walked; "(예약노선)" needs a booking."""
    def km(course: dict) -> float:
        start = course["start"]
        return _haversine_km(region.center_lat, region.center_lng, start["lat"], start["lng"])

    walkable = [c for c in courses if "예약" not in c["name"] and km(c) <= _MAX_COURSE_KM]
    return min(walkable, key=km, default=None)


def _night_stop(region: Region, spots: list[dict], birds: list[dict], course: dict | None,
                sqm_at: Callable[[float, float], float]) -> dict:
    star = next((spot for spot in spots if spot["kind"] == "star"), None)
    if star:
        name, coord, sqm = star["name"], star["coord"], star["nightSky"]["sqmValue"]
    else:
        # No observatory here: the darkest of the places we already visit.
        options = [(spot["name"], spot["coord"]) for spot in birds]
        if course:
            options.append((f"{course['name']} 종점", course["end"]))
        name, coord = max(options, key=lambda o: sqm_at(o[1]["lat"], o[1]["lng"]))
        sqm = sqm_at(coord["lat"], coord["lng"])
    return _stop(
        1, "20:30", "star", name,
        f"밤하늘 밝기 SQM {sqm:.1f} (추정치). 달이 어두운 날일수록 별이 잘 보여요.", coord,
    )


def build_trip(region: Region, trails: dict, observation_map: dict,
               sqm_at: Callable[[float, float], float]) -> dict | None:
    spots = observation_map["spots"]
    birds = [
        spot for spot in spots
        if spot["kind"] == "bird"
        and _haversine_km(region.center_lat, region.center_lng,
                          spot["coord"]["lat"], spot["coord"]["lng"]) <= _MAX_FROM_CENTER_KM
    ]
    if not birds:
        return None
    course = _nearby_course(region, trails["courses"])
    coastal = station_in_range(region.center_lat, region.center_lng) is not None

    bird_spot = max(birds, key=lambda spot: spot["birds"]["speciesCount"])
    species = bird_spot["birds"]["topSpecies"]
    names = [bird["nameKo"] for bird in species if _has_hangul(bird["nameKo"])][:3]
    text = f"최근 5년간 이맘때 {bird_spot['birds']['speciesCount']}종이 기록된 곳이에요."
    if names:
        text += f" 많이 기록된 새: {', '.join(names)}."
    if coastal:
        text += " 만조 두 시간 전쯤 새가 물가로 모여요."
    stops = [_stop(1, "14:00", "bird", bird_spot["name"], text, bird_spot["coord"])]

    if trails.get("heritageEats"):
        stops.append(_place_stop(1, "18:00", "food", trails["heritageEats"][0]))
    stops.append(_night_stop(region, spots, birds, course, sqm_at))
    if trails.get("stays"):
        stops.append(_place_stop(1, "22:00", "stay", trails["stays"][0]))
    attractions = list(trails.get("attractions") or [])
    if course:
        hours, minutes = divmod(course["durationMin"], 60)
        duration = f"{hours}시간" + (f" {minutes}분" if minutes else "")
        level = _LEVELS.get(course["level"])
        stops.append(_stop(
            2, "09:00", "trail", course["name"],
            f"{course['distanceKm']:g}km · 약 {duration}" + (f" · 난이도 {level}" if level else "")
            + ". 일부 구간만 걸어도 좋아요.", course["start"],
        ))
    for time, place in zip(("11:30",) if course else ("09:30", "11:30"), attractions):
        stops.append(_place_stop(2, time, "attraction", place))

    short_name = region.label.split()[-1][:-1]
    bird = _headline_bird(species)
    return {
        "regionId": region.id,
        "region": region.label,
        "category": "coast" if coastal else "inland",
        "title": f"{short_name} {_and(bird)} 별밤" if bird else f"{short_name} 새와 별밤",
        "imageUrl": next((stop["imageUrl"] for stop in reversed(stops) if stop["imageUrl"]), None),
        "stops": stops,
    }
