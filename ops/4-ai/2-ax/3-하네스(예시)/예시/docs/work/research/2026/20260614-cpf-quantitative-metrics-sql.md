# CPF Step2 정량 검증: 실적 데이터로부터의 산출 SQL

작성일: 2026-06-14 / 데이터 검증 반영: 2026-06-14

## 목적

CPF(Customer Problem Fit) Step2 「깊은 과제의 판별 / 사용자 과제의 정량 검증」의 아래 셀을
최근 1년의 실적 데이터(AlloyDB / PostgreSQL)에서 **기업별**로 산출한다.

| Step | 판정 항목 | 셀 |
|------|----------|------|
| Step2. CPF 깊은 과제의 판별 | 상정 과제에 들고 있는 현재의 시간·금액·양을 파악하고 있다 | 현재 비용: 시간(h/페르소나 1개사) |
| 〃 | 〃 | 현재 비용: 금액(엔/페르소나 1개사) |
| 〃 | 〃 | 현재 비용: 건수·양 등(건/페르소나 1개사) |
| 〃 | 솔루션 도입 후 절감 가능한 시간·금액·양을 파악하고 있다 | 절감 전망(시간) |
| 〃 | 〃 | 절감 전망(금액) |
| 〃 | 〃 | 절감 전망(건수·양 등) |

---

## (가) CPF 기입 답변(확정)

- **모집단**: 최근 1년·trial/사내/데모 제외 = 가동 49개사·완료 11,894건
- **대표 페르소나**: 평균적인 가동 기업 = 연 243건, 면접 median 10.4분
- **가정**: 조정 15분+평가 15분/건·인건비 ¥4,000/h·AI 운영 잔여 5분/건
- **출처**: `.claude/logs/studio_results_20260614_1714*.csv`(본 문서의 확정판 SQL ①~⑤)

| 판정 항목 | 셀 | 답변 | 산출 근거 |
|---|---|---|---|
| 현재의 시간·금액·양 파악 | 현재 비용: 시간(h/페르소나 1개사) | **약 164 h/년** | 243건 ×(10.4+15+15)분 |
| 〃 | 현재 비용: 금액(엔/페르소나 1개사) | **약 65만 엔/년** | 164h × ¥4,000 |
| 〃 | 현재 비용: 건수·양(건/페르소나 1개사) | **243건/년** | 완료 면접의 실측 |
| 도입 후 절감 가능한 시간·금액·양 파악 | 절감 전망(시간) | **약 143 h/년** | 243건 ×(40.4−5)분 |
| 〃 | 절감 전망(금액) | **약 57만 엔/년** | 143h × ¥4,000 |
| 〃 | 절감 전망(건수·양) | **243건/년(≒전량 자동화)** | 1차 면접을 사람→AI로 대체 |

**기초 단위(1건당): 현재 비용 약 40분/¥2,700, 절감 전망 약 35분/¥2,360.** 페르소나의 건수를 바꾸면 이 단가로 재계산할 수 있다.

## ✅ CPF 기입 답변(수정판)

- **대표 페르소나**: 평균적인 가동 기업 = 연 300건, 면접 median 10분
- **대안**: 그룹 면접: 4명 1시간, 1명당 15분·인건비 ¥4,000/h
- **공통 가정**: 건수 300건/년·인건비 ¥4,000/h. 일정 조정은 포함하지 않는다.
- **현재의 면접관 공수 = 1명당 15분**(두 베이스라인 모두 일치)
  - 개별 면접의 경우: 면접 10분 + 평가 5분 = 15분
  - 그룹 면접의 경우: 4명을 1시간(평가 포함) = 1명 15분
- **도입 후에도 AI 면접에 대한 평가 5분/건은 남는다** → 절감 = 현재 15분 − 잔여 5분 = **1명 10분**
- ※ 300건·10분은 실측(평균 243건·median 10.4분)을 반올림한 가설 값.

#### CPF 기입 값(대표 페르소나: 연 300건 / 현재 15분·절감 10분)

| 판정 항목 | 셀 | 답변 | 산출 근거 |
|---|---|---|---|
| 현재의 … 파악 | 현재 비용: 시간(h/페르소나 1개사) | **75 h/년** | 300건 × 15분 ÷ 60 |
| 〃 | 현재 비용: 금액(엔/페르소나 1개사) | **¥300,000/년** | 75h × ¥4,000 |
| 〃 | 현재 비용: 건수·양(건/페르소나 1개사) | **300건/년** | 1차 면접 건수 |
| 도입 후 절감 가능한 … 파악 | 절감 전망(시간) | **50 h/년** | 300건 ×(15−5)분 ÷ 60 |
| 〃 | 절감 전망(금액) | **¥200,000/년** | 50h × ¥4,000 |
| 〃 | 절감 전망(건수·양) | **300건/년** | 1차 면접을 사람→AI(평가는 잔존) |

1건당: 현재 **15분 / ¥1,000**, 절감 **10분 / ¥667**(도입 후 AI 평가 5분이 잔존)

#### 건수를 바꾼 경우의 조견표

| 건수/년 | 현재(15분/¥1,000) | 절감(10분/¥667) |
|---|---|---|
| 100 | 25h / ¥10만 | 16.7h / ¥6.7만 |
| **300(대표)** | **75h / ¥30만** | **50h / ¥20만** |
| 1,000 | 250h / ¥100만 | 167h / ¥66.7만 |

### 기입 시 주의

1. 현재의 면접관 공수는 「1명 15분」(개별 = 면접 10 + 평가 5, 그룹 = 4명 1시간에 평가 포함). 일정 조정은 포함하지 않는다. 구 「(가)」는 조정 15 + 평가 15라는 별도 전제.
2. 도입 후에도 AI 면접에 대한 평가 5분/건이 남으므로, 절감은 현재 전량이 아니라 **1명 10분(¥667)**. 면접 실시 공수(10분)는 사라지고 평가 공수(5분)는 잔존.
3. 절감 금액은 매출총이익 기준. 순가치는 `절감 금액 − AI 면접 이용료`(이용료는 본 DB 밖 = 계약/청구 측).

---

## 사고방식: 이 프로덕트의 「실적」=「절감 실적」

본 프로덕트는 AI 면접 그 자체이므로 **실시된 면접 = 원래 사람이 하던 1차 면접의 대체**.

- `interview_sessions`의 **완료 건수** → 「현재 건수」≒「절감 건수」
- 면접 1건당 **실제 소요 시간** → DB 실측 가능(후술하듯 `session_date - created_at`)
- **금액** → `건수 × 사람이 하는 면접 1건의 소요 시간 × 면접관 인건비 단가`
  - 사람이 하는 면접 1건의 소요 = **실측 면접 길이(DB)** + 조정 + 평가(뒤의 2개는 인터뷰로 확인하는 전제)

---

## 데이터 검증에서 판명된 사실(2026-06-14 실행 로그 `.claude/logs/`)

### 1. 소요 시간은 잴 수 있다: `session_date - created_at`

타임스탬프 진단 결과(완료 12,349건):

```
near_zero(updated_at - session_date < 1s) = 12,132 (98.2%)
over_5min                                  =     65 ( 0.5%)
avg(created_at - session_date)             = -1171.3 초 (created_at이 약 19.5분 "앞")
```

| 컬럼 | 실체 |
|---|---|
| `created_at` | **면접 시작**(행 생성) |
| `session_date` ≈ `updated_at` | **면접 종료** |

- 올바른 소요 시간 proxy = **`session_date - created_at`(평균 ≈ 19.5분)**.
- `updated_at - session_date`(당초안)은 「종료 − 종료」라서 항상 0이 되는 **오류**였다.
- `over_5min`의 65건은 `updated_at`이 리포트 재생성/ATS 재sync로 나중에 갱신된 아티팩트.
  → 소요 시간은 `updated_at`이 아니라 `session_date - created_at`을 사용한다.
- `sections`는 `['gakuchika','strength']` 등의 **식별자 문자열 배열뿐이며 시각을 갖지 않는다**(duration 소스가 되지 않음).

### 2. 건수의 노이즈(제외 대상)

| 노이즈 | 내용 | 완료 건수 |
|---|---|---|
| 테스트 면접 | `interview_type LIKE 'trial%'`(trial / trial-career / trial-ap / trial-part-time) | 약 506 |
| 사내 | `company1`(336) / `company1-ai-intv`(9) / `company1-ats2`(5) | 약 350 |
| 데모·검증 | `company4-demo2`(9) / `company4-test-1`(2) / `company50-demo`(0) 등 | 약 20+ |

※ `interview_type`은 **97%가 NULL**(NULL=통상 운영). 종류별 집계는 불가하지만 trial 제외에는 쓸 수 있다.

### 3. 보정 후의 전체상(trial+사내/데모 제외)

- **실고객의 완료 면접 ≈ 11,900건/년**, **가동 기업 약 49개사**(+ 완료 0건으로 도입 준비 중인 곳이 약 27개사)
- Top5: company28 3,029 / company20 1,859 / company39 1,282 / company13 1,232 / company3 803

### 4. 주의해야 할 데이터 특성

- **동일 법인이 다른 코드로 중복**: company2(`company2`+`company2-ap`), COMPANY18(`company18`+`company18-2`) 등 → 법인 단위는 `name`으로 집약.
- **완료율이 극단적으로 낮은 기업**: company72 2.5% / company31 3.9% / company7 10.9% / company2 13.7% 등
  → CPF 건수는 `finished`를 쓰는 것이 타당하지만, 낮은 완료율은 「이탈」이라는 별도 과제를 시사.

---

## 확정판 SQL

### ① 면접 소요 시간의 분포

```sql
SELECT
  COUNT(*)                                                              AS finished,
  ROUND(percentile_cont(0.25) WITHIN GROUP (ORDER BY mins)::numeric, 1) AS p25,
  ROUND(percentile_cont(0.50) WITHIN GROUP (ORDER BY mins)::numeric, 1) AS median,
  ROUND(percentile_cont(0.75) WITHIN GROUP (ORDER BY mins)::numeric, 1) AS p75,
  ROUND(percentile_cont(0.95) WITHIN GROUP (ORDER BY mins)::numeric, 1) AS p95,
  ROUND(AVG(mins)::numeric, 1)                                          AS avg
FROM (
  SELECT EXTRACT(EPOCH FROM (session_date - created_at)) / 60.0 AS mins   -- 종료 - 시작
  FROM interview_sessions
  WHERE deleted = false AND is_finished = true
    AND session_date >= now() - interval '1 year'
    AND COALESCE(interview_type, '') NOT LIKE 'trial%'
) t
WHERE mins BETWEEN 0 AND 180;   -- 음수/재open 등의 이상값을 제외
```

### ② 기업별: 건수·완료율·소요 시간 중앙값(테스트/사내 제외)

```sql
WITH excluded_company(code) AS (
  VALUES ('company1'),('company1-ai-intv'),('company1-ats2'),
         ('company4-demo2'),('company4-test-1'),('company50-demo')
)
SELECT
  c.code, c.name,
  COUNT(*)                              AS sessions_total,
  COUNT(*) FILTER (WHERE s.is_finished) AS finished,
  ROUND(COUNT(*) FILTER (WHERE s.is_finished)::numeric / NULLIF(COUNT(*),0) * 100, 1) AS finish_rate_pct,
  ROUND(percentile_cont(0.5) WITHIN GROUP (
          ORDER BY EXTRACT(EPOCH FROM (s.session_date - s.created_at)) / 60.0)
        FILTER (WHERE s.is_finished
                     AND s.session_date - s.created_at BETWEEN interval '0 minutes' AND interval '180 minutes')
        ::numeric, 1) AS median_minutes
FROM interview_sessions s
JOIN jobs      j ON j.id = s.job_id     AND j.deleted = false
JOIN companies c ON c.id = j.company_id AND c.deleted = false
WHERE s.deleted = false
  AND s.session_date >= now() - interval '1 year'
  AND COALESCE(s.interview_type, '') NOT LIKE 'trial%'
  AND c.code NOT IN (SELECT code FROM excluded_company)
GROUP BY c.code, c.name
ORDER BY finished DESC;
```

> 법인 단위로 묶으려면 `GROUP BY c.code, c.name` → `GROUP BY c.name`으로 변경.
> `job_id`가 NULL인 세션은 기업에 연결할 수 없어 제외된다.

### ③ CPF 셀 생성(실측 길이+overhead로 금액 확정)

`params`만 바꿔 쓰면 전 회사를 재계산한다. 사람이 하는 면접 1건 = 실측 면접 길이(DB) + 조정 + 평가.
계수의 의미: `sched_min`=일정 조정 15분 / `eval_min`=평가 15분 / `hourly_yen`=인건비 4000엔/h / `ai_ops_min`=AI 운영에서 남는 5분/건 / `default_iv_min`=소요 시간을 얻을 수 없는 기업의 fallback(20분).

> 주의:
> - `params`는 `SELECT 15.0 ...` 형태로 쓰면 일부 환경에서 `syntax error at or near "15.0"`이 나므로, 동작 실적이 있는 `VALUES (...)` 형태를 사용한다.
> - `percentile_cont(...)`는 double을 반환하므로 `ROUND(numeric, int)`가 성립하도록 `(percentile_cont(...))::numeric`으로 캐스트한다(캐스트하지 않으면 `function round(double precision, integer) does not exist`).

```sql
WITH params(sched_min, eval_min, hourly_yen, ai_ops_min, default_iv_min) AS (
  VALUES (15.0, 15.0, 4000.0, 5.0, 20.0)
),
excluded_company(code) AS (
  VALUES ('company1'),('company1-ai-intv'),('company1-ats2'),
         ('company4-demo2'),('company4-test-1'),('company50-demo')
),
agg AS (
  SELECT
    c.name,
    COUNT(*) FILTER (WHERE s.is_finished) AS finished,
    (percentile_cont(0.5) WITHIN GROUP (
       ORDER BY EXTRACT(EPOCH FROM (s.session_date - s.created_at)) / 60.0)
     FILTER (WHERE s.is_finished
                  AND s.session_date - s.created_at BETWEEN interval '0 minutes' AND interval '180 minutes')
    )::numeric AS median_iv_min
  FROM interview_sessions s
  JOIN jobs j ON j.id = s.job_id AND j.deleted = false
  JOIN companies c ON c.id = j.company_id AND c.deleted = false
  WHERE s.deleted = false
    AND s.session_date >= now() - interval '1 year'
    AND COALESCE(s.interview_type, '') NOT LIKE 'trial%'
    AND c.code NOT IN (SELECT code FROM excluded_company)
  GROUP BY c.name
)
SELECT
  a.name,
  a.finished                                                AS 건수,
  ROUND(COALESCE(a.median_iv_min, p.default_iv_min), 1)     AS 면접실측_분,
  ROUND(a.finished * (COALESCE(a.median_iv_min, p.default_iv_min) + p.sched_min + p.eval_min) / 60.0, 1)             AS 현재비용_시간h,
  ROUND(a.finished * (COALESCE(a.median_iv_min, p.default_iv_min) + p.sched_min + p.eval_min) / 60.0 * p.hourly_yen) AS 현재비용_금액엔,
  ROUND(a.finished * (COALESCE(a.median_iv_min, p.default_iv_min) + p.sched_min + p.eval_min - p.ai_ops_min) / 60.0, 1)             AS 절감전망_시간h,
  ROUND(a.finished * (COALESCE(a.median_iv_min, p.default_iv_min) + p.sched_min + p.eval_min - p.ai_ops_min) / 60.0 * p.hourly_yen) AS 절감전망_금액엔
FROM agg a CROSS JOIN params p
WHERE a.finished > 0
ORDER BY 건수 DESC;
```

### ④ 「페르소나 1개사」의 대표값

```sql
WITH excluded_company(code) AS (
  VALUES ('company1'),('company1-ai-intv'),('company1-ats2'),
         ('company4-demo2'),('company4-test-1'),('company50-demo')
),
per_company AS (
  SELECT c.code, COUNT(*) FILTER (WHERE s.is_finished) AS finished
  FROM interview_sessions s
  JOIN jobs j ON j.id = s.job_id AND j.deleted = false
  JOIN companies c ON c.id = j.company_id AND c.deleted = false
  WHERE s.deleted = false
    AND s.session_date >= now() - interval '1 year'
    AND COALESCE(s.interview_type, '') NOT LIKE 'trial%'
    AND c.code NOT IN (SELECT code FROM excluded_company)
  GROUP BY c.code
  HAVING COUNT(*) FILTER (WHERE s.is_finished) > 0
)
SELECT
  COUNT(*)                                                    AS active_companies,
  SUM(finished)                                               AS total_finished,
  ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY finished)) AS median_finished_per_company,
  ROUND(AVG(finished))                                        AS avg_finished_per_company
FROM per_company;
```

---

### ⑤ 전 고객 합계(세션 단위로 정확히 합산)

중앙값 근사가 아니라 실제 세션 길이로 합계를 내는 버전.

```sql
WITH params(sched_min, eval_min, hourly_yen, ai_ops_min) AS (VALUES (15.0,15.0,4000.0,5.0)),
excluded_company(code) AS (
  VALUES ('company1'),('company1-ai-intv'),('company1-ats2'),
         ('company4-demo2'),('company4-test-1'),('company50-demo')
),
sess AS (
  SELECT EXTRACT(EPOCH FROM (s.session_date - s.created_at)) / 60.0 AS mins
  FROM interview_sessions s
  JOIN jobs j ON j.id = s.job_id AND j.deleted = false
  JOIN companies c ON c.id = j.company_id AND c.deleted = false
  WHERE s.deleted = false AND s.is_finished = true
    AND s.session_date >= now() - interval '1 year'
    AND COALESCE(s.interview_type, '') NOT LIKE 'trial%'
    AND c.code NOT IN (SELECT code FROM excluded_company)
    AND s.session_date - s.created_at BETWEEN interval '0 minutes' AND interval '180 minutes'
)
SELECT
  COUNT(*)                                                                                  AS 건수,
  ROUND(SUM((mins + p.sched_min + p.eval_min) / 60.0)::numeric, 0)                           AS 현재비용_시간h,
  ROUND(SUM((mins + p.sched_min + p.eval_min) / 60.0 * p.hourly_yen)::numeric, 0)            AS 현재비용_금액엔,
  ROUND(SUM((mins + p.sched_min + p.eval_min - p.ai_ops_min) / 60.0 * p.hourly_yen)::numeric, 0) AS 절감전망_금액엔
FROM sess CROSS JOIN params p;
```

---

## 실행 결과(2026-06-14 실행 / `.claude/logs/studio_results_20260614_1714*.csv`)

### ① 면접 소요 시간 = median 10.4분(n=11,939, clamp 0–180분·trial 제외)
`p25=3.5 / median=10.4 / p75=14.1 / p95=20.2 / avg=9.8`(분)

- 전형적인 AI 면접은 **약 10분**, p95에서도 20분. proxy는 건전.
- 최초 진단의 「19.5분」은 이상치를 포함한 평균이며, clamp 후의 실상은 약 10분.

### ④ 규모는 바이모달(가동 49개사 / 11,894건/년)
- 1개사당 **중앙값 23건 vs 평균 243건** → 소수의 대형 고객이 대부분을 차지.
- 대형 고객: company28 3,029 / company20 1,859 / company39 1,282 / company13 1,232 / company3 803.

### ⚠️ 함의: 금액은 「건수 × overhead」가 주역
면접 실측(median 10.4분) < overhead 상정(조정 15+평가 15=30분). 1건 40분 중 약 74%가 overhead 가정.
→ **금액은 조정/평가의 전제에 좌우된다**. 여기를 인터뷰로 뒷받침하는 것이 최우선. 실측 면접 시간은 부차적.

### ⚠️ 데이터 품질: 초단시간 기업
median<5분인 기업(company28 3.5 / company29 2.4 / company49 2.4 / company4 1.2 / company105 1.2)은 풀 면접이 아닐 가능성.
**company28은 전체의 25%이면서 median 3.5분**이라 전체 중앙값을 끌어내림. `interview_scene`별 확인을 권장.

### 권장 CPF 값(현 전제: 조정 15·평가 15·¥4,000/h·AI 운영 잔여 5분)

**1건당(가장 안정적인 단위)**
- 현재 비용: 약 40분 / **¥2,700**
- 절감 전망: 약 35분 / **¥2,360**

**페르소나 1개사·연간(건수로 곱셈)**

| 페르소나 | 건수/년 | 현재 비용 | 절감 전망 |
|---|---|---|---|
| 중앙값의 회사 | 23 | 약 15h / ¥6.2만 | ¥5.4만 |
| 평균적인 회사 | 243 | 약 164h / ¥65만 | ¥57만 |
| 대형 고객(company20급) | 1,859 | 약 1,376h / ¥550만 | ¥489만 |

**전 고객 합계의 절감 전망 ≈ ¥25M/년**(개산. 정확한 값은 ⑤)

---

## 비용 측면의 사고방식·주의점

1. **금액의 남은 가정은 3개뿐**(건수·면접 길이는 DB 실측이 됨)
   `조정 시간` / `평가 시간` / `면접관 인건비 단가`. 이를 인터뷰 실제 값으로 치환하면 확정값.
2. **순효과는 서비스 이용료를 뺀다** → `순절감액 = 절감전망_금액 − AI 면접 이용료`.
   이용료는 계약·청구 측 정보로 이 앱 DB에는 없으며 별도 대조가 필요.
3. **면접 길이의 해석** → `session_date - created_at`은 「행 생성~종료」. 지원자의 소요 시간이며,
   사람이 진행하면 면접관도 동일하게 묶인다는 전제로 「실시 공수」로 채택. p95가 크면 `< 180분` clamp를 조정.
4. **녹화 전형(entry movie)은 별도 프로덕트** → `user_entry_movie_sessions` 계열은 본 집계에 포함하지 않는다.

## 미확정 사항(다음 액션)

- [x] 소요 시간의 측정 방법 확정(`session_date - created_at`, clamp 후 median 10.4분)
- [x] trial / 사내 / 데모의 제외 조건 확정
- [x] ①~⑤를 실행해 건수·소요 시간·비용을 실측(가동 49개사 / 11,894건/년 / median 10.4분)
- [ ] 초단시간 기업(company28 3.5분 등)을 `interview_scene`별로 확인해 풀 면접인지 다른 포맷인지 원인 구분
- [ ] 타깃 세그먼트 결정(전 회사 / 신입·경력 / 기업 규모 / 특정 기업) → 바이모달이므로 대표 페르소나의 정의가 필요
- [ ] `params`(조정·평가 시간·인건비 단가)를 인터뷰 실제 값으로 치환 ← **금액의 지배 요인. 최우선**
- [ ] 서비스 이용료를 대조해 순절감액(ROI)을 확정
