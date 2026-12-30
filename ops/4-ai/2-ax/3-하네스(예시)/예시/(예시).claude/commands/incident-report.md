---
allowed-tools: Read, Write, Edit, Grep, Glob, Bash(gh:*), Bash(pbcopy), Bash(awk:*), Bash(wc:*), Bash(ls:*), Bash(cat:*)
description: 인시던트 조사 완료 후 사후 대응으로 고객용 경위 보고서·사내 인시던트 리포트·지원자용 메일을 bug 파일의 §사후 대응 에 작성한다(조사 기록 / Slack 스레드 / PR 이력 / 로그를 입력으로 삼는다)
---

# /incident-report - 인시던트 사후 대응 플로우

인시던트 **조사가 완료된 뒤**의 사후 대응으로, 다음 3가지 산출물 가운데 필요한 것을 조사 기록(bug 파일)의 `## 사후 대응` 에 작성한다:

- ① **고객용 경위 보고서**(B2B 레터. `.claude/skills/incident-report/customer-report-template.md` → `### 고객용 경위서`)
- ② **사내 인시던트 리포트**(시정 조치 템플릿 11장. `.claude/skills/incident-report/template.md` → `### 사내 인시던트 리포트`)
- ③ **지원자용 메일**(사과·재응시 안내/기기 안내. `.claude/skills/incident-report/applicant-mail-patterns.md` → `### 지원자용 사과·재응시 안내`)

이 커맨드는 **사후 대응(보고서·메일 작성)** 에 특화한다. 원인 규명·수정·PR 작성은 별도 커맨드(`/query-investigate` `/error-investigate` `/qa-investigate` `/pr`)의 영역이다. 구제 작업은 관리 화면 UI / `interview-count-reset` skill 의 책임이다.

## 입력

`/incident-report` 의 인수로 다음 중 하나를 넘긴다(복수 가능):

- 기존 조사 파일 경로(`docs/work/bug/YYYY/YYYYMMDD-slug.md`)
- Slack 스레드의 URL 과 주고받은 본문(인시던트 대응·고객 대응 모두)
- GitHub PR 번호(수정 PR·릴리스 PR·revert PR)
- Cloud Logging 의 쿼리와 건수 집계
- 고객 대응 경위(CS 가 보낸/받은 연락 내용)

입력이 부족하면 불명 항목을 TBD(확인 필요)로 채운 뒤 **사용자 리뷰에서 확인을 요청**한다. 억측으로 채우지 않는다.

---

## 라이프사이클

```
[user input] 조사 파일 / Slack / PR / 로그 집계 / 고객 대응 경위
    ↓
Phase 1: 정보 수집(전제가 갖춰졌는지 확인. 갖춰지지 않으면 조사로 되돌린다)
    - docs/work/bug/YYYY/YYYYMMDD-slug.md 를 Read
    - gh pr view <번호> 로 관련 PR 취득
    - Slack 스레드에서 주고받은 내용을 정리
    - 불명 항목을 추려 낸다
    ↓
Phase 2: 산출물 선택(①고객용 / ②사내 / ③지원자 메일 가운데 필요한 것을 고른다)
    ↓
Phase 3: 초안 생성(산출물마다 대응 템플릿을 적용해 bug 의 ## 사후 대응 의 해당 소절에 Edit 로 작성)
    - ① customer-report-template.md(고객용 체크리스트를 반드시 통과) → ### 고객용 경위서
    - ② template.md → 11장을 순서대로 채움 → ### 사내 인시던트 리포트
    - ③ applicant-mail-patterns.md 에서 해당 패턴 생성 → ### 지원자용 사과·재응시 안내
    - 쓰지 않는 소절은 제목째 삭제
    - 규약(SKILL.md)을 엄수. 불명 항목은 TBD 로 명시
    ↓
★ 사용자 리뷰
    - 익명화의 타당성 / TBD 항목 보완 요청 / 스코프의 과부족
    - 고객용은 lessons-learned.md 「고객용 경위 보고서 체크리스트」를 통과시킨다
    ↓
Phase 4: 인계
    - 소절 단위로 pbcopy(아래)
    - 행 수·바이트 수를 보고
```

## 실행 규칙

1. 스킬 본체(`.claude/skills/incident-report/SKILL.md`)와 `lessons-learned.md`, 그리고 만들 산출물에 대응하는 템플릿(`customer-report-template.md` / `template.md` / `applicant-mail-patterns.md`)을 반드시 읽은 뒤 작성한다
2. ★표시 사용자 리뷰는 생략하지 않는다(고객용은 체크리스트 필수)
3. 산출물은 조사 기록과 같은 bug 파일의 `## 사후 대응` 에 작성한다. 별도 파일을 만들지 않는다. 3개 소절의 제목은 `_template/bug.md` 그대로
4. 완성 후에는 **반드시 소절 단위로 pbcopy** 해서 인계한다. 사용자가 Notion / 메일 / docx 에 붙여 넣는 것이 전제

   ```bash
   awk '/^### 사내 인시던트 리포트$/{f=1;next} /^### /{f=0} f' docs/work/bug/YYYY/YYYYMMDD-slug.md | tee >(pbcopy) | wc -lc
   ```

   제목을 `### 고객용 경위서` / `### 지원자용 사과·재응시 안내` 로 바꾸면 다른 소절도 동일
5. 지원자에게 직접 보내는 메일은 **발송 가부를 사전에 기업과 합의**한 전제에서만 안내한다

## /incident-report 와 다른 커맨드의 관계

| 관점           | 이 커맨드                                                   | /query-investigate / /error-investigate / /qa-investigate |
| -------------- | ------------------------------------------------------------ | --------------------------------------------------------- |
| 목적           | 보고서 작성(사후의 사내 / 고객용)                          | 원인 규명·수정·PR 작성                                   |
| 입력           | 완료된 조사 기록 + Slack + PR + 로그                         | 날것의 인시던트 보고 / 로그 / QA 시트                   |
| 출력           | 같은 bug 파일의 `## 사후 대응`(Notion 제출용)           | `docs/work/bug/YYYY/YYYYMMDD-slug.md`(기술 조사) + 수정 PR |
| 실시 타이밍 | 수정 릴리스 후·보고회 전                                   | 인시던트 발생 직후 ~ 수정 완료까지                        |

보고서는 **이미 수정이 완료된** 인시던트에 대해 작성하는 것이 전제이다. 수정 전에 작성하는 경우는 §3.2 / §8 을 공란이 아니라 「대응 중」「미확정」으로 명시한다.
