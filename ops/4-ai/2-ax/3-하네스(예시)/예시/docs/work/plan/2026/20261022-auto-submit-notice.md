# 지원자 화면의 자동 제출 안내 설계·구현 계획

작성일: 2026-10-22
최종 갱신: 2026-11-06
상태: 진행 중

## 이 파일의 역할

지원자의 종료 화면에 내보내는 자동 제출 안내를 관리 화면의 자동 제출 설정과 일일 배치의 실행 시각에 맞추는 설계와 구현 TODO를 둔다.

- 상류: `discussion/2026/20261022-auto-submit-notice.md`
- 관련: PR #6076(Step 1), PR #6201(Step 2)

## 전제

종료 화면의 안내는 「상한에 도달하면 다음 날, 그 밖에는 1주일 후의 AM 9:00」를 화면에 직접 써 두고 있어, 관리 화면에서 설정한 일수 및 일일 배치의 실행 시각(6:00)과 맞지 않는다. 또한 실제로는 자동 제출되지 않는 모집에도 안내가 나온다.

따르는 결정: D-1(API가 일수를 반환), D-2(안내를 내지 않는 범위), D-3(AM 6:00), D-4(날짜 표현 방식), D-5(company3사는 대상 외), D-6(면접 이력은 별도 PR)

스코프 외: company3사의 2개 화면, 일일 배치의 횟수 세는 방식(리포트 건수가 상한을 넘은 사람이 일수에 따른 제출에서 빠지는 건), config와 `job_ats_configs`의 일수를 계속 일치시키는 장치

## 설계

### 용어

- 자동 제출 안내: 종료 화면의 「제출 버튼을 누르지 않아도 선택된 답변이 ◯◯ AM 6:00에 자동으로 제출됩니다.」
- 상한 도달 시 일수: `job_ats_configs.days_after_max`. 면접 횟수가 횟수 제한에 도달한 지원자에게 사용한다
- 평상시 일수: `job_ats_configs.days_after_default`. 횟수 제한에 도달하지 않은 지원자에게 사용한다

### 데이터

사용하는 컬럼(변경·migration 없음):

| 테이블                  | 컬럼                                                                           | 역할                                           |
| ----------------------- | ------------------------------------------------------------------------------ | ---------------------------------------------- |
| `jobs`                  | `interview_limit`                                                              | NULL이면 자동 제출되지 않는다                  |
| `job_ats_configs`       | `days_after_max` / `days_after_default` / `auto_submit_after_days` / `deleted` | 일수와, 일수에 따른 자동 제출의 on/off         |
| `user_interview_counts` | `count`                                                                        | 지원자의 면접 횟수(기존. 상한 도달 판정에 사용) |

config로 처리되는 모집의 일수는 config의 값이지만, 2026-10-13에 전건을 `job_ats_configs`와 일치시켰다. 표시는 `job_ats_configs`를 정본으로 한다.

### 함수(`src/libs/auto-submit-notice.ts`·신규)

- `AutoSubmitDays` 타입: `{ max: number; default: number }`
- `resolveAutoSubmitDays(job)`: `interviewLimit`와 `atsConfig`로부터 `AutoSubmitDays | null`을 반환한다. 다음 중 하나라면 `null`
  - `interviewLimit`가 null
  - `atsConfig`가 null(행 없음), 또는 `deleted`
  - `autoSubmitAfterDays`가 false
- `formatAutoSubmitTiming(days, currentCount, limit)`: `currentCount >= limit`이면 `days.max`, 그 밖(`limit`가 null인 경우 포함)은 `days.default`를 선택해 「다음 날 AM 6:00」처럼 날짜와 시각을 반환한다. 날짜는 0·1은 「다음 날」, 7은 「1주일 후」, 그 밖은 「N일 후」. 시각은 일일 배치의 실행 시각이며, 함수 안의 상수에 한 곳만 쓴다
  - 채택하지 않은 안: 상한 도달 판정을 지금 화면과 같은 `===`로 하는 것(횟수가 상한을 넘었을 때 평상시 일수가 나온다)

### API·화면

`GET` / `POST /api/users/[userId]/jobs/[jobId]`(`src/app/api/users/[userId]/jobs/[jobId]/route.ts`)

- `job.atsConfig`의 select에 `daysAfterMax` / `daysAfterDefault`를 추가
- 응답에 `autoSubmitDays: AutoSubmitDays | null`을 추가(`resolveAutoSubmitDays`의 결과)
- `autoSubmitAfterDays`는 남긴다(company3사의 2개 화면과 면접 이력 화면이 사용)
- 인가·그 밖의 항목은 바꾸지 않는다

hook의 응답 타입(`custom-result/hooks/use-get-interview-limit.hook.ts`·`result/hooks/use-get-interview-limit.hook.ts`)에 `autoSubmitDays: AutoSubmitDays | null`을 추가

종료 화면 6개 화면(`result-with-submission` / `result-with-report` / `custom-result`의 `default-limited` / `company4` / `company2` / `ats1`)

- 표시 조건: `!hasSubmittedReport && interviewLimit?.autoSubmitDays`(`autoSubmitAfterDays`에서 교체)
- 문구: 날짜와 시각 부분을 `formatAutoSubmitTiming(interviewLimit.autoSubmitDays, interviewLimit.currentCount, interviewLimit.limit)`로 한다. 「선택된 답변이」「최신 답변이」 등의 주어는 화면별 현재 표기 그대로

## TODO

### Step 1: API와 종료 화면 6개 화면(base `release/20261104`)

- [x] `src/libs/auto-submit-notice.ts`와 단위 테스트(`resolveAutoSubmitDays`가 null이 되는 4가지 조건과 값을 반환하는 경우, `formatAutoSubmitTiming`의 상한 미만·딱 상한·초과·횟수 제한 없음과 0 / 1 / 2 / 7 / 14일)
- [x] API의 GET / POST에 `autoSubmitDays`를 추가하고, `__tests__/route.test.ts`에 GET / POST 분기를 추가
- [x] hook 2개의 타입에 `autoSubmitDays`를 추가
- [x] 종료 화면 6개 화면의 표시 조건과 문구를 변경
- [ ] 품질 게이트(format / type-check / lint / test)
- [ ] QA 환경에서 확인: 1/1·1/7·7/7 모집에서 1회차와 상한 도달 시에 「다음 날」「1주일 후」가 나온다 / 횟수 제한 없음·행 없음·자동 제출 off 모집에서 안내가 나오지 않는다

### Step 2: 면접 이력 화면(Step 1의 PR에 이어 붙임)

- [x] `recruitment-flow/interview-history`의 안내를 `autoSubmitDays`와 `formatAutoSubmitTiming`에 맞춘다
- [ ] 품질 게이트·QA 환경에서 확인

## 참조

- `src/app/api/users/[userId]/jobs/[jobId]/route.ts:17`(응답 타입), `:33`(`resolveAutoSubmitAfterDays`), `:88` / `:172`(atsConfig의 select), `:124` / `:287`(응답)
- `src/components/contents/result/result-with-submission/result-with-submission.tsx:408`, `result-with-report/result-with-report.tsx:397`
- `src/components/contents/custom-result/default-limited/result.tsx:383`, `company4/result.tsx:374`, `company2/result.tsx:371`, `ats1/result.tsx:376`
- `src/components/contents/recruitment-flow/interview-history/interview-history.tsx:90`
- `src/services/batch/auto-submission.ts`(일일 배치의 일수 취급·`getJobMeta`)
