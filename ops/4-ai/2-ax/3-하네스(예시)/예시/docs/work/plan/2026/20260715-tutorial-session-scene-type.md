# 튜토리얼 세션 판별용 scene_type 컬럼 추가 구현 작업 기록

작성일: 2026-07-15
최종 갱신: 2026-07-15
상태: 구현 완료(draft PR 3건 생성 완료·리뷰/릴리스 대기)

## PR

| 저장소 | PR | 내용 | 릴리스 순서 |
|---|---|---|---|
| app1-frontend | [#4921](https://github.com/company1/app1-frontend/pull/4921) | scene_type 컬럼 추가(마이그레이션) | 1(선행 필수) |
| app1-ai-backend | [#1929](https://github.com/company1/app1-ai-backend/pull/1929) | save_session에서 sceneType 영속화 | 2(#4921 적용 후) |
| app1 (web) | [#1836](https://github.com/company1/app1/pull/1836) | 목록·집계에서 튜토리얼 제외 | 제약 없음 |

## 개요

튜토리얼 면접도 본 면접과 같은 경로(`VirtualHumanViewer` → ai-backend `interview_response` → `save_session`)로 `interview_sessions`에 행이 남지만, SQL로 판별할 수 있는 컬럼이 없어 web의 세션 목록(jobId + deleted로만 필터링)에 튜토리얼 세션이 섞여 있다.

**방침(A안·사용자 승인 완료 2026-07-15):**
`interview_sessions`에 `scene_type` 컬럼을 신설하고, ai-backend의 `save_session`에서 `request.sceneType`을 서버 쪽에서 영속화한다. FE에 새 필드를 보내게 하지 않는다(v1/v2/mobile/tutorial 전 라우트에서 전송 누락이 구조적으로 생기지 않는다).

- 관련: PROJ-185(튜토리얼 설계 재검토)
- 기각한 대안:
  - B안(기존 `interview_type`에 'tutorial' 덮어쓰기): 마이그레이션은 불필요하지만 「어느 면접으로 갈 예정이었는지」 정보가 사라지고, FE에서 온 컬럼에 backend 판단이 섞인다
  - 저장 생략안: 도중 리로드 시의 `load_session` 재개와 버그 조사가 세션 행을 전제하므로 불가

## 확정 사실(근거 확인 완료)

- `interview_sessions`에 쓰는 곳은 ai-backend `SessionManager.save_session`뿐이다(`app/api/v1/interview_response.py:160`에서 background task로 호출). self_analysis는 별도 테이블 `self_analysis_support_sessions`
- `request.sceneType`(`SceneType` 타입)은 `interview_response.py:38`에서 이미 수신한다. `'tutorial'`은 유효한 enum 값(FE `InterviewRequestModelSceneTypeEnum.Tutorial`)
- 튜토리얼 중의 `interview_type` 컬럼에는 cookie `interview_url`에서 온 **본 면접의 type**(student 등)이 들어가므로 판별 불가
- 기존 튜토리얼 세션은 `sections` JSONB에 `greeting_tutorial` / `tutorial` / `closing_tutorial`이 들어 있어 백필 판별에 쓸 수 있다
- 면접 횟수는 별도 카운터(면접 시작 시 증가)로, 세션 행 수와는 독립
- **MySQL은 완전히 철수 완료**(사용자 명언). PostgreSQL 한 계통만의 마이그레이션이면 된다
- web의 목록 쿼리: `app1/services/web/src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-sessions/route.ts:61`(jobId + deleted:false만)

## TODO 관리

### Phase 1: app1-frontend(이 저장소·DB 스키마의 정본)
- [x] `prisma/schema.prisma`의 `InterviewSession`에 `sceneType String? @map("scene_type") @db.VarChar(50)`를 추가
- [x] 마이그레이션 생성(`20260715003101_add_interview_session_scene_type`, `ALTER TABLE ADD COLUMN`만 있는 깔끔한 차분)
- [x] `npx prisma generate`로 클라이언트 재생성(migrate dev가 자동 실행)
- [x] format / type-check 통과 확인
- [ ] PR 생성(draft) ※커밋·push는 사용자 요청 대기

작업 브랜치: `feature/add-interview-session-scene-type`(main a6b348338 시작점)

### Phase 2: app1-ai-backend(쓰기 쪽) ※ Phase 1의 마이그레이션 적용 후 릴리스
- [x] `app/models/interview_session.py`에 `scene_type = Column(String(50), nullable=True)`를 추가
- [x] `app/services/session_manager.py`의 `save_session`에 `scene_type` 파라미터(맨 끝·위치 호환)를 추가해 영속화
- [x] `app/api/v1/interview_response.py`의 `background_tasks.add_task(save_session, ...)`에 `request.sceneType`을 추가
- [x] 테스트 추가(`test_interview_response_saves_scene_type`: sceneType=tutorial이 save_session에 전달될 것)
- [x] 기존 테스트 수정: `test_sections_resolution.py`가 「위치 인수의 마지막 = sections」 전제였으므로 index 8 참조로 변경
- [x] pytest 19건 통과·black/isort/ruff 클린

작업 worktree: `~/vh/app1-ai-backend-worktrees/scene-type`(브랜치 `feature/save-interview-session-scene-type`, origin/main cb11a431 시작점)

### Phase 3: app1/services/web(읽기 쪽·기본 제외)
- [x] web의 `prisma/schema.prisma`에 `sceneType`을 추가(frontend와 동일한 행) + `npx prisma generate`
- [x] 공통 조건 신설: `src/libs/interview-session-filter.server.ts`
  - `excludeTutorialSessionCondition`(Prisma용. NULL 허용을 OR로 명시, 호출하는 쪽은 `AND` 아래에서 합성)
  - `excludeTutorialSessionConditionSql`(raw SQL용. `s` 별칭 전제)
- [x] 적용 위치(세션 기점 쿼리의 횡단 확인 완료·단일 세션 참조 계열은 대상 외):
  - `jobs/[jobCode]/interview-sessions/route.ts` — 세션 목록(count + findMany)
  - `jobs/[jobCode]/users/route.ts` — 지원자 목록(matchingUsersWhere / buildUserSelect / raw SQL CTE의 3경로)
  - `jobs/[jobCode]/users/[userId]/route.ts` — 사용자 상세(판정 + 세션 취득)
  - `libs/jobs.server.ts` — 구인별 실시자 수
  - `libs/ai-interview-usage.server.ts` — AI 면접 실시자 수(이용 현황)
  - `libs/interview-logs.server.ts` — 면접 로그 목록 + CSV 출력
- [x] 테스트 추가(users route: 판정·취득 양쪽에 제외 조건이 들어갈 것)
- [x] vitest: 차분에서 비롯한 신규 실패 0건(main 시점에 기존 실패 21건 있음·환경 의존), lint/format 클린
  - 주: `npx tsc --noEmit`은 main 시점부터 10건의 에러가 있는 기존 상태(package.json에 type-check 스크립트 없음)

작업 worktree: `~/vh/app1-worktrees/scene-type`(브랜치 `feature/web-exclude-tutorial-sessions`, origin/main 1b5f4477 시작점)

### 부수적 발견(별도 대응)
- `sh/sync-app1-frontend/copy-files.sh:34`의 동기화 원본이 옛 `prisma/postgresql/schema.prisma` 그대로다(frontend의 현행 구성은 `prisma/schema.prisma` 단일). 동기화 스크립트가 깨졌을 가능성
- app1 저장소의 `.claude/skills/prisma/SKILL.md`가 dual DB를 전제한 옛 기술 그대로

### Phase 4: 기존 데이터 백필(임의·운영)
- [ ] `sections` JSONB에 tutorial 계열 섹션이 있는 기존 행에 `scene_type='tutorial'`을 설정하는 SQL을 작성해 승인 흐름(company-settings-ops 상당)으로 실행

## 릴리스 순서(하위 호환)

1. **Phase 1**: 컬럼 추가(nullable이므로 기존 코드에 영향 없음)
2. **Phase 2**: ai-backend가 쓰기 시작(컬럼이 없으면 에러가 나므로 반드시 Phase 1 적용 후)
3. **Phase 3**: web이 제외하기 시작(NULL은 계속 표시되므로 Phase 2 전에도 회귀 없음)
4. **Phase 4**: 백필로 과거분도 제외 대상으로

## 테스트·확인 사항

- [ ] 로컬에서 튜토리얼 실시 → `interview_sessions.scene_type='tutorial'`이 들어갈 것
- [ ] 본 면접 실시 → `scene_type='trial'` 등이 들어갈 것
- [ ] web 목록에 튜토리얼 세션이 나오지 않을 것·기존(NULL) 세션은 나올 것
