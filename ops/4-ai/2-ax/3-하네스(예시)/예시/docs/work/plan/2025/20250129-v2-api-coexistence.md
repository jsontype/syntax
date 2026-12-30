# v1/v2 synthesize_speech API 공존 구현 절차

## 개요

OpenAPI 재생성 방식으로 v1/v2 API를 공존시키는 상세 구현 절차.

---

## Phase 1: 백엔드 대응

### 1.1 v2 엔드포인트 작성

**파일**: `app1-ai-backend/app/api/v2/synthesize_speech.py`

```python
"""
synthesize_speech v2 엔드포인트
"""

import time

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from app.core.logger.logger import get_logger, init_logger
from app.services.speech_synthesis import SpeechOptions, SpeechSynthesisService

init_logger()
logger = get_logger(__name__)


class SpeechRequestV2(BaseModel):
    """v2 요청 모델"""
    speakMessage: str = Field(..., description="Message to synthesize")
    speechOptions: SpeechOptions = Field(..., description="Speech synthesis options")
    # v2에서 추가할 필드가 있으면 여기에


class SpeechResponseV2(BaseModel):
    """v2 응답 모델"""
    audioContent: str = Field(..., description="Base64-encoded audio content")
    # v2에서 추가할 필드가 있으면 여기에


router = APIRouter()


@router.post("/", response_model=SpeechResponseV2)
async def synthesize_speech_v2(request: SpeechRequestV2):
    """
    v2: 텍스트를 음성 합성
    """
    start_time = time.time()

    speak_message = request.speakMessage
    speech_options = request.speechOptions

    if not speak_message:
        raise HTTPException(status_code=400, detail="Text cannot be empty")

    try:
        speech_service = SpeechSynthesisService.get_instance()
        audio_content = speech_service.synthesize_speech(speak_message, speech_options)

        end_time = time.time()
        logger.info("Response time of synthesize_speech_v2: %.2f seconds", end_time - start_time)

        return SpeechResponseV2(audioContent=audio_content)
    except Exception as error:
        raise HTTPException(status_code=500, detail=f"음성 합성에 실패했습니다: {str(error)}") from error
```

### 1.2 main.py에 라우터 등록

**파일**: `app1-ai-backend/app/main.py`

```python
# import 추가(파일 상단)
from app.api.v2 import synthesize_speech as synthesize_speech_v2

# 라우터 등록 추가(app.include_router 섹션)
app.include_router(
    synthesize_speech_v2.router,
    tags=["Virtual Human Interview v2"],
    prefix="/api/v2/synthesize_speech",
)
```

### 1.3 동작 확인

```bash
# 백엔드 기동
cd app1-ai-backend
uvicorn app.main:app --reload --port 8000

# OpenAPI UI에서 확인
# http://localhost:8000/docs 에 접속
# /api/v2/synthesize_speech/ 가 표시되는 것을 확인
```

---

## Phase 2: 프런트엔드 대응

### 2.1 API 클라이언트 재생성

```bash
cd app1-frontend

# 백엔드가 기동 중인 상태에서 실행
npm run generate-api
```

### 2.2 생성 결과 확인

**확인 파일**: `src/types/typescript-axios/api.ts`

다음과 같은 v2 메서드가 생성되어 있는지 확인:

```typescript
// VirtualHumanInterviewApi 클래스 안
synthesizeSpeechApiV2SynthesizeSpeechPost(
  speechRequestV2: SpeechRequestV2,
  options?: RawAxiosRequestConfig
): Promise<(axios?: AxiosInstance, basePath?: string) => AxiosPromise<SpeechResponseV2>>
```

### 2.3 호출 코드 갱신

**파일**: `src/hooks/audio-hooks/use-voice-synthesis.hook.ts`

```typescript
// v1을 호출하는 경우(기존)
const { data: response } = await api.synthesizeSpeechApiSynthesizeSpeechPost({
  speakMessage: speakMessage,
  speechOptions: {
    voiceName: options.voiceName,
    style: options.style,
    rate: options.rate,
  },
});

// v2를 호출하는 경우(신규)
const { data: response } = await api.synthesizeSpeechApiV2SynthesizeSpeechPost({
  speakMessage: speakMessage,
  speechOptions: {
    voiceName: options.voiceName,
    style: options.style,
    rate: options.rate,
  },
});
```

---

## Phase 3: 검증

### 체크리스트

- [ ] 백엔드: v2 엔드포인트가 `/docs`에 표시된다
- [ ] 백엔드: v1 엔드포인트가 계속 동작한다
- [ ] 프런트엔드: `api.ts`에 v2 메서드가 생성되어 있다
- [ ] 프런트엔드: v2 API 호출이 성공한다
- [ ] 프런트엔드: v1 API 호출이 계속 동작한다

---

## 보충: v1/v2를 동적으로 전환하고 싶은 경우

```typescript
// use-voice-synthesis.hook.ts

type ApiVersion = 'v1' | 'v2';

export const useVoiceSynthesis = (version: ApiVersion = 'v1') => {
  const { api } = useVirtualHumanInterviewApi();

  const synthesize = async (message: string, options: SpeechOptions) => {
    if (version === 'v2') {
      return api.synthesizeSpeechApiV2SynthesizeSpeechPost({
        speakMessage: message,
        speechOptions: options,
      });
    }
    return api.synthesizeSpeechApiSynthesizeSpeechPost({
      speakMessage: message,
      speechOptions: options,
    });
  };

  return { synthesize };
};
```
