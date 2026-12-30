# 모바일 대응 구현 작업 (2025/07/20)

## 개요
인터뷰 화면의 모바일 대응을 구현한다. 엔트리 포인트는 `src/app/interview/mobile`.

## 현황 분석

### 기존의 모바일 관련 구현
- [x] `src/app/interview/mobile` 디렉터리의 구조와 내용 확인
  - `/mobile/trial/[sessionId]/page.tsx` - 트라이얼 면접용
  - `/mobile/tutorial/[sessionId]/page.tsx` - 튜토리얼 면접용
  - 둘 다 `InterviewScreen` 컴포넌트를 사용
- [x] 모바일 리다이렉트 미들웨어의 동작 이해
  - `ENABLE_SMARTPHONE_SUPPORT`가 `true`가 아닌 한 모바일은 `/mobile-info`로 리다이렉트
  - 현재는 PC 이용을 안내하는 페이지를 표시
- [ ] 현재 모바일 표시의 문제점 특정

### 기술 조사
- [ ] 현재의 반응형 대응 상황 확인
- [ ] Tailwind CSS의 브레이크포인트 설정 확인
- [ ] 3D avatar의 모바일 대응 상황 확인

### 현재 구현 상황 정리
1. **모바일 전용 라우트**가 존재 (`/interview/mobile/trial/`, `/interview/mobile/tutorial/`)
2. **환경 변수** `ENABLE_SMARTPHONE_SUPPORT`로 모바일 대응의 ON/OFF 제어
3. PC 버전과 같은 `InterviewScreen` 컴포넌트를 사용
4. 기본적으로 모바일 접속을 제한하고 PC 이용을 안내

## 구현 계획

### Phase 1: 현황 조사와 분석
- [ ] `src/app/interview/mobile`의 구현 내용 상세 확인
- [ ] PC 버전 인터뷰 화면과의 차이 특정
- [ ] 모바일의 표시 문제 목록화
- [ ] 필요한 대응 항목 정리

### Phase 2: 기본적인 반응형 대응
- [ ] 인터뷰 화면의 레이아웃 조정
- [ ] 버튼과 폼의 터치 대응
- [ ] 텍스트 크기 최적화
- [ ] 간격 조정

### Phase 3: 모바일 고유 기능 구현
- [ ] 터치 제스처 대응
- [ ] 모바일 키보드 표시 시 대응
- [ ] 화면 회전 대응
- [ ] 성능 최적화

### Phase 4: 3D Avatar의 모바일 대응
- [ ] WebGL의 모바일 최적화
- [ ] 렌더링 품질 조정
- [ ] 메모리 사용량 최적화
- [ ] 터치 조작 대응

### Phase 5: 테스트와 수정
- [ ] 각종 모바일 디바이스 테스트
- [ ] 성능 테스트
- [ ] 사용성 테스트
- [ ] 버그 수정

## 기술적 고려 사항

### 반응형 디자인
- Tailwind CSS의 모바일 퍼스트 접근 방식 활용
- 브레이크포인트: sm (640px), md (768px), lg (1024px)
- 뷰포트 설정 확인

### 성능
- 3D rendering 부하 경감
- 음성 처리 최적화
- 번들 크기 감축

### 브라우저 호환성
- iOS Safari
- Chrome for Android
- WebView 대응

### 접근성
- 터치 타깃 크기 (최소 44x44px)
- 텍스트 가독성
- 명암비

## 구현 절차

### Step 1: 현황 확인
```bash
# 모바일 관련 파일 확인
ls -la src/app/interview/mobile/
```

### Step 2: 개발 환경에서의 모바일 확인
```bash
# 개발 서버 기동
npm run dev
# Chrome DevTools의 모바일 에뮬레이터로 확인
```

### Step 3: 구현 시작
- 각 Phase에 따라 단계적으로 구현
- 각 단계에서 테스트 실시
- 문제가 있으면 그때그때 수정

## 확인 사항
- [ ] 모바일에서 음성 입력이 정상 동작하는가
- [ ] 3D avatar가 표시되는가
- [ ] UI의 조작성이 적절한가
- [ ] 성능이 허용 범위 안인가

## 참고 정보
- CLAUDE.md의 모바일 관련 기술
- 기존의 반응형 구현 패턴
- company1 컴포넌트 라이브러리의 모바일 대응

## 진척 기록
- 2025/07/19: PR #714에서 `MobileInterviewScreen` 컴포넌트가 추가되어 머지 완료
- 2025/07/20: 작업 시작, 현황 분석부터 착수
- 2025/08/06: 튜토리얼 페이지가 여전히 PC 버전의 `InterviewScreen`을 사용하고 있음을 확인

## 기존 구현의 분석 결과

### PC 버전 vs 모바일 버전의 주요 차이

#### PC 버전 (`InterviewScreen`)
- 전체 화면 레이아웃 (화면 전체 사용)
- 사이드바는 오른쪽에 배치, 표시/숨김 전환 가능
- 푸터 패널에서 각종 조작
- 큰 3D Avatar 뷰어

#### 모바일 버전 (`MobileInterviewScreen`)
- 고정 크기 레이아웃 (`w-96 h-[760px]`)
- 헤더 패널에 타이머·종료 버튼
- 3D Avatar와 UserVideo를 가로로 나란히 배치(각 `h-24 w-44`)
- 사이드바는 상시 표시(`InterviewSidebarPlain` 사용)
- 배경 이미지 없는 단순한 디자인

### 사용하는 컴포넌트의 차이
- PC: `InterviewFooterPanel`, `InterviewSidebar` (toggle 기능 있음)
- Mobile: `InterviewHeaderPanel`, `InterviewSidebarPlain` (상시 표시)

### 공통 Hook 이용
두 버전 모두 같은 hook을 사용:
- 음성 처리, 상태 관리, 녹화 기능 등은 공통

## 현재 수정이 필요한 문제점(2025/07/20)

### 확인된 문제
1. **화면 녹화가 모바일에서도 활성화**되어 있음 → 모바일에서는 항상 off
2. **헤더가 PC용**으로 되어 있음 → 모바일용으로 변경
3. **화면 중앙 표시**가 안 됨 → 중앙 배치로 조정
4. **본인 카메라 화면**이 중앙에 오지 않음 → 위치 조정
5. **VH가 기동하지 않음** → VirtualHumanViewer 동작 확인·수정

### 수정 계획
- [ ] Phase 1: 화면 녹화의 모바일 비활성화
- [x] Phase 2: 헤더 컴포넌트 수정
- [x] Phase 3: 화면 전체의 중앙 배치 조정
- [x] Phase 4: 카메라 화면 위치 조정
- [ ] Phase 5: VirtualHumanViewer 동작 수정

### 수정 이력
#### Phase 2: 헤더 컴포넌트 수정 (2025/07/20)
- `InterviewHeaderPanel`에 `isMobile={true}` 프로퍼티 추가
- 모바일 전용 레이아웃(컴팩트 디자인, 적절한 배경색, 버튼 크기)이 적용되도록 수정
- 파일: `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:508-514`

#### Phase 3 & 4: 화면 중앙 배치와 카메라 위치 조정 (2025/07/20)
- 전체 컨테이너를 화면 중앙에 배치(`flex h-screen w-screen items-center justify-center`)
- 모바일 전용 컨테이너에 흰 배경과 그림자 추가
- `InterviewVideoBox`에 `isMobile={true}` 프로퍼티 추가
- 카메라 박스가 모바일 전용 크기(w-44 h-24)로 올바르게 표시되도록 수정
- 파일: `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:507-508, 558`

#### Phase 5: 사이드바 배치 수정 (2025/07/20)
- `InterviewSidebarPlain`의 절대 배치를 삭제하고 flex 레이아웃으로 변경
- 화면 전체를 덮던 문제 수정
- 사이드바가 사용 가능한 공간(flex-1)에 적절히 들어가도록 조정
- `overflow-hidden`으로 콘텐츠 넘침 제어
- 파일: `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:567-574`

## 수정이 필요한 문제점(2025/08/06)

### 1. 튜토리얼 페이지의 불일치
- `/interview/mobile/tutorial/[sessionId]/page.tsx`가 PC 버전의 `InterviewScreen`을 사용
- 트라이얼 페이지는 올바르게 `MobileInterviewScreen`을 사용하고 있음
- 수정 시간: 약 1시간