# Playwright 음성 E2E 테스트 도입 - 구현 작업 계획

**작업 기간**: 2025/07/19 ~ 2025/08/09 (3주간)
**담당자**: 개발팀
**목적**: 음성 AI 면접 시스템의 품질 보증과 E2E 테스트 자동화

## ✅ TODO 목록

### **Week 1: 기반 셋업 (7/19 - 7/25)**
- [ ] Playwright 설치와 기본 설정
- [ ] package.json에 E2E 테스트용 스크립트 추가
- [ ] playwright.config.ts 작성(음성 대응 설정 포함)
- [ ] playwright.config.ts 음성 설정 작성
- [ ] 브라우저 권한·음성 디바이스 목 설정
- [ ] 테스트 디렉터리 구조 작성
- [ ] 면접 시나리오별 음성 파일 작성
- [ ] 일본어 음성 인식 테스트용 데이터 준비
- [ ] 에러 케이스용 비정상 음성 데이터 준비

### **Week 2: 기본 플로우 구현 (7/26 - 8/1)**
- [ ] 면접 시작부터 종료까지의 전체 플로우 테스트 구현
- [ ] 음성 입력→음성 인식→API 호출→음성 합성→재생 흐름
- [ ] UI 상태 전환 확인 테스트
- [ ] 여러 패턴의 음성 인식 정확도 측정
- [ ] 기대 텍스트와의 유사도 계산 구현
- [ ] 인식 시간·정확도 메트릭 수집
- [ ] 음성 인식 시작 시간 측정
- [ ] 음성 합성 응답 시간 측정
- [ ] 메모리 사용량·CPU 사용률 모니터링

### **Week 3: 에러 핸들링·통합 (8/2 - 8/9)**
- [ ] 마이크 접근 거부 시 폴백
- [ ] 음성 인식 API 장애 시 대응
- [ ] 음성 합성 실패 시 에러 표시
- [ ] 저대역폭에서의 음성 품질 테스트
- [ ] 연결 끊김 시 자동 복구 테스트
- [ ] 타임아웃 처리 확인
- [ ] GitHub Actions workflow 파일 작성
- [ ] 음성 테스트용 환경 설정
- [ ] 테스트 결과 리포트·아티팩트 저장

### **품질 지표 체크리스트**
- [ ] 음성 인식 시작 시간: 1.5초 이내
- [ ] VAD 구동 시간: 800ms 이내
- [ ] 음성 합성 응답: 3초 이내
- [ ] E2E 완료 시간: 30초 이내
- [ ] 음성 인식 정확도: 85% 이상(평균)
- [ ] 테스트 안정성: 95% 이상(플레이키 비율 5% 이하)
- [ ] 에러 핸들링: 100%(전체 에러 케이스 대응)
- [ ] 음성 관련 컴포넌트: 80% 이상
- [ ] 에러 시나리오: 100%
- [ ] 주요 플로우: 100%

### **주차별 완료 체크리스트**
**Week 1 완료 시:**
- [ ] Playwright 환경이 정상 동작
- [ ] 음성 테스트 파일 준비 완료
- [ ] 기본적인 음성 입력 테스트 1개가 동작
- [ ] CI 환경에서의 음성 테스트 실행 확인

**Week 2 완료 시:**
- [ ] 면접 플로우 전체의 E2E 테스트가 동작
- [ ] 음성 인식 정확도 측정 테스트가 동작
- [ ] 성능 측정 테스트가 동작
- [ ] 테스트 결과 리포트가 생성됨

**Week 3 완료 시:**
- [ ] 에러 핸들링 테스트 완비
- [ ] 네트워크 장애 테스트 완비
- [ ] CI/CD 파이프라인 가동
- [ ] 테스트 결과를 PR에서 확인 가능

## 📋 작업 개요

음성 인식·VAD·음성 합성을 포함한 면접 플로우 전체의 E2E 테스트를 Playwright로 구현하고, 지속적인 품질 보증 체계를 구축한다.

### 중점 테스트 영역
- ✅ 면접 시작→음성 입력→AI 응답→음성 재생의 기본 플로우
- ✅ 음성 인식 에러 시 폴백 동작
- ✅ 네트워크 불안정 시 동작

## 📅 구현 일정

### **Week 1: 기반 셋업 (7/19 - 7/25)**

#### **Day 1-2: Playwright 환경 구축**
- [ ] Playwright 설치와 기본 설정
- [ ] package.json에 E2E 테스트용 스크립트 추가
- [ ] playwright.config.ts 작성(음성 대응 설정 포함)

**실행 명령어:**
```bash
npm install -D @playwright/test
npx playwright install --with-deps
```

**package.json에 추가:**
```json
{
  "scripts": {
    "test:e2e": "playwright test",
    "test:e2e:ui": "playwright test --ui",
    "test:e2e:voice": "playwright test --grep='voice'",
    "test:e2e:debug": "playwright test --debug"
  }
}
```

#### **Day 3-4: 음성 테스트 환경 설정**
- [ ] playwright.config.ts 음성 설정 작성
- [ ] 브라우저 권한·음성 디바이스 목 설정
- [ ] 테스트 디렉터리 구조 작성

**작성 파일:**
```
tests/e2e/
├── fixtures/
│   ├── audio/               # 테스트용 음성 파일
│   └── scenarios/           # 테스트 시나리오 데이터
├── helpers/
│   ├── voice-setup.ts       # 음성 테스트 공통 설정
│   └── audio-utils.ts       # 음성 관련 유틸리티
└── voice/                   # 음성 E2E 테스트
    ├── interview-basic-flow.spec.ts
    ├── voice-recognition-accuracy.spec.ts
    ├── voice-performance.spec.ts
    ├── error-handling.spec.ts
    └── network-instability.spec.ts
```

#### **Day 5-7: 테스트용 음성 데이터 준비**
- [ ] 면접 시나리오별 음성 파일 작성
- [ ] 일본어 음성 인식 테스트용 데이터 준비
- [ ] 에러 케이스용 비정상 음성 데이터 준비

**음성 파일 구성:**
```
tests/e2e/fixtures/audio/
├── greeting-ja.wav          # "こんにちは、よろしくお願いします"(안녕하세요, 잘 부탁드립니다)
├── self-intro-ja.wav        # 자기소개 패턴
├── technical-answer-ja.wav  # 기술 질문에 대한 답변
├── short-response-ja.wav    # 짧은 답변(1-2초)
├── long-response-ja.wav     # 긴 답변(30초 이상)
├── noisy-audio.wav          # 노이즈가 섞인 음성
└── silence.wav              # 무음 파일
```

### **Week 2: 기본 플로우 구현 (7/26 - 8/1)**

#### **Day 8-10: 면접 기본 플로우 테스트**
- [ ] 면접 시작부터 종료까지의 전체 플로우 테스트 구현
- [ ] 음성 입력→음성 인식→API 호출→음성 합성→재생 흐름
- [ ] UI 상태 전환 확인 테스트

**구현 파일:** `tests/e2e/voice/interview-basic-flow.spec.ts`

**테스트 케이스:**
- ✅ 면접 시작 버튼 클릭
- ✅ 마이크 접근 허용 확인
- ✅ VAD(음성 감지) 시작 확인
- ✅ 음성 인식 결과 표시 확인
- ✅ AI 응답 생성 대기
- ✅ 음성 합성·재생 확인
- ✅ 다음 질문으로 전환

#### **Day 11-12: 음성 인식 정확도 테스트**
- [ ] 여러 패턴의 음성 인식 정확도 측정
- [ ] 기대 텍스트와의 유사도 계산 구현
- [ ] 인식 시간·정확도 메트릭 수집

**구현 파일:** `tests/e2e/voice/voice-recognition-accuracy.spec.ts`

**정확도 기준:**
- 또렷한 음성: 90% 이상
- 일반적인 음성: 85% 이상
- 노이즈가 있는 음성: 70% 이상

#### **Day 13-14: 성능 테스트**
- [ ] 음성 인식 시작 시간 측정
- [ ] 음성 합성 응답 시간 측정
- [ ] 메모리 사용량·CPU 사용률 모니터링

**구현 파일:** `tests/e2e/voice/voice-performance.spec.ts`

**성능 기준:**
- 음성 인식 시작: 1.5초 이내
- 음성 합성 응답: 3초 이내
- VAD 구동: 800ms 이내

### **Week 3: 에러 핸들링·통합 (8/2 - 8/9)**

#### **Day 15-17: 에러 핸들링 테스트**
- [ ] 마이크 접근 거부 시 폴백
- [ ] 음성 인식 API 장애 시 대응
- [ ] 음성 합성 실패 시 에러 표시

**구현 파일:** `tests/e2e/voice/error-handling.spec.ts`

**에러 시나리오:**
- 마이크 접근 거부 → 텍스트 입력 모드
- 음성 인식 API 장애 → 에러 메시지 + 재시도
- 음성 합성 실패 → 텍스트 표시만
- 네트워크 끊김 → 오프라인 표시

#### **Day 18-19: 네트워크 불안정 시 테스트**
- [ ] 저대역폭에서의 음성 품질 테스트
- [ ] 연결 끊김 시 자동 복구 테스트
- [ ] 타임아웃 처리 확인

**구현 파일:** `tests/e2e/voice/network-instability.spec.ts`

**네트워크 시나리오:**
- 저속 연결(100kbps)에서의 동작 확인
- 간헐적 연결 끊김에서의 복구 확인
- 높은 지연 시간(1000ms+)에서의 동작 확인

#### **Day 20-21: CI/CD 통합**
- [ ] GitHub Actions workflow 파일 작성
- [ ] 음성 테스트용 환경 설정
- [ ] 테스트 결과 리포트·아티팩트 저장

**작성 파일:** `.github/workflows/e2e-voice-tests.yml`

## 🔧 기술 구현 상세

### **playwright.config.ts 음성 설정**
```typescript
import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: './tests/e2e',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: 'html',
  use: {
    baseURL: 'http://localhost:3000',
    trace: 'on-first-retry',
    // 음성 테스트용 설정
    launchOptions: {
      args: [
        '--use-fake-ui-for-media-stream',
        '--use-fake-device-for-media-stream',
        '--use-file-for-fake-audio-capture=./tests/e2e/fixtures/audio/test-voice.wav',
        '--allow-running-insecure-content',
        '--disable-web-security'
      ]
    }
  },
  projects: [
    {
      name: 'chromium-voice',
      use: { 
        ...devices['Desktop Chrome'],
        permissions: ['microphone', 'camera']
      }
    }
  ]
});
```

### **음성 테스트 공통 설정**
```typescript
// tests/e2e/helpers/voice-setup.ts
import { Page } from '@playwright/test';

export async function setupVoiceTest(page: Page, audioFile?: string) {
  // 마이크 권한 부여
  await page.context().grantPermissions(['microphone']);
  
  // 음성 파일 설정
  if (audioFile) {
    await page.addInitScript((file) => {
      window.testAudioFile = file;
    }, audioFile);
  }
  
  // Speech Recognition API 목
  await page.addInitScript(() => {
    window.mockSpeechRecognition = true;
  });
}

export function calculateSimilarity(text1: string, text2: string): number {
  // Levenshtein 거리 기반 유사도 계산
  const distance = levenshteinDistance(text1, text2);
  const maxLength = Math.max(text1.length, text2.length);
  return 1 - distance / maxLength;
}
```

### **기본 플로우 테스트 예**
```typescript
// tests/e2e/voice/interview-basic-flow.spec.ts
import { test, expect } from '@playwright/test';
import { setupVoiceTest } from '../helpers/voice-setup';

test.describe('음성 면접 기본 플로우', () => {
  test.beforeEach(async ({ page }) => {
    await setupVoiceTest(page, 'greeting-ja.wav');
    await page.goto('/interview-screen?company_code=test&job_code=test');
  });

  test('면접 시작→음성 입력→AI 응답→음성 재생', async ({ page }) => {
    // 1. 면접 시작
    await page.click('[data-testid="start-interview-button"]');
    await expect(page.locator('[data-testid="interview-active"]')).toBeVisible();

    // 2. 음성 입력 감지 대기
    await page.waitForSelector('[data-testid="voice-detection-active"]', { timeout: 5000 });

    // 3. 음성 인식 결과 확인
    const transcriptElement = page.locator('[data-testid="voice-transcript"]');
    await expect(transcriptElement).toContainText('こんにちは', { timeout: 10000 });

    // 4. AI 응답 대기
    await page.waitForSelector('[data-testid="ai-response-loading"]');
    await page.waitForSelector('[data-testid="ai-response-complete"]', { timeout: 15000 });

    // 5. 음성 재생 확인
    const audioElement = page.locator('audio[data-testid="ai-voice-playback"]');
    await expect(audioElement).toBeVisible();
    
    // 음성 재생 중 상태 확인
    await expect(page.locator('[data-testid="audio-playing"]')).toBeVisible();
  });
});
```

## 🎯 품질 지표·성공 기준

### **성능 지표**
- [ ] 음성 인식 시작 시간: 1.5초 이내
- [ ] VAD 구동 시간: 800ms 이내
- [ ] 음성 합성 응답: 3초 이내
- [ ] E2E 완료 시간: 30초 이내

### **정확도 지표**
- [ ] 음성 인식 정확도: 85% 이상(평균)
- [ ] 테스트 안정성: 95% 이상(플레이키 비율 5% 이하)
- [ ] 에러 핸들링: 100%(전체 에러 케이스 대응)

### **커버리지 지표**
- [ ] 음성 관련 컴포넌트: 80% 이상
- [ ] 에러 시나리오: 100%
- [ ] 주요 플로우: 100%

## 📋 체크리스트

### **Week 1 완료 시**
- [ ] Playwright 환경이 정상 동작
- [ ] 음성 테스트 파일 준비 완료
- [ ] 기본적인 음성 입력 테스트 1개가 동작
- [ ] CI 환경에서의 음성 테스트 실행 확인

### **Week 2 완료 시**
- [ ] 면접 플로우 전체의 E2E 테스트가 동작
- [ ] 음성 인식 정확도 측정 테스트가 동작
- [ ] 성능 측정 테스트가 동작
- [ ] 테스트 결과 리포트가 생성됨

### **Week 3 완료 시**
- [ ] 에러 핸들링 테스트 완비
- [ ] 네트워크 장애 테스트 완비
- [ ] CI/CD 파이프라인 가동
- [ ] 테스트 결과를 PR에서 확인 가능

## 🚨 구현 시 주의점

### **기술적 제약**
1. **음성 파일 품질**: 테스트용 음성은 실제 사용자 음성에 가까운 품질로 녹음
2. **타임아웃 설정**: 음성 처리는 시간이 걸리므로 적절한 타임아웃 설정 필수
3. **병렬 실행 제한**: 음성 테스트는 리소스를 많이 쓰므로 CI 환경에서는 1 worker로 실행
4. **플레이키 테스트 대책**: 음성 처리의 비결정성에 대응한 재시도 기능

### **환경 의존 대책**
1. **CI 환경 음성 설정**: Linux 환경의 PulseAudio 설정 필요
2. **브라우저 권한**: 마이크·카메라 권한 자동 부여 설정
3. **목 전략**: 실제 음성보다 예측 가능한 테스트 데이터를 중시

### **운영 고려 사항**
1. **테스트 실행 시간**: 음성 E2E는 시간이 걸리므로 적절한 실행 시점 설정
2. **결과 분석**: 실패 시 원인 특정을 쉽게 하는 로그·스크린샷
3. **지속적 개선**: 음성 품질 향상에 따른 테스트 케이스 추가

## 📊 기대 성과

### **단기 효과(3주 후)**
- 음성 면접 플로우의 품질 보증 체계 확립
- 음성 관련 버그의 조기 발견·수정
- 음성 기능에 대한 개발자의 신뢰도 향상

### **중장기 효과(3개월 후)**
- 음성 UX 품질의 지속적 향상
- 운영 환경의 음성 문제 대폭 감소
- 음성 기능 신규 개발·개선 속도 향상

---

**갱신 이력**
| 날짜 | 갱신자 | 변경 내용 |
|------|--------|----------|
| 2025/07/19 | Claude | 초판 작성 |

**관련 문서**
- `.claude/testing-strategies.md` - 전체 테스트 전략
- `vitest.config.ts` - 단위 테스트 설정
- `CLAUDE.md` - 프로젝트 개요