---
name: code-comments
description: 코드 주석 작성 규칙. 코드 구현·수정·리팩터링·리뷰 시 자동으로 사용. 주석을 쓸지 고민될 때, 기존 주석의 갱신·삭제 판단, JSDoc 작성법에 관한 질문에서 발동.
allowed-tools: Read, Grep, Glob
---

# Code Comments Skill

이 저장소의 코드 주석 작성 규칙.

## 대원칙

**주석에는 「코드가 말할 수 없는 것」만 쓴다. 기본값은 「쓰지 않는다」.**

코드는 「무엇을·어떻게」를 말할 수 있지만 「왜·왜 다른 방법이 아닌가」는 말할 수 없다.
주석이 맡는 것은 후자뿐이다. 전자를 주석으로 반복하는 것은 노이즈이며 미래의 거짓말(주석과 코드의 어긋남)이 자라는 온상이 된다.

> Comments should describe things that aren't obvious from the code.
> — John Ousterhout, *A Philosophy of Software Design*

## 주석을 쓰기 전의 판단 흐름

```
주석을 쓰고 싶어졌다
    ↓
Q1. 코드를 읽으면 알 수 있는 내용인가?
    → Yes: 쓰지 않는다
    ↓
Q2. 이름 짓기·함수 추출·타입·상수화로 표현할 수 있는가?
    → Yes: 코드를 리팩터링하고 쓰지 않는다
      (예: 주석이 붙은 복잡한 조건식 → 의도를 이름으로 담은 boolean 변수로 추출)
    ↓
Q3. 리뷰어용·작업 관리용의 일시적인 정보인가?
    → Yes: PR 설명·PR 코멘트·issue 에 쓴다. 코드에는 쓰지 않는다
    ↓
Q4. 「코드가 보여 줄 수 없는 제약·이유」가 남아 있는가?
    → Yes: 그것만 1~2줄로 쓴다
    → No: 쓰지 않는다
```

## 써야 할 주석(이 목록에 있는 것만)

| 종류 | 내용 | 예 |
|---|---|---|
| Why / Why not | 언뜻 부자연스럽고 비효율적이거나 장황해 보이는 구현을 택한 이유 | `// FastAPI 쪽은 끝에 슬래시가 붙은 형태로 정의되어 있어, 없으면 307→405 가 된다` |
| 제약·함정 | 어기면 코드 겉모습으로는 상상할 수 없는 방식으로 깨지는 제약 | `// interviewScene 에 'custom' 을 저장하면 지원자 쪽에서 무효로 취급되므로 interviewUrl 을 직접 갱신한다` |
| 외부 요인 회피책 | 브라우저·라이브러리 버그 회피, 외부 API 의 사양 사정(가능하면 사양·issue 의 URL 을 덧붙인다) | `// Safari 는 AudioContext 의 자동 재개를 지원하지 않으므로 명시적으로 resume 한다` |
| 자명하지 않은 값·경계 | 단위, 타임존, 경계 조건, 매직 넘버의 근거(상수명으로 표현할 수 없는 경우만) | `// 타임아웃은 Cloud Run 의 요청 상한 (60s) 보다 짧아야 한다` |
| 공개 인터페이스의 JSDoc | 여러 레이어에서 쓰이는 함수·타입에서 시그니처만으로는 알 수 없는 사항(부수 효과·사전 조건·기본값)만 | `/** @default 'medium' */` |
| 인용 출처 | 복사한 코드·알고리즘의 출처 링크 | `// https://stackoverflow.com/a/xxxx 를 바탕으로 구현` |

## 쓰면 안 되는 주석

### 1. 코드의 되풀이(What 주석)

읽으면 알 수 있는 것을 한국어로 번역하지 않는다.

```typescript
// ❌ 세미나 목록을 조회한다
const seminars = await fetchSeminars(companyCode);

// ❌ isOpen 이 true 인 경우에만 처리한다
if (isOpen) {
```

### 2. 섹션 제목 주석

`// 유효성 검사` `// API 요청` 같은 구분 주석은 함수 추출이나 빈 줄로 구조를 드러낸다. 제목을 쓰고 싶어졌다면 함수가 너무 길다는 신호다.

### 3. 작업 관리 정보

issue 번호·티켓 번호·페이즈명·「~대응」「향후 추가 예정」은 쓰지 않는다. 그 정보는 issue / PR 이 갖는다. 코드에 남으면 작업이 끝난 뒤에도 영원히 남는다.

```typescript
// ❌ #1941 대응: 기본값을 공개로 변경
// ❌ Phase 2 에서 삭제 예정
// ❌ TODO: 향후 에러 처리 추가
```

TODO / FIXME 는 머지에 포함하지 않는다. 남은 작업은 issue 로 만든다(주석에 issue 번호를 쓰는 것이 아니라 issue 쪽에 코드 위치를 쓴다).

### 4. 경위·변경 이력·변명

「~에서 이동」「이전에는 ~였다」「실제 데이터에서 의도적으로 벗어남」 같은 경위 설명은 git log / PR 에 남는다. 코드에는 현재 모습만 쓴다. fixture·테스트 데이터에 붙이는 경위 주석도 마찬가지로 쓰지 않는다.

### 5. 규약대로 작성한 정형 구현에 대한 설명

Route Handler·Prisma 쿼리·CRUD·hook 의 정형 부분 등 **저장소의 규약(각 skill)을 따랐을 뿐인 구현에는 설명이 필요 없다**. 동일한 규칙으로 작성된 레이어에서는 「규약에서 벗어난 점」만 주석을 달 가치가 있다.

```typescript
// ❌ 요청 본문을 파싱해 유효성을 검사한다
const body = schema.parse(await request.json());

// ❌ 회사 코드로 세미나를 좁힌다
const seminars = await prisma.seminar.findMany({ where: { companyCode } });
```

### 6. 주석 처리된 코드

삭제한다. 이력은 git 에 있다.

### 7. JSDoc 에서 타입·인수명 바꿔 말하기

타입 정보는 TypeScript 가 갖고 있다. `@param {string}` 같은 타입 표기나 인수명을 바꿔 말할 뿐인 `@param` 은 쓰지 않는다. JSDoc 자체도 시그니처로 전달된다면 필요 없다.

```typescript
// ❌
/**
 * 세미나를 조회한다
 * @param companyCode 회사 코드
 * @returns 세미나 배열
 */
export async function fetchSeminars(companyCode: string): Promise<Seminar[]> {
```

## 분량 기준

- 주석은 **드물어야** 한다. 몇 줄마다 주석이 있는 파일은 주석 과다이거나 코드의 표현력 부족 중 하나다
- 주석 하나는 1~2줄. 긴 설명이 필요하면 설계를 문서(`docs/` / PR / issue)에 쓰고 코드에는 쓰지 않는다

## 유지 보수

- **코드를 바꿨다면 주변 주석이 거짓이 되지 않았는지 반드시 확인한다.** 어긋난 주석은 「주석 없음」보다 해롭다(읽는 사람은 거짓을 믿고 디버깅한다)
- 거짓이 된 주석은 갱신하거나 삭제한다. 고민되면 삭제
- 주석은 대상 코드 바로 앞이나 같은 줄에 둔다. 떨어진 곳의 주석은 변경할 때 놓쳐서 어긋난다
- 기존 코드에서 금지 목록에 해당하는 주석은 그 파일을 수정하는 김에 삭제해도 된다(삭제만 하는 대규모 PR 은 만들지 않는다)

## 언어

주석은 한국어로 쓴다(기존 코드에 맞춘다). 기술 용어·식별자는 영어 그대로 쓴다.

## 리뷰 시 체크 관점

- [ ] 차이에 「쓰면 안 되는 주석」(되풀이·제목·issue 번호·경위·정형 구현 설명)이 포함되어 있지 않은가
- [ ] 변경한 코드 주변의 주석이 변경 후에도 맞는가
- [ ] 주석으로 보충하고 있는 내용을 이름 짓기·함수 추출로 표현할 수 없는가

## 참고 자료

- [A Philosophy of Software Design (John Ousterhout)](https://www.goodreads.com/work/quotes/61938796-a-philosophy-of-software-design) — 「주석에는 코드에서 자명하지 않은 것을 쓴다」
- [Best practices for writing code comments (Stack Overflow Blog)](https://stackoverflow.blog/2021/12/23/best-practices-for-writing-code-comments/) — 코드 복제 금지·Why 설명·출처 링크
- [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html) — 정보를 더하지 않는 주석/JSDoc 금지
- [Comments (refactoring.guru)](https://refactoring.guru/smells/comments) — 주석은 code smell 이며 리팩터링으로 해소한다
