# 복수 섹션 연결 면접 PR 동작 확인 체크리스트

- 작성일: 2026-04-28
- 관련: `20260428-multi-section-interview-implementation.md`, `20260428-multi-section-interview-release-plan.md`

각 PR 머지 전 / 릴리스 전에 이 문서의 체크리스트를 실제 환경에서 확인한다.

---

## 0. 공통 전제

### 환경

| 환경 | 프런트엔드 URL 예 | 백엔드 API 예 |
|------|---------------------|-------------------|
| **로컬** | `http://localhost:3000` | `http://localhost:8080` |
| **dev** | `https://dev.<service-host>` ※실제 호스트 이름은 `.env` 참조 | dev API 호스트 |

이후의 확인 URL은 **`{HOST}`를 위의 어느 하나로 바꿔 읽는다**.

### 더미 값

| 항목 | 값 |
|------|----|
| sessionId | `test-session-{timestamp}` 같은 임의의 UUID |
| companyCode / jobCode | dev에서 연결이 확인된 테스트용 쌍을 사용 |
| sections (Phase 1 전체 흐름 확인용) | `gakuchika,strength,self_pr` |

### 공통 합격 기준

모든 PR에 공통되는 관점:
- ✅ **기존 면접 플로가 깨지지 않음**(focused / trial / custom 모두 평소대로 동작)
- ✅ **콘솔에 에러·경고(알려진 것 제외)가 나오지 않음**
- ✅ **CI(lint / type-check / test)가 green**
- ✅ **chromatic / Storybook의 시각적 회귀 없음**(UI를 건드리는 PR만)

---

## PR-1: selected 계열 전용 YAML 추가 🟡

- 리포: app1-ai-backend
- 베이스: `release/20260518`
- 영향 범위: 있음(기존 `app/types/interview_sections.py`의 `SceneType` Literal / `ALL_SCENE_TYPES`를 확장. 신규 YAML 추가와 함께 릴리스 관리 대상)

### 확인 URL / 커맨드
- pytest: `pytest app/services/__tests__/`
- YAML 로드 단독: `python -c "from app.utils.yaml_loader.main import load_config_yaml_from_kwdargs_and_file_and_template; print(load_config_yaml_from_kwdargs_and_file_and_template('interviews/{scene}/config.{prompt_version}.yaml', scene='selected', prompt_version='v1'))"`

### 무영향 확인 체크리스트
- [ ] 기존 YAML 로드(trial / gakuchika / custom.company2 등)가 에러 없이 성공한다
- [ ] `pytest` 전체가 green
- [ ] FastAPI 기동 시 Pydantic Validation 에러가 나오지 않는다(`SceneType` Literal 확장의 영향 없음)
- [ ] 기존 `cURL POST /api/interview_response`에서 `sceneType=trial` 등이 평소대로 동작한다

### 신기능 확인 체크리스트
- [ ] `selected/config.v1.yaml`이 parse 가능
- [ ] `options[]`의 각 섹션 이름이 `STATUS_LIST` (`interview_sections.py`)에 존재한다
- [ ] `fixed_opening` / `fixed_closing`이 다른 YAML과 같은 형식
- [ ] `cURL POST /api/interview_response` with `{"sceneType": "selected", "sections": []}`에서 **400**이 반환된다(PR-5 이전이므로 에러 or scene 해석 실패 중 하나를 상정. 기존 동작을 바꾸지 않았으면 OK)

---

## PR-2: SectionTransitionManager에 requested_sections 필터 추가 🟡

- 리포: app1-ai-backend
- 베이스: `release/20260518`
- 영향 범위: 있음(기존 `app/services/section_transition_manager.py`를 변경. `__init__` 시그니처 확장·신규 메서드 추가. 기본값 None으로 종래 동작을 유지하지만 기존 파일 변경은 릴리스 관리 대상)

### 확인 URL / 커맨드
- pytest: `pytest app/services/__tests__/test_section_transition_manager.py -v`
- 기존 면접 전체 흐름: dev에서 `/interview/trial/<id>`를 실행

### 무영향 확인 체크리스트
- [ ] **기존 trial 면접**: 전체 3섹션(gakuchika → strength → weakness)이 순서대로 진행된다
- [ ] **기존 gakuchika 면접**: 단일 섹션 면접이 완주한다
- [ ] **기존 custom(임의의 기업) 면접**: YAML에 정의한 순서대로 전체 섹션이 진행된다
- [ ] 기존 pytest가 전부 통과한다

### 신기능 확인 체크리스트
- [ ] pytest: `requested_sections=None`에서 `section_options == all_options`
- [ ] pytest: `requested_sections=["gakuchika"]`에서 1건으로 필터
- [ ] pytest: `requested_sections=["strength", "gakuchika"]`에서 **지정 순서**대로 나열(YAML 순서가 아님)
- [ ] pytest: `requested_sections=["xxx"]`에서 필터 결과가 빈 배열(예외를 던지지 않음)
- [ ] pytest: `requested_sections=[]` (빈 리스트)에서 `all_options` 유지(None과 같게 취급할지, `[]`로 빈 배열이 되게 할지는 구현 방침에 따름)

---

## PR-3: parseSectionsQuery 추가 🟢

- 리포: app1-frontend
- 베이스: `main`
- 영향 범위: 없음(신규 유틸리티 `src/utils/query-params.ts` 추가뿐, 미참조)

### 확인 URL / 커맨드
- Vitest: `npm run test -- src/libs/__tests__/sections-query.test.ts`
- 기존 면접 전체 흐름: `{HOST}/interview/focused/gakuchika/<id>`, `{HOST}/interview/trial/<id>`

### 무영향 확인 체크리스트
- [ ] `npm run type-check` green
- [ ] `npm run lint` green
- [ ] 기존 테스트 전부 통과
- [ ] **기존 focused 면접**: `{HOST}/interview/focused/gakuchika/<id>`에서 정상 진행
- [ ] **기존 trial 면접**: `{HOST}/interview/trial/<id>`에서 정상 진행
- [ ] `parseInterviewUrl` 테스트에 변경이 없음(차분 확인)

### 신기능 확인 체크리스트
- [ ] Vitest: `parseSectionsQuery(null)` → `[]`
- [ ] Vitest: `parseSectionsQuery("")` → `[]`
- [ ] Vitest: `parseSectionsQuery("a,b,c")` → `["a","b","c"]`
- [ ] Vitest: `parseSectionsQuery("a, b , c")` → `["a","b","c"]`
- [ ] Vitest: `parseSectionsQuery("a,,b")` → `["a","b"]`
- [ ] Vitest: `parseSectionsQuery("a")` → `["a"]`

---

## PR-4: multi-section용 Jotai atom 추가 🟡

- 리포: app1-frontend
- 베이스: `release/20260518`
- 영향 범위: 있음(기존 `interview-screen-atoms.ts` 끝에 export 추가. 이 PR 시점에는 아무도 구독하지 않지만 기존 파일 변경은 릴리스 관리 대상)

### 확인 URL / 커맨드
- Vitest: `npm run test -- src/components/contents/interview-screen/atoms/__tests__/`
- 기존 면접 전체 흐름: `{HOST}/interview/focused/gakuchika/<id>`

### 무영향 확인 체크리스트
- [ ] **기존 focused 면접**: 질문 전환이 깨지지 않음
- [ ] **기존 trial 면접**: 아젠다 표시·진행이 깨지지 않음
- [ ] `currentSectionScreenAtom`의 동작에 변화가 없음(기존 테스트 통과)
- [ ] `npm run type-check` green
- [ ] `npm run test -- --run` 전부 통과

### 신기능 확인 체크리스트
- [ ] Vitest: `requestedSectionsAtom` 초깃값 `[]`
- [ ] Vitest: `completedSectionsAtom` 초깃값 `[]`
- [ ] Vitest: `sectionProgressAtom` 초깃값 `{ current: 0, total: 0 }`
- [ ] Vitest: requested 갱신으로 total이 바뀐다
- [ ] Vitest: completed 갱신으로 current가 바뀐다
- [ ] Vitest: reset으로 초깃값으로 돌아간다

---

## PR-5: DialogueManager + interview_response에서 sections 연결 🟡

- 리포: app1-ai-backend
- 영향 범위: 있음(기존 scene에서도 `request.sections`를 읽으러 가게 된다)

### 확인 URL / 커맨드
- pytest: `pytest app/api/v1/__tests__/test_interview_response.py -v`
- 신규(cURL): `curl -X POST '{API_HOST}/api/interview_response' -H 'Content-Type: application/json' -d '{"sessionId":"test-1","userId":"test","sceneType":"selected","sections":["gakuchika","strength"],"applicantText":"","turn":0,"requestIndex":0,"interviewerId":"i1","promptVersion":"v1"}'`
- 기존 면접 전체 흐름: `{HOST}/interview/trial/<id>`, `{HOST}/interview/focused/gakuchika/<id>`

### 무영향 확인 체크리스트(**가장 중요**)
- [ ] **기존 trial 면접**: 처음부터 끝까지 전체 3섹션 완주, closing까지 도달
- [ ] **기존 focused 면접(gakuchika 등)**: 처음부터 끝까지 완주
- [ ] **기존 custom 면접(company2 등)**: 처음부터 끝까지 완주
- [ ] **기존 요청**(`sections: []` 빈 배열)에서 `requested_sections=None` 상당의 동작
- [ ] **기존 요청 + 부정한 sections**(예: `sceneType:"trial", sections:["xxx"]`) → 서버 로그에 경고, 면접은 평소대로 진행
- [ ] 기존 pytest 전부 통과

### 신기능 확인 체크리스트
- [ ] cURL: `sceneType="selected"` + `sections=["gakuchika"]` → 정상 응답(gakuchika 섹션이 시작된다)
- [ ] cURL: `sceneType="selected"` + `sections=[]` → **400 Bad Request**
- [ ] cURL: `sceneType="selected"` + `sections=["xxx"]`(전부 부정) → **400 Bad Request**
- [ ] cURL: `sceneType="selected"` + `sections=["gakuchika","xxx","strength"]` → 200 + 경고 로그 + gakuchika/strength만 실행
- [ ] cURL: `sceneType="selected"` + `sections=["strength","gakuchika"]`(역순) → strength가 먼저 실행된다
- [ ] DialogueManager의 `requested_sections` 인수가 패스스루되고 있음(pytest)

---

## PR-6: SessionManager에서 sections를 DB에 영속화 🟡

- 리포: app1-ai-backend
- 영향 범위: 있음(DB write 컬럼 추가)

### 확인 URL / 커맨드
- pytest: `pytest app/services/__tests__/test_session_manager.py -v`
- DB 직접 확인: `SELECT id, sections FROM interview_sessions WHERE id = '<sessionId>';`

### 무영향 확인 체크리스트
- [ ] 기존 세션의 저장·복원이 동작(trial / focused / custom 각 scene)
- [ ] 기존 세션(`sections=null`인 DB 레코드)을 읽을 때 panic이 나지 않음
- [ ] 면접 중간 재개(동일 sessionId로 이어서 요청)가 정상 동작
- [ ] 기존 pytest 전부 통과

### 신기능 확인 체크리스트
- [ ] cURL: scene=selected로 면접 시작 → DB의 `interview_sessions.sections`에 `["gakuchika","strength"]`가 저장된다
- [ ] cURL: 같은 sessionId로 재요청 → sections가 복원되어 진행을 이어 갈 수 있다
- [ ] DB SQL에서 `SELECT sections FROM interview_sessions WHERE id = ...`가 JSON 배열을 반환한다
- [ ] 기존 레코드(sections null)를 읽을 때 `sections=[]`로 정상 동작

---

## PR-7: middleware에 sections 쿼리 Cookie 저장 🟡

- 리포: app1-frontend
- 영향 범위: 있음(middleware의 처리 대상 쿼리에 `sections` 추가)

### 확인 URL / 커맨드
- DevTools의 Application > Cookies에서 확인
- 기존 면접 전체 흐름: `{HOST}/interview/focused/gakuchika/<id>`
- Cookie 저장 확인: `{HOST}/?sections=gakuchika,strength`에 접속 → Cookie 확인

### 무영향 확인 체크리스트
- [ ] 기존 쿼리(`interview_scene`, `interview_url`, `company_code`, `job_code`, `callbackUrl`)가 변함없이 Cookie에 저장된다
- [ ] 기존 `{HOST}/interview/focused/gakuchika/<id>?interview_scene=trial&interview_url=/interview/trial/`에서 Cookie가 올바르게 저장·이용된다
- [ ] 기존 sign-in / interview-setup을 거치는 플로가 깨지지 않음
- [ ] middleware의 다른 처리(authGuard, mobileRedirect 등)가 깨지지 않음
- [ ] `npm run test -- --run` 전부 통과

### 신기능 확인 체크리스트
- [ ] `{HOST}/?sections=gakuchika,strength`에 접속 → DevTools에서 Cookie `sections=gakuchika,strength` 저장
- [ ] Cookie의 maxAge / path / sameSite / secure가 다른 쿼리와 동일하게 설정
- [ ] 같은 값으로 재접속할 때 Cookie set 헤더가 다시 전송되지 않음(기존 최적화)

---

## PR-8: /interview/selected/[sessionId] 엔트리 page 🟡

- 리포: app1-frontend
- 영향 범위: 있음(새 URL 공개)
- ⚠️ **PR-8 단독으로는 대화 API가 동작하지 않는다**(PR-9에서 연결). 이 PR에서는 「화면 표시」「props 전파」까지 확인.

### 확인 URL
- 신규: `{HOST}/interview/selected/test-session-001?sections=gakuchika,strength&interview_scene=selected`
- 부정 조합: `{HOST}/interview/selected/test-session-001?sections=gakuchika&interview_scene=trial` → 에러 화면 기대
- 기존 회귀:
  - `{HOST}/interview/focused/gakuchika/<id>`
  - `{HOST}/interview/trial/<id>`
  - `{HOST}/interview/custom/<company>/<id>`

### 무영향 확인 체크리스트(**가장 중요**)
- [ ] **기존 focused 면접**: 처음부터 끝까지 완주
- [ ] **기존 trial 면접**: 처음부터 끝까지 완주
- [ ] **기존 custom 면접**: 처음부터 끝까지 완주
- [ ] middleware·useInterviewConfig의 기존 호출 경로가 깨지지 않음
- [ ] `npm run test -- --run` 전부 통과, `npm run type-check` green
- [ ] chromatic 시각적 회귀 없음

### 신기능 확인 체크리스트
- [ ] `{HOST}/interview/selected/test-session-001?sections=gakuchika,strength&interview_scene=selected`에서 면접 화면이 표시된다
- [ ] DevTools의 React DevTools에서 interview-screen에 `sections=["gakuchika","strength"]`, `sceneType="selected"`가 전파돼 있음
- [ ] **부정한 섹션 이름 혼입**: `?sections=gakuchika,xxx,strength` → 화이트리스트 대조로 xxx가 제외됨(page props에서 `["gakuchika","strength"]`가 됨)
- [ ] **scene 불일치**: `?interview_scene=trial&sections=gakuchika`로 접속 → 에러 화면 or 리다이렉트
- [ ] **sections 비어 있음**: `?sections=&interview_scene=selected` → 에러 화면
- [ ] Cookie를 통해서도 sections가 읽힘(쿼리로 한 번 전달해 Cookie에 저장한 뒤 쿼리 없이 재접속)

---

## PR-9: VH 오케스트레이터 + dialogue hook의 multi-section 대응 🟡

- 리포: app1-frontend
- 영향 범위: 있음(dialogue request 페이로드와 VH 전환 로직)
- ✅ **이 PR에서 multi-section이 처음으로 동작한다**

### 확인 URL
- 신규(**전체 동작 확인의 핵심**):
  - `{HOST}/interview/selected/test-001?sections=gakuchika,strength,self_pr&interview_scene=selected`
  - 2섹션: `{HOST}/interview/selected/test-002?sections=gakuchika,strength&interview_scene=selected`
  - 1섹션: `{HOST}/interview/selected/test-003?sections=gakuchika&interview_scene=selected`
- 기존 회귀:
  - `{HOST}/interview/focused/gakuchika/<id>`(hook 수정의 영향 영역)
  - `{HOST}/interview/trial/<id>`
  - `{HOST}/interview/custom/<company>/<id>`

### 무영향 확인 체크리스트(**가장 중요**)
- [ ] **기존 focused 면접**: 질문 전환·종료 판정이 변하지 않음
- [ ] **기존 trial 면접**: 3섹션을 처음부터 끝까지 완주, 마지막에 thank-you 표시
- [ ] **기존 custom 면접(company2 등)**: YAML에 정의한 순서대로 진행
- [ ] DevTools의 Network 탭에서 `/api/interview_response`의 요청 페이로드를 확인
  - [ ] focused: `sections=["gakuchika"]`(기존대로)
  - [ ] trial: `sections=[]` 또는 기존대로의 값
  - [ ] custom: `sections=[]` 또는 기존대로의 값
- [ ] `npm run test -- --run` 전부 통과, 특히 기존 hook 테스트군

### 신기능 확인 체크리스트
- [ ] **2섹션 전체 흐름**: `?sections=gakuchika,strength`에서 gakuchika → 질문 종료 → strength → 질문 종료 → closing → thank-you
- [ ] **3섹션 전체 흐름**: `?sections=gakuchika,strength,self_pr`에서 전체 3섹션 순차 실행
- [ ] **역순 지정**: `?sections=strength,gakuchika`에서 strength가 먼저
- [ ] **1섹션**: `?sections=gakuchika`에서 종래 focused 1섹션 상당의 동작(greeting → gakuchika → closing)
- [ ] DevTools Network: 각 요청의 페이로드에 `sections=["gakuchika","strength"]`가 포함된다
- [ ] DevTools React: `completedSectionsAtom`이 섹션 완료 때마다 갱신된다
- [ ] 서버 응답이 `is_finished=true`여도 다음 섹션이 있으면 면접이 계속된다
- [ ] 전체 섹션 완료 후의 `is_finished=true`에서 thank-you 화면으로 전환
- [ ] **중단→재개**: 두 번째 섹션 도중에 새로고침 → 이어서 재개 가능(PR-6의 영속화가 작동)

---

## PR-10: 진행 표시기 + 종료 화면의 multi-section 대응 🟡

- 리포: app1-frontend
- 영향 범위: 있음(UI 변경)

### 확인 URL
- 신규: `{HOST}/interview/selected/test-001?sections=gakuchika,strength,self_pr&interview_scene=selected`
- 기존 회귀:
  - `{HOST}/interview/focused/gakuchika/<id>`
  - `{HOST}/interview/trial/<id>`
  - `{HOST}/thank-you/...`(기존 종료 화면)
- Storybook: `agenda-manager` / `thank-you`의 스토리 전부

### 무영향 확인 체크리스트(**가장 중요**)
- [ ] **기존 focused 면접**: agenda-manager의 표시가 변하지 않음(진행 표시기 비표시)
- [ ] **기존 trial 면접**: agenda-manager의 표시가 변하지 않음
- [ ] **기존 custom 면접**: agenda-manager의 표시가 변하지 않음
- [ ] **기존 thank-you 화면**: focused/trial/custom을 거친 종료 표시가 변하지 않음
- [ ] chromatic에서 focused/trial/custom을 거친 스냅샷이 green
- [ ] Storybook 기존 스토리 전부에서 시각적 회귀 없음

### 신기능 확인 체크리스트
- [ ] `?sections=gakuchika,strength,self_pr`로 시작할 때 진행 `0/3` 표시
- [ ] gakuchika 완료 시 `1/3`로 갱신
- [ ] strength 완료 시 `2/3`로 갱신
- [ ] self_pr 완료 시 `3/3`로 갱신 → thank-you로 전환
- [ ] thank-you 화면에서 「실시한 섹션」으로 3개의 이름(일본어 표시)이 목록으로 표시된다
- [ ] Storybook: 진행 `0/3`, `1/3`, `2/3`, `3/3` 스토리가 있음
- [ ] chromatic: 신규 selected 계열의 스냅샷이 기대대로
- [ ] 반응형: 모바일 표시에서 진행 표시기가 깨지지 않음

---

## 통합 테스트(릴리스 직전 / 전체 PR 머지 후)

### 전체 시나리오 A: 표준적인 multi-section 면접

1. 로그인
2. `{HOST}/interview/selected/release-test-A?sections=gakuchika,strength,self_pr&interview_scene=selected`에 접속
3. greeting → gakuchika 질문군 → strength 질문군 → self_pr 질문군 → closing
4. thank-you 화면에 실시 섹션 목록이 나온다
5. DB의 `interview_sessions.sections`에 `["gakuchika","strength","self_pr"]`가 기록돼 있음

- [ ] 전 공정을 에러 없이 완주
- [ ] 서버 로그에 에러 / 불필요한 경고가 없음
- [ ] 프런트 콘솔에 경고 / 에러가 없음
- [ ] 진행 표시기가 올바르게 갱신

### 전체 시나리오 B: 기존 면접의 회귀

1. `{HOST}/interview/focused/gakuchika/regression-1`에서 완주
2. `{HOST}/interview/trial/regression-2`에서 완주
3. `{HOST}/interview/custom/<company>/regression-3`에서 완주(dev에서 이용 가능한 기업)

- [ ] 전체 시나리오에서 기존과 같은 동작
- [ ] 질문 내용·전환 타이밍·thank-you 화면이 변하지 않음

### 전체 시나리오 C: 이상 케이스

1. `{HOST}/interview/selected/error-1?sections=&interview_scene=selected` → 에러 표시
2. `{HOST}/interview/selected/error-2?sections=xxx,yyy&interview_scene=selected` → 에러 표시
3. `{HOST}/interview/selected/error-3?sections=gakuchika&interview_scene=trial` → 에러 or 리다이렉트
4. cURL: `POST /api/interview_response` with `sceneType="selected", sections=[]` → 400

- [ ] 각각 의도한 에러 응답이 반환된다
- [ ] 부정한 요청으로는 face-screen으로 진행할 수 없음

### 전체 시나리오 D: 중단·재개

1. `{HOST}/interview/selected/resume-1?sections=gakuchika,strength&interview_scene=selected`로 시작
2. gakuchika 완료 → strength 도중에 새로고침
3. 같은 URL에 다시 접속
4. strength의 이어지는 부분부터 재개

- [ ] DB에 sections가 영속화돼 있음
- [ ] 재개 시 completedSectionsAtom이 `["gakuchika"]`로 복원된다
- [ ] 중간 상태에서 올바르게 이어서 진행

### 성능·QA

- [ ] Lighthouse CI: 점수가 기존 페이지보다 크게 나빠지지 않음
- [ ] VAD/VRM 프리로드가 올바르게 동작(음성 시작 지연 없음)
- [ ] `/qa-review` 출력의 전 항목 체크 완료

---

## 롤백 판단 기준

아래 중 하나에 해당하면 릴리스를 연기 or 해당 PR을 revert:

| 현상 | 대응 |
|------|------|
| 기존 trial / focused / custom의 전체 동작이 실패 | 해당 PR을 revert하고 원인 조사 |
| 기존 세션 재개가 실패(DB 호환성 문제) | PR-6을 revert |
| middleware의 Cookie 저장이 기존 쿼리에 악영향 | PR-7을 revert |
| selected에서 100% 동작하지 않지만 기존 영향 없음 | 릴리스 가능. selected URL은 비공개(홍보하지 않음) 취급 |
| LLM의 섹션 간 품질을 허용할 수 없음 | 릴리스 가능(기능은 동작), Phase 2에서 memory_history 수정 |

---

## 확인 보조 스크립트

dev 환경에서 multi-section의 동작을 바로 확인하기 위한 템플릿.

### multi-section 시작 cURL(백엔드 단독)

```bash
curl -X POST "{API_HOST}/api/interview_response" \
  -H "Content-Type: application/json" \
  -d '{
    "sessionId": "ck-001",
    "userId": "test-user",
    "applicantFamilyName": "테스트",
    "applicantText": "",
    "turn": 0,
    "requestIndex": 0,
    "sceneType": "selected",
    "interviewerId": "interviewer-001",
    "promptVersion": "v1",
    "language": "ja",
    "interviewType": "selected",
    "sections": ["gakuchika", "strength"]
  }'
```

기대: 200 OK + `interviewer_response`에 gakuchika 시작의 greeting 계열 응답

### Cookie 확인(프런트)

```javascript
// DevTools Console에서 실행
document.cookie.split(';').filter(c => c.includes('sections'))
```

### React DevTools 관점

- `requestedSectionsAtom` 초깃값·갱신 타이밍
- `completedSectionsAtom` 각 섹션 완료 시 push됨
- `sectionProgressAtom`의 current / total 표시
- VHOrchestrator의 props로 `sections`, `sceneType`이 전달됨
