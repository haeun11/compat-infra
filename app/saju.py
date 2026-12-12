"""단순화한 사주 궁합 계산 (연·일·시 간지 + 오행 상생상극).

실제 만세력과 다른 점:
- 한 해의 시작(입춘)을 매년 2월 4일로 고정했다.
- 월주(태어난 달의 간지)는 쓰지 않는다.
- 밤 11시~자정도 날짜를 넘기지 않고 그날의 일주를 쓴다.
"""

from datetime import date, time

STEMS = "갑을병정무기경신임계"
BRANCHES = "자축인묘진사오미신유술해"
ELEMENTS = "목화토금수"  # 이 순서로 다음 것을 생(生), 두 칸 뒤를 극(剋)한다
BRANCH_ELEMENTS = "수토목목토화화토금금토수"


def pillars(birth_date: date, birth_time: time | None = None) -> dict[str, tuple[int, int]]:
    """간지를 (천간 번호, 지지 번호)로 돌려준다."""
    year = birth_date.year
    if (birth_date.month, birth_date.day) < (2, 4):
        year -= 1
    y = (year - 4) % 60  # 서기 4년이 갑자년
    d = (birth_date.toordinal() + 14) % 60  # 2000-01-01이 무오일이 되도록 맞춘 값
    result = {"year": (y % 10, y % 12), "day": (d % 10, d % 12)}
    if birth_time is not None:
        branch = (birth_time.hour + 1) // 2 % 12
        result["hour"] = ((d % 5 * 2 + branch) % 10, branch)
    return result


def element_counts(p: dict[str, tuple[int, int]]) -> dict[str, int]:
    counts = dict.fromkeys(ELEMENTS, 0)
    for stem, branch in p.values():
        counts[ELEMENTS[stem // 2]] += 1
        counts[BRANCH_ELEMENTS[branch]] += 1
    return counts


def _stem_relation(a: int, b: int) -> tuple[str, float]:
    if abs(a - b) == 5:
        return "천간합", 1.0
    gap = (a // 2 - b // 2) % 5
    if gap == 0:
        return "같은 오행", 0.6
    if gap in (1, 4):
        return "상생", 0.8
    return "상극", 0.2


def _branch_relation(a: int, b: int) -> tuple[str, float]:
    if (a + b) % 12 == 1:
        return "육합", 1.0
    if a != b and (a - b) % 4 == 0:
        return "삼합", 0.9
    if (a - b) % 12 == 6:
        return "충", 0.0
    return "보통", 0.5


def compatibility(a: dict[str, tuple[int, int]], b: dict[str, tuple[int, int]]) -> dict:
    """두 사람의 간지로 0~100점을 계산한다. a와 b를 바꿔도 점수는 같다."""
    stem_name, stem = _stem_relation(a["day"][0], b["day"][0])
    day_name, day = _branch_relation(a["day"][1], b["day"][1])
    year_name, year = _branch_relation(a["year"][1], b["year"][1])
    ca, cb = element_counts(a), element_counts(b)
    total = {e: ca[e] + cb[e] for e in ELEMENTS}
    missing = [e for e in ELEMENTS if total[e] == 0]
    balance = 1 - len(missing) / 5
    return {
        "score": round(40 * stem + 25 * day + 15 * year + 20 * balance),
        "relations": {"day_stem": stem_name, "day_branch": day_name, "year_branch": year_name},
        "elements": {"total": total, "missing": missing},
    }


def describe(p: dict[str, tuple[int, int]]) -> dict:
    return {
        "pillars": {k: STEMS[s] + BRANCHES[b] for k, (s, b) in p.items()},
        "elements": element_counts(p),
    }
