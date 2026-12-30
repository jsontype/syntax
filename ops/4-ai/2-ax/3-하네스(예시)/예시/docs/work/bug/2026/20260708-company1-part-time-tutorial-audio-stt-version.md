# company1 아르바이트·파트타임 면접 데모: 튜토리얼 인사 음성 404 & STT v1 미적용

## 0. 사실 정리

- **보고 URL**: `https://app.entry-interview.app0.example/?company_code=company1&job_code=company1-925aa708-cd66-4fbb-adf0-11e559c6cc77&interview_scene=part_time&interview_url=/interview-forms/company1-part-time-trial-v1`
- **환경**: production(entry-interview / app0 브랜드)
- **설정 패턴**: `interview_url`을 쿼리 파라미터로 덮어씀(`allowQueryOverride=true` 상당)
- **보고 내용(원문)**:
  1. 튜토리얼에서 VH의 인사가 나오지 않음
     ```
     Failed to load resource: the server responded with a status of 404
     Error fetching audio buffers: Error: Failed to load audio: /audios/female-part-time/greeting-tutorial.wav
     Error processing speech request: Error: Failed to load audio: /audios/female-part-time/greeting-tutorial.wav
     ```
  2. 면접 중 음성 인식이 stt v1으로 되어 있지 않음

## 1. 결론

두 가지 모두 런타임 이상이 아니라, **음성 에셋 준비 누락**과 **STT 버전이 URL 쿼리 이외에서는 이어받아지지 않는 설계**에서 비롯한다. 둘 다 해당 데모 URL 고유의 환경 의존 결함이 아니라, `interview_scene=part_time` 계열에서 항상 재현되는 설계 공백이다.

## 2. 근본 원인

### 2-1. 튜토리얼 인사 음성 404

- `src/types/interviewers.ts:457` `getGreetingUrls()`는 `sceneType === 'tutorial'`인 경우 폴백 없이 `${basePath}/greeting-tutorial.wav`를 직접 참조한다.
- part-time 계열 interviewer의 `audioPath`는 `/audios/female-part-time`(`interviewers.ts:262`) / `/audios/male-part-time`(`:273`).
- 실제 파일을 비교하면 part-time 계열 디렉터리에는 `greeting.wav`만 수록되어 있다.

  | 디렉터리 | 수록 파일 |
  |---|---|
  | `public/audios/female/` | greeting.wav, greeting1/2.wav, greeting-name-only.wav, **greeting-tutorial.wav**, continue1/2.wav, fillers1/2/3.wav |
  | `public/audios/female-career/` | greeting.wav, **greeting-tutorial.wav** |
  | `public/audios/female-part-time/` | greeting.wav만 |
  | `public/audios/male-part-time/` | greeting.wav만 |

- → part-time 계열 interviewer로 튜토리얼 화면에 도달하면 반드시 404가 된다. 마찬가지로 `continue*.wav`/`fillers*.wav`/`greeting-name-only.wav` 등이 요청되는 장면에서도 같은 404가 발생할 가능성이 높다(미검증).

### 2-2. STT v1이 적용되지 않음

- sttVersion 결정은 `src/types/stt-version.ts`에서 완결되는 독립 로직으로, `interview_scene`/job 설정/`allowQueryOverride`의 Cookie→Job→Env→Defaults 우선순위(`use-interview-config.ts`가 다루는 것은 `interviewScene`/`interviewUrl` 2개 값뿐)와는 **다른 경로**다.
- 우선순위(`stt-version.ts:80-88`): 쿼리 `stt_ver`(`v1`|`v2`) → 레거시 `stt=1` → 환경 변수 `NEXT_PUBLIC_STT_VER` → 미지정이면 **null(VAD = 브라우저의 Web Speech API 사용, STT v1/v2 어느 쪽도 아님)**.
- `src/app/interview/trial-part-time/[sessionId]/page.tsx:16,33`도 다른 장면과 동일한 패턴으로, `sttVersion !== null`이면 `InterviewScreenV1STT`, `null`이면 `InterviewScreenV1VAD`를 선택할 뿐이며 `part_time` 고유의 분기는 없다.
- 보고 URL에는 `stt_ver`/`stt` 어느 쿼리도 붙어 있지 않다. 따라서 실제 동작은 해당 Cloud Run 리비전의 `NEXT_PUBLIC_STT_VER` 값에 좌우된다. `cloudbuild/web.yaml:20`의 빌드 변수 기본값은 빈 문자열이다(주석상으로는 「비어 있으면 VAD」인데, 이는 「STT v1 WebSocket이 아니라 VAD를 사용한다」는 의미이며, 보고의 「stt v1으로 되어 있지 않다」는 체감과 정합한다).
- `company1-part-time-trial-v1`의 config(`src/configs/interview-forms/configs/company1-part-time-trial-v1.config.ts`)는 설문 폼 정의(`QuestionGroupConfig`)이며 STT를 제어하는 필드는 없다. DB `Job` 모델(`prisma/schema.prisma`)에도 `stt_version`에 상당하는 컬럼은 없고, `docs/requirements/20260427_stt-version-query-parameter.md`에도 「DB 컬럼 추가는 Phase 3 이후에 검토, 현재는 미채택」이라고 명시되어 있다.

## 3. 수정 방침(안)

1. **음성 에셋**: `female-part-time` / `male-part-time`에 `greeting-tutorial.wav`를 포함한 부족 음성 일체(`greeting-name-only.wav`, `greeting1/2.wav`, `continue1/2.wav`, `fillers1/2/3.wav` 등 다른 페르소나와의 차이분)를 추가로 수록한다. 항구 대응으로는 전체 페르소나×전체 장면의 음성 세트 재고 조사가 필요하다.
2. **STT 버전**:
   - 단기: 데모 배포 URL에 `stt_ver=v1`을 명시적으로 붙이는 운용으로 v1을 강제할 수 있다.
   - 항구 대응이 필요하면, job/interview_scene 단위로 sttVersion 기본값을 지정할 수 있는 구조(요건 문서에서 Phase 3 이후 검토로 되어 있는 DB 컬럼 추가)를 별도로 검토한다.

## 4. 관련 파일

- `src/types/interviewers.ts:262,273,446-475`(음성 경로 해석·`getGreetingUrls`)
- `public/audios/female-part-time/`, `public/audios/male-part-time/`(음성 에셋 미준비)
- `src/types/stt-version.ts:53-97`(sttVersion 결정 로직)
- `src/app/interview/trial-part-time/[sessionId]/page.tsx:16,33`
- `src/hooks/use-interview-config.ts` / `src/libs/interview-config.ts`(interviewScene/interviewUrl의 우선순위 로직. sttVersion이 대상 밖이라는 근거)
- `src/configs/interview-forms/configs/company1-part-time-trial-v1.config.ts`
- `prisma/schema.prisma`(Job 모델, `stt_version` 컬럼은 없음)
- `docs/requirements/20260427_stt-version-query-parameter.md`
- `cloudbuild/web.yaml:19-20`

## 5. 미해명 사항

- 해당 Cloud Run 리비전(entry-interview / app0 production)의 실제 `NEXT_PUBLIC_STT_VER` 값은 저장소에서는 확인할 수 없다(GCP 콘솔/Cloud Build 트리거 설정 쪽에서 확인 필요). 보고의 「v1으로 되어 있지 않다」가 VAD인지 v2인지는 이 값에 달려 있다.
- male-part-time 쪽에서도 같은 404가 발생하는지(이번 보고는 female-part-time만 확인)는 미검증.
