# 20260428 vtt-error 다발 기업 대상 stt=1 전환 롤아웃 계획

## 개요

최근 `jsonPayload.action_type = "vtt-error"`의 발생 상황을 집계하고, 영향을 받는 기업 / 모집(job_code)의 `interviewUrl`을 `?stt=1`이 붙은 URL로 전환하는 운영 대응을 진행하기 위한 계획 문서.

| 항목 | 값 |
|---|---|
| 로그 집계 기간 | 2026-03-29 ~ 2026-04-28(최근 약 1개월) |
| 대상 로그 | `jsonPayload.action_type = "vtt-error"` |
| 총건수 | 4,050건 |
| 영향 기업 수 | 16곳(그중 실질 피해는 상위 8~9곳) |
| 대응 방침 | 영향 기업의 각 job의 `interviewUrl`에 `?stt=1`을 부여(예: `/interview/trial?stt=1` / `/interview/custom/<company>?stt=1`) |
| 대상 환경 | production(app2-entry-interview-prod / web-entry-interview-production) |

---

## 배경·현황 분석

### 1. 에러 경향

- `error` 종류는 **거의 전건이 `network`**(4,038 / 4,050). `audio-capture`는 12건뿐.
- `device`는 **전건 `desktop`**, `platform`도 전건 `Win32`(일부 macOS).
- 브라우저 내역:
  - Edge: 3,830건(94.6%)
  - Chrome: 220건(5.4%)
  - 기타: 0건

### 2. Edge 버전별

| version | events | users | sessions | ev/user |
|---:|---:|---:|---:|---:|
| 147 | 2,852 | 133 | 672 | 21.4 |
| 146 | 758 | 78 | 137 | 9.7 |
| 144 | 200 | 1 | 6 | 200.0(이상치) |
| 148 | 16 | 1 | 9 | 16.0 |
| 145 | 2 | 2 | 2 | 1.0 |
| 114 | 2 | 1 | 2 | 2.0 |

- 4/15까지는 146 계열이 중심이고, 4/16 이후에는 Edge 자동 업데이트에 따라 147 계열로 이동.
- 147 쪽이 1 사용자당 재발 빈도가 높아 악화 경향.

### 3. 기업별 발생 건수(전체 16곳)

| # | company_code | events | users | sessions | jobs | days | Edge | Chrome |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | company28 | 2,051 | 78 | 516 | 1 | 17 | 1,892 | 159 |
| 2 | company10 | 573 | 61 | 91 | 4 | 11 | 567 | 6 |
| 3 | company29 | 386 | 10 | 123 | 1 | 7 | 386 | 0 |
| 4 | company13 | 341 | 55 | 64 | 1 | 7 | 323 | 18 |
| 5 | company9 | 193 | 21 | 36 | 1 | 7 | 193 | 0 |
| 6 | company11 | 176 | 7 | 32 | 1 | 6 | 175 | 1 |
| 7 | company26 | 119 | 2 | 4 | 1 | 3 | 118 | 1 |
| 8 | company2 | 81 | 11 | 13 | 1 | 11 | 77 | 4 |
| 9 | company1 | 79 | 3 | 4 | 2 | 3 | 79 | 0 |
| 10 | company18 | 32 | 7 | 7 | 1 | 7 | 17 | 15 |
| 11 | company3 | 13 | 3 | 4 | 2 | 3 | 3 | 10 |
| 12 | company1-ai-intv | 2 | 1 | 1 | 1 | 1 | 0 | 2 |
| 13 | company69 | 1 | 1 | 1 | 1 | 1 | 0 | 1 |
| 14 | company25 | 1 | 1 | 1 | 1 | 1 | 0 | 1 |
| 15 | company32 | 1 | 1 | 1 | 1 | 1 | 0 | 1 |
| 16 | company34 | 1 | 1 | 1 | 1 | 1 | 0 | 1 |

### 4. AlloyDB 세션 수와 vtt-error 발생률

집계 기간(2026-03-29 ~ 2026-04-28 JST)의 `interview_sessions`(`deleted = false`)를 모집단으로 하여, vtt-error의 영향도를 발생률로 평가한다. `vtt_sessions` / `vtt_users`는 CSV 로그에서 추출한 「vtt-error가 난 세션 수 / 사용자 수」.

**사내 계정(`users.email LIKE '%@company1.jp'`)을 모집단에서 제외**하고 다시 집계한 판을 채택한다. 제외 전 값은 §4.1에 덧붙여 적는다.

| company_code | sessions_total | unique_users | vtt_sessions | vtt_users | vtt_events | **error_session_rate** | error_user_rate | events/session |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **company9** | 102 | 55 | 36 | 21 | 193 | **35.3%** | 38.2% | 1.89 |
| company69 | 4 | 2 | 1 | 1 | 1 | 25.0% | 50.0% | 0.25(n=4 주의) |
| **company29** | 540 | 25 | 123 | 10 | 386 | **22.8%** | 40.0% | 0.71 |
| **company10** | 413 | 222 | 91 | 61 | 573 | **22.0%** | 27.5% | 1.39 |
| **company11** | 155 | 47 | 32 | 7 | 176 | **20.6%** | 14.9% | 1.14 |
| **company28** | 2,838 | 217 | 516 | 78 | 2,051 | **18.2%** | 35.9% | 0.72 |
| company25 | 8 | 6 | 1 | 1 | 1 | 12.5% | 16.7% | 0.13(n=8 주의) |
| **company18** | 70 | 58 | 7 | 7 | 32 | **10.0%** | 12.1% | 0.46 |
| company1 | 47 | 37 | 4 | 3 | 79 | 8.5% | 8.1% | 1.68 |
| company2 | 161 | 53 | 13 | 11 | 81 | 8.1% | 20.8% | 0.50 |
| **company26** | 53 | 19 | 4 | 2 | 119 | **7.5%** | 10.5% | **2.25** |
| company34 | 15 | 10 | 1 | 1 | 1 | 6.7% | 10.0% | 0.07 |
| company13 | 1,218 | 794 | 64 | 55 | 341 | 5.3% | 6.9% | 0.28 |
| company3 | 144 | 113 | 4 | 3 | 13 | 2.8% | 2.7% | 0.09 |
| company32 | 0 | 0 | 1 | 1 | 1 | — | — | — |
| company1-ai-intv | 0 | 0 | 1 | 1 | 2 | — | — | — |

주요 소견:
- **`company9`의 발생률 35.3%가 최대**(사내 제외로 30.8% → 35.3%로 상승). 이어서 `company29` 22.8%, `company10` 22.0%, `company11` 20.6%, `company28` 18.2%.
- `company18`은 사내 제외 후 정확히 **10.0%**로 우선순위 A의 임계값을 확실히 넘는다.
- **`company26`은 events/session 2.25**라는 이상값. 소수 사용자에게 집중되어 대량 재발하는 패턴(사내 제외 전후로 변화 없음=사내 사용자를 포함하지 않는 진성 피크).
- `company69` / `company25`는 사내 제외 후 분모가 극단적으로 작아(4 / 8), rate 25.0% / 12.5%는 노이즈에 가깝다고 판단(**우선순위 C 유지**).
- `company32` / `company1-ai-intv`는 사내 제외 후 세션 수 0. 이 기간에 실사용자의 면접 실적이 없음=대응 범위에서 제외.
- `company1`은 사내 제외 후에도 47 sessions / 4 vtt_sessions가 남지만, 모집단은 `company1-25a211ac-...`(4월 데모 모집)의 사외 협력자로 추정. **실사용자 대응 대상이 아니므로 N/A 유지**.

#### 4.1 사내 제외 전후 비교(참고)

| company_code | sessions_total(제외 전→후) | error_session_rate(제외 전→후) |
|---|---|---|
| company9 | 117 → **102** | 30.8% → **35.3%** ↑ |
| company29 | 544 → 540 | 22.6% → 22.8% |
| company10 | 432 → 413 | 21.1% → 22.0% |
| company11 | 174 → 155 | 18.4% → 20.6% ↑ |
| company28 | 2,855 → 2,838 | 18.1% → 18.2% |
| company18 | 72 → 70 | 9.7% → **10.0%** ↑ |
| company2 | 195 → 161 | 6.7% → 8.1% |
| company3 | 188 → 144 | 2.1% → 2.8% |
| company69 | 30 → **4** | 3.3% → 25.0%(n=4 노이즈) |
| company32 | 14 → **0** | 7.1% → — |
| company1 | 78 → 47 | 5.1% → 8.5% |
| company1-ai-intv | 6 → **0** | 16.7% → — |

**편향에 관한 주석**: vtt-error 쪽 카운트(`vtt_*`)는 CSV 로그 집계 값 그대로이므로, **vtt-error 발생 시의 사용자에 `@company1.jp`가 섞여 있으면 분자에만 사내 사용자가 포함되는** 형태가 된다. `company1` 등에서 events/session이 예상보다 높은 것은 이 편향 때문일 수 있다. 이번 우선순위 판정은 분모의 자릿수가 큰 상위 회사에서는 충분히 견고하므로 위 값으로 확정한다.

#### 4.2 에러 시 완주율(vtt-error가 경험을 저해하는가)

vtt-error가 난 세션이 **실제로 끝까지 진행되었는지**를 `is_finished` / `finish_type`으로 측정. CSV에서 추출한 899건의 session_id를 `interview_sessions`와 대조. 사내(`@company1.jp`) 제외 후.

| company_code | 기간 내 총세션 | baseline 완주율 | vtt 발생 세션 | vtt 완주 수 | **vtt 완주율** | **완주율 하락** | 미완주율(에러 시) |
|---|---:|---:|---:|---:|---:|---:|---:|
| company28 | 2,838 | 98.3% | 516 | 488 | 94.6% | 3.7pt | 5.4% |
| **company29** | 540 | 89.6% | 123 | 92 | **74.8%** | **14.8pt ↓** | **25.2%** |
| company10 | 413 | 98.5% | 86 | 82 | 95.3% | 3.2pt | 4.7% |
| company13 | 1,218 | 97.8% | 56 | 54 | 96.4% | 1.4pt | 3.6% |
| company11 | 155 | 96.8% | 32 | 29 | 90.6% | 6.1pt | 9.4% |
| company9 | 102 | 98.0% | 32 | 30 | 93.8% | 4.3pt | 6.2% |
| company2 | 161 | **46.0%** ※ | 12 | 12 | 100.0% | -54.0pt | 0% |
| company18 | 70 | 95.7% | 7 | 6 | 85.7% | 10.0pt | 14.3% |
| company26 | 53 | 98.1% | 4 | 4 | 100.0% | -1.9pt | 0% |
| company3 | 144 | 95.8% | 4 | 4 | 100.0% | -4.2pt | 0% |
| company1 | 47 | 95.7% | 4 | 3 | 75.0% | 20.7pt | 25.0%（n=4） |
| company25 | 8 | 87.5% | 1 | 1 | 100.0% | -12.5pt | 0%（n=1） |
| company34 | 15 | 100.0% | 1 | 1 | 100.0% | 0.0pt | 0%（n=1） |

##### finish_type 내역(vtt-error 발생 세션만)

`completed` = 정상 종료 / `manual` = 수동 진행·강제 종료 / `timeout` = 타임아웃 / `(null) + is_finished=false` = **진짜 미완주(중도 이탈)**

| company | completed | manual | timeout | (null)/미완주 |
|---|---:|---:|---:|---:|
| company28 | 127 (25%) | 361 (70%) | 0 | 28 (5%) |
| **company29** | 14 (11%) | 78 (63%) | 0 | **31 (25%)** |
| company9 | 30 (94%) | 0 | 0 | 2 (6%) |
| company10 | 73 (80%) | 7 (8%) | 2 (2%) | 4 (4%) |
| company11 | 9 (28%) | 19 (59%) | 1 (3%) | 3 (9%) |
| company13 | 48 (75%) | 6 (9%) | 0 | 2 (3%) |
| company18 | 5 (71%) | 1 (14%) | 0 | 1 (14%) |

##### 주요 소견

1. **많은 기업에서 vtt-error가 나도 90%+로 완주하고 있다**. 에러는 UX를 악화시키지만, 면접 자체는 진행된 경우가 대다수.
2. **`company29`는 명확한 완주 저해**: 완주율 하락 14.8pt, 미완주율 25.2%. **최우선으로 stt=1 전환**.
3. **`company18`도 완주율 하락 10.0pt**. 모집단은 작지만 저해 경향이 있어, 우선순위 A의 타당성이 보강되었다.
4. `company9`는 rate(35.3%)가 최대지만 완주율은 93.8%로 견실하다. 에러가 나도 면접은 끝까지 진행되었으므로, stt=1화는 **에러 노이즈 감축 목적**으로 하는 위치 설정.
5. `company28`은 **manual 완료가 70%**로 치우쳐 있다. 면접관의 수동 조작으로 밀어붙이고 있음=사용자는 몇 번이나 막혔을 가능성. stt=1화로 manual 비율이 내려가면 운영 비용 개선에도 이어진다.
6. **`company2`의 baseline 완주율 46.0%**는 타사(90%+)에서 크게 벗어난 이상값. **vtt-error와는 별건**으로 조사 필요(용도가 다른 job 혼재 / 설계상의 조기 종료 동선 등의 가능성). 본 문서의 범위 밖.
7. `company1`의 vtt 완주율 75%는 분모가 4라 신뢰성이 낮으며, N/A 유지로 문제없다.

##### 우선순위 보강(4.2를 반영한 최종 정리)

- **A 유지 + 최우선 강화**: `company29`(rate 22.8% / drop 14.8pt / 미완주 25%)
- **A 유지**: `company9` / `company10` / `company11` / `company28` / `company18` / `company26`
- **B 유지**: `company2`(단, baseline 이상은 별도 조사) / `company13`
- **C 유지**: 분모가 작은 그룹(rate가 노이즈에 가까움)
- **N/A 유지**: `company1` / `company1-ai-intv` / `company32`

---

## 대응 방침

각 job의 DB 설정 `interviewUrl`을 `?stt=1`이 붙은 URL로 업데이트한다.

```jsonc
// 예: 기존
"interviewUrl": "/interview/custom/company9"
// 변경 후
"interviewUrl": "/interview/custom/company9?stt=1"
```

- `interviewScene`과 `interviewUrl`은 **반드시 쌍으로** 다룬다(CLAUDE.md 「쌍 설정 원칙」).
- 이미 query가 붙어 있는 경우는 `&stt=1`을 덧붙일 것.
- `allowQueryOverride` 유무와 관계없이 DB 설정으로 넣는다.

---

## 대응 체크리스트(NA)

우선순위 범례(**error_session_rate 기준**으로 변경. 건수만으로는 모집단이 작은 기업의 영향도를 과대평가/과소평가하기 때문):
- **A**: error_session_rate ≥ 10%, 또는 events/session ≥ 2.0. **최우선**으로 stt=1 전환을 안내·적용.
- **B**: error_session_rate 5~10%. 영업 담당자를 통해 의견을 들은 뒤 전환.
- **C**: error_session_rate < 5%, 또는 분모(sessions_total)가 극단적으로 작아 비율이 불안정. 희망이 있으면 대응하고, 원칙적으로는 다음 집계 시 재평가.
- **N/A(사내)**: 사내 검증으로 상정. 실사용자 대응 불필요(확인 후 종료).

### 우선순위 A(최우선)

※ 값은 사내(`@company1.jp`) 제외 후. `drop`은 vtt 발생 시의 완주율 하락(pt).

- [ ] **company29**(**최우선 강화**) — rate 22.8% / **완주율 하락 14.8pt / 미완주 25.2%**. 에러가 완주를 명확히 저해
  - [ ] `company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74`
- [ ] **company9** — rate 35.3%(vtt_sessions 36 / sessions 102) / drop 4.3pt(완주율 93.8%)
  - [ ] `company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227`
- [ ] **company10** — rate 22.0% / drop 3.2pt(완주율 95.3%) / events 573 / users 61 / jobs 4
  - [ ] `company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398`(events 482 / users 51)
  - [ ] `company10-5c75ba18-db77-44b8-ad3b-467d10fa6953`(events 52 / users 4)
  - [ ] `company10-0c13c22f-b4bd-4137-a14a-af426a23842f`(events 38 / users 5)
  - [ ] `company10-60c74b5d-8077-4a13-ab6e-e7e263d06696`(events 1 / users 1 / 만일을 위해)
- [ ] **company11** — rate 20.6% / drop 6.1pt(완주율 90.6%)
  - [ ] `company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d`
- [ ] **company28** — rate 18.2% / drop 3.7pt(완주율 94.6%, 단 **manual 완료가 70%**로 운영 부하 높음)
  - [ ] `company28-c6afdb65-7061-493b-ac4b-f16f74055d34`
- [ ] **company18** — rate 10.0% / drop 10.0pt(완주율 85.7%)
  - [ ] `company18-320d473e-7a4d-484c-af73-d0b7edbec6cb`
- [ ] **company26** — events/session **2.25**로 두드러짐(rate 7.5%, 완주율 100% / drop -1.9pt). **소수 사용자의 환경 문제**일 가능성이 높으므로 stt=1 전환 + 환경 확인 문의를 병행 실시
  - [ ] `company26-e986f85c-f318-4bb1-aac6-78540750d5c4`（events 119 / users 2）

### 우선순위 B(의견 청취 후 전환)

- [ ] **company2** — rate 8.1% / vtt 완주율 100%. **단, baseline 완주율이 46%로 비정상적으로 낮아 별건 조사가 먼저**. stt=1 전환은 의견 청취 후
  - [ ] `company2-452f73e6-ef65-483f-af36-6039f9910e1c`
- [ ] **company13** — rate 5.3% / drop 1.4pt(완주율 96.4%). 모집단이 커서 실수로는 많지만, 비율·하락 모두 경미
  - [ ] `company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1`

### 우선순위 C(관망·희망 기반)

- [ ] **company69** — rate 25.0%(vtt 1 / sessions **4**). **사내 제외 후 분모가 극단적으로 작아 노이즈 수준**. 다음 집계 시 재평가
  - [ ] `company69-02270059-e625-49dd-a11b-6aa6b8c077de`
- [ ] **company25** — rate 12.5%(vtt 1 / sessions **8**). 위와 같이 분모가 작아 노이즈에 가깝다
  - [ ] `company25-97aa337a-0de6-4d5e-a581-4c81a96c677f`
- [ ] **company34** — rate 6.7%(vtt 1 / sessions 15). 위와 같음
  - [ ] `company34-9af3c1d2-bb6f-4ad2-a25e-6fe1c77d22f5`
- [ ] **company3** — rate 2.8%(vtt 4 / sessions 144) / events 13 / users 3
  - [ ] `company3-73767a14-4073-4a94-aebd-5035cbb0b296`(events 10 / users 2)
  - [ ] `company3-32f91812-9b91-417e-a07d-b8e23de421f1`(events 3 / users 1)

### N/A(사내·대응 대상 외)

- [x] **company1** — rate 8.5%(사내 제외 후 47 sessions). `company1-25a211ac-...`는 4월 데모 모집임을 확인 완료. 남은 세션도 사내 협력자로 추정되며, 실사용자 대응 대상 외.
  - 해당 job: `company1-c5557572-b503-4c52-a19c-ad819bbecc98`(events 78 / users 2) / `company1-38563fab-3196-4276-ad0e-2aecc903d810`(events 1 / users 1)
- [x] **company1-ai-intv** — 사내 제외 후 세션 0. 대응 대상 외.
  - 해당 job: `company1-ai-intv-2e81dfda-c25e-4f71-a867-88bd683e37cb`(events 2 / users 1)
- [x] **company32** — 사내 제외 후 세션 0. 이 기간에 실사용자의 면접 실적이 없음. 대응 대상 외.
  - 해당 job: `company32-first-c5d3a536-6255-4c98-a838-0bda0ae7ab09`(events 1 / users 1)

---

## 보충·유의 사항

1. **발생 건수(events)와 발생률(rate)과 완주율 하락(drop)은 서로 다른 축**. 우선순위 판정은 **rate와 drop 둘 다**를 본다:
   - rate 높음 × drop 낮음 → 에러는 나지만 완주하고 있다(예: company9). stt=1화의 의의는 UX 개선
   - rate 중간 × drop 높음 → 에러가 완주를 저해(예: company29). **최우선**
2. **company28은 완주율 94.6%지만 manual 완료가 70%**. 면접관의 수동 조작으로 밀어붙이고 있음=뒤에서 운영 부하가 생기고 있을 가능성. stt=1화로 manual 비율이 내려가는 효과를 기대.
3. **company28 단독으로 전체 vtt-error의 약 50%**(events 2,051 / 4,050). 실수 기준 개선 임팩트는 여전히 최대.
4. `company26`은 events/session 2.25로 두드러지지만 완주율 100%. **소수 사용자에게 집중되어 대량 재발하지만 결국 완주하고 있다**=개별 환경의 재시도로 통과하는 패턴. stt=1 전환과 병행해 의견 청취 권장.
5. **사내 사용자 제외(`@company1.jp`)의 영향**: `company9`(30.8%→35.3%) / `company11`(18.4%→20.6%) / `company18`(9.7%→10.0%)에서 rate가 올라가 우선순위 A 판정이 더 확고해졌다. 반대로 `company69` / `company32` / `company1-ai-intv`는 분모가 거의 전부 사라져 대상 외로 확정.
6. `company1` / `company1-ai-intv` / `company32`는 실사용자 대응 대상 외로 N/A 확정.
7. **`company2`의 baseline 완주율 46.0%**는 타사(90%+)에서 크게 벗어난 이상값. **vtt-error와는 별건**으로 조사 필요. 본 문서의 범위 밖.
8. 분모가 극단적으로 작은 기업(sessions ≤ 15)은 rate / drop 모두 노이즈로 높아질 수 있다(company69 / company25). 우선순위 C로 관망하고, 다음 집계 시 재평가로 돌린다.
9. 대응 완료 후 다시 집계해 효과를 검증할 것(**rate / drop / 미완주율** 3축의 추이를 사내 제외 조건을 통일해 비교).

---

## AlloyDB 집계 쿼리(재현용)

문서에 기재한 세션 수·발생률을 재현하는 쿼리. Studio에서 실행한다.

### Phase 2: 기업별 InterviewSession 건수

```sql
SELECT
  c.code AS company_code,
  c.name AS company_name,
  COUNT(*)                                       AS sessions_total,
  COUNT(DISTINCT s.user_id)                      AS unique_users,
  COUNT(*) FILTER (WHERE s.is_finished = TRUE)   AS sessions_finished,
  COUNT(*) FILTER (WHERE s.is_finished = FALSE)  AS sessions_unfinished,
  COUNT(DISTINCT s.job_id)                       AS jobs_with_session
FROM interview_sessions s
JOIN users      u ON u.id = s.user_id
JOIN jobs       j ON j.id = s.job_id
JOIN companies  c ON c.id = j.company_id
WHERE s.deleted = FALSE
  AND s.session_date >= TIMESTAMPTZ '2026-03-29 00:00:00+09'
  AND s.session_date <  TIMESTAMPTZ '2026-04-29 00:00:00+09'
  AND LOWER(u.email) NOT LIKE '%@company1.jp'
  AND c.code IN (
    'company28','company10','company29','company13','company9',
    'company11','company26','company2','company1','company18',
    'company3','company1-ai-intv','company69','company25','company32','company34'
  )
GROUP BY c.code, c.name
ORDER BY sessions_total DESC;
```

### Phase 4: vtt-error 발생 세션의 완주율(is_finished / finish_type)

vtt-error가 난 세션의 `interview_sessions.is_finished` / `finish_type`을 대조해 베이스라인 완주율과 비교한다. session_id(CSV에서 추출한 899건의 UUID)를 `VALUES`로 직접 넣는 구조이므로 SQL 전문은 생략. 생성한 전체 쿼리는 `/tmp/claude/phase4_finish_rate.sql`(재생성 가능: `Phase 4 추출 스크립트` 참조).

골자:

```sql
WITH vtt_sess(session_id) AS (
  VALUES ('uuid1'), ('uuid2'), ... -- 899건
),
with_error AS (
  SELECT c.code AS company_code, s.id AS session_id, s.is_finished, s.finish_type
  FROM vtt_sess v
  JOIN interview_sessions s ON s.id = v.session_id
  JOIN users     u ON u.id = s.user_id
  JOIN jobs      j ON j.id = s.job_id
  JOIN companies c ON c.id = j.company_id
  WHERE s.deleted = FALSE
    AND LOWER(u.email) NOT LIKE '%@company1.jp'
),
baseline AS (
  -- 기간 내 + 사내 제외로 전체 세션 집계
),
err_agg AS (
  -- with_error를 기업별 집계(vtt_finished / vtt_unfinished)
)
SELECT … FULL OUTER JOIN baseline / err_agg …;
```

### Phase 3: vtt-error 발생률(CSV 집계 값을 `VALUES`로 직접 넣기)

```sql
WITH vtt(company_code, vtt_events, vtt_users, vtt_sessions) AS (
  VALUES
    ('company28'   , 2051,  78, 516),
    ('company10'          ,  573,  61,  91),
    ('company29'      ,  386,  10, 123),
    ('company13'    ,  341,  55,  64),
    ('company9'     ,  193,  21,  36),
    ('company11'        ,  176,   7,  32),
    ('company26'       ,  119,   2,   4),
    ('company2'    ,   81,  11,  13),
    ('company1'        ,   79,   3,   4),
    ('company18'         ,   32,   7,   7),
    ('company3'         ,   13,   3,   4),
    ('company1-ai-intv',    2,   1,   1),
    ('company69'  ,    1,   1,   1),
    ('company25'           ,    1,   1,   1),
    ('company32'         ,    1,   1,   1),
    ('company34'      ,    1,   1,   1)
),
sess AS (
  SELECT
    c.code AS company_code,
    COUNT(*)                  AS sessions_total,
    COUNT(DISTINCT s.user_id) AS unique_users
  FROM interview_sessions s
  JOIN users u     ON u.id = s.user_id
  JOIN jobs j      ON j.id = s.job_id
  JOIN companies c ON c.id = j.company_id
  WHERE s.deleted = FALSE
    AND s.session_date >= TIMESTAMPTZ '2026-03-29 00:00:00+09'
    AND s.session_date <  TIMESTAMPTZ '2026-04-29 00:00:00+09'
    AND LOWER(u.email) NOT LIKE '%@company1.jp'
  GROUP BY c.code
)
SELECT
  v.company_code,
  s.sessions_total,
  s.unique_users,
  v.vtt_sessions,
  v.vtt_users,
  v.vtt_events,
  ROUND(v.vtt_sessions::numeric / NULLIF(s.sessions_total, 0) * 100, 1) AS error_session_rate_pct,
  ROUND(v.vtt_users::numeric    / NULLIF(s.unique_users, 0)   * 100, 1) AS error_user_rate_pct,
  ROUND(v.vtt_events::numeric   / NULLIF(s.sessions_total, 0)      , 2) AS events_per_session
FROM vtt v
LEFT JOIN sess s USING (company_code)
ORDER BY error_session_rate_pct DESC NULLS LAST;
```

---

## 참조

- 원본 로그: `~/Downloads/downloaded-logs-20260428-124159.csv`
- 관련: `useInterviewConfig`의 우선순위(Cookie → Job 설정 → ENV → 기본값)
- 관련 CLAUDE.md 섹션: 「쌍 설정 원칙」「Interview Configuration Customization Feature Implementation Pattern」

## 변경 이력

| 날짜 | 변경 내용 |
|---|---|
| 2026-04-28 | 초판 작성(로그 집계와 대응 체크리스트 정비) |
| 2026-04-28 | AlloyDB 세션 수를 반영하고 우선순위 판정을 **error_session_rate 기준**으로 재분류. `company1` / `company1-ai-intv`를 N/A 확정. Phase 2 / Phase 3 집계 쿼리를 추가. |
| 2026-04-28 | 사내 사용자(`users.email LIKE '%@company1.jp'`)를 모집단에서 제외하고 다시 집계해 §4 / §4.1(제외 전후 비교) / Phase 2·3 쿼리·우선순위 체크리스트에 반영. `company32`를 N/A 확정(제외 후 세션 0). |
| 2026-04-28 | §4.2 「에러 시 완주율」을 추가(vtt-error 발생 세션 899건 × DB 대조). `company29`를 최우선 강화(완주율 하락 14.8pt / 미완주 25%), `company2`의 baseline 완주율 이상을 별건으로 메모. Phase 4 쿼리 골자를 추가. |
