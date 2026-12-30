# iOS 17.0의 음성 인식 mimeType 오류 조사 보고서

## 문제 개요
- **오류**: `음성 인식 초기화 오류: NotSupportedError: mimeType is not supported`
- **환경**: iOS 17.0 Safari
- **영향**: 음성 인식 기능이 동작하지 않아 음성 입력 불가
- **발생 지점**: MediaRecorder를 사용하는 녹음 관련 hooks

## 조사 결과

### 1. 문제의 원인

현재 구현:
```typescript
const mediaRecorder = new MediaRecorder(stream);
// 또는
const mimeType = 'audio/webm;codecs=opus';
```

**근본 원인**:
- iOS Safari는 WebM과 Opus 코덱을 지원하지 않는다
- Safari에서 지원하는 것은 MP4 컨테이너(H.264/AAC)뿐
- `audio/webm;codecs=opus`를 지정하면 `NotSupportedError`가 발생

### 2. Safari의 지원 현황

| 포맷 | Chrome/Firefox | Safari/iOS | 
|------------|---------------|------------|
| audio/webm;codecs=opus | ✅ | ❌ |
| audio/webm | ✅ | ❌ |
| audio/mp4 | ✅ | ✅ |
| video/mp4 | ✅ | ✅ |

### 3. 기존 프로젝트의 녹음 구현

조사한 다른 녹음 구현:
- `use-user-video-recording.hook.ts`: mimeType 미지정(브라우저 기본값에 의존)
- `use-screen-recording.hook.ts`: mimeType 미지정(브라우저 기본값에 의존)

이것들이 iOS에서 동작하고 있다면, 브라우저가 기본값으로 적절한 mimeType을 선택하고 있을 가능성이 있다.

## 권장 해결책

### 1. 브라우저 호환성을 고려한 mimeType 선택

```typescript
// mimeType 선택 헬퍼 함수
const getSupportedMimeType = (): string => {
  // 지원되는 mimeType을 우선순위 순으로 체크
  const mimeTypes = [
    'audio/webm;codecs=opus',  // Chrome/Firefox 우선
    'audio/webm',
    'audio/mp4',               // Safari/iOS용
  ];

  // MediaRecorder.isTypeSupported를 사용할 수 있는 경우
  if (typeof MediaRecorder !== 'undefined' && MediaRecorder.isTypeSupported) {
    for (const mimeType of mimeTypes) {
      if (MediaRecorder.isTypeSupported(mimeType)) {
        console.log('[Recording] 선택된 mimeType:', mimeType);
        return mimeType;
      }
    }
  }

  // 폴백: 브라우저 기본값을 사용
  console.log('[Recording] 기본 mimeType을 사용');
  return '';  // 빈 문자열로 브라우저 기본값을 사용
};

// MediaRecorder 생성 시 사용 예
const initializeRecording = async () => {
  // ...기존 코드...
  
  const mimeType = getSupportedMimeType();
  const recorderOptions: MediaRecorderOptions = {
    audioBitsPerSecond: 128000,
  };
  
  // mimeType이 비어 있지 않을 때만 설정
  if (mimeType) {
    recorderOptions.mimeType = mimeType;
  }
  
  console.log('[Recording] MediaRecorder 생성 중...', recorderOptions);
  
  let recorder: MediaRecorder;
  try {
    recorder = new MediaRecorder(stream, recorderOptions);
    console.log('[Recording] MediaRecorder 생성 성공:', recorder);
  } catch (error) {
    console.error('[Recording] MediaRecorder 초기화 오류:', error);
    
    // mimeType 오류인 경우 기본값으로 재시도
    if (error instanceof DOMException && error.name === 'NotSupportedError') {
      console.log('[Recording] mimeType이 지원되지 않습니다. 기본값으로 재시도합니다.');
      recorder = new MediaRecorder(stream, {
        audioBitsPerSecond: 128000,
      });
      console.log('[Recording] MediaRecorder 생성 성공(기본 mimeType):', recorder);
    } else {
      throw error;
    }
  }
  
  // ...기존 코드...
};
```

### 2. 백엔드 대응 확인

서버 쪽에서 audio/mp4 형식을 받을 수 있는지 확인이 필요:
- WebSocket을 통해 base64로 인코딩한 음성 데이터를 전송
- 서버 쪽 디코드 처리가 mp4 형식을 지원하는지

### 3. 오류 처리 개선

```typescript
try {
  const recorder = new MediaRecorder(stream, recorderOptions);
  // ...
} catch (error) {
  console.error('[Recording] MediaRecorder 초기화 오류:', error);
  
  // mimeType 오류인 경우 기본값으로 재시도
  if (error instanceof DOMException && error.name === 'NotSupportedError') {
    console.log('[Recording] mimeType이 지원되지 않습니다. 기본값으로 재시도합니다.');
    const recorder = new MediaRecorder(stream, {
      audioBitsPerSecond: 128000,
    });
    // ...
  }
}
```

## 구현 우선순위

1. **높은 우선순위**: mimeType 선택 로직 구현
   - 문제를 즉시 해결할 수 있음
   - 기존 코드에 대한 영향이 최소

2. **중간 우선순위**: 오류 처리 개선
   - 사용자 경험 향상
   - 디버깅 정보 보강

3. **낮은 우선순위**: 백엔드 호환성 확인
   - mp4 형식 음성 데이터 처리 검증

## 테스트 방법

1. **iOS Safari 테스트**
   - iOS 17.0 실기기 또는 시뮬레이터
   - 음성 인식 기능의 동작 확인

2. **크로스 브라우저 테스트**
   - Chrome(Windows/Mac): webm 형식이 선택되는 것을 확인
   - Firefox: webm 형식이 선택되는 것을 확인
   - Safari(Mac): mp4 형식이 선택되는 것을 확인

3. **콘솔 로그 확인**
   - 선택된 mimeType 확인
   - 오류 메시지 유무

## 참고 정보

- [Stack Overflow: MediaRecorder iOS 14.6: mimeType not supported](https://stackoverflow.com/questions/67874713/mediarecorder-ios-14-6-mimetype-not-supported)
- [MDN: MediaRecorder.isTypeSupported()](https://developer.mozilla.org/en-US/docs/Web/API/MediaRecorder/isTypeSupported_static)
- [WebKit Blog: MediaRecorder API](https://webkit.org/blog/11353/mediarecorder-api/)

## 관련 파일

- `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts` - 수정 대상
- `docs/work/20250820-webm-still-image-investigation.md` - 유사한 녹화 문제 조사