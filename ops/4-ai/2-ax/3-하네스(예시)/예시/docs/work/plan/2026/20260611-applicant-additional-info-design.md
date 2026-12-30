# 지원자 기본 정보(Applicant Additional Info) 재설계

agenda2(녹화 전형의 새 UI)를 위한, 지원자 기본 정보 입력의 데이터 모델 재설계 메모.

## 1. 배경(재설계가 필요한 이유)

1. **플랫 구조**: 현행은 `UserAdditionalInfoMaster`를 중심으로 한 플랫 구조라, 섹션 구분이나 그룹의 반복을 표현할 수 없다.
2. **radio / selectbox를 구별할 수 없음**: `inputType`은 선택형인지 여부까지만 가지며, 드롭다운과 라디오를 구별할 수 없다.

## 2. 새로 추가되는 요건

- **섹션(그룹) 구분**: 기본 정보1 / 기본 정보2 / 학력 / 자격·스킬 등 제목 단위로 항목을 묶어 표시한다.
- **그룹의 반복**: 「학력」은 `학력1 / 학력2 …`처럼 지원자가 여러 개 추가할 수 있다(`+ 학력 추가`). 각 인스턴스는 같은 항목 세트(학교 종별 / 학교명 / 학부·학과 / 재학 기간 / 재학 상황)를 가진다.
- **입력 위젯의 구별**: 선택형 중 selectbox(학교 종별)와 radio(재학 중/졸업/중퇴)를 구별해 렌더링한다.

## 3. 설계 방침

정의 쪽을 「그룹 → 항목 → 선택지」의 3계층으로, 응답 쪽을 「응답 그룹 → 응답」의 2계층으로 해 대칭화한다.

### 결정 사항

1. **모든 항목을 어느 한 그룹에 소속시킨다**. 단독 항목(성별 등)도 비반복 그룹(기본 정보1 등)의 구성원으로 취급하고, 특별 취급하지 않는다. 그룹의 차이는 `isRepeatable` 하나뿐.
2. **selectbox / radio는 `inputType`의 값 확장으로 구별**(예: 0=text, 1=selectbox, 2=radio, 3=date). `inputType`은 DB 제약이 없는 Int이며, 의미는 코드 쪽의 enum/상수로 관리한다.
3. **그룹과 항목이 가지는 정보를 나눈다(중복시키지 않음)**. `name` / `position`은 양쪽에 있지만 입도가 다르다(그룹 = 섹션 입도, 항목 = 필드 입도).
4. **반복은 응답 쪽에서 표현**. 정의 쪽은 「학력 템플릿 1개 + isRepeatable」만 가지며, 학력1 / 학력2는 지원자 입력 시에 응답 그룹의 행으로 생긴다.
5. **응답의 묶음은 응답 그룹으로 실체화**하고, `UserAdditionalInfoGroupMaster`에 직접 FK를 건다. `instanceIndex`로 학력1 / 학력2를 구별.

## 4. 제안 스키마(ER 다이어그램)

> `Company` / `Job` / `User`는 기본 엔티티이므로 PK만 기재(다른 테이블은 전 컬럼 기재).
> `UserAdditionalInfoGroupMaster` / `UserEntryMovieAdditionalAnswerGroup`은 신규. 마스터 계열은 기업에 연결되지 않는 독립 테이블.
> 기업 커스텀 항목(`UserAdditionalInfoCustom`)은 일단 기재하지 않는다.
> 선을 보기 쉽도록 정의 쪽과 응답 쪽으로 그림을 나눴다(같은 테이블이 두 그림에 등장한다).

### 4-1. 정의 쪽(마스터 + 채용 job 설정)

```mermaid
erDiagram
    Company ||--o{ Job : "1:N"

    UserAdditionalInfoGroupMaster ||--o{ UserAdditionalInfoMaster : "1:N 항목"
    UserAdditionalInfoMaster ||--o{ UserAdditionalInfoChoiceMaster : "1:N 선택지"
    UserAdditionalInfoGroupMaster ||--o{ JobApplicantAdditionalInfoConfig : "1:N"
    UserAdditionalInfoMaster ||--o{ JobApplicantAdditionalInfoConfig : "1:N"
    Job ||--o{ JobApplicantAdditionalInfoConfig : "1:N"

    Company {
        string id PK
    }

    Job {
        string id PK
    }

    UserAdditionalInfoGroupMaster {
        int id PK "그룹(섹션) ID"
        string code UK "그룹 코드(예: education)"
        string name "그룹 표시명(학력/기본 정보1)"
        int position "그룹의 정렬 순서"
        boolean isRepeatable "반복 가부(학력=true)"
        int maxCount "반복 상한(임의·null=무제한)"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
    }

    UserAdditionalInfoMaster {
        int id PK "항목 ID"
        int userAdditionalInfoGroupMasterId FK "소속 그룹"
        string code UK "항목 코드(고유)"
        string name "항목명(학교명/성별)"
        int position "그룹 내 정렬 순서"
        int inputType "입력 종별(0=text/1=selectbox/2=radio/3=date)"
        boolean isBasicInfo "기본 정보 플래그(User의 기본 속성에 대응)"
        string basicInfoColumnName "대응하는 User 컬럼명(임의)"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
    }

    UserAdditionalInfoChoiceMaster {
        int id PK "선택지 ID"
        int userAdditionalInfoMasterId FK "소속 항목"
        string optionContent "선택지의 표시 문구"
        int position "선택지의 정렬 순서"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
    }

    JobApplicantAdditionalInfoConfig {
        bigint id PK "채용 job별 설정 ID"
        string jobId FK "대상 채용 job"
        int userAdditionalInfoGroupMasterId FK "대상 그룹"
        int userAdditionalInfoMasterId FK "대상 마스터 항목"
        boolean isEnabled "이 채용 job에서 사용하는지(기본값 true)"
        boolean isRequired "필수인지(기본값 false)"
        string remarks "비고(임의)"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }
```

### 4-2. 응답 쪽(지원자 입력)

```mermaid
erDiagram
    UserAdditionalInfoGroupMaster ||--o{ UserEntryMovieAdditionalAnswerGroup : "1:N 응답 인스턴스"
    User ||--o{ UserEntryMovieAdditionalAnswerGroup : "1:N"
    Job ||--o{ UserEntryMovieAdditionalAnswerGroup : "1:N"
    UserEntryMovieAdditionalAnswerGroup ||--o{ UserEntryMovieAdditionalAnswer : "1:N 각 항목의 값"
    UserAdditionalInfoMaster ||--o{ UserEntryMovieAdditionalAnswer : "1:N"
    UserAdditionalInfoChoiceMaster ||--o{ UserEntryMovieAdditionalAnswer : "0..1:N"

    User {
        string id PK
    }

    Job {
        string id PK
    }

    UserAdditionalInfoGroupMaster {
        int id PK "그룹(섹션) ID"
    }

    UserAdditionalInfoMaster {
        int id PK "항목 ID"
    }

    UserAdditionalInfoChoiceMaster {
        int id PK "선택지 ID"
    }

    UserEntryMovieAdditionalAnswerGroup {
        bigint id PK "응답 인스턴스 ID"
        string userId FK "응답자(지원자)"
        string jobId FK "대상 채용 job"
        int userAdditionalInfoGroupMasterId FK "대상 그룹"
        int instanceIndex "반복 번호(학력1=0/학력2=1)"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }

    UserEntryMovieAdditionalAnswer {
        bigint id PK "응답 ID"
        bigint userEntryMovieAdditionalAnswerGroupId FK "소속 응답 인스턴스"
        int userAdditionalInfoMasterId FK "대상 마스터 항목"
        string textValue "자유 입력값(text/날짜)"
        int userAdditionalInfoChoiceMasterId FK "선택형에서 고른 선택지"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
        boolean deleted "논리 삭제 플래그"
        datetime deletedAt "논리 삭제 일시"
    }
```

### 고유 제약

- `UserAdditionalInfoMaster`: `@@unique([userAdditionalInfoGroupMasterId, position])`(그룹 내에서 정렬 순서 고유)
- `UserEntryMovieAdditionalAnswerGroup`: `@@unique([userId, jobId, userAdditionalInfoGroupMasterId, instanceIndex])`(인스턴스 중복 방지)
- `UserEntryMovieAdditionalAnswer`: `@@unique([userEntryMovieAdditionalAnswerGroupId, userAdditionalInfoMasterId])`(1인스턴스 내에서 1항목 1응답)

## 5. 샘플 데이터로 보는 관계

「어느 테이블에 무엇이 들어가는가」를 실제 데이터로 보여준다. 흐름: ①~③=마스터 정의 → ④=채용 job 설정 → ⑤⑥=지원자의 응답.

### ① UserAdditionalInfoGroupMaster(그룹 = 섹션의 정의)
| id | name | isRepeatable |
|----|------|--------------|
| 1 | 기본 정보 | false |
| 2 | 학력 | true |
| 3 | 경력 | true |

### ② UserAdditionalInfoMaster(항목의 정의 / `userAdditionalInfoGroupMasterId`로 ①에 속함)
| id | userAdditionalInfoGroupMasterId | position | name | inputType |
|----|:---:|:---:|------|------|
| 1 | 1 | 1 | 성명 가나 | 0=text |
| 2 | 1 | 2 | 전화번호 | 0=text |
| 3 | 1 | 3 | 우편번호 | 0=text |
| 4 | 1 | 4 | 주소 | 0=text |
| 5 | 2 | 1 | 학교 종별 | 1=selectbox |
| 6 | 2 | 2 | 대학명 | 0=text |
| 7 | 2 | 3 | 학부 | 0=text |
| 8 | 2 | 4 | 소속 기간 | 3=date |
| 9 | 3 | 1 | 기업명 | 0=text |
| 10 | 3 | 2 | 직책 | 0=text |
| 11 | 3 | 3 | 소속 기간 | 3=date |

### ③ UserAdditionalInfoChoiceMaster(선택형 항목의 선택지 / `userAdditionalInfoMasterId`로 ②에 속함)
| id | userAdditionalInfoMasterId | position | optionContent |
|----|:---:|:---:|------|
| 1 | 5(학교 종별) | 1 | 고등학교 |
| 2 | 5(학교 종별) | 2 | 대학 |
| 3 | 5(학교 종별) | 3 | 전문학교 |

### ④ JobApplicantAdditionalInfoConfig(채용 job 1에서 「어느 항목을 쓰는가」)
| id | jobId | userAdditionalInfoGroupMasterId | userAdditionalInfoMasterId | isEnabled |
|----|:---:|:---:|:---:|:---:|
| 1 | 1 | 1 | 1 | TRUE |
| 2 | 1 | 1 | 2 | TRUE |
| 3 | 1 | 1 | 3 | TRUE |
| 4 | 1 | 1 | 4 | TRUE |
| 5 | 1 | 2 | 5 | TRUE |
| 6 | 1 | 2 | 6 | TRUE |
| 7 | 1 | 2 | 7 | TRUE |
| 8 | 1 | 2 | 8 | TRUE |
| 9 | 1 | 3 | 9 | FALSE |
| 10 | 1 | 3 | 10 | FALSE |
| 11 | 1 | 3 | 11 | FALSE |

→ 채용 job 1은 「기본 정보·학력은 사용(TRUE), 경력은 사용하지 않음(FALSE)」.

### ⑤ UserEntryMovieAdditionalAnswerGroup(응답의 묶음 = 학력을 2건 입력한 예)
| id | userId | jobId | userAdditionalInfoGroupMasterId | instanceIndex |
|----|:---:|:---:|:---:|:---:|
| 1 | u1 | 1 | 2(학력) | 0 ←학력1 |
| 2 | u1 | 1 | 2(학력) | 1 ←학력2 |

### ⑥ UserEntryMovieAdditionalAnswer(각 항목의 실제 응답값)
| id | userEntryMovieAdditionalAnswerGroupId | userAdditionalInfoMasterId | textValue | userAdditionalInfoChoiceMasterId |
|----|:---:|:---:|------|:--:|
| 1 | 1 | 5(학교 종별) | null | 2(대학) |
| 2 | 1 | 6(대학명) | A대학 | null |
| 3 | 1 | 7(학부) | 경제 | null |
| 4 | 2 | 5(학교 종별) | null | 2(대학) |
| 5 | 2 | 6(대학명) | B대학 | null |
| 6 | 2 | 7(학부) | 법 | null |

→ 선택형(학교 종별)은 `userAdditionalInfoChoiceMasterId`, 텍스트는 `textValue`에 들어간다. 같은 `userEntryMovieAdditionalAnswerGroupId`의 행이 하나의 학력(학력1={대학, A대학, 경제} / 학력2={대학, B대학, 법}).
