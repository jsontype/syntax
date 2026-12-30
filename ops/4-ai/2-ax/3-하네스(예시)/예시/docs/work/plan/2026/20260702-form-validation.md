# form(근무 정보 입력) 검증 + 통합 조회 리팩터링 작업 기록

작성일: 2026-07-02
최종 갱신: 2026-07-03
상태: 구현 중

## 개요

recruitment-flow 검증 정비의 두 번째 작업(form). chat(PR #4666~#4670)과 같은 방향으로
통합 조회(answersForUserId)·useMutation 저장·저장 실패 표시·연타 방지를 form에 적용하고,
form 고유의 "자유 입력"에 대한 형식 검증(FE 즉시 표시 + 서버 enforcement)을 추가한다.
아울러 날짜·기간의 저장 형식을 통일한다.

- PR 구성(2026-07-03 사용자 결정: **페이지 축**으로 분할. chat 스택 #4666/#4669/#4670은 main에 머지 완료되어 main을 시작점으로 한다):
  - PR-A【chat】#4685: `feature/company2-ap-question-group-refactor`
    그룹 강제 + 설문 조회의 섹션화 + chat 섹션 배선. **form은 건드리지 않는다**
    (getEntryMovieFormSections는 남겨 두고 form은 기존대로 동작) base: main
  - PR-B【form】#4686: `feature/company2-ap-form-validation`
    form을 통합 조회로 전환(getEntryMovieFormSections는 여기서 삭제) + 내장 프리필 +
    검증 + useMutation + maxAnswerLength + form의 형식 통일(time_range 구분자 `-`) base: PR-A
  - **personal-info의 형식 통일(날짜/기간)은 이 스택에 포함하지 않는다**(페이지 축이므로 personal-info PR에서 따로 대응.
    공유 규칙은 추가만 하므로 personal-info는 main 그대로 동작한다 = 깨지지 않는다)

## 사용자 결정 사항

1. **버튼은 현행 유지(비활성 방식)**. 형식 오류는 "입력값이 있고 올바르지 않을 때" 해당 필드에 즉시 빨간 글씨로 표시.
   `canProceed`에 "형식 오류 없음"을 추가(필수 미충족은 버튼 비활성이 담보하므로 필수 오류는 표시하지 않는다)
2. **글자 수 상한은 DB의 `maxAnswerLength`를 seed로 설정**(수치 계열=5 / 단문=100 / 문의 사항 등=500 / 기타 자유 기술이 있는 설문=100).
   FE는 maxLength 속성 + 초과 메시지, 서버에도 enforcement 추가
3. **업무 규칙은 넣지 않는다**(date의 과거 날짜 검사 없음 = DB에 판정 근거도 둘 수 없으므로 완전히 통과시킴·수치 범위 검사 없음)
4. **날짜·기간의 저장 형식을 이번 PR에서 통일**: 날짜=`YYYY/MM/DD`(슬래시·App0 준거·공유 검증기의
   DATE_PATTERN과도 일치), 범위 구분자=`-`(하이픈). personal-info 쪽(현재 `YYYY-MM-DD`·`〜`)을 변경.
   읽을 때는 구 형식(하이픈 날짜·〜 구분)도 허용해 기존 데이터를 깨지 않는다
5. chat의 실격 시 저장 문제는 대응하지 않는다(현행 그대로)

## 추가 결정(2026-07-03): 설문 조회 일원화와 그룹 강제

- **`getEntryMovieQuestions`를 chat/form 공통의 유일한 입구로 통일**(`getEntryMovieFormSections` 폐지).
  반환값은 항상 섹션 배열(`EntryMovieFormSection[]`). chat page는 `flatMap`으로 평탄하게 벗겨 낸다.
  범용 GET 라우트도 route 쪽에서 flatten해 응답 계약(평탄 배열)을 유지.
- **그룹은 데이터 수준에서 강제**(chat도 앞으로 그룹이 여러 개일 수 있다는 사용자 판단).
  company2AP의 chat은 「근무 조건」 1개 그룹 아래에 seed로 배치(JSON에 `chat.name` 추가·loader가 그룹 생성).
- **조사 결과**: web(관리 화면)의 저장 처리는 `entryMovieQuestionGroupId`를 전혀 설정하지 않는다
  (그룹을 만드는 것은 app1-frontend의 seed뿐). 따라서:
  - schema의 NOT NULL화는 불가(관리 화면을 통한 설문 생성이 깨진다). 강제는 seed/읽기 설계로 운용
  - 통합 메서드는 **그룹에 속하지 않은 설문을 "암묵 섹션"(uid/name 없음·맨 앞)으로 모아**,
    관리 화면에서 만든 평탄한 설문이 지원자 화면에서 사라지지 않는 구조로 했다
    (구 getEntryMovieFormSections는 그룹을 시작점으로 하는 쿼리라서, 관리 화면에서 만든 form 설문이 표시되지 않는 잠재 버그가 있었다)
  - **TODO(app1 쪽의 향후 issue)**: web의 저장 처리·관리 UI에 그룹(섹션) 관리를 구현해,
    모든 설문이 그룹 아래에 있도록 관리 화면 경유에서도 보장한다

## 구현 계획

### 1. 저장 형식의 공유 로직(3개 레이어에 분할 배치. 사용자 지시로 분류)
- **types**(`types/entry-movie/answer.ts`에 추가): 사양 정의 = 상수만
  `RANGE_SEPARATOR = '-'` / `YEAR_PATTERN` / `DATE_YMD_PATTERN`
- **utils**(`utils/date.ts`에 추가): 도메인에 의존하지 않는 범용 함수
  `isValidCalendarDate`(실존 날짜) / `timeToMinutes`(HH:MM→분. TIME_PATTERN은 내부 상수)
- **libs**(기존 `src/libs/entry-movie/validate-additional-info.ts`에 통합. FE/BE 공유 레이어·server-only 없음):
  저장 사양을 아는 비즈니스 로직 = `joinDateYmd` / `splitDateYmd`(`/`·`-` 모두 허용) /
  `joinYearMonth` / `joinRange` / `splitRange`(`-`·`〜`·`~` 허용)
  ※한 번 answer-format.ts를 신규 작성했으나 "신규 파일을 만들지 말고 기존 파일에 통합"이라는 사용자 지시로 삭제·통합했다.
  　`.server`로의 통합은 불가(server-only 가드가 있고, 클라이언트 hook 2개가 import하기 때문)
  ※미사용이던 `splitYearMonth`(util 버전)는 삭제(personal-info는 부분 입력에 대응하는 자체 구현을 사용)

### 2. seed（maxAnswerLength）
- `FlowQuestionJson`에 `maxAnswerLength?: number`, loader(recruitment-flow-data.ts)에서 반영
- recruitment-flow.json: 수치 계열 4문항(약 _분·월 _만 엔 정도·월 _만 엔·_만 엔)=5 /
  단문 text 6문항(역명·시간대·실습 예정·근무 불가 사유·지원 점포명·지원 빈도)=100 /
  문의 사항 등=500 / radio-with-other 3문항(q7 통근 수단·q30 토·일·공휴일·q31 골든위크)=100

### 3. 서버
- `getEntryMovieFormSections(jobId, { answersForUserId })`: chat과 같은 형태(scoped listUserEntryMovieAnswers →
  각 설문의 answer에 함께 담는다)
- `validateAnswerAgainstQuestion`:
  - `maxAnswerLength` enforcement(textContent 길이. findQuestionInJob의 select에 추가)
  - DATE: `YYYY/MM/DD`(strict·실존 날짜)
  - TIME_RANGE: `HH:MM-HH:MM`（strict）+ start < end

### 4. form FE
- page: 통합 조회로 일원화(existingAnswers prop 제거)
- hook: 내장 답변에서 프리필(대조 로직 제거) / useMutation·hasSaveError·ref 연타 방지 /
  `validateFieldFormat`(number 반각 숫자·date 연도 4자리+실존 날짜·time-range start<end·maxLength 초과·
  기타 자유 기술의 상한) / `errors: Record<fieldId, string>`(입력된 항목만·즉시) /
  `canProceed = isComplete && 형식 오류 없음` / time_range 저장을 `-` 구분으로·읽기는 둘 다 허용
- widgets: FormField.maxLength / FieldFrame에 error 표시(note 위치·supportError) / 입력에 isError /
  number·date 연도에 inputMode="numeric" + maxLength 속성
- tsx: errors 전달·저장 실패 메시지(버튼 바로 위)·버튼은 isDisabled={!canProceed} 그대로

### 5. personal-info(날짜 통일)
- joinDate → `YYYY/MM/DD` / joinPeriod → `YYYY/MM-YYYY/MM`(util 사용)
- splitDate / splitPeriod는 구 형식(`-` 날짜·`〜` 구분)도 허용(util 사용)
- 테스트 기대값 갱신

### 6. 테스트
- form hook: Provider wrapper화 / 내장 답변으로 프리필 / 각종 형식 검증 /
  구분자 변경(저장 `-`·읽기 `〜` 호환) / 저장 실패·연타 방지
- personal-info hook: 저장 형식 기대값 변경 + 구 형식 읽기 호환

## TODO 관리

- [x] 저장 형식의 공유 로직을 types / utils / libs(기존 validate-additional-info.ts에 통합)에 분할 배치
- [x] seed(maxAnswerLength 14개 설문. 수치 계열 5 / 단문·기타 100 / 문의 사항 등 500)
- [x] 서버(getEntryMovieFormSections answersForUserId / maxAnswerLength enforcement /
      DATE=YYYY/MM/DD 실존 날짜 / TIME_RANGE=HH:MM-HH:MM start<end)
- [x] form hook(내장 프리필·useMutation·ref 연타 방지·validateFieldFormat·errors·canProceed)
- [x] widgets(FieldFrame error 표시 / isError / inputMode="numeric" / maxLength 속성)
- [x] tsx(errors 전달·저장 실패 메시지. 버튼은 비활성 방식 그대로) / page(통합 조회로 일원화)
- [x] personal-info 날짜 통일(joinDate=YYYY/MM/DD·joinPeriod=YYYY/MM-YYYY/MM·구 형식 읽기 호환)
- [x] 테스트 갱신·추가(form 35건·personal-info 26건. 형식 검증 8건·저장 오류 3건·하위 호환 2건 등)
- [x] 품질 게이트: type-check 0 / lint 0 / format 완료 / vitest **1376 passed**
- [x] 로컬 seed 반영(maxAnswerLength 14건을 DB에서 확인)
- [x] 설문 조회 일원화(getEntryMovieQuestions가 섹션 배열을 반환하는 유일한 입구. getEntryMovieFormSections 삭제.
      chat page는 flatMap·GET 라우트는 route 쪽 flatten·답변 동봉 로직은 한 곳으로)
- [x] chat을 「근무 조건」 그룹 아래에 seed(그룹 강제. DB 확인 완료·미소속 설문 0건)
- [x] chat FE도 섹션 구조를 유지한 채 전달(`WorkConditionSection` 타입·page → component → hook까지
      sections로 배선. 평탄 전개는 hook 내부 한 곳에 가둔다 = 현재 UI에 섹션 표시 디자인이 없기 때문.
      그룹이 여러 개가 되면 UI 디자인과 함께 hook을 확장한다. 여러 섹션 진행 테스트 추가)
- [x] 범용 GET 라우트도 섹션 배열을 그대로 반환하는 형태로(`{ sections: data }`. 구 평탄 계약은 사용처가 없어 폐지)
- [x] 게이트 재확인: type-check 0 / lint 0 / format 완료 / vitest 1376 passed
- [ ] 로컬 동작 확인(사용자 실시)
- [ ] 커밋·PR(사용자의 명시적 요청 대기)

## 추가(2026-07-03): personal-info PR(페이지 축 스택 3단째)

브랜치: `feature/company2-ap-personal-info-validation`(base: `feature/company2-ap-form-validation` = PR #4686).
방침은 "기본적으로 form에 맞춘다"(사용자 결정).

### 사용자 결정 사항
- 실존 날짜 검사(2/31)·기간 start < end 검사를 FE에 추가(form과 같은 수준)
- 서버 enforcement(DATE / YEAR_MONTH_RANGE의 strict 검증)도 추가
- 재직 기간이 같은 달(2020/04~2020/04)인 경우도 **NG**(form의 시각 범위와 맞춘다. 예외 규칙을 늘리면 파탄 나기 때문)

### 구현 내용
- **날짜·기간의 저장 형식 통일**: joinDate=`YYYY/MM/DD`·joinPeriod=`YYYY/MM-YYYY/MM`
  (#4686의 공유 헬퍼 joinDateYmd/joinYearMonth/joinRange/splitRange를 재사용).
  읽기(split 계열)는 구 형식(`YYYY-MM-DD`·`〜`/`~` 구분)도 허용해 기존 데이터를 깨지 않는다
- **FE 검증 추가**: date=연도 4자리+실존 날짜(일 셀렉트가 1~31 고정이라 2/31이 통과됐다) /
  year-month-range=연도 4자리+시작<종료(누적 개월 수 비교)
- **저장을 chat/form과 같은 형태로**: useMutation·isSavingRef 연타 방지·hasSaveError를 버튼 바로 위에 표시
  (기존에는 console.error뿐이라 화면이 무반응이고 연타하면 PUT이 중복 발생). 버튼은 "항상 누를 수 있음·누를 때 오류 표시" 방식을 유지
- **서버 enforcement**: `validateAdditionalInfoValueByInputType`에 DATE(DATE_YMD_PATTERN+실존 날짜) /
  YEAR_MONTH_RANGE(`YYYY/MM-YYYY/MM` strict+시작<종료)를 추가. 구 형식 데이터는 FE가 다시 저장할 때 통일 형식으로
  고쳐 보내므로 strict여도 기존 사용자는 깨지지 않는다(의도적으로 건너뛰었던 이유 = 구 형식의 번잡함이 형식 통일로 사라졌다)
- **소폭 수정**: personal-info-mobile.tsx의 오래된 「저장(PUT)은 대상 외」 주석 삭제

### 변경 파일(신규 파일 없음)
- `src/components/contents/recruitment-flow/personal-info/mobile/hooks/use-personal-info-form.hook.ts`(+테스트)
- `src/components/contents/recruitment-flow/personal-info/mobile/personal-info-mobile.tsx`
- `src/libs/entry-movie/validate-additional-info.ts`(+테스트)

### 품질 게이트
- type-check 0 / lint 0 / format 완료 / vitest **1391 passed**(personal-info hook 32건·validate-additional-info 29건)

### 추가 대응(같은 날·사용자 지적)
- **GET 출력의 섹션 통일**: `getPersonalInfoForm`이 `PersonalInfoFormSection[]`(섹션 배열)을
  그대로 반환하는 형태로(`PersonalInfoFormOutput`/`PersonalInfoGroup` 폐지). page → tsx(props `sections`) →
  hook까지 entry-movie와 같은 배선으로. "DB=그룹 / 조회·표시=섹션"이라는 바꿔 읽기를 두 페이지에서 통일.
  PUT 쪽(`groupMasterId`·`groups`)은 DB 용어이므로 그대로 둠
- **404 가드**: page에서 `sections.length === 0`이면 `notFound()`(플로에 단계가 있는데 모집 설정이 0건인 것은
  데이터 부정합. 빈 폼으로 그냥 통과하는 것을 막는다). "미설정"과 "전 항목 비활성화"는 데이터상 구별할 수 없으므로
  함수는 빈 배열을 반환하고, 404 판단은 page의 책임으로 했다
- **entry-movie 쪽의 같은 가드는 미대응**(`sections.length === 0` 검사. form 페이지 변경이 되므로
  페이지 축 원칙에 따라 #4686에서 대응할지 별도 PR에서 대응할지 사용자 판단 필요)

### 추가(2026-07-03·두 번째): 버튼 동작을 form 방식으로 통일(사용자 결정)
- personal-info의 검증 표시가 form과 어긋나 있었다(경위: personal-info가 먼저 별도 PR에서
  "항상 누를 수 있음·누를 때 한꺼번에 오류 표시"로 만들어졌고, 나중의 form이 "비활성 + 형식만 즉시"로 확립)
- form 방식으로 통일: **필수 미입력은 오류를 표시하지 않고 버튼 비활성(canProceed)이 담보** /
  **형식·업무 규칙(18세·고등학교 중퇴)은 입력된 값에 대해 필드에 즉시 빨간 글씨**.
  `hasAttemptedProceed`(누른 뒤 게이트)와 「필수 항목입니다」 표시는 삭제
- 3개 페이지 정리: chat=모든 문항에 답할 때까지 버튼 미표시 / form·personal-info=비활성 방식+형식 즉시(통일 완료)

### 남은 작업(별도 PR·#4691 이후)
- **form seed의 required가 불일치하는 2문항 수정**(실제 질문 내용이 옳음)
  - 「요일이나 월에 따라 출근할 수 있는 시간대가 달라지는…」: true → false
  - 「희망하는 휴일 요일이 있으면…」: false → true
  - #4691이 리뷰 중이므로 섞지 않고 별도 PR에서 대응(수정 후 `npx prisma db seed` 투입)

## 범위 외(기록)
- branching으로 비표시가 된 설문의 과거 답변이 DB에 남는 문제
- 과거 날짜 등 업무 규칙 검사(DB에 판정 근거 없음)
- chat 실격 시 답변이 저장되지 않는 문제(사용자 판단으로 현행 유지)
