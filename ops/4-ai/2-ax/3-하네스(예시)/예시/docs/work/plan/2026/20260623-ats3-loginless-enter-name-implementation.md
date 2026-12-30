# ATS3 loginless용 prefill 없는 전용 페이지 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ATS3 loginless를 경유한 면접에서 다른 지원자의 개인정보가 prefill되지 않도록, prefill 취득 처리를 전혀 갖지 않는 전용 페이지 `enter-name-loginless`(성명·가나만)를 신규 작성하고, 대상 job의 라우팅을 그쪽으로 향하게 한다.

**Architecture:** 기존 enter-name 계열 페이지는 손대지 않고 전용 페이지(app / contents / features)를 자기 완결로 신규 작성한다. 검증과 사용자명 갱신은 기존 공통 hook을 재사용한다. 라우팅은 `job.interviewSetupUrl`을 전용 경로로 설정하는 seed 변경만으로 실현한다(middleware 미변경). 1차 대응이므로 제거 용이성을 최우선으로 한다.

**Tech Stack:** Next.js 14 App Router / React Server Components / NextAuth / Vitest + @testing-library/react / Prisma seed (JSON)

**설계 근거:** `docs/ats/ats3/requirements/20260622_loginless-prefill-pii-design.md`

> **개정(2026-06-23): 경로 분기 방식으로 변경.** 당초에는 job의 `interviewSetupUrl`을 전용 경로로 설정하는 방식(아래 Task 5 / 6)이었지만, 이는 job 단위라 경로를 구별하지 않고 **일반 top 동선까지 전용 페이지로 보내기** 때문에 철회했다. 대신 `loginless-entry`의 동의 후 이동 대상을 `ats_integration`으로 분기해 **ATS3 loginless 경로일 때만** `enter-name-loginless`로 이동시킨다(헬퍼 `getEnterNamePath`). **Task 5 / 6(seed 변경)은 실시하지 않으며 seed는 변경하지 않는다**. 최신 설계는 spec을 참조.

---

## 파일 구성

| 종별 | 경로 | 책무 |
|---|---|---|
| Create | `src/components/features/enter-name-loginless-form/hooks/use-enter-name-loginless-form.hook.ts` | 폼 상태와 submit 로직(prefill 없음·저장·이동). 공통 hook 재사용 |
| Create | `src/components/features/enter-name-loginless-form/hooks/use-enter-name-loginless-form.hook.test.ts` | 위 hook의 테스트(필수) |
| Create | `src/components/features/enter-name-loginless-form/enter-name-loginless-form.tsx` | 성명·가나 입력 폼 UI(hook을 쓰는 얇은 client component) |
| Create | `src/components/features/enter-name-loginless-form/index.ts` | export barrel |
| Create | `src/components/contents/interview-setup/enter-name-loginless/enter-name-loginless.tsx` | 서버 컴포넌트. prefill 취득을 전혀 갖지 않고 제목 + 폼을 배치 |
| Create | `src/components/contents/interview-setup/enter-name-loginless/index.ts` | export barrel |
| Create | `src/app/interview-setup/enter-name-loginless/page.tsx` | URL 경로(얇게 contents를 호출) |
| Modify | `prisma/seeds/development/data/jobs.json` | company3의 전체 job / company61의 `interviewSetupUrl`을 전용 경로로 |
| Modify | `prisma/seeds/production/data/jobs.json` | 위와 동일 |

**재사용하는 기존 hook(변경하지 않음):**
- `@/components/features/enter-name-form/hooks/use-name-validation.hook` … `{ errors, validateInput, checkAllInputs }`
- `@/components/features/enter-name-form/hooks/use-update-user-name.hook` … `{ updateUserName, isUpdating }`
- `@/hooks/use-redis` … `{ setValue }`, `hashEmail`
- `@/hooks/use-navigation-with-query` … `{ pushWithQuery }`

---

## Task 1: 폼 로직 hook(prefill 없음·submit)

**Files:**
- Create: `src/components/features/enter-name-loginless-form/hooks/use-enter-name-loginless-form.hook.ts`
- Test: `src/components/features/enter-name-loginless-form/hooks/use-enter-name-loginless-form.hook.test.ts`

- [ ] **Step 1: 실패하는 테스트 작성**

```typescript
/**
 * useEnterNameLoginlessForm 훅의 테스트
 *
 * ## 정상 케이스 요건
 * - 초깃값은 항상 빈 값(prefill하지 않음)
 * - handleInputChange로 성명·가나를 갱신한다
 * - handleSubmit: 입력이 타당하면 Redis 저장 → DB 갱신 → /interview-setup/browser-check로 이동
 *
 * ## 이상 케이스 요건
 * - handleSubmit: 검증을 통과하지 못하면 Redis 저장도 이동도 하지 않음
 */
import { renderHook, act } from '@testing-library/react';
import { describe, it, expect, vi, beforeEach } from 'vitest';
import { useEnterNameLoginlessForm } from './use-enter-name-loginless-form.hook';

const USER_ID = 'user-123';
const EMAIL = 'test-applicant-001@ats3.loginless.com';
const KANJI = '야마다 타로';
const KANA = '야마다 타로';

const mockSetValue = vi.fn();
const mockPushWithQuery = vi.fn();
const mockUpdateUserName = vi.fn();
const mockCheckAllInputs = vi.fn();
const mockValidateInput = vi.fn();

vi.mock('next-auth/react', () => ({
  useSession: () => ({
    data: { user: { id: USER_ID, email: EMAIL, name_kana: '', name_kanji: '', university: '', company_code: 'company61' } },
  }),
}));
vi.mock('@/hooks/use-redis', () => ({
  useRedis: () => ({ setValue: mockSetValue }),
  hashEmail: (email: string) => `hashed:${email}`,
}));
vi.mock('@/hooks/use-navigation-with-query', () => ({
  useNavigationWithQuery: () => ({ pushWithQuery: mockPushWithQuery }),
}));
vi.mock('@/components/features/enter-name-form/hooks/use-update-user-name.hook', () => ({
  useUpdateUserName: () => ({ updateUserName: mockUpdateUserName, isUpdating: false }),
}));
vi.mock('@/components/features/enter-name-form/hooks/use-name-validation.hook', () => ({
  useNameValidation: () => ({
    errors: { usernameKana: '', usernameKanji: '', nameOfUniversity: '' },
    validateInput: mockValidateInput,
    checkAllInputs: mockCheckAllInputs,
  }),
}));

const createSubmitEvent = () => ({ preventDefault: vi.fn() }) as unknown as React.FormEvent<HTMLFormElement>;

describe('useEnterNameLoginlessForm', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('정상 케이스', () => {
    it('초깃값은 항상 빈 값이다(prefill하지 않음)', () => {
      const { result } = renderHook(() => useEnterNameLoginlessForm());
      expect(result.current.usernameKanji).toBe('');
      expect(result.current.usernameKana).toBe('');
    });

    it('handleInputChange로 값을 갱신한다', () => {
      const { result } = renderHook(() => useEnterNameLoginlessForm());
      act(() => result.current.handleInputChange('usernameKanji', KANJI));
      act(() => result.current.handleInputChange('usernameKana', KANA));
      expect(result.current.usernameKanji).toBe(KANJI);
      expect(result.current.usernameKana).toBe(KANA);
    });

    it('타당한 입력이면 Redis 저장·DB 갱신·이동을 수행한다', async () => {
      mockCheckAllInputs.mockReturnValue(true);
      mockSetValue.mockResolvedValue(undefined);
      mockUpdateUserName.mockResolvedValue(undefined);

      const { result } = renderHook(() => useEnterNameLoginlessForm());
      act(() => result.current.handleInputChange('usernameKanji', KANJI));
      act(() => result.current.handleInputChange('usernameKana', KANA));
      await act(async () => {
        await result.current.handleSubmit(createSubmitEvent());
      });

      expect(mockSetValue).toHaveBeenCalledWith('hashed:' + EMAIL + ':usernameKana', KANA);
      expect(mockSetValue).toHaveBeenCalledWith('hashed:' + EMAIL + ':usernameKanji', KANJI);
      expect(mockUpdateUserName).toHaveBeenCalledWith({
        userId: USER_ID,
        usernameKana: KANA,
        usernameKanji: KANJI,
        nameOfUniversity: '',
      });
      expect(mockPushWithQuery).toHaveBeenCalledWith('/interview-setup/browser-check');
    });
  });

  describe('이상 케이스', () => {
    it('검증을 통과하지 못하면 저장도 이동도 하지 않는다', async () => {
      mockCheckAllInputs.mockReturnValue(false);
      const { result } = renderHook(() => useEnterNameLoginlessForm());
      await act(async () => {
        await result.current.handleSubmit(createSubmitEvent());
      });
      expect(mockSetValue).not.toHaveBeenCalled();
      expect(mockUpdateUserName).not.toHaveBeenCalled();
      expect(mockPushWithQuery).not.toHaveBeenCalled();
    });
  });
});
```

- [ ] **Step 2: 테스트가 실패하는 것을 확인**

Run: `npm run test -- src/components/features/enter-name-loginless-form/hooks/use-enter-name-loginless-form.hook.test.ts`
Expected: FAIL(`use-enter-name-loginless-form.hook`이 존재하지 않음)

- [ ] **Step 3: hook 구현**

```typescript
'use client';

import { FormEvent, useState } from 'react';
import { useSession } from 'next-auth/react';
import { useRedis, hashEmail } from '@/hooks/use-redis';
import { useNavigationWithQuery } from '@/hooks/use-navigation-with-query';
import { useNameValidation } from '@/components/features/enter-name-form/hooks/use-name-validation.hook';
import { useUpdateUserName } from '@/components/features/enter-name-form/hooks/use-update-user-name.hook';

/**
 * ATS3 loginless 전용 폼의 로직.
 * prefill은 일절 하지 않는다(초깃값은 항상 빈 값·Redis 재취득도 하지 않음).
 */
export const useEnterNameLoginlessForm = () => {
  const { pushWithQuery } = useNavigationWithQuery();
  const { data: session } = useSession();
  const { setValue } = useRedis();

  // prefill하지 않음: 초깃값은 항상 빈 값
  const [usernameKanji, setUsernameKanji] = useState('');
  const [usernameKana, setUsernameKana] = useState('');

  const { errors, validateInput, checkAllInputs } = useNameValidation();
  const { updateUserName, isUpdating } = useUpdateUserName();

  const hashedEmail = hashEmail(session?.user?.email ?? '');

  const handleInputChange = (name: string, value: string) => {
    validateInput(name, value);
    if (name === 'usernameKanji') setUsernameKanji(value);
    if (name === 'usernameKana') setUsernameKana(value);
  };

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();

    const isValid = checkAllInputs({ usernameKana, usernameKanji, nameOfUniversity: '' });
    if (!isValid) {
      return;
    }

    try {
      await setValue(`${hashedEmail}:usernameKana`, usernameKana);
      await setValue(`${hashedEmail}:usernameKanji`, usernameKanji);

      if (usernameKana !== session?.user?.name_kana || usernameKanji !== session?.user?.name_kanji) {
        if (session?.user?.id) {
          await updateUserName({
            userId: session.user.id,
            usernameKana,
            usernameKanji,
            nameOfUniversity: session?.user?.university || '',
          });
        } else {
          console.error('User ID is not available in the session');
        }
      }

      pushWithQuery('/interview-setup/browser-check');
    } catch (error) {
      console.error('Failed to save user information:', error);
    }
  };

  const isFormValid =
    Object.values(errors).every((error) => error === '') && usernameKana !== '' && usernameKanji !== '';

  return { usernameKanji, usernameKana, errors, handleInputChange, handleSubmit, isFormValid, isUpdating };
};
```

- [ ] **Step 4: 테스트가 통과하는 것을 확인**

Run: `npm run test -- src/components/features/enter-name-loginless-form/hooks/use-enter-name-loginless-form.hook.test.ts`
Expected: PASS(5 케이스)

- [ ] **Step 5: commit**

```bash
git add src/components/features/enter-name-loginless-form/hooks/
git commit -m "feat(ats3): ATS3 loginless 전용 폼의 로직 hook 추가"
```

---

## Task 2: 폼 컴포넌트

**Files:**
- Create: `src/components/features/enter-name-loginless-form/enter-name-loginless-form.tsx`
- Create: `src/components/features/enter-name-loginless-form/index.ts`

- [ ] **Step 1: 폼 컴포넌트 구현**

`EnterNameOnlyForm`의 UI를 답습하되, 상태·submit은 Task 1의 hook에 위임(prefill 없음).

```typescript
'use client';

import React from 'react';
import { useSession } from 'next-auth/react';
import { Button, TextInput, Icon } from '@company1-inc/component-ui';
import { getInterviewTypeLabel } from '@/types/interviewers';
import { useEnterNameLoginlessForm } from './hooks/use-enter-name-loginless-form.hook';

export const EnterNameLoginlessForm: React.FC = () => {
  const { data: session } = useSession();
  const companyCode = session?.user?.company_code;
  const { usernameKanji, usernameKana, errors, handleInputChange, handleSubmit, isFormValid, isUpdating } =
    useEnterNameLoginlessForm();

  return (
    <>
      <div className="flex w-full flex-col gap-2 px-4">
        <TextInput
          name="usernameKanji"
          value={usernameKanji}
          size="large"
          placeholder="이름(한자)"
          onChange={(event) => handleInputChange('usernameKanji', event.target.value)}
        />
        {errors?.usernameKanji ? (
          <p key={errors.usernameKanji} className="flex items-center fill-supportError text-sm text-supportError">
            <Icon name="attention" size="small" />
            {errors.usernameKanji}
          </p>
        ) : null}
      </div>
      <div className="flex w-full flex-col gap-2 px-4">
        <TextInput
          name="usernameKana"
          value={usernameKana}
          size="large"
          placeholder="이름(요미가나)"
          onChange={(event) => handleInputChange('usernameKana', event.target.value)}
        />
        {errors?.usernameKana ? (
          <p key={errors.usernameKana} className="flex items-center fill-supportError text-sm text-supportError">
            <Icon name="attention" size="small" />
            {errors.usernameKana}
          </p>
        ) : null}
      </div>
      <div className="flex w-full flex-col items-start justify-start gap-4 px-4">
        <form className="flex w-full flex-col items-start justify-start gap-4" onSubmit={handleSubmit}>
          <Button size="large" width="100%" type="submit" disabled={!isFormValid || isUpdating}>
            {`${getInterviewTypeLabel(companyCode)} 준비 진행하기`}
          </Button>
        </form>
      </div>
    </>
  );
};
```

- [ ] **Step 2: index.ts 작성**

```typescript
export { EnterNameLoginlessForm } from './enter-name-loginless-form';
```

- [ ] **Step 3: 타입 체크·lint**

Run: `npm run type-check && npm run lint`
Expected: 오류 없음

- [ ] **Step 4: commit**

```bash
git add src/components/features/enter-name-loginless-form/enter-name-loginless-form.tsx src/components/features/enter-name-loginless-form/index.ts
git commit -m "feat(ats3): ATS3 loginless 전용 폼 컴포넌트 추가"
```

> 비고: 기존 enter-name 계열 폼(`enter-name-only-form` 등)은 `useSession`에 의존하므로 Storybook을 `.disable`로 무효화하고 있다. 이 폼도 같은 방침으로 stories는 작성하지 않는다(hook 테스트로 품질을 담보).

---

## Task 3: contents(서버 컴포넌트·prefill 없음)

**Files:**
- Create: `src/components/contents/interview-setup/enter-name-loginless/enter-name-loginless.tsx`
- Create: `src/components/contents/interview-setup/enter-name-loginless/index.ts`

- [ ] **Step 1: contents 구현**

`EnterNameOnly`(contents)를 답습하되, **Redis / DB에서의 prefill 취득을 일절 하지 않는다**.

```typescript
import { getServerSession } from 'next-auth';

import { config } from '@/app/api/auth/[...nextauth]/route';
import { EnterNameLoginlessForm } from '@/components/features/enter-name-loginless-form';
import { InterviewHeader } from '@/components/features/v2/interview-header';
import { getInterviewTypeLabel } from '@/types/interviewers';

export const EnterNameLoginless = async () => {
  // 기업 라벨 취득만(prefill 취득은 하지 않음)
  const session = await getServerSession(config);
  const companyCode = session?.user?.company_code;

  return (
    <div className="flex flex-col items-center justify-center">
      <div className="inline-flex w-full shrink grow basis-0 flex-col items-center justify-start self-stretch md:gap-10">
        <InterviewHeader />
        <div className="flex w-full flex-col items-center justify-start gap-10 md:w-[552px]">
          <div className="flex flex-col items-start justify-start self-stretch">
            <div className="inline-flex items-center justify-start px-4">
              <div className="text-2xl font-normal leading-loose text-black/90">이름</div>
            </div>
            <div className="inline-flex items-center justify-start px-4">
              <div className="inline-flex shrink grow basis-0 flex-col items-start justify-start gap-4">
                <div className="self-stretch text-base font-normal leading-7 text-[#2f3233]">
                  {`귀하의 이름(한자와 요미가나)을 입력해 주세요. ${getInterviewTypeLabel(companyCode)} 중에는 입력하신 이름으로 불립니다.`}
                </div>
              </div>
            </div>
          </div>

          {/* 이름 입력 폼(prefill하지 않음) */}
          <EnterNameLoginlessForm />
        </div>
      </div>
    </div>
  );
};
```

- [ ] **Step 2: index.ts 작성**

```typescript
export { EnterNameLoginless } from './enter-name-loginless';
```

- [ ] **Step 3: 타입 체크**

Run: `npm run type-check`
Expected: 오류 없음

- [ ] **Step 4: commit**

```bash
git add src/components/contents/interview-setup/enter-name-loginless/
git commit -m "feat(ats3): ATS3 loginless 전용 enter-name contents 추가"
```

---

## Task 4: app 페이지(URL 경로)

**Files:**
- Create: `src/app/interview-setup/enter-name-loginless/page.tsx`

- [ ] **Step 1: 페이지 구현**

```typescript
import { EnterNameLoginless } from '@/components/contents/interview-setup/enter-name-loginless';

export default function Page() {
  return <EnterNameLoginless />;
}
```

- [ ] **Step 2: 타입 체크**

Run: `npm run type-check`
Expected: 오류 없음

- [ ] **Step 3: commit**

```bash
git add src/app/interview-setup/enter-name-loginless/page.tsx
git commit -m "feat(ats3): /interview-setup/enter-name-loginless 라우트 추가"
```

---

## Task 5: seed(development)의 interviewSetupUrl을 전용 경로로

**Files:**
- Modify: `prisma/seeds/development/data/jobs.json`

대상: `companyCode === 'company3'`의 전체 job(현재 `interviewSetupUrl=/interview-setup/enter-name-with-birthday`)과 `companyCode === 'company61'`의 job(현재 `null`).

- [ ] **Step 1: 변경 전 값 확인**

Run:
```bash
node -e "const d=require('./prisma/seeds/development/data/jobs.json'); d.filter(j=>['company3','company61'].includes(j.companyCode)).forEach(j=>console.log(j.companyCode, j.code, j.interviewSetupUrl));"
```
Expected: company3 계열이 `/interview-setup/enter-name-with-birthday`, company61이 `null`

- [ ] **Step 2: 해당 job의 interviewSetupUrl 편집**

`prisma/seeds/development/data/jobs.json`에서 `companyCode`가 `company3` 및 `company61`인 각 job의 `interviewSetupUrl`을 `"/interview-setup/enter-name-loginless"`로 변경한다(Edit 도구로 해당 엔트리를 개별로 고쳐 쓴다).

- [ ] **Step 3: 정렬 유지와 타당성 체크**

Run:
```bash
npm run sort-seeds && node -e "const d=require('./prisma/seeds/development/data/jobs.json'); d.filter(j=>['company3','company61'].includes(j.companyCode)).forEach(j=>console.log(j.companyCode, j.code, j.interviewSetupUrl));"
```
Expected: company3 / company61 전부 `/interview-setup/enter-name-loginless`, JSON 파싱 오류 없음

- [ ] **Step 4: commit**

```bash
git add prisma/seeds/development/data/jobs.json
git commit -m "chore(seed): dev의 company3/company61을 enter-name-loginless로 라우팅"
```

---

## Task 6: seed(production)의 interviewSetupUrl을 전용 경로로

**Files:**
- Modify: `prisma/seeds/production/data/jobs.json`

- [ ] **Step 1: 변경 전 값 확인**

Run:
```bash
node -e "const d=require('./prisma/seeds/production/data/jobs.json'); d.filter(j=>['company3','company61'].includes(j.companyCode)).forEach(j=>console.log(j.companyCode, j.code, j.interviewSetupUrl));"
```
Expected: company3 계열이 `/interview-setup/enter-name-with-birthday`, company61이 `null`

- [ ] **Step 2: 해당 job의 interviewSetupUrl 편집**

`prisma/seeds/production/data/jobs.json`에서 `companyCode`가 `company3` 및 `company61`인 각 job의 `interviewSetupUrl`을 `"/interview-setup/enter-name-loginless"`로 변경한다.

- [ ] **Step 3: 정렬 유지와 타당성 체크**

Run:
```bash
npm run sort-seeds && npm run sort-seeds:check && node -e "const d=require('./prisma/seeds/production/data/jobs.json'); d.filter(j=>['company3','company61'].includes(j.companyCode)).forEach(j=>console.log(j.companyCode, j.code, j.interviewSetupUrl));"
```
Expected: company3 / company61 전부 `/interview-setup/enter-name-loginless`, `All files are sorted.`

- [ ] **Step 4: commit**

```bash
git add prisma/seeds/production/data/jobs.json
git commit -m "chore(seed): prod의 company3/company61을 enter-name-loginless로 라우팅"
```

---

## Task 7: 최종 품질 게이트

- [ ] **Step 1: 포맷**

Run: `npm run format`
Expected: 정리 완료(주: 이 worktree에서 prettier 바이너리가 없으면 sibling worktree의 prettier로 대상 파일을 정리한다)

- [ ] **Step 2: 타입 체크·lint·테스트**

Run: `npm run type-check && npm run lint && npm run test -- src/components/features/enter-name-loginless-form`
Expected: 모두 성공

- [ ] **Step 3: 차분 확인**

Run: `git status --short && git --no-pager diff --stat origin/main`
Expected: 추가 파일(hook/test/form/index/contents/page)과 jobs.json 2건뿐. 의도하지 않은 파일이 없을 것

- [ ] **Step 4: 포맷 차분이 있으면 commit**

```bash
git add -p
git commit -m "chore: npm run format"
```

---

## 완료의 정의

- [ ] `enter-name-loginless` 전용 페이지(app / contents / features)가 추가되고, prefill 취득 처리를 전혀 갖지 않음
- [ ] hook 테스트(초깃값 빈 값·submit 저장 이동·검증 불통과 시 skip)가 통과
- [ ] dev / prod의 company3·company61의 `interviewSetupUrl`이 `/interview-setup/enter-name-loginless`
- [ ] 기존 enter-name 계열 페이지·middleware에 변경이 없음
- [ ] type-check / lint / test / format 통과

## 제거 절차(1차 대응이므로)

1. company3 / company61의 `interviewSetupUrl`을 원래대로 되돌린다(company3=`/interview-setup/enter-name-with-birthday`, company61=`null`).
2. `enter-name-loginless`의 app / contents / features 디렉터리를 삭제한다.
