# 20260514 company18 vtt-error 영향 범위 조사

> **개인정보 취급에 관하여**: 본 문서는 사내에서 참조하는 운영 기록이므로 학생 성명·이메일 주소·대학명·user_id(UUID)·session_id(UUID)·리포트 URL 등 개인 특정으로 이어지는 정보는 기재하지 않는다. 필요한 특정 정보는 별도로 AlloyDB Studio에서 취득한다.

## 개요

company18(COMPANY18 소프트웨어)의 운영 면접에서 Edge / Chrome의 특정 버전에서 음성 인식(Web Speech API)의 `network` 에러가 발생해 전사가 불안정해지는 현상의 영향 범위를 정리한다.

| 항목 | 값 |
|---|---|
| 집계 실시일 | 2026-05-14 ~ 2026-05-15 |
| 로그 집계 기간 | 2026-02-14 ~ 2026-05-14(최근 약 3개월) |
| 대상 로그 | `jsonPayload.action_type = "vtt-error"` AND `jsonPayload.company_code = "company18"` |
| 대상 환경 | production(app2-entry-interview-prod / web-entry-interview-production) |
| 대응 상황 | **2026-05-14에 `interviewUrl`을 `?stt=1`이 붙은 URL로 전환 완료**(commit `2129fad6d`) |

---

## 0. 원인(Chromium 147/148 기반 브라우저에서 재현성 높게 발생하는 현상)

### 0.1 근본 원인

**Microsoft Edge / Google Chrome의 v147 / v148(Chromium 147 / 148 기반)에서의 Web Speech API(`webkitSpeechRecognition`) 결함**. 브라우저에서 음성 인식 서버로의 통신이 일정 간격으로 `network` 에러를 반환한다.

**다만 Chromium 147 / 148을 쓰는 「모두」에게 반드시 발생하는 것은 아니다**. 같은 Edge/147을 써도 로그상 events 건수의 폭이 1건~128건으로 넓고, 전사에 실해가 없는 경우도 있다. 마이너 버전(Chrome은 v101 이후 `User-Agent Reduction`으로 로그에 `Chrome/147.0.0.0`으로 고정 표시되어 실제 마이너 번호를 판별할 수 없음), OS 상태, 확장 프로그램, 하드웨어 가속 설정 등 여러 요인의 조합으로 재현성이 결정되는 스펙트럼 현상이다.

- 2026년 4월 후반 이후 Edge / Chrome 자동 업데이트로 147·148이 롤아웃 → 같은 시기에 발생 수 급증
- 과거에도 Edge v134(2025/3)에서 같은 현상이 발생해 브라우저 벤더 측이 수정 버전(134.0.3124.68)을 릴리스한 실적 있음 → **브라우저 벤더 측 서버 통신 로직의 문제인 것이 확정적**
- 업계의 같은 현상 보고:
    - [Microsoft Tech Community: "Web Speech API stopped working on Edge starting with v.134"(2025-03)](https://techcommunity.microsoft.com/discussions/edgeinsiderdiscussions/web-speech-api-stopped-working-on-edge-starting-with-v-134/4391156) — Edge v134에서 발생한 과거 사례. Microsoft 공식이 수정 버전(134.0.3124.68)을 릴리스해 수습한 실적 있음
    - [Microsoft Tech Community: "Web Speech API not working in Edge v.147"(2026-04 이후)](https://techcommunity.microsoft.com/discussions/edgeinsiderdiscussions/web-speech-api-not-working-in-edge-v-147/4514880) — 이번 v147 / v148 현상. 여러 지역에서 같은 보고가 있으며 Microsoft 미대응(2026-05-15 시점)

### 0.2 자사 데이터의 뒷받침

5월 vtt-error를 전 기업에서 집계한 결과, company18 외의 여러 기업에서도 Chromium 147 / 148 기반 브라우저에서 발생하고 있음을 확인했다.

| 기업 | events | Edge/147 | Edge/148 | Chrome/147 | 비고 |
|---|---:|---:|---:|---:|---|
| company18 | 408 | 305 | 102 | 1 | Edge 147 / 148 중심 |
| company3 | 202 | 48 | 7 | 147 | Chrome/147이 주류. 다만 유니크 5명 중 1명이 127 events 점유 |
| company11 | 137 | 110 | 27 | 0 | Edge 147 중심 |
| company2 | 106 | 103 | 1 | 2 | Edge 147 중심 |
| company32 | 80 | 7 | 73 | 0 | **Edge 148 중심** |
| company30 | 59 | 34 | 25 | 0 | Edge 147 + 148 |

→ 브라우저 버전 전반의 공통 현상이지만 「같은 버전을 쓰는 모두에게 발생하는」 성질이 아니라 **개인 환경과의 조합으로 발현하는** 스펙트럼이다. Edge는 발현율이 높고 Chrome은 낮은 경향.

### 0.3 검증 포인트 정리

| 검증 포인트 | 결과 |
|---|---|
| 네트워크 비의존성 | 같은 세션 안에 여러 IP(사용자가 에러 다이얼로그를 보고 네트워크 전환·새로고침을 한 결과) → **전환 후에도 재발이 계속됨**. QA 환경(사내 NW·VPN 없음)에서도 Edge v148에서 복수의 network error를 재현 |
| 타이밍 비의존성 | 같은 분 안에 여러 user가 발생한 케이스 없음, 각 user는 **23~48초 간격으로 주기적으로 에러** → 서버 전체 혼잡이 아니라 항상적인 브라우저 측 통신 문제 |
| 학교 VPN 가설 | **부정**. QA 환경에서도 재현되므로 특정 NW 경로 의존이 아님 |
| 단말 하드웨어 상성 | **한정적으로 긍정**. Chromium 147/148에서도 정상 동작하는 환경이 있으며(사내 검증에서 Chrome 147/148로 문제없이 실시한 케이스 있음), 브라우저 단독 요인이 아니라 **마이너 버전 × OS × 설정 × HW 조합에 의존** |

### 0.4 자사의 대응

`?stt=1` 쿼리 파라미터를 부여해 프론트엔드의 음성 인식 경로를 **Web Speech API**(브라우저 표준·Google 서버 직결)에서 **GCP Cloud Speech-to-Text API**(자사 서버 경유)로 전환했다. 브라우저 구현에 의존하지 않는 경로로 바뀌므로 이 현상의 영향을 구조적으로 회피할 수 있다.

company18은 2026-05-14에 전환 완료(commit `2129fad6d`).

---

## 1. 결함 내용

### 1.1 무슨 일이 일어났는가

브라우저 표준 음성 인식 기능(Web Speech API / `webkitSpeechRecognition`)이 면접 중에 일정 간격으로 에러를 반환하는 현상.

- 에러 종류: 전 건 `network`(브라우저 ⇔ 음성 인식 서버 간 통신 실패)
- 자사의 Cloud Run / 인프라는 정상 가동(요청 처리는 모두 200 응답·저지연)

### 1.2 사용자가 본 동작

1. 면접 중에 「네트워크 에러」 다이얼로그가 표시된다
2. 다이얼로그를 닫으면 음성 인식이 재초기화되어 면접을 재개할 수 있다
3. **에러가 빈발하는 사용자는 다이얼로그를 보고 네트워크 전환이나 화면 새로고침을 하는 경우가 있으며, 그 결과 리로드 후 면접 흐름이 영향을 받아 심층 질문이 장기화**하기도 한다

### 1.3 발생 조건(company18 로그 기준)

- 디바이스: 전 건 desktop / Windows(`platform=Win32`)
- 브라우저: 특정 버전에 집중
    - Edge 147: 308건(73.3%)
    - Edge 148: 102건(24.3%)
    - Edge 146: 9건(2.1%)
    - Chrome 147: 1건(0.2%)

스마트폰·태블릿·기타 브라우저에서는 발생하지 않았다.

---

## 2. 급증 경위(시계열)

### 2.1 월별 건수

| 월 | events | sessions | users | 주요 브라우저 |
|---|---:|---:|---:|---|
| 2026-02 | 0 | 0 | 0 | — |
| 2026-03 | 0 | 0 | 0 | — |
| 2026-04 | 141 | 6 | 5 | Edge 147 (131) / Edge 146 (9) / Chrome 147 (1) |
| 2026-05 | 279 | 7 | 5 | Edge 147 (177) / Edge 148 (102) |

→ Microsoft Edge 자동 업데이트(146 → 147 → 148)와 동기화되어 급증.

### 2.2 집중 발생일

company18의 420건 중 약 97%가 아래 3일에 집중됐다.

| 일자 | events | sessions | 비고 |
|---|---:|---:|---|
| 2026-04-29 | 129 | 3 | 사용자 1명이 단독 세션에서 42분간 123건 |
| 2026-05-01 | 124 | 4 | 사용자 4명에게 집중 |
| 2026-05-10 | 155 | 3 | 사용자 2명에게 집중 |

그 외의 날(4/17·4/24·4/26)은 산발적(1~9건).

---

## 3. 영향을 받은 학생(9명·익명화)

### 3.1 학생별 상황 요약

사내 제외 후 영향 학생 9명(동명 계정 통합 완료)의 전사 결과. **학생 A~I는 익명화를 위한 식별자**.

| ID | events | sessions | 주요 발생일 | 브라우저 | 전사 | 기존 문의 |
|---|---:|---:|---|---|---|---|
| A | 84 | 2 | 2026-05-10 | Edge/148 | 이상 추정(미확인) | ✓ 5/11 리셋 대응 완료 |
| B | 49 | 1 | 2026-05-01 | Edge/147 | **이상**(확인 완료) | — |
| C-1 | 67 | 2 | 2026-05-01 | Edge/147 | 이상 추정(미확인) | ✓ 5/11 리셋 대응 완료 |
| C-2 | 8 | 1 | 2026-05-01 | Edge/147 | 이상 추정(미확인) | C와 동명의 다른 계정 |
| D | 1 | 1 | 2026-04-24 | Edge/147 | 정상(확인 완료) | — |
| E | 9 | 1 | 2026-04-17 | Edge/146 | 정상(확인 완료) | — |
| F | 2 | 1 | 2026-04-26 | Edge/147 | 정상일 가능성 높음 | ✓ 4/27 음성 인식 에러 보고 → 이번 건의 시작점 |
| G | 128 | 2 | 2026-04-29 | Edge/147 | **이상**(확인 완료) | — |
| H | 1 | 1 | 2026-04-29 | Chrome/147 | 정상(확인 완료) | — |
| I | 71 | 1 | 2026-05-10 | Edge/147→148 | **이상**(고객사 지적과 일치) | ✓ 5/14 전사 문의 → **이번 건의 시작점** |

→ **events 49건 이상이면 전사에 누락, 9건 이하면 실해 없음**이라는 임계값이 관측됐다.

### 3.2 전사 이상 상황 요약

| 구분 | 인원 | 식별자 |
|---|---:|---|
| 전사에 이상 있음 / 확인 완료 / 고객사 인지 | 1명 | I(5/14 문의 당사자) |
| 전사에 이상 있음 / 확인 완료 / 고객사 미인지 | **2명** | **B / G** |
| 전사에 이상이 있다고 추정 / 미확인 / 고객사 인지 | 2명 | A / C(이미 리셋 대응 완료) |
| 전사 정상 / 고객사 미인지 | 3명 | D / E / H |
| 전사 정상일 가능성 높음 / 고객사 인지 | 1명 | F(events 2건뿐) |
| **합계** | **9명** | |

### 3.3 세션별 에러 발생 간격

이상 다발(events 49+) 사용자는 모두 23~48초의 주기적 간격으로 에러가 발생했다.

| 사용자 | events | 지속 시간 | 평균 간격 | exit-confirm-click |
|---|---:|---|---:|---|
| G | 128 | 42분 19초 | 23.9초 | — |
| A | 84 | 58분(합계) | 42.1초 | ✓ |
| I | 71 | 35분 13초 | 30.2초 | ✓ |
| C | 75 | 343분(합계) | 312.2초(중단 포함) | ✓ |
| B | 49 | 38분 50초 | 48.5초 | — |

→ 사용자는 이탈하지 않고 면접을 계속했으며 최종적으로 면접은 완료됐다(exit-confirm-click 또는 면접 완료 액션으로 확인).

---

## 4. 모집단 개산(응시자 수)

- 4/28까지의 모집단(PR #3833 § 4에서 확정 완료): **58명 / 70세션**(사내 `@company1.jp` 제외 후·AlloyDB 확정)
- 4/29~5/14 추가분(HTTP LB 로그에서 session_id를 추출해 개산): **약 28명 / 약 36세션**(사내 제외 추정)
- **전체 기간(5/14 시점)**: **약 86명 / 약 106세션**

모집단 대비 비율:
- 영향 사용자: **9명 / 약 86명 ≈ 10.5%**
- 영향 세션: 13건 / 약 106건 ≈ 12.3%

---

## 5. 대응 상황

### 5.1 실시 완료

- **2026-05-14**: 브랜치 `chore/company18-stt1`(commit `2129fad6d`)에서 company18의 `interviewUrl`에 `?stt=1`을 부여
    - production / development의 jobs.json을 갱신
- master data sync를 경유해 운영에 반영 완료

### 5.2 전환 효과

`?stt=1` 부여로 프론트엔드의 음성 인식 경로가 **Web Speech API(브라우저 표준)**에서 **GCP Cloud Speech-to-Text API**(자사 서버 경유)로 전환된다.

- 브라우저 버전에 의존하는 `network` 에러는 구조적으로 발생하지 않는다
- **에러 다이얼로그 자체가 표시되지 않게 되므로** 학생이 네트워크 전환·새로고침을 할 동기도 사라지고, 결과적으로 「같은 질문의 반복(심층 질문 장기화)」도 크게 억제된다

### 5.3 기존 문의와의 정합

| 문의일 | 학생(익명 ID) | 내용 | 본 조사와의 관계 |
|---|---|---|---|
| 4/27 | F | AI 면접 동영상이 에러로 확인되지 않음 | ✓ vtt-error 9명에 포함 |
| 5/11 | A | 상한 횟수 리셋 요청 | ✓ vtt-error 9명에 포함 |
| 5/11 | C | 상한 횟수 리셋 요청 | ✓ vtt-error 9명에 포함(동명 계정 2개) |
| 5/11 | (다른 학생) | 동영상이 49초밖에 없음 | ✗ **동영상 청크 파손으로 별개 현상**(vtt-error 해당 없음) |
| 5/12 | I | 동영상이 중간부터 시작됨 | ✗ **동영상 청크 번호 리셋 문제로 별개 현상** |
| 5/14 | I | 08:40경의 전사가 누락 | ✓ **이번 5/14 문의의 시작점**. 이 현상의 영향 그 자체 |

---

## 6. 이메일 답변(최종판·대외 송부용)

서두·말미의 사과, 결함 설명, 영향 범위, 대응 안내, 시스템 측 개선 검토(리로드 시 동작 / 답변 종료 발화의 인식)를 포함한다. 최종판 본문은 별도 기록(개인 성명이 포함되므로 본 문서에는 인용하지 않는다).

이메일 답변에 포함한 요소:
- 결함 내용(브라우저의 특정 버전에서 재현성 높게 발생)
- 「같은 질문의 반복」은 이 현상으로 인한 리로드로 심층 질문이 장기화한 것이 원인
- 응시자 86명 중 9명(10.5%)이 경험, 그중 고객사 인지 4명·미인지 5명(그중 전사 이상 2명·정상 3명)
- 이상 2명은 다이얼로그 표시 10회 이상, 정상 3명은 1~2회 정도
- 다른 방식의 음성 인식 경로로 전환 완료, 오늘 이후 새 응시자에게는 이 현상이 발생하지 않음
- 시스템 측에서 별도로 리로드 시 동작 / 답변 종료 발화의 인식 / 심층 질문 장기화의 개선을 검토
- 학생에게 안내할 경우에는 「면접 중에 새로고침·네트워크 전환 조작을 하지 않는다」, 「응답이 늦다고 느끼면 『以上です(이상입니다)』라고 말한다」 두 가지를 보충

---

## 7. 보충: AlloyDB 확인용 쿼리(재현 가능한 형태)

### 7.1 기간 내 총 세션·사용자 수(사내 제외)

```sql
SELECT
  c.code AS company_code,
  COUNT(*) AS sessions_total,
  COUNT(DISTINCT s.user_id) AS unique_users,
  COUNT(*) FILTER (WHERE s.is_finished = TRUE) AS sessions_finished
FROM interview_sessions s
JOIN users u ON u.id = s.user_id
JOIN jobs j ON j.id = s.job_id
JOIN companies c ON c.id = j.company_id
WHERE s.deleted = FALSE
  AND s.session_date >= TIMESTAMPTZ '2026-03-29 00:00:00+09'
  AND s.session_date <  TIMESTAMPTZ '2026-05-15 00:00:00+09'
  AND LOWER(u.email) NOT LIKE '%@company1.jp'
  AND c.code = 'company18'
GROUP BY c.code;
```

### 7.2 영향을 받은 학생의 특정 정보 취득(운영자만)

vtt-error의 각 세션·사용자 ID는 운영 로그(Cloud Logging)에서 취득하고, 이를 user_id의 `IN` 절에 넣어 아래 쿼리로 AlloyDB Studio에서 개인 특정 정보를 조회한다. **개별 운영 시에만 실행하고 결과는 본 문서에 옮겨 적지 않는다**.

```sql
SELECT
  u.id,
  u.email,
  u.name_kanji,
  u.name_kana,
  u.university,
  ja.applicant_id
FROM users u
LEFT JOIN job_applicants ja
  ON ja.user_id = u.id
  AND ja.job_id = (SELECT id FROM jobs WHERE code = '<job_code>')
  AND ja.deleted = FALSE
WHERE u.id IN ('<user_id_1>', '<user_id_2>', ...)
ORDER BY u.name_kana;
```

### 7.3 응시 / 리포트 URL 조립

- 학생용 응시 URL: `https://app.entry-interview.app0.example/interview/custom/company18/<session_id>`
- 기업용 리포트 URL: `https://app.entry-interview.app0.example/company-report/<session_id>`

`session_id`는 Cloud Logging(`jsonPayload.path`에서 정규식 추출) 또는 AlloyDB의 `interview_sessions.id`에서 취득한다.

---

## 8. 관련 리소스

### 사내

- PR #3833: `docs/vtt-error-stt1-rollout-plan` — 전사 공통 롤아웃 계획
- `docs/work/bug/2026/20260326-vtt-network-error-speech-recognition.md` — vtt-error의 근본 원인 구분(과거 조사)
- 본 대응 커밋: `2129fad6d` — `chore: company18의 interviewUrl에 stt=1 부여(production/development)`
- 관련: `useInterviewConfig`의 우선순위(Cookie → Job 설정 → ENV → 기본값)
- 관련 CLAUDE.md 섹션: 「페어 설정의 원칙」, "Interview Configuration Customization Feature Implementation Pattern"

### 외부 참고(업계 현상의 뒷받침)

- [Microsoft Tech Community: "Web Speech API stopped working on Edge starting with v.134"](https://techcommunity.microsoft.com/discussions/edgeinsiderdiscussions/web-speech-api-stopped-working-on-edge-starting-with-v-134/4391156) — 2025-03에 Edge v134에서 발생한 과거 사례. Microsoft가 수정 버전(134.0.3124.68)을 릴리스해 수습 완료. **브라우저 벤더 측 통신 로직에 기인한 버그라는 근거**로 참조
- [Microsoft Tech Community: "Web Speech API not working in Edge v.147"](https://techcommunity.microsoft.com/discussions/edgeinsiderdiscussions/web-speech-api-not-working-in-edge-v-147/4514880) — 2026-04 이후 각 지역에서 보고되고 있는 이번 v147 / v148 현상의 포럼 스레드. Microsoft의 공식 대응은 2026-05-15 시점에 없음

---

## 변경 이력

| 일자 | 변경 내용 |
|---|---|
| 2026-05-14 | 초판 작성 |
| 2026-05-14 | Cloud Logging을 직접 검색해 재집계(420건 / 9명 / 약 10.5%) |
| 2026-05-14 | 응시자·문의 대조, 전사 육안 확인 결과를 반영 |
| 2026-05-15 | Microsoft Tech Community 등에서 브라우저 버전에 의존하는 업계 공통 현상임을 확인, §0을 신설 |
| 2026-05-15 | company3의 Chrome/147은 1명이 127 events를 점유한 것으로 판명, 「Chromium 147/148 × 개인 환경의 스펙트럼 현상」으로 정리 |
| 2026-05-15 | 이메일 본문을 인사 담당자용으로 간소화, 분위기를 고려해 사과 표현 추가, 리로드로 인한 심층 질문 장기화 설명을 본래 원인(다이얼로그 → 리로드 → 흐름 장기화)으로 정정, 시스템 측 개선 검토(리로드 시 동작 / 답변 종료 발화)와 학생 안내 보충(새로고침하지 않기 / 「以上です(이상입니다)」 발화)을 추가 |
| 2026-05-15 | **개인정보를 완전히 삭제한 형태로 재작성**(학생 성명·이메일·대학·user_id·session_id·리포트 URL을 모두 삭제하고 A~I의 익명 식별자로 치환). AlloyDB Studio용 쿼리는 운영 시 개별 취득하는 형태로 정리 |
| 2026-05-15 | Microsoft Tech Community의 관련 스레드(Edge v134 과거 사례 / Edge v147 이번 사례)를 §0.1과 §8 외부 참고에 추가 |
