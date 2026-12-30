# WebRTC 스트림 최적화 구현 계획

## 문제 개요
- 현재 면접 시작 시 7개의 스트림이 생성되고 있다
- 과도한 스트림 때문에 「Canvas stream not ready」나 「memory access out of bounds」 에러가 발생
- video-box의 영상이 첫 정지 화면에서 갱신되지 않는 문제

## 스트림 내역(현황)
1. **카메라 확인**: 2개
2. **마이크 확인**: 2개  
3. **면접 화면**: 2개
4. **화면 녹화**: 1개
합계: 7개

## 구현 우선순위(영상 멈춤 방지를 최우선)

### Step 0: 즉효성 있는 소규모 수정(WASM OOB 대책)

**목적**: 메모리 에러로 영상 갱신이 멈추는 것을 방지한다

#### 구현 내용
1. **send() 직렬화 + 0×0 가드**
   ```typescript
   let busy = false;
   const onFrame = async () => {
     if (!video.videoWidth || !video.videoHeight) return; // 0×0 가드
     if (busy) return;                                    // 다중 send 금지
     busy = true;
     try { await selfie.send({ image: video }); }
     finally { busy = false; }
   };
   ```

2. **requestFrame() 주도의 지속 렌더링**
   ```typescript
   // onResults 마지막에 반드시 호출
   track?.requestFrame?.(); // 다음 프레임 요청을 확실하게
   ```

3. **캔버스 재사용과 메모리 관리**
   - 프레임마다 new 하지 않는다(메모리 단편화 방지)
   - canvas.width/height는 변경될 때만 갱신
   - 불필요한 객체는 즉시 해제

#### 절차
- [ ] VideoBox의 selfie.send()에 직렬화 가드 추가
- [ ] 0×0 크기 확인 구현
- [ ] requestFrame()의 확실한 호출 구현
- [ ] 캔버스 재사용 로직 구현
- [ ] 메모리 누수 지점 특정과 수정

### Step 1: Canvas Stream 안정화

**목적**: 초기화를 확실히 수행하고 지속적인 영상 갱신을 보장한다

#### 구현 내용
1. **Canvas Stream의 지연 초기화와 재시작 기능**
   ```typescript
   // 첫 렌더링 성공을 확인한 뒤 captureStream
   let frameCount = 0;
   selfie.onResults((res) => {
     // 렌더링 처리...
     frameCount++;
     
     // 3프레임이 정상 렌더링된 뒤 초기화(안정성 확보)
     if (!canvasStreamRef.current && frameCount >= 3) {
       const stream = canvas.captureStream(); // fps를 지정하지 않아 자동
       canvasStreamRef.current = stream;
       onCanvasStreamCallback?.(stream);
     }
     
     // 지속적인 갱신을 보장
     track?.requestFrame?.();
   });
   ```

2. **에러 시 자동 복구 메커니즘**
   ```typescript
   // 프레임 갱신 감시
   let lastUpdateTime = Date.now();
   const checkFreeze = setInterval(() => {
     if (Date.now() - lastUpdateTime > 3000) {
       console.warn('Video freeze detected, restarting...');
       restartVideoProcessing();
     }
   }, 1000);
   ```

3. **녹화 측 에러 처리 강화**
   ```typescript
   try {
     const stream = await Promise.race([
       canvasStreamPromise,
       new Promise((_, reject) => 
         setTimeout(() => reject(new Error('Canvas stream timeout')), 5000)
       )
     ]);
   } catch (error) {
     // fallback 처리(사용자 알림, 재시도)
   }
   ```

#### 절차
- [ ] 지연 초기화 로직 구현
- [ ] 프레임 갱신 감시 구현
- [ ] 자동 복구 메커니즘 구현
- [ ] 녹화 측 타임아웃과 에러 처리

### Step 2: 인프라 설정(화면 녹화 비활성화)

**목적**: 리소스 부하를 즉시 경감(-1개)

#### 절차
- [ ] 인프라 팀과 조율해 `NEXT_PUBLIC_DISABLE_RECORDING=true` 설정
- [ ] 설정 후 동작 확인(getDisplayMedia가 호출되지 않는 것을 확인)

### Step 3: 스트림 개수 감축(Provider화)

**목적**: 근본적인 리소스 사용량 감축

#### Phase 3-1: interview-setup에 MediaStreamProvider 도입
- [ ] `/src/app/interview-setup/layout.tsx`에 MediaStreamProvider 추가
- [ ] VideoBox에서 `sharedStream` 존재 확인을 우선
- [ ] 면접 셋업 하위에서 카메라/마이크 1개를 공유

#### Phase 3-2: 디바이스 변경 시 replaceTrack 구현
- [ ] 디바이스 ID가 같으면 새 스트림 생성을 피한다
- [ ] replaceTrack을 통한 차분 교체 구현
- [ ] webrtc-internals에서 트랙 수 감소를 확인

## 기대 효과

### Step 0의 효과
- 메모리 에러로 인한 영상 멈춤 방지
- WASM OOB 에러의 대폭 감소
- 지속적인 프레임 갱신 보장

### Step 1의 효과
- Canvas stream not ready 에러 방지
- 영상 멈춤의 자동 감지와 복구
- 안정적인 영상 스트리밍

### Step 2의 효과
- 즉시 스트림 1개 감축(7→6개)
- 시스템 전체의 부하 경감

### Step 3의 효과
- 최대 3개의 스트림 감축(6→3~4개)
- 메모리 사용량의 대폭 감축
- 근본적인 안정성 향상

## 리스크와 대책
- **Step 0**: 최소한의 변경이라 부작용이 적고, 즉시 효과를 확인할 수 있다
- **Step 1**: 자동 복구로 최악의 경우에도 계속 진행 가능
- **Step 2**: 환경 변수만으로 즉시 롤백 가능
- **Step 3**: 단계적 구현으로 영향 범위를 제어

## 테스트 항목
- [ ] 영상이 지속적으로 갱신되는지 확인(3분 이상)
- [ ] chrome://webrtc-internals/에서 프레임 레이트 감시
- [ ] 메모리 사용량 추이 확인
- [ ] 에러 발생 시 자동 복구 동작 확인
- [ ] 고부하 시 동작 확인(여러 탭, 장시간 동작)