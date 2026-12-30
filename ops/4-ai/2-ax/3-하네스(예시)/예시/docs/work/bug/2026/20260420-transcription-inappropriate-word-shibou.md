# 전사에 부적절한 단어 「死」(죽을 사)가 섞이는 버그 (死志望)

- **발견일**: 2026-04-20
- **발견 경로**: QA `2700_QA_company2_리포트 영향없음확인`
- **대상 사용자 화면**: company-report (피드백 / 지원자용 리포트)
- **대상 기업**: company2 (`company2`) 커스텀 면접
- **환경**: development
- **재현 URL**: `https://app.development.app2.app0-dev.example/company-report/custom/company2/9321913e-3cc3-46d5-a7af-5abc95b163d3?company_code=company2&job_code=company2-limit-2&status=passwordChangeSuccessful`
- **영향 범위**: company2에 한정되지 않고, 면접 전반(오인식 교정 로직을 사용하는 모든 경로)에서 발생할 수 있음

---

## 증상

**발화**: 「志望した理由は」(지망한 이유는)

**전사 결과 (리포트 표시)**: 「**死**志望した理由は」

「しぼう」(시보)라는 소리에 대해, 음성 인식이 「志望」(지망) 바로 앞에 불필요한 「死」를 붙인 상태로 출력했고, **오인식 교정 사전에서 걸러 내지 못하기** 때문에 리포트에 부적절한 표시로 남아 있다.

---

## 근본 원인

오인식 교정 유틸리티 `src/utils/transcript-correction.ts`의 사전은 **완전 일치 부분 문자열 치환**으로 구현돼 있다.

```ts
// src/utils/transcript-correction.ts:7-13
const INTERVIEW_CORRECTION_MAP: Record<string, string> = {
  死亡: '志望', // 사망 → 지망
  it: 'IT',
  オーク: '多く', // 오크 → 많이
  キムチ: '勤務地', // 김치 → 근무지
  復讐: '復習', // 복수 → 복습
};
```

- 「死亡」(사망)→「志望」(지망) 변환은 `text.includes('死亡')`에서 발동한다.
- 그러나 음성 인식(Chirp / Web Speech)이 이번에 반환한 문자열은 **「死志望」**였다.
- 「死志望」에는 「死亡」이라는 부분 문자열이 **포함되지 않으므로** 치환이 발동하지 않고, 「死」가 그대로 남는다.

### 왜 「死志望」이라는 출력이 되는가

`use-speech-to-text.hook.ts`에서는 음성 인식 결과의 `is_final` 세그먼트를 **순서대로 이어 붙인다** (v2 Chirp 3는 세그먼트 단위로 is_final을 반환하는 사양).

```ts
// src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:275-288
const correctedText = correctTranscriptMistakesLite(resultText, language);
...
let sendMessage = correctedText;
if (userMessageRef.current) {
  if (language === 'ja') {
    sendMessage = userMessageRef.current.replaceAll(' ', '') + correctedText.replaceAll(' ', '');
  } else {
    sendMessage = userMessageRef.current + ' ' + correctedText;
  }
}
```

가능한 조합:

| 패턴 | segment 1 | segment 2 | 이어 붙인 결과 | 교정 후 |
|---|---|---|---|---|
| A | `死` | `志望した理由は` | `死志望した理由は` | **교정 불발** (死亡이 아님) |
| B | `死志望した` | `理由は` | `死志望した理由は` | **교정 불발** (死亡이 아님) |
| C | `死亡` → `志望` | `志望した理由は` | `志望志望した理由は` | (다른 버그: 중복) |

어느 경우든 현재 사전(`死亡`→`志望`)은 **단독 「死亡」만 감지하므로**, 「死」와 「志望」이 인접해 나타나면 놓친다.

---

## 영향 범위

오인식 교정을 호출하는 hooks (모든 경로에서 같은 문제가 발생할 수 있음):

| 파일 | 행 |
|---|---|
| `src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts` | 275, 345 부근 |
| `src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts` | 275 |
| `src/components/contents/interview-screen/v2/vad/hooks/use-voice-to-text.hook.ts` | 152 |
| `src/components/contents/interview-screen/v1/vad/hooks/use-voice-to-text.hook.ts` | 152 |
| `src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts` | 304, 375 |
| `src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts` | 275 |
| `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts` | 274, 345 |
| `src/components/contents/interview-screen-mobile/hooks/use-voice-to-text.hook.ts` | 140 |
| `src/components/contents/tutorial-screen/hooks/use-voice-to-text.hook.ts` | 163 |
| `src/components/contents/presentation-screen/hooks/use-voice-to-text.hook.ts` | 130 |

company2에 고유한 문제가 아니라 **모든 기업·모든 면접 형식에서 일어날 수 있다**.

## 기존 리포트에 미치는 영향

프런트 측에서 수정해도 클라이언트 전송 전의 문자열에 보정이 걸릴 뿐이며, **DB에 이미 저장된 트랜스크립트는 수정되지 않는다**. 이미 발생한 건은 데이터 수정(또는 재생성)이 필요하다.

---

## 수정 방침 (안)

### 안 A: 사전에 「死志望」 추가 (최소 수정)

```ts
const INTERVIEW_CORRECTION_MAP: Record<string, string> = {
  死志望: '志望',  // 추가
  死亡: '志望',
  ...
};
```

- 장점: 1줄 추가로 즉시 대응 가능, 기존 구조를 그대로 활용
- 단점: 「死」+ 다른 동음어(예: `死指標`/`死資本`…)가 나오면 그때마다 추가해야 함

### 안 B: 「死」 전처리를 정규식으로 (범용)

```ts
// 「死」 바로 뒤가 志望(지망) / 仕事(일) / 資本(자본) / 指名(지명) 등 면접 어휘이면 「死」를 제거
const SHI_PREFIX_PATTERN = /死(?=志望|指名|視野|資本|仕様)/g;
result = result.replace(SHI_PREFIX_PATTERN, '');
```

- 장점: 비슷한 오변환에 한꺼번에 효과가 있음
- 단점: 정규화 대상 어휘 목록의 유지 관리가 필요

### 권장

**우선 안 A로 즉시 대응**하고(QA 반려를 멈춤), 이후 안 B로 발전시킨다. 테스트 케이스도 함께 추가한다.

```ts
// transcript-correction.test.ts에 추가
it('should correct 死志望 prefix mistake', () => {
  expect(correctTranscriptMistakesLite('死志望した理由は', 'ja')).toBe('志望した理由は');
  expect(correctTranscriptMistakesLite('私の死志望動機は', 'ja')).toBe('私の志望動機は');
});
```

---

## 미해명 사항 / 확인 사항

- [ ] 이 세션(`9321913e-3cc3-46d5-a7af-5abc95b163d3`)의 인식 엔진이 Chirp(v2) / Web Speech 중 어느 쪽인지는 미확인. `use-speech-to-text.hook.ts` 쪽인지 `use-voice-to-text.hook.ts` 쪽인지 로그로 특정하면 사전 추가 외의 대처도 판단하기 쉽다.
- [ ] DB에 이미 저장된 트랜스크립트를 일괄 치환할지, 이 세션만 개별 수정할지 방침 결정 (QA 시트 쪽에서 영향 없음으로 판단되면 방치 가능).
- [ ] `correctTranscriptMistakesLite`는 세그먼트 단위로 호출되므로, 세그먼트 경계에 걸친 오인식(예: seg1=`死`, seg2=`志望`)은 원리상 잡을 수 없다. 안 B처럼 **이어 붙인 뒤에도 다시 적용**하는 리팩터를 검토할 가치가 있음.
