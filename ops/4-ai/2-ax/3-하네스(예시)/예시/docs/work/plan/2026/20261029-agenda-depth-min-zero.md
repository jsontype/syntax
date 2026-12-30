# 어젠다 심층 질문 횟수 하한 0 폐지 설계·구현 계획

작성일: 2026-10-29
최종 갱신: 2026-10-29
상태: 진행 중

## 이 파일의 역할

심층 질문 횟수의 하한을 1부터로 하는 변경과, 일문일답의 0~0을 NULL로 만드는 SQL을 둔다. 결정 경위는 discussion, 사실은 research에 둔다.

- 상류: `research/2026/20261029-agenda-depth-min-zero.md`, `discussion/2026/20261029-agenda-depth-min-zero.md`
- 관련: app1 PR #3458
- 정본 리포지토리: app1-frontend(코드 변경은 app1의 web)

## 전제

- 심층 질문 횟수 하한의 최솟값을 드롭다운과 저장 API 양쪽에서 1로 한다(D-1)
- 일문일답 이외의 하한 0(0~1) 기존 데이터는 CS가 관리 화면에서 고친다(D-2)
- 일문일답의 0~0은 SQL로 3개 열 모두 NULL로 한다(D-3)
- 스코프 밖: 0~0(이전 심층 질문 OFF의 예약값) 판정 로직, AI 면접 쪽 변경

## 설계

### API·화면(app1 web)

- `DEPTH_MIN_LOWER_BOUND`·`buildDepthMinOptions`를 삭제하고, 횟수의 하한·상한 모두 같은 선택지(1~10, 라이트 플랜 1~2)로 한다
- 저장 API(`validateDepthRange`·`isAllowedDepthRange`)도 하한 1부터. 하한 0은 400
- 0~0은 `isDepthDisabled`로 범위 체크 전에 통과시키는 것은 그대로. 일문일답의 처리는 바꾸지 않는다

### 데이터

- 대상: 운영 app2-entry-interview-prod의 `job_interview_sections` 중 일문일답이며 0~0인 70건(section_id는 research §3)
- 변경: `depth_mode`·`depth_min`·`depth_max`를 NULL로, `updated_at`을 갱신
- 면접에 미치는 영향: 확인 단계가 있는 16종의 60건(12개 기업·22개 모집)은 답변이 모호할 때 확인을 1회 하게 된다. health_condition·offer_status의 10건은 바뀌지 않는다(research §1-2, §3)
- UPDATE는 section_id에 더해 일문일답의 code와 0~0을 조건에 넣는다. 실행 전까지 관리 화면에서 다시 저장된 행(이미 NULL)이나 일문일답 이외의 행을 고쳐 쓰지 않기 위해서

```sql
BEGIN;

-- 대상 특정(일문일답 질문이며 0~0인 것. 여기서 나온 id가 아래 IN의 70건과 일치하는지 확인한다)
SELECT s.id, j.company_code, c.job_code, m.code AS section_code, s.depth_mode, s.depth_min, s.depth_max, s.updated_at
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id AND c.deleted = false
JOIN jobs j ON j.id = c.job_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.deleted = false
  AND s.depth_mode = 'count'
  AND s.depth_min = 0
  AND s.depth_max = 0
  AND m.code IN ('offer_status', 'health_condition', 'work_location', 'work_start_date', 'transportation', 'salary', 'vacation', 'holiday_work', 'long_vacation', 'social_insurance_status', 'reason_for_retirement', 'dormitory', 'employment_dual_work', 'employment_type', 'parttime_daily_hours', 'parttime_term', 'parttime_weekly_days', 'parttime_weekly_hours')
ORDER BY s.id;

-- 변경 전
SELECT s.id, j.company_code, c.job_code, m.code AS section_code, s.depth_mode, s.depth_min, s.depth_max, s.updated_at
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN jobs j ON j.id = c.job_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.id IN (448, 449, 452, 453, 455, 456, 458, 459, 460, 462, 463, 578, 579, 640, 644, 702, 711, 741, 742, 787, 798, 799, 804, 805, 816, 817, 822, 823, 828, 829, 834, 835, 840, 841, 846, 847, 948, 949, 950, 951, 952, 953, 954, 955, 956, 957, 958, 1015, 1016, 1104, 1105, 1127, 1128, 1129, 1131, 1132, 1133, 1134, 1135, 1136, 1137, 1138, 1192, 1221, 1222, 1232, 1233, 1281, 1283, 1315)
ORDER BY s.id;

UPDATE job_interview_sections s
SET depth_mode = NULL, depth_min = NULL, depth_max = NULL, updated_at = now()
FROM interview_section_masters m
WHERE m.id = s.section_master_id
  AND s.id IN (448, 449, 452, 453, 455, 456, 458, 459, 460, 462, 463, 578, 579, 640, 644, 702, 711, 741, 742, 787, 798, 799, 804, 805, 816, 817, 822, 823, 828, 829, 834, 835, 840, 841, 846, 847, 948, 949, 950, 951, 952, 953, 954, 955, 956, 957, 958, 1015, 1016, 1104, 1105, 1127, 1128, 1129, 1131, 1132, 1133, 1134, 1135, 1136, 1137, 1138, 1192, 1221, 1222, 1232, 1233, 1281, 1283, 1315)
  AND s.deleted = false
  AND s.depth_mode = 'count'
  AND s.depth_min = 0
  AND s.depth_max = 0
  AND m.code IN ('offer_status', 'health_condition', 'work_location', 'work_start_date', 'transportation', 'salary', 'vacation', 'holiday_work', 'long_vacation', 'social_insurance_status', 'reason_for_retirement', 'dormitory', 'employment_dual_work', 'employment_type', 'parttime_daily_hours', 'parttime_term', 'parttime_weekly_days', 'parttime_weekly_hours');

-- 변경 후
SELECT s.id, j.company_code, c.job_code, m.code AS section_code, s.depth_mode, s.depth_min, s.depth_max, s.updated_at
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN jobs j ON j.id = c.job_id
JOIN interview_section_masters m ON m.id = s.section_master_id
WHERE s.id IN (448, 449, 452, 453, 455, 456, 458, 459, 460, 462, 463, 578, 579, 640, 644, 702, 711, 741, 742, 787, 798, 799, 804, 805, 816, 817, 822, 823, 828, 829, 834, 835, 840, 841, 846, 847, 948, 949, 950, 951, 952, 953, 954, 955, 956, 957, 958, 1015, 1016, 1104, 1105, 1127, 1128, 1129, 1131, 1132, 1133, 1134, 1135, 1136, 1137, 1138, 1192, 1221, 1222, 1232, 1233, 1281, 1283, 1315)
ORDER BY s.id;

-- COMMIT;
-- ROLLBACK;
```

## TODO

### Step 1: 하한의 최솟값을 1로 한다(app1 web)

- [ ] app1 PR #3458(Draft, base: release/20261104). type-check·lint·관련 vitest 3개 파일(160건) pass. e2e는 미실행

### Step 2: 일문일답 이외의 하한 0을 CS가 고친다

- [ ] company46(section_id 1867)의 심층 질문 횟수를 CS가 관리 화면에서 다시 설정한다. Step 1 릴리스 후에 열면 플랜 기본값(3~5회)이 표시되므로(research §5), 릴리스 후에 고치는 경우에는 횟수를 다시 선택해 저장한다

### Step 3: 일문일답의 0~0을 NULL로 한다

- [ ] SQL의 「대상 특정」에서 나온 id가 IN의 70건과 일치하는지 확인한다(늘었으면 IN에 추가)
- [ ] 위 SQL을 운영에서 실행한다. UPDATE가 70행이고 변경 후가 3개 열 모두 NULL인 것을 확인하고 COMMIT

## 참조

- app1 `services/web/src/types/agenda.ts`(`isDepthDisabled`·`hasNoDepth`·`SECTION_GROUPS`)
- app1 `services/web/src/libs/interview-config.server.ts`（`validateDepthRange`）
- app1 `services/web/src/types/company-feature-settings.ts`（`isAllowedDepthRange`）
