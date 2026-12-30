# 음성 인식 불량 조사 로그

## 조사 시작: 2025-07-09

### 불량 내용
- 면접 시 음성이 잡히지 않아 무음(...。)으로 판정되고 넘어가 버림
- 첫 번째 답변만 text화되지만 전사나 리포트에는 반영되지 않음
- 어제는 정상 동작, 오늘 main 브랜치에 반영한 변경이 원인일 가능성

### 오늘의 프런트엔드 변경 내용

#### 커밋: cd9cfe5 - VAD와 카메라의 디버그 로그 추가
- VideoBox: getUserMedia 호출, 디바이스 설정, 스트림 상세 로그 추가
- VAD: 초기화, createMediaStreamSource 호출, 에러 상세 로그 추가
- InterviewVideoBox: Redis 디바이스 취득과 컴포넌트 렌더링 로그 추가

#### 중요한 변경점
1. `use-voice-capture-and-recognition.ts`에 VAD 초기화 체크가 추가:
   ```typescript
   if (!isRunningVAD) {
     console.log('[VAD] isRunningVAD가 false라서 VAD 초기화를 건너뜀');
     setIsLoading(false);
     return;
   }
   ```

2. `getMicrophoneVolume` 함수에 스트림 체크와 로그가 추가:
   ```typescript
   if (!streamRef.current) {
     console.log('[VAD] getMicrophoneVolume: streamRef.current가 null');
     return 0;
   }
   ```

### Google Cloud 로그에서 확인된 현상
- `interview_response params: 0 오늘 잘 부탁드립니다. ○○대학의 지원자 A입니다 0 False`
- 첫 번째 답변만 text화됨
- 두 번째 이후는 `interview_response params: 14 ...。 14 False`로 무음 처리

### AWS 로그에서 확인된 현상
- 마찬가지로 첫 회만 정상 텍스트화: `interview_response params: 0 오늘 잘 부탁드립니다. ○○대학의 지원자 B입니다 0 False`
- 두 환경에서 동일한 문제가 발생하고 있음

## 근본 원인 특정

### 문제의 원인
커밋 `cd9cfe5`에서 추가된, VAD 초기화를 건너뛰는 조건 분기가 면접 시작 후의 VAD 초기화를 가로막고 있다.

### 상세 문제점

1. **불필요한 조건 분기 추가**
   - 디버그 로그를 추가할 때 VAD 초기화를 건너뛰는 조건 분기가 추가됨
   - 이 조건 때문에 `isRunningVAD`가 false일 때는 초기화가 완전히 건너뛰어짐
   - useEffect의 의존 관계에 `isRunningVAD`가 포함되어 있지 않아 값이 바뀌어도 재실행되지 않음

2. **면접 시작 플로우의 문제**
   - 컴포넌트 마운트 시: `isRunningVAD = false`
   - VAD 초기화 처리가 건너뛰어짐
   - 면접 시작 후 `isRunningVAD = true`가 되어도 VAD는 초기화되지 않음
   - 결과: 음성 인식이 무효화된 채로 남음

3. **백엔드에 대한 영향**
   - 프런트엔드의 VAD가 무효화되어 음성 인식 결과가 「...。」로 전송됨
   - 백엔드는 정상 동작하지만 무음으로 처리

### 수정안
디버그 목적으로 추가된 조건 분기를 삭제:

```typescript
// 삭제할 부분
if (!isRunningVAD) {
  console.log('[VAD] isRunningVAD가 false라서 VAD 초기화를 건너뜀');
  setIsLoading(false);
  return;
}
```

이 조건 분기를 삭제하면 VAD가 정상적으로 초기화되고, `isRunningVAD` 값에 따라 적절히 시작/정지되게 된다.

### 영향 범위
- 두 환경(Google Cloud, AWS)에서 동일한 문제가 발생
- 첫 번째 음성 인식은 정상 동작(VAD 초기화 전의 처리)
- 두 번째 이후의 음성 인식이 무효화(VAD 미초기화 상태)