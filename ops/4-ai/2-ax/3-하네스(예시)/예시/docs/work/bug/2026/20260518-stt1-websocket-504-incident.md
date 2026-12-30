# 20260518 ?stt=1 경로의 WebSocket 504 인시던트

> **개인정보 취급**: 학생 성명·이메일·대학명·user_id·session_id 등의 개인 특정 정보는 본 문서에 기재하지 않는다. 필요에 따라 별도로 AlloyDB Studio에서 취득한다.

## 개요

| 항목 | 값 |
|---|---|
| 발생일 | 2026-05-18 |
| 영향 시간 | **08:13 ~ 12:01 JST**(약 3시간 48분) |
| 원인 릴리스 반영 완료 | 2026-05-18 **08:13 JST**(Cloud Build 시작 07:39 + 소요 34분 14초) |
| 수정 릴리스 반영 완료 | 2026-05-18 **12:01 JST**(Cloud Build 시작 11:38 + 소요 22분 59초) |
| 환경 | production(`app2-entry-interview-prod`) |
| 카테고리 | 릴리스에 기인한 운영 결함(음성 인식 경로의 도달성 문제) |
| 직접 영향을 받은 사외 학생 | **1명**(company11 응시자) |
| 감지 경로 | 릴리스 후 동작 확인 시 내부에서 발견, 사외 문의 없음 |

---

## 1. 증상

`?stt=1`이 붙은 URL로 면접을 시작한 사용자의 브라우저에서 음성 인식용 WebSocket 접속 요청이 **504 Gateway Timeout**을 반환해 WebSocket이 아예 수립되지 않았다. 결과적으로 다음과 같이 됐다.

- 학생의 발화가 전혀 전사되지 않아 리포트의 지원자 발화란이 **「…。」**만으로 채워진다
- AI 면접관은 「답변을 얻지 못했다」는 전제로 섹션을 진행하므로 대화로서 성립하지 않는다
- `is_finished=true / finish_type=manual`로 형식상으로는 세션이 종료된다

HTTP LB 로그에는 다음과 같은 형태로 기록:

```
GET https://api.entry-interview.app0.example/ws/speech_recognition/stream  -> 504
```

---

## 2. 원인

### 2.1 직접 원인

`?stt=1` 경로의 음성 인식 구현에서 WebSocket 접속 대상이 **`api.` 서브도메인 직결**을 가리키고 있었다.

```typescript
// 수정 전 (PR #4013에서 수정)
const apiHost = currentHost.replace(/^app\./, 'api.');
wsUrl = `${protocol}//${apiHost}`;
// → wss://api.entry-interview.app0.example/ws/speech_recognition/stream
```

운영 환경에서는 **`api.entry-interview.app0.example`에서 WebSocket을 종단하는 경로가 준비되어 있지 않아**, LB / Cloud Run까지 도달하지 못해 504를 반환했다.

### 2.2 배경

- 개발·스테이징 환경(`development.app2.app0-dev.example`)에서는 이미 「프론트엔드 도메인 경유(외부 LB의 `path_matcher`에서 `/v2/ws/*` / `/ws/*`를 backend로 보냄)」 방식으로 동작 확인이 되어 있었다
- 운영에서도 똑같이 동작할 것으로 상정했으나 `api.` 서브도메인의 WebSocket 종단 구성이 운영에는 없어, 운영 특유의 구성 차이로 처음 표면화됐다
- 운영 상당 구성에서의 WebSocket 경로 동작 확인이 **롤아웃 전에 실시되지 않았다**

---

## 3. 영향 범위

### 3.1 확정된 사외 영향 학생

| 구분 | 건수 |
|---|---:|
| 영향 기간(08:13~12:01)에 `?stt=1` 경로로 응시를 시작한 사외 학생(@company1.jp 제외 후) | **1명** |
| 같은 기간의 사내 테스트 IP 유래 세션(company1.jp 사용자) | 10세션 정도 |
| 504 발생 IP(HTTP LB 로그) | 일본 IP 4개 호스트(그중 학생 1명분, 사내 검증 3개 호스트분) |

→ 해당 사외 학생 1명은 응시 중에 전사가 취득되지 않아 리포트가 공란 상태. `finish_type=manual`로 완료 처리.

### 3.2 stt=1이 적용되어 있던 기업(영향 대상 범위)

릴리스 시점에 운영 DB의 `jobs.interview_url`에 `?stt=1`이 부여되어 있던 **12 jobs / 9개 기업**:

- company28, company29, company26, company11, company18, company9, company10 (4 jobs), company30, company13

이 중 실제로 영향 기간 내(08:13~12:01)에 사외 학생이 응시를 시작한 곳은 company11뿐이며, 첫 504 관측은 09:17 JST였다.

---

## 4. 타임라인(JST)

| 시각 (JST) | 이벤트 |
|---|---|
| 07:39 | 원인 릴리스의 Cloud Build 시작(`?stt=1` 경로의 WebSocket 접속 대상을 「`api.` 서브도메인 직결」로 한 구현 포함) |
| **08:13** | 원인 릴리스 반영 완료(Cloud Build 소요 34분 14초)→ 운영이 문제 있는 버전으로 전환됨 |
| **09:17** | 사외 학생이 company11의 `?stt=1`이 붙은 URL로 응시 시작 → WebSocket 접속이 504 → **전사 불가 상태로 면접이 진행** |
| **09:17 직후** | HTTP LB 로그에서 504 발생을 감지 |
| 09:17~ | 운영 DB의 `jobs.interview_url`에서 `?stt=1`을 일괄 롤백(12 jobs / 9개 기업). 구 Web Speech API 경로로 되돌림 |
| 10:30경 | WebSocket 접속 대상을 프론트엔드 도메인 경유(외부 LB의 `path_matcher` 경유)로 바꾸는 수정을 구현, PR #4013(v2/stt만)을 머지 |
| 11:38 | 수정 릴리스의 Cloud Build 시작(PR #4014로 전 hook에 전개) |
| **12:01** | 수정 릴리스 반영 완료(Cloud Build 소요 22분 59초)→ 이 현상이 구조적으로 해소 |
| 12:01 이후 | 복원용 쿼리 절차서 정비(PR #4016), `?stt=1` 재부여 준비 |

참고: Cloud Build 이력 — <https://console.cloud.google.com/cloud-build/builds;region=asia-northeast1?project=app2-entry-interview-prod>

---

## 5. 대응

### 5.1 1차 대응(영향 차단)

- 운영 DB의 `jobs.interview_url`에서 `?stt=1`을 일괄 삭제해 신규 응시자의 `?stt=1` 경로 사용을 중지
- SQL은 절차서 `docs/work/bug/2026/20260518-stt1-rollback-queries.md` §A 참조(BEGIN / ROLLBACK 구조로 실행)

### 5.2 항구 대응(수정 릴리스)

- **PR #4013** — `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts`의 WebSocket 접속 대상을 「`api.` 서브도메인 직결」→「프론트엔드 도메인 경유」로 변경
- **PR #4014** — 같은 수정을 `interview-screen-mobile`, `v1/stt`, `v2/ap`, `v2/mobile-ap`, `v2/mobile`, `v2/stt`의 **총 6개 hook**에 전개

### 5.3 복원 대응

- 수정 릴리스 반영 후 `?stt=1`을 12 jobs에 재부여하는 SQL을 절차서화(PR #4016 / `docs/work/bug/2026/20260518-stt1-rollback-queries.md` §B)
- master data sync가 실행되면 jobs.json이 진실로 취급되어 상태가 되돌아가므로 jobs.json 쪽도 별도 PR로 동기화한다

### 5.4 개별 영향자 대응

해당 1명(company11의 사외 응시자)에 대해:

- 응시 횟수 상한 확인: `interviewLimit: null`(무제한)→ 재응시 가능
- 고객사(company11 측)에 선제적 상황 보고 + 재응시 안내 요청
- 개인 특정 정보·리포트 URL은 별도로 CS를 경유해 공유

---

## 6. 재발 방지책

| 과제 | 대책 |
|---|---|
| 운영 특유의 WebSocket 경로 구성(`api.` 서브도메인 미대응)을 사전에 파악하지 못함 | 릴리스 전 체크리스트에 「운영 상당 구성에서의 WebSocket 접속 확인」 추가 |
| 개발·스테이징에서 동작 확인했으나 운영 특유의 차이(LB 구성)를 알아차리지 못함 | 스테이징 환경을 운영 상당의 LB / DNS 구성에 가깝게 하거나 운영 한정 Smoke Test를 정비 |
| 영향 발생 시 감지가 「로그 육안 확인」에 의존해 시간이 걸림 | `/ws/speech_recognition/stream` 계열의 504를 Sentry / Cloud Monitoring 알림 대상에 추가 |
| `?stt=1` 전환 대상 기업의 롤백이 수동 SQL이라 복잡했음 | 같은 롤아웃을 단계화(카나리아 기업 1곳에서 운영 동작 확인 → 전사 전개)하는 흐름으로 고침 |
| stt=1 경로에서는 프론트에서 action_log를 내보내지 않아 서버 측 로그에서 user_id를 역추적해야 했음 | stt=1 경로에서도 `vtt-error` 상당의 action_log를 출력(user_id / session_id 포함) |

---

## 7. 관련 리소스

### 사내

- `docs/work/bug/2026/20260518-stt1-rollback-queries.md` — 운영 DB 롤백 / 재부여 쿼리 절차서(PR #4016)
- `docs/work/bug/2026/20260514-company18-vtt-error-investigation.md` — `?stt=1` 전환의 계기가 된 company18 vtt-error 조사
- PR #3833: `docs/vtt-error-stt1-rollout-plan` — 전사 공통 stt=1 전환 계획
- PR #4013: WebSocket 접속 대상을 frontend 도메인 경유로 변경(v2/stt)
- PR #4014: 위 변경을 mobile / v1 / v2 전 hook에 전개
- PR #4016: 운영 DB 롤백 / 재부여 쿼리 절차서

### 영향자 특정(개인정보이므로 별도 취득)

```sql
-- 504 발생 IP에서 세션을 특정하고 @company1.jp를 제외해 사외 학생을 추출
SELECT
  s.id AS session_id, s.user_id, u.email, u.name_kanji, u.name_kana,
  c.code AS company_code, s.session_date, s.is_finished, s.finish_type
FROM interview_sessions s
JOIN users u ON u.id = s.user_id
JOIN jobs j ON j.id = s.job_id
JOIN companies c ON c.id = j.company_id
WHERE s.id::text IN ('<session_id_from_HTTP_LB_logs>')
  AND s.deleted = FALSE
  AND LOWER(u.email) NOT LIKE '%@company1.jp'
ORDER BY s.session_date;
```

session_id는 HTTP LB 로그(`httpRequest.requestUrl =~ "/interview/custom/<company>/<session_id>"`)에서 추출.

---

## 변경 이력

| 일자 | 변경 내용 |
|---|---|
| 2026-05-18 | 초판 작성(인시던트 발생 당일 기록) |
| 2026-05-18 | Cloud Build 이력에서 정확한 릴리스 반영 시각을 반영. **원인 릴리스 반영 08:13 / 수정 릴리스 반영 12:01 JST**(영향 시간 약 3시간 48분)로 갱신. 타임라인에 07:39 / 11:38의 Cloud Build 시작 시각도 추가 기재. |
