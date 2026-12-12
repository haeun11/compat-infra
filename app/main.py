"""사주 궁합 API. 설정은 모두 환경변수로 받는다 (.env.example 참고)."""

import hashlib
import os
import socket
from contextlib import asynccontextmanager
from datetime import date, datetime, time, timezone

from fastapi import FastAPI
from pydantic import BaseModel, Field, field_validator

import saju
from storage import Cache, HistoryWriter

SERVER = os.getenv("SERVER_NAME") or socket.gethostname()

cache = Cache(
    host=os.getenv("REDIS_HOST", "127.0.0.1"),
    port=int(os.getenv("REDIS_PORT", "6379")),
    password=os.getenv("REDIS_PASSWORD") or None,
    ttl=int(os.getenv("CACHE_TTL", "3600")),
)
history = HistoryWriter(
    host=os.getenv("DB_HOST", "127.0.0.1"),
    port=int(os.getenv("DB_PORT", "3306")),
    user=os.getenv("DB_USER", "compat"),
    password=os.getenv("DB_PASSWORD", ""),
    database=os.getenv("DB_NAME", "compat"),
)


@asynccontextmanager
async def lifespan(_: FastAPI):
    history.start()
    yield
    history.stop()


app = FastAPI(title="사주 궁합 API", lifespan=lifespan)


class Person(BaseModel):
    birth_date: date = Field(examples=["1998-03-15"])
    birth_time: time | None = Field(default=None, description="모르면 생략", examples=["14:30"])

    @field_validator("birth_date")
    @classmethod
    def check_range(cls, v: date) -> date:
        if not date(1900, 1, 1) <= v <= date.today():
            raise ValueError("1900-01-01부터 오늘까지의 날짜만 가능합니다")
        return v


class CompatRequest(BaseModel):
    person_a: Person
    person_b: Person


def pair_key(a: dict, b: dict) -> str:
    """같은 간지 조합이면 순서와 상관없이 같은 키."""
    text = "|".join(sorted(str(sorted(p.items())) for p in (a, b)))
    return hashlib.sha256(text.encode()).hexdigest()[:32]


@app.get("/health")
def health():
    """웹 서버 자신이 살아 있으면 항상 200. redis·db 상태는 참고용이다."""
    return {"status": "ok", "server": SERVER, "redis": cache.ok(), "db": history.connected}


@app.post("/api/compat")
def compat(req: CompatRequest):
    a = saju.pillars(req.person_a.birth_date, req.person_a.birth_time)
    b = saju.pillars(req.person_b.birth_date, req.person_b.birth_time)
    key = pair_key(a, b)

    result = cache.get(f"compat:{key}")
    hit = result is not None
    if result is None:
        result = saju.compatibility(a, b)
        cache.set(f"compat:{key}", result)

    now = datetime.now(timezone.utc).replace(tzinfo=None)
    history.add((now, key, result["score"], hit, SERVER))
    return {
        **result,
        "person_a": saju.describe(a),
        "person_b": saju.describe(b),
        "cached": hit,
        "server": SERVER,
    }
