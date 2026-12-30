# 면접 횟수 리셋 조작 체크리스트

## 조작 전 확인

- [ ] session_id(또는 user_id + job_id)를 확인했다
- [ ] 대상 환경(운영 / 개발)을 확인했다
- [ ] AlloyDB 접근 권한이 있는지 확인했다

## Step 0: 정보 수집

### session_id 에서 시작하는 경우

- [ ] `interview_sessions` 에서 `user_id`, `job_id` 를 취득했다
- [ ] 취득한 user_id, job_id 를 오퍼레이터에게 확인했다

### user_interview_counts 확인

- [ ] `user_interview_counts` 의 현재 상태를 확인했다(count, total_count, reset_count)
- [ ] `user_interview_counts.id` 를 적어 두었다 → `______`

### 관련 세션·리포트 목록

- [ ] 해당 user_id + job_id 의 `interview_sessions` 목록을 취득했다
- [ ] 각 세션의 `feedback_reports` 존재 여부를 확인했다
- [ ] **삭제 대상 session_id 를 결정했다** → `______`, `______`

---

## Step 1: 횟수 리셋

대상 테이블: `user_interview_counts`

- [ ] 검증 SELECT: 갱신 전 상태를 확인했다
- [ ] UPDATE 실행: count → 0, reset_count + 1, last_reset_at → NOW()
- [ ] 검증 SELECT: 갱신 후 상태를 확인했다
  - [ ] count = 0 이 되어 있다
  - [ ] reset_count 가 +1 되어 있다
  - [ ] last_reset_at 이 갱신되어 있다
  - [ ] total_count 는 변하지 않았다

---

## Step 2: 리포트 비표시

대상 테이블: `feedback_reports`

- [ ] 검증 SELECT: 대상 세션의 리포트를 확인했다
- [ ] UPDATE 실행: deleted = true, deleted_at → NOW()
- [ ] 검증 SELECT: 갱신 후 상태를 확인했다
  - [ ] deleted = true 가 되어 있다
  - [ ] deleted_at 이 설정되어 있다

---

## Step 3: 세션 논리 삭제

대상 테이블: `interview_sessions`

- [ ] 검증 SELECT: 대상 세션의 상태를 확인했다
- [ ] UPDATE 실행: deleted = true, deleted_at → NOW()
- [ ] 검증 SELECT: 갱신 후 상태를 확인했다
  - [ ] deleted = true 가 되어 있다
  - [ ] deleted_at 이 설정되어 있다

---

## 조작 후 확인

- [ ] 최종 확인: 3개 테이블의 상태가 예상대로인지 확인했다
- [ ] 감사 기록을 작성했다(아래 템플릿 사용)

### 감사 기록 템플릿

| 항목 | 값 |
|------|-----|
| 실시 일시 | |
| 실시자 | |
| 대상 사용자 user_id | |
| 대상 구인 job_id | |
| user_interview_counts.id | |
| 리셋 전 count | |
| 리셋 후 reset_count | |
| 삭제한 session_id | |
| 삭제한 feedback_report_id | |
| 비고 | |
