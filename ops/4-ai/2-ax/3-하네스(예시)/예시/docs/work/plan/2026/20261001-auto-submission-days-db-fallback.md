# 자동 제출 배치의 일수를 DB 참조로 변경하는 설계·구현 계획

작성일: 2026-10-01
최종 갱신: 2026-10-01
상태: 진행 중

## 이 파일의 역할

company1/app1#2885의 설계와 구현 TODO를 둔다.

- 상류: company1/app1#2885(#2855의 범위를 좁힌 것)
- 관련: `plan/2026/20260928-auto-submission-ats-independence.md`(#2855의 전체 계획. 본 plan 대응 중에는 보류)
- 정본 리포지토리: app1-frontend

## 전제

관리 화면(app1 web의 모집 편집)에서 자동 제출 일수를 `job_ats_configs`에 저장할 수 있지만, 일일 배치는 하드코딩된 `configs`만 보기 때문에 화면의 변경이 반영되지 않는다. 일수만 DB 참조로 바꿔 화면의 값이 적용되게 한다.

결정(2026-10-01, 담당자와 주고받으며 확정):

- 대상 모집은 **config에 실린 모집만**(현행과 동일. 상세는 「이번 대상 범위」)
- **일수만** DB를 우선하고, 행이 없으면 config의 `daysAfter`를 사용한다
- `atsInfo`를 포함한 그 밖의 설정은 모두 config에서 가져온다
- config는 `scripts/batch/config/` 아래로 분리해 낸다

### 이번 대상 범위

**config에 실린 모집만** 대상으로 한다(기업 단위가 아니라 모집 단위). config에 실린 기업이라도 config에 엔트리가 없는 모집은 대상으로 하지 않는다.

| 범위                                                              | 취급                                                                                                     |
| ----------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| config에 실린 모집                                                | 대상. 일수는 DB 우선, 없으면 config. `atsInfo`는 config                                                  |
| config에 실린 기업의, config에 없는 모집(DB에만 행이 있음)        | **대상 외**                                                                                              |
| config에 실려 있지 않은 기업                                      | 대상 외. 관리 화면에서 일수를 설정할 수 있지만(`job_ats_configs`에 행이 생김), 자동 제출은 되지 않는다(현행과 동일) |

대상 외로 한 「DB에만 행이 있는 모집」은 2026-10-01 운영 SQL 기준 다음 8건(`planned` 합계 107건).

| 기업         | 모집                                                 | ATS(config)   | planned |
| ------------ | ---------------------------------------------------- | ------------- | ------- |
| company35       | `company35-567d4b96-0cb8-40d0-a74e-dd4d85894dd0`        | 없음          | 6       |
| company32      | `company32-first-c5d3a536-6255-4c98-a838-0bda0ae7ab09` | 없음          | 6       |
| company36 | `company36-f391b53c-f9e5-4f78-ab02-f77a52d0298d`  | 없음          | 2       |
| company2 | `company2-bf1ba71a-bb96-4c2e-a46f-24d22cef41aa`  | ats1         | 44      |
| company2 | `company2-474a8769-fd82-4e77-add6-3b08ae650ca8`  | ats1         | 4       |
| company7      | `company7-a73d3287-af45-4cbc-a12a-13df66f93e84`       | ats1         | 3       |
| company7      | `company7-e1c7b3a5-9d2e-4481-a5da-de10df08d9e3`       | ats1         | 1       |
| company3      | `company3-b424197f-6f39-48cd-a9d7-4f424b2b3822`       | ats3           | 41      |

대상 외로 하는 이유: config에 엔트리가 없어 `atsInfo`를 가져올 수 없다. 대상으로 하면 ATS 연동 기업(company2 / company7 / company3) 분은 ATS에 전송되지 않은 채 `submitted`가 된다. 또한 지금까지 한 번도 자동 제출된 적이 없는 모집이므로, 첫 실행에서 쌓여 있던 `planned`가 일괄 제출된다. 자동 제출하고 싶은 모집은 기존대로 config에 추가한다.

스코프 외:

- 분 단위 배치(`scripts/batch/minutely/auto-submission.ts`)
- 어떤 리포트를 보낼지(`atsInfo.version` / `pdfTypes`)
- #2855의 하위 issue / PR(보류)

## 설계

### 용어

| 용어      | 의미                                                                                       |
| --------- | ------------------------------------------------------------------------------------------ |
| config    | `scripts/batch/config/auto-submission.ts`의 설정. 키마다 모집 × max/default의 1개 엔트리   |
| DB의 일수 | `job_ats_configs.days_after_max` / `days_after_default`(`deleted = false`인 행)            |

### 플로우

```mermaid
flowchart TD
  A[일일 배치 기동] --> B[config의 jobCode를 모은다]
  B --> C[job_ats_configs를 jobCode IN ... 으로 1회 조회]
  C --> D{각 config 엔트리: DB에 행이 있음?}
  D -- 있음 --> E[isMaxInterview ? days_after_max : days_after_default]
  D -- 없음 --> F[config의 daysAfter]
  E --> G[processAutoSubmission 인수는 현행과 동일·atsInfo는 config]
  F --> G
```

- DB 조회에 실패하면 배치 전체를 에러로 처리한다(config로 조용히 되돌리면, 화면에서 바꾼 일수가 적용되지 않은 채 알아차릴 수 없다)
  - 채택하지 않은 안: 실패 시 config로 fallback
- 엔트리마다 사용한 일수와 출처(`db` / `config`)를 로그에 남긴다

### 데이터

- 읽기만 한다. `job_ats_configs`(`prisma/schema.prisma:215`)의 `job_code` / `days_after_max` / `days_after_default` / `deleted`
- migration 없음

### 코드

| 파일                                                 | 변경                                                                                                     |
| ---------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `scripts/batch/config/auto-submission.ts`(신규)      | `configs`를 그대로 옮긴다. 타입 `AutoSubmissionConfig = Omit<AutoSubmissionParams, 'dryRun'>`            |
| `src/services/batch/auto-submission-days.ts`(신규)   | 일수 결정. 순수 함수 `resolveDaysAfter(config, dbDays)`와 DB 조회 `findJobDaysAfter(prisma, jobCodes)`   |
| `scripts/batch/daily/auto-submission.ts`             | config를 import하고, 루프 전에 DB의 일수를 1회 조회해 `daysAfter`를 교체한다                             |

- `processAutoSubmission()`의 시그니처는 바꾸지 않는다. 분 단위 배치에 영향 없음
  - 채택하지 않은 안: 서비스 안에서 jobCode마다 DB를 조회(분 단위 배치에도 적용되어 버림)

## 릴리스 전 확인(2026-10-01 운영 SQL 결과)

전환으로 일수가 바뀌는 모집이 7건 있다. DB 값을 옳은 것으로 본다는 전제지만, 아래 3건은 의도한 값인지 릴리스 전에 확인한다.

| 모집                                           | config(현행)                        | DB(전환 후)   |
| ---------------------------------------------- | ----------------------------------- | ------------- |
| `company39-a37a198d-888f-42f2-ac19-f4c19ffbf203`     | 0 / 0(5/22 모집 종료로 0으로 변경)  | 1 / 100       |
| `company37-924d6a06-f822-431b-add4-ba735c9adf0d` | 1 / 7                               | 0 / 0(즉시)   |
| `company38-0d3b1738-4a6d-4895-a286-d26f7ae45943`  | 1 / 7                               | 0 / 0(즉시)   |

나머지 4건(company33-d9365c96 / company39-eea135a7 / company3-14c03d6c / company3-75933373)은 default가 7→3 또는 2→1로 짧아진다.

## TODO

### Step 1: config 분리와 일수의 DB 참조

- [x] `scripts/batch/config/auto-submission.ts`로 `configs`를 옮긴다(내용은 변경 없음. 이동 전후로 `JSON.stringify`가 일치하는 것을 확인)
  - 확인 결과: 266개 엔트리 일치. export 이름은 `dailyAutoSubmissionConfigs`
- [x] `resolveDaysAfter` / `findJobDaysAfter`를 추가하고 테스트를 작성한다(행 있음 max / 행 있음 default / 행 없음 / deleted 행은 무시)
  - `src/services/batch/auto-submission-days.ts` / `__tests__/auto-submission-days.test.ts`(6건)
- [x] 일일 배치를 교체하고 로그에 일수와 출처를 남긴다
- [x] 확인: type-check / test / lint, 로컬 DB에서 `--dry-run`을 실행해 로그의 출처를 확인
  - 확인 결과: tsc(tsconfig.json / tsconfig.batch.json)·eslint·vitest(batch 43건) 통과. 로컬 dry-run은 정상 종료, 로컬 DB에 해당 행이 없어 전체 266건이 `config`. `db` 경로는 단위 테스트로 확인
- [ ] 확인: QA에서 `--dry-run`

### Step 2: 릴리스

- [ ] 위 표 3건의 DB 값을 비즈니스 쪽에 확인(필요하면 관리 화면에서 수정)
- [ ] 운영 반영 후, 첫 실행 로그에서 `db` / `config` 건수를 확인

## 참조

- `scripts/batch/daily/auto-submission.ts`(현행 config 2151행)
- `src/services/batch/auto-submission.ts:17-33`(`AutoSubmissionParams`), `:188`(`getJobMeta`)
- `tsconfig.batch.json`(`scripts/batch/**/*.ts`를 빌드 대상에 포함)
- 사전 확인 SQL: config의 (company_code, job_code, days_max, days_default)를 VALUES로 삽입하고, `job_ats_configs`(deleted = false)와 job_code로 대조해 일수 차이를 뽑은 것
