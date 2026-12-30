# company2 대상 최초 제출 모달 중복 표시 버그의 조사와 수정 방침

## 1. 버그 개요

### 문제 현상
- **현상**: company2 대상 결과 화면에서, 제출 완료(submitted) 리포트인데도 페이지를 새로고침하면 최초 제출 모달이 다시 표시된다
- **영향**: 「나중에 결정」을 선택하면 제출 완료 상태가 「제출 예정」으로 바뀌어 버린다(데이터 정합성 문제)
- **중요도**: 높음

### 재현 절차
1. 면접 실시
2. 진입 화면의 리포트 제출 모달에서 「제출한다」를 눌러 제출 완료로 만든다
3. 진입 화면에서 새로고침하면 모달이 다시 표시된다
4. 「나중에 결정」을 누르면 제출 완료 → 제출 예정으로 변경된다

## 2. 원인 분석

### 현재 구현(`result.tsx` 58-63행)
```typescript
// 페이지 진입 시 최초 제출 확인 모달 표시
useEffect(() => {
  if (reportStatus && reportStatus !== 'creating') {
    setModalType(MODAL_TYPE.INITIAL_SUBMIT);
    setTargetSessionId(sessionId);
  }
}, [reportStatus, sessionId]);
```

### 문제점
1. **reportStatus**는 리포트의 작성 상태('creating', 'completed', 'delayed')를 나타낸다
2. 리포트의 **제출 상태**(planned, submitted, declined)는 별도 데이터로 관리된다
3. 현재 조건에서는 리포트 작성이 완료되면 **제출 상태와 관계없이** 모달이 표시된다

### 데이터 모델 이해
- **reportStatus**: 리포트 작성 진행 상황
  - 'creating': 작성 중
  - 'completed': 작성 완료
  - 'delayed': 작성 지연

- **reportSubmissionState**: 리포트의 제출 상태(별도 관리)
  - 'planned': 제출 예정(기본값)
  - 'submitted': 제출 완료(변경 불가)
  - 'declined': 제출하지 않음

## 3. 수정 방침

### 현재 API 분석

#### 1. 여러 리포트의 기본 정보
`GET /api/feedback-reports/users/{userId}/jobs/{jobId}`
- ✅ 여러 리포트 조회 가능
- ❌ 제출 상태(reportSubmissionState)가 포함되어 있지 않음

#### 2. 단일 리포트의 제출 상태  
`GET /api/jobs/{jobId}/sessions/{sessionId}/interview-reports/submission-state`
- ✅ 제출 상태 조회 가능
- ❌ 세션 1개만 가능

### 문제의 본질
- 동일 사용자·동일 job에서 여러 번 면접 가능
- **여러 리포트 중에 이미 제출 완료(submitted)인 것이 있는지 판단하고 싶다**
- 제출 완료가 있으면 새 면접에서도 모달을 표시하지 않는다
- **특정 사용자의 특정 job에 대한 전체 리포트의 제출 상태를 일괄 조회하는 API가 없다**

### 방침 A: 기존 API 확장(채택)
**`/api/feedback-reports/users/{userId}/jobs/{jobId}`에 제출 상태 추가**

#### 구현 내용
1. API 응답에 `submission_state` 필드 추가
2. `InterviewReport` 테이블과 JOIN해 제출 상태 조회
3. 프런트엔드에서 제출 완료(submitted) 리포트의 존재 체크
4. 제출 완료가 있으면 모달을 표시하지 않음

#### 확장 후 API 응답 예
```typescript
{
  history: [
    {
      id: "1",
      session_id: "session1", 
      generated_at: "2025-09-25T10:00:00Z",
      submission_state: "submitted"  // 추가
    },
    {
      id: "2", 
      session_id: "session2",
      generated_at: "2025-09-25T11:00:00Z", 
      submission_state: "planned"    // 추가
    }
  ]
}
```

#### 장점
- API 1회 호출로 전체 리포트의 제출 상태 조회
- 성능이 좋음
- 기존 FeedbackReportList도 활용 가능

#### 단점
- 기존 API 변경이 필요
- 영향 범위가 다소 큼(단, 하위 호환성은 유지 가능)

### 방침 B: 여러 API 호출(미채택)
1. 전체 리포트 조회
2. 각 세션의 제출 상태를 개별 조회

#### 단점
- N+1 문제 발생(리포트 수만큼 API 호출)
- 성능이 나쁨

## 4. 구현 상세(방침 A)

### 4.1 백엔드: API 확장

#### 변경 대상 파일
`src/app/api/feedback-reports/users/[userId]/jobs/[jobId]/route.ts`

#### 구현 내용
```typescript
// InterviewReport 테이블과 JOIN해 제출 상태 조회
const feedbackReports = await prisma.feedbackReport.findMany({
  where: {
    interviewSession: {
      userId: userId,
      jobId: jobId,
    },
    deleted: false,
  },
  select: {
    id: true,
    sessionId: true,
    generatedAt: true,
    interviewSession: {
      select: {
        interviewReport: {
          select: {
            reportSubmissionState: true,
          },
        },
      },
    },
  },
});

const serializedReports = feedbackReports.map((report) => ({
  id: report.id.toString(),
  session_id: report.sessionId.toString(),
  generated_at: report.generatedAt.toISOString(),
  submission_state: report.interviewSession?.interviewReport?.reportSubmissionState || null, // 추가
}));
```

### 4.2 프런트엔드: FeedbackHistory 타입 확장

#### 변경 대상 파일
`src/components/features/feedback-report-list/hooks/use-get-feedback-history.hook.ts`

#### 구현 내용
```typescript
export interface FeedbackHistory {
  id: string;
  generated_at: string;
  session_id: string;
  submission_state: 'planned' | 'submitted' | 'declined' | null; // 추가
}
```

### 4.3 모달 표시 조건 수정

#### 변경 대상 파일
`src/components/contents/custom-result/company2/result.tsx`

#### 구현 내용
```typescript
const reportStatus = useReportStatus(sessionId);
const { history, isLoading } = useGetFeedbackHistory(session?.user?.id, session?.user?.job_id);

// 제출 완료 리포트가 있는지 체크
const hasSubmittedReport = history.some(report => report.submission_state === 'submitted');

useEffect(() => {
  // 리포트 작성이 완료되었고 제출 완료 리포트가 없는 경우에만 표시
  if (reportStatus && reportStatus !== 'creating' && 
      !isLoading && 
      !hasSubmittedReport) {
    setModalType(MODAL_TYPE.INITIAL_SUBMIT);
    setTargetSessionId(sessionId);
  }
}, [reportStatus, hasSubmittedReport, isLoading, sessionId]);
```

### 4.4 고려 사항
- **하위 호환성**: 기존 필드는 변경하지 않고 `submission_state`만 추가
- **NULL 값 처리**: InterviewReport가 없으면 null 반환
- **성능**: 쿼리 1회로 전체 데이터 조회(JOIN 사용)

## 5. 요건과의 정합성 확인

### 요건 정의서(`20250512_report-submission-feature.md`) 기준
- ✅ 「제출 완료(submitted)」 상태에서는 다른 상태로 변경 불가
- ✅ 수동 제출은 즉시 기업에 전송됨(취소 불가)
- ✅ 동시에 「제출 예정」이 될 수 있는 것은 같은 모집 안에서 면접 1건뿐

### 모달 표시 조건의 올바른 요건
**표시해야 하는 경우**:
- 리포트 작성이 완료됨
- 그리고 제출 상태가 미확정 또는 제출 예정

**표시해서는 안 되는 경우**:
- 제출 완료(submitted): 취소할 수 없으므로
- 제출하지 않음(declined): 이미 명시적으로 선택했으므로

## 6. 테스트 계획

### 단위 테스트
- [ ] 제출 완료인 경우 모달이 표시되지 않을 것
- [ ] 미제출(null)인 경우 모달이 표시될 것
- [ ] 제출 예정인 경우 모달이 표시될 것
- [ ] 제출하지 않음인 경우 모달이 표시되지 않을 것

### 결합 테스트
- [ ] 신규 면접 완료 후의 정상 흐름
- [ ] 제출 완료 리포트를 새로고침할 때의 동작
- [ ] 제출 상태 변경 후 화면 갱신

## 7. 영향 범위와 리스크

### 변경 대상 파일
1. `src/app/api/feedback-reports/users/[userId]/jobs/[jobId]/route.ts` - API 확장
2. `src/components/features/feedback-report-list/hooks/use-get-feedback-history.hook.ts` - 타입 정의 확장
3. `src/components/contents/custom-result/company2/result.tsx` - 모달 표시 로직 수정

### 영향 범위
- **백엔드**: FeedbackReportList 조회 API에 필드 추가(하위 호환성 있음)
- **프런트엔드**: company2 대상 결과 화면의 최초 제출 모달 표시만
- **기존 기능**: 다른 브랜드나 FeedbackReportList의 기존 기능에는 영향 없음

### 리스크와 대책
| 리스크 | 대책 |
| --- | --- |
| API 호출 증가에 따른 성능 영향 | 최초 1회만 조회(useEffect 의존 배열로 제어) |
| 기존 정상 동작에 대한 영향 | 충분한 테스트와 스테이징 환경에서의 검증 |

## 8. 구현 일정

- 구현: 1시간
- 테스트: 30분
- 리뷰 대응: 30분

## 9. 질문·확인 사항

1. **방침 A(최소한의 수정)와 방침 B(FeedbackReportList 활용) 중 어느 쪽을 채택해야 할까?**
   - 권장: 방침 A(영향 범위가 최소)

2. **제출 상태가 null(미작성)인 경우에도 모달을 표시해도 될까?**
   - 권장: 표시한다(최초 면접 후의 정상 흐름)

3. **세션 중의 표시 이력 관리가 필요할까?**
   - 권장: 불필요(새로고침 시 재표시만 막으면 충분)