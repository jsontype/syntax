# Mobile Interview Feature - 통합 작업 계획

## 📊 현재 상황

### 브랜치 상황

- **Current Branch**: `feature/live_design`
- **Base Branch**: `main`
- **방침 결정**: Mobile 대응만 끝까지 완료한다(운영 영향 없음)

### 구현 상황 확인 완료 사항

- ✅ Mobile용 라우트 구현 완료(`/interview/trial/mobile/`)
- ✅ 의존 컴포넌트 확인 완료(`InterviewSidebarPlain` 존재)
- ⚠️ **주요 문제**: Mobile UI 구현이 도중 상태(return 부분이 미완성·주석 처리 다수)
- ⚠️ Desktop판에 경미한 영향(사이드바 너비 280px→400px)

### 구체적인 문제

1. **Mobile UI가 동작하지 않음**: 615행 이후 새 UI 중간부터 주석 처리
2. **코드 중복**: Desktop판(732행)과 Mobile판(732행)의 로직이 거의 동일
3. **미완성 구현**: 모달류·VirtualHumanViewer 통합이 불완전

## 🎯 이번 목표

**Mobile판을 동작하는 상태까지 완성시킨다**

## 🚨 최우선 TODO(오늘 실시)

### TODO-001: UI 확인과 컴포넌트 정리

- **목적**: 현재 Mobile UI의 구현 상황을 정확히 파악
- **확인 항목**:
  - [ ] Mobile UI 구조의 상세 분석
    - 헤더: `InterviewHeaderPanel`의 동작
    - 아바타 표시 영역: 임시 이미지 `https://placehold.co/180x137`의 용도
    - 사용자 비디오: `InterviewVideoBox`의 배치
    - 사이드바: `InterviewSidebarPlain`의 표시 상태
    - 입력 영역: 버튼(취소·전송)의 기능
  - [ ] 사용 컴포넌트의 의존 관계 확인
    - `InterviewHeaderPanel`
    - `InterviewVideoBox`
    - `InterviewSidebarPlain`
    - `StartRecordingModal`
    - `ExitInterviewConfirmModal`
    - `CompletionModal`
    - `ActivityCheckTimer`
    - `AutoEndTimer`
  - [ ] 615행 이후 주석 처리 부분의 상세 분석
    - 주석 처리된 기능 목록
    - Mobile판에 필요한 기능 특정
    - 불필요한 기능 특정
- **기한**: 오늘(구현 전 필수 작업)

### TODO-002: Mobile판의 return 부분 수정

- **파일**: `src/components/contents/interview-screen/mobile/interview-screen.tsx`
- **문제 위치**: 615행 이후 주석 처리 부분
- **현황**: 새 UI 중간에 옛 UI가 주석 처리된 채 섞여 있음
- **대응**: TODO-001 결과에 따라 필요한 기능을 활성화
- **기한**: 오늘

### TODO-003: VirtualHumanViewer 통합 방침 결정

- **문제**: Mobile판에서의 VirtualHumanViewer 표시 방법 미결정
- **대응**:
  - Option A: Mobile판에서도 표시(화면 크기 조정)
  - Option B: 음성만 대응(`selectedInterviewerId === '6'`)
  - Option C: 비표시하고 음성 기능만
- **결정 기준**: TODO-001의 분석 결과와 UI 요건
- **기한**: 오늘

### TODO-004: 기본 동작 확인

- **확인 항목**:
  - [ ] `/interview/trial/mobile/`에서 페이지 표시
  - [ ] 녹화 시작 기능
  - [ ] 음성 인식 기능
  - [ ] 모달 표시·조작
  - [ ] 에러가 발생하지 않는 것
- **기한**: 오늘

## 📋 단기 TODO(필요에 따라)

### TODO-005: 기존 기능에 미치는 영향 확인

- **내용**:
  - 기존 InterviewScreen의 동작 확인
  - 사이드바 너비 변경(280px→400px)의 타당성 확인
  - 기존 사용자에 대한 영향 평가

### TODO-005: Mobile 특유의 조정

- **내용**:
  - Mobile 화면 크기에서의 표시 조정
  - 터치 조작 최적화
  - 에러 처리 추가

## 🛠️ 장기 TODO(나중으로)

### TODO-006: 코드 중복 해소

- **내용**: 공통 로직 추출, useInterviewLogic hook 작성

### TODO-007: 테스트 추가

- **내용**: Mobile판 전용 테스트, 반응형 테스트

## 🔧 구체적인 수정 내용

### TODO-001의 수정 상세

현재 파일 구조:

```typescript
// 615행 부근
</div>
// <div className={'font-main'} style={{ backgroundImage: `url(${BACKGROUND_IMAGE_URL})` }}>
//   ↑ 여기부터 전부 주석 처리 상태
```

수정 후:

```typescript
</div>

{/* 필요한 모달류 */}
{!isRecording && (
  <StartRecordingModal
    handleStartRecording={() => {
      isStartRef.current = true;
      startRecording();
      startUserVideoRecording();
    }}
  />
)}

<ExitInterviewConfirmModal
  isOpen={showExitInterviewConfirmModal}
  onClose={() => setShowExitInterviewConfirmModal(false)}
  onConfirm={handleInterviewClose}
/>

{/* 그 밖에 필요한 기능 */}
{getCurrentState() == 'INTERVIEW_DONE' && <CompletionModal handleInterviewClose={handleInterviewClose} />}
{showModal ? modalComponentRef.current : ''}

{/* Timer Component */}
{isStartRef.current && (
  <>
    <ActivityCheckTimer ... />
    <AutoEndTimer ... />
  </>
)}

{/* VirtualHumanViewer - 방침 결정 후 */}
</div>
```

## 📝 기술적인 제약·주의점

### 기존에 미치는 영향을 최소화한다

- Desktop판의 `interview-screen.tsx`는 건드리지 않는다
- `InterviewSidebarPlain`은 기존 구현을 사용
- 신규 추가만 하고 기존 기능은 변경하지 않는다

### 의존 관계(확인 완료)

- ✅ `InterviewSidebarPlain`: 기존 구현 있음
- ✅ `VirtualHumanViewer`: Desktop판과 같은 것을 사용
- ✅ 각종 Modal: Desktop판과 공통

## 🚀 실행 계획

### Phase 1: 오늘 실시(필수)

1. TODO-001: Mobile UI 수정
2. TODO-002: VirtualHumanViewer 방침 결정·구현
3. TODO-003: 동작 확인

### Phase 2: 필요에 따라 실시

4. TODO-004: 기존 기능 영향 확인
5. TODO-005: Mobile 특유 조정

### Phase 3: 향후 실시

6. TODO-006: 코드 중복 해소
7. TODO-007: 테스트 추가

## 🎯 성공 조건

**Mobile판이 `/interview/trial/mobile/`에서 정상적으로 동작할 것**

---

**Status**: 🔄 Ready to Start - TODO-001부터 시작
