# 전사에서 말 시작 부분의 인식 정확도 개선 조사

## 📋 조사 개요

**작성일**: 2025-07-16  
**담당자**: Claude  
**과제**: 전사 기능에서 말 시작 부분의 인식 정확도가 나쁜 문제의 조사와 대응책 검토

## 🎯 문제 개요

### 현상
- 전사 기능의 말 시작 부분에서 인식 정확도가 저하되고 있음
- 사용자 경험에 영향을 주고 있을 가능성

### 영향 범위
- [ ] 면접 시작 시의 음성 인식
- [ ] 질문 답변 시작 시의 음성 인식
- [ ] 그 밖의 음성 인식 타이밍

## 📊 로그 분석

### 제공된 로그 데이터(2025-07-16 06:53:06~06:53:14)

**구체적인 문제 사례:**
- **전사 결과**: 「이직 엔지니어 쪽을 맡고 있었습니다　프로덕트 매니지먼트에 관련된 부분을 하고 있었습니다」
- **실제 발화**: 「이직 엔지니어 쪽을 맡고 있었습니다　**또한**　프로덕트 매니지먼트에 관련된 부분을 하고 있었습니다」
- **문제**: 한 번 끊긴 뒤의 부분에서 「또한」이 인식되지 않음

### 타임라인 분석

#### 제1발화 세그먼트(06:53:06~06:53:09)
```
06:53:06.130 - USER_STARTS_SPEAKING: 사용자 발화 시작
06:53:06.130 - [VTT] startVoiceToText: 음성 인식 시작 요청
06:53:07.336 - [VTT] onsoundstart: 음성 시작을 감지
06:53:07.336 - 음성 인식 결과: 이직
06:53:07.732 - 음성 인식 결과: 이직 엔지
06:53:07.929 - 음성 인식 결과: 이직 엔지니어
...
06:53:08.946 - 음성 인식 결과: 이직 엔지니어 쪽을 맡고 있었습니다
06:53:09.584 - USER_STOPS_SPEAKING: 사용자 발화 종료
06:53:09.641 - [VTT] onsoundend: 음성 종료를 감지
```

#### 중간 처리(06:53:09~06:53:09)
```
06:53:09.593 - CHECK_USER_SPEECH: 발화 내용 확인
06:53:09.960 - VH_START_PROCESSING: VH 발화 처리를 시작
06:53:09.966 - 응답 생성 시작
```

#### 제2발화 세그먼트(06:53:09~06:53:14)
```
06:53:09.971 - USER_STARTS_SPEAKING: 사용자 발화 시작(끼어들기)
06:53:09.973 - USER_INTERRUPTS: VH 발화 시작 전의 사용자 발화
06:53:11.071 - [VTT] onsoundstart: 음성 시작을 감지
06:53:11.441 - 음성 인식 결과: 이직 엔지니어 쪽을 맡고 있었습니다프로
```

### 특정된 문제 패턴
- [ ] **발화가 끊긴 뒤 재개할 때 접속사가 누락**
- [ ] **음성 인식의 문맥 연속 기능 미비**
- [ ] **VAD(Voice Activity Detection)의 감도 문제**
- [ ] **문장 경계 검출 정확도**

## 🔍 조사 항목

### 기술적 조사
- [x] VAD 설정 확인
- [x] 음성 인식 엔진 설정
- [x] 프런트엔드 음성 처리 로직
- [ ] 백엔드 음성 처리 API
- [ ] 음성 데이터 전처리

## 🔬 기술적 원인 특정

### 비동기 처리의 타이밍 문제

#### 1. 음성 인식 중지 처리의 지연(use-voice-to-text.hook.ts:291)
```typescript
// 50ms 후에 실제 중지 처리를 실행
stopTimeoutRef.current = setTimeout(() => {
  if (!isRecognitionRef.current && speechRecognitionRef.current) {
    speechRecognitionRef.current.stop();
    isProcessingRef.current = false;
  }
  stopTimeoutRef.current = null;
}, 50);
```
**문제**: 이 50ms 지연 중에 새 발화가 시작되면 음성 인식이 중복 기동한다

#### 2. 중지 처리의 이중 실행(interview-screen.tsx)
```typescript
// onSpeechEndCallback에서의 중지
const onSpeechEndCallback = useCallback(() => {
  stopVoiceToText(); // 1번째 중지 처리
  // ...
}, [stopVoiceToText]);

// useEffect에서의 중지
useEffect(() => {
  if (isHumanSpeakingRef.current) {
    startVoiceToText();
  } else {
    stopVoiceToText(); // 2번째 중지 처리
  }
}, [isHumanSpeakingRef.current]);
```
**문제**: 중지 처리가 중복 실행되어 타이밍이 불안정해진다

#### 3. 문자열 병합 처리의 동기 실행(use-voice-to-text.hook.ts:155-196)
```typescript
recognition.onresult = (event: SpeechRecognitionEvent) => {
  // 무거운 병합 처리가 동기로 실행된다
  if (shouldMergeMessages(userMessageRef.current, resultText)) {
    sendMessage = mergeMessages(userMessageRef.current, resultText);
  }
  // 이 처리 중에는 음성 인식이 블로킹될 가능성
};
```
**문제**: 문자열이 길면 처리가 블로킹되어 음성 인식 타이밍이 어긋난다

#### 4. 상태 전이와 음성 인식의 타이밍 어긋남
```
06:53:09.584 - USER_STOPS_SPEAKING: 상태 전이(즉시)
06:53:09.641 - [VTT] 50ms 후에 실제 중지 처리를 실행(지연)
06:53:09.971 - USER_STARTS_SPEAKING: 새 발화 시작
```
**문제**: 상태는 중지인데 음성 인식은 50ms 동안 계속 동작한다

### 문맥 연속 문제

#### 음성 인식 세션의 분리 미비
- 제1발화: 「이직 엔지니어 쪽을 맡고 있었습니다」
- 제2발화: 앞 문맥이 중복 인식됨 → 「또한」이 누락

**근본 원인**: 음성 인식 엔진의 `continuous: true` 설정 때문에 이전 발화 내용이 새 인식 결과에 섞여 들어간다

### 로그 분석
- [ ] 오류 로그 분석
- [ ] 성공/실패 패턴 특정
- [ ] 음성 인식 정확도 수치화
- [ ] 사용자 행동 패턴과의 상관관계

## 🛠️ 대응책

### 우선순위 A: 비동기 처리 개선

#### 1. 음성 인식 중지 처리의 즉시 실행(use-voice-to-text.hook.ts)
```typescript
const stopVoiceToText = useCallback((): void => {
  logWithTime('[VTT] stopVoiceToText: 즉시 중지를 실행');
  isRecognitionRef.current = false;
  
  if (speechRecognitionRef.current) {
    try {
      speechRecognitionRef.current.stop();
      isProcessingRef.current = false;
    } catch (error) {
      console.error('Failed to stop recognition:', error);
    }
  }
}, []);
```
**효과**: 50ms 지연을 없애 음성 인식의 중복 기동을 막는다

#### 2. 이중 중지 처리 제거(interview-screen.tsx)
- useEffect에서의 음성 인식 제어를 삭제
- onSpeechEndCallback에서만 제어하도록 변경

#### 3. 문자열 병합 처리의 비동기화
```typescript
const processRecognitionResult = useCallback(async (resultText: string) => {
  // Web Worker 또는 비동기 처리로 실행
  const processedText = await Promise.resolve(
    mergeMessages(userMessageRef.current, resultText)
  );
  return processedText;
}, [mergeMessages]);
```

### 우선순위 B: 음성 인식 세션 분리

#### 4. 음성 인식의 완전 리셋
```typescript
const resetVoiceRecognition = useCallback(() => {
  if (speechRecognitionRef.current) {
    speechRecognitionRef.current.stop();
    speechRecognitionRef.current = null;
  }
  userMessageRef.current = ''; // 앞 문맥을 지움
  transcriptRef.current = '';
  initializeSpeechRecognition();
}, [initializeSpeechRecognition]);
```

#### 5. 상태 전이와 음성 인식의 동기화
- USER_STOPS_SPEAKING과 동시에 음성 인식을 즉시 중지
- USER_STARTS_SPEAKING에서 새 세션을 시작

### 우선순위 C: VAD 감도 조정

#### 6. 짧은 접속사 검출 개선
- VAD의 무음 검출 임곗값 조정
- 음량 임곗값 재검토
- 음성 시작 검출 감도 향상

## 📝 작업 로그

### 2025-07-16
- [x] 조사 기록 파일 작성
- [x] 로그 데이터 수령·분석
- [x] 문제 패턴 특정
- [x] 기술적 원인 조사
- [x] 대응책 입안
- [x] 우선순위 A-2: 이중 중지 처리 제거 (completed)

### 2025-07-16 - 추가 검증 결과
**문제 지속 확인**: 이중 중지 처리를 삭제한 뒤에도 접속사 누락이 계속됨

#### 새 로그 분석(07:25:04~07:25:10)
- **제1발화**: 「주로 엔지니어 업무를 담당했습니다」(07:25:05.458 종료)
- **제2발화**: 「주로 엔지니어 업무를 담당했습니다프로덕트 매니저로도 활약했습니다」(07:25:05.647 시작)
- **누락**: 「또한」이 다시 인식되지 않음
- **간격**: 189ms(07:25:05.458 → 07:25:05.647)

#### 중요한 발견
1. **50ms 지연 중지는 계속됨**: `[VTT] 50ms후에 실제 중지 처리를 실행` (07:25:05.510)
2. **문맥 연속 문제**: 이전 발화 내용이 새 인식에 섞여 들어감
3. **음성 인식의 중복 기동**: 제2발화 시작 시 앞 문맥을 계속 유지

### 조사 결과 요약

#### 문제의 핵심
**비동기 처리의 타이밍 문제 때문에 발화가 끊긴 뒤 재개할 때 짧은 접속사가 누락된다**

#### 특정된 근본 원인

1. **음성 인식 중지 처리의 50ms 지연** (use-voice-to-text.hook.ts:291)
   - 상태 전이와 음성 인식의 중지 타이밍이 어긋남
   - 지연 중에 새 발화가 시작되면 중복 기동

2. **중지 처리의 이중 실행** (interview-screen.tsx)
   - onSpeechEndCallback과 useEffect에서 중복 실행
   - 타이밍이 불안정해짐

3. **문자열 병합 처리의 동기 실행** (use-voice-to-text.hook.ts:155-196)
   - 무거운 병합 처리로 음성 인식이 블로킹됨
   - 특히 긴 문자열에서 두드러짐

4. **음성 인식 세션의 문맥 연속**
   - continuous: true 설정 때문에 이전 발화가 섞임
   - 새 발화 세션에서 문맥이 지워지지 않음

#### 우선 대응책
- **즉시 중지**: 50ms 지연을 없애고 음성 인식을 즉시 중지
- **제어 일원화**: useEffect에서의 중복 제어를 삭제
- **비동기화**: 문자열 병합 처리를 비동기로 실행
- **세션 분리**: 발화 종료 시 음성 인식을 완전 리셋

## 🔗 관련 파일

### 음성 인식 관련 컴포넌트
- `src/components/features/engine1-viewer/` - 3D avatar 음성 처리
- `src/hooks/` - 음성 인식 훅
- `src/services/` - 음성 처리 서비스

### 설정 파일
- `next.config.mjs` - ONNX/VAD 설정
- `public/audios/` - 음성 에셋

### 문서
- `docs/api/` - API 사양
- `.claude/component-guidelines.md` - 컴포넌트 설계

## 📊 분석 결과

_로그 분석 후 갱신 예정_

## 💡 개선 제안

_조사 완료 후 갱신 예정_

## ✅ 완료 체크

- [ ] 로그 데이터 분석 완료
- [ ] 문제 원인 특정
- [ ] 대응책 입안
- [ ] 구현 계획 작성
- [ ] 관계자에게 보고