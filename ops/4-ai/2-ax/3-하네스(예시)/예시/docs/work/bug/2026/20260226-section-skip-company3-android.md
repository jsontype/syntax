# VH 발화 건너뜀으로 인한 섹션 어긋남 문제 - 조사 리포트

**조사일:** 2026-02-26
**세션 ID:** bbdfd408-501b-4c0c-a5cc-2a1c3ed114e5
**환경:** dev
**플랫폼:** Android
**대상 기업:** company3, company3-v2

---

## 1. 문제 개요

Android 단말에서 company3/company3-v2 면접을 실시할 때 「지원 계기에 대해」 섹션의 질문을 VH가 발화하지 않아, 사용자의 답변이 잘못된 섹션으로 처리된다.

### 증상

- VH가 「이름을 알려 주세요」(인사 섹션) 질문을 발화
- VH가 「지원 계기를 알려 주세요」(reason_for_applying 섹션) 질문을 **발화하지 않는다**
- 사용자의 이름 답변이 「지원 계기」로 잘못 기록된다

### 재현성

가끔 발생(타이밍 의존)

---

## 2. 관찰된 로그

### Backend 로그 (interview_response params)

| client turn | server num_total_turns | 전송 내용 | section |
|-------------|------------------------|----------|---------|
| 0 | 0 | 오늘 잘 부탁드립니다. 의 테스트 타로입니다 | initial |
| **0** | **1** | **오늘 잘 부탁드립니다. 의 테스트 타로입니다** | **greeting_part_time** |
| 1 | 2 | 테스트 다로라고 합니다. 오늘 잘 부탁드립니다. | reason_for_applying |
| 2 | 3 | 본사가 제공하는 상품과 서비스... | reason_for_interest |
| 3 | 4 | 팀으로 협력하면서... | job_hunting_criteria |

### 중요한 발견

**client turn 0에서 같은 내용이 2번 전송되고 있다**

- 「오늘 잘 부탁드립니다. 의 테스트 타로입니다」는 **면접 시작 시 자동 전송되는 메시지**
- 사용자가 실제로 발화한 것은 「테스트 다로라고 합니다」(이름만)였다
- 그러나 자동 전송 메시지가 2번 실행되어, 서버 쪽에서 num_total_turns가 0 → 1 → 2로 진행됐다

### 전사(발췌)

```
[인사 섹션]
스즈키 하나: ...가장 먼저 이름을 알려 주시겠습니까?
(사용자 답변 없음)← 인사에 대한 답변으로 기록되지 않았다

【지원 계기에 대해】
스즈키 하나: 그럼 면접을 시작하겠습니다. 이번에 이 일에 지원하신
            계기를 알려 주시겠습니까?
[QA]테스트 타로: 테스트 다로라고 합니다. 오늘 잘 부탁드립니다.
                 ↑ 이것은 이름에 대한 답변이며 지원 계기에 대한 답변이 아니다
```

---

## 3. 근본 원인 분석

### 원인: 초기화의 getDialogueRequest가 2번 실행된다

**파일:** `src/components/features/engine1-viewer/engine1-viewer.tsx`

#### 문제의 코드 (L222-283)

```typescript
// 첫 인사 음성 재생
useEffect(() => {
  if (!isFinishedInitialSettingsRef.current) return;
  if (isStartRef.current) return;

  const execInitialSettings = async () => {
    // ...
    } else {
      // ★ 이 getDialogueRequest가 2번 실행되고 있다
      getDialogueRequest(
        sceneType,
        promptVersion,
        username,
        {
          id: '',
          message: `오늘 잘 부탁드립니다. ${nameOfUniversity}의 ${username}입니다`,
        },
        0,  // turn = 0
        language,
      );
      // ...
    }
  };
  execInitialSettings();
}, [
  isFinishedInitialSettingsRef.current,  // ← ref.current는 React가 추적하지 않는다
  isStartRef.current,                    // ← 마찬가지
  GREETING_REQUEST,
  addRequestToQueue,
  getDialogueRequest,
  initialInterviewHistory,
  nameOfUniversity,
  promptVersion,
  sceneType,
  transition,
  username,
]);
```

#### 문제점

1. **의존성 배열에 `ref.current`가 포함돼 있다**
   - React는 `ref.current`의 변경을 추적하지 않는다
   - 의존성 배열의 다른 값이 변경되면 useEffect가 다시 실행된다

2. **중복 실행을 막는 장치가 없다**
   - `getDialogueRequest`는 반환값을 사용하지 않고 await도 하지 않는다
   - 2번 실행돼도 감지할 수 없다

### 발생 흐름

```
1. 면접 시작(isRecording && isUserVideoRecording이 true)
   └─ isFinishedInitialSettingsRef.current = true

2. VirtualHumanViewer의 useEffect 발생
   └─ getDialogueRequest(turn=0, "오늘 잘 부탁드립니다...") ← 1번째

3. 어떤 이유로 useEffect가 다시 실행(의존성 배열 변경 등)
   └─ getDialogueRequest(turn=0, "오늘 잘 부탁드립니다...") ← 2번째(중복)

4. 서버 쪽에서 num_total_turns가 0 → 1 → 2로 진행

5. 사용자가 「테스트 다로라고 합니다」라고 발화
   └─ client turn 1로 전송
   └─ 서버는 num_total_turns=2이므로 reason_for_applying으로 처리
```

---

## 4. 추가 확인이 필요한 항목

### useEffect의 재실행 시점

- [ ] React Strict Mode가 켜져 있는지(개발 환경)
- [ ] 의존성 배열의 값(GREETING_REQUEST, getDialogueRequest 등)이 언제 변경되는지
- [ ] VirtualHumanViewer 컴포넌트가 다시 마운트되지 않는지

### Android 고유 문제

- [ ] AudioContext 상태(suspended/running)
- [ ] VAD(Voice Activity Detection) 이벤트의 중복 발생

---

## 5. 영향을 받는 컴포넌트

| 파일 | 줄 | 문제 내용 |
|---------|-----|---------|
| `src/components/features/engine1-viewer/engine1-viewer.tsx` | 222-283 | 초기화 useEffect가 2번 실행된다 |

---

## 6. 관련 파일

### 면접 흐름
- `src/components/contents/interview-screen/v3/vad/interview-screen.tsx`
- `src/components/features/engine1-viewer/engine1-viewer.tsx`
- `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`

---

## 7. 권장 수정 방침

### 방침 1: 초기화 요청의 중복 전송 방지

```typescript
// 예: 플래그로 중복 실행을 막는다
const isInitialRequestSentRef = useRef(false);

useEffect(() => {
  if (!isFinishedInitialSettingsRef.current) return;
  if (isStartRef.current) return;
  if (isInitialRequestSentRef.current) return;  // ← 추가

  const execInitialSettings = async () => {
    // ...
    isInitialRequestSentRef.current = true;  // ← 추가
    getDialogueRequest(...);
    // ...
  };
  execInitialSettings();
}, [...]);
```

### 방침 2: 의존성 배열에서 ref.current를 삭제하고 적절한 트리거 사용

```typescript
// ref.current를 의존성 배열에서 삭제하고 다른 방법으로 트리거한다
useEffect(() => {
  // ...
}, [
  // isFinishedInitialSettingsRef.current,  // ← 삭제
  // isStartRef.current,                    // ← 삭제
  // 대신 적절한 상태 변수를 사용
]);
```

### 방침 3: 서버 쪽에서 중복 요청 감지

- 같은 session_id + turn + message 조합의 중복 요청을 무시

---

## 8. 참고 정보

### 기대되는 면접 흐름 (company3)

| # | 섹션 | 질문 내용 |
|---|------------|----------|
| 1-2 | 도입 | 이름을 성과 이름 모두 알려 주세요 |
| 3-4 | 자기소개 | 직장이나 친구들에게 어떤 사람이라는 말을 듣는가 ▼심층 질문 |
| **5-6** | **지원 동기** | **이번에 이 일에 지원하신 계기를 알려 주세요. ▼심층 질문** |
| 7 | 구직의 기준 | 일을 고를 때 중요하게 여기는 점 |
| ... | ... | ... |

참고: `docs/qa/20260214_company3-customization-qa.md`
