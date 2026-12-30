# 음성 전사 4회 중복 문제 해결 작업

## 📝 작업 개요

**날짜**: 2025-07-20  
**작업자**: Claude Code  
**우선순위**: 높음(사용자 경험에 직접 영향)

### 문제 개요

음성 전사 기능에서 같은 내용이 4번 반복되는 현상이 발생. 사용자의 발화 내용이 다음과 같은 형태로 중복 표시된다:

```
그렇네요 가장 그 큰 걸로 말하면 신기능 개발이라는 부분에 대해 그것만으로도 분량이 많은 부분이기도 했는데요 어떻게 기일까지 릴리스해 나갈지 그 와중에 그 현장과의 대립도 그 있었는데요 그 스코프 제공 그 정한 다음에 사용자 액티비티 같은 것도 의식한 다음에 어느 타이밍에 어디까지 릴리스하면 가서 그 허용할 수 있는지 한편으로 그렇네요 가장 그 큰 걸로 말하면 신기능 개발이라는 부분에 대해 그것만으로도 분량이 많은 부분이기도 했는데요 어떻게 기일까지 릴리스해 나갈지 그 와중에 그 현장과의 대립도 그 있었는데요 그 스코프 제공 그 정한 다음에 사용자 액티비티 같은 것도 의식한 다음에 어느 타이밍에 어디까지 릴리스하면 가서 그 허용할 수 있는지 한편으로[같은 내용이 4회 반복]
```

## 🔍 기술적 조사 결과

### 근본 원인 특정

**주요 문제 지점**: `/src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts`의 204-219행

#### 문제의 코드 구조

```typescript
// 문제가 있는 구현 패턴
for (let i = eventWithResultIndex.resultIndex; i < results.length; i++) {
  const resultText = Array.from(results)
    .map((result) => result[0]?.transcript)
    .slice(i, results.length)
    .join('');

  for (let i = 0; i < results.length; i++) {
    // ⚠️ 변수명 충돌
    if (results[i].isFinal) {
      // 처리
    }
    // ⚠️ 같은 resultText가 results.length번 처리됨
    processRecognitionResultAsync(resultText);
  }
}
```

#### 문제 상세 분석

1. **중첩 for 루프의 중복 처리**

   - 바깥 루프: `eventWithResultIndex.resultIndex`부터 `results.length`까지
   - 안쪽 루프: `0`부터 `results.length`까지
   - 결과: 같은 `resultText`가 `results.length`번 처리된다

2. **변수명 충돌**

   - 바깥과 안쪽 for 루프에서 같은 변수명 `i`를 사용
   - 안쪽 루프가 바깥의 `i`를 덮어씀

3. **SpeechRecognition API 설정의 영향**
   ```typescript
   recognition.continuous = true; // 연속 음성 인식
   recognition.interimResults = true; // 중간 결과도 받음
   ```

### 관련 기술 요소

#### VAD (Voice Activity Detection) 설정

```typescript
frameSamples: 1536,           // 짧은 프레임 설정
minSpeechFrames: 1,           // 최소 발화 프레임 수
preSpeechPadFrames: 2,        // 발화 전 패딩
```

#### 음성 인식 상태 관리

- 시작·중지 처리는 적절히 구현되어 있음
- onresult 이벤트 핸들러의 중복 처리가 문제

## 🎯 작업 계획

### Phase 1: 현황 분석과 테스트 준비

- [ ] **Task 1-1**: 문제 코드 상세 분석

  - [ ] use-voice-to-text.hook.ts의 전체 구조 확인
  - [ ] SpeechRecognition API 사용 지점 특정
  - [ ] 음성 처리 흐름 파악

- [ ] **Task 1-2**: 테스트 케이스 설계
  - [ ] 정상 케이스의 테스트 시나리오 작성
  - [ ] 중복 문제 재현 테스트 작성
  - [ ] 엣지 케이스 특정

### Phase 2: 테스트 구현

- [ ] **Task 2-1**: use-voice-to-text.hook.ts의 유닛 테스트 작성

  - [ ] Mock SpeechRecognition API 준비
  - [ ] onresult 이벤트 핸들러 테스트
  - [ ] 음성 인식 결과 처리 로직 테스트

- [ ] **Task 2-2**: 중복 문제 재현 테스트
  - [ ] 4회 중복되는 조건의 테스트 케이스
  - [ ] results.length가 다른 경우의 테스트
  - [ ] eventWithResultIndex의 동작 테스트

### Phase 3: 수정 구현

- [ ] **Task 3-1**: 중첩 루프 문제 수정

  - [ ] 변수명 충돌 해소
  - [ ] 중복 처리 로직 수정
  - [ ] 음성 인식 결과의 적절한 처리 구현

- [ ] **Task 3-2**: 코드 품질 향상
  - [ ] TypeScript 타입 정의 강화
  - [ ] 오류 처리 개선
  - [ ] 성능 최적화

### Phase 4: 테스트·검증

- [ ] **Task 4-1**: 수정 후 테스트 실행

  - [ ] 유닛 테스트 실행
  - [ ] 중복 문제 해소 확인
  - [ ] 회귀 테스트 실행

- [ ] **Task 4-2**: 동작 확인
  - [ ] 개발 환경에서 수동 테스트
  - [ ] 음성 인식 정확도 확인
  - [ ] 오류 케이스의 동작 확인

## 🔧 수정 방침

### 수정해야 할 지점의 우선순위

#### 최우선 (Critical)

1. **중첩 for 루프 수정** - `use-voice-to-text.hook.ts:204-219`
2. **변수명 충돌 해소** - 안쪽 루프 변수를 `j`로 변경

#### 높은 우선순위 (High)

3. **음성 인식 결과 처리 로직 개선**
4. **TypeScript 타입 정의 강화**

#### 중간 우선순위 (Medium)

5. **VAD 설정 조정** - `minSpeechFrames: 1 → 3`
6. **디버그 로그 추가**

### 기대하는 수정 후 구현 예

```typescript
// 수정판 구현 이미지
const eventWithResultIndex = event as SpeechRecognitionEvent & { resultIndex: number };
for (let i = eventWithResultIndex.resultIndex; i < results.length; i++) {
  const result = results[i];
  if (result && result[0]) {
    const resultText = result[0].transcript;

    // isFinal 플래그에 따른 처리 분기
    if (result.isFinal) {
      // 확정 텍스트 처리
      handleFinalResult(resultText);
    } else {
      // 중간 텍스트 처리
      handleInterimResult(resultText);
    }

    // 각 결과를 1번만 처리
    processRecognitionResultAsync(resultText);
  }
}
```

## 📊 영향 범위와 주의 사항

### 영향을 받는 기능

- **면접 화면의 음성 인식 기능 전체**
- **사용자 발화 내용의 전사**
- **음성 인식 결과의 병합 처리**
- **면접 기록의 저장 처리**

### 테스트 시 주의 사항

- **브라우저의 음성 인식 API** 동작 환경에 의존
- **WebRTC 기능**이 필요
- **마이크 접근 허가**가 필요
- **HTTPS 환경**에서만 동작

### 하위 호환성

- 기존 음성 인식 기능과의 호환성 유지
- 면접 데이터의 저장 형식은 변경 없음
- 사용자 인터페이스에 영향 없음

## 📈 기대하는 개선 효과

### 직접적 효과

- **중복 텍스트 문제의 완전 해소**
- **음성 인식 정확도 향상**
- **사용자 경험 개선**

### 부차적 효과

- **시스템 성능 향상**(중복 처리 감소)
- **데이터 품질 향상**(정확한 면접 기록)
- **유지보수성 향상**(코드 품질 개선)

---

## 📝 작업 기록

### 2025-07-20 10:30 - 작업 시작

- 문제 보고를 받고 초기 조사를 실시
- 4회 중복 현상 확인과 원인 특정
- 작업 계획 수립 완료

### 다음 단계

1. 상세 코드 분석 실시
2. 테스트 케이스 설계·구현
3. 수정 구현과 테스트 검증

---

**중요**: 이 작업은 음성 인식 기능의 핵심 부분에 관련되므로, 충분히 테스트한 뒤 수정을 적용한다.
