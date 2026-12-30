---
name: qa-review
description: PR(인수로 전달된 PR, 없으면 현재 브랜치)의 차이를 리뷰해, QA 시트에 복사해 붙일 수 있는 QA 확인 관점을 생성하는 스킬. 「/qa-review」 커맨드로 수동 호출. QA 시트에 한 번에 붙여 넣을 수 있는 11칼럼 TSV 를 생성해 pbcopy 한다. 차이 분석, QA 관점 생성, 리뷰 준비에 관한 질문으로 발동. 「/qa-share」로 부르는 세션 모드에서는, 이 세션에서 구현한 내용을 QA 담당자용 관점 텍스트(▪️환경/▪️관점/▪️URL)로 정리해 pbcopy 한다. QA 담당자에게 관점 공유·구현 내용의 QA용 정리에서도 발동.
---

# QA Review Skill

대상 PR(인수로 전달된 PR. 없으면 현재 브랜치의 PR)의 차이를 분석해, QA 시트에 복사해 붙일 수 있는 형식으로 QA 확인 관점을 생성한다.
아래는 브랜치 차이 모드. 세션 모드는 후술.

## 워크플로

1. 대상 PR 을 정하고, 차이와 반영 대상 브랜치를 가져온다
2. 행을 묶는 방법을 정한다(관련 PR 은 1행으로 묶는다)
3. 변경 내용을 분석
4. 환경과 관점을 결정
5. QA용 URL 을 생성(모집은 DB 로 확인한 것만 적는다)
6. QA 시트용 11칼럼 TSV 를 생성(관련 slack 은 이 세션의 대화에서 수집한다)
7. 변경이 QA 환경에 도달했는지(backmerge 완료인지) 확인하고, 도달하지 않았으면 backmerge 를 권한다
8. QA 시트에 전달한다(TSV 를 클립보드에 자동 복사한다. Google Sheets 도구를 쓸 수 있을 때는 시트에 직접 써 넣을 수도 있다)

## Step 1: 대상 PR 과 차이를 가져오기

대상은 다음 순서로 정한다.

- 인수에 PR 의 URL·번호가 있음: 그 PR. 여러 개면 전부 대상으로 한다. app1·app1-ai-backend 의 PR 도 같은 절차로 다룬다
- 인수가 「~ 건」 같은 지정: 이 세션에서 생성·갱신한 PR 중에서 그 건의 PR 을 고른다
- 인수 없음: 현재 브랜치의 PR. PR 이 없으면 현재 브랜치의 차이

```bash
# PR 이 있을 때({pr} 는 PR 의 URL. 현재 브랜치의 PR 이면 생략 가능)
gh pr view {pr} --json url,title,body,baseRefName,author,state,files
gh pr diff {pr}

# PR 이 없을 때({base} 는 PR 을 낼 예정인 반영 대상 브랜치. main 이라고는 할 수 없음)
git diff origin/{base}...HEAD --name-only
```

로컬 브랜치가 PR 과 다를 때(인수로 전달된 PR, 머지된 PR)는 변경 파일을 `git show origin/{반영 대상 브랜치}:{path}`(미머지면 PR 의 브랜치)로 읽는다. 로컬 파일은 다른 버전일 수 있다.

## Step 2: 행을 묶는 방법 정하기

QA 시트의 1행은 PR 이 아니라, **QA 담당자가 이어지는 조작으로 확인하는 변경**에 대응시킨다.

- 대상 PR 이 여러 개라도 같은 변경의 일부(프런트와 백엔드, 나중에 더한 수정 PR 등)면 1행으로 묶는다. 망설여지면 1행으로 한다
- 행을 나누는 것은 릴리스 날짜가 다를 때와, 확인할 서비스가 다를 때(service1 취업과 AI 면접 등)뿐

## Step 3: 변경 내용 분석

변경 파일을 읽고 아래를 특정한다:
- 변경 종류(기능 추가/버그 수정/UI 변경/설정 변경)
- 영향 범위(전 환경/특정 환경)
- 확인이 필요한 항목

## Step 4: 환경 판정 규칙

| 변경 경로/내용 | 환경 |
|---------------|------|
| `prisma/`, 인증 관련, `middleware` | 전 환경 |
| `custom/{기업}` 을 포함하는 경로, 기업명을 포함하는 설정 | AI 면접(기업 설정만) |
| `/service1/`, `service1-shukatu` | service1 취업 |
| `service2` | Service2 |
| `src/components/shared/`, `src/hooks/` | 전 환경 |
| `src/components/contents/interview-screen/` | 전 환경 |
| `src/components/contents/feedback-report/` | 전 환경 |
| app1 의 `services/web/` | 기업 관리 화면 |
| app1-ai-backend 의 `app/yaml/interviews/custom/config.{기업}.yaml` | AI 면접(기업 설정만) |
| app1-ai-backend 의 공통 처리 | 전 환경 |

## Step 5: QA용 URL 생성

변경 내용에 관련된 QA 확인용 URL 을 생성한다. 모집을 가리키는 URL 은, **DB 로 「지금 입장할 수 있는 것」과 「관점을 확인할 수 있는 설정인 것」을 확인한 모집만** 적는다. 과거의 QA 관점이나 기억에 있는 모집 코드는 모집 기간이 끝났거나 설정이 바뀌었을 수 있으므로 그대로 적지 않는다.

### 베이스 URL

| 환경 | URL |
|------|-----|
| QA 환경 | `https://app.development.app2.app0-dev.example/` |
| 운영 환경 | `https://app.entry-interview.app0.example/` |

### 쿼리 파라미터

`?company_code={companyCode}&job_code={jobCode}`

기업 관리 화면(web)의 URL 은 [session-qa-points.md](references/session-qa-points.md) 의 「▪️ URL」 표를 사용한다.

### 모집을 DB 로 확인하기

`sh/qa-jobs.sh` 가 QA 환경(`dev`)과 운영 환경(`prod`)의 DB 를 읽는다. ▪️ URL 에 적을 환경마다 실행한다. 열과 항목의 의미는 `--help` 로 나온다.

```bash
# 기업의 모집을 입장 가능 여부(enterable)와 면접 관련 설정을 붙여 목록으로 본다(최대 30건)
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company {companyCode}
# 기업 안에서 그 면접 화면으로 이어지는 모집으로 좁힌다
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company company1 --url /interview/trial-career
# 기업이 정해지지 않았을 때: 그 면접 화면으로 이어지는 입장 가능한 모집을 기업 횡단으로 찾는다
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --url /v2/interview/ap/custom
# 면접 이외의 화면(마이 페이지·지원 폼 등): 채용 플로우의 경로에 그 화면이 있는 모집을 찾는다
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --step myPage
# URL 에 적을 모집을 1건씩 확인한다(설정의 전 항목과 entry_url 이 나온다)
bash .claude/skills/qa-review/sh/qa-jobs.sh dev --job {jobCode}
```

1. **후보를 낸다**
   - 이 세션에서 동작 확인에 사용한 모집이 있으면, 그것을 첫 후보로 한다
   - 기업 설정의 변경: 그 기업을 `--company` 로 조회한다. 모집이 여러 개인 경우(신입·경력 등)는 각각을 후보로 한다
   - 전 환경 대상의 변경: 사내 검증용 기업(`--company company1`)에서 대표적인 모집을 1~2건 고른다. 변경한 면접 화면이 정해져 있으면 `--url` 을 함께 붙인다(company1 은 모집이 많아 목록의 30건에 들어가지 않는 모집이 있다)
   - 특정 기능을 쓰는 기업을 알 수 없는 변경: 그 면접 화면을 `--url` 만으로 조회해 기업 횡단으로 찾는다
   - 면접 이외의 화면 변경(마이 페이지·면접 이력·지원 폼 등): 경로에 그 화면이 있는 모집을 `--step` 으로 조회한다
2. **고른다**: `enterable` 이 true 이고, 관점을 확인할 수 있는 설정의 모집을 고른다
   - 실제로 진행하는 면접 화면은 `interview_screen` 에 나온다. 변경한 화면으로 이어지는 모집을 고른다
   - 스마트폰 관점은 `smartphone`, 튜토리얼은 `tutorial`, DB 아젠다는 `db_agenda` 를 본다
   - `period_end_jst` 가 릴리스 날짜보다 이전인 모집은 고르지 않는다(QA 도중에 기간이 끝난다)
   - 조건이 다른 모집(상한 있음·없음, 설정의 켬·끔)이 갖춰지지 않을 때는, 1개 모집의 설정을 관리 화면에서 전환해 확인하는 방식으로 적는다. 관점에 「사전 준비」와 「확인 후 원상 복구」를 적는다
3. **1건씩 확인하고 옮겨 적는다**: 고른 모집을 `--job` 으로 조회해, 관점에 관련된 설정(`interview_screen`·`route_urls`·`job.interview_end_url`·`job.interview_limit`·`job.requires_submission` 등)을 읽는다. 맞으면 출력의 `entry_url` 을 그대로 ▪️ URL 에 옮긴다. 모집 코드를 손으로 조립하지 않는다. 필요에 따라 추가 쿼리 파라미터를 붙인다(예: `&stt=1`, `&interview_scene=student`)
4. **확인하지 않은 URL 은 적지 않는다**: 조건에 맞는 모집이 없는 환경과 DB 를 읽지 못한 환경은, URL 대신 `(확인 가능한 모집 없음: {필요한 설정})` 이라고 적고 채팅으로 알린다

### 운영 환경의 모집

- 운영 환경도 QA 담당자에게 확인받는다는 전제로, 확인한 모집의 URL 을 적는다. 기업의 실제 모집이어도 되며, ATS 연동이 있는 기업의 모집도 적어도 된다. ATS 로의 송신은 입구에서 연동용 token·ID 를 받은 응시만 대상이 된다
- loginless·초대 코드 입구의 URL 을 운영 환경에 적을 때는, 채팅으로 그 취지를 알린다. 이 입구에서는 메일 주소가 `@company1.jp` 로 되지 않는(`example.jp` 그대로인) 경우가 있다
- 운영 DB 읽기가 권한으로 거부됐을 때는 다른 방법으로 읽으려 하지 않는다. 사용자에게 `! bash .claude/skills/qa-review/sh/qa-jobs.sh prod --company {companyCode}` 실행을 부탁하고(커맨드를 pbcopy 한다), 출력에서 고른 모집의 `--job` 도 똑같이 부탁한다. 기다리지 않고 먼저 진행할 때는 운영 환경 행을 `(확인 가능한 모집 없음: 운영 DB 를 읽지 못했음)` 으로 한다

## Step 6: 출력 포맷(QA 시트 11칼럼 TSV)

QA 시트의 행에 한 번에 붙여 넣을 수 있는 **탭 구분·헤더 행 없음**의 TSV 를 생성한다. 1항목 = 1레코드.
기재처는 스프레드시트 「VH QA 진척」의 「릴리스관리」 탭 A~K 열(머리글은 6행째). J·K 열은 AI 면접의 릴리스 날짜와 확인 status 이며, 그 오른쪽의 L~O 열(Service2·service1 취업의 릴리스 날짜와 확인 status), P 열(수식), Q 열(비고)은 쓰지 않는다.

| # | 칼럼 | 값 |
|---|--------|-----|
| 1 | 리포지터리 | PR 의 리포지터리명(풀다운 열. `app1` / `app1-frontend` / `app1-ai-backend` 중 하나). 여러 리포지터리의 PR 을 묶은 행은 변경의 중심이 되는 PR 의 리포지터리 |
| 2 | 반영 대상 브랜치 | PR 의 베이스 브랜치(`main` 또는 `release/YYYYMMDD`). 여러 PR 을 묶은 행은 1열과 같은 PR 의 것 |
| 3 | 항목 | 변경 내용의 설명(줄 바꿈 없는 1행) |
| 4 | QA 확인 관점 | ▪️환경 / ▪️관점 / ▪️URL 의 여러 줄 텍스트. 셀 안 줄 바꿈을 포함하므로 **전체를 큰따옴표로 감싼다**(내부의 `"` 는 `""` 로 이스케이프) |
| 5 | PR | PR 의 URL. 여러 PR 을 묶은 행은 셀을 큰따옴표로 감싸고 셀 안 줄 바꿈으로 나열한다 |
| 6 | 개발 담당 | PR 작성자의 성(시트의 표기에 맞춘다. 여러 명이면 `담당자H, 담당자J`). Step 1 의 `author.login` 으로 정한다: `dev2` → `담당자H`, `dev6` → `담당자F`, `dev7` → `담당자I`, `dev8` → `담당자J`. 여기에 없는 사람은 `author.name`(비어 있으면 `author.login`) 그대로 적고 채팅으로 알린다. PR 이 없는 경우는 `git config user.name`(`dev2` → `담당자H`) |
| 7 | QA 환경 확인 | 고정값 `QA 확인 대기`(풀다운 열) |
| 8 | 관련 slack | 이 항목의 경위를 알 수 있는 Slack 스레드의 URL. 없으면 빈칸. 판정 규칙은 아래 |
| 9 | 확인자 | 빈칸(QA 실시자가 기입하는 열) |
| 10 | 릴리스 날짜 | `8/25` 같은 `M/D` 형식(0 채움 없음). 연도가 올해와 다를 때만 `2027/1/5` 처럼 연도를 붙인다. 판정 규칙은 아래 |
| 11 | 확인 status | 고정값 `QA 확인 대기`(풀다운 열) |

**반영 대상 브랜치의 판정:**
- PR 의 베이스 브랜치를 확인(`gh pr view --json baseRefName`)
- main 으로의 머지: `main`
- release 브랜치로의 머지: `release/YYYYMMDD`

**릴리스 날짜의 판정:**
- 반영 대상 브랜치가 `release/YYYYMMDD` 인 경우: 그 날짜를 `M/D` 로 변환(예: `release/20260825` → `8/25`)
- 반영 대상 브랜치가 `main` 인 경우: 원격의 `release/*` 브랜치에서 가장 가까운 날짜(오늘 이후로 가장 가까운 것. 없으면 최신)를 채택해 추측한다
- 연도가 올해와 다를 때(12월에 다음 해 1월의 릴리스 날짜를 적을 때 등)는 `YYYY/M/D` 로 적는다(예: `release/20270105` → `2027/1/5`). 시트는 `M/D` 를 올해 날짜로 받아들이므로 연도를 생략하면 전년 날짜가 된다. 연도를 붙인 날짜는 시트에도 연도가 붙어 표시된다

```bash
git ls-remote --heads origin 'release/*' | sed 's|.*refs/heads/release/||' | sort
```

**관련 slack 의 판정:**

```bash
bash .claude/skills/qa-review/sh/slack-links.sh
```

이 세션의 대화에 나온 Slack 링크가, 최초 등장 날짜·출처(`user`=사용자의 발언 / `tool`=도구의 결과 / `assistant` / `summary`=대화의 요약)·앞뒤 문장과 함께 나온다. `user` 는 사용자가 붙여 넣은 링크이며 항목의 발단인 경우가 많다. 몇 주간 이어지는 세션에는 다른 건의 링크도 섞이므로, 최초 등장 날짜와 앞뒤 문장으로 그 항목 작업의 링크인지 구별한다.

- 적는 것은 그 항목의 **발단 또는 근거가 된 스레드**(의뢰, 불량 보고·문의, 사양 상담이나 결정). 항목과 관계없는 화제의 링크와 PR 생성 후의 연락(리뷰 의뢰 등)은 적지 않는다
- 항목과의 관계를 대화에서 읽어낼 수 없는 링크는 적지 않고, 채팅에서 후보로 든다. 관계있는 게시물은 알고 있는데 URL 이 대화에 없을 때(Slack 검색 결과에만 나온 게시물 등)도 마찬가지로 채팅에서 든다
- 같은 스레드의 링크가 여러 개일 때는 발단에 가장 가까운 1개로 한다
- URL 은 스크립트의 출력을 그대로 옮긴다(`?thread_ts=` 가 붙은 스레드 내 링크도 그대로). 기억으로 쓰거나 ID 를 보충하지 않는다
- 1항목에 여러 개일 때는 셀을 큰따옴표로 감싸고 셀 안 줄 바꿈으로 나열한다. 여러 항목일 때는 항목마다 관계있는 링크만 적는다
- 사용자가 링크를 지정했을 때는 그것을 적는다
- 1건도 없으면 빈칸으로 한다. 스크립트가 대화 기록을 읽지 못했을 때(종료 코드 1)는 대화에 보이는 URL 을 그대로 옮긴다
- 채팅에 값을 제시할 때는, 적은 링크와 후보였지만 제외한 링크를 나눠서 보여 준다

**QA 확인 관점 셀의 내용:**

관점 작성법은 [session-qa-points.md](references/session-qa-points.md) 의 「작성 규칙」을 따른다(세션 모드와 공통).

```
▪️ 환경
·환경명

▪️ 관점
·확인 항목1
·확인 항목2

▪️ URL
·QA 환경: https://app.development.app2.app0-dev.example/?company_code=xxx&job_code=xxx
·운영 환경: https://app.entry-interview.app0.example/?company_code=xxx&job_code=xxx
```

환경마다 URL 이 1건일 때는 위 형식으로 적는다. URL 을 적을 수 없는 환경은 `·운영 환경: (확인 가능한 모집 없음: {필요한 설정})` 이라고 적는다.

**모집이 여러 개인 경우의 URL 기재 예:**

```
▪️ URL
(QA 환경)
·https://app.development.app2.app0-dev.example/?company_code=xxx&job_code=xxx-student
·https://app.development.app2.app0-dev.example/?company_code=xxx&job_code=xxx-career
(운영)
·https://app.entry-interview.app0.example/?company_code=xxx&job_code=xxx-uuid1
·https://app.entry-interview.app0.example/?company_code=xxx&job_code=xxx-uuid2
```

TSV 와는 별도로, 사용자가 내용을 확인할 수 있도록 채팅에는 칼럼별 값을 읽기 쉬운 형식(글머리표 등)으로도 제시한다.

## Step 7: QA 환경에 도달했는지 확인

QA 환경은 최신 release 브랜치에서 빌드된다. 그보다 이전의 release 나 main 에 머지한 변경은 backmerge 되기 전까지 QA 환경에 나오지 않으므로, QA 시트에 전달하기 전에 확인한다. 대상 PR 을 전부 넘긴다(다른 리포지터리의 PR 도 조사할 수 있다). PR 이 없을 때는 이 Step 을 건너뛴다.

```bash
bash .claude/skills/qa-review/sh/qa-env.sh {PR 의 URL}...
```

| 종료 코드 | 의미 | 대응 |
|---|---|---|
| `0` | QA 환경의 브랜치에 들어가 있다 | 그대로 Step 8 로 진행한다 |
| `2` | backmerge 가 필요한 PR 이 있다 | 아래의 「backmerge 가 필요할 때」대로 한다 |
| `3` | 미머지 PR 이 있다 | 머지되기 전까지 QA 환경에 나오지 않음을 알린다. 머지 후 backmerge 가 필요한지는 PR 별 출력에 나온다 |
| `1` | 확인하지 못했다(인수 오류·GitHub 를 읽을 수 없음) | 에러 내용과, QA 환경에 도달했는지 확인하지 못했음을 알린다 |

`0` 이 아닌 상태로 Step 8 로 진행할 때는, QA 환경에 아직 나오지 않았음(또는 확인하지 못했음)을 QA 시트에 전달하기 전에 사용자에게 알린다.

**backmerge 가 필요할 때:**

- 사용자가 backmerge 까지 부탁한 경우에는 이어서 실행한다. 부탁받지 않은 경우에는 어느 리포지터리에서 필요한지 알리고, 「이어서 backmerge 할까요」라고 묻는다
- 이 작업 디렉터리의 리포지터리 PR 이면 `bash .claude/skills/backmerge/sh/backmerge.sh` 를 실행하고, 종료 코드별 대응은 [backmerge 스킬](../backmerge/SKILL.md)을 따른다(충돌은 자동으로 해결하지 않는다)
- 다른 리포지터리의 PR 은 그 리포지터리에서 `/backmerge` 가 필요함을 알린다. 다른 작업 디렉터리는 조작하지 않는다
- 실행한 뒤에는 다시 `qa-env.sh` 로 도달했는지 확인한다. 도달한 뒤에도 QA 환경에 나오는 것은 빌드가 끝난 다음

## Step 8: QA 시트에 전달

전달 방법은 클립보드 복사(기본)와 시트에 직접 쓰기의 2가지. 어느 경우든 TSV 파일은 만든다.

### 클립보드에 복사하기

Step 6 에서 생성한 TSV 를 `pbcopy` 로 클립보드에 자동 복사한다(수동으로 `/copy` 를 실행시키지 않는다). 탭 문자는 heredoc 직접 작성으로는 깨지기 쉬우므로, **Write 도구로 임시 파일에 써낸 뒤 `pbcopy < 파일`** 로 한다.

1. 스크래치패드 등에 `qa-review.tsv` 를 Write 한다
   - 구분자는 **실제 탭 문자**(`\t` 라는 이스케이프 표기가 아님)
   - QA 확인 관점 셀은 큰따옴표로 감싸고, 셀 안 줄 바꿈은 실제 줄 바꿈으로 쓴다
   - 여러 항목은 1레코드=1행으로 연결해 한꺼번에 1회로 복사한다(따옴표 안의 줄 바꿈은 레코드 구분이 아니다)
2. `pbcopy < qa-review.tsv`
3. `diff <(pbpaste) qa-review.tsv` 로 누락 없이 복사됐는지 검증한다

레코드의 예(`→` 는 실제 탭을 나타낸다. 확인자는 빈칸=연속 탭으로 열 위치를 유지한다. 관련 slack 이 없을 때도 똑같이 빈칸으로 한다):

```
app1-frontend→release/20260825→○○ 리포트의 표시 수정→"▪️ 환경
·AI 면접(기업 설정만)

▪️ 관점
·확인 항목1

▪️ URL
·QA 환경: https://..."→https://github.com/company1/app1-frontend/pull/xxxx→개발 담당자명→QA 확인 대기→{관련 slack 의 URL}→→8/25→QA 확인 대기
```

- `pbcopy` 는 macOS 전용 커맨드. 실행 환경이 macOS 이외인 경우는 이 단계를 건너뛰고, TSV 내용을 코드 블록으로 제시한다

### 시트에 직접 써 넣기

Google Sheets 도구(`mcp__claude_ai_Google_Sheets__get_values`·`update_values`)를 쓸 수 있을 때의 전달 방법. 사용자가 써 넣기를 부탁했고 Step 7 의 종료 코드가 `0` 이었을 때는 그대로 써 넣는다. 그 외의 경우는 복사까지 마친 뒤 「L{행 번호} 에 써 넣을까요」라고 묻는다(Step 7 에서 도달하지 않은 PR 이 있었을 때는 그것도 덧붙인다). 스프레드시트의 ID 는 `XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX`.

1. **써 넣을 행을 정한다**: 데이터의 마지막 행을 찾는다. `get_values` 로 `릴리스관리!A{s}:B{s+49}` 를 읽는다(s 는 900 부터. 전에 쓴 행 번호를 알면 그 20행 앞부터). 끝의 빈 행은 잘려서 반환되므로, 50행이 다 채워져 돌아오면 다음 50행으로 넘어가고, 50행에 못 미치면 「s + 돌아온 행 수」를 n 으로 한다(1행도 돌아오지 않으면 s 를 50 되돌린다). 이어서 `릴리스관리!A{n-1}:K{n+1}` 를 읽어, n−1 행째에 값이 있고 n 행째와 n+1 행째가 비어 있음을 확인한다. 맞지 않으면 n 을 옮겨 다시 확인한다. 빈 행에도 P 열의 수식과 입력 규칙이 들어 있으므로, `append_values` 가 아니라 행을 지정해 쓴다
2. **같은 PR 의 행을 찾는다**: `릴리스관리!E{n-60}:E{n-1}` 를 읽어, 같은 PR 의 URL 이 있으면 행을 추가하지 않고, 그 행을 어떻게 고칠지 사용자에게 확인한다
3. **써 넣는다**: `update_values` 로 `릴리스관리!A{n}:K{n}` 에 11개의 값을 1행으로 넘긴다. 셀 안 줄 바꿈은 줄 바꿈 문자 그대로 넘기고, TSV 용 큰따옴표는 붙이지 않는다. 빈칸 열은 빈 문자열로 한다. 값은 시트에 손으로 입력했을 때와 같은 방식으로 들어간다(`11/18` 은 올해 날짜가 된다). `=` `+` `-` 로 시작하는 값은 수식이나 수치로 취급되므로, 앞에 `'` 를 붙여 넘긴다(`'` 는 셀에 나오지 않고 문자열로 들어간다)
4. **다시 읽는다**: `get_values` 로 같은 범위를 읽어, 넘긴 값과 일치하는지 확인한다. 채팅에서는 행 번호를 `L{n}` 형태로 알린다(QA 담당자와의 대화에서는 항목을 이 번호로 부른다)

## 관점 템플릿

### UI/디자인 변경

```
▪️ 환경
·{환경}

▪️ 관점
·Figma 에 기재된 디자인이 반영돼 있을 것
·PC, 모바일 단말에서 표시에 문제가 없을 것
·기존 페이지에 영향이 없을 것

▪️ URL
·QA 환경: {해당 페이지의 URL}
·운영 환경: {해당 페이지의 URL}
```

### 기능 추가

```
▪️ 환경
·{환경}

▪️ 관점
·{기능}이 정상적으로 동작할 것
·에러 시의 동작이 적절할 것
·기존 기능에 영향이 없을 것

▪️ URL
·QA 환경: {해당 기능의 URL}
·운영 환경: {해당 기능의 URL}
```

### 버그 수정

```
▪️ 환경
·{환경}

▪️ 관점
·보고된 불량이 수정돼 있을 것
·수정에 의한 부작용이 없을 것

▪️ URL
·QA 환경: {재현 절차의 URL}
·운영 환경: {재현 절차의 URL}
```

### 기업 설정 추가/변경

```
▪️ 환경
·AI 면접(기업 설정만)

▪️ 관점
·설정 내용이 사양대로 반영돼 있을 것

▪️ URL
·QA 환경: https://app.development.app2.app0-dev.example/?company_code={companyCode}&job_code={devJobCode}
·운영 환경: https://app.entry-interview.app0.example/?company_code={companyCode}&job_code={prodJobCode}
```

### 면접 플로우 변경

```
▪️ 환경
·전 환경

▪️ 관점
·면접의 시작부터 종료까지 정상적으로 실시할 수 있을 것
·PC 와 모바일 단말에서 동작 확인
·브라우저 뒤로 가기 등 예외 조작 시의 동작

▪️ URL
·QA 환경: {대표적인 기업의 URL}
·운영 환경: {대표적인 기업의 URL}
```

### 성능 개선

```
▪️ 환경
·전 환경

▪️ 관점
·개선 대상 처리가 빨라졌을 것
·기존 동작에 영향이 없을 것
·{대상 단말} 한정 대응의 경우, 다른 단말에 영향이 없을 것

▪️ URL
·QA 환경: {대상 페이지의 URL}
·운영 환경: {대상 페이지의 URL}
```

## 세션 모드(QA 담당자에게 관점 공유)

`/qa-share` 로 호출됐을 때, 또는 「이 세션의 구현을 QA 담당자에게 공유하고 싶다」「관점을 정리해 줘」라고 부탁받았을 때 사용한다.
위의 Step 1~8(브랜치 차이 → 11칼럼 TSV → QA 시트)은 쓰지 않고, **이 세션에서 구현한 내용**을 QA 담당자가 그대로 읽고 확인할 수 있는 관점 텍스트로 정리한다. ▪️ URL 에 적는 모집의 확인 방법(Step 5)과, QA 환경에 도달했는지의 확인 방법(Step 7)은 공통.
작성법·템플릿·실제 예는 [session-qa-points.md](references/session-qa-points.md) 를 정본으로 한다.

### 절차

1. **대상을 모은다**: 이 세션의 대화에서 생성·갱신한 PR 을 리포지터리(app1 / app1-frontend / app1-ai-backend) 횡단으로 전부 든다. 대화에 나오지 않는 PR 은 포함하지 않는다. 범위가 모호하면 쓰기 시작하기 전에 사용자에게 확인한다
2. **내용을 확인한다**: 각 PR 을 `gh pr view <번호> --repo company1/<repo> --json title,body,baseRefName,files,url` 과 `gh pr diff` 로 읽는다. 화면에 나오는 문구·질문 순서·CSV 의 열 이름 등은 구현(YAML·프롬프트·상수·컴포넌트)에서 인용한다. 추측으로 쓰지 않는다
3. **묶는 단위를 정한다**: PR 별이 아니라, **QA 담당자가 이어지는 조작으로 확인하는 기능** 별로 1블록으로 한다(여러 리포지터리의 PR 이 1블록이 되어도 된다)
4. **블록을 작성한다**: [session-qa-points.md](references/session-qa-points.md) 의 템플릿과 규칙을 따른다. 모집을 가리키는 URL 은 Step 5「모집을 DB 로 확인하기」의 절차로 확인한 모집의 `entry_url` 만 적는다
5. **QA 환경에 도달했는지 확인한다**: 대상 PR 을 전부 Step 7 의 `qa-env.sh` 에 넘긴다. 종료 코드별 대응은 Step 7 과 같으며, `0` 이 아닐 때는 출력할 때 어느 PR 이 도달하지 않았는지 채팅으로 알린다
6. **출력한다**: 채팅에 코드 블록으로 보여 주고, 같은 내용을 스크래치패드의 `qa-share.txt` 에 Write 해 `pbcopy < qa-share.txt` 로 클립보드에 복사한 뒤, `diff <(pbpaste) qa-share.txt` 로 누락이 없는지 확인한다. 블록이 여러 개일 때는 빈 행 1줄로 구분해 한꺼번에 복사한다
7. **확인하지 못한 점을 덧붙인다**: 구현으로 뒷받침하지 못한 점(QA용 모집·세션 ID, 대상 기업 등)은 블록에 쓰지 않고, 채팅에서 「확인 필요」로 따로 든다

## 상세 패턴

상세한 QA 관점 패턴은 [qa-examples.md](references/qa-examples.md) 를 참조.

- [lessons-learned.md](lessons-learned.md) - 과거의 실패와 재발 방지책(리뷰 시 반드시 확인)
- [session-qa-points.md](references/session-qa-points.md) - 세션 모드(/qa-share)의 템플릿과 실제 예
- [sh/qa-jobs.sh](sh/qa-jobs.sh) - ▪️ URL 에 적는 모집을 DB 로 확인한다(입장할 수 있는지·면접 관련 설정)
- [sh/slack-links.sh](sh/slack-links.sh) - 이 세션의 대화에 나온 Slack 링크를 열거한다
- [sh/qa-env.sh](sh/qa-env.sh) - PR 의 변경이 QA 환경의 브랜치에 도달했는지(backmerge 완료인지) 확인한다
