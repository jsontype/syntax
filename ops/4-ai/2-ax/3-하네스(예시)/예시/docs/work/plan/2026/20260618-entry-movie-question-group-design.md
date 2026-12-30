# 폼 문항의 섹션(그룹) 설계

agenda2(녹화 전형의 새 UI)를 위한, 폼(근무 정보 입력) 문항 **섹션(그룹) 분할**의 데이터 모델 설계 메모.
지원자 기본 정보의 그룹화와 이름 규칙을 맞추되, 문항은 모집마다 자유롭게 작성하므로 **per-job 그룹**으로 설계한다.

## 1. 배경(설계가 필요한 이유)

1. **플랫 구조**: 현행 폼 문항(`EntryMovieQuestion`)은 `JobEntryMovieConfig` 바로 아래의 플랫한 배열로, 정렬 순서는 `position`, 스텝 구분은 `flowStepType`('chat' / 'form')뿐이다.
2. **섹션 개념이 없음**: 새 UI(Figma)에서는 form 스텝 안에 「1. 고용에 대해」「2. 근무 시간에 대해」처럼 **제목이 달린 문항 그룹**이 필요하지만, 이를 나타내는 중간 계층·컬럼이 존재하지 않는다.

## 2. 새로 추가되는 요건

- **섹션(그룹) 분할**: 폼 문항을 「고용에 대해」 같은 제목 단위로 묶어 표시한다.
- **모집마다 자유롭게 작성**: 섹션은 모집마다 생성·정렬할 수 있다(전사 공통 마스터가 아니다).
- (보충) 답변 형식의 from-to(`date_range` / `time_range`)는 별도로 enum에 추가 완료. 섹션은 **표시 그룹핑 + 순서**만 담당하며 답변 로직에는 관여하지 않는다.

## 3. 설계 방침

지원자 기본 정보의 "그룹"과 이름·역할을 맞춰 `EntryMovieQuestionGroup`을 신설한다. 단, 소유는 per-job.

### 결정 사항

1. **per-job 그룹으로 한다**. 기본 정보의 group(`UserAdditionalInfoGroupMaster`)은 전사 공통 master이지만, 문항은 모집마다 자유롭게 작성하므로 그룹도 `JobEntryMovieConfig` 아래에 둔다. master로 만들지 않는다.
2. **`EntryMovieQuestion`에 `entryMovieQuestionGroupId`(nullable FK)를 추가**. 기존 문항·그룹에 속하지 않은 문항을 허용한다(비파괴 마이그레이션).
3. **이름 규칙은 기본 정보에 맞춘다**. 라벨은 `title`이 아니라 **`name`**, 순서는 `position`.
4. **반복은 붙이지 않는다**. 기본 정보 group의 `isRepeatable` / `maxCount`(학력·경력용)는 폼 섹션에는 불필요하므로 두지 않는다(필요해지면 추가).
5. **순서의 단위**: 그룹의 `position`은 "스텝 내 섹션 순서", 문항의 `position`은 "섹션 내 정렬 순서"로 변경한다(기존 값은 그대로 활용 가능).
6. **그룹도 `flowStepType`을 가진다**. 빈 섹션이라도 어느 스텝에 속하는지 판별할 수 있고, 스텝 단위로 조회할 수 있게 한다.
7. **분기 `nextQuestionUid`는 불변**. 그룹은 시각적 그룹핑 + 순서뿐이며 분기 로직에는 영향을 주지 않는다.
8. **dual-DB**: MySQL(`prisma/schema.prisma`)과 PostgreSQL(`prisma/postgresql/schema.prisma`) 양쪽에 추가한다.

## 4. 제안 스키마(ER 다이어그램)

> `Job`은 기본 엔티티이므로 PK만 기재.
> `JobEntryMovieConfig`는 기존의 큰 테이블이므로 이 그림에서는 PK + 관련 키만 기재(전체 컬럼은 `schema.prisma` 참조).
> `EntryMovieQuestionGroup`은 신규. `EntryMovieQuestion`은 `entryMovieQuestionGroupId`를 추가(기존 컬럼도 전부 기재).

```mermaid
erDiagram
    Job ||--|| JobEntryMovieConfig : "1:1"
    JobEntryMovieConfig ||--o{ EntryMovieQuestionGroup : "1:N 그룹"
    JobEntryMovieConfig ||--o{ EntryMovieQuestion : "1:N 문항"
    EntryMovieQuestionGroup ||--o{ EntryMovieQuestion : "1:N (nullable)"
    EntryMovieQuestion ||--o{ EntryMovieQuestionChoice : "1:N 선택지"

    Job {
        string id PK
    }

    JobEntryMovieConfig {
        bigint id PK "모집 설정 ID"
        string jobId FK "대상 채용 공고(UK)"
        string jobCode "채용 공고 코드(UK)"
    }

    EntryMovieQuestionGroup {
        bigint id PK "섹션(그룹) ID"
        bigint jobEntryMovieConfigId FK "소속 모집 설정"
        string flowStepType "스텝 종류(form/chat)·임의"
        string name "섹션 표시 이름(고용에 대해)"
        int position "스텝 내 섹션 순서"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }

    EntryMovieQuestion {
        string id PK "문항 ID(uuid)"
        bigint jobEntryMovieConfigId FK "소속 모집 설정"
        bigint entryMovieQuestionGroupId FK "소속 섹션(신규·nullable)"
        string content "문항 내용"
        int answerType "답변 형식(0=text..9=time_range)"
        string flowStepType "스텝 종류(form/chat)"
        int position "섹션 내 정렬 순서"
        int maxAnswerLength "최대 글자 수(text/video/image)"
        boolean answerRequiredFlag "필수 플래그"
        boolean oneShotRecording "단 한 번 촬영"
        boolean allowVideoUploadingFlag "동영상 업로드 허용"
        boolean acceptHashtagFlag "해시태그 허용"
        boolean includeResumeFlag "이력서에 포함"
        string videoStorageId "첨부 미디어(임의)"
        string questionUid "문항 UID(분기용·임의)"
        string nextQuestionUid "다음 문항 UID(분기·임의)"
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
        string nextQuestionUid "다음 문항 UID(분기·임의)"
        int position "선택지 정렬 순서"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }
```

## 5. 유니크 제약·인덱스

- `EntryMovieQuestionGroup`: `@@index([jobEntryMovieConfigId])`。
- `EntryMovieQuestion`: 기존에 더해 `@@index([entryMovieQuestionGroupId])`를 추가.

## 6. 샘플 데이터로 보는 관계

모집 `config=10`(jobCode=…)의 폼 스텝에 섹션 2개를 정의한 예.

### ① EntryMovieQuestionGroup(섹션 정의 / per-job)
| id | jobEntryMovieConfigId | flowStepType | name | position |
|----|:---:|:---:|------|:---:|
| 1 | 10 | form | 고용에 대해 | 1 |
| 2 | 10 | form | 근무 시간에 대해 | 2 |

### ② EntryMovieQuestion(`entryMovieQuestionGroupId`로 ①에 속함)
| id | jobEntryMovieConfigId | entryMovieQuestionGroupId | content | answerType | flowStepType | position |
|----|:---:|:---:|------|:---:|:---:|:---:|
| q1 | 10 | 1 | 고용 계약 내용을 확인했습니다 | 10 (boolean) | form | 1 |
| q2 | 10 | 1 | (기간 한정인 경우) 언제까지 근무 가능한가 | 8 (date_range) | form | 2 |
| q3 | 10 | 1 | 해고 사유를 확인했습니다 | 10 (boolean) | form | 3 |
| q4 | 10 | 2 | 근무 가능한 시간대 | 9 (time_range) | form | 1 |
| q5 | 10 | 2 | 희망 시프트 비고 | 0 (text) | form | 2 |

→ 「고용에 대해」(group=1)에 q1~q3, 「근무 시간에 대해」(group=2)에 q4~q5가 속하며, `position`으로 섹션 내 순서가 정해진다. `date_range` / `time_range`(from-to)도 다른 문항과 마찬가지로 하나의 문항으로 나열된다.

### ③ EntryMovieQuestionChoice(선택형 문항의 선택지 / `entryMovieQuestionId`로 ②에 속함)
| id | entryMovieQuestionId | position | content |
|----|:---:|:---:|------|
| 1 | q1 | 1 | 확인했습니다 |
| 2 | q3 | 1 | 확인했습니다 |

→ 확인 항목(boolean, q1/q3)은 「확인했습니다」라는 선택지를 1건 가지며, 체크하면 `selectedChoiceIds`에 이 id가 들어간다. 텍스트/from-to 계열(q2/q4/q5)은 선택지를 갖지 않는다.

## 7. 확인 항목(boolean answerType) 추가

「확인했습니다」 같은 동의 체크는 checked / unchecked의 boolean이다. 전용 답변 테이블을 늘리지 않고 `single_choice`와 같은 choice 메커니즘을 활용하면서 UI를 구분하기 위해 `answerType`에 `boolean`을 추가한다.

### 결정 사항

1. **`answerType`에 `boolean`(int, 예: 10)을 추가**. from-to와 마찬가지로 web / app1-frontend의 enum을 동기화한다.
2. **선택지 「확인했습니다」를 1건 가진다**(`EntryMovieQuestionChoice`). 동의 대상 문안은 문항의 `content`에 넣는다.
3. **답변은 `selectedChoiceIds`를 활용**: 체크 → `[해당 choice id]` / 미체크 → 빈 값. 답변 테이블(`UserEntryMovieAnswer`)에 새 컬럼은 필요 없다.
4. **렌더링은 체크박스**. `single_choice`(라디오)와 구별하기 위해 독립 타입으로 한다.
5. **유효성 검사**: boolean은 선택지가 정확히 1개. 필수라면 선택(체크) 필수.
6. **기존의 `confirm`('확인') UI 타입은 폐지하고 `boolean`으로 일원화**. web에 `confirm`(`confirmMessage` 포함·DB int 미할당)이 있어 개념이 이중이 되므로 `boolean`으로 통합한다.

→ EntryMovieQuestion / Choice / 답변 테이블 모두 **스키마 추가는 불필요**. `answerType` enum에 값을 추가할 뿐이다(from-to와 같은 방식).

## 8. 앞으로의 구현 범위(이 메모의 스코프 밖·후속)

- dual-DB 스키마 추가 + 마이그레이션(MySQL / PostgreSQL).
- web 쪽 스키마 동기화(`npm run db:setup`) + BFF / 타입 / 관리 화면 UI의 섹션 대응.
- seed(`recruitment-flow.json`에 섹션 구조를 추가하고 문항을 group에 연결).
- 지원자 쪽 섹션 렌더링(이 메모는 정의 쪽 데이터 모델이 주 대상).
- `boolean` answerType의 enum 추가(web / app1-frontend 동기화) + 기존 `confirm` 타입 폐지 대응 + 체크박스 렌더링.
