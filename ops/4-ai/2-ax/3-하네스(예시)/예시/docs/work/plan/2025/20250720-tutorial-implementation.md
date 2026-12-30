# 튜토리얼 기능 구현 작업 계획

## 개요
기존 InterviewScreen 컴포넌트를 베이스로 튜토리얼 전용 기능을 구현한다.
일단은 코드의 이중 관리를 허용하고, 튜토리얼용으로 커스터마이즈해 나간다.

## 작업 페이즈

### Phase 1: 기본 컴포넌트 복제와 설정
- [x] InterviewScreen 컴포넌트를 TutorialScreen으로 복사
- [x] 관련 hooks와 유틸리티도 필요에 따라 복사
- [x] tutorial 페이지에서 새 TutorialScreen을 사용하도록 변경
- [x] 동작 확인(기존 interview 기능과 동등하게 동작하는지 확인)

### Phase 1.5: 불필요한 기능 삭제
- [x] 피드백 분석 기능 삭제 (useRequestFeedbackAnalytics)
- [ ] 면접 이력 영속화 기능 삭제 (데이터베이스 저장 관련)
- [ ] 면접 종료 URL을 튜토리얼 완료 처리로 변경
- [ ] 사용하지 않는 import 문과 변수 정리

### Phase 2: 튜토리얼 고유 기능 구현
- [ ] 튜토리얼용 시나리오·질문 내용 정의
- [ ] 튜토리얼 진행 상태 관리 기능
- [ ] 힌트와 가이던스 표시 기능
- [ ] 튜토리얼 완료 시 처리

### Phase 3: UI/UX 조정
- [ ] 튜토리얼용 UI 커스터마이즈
- [ ] 진척 표시와 스텝 인디케이터
- [ ] 건너뛰기 기능과 초기화 기능

### Phase 4: 테스트와 품질 보증
- [ ] 단위 테스트 작성
- [ ] Storybook 스토리 작성
- [ ] 동작 확인과 버그 수정

## InterviewScreen 기능 분석

### 주요 기능
1. **3D Virtual Human (VRM) 표시**
   - VirtualHumanViewer 컴포넌트
   - 음성·애니메이션·동기화 처리

2. **실시간 음성 처리**
   - VAD (Voice Activity Detection)
   - 음성 인식 (Voice-to-Text)
   - 음성 합성 (Text-to-Speech)

3. **대화 상태 머신**
   - 사용자 발화 ↔ VH 발화 제어
   - 끼어들기 처리·무음 판정
   - 턴 관리

4. **녹화·스트리밍 기능**
   - 화면 녹화
   - 사용자 영상 녹화
   - 청크 단위 업로드

5. **면접 이력·분석 기능**
   - 대화 이력 저장
   - 피드백 분석 요청
   - 발화 내용 충분성 체크

6. **UI/UX 제어**
   - 사이드바 (대화 이력 표시)
   - 푸터 패널 (시간·제어 버튼)
   - 각종 모달 (시작·종료·확인)
   - 타이머 기능 (활동 체크·자동 종료)

### 튜토리얼에서 필요/불필요한 기능

#### ✅ 튜토리얼에서 필요
- 3D Virtual Human 표시 (기본 인터랙션)
- 음성 인식·음성 합성 (연습 목적)
- 대화 상태 머신 (기본 기능)
- UI 제어 (사이드바·푸터)
- 기본적인 모달 (시작·종료)
- **활동 체크·자동 종료 타이머** (ActivityCheckTimer, AutoEndTimer)
- **발화 내용 충분성 체크** (useSpeechSufficiencyCheck)

#### ❌ 튜토리얼에서 불필요
- **녹화 기능 전반** (useScreenRecording, useUserVideoRecording, useUploadVideoChunk)
- **면접 이력 영속화** (데이터베이스 저장)
- **피드백 분석** (useRequestFeedbackAnalytics)

#### 🔧 튜토리얼용으로 커스터마이즈 필요
- **대화 시나리오** (고정된 튜토리얼용 질문 세트)
- **진행 제어** (스텝 by 스텝 가이던스)
- **시간 관리** (타이머는 간소화)
- **종료 처리** (면접 종료 URL이 아니라 튜토리얼 완료 처리)

## 구현 상세

### 디렉터리 구조
```
src/
├── components/
│   ├── contents/
│   │   ├── interview-screen/      # 기존
│   │   └── tutorial-screen/       # 신규 작성
│   │       ├── tutorial-screen.tsx
│   │       ├── tutorial-screen.stories.tsx
│   │       ├── index.ts
│   │       └── hooks/             # 튜토리얼 전용 hooks
│   └── features/
│       └── tutorial/              # 튜토리얼 고유 기능 컴포넌트
└── app/
    └── interview/
        └── tutorial/              # 기존 엔트리 포인트
```

### 작업 기록
- 2025/07/20 - 작업 시작, 계획 수립
- 2025/07/20 - InterviewScreen 기능 분석 완료
- 2025/07/20 - Phase 1: TutorialScreen 컴포넌트 작성 완료
- 2025/07/20 - tutorial 페이지에서 TutorialScreen 사용 시작
- 2025/07/20 - 불필요한 기능 삭제 시작: 피드백 분석 기능 삭제 완료 (PR #728)

## 확인 사항
- [ ] npm run format 실행
- [ ] npm run type-check 실행
- [ ] npm run lint 실행
- [ ] npm run test 실행