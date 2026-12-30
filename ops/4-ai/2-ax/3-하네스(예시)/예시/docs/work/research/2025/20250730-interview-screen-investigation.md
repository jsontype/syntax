# interview-screen 컴포넌트 조사표

작성일: 2025년 7월 30일

## 목차
- [개요](#개요)
- [컴포넌트 구조](#컴포넌트-구조)
- [스테이트 관리](#스테이트-관리)
- [주요 기능](#주요-기능)
- [의존 관계](#의존-관계)
- [기술적 상세](#기술적-상세)

## 개요

interview-screen 컴포넌트는 3D 가상 인물(Virtual Human)을 이용한 면접 시스템의 메인 화면을 구현하는 컴포넌트다.

### 주요 책임
- 실시간 음성 인식과 대화 처리
- 3D 아바타의 렌더링과 애니메이션 제어
- 화면 녹화·사용자 영상 녹화
- 면접의 턴 제어와 스테이트 관리

## 컴포넌트 구조

### 파일 구성
```
src/components/contents/interview-screen/
├── interview-screen.tsx         # 메인 컴포넌트
├── interview-screen.stories.tsx # Storybook
├── README.md                    # 스테이트 관리와 플로우 상세
└── hooks/                       # 커스텀 훅 모음
    ├── use-enhanced-conversation-state-machine.hook.ts
    ├── use-screen-recording.hook.ts
    ├── use-user-video-recording.hook.ts
    ├── use-upload-video-chunk.hook.ts
    ├── use-time-manager.ts
    ├── use-voice-to-text.hook.ts
    ├── use-speech-sufficiency-check.hook.ts
    ├── use-interview-history.hook.ts
    └── use-request-feedback-analytics.hook.ts
```

### 컴포넌트 계층
```
InterviewScreen
├── VirtualHumanViewer (dynamic import)
├── InterviewVideoBox
├── SpeechToTextBox
├── InterviewSidebar
├── InterviewFooterPanel
├── StartRecordingModal
├── ExitInterviewConfirmModal
├── CompletionModal
├── ActivityCheckTimer
└── AutoEndTimer
```

## 스테이트 관리

### 대화 스테이트 머신

`use-enhanced-conversation-state-machine.hook.ts`에 정의된 상태 전이:

#### 상태(States)
- **IDLE**: 대기 상태
- **USER_SPEAKING**: 사용자 발화 중
- **USER_SPEECH_CHECK**: 사용자 발화 내용 체크
- **VH_PRE_PROCESSING**: VH 강제 처리 시작
- **VH_PROCESSING**: VH 응답 생성 중
- **USER_INTERRUPTS**: 사용자 끼어들기
- **VH_SPEAKING**: VH 발화 중
- **VH_SPEAKING_BRIEF**: VH 짧은 발화 중(필러 등)
- **INTERVIEW_DONE**: 면접 종료

#### 이벤트(Events)
- USER_STARTS_SPEAKING
- USER_STOPS_SPEAKING
- CHECK_USER_SPEECH
- REJECT_SPEECH_TEXT
- VH_FORCE_START_PROCESSING
- VH_START_PROCESSING
- VH_START_SPEAKING
- VH_STOPS_SPEAKING
- VH_START_SPEAKING_BRIEF
- VH_STOPS_SPEAKING_BRIEF
- INTERVIEW_FINISHED

### 턴테이킹 처리

README에 기재된 상세 플로우:

1. **지원자 턴**
   - VAD(음성 검출)에 의한 발화 시작·종료 검출
   - 발화 종료 후 1.3초(T_end) 대기한 뒤 턴 교대 판정
   - 내용어 판정(동사·형용사·명사 2개 이상 or 문장 끝이 조동사)

2. **무음 처리**
   - 5초간 무음인 경우 강제 턴 종료
   - 7.5초에 재촉 음성 재생

3. **끼어들기 처리**
   - VH 발화 시작 전: 지원자의 계속 발화를 검출
   - VH 발화 시작 후 2.5초까지: 끼어들기 가능(이어폰 사용 시)

## 주요 기능

### 1. 녹화 기능
- **화면 녹화**: `useScreenRecording`
- **사용자 영상 녹화**: `useUserVideoRecording`
- **청크 분할 업로드**: `useUploadVideoChunk`

### 2. 음성 처리
- **음성 인식**: `useVoiceToText`
- **발화 내용 판정**: `useSpeechSufficiencyCheck`
- **VAD 통합**: 실시간 음성 검출

### 3. 시간 관리
- **타이머 관리**: `useTimeManager`
- **각종 임계값**:
  - 턴테이크: 1.3초
  - 무음 판정: 5초
  - 재촉 음성: 7.5초
  - 끄덕임 판정: 0.1초

### 4. 면접 이력
- **이력 관리**: `useInterviewHistory`
- **턴 수 카운트**
- **발화 내용 기록**

## 의존 관계

### 외부 라이브러리
- Next.js 14 (App Router)
- React 18
- NextAuth.js
- Three.js(VRM 렌더링)
- ONNX Runtime(음성 처리)

### 내부 컴포넌트
- `@company1-inc/component-ui`
- Features 계층 컴포넌트 모음
- Shared 계층 컴포넌트 모음

## 기술적 상세

### 성능 최적화
- VirtualHumanViewer의 동적 임포트
- 청크 분할을 통한 동영상 업로드
- WebRTC/WebGL 활용

### 브라우저 요건
- WebRTC 지원(녹화·음성)
- WebGL 지원(3D 렌더링)
- Web Audio API 지원
- ONNX Runtime Web 지원

### 환경 설정
- 운영 환경 판정: `REACT_APP_ENV`
- 면접 종료 URL: `NEXT_PUBLIC_INTERVIEW_END_URL`
- Chrome 고유의 오차 보정: 150ms

## 향후 조사 사항
- [ ] 각 hook의 상세 구현
- [ ] 에러 핸들링 패턴
- [ ] 성능 병목
- [ ] 테스트 커버리지 현황

## 버그 조사와 수정

### Issue #683: VH_SPEAKING_BRIEF 상태에서의 Warning 문제

작성일: 2025년 7월 30일
Issue: https://github.com/company1/app1-frontend/issues/683

#### 문제 개요
`Unexpected state: VH_SPEAKING_BRIEF with event: VH_FORCE_START_PROCESSING`라는 warning이 발생하고 VH의 발언이 멈춰 버린다.

#### 원인 분석

1. **스테이트 머신의 설계 문제**
   - `VH_SPEAKING_BRIEF` 상태에서는 `VH_FORCE_START_PROCESSING` 이벤트에 대한 전이가 정의되어 있지 않았다

2. **VH_FORCE_START_PROCESSING 이벤트의 발생 시점**
   - 무음 판정에 의한 강제 발화(5초 후)
   - VH 발화 종료 후의 재촉(7.5초 후)

3. **문제 발생 시나리오**
   1. VH가 짧은 발화(필러 등)를 하여 `VH_SPEAKING_BRIEF` 상태가 된다
   2. 사용자가 반응하지 않아 5초 또는 7.5초 타이머가 발동
   3. `VH_FORCE_START_PROCESSING` 이벤트 발생
   4. `VH_SPEAKING_BRIEF` 상태에서는 이 이벤트를 처리할 수 없어 warning이 나온다

#### 수정 내용

`use-enhanced-conversation-state-machine.hook.ts`의 109행에 다음 전이를 추가:

```typescript
else if (event === events.VH_FORCE_START_PROCESSING) newState = states.VH_PRE_PROCESSING;
```

이로써 `VH_SPEAKING_BRIEF` 상태에서도 무음 판정에 의한 강제 발화 처리로 전이할 수 있게 되었다.

#### 검증 결과
- TypeScript 타입 체크: ✅ 에러 없음
- ESLint: ✅ 신규 에러 없음(기존 warning만 있음)
- 단위 테스트: 테스트 파일이 없어 미실시

#### 영향 범위
같은 스테이트 머신을 사용하는 다른 컴포넌트:
- `interview-screen-mobile`
- `tutorial-screen`

이들도 같은 문제를 안고 있을 가능성이 있으므로, 필요에 따라 같은 수정을 적용해야 한다.