# 면접 → 면담 텍스트 치환 설계 문서

## 배경·목적

company39 기업의 사용자에게 서비스상의 「면접」은 실제로는 「면담」이다.
현재 `counseling` 메커니즘으로 **인사말**과 **결과 화면 헤더**만 전환되어 있지만,
그 외 화면에서는 「면접」이 그대로 표시되어 사용자 경험에 일관성이 없다.

**목표**: company39 기업 사용자가 플로 안에서 보는 모든 「면접」 텍스트를 「면담」으로 전환한다.

---

## 현재의 counseling 전환 구조

| 전환 완료 위치 | 구현 위치 | 방식 |
|----------------|---------|--------|
| 인사말(「면담을 담당하는~」) | `src/types/interviewers.ts:281` | `templateKey === 'counseling' ? '면담' : '면접'` |
| 결과 화면 헤더 | `src/utils/company-custom-helper.ts:127` | `resultPageConfig.headerText` 로 개별 덮어쓰기 |

**결론: 기존 구조만으로는 ⓪~⑩의 화면 텍스트 전환을 감당할 수 없다. 새로운 구조가 필요.**

---

## 전환 대상 화면과 구체적인 텍스트

### ⓪ 정보 입력 화면
**파일**: `src/components/contents/interview-setup/enter-name-only/enter-name-only.tsx`

| 행 | 현재 텍스트 | 치환 후 |
|----|-------------|--------|
| 33 | 「당신의 이름(한자와 읽는 법)을 입력해 주세요. **면접** 중에는 입력한 이름으로 불립니다.」 | 「~**면담** 중에는~」 |

### ① 면접 담당자 선택 화면
**파일**: `src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx`

| 행 | 현재 텍스트 | 치환 후 | 비고 |
|----|-------------|--------|------|
| 64 | 「**면접 담당자**를 선택해 주세요.」 | 「**담당자**를 선택해 주세요.」 | 에러 메시지 |
| 85 | 「**면접 담당자** 저장에 실패했습니다.~」 | 「**담당자** 저장에 실패했습니다.~」 | 에러 메시지 |
| 104 | 「**면접 담당자** 저장에 실패했습니다.~」 | 위와 같음 | 에러 메시지 |
| 126 | 「**면접 담당자** 취득에 실패했습니다.~」 | 「**담당자** 취득에 실패했습니다.~」 | 에러 메시지 |
| 146 | 「**면접 담당자**」 | 「**담당자**」 | 제목 |
| 151 | 「담당할 **면접 담당자**를 선택해 주세요.~」 | 「**면담**할 담당자를 선택해 주세요.~」 | 설명문(기본값: 「**면접**할 담당자를~」) |
| 180 | 「**면접** 시작하기」 | 「**면담** 시작하기」 | 버튼 |

> **결정 사항**: 「면접 담당자」→「담당자」를 채택(「면담 담당자」는 부자연스럽기 때문)

### ② 면접 시작 시 모달(횟수 제한)
**파일**: `src/components/features/interview-limit-confirmation-modal/interview-limit-confirmation-modal.tsx`

| 행 | 현재 텍스트 | 치환 후 |
|----|-------------|--------|
| 81 | 「**면접**을 시작하시겠습니까?」 | 「**면담**을 시작하시겠습니까?」 |
| 82 | 「**면접** 실시 횟수의 상한에 도달했습니다」 | 「**면담** 실시 횟수의 상한에 도달했습니다」 |
| 92 | 「결과 화면에서 **면접** 결과를 확인해 주세요.」 | 「~**면담** 결과를~」 |
| 98 | 「『**면접** 시작하기』를 누르면 실시 횟수가 카운트됩니다.」 | 「『**면담** 시작하기』를~」 |
| 102 | 「~『**면접** 시작하기』를 클릭해 주세요」 | 「~『**면담** 시작하기』를~」 |
| 104 | 「중도 퇴장, 재**면접**은 할 수 없으므로~」 | 「중도 퇴장, 재**면담**은~」 |
| 110 | 「**면접** 횟수가 상한에 도달했습니다.」 | 「**면담** 횟수가~」 |
| 114 | 「결과 화면에서 **면접** 결과를 확인해 주세요.」 | 「~**면담** 결과를~」 |
| 137 | 「**면접** 시작하기」 | 「**면담** 시작하기」 |

### ③ 면접 종료 확인 모달
**파일**: `src/components/features/exit-interview-confirm-modal/exit-interview-confirm-modal.tsx`

| 행 | 현재 텍스트 | 치환 후 |
|----|-------------|--------|
| 20 | 「**면접**을 종료하시겠습니까?」 | 「**면담**을 종료하시겠습니까?」 |

### ④⑤ 면접 중 헤더·푸터 「면접 종료하기」 버튼
**파일(푸터)**: `src/components/features/interview-footer-panel/interview-footer-panel.tsx`
**파일(헤더)**: `src/components/contents/interview-screen/components/header-panel-manager.tsx`

| 대상 | 현재 텍스트 | 치환 후 | 비고 |
|------|-------------|--------|------|
| 푸터 버튼 | 「**면접** 종료하기」 | 「**면담** 종료하기」 | `exitButtonText` props화(기본값: 「면접 종료하기」) |
| 헤더 버튼 | 「**면접** 종료하기」 | 「**면담** 종료하기」 | `HeaderPanelManager` 를 거쳐 `getInterviewTypeLabel` 을 사용 |

> **구현 방식**: `interview-footer-panel` 에 `exitButtonText` props를 추가하고, v1/v3의 부모 컴포넌트에서 `getInterviewTypeLabel` 결과를 전달한다. v2는 `HeaderPanelManager` 가 `companyCode` 를 받아 내부에서 `getInterviewTypeLabel` 을 호출한다.

### ⑥ 면접 종료 시 모달
**파일**: `src/components/features/completion-modal/completion-modal.tsx`

| 행 | 현재 텍스트 | 치환 후 |
|----|-------------|--------|
| 41 | 「수고하셨습니다. **면접**은 여기서 종료됩니다. 자동으로 종료 화면으로 이동합니다.」 | 「~**면담**은 여기서~」 |

### ⑦⑧⑨⑩ 랜딩 화면
**파일**: `src/components/contents/result/result-with-submission/result-with-submission.tsx`

| 행 | 현재 텍스트 | 치환 후 | 화면 요소 |
|----|-------------|--------|---------|
| 191 | 「이미 제출한 **면접** 결과가 있어 제출할 수 없습니다」 | 「~**면담** 결과~」 | 토스트 |
| 220 | 「**면접** 결과를 제출했습니다」 | 「**면담** 결과를~」 | 토스트 |
| 224 | 「**면접** 결과 제출에 실패했습니다」 | 「**면담** 결과~」 | 토스트 |
| 288 | 「**면접**, 수고하셨습니다!」 | ※ `resultPageConfig.headerText` 로 이미 덮어씀 | 헤더 |
| 300 | 「**면접**은 최대 {limit}회까지 실시할 수 있습니다」 | 「**면담**은 최대~」 | ⑦ 설명문 |
| 315 | 「다시 한 번 **면접** 보기」 | 「다시 한 번 **면담** 보기」 | ⑦ 버튼 |
| 388 | 「**면접** 결과를 제출 중...」/「선택한 **면접** 결과 제출하기」 | 「**면담** 결과를~」 | ⑨ 버튼 |
| 394 | 「선택한 **면접** 결과가 다음 날 AM 9:00에 자동으로 제출됩니다.」 | 「~**면담** 결과가~」 | ⑨ 하단 문구 |
| 408 | 「이 **면접**을 「제출 예정」으로 변경합니다.~」 | 「이 **면담**을~」 | 모달 |
| 414 | 「다른 「제출 예정」 **면접**은 자동으로~」 | 「~**면담**은~」 | 모달 |
| 433 | 「이 **면접**을 「제출하지 않음」으로 변경합니다.~」 | 「이 **면담**을~」 | 모달 |
| 449 | 「**면접** 결과 제출」 | 「**면담** 결과 제출」 | ⑩ 모달 헤더 |
| 453 | 「{N}회차 **면접** 결과를 기업에 제출합니다.~」 | 「~**면담** 결과를~」 | ⑩ 모달 |
| 454 | 「**면접** 결과를 기업에 제출합니다.~」 | 「**면담** 결과를~」 | ⑩ 모달 |
| 472 | 「**면접** 결과를 제출하시겠습니까?」 | 「**면담** 결과를~」 | ⑧ 모달 헤더 |
| 475 | 「**면접** 수고하셨습니다!」 | 「**면담** 수고하셨습니다!」 | ⑧ 모달 |
| 478 | 「{N}회차 **면접** 결과를 기업에 제출하시겠습니까?」 | 「~**면담** 결과를~」 | ⑧ 모달 |
| 482 | 「1회차 **면접** 결과를 제출할 수 있습니다.」 | 「~**면담** 결과~」 | ⑧ 모달 |

---

## 구현 설계

### 개요

`company-custom-helper.ts` 의 `CompanyCustomConfig` 에 `interviewTypeLabel` 필드를 추가하고,
`src/types/interviewers.ts` 에 라벨 상수와 유틸리티 함수를 정의.
각 컴포넌트에서는 템플릿 리터럴로 텍스트를 직접 조립한다.

### 설정 계층: `company-custom-helper.ts`

```typescript
// src/utils/company-custom-helper.ts 에 추가(타입 정의만)
export type InterviewTypeLabelKey = 'counseling';

interface CompanyCustomConfig {
  // ... 기존 필드 ...
  /** 「면접」 텍스트의 대체 라벨. 설정하면 UI 전체에서 「면접」이 치환된다 */
  interviewTypeLabel?: InterviewTypeLabelKey;
}

// company39 설정
company39: {
  // ... 기존 설정 ...
  interviewTypeLabel: 'counseling',  // ← 추가
}
```

### 라벨 상수와 유틸리티 함수: `interviewers.ts`

리뷰를 거쳐, 라벨 관련 로직은 기존의 `interviewers.ts` 에 모으는 방침으로 결정.

```typescript
// src/types/interviewers.ts 에 추가

/** 기본 「면접」 라벨 */
export const DEFAULT_INTERVIEW_TYPE_LABEL = '면접';

/** InterviewTypeLabelKey 별 「면접」 대체 라벨 */
export const INTERVIEW_TYPE_LABEL_MAP: Record<InterviewTypeLabelKey, string> = {
  counseling: '면담',
};

/** 기본 「면접 담당자」 라벨 */
export const DEFAULT_INTERVIEWER_TYPE_LABEL = '면접 담당자';

/** InterviewTypeLabelKey 별 「면접 담당자」 대체 라벨 */
export const INTERVIEWER_TYPE_LABEL_MAP: Record<InterviewTypeLabelKey, string> = {
  counseling: '담당자',
};

/**
 * 기업 설정에 따라 「면접」의 대체 라벨을 반환한다
 * @returns 설정이 있으면 대체 라벨(예: '면담'), 없으면 기본값 '면접'
 */
export const getInterviewTypeLabel = (companyCode?: string): string => {
  const labelKey = getInterviewTypeLabelKey(companyCode);
  if (!labelKey) return DEFAULT_INTERVIEW_TYPE_LABEL;
  return INTERVIEW_TYPE_LABEL_MAP[labelKey];
};

/**
 * 기업 설정에 따라 「면접 담당자」의 대체 라벨을 반환한다
 * @returns 설정이 있으면 대체 라벨(예: '담당자'), 없으면 기본값 '면접 담당자'
 */
export const getInterviewerTypeLabel = (companyCode?: string): string => {
  const labelKey = getInterviewTypeLabelKey(companyCode);
  if (!labelKey) return DEFAULT_INTERVIEWER_TYPE_LABEL;
  return INTERVIEWER_TYPE_LABEL_MAP[labelKey];
};
```

**설계상의 특징:**
- **암묵적인 정규식 치환을 배제**: 이전 안의 `getInterviewLabel(defaultText)` 은 내부에서 `text.replace(/면접/g, '면담')` 을 실행했으나,
  의도치 않은 치환 위험이 있어 폐지. 대신 명시적인 라벨 상수를 사용.
- **`getInterviewTypeLabel` 은 항상 문자열을 반환**: `undefined` 가 아니라 기본값 `'면접'` 을 반환하므로 호출 측의 null 체크가 불필요.
- **「면접」과 「면접 담당자」를 별도 함수로 분리**: 「면접 담당자」→「담당자」 같은 비대칭 치환을 안전하게 다룰 수 있음.

### 컴포넌트에서의 사용 패턴

```typescript
// 템플릿 리터럴로 직접 조립한다(권장 패턴)
import { getInterviewTypeLabel, getInterviewerTypeLabel } from '@/types/interviewers';

// Client Component
const { data: session } = useSession();
const companyCode = session?.user?.company_code;
const label = getInterviewTypeLabel(companyCode);

// 단순한 「면접」→「면담」 치환
<div>{`${label}을 시작하시겠습니까?`}</div>           // → 「면담을 시작하시겠습니까?」
<div>{`다시 한 번 ${label} 보기`}</div>            // → 「다시 한 번 면담 보기」
<div>{`${label} 결과를 제출했습니다`}</div>          // → 「면담 결과를 제출했습니다」

// 「면접 담당자」→「담당자」의 특수 치환
const interviewerLabel = getInterviewerTypeLabel(companyCode);
<div>{`${interviewerLabel}를 선택해 주세요.`}</div>  // → 「담당자를 선택해 주세요.」

// Server Component
const session = await getServerSession(config);
const companyCode = session?.user?.company_code;
const label = getInterviewTypeLabel(companyCode);
<div>{`${label} 중에는 입력한 이름으로 불립니다`}</div>

// Props 경유(completion-modal 등, session을 직접 갖지 않는 컴포넌트)
<CompletionModal companyCode={companyCode} ... />
```

---

## companyCode 전달 방침

| 컴포넌트 | companyCode 취득 방법 | props 추가 필요 여부 |
|--------------|-------------------|----------------|
| enter-name-only | `getServerSession()` 으로 취득 | 불필요(Server Component) |
| enter-name-school-name | `getServerSession()` 으로 취득 | 불필요(Server Component) |
| enter-name-form | props 경유(부모 Server Component에서) | 불필요(기존 props로 대응) |
| enter-name-only-form | props 경유(부모 Server Component에서) | 불필요(기존 props로 대응) |
| select-interviewer | `useSession()` 으로 이미 취득 | 불필요 |
| interview-limit-confirmation-modal | `useSession()` 으로 이미 취득 | 불필요 |
| exit-interview-confirm-modal | session 없음 | **필요: `companyCode` props 추가** |
| completion-modal | session 없음 | **필요: `companyCode` props 추가** |
| interview-footer-panel | session 없음 | **필요: `exitButtonText` props 추가**(기본값: 「면접 종료하기」) |
| header-panel-manager | session 없음 | **필요: `companyCode` props 추가** |
| confirm-modal-manager | 부모로부터 수신 | **중계: `companyCode` 를 자식 컴포넌트에 전달** |
| result-with-submission | `useSession()` 으로 이미 취득 | 불필요 |

**Props threading 플로:**
- **v1/v3**: interview-screen → `ExitInterviewConfirmModal`(`companyCode`), `CompletionModal`(`companyCode`), `InterviewHeaderPanel`(`exitButtonText`)
- **v2**: interview-screen → `HeaderPanelManager`(`companyCode`)→ `InterviewHeaderPanel`(`exitButtonText`), `ConfirmModalManager`(`companyCode`)→ `ExitInterviewConfirmModal` / `CompletionModal`
- **mobile**: interview-screen-mobile → `CompletionModal`(`companyCode`)
- **presentation**: presentation-screen → `CompletionModal`(`companyCode`)

---

## PR 구성과 진척

### PR #3410: 인프라 ✅ 머지 완료 → `release/20260325`
- `company-custom-helper.ts` 에 `interviewTypeLabel` 필드 추가(+4줄)
- `interviewers.ts` 에 라벨 상수·`getInterviewTypeLabel`·`getInterviewerTypeLabel` 추가
- company39 설정에 `interviewTypeLabel: 'counseling'` 추가
- 유닛 테스트 추가
- **기존 코드·기존 동작에 영향 없음(신규 추가만)**
- **리뷰 대응**: 함수와 라벨 상수를 `company-custom-helper.ts` → `interviewers.ts` 로 이동

### PR #3411: 셋업 화면(⓪①) ✅ 머지 완료 → `release/20260325`
- `enter-name-only.tsx` 의 텍스트 치환
- `enter-name-school-name.tsx` 의 텍스트 치환
- `enter-name-form.tsx` 의 텍스트 치환
- `enter-name-only-form.tsx` 의 텍스트 치환
- `select-interviewer.tsx` 의 텍스트 치환(7곳)
- **전제 PR: #3410**

### PR #3417: 모달·헤더·푸터(②③④⑤⑥) ✅ 머지 완료 → `release/20260325`
- `interview-limit-confirmation-modal.tsx` 의 텍스트 치환(9곳)
- `exit-interview-confirm-modal.tsx` 의 텍스트 치환 + `companyCode` props 추가
- `completion-modal.tsx` 의 텍스트 치환 + `companyCode` props 추가
- `interview-footer-panel.tsx` 에 `exitButtonText` props 추가(「면접 종료하기」→동적 전환)
- `header-panel-manager.tsx` 에 `companyCode` props 추가 + `exitButtonText` 생성
- `confirm-modal-manager.tsx` 가 `companyCode` 를 `ExitInterviewConfirmModal` / `CompletionModal` 로 중계
- 부모 interview-screen (v1/v2/v3) 에서의 `companyCode` / `exitButtonText` props threading
- `interview-screen-mobile.tsx` 에서 `CompletionModal` 에 `companyCode` 추가
- `presentation-screen.tsx` 에서 `CompletionModal` 에 `companyCode` 추가
- **전제 PR: #3410**

### PR #3418: 랜딩 화면(⑦⑧⑨⑩) ✅ 머지 완료 → `release/20260325`
- `result-with-submission.tsx` 의 텍스트 치환(18곳)
- **전제 PR: #3410**

```
PR #3410 (인프라)        ✅ 머지 완료
    ├──→ PR #3411 (셋업)              ✅ 머지 완료
    ├──→ PR #3417 (모달·헤더)         ✅ 머지 완료
    └──→ PR #3418 (랜딩 화면)         ✅ 머지 완료
```

> 모든 PR 머지 완료(2026-03-23)

---

## 테스트 전략

- **유닛 테스트**: `getInterviewTypeLabel` / `getInterviewerTypeLabel` 의 동작 확인(PR #3410 에서 추가 완료)
- **수동 테스트**: company39 기업 사용자로 플로 전체를 통과하며 확인
- **타입 체크**: 템플릿 리터럴로 라벨 상수의 타입 안전성이 보장됨

---

## 검증 커맨드

```bash
npm run format
npm run type-check
npm run lint
npm run test
```
