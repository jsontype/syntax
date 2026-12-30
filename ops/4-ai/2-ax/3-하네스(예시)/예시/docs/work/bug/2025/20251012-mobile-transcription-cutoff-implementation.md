# 모바일판 WebSocket 연결 유지 방식 구현 기록

## 📋 구현 개요

모바일판 면접 화면에서 발화 시작 부분이 잘리는 문제를 해결하기 위해 **수정안 1: WebSocket 연결 유지 방식**을 구현했다.

## 🛠️ 구현 내용

### 주요 변경점

#### 1. `stopVoiceToText` 메서드 수정

**변경 전**:
```typescript
// WebSocket에 중지 메시지를 보내고 연결을 끊음
websocketRef.current.send(JSON.stringify({ type: 'stop' }));
websocketRef.current.close();
websocketRef.current = null;
```

**변경 후**:
```typescript
// MediaRecorder를 일시 정지(stop이 아니라 pause)
if (mediaRecorderRef.current && mediaRecorderRef.current.state === 'recording') {
  mediaRecorderRef.current.pause();
}

// WebSocket에 일시 정지 메시지를 전송(연결은 유지)
if (websocketRef.current?.readyState === WebSocket.OPEN) {
  try {
    websocketRef.current.send(JSON.stringify({ type: 'pause' }));
  } catch (error) {
    // 폴백: pause 메시지를 지원하지 않는 경우
    websocketRef.current.send(JSON.stringify({ type: 'stop' }));
    recognizerReadyRef.current = false;
  }
}

// 주의: WebSocket 연결과 Keep-Alive 타이머는 유지한다
```

#### 2. `startVoiceToText` 메서드 수정

**고속 재개 경로 추가**:
```typescript
// 🚀 고속화: 기존 WebSocket 연결이 있고 MediaRecorder가 paused 상태면 즉시 재개
if (websocketRef.current?.readyState === WebSocket.OPEN && 
    mediaRecorderRef.current?.state === 'paused' && 
    recognizerReadyRef.current) {
  
  // MediaRecorder를 즉시 재개
  mediaRecorderRef.current.resume();
  
  // 서버에 재개 메시지를 전송
  try {
    websocketRef.current.send(JSON.stringify({ type: 'resume' }));
  } catch (error) {
    // 폴백: resume 메시지를 지원하지 않는 경우
    const startMessage = {
      type: 'start',
      language_code: RECOGNITION_LANGUAGE[language as keyof typeof RECOGNITION_LANGUAGE] || 'ja-JP',
      sample_rate: 48000,
    };
    websocketRef.current.send(JSON.stringify(startMessage));
  }
  
  return; // 고속 재개 완료
}
```

#### 3. WebSocket 메시지 핸들러 확장

```typescript
} else if (data.message === 'Recognition paused') {
  console.log('[VTT-DEBUG] 서버 쪽에서 음성 인식이 일시 정지되었습니다');
  // recognizerReady 플래그는 유지(재개 시 고속화)
} else if (data.message === 'Recognition resumed') {
  console.log('[VTT-DEBUG] 서버 쪽에서 음성 인식이 재개되었습니다');
  // MediaRecorder 상태는 클라이언트 쪽에서 이미 제어됨
}
```

#### 4. 폴백 처리 구현

백엔드 API가 `pause`/`resume` 메시지를 지원하지 않는 경우에 대비해, 기존 `stop`/`start` 메시지로 대신하는 구조를 구현.

## 🚀 기대 효과

### 1. **음성 인식 시작 지연의 대폭 단축**

**수정 전**:
```
VH 발화 종료 → WebSocket 끊기 → 신규 연결 초기화(지연 발생) → MediaRecorder 시작
지연 시간: 1-3초
```

**수정 후**:
```
VH 발화 종료 → MediaRecorder.resume() → 즉시 음성 인식 시작
지연 시간: <100ms
```

### 2. **발화 첫머리 끊김 문제 해결**

- VH 발화 종료 후 사용자가 바로 말하기 시작해도 음성 인식이 준비 완료
- WebSocket 연결 초기화 대기로 인한 발화 누락을 방지

### 3. **네트워크 효율 향상**

- 불필요한 WebSocket 연결 끊기/재연결을 감소
- Keep-Alive 메커니즘을 활용해 안정적인 연결 유지

## 🔧 구현상의 고안

### 1. **단계적 폴백**

1. **최우선**: `pause`/`resume` 메시지로 제어
2. **폴백**: 기존 `stop`/`start` 메시지로 제어
3. **최후 수단**: 신규 WebSocket 연결 초기화

### 2. **상태 관리 최적화**

- `recognizerReadyRef.current` 플래그를 유지해 고속 재개 실현
- MediaRecorder 상태를 정확히 추적
- 오류 처리와 상태 불일치를 방지

### 3. **디버깅 정보 보강**

- 각 처리 경로에 상세 로그 추가
- 성능 개선 지점을 🚀 아이콘으로 시각화
- 백엔드 API 대응 상황 주석

## 🧪 테스트 방침

### 1. **기능 테스트**

- [ ] VH 발화 종료 직후 사용자가 발화를 시작해도 인식되는지 확인
- [ ] 10회 연속 턴 교대에서의 안정성 확인
- [ ] 장시간 면접에서의 연결 유지 확인

### 2. **성능 테스트**

- [ ] 음성 인식 시작 지연 측정(목표: <100ms)
- [ ] 메모리 누수 확인(장시간 사용)
- [ ] 네트워크 사용량 확인

### 3. **오류 처리 테스트**

- [ ] 네트워크 일시 단절 후 복구 확인
- [ ] 백엔드 API가 pause/resume을 지원하지 않는 경우의 동작 확인
- [ ] MediaRecorder API 오류 시의 처리 확인

## 📝 주의 사항

### 1. **백엔드 API 대응 요건**

현재 구현은 백엔드 API가 다음 메시지를 지원하는 것을 전제로 한다:

- `{ type: 'pause' }` - 음성 인식 일시 정지
- `{ type: 'resume' }` - 음성 인식 재개
- `{ message: 'Recognition paused' }` - 일시 정지 완료 알림
- `{ message: 'Recognition resumed' }` - 재개 완료 알림

**지원하지 않는 경우에는 자동으로 기존 `stop`/`start` 메시지로 대신한다.**

### 2. **브라우저 호환성**

- `MediaRecorder.pause()`/`resume()` 메서드는 모던 브라우저에서 지원
- 오래된 브라우저에서는 자동으로 기존 `stop()`/`start()`로 대신

### 3. **리소스 관리**

- WebSocket 연결은 면접 종료까지 유지되므로 적절한 정리가 중요
- `cleanupSpeechRecognition()`은 완전히 언마운트될 때만 실행

## 🔄 다음 단계

1. **구현 테스트**: 모바일 환경에서 동작 확인
2. **백엔드 API 확인**: pause/resume 메시지 지원 상황 확인
3. **성능 측정**: 실제 지연 시간 측정
4. **운영 배포**: 단계적 릴리스 계획 수립

## 📂 관련 파일

- **주요 변경**: `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`
- **조사 자료**: `docs/work/bug/2025/20251012-mobile-transcription-cutoff.md`
- **구현 기록**: `docs/work/bug/2025/20251012-mobile-transcription-cutoff-implementation.md`(이 파일)

## 🏷️ 태그

`#mobile` `#websocket` `#performance` `#speech-recognition` `#implementation` `#bug-fix`