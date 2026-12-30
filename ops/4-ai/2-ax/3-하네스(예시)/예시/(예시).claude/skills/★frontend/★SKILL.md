---
name: frontend
description: React/Next.js 컴포넌트 설계 가이드라인. 신규 컴포넌트 생성, 파일 구조 설계, Props 정의, 네이밍 규칙 적용 시 자동으로 사용. Hook 테스트 구현, Vitest/Storybook 테스트 작성도 지원. 프론트엔드 개발, UI 컴포넌트 구현, React 패턴, 테스트 설계에 관한 질문으로 발동. Figma에서 구현할 때(Figma URL을 받았을 때, Figma MCP를 사용할 때, Dev Mode 코드를 볼 때를 포함)에도 발동.
allowed-tools: Read, Grep, Glob, Bash(npm:*)
---

# Frontend Component Design Skill

이 Skill은 app1-frontend 프로젝트에서 React/Next.js 컴포넌트의 설계 및 구현 가이드라인을 제공합니다.

**전제: Tailwind CSS v3와 company1-component의 최신 계열을 사용한다 app1-frontend용입니다. ** Tailwind CSS v4 프로젝트에 복사해서 사용하지 마세요. 설정 로드 방법이나 클래스명(둥근 모서리 등)이 다릅니다.

## Quick Start

1. 구성 요소의 종류(contents/features/shared) 결정
2. 적절한 디렉터리 구조로 파일 생성
3. Props 인터페이스 정의
4. Storybook story 만들기
5. 필요에 따라 hook와 테스트 추가

## 아키텍처 개요

이 프로젝트는 **컴포넌트 주도 개발**을 채택하여 각 컴포넌트의 **소결합**을 중시합니다.
공통화는 가능한 한 배제하고, 영향 범위를 명확히 하는 설계입니다.

### 디렉터리 구조

```
src/
├-- app/ # URL 경로 제어만(표시 로직 미포함)
├── components/
│   ├── contents/ # 페이지 전체 표시 컴포넌트(hooks 있음)
│   ├── features/ # 로직을 포함하는 비즈니스 컴포넌트(hooks 있음)
│ └-- shared/ # 순수 UI 컴포넌트(hooks 없음)
└-- hooks/ # 앱 전체에서 사용하는 공통 기능(인증, 미디어 쿼리 등)
```

### app 디렉터리의 역할

`app/`는 Next.js App Router를 통한 URL 경로 제어만 담당합니다.

```typescript
// app/interview/[id]/page.tsx
// URL 경로 제어만 - 표시 로직은 contents에 위임
import { InterviewScreen } from '@/components/contents/interview-screen';

export default function InterviewPage({ params }: { params: { id: string } }) {
  return <InterviewScreen interviewId={params.id} />;
}
```

### 구성 요소 계층

| 층 | 역할 | hooks    | 예 |
|  -------- |  ------------------------------- |  -------- |  -------------------------------------- |
| contents | 1페이지 전체 표시를 구성         | 있음     | interview-screen, feedback-report      |
features | API 요청 등의 로직을 포함 | 있음     | engine1-viewer, completion-modal |
| shared   | 순수 UI(로직 없음)        | **없음** | brand-logo, button-wrapper             |

### hooks 배치 규칙

```
# 영향 범위를 명확히 하기 위한 설계 원칙

src/hooks/ # 앱 전체에서 사용하는 공통 기능만
├-- use-auth.hook.ts # 인증(전체에서 사용)
└-- use-media-query.hook.ts # 미디어 쿼리(전체에서 사용)

src/components/contents/interview-screen/hooks/   # interview-screen 고유
├── use-voice-to-text.hook.ts
└── use-screen-recording.hook.ts

src/components/features/engine1-viewer/hooks/  # engine1-viewer 고유
└── use-vrm-animation.hook.ts

# shared/에는 hooks 디렉터리를 만들지 않음
src/components/shared/brand-logo/   # UI만, hooks 없음
└── brand-logo.tsx
```

**영향 범위의 폐쇄**: 특정 컴포넌트와 관련된 hooks는 해당 컴포넌트 바로 아래에 배치하여 영향 범위를 명확히 함

### 선택 기준 플로우차트

```
새 구성 요소 만들기
    ↓
Q1. URL 경로 라우팅인가?
    → Yes: app/ 에 배치(표시는 contents에 위임)
    → 아니오: 다음으로
    ↓
Q2. 페이지 전체를 구성하나요?
    → Yes: contents/
    → 아니오: 다음으로
    ↓
Q3. API 요청 등의 비즈니스 로직이 포함되어 있나?
    → Yes: features/ (hooks 디렉터리 생성 가능)
    → No: shared/ (순수 UI, hooks 없음)
```

## 파일 구조 패턴

### contents / features 구성 요소(hooks 있음)

```
component-name/
├── index.ts                    # Export barrel
├── component-name.tsx          # Main component
├── component-name.stories.