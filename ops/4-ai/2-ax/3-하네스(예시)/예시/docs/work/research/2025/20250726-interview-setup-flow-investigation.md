# Interview Setup Flow Investigation

## 조사일: 2025-07-26

## 목적

초기 동선 조정을 위해 `src/app/interview-setup`의 화면 전환 플로우를 상세히 조사한다.

## 조사 결과

### 디렉터리 구조

```
src/app/interview-setup/
├── layout.tsx                    # 공통 레이아웃(세션 검증 + AudioContextProvider)
├── config-check/page.tsx         # 설정 체크(자동 전환)
├── browser-check/page.tsx        # 브라우저 체크(Chrome 필수)
├── camera-check/page.tsx         # 카메라 설정
├── mic-check/page.tsx            # 마이크 설정
├── speaker-check/page.tsx        # 스피커 설정
├── enter-name/page.tsx           # 이름 입력
├── enter-name-and-adviser/page.tsx # 이름+어드바이저 입력
└── select-interviewer/page.tsx   # 면접 담당자 선택
```

### 현재 동선 플로우

#### 1. 진입점: `/interview-setup/enter-name`

- **UI**: 
  - 한자 이름, 가나 이름, 대학명 입력 폼
  - `organizationLabel`(면접 씬에 따른 조직명 표시)
- **처리**: 
  - 서버 사이드에서 Redis의 기존 값을 조회
  - 폼 전송 후 `/interview-setup/config-check`로 전환
- **특징**: RSC(React Server Component)로 구현
- **Redis 저장**: `usernameKana`, `usernameKanji`, `nameOfUniversity`

#### 2. 설정 체크: `/interview-setup/config-check`

- **처리**: `useInterviewConfig()`로 인터뷰 설정을 체크
- **자동 전환**: 설정 확인 완료 후 `/interview-setup/browser-check`로 리다이렉트
- **UI**: 로딩 화면만

#### 3. 브라우저 체크: `/interview-setup/browser-check`

- **처리**: Chrome 이외(Brave 포함)를 감지
- **성공 시**: 자동으로 `/interview-setup/camera-check`로 전환
- **실패 시**: Chrome 다운로드 유도 화면 표시
- **특징**: 지원 브라우저에서는 자동 전환

#### 4. 카메라 체크: `/interview-setup/camera-check`

- **UI**:
  - 스텝 인디케이터(1/3: 카메라)
  - 카메라 디바이스 선택 드롭다운
  - 비디오 프리뷰
  - 「다음」「뒤로」「건너뛰기」 버튼
- **Redis 저장**: `selectedCamera`
- **전환**:
  - 다음 → `/interview-setup/mic-check`
  - 뒤로 → `process.env.NEXT_PUBLIC_ENTRY_URL` 또는 `/interview-setup/enter-name`
  - 건너뛰기 → `/interview-setup/select-interviewer`

#### 5. 마이크 체크: `/interview-setup/mic-check`

- **UI**:
  - 스텝 인디케이터(2/3: 마이크)
  - 마이크 디바이스 선택 드롭다운
  - Web Speech API 지원 확인
  - 음성 레벨 시각화
- **처리**: Speech Recognition API의 동작 확인
- **Redis 저장**: `selectedMic`
- **전환**:
  - 다음 → `/interview-setup/speaker-check`
  - 뒤로 → `/interview-setup/camera-check`
  - 건너뛰기 → `/interview-setup/select-interviewer`

#### 6. 스피커 체크: `/interview-setup/speaker-check`

- **UI**:
  - 스텝 인디케이터(3/3: 스피커)
  - 스피커 디바이스 선택 드롭다운
  - 테스트 음성 재생 기능
- **처리**: `setSinkId()` API로 스피커 설정
- **Redis 저장**: `selectedSpeaker`
- **전환**:
  - 다음 → `/interview-setup/select-interviewer`
  - 뒤로 → `/interview-setup/mic-check`

#### 7A. 이름+어드바이저 입력(다른 패턴): `/interview-setup/enter-name-and-adviser`

- **UI**: 이름 입력 + 어드바이저 선택 기능
- **처리**: `use-adviser-list.hook.ts`로 어드바이저 목록 조회
- **특징**: 더 상세한 입력 폼
- **전환**: 
  - 다음 → `/interview-setup/select-interviewer`
  - 뒤로 → `/interview-setup/browser-check`

#### 8. 면접 담당자 선택: `/interview-setup/select-interviewer`

- **UI**:
  - 이용 가능한 면접 담당자(VRM) 목록 표시
  - `InterviewerItem` 컴포넌트로 담당자 표시
- **처리**:
  - `useSelectInterviewer()`로 선택 가능한 담당자 ID 조회
  - `interviewURL`의 동적 생성
- **Redis 저장**: `selectedInterviewer`
- **최종 전환**: 면접 화면(`interviewURL`)

### 공통 처리(layout.tsx)

#### 보안 검증

- `validateSessionAndCookie()`: 세션+쿠키 검증
- 검증 실패 시: `notFound()`로 404 에러

#### 프로바이더

- `AudioContextProvider`: 모든 스텝에서 음성 처리 컨텍스트를 제공

### 기술적 특징

#### 데이터 영속화

- **Redis**: 사용자 선택(카메라, 마이크, 스피커, 면접 담당자)
- **키 형식**: `{hashedEmail}:selectedCamera` 등
- **용도**: 페이지 전환 간 설정 유지, 리로드 대응

#### 디바이스 관리

- **카메라**: `navigator.mediaDevices.enumerateDevices()`
- **마이크**: Web Speech API 동작 확인 + 디바이스 선택
- **스피커**: `setSinkId()` API(Chrome 한정)

#### 전환 패턴

1. **기본 선형 플로우**: enter-name → config-check → browser-check → camera → mic → speaker → select-interviewer
2. **어드바이저 선택 플로우**: enter-name-and-adviser → select-interviewer(디바이스 설정 건너뜀)
3. **건너뛰기 기능**: camera/mic/speaker에서 바로 select-interviewer로
4. **뒤로 가기 기능**: 각 스텝에서 이전 스텝으로
5. **자동 전환**: config-check, browser-check는 조건을 충족하면 자동 전환

### 현재 동선의 과제와 특징

#### 유연한 설계

- 건너뛰기 기능으로 디바이스 설정 생략 가능
- 뒤로 가기 기능으로 수정 가능
- Redis를 통한 설정 영속화

#### 진입점의 다양성

- `enter-name`: 기본 이름 입력부터 시작(표준 플로우)
- `enter-name-and-adviser`: 이름+어드바이저 입력부터 시작(특정 케이스용)
- 각종 디바이스 체크: 개별 스텝에 직접 접근 가능(다른 화면에서의 전환)
- 2가지 서로 다른 이름 입력 패턴의 병존

#### 브라우저 제한

- Chrome 이외는 이용 불가(Brave도 제외)
- Web Speech API, setSinkId API에 의존

## 다음 단계

### 새 구현에서의 검토 사항

- [ ] 진입점의 통일·조정
- [ ] 동선의 간소화 또는 추가
- [ ] 건너뛰기 기능 재검토
- [ ] 모바일 대응 고려
- [ ] 사용성 향상

### 조사가 필요한 항목

- [ ] 실제 사용자 동선에서의 문제점
- [ ] 디바이스 설정을 건너뛸 때 면접 품질에 미치는 영향
- [ ] enter-name과 enter-name-and-adviser의 사용 구분 기준
