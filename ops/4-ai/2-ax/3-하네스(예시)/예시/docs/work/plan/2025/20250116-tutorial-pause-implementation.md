# AI 면접 튜토리얼 Pause 기능 구현 계획

## 📋 개요
AI 면접 튜토리얼에 일시 정지(Pause) 기능을 추가한다. 백엔드에서 `should_pause` 플래그가 반환되면 시스템이 자동으로 튜토리얼을 일시 정지하고, 사용자가 재개할 수 있게 한다.

## 🎯 구현 방침
**상태 머신 기반의 일시 정지**를 채택
- 기존 대화 상태 관리 시스템에 `PAUSED` 상태를 추가
- 어느 상태에서든 일시 정지 가능, 원래 상태로 복귀 가능
- 명확한 상태 전이로 구현 구조를 파악하기 쉽다

## 📝 TODO 목록

### Phase 1: 상태 머신 확장
- [ ] `use-enhanced-conversation-state-machine.hook.ts`에 `PAUSED` 상태 추가
- [ ] `PAUSE`와 `RESUME` 이벤트 추가
- [ ] 각 상태에서 PAUSED 상태로의 전이 로직 구현
- [ ] 일시 정지 전의 상태를 저장하는 구조 추가

### Phase 2: UI 컴포넌트 구현(시스템 일시 정지 대응)
- [ ] `TutorialPauseModal` 컴포넌트 신규 작성
  - [ ] 모달 디자인 구현(시스템 일시 정지를 알리는 내용)
  - [ ] 「재개」 버튼 구현
  - [ ] 배경 오버레이 처리
- [ ] 수동 Pause 버튼은 불필요(시스템에 의한 일시 정지이므로)

### Phase 3: 일시 정지 로직 구현(최소한)
- [ ] `tutorial-screen.tsx`에 일시 정지 제어 로직 추가
  - [ ] `isPaused` 상태와 `pausedFromState` 관리
  - [ ] 일시 정지 시의 처리
    - [ ] 음성 인식(VAD) 정지만
    - [ ] ※애니메이션·시간 경과는 그대로(최소 구현)
  - [ ] 재개 시의 처리
    - [ ] 음성 인식 재개만

### Phase 4: 테스트와 검증
- [ ] 각 상태에서의 일시 정지가 올바르게 동작하는지 확인
- [ ] 재개 후 원래 상태로 올바르게 복귀하는지 확인
- [ ] VAD(음성 인식)의 정지/재개가 올바르게 동작하는지 확인
- [ ] 엣지 케이스 테스트
  - [ ] 면접 시작 전 일시 정지 비활성화
  - [ ] 면접 종료 후 일시 정지 비활성화
  - [ ] 일시 정지 중에 다음 대화로 넘어가지 않는지 확인

## 🏗️ 구현 상세

### 1. 상태 머신 확장

```typescript
// use-enhanced-conversation-state-machine.hook.ts

export const states = {
  // ... 기존 상태
  PAUSED: 'PAUSED', // 추가
};

export const events = {
  // ... 기존 이벤트
  PAUSE: 'PAUSE',     // 추가
  RESUME: 'RESUME',   // 추가
};

// 훅 안에 추가
const pausedFromStateRef = useRef<ConversationState | null>(null);

// transition 함수 안의 각 case에 추가
if (event === events.PAUSE) {
  pausedFromStateRef.current = currentState;
  newState = states.PAUSED;
}

// PAUSED 상태의 처리를 추가
case states.PAUSED:
  if (event === events.RESUME) {
    newState = pausedFromStateRef.current || states.IDLE;
    pausedFromStateRef.current = null;
  }
  break;
```

### 2. 시스템 일시 정지(수동 버튼 없음)

시스템에 의한 일시 정지이므로 수동 Pause 버튼은 구현하지 않는다.

### 3. Pause 모달 구현

```typescript
// tutorial-pause-modal.tsx
export const TutorialPauseModal: React.FC<Props> = ({ isOpen, onResume }) => {
  if (!isOpen) return null;
  
  return (
    <Modal isOpen={isOpen}>
      <div className="modal-content">
        <h2>튜토리얼이 일시 정지되었습니다</h2>
        <p>시스템에 의해 일시 정지된 상태입니다. 준비가 되면 「재개」 버튼을 눌러 주세요</p>
        <Button onClick={onResume} variant="primary">
          재개
        </Button>
      </div>
    </Modal>
  );
};
```

### 4. tutorial-screen.tsx에서의 통합

```typescript
// 일시 정지 상태 관리
const [showPauseModal, setShowPauseModal] = useState(false);

// 시스템에 의한 일시 정지(수동 버튼 없음)
const handleSystemPause = useCallback(() => {
  if (!isStartRef.current || getCurrentState() === states.INTERVIEW_DONE) {
    return; // 일시 정지 불가
  }
  transition(events.PAUSE);
}, [transition, getCurrentState]);

// Resume 버튼 핸들러
const handleResume = useCallback(() => {
  transition(events.RESUME);
}, [transition]);

// 상태 콜백 설정
useEffect(() => {
  addStateCallback(states.PAUSED, () => {
    // 일시 정지 처리(최소한)
    stopVoiceToText(); // VAD 정지만
    setShowPauseModal(true);
    
    // ※애니메이션·시간 경과는 그대로(최소 구현)
  });
  
  addTransitionCallback(events.RESUME, () => {
    // 재개 처리(최소한)
    startVoiceToText(); // VAD 재개만
    setShowPauseModal(false);
  });
}, [/* dependencies */]);
```

## ⚠️ 주의 사항

### 일시 정지할 수 없는 타이밍
1. **면접 시작 전**(`isStartRef.current === false`)
2. **면접 종료 후**(`getCurrentState() === states.INTERVIEW_DONE`)
3. **초기 설정 중**(`isFinishedInitialSettingsRef.current === false`)

### 상태의 정합성
- 일시 정지 전의 상태를 반드시 저장하고, 재개 시 올바르게 복원한다
- VAD의 중복 실행을 방지한다

### 최소 구현의 고려 사항
- 일시 정지 중에도 애니메이션과 시간 경과는 계속된다(VAD 정지만)
- 다음 대화로 멋대로 넘어가지 않도록 음성 인식만은 확실히 정지한다

## 🔄 백엔드 연동 방식

### 백엔드 측 구현(../app1-ai-backend)

#### 1. InterviewResponseModel 확장
```python
# app/api/v1/interview_response.py
class InterviewResponseModel(BaseModel):
    request_index: int = Field(..., description="Request index")
    interviewer_response: str = Field(..., description="Virtual interviewer response")
    is_finished: bool = Field(..., description="Whether the conversation is finished")
    should_pause: bool = Field(default=False, description="Whether to pause the interview")  # 추가
```

#### 2. DialogueManager의 should_pause 판정
- 튜토리얼 고유 로직으로 일시 정지가 필요한 타이밍을 판정
- 예: 특정 섹션 종료 시, 사용자의 응답 품질이 낮을 때 등
- `get_interview_response` 메서드에서 플래그를 설정

### 프런트엔드 측 구현

#### 1. 타입 정의 확장
```typescript
// src/types/dialogue-request-type.ts
export interface DialogueRequest {
  // ... 기존 필드
  should_pause?: boolean;  // 추가
}
```

#### 2. API 응답 처리 갱신
```typescript
// use-get-dialogue-request.hook.ts
const request: DialogueRequest = {
  // ... 기존 필드
  should_pause: server_response.should_pause,  // 추가
};
```

#### 3. Virtual Human Viewer에서의 판정
```typescript
// engine1-viewer.tsx
request.onEnded = () => {
  if (request.should_pause) {
    transition('PAUSE');  // 일시 정지 상태로 전이
  } else if (request.is_finished) {
    transition('INTERVIEW_FINISHED');
  } else {
    transition('VH_STOPS_SPEAKING');
  }
};
```

## 🔄 구현 순서

1. **백엔드 측 타입 정의 확장**(InterviewResponseModel에 should_pause 추가)
2. **상태 머신 확장**(PAUSED 상태와 PAUSE/RESUME 이벤트)
3. **프런트엔드 측 타입 정의와 API 처리 갱신**
4. **UI 컴포넌트**(TutorialPauseModal)
5. **일시 정지 로직** 통합
6. **통합 테스트**로 전체 동작 확인

## 📊 진척 상황

- [x] 구현 방침 결정(상태 머신 기반)
- [x] 요건 정리
- [x] 백엔드 연동 방식 조사와 설계
- [ ] Phase 1: 상태 머신 확장
- [ ] Phase 2: UI 컴포넌트 구현(시스템 일시 정지 대응)
- [ ] Phase 3: 일시 정지 로직 구현(최소한)
- [ ] Phase 4: 테스트와 검증

## 📅 갱신 이력

| 날짜 | 내용 |
|------|------|
| 2025-01-16 | 초판 작성, 구현 방침 결정 |
| 2025-01-16 | 요건 변경: 시스템에 의한 일시 정지, 최소 구현(VAD 정지만)으로 변경 |
| 2025-01-16 | Phase 4(시간 관리 확장)와 Phase 5(VH 연동)를 삭제 |
| 2025-01-17 | 백엔드 연동 방식 추가(should_pause 플래그에 의한 제어) |