# chat(근무 조건 확인) 검증 + 통합 조회 리팩터링 작업 기록

작성일: 2026-07-02
최종 갱신: 2026-07-02
상태: 완료(PR 생성 완료. 다음: 이 브랜치에서 탈락 선택지 플래그 대응 브랜치를 파생)

## 개요

recruitment-flow의 각 페이지에 검증을 정비해 가는 작업의 첫 번째(chat).
예상 PR 구성: **chat의 검증 + 리팩터링으로 1 PR / form 대응으로 1 PR**.

chat의 검증 갭 분석 결과, 필수(전 문항 답변)와 서버 검증은 이미 담보되어 있고,
실제 구멍은 「저장 실패가 사용자에게 보이지 않음」, 「저장 중 연타 방지가 없음」 2가지뿐이다.
아울러 설문과 기존 답변을 FE hook에서 대조하던 구조를, personal-info(`getPersonalInfoForm`)와 같은
「서버 쪽에서 대조해 한 번에 반환하는」 통합 조회로 리팩터링했다.

- 브랜치: `feature/company2-ap-chat-validation`(origin/main에서 생성)
- 관련: personal-info의 통합 조회 `getPersonalInfoForm`(entry-movie-additional-answer.server.ts)이 설계의 본보기

## 설계 판단(의사 결정 기록)

1. **통합 조회는 채팅 전용 함수가 아니라 기존 목록 함수의 옵션 확장(사용자 지정 형태)**
   - 답변 테이블 `UserEntryMovieAnswer`는 chat/form 공유이므로, FE 쪽은 「이 스텝의 설문에 속하는 답변만 걸러낸다」는
     암묵의 불변 조건을 지고 있었다(거르는 것을 잊으면 answeredCount가 부풀려짐). 서버 쪽에서 설문에 답변을 동봉해 해소.
   - 형태: **`getEntryMovieQuestions(jobId, { flowStepType, answersForUserId })`**.
     answersForUserId를 지정하면 `listUserEntryMovieAnswers`를 조회해 각 설문의 `answer: EntryMovieAnswer | null`에 동봉
     (per-question 내장이라 대조 실수가 구조적으로 일어나지 않음). form의 다음 PR도 같은 옵션을 쓰기만 하면 된다.
   - 옵션은 `includeAnswer: boolean` + `userId` 2개가 아니라 `answersForUserId: string` 1개로 접었다
     (「includeAnswer=true인데 userId 없음」이라는 잘못된 상태를 타입으로 만들 수 없게 하기 위해).
   - 동봉하는 답변은 최소 형태가 아니라 전체 `EntryMovieAnswer`(serializeAnswer 경유·동영상은 mediaPlayUrl 포함).
     form PR의 텍스트/동영상 prefill에서 그대로 재사용할 수 있다.
   - ※경위: 일단 chat 전용 `getWorkConditionForm`을 신설했지만, 사용자가 상정한 것은 기존 list의 옵션 확장이었기에
     철회하고 다시 만들었다.
   - **답변은 끝에서 끝까지 「설문에 동봉」해 나른다**(사용자 지적: 서버에서 합쳤는데 FE에서 다시 나누는 것은 무의미).
     `WorkConditionQuestion.initialChoiceId?: string`을 추가해 page의 `toWorkConditionQuestion`이
     `answer.selectedChoiceIds[0]`을 옮겨 싣고, component의 props는 `questions` 하나.
     hook이 `buildInitialAnswers(questions)`(per-question의 단순 전개)로 answers state의 초깃값을 만든다.

2. **useMutation(TanStack Query)을 코드베이스에서 처음 채택**
   - `@tanstack/react-query`는 도입·Provider 설정까지 되어 있었지만 `useQuery`/`useMutation`의 실제 사용은 0이었다.
   - 이 검증 PR에서 저장의 pending / error 관리가 필요해졌으므로, 여기서 처음 채택해 규약으로 삼는다
     (form PR도 답습 예정).
   - 읽기 쪽은 SSR(server 함수 직접 호출)이라 useQuery가 나설 일은 없음.

3. **버튼 표시는 원래의 「isComplete일 때만 출현」을 유지(미답변 오류는 두지 않음)**
   - 일단 「상시 표시 + 누를 때 미답변 오류」를 구현했지만, 사용자 확인 결과 **원래 동작으로 되돌렸다**.
   - 이유: chat은 progressive reveal이 답변을 강제하는 구조라, 미답변 상태로 버튼을 누르는 것이 구조적으로
     불가능하다(버튼 자체가 전 문항 답변 전까지 나오지 않음). 누를 때의 미답변 오류는 personal-info 같은
     자유롭게 건너뛸 수 있는 폼에서만 의미가 있다.
   - 원래 구현에 「입력값이 이상한 경우의 오류 표시」는 없음(카드 선택뿐이라 잘못된 값을 만들 수 없기 때문).
     유일한 구멍이었던 「저장 실패가 화면에 나오지 않음(console.error만)」만 이번에 해소.
   - 버튼은 비활성화하지 않는다. 저장 중 다중 PUT은 hook 안의 가드로 막는다.
   - 연타 가드는 `saveMutation.isPending`(렌더 시점의 값 = 리렌더 전의 연타를 빠져나감)이 아니라
     **동기적으로 서는 `useRef`**로 판정한다.

4. **`mapEntryMovieQuestionToWorkCondition` 삭제**
   - chat page 1곳에서만 쓰였으므로 server lib에서 제거(사용자 지적).
   - 경위: 일단 page.tsx 로컬 함수화 → 통합 조회 구현에서 `getWorkConditionForm` 안으로 흡수.

5. **page.tsx의 조회 순서를 company → job → questions로 수정**(형제 페이지와 통일·사용자 지적)

## TODO 관리

### Phase 1: chat(이 PR)
- [x] `getEntryMovieQuestions`에 `answersForUserId` 옵션 추가(각 설문에 `answer` 동봉)
- [x] 답변 필터링을 DB 쿼리 단계로 앞당김(`listUserEntryMovieAnswers`에 `entryMovieQuestionIds` 옵션.
      무관한 답변의 serialize·동영상 서명 URL 생성을 방지. 기존 호출부는 옵션 미지정이라 영향 없음)
- [x] `EntryMovieQuestion` 타입에 `answer?: EntryMovieAnswer | null` 추가(types/entry-movie/question.ts)
- [x] page.tsx를 통합 조회 하나로(조회 순서도 company → job → questions로. 표시 형태로의 매핑은 로컬)
- [x] `WorkConditionQuestion.initialChoiceId` 추가 → 답변을 설문에 동봉한 채 FE로(props는 questions 하나)
- [x] hook: `buildInitialAnswers` 제거·useMutation 도입·`hasSaveError`/`isSaving` 추가·ref 연타 가드
- [x] tsx: 버튼 표시는 원래의 isComplete 조건을 유지·저장 실패 시에만 버튼 바로 위에 오류 표시(`SAVE_FAILED_MESSAGE`)
- [x] stories: `existingAnswers: []` → `initialAnswers: {}`(Storybook은 preview.tsx가 QueryClientProvider를 이미 공급)
- [x] hook 테스트 갱신(QueryClientProvider wrapper·저장 오류/연타 가드 3케이스 추가, 14 passed)
- [x] 품질 게이트: tsc 0 / eslint 0 / prettier 완료 / vitest 14 passed
- [ ] 커밋·PR 생성(사용자의 명시적 요청 대기)

### Phase 2: form(다음 PR·미착수)
- [ ] form(entry-movie)도 같은 형태의 통합 조회로 리팩터링(`use-work-info-form.hook.ts`의 `buildInitialAnswers` 제거)
- [ ] form의 저장도 useMutation화 + 오류 표시
- [ ] form 고유의 검증 정비

## 구현 상세

### 변경 파일 목록
- `src/libs/entry-movie-question.server.ts` — `getEntryMovieQuestions`에 `answersForUserId` 옵션 추가
  (listUserEntryMovieAnswers를 조회해 questionId로 Map화 → 각 설문의 `answer`에 동봉).
  `mapEntryMovieQuestionToWorkCondition`은 삭제(page.tsx 로컬로)
- `src/types/entry-movie/question.ts` — `EntryMovieQuestion.answer?: EntryMovieAnswer | null` 추가
- `src/app/(entry)/chat-interview/page.tsx` — 통합 조회 일원화·조회 순서 수정.
  `toWorkConditionQuestion`(initialChoiceId로 옮겨 싣기 포함. 단일 선택이므로 selectedChoiceIds[0] 채택)을 로컬 정의
- `src/types/recruitment-flow.ts` — `WorkConditionQuestion.initialChoiceId?: string` 추가
- `.../chat-interview/mobile/chat-interview-mobile.tsx` — props를 `initialAnswers`로·저장 실패 시에만 오류 표시
  (버튼 표시 조건은 기존대로 isComplete)
- `.../chat-interview/mobile/hooks/use-work-condition-confirm.hook.ts` — useMutation·hasSaveError·ref 연타 가드·대조 제거
- `.../chat-interview/mobile/hooks/use-work-condition-confirm.hook.test.ts` — wrapper화 + 케이스 추가(14건)
- `.../chat-interview/mobile/chat-interview-mobile.stories.tsx` — props 추종

### 오류 메시지(잠정 문구·디자인 조정 중)
- save_failed: 「답변 저장에 실패했습니다. 통신 환경을 확인하신 후 다시 시도해 주세요.」
  (미답변 오류는 chat에서는 구조적으로 발생하지 않으므로 두지 않음)

## 테스트·확인 사항

### 테스트 명령
```bash
npx vitest run src/components/contents/recruitment-flow/chat-interview/mobile/hooks/use-work-condition-confirm.hook.test.ts
# 14 passed
npx tsc --noEmit   # 0 error
npx eslint <변경 파일>   # 0 error(react/display-name은 선례인 TestWrapper 명명 함수 패턴으로 회피)
```

### 개발 환경에서의 확인(미실시)
- [ ] /chat-interview/에서 기존대로 전 문항 답변 시에만 버튼 출현
- [ ] 전 문항 답변 → 저장 → 다음 스테이지 이동 / 저장 실패 시 버튼 바로 위에 오류 메시지
- [ ] 새로고침/브라우저 뒤로 가기에서 prefill 유지(통합 조회 후에도 기존과 동일)

## 학습 사항
- `.storybook/preview.tsx`는 전역으로 QueryClientProvider를 공급하고 있다(story별 대응 불필요)
- react/display-name은 renderHook wrapper를 명명 함수(TestWrapper)로 만들어 회피한다
  (선례: use-get-interview-limit.hook.test.ts)
- useMutation의 상태(isError/isPending) 반영은 비동기(notifyManager 경유). 테스트는 `waitFor`로 기다린다.
  또 hook 안에서 mutation 상태를 판정에 쓰면 1렌더 오래된 값을 보므로, 동기 가드에는 useRef를 쓴다
