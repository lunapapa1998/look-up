from __future__ import annotations

import time

import httpx

from app.suitability.config import get_trails_config


# TourAPI contentTypeId
ATTRACTION = 12
STAY = 32
FOOD = 39

# The gateway drops requests that arrive too close together.
_ATTEMPTS = 3
_RETRY_SECONDS = 0.5


def _to_int_via_float(value: object, default: int = 0) -> int:
    try:
        return int(float(value))  # type: ignore[arg-type]
    except (TypeError, ValueError):
        return default


def _image_url(raw: dict) -> str | None:
    """Photo that may be cropped: Type1 asks only for credit, Type3 also
    forbids changes."""
    if raw.get("cpyrhtDivCd") != "Type1":
        return None
    return (raw.get("firstimage") or "").replace("http://", "https://", 1) or None


def parse_food_list(payload: dict, top_n: int = 3) -> list[dict]:
    # TourAPI answers "items": "" when nothing matches.
    item = (payload["response"]["body"]["items"] or {}).get("item")
    if not item:
        return []
    items = [item] if isinstance(item, dict) else item

    foods = [
        {
            "name": raw["title"],
            "addr": raw.get("addr1") or "",
            "distanceM": _to_int_via_float(raw.get("dist")),
            "lat": float(raw["mapy"]),
            "lng": float(raw["mapx"]),
            "contentId": raw["contentid"],
            "imageUrl": _image_url(raw),
        }
        for raw in items
        if raw.get("title") and raw.get("mapx") and raw.get("mapy")
    ]
    foods.sort(key=lambda food: food["distanceM"])
    return foods[:top_n]


def fetch_nearby_places(
    lat: float,
    lng: float,
    client: httpx.Client | None = None,
    radius: int = 5000,
    rows: int = 10,
    top_n: int = 3,
    content_type: int = FOOD,
) -> list[dict]:
    """Nearest TourAPI places of one [content_type], closest first."""
    config = get_trails_config()
    if not config.tourapi_base_url or not config.service_key:
        return []

    owns_client = client is None
    if client is None:
        client = httpx.Client(timeout=10.0)
    try:
        for attempt in range(_ATTEMPTS):
            try:
                response = client.get(
                    f"{config.tourapi_base_url}/locationBasedList2",
                    params={
                        "serviceKey": config.service_key,
                        "MobileOS": "ETC",
                        "MobileApp": "lookup",
                        "_type": "json",
                        "numOfRows": rows,
                        "pageNo": 1,
                        "mapX": lng,
                        "mapY": lat,
                        "radius": radius,
                        "contentTypeId": content_type,
                        "arrange": "E",
                    },
                )
                response.raise_for_status()
                return parse_food_list(response.json(), top_n=top_n)
            except Exception:
                if attempt + 1 < _ATTEMPTS:
                    time.sleep(_RETRY_SECONDS)
        return []
    finally:
        if owns_client:
            client.close()


fetch_nearby_food = fetch_nearby_places


def fetch_nearby_attractions(lat: float, lng: float) -> list[dict]:
    return fetch_nearby_places(lat, lng, radius=10000, content_type=ATTRACTION)


def fetch_nearby_stays(lat: float, lng: float) -> list[dict]:
    return fetch_nearby_places(lat, lng, radius=10000, content_type=STAY)
