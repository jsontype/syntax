# 튜토리얼용 초기 메시지 조사 보고

## 조사 일시
2025년 1월 16일

## 조사 결과

### 1. sceneType의 값과 종류

현재 sceneType에는 다음 값이 존재한다:

#### 구현에서 사용되는 값
- `"trial"` - 일반 트라이얼 면접
- `"trial_changing"` - 경력직용 트라이얼 면접
- `"trial_en"` - 영어판 트라이얼 면접
- `"custom"` - 커스텀 기업 면접
- `"tutorial"` - 튜토리얼 모드

#### 타입 정의(InterviewSceneType)
`src/types/interview-scene.ts`에 정의된 공식 타입:
- `'student'` - 학생용
- `'career'` - 이직자용
- `'self_pr'` - 자기 PR 특화

**주의**: 실제 컴포넌트에서는 sceneType을 string 타입으로 다루고 있으며, 위 타입 정의와는 다른 값이 사용된다.

### 2. 인사 메시지 재생 플로우

#### 음성 재생 구조
1. **GREETING_REQUEST**의 구성
   - `assistantSentence`: 표시할 텍스트 메시지
   - `audio.type`: `'prerecorded'`(사전 녹음)
   - `audio.urls`: 음성 파일 경로(예: `/audios/female/greeting.wav`)

2. **초기 메시지의 흐름**
   ```typescript
   // engine1-viewer.tsx의 212-259행
   useEffect(() => {
     // 최초 인사 처리
     if (기존 이력이 없는 경우) {
       // GREETING_REQUEST를 생성
       const request = {
         ...GREETING_REQUEST,
         onEnded: () => { /* 종료 처리 */ }
       };
       addRequestToQueue(request);
     }
   })
   ```

3. **현재의 문제점**
   - 텍스트(assistantSentence)와 음성 파일(greeting.wav)이 불일치
   - greeting.wav에는 면접용 음성이 녹음되어 있음
   - 튜토리얼용 텍스트로 바꿔도 음성은 면접용 그대로

### 3. 음성 파일 관리

#### 디렉터리 구조
```
public/audios/
├── female/       # 여성 면접관 음성
│   ├── greeting.wav  # 인사 음성(면접용)
│   └── ...
├── male/         # 남성 면접관 음성
│   ├── greeting.wav  # 인사 음성(면접용)
│   └── ...
└── ...
```

#### 음성 제작 방법
- Azure AI Speech Studio의 Audio Content Creation으로 제작
- SSML 파일로 설정을 관리
- 자세한 내용은 `public/audios/README.md`에 기재

### 4. 최적의 구현 방법 제안

#### 안 1: 튜토리얼 전용 음성 파일 추가(권장)
```typescript
// 음성 파일 구성
public/audios/female/greeting-tutorial.wav  // 신규 작성
public/audios/male/greeting-tutorial.wav    // 신규 작성

// 코드 변경
const getGreetingAudioUrl = () => {
  if (sceneType === 'tutorial') {
    return `${basePath}/greeting-tutorial.wav`;
  }
  return `${basePath}/greeting.wav`;
};
```

**장점**:
- 음성과 텍스트의 완전한 일치
- 자연스러운 경험
- 기존 면접 플로우에 영향 없음

**단점**:
- 신규 음성 파일 작성이 필요
- Speech Studio에서의 음성 합성 작업이 필요

#### 안 2: 텍스트 음성 변환(TTS) 사용
```typescript
if (sceneType === 'tutorial') {
  // synthesizeAudioBuffer로 음성을 동적 생성
  request.audio.type = 'generated';
  const buffer = await synthesizeAudioBuffer(request);
  request.audio.audioBuffers = [buffer];
}
```

**장점**:
- 음성 파일 작성 불필요
- 텍스트 변경이 즉시 반영됨

**단점**:
- 최초 로드 시 지연
- 음성 품질이 다소 떨어질 가능성

#### 안 3: 음성 없이 텍스트만 변경(임시 대응)
```typescript
if (sceneType === 'tutorial') {
  // 음성을 무음으로 하고 텍스트만 표시
  request.audio.type = 'silence';
  request.audio.urls = [];
}
```

**장점**:
- 즉시 구현 가능
- 음성과 텍스트의 불일치를 회피

**단점**:
- 사용자 경험 저하
- 튜토리얼의 설명력 저하

## 권장 사항

1. **단기 대응**: 안 3(텍스트만)으로 임시 대응
2. **중기 대응**: 안 1(전용 음성 파일)을 구현
   - Speech Studio에서 튜토리얼용 음성을 작성
   - `greeting-tutorial.wav`로 저장
   - sceneType에 따른 조건 분기를 구현

3. **구현 시 주의점**
   - sceneType 값은 문자열로 다룬다(타입 정의와 구현의 불일치에 주의)
   - 음성 파일 경로는 면접관별(female/male/en-female 등)로 필요
   - GREETING_REQUEST 생성 시 sceneType을 고려해야 함

## 다음 단계

1. 어느 구현안을 채택할지 결정
2. 음성 파일이 필요한 경우 Speech Studio에서 작성
3. 코드 구현과 테스트
4. 모든 면접관 타입에서 동작 확인