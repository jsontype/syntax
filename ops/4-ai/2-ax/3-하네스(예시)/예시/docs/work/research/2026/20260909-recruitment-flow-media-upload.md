# 채용 플로 지원자 미디어 업로드 조사

작성일: 2026-09-09
최종 갱신: 2026-09-09
상태: 진행 중

## 이 파일의 역할

agenda v2(recruitment-flow)의 미디어 설문(동영상 / 사진 / 서류)에 대해
**어느 설정이 어느 계층에서 끊겨 있는지** 특정하고, discussion에서 결정할 논점의 재료를 모은다.

- 하류: `discussion/2026/20260909-recruitment-flow-media-upload.md`
- 관련: app1-frontend PR #4109(머지되지 않은 지원자 화면 구현)

## 목적과 범위

대상은 채용 플로의 폼 스텝에 두는 미디어 설문. 하나의 설정이
**관리 화면 → DB → 업로드 API → 지원자 UI**의 4개 계층을 어디까지 통과하는지 본다.

조사 시점:

- `app1-frontend` `origin/main` `94d8488ef`
- `app1` `origin/main` `ef640695`
- `app1-frontend` `origin/feature/entry-movie` `51ec81fe3`(머지되지 않음)
- 커밋하지 않은 작업 브랜치의 변경은 포함하지 않는다

대상 외: AI 면접으로의 인계, 해석 로직, 동영상 세미나(`movie_infos` 계열),
지원자 제출 서류 수집 요건이 다루는 서류 전용 테이블.

## 결론

- 설정은 4개 계층에서 **각각 따로 하드코딩되어 있어 연결되지 않는다**. DB를 거쳐 지원자 UI까지 전달되는 것은
  「재촬영 허용」「동영상 파일 답변 허용」 두 가지뿐이다(§1).
- 지원자 UI는 제한값과 주의 문구를 **하드코딩**하고 있다. 관리 화면에서 최대 크기를 2MB로 해도
  지원자에게는 「500MB 이내입니다」라고 표시된다(§1).
- 허용 형식은 세 계열이 서로 어긋난다. 지원자 UI를 통과해도 업로드 API가 400을 반환하는 형식이 남는다(§2).
- DB는 설문 1개에 파일 1개. 관리 화면의 「파일 최대 개수」는 기본값이 2라서 받아들이는 개수가 일치하지 않는다(§3).
- 관리 화면은 미디어 설문을 저장할 수 없고, 저장된 것을 열면 종류가 바뀌어 편집할 수 없다(§4).
- 지원자 UI의 구현 자체는 `feature/entry-movie`에 갖춰져 있다(§6).

## 사실

### 1. 설정의 연결 상황

관리 화면에서 설정한 값이 지원자 화면까지 전달되려면 다음 4개를 순서대로 통과해야 한다.

| 열 | 의미 |
|---|---|
| 관리 화면 | 채용 플로 편집 화면의 폼 스텝에서 그 설정을 입력할 수 있는가 |
| DB | `entry_movie_questions`에 저장할 컬럼이 있는가 |
| 업로드 API | 지원자가 올린 파일을 받는 서버 측(app1-frontend의 API Route / `*.server.ts`)이 그 설정을 보고 거부하는가 |
| 지원자 UI | 설문의 설정값을 받아 표시·동작에 반영하는가 |

| 설정 항목 | 관리 화면 | DB | 업로드 API | 지원자 UI(#4109) |
|---|---|---|---|---|
| 재촬영 허용 | 토글 | `one_shot_recording` | 검증하지 않는 항목 | `isRetryable`로 받음 ✅ |
| 동영상 파일 답변 허용 | 토글 | `allow_video_uploading_flag` | 검증하지 않는 항목 | `isUploadable`로 받음 ✅ |
| 최대 파일 크기 | 셀렉트 1/2/5/10MB(기본 2) | **컬럼 없음** | **설문별로 보지 않고** 500MB 일률로 거부 | **고정**(동영상 500 / 이미지 10 / 서류 20MB) |
| 허용 파일 형식 | 「특정 형식만 허용」 토글만 있음(**형식을 고를 수 없음**) | **컬럼 없음** | **설문별로 보지 않고** MIME 6종으로 거부 | **고정** 확장자 목록 |
| 파일 최대 개수 | 셀렉트 1~5(기본 2) | 단일 컬럼이라 1건(§3) | 검증하지 않는 항목 | **props 없음**. 항상 1건 |
| 자유 기술 병기 | 「자유 기술란 표시」 토글 | **컬럼 없음** | 미디어 설문의 `textContent`를 **거부한다** | `maxAnswerLength > 0`으로 판정 |
| 해시태그 | **설정 없음** | `accept_hashtag_flag` | 검증하지 않는 항목 | `acceptsHashtags`로 받음 |
| 답변 방법(사진 / 동영상) | 셀렉트 | `answer_type`(IMAGE=5 / VIDEO=1) | **설문 종류와 MIME의 정합성을 보지 않음** | `answerType`으로 분기 |

근거:

- 관리 화면의 각 설정 — `services/web/src/components/features/agenda/recruitment-flow-contents/form-content/form-question-card.tsx:77` 이후, 기본값은 같은 디렉터리의 `form-question.ts`
- 해시태그 설정이 recruitment-flow에 없는 것 — `services/web/src/types/recruitment-flow/`에서 hashtag라는 단어가 검색되지 않는다. 구 entry-movie 관리 화면에는 토글이 있다(`contents/entry-movie/job-edit/entry-movie-question-card.tsx:357`)
- DB 컬럼 — `prisma/schema.prisma:1346`(`EntryMovieQuestion`)
- 업로드 API의 크기 상한 — `src/libs/entry-movie-answer.server.ts:31`(`MAX_MEDIA_FILE_SIZE = 500MB`·종류별로 나누지 않음)
- 업로드 API가 미디어 설문의 `textContent`를 거부 — 같은 파일 `:336`
- 지원자 UI의 고정값 — `src/libs/entry-movie/file-validation.ts` / `video-file-validation.ts`(App0의 상수를 크기까지 그대로 이식)
- 자유 기술 판정 — `src/components/features/entry-movie/image-answer/entry-movie-image-answer.tsx:49`(`isEnabledFreeText = maxAnswerLength > 0`)

지원자 UI는 **주의 문구도 고정 문구**라서 관리 화면의 설정을 반영하지 않는다.

```
동영상의 최대 용량은 500MB 이내입니다.(1분당 100MB)
업로드 가능한 확장자는 mov, mp4, avi, wmv, webm, 3gp입니다.
```

(`src/components/features/entry-movie/video-answer/entry-movie-video-answer.tsx:175` 부근,
`.../document-answer/entry-movie-document-answer.tsx:61`)

### 2. 허용 형식은 세 계열이 서로 어긋난다

| | 동영상 | 이미지 | 서류 |
|---|---|---|---|
| 업로드 API(현행 main) | `.mp4` `.webm` `.mov` | `.jpg` `.jpeg` `.png` | `.pdf` |
| 지원자 UI(#4109) | `.mov` `.mp4` `.avi` `.wmv` `.webm` `.3gp` | `.png` `.jpg` `.jpeg` `.gif` `.heic` | `.txt` `.pdf` `.doc` `.docx` `.xls` `.xlsx` `.ppt` `.pptx` |
| 이전 원본 App0 | 지원자 UI와 같음(이 상수의 이식 원본). 서버 측도 `video/*` 와일드카드로 넓음 | `.png` `.jpg` `.gif` `.jpeg` `.heic` | 화면 측은 8종. 서버 측 allowlist에 `application/pdf`와 Office 계열은 없음 |

- 검증 축도 다르다. **업로드 API는 MIME 문자열, 지원자 UI는 확장자와 바이트 크기**로 판정한다
- 그대로 연결하면 지원자 UI를 통과해도 업로드 API가 400을 반환하는 것은
  `.avi` `.wmv` `.3gp` / `.gif` `.heic` / `.pdf` 이외의 서류 전부
- 촬영 출력인 `video/webm`과 `.mov`(`video/quicktime`)는 API 허용 범위 안이다. **촬영 경로는 현재 상태로도 통과한다**
- API의 6종은 범위를 좁히려는 판단이 아니라 **동영상 세미나용 상수의 유용**이다. 커밋 `de8303a57`(2026-06-12)의 diff에서
  `ALLOWED_VIDEO_MIME_TYPES`(동영상 3종·`src/types/video-upload.ts:6`)의 import를 빼고
  이미지 2종과 PDF를 추가했다. 500MB도 `MAX_VIDEO_FILE_SIZE`를 이어받은 것이다.
  커밋 메시지·PR 본문·주석에 이유는 적혀 있지 않다
- API는 `answerType`과 MIME의 정합성을 보지 않는다. VIDEO 설문에 `application/pdf`를 저장할 수 있다

근거: `src/types/entry-movie/answer.ts:13` / `src/libs/entry-movie/{file,video-file}-validation.ts`(`feature/entry-movie`) /
`app0-v1-headquarter/src/APP0_Frontend/packages/core/src/scripts/constants/Validation.ts` /
`app0-v1-headquarter/src/APP0_Server/app/models/storage.rb:88`

### 3. 설문 1개에 파일 1개

- `UserEntryMovieAnswer.videoStorageId`는 단일 컬럼(`prisma/schema.prisma:1406`)
- `@@unique([userId, jobId, entryMovieQuestionId, deleted])`가 있어서
  「파일 1개에 1행」으로 행을 늘리는 우회도 할 수 없다
- 한편 GCS 경로에는 여러 개를 둘 수 있다. `{filename}`이 `YYYYMMDDHHMMSSssssss_{uuid}`에서 나와 유일하다
  (`src/libs/entry-movie-answer.server.ts:206` / `src/libs/gcs.server.ts:47`). 다만 순서나 현재 유효 여부 정보는 갖지 않는다
- 덮어쓸 때는 새 `EntryMovieStorage`를 만들고 **이전 storage와 이전 객체는 건드리지 않는다**
  (같은 파일의 `updateUserEntryMovieAnswer`. 주석 「이전 storage는 건드리지 않는다(이력 유지)」).
  이미 설문 1개의 디렉터리 아래에 객체 여러 개가 쌓여 있다
- 원래 파일명은 저장되지 않는다. `mediaFileName`은 tmp 이름의 확장자를 바꾼 값이다

### 4. 관리 화면은 미디어 설문을 저장할 수 없다

- 저장 대응표 `SAVABLE_KIND_TO_ANSWER_TYPE`이 7종뿐이라 `file` / `media` / `video_record`를 포함하지 않는다
  (`.../form-content/to-save-questions.ts:6`)
- 미지원 종류가 1건이라도 있으면 저장을 중단하고 「저장을 지원하지 않는 질문 형식이 포함되어 있습니다」를 표시한다
  (`.../form-content/form-content.tsx:64`)
- GET의 역매핑이 `video` / `image` / `resume`을 `default: 'message'`로 떨어뜨린다
  (`.../form-content/to-sections.ts:5`). 저장된 미디어 설문은 「질문만(답변 없음)」으로 표시되고,
  그대로 저장하면 위 블록에 걸린다 = **한번 DB에 들어가면 편집 불가**
- 저장 hook은 `oneShotRecording` / `allowVideoUploadingFlag` / `acceptHashtagFlag`를 항상 `false`로 보낸다
  (`.../form-content/hooks/use-form-questions.hook.ts:168`)
- 저장 API 측은 전체 11종의 answerType과 플래그 묶음을 받는다(`services/web/src/libs/job-entry-movie-configs.server.ts:31` / `:84`)
- 설문의 첨부 미디어를 다루는 `shared/media-add-modal`은 `objectURL`만 반환하는 mock
  (`services/web/src/components/shared/media-add-modal/media-add-modal.tsx:47`)
- 지원자 화면이 어떻게 보이는지의 미리보기는 구현되어 있다. 설문 카드 안의 `FormAnswerPreview`가
  `media` / `video_record` / `file` case를 갖고, 「파일 선택」 버튼과 안내 문구
  (`file`은 「파일 최대 개수: N」, `media`에서 `showFreeText`이면 자유 기술란)를 표시한다
  (`.../form-content/form-question-card.tsx:131` / `:149` / `:163`).
  첨부 미디어 표시는 `shared/media-preview`가 `<img>` / `<video>`로 처리한다
  (`services/web/src/components/shared/media-preview/media-preview.tsx:16` / `:24`).
  구 entry-movie 관리 화면의 별도 모달(`entry-movie-preview-modal`)과는 형태가 다르며, 편집 카드 안의 인라인 표시다

### 5. 지원자 화면은 미디어 설문을 렌더링할 수 없다

- `deriveFieldKind()`가 다루는 것은 6종이고, VIDEO / IMAGE / DOCUMENT는 `default: return 'text'`로 떨어진다
  (`src/components/contents/recruitment-flow/entry-movie/hooks/use-work-info-form.hook.ts:208`)
  = 동영상 설문이 텍스트 입력란으로 표시된다
- `FieldKind`의 union(`src/types/company2-ap/work-info-form.ts:52`)과 렌더링 측 switch
  (`.../components/work-info-field/work-info-field.tsx:195` 이후)에 미디어가 없다
- `AnswerValue`에 파일 / 업로드 완료 실체를 위한 분기가 없다(같은 파일 `:41`)
- `contents/recruitment-flow`와 `features/recruitment-flow` 아래에서
  `type="file"` / `MediaRecorder` / `getUserMedia` 검색 결과는 0건
- 서명 URL 발급 API·tmp → GCS move·답변 저장은 구현되어 있지만, **서명 URL API를 호출하는 곳은 0건**

### 6. 머지되지 않은 지원자 UI 구현(`feature/entry-movie`)

PR #4109(OPEN·main보다 3,538커밋 behind인 diverged). 하위 PR 19개가 머지되어 실제 DB / GCS 연결까지 들어가 있다.

- 설문 1건으로 완결되는 부품이라 페이지 전체 레이아웃에 의존하지 않는다
  (`company1-component`의 `Button` / `Icon`을 쓰는 세로 쌓기 블록)
- 동영상: 답변 컴포넌트·촬영 모달(`getUserMedia` + `MediaRecorder`·6단계·출력 `video/webm`)·
  촬영 또는 업로드 선택 모달·업로드 후 미리보기·촬영 요령·숨김 파일 input·해시태그 편집 모달
- 이미지·서류: 각각 답변 컴포넌트 1개
- 업로드는 main의 API를 그대로 쓴다(서명 URL 취득 → GCS에 PUT → 미디어 필드 3개를 답변 저장에 실음)
- iOS는 `isEntryMovieRecordingSupported()`가 false를 반환해, 모달을 거치지 않고 파일 선택으로 유도한다
  （`src/libs/entry-movie/device.ts`）
- 의존하는 `src/utils/media-recorder.ts`는 main에 존재한다
- 구성은 설문 1개에 1페이지이고 답변마다 POST / PATCH한다(현행 폼은 1페이지에 전체 설문·일괄 PUT)
- 여백과 폰트는 1페이지 1문항을 전제로 직접 작성되어 있어(`my-4` `mb-8` `style={{ fontSize: 12 }}` 등)
  recruitment-flow의 `typography-*` 표기법과 맞지 않는다
- 동영상 실체의 미리보기는 `mock-video-store`의 인메모리 보관
- main 이력에 `src/components/contents/entry-movie/`와 `src/app/(entry)/entry-movie/interview/`는 존재하지 않는다

### 7. `flowStepType = 'entryMovie'` 스텝에는 화면이 없다

- `FLOW_STEP_TYPE`에 `entryMovie`가 있다(`src/types/recruitment-flow.ts:5`)
- 라우트 `src/app/(entry)/entry-movie/[stepId]/page.tsx`는 `form`과 `entryMovie`를 모두 허용한다
- `EntryMovieContent`는 `flowStepType: FLOW_STEP_TYPE.form`을 하드코딩해 설문을 가져온다
  （`src/components/contents/recruitment-flow/entry-movie/entry-movie-content.tsx:40`）

## 미확인 사항

- 지원자 UI의 여백·타이포그래피를 recruitment-flow의 폼에 맞출 때의 기준. 해당 디자인이 `docs/`에 보이지 않는다
  (가까운 것은 `docs/requirements/20260107_resume-upload-and-applicant-summary.md`). 디자인 담당자에게 확인이 필요하다
- iOS Safari에서 `accept`를 `image/jpeg,image/png`로 좁혔을 때 HEIC가 JPEG로 변환되는지(실기기 확인이 필요하다)

## 참조

- `app1-frontend`: `src/libs/entry-movie-answer.server.ts` / `src/types/entry-movie/{answer,question}.ts` /
  `src/types/company2-ap/work-info-form.ts` / `src/components/contents/recruitment-flow/entry-movie/` /
  `src/libs/gcs.server.ts` / `prisma/schema.prisma`
- `app1`: `services/web/src/components/features/agenda/recruitment-flow-contents/form-content/` /
  `services/web/src/components/contents/entry-movie/job-edit/` /
  `services/web/src/libs/job-entry-movie-configs.server.ts` /
  `services/web/src/types/recruitment-flow/form-question.ts`
- `app0-v1-headquarter`: `.../packages/core/src/scripts/constants/Validation.ts` /
  `.../APP0_Server/app/models/storage.rb`
- https://github.com/company1/app1-frontend/pull/4109
- MIME allowlist의 출처: `git show de8303a57`(app1-frontend)
