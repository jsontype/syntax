# 모바일 면접 화면의 음성 인식(전사) 기능 조사

## 📅 조사 일시
2025년 1월 20일

## 📋 조사 개요
interview-screen-mobile 컴포넌트의 음성 인식 기능에 대해 구현 상황과 동작 확인을 실시.

## 🏗️ 아키텍처

### 2개의 음성 인식 구현이 존재

#### 1. `use-speech-to-text.hook.ts` (현재 사용 중)
- **구현 방식**: WebSocket 기반의 서버 사이드 음성 인식
- **접속 대상**: 백엔드 API 서버
  - 개발 환경: `ws://localhost:8000`
  - 운영 환경: `wss://api.poc.app1.company1.jp`
  - app2 개발: `wss://api.development.app2.app0-dev.example`
- **음성 처리**:
  - MediaRecorder로 브라우저에서 음성 데이터 취득
  - 48kHz 샘플링 레이트, Opus codec으로 인코딩
  - 100ms마다 base64 형식으로 서버에 전송
- **특징**:
  - 서버 사이드의 고정밀 음성 인식 처리
  - 실시간 중간 결과와 최종 결과를 모두 취득
  - 상세 디버그 로그(`[VTT-DEBUG]`) 포함
  - 환경별 URL 자동 판정 기능

#### 2. `use-voice-to-text.hook.ts` (주석 처리 중)
- **구현 방식**: 브라우저의 Web Speech API 사용
- **API**: `window.webkitSpeechRecognition`
- **특징**:
  - 클라이언트 사이드에서 완결(서버 불필요)
  - 연속 인식 모드(`continuous: true`)
  - 중간 결과도 취득 가능(`interimResults: true`)
  - 재시도 기능 포함(20ms, 50ms, 100ms의 단계적 지연)
  - 자동 문자열 병합 처리

## 🔍 현재 사용 상황

`interview-screen-mobile.tsx`의 구현:
```typescript
// 24행: WebSocket 기반이 유효
import { useSpeechToText } from './hooks/use-speech-to-text.hook';
// 25행: 브라우저 API 기반은 주석 처리
// import { useVoiceToText } from './hooks/use-voice-to-text.hook';

// 253-254행: 실제 사용
const { userVoiceMessage, clearUserMessage, transcripting, startVoiceToText, stopVoiceToText } =
  useSpeechToText(language);
```

## 📊 동작 확인 결과

### ✅ 정상 동작 부분
1. **마이크 접근**: 브라우저에서 마이크 허가 취득 성공
2. **MediaRecorder 생성**: 음성 녹음 준비 완료(48kHz, Opus codec)
3. **환경 판정**: `app.development.app2.app0-dev.example`을 올바르게 인식
4. **WebSocket URL 생성**: 올바른 엔드포인트 URL 생성

### ⚠️ 검출된 문제

#### WebSocket 접속이 수립되지 않음
**증상**: 
- WebSocket URL 생성 후 접속 수립 로그가 출력되지 않음
- `onopen`, `onerror`, `onclose` 중 어떤 이벤트도 발생하지 않음

**디버그 로그**:
```
[VTT-DEBUG] WebSocket 초기화 시작
[VTT-DEBUG] 현재 호스트: app.development.app2.app0-dev.example
[VTT-DEBUG] WebSocket URL: wss://api.development.app2.app0-dev.example/ws/speech_recognition/stream
// 여기서 처리가 멈춘다(접속 이벤트가 발생하지 않음)
```

## 🔧 생각할 수 있는 원인

### 1. 백엔드 서버의 문제
- WebSocket 엔드포인트가 기동되지 않음
- 방화벽에서 WebSocket이 차단됨
- CORS 설정 문제

### 2. 네트워크/인프라 문제
- WebSocket 프로토콜(wss)이 프록시 등에서 차단
- SSL 인증서 문제
- 로드 밸런서 설정 문제

### 3. 클라이언트 측 문제
- 브라우저의 보안 설정
- Mixed Content(HTTPS 페이지에서 WS로 접속) 문제

## 🚀 권장 대응

### 즉시 대응
1. **에러 핸들링 강화**
   - WebSocket 접속 타임아웃 구현
   - 접속 실패 시 재시도 로직
   - 사용자에게 에러 알림

2. **디버그 정보 추가**
   ```typescript
   ws.onerror = (error) => {
     console.error('[VTT-DEBUG] WebSocket 에러 상세:', {
       error,
       readyState: ws.readyState,
       url: ws.url,
       timestamp: new Date().toISOString()
     });
   };
   ```

3. **fallback 기능**
   - WebSocket 접속 실패 시 브라우저 API로 전환
   - `use-voice-to-text.hook.ts`를 대체로 사용

### 중기 대응
1. **접속 진단 기능 구현**
   - 헬스 체크 엔드포인트 추가
   - 접속 전 서버 상태 확인

2. **설정 외부화**
   - WebSocket URL을 환경 변수로 관리
   - 타임아웃 값을 설정 가능하게 함

## 📝 TODO
- [ ] 백엔드 서버 상태 확인
- [ ] 네트워크 탭에서 WebSocket 접속 상세 확인
- [ ] 에러 핸들링 강화 구현
- [ ] fallback 기능 검토
- [ ] 운영 환경에서 동작 확인

## 🔗 관련 파일
- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`
- `src/components/contents/interview-screen-mobile/hooks/use-voice-to-text.hook.ts`
- `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`

## 📌 비고
- app2 개발 환경에서의 문제이므로 다른 환경(운영, 로컬)에서의 동작 확인이 필요
- WebSocket 기반과 브라우저 API 기반이 모두 구현되어 있어 상황에 따라 전환 가능