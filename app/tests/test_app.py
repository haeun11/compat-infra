"""Redis·DB 없이 도는 테스트. 실행: app 폴더에서 python -m pytest"""

from datetime import date, time
from itertools import product

import pytest
from fastapi.testclient import TestClient

import main
import saju

BODY = {
    "person_a": {"birth_date": "1998-03-15", "birth_time": "14:30"},
    "person_b": {"birth_date": "1996-11-02"},
}


@pytest.fixture
def client(monkeypatch):
    store, rows = {}, []
    monkeypatch.setattr(main.cache, "get", store.get)
    monkeypatch.setattr(main.cache, "set", store.__setitem__)
    monkeypatch.setattr(main.history, "add", rows.append)
    c = TestClient(main.app)  # with 없이 쓰면 DB 스레드가 시작되지 않는다
    c.rows = rows
    return c


def names(*args):
    return saju.describe(saju.pillars(*args))["pillars"]


def test_known_pillars():
    assert names(date(2000, 1, 1)) == {"year": "기묘", "day": "무오"}
    assert names(date(1984, 2, 4))["year"] == "갑자"
    assert names(date(1984, 2, 3))["year"] == "계해"
    # 갑자일의 자시는 갑자시, 오시는 경오시
    assert names(date(2000, 1, 7), time(0, 30)) == {"year": "기묘", "day": "갑자", "hour": "갑자"}
    assert names(date(2000, 1, 7), time(12, 0))["hour"] == "경오"


def test_score_range_and_symmetry():
    days = [date.fromordinal(date(1990, 1, 1).toordinal() + i * 37) for i in range(70)]
    people = [saju.pillars(d) for d in days]
    for a, b in product(people, people):
        score = saju.compatibility(a, b)["score"]
        assert 0 <= score <= 100
        assert score == saju.compatibility(b, a)["score"]


def test_second_call_is_cached_even_if_swapped(client):
    first = client.post("/api/compat", json=BODY).json()
    swapped = {"person_a": BODY["person_b"], "person_b": BODY["person_a"]}
    second = client.post("/api/compat", json=swapped).json()
    assert (first["cached"], second["cached"]) == (False, True)
    assert first["score"] == second["score"]
    assert first["person_a"] == second["person_b"]
    assert [r[3] for r in client.rows] == [False, True]


@pytest.mark.parametrize("bad", ["2999-01-01", "1800-01-01", "1998-02-30", "abc"])
def test_bad_date_is_rejected(client, bad):
    r = client.post("/api/compat", json={**BODY, "person_a": {"birth_date": bad}})
    assert r.status_code == 422
    assert client.rows == []
