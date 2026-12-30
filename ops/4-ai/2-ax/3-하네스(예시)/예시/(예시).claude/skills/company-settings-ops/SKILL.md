---
name: company-settings-ops
description: >
  기업 설정 SQL 직접 변경의 운영 가이드. 관리 화면에서 설정할 수 없는 기업 설정
  (interviewUrl 전환·모집 기간 연장·DB 아젠다 조작·자동 제출 설정·
  심층 질문 계열 설정의 안내 경로)을, 사업 측 요청부터 대상 특정→SQL 생성→승인→
  실행 기록까지 안전하게 처리한다. 「설정 변경 요청」「interviewUrl 변경」「기간 연장」
  「아젠다 삭제」「자동 제출 설정」「기업 설정 SQL」「db-ops」로 발동.
globs:
alwaysApply: false
---

# 기업 설정 SQL 운영 스킬(company-settings-ops)

## 개요

seed/dump 폐지(DB 일원화) 후, 관리 화면에서 설정할 수 없는 기업 설정은 이 스킬을 거친
SQL 직접 변경으로 대응한다. 대상 작업은 [query-templates.md](query-templates.md)의
카탈로그를 따른다. 카탈로그에 없는 요청은 그때그때 설계하고, 실행 후 카탈로그에 추가한다.

폐지 대상은 app1-frontend 의 Company/Job 계열 seed 와 dump 자동 동기화.
섹션 마스터 등의 master seed CSV(web 쪽)는 계속 유지되며,
해당 테이블의 DB 직접 변경은 CSV 와의 괴리에 주의(안전 규약 참조).

## 운영 흐름

```
사업 측 요청(request-template.md 형식으로 접수)
  │
  ▼
1. 대상 특정(근거 확인 필수·지도는 실제 땅이 아니다)
   - company_code / job_code를 DB 실데이터로 확인(요청문의 명칭만으로 확정하지 않는다)
   - 현재 값의 SELECT를 반드시 실행하고, 요청 내용과 현황의 차이를 확인
  │
  ▼
2. SQL 생성(query-templates.md의 템플릿 사용)
   - 정형: 사전 확인 SELECT → BEGIN → 변경 → 확인 SELECT → COMMIT
  │
  ▼
3. 위험도 판정(checklist.md의 Tier 표)
   - Tier1(가역·정형): 그대로 실행 가능
   - Tier2(비가역·영향 범위가 자명하지 않음·비정형 등. 상세는 checklist.md): 실행 전에 다른 엔지니어의 SQL 리뷰 필수
  │
  ▼
4. 실행(운영 / QA)
  │
  ▼
5. 실행 기록(docs/operations/db-ops/ 의 월별 파일 YYYY-MM.md 에 추가 기록. 규약은 같은 디렉터리의 README.md)
   + 요청자에게 Slack 보고
```

## 안전 규약(전 작업 공통)

- **논리 삭제를 우선한다**. 물리 DELETE는 기본 금지.
  존재 판정이 `deleted=false`로 걸러지는 테이블(예: `job_interview_configs`)은
  논리 삭제로 목적(YAML 폴백 등)을 달성할 수 있다
- 변경 전에 **반드시 백업 SELECT**(변경 대상 행의 전체 컬럼)를 실행하고,
  출력을 실행 기록에 남긴다(롤백 재료)
- UPDATE / DELETE는 반드시 `BEGIN` → 영향 행 수·확인 SELECT → `COMMIT`의
  트랜잭션으로 감싼다. 예상 건수와 일치하지 않으면 `ROLLBACK`
- 마스터 계열 테이블(`interview_section_masters` 등)의 재활성화는,
  **다른 모집에 대한 영향 범위를 먼저 SELECT로 확인**한다(공유 마스터가 딸려서 부활하는 것 방지)
- seed CSV 기반 테이블(section master 등)은 DB 직접 변경이
  소스 오브 트루스와 어긋나지 않는지 확인한다(해당 CSV의 수정 PR이 정석인 경우가 있다)

## 환경과 승인(가결정·팀 리뷰에서 확정)

| 환경 | 승인 | 기록 |
| ------------------------------------------------ | ----------------------- | ---- |
| QA (dev) | 단독 실행 OK | 필수 |
| 운영 Tier1(가역·정형) | 실행 후 Slack 보고 | 필수 |
| 운영 Tier2(비가역·영향 범위가 자명하지 않음·비정형 등) | 실행 전 SQL 리뷰 필수 | 필수 |

Tier 정의의 정본은 [checklist.md](checklist.md). 이 표와 다른 경우에는 checklist.md 를 기준으로 한다.

## 관련 스킬·문서

- 과거의 교훈: [lessons-learned.md](lessons-learned.md)(작업 전에 반드시 확인)
- 면접 횟수 리셋: [interview-count-reset](../interview-count-reset/SKILL.md)(이 카탈로그의 일부·기존)
- 커스텀 기업 설정(구현+SQL 복합): [custom-company-setup](../custom-company-setup/SKILL.md)
- 실행 기록: `docs/operations/db-ops/README.md`
- 로드맵: `docs/work/discussion/2026/20260712-settings-operation-migration-roadmap-design.md`
