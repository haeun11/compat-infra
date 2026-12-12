// 단계 부하 테스트. 단계마다 1초에 보내는 요청 수(RPS)를 고정하고 p95·에러율·캐시 적중률을 잰다.
// 실행: bash scripts/loadtest.sh <결과 이름>   (VPN 연결 필요)
// 사람 구성은 SPEC 3절과 같다: 업장 30곳, 업장마다 15명 x 15명이 서로의 궁합을 조회한다.
import http from 'k6/http';
import { check } from 'k6';
import { Rate, Counter } from 'k6/metrics';

const RATES = (__ENV.RATES || '50,100,200,400,600').split(',').map(Number);
const SEC = Number(__ENV.STAGE_SEC || 60);
const GAP = 5;
const cacheHit = new Rate('cache_hit');
const done = new Counter('done');

const scenarios = {};
const thresholds = {};
RATES.forEach((rate, i) => {
  const name = `rps_${rate}`;
  scenarios[name] = {
    executor: 'constant-arrival-rate', rate, timeUnit: '1s', duration: `${SEC}s`,
    startTime: `${i * (SEC + GAP)}s`, preAllocatedVUs: Math.min(rate, 300), maxVUs: 1000, gracefulStop: '5s',
  };
  // 기준을 걸어야 단계별 값이 결과에 남는다. 목표 부하(100 이하)만 SLO로 판정하고 나머지는 한계를 찾는 용도다.
  const slo = rate <= 100;
  thresholds[`http_req_duration{scenario:${name}}`] = [slo ? 'p(95)<300' : 'p(95)>=0'];
  thresholds[`http_req_failed{scenario:${name}}`] = [slo ? 'rate<0.01' : 'rate>=0'];
  thresholds[`cache_hit{scenario:${name}}`] = ['rate>=0'];
  thresholds[`done{scenario:${name}}`] = ['count>=0'];
  thresholds[`dropped_iterations{scenario:${name}}`] = ['count>=0'];
});
export const options = { scenarios, thresholds, summaryTrendStats: ['med', 'p(95)', 'p(99)', 'max'] };

// 같은 번호의 사람은 항상 같은 생년월일이 나온다 (실제 개인정보가 아닌 만든 값)
function person(n) {
  const d = new Date(Date.UTC(1985, 0, 1) + ((n * 2654435761) % 7300) * 86400000);
  return { birth_date: d.toISOString().slice(0, 10), birth_time: `${String((n * 7) % 24).padStart(2, '0')}:30` };
}

export default function () {
  const venue = Math.floor(Math.random() * 30);
  const a = venue * 30 + Math.floor(Math.random() * 15);
  const b = venue * 30 + 15 + Math.floor(Math.random() * 15);
  const res = http.post(`${__ENV.BASE_URL}/api/compat`, JSON.stringify({ person_a: person(a), person_b: person(b) }),
    { headers: { 'Content-Type': 'application/json' }, timeout: '10s', tags: { name: 'compat' } });
  const ok = check(res, { '200 응답': (r) => r.status === 200 });
  done.add(1);
  if (ok) cacheHit.add(res.json('cached') === true);
}

export function handleSummary(data) {
  const v = (m, s, k) => { const x = data.metrics[`${m}{scenario:${s}}`]; return x && x.values[k] !== undefined ? x.values[k] : 0; };
  const rows = RATES.map((r) => {
    const s = `rps_${r}`;
    return `| ${r} | ${(v('done', s, 'count') / SEC).toFixed(1)} | ${v('http_req_duration', s, 'med').toFixed(0)} | ${v('http_req_duration', s, 'p(95)').toFixed(0)} | ${v('http_req_duration', s, 'p(99)').toFixed(0)} | ${(v('http_req_failed', s, 'rate') * 100).toFixed(2)}% | ${(v('cache_hit', s, 'rate') * 100).toFixed(1)}% | ${v('dropped_iterations', s, 'count')} |`;
  });
  const out = ['| 목표 RPS | 처리 RPS | 중앙값 ms | p95 ms | p99 ms | 에러율 | 캐시 적중 | 못 보낸 요청 |', '|---|---|---|---|---|---|---|---|', ...rows].join('\n') + '\n';
  return { stdout: out, [__ENV.OUT]: out };
}
