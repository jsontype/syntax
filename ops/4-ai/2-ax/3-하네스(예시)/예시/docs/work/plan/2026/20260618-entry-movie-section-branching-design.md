# 폼 문항의 섹션 분기 설계

폼(근무 정보 입력)에서 "선택지를 고르면 특정 섹션(그룹)으로 이동하는" 분기의 설계 메모.
그룹 설계(`20260618-entry-movie-question-group-design.md`)를 전제로, 분기 대상으로 그룹을 지정할 수 있게 한다.

## 1. 배경

현재의 분기는 "문항으로 건너뛰기"뿐이며 섹션(그룹)으로는 건너뛸 수 없다.

- `EntryMovieQuestion.nextQuestionUid` / `EntryMovieQuestionChoice.nextQuestionUid`가 이동 대상 **문항의 `questionUid`**를 문자열로 소프트 참조한다(FK가 아니다).
- Figma에서는 "「일반 자동차」를 고르면 「자동차, 오토바이, 원동기 통근자」 섹션으로"처럼 **선택지 → 섹션(그룹) 분기**가 필요하지만, 대상에 그룹을 지정할 수단이 없다.

## 2. 새로 추가되는 요건

- 선택지(및 문항)를 고르면 특정 그룹(섹션)으로 이동할 수 있다.

## 3. 설계 방침

기존의 "UID 소프트 참조" 방식을 따라 분기 대상으로 그룹도 지정할 수 있게 한다. **type 컬럼은 두지 않고 어느 필드가 non-null인지로 대상 종류를 판별**한다.

### 결정 사항

1. **그룹에 `uid`를 추가**(`EntryMovieQuestionGroup.uid`, VarChar(50)). `questionUid`와 마찬가지로 분기의 대상 키로 쓴다.
2. **분기 원본에 `nextGroupUid`(nullable)를 추가**하고 기존 `nextQuestionUid`와 병존시킨다.
   - `EntryMovieQuestionChoice.nextGroupUid`(선택지 → 그룹. 주 용도)
   - `EntryMovieQuestion.nextGroupUid`(문항 → 그룹. `nextQuestionUid`가 양쪽에 있으므로 대칭성을 위해)
3. **type 컬럼은 갖지 않는다**. 대상 종류는 **non-null인 필드**로 판별한다.
   ```
   nextGroupUid    != null → 그룹으로 이동
   else nextQuestionUid != null → 문항으로 이동
   else (양쪽 null)        → 분기 없음(position 순의 다음 / 종료)
   ```
4. **XOR로 보장**. `nextQuestionUid`와 `nextGroupUid`가 둘 다 non-null이면 비정상 상태.
   - 앱에서 저장할 때 한쪽을 반드시 비운다(유효성 검사).
   - 선택적으로 DB CHECK 제약(`next_question_uid IS NULL OR next_group_uid IS NULL`). MySQL8 / PostgreSQL 모두 지원(raw migration).
5. **그룹 이동의 의미**: 이동 대상 그룹의 **첫 문항**(`position` 최소)으로 점프하고, 이후에는 그 그룹 안을 `position` 순으로 진행한다.
6. **참조는 UID 소프트 참조**(기존 `nextQuestionUid`와 마찬가지로 FK는 걸지 않는다).
7. dual-DB(MySQL `prisma/schema.prisma` / PostgreSQL `prisma/postgresql/schema.prisma`) 양쪽에 추가.

## 4. 제안 스키마(ER 다이어그램)

> `JobEntryMovieConfig`는 기존의 큰 테이블이므로 PK + 관련 키만 기재(전체 컬럼은 `schema.prisma` 참조).
> 추가 컬럼은 `EntryMovieQuestionGroup.uid` / `EntryMovieQuestion.nextGroupUid` / `EntryMovieQuestionChoice.nextGroupUid`.

```mermaid
erDiagram
    JobEntryMovieConfig ||--o{ EntryMovieQuestionGroup : "1:N"
    JobEntryMovieConfig ||--o{ EntryMovieQuestion : "1:N"
    EntryMovieQuestionGroup ||--o{ EntryMovieQuestion : "1:N (nullable)"
    EntryMovieQuestion ||--o{ EntryMovieQuestionChoice : "1:N 선택지"

    JobEntryMovieConfig {
        bigint id PK "모집 설정 ID"
        string jobId FK "대상 채용 공고(UK)"
    }

    EntryMovieQuestionGroup {
        bigint id PK "섹션(그룹) ID"
        string uid "분기의 대상 키(신규·VarChar50)"
        bigint jobEntryMovieConfigId FK "소속 모집 설정"
        string flowStepType "스텝 종류(form/chat)·임의"
        string name "섹션 표시 이름"
        int position "스텝 내 섹션 순서"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }

    EntryMovieQuestion {
        string id PK "문항 ID(uuid)"
        bigint jobEntryMovieConfigId FK "소속 모집 설정"
        bigint entryMovieQuestionGroupId FK "소속 섹션(nullable)"
        string content "문항 내용"
        int answerType "답변 형식"
        string flowStepType "스텝 종류(form/chat)"
        int position "섹션 내 정렬 순서"
        int maxAnswerLength "최대 글자 수"
        boolean answerRequiredFlag "필수 플래그"
        boolean oneShotRecording "단 한 번 촬영"
        boolean allowVideoUploadingFlag "동영상 업로드 허용"
        boolean acceptHashtagFlag "해시태그 허용"
        boolean includeResumeFlag "이력서에 포함"
        string videoStorageId "첨부 미디어(임의)"
        string questionUid "문항 UID(분기의 대상 키·임의)"
        string nextQuestionUid "다음 문항의 questionUid(분기·임의)"
        string nextGroupUid "다음 그룹의 uid(분기·신규·임의)"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }

    EntryMovieQuestionChoice {
        bigint id PK "선택지 ID"
        string entryMovieQuestionId FK "소속 문항"
        string content "선택지 표시 문구"
        int point "배점"
        string nextQuestionUid "다음 문항의 questionUid(분기·임의)"
        string nextGroupUid "다음 그룹의 uid(분기·신규·임의)"
        int position "선택지 정렬 순서"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }
```

## 5. 분기 해석 규칙

| 분기 원본의 상태 | 이동 대상 |
|---|---|
| `nextGroupUid`가 non-null | 해당 그룹의 첫 문항(`position` 최소)으로 |
| `nextQuestionUid`가 non-null | 해당 `questionUid`의 문항으로 |
| 둘 다 null | 분기 없음(`position` 순의 다음 / 종료) |
| 둘 다 non-null | **비정상**(저장 시 거부 / CHECK 제약) |

- 선택지의 분기가 문항의 분기보다 우선한다(선택지 > 문항).

## 6. 샘플 데이터

"통근 수단으로 「일반 자동차/경자동차」를 고르면 「자동차, 오토바이, 원동기 통근자」 섹션으로"를 예로 든다.

### EntryMovieQuestionGroup
| id | uid | name | position |
|----|------|------|:---:|
| 2 | grp-commute | 통근에 대해 | 2 |
| 3 | grp-commute-car | 자동차, 오토바이, 원동기 통근자 | 3 |

### EntryMovieQuestion(통근 수단 문항. grp-commute에 소속)
| id | entryMovieQuestionGroupId | content | answerType | questionUid |
|----|:---:|------|:---:|------|
| q10 | 2 | 매장까지의 주된 통근 수단을 1개 선택 | 2 (single_choice) | q-commute |

### EntryMovieQuestionChoice(q10의 선택지 / `nextGroupUid`로 분기)
| id | entryMovieQuestionId | content | nextQuestionUid | nextGroupUid |
|----|:---:|------|:---:|:---:|
| 1 | q10 | 도보 | null | null |
| 2 | q10 | 일반 자동차 | null | grp-commute-car |
| 3 | q10 | 경자동차 | null | grp-commute-car |

→ 「일반 자동차/경자동차」를 고르면 `nextGroupUid=grp-commute-car`에 따라 「자동차, 오토바이, 원동기 통근자」 섹션의 첫 문항으로 이동한다. 도보는 분기 없이 다음으로 진행한다.

## 7. 앞으로의 구현 범위(이 메모의 스코프 밖·후속)

- dual-DB 스키마 추가 + 마이그레이션(`uid` / `nextGroupUid`, 선택적으로 CHECK 제약).
- web 쪽 스키마 동기화 + 타입 / BFF / 관리 화면 UI(선택지별 분기 대상으로 그룹을 고를 수 있는 UI).
- 지원자 플로우의 분기 해석 로직(선택지 → 그룹 → 첫 문항).
- 기존의 "선택지 단위 분기 UI" 자체가 미구현이므로 그것과 함께 대응한다.
