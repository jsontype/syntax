# 지원자 기본 정보 선택지의 복수 선택 대응(JSON화) 설계

작성일: 2026-07-01
최종 갱신: 2026-07-01
상태: 구현 완료(스코프 A) / 미커밋. FE 복수 선택 UI는 별도 PR

## 진척

- [x] 스키마 변경(MySQL / PostgreSQL 두 schema)
- [x] migration 작성(두 DB·backfill 포함)
- [x] 로컬 적용(두 DB `migrate reset --force`) + seed
- [x] 적용 검증(두 DB: `selected_choice_ids` 추가 / 구 컬럼·FK 삭제를 확인)
- [x] backfill 검증(두 DB: 임시 테이블에서 `5 → [5]` / 텍스트는 비대상임을 확인)
- [x] 서버 계층 코드(`entry-movie-additional-answer.server.ts`)를 배열 표현에 대응
  - `AnswerPlan.selectedChoiceIds: number[] | null`, 단일 선택은 `[id]`로 저장·clear는 `Prisma.DbNull`
  - read는 `firstChoiceId()`로 `[id] → id`로 접어 FE 계약 유지
- [x] ER 다이어그램 문서(`prisma/README.md`) 갱신
- [x] 품질 게이트: type-check 0 / eslint 0 / prettier 완료
- [x] 영향 페이지: recruitment-flow `/personal-info`(SP 전용)만(확정 완료)
- [ ] (별도 PR) FE 복수 선택 UI(`FieldKind`·선택지 컴포넌트·PUT `number[]`·view-model)
- 기존 테스트: 이 서버 lib의 테스트는 없음(신규 추가는 이번 스코프 밖)

## 개요

`UserEntryMovieAdditionalAnswer`(채용 플로 「4. 기본 정보 입력」/personal-info의 답변)의 선택지 저장을
단일 FK(`userAdditionalInfoChoiceMasterId Int?`)에서 선택지 id 배열의 JSON 컬럼으로 바꿔, 복수 선택(`MULTIPLE_SELECT`)을 저장할 수 있게 한다.

- 브랜치: `feature/personal-info-multiple-choice`(main 시작점)
- 동기: `PERSONAL_INFO_INPUT_TYPE.MULTIPLE_SELECT: 10`은 타입으로 이미 존재하지만(`src/types/entry-movie/additional-answer.ts:151`, 주석 「form 미사용」), 현재 컬럼 구조(Int 1건)로는 선택지를 1개만 저장할 수 있어 구현하려는 시점에 반드시 막힌다.

## 현재의 비대칭성(조사 결과)

| 테이블                         | 용도                 | 선택지 저장                                                        |
| -------------------------------- | -------------------- | ------------------------------------------------------------------- |
| `UserEntryMovieAnswer`           | chat/form 답변     | `selectedChoiceIds Json?` (선택지 id 배열. 단일/복수 모두 배열) |
| `UserEntryMovieAdditionalAnswer` | personal-info 답변 | `userAdditionalInfoChoiceMasterId Int?` (FK 1건만)             |

- `UserEntryMovieAdditionalAnswer`는 「마스터 항목 1개 = 1행(`@@unique(answerGroupId, masterId)`)」 + 「`textValue`와 선택지의 XOR」 구조.
- 선택지 저장만 1건 고정이라 복수 선택에 대응할 수 없다.

## 설계 판단

### 채택: A안 — `userAdditionalInfoChoiceMasterId Int?`를 `selectedChoiceIds Json?`로 대체

형제 테이블 `UserEntryMovieAnswer.selectedChoiceIds`와 같은 표현으로 맞춘다. 단일 선택은 요소 1개 배열 `[id]`, 복수 선택은 `[id1, id2, ...]`.

**채택 이유:**

1. 형제 테이블과 선택지 표현이 통일된다(두 답변 계열에서 「선택된 선택지」를 갖는 방식이 동일).
2. 「마스터 1개 = 1행 + text/choice의 XOR」 불변 조건을 유지할 수 있고, 주변 코드 변경이 국소에 그친다(`@@unique(answerGroupId, masterId)`도 그대로).
3. dbt/BigQuery는 `userAdditionalInfoChoiceMasterId`를 참조하지 않는다(`dbt/` `bigquery/`를 grep해 0건). FK 컬럼 삭제로 분석 쪽이 깨지는 일은 현시점에는 없다.
4. `MULTIPLE_SELECT: 10`이 이미 타입에 있으므로, 받아 줄 스토리지만 마련하면 구현의 전제가 갖춰진다.

**트레이드오프(솔직하게 명기):**

- DB 레벨의 FK 정합성(`uemaa_choice_fkey`)을 잃는다. 다만 쓰기 시점의 검증(`buildAnswerPlan`이 `master.choiceIds.has(value)`로 선택지 id의 타당성을 담보)은 남으므로 정합성은 애플리케이션 계층에서 보증된다. 이는 형제 테이블이 이미 취하고 있는 방침과 같다.

### 기각한 안

- **B안(FK 온존 + JSON 추가)**: 「선택지」를 나타내는 컬럼이 2개가 되어 XOR 분기가 늘어난다. 이 테이블의 text/choice XOR에 세 번째 선택지 표현을 더하는 형태라 복잡해지기만 한다.
- **C안(정규화한 중간 테이블)**: FK 정합성은 유지할 수 있지만, 「마스터 1개 = 1행」 모델과 `@@unique(answerGroupId, masterId)`, read/write(`buildAnswerPlan` / `toRawValue` / master 단위 upsert)가 모두 1행 전제로 짜여 있어 중간 테이블화는 전면 수정이 된다. 형제 테이블과도 부정합. 이번 스코프에 비해 무겁다.

## 범위

### 이 PR에 포함(스토리지 + 서버 계층)

- 스키마 변경(MySQL / PostgreSQL 두 계통)
- 마이그레이션(기존 데이터의 backfill 포함)
- `entry-movie-additional-answer.server.ts`의 read/write를 배열 표현에 대응
- 단일 선택 / 라디오의 동작은 불변(요소 1개 배열을 거쳐 기존대로 단일값으로 왕복)
- 서버 계층의 검증·테스트 갱신

### 이 PR에 포함하지 않음(별도 PR 제안·확인 필요)

- **FE의 복수 선택 UI**. 이유: `MULTIPLE_SELECT`는 현재 어디에서도 렌더링되지 않는다(`INPUT_TYPE_TO_KIND`에 `MULTIPLE_SELECT` 매핑이 없고, `FieldKind`에도 복수 선택 종별이 없음). 사용하는 모집도 없다.
- 이에 따르는 PUT 입력 `value: number[]` 대응, view-model(`PersonalInfoAnswerInstance.values`의 `number[]` 허용), 선택지 컴포넌트.

> 이 PR의 목적은 「현행 UX를 바꾸지 않고 스토리지를 복수 선택에 대응시키는」 것이다. FE 복수 선택이 들어올 때 재마이그레이션이 필요 없게 하는 토대 정비. **FE까지 일괄 대응할지는 확인 필요.**

## 스키마 변경

### MySQL (`prisma/schema.prisma`) / PostgreSQL (`prisma/postgresql/schema.prisma`)

`model UserEntryMovieAdditionalAnswer`:

- 삭제: `userAdditionalInfoChoiceMasterId Int? @map("user_additional_info_choice_master_id")`
- 삭제: `choice UserAdditionalInfoChoiceMaster? @relation(...)`(FK `uemaa_choice_fkey`)
- 삭제: `@@index([userAdditionalInfoChoiceMasterId], map: "uemaa_choice_idx")`
- 추가: `selectedChoiceIds Json? @map("selected_choice_ids")`(형제 테이블과 같은 이름·같은 표기법)

`model UserAdditionalInfoChoiceMaster`:

- 삭제: 역 릴레이션 `userEntryMovieAdditionalAnswers UserEntryMovieAdditionalAnswer[]`(MySQL schema.prisma:994 / PostgreSQL 동일)

## 마이그레이션(데이터 이행 포함)

`prisma migrate dev`가 생성하는 마이그레이션은 「컬럼 drop(= 데이터 소실)」이 되므로, **생성 후 직접 편집해 drop 앞에 backfill을 끼워 넣는다**. 컬럼 추가 → backfill → FK/index/구 컬럼 삭제 순.

### MySQL

```sql
ALTER TABLE `user_entry_movie_additional_answers` ADD COLUMN `selected_choice_ids` JSON NULL;
UPDATE `user_entry_movie_additional_answers`
  SET `selected_choice_ids` = JSON_ARRAY(`user_additional_info_choice_master_id`)
  WHERE `user_additional_info_choice_master_id` IS NOT NULL;
ALTER TABLE `user_entry_movie_additional_answers` DROP FOREIGN KEY `uemaa_choice_fkey`;
DROP INDEX `uemaa_choice_idx` ON `user_entry_movie_additional_answers`;
ALTER TABLE `user_entry_movie_additional_answers` DROP COLUMN `user_additional_info_choice_master_id`;
```

### PostgreSQL

```sql
ALTER TABLE "user_entry_movie_additional_answers" ADD COLUMN "selected_choice_ids" JSONB;
UPDATE "user_entry_movie_additional_answers"
  SET "selected_choice_ids" = to_jsonb(ARRAY["user_additional_info_choice_master_id"])
  WHERE "user_additional_info_choice_master_id" IS NOT NULL;
ALTER TABLE "user_entry_movie_additional_answers" DROP CONSTRAINT "uemaa_choice_fkey";
DROP INDEX "uemaa_choice_idx";
ALTER TABLE "user_entry_movie_additional_answers" DROP COLUMN "user_additional_info_choice_master_id";
```

## 애플리케이션 코드 변경점(`src/libs/entry-movie-additional-answer.server.ts`)

### 쓰기(`savePersonalInfoAnswers` / `buildAnswerPlan`)

- `AnswerPlan` 타입: `choiceMasterId: number | null` → `selectedChoiceIds: number[] | null`.
- `buildAnswerPlan`:
  - SINGLE_SELECT / RADIO: 값(number) → `selectedChoiceIds: [value]`. 검증은 현재대로 `choiceIds.has(value)`.
  - (MULTIPLE_SELECT: FE 미대응이므로 이 PR에서는 받는 창구만 / 구현은 별도 PR. 설계상으로는 `value: number[]` → 각 요소를 `choiceIds.has` 검증 → 그대로 저장.)
- upsert(`update` / `create`): `userAdditionalInfoChoiceMasterId` → `selectedChoiceIds`.
  - **Json null 취급에 주의**: 전체 치환에서 「선택 해제」를 확실히 반영하기 위해 `update`의 clear는 `a.selectedChoiceIds ?? Prisma.DbNull`로 한다(`?? undefined`면 기존 값이 남는다). `create`는 `?? undefined`로 가능.

### 읽기(`getPersonalInfoForm.toRawValue` / `listUserEntryMovieAdditionalAnswers`)

- `select`: `userAdditionalInfoChoiceMasterId` → `selectedChoiceIds`。
- 형제 테이블을 따라 `Array.isArray(...)` 가드로 꺼낸다.
- **FE 계약을 바꾸지 않기 위해 단일 선택은 `[id] → id`로 접어 반환**(`PersonalInfoAnswerInstance.values`는 당분간 `string | number | null`을 유지).

### 타입(`src/types/entry-movie/additional-answer.ts`)

- 이 PR에서는 `PersonalInfoAnswerInstance.values` / `SavePersonalInfoAnswerResponse.value`는 변경하지 않는다(단일 선택의 왕복은 number 그대로). FE 복수 선택 도입 시 `number[]` 허용을 추가한다.

## 테스트·확인 사항

- [ ] `entry-movie-additional-answer.server.ts`의 read/write 테스트(choice 계열)를 배열 표현으로 갱신. 단일 선택이 `[id]`로 저장되고 `id`로 읽히는 것을 확인.
- [ ] 로컬에서 migrate(두 DB) → 기존 답변의 backfill을 확인(`selected_choice_ids = [구 FK 값]`).
- [ ] personal-info의 GET/PUT이 단일 선택에서 기존대로 왕복할 것(회귀).
- [ ] `npx prisma generate` 후 타입 오류가 없을 것.

## Prisma 스키마 변경 체크리스트(skill 준거)

- [ ] MySQL schema (`prisma/schema.prisma`)
- [ ] MySQL migration(backfill 수동 편집 포함)
- [ ] PostgreSQL schema (`prisma/postgresql/schema.prisma`)
- [ ] PostgreSQL migration(backfill 수동 편집 포함)
- [ ] seed: 대상이 user 답변 테이블이므로 seed 갱신 없음(`prisma/seeds/`에 해당 참조 0건임을 확인 완료)
- [ ] `prisma/types.ts`에 대한 영향 확인(해당 없을 전망)
- [ ] `npx prisma generate`

## 참조

- 스키마: `prisma/schema.prisma:1214-1243`(MySQL) / `prisma/postgresql/schema.prisma:1217-`(PostgreSQL)
- 형제 테이블: `prisma/schema.prisma:1161-1185`(`selectedChoiceIds`)
- 쓰기 규약 참고: `src/libs/entry-movie-answer.server.ts`(`selectedChoiceIds`의 read/write)
- read/write 대상: `src/libs/entry-movie-additional-answer.server.ts`(`buildAnswerPlan` / `savePersonalInfoAnswers` / `getPersonalInfoForm` / `listUserEntryMovieAdditionalAnswers`)
- inputType 정의: `src/types/entry-movie/additional-answer.ts:130-153`
