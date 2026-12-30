# 라이브 화면의 모달 버그

## 기본 정보

- **보고일**: 2026-03-13
- **GitHub Issue**: TBD
- **보고자**: TBD
- **영향 범위**: 라이브 화면의 모달 표시(STT 환경만)

## 실시 환경

- **URL**: https://app.development.app2.app0-dev.example/?company_code=company1&job_code=company1-performance&stt=1
- **환경**: development (STT)
- **문제 1 디바이스**: PC
- **문제 2 디바이스**: iPhone

## 문제 정리

### 문제 1: PC / STT 환경 - 면접 종료 모달의 표시 순서 버그

- 1회째 면접을 「면접 종료하기」 버튼으로 중도 이탈한 뒤 2회째를 시작하면, 「화면 녹화 허용 모달」보다 먼저 「면접 종료 모달」이 표시된다
- 끝까지 진행해 종료한 경우에는 발생하지 않는다
- 중도 이탈한 경우에는 확실히 재현된다
- **STT 환경에서만 발생**(VAD 환경·다른 기업(company62, company10 등)에서는 미발생)

### 문제 2: iPhone / STT 환경 - 면접이 중간에 진행되지 않게 된다

- iPhone으로 STT 환경 면접을 실시하던 중 면접이 중간에 진행되지 않게 된다
- 콘솔에 에러는 나오지 않지만 면접 종료 후 네트워크 에러가 표시된다

## 현상(원문)

늦어서 죄송합니다. STT 환경을 PC에서 「면접 종료 확인 모달」을 확인했을 때 버그로 보이는 동작을 확인했습니다.
1회째에 「면접 종료하기」 버튼으로 면접을 중도 이탈한 경우, 이어서 2회째를 실시하면 원래는 처음에 「화면 녹화 허용 모달」이 나와야 하는데, 그보다 먼저 「면접 종료 모달」이 표시되는 것을 확인했습니다.
https://drive.google.com/file/d/FILE_ID/view?usp=drive_link
[17:49]이 건은 끝까지 진행해 종료한 경우에는 2회째를 실시해도 문제없이 동작하는 것을 확인했습니다만, 「면접 종료하기」 버튼으로 면접을 중도 이탈한 경우에는 현재까지 확실히 발생하는 것을 확인했습니다.

위의 퍼포먼스 대응(STT) 건에서, iPhone으로 실시했을 때
중간에 면접이 진행되지 않게 된 것을 확인했습니다. 콘솔 로그에도 특별히 에러는 표시되지 않았습니다만, 면접 종료 후에 네트워크 에러 error가 표시됩니다.
·동영상
https://drive.google.com/file/d/FILE_ID/view?usp=drive_link
·리포트
https://app.development.app2.app0-dev.example/company-report/cc5dde59-74d7-410b-84fe-c3a8900e63[…]code=company1&job_code=company1-performance&stt=1

STT 환경을 PC에서 「면접 종료 확인 모달」을 확인했을 때 버그로 보이는 동작을 확인한 건에 대해, VAD 환경 및 company62, company10 등 다른 기업에서도 만약을 위해 확인했습니다만 현재까지 발생하지 않아, STT 환경에서만 발생하는 것 같습니다.
https://app.development.app2.app0-dev.example/?company_code=company1&job_code=company1-performance&stt=1

## 재현 절차

### 문제 1
1. STT 환경에서 PC로 면접을 시작한다
2. 「면접 종료하기」 버튼으로 중도 이탈한다
3. 이어서 2회째 면접을 시작한다
4. 「화면 녹화 허용 모달」 전에 「면접 종료 모달」이 표시된다

### 문제 2
1. STT 환경에서 iPhone으로 면접을 시작한다
2. 중간에 면접이 진행되지 않게 된다
3. 면접 종료 후 네트워크 에러가 표시된다

## 기대 동작

### 문제 1
- 2회째 면접 시작 시 「화면 녹화 허용 모달」이 가장 먼저 표시될 것

### 문제 2
- iPhone에서도 면접이 끝까지 정상 진행될 것

## 근거 자료

- 동영상(문제 1): https://drive.google.com/file/d/FILE_ID/view?usp=drive_link
- 동영상(문제 2): https://drive.google.com/file/d/FILE_ID/view?usp=drive_link
- 리포트(문제 2): https://app.development.app2.app0-dev.example/company-report/cc5dde59-74d7-410b-84fe-c3a8900e63[…]code=company1&job_code=company1-performance&stt=1
- 재현 URL: https://app.development.app2.app0-dev.example/?company_code=company1&job_code=company1-performance&stt=1

## 원인 분석

TBD

## 관련 코드

- `src/components/contents/interview-screen/v2/stt/interview-screen.tsx`
