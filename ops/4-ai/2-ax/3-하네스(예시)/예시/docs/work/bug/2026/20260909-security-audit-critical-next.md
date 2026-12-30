# 릴리스 PR #5425의 Security Audit이 next의 critical 취약점 2건으로 실패한다

작성일: 2026-09-09
최종 갱신: 2026-09-09
상태: 진행 중
시작점: CI(Security Audit workflow 실패)

## 이 파일의 역할

CI의 audit job이 어떤 조건에서 실패했고 원인이 무엇이며 수정이 필요한지를 둔다. next의 버전 업 방침·릴리스 절차 선택은 discussion → plan으로.

- 하류: 없음. 책임자 판단으로 discussion / plan을 생략하고 버전 업 PR에서 직접 수정한다(PR 번호는 §수정 필요 여부에 기재)
- 관련: PR #5425(main → live_production_service1), PR #5426(버전 업), company1/app1 PR #2468(web 측의 같은 수정 https://github.com/company1/app1/pull/2468 )

## 환경·증상

- 발견일: 2026-09-09
- 환경: GitHub Actions(PR #5425의 `Security Audit` workflow / job `audit`). 취약점의 영향 대상은 production(live_production_service1 / live_production_service2 / live_production_entry_interview)과 main·release/*
- 대상 기업·모집: 전체(의존 패키지 문제라 기업·모집과 무관)
- 재현 URL: https://github.com/company1/app1-frontend/actions/runs/34330371371/job/100000000014
- 디바이스·브라우저: 해당 없음
- 표시된 오류: `pnpm audit --audit-level=critical`이 exit code 1. critical 2건(모두 `next`)

### 재현 절차·재현성

1. `package.json` 또는 `pnpm-lock.yaml`에 차이가 있는 PR을 연다(`.github/workflows/audit.yaml:6-10`의 paths 필터로 audit이 기동)
2. job `audit`이 `pnpm audit --audit-level=critical`을 실행한다(`.github/workflows/audit.yaml:48`)
3. `next@16.2.11`에 대한 critical 2건이 검출되어 실패한다

재현율: 매번. 로컬에서도 `pnpm audit --audit-level=critical`로 같은 결과(88건, 그중 critical 2건).

### 기대값과 실제 동작

- 기대값: critical 0건으로 audit이 pass한다
- 실제 동작: critical 2건으로 exit code 1. 직전 audit 성공은 2026-09-03 05:34 JST(main, commit e52bd3c7). 그 이후 main에서는 audit 대상 파일에 변경이 없어, 9/9의 PR #5425에서 처음으로 신규 advisory에 걸렸다

### 원문

audit job의 로그 발췌(2026-09-09 17:41 JST).

```
┌─────────────────────┬────────────────────────────────────────────────────────┐
│ critical            │ Next.js: Unauthenticated Remote Code Execution on      │
│                     │ windows-hosted servers                                 │
│ Package             │ next                                                   │
│ Vulnerable versions │ >=16.0.0 <16.3.3                                       │
│ Patched versions    │ >=16.3.3                                               │
│ Paths               │ .>@next/third-parties>next / .>@sentry/nextjs>next     │
│                     │ .>next / ... Found 4 paths                             │
│ More info           │ https://github.com/advisories/GHSA-p293-qw3h-jr36      │
└─────────────────────┴────────────────────────────────────────────────────────┘
┌─────────────────────┬────────────────────────────────────────────────────────┐
│ critical            │ Next.js: Unauthenticated Remote Code Execution in      │
│                     │ Image Optimization API when AVIF files are used        │
│ Package             │ next                                                   │
│ Vulnerable versions │ >=16.0.0 <16.3.3                                       │
│ Patched versions    │ >=16.3.3                                               │
│ More info           │ https://github.com/advisories/GHSA-2xp9-vwfh-vxw4      │
└─────────────────────┴────────────────────────────────────────────────────────┘
88 vulnerabilities found
Severity: 11 low | 34 moderate | 41 high | 2 critical
##[error]Process completed with exit code 1.
```

## 사실

### 타임라인

시각은 JST. 출처는 GitHub API(`gh api /advisories/<id>`, `gh api repos/vercel/next.js/releases/tags/<tag>`, `gh run list --workflow=audit.yaml`).

| 시각 | 이벤트 | 출처 |
| --- | --- | --- |
| 2026-08-26 01:17 | next v16.3.3 릴리스. 위 2건 advisory의 수정판. AVIF 최적화를 비활성화해 회피 | https://github.com/vercel/next.js/releases/tag/v16.3.3 |
| 2026-09-01 05:02 | next v16.3.4 릴리스. sharp ^0.35.4를 요구해 AVIF 최적화를 다시 활성화 | https://github.com/vercel/next.js/releases/tag/v16.3.4 , vercel/next.js#97949 |
| 2026-09-03 05:34 | main에서 audit이 마지막으로 성공(commit e52bd3c7) | `gh run list --workflow=audit.yaml --branch=main` |
| 2026-09-09 05:51 | GHSA-p293-qw3h-jr36(CVE-2026-75604) 공개 | https://github.com/advisories/GHSA-p293-qw3h-jr36 |
| 2026-09-09 06:21 | GHSA-2xp9-vwfh-vxw4 공개 | https://github.com/advisories/GHSA-2xp9-vwfh-vxw4 |
| 2026-09-09 17:40 | PR #5425의 audit이 기동해 실패 | https://github.com/company1/app1-frontend/actions/runs/34330371371 |

### 코드 조사

- `package.json:91` `"next": "^16.2.11"`, `package.json:61` `"@next/third-parties": "^16.2.11"`
- `pnpm-lock.yaml:5372` `next@16.2.11`(해결된 버전은 1종류뿐), `pnpm-lock.yaml:6202` `sharp@0.34.5`
- `pnpm why next`: 직접 의존 외에 `@next/third-parties@16.2.11` / `@sentry/nextjs@10.65.0` / `next-auth@4.24.15`가 peer로 참조. audit의 「4 paths」는 이 4개 경로
- `.github/workflows/audit.yaml:6-10`(pull_request)과 `:15-19`(push main)의 paths 필터. `package.json` `pnpm-lock.yaml` 등에 차이가 있을 때만 기동한다
- `.github/workflows/audit.yaml:48` `pnpm audit --audit-level=critical`. high 이하는 실패 조건에 포함되지 않는다
- `next.config.mjs:44-62` `images.remotePatterns`에 `storage.googleapis.com` `/**`, `picsum.photos`, `fastly.picsum.photos`를 허용. `images.unoptimized`는 미설정이라 `/_next/image`의 이미지 최적화는 활성
- `next/image` 사용처는 `src/` 하위 23개 파일(예: `src/components/shared/thumbnail/thumbnail.tsx`, `src/components/features/transcript/transcript.tsx`, `src/components/contents/interview-screen/v2/ap/ap-interviewer-image.tsx`)
- `Dockerfile:86` runner 스테이지는 `amazonlinux:2023`(Linux)
- 운영 브랜치의 next 지정: `live_production_service1` / `live_production_service2` / `live_production_entry_interview`는 모두 `^16.2.11`(`live_production_service1`의 `package-lock.json`에서 해결된 16.2.11을 확인). `live_production`은 `^14.0.0`
- 수정판 쪽의 호환성: `@sentry/nextjs@10.65.0`의 peer는 `next ^13.2.0 || ^14.0 || ^15.0.0-rc.0 || ^16.0.0-0`, `@next/third-parties@16.3.4`의 peer는 `next ^16.0.0-beta.0`. `next@16.3.4`의 optionalDependencies는 `sharp ^0.35.4`(16.2.11은 `^0.34.5`)

### 확정 사실

- 실패 원인은 `next@16.2.11`에 대한 critical advisory 2건뿐. high 41건 등은 `--audit-level=critical`의 판정 대상 외
- 2건 모두 2026-09-09 이른 아침(JST)에 공개된 신규 advisory. PR #5425의 차이가 새로 도입한 것이 아니다. main·운영 3개 계통(service1 / service2 / entry_interview)은 같은 16.2.11이며, PR 머지 여부와 관계없이 이미 해당된다
- PR #5425에서 audit이 기동한 것은 npm → pnpm 전환분(`package.json` `pnpm-lock.yaml` `pnpm-workspace.yaml` `.node-version`)이 main과 live_production_service1의 차이에 포함되기 때문
- 수정판은 16.3.3 이상(16.3.3은 AVIF 비활성화로 회피, 16.3.4는 sharp 0.35.4를 전제로 AVIF 재활성화). 16.2.x 계열에는 패치 버전이 없다
- GHSA-p293-qw3h-jr36(Windows 호스트의 RCE)은 runner가 Linux(amazonlinux:2023)라서 비해당
- GHSA-2xp9-vwfh-vxw4(sharp의 libheif를 경유한 AVIF RCE)는 이미지 최적화가 활성이고 `remotePatterns`가 `storage.googleapis.com/**`(임의의 공개 GCS 버킷)를 허용하므로, 공격자가 둔 AVIF를 `/_next/image?url=...`로 처리시키는 경로가 설정상 존재한다

### 미확정 사항

- `/_next/image`가 운영 환경에서 외부로부터 도달 가능한지(HTTP LB / Cloud Armor에 차단 규칙이 있는지). 확인 방법: app1-gcp-infra / app2-gcp-infra의 Cloud Armor 규칙, 또는 운영 URL에서 `/_next/image?url=<remotePatterns 안의 이미지>&w=64&q=75`의 응답 확인
- `live_production`(next ^14.0.0)이 현재도 배포되고 있는 계통인지. 14.x도 두 advisory의 대상 범위(`>=13.4.0 <15.5.24` / `>=10.0.0 <15.5.24`)
- `audit`이 live_production_*의 required status check인지. `gh api .../branches/live_production_service1/protection/required_status_checks`는 404라 확인하지 못함. 확인 방법: Repo Settings → Branches
- 16.2 → 16.3 마이너 업에서 동작 차이가 생기는지(미검증)

## 원인

의존성 `next@16.2.11`에 2026-09-09(JST) 공개된 critical advisory 2건(GHSA-p293-qw3h-jr36, GHSA-2xp9-vwfh-vxw4)이 있는데, 수정판 16.3.3(8/26)·16.3.4(9/1)를 따라가지 않았다. audit은 critical을 실패 조건으로 하므로, 의존성 파일에 차이가 있는 PR #5425에서 처음 검출됐다.

기각한 가설:

- PR #5425의 차이가 취약한 의존성을 새로 들여왔다 → main과 운영 3개 계통이 같은 16.2.11. advisory 공개일은 PR 기동의 약 12시간 전
- audit workflow 설정 변경으로 판정이 엄격해졌다 → PR 차이의 `audit.yaml` 변경은 paths 필터와 pnpm 전환뿐. `--audit-level=critical`은 live_production_service1 쪽과 같다

## 수정 필요 여부

필요.

결정(2026-09-09, 책임자): `next` `@next/third-parties` `eslint-config-next`를 16.3.4로 올린다. 논점 1은 "main에서 먼저 올리고 PR #5425에 반영", 논점 2는 "16.3.4"로 결정. 논점 3~5는 미채택. discussion / plan은 만들지 않고 이 bug에서 바로 PR로 진행한다.

구현 PR: #5426(app1-frontend), company1/app1 #2468(web)

영향 범위:

- 환경: production 3개 계통(live_production_service1 / live_production_service2 / live_production_entry_interview), main, release/*. `live_production`(14.x)은 현역인지 미확인
- 변경 대상: 직접 의존 2건(`next`, `@next/third-parties`)을 16.3.3 이상으로. `@sentry/nextjs` `next-auth`는 peer 범위 안이라 변경 불필요
- 타 리포지터리: `company1/app1`의 `services/web`도 `next@16.2.11`이라 같은 2건에 해당(이미지 최적화 활성·`remotePatterns`에 `storage.googleapis.com`). 해당 리포지터리의 audit도 2026-09-09의 dependabot PR에서 이미 실패. 수정은 company1/app1 PR #2468

결정해야 할 논점 후보:

1. 릴리스 PR #5425를 audit 실패 상태로 머지할지, 먼저 main에서 next를 올려 PR에 반영할지(운영은 이미 같은 버전이라 머지 자체로 악화되지는 않음)
2. 올릴 버전을 16.3.3으로 할지 16.3.4로 할지(16.3.4는 sharp ^0.35.4를 요구하며 AVIF 최적화가 복귀한다)
3. 버전 업 전까지의 잠정 완화(Cloud Armor로 `/_next/image`의 외부 url 제한, `images.unoptimized: true`, `remotePatterns`의 버킷 한정)를 넣을지
4. `audit`을 required status check로 할지
5. release/*에 반영하는 순서(backmerge 필요 여부와 순서)

## 사후 대응

<!-- 임의. 실시한 연락·보고와 그 결과. 향후 기술 대책은 쓰지 않는다(discussion → plan으로).
     Notion에는 소절별로 복사한다. 쓰지 않는 소절은 지운다 -->

### 고객용 경위서

### 사내 인시던트 리포트

### 지원자용 사과·재응시 안내
