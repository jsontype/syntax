# Web Speech API results 배열의 동작 분석 리포트

## 개요

`use-voice-to-text.hook.ts`의 `onresult` 이벤트 핸들러에서 `results` 배열이 어떻게 동작하는지와 2중 for 루프에 따른 문제를 분석했다.

**대상 파일:** `src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts:357-429`

---

## results 배열의 전이표(실제 로그에서 추출)

### 정상 케이스: 단일 세그먼트 발화 「저는 부 활동에 힘을 쏟았습니다」

| 로그 행 | resultIndex | length | results[0] | results[1] | resultText | process 횟수 | 상태 |
|--------|-------------|--------|------------|------------|-----------|-------------|------|
| 817 | 0 | 1 | `'저'` (false) | - | `"저"` | 1회 | ✅ |
| 827 | 0 | 1 | `'저는'` (false) | - | `"저는"` | 1회 | ✅ |
| 850 | 0 | 1 | `'저는 부'` (false) | - | `"저는 부"` | 1회 | ✅ |
| 862 | 0 | 1 | `'저는 부 활동'` (false) | - | `"저는 부 활동"` | 1회 | ✅ |
| 875 | 0 | 1 | `'저는 부 활동에'` (false) | - | `"저는 부 활동에"` | 1회 | ✅ |
| 935 | 0 | 1 | `'저는 부 활동에 힘을 쏟았습니다'` (false) | - | `"저는 부 활동에 힘을 쏟았습니다"` | 1회 | ✅ |
| 975 | 0 | 1 | `'저는 부 활동에 힘을 쏟았습니다'` (**true**) | - | `"저는 부 활동에 힘을 쏟았습니다"` | 1회 | ✅ 확정 |

**특징:**
- `results.length = 1`을 유지
- `resultIndex = 0` 고정
- process 호출 = 항상 1회
- 마지막에 `isFinal = true`로 확정

---

### 문제 케이스: 연속 발화 「저는 부장으로서 팀을 이끌었습니다」(이전 발화 확정 후)

| 로그 행 | resultIndex | length | results[0] (확정 완료) | results[1] (신규) | resultText | process 횟수 | 문제 |
|--------|-------------|--------|----------------------|-------------------|-----------|-------------|------|
| 1005 | **1** | 2 | `'저는 부 활동에 힘을 쏟았습니다'` (**true**) | `' 저'` (false) | `" 저"` | **2회** | ⚠️ [0] 누락 |
| 1021 | 1 | 2 | 위와 같음 (true) | `' 저는'` (false) | `" 저는"` | **2회** | ⚠️ |
| 1058 | 1 | 2 | 위와 같음 (true) | `' 저는 부'` (false) | `" 저는 부"` | **2회** | ⚠️ |
| 1076 | 1 | 2 | 위와 같음 (true) | `' 저는 부장'` (false) | `" 저는 부장"` | **2회** | ⚠️ |
| 1094 | 1 | 2 | 위와 같음 (true) | `' 저는 부장으'` (false) | `" 저는 부장으"` | **2회** | ⚠️ |
| 1112 | 1 | 2 | 위와 같음 (true) | `' 저는 부장으로서'` (false) | `" 저는 부장으로서"` | **2회** | ⚠️ |
| 1309 | 1 | 2 | 위와 같음 (**true**) | `' 저는 부장으로서 팀을 이끌었습니다'` (**true**) | `" 저는 부장으로서..."` | **2회** | ❌ 둘 다 확정이지만 [0] 누락 |

**문제점:**
1. `resultIndex = 1`이므로 바깥 루프는 `i=1`부터 시작
2. `resultText = slice(1, 2)` → **results[0]의 내용이 포함되지 않음**
3. `process 호출 = 2회` (안쪽 루프가 `j=0, j=1`로 2번 실행)

---

## 병합 로직(processRecognitionResultAsync)의 상세 분석

### 병합 로직의 설계 의도

`processRecognitionResultAsync` 안의 병합 로직은 Web Speech API의 「후퇴 케이스(텍스트 후퇴)」에 대처하기 위해 설계되어 있다.

**후퇴 케이스란:**
Web Speech API는 인식 도중에 텍스트가 일시적으로 짧아지는 경우가 있다.
```
예: "저는 부 활동" → "저는 부" (일시 후퇴) → "저는 부 활동에" (회복)
```

**shouldMergeMessages의 판정 로직:**
```typescript
const shouldMergeMessages = (previousMessage: string, currentMessage: string): boolean => {
  // 완전 일치: 병합 불필요
  if (previousMessage === currentMessage) return false;

  // 후퇴 케이스: current가 previous의 앞부분이면 previous를 유지(병합하지 않음)
  if (currentMessage.length < previousMessage.length &&
      previousMessage.startsWith(currentMessage)) {
    return false;  // ← 이것이 「문장 첫머리가 같은」 케이스에서 문제가 됨
  }

  // 그 외: 병합 실행
  return overlapCount < 8 || lengthDifference < 8;
};
```

### 케이스 1(성공)의 실제 흐름

```
발화1: "안녕하세요" (확정)
발화2: "오늘 잘 부탁드립니다" (시작)

■ onresult 이벤트 시:
  userMessageRef.current = "안녕하세요"
  resultText = " 오늘" (slice 문제로 results[0] 누락)

■ shouldMergeMessages("안녕하세요", "오늘"):
  - 완전 일치: false
  - 후퇴 케이스: "안녕하세요".startsWith("오늘") = false ❌
  → return true (병합 실행)

■ mergeMessages 실행:
  - 오버랩 없음 → 단순 연결
  - 결과: "안녕하세요" + "오늘" = "안녕하세요오늘" ✅

■ 로그 증거 (before_fix.log:140-142):
  [VTT-DEBUG] 현재 userMessage: 안녕하세요
  [VTT-DEBUG] 이번 correctedText: 오늘
  음성 인식 결과: 안녕하세요오늘 ← 병합 성공
```

### 케이스 2(실패)의 실제 흐름

```
발화1: "부 활동에 힘을 쏟았습니다" (확정)
발화2: "부장이었습니다" (시작)

■ onresult 이벤트 시:
  userMessageRef.current = "부 활동에 힘을 쏟았습니다"
  resultText = "부" (slice 문제로 results[0] 누락)

■ shouldMergeMessages("부 활동에 힘을 쏟았습니다", "부"):
  - 완전 일치: false
  - 후퇴 케이스 판정:
    - "부".length (1) < "부 활동...".length (12) ✓
    - "부 활동에 힘을 쏟았습니다".startsWith("부") = true ✓
  → return false (병합하지 않음!)

■ 병합 건너뜀:
  - sendMessage = "부" (correctedText 그대로)
  - userMessageRef.current = "부" (덮어씀!)

■ 로그 증거 (before_fix.log:521-522):
  오타 수정: 부 → 부
  음성 인식 결과: 부  ← [VTT-DEBUG] 없음 = 병합 미실행
```

### 왜 이런 설계가 되었는가(추정 의도)

1. **후퇴 케이스 대처:**
   - Web Speech API는 인식 도중에 텍스트가 짧아지는 경우가 있음
   - 짧아진 경우는 「일시적 후퇴」로 보고 무시하고, 이전의 긴 텍스트를 유지하려 함
   - `previousMessage.startsWith(currentMessage)`로 후퇴를 감지

2. **slice 문제와의 상호작용:**
   - slice 문제로 `results[0]`이 누락되면, 새 세그먼트의 첫 글자만 `resultText`가 됨
   - 그 글자가 이전 발화의 첫머리와 같으면 「후퇴 케이스」로 오판정됨
   - 결과: 원래 병합해야 할 케이스에서 병합을 건너뛰어 이전 내용이 사라짐

### 안쪽 루프의 여러 번 호출에 대해

현재 구현에서는 안쪽 루프에서 `processRecognitionResultAsync`가 `results.length`번 호출된다.

**관찰:**
- 같은 `resultText`로 여러 번 호출됨
- 후퇴 케이스 대책에는 기여하지 않음(`resultText`는 변하지 않으므로)
- 최종 `userMessageRef.current`는 같은 값이 됨

**당초 의도(추정):**
- 각 `results[j]`를 개별로 처리하는 설계였을 가능성
- 그러나 현재는 `j`를 사용하지 않고, 같은 `resultText`로 호출만 하고 있음

---

## 최종 전송 메시지 비교

| 시나리오 | 기대값 | 실제 전송값 | 결과 |
|---------|-------|-------------|------|
| 발화1 (단일) | 저는 부 활동에 힘을 쏟았습니다 | 저는 부 활동에 힘을 쏟았습니다 | ✅ |
| 발화2 (연속) | 저는 부 활동에 힘을 쏟았습니다 저는 부장으로서 팀을 이끌었습니다 | 저는 부장으로서 팀을 이끌었습니다 | ❌ 누락 |

---

## 근본 원인 특정

### 문제 1: 바깥 루프의 설계 실수

```typescript
// 현재 구현
for (let i = eventWithResultIndex.resultIndex; i < results.length; i++) {
  const resultText = Array.from(results)
    .map((result) => result[0]?.transcript)
    .slice(i, results.length)  // ← i부터 시작하므로 확정된 세그먼트가 누락
    .join('');
```

**문제점:**
- `resultIndex=1`이면 `slice(1, 2)`가 되어 `results[0]`이 포함되지 않음
- 확정된 세그먼트(isFinal=true)의 내용이 `resultText`에서 사라짐

### 문제 2: 안쪽 루프의 불필요한 중복 호출

```typescript
for (let j = 0; j < results.length; j++) {
  // j는 isFinal 체크에만 사용됨
  if (results[j].isFinal) { /* 아무것도 하지 않음 */ }

  // 하지만 processRecognitionResultAsync는 j에 의존하지 않음
  processRecognitionResultAsync(resultText);  // ← 같은 resultText로 여러 번 호출
}
```

**문제점:**
- `processRecognitionResultAsync`는 `j`에 의존하지 않는데도 `results.length`번 호출됨
- `results.length=2`면 같은 텍스트로 처리가 2번 실행됨

---

## 문장 첫머리가 같지 않았다면 문제가 없었을 케이스 분석(실증 완료)

`before_fix.log` 분석을 통해, 연속 발화 시 「문장 첫머리가 다르면 성공」, 「첫머리가 같으면 실패」하는 이유가 밝혀졌다.

### 케이스 1: 문장 첫머리가 다른 연속 발화(성공)

```
발화1: 「안녕하세요」
발화2: 「오늘 잘 부탁드립니다」
```

| 로그 행 | 상태 | 상세 |
|--------|------|------|
| 127-130 | resultIndex=1, length=2 | `resultText=" 오늘"` (slice 문제 발생) |
| 140 | **[VTT-DEBUG] 있음** | `현재 userMessage: 안녕하세요` |
| 142 | 병합 성공 | `음성 인식 결과: 안녕하세요오늘` |
| 300 | 최종 결과 | `안녕하세요오늘 잘 부탁드립니다` ✅ |

### 케이스 2: 문장 첫머리가 같은 연속 발화(실패)

```
발화1: 「부 활동에 힘을 쏟았습니다」
발화2: 「부장이었습니다」
```

| 로그 행 | 상태 | 상세 |
|--------|------|------|
| 509-512 | resultIndex=1, length=2 | `resultText="부"` (slice 문제 발생) |
| 521-524 | **[VTT-DEBUG] 없음** | 병합 로직이 건너뛰어짐 |
| 522 | 병합 실패 | `음성 인식 결과: 부` (이전 발화 없음) |
| 573 | 최종 결과 | `부장이었습니다` ❌ (「부 활동에 힘을 쏟았습니다」 누락) |

### 결정적인 차이

| 항목 | 케이스 1(성공) | 케이스 2(실패) |
|-----|---------------|---------------|
| 발화1의 최종 인식 | `안녕하세요` | `부 활동에 힘을 쏟았습니다` |
| 발화2의 최초 인식 | `오늘` | `부` |
| **문장 첫머리의 관계** | **다름**(「안」vs「오」) | **같음**(「부」vs「부」) |
| `[VTT-DEBUG]` 로그 | **출력 있음** → 병합 실행 | **출력 없음** → 병합 건너뜀 |
| `userMessageRef` | 이전 발화가 유지됨 | 이전 발화가 덮어써짐 |

### 근본 원인(두 문제의 복합)

**문제 1: slice 문제(항상 발생)**
- `resultIndex=1`일 때 `slice(1, 2)`에서 `results[0]`이 누락
- 두 케이스 모두에서 똑같이 발생

**문제 2: 병합 로직의 동작(문장 첫머리에 의존)**
- 첫머리가 다른 경우: `userMessageRef`에 이전 발화가 유지되어 병합됨 → **구제됨**
- 첫머리가 같은 경우: `shouldMergeMessages` 또는 `processRecognitionResultAsync` 안의 로직 때문에 이전 발화가 덮어써짐 → **누락**

### 결론

- **slice 문제가 근본 원인**이지만, 문장 첫머리가 다른 경우에는 병합 로직이 구제하고 있었다
- **첫머리가 같은 경우에는 병합 로직도 작동하지 않아 완전히 누락된다**
- slice 수정 (`slice(0, results.length)`)으로 두 케이스 모두 문제가 해결된다

---

## 문제의 시간순 정리

| 시각 | 이벤트 | results 상태 | resultText | 문제 |
|------|---------|-------------|-----------|------|
| 20:29:01.669 | 발화1 완료 | length=1, [0]="저는 부 활동..." | "저는 부 활동..." | ✅ 정상 |
| 20:29:02.810 | 발화1 전송 | - | - | ✅ 정상 전송 |
| 20:29:03.914 | 발화2 시작 | length=2, [0]=확정, [1]="저" | " 저" | ⚠️ [0] 누락 |
| 20:29:07.391 | 발화2 완료 | length=2, [0]=확정, [1]="저는 부장..." | " 저는 부장..." | ❌ [0] 누락 |
| 20:29:08.378 | 발화2 전송 | - | " 저는 부장..." | ❌ 불완전 |

---

## 기대하는 동작 vs 실제 동작

### 기대하는 동작

연속 발화의 경우:
1. 「저는 부 활동에 힘을 쏟았습니다」→ 전송 완료
2. 「저는 부장으로서 팀을 이끌었습니다」→ 별도의 발화로 전송

또는 세션 안에서:
1. 모든 세그먼트를 결합: 「저는 부 활동에 힘을 쏟았습니다 저는 부장으로서 팀을 이끌었습니다」

### 실제 동작

1. 「저는 부 활동에 힘을 쏟았습니다」→ 전송 완료 ✅
2. 「저는 부장으로서 팀을 이끌었습니다」→ **이전 발화 내용 없이 전송** ❌

---

## 영향 범위

1. **사용자 경험**: 연속 발화 시 앞부분 내용이 사라짐
2. **면접 정확도**: AI가 불완전한 발화 내용을 받음
3. **성능**: 같은 텍스트로 비동기 처리가 여러 번 실행됨

---

## 수정 방침(안)

### 방침 A: 모든 세그먼트 결합

```typescript
// 모든 results를 결합한다
const resultText = Array.from(results)
  .map((result) => result[0]?.transcript)
  .join('');

// processRecognitionResultAsync는 1번만 호출한다
processRecognitionResultAsync(resultText);
```

### 방침 B: 신규 세그먼트만 처리 + 확정 세그먼트 유지

```typescript
// 확정된 세그먼트를 따로 보관
const finalizedSegments = Array.from(results)
  .filter((_, idx) => idx < eventWithResultIndex.resultIndex)
  .map((result) => result[0]?.transcript)
  .join('');

// 신규 세그먼트를 가져옴
const newSegment = results[eventWithResultIndex.resultIndex][0]?.transcript || '';

// 결합해서 처리
const fullText = finalizedSegments + newSegment;
processRecognitionResultAsync(fullText);
```

### 방침 C: 안쪽 루프 제거

```typescript
for (let i = eventWithResultIndex.resultIndex; i < results.length; i++) {
  const resultText = /* 적절한 계산 */;

  // isFinal 체크는 별도로 수행(로그용 등)
  if (results[i].isFinal) {
    console.log('확정 세그먼트 감지:', results[i][0]?.transcript);
  }

  // processRecognitionResultAsync는 바깥 루프에서 1번만
  processRecognitionResultAsync(resultText);
}
```

---

## 수정 후의 성공 케이스(로컬 테스트로 검증 완료)

### 수정 내용
```typescript
// 수정 전
.slice(i, results.length)

// 수정 후
.slice(0, results.length)  // 모든 세그먼트를 결합
```

### 수정 후의 전이표: 연속 발화 「저는 부 활동에 힘을 쏟았습니다」→「저는 부장입니다」

| 로그 행 | resultIndex | length | results[0] | results[1] | resultText | 상태 |
|--------|-------------|--------|------------|------------|-----------|------|
| 225 | **1** | 2 | `'저는 부 활동에 힘을 쏟았습니다'` (true) | `' 저'` (false) | `"저는 부 활동에 힘을 쏟았습니다 저"` | ✅ 모든 세그먼트 포함 |
| 245 | 1 | 2 | 위와 같음 (true) | `' 저는'` (false) | `"저는 부 활동에 힘을 쏟았습니다 저는"` | ✅ |
| 263 | 1 | 2 | 위와 같음 (true) | `' 저는 부'` (false) | `"저는 부 활동에 힘을 쏟았습니다 저는 부"` | ✅ |
| 282 | 1 | 2 | 위와 같음 (true) | `' 저는 부장'` (false) | `"저는 부 활동에 힘을 쏟았습니다 저는 부장"` | ✅ |
| 300 | 1 | 2 | 위와 같음 (true) | `' 저는 부장입니다'` (false) | `"저는 부 활동에 힘을 쏟았습니다 저는 부장입니다"` | ✅ |
| 344 | 1 | 2 | 위와 같음 (**true**) | `' 저는 부장입니다'` (**true**) | `"저는 부 활동에 힘을 쏟았습니다 저는 부장입니다"` | ✅ 둘 다 확정 |

**수정 후의 특징:**
- `resultIndex = 1`이어도 `slice(0, 2)`로 모든 세그먼트가 결합됨
- 최종 전송: `"저는 부 활동에 힘을 쏟았습니다 저는 부장입니다"` ✅

### 수정 전후 비교

| 항목 | 수정 전 | 수정 후 |
|-----|-------|-------|
| resultIndex=1일 때의 resultText | `" 저는 부장입니다"` (results[0] 누락) | `"저는 부 활동에 힘을 쏟았습니다 저는 부장입니다"` (모든 세그먼트) |
| 최종 전송 메시지 | `저는 부장입니다` ❌ | `저는 부 활동에 힘을 쏟았습니다 저는 부장입니다` ✅ |

---

## 남아 있는 문제(향후 개선 후보)

### 안쪽 루프의 중복성
- 수정 후에도 `processRecognitionResultAsync`는 `results.length`번 호출됨
- 같은 `resultText`로 처리가 여러 번 실행되지만 기능상 문제 없음
- 성능 최적화로 향후 검토

---

## 다음 단계

- [x] 문제 분석
- [x] 근본 원인 특정
- [x] 로컬에서 수정 검증
- [x] 조사 문서 작성
- [ ] 디버그 로그 삭제
- [ ] 문서만으로 PR 생성
- [ ] slice 수정 PR 생성
