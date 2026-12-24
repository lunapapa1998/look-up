"""기상청 단기예보 (data.go.kr) path of the weather provider."""

from __future__ import annotations

import httpx
import pytest

from app.suitability.config import WeatherConfig
from app.suitability.providers import weather
from app.suitability.providers.weather import (
    WeatherProvider,
    latlng_to_grid,
    parse_ultra_short_forecast,
)

KEY = "secret/key+value=="


def _payload(code: str = "00") -> dict:
    hours = {
        "1500": {"SKY": "1", "REH": "40", "WSD": "2.0", "VEC": "90", "PTY": "0", "T1H": "3"},
        "1600": {"SKY": "4", "REH": "90", "WSD": "9.0", "VEC": "180", "PTY": "1", "T1H": "2"},
    }
    items = [
        {"category": c, "fcstDate": "20261224", "fcstTime": hour, "fcstValue": v}
        for hour, values in reversed(hours.items())
        for c, v in values.items()
    ]
    return {"response": {"header": {"resultCode": code}, "body": {"items": {"item": items}}}}


@pytest.mark.parametrize(
    ("lat", "lng", "cell"),
    [
        (37.5665, 126.9780, (60, 127)),  # 서울
        (35.1796, 129.0756, (98, 76)),  # 부산
        (33.4996, 126.5312, (53, 38)),  # 제주
    ],
)
def test_latlng_to_grid_matches_published_cells(lat, lng, cell) -> None:
    assert latlng_to_grid(lat, lng) == cell


def test_parse_uses_the_first_forecast_hour() -> None:
    values = parse_ultra_short_forecast(_payload())
    assert values["SKY"] == "1"
    assert values["PTY"] == "0"


def test_parse_rejects_error_result_code() -> None:
    with pytest.raises(ValueError):
        parse_ultra_short_forecast(_payload(code="03"))


def _provider(monkeypatch, handler) -> WeatherProvider:
    monkeypatch.setattr(
        weather,
        "get_weather_config",
        lambda: WeatherConfig("data_go_kr", "", "", "https://example.invalid", KEY),
    )
    monkeypatch.setattr(weather, "_RETRY_BASE_DELAY_SECONDS", 0)
    return WeatherProvider(client=httpx.Client(transport=httpx.MockTransport(handler)))


def test_fetch_scores_live_forecast(monkeypatch) -> None:
    seen: dict = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen.update(request.url.params)
        return httpx.Response(200, json=_payload())

    reading = _provider(monkeypatch, handler).fetch(37.5665, 126.9780, "day")

    assert reading.status == "live"
    assert {"kind": "sky", "label": "하늘상태", "value": "맑음"} in reading.telemetry
    assert (seen["nx"], seen["ny"], seen["serviceKey"]) == ("60", "127", KEY)
    assert seen["base_time"].endswith("30")


def test_fetch_failure_never_exposes_the_key(monkeypatch) -> None:
    provider = _provider(monkeypatch, lambda request: httpx.Response(500))
    reading = provider.fetch(37.5665, 126.9780, "day")

    assert reading.status == "unavailable"
    assert "secret" not in str(reading.evidence)
