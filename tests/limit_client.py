"""클라우드 안(monitor)에서 LB로 직접 보내는 한계 시험. 표준 라이브러리만 쓴다.

PC에서 k6로 보내면 가상 라우터가 연결을 매번 끊어 PC의 포트가 바닥나고, 약 800 RPS에서 막힌다.
서버의 한계를 보려면 그 구간을 건너뛰어야 한다. 걸린 시간은 '보냈어야 할 시각'부터 잰다.
실행: python3 - <rate,rate,...> <초>  (scripts/limittest.sh가 부른다)
"""
import asyncio
import json
import random
import sys
import time
from datetime import date, timedelta

LBS = ["192.168.0.20", "192.168.0.21"]
CONNS = 200
rates = [int(x) for x in sys.argv[1].split(",")]
sec = int(sys.argv[2])


def person(n):
    d = date(1985, 1, 1) + timedelta(days=(n * 2654435761) % 7300)
    return {"birth_date": d.isoformat(), "birth_time": f"{n * 7 % 24:02d}:30"}


def request(v, i, j):
    body = json.dumps({"person_a": person(v * 30 + i), "person_b": person(v * 30 + 15 + j)}).encode()
    return (b"POST /api/compat HTTP/1.1\r\nHost: lb\r\nContent-Type: application/json\r\nContent-Length: "
            + str(len(body)).encode() + b"\r\n\r\n" + body)


REQS = [request(v, i, j) for v in range(30) for i in range(15) for j in range(15)]


async def worker(k, rate, t0, counter, lat, errs):
    r = w = None
    while (n := next(counter)) < rate * sec:
        due = t0 + n / rate
        delay = due - time.perf_counter()
        if delay > 0:
            await asyncio.sleep(delay)
        try:
            if w is None:
                r, w = await asyncio.open_connection(LBS[k % 2], 80)
            w.write(random.choice(REQS))
            head = await asyncio.wait_for(r.readuntil(b"\r\n\r\n"), 10)
            low = head.lower()
            size = int(low.split(b"content-length: ")[1].split(b"\r\n")[0])
            await r.readexactly(size)
            if b" 200 " not in head[:15]:
                errs.append(head[9:12])
            lat.append(time.perf_counter() - due)
            if b"connection: close" in low:
                w.close()
                w = None
        except Exception as e:
            errs.append(type(e).__name__)
            w = None
    if w:
        w.close()


async def main():
    print("| 목표 RPS | 처리 RPS | 중앙값 ms | p95 ms | p99 ms | 에러율 | 시작 epoch |\n|---|---|---|---|---|---|---|")
    for rate in rates:
        lat, errs = [], []
        start, t0 = int(time.time()), time.perf_counter() + 0.2
        counter = iter(range(10**9))
        await asyncio.gather(*(worker(k, rate, t0, counter, lat, errs) for k in range(CONNS)))
        took = time.perf_counter() - t0
        lat.sort()
        p = lambda q: lat[int(len(lat) * q)] * 1000 if lat else 0
        print(f"| {rate} | {len(lat) / took:.0f} | {p(.5):.0f} | {p(.95):.0f} | {p(.99):.0f} | {len(errs) / (rate * sec) * 100:.2f}% | {start} |", flush=True)
        await asyncio.sleep(5)


asyncio.run(main())
