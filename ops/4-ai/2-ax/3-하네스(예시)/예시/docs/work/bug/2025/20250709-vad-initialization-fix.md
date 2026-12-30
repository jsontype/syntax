# VAD 초기화 불량 수정 - 구현 절차서

작성일: 2025/07/09
관련 Issue: #6 면접 시 자신의 모습이 비치지 않음(음성 인식도 포함)

## 개요

면접 시 음성이 잡히지 않아 무음(...。)으로 판정되고 넘어가 버리는 불량의 수정 절차서다.
VAD(Voice Activity Detection) 초기화 처리의 의존 관계에 결함이 있어, 면접 시작 후 VAD가 올바르게 초기화되지 않는 문제를 수정한다.

## 배경

- 어제(2025/07/08)까지는 정상 동작했음
- 오늘 커밋 `cd9cfe5`에서 VAD 초기화 디버그 로그를 추가할 때 불필요한 조건 분기도 추가됨
- 이 조건 분기 때문에 `isRunningVAD`가 false일 때는 VAD 초기화가 완전히 건너뛰어짐
- useEffect의 의존 관계에 `isRunningVAD`가 포함되어 있지 않아 면접 시작 후에도 VAD가 초기화되지 않음
- 그 결과 음성 인식이 전혀 동작하지 않게 됨(첫 번째 음성 인식은 VAD 이외의 구조로 동작)

## 조사 결과 상세

### 문제의 흐름
1. 컴포넌트 마운트 시: `isRunningVAD = false`(`isStartRef.current = false`)
2. VAD 초기화가 건너뛰어짐(92-96행의 조건에 의해)
3. 면접 시작 후: `isRunningVAD = true`로 변화
4. useEffect가 재실행되지 않아 VAD가 미초기화 상태로 남음
5. 결과: 음성 인식이 무효화되고 「...。」로 처리됨

### 영향 범위
- 두 환경(Google Cloud app2-development, AWS vh_poc)에서 동일한 문제가 발생
- 백엔드는 정상 동작(프런트엔드에서 무음 데이터를 받아 처리)

## Phase 1: 즉시 수정(긴급 대응)

### 1. 불필요한 조건 분기 삭제

- [x] `src/components/shared/video-box/hook/use-voice-capture-and-recognition.ts`를 편집
  - 92-96행의 조건 분기를 삭제
  
  ```typescript
  // 삭제할 부분
  if (!isRunningVAD) {
    console.log('[VAD] isRunningVAD가 false라서 VAD 초기화를 건너뜀');
    setIsLoading(false);
    return;
  }
  ```

### 2. 동작 확인

- [ ] 로컬 환경에서 면접 플로우 실시
  - [ ] 첫 번째 음성 인식이 정상 동작하는지 확인
  - [ ] 두 번째 이후의 음성 인식도 정상 동작하는지 확인
  - [ ] 브라우저 콘솔에서 VAD 초기화 로그 확인

### 3. 테스트

- [ ] 기존 VAD 관련 테스트가 통과하는지 확인
  ```bash
  npm run test -- use-voice-capture-and-recognition
  ```

## Phase 2: 품질 향상(추가 대응)

### 1. VAD의 시작/정지 제어 확인

- [ ] `isRunningVAD` 값에 따라 VAD가 적절히 시작/정지되는지 확인
- [ ] 기존 startVAD/pauseVAD 로직이 정상 동작하는지 확인

### 2. 디버그 로그 개선

- [ ] VAD 초기화 성공/실패 로그는 남김
- [ ] 면접 시작/종료 시의 VAD 상태 변화를 로그에 기록

## Phase 3: 회귀 테스트 추가

### 1. VAD 초기화 테스트 추가

- [ ] `isRunningVAD` 값 변화 시의 동작을 테스트
- [ ] 초기화→파기→재초기화 시나리오를 테스트

### 2. E2E 테스트 시나리오 추가

- [ ] 면접 플로우 전체를 통한 음성 인식 테스트
- [ ] 여러 번의 음성 입력이 올바르게 처리되는지 확인

## 검증 항목 체크리스트

### 개발 환경에서의 확인
- [ ] npm run dev로 로컬 기동
- [ ] 면접 화면에서 음성을 여러 번 입력해 모두 정상적으로 인식되는지 확인
- [ ] 브라우저 콘솔에서 VAD 초기화 로그가 적절한 타이밍에 출력되는지 확인

### 디버그 로그 확인
- [ ] `[VAD] initializeVAD 시작`이 면접 시작 시 출력됨
- [ ] `[VAD] VAD 초기화 성공`이 표시됨
- [ ] `[VAD] isRunningVAD가 false라서 VAD 초기화를 건너뜀`은 면접 시작 전에만 출력

### 테스트 환경에서의 확인
- [ ] app2-development 환경에서 음성 인식이 정상 동작함
- [ ] vh_poc 환경에서 음성 인식이 정상 동작함

## 구현 시 주의 사항

1. **최소한의 변경**: 의존 관계 추가만으로 문제가 해결되므로 다른 부분은 바꾸지 않음
2. **로그 유지**: 디버그 로그는 문제 해결 후에도 유지(향후 조사에 유용)
3. **하위 호환성**: 기존 동작에 영향을 주지 않는지 확인

## 참고 자료

- 조사 결과(프런트엔드): `docs/work/bug/voice-recognition-issue-2025-07-09.md`
- 조사 결과(백엔드): `../app1-ai-backend/.claude/bug/voice-recognition-issue-2025-07-09.md`
- 관련 커밋: `cd9cfe5` - feat: add debug logs for camera issue investigation