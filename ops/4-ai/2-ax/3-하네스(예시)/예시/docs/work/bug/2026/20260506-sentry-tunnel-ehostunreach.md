# Sentry tunnel 라우트(/monitoring)에서 AggregateError [EHOSTUNREACH] 발생

Cloud Run(`web-entry-interview-production`)의 Sentry tunnel 라우트 `/monitoring`에서 Sentry US ingest로 나가는 외부 연결이 간헐적으로 실패해 `AggregateError [EHOSTUNREACH]`가 대량 발생했다. Slack 에러 알림에 지속적으로 노이즈를 일으키고 있었다.

- **발견일**: 2026-05-06
- **대상 환경**: production(`app2-entry-interview-prod` / `app.entry-interview.app0.example`)
- **대상 Cloud Run 서비스**: `web-entry-interview-production`(asia-northeast1)
- **관측 리비전**: `00285-488` / `00286-dl9` / `00288-w57`(여러 리비전에 걸쳐 발생)
- **대상 사용자 영향**: 없음(fire-and-forget 방식의 텔레메트리 전송이므로)
- **관측 영향**: 있음(Sentry 관측 누락 + Slack 알림 노이즈)

---

## 1. 증상

`AggregateError [EHOSTUNREACH]`가 Cloud Run의 stderr에 지속적으로 출력되고, `/monitoring`으로의 POST가 status 500으로 응답한다.

```
Failed to proxy https://o000000.ingest.us.sentry.io/api/0000000000000000/envelope/?o=000000&p=0000000000000000&r=us&hsts=0
AggregateError [EHOSTUNREACH]:
    at internalConnectMultiple (node:net:1122:18)
    at internalConnectMultiple (node:net:1190:5)
    at afterConnectMultiple (node:net:1689:7)
    at TCPConnectWrap.callbackTrampoline (node:internal/async_hooks:130:17) {
  code: 'EHOSTUNREACH',
  [errors]: [
    Error: connect EHOSTUNREACH 203.0.113.11:443
        ...address: '203.0.113.11', port: 443
    Error: connect ENETUNREACH 2600:1901:0:5e8a:::443 - Local (:::0)
        ...address: '2600:1901:0:5e8a::', port: 443
  ]
}
```

### 1.1 발생 건수(textPayload에 `EHOSTUNREACH`가 포함된 엔트리)

| 기간 | 건수 |
|---|---|
| 5/4 ~ 5/6(3일간) | 920건 이상(fetch limit 도달) |
| 5/6 06:31 ~ 06:35 UTC(4분간 버스트) | 22건 |
| 상위 `AggregateError` 단위 | 3일간 230건 이상 |

### 1.2 영향 범위

- **사용자 경험**: 영향 없음. `/monitoring`은 클라이언트 SDK가 fire-and-forget으로 보내는 텔레메트리이므로 500이 반환되어도 사용자에게는 보이지 않는다.
- **Sentry 관측**: 영향 있음. 실패한 이벤트는 Sentry에 도달하지 않아 관측이 누락된다.
- **Slack 알림**: 영향 있음. Cloud Run의 ERROR severity 알림에 지속적으로 흘러들었다.

---

## 2. 확정된 사실

### 2.1 요청 URL

```
POST https://app.entry-interview.app0.example/monitoring?o=000000&p=0000000000000000&r=us
```

`o=000000`은 Sentry organization ID, `p=0000000000000000`은 project ID, `r=us`는 region이다. Sentry tunnel이 반드시 붙이는 고정 파라미터다.

### 2.2 접속 대상 IP

서버가 Sentry ingest(`o000000.ingest.us.sentry.io`)로 프록시하려 할 때 DNS는 다음을 반환한다.

| 종류 | 주소 | 결과 |
|---|---|---|
| A 레코드 | `203.0.113.11:443` | `EHOSTUNREACH` (errno -113) |
| AAAA 레코드 | `2600:1901:0:5e8a::` | `ENETUNREACH` (errno -101, source `:::0`) |

`203.0.113.11`은 GCP의 Global Load Balancer Anycast IP 대역(`203.0.113.15/12`)이다. Sentry US는 GCP에서 호스팅된다.

### 2.3 IPv4 / IPv6의 실패 패턴

3일간 집계에서 **AggregateError 230건 전부 양쪽 모두 실패**했다. IPv4만 실패하거나 IPv6만 실패한 패턴은 0건이다.

| 관점 | 결과 |
|---|---|
| IPv6 시도(`2600:1901:0:5e8a::`) | **항상 즉시 실패**(Cloud Run 컨테이너에 IPv6 주소가 할당되어 있지 않음, source `:::0`) |
| IPv4 시도(`203.0.113.11`) | **버스트 형태로 실패**(커널이 routing table을 조회한 결과 「경로 없음」) |

`errno -113 EHOSTUNREACH`는 타임아웃도 취소도 아니며, **커널이 routing table을 조회해 「No route to host」라고 즉시 응답**하는 것이다. Node.js Happy Eyeballs의 250ms 중단 버그([r1ch.net 글](https://r1ch.net/blog/node-v20-aggregateeerror-etimedout-happy-eyeballs))와는 다른 증상이다.

### 2.4 여러 리비전에 걸친 지속 발생

| 리비전 | 관측 건수(fetch limit 범위) |
|---|---|
| `web-entry-interview-production-00285-488` | 824건 |
| `web-entry-interview-production-00286-dl9` | 176건 |
| `web-entry-interview-production-00288-w57` | 920건(최근) |

→ **특정 리비전에 고유한 코드 변경이 아니라 인프라 기인**으로 확정.

### 2.5 클라이언트 측 분포

`/monitoring` 500을 일으킨 클라이언트는 다양하다(action-log의 `browser_info.os`로 대조).

| 건수 | OS | 브라우저 |
|---|---|---|
| 9 | Windows 10/11 | Edge 131 |
| 5 | iOS 18.7 (iPhone) | LINE in-app browser 26.5.0 |
| 4 | Windows 10/11 | Edge 147 |
| 4 | macOS 10.15.7 | Chrome 147 |

→ **클라이언트 요인이 아니라 서버 egress 기인**으로 확정.

### 2.6 같은 서비스의 다른 처리는 정상

같은 Cloud Run 서비스, 같은 시간대에서 다음과 같다.

- `POST /api/action-logs`(process.stdout.write를 통한 Cloud Logging 기록)는 **정상**
- 그 외의 ERROR severity 로그는 발생하지 않음

→ 앱 자체는 정상. **외부로 나가는 fetch를 수반하는 `/monitoring`만** 실패.

---

## 3. 근본 원인

**Cloud Run(asia-northeast1) → Sentry US(GCP의 Anycast IP `203.0.113.11`) egress 경로에서 발생하는 간헐적 도달 불가** + **Cloud Run 컨테이너에 IPv6가 없어 AAAA 시도가 항상 즉시 실패**하는 이중 실패다.

### 3.1 IPv6 쪽(항상 실패, 구조적)

Cloud Run의 서비스 컨테이너에는 IPv6 주소가 할당되지 않는다. 스택의 `Error: connect ENETUNREACH 2600:1901:0:5e8a:::443 - Local (:::0)`에서 `Local (:::0)`은 source IPv6가 할당되지 않았음을 보여 준다.

Cloud Run의 Direct VPC egress / Serverless VPC Access connector는 **IPv6를 지원하지 않는다**([GCP Docs: Cloud Run의 알려진 문제](https://cloud.google.com/run/docs/issues?hl=ja)).

### 3.2 IPv4 쪽(버스트 형태, 경로 유실)

IPv4 `203.0.113.11`은 GCP Global LB의 Anycast IP다. Cloud Run의 egress NAT에서 같은 GCP의 Anycast IP로 가는 경로는 Google 내부 SDN·BGP 상태에 의존하며, Sentry 측 backend의 헬스 변동 등으로 간헐적으로 유실될 수 있다.

`errno -113`이 커널 routing 단계에서 반환된다 = 경로 자체가 없는 순간이 있다는 그림이다.

### 3.3 Node.js의 동작

Node 20+의 `autoSelectFamily`(Happy Eyeballs)가 기본 ON이라 IPv4/IPv6를 병렬로 시도한다 → 양쪽 실패를 `AggregateError`로 감싸고, 상위 errno에는 IPv4 쪽의 `EHOSTUNREACH`를 채택하는 동작이다.

참고로 이는 [r1ch.net 글](https://r1ch.net/blog/node-v20-aggregateeerror-etimedout-happy-eyeballs)에서 언급한 「Node가 250ms에 IPv4를 취소해 ETIMEDOUT이 되는」 버그와는 **다른 증상**이다. 이번 건은 IPv4 쪽이 취소된 것이 아니라 즉시 EHOSTUNREACH를 반환한다(routing 단계의 문제).

---

## 4. `tunnelRoute`가 들어가 있던 이유

`next.config.mjs:206`:

```js
// 광고 차단기 회피를 위한 터널 라우트
tunnelRoute: '/monitoring',
```

git log와 내부 문서 추적:

- 추가 커밋: `baf3decd9 (2025-12-08) feat: sentry 연동` by 엔지니어
- 검토 자료 [`docs/work/plan/2025/20251205-sentry-monitoring-implementation.md`](docs/work/plan/2025/20251205-sentry-monitoring-implementation.md)에서 tunnel에 대해 적힌 것은 「tunnelRoute 사용에 의한 광고 차단기 회피」 한 줄뿐
- 유래: app0-live-interview 구현 답습 + Sentry의 Next.js 공식 manual setup wizard가 **기본으로 권장**하는 설정

즉 「Sentry 템플릿 기본값 + 과거 프로젝트 답습」으로 깊은 검증 없이 들어간 설정이며, 업무 요건으로 명시된 경위는 없다.

### 4.1 과거에도 /monitoring 관련 문제 발생

```
d1fa9e13c 2026-01-13 fix: monitoring에서 429 에러가 계속 발생한다
```

`/monitoring` 라우트는 과거에도 샘플 레이트 과다로 429를 일으킨 전력이 있다. **자체적으로 떠안은 운영 비용이 이미 쌓여 있다**.

---

## 5. 대응 방침: tunnel 폐지(`tunnelRoute` 삭제)

### 5.1 폐지 후의 동작

`next.config.mjs:206`의 한 줄을 삭제한다.

- 클라이언트 SDK는 `https://o000000.ingest.us.sentry.io/api/...`로 **직접** POST한다
- Cloud Run의 `/monitoring` 엔드포인트를 거치지 않는다
- **EHOSTUNREACH의 발생원이 사라진다**

클라이언트 측 `instrumentation-client.ts`에는 `tunnel` 옵션이 적혀 있지 않다 = tunnel은 `withSentryConfig`가 자동 주입할 뿐이므로 SDK 쪽에 추가 수정은 필요 없다.

### 5.2 보안 관점(중요)

tunnel 폐지는 **보안 측면에서 오히려 바람직하다**. Sentry 공식도 과거 CVE 당시 mitigation으로 tunnel 폐지를 권장했다.

#### CVE-2023-46729: Sentry Next.js SDK SSRF

- 영향 버전: `@sentry/nextjs` **7.26.0 ~ 7.76.0**
- 수정 버전: `7.77.0`
- **본 프로젝트**: `9.22.0` → 수정 완료(직접적인 위협은 없음)
- 내용: tunnelRoute는 Next.js의 rewrite를 사용하는데 URL 파라미터가 unsanitized 상태라 공격자가 임의 도메인으로 rewrite를 보낼 수 있었다

가능했던 공격:
- 신뢰 도메인 컨텍스트에서의 XSS / CSRF
- 내부 네트워크(VPC 내 서비스) 도달
- 클라우드 메타데이터 엔드포인트 읽기(GCP `metadata.google.internal/computeMetadata/v1/...` 등)
- 내외부 포트 스캔

[Sentry 공식 advisory](https://blog.sentry.io/next-js-sdk-security-advisory-cve-2023-46729/)에서도 **수정 전의 임시 조치로 「tunnelRoute 옵션을 삭제하거나 undefined로 설정한다」**를 공식 권장한다.

#### 현재 버전에도 남는 공격면

CVE는 막혔지만 다음은 구조적으로 남는다.

- 임의의 클라이언트에서 POST를 받아 Sentry로 릴레이한다 = 소규모 open relay
- Sentry 측 rate limit에 의존(공격자가 DSN 쿼터를 소진할 수 있음)
- 향후 같은 종류의 취약점(파라미터 검증 버그)이 재발할 가능성
- DDoS 경유지로 악용되면 내 도메인에서 egress가 관측된다

클라이언트 직접 전송이면 이런 것들은 Sentry 측의 책임이 되어 내 도메인에서 사라진다.

#### 프라이버시: 클라이언트 실제 IP의 은폐

[getsentry/sentry-javascript#8664](https://github.com/getsentry/sentry-javascript/issues/8664)

tunnel을 경유하면 Sentry에 도달하는 이벤트의 발신 IP가 **Cloud Run의 egress IP**(실제로 `serverIp: "203.0.113.16"`로 관측)가 된다. Sentry UI의 사용자 단위 필터·지역별 분석이 깨져 있다. tunnel을 폐지하면 자동으로 해결된다.

### 5.3 광고 차단기로 인한 누락의 영향 평가

| 지표 | 값 |
|---|---|
| 일본 내 광고 차단기 이용률(조사 기관, 2023) | 11.5%(인지율 44.5%) |
| Sentry를 실제로 차단하는 필터 리스트 구독률 | 더 좁혀진다 |
| 업계 경험칙상 실질 누락률 | **3~10%** |

게다가 tunnel이 있어도 uBlock Origin의 범용 패턴(`/monitoring`, `/track*` 등)에 부분적으로 차단되므로, **100% 대 0%가 아니라 「100% 대 90~97%」 정도의 차이**다.

`/monitoring`의 지속적 버스트(3일 230건)와 「Slack 알림이 계속 울리는 운영 노이즈」를 고려하면 **불편의 득실은 오히려 폐지 쪽이 유리**하다.

### 5.4 비교표

| 관점 | tunnel 유지(현행) | tunnel 폐지 |
|---|---|---|
| 광고 차단기 누락 | 수 %(uBlock 범용 규칙으로 일부 누락) | 3~10% |
| EHOSTUNREACH | **발생 중** | **해소** |
| SSRF 계열 공격면 | 있음(CVE 발생 이력) | 없음 |
| 클라이언트 실제 IP 취득 | 서버 IP로 바뀜 | 정확히 취득 |
| 자체 open relay | 소규모지만 존재 | 존재하지 않음 |
| `/monitoring` 과거 문제 | 429 사건에 이은 두 번째 | 무관해짐 |

---

## 6. 검토한 대안

| 안 | 평가 |
|---|---|
| `NODE_OPTIONS=--no-network-family-autoselection`으로 IPv6 끄기 | △ AggregateError 래핑은 사라지지만 IPv4 단독의 EHOSTUNREACH로 바뀔 뿐. 건수 감소 효과는 적을 전망 |
| `--network-family-autoselection-attempt-timeout 5000`으로 timeout 연장 | ✕ EHOSTUNREACH는 즉시 실패이므로 무의미 |
| `--dns-result-order=ipv6first` | ✕ Cloud Run에 v6가 없으므로 역효과 |
| Direct VPC egress + Cloud NAT로 다른 경로로 전환 | ○ 경로 문제 자체를 해소할 가능성. 다만 infra 변경 비용이 중간 수준이고 검증 필요 |
| Sentry region을 `de` / `eu`로 변경 | ○ ingest IP 변경으로 경로가 바뀜. DSN 전환 + 과거 데이터 이전 불가 |
| self-hosted Sentry relay를 asia에 구축 | △ 공수가 크고 운영 부담 증가 |
| **tunnel 폐지** | **◎ 최소 비용으로 근본 해소, 보안도 개선** |

---

## 7. 진행 방법

1. 본 조사 문서의 PR(`docs/sentry-tunnel-ehostunreach-investigation`)
2. tunnel 폐지 대응 PR(`fix/sentry-tunnel-disable`)
3. 배포 후 1~2주 동안 Sentry 수신 건수와 광고 차단기 누락 추이를 관찰
4. 만일 관측 누락이 예상 이상이면 Direct VPC egress + Cloud NAT 안으로 전환해 tunnel 부활을 검토

---

## 8. 참고 자료

### Node.js Happy Eyeballs / IPv6 관련

- [Node v20, AggregateError ETIMEDOUT and Happy Eyeballs — r1ch.net](https://r1ch.net/blog/node-v20-aggregateeerror-etimedout-happy-eyeballs)
- [How a TCPDump Revealed a Node.js IPv6 Bug — Checkly](https://www.checklyhq.com/blog/how-a-tcpdump-led-us-to-a-bug-in-nodes-ipv6-handli/)
- [PostHog/posthog#51661 — PostHogFetchNetworkError ETIMEDOUT on Node 20+ due to undici Happy Eyeballs IPv6 regression](https://github.com/PostHog/posthog/issues/51661)
- [nodejs/node#54359 — Happy eyeballs implementation times out prematurely](https://github.com/nodejs/node/issues/54359)

### Sentry Next.js tunnel 관련

- [Sentry Next.js SDK Security Advisory — CVE-2023-46729](https://blog.sentry.io/next-js-sdk-security-advisory-cve-2023-46729/)
- [GHSA-2rmr-xw8m-22q9 — SSRF via Next.js SDK tunnel endpoint](https://github.com/getsentry/sentry-javascript/security/advisories/GHSA-2rmr-xw8m-22q9)
- [Errors sending events to /monitoring using NextJS — Sentry Help Center](https://sentry.zendesk.com/hc/en-us/articles/21686106000667-Errors-sending-events-to-monitoring-using-NextJS)
- [getsentry/sentry-javascript#8664 — Server IPs instead of user IPs](https://github.com/getsentry/sentry-javascript/issues/8664)
- [getsentry/sentry-javascript#12035 — Tunnel + ad-blockers](https://github.com/getsentry/sentry-javascript/issues/12035)
- [Sentry Next.js Manual Setup](https://docs.sentry.io/platforms/javascript/guides/nextjs/manual-setup/)

### Cloud Run egress / IPv6 / VPC 관련

- [Cloud Run의 알려진 문제 — Google Cloud Docs](https://cloud.google.com/run/docs/issues?hl=ja)
- [알기 쉬운 Cloud Run VPC 연결의 기본 — Zenn (google_cloud_jp)](https://zenn.dev/google_cloud_jp/articles/cloudrun-vpc)
- [Cloud Run에서의 액세스에 Direct VPC egress를 이용한 고정 IP — Zenn (dev4)](https://zenn.dev/dev4/articles/cloud-run-direct-vpc-cloud-nat)

### 광고 차단기 보급률 관련

- [일본의 광고 차단 도구 인지·이용에 관한 설문 조사 결과 (조사 기관)](https://survey.example.com/survey_results/4387/)

### 내부 문서

- [`docs/work/plan/2025/20251205-sentry-monitoring-implementation.md`](docs/work/plan/2025/20251205-sentry-monitoring-implementation.md) — Sentry 연동의 바탕이 된 구현 계획
- `docs/sentry-setup.md` — Sentry 설정 가이드
