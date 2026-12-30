# 긴 문장 반복 문제 수정

## 문제 개요

긴 발화에서 같은 구절이 여러 번 반복되는 현상이 발생한다.

**예:**
```
네 어 그렇네요 company31 안에서 말하자면... 데이터베이스
네 어 그렇네요 company31 안에서 말하자면...gws...업무에 관해서
네 어 그렇네요 company31 안에서 말하자면...gws...업무에 관해서  ← 반복
네 어 그렇네요 company31 안에서 말하자면...gws...업무에 관해서  ← 반복
네 어 그렇네요 company31 안에서 말하자면...gws...업무에 관해서 + 새 텍스트
```

---

## 근본 원인

### 이중 루프 문제(369-383번째 줄)

```typescript
for (let i = resultIndex; i < results.length; i++) {
  const resultText = Array.from(results)
    .map((result) => result[0]?.transcript)
    .join('');  // ← i를 사용하지 않는다!

  for (let j = 0; j < results.length; j++) {
    processRecognitionResultAsync(resultText);  // ← j를 사용하지 않는다!
  }
}
```

**문제점:**
1. 바깥 루프는 `i`를 써서 `resultIndex`부터 시작하지만, `resultText` 계산에서는 `i`를 사용하지 않는다
2. 안쪽 루프에서는 `j`가 사용되지 않고, 단순히 `results.length`번 반복할 뿐이다
3. 결과: **같은 `resultText`가 `(results.length - resultIndex) * results.length`번 처리된다**

### 호출 횟수 예

| resultIndex | results.length | 호출 횟수 |
|-------------|----------------|--------------|
| 0 | 2 | 4회 |
| 0 | 3 | 9회 |
| 1 | 2 | 2회 |
| 1 | 3 | 6회 |

---

## 수정 내용

### 두 루프 모두 삭제

**수정 전:**
```typescript
const eventWithResultIndex = event as SpeechRecognitionEvent & { resultIndex: number };

// text용 데이터 처리. text는 isFinal 플래그와 관계없이 모든 전사 이벤트를 가져온다.
if (results[results.length - 1].isFinal) {
  // 면접 종료 후 text와 fixed_text를 타임스탬프로 매칭한다.
  // const timestamp = new Date();
  // const fixedText = results[results.length - 1][0].transcript
}

for (let i = eventWithResultIndex.resultIndex; i < results.length; i++) {
  const resultText = Array.from(results)
    .map((result) => result[0]?.transcript)
    .join('');

  for (let j = 0; j < results.length; j++) {
    if (results[j].isFinal) {
      // 면접 종료 후 text와 fixed_text를 타임스탬프로 매칭한다.
    }

    processRecognitionResultAsync(resultText);
  }
}
```

**수정 후:**
```typescript
// 모든 results를 합쳐 한 번만 처리
const resultText = Array.from(results)
  .map((result) => result[0]?.transcript)
  .join('');

processRecognitionResultAsync(resultText);
```

### 변경점

1. 바깥 루프(`for (let i = resultIndex; ...)`) 삭제 - `i`가 사용되지 않아 의미 없음
2. 안쪽 루프(`for (let j = 0; ...)`) 삭제 - `j`가 사용되지 않아 의미 없음
3. `isFinal` 체크(내용 없음) 삭제
4. `eventWithResultIndex` 삭제 - 루프 삭제로 불필요
5. `processRecognitionResultAsync(resultText)`를 한 번만 호출

### 처리 횟수 비교

| 구현 | 처리 횟수 |
|------|----------|
| 수정 전(이중 루프) | `(n - resultIndex) × n`회 |
| 최적(루프 없음) | **1회** |

---

## 대상 파일

`src/components/contents/interview-screen/hooks/use-voice-to-text.hook.ts`

- 369-383번째 줄: `onresult` 핸들러

---

## 테스트 항목

- [ ] 짧은 발화가 정상 인식될 것
- [ ] 긴 발화에서 반복이 발생하지 않을 것
- [ ] 연속 발화에서 앞 발화가 누락되지 않을 것
- [ ] `npm run format`이 성공할 것
- [ ] `npm run type-check`가 성공할 것
- [ ] `npm run lint`가 성공할 것

---

## 변경 이력

| 날짜 | 내용 |
|------|------|
| 2024-12-09 | 안쪽 루프를 삭제해 반복 문제 수정 |
