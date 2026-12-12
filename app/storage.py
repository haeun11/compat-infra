"""Redis 캐시와 MariaDB 조회 기록. 둘 중 하나가 멈춰도 API는 계속 응답한다."""

import json
import logging
import queue
import threading
import time

import pymysql
import redis
from redis.backoff import NoBackoff
from redis.retry import Retry

log = logging.getLogger("uvicorn.error")

COOLDOWN = 5  # 장애를 만나면 이 시간(초) 동안 다시 시도하지 않는다
FLUSH_EVERY = 0.5  # 기록을 이 시간(초) 동안 모아 한 번에 저장한다. 요청마다 저장하면 db CPU가 먼저 포화된다


class Cache:
    def __init__(self, host: str, port: int, password: str | None, ttl: int):
        self.ttl = ttl
        self.down_until = 0.0
        self.client = redis.Redis(
            host=host,
            port=port,
            password=password,
            decode_responses=True,
            socket_connect_timeout=0.3,
            socket_timeout=0.3,
            retry=Retry(NoBackoff(), 0),
        )

    def _call(self, func, *args, **kwargs):
        if time.monotonic() < self.down_until:
            return None
        try:
            return func(*args, **kwargs)
        except redis.RedisError as e:
            self.down_until = time.monotonic() + COOLDOWN
            log.warning("redis 오류, %d초 동안 캐시 없이 응답: %s", COOLDOWN, e)
            return None

    def get(self, key: str) -> dict | None:
        raw = self._call(self.client.get, key)
        return json.loads(raw) if raw else None

    def set(self, key: str, value: dict) -> None:
        self._call(self.client.set, key, json.dumps(value, ensure_ascii=False), ex=self.ttl)

    def ok(self) -> bool:
        return bool(self._call(self.client.ping))


class HistoryWriter:
    """조회 기록을 줄(queue)에 쌓아 두고 스레드 하나가 모아서 DB에 넣는다.

    응답이 DB를 기다리지 않는 대신, 프로세스가 강제 종료되면 아직 못 넣은 기록은 사라진다.
    """

    INSERT = (
        "INSERT INTO compat_history (created_at, pair_key, score, cache_hit, server)"
        " VALUES (%s, %s, %s, %s, %s)"
    )

    def __init__(self, maxsize: int = 10000, batch: int = 200, **db):
        self.db = db
        self.batch = batch
        self.queue: queue.Queue = queue.Queue(maxsize)
        self.connected = False
        self.dropped = 0
        self.stopping = threading.Event()
        self.thread = threading.Thread(target=self._run, daemon=True)

    def start(self) -> None:
        self.thread.start()

    def stop(self) -> None:
        self.stopping.set()
        self.thread.join(timeout=8)

    def add(self, row: tuple) -> None:
        try:
            self.queue.put_nowait(row)
        except queue.Full:
            self.dropped += 1
            if self.dropped % 1000 == 1:
                log.error("기록 대기열이 가득 차서 버린 기록: %d건", self.dropped)

    def _take(self) -> list[tuple]:
        try:
            rows = [self.queue.get(timeout=0.5)]
        except queue.Empty:
            return []
        deadline = time.monotonic() + FLUSH_EVERY
        while len(rows) < self.batch:
            try:
                rows.append(self.queue.get(timeout=max(0, deadline - time.monotonic())))
            except queue.Empty:
                break
        return rows

    def _run(self) -> None:
        conn = None
        rows: list[tuple] = []
        while True:
            try:
                if conn is None:
                    conn = pymysql.connect(
                        **self.db,
                        charset="utf8mb4",
                        connect_timeout=2,
                        read_timeout=5,
                        write_timeout=5,
                    )
                    self.connected = True
                rows = rows or self._take()
                if rows:
                    with conn.cursor() as cur:
                        cur.executemany(self.INSERT, rows)
                    conn.commit()
                    rows = []
                elif self.stopping.is_set():
                    conn.close()
                    return
                else:
                    conn.ping(reconnect=False)
            except (pymysql.MySQLError, OSError) as e:
                # 못 넣은 rows는 그대로 들고 있다가 다시 연결되면 넣는다
                self.connected = False
                log.warning("DB 오류, %d초 뒤 다시 시도: %s", COOLDOWN, e)
                if conn is not None:
                    try:
                        conn.close()
                    except (pymysql.MySQLError, OSError):
                        pass
                    conn = None
                if self.stopping.wait(COOLDOWN):
                    return
