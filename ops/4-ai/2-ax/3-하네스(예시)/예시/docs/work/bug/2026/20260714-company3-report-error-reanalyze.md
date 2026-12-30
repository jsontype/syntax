# company3 피드백 리포트의 오류 표시·재분석 후 표시 회복

면접의 피드백 리포트가 오류로 표시되지 않았는데, 재분석(reanalyze)을 실행하자 표시되게 되었다. 원인은 특정되지 않았으며, 보고자로부터 company3_v2의 도착 화면 커스텀에 관한 가설이 제시되었다.

> **익명화에 대해**: 이 문서는 저장소에 보관하므로, 지원자·사내 담당자를 특정할 수 있는 정보(메일 주소·IP 주소·지원자 검색 번호·userId·sessionId 등)를 익명화·일반화했다. `SESSION-A/B/C`는 원 조사의 sessionId에, `담당자-1/2/3`은 원 조사의 email·IP 주소에 각각 대응한다(대응 관계는 이 문서에 포함하지 않는다). 기술적 결론·시계열·건수는 원 조사에서 바꾸지 않았다.

- **발견일**: 2026-07-14
- **대상 기업**: company3 / AP 계열(company3_v2 계열 모집 있음)
- **환경**: production (`https://company.entry-interview.app0-ai.example`)
- **발생 일시**: 2026-07-09T14:32:00+09:00(면접 실시 시작. UTC 2026-07-09 05:32~05:59, JST 14:32~14:59)
- **대상 세션**: `SESSION-A`(company3_v2, 익명화 완료)
- **디바이스**: iPhone(Safari, mobile)
- **표시 오류/증상**: 피드백 리포트가 오류로 표시되지 않았으며, reanalyze 실행 후 표시되게 되었다

**관련 일시 타임라인(로그 역추적으로 판명된 사실. bug-analyst의 사전 조사 결과)**

| 일시(UTC) | 일시(JST) | 사건 |
|---|---|---|
| 2026-07-09 05:32~05:59 | 2026-07-09 14:32~14:59 | 면접 실시 |
| 2026-07-09 07:59~11:48 | 2026-07-09 16:59~20:48 | 면접 후 GCS data_access ERROR 다수 발생(이후 노이즈로 판명) |
| 2026-07-10 10:37 | 2026-07-10 19:37 | web에서 ai-backend `feedback_report/update`로 POST(재분석/제출 계열) |
| 2026-07-10·2026-07-11 | 왼쪽과 동일 | ai-backend(api)가 해당 세션을 재처리 |
| 2026-07-13·2026-07-14 | 왼쪽과 동일 | 리포트 열람·조사 접근 |

---

## 1. 문의 내용(원문·익명화 완료)

> 증상: 면접의 피드백 리포트가 오류로 표시되지 않았는데, 재분석(reanalyze)을 실행했더니 표시되게 되었다. 오류가 났던 원인을 규명하고 싶다.
> 환경: 운영(entry 계열 / app0)
> 기업: company3. company3은 AP 계열 기업이며 company3_v2 계열 모집이 있다.

**보고자 가설(사실이 아니라 가설로 분리해 기재. 분석·검증은 하지 않음)**

> company3_v2 모집은 도착(완료) 화면을 커스텀해 두어, feedback report가 생성되기 전에 리포트를 제출할 수 있게 되어 있을 가능성이 있으며, 그것이 리포트 오류의 원인이 아닌가.

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 보고자(사내, web 경유로 확인) | web 대시보드(interview-logs 화면) | ❌ 피드백 리포트가 오류로 표시되지 않음 |
| 보고자(사내, reanalyze 실행) | web 대시보드에서 재분석 조작 | ✅ 재분석 후에는 표시되게 됨 |

### 2.2 성공/실패의 차이(해당하는 경우)

| | 성공 케이스(재분석 후) | 실패 케이스(최초 표시 시) |
|---|---|---|
| 단말 | 동일(web 대시보드) | 동일(web 대시보드) |
| 네트워크 | 기재 없음 | 기재 없음 |
| 기타 | reanalyze(재분석) 조작 실행 완료 | 면접 실시 직후·reanalyze 미실행 상태 |

---

## 3. 타임라인

### 3.1 참조한 로그 소스

- **증상 카테고리**: 관리 화면 오류(web 리포트 표시) + AI backend 리포트 생성 처리
- **수집 카테고리**: `web`(지원자 프런트 / Cloud Run), `api`(ai-backend / Cloud Run), `web`(관리 화면 / Cloud Run), `job:auto-submission-entry-interview-production`(Cloud Run Job)
- 원시 로그(지원자·사내 담당자를 특정할 수 있는 정보 포함)는 조사 시 로컬의 `.claude/logs/` 아래에 저장해 두었으며, 이 문서·이 PR에는 포함하지 않는다

### 3.2 사용한 쿼리의 종류(sessionId 등은 익명화를 위해 실제 쿼리 값 생략)

- 면접 실시(FE): 대상 sessionId로 전문 검색, 2026-07-09 14:00~21:00 JST
- ai-backend 처리(BE): 대상 sessionId로 전문 검색, 2026-07-09 14:00 JST~2026-07-12 00:00 JST
- web(열람·reanalyze): 대상 sessionId로 전문 검색, 2026-07-10 00:00 JST~2026-07-15 00:00 JST(1000건 상한 때문에 2회로 나눠 수집)
- 영향 범위 파악: sessionId 필터 없이 `reason="Session not found"` / `reason="Dialogue evaluation not found"`로 2026-07-10 하루 전체를 검색(건수 집계 목적)
- 자동 제출 job: 대상 sessionId로 해당 유무 확인

### 3.3 수집한 원시 로그(건수만. 파일 자체는 이 문서·이 PR에 포함하지 않음)

- web: 571건(2026-07-09 14:00~21:00 JST)
- api: 149건(2026-07-09 14:00 JST~2026-07-12 00:00 JST)
- web: 1000건+555건(1000건 상한에 도달해 나눠 수집. 실제 커버 범위 2026-07-10 10:58:37~2026-07-14 18:32:36 JST)
- web(영향 범위 확인용, sessionId 필터 없음): 84건(`reason="Session not found"`) + 56건(`reason="Dialogue evaluation not found"`), 모두 2026-07-10 하루 전체
- job(자동 제출): 0건
- GCS 감사(`storage.objects.get` NOT_FOUND): 178건(bug-analyst가 사전 수집)

합계 원시 로그 2,275건 + 영향 범위 확인용 140건 + GCS 감사 178건 → 추출(대표 행으로 집약 후) 약 60행

### 3.4 추출 타임라인(이 인시던트 관련 항목만·익명화 완료)

**추출 기준**:
- 대상 sessionId(`SESSION-A`)를 포함하는 항목(web / api / web의 각 원시 로그에서)
- 면접 실시 시각(07-09 14:00 JST)~조사 시점(07-14)까지의 범위
- web은 httpRequest 로그와 `jsonPayload.level="AUDIT"`의 조작 로그(상세 조회·PUT/POST 전송 등)를 대상으로 함. 같은 밀리초에 다발하는 동일 내용의 반복(폴링)은 대표 행+건수로 집약

| 시각(JST) | 시각(UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|---|
| 2026-07-09 14:32:11 | 05:32:11 | FE | `GET /interview/mobile/custom/company3_v2/SESSION-A 200` | 면접 화면 최초 접근. iPhone mobile, ats_integration=ats3 |
| 2026-07-09 14:32:16 | 05:32:16 | FE | `vh_speaking_start`(면접 대화 시작) | |
| 2026-07-09 14:34:10.120 | 05:34:10 | FE (ERROR) | `dialogue-request-error` error="Network Error", turn=2, attempt=1/3, url=`/api/ai-backend/api/interview_response/`, statusCode=0 | severity=ERROR. iPhone/mobile |
| 2026-07-09 14:37:44.492 | 05:37:44 | FE (ERROR) | `dialogue-request-error` error="Network Error", turn=4, attempt=1/3, url=`/api/ai-backend/api/interview_response/`, statusCode=0 | severity=ERROR |
| 2026-07-09 14:32:16~14:58:34 | 05:32:16~05:58:34 | BE | `Successfully saved content to gs://.../transcriptions/...-dialogue` 등, 대화 턴마다 계속 저장(ERROR 없음, 전부 INFO) | api 로그의 이번 세션분(99건)은 이 구간에서 종료 |
| 2026-07-09 14:59:26.161 | 05:59:26 | FE | `exit-confirm-click` interviewElapsedTime=27:03 | |
| 2026-07-09 14:59:50.790 | 05:59:50 | FE | `exit-confirm-click` interviewElapsedTime=27:06(두 번째 클릭) | |
| 2026-07-09 14:59:44~15:01:09 | 05:59:44~06:01:09 | FE | `GET /api/interview-report/SESSION-A/interview-summary/report-status`를 **43회 연속 폴링**, 모두 `200 OK`·responseSize=382바이트로 일정 | 면접 종료 직후의 도착 화면이 리포트 상태를 반복 확인(company3_v2 커스텀 화면의 동작) |
| 2026-07-09 15:01:11.763 | 06:01:11 | FE | `POST /api/action-logs 200` | |
| 2026-07-09 15:03:11.825 | 06:03:11 | FE | `GET /api/auth/session 200` | web 로그에서 이번 세션의 마지막 항목(이후 07-09 21:00 JST까지 이번 세션 관련 web 로그 없음) |
| 2026-07-09 16:59~20:48 | 07:59~11:48 | GCS-AUDIT | `storage.objects.get` NOT_FOUND가 178건(마커 파일 존재 확인의 헛방. report 생성 실패의 직접 흔적은 아님, bug-analyst 사전 조사 완료) | 전개는 생략 |
| (07-09 15:03 ~ 07-10 10:58 사이) | | — | api / web 로그 모두 이번 세션에 관한 처리 항목 없음(약 20시간의 공백) | api 로그의 다음 항목은 07-10 10:28 UTC(다음 행) |
| 2026-07-10 10:58:49.251 | 01:58:49 | CWEB (AUDIT) | `상세 조회 세션 평가` **실패 404** reason="Session not found". 담당자-1, referer=`.../company-report/custom/company3_v2/SESSION-A` | web 로그에서 이 sessionId에 관한 최초 항목 |
| 2026-07-10 13:11:59~13:12:07 | 04:11:59~04:12:07 | CWEB (AUDIT) | `상세 조회 세션 평가`/`대화 평가` **실패 404**(reason="Session not found"/"Dialogue evaluation not found") 총 6건. 담당자-2 | |
| 2026-07-10 14:03:07~14:03:14 | 05:03:07~05:03:14 | CWEB (AUDIT) | 같은 종류의 실패 404 총 7건. 담당자-3(메일 기록 없음) | |
| 2026-07-10 19:27:20~19:37:13 | 10:27:20~10:37:13 | CWEB (AUDIT) | 같은 종류의 실패 404(Session not found / Dialogue evaluation not found)가 단속적으로 다수 발생. 담당자-4(~19:32경)→담당자-5(19:34 이후) | 5~30초 간격의 폴링으로 추측되는 재시도 패턴 |
| 2026-07-10 19:28:06.930~19:28:15.182 | 10:28:06~10:28:15 | CWEB→BE | `PUT /api/ai-backend/api/interview_summary/update` 308→200(담당자-4) / BE 쪽: `[PERFORMANCE] API Starting interview summary update` → LLM 처리 7.95초 → 리포트 행 생성, Total 8.11초에 완료(ERROR 없음) | 1번째 interview_summary/update 호출 |
| 2026-07-10 19:29:42.026~19:29:50.019 | 10:29:42~10:29:50 | CWEB→BE | 위와 같은 것 2번째. `PUT .../interview_summary/update` 200(담당자-4) / BE: Total 7.99초에 완료(ERROR 없음) | |
| 2026-07-10 19:37:21.686~19:37:44.131 | 10:37:21~10:37:44 | CWEB→BE | `POST /api/ai-backend/api/feedback_report/update` 308→200(담당자-5) / BE: `[PERFORMANCE] API Starting feedback report update` → GCS에 intermediate result를 5회 저장 → `dialogue_text_log`에서 analysis 저장 → API 응답 시간 **22.37초**에 완료. **stderr/ERROR 항목 없음(해당 오류 없음)** | 머리말에 기재한 「web에서의 POST(19:37 JST)」와 일치. reanalyze 실행에 해당하는 처리로 추측되지만, 이는 사실의 기록이며 API 호출의 의도(reanalyze 버튼 조작인지 자동 처리인지)는 로그만으로는 확정할 수 없음 |
| 2026-07-10 19:37:47.845 | 10:37:47 | CWEB (AUDIT) | `상세 조회 대화 평가` **성공 200**(담당자-5) | feedback_report/update 완료 후 처음으로 성공한 상세 조회 |
| 2026-07-10 19:38:02.942~19:38:11.133 | 10:38:02~10:38:11 | CWEB→BE | `PUT .../interview_summary/update` 200(담당자-5) / BE: Total 8.14초에 완료(ERROR 없음) | feedback_report/update 완료 직후 자동으로 다시 호출된 3번째 interview_summary/update |
| 2026-07-10 19:38:25.177 | 10:38:25 | CWEB (AUDIT) | `상세 조회 면접 서머리` **성공 200**(담당자-5) | |
| 2026-07-10 19:40:05.376 | 10:40:05 | CWEB (AUDIT) | `상세 조회 세션 평가` **성공 200**(담당자-5) | 「Session not found」 오류가 해소 |
| 2026-07-10 19:40:46.648~19:40:46.853 | 10:40:46 | CWEB (AUDIT) | `상세 조회 세션 평가` **실패 404** reason="Session evaluation not found for the specified state"가 6건(`상세 조회 면접 서머리`의 성공과 혼재) | 과도적인 부정합. 19:43 이후로는 미발생 |
| 2026-07-10 19:43:13 이후~2026-07-14 18:32:36 | 10:43:13~09:32:36(07-14) | CWEB (AUDIT) | 이후 관측된 모든 AUDIT 항목(212건)은 **성공 200/202뿐**이며 실패(404 등)는 0건 | 열람 접근은 07-10(담당자-4/5), 07-11 15:19~15:20 JST(담당자-5, `PUT interview_summary/update` 재실행), 07-13 09:31 JST·09:48 JST(담당자-1/6), 07-14 18:14 JST(담당자-3, 보고자 원문의 URL과 일치) |
| 2026-07-11 15:19:40~15:20:11 | 06:19:40~06:20:11 | CWEB→BE | `상세 조회` 다수 성공 후 `PUT .../interview_summary/update` 200(담당자-5) / BE: Total 4.75초에 완료(ERROR 없음) | |
| (job:auto-submission 확인) | 2026-07-10 09:00~20:00 JST | — | `auto-submission-entry-interview-production` job 로그에 이번 세션에 대한 언급은 **0건** | 해당 없음 |

**영향 범위(건수 집계. 원인 분석이 아님)**:

| 대상 | 기간 | 건수 | 대상 세션 수 |
|---|---|---|---|
| reason="Session not found" | 2026-07-10 하루 전체(web, sessionId 필터 없음) | 84건 | 3세션(`SESSION-A`=이 건, `SESSION-B`=company3의 다른 세션, `SESSION-C`=company24) |
| reason="Dialogue evaluation not found" | 위와 같음 | 56건 | 위와 같은 3세션 |

보충 사실:
- `SESSION-B`(company3)는 referer가 `jobs/company3-.../dashboard/interview-logs`(표준 대시보드 경유)이며, 이 건(`SESSION-A`)의 `company-report/custom/company3_v2/...`(커스텀 도착 화면 경유)와는 다른 루트에서 같은 종류의 오류가 발생했다
- `SESSION-C`(company24)도 마찬가지로 `jobs/company24-.../dashboard/interview-logs`(표준 대시보드 경유)

### 3.5 Gantt / 시퀀스 다이어그램

```mermaid
sequenceDiagram
    participant CWEB as web
    participant BE as ai-backend (api)
    participant GCS as GCS datalake

    Note over CWEB,BE: 2026-07-10 19:27~19:37 JST（10:27~10:37 UTC）

    CWEB->>CWEB: 상세 조회(세션 평가/대화 평가) 실패 404 단속적 다발（폴링）
    CWEB->>BE: PUT interview_summary/update (19:28:06)
    BE->>GCS: 세션 데이터 조회
    BE-->>CWEB: 200 OK (Total 8.11s)
    CWEB->>BE: PUT interview_summary/update (19:29:42)
    BE-->>CWEB: 200 OK (Total 7.99s)
    CWEB->>BE: POST feedback_report/update (19:37:21)
    BE->>GCS: intermediate result 저장 x5
    BE->>GCS: analysis 저장
    BE-->>CWEB: 200 OK (Total 22.37s, 19:37:44)
    CWEB->>CWEB: 상세 조회(대화 평가) 성공 200 (19:37:47)
    CWEB->>BE: PUT interview_summary/update (19:38:02, 자동 재실행)
    BE-->>CWEB: 200 OK (Total 8.14s)
    CWEB->>CWEB: 상세 조회(면접 서머리) 성공 200 (19:38:25)
    CWEB->>CWEB: 상세 조회(세션 평가) 성공 200 (19:40:05)
    Note over CWEB: 19:40:46에 "Session evaluation not found for the specified state" 6건（과도적, 19:43 이후는 0건）
    Note over CWEB,BE: 이후（19:43~07-14 18:32）는 AUDIT 실패 0건
```

---

## 4. 확정 사실 / 미확정 사항(Phase 2 정리)

원인 분석·보고자 가설의 검증은 포함하지 않는다(그것은 Phase 3의 담당). 여기서는 로그로 뒷받침된 사실과 추가 조사가 필요한 사항을 분리한다.

### 4.1 확정 사실(로그 뒷받침 있음)

1. **면접은 2026-07-09에 정상 완료됐다**. 14:32 JST에 company3_v2 커스텀 도착 화면(`/interview/mobile/custom/company3_v2/...`, iPhone mobile, ats_integration=ats3)에서 시작했고, 대화는 14:32~14:59, 14:59:26에 `exit-confirm-click`(interviewElapsedTime=27:03)으로 종료. api(BE)는 각 대화 턴을 14:58:34 JST까지 GCS에 저장했으며, 이 구간에 BE의 ERROR는 없다.
2. **면접 중 FE 쪽에서 `dialogue-request-error`(Network Error / statusCode=0)가 turn=2(14:34:10)와 turn=4(14:37:44)에서 발생**(각 attempt=1/3). 다만 면접 자체는 끝까지 진행되어 완료됐다.
3. **면접 종료 직후 company3_v2 도착 화면이 `interview-summary/report-status`를 43회 연속 폴링**(14:59:44~15:01:09, 모두 200·responseSize=382바이트로 일정).
4. **면접 종료(07-09 15:03 JST)부터 07-10 10:58 JST까지 약 20시간 동안 해당 세션에 대한 BE 처리 항목이 존재하지 않는다**. 이 사이에 `interview_summary/update`도 `feedback_report/update`도 한 번도 실행되지 않았다. `auto-submission` job에도 해당 세션에 대한 언급은 0건.
5. **최초 리포트 표시 실패의 실체는 web의 404**. 07-10 10:58 JST~19:37 JST 사이에 web이 `상세 조회 세션 평가`/`대화 평가`를 실행할 때마다 404(reason="Session not found" / "Dialogue evaluation not found")를 계속 반환했다. 열람·재시도는 여러 사내 담당자·여러 접속원에서 발생.
6. **07-10 19:28·19:29에 `interview_summary/update`(PUT)가 2회 성공**(각 8초 전후, BE ERROR 없음)했지만, 이후에도 상세 조회 404는 이어졌다.
7. **07-10 19:37:21~19:37:44에 `feedback_report/update`(POST, 308→200)가 실행되어 22.37초에 정상 완료**(BE stderr/ERROR 해당 없음. GCS로의 intermediate result 저장 5회·analysis 저장을 동반). **이 완료 직후(19:37:47)부터 `상세 조회`가 성공으로 바뀌었다**. 19:38에 `interview_summary/update`가 이어지고 19:40:05에 `세션 평가` 조회도 성공. 19:40:46에 과도적인 404가 6건 나온 뒤 **19:43 JST 이후 07-14 18:32 JST까지 web의 실패(404 등)는 0건**.
8. **리포트 표시 회복은 `feedback_report/update` 완료와 시간적으로 일치한다**(인과의 기전 = 왜 회복됐는지는 코드 조사 = Phase 3가 필요. 여기서는 시계열상 일치만 사실로 기록).
9. **같은 종류의 404는 해당 세션 고유의 것이 아니다**. 07-10 하루 전체에서 reason="Session not found" 84건 / "Dialogue evaluation not found" 56건이며, 대상은 3세션(이 건 company3, 다른 company3 세션, company24). 그중 2건은 표준 대시보드(`.../dashboard/interview-logs`) 경유이므로 **company3_v2 커스텀 도착 화면 고유의 현상이 아니다**.
10. **07-09 오후의 GCS `storage.objects.get` NOT_FOUND 178건은 `.git`/`.jj`/`pyvenv.cfg`/`conda-meta`/`.gitignore` 등 마커 파일 존재 확인의 헛방**이며, 리포트 생성 실패의 직접 흔적이 아니다(디렉터리 트리 탐색 도구에서 나온 것으로 보이는 노이즈).

### 4.2 미확정 사항(Phase 3에서 조사 필요)

1. **최초 리포트 생성이 애초에 「실행되지 않은」 것인지 「실행됐지만 실패한」 것인지**. 면접 완료(07-09)~07-10 10:58 사이에 생성 처리의 흔적이 전혀 없다(확정 사실 4). 면접 완료 시 자동으로 리포트 생성/서머리 생성이 트리거되는 상정인지, 그 상정한 처리가 어디에서 기동될 예정이었는지는 코드 조사가 필요하다.
2. **404 「Session not found」/「Dialogue evaluation not found」의 기술적 의미**. 평가 데이터가 미생성인지, 생성됐지만 참조 키가 불일치하는지, 영속화되지 않은 것인지. web → ai-backend의 참조 경로와 데이터 생성 경로의 대조가 필요하다.
3. **`feedback_report/update` 실행으로 표시가 회복된 기전**. 19:28/19:29의 `interview_summary/update` 성공으로는 404가 해소되지 않았고, 19:37의 `feedback_report/update` 완료 후에 해소됐다. 두 처리가 생성/참조하는 데이터의 차이를 특정해야 한다(Phase 3).
4. **보고자가 말하는 「reanalyze(재분석)」가 어느 조작/엔드포인트에 대응하는가**. 후보는 `feedback_report/update`(POST)와 `interview_summary/update`(PUT). web의 어느 버튼 조작이 어느 엔드포인트를 호출하는지(그리고 19:28/19:37의 각 호출이 수동 조작인지 자동 처리인지)는 로그만으로는 의도를 확정할 수 없어 UI/코드 쪽 확인이 필요하다.
5. **면접 중 turn=2/4의 Network Error(확정 사실 2)가 리포트 생성에 필요한 데이터 결손과 관계가 있는지 여부**. 관계 유무는 코드 조사가 필요하다(현시점에서는 시계열상의 별개 사건으로 기록만 한다).
6. **report-status 폴링이 반환하던 382바이트 고정 응답의 내용**(어떤 상태를 나타냈는가). 페이로드 본문은 디코딩하지 않았다.

### 4.3 보고자 가설의 취급

보고자 가설(company3_v2의 커스텀 도착 화면이 생성 전 제출을 허용하며, 그것이 리포트 오류의 원인)은 §1에 분리해 기재했다. **확정 사실 9의 「같은 종류의 404가 표준 대시보드 경유의 다른 세션에서도 발생」은 이 가설을 그대로 채택하면 설명하기 어려운 사실**이지만, 가설의 성립 여부 판정은 Phase 3(코드 조사)에 맡긴다. 여기서는 사실 제시에 그친다.

---

## 5. 원인 분석(Phase 3)

### 5.1 DB 확인 결과(2026-07-14, 운영 AlloyDB에서 쿼리 실행)

| 대상 | 결과 |
|---|---|
| `SESSION-A` feedback_reports | **created_at = 2026-07-10 19:37:44**(= `feedback_report/update` 완료 시각). dialogue_evaluations·session_evaluations(5 state)도 모두 같은 시각에 생성. **7/9에 생성된 행·논리 삭제 행은 존재하지 않는다** |
| `SESSION-A` interview_reports | BE 로그의 report_id와 일치(**BE 로그의 report_id는 interview_reports.id**). created_at=7/11 15:20. 옛 report_id의 행은 현존하지 않음 → `interview_summary/update`는 interview_reports+summaries를 새로 만든다(옛 행은 남지 않음) |
| `SESSION-A` 제출·ATS3 | report_submission_state=**submitted**, ats_sync_status=**success**, ats_synced_at=**7/11 15:30**. → 제출·ATS3 전송은 리포트 생성 「후」이며 정상 |
| `SESSION-B`(company3 별건) | **is_finished=false**(면접 미완료, 7/10 09:45-09:49). feedback/interview 계열 레코드 없음. → 미완료 세션의 열람 404이며 이 건과는 별개 사건 |
| `SESSION-C`(company24) | is_finished=true(7/1 완료, trial 루트)이지만 **feedback_reports / interview_reports가 현재도 존재하지 않음** → 미복구 상태의 생성 누락 |

### 5.2 확정한 원인 체인(이 건)

1. **면접 종료 시 FE는 생성 API 4개를 발행했다**(7/9 05:59:50.747-748 UTC): `feedback_report/generate/`·`interview_summary/`·`quality-monitor/quality/`·`concatenate_videos/`.
2. **4개 모두 308 응답으로 끝났고, 리다이렉트 대상으로의 재전송이 Cloud Run에 도달하지 않았다**. 시각·URL을 좁힌 재수집으로 필터 누락 가능성은 배제 완료.
3. **308은 모든 세션에 공통된 상태**: 7/9 하루 전체에서 `feedback_report/generate/`(슬래시 있음)=308이 63건, `generate`(슬래시 없음)=200이 62건. **짝이 맞지 않는 것은 이 건 1건뿐**(이후 최근 1주간·생성 358세션 규모로 다시 계측해도 짝이 맞지 않는 308은 이 건 1건뿐이며 발생률 약 0.28%).
   - 기전: OpenAPI 생성 클라이언트(`src/types/typescript-axios/api.ts`)가 FastAPI에서 유래한 끝 슬래시 있는 경로를 호출 → Next.js(`trailingSlash` 미설정=false)가 308로 슬래시 제거 URL로 리다이렉트 → 통상은 브라우저가 자동 추종해 catch-all 프록시(`src/app/api/(ai-backend)/ai-backend/[...path]/route.ts`) 경유로 BE에 도달.
4. 이 건의 단말(iPhone Safari)은 면접 중에도 `dialogue-request-error`(Network Error, statusCode=0)를 2회 냈으며, **308 추종 재전송이 회선 사정으로 유실됐다**고 판단(report-status 폴링 GET은 계속됐으므로 완전 단절은 아님. POST 재전송만 4개 모두 소실).
5. 생성 호출은 fire-and-forget(`use-request-feedback-analytics.hook.ts`, `.catch()`로 로그만·재시도 없음·서버 쪽 폴백 없음)이므로, 실패가 감지되지 않고 **20시간 동안 「미생성」 상태로 방치**됐다.
6. web의 「상세 조회 세션 평가/대화 평가」 404(Session not found / Dialogue evaluation not found)는 **feedback_reports·dialogue_evaluations·session_evaluations 부재의 증상**. 7/10 19:28/19:29의 `interview_summary/update`는 interview_reports/interview_summaries 쪽만 생성하므로 404가 해소되지 않았고, **19:37의 `feedback_report/update`가 feedback_reports 일체를 생성한 시점에 해소**됐다(DB created_at과 AUDIT의 성공 전환 19:37:47이 일치).

### 5.3 보고자 가설의 판정

**기각**. 「company3_v2 커스텀 도착 화면이 생성 전 제출을 허용한다」는 가설에 대해,
- 제출(submitted)·ATS3 동기화는 7/11 15:30 = 리포트 생성 후이며, 생성 전 제출은 발생하지 않았다
- 제출 UI는 selectedSessionId 초기화가 리포트 생성 완료 후이므로 생성 전에는 실질적으로 누를 수 없는 구조
- 같은 날의 같은 종류 404는 「면접 미완료 세션의 열람」(`SESSION-B`)과 「표준 trial 루트의 생성 누락」(`SESSION-C`)에서도 발생했으며, 커스텀 도착 화면 고유의 것이 아니다

### 5.4 미해결 파생 과제

- **`SESSION-C`(company24, 7/1 면접)는 생성 API 군이 FE에서 발행된 흔적조차 없는, 다른 기전의 생성 누락**(report-status 폴링뿐이고 generate 계열 POST가 0건). 현재도 리포트 미생성 → **복구(재분석) 필요 + 별도 원인 조사**.
- 「is_finished=true인데 feedback_reports 부재」인 세션의 전수 검출(생성 누락의 상시 감지)은 미실시.

### 5.5 수정 방침 후보

| # | 방침 | 규모 | 효과 |
|---|---|---|---|
| A | 생성 계열 호출의 308 홉 해소(클라이언트 URL 정규화) | S | 「리다이렉트 추종 실패」라는 고장 모드 자체를 없앤다. 이 건 유형의 재발 방지. **PR #4918로 실시** |
| B | 면접 종료 시 생성 계열 4개 호출에 재시도(dialogue-request와 마찬가지로 attempt=3) + 실패 시 로그 강화 | M | 일시적 네트워크 단절에 대한 내성. company24형(미발행)에는 무효 |
| C | 서버 쪽 생성 누락 감지·자동 재생성(is_finished=true이면서 feedback_reports 부재를 정기 감지) | L | 기전을 불문하고 전수 구제. company24형도 커버. 미착수 |
| 운용 | `SESSION-C`의 재분석 실시 + 기존 생성 누락 재고 조사 SQL 실행 | 즉시 | 미복구 세션 해소. 미착수 |

### 5.6 「왜 이 1건만 추종에 실패했는가」의 분석(UA·타이밍 집계)

**OS·브라우저 계통 차이는 없다**(7/9 하루 전체의 generate 125건을 UA×status로 집계):

| UA | 308 | 200(추종) |
|---|---|---|
| iPhone iOS 18_7 / Safari(이 건과 완전히 동일한 UA) | 9 | **8**(결손은 이 건뿐) |
| 그 밖의 iPhone(iOS 18_1/18_2/26_2/26_5, CriOS/GSA 포함) | 5 | 5 |
| Windows Edge/Chrome·Mac Chrome·Android | 44 | 44 |

→ 이 건과 동일한 iOS·Safari 버전에서도 다른 지원자는 모두 추종에 성공했으며, **「iPhone이라서」「특정 OS라서」가 아니다**.

**타이밍상의 지견**:
- 성공 사례의 308→200 추종 소요 시간은 44~88ms
- 이 건은 308 수신(05:59:50.747)의 **43ms 후(05:59:50.790)에 `exit-confirm-click`(2번째)**이 기록되어 있다
- 같은 순간(.747~.748)에 발행된 POST 4개가 **한꺼번에** 추종 소실. 반면 직후의 report-status 폴링(GET)은 05:59:50.762 이후에도 계속 성공

**해석(최유력 가설·단말 쪽 사건이므로 단정 불가)**: 308 홉이 만드는 「리다이렉트 수신→재전송」의 수십 ms 틈 사이에, 클릭에서 비롯한 화면 전환·렌더링(또는 순간적인 회선 이벤트)이 끼어들어 in-flight 상태의 POST 추종 4개가 중단된 race condition. 같은 단말은 면접 중에도 Network Error×2를 냈으므로 불안정 요소의 방증은 있으나, GET 폴링은 계속됐으므로 영구적인 회선 단절은 아니다. **1홉으로 끝났다면 이 틈 자체가 존재하지 않았다**(대책 A의 근거. PR #4918로 대응 완료).
