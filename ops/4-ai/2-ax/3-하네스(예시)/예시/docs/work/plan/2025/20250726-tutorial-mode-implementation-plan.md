# Tutorial Mode Implementation Plan

## 구현일: 2025-07-26

## 개요

튜토리얼 기능 도입에 따라 interview-setup 플로우를 조정한다. mic-check와 speaker-check를 불필요하게 하고 camera-check만 남기는 단순한 동선을 실현한다.

## 기본 방침

- **기존 구현과의 공존**: 기존 플로우를 유지하면서 새 기능 추가
- **URL 구조**: 기존 경로 유지(최소 변경 접근)
- **환경 변수 제어**: `NEXT_PUBLIC_IS_TUTORIAL_MODE`(기본값: `false`)

## 구현 TODO(병렬 구현 대응판)

### Phase 1: 환경 변수 설정

- [x] 1.1 환경 변수 `NEXT_PUBLIC_IS_TUTORIAL_MODE`를 `.env`에 추가
- [x] 1.2 `next.config.mjs`에서 환경 변수를 공개 설정에 추가(필요에 따라)

### Phase 2: 컴포넌트 수정(병렬 구현 가능)

#### 2.1 browser-check.tsx 수정

- [x] 2.1.1 전환 대상의 조건 분기 구현
  ```typescript
  const isTutorialMode = process.env.NEXT_PUBLIC_IS_TUTORIAL_MODE === 'true';
  // 자동 전환 대상: 항상 camera-check(변경 없음)
  ```

#### 2.2 camera-check.tsx 수정(2.1과 병렬 구현 가능)

- [x] 2.2.1 다음 버튼 전환 대상의 조건 분기
  ```typescript
  const isTutorialMode = process.env.NEXT_PUBLIC_IS_TUTORIAL_MODE === 'true';
  // 다음 버튼: isTutorialMode ? select-interviewer : mic-check
  ```
- [x] 2.2.2 뒤로 버튼 전환 대상의 조건 분기
  ```typescript
  // 뒤로 버튼: 변경 없음(browser-check 또는 enter-name)
  ```
- [x] 2.2.3 스텝 인디케이터 표시의 조건 분기
  ```typescript
  const STEPS = isTutorialMode
    ? [{ index: 1, label: '카메라', status: 'current' }] // 1/1
    : [
        { index: 1, label: '카메라', status: 'current' },
        { index: 2, label: '마이크', status: 'upcoming' },
        { index: 3, label: '스피커', status: 'upcoming' },
      ]; // 1/3
  ```
- [x] 2.2.4 건너뛰기 기능 조정(튜토리얼 시에는 숨김)
- [ ] 2.2.5 버튼 텍스트 변경(튜토리얼 시에는 「튜토리얼을 시작한다」)

#### 2.3 select-interviewer.tsx 수정(2.1, 2.2와 병렬 구현 가능)

- [x] 2.3.1 뒤로 버튼 전환 대상의 조건 분기
  ```typescript
  const isTutorialMode = process.env.NEXT_PUBLIC_IS_TUTORIAL_MODE === 'true';
  // 뒤로 버튼: isTutorialMode ? camera-check : speaker-check
  ```
- [x] 2.3.2 버튼 텍스트 변경(튜토리얼 시에는 「튜토리얼을 시작한다」)

### Phase 3: UI/UX 조정(Phase 2 완료 후, 병렬 구현 가능)

#### 3.1 스텝 인디케이터 관련(2.2.3 완료 후)

- [x] 3.1.1 스텝 인디케이터 숨김 옵션 검토
- [x] 3.1.2 `InterviewSetupSteps` 컴포넌트의 표시 제어 구현

#### 3.2 접근성 대응(3.1과 병렬 구현 가능)

- [ ] 3.2.1 스텝 인디케이터의 aria-label 조정 (일단 불필요)
- [ ] 3.2.2 스크린 리더 대응 (일단 불필요)

#### 3.3 설명문·UI 조정(3.1, 3.2와 병렬 구현 가능)

- [x] 3.3.1 설명문 조정(「카메라를 켜고...」 등)
- [x] 3.3.2 건너뛰기 버튼의 표시 제어(튜토리얼 시에는 숨김)

### Phase 4: 시스템 측면의 확인·조정

#### 4.1 Redis 키 관리 확인

- [x] 4.1.1 튜토리얼 모드에서도 같은 키를 사용하는지 확인
- [x] 4.1.2 `selectedMic`, `selectedSpeaker`가 저장되지 않는 영향 확인
- [x] 4.1.3 필요에 따라 조건 분기로 키 저장을 제어하는 구현

#### 4.2 기존 컴포넌트 영향 확인(4.1과 병렬 구현 가능)

- [x] 4.2.1 `camera-check.tsx`에 영향 없음 확인
- [x] 4.2.2 `speaker-check.tsx`에 영향 없음 확인
- [x] 4.2.3 `enter-name.tsx`에 영향 없음 확인
- [x] 4.2.4 `config-check.tsx`에 영향 없음 확인
- [x] 4.2.5 `select-interviewer.tsx`에 영향 없음 확인

### Phase 5: 테스트 구현(Phase 2 완료 후, 병렬 구현 가능)

#### 5.1 단위 테스트

- [x] 5.1.1 `camera-check.tsx`의 전환 로직 테스트
- [x] 5.1.2 `select-interviewer.tsx`의 전환 로직 테스트
- [x] 5.1.3 스텝 인디케이터 표시 테스트

#### 5.2 통합 테스트(5.1과 병렬 구현 가능)

- [x] 5.2.1 튜토리얼 플로우 전체 테스트
- [x] 5.2.2 기존 플로우가 깨지지 않았는지 확인
- [x] 5.2.3 환경 변수 전환에 따른 동작 확인

#### 5.3 수동 테스트(5.1, 5.2와 병렬 구현 가능)

- [x] 5.3.1 `NEXT_PUBLIC_IS_TUTORIAL_MODE=true`에서 동작 확인
- [x] 5.3.2 `NEXT_PUBLIC_IS_TUTORIAL_MODE=false`에서 동작 확인
- [x] 5.3.3 화면 전환 확인
- [x] 5.3.4 Redis 데이터 저장 확인

### Phase 6: 문서 갱신(Phase 5와 병렬 구현 가능)

#### 6.1 기존 문서 갱신

- [x] 6.1.1 `20250726-interview-setup-flow-investigation.md`에 튜토리얼 플로우 추가

#### 6.2 새 기능 문서 작성(6.1과 병렬 구현 가능)

- [x] 6.2.1 튜토리얼 모드 사용 방법
- [x] 6.2.2 환경 변수 설정 방법
- [x] 6.2.3 기존 플로우와의 차이

## 병렬 구현의 권장 순서

```
Phase 1 (1.1, 1.2) →
  Phase 2 (2.1 || 2.2) →
    Phase 3 (3.1, 3.2 || 3.3) →
      Phase 4 (4.1 || 4.2) →
        Phase 5 (5.1 || 5.2 || 5.3) || Phase 6 (6.1 || 6.2)
```

**병렬 구현의 장점:**

- 2.1과 2.2: 서로 다른 파일이므로 동시 작업 가능
- Phase 3의 각 하위 태스크: 관심사가 달라 분담 가능
- Phase 4의 각 하위 태스크: 확인 작업이므로 분담 가능
- Phase 5와 6: 테스트와 문서 작성은 병렬 실행 가능

## 기술적 고려점

### 환경 변수 관리

```typescript
// 각 컴포넌트에서 직접 사용
const isTutorialMode = process.env.NEXT_PUBLIC_IS_TUTORIAL_MODE === 'true';
```

### 전환 패턴 비교

```
【기존 플로우】
enter-name → config-check → browser-check → camera-check → mic-check → speaker-check → select-interviewer

【튜토리얼 플로우】
enter-name → config-check → browser-check → camera-check → select-interviewer
```

### 삭제되는 스텝

- `mic-check` (5번째) - 완전히 건너뜀
- `speaker-check` (6번째) - 완전히 건너뜀

### 기존 기능에 대한 영향

- `enter-name-and-adviser` 플로우는 영향 없음
- 다른 화면에서의 복귀 경로는 영향 없음
- Redis 저장 데이터 구조는 변경 없음

## 리스크와 대책

### 리스크

1. **기존 플로우 파괴**: 튜토리얼 대응으로 기존 동작이 깨짐
2. **조건 분기 복잡화**: 컴포넌트 내 로직이 복잡해짐
3. **테스트 케이스 증가**: 2가지 플로우 패턴의 테스트 필요

### 대책

1. **단계적 구현**: Phase별로 확실히 테스트
2. **플래그 게이트**: 환경 변수로 새 기능 ON/OFF 가능
3. **기존 테스트 유지**: 기존 테스트 케이스가 모두 통과함을 확인

## 완료 기준

- [x] 튜토리얼 모드 활성화 시 camera-check가 건너뛰어진다
- [x] 기존 플로우(튜토리얼 모드 비활성화 시)가 기존대로 동작한다
- [x] 모든 테스트가 통과한다
- [x] 수동 테스트에서 두 플로우가 모두 정상 동작한다
- [x] 문서가 갱신되어 있다

## 다음 단계

구현 완료 후 검토 사항:

- [ ] 사용성 테스트로 효과 검증
- [ ] 튜토리얼 내용 충실화
- [ ] 모바일 대응 동작 확인
- [ ] 성능 영향 측정
