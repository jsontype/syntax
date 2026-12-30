# 접속 체크 결과의 저장·표시 조사

작성일: 2026-09-10
최종 갱신: 2026-10-23
상태: 완료

## 이 파일의 역할

AI 면접의 면접 전 체크 결과를 기업 측·CS에 보여 주기 위해, 현재 어디까지 구현·저장되어 있는지, 기존 로그에 무엇이 남아 있는지, 참조 구현(app0 Web 면접)이 무엇을 어떻게 저장·표시하는지를 정리한다.

- 하류: `discussion/2026/20260910-connection-check-log.md`
- 관련: `docs/quality/20260705_interview-blocker-map.md`(NET-03「면접 전 접속 체크」)

## 목적과 범위

밝혀야 할 것.

1. app1-frontend의 면접 전 체크 4개 화면(browser / camera / mic / speaker)이 판정과 결과 전송을 어디까지 갖추고 있는지
2. AI 면접 측에 통신 체크 자산이 있는지, 영속화되어 있는지
3. web의 면담 로그 목록의 구조·데이터 취득 경로·권한
4. app0 Web 면접(live / workspace)의 접속 로그가 무엇을 DB에 저장하고, 상태와 에러 문구를 어떻게 만드는지
5. CS용 리포트 테이블(dbt)의 만듦새와 갱신 빈도, 기존 action-log에 접속 체크 결과가 어디까지 남아 있는지

대상 외: 품질 모니터링(quality_monitors)의 표시 설계(§5에 사실만 기록), 지원자용 UI의 개선안.

조사 시점: app1-frontend `main`(2026-09-10은 59c241ad6, §1·§10·§11은 2026-10-22의 d9a68627d), web은 `~/vh/app1/services/web`, 참조 구현은 `~/vh/app0-live-interview`(2026-10-12의 main 53ddda0)와 `~/vh/app0-workspace`.

## 결론

- 면접 전 체크 4개 화면 중 합격 여부 판정이 있는 것은 browser뿐이다. camera / mic / speaker는 권한을 거부해도 통과할 수 있고, 결과는 어디에도 전송되지 않는다(console 출력만)
- 통신 체크는 `/diagnostics`에 구현되어 있지만 면접 플로에서는 도달할 수 없고, 결과는 클립보드 복사뿐이다. DL 속도 계측은 계측 방법에 결함이 있다
- AlloyDB에는 받아 둘 테이블이 없고, `interview_sessions` 행은 ai-backend가 첫 대화 턴에서 INSERT하므로 체크를 실행하는 시점에는 존재하지 않는다
- app0 live는 `live_connection_checks`의 항목별 JSONB에 PATCH 부분 병합으로 저장하고, 접속 상태와 에러 내용은 저장하지 않고 읽을 때 집약 SQL로 도출한다. 속도는 GCS 서명 URL에 대한 1MB PUT/GET으로 계측한다
- workspace의 접속 로그 화면은 Live System API의 프록시이며 자체 저장은 하지 않는다
- 다만 camera / mic 확인 화면의 미리보기는 취득 성공 여부와 예외 이름을, speaker 확인 화면은 출력 장치 전환 성공 여부를 이미 진단 로그로 action-log에 내보내고 있어 BigQuery에 남아 있다(§11)
- CS용 리포트 테이블은 1행 = 1면접 세션이며, 운영의 dbt는 매일 06:30 JST에 1번만 실행된다(§10)

## 사실

### 1. app1-frontend의 면접 전 체크 4개 화면

플로는 `config-check → browser-check → camera-check → mic-check → speaker-check → select-interviewer`.

- 합격 여부 판정이 있는 것은 browser뿐이다. `src/components/contents/interview-setup/browser-check/browser-check.tsx:91-199` — 블랙리스트(`mac/arm/edge`·`windows/arm/edge`), Chrome 이외는 NG, Brave는 NG. 모바일·태블릿·iOS는 무조건 OK(`:174-178`). 판정 결과는 `console.log`(`:163-165`)뿐이고 서버 전송은 없다
- camera: `src/components/features/device-check/hooks/use-camera-check.hook.ts:102`에서 `getUserMedia({video:true})`를 취득해 바로 정지하지만, 실패해도 `console.warn`(`:106`)으로 열거를 계속해 「다음으로」로 통과할 수 있다. 열거 실패도 `console.error`(`:128`)뿐이다(hook은 2026-10 시점에 `features/device-check/hooks/`로 이동 완료)
- mic: `src/components/features/device-check/hooks/use-mic-check.hook.ts`는 `enumerateDevices`의 audioinput 열거와 Web Speech API 대응 판정(`:67-68`)뿐이다. **이 hook 자체는 `getUserMedia`를 호출하지 않는다**
- mic-check 화면에는 `VideoBox`가 배치되어 있고(`src/components/contents/interview-setup/mic-check/mic-check.tsx:57`), `VideoBox`는 `shouldCaptureAudio` 기본값 `true`로 `getUserMedia({video, audio})`를 실행한다(`src/components/shared/video-box/video-box.tsx:74`, `:145-148`). 즉 **마이크 권한 프롬프트는 mic-check 화면에서 이미 표시되고 있다**
- speaker: `src/components/features/device-check/hooks/use-speaker-check.hook.ts`는 `setSinkId` 대응 판정(`:130`)과 테스트음 재생·RMS 표시. **자동 판정은 없고, 테스트음을 재생하지 않아도 「다음으로」를 누를 수 있다**. iOS만 `getUserMedia({audio:true})`를 유지(`:212`)
- 4개 화면의 hook에는 판정 결과를 보내는 `logAction` 호출이 없다. 전송되는 것은 `usePageTransitionLogger`의 페이지 전환 로그뿐이고, `browser_info`는 세션 첫 회에만 첨부된다(`src/hooks/use-page-transition-logger.hook.ts:35-36`, `:61`, `:93-96`)
- 진단 로그는 다른 경로로 나가고 있다(§11)

### 2. 통신 체크 자산(/diagnostics)

- 페이지 `src/app/diagnostics/page.tsx`, 본체 `src/components/contents/diagnostics/diagnostics.tsx`(825행). 계측은 `src/utils/browser-info.ts`에 집약
- `testWebSocket()`(`:885-950`)은 동일 오리진의 **`/api/backend/ws/speech_recognition/stream`(운영의 STT WebSocket 그 자체)** 에 접속해 `onopen`에서 바로 close한다. 타임아웃 10초
- `measureDownloadSpeed()`(`:554-585`)는 `/favicon.png`를 1회 fetch한다. `public/favicon.png`는 약 1.2 KB ≈ 9,600 bit이므로, 임계값 good > 5 Mbps를 만족하려면 소요 시간이 1.9 ms 미만이어야 한다. 실제 네트워크의 RTT로는 만족할 수 없어 **사실상 전원이 poor가 된다**
- `/diagnostics`는 면접 플로에서 링크되어 있지 않다(`grep '/diagnostics'`에 걸리는 것은 `page.tsx`·`index.ts`·`contact-us.tsx:17`뿐). 결과 출력은 `navigator.clipboard.writeText`(`diagnostics.tsx:465`)뿐이고, fetch / POST / action-log 전송은 없다
- 로드맵상으로는 `NET-03 | 학내 VPN·기업 프록시에 의한 WS 차단(면접 전 접속 체크 구상)| 미착수`(`docs/quality/20260705_interview-blocker-map.md:114`, `:136`)

### 3. app1-frontend의 저장 경로와 DB

- action-logs API는 `src/app/api/action-logs/route.ts`. `process.stdout.write`(`:185`)로 Cloud Logging에 내보내고, BigQuery 싱크(`app2_entry_interview_action_logs`)로 흘러간다. `metadata`는 임의 필드를 통과시킨다(`:31`, `:178`). 인증은 선택 사항(`:84-85`)
- CSRF 제외는 `/api/action-logs` 1개뿐(`src/middleware/csrf-guard.ts:10`). 로컬은 `REACT_APP_ENV === 'local'`로 건너뛴다
- `prisma/schema.prisma`(1435행)에 접속 체크·단말 정보 테이블은 없다. `grep -i "userAgent|user_agent|browser|device"` 결과는 0건. DB는 AlloyDB(PostgreSQL) 단일
- `InterviewSession`(`:271-308`)에 범용 metadata 열은 없다. `sections`는 면접 구성용 JSONB
- `interview_sessions`의 INSERT는 app1-frontend에 존재하지 않고(`prisma.interviewSession.create`는 시드 외 0건), ai-backend의 `app/services/session_manager.py:75` `save_session()`이 `POST /api/v1/interview_response`의 BackgroundTasks로서 **첫 대화 턴에서** 행을 만든다
- sessionId는 `src/components/contents/interview-setup/check-job-state/check-job-state.tsx:40`의 `uuidv4()`로 확정되어 면접 화면으로 push된다. 이 시점에는 `interview_sessions` 행이 존재하지 않는다
- `user_interview_counts`의 증가는 시작 버튼을 누를 때(`interview-limit-confirmation-modal.tsx:132`)이며, 면접에 도달하지 못해도 소비된다
- browser-check가 NG이면 화면은 막다른 길이 된다(Chrome 다운로드 안내만 있고 진행 불가, `browser-check.tsx:252-272`). 이 지원자에게는 `interview_sessions` 행이 영영 만들어지지 않는다
- 단말 정보 수집은 `src/utils/browser-info.ts`. `BrowserInfo`(`:25-42`)에 `userAgent / browser / browserVersion / os / features / cpu / architecture / bitness / platform / platformVersion / hardwareConcurrency / deviceMemory / gpuRenderer`
- Redis의 장치 선택 키는 `hashEmail(session?.user?.email ?? '')`(`use-camera-check.hook.ts:61` 외). email이 빈 문자열이면 전원이 같은 해시가 된다

### 4. 모집마다 체크 실시 집합이 다르다

- `camera-check.tsx:99`에 「건너뛰기」 버튼이 있고, `handleSkip`은 `select-interviewer`로 직행해 mic / speaker를 건너뛴다
- `interviewSetupUrl`로 플로 입구를 바꿀 수 있다. 예: `prisma/seeds/production/company-job-data.ts:791`(company2)은 `/interview-setup/tutorial/camera-check`에서 시작하는데, tutorial판 camera-check는 `tutorial/select-interviewer`로 직행하므로 camera만 실시된다
- DB 기반 루트 플랜(`job_route_urls`, `use-entry-controller.hook.ts:105-138`)이 순서를 덮어쓴다. camera-check / mic-check는 `tryRoutePlanNext()`를 호출하지 않는다

### 5. web(면담 로그 목록)

- Prisma를 직접 읽는 BFF(`src/libs/prisma.ts`). schema는 `~/vh/app1/sh/sync-app1-frontend.sh`로 app1-frontend에서 cp되며, 스크립트는 **app1-frontend가 `main`일 때만 실행할 수 있다**(`:16-21`)
- 면담 로그는 부모 행(지원자) + 자식 행(세션)의 아코디언. 열 구성은 `src/components/features/interview-logs/interview-logs-table.tsx:41-50`의 `COLUMNS`(colgroup / colSpan의 단일 진실 공급원). 자식 행은 `src/components/shared/user-interview-log/user-interview-log.tsx`
- 부모 행의 모집단은 2026-09-28 이후 「대상 모집의 회차(채용 플로의 세션 `user_recruitment_flow_sessions` 또는 채용 플로에 연결되지 않은 면접)를 가진 사용자」(`users/route.ts`의 `buildHasInterviewAttemptCondition`). 자식 행도 면접 세션이 아니라 회차 단위다. 회차는 입장할 때 만들어지므로 면접까지 진행하지 않은 회차도 행이 된다
- 같은 route는 두 갈래로 분기한다. 제출 상황 필터가 유효할 때는 `skip/take` 없이 `prisma.user.findMany`한 뒤 JS 쪽에서 필터·정렬·페이징(전건 in-memory). 무효일 때는 raw SQL의 CTE로 `LIMIT/OFFSET`
- 부모 행의 대표 세션 선택은 `src/utils/interview-log.ts`의 `getRepresentativeReport`(priority `submitted > planned > declined`)
- 자식 행은 펼칠 때 사용자 1명당 API 호출 1번(`hooks/use-get-user-sessions.hook.ts`). 자식 API(`users/[userId]/route.ts`)는 `interviewReports`에 `deleted: false`를 붙이지 않는다
- CSV는 별도 구현(`src/libs/interview-logs.server.ts` + `src/configs/csv-export/interview-logs.ts`). row-per-session이고 페이징 없음
- RBAC는 `src/libs/role-permission.ts`(새 페이지 기본값 HR_STAFF 이상, API GET 기본값 EVALUATOR). 다만 `src/middleware/api-auth-guard.ts:54`는 **유효한 OAuth session cookie가 있으면 역할 판정·테넌트 대조 전에 return한다**
- `/api/interview-sessions/{id}/…`는 전방 일치 정규식(`api-auth-guard.ts:23`)으로 share token GET을 통과시킨다
- 모든 route가 `withAuditLog`로 감사 로그를 남긴다(`src/types/audit-log.ts`에 항목 정의)
- `companies.feature_plan` / `feature_package` 테이블은 존재한다(migration `20260802120000_add_company_feature_plan_and_package`). 한편 `src/libs/feature-gate.ts`의 `isFeatureAccessible`은 전사 공통 고정 UUID를 `?access_code=`로 클라이언트 판정만 하며, 서버 측 가드는 없다
- 접속 체크·단말 정보에 해당하는 테이블·열은 web의 schema에도 존재하지 않는다. `src/utils/device-detection.ts`는 항상 false를 반환하는 스텁

### 6. app0 live(app0-live-interview)의 저장 실체

- 테이블은 `services/app0_db/models/live_connection_checks.py`의 `live_connection_checks`. 열은 `tenant_id` / `live_interview_history_id` / `bundle_id`(이력 안에서 유일한 브라우저 세션 ID)/ `live_channel_id` / `connection_id`와, **항목별 JSONB**인 `browser_result` / `speaker_result` / `mic_result` / `camera_result` / `upload_result` / `download_result` / `connection_result` / `os_result` / `hardware_info`
- 쓰기는 `services/api/app/api/v2/candidate/connection_checks/connection_checks_func/update_connection_check.py`(기업 측은 `v2/company/connection_checks/`. 2026-09 시점의 v1 `api/v1/live_connection_checks/`는 삭제 완료). `merge_result_dict`(`:34-59`)가 **새 페이로드의 None이 아닌 필드만 기존 JSONB에 덮어쓰는** 부분 병합이라, 각 화면은 자기 항목만 보낼 수 있다. 기존 레코드가 없으면 만든다(`:98-105`)
- 페이로드 타입은 `services/api/app/api/v2/candidate/connection_checks/schemas.py`. `ConnectionCheckResultPayload{is_error, message}`를 기본으로, `DeviceCheckResultPayload{+device_label, device_id}`, `BrowserCheckResultPayload{+browser_name, browser_version}`, `OSCheckResultPayload{+os_name, os_version}`, `SpeedCheckResultPayload{+speed}`, `HardwareInfoPayload{cpu_architecture, cpu_cores, memory_gb, gpu_renderer …}`
- 읽기는 `services/api/app/api/v2/company/jobs/conn_func/connection_logs.py`의 집약 SQL 1개(`_CONNECTION_LOGS_SQL`, `:71-221`). `browser_bundles`를 모집단으로 해서 `live_participants`에서 `has_sora`를, `live_connection_checks`에서 항목별 미해소 플래그와 메시지를 집약한다
  - 미해소 에러 = `COALESCE(bool_and((camera_result->>'is_error')::boolean), false)`. **같은 bundle의 모든 레코드가 is_error일 때만 true**(나중에 성공하면 해소된다)
  - `error_message` = 미해소 항목의 message를 `created_at` 오름차순으로 `string_agg`(항목 안)하고, 7개 항목을 `CONCAT_WS(' / ')`로 결합(`:187-199`). Python 쪽에서 1000자로 자른다(`:333-340`)
  - 상태는 `_determine_status`(`:352-370`): Sora 입장 성립(`connection_id IS NOT NULL`인 화면 공유가 아닌 participant 있음)→ `connected` / 체크 레코드 0건 → `disconnected` / 미해소 에러 있음 → `error` / 그 외 → `connected`. **DB에 저장하지 않고 읽을 때 도출한다**
  - `os` / `browser`는 `os_result` / `browser_result`에서 이름 + 버전을 조립하고(`:343-390`), `network_test`는 `upload_result.speed` / `download_result.speed`를 추출(`:393-415`)
  - 존재하지 않거나 다른 테넌트의 job_id는 404가 아니라 빈 배열(`:252-255`. 접속에 실패한 사람의 번들을 숨기지 않기 위해)

### 7. app0 live의 에러 문구와 임계값(프런트 생성)

- 장치 계열은 `services/web/src/hooks/use-device-error-tracking.ts:142-189`. `is_error`와 `message`를 조립해 PATCH한다
  - mic: `audioInputDevices.length < 1 || micPermissionDenied || hasError`. message는 권한 거부 시 `${buildPermissionDeniedMessage('마이크', state)}(스피커도 이용 불가)`, 취득 실패 「마이크 취득에 실패했습니다」, 정상 「N대의 마이크를 검출」, 0대 「마이크가 검출되지 않았습니다」
  - speaker: `setSinkId` 미지원 시에는 `is_error: false`로 「스피커 선택 미지원(기본 장치 사용)」. 지원 시에는 audiooutput 0대·마이크 권한 거부·취득 실패에서 `is_error: true`이며, message는 「마이크 권한 거부에 따라 이용 불가」「스피커 취득에 실패했습니다」「N대의 스피커를 검출」
  - camera: `videoDevices.length < 1 || cameraPermissionDenied || hasError`. message는 권한 거부 시 `buildPermissionDeniedMessage('카메라', state)`, 「카메라 취득에 실패했습니다」「N대의 카메라를 검출」「카메라가 검출되지 않았습니다」
  - 권한 거부 문구는 `buildPermissionDeniedMessage`(`:49-57`)가 `PermissionState`에 따라 분기한다: `denied`「~ 권한이 브라우저에 의해 차단되어 있습니다」/ `granted`「~ 권한이 OS에 의해 차단되어 있습니다」/ `prompt`「~ 권한이 허용되지 않았습니다」
  - 장치 계열 PATCH는 debounce된다(`:133-199`)
- browser: `services/web/src/components/contents/company-live-entering/company-live-entering.tsx:82-84`에서 `is_error: !isSoraSupported`, message는 「지원 브라우저」/「지원하지 않는 브라우저」(candidate 측도 같은 형태)
- 속도: `services/web/src/components/contents/candidate-live-waiting/hooks/use-network-speed-check.ts:62-84`. `is_error`는 `speed < SPEED_BLOCK_THRESHOLD_MBPS`, message는 「업로드 속도가 기준값 미만입니다 (x.xx Mbps)」/「업로드 속도는 정상입니다 (x.xx Mbps)」(download도 같은 형태). `speed`를 함께 저장
- 임계값은 같은 파일 `:25-26`의 `SPEED_BLOCK_THRESHOLD_MBPS = 1` / `SPEED_WARN_THRESHOLD_MBPS = 3`. warn 이하에서는 지원자에게 모달 「통신 속도에 주의해서 이용해 주세요」를 띄우지만(`network-speed-alert-modal.tsx:59-62`), 면접 진행은 막지 않는다(계측에 실패해도 토스트 알림만 하고 계속 진행, `use-network-speed-check.ts:86-92`)
- 속도 계측 방식은 `services/web/src/lib/network-check/measure-network-speed.ts`. **Server Action으로 GCS의 서명 URL을 받아 기본 1MB(`DEFAULT_FILE_SIZE_BYTES = 1024 * 1024`)를 PUT → 같은 URL에서 GET하고, 소요 시간으로 Mbps를 산출한다**. 전용 계측 서버는 두지 않는다. 서명 URL 발급은 `services/web/src/actions/getNetworkCheckUrls/index.ts`, API 측은 `services/api/app/api/v2/public/network_checks/network_checks_func/network_check.py`

### 8. app0 workspace(기업용 접속 로그 화면)

- 화면은 `services/web/src/app/dashboard/jobs/[id]/connection-logs/page.tsx` → `src/components/features/connection-logs/connection-logs.tsx`
- workspace API(`services/api/app/api/v1/live/live_system.py:249-411`)는 Live System의 `GET /api/v2/company/jobs/postings/{job_id}/connection-logs`를 호출하는 **프록시**다. 자체 DB에서는 지원자의 `external_ats_id`를 결합할 뿐, 접속 체크는 저장하지 않는다(`:351-361`의 주석 「OS / 브라우저 / 통신 속도는 Live System의 raw 응답을 그대로 패스스루한다」)
- 표시 열은 ATS ID / 표시 이름 / 참가자 종별 / 메일 / 검출 일시 / 접속 상태 / 에러 내용(`connection-logs.tsx:212-238`). 지원자와 면담 담당자를 모두 표시한다(`:111-112`, #852)
- 상태는 3가지 값의 아이콘 + Tooltip(`:40-61`): `connected` → `success-filled` / fill-supportSuccess / 「접속 성공」, `error` → `attention` / fill-supportError / 「접속 에러」, `disconnected` → `minus` / fill-gray-400 / 「미접속」
- 에러 내용은 `error_message ?? (connection_status === 'disconnected' ? '미접속' : '')`(`:255`). `TruncatedCellWithTooltip`으로 truncate + Tooltip 전문 표시, `tooltipMaxWidth={300}`, 열은 `min-w-[200px] flex-1`(`:311-326`. 폭이 0으로 찌그러져 헤더가 줄바꿈되는 #1643과 Tooltip 발진 #1645의 대책)
- 검색은 ATS ID / 표시 이름 / 메일을 공백 구분 AND로 열별 부분 일치(`:117-120`, 열을 걸친 거짓 양성을 방지 #1434). 페이징은 100건(`:38`)
- 목록은 검출 일시 내림차순이며, `detected_at`이 null인 행은 맨 끝(`live_system.py:382-387`)

### 9. 품질 모니터링(다른 안건용 사실)

- `quality_monitors`는 `report_id`가 `feedback_reports`에 unique(`prisma/schema.prisma:392-405`). `quality_content`는 **`JSON` 타입(JSONB가 아님)**(`prisma/migrations/20260105072230_add_quality_monitors/migration.sql:5`)
- `has_critical_issues`는 글자 누락 검출만 본다(ai-backend `app/services/quality_monitor_service/analyzer.py:222` = `transcription_quality.truncation.detected`). `issue_level`은 `min(10, 침묵+중복+글자 누락 건수)`(`:262`). 침묵 8건·중복 7건이어도 `has_critical_issues`는 false가 된다
- 품질 분석 호출은 entry 서비스 한정(`src/hooks/use-request-feedback-analytics.hook.ts:118`의 `isEntryService` 블록 안)
- `QualityMonitorService.analyze_and_save`는 맨 앞에서 `_get_or_create_feedback_report()`를 호출한다(`app/services/quality_monitor_service/main.py:55`). 즉 품질 분석이 feedback_report를 만드는 쪽이므로 「quality_monitors가 있다 = 리포트가 생성되었다」는 아니다
- 애널라이저 1개의 실패로 품질 분석 전체가 실패하는 설계(수정 PR ai-backend #2146)

### 10. CS용 리포트 테이블과 dbt 실행

- `dbt/models/provide/report_for_cs.sql`(전체 리포트)과 `submitted_report_for_cs.sql`(제출 예정·제출 완료만)은 둘 다 `wt_report_for_company`에서 열을 고르기만 하는 테이블. `wt_report_for_company`는 1행 = 1면접 세션(`dbt/models/mart/wt_report_for_company.sql`의 첫머리 주석, `interview_sessions`를 기점으로 `interview_reports`를 left join)
- 두 테이블은 커넥티드 시트로 CS·비즈니스 측에 제공된다. 열 이름은 영어를 그대로 유지하는 방침(각 모델의 첫머리 주석)
- base 계층은 AlloyDB를 `EXTERNAL_QUERY`로 직접 읽는다(`dbt/models/base/base_interview_sessions.sql`). action-log는 `dbt/models/int/sources.yml`의 `action_logs.run_googleapis_com_stdout`(와일드카드 `run_googleapis_com_stdout_*`, 유효 기간 없음)
- 운영(app2-entry-interview-prod)의 dbt는 매일 06:30 JST에 1번(app2-gcp-infra `environments/production-entry-interview/setup_dbt.tf:50`의 `schedule = "30 6 * * *"`). dev는 평일 10:00~19:45에 15분마다(`environments/development/setup_dbt.tf:50`)
- 운영의 dbt 잡은 테스트를 실행하지 않는다(`dbt run --selector all`)

### 11. 기존 action-log에 남는 접속 체크에 해당하는 정보

- 진단 로그는 actionType `vh-dialogue-event`이며, `metadata.event_type`으로 종류를 나눈다(`src/hooks/use-audio-diag-logger.hook.ts`). `metadata.session_id`는 URL 안의 UUID(체크 화면에서는 null), `metadata.document_id`는 페이지 로드마다의 ID(`:58`, SPA 전환으로는 바뀌지 않는다)
- 카메라 확인 화면과 마이크 확인 화면은 미리보기(`src/components/shared/video-box/video-box.tsx`)가 `audio_env_snapshot`의 `phase` = `gum_request` / `gum_success` / `gum_failed`(`owner` = `video_box`)를 내보낸다. 실패 시에는 `gum_error_name`에 예외 이름(`:186-189`)
  - 카메라 확인 화면은 `shouldCaptureAudio={false}`로 영상만 취득한다(`src/components/contents/interview-setup/camera-check/camera-check.tsx:71`, 채용 플로판 `recruitment-flow/interview-setup/camera-check/camera-check.tsx:83`)
  - 마이크 확인 화면은 기본값(`shouldCaptureAudio = true`, `video-box.tsx:74`)으로 영상과 음성을 함께 취득한다
- 스피커 출력 장치 전환은 `audio_sink_apply`에 결과가 나온다. 실패 시에는 `sink_error_name`(`src/app/providers/audio-context-provider.tsx:146-171`). `AudioContextProvider`는 면접 전 체크의 layout에 배치되어 있다(`src/app/(entry)/interview-setup/layout.tsx:20`)
- 브라우저 정보(`browser_info.os` / `browser` / `browserversion`)는 탭마다 첫 페이지 전환 로그에만 붙는다. 단말 종류(`metadata.devicetype`)는 모든 로그에 붙는다
- 진단 로그는 2026-07-08부터 나오고 있다
- 튜토리얼을 완료하면 체크 화면을 거치지 않고 실전 면접 화면으로 전환한다(채용 플로의 다음 행 또는 모집의 면접 URL. `src/components/contents/tutorial-screen/tutorial-screen.tsx:589-595`). 튜토리얼의 면접 화면(`/interview/tutorial/[sessionId]`, `/interview/mobile/tutorial/[sessionId]`)도 세션 ID를 가진다
- dev의 실데이터(2026-07-08~10-23): 튜토리얼 직후의 실전 면접 270건 중, 범위를 「지난 면접 시작부터 이번 면접 시작까지」로 하면 256건이 「미실시」, 「이번 면접 시작 1일 전부터 시작까지」로 하면 16건이 「미실시」가 된다
- dev의 실데이터(2026-07-08~10-22): 카메라 확인 화면의 `gum_failed` 10건(NotReadableError 7·NotAllowedError 2·NotFoundError 1), 마이크 확인 화면 2건. 12건 모두 다음 면접 시작까지 같은 화면에서 `gum_success`가 나와 있었다
- 로그 싱크의 일 단위 테이블은 그날 나온 항목만 열로 가진다. dev의 2026-10-22 테이블에는 `metadata.sink_error_name` 열이 없었다(INFORMATION_SCHEMA.COLUMN_FIELD_PATHS로 확인)
- 와일드카드 참조는 가장 최근에 만들어진 테이블의 열 구성을 쓰므로, 그 테이블에 없는 열을 참조하면 쿼리가 실패한다. `to_json_string(jsonpayload.metadata)`로 metadata 전체를 읽으면, 과거 테이블에서 `metadata.error`의 타입이 달라(STRUCT와 STRING) dev에서 실패했다(`Cannot read field of type STRUCT as STRING Field: jsonPayload.metadata.error`)

## 미확인 사항

- Live System 측의 `browser_bundles` / `live_participants`에 해당하는 개념을 AI 면접에서 어떻게 대체할지(AI 면접에는 Sora 입장이 없다). → discussion에서 결정한다
- app0의 접속 체크 결과 보관 기간(Live System 측의 운용. DB 운용 담당자에게 확인이 필요)
- `job_route_urls`에 의한 루트 플랜 적용 시의 실제 체크 실시 집합(운영의 설정 분포를 SQL로 세지 않았다)
- 운영의 action-log에서 체크 화면의 진단 로그가 면접 세션에 얼마나 연결되는지. 체크 화면의 진단 로그와 면접 화면의 진단 로그(`session_id` 있음)를 `document_id`로 대조해 센다(운영 조회는 미실시)

## 참조

- app1-frontend: `src/components/contents/interview-setup/`, `src/components/shared/video-box/video-box.tsx`, `src/utils/browser-info.ts`, `src/app/api/action-logs/route.ts`, `src/middleware/csrf-guard.ts`, `src/libs/gcs.server.ts`, `prisma/schema.prisma`
- ai-backend: `app/services/session_manager.py`, `app/services/quality_monitor_service/`
- web: `~/vh/app1/services/web/src/components/features/interview-logs/`, `src/app/api/companies/[companyCode]/jobs/[jobCode]/users/route.ts`, `src/middleware/api-auth-guard.ts`, `src/libs/role-permission.ts`, `src/configs/csv-export/interview-logs.ts`, `~/vh/app1/sh/sync-app1-frontend.sh`
- app0 live: `~/vh/app0-live-interview/services/app0_db/models/live_connection_checks.py`, `services/api/app/api/v1/live_connection_checks/`, `services/web/src/hooks/use-device-error-tracking.ts`, `services/web/src/components/contents/candidate-live-waiting/hooks/use-network-speed-check.ts`, `services/web/src/lib/network-check/measure-network-speed.ts`
- app0 workspace: `~/vh/app0-workspace/services/web/src/components/features/connection-logs/connection-logs.tsx`, `services/api/app/api/v1/live/live_system.py`, `services/api/app/models/live_system.py`
