# Service2 로그인리스 송객 스테이징 검증

관련 PR: [#3957](https://github.com/company1/app1-frontend/pull/3957) `feat(service2): service2 전용 라우트 그룹과 loginless 화면을 추가`

## 목적

PR #3957의 구현이 대체로 완료되었다는 전제로, 스테이징 환경에서 동작 검증을 한다.
본 문서는 검증 어젠다(입도: 항목 수준)이며, 상세 절차·확인 관점은 별도로 추가 기재한다.

## 스테이징 기본 정보

| 항목 | 값 |
| ---- | ---- |
| GCP 프로젝트 | `app2-staging` (project number: 100000000015) |
| 프런트엔드 URL | `https://app.stg.app2.app0-dev.example` |
| 진입점 | `https://app.stg.app2.app0-dev.example/service2` |
| 로그인리스 화면 | `https://app.stg.app2.app0-dev.example/service2/loginless` |
| Cloud Run 서비스명 | `web`(프런트엔드) |
| Cloud Build 트리거 | 프런트엔드용 트리거(`app1-frontend`) |
| DB | AlloyDB `app2` |
| 배포 대상 브랜치 | `feature/service2-route-group`(PR #3957) |


## 사전 준비 ToDo

### A. 인프라 설정(Terraform 수정 → 검증 브랜치에서 apply)

app2 리포지토리 `app2-gcp-infra/environments/staging/`의 다음 2개 파일을 수정 완료(main에 섞지 않는 검증용 브랜치에서 관리).

- 수정 파일
  - `terraform.tfvars` … 프런트 env vars를 service2 상당으로 전환(원래 값은 같은 파일 안 주석으로 보존)
  - `main.tf` … `cloudbuild-frontend`의 `push_condition`을 `^feature/service2-route-group$`로 전환(원래 값은 주석으로 보존)

- [x] 위 2개 파일의 변경을 검증용 브랜치에서 commit / PR / 머지
- [x] `app2-staging` 환경에서 `terraform plan` → 차분이 예상대로(cloudbuild-frontend와 관련 env vars뿐)임을 확인
- [x] `terraform apply` 실행
- [x] **Cloud Build를 수동으로 실행**(apply만으로는 새 빌드가 돌지 않음)
  - gcloud: `gcloud builds triggers run <trigger-name> --branch=feature/service2-route-group --project=app2-staging --region=asia-northeast1`
  - 또는 Cloud Console > Cloud Build > 트리거 > 「실행」 버튼
- [x] 빌드 완료 확인(Cloud Build 이력)
- [x] Cloud Run `web`의 최신 리비전이 해당 브랜치에서 만든 이미지로 전환된 것을 확인
- [x] 로컬의 Terraform 차분은 stash 완료(`stash@{0}: Service2 staging verification: tfvars + main.tf push_condition (2026-05-13)`)

> 검증 완료 후에는 stash를 pop → 원래 값으로 되돌려 다시 apply할 것(주석에 원래 값 있음).

### B. DB 준비

- [x] `TemporaryAtsSession` 테이블이 staging의 AlloyDB에 존재하는 것을 확인(없으면 migration 적용)
  - 확인 결과: `.claude/logs/studio_results_20260513_1149*.csv` / `..._1150.csv`
  - migration 3건(create / add_is_loginless / extend_for_pre_registration) 모두 2026-03-30 적용 완료
  - 컬럼 / 인덱스 모두 schema.prisma와 일치
- [x] 검증에서 발행된 행을 나중에 확인할 수 있도록 검증용 식별자(POST 시 `client_entry_id` / DB 컬럼 `compound_id`)의 값을 정해 둔다
  - 1회차(구 빌드·구 cookie 이름): `stg-service2-20260513-001`
  - **2회차(신 빌드·재검증): `stg-service2-20260513-002`** ← 이번에 쓸 값

> 검증용 SQL은 [`20260513-service2-verification-queries.sql`](./20260513-service2-verification-queries.sql)에 준비 완료.
> 사전 확인·POST 전후의 상태 확인·consumed 전이 확인·이상계·클린업을 포함한다.

### C. 동작 확인용 도구

- [x] `docs/to-p/service2/service2-test.html`의 환경 선택기에 staging URL 추가(기본값 staging / compound_id 기본값도 `stg-service2-20260513-001`로 갱신)

## 스테이징 검증 ToDo(어젠다)

### 1. 사전 준비

- [ ] 최신 커밋이 staging Cloud Run에 반영된 것을 확인

### 2. 진입점(POST `/service2`)

`client_entry_id=stg-service2-20260513-002`로 전송.

- [x] form POST로 정상계(303 리다이렉트)
- [x] `temp_session_id_service2` Cookie가 부여되고 DB row id와 완전 일치(`fb10e900-8ba4-4858-ab70-1eddb061f646`)
- [x] `service2_id` Cookie가 부여되고 값이 `stg-service2-20260513-002`일 것
- [x] `TemporaryAtsSession`에 row 신규 생성(`compound_id='stg-service2-20260513-002'` / status=`issued` / TTL ≒30분)
- [ ] `client_entry_id` 누락 시의 이상계(`/not-found` 리다이렉트)

### 3. 로그인리스 화면(`/service2/loginless`)

- [x] POST 경유 리다이렉트 후 화면이 표시됨
- [ ] 이용약관 / 개인정보 처리방침 / 이용자 정보 링크의 이동
- [x] 「AI 면접을 시작한다」 클릭 → `/api/service2/loginless/session`이 200을 반환
- [x] signIn 성공 후 `/interview-setup/enter-name`으로 이동
- [x] `temporary_ats_sessions`의 `status`가 `consumed` / `consumed_at`이 채워짐
- [x] `users`에 `email = '<client_entry_id>@service2.loginless.com'`인 행이 생성됨(user id: `87e513f5-2c70-45ee-a0ca-f1b6ad7885bb`)
- [x] **같은 client_entry_id로 다시 접속**해, `users`에 새 row가 추가되지 않고 기존 User가 조회될 것

### 4. loginless-error 화면(`/service2/loginless-error`)

- [ ] `temp_session_id_service2` Cookie 없이 `/service2/loginless`에 직접 접속 → `/service2/loginless-error`로 리다이렉트
- [ ] `/service2/loginless-error`를 직접 열면 에러 문구가 표시됨
- [ ] `entry` / `service1` 환경에서 `/service2/loginless-error`가 404가 됨(layout guard)

### 5. 라우트 그룹의 접근 제어

- [ ] `NEXT_PUBLIC_SERVICE_TYPE`이 `service2`가 아닌 환경에서 `/service2/*`가 404
- [ ] `/api/service2/loginless/session`이 `service2`가 아닌 환경에서 404(API 측 guard)

### 6. 면접 완료~리포트 확인까지

> session token의 company/job/jobId는 모두 `'service2'` 더미이므로, 면접 플로우 안에서 실제 Job을 조회하는 곳에서 막힐 가능성이 있다. 끝까지 통과하는지 확인하면서 진행한다.

- [ ] AI 면접을 끝까지 실시
- [ ] 실시 이력에서 리포트 확인 가능

### 7. 기존 서비스에 대한 영향 확인

- [ ] `entry` / `service1` 환경의 빌드·주요 동선에 영향이 없을 것

---

# 조사 내용

## 운영(service2)과 스테이징의 서버 설정 차분

스테이징(`app2-staging`)과 운영 Service2(`app1-service2-prod`)에서 다른 프런트 관련 설정 목록.
Service2 기능을 staging에서 동작시키려면 staging 쪽 값을 운영 Service2 상당으로 전환해야 한다(재배포 포함).

### 🔴 필수(Service2의 동작을 좌우함)

| 설정 위치 | 환경 변수 | staging 현재 | service2-prod | 비고 |
| -------- | -------- | ------------ | ------------- | ---- |
| Cloud Build 트리거 (substitution `_NEXT_PUBLIC_SERVICE_TYPE`) ＋ Next.js 빌드에 구워지므로 재빌드 필수 | `NEXT_PUBLIC_SERVICE_TYPE` | `entry` | `service2` | ★ `(service2)/layout.tsx`의 404 판정 키. 번들에도 inline되므로 **재빌드 필수** |
| Cloud Build 트리거 (substitution `_NEXT_PUBLIC_INTERVIEW_END_URL`) | `NEXT_PUBLIC_INTERVIEW_END_URL` | `/interview/result` | `/interview/thank-you/service2` | 면접 완료 후 이동 대상 |
| Cloud Build 트리거 (substitution `_NEXT_PUBLIC_TERMS_OF_SERVICE_PATH`) | `NEXT_PUBLIC_TERMS_OF_SERVICE_PATH` | `/app0-terms-of-service` | `/terms-of-service` | 이용약관 페이지 |

### 🟡 표시 문구 계열(Service2 브랜드에 맞춤)

| 설정 위치 | 환경 변수 | staging 현재 | service2-prod |
| -------- | -------- | ------------ | ------------- |
| Cloud Build 트리거 (substitution) | `NEXT_PUBLIC_SITE_TITLE` | `AI 아바타 면접` | `AI 아바타 면접 연습 Service2 × service1 취업` |
| Cloud Build 트리거 (substitution) | `NEXT_PUBLIC_SITE_SHORT_TITLE` | `AI 아바타 면접` | `AI 아바타 면접 연습` |
| Cloud Build 트리거 (substitution) | `NEXT_PUBLIC_SITE_DESCRIPTION` | `AI 아바타와 면접을 합니다.` | `AI 아바타와 모의 면접이나 면접 연습을 하고, 취업 활동 준비를 위한 피드백을 받을 수 있습니다.` |

### 🟢 그대로 OK(변경 불필요)

| 환경 변수 | 값(staging) | 이유 |
| -------- | ------------- | ---- |
| `NEXTAUTH_URL` | `https://app.stg.app2.app0-dev.example` | staging 도메인 그대로 OK. `route.ts`의 리다이렉트 대상 origin에 쓰일 뿐 |
| `NEXT_PUBLIC_INTERVIEW_LANGUAGE` | `ja` | 동일 |
| `NEXT_PUBLIC_INTERVIEW_SCENE` | `student` | 동일 |
| `NEXT_PUBLIC_ENTRY_URL` | `/interview-setup/enter-name` | 동일 |
| `NEXT_PUBLIC_INTERVIEW_URL` | `/interview/trial` | 동일 |
| Cognito / AlloyDB / Redis / GCS | staging용 값 | staging 것을 그대로 사용 |

### ⚠️ 설정에 관한 보충

- **`NEXT_PUBLIC_*`는 Next.js 빌드 시 번들에 구워지므로, Cloud Run의 환경 변수만 바꿔 써도 동작은 달라지지 않는다.** Cloud Build 트리거의 substitution 변수를 변경한 뒤 **frontend를 재빌드**해야 한다.
  - UI 조작 위치: Cloud Console > Cloud Build > 트리거 > 프런트엔드용 트리거 선택 > 「변수」 섹션
- `(service2)/layout.tsx`만은 Server Component라서 Cloud Run의 runtime 환경 변수에도 일단 반응하지만, 클라이언트 쪽 분기는 build 시 값으로 고정되므로 결국 재빌드가 필요.
- `NEXTAUTH_URL`은 staging 도메인 그대로 OK(`route.ts`의 리다이렉트는 `new URL('/service2/loginless', baseUrl)`로 조립할 뿐).