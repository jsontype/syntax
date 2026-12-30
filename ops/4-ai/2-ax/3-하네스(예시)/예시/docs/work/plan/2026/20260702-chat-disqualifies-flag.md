# chat 탈락 선택지 플래그(disqualifies) 추가 작업 기록

작성일: 2026-07-02
최종 갱신: 2026-07-02
상태: 구현 완료(커밋 전)

## 개요

chat(근무 조건 확인)의 탈락 분기는 FE에 구현되어 있었지만, 「어느 선택지가 탈락인지」를 DB가 갖고 있지 않아
휴면 상태였다(설문의 DB화 커밋 `2697988a7`에서 원래 하드코딩이던 `WORK_CONDITION_QUESTIONS`의
`disqualifies: true` 정보만 누락된 경위를 git 이력으로 확인 완료).
`EntryMovieQuestionChoice`에 탈락 선택지 플래그 `disqualifies`를 추가해 탈락 플로를 실데이터로 활성화한다.

- PR 구성(사용자 지정으로 schema/seed와 api/web으로 분할. #4666에서의 스택):
  - PR-A: `feature/company2-ap-chat-disqualify-schema`(schema / migration / seed / prisma README) base: `feature/company2-ap-chat-validation`
  - PR-B: `feature/company2-ap-chat-disqualify-web`(타입 / serialize / page map / fixture) base: PR-A
- 이전 단계의 작업 기록: [20260702-chat-interview-validation-refactor.md](docs/work/plan/2026/20260702-chat-interview-validation-refactor.md)

## ⚠️ 미결 논점: 탈락 시 답변이 저장되지 않음

저장(PUT)은 「다음으로」를 누를 때만 발동하는 설계이므로, **탈락 선택지를 고른 지원자는 버튼에 도달할 수 없어
답변이 전혀 저장되지 않는다**(탈락 기록이 DB에 남지 않음·새로고침하면 탈락 상태가 휘발).
대응안 A(탈락이 발생한 시점에 그때까지의 답변을 일괄 PUT)를 제시했지만 **사용자 판단 대기**.
대응할 경우에는 별도 대응(이 PR에는 포함하지 않음).

## 설계 판단(의사 결정 기록)

1. **컬럼명은 `disqualifies`(최종 결정)**
   - 명명은 `disqualifies` → `isFailChoice`(일시 채택) → **`disqualifies`로 회귀**라는 경위를 거쳤다.
   - 최종적으로 disqualifies를 고른 이유:
     1. 채용 시스템(ATS) 업계의 정착된 용어가 바로 **disqualifying question / disqualifying answer**(knockout)
     2. 동사형 boolean은 술어 스타일로 idiomatic(예: Shopify `requires_shipping`).
        `choice.disqualifies`는 「이 선택지는 탈락시키는가」라고 영문 그대로 읽힌다
     3. FE는 원래부터 disqualify 어휘(`isDisqualified` / `WORK_CONDITION_DISQUALIFIED_MESSAGE`)를 써서,
        선택지 쪽 `disqualifies`(능동) × 지원자 쪽 `isDisqualified`(수동)로 어휘 체계가 맞는다
   - 기각한 후보: `isFailChoice`(조어·fail과 disqualify 두 어휘가 섞임),
     `disqualifyFlag`(Flag 접미사는 장황·구식 스타일), `isDisqualifying`(긴 데 비해 이득이 작음)
   - 컬럼명은 단어 1개이므로 `@map` 불필요(`disqualifies`가 그대로 물리명)
2. **탈락 선택지 마스터(5곳)는 원래 하드코딩이 정본**
   - q2 「충족하지 않음」/ q3 「조건이 맞지 않습니다」/ q4 「근무할 수 없습니다」/ q5 「조건이 맞지 않습니다」/
     q6 「근무할 수 없습니다」(q1 시프트 선택은 탈락 없음). hook 테스트 fixture와도 일치.
3. **seed는 choices의 객체 형식을 이용**
   - `FlowChoiceJson`은 문자열 or 객체의 union(기존 설계). 탈락 선택지만
     `{ "content": "...", "disqualifies": true }`로 하고, loader가 `disqualifies ?? false`로 반영.

## TODO 관리

### Phase 1: 이 PR
- [x] schema 두 DB: `EntryMovieQuestionChoice.disqualifies Boolean @default(false)`
- [x] migration 두 DB 생성·로컬 적용(`20260702080059`(MySQL) / `20260702080109`(PostgreSQL), ADD COLUMN만)
  - ※일시 채택했던 is_fail_choice의 migration은 로컬 DB에서 컬럼·적용 기록까지 제거하고 다시 만들었음
- [x] `prisma/types.ts` FlowChoiceJson에 `disqualifies?: boolean`
- [x] seed loader(recruitment-flow-data.ts)에 `disqualifies: normalized.disqualifies ?? false`
- [x] seed JSON(recruitment-flow.json)의 탈락 선택지 5곳을 객체화
- [x] `types/entry-movie/question.ts` EntryMovieQuestionChoice에 `disqualifies: boolean`(필수)
- [x] serializeEntryMovieQuestion의 choices map에 `disqualifies`
- [x] `WorkConditionOption.disqualifies`를 DB에서 온 값으로 매핑(page의 `toWorkConditionQuestion`)
- [x] FE는 원래의 disqualify 어휘 그대로(isDisqualified / WORK_CONDITION_DISQUALIFIED_MESSAGE / isDisqualifyingAnswer)
- [x] form 쪽 fixture(stories / hook test의 choice 헬퍼)에 `disqualifies: false` 추가
- [x] 로컬 seed를 실행해 DB에서 탈락 선택지 5개를 확인
- [x] 품질 게이트: type-check 0 / lint 0 / format 완료 / vitest 1364 passed
- [ ] 로컬 동작 확인(탈락 선택지 선택 시 「안내 종료」)
- [ ] 커밋·PR 생성(사용자의 명시적 요청 대기)

### Phase 2: 다른 저장소·다른 PR
- [ ] web(app1 저장소)의 schema 미러에 `disqualifies`를 동기화(DB는 app1-frontend의 migration이 정본)

## 구현 상세

### 변경 파일 목록
- `prisma/schema.prisma` / `prisma/postgresql/schema.prisma` — 컬럼 추가
- `prisma/migrations/20260702080059_add_entry_movie_question_choice_disqualifies/`
- `prisma/postgresql/migrations/20260702080109_add_entry_movie_question_choice_disqualifies/`
- `prisma/types.ts` — FlowChoiceJson
- `prisma/seeds/development/recruitment-flow-data.ts` — loader 반영
- `prisma/seeds/development/data/recruitment-flow.json` — 탈락 선택지 5곳
- `src/types/entry-movie/question.ts` — EntryMovieQuestionChoice.disqualifies
- `src/libs/entry-movie-question.server.ts` — serialize에 disqualifies
- `src/types/recruitment-flow.ts` — WorkConditionOption.disqualifies의 JSDoc을 DB 유래로 갱신
- `src/app/(entry)/chat-interview/page.tsx` — map 1줄 + 「DB에 갖고 있지 않음」 주석 삭제
- `.../chat-interview/mobile/hooks/use-work-condition-confirm.hook.test.ts` — fixture(disqualifies: true)
- `.../chat-interview/mobile/components/work-condition-question/work-condition-question.stories.tsx`
- `.../entry-movie/mobile/entry-movie-mobile.stories.tsx` / `.../use-work-info-form.hook.test.ts` — fixture에 disqualifies: false

## 테스트·확인 사항

### 실행 완료
```bash
.claude/skills/prisma/migrate.sh add_entry_movie_question_choice_disqualifies --all  # 두 DB
npx prisma db seed   # 로컬 반영 → DB에서 q2~q6의 부정 선택지 5개에 disqualifies=true를 확인
npm run type-check / lint / format / npx vitest run  # 1364 passed
grep으로 isFailChoice / is_fail_choice / isFailed의 잔여 참조가 0임을 확인
```

### 개발 환경에서의 확인(미실시)
- [ ] /chat-interview/에서 탈락 선택지(예: q2 「충족하지 않음」) 선택 → 「안내 종료」 표시·이후 설문이 나오지 않음
- [ ] 비탈락 선택지로 다시 고르면 복귀한다

## 학습 사항
- EntryMovieQuestionChoice에 필수 필드를 더하면 form 쪽 fixture(stories / hook test의
  choice 헬퍼)도 따라 수정해야 함(각 1줄)
- 로컬에 적용한 migration을 다시 만들 때는 「컬럼 DROP + `_prisma_migrations` 기록 DELETE +
  migration 디렉터리 삭제 → migrate dev 재실행」으로 깨끗하게 할 수 있다(미 push가 전제)
