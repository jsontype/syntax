# 응답이 돌아오지 않게 되는 현상의 조사 기록

## 📋 개요

**발생 일시**: 2025년 7월 15일
**보고자**: 사용자 보고
**현상**: 면접 중에 응답이 돌아오지 않게 됨
**증거**: 동영상 있음(상세 대기 중)

## 🔍 조사 로그

### Phase 1: 문제의 상세 확인

- [x] 동영상 내용 확인
- [x] 발생 조건 특정
- [ ] 재현 절차 확립

### Phase 2: 원인 조사

- [x] 오류 로그 확인
- [ ] 네트워크 통신 확인
- [x] 음성 처리 관련 코드 확인
- [ ] API 통신 확인

### Phase 3: 해결책 검토

- [x] 근본 원인 특정
- [ ] 수정 방침 결정
- [ ] 테스트 계획 작성

## 📝 조사 상세

### 1. 문제 상세

**현상 상세**:

- 사용자가 다음 발언을 한 뒤 시스템에서 응답이 돌아오지 않게 됨

**사용자 발언 내용(정확한 입력)**:
```
せいかえーとそうですねえーとやはりよりもより深い話ができるようになり文章能力が
高まったのではないかと考えております (성과는, 음, 그렇네요, 음, 역시 전보다 더 깊은 이야기를 할 수 있게 되어 문장력이 높아진 것이 아닐까 생각합니다)
```

**발생 타이밍**:

- 사용자의 위 발언 후

**영향 범위**:

- (조사 중)

### 2. 기술적 조사

**관련 가능성이 있는 컴포넌트**:

- Voice Activity Detection (VAD)
- Speech-to-Text API
- Text-to-Speech API
- WebSocket 통신
- Audio 처리

**확인해야 할 파일**:

- (조사 후 목록 작성)

### 3. 오류 로그

```
음성 인식 결과: せいかえーとそうですねえーとやはりよりもより深い話ができるようになり文章能力が高まったのではないかと考えております
## Change state: USER_SPEAKING -->USER_STOPS_SPEAKING
11:47:00.441 CCC 【callback】 USER_STOPS_SPEAKING: 사용자 발화 종료
[VTT] stop VoiceToText: 지연 중지를 예약
## Change state IDLE --> CHECK_USER_SPEECH
11:47:00.471 C 【callback】 CHECK_USER_SPEECH: 발화 내용 확인
## isSpeechContentSufficient 시작
11:47:00.472 【API】 형태소 분석 시작
[VTT] stop VoiceToText: 지연 중지를 예약
11:47:00.522 【API】 형태소 분석 종료
[VTT] 50ms 후에 실제 중지 처리를 실행
[VTT] onsoundend: 음성 종료를 감지
11:47:00.578 【API】 형태소 분석 시작
11:47:00.617【API】 형태소 분석 종료
## caseType: CASE3
사용자의 발화 내용이 불충분합니다. 다시 질문을 하 겠습니다. せいかえーとそうですねえーとやはりよりもよ 文章能力が高まったのではないかと考えて
11:47:00.618 cc 【callback】 CHECK_USER_SPEECH: 발화 내용 완료
## Change state: USER_SPEECH_CHECK -->REJECT_SPEECH_TEXT

(이어지는 로그)
## Change state: IDLE -> VH_START_SPEAKING_BRIEF
Stop monitoring queue
Start monitoring queue
## Change state: VH_SPEAKING_BRIEF -> VH_FORCE_START_PROCESSING
▲ Unexpected state: VH_SPEAKING_BRIEF with event: VH_FORCE_START_PROCESSING
## Change state: VH_SPEAKING_BRIEF -> VH_STOPS_SPEAKING_BRIEF
```

**로그에서 알 수 있는 것**:
- 음성 인식은 정상적으로 동작하고 있다
- 형태소 분석 API가 2번 호출되고 있다(왜 2번?)
- `caseType: CASE3`로 판정되어 있다
- 발화 내용이 「불충분」으로 판정되어 `REJECT_SPEECH_TEXT` 상태로 전이
- 그 후 `VH_START_SPEAKING_BRIEF`(간결한 발화 시작) 상태로 전이
- `VH_FORCE_START_PROCESSING` 이벤트에서 예상치 못한 상태 전이가 발생(▲ Unexpected state)
- 최종적으로 `VH_STOPS_SPEAKING_BRIEF`에서 중지

**문제의 가능성**:
- `REJECT_SPEECH_TEXT` 이후의 상태 전이에서 이상이 발생하고 있다
- `VH_SPEAKING_BRIEF` 상태에서 `VH_FORCE_START_PROCESSING` 이벤트를 받는 것은 예상 밖
- 발화의 불충분 판정(`isSpeechContentSufficient`)과 관련된 처리에 문제가 있을 가능성

### 4. 재현 절차

1. (확인 후 기재)
2.
3.

### 5. 근본 원인

**직접적인 원인**:
- `VH_SPEAKING_BRIEF` 상태에서 `VH_FORCE_START_PROCESSING` 이벤트를 받아 발생한 예상치 못한 상태 전이

**근본적인 원인**:
- 형태소 분석에 전달되는 문자열에서 2곳이 누락되는 문제

**문제 상세**:
1. **중간 부분의 누락**
   - 정상: 「よりもより深い話ができるようになり」(전보다 더 깊은 이야기를 할 수 있게 되어)
   - 오류: 「よりもよ 」
   - 누락: 「り深い話ができるようになり」가 완전히 사라짐

2. **끝 부분의 누락**
   - 정상: 「考えております」(생각합니다)
   - 오류: 「考えて」(생각해)
   - 누락: 「おります」가 완전히 사라짐

**음성 인식 결과와 형태소 분석 입력의 비교**:
- 음성 인식 결과(정상): 「せいかえーとそうですねえーとやはりよりもより深い話ができるようになり文章能力が高まったのではないかと考えております」
- 형태소 분석 입력(오류): 「せいかえーとそうですねえーとやはりよりもよ 文章能力が高まったのではないかと考えて」

**관련 파일**:
- `src/components/contents/interview-screen/`: 메인 컴포넌트
- `src/components/contents/interview-screen/hooks/use-speech-sufficiency-check.hook.ts`: 형태소 분석 처리

### 6. 해결책

**문제 상세 분석**:

**문자열 누락의 특징**:
- 2곳에서 문자열이 누락되어 있다
- 누락 패턴이 다르다(중간 부분은 대폭 삭제, 끝부분은 일부 삭제)
- 음성 인식은 완전히 동작하고 있지만, 형태소 분석에 전달되기 전에 문자열이 변경되어 있다

**생각할 수 있는 원인**:
1. **문자열 처리 문제**
   - 문자열 병합 처리에서 문제가 발생했을 가능성
   - 문자열 잘라내기 처리가 오동작했을 가능성

2. **타이밍 문제**
   - 음성 인식이 완료되기 전에 형태소 분석이 실행됨
   - Ref의 갱신 타이밍과 참조 타이밍의 어긋남

3. **버퍼 오버플로 또는 글자 수 제한**
   - 어딘가에서 글자 수 제한이 적용되었을 가능성
   - 특정 문자 패턴에서 잘리는 처리가 있을 가능성

## 🛠️ 수정 방침

### 1. `mergeMessages` 함수 수정(최우선)

**현재 코드(문제 있음)**:
```typescript
return previousMessage.slice(0, -maxOverlapIndex) + currentMessage;
```

**수정 후 코드**:
```typescript
return previousMessage.slice(0, -maxOverlap) + currentMessage;
```

**수정 이유**:
- 실제로 일치한 글자 수(`maxOverlap`)만 삭제해야 한다
- 비교 범위(`maxOverlapIndex`)를 쓰면 불필요한 글자까지 삭제된다

### 2. 상태 전이 오류 대처

**문제**: `VH_SPEAKING_BRIEF` 상태에서의 예상치 못한 이벤트 처리

**대처 방침**:
- 발화 내용이 불충분할 때의 상태 전이 흐름 재검토
- 오류 처리 강화

### 3. 테스트 계획

**검증 항목**:
1. 수정 후 `mergeMessages` 함수의 동작 확인
2. 같은 문자열로 재현 테스트
3. 다른 음성 인식 패턴으로 회귀 테스트

## 📊 진행 상황

- 조사 시작: 2025/07/15
- 현재 상태: Phase 3 - 해결책 검토 중(근본 원인 특정 완료, 수정 방침 결정 완료)

## 🎯 다음 액션

1. `mergeMessages` 함수 수정 구현
2. 수정 내용 테스트 실시
3. 상태 전이 오류 대처 구현
4. 종합적인 동작 확인

## 📌 조사 진척

### `mergeMessages` 함수 분석

**문제가 있는 코드** (use-voice-to-text.hook.ts:101):
```typescript
return previousMessage.slice(0, -maxOverlapIndex) + currentMessage;
```

**동작 설명**:
- `maxOverlapIndex`는 이전 메시지의 끝과 현재 메시지의 앞부분에서 일치한 글자 수
- `previousMessage.slice(0, -maxOverlapIndex)`로 이전 메시지에서 중복 부분을 삭제
- 그 후 `currentMessage`를 추가

**문제의 가능성**:
1. `maxOverlapIndex`의 계산이 잘못됨
2. 중복 판정 로직에 문제가 있음
3. 일본어 문자 처리에서 예상치 못한 동작이 발생

### 상세 분석 결과

**주요 문제: `mergeMessages` 함수의 알고리즘 버그**

**시뮬레이션 결과**:
- 입력: previous="...よりもより深い話ができるようになり", current="よりもよ 文章能力が..."
- 일치 글자 수: 4글자(「よりもよ」)
- `maxOverlapIndex`: 13(비교 범위)
- 삭제되는 글자 수: 13글자(부적절)
- 사라지는 부분: 「り深い話ができるようになり」(9글자)

**알고리즘의 근본 문제**:
- 일치한 글자 수(`maxOverlap`)가 아니라 비교 범위(`maxOverlapIndex`)를 사용해 삭제
- 결과적으로 일치하지 않는 부분까지 삭제된다

### 「おります」→「て」 문제

**조사 결과**:
- `cleanText` 함수에서는 발생하지 않는다(끝의 쉼표·공백만 삭제)
- 음성 인식의 중간 결과가 사용되었을 가능성
- 여러 번의 `mergeMessages` 처리로 문자열이 단계적으로 손상되었을 가능성

---

**갱신 이력**:

- 2025/07/15: 최초 작성
- 2025/07/15: 로그 분석과 문자열 누락의 상세 분석
- 2025/07/15: `mergeMessages` 함수의 알고리즘 버그 특정, 수정 방침 결정
