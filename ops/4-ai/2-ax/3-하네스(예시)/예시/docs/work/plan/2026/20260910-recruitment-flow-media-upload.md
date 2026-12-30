# 채용 플로우의 지원자 미디어 업로드 설계·구현 계획

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: 진행 중

## 이 파일의 역할

- 상류: `research/2026/20260909-recruitment-flow-media-upload.md`, `discussion/2026/20260909-recruitment-flow-media-upload.md`
- 관련: app1-frontend PR #4109(이식 원본. 미머지), app2-gcp-infra(CORS·환경 변수)
- 정본 리포지토리: app1-frontend. 관리 화면(app1 `services/web`)과 infra(app2-gcp-infra)의 변경은 §TODO에 리포지토리 이름을 붙여 적는다

## 전제

agenda v2(recruitment-flow)에 「동영상 엔트리」 스텝을 성립시켜, 지원자가 동영상을 촬영하거나 업로드해 답변할 수 있게 한다.
지원자의 답변 파일은 기업 자산의 storage에서 분리해 지원자용 스토리지에 저장한다.

따르는 결정(discussion):

- D-1 설정은 모집별(이 plan에서는 새 설정을 만들지 않는다. D-7)
- D-2 1문항에 여러 파일을 허용한다. DB는 모든 종류에서 N건을 가질 수 있는 형태로 하고, 화면은 동영상 1개·서류는 최대 개수까지(서류·사진 화면은 단계 3)
- D-3 허용 파일 형식은 지원자 UI와 App0에 맞추고, 정의는 `types/`에 둔다(단계 1은 App0의 형식을 그대로 허용하고 세세한 정리는 나중에)
- D-4 동영상 문항의 입구는 하나. 「촬영만 / 둘 다」를 `one_shot_recording` / `allow_video_uploading_flag`로 표현한다
- D-5 동영상 문항은 `entryMovie`를 독립 스텝으로 성립시켜 거기에 둔다. form 스텝에는 두지 않는다
- D-6 해시태그 기능은 없앤다. DB 컬럼은 건드리지 않는다
- D-7 파일 형식 좁히기·최대 개수·최대 크기·자유 기술 병기의 저장 위치는 만들지 않는다
- D-8 답변 미디어의 GCS 경로는 `company_id`를 시작으로 한다
- D-9 동영상 업로드(촬영 포함)를 우선. 관리 화면과 지원자 화면은 같은 릴리스
- D-10 지원자의 답변 파일은 `entry_movie_storages`에서 분리해 지원자용 스토리지 `user_entry_movie_answer_storages`에 둔다. 중간 테이블은 만들지 않는다
- D-11 단계 1의 범위와 후순위 항목(아래 표)
- **기존 컬럼·기존 행의 삭제는 이번 작업에서는 하지 않는다.** `user_entry_movie_answers.video_storage_id`는 쓰지 않게 될 뿐 남겨 둔다. `entry_movie_storages`의 `owner_type='User'` 행도 건드리지 않는다. DB 정리는 별도 프로젝트에서 진행 중이므로 거기에 맡긴다

진행 순서(2026-09-10 결정). PR 단위:

1. **PR 1(DB)**: 지원자용 스토리지 테이블 추가. 플로우 스텝 종류는 `flow_step_type`이 문자열이고 `entryMovie`도 코드 쪽에 정의돼 있으므로 DB 변경 없음 → https://github.com/company1/app1-frontend/pull/5444
2. **PR 2(지원자 화면)**: `entryMovie` 스텝의 1문 1페이지와, 새 테이블에 쓰는 저장 API로의 전환 → https://github.com/company1/app1-frontend/pull/5445(PR 1 위에 쌓음)
3. **PR 3(관리 화면, app1)**: 「스텝 추가」의 동영상 엔트리와 에디터. 기업 측 라이브러리의 GCS 경로도 `company_id` 시작으로 바꿀지는 확인 중
4. SQL로 스텝·문항을 만드는 절차(관리 화면이 나오기 전까지의 dev 확인용)
5. 세부: 후순위로 둔 항목을 마무리한다

infra(지원자 origin에서 서명 PUT을 통과시키기)는 PR 2가 dev에서 동작하기 위한 전제다. app2-gcp-infra 쪽에서 병행해 진행한다.

후순위 항목(단계 1에서는 구현하지 않는다. 컬럼·입구만 확보한다):

| 항목                           | 결정한 것                                                                                                                                       |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| 변환(mov / webm → mp4)         | 후순위. 컬럼 `transcoder_status`는 확보. 형식은 App0에 맞춰 허용하고, 재생 호환 문제는 변환 설계 때 다룬다                                      |
| 무음 감지                      | 후순위. 컬럼 `silent_video_flag`는 확보(기본값 false)                                                                                              |
| 저장 후 문항으로 돌아가 다시 하기 | `can_edit_result`로 분기하는 것이 전제. 다시 할 때의 옛 파일 취급은 그때 정한다. 같은 페이지 안의 재촬영은 저장 전이므로 DB·운영 GCS에 영향이 없다 |
| 관리 화면에서의 답변 동영상 열람 | 단계 1에 넣지 않는다. 지원자가 업로드할 수 있는 것을 우선                                                                                          |
| iOS의 페이지 내 녹화           | App0 답습. iOS는 카메라 앱으로 찍어 업로드한다. 재검토는 세부 단계에서                                                                    |
| 녹화 시간 상한                 | 두지 않는다. App0에도 없었다(타이머는 경과 표시만)                                                                                        |

스코프 밖:

- 사진·서류 문항(단계 3). 사진·서류를 entryMovie 스텝으로 모을지 form에 남길지는 단계 3 착수 시 discussion에 안건으로 올린다
- `user_entry_movie_sessions`(옛 entry-movie의 진척 관리). recruitment-flow의 진척은 Route Plan과 답변 유무로 정해지므로 쓰지 않는다

## 설계

### 용어

| 말                     | 의미                                                                                                                        |
| ---------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| 동영상 엔트리 스텝     | `job_route_urls.flow_step_type = 'entryMovie'`인 1행. 지원자에게는 `/entry-movie/{step_access_uid}`의 한 페이지로 보인다 |
| form 스텝              | `flow_step_type = 'form'`. 기존의 근무 정보 폼. 같은 URL 템플릿을 쓰지만 화면은 별개(`entry-movie-content.tsx`)     |
| 1문 1페이지            | 스텝 안에서 문항을 1개씩 표시하고 「다음」으로 저장한 뒤 다음 문항으로 넘어가는 방식. App0·#4109와 같다                             |
| 확정                   | 지원자가 한 문항의 「다음」을 누른 시점. 이 시점에 동영상을 GCS에 올리고 답변 1건을 저장한다. form의 일괄 저장과는 별개                |
| 지원자용 스토리지      | `user_entry_movie_answer_storages`. 지원자의 답변 파일의 소재와 속성을 갖는 표. 기업 자산인 `entry_movie_storages`와는 별개      |
| tmp 파일               | 서명 URL로 지원자가 업로드한 위치. upload 버킷의 `temporary/{tmpFilename}`. 1일 후 자동 삭제된다                    |
| 단일 저장 API          | `user-entry-movie-answers`의 POST / PATCH / DELETE. #4109용으로 구현 완료. form·chat이 쓰는 일괄 PUT과는 별개                 |

### 플로우

지원자 측. 문항마다 확정해 저장한다. form의 일괄 PUT은 쓰지 않는다.

```mermaid
sequenceDiagram
  participant A as 지원자 브라우저
  participant S as app1-frontend(server / API)
  participant G as GCS upload bucket
  participant P as GCS 운영 bucket

  A->>S: GET /entry-movie/{stepId}（Server Component）
  S->>S: findSessionJobRouteUrlByStepAccessUid → flowStepType='entryMovie'
  S->>S: getEntryMovieQuestions(jobId, { jobRouteUrlId, answersForUserId })
  S-->>A: 문항 목록(position 순)+기존 답변(파일별 재생 URL 포함)
  A->>A: 미답변인 첫 문항 표시(전 문항 답변 완료면 마지막 문항)

  loop 문항 k
    A->>A: 촬영(MediaRecorder) 또는 동영상 파일 선택 → objectURL로 미리보기. 재촬영은 로컬의 File을 교체할 뿐
    A->>S: GET .../user-entry-movie-answers/media-upload-url?mimeType=&entryMovieQuestionId=
    S-->>A: { uploadUrl, tmpPath }
    A->>G: PUT uploadUrl(동영상 본체)
    alt PUT 실패
      A->>A: 에러 표시. 문항 k에 머무름. 다시 누르면 처음부터 재업로드
    end
    A->>S: POST .../user-entry-movie-answers(신규) 또는 PATCH .../{answerId}
    S->>S: 문항 검증 → tmp의 소유자·실제 크기 검증
    S->>P: move temporary/{tmp} → entry-movie-answers/company_id=…/user_id=…/{jobId}/{questionId}/{file}
    S->>S: user_entry_movie_answer_storages에 1행 → user_entry_movie_answers 생성 / 갱신
    S-->>A: 답변(파일별 재생 URL 포함)
    alt 저장 실패
      A->>A: 에러 표시. 문항 k에 머무름. 다시 누르면 재업로드+재저장
    end
    A->>A: objectURL을 revoke하고 File 폐기. 미리보기는 재생 URL로 전환
    A->>A: 다음 문항으로(마지막 문항이면 Route Plan의 goToNext())
  end
```

분기:

- 촬영 / 업로드의 표시 분기는 문항의 `allowVideoUploadingFlag`(true면 둘 다, false면 촬영만). iOS는 페이지 내 녹화를 쓰지 않고 `<input type="file" accept="video/*" capture="user">`로 카메라 앱을 실행한다(App0·#4109와 같음)
- 기존 답변이 있는 문항은 재생 URL로 재생을 표시한다. 다시 하기를 낼지는 `can_edit_result`로 정한다(후순위. 단계 1은 재생만)
- 필수 문항(`answerRequiredFlag`)에 답변이 없으면 「다음」을 누를 수 없다. 임의 문항은 미답변으로 넘어갈 수 있다
- 「뒤로」는 이전 문항으로. 첫 문항에서는 Route Plan의 이전 스텝으로(`useTryRoutePlanPrev`)
- 새로고침하면 문항 위치는 사라지지만, 답변은 저장돼 있으므로 미답변인 첫 문항부터 재개한다

고르지 않은 안:

- 문항마다 URL을 둔다(#4109의 `question/[questionId]`). Route Plan의 URL↔위치 동기화(`route-plan-provider.tsx:224-252`)가 pathname 단위라, 서브 경로는 동기화를 깨뜨릴 우려가 있다. 페이지 내 state로 문항을 넘긴다
- form과 같은 일괄 PUT에 동영상을 싣는다. tmp→운영 move가 transaction 밖에서 순차 실행되므로 중간에 실패하면 고아 파일이 남고, 같은 tmp 이름의 재전송에서 500이 계속된다(discussion D-5 이유)
- `recruitment-flow-session` PATCH로 스텝 완료를 DB에 기록한다. API는 있지만 기존의 어떤 스텝도 쓰지 않으므로(호출하는 곳 0건), entryMovie만 기록하면 비대칭이 된다. 다른 스텝과 마찬가지로 「저장 → `goToNext()`」로 진행한다

### 데이터

지원자의 답변 파일을 `entry_movie_storages`(기업 자산 재사용용)에서 분리하고 지원자용 스토리지를 신설한다.
`user_entry_movie_answers.video_storage_id`는 새 코드에서는 읽지도 쓰지도 않는다. 컬럼 삭제는 별도 프로젝트(DB 정리)에 맡긴다.

```mermaid
erDiagram
  users ||--o{ user_entry_movie_answers : "user_id"
  jobs ||--o{ user_entry_movie_answers : "job_id"
  entry_movie_questions ||--o{ user_entry_movie_answers : "entry_movie_question_id"
  user_entry_movie_answers ||--o{ user_entry_movie_answer_storages : "user_entry_movie_answer_id(신규. 1답변 N파일)"
  entry_movie_storages |o--o{ entry_movie_questions : "video_storage_id(문항에 첨부한 기업 측 동영상. 변경 없음)"

  users {
    varchar(191) id PK
  }
  jobs {
    varchar(191) id PK
  }
  entry_movie_questions {
    varchar(191) id PK
    bigint job_entry_movie_config_id FK
    bigint entry_movie_question_group_id FK
    text content
    text link
    int answer_type "1=VIDEO 5=IMAGE 6=DOCUMENT ..."
    int position
    int max_answer_length
    bool answer_required_flag
    bool one_shot_recording
    bool allow_video_uploading_flag
    bool accept_hashtag_flag "D-6에서 기능 폐지. 컬럼은 남김"
    bool include_resume_flag
    varchar(191) video_storage_id FK "문항 첨부 → entry_movie_storages"
    varchar(50) question_uid
    varchar(50) next_question_uid
    varchar(50) next_group_uid
    varchar(50) input_prefix
    varchar(50) input_suffix
    text disqualify_message
    timestamptz created_at
    timestamptz updated_at
    bool deleted
    timestamptz deleted_at
  }
  user_entry_movie_answers {
    varchar(191) id PK
    varchar(191) user_id FK
    varchar(191) job_id FK
    varchar(191) entry_movie_question_id FK
    text text_content
    json selected_choice_ids
    varchar(191) video_storage_id "사용 중지. 삭제는 별도 프로젝트"
    json hashtags "D-6에서 기능 폐지. 컬럼은 남김"
    timestamptz submitted_at
    timestamptz created_at
    timestamptz updated_at
    bool deleted
    timestamptz deleted_at
  }
  user_entry_movie_answer_storages {
    varchar(191) id PK "uuid"
    varchar(191) user_entry_movie_answer_id FK
    int position "0부터 시작하는 표시 순서"
    varchar(255) media_file_name "지원자가 올린 원본 파일명"
    varchar(100) media_content_type "MIME"
    bigint media_file_size "바이트. GCS의 실제 크기"
    text gcs_object_path "bucket은 환경 설정에서 가져온다"
    int video_length "초. 동영상만, 그 외는 null"
    bool silent_video_flag "기본값 false. 무음 감지는 후순위"
    varchar(50) transcoder_status "변환은 후순위. null"
    timestamptz created_at
    timestamptz updated_at
    bool deleted
    timestamptz deleted_at
  }
  entry_movie_storages {
    varchar(191) id PK
    varchar(191) company_id FK
    varchar(50) owner_type "Job / Question만 남게 됨"
    varchar(191) owner_id
    varchar(255) media_file_name
    varchar(100) media_content_type
    bigint media_file_size
    int video_length
    varchar(50) transcoder_status
    bool silent_video_flag
    text thumbnail_url
    text memo
    varchar(255) gcs_bucket_name
    text gcs_object_path
    timestamptz created_at
    timestamptz updated_at
    bool deleted
    timestamptz deleted_at
  }
```

`user_entry_movie_answer_storages`:

- index: `(user_entry_movie_answer_id)`. unique: `(user_entry_movie_answer_id, gcs_object_path)`. position에는 unique를 걸지 않는다(논리 삭제한 행과 충돌하므로)
- `gcs_bucket_name`은 갖지 않는다. 답변 파일의 버킷은 환경 설정 1개(`GCP_GCS_BUCKET_NAME`)로 충분하다
- `thumbnail_url` `memo`는 갖지 않는다
- 고르지 않은 안: 답변 ↔ storage의 중간 테이블(파일을 여러 답변에서 재사용할 때 필요. 재사용하지 않으므로 불필요), 동영상만 답변 행에 컬럼을 두기(종류별로 저장 경로가 갈림)

migration:

- `20260910000000_add_user_entry_movie_answer_storages`: 테이블 생성만. 기존 데이터의 이관·삭제는 하지 않는다
- 지원자의 답변 동영상은 운영에서 미제공(옛 entry-movie의 지원자 페이지는 운영에서 404, recruitment-flow의 form은 미디어 미대응)이므로, `video_storage_id`를 가진 기존 행은 0건으로 상정한다. Step 1 확인에서 건수를 실측하고, 있으면 취급을 별도로 정한다

`entry_movie_storages`는 컬럼을 바꾸지 않는다. 지원자의 저장 API가 쓰지 않게 되어 기업 자산(문항 첨부·인트로·엔딩·로고) 전용이 된다. 기존의 `owner_type='User'` 행은 건드리지 않는다.

GCS 경로(D-8): `buildAnswerGcsPath`를 다음으로 바꾼다. `companyId`는 `persistAnswerMedia`의 인수에 이미 있다. 기존 객체는 이전하지 않는다.

```
entry-movie-answers/company_id={companyId}/user_id={userId}/{jobId}/{entryMovieQuestionId}/{filename}
```

tmp 파일의 소유자 검증(신규):

- 서명 URL 발급 시 `tmpFilename → { userId, jobId, entryMovieQuestionId, expiresAt }`를 Redis에 기록한다(TTL은 서명 URL과 같은 2시간). `media-upload-url`에서 `entryMovieQuestionId`를 쿼리로 받는다
- 저장 시(move 전) Redis 기록과 일치하지 않으면 400. 기록이 없는(기한 만료) 경우에도 400
- move 후 GCS 객체의 `size` / `contentType`을 읽어, 지원자용 스토리지에는 그 실제 값을 저장한다. 신고값과 어긋나면 400으로 하고 move 대상을 삭제한다
- 고르지 않은 안: tmp 파일명에 userId를 심기(`isTmpFilename`의 규약을 동영상 세미나와 공유하므로 바꾸지 않음), 발급 기록을 DB 테이블로 만들기(수명이 짧은 기록이라 Redis로 충분)

### API·화면

새 엔드포인트는 만들지 않는다. 사용할 것과 변경점:

| 엔드포인트                                                                          | 용도                         | 변경                                                                                                                                                  |
| ----------------------------------------------------------------------------------- | ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `GET .../user-entry-movie-answers/media-upload-url?mimeType=&entryMovieQuestionId=` | 서명 PUT URL 발급            | `entryMovieQuestionId`를 받아 Redis에 발급 기록을 남긴다                                                                                                |
| `POST .../user-entry-movie-answers`                                                 | 답변 신규 저장               | `entry_movie_storages`가 아니라 `user_entry_movie_answer_storages`에 쓴다. tmp 소유자·실제 크기 검증 추가. GCS 경로 변경. `videoLength`를 선택적으로 받는다 |
| `PATCH .../user-entry-movie-answers/{answerId}`                                     | 교체                         | 위와 같음. 옛 행의 취급은 후순위 항목(단계 1은 재생만 하며 PATCH를 보내지 않음)                                                                                  |
| `DELETE .../user-entry-movie-answers/{answerId}`                                    | 임의 문항의 답변 취소        | 변경 없음                                                                                                                                              |
| `GET .../user-entry-movie-answers`와 문항 취득 시의 답변 동봉                       | 기존 답변 표시               | `mediaPlayUrl` 1개를 `files[]`(position 순, 각 요소에 재생 URL·MIME·파일명)로 바꾼다                                                            |
| `PUT .../user-entry-movie-answers`(일괄)                                            | form / chat용                | 동영상은 싣지 않는다. 변경 없음                                                                                                                              |
| 관리 화면 `POST / PUT /job-entry-movie-configs`                                     | 스텝에 묶인 config와 문항    | `flowStepType='entryMovie'`를 허용                                                                                                                    |

지원자 화면(app1-frontend):

| 파일                                                                                                                           | 변경                                                                                                                                                                                                                                                             |
| ------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `src/app/(entry)/entry-movie/[stepId]/page.tsx`                                                                                | `routeUrl.flowStepType`으로 분기. `form` → 기존 `EntryMovieContent`, `entryMovie` → 신규 `EntryMovieStepContent`                                                                                                                                                   |
| `src/components/contents/recruitment-flow/entry-movie-step/entry-movie-step-content.tsx`(신규)                                 | Server Component. `getEntryMovieQuestions(job.id, { jobRouteUrlId, answersForUserId })`와 `getRecruitmentFlowSteps`를 가져와 client에 넘긴다                                                                                                                       |
| `.../entry-movie-step/entry-movie-step-client.tsx`(신규)                                                                       | 1문 1페이지의 틀. `EntryFlowHeader` / `FlowStepProgress`(`watchedCount`=문항 번호, `totalCount`=문항 수)/ `FlowStepHeading` / 뒤로·도움말은 form의 `entry-movie-client.tsx:75-111`과 같은 배치                                                                     |
| `.../entry-movie-step/hooks/use-entry-movie-step.hook.ts`(신규)                                                                | 문항 위치·필수 판정·「다음」의 저장 순서(uploadMedia → saveAnswer → 다음 / 마지막 문항에서 `goToNext()`)·중복 누름 가드                                                                                                                                                |
| `.../entry-movie-step/hooks/use-entry-movie-answer.hook.ts`(#4109에서 이식)                                                    | `uploadMedia` / `saveAnswer` / `deleteAnswer`. 로컬(`REACT_APP_ENV=local`)은 업로드와 저장을 생략하고 진행만 확인할 수 있게 한다                                                                                                                         |
| `src/libs/entry-movie/media-mime.ts`(신규)                                                                                     | `File.type`을 허용 MIME으로 정규화한다. MediaRecorder의 `video/webm;codecs=vp8,opus`는 파라미터를 떼고, 빈 값이나 `video/avi`는 확장자 대응표(`types/entry-movie/answer.ts`)로 보완한다. #4109는 `file.type`을 그대로 보냈기 때문에 녹화 파일이 400이 됐다 |
| `src/components/features/entry-movie/video-answer/`(이식)                                                                      | 촬영 / 업로드 / 미리보기. `invitationCode`와 mock 스토어 의존을 제거하고 File은 컴포넌트 state에 둔다. 확정 후 objectURL을 revoke하고 재생 URL로 전환. 해시태그 관련 props·모달 호출을 제거한다                                                |
| `.../features/entry-movie/record-video-modal/`(이식, `use-video-recording.hook.ts` 포함)                                       | 조건부 마운트·unmount 시 `release()`하는 구조는 유지. 녹화 시간 상한은 두지 않는다                                                                                                                                                                                      |
| `.../features/entry-movie/upload-or-record-modal/`, `recording-tips-modal/`, `uploaded-video-preview/`, `file-upload/`(이식)   | 그대로                                                                                                                                                                                                                                                         |
| `src/libs/entry-movie/device.ts`, `video-file-validation.ts`, `file-validation.ts`(이식)                                       | 형식은 App0의 허용 범위(`.mov` `.mp4` `.avi` `.wmv` `.webm` `.3gp`). 단계 2에서 `types/`의 정의로 치환한다                                                                                                                                                  |
| `src/libs/entry-movie-answer.server.ts`                                                                                        | `persistAnswerMedia`의 저장 대상을 지원자용 스토리지로. `serializeAnswer`를 `files[]`로. tmp 검증·실제 크기 대조·GCS 경로 변경                                                                                                                                     |
| `prisma/schema.prisma`, `prisma/README.md`                                                                                     | 모델 추가와 ER 다이어그램 갱신(Company / Job / User 이외는 전 컬럼)                                                                                                                                                                                                    |
| `.env.example`                                                                                                                 | `GCP_GCS_UPLOAD_BUCKET_NAME` / `GCP_GCS_BUCKET_NAME` / `GCP_PROJECT_ID`를 추기                                                                                                                                                                                   |

이식하지 않는 것(#4109): `interview/start` `confirm` `review` `thanks` `additional-info`의 각 페이지, `interview-layout`, `question-list-drawer`, `edit-hashtags-modal`, `mock-*` 전부, `env-guard.ts`(운영에서 404로 만듦).

SQL로 스텝을 만드는 절차(관리 화면보다 먼저 지원자 화면을 쓰기 위함):

- `job_route_urls`에 `flow_step_type='entryMovie'`인 행, `job_entry_movie_configs`에 그 행에 묶인 config, `entry_movie_questions`에 `answer_type=1`인 문항을 넣는 SQL을 준비한다
- 두는 위치는 `company-settings-ops` skill의 운영 SQL을 따른다. dev에서 end-to-end를 확인하는 절차까지 적는다

관리 화면(app1 `services/web`):

| 파일                                                                                         | 변경                                                                                                                                                                                                                               | UI 변경                                                              |
| -------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| `src/types/recruitment-flow/base.ts` `ADDABLE_FLOW_STEP_TYPES`                               | `ENTRY_MOVIE`를 추가. 「v2 메뉴에는 내지 않는다」 주석을 지운다                                                                                                                                                                    | **있음**. 「스텝 추가」에 「동영상 엔트리」가 나온다               |
| `src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx`               | `case FLOW_STEP_TYPE.ENTRY_MOVIE`를 추가하고 신규 에디터를 그린다                                                                                                                                                                       | 있음. 스텝을 열면 에디터가 나온다(현재는 「후속 PR에서 구현 예정」) |
| `src/components/features/agenda/recruitment-flow-contents/entry-movie-step-content/`(신규) | form-content의 골격(행 스코프 GET / PUT, `RecruitmentFlowContentLoading`, 카드 순서 변경)을 유용. 문항 종류는 동영상만. 카드는 `form-question-card.tsx:535-554`의 「재촬영 허용」「동영상 파일 답변 허용」 토글과 필수 토글 | 있음                                                                 |
| 같은 곳의 `to-save-questions.ts` 상당                                                               | `video_record → answerType 1`, `oneShotRecording = !allowRetake`, `allowVideoUploadingFlag = allowVideoFileAnswer`, `acceptHashtagFlag = false`                                                                                    | 없음                                                                 |
| `src/libs/job-entry-movie-configs.server.ts` `ENTRY_MOVIE_CONFIG_FLOW_STEP_TYPES`            | `ENTRY_MOVIE`를 추가                                                                                                                                                                                                               | 없음                                                                 |
| `src/types/recruitment-flow/form-question.ts` / form의 종류 드롭다운                    | form에서 `video_record`와 `media`의 「동영상」을 제거한다(D-5). 저장할 수 없는데 화면에 나와 있는 상태를 없앤다                                                                                                                            | **있음**. form의 문항 종류 메뉴에서 동영상 계열이 사라진다                  |
| `prisma/schema.prisma`(app1 측 사본)                                                   | app1-frontend의 schema를 동기화                                                                                                                                                                                                    | 없음                                                                 |

관리 화면의 미리보기(지원자 화면 모양의 재현)와 답변 동영상 열람은 단계 1에서는 만들지 않는다.

infra(app2-gcp-infra):

| 환경                                               | 변경                                                                                                                              |
| -------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| development / staging / production-entry-interview | `gcs_upload`의 CORS `origin`에 지원자 호스트(`https://app.${sub_domain}` 상당)를 추가                                            |
| 위와 같음                                                 | `run-frontend`의 env에 `GCP_GCS_UPLOAD_BUCKET_NAME = module.gcs_upload.gcs_bucket`을 추가(현재는 `setup_company_web.tf`에만 있음) |

## TODO

Step은 단독으로 머지할 수 있는 단위다. 순서는 §전제의 「진행 순서」대로. 관리 화면과 지원자 화면은 같은 릴리스에 싣는다(D-9).

### Step 1: PR 1. DB. 지원자용 스토리지 테이블 추가(app1-frontend)→ PR #5444

- [x] `prisma/schema.prisma`에 `UserEntryMovieAnswerStorage`를 추가. migration `20260910000000_add_user_entry_movie_answer_storages`(테이블 생성만)
- [x] `prisma/README.md`의 ER 다이어그램 갱신(Company / Job / User 이외는 전 컬럼). `prisma/types.ts`는 Company / Job의 seed 타입뿐이므로 해당 없음
- [ ] app1(web)에 schema 동기화(`pnpm run db:setup`은 app1-frontend의 main을 참조하므로 PR 1 머지 후 관리 화면 쪽에서 수행)
- [x] 확인: `prisma validate` / `prisma generate` / type-check / 품질 게이트 통과. 로컬 DB(localhost)에 `prisma migrate deploy`로 적용 완료
- [ ] 확인: dev DB에서 `video_storage_id IS NOT NULL`인 `user_entry_movie_answers` 건수를 실측하고, 0건이 아니면 보고

### Step 2: PR 2. 지원자 화면. entryMovie 스텝의 1문 1페이지(app1-frontend)→ PR #5445

- [x] `[stepId]/page.tsx`를 `flowStepType`으로 분기하고, `EntryMovieStepContent` / `EntryMovieStepClient` / `useEntryMovieStep`을 신규 작성
- [x] #4109에서 `use-entry-movie-answer.hook.ts`, `features/entry-movie/{video-answer, record-video-modal, upload-or-record-modal, recording-tips-modal, uploaded-video-preview, file-upload}`, `libs/entry-movie/{device, video-file-validation}.ts`를 이식. mock·`invitationCode`·해시태그를 제거한다. 확정 후의 File 폐기와 재생 URL 전환을 넣는다. 허용 형식은 App0의 범위(이미지·서류용 `file-validation.ts`는 단계 3에서 이식)
- [x] 저장 API 전환: 미디어의 저장 대상을 새 테이블로. `serializeAnswer`와 문항 취득 시의 답변 동봉을 `files[]`로. `buildAnswerGcsPath`를 `company_id=` 시작으로(D-8). `video_storage_id`는 읽지도 쓰지도 않는다. 입력에 `mediaFileName`(원본 파일명)/ `videoLength`를 선택 항목으로 추가
- [x] `File.type` 정규화(`media-mime.ts`)와 로컬에서의 업로드 생략
- [ ] `.env.example`에 GCS 변수 3개를 추기(이 환경에서는 파일을 열 수 없어 미실시)
- [x] 확인: 단위 테스트 63건(step hook 17 / answer hook 12 / recording hook 7 / server 14 / MIME 7 / 확장자 10 외), 품질 게이트 통과. Storybook에서 미답변 / 촬영만·원샷 촬영 / 전 문항 답변 완료의 3가지 상태
- [ ] 확인: dev 실기기(PC Chrome 촬영, iPhone Safari의 카메라 앱 경유, 새로고침 후 재개). infra 반영 후
- [x] 로컬 확인용으로 `company2-ap`의 모집에 동영상 엔트리 스텝과 동영상 문항 2개를 SQL로 투입(로컬 DB만)

### Step 2 이후·릴리스 전: 저장 API의 검증 강화(app1-frontend, 별도 PR)

- [ ] `media-upload-url`에 `entryMovieQuestionId`를 추가하고 Redis에 발급 기록. move 전에 소유자 검증, move 후에 실제 크기·contentType 대조
- [ ] 확인: 단위 테스트(타인의 tmp 이름 → 400, 기한 만료 → 400, 신고 크기 불일치 → 400이면서 운영 객체 삭제)

### infra: 지원자 origin에서의 서명 PUT을 통과시키기(app2-gcp-infra, 병행)

- [ ] `environments/development/main.tf`의 `gcs_upload` CORS에 지원자 호스트를 추가. `run-frontend`의 env에 `GCP_GCS_UPLOAD_BUCKET_NAME`을 추가
- [ ] staging / production-entry-interview에도 같은 변경(apply는 릴리스일에 맞춘다)
- [ ] 확인: dev의 지원자 호스트에서 `media-upload-url`이 200을 반환하고, 반환된 URL로 브라우저에서 PUT해 200이 되는 것(preflight 포함). curl과 실제 브라우저 양쪽

### Step 3: PR 3. 관리 화면. 동영상 엔트리 스텝과 에디터(app1 `services/web`)

- [ ] `ADDABLE_FLOW_STEP_TYPES`에 `ENTRY_MOVIE`, `recruitment-flow-content.tsx`에 case 추가, `ENTRY_MOVIE_CONFIG_FLOW_STEP_TYPES`에 `ENTRY_MOVIE`(**UI 변경: 「스텝 추가」에 「동영상 엔트리」**)
- [ ] `entry-movie-step-content/` 에디터 신규. 문항 종류는 동영상만. 재촬영 / 동영상 파일 답변 / 필수 토글. 저장 시 `answerType=1`과 2개 플래그를 보낸다
- [ ] form의 문항 종류에서 `video_record`와 `media`의 「동영상」을 제거(**UI 변경: form 메뉴에서 동영상 계열이 사라짐**)
- [ ] 기업 측 라이브러리의 GCS 경로(현재 `entry-movie/{companyCode}/{storageId}/{filename}`)를 `company_id` 시작으로 바꿀지 확인하고, 바꾼다면 같은 PR에 포함한다. 기존 객체는 이전하지 않는다
- [ ] 확인: 저장 변환의 단위 테스트(왕복에서 kind와 플래그 일치). dev에서 「동영상 엔트리」 스텝 추가 → 문항 2개 저장 → 다시 열어 같은 설정으로 나오는 것 → 지원자 측 Step 2 화면에 2문항이 나오는 것

### Step 4: SQL로 스텝을 만드는 절차(관리 화면이 나오기 전까지의 dev 확인용)

- [ ] `job_route_urls`(entryMovie)·`job_entry_movie_configs`(행 바인딩)·`entry_movie_questions`(동영상 2문항: 촬영만 / 둘 다)를 만드는 SQL과 되돌리는 SQL을 준비한다. 로컬에서 쓴 절차를 dev용으로 다듬는다
- [ ] 확인: dev의 모집 1건에 SQL로 넣고, 지원자 화면에서 2문항의 촬영·업로드·저장·다음 스텝 전환이 통과하는 것. 스텝 제목과 카운터에 동영상 엔트리가 나오는 것

### Step 5: 동일 릴리스의 결합 확인

- [ ] dev에서 관리 화면 → 지원자의 end-to-end 확인(촬영만·둘 다·필수 / 임의 조합)
- [ ] 실측: Android 중급 기종에서 10분 촬영, iPhone Safari에서 450MB MOV 선택, 상향 1.4Mbps 제한에서 200MB 업로드. 실패 시의 표시와 재시도
- [ ] release 브랜치로 향하는 app1 / app1-frontend의 PR을 같은 날에 맞춘다. infra의 staging / production apply를 릴리스 절차에 포함한다

### Step 6: 세부(후순위 항목. 착수 시 설계를 이 파일에 추기)

- [ ] 저장 후 다시 하기(`can_edit_result`)와 옛 파일의 취급
- [ ] 변환(mov / webm → mp4)과 재생 호환
- [ ] 무음 감지
- [ ] 관리 화면에서의 답변 동영상 열람
- [ ] iOS의 페이지 내 녹화 재검토
- [ ] 허용 형식의 세세한 정리(D-3. `types/`에 정의를 모으고, 지원자 UI는 `file.type`으로 판정)

### 단계 3: 사진·서류

- [ ] 사진·서류를 둘 위치(entryMovie 스텝인가 form인가)를 discussion에 안건으로 올린 뒤 착수
- [ ] 서류의 「파일 추가」(최대 개수까지)와 사진 화면. #4109의 `image-answer` / `document-answer`를 이식. DB는 Step 1에서 N건 대응 완료

## 참조

- 지원자 페이지의 종류 수용: `src/app/(entry)/entry-movie/[stepId]/page.tsx:16-22`
- form 고정 하드코딩: `src/components/contents/recruitment-flow/entry-movie/entry-movie-content.tsx:39-43`
- 문항 취득(스텝 바인딩 해석): `src/libs/entry-movie-question.server.ts:96-118`, `:137-190`
- Route Plan의 전환: `src/app/providers/route-plan-provider.tsx:158-185`, `src/hooks/use-try-route-plan.hook.ts:14-46`, `src/components/contents/controller/next/hooks/use-next-controller.hook.ts:46-113`
- 스텝 제목·진척의 공통 부품: `src/hooks/use-flow-step-position.hook.ts`, `src/components/shared/recruitment-flow/flow-step-progress/flow-step-progress.tsx:3-14`
- 단일 저장 API·storage 쓰기·tmp 검증: `src/libs/entry-movie-answer.server.ts:128-136`, `:412-447`, `:585-701`, `src/libs/gcs.server.ts:21`, `:29-35`, `:70-99`
- 기존 모델: `prisma/schema.prisma`의 `EntryMovieStorage`(`:1156`), `EntryMovieQuestion`(`:1346`), `UserEntryMovieAnswer`(`:1406`)
- #4109의 이식 원본(`origin/feature/entry-movie` 51ec81fe3): `src/components/contents/entry-movie/interview-question/entry-movie-interview-question.tsx:149-180`, `.../hooks/use-entry-movie-answer.hook.ts:52-119`, `src/components/features/entry-movie/**`, `src/libs/entry-movie/{device,file-validation,video-file-validation}.ts`, `entry-movie-file-upload.tsx:41-45`(iOS의 `capture`)
- App0(원전): `packages/candidate/src/scripts/pages/Interview/QuestionPage/index.tsx:168,189-200`(촬영 / 업로드 표시 분기), `VideoAnswer/index.tsx:78-90`(iOS는 카메라 앱), `VideoAnswer/parts/RecordVideoModal/Timer.tsx`(경과 표시만)
- 관리 화면(app1 `services/web`, 2026-09-10 시점의 행 번호): `src/types/recruitment-flow/base.ts:63-72`, `src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:42-61`, `src/libs/job-entry-movie-configs.server.ts:51-65`, `.../form-content/form-question-card.tsx:535-554`, `.../form-content/to-save-questions.ts:6-14`, `.../form-content/hooks/use-form-questions.hook.ts:159-250`
- infra(app2-gcp-infra): `environments/development/main.tf`의 `gcs_upload`(CORS), `environments/*/setup_company_web.tf`의 `GCP_GCS_UPLOAD_BUCKET_NAME`
