# 음성 인식 도중 중단 버그 조사 로그(최종판)

## 조사 시작: 2025-07-13

## 🎯 논점 명확화

### **핵심 문제**

**USER_INTERRUPTS가 발생할 때 음성 인식이 "already active"인데도 음성을 받아오지 못한다**

### **가설**

**CHECK_USER_SPEECH 중에 USER_STARTS_SPEAKING이 발생하는 경우, stop과 start의 순서가 비동기 처리 때문에 뒤바뀔 가능성이 있다**

### **중요한 인식**

- `Speech recognition is already active` 오류 자체는 정상(이미 동작 중이므로)
- 문제는 「already active」 상태인데도 음성 인식이 도중에 멈춰 버린다는 점

---

## 📋 발생 로그 상세

### 정상적으로 인식된 발화 내용

```
음성 인식 결과: 음악부 경제학과에서 온 담당자B입니다 대학에서는 ○○ 세미나에 소속되어 사회학과 법률의 관계성을 바탕으로 인간 심리와 법률의 연결에 대해 연구를 하고 있습니다
```

### 문제 발생 시의 상태 전이

```
16:03:25.128 【callback】 USER_STOPS_SPEAKING: 사용자 발화 종료
16:03:25.163 【callback】 CHECK_USER_SPEECH: 발화 내용 확인
10.03.25.252 Callback USER_STARTS_SPEAKING. 사용자 발화 시작
Speech recognition is already active  ← 이것 자체는 정상
16:03:25.278【state】 USER_INTERRUPTS: VH 발화 시작 전의 사용자 발화
16:03:25.280 【callback】 USER_STARTS_SPEAKING: 사용자 발화 시작
```

### 오류 메시지

- `Speech recognition is already active` - 음성 인식이 이미 동작 중(정상)
- `ignore requestId mcx1jzvkby6opjxgxp` - 요청 ID 무시
- `상태가 변경되어 처리를 중단 USER_SPEAKING` - 상태 변경으로 인한 처리 중단

---

## 🔍 상태 전이 패턴의 차이

### ✅ 정상 케이스(잘 동작하는 케이스)

```
VH_PROCESSING → USER_STARTS_SPEAKING
예: 음악부 경제학과에서 온 담당자B입니다
→ USER_STOPS_SPEAKING → CHECK_USER_SPEECH 시작
→ USER_INTERRUPTS → USER_STARTS_SPEAKING
→ 음성 인식 결과: 음악부 경제학과에서 온 담당자B입니다 대학에서는 ✅
```

### ❌ 이상 케이스(문제 발생 케이스)

```
USER_SPEECH_CHECK → USER_STARTS_SPEAKING
예: 음악부 경제학과에서 온 담당자B입니다 대학에서는...
→ USER_STOPS_SPEAKING → CHECK_USER_SPEECH 시작
→ USER_INTERRUPTS → USER_STARTS_SPEAKING
→ "Speech recognition is already active"이지만 음성을 받지 못함 ❌
```

---

## 🔍 기술적 분석

### 음성 인식 처리 흐름

#### startVoiceToText() 구현 (`use-voice-to-text.hook.ts:220-223`)

```typescript
if (error.name === 'InvalidStateError') {
  console.log('Speech recognition is already active');
  isProcessingRef.current = true; // 정상으로 간주
}
```

#### 문제 지점 추정

1. **CHECK_USER_SPEECH 중의 비동기 처리**와 **onSpeechEndCallback의 타이머 처리**가 병행 실행
2. 음성 인식은 「already active」 상태이지만 **새 음성 입력을 받지 못하는 상태**
3. `continuous: true` 설정인데도 어떤 요인 때문에 도중에 중단

### 조사해야 할 음성 인식 중단 요인

#### 1. `onsoundend` 이벤트 (`use-voice-to-text.hook.ts:112-117`)

```typescript
recognition.onsoundend = () => {
  isProcessingRef.current = false;
  if (isRecognitionRef.current) {
    initializeSpeechRecognition(); // 재초기화
  }
};
```

- 이어지는 발화 중 숨 고르기에서 부적절하게 발생?

#### 2. `onerror` 이벤트 (`use-voice-to-text.hook.ts:119-138`)

- 어떤 오류 때문에 음성 인식이 중단?

#### 3. 외부에서의 `stopVoiceToText()` 호출

- `onSpeechEndCallback`에서 호출하는 타이밍

---

## 💡 조사·수정 방침

### 1. 로그 추가를 통한 원인 특정

음성 인식이 멈추는 순간을 특정하기 위해 다음에 로그를 추가:

- `onsoundend`, `onerror` 이벤트
- `stopVoiceToText()`의 호출처
- 음성 인식의 상태 변화

### 2. 상태 관리의 정합성 확인

- `CHECK_USER_SPEECH` 상태에서의 `USER_STARTS_SPEAKING` 처리
- 타이머 처리와 음성 인식의 경합 상태

### 3. 음성 인식의 지속성 강화

- `continuous: true`의 동작 보장
- 부적절한 중지·재시작 방지

---

## 영향 범위

- **사용자 경험**: 긴 문장을 말할 때 음성 인식이 도중에 중단
- **데이터 품질**: 불완전한 음성 인식 결과
- **시스템 신뢰성**: 음성 인식 기능의 불안정성

## 재현 조건

- 긴 발화(여러 문장이 포함된 답변)
- 계속 말하는 중의 숨 고르기
- `USER_SPEECH_CHECK` 상태에서 이어지는 발화 시작

## 다음 액션

1. 음성 인식 중단 타이밍의 상세 로그 추가
2. 상태 관리와 음성 인식의 동기화 문제 조사
3. 근본 원인 특정 후 수정 구현
