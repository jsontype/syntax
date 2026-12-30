# AI 면접관 의문문 처리 조사

**날짜:** 2025년 7월 15일  
**대상:** 「それは、どういった意味でしょうか」(그건 어떤 의미인가요)라는 의문문에 대한 AI 면접관의 처리

## 조사 배경

사용자가 「それは、どういった意味でしょうか」(그건 어떤 의미인가요)라는 의문문을 말했을 때 다음 로그가 출력된다:

```javascript
console.log('🐸 🙅 사용자의 발화 내용이 불충분합니다. 다시 질문합니다.:', sendMessage);
```

이 처리가 어디에서 이루어지는지 조사한다.

## 조사 항목

### Phase 1: interview-screen 컴포넌트 확인

- [ ] `src/app/components/interview-screen`의 구조 확인
- [ ] 의문문 처리와 관련된 로직 특정
- [ ] 해당 로그 출력 위치 특정

### Phase 2: 처리 흐름 분석

- [ ] 음성 인식부터 응답 생성까지의 흐름 확인
- [ ] 「불충분한 발화」 판정 로직 상세 확인
- [ ] 재질문 처리의 구현 확인

### Phase 3: 개선점 검토

- [ ] 현재 판정 로직의 타당성 평가
- [ ] 의문문에 대한 적절한 처리 방법 제안

## 조사 결과

### interview-screen 컴포넌트 구조

**파일 위치:** `src/components/contents/interview-screen/interview-screen.tsx`

**의문문 처리 해당 위치:** 316행

```javascript
console.log('🐸 🙅 사용자의 발화 내용이 불충분합니다. 다시 질문합니다.:', sendMessage);
```

### 처리 흐름 상세

#### 1. 발화 내용 판정의 구현 위치

- **함수:** `processUserSpeechAndDetermineAction`(304-324행)
- **판정 로직:** `useSpeechSufficiencyCheck` 훅 사용
- **판정 결과:** `isSufficient`가 `false`인 경우 해당 로그 출력

#### 2. 발화 판정의 흐름

```typescript
const processUserSpeechAndDetermineAction = useCallback(async (): Promise<boolean> => {
  if (!sendMessageRef.current) return false;

  const userMessage = sendMessageRef.current;
  try {
    const { isSufficient, sendMessage } = await isSpeechContentSufficient(sendMessageRef);

    if (isSufficient) {
      console.log('🐸 🙆 사용자의 발화 내용은 충분합니다. 다음 질문을 합니다.: ', sendMessage);
      return true;
    } else {
      console.log('🐸 🙅 사용자의 발화 내용이 불충분합니다. 다시 질문합니다.:', sendMessage);
      return false;
    }
  } catch (error) {
    console.error('발화 내용 처리 중 에러가 발생했습니다:', error);
    return false;
  }
}, [isHumanSpeakingRef, isSpeechContentSufficient]);
```

#### 3. 스테이트 머신에서의 호출

- **트리거:** `events.CHECK_USER_SPEECH` 이벤트
- **콜백 위치:** 398-424행
- **후속 처리:** `isSufficient === false`인 경우 `events.REJECT_SPEECH_TEXT`로 전이

### 발화 충분성 판정의 상세 분석

#### CASE1과 CASE2의 차이

**CASE1: 문장이 완결됐다고 판정되는 조건**

```typescript
if (
  END_SYMBOLS.includes(text.slice(-1)) || // 「。？！?!」로 끝남
  POSList[POSList.length - 1].pos === '終助詞' || // 끝이 종조사(「よ」「ね」 등)
  POSList[POSList.length - 1].pos === '助動詞' || // 끝이 조동사(「です」「ます」 등)
  (text.length >= 10 && text.endsWith('はい')) || // 10자 이상이고 「はい」(네)로 끝남
  text.endsWith('ください') // 「ください」(주세요)로 끝남
) {
  caseType = 'CASE1';
}
```

- **판정:** 발화가 완결됨(`isSufficient = true`)
- **대기 시간:** 300ms 후 처리 계속

**CASE2: 긴 문장에서 한 번 문장이 끝난 조건**

```typescript
if (
  text.length >= 80 && // 80자 이상
  lastEndIndex > 0 && // 문장 중간에 종료 마커가 있음
  text.length - lastEndIndex <= 10 && // 종료 마커로부터 10자 이내
  POSList[POSList.length - 1].pos === '助詞' // 끝이 조사
) {
  caseType = 'CASE2';
}
```

- **판정:** 긴 문장에서 중간에 한 번 완결됐지만 이어지는 내용이 있음(`isSufficient = true`)
- **대기 시간:** 5000ms(5초) 후 처리 계속

**주요 차이:**

1. **문장 길이:** CASE1은 길이 무관, CASE2는 80자 이상 필수
2. **문장 구조:** CASE1은 단순 완결, CASE2는 「완결 부분+이어지는 부분」 구조
3. **대기 시간:** CASE1은 300ms, CASE2는 5000ms
4. **끝 품사:** CASE1은 종조사/조동사, CASE2는 조사

**예:**

- **CASE1:** 「よろしくお願いします。」(잘 부탁드립니다.) 「そうですね。」(그렇군요.)
- **CASE2:** 「私は大学で経済学を専攻していました。特に国際経済について...」(저는 대학에서 경제학을 전공했습니다. 특히 국제 경제에 대해...)(80자 이상이며 「でした。」로 한 번 끝난 뒤 조사 「について」가 이어짐)

#### 의문문 「それは、どういった意味でしょうか」 분석

**실제 품사 분석 결과:**

```json
{
  "POS": [
    { "surface": "それ", "pos": "名詞" },
    { "surface": "は", "pos": "助詞" },
    { "surface": "、", "pos": "記号" },
    { "surface": "どう", "pos": "副詞" },
    { "surface": "いっ", "pos": "動詞" },
    { "surface": "た", "pos": "助動詞" },
    { "surface": "意味", "pos": "名詞" },
    { "surface": "でしょ", "pos": "助動詞" },
    { "surface": "う", "pos": "助動詞" },
    { "surface": "か", "pos": "助詞" }
  ]
}
```

**CASE1 판정 확인:**

- `END_SYMBOLS.includes(text.slice(-1))` → 「か」는 `['。', '？', '！', '?', '!']`에 포함되지 않음 → **false**
- `POSList[POSList.length - 1].pos === '終助詞'` → 끝은 「助詞」(조사) ≠ 「終助詞」(종조사) → **false**
- `POSList[POSList.length - 1].pos === '助動詞'` → 끝은 「助詞」(조사) ≠ 「助動詞」(조동사) → **false**
- `text.length >= 10 && text.endsWith('はい')` → 「はい」로 끝나지 않음 → **false**
- `text.endsWith('ください')` → 「ください」로 끝나지 않음 → **false**

**판정 결과:** 모든 조건이 `false`이므로 **CASE1에 해당하지 않음**

→ **CASE3(불충분)로 처리됨**

**문제점:** 의문 조사 「か」는 「助詞」(조사)로 분류되지만, CASE1 조건에서는 「終助詞」(종조사)만 대상으로 하므로 의문문이 적절히 처리되지 않음

## 개선 제안

### 의문문의 「か」를 CASE1에 포함하는 수정 방법

#### 방법 1: 의문 조사 직접 판정(권장)

```typescript
// CASE1 판정에 의문 조사 조건 추가
if (
  END_SYMBOLS.includes(text.slice(-1)) ||
  POSList[POSList.length - 1].pos === '終助詞' ||
  POSList[POSList.length - 1].pos === '助動詞' ||
  (text.length >= 10 && text.endsWith('はい')) ||
  text.endsWith('ください') ||
  // 추가: 의문 조사 「か」 판정
  (POSList[POSList.length - 1].pos === '助詞' && POSList[POSList.length - 1].surface === 'か')
) {
  caseType = 'CASE1';
}
```

#### 방법 2: 의문문의 문자 패턴 판정

```typescript
// CASE1 판정에 의문문 조건 추가
if (
  END_SYMBOLS.includes(text.slice(-1)) ||
  POSList[POSList.length - 1].pos === '終助詞' ||
  POSList[POSList.length - 1].pos === '助動詞' ||
  (text.length >= 10 && text.endsWith('はい')) ||
  text.endsWith('ください') ||
  // 추가: 의문문 패턴 판정
  text.endsWith('でしょうか') ||
  text.endsWith('ですか') ||
  text.endsWith('ませんか')
) {
  caseType = 'CASE1';
}
```

#### 방법 3: 포괄적인 의문문 판정(가장 견고)

```typescript
// 의문문 판정 함수 추가
const isQuestionSentence = (text: string, POSList: { pos: string; surface: string }[]): boolean => {
  // 의문 조사 「か」로 끝남
  if (POSList[POSList.length - 1].pos === '助詞' && POSList[POSList.length - 1].surface === 'か') {
    return true;
  }

  // 의문문의 전형적인 패턴
  const questionPatterns = ['でしょうか', 'ですか', 'ませんか', 'だろうか', 'なのか'];
  return questionPatterns.some((pattern) => text.endsWith(pattern));
};

// CASE1 판정에서 사용
if (
  END_SYMBOLS.includes(text.slice(-1)) ||
  POSList[POSList.length - 1].pos === '終助詞' ||
  POSList[POSList.length - 1].pos === '助動詞' ||
  (text.length >= 10 && text.endsWith('はい')) ||
  text.endsWith('ください') ||
  // 추가: 의문문 판정
  isQuestionSentence(text, POSList)
) {
  caseType = 'CASE1';
}
```

### 권장 해결책

**방법 1(의문 조사 직접 판정)**을 권장한다:

- 단순해서 이해하기 쉬움
- 품사 분석 결과를 활용
- 부작용이 적음
- 테스트하기 쉬움

### 구현 위치

`src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts`의 `checkSpeechSufficiency` 함수 내(101-109행)의 CASE1 판정 부분을 수정
