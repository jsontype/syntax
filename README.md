# 이 저장소로 공부하는 법

이 저장소는 순서대로 쌓아 둔 공책이다. 폴더 이름 앞의 숫자가 순서다. 앞 파일을 말로 설명할 수 있을 때 다음 파일을 연다.

파일은 하나씩 본다. 읽고, 직접 다시 치고, 값을 하나 바꾼 뒤 화면이나 콘솔에 무엇이 나올지 맞춘다. 틀리면 그 파일에 남는다. 스크롤만 내린 폴더를 본 것으로 치지 않는다.

다음 절의 `★★` 는 외울 기호, `★` 는 설명할 수 있어야 하는 기호다. 이름 끝이 `(skip)` 인 폴더는 첫 바퀴에서 빼도 된다. `[old]` 는 보관용이라 거기서 시작하지 않는다.

## 두 갈래

맨 위는 두 폴더다. 직접 치는 코드는 `dev/` 에서, 도구와 일하는 법은 `ops/` 에서 본다.

- `dev/`: 직접 치는 코드. `frontend`, `backend`.
- `ops/`: 코드보다 절차와 판단 기준이 적혀 있다. `1-tools`(환경 구축 · 셸 · IDE · Git), `2-infra`(컨테이너 · 클라우드 · 관측 · 보안), `3-ai`(Claude · Cursor · Codex 설치와 AX: 도구 고르기 · 하네스 · 규칙 문서 · RAG), `4-biz`(애드센스 · 크롬 확장 · 결제).

처음 오면 `ops/1-tools/1-환경구축` 으로 자리를 만들고, 그다음 `dev/frontend/1-html` 에서 시작한다.

## 프론트엔드, 순서대로

JavaScript가 손에 익을 때까지 `dev/frontend/` 안에 있는다. 프레임워크는 그 다음이다.

1. `dev/frontend/1-html`
   브라우저에서 번호 순으로 연다. `1-a-to-z.html`, `2-명형동.html`(태그가 명사·수식·동사 중 무엇인지), `3-display.html`, `4-form.html`, `5-snippet.html`. 생김새보다 각 태그가 무슨 역할인지 먼저 본다.

2. `dev/frontend/2-css`
   - `1-css-syntax`: `1-초급`, 그다음 `2-중급`, 그다음 `3-고급`.
   - `2-css-추가내용`: 세 단계를 마친 뒤의 보강.
   - `3-css-framework(skip)`: CSS 프레임워크가 필요할 때 연다.

3. `dev/frontend/3-js`
   뒤 폴더를 읽게 해 주는 트랙이다. React는 여기를 끝낸 뒤에 연다.
   - `1-syntax(초급-기초문법)`: JavaScript가 무엇인지, 변수, 조건문, 반복문, 함수, 그다음 API 호출과 `9-movieapp`. `6-이벤트(skip)`, `7-DOM조작(skip)` 은 표시대로 첫 바퀴에서 빼도 된다. 클릭과 페이지 트리가 아직 흐리면 movieapp 전에 돌아온다. `부록-*(skip)` 은 본문을 다 본 뒤의 참고다.
   - `2-syntax(초중급-fw전)`: 어떤 프레임워크보다 먼저 끝낸다.
   - `3-syntax(중급-crud전)`: 만들기·읽기·고치기·지우기 화면보다 먼저 끝낸다.
   - `4-syntax(고급-api전)`: 실제 API에 기대기 전에 끝낸다.
   - `5-알고리즘문제풀기`: 중급 폴더와 나란히 문제를 푼다. 문법 폴더 대신 풀지 않는다.

4. `dev/frontend/4-ts`
   JavaScript 중급 다음, React 전이나 옆에서 시작한다. 순서: `1-syntax(초급)`, `2-syntax(중급)`, `3-syntax(고급)`. 이미 아는 JavaScript 파일에 타입을 붙인다. TypeScript는 프레임워크 튜토리얼로 시작하지 않는다.

5. `dev/frontend/5-react`
   `1-react`, 그다음 `2-next`. `[old]` 는 지나간다.
   `1-react` 안에서는 번호대로 간다. 문법, 스타일, 라우터, 성능, i18n, 배포, 린트, 테스트, 전역 상태, 비동기, TypeScript, BFF, 라이브러리. `14-skipped` 는 그 주제가 필요할 때 연다.

6. `dev/frontend/6-vue`
   폴더를 전부 걷지 않는다. 지금 경로는 `3-vue3(composition-api)`, 그다음 `4-nuxt3(composition-api)` 다. Vue 2, Nuxt 2, class-API, 마이그레이션 폴더는 예전 코드를 볼 때의 참고다. BFF 의 서버 단계는 React 쪽 `5-react/1-react/12-BFF/1-bff-server` 를 같이 쓴다.

7. `dev/frontend/7-svelte`
   React나 Vue로 앱을 하나 만든 뒤에 `1-svelteKit-mpa` 를 본다.

8. `dev/frontend/8-libs`
   `1-use-dependancies`: 그 기능을 패키지 없이 스케치할 수 있을 때 남의 패키지를 쓴다.
   `2-make-dependancies`: 패키지를 여러 개 써 본 뒤에 작은 패키지를 배포한다.

## 프론트엔드 다음

`dev/frontend/3-js/4-syntax(고급-api전)` 이 익숙해지면 `dev/backend/` 다. 번호가 배우는 순서다. `1-db-basic`(sqlite3 · mysql 을 python 으로 치며 SQL 을 익히고, SQL 일람 · 정규화-ER · 백엔드 용어 · Prisma 로 이어진다), `2-node`(`1-syntax` 가 Express, `2-postman` 이 API 테스트), `3-go`(`1-install-문법기초` 아래에 변수 · 조건문 구노트가 있고, REST API → 미들웨어 → JWT → PostgreSQL 연결 → 앱 완성), `4-db-postgresql`. `5-python`, `6-java`, `7-php`, `8-ruby`, `9-c-c++` 는 예전 언어 노트라 그 언어가 필요할 때 연다. 벡터DB · RAG · LangGraph 는 `ops/3-ai/2-ax/4-rag` 에 있다. PostgreSQL 까지 끝낸 뒤에 연다.

## ops, 도구와 일하는 법

`ops/` 는 강좌가 아니라 절차다. 번호 순이지만 한 번에 다 읽지 않고, 그 상황이 오면 연다.

1. `ops/1-tools`
   - `1-환경구축`: `1-온보딩`(mac · windows · tools), `2-오프보딩`(mac · windows). 새 PC를 받으면 온보딩, 떠날 때 오프보딩을 위에서부터 그대로 따른다.
   - `2-shell`(basic · vim · batch · CORS · alias), `3-ide`(eclipse · vscode · 크롬 개발자 도구).
   - `4-git`: `1-syntax`(설치, SourceTree, git, markdown, convention, SSH clone, PR draft, gitignore, GitHub), `2-github-actions(ci-cd)`(CD 노트. CI 는 `dev/frontend/5-react/1-react/7-lint` 의 4, 5단계에 있다), `3-github-review-dog`, `4-monorepo`, `5-테스트자동화`. `1-syntax` 는 첫 커밋 전에 끝낸다.

2. `ops/2-infra`
   번호가 배우는 순서다. `1-docker`, `2-kubernetes`(OpenShift 포함), `3-aws`(EC2, ECS · Lambda · RDS, Bedrock, 컨테이너 서비스 고르기), `4-gcp`, `5-azure`, `6-cloudflare`, `7-terraform`, `8-observing`(구조화 로깅 · Sentry · 메트릭 · SLO), `9-취약점대응`, `10-nas`.

3. `ops/3-ai`
   프레임워크 하나로 앱을 만들어 본 뒤에 연다. `1-install` 로 도구를 깔고, `2-ax` 를 번호 순으로 본다.
   - `1-install/1-setting`: `1-claude`(Claude Code CLI 사용 절차, 다섯 층의 지도와 준비하기), `2-cursor`(설정, 리뷰 세팅), `3-codex`(LiteLLM 연동).
   - `2-ax/1-기술선정`: AX 가 무엇인지, Cursor · Claude · Codex 를 언제 쓰는지.
   - `2-ax/2-harness`: 하네스 구동 개발체계 구축 과정. `1.txt` 가 목차다. 투입 전에 1~3장(하네스, 테스트 전략, 전달력), 첫 달에 4~5장(컨설팅 진행법, 애자일 · XP 코칭), 그 뒤에 6~7장(아키텍처 현대화, 기반 기술).
   - `2-ax/3-mdc`: AI 에게 읽히는 규칙 문서를 묶음별로 만드는 실습. `1-claude-md`(CLAUDE.md · rules · permissions), `2-skill-md`(commands · skills · 스크립트 · 품질 게이트), `3-agent-md`(서브에이전트), `4-ci`(hooks · git 훅 · CI · 공급망) 순으로 본다. 폴더마다 `1.txt` 한 편과 `예시` 폴더가 있다. `5-.claude-총정리` 는 현장 설정을 이름만 바꿔 그대로 둔 참고용 원본과, 폴더별 역할 · 필수와 옵션 · 만드는 순서 · 제작 프롬프트를 한 노트(`1.txt`)에 모은 총정리다.
   - `2-ax/4-rag`: 벡터DB → RAG → LangGraph 묶음. `1-db-vector`, `2-rag`, `3-langgraph` 는 뒤가 앞을 전제로 하니 번호 순으로 본다. 각 폴더의 `1.txt` 가 개요, `1-*-syntax` 아래 `1-*-준비하기`, `2-*-syntax(초급-…)`, `3-*-syntax(중급-…)` 순으로 각 단계의 `app1` 을 직접 실행하며 따라간다. `dev/backend` 의 PostgreSQL 을 끝낸 뒤에 연다.

4. `ops/4-biz`
   애드센스 연동, 크롬 확장 만들기, 비트코인 분석, 스트라이프 결제 연동. 일이 그 노트를 필요로 할 때 연다.

# Frequently reused symbols

1. ★★ Should Memorize
1. ★ Should Understand

# Open API

1. Post
   API: https://jsonplaceholder.typicode.com/users
   API: https://jsonplaceholder.typicode.com/users/1
   API: https://jsonplaceholder.typicode.com/todos
   API: https://jsonplaceholder.typicode.com/posts
   DOC: https://jsonplaceholder.typicode.com
1. Movie
   API: https://yts.mx/api/v2/list_movies.json?sort_by=rating
   DOC: https://yts.mx/api
1. News
   API: https://api.hnpwa.com/v0/news.json
   API: https://api.hnpwa.com/v0/ask.json
1. SNS
   API: https://dummyapi.io/data/v1/user?limit=10
   DOC: https://dummyapi.io/explorer
1. EC
   API: https://fakestoreapi.com/products
   DOC: https://fakestoreapi.com/docs

# Open API With MCP Server

1. Public APIs (https://github.com/public-apis/public-apis)
1. Random User Generator (https://randomuser.me/)
1. News API (https://newsapi.org/)
1. Unsplash API (https://unsplash.com/developers)
1. Giphy API (https://developers.giphy.com/)
1. COVID-19 API (https://covid19api.com/)
1. Exchange Rates API (https://exchangeratesapi.io/)

# Markdown Grammar

---

## H2 section

### H3 subsection

- Major item
  - Middle item
    - Minor item

> Major quote
>
> > Nested quote
> >
> > > Deeply nested quote

<!-- comment -->

- [x] Checkbox checked
- [ ] Checkbox unchecked
      _italic_
       **bold**
       [link](https://jsontype.github.io/home/)
       (two trailing spaces: one line break)
       (press Enter twice: a new paragraph)

---

# Thank you !
