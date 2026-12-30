# 어젠다 심층 질문 횟수 하한 0 조사

작성일: 2026-10-29
최종 갱신: 2026-10-29
상태: 완료

## 이 파일의 역할

심층 질문 횟수의 하한 0이 면접에서 어떻게 동작하는지, 왜 선택할 수 있는지, 운영에 얼마나 저장되어 있는지의 사실을 둔다. 판단은 discussion에 둔다.

- 하류: `discussion/2026/20261029-agenda-depth-min-zero.md`
- 관련: app1 issue #2363, app1 issue #2368, app1 PR #3458

## 목적과 범위

- 질문: 심층 질문 횟수를 0~1회로 하면 심층 질문이 0회가 될 수 있는가. 하한 0은 왜 선택할 수 있는가. 운영에 하한 0인 질문은 얼마나 있는가
- 조사 시점: app1-ai-backend origin/main, app1 origin/release/20261104(f009c383b), 운영 DB는 2026-10-29
- 대상 외: dev / staging의 DB, 심층 질문을 시간으로 설정한 질문(시간의 하한은 1분부터라 0을 저장할 수 없다)

## 결론

- 심층 질문이 있는 질문에서는 0~1회여도 심층 질문이 반드시 1회 들어간다. 하한 0은 1과 같은 동작이 된다
- 화면의 「일문일답」 그룹 18종은 AI 면접에서는 모두 예/아니오 질문이고, 심층 질문 단계가 없는 것은 health_condition·offer_status 2종뿐이다. 나머지 16종은 답변이 모호할 때 확인을 1회 한다
- 하한 0은 #2363에서 일문일답을 0~1회로 저장하기 위해 들어갔고, #2368에서 일문일답이 NULL 저장으로 바뀐 뒤에도 모든 질문의 하한 선택지에 남아 있다
- 운영에서 하한 0인 질문은 일문일답 이외의 0~1이 1건(company46), 일문일답의 0~0이 70건(15개 기업·27개 모집)
- 확인 단계가 있는 16종에서는 0~0은 답변이 모호해도 확인하지 않고, NULL은 YAML의 0~1로 판정해 모호하면 확인한다. 운영의 0~0 중 60건(12개 기업·22개 모집)이 해당한다. 화면·저장 API에서는 0~0과 NULL을 똑같이 취급한다

## 사실

### 1. 하한 0일 때의 면접 동작

- 질문은 내부에서 `start`(메인 질문)와 `ing`(심층 질문) 단계로 나뉘고, 단계의 순서는 질문별 YAML의 `status_list`로 정해진다(app1-ai-backend `app/services/section_transition_manager.py`의 `_initialize_section_status_list`)
- `start`의 답변 뒤에는 평가하지 않고 다음 단계로 넘어간다. 횟수·상한 판정은 `ing`의 답변 뒤에만 한다(`app/services/dialogue_manager.py`의 `_update_status`)
- 첫 `ing` 답변을 판정하는 시점에 횟수는 1이다. 상한이 1이면 도달로 보고 다음 질문으로 넘어간다(`app/services/evaluating_quality_of_dialogue.py`의 `_is_turns_and_time_sufficient` / `_evaluate_min_max_threshold`)
- 심층 질문이 있는 질문(예: `app/yaml/sections/self_pr/config.v1.yaml`의 `status_list`는 `start` → `ing`)은 하한 0이어도 심층 질문이 1회 들어간다
- 예/아니오 질문(YAML의 `section_type: binary_question`) 중 `skip_on_good_evaluation: true`인 것은, `start`의 답변 뒤 `ing`로 옮겨 가 그 자리에서 답변을 평가한다(`_update_status`의 binary_question 분기). 좋은 답변이면 다음 질문으로 넘어가고, 그렇지 않으면 `ing`에 머물며 확인을 1회 한다
  - DB의 심층 질문 설정이 횟수 0~0일 때는, 평가 전의 횟수 판정(횟수 0으로 상한 0에 도달)에서 다음 질문으로 넘어간다. 답변이 모호해도 확인하지 않는다
  - DB의 심층 질문 설정이 NULL일 때는 YAML의 `evaluation`(예: `app/yaml/sections/holiday_work/config.v4.yaml`은 `[0, 1, "check_enough_can_transfer", ...]`)으로 판정해, 모호하면 확인한다
- 예외: 지원자의 등록 내용별로 반복해서 묻는 예/아니오 질문은 `start`에서 평가한다(`_update_status`의 `is_dynamic_binary_question_start`)

### 1-2. 일문일답 그룹 질문의 단계

화면의 「일문일답」 그룹(app1 `services/web/src/types/agenda.ts`의 `SECTION_GROUPS`) 18종의 YAML(app1-ai-backend origin/main의 `app/yaml/sections/<code>/config.v1〜v5.yaml`). parttime_weekly_days의 v2만 `section_type` 지정이 없다.

| `status_list` | 질문 | 0~0과 NULL에서 동작이 달라지는가 |
|---|---|---|
| `start`만 | health_condition, offer_status | 달라지지 않는다(확인 단계가 없다) |
| `start` → `ing` | holiday_work, long_vacation, salary, vacation, work_location, work_start_date, transportation, social_insurance_status, reason_for_retirement, dormitory, employment_dual_work, employment_type, parttime_daily_hours, parttime_term, parttime_weekly_days, parttime_weekly_hours | 달라진다(0~0은 확인하지 않고, NULL은 모호하면 확인한다) |

### 2. 하한 0을 선택할 수 있게 된 경위(app1 web)

- #2363(커밋 7b5f8d421): 일문일답을 0~1회로 저장하기 위해 `DEPTH_MIN_LOWER_BOUND = { time: 1, count: 0 }`을 넣고, 횟수 하한의 선택지와 저장 API의 검사에서 0을 허용했다. 대상은 일문일답에 한정되지 않고 전체 질문
- #2368: 일문일답을 0~1회로 저장하면 라이트 플랜의 질문 수에서 「심층 질문 있음」의 할당분을 쓰기 때문에, 일문일답의 저장값을 3개 컬럼 모두 NULL로 바꿨다. 기존 데이터는 이관하지 않았다
- origin/release/20261104 시점에 `DEPTH_MIN_LOWER_BOUND`는 `services/web/src/types/agenda.ts:138`, 하한의 선택지는 `services/web/src/libs/agenda.ts:17`의 `buildDepthMinOptions`, 저장 API의 검사는 `services/web/src/libs/interview-config.server.ts:81`

### 3. 운영의 하한 0 건수

app2-entry-interview-prod(`entry_interview_replica`). 삭제되지 않은 `job_interview_sections` 중, 모집의 `job_interview_configs`도 삭제되지 않은 것. app1-service1-prod(`service1_replica`)와 app1-service2-prod(`service2_replica`)는 `job_interview_sections`가 0건.

| 종류 | 심층 질문 횟수 | 기업 수 | 모집 수 | 질문 수 |
|---|---|---|---|---|
| 일문일답 이외 | 0~1 | 1 | 1 | 1 |
| 일문일답 이외 | 0~0 | 0 | 0 | 0 |
| 일문일답 | 0~1 | 0 | 0 | 0 |
| 일문일답 | 0~0 | 15 | 27 | 70 |

일문일답 이외(0~1)의 명세:

| 기업 | 모집 code | 모집명 | section_id | 질문 code | 심층 질문 횟수 | 작성 일시(JST) | 갱신 일시(JST) |
|---|---|---|---|---|---|---|---|
| company46 | company46-feb4945a-662e-48b7-afc8-46ab9543b066 | company46 경비원 모집 | 1867 | company_motivation | 0~1 | 2026-10-15 09:57 | 2026-10-26 15:36 |

일문일답(0~0)의 기업별 내역:

| 기업 | 모집 수 | 질문 수 | 질문 code(건수) | 최종 갱신일 |
|---|---|---|---|---|
| company100 | 3 | 6 | holiday_work 3, long_vacation 3 | 2026-08-26 |
| baito-company12 | 2 | 2 | long_vacation 2 | 2026-08-26 |
| company101 | 1 | 2 | holiday_work 1, reason_for_retirement 1 | 2026-09-01 |
| company23 | 1 | 1 | health_condition 1 | 2026-08-26 |
| company44 | 1 | 2 | holiday_work 1, long_vacation 1 | 2026-09-03 |
| company56-company | 1 | 2 | work_start_date 1, salary 1 | 2026-08-04 |
| company37 | 1 | 1 | health_condition 1 | 2026-08-31 |
| company102 | 2 | 4 | holiday_work 2, long_vacation 2 | 2026-08-26 |
| company22-crew | 2 | 2 | health_condition 2 | 2026-09-08 |
| company67 | 1 | 1 | work_location 1 | 2026-08-26 |
| company103 | 3 | 6 | holiday_work 3, long_vacation 3 | 2026-08-26 |
| company1 | 5 | 33 | 11종 × 각 3(vacation, holiday_work, long_vacation, social_insurance_status, reason_for_retirement, work_location, work_start_date, transportation, salary, offer_status, health_condition) | 2026-08-28 |
| company1-light | 1 | 2 | holiday_work 1, long_vacation 1 | 2026-08-28 |
| company1-part-time | 2 | 4 | holiday_work 2, long_vacation 2 | 2026-09-01 |
| company1admin | 1 | 2 | holiday_work 1, long_vacation 1 | 2026-08-26 |

일문일답 0~0의 section_id(70건):

```
448, 449, 452, 453, 455, 456, 458, 459, 460, 462, 463, 578, 579, 640, 644, 702, 711, 741, 742, 787, 798, 799, 804, 805, 816, 817, 822, 823, 828, 829, 834, 835, 840, 841, 846, 847, 948, 949, 950, 951, 952, 953, 954, 955, 956, 957, 958, 1015, 1016, 1104, 1105, 1127, 1128, 1129, 1131, 1132, 1133, 1134, 1135, 1136, 1137, 1138, 1192, 1221, 1222, 1232, 1233, 1281, 1283, 1315
```

일문일답 그룹의 code별 저장값(삭제되지 않은 행):

| 질문 | `ing` | NULL | 0~0 | 그 외 |
|---|---|---|---|---|
| health_condition | 없음 | 3 | 7 | 6 |
| offer_status | 없음 | 0 | 3 | 0 |
| holiday_work | 있음 | 11 | 17 | 0 |
| long_vacation | 있음 | 12 | 18 | 0 |
| work_start_date | 있음 | 3 | 4 | 0 |
| work_location | 있음 | 1 | 4 | 0 |
| employment_dual_work | 있음 | 2 | 0 | 0 |
| reason_for_retirement | 있음 | 0 | 4 | 0 |
| salary | 있음 | 0 | 4 | 0 |
| social_insurance_status | 있음 | 0 | 3 | 0 |
| transportation | 있음 | 0 | 3 | 0 |
| vacation | 있음 | 0 | 3 | 0 |

0~0인 70건 중 `ing`를 가진 질문은 60건(12개 기업·22개 모집. company100, baito-company12, company101, company44, company56-company, company102, company67, company103, company1, company1-light, company1-part-time, company1admin).

### 4. 일문일답의 0~0과 NULL 취급의 차이

app1 origin/release/20261104 시점.

| 장면 | 0~0 | NULL | 근거 |
|---|---|---|---|
| AI 면접(health_condition·offer_status) | 확인 없음 | 확인 없음 | 사실 1-2(`ing`가 없다) |
| AI 면접(`ing`를 가진 16종) | 답변이 모호해도 확인하지 않는다 | 모호하면 확인을 1회 | 사실 1 |
| 질문 카드의 표시 | 심층 질문 없음 | 심층 질문 없음 | `services/web/src/types/agenda.ts:231`의 `hasNoDepth`가 `isDepthUnset`과 `isDepthDisabled`를 똑같이 취급한다 |
| 라이트 플랜의 질문 수 | 심층 질문 없는 할당분 | 심층 질문 없는 할당분 | 위와 같음 |
| 편집 화면 | 심층 질문 드롭다운을 표시하지 않는다. 저장하면 NULL | 왼쪽과 같음 | `resolveDepthValuesForSave` |
| 저장 API | 범위 검사 전에 통과시킨다 | 통과시킨다 | `services/web/src/libs/interview-config.server.ts:72`의 `isDepthDisabled` |

### 5. 하한 0인 일문일답 이외의 질문을 하한 1부터인 화면에서 열었을 때

app1 PR #3458의 변경 후, 하한 0인 행을 편집 화면에서 열면 `resolveDepthSetting`이 범위 밖의 값을 플랜 기본값(표준은 3~5회)으로 치환해 표시하고, 그대로 저장하면 그 값이 된다(`services/web/src/components/features/agenda-item-form/agenda-item-form.tsx:77`, `.../agenda-item-edit-form.tsx:63`). PR #3458 리뷰에서 확인.

## 미확인 사항

- dev / staging의 건수는 조사하지 않았다
- 0~0인 행에서 모호한 답변에 확인이 들어가지 않았다는 것은 운영 대화 로그로 확인하지 않았다(사실 1은 코드에 근거)

## 참조

- 건수 쿼리(`bq query --project_id=app2-entry-interview-prod`, 연결 `asia-northeast1.entry_interview_replica`. 일문일답의 code는 `services/web/src/types/agenda.ts`의 `SECTION_GROUPS` 「일문일답」 18종):

```sql
select
  case when m.code in (<일문일답 code 18종>) then 'one_shot' else 'normal' end as kind,
  j.company_code, c.job_code, j.title as job_title,
  s.id as section_id, m.code as section_code,
  s.depth_mode, s.depth_min, s.depth_max, s.created_at, s.updated_at
from job_interview_sections s
join job_interview_configs c on c.id = s.job_interview_config_id and c.deleted = false
join jobs j on j.id = c.job_id
join interview_section_masters m on m.id = s.section_master_id
where s.deleted = false and s.depth_min = 0
```
