from __future__ import annotations

import importlib.util
import json
from datetime import timedelta
from pathlib import Path

import pytest

_PATH = Path(__file__).resolve().parents[1] / "scripts" / "build_snapshot.py"
_spec = importlib.util.spec_from_file_location("build_snapshot", _PATH)
build_snapshot = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(build_snapshot)


def test_secret_forms_cover_encoded_and_decoded_key(monkeypatch) -> None:
    monkeypatch.setenv("DATA_GO_KR_SERVICE_KEY", "a%2Fb%3D")
    monkeypatch.delenv("KMA_APIHUB_KEY", raising=False)
    monkeypatch.delenv("EBIRD_API_TOKEN", raising=False)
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
