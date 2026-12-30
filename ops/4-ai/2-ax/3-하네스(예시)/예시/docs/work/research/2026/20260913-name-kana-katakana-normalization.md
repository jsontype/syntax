# 성명 가나(name_kana)의 표기 혼재 조사

작성일: 2026-09-13
최종 갱신: 2026-09-13
상태: 완료

## 이 파일의 역할

`users.name_kana`에 히라가나와 가타카나가 섞여 있는 현황의 사실을 정리한다.
어떻게 고칠지에 대한 판단은 두지 않는다(discussion으로).

- 하류: `discussion/2026/20260913-name-kana-katakana-normalization.md`
- 관련: PR #4836(company2 AP의 가나 입력을 가타카나화 / issue #1742)

## 목적과 범위

「성명 가나를 가타카나로 통일한다」를 위한 판단 자료로 다음을 밝힌다.

1. 가나 값이 어디에 저장되고, 어디에서 읽히며, 어디로 나가는가
2. 입력 검증이 화면마다 어떻게 갈려 있는가
3. DB를 고쳐 쓰는 것만으로는 고쳐지지 않는 계층(캐시·외부 전송된 데이터)은 어디인가

조사 시점: 브랜치 `app1-frontend` / 커밋 `f58e60fa7`.
대상 외: 우편번호 마스터의 `prefecture_kana` / `city_kana` / `town_kana`(`schema.prisma:307-309`,
`scripts/batch/monthly/import-postal-code.ts`에서 온 별개 데이터).

## 결론

- 가나 값의 저장 위치는 2개 테이블(`users.name_kana`와 `user_entry_movie_additional_answers.text_value`) + Redis 1개 키.
- 입력 검증은 **히라가나 필수가 5개 화면, 가타카나 필수가 3개 화면**으로 갈려 있고, 같은 컬럼·같은 Redis 키에
  양쪽이 모두 기록되는 구조이다. 서버 쪽 문자 종류 검증은 **어느 경로에도 없다**.
- 정규화(trim / 전각·반각 / 가나 변환)를 하는 코드는 리포지토리 전체에 하나도 없다.
- `users.name_kana`에 한자가 섞이는 일은 현행 코드에서는 일어나지 않는다. 다만 문자 종류 검증이 없었던 기간(2024-11-12 ~ 2024-12-04)에 만들어진 행과, 서버 검증이 없어 생기는 API 직접 호출만 예외이다(§12).
- 개인정보 스텝 쪽의 `name_kana`는 **지금도 문자 종류 검증이 전혀 없어** 한자가 들어갈 수 있다(§5·§12).
- Redis `${hashedEmail}:usernameKana`는 DB보다 우선해서 읽힌다(`get-interview-session.ts:55`).
  TTL은 24시간 고정(`redis-wrapper.ts:39`).
- 가나 값은 면접 중의 VH 호칭·TTS·ai-backend로 전송되고, dbt를 거쳐 기업 제공 리포트의 「성명_가나」 열에도 출력된다.

## 사실

### 1. 저장 위치

| # | 저장 위치 | 실체 | 비고 |
|---|---|---|---|
| 1 | `users.name_kana` | `schema.prisma:15`(`VarChar(255)` NOT NULL, 기본값 없음) | 정본 |
| 2 | `user_entry_movie_additional_answers.text_value` | `schema.prisma:1463-1488`. master code = `name_kana` | 개인정보 스텝. `users`와는 동기화하지 않는다 |
| 3 | Redis `${hashedEmail}:usernameKana` | `redis.ts:15`의 `hashEmail`(sha256 앞 16자리) | TTL 86400초 고정(`redis-wrapper.ts:38-40`) |

2번은 성·이름을 `joinName`(`use-personal-info-form.hook.ts:399-403`)으로 **trim → 반각 공백 결합**한 1개 문자열로 들어간다.
`TemporaryAtsSession`(`schema.prisma:554-579`)에는 `name`은 있지만 가나 컬럼은 없다.

### 2. 쓰기 경로

사용자 입력이 `users.name_kana`에 들어가는 경로는 **`POST /api/users/[userId]` 하나뿐**.

- `src/app/api/users/[userId]/route.ts:43` … `...(usernameKana !== undefined && { nameKana: usernameKana })`.
  문자 종류·길이·trim 어느 검증도 없이, 받은 값을 그대로 UPDATE한다.
  20-33행은 「모든 필드가 undefined면 400」, 35행은 본인 확인뿐.

나머지는 모두 빈 문자열 고정이며, ATS에서 가나를 받는 입구는 없다.

| 경로 | file:line | 값 |
|---|---|---|
| 가입(정상 흐름 / Cognito 불일치 복구) | `api/auth/signup/route.ts:123` / `:108` | `''` |
| NextAuth 최초 로그인 시 생성 | `libs/auth-options.server.ts:433` | `''` |
| 트라이얼 익명 | `api/trial/anonymous-id/route.ts:28` | `''` |
| Service2 로그인리스 | `api/(service2)/service2/loginless/session/route.ts:94` | `''` |
| ATS6 / ATS3 / ats2 / ats4 / ats1 로그인리스 | `api/ats/ats6/.../route.ts:55`, `ats3:55`, `ats2:99`, `ats4:83`, `ats1:116` | `''` |
| app1 web(미리보기 / 메일 시작) | `app1/services/web/src/libs/users.server.ts:36,59` | `''` |

→ **빈 문자열은 정상적인 기존 상태**이며, `auth-options.server.ts:486`의 `hasProfile` 판정이 여기에 의존한다.

개인정보 스텝(저장 위치 2)은 `libs/entry-movie-additional-answer.server.ts:530-548`에서 create/update한다.

### 3. 입력 검증(화면별 차이)

판정 로직은 5개 파일에 복사되어 있다. 가변적인 것은 1개뿐이고, `kanaVariant`는
hook 인자로만 전달되며, props로 컴포넌트 경계를 넘지 않는다.

| # | file:line | 정규식 | 문구 | 상태 |
|---|---|---|---|---|
| 1 | `components/features/enter-name-form/hooks/use-name-validation.hook.ts:25` | `kanaVariant==='katakana' ? /^([ァ-ヶー]\|[a-zA-Z]\|\s)+$/ : /^([ぁ-んー]\|[a-zA-Z]\|\s)+$/` | `:44`「…은(는) ${kanaLabel} 또는 영문 표기만 사용할 수 있습니다.」 | 현역·유일한 가변판 |
| 2 | `components/features/enter-name-with-birthday-form/hooks/use-birthday-validation.hook.ts:52` | 히라가나 고정 | `:66`「히라가나 또는 영문 표기만」 | 현역 |
| 3 | `components/features/service1/name-form/hooks/use-name-validation.hook.ts:20` | 히라가나 고정 | `:41`「성명(읽는 법)은 히라가나…」 | 현역 |
| 4 | `components/contents/interview-setup/enter-name-only/hooks/use-name-validation.hook.ts:19` | 히라가나 고정 | `:35` | **데드 코드**(import하는 곳 0건) |
| 5 | `components/contents/service1/account/hooks/use-name-validation.hook.ts:20` | 히라가나 고정 | `:40` | **데드 코드**(import하는 곳 0건) |

모두 32자 상한·성과 이름 사이 공백 필수(`/[\s　]/`, 위치는 불문).

`'katakana'`를 넘기는 곳은 1곳뿐.

- `components/contents/recruitment-flow/interview-setup/enter-name/hooks/use-enter-name-form.hook.ts:63`
  (PR #4836 「company2AP의 AI 면접 이름 입력 후리가나를 가타카나(Figma 준수)로 변경」에서 유래)

### 4. 화면 × 가나 종류

| 루트 | 계통 | 구현 | 가나 |
|---|---|---|---|
| `/interview-setup/enter-name`(+ `/tutorial/...`) | entry | EnterNameForm | 히라가나 |
| `/interview-setup/enter-name-school-name` | entry | EnterNameForm | 히라가나 |
| `/interview-setup/enter-name-only` | entry | EnterNameOnlyForm | 히라가나 |
| `/interview-setup/enter-name-loginless` | entry | EnterNameLoginlessForm | 히라가나 |
| `/interview-setup/enter-name-with-applicant-id`(+ `/tutorial/...`) | entry | EnterNameWithApplicantIdForm | 히라가나 |
| `/interview-setup/enter-name-with-birthday` | entry | EnterNameWithBirthdayForm | 히라가나 |
| `/try/interview-setup/enter-name` | service1 | EnterNameForm(entry와 공용) | 히라가나 |
| `/mypage/account` | service1 | features/service1/name-form | 히라가나 |
| `/service2/enter-name` | service2 | EnterNameForm | 히라가나 |
| `/interview-setup/recruitment-flow/enter-name` | entry / AP 채용 플로우 | useEnterNameForm | **가타카나** |
| `/interview-setup/recruitment-flow/enter-name-only` | 위와 같음 | 위와 같음 | **가타카나** |
| `/interview-setup/enter-name-only/mobile` | 위와 같음(company2 AP 입구) | 위와 같음 | **가타카나** |
| `/personal-info`, `/personal-info/[stepId]` | 녹화 전형·지원자 기본 정보 | name-pair | 표기는 가타카나·**검증 없음**(아래 5) |

placeholder도 갈려 있다. 히라가나 계열은 모두 `おなまえ（読み仮名）`(이름(읽는 법))(`enter-name-form.tsx:180` 외),
service1은 `おなまえ（よみがな）`(`service1/name-form/name-form.tsx:165,171`),
recruitment-flow만 `アオゾラ　ヒナタ`(`recruitment-flow/interview-setup/enter-name/enter-name.tsx:124,130`).

### 5. `checkKanaFormat`은 실행 시 도달하지 않는다

- `utils/format.ts:35-37` … `/^[ァ-ヶーｱ-ﾝﾞﾟ]+$/`
- 유일한 호출은 `libs/entry-movie/validate-additional-info.ts:49`(`validation: 'kana'`인 code에 대해).
- `validation: 'kana'`를 가진 code는 `name_kana`뿐(`types/entry-movie/additional-answer.ts:60`).
- 그런데 `name_kana`는 `NAME_PAIR_FIELD_CODES`(`additional-answer.ts:289`)에 포함되어,
  클라이언트(`use-personal-info-form.hook.ts:654`의 `case 'name-pair': return null`)와
  서버(`entry-movie-additional-answer.server.ts:290`의 조기 return) **양쪽에서 형식 검증이 건너뛰어진다**.
- → 개인정보 스텝의 `name_kana`에는 문자 종류도 `maxLength: 100`도 적용되지 않는다. UI의 주석 문구
  「전각 가나　예) アオゾラ」(`use-personal-info-form.hook.ts:132`)에는 강제력이 없다.
  테스트 `libs/entry-movie/validate-additional-info.test.ts:43`만 초록불로 통과하므로 알아차리기 어렵다.

### 6. 정규식의 실제 동작(Node로 실측)

`f58e60fa7`의 정규식을 그대로 실행한 결과.

| 입력 | `checkKanaFormat` | katakana variant | hiragana variant |
|---|---|---|---|
| `アオゾラ` | OK | OK | NG |
| `あおぞら` | NG | NG | OK |
| `アオゾラ ヒナタ`(반각/전각 공백) | **NG**(공백을 일절 허용하지 않음) | OK | NG |
| `ｱｵｿﾞﾗ`(반각 가나) | OK | NG | NG |
| `ｺｰﾋｰ`(반각 장음 U+FF70) | **NG**(`ｱ-ﾝ` 범위 밖) | NG | NG |
| `ｷｮｳｺ`(반각 작은 글자) | **NG**(위와 같음) | NG | NG |
| `ヴ` / `ゔ` | `ヴ` OK·`ゔ` NG | `ヴ` OK | **`ゔ`도 NG**(`ぁ-ん`은 U+3093까지) |
| `Aozora Hinata` | NG | OK | OK |

`\s`는 U+3000을 포함하므로 클래스 안의 `　`는 중복이다. 공백의 위치는 검사하지 않으므로
맨 앞·맨 뒤의 공백만으로도 「성과 이름 사이 공백 있음」으로 판정된다.

### 7. 읽기 경로와 캐시

- `libs/auth-options.server.ts:509-524` … `session()` 콜백이 **매 요청마다** `prisma.user.findUnique`를 실행해
  `session.user.name_kana`에 싣는다. **`name_kana`를 DB에서 읽는 유일한 경로**이며, JWT에는 실리지 않으므로 stale해지지 않는다.
- `libs/auth-options.server.ts:486` … `hasProfile = !!nameKanji && !!nameKana`는 **JWT에 구워진다**.
- `libs/get-interview-session.ts:42,55` … 서버 쪽. `usernameKana ?? session.user.name_kana ?? ''`.
  **Redis 우선**. `??`이므로 Redis에 빈 문자열이 들어 있으면 DB로 fallback하지 않는다.
- `hooks/use-interview-session.ts:50,57` … 클라이언트 쪽. 마찬가지로 Redis 우선이지만 `||`이므로 빈 문자열은 DB로 fallback한다(**서버판과 비대칭**).
- `hooks/use-redis.ts:83-88`은 React Query의 캐시를 staleness를 무시하고 즉시 반환한다.
  `app/providers.tsx:41-42`의 기본값은 staleTime / gcTime 모두 1주일.
  `forceRefresh: true`를 쓰는 것은 enter-name 계열 폼뿐이고, 면접 화면은 쓰지 않는다.
- `hooks/use-redis.ts:151`의 `deleteValue`는 **어디에서도 호출되지 않는다**. `usernameKana` 키를 지우는 코드는 없다.
- SSR 프리필(Redis 우선으로 초기값을 만듦): `contents/interview-setup/enter-name/enter-name.tsx:31,42`,
  `enter-name-with-birthday:27,33`, `enter-name-school-name:23,32`, `enter-name-with-applicant-id:29,61`,
  `enter-name-only:20,47`, `contents/service2/interview-setup/enter-name:32,43`.

### 8. 가나 값의 출구

- **VH의 호칭**: `features/engine1-viewer/engine1-viewer.tsx:123-124`와
  `features/v2/engine1-viewer/hooks/use-create-animation-request.hook.ts:99-100`이
  가나 이름을 공백으로 나눠 성을 취하고, `getCustomGreetingText(..., applicantFamilyName)`(`types/interviewers.ts:407-418`)에 넘긴다.
  템플릿은 `utils/company-custom-helper.ts:329,333,340,344`.
- **turn 0의 자기소개 발화**: `engine1-viewer.tsx:358` / `use-create-animation-request.hook.ts:190`의
  `오늘 잘 부탁드립니다. ${nameOfUniversity}의 ${username}입니다`. `username`에는 가나 이름이 들어간다.
- **ai-backend로 전송**: `features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:87,111`(v1)과
  `features/v2/.../use-get-dialogue-request.hook.ts:89,113`(v2)의 `applicantFamilyName`.
- **TTS**: `hooks/audio-hooks/use-voice-synthesis.hook.ts:232,334,370`. 성명이 들어간 인사말이 음성 합성에 전달된다.
- **ai-backend의 리포트 생성**: `app1-ai-backend/app/services/feedback_report/analyzer.py:132-147,171-173`이
  리포트 입력 중의 `name_kanji`를 `name_kana`로 일괄 치환한다(`get_user_name_kana`는 `:223-229`).
- **기업 제공 리포트(BigQuery)**: `dbt/models/base/base_users.sql:19,38`이 AlloyDB에서 `name_kana`를 가져오고,
  `dbt/models/core/dim/dim_users.sql:22` → `dbt/models/mart/wt_report_for_company.sql:196`을 거쳐
  `dbt/models/provide/*.sql` / `bigquery/report_for_company/*.sql` 합계 136개 파일에서 「성명_가나」 등으로 출력된다.
- **ATS webhook은 보내지 않는다**: `services/ats/{ats1,ats2}/webhook.ts`는 `nameKanji`뿐.
- app1 web의 지원자 상세는 `nameKana`를 「성명(후리가나)」로 표시한다
  (`app1/services/web/src/utils/additional-info-answer.ts:168`). CSV 출력에는 포함되지 않는다.

### 9. 정규화 코드는 존재하지 않는다

`normalize('NFK` / `toKatakana` / `toZenkaku` / `toHankaku` / `zenkaku` / `hankaku`를
`src/` `scripts/` `prisma/` 전 영역에서 grep해 0건. 가나 변환 라이브러리도 `package.json`에 없다.
`trim()`은 「비어 있는지 판정」에만 쓰이고 저장 값에는 적용되지 않는다.
예외는 개인정보 스텝의 `joinName`(`use-personal-info-form.hook.ts:399-403`)뿐.

### 10. seed와 테스트 픽스처도 갈려 있다

| 위치 | 표기 |
|---|---|
| `prisma/seeds/development/dummy-data/users.csv` | 히라가나(`やまだ たろう` 등) |
| `prisma/seeds/development/qa-interview-limit-data.ts:142,149,156` | 가타카나 |
| `src/e2e/helpers/test-user.ts:9` | 히라가나(`てすと たろう`) |
| `src/e2e/helpers/test-user.ts:24` | 가타카나(`アオゾラ　ヒナタ`) |
| `src/e2e/specs/pages/interview-setup/enter-name.spec.ts:27` | 히라가나 |

`src/e2e/pages/interview-setup/enter-name-only-mobile.page.ts:8,30-31,46-47`에는
「다른 플로우에서 저장한 히라가나가 복원되면 가타카나 검증에 걸려 버튼이 disabled인 채로 남는다」는
**기지의 현상이 주석으로 남아 있다**. 혼재가 이미 UI 막힘으로 드러나고 있다.

### 11. 기존 테스트

| 파일 | 무엇을 검증 |
|---|---|
| `components/features/enter-name-form/hooks/use-name-validation.hook.test.ts:32-64` | 기본값=히라가나 / `'katakana'` 지정 양쪽을 망라 |
| `components/features/enter-name-with-birthday-form/hooks/use-birthday-validation.hook.test.ts:56-66,210-226` | 히라가나 OK / 가타카나 NG |
| `components/contents/recruitment-flow/interview-setup/enter-name/hooks/use-enter-name-form.hook.test.ts:64,128-135` | 가타카나 값으로 성공, 공백 없으면 `canProceed=false` |
| `libs/entry-movie/validate-additional-info.test.ts:23-43` | `name_kana`의 가나 검증(실제 운용에서는 도달하지 않는 경로) |
| `components/contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.test.ts:204` | name-pair의 분할/결합만. 가나 형식 테스트는 없다 |

### 12. 한자가 `name_kana`에 들어갈 수 있는가(D-3 확인)

**현행 코드에서는 들어가지 않는다.** 성명 입력 폼 7종은 모두 문자 종류 검증을 거치며,
`checkAllInputs`가 false면 버튼이 `disabled`인 채로 submit할 수 없다.

| 폼 | 검증 | submit 가드 |
|---|---|---|
| `features/enter-name-form/enter-name-form.tsx` | `:104` | `:211` `disabled={!isFormValid \|\| ...}` |
| `features/enter-name-only-form/enter-name-only-form.tsx` | `:49` | `:120` |
| `features/enter-name-with-applicant-id-form/enter-name-with-applicant-id-form.tsx` | `:82` | `:185` |
| `features/enter-name-with-birthday-form/enter-name-with-birthday-form.tsx` | `:88` | `:194` |
| `features/service1/name-form/name-form.tsx` | `:93` | `:220` |
| `features/enter-name-loginless-form/` | `hooks/use-enter-name-loginless-form.hook.ts:43` | `enter-name-loginless-form.tsx:49` |
| `contents/recruitment-flow/interview-setup/enter-name/` | `hooks/use-enter-name-form.hook.ts:135` | 같은 파일 `:127`의 `canProceed` |

`nameKana`에 `nameKanji` 쪽 값을 대입하는 곳도 없다(`nameKana:\s*(usernameKanji|nameKanji|kanji)`를
`src/` `prisma/` `scripts/`에서 grep해 0건).

**다만 예외가 3가지 있다.**

1. **문자 종류 검증이 없었던 기간이 있다(`users.name_kana`)**
   가나 입력란이 추가된 것은 `9887caca3`(2024-11-12, placeholder `おなまえ（読み仮名）`만 있고 검증 없음).
   최초의 `use-name-validation.hook.ts`는 `52393b381`(2024-12-04 15:36)이며,
   이때 검증한 것은 **32자라는 길이뿐**(문자 종류 판정은 없음).
   문자 종류 정규식 `/^([ぁ-んー]|[a-zA-Z]|\s)+$/`가 들어간 것은 `18d0d684d`(2024-12-04 15:50).
   → **2024-11-12 ~ 2024-12-04에 저장된 행에는 한자가 들어 있을 수 있다.**
   이후의 폼은 생성 커밋 시점부터 정규식을 갖고 있으므로
   (`922919282` 2025-06-08 / `b02fda348` 2025-11-10 / `7e7737f79` 2026-02-14), 다른 틈은 없다.

2. **서버 쪽에 검증이 없다**(§2). `POST /api/users/[userId]`를 직접 호출하면 지금도 한자가 들어간다.

3. **개인정보 스텝은 지금도 문자 종류 검증이 전혀 없다**(§5).
   `user_entry_movie_additional_answers` 쪽의 `name_kana`는 FE / BE 모두 name-pair로 검증을 건너뛰므로,
   **한자가 아무렇지 않게 들어갈 수 있다**. `users.name_kana`와는 전제가 다르다.

### 13. 개인정보 스텝은 기존 답변을 프리필한다

저장된 답변은 화면을 다시 열면 초기값으로 돌아온다. `name_kana` 검증을 유효화한다면,
프리필 쪽의 정규화가 동시에 필요하다(저장된 히라가나에서 막히기 때문).

- `contents/recruitment-flow/personal-info/personal-info-content.tsx:32` … `getPersonalInfoForm(userId, jobId)`로
  「마스터 × 모집 설정 × 기존 답변」을 섹션 배열로 가져온다
- `libs/entry-movie-additional-answer.server.ts:227-245` … 기존 답변의 `textValue`를 그대로 값으로 반환한다
- `contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.ts:230-231` … name-pair는
  `splitName`(같은 파일 `:219-222`, 첫 반각 공백에서 성/이름으로 분할)을 거쳐 2개 입력으로 복원한다
- 같은 파일 `:845` … `initialAnswers`가 그대로 `useState`의 초기값이 된다

해당 스텝은 SP뿐이며 PC판은 없다(`personal-info-content.tsx:17`의 주석).
`entry-movie`의 `use-work-info-form.hook.ts`는 `name_kana`를 다루지 않는다(대상 외).

## 미확인 사항

- **운영의 혼재 건수**. 아래를 AlloyDB(운영 / dev)에서 실행해 파악한다.
  실행 절차는 `.claude/skills/company-settings-ops/`, 기록 위치는 `docs/operations/db-ops/`.

  ```sql
  -- users.name_kana의 표기 내역
  select
    count(*) filter (where name_kana = '')                                     as empty,
    count(*) filter (where name_kana ~ '[ぁ-ゖ]')                               as has_hiragana,
    count(*) filter (where name_kana ~ '[ｦ-ﾟ]')                                as has_halfwidth_kana,
    count(*) filter (where name_kana ~ '[一-龥]')                               as has_kanji,
    count(*) filter (where name_kana ~ '　')                                    as has_fullwidth_space,
    count(*) filter (where name_kana <> '' and name_kana !~ '[ぁ-ゖｦ-ﾟ一-龥　]') as already_clean,
    count(*)                                                                   as total
  from users
  where deleted = false;

  -- 개인정보 스텝 쪽(master code = 'name_kana'). 이쪽은 지금도 검증이 없다(§12)
  select
    count(*) filter (where a.text_value ~ '[ぁ-ゖ]')  as has_hiragana,
    count(*) filter (where a.text_value ~ '[一-龥]')  as has_kanji,
    count(*) filter (where a.text_value ~ '[ｦ-ﾟ]')   as has_halfwidth_kana,
    count(*)                                         as total
  from user_entry_movie_additional_answers a
  join user_additional_info_masters m on m.id = a.user_additional_info_master_id
  where m.code = 'name_kana' and a.deleted = false;
  ```

- **ai-backend / dbt 쪽에 가나 표기에 의존하는 처리가 있는가**. `analyzer.py`의 치환 외에는 미확인.
- **기업용 리포트의 「성명_가나」 열에 표기 통일 요구가 있는가**(영업·CS 확인 사항).

## 참조

- `prisma/schema.prisma:15,307-309,554-579,1463-1488`
- `src/utils/format.ts:34-37`
- `src/libs/{auth-options.server.ts,get-interview-session.ts,redis.ts,redis-wrapper.ts,entry-movie-additional-answer.server.ts}`
- `src/hooks/{use-redis.ts,use-interview-session.ts}`
- `src/components/features/{enter-name-form,enter-name-only-form,enter-name-loginless-form,enter-name-with-applicant-id-form,enter-name-with-birthday-form,service1/name-form}/`
- `src/components/contents/recruitment-flow/{interview-setup/enter-name,personal-info/mobile}/`
- `dbt/models/base/base_users.sql`, `dbt/models/mart/wt_report_for_company.sql:196`
- `app1-ai-backend/app/services/feedback_report/analyzer.py:132-147,223-229`
- `app1/services/web/src/{libs/users.server.ts,utils/additional-info-answer.ts}`
- PR #4836 / issue #1742(company2 AP의 가타카나화)
- 검증 도입 이력: `9887caca3`(2024-11-12) → `52393b381`(2024-12-04 15:36, 길이만) → `18d0d684d`(2024-12-04 15:50, 문자 종류)
