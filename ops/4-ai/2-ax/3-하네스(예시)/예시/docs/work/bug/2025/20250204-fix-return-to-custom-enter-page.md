# 착지 화면에서 재면접 시 쿼리 파라미터 인계 수정

## 문제 개요

착지 화면(custom-result)에서 「다시 실시」 버튼으로 셋업 화면으로 이동한 뒤, 「뒤로」 버튼으로 커스텀 enter-name 화면(enter-name-xxx 등)으로 돌아가지 못하고 일반 `/interview-setup/enter-name`으로 이동해 버린다.

**보고 대상 기업**: company2, company72, company76(default-limited)

## 원인 분석

### 근본 원인

착지 화면의 「다시 실시」 버튼에서 `pushWithQuery('/interview-setup/camera-check')`를 호출하지만, **착지 화면의 URL에는 쿼리 파라미터(company_code, job_code)가 포함되어 있지 않아** 다음 화면으로 인계되지 않는다.

### 영향 흐름

```
1. 착지 화면 URL: /interview-results/custom/company2/[sessionId]
   └─ 쿼리 파라미터 없음

2. 「다시 실시」 버튼 클릭
   └─ pushWithQuery('/interview-setup/camera-check')
   └─ 쿼리 파라미터 없이 이동

3. camera-check 화면
   └─ Redis 키 ${jobCode}:${companyCode}:interviewSetupUrl을 검색
   └─ jobCode/companyCode가 null이라 취득 실패

4. 「뒤로」 버튼 클릭
   └─ fallback으로 /interview-setup/enter-name으로 이동
   └─ 커스텀 화면으로 돌아갈 수 없음 ❌
```

## 대응 상황 목록

### 수정 전 상태

| 기업 | 파일 | handleRetryInterview | handlePopState | 상태 |
|-----|---------|---------------------|----------------|------|
| company31 | `company31/result.tsx` | ✅ 쿼리 전달 완료 | ✅ 고정 경로 | 대응 완료 |
| company60 | `city-company60/result.tsx` | ✅ 쿼리 전달 완료 | ✅ 고정 경로 | 대응 완료 |
| company2 | `company2/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| company76 등 | `default-limited/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| ATS1 연동 | `ats1/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| company11 | `company11/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| company28 | `company28/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| company7 | `company7/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| company59 HD | `company59-hd/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |
| company3 | `company3/result.tsx` | ❌ 쿼리 없음 | ❌ 쿼리 없음 | **수정 필요** |

### 수정 후 상태

| 기업 | 파일 | handleRetryInterview | handlePopState | 상태 |
|-----|---------|---------------------|----------------|------|
| company31 | `company31/result.tsx` | ✅ 쿼리 전달 완료 | ✅ 고정 경로 | 대응 완료(수정 불필요) |
| company60 | `city-company60/result.tsx` | ✅ 쿼리 전달 완료 | ✅ 고정 경로 | 대응 완료(수정 불필요) |
| company2 | `company2/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| company76 등 | `default-limited/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| ATS1 연동 | `ats1/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| company11 | `company11/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| company28 | `company28/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| company7 | `company7/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| company59 HD | `company59-hd/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |
| company3 | `company3/result.tsx` | ✅ 쿼리 전달 | ✅ 쿼리 전달 | **수정 완료** |

## 수정 내용

### 올바른 구현 패턴(company31 참조)

```typescript
// 세션에서 company_code/job_code를 취득
const companyCode = session?.user?.company_code;
const jobCode = session?.user?.job_code;

// handleRetryInterview: 쿼리 파라미터를 명시적으로 전달
const handleRetryInterview = () => {
  const queryParams: Record<string, string> = {};
  if (companyCode) queryParams.company_code = companyCode;
  if (jobCode) queryParams.job_code = jobCode;
  pushWithQuery('/interview-setup/camera-check', queryParams);
};

// handlePopState: 브라우저 뒤로 가기 때도 마찬가지
useEffect(() => {
  window.history.pushState(null, '', window.location.pathname);
  const handlePopState = () => {
    const queryParams: Record<string, string> = {};
    if (companyCode) queryParams.company_code = companyCode;
    if (jobCode) queryParams.job_code = jobCode;
    pushWithQuery('/interview-setup/camera-check', queryParams);
  };
  window.addEventListener('popstate', handlePopState);

  return () => {
    window.removeEventListener('popstate', handlePopState);
  };
}, [pushWithQuery, companyCode, jobCode]);
```

## 수정 파일 상세

| 파일 | 수정 행 | 수정 내용 |
|---------|-------|---------|
| `company2/result.tsx` | L41-43, L85-88, L156-161 | companyCode/jobCode 취득 추가, handleRetryInterview 수정, handlePopState 수정 |
| `default-limited/result.tsx` | L41-43, L85-88, L159-164 | 위와 같음 |
| `ats1/result.tsx` | L41-43, L85-88, L154-159 | 위와 같음 |
| `company11/result.tsx` | L20-22, L37-40, L48-53 | 위와 같음 |
| `company28/result.tsx` | L22-24, L39-42, L50-55 | 위와 같음 |
| `company7/result.tsx` | L20-22, L37-40, L48-53 | 위와 같음 |
| `company59-hd/result.tsx` | L20-22, L37-40, L48-53 | 위와 같음 |
| `company3/result.tsx` | L20-22, L37-40, L44-49 | 위와 같음 |

## 검증 방법

### 수동 테스트

1. 각 기업의 커스텀 착지 화면에서 「다시 실시」 버튼을 클릭
2. camera-check 화면에서 「뒤로」 버튼을 클릭
3. 커스텀 enter-name 화면(기업 고유 입력 화면)으로 이동하는지 확인
4. 브라우저 뒤로 가기에서도 동일하게 동작하는지 확인

### 품질 체크

```bash
npm run format      # ✅ 통과
npm run type-check  # ✅ 통과
npm run lint        # ✅ 통과(신규 에러·경고 없음)
```

## 비고

- `company31`과 `city-company60`은 이미 올바르게 구현되어 있어 수정 대상 외
- `handlePopState`의 `useEffect` 의존 배열도 `[pushWithQuery, companyCode, jobCode]`로 갱신해 ESLint 경고를 방지
