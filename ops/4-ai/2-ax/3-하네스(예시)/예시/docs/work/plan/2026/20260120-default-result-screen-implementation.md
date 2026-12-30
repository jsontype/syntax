# 착지 화면 기본 패턴 구현 계획

## 전체상: 2축 설계

```
착지 화면 = UI 패턴 × ATS 연동

UI 패턴(화면 구조)           ATS 연동(제출 시 동작)
├── 심플                     ├── 없음(DB 저장만)
├── 횟수 제한형 ← 1단계      ├── Ats1(webhook + PDF)
└── 무제한형                 └── ats2(향후 대응)
```

### UI 패턴 정의

| 패턴 | 대상 | 주요 기능 |
|----------|------|----------|
| 심플 | 리포트가 필요 없는 기업 | 완료 메시지만 |
| 횟수 제한형 | 1~5회 제한 기업 | 리포트 목록, 제출 선택, 수동 제출 |
| 무제한형 | 6회 이상/무제한 | 현재의 기본 화면 |

### ATS 연동 정의

| 연동 대상 | 제출 시 동작 |
|--------|-------------|
| 없음 | DB에 저장만 |
| Ats1 | webhook 전송 + PDF upload |
| ats2 | webhook 전송(향후 대응) |

---

## 1단계: 횟수 제한형 기본 착지 화면

### 목표
company2 기반의 착지 화면을 기본으로 만들고, company72에 적용한다

### 구현 내용
1. `default-limited` 컴포넌트 작성(company2/ats1을 범용화)
2. `get-company-component.ts`에 라우팅 추가
3. company72의 `interviewEndUrl` 설정

### 대상 파일
- `src/components/contents/custom-result/default-limited/` - 신규 작성
- `src/components/contents/custom-result/get-company-component.ts` - 라우팅 추가
- `prisma/seeds/production/company-job-data.ts` - interviewEndUrl 설정

### 검증
- 면접 완료 → 착지 화면 표시
- 리포트 목록·제출 선택·수동 제출이 동작할 것

---

## 2단계 이후(미정)
- 패턴 1: 심플 착지 화면
- 패턴 3: 무제한형 착지 화면
- DB에서 패턴 설정 관리

---

## 변경 이력

| 날짜 | 내용 |
|------|------|
| 2026-01-20 | 초판 작성 |
| 2026-01-20 | 2축 설계(UI 패턴 × ATS 연동) 추가 |
