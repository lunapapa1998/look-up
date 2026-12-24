from __future__ import annotations

from datetime import date

import httpx
import pytest

from app.observation import gbif


def _occurrence(species="Platalea minor", key=2480803, day="2025-12-03", **extra) -> dict:
    return {
        "species": species,
        "speciesKey": key,
        "eventDate": day,
        "decimalLatitude": 37.59,
        "decimalLongitude": 126.45,
        "individualCount": 12,
        "locality": "강화도--동막해변",
        **extra,
    }


@pytest.mark.parametrize(
    ("day", "months"),
    [(date(2026, 12, 24), [11, 12, 1]), (date(2026, 1, 5), [12, 1, 2])],
)
def test_season_wraps_around_the_year(day, months) -> None:
    assert gbif.season_months(day) == months


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("강화도--동막해변", "강화도--동막해변"),
        ("123-4 초지리, 강화군, KR (37.6, 126.5)", "초지리"),
        (None, "이름 없는 관찰 지점"),
        ("(37.6, 126.5)", "이름 없는 관찰 지점"),
    ],
)
def test_clean_locality(raw, expected) -> None:
    assert gbif.clean_locality(raw) == expected


def test_parse_skips_records_without_species_or_full_date() -> None:
    records = gbif.parse_occurrences(
        [_occurrence(), _occurrence(species=None), _occurrence(day="2025-12")]
    )
    assert [record["obsDt"] for record in records] == ["2025-12-03"]


def test_aggregate_counts_species_and_orders_places() -> None:
    records = gbif.parse_occurrences(
        [
            _occurrence(decimalLatitude=37.1),
            _occurrence(day="2023-12-01", individualCount=99),
            _occurrence(),
            _occurrence(species="Larus crassirostris", key=1, individualCount=None),
        ]
    )
    places = gbif.aggregate_by_location(records)

    assert [place["speciesCount"] for place in places] == [2, 1]
    assert places[0]["mostRecentObsDt"] == "2025-12-03"
    # The latest record represents a species; unknown counts go last.
    assert [s["count"] for s in places[0]["topSpecies"]] == [12, None]


def _client(handler) -> httpx.Client:
    return httpx.Client(transport=httpx.MockTransport(handler))


def test_fetch_requests_open_licenses_and_adds_korean_names() -> None:
    seen: list[httpx.URL] = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "query.wikidata.org":
            row = {"sci": {"value": "Platalea minor"}, "ko": {"value": "저어새"}}
            return httpx.Response(200, json={"results": {"bindings": [row]}})
        seen.append(request.url)
        last = request.url.params["offset"] == "300"
        rows = [_occurrence(species="Rarus avis", key=9)] if last else [_occurrence()]
        return httpx.Response(200, json={"results": rows, "endOfRecords": last})

    records = gbif.fetch_season_records(
        37.6, 126.4, client=_client(handler), today=date(2026, 12, 24)
    )

    assert [record["nameKo"] for record in records] == ["저어새", "Rarus avis"]
    assert seen[0].params.get_list("license") == ["CC0_1_0", "CC_BY_4_0"]
    assert seen[0].params.get_list("month") == ["11", "12", "1"]
    assert seen[0].params["year"] == "2021,2026"


def test_fetch_failure_returns_no_records() -> None:
    assert gbif.fetch_season_records(1, 2, client=_client(lambda r: httpx.Response(500))) == []
