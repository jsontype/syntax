# company2: 제출 완료 시 UI 표시 제어

## 📋 작업 개요

**작성일**: 2025-11-29
**대상**: company2의 면접 완료 화면과 라이브 면접 시작 전 UI 제어

### 목적

1. **완료 화면**: 제출을 완료한 경우 「다시 한번 면접 보기」 버튼을 숨긴다
2. **면접 시작 전**: 횟수 제한이 있고 제출을 완료한 경우 경고 모달을 표시한다

## 🔍 조사 결과

### 1. company2의 완료 화면

**파일 경로**: `src/components/contents/custom-result/company2/result.tsx`

#### 현재 구현 상황

**제출 완료 판정 로직**:
```typescript
// Line 118-121
const hasSubmitted = validSessions.some(
  (session) => session.interview_report.report_submission_state === 'submitted',
);
setHasSubmittedReport(hasSubmitted);
```

**「다시 한번 면접 보기」 버튼의 표시 조건** (Line 297-302):
```typescript
{interviewLimit?.canInterview && (
  <Button size="large" variant="outline" onClick={handleRetryInterview}>
    다시 한번 면접 보기
  </Button>
)}
```

#### 문제점

현재는 `interviewLimit?.canInterview`만으로 표시를 제어하고 있어 **제출 완료 상태(`hasSubmittedReport`)가 고려되지 않는다**.

#### 관련 변수

| 변수명 | 타입 | 설명 | 정의 행 |
|--------|-----|------|--------|
| `hasSubmittedReport` | `boolean` | 제출 완료 리포트의 존재 플래그 | Line 51 |
| `interviewLimit?.canInterview` | `boolean \| undefined` | 면접 제한에 따른 응시 가능 여부 | Line 60-63 |
| `interviewLimit?.limit` | `number \| null` | 면접 최대 횟수 제한 | - |
| `interviewLimit?.currentCount` | `number` | 현재 응시 횟수 | - |

### 2. 라이브 면접 시작 전 페이지

**파일 경로**: `src/components/contents/interview-setup/check-job-state/check-job-state.tsx`

#### 현재 구현 상황

- **이미 `InterviewLimitConfirmationModal`이 구현되어 있음**
  - `src/components/features/interview-limit-confirmation-modal/interview-limit-confirmation-modal.tsx`
- 면접 횟수 제한 체크와 확인 모달이 동작함
- **제출 완료 상태 체크는 구현되어 있지 않음**

#### 기존 모달 기능

`InterviewLimitConfirmationModal`은 다음 기능을 가진다:

1. **횟수 제한 이내인 경우**:
   - 「면접을 시작하시겠습니까?」라는 헤더
   - 현재 실시 횟수와 횟수 제한 표시
   - 「면접 시작하기」 버튼으로 `incrementCount()`를 실행하고 면접 시작

2. **횟수 제한에 도달한 경우**:
   - 「면접 실시 횟수 상한에 도달했습니다」라는 헤더
   - 결과 화면으로 유도하는 메시지
   - 「확인」 버튼으로 `onLimitReached` 실행

#### 필요한 추가 구현

`InterviewLimitConfirmationModal`에 제출 완료 상태 체크를 추가:

1. **면접 세션 정보 조회**: 제출 완료 여부를 판정하기 위해
2. **제출 완료인 경우의 경고 표시**: 모달 안에 경고 메시지 추가

### 3. 데이터 조회 Hooks

#### `useGetInterviewSessions`

**파일 경로**: `src/components/contents/custom-result/company2/hooks/use-get-interview-sessions.hook.ts`

**API 엔드포인트**: `/api/users/${userId}/jobs/${jobId}/interview-sessions`

**반환값**:
```typescript
interface InterviewSession {
  id: string;
  session_date: string;
  is_finished: boolean;
  feedback_report: {
    generated_at: string | null;
  };
  interview_report: {
    report_submission_state: 'planned' | 'submitted' | 'declined' | null;
    generated_at: string | null;
  };
}
```

#### `useGetInterviewLimit`

**파일 경로**: `src/components/contents/custom-result/hooks/use-get-interview-limit.hook.ts`

**API 엔드포인트**: `/api/users/${userId}/jobs/${jobId}`

**반환값**:
```typescript
interface InterviewCountResponse {
  currentCount: number;
  totalCount: number;
  limit: number | null;
  remainingCount: number | null;
  canInterview: boolean;
  reason?: string;
}
```

## 📝 대응 내용

### Phase 1: 완료 화면의 「다시 한번 면접 보기」 버튼 제어

**대상 파일**: `src/components/contents/custom-result/company2/result.tsx`

**변경 내용**:

Line 297-302의 조건을 다음과 같이 변경:

```typescript
{/* 제출 완료가 아니고 횟수 제한 이내인 경우에만 표시 */}
{!hasSubmittedReport && interviewLimit?.canInterview && (
  <Button size="large" variant="outline" onClick={handleRetryInterview}>
    다시 한번 면접 보기
  </Button>
)}
```

**로직**:
- `!hasSubmittedReport`: 제출 완료가 아님
- `interviewLimit?.canInterview`: 횟수 제한 이내라 응시 가능

### Phase 2: 면접 시작 전 경고 모달 추가

**대상 파일**: `src/components/features/interview-limit-confirmation-modal/interview-limit-confirmation-modal.tsx`

#### 2-1. 필요한 Hooks 작성

`interview-limit-confirmation-modal` 컴포넌트 안에 `useGetInterviewSessions`를 구현:

**신규 파일**: `src/components/features/interview-limit-confirmation-modal/hooks/use-get-interview-sessions.hook.ts`

company2의 구현(`src/components/contents/custom-result/company2/hooks/use-get-interview-sessions.hook.ts`)을 참고해 동일한 기능을 가진 훅을 작성.

```typescript
import { useState, useEffect, useCallback } from 'react';

export interface InterviewSession {
  id: string;
  session_date: string;
  is_finished: boolean;
  feedback_report: {
    generated_at: string | null;
  };
  interview_report: {
    report_submission_state: 'planned' | 'submitted' | 'declined' | null;
    generated_at: string | null;
  };
}

export interface InterviewSessionsResponse {
  sessions: InterviewSession[];
  company: {
    name: string;
    code: string;
  };
}

export const useGetInterviewSessions = (userId?: string, jobId?: string) => {
  const [sessions, setSessions] = useState<InterviewSession[]>([]);
  const [company, setCompany] = useState<{ name: string; code: string } | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<Error | null>(null);

  const fetchSessions = useCallback(async () => {
    if (!userId || !jobId) {
      setIsLoading(false);
      return;
    }

    setIsLoading(true);
    setError(null);

    try {
      const response = await fetch(`/api/users/${userId}/jobs/${jobId}/interview-sessions`);
      if (!response.ok) {
        throw new Error('Failed to fetch interview sessions');
      }

      const data: InterviewSessionsResponse = await response.json();
      setSessions(data.sessions);
      setCompany(data.company);
    } catch (err) {
      setError(err instanceof Error ? err : new Error('Failed to fetch interview sessions'));
    } finally {
      setIsLoading(false);
    }
  }, [userId, jobId]);

  useEffect(() => {
    fetchSessions();
  }, [fetchSessions]);

  return { sessions, company, isLoading, error, fetchSessions };
};
```

모달 컴포넌트에서 import:

```typescript
import { useGetInterviewSessions } from './hooks/use-get-interview-sessions.hook';
```

#### 2-2. 데이터 조회 로직 추가

```typescript
// 면접 세션 정보 조회
const { sessions } = useGetInterviewSessions(
  session?.user?.id,
  session?.user?.job_id
);

// 제출 완료 판정
const hasSubmittedReport = sessions?.some(
  (session) => session.interview_report.report_submission_state === 'submitted'
) || false;
```

#### 2-3. 모달 표시 로직 수정

기존 `canInterview`에 따른 분기에 더해 제출 완료 상태를 고려:

```typescript
const currentCount = interviewLimit?.currentCount ?? 0;
const limit = interviewLimit?.limit ?? null;
const canInterview = interviewLimit?.canInterview ?? true;

// 제출 완료이면서 횟수 제한이 있는 경우
const isSubmittedWithLimit = hasSubmittedReport && limit !== null;

const modalHeader = !canInterview
  ? '면접 실시 횟수 상한에 도달했습니다'
  : isSubmittedWithLimit
    ? '이미 제출했습니다'
    : '면접을 시작하시겠습니까?';
```

#### 2-4. 모달 본문 수정

3가지 케이스에 대응:

1. **횟수 제한에 도달한 경우**(기존)
2. **제출 완료인 경우**(신규 추가)
3. **일반적인 경우**(기존)

```typescript
{!canInterview ? (
  // 횟수 제한 도달
  <Modal.Body>
    <div className="flex min-h-[120px] w-full flex-col items-center px-6 pb-6 pt-4">
      면접 횟수가 상한에 도달했습니다.
      <br />
      실시 횟수: {currentCount}회(횟수 제한 {limit}회)
      <br />
      결과 화면에서 면접 결과를 확인해 주세요.
    </div>
  </Modal.Body>
) : isSubmittedWithLimit ? (
  // 제출 완료 경고
  <Modal.Body>
    <div className="flex min-h-[120px] w-full flex-col items-center px-6 pb-6 pt-4">
      이미 제출했습니다.
      <br />
      결과 화면에서 면접 결과를 확인해 주세요.
    </div>
  </Modal.Body>
) : (
  // 일반 확인
  <Modal.Body>
    <div className="flex min-h-[120px] w-full flex-col items-center px-6 pb-6 pt-4">
      「면접 시작하기」를 누르면 실시 횟수가 카운트됩니다.
      <br />
      현재 실시 횟수: {currentCount}회(횟수 제한 {limit}회)
      <br />
      준비가 되면 「면접 시작하기」를 클릭해 주세요
      <br />
      중도 퇴장이나 재면접은 할 수 없으니 주의해 주세요.
    </div>
  </Modal.Body>
)}
```

#### 2-5. 버튼 라벨과 클릭 처리 조정

제출 완료인 경우에는 횟수 제한 도달 시와 같은 동작으로 한다:

```typescript
<Button
  variant="fill"
  size="large"
  onClick={async () => {
    if (canInterview && !isSubmittedWithLimit) {
      // 일반적인 면접 시작
      await incrementCount();
      onConfirm?.();
    } else {
      // 횟수 제한 도달 또는 제출 완료
      onLimitReached?.();
    }
  }}
>
  {!canInterview || isSubmittedWithLimit ? '확인' : '면접 시작하기'}
</Button>
```

## ✅ 구현 체크리스트

### Phase 1: 완료 화면 버튼 제어
- [ ] `result.tsx`의 Line 297-302 수정
- [ ] 로컬에서 동작 확인
- [ ] 제출 완료인 경우 버튼이 숨겨지는지 확인
- [ ] 제출 전인 경우 버튼이 표시되는지 확인

### Phase 2: 면접 시작 전 경고 모달
- [ ] `use-get-interview-sessions.hook.ts` 작성(같은 컴포넌트 하위)
- [ ] `interview-limit-confirmation-modal.tsx`에 훅 import
- [ ] 데이터 조회 로직(`useGetInterviewSessions`) 추가
- [ ] 제출 완료 판정 로직(`hasSubmittedReport`) 추가
- [ ] 모달 헤더의 조건 분기 수정(3케이스 대응)
- [ ] 모달 본문을 3케이스 대응으로 수정
- [ ] 버튼 라벨과 클릭 처리 수정(제출 완료 시에는 `onLimitReached` 실행)
- [ ] 로컬에서 동작 확인
- [ ] 제출 완료 + 횟수 제한이 있는 경우 「이미 제출했습니다.」가 표시되는지 확인
- [ ] 제출 완료 시 「확인」 버튼으로 결과 화면으로 이동하는지 확인
- [ ] 제출 전인 경우 일반 확인 메시지가 표시되는지 확인
- [ ] 횟수 제한 도달 시 표시가 올바른지 확인

### 테스트·검증
- [ ] `npm run type-check`에서 에러가 없는지 확인
- [ ] `npm run lint`에서 에러가 없는지 확인
- [ ] `npm run format`으로 코드 포맷
- [ ] `npm run test`에서 테스트가 통과하는지 확인

## 📊 판정 로직 정리

### 완료 화면: 「다시 한번 면접 보기」 버튼

| 제출 완료 | 횟수 제한 이내 | 버튼 표시 |
|----------|-----------|----------|
| ❌ No    | ✅ Yes    | ✅ 표시   |
| ❌ No    | ❌ No     | ❌ 숨김   |
| ✅ Yes   | ✅ Yes    | ❌ 숨김   |
| ✅ Yes   | ❌ No     | ❌ 숨김   |

**표시 조건**: `!hasSubmittedReport && interviewLimit?.canInterview`

### 면접 시작 전: 경고 모달

| 제출 완료 | 횟수 제한 설정 | 모달 표시 |
|----------|-------------|-------------|
| ❌ No    | ✅ 있음     | ❌ 표시 안 함 |
| ❌ No    | ❌ 없음     | ❌ 표시 안 함 |
| ✅ Yes   | ✅ 있음     | ✅ 표시함     |
| ✅ Yes   | ❌ 없음     | ❌ 표시 안 함 |

**표시 조건**: `interviewLimit?.limit && hasSubmittedReport`

## 🔗 관련 파일

### 수정 대상
- `src/components/contents/custom-result/company2/result.tsx` (Phase 1)
- `src/components/features/interview-limit-confirmation-modal/interview-limit-confirmation-modal.tsx` (Phase 2)

### 신규 작성
- `src/components/features/interview-limit-confirmation-modal/hooks/use-get-interview-sessions.hook.ts` (Phase 2)

### 참조
- `src/components/contents/interview-setup/check-job-state/check-job-state.tsx` (모달 사용 위치)
- `src/components/features/interview-limit-confirmation-modal/hooks/use-get-interview-limit.hook.ts` (기존)
- `src/components/contents/custom-result/company2/hooks/use-get-interview-sessions.hook.ts` (참고 원본)

## 📝 비고

- company2 전용 커스텀 구현이므로 다른 기업에는 영향이 없음
- 제출 완료 상태는 `report_submission_state === 'submitted'`로 판정
- 횟수 제한 유무는 `interviewLimit?.limit`의 존재로 판정(`null`이 아니면 제한 있음)
