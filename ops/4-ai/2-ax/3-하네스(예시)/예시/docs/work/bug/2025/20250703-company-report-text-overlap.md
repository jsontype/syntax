# 버그 조사 - 회사용 피드백 리포트 텍스트 겹침

## Issue 정보

- **Issue**: https://github.com/company1/app1/issues/27
- **제목**: 회사용 피드백 리포트(company-report)에서 문장 표시가 일부 겹쳐 버림
- **상태**: OPEN
- **담당자**: dev1
- **보고자**: 외부 QA

## 버그 증상

회사용 리포트(company-report)에서 문장 표시가 겹쳐 버린다

- 「학창 시절 주력 활동」 항목에서 문장이 겹침
- 「좌절에 대하여」 항목에서 문장이 겹침
- 여러 리포트에서 같은 문제가 발생

## 재현 절차

1. 면접을 실시
2. FB 리포트를 표시하고 URL의 일부를 `company-report`로 바꿔 쓴다
3. 「학창 시절 주력 활동」과 「좌절에 대하여」 부분을 확인

## 환경 정보

- **브라우저**: Chrome
- **OS**: Windows
- **대상 URL 예**: https://app.service2.service1.app0.example/company-report/4e61db60-4524-4834-aeea-0343d1ee93f2

## 조사 TODO

- [ ] company-report 페이지의 구현 확인
- [ ] 일반 피드백 리포트와의 차이 확인
- [ ] CSS 스타일 충돌 확인
- [ ] 반응형 대응 확인

## 조사 결과

### 파일 구성

```
company-report/
└── [sessionId]/
    └── page.tsx  -> CompanyReport component
        └── CompanySectionReport component

feedback-report/  (비교 대상)
└── [sessionId]/
    └── page.tsx  -> FeedbackReport component
        └── CompetencyReport component
```

### 발견 사항

#### 1. 레이아웃 구조의 중요한 차이

**Company Report (회사용 리포트)**

- 단순한 단일 컬럼 레이아웃 `w-[1200px]`
- 세로 방향으로 순차 배치, `overflow-y-auto`로 스크롤
- 테이블 형식에 고정폭 셀 `w-40` (160px)
- **유연한 높이 계산**: `calc(96px / ${tokusei.subValues.length})`

**Regular Feedback Report (일반 리포트)**

- 복잡한 3컬럼 레이아웃: 220px + 480px + 320px
- 컬럼마다 독립된 `overflow-y-auto`
- 카드 형식에 **고정 높이**: `h-[164px]`, `height="144px"`
- **큰 텍스트 크기**: `text-[56px]` (56px)

#### 2. 텍스트 겹침의 근본 원인

**문제가 있는 컴포넌트**: `CompetencyRating`

```tsx
// 일반 리포트의 문제 위치
<CompetencyRating
  height="144px" // 고정 높이 - 텍스트가 오버플로
  width="50%" // 고정폭 - 긴 텍스트가 적절히 줄바꿈되지 않음
  textSize="large" // 56px의 큰 폰트
/>
```

**구체적인 문제**:

1. **고정 높이 제약** (`144px`)이 일본어 장문에 대응하지 못함
2. **큰 폰트 크기** (56px)와 고정 컨테이너의 충돌
3. **가운데 정렬** (`justify-center`)로 오버플로 처리가 부적절
4. **경직된 3컬럼 레이아웃**으로 콘텐츠 리플로 불가

#### 3. Company Report가 정상 동작하는 이유

**적절한 설계 요소**:

- **유연한 높이**: `calc()`에 의한 동적 높이 계산
- **적절한 텍스트 크기**: `text-base` (16px), `text-xl` (20px)
- **적절한 배치**: `justify-start`와 `flex-1`로 텍스트를 적절히 줄바꿈
- **콘텐츠 우선**: 고정 크기보다 콘텐츠에 맞춘 표시

#### 4. 영향을 받는 섹션

**「학창 시절 주력 활동」「좌절에 대하여」에서의 문제**:

- 긴 일본어 텍스트가 고정 높이 카드 안에서 겹침
- 56px 폰트가 144px 높이 컨테이너 안에 적절히 들어가지 않음
- 가운데 정렬이라 오버플로한 텍스트가 겹쳐 표시됨

### 수정안

#### 1. 즉시 수정 - 고정 높이 조정

```tsx
// CompetencyRating 컴포넌트 수정
<CompetencyRating
  height="auto" // 고정 높이를 자동으로 변경
  minHeight="144px" // 최소 높이만 지정
  textSize="medium" // 폰트 크기 조정
/>
```

#### 2. 레이아웃 시스템 개선

```tsx
// Card 컴포넌트의 flex 레이아웃 개선
<div className="flex flex-col min-h-[144px]">  // 최소 높이만
  <div className="flex-1 flex items-start justify-start p-4">  // flex-start로 오버플로 회피
    <div className="break-words">  // 문자열 강제 줄바꿈
```

#### 3. 텍스트 핸들링 강화

```tsx
// 긴 텍스트에 대한 적절한 CSS
.text-content {
  word-wrap: break-word;
  overflow-wrap: break-word;
  hyphens: auto;
  line-height: 1.4;
}
```

#### 4. 반응형 대응

```tsx
// 콘텐츠 길이에 따른 동적 조정
const calculateHeight = (contentLength: number) => {
  return Math.max(144, contentLength * 1.2); // 최소 144px, 콘텐츠에 따라 증가
};
```
