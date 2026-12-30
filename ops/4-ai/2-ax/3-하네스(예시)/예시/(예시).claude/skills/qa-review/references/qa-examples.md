# QA 확인 관점의 실제 예 패턴

이 파일은 QA 시트(docs/QA_sheet.tsv)에서 추출한 실제 QA 확인 관점 패턴을 수록한다.
URL 은 작성법의 예다. 실제로 적는 모집은 SKILL.md 의 Step 5「모집을 DB 로 확인하기」의 절차로 확인한다.

## 환경의 종류

| 환경 | 설명 | 사용 장면 |
|------|------|----------|
| 전 환경 | AI 면접, Service2, service1 취업 전부 | 공통 컴포넌트, 인증, 기반 변경 |
| AI 면접 | 기업용 면접 시스템 | 기업 설정, 면접 플로우, 리포트 |
| AI 면접(기업 설정만) | 특정 기업의 설정만 | 신규 기업 추가, 기존 기업의 설정 변경 |
| service1 취업 | 학생용 서비스 | `/service1/` 하위의 변경 |
| Service2 | 채용 서비스 연동 | Service2 고유 기능 |

## 패턴별 관점 템플릿

### 패턴1: 전 환경 대상 UI/UX 변경

```
▪️ 환경
·전 환경

▪️ 관점
·각종 페이지의 전환·인증 제어가 올바르게 이뤄질 것
·직접 링크로 로그인 후의 페이지를 볼 수 없는지 등의 확인
·PC 와 모바일 단말에서의 동작 확인
```

### 패턴2: 성능 개선

```
▪️ 환경
·전 환경

▪️ 관점
※ 대상 단말 한정 대응의 경우, 다른 곳에 영향이 없는지도 확인
·기업용 리포트 화면에서 기대한 개선을 확인할 수 있을 것
·기존 동작에 영향이 없음을 확인
```

### 패턴3: 기업 설정 추가

```
▪️ 환경
·AI 면접(기업 설정만)

▪️ 관점
·○○ 고객사의 환경이 정비돼 있을 것
·처음부터 끝까지 통과해 확인할 수 있을 것
·운영 URL 에서 정상적으로 동작할 것

▪️ URL
·QA 환경: https://app.development.app2.app0-dev.example/?company_code=xxx&job_code=xxx
·운영 환경: https://app.entry-interview.app0.example/?company_code=xxx&job_code=xxx-uuid
```

### 패턴3b: 기업 설정 추가(여러 모집)

```
▪️ 환경
·AI 면접(기업 설정만)

▪️ 관점
·설정 내용이 사양대로 반영돼 있을 것

▪️ URL
(QA 환경)
·https://app.development.app2.app0-dev.example/?company_code=xxx&job_code=xxx
·https://app.development.app2.app0-dev.example/?company_code=xxx&job_code=xxx-career
(운영)
·https://app.entry-interview.app0.example/?company_code=xxx&job_code=xxx-uuid1
·https://app.entry-interview.app0.example/?company_code=xxx&job_code=xxx-uuid2
```

### 패턴4: service1 취업용 기능

```
▪️ 환경
·service1 취업

▪️ 관점
·처음에 팝업이 표시될 것
·비표시로 하면 팝업이 사라질 것
·다음 재방문 때
　·비표시 체크를 해 두었으면 표시되지 않을 것
　·비표시 체크를 하지 않았으면 표시될 것
```

### 패턴5: 디자인 수정

```
▪️ 환경
·service1 취업

▪️ 관점
·Figma 에 기재된 피드백이 대응돼 있을 것
·디자인이 Figma 와 일치할 것
```

### 패턴6: 버그 수정

```
▪️ 환경
·(주로) AI 면접

▪️ 관점
·각 착지 화면에서 로그인 화면으로 리다이렉트되는 것의 확인
```

### 패턴7: 면접 플로우 변경

```
▪️ 환경
·전 환경

▪️ 관점
·브라우저 뒤로 가기를 했을 때 면접관 선택 화면에 착지할 것
·초기 허가 모달에서의 각종 동작에 문제가 없을 것
·퇴실 버튼, 종료 시의 전환에 문제가 없을 것
·PC 와 모바일에서의 동작이 확인돼 있을 것

▪️ URL
·QA 환경: https://app.development.app2.app0-dev.example/?company_code=company1&job_code=company1-qa-timelimit
·운영 환경: https://app.entry-interview.app0.example/?company_code=company1&job_code=company1-uuid
```

### 패턴8: 동영상/음성 관련

```
▪️ 환경
·전 환경

▪️ 관점
·동영상 업로드가 가능할 것
·면접 중의 음성 합성이 정상적으로 동작할 것
```

### 패턴9: 특정 단말 대응

```
▪️ 환경
·전 환경

▪️ 관점
·Android 태블릿(Chrome)에서 카메라 체크 화면에 접속
　→카메라 미리보기가 화면 중앙에 표시됨을 확인
　→「다음」을 클릭해 마이크 체크 화면으로 전환
　→마이크 체크 화면에서도 카메라 미리보기가 중앙에 표시됨을 확인
　→iPad, PC, 모바일에서 기존 동작에 영향이 없음을 확인
```

### 패턴10: 폼 유효성 검사

```
▪️ 환경
·AI 면접

▪️ 관점
·○○ 폼의 유효성 검사가 사양대로
　·반각 숫자, ○자
　·반각 영숫자, 제한 없음(50자)
```

## 확인 항목의 공통 패턴

### 반드시 확인해야 할 항목
- 정상계의 동작 확인
- 이상계(에러 시)의 동작 확인
- 기존 기능에 영향이 없는지 확인

### 단말별 확인
- PC(Chrome)
- 모바일(iPhone/Android)
- 태블릿(iPad/Android 태블릿)

### 환경별 확인
- QA 환경에서의 확인
- 운영 환경에서의 확인(릴리스 후)
