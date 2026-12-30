# company21 폼 저장 문제 조사·수정 기록

## 날짜
2026-01-01

## 문제 개요

### 증상
- company21의 폼 입력이 저장되지 않는다
- 전송 버튼을 눌러도 저장되지 않는다
- 입력 후 페이지를 벗어나면 입력 내용이 사라진다

### 대상
- URL: `http://localhost:3000/?company_code=company21&job_code=company21`
- questionGroupId: `company21-interview-v1`

---

## 조사 결과

### 근본 원인

#### 원인 1: autoStart=false일 때 세션 초기화를 건너뛴다

**파일**: `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts`

```typescript
// 수정 전
if (config.autoStart === false) {
  return;  // 세션 자동 초기화를 건너뜀 → isSessionInitialized가 false로 남는다
}
```

company21 설정에는 `autoStart: false`가 지정되어 있어 세션 초기화가 실행되지 않고, `isSessionInitialized`가 영구히 `false`로 남아 있었다.

#### 원인 2: 답변 데이터 읽기를 건너뛴다

**파일**: `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts`

```typescript
// 수정 전
if (!userId || !jobId || !isSessionInitialized) return;
```

`isSessionInitialized`가 `false`이므로 기존 답변 데이터를 읽는 처리도 건너뛰고 있었다.

---

## 수정 내용

### 설계 방침
`isSessionReady`를 통일된 「폼 조작 가능 상태」 플래그로 도입한다:
- `autoStart=true`: 세션 초기화 성공 시 `isSessionReady=true`
- `autoStart=false`: 세션이 필요 없으므로 즉시 `isSessionReady=true`

### 1. use-form-manager.hook.ts

#### 변경점
1. `isSessionReady` 상태 추가
2. 모든 판정 조건을 `isSessionReady`로 통일

```typescript
// 추가
const [isSessionReady, setIsSessionReady] = useState(false);

// 세션 초기화 로직(isSessionReady로 재실행 방지)
if (!userId || !jobId || isSessionReady) return;

if (config.autoStart === false) {
  setIsSessionReady(true);  // 세션 없이 준비 완료
  return;
}

// 세션 초기화 성공 시
if (session) {
  setIsSessionInitialized(true);
  setIsSessionReady(true);  // 둘 다 true로
}

// 답변 읽기 로직(isSessionReady로만 판정)
if (!userId || !jobId || !isSessionReady) return;
```

### 2. interview-forms.tsx

#### 변경점
1. 로딩 조건을 `isSessionReady`로 통일
2. 이동 대상을 항상 index 0으로 통일

```typescript
// 로딩 조건(isSessionReady로 통일)
if (!isSessionReady) {
  return <Loading />;
}

// 이동 대상(항상 index 0)
pushWithQuery(`/interview-forms/${questionGroupId}/0`);
```

---

## 수정 파일 목록

| 파일 | 변경 내용 |
|---------|---------|
| `src/components/contents/interview-forms/hooks/use-form-manager.hook.ts` | isSessionReady 추가, 판정 로직 통일 |
| `src/components/contents/interview-forms/interview-forms.tsx` | 로딩 조건·이동 대상 단순화 |
| `src/components/contents/interview-forms/hooks/use-form-manager.hook.test.ts` | 테스트 신규 작성(15개 테스트) |

---

## 테스트 결과

```
 ✓ src/components/contents/interview-forms/hooks/use-form-manager.hook.test.ts (15 tests) 546ms

 Test Files  1 passed (1)
      Tests  15 passed (15)
```

### 테스트 커버리지
- autoStart=true(기존 동작): 테스트 4개
- autoStart=false(신규 동작): 테스트 4개
- handleDataChange: 테스트 3개
- getInitialValue: 테스트 2개
- 세션 미취득 시: 테스트 2개

---

## 품질 체크 결과

| 체크 | 결과 |
|---------|------|
| `npm run format` | PASS |
| `npm run type-check` | PASS |
| `npm run test` | PASS(15개 테스트 전부 통과) |

---

## 검증 항목

- [ ] company21에서 폼 입력이 저장된다
- [ ] 페이지를 벗어난 뒤에도 입력 내용이 복원된다
- [ ] 전송 버튼으로 완료 처리가 올바르게 된다
- [ ] 다른 autoStart=false 설정(company19, company2 등)도 정상 동작
- [ ] autoStart=true 설정(template-sample 등)에 영향이 없다

---

## 관련 문서

- 계획서: `/Users/dev1/.claude/plans/dreamy-marinating-wozniak.md`
- 요건 정의서: `docs/requirements/20250911_ai-case-interview.md`

---

## 배운 점

1. **isSessionReady로 통일**: 복잡한 조건 분기(`isSessionInitialized || (config.autoStart === false && isSessionReady)`)는 `isSessionReady` 하나로 통일할 수 있다

2. **상태의 의미를 명확히**:
   - `isSessionInitialized`: 세션이 API로 생성됐는가
   - `isSessionReady`: 폼 조작이 가능한가(세션 유무와 관계없이)

3. **이동 대상 통일**: 부모 페이지(`/interview-forms/[questionGroupId]`)가 인트로이므로 `questions[0]`은 항상 폼 본체다. autoStart 설정과 관계없이 항상 index 0으로 이동
