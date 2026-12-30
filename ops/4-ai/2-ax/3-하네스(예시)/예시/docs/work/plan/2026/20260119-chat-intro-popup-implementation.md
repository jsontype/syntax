# 채팅 화면 설명 팝업 구현 작업 기록

작성일: 2026-01-19
최종 갱신: 2026-01-19
상태: 구현 중

## 개요

`mypage/chat`을 열었을 때 채팅 화면 설명을 보여 주는 팝업을 구현합니다.
사용자가 「다음부터 표시하지 않기」를 체크하면 그 설정을 user 테이블에 저장해 다음부터는 팝업을 표시하지 않도록 합니다.

### 관련 정보
- 대상 페이지: `/mypage/chat`
- 구현 컴포넌트: `src/components/contents/service1/chat/chat.tsx`
- 데이터베이스: User 테이블에 신규 필드 추가 필요

## TODO 관리

### Phase 1: 데이터베이스 스키마 변경

- [x] MySQL 스키마(`prisma/schema.prisma`)에 `hideChatIntroPopup` 필드 추가
- [x] PostgreSQL 스키마(`prisma/postgresql/schema.prisma`)에 `hideChatIntroPopup` 필드 추가
- [x] MySQL 환경에서 마이그레이션 생성·실행
  - 마이그레이션 파일 작성: `prisma/migrations/20260119151658_add_hide_chat_intro_popup_to_user/migration.sql`
- [x] PostgreSQL 환경에서 마이그레이션 생성·실행
  - 마이그레이션 파일 작성: `prisma/postgresql/migrations/20260119151658_add_hide_chat_intro_popup_to_user/migration.sql`
  - 마이그레이션 적용 완료: `npx prisma migrate deploy --schema=prisma/postgresql/schema.prisma`
  - Prisma 클라이언트 재생성 완료: `npx prisma generate --schema=prisma/postgresql/schema.prisma`
- [x] 두 스키마의 정합성 확인

### Phase 2: API 구현

- [ ] `/api/users/[userId]`의 POST 엔드포인트를 확장해 `hideChatIntroPopup`을 갱신할 수 있게 한다
- [ ] 기존 사용자 갱신 로직과의 정합성 확인

### Phase 3: 프런트엔드 구현

- [ ] 채팅 설명 팝업 컴포넌트(`chat-intro-popup`) 작성
  - [ ] 팝업 기본 UI 구현
  - [ ] 「다음부터 표시하지 않기」 체크박스 구현
  - [ ] 닫기 버튼 구현
  - [ ] Storybook 구현
- [ ] 사용자 정보 갱신용 커스텀 훅(`use-update-chat-intro-popup-setting`) 작성
- [ ] `Chat` 컴포넌트에 팝업 표시 로직 추가
  - [ ] 사용자 정보 조회(세션에서)
  - [ ] `hideChatIntroPopup`이 `false` 또는 `null`일 때만 표시
  - [ ] 체크박스 변경 시 API 호출
  - [ ] 팝업 표시 상태 관리

### Phase 4: 테스트·확인

- [ ] 개발 환경에서 동작 확인
  - [ ] 처음 표시할 때 팝업이 표시될 것
  - [ ] 「다음부터 표시하지 않기」를 체크하고 닫으면 다음에 표시되지 않을 것
  - [ ] 체크하지 않고 닫으면 다음에도 표시될 것
- [ ] 타입 체크·린트 통과 확인
- [ ] 두 데이터베이스 환경에서 동작 확인

## 구현 상세

### 데이터베이스 변경 내용

**추가 필드**:
- 필드명: `hideChatIntroPopup`
- 타입: `Boolean`
- 기본값: `false` (MySQL) / `false` (PostgreSQL)
- 설명: 채팅 화면 설명 팝업을 숨길지 여부를 나타내는 플래그

**MySQL (prisma/schema.prisma)**:
```prisma
model User {
  // ... 기존 필드 ...
  hideChatIntroPopup Boolean @default(false) @map("hide_chat_intro_popup")
  // ... 기존 릴레이션 ...
}
```

**PostgreSQL (prisma/postgresql/schema.prisma)**:
```prisma
model User {
  // ... 기존 필드 ...
  hideChatIntroPopup Boolean @default(false) @map("hide_chat_intro_popup") @db.Boolean
  // ... 기존 릴레이션 ...
}
```

### API 변경 내용

**엔드포인트**: `POST /api/users/[userId]`

**변경점**:
- 요청 바디에 `hideChatIntroPopup` 필드 추가(옵셔널)
- 기존 갱신 로직과 함께 사용할 수 있게 한다

**구현 예**:
```typescript
const { userId } = params;
const { usernameKana, usernameKanji, nameOfUniversity, hideChatIntroPopup } = await request.json();

const updatedUser = await prisma.user.update({
  where: { id: userId },
  data: {
    ...(usernameKana !== undefined && { nameKana: usernameKana }),
    ...(usernameKanji !== undefined && { nameKanji: usernameKanji }),
    ...(nameOfUniversity !== undefined && { university: nameOfUniversity ?? null }),
    ...(hideChatIntroPopup !== undefined && { hideChatIntroPopup }),
  },
});
```

### 컴포넌트 설계

**신규 컴포넌트**: `src/components/features/service1/chat-intro-popup/`

**파일 구성**:
- `chat-intro-popup.tsx` - 메인 컴포넌트
- `chat-intro-popup.stories.tsx` - Storybook
- `index.ts` - export
- `hooks/use-update-chat-intro-popup-setting.hook.ts` - 갱신용 훅

**컴포넌트 사양**:
- 모달 형식 팝업(기존 `Service1FeedbackReportModal` 참고)
- 배경 오버레이(반투명 검정)
- 중앙 배치
- 닫기 버튼(우상단)
- 채팅 화면 설명문(상세는 나중에 결정)
- 「다음부터 표시하지 않기」 체크박스
- 닫기 버튼(하단)

**기존 컴포넌트 참고**:
- `Service1FeedbackReportModal` - 모달 구현 패턴
- `Service1UserPopupModal` - 팝업 구현 패턴

### 커스텀 훅 설계

**훅 이름**: `useUpdateChatIntroPopupSetting`

**기능**:
- 사용자의 `hideChatIntroPopup` 설정 갱신
- 로딩 상태 관리
- 에러 핸들링

**구현 패턴**:
기존 `useUpdateUserName` 훅을 참고해 구현

### Chat 컴포넌트에 통합

**변경 위치**: `src/components/contents/service1/chat/chat.tsx`

**구현 내용**:
1. `useSession`으로 사용자 정보 조회
2. `hideChatIntroPopup`이 `false` 또는 `null`이면 팝업 표시
3. 팝업 표시 상태 관리(`useState`)
4. 체크박스 변경 시 `useUpdateChatIntroPopupSetting` 호출
5. 팝업을 닫는 처리

## 테스트·확인 사항

### 개발 환경에서 확인

- [ ] 첫 접속 시 팝업이 표시된다
- [ ] 「다음부터 표시하지 않기」를 체크하고 닫으면 데이터베이스에 올바르게 저장된다
- [ ] 「다음부터 표시하지 않기」를 체크한 뒤에는 페이지를 새로고침해도 팝업이 표시되지 않는다
- [ ] 체크하지 않고 닫으면 다음 접속 시 다시 표시된다
- [ ] 모바일 표시에서 동작 확인
- [ ] 데스크톱 표시에서 동작 확인

### 테스트 명령

```bash
# 타입 체크
npm run type-check

# 린트
npm run lint

# Storybook 실행
npm run storybook
```

## 트러블슈팅

### Phase 1: 마이그레이션 파일 작성

**실시 내용**:
- MySQL용 마이그레이션 파일: `prisma/migrations/20260119151658_add_hide_chat_intro_popup_to_user/migration.sql`
- PostgreSQL용 마이그레이션 파일: `prisma/postgresql/migrations/20260119151658_add_hide_chat_intro_popup_to_user/migration.sql`

**주의 사항**:
- 실제 데이터베이스에 마이그레이션을 적용할 때는 환경 변수 `DATABASE_URL`을 적절히 설정한 뒤 실행해야 합니다
- MySQL 환경: `npx prisma migrate deploy` 또는 `npx prisma migrate dev`
- PostgreSQL 환경: `npx prisma migrate deploy --schema=prisma/postgresql/schema.prisma` 또는 `npx prisma migrate dev --schema=prisma/postgresql/schema.prisma`
- 마이그레이션 적용 후 `npx prisma generate`로 Prisma 클라이언트를 재생성해야 합니다

## 참조 정보

- 기존 팝업 구현: `src/components/features/service1/feedback-report-modal/`
- 기존 사용자 갱신 API: `src/app/api/users/[userId]/route.ts`
- 기존 사용자 갱신 훅: `src/components/features/service1/name-form/hooks/use-update-user-name.hook.ts`
- 세션 조회: `next-auth`의 `useSession` 훅

## 비고

- 팝업 설명문 상세는 나중에 결정한다
- 디자인은 기존 모달 컴포넌트를 참고한다
- 데이터베이스를 변경할 때는 반드시 MySQL과 PostgreSQL 양쪽을 갱신한다
