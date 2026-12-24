"""Bird records from GBIF (https://www.gbif.org), the open biodiversity index.

GBIF needs no key, and only records licensed CC0 or CC BY 4.0 are requested, so
they may be republished with credit. It is NOT a live feed: the citizen-science
datasets in it are updated in batches. We therefore ask "what has been recorded
here around this time of year", never "what is here now".
"""

from __future__ import annotations

import re
from datetime import date

import httpx

# Wikimedia rejects clients without a descriptive User-Agent.
from app.species.wikipedia import _USER_AGENT

_OCCURRENCE_URL = "https://api.gbif.org/v1/occurrence/search"
_WIKIDATA_URL = "https://query.wikidata.org/sparql"
_AVES_TAXON_KEY = 212
_LICENSES = ["CC0_1_0", "CC_BY_4_0"]
_YEARS_BACK = 5
_PAGE_SIZE = 300
_MAX_PAGES = 6
_BOX_DEG = 0.2  # about 20 km each way

_TOP_SPECIES_N = 5
_MAX_LOCATIONS = 20
_UNNAMED = "이름 없는 관찰 지점"

_COORD_SUFFIX_RE = re.compile(r"\s*\(\s*-?\d+(?:\.\d+)?\s*,\s*-?\d+(?:\.\d+)?\s*\)\s*$")
_ADDR_PREFIX_RE = re.compile(r"^[\d\-]+\s+")


def season_months(today: date) -> list[int]:
    """Last month, this month and next month."""
    return [(today.month + offset - 1) % 12 + 1 for offset in (-1, 0, 1)]


def clean_locality(raw: str | None) -> str:
    """Drop trailing coordinates and house numbers contributors type in."""
    text = _COORD_SUFFIX_RE.sub("", raw or "").strip()
    first = text.split(",")[0].strip()
    return _ADDR_PREFIX_RE.sub("", first).strip() or _UNNAMED


def parse_occurrences(results: list[dict]) -> list[dict]:
    records = []
    for raw in results:
        event_date = str(raw.get("eventDate") or "")[:10]
        if not raw.get("species") or len(event_date) != 10:
            continue
        lat, lng = float(raw["decimalLatitude"]), float(raw["decimalLongitude"])
        records.append(
            {
                "nameKo": raw["species"],
                "nameSci": raw["species"],
                "speciesCode": str(raw["speciesKey"]),
                "count": raw.get("individualCount"),
                "obsDt": event_date,
                "lat": lat,
                "lng": lng,
                "locId": f"{lat:.3f},{lng:.3f}",
                "locName": clean_locality(raw.get("locality")),
            }
        )
    return records


def aggregate_by_location(records: list[dict]) -> list[dict]:
    """Group records into places, most species first."""
    groups: dict[str, list[dict]] = {}
    for record in records:
        groups.setdefault(record["locId"], []).append(record)

    places = []
    for loc_id, group in groups.items():
        latest: dict[str, dict] = {}
        for record in group:
            known = latest.get(record["speciesCode"])
            if known is None or record["obsDt"] > known["obsDt"]:
                latest[record["speciesCode"]] = record
        top = sorted(
            latest.values(), key=lambda r: (r["count"] is None, -(r["count"] or 0))
        )[:_TOP_SPECIES_N]
        places.append(
            {
                "locId": loc_id,
                "locName": group[0]["locName"],
                "lat": group[0]["lat"],
                "lng": group[0]["lng"],
                "speciesCount": len(latest),
                "mostRecentObsDt": max(record["obsDt"] for record in group),
                "topSpecies": [
                    {
                        key: record[key]
                        for key in ("nameKo", "nameSci", "speciesCode", "count", "obsDt")
                    }
                    for record in top
                ],
            }
        )
    places.sort(key=lambda place: (-place["speciesCount"], place["locId"]))
    return places[:_MAX_LOCATIONS]


def fetch_korean_names(sci_names: set[str], client: httpx.Client) -> dict[str, str]:
    """Korean names from Wikidata (CC0). Names it lacks are simply absent."""
    safe = sorted(name for name in sci_names if re.fullmatch(r"[A-Za-z .-]+", name))
    if not safe:
        return {}
    values = " ".join(f'"{name}"' for name in safe)
    query = (
        f"SELECT ?sci ?ko WHERE {{ VALUES ?sci {{ {values} }} "
        '?item wdt:P225 ?sci; rdfs:label ?ko. FILTER(LANG(?ko) = "ko") }'
    )
    try:
        response = client.post(
            _WIKIDATA_URL,
            data={"query": query},
            headers={"Accept": "application/sparql-results+json"},
        )
        response.raise_for_status()
        rows = response.json()["results"]["bindings"]
        return {row["sci"]["value"]: row["ko"]["value"] for row in rows}
    except (httpx.HTTPError, ValueError, KeyError):
        return {}


def fetch_season_records(
    lat: float,
    lng: float,
    client: httpx.Client | None = None,
    today: date | None = None,
) -> list[dict]:
    today = today or date.today()
    params = {
        "taxonKey": _AVES_TAXON_KEY,
        "country": "KR",
        "decimalLatitude": f"{lat - _BOX_DEG},{lat + _BOX_DEG}",
        "decimalLongitude": f"{lng - _BOX_DEG},{lng + _BOX_DEG}",
        "year": f"{today.year - _YEARS_BACK},{today.year}",
        "month": season_months(today),
        "license": _LICENSES,
        "occurrenceStatus": "PRESENT",
        "limit": _PAGE_SIZE,
    }
    owns_client = client is None
    if client is None:
        client = httpx.Client(timeout=30.0, headers={"User-Agent": _USER_AGENT})
    try:
        results: list[dict] = []
        for page in range(_MAX_PAGES):
            response = client.get(
                _OCCURRENCE_URL, params={**params, "offset": page * _PAGE_SIZE}
            )
            response.raise_for_status()
            body = response.json()
            results.extend(body["results"])
            if body["endOfRecords"]:
                break
        records = parse_occurrences(results)
        names = fetch_korean_names({record["nameSci"] for record in records}, client)
        for record in records:
            record["nameKo"] = names.get(record["nameSci"], record["nameSci"])
        return records
    except (httpx.HTTPError, ValueError, KeyError):
        return []
    finally:
        if owns_client:
            client.close()
