# 성명 가나의 가타카나 통일 설계·구현 계획

작성일: 2026-09-13
최종 갱신: 2026-09-20
상태: 진행 중(#5593 / #5552는 머지 완료. 남은 것은 #5594 → #5598)

## 이 파일의 역할

성명 가나를 가타카나로 통일하기 위한 설계와, 거기서 도출한 구현 TODO를 둔다.
결정 경위는 discussion, 현황 사실은 research를 참조한다(여기에는 다시 싣지 않는다).

- 상류: `research/2026/20260913-name-kana-katakana-normalization.md`, `discussion/2026/20260913-name-kana-katakana-normalization.md`
- 정본 리포지토리: app1-frontend(app1 / app1-ai-backend 쪽 변경은 없음. D-7)

## 전제

`users.name_kana`와 Redis `${hashedEmail}:usernameKana`에 히라가나·가타카나가 섞여 있으므로,
입력 수용은 느슨하게(히라가나·반각 가나·전각 공백을 받음) 하고, 저장되는 값은 전각 가타카나로 통일한다.

따르는 결정: D-1(표기의 정의), D-2(읽을 때 변환 + 기존 저장 경로로 채움), D-3(빈 문자열은 그대로·한자 행은 건너뜀),
D-4(Redis는 명시적으로 삭제하지 않음), D-5(개인 정보 스텝을 먼저 냄), D-6(DB 제약은 미채택), D-7(소급하지 않음),
D-8(사전 대응 → 지혈 → 일괄 변환 → 변환 처리 삭제). D-9(placeholder의 취급).

릴리스는 4단계다.

0. **사전 대응**: Step 1~2. 개인 정보 스텝은 지금도 문자 종류 검증이 전혀 없어 혼재가 계속 유입되고 있으므로(research §12) 먼저 막는다
1. **지혈**: Step 3~5를 같은 릴리스에 싣는다. `users.name_kana` 쪽에 이후 들어오는 데이터가 바르게 된다
2. **일괄 변환**: Step 6. 임의·추후. 운영 DB 작업을 기다리지 않고 지혈을 내보내기 위해 릴리스를 나눈다
3. **뒷정리**: Step 7. 일괄 변환 완료가 전제

**스코프 밖**

- 우편번호 마스터의 `prefecture_kana` / `city_kana` / `town_kana`
- ai-backend / dbt / web의 코드 변경(일괄 변환 후의 dbt 실행으로 BigQuery 쪽은 자동으로 따라온다)
- 배포 완료한 리포트·ai-backend 쪽 대화 이력의 소급
- `users`에 대한 CHECK 제약 추가(D-6에서 미채택)

## 구현 상황

2026-09-20에 방침을 교체했다(discussion §결정 재검토). **사용자가 입력한 값을 변환해서 저장하지 않는다.**
표시만 가타카나로 고쳐 본인에게 확인받고, 저장되는 것은 화면에 나와 있던 값 그대로다.
DB 일괄 변환도 하지 않는다.

| # | 내용 | PR | 상태 |
|---|---|---|---|
| 0 | 성명의 참값을 Redis에서 users로 일원화(소속은 Redis에 그대로) | #5593 | 머지 완료(2026-09-20 / `release/20261001`) |
| 1 | 표시용 변환(`toKatakanaName`)과 검증(`checkKatakanaNameFormat`) | #5552 | 머지 완료(위와 같음) |
| 2 | 개인 정보 스텝의 후리가나 검증(**검증만**) | #5594 | 미머지(base `release/20261001`) |
| 3 | enter-name의 가타카나 통일(표시 변환 + 검증 + 문구 + fixture) | #5598 | 미머지(base는 #5594의 브랜치) |

머지 순서는 #5593 → #5552 → #5594 → #5598. 후속 PR은 앞 PR에 스택돼 있으므로,
앞을 머지하면 GitHub가 base를 `release/20261001`로 자동 교체한다.

close한 PR: #5553(정규화해서 저장하는 설계)/ #5554(위와 같음)/ #5556(DB 일괄 변환 스크립트).

### 계획에서 바꾼 점

- **저장 시에 변환하지 않는다.** plan의 「쓰기 시 정규화」(옛 Step 4)는 넣지 않는다.
  화면에 나와 있던 문자열과 저장된 문자열이 다르면 인식 차이가 생기기 때문이다.
  변환은 **폼의 prefill을 화면에 낼 때만** 하고, 본인이 보고 확인한 뒤 저장하게 한다.
- **검증은 입력된 값을 그대로 본다.** 정규화한 뒤 판정하면 히라가나로 입력해도 통과해 버려,
  뒤에서 변환된 값이 저장된다. 히라가나는 에러로 처리해 본인이 고치게 한다.
  다만 전각 공백 구분은 placeholder대로이므로 통과시킨다(`checkKatakanaNameFormat`이 공백을 허용한다).
- **DB 일괄 변환(옛 Step 6)과 그 뒤의 변환 처리 삭제(옛 Step 7)는 하지 않는다.**
  표기가 통일되지 않은 행은 본인이 다음에 성명 입력 화면을 지날 때 고쳐진다.
- **성명의 저장 위치를 users로 일원화하는 것을 맨 앞에 뒀다**(D-10 / #5593).
  plan은 Redis를 전제로 한 설계였지만, 저장 위치가 2곳이면 「어느 쪽을 고쳐야 표기가 통일되는가」가 정해지지 않는다.
  세션 갱신(`useSession().update()`)과 트라이얼 세션의 성명 읽기도 같은 PR에서 막았다.
  **소속(`:nameOfUniversity`)은 Redis에 그대로 두었다.** users로 옮기면, 소속을 묻지 않는 동선에서도
  과거의 소속이 면접 첫머리의 자기소개에 나와 버려, 기존 동작이 바뀌기 때문이다.
- **개인 정보 스텝은 검증만 한다**(옛 Step 2에서 정규화를 뺐다). 이 화면은 가타카나 입력이 전제이므로
  기존 답변의 변환도 하지 않는다. 히라가나로 저장해 둔 답변은 그 칸을 고칠 때까지 다음으로 넘어갈 수 없다.
- **옛 Step 3·4·5는 PR 1개로 만들었다**(#5598). 따로 내면 release 브랜치에 깨진 중간 상태가 생긴다.
  검증만 먼저 내면 기존의 히라가나 사용자가 막히고, 표시 변환만 먼저 내면
  히라가나 필수인 5개 화면에 가타카나가 나와 거꾸로 막힌다.
- **옛 Step 8(seed / fixture)도 #5598에 넣었다.** E2E의 기본 지원자가 히라가나인 채로면
  가타카나 검증에 걸리므로 나눌 수 없다.
- 라벨·입력 예·검증 규칙을 `src/configs/enter-name/name-fields.config.ts`에 모았다.
  plan은 라벨의 클래스 문자열만 상수화할 생각이었지만, 문구와 검증 규칙도 3개 hook에 중복돼 있었다.

### #5575(지원자 정보의 성명을 users에 동기화)와의 관계

같은 시기에 #5575 「지원자 정보의 성명·후리가나를 users에 동기화한다」가 머지됐다.
**개인 정보 스텝의 답변이 `users.name_kanji` / `name_kana`에 반영**되게 됐으므로 이 건과 맞물린다.

1. #5594가 개인 정보 스텝에서 가타카나를 강제한다
2. #5575가 그 값을 `users`에 동기화한다
3. #5598이 `users`의 값을 enter-name에서 가타카나로 표시한다

`users.name_kana`에 들어오는 경로가 「성명 입력 폼」과 「개인 정보 스텝」의 2개가 되지만,
둘 다 가타카나 검증을 거치므로 표기는 통일된다.

**충돌을 1건 해소했다.** #5575의 `NAME_PAIR_USER_COLUMN_BY_CODE`가
`NAME_PAIR_FIELD_CODES`에 의존하는 한편, #5594는 그 상수를 2개(`NAME_KANJI_FIELD_CODE` /
`NAME_KANA_FIELD_CODE`)로 분할하고 삭제했다. **`NAME_PAIR_FIELD_CODES`를 2개 상수로부터
다시 조립해 양립**시켰다(`src/types/entry-movie/additional-answer.ts`).

또한 #5576 / #5577은 이 글을 쓰는 시점에 미머지다. #5577의 `checkInterviewNameKanaFormat`은
#5552의 `checkKatakanaNameFormat`과 정규식이 동일하고(`/^[ァ-ヶーa-zA-Z\s]+$/`),
`checkSeparatedNameFormat`도 `validateNameKana`의 공백 필수와 겹친다. 어느 한쪽으로 모을 필요가 있다.

### 이후의 TODO는 옛 방침 그대로

아래 「TODO」 절은 2026-09-13 시점의 옛 방침(저장 시 정규화·일괄 변환 있음)으로 쓰여 있다.
**위의 구현 상황이 현재의 정본**이다. 옛 Step 6·7은 실시하지 않는다.

## 설계

### 용어

- **정규화 (normalize)**: 입력 문자열을 「저장해도 되는 형태」로 변환한다. NFKC → 히라가나→가타카나 → 공백 접기 → trim.
- **검증 (validate)**: 정규화 후의 값이 D-1의 형태를 만족하는지의 판정. 정규화를 거친 뒤에 한다.
- **일괄 변환**: 기존 행에 정규화를 일괄 적용하는 1회성 처리.

「변환」이라는 말은 정규화의 의미로는 쓰지 않는다(일괄 변환과만 구별한다).

### 정규화·검증 유틸리티

`src/utils/format.ts`에 함수 2개를 추가한다(기존의 `checkKanaFormat`은 `checkKatakanaNameFormat`으로 대체하고 삭제).

```ts
/** 성명 가나를 저장 형태(전각 가타카나·반각 공백 구분)로 정규화한다. */
export function toKatakanaName(value: string) {
  return value
    .normalize('NFKC')
    .replace(/[ぁ-ゖゝゞ]/g, (char) => String.fromCharCode(char.charCodeAt(0) + 0x60))
    .replace(/\s+/g, ' ')
    .trim();
}

/** 정규화 후의 성명 가나가 저장 형태인지. 전각 가타카나·장음·영문자·반각 공백만. */
export function checkKatakanaNameFormat(value: string) {
  return /^[ァ-ヶーa-zA-Z ]+$/.test(value);
}
```

`normalize('NFKC')`가 반각 가나(`ｱｵｿﾞﾗ` → `アオゾラ`)·반각 장음(`ｰ` → `ー`)·반각 작은 글자(`ｬ` → `ャ`)·
전각 공백(U+3000 → 반각)·전각 영문자(`Ａ` → `A`)를 한꺼번에 흡수한다.
히라가나→가타카나는 코드 포인트 +0x60(`ぁ-ゖ` → `ァ-ヶ`, `ゔ` → `ヴ`, `ゝゞ` → `ヽヾ`).

**빈 문자열의 취급(D-3)**: `toKatakanaName('')`은 `''`을 반환하고, `checkKatakanaNameFormat('')`은 false를 반환한다.
빈 문자열은 정상 상태이므로 **호출하는 쪽이 빈 문자열을 먼저 제외한 뒤 검증한다**. 검증 함수 쪽에서는 허용하지 않는다
(「빈 값을 허용할지」는 호출 맥락마다 다르므로 판정을 함수에 묻어 두지 않는다).

- 고르지 않은 안: 외부 라이브러리(kuroshiro 등) 도입. 히라가나→가타카나의 단순 매핑에 의존성을 늘릴 필요가 없다.
- 고르지 않은 안: `translate()`를 이용한 SQL 내 변환. 히라가나 전체 글자의 대응표를 SQL에 쓰게 돼 읽을 수 없다.

### 플로우

```mermaid
flowchart TD
  A[폼 입력] --> B[toKatakanaName으로 정규화]
  B --> C{빈 문자열?}
  C -- 예 --> E[그대로 저장]
  C -- 아니오 --> D{checkKatakanaNameFormat}
  D -- NG --> X[에러 문구 표시]
  D -- OK --> E
  E --> F[Redis :usernameKana에 저장]
  F --> G{prefill 값과 DB 값이 다른가?}
  G -- 다름 --> H[POST /api/users/userId]
  G -- 같음 --> I[아무것도 하지 않음]
  H --> J[서버 측에서 다시 정규화 + 검증]
  J --> K[users.name_kana를 UPDATE]

  L[면접 화면의 읽기] --> M[Redis를 읽음]
  M --> N{값이 있는가?}
  N -- 없음/빈 값 --> O[session.user.name_kana]
  N -- 있음 --> P[값]
  O --> Q[toKatakanaName으로 정규화해 반환]
  P --> Q
```

읽을 때 정규화하는 것은, Redis에 남아 있는 옛 히라가나 값(TTL 24h·DB보다 우선)과
일괄 변환 전의 DB 값 둘 다를 표시·TTS·ai-backend 송신 직전에 통일하기 위해서다.

**DB를 「채우는」 것은 기존의 저장 경로(그림의 G→H)**다. 성명 입력 폼은
「prefill 값과 DB 값이 다르면 `POST /api/users/[userId]`를 호출한다」는 조건을 이미 갖고 있다
(`use-enter-name-form.hook.ts:155`, `enter-name-form.tsx:124`).
prefill을 정규화하면 비교가 불일치가 되어, 이름 입력 화면을 거친 지원자의 행은 그대로 채워진다.

- 고르지 않은 안: 읽기 경로(`getInterviewSession` 등)에서의 DB 되쓰기.
  GET에 부작용이 얹히고, 캐시가 붙은 서버 함수의 동작을 읽기 어려워진다(D-2).
  이름 입력 화면을 거치지 않는 지원자의 행은 일괄 변환(Step 6)에서 건진다.

`libs/get-interview-session.ts:55`의 `usernameKana ?? session.user.name_kana`는
Redis에 빈 문자열이 들어 있으면 DB로 fallback하지 않는다. 채워진 값이 빈 문자열에 가려지므로,
클라이언트 버전(`hooks/use-interview-session.ts:57`)과 같은 `||`로 맞춘다.

### 데이터

| 대상 | 변경 |
|---|---|
| `users.name_kana` | 스키마 변경 없음. 폼을 거쳐 차례로 채워지고, 나머지는 Step 6의 일괄 변환 |
| `user_entry_movie_additional_answers.text_value`(master code = `name_kana`) | 스키마 변경 없음. Step 2에서 검증을 활성화, 기존 행은 Step 6 |
| Redis `${hashedEmail}:usernameKana` | 변경 없음(TTL 24h로 자연 소멸. D-4) |

migration은 만들지 않는다(컬럼 추가·변경이 없으므로).

### 일괄 변환(Step 6)

`scripts/batch/adhoc/normalize-name-kana.ts`를 추가한다.

- 대상: `users`(`deleted = false`)와 `user_entry_movie_additional_answers`(master code = `name_kana`, `deleted = false`)
- 처리: 각 행에 `toKatakanaName`을 적용하고, **값이 바뀌는 행만** UPDATE한다
- 건너뛰기: 빈 문자열, 정규화 후 `checkKatakanaNameFormat`이 false가 되는 행(한자 혼입 등. D-3)
- 출력: 대상 건수 / 갱신 건수 / 건너뛴 건수와, 건너뛴 행의 `user_id` 목록
- `--dry-run`으로 UPDATE 없이 건수만 출력

실행 순서: dev에서 dry-run → dev에서 실행 → 운영에서 dry-run → 운영에서 실행.
운영 실행은 `.claude/skills/company-settings-ops/`의 절차를 따르고, `docs/operations/db-ops/`의 당월 파일에 기록한다.

- 고르지 않은 안: SQL 1문의 UPDATE. 히라가나 전체 글자의 대응표가 필요해 리뷰할 수 없고, 건너뛰기 조건도 표현하기 어렵다.

### API·화면

| 대상 | 변경 |
|---|---|
| `POST /api/users/[userId]` | `usernameKana`를 `toKatakanaName`으로 정규화한 뒤 UPDATE. 빈 문자열이 아닌데 `checkKatakanaNameFormat`이 false면 400 |
| 성명 입력 폼 7종 | 검증을 가타카나 고정으로 통일. prefill 값을 정규화한 뒤 초기값으로 한다 |
| `/personal-info`, `/personal-info/[stepId]` | name-pair의 성·이름을 각각 정규화 + 검증. 기존 답변의 prefill도 정규화한다(D-5·research §13) |
| 면접 화면 | 변경 없음(`getInterviewSession` / `useInterviewSession`의 반환값이 정규화된 값이 된다) |

폼의 문구는 「**항목 이름은 라벨에, placeholder는 입력 예에**」로 모든 화면을 통일한다(D-9 안 A).
기준은 recruitment-flow(`contents/recruitment-flow/interview-setup/enter-name/enter-name.tsx:112,124,137`)다.

| 필드 | 라벨 | placeholder |
|---|---|---|
| 한자 성명 | `성명` | `青空　ひなた` |
| 가나 성명 | `성명(후리가나)` | `アオゾラ　ヒナタ` |
| 학교명 | `{organizationLabel}` | `입력해 주세요` |
| 지원자 ID | `{applicantIdLabel}` | `입력해 주세요` |
| 생년월일 | `생년월일` | `예: 1990/01/01` |

에러 메시지의 주어도 라벨에 맞춘다(`이름(한자)` → `성명`, `이름(읽는 법)` → `성명(후리가나)`).

라벨의 클래스 문자열(`text-sm font-bold text-text01`)은 6개 파일에서 쓰므로,
`src/configs/enter-name/`에 상수로 빼고, recruitment-flow의 `LABEL_TEXT`(같은 파일 `:26`)도
그것을 참조하도록 교체한다.

- 고르지 않은 안: 각 폼에 클래스 문자열을 직접 쓴다. 6곳의 중복이 된다
- service1 마이페이지의 라벨은 기존 스타일(`name-form.tsx:149`의 `text-base font-bold leading-6 text-text01/90`)을 유지한다.
  디자인 계통이 다른 곳과 다르므로, 이번에는 문구만 대상으로 한다

## TODO

### Step 1: 정규화·검증 유틸리티를 추가한다

동작 변경 없음. 이 Step 단독으로 머지할 수 있다.

- [x] `src/utils/format.ts`에 `toKatakanaName` / `checkKatakanaNameFormat` 추가
- [x] `src/utils/format.test.ts`에 단위 테스트 추가(input/expected를 열거. `src/utils`는 같은 계층의 `*.test.ts`가 다수파)

| input | toKatakanaName | checkKatakanaNameFormat |
|---|---|---|
| `あおぞら ひなた` | `アオゾラ ヒナタ` | true |
| `アオゾラ　ヒナタ`(전각 공백) | `アオゾラ ヒナタ` | true |
| `ｱｵｿﾞﾗ ﾋﾅﾀ`(반각 가나) | `アオゾラ ヒナタ` | true |
| `ｺｰﾋｰ`(반각 장음) | `コーヒー` | true |
| `ｷｮｳｺ`(반각 작은 글자) | `キョウコ` | true |
| `こうゔ` | `コウヴ` | true |
| `  やまだ  たろう  ` | `ヤマダ タロウ` | true |
| `Aozora Hinata` | `Aozora Hinata` | true |
| `ＡＯＺＯＲＡ` | `AOZORA` | true |
| `山田 太郎` | `山田 太郎` | **false**(일괄 변환의 건너뛰기 대상) |
| `` | `` | false(호출하는 쪽에서 빈 문자열을 먼저 제외한다) |

확인: `pnpm test src/utils`

### Step 2: 개인 정보 스텝의 가나 검증을 활성화한다(D-5·사전 대응)

**이 스텝을 가장 먼저 낸다.** 개인 정보 스텝은 지금도 문자 종류 검증이 전혀 없어,
한자·히라가나가 계속 유입되고 있다(research §12). `users.name_kana`와는 다른 테이블이므로 독립적으로 릴리스할 수 있다.

기존 답변은 prefill되므로(research §13), 검증 활성화와 prefill 정규화는 반드시 같은 Step에 넣는다.
한쪽만 내면, 저장해 둔 히라가나 때문에 「다음으로 넘어갈 수 없는」 상태가 된다.

**성 / 이름으로 분할해서 검증하지는 않는다.** `checkKatakanaNameFormat`은 반각 공백을 허용하므로,
`joinName`의 출력(`성 이름`)을 그대로 검증할 수 있다. `joinName`(`:399-403`)은 빈 파트를 당겨 붙이므로,
성만 입력하면 공백 없는 1단어로 들어온다. 분할 방식이면 「빈 파트를 어떻게 다룰지」를 따로 정해야 하는데,
결합한 채로 검증하는 편이 규칙 하나로 끝난다.
`maxLength: 100`도 결합 후의 문자열에 대해 적용한다(성·이름 각각이 아니다).

- [x] `src/libs/entry-movie/validate-additional-info.ts:49` … `checkKanaFormat`을 `checkKatakanaNameFormat`으로 교체하고,
      메시지를 「가타카나로 입력해 주세요」에서 §API·화면의 문구에 맞춘다
- [x] `src/libs/entry-movie-additional-answer.server.ts:290` … early return 대상에서 **`name_kana`만** 제외한다.
      `name`(한자 성명)과 `inputType === PERSONAL_INFO_INPUT_TYPE.NAME`은 지금처럼 계속 제외한다
- [x] `src/components/contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.ts:654` …
      `case 'name-pair'`에서 `code === 'name_kana'`일 때만 검증한다
- [x] 같은 파일 `:230-231`(`toAnswerValue`의 name-pair 분기)… `name_kana`의 prefill 값에 `toKatakanaName`을 적용한다
- [x] 같은 파일 `:399-403`(`joinName`) 직전에 `toKatakanaName`을 적용한다
- [x] `maxLength: 100`(`types/entry-movie/additional-answer.ts:60`)이 적용되도록 한다
- [x] `src/libs/entry-movie/validate-additional-info.test.ts`와 `use-personal-info-form.hook.test.ts`에 가나 검증 케이스 추가

확인: `pnpm test`, dev의 `/personal-info`에서 다음을 본다.

1. 히라가나로 입력 → 저장 시 가타카나로 고쳐진다
2. 한자로 입력 → 에러가 되어 다음으로 넘어갈 수 없다
3. **히라가나로 저장해 둔 답변이 있는 상태에서 화면을 다시 연다** → 가타카나로 복원되고, 그대로 다음으로 넘어갈 수 있다

### Step 3: 읽어올 때 정규화

기존 히라가나 값이 폼·면접 화면에서 가타카나로 취급되게 된다.

- [x] `src/libs/get-interview-session.ts:55` … `toKatakanaName`을 적용하고 `??`를 `||`로 통일
- [x] `src/hooks/use-interview-session.ts:57` … 위와 같음(`||`는 현재 그대로)
- [x] SSR 프리필 6곳에 적용
  - `src/components/contents/interview-setup/enter-name/enter-name.tsx:42`
  - `src/components/contents/interview-setup/enter-name-with-birthday/enter-name-with-birthday.tsx:33`
  - `src/components/contents/interview-setup/enter-name-school-name/enter-name-school-name.tsx:32`
  - `src/components/contents/interview-setup/enter-name-with-applicant-id/enter-name-with-applicant-id.tsx:61`
  - `src/components/contents/interview-setup/enter-name-only/enter-name-only.tsx:47`
  - `src/components/contents/service2/interview-setup/enter-name/enter-name.tsx:43`
- [x] `src/components/contents/recruitment-flow/interview-setup/enter-name/hooks/use-enter-name-form.hook.ts:93`의 프리필에 적용
- [x] `src/components/features/enter-name-form/enter-name-form.tsx:66-75` 외에 `forceRefresh`로 Redis를 프리필하는 form 쪽에도 적용
- [x] 기존 테스트 갱신(히라가나 값을 넘기면 가타카나로 반환되는 것을 추가)

확인: `pnpm test`, dev에서 「히라가나로 저장된 사용자가 recruitment-flow의 enter-name을 열어도 버튼을 누를 수 있는」 것.
아울러 「그대로 다음으로 진행하면 `users.name_kana`가 가타카나로 갱신되는」 것을 DB에서 확인한다(D-2의 「채우는」 경로).

### Step 4: 쓸 때 정규화

- [x] `src/app/api/users/[userId]/route.ts` … `usernameKana`에 `toKatakanaName`을 적용. 빈 문자열이 아닌데 `checkKatakanaNameFormat`이 false면 400
- [x] `src/app/api/users/[userId]/__tests__/route.test.ts` … 히라가나·반각 가나·전각 공백·한자 혼입·빈 문자열 케이스를 추가
- [x] 각 폼의 Redis 저장 직전에도 정규화한다(7곳. research §7의 저장 시점 목록)

확인: `pnpm test src/app/api/users`, dev에서 히라가나를 직접 POST해 가타카나로 저장되는 것·한자가 400이 되는 것

### Step 5: 유효성 검사를 가타카나로 통일

Step 3·4와 **같은 릴리스**에 싣는다(D-8의 지혈). Step 3이 먼저 들어가 있으면 기존 사용자는 막히지 않는다.

- [x] `src/components/features/enter-name-form/hooks/use-name-validation.hook.ts` … `kanaVariant`를 폐지하고 가타카나로 고정. 판정은 `checkKatakanaNameFormat`을 사용
- [x] `src/components/features/enter-name-with-birthday-form/hooks/use-birthday-validation.hook.ts:52` … 위 hook의 가나 판정 쪽으로 맞춘다
- [x] `src/components/features/service1/name-form/hooks/use-name-validation.hook.ts:20` … 위와 같음
- [x] `src/components/contents/recruitment-flow/interview-setup/enter-name/hooks/use-enter-name-form.hook.ts:63` … `useNameValidation('katakana')`의 인수를 제거
- [x] 데드 코드 삭제
  - `src/components/contents/interview-setup/enter-name-only/hooks/use-name-validation.hook.ts`
  - `src/components/contents/interview-setup/enter-name-only/hooks/use-update-user-name.hook.ts`
  - `src/components/contents/service1/account/hooks/use-name-validation.hook.ts`
- [x] 라벨 / placeholder / 에러 문구를 §API·화면의 표대로 통일

| 폼 | 대상 행 | 변경 |
|---|---|---|
| `features/enter-name-form/enter-name-form.tsx` | `:165,180,195` | 라벨 3개 추가, placeholder를 입력 예시로 |
| `features/enter-name-only-form/enter-name-only-form.tsx` | `:93,108` | 라벨 2개 추가, placeholder를 입력 예시로 |
| `features/enter-name-loginless-form/enter-name-loginless-form.tsx` | `:22,37` | 위와 같음 |
| `features/enter-name-with-applicant-id-form/enter-name-with-applicant-id-form.tsx` | `:143,158,173` | 라벨 3개 추가, placeholder를 입력 예시로 |
| `features/enter-name-with-birthday-form/enter-name-with-birthday-form.tsx` | `:152,167,182` | 라벨 3개 추가, placeholder를 입력 예시로 |
| `features/service1/name-form/name-form.tsx` | `:151,166,155,171` | 라벨 `성명(읽는 법)` → `성명(후리가나)`, placeholder를 입력 예시로(스타일은 현행 유지) |
| `contents/recruitment-flow/interview-setup/enter-name/enter-name.tsx:26` | — | `LABEL_TEXT`를 `src/configs/enter-name/`의 상수로 교체 |

- [x] 에러 메시지의 주어를 통일
  - `features/enter-name-form/hooks/use-name-validation.hook.ts:51,53`
  - `features/enter-name-with-birthday-form/hooks/use-birthday-validation.hook.ts:73,75`
  - `features/enter-name-form/hooks/use-name-validation.hook.test.ts:22`의 기대값 상수
- [x] 기존 테스트의 기대값 갱신(`use-name-validation.hook.test.ts:32-64`, `use-birthday-validation.hook.test.ts:56-66,210-226`)
- [x] **E2E를 placeholder 변경에 맞춘다**(placeholder로만 요소를 찾고 있어서 바꾸면 실패한다)
  - `src/e2e/pages/interview-setup/enter-name.page.ts:39,44,45`
  - `src/e2e/pages/interview-setup/enter-name-with-applicant-id.page.ts:41,48,49`
  - `src/e2e/specs/pages/interview-setup/enter-name.spec.ts:28`(placeholder로 값을 assert하고 있음)

확인: `pnpm test`, `pnpm e2e`(`company2-ap-v3-validation.spec.ts` 포함).
QA에서는 다음 2가지를 반드시 본다.

1. 히라가나로 등록된 기존 사용자가 모든 폼을 통과할 수 있다
2. 라벨 추가로 5개 화면의 레이아웃이 깨지지 않았다(입력란이 1개 늘어난 만큼의 세로 여백·SP 폭)

### Step 6: 기존 데이터 일괄 변환(선택·추후)

지혈(Step 3~5)이 운영에 나간 후. 하지 않아도 앞으로의 데이터는 올바르게 되지만,
실시하면 Step 7에서 읽기 시점 변환을 삭제할 수 있다.

- [ ] research §미확인 사항의 SQL을 dev / 운영에서 실행하고 건수를 research에 추가 기록
- [x] `scripts/batch/adhoc/normalize-name-kana.ts` 추가(`--dry-run` 포함)
- [x] `package.json`에 `batch:normalize-name-kana` 추가
- [ ] dev에서 dry-run → 실행 → 건수와 결과 기록
- [ ] 운영에서 dry-run → 실행 → `docs/operations/db-ops/`의 해당 월 파일에 기록(변경 전 값의 백업 포함)
- [ ] 건너뛴 행(한자 혼입 등)의 건수를 기록한다. 행 복구는 하지 않고, 재이용 시 재입력에 맡긴다(D-3)
- [ ] 다음 dbt 실행 후, BigQuery의 `dim_users.name_kana`가 따라왔는지 확인

확인: dry-run 건수와 실행 후 건수가 일치할 것. `select count(*) from users where deleted = false and name_kana ~ '[ぁ-ゖ]'`가 0이 될 것

### Step 7: 읽기 시점 변환 삭제(Step 6 완료 후)

- [ ] Step 3에서 넣은 `toKatakanaName` 호출을 삭제한다(읽기 경로만. 쓰기 쪽은 남긴다)
- [ ] 삭제 전에 Redis의 오래된 키가 TTL로 사라진 것(지혈 릴리스로부터 24시간 이상)을 확인한다
- [ ] 삭제 후 `select count(*) from users where deleted = false and name_kana ~ '[ぁ-ゖ]'`가 0 그대로인지 확인한다

확인: `pnpm test`, `pnpm e2e`

### Step 8: seed / 픽스처의 표기 통일

- [x] `prisma/seeds/development/dummy-data/users.csv`의 `name_kana`를 가타카나로
- [x] `src/e2e/helpers/test-user.ts:9`를 가타카나로
- [x] `src/e2e/specs/pages/interview-setup/enter-name.spec.ts:27`을 가타카나로
- [x] `src/e2e/pages/interview-setup/enter-name-only-mobile.page.ts:8,30-31,46-47`의 「히라가나가 복원되어 거부된다」는 주석 삭제(해당 현상이 해소되므로)

확인: `pnpm e2e`

## 참조

- research: `research/2026/20260913-name-kana-katakana-normalization.md`(file:line 근거는 모두 여기)
- discussion: `discussion/2026/20260913-name-kana-katakana-normalization.md`
- PR #4836 / issue #1742(company2 AP의 가나 입력을 가타카나화. `kanaVariant`의 도입 출처)
- `.claude/skills/company-settings-ops/`(운영 SQL / 배치 실행 절차), `docs/operations/db-ops/`(실행 기록)
- `.claude/skills/frontend/testing.md`(테스트 분해 방침)
