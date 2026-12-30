# Service3 배너 구현 계획

## 개요
Service3용 배너 이미지를 다음 2곳에 설치한다:
1. 로그인 화면
2. 실시 완료 화면(thank-you-service3)

## 구현 방침
- Service5Logo 컴포넌트의 구현 패턴을 답습
- 전용 배너 컴포넌트를 작성(로고 컴포넌트가 아니라 배너 컴포넌트)
- Next.js Image 컴포넌트를 사용한 최적화
- 반응형 대응

## TODO 관리

### Phase 1: 컴포넌트 작성
- [ ] Service3Banner 컴포넌트(실시 완료 화면용)
  - [ ] `/src/components/shared/service3-banner/index.ts` 작성
  - [ ] `/src/components/shared/service3-banner/service3-banner.tsx` 작성
  - [ ] 이미지 경로: `service3-banner.png`(사용자가 배치)

- [ ] Service3LoginBanner 컴포넌트(로그인 화면용)
  - [ ] `/src/components/shared/service3-login-banner/index.ts` 작성
  - [ ] `/src/components/shared/service3-login-banner/service3-login-banner.tsx` 작성
  - [ ] 이미지 경로: `service3-login-banner.png`(사용자가 배치)

### Phase 2: 화면에 삽입
- [ ] thank-you-service3.tsx에 삽입
  - [ ] Service3Banner를 import
  - [ ] 배너 표시 영역 추가(Service5Logo와 동일한 구조)
  - [ ] 클릭 시 전이 대상 URL 설정

- [ ] sign-in.tsx에 삽입
  - [ ] Service3LoginBanner를 import
  - [ ] Service3용 조건 분기 추가
  - [ ] 기존 레이아웃을 유지하며 통합

### Phase 3: 품질 확인
- [ ] 타입 검사 실행(`npm run type-check`)
- [ ] 포맷 실행(`npm run format`)
- [ ] 테스트 실행(`npm run test`)

## 구현 상세

### Service3Banner 컴포넌트
```typescript
// Service5Logo와 동일한 구조
// 이미지 크기는 배치 후 조정
// alt 속성은 환경 변수에서 가져온다
```

### thank-you-service3.tsx 통합
- 기존 구조(116-126행의 Service5Logo 영역)와 동일하게 구현
- 배너 클릭 시의 핸들러 추가
- 반응형 대응(w-80 상당)

### sign-in.tsx 통합
- company_code 파라미터를 확인
- Service3 관련인 경우에만 배너 표시
- 기존 레이아웃과의 조화

## 주의 사항
- 이미지 파일은 사용자가 배치하므로 만들지 않는다
- 기존 패턴을 따르고 과도한 추상화는 피한다
- 에러 처리는 기존 패턴을 따른다