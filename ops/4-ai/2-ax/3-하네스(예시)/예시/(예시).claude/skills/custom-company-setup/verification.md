# 검증 방법

## 로컬 검증

### 1. Backend 기동

```bash
cd app1-ai-backend
uvicorn app.main:app --reload
```

### 2. 설정 파일 구문 체크

```bash
# config.yaml 구문 체크
python -c "import yaml; yaml.safe_load(open('app/yaml/interviews/custom/config.{company}.yaml'))"

# feedback 설정 검증
python -c "import yaml; yaml.safe_load(open('app/yaml/feedback/{company}/config.yaml'))"
```

### 3. CLI 대화 테스트

```bash
# 면접 시작
python -m cli.dev.start_dialogue.main --debug --company {company}

# 기대 동작:
# - greeting 이 기업 고유의 인사말로 시작한다(커스텀인 경우)
# - 섹션 전환이 정상
# - closing 이 정상 종료한다
```

### 4. Feedback 생성 테스트

```bash
# 기존 세션으로 feedback 생성
python -m cli.dev.generate_feedback.main --session_id {session_id} --company {company}
```

---

## Frontend 검증

### 1. Seed 적용

```bash
cd app1-frontend
pnpm exec prisma db seed
```

### 2. 개발 서버 기동

```bash
pnpm dev
```

### 3. 면접 플로우 확인

1. `/interview-setup/{company}/{job_code}` 에 접속
2. 면접관 선택 → 면접 시작
3. greeting 이 올바르게 표시되는지 확인
4. 각 섹션의 질문이 정상 진행
5. closing 이 정상 완료
6. 종료 화면이 올바르게 표시(interviewEndUrl 로 이동)

### 4. 음성 확인(interview-audio: true 인 경우)

- greeting 때의 음성이 올바르게 재생된다
- 면접관 이름이 올바르게 표시된다
- 음성 파일이 존재하는지 확인: `public/audios/custom/{company}/`

### 5. Seed 설정값 확인

```bash
# Prisma Studio 로 확인
pnpm exec prisma studio
```

확인 항목:
- `interviewUrl` 이 `/interview/custom/{company}` 로 되어 있는가
- `interviewEndUrl` 이 `/interview-results/custom/{company}` 로 되어 있는가
- `interviewLimit` 이 설정되어 있는가(기본 100)
- `atsConfig` 가 설정되어 있는가(기본 100일 후)

---

## 검증 브랜치에서의 통합 테스트

### 1. 검증 브랜치 생성

```bash
git checkout main
git pull origin main
git checkout -b verify/{company}-integration
```

### 2. PR 브랜치 머지

```bash
# PR 1: 기초 설정
git merge origin/feature/{company}-base-config

# PR 2: greeting/closing(해당하는 경우)
git merge origin/feature/{company}-greeting-closing

# PR 3: 종료 화면(해당하는 경우)
git merge origin/feature/{company}-custom-result
```

### 3. 검증 항목

- [ ] 신규 기업의 면접이 정상 동작
- [ ] 기존 기업의 면접에 영향이 없을 것
- [ ] greeting/closing 이 기업 고유 내용으로 표시(커스텀인 경우)
- [ ] feedback 리포트가 정상 생성
- [ ] interview summary 가 정상 생성
- [ ] 종료 화면이 올바르게 표시(커스텀인 경우)
- [ ] 기업용 리포트가 올바르게 표시(커스텀인 경우)

---

## 트러블슈팅

### greeting 이 표시되지 않음 / 기본값이 나옴

1. `app/yaml/sections/greeting/config.{company}.yaml` 존재 확인
2. `interview_sections.py` 의 `START_STATUS_LIST` 에 추가되었는지 확인
3. 프롬프트 파일의 키 이름이 올바른지 확인
   - 올바름: `greeting_{company}_start:`
   - 잘못됨: `greeting_start:`

### closing 에서 에러

1. `app/yaml/sections/closing/config.{company}.yaml` 존재 확인
2. `interview_sections.py` 의 `END_STATUS_LIST` 에 추가되었는지 확인
3. 프롬프트 파일의 키 이름이 올바른지 확인

### 면접 URL 이 예상과 다름

1. Seed 의 `interviewUrl` 설정 확인
2. `pnpm exec prisma db seed` 재실행
3. Prisma Studio 에서 실제 값 확인

### feedback 이 생성되지 않음

1. `app/services/interview_summary/main.py` 의 `CUSTOM_COMPANIES` 에 등록되었는지 확인
2. `app/yaml/feedback/{company}/config.yaml` 의 `sections:` 가 올바른지 확인
3. 섹션명이 config.{company}.yaml 의 options 와 일치하는지 확인

### 기업용 리포트에 점수가 표시됨

1. `src/components/shared/section-custom-summary-report/get-company-component.ts` 에 등록되었는지 확인
2. 커스텀 컴포넌트에서 평가 점수 부분을 삭제했는지 확인

### 음성이 재생되지 않음

1. `public/audios/custom/{company}/` 에 음성 파일이 있는지 확인
2. `company-custom-helper.ts` 의 `interview-audio: true` 로 되어 있는지 확인
3. 음성 파일이 없으면 제작 요청이 필요
