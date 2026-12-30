# Redis Cache Performance Test Guide

React Query를 사용한 Redis fetch 캐싱 효과 검증 가이드

## 🎯 목적

`use-redis.ts`에 React Query를 도입하기 전후의 성능을 비교해, 캐싱에 따른 개선 효과를 정량적으로 측정한다.

---

## 📋 전제 조건

- `@tanstack/react-query`가 설치되어 있음
- `src/utils/log.ts`에 Logger 통합판이 구현되어 있음
- `src/app/providers.tsx`에 QueryClientProvider가 적용되어 있음
- `src/hooks/use-redis.ts`가 갱신되어 있음

---

## 🔧 측정 방법

### Step 1: 플래그 전환

**파일**: `src/hooks/use-redis.ts`

```typescript
// Line 22 부근
const USE_REACT_QUERY = true; // ← 여기만 전환하면 된다!
```

- `true`: React Query 버전 (캐싱 활성화)
- `false`: Legacy 버전 (캐싱 없음)

### Step 2: 브라우저 콘솔에서 측정

#### A. Legacy 버전 측정

```javascript
// 1. USE_REACT_QUERY = false로 설정
// 2. 브라우저 재시작 (Cmd+Shift+Delete로 캐시 삭제)
// 3. 면접 설정 화면으로 이동
//    http://localhost:3000/interview-setup/enter-name

// 4. 콘솔에서 확인
logger.getPerf();

// 5. CSV 출력
console.log(logger.getPerfCSV());

// 6. 초기화
logger.clear();
```

#### B. React Query 버전 측정

```javascript
// 1. USE_REACT_QUERY = true로 설정
// 2. 브라우저 재시작 (캐시 삭제)
// 3. 같은 절차로 측정
```

---

## 🧪 권장 테스트 시나리오

### Scenario 1: Cold Start (첫 로드)

**목적**: 첫 접속 시 성능 비교

```bash
1. 브라우저 캐시 삭제 (Cmd+Shift+Delete)
2. /interview-setup/enter-name에 접속
3. 콘솔 로그 확인
   - [Redis Perf] GET xxx [Legacy/RQ]: XXXms
   - [Redis Cache] xxx - ✅ HIT / ❌ MISS
```

**예상 결과**:

- Legacy: 모두 MISS, API 호출 있음 (~200-300ms)
- React Query: 모두 MISS, API 호출 있음 (~200-300ms)
- **차이는 거의 없음** (첫 접속은 둘 다 fetch 필요)

---

### Scenario 2: Warm Cache (두 번째 이후 로드)

**목적**: 캐시 효과 측정

```bash
1. /interview-setup/enter-name에 접속
2. 같은 페이지 새로고침 (F5)
3. 콘솔 로그 확인
```

**예상 결과**:

- Legacy: 모두 MISS, API 호출 있음 (~200-300ms)
- React Query: 모두 HIT, **API 호출 없음** (~0-5ms)
- **개선율: 95-98%** ⚡⚡⚡

---

### Scenario 3: 연속 페이지 이동

**목적**: 여러 페이지에 걸친 캐시 효과 측정

```bash
1. 면접 설정 플로우를 순서대로 진행
   /interview-setup/enter-name (key 3개 fetch)
   ↓
   /interview-setup/camera-check (key 1개 fetch)
   ↓
   /interview-setup/mic-check (key 1개 fetch)
   ↓
   /interview-setup/speaker-check (key 1개 fetch)
   ↓
   /interview-setup/select-interviewer (key 1개 fetch)

2. 각 페이지에서 콘솔 로그 확인
3. logger.getPerf()로 통계 확인
```

**예상 결과**:

- Legacy: 각 페이지에서 매번 fetch (합계 7회 × ~250ms = ~1750ms)
- React Query: 처음만 fetch, 이후 캐시 (처음만 ~750ms, 이후 ~0ms)
- **개선율: 70-80%** ⚡⚡

---

### Scenario 4: 면접 화면 (최대 효과)

**목적**: 효과가 가장 큰 use-interview-session으로 측정

**파일**: `src/hooks/use-interview-session.ts`

```typescript
// Line 39-45: key 5개를 동시에 fetch
const [selectedInterviewer, usernameKana, usernameKanji, nameOfUniversity, history] = await Promise.all([
  getValue(`${hashedEmail}:selectedInterviewer`),
  getValue(`${hashedEmail}:usernameKana`),
  getValue(`${hashedEmail}:usernameKanji`),
  getValue(`${hashedEmail}:nameOfUniversity`),
  getValue(`session:${sessionId}:interviewHistory`),
]);
```

```bash
1. /interview/self-pr/[sessionId]에 접속
2. 콘솔 로그 확인
3. 같은 페이지 새로고침
4. API 호출 횟수 비교
```

**예상 결과**:

- Legacy: API 5회 호출 (5 × ~250ms = ~1250ms)
- React Query (첫 번째): API 5회 호출 (~1250ms)
- React Query (두 번째): **API 0회 호출** (~0ms)
- **개선율: 100%** ⚡⚡⚡

---

## 📊 데이터 수집과 분석

### 콘솔에서 통계 확인

```javascript
// 전체 통계
logger.getPerf();
// 출력 예:
// {
//   "GET user:xxx:name [RQ]": {
//     count: 10,
//     average: 2.5,
//     median: 2.0,
//     min: 1.5,
//     max: 5.0,
//     p95: 4.5
//   },
//   "GET user:xxx:name [Legacy]": {
//     count: 10,
//     average: 245.3,
//     median: 240.0,
//     min: 220.0,
//     max: 280.0,
//     p95: 270.0
//   }
// }

// CSV 출력
console.log(logger.getPerfCSV());

// 특정 키의 통계
logger.getStats('GET user:xxx:name [RQ]');

// 초기화
logger.clear();
```

### 비교표 작성

```
| 시나리오 | Legacy (ms) | React Query (ms) | 개선율 | API 호출 횟수 |
|---------|-------------|-----------------|--------|----------------|
| Cold Start | 250 | 250 | 0% | 5회 vs 5회 |
| Warm Cache | 250 | 2 | 99.2% | 5회 vs 0회 |
| 연속 이동 | 1750 | 750 | 57% | 7회 vs 3회 |
| 면접 화면(두 번째) | 1250 | 0 | 100% | 5회 vs 0회 |
```

---

## 🔍 확인 포인트

### 1. 콘솔 로그

```
✅ 정상 로그 예:

[Redis Perf] GET user:xxx:name [RQ]: 2.5ms
[Redis Cache] user:xxx:name - ✅ HIT

[Redis Perf] GET user:xxx:email [Legacy]: 245.3ms
[Redis Cache] user:xxx:email - ❌ MISS
```

### 2. Network 탭

- Legacy 버전: 매번 `/api/redis/xxx`로 요청
- React Query 버전: 처음만 요청, 이후 없음

### 3. React DevTools (옵션)

React Query DevTools를 설치한 경우:

```bash
npm install @tanstack/react-query-devtools
```

```typescript
// src/app/providers.tsx
import { ReactQueryDevtools } from '@tanstack/react-query-devtools';

// QueryClientProvider 안에 추가
<ReactQueryDevtools initialIsOpen={false} />
```

---

## ✅ 검증 체크리스트

### 구현 확인

- [ ] `@tanstack/react-query` 설치 완료
- [ ] `providers.tsx`에 QueryClientProvider 추가 완료
- [ ] `use-redis.ts` 갱신 완료
- [ ] `log.ts`에 Logger 통합판 구현 완료

### Legacy 버전 테스트

- [ ] `USE_REACT_QUERY = false` 설정
- [ ] Cold Start 측정 완료
- [ ] Warm Cache 측정 완료
- [ ] 연속 이동 측정 완료
- [ ] CSV 출력 저장

### React Query 버전 테스트

- [ ] `USE_REACT_QUERY = true` 설정
- [ ] Cold Start 측정 완료
- [ ] Warm Cache 측정 완료
- [ ] 연속 이동 측정 완료
- [ ] CSV 출력 저장

### 분석

- [ ] 개선율 계산 완료
- [ ] 비교표 작성 완료
- [ ] API 호출 횟수 확인 완료
- [ ] 부작용 확인 (데이터 정상 여부)

---

## 🐛 트러블슈팅

### Q: 콘솔에 로그가 표시되지 않는다

```javascript
// 브라우저 콘솔에서 확인
console.log('logger available:', typeof logger !== 'undefined');
console.log('USE_REACT_QUERY:', USE_REACT_QUERY); // ← 이건 불가능, 파일에서 확인
```

### Q: 캐시가 삭제되지 않는다

```javascript
// React Query 캐시를 수동 삭제
queryClient.clear();

// 브라우저 캐시 삭제
// Cmd+Shift+Delete (Mac) / Ctrl+Shift+Delete (Windows)
```

### Q: 데이터를 제대로 가져오지 못한다

```javascript
// React Query의 캐시 상태 확인
queryClient.getQueryData(['redis', 'user:xxx:name']);

// 캐시를 무효화해 테스트
queryClient.invalidateQueries({ queryKey: ['redis'] });
```

---

## 📝 리포트 작성 예

```markdown
## Redis Cache Performance Test Results

### 테스트 환경

- Date: 2025-01-XX
- Browser: Chrome 131.0
- Device: MacBook Pro M1
- Network: Local Development

### 측정 결과

#### Scenario 1: Cold Start

| Version     | Average (ms) | Improvement |
| ----------- | ------------ | ----------- |
| Legacy      | 245.3        | -           |
| React Query | 242.1        | 1.3%        |

#### Scenario 2: Warm Cache

| Version     | Average (ms) | Improvement      |
| ----------- | ------------ | ---------------- |
| Legacy      | 248.7        | -                |
| React Query | 2.5          | **99.0%** ⚡⚡⚡ |

#### Scenario 3: 연속 이동 (5페이지)

| Version     | Total (ms) | API Calls | Improvement    |
| ----------- | ---------- | --------- | -------------- |
| Legacy      | 1,750      | 7회       | -              |
| React Query | 750        | 3회       | **57.1%** ⚡⚡ |

### 결론

React Query 도입으로 두 번째 이후 접속에서 **99%의 속도 개선**을 달성.
사용자 경험이 크게 향상될 것으로 기대된다.

### 다음 단계

- [ ] 운영 환경에서의 성능 테스트
- [ ] DevTools 도입 검토
- [ ] 캐시 전략 최적화
```

---

## 🎓 참고 자료

- [React Query 공식 문서](https://tanstack.com/query/latest)
- [Performance API](https://developer.mozilla.org/en-US/docs/Web/API/Performance)
- [Chrome DevTools Performance](https://developer.chrome.com/docs/devtools/performance/)

---

이상으로 측정을 시작할 수 있습니다! 🚀
