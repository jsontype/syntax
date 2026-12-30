# 면접 화면 모달 표시 추가 버그

## 기본 정보

| 항목 | 내용 |
|------|------|
| **보고일** | 2026-03-15 |
| **관련 버그 리포트** | [20260313-live-modal-bug.md](docs/work/bug/2026/20260313-live-modal-bug.md) 문제 1 |
| **관련 PR** | [#3381](https://github.com/company1/app1-frontend/pull/3381) - atom 리셋을 통한 모달 표시 순서 수정 |
| **영향 범위** | 면접 화면의 모달 표시 |
| **디바이스** | PC |

## 배경

### 원래 버그(문제 1)

- STT 환경에서 면접을 「면접 종료하기」 버튼으로 중도 이탈한 뒤, 2회째를 시작할 때 「면접 종료 모달」이 「화면 녹화 허용 모달」보다 먼저 표시된다
- **근본 원인**: Jotai atom이 언마운트 시 리셋되지 않아 이전 상태가 이어지고 있었다

### PR #3381의 수정 내용

- `atom` → `atomWithReset`으로 변경하고 `resetAllScreenAtomsAtom` 추가
- STT/VAD 두 클라이언트 모두 언마운트 시 전체 atom을 리셋
- VAD 쪽에는 타이머 리셋 처리도 추가

## 추가 버그 현상(원문)

STT 환경에서 다시 확인해 보니,
중도 이탈한 뒤 다시 면접을 실행할 때 「면접 종료 모달」이 표시되던 문제는 해소된 것을 확인했습니다만, 이번에는 대신 끝까지 진행했을 때 「면접 완료 모달」이 나오지 않아, 아무리 기다려도 도착 화면으로 이동하지 못하는 것을 확인했습니다.
아래는 동영상입니다.
https://drive.google.com/file/d/FILE_ID/view?usp=drive_link

## 현상 정리

- PR #3381의 수정으로 원래 버그(중도 이탈 후 모달 표시 순서)는 **해소 확인**
- 새로, 면접을 끝까지 진행했을 때 「면접 완료 모달」이 표시되지 않는 문제 발생
- 완료 모달이 나오지 않아 도착 화면(완료 화면)으로 이동할 수 없다
- 아무리 기다려도 이동하지 않는다

## 재현 절차

1. STT 환경에서 PC로 면접을 시작한다
2. 면접을 끝까지 진행한다
3. 면접 완료 후 「면접 완료 모달」이 표시되지 않는다
4. 도착 화면으로 이동하지 못하고 화면이 멈춘 채로 남는다

## 기대 동작

- 면접을 끝까지 진행한 뒤 「면접 완료 모달」이 정상 표시될 것
- 완료 모달에서 도착 화면으로 이동할 수 있을 것

## 근거 자료

- **동영상**: https://drive.google.com/file/d/FILE_ID/view?usp=drive_link

## 조사 대상 파일(후보)

- `src/components/contents/interview-screen/atoms/interview-screen-atoms.ts`
- `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx`
- `src/components/contents/interview-screen/v2/vad/interview-screen-client.tsx`

## 원인 분석

### 직접 원인: STT v2 클라이언트에 `INTERVIEW_DONE` 상태 콜백 누락

**VAD v2** (`v2/vad/interview-screen-client.tsx:551-553`):
```typescript
addStateCallback(states.INTERVIEW_DONE, () => {
  logWithTime('【state】INTERVIEW_DONE: 면접 완료');
  setIsInterviewDoneAtom(true);  // ← atom을 true로 설정
});
```

**STT v2** (`v2/stt/interview-screen-client.tsx`):
- `setIsInterviewDoneAtom`은 정의돼 있지만(L123) **한 번도 호출하지 않는다**
- `addStateCallback(states.INTERVIEW_DONE, ...)`이 없다

### 완료 모달의 표시 조건

`confirm-modal-manager.tsx:140`:
```typescript
{isInterviewDone && handleInterviewCleanup && (
  <CompletionModal ... />
)}
```

`isInterviewDoneScreenAtom`이 `true`가 되지 않는 한 `CompletionModal`은 표시되지 않는다.

### PR #3381 이전에는 왜 문제가 드러나지 않았는가

PR #3381 이전에는 atom이 일반 `atom`이어서 언마운트 시 리셋이 없었다.
이전 세션의 상태(`isInterviewDoneScreenAtom = true`)가 다음 세션으로 새어 나간 덕에
결과적으로 완료 모달이 표시되고 있었을 가능성이 있다.
PR #3381에서 `atomWithReset` + 언마운트 시 리셋을 도입하면서
atom이 올바르게 리셋되게 되어 콜백 누락이 표면화됐다.

### 영향 범위

- **STT v2만**: VAD v2에는 콜백이 올바르게 구현돼 있다
- 면접을 끝까지 진행한 경우에만 발생(중도 이탈은 별도 흐름)

## 수정 방침

STT v2 클라이언트에 VAD v2와 같은 `INTERVIEW_DONE` 상태 콜백을 추가한다.

**수정 대상**: `src/components/contents/interview-screen/v2/stt/interview-screen-client.tsx`

**수정 내용**: 기존 `addStateCallback` 블록(L523-548)에 다음을 추가:
```typescript
addStateCallback(states.INTERVIEW_DONE, () => {
  logWithTime('【state】INTERVIEW_DONE: 면접 완료');
  setIsInterviewDoneAtom(true);
});
```
