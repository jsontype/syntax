# ats2 loginless: client_entry_id와 applicant_id의 분리(영구 대응)

관련: `docs/work/bug/2026/20260721-ats2-loginless-session-500.md` / 조사 PR #4965 / 상위 스레드 PROJ(company13 ats2 연동)

## 배경(요약)

`job_applicants.applicant_id`가 「ATS 연동 ID(ats2 client_entry_id)」와 「지원자가 직접 입력하는 지원자 번호」의 이중 용도가 되어 있어, 지원자 번호 입력 API가 덮어쓴 뒤에는 loginless 세션 생성의 `findOrCreateJobApplicant`가 기존 행을 찾지 못하고, 실제 DB의 부분 유니크 제약 `(user_id, job_id) WHERE deleted=false`에 충돌해 결정적으로 500이 된다. 튜토리얼이 켜진 구인에서는 「튜토리얼 → 본 면접」 전환이 /loginless를 다시 통과하므로, 정상 흐름으로 진행한 지원자 전원이 본 면접 직전에 막힌다.

## 방침(A안·승인 완료 2026-07-21)

1. `job_applicants`에 `client_entry_id` 컬럼 추가(nullable VARCHAR(255)) + 기존 loginless 행 백필
2. ats2 session route의 `findOrCreateJobApplicant`를 수정
   - 검색·P2002 복구 모두 `(userId, jobId, deleted: false)`(실제 DB 제약·nextauth 구현과 같은 형태)로 통일
   - 기존 행이 히트했을 때 `clientEntryId`가 현재의 compoundId와 다르면 update로 따라간다
   - create 시에는 `clientEntryId`에 연동 ID를 저장. `applicantId`는 현행대로 compoundId를 초깃값으로 한다(web 표시·기존 ats2 고객〔company4 등〕의 운영 호환 때문. 지원자 번호 입력이 있으면 종전대로 덮어쓰지만, 이후 `clientEntryId`가 대조의 기준이 되므로 실해 없음)
3. 릴리스 후 jobs.interview_setup_url을 `/interview-setup/tutorial/enter-name-with-applicant-id`로 되돌린다(SQL·T7, 코드 밖의 후속 작업)

## 범위 밖(후속 PR)

- ats3 / ats4 / ats6의 동일 형태 수정(발화 조건 미성립. 같은 `findOrCreateJobApplicant` 복사 구현)
- schema.prisma `@@unique([userId, jobId, applicantId, deleted])`와 실제 DB 인덱스의 drift 해소
- 튜토리얼 → 본 면접 전환의 /loginless 재통과 설계 재검토

## 변경 파일

- `prisma/schema.prisma`: JobApplicant에 `clientEntryId String? @map("client_entry_id") @db.VarChar(255)`
- `prisma/migrations/20260721170000_add_job_applicant_client_entry_id/migration.sql`: ADD COLUMN + 백필(`is_loginless=true AND applicant_id LIKE '%\_%'` = compound 형식만. 덮어쓴 행은 다음 입장 때 자기 복구)
- `src/app/api/ats/ats2/loginless/session/route.ts`: findOrCreateJobApplicant 수정
- `src/app/api/ats/ats2/loginless/session/__tests__/route.test.ts`: 검색 조건 변경·덮어쓰기 후 재접속의 회귀 테스트 추가

## 릴리스 절차(7/22 예정)

1. PR 머지 → migration(Cloud Run job) → deploy
2. 배포 확인 후 T7로 interview_setup_url을 되돌린다(company-settings-ops, Tier1)
3. company13 측에 「입력 단계 복귀」 연락(담당자G 경유)

## 추기(2026-07-22 오전): 범위 확장의 최종 형태

6/12의 선행 설계(#4324 방침 / #4325 FE-PR1 머지 완료 / #4326 FE-PR2 / #4327 FE-PR3 / ai-backend #1813)를 발견.
FE-PR1의 컬럼(temp.ats_id / interview_sessions.client_entry_id)은 이미 적용되어 있었다.
#4326/#4327/#1813은 6주의 괴리가 있어 현행 코드에 다시 적용해 대체(3건 모두 클로즈 완료).

### 최종 PR 구성

| PR | 내용 | 릴리스 |
|---|---|---|
| #4968(머지 완료) | job_applicants.client_entry_id 컬럼 + 백필 | 오전 |
| #4973 | create 시 client_entry_id 쓰기 | 오전 |
| ai-backend #1943 | interview_sessions.client_entry_id 수령·저장(#1813 대체) | 오전 |
| #4969 | ats2+ats3의 대조 전환 / webhook 3단 폴백(job_applicants → interview_sessions → ats_id) | 15시 |
| #4974 | session 층의 clientEntryId 추가 / ats2 atsId 의미 전환(#4326+#4327 대체). base=#4969 | 15시 |

### 식별자의 최종 형태

- client_entry_id(응모 단위 복합 키): temp.compound_id → job_applicants.client_entry_id → token.clientEntryId → interview_sessions.client_entry_id → webhook
- ats_id(ATS 쪽 UserId): ats2 입장의 entry_id 임의 수령 → temp.ats_id → token.atsId(?? null) → interview_sessions.ats_id → (이용 없음)
- ats2가 entry_id를 보내게 되는 시점에 ats_id 계통이 자연히 흐르기 시작한다(파싱 불필요·받침 그릇 방식)

### 남은 과제

- ats4 / ats6 / ats1의 동일 형태 전환(이번 주 중 후속 PR)
- webhook의 interview_sessions.client_entry_id 직접 참조화(데이터 충족 후 job_applicants JOIN 제거)
