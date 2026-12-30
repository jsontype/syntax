# Unknowns 를 자기 완결형 HTML 아티팩트로 시각화하기

## 출처와 사상

- 출처 기사: https://thariqs.github.io/html-effectiveness/unknowns/
- 출처 포스트: https://x.com/trq212/status/2073100352921215386

핵심 개념은 **The map is not the territory — the gap between them is your unknowns**. 계획(지도)과 구현(현지) 사이에는 항상 간극이 있고, 그 간극 = unknowns 는 개발 라이프사이클의 어느 단계에서나 발생한다. 발견하는 시점이 빠를수록 싼 비용으로 없앨 수 있다. 구현 전에 찾으면 리뷰 코멘트 1줄로 끝날 일이, 구현 후·머지 후에 발견되면 재작업·장애 대응으로까지 불어난다.

또 하나의 사상은 **Markdown 벽 대신 실제로 읽히는 문서를 만든다**는 것이다. 장문의 Markdown 덤프는 쓴 순간부터 읽히지 않는다. 기사가 제시하는 11개 패턴은 모두 다음 3가지 조건을 충족하는 **자기 완결형 HTML 파일 1개**로 산출물을 만든다.

- 공간적 레이아웃을 활용한다(평평한 글머리표 목록으로 접어 넣지 않는다. 카드·표·탭·분할 뷰 등 정보의 성질에 맞는 구조를 쓴다)
- 인터랙티브성을 갖춘다(복사·탭 전환·체크·퀴즈 답변 등 독자가 조작하면서 이해할 수 있다)
- 빌드가 필요 없고 배포가 쉬운 단일 파일(Markdown 렌더러나 서버에 의존하지 않는다. 더블클릭해 브라우저로 열면 그것으로 완결된다)

이 레퍼런스는 11개 패턴 중 무엇을·언제·어떻게 쓸지를 1차 정보로 정리한 것이다. 같은 스킬의 `SKILL.md` 는 발동 조건만 가진 얇은 층이며, 상세 사양은 모두 여기에 둔다.

## 단계 × 상황 → 패턴 조견표

| 단계 | 상황 | 패턴 |
|---|---|---|
| 구현 전 | 익숙하지 않은 모듈·기술의 수정에 착수하기 전 | 01 Blindspot pass |
| 구현 전 | 경험 없는 분야의 전문 지식이 필요한데 AI 와 대화할 어휘조차 없다 | 02 Teach me my unknowns |
| 구현 전 | UI/UX 의 비주얼 방향이 정해지지 않고 무엇이 정답인지 모르겠다 | 03 Four design directions |
| 구현 전 | 와이어프레임에서 본 구현으로 넘어가기 전에 배치·조작감을 확정하고 싶다 | 04 Mock before you wire |
| 구현 전 | 버그 수정·개선 방안이 여러 개라 팀에서 비교 검토하고 싶다 | 05 Brainstorm the intervention |
| 구현 전 | 요건이 모호하고 아키텍처에 영향을 주는 의문이 여러 개 있다 | 06 The interview |
| 구현 전~구현 중 | 기존 구현(다른 언어·다른 스택)을 새 구현으로 포팅한다 | 07 Point at a reference |
| 계획 리뷰 시 | 구현 계획을 리뷰어·의사결정자에게 보여 주고 고칠 부분을 바로 파악하게 하고 싶다 | 08 The tweakable plan |
| 구현 중 | 구현 중의 계획과의 어긋남·발견(gotcha)을 기록해 나중에 학습에 활용하고 싶다 | 09 Implementation notes |
| 출하 전 | 신기능을 출시하기 전에 이해관계자의 합의(buy-in)를 얻고 싶다 | 10 The buy-in doc |
| 머지 전 | 큰 변경을 머지하기 전에 자신·리뷰어의 이해도를 검증하고 싶다 | 11 Change quiz |

---

## 01. Blindspot pass(블라인드스폿 패스)

**목적**: 익숙하지 않은 영역에서 "모른다는 것조차 모르는 것"을 드러낸다. Pre-implementation 에서 unknowns 를 발견하는 것이 가장 비용이 싼 시점이다.

**발동 상황**: 모르는 모듈·기술의 수정에 착수하기 전. "이 코드베이스를 스캔해서 함정을 찾아 줘"에 해당하는 요청.

**정보 구조**:
- 메타데이터 바: `blindspot-pass · <대상 경로> · N files scanned`
- **What you asked for**: 요청을 표면적으로 이해한 내용을 요약한다(1~2문장)
- **What you're actually walking into**: 숨은 복잡성 요약. 예를 들어 "지뢰 4건·암묵적 관습 2건·미문서화 개념 1건·과거 경위 1건"처럼 분류별 건수로 제시하고, 요청에 대한 표면적 이해와의 간극을 대비시킨다
- **The blindspots**: 번호가 붙은 카드(01~07 정도)

**카드 구조(각 항목, 이 4요소는 생략하지 않는다)**:
1. 제목(예: "Sessions are double-written...")
2. 분류 배지: `지뢰` / `암묵적 관습` / `미문서화 개념` / `과거 경위` 중 하나(배지 표기는 한국어를 기본으로 한다. 원전의 영어 이름은 아래 분류 정의를 참조)
3. 설명(기술적 배경을 2~3단락. 왜 그렇게 됐는지의 경위를 포함한다)
4. **Why it bites**: 구체적인 실패 시나리오. "어떻게 밟으면 어떻게 깨지는지"를 쓴다. "~가 불명", "~의 리스크가 있다"에서 멈추지 않는다
5. 대책 지시: **Copy 버튼이 달린, 그대로 프롬프트로 쓸 수 있는 구현 절차**. 독자가 복사해 다음 대화에 그대로 붙여넣을 수 있는 수준으로 쓴다
6. 구체 참조: PR 번호·커밋 해시·알려진 버그 기록 링크(있으면)

분류 구분(괄호 안은 원전 blindspot-pass 의 영어 이름):
- `지뢰`(Landmine): 건드리면 바로 깨지는 곳(예: 이중 쓰기, 암묵적 순서 의존)
- `암묵적 관습`(Unwritten convention): 코드에 적혀 있지 않지만 지키지 않으면 리뷰에서 걸리거나 버그가 되는 관습
- `미문서화 개념`(Missing concept): 문서화되지 않은 개념·용어(모르면 대화가 성립하지 않는다)
- `과거 경위`(History): revert 된 구현·과거에 시도했다 실패한 방침

**UI 요소**: 번호 접두사(01~), 분류 배지, Copy 버튼, 컨텍스트 링크(PR/커밋/알려진 버그로).

**생성 시 요점**:
- "제목→배경→리스크→대책"의 반복 구조를 무너뜨리지 않는다
- 대책은 반드시 복사해 붙여넣을 수 있는 지시문으로 한다(체크리스트로 끝내지 않는다)
- 역사적 맥락(revert 된 PR 등)은 `git log` / PR 검색으로 뒷받침을 확인한다. 기억이나 추측으로 쓰지 않는다
- 4분류 중 존재하지 않는 것은 억지로 채우지 않는다. 건수가 0인 분류는 메타데이터 바에서 뺀다

---

## 02. Teach me my unknowns(Color Grading Explainer 형)

**목적**: 새 분야의 지식 격차를 메운다. "무엇을 모르는지조차 모르는" 상태에서 벗어나, 실전 어휘로 AI 에게 다시 프롬프트를 줄 수 있는 수준까지 학습하게 한다.

**발동 상황**: 경험 없는 분야의 전문 지식이 필요한 상황. 용어 부족으로 AI 와의 소통이 성립하지 않는 경우.

**정보 구조**:
1. 헤더·도입부(유스케이스 설명)
2. 프롬프트 제시 섹션(「The prompt」) — 복사 버튼이 달린 초기 질문
3. 출력 예 — 단계적인 멘탈 모델(예: 4단계 흐름)
4. **어휘 사다리**(「The vocabulary ladder」) — 계층형 용어 해설. 각 항목은 "영어 전문 용어(굵게) → 간결한 설명 → 상세 정의 → 실례 프롬프트"의 4층
5. 실전 도구(「Feel it」) — 인터랙티브 비교 기능(슬라이더, 탭, 스플릿 뷰 등)
6. 평가 기준(「What good looks like」) — 체크리스트 형식
7. 응용 예(「The payoff」) — 개선된 프롬프트 예를 여러 개 제시

**UI 요소**: Copy prompt 버튼, Reset 버튼, 슬라이더/탭 전환 등의 인터랙티브 비교, 스플릿 뷰.

**생성 시 요점**:
- "모름→어휘 습득→실전→응용"의 4단계 흐름을 지킨다
- 용어 해설은 정의뿐 아니라 실례 프롬프트를 반드시 덧붙인다
- 인터랙티브한 시각 비교로 지식을 정착시킨다(읽기만 하고 끝내지 않는다)
- 최종적으로 사용자가 직접 그대로 쓸 수 있는 개선된 프롬프트 예를 여러 개 준비한다

인용 프롬프트 예: "I don't know what color grading is but I need to grade the Acme launch video. Teach me color grading well enough that I understand my unknown unknowns and can prompt you with real vocabulary."

---

## 03. Four design directions(Design Directions 형)

**목적**: 비주얼 감각에 불확실성이 있는 상황에서 근본적으로 다른 여러 설계 방침을 제시해 사용자가 선택할 수 있는 상태를 만든다.

**발동 상황**: UI/UX 설계 초기 단계에서 "무엇이 정답인지 모르겠다". 완전히 다른 4가지 방향을 검토하고 싶을 때.

**정보 구조**:
1. 헤더 + 배경 설명("반응하는 쪽이 상상하는 것보다 쉽다"는 설계 철학)
2. 프롬프트 예 섹션
3. 공유 데이터셋 설명(4개 방향이 같은 데이터를 써서 비교할 수 있게 한다)
4. D1~D4 의 방향별 섹션: 제목 + 부제(철학) / URL 예 / 비주얼 표현(테이블·목록·터미널 등) / Steal·Skip 칩 모음

**UI 요소**: Copy prompt 버튼, 방향 선택 라디오 버튼, Steal/Skip 칩 모음, Copy reply 버튼.

**생성 시 요점**:
- 4개 방향은 반드시 공통 데이터셋을 쓴다(데이터가 다르면 비교가 되지 않는다)
- 각 방향은 "제목 철학" "비주얼 표현" "요소 선택"의 3층 구조로 통일한다
- 사용자가 각 방향에서 요소를 "가져올 수 있는(Steal)" 칩을 준비한다
- 최종적으로 Copy reply 로 의사결정을 기록할 수 있게 한다

---

## 04. Mock before you wire(Toolbar Mock 형)

**목적**: 본 구현 전에 정적 HTML 목업으로 UI 의 불확실성(배치·조작감·표시 방식)을 시각화해 일찍 의사결정한다.

**발동 상황**: 와이어프레임과 본 구현 사이에서 "정말 이대로 괜찮은가"를 확인하고 싶을 때. UI 부품의 배치 후보가 여러 개이거나 기기 제약(13인치 laptop 등)을 고려하고 싶을 때.

**정보 구조**:
1. 헤더(제목 + 부제 「Know your unknowns · Pre-implementation」)
2. 프롬프트 제시 섹션
3. 산출물 전시 — 여러 레이아웃 안의 정적 HTML(가데이터 포함)
4. **Open questions for you** — Q1~Q4, 질문마다 A/B/C 안 + 배경 이유(기기 제약 등)
5. 반응 템플릿(Copy 버튼과 함께 답변 양식 제공)

**UI 요소**: Copy prompt 버튼, Copy reply 템플릿 버튼, 셀렉터 칩(「Tap a chip to record your pick」).

**생성 시 요점**:
- 본 구현 전에 확정해야 할 미확정 사항을 3~4개로 좁힌다
- 질문마다 여러 개의 시각적 선택지를 준비한다
- 기기 제약이나 UX 상의 이유를 배경으로 명시한다
- 사용자가 "칩을 탭해 기록"할 수 있는 인터랙티브 형식으로 한다

인용 프롬프트 예: "Before wiring anything up, make a single HTML file mocking Acme's new frame-annotation toolbar with fake data."

---

## 05. Brainstorm the intervention(Churn Brainstorm 형)

**목적**: 수정·개선 전에 여러 개입 방법을 제시해 팀이 "어느 것이 최적인지" 판단할 수 있게 한다.

**발동 상황**: 버그 수정·기능 개선 방법이 여러 개다. 영향도·복잡도가 다른 안을 팀에서 비교하고 싶다.

**정보 구조**:
1. 헤더(제목 + 돌아가기 링크)
2. 도입부(목적 설명)
3. 프롬프트 제시 섹션
4. 출력 견본 — 10개 항목 목록. 각 카드는 "번호·제목 / 난이도 라벨(S/M/L/XL) / 파일 경로 / 설명 / 임팩트 / "This resonates" 체크박스"
5. 푸터(시리즈 링크 + 집계용 체크박스)

**UI 요소**: Copy prompt / Copy reply(집계용) 버튼, 난이도 라벨, 체크박스.

**생성 시 요점**:
- 수정안을 10개 정도로 모으고 복잡도(S/M/L/XL)로 단계를 나눈다
- 각 안의 "임팩트"를 명시한다
- 사용자가 "이거다" 싶은 안에 체크할 수 있게 한다
- 여러 사람의 의견을 집계할 수 있는 Copy reply 템플릿을 덧붙인다

---

## 06. The interview(Interview 형)

**목적**: 요건의 모호성을 해소하기 위해 채팅 인터뷰 형식으로 아키텍처에 영향을 주는 질문을 단계적으로 한다.

**발동 상황**: 본 구현 전에 요건이 모호하다. 확인할 점이 많아, 아키텍처 판단에 직결되는 질문으로 좁히고 싶다.

**정보 구조**:
1. 헤더(내비게이션 「← All examples」, 제목, 부제 「Know your unknowns · Pre-implementation」)
2. 목적 설명
3. 프롬프트 예 섹션(복사 가능)
4. 메타데이터 태그: 「7 open questions · ordered by blast radius」

**UI 요소**: Copy 기능, 내비게이션 링크, 태그/라벨.

**생성 시 요점**:
- 질문은 "아키텍처에 대한 영향도(blast radius)"로 우선순위를 매긴다
- 한 번에 질문 하나를 하는 인터뷰 형식의 마인드셋을 유지한다(모든 질문을 한꺼번에 던지지 않는다)
- 사용자의 답변에 따라 방침이 바뀌는 질문으로만 좁힌다(지엽적인 확인은 넣지 않는다)

인용 프롬프트 예: "Interview me one question at a time about anything still ambiguous in the annotation-export feature. Prioritize questions where my answer would change the architecture."

---

## 07. Point at a reference(Reference Port 형)

**목적**: 기존 구현(참조 구현)을 다른 언어·다른 스택으로 포팅할 때 의미론적 대응과 변경 방침을 시각화해 포팅의 정확성을 확보한다.

**발동 상황**: 다른 언어의 구현을 또 다른 언어로 포팅한다. 기존 코드를 새 기술 스택으로 다시 구현한다. "의미가 달라지지 않았는지"를 확인하고 싶다.

**정보 구조**:
1. 헤더(제목 + 부제)
2. 프롬프트 표시 영역
3. **What the crate(참조 구현) actually does** — 글머리표로 기능명(굵게)→파일 경로 대응
4. **Side-by-side: 참조 구현 → 제안판** — PAIR A/B/C 형식으로 왼쪽에 참조 코드(행 번호·주석 마크 ¹²³), 오른쪽에 제안 코드(같은 마크로 대응). 하단에 gotcha notes(【문제명】→설명→대응)
5. **Behaviors: preserved / deliberately changed / dropped** — 3개 카테고리의 표
6. **Edge cases: expected behavior on both sides** — 테이블(Edge case / 참조 구현 / 포팅판 / Match)
7. **Sign-off** — Copy 버튼 2개("semantics confirmed" / correction template)

**UI 요소**: Copy prompt 버튼, 호버 하이라이트(대응 부분을 상호 하이라이트), Pair 라벨, 코드 행 번호, Copy "semantics confirmed" / correction template 버튼.

**생성 시 요점**:
- 주석 마크(¹²³)로 코드와 설명의 대응을 명시한다
- Edge case 는 표 형식으로 두 언어의 동작을 나란히 놓고, Match 열에 일치 여부를 명시한다
- Gotcha notes 에서 언어 고유의 함정을 뽑아낸다
- 최종적으로 "의미를 확인했다"는 sign-off 형식으로 검증 완료를 기록한다

---

## 08. The tweakable plan(조정 가능성 순의 구현 계획)

**목적**: 변경될 가능성이 높은 판단을 계획의 맨 앞에 둔다. "실행 순"이 아니라 "조정 가능성 순(tweak-ability)"으로 정렬해 의사결정자가 고칠 부분을 바로 파악할 수 있게 한다.

**발동 상황**: 구현 계획 리뷰 요청 시. 계획의 어디를 고쳐야 하는지 의사결정자에게 바로 보여 주고 싶을 때.

**정보 구조(3층, tweak → trust 축으로 배열)**:
- **섹션 A 「조정 대상 판단」**: 가장 바뀌기 쉬운 결정을 위에 둔다. 주요 선택지(A1~A3 등)마다 "채택안 vs 대안"을 비교한다. 확신이 낮고 판단이 필요한 항목을 가장 상세하게 쓴다
- **섹션 B 「실행 순서」**: 의존 관계에 따른 단계 목록. 각 단계에 공수를 붙이고 단계적으로 CI 가 통과하도록 보장한다
- **섹션 C 「믿고 맡길 수 있는 기계적 작업」**: 판단이 필요 없는 태스크 묶음. "Boring but necessary". 접어서 숨겨, 상세를 읽지 않아도 계획 전체를 파악할 수 있게 한다

**UI 요소**:
- **↑ tweak ↓ trust** 축 표시(페이지 상단이나 각 섹션 제목에)
- 번호가 붙은 주석(①②③)으로 선택 근거를 시각화
- Copy prompt 버튼
- View alternative(접기) — 대안의 상세
- 하단 「Tweak these three」 — 레버리지가 가장 큰 수정 후보를 3개로 좁혀 바로 제시

**생성 시 요점**:
- 계획 전체를 "확신도"로 3층으로 분류한다. 확신이 낮은 것(판단 필요)은 맨 위에 가장 상세하게, 확신이 높은 것(기계적)은 맨 아래에 접어 둔다
- 리뷰어가 처음 30초 안에 "어디를 고쳐야 하는지"에 도달할 수 있는 구성으로 한다(실행 순으로 늘어놓은 계획서의 반대)
- 「Tweak these three」는 의사결정자에게 마지막 행동을 촉구하는 요소로 필수다

---

## 09. Implementation notes(구현 노트)

**목적**: 구현 진행 중의 발견·변경·판단을 기록하고 계획과의 어긋남을 시각화해 다음 구현 사이클의 학습에 활용한다.

**발동 상황**: 구현 중에 계획과 다르다는 것이 판명된 경우. 기술적 발견(gotcha)을 기록하고 싶다. 팀 공유를 위해 "무엇을 알게 됐는지"를 정리해야 한다.

**정보 구조**:
1. 헤더(제목 「Implementation notes — Know your unknowns」, 내비게이션)
2. 도입부 + 프롬프트 예
3. 메타데이터 카드: `docs/notes/<feature>-implementation.md` / `run started 14:02 · last write 16:51 · branch feat/...` / `11 entries | 4 deviations | 2 need your judgment`
4. 타임라인 항목 목록 — 각 항목은 시각 + 분류 태그 + 제목 + 본문
5. 클로징 섹션(「Fold back into the plan」) — Copy bullets 버튼 + 다음 구현을 위한 지견 3개 항목

**분류 태그**: `Plan-confirmed`(계획대로) / `Discovery`(발견) / `Deviation`(계획에서 벗어남) / `Todo for human`(판단 대기)

**Deviation 항목의 내부 구조(고정 4계층)**:
1. What the plan said
2. What the code revealed
3. Conservative choice
4. Revisit

**UI 요소**: Copy prompt / Copy bullets 버튼, 색으로 구분한 태그, 시간순 배치.

**생성 시 요점**:
- 구현의 시계열 로그로 기록한다(나중에 거슬러 올라가 고쳐 쓰지 않는다)
- Deviation 은 위의 4계층을 반드시 지켜 카드로 만든다
- 마지막에 "다음으로 되돌려 반영(Fold back)"으로 학습을 다음 사이클에 잇는다

---

## 10. The buy-in doc（Pitch Doc）

**목적**: 신기능·변경을 도입하기 전에 이해관계자의 합의(buy-in)를 얻기 위해 가치 제안·Q&A·리스크·결정 사항을 문서 1개로 정리한다.

**발동 상황**: 신기능을 운영에 출시하기 전에 승인이 필요하다. 대형 변경이라 여러 이해관계자의 확인이 필요하다. "왜 이렇게 결정했는지"를 공유 기록으로 남기고 싶다.

**정보 구조(5단계)**:
1. **01 Watch it work** — 데모(동영상 삽입)
2. **02 The pitch** — 가치 제안(문제·솔루션)
3. **03 What reviewers will ask** — Q&A(5개 항목 정도). "Q[번호] 질문 텍스트 → 답변 본문 → 참조 링크" 구조
4. **04 Spec at a glance** — 결정 사항 목록(Area / Decision / Ref 표)
5. **05 Risk, rollback, and what I need from you** — 리스크·롤백 방침·요청 사항
6. 서명란 — 여러 이해관계자의 이니셜·직무·사인오프 항목

**UI 요소**: 데모 동영상 삽입, Q&A 섹션, 테이블 형식의 결정 사항 목록, 서명 필드(여러 명).

**생성 시 요점**:
- "시청→가치 제안→질의응답→결정 사항→리스크"의 5단계 구성을 지킨다
- Q&A 는 **리뷰어가 물을 법한 질문을 미리 예상해** 기재한다(유리한 질문만 늘어놓지 않는다)
- 결정 사항은 표 형식으로 훑어볼 수 있게 한다
- 리스크·롤백 방침을 반드시 명시한다
- 여러 이해관계자의 서명 필드를 준비한다

인용 프롬프트 예: "Package the prototype, the spec, and the implementation notes into a single doc I can drop in Slack to get buy-in on shipping"

---

## 11. Change quiz(머지 전 퀴즈)

**목적**: 큰 변경에 앞서 구현 이해도를 퀴즈로 검증해 머지 전 이해가 충분한지 확인한다. **퀴즈 합격이 머지의 필수 조건**이라는 점이 다른 패턴과 다르다.

**발동 상황**: 복잡한 구현 변경 후 팀 멤버(또는 자기 자신)의 이해도를 확인하고 싶다. 머지 전에 "구현이 무엇인지"를 이해시키고 싶다. 변경으로 인한 의존성·리스크를 명시하고 싶다.

**정보 구조**:
- **Part 1 배경 이해**:
  - 「The mental model」 — Before/After 비교도, 플로우 다이어그램
  - 「Three non-obvious behaviors」 — 카드 형식. 각 항목은 번호(01-03) + **What / Why / Where** 3계층 + 파일 경로 참조
  - 「Existing behavior this leans on」 — 의존 관계 주석 박스, 티켓 번호 링크
- **Part 2 퀴즈 섹션**:
  - 점수 표시(「Score: 0 / 6」)
  - 6문항 정도의 질문
  - 리셋 버튼(「Reset quiz & try again」)

**정보 분류**: 변경 규모(`14 files changed`, `+612 lines added / −148 lines removed` 등의 정량 메트릭), What/Why/Where 계층별 심층 분석, 기존 동작에 대한 의존성, ✓/○ 검증 상태.

**UI 요소**: Copy prompt 버튼, 인터랙티브 퀴즈 답변 장치, 리셋 기능, 점수 표시, 메트릭 표시, 체크 마크.

**생성 시 요점(합격 필수 퀴즈라는 성질을 반드시 반영한다)**:
- 변경을 "멘탈 모델"로 시각화한다(Before/After·플로우 다이어그램)
- "자명하지 않은 동작"은 카드 3개로 좁히고 반드시 What→Why→Where 3층으로 설명한다
- 기존 동작과의 의존성(다른 티켓·기존 거동에 대한 의존)을 명시한다
- 퀴즈는 **대충 훑기를 막기 위한 필수 게이트**로 설계한다. 전 문항을 맞힐 때까지 "합격"을 표시하지 않는다(점수 표시·리셋으로 다시 도전할 수 있게 한다)
- 질문은 "읽으면 아는" 수준이 아니라 구현을 이해하지 않으면 틀리는 문항으로 한다(표면적인 어구의 빈칸 채우기로 만들지 않는다)

인용 프롬프트 예: "I want to make sure I understand everything that happened in this change before I merge. Give me an HTML report on the [feature] diff — context, intuition, what was done — with a quiz at the bottom that I must pass."

---

## 자기 완결형 HTML 규약

11개 패턴 전체에 공통인 출력 규약. 지키지 않으면 "Markdown 벽"으로 퇴행한다.

- **단일 `.html` 파일 1개**로 완결시킨다. 여러 파일·빌드 단계·외부 템플릿에 의존하지 않는다
- **외부 요청 없음**: CDN 로딩·외부 폰트·외부 이미지 URL 을 금지한다. CSS/JS 는 모두 `<style>`/`<script>` 로 인라인화한다. 오프라인에서 더블클릭해도 깨지지 않고 열리는 것이 기준이다
- **라이트·다크 모두 지원**: `prefers-color-scheme` 를 기본으로 하고, 필요하면 테마 전환 UI 를 준비한다. 한쪽 배색으로만 고정하지 않는다
- **복사·붙여넣기용 블록에는 Copy 버튼**을 단다(프롬프트 예·대책 지시·sign-off 템플릿 등, 독자가 그대로 다음 대화나 다른 도구에 붙여넣을 것으로 예상되는 모든 곳)
  - Copy 버튼은 **복사 단위마다 1개씩, 동작하는 `<button>` 요소로 실제로 둔다**(`navigator.clipboard.writeText` 로 대상 블록의 내용을 써넣는다). CSS 클래스만 정의하고 버튼 요소를 두지 않는 것, 페이지 전체에 몇 개만 두는 것은 둘 다 규약 위반이다(도입 검증에서 실제로 관측된 실패: `.copy-button` 의 CSS 만 있고 `<button>` 이 0개)
  - **복사되는 내용은 "그대로 다음 대화에 붙여넣을 수 있는 정형 텍스트"로 한다**. 표시용 DOM 의 `textContent` 를 그대로 옮기면 제목·들여쓰기·인용 부호·라벨 문자열이 섞인다(도입 검증에서 관측된 실패). 복사 페이로드는 표시와 별도로 `data-copy` 속성·`<template>`·JS 안의 문자열로 보관하고, 앞뒤 공백을 제거한 완성형 프롬프트를 써넣는다. 원전의 01-blindspot-pass.html / 09-implementation-notes.html 의 복사 동작이 본보기다
  - **`<template>` 에 페이로드를 보관하는 경우, `template요소.textContent` 는 사양상 항상 빈 문자열을 반환한다**(자식 노드는 `template요소.content`, 즉 별도의 DocumentFragment 쪽에 있다). 반드시 `template요소.content.textContent` 를 읽는다. 이를 틀리면 빈 문자열이 클립보드에 쓰여, 붙여넣는 앱에 따라서는 이전 클립보드 내용이나 "미리 보기가 안 되는 정체 모를 내용"이 붙여넣어진다(도입 검증에서 실제로 관측된 실패). 생성 후 Node.js 등으로 `template.content.textContent` 가 기대대로 비어 있지 않은지 기계적으로 검증한다
  - **`navigator.clipboard.writeText` 단독에 의존하지 않는다**. Artifact(claude.ai)의 샌드박스 iframe 에서는 `writeText` 가 거부되어, 로컬 `file://` 에서는 동작하는데 Artifact 에서는 무반응이 된다(2026-07-06 에 실제 운용에서 관측된 실패). `writeText` 가 reject 되면 `document.execCommand('copy')`(임시 textarea + select)로 폴백하고, 성공·실패 어느 쪽이든 버튼에 눈에 보이는 피드백(「Copied!」「복사할 수 없었습니다」 등)을 표시해 무반응이 되지 않게 한다. Artifact 로 배포할 가능성이 있는 HTML 은 "clipboard API 를 쓸 수 없는 환경"을 기본으로 삼아 구현한다
  - 생성 후 `grep -c '<button' <file>` 가 복사 대상 블록 수와 일치하는지, 복사 내용에 표시용 장식 텍스트가 섞이지 않는지, `writeText` reject 시의 폴백 경로가 구현돼 있는지를 직접 확인한다. Playwright 로 검증하는 경우에는 "일반"과 "`writeText` 를 reject 로 바꿔치기한 샌드박스 모사" 2가지 경로를 통과시킨다
- **생성 위치**: 프로젝트 리포지터리 안에 산출물 파일로 남기면 안 되는 경우에는 프로젝트 밖의 임시 영역(스크래치 경로 등)이나 사용자가 지정한 곳에 생성한다
- **생성 후에는 `open <path>` 로 사용자에게 보여 준다**(또는 Artifact 로 만든다). 생성만 하고 끝내지 말고 실제로 열어 보이는 상태로 만든다

### 출력 매체: 로컬 `.html` 과 Claude Code Artifacts

위 규약을 지킨 HTML 은 그대로 2가지 매체로 낼 수 있다(Artifacts 의 CSP 는 외부 요청을 전부 차단하므로 자기 완결형 HTML 규약과 제약이 정확히 일치한다).

| 매체 | 적합한 상황 | 비고 |
|---|---|---|
| 로컬 `.html` + `open` | 본인만 본다, 오프라인, Artifact 를 쓸 수 없는 환경(API 키 / Bedrock / Vertex 등) | 어떤 환경에서도 동작하는 기본 선택지 |
| [Claude Code Artifacts](https://code.claude.com/docs/en/artifacts) | 팀 멤버에게 URL 로 공유하고 싶다, 세션이 이어지는 동안 같은 페이지를 계속 갱신하고 싶다 | claude.ai 의 비공개 URL 에 공개. 다시 공개하면 같은 URL 이 버전이 붙어 갱신된다. **Team/Enterprise 플랜이면 페이지 헤더의 Share 에서 조직 내에 공유 가능**(조직 밖으로는 불가. 외부에 전달할 때는 HTML 파일 자체를 건넨다). `/login` 으로 로그인이 필요. 소스는 `.html`/`.md`, 렌더링 후 16 MiB 이내 |

buy-in doc(10)이나 리뷰 워크스루처럼 팀 회람이 목적인 패턴은 Artifact 공유가 적합하고, blindspot pass(01)처럼 본인 작업용이면 로컬로 충분하다.
- **실제로 파일을 생성하고, 생성한 경로를 보고한다**. "준비했습니다", "HTML 리뷰 리포트를 작성했습니다"처럼 말로만 하고 실제 파일이 없는 상태는 금지한다. 이는 이 가이드 도입 전 검증에서 실제로 관측된 실패(산출물 허위 보고)이며, 도입의 직접적인 이유 중 하나다

## superpowers 플러그인과의 관계

이 가이드·스킬은 superpowers 플러그인이 없는 환경에서도 단독으로 완결된다. superpowers 가 있는 경우에는 다음 패턴에서 함께 쓰면 워크플로의 앞뒤가 이어진다.

| 패턴 | 함께 쓰는 superpowers 스킬 | 관계 |
|---|---|---|
| 05 Brainstorm the intervention / 06 The interview | `superpowers:brainstorming` | 개입안 도출·요건의 대화형 명확화 자체는 brainstorming 이 맡는다. HTML 아티팩트는 그 출력을 시각화하는 산출물 계층이다 |
| 03 Four design directions / 04 Mock before you wire | `superpowers:brainstorming`(visual-companion) | 대화형 UI 목업은 brainstorming 의 visual-companion(서버 기구)이 이미 갖추고 있다. discovering-unknowns 쪽은 정적 목업 + Open questions 의 구조화에 집중한다 |
| 08 The tweakable plan | `superpowers:writing-plans` | 계획의 내용(단계·의존 관계·공수)은 writing-plans 가 생성한다. tweak/trust 3층 구조의 HTML 화는 본 가이드가 담당한다 |
| 09 Implementation notes | `superpowers:executing-plans` | 실행 단계의 진척 관리·체크포인트는 executing-plans 가 맡는다. 구현 중의 발견·이탈을 시계열 HTML 로 남기는 부분은 본 가이드가 담당한다 |

어느 조합이든 superpowers 쪽은 "사고·실행의 프로세스"를 맡고, discovering-unknowns 쪽은 "그 결과를 자기 완결형 HTML 로 시각화·기록"하는 역할 분담이 된다. superpowers 가 없는 환경에서는 이 가이드에 적힌 정보 구조·생성 절차만으로 각 패턴을 재현할 수 있다.
