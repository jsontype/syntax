# 튜토리얼 면접 서버 STT 고정화 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 데스크톱판 튜토리얼 면접의 음성 인식을 Web Speech API + VAD에서 서버 STT(WebSocket) 고정으로 변경한다.

**Architecture:** `v1/stt/interview-screen.tsx`의 배선을 레퍼런스로 삼아, `tutorial-screen/` 하위만 변경(통상 면접 화면의 파일은 일절 건드리지 않음). `useSpeechToText` 훅은 화면 로컬 복제라는 기존 관습에 따라 `tutorial-screen/hooks/`로 복사한다.

**Tech Stack:** Next.js 14 / React / Vitest / Google STT (WebSocket `/ws/speech_recognition/stream`)

**설계서:** `docs/requirements/20260611_tutorial-stt-default.md`

**변경 파일 목록:**
- Create: `src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts`(v1/stt에서 복사)
- Create: `src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.test.ts`(v1/stt에서 복사)
- Modify: `src/components/contents/tutorial-screen/tutorial-screen.tsx`
- Modify: `src/app/interview/tutorial/[sessionId]/page.tsx`
- Delete: `src/components/contents/tutorial-screen/hooks/use-voice-to-text.hook.ts`
- Delete: `src/components/contents/tutorial-screen/hooks/use-voice-to-text.test.ts`

---

### Task 1: 브랜치 작성

- [ ] **Step 1: origin/main에서 작업 브랜치를 작성**

```bash
git fetch origin main -q
git checkout -b feature/tutorial-stt-default origin/main
```

설계서 `docs/requirements/20260611_tutorial-stt-default.md`는 미커밋 상태의 워킹 트리에 있으므로, 브랜치를 전환한 뒤에도 그대로 남는다.

---

### Task 2: STT 훅의 복사와 기존 테스트 확인

**Files:**
- Create: `src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts`
- Create: `src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.test.ts`

- [ ] **Step 1: v1/stt에서 훅과 테스트를 복사**

```bash
cp src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts \
   src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts
cp src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.test.ts \
   src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.test.ts
```

훅 안의 import는 모두 `@/` 절대 경로(`@/utils/log`, `@/hooks/use-media-stream`, `@/types/stt-version`, `@/utils/transcript-correction`), 테스트의 import는 `./use-speech-to-text.hook` 상대 경로이므로, 복사만으로 동작한다. **파일 내용은 고치지 않는다.**

- [ ] **Step 2: 복사한 테스트가 통과하는 것을 확인**

Run: `npm run test -- src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.test.ts`
Expected: PASS(v1/stt 쪽과 동일한 내용이므로)

- [ ] **Step 3: 커밋**

```bash
git add src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts \
        src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.test.ts
git commit -m "feat(tutorial): 서버 STT용 useSpeechToText 훅을 tutorial-screen에 추가"
```

---

### Task 3: TutorialScreen의 인식 경로 치환

**Files:**
- Modify: `src/components/contents/tutorial-screen/tutorial-screen.tsx`

레퍼런스 구현: `src/components/contents/interview-screen/v1/stt/interview-screen.tsx`(hook 호출은 L437-441, VideoBox는 L807-809)

- [ ] **Step 1: import 교체(L11, L26 부근)**

변경 전:
```typescript
import { InterviewVideoBox } from '@/components/features/interview-video-box';
```
변경 후:
```typescript
import { InterviewVideoBoxWithoutVad } from '@/components/features/interview-video-box-without-vad';
```

변경 전:
```typescript
import { useVoiceToText } from './hooks/use-voice-to-text.hook';
```
변경 후:
```typescript
import { useSpeechToText } from './hooks/use-speech-to-text.hook';
import type { SttVersion } from '@/types/stt-version';
```

- [ ] **Step 2: Props에 sttVersion 추가(L61-75의 type Props와 L87-101의 구조 분해 할당)**

`type Props`의 `ttsVersion?: TtsVersion;` 다음 행에 추가:
```typescript
  /** STT 버전. 튜토리얼은 항상 서버 STT. @default 'v1' */
  sttVersion?: SttVersion;
```

컴포넌트의 구조 분해 할당의 `ttsVersion = 'v1',` 다음 행에 추가:
```typescript
  sttVersion = 'v1',
```

- [ ] **Step 3: useVoiceToText 호출 블록 삭제(L267-271)**

아래 블록을 **삭제**한다(후속 Step 4에서 콜백 정의 뒤에 다시 배치하기 위해):
```typescript
  // ------------------------------------------------------------
  // 음성 인식을 수행해 사용자의 발화 내용을 전사한다
  // ------------------------------------------------------------
  const { userVoiceMessage, clearUserMessage, transcripting, startVoiceToText, stopVoiceToText } =
    useVoiceToText(language);
```

- [ ] **Step 4: clearUserMessage / userVoiceMessage에 의존하는 블록을 이동하기 위해 삭제(L298-314 상당)**

아래 2개 블록을 **일단 삭제**한다(Step 5에서 hook 호출 뒤에 다시 배치):

```typescript
  const handleTurnChange = useCallback(() => {
    clearUserMessage();
    onTurnEnd();

    // 다시 리프레시
    handleTurnRefresh();
    sendMessageRef.current = '';

    turnRef.current = turnRef.current + 1;
  }, [clearUserMessage, onTurnEnd, handleTurnRefresh]);
```

```typescript
  useEffect(() => {
    if (!isStartRef.current) return;
    if (!userVoiceMessage) return;
    logWithTime('🔍 [MAIN] sendMessageRef에 설정:', userVoiceMessage);
    sendMessageRef.current = userVoiceMessage;
  }, [userVoiceMessage]);
```

※ `handleTurnRefresh`(clearSufficiencyState에만 의존)와 `processUserSpeechAndDetermineAction`은 hook 값에 의존하지 않으므로 이동 불필요.

- [ ] **Step 5: 콜백 정의 뒤에 useSpeechToText 호출과 이동 블록을 삽입(구 L391의 `onCallbackOfVoiceCaptureAndRecognition` 정의 직후)**

`const onCallbackOfVoiceCaptureAndRecognition = useCallback(...)` 블록 직후에 삽입:

```typescript
  // ------------------------------------------------------------
  // 음성 인식 훅(콜백 정의 뒤에 호출)
  // ------------------------------------------------------------
  const { userVoiceMessage, clearUserMessage, transcripting, startVoiceToText, stopVoiceToText } = useSpeechToText(
    language,
    onSpeechStartCallback,
    onSpeechEndCallback,
    sttVersion,
  );

  const handleTurnChange = useCallback(() => {
    clearUserMessage();
    onTurnEnd();

    // 다시 리프레시
    handleTurnRefresh();
    sendMessageRef.current = '';

    turnRef.current = turnRef.current + 1;
  }, [clearUserMessage, onTurnEnd, handleTurnRefresh]);

  useEffect(() => {
    if (!isStartRef.current) return;
    if (!userVoiceMessage) return;
    logWithTime('🔍 [MAIN] sendMessageRef에 설정:', userVoiceMessage);
    sendMessageRef.current = userVoiceMessage;
  }, [userVoiceMessage]);
```

※ `onSpeechStartCallback`은 `(volume: number) => void`, `onSpeechEndCallback`은 `() => void`이며, `useSpeechToText(language, onSpeechStart?, onSpeechEnd?, sttVersion)`의 시그니처와 적합하다(확인 완료).

- [ ] **Step 6: VideoBox 교체(구 L646-654)**

변경 전:
```tsx
            <InterviewVideoBox
              username={usernameKanji}
              onSpeechStartCallback={onSpeechStartCallback}
              onSpeechEndCallback={onSpeechEndCallback}
              onCallback={onCallbackOfVoiceCaptureAndRecognition}
              isRunningVAD={isStartRef.current}
              isMicOn={!isVHSpeaking}
              nameOverlayVariant="bottomLeftTag"
            />
```
변경 후(`InterviewVideoBoxWithoutVad`의 Props는 `username` / `onCallback` / `isMicOn` / `nameOverlayVariant`뿐. 발화 감지는 useSpeechToText의 콜백 인수로 이행 완료):
```tsx
            <InterviewVideoBoxWithoutVad
              username={usernameKanji}
              onCallback={onCallbackOfVoiceCaptureAndRecognition}
              isMicOn={!isVHSpeaking}
              nameOverlayVariant="bottomLeftTag"
            />
```

- [ ] **Step 7: 타입 검사로 배선을 검증**

Run: `npm run type-check`
Expected: PASS(`useVoiceToText` 미사용 에러나 use-before-declaration 에러가 없을 것)

- [ ] **Step 8: 커밋**

```bash
npm run format
git add src/components/contents/tutorial-screen/tutorial-screen.tsx
git commit -m "feat(tutorial): TutorialScreen의 음성 인식을 서버 STT로 치환"
```

---

### Task 4: 구 Web Speech 훅 삭제

**Files:**
- Delete: `src/components/contents/tutorial-screen/hooks/use-voice-to-text.hook.ts`
- Delete: `src/components/contents/tutorial-screen/hooks/use-voice-to-text.test.ts`

- [ ] **Step 1: 참조가 남아 있지 않은 것을 확인한 뒤 삭제**

```bash
grep -rn "use-voice-to-text" src/components/contents/tutorial-screen/ || echo "참조 없음"
git rm src/components/contents/tutorial-screen/hooks/use-voice-to-text.hook.ts \
       src/components/contents/tutorial-screen/hooks/use-voice-to-text.test.ts
```

Expected: grep은 tutorial-screen.tsx로부터의 참조를 반환하지 않음(Task 3 Step 1에서 import를 변경 완료했으므로 「참조 없음」)

- [ ] **Step 2: 타입 검사와 테스트**

Run: `npm run type-check && npm run test -- src/components/contents/tutorial-screen`
Expected: PASS

- [ ] **Step 3: 커밋**

```bash
git commit -m "refactor(tutorial): 미사용이 된 Web Speech용 useVoiceToText를 삭제"
```

---

### Task 5: 튜토리얼 페이지의 sttVersion 읽기

**Files:**
- Modify: `src/app/interview/tutorial/[sessionId]/page.tsx`

- [ ] **Step 1: 페이지를 아래 내용으로 변경**

```tsx
'use client';

import { useSearchParams } from 'next/navigation';
import { FullScreenLoading } from '@/components/shared/full-screen-loading';
import { TutorialScreen } from '@/components/contents/tutorial-screen';
import { useInterviewSession } from '@/hooks/use-interview-session';
import { readSttVersionFromClientSearchParams } from '@/types/stt-version';
import { InterviewLanguageType, INTERVIEW_LANGUAGE_DEFAULT } from '@/types/interview-scene';
import type { TtsVersion } from '@/hooks/audio-hooks/use-voice-synthesis.hook';

export default function TutorialInterviewPage({ params }: { params: { sessionId: string } }) {
  const { sessionId } = params;
  const searchParams = useSearchParams();
  const isProduction = process.env.REACT_APP_ENV === 'production' || process.env.REACT_APP_ENV === 'prod';
  const isDebugEnabled = !isProduction && !!searchParams.get('is_debug');
  const interviewLanguage =
    (process.env.NEXT_PUBLIC_INTERVIEW_LANGUAGE as InterviewLanguageType) ?? INTERVIEW_LANGUAGE_DEFAULT;
  const ttsVersion = (searchParams.get('tts_ver') as TtsVersion) || 'v1';
  // 튜토리얼은 항상 서버 STT. 쿼리 미지정 시에는 v1(VAD fallback하지 않음)
  const sttVersion = readSttVersionFromClientSearchParams(searchParams) ?? 'v1';

  const {
    usernameKana,
    usernameKanji,
    nameOfUniversity,
    selectedInterviewerId,
    initialInterviewHistory,
    isLoading,
    vrmModelUrl,
    vrmAnimationUrl,
  } = useInterviewSession(sessionId);

  if (isLoading) {
    return <FullScreenLoading />;
  }

  return (
    <TutorialScreen
      sceneType="tutorial"
      promptVersion="v1"
      usernameKana={usernameKana}
      usernameKanji={usernameKanji}
      nameOfUniversity={nameOfUniversity}
      selectedInterviewerId={selectedInterviewerId}
      vrmModelUrl={vrmModelUrl}
      vrmAnimationUrl={vrmAnimationUrl}
      sessionId={sessionId}
      isDebugEnabled={isDebugEnabled}
      initialInterviewHistory={initialInterviewHistory}
      language={interviewLanguage}
      ttsVersion={ttsVersion}
      sttVersion={sttVersion}
    />
  );
}
```

- [ ] **Step 2: 타입 검사**

Run: `npm run type-check`
Expected: PASS

- [ ] **Step 3: 커밋**

```bash
npm run format
git add src/app/interview/tutorial/[sessionId]/page.tsx
git commit -m "feat(tutorial): 튜토리얼 페이지에서 stt_ver/stt 쿼리를 읽어 v1 기본값으로 STT 고정화"
```

---

### Task 6: 품질 게이트와 설계서 커밋

- [ ] **Step 1: 전체 품질 검사(프로젝트 규정 순서: Format → TypeScript → ESLint → Tests)**

```bash
npm run format
npm run format:check
npm run type-check
npm run lint
npm run test
```

Expected: 모두 PASS

- [ ] **Step 2: 설계서 커밋**

```bash
git add docs/requirements/20260611_tutorial-stt-default.md
git commit -m "docs: 튜토리얼 면접 서버 STT 고정화의 요건 정의를 추가"
```

- [ ] **Step 3: 통상 면접 화면에 diff가 들어가지 않았는지 최종 확인**

```bash
git diff origin/main --name-only
```

Expected: 변경 파일이 `docs/requirements/`, `docs/work/`(포함하는 경우), `src/app/interview/tutorial/`, `src/components/contents/tutorial-screen/`뿐일 것

---

## 수동 QA 관점(개발 환경·company2 job)

- [ ] 튜토리얼 시작 → 음성 체크(스피커 확인·이름 확인)가 STT 경유로 인식되어 통과할 수 있음
- [ ] DevTools Network 탭에서 `/ws/speech_recognition/stream`으로의 WebSocket 접속을 확인(`stt_ver=v2` 지정 시에는 `/v2/ws/...`)
- [ ] 튜토리얼 완료 → 본 면접으로 정상 전환
- [ ] Web Speech API 비대응 브라우저(Safari)에서도 튜토리얼이 동작함(종전에는 불가능했던 개선점)
